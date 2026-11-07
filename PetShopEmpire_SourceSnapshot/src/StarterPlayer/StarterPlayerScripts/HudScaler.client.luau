--[[ HudScaler
	The HUD was designed for a PC screen (about 1280x720). On phones and small windows this
	scales it down so it fits, and on touch screens moves the menu buttons to the top-right so
	they don't sit under Roblox's jump button. Big screens keep the original layout.
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD")
local stats = gui:WaitForChild("Stats")
local menu = gui:WaitForChild("Menu")
local panel = gui:WaitForChild("Panel")
local toasts = gui:FindFirstChild("Toasts")
local hatch = gui:FindFirstChild("HatchPopup")

local DESIGN_W, DESIGN_H = 1280, 720
local JUMP_SPACE = 100 -- room left at the bottom-right for the mobile jump button

-- remember the original (PC) layout
local orig = {
	MenuPos = menu.Position, MenuAnchor = menu.AnchorPoint,
	PanelSize = panel.Size,
}
local constraint = panel:FindFirstChildOfClass("UISizeConstraint")
local origMax = constraint and constraint.MaxSize

local function setScale(obj, s)
	if not obj then return end
	obj:SetAttribute("BaseScale", s)
	local ui = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", obj)
	ui.Scale = s
end

local function apply()
	local size = gui.AbsoluteSize
	local W, H = size.X, size.Y
	if W < 50 or H < 50 then return end
	local s = math.clamp(math.min(W / DESIGN_W, H / DESIGN_H), 0.45, 1)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local small = s < 0.9

	setScale(stats, math.max(s, 0.5))
	setScale(toasts, math.max(s, 0.6))
	setScale(hatch, math.max(s, 0.6))

	-- menu buttons: on touch screens go to the top-right, sized to stay clear of the jump button
	local menuH = menu.Size.Y.Offset
	if touch and small then
		local ms = math.clamp(math.min(math.max(s, 0.55), (H - JUMP_SPACE - 10) / menuH), 0.4, 1)
		setScale(menu, ms)
		menu.AnchorPoint = Vector2.new(1, 0)
		menu.Position = UDim2.new(1, -8, 0, 8)
	else
		setScale(menu, math.min(s, (H - 20) / menuH))
		menu.AnchorPoint = orig.MenuAnchor
		menu.Position = orig.MenuPos
	end

	-- panel: on small screens fill most of the screen, with the contents scaled to fit
	if small then
		local ps = math.clamp(H / 560, 0.5, 1)
		setScale(panel, ps)
		if constraint then constraint.MaxSize = Vector2.new(math.huge, math.huge) end
		panel.Size = UDim2.fromOffset(math.min(W * 0.78 / ps, 760), math.min(H * 0.9 / ps, 560))
	else
		setScale(panel, 1)
		if constraint and origMax then constraint.MaxSize = origMax end
		panel.Size = orig.PanelSize
	end
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
UserInputService.LastInputTypeChanged:Connect(apply)
apply()
