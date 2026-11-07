--[[ PetAIService
	A small state machine for pets:
	  Companion: FOLLOW_OWNER (hops along behind) <-> IDLE (sits and looks at owner),
	             RETURN_TO_OWNER (teleports back if too far away).
	  Free-roam: WALK to a random point inside its zone -> IDLE/PLAY -> WALK ...
	Pets are anchored and moved with CFrames, so there is no physics cost and no
	pathfinding every frame. Targets are short and nearby.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)

local PetAIService = {}
local active = {}   -- [player] = { [petId] = pet }
local roamers = {}  -- list of free-roam pets
local GROUND_OFFSET = 1.4

local folder = workspace:FindFirstChild("ActivePets") or Instance.new("Folder")
folder.Name = "ActivePets"; folder.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function rarityColor(name)
	for _, r in ipairs(PetConfig.Rarities) do if r.Name == name then return r.Color end end
	return Color3.new(1, 1, 1)
end

local function groundY(pos, fallback)
	local ignore = { folder }
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), rayParams)
	return hit and hit.Position.Y or fallback
end

local function makeModel(rec, ownerName)
	local template = ServerStorage.PetModels:FindFirstChild(PetConfig.Species[rec.Species].Model)
	local m = template:Clone()
	m.Name = rec.PetId
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- all parts reach clients together (needed for animation)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
	end
	m:SetAttribute("Species", rec.Species)
	m:SetAttribute("Rarity", rec.Rarity)
	m:SetAttribute("Owner", ownerName)
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"; bb.Size = UDim2.fromOffset(160, 44); bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.AlwaysOnTop = false; bb.MaxDistance = 60; bb.Adornee = m.PrimaryPart; bb.Parent = m
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.6, 0); name.BackgroundTransparency = 1; name.Font = Enum.Font.FredokaOne
	name.Text = rec.Nickname; name.TextScaled = true; name.TextColor3 = Color3.new(1, 1, 1); name.Parent = bb
	local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromRGB(120, 80, 110); st.Parent = name
	local rar = Instance.new("TextLabel")
	rar.Size = UDim2.new(1, 0, 0.4, 0); rar.Position = UDim2.fromScale(0, 0.6); rar.BackgroundTransparency = 1
	rar.Font = Enum.Font.FredokaOne; rar.Text = rec.Rarity; rar.TextScaled = true; rar.TextColor3 = rarityColor(rec.Rarity); rar.Parent = bb
	local st2 = Instance.new("UIStroke"); st2.Thickness = 1.5; st2.Color = Color3.fromRGB(60, 50, 70); st2.Parent = rar
	return m
end

function PetAIService:Init(services) self.Services = services end

-- Used by ShowcaseService to put a player's pet in a Gallery habitat
function PetAIService:MakeModel(rec, ownerName) return makeModel(rec, ownerName) end

-- Happy reaction: PetAnimationController (client) plays it when HappyAt changes.
-- Only sets an attribute; it never moves the pet.
function PetAIService:Cheer(player, petId)
	local list = active[player]
	if not list then return end
	local now = workspace:GetServerTimeNow()
	for id, pet in pairs(list) do
		if not petId or id == petId then pet.Model:SetAttribute("HappyAt", now) end
	end
end

local PET_COOLDOWN = 2
local function addPetPrompt(self, player, model, rec)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PetPrompt"; prompt.ActionText = "Pet"; prompt.ObjectText = rec.Nickname
	prompt.KeyboardKeyCode = Enum.KeyCode.F; prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0; prompt.MaxActivationDistance = 7; prompt.RequiresLineOfSight = false
	prompt.Enabled = false -- the owner's client turns it on while standing still
	prompt.Parent = model.PrimaryPart
	local last = 0
	prompt.Triggered:Connect(function(who)
		if who ~= player or os.clock() - last < PET_COOLDOWN then return end -- owner only
		last = os.clock()
		self:Cheer(player, rec.PetId)
	end)
end

-- Returns true if the companion is out (spawned now or already active),
-- or false + reason if it could not be spawned. On failure nothing is left behind:
-- no model in ActivePets and no entry in `active`, so the follow loop never sees it.
function PetAIService:SpawnCompanion(player, rec)
	active[player] = active[player] or {}
	if active[player][rec.PetId] then return true end
	local spec = PetConfig.Species[rec.Species]
	if not (spec and ServerStorage.PetModels:FindFirstChild(spec.Model)) then
		warn(("[PetAIService] No model for species %s (pet %s): companion not spawned"):format(tostring(rec.Species), tostring(rec.PetId)))
		return false, "missing model"
	end
	local model
	local ok, err = pcall(function()
		model = makeModel(rec, player.Name)
		addPetPrompt(self, player, model, rec)
		model:SetAttribute("HappyAt", workspace:GetServerTimeNow()) -- happy hello when equipped
		local char = player.Character
		local start = (char and char:FindFirstChild("HumanoidRootPart")) and char.HumanoidRootPart.CFrame * CFrame.new(0, -1.6, 4) or CFrame.new(0, 3, 50)
		model:PivotTo(start)
		model.Parent = folder
		active[player][rec.PetId] = { Model = model, Pos = start.Position, Look = start.LookVector, State = "FOLLOW_OWNER", Phase = math.random() * 6 }
	end)
	if not ok then
		if model then model:Destroy() end
		if active[player] then active[player][rec.PetId] = nil end
		warn(("[PetAIService] SpawnCompanion failed for pet %s: %s"):format(tostring(rec.PetId), tostring(err)))
		return false, "spawn error"
	end
	return true
end

-- The model of a player's companion (read-only helper for visual flags like GroomFx)
function PetAIService:GetModel(player, petId)
	local pet = active[player] and active[player][petId]
	return pet and pet.Model
end

-- Put a companion on a station (cf = where its Root goes), or nil to let it follow again.
-- Only PetAIService moves pets; GroomingService just asks for this.
function PetAIService:SetStation(player, petId, cf)
	local pet = active[player] and active[player][petId]
	if not pet then return false end
	pet.Station = cf
	return true
end

function PetAIService:Despawn(player, petId)
	local list = active[player]
	if list and list[petId] then
		list[petId].Model:Destroy()
		list[petId] = nil
	end
end

function PetAIService:DespawnAll(player)
	if active[player] then
		for _, pet in pairs(active[player]) do pet.Model:Destroy() end
		active[player] = nil
	end
end

local function stepCompanions(dt, t)
	local cfg = PetConfig.Follow
	local alpha = 1 - math.exp(-cfg.Smoothing * dt)
	for player, list in pairs(active) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum then
			local i = 0
			local count = 0
			for _ in pairs(list) do count += 1 end
			local ownerMoving = hum.MoveDirection.Magnitude > 0.1
			for _, pet in pairs(list) do
				i += 1
				if pet.Station then
					-- Grooming Salon: the pet stays on the station until GroomingService releases it
					pet.State = "GROOMING"
					pet.Pos = pet.Station.Position
					pet.Look = pet.Station.LookVector
					pet.Model:PivotTo(pet.Station)
					pet.Model:SetAttribute("State", pet.State)
					continue
				end
				local side = (count == 1) and 0 or ((i - 1.5) * 2 * cfg.SideSpacing / 2)
				local target = (hrp.CFrame * CFrame.new(side, 0, cfg.DistanceBehind)).Position
				-- distance along the ground: the target is at the owner's waist height, the pet is
				-- on the floor, so a 3D distance never dropped below 1.2 and pets never went IDLE
				local dist = Vector3.new(target.X - pet.Pos.X, 0, target.Z - pet.Pos.Z).Magnitude
				if dist > cfg.TeleportIfFartherThan then
					pet.State = "RETURN_TO_OWNER"
					pet.Pos = target
				elseif dist > 1.2 or ownerMoving then
					pet.State = "FOLLOW_OWNER"
					local newPos = pet.Pos:Lerp(target, alpha)
					local delta = newPos - pet.Pos
					if Vector3.new(delta.X, 0, delta.Z).Magnitude > 0.01 then pet.Look = Vector3.new(delta.X, 0, delta.Z).Unit end
					pet.Pos = newPos
				else
					pet.State = "IDLE"
					local toOwner = Vector3.new(hrp.Position.X - pet.Pos.X, 0, hrp.Position.Z - pet.Pos.Z)
					if toOwner.Magnitude > 0.1 then pet.Look = pet.Look:Lerp(toOwner.Unit, alpha * 0.5).Unit end
				end
				local gy = groundY(pet.Pos, hrp.Position.Y - 3)
				local hop = (pet.State == "FOLLOW_OWNER") and math.abs(math.sin(t * 11 + pet.Phase)) * 0.6 or math.sin(t * 2 + pet.Phase) * 0.05
				pet.Pos = Vector3.new(pet.Pos.X, gy, pet.Pos.Z)
				local pos = pet.Pos + Vector3.new(0, GROUND_OFFSET + hop, 0)
				pet.Model:PivotTo(CFrame.lookAt(pos, pos + pet.Look))
				pet.Model:SetAttribute("State", pet.State)
			end
		end
	end
end

local function stepRoamers(dt, t)
	for _, r in ipairs(roamers) do
		if r.State == "WALK" then
			local flat = Vector3.new(r.Target.X - r.Pos.X, 0, r.Target.Z - r.Pos.Z)
			if flat.Magnitude < 0.5 then
				r.State = (math.random() < 0.3) and "PLAY" or "IDLE"
				r.Until = t + 1.5 + math.random() * 2.5
			else
				r.Look = flat.Unit
				r.Pos += r.Look * math.min(flat.Magnitude, 7 * dt)
			end
		elseif t > r.Until then
			local z = r.Zone
			r.Target = (z.CFrame * CFrame.new((math.random() - 0.5) * z.Size.X * 0.85, 0, (math.random() - 0.5) * z.Size.Z * 0.85)).Position
			r.State = "WALK"
		elseif r.State == "PLAY" then
			r.Look = (CFrame.Angles(0, dt * 6, 0) * CFrame.new(Vector3.zero, r.Look)).LookVector
		end
		if r.Model:GetAttribute("State") ~= r.State then r.Model:SetAttribute("State", r.State) end
		local hop = (r.State ~= "IDLE") and math.abs(math.sin(t * 10 + r.Phase)) * 0.5 or 0
		local pos = Vector3.new(r.Pos.X, r.BaseY + hop, r.Pos.Z)
		r.Model:PivotTo(CFrame.lookAt(pos, pos + r.Look))
	end
end

function PetAIService:Start()
	-- Free-roam demo pets in the playground (kept to a few, per the performance targets)
	local zone = workspace:FindFirstChild("PetZones") and workspace.PetZones:FindFirstChild("PlaygroundZone")
	local world = workspace:FindFirstChild("PetShopWorld")
	local demo = world and world:FindFirstChild("PetPlayground") and world.PetPlayground:FindFirstChild("DemoPets")
	if zone and demo then
		for _, m in ipairs(demo:GetChildren()) do
			local p = m:GetPivot()
			if p.Position.Y < 5 then -- skip the kitten napping on the cat tower
				table.insert(roamers, { Model = m, Pos = p.Position, BaseY = p.Position.Y, Look = p.LookVector, Zone = zone, State = "IDLE", Until = 0, Phase = math.random() * 6 })
			end
		end
	end

	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		stepCompanions(dt, t)
		stepRoamers(dt, t)
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			-- snap companions to the owner after respawn
			local hrp = char:WaitForChild("HumanoidRootPart", 5)
			if hrp and active[player] then
				for _, pet in pairs(active[player]) do pet.Pos = (hrp.CFrame * CFrame.new(0, 0, 4)).Position end
			end
		end)
	end)
end

return PetAIService
