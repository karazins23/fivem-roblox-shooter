--[[
	GameModes
	Every gamemode players can pick in the lobby menu. The server and the menu both read this list.

	A mode is just a set of match rules. When a mode wins the lobby vote, the server copies
	its rules into Config (TEAM_SIZE, CARS_PER_TEAM, ROUNDS_TO_WIN, ROUND_TIME) and runs the
	normal hopout match with them.

	To add a mode: copy one of the playable entries, give it a new `id`, change the numbers.
	To tease a mode that isn't built yet, set `comingSoon = true`: it shows up greyed out.
]]

export type Mode = {
	id: string,
	name: string, -- big title on the card
	tag: string, -- small badge, like "5v5"
	description: string,
	accent: Color3, -- card colour
	comingSoon: boolean?,

	-- Match rules (playable modes only)
	teamSize: number?,
	carsPerTeam: number?,
	roundsToWin: number?,
	roundTime: number?, -- seconds
	ranked: boolean?, -- true = Elo goes up and down after the match
}

local GameModes = {}

GameModes.DEFAULT = "Ranked" -- plays when nobody votes

GameModes.list = {
	{
		id = "Ranked",
		name = "RANKED HOPOUTS",
		tag = "5v5",
		description = "The real thing. Spawn on foot, pile into your team's 3 cars, hunt the other squad across the city and hop out on them. One life. Elo on the line.",
		accent = Color3.fromRGB(255, 196, 0),
		teamSize = 5,
		carsPerTeam = 3,
		roundsToWin = 5,
		roundTime = 180,
		ranked = true,
	},
	{
		id = "Casual",
		name = "CASUAL HOPOUTS",
		tag = "5v5",
		description = "Same hopouts, no pressure. Shorter matches and your Elo doesn't move. Good for warming up.",
		accent = Color3.fromRGB(64, 200, 255),
		teamSize = 5,
		carsPerTeam = 3,
		roundsToWin = 3,
		roundTime = 180,
		ranked = false,
	},
	{
		id = "Duos",
		name = "2v2 HOPOUTS",
		tag = "2v2",
		description = "You and a partner in one car. One drives, one shoots out the window. Quick rounds.",
		accent = Color3.fromRGB(160, 110, 255),
		teamSize = 2,
		carsPerTeam = 1,
		roundsToWin = 5,
		roundTime = 120,
		ranked = false,
	},
	{
		id = "Solo",
		name = "1v1 HOPOUT",
		tag = "1v1",
		description = "One car each. Find them, hop out, win the gunfight. Pure aim.",
		accent = Color3.fromRGB(255, 80, 90),
		teamSize = 1,
		carsPerTeam = 1,
		roundsToWin = 5,
		roundTime = 90,
		ranked = false,
	},
	{
		id = "FFA",
		name = "FREE FOR ALL",
		tag = "FFA",
		description = "Everyone for themselves, respawns on. Coming soon.",
		accent = Color3.fromRGB(120, 255, 140),
		comingSoon = true,
	},
	{
		id = "Turf",
		name = "TURF WARS",
		tag = "5v5",
		description = "Hold hopout spots around the city for points. Coming soon.",
		accent = Color3.fromRGB(255, 140, 50),
		comingSoon = true,
	},
	{
		id = "Private",
		name = "PRIVATE MATCH",
		tag = "CUSTOM",
		description = "Pick the teams, the rules and who gets in. Coming soon.",
		accent = Color3.fromRGB(200, 200, 210),
		comingSoon = true,
	},
} :: { Mode }

function GameModes.get(id: string?): Mode?
	for _, mode in GameModes.list do
		if mode.id == id then
			return mode
		end
	end
	return nil
end

function GameModes.isPlayable(id: string?): boolean
	local mode = GameModes.get(id)
	return mode ~= nil and not mode.comingSoon
end

-- One line of rules for a card, like "3 cars a team  •  first to 5  •  3:00 rounds".
function GameModes.rulesText(mode: Mode): string
	if mode.comingSoon then
		return "COMING SOON"
	end
	local cars = if mode.carsPerTeam == 1 then "1 car a team" else `{mode.carsPerTeam} cars a team`
	local time = mode.roundTime or 0
	return string.format(
		"%s  •  first to %d  •  %d:%02d rounds",
		cars,
		mode.roundsToWin or 0,
		time // 60,
		time % 60
	)
end

-- Copy a mode's rules into Config. Only the server calls this, right before a match.
function GameModes.apply(config: any, mode: Mode)
	config.TEAM_SIZE = mode.teamSize
	config.CARS_PER_TEAM = mode.carsPerTeam
	config.ROUNDS_TO_WIN = mode.roundsToWin
	config.ROUND_TIME = mode.roundTime
end

return GameModes
