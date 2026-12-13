--[[
	RideController
	While your car is still driving in, Space (jump) is blocked so you can't bail out early.
	Once the car arrives, Space works again: press it to hop out.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local player = Players.LocalPlayer
local gameState = ReplicatedStorage:WaitForChild("GameState")

local RideController = {}

local ACTION = "BlockHopOutWhileDriving"
local blocking = false

local function sink()
	return Enum.ContextActionResult.Sink
end

function RideController.init()
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local shouldBlock = humanoid ~= nil
			and humanoid.Sit
			and gameState:GetAttribute("Phase") == Config.Phase.PullUp
		if shouldBlock and not blocking then
			ContextActionService:BindActionAtPriority(
				ACTION,
				sink,
				false,
				Enum.ContextActionPriority.High.Value + 100,
				Enum.KeyCode.Space,
				Enum.KeyCode.ButtonA
			)
			blocking = true
		elseif not shouldBlock and blocking then
			ContextActionService:UnbindAction(ACTION)
			blocking = false
		end
	end)
end

return RideController
