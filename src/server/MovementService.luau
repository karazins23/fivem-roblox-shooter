--[[
	MovementService
	Passes rolls and slides on to everyone else, so they see the animation
	(each player's computer moves its own character; see client MovementController).
	Also creates the MoveFx remote.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementService = {}

local ALLOWED = { Roll = true, Slide = true, Cancel = true }
local MIN_INTERVAL = 0.08 -- ignore spam faster than this

local lastFx: { [Player]: number } = {}

function MovementService.init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local moveFx = remotes:FindFirstChild("MoveFx") :: RemoteEvent?
	if not moveFx then
		local created = Instance.new("RemoteEvent")
		created.Name = "MoveFx"
		created.Parent = remotes
		moveFx = created
	end
	assert(moveFx, "MoveFx remote missing")

	moveFx.OnServerEvent:Connect(function(player, kind: unknown, direction: unknown, duration: unknown)
		if typeof(kind) ~= "string" or not ALLOWED[kind] then
			return
		end
		local now = os.clock()
		if now - (lastFx[player] or 0) < MIN_INTERVAL then
			return
		end
		lastFx[player] = now
		local character = player.Character
		if not character then
			return
		end
		local safeDirection = if typeof(direction) == "Vector3" and direction.Magnitude < 10
			then direction
			else Vector3.zero
		local safeDuration = if typeof(duration) == "number" then math.clamp(duration, 0.05, 1.5) else 0.4
		for _, other in Players:GetPlayers() do
			if other ~= player then
				moveFx:FireClient(other, character, kind, safeDirection, safeDuration)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastFx[player] = nil
	end)
end

return MovementService
