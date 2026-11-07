-- CameraController: friendly third-person framing. On spawn the camera looks into the shop.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

player.CharacterAdded:Connect(function(char)
	local hrp = char:WaitForChild("HumanoidRootPart")
	task.wait(0.1)
	-- face the fountain and reception when you arrive
	local look = Vector3.new(0, hrp.Position.Y, 20)
	hrp.CFrame = CFrame.lookAt(hrp.Position, look)
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(hrp.Position + Vector3.new(0, 7, 16), hrp.Position + Vector3.new(0, 2, -10))
end)
