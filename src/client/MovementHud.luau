--[[
	MovementHud
	Small HUD bits for movement: the nitro meter while you drive, and a "BOOST" readout
	when your strafe boost is building. Kept separate from Hud.luau on purpose.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MovementController = require(script.Parent.MovementController)
local VehicleController = require(script.Parent.VehicleController)

local player = Players.LocalPlayer

local MovementHud = {}

function MovementHud.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MovementHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Nitro bar (bottom centre, above the car speed)
	local barBack = Instance.new("Frame")
	barBack.Name = "Nitro"
	barBack.AnchorPoint = Vector2.new(0.5, 1)
	barBack.Position = UDim2.new(0.5, 0, 1, -92)
	barBack.Size = UDim2.fromOffset(240, 10)
	barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	barBack.BackgroundTransparency = 0.3
	barBack.BorderSizePixel = 0
	barBack.Visible = false
	barBack.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = barBack
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(60, 170, 255)
	fill.BorderSizePixel = 0
	fill.Parent = barBack
	local fillCorner = corner:Clone()
	fillCorner.Parent = fill
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0, -2)
	label.Size = UDim2.fromOffset(240, 16)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = "NITRO  [Shift]"
	label.Parent = barBack

	-- Strafe boost readout (just under the crosshair)
	local boostLabel = Instance.new("TextLabel")
	boostLabel.BackgroundTransparency = 1
	boostLabel.AnchorPoint = Vector2.new(0.5, 0)
	boostLabel.Position = UDim2.new(0.5, 0, 0.5, 28)
	boostLabel.Size = UDim2.fromOffset(200, 20)
	boostLabel.Font = Enum.Font.GothamBold
	boostLabel.TextSize = 14
	boostLabel.TextColor3 = Color3.fromRGB(120, 220, 255)
	boostLabel.TextStrokeTransparency = 0.5
	boostLabel.Text = ""
	boostLabel.Parent = gui

	RunService.RenderStepped:Connect(function()
		local _, isDriver = VehicleController.getCurrentCar()
		barBack.Visible = isDriver
		if isDriver then
			fill.Size = UDim2.fromScale(VehicleController.boostMeter / 100, 1)
			fill.BackgroundColor3 = if VehicleController.boosting
				then Color3.fromRGB(255, 160, 60)
				else Color3.fromRGB(60, 170, 255)
		end
		local boost = MovementController.strafeBoost
		boostLabel.Text = if boost > 0.5 then string.format("BOOST +%d", math.floor(boost + 0.5)) else ""
	end)
end

return MovementHud
