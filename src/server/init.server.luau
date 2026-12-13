--[[
	Server entry point. Roblox runs this Script when the server starts.
	Each piece of the game lives in its own module next to this file.
]]

local MapBuilder = require(script.MapBuilder)
local TeamService = require(script.TeamService)
local DataService = require(script.DataService)
local RankedService = require(script.RankedService)
local CombatService = require(script.CombatService)
local RoundService = require(script.RoundService)

MapBuilder.build()
TeamService.init()
DataService.init()
RankedService.init()
CombatService.init()
RoundService.start() -- runs the match loop forever
