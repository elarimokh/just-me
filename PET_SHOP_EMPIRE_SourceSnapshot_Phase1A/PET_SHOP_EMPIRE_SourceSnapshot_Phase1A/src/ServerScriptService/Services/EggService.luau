--[[ EggService
	Hatching. The server checks the egg exists, the player is standing at that egg,
	can afford it, then rolls the result. The client only ever asks.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PolicyService = game:GetService("PolicyService")
local EggConfig = require(ReplicatedStorage.Shared.Config.EggConfig)
local Remotes = ReplicatedStorage.Remotes

local EggService = {}
local rng = Random.new()
local lastHatch = {}
local HATCH_COOLDOWN = 1.5
local MAX_DISTANCE = 14
local policyCache = {}

-- Gem eggs count as paid random items IF Gems can ever be bought with Robux.
-- We check the policy now so the rule is already in place before that happens.
local function paidRandomRestricted(player)
	if policyCache[player] ~= nil then return policyCache[player] end
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	-- If the lookup fails, play it safe and treat the player as restricted.
	local restricted = (not ok) or (info and info.ArePaidRandomItemsRestricted) or false
	if ok then policyCache[player] = restricted end
	return restricted
end

-- Exact odds for one egg, as {Species, Rarity, Percent}, in config order.
function EggService:GetOdds(eggId)
	local egg = EggConfig[eggId]
	if not egg then return {} end
	local total = 0
	for _, d in ipairs(egg.Drops) do total += d.Weight end
	local out = {}
	for _, d in ipairs(egg.Drops) do table.insert(out, { Species = d.Species, Rarity = d.Rarity, Percent = d.Weight / total * 100 }) end
	return out
end

-- Floating odds board above each egg, built from EggConfig so it can never disagree with the real roll.
local RARITY_COLORS = { Common = Color3.fromRGB(150,150,165), Uncommon = Color3.fromRGB(70,180,100), Rare = Color3.fromRGB(60,130,230), Epic = Color3.fromRGB(150,80,230), Legendary = Color3.fromRGB(220,160,20) }
local function buildOddsBoard(stand, eggId, odds)
	local egg = EggConfig[eggId]
	local old = stand:FindFirstChild("OddsBoard", true); if old then old:Destroy() end
	local bb = Instance.new("BillboardGui")
	bb.Name = "OddsBoard"; bb.Size = UDim2.fromOffset(190, 40 + #odds * 22); bb.StudsOffset = Vector3.new(0, 6.5, 0)
	bb.MaxDistance = 28; bb.Adornee = stand:FindFirstChild("Egg"); bb.Parent = stand
	local f = Instance.new("Frame", bb); f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = Color3.new(1, 1, 1); f.BackgroundTransparency = 0.08
	Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
	local st = Instance.new("UIStroke", f); st.Color = Color3.fromRGB(255, 182, 203); st.Thickness = 2
	local list = Instance.new("UIListLayout", f); list.Padding = UDim.new(0, 2); list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local pad = Instance.new("UIPadding", f); pad.PaddingTop = UDim.new(0, 6)
	local function line(text, color, h)
		local l = Instance.new("TextLabel", f); l.Size = UDim2.new(1, -16, 0, h); l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne; l.TextScaled = true; l.Text = text; l.TextColor3 = color
	end
	line(egg.DisplayName .. " · " .. egg.Price .. " " .. egg.Currency, Color3.fromRGB(120, 80, 110), 24)
	for _, o in ipairs(odds) do
		line(("%s (%s) %g%%"):format(o.Species, o.Rarity, math.floor(o.Percent * 10 + 0.5) / 10), RARITY_COLORS[o.Rarity] or Color3.new(0, 0, 0), 18)
	end
end

function EggService:Init(services) self.Services = services end

local function findStand(eggId)
	local stands = workspace.PetShopWorld.EggHatchery.EggStands
	for _, s in ipairs(stands:GetChildren()) do
		if s:GetAttribute("EggId") == eggId then return s end
	end
end

local function roll(drops)
	local total = 0
	for _, d in ipairs(drops) do total += d.Weight end
	local r = rng:NextNumber() * total
	for _, d in ipairs(drops) do
		r -= d.Weight
		if r <= 0 then return d end
	end
	return drops[#drops]
end

function EggService:Hatch(player, eggId)
	local S = self.Services
	local egg = type(eggId) == "string" and EggConfig[eggId]
	if not egg then return false, "That egg doesn't exist" end
	local stand = findStand(eggId)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not stand or not hrp or (hrp.Position - stand:GetPivot().Position).Magnitude > MAX_DISTANCE then
		return false, "Walk up to the egg to hatch it"
	end
	if lastHatch[player] and os.clock() - lastHatch[player] < HATCH_COOLDOWN then return false end
	if egg.Currency == "Gems" and paidRandomRestricted(player) then
		return false, "This egg isn't available in your region. Try a Coin egg instead!"
	end
	if not S.CurrencyService:Spend(player, egg.Currency, egg.Price, "Hatch " .. eggId) then
		return false, ("You need %d %s for the %s"):format(egg.Price, egg.Currency, egg.DisplayName)
	end
	lastHatch[player] = os.clock()
	local drop = roll(egg.Drops)
	local data = S.DataService:Get(player)
	local isNewSpecies = not data.Pets.Discovered[drop.Species]
	local rec = S.PetService:Grant(player, drop.Species, drop.Rarity)
	data.Statistics.TotalHatched += 1
	S.CurrencyService:AddXP(player, 20)
	S.DataService:SaveSoon(player) -- a hatch is a purchase: record it promptly
	Remotes.EggAction:FireClient(player, "Hatched", { EggName = egg.DisplayName, Species = rec.Species, Rarity = rec.Rarity, PetId = rec.PetId, New = isNewSpecies })
	return true
end

function EggService:Start()
	-- In-world prompts (fire on the server, so proximity is already enforced)
	for _, stand in ipairs(workspace.PetShopWorld.EggHatchery.EggStands:GetChildren()) do
		buildOddsBoard(stand, stand:GetAttribute("EggId"), self:GetOdds(stand:GetAttribute("EggId")))
		local prompt = stand:FindFirstChild("HatchPrompt", true)
		-- price plate + prompt always show the config price
		local cfg = EggConfig[stand:GetAttribute("EggId")]
		local priceText = (cfg.Currency == "Coins") and (string.format("%d", cfg.Price):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") .. " Coins") or (cfg.Price .. " Gems")
		if prompt then prompt.ActionText = "Hatch (" .. priceText .. ")" end
		local plate = stand:FindFirstChild("PricePlate")
		local label = plate and plate:FindFirstChildWhichIsA("SurfaceGui") and plate:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChildWhichIsA("TextLabel")
		if label then label.Text = cfg.DisplayName .. " · " .. priceText end
		if prompt then
			prompt.Triggered:Connect(function(player)
				local ok, msg = self:Hatch(player, stand:GetAttribute("EggId"))
				if not ok and msg then Remotes.Notify:FireClient(player, msg, "red") end
			end)
		end
	end
	-- Remote path (for an egg menu later)
	Remotes.EggAction.OnServerEvent:Connect(function(player, action, eggId)
		if action ~= "Hatch" or not self.Services.CurrencyService:Allow(player) then return end
		local ok, msg = self:Hatch(player, eggId)
		if not ok and msg then Remotes.Notify:FireClient(player, msg, "red") end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p) lastHatch[p] = nil; policyCache[p] = nil end)
end

return EggService
