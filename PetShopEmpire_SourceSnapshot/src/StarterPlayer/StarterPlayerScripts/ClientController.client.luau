--[[ ClientController
	Draws what the server says. It never decides Coins, rarity or rewards -
	buttons only send requests through the Remotes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local PetConfig = require(Config.PetConfig)
local ItemConfig = require(Config.ItemConfig)
local EconomyConfig = require(Config.EconomyConfig)

local gui = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD")
local stats, menu, panel = gui.Stats, gui.Menu, gui.Panel
local list, template = panel.List, gui.CardTemplate

local data = nil
local currentTab = nil
local C = Color3.fromRGB
local TOAST_COLORS = { gold = C(255,200,80), pink = C(255,160,190), mint = C(120,215,185), red = C(255,120,130), lav = C(180,160,255) }
local TAB_COLORS = { Pets = C(255,160,190), Shop = C(120,215,185), Index = C(120,180,255), Tasks = C(255,200,80), MyShop = C(190,150,255) }
local TAB_TITLES = { MyShop = "My Shop" }
local ITEM_EMOJI = { Food = "🥣", Toys = "🧸", Accessories = "🎀", Care = "🧼", Furniture = "🛏️" }

local function rarityColor(name)
	for _, r in ipairs(PetConfig.Rarities) do if r.Name == name then return r.Color end end
	return C(170, 170, 180)
end

local function pop(obj)
	local s = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", obj)
	-- BaseScale is set by HudScaler on small screens; pop around it instead of resetting to 1
	local base = obj:GetAttribute("BaseScale") or 1
	s.Scale = base * 1.15
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = base }):Play()
end

-- Toasts ----------------------------------------------------------------------
local function toast(msg, colorName)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(400, 44); f.BackgroundColor3 = TOAST_COLORS[colorName] or TOAST_COLORS.pink
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 22)
	local st = Instance.new("UIStroke", f); st.Color = Color3.new(1, 1, 1); st.Thickness = 3
	local l = Instance.new("TextLabel", f)
	l.Size = UDim2.new(1, -24, 1, -12); l.Position = UDim2.fromOffset(12, 6); l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne; l.TextScaled = true; l.TextColor3 = Color3.new(1, 1, 1); l.Text = msg
	local ls = Instance.new("UIStroke", l); ls.Color = C(120, 80, 110); ls.Thickness = 2
	f.Parent = gui.Toasts
	pop(f)
	task.delay(3.2, function()
		TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.3); f:Destroy()
	end)
end
Remotes.Notify.OnClientEvent:Connect(toast)

-- Stats -----------------------------------------------------------------------
local shown = { Coins = nil, Gems = nil }
local function refreshStats()
	if not data then return end
	for _, cur in ipairs({ "Coins", "Gems" }) do
		local v = data.Currency[cur]
		if shown[cur] ~= v then
			stats[cur].Value.Text = tostring(v)
			if shown[cur] ~= nil then pop(stats[cur]) end
			shown[cur] = v
		end
	end
	local prog = data.Progression
	stats.Level.Value.Text = "Lv " .. prog.Level
	local need = EconomyConfig.LevelXPBase * prog.Level
	TweenService:Create(stats.Level.XPBar.Fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(prog.XP / need, 0, 1), 1) }):Play()
end

-- Panels ----------------------------------------------------------------------
local function clearList()
	for _, c in ipairs(list:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
end

local function card(order, icon, name, detail, detailColor, actionText, actionColor, onClick)
	local c = template:Clone()
	c.Visible = true; c.LayoutOrder = order; c.Name = "Card"
	c.Icon.Text = icon; c.Label.Text = name; c.Detail.Text = detail
	if detailColor then c.Detail.TextColor3 = detailColor end
	if actionText then
		c.Action.Text = actionText; c.Action.BackgroundColor3 = actionColor or C(120, 215, 185)
		c.Action.MouseButton1Click:Connect(function() pop(c); onClick() end)
	else
		c.Action.Visible = false
	end
	c.Parent = list
	return c
end

local RARITY_ORDER = {}
for i, r in ipairs(PetConfig.Rarities) do RARITY_ORDER[r.Name] = i end

local builders = {}
function builders.Pets()
	local pets = {}
	for _, rec in pairs(data.Pets.Owned) do table.insert(pets, rec) end
	table.sort(pets, function(a, b)
		if (RARITY_ORDER[a.Rarity] or 0) ~= (RARITY_ORDER[b.Rarity] or 0) then return (RARITY_ORDER[a.Rarity] or 0) > (RARITY_ORDER[b.Rarity] or 0) end
		return a.AcquiredAt < b.AcquiredAt
	end)
	panel.Subtitle.Text = ("%d pets · %d/%d out · %d/%d ⭐ featured in the Gallery"):format(#pets, #data.Pets.Equipped, PetConfig.Limits.MaxEquipped, #data.Pets.Displayed, PetConfig.Limits.MaxDisplayed)
	for i, rec in ipairs(pets) do
		local equipped = table.find(data.Pets.Equipped, rec.PetId) ~= nil
		local featured = table.find(data.Pets.Displayed, rec.PetId) ~= nil
		local c = card(i, PetConfig.Species[rec.Species].Emoji, rec.Nickname, featured and (rec.Rarity .. " · ⭐ Featured") or rec.Rarity, rarityColor(rec.Rarity),
			equipped and "Unequip" or "Equip", equipped and C(255, 150, 170) or C(120, 215, 185),
			function() Remotes.PetAction:FireServer(equipped and "Unequip" or "Equip", rec.PetId) end)
		-- ⭐ = feature this pet in the shared Gallery showcase
		c.Star.Visible = true
		c.Star.Text = featured and "★" or "☆"
		c.Star.TextColor3 = featured and Color3.new(1, 1, 1) or C(190, 170, 190)
		c.Star.BackgroundColor3 = featured and C(255, 200, 80) or C(240, 232, 240)
		c.Star.MouseButton1Click:Connect(function()
			pop(c.Star)
			Remotes.PetAction:FireServer(featured and "Unfeature" or "Feature", rec.PetId)
		end)
	end
end

function builders.Shop()
	panel.Subtitle.Text = "Supplies for your pets · you have " .. data.Currency.Coins .. " Coins"
	local items = {}
	for id, item in pairs(ItemConfig) do table.insert(items, { Id = id, Item = item }) end
	table.sort(items, function(a, b) if a.Item.Category ~= b.Item.Category then return a.Item.Category < b.Item.Category end return a.Item.Price < b.Item.Price end)
	for i, e in ipairs(items) do
		local owned = (data.Inventory[e.Item.Category] or {})[e.Id] or 0
		card(i, ITEM_EMOJI[e.Item.Category] or "🎁", e.Item.DisplayName, e.Item.Category .. (owned > 0 and (" · owned " .. owned) or ""), nil,
			"💰 " .. e.Item.Price, C(255, 200, 80), function() Remotes.ShopAction:FireServer("Buy", e.Id, 1) end)
	end
end

function builders.Index()
	local total, found = 0, 0
	local names = {}
	for name in pairs(PetConfig.Species) do table.insert(names, name) end
	table.sort(names)
	for i, name in ipairs(names) do
		total += 1
		local got = data.Pets.Discovered[name] == true
		if got then found += 1 end
		local best = nil
		for _, rec in pairs(data.Pets.Owned) do
			if rec.Species == name and (not best or RARITY_ORDER[rec.Rarity] > RARITY_ORDER[best]) then best = rec.Rarity end
		end
		card(i, got and PetConfig.Species[name].Emoji or "❓", got and name or "???", got and ("Best: " .. (best or "-")) or "Not found yet", got and rarityColor(best) or nil)
	end
	panel.Subtitle.Text = ("Discovered %d / %d species"):format(found, total)
end

function builders.Tasks()
	local d = data.Daily
	local todayCount = (d.TaskDate == os.date("!%Y-%m-%d")) and d.TasksToday or 0
	panel.Subtitle.Text = ("Daily challenge: %d / 5 tasks %s"):format(math.min(todayCount, 5), (todayCount >= 5) and "✅" or "· +100 Coins")
	local T = EconomyConfig.Tasks
	local rows = {
		{ "🏪", "Stock your shop", "Sell for " .. EconomyConfig.Storefront.SaleMultiplier .. "x what you paid", "Your mall booth" },
		{ "🛍️", "Serve a Customer", "+" .. T.CustomerOrder.Reward .. " Coins", "At checkout" },
		{ "🧽", "Clean Pet Area", "+" .. T.CleanPetArea.Reward .. " Coins", "Playground" },
		{ "🎁", "Daily Gift", "+" .. EconomyConfig.DailyReward.Coins .. " Coins", "Reception" },
		{ "🥚", "Hatch an Egg", "+20 XP", "Egg Hatchery" },
	}
	for i, r in ipairs(rows) do card(i, r[1], r[2], r[3] .. " · " .. r[4], C(200, 150, 60)) end
end

-- Personal storefront: your 6 shelf slots + items from your inventory to put out.
-- Buttons only SEND requests; the server checks it's your bay and that you're there.
local function salePrice(id) return math.floor(ItemConfig[id].Price * EconomyConfig.Storefront.SaleMultiplier + 0.5) end
function builders.MyShop()
	local bayId = player:GetAttribute("PersonalBayId")
	if not bayId then
		panel.Subtitle.Text = "All 12 bays are taken. You'll get the next free one."
		return
	end
	local sf = data.Shop.Storefront or { Slots = {}, LastItems = {}, Sold = {}, Sales = 0, Earned = 0 }
	panel.Subtitle.Text = ("%s · Mall atrium · %d sold · earned 💰%d"):format(bayId, sf.Sales or 0, sf.Earned or 0)
	local order = 0
	local function nextOrder() order += 1; return order end
	card(nextOrder(), "🏪", "Go to my shop", bayId .. " in the mall atrium", nil, "Go there", C(190, 150, 255), function()
		Remotes.BayAction:FireServer("GoTo")
	end)
	local soldCount = 0
	for i = 1, EconomyConfig.Storefront.Slots do if (sf.Slots[i] or "") == "" and sf.Sold[i] then soldCount += 1 end end
	card(nextOrder(), "📦", "Restock all", soldCount > 0 and (soldCount .. " sold slot" .. (soldCount == 1 and "" or "s") .. " to refill") or "Nothing sold yet", nil, "Restock", C(255, 200, 80), function()
		Remotes.BayAction:FireServer("RestockAll")
	end)
	-- shelf slots
	for i = 1, EconomyConfig.Storefront.Slots do
		local id = sf.Slots[i] or ""
		if id ~= "" and ItemConfig[id] then
			card(nextOrder(), ITEM_EMOJI[ItemConfig[id].Category] or "🎁", "Shelf " .. i .. ": " .. ItemConfig[id].DisplayName, "Sells for 💰" .. salePrice(id), C(90, 170, 120), "Take back", C(255, 150, 170), function()
				Remotes.BayAction:FireServer("Remove", i)
			end)
		else
			local last = sf.Sold[i] and ItemConfig[sf.LastItems[i] or ""]
			card(nextOrder(), "⬜", "Shelf " .. i .. ": empty", last and ("Sold a " .. last.DisplayName .. "!") or "Put an item here below", C(170, 140, 170))
		end
	end
	-- items you own that can go on the shelf
	local owned = {}
	for _, bucket in pairs(data.Inventory) do
		for id, n in pairs(bucket) do if ItemConfig[id] and n > 0 then table.insert(owned, { Id = id, N = n }) end end
	end
	table.sort(owned, function(a, b) return ItemConfig[a.Id].Price < ItemConfig[b.Id].Price end)
	if #owned == 0 then
		card(nextOrder(), "🛒", "No items yet", "Buy supplies at the Supply Store, then sell them here", C(170, 140, 170))
	end
	for _, e in ipairs(owned) do
		local item = ItemConfig[e.Id]
		card(nextOrder(), ITEM_EMOJI[item.Category] or "🎁", item.DisplayName .. " x" .. e.N, ("Paid 💰%d · sells 💰%d"):format(item.Price, salePrice(e.Id)), nil, "Put on shelf", C(120, 215, 185), function()
			Remotes.BayAction:FireServer("Place", e.Id)
		end)
	end
end

local function openTab(tab)
	if not data then return end
	currentTab = tab
	panel.Header.Title.Text = TAB_TITLES[tab] or tab
	panel.Header.BackgroundColor3 = TAB_COLORS[tab]
	panel.Header.HeaderFill.BackgroundColor3 = TAB_COLORS[tab]
	panel.UIStroke.Color = TAB_COLORS[tab]
	clearList()
	builders[tab]()
	if not panel.Visible then panel.Visible = true; pop(panel) end
end

local function closePanel() panel.Visible = false; currentTab = nil end
panel.Header.Close.MouseButton1Click:Connect(closePanel)
for _, tab in ipairs({ "Pets", "Shop", "Index", "Tasks", "MyShop" }) do
	menu[tab .. "Button"].MouseButton1Click:Connect(function()
		pop(menu[tab .. "Button"])
		if currentTab == tab then closePanel() else openTab(tab) end
	end)
end

-- Server -> client ------------------------------------------------------------
Remotes.DataUpdate.OnClientEvent:Connect(function(newData, openPanel)
	if newData then
		data = newData
		refreshStats()
		if currentTab then openTab(currentTab) end
	end
	if openPanel then openTab(openPanel) end
end)

Remotes.ShopAction.OnClientEvent:Connect(function(action)
	if action == "Open" then openTab("Shop") end
end)

-- The server only fires this to the bay's real owner
Remotes:WaitForChild("OpenPersonalShop").OnClientEvent:Connect(function(bayName)
	openTab("MyShop")
end)

-- Hatch reveal -----------------------------------------------------------------
local hatch = gui.HatchPopup
Remotes.EggAction.OnClientEvent:Connect(function(action, info)
	if action ~= "Hatched" then return end
	hatch.Visible = true
	hatch.PetEmoji.Text = "🥚"
	hatch.Title.Text = "Hatching " .. info.EggName .. "..."
	hatch.Rarity.Text = ""
	hatch.NewTag.Visible = false
	hatch.UIStroke.Color = rarityColor(info.Rarity)
	pop(hatch)
	local scale = hatch.PetEmoji:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", hatch.PetEmoji)
	for i = 1, 6 do
		hatch.PetEmoji.Rotation = (i % 2 == 0) and 12 or -12
		task.wait(0.12)
	end
	hatch.PetEmoji.Rotation = 0
	hatch.PetEmoji.Text = PetConfig.Species[info.Species].Emoji
	scale.Scale = 0.2
	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	hatch.Burst.Rotation = 0
	TweenService:Create(hatch.Burst, TweenInfo.new(2.5), { Rotation = 180 }):Play()
	hatch.Title.Text = "You hatched a " .. info.Species .. "!"
	hatch.Rarity.Text = info.Rarity
	hatch.Rarity.TextColor3 = rarityColor(info.Rarity)
	hatch.NewTag.Visible = info.New
	task.wait(2.6)
	hatch.Visible = false
end)
