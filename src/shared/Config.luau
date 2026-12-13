--[[
	Config
	All the numbers that control how a match plays. Change these to tune the game.
	Both the server and the client read this file.
]]

local Config = {}

-- Match rules ------------------------------------------------------------------
Config.TEAM_SIZE = 5 -- 5v5
Config.ROUNDS_TO_WIN = 4 -- first to 4 rounds wins the match
Config.MIN_PLAYERS = 1 -- players needed before a match starts (1 so you can test alone)

-- Timings (seconds) --------------------------------------------------------------
Config.INTERMISSION_TIME = 5 -- wait before a match starts
Config.PULLUP_TIME = 5 -- how long the cars drive before they arrive
Config.HOPOUT_WINDOW = 1.5 -- after arriving you can press Space to hop out; after this you are kicked out
Config.ROUND_TIME = 90 -- length of the fighting part of a round
Config.ROUND_END_TIME = 4 -- pause after a round before the next one
Config.MATCH_END_TIME = 8 -- pause after a match before a new one

-- Health -------------------------------------------------------------------------
Config.MAX_HEALTH = 100

-- Solo testing ---------------------------------------------------------------------
-- If a team has no real players at the start of a round, it gets this many
-- target dummies that stand at its drop point. Set to 0 to turn this off.
Config.SOLO_DUMMIES = 3

-- Teams and their lanes --------------------------------------------------------------
-- Each team's car starts at `start` and drives in a straight line to `drop`.
-- The map is point-symmetric, so Red is Blue mirrored through the middle.
Config.Teams = {
	{
		name = "Blue",
		color = BrickColor.new("Bright blue"),
		start = Vector3.new(-240, 0, -50),
		drop = Vector3.new(-75, 0, -50),
	},
	{
		name = "Red",
		color = BrickColor.new("Bright red"),
		start = Vector3.new(240, 0, 50),
		drop = Vector3.new(75, 0, 50),
	},
}

-- Third-person camera ------------------------------------------------------------------
Config.CAMERA_DISTANCE = 9
Config.SHOULDER_OFFSET = Vector3.new(2, 0.6, 0) -- right shoulder
Config.AIM_SHOULDER_OFFSET = Vector3.new(1.6, 0.5, 0)
Config.FOV = 70
Config.AIM_FOV = 50

-- Game phases (shared names so server and client agree) --------------------------------------
Config.Phase = {
	Waiting = "Waiting",
	PullUp = "PullUp", -- driving in, can't shoot
	Live = "Live", -- fighting
	RoundEnd = "RoundEnd",
	MatchEnd = "MatchEnd",
}

return Config
