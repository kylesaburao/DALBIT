--!strict
-- The sky car's cosmetic levels (brief 68; docs/detail-notes/68/runtime.md "Animated parts are generic" and "Sound ...
-- and lights"): from a car's state and its flight motion, the belts, doors, legs, nozzle swivels, exhaust glows,
-- thruster sound, docked hover and the landing pad's edge lights that each client applies. Pure Luau, no Roblox API:
-- Kit.SkyCar comes in as cfg (SkyCarTypes.Config).
--
-- Every output follows a target, so it is continuous in time whatever the state changes, reversals or frame gaps: each
-- frame it moves toward the target its state and motion give, at most its full swing per its time.
--   SkyCarPose.settled(look, cfg) -> Levels   the levels already at their targets: a car first seen
--   SkyCarPose.step(levels, look, cfg)        moves the caller's Levels to look.now in place (nothing is allocated per
--                                             frame); the caller keeps one Levels per car
--   SkyCarPose.readyIn(levels, cfg) -> number  seconds until the hover, rising at its pace, reaches cfg.HoverLow (where
--                                             the path starts): 0 once it is there. A departure's Start waits this long
-- A rig's level is 0 at its built pose (the recipes build the doors shut and the legs down) and the glue moves it by
-- level times its rig's range (SkyCarMotion).
-- The targets, by state (Docked, Boarding, Holding, Flying, Landed, Returning; SkyCarNames.State) and flight phase:
--   belts[i]  0 to 1, eased over cfg.BeltTime: 1 (buckled, shown) while seat i holds a rider (look.seated[i] ~= nil),
--             except Landed
--   doorOpen  0 (shut, as built) to 1 (open), eased over cfg.DoorTime: 0 while the seats are locked (Holding, Flying
--             and Returning), 1 while Docked, Boarding or Landed (item 59: closed for flight)
--   legsUp    0 (down, as built) to 1 (folded), eased over cfg.LegTime: 0 while the height over the nearer pad is under
--             cfg.LegsBelow; with no motion the car is on its pad, so the legs are down whenever the hover applies
--   hover     studs, the parked car's Root (the leg pads' soles) over its pad's touchdown point, eased over cfg.SinkTime
--             between 0 and cfg.HoverLow: cfg.HoverLow while Boarding (answer 15: settled just over the deck to board)
--             and in Flying and Returning (until Start the car rises to where the path starts), 0 in every other state
--             (item 94: a car not operating rests on its pad on its legs: Docked, Holding and Landed); the glue applies
--             it only while parked
--   swivels[i] -1 to 1, pod i's turn about its RigAxis (look.axes[i], a vector in Root's frame) as a share of its
--             RigRangeDeg (look.ranges[i], degrees, signed by SkyCarNames' rule: the glue turns the pod right-handed, as
--             CFrame.fromAxisAngle, by the share times it), capped at 1 either way and slewed over cfg.SwivelTime from
--             0 to the cap. The share is the right-handed lean divided by the signed range, so the turn the glue makes
--             is the lean whichever sign the build wrote. In the glide the exhaust leans against the car's acceleration (the turn to the left of the
--             travel and the along-path accel along it, which Root's frame sees through motion.lead: the +look end
--             leading, the travel is Root's -z), cfg.SwivelGain degrees per stud/s/s, so braking and turning lean
--             right whichever end leads; 0 (straight down) otherwise. A degenerate axis or a range of 0 gives 0: the
--             glue checks them as it reads them
--   glow      the nozzles' exhaust: cfg.GlowIdle parked, cfg.GlowSwell in the lift and the descent (Flying or Returning
--             with no motion is at the lift's start), cfg.GlowCruise in the glide
--   thrust[i] cruise thruster i (SkyCarNames.thrusterEnd(i) is its end): cfg.ThrustIdle parked, cfg.ThrustSwell in the
--             lift and the descent (both ends), and in the glide cfg.ThrustCruise at the pushing end, the trailing one
--             (its end opposite motion.lead), cfg.ThrustIdle at the leading end (item 70: either end may lead)
--             glow and thrust slew over cfg.GlowTime across their levels' full range
--   sound     the thruster loop's { volume, pitch }, from cfg.VolumeLow and cfg.PitchLow at cfg.GlowIdle to
--             cfg.VolumeHigh and cfg.PitchHigh at cfg.GlowSwell, following the glow (answer 37: it swells at take-off and
--             landing)
--   padGlow   0 to 1, the edge lights of the pad the car is landing on (answer 34): the descent's share run (motion
--             .along) while a flight is in its Descent, 0 otherwise, slewed over cfg.PadGlowTime, so it rises over the
--             descent and falls after touchdown. The glue applies it to the pad of the car's latest descent only, until
--             it is back at 0, so the pad the car leaves never brightens
-- A piloted car (look.flown set, brief 69: SkyCarFlown's reading of its Root; its state is ignored) has its own targets:
-- belts on unless landed; doors open while down (landed, or stopped within ExitDrop); legs down under cfg.LegsBelow
-- over the surface below; no hover (its run held at 0, since physics places Root, so the car let go at a resting state
-- is drawn at RestAt with no jump); swivels and padGlow 0; glow cfg.GlowIdle landed, else from cfg.GlowCruise at a
-- hover to cfg.GlowSwell at cfg.Flown.GlowSpeed; thrust cfg.ThrustIdle landed and at the leading end (flown.lead),
-- the trailing end (both at lead 0) from cfg.ThrustIdle at a hover to cfg.ThrustCruise at cfg.Flown.GlowSpeed.
-- Motion and its Phase are SkyCarPath's; Flown is SkyCarFlown's.
-- The trim's lamps and plate (brief 69 items 36, 37, 64 and 72), from look.lamp (nil: a car with none, all dark):
--   SkyCarPose.tailEndOf(moving, motion, tail) -> end   lamp.tail: -motion.lead (the trailing end) in a scripted flight with
--                                             no pilot, the Tail attribute's tail otherwise
--   SkyCarPose.lampTargets(into, lamp, cfg)   fills into with the targets, per end of the car (SkyCarNames.thrusterEnd's
--                                             +1 and -1): on = a player's car with its pilot seated or flying a scripted
--                                             drop-in or fly-off; the head end (the end opposite lamp.tail) shows head
--                                             cfg.Lamps.HeadLevel, the tail end tail cfg.Lamps.TailLevel, each 0 while
--                                             not on; the plate is lit at the tail end whenever it is a player's car; the
--                                             landing light is 1 while on and the height over the ground is within
--                                             cfg.Landing.Light.Range (its reach), else 0
-- levels.lamps follows the targets: head, tail and landing slew over cfg.GlowTime (the head and tail swap cross-fades),
-- levels.lamps.plate is the plate's target as it stands (the Gui's Enabled).
-- Test: tests/skycar_pose.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPose. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau.
local SkyCarFlown = require("./SkyCarFlown")
local SkyCarNames = require("./SkyCarNames")
local SkyCarPath = require("./SkyCarPath")
local SkyCarTypes = require("./SkyCarTypes")
local SkyCarVec = require("./SkyCarVec")

type Config = SkyCarTypes.Config
type CarState = SkyCarTypes.CarState
type Vec = SkyCarTypes.Vec
type Motion = SkyCarPath.Motion

export type Look = {
	state: CarState,
	motion: Motion?,
	seated: { [number]: number? }, -- when seat i's rider sat (the server clock), nil while it is free
	near: boolean, -- a player within cfg.BoardReach of the car (no level reads it: the hover follows the state)
	axes: { Vec }, -- each pod's RigAxis, in Root's frame
	ranges: { number }, -- each pod's RigRangeDeg
	now: number, -- the clock (seconds)
	flown: SkyCarFlown.Flown?, -- a piloted car's reading (SkyCarFlown), nil otherwise
	lamp: Lamp?, -- the trim's inputs (lampTargets), nil for a car with no lamps: all dark
}

-- a car's lamp inputs: whether it is a player's car, its pilot is seated, a scripted drop-in or fly-off is on, the end
-- its tail is at (SkyCarNames.thrusterEnd's +1 or -1) and its height over the ground below
export type Lamp = { player: boolean, piloted: boolean, moving: boolean, tail: number, height: number }

-- targets per end (keys +1 and -1) and the landing light's
export type LampTargets = {
	head: { [number]: number },
	tail: { [number]: number },
	plate: { [number]: boolean },
	landing: number,
}

export type LampLevels = {
	head: { [number]: number },
	tail: { [number]: number },
	plate: { [number]: boolean },
	landing: number,
}

export type Sound = { volume: number, pitch: number }

-- the linear runs (0 to 1) behind the eased outputs; the caller only hands them back
export type Runs = { belts: { number }, doorOpen: number, legsUp: number, hover: number }

export type Levels = {
	now: number,
	belts: { number },
	doorOpen: number,
	legsUp: number,
	hover: number,
	swivels: { number },
	glow: number,
	thrust: { number },
	sound: Sound,
	padGlow: number,
	lamps: LampLevels,
	aim: LampTargets, -- the lamps' targets of the latest look, made once
	runs: Runs,
}

local PHASE = SkyCarPath.Phase

type Rule = { inFlight: boolean, closed: boolean, belted: boolean, hovers: boolean }

local State = SkyCarNames.State
-- per state: whether the car is in flight (the exhausts by phase), whether its doors are closed (the seats locked),
-- whether a seated rider's belt is on, and whether the parked car hovers at HoverLow (else it rests on its pad)
local RULE: { [CarState]: Rule } = table.freeze({
	[State.Docked] = table.freeze({ inFlight = false, closed = false, belted = true, hovers = false }),
	[State.Boarding] = table.freeze({ inFlight = false, closed = false, belted = true, hovers = true }),
	[State.Holding] = table.freeze({ inFlight = false, closed = true, belted = true, hovers = false }),
	[State.Flying] = table.freeze({ inFlight = true, closed = true, belted = true, hovers = true }),
	[State.Landed] = table.freeze({ inFlight = false, closed = false, belted = false, hovers = false }),
	[State.Returning] = table.freeze({ inFlight = true, closed = true, belted = true, hovers = true }),
})

local END_A, END_B = SkyCarNames.thrusterEnd(1), SkyCarNames.thrusterEnd(2)
local ENDS = table.freeze({ END_A, END_B })
local DARK: Lamp = table.freeze({ player = false, piloted = false, moving = false, tail = END_B, height = 0 })

local SkyCarPose = {}

-- the ease in and out of a 0 to 1 run
local function ease(p: number): number
	return p * p * (3 - 2 * p)
end

local function flag(on: boolean): number
	return if on then 1 else 0
end

-- cur moved toward target by at most span * dt / time
local function approach(cur: number, target: number, span: number, time: number, dt: number): number
	local reach = if time > 0 then span * dt / time else math.huge
	if math.abs(target - cur) <= reach then
		return target
	end
	return if target > cur then cur + reach else cur - reach
end

local function range(a: number, b: number, c: number): number
	return math.max(a, b, c) - math.min(a, b, c)
end

-- the exhaust level for the look: idle parked, cruise in the glide, swell in the lift and the descent
local function exhaust(look: Look, idle: number, cruise: number, swell: number, cfg: Config): number
	local flown = look.flown
	if flown ~= nil then
		local s = math.clamp(flown.speed / cfg.Flown.GlowSpeed, 0, 1)
		return if flown.landed then idle else cruise + (swell - cruise) * s
	end
	if not RULE[look.state].inFlight then
		return idle
	end
	local phase = if look.motion ~= nil then look.motion.phase else PHASE.Lift
	return if phase == PHASE.Glide then cruise else swell
end

-- Pod i's swivel target, a share of its range. Turning the exhaust (straight down, D) about the unit axis u by a small angle moves it
-- along u x D = (u.z, 0, -u.x); the acceleration in Root's frame is lead times turn to the left (-x) and lead times
-- accel forward (-z), so the lean against it is lead * (u.z * turn - u.x * accel), per unit length of u.
local function swivelTarget(look: Look, i: number, cfg: Config): number
	local motion = look.motion
	local axis, rangeDeg = look.axes[i], look.ranges[i]
	if
		look.flown ~= nil
		or not RULE[look.state].inFlight
		or motion == nil
		or motion.phase ~= PHASE.Glide
		or axis == nil
		or rangeDeg == nil
	then
		return 0
	end
	local n = SkyCarVec.len(axis)
	if n ~= n or n < SkyCarVec.TINY or not (math.abs(rangeDeg) > 0) then
		return 0
	end
	local lean = motion.lead * (axis.z * motion.turn - axis.x * motion.accel) / n
	return math.clamp(cfg.SwivelGain * lean / rangeDeg, -1, 1)
end

-- cruise thruster i's level: its end pushes in the glide while the other end leads, both swell in the lift and the
-- descent
local function thrustTarget(look: Look, i: number, cfg: Config): number
	local flown = look.flown
	if flown ~= nil then
		local pushes = not flown.landed and SkyCarNames.thrusterEnd(i) ~= flown.lead
		local s = if pushes then math.clamp(flown.speed / cfg.Flown.GlowSpeed, 0, 1) else 0
		return cfg.ThrustIdle + (cfg.ThrustCruise - cfg.ThrustIdle) * s
	end
	local motion = look.motion
	local leads = motion ~= nil and SkyCarNames.thrusterEnd(i) == motion.lead
	return exhaust(look, cfg.ThrustIdle, if leads then cfg.ThrustIdle else cfg.ThrustCruise, cfg.ThrustSwell, cfg)
end

-- the landing pad's lights: the descent's run, 0 outside a flight's descent
local function padGlowTarget(look: Look): number
	local motion = look.motion
	if look.flown ~= nil or not RULE[look.state].inFlight or motion == nil or motion.phase ~= PHASE.Descent then
		return 0
	end
	return math.clamp(motion.along, 0, 1)
end

-- the end the tail lamps and the lit plate sit at: while a scripted flight is on with no pilot (moving) and the flight
-- plan is known (motion), the trailing end (the end opposite motion.lead), so the headlights lead the travel; otherwise
-- seated, the end the pilot faces away from (tail, the Tail attribute's)
function SkyCarPose.tailEndOf(moving: boolean, motion: Motion?, tail: number): number
	if moving and motion ~= nil then
		return -motion.lead
	end
	return tail
end

function SkyCarPose.lampTargets(into: LampTargets, lamp: Lamp, cfg: Config)
	local on = lamp.player and (lamp.piloted or lamp.moving)
	for _, e in ENDS do
		local isTail = e == lamp.tail
		into.head[e] = if on and not isTail then cfg.Lamps.HeadLevel else 0
		into.tail[e] = if on and isTail then cfg.Lamps.TailLevel else 0
		into.plate[e] = lamp.player and isTail
	end
	into.landing = flag(on and lamp.height <= cfg.Landing.Light.Range)
end

local function lampTargetsOf(into: LampTargets, look: Look, cfg: Config)
	SkyCarPose.lampTargets(into, look.lamp or DARK, cfg)
end

local function beltTarget(look: Look, i: number): number
	local flown = look.flown
	local belted = if flown ~= nil then not flown.landed else RULE[look.state].belted
	return flag(belted and look.seated[i] ~= nil)
end

local function legsUpTarget(look: Look, cfg: Config): number
	local flown, motion = look.flown, look.motion
	local height = if flown ~= nil then flown.height elseif motion ~= nil then motion.height else 0
	return flag(height >= cfg.LegsBelow)
end

local function doorOpenTarget(look: Look): number
	local flown = look.flown
	return flag(if flown ~= nil then flown.down else not RULE[look.state].closed)
end

local function hoverTarget(look: Look): number
	return flag(look.flown == nil and RULE[look.state].hovers)
end

-- the outputs read from the runs, the glow's sound included
local function finish(levels: Levels, cfg: Config)
	local runs = levels.runs
	for i = 1, cfg.Seats do
		levels.belts[i] = ease(runs.belts[i])
	end
	levels.doorOpen = ease(runs.doorOpen)
	levels.legsUp = ease(runs.legsUp)
	levels.hover = cfg.HoverLow * ease(runs.hover)
	local span = cfg.GlowSwell - cfg.GlowIdle
	local s = if span ~= 0 then math.clamp((levels.glow - cfg.GlowIdle) / span, 0, 1) else 0
	levels.sound.volume = cfg.VolumeLow + (cfg.VolumeHigh - cfg.VolumeLow) * s
	levels.sound.pitch = cfg.PitchLow + (cfg.PitchHigh - cfg.PitchLow) * s
end

function SkyCarPose.settled(look: Look, cfg: Config): Levels
	local runBelts, belts, swivels, thrust = {}, {}, {}, {}
	for i = 1, cfg.Seats do
		runBelts[i] = beltTarget(look, i)
		belts[i] = 0
	end
	for i = 1, cfg.Nozzles do
		swivels[i] = swivelTarget(look, i, cfg)
	end
	for i = 1, cfg.Thrusters do
		thrust[i] = thrustTarget(look, i, cfg)
	end
	local levels: Levels = {
		now = look.now,
		belts = belts,
		doorOpen = 0,
		legsUp = 0,
		hover = 0,
		swivels = swivels,
		glow = exhaust(look, cfg.GlowIdle, cfg.GlowCruise, cfg.GlowSwell, cfg),
		thrust = thrust,
		sound = { volume = 0, pitch = 0 },
		padGlow = padGlowTarget(look),
		lamps = {
			head = { [END_A] = 0, [END_B] = 0 },
			tail = { [END_A] = 0, [END_B] = 0 },
			plate = { [END_A] = false, [END_B] = false },
			landing = 0,
		},
		aim = {
			head = { [END_A] = 0, [END_B] = 0 },
			tail = { [END_A] = 0, [END_B] = 0 },
			plate = { [END_A] = false, [END_B] = false },
			landing = 0,
		},
		runs = {
			belts = runBelts,
			doorOpen = doorOpenTarget(look),
			legsUp = legsUpTarget(look, cfg),
			hover = hoverTarget(look),
		},
	}
	lampTargetsOf(levels.aim, look, cfg)
	local lamps, aim = levels.lamps, levels.aim
	for _, e in ENDS do
		lamps.head[e], lamps.tail[e], lamps.plate[e] = aim.head[e], aim.tail[e], aim.plate[e]
	end
	lamps.landing = aim.landing
	finish(levels, cfg)
	return levels
end

function SkyCarPose.step(levels: Levels, look: Look, cfg: Config)
	-- a clock that runs back moves nothing
	local dt = math.max(0, look.now - levels.now)
	levels.now = look.now
	local runs = levels.runs
	for i = 1, cfg.Seats do
		runs.belts[i] = approach(runs.belts[i], beltTarget(look, i), 1, cfg.BeltTime, dt)
	end
	runs.doorOpen = approach(runs.doorOpen, doorOpenTarget(look), 1, cfg.DoorTime, dt)
	runs.legsUp = approach(runs.legsUp, legsUpTarget(look, cfg), 1, cfg.LegTime, dt)
	-- a piloted car's hover is held at 0 at once: physics places it, and its release draws it at RestAt as it was left
	runs.hover = if look.flown ~= nil then 0 else approach(runs.hover, hoverTarget(look), 1, cfg.SinkTime, dt)
	for i = 1, cfg.Nozzles do
		local target = swivelTarget(look, i, cfg)
		levels.swivels[i] = approach(levels.swivels[i], target, 1, cfg.SwivelTime, dt)
	end
	local glow = exhaust(look, cfg.GlowIdle, cfg.GlowCruise, cfg.GlowSwell, cfg)
	local glowSpan = range(cfg.GlowIdle, cfg.GlowCruise, cfg.GlowSwell)
	levels.glow = approach(levels.glow, glow, glowSpan, cfg.GlowTime, dt)
	local thrustSpan = range(cfg.ThrustIdle, cfg.ThrustCruise, cfg.ThrustSwell)
	for i = 1, cfg.Thrusters do
		levels.thrust[i] = approach(levels.thrust[i], thrustTarget(look, i, cfg), thrustSpan, cfg.GlowTime, dt)
	end
	levels.padGlow = approach(levels.padGlow, padGlowTarget(look), 1, cfg.PadGlowTime, dt)
	local aim, lamps = levels.aim, levels.lamps
	lampTargetsOf(aim, look, cfg)
	for _, e in ENDS do
		lamps.head[e] = approach(lamps.head[e], aim.head[e], cfg.Lamps.HeadLevel, cfg.GlowTime, dt)
		lamps.tail[e] = approach(lamps.tail[e], aim.tail[e], cfg.Lamps.TailLevel, cfg.GlowTime, dt)
		lamps.plate[e] = aim.plate[e]
	end
	lamps.landing = approach(lamps.landing, aim.landing, 1, cfg.GlowTime, dt)
	finish(levels, cfg)
end

function SkyCarPose.readyIn(levels: Levels, cfg: Config): number
	return (1 - levels.runs.hover) * cfg.SinkTime
end

return table.freeze(SkyCarPose)
