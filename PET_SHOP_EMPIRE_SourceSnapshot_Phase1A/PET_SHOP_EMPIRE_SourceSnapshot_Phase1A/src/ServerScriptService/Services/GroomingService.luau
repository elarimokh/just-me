--[[ GroomingService  (server)
	Floor 2 Grooming Salon: Wash / Brush / Dry stations.

	Flow: player triggers a station prompt -> server checks everything -> the player's
	equipped pet is placed on the station (by PetAIService) -> short timed activity with
	station effects -> server pays through TaskService ("Groom" task, per-activity cooldown).

	The client never sends a pet, a reward or a result. The only client message is "Cancel".
	Checks: pet is owned + equipped by this player, station is free, player is close when
	starting and stays close the whole time, one activity per player, cooldown not running.
	Cancelling, walking away, unequipping, respawning or leaving = no reward.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage.Remotes
local Cfg = require(ReplicatedStorage.Shared.Config.GroomingConfig)
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)

local GroomingService = {}
local sessions = {} -- [player] = session
local busy = {}     -- [station model] = player
local lastPet = {}  -- [player] = petId groomed last (players with 2 pets take turns)

function GroomingService:Init(services) self.Services = services end

local function notify(player, msg, color) Remotes.Notify:FireClient(player, msg, color or "pink") end

local function setFx(station, on)
	for _, d in ipairs(station:GetDescendants()) do
		if d:IsA("ParticleEmitter") and d.Name ~= "DoneBurst" then d.Enabled = on end
	end
	-- visual flag only: clients animate the station props (brush strokes, dryer light)
	station:SetAttribute("Active", on)
	local prompt = station.PromptPart:FindFirstChild("GroomPrompt")
	if prompt then prompt.Enabled = not on end -- a busy station can't be started by anyone else
end

local function rootPart(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function alive(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function near(player, station, dist)
	local hrp = rootPart(player)
	return hrp ~= nil and alive(player) and (hrp.Position - station.PromptPart.Position).Magnitude <= dist
end

-- Which of the player's equipped pets goes on the station (never trusts the client)
function GroomingService:PickPet(player)
	local data = self.Services.DataService:Get(player)
	if not data then return nil end
	local eq = {}
	for _, id in ipairs(data.Pets.Equipped) do if data.Pets.Owned[id] then table.insert(eq, id) end end
	if #eq == 0 then return nil end
	if #eq > 1 and eq[1] == lastPet[player] then return eq[2], data.Pets.Owned[eq[2]] end
	return eq[1], data.Pets.Owned[eq[1]]
end

function GroomingService:StillValid(player, s)
	if sessions[player] ~= s or not player.Parent then return false, nil end
	if not near(player, s.Station, Cfg.MaxDistance) then return false, "moved" end
	local data = self.Services.DataService:Get(player)
	if not data or not data.Pets.Owned[s.PetId] or not table.find(data.Pets.Equipped, s.PetId) then return false, "pet" end
	return true
end

function GroomingService:Begin(player, station)
	local S = self.Services
	if not S.CurrencyService:Allow(player) then return end
	if sessions[player] then notify(player, "You're already grooming a pet ✨") return end
	if busy[station] then notify(player, "Someone is using this station. Try another one!") return end
	if not near(player, station, Cfg.StartDistance) then return end
	local kind = station:GetAttribute("Kind")
	local act = Cfg.Activities[kind]
	if not act then return end
	local petId, rec = self:PickPet(player)
	if not petId then notify(player, "Bring a pet! Equip one from the Pets menu 🐶") return end
	local left = S.TaskService:CooldownLeft(player, "Groom", "Groom_" .. kind)
	if left > 0 then notify(player, ("%s is ready again in %ds ✨"):format(act.Label, math.ceil(left))) return end

	-- each station's PetSpot is authored with the exact position AND facing that fits the
	-- station (along the tub, out of the dryer opening, toward the room on the table),
	-- measured so no species clips. PetAIService still does the actual placement.
	local cf = station.PetSpot.CFrame
	if not S.PetAIService:SetStation(player, petId, cf) then
		notify(player, "Your pet needs to be following you first 🐾") return
	end

	local s = { Station = station, Kind = kind, PetId = petId, Ends = os.clock() + act.Duration }
	sessions[player] = s
	busy[station] = player
	setFx(station, true)
	-- visual flag only: PetAnimationController plays the matching reaction (never moves the pet)
	local model = S.PetAIService:GetModel(player, petId)
	if model then model:SetAttribute("GroomFx", kind) end
	Remotes.GroomAction:FireClient(player, "Begin", {
		Kind = kind, Label = act.Label, Emoji = act.Emoji, Duration = act.Duration,
		PetName = rec.Nickname, Species = rec.Species,
		Station = station, -- visual only: lets the client frame the camera on the pet
	})

	task.spawn(function()
		while os.clock() < s.Ends do
			task.wait(0.25)
			local ok, why = self:StillValid(player, s)
			if not ok then
				if sessions[player] == s then self:Stop(player, why or "cancel") end
				return
			end
		end
		if sessions[player] == s then self:Stop(player, nil, true) end
	end)
end

-- Ends the activity. completed = true only from the server's own timer above.
function GroomingService:Stop(player, reason, completed)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	busy[s.Station] = nil
	setFx(s.Station, false)
	local model = self.Services.PetAIService:GetModel(player, s.PetId)
	if model then model:SetAttribute("GroomFx", nil) end
	self.Services.PetAIService:SetStation(player, s.PetId, nil)
	lastPet[player] = s.PetId
	if not player.Parent then return end
	local act = Cfg.Activities[s.Kind]
	local paid = false
	if completed then
		-- one reward per completed activity; TaskService applies the per-activity cooldown
		paid = self.Services.TaskService:Complete(player, "Groom", "Groom_" .. s.Kind)
		local data = self.Services.DataService:Get(player)
		if paid and data then data.Statistics.TotalPetsGroomed = (data.Statistics.TotalPetsGroomed or 0) + 1 end
		-- completion sparkle burst at the station (everyone sees it)
		local burst = s.Station:FindFirstChild("DoneBurst", true)
		if burst then burst:Emit(36) end
	end
	-- reward numbers are sent only after the server has actually paid
	local reward = paid and EconomyConfig.Tasks.Groom or nil
	Remotes.GroomAction:FireClient(player, "End", {
		Completed = completed == true, Paid = paid, Reason = reason, Done = act and act.Done,
		Coins = reward and reward.Reward or nil, XP = reward and reward.XP or nil,
	})
	if reason == "moved" then notify(player, "You walked away, so grooming stopped. Come back to try again!", "red") end
end

function GroomingService:Start()
	local world = workspace:WaitForChild("PetShopWorld")
	local floor2 = world:FindFirstChild("Floor2")
	local salon = floor2 and floor2:FindFirstChild("GroomingSalon")
	local stations = salon and salon:FindFirstChild("Stations")
	if not stations then warn("[GroomingService] no Grooming Salon stations found") return end
	for _, station in ipairs(stations:GetChildren()) do
		local prompt = station:FindFirstChild("PromptPart") and station.PromptPart:FindFirstChild("GroomPrompt")
		if prompt and station:FindFirstChild("PetSpot") then
			setFx(station, false)
			prompt.Triggered:Connect(function(player) self:Begin(player, station) end)
		end
	end
	Remotes.GroomAction.OnServerEvent:Connect(function(player, action)
		if action == "Cancel" and sessions[player] then self:Stop(player, "cancel") end
	end)
	local function hook(player)
		player.CharacterRemoving:Connect(function() self:Stop(player, "respawn") end)
		-- dying stops grooming at once (the body stays for a few seconds before respawn)
		local function onChar(char)
			local hum = char:WaitForChild("Humanoid", 10)
			if hum then hum.Died:Connect(function() self:Stop(player, "respawn") end) end
		end
		player.CharacterAdded:Connect(onChar)
		if player.Character then task.spawn(onChar, player.Character) end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	Players.PlayerRemoving:Connect(function(player)
		self:Stop(player, "left")
		lastPet[player] = nil
	end)
end

return GroomingService
