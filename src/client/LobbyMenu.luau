--[[
	LobbyMenu
	The main menu you see after the loading screen, and whenever you're in the lobby
	(press M to open or close it).

	- Pick a gamemode card to vote for it. The mode with the most votes plays next.
	  Coming-soon modes are shown greyed out.
	- Your profile in the corner: avatar, rank, Elo, kills and deaths.
	- Server status in the top right: voting timer, or the live match score.
	- PLAY closes the menu. While it's open the camera slowly circles the city.

	The menu closes by itself when you spawn into a round, and opens by itself when a new
	gamemode vote starts. It can't be opened during a round.
]]

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Elo = require(ReplicatedStorage.Shared.Elo)
local GameModes = require(ReplicatedStorage.Shared.GameModes)

local player = Players.LocalPlayer
local gameState = ReplicatedStorage:WaitForChild("GameState")
local voteRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LobbyVote") :: RemoteEvent

local LobbyMenu = {}
LobbyMenu.isOpen = false

-- Look ----------------------------------------------------------------------------------------
local ACCENT = Color3.fromRGB(255, 196, 0)
local DARK = Color3.fromRGB(10, 11, 15)
local PANEL = Color3.fromRGB(18, 20, 26)
local MUTED = Color3.fromRGB(150, 152, 165)
local CLICK_SOUND = "rbxasset://sounds/electronicpingshort.wav"

-- Camera fly-around while the menu is open (studs; the city is about 800 x 800, centred on 0,0,0).
local ORBIT_CENTER = Vector3.new(0, 25, 0)
local ORBIT_RADIUS = 340
local ORBIT_HEIGHT = 150
local ORBIT_SPEED = 0.035 -- radians per second

-- Rank badges by Elo. Purely cosmetic: shown on your profile.
local RANKS = {
	{ name = "BRONZE", minElo = -math.huge, color = Color3.fromRGB(205, 127, 50) },
	{ name = "SILVER", minElo = 950, color = Color3.fromRGB(192, 197, 206) },
	{ name = "GOLD", minElo = 1100, color = Color3.fromRGB(255, 200, 40) },
	{ name = "PLATINUM", minElo = 1250, color = Color3.fromRGB(90, 220, 210) },
	{ name = "DIAMOND", minElo = 1400, color = Color3.fromRGB(110, 160, 255) },
	{ name = "CHAMPION", minElo = 1600, color = Color3.fromRGB(255, 80, 110) },
}

local function rankFor(elo: number)
	local result = RANKS[1]
	for _, rank in RANKS do
		if elo >= rank.minElo then
			result = rank
		end
	end
	return result
end

-- State -----------------------------------------------------------------------------------------
local gui: ScreenGui
local pill: TextLabel -- small "[M] MENU" hint shown when the menu is closed in the lobby
local blur: BlurEffect
local statusTitle: TextLabel
local statusDetail: TextLabel
local onlineLabel: TextLabel
local playSub: TextLabel
local profile = {} :: { [string]: any }
local cards: { [string]: { body: TextButton, stroke: UIStroke, votes: TextLabel, chip: TextLabel } } = {}
local myVote: string? = nil
local hovered: string? = nil
local orbitAngle = 0
local clickSound: Sound

-- Small helpers ---------------------------------------------------------------------------------

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function text(props: { [string]: any }, parent: Instance): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 16,
	}
	for key, value in props do
		defaults[key] = value
	end
	return make("TextLabel", defaults, parent)
end

local function corner(radius: number, parent: Instance)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function padding(pixels: number, parent: Instance)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, pixels),
		PaddingRight = UDim.new(0, pixels),
		PaddingTop = UDim.new(0, pixels),
		PaddingBottom = UDim.new(0, pixels),
	}, parent)
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any })
	TweenService
		:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
		:Play()
end

local function playClick()
	if clickSound then
		clickSound:Play()
	end
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function inRound(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("InRound") == true
end

-- Building the menu -----------------------------------------------------------------------------

local function buildHeader(root: Frame)
	local header = make("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.04, 0.05),
		Size = UDim2.fromScale(0.5, 0.15),
	}, root)
	make("Frame", {
		Name = "Slash",
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		Rotation = 12,
		Position = UDim2.fromOffset(4, 6),
		Size = UDim2.fromOffset(7, 62),
	}, header)
	text({
		Name = "Logo",
		Text = "HOPOUTS",
		Font = Enum.Font.GothamBlack,
		TextSize = 64,
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.fromOffset(400, 70),
	}, header)
	text({
		Name = "Heading",
		Text = "SELECT GAMEMODE",
		TextColor3 = ACCENT,
		TextSize = 20,
		Position = UDim2.fromOffset(32, 74),
		Size = UDim2.fromOffset(400, 24),
	}, header)
	text({
		Name = "Hint",
		Text = "Click a mode to vote. Most votes plays next.",
		Font = Enum.Font.Gotham,
		TextColor3 = MUTED,
		TextSize = 15,
		Position = UDim2.fromOffset(32, 100),
		Size = UDim2.fromOffset(500, 20),
	}, header)
end

local function buildStatus(root: Frame)
	local panel = make("Frame", {
		Name = "Status",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(0.96, 0.05),
		Size = UDim2.fromOffset(380, 96),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
	}, root)
	corner(8, panel)
	padding(14, panel)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.88 }, panel)
	onlineLabel = text({
		Name = "Online",
		Text = "",
		TextColor3 = Color3.fromRGB(110, 230, 120),
		TextSize = 13,
		Size = UDim2.new(1, 0, 0, 16),
	}, panel)
	statusTitle = text({
		Name = "Title",
		Text = "",
		Font = Enum.Font.GothamBlack,
		TextSize = 24,
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 28),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, panel)
	statusDetail = text({
		Name = "Detail",
		Text = "",
		Font = Enum.Font.Gotham,
		TextColor3 = MUTED,
		TextSize = 14,
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, panel)
end

local function vote(modeId: string)
	if not GameModes.isPlayable(modeId) then
		return
	end
	myVote = modeId
	voteRemote:FireServer(modeId)
	playClick()
end

-- One gamemode card. `big` cards are the playable modes; small ones are coming soon.
local function buildCard(mode: GameModes.Mode, parent: Frame, order: number, big: boolean)
	local slot = make("Frame", {
		Name = mode.id,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Size = if big then UDim2.new(0.235, 0, 1, 0) else UDim2.new(0.32, 0, 1, 0),
	}, parent)

	local body = make("TextButton", {
		Name = "Body",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = if mode.comingSoon then 0.4 else 0.08,
		ClipsDescendants = true,
	}, slot)
	corner(8, body)
	local stroke = make("UIStroke", {
		Color = mode.accent,
		Thickness = 2,
		Transparency = 0.85,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, body)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 160)),
	}, body)

	-- Coloured strip along the top.
	make("Frame", {
		Name = "Accent",
		BorderSizePixel = 0,
		BackgroundColor3 = mode.accent,
		BackgroundTransparency = if mode.comingSoon then 0.6 else 0,
		Size = UDim2.new(1, 0, 0, if big then 5 else 3),
	}, body)

	-- Huge faded tag in the background ("5v5") for a poster look.
	text({
		Name = "Watermark",
		Text = mode.tag,
		Font = Enum.Font.GothamBlack,
		TextSize = if big then 120 else 60,
		TextColor3 = mode.accent,
		TextTransparency = 0.92,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 10, 1, if big then -30 else 14),
		Size = UDim2.fromScale(1.2, 0.5),
	}, body)

	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, body)
	padding(if big then 18 else 12, content)

	local badge = text({
		Name = "Tag",
		Text = mode.tag,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextColor3 = DARK,
		BackgroundColor3 = mode.accent,
		BackgroundTransparency = if mode.comingSoon then 0.5 else 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Position = UDim2.fromOffset(0, if big then 4 else 0),
	}, content)
	make("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }, badge)
	corner(4, badge)

	local votes = text({
		Name = "Votes",
		Text = "",
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, if big then 6 else 2),
		Size = UDim2.fromOffset(120, 16),
	}, content)

	text({
		Name = "ModeName",
		Text = mode.name,
		Font = Enum.Font.GothamBlack,
		TextSize = if big then 26 else 18,
		TextTransparency = if mode.comingSoon then 0.35 else 0,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, if big then 40 else 26),
		Size = UDim2.new(1, 0, 0, if big then 62 else 22),
	}, content)

	if big then
		text({
			Name = "Description",
			Text = mode.description,
			Font = Enum.Font.Gotham,
			TextSize = 15,
			TextColor3 = Color3.fromRGB(200, 202, 212),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(0, 108),
			Size = UDim2.new(1, 0, 1, -170),
		}, content)
		text({
			Name = "Rules",
			Text = GameModes.rulesText(mode),
			TextSize = 13,
			TextColor3 = mode.accent,
			TextWrapped = true,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -24),
			Size = UDim2.new(1, 0, 0, 34),
			TextYAlignment = Enum.TextYAlignment.Bottom,
		}, content)
		text({
			Name = "Ranked",
			Text = if mode.ranked then "ELO ON THE LINE" else "UNRANKED",
			TextSize = 12,
			TextColor3 = if mode.ranked then ACCENT else MUTED,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(0.6, 0, 0, 16),
		}, content)
	else
		text({
			Name = "Description",
			Text = mode.description,
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextColor3 = MUTED,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(0, 50),
			Size = UDim2.new(1, 0, 0, 16),
		}, content)
	end

	-- "YOUR VOTE" chip in the bottom right of the card you picked.
	local chip = text({
		Name = "YourVote",
		Text = "YOUR VOTE",
		Font = Enum.Font.GothamBlack,
		TextSize = 12,
		TextColor3 = DARK,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = mode.accent,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(84, 20),
		Visible = false,
	}, content)
	corner(4, chip)

	if mode.comingSoon then
		local ribbon = text({
			Name = "ComingSoon",
			Text = "COMING SOON",
			Font = Enum.Font.GothamBlack,
			TextSize = 12,
			TextColor3 = DARK,
			TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundColor3 = Color3.fromRGB(230, 230, 235),
			BackgroundTransparency = 0,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.fromOffset(100, 20),
		}, content)
		corner(4, ribbon)
		votes.Visible = false
	end

	body.MouseEnter:Connect(function()
		hovered = mode.id
		tween(body, 0.15, { Position = UDim2.fromOffset(0, if mode.comingSoon then 0 else -6) })
	end)
	body.MouseLeave:Connect(function()
		if hovered == mode.id then
			hovered = nil
		end
		tween(body, 0.15, { Position = UDim2.fromOffset(0, 0) })
	end)
	body.Activated:Connect(function()
		vote(mode.id)
	end)

	cards[mode.id] = { body = body, stroke = stroke, votes = votes, chip = chip }
end

local function buildModes(root: Frame)
	local playable = make("Frame", {
		Name = "Modes",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.04, 0.22),
		Size = UDim2.fromScale(0.92, 0.44),
	}, root)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0.02, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, playable)

	text({
		Name = "SoonHeading",
		Text = "MORE MODES",
		TextColor3 = MUTED,
		TextSize = 13,
		Position = UDim2.fromScale(0.04, 0.685),
		Size = UDim2.fromOffset(300, 16),
	}, root)
	local soon = make("Frame", {
		Name = "ComingSoon",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.04, 0.71),
		Size = UDim2.fromScale(0.92, 0.09),
	}, root)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0.02, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, soon)

	for order, mode in GameModes.list do
		if mode.comingSoon then
			buildCard(mode, soon, order, false)
		else
			buildCard(mode, playable, order, true)
		end
	end
end

local function buildProfile(root: Frame)
	local card = make("Frame", {
		Name = "Profile",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0.04, 0.95),
		Size = UDim2.fromOffset(420, 92),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
	}, root)
	corner(8, card)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.88 }, card)

	local avatar = make("ImageLabel", {
		Name = "Avatar",
		BackgroundColor3 = Color3.fromRGB(35, 38, 48),
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(68, 68),
		Image = "",
	}, card)
	corner(6, avatar)
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(
				player.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size150x150
			)
		end)
		if ok then
			avatar.Image = image
		end
	end)

	text({
		Name = "DisplayName",
		Text = player.DisplayName,
		Font = Enum.Font.GothamBlack,
		TextSize = 20,
		Position = UDim2.fromOffset(94, 12),
		Size = UDim2.fromOffset(200, 24),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	text({
		Name = "UserName",
		Text = "@" .. player.Name,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = MUTED,
		Position = UDim2.fromOffset(94, 36),
		Size = UDim2.fromOffset(200, 16),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	profile.stats = text({
		Name = "Stats",
		Text = "",
		TextSize = 14,
		Position = UDim2.fromOffset(94, 58),
		Size = UDim2.fromOffset(310, 18),
	}, card)

	profile.rank = text({
		Name = "Rank",
		Text = "",
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = DARK,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 14),
		Size = UDim2.fromOffset(100, 24),
	}, card)
	corner(4, profile.rank)
end

local function buildPlayButton(root: Frame)
	local button = make("TextButton", {
		Name = "Play",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(0.96, 0.95),
		Size = UDim2.fromOffset(320, 92),
		BackgroundColor3 = ACCENT,
	}, root)
	corner(8, button)
	text({
		Name = "Label",
		Text = "PLAY",
		Font = Enum.Font.GothamBlack,
		TextSize = 40,
		TextColor3 = DARK,
		Position = UDim2.fromOffset(24, 12),
		Size = UDim2.new(1, -48, 0, 44),
	}, button)
	playSub = text({
		Name = "Sub",
		Text = "",
		TextSize = 14,
		TextColor3 = Color3.fromRGB(60, 45, 0),
		Position = UDim2.fromOffset(24, 58),
		Size = UDim2.new(1, -48, 0, 18),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, button)
	text({
		Name = "Arrow",
		Text = ">",
		Font = Enum.Font.GothamBlack,
		TextSize = 44,
		TextColor3 = DARK,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -22, 0.5, 0),
		Size = UDim2.fromOffset(40, 44),
	}, button)

	button.MouseEnter:Connect(function()
		tween(button, 0.12, { BackgroundColor3 = Color3.fromRGB(255, 220, 80) })
	end)
	button.MouseLeave:Connect(function()
		tween(button, 0.12, { BackgroundColor3 = ACCENT })
	end)
	button.Activated:Connect(function()
		-- No vote yet? Pressing PLAY votes for the default mode.
		if not myVote then
			vote(GameModes.DEFAULT)
		else
			playClick()
		end
		LobbyMenu.close()
	end)

	text({
		Name = "Keys",
		Text = "[M] MENU      [F] CAR      [RMB] AIM      [SHIFT] SPRINT      [SPACE] HANDBRAKE",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(700, 16),
	}, root)
end

local function build()
	gui = make("ScreenGui", {
		Name = "LobbyMenu",
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		DisplayOrder = 10, -- above the HUD, below the loading screen
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, player:WaitForChild("PlayerGui"))

	local root = make("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, gui)

	-- Dark shade, heavier on the left and bottom, so text reads over the city.
	local shade = make("Frame", {
		Name = "Shade",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, root)
	make("UIGradient", {
		Rotation = 20,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.6, 0.45),
			NumberSequenceKeypoint.new(1, 0.7),
		}),
	}, shade)

	buildHeader(root)
	buildStatus(root)
	buildModes(root)
	buildProfile(root)
	buildPlayButton(root)

	pill = text({
		Name = "MenuHint",
		Text = "",
		TextSize = 14,
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.3,
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -40),
		Size = UDim2.fromOffset(0, 30),
		Visible = false,
	}, player:WaitForChild("PlayerGui"):WaitForChild("Hud", 10) or gui)
	make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, pill)
	corner(6, pill)

	blur = make("BlurEffect", { Name = "LobbyMenuBlur", Size = 0, Enabled = true }, Lighting)
	clickSound = make("Sound", { Name = "MenuClick", SoundId = CLICK_SOUND, Volume = 0.4 }, SoundService)
end

-- Live updates ----------------------------------------------------------------------------------

local function refresh()
	-- Votes per mode, counted from every player's Vote attribute.
	local counts = {}
	local total = 0
	for _, other in Players:GetPlayers() do
		local v = other:GetAttribute("Vote")
		if v then
			counts[v] = (counts[v] or 0) + 1
			total += 1
		end
	end
	local serverVote = player:GetAttribute("Vote")
	if serverVote then
		myVote = serverVote
	end

	for id, card in cards do
		local n = counts[id] or 0
		card.votes.Text = if n == 1 then "1 VOTE" else `{n} VOTES`
		card.votes.TextColor3 = if n > 0 then Color3.new(1, 1, 1) else MUTED
		local picked = myVote == id
		card.chip.Visible = picked
		card.stroke.Transparency = if picked then 0 elseif hovered == id then 0.4 else 0.85
		card.stroke.Thickness = if picked then 3 else 2
	end

	-- Server status panel.
	local phase = gameState:GetAttribute("Phase")
	local modeId = gameState:GetAttribute("Mode")
	local mode = GameModes.get(modeId)
	local endsAt = gameState:GetAttribute("PhaseEndsAt") or 0
	local remaining = endsAt - workspace:GetServerTimeNow()
	local count = #Players:GetPlayers()
	onlineLabel.Text = string.format("●  %d PLAYER%s ONLINE", count, if count == 1 then "" else "S")

	local team = player.Team
	local onTeam = team ~= nil and (team.Name == Config.Teams[1].name or team.Name == Config.Teams[2].name)
	if phase == Config.Phase.Waiting and modeId == "" then
		statusTitle.Text = "VOTING  " .. formatTime(remaining)
		statusTitle.TextColor3 = ACCENT
		statusDetail.Text = string.format("%d of %d voted", total, count)
		playSub.Text = if myVote
			then "Voted " .. (GameModes.get(myVote) :: GameModes.Mode).name
			else "Pick a mode, then play"
	elseif phase == Config.Phase.Waiting then
		statusTitle.Text = if mode then "NEXT: " .. mode.name else "WAITING FOR PLAYERS"
		statusTitle.TextColor3 = Color3.new(1, 1, 1)
		statusDetail.Text = if endsAt > 0 then "Starting in " .. formatTime(remaining) else ""
		playSub.Text = "Match starting soon"
	else
		local blue = gameState:GetAttribute("ScoreBlue") or 0
		local red = gameState:GetAttribute("ScoreRed") or 0
		statusTitle.Text = string.format("LIVE  BLUE %d - %d RED", blue, red)
		statusTitle.TextColor3 = Color3.fromRGB(255, 90, 90)
		statusDetail.Text = string.format(
			"%s  •  round %d  •  %s left",
			if mode then mode.name else "MATCH",
			gameState:GetAttribute("Round") or 0,
			formatTime(remaining)
		)
		playSub.Text = if onTeam
			then "You're on " .. team.Name .. ", joining next round"
			else "Match full, watch from the lobby"
	end

	-- Profile.
	local leaderstats = player:FindFirstChild("leaderstats")
	local function stat(name: string): number
		local value = leaderstats and leaderstats:FindFirstChild(name)
		return if value and value:IsA("IntValue") then value.Value else 0
	end
	local elo = if leaderstats and leaderstats:FindFirstChild("Elo") then stat("Elo") else Elo.STARTING_RATING
	local rank = rankFor(elo)
	profile.rank.Text = rank.name
	profile.rank.BackgroundColor3 = rank.color
	profile.stats.Text = string.format("ELO %d      K %d      D %d", elo, stat("Kills"), stat("Deaths"))

	-- "[M] MENU" hint while you're in the lobby with the menu closed.
	pill.Visible = not LobbyMenu.isOpen and not inRound()
	pill.Text = if myVote
		then "[M] MENU    •    VOTED " .. (GameModes.get(myVote) :: GameModes.Mode).name
		else "[M] OPEN MENU AND VOTE"
end

-- Opening and closing ---------------------------------------------------------------------------

local BLOCKED_KEYS = {
	Enum.KeyCode.W,
	Enum.KeyCode.A,
	Enum.KeyCode.S,
	Enum.KeyCode.D,
	Enum.KeyCode.Space,
	Enum.KeyCode.F,
	Enum.KeyCode.R,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
}

local function setHudVisible(visible: boolean)
	local hud = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Hud")
	if hud and hud:IsA("ScreenGui") then
		hud.Enabled = visible
	end
end

function LobbyMenu.open()
	if LobbyMenu.isOpen or inRound() then
		return
	end
	LobbyMenu.isOpen = true
	gui.Enabled = true
	setHudVisible(false)
	tween(blur, 0.4, { Size = 6 })
	-- Don't walk around behind the menu.
	ContextActionService:BindActionAtPriority("LobbyMenuBlock", function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(BLOCKED_KEYS))
	refresh()
end

function LobbyMenu.close()
	if not LobbyMenu.isOpen then
		return
	end
	LobbyMenu.isOpen = false
	gui.Enabled = false
	setHudVisible(true)
	tween(blur, 0.3, { Size = 0 })
	ContextActionService:UnbindAction("LobbyMenuBlock")
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	refresh()
end

function LobbyMenu.toggle()
	if LobbyMenu.isOpen then
		LobbyMenu.close()
	else
		LobbyMenu.open()
	end
end

-- Runs after the normal camera script every frame, so while the menu is open it wins:
-- free mouse cursor, and a slow fly-around of the city.
local function onRender(dt: number)
	if not LobbyMenu.isOpen then
		return
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	orbitAngle += dt * ORBIT_SPEED
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local position = ORBIT_CENTER
		+ Vector3.new(math.cos(orbitAngle) * ORBIT_RADIUS, ORBIT_HEIGHT, math.sin(orbitAngle) * ORBIT_RADIUS)
	camera.CFrame = CFrame.lookAt(position, ORBIT_CENTER)
	camera.FieldOfView = 60
end

local function watchCharacter(character: Model)
	local function check()
		if character:GetAttribute("InRound") then
			LobbyMenu.close() -- you just spawned into a round
		end
	end
	character:GetAttributeChangedSignal("InRound"):Connect(check)
	check()
end

function LobbyMenu.init()
	build()

	RunService:BindToRenderStep("LobbyMenuCamera", Enum.RenderPriority.Last.Value, onRender)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			LobbyMenu.toggle()
		end
	end)

	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end

	-- A new vote started (the server clears Mode): pop the menu open for everyone in the lobby.
	gameState:GetAttributeChangedSignal("Mode"):Connect(function()
		if gameState:GetAttribute("Mode") == "" then
			LobbyMenu.open()
		end
	end)

	task.spawn(function()
		while true do
			refresh()
			task.wait(0.25)
		end
	end)

	LobbyMenu.open()
	player:SetAttribute("MenuReady", true) -- lets the loading screen finish
end

return LobbyMenu
