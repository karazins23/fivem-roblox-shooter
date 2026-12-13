--[[
	Config
	All the numbers that control how a match plays. Change these to tune the game.
	Both the server and the client read this file.
]]

local Config = {}

-- Match rules ------------------------------------------------------------------
-- These are the defaults (Ranked 5v5). The gamemode picked in the lobby overwrites
-- TEAM_SIZE, CARS_PER_TEAM, ROUNDS_TO_WIN and ROUND_TIME: see shared/GameModes.luau.
Config.TEAM_SIZE = 5 -- 5v5
Config.ROUNDS_TO_WIN = 5 -- first to 5 rounds wins the match
Config.MIN_PLAYERS = 1 -- players needed before a match starts (1 so you can test alone)
Config.CARS_PER_TEAM = 3

-- Timings (seconds) --------------------------------------------------------------
Config.INTERMISSION_TIME = 5 -- wait before a match starts
Config.LOBBY_VOTE_TIME = 20 -- lobby: time to vote for the next gamemode
Config.LOBBY_ALL_VOTED_TIME = 4 -- once everyone has voted, start this many seconds later
Config.PREP_TIME = 5 -- start of each round: get in your cars (no shooting, no driving yet)
Config.ROUND_TIME = 180 -- 3 minutes of fighting
Config.ROUND_END_TIME = 5 -- pause after a round
Config.MATCH_END_TIME = 10 -- pause after a match

-- Players ------------------------------------------------------------------------
Config.MAX_HEALTH = 100
Config.WALK_SPEED = 16
Config.SPRINT_SPEED = 25 -- hold Left Shift
Config.AIM_WALK_SPEED = 10 -- while holding right mouse
Config.JUMP_HEIGHT = 4.5

-- Solo testing ---------------------------------------------------------------------
-- If a team has no real players at the start of a round, it gets this many
-- target dummies standing around its garage. Set to 0 to turn this off.
Config.SOLO_DUMMIES = 3

-- Teams ----------------------------------------------------------------------------
-- Each team starts a round on foot in its garage, next to its cars.
-- `garage` is a CFrame: its position is the middle of the garage, and it faces
-- the way the parked cars point (out towards the street).
-- The map is point-symmetric, so Red's garage is Blue's mirrored through the middle.
Config.Teams = {
	{
		name = "Blue",
		color = BrickColor.new("Bright blue"),
		garage = CFrame.lookAt(Vector3.new(-390, 0.5, -390), Vector3.new(-380, 0.5, -390)),
	},
	{
		name = "Red",
		color = BrickColor.new("Bright red"),
		garage = CFrame.lookAt(Vector3.new(390, 0.5, 390), Vector3.new(380, 0.5, 390)),
	},
}

-- Getting in and out of cars (seconds) ---------------------------------------------------
Config.ENTER_CAR_TIME = 1.0 -- door opens, you climb in
Config.EXIT_CAR_TIME = 0.8 -- door opens, you climb out
Config.EXIT_SHOOT_DELAY = 0.4 -- extra time after getting out before you can shoot

-- Camera -------------------------------------------------------------------------------
Config.CAMERA_DISTANCE = 11 -- on foot
Config.CAR_CAMERA_DISTANCE = 22 -- in a car
Config.AIM_SHOULDER_OFFSET = Vector3.new(1.8, 0.6, 0) -- right shoulder, only while aiming
Config.FOV = 70
Config.AIM_FOV = 50

-- Cars ---------------------------------------------------------------------------------
-- Handling in the style of open-world crime games: grippy, builds speed through gears,
-- slides when you pull the handbrake (Space). Speeds are in studs per second (1 stud is about 0.28 m).
Config.Car = {
	maxHealth = 600, -- bullets wear this down; at 0 the car breaks down
	bulletDamageMultiplier = 0.6, -- cars take this much of a gun's damage

	maxSpeed = 125, -- about 125 km/h
	reverseSpeed = 30,
	-- Engine: the car accelerates through gears. Each gear has a top speed (as a fraction
	-- of maxSpeed) and how hard it pulls. Low gears pull hard, high gears pull gently, and
	-- there is a short pause with no power while changing gear, like a real car.
	acceleration = 34, -- how hard 1st gear pulls (studs/s per second)
	gears = {
		{ topSpeed = 0.22, pull = 1.0 },
		{ topSpeed = 0.40, pull = 0.78 },
		{ topSpeed = 0.60, pull = 0.6 },
		{ topSpeed = 0.80, pull = 0.46 },
		{ topSpeed = 1.00, pull = 0.36 },
	},
	shiftTime = 0.28, -- seconds with no power while changing gear
	throttleResponse = 3.5, -- how fast the gas pedal goes from 0 to full (per second)
	airDrag = 0.00045, -- slows you more the faster you go (speed squared)
	reverseAcceleration = 18,
	brakeDeceleration = 95,
	coastDrag = 0.25, -- engine braking with no throttle (fraction of speed per second)
	handbrakeDeceleration = 25,

	turnRate = 2.1, -- radians per second at low speed
	highSpeedTurnFactor = 0.55, -- turning at top speed = turnRate * this
	fullSteerSpeed = 18, -- below this speed you can't turn as sharply (like real cars)
	steerResponse = 8, -- how quickly the car reaches the turn rate you ask for

	grip = 9, -- how hard the tyres stop sideways sliding (per second)
	handbrakeGrip = 1.4, -- rear grip with the handbrake on (drifting)

	rayLength = 2.4, -- suspension: distance from the chassis bottom to the ground at full stretch
	restCompression = 0.9, -- how far the springs squash under the car's weight
	dampingRatio = 0.55, -- 1 = no bounce, lower = bouncier

	uprightStrength = 4, -- helps the car land on its wheels
	uprightDamping = 1.5,
}

-- Game phases (shared names so server and client agree) --------------------------------------
Config.Phase = {
	Waiting = "Waiting",
	Prep = "Prep", -- start of round: get to your cars, no shooting or driving
	Live = "Live", -- fighting
	RoundEnd = "RoundEnd",
	MatchEnd = "MatchEnd",
}

-- Collision groups: cars pass through people, so nobody can be run over.
Config.CollisionGroups = {
	Cars = "Cars",
	Characters = "Characters",
}

return Config
