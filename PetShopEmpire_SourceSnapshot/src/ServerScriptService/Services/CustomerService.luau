--[[ CustomerService
	NPC shoppers that make the shared shop feel alive.
	Route: SPAWN (outside the mall) -> ENTER -> maybe VISIT a player's storefront (buys 1 item,
	       owner is paid) -> CHOOSE DEPARTMENT -> BROWSE (public shelves, unlimited) -> CHECKOUT
	       -> (a player can Serve them for a reward) -> LEAVE
	Models are pooled and reused, moved with anchored CFrames along fixed points.
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage.Remotes
local CustomerCfg = require(ReplicatedStorage.Shared.Config.EconomyConfig).Customers

local CustomerService = {}
-- The number of shoppers scales with the server so every player has customers to serve:
-- at most clamp(Base + players, Min, Max) are in the shop at once, and a new one enters
-- every CycleSeconds / that max, but only when there's room. (1-2 players: 5 shoppers,
-- one every 7.2 s; 9+ players: 12 shoppers, one every 3 s.)
local POOL_SIZE = CustomerCfg.Max
local OUTSIDE_Z = 164 -- just outside the mall's front doors (front wall at z=153)
local SPEED = 7
local CHECKOUT_WAIT = CustomerCfg.CheckoutWait
local activeCount = 0
local function maxCustomers()
	return math.clamp(CustomerCfg.Base + #Players:GetPlayers(), CustomerCfg.Min, CustomerCfg.Max)
end

local pool, customers = {}, {}
local queueSlots = { Vector3.new(37, 0, 50), Vector3.new(37, 0, 54), Vector3.new(37, 0, 58) }
local slotTaken = {}

local SHIRTS = { Color3.fromRGB(255,150,170), Color3.fromRGB(130,200,255), Color3.fromRGB(150,220,160), Color3.fromRGB(255,200,110), Color3.fromRGB(190,160,255), Color3.fromRGB(255,170,120) }
local SKINS = { Color3.fromRGB(255,224,189), Color3.fromRGB(234,192,134), Color3.fromRGB(198,134,66), Color3.fromRGB(141,85,36), Color3.fromRGB(255,205,148) }
local HAIR = { Color3.fromRGB(60,40,30), Color3.fromRGB(240,200,120), Color3.fromRGB(150,80,40), Color3.fromRGB(30,30,35), Color3.fromRGB(255,170,200) }

local function part(m, name, size, offset, color, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.Color = color; p.Anchored = true; p.CanCollide = false; p.CanQuery = false
	p.Material = Enum.Material.SmoothPlastic; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p:SetAttribute("Offset", offset)
	p.Parent = m
	return p
end

local function buildCustomer(i)
	local m = Instance.new("Model"); m.Name = "Customer" .. i
	local shirt, skin, hair = SHIRTS[math.random(#SHIRTS)], SKINS[math.random(#SKINS)], HAIR[math.random(#HAIR)]
	local pants = Color3.fromRGB(90, 110, 160):Lerp(Color3.new(1, 1, 1), math.random() * 0.4)
	part(m, "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), shirt)
	part(m, "Head", Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 4.8, 0), skin)
	part(m, "Hair", Vector3.new(1.7, 0.6, 1.7), CFrame.new(0, 5.65, 0.05), hair)
	part(m, "EyeL", Vector3.new(0.25, 0.35, 0.1), CFrame.new(-0.35, 4.95, -0.8), Color3.fromRGB(30, 25, 35))
	part(m, "EyeR", Vector3.new(0.25, 0.35, 0.1), CFrame.new(0.35, 4.95, -0.8), Color3.fromRGB(30, 25, 35))
	part(m, "Smile", Vector3.new(0.6, 0.12, 0.1), CFrame.new(0, 4.45, -0.8), Color3.fromRGB(200, 90, 110))
	part(m, "ArmL", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), skin)
	part(m, "ArmR", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), skin)
	part(m, "LegL", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), pants)
	part(m, "LegR", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), pants)
	part(m, "Basket", Vector3.new(1.2, 0.8, 1), CFrame.new(1.6, 2, -0.4), Color3.fromRGB(255, 214, 102))
	local bb = Instance.new("BillboardGui"); bb.Name = "Bubble"; bb.Size = UDim2.fromOffset(120, 40); bb.StudsOffset = Vector3.new(0, 7, 0)
	bb.Adornee = m.Head; bb.MaxDistance = 70; bb.Enabled = false; bb.Parent = m
	local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundColor3 = Color3.new(1, 1, 1)
	t.Font = Enum.Font.FredokaOne; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(120, 80, 110); t.Parent = bb
	Instance.new("UICorner", t).CornerRadius = UDim.new(0.5, 0)
	local pad = Instance.new("UIPadding", t); pad.PaddingTop = UDim.new(0.15, 0); pad.PaddingBottom = UDim.new(0.15, 0)
	local pp = Instance.new("ProximityPrompt"); pp.Name = "ServePrompt"; pp.ActionText = "Serve"; pp.ObjectText = "Customer"
	pp.HoldDuration = 0.8; pp.MaxActivationDistance = 10; pp.RequiresLineOfSight = false; pp.Enabled = false; pp.Parent = m.Torso
	m.PrimaryPart = m.Torso
	return m
end

local function pose(c, t)
	local base = CFrame.lookAt(c.Pos, c.Pos + c.Look)
	local walking = c.Walking
	local swing = walking and math.sin(t * 10 + c.Phase) * 0.6 or 0
	local bob = walking and math.abs(math.sin(t * 10 + c.Phase)) * 0.15 or 0
	for _, p in ipairs(c.Model:GetChildren()) do
		if p:IsA("BasePart") then
			local off = p:GetAttribute("Offset")
			if p.Name == "LegL" or p.Name == "ArmR" or p.Name == "Basket" then
				off = off * CFrame.new(0, 1, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -1, 0)
			elseif p.Name == "LegR" or p.Name == "ArmL" then
				off = off * CFrame.new(0, 1, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -1, 0)
			end
			p.CFrame = base * CFrame.new(0, bob + 1, 0) * off
		end
	end
end

local function say(c, text, seconds)
	local bb = c.Model.Bubble
	bb.Text.Text = text; bb.Enabled = true
	local token = {}; c.SayToken = token
	task.delay(seconds or 3, function() if c.SayToken == token then bb.Enabled = false end end)
end

function CustomerService:Init(services) self.Services = services end

function CustomerService:BuildRoute()
	local shelves = self.Services.TaskService:GetShelves()
	local shelf = shelves[math.random(#shelves)]
	local front = shelf.Back.Position + Vector3.new(0, 0, -4)
	-- enter through the mall's front doors and walk up the promenade
	local route = { Vector3.new(0, 0, OUTSIDE_Z), Vector3.new(0, 0, 146) }
	-- sometimes visit a player's booth first (only booths that have stock)
	local bay = self.Services.BayService:PickBayForCustomer()
	if bay then
		-- booths sit in 2x2 clusters; each cluster has a court that opens onto the atrium.
		-- Walk up the center axis to the court's row, across to the court, then to the booth.
		local e = bay.PrimaryPart.Entrance.WorldPosition
		local side = e.X > 0 and 1 or -1
		local court = (e.Z < 100) and 81 or 125      -- back-left court / front courts
		table.insert(route, Vector3.new(0, 0, court))
		table.insert(route, Vector3.new(side * 40, 0, court))
		table.insert(route, Vector3.new(e.X, 0, court))
		table.insert(route, Vector3.new(e.X, 0, e.Z))
		table.insert(route, { VisitBay = bay })
		table.insert(route, Vector3.new(e.X, 0, court))
		table.insert(route, Vector3.new(side * 40, 0, court))
		table.insert(route, Vector3.new(0, 0, court))
	end
	for _, v in ipairs({ Vector3.new(0, 0, 58), Vector3.new(16, 0, 40), Vector3.new(28, 0, 34) }) do table.insert(route, v) end
	if front.Z < 30 then
		table.insert(route, Vector3.new(28, 0, 17))
		table.insert(route, Vector3.new(front.X + (math.random() - 0.5) * 8, 0, 17))
		table.insert(route, { Browse = shelf })
		table.insert(route, Vector3.new(28, 0, 17))
	else
		table.insert(route, Vector3.new(front.X + (math.random() - 0.5) * 8, 0, 35.5))
		table.insert(route, { Browse = shelf })
	end
	table.insert(route, Vector3.new(28, 0, 34))
	table.insert(route, Vector3.new(28, 0, 45))
	table.insert(route, Vector3.new(37, 0, 45))
	table.insert(route, { Checkout = true })
	table.insert(route, Vector3.new(37, 0, 45))
	table.insert(route, Vector3.new(28, 0, 45))
	table.insert(route, Vector3.new(20, 0, 40))
	table.insert(route, Vector3.new(0, 0, 56))
	table.insert(route, Vector3.new(0, 0, OUTSIDE_Z))
	return route
end

local function walkTo(c, target)
	c.Walking = true
	while true do
		local flat = Vector3.new(target.X - c.Pos.X, 0, target.Z - c.Pos.Z)
		if flat.Magnitude < 0.3 then break end
		c.Look = flat.Unit
		local dt = RunService.Heartbeat:Wait()
		c.Pos += c.Look * math.min(flat.Magnitude, SPEED * dt)
	end
	c.Walking = false
end

function CustomerService:RunCustomer(c)
	local S = self.Services
	c.Pos = Vector3.new(0, 0, OUTSIDE_Z); c.Look = Vector3.new(0, 0, -1)
	c.Model.Parent = workspace.PetShopWorld.Customers
	for _, step in ipairs(self:BuildRoute()) do
		if typeof(step) == "Vector3" then
			walkTo(c, step)
		elseif step.VisitBay then
			-- look at the bay's counter, then (server-side) buy one item from its owner's shelf
			local counter = step.VisitBay:FindFirstChild("Counter")
			if counter then
				local d = Vector3.new(counter.Position.X - c.Pos.X, 0, counter.Position.Z - c.Pos.Z)
				if d.Magnitude > 0.1 then c.Look = d.Unit end
			end
			task.wait(1.5 + math.random())
			local bought = S.BayService:CustomerPurchase(step.VisitBay)
			say(c, bought and ("Ooh, " .. bought .. "! 💖") or "Just looking 😊", 2.5)
			task.wait(1)
		elseif step.Browse then
			-- public Supply Store: unlimited stock, nothing is drained
			c.Look = Vector3.new(0, 0, 1)
			task.wait(1.5 + math.random() * 1.5)
			S.TaskService:UseStock(step.Browse, 1)
			say(c, "Found it! 💖", 2)
			task.wait(1)
		elseif step.Checkout and c.SkipCheckout then
			-- skip straight to the exit points
		elseif step.Checkout then
			local slot
			while not slot do
				for i = 1, #queueSlots do if not slotTaken[i] then slot = i; slotTaken[i] = c; break end end
				if not slot then task.wait(0.5) end
			end
			walkTo(c, queueSlots[slot])
			c.Look = Vector3.new(-1, 0, 0)
			say(c, "Ready to pay! 🛍️", CHECKOUT_WAIT)
			local prompt = c.Model.Torso.ServePrompt
			prompt.Enabled = true
			local served = false
			local conn = prompt.Triggered:Connect(function(player)
				if served then return end
				-- 'served' is set before paying so two players triggering at once can't both be paid
				served = true
				if not S.TaskService:Complete(player, "CustomerOrder", "Order") then
					served = false -- that player was on cooldown: someone else may still serve
				else
					local data = S.DataService:Get(player)
					if data then data.Statistics.TotalCustomersServed += 1 end
				end
			end)
			local t0 = os.clock()
			while not served and os.clock() - t0 < CHECKOUT_WAIT do task.wait(0.2) end
			conn:Disconnect(); prompt.Enabled = false
			say(c, served and "Thank you! 😊" or "See you next time!", 2.5)
			task.wait(1)
			slotTaken[slot] = nil
		end
	end
	c.Model.Parent = nil
	c.SkipCheckout = nil
	customers[c] = nil
	activeCount -= 1
	table.insert(pool, c)
end

function CustomerService:Start()
	local folder = Instance.new("Folder"); folder.Name = "Customers"; folder.Parent = workspace.PetShopWorld
	for i = 1, POOL_SIZE do table.insert(pool, { Model = buildCustomer(i), Phase = math.random() * 6, Pos = Vector3.zero, Look = Vector3.new(0, 0, -1) }) end
	local t = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		for c in pairs(customers) do pose(c, t) end
	end)
	task.spawn(function()
		while true do
			local cap = maxCustomers()
			if #pool > 0 and activeCount < cap then
				local c = table.remove(pool, math.random(#pool))
				customers[c] = true
				activeCount += 1
				task.spawn(self.RunCustomer, self, c)
			end
			task.wait(CustomerCfg.CycleSeconds / cap)
		end
	end)
end

return CustomerService
