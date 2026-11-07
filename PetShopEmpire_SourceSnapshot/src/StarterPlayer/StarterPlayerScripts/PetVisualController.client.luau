--[[ PetVisualController
	Client-only polish for pets: rarer pets get a sparkle aura, and distant
	pets hide their name tags / effects to save performance.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local folder = workspace:WaitForChild("ActivePets")

local AURA = { Rare = Color3.fromRGB(90,160,255), Epic = Color3.fromRGB(180,110,255), Legendary = Color3.fromRGB(255,200,60) }
local FAR = 80

local function decorate(model)
	local root = model:WaitForChild("Root", 3)
	local color = AURA[model:GetAttribute("Rarity")]
	if not root or not color then return end
	local att = Instance.new("Attachment", root)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Aura"; pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = 6; pe.Lifetime = NumberRange.new(0.8, 1.4); pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180); pe.Size = NumberSequence.new(0.35, 0); pe.LightEmission = 0.8
	pe.Color = ColorSequence.new(color); pe.Parent = att
end

folder.ChildAdded:Connect(decorate)
for _, m in ipairs(folder:GetChildren()) do task.spawn(decorate, m) end

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < 0.5 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	for _, m in ipairs(folder:GetChildren()) do
		local root = m:FindFirstChild("Root")
		if root then
			local near = (root.Position - cam.CFrame.Position).Magnitude < FAR
			local aura = root:FindFirstChild("Aura", true)
			if aura then aura.Enabled = near end
		end
	end
end)
