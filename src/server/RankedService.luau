--[[
	RankedService
	Shows Elo, kills and deaths on the player list, and updates Elo after each match.
	Ratings live in DataService (memory only for now, see DataService.luau).
]]

local Players = game:GetService("Players")

local Elo = require(game:GetService("ReplicatedStorage").Shared.Elo)
local DataService = require(script.Parent.DataService)

local RankedService = {}

local function stat(player: Player, name: string): IntValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	return leaderstats and leaderstats:FindFirstChild(name) :: IntValue?
end

function RankedService.init()
	local function onAdded(player: Player)
		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		local data = DataService.get(player)
		for _, name in { "Elo", "Kills", "Deaths" } do
			local value = Instance.new("IntValue")
			value.Name = name
			if name == "Elo" then
				value.Value = if data then data.elo else Elo.STARTING_RATING
			end
			value.Parent = leaderstats
		end
		leaderstats.Parent = player
	end
	Players.PlayerAdded:Connect(onAdded)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
end

function RankedService.addKill(player: Player)
	local value = stat(player, "Kills")
	if value then
		value.Value += 1
	end
end

function RankedService.addDeath(player: Player)
	local value = stat(player, "Deaths")
	if value then
		value.Value += 1
	end
end

-- Reset kills/deaths at the start of a match.
function RankedService.resetMatchStats()
	for _, player in Players:GetPlayers() do
		for _, name in { "Kills", "Deaths" } do
			local value = stat(player, name)
			if value then
				value.Value = 0
			end
		end
	end
end

local function ratingsOf(players: { Player }): { number }
	local ratings = {}
	for _, player in players do
		local data = DataService.get(player)
		table.insert(ratings, if data then data.elo else Elo.STARTING_RATING)
	end
	return ratings
end

-- Called when a match ends. winner is "Blue", "Red" or nil for a draw.
-- Returns the Elo change for each team so the HUD can show it.
function RankedService.applyMatchResult(
	bluePlayers: { Player },
	redPlayers: { Player },
	winner: string?
): (number, number)
	if #bluePlayers == 0 or #redPlayers == 0 then
		return 0, 0 -- unranked: one side had no real players (solo testing)
	end
	local blueAvg = Elo.average(ratingsOf(bluePlayers))
	local redAvg = Elo.average(ratingsOf(redPlayers))
	local blueResult = if winner == "Blue" then 1 elseif winner == "Red" then 0 else 0.5
	local blueChange = Elo.ratingChange(blueAvg, redAvg, blueResult)
	local redChange = Elo.ratingChange(redAvg, blueAvg, 1 - blueResult)

	local function apply(players: { Player }, change: number, won: boolean)
		for _, player in players do
			local data = DataService.get(player)
			if data then
				data.elo += change
				if won then
					data.wins += 1
				elseif winner ~= nil then
					data.losses += 1
				end
				local value = stat(player, "Elo")
				if value then
					value.Value = data.elo
				end
			end
		end
	end
	apply(bluePlayers, blueChange, winner == "Blue")
	apply(redPlayers, redChange, winner == "Red")
	return blueChange, redChange
end

return RankedService
