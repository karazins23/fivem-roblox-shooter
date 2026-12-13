--[[
	MovementController
	On-foot movement in the style of FiveM hopout PvP. All the numbers are in
	Shared/MovementConfig.

	  Shift             sprint (speeds up smoothly)
	  A/D quickly       while sprinting: strafe boost (each quick switch adds speed)
	  RMB + dir + Space combat roll
	  Space mid-roll    glitch roll: cancel straight into the next roll (chain up to 3)
	  let go of RMB     mid-roll: snap out of the roll early
	  C                 while sprinting: slide
	  hop out of a car  you keep some of the car's speed

	Your character is simulated on your own computer, so all of this runs here. Rolls and
	slides push you with a LinearVelocity; the visuals are in MoveVisuals, and other
	players see them through the MoveFx remote.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local CameraController = require(script.Parent.CameraController)
local MoveVisuals = require(script.Parent.MoveVisuals)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local MovementController = {}

local ROLL_ACTION = "CombatRoll"

-- What the movement is doing right now. Other modules read these (e.g. the HUD).
MovementController.strafeBoost = 0
MovementController.rolling = false
MovementController.sliding = false

local currentSpeed = MovementConfig.WALK_SPEED

-- Roll state
local rollStart = 0
local rollDuration = 0
local rollChain = 0
local rollCooldownUntil = 0

-- Slide state
local slideStart = 0
local slideCooldownUntil = 0
local slideDirection = Vector3.zero
local slideStartSpeed = 0

-- Hop-out push
local hopVelocity = Vector3.zero
local hopStart = 0

-- Strafe boost state
local lastSide = 0
local lastSwitch = 0

local function getParts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil, nil, nil
end

-- One LinearVelocity per character that pushes you during rolls, slides and hop-outs.
-- It only controls left/right/forward/back (a plane), so gravity still works.
local function getPusher(root: BasePart): LinearVelocity
	local pusher = root:FindFirstChild("MoveTechPusher") :: LinearVelocity?
	if pusher then
		return pusher
	end
	local attachment = root:FindFirstChild("RootAttachment") :: Attachment?
	if not attachment then
		local newAttachment = Instance.new("Attachment")
		newAttachment.Name = "RootAttachment"
		newAttachment.Parent = root
		attachment = newAttachment
	end
	local created = Instance.new("LinearVelocity")
	created.Name = "MoveTechPusher"
	created.Attachment0 = attachment
	created.RelativeTo = Enum.ActuatorRelativeTo.World
	created.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	created.PrimaryTangentAxis = Vector3.xAxis
	created.SecondaryTangentAxis = Vector3.zAxis
	created.MaxForce = 1e6
	created.Enabled = false
	created.Parent = root
	return created
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function isBusy(character: Model): boolean
	return (character:GetAttribute("BusyUntil") or 0) > workspace:GetServerTimeNow()
end

-- Rolls ------------------------------------------------------------------------------------

local rollDirection = Vector3.zero

local function startRoll(character: Model, humanoid: Humanoid, root: BasePart, chained: boolean)
	local direction = flat(humanoid.MoveDirection)
	if direction.Magnitude < 0.1 then
		return false
	end
	direction = direction.Unit
	rollChain = if chained then rollChain + 1 else 1
	local roll = MovementConfig.Roll
	local speedBonus = 1 + roll.chainSpeedBonus * (rollChain - 1)
	rollDirection = direction * roll.speed * speedBonus
	rollDuration = roll.duration / speedBonus
	rollStart = os.clock()
	MovementController.rolling = true
	CameraController.suppressShooting = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)

	local localDirection = root.CFrame:VectorToObjectSpace(direction)
	MoveVisuals.roll(character, localDirection, rollDuration)
	Remotes:WaitForChild("MoveFx"):FireServer("Roll", localDirection, rollDuration)
	return true
end

local function endRoll(humanoid: Humanoid?, cancelled: boolean)
	MovementController.rolling = false
	CameraController.suppressShooting = false
	rollCooldownUntil = os.clock() + MovementConfig.Roll.cooldown
	rollChain = 0
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	if cancelled and player.Character then
		MoveVisuals.cancel(player.Character)
		Remotes:WaitForChild("MoveFx"):FireServer("Cancel")
	end
end

-- Space: roll (when aiming and moving), chain a glitch roll, or otherwise a normal jump.
local function onSpace(_, inputState: Enum.UserInputState)
	if inputState ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass
	end
	local character, humanoid, root = getParts()
	if not character or not humanoid or not root or humanoid.SeatPart or isBusy(character) then
		return Enum.ContextActionResult.Pass
	end
	local now = os.clock()
	local roll = MovementConfig.Roll
	if MovementController.rolling then
		local into = now - rollStart
		if into >= roll.cancelFrom and into <= roll.cancelUntil and rollChain < roll.maxChain then
			MoveVisuals.cancel(character)
			startRoll(character, humanoid, root, true) -- glitch roll
		end
		return Enum.ContextActionResult.Sink
	end
	if CameraController.aiming and now >= rollCooldownUntil and not MovementController.sliding then
		if startRoll(character, humanoid, root, false) then
			return Enum.ContextActionResult.Sink
		end
	end
	return Enum.ContextActionResult.Pass
end

-- Slides -----------------------------------------------------------------------------------

local function startSlide(character: Model, humanoid: Humanoid)
	local direction = flat(humanoid.MoveDirection)
	if direction.Magnitude < 0.1 then
		return
	end
	slideDirection = direction.Unit
	slideStartSpeed = currentSpeed + MovementConfig.Slide.speedBonus
	slideStart = os.clock()
	slideCooldownUntil = slideStart + MovementConfig.Slide.cooldown
	MovementController.sliding = true
	MoveVisuals.slide(character, MovementConfig.Slide.duration)
	Remotes:WaitForChild("MoveFx"):FireServer("Slide", Vector3.zero, MovementConfig.Slide.duration)
end

-- Every frame ------------------------------------------------------------------------------

local function update(dt: number)
	local character, humanoid, root = getParts()
	if not character or not humanoid or not root then
		MovementController.rolling = false
		MovementController.sliding = false
		CameraController.suppressShooting = false
		return
	end
	local pusher = getPusher(root)
	local now = os.clock()
	local seated = humanoid.SeatPart ~= nil
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local sprinting = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		and moving
		and not CameraController.aiming

	-- Strafe boost: count quick left/right switches while sprinting.
	local boost = MovementConfig.StrafeBoost
	local camera = workspace.CurrentCamera
	local sideAmount = humanoid.MoveDirection:Dot(camera.CFrame.RightVector)
	local side = if sideAmount > 0.4 then 1 elseif sideAmount < -0.4 then -1 else 0
	if side ~= 0 and side ~= lastSide then
		if sprinting and lastSide ~= 0 and now - lastSwitch <= boost.window then
			MovementController.strafeBoost =
				math.min(boost.max, MovementController.strafeBoost + boost.perSwitch)
		end
		lastSwitch = now
		lastSide = side
	end
	if not sprinting or now - lastSwitch > boost.window then
		MovementController.strafeBoost = math.max(0, MovementController.strafeBoost - boost.decay * dt)
	end

	-- Walk speed ramps towards its target instead of snapping.
	local target = MovementConfig.WALK_SPEED
	if CameraController.aiming then
		target = MovementConfig.AIM_WALK_SPEED
	elseif sprinting then
		target = MovementConfig.SPRINT_SPEED + MovementController.strafeBoost
	end
	local rate = if target > currentSpeed then MovementConfig.SPRINT_RAMP else MovementConfig.SLOW_RAMP
	currentSpeed += math.clamp(target - currentSpeed, -rate * dt, rate * dt)
	humanoid.WalkSpeed = currentSpeed

	-- Roll in progress
	if MovementController.rolling then
		local into = now - rollStart
		local cancelEarly = not CameraController.aiming and into >= MovementConfig.Roll.cancelFrom
		if into >= rollDuration or seated or cancelEarly then
			endRoll(humanoid, cancelEarly and into < rollDuration)
		end
	end

	-- Slide in progress
	if MovementController.sliding then
		local t = (now - slideStart) / MovementConfig.Slide.duration
		if t >= 1 or seated or MovementController.rolling then
			MovementController.sliding = false
		end
	end

	-- Who's pushing the character this frame?
	local push: Vector3? = nil
	if MovementController.rolling then
		push = rollDirection
	elseif MovementController.sliding then
		local t = (now - slideStart) / MovementConfig.Slide.duration
		local speed = slideStartSpeed + (MovementConfig.WALK_SPEED - slideStartSpeed) * t
		push = slideDirection * speed
	elseif now - hopStart < MovementConfig.HopOut.duration and not seated then
		local t = (now - hopStart) / MovementConfig.HopOut.duration
		-- blend from the car's speed into normal walking
		local walk = flat(humanoid.MoveDirection) * currentSpeed
		push = hopVelocity:Lerp(walk, t)
	end
	if push and not root.Anchored then
		pusher.PlaneVelocity = Vector2.new(push.X, push.Z)
		pusher.Enabled = true
	else
		pusher.Enabled = false
	end
end

-- Hop-out speed: the server tells us the car's speed when we finish climbing out.
local function watchHopOut(character: Model)
	character:GetAttributeChangedSignal("HopOutAt"):Connect(function()
		local velocity = character:GetAttribute("HopOutVelocity")
		if typeof(velocity) == "Vector3" and velocity.Magnitude > 2 then
			hopVelocity = flat(velocity)
			hopStart = os.clock()
		end
	end)
end

function MovementController.init()
	RunService.Heartbeat:Connect(update)
	ContextActionService:BindActionAtPriority(
		ROLL_ACTION,
		onSpace,
		false,
		Enum.ContextActionPriority.High.Value + 50,
		Enum.KeyCode.Space
	)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or input.KeyCode ~= Enum.KeyCode.C then
			return
		end
		local character, humanoid = getParts()
		if not character or not humanoid or humanoid.SeatPart or isBusy(character) then
			return
		end
		local sprinting = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		if
			sprinting
			and not MovementController.rolling
			and not MovementController.sliding
			and os.clock() >= slideCooldownUntil
		then
			startSlide(character, humanoid)
		end
	end)

	if player.Character then
		watchHopOut(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		watchHopOut(character)
		MovementController.rolling = false
		MovementController.sliding = false
		MovementController.strafeBoost = 0
		CameraController.suppressShooting = false
		hopStart = 0
	end)
end

return MovementController
