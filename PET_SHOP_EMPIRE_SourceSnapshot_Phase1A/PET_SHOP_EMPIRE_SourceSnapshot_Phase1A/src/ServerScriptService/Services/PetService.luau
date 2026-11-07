--[[ PetService
	Pet ownership, equipping and unequipping. Every request is checked on the server:
	the pet must belong to the player, a slot must be free, and the pet can't be assigned twice.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local Remotes = ReplicatedStorage.Remotes

local PetService = {}

function PetService:Init(services) self.Services = services end

function PetService:NewRecord(species, rarity)
	return {
		PetId = HttpService:GenerateGUID(false),
		Species = species, Rarity = rarity or "Common", Variant = "Normal",
		Level = 1, XP = 0, Behavior = "Companion", Equipped = false,
		Nickname = PetConfig.Species[species].DisplayName, AcquiredAt = os.time(),
	}
end

function PetService:Grant(player, species, rarity)
	local data = self.Services.DataService:Get(player)
	if not data or not PetConfig.Species[species] then return nil end
	local rec = self:NewRecord(species, rarity)
	data.Pets.Owned[rec.PetId] = rec
	data.Pets.Discovered[species] = true
	self.Services.DataService:Push(player)
	return rec
end

function PetService:Equip(player, petId)
	local data = self.Services.DataService:Get(player)
	if not data or type(petId) ~= "string" or #petId > 64 then return false, "Invalid pet" end
	local rec = data.Pets.Owned[petId]
	if not rec then return false, "You don't own that pet" end
	if table.find(data.Pets.Equipped, petId) then return false, "Already equipped" end
	if #data.Pets.Equipped >= PetConfig.Limits.MaxEquipped then return false, "Companion slots full (" .. PetConfig.Limits.MaxEquipped .. ")" end
	-- Spawn first: the saved data only says "equipped" if the companion is really in the world.
	if not self.Services.PetAIService:SpawnCompanion(player, rec) then
		return false, "Couldn't summon " .. tostring(rec.Nickname) .. " right now. Please try again."
	end
	-- A pet is either a companion or featured in the Gallery, never both: equipping un-features it.
	local featuredAt = table.find(data.Pets.Displayed, petId)
	if featuredAt then
		local oldBehavior = rec.Behavior
		local ok, err = pcall(self.Unfeature, self, player, petId, true)
		if not ok then
			-- Roll back to exactly how it was: no companion, still featured.
			warn("[PetService] Unfeature failed during Equip, rolled back: " .. tostring(err))
			self.Services.PetAIService:Despawn(player, petId)
			if not table.find(data.Pets.Displayed, petId) then
				table.insert(data.Pets.Displayed, math.min(featuredAt, #data.Pets.Displayed + 1), petId)
			end
			rec.Behavior = oldBehavior
			self.Services.DataService:Push(player)
			return false, "Couldn't summon " .. tostring(rec.Nickname) .. " right now. Please try again."
		end
	end
	table.insert(data.Pets.Equipped, petId)
	rec.Equipped = true
	self.Services.DataService:Push(player)
	return true
end

function PetService:Unequip(player, petId)
	local data = self.Services.DataService:Get(player)
	if not data or type(petId) ~= "string" then return false, "Invalid pet" end
	local idx = table.find(data.Pets.Equipped, petId)
	if not idx then return false, "Not equipped" end
	table.remove(data.Pets.Equipped, idx)
	if data.Pets.Owned[petId] then data.Pets.Owned[petId].Equipped = false end
	self.Services.PetAIService:Despawn(player, petId)
	self.Services.DataService:Push(player)
	return true
end

-- Display mode: feature a pet for the shared Gallery showcase (max 3 per player).
function PetService:Feature(player, petId)
	local data = self.Services.DataService:Get(player)
	if not data or type(petId) ~= "string" or #petId > 64 then return false, "Invalid pet" end
	local rec = data.Pets.Owned[petId]
	if not rec then return false, "You don't own that pet" end
	if table.find(data.Pets.Displayed, petId) then return false, "Already featured" end
	if #data.Pets.Displayed >= PetConfig.Limits.MaxDisplayed then
		return false, "You can feature up to " .. PetConfig.Limits.MaxDisplayed .. " pets"
	end
	if table.find(data.Pets.Equipped, petId) then self:Unequip(player, petId) end
	table.insert(data.Pets.Displayed, petId)
	rec.Behavior = "Display"
	self.Services.ShowcaseService:Refresh(false)
	local msg = self.Services.ShowcaseService:IsShown(petId)
		and rec.Nickname .. " is on display in the Pet Gallery now! ⭐"
		or rec.Nickname .. " is featured! It'll rotate into the Gallery soon ⭐"
	Remotes.Notify:FireClient(player, msg, "gold")
	self.Services.DataService:Push(player)
	return true
end

function PetService:Unfeature(player, petId, quiet)
	local data = self.Services.DataService:Get(player)
	if not data or type(petId) ~= "string" then return false, "Invalid pet" end
	local idx = table.find(data.Pets.Displayed, petId)
	if not idx then return false, "Not featured" end
	table.remove(data.Pets.Displayed, idx)
	if data.Pets.Owned[petId] then data.Pets.Owned[petId].Behavior = "Companion" end
	self.Services.ShowcaseService:Refresh(false)
	if not quiet then self.Services.DataService:Push(player) end
	return true
end

function PetService:Start()
	local DataService = self.Services.DataService

	-- New players get a starter puppy; returning players get their equipped pets back.
	DataService.Loaded.Event:Connect(function(player, data, isNew)
		data = DataService:Get(player) or data -- Loaded passes a copy; use the real profile
		if next(data.Pets.Owned) == nil then
			local rec = self:Grant(player, PetConfig.StarterPet, "Common")
			if rec then
				self:Equip(player, rec.PetId)
				Remotes.Notify:FireClient(player, "Welcome to Pet Shop Empire! Meet your new puppy 🐶", "pink")
			end
		else
			-- clean any stale ids, then respawn equipped companions
			local valid = {}
			for _, id in ipairs(data.Pets.Equipped) do
				if data.Pets.Owned[id] and #valid < PetConfig.Limits.MaxEquipped then table.insert(valid, id) end
			end
			-- only pets that really spawned stay equipped, so data and world never disagree
			local spawned, dropped = {}, {}
			for _, id in ipairs(valid) do
				local rec = data.Pets.Owned[id]
				if self.Services.PetAIService:SpawnCompanion(player, rec) then
					table.insert(spawned, id)
				else
					rec.Equipped = false
					table.insert(dropped, tostring(rec.Nickname))
				end
			end
			data.Pets.Equipped = spawned
			if #dropped > 0 then
				Remotes.Notify:FireClient(player, table.concat(dropped, ", ") .. " couldn't join you this time. Re-equip from your pets.", "red")
				self.Services.DataService:Push(player)
			end
		end
		-- clean featured list (owned, not equipped, max 3), then let the showcase use it
		local featured = {}
		for _, id in ipairs(data.Pets.Displayed) do
			if data.Pets.Owned[id] and not table.find(data.Pets.Equipped, id) and #featured < PetConfig.Limits.MaxDisplayed then table.insert(featured, id) end
		end
		data.Pets.Displayed = featured
		task.defer(function() self.Services.ShowcaseService:Refresh(false) end)
	end)

	Remotes.PetAction.OnServerEvent:Connect(function(player, action, petId)
		if not self.Services.CurrencyService:Allow(player) then return end
		local ok, msg
		if action == "Equip" then ok, msg = self:Equip(player, petId)
		elseif action == "Unequip" then ok, msg = self:Unequip(player, petId)
		elseif action == "Feature" then ok, msg = self:Feature(player, petId)
		elseif action == "Unfeature" then ok, msg = self:Unfeature(player, petId)
		else return end
		if not ok and msg then Remotes.Notify:FireClient(player, msg, "red") end
	end)

	game:GetService("Players").PlayerRemoving:Connect(function(player)
		self.Services.PetAIService:DespawnAll(player)
	end)
end

return PetService
