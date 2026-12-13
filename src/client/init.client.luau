--[[
	Client entry point. Roblox runs this LocalScript once for each player when they join.
]]

local Hud = require(script.Hud)
local CameraController = require(script.CameraController)
local MovementController = require(script.MovementController)
local VehicleController = require(script.VehicleController)
local WeaponController = require(script.WeaponController)
local WheelAnimator = require(script.WheelAnimator)
local LobbyMenu = require(script.LobbyMenu)

Hud.init()
CameraController.init()
MovementController.init()
VehicleController.init()
WeaponController.init()
WheelAnimator.init()
LobbyMenu.init()
