--[[
	Weapons
	Stats for every gun. The server uses these to check shots, the client uses
	them for fire rate, spread and the ammo display.

	fireInterval = seconds between shots (60 / rounds per minute)
	spread       = how far bullets can stray, in degrees (hip fire)
	aimSpread    = spread while aiming (right mouse)
	bloom        = extra spread added per shot while you keep firing (recovers when you stop)
	recoil       = how far the camera kicks up per shot, in degrees
]]

export type Weapon = {
	name: string,
	damage: number,
	headshotMultiplier: number,
	fireInterval: number,
	automatic: boolean,
	magSize: number,
	reserveAmmo: number,
	reloadTime: number,
	range: number,
	spread: number,
	aimSpread: number,
	bloom: number,
	maxBloom: number,
	recoil: number,
	gunSize: Vector3,
	key: Enum.KeyCode,
}

local Weapons: { [string]: Weapon } = {
	Rifle = {
		name = "Rifle",
		damage = 22,
		headshotMultiplier = 1.75,
		fireInterval = 60 / 600,
		automatic = true,
		magSize = 30,
		reserveAmmo = 90,
		reloadTime = 2.2,
		range = 500,
		spread = 3.0,
		aimSpread = 0.4,
		bloom = 0.25,
		maxBloom = 2.5,
		recoil = 0.45,
		gunSize = Vector3.new(0.3, 0.6, 3),
		key = Enum.KeyCode.One,
	},
	Pistol = {
		name = "Pistol",
		damage = 28,
		headshotMultiplier = 2,
		fireInterval = 60 / 360,
		automatic = false,
		magSize = 12,
		reserveAmmo = 48,
		reloadTime = 1.5,
		range = 300,
		spread = 2.0,
		aimSpread = 0.3,
		bloom = 0.5,
		maxBloom = 2,
		recoil = 1.1,
		gunSize = Vector3.new(0.25, 0.5, 1.2),
		key = Enum.KeyCode.Two,
	},
}

-- The weapon everyone starts each round holding.
local DEFAULT_WEAPON = "Rifle"

return {
	List = Weapons,
	Default = DEFAULT_WEAPON,
	Order = { "Rifle", "Pistol" },
}
