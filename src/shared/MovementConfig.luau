--[[
	MovementConfig
	Numbers for on-foot movement tech and car boost, in the style of FiveM hopout PvP.
	Change these to tune the feel. Speeds are in studs per second.

	On foot:
	  - Sprint ramps up instead of jumping straight to full speed.
	  - Strafe boost: while sprinting, switch between A and D quickly (inside `window`)
	    and every switch adds a bit of speed, up to `max`. Stop switching and it fades.
	  - Combat roll: hold right mouse (aim), hold a direction and press Space.
	  - Glitch roll: during a roll, press Space again inside the cancel window to cancel
	    straight into the next roll (up to `maxChain`), or let go of right mouse to snap
	    out of the roll early. Chained rolls are faster. You can shoot right after a roll.
	  - Slide: press C while sprinting.
	  - Hop-out boost: jumping out of a moving car carries some of its speed.
	In a car:
	  - Nitro: hold Left Shift while driving. Uses the boost meter, which refills by itself.
]]

local MovementConfig = {}

MovementConfig.WALK_SPEED = 16
MovementConfig.SPRINT_SPEED = 24
MovementConfig.AIM_WALK_SPEED = 11
MovementConfig.SPRINT_RAMP = 30 -- how fast you speed up towards sprint speed (per second)
MovementConfig.SLOW_RAMP = 60 -- how fast you slow down to walk/aim speed

MovementConfig.StrafeBoost = {
	perSwitch = 2.2, -- speed added per quick A/D switch
	max = 9, -- most extra speed you can build
	window = 0.4, -- seconds allowed between switches to keep the chain going
	decay = 7, -- speed lost per second once you stop switching
}

MovementConfig.Roll = {
	duration = 0.42,
	speed = 31, -- studs per second during the roll (about 13 studs per roll)
	cooldown = 0.6, -- after a roll (or a chain) ends
	cancelFrom = 0.14, -- glitch roll window: seconds into a roll when you can cancel...
	cancelUntil = 0.34, -- ...until this many seconds
	maxChain = 3, -- rolls in one chain
	chainSpeedBonus = 0.12, -- each chained roll is this much faster (12%)
	dropHeight = 1.4, -- how low your body goes mid-roll
}

MovementConfig.Slide = {
	duration = 0.7,
	speedBonus = 10, -- added to your speed when the slide starts, fading out
	cooldown = 1.2,
	dropHeight = 1.3,
}

MovementConfig.HopOut = {
	carry = 0.45, -- share of the car's speed you keep when you hop out
	maxSpeed = 40,
	duration = 0.6, -- seconds it takes for that speed to fade
}

MovementConfig.Nitro = {
	extraAcceleration = 40, -- on top of the engine
	extraTopSpeed = 35, -- top speed while boosting = Config.Car.maxSpeed + this
	drainPerSecond = 35, -- meter is 0..100
	refillPerSecond = 10,
	minimumToStart = 15,
}

-- Extra handling help at speed (keeps fast cars planted).
MovementConfig.Downforce = 0.25 -- extra downward push per stud/s of speed (times mass)

return MovementConfig
