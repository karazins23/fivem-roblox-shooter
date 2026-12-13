--[[
	CameraController
	Free third-person camera in the style of open-world crime games.

	- Moving the mouse always orbits the camera around you (the cursor is hidden).
	- Walking: your character turns to face the way it moves, NOT locked to the camera.
	- Hold right mouse to aim: the camera moves over your right shoulder, zooms in a
	  little, and your character turns to face where you aim.
	- Shooting without aiming (hip fire) briefly turns you towards the crosshair.
	- In a car the camera pulls further back.
	- Hold Left Alt to free the mouse cursor.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local player = Players.LocalPlayer

local CameraController = {}
CameraController.aiming = false -- right mouse held (and allowed to aim)
CameraController.active = false -- you can shoot: alive, Alt not held, not mid-roll
CameraController.suppressShooting = false -- set by MovementController during a roll

local rightMouseHeld = false
local faceCameraUntil = 0
local currentDistance = 0

local function setDistance(distance: number)
	if currentDistance ~= distance then
		currentDistance = distance
		player.CameraMinZoomDistance = distance
		player.CameraMaxZoomDistance = distance
	end
end

-- Turn the character towards the camera for a moment (used by hip fire).
function CameraController.faceCamera(seconds: number)
	faceCameraUntil = math.max(faceCameraUntil, os.clock() + seconds)
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local alive = humanoid ~= nil and root ~= nil and humanoid.Health > 0
	local freeMouse = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt)
	local seat = humanoid and humanoid.SeatPart
	local driving = seat ~= nil and seat:IsA("VehicleSeat")

	local controlsMouse = alive and not freeMouse
	CameraController.active = controlsMouse and not CameraController.suppressShooting
	CameraController.aiming = rightMouseHeld and controlsMouse and not driving

	if controlsMouse then
		-- This runs right after Roblox's camera script each frame, so our mouse lock wins.
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end

	setDistance(if seat then Config.CAR_CAMERA_DISTANCE else Config.CAMERA_DISTANCE)

	local blend = math.clamp(dt * 12, 0, 1)
	local aiming = CameraController.aiming
	if humanoid and root and alive then
		local faceCamera = (aiming or os.clock() < faceCameraUntil) and not seat
		humanoid.AutoRotate = not faceCamera
		if faceCamera then
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.01 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
			end
		end
		local targetOffset = if aiming and not seat then Config.AIM_SHOULDER_OFFSET else Vector3.zero
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(targetOffset, blend)
	end
	local targetFov = if aiming then Config.AIM_FOV else Config.FOV
	camera.FieldOfView += (targetFov - camera.FieldOfView) * blend
end

function CameraController.init()
	RunService:BindToRenderStep("ThirdPersonCamera", Enum.RenderPriority.Camera.Value + 1, update)

	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rightMouseHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rightMouseHeld = false
		end
	end)
end

-- Kick the camera after a shot: mostly up, a little left or right.
function CameraController.recoil(upDegrees: number, sideDegrees: number)
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(math.rad(upDegrees), math.rad(sideDegrees), 0)
end

return CameraController
