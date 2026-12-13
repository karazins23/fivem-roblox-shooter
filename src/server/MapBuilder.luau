--[[
	MapBuilder
	Builds a greybox city out of plain parts when the server starts.
	Greybox = simple blocks, so we can test how the map plays before making it pretty.

	The city is a 6 x 6 grid of blocks with streets between them. Every block gets street
	lights and sometimes cars parked at the curb (solid cover). Each block is one of:
	  - City:   buildings (glass with concrete floors) with alleys between them
	  - Lot:    open parking / industrial yard with containers and crates (good hopout spots)
	  - Park:   grass, trees and low hedges
	  - Garage: a team's starting area (two opposite corners)

	The layout is random but fixed (same seed every time), and point-symmetric:
	every block has a twin on the opposite side of the map, rotated 180 degrees,
	so both teams get the same map. Change MAP_SEED for a different city.
]]

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local ModelLibrary = require(script.Parent.ModelLibrary)

local MapBuilder = {}

local MAP_SEED = 7
local GRID = 6 -- blocks per side
local BLOCK = 120 -- block size (studs)
local STREET = 36 -- street width
local SPAN = GRID * BLOCK + (GRID + 1) * STREET -- whole map width
local HALF = SPAN / 2
local CURB = 0.5 -- sidewalk height
local WALL_HEIGHT = 40

local MIRROR = CFrame.Angles(0, math.pi, 0) -- turns a position into its twin on the other side

local PALETTE = {
	Color3.fromRGB(176, 168, 150),
	Color3.fromRGB(150, 140, 130),
	Color3.fromRGB(120, 125, 135),
	Color3.fromRGB(190, 180, 160),
	Color3.fromRGB(140, 110, 95),
	Color3.fromRGB(105, 110, 115),
	Color3.fromRGB(200, 190, 175),
}
local CONTAINER_COLORS = {
	Color3.fromRGB(160, 60, 45),
	Color3.fromRGB(45, 90, 140),
	Color3.fromRGB(60, 120, 70),
	Color3.fromRGB(190, 140, 40),
}

local BARREL_COLORS = {
	Color3.fromRGB(30, 75, 140),
	Color3.fromRGB(150, 35, 30),
	Color3.fromRGB(200, 150, 30),
	Color3.fromRGB(45, 95, 55),
}

local PARKED_COLORS = {
	Color3.fromRGB(200, 200, 205),
	Color3.fromRGB(30, 30, 35),
	Color3.fromRGB(120, 25, 30),
	Color3.fromRGB(40, 60, 110),
	Color3.fromRGB(150, 150, 155),
	Color3.fromRGB(220, 190, 60),
}

local mapFolder: Folder

local function makePart(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	if part.Material == Enum.Material.Glass then
		part.Reflectance = 0.3 -- shiny windows (looks best with Future lighting)
	end
	if shape then
		part.Shape = shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = mapFolder
	return part
end

-- Make a part and its mirrored twin.
local function twin(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
)
	makePart(name, size, cframe, color, material, shape)
	makePart(name, size, MIRROR * cframe, color, material, shape)
end

local function blockCenter(i: number, j: number): Vector3
	local function axis(n: number)
		return -HALF + STREET + BLOCK / 2 + n * (BLOCK + STREET)
	end
	return Vector3.new(axis(i), 0, axis(j))
end

-- Place a real model (from assets/Models) and its mirrored twin. `frame` is a point on
-- the ground; the model is scaled to fit `fitSize` and centred there. A `ghost` model is
-- only decoration: players and cars pass through it (bullets still hit it).
local function twinModel(
	template: Model,
	frame: CFrame,
	fitSize: Vector3,
	alignLongSideToZ: boolean,
	paint: Color3?,
	ghost: boolean?
)
	for _, where in { frame, MIRROR * frame } do
		local copy = ModelLibrary.cleanCopy(template, true)
		if paint then
			ModelLibrary.paint(copy, paint)
		end
		if ghost then
			for _, part in copy:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end
		ModelLibrary.fitTo(copy, where, fitSize, alignLongSideToZ, template)
		copy.Parent = mapFolder
	end
end

-- A model from assets/Models/Props (Crate, Container, Dumpster, ...), if there is one.
local function prop(name: string): Model?
	return ModelLibrary.find("Props", name)
end

local function pick(list: { Model }, rng: Random): Model?
	if #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

-- Small pieces of cover, placed relative to a block's centre ---------------------------------

local function crate(base: CFrame, x: number, z: number, size: number?)
	local s = size or 5
	local template = prop("Crate")
	if template then
		twinModel(template, base * CFrame.new(x, CURB, z), Vector3.new(s, 0, s), false)
		return
	end
	twin(
		"Crate",
		Vector3.new(s, s, s),
		base * CFrame.new(x, CURB + s / 2, z),
		Color3.fromRGB(170, 125, 70),
		Enum.Material.WoodPlanks
	)
end

local function container(base: CFrame, x: number, z: number, turned: boolean, rng: Random)
	local rotation = if turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	local color = CONTAINER_COLORS[rng:NextInteger(1, #CONTAINER_COLORS)]
	local template = prop("Container")
	if template then
		twinModel(template, base * CFrame.new(x, CURB, z) * rotation, Vector3.new(8, 8.5, 20), true, color)
		return
	end
	twin(
		"Container",
		Vector3.new(8, 8.5, 20),
		base * CFrame.new(x, CURB + 4.25, z) * rotation,
		color,
		Enum.Material.DiamondPlate
	)
end

-- A traffic cone at each end of a barrier, like a police road block. Only decoration.
local function cones(base: CFrame, x: number, z: number, turned: boolean)
	local template = prop("Cone")
	if not template then
		return
	end
	local along = if turned then Vector3.zAxis else Vector3.xAxis
	for _, side in { -1, 1 } do
		local at = Vector3.new(x, CURB, z) + along * side * 6.5
		twinModel(template, base * CFrame.new(at), Vector3.new(1.7, 0, 1.7), false, nil, true)
	end
end

local function barrier(base: CFrame, x: number, z: number, turned: boolean)
	local rotation = if turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	cones(base, x, z, turned)
	local template = ModelLibrary.list("Barriers")[1]
	if template then
		twinModel(template, base * CFrame.new(x, CURB, z) * rotation, Vector3.new(10, 0, 10), false)
		return
	end
	twin(
		"Barrier",
		Vector3.new(10, 3, 1.5),
		base * CFrame.new(x, CURB + 1.5, z) * rotation,
		Color3.fromRGB(200, 200, 195),
		Enum.Material.Concrete
	)
end

-- A few oil drums standing together (all one colour).
local function barrels(base: CFrame, spots: { Vector3 }, rng: Random)
	local template = prop("Barrel")
	if not template then
		return
	end
	local color = BARREL_COLORS[rng:NextInteger(1, #BARREL_COLORS)]
	for _, at in spots do
		twinModel(template, base * CFrame.new(at.X, CURB, at.Z), Vector3.new(2.1, 0, 2.1), false, color)
	end
end

-- Clutter uses its own random numbers (from the block's position), so adding or removing
-- props never moves anything else in the city.
local function clutterRandom(base: CFrame): Random
	return Random.new(MAP_SEED * 1000 + math.floor(base.X) * 7 + math.floor(base.Z) * 13)
end

local function tree(base: CFrame, x: number, z: number, rng: Random)
	local height = rng:NextNumber(10, 16)
	local template = pick(ModelLibrary.list("Trees"), rng)
	if template then
		local spin = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		twinModel(template, base * CFrame.new(x, CURB, z) * spin, Vector3.new(30, height + 10, 30), false)
		return
	end
	twin(
		"TreeTrunk",
		Vector3.new(height, 1.6, 1.6),
		base * CFrame.new(x, CURB + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(100, 75, 50),
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	local leaves = rng:NextNumber(9, 13)
	twin(
		"TreeLeaves",
		Vector3.new(leaves, leaves, leaves),
		base * CFrame.new(x, CURB + height + leaves / 3, z),
		Color3.fromRGB(70, 120, 60),
		Enum.Material.Grass,
		Enum.PartType.Ball
	)
end

-- Block types --------------------------------------------------------------------------------

local function sidewalk(base: CFrame, color: Color3, material: Enum.Material)
	twin("Ground", Vector3.new(BLOCK, CURB, BLOCK), base * CFrame.new(0, CURB / 2, 0), color, material)
end

-- A building with floors: a dark glass core with a concrete slab at every floor and
-- pillars at the corners, so it reads as "windows" from a distance. Plus roof details.
local function building(
	base: CFrame,
	x: number,
	z: number,
	width: number,
	depth: number,
	height: number,
	rng: Random
)
	local template = pick(ModelLibrary.list("Buildings"), rng)
	if template then
		-- Turn the shop front, and the side to its right, out to the two streets next to
		-- this lot (the lot is in a corner of the block). Models know where their front is.
		local streetX = if x >= 0 then 1 else -1
		local streetZ = if z >= 0 then 1 else -1
		local at = Vector3.new(x, CURB, z)
		if streetX == streetZ then
			local facing = CFrame.lookAt(at, at + Vector3.new(streetX, 0, 0))
			twinModel(template, base * facing, Vector3.new(depth, 0, width), false)
		else
			local facing = CFrame.lookAt(at, at + Vector3.new(0, 0, streetZ))
			twinModel(template, base * facing, Vector3.new(width, 0, depth), false)
		end
		return
	end
	local color = PALETTE[rng:NextInteger(1, #PALETTE)]
	local floorHeight = 10
	local floors = math.max(2, math.floor(height / floorHeight))
	height = floors * floorHeight
	local origin = base * CFrame.new(x, CURB, z)
	twin(
		"BuildingGlass",
		Vector3.new(width - 1, height, depth - 1),
		origin * CFrame.new(0, height / 2, 0),
		Color3.fromRGB(45, 60, 75),
		Enum.Material.Glass
	)
	for floor = 0, floors do
		local slabHeight = if floor == 0 then 3 else 1.6
		twin(
			"BuildingFloor",
			Vector3.new(width, slabHeight, depth),
			origin
				* CFrame.new(
					0,
					floor * floorHeight + slabHeight / 2 - (if floor == floors then 0.5 else 0),
					0
				),
			color,
			Enum.Material.Concrete
		)
	end
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			twin(
				"BuildingPillar",
				Vector3.new(2, height, 2),
				origin * CFrame.new(cx * (width / 2 - 1), height / 2, cz * (depth / 2 - 1)),
				color,
				Enum.Material.Concrete
			)
		end
	end
	-- roof: parapet edge, an air-con box and maybe a water tank
	twin(
		"Roof",
		Vector3.new(width - 2, 0.6, depth - 2),
		origin * CFrame.new(0, height + 1.2, 0),
		Color3.fromRGB(80, 80, 85),
		Enum.Material.Concrete
	)
	twin(
		"AirCon",
		Vector3.new(5, 3, 4),
		origin
			* CFrame.new(
				rng:NextNumber(-width / 4, width / 4),
				height + 3,
				rng:NextNumber(-depth / 4, depth / 4)
			),
		Color3.fromRGB(170, 170, 170),
		Enum.Material.Metal
	)
	if rng:NextNumber() < 0.4 then
		twin(
			"WaterTank",
			Vector3.new(6, 6, 6),
			origin * CFrame.new(width / 4, height + 4.5, -depth / 4) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(120, 90, 60),
			Enum.Material.Wood,
			Enum.PartType.Cylinder
		)
	end
	-- an entrance on the street side
	twin(
		"Entrance",
		Vector3.new(6, 8, 0.4),
		origin * CFrame.new(0, 4.5, -depth / 2 - 0.1),
		Color3.fromRGB(30, 30, 35),
		Enum.Material.Glass
	)
end

local function cityBlock(base: CFrame, rng: Random)
	sidewalk(base, Color3.fromRGB(165, 165, 160), Enum.Material.Pavement)
	-- 2 x 2 lots with a 12 stud alley cross in the middle
	for _, lx in { -33, 33 } do
		for _, lz in { -33, 33 } do
			if rng:NextNumber() < 0.75 then
				local width = rng:NextNumber(34, 48)
				local depth = rng:NextNumber(34, 48)
				local height = rng:NextNumber(22, 85)
				building(
					base,
					lx + rng:NextNumber(-2, 2),
					lz + rng:NextNumber(-2, 2),
					width,
					depth,
					height,
					rng
				)
			else
				-- empty lot: a few crates and a barrier
				crate(base, lx - 6, lz + 4)
				crate(base, lx - 1, lz + 6)
				crate(base, lx + 8, lz - 8, 4)
				barrier(base, lx, lz - 14, false)
			end
		end
	end
	-- something to hide behind in the alleys
	crate(base, rng:NextNumber(-4, 4), rng:NextNumber(-40, 40), 4)
	crate(base, rng:NextNumber(-40, 40), rng:NextNumber(-4, 4), 4)
end

local function lotBlock(base: CFrame, rng: Random)
	sidewalk(base, Color3.fromRGB(70, 70, 72), Enum.Material.Asphalt)
	-- a small shop in one corner
	local cornerX = if rng:NextNumber() < 0.5 then -40 else 40
	local cornerZ = if rng:NextNumber() < 0.5 then -40 else 40
	twin(
		"Shop",
		Vector3.new(26, 14, 22),
		base * CFrame.new(cornerX, CURB + 7, cornerZ),
		PALETTE[rng:NextInteger(1, #PALETTE)],
		Enum.Material.Brick
	)
	-- a dumpster and oil drums round the yard side of the shop
	local clutter = clutterRandom(base)
	local yardSide = if cornerZ > 0 then -1 else 1
	local dumpster = prop("Dumpster")
	if dumpster then
		local facing = if cornerZ > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
		twinModel(
			dumpster,
			base * CFrame.new(cornerX - 4, CURB, cornerZ + yardSide * 13.6) * facing,
			Vector3.new(6.8, 0, 4.2),
			false
		)
	end
	barrels(base, {
		Vector3.new(cornerX + 3, 0, cornerZ + yardSide * 12.6),
		Vector3.new(cornerX + 5.3, 0, cornerZ + yardSide * 12.9),
	}, clutter)
	-- containers, crates and barriers scattered around the yard
	for _ = 1, rng:NextInteger(2, 3) do
		container(
			base,
			rng:NextNumber(-30, 30) - cornerX * 0.3,
			rng:NextNumber(-30, 30) - cornerZ * 0.3,
			rng:NextNumber() < 0.5,
			rng
		)
	end
	for _ = 1, rng:NextInteger(3, 5) do
		crate(base, rng:NextNumber(-45, 45), rng:NextNumber(-45, 45))
	end
	for _ = 1, rng:NextInteger(2, 3) do
		barrier(base, rng:NextNumber(-45, 45), rng:NextNumber(-45, 45), rng:NextNumber() < 0.5)
	end
end

local function parkBlock(base: CFrame, rng: Random)
	sidewalk(base, Color3.fromRGB(85, 140, 70), Enum.Material.Grass)
	for _ = 1, rng:NextInteger(6, 9) do
		tree(base, rng:NextNumber(-48, 48), rng:NextNumber(-48, 48), rng)
	end
	local hedgeModel = prop("Hedge")
	for _ = 1, rng:NextInteger(3, 4) do
		local turned = rng:NextNumber() < 0.5
		local size = if turned then Vector3.new(2.5, 3, 18) else Vector3.new(18, 3, 2.5)
		local x, z = rng:NextNumber(-40, 40), rng:NextNumber(-40, 40)
		if hedgeModel then
			local rotation = if turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
			twinModel(hedgeModel, base * CFrame.new(x, CURB, z) * rotation, Vector3.new(18.5, 0, 3), false)
		else
			twin(
				"Hedge",
				size,
				base * CFrame.new(x, CURB + 1.5, z),
				Color3.fromRGB(55, 100, 50),
				Enum.Material.Grass
			)
		end
	end
	local fountainModel = prop("Fountain")
	if fountainModel then
		twinModel(fountainModel, base * CFrame.new(0, CURB, 0), Vector3.new(16.5, 0, 16.5), false)
	else
		twin(
			"Fountain",
			Vector3.new(4, 16, 16),
			base * CFrame.new(0, CURB + 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(180, 180, 175),
			Enum.Material.Concrete,
			Enum.PartType.Cylinder
		)
	end
	-- benches round the fountain, facing it, with a bin beside every other one
	local benchModel, bin = prop("Bench"), prop("TrashBin")
	local middle = Vector3.new(0, CURB, 0)
	for k = 0, 3 do
		local angle = math.pi / 4 + k * math.pi / 2
		local at = Vector3.new(math.cos(angle) * 12.5, CURB, math.sin(angle) * 12.5)
		local facingFountain = CFrame.lookAt(at, middle)
		if benchModel then
			twinModel(benchModel, base * facingFountain, Vector3.new(6.3, 0, 2.6), false)
		end
		if bin and k % 2 == 0 then
			twinModel(bin, base * facingFountain * CFrame.new(4.4, 0, 0), Vector3.new(2.2, 0, 2.2), false)
		end
	end
end

-- The team garage. `garage` is Config's garage CFrame (cars face its LookVector).
local function garageBlock(base: CFrame, garage: CFrame)
	sidewalk(base, Color3.fromRGB(80, 80, 85), Enum.Material.Concrete)
	-- back wall behind the players, roof over the cars
	twin(
		"GarageWall",
		Vector3.new(60, 18, 2),
		garage * CFrame.new(0, 9, 30),
		Color3.fromRGB(110, 110, 120),
		Enum.Material.Concrete
	)
	twin(
		"GarageRoof",
		Vector3.new(62, 1, 46),
		garage * CFrame.new(0, 18.5, 8),
		Color3.fromRGB(90, 90, 100),
		Enum.Material.Metal
	)
	for _, x in { -30, 30 } do
		for _, z in { -14, 28 } do
			twin(
				"GaragePillar",
				Vector3.new(2, 18, 2),
				garage * CFrame.new(x, 9, z),
				Color3.fromRGB(110, 110, 120),
				Enum.Material.Concrete
			)
		end
	end
	-- oil drums in the back corners
	local clutter = clutterRandom(base)
	for _, x in { -26, 26 } do
		local corner = garage * CFrame.new(x, 0, 25)
		local spots = {}
		for _, offset in { Vector3.zero, Vector3.new(0, 0, -2.3), Vector3.new(-2.2 * math.sign(x), 0, 0.6) } do
			table.insert(spots, base:PointToObjectSpace((corner * CFrame.new(offset)).Position))
		end
		barrels(base, spots, clutter)
	end
	-- some cover out front
	barrier(base, 0, -45, false)
	crate(base, 45, 30)
	crate(base, -45, -30)
end

-- A parked car on the street: solid cover you can hide behind (it doesn't move).
local function parkedCar(base: CFrame, x: number, z: number, rotation: number, rng: Random)
	local cf = base * CFrame.new(x, 0, z) * CFrame.Angles(0, rotation, 0)
	local paint = PARKED_COLORS[rng:NextInteger(1, #PARKED_COLORS)]
	local template = pick(ModelLibrary.list("Car"), rng)
	if template then
		twinModel(template, cf, Vector3.new(7.5, 0, 15.5), true, paint)
		return
	end
	twin(
		"ParkedCarBody",
		Vector3.new(6.5, 2.4, 14),
		cf * CFrame.new(0, 2.2, 0),
		paint,
		Enum.Material.SmoothPlastic
	)
	twin(
		"ParkedCarCabin",
		Vector3.new(6, 2.4, 7),
		cf * CFrame.new(0, 4.6, 1),
		Color3.fromRGB(40, 50, 60),
		Enum.Material.Glass
	)
	twin(
		"ParkedCarRoof",
		Vector3.new(6.1, 0.4, 6),
		cf * CFrame.new(0, 5.9, 1.2),
		paint,
		Enum.Material.SmoothPlastic
	)
	for _, wx in { -3, 3 } do
		for _, wz in { -4.6, 4.6 } do
			twin(
				"ParkedCarWheel",
				Vector3.new(1, 2.4, 2.4),
				cf * CFrame.new(wx, 1.2, wz),
				Color3.fromRGB(25, 25, 25),
				Enum.Material.Rubber,
				Enum.PartType.Cylinder
			)
		end
	end
end

-- Street lights on two corners of a block, and a few cars parked along its curbs.
local function streetFurniture(base: CFrame, rng: Random, withParkedCars: boolean)
	local lightTemplate = ModelLibrary.list("StreetLights")[1]
	for _, corner in { Vector2.new(-1, -1), Vector2.new(1, 1) } do
		local x, z = corner.X * (BLOCK / 2 - 2), corner.Y * (BLOCK / 2 - 2)
		if lightTemplate then
			-- the model's arm points forward, so face it out over the road; the model is
			-- centred on its bounding box, so move it out a little to keep the pole on the corner
			local outward = Vector3.new(corner.X, 0, corner.Y).Unit
			local at = Vector3.new(x, CURB, z) + outward * 3
			twinModel(lightTemplate, base * CFrame.lookAt(at, at + outward), Vector3.new(30, 19, 30), false)
			continue
		end
		twin(
			"LampPost",
			Vector3.new(18, 0.8, 0.8),
			base * CFrame.new(x, CURB + 9, z) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(60, 60, 65),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		local outward = Vector3.new(corner.X, 0, corner.Y).Unit * 3
		twin(
			"LampArm",
			Vector3.new(0.5, 0.5, 4.5),
			base
				* CFrame.lookAt(
					Vector3.new(x, CURB + 18, z) + outward / 2,
					Vector3.new(x, CURB + 18, z) + outward
				),
			Color3.fromRGB(60, 60, 65),
			Enum.Material.Metal
		)
		twin(
			"Lamp",
			Vector3.new(1.6, 0.5, 1.6),
			base * CFrame.new(Vector3.new(x, CURB + 17.6, z) + outward),
			Color3.fromRGB(255, 240, 200),
			Enum.Material.Neon
		)
	end
	-- parked cars on the street next to the curb (one side picked at random)
	for _ = 1, if withParkedCars then rng:NextInteger(0, 2) else 0 do
		local side = rng:NextInteger(1, 4)
		local along = rng:NextNumber(-45, 45)
		local curb = BLOCK / 2 + 4.5
		if side == 1 then
			parkedCar(base, curb, along, 0, rng)
		elseif side == 2 then
			parkedCar(base, -curb, along, math.pi, rng)
		elseif side == 3 then
			parkedCar(base, along, curb, math.pi / 2, rng)
		else
			parkedCar(base, along, -curb, -math.pi / 2, rng)
		end
	end
end

local function streetLines()
	for k = 0, GRID do
		local offset = -HALF + STREET / 2 + k * (BLOCK + STREET)
		local color = Color3.fromRGB(230, 200, 70)
		makePart(
			"Line",
			Vector3.new(0.5, 0.05, SPAN),
			CFrame.new(offset, 0.03, 0),
			color,
			Enum.Material.SmoothPlastic
		)
		makePart(
			"Line",
			Vector3.new(SPAN, 0.05, 0.5),
			CFrame.new(0, 0.03, offset),
			color,
			Enum.Material.SmoothPlastic
		)
	end
end

local function boundaryWalls()
	local color = Color3.fromRGB(95, 95, 100)
	local thickness = 4
	for _, sign in { -1, 1 } do
		local edge = sign * (HALF + thickness / 2)
		makePart(
			"BoundaryWall",
			Vector3.new(thickness, WALL_HEIGHT, SPAN + thickness * 2),
			CFrame.new(edge, WALL_HEIGHT / 2, 0),
			color,
			Enum.Material.Concrete
		)
		makePart(
			"BoundaryWall",
			Vector3.new(SPAN + thickness * 2, WALL_HEIGHT, thickness),
			CFrame.new(0, WALL_HEIGHT / 2, edge),
			color,
			Enum.Material.Concrete
		)
	end
end

local function lobby()
	local height = 220
	local floor = makePart(
		"Lobby",
		Vector3.new(40, 1, 40),
		CFrame.new(0, height, 0),
		Color3.fromRGB(90, 90, 100),
		Enum.Material.Metal
	)
	floor.Transparency = 0.2
	for _, side in
		{ Vector3.new(20, 0, 0), Vector3.new(-20, 0, 0), Vector3.new(0, 0, 20), Vector3.new(0, 0, -20) }
	do
		local size = if side.X ~= 0 then Vector3.new(1, 5, 40) else Vector3.new(40, 5, 1)
		local rail = makePart(
			"LobbyRail",
			size,
			CFrame.new(Vector3.new(0, height + 3, 0) + side),
			Color3.fromRGB(90, 90, 100),
			Enum.Material.Glass
		)
		rail.Transparency = 0.6
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.Position = Vector3.new(0, height + 1, 0)
	spawn.Duration = 0 -- no forcefield
	spawn.Transparency = 0.5
	spawn.Parent = mapFolder
end

function MapBuilder.build()
	-- Studio's Baseplate template comes with its own SpawnLocation; remove it so everyone
	-- spawns in our lobby.
	for _, child in workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	mapFolder.Parent = workspace

	local rng = Random.new(MAP_SEED)
	local blueGarage = Config.Teams[1].garage

	for i = 0, GRID - 1 do
		for j = 0, GRID - 1 do
			-- Only build one block of each twin pair; `twin` builds the other.
			local index = i * GRID + j
			local twinIndex = (GRID - 1 - i) * GRID + (GRID - 1 - j)
			if index < twinIndex then
				local base = CFrame.new(blockCenter(i, j))
				if i == 0 and j == 0 then
					garageBlock(base, blueGarage)
					streetFurniture(base, rng, false) -- no parked cars blocking the garage exit
				else
					local roll = rng:NextNumber()
					if roll < 0.5 then
						cityBlock(base, rng)
					elseif roll < 0.8 then
						lotBlock(base, rng)
					else
						parkBlock(base, rng)
					end
					streetFurniture(base, rng, true)
				end
			end
		end
	end

	streetLines()
	boundaryWalls()
	lobby()
	return mapFolder
end

return MapBuilder
