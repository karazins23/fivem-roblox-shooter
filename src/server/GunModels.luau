--[[
	GunModels
	Puts a real 3D gun (assets/Models/Weapons/<weapon name>.rbxm, for example Rifle.rbxm)
	in a character's right hand. Without a model the game keeps its plain block gun.

	A gun model needs two small invisible parts (the Blender models have them):
	  Grip_Marker    where the palm of the hand goes
	  Muzzle_Marker  the end of the barrel
	The model is scaled so its length matches gunSize in src/shared/Weapons.luau, and the
	game's "Gun" part (bullets, tracers and the muzzle flash start at its front end) is
	moved so its front end sits exactly on the muzzle.
]]

local ModelLibrary = require(script.Parent.ModelLibrary)

local GunModels = {}

local MODEL_NAME = "GunModel"

-- Where the palm of a hand is, in the hand's own space. (An R6 "Right Arm" is the whole
-- arm, so its hand is at the bottom end.)
local function palm(hand: BasePart): CFrame
	local down = if hand.Name == "RightHand" then 0.25 else 0.4
	return CFrame.new(0, -hand.Size.Y * down, 0)
end

local function findMarker(model: Model, name: string): BasePart?
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #name) == name then
			return part
		end
	end
	return nil
end

-- How long the visible parts of a model are along `axis`.
local function lengthAlong(model: Model, axis: Vector3): number
	local low, high = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local half = part.Size / 2
			for _, corner in
				{
					Vector3.new(-1, -1, -1),
					Vector3.new(-1, -1, 1),
					Vector3.new(-1, 1, -1),
					Vector3.new(-1, 1, 1),
					Vector3.new(1, -1, -1),
					Vector3.new(1, -1, 1),
					Vector3.new(1, 1, -1),
					Vector3.new(1, 1, 1),
				}
			do
				local along = part.CFrame:PointToWorldSpace(half * corner):Dot(axis)
				low = math.min(low, along)
				high = math.max(high, along)
			end
		end
	end
	return if high > low then high - low else 1
end

function GunModels.remove(character: Model)
	local old = character:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
end

-- Weld the model for `weaponName` to `hand` and line `gun` (the game's Gun part, already
-- welded to the hand by `gunWeld`) up with its muzzle. Returns false if there is no model.
function GunModels.attach(
	character: Model,
	hand: BasePart,
	gun: BasePart,
	gunWeld: Weld,
	weaponName: string
): boolean
	GunModels.remove(character)
	local template = ModelLibrary.find("Weapons", weaponName)
	if not template then
		return false
	end
	local model = ModelLibrary.cleanCopy(template, false)
	model.Name = MODEL_NAME
	local grip = findMarker(model, "Grip_Marker")
	local muzzle = findMarker(model, "Muzzle_Marker")
	if not grip or not muzzle then
		warn(`GunModels: {template:GetFullName()} needs Grip_Marker and Muzzle_Marker parts`)
		model:Destroy()
		return false
	end

	-- Turn the model so the barrel points forward (-Z), then scale it to the gun's length.
	model:PivotTo(CFrame.identity)
	local front = ModelLibrary.frontDirection(model) or Vector3.new(0, 0, -1)
	local quarter = math.pi / 2
	local yaw = math.pi - math.round(math.atan2(front.X, front.Z) / quarter) * quarter
	model:PivotTo(CFrame.Angles(0, yaw, 0))
	local length = lengthAlong(model, Vector3.new(0, 0, -1))
	model:ScaleTo(model:GetScale() * gun.Size.Z / math.max(length, 0.01))

	-- Move it so the grip marker sits in the palm, barrel along the hand's look direction.
	local holdAt = hand.CFrame * palm(hand)
	local gripPosition = grip.Position
	model:PivotTo(holdAt * CFrame.new(-gripPosition) * model:GetPivot())

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false -- bullets ignore your own gun
			part.CanTouch = false
			part.Massless = true
			local weld = Instance.new("Weld")
			weld.Part0 = hand
			weld.Part1 = part
			weld.C0 = hand.CFrame:ToObjectSpace(part.CFrame)
			weld.Parent = part
		end
	end

	-- The Gun part: invisible now, running from the palm to the muzzle.
	local muzzleInHand = hand.CFrame:PointToObjectSpace(muzzle.Position)
	local gripInHand = palm(hand).Position
	local reach = math.max(gripInHand.Z - muzzleInHand.Z, 0.2)
	gun.Size = Vector3.new(gun.Size.X, gun.Size.Y, reach)
	gun.Transparency = 1
	gunWeld.C0 = CFrame.new(muzzleInHand.X, muzzleInHand.Y, muzzleInHand.Z + reach / 2)

	model.Parent = character
	return true
end

return GunModels
