--[[
	Hud
	All on-screen UI, built in code: score and timer at the top, a banner for round
	messages, the crosshair, a hitmarker, ammo, health, a kill feed, car speed and
	damage, the "F Enter car" prompt, and markers over your teammates.
	The top part reads the match state from ReplicatedStorage.GameState attributes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CameraController = require(script.Parent.CameraController)
local VehicleController = require(script.Parent.VehicleController)

local player = Players.LocalPlayer
local gameState = ReplicatedStorage:WaitForChild("GameState")

local Hud = {}

local gui: ScreenGui
local scoreLabel: TextLabel
local timerLabel: TextLabel
local bannerLabel: TextLabel
local teamLabel: TextLabel
local ammoLabel: TextLabel
local weaponLabel: TextLabel
local healthLabel: TextLabel
local hitmarker: TextLabel
local feed: Frame
local promptLabel: TextLabel
local carLabel: TextLabel
local crosshairLines: { Frame } = {}
local hitmarkerToken = 0

local function label(
	name: string,
	size: UDim2,
	position: UDim2,
	anchor: Vector2,
	textSize: number,
	parent: Instance
): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.Size = size
	text.Position = position
	text.AnchorPoint = anchor
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = textSize
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.4
	text.Text = ""
	text.Parent = parent
	return text
end

local function buildCrosshair(parent: Instance)
	local center = Instance.new("Frame")
	center.Name = "Crosshair"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.fromOffset(1, 1)
	center.BackgroundTransparency = 1
	center.Parent = parent
	-- four small lines with a gap in the middle
	for _, spec in { { 0, -9, 2, 6 }, { 0, 9, 2, 6 }, { -9, 0, 6, 2 }, { 9, 0, 6, 2 } } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromOffset(spec[1], spec[2])
		line.Size = UDim2.fromOffset(spec[3], spec[4])
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BorderSizePixel = 0
		line.Parent = center
		table.insert(crosshairLines, line)
	end
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(2, 2)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	dot.Parent = center
end

local function refreshTop()
	local blue = gameState:GetAttribute("ScoreBlue") or 0
	local red = gameState:GetAttribute("ScoreRed") or 0
	local round = gameState:GetAttribute("Round") or 0
	scoreLabel.Text = string.format("BLUE  %d  -  %d  RED", blue, red)
	if round > 0 then
		local roundsToWin = gameState:GetAttribute("RoundsToWin") or Config.ROUNDS_TO_WIN
		scoreLabel.Text ..= string.format("    (round %d, first to %d)", round, roundsToWin)
	end
	bannerLabel.Text = gameState:GetAttribute("Banner") or ""
end

function Hud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- so the crosshair is the exact centre of the screen
	gui.Parent = player:WaitForChild("PlayerGui")

	scoreLabel =
		label("Score", UDim2.fromOffset(600, 36), UDim2.new(0.5, 0, 0, 44), Vector2.new(0.5, 0), 26, gui)
	timerLabel =
		label("Timer", UDim2.fromOffset(200, 30), UDim2.new(0.5, 0, 0, 80), Vector2.new(0.5, 0), 24, gui)
	bannerLabel =
		label("Banner", UDim2.fromOffset(900, 50), UDim2.fromScale(0.5, 0.28), Vector2.new(0.5, 0.5), 38, gui)
	teamLabel = label("Team", UDim2.fromOffset(300, 24), UDim2.fromOffset(20, 44), Vector2.zero, 20, gui)
	teamLabel.TextXAlignment = Enum.TextXAlignment.Left

	ammoLabel =
		label("Ammo", UDim2.fromOffset(240, 40), UDim2.new(1, -30, 1, -60), Vector2.new(1, 1), 36, gui)
	ammoLabel.TextXAlignment = Enum.TextXAlignment.Right
	weaponLabel =
		label("Weapon", UDim2.fromOffset(240, 24), UDim2.new(1, -30, 1, -30), Vector2.new(1, 1), 18, gui)
	weaponLabel.TextXAlignment = Enum.TextXAlignment.Right
	healthLabel =
		label("Health", UDim2.fromOffset(240, 40), UDim2.new(0, 30, 1, -40), Vector2.new(0, 1), 36, gui)
	healthLabel.TextXAlignment = Enum.TextXAlignment.Left

	local help =
		label("Help", UDim2.fromOffset(700, 20), UDim2.new(0.5, 0, 1, -12), Vector2.new(0.5, 1), 14, gui)
	help.Text =
		"LMB shoot   RMB aim   Shift sprint   R reload   1 Rifle   2 Pistol   F car in/out   Space handbrake   hold Alt: mouse"
	help.TextTransparency = 0.3

	buildCrosshair(gui)
	hitmarker = label(
		"Hitmarker",
		UDim2.fromOffset(40, 40),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		30,
		gui
	)
	hitmarker.Text = "X"
	hitmarker.Visible = false

	promptLabel =
		label("Prompt", UDim2.fromOffset(400, 30), UDim2.fromScale(0.5, 0.68), Vector2.new(0.5, 0.5), 22, gui)
	carLabel =
		label("Car", UDim2.fromOffset(400, 34), UDim2.new(0.5, 0, 1, -50), Vector2.new(0.5, 1), 26, gui)

	feed = Instance.new("Frame")
	feed.Name = "KillFeed"
	feed.BackgroundTransparency = 1
	feed.AnchorPoint = Vector2.new(1, 0)
	feed.Position = UDim2.new(1, -20, 0, 44)
	feed.Size = UDim2.fromOffset(380, 200)
	feed.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Parent = feed

	gameState.AttributeChanged:Connect(refreshTop)
	refreshTop()

	-- Things that change every frame: timer, health, team.
	RunService.RenderStepped:Connect(function()
		local endsAt = gameState:GetAttribute("PhaseEndsAt") or 0
		local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
		timerLabel.Text = if endsAt > 0
			then string.format("%d:%02d", remaining // 60, math.floor(remaining % 60))
			else ""

		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local inRound = character ~= nil and character:GetAttribute("InRound") == true
		healthLabel.Text = if humanoid and inRound
			then string.format("HP %d", math.ceil(humanoid.Health))
			else ""

		local team = player.Team
		teamLabel.Text = if team then "Team: " .. team.Name else ""
		teamLabel.TextColor3 = if team then team.TeamColor.Color else Color3.new(1, 1, 1)
		ammoLabel.Visible = inRound
		weaponLabel.Visible = inRound

		-- Full crosshair only while aiming; a dot otherwise.
		for _, line in crosshairLines do
			line.Visible = CameraController.aiming
		end

		-- Car speed and damage, or the "get in" prompt.
		local car, isDriver = VehicleController.getCurrentCar()
		local busy = character ~= nil
			and (character:GetAttribute("BusyUntil") or 0) > workspace:GetServerTimeNow()
		if busy then
			carLabel.Text = ""
			promptLabel.Text = "" -- climbing in or out
		elseif car and car.PrimaryPart then
			local speed = car.PrimaryPart.AssemblyLinearVelocity.Magnitude -- studs/s is about km/h
			local health = (car:GetAttribute("Health") or 0) / Config.Car.maxHealth
			local status = if car:GetAttribute("Broken")
				then "BROKEN DOWN"
				else string.format("CAR %d%%", math.ceil(health * 100))
			local gear = if isDriver then string.format("    GEAR %d", VehicleController.getGear(car)) else ""
			carLabel.Text = string.format("%d KM/H%s    %s", math.floor(speed), gear, status)
			promptLabel.Text = if isDriver
				then "[F] Get out    [Space] Handbrake"
				else "[F] Get out    You can shoot from here"
		else
			carLabel.Text = ""
			local nearby = humanoid and humanoid.Health > 0 and VehicleController.getNearbyCar()
			promptLabel.Text = if nearby then "[F] Get in" else ""
		end
	end)

	-- Markers over teammates, so you can find each other on a big map.
	task.spawn(function()
		while true do
			for _, other in Players:GetPlayers() do
				local otherCharacter = other.Character
				local head = otherCharacter and otherCharacter:FindFirstChild("Head")
				if
					other ~= player
					and head
					and not head:FindFirstChild("TeamMarker")
					and other.Team == player.Team
					and otherCharacter:GetAttribute("InRound")
				then
					local marker = Instance.new("BillboardGui")
					marker.Name = "TeamMarker"
					marker.AlwaysOnTop = true
					marker.Size = UDim2.fromOffset(12, 12)
					marker.StudsOffset = Vector3.new(0, 2.5, 0)
					marker.LightInfluence = 0
					local dot = Instance.new("Frame")
					dot.Size = UDim2.fromScale(1, 1)
					dot.BackgroundColor3 = if other.Team
						then other.Team.TeamColor.Color
						else Color3.new(1, 1, 1)
					dot.BorderSizePixel = 0
					local corner = Instance.new("UICorner")
					corner.CornerRadius = UDim.new(1, 0)
					corner.Parent = dot
					dot.Parent = marker
					marker.Parent = head
				end
			end
			task.wait(0.5)
		end
	end)
end

function Hud.setAmmo(weaponName: string, mag: number, reserve: number, reloading: boolean)
	if not ammoLabel then
		return
	end
	ammoLabel.Text = if reloading then "RELOADING" else string.format("%d / %d", mag, reserve)
	weaponLabel.Text = weaponName
end

-- Flash the X in the middle of the screen: white = hit, yellow = headshot, red = kill.
function Hud.hitmarker(headshot: boolean, killed: boolean)
	hitmarkerToken += 1
	local token = hitmarkerToken
	hitmarker.TextColor3 = if killed
		then Color3.fromRGB(255, 60, 60)
		elseif headshot then Color3.fromRGB(255, 220, 60)
		else Color3.new(1, 1, 1)
	hitmarker.Visible = true
	task.delay(0.15, function()
		if hitmarkerToken == token then
			hitmarker.Visible = false
		end
	end)
end

local feedOrder = 0
function Hud.killFeed(killer: string, victim: string, weaponName: string, headshot: boolean)
	feedOrder += 1
	local entry = label("Entry", UDim2.fromOffset(380, 24), UDim2.new(), Vector2.zero, 18, feed)
	entry.LayoutOrder = feedOrder
	entry.TextXAlignment = Enum.TextXAlignment.Right
	entry.Text = string.format("%s  [%s%s]  %s", killer, weaponName, if headshot then " HS" else "", victim)
	task.delay(6, function()
		entry:Destroy()
	end)
end

return Hud
