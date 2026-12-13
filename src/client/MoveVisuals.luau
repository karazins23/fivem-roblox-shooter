--[[
	MoveVisuals
	The look of rolls and slides: the whole body spins (roll) or drops and leans back
	(slide). Done by bending the joint between the HumanoidRootPart and the body, on each
	player's own computer. Your own moves play straight away; other players' moves arrive
	through the MoveFx remote (see server MovementService).
]]

local RunService = game:GetService("RunService")

local MovementConfig = require(game:GetService("ReplicatedStorage").Shared.MovementConfig)

local MoveVisuals = {}

local originalC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local playToken: { [Motor6D]: number } = setmetatable({}, { __mode = "k" }) :: any

-- The joint that holds the body onto the HumanoidRootPart (R15: LowerTorso.Root, R6: RootJoint).
local function rootJoint(character: Model): Motor6D?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	for _, item in character:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 == root then
			return item
		end
	end
	return nil
end

-- Run `offset(t)` (t goes 0..1) for `duration` seconds, then put the joint back.
local function play(character: Model, duration: number, offset: (number) -> CFrame)
	local joint = rootJoint(character)
	if not joint then
		return
	end
	if not originalC0[joint] then
		originalC0[joint] = joint.C0
	end
	local base = originalC0[joint]
	local token = (playToken[joint] or 0) + 1
	playToken[joint] = token
	local start = os.clock()
	task.spawn(function()
		while playToken[joint] == token and joint.Parent do
			local t = math.clamp((os.clock() - start) / duration, 0, 1)
			joint.C0 = offset(t) * base
			if t >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		if playToken[joint] == token then
			joint.C0 = base
		end
	end)
end

-- A roll. `localDirection` is the roll direction in the character's own space (flat).
function MoveVisuals.roll(character: Model, localDirection: Vector3, duration: number)
	local direction = if localDirection.Magnitude > 0.01 then localDirection.Unit else Vector3.xAxis
	local up = Vector3.new(0, 1, 0)
	local axis = up:Cross(direction) -- spin "over" the direction of travel
	if axis.Magnitude < 0.01 then
		axis = Vector3.zAxis
	end
	axis = axis.Unit
	local drop = MovementConfig.Roll.dropHeight
	play(character, duration, function(t)
		local eased = 1 - (1 - t) * (1 - t)
		return CFrame.new(0, -math.sin(t * math.pi) * drop, 0)
			* CFrame.fromAxisAngle(axis, -eased * math.pi * 2)
	end)
end

function MoveVisuals.slide(character: Model, duration: number)
	local drop = MovementConfig.Slide.dropHeight
	play(character, duration, function(t)
		-- drop fast, hold, come back up at the end
		local amount = math.clamp(math.min(t * 6, (1 - t) * 5), 0, 1)
		return CFrame.new(0, -drop * amount, 0) * CFrame.Angles(math.rad(-28) * amount, 0, 0)
	end)
end

-- Stop any move early (glitch-roll cancel) and snap back upright.
function MoveVisuals.cancel(character: Model)
	local joint = rootJoint(character)
	if joint and originalC0[joint] then
		playToken[joint] = (playToken[joint] or 0) + 1
		joint.C0 = originalC0[joint]
	end
end

-- Play other players' rolls and slides when the server tells us about them.
function MoveVisuals.init()
	task.spawn(function()
		local remote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("MoveFx")
		remote.OnClientEvent:Connect(
			function(character: Model?, kind: string, direction: Vector3, duration: number)
				if not character or not character.Parent then
					return
				end
				if kind == "Roll" then
					MoveVisuals.roll(character, direction, duration)
				elseif kind == "Slide" then
					MoveVisuals.slide(character, duration)
				elseif kind == "Cancel" then
					MoveVisuals.cancel(character)
				end
			end
		)
	end)
end

return MoveVisuals
