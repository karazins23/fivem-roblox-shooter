--[[
	DataService (STUB)
	Loads and saves each player's saved data. Right now it only keeps data in
	memory, so everything resets when the server shuts down.

	Next step: swap the inside of load/save for ProfileStore
	(https://github.com/MadStudioRoblox/ProfileStore) so Elo is kept between sessions.
	The rest of the game only calls DataService.get(player), so nothing else needs to change.
]]

local Players = game:GetService("Players")

local Elo = require(game:GetService("ReplicatedStorage").Shared.Elo)

export type PlayerData = {
	elo: number,
	wins: number,
	losses: number,
}

local DataService = {}

local cache: { [Player]: PlayerData } = {}

local function load(_player: Player): PlayerData
	-- TODO: load from ProfileStore
	return { elo = Elo.STARTING_RATING, wins = 0, losses = 0 }
end

local function save(_player: Player, _data: PlayerData)
	-- TODO: ProfileStore saves automatically; end the session here.
end

function DataService.init()
	local function onAdded(player: Player)
		cache[player] = load(player)
	end
	Players.PlayerAdded:Connect(onAdded)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local data = cache[player]
		if data then
			save(player, data)
		end
		cache[player] = nil
	end)
end

function DataService.get(player: Player): PlayerData?
	return cache[player]
end

return DataService
