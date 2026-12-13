--[[
	CarBuilder
	Builds a drivable greybox car: one solid chassis, a body welded on top, a driver's
	seat (VehicleSeat) and 3 passenger seats. The handling lives in Shared/CarPhysics.

	Front of the car = the chassis LookVector (-Z in its own space). The car is open-top
	so passengers can shoot out of it (and can be shot).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local CarBuilder = {}

local CHASSIS_SIZE = Vector3.new(7, 1.4, 15)
local SPAWN_HEIGHT = 2.6 -- chassis centre above the ground when spawned (it settles onto its springs)

-- Seats relative to the chassis centre. x < 0 is the left side. The first one is the driver.
local SEATS = {
	{ name = "Driver", offset = Vector3.new(-1.6, 1.0, -0.6) },
	{ name = "FrontPassenger", offset = Vector3.new(1.6, 1.0, -0.6) },
	{ name = "RearLeft", offset = Vector3.new(-1.6, 1.0, 3.4) },
	{ name = "RearRight", offset = Vector3.new(1.6, 1.0, 3.4) },
}

-- Suspension corners, at the bottom of the chassis.
local WHEELS = {
	WheelFL = Vector3.new(-3.1, -0.7, -5),
	WheelFR = Vector3.new(3.1, -0.7, -5),
	WheelRL = Vector3.new(-3.1, -0.7, 5),
	WheelRR = Vector3.new(3.1, -0.7, 5),
}

local function weld(chassis: BasePart, part: BasePart)
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = chassis
	constraint.Part1 = part
	constraint.Parent = part
end

local function addPart(
	car: Model,
	chassis: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	className: string?
): BasePart
	local part = Instance.new(className or "Part") :: BasePart
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Massless = true
	part.CollisionGroup = Config.CollisionGroups.Cars
	part.CFrame = chassis.CFrame * offset
	weld(chassis, part)
	part.Parent = car
	return part
end

-- Build a car at `cframe` (a point on the ground; the car faces the CFrame's look direction).
function CarBuilder.build(
	name: string,
	teamName: string,
	teamColor: Color3,
	cframe: CFrame,
	parent: Instance
): Model
	local car = Instance.new("Model")
	car.Name = name
	car:SetAttribute("Team", teamName)
	car:SetAttribute("Health", Config.Car.maxHealth)
	car:SetAttribute("Broken", false)

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = CHASSIS_SIZE
	chassis.CFrame = cframe * CFrame.new(0, SPAWN_HEIGHT, 0)
	chassis.Color = teamColor
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.2) -- density, friction, elasticity
	chassis.RootPriority = 100 -- keep the chassis as the physics root, even with people seated
	chassis.CollisionGroup = Config.CollisionGroups.Cars
	chassis.Parent = car
	car.PrimaryPart = chassis

	-- Forces the physics script sets every frame
	for wheelName, offset in WHEELS do
		local attachment = Instance.new("Attachment")
		attachment.Name = wheelName
		attachment.Position = offset
		attachment.Parent = chassis
		local force = Instance.new("VectorForce")
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = false
		force.Force = Vector3.zero
		force.Parent = attachment
	end
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis
	local drive = Instance.new("VectorForce")
	drive.Name = "Drive"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.ApplyAtCenterOfMass = true
	drive.Force = Vector3.zero
	drive.Parent = center
	local upright = Instance.new("Torque")
	upright.Name = "Upright"
	upright.Attachment0 = center
	upright.RelativeTo = Enum.ActuatorRelativeTo.World
	upright.Torque = Vector3.zero
	upright.Parent = center

	-- Body
	local body = teamColor
	local dark = Color3.fromRGB(30, 30, 30)
	addPart(car, chassis, "Hood", Vector3.new(7, 1.2, 4), CFrame.new(0, 1.2, -5.5), body)
	addPart(car, chassis, "Trunk", Vector3.new(7, 1.4, 2.6), CFrame.new(0, 1.3, 6.2), body)
	addPart(car, chassis, "DoorLeft", Vector3.new(0.4, 1.3, 8.4), CFrame.new(-3.3, 1.25, 0.8), body)
	addPart(car, chassis, "DoorRight", Vector3.new(0.4, 1.3, 8.4), CFrame.new(3.3, 1.25, 0.8), body)
	local windshield = addPart(
		car,
		chassis,
		"Windshield",
		Vector3.new(6.6, 2, 0.2),
		CFrame.new(0, 2.6, -3.4) * CFrame.Angles(math.rad(-20), 0, 0),
		Color3.fromRGB(170, 210, 230)
	)
	windshield.Transparency = 0.6
	windshield.CanCollide = false
	for _, x in { -2.6, 2.6 } do
		local light = addPart(
			car,
			chassis,
			"Headlight",
			Vector3.new(1.2, 0.5, 0.2),
			CFrame.new(x, 1.3, -7.55),
			Color3.fromRGB(255, 250, 220)
		)
		light.Material = Enum.Material.Neon
		light.CanCollide = false
	end

	-- Wheels are just for looks (the springs are invisible rays). Cylinders point along X = the axle.
	for _, offset in WHEELS do
		local wheel = addPart(
			car,
			chassis,
			"Wheel",
			Vector3.new(1, 2.6, 2.6),
			CFrame.new(offset.X * 1.08, -0.9, offset.Z),
			dark
		)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.CanCollide = false
	end

	-- Seats. CanTouch = false means you can't sit by bumping into a seat; you use F.
	for index, info in SEATS do
		local className = if index == 1 then "VehicleSeat" else "Seat"
		local seat = addPart(
			car,
			chassis,
			info.name,
			Vector3.new(1.8, 0.4, 1.8),
			CFrame.new(info.offset),
			dark,
			className
		)
		seat.CanTouch = false
		seat:SetAttribute("Side", if info.offset.X < 0 then "Left" else "Right")
		if seat:IsA("VehicleSeat") then
			-- We drive the car ourselves (CarPhysics), so turn off the seat's built-in motor and HUD.
			seat.MaxSpeed = 0
			seat.Torque = 0
			seat.HeadsUpDisplay = false
		end
	end

	-- Smoke shown when the car breaks down
	local smoke = Instance.new("Smoke")
	smoke.Name = "BrokenSmoke"
	smoke.Enabled = false
	smoke.Color = Color3.fromRGB(60, 60, 60)
	smoke.Size = 4
	smoke.RiseVelocity = 6
	local smokeAttachment = Instance.new("Attachment")
	smokeAttachment.Name = "SmokePoint"
	smokeAttachment.Position = Vector3.new(0, 1.5, -5.5)
	smokeAttachment.Parent = chassis
	smoke.Parent = smokeAttachment

	car.Parent = parent
	return car
end

function CarBuilder.getSeats(car: Model): { Seat | VehicleSeat }
	local seats = {}
	for _, info in SEATS do
		local seat = car:FindFirstChild(info.name)
		if seat then
			table.insert(seats, seat :: any)
		end
	end
	return seats
end

function CarBuilder.getDriverSeat(car: Model): VehicleSeat?
	return car:FindFirstChild("Driver") :: VehicleSeat?
end

-- Where a player getting out of `seat` should stand: beside their door, upright.
function CarBuilder.exitCFrame(car: Model, seat: BasePart): CFrame
	local chassis = car.PrimaryPart :: BasePart
	local cf = chassis.CFrame
	local flatRight = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
	local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if flatRight.Magnitude < 0.1 then
		flatRight, flatLook = Vector3.xAxis, -Vector3.zAxis
	end
	local sideSign = if seat:GetAttribute("Side") == "Left" then -1 else 1
	local position = seat.Position + flatRight.Unit * sideSign * 5.5
	position = Vector3.new(position.X, math.max(position.Y, chassis.Position.Y) + 2, position.Z)
	return CFrame.lookAt(position, position + flatLook.Unit)
end

return CarBuilder
