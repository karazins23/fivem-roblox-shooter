--[[
	TeamService
	Creates the Blue and Red teams and splits players evenly between them.
]]

local Players = game:GetService("Players")
local Teams = game:GetService("Teams")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local TeamService = {}

local teamObjects: { [string]: Team } = {}

function TeamService.init()
	for _, info in Config.Teams do
		local team = Instance.new("Team")
		team.Name = info.name
		team.TeamColor = info.color
		team.AutoAssignable = false
		team.Parent = Teams
		teamObjects[info.name] = team
	end

	-- People waiting for a slot sit on this team (they can't play yet).
	local spectators = Instance.new("Team")
	spectators.Name = "Spectators"
	spectators.TeamColor = BrickColor.new("Medium stone grey")
	spectators.AutoAssignable = true
	spectators.Parent = Teams
	teamObjects.Spectators = spectators
end

function TeamService.getTeam(name: string): Team
	return teamObjects[name]
end

function TeamService.getPlayers(teamName: string): { Player }
	return teamObjects[teamName]:GetPlayers()
end

-- Shuffle everyone and deal them onto Blue and Red, up to TEAM_SIZE each.
function TeamService.assignAll()
	local all = Players:GetPlayers()
	-- Fisher-Yates shuffle so teams are random each match
	for i = #all, 2, -1 do
		local j = math.random(1, i)
		all[i], all[j] = all[j], all[i]
	end
	for index, player in all do
		if index <= Config.TEAM_SIZE * 2 then
			player.Team = if index % 2 == 1 then teamObjects.Blue else teamObjects.Red
		else
			player.Team = teamObjects.Spectators
		end
	end
end

-- Put a player who joined mid-match on the smaller team, if there is room.
-- They will spawn at the start of the next round.
function TeamService.placeLateJoiner(player: Player)
	local blue = #teamObjects.Blue:GetPlayers()
	local red = #teamObjects.Red:GetPlayers()
	if blue <= red and blue < Config.TEAM_SIZE then
		player.Team = teamObjects.Blue
	elseif red < Config.TEAM_SIZE then
		player.Team = teamObjects.Red
	else
		player.Team = teamObjects.Spectators
	end
end

function TeamService.isPlaying(player: Player): boolean
	return player.Team == teamObjects.Blue or player.Team == teamObjects.Red
end

return TeamService
