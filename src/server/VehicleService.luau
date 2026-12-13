--[[
	VehicleService
	Spawns each team's cars, lets players get in and out with F (with a short door
	animation, so nobody can hop out and shoot instantly), hands the car's physics
	to whoever is driving, simulates parked cars on the server, and breaks cars down
	when they take too much damage.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CarPhysics = require(ReplicatedStorage.Shared.CarPhysics)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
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

-- Getting in and out ---------------------------------------------------------------------
-- Both take a moment: the door swings open and the character climbs in or out.
-- While that happens the character is "busy" (BusyUntil attribute): no shooting, and
-- pressing F again does nothing. This stops instant hop-out-and-shoot plays.

local busy: { [Player]: boolean } = {}

local function setBusyFor(character: Model, seconds: number)
	character:SetAttribute("BusyUntil", workspace:GetServerTimeNow() + seconds)
end

-- Move the character's root smoothly. `path(alpha)` returns where it should be (alpha 0..1).
-- The root is anchored while this runs, so the player's own movement can't fight it.
-- Returns false if it was cut short (died, car removed...).
local function playMove(
	root: BasePart,
	humanoid: Humanoid,
	duration: number,
	path: (number) -> CFrame?
): boolean
	local start = os.clock()
	while true do
		if humanoid.Health <= 0 or not root.Parent then
			return false
		end
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		local eased = alpha * alpha * (3 - 2 * alpha) -- smoothstep: slow start, slow end
		local target = path(eased)
		if not target then
			return false
		end
		root.CFrame = target
		if alpha >= 1 then
			return true
		end
		RunService.Heartbeat:Wait()
	end
end

-- Where to stand outside a seat's door, facing the car (relative to the car right now).
local function doorStandCFrame(car: Model, seat: BasePart): CFrame
	local exit = CarBuilder.exitCFrame(car, seat)
	local lookAt = Vector3.new(seat.Position.X, exit.Position.Y, seat.Position.Z)
	return CFrame.lookAt(exit.Position, lookAt)
end

local function enterCar(player: Player, humanoid: Humanoid, car: Model, seat: Seat | VehicleSeat)
	local character = humanoid.Parent :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	busy[player] = true
	setBusyFor(character, Config.ENTER_CAR_TIME + 0.2)
	seat:SetAttribute("ReservedBy", player.UserId) -- nobody else can take this seat meanwhile
	local doorName = seat:GetAttribute("Door")
	if doorName then
		CarBuilder.setDoor(car, doorName, true, 0.3)
	end

	root.Anchored = true
	local startCFrame = root.CFrame
	local function stillValid(): boolean
		return car.Parent ~= nil
			and seat.Parent ~= nil
			and seat.Occupant == nil
			and not car:GetAttribute("Broken")
	end
	-- 1. Step to the door (40% of the time), 2. climb into the seat (60%).
	local ok = playMove(root, humanoid, Config.ENTER_CAR_TIME, function(alpha)
		if not stillValid() then
			return nil
		end
		local door = doorStandCFrame(car, seat)
		if alpha < 0.4 then
			return startCFrame:Lerp(door, alpha / 0.4)
		end
		local inSeat = CFrame.lookAt(seat.Position, seat.Position + seat.CFrame.LookVector)
			* CFrame.new(0, 2, 0)
		local t = (alpha - 0.4) / 0.6
		-- duck a little on the way in
		return door:Lerp(inSeat, t) * CFrame.new(0, -math.sin(t * math.pi) * 0.8, 0)
	end)

	root.Anchored = false
	seat:SetAttribute("ReservedBy", nil)
	if ok and stillValid() then
		seat:Sit(humanoid)
	end
	if doorName then
		task.delay(0.1, function()
			if car.Parent then
				CarBuilder.setDoor(car, doorName, false, 0.3)
			end
		end)
	end
	busy[player] = nil
end

local function exitCar(player: Player, humanoid: Humanoid)
	local seat = humanoid.SeatPart
	local character = humanoid.Parent :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not seat or not root then
		return
	end
	local car = VehicleService.getCarFromPart(seat)
	local carVelocity = if car and car.PrimaryPart
		then car.PrimaryPart.AssemblyLinearVelocity
		else Vector3.zero
	busy[player] = true
	setBusyFor(character, Config.EXIT_CAR_TIME + Config.EXIT_SHOOT_DELAY)
	local doorName = seat:GetAttribute("Door")
	if car and doorName then
		CarBuilder.setDoor(car, doorName, true, 0.25)
	end

	-- Unseat and hold the character where they are, then move them out beside the door.
	local startCFrame = root.CFrame
	local outside = if car then CarBuilder.exitCFrame(car, seat) else startCFrame + Vector3.new(0, 3, 0)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	humanoid.Sit = false
	root.Anchored = true
	root.CFrame = startCFrame
	playMove(root, humanoid, Config.EXIT_CAR_TIME, function(alpha)
		-- rise up a bit then step out
		return startCFrame:Lerp(outside, alpha) * CFrame.new(0, math.sin(alpha * math.pi) * 0.6, 0)
	end)
	root.Anchored = false
	root.AssemblyLinearVelocity = Vector3.zero
	-- Hop-out boost: the player's computer keeps some of the car's speed (MovementController).
	local hop = MovementConfig.HopOut
	local carry = Vector3.new(carVelocity.X, 0, carVelocity.Z) * hop.carry
	if carry.Magnitude > hop.maxSpeed then
		carry = carry.Unit * hop.maxSpeed
	end
	character:SetAttribute("HopOutVelocity", carry)
	character:SetAttribute("HopOutAt", os.clock())

	if car and doorName then
		task.delay(0.15, function()
			if car.Parent then
				CarBuilder.setDoor(car, doorName, false, 0.3)
			end
		end)
	end
	busy[player] = nil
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

local function seatIsFree(seat: Seat | VehicleSeat): boolean
	return seat.Occupant == nil and seat:GetAttribute("ReservedBy") == nil
end

-- F pressed: get out if sitting in a car, otherwise get into the nearest one.
-- You take the driver's seat if it's free, otherwise the closest free passenger seat.
local function onToggle(player: Player)
	if busy[player] then
		return
	end
	local humanoid = getAliveHumanoid(player)
	local character = player.Character
	if not humanoid or not character or not character:GetAttribute("InRound") then
		return
	end
	if humanoid.SeatPart then
		exitCar(player, humanoid)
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
	if driverSeat and seatIsFree(driverSeat) then
		chosen = driverSeat
	else
		local bestDistance = math.huge
		for _, seat in CarBuilder.getSeats(car) do
			if seatIsFree(seat) then
				local distance = (seat.Position - root.Position).Magnitude
				if distance < bestDistance then
					chosen, bestDistance = seat, distance
				end
			end
		end
	end
	if chosen then
		enterCar(player, humanoid, car, chosen)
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

	Remotes.Vehicle.OnServerEvent:Connect(function(player)
		task.spawn(onToggle, player) -- the animations wait, so don't hold up other events
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)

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
