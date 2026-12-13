--[[
	Elo
	Plain math for ranked ratings. Teams are rated by the average Elo of their players.
	Nothing here touches Roblox, so it is easy to test.
]]

local Elo = {}

Elo.STARTING_RATING = 1000
Elo.K_FACTOR = 32

-- Chance (0 to 1) that a team rated `ratingA` beats a team rated `ratingB`.
function Elo.expectedScore(ratingA: number, ratingB: number): number
	return 1 / (1 + 10 ^ ((ratingB - ratingA) / 400))
end

-- How much team A's players gain (positive) or lose (negative).
-- result: 1 = A won, 0 = A lost, 0.5 = draw
function Elo.ratingChange(ratingA: number, ratingB: number, result: number): number
	local expected = Elo.expectedScore(ratingA, ratingB)
	return math.round(Elo.K_FACTOR * (result - expected))
end

function Elo.average(ratings: { number }): number
	if #ratings == 0 then
		return Elo.STARTING_RATING
	end
	local total = 0
	for _, rating in ratings do
		total += rating
	end
	return total / #ratings
end

return Elo
