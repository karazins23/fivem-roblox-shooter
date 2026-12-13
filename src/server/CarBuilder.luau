--[[
	CarBuilder
	Builds a drivable greybox car: one solid chassis, a body welded on top, a driver's
	seat (VehicleSeat) and 3 passenger seats. The handling lives in Shared/CarPhysics.

	Front of the car = the chassis LookVector (-Z in its own space). The car is open-top
	so passengers can shoot out of it (and can be shot).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local ModelLibrary = require(script.Parent.ModelLibrary)

local CarBuilder = {}

local CHASSIS_SIZE = Vector3.new(7, 1.4, 15)
local SPAWN_HEIGHT = 2.6 -- chassis centre above the ground when spawned (it settles onto its springs)

-- Seats relative to the chassis centre. x < 0 is the left side. The first one is the driver.
local SEATS = {
	{ name = "Driver", offset = Vector3.new(-1.6, 1.0, -0.6), door = "DoorFL" },
	{ name = "FrontPassenger", offset = Vector3.new(1.6, 1.0, -0.6), door = "DoorFR" },
	{ name = "RearLeft", offset = Vector3.new(-1.6, 1.0, 3.4), door = "DoorRL" },
	{ name = "RearRight", offset = Vector3.new(1.6, 1.0, 3.4), door = "DoorRR" },
}

-- Doors: hinge position (front edge of the door) and how far they swing open.
local DOOR_LENGTH = 4.2
local DOORS = {
	DoorFL = { hinge = Vector3.new(-3.3, 1.25, -3.4), openAngle = math.rad(-65) },
	DoorFR = { hinge = Vector3.new(3.3, 1.25, -3.4), openAngle = math.rad(65) },
	DoorRL = { hinge = Vector3.new(-3.3, 1.25, 0.8), openAngle = math.rad(-65) },
	DoorRR = { hinge = Vector3.new(3.3, 1.25, 0.8), openAngle = math.rad(65) },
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
	chassis.Reflectance = 0.12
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

	-- Body ------------------------------------------------------------------------------
	local paint = teamColor:Lerp(Color3.fromRGB(20, 20, 25), 0.15)
	local trim = Color3.fromRGB(25, 25, 28)
	local chrome = Color3.fromRGB(190, 190, 195)
	local function body(
		partName: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?
	): BasePart
		local part = addPart(car, chassis, partName, size, offset, color)
		if material then
			part.Material = material
		end
		return part
	end
	local function decor(
		partName: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?
	): BasePart
		local part = body(partName, size, offset, color, material)
		part.CanCollide = false
		return part
	end

	body("Hood", Vector3.new(7, 1.2, 4), CFrame.new(0, 1.2, -5.5), paint, Enum.Material.SmoothPlastic).Reflectance =
		0.12
	body("Trunk", Vector3.new(7, 1.4, 2.8), CFrame.new(0, 1.3, 6.1), paint, Enum.Material.SmoothPlastic).Reflectance =
		0.12
	decor("HoodStripe", Vector3.new(1.2, 0.05, 4), CFrame.new(0, 1.82, -5.5), Color3.fromRGB(235, 235, 235))
	decor("FrontBumper", Vector3.new(7.4, 0.9, 0.8), CFrame.new(0, -0.1, -7.75), trim)
	decor("RearBumper", Vector3.new(7.4, 0.9, 0.8), CFrame.new(0, -0.1, 7.75), trim)
	decor("Grille", Vector3.new(3.4, 0.7, 0.1), CFrame.new(0, 1.0, -7.55), trim, Enum.Material.DiamondPlate)
	decor("Dashboard", Vector3.new(6.4, 0.8, 0.8), CFrame.new(0, 1.2, -2.9), trim)
	local windshield = decor(
		"Windshield",
		Vector3.new(6.6, 2, 0.2),
		CFrame.new(0, 2.6, -3.4) * CFrame.Angles(math.rad(-20), 0, 0),
		Color3.fromRGB(150, 190, 215),
		Enum.Material.Glass
	)
	windshield.Transparency = 0.55
	windshield.Reflectance = 0.25
	decor(
		"WindshieldFrame",
		Vector3.new(6.8, 0.25, 0.3),
		CFrame.new(0, 3.55, -3.05) * CFrame.Angles(math.rad(-20), 0, 0),
		trim
	)
	for _, x in { -3.6, 3.6 } do
		decor("Mirror", Vector3.new(0.6, 0.4, 0.3), CFrame.new(x, 2.1, -3.3), paint)
	end
	for _, x in { -2.6, 2.6 } do
		decor(
			"Headlight",
			Vector3.new(1.3, 0.5, 0.2),
			CFrame.new(x, 1.3, -7.55),
			Color3.fromRGB(255, 250, 225),
			Enum.Material.Neon
		)
		decor(
			"Taillight",
			Vector3.new(1.3, 0.4, 0.2),
			CFrame.new(x, 1.35, 7.55),
			Color3.fromRGB(200, 20, 20),
			Enum.Material.Neon
		)
	end

	-- Doors swing open on a hinge at their front edge (see CarBuilder.setDoor).
	for doorName, info in DOORS do
		local door = Instance.new("Part")
		door.Name = doorName
		door.Size = Vector3.new(0.35, 1.3, DOOR_LENGTH)
		door.Color = paint
		door.Material = Enum.Material.SmoothPlastic
		door.Reflectance = 0.12
		door.Massless = true
		door.CanCollide = false
		door.CollisionGroup = Config.CollisionGroups.Cars
		local hinge = Instance.new("Weld")
		hinge.Name = "Hinge"
		hinge.Part0 = chassis
		hinge.Part1 = door
		hinge.C0 = CFrame.new(info.hinge)
		hinge.C1 = CFrame.new(0, 0, -DOOR_LENGTH / 2) -- the door's front edge sits on the hinge
		door.CFrame = chassis.CFrame * hinge.C0 * hinge.C1:Inverse() -- so it's in place before the car exists
		hinge.Parent = door
		door:SetAttribute("OpenAngle", info.openAngle)
		door.Parent = car
	end

	-- Wheels: a tyre and a rim. They're only for looks (the springs are invisible rays),
	-- and every player's computer spins and steers them locally (see client WheelAnimator).
	for wheelName, offset in WHEELS do
		local position = Vector3.new(offset.X * 1.08, -0.9, offset.Z)
		local tyre = Instance.new("Part")
		tyre.Name = "Tyre"
		tyre.Shape = Enum.PartType.Cylinder -- cylinders point along X = the axle
		tyre.Size = Vector3.new(1, 2.6, 2.6)
		tyre.Color = Color3.fromRGB(28, 28, 28)
		tyre.Material = Enum.Material.Rubber
		tyre.Massless = true
		tyre.CanCollide = false
		tyre.CollisionGroup = Config.CollisionGroups.Cars
		tyre:SetAttribute("Front", string.sub(wheelName, -2, -2) == "F")
		tyre:SetAttribute("BaseOffset", position)
		local axle = Instance.new("Weld")
		axle.Name = "Axle"
		axle.Part0 = chassis
		axle.Part1 = tyre
		axle.C0 = CFrame.new(position)
		tyre.CFrame = chassis.CFrame * axle.C0
		axle.Parent = tyre
		tyre.Parent = car

		local rim = Instance.new("Part")
		rim.Name = "Rim"
		rim.Shape = Enum.PartType.Cylinder
		rim.Size = Vector3.new(1.1, 1.5, 1.5)
		rim.Color = chrome
		rim.Material = Enum.Material.Metal
		rim.Massless = true
		rim.CanCollide = false
		rim.CollisionGroup = Config.CollisionGroups.Cars
		rim.CFrame = chassis.CFrame * CFrame.new(position)
		local rimWeld = Instance.new("WeldConstraint")
		rimWeld.Part0 = tyre
		rimWeld.Part1 = rim
		rimWeld.Parent = rim
		rim.Parent = car
		-- Two spokes across the rim, so you can see the wheel turning.
		for _, angle in { 0, math.pi / 2 } do
			local spoke = Instance.new("Part")
			spoke.Name = "Spoke"
			spoke.Size = Vector3.new(1.15, 1.4, 0.3)
			spoke.Color = Color3.fromRGB(70, 70, 75)
			spoke.Material = Enum.Material.Metal
			spoke.Massless = true
			spoke.CanCollide = false
			spoke.CanQuery = false
			spoke.CollisionGroup = Config.CollisionGroups.Cars
			spoke.CFrame = chassis.CFrame * CFrame.new(position) * CFrame.Angles(angle, 0, 0)
			local spokeWeld = Instance.new("WeldConstraint")
			spokeWeld.Part0 = tyre
			spokeWeld.Part1 = spoke
			spokeWeld.Parent = spoke
			spoke.Parent = car
		end
	end

	-- Seats with seat backs. CanTouch = false means you can't sit by bumping into a seat; you use F.
	for index, info in SEATS do
		local className = if index == 1 then "VehicleSeat" else "Seat"
		local seat = addPart(
			car,
			chassis,
			info.name,
			Vector3.new(1.8, 0.4, 1.8),
			CFrame.new(info.offset),
			trim,
			className
		)
		seat.CanTouch = false
		seat:SetAttribute("Side", if info.offset.X < 0 then "Left" else "Right")
		seat:SetAttribute("Door", info.door)
		if seat:IsA("VehicleSeat") then
			-- We drive the car ourselves (CarPhysics), so turn off the seat's built-in motor and HUD.
			seat.MaxSpeed = 0
			seat.Torque = 0
			seat.HeadsUpDisplay = false
		end
		decor(
			"SeatBack",
			Vector3.new(1.8, 1.8, 0.4),
			CFrame.new(info.offset + Vector3.new(0, 1.0, 1.0)),
			trim,
			Enum.Material.Fabric
		)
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

	-- A real 3D car model (assets/Models/Car) replaces the greybox body if there is one.
	-- A model named "TeamCar" wins; otherwise the first one is used.
	local template = ModelLibrary.find("Car", "TeamCar") or ModelLibrary.list("Car")[1]
	if template then
		CarBuilder.applyCustomBody(car, chassis, template, paint)
	end

	car.Parent = parent
	return car
end

-- How far below the chassis centre the ground is when the car rests on its springs.
local GROUND_BELOW_CHASSIS = 2.2
local CUSTOM_BODY_SIZE = Vector3.new(8, 0, 16.5) -- the space a custom model is scaled to fit (width, -, length)

-- The closest part called `name` (or whose name starts with `prefix`) to `position`.
local function nearest(car: Model, position: Vector3, match: (BasePart) -> boolean): BasePart?
	local best, bestDistance = nil, math.huge
	for _, part in car:GetChildren() do
		if part:IsA("BasePart") and match(part) then
			local distance = (part.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = part, distance
			end
		end
	end
	return best
end

-- Hide the greybox body and weld a cleaned copy of a real car model in its place.
-- The greybox chassis, seats and doors stay (invisible) because the physics and the
-- get-in/out system use them.
-- Parts of the model whose names start with "Door" are welded to the nearest greybox
-- door, so they swing open with it; parts starting with "Wheel" are welded to the nearest
-- greybox tyre, so they spin and steer. Parts named ..._Paint get the team colour.
function CarBuilder.applyCustomBody(car: Model, chassis: BasePart, template: Model, paint: Color3?)
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			if part ~= chassis then
				part.CanQuery = false -- bullets hit the new model instead
			end
		end
	end
	local customBody = ModelLibrary.cleanCopy(template, false)
	customBody.Name = "CustomBody"
	local ground = chassis.CFrame * CFrame.new(0, -GROUND_BELOW_CHASSIS, 0)
	ModelLibrary.fitTo(customBody, ground, CUSTOM_BODY_SIZE, true, template)
	if paint then
		ModelLibrary.paint(customBody, paint)
	end
	for _, part in customBody:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = Config.CollisionGroups.Cars
			local holder: BasePart = chassis
			if string.sub(part.Name, 1, 4) == "Door" then
				holder = nearest(car, part.Position, function(candidate)
					return DOORS[candidate.Name] ~= nil
				end) or chassis
			elseif string.sub(part.Name, 1, 5) == "Wheel" then
				holder = nearest(car, part.Position, function(candidate)
					return candidate.Name == "Tyre"
				end) or chassis
			end
			weld(holder, part)
		end
	end
	customBody.Parent = car
	car:SetAttribute("CustomBody", true)
end

-- Swing a door open or shut over `duration` seconds.
function CarBuilder.setDoor(car: Model, doorName: string, open: boolean, duration: number)
	local door = car:FindFirstChild(doorName)
	local hinge = door and door:FindFirstChild("Hinge")
	if not door or not hinge or not hinge:IsA("Weld") then
		return
	end
	local info = DOORS[doorName]
	local angle = if open then door:GetAttribute("OpenAngle") or 0 else 0
	local target = CFrame.new(info.hinge) * CFrame.Angles(0, angle, 0)
	TweenService
		:Create(
			hinge,
			TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ C0 = target }
		)
		:Play()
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
