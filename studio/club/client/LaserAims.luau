--!strict
-- ECLIPSE's aim inputs for the one laser system (LaserSystem): what each of its modes says about a beam each frame, as
-- Aim functions over a small per-session record. LaserSystem owns the writes; this module owns the sums and the colours.
--   LaserAims.exclude(rays, list, own)
--     the rays pass through own (the rig's lasers, or the script standing in with no Lasers model) and every character
--   LaserAims.club(values) -> Club
--     ClubRig's sweep over ClubRig's values. c.aim and c.drive go to LaserSystem.drive after LaserAims.clubFrame.
--   LaserAims.clubFrame(c, t, fan, spread, glow, hold, rays, lastT) -> number
--     this frame's sweep: the fan (0..1) through a cosine ease as the beams' transparency (returned; a changed one gives
--     the beams a new NumberSequence), lit as far as the fan shows them. The beams sweep LaserSweep either way of their
--     aim over LaserPeriod, open LaserFan with the motion's spread and tilt from LaserRise to LaserTilt over
--     LaserTiltPeriod, never down; under hold they stop where they are, and at fan 0 they are dark and nothing is cast.
--     The beams' brightness is the glow's at every level.
--   LaserAims.new(fallback) -> Rave
--     the rave's record for one session: its colour and transparency caches. fallback is what the rays exclude when the
--     rig has no Lasers model.
--   LaserAims.clearColours(h), LaserAims.clearLevels(h)
--     drop the colours made (on new values or a new rig) and the transparency steps made (on new values). Clearing the
--     colours marks every written key on the last units written stale, so the next write shows the new colour; a stale
--     key still hands back (LaserSystem.handBackColours).
--   LaserAims.writeClub(h, ctx, c, params, accent)
--     Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor), through LaserSystem.colours; at Blue their
--     built colours, handed back once.
--   LaserAims.write(h, ctx, c, params, accent)
--     Rave and Event: every unit (c.units) through LaserSystem.drive, each beam from ClubRave.beam after ClubRave.lasers. A
--     beam's yaw of 1 is the fan's half and the level's sweep either side of the unit's aim; its tilt runs from LaserRise
--     to LaserTilt.
--   LaserAims.writeRoom(h, ctx, c, params, accent, beams)
--     the room's frames (RoomBeams: each unit's LaserFrame and the beam values) in place of ClubRave.lasers, under the
--     same rules: a ray's x of 1 is the fan's half and the sweep (values.SweepScale) either side of the aim, its y the
--     tilt (RoomLights.pitch), its intensity the level, an invalid ray dark; the brightness and width the values' times
--     the frame's. A ray whose role is the accent (RoomLights.isAccent) takes the room's one accent where the lasers take
--     accents (the level's fixtures, or Rave_ClubLaserColor Accent at Club), every other role white. A unit with no frame
--     holds what it shows, with one warning.
--   LaserAims.handBack(ctx, c), LaserAims.handBackColours(c)
--     the beams' built widths (and, after "over", ctx.overLasers, the club show's beam transparency and the lenses' built
--     one); the beams' and lenses' built colours
-- The colours (a key's made once per session, until cleared): White (white), an accent's name (its colour) or Club's toned
-- accent (Club_<accent>: ClubLaserTone of the way from white to it), the lights' colours for the beams, the lenses' for
-- the lenses. A lens lights as its brightest lit beam and at Dim while none is, in the accent while any lit beam takes it
-- (with none lit, while any of its beams does), else white. Each lit beam's transparency moves in BeamFadeSteps steps,
-- each step's NumberSequence made once per level values (written every frame: a ClubRig without the hook, which rewrites
-- it only when its own fan moves, never leaves its value showing).
-- State: each record's own, filled by its frame function just before LaserSystem.drive; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.LaserAims. Mirror of studio/club/client/LaserAims.luau in the project
-- folder.
local Players = game:GetService("Players")

local ClubRave = require("./ClubRave")
local LaserSystem = require("./LaserSystem")
local RaveRigState = require("./RaveRigState")
local RigCache = require("./RigCache")
local RoomLights = require("./RoomLights")
local RoomTypes = require("./Show/RoomTypes")

type Aim = LaserSystem.Aim
type Drive = LaserSystem.Drive
type Shot = LaserSystem.Shot
type Unit = LaserSystem.Unit
type Lens = LaserSystem.Lens
type Cache = RigCache.Cache
type Ctx = RaveRigState.State

local MODULE = "LaserAims"
local TURN = 2 * math.pi -- a full turn, in radians

-- Rave_ClubLaserColor's values (RaveNames.CLUB_LASER's keys, which RaveNames publishes as a set only)
local CLUB_LASER: { [string]: string } = table.freeze({ Accent = "Accent", White = "White", Blue = "Blue" })
for _, name in CLUB_LASER do
	assert(ClubRave.CLUB_LASER[name], MODULE .. ": " .. name .. " is not a RaveNames.CLUB_LASER value")
end
-- the laser colours' keys: White, an accent's name, or Club's toned accent (Club_<accent>)
local WHITE_KEY = "White"
-- a written key whose colour was cleared: no key equals it, so the next write lands
local STALE_KEY = "Stale"
local CLUB_PREFIX = "Club_"
local CLUB_KEY: { [string]: string } = table.freeze({
	[ClubRave.VIOLET] = CLUB_PREFIX .. ClubRave.VIOLET,
	[ClubRave.RED] = CLUB_PREFIX .. ClubRave.RED,
})
-- the accent a Club key tones toward
local CLUB_TONED: { [string]: string } = table.freeze({
	[CLUB_KEY[ClubRave.VIOLET]] = ClubRave.VIOLET,
	[CLUB_KEY[ClubRave.RED]] = ClubRave.RED,
})

-- ClubRig's values the sweep reads (ClubRigConfig.Config's fields)
export type ClubValues = {
	dim: number,
	headMin: number,
	laserT: number,
	laserFan: number,
	laserRise: number,
	laserTilt: number,
	laserTiltPeriod: number,
	laserSweep: number,
	laserPeriod: number,
	laserMax: number,
	laserMinY: number,
}
export type ClubFrame = {
	level: number,
	fade: NumberSequence?,
	brightness: number,
	aiming: boolean,
	spread: number,
	sweep: number,
	pitch: number,
}
export type Club = { values: ClubValues, frame: ClubFrame, aim: Aim, drive: Drive }

-- RaveRigRoom's beams: each unit's frame and the beam values
export type RoomValues = { LaserT: number, LaserBrightness: number, LaserWidth: number, SweepScale: number }
export type RoomBeams = { frames: { RoomTypes.LaserFrame }, values: RoomValues }

-- the rave's frame values, set before each drive
export type RaveFrame = {
	state: ClubRave.State,
	accentLight: { [string]: Color3 },
	accentLens: { [string]: Color3 },
	accent: string?,
	span: number,
	steps: number,
	rise: number,
	tilt: number,
	max: number,
	tone: number,
	white: Color3,
	lensWhite: Color3,
	values: RoomValues,
}
export type Rave = {
	fallback: Instance,
	-- the units last written, whose keys clearing the colours marks stale
	units: { Unit },
	frame: RaveFrame,
	-- the beams' colour sequences and the lenses' colours by key, made once
	beamSeqs: { [string]: ColorSequence },
	lensColours: { [string]: Color3 },
	-- a lit beam's transparency by level values and lit step, made once each; on the room's frames by the values'
	-- LaserT and lit step
	seqs: { [ClubRave.Values]: { [number]: NumberSequence } },
	roomSeqs: { [number]: { [number]: NumberSequence } },
	-- this frame's units with a room frame and those frames, side by side, reused; noFrame once one has been left out
	roomUnits: { Unit },
	roomFrames: { RoomTypes.LaserFrame },
	noFrame: boolean,
	beamColour: (key: string) -> ColorSequence,
	lensColour: (key: string) -> Color3,
	raveAim: Aim,
	roomAim: Aim,
	lens: Lens,
	drive: Drive,
}

-- the room's values, until LaserAims.writeRoom hands the session's
local NO_VALUES: RoomValues = table.freeze({ LaserT = 1, LaserBrightness = 0, LaserWidth = 0, SweepScale = 0 })

local LaserAims = {}

function LaserAims.exclude(rays: RaycastParams, list: { Instance }, own: Instance)
	table.clear(list)
	table.insert(list, own)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	rays.FilterDescendantsInstances = list
end

-- the unit direction at yaw phi and pitch (radians, in the lens's frame)
local function direction(phi: number, pitch: number): Vector3
	return Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
end

-- ClubRig's lens stays its colour and ClubRig's beams never take a key
local function noKey(_lit: boolean, _toned: boolean, _anyToned: boolean): string?
	return nil
end

function LaserAims.club(values: ClubValues): Club
	local frame: ClubFrame =
		{ level = 0, fade = nil, brightness = 0, aiming = false, spread = 0, sweep = 0, pitch = values.laserRise }
	local function aim(out: Shot, _i: number, _u: Unit, k: number, n: number)
		out.level, out.max, out.fire = if out.safe then frame.level else 0, values.laserMax, true
		out.t, out.brightness = frame.fade, frame.brightness
		if frame.aiming and out.safe then
			local fan = values.laserFan
			local phi = frame.spread * (fan * (k - 1) / math.max(n - 1, 1) - fan / 2) + frame.sweep
			out.dir = direction(phi, frame.pitch)
		end
	end
	local drive: Drive = {
		shot = LaserSystem.shot(),
		minY = values.laserMinY,
		params = RaycastParams.new(),
		step = 0,
		rewrite = true,
		endsFirst = true,
		colour = function(key: string): ColorSequence
			error(MODULE .. ": ClubRig's sweep gives no colour key, got " .. key)
		end,
		lens = {
			dim = values.dim,
			key = noKey,
			colour = function(key: string): Color3
				error(MODULE .. ": ClubRig's sweep gives no colour key, got " .. key)
			end,
		},
	}
	return { values = values, frame = frame, aim = aim, drive = drive }
end

function LaserAims.clubFrame(
	c: Club,
	t: number,
	fan: number,
	spread: number,
	glow: number,
	hold: boolean,
	rays: RaycastParams,
	lastT: number?
): number
	local v, f = c.values, c.frame
	local tr = 1 - (1 - v.laserT) * (1 - math.cos(TURN / 2 * fan)) / 2
	f.fade = if tr ~= lastT then NumberSequence.new(tr) else nil
	f.level = if fan > 0 then (1 - tr) / (1 - v.laserT) else 0
	f.brightness = v.headMin + (1 - v.headMin) * glow
	f.aiming = fan > 0 and not hold
	f.spread = spread
	f.sweep = v.laserSweep * math.sin(TURN * t / v.laserPeriod)
	f.pitch = v.laserRise + (v.laserTilt - v.laserRise) * (1 - math.cos(TURN * t / v.laserTiltPeriod)) / 2
	c.drive.params = rays
	return tr
end

-- a colour key's colour from a white and the accents' colours, with tone the share of Club's toned accent
local function keyColour(key: string, white: Color3, colours: { [string]: Color3 }, tone: number): Color3
	local toned: string? = CLUB_TONED[key]
	if toned ~= nil then
		return white:Lerp(colours[toned], tone)
	end
	local accent: Color3? = colours[key]
	return if accent ~= nil then accent else white
end

-- a lit beam's transparency at transparency laserT and lit step q, under key, made once each
local function stepped<K>(cache: { [K]: { [number]: NumberSequence } }, key: K, laserT: number, q: number): NumberSequence
	local byStep = cache[key]
	if byStep == nil then
		byStep = {}
		cache[key] = byStep
	end
	local made: NumberSequence? = byStep[q]
	if made ~= nil then
		return made
	end
	local s = NumberSequence.new(1 - (1 - laserT) * q)
	byStep[q] = s
	return s
end

-- the beam's colour key: the frame's accent when it takes it, else white
local function keyed(out: Shot, accent: string?, takes: boolean)
	if takes and accent ~= nil then
		out.key, out.accented = accent, true
	else
		out.key = WHITE_KEY
	end
end

-- the aim of a lit beam at transparency t: the yaw's and tilt's direction, the brightness and width
local function lit(out: Shot, phi: number, pitch: number, t: NumberSequence, brightness: number, width: number)
	out.dir = direction(phi, pitch)
	out.t, out.brightness, out.width = t, brightness, width
end

-- a beam's lit step at intensity g: dark on a unit whose origin stands under LaserMinY (out.safe)
local function litStep(out: Shot, g: number, steps: number): number
	return if out.safe then math.round(g * steps) / steps else 0
end

function LaserAims.new(fallback: Instance): Rave
	local frame: RaveFrame = {
		state = {},
		accentLight = {},
		accentLens = {},
		accent = nil,
		span = 0,
		steps = 1,
		rise = 0,
		tilt = 0,
		max = 0,
		tone = 0,
		white = Color3.new(),
		lensWhite = Color3.new(),
		values = NO_VALUES,
	}
	local beamSeqs: { [string]: ColorSequence } = {}
	local lensColours: { [string]: Color3 } = {}
	local seqs: { [ClubRave.Values]: { [number]: NumberSequence } } = {}
	local roomSeqs: { [number]: { [number]: NumberSequence } } = {}
	local roomUnits: { Unit } = {}
	local roomFrames: { RoomTypes.LaserFrame } = {}

	local function beamColour(key: string): ColorSequence
		local made: ColorSequence? = beamSeqs[key]
		if made ~= nil then
			return made
		end
		local cs = ColorSequence.new(keyColour(key, frame.white, frame.accentLight, frame.tone))
		beamSeqs[key] = cs
		return cs
	end
	local function lensColour(key: string): Color3
		local made: Color3? = lensColours[key]
		if made ~= nil then
			return made
		end
		local col = keyColour(key, frame.lensWhite, frame.accentLens, frame.tone)
		lensColours[key] = col
		return col
	end
	local function lensKey(isLit: boolean, toned: boolean, anyToned: boolean): string?
		local accent = frame.accent
		local shows = if isLit then toned else anyToned
		return if shows and accent ~= nil then accent else WHITE_KEY
	end

	local function raveAim(out: Shot, i: number, _u: Unit, k: number, n: number)
		local state = frame.state
		local L: ClubRave.Values = state.L
		local g, yaw, tilt, accented = ClubRave.beam(state, i, k, n)
		local q = litStep(out, g, frame.steps)
		out.level, out.max, out.fire = q, frame.max, true
		keyed(out, frame.accent, accented and L.fixtures.Lasers)
		if q > 0 then
			local phi = frame.span * math.clamp(yaw, -1, 1)
			local pitch = frame.rise + (frame.tilt - frame.rise) * math.clamp(tilt, 0, 1)
			lit(out, phi, pitch, stepped(seqs, L, L.LaserT, q), L.LaserBrightness, L.LaserWidth)
		end
	end

	local function roomAim(out: Shot, i: number, _u: Unit, k: number, _n: number)
		local f = roomFrames[i]
		local V = frame.values
		local ray = f.rays[k]
		local g = if ray ~= nil and ray.valid then ray.intensity else 0
		local q = litStep(out, g, frame.steps)
		out.level, out.max, out.fire = q, frame.max, true
		keyed(out, frame.accent, ray ~= nil and RoomLights.isAccent(ray.role))
		if ray ~= nil and q > 0 then
			local phi = frame.span * math.clamp(ray.x, -1, 1)
			local pitch = RoomLights.pitch(ray.y, frame.rise, frame.tilt)
			local t = stepped(roomSeqs, V.LaserT, V.LaserT, q)
			lit(out, phi, pitch, t, V.LaserBrightness * f.brightness, V.LaserWidth * f.width)
		end
	end

	local lens: Lens = { dim = 0, key = lensKey, colour = lensColour }
	return {
		fallback = fallback,
		units = {},
		frame = frame,
		beamSeqs = beamSeqs,
		lensColours = lensColours,
		seqs = seqs,
		roomSeqs = roomSeqs,
		roomUnits = roomUnits,
		roomFrames = roomFrames,
		noFrame = false,
		beamColour = beamColour,
		lensColour = lensColour,
		raveAim = raveAim,
		roomAim = roomAim,
		lens = lens,
		drive = {
			shot = LaserSystem.shot(),
			minY = 0,
			params = RaycastParams.new(),
			step = 0,
			rewrite = true,
			colour = beamColour,
			lens = lens,
		},
	}
end

function LaserAims.clearColours(h: Rave)
	table.clear(h.beamSeqs)
	table.clear(h.lensColours)
	for _, u in h.units do
		for _, b in u.beams do
			if b.colour ~= nil then
				b.colour = STALE_KEY
			end
		end
		if u.colour ~= nil then
			u.colour = STALE_KEY
		end
	end
end

function LaserAims.clearLevels(h: Rave)
	table.clear(h.seqs)
	table.clear(h.roomSeqs)
end

-- the frame's values of the session's, the rig's and the rave's, and the drive's
local function fill(h: Rave, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?)
	h.units = c.units
	local f = h.frame
	f.state, f.accentLight, f.accentLens = ctx.state, ctx.accentLight, ctx.accentLens
	f.accent, f.steps, f.max, f.tone = accent, c.steps, c.laserMax, params.ClubLaserTone
	f.rise, f.tilt = c.laserRise, c.laserTilt
	f.white, f.lensWhite = c.white, c.lensWhite
	local d = h.drive
	d.minY, d.params = c.laserMinY, c.rays
	h.lens.dim = c.dim
end

local function excludeRays(h: Rave, c: Cache)
	LaserAims.exclude(c.rays, c.exclude, if c.lasersModel ~= nil then c.lasersModel else h.fallback)
end

function LaserAims.writeClub(h: Rave, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?)
	if params.ClubLaserColor == CLUB_LASER.Blue then
		LaserSystem.handBackColours(c.units)
		return
	end
	fill(h, ctx, c, params, accent)
	local toned = if params.ClubLaserColor == CLUB_LASER.Accent then accent else nil
	local key = if toned ~= nil then CLUB_KEY[toned] else WHITE_KEY
	LaserSystem.colours(c.units, key, h.beamColour, h.lensColour)
end

function LaserAims.write(h: Rave, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?)
	local state = ctx.state
	local most = 0
	for _, u in c.units do
		most = math.max(most, #u.beams)
	end
	ClubRave.lasers(state, params, most)
	fill(h, ctx, c, params, accent)
	h.frame.span = c.laserFan / 2 + c.laserSweep * state.L.SweepScale
	excludeRays(h, c)
	LaserSystem.drive(c.units, h.raveAim, h.drive)
end

function LaserAims.writeRoom(h: Rave, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?, beams: RoomBeams)
	local L = ctx.state.L
	local takes = if L ~= nil then L.fixtures.Lasers == true else params.ClubLaserColor == CLUB_LASER.Accent
	fill(h, ctx, c, params, if takes then accent else nil)
	h.frame.values = beams.values
	h.frame.span = c.laserFan / 2 + c.laserSweep * beams.values.SweepScale
	excludeRays(h, c)
	-- a unit with no frame keeps what it shows; RaveRigRoom.feed gives every unit one while its lasers are on
	table.clear(h.roomUnits)
	table.clear(h.roomFrames)
	for i, u in c.units do
		local f = beams.frames[i]
		if f ~= nil then
			table.insert(h.roomUnits, u)
			table.insert(h.roomFrames, f)
		elseif not h.noFrame then
			h.noFrame = true
			warn(MODULE .. ": a laser unit has no room frame; it holds what it shows")
		end
	end
	LaserSystem.drive(h.roomUnits, h.roomAim, h.drive)
end

function LaserAims.handBack(ctx: Ctx, c: Cache)
	LaserSystem.handBack(c.units, if ctx.overLasers then NumberSequence.new(c.laserT) else nil)
end

function LaserAims.handBackColours(c: Cache)
	LaserSystem.handBackColours(c.units)
end

return table.freeze(LaserAims)
