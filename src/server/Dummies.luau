--[[
	Dummies
	Simple standing targets for testing alone. If a team has no real players at the
	start of a round, the round fills that team with dummies at its garage.
	Kill them all to win the round.
]]

local Dummies = {}

local function weldTo(root: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

local function makeDummy(
	name: string,
	teamName: string,
	color: Color3,
	cframe: CFrame,
	maxHealth: number
): Model
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Team", teamName)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true -- dummies never move
	root.CanCollide = false
	root.CFrame = cframe * CFrame.new(0, 3, 0)
	root.Parent = model
	model.PrimaryPart = root

	local function bodyPart(partName: string, size: Vector3, offset: Vector3, partColor: Color3)
		local part = Instance.new("Part")
		part.Name = partName
		part.Size = size
		part.Color = partColor
		part.CFrame = root.CFrame * CFrame.new(offset)
		part.Parent = model
		weldTo(root, part)
		return part
	end

	local skin = Color3.fromRGB(230, 190, 150)
	bodyPart("Torso", Vector3.new(2, 2, 1), Vector3.zero, color)
	bodyPart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), skin)
	bodyPart("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), Color3.fromRGB(40, 40, 50))
	bodyPart("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), Color3.fromRGB(40, 40, 50))
	bodyPart("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), skin)
	bodyPart("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), skin)

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.Parent = model

	humanoid.Died:Connect(function()
		root.Anchored = false
		task.delay(3, function()
			model:Destroy()
		end)
	end)
	return model
end

-- Spawn `count` dummies for a team, spread out in front of its garage.
-- `garage` is the team's garage CFrame from Config (it faces out of the garage).
function Dummies.spawn(
	teamName: string,
	color: Color3,
	garage: CFrame,
	count: number,
	maxHealth: number,
	parent: Instance
): { Model }
	local models = {}
	for i = 1, count do
		local sideways = (i - (count + 1) / 2) * 14
		local forward = -24 - (i % 2) * 8 -- staggered so they're not in a perfect line
		local cframe = garage * CFrame.new(sideways, 0, forward)
		local dummy = makeDummy(teamName .. " Dummy " .. i, teamName, color, cframe, maxHealth)
		dummy.Parent = parent
		table.insert(models, dummy)
	end
	return models
end

return Dummies
