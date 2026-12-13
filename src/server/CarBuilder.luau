--[[
	CarBuilder
	Builds a simple greybox car with 5 seats (driver + 4) and drives it to a point.

	How the car moves: the chassis is Anchored and every other part is welded to it.
	We tween (smoothly animate) the chassis CFrame, and everything welded to it,
	including the seated players, comes along for the ride.

	The car is open-top so players are easy to see and seat.
	Front of the car = the chassis LookVector (-Z in its own space).
]]

local TweenService = game:GetService("TweenService")

local CarBuilder = {}

-- Seat positions relative to the chassis centre. x < 0 is the left side.
local SEAT_OFFSETS = {
	Vector3.new(-1.6, 1.1, -1), -- driver
	Vector3.new(1.6, 1.1, -1), -- front passenger
	Vector3.new(-2.1, 1.1, 3.2), -- back left
	Vector3.new(0, 1.1, 3.2), -- back middle
	Vector3.new(2.1, 1.1, 3.2), -- back right
}

local function addPart(
	car: Model,
	chassis: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	className: string?
)
	local part = Instance.new(className or "Part") :: BasePart
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = false
	part.Massless = true
	part.CFrame = chassis.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.Parent = part
	part.Parent = car
	return part
end

-- Build a car for `teamColor` at `cframe`. Returns the model and its seats (in order).
function CarBuilder.build(
	name: string,
	teamColor: Color3,
	cframe: CFrame,
	parent: Instance
): (Model, { Seat })
	local car = Instance.new("Model")
	car.Name = name

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(7, 1.2, 15)
	chassis.CFrame = cframe * CFrame.new(0, 1.6, 0)
	chassis.Anchored = true
	chassis.Color = teamColor
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.Parent = car
	car.PrimaryPart = chassis

	local body = teamColor
	local dark = Color3.fromRGB(30, 30, 30)

	addPart(car, chassis, "Hood", Vector3.new(7, 1.2, 4), CFrame.new(0, 1.2, -5.5), body)
	addPart(car, chassis, "Trunk", Vector3.new(7, 1.2, 2.6), CFrame.new(0, 1.2, 6.2), body)
	addPart(car, chassis, "DoorLeft", Vector3.new(0.4, 1.2, 8.4), CFrame.new(-3.3, 1.2, 0.8), body)
	addPart(car, chassis, "DoorRight", Vector3.new(0.4, 1.2, 8.4), CFrame.new(3.3, 1.2, 0.8), body)
	local windshield = addPart(
		car,
		chassis,
		"Windshield",
		Vector3.new(6.6, 2, 0.2),
		CFrame.new(0, 2.6, -3.4) * CFrame.Angles(math.rad(-20), 0, 0),
		Color3.fromRGB(170, 210, 230)
	)
	windshield.Transparency = 0.6

	for _, wheelOffset in
		{
			Vector3.new(-3.6, -0.4, -4.8),
			Vector3.new(3.6, -0.4, -4.8),
			Vector3.new(-3.6, -0.4, 4.8),
			Vector3.new(3.6, -0.4, 4.8),
		}
	do
		-- Cylinders point along their X axis, which is already the axle direction here.
		local wheel = addPart(car, chassis, "Wheel", Vector3.new(1, 2.6, 2.6), CFrame.new(wheelOffset), dark)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.CanCollide = false
	end

	local seats = {}
	for index, offset in SEAT_OFFSETS do
		local seat = addPart(
			car,
			chassis,
			"Seat" .. index,
			Vector3.new(1.8, 0.4, 1.8),
			CFrame.new(offset),
			dark,
			"Seat"
		) :: Seat
		seat:SetAttribute(
			"Side",
			if offset.X < -0.5 then "Left" elseif offset.X > 0.5 then "Right" else "Back"
		)
		table.insert(seats, seat)
	end

	car.Parent = parent
	return car, seats
end

-- Smoothly drive the car to `target` over `duration` seconds. Yields until it arrives.
function CarBuilder.driveTo(car: Model, target: CFrame, duration: number)
	local chassis = car.PrimaryPart :: BasePart
	local tween = TweenService:Create(
		chassis,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			CFrame = target * CFrame.new(0, 1.6, 0),
		}
	)
	tween:Play()
	tween.Completed:Wait()
end

-- Where a player standing up from `seat` should be put: beside the door
-- (or behind the car for the middle seat) so nobody lands on the roof.
function CarBuilder.exitCFrame(car: Model, seat: Seat): CFrame
	local chassis = car.PrimaryPart :: BasePart
	local localPos = chassis.CFrame:PointToObjectSpace(seat.Position)
	local side = seat:GetAttribute("Side")
	local offset
	if side == "Left" then
		offset = Vector3.new(-6, 2, localPos.Z)
	elseif side == "Right" then
		offset = Vector3.new(6, 2, localPos.Z)
	else
		offset = Vector3.new(0, 2, 11)
	end
	return chassis.CFrame * CFrame.new(offset)
end

return CarBuilder
