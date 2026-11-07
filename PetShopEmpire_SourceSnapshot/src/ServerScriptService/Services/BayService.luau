--[[ BayService  (personal storefronts in the mall atrium, inside the mall)
	12 stalls, one per player while they're in the server.

	OWNERSHIP (server only)
	- A bay is assigned when the player's profile loads: their last bay if free
	  (Shop.LastBay), otherwise the first free one; a waiting list if all 12 are taken.
	- Which bay a player owns is kept HERE (byPlayer). Clients never send a bay name,
	  owner, stock count, price or reward; every action looks up the caller's own bay.
	- Released when the owner leaves; the next waiting player gets it.

	STOREFRONT
	- 6 display slots. The owner places items from THEIR inventory (bought at the public
	  Supply Store). Must be standing within ManageDistance of their own bay.
	- NPC customers sometimes stop at a bay with stock and buy 1 item. The OWNER is paid
	  catalog price x SaleMultiplier. Nobody else can claim it.
	- "Restock all" refills slots that sold, using the same item, if the owner has it.
	  Restocking a sold slot gives a little XP (no Coins, so place/remove can't be farmed).
	- Visitors can look (items + price tags are visible) but cannot change anything.
	  Player-to-player purchases are deferred.
	- Contents live in the owner's profile (data.Shop.Storefront) and are rebuilt in
	  whatever bay they get next time.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage.Remotes
local ItemConfig = require(ReplicatedStorage.Shared.Config.ItemConfig)
local Cfg = require(ReplicatedStorage.Shared.Config.EconomyConfig).Storefront

local BayService = {}
local baysFolder = workspace:WaitForChild("PersonalBays")
local bays = {}          -- sorted list of bay Models
local byPlayer = {}      -- [player] = bay   (the ONLY source of truth for ownership)
local waiting = {}       -- players waiting for a bay, in join order
local lastGoTo = {}

local CATEGORY_LOOK = {
	Food = { Shape = "Bag", Color = Color3.fromRGB(255, 160, 110) },
	Toys = { Shape = "Ball", Color = Color3.fromRGB(110, 190, 255) },
	Accessories = { Shape = "Ring", Color = Color3.fromRGB(255, 140, 200) },
	Care = { Shape = "Bottle", Color = Color3.fromRGB(120, 210, 160) },
	Furniture = { Shape = "Bed", Color = Color3.fromRGB(190, 160, 255) },
}

function BayService:Init(services) self.Services = services end

-- helpers -----------------------------------------------------------------------
local function setSign(bay, text)
	local sign = bay:FindFirstChild("OwnerSign", true)
	local gui = sign and sign:FindFirstChildWhichIsA("SurfaceGui", true)
	local label = gui and gui:FindFirstChild("OwnerLabel", true)
	if label and label:IsA("TextLabel") then label.Text = text end
end

local function setPrompt(bay, objectText)
	local prompt = bay:FindFirstChild("ShopPrompt", true)
	if prompt then prompt.ObjectText = objectText end
end

local function salePrice(itemId)
	return math.floor(ItemConfig[itemId].Price * Cfg.SaleMultiplier + 0.5)
end
BayService.SalePrice = salePrice

local function storefront(data)
	local sf = data.Shop.Storefront
	if type(sf) ~= "table" then sf = {}; data.Shop.Storefront = sf end
	-- repair anything missing (older profiles, edited data)
	for _, key in ipairs({ "Slots", "LastItems", "Sold" }) do if type(sf[key]) ~= "table" then sf[key] = {} end end
	for i = 1, Cfg.Slots do
		if type(sf.Slots[i]) ~= "string" or (sf.Slots[i] ~= "" and not ItemConfig[sf.Slots[i]]) then sf.Slots[i] = "" end
		if type(sf.LastItems[i]) ~= "string" then sf.LastItems[i] = "" end
		if type(sf.Sold[i]) ~= "boolean" then sf.Sold[i] = false end
	end
	sf.Sales = sf.Sales or 0; sf.Earned = sf.Earned or 0
	return sf
end

local function stockCount(sf)
	local n = 0
	for i = 1, Cfg.Slots do if sf.Slots[i] ~= "" then n += 1 end end
	return n
end

-- slot positions on the bay's two DisplayShelf boards: 3 per board
local function slotCFrames(bay)
	local boards = {}
	for _, p in ipairs(bay:GetChildren()) do if p.Name == "DisplayShelf" then table.insert(boards, p) end end
	table.sort(boards, function(a, b) return a.Position.Y < b.Position.Y end)
	local out = {}
	for _, board in ipairs(boards) do
		for _, x in ipairs({ -3, 0, 3 }) do table.insert(out, board.CFrame * CFrame.new(x, board.Size.Y / 2, 0)) end
	end
	return out
end

-- draw the owner's saved stock into this bay (visible to everyone)
function BayService:Render(bay, data)
	local old = bay:FindFirstChild("StockItems"); if old then old:Destroy() end
	if not data then return end
	local sf = storefront(data)
	local folder = Instance.new("Folder"); folder.Name = "StockItems"
	local spots = slotCFrames(bay)
	for i = 1, Cfg.Slots do
		local id = sf.Slots[i]
		if id ~= "" and spots[i] then
			local item = ItemConfig[id]
			local look = CATEGORY_LOOK[item.Category] or CATEGORY_LOOK.Toys
			local p = Instance.new("Part")
			p.Name = "Slot" .. i; p.Anchored = true; p.CanCollide = false; p.Material = Enum.Material.SmoothPlastic
			p.Color = look.Color; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
			if look.Shape == "Ball" then p.Shape = Enum.PartType.Ball; p.Size = Vector3.new(1.3, 1.3, 1.3); p.CFrame = spots[i] * CFrame.new(0, 0.65, 0)
			elseif look.Shape == "Ring" then p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(0.35, 1.4, 1.4); p.CFrame = spots[i] * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, math.rad(90), 0)
			elseif look.Shape == "Bottle" then p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(1.6, 0.8, 0.8); p.CFrame = spots[i] * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90))
			elseif look.Shape == "Bed" then p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(0.6, 2.2, 2.2); p.CFrame = spots[i] * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90))
			else p.Size = Vector3.new(1.4, 1.7, 0.9); p.CFrame = spots[i] * CFrame.new(0, 0.85, 0) end
			local tag = Instance.new("BillboardGui")
			tag.Size = UDim2.fromOffset(110, 34); tag.StudsOffset = Vector3.new(0, 1.4, 0); tag.MaxDistance = 26; tag.Parent = p
			local l = Instance.new("TextLabel", tag)
			l.Size = UDim2.fromScale(1, 1); l.BackgroundColor3 = Color3.new(1, 1, 1); l.BackgroundTransparency = 0.1
			l.Font = Enum.Font.FredokaOne; l.TextScaled = true; l.TextColor3 = Color3.fromRGB(120, 80, 110)
			l.Text = item.DisplayName .. " · 💰" .. salePrice(id)
			Instance.new("UICorner", l).CornerRadius = UDim.new(0.5, 0)
			p.Parent = folder
		end
	end
	folder.Parent = bay
	bay:SetAttribute("StockCount", stockCount(sf))
end

function BayService:GetBay(player) return byPlayer[player] end

-- ownership + assignment ------------------------------------------------------------
function BayService:Assign(player, preferred)
	if byPlayer[player] or not player.Parent then return byPlayer[player] end
	local chosen
	for _, bay in ipairs(bays) do
		if bay.Name == preferred and bay:GetAttribute("OwnerUserId") == 0 then chosen = bay end
	end
	if not chosen then
		for _, bay in ipairs(bays) do
			if bay:GetAttribute("OwnerUserId") == 0 then chosen = bay; break end
		end
	end
	if not chosen then
		if not table.find(waiting, player) then table.insert(waiting, player) end
		Remotes.Notify:FireClient(player, "All shop bays are taken right now. You'll get the next free one! 🛍️", "lav")
		return nil
	end
	chosen:SetAttribute("OwnerUserId", player.UserId)
	chosen:SetAttribute("OwnerName", player.DisplayName)
	player:SetAttribute("PersonalBayId", chosen.Name)
	byPlayer[player] = chosen
	setSign(chosen, player.DisplayName .. "'s Shop")
	setPrompt(chosen, player.DisplayName .. "'s Shop")
	local data = self.Services.DataService:Get(player)
	if data then data.Shop.LastBay = chosen.Name end
	self:Render(chosen, data)
	local again = preferred == chosen.Name
	Remotes.Notify:FireClient(player, (again and "Welcome back to your shop, %s in the mall atrium! 🏪" or "Your shop is %s in the mall atrium! Tap My Shop to go there 🏪"):format(chosen.Name), "mint")
	print(("[Bays] %s -> %s%s"):format(player.Name, chosen.Name, again and " (same as last time)" or ""))
	return chosen
end

function BayService:Release(player)
	local idx = table.find(waiting, player)
	if idx then table.remove(waiting, idx) end
	local bay = byPlayer[player]
	byPlayer[player] = nil
	lastGoTo[player] = nil
	if not bay then return end
	-- the stock stays in the player's profile; only the physical bay is freed
	local items = bay:FindFirstChild("StockItems"); if items then items:Destroy() end
	bay:SetAttribute("StockCount", 0)
	bay:SetAttribute("OwnerUserId", 0)
	bay:SetAttribute("OwnerName", "")
	setSign(bay, "Available Shop")
	setPrompt(bay, "Available shop")
	print(("[Bays] %s left, %s is free again"):format(player.Name, bay.Name))
	while #waiting > 0 do
		local nextPlayer = table.remove(waiting, 1)
		if nextPlayer.Parent then
			local data = self.Services.DataService:Get(nextPlayer)
			self:Assign(nextPlayer, data and data.Shop.LastBay)
			break
		end
	end
end

-- owner actions (all validated) ----------------------------------------------------
-- Returns the caller's OWN bay and profile if they're standing near it; otherwise nil + reason.
function BayService:OwnerAtBay(player)
	local bay = byPlayer[player]
	if not bay or bay:GetAttribute("OwnerUserId") ~= player.UserId then return nil, nil, "You don't have a shop bay yet" end
	local data = self.Services.DataService:Get(player)
	if not data then return nil, nil, "Your data isn't loaded" end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - bay.PrimaryPart.Position).Magnitude > Cfg.ManageDistance then
		return nil, nil, "Go to your shop (" .. bay.Name .. ") to change its shelves"
	end
	return bay, data
end

function BayService:Place(player, itemId)
	local bay, data, why = self:OwnerAtBay(player)
	if not bay then return false, why end
	if type(itemId) ~= "string" or not ItemConfig[itemId] then return false, "That item doesn't exist" end
	local sf = storefront(data)
	local slot
	for i = 1, Cfg.Slots do if sf.Slots[i] == "" then slot = i; break end end
	if not slot then return false, "Your shelf is full (" .. Cfg.Slots .. " items)" end
	if not self.Services.InventoryService:Remove(player, itemId, 1) then return false, "You don't have any " .. ItemConfig[itemId].DisplayName .. ". Buy some at the Supply Store!" end
	sf.Slots[slot] = itemId
	if sf.Sold[slot] then sf.Sold[slot] = false; self.Services.CurrencyService:AddXP(player, Cfg.RestockXP) end
	self:Render(bay, data)
	self.Services.DataService:Push(player); self.Services.DataService:SaveSoon(player)
	return true, ("%s is on your shelf, selling for 💰%d"):format(ItemConfig[itemId].DisplayName, salePrice(itemId))
end

function BayService:RemoveSlot(player, index)
	local bay, data, why = self:OwnerAtBay(player)
	if not bay then return false, why end
	if type(index) ~= "number" or index ~= math.floor(index) or index < 1 or index > Cfg.Slots then return false, "Invalid slot" end
	local sf = storefront(data)
	local id = sf.Slots[index]
	if id == "" then return false, "That slot is already empty" end
	sf.Slots[index] = ""; sf.Sold[index] = false
	self.Services.InventoryService:Add(player, id, 1)
	self:Render(bay, data)
	self.Services.DataService:Push(player); self.Services.DataService:SaveSoon(player)
	return true, ItemConfig[id].DisplayName .. " is back in your inventory"
end

function BayService:RestockAll(player)
	local bay, data, why = self:OwnerAtBay(player)
	if not bay then return false, why end
	local sf = storefront(data)
	local filled, missing = 0, 0
	for i = 1, Cfg.Slots do
		local want = sf.LastItems[i]
		if sf.Slots[i] == "" and sf.Sold[i] and want ~= "" and ItemConfig[want] then
			if self.Services.InventoryService:Remove(player, want, 1) then
				sf.Slots[i] = want; sf.Sold[i] = false; filled += 1
			else
				missing += 1
			end
		end
	end
	if filled == 0 then
		return false, missing > 0 and "You're out of the items that sold. Buy more at the Supply Store!" or "Nothing has sold yet, so there's nothing to restock"
	end
	self.Services.CurrencyService:AddXP(player, Cfg.RestockXP * filled)
	self:Render(bay, data)
	self.Services.DataService:Push(player); self.Services.DataService:SaveSoon(player)
	return true, ("Restocked %d item%s 📦%s"):format(filled, filled == 1 and "" or "s", missing > 0 and (" (" .. missing .. " out of stock)") or "")
end

-- NPC customers ---------------------------------------------------------------------
-- A bay with stock for a customer to visit (or nil). Only bays owned by players in this server.
function BayService:PickBayForCustomer()
	if math.random() > Cfg.VisitChance then return nil end
	local options = {}
	for player, bay in pairs(byPlayer) do
		if player.Parent and (bay:GetAttribute("StockCount") or 0) > 0 then table.insert(options, bay) end
	end
	if #options == 0 then return nil end
	return options[math.random(#options)]
end

-- Called by CustomerService on the server. Buys one item and pays the bay's OWNER.
function BayService:CustomerPurchase(bay)
	local owner = Players:GetPlayerByUserId(bay:GetAttribute("OwnerUserId") or 0)
	if not owner or byPlayer[owner] ~= bay then return nil end -- owner left on the way
	local data = self.Services.DataService:Get(owner)
	if not data then return nil end
	local sf = storefront(data)
	local filled = {}
	for i = 1, Cfg.Slots do if sf.Slots[i] ~= "" then table.insert(filled, i) end end
	if #filled == 0 then return nil end
	local i = filled[math.random(#filled)]
	local id = sf.Slots[i]
	local price = salePrice(id)
	sf.Slots[i] = ""; sf.LastItems[i] = id; sf.Sold[i] = true
	sf.Sales += 1; sf.Earned += price
	self.Services.CurrencyService:Add(owner, "Coins", price, "StorefrontSale")
	Remotes.Notify:FireClient(owner, ("A customer bought %s from your shop! +%d Coins 🏪"):format(ItemConfig[id].DisplayName, price), "gold")
	self:Render(bay, data)
	self.Services.DataService:Push(owner)
	return ItemConfig[id].DisplayName
end

-- startup -----------------------------------------------------------------------------
function BayService:Start()
	for _, child in ipairs(baysFolder:GetChildren()) do
		if child:IsA("Model") then
			child:SetAttribute("OwnerUserId", 0); child:SetAttribute("OwnerName", ""); child:SetAttribute("StockCount", 0)
			setSign(child, "Available Shop"); setPrompt(child, "Available shop")
			local old = child:FindFirstChild("StockItems"); if old then old:Destroy() end
			table.insert(bays, child)
		end
	end
	table.sort(bays, function(a, b) return a.Name < b.Name end)

	-- Each counter prompt is connected ONCE; ownership is checked on every trigger.
	for _, bay in ipairs(bays) do
		local prompt = bay:FindFirstChild("ShopPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function(player)
				local owner = bay:GetAttribute("OwnerUserId")
				if owner == player.UserId and byPlayer[player] == bay then
					Remotes.OpenPersonalShop:FireClient(player, bay.Name)
				elseif owner ~= 0 then
					local n = bay:GetAttribute("StockCount") or 0
					Remotes.Notify:FireClient(player, ("Welcome to %s's Shop! %d item%s on display 👀"):format(bay:GetAttribute("OwnerName"), n, n == 1 and "" or "s"), "pink")
				else
					Remotes.Notify:FireClient(player, "This shop bay is free. Every player gets one when they join!", "lav")
				end
			end)
		end
	end

	self.Services.DataService.Loaded.Event:Connect(function(player, data)
		storefront(data)
		self:Assign(player, data.Shop.LastBay)
	end)
	Players.PlayerRemoving:Connect(function(player) self:Release(player) end)

	-- Client requests. The bay is ALWAYS the caller's own (byPlayer); arguments are validated.
	Remotes.BayAction.OnServerEvent:Connect(function(player, action, arg)
		if not self.Services.CurrencyService:Allow(player) then return end
		local bay = byPlayer[player]
		local ok, msg
		if action == "Info" then
			if bay then Remotes.OpenPersonalShop:FireClient(player, bay.Name)
			else Remotes.Notify:FireClient(player, "You're on the waiting list for a shop bay 🛍️", "lav") end
			return
		elseif action == "GoTo" then
			if not bay then return end
			if lastGoTo[player] and os.clock() - lastGoTo[player] < 3 then return end
			lastGoTo[player] = os.clock()
			local char = player.Character
			local entrance = bay.PrimaryPart and bay.PrimaryPart:FindFirstChild("Entrance")
			if char and entrance then char:PivotTo(entrance.WorldCFrame) end
			return
		elseif action == "Place" then ok, msg = self:Place(player, arg)
		elseif action == "Remove" then ok, msg = self:RemoveSlot(player, arg)
		elseif action == "RestockAll" then ok, msg = self:RestockAll(player)
		else return end
		if msg then Remotes.Notify:FireClient(player, msg, ok and "mint" or "red") end
	end)
end

return BayService
