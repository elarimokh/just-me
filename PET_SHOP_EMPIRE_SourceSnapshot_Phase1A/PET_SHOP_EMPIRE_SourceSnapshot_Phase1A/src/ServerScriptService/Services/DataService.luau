--[[ DataService
	Load, validate, migrate and save player profiles.
	- Profiles live in server memory while the player is here.
	- Saves use UpdateAsync with a session lock so two servers never overwrite each other.
	- If a profile can't load, the player is NOT given a blank profile that could overwrite real data:
	  in a live server they are kicked with a retry message; in Studio they get a temporary,
	  never-saved profile so you can still test.
	Tip: develop in a separate test experience so test data never touches real players.
]]
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

local STORE_NAME = "PetShopEmpire_Profiles_v1"
local DATA_VERSION = 1
local AUTOSAVE_INTERVAL = 120
local LOCK_STALE_AFTER = 300 -- seconds without a save before another server may take the lock
local MAX_ATTEMPTS = 4
local SAVE_ATTEMPTS = 3
local CRITICAL_SAVE_GAP = 15 -- min seconds between "save now" requests per player (purchases, Gem spends)

-- TESTING ONLY: set true to make every profile load fail, so you can confirm
-- the game never starts (or saves) a blank profile. Live servers kick; Studio uses a temp profile.
local SIMULATE_LOAD_FAILURE = false

local DataService = {}
DataService.Profiles = {}   -- [player] = { Data = table, CanSave = bool }
DataService.Loaded = Instance.new("BindableEvent") -- fires (player, data, isNew)

local store
do
	local ok, result = pcall(function() return DataStoreService:GetDataStore(STORE_NAME) end)
	if ok then store = result else warn("[DataService] DataStore unavailable:", result) end
end

local function defaultData()
	return {
		DataVersion = DATA_VERSION,
		Currency = { Coins = EconomyConfig.StartingCoins, Gems = EconomyConfig.StartingGems },
		Progression = { Level = 1, XP = 0, Reputation = 0 },
		Pets = { Owned = {}, Equipped = {}, Displayed = {}, Discovered = {} },
		Inventory = { Food = {}, Toys = {}, Accessories = {}, Care = {}, Furniture = {} },
		Shop = {
			UnlockedAreas = { "MainHall" }, Decorations = {}, SelectedTheme = "Default", LastBay = "",
			-- personal storefront contents: saved with the player, rebuilt in whatever bay they get
			Storefront = { Slots = { "", "", "", "", "", "" }, LastItems = { "", "", "", "", "", "" }, Sold = { false, false, false, false, false, false }, Sales = 0, Earned = 0 },
		},
		Statistics = { TotalHatched = 0, TotalCustomersServed = 0, TotalTasksCompleted = 0, TotalCoinsEarned = 0, PlaySeconds = 0 },
		Settings = { Music = true, SFX = true, PetEffects = true },
		Daily = { LastClaimDate = "", TaskDate = "", TasksToday = 0, ChallengeDone = false },
		Purchases = { OwnedCosmetics = {}, OwnedPasses = {} },
	}
end

-- Fill in any keys a newer version added, without touching existing values.
local function reconcile(target, template)
	for k, v in pairs(template) do
		if target[k] == nil then
			target[k] = (type(v) == "table") and table.clone(v) or v
		elseif type(v) == "table" and type(target[k]) == "table" and next(v) ~= nil and #v == 0 then
			reconcile(target[k], v)
		end
	end
end

local function migrate(data)
	data.DataVersion = data.DataVersion or 1
	-- Example for later: if data.DataVersion < 2 then ...; data.DataVersion = 2 end
	reconcile(data, defaultData())
	return data
end

local function key(player) return "Player_" .. player.UserId end

local function loadProfile(player)
	if SIMULATE_LOAD_FAILURE then return nil, "simulated failure (SIMULATE_LOAD_FAILURE = true)" end
	if not store then return nil, "no store" end
	local jobId = game.JobId ~= "" and game.JobId or "Studio"
	for attempt = 1, MAX_ATTEMPTS do
		local lockedByOther = false
		local ok, result = pcall(function()
			return store:UpdateAsync(key(player), function(old)
				old = old or { Data = nil, Lock = nil }
				local lock = old.Lock
				if lock and lock.JobId ~= jobId and (os.time() - (lock.Time or 0)) < LOCK_STALE_AFTER then
					lockedByOther = true
					return nil -- cancel write
				end
				old.Lock = { JobId = jobId, Time = os.time() }
				return old
			end)
		end)
		if ok and result and not lockedByOther then
			local isNew = result.Data == nil
			return migrate(result.Data or defaultData()), nil, isNew
		end
		local reason = lockedByOther and "profile in use by another server" or tostring(result)
		warn(("[DataService] Load attempt %d for %s failed: %s"):format(attempt, player.Name, reason))
		task.wait(lockedByOther and 6 or 2 ^ attempt)
		if not player.Parent then return nil, "left" end
	end
	return nil, "failed after retries"
end

function DataService:Save(player, release)
	local profile = self.Profiles[player]
	if profile and self.Services.EconomyTracker then
		-- play-time telemetry must never stop a save
		local ok, err = pcall(self.Services.EconomyTracker.Accrue, self.Services.EconomyTracker, player)
		if not ok then warn("[DataService] EconomyTracker:Accrue failed (save continues): " .. tostring(err)) end
	end
	if not profile or not profile.CanSave or not store then return false end
	local jobId = game.JobId ~= "" and game.JobId or "Studio"
	-- Controlled retries: Roblox's DataStore sometimes returns temporary errors (e.g. 502).
	-- Try up to SAVE_ATTEMPTS times with a short backoff before giving up.
	local ok, err
	for attempt = 1, SAVE_ATTEMPTS do
		ok, err = pcall(function()
			store:UpdateAsync(key(player), function(old)
				old = old or {}
				if old.Lock and old.Lock.JobId ~= jobId then
					return nil -- someone else owns this profile now; never overwrite
				end
				old.Data = profile.Data
				old.Lock = (not release) and { JobId = jobId, Time = os.time() } or nil
				return old
			end)
		end)
		if ok then break end
		warn(("[DataService] Save attempt %d/%d failed for %s: %s"):format(attempt, SAVE_ATTEMPTS, player.Name, tostring(err)))
		if attempt < SAVE_ATTEMPTS then task.wait(attempt * 1.5) end
	end
	if not ok then warn("[DataService] Save FAILED for", player.Name, "after", SAVE_ATTEMPTS, "attempts") end
	return ok
end

-- Save soon after something important (purchase, Gem spend), without spamming DataStore.
function DataService:SaveSoon(player)
	local profile = self.Profiles[player]
	if not profile or profile.SaveQueued then return end
	local wait = math.max(0, CRITICAL_SAVE_GAP - (os.clock() - (profile.LastSave or 0)))
	profile.SaveQueued = true
	task.delay(wait, function()
		if self.Profiles[player] ~= profile then return end
		profile.SaveQueued = false
		profile.LastSave = os.clock()
		self:Save(player, false)
	end)
end

function DataService:Get(player)
	local p = self.Profiles[player]
	return p and p.Data
end

-- Send the latest profile to that player's client (HUD).
function DataService:Push(player)
	local data = self:Get(player)
	if data then ReplicatedStorage.Remotes.DataUpdate:FireClient(player, data) end
end

function DataService:Init(services) self.Services = services end

function DataService:Start()
	local function onJoin(player)
		local data, err, isNew = loadProfile(player)
		if not player.Parent then return end
		local canSave = data ~= nil
		if not data then
			if RunService:IsStudio() then
				warn("[DataService] Using a temporary profile (not saved). Turn on Studio API access in Game Settings > Security to test saving. Reason:", err)
				data, isNew = migrate(defaultData()), true
			else
				player:Kick("Your pet shop data couldn't load right now. Please rejoin in a minute - your progress is safe.")
				return
			end
		end
		self.Profiles[player] = { Data = data, CanSave = canSave, LastSave = os.clock(), Leaving = false }
		-- Staggered autosave: each player gets their own random offset so saves never pile up together.
		local profile = self.Profiles[player]
		task.spawn(function()
			task.wait(math.random() * AUTOSAVE_INTERVAL)
			while self.Profiles[player] == profile do
				if os.clock() - (profile.LastSave or 0) >= AUTOSAVE_INTERVAL * 0.5 then
					profile.LastSave = os.clock()
					self:Save(player, false)
				end
				task.wait(AUTOSAVE_INTERVAL)
			end
		end)
		player:SetAttribute("DataLoaded", true)
		self.Loaded:Fire(player, data, isNew)
		self:Push(player)
		if not canSave then
			-- Make it obvious in Studio that this session's progress won't be kept
			task.delay(3, function()
				if player.Parent then
					ReplicatedStorage.Remotes.Notify:FireClient(player, "⚠️ Test mode: progress is NOT saved. Publish the place + turn on API access to test saving.", "red")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(onJoin, p) end

	Players.PlayerRemoving:Connect(function(player)
		local profile = self.Profiles[player]
		if profile then profile.Leaving = true end -- BindToClose won't save this one a second time
		-- the leave report must never stop the final save
		local ok, err = pcall(function() self.Services.EconomyTracker:OnLeave(player) end)
		if not ok then warn("[DataService] EconomyTracker:OnLeave failed (final save continues): " .. tostring(err)) end
		self:Save(player, true)
		self.Profiles[player] = nil
	end)

	game:BindToClose(function()
		local pending = 0
		for player, profile in pairs(self.Profiles) do
			if not profile.Leaving then
				profile.Leaving = true
				pending += 1
				task.spawn(function() self:Save(player, true); pending -= 1 end)
			end
		end
		-- also wait for saves already started by PlayerRemoving (they clear the profile when done)
		local t = os.clock()
		while (pending > 0 or next(self.Profiles) ~= nil) and os.clock() - t < 25 do task.wait(0.2) end
	end)
end

return DataService
