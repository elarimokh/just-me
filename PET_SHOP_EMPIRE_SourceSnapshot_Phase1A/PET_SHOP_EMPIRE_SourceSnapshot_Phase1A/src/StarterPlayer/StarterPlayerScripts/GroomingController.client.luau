--[[ GroomingController  (client)
	1) The grooming progress panel for the local player. Purely visual: the server runs the
	   timer, checks distance and pays. The only thing this sends is "Cancel". Coins/XP are
	   shown only when the server's "End" message says it actually paid.
	2) Station props for EVERYONE: while a station is Active (server attribute) the brush
	   strokes over the pet and the dryer light pulses. Props only - never the pet.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local Remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GroomAction")

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local DEEP = Color3.fromRGB(110, 70, 100)
local SOFT = Color3.fromRGB(165, 125, 150)
local KIND = {
	Wash  = { Color = Color3.fromRGB(176, 214, 244), Icon = "🛁" },
	Brush = { Color = Color3.fromRGB(246, 196, 212), Icon = "✨" },
	Dry   = { Color = Color3.fromRGB(214, 200, 246), Icon = "💨" },
}

-- UI ---------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "GroomingGui"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"; panel.AnchorPoint = Vector2.new(0.5, 1); panel.Position = UDim2.new(0.5, 0, 1, -18)
panel.Size = UDim2.fromOffset(460, 136); panel.BackgroundColor3 = Color3.fromRGB(255, 251, 248); panel.Visible = false; panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 24)
local stroke = Instance.new("UIStroke", panel); stroke.Thickness = 3; stroke.Color = Color3.fromRGB(214, 190, 140)
local scale = Instance.new("UIScale", panel)

-- activity icon (big) with a small pet badge
local icon = Instance.new("Frame")
icon.Size = UDim2.fromOffset(92, 92); icon.Position = UDim2.fromOffset(18, 22); icon.BackgroundColor3 = KIND.Wash.Color; icon.Parent = panel
Instance.new("UICorner", icon).CornerRadius = UDim.new(1, 0)
local iconStroke = Instance.new("UIStroke", icon); iconStroke.Thickness = 3; iconStroke.Color = Color3.fromRGB(255, 255, 255)
local iconText = Instance.new("TextLabel")
iconText.Size = UDim2.fromScale(0.72, 0.72); iconText.Position = UDim2.fromScale(0.14, 0.12); iconText.BackgroundTransparency = 1
iconText.Text = "🛁"; iconText.TextScaled = true; iconText.Font = FONT; iconText.Parent = icon
local badge = Instance.new("TextLabel")
badge.Size = UDim2.fromOffset(38, 38); badge.Position = UDim2.new(1, -30, 1, -32); badge.BackgroundColor3 = Color3.fromRGB(255, 251, 248)
badge.Text = "🐶"; badge.TextScaled = true; badge.Font = FONT; badge.Parent = icon
Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
local bs = Instance.new("UIStroke", badge); bs.Thickness = 2; bs.Color = Color3.fromRGB(214, 190, 140)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -258, 0, 34); title.Position = UDim2.fromOffset(126, 18); title.BackgroundTransparency = 1
title.Font = FONT; title.TextScaled = true; title.TextXAlignment = Enum.TextXAlignment.Left; title.TextColor3 = DEEP; title.Text = "Washing"; title.Parent = panel

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -258, 0, 22); sub.Position = UDim2.fromOffset(126, 54); sub.BackgroundTransparency = 1
sub.Font = FONT; sub.TextScaled = true; sub.TextXAlignment = Enum.TextXAlignment.Left; sub.TextColor3 = SOFT
sub.Text = "Stay close to your pet!"; sub.Parent = panel

-- progress bar: soft track, gradient fill, shine, percentage
local barBack = Instance.new("Frame")
barBack.Size = UDim2.new(1, -258, 0, 24); barBack.Position = UDim2.fromOffset(126, 88); barBack.BackgroundColor3 = Color3.fromRGB(244, 232, 240); barBack.Parent = panel
Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
local trackStroke = Instance.new("UIStroke", barBack); trackStroke.Thickness = 2; trackStroke.Color = Color3.fromRGB(236, 214, 226)
local bar = Instance.new("Frame")
bar.Size = UDim2.fromScale(0, 1); bar.BackgroundColor3 = Color3.new(1, 1, 1); bar.Parent = barBack
Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
local grad = Instance.new("UIGradient", bar)
grad.Color = ColorSequence.new(Color3.fromRGB(246, 160, 186), Color3.fromRGB(196, 164, 246))
local shine = Instance.new("Frame")
shine.Size = UDim2.new(1, -8, 0.3, 0); shine.Position = UDim2.new(0, 4, 0.12, 0); shine.BackgroundColor3 = Color3.new(1, 1, 1); shine.BackgroundTransparency = 0.55; shine.Parent = bar
Instance.new("UICorner", shine).CornerRadius = UDim.new(1, 0)
local pct = Instance.new("TextLabel")
pct.Size = UDim2.fromScale(1, 1); pct.BackgroundTransparency = 1; pct.Font = FONT; pct.TextScaled = true; pct.TextColor3 = DEEP
pct.Text = "0%"; pct.ZIndex = 3; pct.Parent = barBack
Instance.new("UIPadding", pct).PaddingTop = UDim.new(0, 3)

local cancel = Instance.new("TextButton")
cancel.Name = "Cancel"; cancel.AnchorPoint = Vector2.new(1, 0.5); cancel.Position = UDim2.new(1, -18, 0.5, 0)
cancel.Size = UDim2.fromOffset(108, 60); cancel.BackgroundColor3 = Color3.fromRGB(222, 208, 246); cancel.Font = FONT
cancel.Text = "Cancel"; cancel.TextScaled = true; cancel.TextColor3 = DEEP; cancel.AutoButtonColor = true; cancel.Parent = panel
Instance.new("UICorner", cancel).CornerRadius = UDim.new(0, 18)
local cs = Instance.new("UIStroke", cancel); cs.Thickness = 2; cs.Color = Color3.fromRGB(196, 176, 236); cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
local pad = Instance.new("UIPadding", cancel); pad.PaddingTop = UDim.new(0, 12); pad.PaddingBottom = UDim.new(0, 12)

-- big reward pill shown on success (only after server confirmation)
local reward = Instance.new("TextLabel")
reward.AnchorPoint = Vector2.new(1, 0.5); reward.Position = UDim2.new(1, -18, 0.5, 0); reward.Size = UDim2.fromOffset(120, 52)
reward.BackgroundColor3 = Color3.fromRGB(255, 214, 120); reward.Font = FONT; reward.TextScaled = true; reward.TextColor3 = Color3.fromRGB(120, 80, 40)
reward.Text = "+15 💰"; reward.Visible = false; reward.Parent = panel
Instance.new("UICorner", reward).CornerRadius = UDim.new(1, 0)
Instance.new("UIPadding", reward).PaddingTop = UDim.new(0, 8)
local rs = Instance.new("UIScale", reward)

-- layout: PC at the bottom centre; touch screens at the top centre (clear of the thumbstick
-- and jump button), with the HUD toasts nudged down while the panel is showing
local hud = player.PlayerGui:WaitForChild("MainHUD", 10)
local toasts = hud and hud:FindFirstChild("Toasts")
local toastsHome = toasts and toasts.Position
local function touch() return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled end
local function fit()
	local size = gui.AbsoluteSize
	if size.X < 50 then return end
	scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720) * 1.15, 0.6, 1)
	panel.Size = UDim2.fromOffset(math.min(460, size.X * 0.92 / scale.Scale), 136)
	if touch() then
		panel.AnchorPoint = Vector2.new(0.5, 0); panel.Position = UDim2.new(0.5, 0, 0, 6)
	else
		panel.AnchorPoint = Vector2.new(0.5, 1); panel.Position = UDim2.new(0.5, 0, 1, -18)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
local function nudgeToasts(on)
	if not toasts or not touch() then return end
	toasts.Position = on and UDim2.new(toastsHome.X.Scale, toastsHome.X.Offset, 0, 136 * scale.Scale + 14) or toastsHome
end

local function pop(obj)
	local s = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", obj)
	s.Scale = 0.6
	TweenService:Create(s, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- Grooming camera -------------------------------------------------------------------
-- While grooming, the camera's focus glides from the avatar to a point between the
-- avatar and the pet (biased to the pet), so the avatar no longer fills the screen.
-- The player keeps full control (rotate / zoom); nothing is locked. Restored on End,
-- on death/respawn, or if anything goes wrong.
local camera = workspace.CurrentCamera
local focus, focusTween, focusOn = nil, nil, false
local function humanoid() return player.Character and player.Character:FindFirstChildOfClass("Humanoid") end
local function rootPos()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position
end
local function cameraOnPet(station)
	local hrp = rootPos(); local spot = station and station:FindFirstChild("PetSpot")
	if not hrp or not spot then return end
	if not focus then
		focus = Instance.new("Part"); focus.Name = "GroomCameraFocus"; focus.Anchored = true; focus.CanCollide = false
		focus.CanQuery = false; focus.CanTouch = false; focus.Transparency = 1; focus.Size = Vector3.new(0.2, 0.2, 0.2)
		focus.Parent = workspace
	end
	local target = hrp:Lerp(spot.Position, 0.7) + Vector3.new(0, 1.2, 0)
	focus.Position = hrp + Vector3.new(0, 1.5, 0)
	camera.CameraSubject = focus
	focusOn = true
	if focusTween then focusTween:Cancel() end
	focusTween = TweenService:Create(focus, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Position = target })
	focusTween:Play()
	-- one-time 3/4 side angle so the avatar is not between the camera and the pet.
	-- Only the starting angle is set; the player can rotate/zoom freely right after.
	local flat = Vector3.new(spot.Position.X - hrp.X, 0, spot.Position.Z - hrp.Z)
	if flat.Magnitude > 0.5 then
		local d = flat.Unit
		local side = Vector3.new(-d.Z, 0, d.X)
		-- pick the side the camera is already on, so it turns the shortest way
		if (camera.CFrame.Position - hrp):Dot(side) < 0 then side = -side end
		local back = (-d * 0.55 + side * 0.85).Unit
		local dist = math.clamp((camera.CFrame.Position - camera.Focus.Position).Magnitude, 9, 16)
		local camPos = target + back * dist + Vector3.new(0, dist * 0.45, 0)
		task.defer(function()
			if focusOn then camera.CFrame = CFrame.lookAt(camPos, target) end
		end)
	end
end
local function cameraBack()
	if not focusOn then return end
	focusOn = false
	local hum = humanoid(); local hrp = rootPos()
	if focus and hrp and hum and hum.Health > 0 then
		if focusTween then focusTween:Cancel() end
		focusTween = TweenService:Create(focus, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { Position = hrp + Vector3.new(0, 1.5, 0) })
		focusTween:Play()
		task.delay(0.45, function() if not focusOn then local h = humanoid() if h then camera.CameraSubject = h end end end)
	elseif hum then
		camera.CameraSubject = hum
	end
end
player.CharacterAdded:Connect(function(char)
	focusOn = false
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then camera.CameraSubject = hum end
end)

-- Logic -------------------------------------------------------------------------------
local tween, token, started, duration = nil, 0, 0, 1
cancel.MouseButton1Click:Connect(function() Remote:FireServer("Cancel") end)

RunService.RenderStepped:Connect(function()
	if panel.Visible and cancel.Visible then
		local f = math.clamp((os.clock() - started) / duration, 0, 1)
		pct.Text = math.floor(f * 100) .. "%"
	end
end)

Remote.OnClientEvent:Connect(function(kind, info)
	token += 1
	local my = token
	if kind == "Begin" then
		local k = KIND[info.Kind] or KIND.Wash
		local sp = PetConfig.Species[info.Species]
		icon.BackgroundColor3 = k.Color; iconText.Text = info.Emoji or k.Icon
		badge.Text = sp and sp.Emoji or "🐾"
		title.Text = ("%s %s"):format(info.Label, info.PetName)
		sub.Text = "Stay close to your pet!"; sub.TextColor3 = SOFT
		cancel.Visible = true; reward.Visible = false
		if tween then tween:Cancel() end
		bar.Size = UDim2.fromScale(0, 1)
		started, duration = os.clock(), info.Duration
		panel.Visible = true
		pop(panel)
		nudgeToasts(true)
		cameraOnPet(info.Station)
		tween = TweenService:Create(bar, TweenInfo.new(info.Duration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		tween:Play()
	elseif kind == "End" then
		if tween then tween:Cancel() end
		cameraBack()
		cancel.Visible = false
		if info.Completed then
			bar.Size = UDim2.fromScale(1, 1); pct.Text = "100%"
			title.Text = "✨ " .. (info.Done or "All done!")
			iconText.Text = "💖"
			if info.Paid and info.Coins then
				reward.Text = ("+%d 💰"):format(info.Coins); reward.Visible = true; pop(reward)
				sub.Text = ("+%d Coins · +%d XP · your pet loves it!"):format(info.Coins, info.XP or 0)
			else
				sub.Text = "Your pet loves it!"
			end
			sub.TextColor3 = Color3.fromRGB(200, 120, 150)
		else
			title.Text = "Grooming stopped"
			sub.Text = info.Reason == "moved" and "You walked too far away - no reward" or "Cancelled - no reward"
			sub.TextColor3 = SOFT
		end
		task.delay(info.Completed and 2.6 or 1.6, function()
			if token == my then panel.Visible = false; nudgeToasts(false) end
		end)
	end
end)

-- Station props (everyone sees them) ------------------------------------------------
-- Parts are looked up lazily: with streaming, the Salon may arrive after this script starts.
local folder
local entries = {} -- [station model] = { Head, Handle, HeadHome, HandleHome, Light, WasActive }
local function stationFolder()
	if folder and folder.Parent then return folder end
	local world = workspace:FindFirstChild("PetShopWorld")
	local f2 = world and world:FindFirstChild("Floor2")
	local salon = f2 and f2:FindFirstChild("GroomingSalon")
	folder = salon and salon:FindFirstChild("Stations")
	return folder
end

RunService.RenderStepped:Connect(function()
	local f = stationFolder()
	if not f then return end
	local t = os.clock()
	for _, m in ipairs(f:GetChildren()) do
		local kind = m:GetAttribute("Kind")
		local e = entries[m]
		if not e then e = {}; entries[m] = e end
		local active = m:GetAttribute("Active") == true
		if kind == "Brush" then
			if not (e.Head and e.Head.Parent) then
				e.Head = m:FindFirstChild("BrushHead"); e.Handle = m:FindFirstChild("BrushHandle")
				if e.Head then e.HeadHome = e.Head.CFrame end
				if e.Handle then e.HandleHome = e.Handle.CFrame end
			end
			local spot = m:FindFirstChild("PetSpot")
			if e.Head and e.Handle and spot then
				if active then
					-- brush strokes back and forth along the pet's back, beside the head (never over the face)
					local stroke = math.sin(t * 5) * 0.8
					local cf = spot.CFrame * CFrame.new(0.15, 1.05, 0.75 + stroke * 0.75) * CFrame.Angles(0, math.rad(90), math.rad(-10)) -- along the back, behind the head
					e.Head.CFrame = cf
					e.Handle.CFrame = cf * CFrame.new(0.9, 0.2, 0)
					e.WasActive = true
				elseif e.WasActive then
					e.Head.CFrame = e.HeadHome; e.Handle.CFrame = e.HandleHome; e.WasActive = false
				end
			end
		elseif kind == "Dry" then
			if not (e.Light and e.Light.Parent) then e.Light = m:FindFirstChild("PowerLight", true) end
			if e.Light then
				e.Light.Color = active and Color3.fromHSV(0.08, 0.6, 0.85 + 0.15 * math.sin(t * 8)) or Color3.fromRGB(120, 220, 150)
			end
		end
	end
end)
