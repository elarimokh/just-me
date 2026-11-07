--[[ ShowcaseService  (Display mode)
	The 6 Gallery habitats are a rotating PUBLIC showcase, not personal slots.
	- Each player can feature up to 3 pets (PetService handles that list).
	- The server fills the habitats fairly: everyone gets 1 pet shown before anyone gets a 2nd.
	- Players who weren't shown last time go first next time.
	- Every ROTATE_SECONDS the whole showcase reshuffles; in between, new features fill
	  empty habitats right away and pets that leave are replaced.
	- Empty habitats show the shop's own pets.
	- Visitors can Admire a pet: the owner gets +1 Reputation and a message.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage.Remotes

local ShowcaseService = {}
local ROTATE_SECONDS = 120
local ADMIRE_COOLDOWN = 30

local slots = {}        -- { Model, PetCF, DefaultPet, DefaultText, Plate, Prompt, Owner, Rec, Shown }
local lastShown = {}    -- [userId] = os.clock() when last shown
local rotation = {}     -- [userId] = offset into that player's featured list
local admireTimes = {}  -- [admirer][petId] = time (per pet, so moving habitats can't reset it)

function ShowcaseService:Init(services) self.Services = services end

local function setPlate(slot, text)
	local label = slot.Plate and slot.Plate:FindFirstChildWhichIsA("SurfaceGui") and slot.Plate:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChildWhichIsA("TextLabel")
	if label then label.Text = text end
end

local function clearSlot(slot)
	if slot.Shown then slot.Shown:Destroy(); slot.Shown = nil end
	slot.Owner, slot.Rec = nil, nil
	if slot.DefaultPet then slot.DefaultPet.Parent = slot.Model end
	setPlate(slot, slot.DefaultText)
	if slot.Prompt then slot.Prompt.ObjectText = "Shop pet" end
end

function ShowcaseService:Assign(slot, player, rec)
	if slot.Shown then slot.Shown:Destroy() end
	if slot.DefaultPet then slot.DefaultPet.Parent = nil end
	local m = self.Services.PetAIService:MakeModel(rec, player.Name)
	local tag = m:FindFirstChild("NameTag"); if tag then tag:Destroy() end
	m.Name = "ShowcasePet"
	m:PivotTo(slot.PetCF)
	m.Parent = slot.Model
	slot.Shown, slot.Owner, slot.Rec = m, player, rec
	setPlate(slot, ("%s · %s · by %s"):format(rec.Nickname, rec.Rarity, player.DisplayName))
	if slot.Prompt then slot.Prompt.ObjectText = rec.Nickname .. " · by " .. player.DisplayName end
	lastShown[player.UserId] = os.clock()
end

-- Is this pet still allowed in the showcase?
function ShowcaseService:IsValid(player, petId, leaving)
	if not player or not player.Parent or player == leaving then return false end
	local data = self.Services.DataService:Get(player)
	return data ~= nil and data.Pets.Owned[petId] ~= nil and table.find(data.Pets.Displayed, petId) ~= nil
end

-- full = true: reshuffle everything (rotation). full = false: keep what's valid, fill gaps.
-- leaving = a player who is leaving right now (their pets come off display immediately).
function ShowcaseService:Refresh(full, leaving)
	local DS = self.Services.DataService
	local perPlayer, shown = {}, {}
	for _, slot in ipairs(slots) do
		if not full and slot.Rec and self:IsValid(slot.Owner, slot.Rec.PetId, leaving) then
			shown[slot.Rec.PetId] = true
			perPlayer[slot.Owner] = (perPlayer[slot.Owner] or 0) + 1
		else
			clearSlot(slot)
		end
	end
	-- Candidates: each player's featured pets, rotated so a different one leads each time
	local cands = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local data = player ~= leaving and DS:Get(player)
		if data and #data.Pets.Displayed > 0 then
			local list = {}
			local n = #data.Pets.Displayed
			local off = rotation[player.UserId] or 0
			for i = 1, n do
				local id = data.Pets.Displayed[((i - 1 + off) % n) + 1]
				if data.Pets.Owned[id] then table.insert(list, data.Pets.Owned[id]) end
			end
			table.insert(cands, { Player = player, List = list, Tie = math.random() })
		end
	end
	-- Least recently shown first (never shown = first in line)
	table.sort(cands, function(a, b)
		local la, lb = lastShown[a.Player.UserId] or 0, lastShown[b.Player.UserId] or 0
		if la ~= lb then return la < lb end
		return a.Tie < b.Tie
	end)
	-- Fairness between rotations: a player with nothing shown takes the place of
	-- someone's 2nd/3rd pet instead of waiting for the next rotation.
	if not full then
		local need, free = 0, 0
		for _, c in ipairs(cands) do if (perPlayer[c.Player] or 0) == 0 and #c.List > 0 then need += 1 end end
		for _, slot in ipairs(slots) do if not slot.Rec then free += 1 end end
		while free < need do
			local victim, most = nil, 1
			for _, slot in ipairs(slots) do
				local n = slot.Owner and (perPlayer[slot.Owner] or 0) or 0
				if slot.Rec and n > most then victim, most = slot, n end
			end
			if not victim then break end
			perPlayer[victim.Owner] -= 1
			shown[victim.Rec.PetId] = nil
			clearSlot(victim)
			free += 1
		end
	end
	local empty = {}
	for _, slot in ipairs(slots) do if not slot.Rec then table.insert(empty, slot) end end
	local round = 1
	while #empty > 0 and round <= 3 do
		for _, c in ipairs(cands) do
			if #empty == 0 then break end
			if (perPlayer[c.Player] or 0) < round then
				for _, rec in ipairs(c.List) do
					if not shown[rec.PetId] then
						self:Assign(table.remove(empty, 1), c.Player, rec)
						shown[rec.PetId] = true
						perPlayer[c.Player] = (perPlayer[c.Player] or 0) + 1
						break
					end
				end
			end
		end
		round += 1
	end
	if full then
		for _, c in ipairs(cands) do rotation[c.Player.UserId] = (rotation[c.Player.UserId] or 0) + 1 end
	end
end

-- Where is this player's pet right now? (for the client panel)
function ShowcaseService:IsShown(petId)
	for _, slot in ipairs(slots) do if slot.Rec and slot.Rec.PetId == petId then return true end end
	return false
end

function ShowcaseService:Admire(admirer, index)
	local slot = slots[index]
	if not slot then return end
	if not slot.Rec then
		Remotes.Notify:FireClient(admirer, "This is one of the shop's own pets. Feature yours from the Pets menu! ⭐", "pink")
		return
	end
	if slot.Owner == admirer then
		Remotes.Notify:FireClient(admirer, "That's your " .. slot.Rec.Nickname .. " on display! 💖", "pink")
		return
	end
	admireTimes[admirer] = admireTimes[admirer] or {}
	local petId = slot.Rec.PetId
	local last = admireTimes[admirer][petId]
	if last and os.clock() - last < ADMIRE_COOLDOWN then
		Remotes.Notify:FireClient(admirer, ("You can admire %s again in %ds 💖"):format(slot.Rec.Nickname, math.ceil(ADMIRE_COOLDOWN - (os.clock() - last))), "pink")
		return
	end
	admireTimes[admirer][petId] = os.clock()
	local data = self.Services.DataService:Get(slot.Owner)
	if data then data.Progression.Reputation += 1 end
	Remotes.Notify:FireClient(slot.Owner, ("%s admired your %s! +1 Reputation 💖"):format(admirer.DisplayName, slot.Rec.Nickname), "pink")
	Remotes.Notify:FireClient(admirer, "You admired " .. slot.Owner.DisplayName .. "'s " .. slot.Rec.Nickname .. " 💖", "pink")
end

function ShowcaseService:Start()
	local gallery = workspace.PetShopWorld.PetGallery.DisplaySlots
	for _, model in ipairs(gallery:GetChildren()) do
		local i = model:GetAttribute("SlotIndex")
		local default
		for _, c in ipairs(model:GetChildren()) do if c:IsA("Model") then default = c end end
		local plate = model:FindFirstChild("NamePlate")
		local label = plate and plate:FindFirstChildWhichIsA("SurfaceGui"):FindFirstChildWhichIsA("TextLabel")
		local slot = {
			Model = model, PetCF = default and default:GetPivot() or model.Cushion.CFrame * CFrame.new(0, 2, 0),
			DefaultPet = default, DefaultText = label and ("Shop pet · " .. (default and default:GetAttribute("Species") or "")) or "",
			Plate = plate, Prompt = model:FindFirstChild("DisplayPrompt", true),
		}
		slots[i] = slot
		setPlate(slot, slot.DefaultText)
		if slot.Prompt then
			slot.Prompt.ObjectText = "Shop pet"
			slot.Prompt.Triggered:Connect(function(player) self:Admire(player, i) end)
		end
	end
	task.spawn(function()
		while true do
			task.wait(ROTATE_SECONDS)
			self:Refresh(true)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		admireTimes[player] = nil
		task.defer(function() self:Refresh(false, player) end)
	end)
end

return ShowcaseService
