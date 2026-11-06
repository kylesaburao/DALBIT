--!strict
-- Pins what ECLIPSE's lasers write, frame by frame, on a small fake rig (LaserPinMock, beside this test): every
-- Enabled, Transparency, Brightness, Width0, Width1, Color, target Position, lens Transparency and Color, per object the
-- properties written with their last value that frame, sorted by name, each Raycast's from, direction and params, and
-- how many sequences each frame made. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_pin.luau studio/club/client/ClubRigLasers.luau studio/club/client/LaserAims.luau studio/club/client/LaserSystem.luau studio/club/client/BeamCast.luau
-- The runner passes the sources in as `...`, in SOURCE_ORDER's order. It prints one line per case and ends with the
-- totals; it exits with an error when a case fails. On any failure it prints each failing case's first differing line,
-- then today's whole trace between TRACE_BEGIN and TRACE_END, which is what GOLDEN holds. The rig's numbers are the
-- test's own (Kit's shape, not its values); every case passes its clock and levels in, and the rays hit as scripted.
local LaserPinMock = require("./LaserPinMock")
local ClubRave = require("../../client/ClubRave")
local RoomNames = require("../../client/Show/RoomNames")
local BuildNames = require("../../../build/BuildNames")

local SOURCE_ORDER = { "ClubRigLasers", "LaserAims", "LaserSystem", "BeamCast" }
local sourceTexts = { ... }
local sources: { [string]: string } = {}
for i, name in SOURCE_ORDER do
	sources[name] = assert(sourceTexts[i], "laser_pin: run it by the command in its header")
end
local modules, world = LaserPinMock.load(sources)

-- the entries under test: the step ClubRig's Build file calls, and the functions of the rave's frames
local Club = modules.ClubRigLasers
local Rave = modules.LaserAims
local LaserSystem = modules.LaserSystem

local v3, cframe, rgb = world.v3, world.cframe, world.rgb
local Role = RoomNames.ColourRole
local VIOLET, RED = ClubRave.VIOLET, ClubRave.RED
-- Rave_ClubLaserColor's values (RaveNames publishes them as a set only)
local CLUB_LASER: { [string]: string } = table.freeze({ Accent = "Accent", White = "White", Blue = "Blue" })
for _, value in CLUB_LASER do
	assert(ClubRave.CLUB_LASER[value], "laser_pin: " .. value .. " is not a RaveNames.CLUB_LASER value")
end

local TRACE_BEGIN = "TRACE_BEGIN"
local TRACE_END = "TRACE_END"
local CASE_HEADER = "== "

local MIN_Y = 10
local QUARTER = math.pi / 2
local RIG = table.freeze({
	laserMinY = MIN_Y,
	laserMax = 100,
	laserFan = 0.8,
	laserSweep = 0.2,
	laserRise = 0.1,
	laserTilt = 0.7,
	dim = 0.6,
	laserT = 0.3,
	-- ClubRig's cfg only
	laserPeriod = 8,
	laserTiltPeriod = 16,
	headMin = 0.2,
	-- RaveRig's cache only
	steps = 4,
	white = rgb(1, 0.95, 0.9),
	lensWhite = rgb(0.9, 0.9, 0.8),
})
local BUILT_BEAM = "CS(built)"
local BUILT_LENS = rgb(0.1, 0.2, 0.9)
local BUILT_LENS_T = 0.15
local W0, W1 = 0.2, 0.5
local ACCENT_LIGHT = { [VIOLET] = rgb(0.5, 0, 1), [RED] = rgb(1, 0, 0.1) }
local ACCENT_LENS = { [VIOLET] = rgb(0.6, 0.1, 1), [RED] = rgb(1, 0.1, 0.2) }

local function values(t: number, bright: number, wide: number, sweep: number, accents: boolean): { [string]: any }
	return {
		LaserT = t,
		LaserBrightness = bright,
		LaserWidth = wide,
		SweepScale = sweep,
		fixtures = { Lasers = accents },
		looks = { ClubRave.LOOK.ALTERNATE },
		LookBars = 4,
		SpeedSteps = 1,
		SweepBeats = 8,
		TiltBeats = 16,
		Density = 0.5,
		LowFireBeats = 0,
		LowShare = 0,
		DropFanBeats = 0,
		Cap = 1,
		RampDoublings = 1,
		PulseBeats = 0.5,
	}
end

local function params(colour: string): { [string]: any }
	return {
		ClubLaserColor = colour,
		ClubLaserTone = 0.4,
		BarBeats = 4,
		PhraseBeats = 16,
		GroupMin = 1,
		GroupMax = 2,
		LooksAtOnce = 1,
		PeakAllBeats = 2,
		AccentLit = 0.5,
		GroupSpacing = 0.2,
	}
end

-- one unit's parts: a lens, its Origin if any, its beams and targets as built
local function unit(name: string, at: any, origin: any?, beams: number): any
	local u: any = {
		lens = world.part(name .. ".L", { CFrame = at, Color = BUILT_LENS, Transparency = BUILT_LENS_T }),
		origin = if origin ~= nil then { Position = origin } else nil,
		beams = {},
		targets = {},
	}
	for k = 1, beams do
		u.beams[k] = world.part(name .. ".B" .. k, { Color = BUILT_BEAM, Width0 = W0, Width1 = W1 })
		u.targets[k] = world.part(name .. ".T" .. k, { Position = v3(0, 0, 0) })
	end
	return u
end

-- the rig most cases run on: a lens with an Origin facing the room's axes, and one turned a quarter with none
local function pair(beams: number): { any }
	return {
		unit("U1", cframe(0, 20, 0, 0), v3(0, -0.5, 0), beams),
		unit("U2", cframe(10, 20, -5, QUARTER), nil, beams),
	}
end

-- a lens over LaserMinY whose Origin stands under it, beside a safe one
local function lowPair(beams: number): { any }
	return {
		unit("U1", cframe(0, 20, 0, 0), v3(0, -0.5, 0), beams),
		unit("U2", cframe(5, MIN_Y + 0.2, 0, 0), v3(0, -0.5, 0), beams),
	}
end

-- the local crowd every ray excludes: a player with a character and one with none
local function crowd()
	world.player("Ana", world.model("AnaBody"))
	world.player("Ben", nil)
end

-- the parts' LaserSystem units
local function laserUnits(units: { any }): { any }
	local out = {}
	for i, u in units do
		local bound = {}
		for k, beam in u.beams do
			bound[k] = { beam = beam, target = u.targets[k] }
		end
		out[i] = LaserSystem.unit(u.lens, if u.origin ~= nil then u.origin.Position else v3(0, 0, 0), bound)
	end
	return out
end

-- ClubRig's record over units
local function clubState(units: { any }, hasLasersModel: boolean): any
	crowd()
	local children = if hasLasersModel then { world.model(BuildNames.Rig.Lasers) } else {}
	return {
		cfg = RIG,
		rig = world.model(BuildNames.Rig.Model, children),
		script = world.model("ClubScript"),
		fx = { lasers = laserUnits(units), laserAim = Rave.club(RIG) },
		rays = world.params("clubRays"),
		exclude = {},
		t = 0,
		fan = 0,
		spread = 1,
		hold = false,
		glow = 0.5,
		raving = false,
	}
end

local function clubFrame(s: any, fan: number, t: number)
	s.fan, s.t = fan, t
	world.frame(`fan={fan} t={t} hold={s.hold} raving={s.raving}`)
	Club.step(s)
end

-- RaveRig's cache over units, its handle and its frame record
local function raveRig(units: { any }, hasLasersModel: boolean): (any, any, any)
	crowd()
	local c: any = table.clone(RIG)
	c.rays = world.params("raveRays")
	c.exclude = {}
	c.lasersModel = if hasLasersModel then world.model(BuildNames.Rig.Lasers) else nil
	c.units = laserUnits(units)
	local h = Rave.new(world.model("RaveScript"))
	local ctx: any = { state = {}, accentLight = ACCENT_LIGHT, accentLens = ACCENT_LENS, overLasers = false }
	return h, ctx, c
end

-- the state ClubRave.lasers reads: a drop at beat b of a phrase
local function drop(ctx: any, L: any, b: number, phrase: number)
	local s = ctx.state
	s.L, s.b, s.phrase, s.dir = L, b, phrase, 1
	s.lsection, s.ldropAge, s.lpeak, s.lbuildProgress = ClubRave.DROP, 10, false, 0
	s.unison, s.allRed = false, false
end

local function ray(x: number, y: number, intensity: number, role: string, valid: boolean): { [string]: any }
	return { x = x, y = y, intensity = intensity, role = role, valid = valid }
end

local function roomFrame(rays: { any }, brightness: number, width: number): { [string]: any }
	return { projectorId = "unit", rays = rays, brightness = brightness, width = width }
end

local ROOM_VALUES = { LaserT = 0.5, LaserBrightness = 3, LaserWidth = 1.5, SweepScale = 0.5 }

local cases: { { name: string, run: () -> () } } = {}
local function case(name: string, run: () -> ())
	table.insert(cases, { name = name, run = run })
end

case("club fan rising, then held", function()
	local s = clubState(pair(2), true)
	clubFrame(s, 0.25, 1)
	clubFrame(s, 0.5, 2)
	clubFrame(s, 0.5, 3)
end)

case("club fan full, a hit and no hit, narrowed", function()
	local s = clubState(pair(2), true)
	world.hits = { 0.5, false, 0.25 }
	clubFrame(s, 1, 4)
	s.spread, s.glow = 0.5, 1
	clubFrame(s, 1, 5)
end)

case("club fan falling to dark", function()
	local s = clubState(pair(1), true)
	clubFrame(s, 1, 0)
	clubFrame(s, 0.75, 1)
	clubFrame(s, 0.25, 2)
	clubFrame(s, 0, 3)
	clubFrame(s, 0, 4)
end)

case("club hold stops the beams where they are", function()
	local s = clubState(pair(1), true)
	clubFrame(s, 1, 1)
	s.hold = true
	clubFrame(s, 1, 2)
	clubFrame(s, 0.5, 3)
	clubFrame(s, 0, 4)
end)

case("club lens under LaserMinY", function()
	local s = clubState(lowPair(2), true)
	clubFrame(s, 1, 1)
	clubFrame(s, 0.5, 2)
end)

case("club rig without a Lasers model", function()
	local s = clubState(pair(1), false)
	clubFrame(s, 1, 1)
end)

case("club raving writes nothing and forgets its fan", function()
	local s = clubState(pair(1), true)
	clubFrame(s, 1, 1)
	s.raving = true
	clubFrame(s, 0.5, 2)
	clubFrame(s, 0.25, 3)
	s.raving = false
	clubFrame(s, 1, 4)
end)

local function writeClub(h: any, ctx: any, c: any, colour: string, accent: string?)
	world.frame(`writeClub {colour} accent={accent}`)
	Rave.writeClub(h, ctx, c, params(colour), accent)
end

case("writeClub Accent: toned, written on a change", function()
	local h, ctx, c = raveRig(pair(1), true)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.Accent, RED)
	writeClub(h, ctx, c, CLUB_LASER.Accent, nil)
	writeClub(h, ctx, c, CLUB_LASER.Accent, RED)
end)

case("writeClub White with and without an accent", function()
	local h, ctx, c = raveRig(pair(1), true)
	writeClub(h, ctx, c, CLUB_LASER.White, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.White, nil)
end)

case("writeClub Blue hands the built colours back once", function()
	local h, ctx, c = raveRig(pair(1), true)
	writeClub(h, ctx, c, CLUB_LASER.Blue, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.Blue, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.Blue, nil)
end)

local function write(h: any, ctx: any, c: any, accent: string?, label: string)
	world.frame(`write {label} accent={accent}`)
	Rave.write(h, ctx, c, params(CLUB_LASER.Accent), accent)
end

case("write Rave: white beams, one group dark, then the other", function()
	local h, ctx, c = raveRig(pair(3), true)
	world.hits = { 0.5, false }
	local L = values(0.4, 2, 1.2, 1, false)
	drop(ctx, L, 0, 0)
	write(h, ctx, c, VIOLET, "rave b=0")
	drop(ctx, L, 1.5, 0)
	write(h, ctx, c, VIOLET, "rave b=1.5")
end)

case("write with units of different sizes: the arrays fit the largest", function()
	local h, ctx, c = raveRig({
		unit("U1", cframe(0, 20, 0, 0), v3(0, -0.5, 0), 1),
		unit("U2", cframe(10, 20, -5, QUARTER), nil, 3),
	}, true)
	drop(ctx, values(0.4, 2, 1.2, 1, false), 0, 0)
	ctx.state.unison = true
	write(h, ctx, c, nil, "unison")
end)

case("write Event: accented and white beams, a beam dark, a hit and no hit", function()
	local h, ctx, c = raveRig(pair(3), true)
	world.hits = { false, 0.25 }
	local L = values(0.2, 4, 2, 0.5, true)
	drop(ctx, L, 0, 0)
	write(h, ctx, c, RED, "event b=0")
	drop(ctx, L, 1.25, 0)
	write(h, ctx, c, RED, "event b=1.25")
	drop(ctx, L, 2.25, 0)
	write(h, ctx, c, nil, "event b=2.25")
end)

case("write in unison: every beam lit at the level's steps", function()
	local h, ctx, c = raveRig(pair(3), false)
	drop(ctx, values(0.4, 2, 1.2, 1, true), 0.5, 0)
	ctx.state.unison = true
	write(h, ctx, c, VIOLET, "unison")
	write(h, ctx, c, VIOLET, "unison again")
end)

case("write with a lens under LaserMinY", function()
	local h, ctx, c = raveRig(lowPair(3), true)
	drop(ctx, values(0.2, 4, 2, 0.5, true), 0.5, 0)
	ctx.state.unison = true
	write(h, ctx, c, VIOLET, "low")
end)

local function writeRoom(h: any, ctx: any, c: any, colour: string, accent: string?, frames: { any }, label: string)
	world.frame(`writeRoom {label} {colour} accent={accent}`)
	Rave.writeRoom(h, ctx, c, params(colour), accent, { frames = frames, values = ROOM_VALUES })
end

local function accentRays(): { any }
	return { ray(0.5, 0.5, 1, Role.Accent, true), ray(-0.5, 0.25, 0.3, Role.Base, true) }
end

case("writeRoom: accent role where the level's lasers take accents", function()
	local h, ctx, c = raveRig(pair(2), true)
	world.hits = { 0.5, false }
	ctx.state.L = values(0.2, 4, 2, 0.5, true)
	local frames = { roomFrame(accentRays(), 0.5, 2), roomFrame(accentRays(), 1, 1) }
	writeRoom(h, ctx, c, CLUB_LASER.White, VIOLET, frames, "level takes")
	writeRoom(h, ctx, c, CLUB_LASER.White, nil, frames, "level takes")
end)

case("writeRoom: accent role where the level's lasers don't", function()
	local h, ctx, c = raveRig(pair(2), true)
	ctx.state.L = values(0.2, 4, 2, 0.5, false)
	local frames = { roomFrame(accentRays(), 1, 1) }
	writeRoom(h, ctx, c, CLUB_LASER.Accent, VIOLET, frames, "level refuses")
end)

case("writeRoom at Club: by Rave_ClubLaserColor", function()
	local h, ctx, c = raveRig(pair(2), true)
	local frames = { roomFrame(accentRays(), 1, 1) }
	writeRoom(h, ctx, c, CLUB_LASER.Accent, RED, frames, "club")
	writeRoom(h, ctx, c, CLUB_LASER.White, RED, frames, "club")
end)

case("writeRoom: invalid, missing and dark rays, and a unit with no frame", function()
	local h, ctx, c = raveRig(pair(3), true)
	local frames = {
		roomFrame({ ray(0.5, 0.5, 1, Role.Accent, false), ray(0.5, 0.5, 0, Role.Accent, true) }, 1, 1),
	}
	writeRoom(h, ctx, c, CLUB_LASER.Accent, VIOLET, frames, "none lit")
end)

case("writeRoom: x and y held to their limits", function()
	local h, ctx, c = raveRig(pair(2), true)
	local frames = {
		roomFrame({ ray(1.5, 1.5, 1, Role.Base, true), ray(-1.5, -0.5, 1, Role.ImpactWhite, true) }, 1, 1),
	}
	writeRoom(h, ctx, c, CLUB_LASER.White, nil, frames, "limits")
end)

case("writeRoom with a lens under LaserMinY", function()
	local h, ctx, c = raveRig(lowPair(1), true)
	local rays = { ray(0, 0, 1, Role.Accent, true) }
	writeRoom(h, ctx, c, CLUB_LASER.Accent, VIOLET, { roomFrame(rays, 1, 1), roomFrame(rays, 1, 1) }, "low")
end)

case("handBack: built widths only, unless over", function()
	local h, ctx, c = raveRig(pair(1), true)
	drop(ctx, values(0.4, 2, 1.2, 1, true), 0.5, 0)
	ctx.state.unison = true
	write(h, ctx, c, VIOLET, "lit")
	world.frame("handBack")
	Rave.handBack(ctx, c)
	write(h, ctx, c, VIOLET, "lit again")
	ctx.overLasers = true
	world.frame("handBack over")
	Rave.handBack(ctx, c)
end)

case("handBackColours: built colours once, keys forgotten", function()
	local h, ctx, c = raveRig(pair(1), true)
	world.frame("handBackColours untouched")
	Rave.handBackColours(c)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	world.frame("handBackColours")
	Rave.handBackColours(c)
	world.frame("handBackColours again")
	Rave.handBackColours(c)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
end)

case("colours made once per key across units and frames", function()
	local h, ctx, c = raveRig(pair(2), true)
	writeClub(h, ctx, c, CLUB_LASER.White, nil)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.White, nil)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
end)

case("clearColours: new accents shown on the next write", function()
	local h, ctx, c = raveRig(pair(1), true)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	ctx.accentLight = { [VIOLET] = rgb(0, 1, 0), [RED] = ACCENT_LIGHT[RED] }
	ctx.accentLens = { [VIOLET] = rgb(0, 0.5, 0), [RED] = ACCENT_LENS[RED] }
	writeClub(h, ctx, c, CLUB_LASER.White, nil)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	world.frame("clearColours")
	Rave.clearColours(h)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
	writeClub(h, ctx, c, CLUB_LASER.White, nil)
	writeClub(h, ctx, c, CLUB_LASER.Accent, VIOLET)
end)

case("clearLevels: the level's transparency steps made once until cleared", function()
	local h, ctx, c = raveRig(pair(1), true)
	local L = values(0.4, 2, 1.2, 1, false)
	drop(ctx, L, 0.5, 0)
	ctx.state.unison = true
	write(h, ctx, c, nil, "first")
	L.LaserT = 0.8
	write(h, ctx, c, nil, "new LaserT, same values table")
	world.frame("clearLevels")
	Rave.clearLevels(h)
	write(h, ctx, c, nil, "after clearLevels")
	local rays = { ray(0, 0.5, 1, Role.Base, true) }
	writeRoom(h, ctx, c, CLUB_LASER.White, nil, { roomFrame(rays, 1, 1) }, "room")
	writeRoom(h, ctx, c, CLUB_LASER.White, nil, { roomFrame(rays, 1, 1) }, "room again")
	world.frame("clearLevels")
	Rave.clearLevels(h)
	writeRoom(h, ctx, c, CLUB_LASER.White, nil, { roomFrame(rays, 1, 1) }, "room after clearLevels")
end)

local GOLDEN = [==[
== club fan rising, then held
-- fan=0.25 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U1.B2 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U1.L Transparency=0.512
U1.T1 Position=v(95.947,11.753,25.378)
U1.T2 Position=v(85.052,11.753,-51.147)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U2.B2 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U2.L Transparency=0.512
U2.T1 Position=v(95.947,12.253,25.378)
U2.T2 Position=v(85.052,12.253,-51.147)
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(85.052,12.253,-51.147) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(25.378,12.253,-95.947) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-51.147,12.253,-85.052) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.5 t=2 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U1.B2 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U1.L Transparency=0.300
U1.T1 Position=v(96.282,18.176,19.517)
U1.T2 Position=v(81.081,18.176,-55.471)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U2.B2 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U2.L Transparency=0.300
U2.T1 Position=v(96.282,18.676,19.517)
U2.T2 Position=v(81.081,18.676,-55.471)
ray from=v(0.000,19.500,0.000) dir=v(96.282,18.676,19.517) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(81.081,18.676,-55.471) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(19.517,18.676,-96.282) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-55.471,18.676,-81.081) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.5 t=3 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true
U1.B2 Brightness=0.600 Enabled=true
U1.L Transparency=0.300
U1.T1 Position=v(92.770,27.634,24.538)
U1.T2 Position=v(82.236,27.634,-49.454)
U2.B1 Brightness=0.600 Enabled=true
U2.B2 Brightness=0.600 Enabled=true
U2.L Transparency=0.300
U2.T1 Position=v(92.770,28.134,24.538)
U2.T2 Position=v(82.236,28.134,-49.454)
ray from=v(0.000,19.500,0.000) dir=v(92.770,28.134,24.538) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(82.236,28.134,-49.454) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(24.538,28.134,-92.770) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-49.454,28.134,-82.236) clubRays[Lasers,AnaBody]
== club fan full, a hit and no hit, narrowed
-- fan=1 t=4 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.B2 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(42.418,18.971,17.934)
U1.T2 Position=v(84.835,38.442,-35.868)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.B2 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(21.209,9.735,8.967)
U2.T2 Position=v(42.418,19.471,-17.934)
ray from=v(0.000,19.500,0.000) dir=v(84.835,38.942,35.868) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(84.835,38.942,-35.868) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(35.868,38.942,-84.835) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-35.868,38.942,-84.835) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=1 t=5 hold=false raving=false
U1.B1 Brightness=1.000 Enabled=true
U1.B2 Brightness=1.000 Enabled=true
U1.L Transparency=0.000
U1.T1 Position=v(82.015,48.737,29.143)
U1.T2 Position=v(21.722,11.809,-1.274)
U2.B1 Brightness=1.000 Enabled=true
U2.B2 Brightness=1.000 Enabled=true
U2.L Transparency=0.000
U2.T1 Position=v(41.007,24.618,14.571)
U2.T2 Position=v(86.890,49.237,-5.096)
ray from=v(0.000,19.500,0.000) dir=v(82.015,49.237,29.143) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(86.890,49.237,-5.096) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(29.143,49.237,-82.015) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-5.096,49.237,-86.890) clubRays[Lasers,AnaBody]
== club fan falling to dark
-- fan=1 t=0 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(91.646,9.483,38.747)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(91.646,9.983,38.747)
ray from=v(0.000,19.500,0.000) dir=v(91.646,9.983,38.747) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(38.747,9.983,-91.646) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.75 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.403)
U1.L Transparency=0.088
U1.T1 Position=v(95.947,11.753,25.378)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.403)
U2.L Transparency=0.088
U2.T1 Position=v(95.947,12.253,25.378)
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(25.378,12.253,-95.947) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.25 t=2 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U1.L Transparency=0.512
U1.T1 Position=v(96.282,18.176,19.517)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.897)
U2.L Transparency=0.512
U2.T1 Position=v(96.282,18.676,19.517)
ray from=v(0.000,19.500,0.000) dir=v(96.282,18.676,19.517) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(19.517,18.676,-96.282) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0 t=3 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=false Transparency=NS(1.000)
U1.L Transparency=0.600
U2.B1 Brightness=0.600 Enabled=false Transparency=NS(1.000)
U2.L Transparency=0.600
made colours=0 levels=1
-- fan=0 t=4 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=false
U1.L Transparency=0.600
U2.B1 Brightness=0.600 Enabled=false
U2.L Transparency=0.600
== club hold stops the beams where they are
-- fan=1 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(95.947,11.753,25.378)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(95.947,12.253,25.378)
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(25.378,12.253,-95.947) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=1 t=2 hold=true raving=false
U1.B1 Brightness=0.600 Enabled=true
U1.L Transparency=0.000
U2.B1 Brightness=0.600 Enabled=true
U2.L Transparency=0.000
-- fan=0.5 t=3 hold=true raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U1.L Transparency=0.300
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U2.L Transparency=0.300
made colours=0 levels=1
-- fan=0 t=4 hold=true raving=false
U1.B1 Brightness=0.600 Enabled=false Transparency=NS(1.000)
U1.L Transparency=0.600
U2.B1 Brightness=0.600 Enabled=false Transparency=NS(1.000)
U2.L Transparency=0.600
made colours=0 levels=1
== club lens under LaserMinY
-- fan=1 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.B2 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(95.947,11.753,25.378)
U1.T2 Position=v(85.052,11.753,-51.147)
U2.B1 Brightness=0.600 Enabled=false Transparency=NS(0.300)
U2.B2 Brightness=0.600 Enabled=false Transparency=NS(0.300)
U2.L Transparency=0.600
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(85.052,12.253,-51.147) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.5 t=2 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U1.B2 Brightness=0.600 Enabled=true Transparency=NS(0.650)
U1.L Transparency=0.300
U1.T1 Position=v(96.282,18.176,19.517)
U1.T2 Position=v(81.081,18.176,-55.471)
U2.B1 Brightness=0.600 Enabled=false Transparency=NS(0.650)
U2.B2 Brightness=0.600 Enabled=false Transparency=NS(0.650)
U2.L Transparency=0.600
ray from=v(0.000,19.500,0.000) dir=v(96.282,18.676,19.517) clubRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(81.081,18.676,-55.471) clubRays[Lasers,AnaBody]
made colours=0 levels=1
== club rig without a Lasers model
-- fan=1 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(95.947,11.753,25.378)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(95.947,12.253,25.378)
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[ClubScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(25.378,12.253,-95.947) clubRays[ClubScript,AnaBody]
made colours=0 levels=1
== club raving writes nothing and forgets its fan
-- fan=1 t=1 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(95.947,11.753,25.378)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(95.947,12.253,25.378)
ray from=v(0.000,19.500,0.000) dir=v(95.947,12.253,25.378) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(25.378,12.253,-95.947) clubRays[Lasers,AnaBody]
made colours=0 levels=1
-- fan=0.5 t=2 hold=false raving=true
-- fan=0.25 t=3 hold=false raving=true
-- fan=1 t=4 hold=false raving=false
U1.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U1.L Transparency=0.000
U1.T1 Position=v(84.835,38.442,35.868)
U2.B1 Brightness=0.600 Enabled=true Transparency=NS(0.300)
U2.L Transparency=0.000
U2.T1 Position=v(84.835,38.942,35.868)
ray from=v(0.000,19.500,0.000) dir=v(84.835,38.942,35.868) clubRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(35.868,38.942,-84.835) clubRays[Lasers,AnaBody]
made colours=0 levels=1
== writeClub Accent: toned, written on a change
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
made colours=1 levels=0
-- writeClub Accent accent=Violet
-- writeClub Accent accent=Red
U1.B1 Color=CSc(1.000,0.570,0.580)
U1.L Color=c(0.940,0.580,0.560)
U2.B1 Color=CSc(1.000,0.570,0.580)
U2.L Color=c(0.940,0.580,0.560)
made colours=1 levels=0
-- writeClub Accent accent=nil
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
made colours=1 levels=0
-- writeClub Accent accent=Red
U1.B1 Color=CSc(1.000,0.570,0.580)
U1.L Color=c(0.940,0.580,0.560)
U2.B1 Color=CSc(1.000,0.570,0.580)
U2.L Color=c(0.940,0.580,0.560)
== writeClub White with and without an accent
-- writeClub White accent=Violet
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
made colours=1 levels=0
-- writeClub White accent=nil
== writeClub Blue hands the built colours back once
-- writeClub Blue accent=Violet
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
made colours=1 levels=0
-- writeClub Blue accent=Violet
U1.B1 Color=CS(built)
U1.L Color=c(0.100,0.200,0.900)
U2.B1 Color=CS(built)
U2.L Color=c(0.100,0.200,0.900)
-- writeClub Blue accent=nil
== write Rave: white beams, one group dark, then the other
-- write rave b=0 accent=Violet
U1.B1 Color=CSc(1.000,0.950,0.900) Enabled=false
U1.B2 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B3 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T2 Position=v(44.030,22.367,-6.205)
U1.T3 Position=v(85.940,45.234,-22.862)
U2.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B2 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B3 Color=CSc(1.000,0.950,0.900) Enabled=false
U2.L Color=c(0.900,0.900,0.800) Transparency=0.000
U2.T1 Position=v(42.970,22.867,11.431)
U2.T2 Position=v(88.059,45.734,12.409)
ray from=v(0.000,19.500,0.000) dir=v(88.059,45.734,-12.409) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(85.940,45.734,-22.862) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(22.862,45.734,-85.940) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(12.409,45.734,-88.059) raveRays[Lasers,AnaBody]
made colours=1 levels=1
-- write rave b=1.5 accent=Violet
U1.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B2 Enabled=false
U1.B3 Enabled=false
U1.L Transparency=0.000
U1.T1 Position=v(45.135,18.971,-9.149)
U2.B1 Enabled=false
U2.B2 Enabled=false
U2.B3 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Transparency=0.000
U2.T3 Position=v(90.270,38.942,18.299)
ray from=v(0.000,19.500,0.000) dir=v(90.270,38.942,-18.299) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(18.299,38.942,-90.270) raveRays[Lasers,AnaBody]
== write with units of different sizes: the arrays fit the largest
-- write unison accent=nil
U1.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(81.096,48.536,31.921)
U2.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B2 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B3 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Color=c(0.900,0.900,0.800) Transparency=0.000
U2.T1 Position=v(86.799,49.036,-7.833)
U2.T2 Position=v(85.237,49.036,-18.168)
U2.T3 Position=v(81.096,49.036,-31.921)
ray from=v(0.000,19.500,0.000) dir=v(81.096,49.036,31.921) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-7.833,49.036,-86.799) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-18.168,49.036,-85.237) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-31.921,49.036,-81.096) raveRays[Lasers,AnaBody]
made colours=1 levels=1
== write Event: accented and white beams, a beam dark, a hit and no hit
-- write event b=0 accent=Red
U1.B1 Color=CSc(1.000,0.950,0.900) Enabled=false
U1.B2 Brightness=4.000 Color=CSc(1.000,0.000,0.100) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.B3 Brightness=4.000 Color=CSc(1.000,0.000,0.100) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.L Color=c(1.000,0.100,0.200) Transparency=0.000
U1.T2 Position=v(88.325,45.234,-10.352)
U1.T3 Position=v(21.713,10.933,-4.779)
U2.B1 Brightness=4.000 Color=CSc(1.000,0.000,0.100) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U2.B2 Brightness=4.000 Color=CSc(1.000,0.000,0.100) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U2.B3 Color=CSc(1.000,0.950,0.900) Enabled=false
U2.L Color=c(1.000,0.100,0.200) Transparency=0.000
U2.T1 Position=v(86.850,45.734,19.118)
U2.T2 Position=v(22.081,11.433,2.588)
ray from=v(0.000,19.500,0.000) dir=v(88.325,45.734,-10.352) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(86.850,45.734,-19.118) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(19.118,45.734,-86.850) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(10.352,45.734,-88.325) raveRays[Lasers,AnaBody]
made colours=2 levels=1
-- write event b=1.25 accent=Red
U1.B1 Brightness=4.000 Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.B2 Enabled=false
U1.B3 Enabled=false
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(91.043,40.162,-7.605)
U2.B1 Enabled=false
U2.B2 Enabled=false
U2.B3 Brightness=4.000 Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U2.L Color=c(0.900,0.900,0.800) Transparency=0.000
U2.T3 Position=v(22.761,10.165,1.901)
ray from=v(0.000,19.500,0.000) dir=v(91.043,40.662,-7.605) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(7.605,40.662,-91.043) raveRays[Lasers,AnaBody]
-- write event b=2.25 accent=nil
U1.B1 Enabled=false
U1.B2 Brightness=4.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.B3 Brightness=4.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.L Transparency=0.000
U1.T2 Position=v(77.661,59.520,-19.142)
U1.T3 Position=v(18.840,14.505,-6.700)
U2.B1 Brightness=4.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U2.B2 Brightness=4.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U2.B3 Enabled=false
U2.L Transparency=0.000
U2.T1 Position=v(75.362,60.020,26.800)
U2.T2 Position=v(19.415,15.005,4.786)
ray from=v(0.000,19.500,0.000) dir=v(77.661,60.020,-19.142) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(75.362,60.020,-26.800) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(26.800,60.020,-75.362) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(19.142,60.020,-77.661) raveRays[Lasers,AnaBody]
== write in unison: every beam lit at the level's steps
-- write unison accent=Violet
U1.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B2 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B3 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Color=c(0.600,0.100,1.000) Transparency=0.000
U1.T1 Position=v(87.931,45.234,13.289)
U1.T2 Position=v(88.919,45.234,-1.334)
U1.T3 Position=v(88.120,45.234,-11.969)
U2.B1 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B2 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B3 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Color=c(0.600,0.100,1.000) Transparency=0.000
U2.T1 Position=v(88.120,45.734,11.969)
U2.T2 Position=v(88.919,45.734,1.334)
U2.T3 Position=v(87.931,45.734,-13.289)
ray from=v(0.000,19.500,0.000) dir=v(87.931,45.734,13.289) raveRays[RaveScript,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.919,45.734,-1.334) raveRays[RaveScript,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.120,45.734,-11.969) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(11.969,45.734,-88.120) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(1.334,45.734,-88.919) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-13.289,45.734,-87.931) raveRays[RaveScript,AnaBody]
made colours=2 levels=1
-- write unison again accent=Violet
U1.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B2 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.B3 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Transparency=0.000
U1.T1 Position=v(87.931,45.234,13.289)
U1.T2 Position=v(88.919,45.234,-1.334)
U1.T3 Position=v(88.120,45.234,-11.969)
U2.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B2 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.B3 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Transparency=0.000
U2.T1 Position=v(88.120,45.734,11.969)
U2.T2 Position=v(88.919,45.734,1.334)
U2.T3 Position=v(87.931,45.734,-13.289)
ray from=v(0.000,19.500,0.000) dir=v(87.931,45.734,13.289) raveRays[RaveScript,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.919,45.734,-1.334) raveRays[RaveScript,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.120,45.734,-11.969) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(11.969,45.734,-88.120) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(1.334,45.734,-88.919) raveRays[RaveScript,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-13.289,45.734,-87.931) raveRays[RaveScript,AnaBody]
== write with a lens under LaserMinY
-- write low accent=Violet
U1.B1 Brightness=4.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.B2 Brightness=4.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.B3 Brightness=4.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.200) Width0=0.400 Width1=1.000
U1.L Color=c(0.600,0.100,1.000) Transparency=0.000
U1.T1 Position=v(88.235,45.234,11.087)
U1.T2 Position=v(88.922,45.234,-1.112)
U1.T3 Position=v(88.367,45.234,-9.983)
U2.B1 Color=CSc(0.500,0.000,1.000) Enabled=false
U2.B2 Color=CSc(0.500,0.000,1.000) Enabled=false
U2.B3 Color=CSc(1.000,0.950,0.900) Enabled=false
U2.L Color=c(0.600,0.100,1.000) Transparency=0.600
ray from=v(0.000,19.500,0.000) dir=v(88.235,45.734,11.087) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.922,45.734,-1.112) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(88.367,45.734,-9.983) raveRays[Lasers,AnaBody]
made colours=2 levels=1
== writeRoom: accent role where the level's lasers take accents
-- writeRoom level takes White accent=Violet
U1.B1 Brightness=1.500 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.500) Width0=0.600 Width1=1.500
U1.B2 Brightness=1.500 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.875) Width0=0.600 Width1=1.500
U1.L Color=c(0.600,0.100,1.000) Transparency=0.000
U1.T1 Position=v(44.621,18.971,-11.394)
U1.T2 Position=v(93.879,24.240,23.971)
U2.B1 Brightness=3.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U2.B2 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.875) Width0=0.300 Width1=0.750
U2.L Color=c(0.600,0.100,1.000) Transparency=0.000
U2.T1 Position=v(44.621,19.471,-11.394)
U2.T2 Position=v(93.879,24.740,23.971)
ray from=v(0.000,19.500,0.000) dir=v(89.243,38.942,-22.787) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(93.879,24.740,23.971) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-22.787,38.942,-89.243) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(23.971,24.740,-93.879) raveRays[Lasers,AnaBody]
made colours=2 levels=2
-- writeRoom level takes White accent=nil
U1.B1 Brightness=1.500 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.600 Width1=1.500
U1.B2 Brightness=1.500 Enabled=true Transparency=NS(0.875) Width0=0.600 Width1=1.500
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(44.621,18.971,-11.394)
U1.T2 Position=v(93.879,24.240,23.971)
U2.B1 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U2.B2 Brightness=3.000 Enabled=true Transparency=NS(0.875) Width0=0.300 Width1=0.750
U2.L Color=c(0.900,0.900,0.800) Transparency=0.000
U2.T1 Position=v(44.621,19.471,-11.394)
U2.T2 Position=v(93.879,24.740,23.971)
ray from=v(0.000,19.500,0.000) dir=v(89.243,38.942,-22.787) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(93.879,24.740,23.971) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(-22.787,38.942,-89.243) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(23.971,24.740,-93.879) raveRays[Lasers,AnaBody]
== writeRoom: accent role where the level's lasers don't
-- writeRoom level refuses Accent accent=Violet
U1.B1 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.B2 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.875) Width0=0.300 Width1=0.750
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(89.243,38.442,-22.787)
U1.T2 Position=v(93.879,24.240,23.971)
ray from=v(0.000,19.500,0.000) dir=v(89.243,38.942,-22.787) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(93.879,24.740,23.971) raveRays[Lasers,AnaBody]
made colours=1 levels=2
== writeRoom at Club: by Rave_ClubLaserColor
-- writeRoom club Accent accent=Red
U1.B1 Brightness=3.000 Color=CSc(1.000,0.000,0.100) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.B2 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.875) Width0=0.300 Width1=0.750
U1.L Color=c(1.000,0.100,0.200) Transparency=0.000
U1.T1 Position=v(89.243,38.442,-22.787)
U1.T2 Position=v(93.879,24.240,23.971)
ray from=v(0.000,19.500,0.000) dir=v(89.243,38.942,-22.787) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(93.879,24.740,23.971) raveRays[Lasers,AnaBody]
made colours=2 levels=2
-- writeRoom club White accent=Red
U1.B1 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.B2 Brightness=3.000 Enabled=true Transparency=NS(0.875) Width0=0.300 Width1=0.750
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(89.243,38.442,-22.787)
U1.T2 Position=v(93.879,24.240,23.971)
ray from=v(0.000,19.500,0.000) dir=v(89.243,38.942,-22.787) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(93.879,24.740,23.971) raveRays[Lasers,AnaBody]
== writeRoom: invalid, missing and dark rays, and a unit with no frame
-- writeRoom none lit Accent accent=Violet
U1.B1 Color=CSc(0.500,0.000,1.000) Enabled=false
U1.B2 Color=CSc(0.500,0.000,1.000) Enabled=false
U1.B3 Color=CSc(1.000,0.950,0.900) Enabled=false
U1.L Color=c(0.600,0.100,1.000) Transparency=0.600
made colours=2 levels=0
== writeRoom: x and y held to their limits
-- writeRoom limits White accent=nil
U1.B1 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.B2 Brightness=3.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(67.121,63.922,-36.668)
U1.T2 Position=v(87.320,9.483,47.703)
ray from=v(0.000,19.500,0.000) dir=v(67.121,64.422,-36.668) raveRays[Lasers,AnaBody]
ray from=v(0.000,19.500,0.000) dir=v(87.320,9.983,47.703) raveRays[Lasers,AnaBody]
made colours=1 levels=1
== writeRoom with a lens under LaserMinY
-- writeRoom low Accent accent=Violet
U1.B1 Brightness=3.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.L Color=c(0.600,0.100,1.000) Transparency=0.000
U1.T1 Position=v(99.500,9.483,0.000)
U2.B1 Color=CSc(0.500,0.000,1.000) Enabled=false
U2.L Color=c(0.600,0.100,1.000) Transparency=0.600
ray from=v(0.000,19.500,0.000) dir=v(99.500,9.983,0.000) raveRays[Lasers,AnaBody]
made colours=1 levels=1
== handBack: built widths only, unless over
-- write lit accent=Violet
U1.B1 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Color=c(0.600,0.100,1.000) Transparency=0.000
U1.T1 Position=v(99.056,13.207,0.000)
U2.B1 Brightness=2.000 Color=CSc(0.500,0.000,1.000) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Color=c(0.600,0.100,1.000) Transparency=0.000
U2.T1 Position=v(99.056,13.707,0.000)
ray from=v(0.000,19.500,0.000) dir=v(99.056,13.707,0.000) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(0.000,13.707,-99.056) raveRays[Lasers,AnaBody]
made colours=1 levels=1
-- handBack
U1.B1 Width0=0.200 Width1=0.500
U2.B1 Width0=0.200 Width1=0.500
-- write lit again accent=Violet
U1.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Transparency=0.000
U1.T1 Position=v(99.056,13.207,0.000)
U2.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Transparency=0.000
U2.T1 Position=v(99.056,13.707,0.000)
ray from=v(0.000,19.500,0.000) dir=v(99.056,13.707,0.000) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(0.000,13.707,-99.056) raveRays[Lasers,AnaBody]
-- handBack over
U1.B1 Transparency=NS(0.300) Width0=0.200 Width1=0.500
U1.L Transparency=0.150
U2.B1 Transparency=NS(0.300) Width0=0.200 Width1=0.500
U2.L Transparency=0.150
made colours=0 levels=1
== handBackColours: built colours once, keys forgotten
-- handBackColours untouched
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
made colours=1 levels=0
-- handBackColours
U1.B1 Color=CS(built)
U1.L Color=c(0.100,0.200,0.900)
U2.B1 Color=CS(built)
U2.L Color=c(0.100,0.200,0.900)
-- handBackColours again
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
== colours made once per key across units and frames
-- writeClub White accent=nil
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.B2 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.B2 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
made colours=1 levels=0
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.B2 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.B2 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
made colours=1 levels=0
-- writeClub White accent=nil
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.B2 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.B2 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.B2 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.B2 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
== clearColours: new accents shown on the next write
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
made colours=1 levels=0
-- writeClub White accent=nil
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
made colours=1 levels=0
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.800,0.570,0.940)
U1.L Color=c(0.780,0.580,0.880)
U2.B1 Color=CSc(0.800,0.570,0.940)
U2.L Color=c(0.780,0.580,0.880)
-- clearColours
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.600,0.970,0.540)
U1.L Color=c(0.540,0.740,0.480)
U2.B1 Color=CSc(0.600,0.970,0.540)
U2.L Color=c(0.540,0.740,0.480)
made colours=1 levels=0
-- writeClub White accent=nil
U1.B1 Color=CSc(1.000,0.950,0.900)
U1.L Color=c(0.900,0.900,0.800)
U2.B1 Color=CSc(1.000,0.950,0.900)
U2.L Color=c(0.900,0.900,0.800)
made colours=1 levels=0
-- writeClub Accent accent=Violet
U1.B1 Color=CSc(0.600,0.970,0.540)
U1.L Color=c(0.540,0.740,0.480)
U2.B1 Color=CSc(0.600,0.970,0.540)
U2.L Color=c(0.540,0.740,0.480)
== clearLevels: the level's transparency steps made once until cleared
-- write first accent=nil
U1.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Color=c(0.900,0.900,0.800) Transparency=0.000
U1.T1 Position=v(99.056,13.207,0.000)
U2.B1 Brightness=2.000 Color=CSc(1.000,0.950,0.900) Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Color=c(0.900,0.900,0.800) Transparency=0.000
U2.T1 Position=v(99.056,13.707,0.000)
ray from=v(0.000,19.500,0.000) dir=v(99.056,13.707,0.000) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(0.000,13.707,-99.056) raveRays[Lasers,AnaBody]
made colours=1 levels=1
-- write new LaserT, same values table accent=nil
U1.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U1.L Transparency=0.000
U1.T1 Position=v(99.056,13.207,0.000)
U2.B1 Brightness=2.000 Enabled=true Transparency=NS(0.400) Width0=0.240 Width1=0.600
U2.L Transparency=0.000
U2.T1 Position=v(99.056,13.707,0.000)
ray from=v(0.000,19.500,0.000) dir=v(99.056,13.707,0.000) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(0.000,13.707,-99.056) raveRays[Lasers,AnaBody]
-- clearLevels
-- write after clearLevels accent=nil
U1.B1 Brightness=2.000 Enabled=true Transparency=NS(0.800) Width0=0.240 Width1=0.600
U1.L Transparency=0.000
U1.T1 Position=v(99.056,13.207,0.000)
U2.B1 Brightness=2.000 Enabled=true Transparency=NS(0.800) Width0=0.240 Width1=0.600
U2.L Transparency=0.000
U2.T1 Position=v(99.056,13.707,0.000)
ray from=v(0.000,19.500,0.000) dir=v(99.056,13.707,0.000) raveRays[Lasers,AnaBody]
ray from=v(10.000,20.000,-5.000) dir=v(0.000,13.707,-99.056) raveRays[Lasers,AnaBody]
made colours=0 levels=1
-- writeRoom room White accent=nil
U1.B1 Brightness=3.000 Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.L Transparency=0.000
U1.T1 Position=v(92.106,38.442,0.000)
ray from=v(0.000,19.500,0.000) dir=v(92.106,38.942,0.000) raveRays[Lasers,AnaBody]
made colours=0 levels=1
-- writeRoom room again White accent=nil
U1.B1 Brightness=3.000 Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.L Transparency=0.000
U1.T1 Position=v(92.106,38.442,0.000)
ray from=v(0.000,19.500,0.000) dir=v(92.106,38.942,0.000) raveRays[Lasers,AnaBody]
-- clearLevels
-- writeRoom room after clearLevels White accent=nil
U1.B1 Brightness=3.000 Enabled=true Transparency=NS(0.500) Width0=0.300 Width1=0.750
U1.L Transparency=0.000
U1.T1 Position=v(92.106,38.442,0.000)
ray from=v(0.000,19.500,0.000) dir=v(92.106,38.942,0.000) raveRays[Lasers,AnaBody]
made colours=0 levels=1
]==]

-- a trace's lines by case
local function byCase(text: string): { [string]: { string } }
	local found: { [string]: { string } } = {}
	local current = ""
	for _, line in string.split(text, "\n") do
		if string.sub(line, 1, #CASE_HEADER) == CASE_HEADER then
			current = string.sub(line, #CASE_HEADER + 1)
			found[current] = {}
		elseif line ~= "" then
			table.insert(found[current], line)
		end
	end
	return found
end

-- the first line where a case's trace leaves the golden one, or nil when they agree
local function firstDifference(got: { string }, want: { string }?): string?
	if want == nil then
		return "no golden trace"
	end
	for i = 1, math.max(#got, #want) do
		if got[i] ~= want[i] then
			return `line {i}: got "{got[i]}", golden "{want[i]}"`
		end
	end
	return nil
end

for _, c in cases do
	world.begin(c.name)
	c.run()
end
local trace = world.text()
local got, want = byCase(trace), byCase(GOLDEN)
local passed, failed = 0, 0
for _, c in cases do
	local difference = firstDifference(got[c.name], want[c.name])
	if difference == nil then
		passed += 1
		print("PASS  " .. c.name)
	else
		failed += 1
		print("FAIL  " .. c.name .. ": " .. difference)
	end
end
print(`laser_pin: {passed} passed, {failed} failed`)
if failed > 0 then
	print(TRACE_BEGIN)
	print(trace)
	print(TRACE_END)
	error("laser_pin: " .. failed .. " failed")
end
