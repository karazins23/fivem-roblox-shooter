--[[
	Effects
	Bullet tracers. These only exist on each player's own screen (made by the client),
	so they cost the server nothing.
]]

local TweenService = game:GetService("TweenService")

local Effects = {}

local folder = Instance.new("Folder")
folder.Name = "ClientEffects"
folder.Parent = workspace
Effects.folder = folder

-- Where a shot should visually start: the tip of the gun if there is one, else `fallback`.
function Effects.muzzlePosition(character: Model?, fallback: Vector3): Vector3
	local gun = character and character:FindFirstChild("Gun")
	if gun and gun:IsA("BasePart") then
		return (gun.CFrame * CFrame.new(0, 0, -gun.Size.Z / 2)).Position
	end
	return fallback
end

function Effects.tracer(from: Vector3, to: Vector3, color: Color3?)
	local length = (to - from).Magnitude
	if length < 0.1 then
		return
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color or Color3.fromRGB(255, 220, 120)
	part.Size = Vector3.new(0.08, 0.08, length)
	part.CFrame = CFrame.lookAt((from + to) / 2, to)
	part.Parent = folder
	local tween = TweenService:Create(part, TweenInfo.new(0.12), { Transparency = 1 })
	tween:Play()
	tween.Completed:Once(function()
		part:Destroy()
	end)
end

return Effects
