--[[
	VehicleService
	Spawns each team's cars, lets players get in and out with F, hands the car's physics
	to whoever is driving, simulates parked cars on the server, and breaks cars down
	when they take too much damage.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarPhysics = require(ReplicatedStorage.Shared.CarPhysics)
local CarBuilder = require(script.Parent.CarBuilder)
local GameState = require(script.Parent.GameState)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local VehicleService = {}

local ENTER_DISTANCE = 12 -- how close to a car you need to be to get in
local CAR_SPACING = 16 -- gap between parked cars in a garage

local carsFolder: Folder

local function getAliveHumanoid(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

function VehicleService.getCarFromPart(part: Instance?): Model?
	if not part or not carsFolder then
		return nil
	end
	local current: Instance? = part
	while current and current.Parent ~= carsFolder do
		current = current.Parent
	end
	return current :: Model?
end

-- Give the car's physics to its driver (smooth for them), or back to the server.
local function updateOwner(car: Model)
	local chassis = car.PrimaryPart
	local driverSeat = CarBuilder.getDriverSeat(car)
	if not chassis or not driverSeat or chassis.Anchored then
		return
	end
	local occupant = driverSeat.Occupant
	local player = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
	pcall(function()
		chassis:SetNetworkOwner(player) -- nil = server
	end)
	if not player then
		CarPhysics.clearForces(car)
	end
end

local function watchCar(car: Model)
	local driverSeat = CarBuilder.getDriverSeat(car)
	if driverSeat then
		driverSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			updateOwner(car)
		end)
	end
	updateOwner(car)
end

-- Park this team's cars in its garage, side by side.
function VehicleService.spawnTeamCars(teamInfo): { Model }
	local cars = {}
	for index = 1, Config.CARS_PER_TEAM do
		local sideways = (index - (Config.CARS_PER_TEAM + 1) / 2) * CAR_SPACING
		local cframe = teamInfo.garage * CFrame.new(sideways, 0, 0)
		local car = CarBuilder.build(
			teamInfo.name .. "Car" .. index,
			teamInfo.name,
			teamInfo.color.Color,
			cframe,
			carsFolder
		)
		watchCar(car)
		table.insert(cars, car)
	end
	return cars
end

function VehicleService.clearCars()
	carsFolder:ClearAllChildren()
end

local function exitSeat(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	if not seat then
		return
	end
	local car = VehicleService.getCarFromPart(seat)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	humanoid.Sit = false
	local character = humanoid.Parent :: Model
	if car then
		local exit = CarBuilder.exitCFrame(car, seat)
		task.defer(function()
			character:PivotTo(exit)
		end)
	end
end

local function findNearestCar(position: Vector3): Model?
	local best, bestDistance = nil, ENTER_DISTANCE
	for _, car in carsFolder:GetChildren() do
		if car:IsA("Model") and car.PrimaryPart and not car:GetAttribute("Broken") then
			local distance = (car.PrimaryPart.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = car, distance
			end
		end
	end
	return best
end

-- F pressed: get out if sitting in a car, otherwise get into the nearest one.
-- You take the driver's seat if it's free, otherwise the closest free passenger seat.
local function onToggle(player: Player)
	local humanoid = getAliveHumanoid(player)
	local character = player.Character
	if not humanoid or not character or not character:GetAttribute("InRound") then
		return
	end
	if humanoid.SeatPart then
		exitSeat(humanoid)
		return
	end
	local phase = GameState.get("Phase")
	if phase ~= Config.Phase.Prep and phase ~= Config.Phase.Live then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local car = findNearestCar(root.Position)
	if not car then
		return
	end
	local chosen = nil
	local driverSeat = CarBuilder.getDriverSeat(car)
	if driverSeat and not driverSeat.Occupant then
		chosen = driverSeat
	else
		local bestDistance = math.huge
		for _, seat in CarBuilder.getSeats(car) do
			if not seat.Occupant then
				local distance = (seat.Position - root.Position).Magnitude
				if distance < bestDistance then
					chosen, bestDistance = seat, distance
				end
			end
		end
	end
	if chosen then
		chosen:Sit(humanoid)
	end
end

-- Bullets hitting a car. Returns true if this hit broke it down.
function VehicleService.damageCar(car: Model, amount: number): boolean
	if car:GetAttribute("Broken") then
		return false
	end
	local health = math.max(0, (car:GetAttribute("Health") or 0) - amount)
	car:SetAttribute("Health", health)
	if health > 0 then
		return false
	end
	car:SetAttribute("Broken", true)
	local chassis = car.PrimaryPart
	local smoke = chassis and chassis:FindFirstChild("BrokenSmoke", true)
	if smoke and smoke:IsA("Smoke") then
		smoke.Enabled = true
	end
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Windshield" then
			part.Color = part.Color:Lerp(Color3.fromRGB(35, 35, 35), 0.7)
		end
	end
	return true
end

function VehicleService.init()
	carsFolder = workspace:FindFirstChild("Cars") :: Folder
	if not carsFolder then
		carsFolder = Instance.new("Folder")
		carsFolder.Name = "Cars"
		carsFolder.Parent = workspace
	end

	Remotes.Vehicle.OnServerEvent:Connect(onToggle)

	-- The server simulates every car nobody is driving (parked cars, or passengers only),
	-- so parked cars sit on their springs instead of dropping to the ground.
	RunService.PreSimulation:Connect(function(dt)
		for _, car in carsFolder:GetChildren() do
			if car:IsA("Model") then
				local driverSeat = CarBuilder.getDriverSeat(car)
				if driverSeat and not driverSeat.Occupant then
					CarPhysics.step(car, 0, 0, true, dt)
				end
			end
		end
	end)
end

return VehicleService
