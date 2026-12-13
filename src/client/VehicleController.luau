--[[
	VehicleController
	Cars on the client.

	- F: get into the nearest car (driver seat if free) or get out.
	- While you are the driver, this computer runs the car's physics (Shared/CarPhysics),
	  so steering feels instant. W/S = gas/brake/reverse, A/D = steer, Space = handbrake.
	- Hold Left Shift for nitro (uses the boost meter, which refills over time).
	- Space never throws you out of a car (only F does).
	- Cars can't move until the round goes live.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarPhysics = require(ReplicatedStorage.Shared.CarPhysics)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local gameState = ReplicatedStorage:WaitForChild("GameState")
local player = Players.LocalPlayer

local VehicleController = {}

local ENTER_DISTANCE = 12 -- keep in sync with the server's VehicleService
local BLOCK_JUMP = "BlockJumpInCar"

local handbrake = false
local blocking = false

-- Nitro meter (0..100). Kept on this computer only; it's just for the driver.
VehicleController.boostMeter = 100
VehicleController.boosting = false

-- The car the player is sitting in (and whether they are the driver), if any.
function VehicleController.getCurrentCar(): (Model?, boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat then
		return nil, false
	end
	local car = seat.Parent
	if car and car:IsA("Model") and car.Parent == workspace:FindFirstChild("Cars") then
		return car, seat:IsA("VehicleSeat")
	end
	return nil, false
end

-- The nearest car you could get into right now (for the "F Enter" prompt).
function VehicleController.getNearbyCar(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cars = workspace:FindFirstChild("Cars")
	if not root or not cars or not character:GetAttribute("InRound") then
		return nil
	end
	local best, bestDistance = nil, ENTER_DISTANCE
	for _, car in cars:GetChildren() do
		if car:IsA("Model") and car.PrimaryPart and not car:GetAttribute("Broken") then
			local distance = (car.PrimaryPart.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = car, distance
			end
		end
	end
	return best
end

function VehicleController.getGear(car: Model): number
	return CarPhysics.getGear(car)
end

local function onJumpKey(_, inputState: Enum.UserInputState)
	-- Space in a car = handbrake (and never "jump out")
	handbrake = inputState == Enum.UserInputState.Begin or inputState == Enum.UserInputState.Change
	return Enum.ContextActionResult.Sink
end

function VehicleController.init()
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.F then
			Remotes.Vehicle:FireServer()
		end
	end)

	-- While sitting in any car, take over the Space key.
	RunService.Heartbeat:Connect(function()
		local car = VehicleController.getCurrentCar()
		if car and not blocking then
			ContextActionService:BindActionAtPriority(
				BLOCK_JUMP,
				onJumpKey,
				false,
				Enum.ContextActionPriority.High.Value + 100,
				Enum.KeyCode.Space,
				Enum.KeyCode.ButtonA
			)
			blocking = true
		elseif not car and blocking then
			ContextActionService:UnbindAction(BLOCK_JUMP)
			blocking = false
			handbrake = false
		end
	end)

	-- The nitro meter refills whenever you're not boosting.
	RunService.Heartbeat:Connect(function(dt)
		if not VehicleController.boosting then
			VehicleController.boostMeter =
				math.min(100, VehicleController.boostMeter + MovementConfig.Nitro.refillPerSecond * dt)
		end
	end)

	-- Drive (only when we are the driver).
	RunService.PreSimulation:Connect(function(dt)
		local car, isDriver = VehicleController.getCurrentCar()
		if not car or not isDriver then
			VehicleController.boosting = false
			return
		end
		local seat = car:FindFirstChild("Driver") :: VehicleSeat?
		if not seat then
			return
		end
		local live = gameState:GetAttribute("Phase") == Config.Phase.Live
		local throttle = if live then seat.ThrottleFloat else 0
		local steer = if live then seat.SteerFloat else 0

		-- Nitro
		local nitro = MovementConfig.Nitro
		local wantsBoost = live and throttle > 0.05 and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		if
			wantsBoost
			and (VehicleController.boosting or VehicleController.boostMeter >= nitro.minimumToStart)
		then
			VehicleController.boosting = VehicleController.boostMeter > 0
		else
			VehicleController.boosting = false
		end
		if VehicleController.boosting then
			VehicleController.boostMeter =
				math.max(0, VehicleController.boostMeter - nitro.drainPerSecond * dt)
		end

		CarPhysics.step(car, throttle, steer, handbrake or not live, dt, VehicleController.boosting)
	end)
end

return VehicleController
