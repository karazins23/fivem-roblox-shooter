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
	  assets/Models/StreetLights/, Barriers/   one street light, one road barrier.
	  assets/Models/Weapons/    Rifle and Pistol, held in the hand (see GunModels).
	  assets/Models/Props/      found by name: Crate, Container, Dumpster, Barrel, Bench,
	                             TrashBin, Cone, Hedge, Fountain (see MapBuilder).
	If a folder (or a prop) is missing, the game keeps using the greybox version.

	Safety: free models sometimes hide scripts (viruses, backdoors). Every model is
	cleaned when it is used: all scripts, seats, humanoids, sounds, prompts and click
	detectors inside it are deleted. Still check models before you add them (see README).

	Which way a model faces is worked out from its parts, so it doesn't matter which way
	the importer turned it: headlights (..._Light) are the front of a car and taillights
	(..._TailLight) the back; a part called Front_Marker marks the front of anything else.

	Optional attributes you can set on a model (Properties window -> Attributes -> +):
	  TurnAround (boolean)  still facing the wrong way? tick this to flip it 180 degrees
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

-- Roblox look for each material word in a part name. Material names are strings so an
-- unknown one can't break the script.
type Look = {
	material: string,
	color: Color3,
	reflectance: number?,
	transparency: number?,
}
local LOOKS: { [string]: Look } = {
	Paint = { material = "SmoothPlastic", color = Color3.fromRGB(60, 64, 72), reflectance = 0.15 },
	Trim = { material = "SmoothPlastic", color = Color3.fromRGB(28, 28, 30) },
	Chrome = { material = "Metal", color = Color3.fromRGB(205, 205, 210), reflectance = 0.3 },
	Glass = { material = "Glass", color = Color3.fromRGB(25, 35, 45), reflectance = 0.2, transparency = 0.45 },
	Light = { material = "Neon", color = Color3.fromRGB(255, 245, 225) },
	TailLight = { material = "Neon", color = Color3.fromRGB(200, 20, 20) },
	Indicator = { material = "Neon", color = Color3.fromRGB(255, 140, 30) },
	Tyre = { material = "Rubber", color = Color3.fromRGB(25, 25, 25) },
	Rim = { material = "Metal", color = Color3.fromRGB(165, 168, 175) },
	Interior = { material = "Fabric", color = Color3.fromRGB(40, 40, 42) },
	Plate = { material = "SmoothPlastic", color = Color3.fromRGB(230, 230, 220) },
	Concrete = { material = "Concrete", color = Color3.fromRGB(160, 158, 150) },
	Brick = { material = "Brick", color = Color3.fromRGB(140, 75, 58) },
	Plaster = { material = "Plaster", color = Color3.fromRGB(215, 200, 170) },
	Window = { material = "SmoothPlastic", color = Color3.fromRGB(35, 48, 62), reflectance = 0.35 },
	Metal = { material = "Metal", color = Color3.fromRGB(120, 122, 128) },
	DarkMetal = { material = "Metal", color = Color3.fromRGB(40, 40, 44) },
	Wood = { material = "Wood", color = Color3.fromRGB(110, 75, 45) },
	Fabric = { material = "Fabric", color = Color3.fromRGB(180, 40, 40) },
	Neon = { material = "Neon", color = Color3.fromRGB(255, 80, 120) },
	Tiles = { material = "CeramicTiles", color = Color3.fromRGB(150, 150, 145) },
	Leaves = { material = "LeafyGrass", color = Color3.fromRGB(70, 110, 45) },
	Bark = { material = "Wood", color = Color3.fromRGB(90, 65, 45) },
	Pavement = { material = "Pavement", color = Color3.fromRGB(115, 115, 112) },
	Rubber = { material = "Rubber", color = Color3.fromRGB(30, 30, 32) },
	Plastic = { material = "SmoothPlastic", color = Color3.fromRGB(200, 200, 200) },
	Grass = { material = "Grass", color = Color3.fromRGB(70, 110, 50) },
	Water = {
		material = "Glass",
		color = Color3.fromRGB(60, 110, 130),
		reflectance = 0.3,
		transparency = 0.35,
	},
	-- invisible helper parts (Front_Marker, Grip_Marker, Muzzle_Marker) that tell the game
	-- where the front of a model is, or where a hand holds a gun
	Marker = { material = "SmoothPlastic", color = Color3.fromRGB(255, 0, 255), transparency = 1 },
}

local function enumMaterial(name: string): Enum.Material
	local ok, material = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and material then material else Enum.Material.SmoothPlastic
end

-- "Facade_Brick_8E4B3A" -> "Brick", Color3 (or nil when the name has no colour).
-- Studio's importer sometimes splits a mesh in two and adds a number to the second name
-- ("Body_Paint2", "Facade_Brick_8E4B3A2"), so a number on the end is ignored.
local function parseName(name: string): (string?, Color3?)
	local parts = string.split(name, "_")
	if #parts < 2 then
		return nil, nil
	end
	local last = parts[#parts]
	local hex = #parts >= 3 and string.match(last, "^(%x%x%x%x%x%x)%d*$")
	if hex then
		local ok, color = pcall(Color3.fromHex, hex)
		return parts[#parts - 1], if ok then color else nil
	end
	return (string.gsub(last, "%d+$", "")), nil
end

-- The first word of a part name ("DoorFL_Paint" -> "DoorFL").
local function pieceName(name: string): string
	return string.split(name, "_")[1]
end

-- Give every part named <Piece>_<Material>[_<RRGGBB>] its Roblox material and colour.
-- Parts with other names (Toolbox models) are left alone.
function ModelLibrary.applyLooks(model: Instance)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local word, color = parseName(part.Name)
			local look = word and LOOKS[word]
			if look then
				-- The game sets the look itself, so drop anything the importer added
				for _, child in part:GetChildren() do
					if child:IsA("SurfaceAppearance") then
						child:Destroy()
					end
				end
				if part:IsA("MeshPart") then
					pcall(function()
						part.TextureID = ""
					end)
				end
				part.Material = enumMaterial(look.material)
				part.Color = color or look.color
				part.Reflectance = look.reflectance or 0
				part.Transparency = look.transparency or 0
				part.CastShadow = look.material ~= "Neon" and look.material ~= "Glass"
				if word == "Marker" then
					part.CastShadow = false
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
				end
			end
		end
	end
end

-- Recolour the car paint (parts named ..._Paint) of a model.
function ModelLibrary.paint(model: Instance, color: Color3)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and parseName(part.Name) == "Paint" then
			part.Color = color
		end
	end
end

-- A model with this exact name in a category folder, if there is one.
function ModelLibrary.find(category: string, name: string): Model?
	for _, model in ModelLibrary.list(category) do
		if model.Name == name then
			return model
		end
	end
	return nil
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
	ModelLibrary.applyLooks(copy)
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

local function average(points: { Vector3 }): Vector3
	local sum = Vector3.zero
	for _, point in points do
		sum += point
	end
	return sum / #points
end

-- Which way the model faces (a flat unit vector in world space), or nil if it can't tell.
--   Front_Marker part          -> from the middle of the model towards the marker
--   ..._Light and ..._TailLight -> from the taillights towards the headlights (cars)
--   Muzzle_.. and Grip_.. parts -> from the grip towards the muzzle (guns)
function ModelLibrary.frontDirection(model: Model): Vector3?
	local marker: Vector3? = nil
	local heads, tails, muzzles, grips = {}, {}, {}, {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local word = parseName(part.Name)
			local piece = pieceName(part.Name)
			if piece == "Front" and word == "Marker" then
				marker = part.Position
			elseif word == "Light" then
				table.insert(heads, part.Position)
			elseif word == "TailLight" then
				table.insert(tails, part.Position)
			elseif piece == "Muzzle" then
				table.insert(muzzles, part.Position)
			elseif piece == "Grip" then
				table.insert(grips, part.Position)
			end
		end
	end
	local from, to
	if marker then
		from, to = (model:GetBoundingBox()).Position, marker
	elseif #heads > 0 and #tails > 0 then
		from, to = average(tails), average(heads)
	elseif #muzzles > 0 and #grips > 0 then
		from, to = average(grips), average(muzzles)
	else
		return nil
	end
	local direction = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if direction.Magnitude < 0.01 then
		return nil
	end
	return direction.Unit
end

-- Rotate, scale and move `model` so that, in the space of `frame`:
--   - its front faces forward (-Z, the way the frame looks) if the model says where its
--     front is (see frontDirection); otherwise its longest side runs front-to-back
--     (along Z) if `alignLongSideToZ`,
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
	local yaw = 0
	local front = ModelLibrary.frontDirection(model)
	if front then
		-- turn so the front points along -Z, in quarter turns (models are built square on)
		-- (front is (sin a, 0, cos a); turning by pi - a about Y takes it to (0, 0, -1))
		local quarter = math.pi / 2
		yaw = math.pi - math.round(math.atan2(front.X, front.Z) / quarter) * quarter
	elseif alignLongSideToZ and size.X > size.Z then
		yaw = math.pi / 2
	end
	if template:GetAttribute("TurnAround") then
		yaw += math.pi
	end
	local rotation = CFrame.Angles(0, yaw, 0)
	if math.abs(math.sin(yaw)) > 0.5 then -- a quarter turn swaps width and length
		size = Vector3.new(size.Z, size.Y, size.X)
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
