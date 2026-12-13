--[[
	Client entry point. Roblox runs this LocalScript once for each player when they join.
]]

local Hud = require(script.Hud)
local CameraController = require(script.CameraController)
local WeaponController = require(script.WeaponController)
local RideController = require(script.RideController)

Hud.init()
CameraController.init()
WeaponController.init()
RideController.init()
