--[[ TaskService
	Shared shop jobs with personal rewards.
	- Public Supply Store shelves are UNLIMITED: always full, nobody restocks them,
	  so players never compete over shared stock. (Restocking now happens in each
	  player's own storefront - see BayService.)
	- Messes appear in the playground; anyone can clean them.
	- Serving a checkout customer: CustomerService pays exactly one player per customer.
	- Daily reward at Reception; daily challenge = finish 5 tasks today.
	The server checks the task is really available and applies per-player cooldowns.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local Remotes = ReplicatedStorage.Remotes

local TaskService = {}
local cooldowns = {} -- [player] = { [spotKey] = time }
local CHALLENGE_GOAL = 5
local MAX_MESSES = 3

local function today() return os.date("!%Y-%m-%d") end

function TaskService:Init(services) self.Services = services end

-- Seconds until this task/spot pays again for this player (0 = ready). Read-only.
function TaskService:CooldownLeft(player, taskId, spotKey)
	local cfg = EconomyConfig.Tasks[taskId]
	local last = cooldowns[player] and cooldowns[player][spotKey or taskId]
	if not cfg or not cfg.Cooldown or not last then return 0 end
	return math.max(0, cfg.Cooldown - (os.clock() - last))
end

-- Called by anything that completes a task (restock, clean, customer order)
function TaskService:Complete(player, taskId, spotKey, rewardOverride)
	local S = self.Services
	local cfg = EconomyConfig.Tasks[taskId]
	local data = S.DataService:Get(player)
	if not cfg or not data then return false end
	cooldowns[player] = cooldowns[player] or {}
	local k = spotKey or taskId
	local last = cooldowns[player][k]
	if cfg.Cooldown and last and os.clock() - last < cfg.Cooldown then
		Remotes.Notify:FireClient(player, ("Take a breather! Ready again in %ds"):format(math.ceil(cfg.Cooldown - (os.clock() - last))), "red")
		return false
	end
	cooldowns[player][k] = os.clock()
	local reward = rewardOverride or cfg.Reward
	S.CurrencyService:Add(player, "Coins", reward, taskId)
	S.CurrencyService:AddXP(player, cfg.XP or 0)
	data.Statistics.TotalTasksCompleted += 1
	data.Progression.Reputation += 1
	if data.Daily.TaskDate ~= today() then data.Daily.TaskDate = today(); data.Daily.TasksToday = 0; data.Daily.ChallengeDone = false end
	data.Daily.TasksToday += 1
	Remotes.Notify:FireClient(player, ("+%d Coins · nice work! ✨"):format(reward), "gold")
	-- companions celebrate with you (cosmetic: must never interrupt the reward flow)
	if S.PetAIService then
		local ok, err = pcall(S.PetAIService.Cheer, S.PetAIService, player)
		if not ok then warn("[TaskService] PetAIService:Cheer failed (reward kept): " .. tostring(err)) end
	end
	if not data.Daily.ChallengeDone and data.Daily.TasksToday >= CHALLENGE_GOAL then
		data.Daily.ChallengeDone = true
		local ch = EconomyConfig.Tasks.DailyChallenge
		S.CurrencyService:Add(player, "Coins", ch.Reward, "DailyChallenge")
		if ch.Gems then S.CurrencyService:Add(player, "Gems", ch.Gems, "DailyChallenge") end
		S.CurrencyService:AddXP(player, ch.XP)
		Remotes.Notify:FireClient(player, ("Daily challenge complete! +%d Coins, +%d Gems 🏆"):format(ch.Reward, ch.Gems or 0), "gold")
	end
	S.DataService:Push(player)
	return true
end

-- Public Supply Store shelves -------------------------------------------------
-- Unlimited stock: a customer browsing a public shelf always finds something and
-- never drains it. Kept as a function so CustomerService doesn't need to know.
function TaskService:UseStock(shelf, amount)
	return true
end

function TaskService:GetShelves() return workspace.PetShopWorld.SupplyStore.Shelves:GetChildren() end

-- Messes ---------------------------------------------------------------------
local function spawnMess(self)
	local zone = workspace.PetZones.PlaygroundZone
	local folder = workspace.PetShopWorld.PetPlayground:FindFirstChild("Messes")
	if #folder:GetChildren() >= MAX_MESSES then return end
	local pos = (zone.CFrame * CFrame.new((math.random() - 0.5) * zone.Size.X * 0.8, 0, (math.random() - 0.5) * zone.Size.Z * 0.8)).Position
	local mess = Instance.new("Part")
	mess.Name = "Mess"; mess.Shape = Enum.PartType.Cylinder; mess.Anchored = true; mess.CanCollide = false
	mess.Size = Vector3.new(0.15, 3.5, 3.5); mess.CFrame = CFrame.new(pos.X, 1.35, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	mess.Color = Color3.fromRGB(170, 215, 255); mess.Material = Enum.Material.Glass; mess.Transparency = 0.3
	local pp = Instance.new("ProximityPrompt")
	pp.Name = "CleanPrompt"; pp.ActionText = "Clean"; pp.ObjectText = "Spilled water bowl"; pp.HoldDuration = 1
	pp.MaxActivationDistance = 9; pp.RequiresLineOfSight = false; pp.Parent = mess
	pp.Triggered:Connect(function(player)
		if mess.Parent and self:Complete(player, "CleanPetArea", "Clean") then mess:Destroy() end
	end)
	mess.Parent = folder
end

function TaskService:Start()
	local S = self.Services
	-- Public shelves are always full and have no shared restock prompt or reward.
	for _, shelf in ipairs(self:GetShelves()) do
		local old = shelf:FindFirstChild("RestockPrompt", true)
		if old then old:Destroy() end
		for _, p in ipairs(shelf:GetChildren()) do if p:IsA("BasePart") then p.Transparency = 0 end end
	end

	local messes = Instance.new("Folder"); messes.Name = "Messes"; messes.Parent = workspace.PetShopWorld.PetPlayground
	task.spawn(function()
		spawnMess(self)
		while true do task.wait(35); spawnMess(self) end
	end)

	-- Daily reward at reception
	local talk = workspace.PetShopWorld.Lobby.ReceptionDesk:FindFirstChild("TalkPrompt", true)
	if talk then
		talk.Triggered:Connect(function(player)
			local data = S.DataService:Get(player)
			if not data then return end
			if data.Daily.LastClaimDate == today() then
				Remotes.Notify:FireClient(player, "You've already claimed today's gift. Come back tomorrow! 🎁", "pink")
				return
			end
			data.Daily.LastClaimDate = today()
			S.CurrencyService:Add(player, "Coins", EconomyConfig.DailyReward.Coins, "DailyReward")
			S.CurrencyService:Add(player, "Gems", EconomyConfig.DailyReward.Gems, "DailyReward")
			Remotes.Notify:FireClient(player, ("Daily gift: +%d Coins, +%d Gems 🎁"):format(EconomyConfig.DailyReward.Coins, EconomyConfig.DailyReward.Gems), "gold")
		end)
	end

	-- Boards open panels on the client
	local mz = workspace.PetShopWorld.Mezzanine
	for promptName, panel in pairs({ TaskPrompt = "Tasks", IndexPrompt = "Index" }) do
		local pp = mz:FindFirstChild(promptName, true)
		if pp then pp.Triggered:Connect(function(player) Remotes.DataUpdate:FireClient(player, nil, panel) end) end
	end
	for _, d in ipairs(mz:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "LockedPrompt" then
			d.Triggered:Connect(function(player) Remotes.Notify:FireClient(player, d.ObjectText:gsub(" %(opens later%)", "") .. " opens in a future update ✨", "lav") end)
		end
	end

	Players.PlayerRemoving:Connect(function(p) cooldowns[p] = nil end)
end

return TaskService
