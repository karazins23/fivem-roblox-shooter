--[[
	CarPhysics
	Arcade "raycast" car handling. Roblox's built-in wheel joints feel floaty and flip
	easily, so instead each car is one solid body that floats on 4 invisible springs:

	  - Suspension: from each corner we cast a ray down to the ground. The closer the
	    ground, the harder that corner's spring pushes up (plus damping so it doesn't bounce).
	  - Grip: each corner pushes against sideways sliding. Pull the handbrake and the
	    rear corners lose most of their grip, so the back end slides out (drift).
	  - Engine and brakes: a push forwards or backwards, only while wheels touch the ground.
	    The engine goes through 5 gears (strong pull in low gears, gentle in high gears,
	    a short pause at each gear change), the gas pedal ramps up smoothly, and air drag
	    grows with speed. Together that gives a believable build-up of speed.
	  - Steering: we turn the car directly at a rate that depends on speed.

	Whoever owns the car's physics runs this every frame: the driver's computer while
	someone is driving (so it feels instant), and the server for parked cars.

	A car model needs what CarBuilder makes: a "Chassis" part (PrimaryPart) with
	Attachments WheelFL, WheelFR, WheelRL, WheelRR (each with a VectorForce),
	and a "Center" attachment with a VectorForce "Drive" and a Torque "Upright".
]]

local Config = require(script.Parent.Config)
local MovementConfig = require(script.Parent.MovementConfig)

local Car = Config.Car

local CarPhysics = {}

CarPhysics.WHEELS = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }

-- Per-car state that only matters to whoever is simulating the car right now.
type CarState = { flipTime: number, gear: number, shiftTimer: number, pedal: number }
local states: { [Model]: CarState } = setmetatable({}, { __mode = "k" }) :: any

local function getState(car: Model): CarState
	local state = states[car]
	if not state then
		state = { flipTime = 0, gear = 1, shiftTimer = 0, pedal = 0 }
		states[car] = state
	end
	return state
end

-- The gear the car is in (for the HUD). Only meaningful on the computer driving it.
function CarPhysics.getGear(car: Model): number
	return getState(car).gear
end

-- Pick the right gear for this speed. Returns true if we just changed gear.
local function updateGear(state: CarState, forwardSpeed: number): boolean
	local gears = Car.gears
	local current = gears[state.gear]
	if state.gear < #gears and forwardSpeed >= current.topSpeed * Car.maxSpeed * 0.97 then
		state.gear += 1
		return true
	end
	if state.gear > 1 and forwardSpeed < gears[state.gear - 1].topSpeed * Car.maxSpeed * 0.8 then
		state.gear -= 1
		return true
	end
	return false
end

local function rayParams(car: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car }
	-- Use the car collision group so the rays ignore people (cars pass through people).
	params.CollisionGroup = Config.CollisionGroups.Cars
	return params
end

-- throttle: -1 (reverse) .. 1 (forward). steer: -1 (left) .. 1 (right). handbrake: true/false.
-- boosting: nitro is on (the caller checks the boost meter).
function CarPhysics.step(
	car: Model,
	throttle: number,
	steer: number,
	handbrake: boolean,
	dt: number,
	boosting: boolean?
)
	local chassis = car.PrimaryPart
	if not chassis or chassis.Anchored then
		return
	end
	local center = chassis:FindFirstChild("Center")
	if not center then
		return
	end
	if car:GetAttribute("Broken") then
		throttle, steer = 0, 0
	end

	local cf = chassis.CFrame
	local up, look, right = cf.UpVector, cf.LookVector, cf.RightVector
	local mass = chassis.AssemblyMass
	local gravity = workspace.Gravity
	local velocity = chassis.AssemblyLinearVelocity
	local forwardSpeed = velocity:Dot(look)

	-- Spring stiffness so the car's weight squashes each spring by restCompression.
	local stiffness = mass * gravity / (4 * Car.restCompression)
	local damping = 2 * math.sqrt(stiffness * mass / 4) * Car.dampingRatio
	local params = rayParams(car)

	-- 1. Suspension and grip, one corner at a time.
	local grounded = 0
	for _, wheelName in CarPhysics.WHEELS do
		local attachment = chassis:FindFirstChild(wheelName) :: Attachment?
		local force = attachment and attachment:FindFirstChildOfClass("VectorForce")
		if attachment and force then
			local origin = attachment.WorldPosition
			local result = workspace:Raycast(origin, -up * Car.rayLength, params)
			local total = Vector3.zero
			if result then
				grounded += 1
				local compression = Car.rayLength - result.Distance
				local pointVelocity = chassis:GetVelocityAtPosition(origin)
				local springSpeed = pointVelocity:Dot(up)
				local push = math.max(0, compression * stiffness - springSpeed * damping)
				total += up * push

				local isRear = string.sub(wheelName, -2, -2) == "R"
				local grip = if isRear and handbrake then Car.handbrakeGrip else Car.grip
				local sideways = pointVelocity:Dot(right)
				total -= right * sideways * (mass / 4) * grip
			end
			force.Force = total
		end
	end

	-- 2. Engine and brakes.
	local state = getState(car)
	-- The gas pedal moves smoothly instead of jumping straight to full power.
	local wantedPedal = math.max(throttle, 0)
	state.pedal += math.clamp(
		wantedPedal - state.pedal,
		-dt * Car.throttleResponse * 2,
		dt * Car.throttleResponse
	)
	state.shiftTimer = math.max(0, state.shiftTimer - dt)
	if updateGear(state, forwardSpeed) and throttle > 0.05 then
		state.shiftTimer = Car.shiftTime
	end

	local drive = Vector3.zero
	if grounded >= 2 then
		if throttle > 0.05 then
			if forwardSpeed < -1 then
				drive = look * mass * Car.brakeDeceleration
			elseif state.shiftTimer <= 0 then
				local gear = Car.gears[state.gear]
				drive = look * mass * Car.acceleration * gear.pull * state.pedal
			end
		elseif throttle < -0.05 then
			if forwardSpeed > 1 then
				drive = -look * mass * Car.brakeDeceleration
			elseif forwardSpeed > -Car.reverseSpeed then
				drive = look * mass * Car.reverseAcceleration * throttle
			end
		else
			drive = -look * forwardSpeed * mass * Car.coastDrag
		end
		if handbrake and math.abs(forwardSpeed) > 0.5 then
			drive -= look * math.sign(forwardSpeed) * mass * Car.handbrakeDeceleration
		end
	end
	-- Air drag (grows with speed squared), which also sets the real top speed.
	local totalSpeed = velocity.Magnitude
	if totalSpeed > 1 then
		drive -= velocity.Unit * totalSpeed * totalSpeed * Car.airDrag * mass
	end
	-- Nitro: an extra push and a higher top speed.
	local nitro = MovementConfig.Nitro
	local topSpeed = Car.maxSpeed
	if boosting and grounded >= 2 and throttle > 0.05 then
		topSpeed += nitro.extraTopSpeed
		if forwardSpeed < topSpeed then
			drive += look * mass * nitro.extraAcceleration
		end
	end
	if forwardSpeed > topSpeed then
		drive -= look * (forwardSpeed - topSpeed) * mass * 2
	end
	-- Downforce: the faster you go, the harder the car is pushed onto the road.
	if grounded >= 2 then
		drive -= up * math.abs(forwardSpeed) * MovementConfig.Downforce * mass
	end
	local driveForce = center:FindFirstChild("Drive") :: VectorForce?
	if driveForce then
		driveForce.Force = drive
	end

	-- 3. Steering: turn the car at a target rate around its own up axis.
	local angular = chassis.AssemblyAngularVelocity
	if grounded >= 2 then
		local speed = math.abs(forwardSpeed)
		local lowSpeed = math.clamp(speed / Car.fullSteerSpeed, 0, 1)
		local highSpeed = 1 - (1 - Car.highSpeedTurnFactor) * math.clamp(speed / Car.maxSpeed, 0, 1)
		local direction = if forwardSpeed >= 0 then 1 else -1
		local boost = if handbrake then 1.35 else 1
		local targetYaw = -steer * Car.turnRate * lowSpeed * highSpeed * direction * boost
		local currentYaw = angular:Dot(up)
		local newYaw = currentYaw + (targetYaw - currentYaw) * math.min(1, dt * Car.steerResponse)
		angular += up * (newYaw - currentYaw)
		chassis.AssemblyAngularVelocity = angular
	end

	-- 4. Keep the car upright-ish (stops wobbling and helps it land on its wheels).
	local upright = center:FindFirstChild("Upright") :: Torque?
	if upright then
		local tilt = up:Cross(Vector3.yAxis)
		local wobble = angular - up * angular:Dot(up)
		local strength = if grounded >= 3 then 0.5 else 1
		upright.Torque = (tilt * Car.uprightStrength * strength - wobble * Car.uprightDamping) * mass * 12
	end

	-- 5. Upside down and stopped for 2 seconds? Flip it back over.
	if up.Y < 0.2 and velocity.Magnitude < 4 then
		state.flipTime += dt
		if state.flipTime > 2 then
			state.flipTime = 0
			local flatLook = Vector3.new(look.X, 0, look.Z)
			if flatLook.Magnitude < 0.1 then
				flatLook = Vector3.new(0, 0, -1)
			end
			local position = chassis.Position + Vector3.new(0, 4, 0)
			chassis.CFrame = CFrame.lookAt(position, position + flatLook.Unit)
			chassis.AssemblyLinearVelocity = Vector3.zero
			chassis.AssemblyAngularVelocity = Vector3.zero
		end
	else
		state.flipTime = 0
	end
end

-- Turn off all the forces (used when a car stops being simulated by this computer).
function CarPhysics.clearForces(car: Model)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	for _, item in chassis:GetDescendants() do
		if item:IsA("VectorForce") then
			item.Force = Vector3.zero
		elseif item:IsA("Torque") then
			item.Torque = Vector3.zero
		end
	end
end

return CarPhysics
