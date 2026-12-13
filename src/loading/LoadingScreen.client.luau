--[[
	LoadingScreen
	The first thing a player sees. Roblox runs scripts in ReplicatedFirst before anything
	else loads, so this replaces Roblox's default loading screen with our own:
	a big logo, a progress bar, what's loading right now, and gameplay tips.

	When everything is loaded it fades out and the lobby menu is underneath.
	Change GAME_TITLE / GAME_SUBTITLE / TIPS below to make it your own.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GAME_TITLE = "HOPOUTS"
local GAME_SUBTITLE = "CITY  •  RANKED  •  5v5"
local ACCENT = Color3.fromRGB(255, 196, 0)
local MIN_SHOW_TIME = 3 -- seconds, so the screen doesn't just flash past
local TIPS = {
	"Press F to hop in and out of a car. It takes a second, so pick your spot.",
	"Drivers can't shoot. Passengers can shoot out the windows.",
	"Hold right-click to aim over your shoulder.",
	"One life per round. Don't peek alone.",
	"Cars break down if they take too many bullets. Shoot the car, then the crew.",
	"Hold Space while driving to pull the handbrake and slide around corners.",
	"Hold Left Shift to sprint between cover.",
	"Press M in the lobby to open the menu and vote for a gamemode.",
	"Ranked matches move your Elo. Casual ones don't.",
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Build the screen ------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100 -- above everything else
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- Everything sits in one CanvasGroup so it can fade out in one go.
local root = Instance.new("CanvasGroup")
root.Name = "Root"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = Color3.fromRGB(8, 9, 12)
root.BorderSizePixel = 0
root.Parent = gui

local backdrop = Instance.new("UIGradient")
backdrop.Rotation = 115
backdrop.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 24, 12)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(10, 11, 15)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 8, 18)),
})
backdrop.Parent = root

local function text(
	name: string,
	value: string,
	font: Enum.Font,
	size: number,
	position: UDim2,
	anchor: Vector2,
	parent: Instance
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Text = value
	label.Font = font
	label.TextSize = size
	label.TextColor3 = Color3.new(1, 1, 1)
	label.BackgroundTransparency = 1
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Position = position
	label.AnchorPoint = anchor
	label.Parent = parent
	return label
end

-- Speed lines streaking across the background, like headlights at night.
local streaks = {}
local streakLayer = Instance.new("Frame")
streakLayer.Name = "Streaks"
streakLayer.BackgroundTransparency = 1
streakLayer.Size = UDim2.fromScale(1, 1)
streakLayer.Parent = root
local rng = Random.new()
for i = 1, 18 do
	local streak = Instance.new("Frame")
	streak.BorderSizePixel = 0
	streak.BackgroundColor3 = if i % 4 == 0 then Color3.fromRGB(255, 70, 70) else ACCENT
	streak.Size = UDim2.new(rng:NextNumber(0.08, 0.3), 0, 0, rng:NextInteger(1, 2))
	streak.Position = UDim2.fromScale(rng:NextNumber(-0.3, 1), rng:NextNumber(0.05, 0.95))
	streak.BackgroundTransparency = rng:NextNumber(0.75, 0.93)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	fade.Parent = streak
	streak.Parent = streakLayer
	table.insert(streaks, { frame = streak, speed = rng:NextNumber(0.15, 0.6) })
end

-- Big logo in the middle, slightly left like a poster.
local logo = Instance.new("Frame")
logo.Name = "Logo"
logo.BackgroundTransparency = 1
logo.AnchorPoint = Vector2.new(0, 0.5)
logo.Position = UDim2.fromScale(0.08, 0.42)
logo.Size = UDim2.fromOffset(10, 10)
logo.AutomaticSize = Enum.AutomaticSize.XY
logo.Parent = root

local bar = Instance.new("Frame") -- yellow slash next to the title
bar.BackgroundColor3 = ACCENT
bar.BorderSizePixel = 0
bar.Size = UDim2.fromOffset(10, 110)
bar.Position = UDim2.fromOffset(0, 10)
bar.Rotation = 12
bar.Parent = logo

local title =
	text("Title", GAME_TITLE, Enum.Font.GothamBlack, 120, UDim2.fromOffset(36, 0), Vector2.zero, logo)
title.TextXAlignment = Enum.TextXAlignment.Left
local titleShine = Instance.new("UIGradient")
titleShine.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.5, ACCENT),
	ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
})
titleShine.Offset = Vector2.new(-1, 0)
titleShine.Parent = title

local subtitle =
	text("Subtitle", GAME_SUBTITLE, Enum.Font.GothamBold, 26, UDim2.fromOffset(42, 128), Vector2.zero, logo)
subtitle.TextColor3 = Color3.fromRGB(200, 200, 210)
subtitle.TextXAlignment = Enum.TextXAlignment.Left

-- Progress area at the bottom.
local bottom = Instance.new("Frame")
bottom.Name = "Bottom"
bottom.BackgroundTransparency = 1
bottom.AnchorPoint = Vector2.new(0.5, 1)
bottom.Position = UDim2.new(0.5, 0, 1, -60)
bottom.Size = UDim2.new(0.84, 0, 0, 90)
bottom.Parent = root

local status =
	text("Status", "CONNECTING", Enum.Font.GothamBold, 18, UDim2.fromScale(0, 0), Vector2.zero, bottom)
status.TextColor3 = ACCENT
local percent =
	text("Percent", "0%", Enum.Font.GothamBlack, 18, UDim2.fromScale(1, 0), Vector2.new(1, 0), bottom)

local track = Instance.new("Frame")
track.Name = "Track"
track.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
track.BackgroundTransparency = 0.88
track.BorderSizePixel = 0
track.Position = UDim2.fromOffset(0, 32)
track.Size = UDim2.new(1, 0, 0, 6)
track.Parent = bottom
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.BackgroundColor3 = ACCENT
fill.BorderSizePixel = 0
fill.Size = UDim2.fromScale(0, 1)
fill.Parent = track
local glow = Instance.new("UIStroke")
glow.Color = ACCENT
glow.Thickness = 2
glow.Transparency = 0.6
glow.Parent = fill

local tip = text("Tip", "", Enum.Font.Gotham, 18, UDim2.fromOffset(0, 54), Vector2.zero, bottom)
tip.TextColor3 = Color3.fromRGB(210, 210, 220)
local tipTag = text("TipTag", "TIP", Enum.Font.GothamBlack, 14, UDim2.fromOffset(0, 56), Vector2.zero, bottom)
tipTag.TextColor3 = Color3.fromRGB(8, 9, 12)
tipTag.BackgroundColor3 = ACCENT
tipTag.BackgroundTransparency = 0
local tipPad = Instance.new("UIPadding")
tipPad.PaddingLeft = UDim.new(0, 6)
tipPad.PaddingRight = UDim.new(0, 6)
tipPad.PaddingTop = UDim.new(0, 2)
tipPad.PaddingBottom = UDim.new(0, 2)
tipPad.Parent = tipTag
tip.Position = UDim2.fromOffset(46, 54)

-- Spinner in the top right corner.
local spinner = Instance.new("Frame")
spinner.Name = "Spinner"
spinner.AnchorPoint = Vector2.new(1, 0)
spinner.Position = UDim2.new(1, -60, 0, 60)
spinner.Size = UDim2.fromOffset(28, 28)
spinner.BackgroundTransparency = 1
spinner.Parent = root
local ring = Instance.new("UIStroke")
ring.Color = ACCENT
ring.Thickness = 3
ring.Parent = spinner
local ringGradient = Instance.new("UIGradient")
ringGradient.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.6, 1),
	NumberSequenceKeypoint.new(1, 1),
})
ringGradient.Parent = ring
local spinnerCorner = Instance.new("UICorner")
spinnerCorner.CornerRadius = UDim.new(1, 0)
spinnerCorner.Parent = spinner

local build = text(
	"Build",
	"PROTOTYPE BUILD",
	Enum.Font.GothamBold,
	12,
	UDim2.new(1, -60, 0, 100),
	Vector2.new(1, 0),
	root
)
build.TextTransparency = 0.5

gui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Animate ---------------------------------------------------------------------------------

local shown = 0 -- what the bar shows (eases towards `target`)
local target = 0
local startedAt = os.clock()
local animation = RunService.RenderStepped:Connect(function(dt)
	shown += (target - shown) * math.clamp(dt * 4, 0, 1)
	fill.Size = UDim2.fromScale(shown, 1)
	percent.Text = string.format("%d%%", math.floor(shown * 100 + 0.5))
	ringGradient.Rotation = (ringGradient.Rotation + dt * 360) % 360
	titleShine.Offset = Vector2.new(((os.clock() - startedAt) * 0.35 % 2) - 1, 0)
	for _, streak in streaks do
		local position = streak.frame.Position
		local x = position.X.Scale + streak.speed * dt
		if x > 1.1 then
			x = -0.35
		end
		streak.frame.Position = UDim2.fromScale(x, position.Y.Scale)
	end
end)

local tipIndex = math.random(1, #TIPS)
local function nextTip()
	tipIndex = tipIndex % #TIPS + 1
	tip.Text = TIPS[tipIndex]
end
nextTip()
local tipThread = task.spawn(function()
	while true do
		task.wait(4.5)
		nextTip()
	end
end)

-- Load ------------------------------------------------------------------------------------
-- Each step moves the bar to `upTo` once it's done. Steps that take too long give up
-- quietly (`timeout`), so a slow connection never gets stuck on the loading screen.

local function step(label: string, upTo: number, timeout: number, isDone: () -> boolean)
	status.Text = label
	local waited = 0
	local from = target
	while not isDone() and waited < timeout do
		waited += task.wait(0.1)
		-- creep forward while we wait so the bar never looks frozen
		target = from + (upTo - from) * math.min(0.9, waited / timeout)
	end
	target = upTo
end

step("CONNECTING TO SERVER", 0.25, 30, function()
	return game:IsLoaded()
end)
step("LOADING GAME FILES", 0.45, 15, function()
	return ReplicatedStorage:FindFirstChild("Shared") ~= nil
		and ReplicatedStorage:FindFirstChild("Remotes") ~= nil
end)
step("BUILDING THE CITY", 0.7, 20, function()
	return workspace:FindFirstChild("Map") ~= nil
end)
step("LOADING TEXTURES AND SOUNDS", 0.9, 12, function()
	return ContentProvider.RequestQueueSize == 0
end)
step("WARMING UP ENGINES", 1, 10, function()
	return player:GetAttribute("MenuReady") == true -- set by the lobby menu once it's built
end)

local left = MIN_SHOW_TIME - (os.clock() - startedAt)
if left > 0 then
	task.wait(left)
end
status.Text = "READY"
task.wait(0.4)

-- Fade out to the lobby menu underneath.
local fade = TweenService:Create(
	root,
	TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	{ GroupTransparency = 1 }
)
fade:Play()
fade.Completed:Wait()
animation:Disconnect()
task.cancel(tipThread)
gui:Destroy()
