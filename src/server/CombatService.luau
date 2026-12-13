--[[
	CombatService
	Handles guns on the server. The server is the boss ("server authoritative"):

	1. The client says "I fired this gun from here, in this direction, and I think I hit this part".
	2. The server checks the claim: are you alive, not driving, is the round live, do you have ammo,
	   are you shooting too fast, did the shot really start at your head, does the
	   direction point at the hit, is there a wall in the way, is it in range.
	3. Only if every check passes does the server deal damage.

	A cheater can still lie about aim (that's what anti-aim-bot work is for later),
	but they can't shoot through walls, shoot faster, have infinite ammo, or hit
	someone across the map from where they really are.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponsModule = require(ReplicatedStorage.Shared.Weapons)
local GameState = require(script.Parent.GameState)
local GunModels = require(script.Parent.GunModels)
local RankedService = require(script.Parent.RankedService)
local VehicleService = require(script.Parent.VehicleService)

local Weapons = WeaponsModule.List
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

-- How forgiving the checks are. Players lag, so things are never exact.
local MAX_ORIGIN_DISTANCE = 10 -- shot origin must be this close to your head (studs)
local MAX_TARGET_DRIFT = 8 -- hit point must be this close to where the server sees the target
local MIN_DIRECTION_DOT = 0.97 -- the hit must be roughly along the direction you fired
local FIRE_RATE_TOLERANCE = 0.75 -- allow shots a bit faster than the real rate (network bunching)
local LAG_SECONDS = 0.3 -- extra room for fast-moving shooters/targets: speed * this many seconds

local CombatService = {}

type Loadout = {
	equipped: string,
	ammo: { [string]: { mag: number, reserve: number } },
	lastFire: number,
	reloadToken: number,
	reloading: boolean,
}

local loadouts: { [Player]: Loadout } = {}

local function sendAmmo(player: Player)
	local loadout = loadouts[player]
	if not loadout then
		return
	end
	local ammo = loadout.ammo[loadout.equipped]
	Remotes.AmmoUpdate:FireClient(player, loadout.equipped, ammo.mag, ammo.reserve, loadout.reloading)
end

local function getAliveHumanoid(model: Instance?): Humanoid?
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return humanoid
	end
	return nil
end

-- Team name for a character (players) or a dummy (uses the "Team" attribute).
local function teamOf(model: Model): string?
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		return player.Team and player.Team.Name
	end
	return model:GetAttribute("Team")
end

-- Puts a simple block "gun" in the character's right hand so you can see what they hold.
local function attachGunModel(character: Model, weaponName: string)
	local old = character:FindFirstChild("Gun")
	if old then
		old:Destroy()
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local weapon = Weapons[weaponName]
	local gun = Instance.new("Part")
	gun.Name = "Gun"
	gun.Size = weapon.gunSize
	gun.Color = Color3.fromRGB(25, 25, 25)
	gun.Material = Enum.Material.Metal
	gun.CanCollide = false
	gun.CanQuery = false -- bullets ignore the gun itself
	gun.CanTouch = false
	gun.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = gun
	weld.C0 = CFrame.new(0, -hand.Size.Y / 2, -weapon.gunSize.Z / 2 + 0.3)
	weld.Parent = gun
	gun.Parent = character
	-- a real 3D gun from assets/Models/Weapons, if there is one (the block gun turns invisible)
	GunModels.attach(character, hand, gun, weld, weaponName)
end

-- Give the player full ammo and their default gun. Called when they spawn each round.
function CombatService.resetLoadout(player: Player)
	local ammo = {}
	for name, weapon in Weapons do
		ammo[name] = { mag = weapon.magSize, reserve = weapon.reserveAmmo }
	end
	loadouts[player] = {
		equipped = WeaponsModule.Default,
		ammo = ammo,
		lastFire = 0,
		reloadToken = 0,
		reloading = false,
	}
	if player.Character then
		attachGunModel(player.Character, WeaponsModule.Default)
	end
	sendAmmo(player)
end

local function onEquip(player: Player, weaponName: unknown)
	local loadout = loadouts[player]
	if not loadout or typeof(weaponName) ~= "string" or not Weapons[weaponName] then
		return
	end
	loadout.equipped = weaponName
	loadout.reloading = false
	loadout.reloadToken += 1 -- cancels any reload in progress
	if player.Character then
		attachGunModel(player.Character, weaponName)
	end
	sendAmmo(player)
end

local function onReload(player: Player)
	local loadout = loadouts[player]
	if not loadout or loadout.reloading then
		return
	end
	local weapon = Weapons[loadout.equipped]
	local ammo = loadout.ammo[loadout.equipped]
	if ammo.mag >= weapon.magSize or ammo.reserve <= 0 then
		return
	end
	loadout.reloading = true
	loadout.reloadToken += 1
	local token = loadout.reloadToken
	sendAmmo(player)
	task.delay(weapon.reloadTime, function()
		if loadouts[player] ~= loadout or loadout.reloadToken ~= token then
			return -- switched weapon, died, or a new round started
		end
		local needed = weapon.magSize - ammo.mag
		local taken = math.min(needed, ammo.reserve)
		ammo.mag += taken
		ammo.reserve -= taken
		loadout.reloading = false
		sendAmmo(player)
	end)
end

-- Is there map geometry (walls, cover, cars) between two points?
-- `ignoreCars` are cars that don't count (the one you sit in, the one you shot at).
local function isBlocked(from: Vector3, to: Vector3, ignoreCars: { Model }): boolean
	local include = {}
	for _, name in { "Map", "Baseplate" } do
		local thing = workspace:FindFirstChild(name)
		if thing then
			table.insert(include, thing)
		end
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, car in cars:GetChildren() do
			if not table.find(ignoreCars, car) then
				table.insert(include, car)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	local offset = to - from
	local result = workspace:Raycast(from, offset * 0.98, params) -- stop just short of the target's surface
	return result ~= nil
end

local function onFire(
	player: Player,
	weaponName: unknown,
	origin: unknown,
	direction: unknown,
	hitPart: unknown,
	hitPosition: unknown
)
	-- 1. Check the message itself is well-formed (never trust what the client sends).
	if typeof(weaponName) ~= "string" or typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	if direction.Magnitude < 0.5 or direction.Magnitude ~= direction.Magnitude then -- also catches NaN
		return
	end
	direction = direction.Unit

	-- 2. Can this player shoot right now?
	if GameState.get("Phase") ~= Config.Phase.Live then
		return
	end
	local loadout = loadouts[player]
	local character = player.Character
	local humanoid = getAliveHumanoid(character)
	if not loadout or not humanoid then
		return
	end
	-- Passengers can shoot out of cars, drivers can't.
	local seat = humanoid.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		return
	end
	local shooterCar = VehicleService.getCarFromPart(seat)
	if not character:GetAttribute("InRound") then
		return -- spectators in the lobby can't shoot
	end
	if (character:GetAttribute("BusyUntil") or 0) > workspace:GetServerTimeNow() then
		return -- getting in or out of a car
	end
	if weaponName ~= loadout.equipped or loadout.reloading then
		return
	end
	local weapon = Weapons[weaponName]
	local ammo = loadout.ammo[weaponName]
	local now = os.clock()
	if now - loadout.lastFire < weapon.fireInterval * FIRE_RATE_TOLERANCE then
		return
	end
	if ammo.mag <= 0 then
		return
	end

	-- 3. Did the shot start at their head?
	local head = character:FindFirstChild("Head") :: BasePart?
	-- (People in fast cars move a lot between their screen and the server, so allow more.)
	local originAllowance = MAX_ORIGIN_DISTANCE
	if seat then
		originAllowance += seat.AssemblyLinearVelocity.Magnitude * LAG_SECONDS
	end
	if not head or (head.Position - origin).Magnitude > originAllowance then
		return
	end

	-- The shot counts (it uses a bullet) even if it misses.
	-- (The client counts its own ammo while shooting; the server only sends ammo
	-- on reload, weapon switch and respawn, so the number doesn't flicker.)
	loadout.lastFire = now
	ammo.mag -= 1

	-- Show the tracer to everyone else (the shooter already drew their own).
	local endPoint = if typeof(hitPosition) == "Vector3"
		then hitPosition
		else origin + direction * weapon.range
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.ShotFx:FireClient(other, character, origin, endPoint, typeof(hitPosition) == "Vector3")
		end
	end

	-- 4. Validate the hit, if they claim one.
	if typeof(hitPart) ~= "Instance" or not hitPart:IsA("BasePart") or typeof(hitPosition) ~= "Vector3" then
		return
	end
	local toHit = hitPosition - origin
	if toHit.Magnitude > weapon.range + 5 then
		return
	end
	if toHit.Magnitude > 1 and direction:Dot(toHit.Unit) < MIN_DIRECTION_DOT then
		return
	end
	local drift = MAX_TARGET_DRIFT + hitPart.AssemblyLinearVelocity.Magnitude * LAG_SECONDS
	if (hitPart.Position - hitPosition).Magnitude > hitPart.Size.Magnitude / 2 + drift then
		return
	end
	local ignoreCars = {}
	if shooterCar then
		table.insert(ignoreCars, shooterCar)
	end

	-- 4a. Shot a car?
	local hitCar = VehicleService.getCarFromPart(hitPart)
	if hitCar and hitCar ~= shooterCar and not hitPart:IsA("Seat") and not hitPart:IsA("VehicleSeat") then
		table.insert(ignoreCars, hitCar)
		if not isBlocked(origin, hitPosition, ignoreCars) then
			local broke = VehicleService.damageCar(hitCar, weapon.damage * Config.Car.bulletDamageMultiplier)
			Remotes.HitConfirm:FireClient(player, false, broke)
		end
		return
	end

	-- 4b. Shot a person?
	local targetModel = hitPart:FindFirstAncestorOfClass("Model")
	local targetHumanoid = getAliveHumanoid(targetModel)
	if not targetModel or not targetHumanoid or targetModel == character then
		return
	end
	if teamOf(targetModel) == (player.Team and player.Team.Name) then
		return -- no friendly fire
	end
	-- A target sitting in a car: that car shouldn't block the shot at them.
	local targetSeat = targetHumanoid.SeatPart
	local targetCar = VehicleService.getCarFromPart(targetSeat)
	if targetCar then
		table.insert(ignoreCars, targetCar)
	end
	if isBlocked(origin, hitPosition, ignoreCars) then
		return
	end

	-- 5. Deal damage.
	local headshot = hitPart.Name == "Head"
	local damage = weapon.damage * (if headshot then weapon.headshotMultiplier else 1)
	targetHumanoid:TakeDamage(damage)
	local killed = targetHumanoid.Health <= 0

	Remotes.HitConfirm:FireClient(player, headshot, killed)
	if killed then
		RankedService.addKill(player)
		Remotes.KillFeed:FireAllClients(player.Name, targetModel.Name, weaponName, headshot)
	end
end

function CombatService.init()
	Remotes.Fire.OnServerEvent:Connect(onFire)
	Remotes.Reload.OnServerEvent:Connect(onReload)
	Remotes.Equip.OnServerEvent:Connect(onEquip)
	Players.PlayerRemoving:Connect(function(player)
		loadouts[player] = nil
	end)
end

return CombatService
