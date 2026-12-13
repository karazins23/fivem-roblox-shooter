--[[
	CameraController
	Over-the-shoulder third-person camera.

	- The mouse is locked to the centre of the screen and turns the camera.
	- Your character always faces where the camera looks (like shift-lock).
	- The camera sits over your right shoulder (Humanoid.CameraOffset).
	- Hold right mouse to aim: zoom in a little and tighten spread.
	- Hold Left Alt to free the mouse (to click on things).
	When you are sitting in a car or dead, the normal Roblox camera takes over.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local player = Players.LocalPlayer

local CameraController = {}
CameraController.aiming = false
CameraController.active = false

local function getCharacterParts(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid, root
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local humanoid, root = getCharacterParts()
	local freeMouse = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
	local active = humanoid ~= nil and root ~= nil and humanoid.Health > 0 and not humanoid.Sit
	CameraController.active = active and not freeMouse

	local blend = math.clamp(dt * 12, 0, 1)
	if active and humanoid and root then
		humanoid.AutoRotate = false
		if freeMouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		else
			-- This runs right after Roblox's camera script, so our lock wins.
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			UserInputService.MouseIconEnabled = false
		end

		-- Turn the character to face the same way as the camera (only left/right).
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
		end

		local aiming = CameraController.aiming and not freeMouse
		local targetOffset = if aiming then Config.AIM_SHOULDER_OFFSET else Config.SHOULDER_OFFSET
		local targetFov = if aiming then Config.AIM_FOV else Config.FOV
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(targetOffset, blend)
		camera.FieldOfView += (targetFov - camera.FieldOfView) * blend
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.CameraOffset = humanoid.CameraOffset:Lerp(Vector3.zero, blend)
		end
		camera.FieldOfView += (Config.FOV - camera.FieldOfView) * blend
	end
end

function CameraController.init()
	RunService:BindToRenderStep("ShoulderCamera", Enum.RenderPriority.Camera.Value + 1, update)

	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			CameraController.aiming = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			CameraController.aiming = false
		end
	end)
end

-- A small upward kick after each shot.
function CameraController.recoil(degrees: number)
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(math.rad(degrees), 0, 0)
end

return CameraController
