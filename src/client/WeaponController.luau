--[[
	WeaponController
	Shooting on the client.

	Controls: Left mouse = shoot, Right mouse = aim, R = reload, 1 = Rifle, 2 = Pistol.
	You can shoot on foot, or as a passenger in a car (not while driving).
	Hip fire (not aiming) is less accurate, and holding the trigger "blooms" the spread.

	How a shot works (over-the-shoulder aiming):
	  1. Cast a ray from the camera through the crosshair to find what you are aiming at.
	  2. Cast the real bullet from your head towards that point (plus a bit of random spread).
	     If a wall is between your head and the target, the wall gets hit, which is correct.
	  3. Draw a tracer right away (feels instant), then tell the server. The server
	     checks the shot and decides if it really did damage (see CombatService).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponsModule = require(ReplicatedStorage.Shared.Weapons)
local CameraController = require(script.Parent.CameraController)
local Effects = require(script.Parent.Effects)
local Hud = require(script.Parent.Hud)

local Weapons = WeaponsModule.List
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local gameState = ReplicatedStorage:WaitForChild("GameState")
local player = Players.LocalPlayer
local random = Random.new()

local WeaponController = {}

local equipped = WeaponsModule.Default
local mag = 0
local reserve = 0
local reloading = false
local triggerHeld = false
local nextFireTime = 0
local bloom = 0 -- extra spread from firing continuously

local function updateHud()
	Hud.setAmmo(equipped, mag, reserve, reloading)
end

local function getAliveCharacter(): (Model?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 then
		return character, humanoid
	end
	return nil, nil
end

local function canShoot(): boolean
	local character, humanoid = getAliveCharacter()
	if not character or not humanoid then
		return false
	end
	local seat = humanoid.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		return false -- drivers can't shoot
	end
	if not character:GetAttribute("InRound") or gameState:GetAttribute("Phase") ~= Config.Phase.Live then
		return false
	end
	if (character:GetAttribute("BusyUntil") or 0) > workspace:GetServerTimeNow() then
		return false -- getting in or out of a car
	end
	return CameraController.active and not reloading
end

local function requestReload()
	local weapon = Weapons[equipped]
	if reloading or mag >= weapon.magSize or reserve <= 0 then
		return
	end
	Remotes.Reload:FireServer()
end

-- Pick a random direction inside a cone around `direction`.
local function applySpread(direction: Vector3, degrees: number): Vector3
	local angle = math.rad(degrees) * math.sqrt(random:NextNumber())
	local roll = random:NextNumber() * math.pi * 2
	local cframe = CFrame.lookAt(Vector3.zero, direction)
		* CFrame.Angles(0, 0, roll)
		* CFrame.Angles(angle, 0, 0)
	return cframe.LookVector
end

local function fire()
	local character = getAliveCharacter()
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not character or not head then
		return
	end
	local weapon = Weapons[equipped]
	if mag <= 0 then
		requestReload()
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = { character, Effects.folder }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat and seat.Parent then
		table.insert(ignore, seat.Parent) -- don't shoot your own car
	end
	params.FilterDescendantsInstances = ignore

	-- 1. What is under the crosshair?
	local camera = workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local screenRay = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	local aimResult = workspace:Raycast(screenRay.Origin, screenRay.Direction * 1000, params)
	local aimPoint = if aimResult then aimResult.Position else screenRay.Origin + screenRay.Direction * 1000

	-- 2. The real bullet, from the head towards the aim point.
	local origin = head.Position
	local baseSpread = if CameraController.aiming then weapon.aimSpread else weapon.spread
	local direction = applySpread((aimPoint - origin).Unit, baseSpread + bloom)
	local result = workspace:Raycast(origin, direction * weapon.range, params)
	local hitPosition = if result then result.Position else origin + direction * weapon.range
	local hitModel = result and result.Instance:FindFirstAncestorOfClass("Model")
	local hitPerson = hitModel ~= nil and hitModel:FindFirstChildOfClass("Humanoid") ~= nil

	-- 3. Show it, then tell the server.
	mag -= 1
	nextFireTime = os.clock() + weapon.fireInterval
	bloom = math.min(bloom + weapon.bloom, weapon.maxBloom)
	if not CameraController.aiming then
		CameraController.faceCamera(0.6) -- hip fire: turn towards the crosshair
	end
	Effects.shot(character, origin, hitPosition, hitPerson, result ~= nil)
	local kick = if CameraController.aiming then weapon.recoil * 0.6 else weapon.recoil
	CameraController.recoil(kick, random:NextNumber(-0.3, 0.3) * kick)
	updateHud()

	Remotes.Fire:FireServer(equipped, origin, direction, result and result.Instance, result and hitPosition)
end

local function equip(weaponName: string)
	if weaponName == equipped or not Weapons[weaponName] then
		return
	end
	equipped = weaponName
	reloading = false
	Remotes.Equip:FireServer(weaponName)
end

function WeaponController.init()
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = true
			-- Semi-auto guns fire once per click
			if not Weapons[equipped].automatic and canShoot() and os.clock() >= nextFireTime then
				fire()
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			requestReload()
		else
			for _, name in WeaponsModule.Order do
				if input.KeyCode == Weapons[name].key then
					equip(name)
				end
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = false
		end
	end)

	-- Automatic guns keep firing while the button is held.
	RunService.Heartbeat:Connect(function(dt)
		-- spread recovers when you stop shooting
		if os.clock() > nextFireTime + 0.05 then
			bloom = math.max(0, bloom - dt * 6)
		end
		if triggerHeld and Weapons[equipped].automatic and os.clock() >= nextFireTime and canShoot() then
			fire()
		end
	end)

	-- The server is the source of truth for ammo.
	Remotes.AmmoUpdate.OnClientEvent:Connect(function(weaponName, newMag, newReserve, isReloading)
		equipped = weaponName
		mag = newMag
		reserve = newReserve
		reloading = isReloading
		updateHud()
	end)

	Remotes.HitConfirm.OnClientEvent:Connect(function(headshot, killed)
		Hud.hitmarker(headshot, killed)
	end)

	Remotes.ShotFx.OnClientEvent:Connect(function(shooterCharacter, origin, endPoint, didHit)
		Effects.shot(shooterCharacter, origin, endPoint, false, didHit)
	end)

	Remotes.KillFeed.OnClientEvent:Connect(function(killer, victim, weaponName, headshot)
		Hud.killFeed(killer, victim, weaponName, headshot)
	end)

	updateHud()
end

return WeaponController
