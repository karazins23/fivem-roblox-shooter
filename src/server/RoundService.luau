--[[
	RoundService
	The match loop. Before each match everyone votes for a gamemode in the lobby
	(LobbyService), then the match runs with that mode's rules.
	One match = rounds until a team wins Config.ROUNDS_TO_WIN.

	Each round:
	  1. Prep:     everyone spawns on foot in their team's garage next to 3 cars.
	               Press F to get in. No shooting or driving yet.
	  2. Live:     drive around the city, find the other team, hop out and fight.
	               One life each. Last team standing wins the round. If time runs out,
	               the team with more players alive (then more total health) wins.
	  3. RoundEnd: short pause, then cars and bodies are cleaned up.
	Dead players respawn in the lobby above the map and watch until the next round.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local TeamService = require(script.Parent.TeamService)
local VehicleService = require(script.Parent.VehicleService)
local CombatService = require(script.Parent.CombatService)
local RankedService = require(script.Parent.RankedService)
local Dummies = require(script.Parent.Dummies)
local LobbyService = require(script.Parent.LobbyService)
local GameModes = require(ReplicatedStorage.Shared.GameModes)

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

-- Physics groups: cars and people pass through each other (no running people over).
local function setCharacterCollisionGroup(character: Model)
	local function apply(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = Config.CollisionGroups.Characters
		end
	end
	for _, part in character:GetDescendants() do
		apply(part)
	end
	character.DescendantAdded:Connect(apply)
end

-- Spawn a player on foot for this round at `spawnCFrame`.
local function spawnForRound(player: Player, teamColor: Color3, spawnCFrame: CFrame): Model?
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
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Config.JUMP_HEIGHT
	-- Teammates' names show through walls, enemies' names don't.
	humanoid.NameOcclusion = Enum.NameOcclusion.EnemyOcclusion
	character:SetAttribute("InRound", true) -- lobby characters can't shoot or use cars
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

	character:PivotTo(spawnCFrame)
	return character
end

local function runRound(roundNumber: number): string?
	VehicleService.clearCars()
	clearFolder("Dummies")
	fighters = {}

	GameState.set("Round", roundNumber)
	GameState.setPhase(Phase.Prep, "Round " .. roundNumber .. " - get in your cars! (F)", Config.PREP_TIME)

	-- Park the cars and spawn everyone on foot in their garage (all at once).
	local pending = 0
	for _, info in Config.Teams do
		fighters[info.name] = {}
		VehicleService.spawnTeamCars(info)
		for index, player in TeamService.getPlayers(info.name) do
			-- line players up behind the cars, facing them
			local sideways = (index - (Config.TEAM_SIZE + 1) / 2) * 6
			local spawnCFrame = info.garage * CFrame.new(sideways, 3.5, 16)
			pending += 1
			task.spawn(function()
				local ok, character = pcall(spawnForRound, player, info.color.Color, spawnCFrame)
				if ok and character then
					table.insert(fighters[info.name], character)
				elseif not ok then
					warn("Could not spawn " .. player.Name .. ": " .. tostring(character))
				end
				pending -= 1
			end)
		end
	end
	local waited = 0
	while pending > 0 and waited < 5 do
		waited += task.wait()
	end

	-- Teams with nobody on them get target dummies (for solo testing).
	for _, info in Config.Teams do
		if #fighters[info.name] == 0 and Config.SOLO_DUMMIES > 0 then
			fighters[info.name] = Dummies.spawn(
				info.name,
				info.color.Color,
				info.garage,
				math.min(Config.SOLO_DUMMIES, Config.TEAM_SIZE),
				Config.MAX_HEALTH,
				getFolder("Dummies")
			)
		end
	end

	GameState.setPhase(Phase.Prep, "Round " .. roundNumber .. " - get in your cars! (F)", Config.PREP_TIME)
	task.wait(Config.PREP_TIME)

	-- Fight!
	GameState.setPhase(Phase.Live, "GO! Find them and hop out", Config.ROUND_TIME)
	task.delay(3, function()
		if GameState.get("Phase") == Phase.Live and GameState.get("Round") == roundNumber then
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

local function runMatch(mode: GameModes.Mode)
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
	local blueChange, redChange = 0, 0
	if mode.ranked then -- casual modes don't touch Elo
		blueChange, redChange = RankedService.applyMatchResult(
			stillOn(startingBlue, blueName),
			stillOn(startingRed, redName),
			matchWinner
		)
	end
	local banner = if matchWinner then string.upper(matchWinner) .. " WINS THE MATCH" else "MATCH OVER"
	if blueChange ~= 0 or redChange ~= 0 then
		banner ..= string.format("  (Elo: Blue %+d, Red %+d)", blueChange, redChange)
	end
	GameState.setPhase(Phase.MatchEnd, banner, Config.MATCH_END_TIME)
	VehicleService.clearCars()
	clearFolder("Dummies")
	for _, player in Players:GetPlayers() do
		task.spawn(spawnInLobby, player)
	end
	task.wait(Config.MATCH_END_TIME)
	matchRunning = false
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(setCharacterCollisionGroup)
	if matchRunning then
		TeamService.placeLateJoiner(player)
	end
	spawnInLobby(player)
end

function RoundService.start()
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
		-- Lobby: everyone votes for the next gamemode, then its rules go into Config.
		local mode = LobbyService.runVote()
		GameModes.apply(Config, mode)
		GameState.setPhase(Phase.Waiting, "Match starting...", Config.INTERMISSION_TIME)
		task.wait(Config.INTERMISSION_TIME)
		if #Players:GetPlayers() >= Config.MIN_PLAYERS then
			runMatch(mode)
		end
	end
end

return RoundService
