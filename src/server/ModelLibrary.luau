--[[
	ModelLibrary
	Lets you swap the greybox blocks for real 3D models (from the Studio Toolbox or
	your own) without touching any code.

	Put models in the repo folder assets/Models (Rojo syncs it to ServerStorage.Models):
	  assets/Models/Car/        one or more car models (.rbxm). Team cars use the first
	                             one; parked cars on the streets use any of them.
	  assets/Models/Buildings/  building models. Each building spot in the city picks one
	                             and scales it to fit the spot.
	  assets/Models/Trees/      tree models for the parks.
	If a folder is empty, the game keeps using the greybox version.

	Safety: free models sometimes hide scripts (viruses, backdoors). Every model is
	cleaned when it is used: all scripts, seats, humanoids, sounds, prompts and click
	detectors inside it are deleted. Still check models before you add them (see README).

	Optional attributes you can set on a model (Properties window -> Attributes -> +):
	  TurnAround (boolean)  the car drives backwards? tick this to flip it 180 degrees
	  ScaleMultiplier (number)  make it bigger (>1) or smaller (<1) than the automatic size
]]

local ServerStorage = game:GetService("ServerStorage")

local ModelLibrary = {}

-- Things we never want inside a model we didn't write.
local UNSAFE_CLASSES = {
	"BaseScript", -- Script, LocalScript
	"ModuleScript",
	"Seat",
	"VehicleSeat",
	"Humanoid",
	"Sound",
	"ProximityPrompt",
	"ClickDetector",
	"SpawnLocation",
	"Tool",
}

local function isUnsafe(instance: Instance): boolean
	for _, className in UNSAFE_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

-- All models in a category folder ("Car", "Buildings", "Trees"). Empty if none.
function ModelLibrary.list(category: string): { Model }
	local root = ServerStorage:FindFirstChild("Models")
	local folder = root and root:FindFirstChild(category)
	local models = {}
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(models, child)
			end
		end
	end
	return models
end

-- A safe copy of a model: unsafe things removed, every part set up the way we need.
function ModelLibrary.cleanCopy(template: Model, anchored: boolean): Model
	local copy = template:Clone()
	for _, item in copy:GetDescendants() do
		if isUnsafe(item) then
			item:Destroy()
		end
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = anchored
			if not anchored then
				part.Massless = true
				part.CanCollide = false
			end
		end
	end
	return copy
end

-- Rotate, scale and move `model` so that, in the space of `frame`:
--   - its longest side runs front-to-back (along Z) if `alignLongSideToZ`,
--   - it fits inside `fitSize` (X and Z, keeping its proportions),
--   - it is centred on the frame and its bottom sits at the frame's origin (the ground).
function ModelLibrary.fitTo(
	model: Model,
	frame: CFrame,
	fitSize: Vector3,
	alignLongSideToZ: boolean,
	template: Model
)
	model:PivotTo(CFrame.identity)
	local _, size = model:GetBoundingBox()
	local rotation = CFrame.identity
	if alignLongSideToZ and size.X > size.Z then
		rotation = CFrame.Angles(0, math.pi / 2, 0)
		size = Vector3.new(size.Z, size.Y, size.X)
	end
	if template:GetAttribute("TurnAround") then
		rotation *= CFrame.Angles(0, math.pi, 0)
	end

	local scale = math.min(fitSize.X / math.max(size.X, 0.01), fitSize.Z / math.max(size.Z, 0.01))
	if fitSize.Y > 0 then
		scale = math.min(scale, fitSize.Y / math.max(size.Y, 0.01))
	end
	local multiplier = template:GetAttribute("ScaleMultiplier")
	if typeof(multiplier) == "number" and multiplier > 0 then
		scale *= multiplier
	end
	model:ScaleTo(model:GetScale() * scale)

	-- Centre it and put its bottom on the ground, then move it into place.
	model:PivotTo(rotation)
	local boxCFrame, boxSize = model:GetBoundingBox()
	local centreOffset = Vector3.new(boxCFrame.X, boxCFrame.Y - boxSize.Y / 2, boxCFrame.Z)
	model:PivotTo(frame * CFrame.new(-centreOffset) * rotation)
end

return ModelLibrary
