--[[
	WheelAnimator
	Spins every car's wheels to match its speed and turns the front wheels when the
	driver steers. Pure decoration, done on each player's own computer.
]]

local RunService = game:GetService("RunService")

local WheelAnimator = {}

local WHEEL_RADIUS = 1.3
local MAX_STEER_ANGLE = math.rad(28)

local spin: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any

function WheelAnimator.init()
	RunService.RenderStepped:Connect(function(dt)
		local cars = workspace:FindFirstChild("Cars")
		if not cars then
			return
		end
		for _, car in cars:GetChildren() do
			local chassis = car:IsA("Model") and car.PrimaryPart
			if chassis then
				local forwardSpeed = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
				local driverSeat = car:FindFirstChild("Driver")
				local steer = if driverSeat and driverSeat:IsA("VehicleSeat")
					then driverSeat.SteerFloat
					else 0
				for _, tyre in car:GetChildren() do
					if tyre.Name == "Tyre" and tyre:IsA("BasePart") then
						local axle = tyre:FindFirstChild("Axle")
						local base = tyre:GetAttribute("BaseOffset")
						if axle and axle:IsA("Weld") and typeof(base) == "Vector3" then
							local angle = (spin[tyre] or 0) - forwardSpeed / WHEEL_RADIUS * dt
							spin[tyre] = angle % (math.pi * 2)
							local steerAngle = if tyre:GetAttribute("Front")
								then -steer * MAX_STEER_ANGLE
								else 0
							axle.C0 = CFrame.new(base)
								* CFrame.Angles(0, steerAngle, 0)
								* CFrame.Angles(angle, 0, 0)
						end
					end
				end
			end
		end
	end)
end

return WheelAnimator
