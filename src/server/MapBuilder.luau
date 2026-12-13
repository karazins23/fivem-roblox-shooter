--[[
	MapBuilder
	Builds the greybox map out of plain parts when the server starts.
	Greybox = simple blocks, so we can test how the map plays before making it pretty.

	Layout (seen from above, Blue drives in from the left, Red from the right):

	    +--------------------------------------------+
	    |              [crates]   [wall]        Red  ====== Red road
	    |     [container]       [ BUILDING ]   drop  |
	    |  Blue                       [container]    |
	====== drop       [wall]   [crates]              |
	    +--------------------------------------------+

	Every piece of cover in COVER is copied to the other side, mirrored through the
	middle, so both teams get the same map.
]]

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local MapBuilder = {}

local ARENA_HALF_X = 110
local ARENA_HALF_Z = 80
local WALL_HEIGHT = 14
local ROAD_WIDTH = 14

-- Cover for one half of the map: { size, position }. Positions are the centre of the block.
local COVER = {
	{ Vector3.new(6, 6, 6), Vector3.new(-55, 3, -28) },
	{ Vector3.new(6, 6, 6), Vector3.new(-49, 3, -24) },
	{ Vector3.new(20, 8, 8), Vector3.new(-30, 4, -62) }, -- shipping container
	{ Vector3.new(20, 4, 2), Vector3.new(-45, 2, 15) }, -- low wall
	{ Vector3.new(8, 8, 20), Vector3.new(-75, 4, 20) }, -- shipping container
	{ Vector3.new(6, 6, 6), Vector3.new(-20, 3, -25) },
	{ Vector3.new(4, 10, 4), Vector3.new(-25, 5, 40) }, -- pillar
	{ Vector3.new(12, 3, 1.5), Vector3.new(-92, 1.5, -28) }, -- barrier near Blue's drop
	{ Vector3.new(10, 6, 10), Vector3.new(-60, 3, 55) },
	{ Vector3.new(14, 4, 2), Vector3.new(-80, 2, -70) },
}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A wall along X or Z from `a` to `b` (only one axis changes).
local function wall(parent: Instance, fromPos: Vector3, toPos: Vector3)
	local mid = (fromPos + toPos) / 2
	local length = (toPos - fromPos).Magnitude
	local alongX = math.abs(toPos.X - fromPos.X) > 0
	local size = if alongX then Vector3.new(length, WALL_HEIGHT, 2) else Vector3.new(2, WALL_HEIGHT, length)
	makePart(
		parent,
		"Wall",
		size,
		mid + Vector3.new(0, WALL_HEIGHT / 2, 0),
		Color3.fromRGB(120, 120, 125),
		Enum.Material.Concrete
	)
end

function MapBuilder.build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end

	-- Studio's Baseplate template comes with its own SpawnLocation in the middle of the map.
	-- Remove it so everyone spawns in our lobby instead.
	for _, child in workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	-- Arena floor (sits just on top of the Baseplate)
	makePart(
		map,
		"ArenaFloor",
		Vector3.new(ARENA_HALF_X * 2, 0.2, ARENA_HALF_Z * 2),
		Vector3.new(0, 0.1, 0),
		Color3.fromRGB(150, 150, 140),
		Enum.Material.Concrete
	)

	-- Roads: one for each team, from far outside the arena to its drop point
	local blue, red = Config.Teams[1], Config.Teams[2]
	for _, info in { blue, red } do
		local roadStart = info.start + (info.start - info.drop).Unit * 20
		local roadEnd = info.drop + (info.drop - info.start).Unit * 15
		local mid = (roadStart + roadEnd) / 2
		local length = math.abs(roadEnd.X - roadStart.X)
		makePart(
			map,
			info.name .. "Road",
			Vector3.new(length, 0.3, ROAD_WIDTH),
			Vector3.new(mid.X, 0.15, mid.Z),
			Color3.fromRGB(45, 45, 48),
			Enum.Material.Asphalt
		)
		-- Drop zone marker in the team's colour
		local marker = makePart(
			map,
			info.name .. "DropZone",
			Vector3.new(18, 0.35, ROAD_WIDTH),
			Vector3.new(info.drop.X, 0.2, info.drop.Z),
			info.color.Color,
			Enum.Material.SmoothPlastic
		)
		marker.Transparency = 0.5
	end

	-- Perimeter walls, with a gap where each road comes in
	local hx, hz = ARENA_HALF_X, ARENA_HALF_Z
	local gap = ROAD_WIDTH / 2
	wall(map, Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz)) -- north
	wall(map, Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz)) -- south
	-- west wall, gap at Blue's road
	wall(map, Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, blue.drop.Z - gap))
	wall(map, Vector3.new(-hx, 0, blue.drop.Z + gap), Vector3.new(-hx, 0, hz))
	-- east wall, gap at Red's road
	wall(map, Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, red.drop.Z - gap))
	wall(map, Vector3.new(hx, 0, red.drop.Z + gap), Vector3.new(hx, 0, hz))

	-- Middle building (one solid block for now)
	makePart(
		map,
		"Building",
		Vector3.new(24, 12, 24),
		Vector3.new(0, 6, 0),
		Color3.fromRGB(170, 160, 140),
		Enum.Material.Brick
	)

	-- Cover, mirrored through the middle so both sides match
	local coverColor = Color3.fromRGB(190, 140, 70)
	for _, item in COVER do
		local size, pos = item[1], item[2]
		makePart(map, "Cover", size, pos, coverColor, Enum.Material.WoodPlanks)
		makePart(map, "Cover", size, Vector3.new(-pos.X, pos.Y, -pos.Z), coverColor, Enum.Material.WoodPlanks)
	end

	-- A spawn spot for anyone not in a round (spectators). High above the middle.
	local lobby = makePart(
		map,
		"Lobby",
		Vector3.new(30, 1, 30),
		Vector3.new(0, 80, 0),
		Color3.fromRGB(90, 90, 100),
		Enum.Material.Metal
	)
	lobby.Transparency = 0.3
	for _, side in
		{ Vector3.new(15, 0, 0), Vector3.new(-15, 0, 0), Vector3.new(0, 0, 15), Vector3.new(0, 0, -15) }
	do
		local railSize = if side.X ~= 0 then Vector3.new(1, 4, 30) else Vector3.new(30, 4, 1)
		local rail = makePart(
			map,
			"LobbyRail",
			railSize,
			Vector3.new(0, 82.5, 0) + side,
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
	spawn.Position = Vector3.new(0, 81, 0)
	spawn.Duration = 0 -- no forcefield
	spawn.Transparency = 0.5
	spawn.Parent = map

	return map
end

return MapBuilder
