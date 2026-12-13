--[[
	Server entry point. Roblox runs this Script when the server starts.
	Each piece of the game lives in its own module next to this file.
]]

local PhysicsService = game:GetService("PhysicsService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local MapBuilder = require(script.MapBuilder)
local TeamService = require(script.TeamService)
local DataService = require(script.DataService)
local RankedService = require(script.RankedService)
local CombatService = require(script.CombatService)
local VehicleService = require(script.VehicleService)
local MovementService = require(script.MovementService)
local RoundService = require(script.RoundService)

-- Cars and people pass through each other, so nobody can be run over.
local groups = Config.CollisionGroups
PhysicsService:RegisterCollisionGroup(groups.Cars)
PhysicsService:RegisterCollisionGroup(groups.Characters)
PhysicsService:CollisionGroupSetCollidable(groups.Cars, groups.Characters, false)

MapBuilder.build()
TeamService.init()
DataService.init()
RankedService.init()
CombatService.init()
VehicleService.init()
MovementService.init()
RoundService.start() -- runs the match loop forever
