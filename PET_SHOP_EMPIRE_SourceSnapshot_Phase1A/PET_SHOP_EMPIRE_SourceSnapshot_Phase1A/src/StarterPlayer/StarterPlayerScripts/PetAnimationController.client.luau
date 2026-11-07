--[[ PetAnimationController  (client)
	Code-driven pet animations: breathing, blinking, ear twitches, tail wag, four-legged
	walk, sit and a happy reaction.

	It NEVER moves the pet. The server (PetAIService) moves the whole model with PivotTo
	and publishes a "State" attribute; this script only poses the legs, ears, tail, head
	and body around the Root part, every frame, on each player's own screen
	(so everyone in the server sees the animations).

	States  -> animation
	  FOLLOW_OWNER / WALK / RETURN_TO_OWNER / PLAY -> Walk
	  IDLE                                         -> Idle (sits after a few seconds)
	  Gallery display pets                         -> Sit
	  pets that never move (napping kitten)        -> Sleep (sit, eyes closed)
	  HappyAt attribute (server time)              -> Happy for 1.8 s, then back
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FAR = 90          -- don't animate pets farther than this from the camera
local SIT_AFTER = 5     -- seconds of IDLE before a companion sits down
local HAPPY_TIME = 1.8
local FADE = 6          -- blend speed between animations (higher = faster)

local HEAD = { Head = true, Muzzle = true, Nose = true, Eye = true, EyeShine = true, Blush = true, Ear = true, EarInner = true }
local BODY = { Body = true, Belly = true, Collar = true, Tag = true }
local NECK = CFrame.new(0, 0.7, -0.8) -- head pivot, relative to Root
local WALKING = { FOLLOW_OWNER = true, WALK = true, RETURN_TO_OWNER = true, PLAY = true }

local pets = {} -- [model] = rig (being animated)
-- Rest poses are measured once per model and kept, so a model that is taken out and put back
-- (Gallery shop pets) is never re-measured from an already-animated pose.
local cache = setmetatable({}, { __mode = "k" })

local function approach(cur, target, dt)
	return cur + (target - cur) * (1 - math.exp(-FADE * dt))
end

local function build(model)
	if pets[model] then return end
	local cached = cache[model]
	if cached and cached.Root.Parent == model then pets[model] = cached; return end
	local root = model:FindFirstChild("Root") or model.PrimaryPart
	if not root then return end
	local rig = { Model = model, Root = root, Parts = {}, Eyes = {}, Shines = {},
		Phase = math.random() * 10, Walk = 0, Sit = 0, Happy = 0, IdleSince = os.clock(),
		NextBlink = os.clock() + 1 + math.random() * 3, BlinkUntil = 0,
		NextTwitch = os.clock() + 2 + math.random() * 3, TwitchUntil = 0, TwitchSide = 1,
		LookYaw = 0, LookTarget = 0, NextLook = os.clock() + 2,
		Static = model:IsDescendantOf(workspace:FindFirstChild("PetShopWorld") or workspace) and model:FindFirstAncestor("DisplaySlots") ~= nil,
		Frame = 0 }
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p ~= root then
			-- exact rest pose stored on the part in Studio ("Rest" attribute); measuring a moving
			-- pet live can catch parts from different network frames
			local rest = p:GetAttribute("Rest") or root.CFrame:ToObjectSpace(p.CFrame)
			local e = { Part = p, Rest = rest, Name = p.Name, Side = rest.Position.X < 0 and -1 or 1 }
			if p.Name == "Leg" then e.Front = rest.Position.Z < 0.3 end
			if p.Name == "Ear" or p.Name == "EarInner" then e.Base = CFrame.new(0, -p.Size.Y * 0.45, 0) end
			if p.Name == "Tail" then e.Base = CFrame.new(0, 0, -p.Size.Z * 0.45) end
			if p.Name == "Eye" then table.insert(rig.Eyes, { Part = p, Size = p.Size }) end
			if p.Name == "EyeShine" then table.insert(rig.Shines, p) end
			table.insert(rig.Parts, e)
		end
	end
	rig.List = table.create(#rig.Parts)
	rig.CFs = table.create(#rig.Parts)
	for i, e in ipairs(rig.Parts) do rig.List[i] = e.Part end
	pets[model] = rig
	cache[model] = rig
end

local function setBlink(rig, closed)
	if rig.Closed == closed then return end
	rig.Closed = closed
	for _, e in ipairs(rig.Eyes) do
		e.Part.Size = closed and Vector3.new(e.Size.X, e.Size.Y * 0.15, e.Size.Z) or e.Size
	end
	for _, s in ipairs(rig.Shines) do s.LocalTransparencyModifier = closed and 1 or 0 end
end

local function stateOf(rig, now)
	local m = rig.Model
	local s = m:GetAttribute("State")
	if s == nil then
		return rig.Static and "SIT" or "SLEEP"
	end
	if WALKING[s] then rig.IdleSince = now; return "WALK" end
	if s == "GROOMING" then rig.IdleSince = now; return "IDLE" end -- stand still on the station, don't sit
	if now - rig.IdleSince > SIT_AFTER and m.Parent and m.Parent.Name == "ActivePets" then return "SIT" end
	return "IDLE"
end

local function animate(rig, dt, now)
	local root = rig.Root
	local state = stateOf(rig, now)
	local happyAt = rig.Model:GetAttribute("HappyAt")
	local happy = happyAt and (workspace:GetServerTimeNow() - happyAt) < HAPPY_TIME

	rig.Walk = approach(rig.Walk, state == "WALK" and 1 or 0, dt)
	rig.Sit = approach(rig.Sit, (state == "SIT" or state == "SLEEP") and not happy and 1 or 0, dt)
	rig.Happy = approach(rig.Happy, happy and 1 or 0, dt * 1.5)
	local W, S, H = rig.Walk, rig.Sit, rig.Happy
	local t = now + rig.Phase

	-- Grooming reactions (GroomFx is a visual flag set by GroomingService; nothing here moves the pet)
	local groom = rig.Model:GetAttribute("GroomFx")
	rig.Groom = approach(rig.Groom or 0, groom and 1 or 0, dt)
	local Gw = rig.Groom
	local gShake, gEar, gTilt, gBounce, gShiver, gTail = 0, 0, 0, 0, 0, 0
	if groom == "Wash" then
		-- wet: droopy ears, a little head shake every couple of seconds
		local pulse = math.max(0, math.sin(t * 1.7)) ^ 6
		gShake = math.sin(t * 22) * 0.35 * pulse
		gEar = -0.4
		gTail = 0.5
	elseif groom == "Brush" then
		-- content: leans into the brush, slow happy tail, tiny bounce with each stroke
		gTilt = math.sin(t * 2.2) * 0.2
		gBounce = math.abs(math.sin(t * 4)) * 0.07
		gTail = 1.6
	elseif groom == "Dry" then
		-- fluffy: ears flutter in the air, a light shiver
		gEar = math.sin(t * 34) * 0.22 + 0.15
		gShiver = math.sin(t * 45) * 0.035
		gTail = 0.8
	end

	-- blinking (eyes stay closed while sleeping)
	if state == "SLEEP" then
		setBlink(rig, true)
	else
		if now > rig.NextBlink then rig.BlinkUntil = now + 0.12; rig.NextBlink = now + 2.5 + math.random() * 3 end
		-- while being brushed the pet closes its eyes happily now and then
		setBlink(rig, now < rig.BlinkUntil or (groom == "Brush" and math.sin(t * 1.3) > 0.35))
	end
	-- ear twitch and little head looks while idle
	if now > rig.NextTwitch then
		rig.TwitchUntil = now + 0.35; rig.TwitchSide = math.random() < 0.5 and -1 or 1
		rig.NextTwitch = now + 2 + math.random() * 4
	end
	if now > rig.NextLook then
		rig.LookTarget = (math.random() - 0.5) * 0.7; rig.NextLook = now + 2 + math.random() * 3
	end
	rig.LookYaw = approach(rig.LookYaw, rig.LookTarget * (1 - W) * (1 - H), dt * 0.4)
	local twitch = now < rig.TwitchUntil and math.sin((rig.TwitchUntil - now) * 40) * 0.35 or 0

	-- whole-body pose: breathing, sitting (rear down, chest up), happy bounce
	local breath = math.sin(t * (state == "SLEEP" and 1.4 or 2.4)) * 0.035 * (1 - W)
	local bounce = math.abs(math.sin(t * 9)) * 0.35 * H
	local sitPitch = math.rad(16) * S
	local whole = CFrame.new(gShiver * Gw, -0.3 * S + bounce + gBounce * Gw, 0.15 * S) * CFrame.Angles(sitPitch, 0, gShake * 0.25 * Gw)

	-- head: nod while walking, look around while idle, tilt when happy
	local nod = math.sin(t * 11) * 0.06 * W - sitPitch * 0.6
	local tilt = math.sin(t * 5) * 0.28 * H + gTilt * Gw
	local headCF = NECK * CFrame.Angles(nod, rig.LookYaw + math.sin(t * 7) * 0.12 * H + gShake * Gw, tilt) * NECK:Inverse()

	local tailWag = math.sin(t * (6 + 14 * H + 4 * W + 4 * gTail * Gw)) * (0.25 + 0.35 * W + 0.5 * H + 0.15 * gTail * Gw) * (state == "SLEEP" and 0.3 or 1)
	local step = t * 11

	for i, e in ipairs(rig.Parts) do
		local name = e.Name
		local cf
		if name == "Leg" then
			-- trot: front-left with back-right, front-right with back-left
			local diag = (e.Front == (e.Side < 0)) and 0 or math.pi
			local s = math.sin(step + diag)
			local swing = s * 0.32 * W
			local lift = math.max(0, math.cos(step + diag)) * 0.22 * W
			if e.Front then
				-- front legs stay planted under the chest when sitting
				cf = whole * e.Rest * CFrame.new(0, lift - 0.12 * S, swing + 0.12 * S)
			else
				-- back legs tuck forward when sitting
				cf = whole * e.Rest * CFrame.new(0, lift + 0.18 * S, swing - 0.3 * S)
			end
		elseif name == "Tail" then
			cf = whole * e.Rest * e.Base * CFrame.Angles(0.2 * H - 0.15 * S, tailWag, 0) * e.Base:Inverse()
		elseif HEAD[name] then
			cf = whole * headCF * e.Rest
			if e.Base then
				-- ears: bounce while walking, perk up when happy, twitch now and then
				local flop = math.sin(step * 2) * 0.18 * W - 0.12 * H + (e.Side == rig.TwitchSide and twitch or 0) - gEar * Gw
				cf = cf * e.Base * CFrame.Angles(0, 0, flop * e.Side) * e.Base:Inverse()
			end
		elseif BODY[name] then
			cf = whole * e.Rest * CFrame.new(0, breath, 0)
		else
			cf = whole * e.Rest
		end
		rig.CFs[i] = root.CFrame * cf
	end
	workspace:BulkMoveTo(rig.List, rig.CFs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Where pets live
local function watch(container)
	if not container then return end
	local function consider(d)
		if d:IsA("Model") and d:GetAttribute("Species") then
			-- with streaming, parts can arrive a moment after the model: wait for them
			task.spawn(function()
				local root = d:WaitForChild("Root", 15)
				if not root then return end
				local count, stable = -1, 0
				while stable < 3 and d.Parent do
					task.wait(0.1)
					local n = #d:GetChildren()
					if n == count then stable += 1 else stable = 0; count = n end
				end
				if d.Parent and root.Parent == d then build(d) end
			end)
		end
	end
	for _, d in ipairs(container:GetDescendants()) do consider(d) end
	container.DescendantAdded:Connect(consider)
end

watch(workspace:WaitForChild("ActivePets"))
task.spawn(function()
	local world = workspace:WaitForChild("PetShopWorld", 30)
	if not world then return end
	local gallery = world:WaitForChild("PetGallery", 10)
	local playground = world:WaitForChild("PetPlayground", 10)
	watch(gallery and gallery:WaitForChild("DisplaySlots", 10))
	watch(playground and playground:WaitForChild("DemoPets", 10))
end)

-- "Pet" prompt on companions: only the owner sees it, and only while standing still
local function updatePrompt(rig)
	local prompt = rig.Root:FindFirstChild("PetPrompt")
	if not prompt then return end
	local mine = rig.Model:GetAttribute("Owner") == player.Name
	prompt.Enabled = mine and rig.Walk < 0.3
end

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	local camPos = camera.CFrame.Position
	for model, rig in pairs(pets) do
		if not model.Parent or not rig.Root.Parent then
			pets[model] = nil
		else
			local dist = (rig.Root.Position - camPos).Magnitude
			rig.Frame += 1
			-- every frame: the server re-sends the rest pose as the pet moves, so a skipped
			-- frame would flicker
			if dist < FAR then animate(rig, dt, now) end
			if rig.Frame % 10 == 0 then updatePrompt(rig) end
		end
	end
end)
