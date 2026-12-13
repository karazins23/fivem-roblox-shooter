--[[
	LobbyService
	Between matches everyone waits in the lobby and votes for the next gamemode in the menu.

	- The menu sends the vote through the LobbyVote remote. We store it as a "Vote" attribute
	  on the player, which copies to every client, so each menu can count the votes itself.
	- When the vote timer ends, the mode with the most votes wins. Ties go to the mode higher
	  up the list in GameModes. No votes at all = GameModes.DEFAULT.
	- If everyone has voted, the timer skips ahead to the last few seconds.
	- You can vote any time, even during a match. Votes carry over to the next match.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameModes = require(ReplicatedStorage.Shared.GameModes)
local GameState = require(script.Parent.GameState)

local LobbyService = {}

local voteRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LobbyVote") :: RemoteEvent

local function onVote(player: Player, modeId: any)
	if typeof(modeId) ~= "string" or not GameModes.isPlayable(modeId) then
		return -- ignore junk and "coming soon" modes
	end
	player:SetAttribute("Vote", modeId)
end

function LobbyService.init()
	voteRemote.OnServerEvent:Connect(onVote)
	GameState.set("Mode", GameModes.DEFAULT)
	GameState.set("RoundsToWin", Config.ROUNDS_TO_WIN)
end

-- Votes per mode id, counting only playable modes.
function LobbyService.countVotes(): { [string]: number }
	local counts = {}
	for _, player in Players:GetPlayers() do
		local vote = player:GetAttribute("Vote")
		if GameModes.isPlayable(vote) then
			counts[vote] = (counts[vote] or 0) + 1
		end
	end
	return counts
end

local function winningMode(): GameModes.Mode
	local counts = LobbyService.countVotes()
	local best: GameModes.Mode? = nil
	local bestCount = 0
	for _, mode in GameModes.list do -- list order breaks ties
		local count = counts[mode.id] or 0
		if count > bestCount then
			best, bestCount = mode, count
		end
	end
	return best or (GameModes.get(GameModes.DEFAULT) :: GameModes.Mode)
end

local function everyoneVoted(): boolean
	local players = Players:GetPlayers()
	if #players == 0 then
		return false
	end
	for _, player in players do
		if not GameModes.isPlayable(player:GetAttribute("Vote")) then
			return false
		end
	end
	return true
end

-- Run the lobby vote and return the mode that won. Yields for up to Config.LOBBY_VOTE_TIME.
function LobbyService.runVote(): GameModes.Mode
	local endsAt = workspace:GetServerTimeNow() + Config.LOBBY_VOTE_TIME
	local shortened = false
	GameState.setPhase(Config.Phase.Waiting, "VOTE FOR A GAMEMODE  -  press M", Config.LOBBY_VOTE_TIME)
	GameState.set("Mode", "") -- nothing picked yet: the menu shows live votes

	while workspace:GetServerTimeNow() < endsAt do
		local remaining = endsAt - workspace:GetServerTimeNow()
		if not shortened and remaining > Config.LOBBY_ALL_VOTED_TIME and everyoneVoted() then
			shortened = true
			endsAt = workspace:GetServerTimeNow() + Config.LOBBY_ALL_VOTED_TIME
			GameState.setPhase(Config.Phase.Waiting, "EVERYONE VOTED", Config.LOBBY_ALL_VOTED_TIME)
		end
		task.wait(0.25)
	end

	local mode = winningMode()
	GameState.set("Mode", mode.id)
	GameState.set("RoundsToWin", mode.roundsToWin)
	GameState.setPhase(Config.Phase.Waiting, mode.name .. "  " .. mode.tag, 3)
	task.wait(3)
	return mode
end

return LobbyService
