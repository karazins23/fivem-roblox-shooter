--[[
	MovementController
	Walk / sprint / aim speeds. Hold Left Shift to sprint. Aiming slows you down.
	(Your own character's movement is simulated on your computer, so the client sets this.)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer

local MovementController = {}

function MovementController.init()
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		local speed = Config.WALK_SPEED
		if CameraController.aiming then
			speed = Config.AIM_WALK_SPEED
		elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			speed = Config.SPRINT_SPEED
		end
		humanoid.WalkSpeed = speed
	end)
end

return MovementController
