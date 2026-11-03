--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): RaveRig's lasers, on each client: their colours at Club and every beam at
-- Rave and Event.
--   RaveRigLasers.new(fallback) -> Lasers
--                               -- the lasers' colour and transparency caches; fallback is the Instance the beams' rays
--                               -- exclude when the rig has no Lasers model (RaveRig's own script)
--   RaveRigLasers.clearColours(h), RaveRigLasers.clearLevels(h)
--                               -- drops the colours made (on new values or a new rig) and the transparency steps made
--                               -- (on new values)
--   RaveRigLasers.writeClub(h, ctx, c, params, accent)
--                               -- Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor)
--   RaveRigLasers.write(h, ctx, c, params, accent)
--                               -- Rave and Event: every beam from ClubRave.lasers (ctx.state) and every lens with them
--   RaveRigLasers.writeRoom(h, ctx, c, params, accent, room)
--                               -- the room's frames (brief 41 item 20; RaveRigRoom's h.beams: each unit's LaserFrame and
--                               -- the beam values) in place of ClubRave.lasers, under the same rules: a ray's x of 1 is
--                               -- the fan's half and the sweep (values.SweepScale) either side of the aim, its y the tilt
--                               -- from LaserRise to LaserTilt (RoomLights.pitch, never down), its intensity the lit
--                               -- step, an invalid ray dark; the brightness and width the values' times the frame's. A
--                               -- ray whose role is the accent (RoomLights.isAccent) takes the room's one accent where
--                               -- the lasers take accents (the level's fixtures, or Rave_ClubLaserColor Accent at Club),
--                               -- every other role white
--   RaveRigLasers.handBack(ctx, c), RaveRigLasers.handBackColours(c)
--                               -- the beams' built widths (and, after "over", ctx.overLasers, the club show's beam
--                               -- transparency and the lenses' built one); the beams' and lenses' built colours
-- The rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and LaserTilt above level, never down;
-- each lit beam ends where a ray along it hits (characters and the lasers excluded), at most LaserMax; an emitter whose
-- lens stands under LaserMinY stays dark. Each beam's transparency moves in BeamFadeSteps steps, each step's
-- NumberSequence made once per level. Each lens follows its beams (brief 19 item 12) in the lens colour the heads pair
-- with its beams' light colour (LensWhite for White, the accent's lens colour, LensWhite toned ClubLaserTone toward it at
-- Club): at Rave and Event it is lit as its brightest lit beam and at Dim while none is, in the accent while any lit
-- beam takes it (with none lit, while any of its beams does), else white.
-- State: the handle's caches, written here only; the colour keys written are kept on each cache entry.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigLasers. Mirror of studio/club/client/RaveRigLasers.luau in the
-- project folder.
local Players = game:GetService("Players")

local ClubRave = require("./ClubRave")
local RigCache = require("./RigCache")
local RaveRigState = require("./RaveRigState")
local RaveRigRoom = require("./RaveRigRoom")
local RoomLights = require("./RoomLights")
local RoomTypes = require("./Show/RoomTypes")

type Cache = RigCache.Cache
type Laser = RigCache.Laser
type BeamEntry = RigCache.BeamEntry
type Ctx = RaveRigState.State

-- Rave_ClubLaserColor's values (RaveNames.CLUB_LASER's keys, which RaveNames publishes as a set only)
local CLUB_LASER: { [string]: string } = table.freeze({ Accent = "Accent", White = "White", Blue = "Blue" })
for _, name in CLUB_LASER do
	assert(ClubRave.CLUB_LASER[name], "RaveRigLasers: " .. name .. " is not a RaveNames.CLUB_LASER value")
end
-- the laser colours' cache keys: White, an accent's name, or Club's toned accent (Club_<accent>)
local WHITE_KEY = "White"
local CLUB_KEY: { [string]: string } = table.freeze({
	[ClubRave.VIOLET] = "Club_" .. ClubRave.VIOLET,
	[ClubRave.RED] = "Club_" .. ClubRave.RED,
})

export type Lasers = {
	fallback: Instance,
	-- the beams' colour sequences and the lenses' colours by key, made once
	beamSeqs: { [string]: ColorSequence },
	lensColours: { [string]: Color3 },
	-- a lit beam's transparency by level values and lit step, made once each; on the room's frames by the values'
	-- LaserT and lit step
	seqs: { [ClubRave.Values]: { [number]: NumberSequence } },
	roomSeqs: { [number]: { [number]: NumberSequence } },
}

local RaveRigLasers = {}

function RaveRigLasers.new(fallback: Instance): Lasers
	return { fallback = fallback, beamSeqs = {}, lensColours = {}, seqs = {}, roomSeqs = {} }
end

function RaveRigLasers.clearColours(h: Lasers)
	table.clear(h.beamSeqs)
	table.clear(h.lensColours)
end

function RaveRigLasers.clearLevels(h: Lasers)
	table.clear(h.seqs)
	table.clear(h.roomSeqs)
end

-- the beams' built widths (and, after "over", the club show's beam transparency and the lenses' built one)
function RaveRigLasers.handBack(ctx: Ctx, c: Cache)
	local rest = if ctx.overLasers then NumberSequence.new(c.laserT) else nil
	for _, l in c.lasers do
		for _, e in l.beams do
			e.beam.Width0, e.beam.Width1 = e.w0, e.w1
			if rest ~= nil then
				e.beam.Transparency = rest
			end
		end
		-- after "over" the lens as built (a ClubRig without the hook never writes it); else ClubRig's next frame's
		if rest ~= nil then
			l.lens.Transparency = l.rest
		end
	end
end

-- the beams' and the lenses' built colours
function RaveRigLasers.handBackColours(c: Cache)
	for _, l in c.lasers do
		for _, e in l.beams do
			if e.colour ~= nil then
				e.beam.Color = e.built
				e.colour = nil
			end
		end
		if l.colour ~= nil then
			l.lens.Color = l.built
			l.colour = nil
		end
	end
end

-- a laser colour key's colour: White (white), an accent (its colour) or Club's toned accent (Club_<accent>: ClubLaserTone
-- of the way from white to it), from a white and the accents' colours (the lights' for the beams, the lenses' for the
-- lenses, as the heads pair them)
local function keyColour(
	key: string,
	accent: string?,
	white: Color3,
	colours: { [string]: Color3 },
	tone: number
): Color3
	if accent ~= nil and key == accent then
		return colours[accent]
	elseif accent ~= nil then
		return white:Lerp(colours[accent], tone)
	end
	return white
end

-- a beam's colour by key, written on a change
local function colourBeam(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	e: BeamEntry,
	key: string,
	accent: string?
)
	if e.colour ~= key then
		e.colour = key
		local made: ColorSequence? = h.beamSeqs[key]
		local cs = if made ~= nil
			then made
			else ColorSequence.new(keyColour(key, accent, c.white, ctx.accentLight, params.ClubLaserTone))
		h.beamSeqs[key] = cs
		e.beam.Color = cs
	end
end

-- a laser unit's lens colour by its beams' key (brief 19 item 12: the lens follows its beams), the lens's own colour
-- for it as the heads' lenses take theirs, written on a change
local function colourLens(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	l: Laser,
	key: string,
	accent: string?
)
	if l.colour ~= key then
		l.colour = key
		local made: Color3? = h.lensColours[key]
		local col = if made ~= nil
			then made
			else keyColour(key, accent, c.lensWhite, ctx.accentLens, params.ClubLaserTone)
		h.lensColours[key] = col
		l.lens.Color = col
	end
end

-- a lit beam's transparency at level values L and lit step q, made once each and written every frame (so a ClubRig
-- without the hook, which rewrites it only when its own fan moves, never leaves its value showing)
local function seq(h: Lasers, L: ClubRave.Values, q: number): NumberSequence
	local byStep = h.seqs[L]
	if byStep == nil then
		byStep = {}
		h.seqs[L] = byStep
	end
	local made: NumberSequence? = byStep[q]
	if made ~= nil then
		return made
	end
	local s = NumberSequence.new(1 - (1 - L.LaserT) * q)
	byStep[q] = s
	return s
end

-- Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor)
function RaveRigLasers.writeClub(h: Lasers, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?)
	if params.ClubLaserColor == CLUB_LASER.Blue then
		return
	end
	local toned = if params.ClubLaserColor == CLUB_LASER.Accent then accent else nil
	local key = if toned ~= nil then CLUB_KEY[toned] else WHITE_KEY
	for _, l in c.lasers do
		for _, e in l.beams do
			colourBeam(h, ctx, c, params, e, key, toned)
		end
		colourLens(h, ctx, c, params, l, key, toned)
	end
end

-- the characters and the lasers, which the beams' rays pass through
local function excludeRays(h: Lasers, c: Cache)
	table.clear(c.exclude)
	table.insert(c.exclude, if c.lasersModel ~= nil then c.lasersModel else h.fallback)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(c.exclude, p.Character)
		end
	end
	c.rays.FilterDescendantsInstances = c.exclude
end

-- a lit beam aimed at yaw phi and pitch (radians, in its unit's frame: o its origin, cf its lens's CFrame, from the
-- origin in the world), ending where its ray hits (at most LaserMax), at transparency t, brightness and width scale w
local function aimBeam(
	c: Cache,
	e: BeamEntry,
	o: Vector3,
	cf: CFrame,
	from: Vector3,
	phi: number,
	pitch: number,
	t: NumberSequence,
	brightness: number,
	w: number
)
	local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
	local hit = workspace:Raycast(from, cf:VectorToWorldSpace(dir) * c.laserMax, c.rays)
	e.target.Position = o + dir * (if hit ~= nil then (hit.Position - from).Magnitude else c.laserMax)
	e.beam.Transparency = t
	e.beam.Brightness = brightness
	e.beam.Width0, e.beam.Width1 = e.w0 * w, e.w1 * w
end

-- a unit's lens following its beams: lit as its brightest lit step, in the accent while any lit beam takes it (with
-- none lit, while any beam does), else white
local function followLens(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	l: Laser,
	lit: number,
	toned: boolean,
	anyToned: boolean,
	accent: string?
)
	l.lens.Transparency = c.dim * (1 - lit)
	local keyed = if lit > 0 then toned else anyToned
	colourLens(
		h,
		ctx,
		c,
		params,
		l,
		if keyed and accent ~= nil then accent else WHITE_KEY,
		if keyed then accent else nil
	)
end

-- one laser unit i: the fan full, swept and tilted on the beat. A beam's yaw of 1 is the fan's half and the level's
-- sweep either side of the unit's aim (Kit keeps it inside a quarter turn); its tilt runs from LaserRise to LaserTilt,
-- never down. The lens follows its beams: lit as its brightest lit beam; in the accent while any lit beam takes it
-- (with none lit, while any beam does), else white
local function writeLaser(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	i: number,
	l: Laser,
	accent: string?,
	span: number
)
	local state = ctx.state
	local L = state.L
	local n = #l.beams
	local o = if l.origin ~= nil then l.origin.Position else Vector3.zero
	local cf = l.lens.CFrame
	local from = cf * o
	local safe = from.Y >= c.laserMinY
	local lit, toned, anyToned = 0, false, false
	for k, e in l.beams do
		local g, yaw, tilt, accented = ClubRave.beam(state, i, k, n)
		local q = if safe then math.round(g * c.steps) / c.steps else 0
		if accented and accent ~= nil and L.fixtures.Lasers then
			colourBeam(h, ctx, c, params, e, accent, accent)
			toned, anyToned = toned or q > 0, true
		else
			colourBeam(h, ctx, c, params, e, WHITE_KEY, nil)
		end
		lit = math.max(lit, q)
		e.beam.Enabled = q > 0
		if q > 0 then
			local phi = span * math.clamp(yaw, -1, 1)
			local pitch = c.laserRise + (c.laserTilt - c.laserRise) * math.clamp(tilt, 0, 1)
			aimBeam(c, e, o, cf, from, phi, pitch, seq(h, L, q), L.LaserBrightness, L.LaserWidth)
		end
	end
	followLens(h, ctx, c, params, l, lit, toned, anyToned, accent)
end

-- Rave and Event: this frame's lasers (ClubRave.lasers) and every unit written
function RaveRigLasers.write(h: Lasers, ctx: Ctx, c: Cache, params: ClubRave.Params, accent: string?)
	local state = ctx.state
	ClubRave.lasers(state, params, if c.lasers[1] ~= nil then #c.lasers[1].beams else 0)
	local span = c.laserFan / 2 + c.laserSweep * state.L.SweepScale
	excludeRays(h, c)
	for i, l in c.lasers do
		writeLaser(h, ctx, c, params, i, l, accent, span)
	end
end

-- a lit beam's transparency on the room's frames at transparency laserT and lit step q, made once each
local function roomSeq(h: Lasers, laserT: number, q: number): NumberSequence
	local byStep = h.roomSeqs[laserT]
	if byStep == nil then
		byStep = {}
		h.roomSeqs[laserT] = byStep
	end
	local made: NumberSequence? = byStep[q]
	if made ~= nil then
		return made
	end
	local s = NumberSequence.new(1 - (1 - laserT) * q)
	byStep[q] = s
	return s
end

-- one laser unit on its room frame f: each beam from its ray, the lens following its beams as in writeLaser
local function writeRoomLaser(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	l: Laser,
	f: RoomTypes.LaserFrame,
	V: RaveRigRoom.BeamValues,
	accent: string?,
	span: number
)
	local o = if l.origin ~= nil then l.origin.Position else Vector3.zero
	local cf = l.lens.CFrame
	local from = cf * o
	local safe = from.Y >= c.laserMinY
	local lit, toned, anyToned = 0, false, false
	for k, e in l.beams do
		local ray = f.rays[k]
		local g = if ray ~= nil and ray.valid then ray.intensity else 0
		local q = if safe then math.round(g * c.steps) / c.steps else 0
		if ray ~= nil and RoomLights.isAccent(ray.role) and accent ~= nil then
			colourBeam(h, ctx, c, params, e, accent, accent)
			toned, anyToned = toned or q > 0, true
		else
			colourBeam(h, ctx, c, params, e, WHITE_KEY, nil)
		end
		lit = math.max(lit, q)
		e.beam.Enabled = q > 0
		if ray ~= nil and q > 0 then
			local phi = span * math.clamp(ray.x, -1, 1)
			local pitch = RoomLights.pitch(ray.y, c.laserRise, c.laserTilt)
			local brightness, w = V.LaserBrightness * f.brightness, V.LaserWidth * f.width
			aimBeam(c, e, o, cf, from, phi, pitch, roomSeq(h, V.LaserT, q), brightness, w)
		end
	end
	followLens(h, ctx, c, params, l, lit, toned, anyToned, accent)
end

-- the room's frames (RaveRigRoom's beams) on every unit: the accent only where the lasers take accents
function RaveRigLasers.writeRoom(
	h: Lasers,
	ctx: Ctx,
	c: Cache,
	params: ClubRave.Params,
	accent: string?,
	room: RaveRigRoom.Beams
)
	local L = ctx.state.L
	local takes = if L ~= nil then L.fixtures.Lasers == true else params.ClubLaserColor == CLUB_LASER.Accent
	local roomAccent = if takes then accent else nil
	local V = room.values
	local span = c.laserFan / 2 + c.laserSweep * V.SweepScale
	excludeRays(h, c)
	for i, l in c.lasers do
		local f = room.frames[i]
		if f ~= nil then
			writeRoomLaser(h, ctx, c, params, l, f, V, roomAccent, span)
		end
	end
end

return table.freeze(RaveRigLasers)
