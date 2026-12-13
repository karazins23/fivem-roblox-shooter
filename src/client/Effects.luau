--[[
	Effects
	Bullet tracers, muzzle flashes and impact puffs. These only exist on each player's own screen (made by the client),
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

-- A quick flash of light at the end of the gun.
function Effects.muzzleFlash(position: Vector3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 190, 90)
	part.Size = Vector3.new(0.7, 0.7, 0.7)
	part.Position = position
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 10
	light.Brightness = 3
	light.Parent = part
	part.Parent = folder
	task.delay(0.05, function()
		part:Destroy()
	end)
end

-- A little puff where a bullet lands.
function Effects.impact(position: Vector3, hitPerson: boolean)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.SmoothPlastic
	part.Color = if hitPerson then Color3.fromRGB(170, 20, 20) else Color3.fromRGB(150, 140, 125)
	part.Size = Vector3.new(0.5, 0.5, 0.5)
	part.Position = position
	part.Parent = folder
	local tween = TweenService:Create(
		part,
		TweenInfo.new(0.35),
		{ Transparency = 1, Size = Vector3.new(1.6, 1.6, 1.6) }
	)
	tween:Play()
	tween.Completed:Once(function()
		part:Destroy()
	end)
end

-- Everything a shot shows: flash, tracer and impact.
function Effects.shot(
	character: Model?,
	origin: Vector3,
	hitPosition: Vector3,
	hitPerson: boolean,
	didHit: boolean
)
	local muzzle = Effects.muzzlePosition(character, origin)
	Effects.muzzleFlash(muzzle)
	Effects.tracer(muzzle, hitPosition)
	if didHit then
		Effects.impact(hitPosition, hitPerson)
	end
end

return Effects
