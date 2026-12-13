--[[
	GameState
	The server writes the match state as attributes on ReplicatedStorage.GameState.
	Attributes copy to every client automatically, so the HUD just reads them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage:WaitForChild("GameState")

local GameState = {}

function GameState.set(name: string, value: any)
	folder:SetAttribute(name, value)
end

function GameState.get(name: string): any
	return folder:GetAttribute(name)
end

-- Sets the phase, a banner message and how long the phase lasts.
function GameState.setPhase(phase: string, banner: string, duration: number?)
	folder:SetAttribute("Phase", phase)
	folder:SetAttribute("Banner", banner)
	if duration then
		folder:SetAttribute("PhaseEndsAt", workspace:GetServerTimeNow() + duration)
	else
		folder:SetAttribute("PhaseEndsAt", 0)
	end
end

return GameState
