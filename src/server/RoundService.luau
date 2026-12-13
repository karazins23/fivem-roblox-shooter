--[[
	RoundService
	The match loop. One match = rounds until a team wins Config.ROUNDS_TO_WIN.

	Each round:
	  1. PullUp:   every player spawns sitting in their team's car. The cars drive
	               in from opposite ends of the map. You can't shoot or get out yet.
	  2. Live:     the cars arrive. Press Space to hop out (or you get pushed out after
	               Config.HOPOUT_WINDOW). Last team standing wins the round. If time
	               runs out, the team with more players alive wins.
	  3. RoundEnd: short pause, cars and bodies are cleaned up.
	Dead players respawn in the lobby above the map and watch until the next round.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local TeamService = require(script.Parent.TeamService)
local CarBuilder = require(script.Parent.CarBuilder)
local CombatService = require(script.Parent.CombatService)
local RankedService = require(script.Parent.RankedService)
local Dummies = require(script.Parent.Dummies)

local Phase = Config.Phase

local RoundService = {}

local matchRunning = false
local LOBBY_RESPAWN_DELAY = 3

-- Models (player characters and dummies) that are fighting this round, by team name.
local fighters: { [string]: { Model } } = {}

local function getFolder(name: string): Folder
	local folder = workspace:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = workspace
	end
	return folder :: Folder
end

local function clearFolder(name: string)
	getFolder(name):ClearAllChildren()
end

local function isAlive(model: Model): boolean
	if model.Parent == nil then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

local function aliveCount(teamName: string): number
	local count = 0
	for _, model in fighters[teamName] or {} do
		if isAlive(model) then
			count += 1
		end
	end
	return count
end

local function totalHealth(teamName: string): number
	local total = 0
	for _, model in fighters[teamName] or {} do
		if isAlive(model) then
			total += (model:FindFirstChildOfClass("Humanoid") :: Humanoid).Health
		end
	end
	return total
end

-- Spawn a player standing in the lobby (spectating).
local function spawnInLobby(player: Player)
	if player.Parent == nil then
		return
	end
	player:LoadCharacter()
end

-- A coloured vest so you can tell teams apart at a glance.
local function addTeamVest(character: Model, color: Color3)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local vest = Instance.new("Part")
	vest.Name = "TeamVest"
	vest.Size = torso.Size * Vector3.new(1.08, 0.9, 1.15)
	vest.Color = color
	vest.Material = Enum.Material.Fabric
	vest.CanCollide = false
	vest.CanQuery = false -- shots go through to the torso underneath
	vest.CanTouch = false
	vest.Massless = true
	vest.CFrame = torso.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = vest
	weld.Parent = vest
	vest.Parent = character
end

-- Spawn a player for this round and seat them in `seat`.
local function spawnIntoSeat(player: Player, teamColor: Color3, seat: Seat): Model?
	player:LoadCharacter()
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not humanoid then
		return nil
	end
	humanoid.MaxHealth = Config.MAX_HEALTH
	humanoid.Health = Config.MAX_HEALTH
	character:SetAttribute("InRound", true) -- lobby characters can't shoot
	-- Competitive: no slow health regeneration (Roblox adds a "Health" script by default).
	local regen = character:FindFirstChild("Health")
	if regen and regen:IsA("Script") then
		regen:Destroy()
	end
	addTeamVest(character, teamColor)
	CombatService.resetLoadout(player)

	humanoid.Died:Connect(function()
		RankedService.addDeath(player)
		task.delay(LOBBY_RESPAWN_DELAY, function()
			-- Only go to the lobby if this is still the same body (no new round started)
			if player.Character == character then
				spawnInLobby(player)
			end
		end)
	end)

	character:PivotTo(seat.CFrame * CFrame.new(0, 2, 0))
	seat:Sit(humanoid)
	return character
end

-- Keeps riders in their seats while driving, and moves them to the door when they hop out.
local function watchSeats(car: Model, seats: { Seat }): () -> ()
	local connections = {}
	for _, seat in seats do
		local rider: Humanoid? = seat.Occupant
		table.insert(
			connections,
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				local newRider = seat.Occupant
				if newRider then
					rider = newRider
					return
				end
				local leaving = rider
				if not leaving or leaving.Health <= 0 or not leaving.Parent then
					return
				end
				if GameState.get("Phase") == Phase.PullUp then
					-- Tried to jump out while driving: put them back.
					task.defer(function()
						if leaving.Parent and leaving.Health > 0 and seat.Occupant == nil then
							seat:Sit(leaving)
						end
					end)
				else
					-- Hopped out: place them beside the car door.
					seat.Disabled = true
					rider = nil
					local character = leaving.Parent :: Model
					local exit = CarBuilder.exitCFrame(car, seat)
					task.defer(function()
						character:PivotTo(exit)
					end)
				end
			end)
		)
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

local function ejectAll(seats: { Seat })
	for _, seat in seats do
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy() -- standing up; watchSeats moves them to the door
		end
		seat.Disabled = true
	end
end

local function runRound(roundNumber: number): string?
	clearFolder("Cars")
	clearFolder("Dummies")
	fighters = {}

	GameState.set("Round", roundNumber)
	GameState.setPhase(Phase.PullUp, "Round " .. roundNumber .. " - pulling up", Config.PULLUP_TIME)

	-- Build cars and seat everyone (all at the same time, so nobody waits on anybody).
	local cars = {}
	local pending = 0
	for _, info in Config.Teams do
		fighters[info.name] = {}
		local startCFrame = CFrame.lookAt(info.start, info.drop)
		local car, seats =
			CarBuilder.build(info.name .. "Car", info.color.Color, startCFrame, getFolder("Cars"))
		table.insert(cars, { info = info, car = car, seats = seats })

		for index, player in TeamService.getPlayers(info.name) do
			local seat = seats[index]
			if seat then
				pending += 1
				task.spawn(function()
					local ok, character = pcall(spawnIntoSeat, player, info.color.Color, seat)
					if ok and character then
						table.insert(fighters[info.name], character)
					elseif not ok then
						warn("Could not spawn " .. player.Name .. ": " .. tostring(character))
					end
					pending -= 1
				end)
			end
		end
	end
	local waited = 0
	while pending > 0 and waited < 5 do
		waited += task.wait()
	end

	-- Drive!
	local stopWatching = {}
	for _, entry in cars do
		table.insert(stopWatching, watchSeats(entry.car, entry.seats))
	end
	GameState.setPhase(Phase.PullUp, "Round " .. roundNumber .. " - pulling up", Config.PULLUP_TIME)
	for index, entry in cars do
		local dropCFrame =
			CFrame.lookAt(entry.info.drop, entry.info.drop + (entry.info.drop - entry.info.start).Unit)
		if index < #cars then
			task.spawn(CarBuilder.driveTo, entry.car, dropCFrame, Config.PULLUP_TIME)
		else
			CarBuilder.driveTo(entry.car, dropCFrame, Config.PULLUP_TIME) -- wait on the last one
		end
	end

	-- Teams with nobody on them get target dummies (for solo testing).
	for _, info in Config.Teams do
		if #fighters[info.name] == 0 and Config.SOLO_DUMMIES > 0 then
			local facing = (info.drop - info.start).Unit
			fighters[info.name] = Dummies.spawn(
				info.name,
				info.color.Color,
				info.drop,
				facing,
				Config.SOLO_DUMMIES,
				Config.MAX_HEALTH,
				getFolder("Dummies")
			)
		end
	end

	-- Arrived. Fight!
	GameState.setPhase(Phase.Live, "HOP OUT!", Config.ROUND_TIME)
	task.delay(Config.HOPOUT_WINDOW, function()
		for _, entry in cars do
			ejectAll(entry.seats)
		end
		if GameState.get("Phase") == Phase.Live then
			GameState.set("Banner", "")
		end
	end)

	local roundEnds = workspace:GetServerTimeNow() + Config.ROUND_TIME
	local blueName, redName = Config.Teams[1].name, Config.Teams[2].name
	while workspace:GetServerTimeNow() < roundEnds do
		if aliveCount(blueName) == 0 or aliveCount(redName) == 0 then
			break
		end
		task.wait(0.2)
	end
	-- Make sure the hop-out eject has happened before we stop watching the seats.
	local hopOutDone = roundEnds - Config.ROUND_TIME + Config.HOPOUT_WINDOW + 0.1
	local waitLeft = hopOutDone - workspace:GetServerTimeNow()
	if waitLeft > 0 then
		task.wait(waitLeft)
	end
	for _, stop in stopWatching do
		stop()
	end

	-- Who won?
	local blueAlive, redAlive = aliveCount(blueName), aliveCount(redName)
	if blueAlive ~= redAlive then
		return if blueAlive > redAlive then blueName else redName
	end
	local blueHealth, redHealth = totalHealth(blueName), totalHealth(redName)
	if blueHealth ~= redHealth then
		return if blueHealth > redHealth then blueName else redName
	end
	return nil -- draw
end

local function runMatch()
	matchRunning = true
	TeamService.assignAll()
	RankedService.resetMatchStats()
	local blueName, redName = Config.Teams[1].name, Config.Teams[2].name
	local scores = { [blueName] = 0, [redName] = 0 }
	GameState.set("Score" .. blueName, 0)
	GameState.set("Score" .. redName, 0)

	-- Remember who started on each team, for Elo at the end.
	local startingBlue = TeamService.getPlayers(blueName)
	local startingRed = TeamService.getPlayers(redName)

	local roundNumber = 0
	local matchWinner: string? = nil
	while not matchWinner do
		if #Players:GetPlayers() == 0 then
			break -- everyone left
		end
		roundNumber += 1
		local roundWinner = runRound(roundNumber)
		local banner
		if roundWinner then
			scores[roundWinner] += 1
			GameState.set("Score" .. roundWinner, scores[roundWinner])
			banner = string.upper(roundWinner) .. " WINS THE ROUND"
			if scores[roundWinner] >= Config.ROUNDS_TO_WIN then
				matchWinner = roundWinner
			end
		else
			banner = "DRAW - no point"
		end
		GameState.setPhase(Phase.RoundEnd, banner, Config.ROUND_END_TIME)
		task.wait(Config.ROUND_END_TIME)
	end

	-- Only players still in the game and still on their starting team count for Elo.
	local function stillOn(list: { Player }, teamName: string)
		local result = {}
		for _, player in list do
			if player.Parent and player.Team and player.Team.Name == teamName then
				table.insert(result, player)
			end
		end
		return result
	end
	local blueChange, redChange = RankedService.applyMatchResult(
		stillOn(startingBlue, blueName),
		stillOn(startingRed, redName),
		matchWinner
	)
	local banner = if matchWinner then string.upper(matchWinner) .. " WINS THE MATCH" else "MATCH OVER"
	if blueChange ~= 0 or redChange ~= 0 then
		banner ..= string.format("  (Elo: Blue %+d, Red %+d)", blueChange, redChange)
	end
	GameState.setPhase(Phase.MatchEnd, banner, Config.MATCH_END_TIME)
	clearFolder("Cars")
	clearFolder("Dummies")
	for _, player in Players:GetPlayers() do
		task.spawn(spawnInLobby, player)
	end
	task.wait(Config.MATCH_END_TIME)
	matchRunning = false
end

local function onPlayerAdded(player: Player)
	player.CameraMinZoomDistance = Config.CAMERA_DISTANCE
	player.CameraMaxZoomDistance = Config.CAMERA_DISTANCE
	if matchRunning then
		TeamService.placeLateJoiner(player)
	end
	spawnInLobby(player)
end

function RoundService.start()
	getFolder("Cars")
	getFolder("Dummies")
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	while true do
		GameState.set("ScoreBlue", 0)
		GameState.set("ScoreRed", 0)
		GameState.set("Round", 0)
		-- Wait for enough players
		while #Players:GetPlayers() < Config.MIN_PLAYERS do
			GameState.setPhase(
				Phase.Waiting,
				string.format("Waiting for players (%d/%d)", #Players:GetPlayers(), Config.MIN_PLAYERS)
			)
			task.wait(1)
		end
		GameState.setPhase(Phase.Waiting, "Match starting...", Config.INTERMISSION_TIME)
		task.wait(Config.INTERMISSION_TIME)
		if #Players:GetPlayers() >= Config.MIN_PLAYERS then
			runMatch()
		end
	end
end

return RoundService
