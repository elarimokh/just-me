--[[ InteractionController
	Local-only feedback for world prompts (hearts, sparkles). The real effects
	(rewards, hatching, purchases) are decided on the server.
]]
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local function burst(part, emoji)
	for i = 1, 5 do
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(40, 40); bb.AlwaysOnTop = true; bb.Adornee = part
		bb.StudsOffset = Vector3.new((math.random() - 0.5) * 3, 3, 0)
		local t = Instance.new("TextLabel", bb)
		t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Text = emoji; t.TextScaled = true
		bb.Parent = part
		TweenService:Create(bb, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { StudsOffset = bb.StudsOffset + Vector3.new(0, 4, 0) }):Play()
		TweenService:Create(t, TweenInfo.new(1.2), { TextTransparency = 1 }):Play()
		game:GetService("Debris"):AddItem(bb, 1.3)
		task.wait(0.08)
	end
end

local EMOJI = {
	DisplayPrompt = "💖", RestockPrompt = "📦", HatchPrompt = "✨", CleanPrompt = "🧽",
	ServePrompt = "🛍️", TalkPrompt = "🎁", ShopPrompt = "🏪",
}

-- Shop bays: the prompt says "Open My Shop" on your own bay and "Visit" on everyone else's.
-- (Only the text changes here; the server still decides who may open a bay.)
local me = game:GetService("Players").LocalPlayer
local function labelBay(bay)
	local pp = bay:FindFirstChild("ShopPrompt", true)
	if not pp then return end
	local mine = bay:GetAttribute("OwnerUserId") == me.UserId
	pp.ActionText = mine and "Open My Shop" or "Visit"
end
local bays = workspace:WaitForChild("PersonalBays", 10)
if bays then
	for _, bay in ipairs(bays:GetChildren()) do
		labelBay(bay)
		bay:GetAttributeChangedSignal("OwnerUserId"):Connect(function() labelBay(bay) end)
	end
end
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local e = EMOJI[prompt.Name]
	if e and prompt.Parent and prompt.Parent:IsA("BasePart") then task.spawn(burst, prompt.Parent, e) end
end)
