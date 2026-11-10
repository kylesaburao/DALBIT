--!strict
-- Offline tests for ECLIPSE's aim inputs (studio/club/client/LaserAims.luau): the club sweep's sums and what hold and a dark
-- fan leave out, the rave's beam under ClubRave.beam (a scripted beam), a unit under LaserMinY making no transparency step,
-- the room's rays (an invalid ray dark, the accent only where the lasers take it, a unit with no frame holding with
-- one warning), the colour keys and each key's colour made once, the caches cleared, and the rays' exclude list; and
-- ClubRigLasers' step (studio/club/client/ClubRigLasers.luau), which drives that sweep. The writes themselves are
-- laser_system.luau's and the casts beam_cast.luau's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/laser_aims.luau studio/club/client/LaserAims.luau studio/club/client/ClubRigLasers.luau kit studio/npc/tests/kit.luau
-- The runner passes LaserAims' and ClubRigLasers' sources, Kit's source and studio/npc/tests/kit.luau (the Roblox stubs'
-- host) in as `...`; the two modules run under this test's stand-ins for the Roblox globals and for LaserSystem (the calls
-- recorded). The tests with a rig of their own numbers check the sums; the ones on kitRig and kitLevel read Kit's. It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local BuildNames = require("../../build/BuildNames")
local ClubRaveReal = require("../client/ClubRave")
local EclipseShowNames = require("../client/EclipseShowNames")
local LaserVenueInput = require("../client/Show/Laser/LaserVenueInput")
local VenueNames = require("../client/VenueNames")
local loadKit = require("./KitShim")
local RoomLights = require("../client/RoomLights")
local RoomNames = require("../client/Show/RoomNames")

local source, clubLasersSource, kitSrc, stubsHostSrc = ...
assert(type(source) == "string", "laser_aims: run it by the command in its header")
assert(type(clubLasersSource) == "string", "laser_aims: run it by the command in its header")
local Kit = loadKit(kitSrc, stubsHostSrc)

local VIOLET, RED = ClubRaveReal.VIOLET, ClubRaveReal.RED
-- Rave_ClubLaserColor's values and the white colour key, LaserAims' own (it publishes neither)
local CLUB_LASER = table.freeze({ Accent = "Accent", White = "White", Blue = "Blue" })
local WHITE_KEY = CLUB_LASER.White
local TURN = 2 * math.pi
local NEAR = 1e-9

local passed, failed = 0, 0
local function test(name: string, run: () -> ())
	local ok: boolean, reason: any = pcall(function(): any
		run()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(reason))
	end
end
local function eq(got: any, want: any, what: string)
	if got ~= want then
		error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2)
	end
end
local function near(got: number, want: number, what: string)
	if math.abs(got - want) > NEAR then
		error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2)
	end
end

-- the stand-ins
local made = { numbers = 0, colours = 0 }
local warnings: { string } = {}
local function colour(r: number, g: number, b: number): any
	return {
		r = r,
		g = g,
		b = b,
		Lerp = function(self: any, to: any, share: number): any
			return colour(
				self.r + (to.r - self.r) * share,
				self.g + (to.g - self.g) * share,
				self.b + (to.b - self.b) * share
			)
		end,
	}
end
-- what the stand-in for BeamCast.characters appends (the real one: beam_cast)
local CHARACTERS = {}
local handedBack = 0
local drives: { any }, colourCalls: { any }, handBacks: { any } = {}, {}, {}
local beamScript = { g = 1, yaw = 0, tilt = 0, accented = false }
local lasersCalls: { any } = {}
local clubRave = setmetatable({
	beam = function(_state: any, _i: number, _k: number, _n: number): (number, number, number, boolean)
		return beamScript.g, beamScript.yaw, beamScript.tilt, beamScript.accented
	end,
	lasers = function(state: any, params: any, n: number)
		table.insert(lasersCalls, { state = state, params = params, n = n })
	end,
}, { __index = ClubRaveReal })
local laserSystem = {
	shot = function()
		return {}
	end,
	drive = function(units: any, aim: any, d: any)
		table.insert(drives, { units = units, aim = aim, d = d })
	end,
	handBack = function(units: any, rest: any)
		table.insert(handBacks, { units = units, rest = rest })
	end,
	handBackColours = function(_units: any)
		handedBack += 1
	end,
	colours = function(units: any, key: string, beamColour: any, lensColour: any)
		table.insert(colourCalls, { units = units, key = key, beamColour = beamColour, lensColour = lensColour })
	end,
}
local MODULES: { [string]: any } = {
	["./BeamCast"] = {
		characters = function(list: { any })
			table.insert(list, CHARACTERS)
		end,
	},
	["./ClubRave"] = clubRave,
	["./ClubSweep"] = require("../client/ClubSweep"),
	["./LaserSystem"] = laserSystem,
	["./RaveRigState"] = {},
	["./RigCache"] = {},
	["./RoomLights"] = RoomLights,
	["./Show/RoomTypes"] = {},
}
local env: any = {
	assert = assert,
	error = error,
	math = math,
	table = table,
	require = function(path: string): any
		return assert(MODULES[path], "laser_aims: unexpected require " .. path)
	end,
	warn = function(message: string)
		table.insert(warnings, message)
	end,
	Vector3 = {
		new = function(x: number, y: number, z: number): any
			return { X = x, Y = y, Z = z }
		end,
	},
	Color3 = {
		new = function()
			return colour(0, 0, 0)
		end,
	},
	ColorSequence = {
		new = function(c: any): any
			made.colours += 1
			return { seq = c }
		end,
	},
	NumberSequence = {
		new = function(n: number): any
			made.numbers += 1
			return { value = n }
		end,
	},
	RaycastParams = {
		new = function()
			return {}
		end,
	},
}
local function loadModule(moduleSource: string, name: string): any
	local chunk = assert(loadstring(moduleSource, name))
	setfenv(chunk, env)
	return chunk()
end
local LaserAims: any = loadModule(source, "LaserAims")
MODULES["./ClubRigState"] = {}
MODULES["./LaserAims"] = LaserAims
MODULES["../DalbitShared/BuildNames"] = BuildNames
MODULES["../DalbitShared/Kit"] = Kit
MODULES["./EclipseShowNames"] = EclipseShowNames
MODULES["./Show/Laser/LaserVenueInput"] = LaserVenueInput
MODULES["./VenueNames"] = VenueNames
local ClubRigLasers: any = loadModule(clubLasersSource, "ClubRigLasers")

-- a fresh Shot, as LaserSystem clears it
local function shot(safe: boolean?): any
	return { level = 0, dir = nil, max = 0, fire = false, accented = false, safe = safe ~= false }
end

local function dirOf(phi: number, pitch: number): (number, number, number)
	return math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi)
end

local function sameDir(dir: any, phi: number, pitch: number, what: string)
	local x, y, z = dirOf(phi, pitch)
	near(dir.X, x, what .. " x")
	near(dir.Y, y, what .. " y")
	near(dir.Z, z, what .. " z")
end

local CLUB = table.freeze({
	dim = 0.6,
	headMin = 0.2,
	laserT = 0.3,
	laserFan = 0.8,
	laserRise = 0.1,
	laserTilt = 0.7,
	laserTiltPeriod = 16,
	laserSweep = 0.2,
	laserPeriod = 8,
	laserMax = 100,
	laserMinY = 10,
})

test("club: the fan's ease, the sweep's sums, cast each frame, no key", function()
	local c = LaserAims.club(CLUB)
	local rays = {}
	local before = made.numbers
	local t, fan, spread, glow = 3, 0.5, 0.75, 0.5
	local tr = LaserAims.clubFrame(c, t, fan, spread, glow, false, rays, nil)
	near(tr, 1 - 0.7 * (1 - math.cos(math.pi * fan)) / 2, "the transparency")
	eq(made.numbers, before + 1, "a changed transparency's sequence")
	eq(c.drive.params, rays, "the rays")
	local out = shot()
	c.aim(out, 1, {}, 2, 3)
	near(out.level, (1 - tr) / 0.7, "the level")
	eq(out.max, CLUB.laserMax, "the reach")
	eq(out.fire, true, "cast")
	eq(out.key, nil, "no colour key")
	eq(out.width, nil, "no width")
	near(out.t.value, tr, "the sequence")
	near(out.brightness, 0.2 + 0.8 * glow, "the brightness")
	local sweep = 0.2 * math.sin(TURN * t / 8)
	local phi = spread * (0.8 * 1 / 2 - 0.4) + sweep
	local pitch = 0.1 + 0.6 * (1 - math.cos(TURN * t / 16)) / 2
	sameDir(out.dir, phi, pitch, "the direction")
	eq(c.drive.endsFirst, true, "ClubRig's order")
	-- a unit under LaserMinY: dark and unaimed, its brightness and transparency still written
	out = shot(false)
	c.aim(out, 1, {}, 1, 1)
	eq(out.level, 0, "unsafe: dark")
	eq(out.dir, nil, "unsafe: no direction")
	near(out.brightness, 0.2 + 0.8 * glow, "unsafe: the brightness")
	eq(c.drive.lens.key(true, false, false), nil, "the lens keeps its colour")
	-- the same transparency again makes no sequence and leaves it alone
	LaserAims.clubFrame(c, t + 1, fan, spread, glow, false, rays, tr)
	eq(made.numbers, before + 1, "no new sequence")
	out = shot()
	c.aim(out, 1, {}, 1, 1)
	eq(out.t, nil, "the transparency left alone")
end)

test("club: one beam's yaw is the fan's start; hold keeps the ends; a dark fan is level 0 with no direction", function()
	local c = LaserAims.club(CLUB)
	LaserAims.clubFrame(c, 0, 1, 1, 1, false, {}, nil)
	local out = shot()
	c.aim(out, 1, {}, 1, 1)
	sameDir(out.dir, -0.4, 0.1, "one beam")
	near(out.level, 1, "the full fan")
	LaserAims.clubFrame(c, 1, 1, 1, 1, true, {}, 0.3)
	out = shot()
	c.aim(out, 1, {}, 1, 2)
	eq(out.dir, nil, "held")
	near(out.level, 1, "held, still lit")
	LaserAims.clubFrame(c, 2, 0, 1, 0.5, false, {}, nil)
	out = shot()
	c.aim(out, 1, {}, 1, 2)
	eq(out.level, 0, "dark")
	eq(out.dir, nil, "nothing cast")
	near(out.brightness, 0.6, "the brightness at every level")
	near(out.t.value, 1, "the transparency at every level")
end)

local function rig(): any
	return {
		rays = {},
		exclude = {},
		lasersModel = nil,
		units = { { beams = { {} } }, { beams = { {}, {}, {} } } },
		laserMinY = 10,
		laserMax = 50,
		laserFan = 0.8,
		laserSweep = 0.2,
		laserRise = 0.1,
		laserTilt = 0.7,
		laserT = 0.3,
		steps = 4,
		dim = 0.6,
		white = colour(1, 1, 1),
		lensWhite = colour(0.9, 0.9, 0.9),
	}
end

local function context(L: any): any
	return {
		state = { L = L },
		accentLight = { [VIOLET] = colour(0.5, 0, 1), [RED] = colour(1, 0, 0) },
		accentLens = { [VIOLET] = colour(0.6, 0, 1), [RED] = colour(1, 0.1, 0) },
		overLasers = false,
	}
end

local function level(accents: boolean): any
	return { LaserT = 0.5, LaserBrightness = 2, LaserWidth = 1.5, SweepScale = 0.5, fixtures = { Lasers = accents } }
end

local function params(colourName: string): any
	return { ClubLaserColor = colourName, ClubLaserTone = 0.25 }
end

test("rave: ClubRave.lasers first, the rays set, the beam's aim, its step made once", function()
	local h = LaserAims.new({})
	local c = rig()
	local L = level(true)
	local ctx = context(L)
	table.clear(drives)
	table.clear(lasersCalls)
	LaserAims.write(h, ctx, c, params(CLUB_LASER.Accent), VIOLET)
	eq(#lasersCalls, 1, "ClubRave.lasers once")
	eq(lasersCalls[1].n, 3, "the largest unit's beams")
	eq(#drives, 1, "one drive")
	local d = drives[1]
	eq(d.units, c.units, "the units")
	eq(d.d.minY, 10, "LaserMinY")
	eq(d.d.params, c.rays, "the rays")
	eq(d.d.lens.dim, 0.6, "Dim")
	eq(c.rays.FilterDescendantsInstances, c.exclude, "the rays' list")
	beamScript.g, beamScript.yaw, beamScript.tilt, beamScript.accented = 0.76, 2, 0.5, true
	local before = made.numbers
	local out = shot()
	d.aim(out, 1, {}, 1, 3)
	eq(out.level, 0.75, "the level goes in stepped")
	eq(out.key, VIOLET, "the accent")
	eq(out.accented, true, "accented")
	eq(out.max, 50, "the reach")
	near(out.t.value, 1 - 0.5 * 0.75, "the step's transparency")
	eq(out.brightness, 2, "the level's brightness")
	eq(out.width, 1.5, "the level's width")
	sameDir(out.dir, 0.4 + 0.2 * 0.5, 0.1 + 0.6 * 0.5, "the clamped yaw and the tilt")
	eq(made.numbers, before + 1, "one step made")
	d.aim(shot(), 1, {}, 2, 3)
	eq(made.numbers, before + 1, "the step made once")
	-- a beam under its step's first rung is dark: colour only
	beamScript.g, beamScript.accented = 0.1, false
	out = shot()
	d.aim(out, 1, {}, 1, 3)
	eq(out.key, WHITE_KEY, "white")
	eq(out.dir, nil, "dark: no direction")
	eq(out.t, nil, "dark: no transparency")
	-- the level's fixtures don't take the accent: white
	local white = level(false)
	ctx.state.L = white
	beamScript.g, beamScript.accented = 1, true
	out = shot()
	d.aim(out, 1, {}, 1, 3)
	eq(out.key, WHITE_KEY, "fixtures off: white")
	eq(out.accented, false, "fixtures off: not accented")
	ctx.state.L = L
end)

test("rave: a unit under LaserMinY makes no step and aims nothing", function()
	local h = LaserAims.new({})
	local c = rig()
	local ctx = context(level(false))
	table.clear(drives)
	LaserAims.write(h, ctx, c, params(CLUB_LASER.White), nil)
	beamScript.g, beamScript.accented = 1, false
	local before = made.numbers
	local out = shot(false)
	drives[1].aim(out, 1, {}, 1, 3)
	eq(made.numbers, before, "no step")
	eq(out.level, 0, "dark")
	eq(out.dir, nil, "no direction")
	eq(out.key, WHITE_KEY, "its colour still")
end)

local function ray(x: number, y: number, intensity: number, role: string, valid: boolean): any
	return { x = x, y = y, intensity = intensity, role = role, valid = valid }
end

local ROOM_VALUES = { LaserT = 0.5, LaserBrightness = 3, LaserWidth = 1.5, SweepScale = 0.5 }

test(
	"room: a ray's aim, an invalid ray dark, the accent where the lasers take it, no frame holds with one warning",
	function()
		local h = LaserAims.new({})
		local c = rig()
		local Role = RoomNames.ColourRole
		local frame = {
			rays = { ray(2, 0.5, 1, Role.Accent, true), ray(0, 0, 1, Role.Base, false) },
			brightness = 0.5,
			width = 2,
		}
		local room = { frames = { frame }, values = ROOM_VALUES }
		local ctx = context(nil)
		table.clear(drives)
		LaserAims.writeRoom(h, ctx, c, params(CLUB_LASER.Accent), RED, room)
		local d = drives[1]
		local out = shot()
		d.aim(out, 1, {}, 1, 2)
		near(out.level, 1, "lit")
		eq(out.key, RED, "the room's accent at Club under Accent")
		sameDir(out.dir, 0.4 + 0.2 * 0.5, RoomLights.pitch(0.5, 0.1, 0.7), "the ray")
		eq(out.brightness, 3 * 0.5, "the brightness")
		eq(out.width, 1.5 * 2, "the width")
		near(out.t.value, 0.5, "the transparency")
		out = shot()
		d.aim(out, 1, {}, 2, 2)
		eq(out.level, 0, "invalid: dark")
		eq(out.key, WHITE_KEY, "base: white")
		eq(out.dir, nil, "invalid: no direction")
		-- White at Club: no accent
		table.clear(drives)
		LaserAims.writeRoom(h, ctx, c, params(CLUB_LASER.White), RED, room)
		out = shot()
		drives[1].aim(out, 1, {}, 1, 2)
		eq(out.key, WHITE_KEY, "not taken: white")
		eq(out.accented, false, "not taken: not accented")
		-- a unit with no frame holds, with one warning; the other's frame stays by its own index
		h = LaserAims.new({})
		table.clear(warnings)
		table.clear(drives)
		c.units = { { beams = {} }, { beams = {} } }
		LaserAims.writeRoom(
			h,
			ctx,
			c,
			params(CLUB_LASER.White),
			RED,
			{ frames = { [2] = frame }, values = ROOM_VALUES }
		)
		LaserAims.writeRoom(
			h,
			ctx,
			c,
			params(CLUB_LASER.White),
			RED,
			{ frames = { [2] = frame }, values = ROOM_VALUES }
		)
		eq(#drives[1].units, 1, "only the unit with a frame")
		eq(drives[1].units[1], c.units[2], "that unit")
		out = shot()
		drives[1].aim(out, 1, {}, 1, 2)
		near(out.level, 1, "its own frame")
		eq(#warnings, 1, "one warning")
	end
)

test("colours: Club's keys, each key's colour, made once until cleared; Blue leaves them", function()
	local h = LaserAims.new({})
	local c = rig()
	local ctx = context(nil)
	table.clear(colourCalls)
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.Blue), VIOLET)
	eq(#colourCalls, 0, "Blue")
	eq(handedBack, 1, "Blue hands the built colours back")
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.White), VIOLET)
	eq(colourCalls[1].key, WHITE_KEY, WHITE_KEY)
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.Accent), nil)
	eq(colourCalls[2].key, WHITE_KEY, "Accent with none")
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.Accent), VIOLET)
	local key = colourCalls[3].key
	eq(key, "Club_" .. VIOLET, "Accent's toned key")
	local before = made.colours
	local cs = h.beamColour(key)
	eq(made.colours, before + 1, "made")
	near(cs.seq.r, 1 + (0.5 - 1) * 0.25, "toned from white")
	eq(h.beamColour(key), cs, "made once")
	near(h.lensColour(key).r, 0.9 + (0.6 - 0.9) * 0.25, "the lens toned from its white")
	eq(h.beamColour(VIOLET).seq, ctx.accentLight[VIOLET], "an accent's own colour")
	eq(h.lensColour(RED), ctx.accentLens[RED], "the lens's own")
	eq(h.beamColour(WHITE_KEY).seq, c.white, "white")
	eq(h.lensColour(WHITE_KEY), c.lensWhite, "the lens's white")
	LaserAims.clearColours(h)
	eq(next(h.beamSeqs), nil, "beams cleared")
	eq(next(h.lensColours), nil, "lenses cleared")
	-- the written keys go stale, for the next write; unwritten ones stay nil
	local written: any, unwritten: any = { colour = WHITE_KEY }, {}
	c.units = { { beams = { written, unwritten }, colour = WHITE_KEY } }
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.White), nil)
	LaserAims.clearColours(h)
	eq(written.colour == WHITE_KEY or written.colour == nil, false, "a written key stale")
	eq(unwritten.colour, nil, "an unwritten key nil")
	eq(c.units[1].colour == WHITE_KEY or c.units[1].colour == nil, false, "the lens's key stale")
end)

test("the lens's key: its lit beams' accent, with none lit any beam's, else white", function()
	local h = LaserAims.new({})
	local c = rig()
	table.clear(drives)
	LaserAims.write(h, context(level(true)), c, params(CLUB_LASER.Accent), RED)
	local key = h.lens.key
	eq(key(true, true, true), RED, "a lit beam takes it")
	eq(key(true, false, true), WHITE_KEY, "lit, only a dark one takes it")
	eq(key(false, false, true), RED, "none lit, one takes it")
	eq(key(false, false, false), WHITE_KEY, "none takes it")
	LaserAims.write(h, context(level(true)), c, params(CLUB_LASER.Accent), nil)
	eq(key(true, true, true), WHITE_KEY, "no accent")
end)

test("exclude: own, then BeamCast's characters; the list reused", function()
	local params_: any, list: { any }, own: any = {}, { "stale" }, {}
	LaserAims.exclude(params_, list, own)
	eq(#list, 2, "own and the characters")
	eq(list[1], own, "own first")
	eq(list[2], CHARACTERS, "BeamCast.characters appended")
	eq(params_.FilterDescendantsInstances, list, "set")
end)

-- the rig and the level as Kit gives them (Build's attributes and Kit.ClubLife.Rave.Levels)
local D = Kit.Detail
local LEVELS = Kit.ClubLife.Rave.Levels
local ROOM_CLUB = Kit.ClubLife.Show.RoomClub

local function kitRig(): any
	local c = rig()
	c.laserT = D.LASER_T
	c.laserFan = math.rad(D.LASER_FAN)
	c.laserRise = math.rad(D.LASER_RISE)
	c.laserTilt = math.rad(D.LASER_TILT)
	c.laserSweep = math.rad(D.LASER_SWEEP)
	c.laserMinY = D.LASER_MIN_Z
	c.steps = D.BEAM_FADE_STEPS
	c.dim = D.LED_DIM
	return c
end

local function kitLevel(name: string, accents: boolean): any
	local L = LEVELS[name]
	return {
		LaserT = L.LaserT,
		LaserBrightness = L.LaserBrightness,
		LaserWidth = L.LaserWidth,
		SweepScale = L.SweepScale,
		fixtures = { Lasers = accents },
	}
end

-- the show venue a sweep test's rig names: a venue other than ECLIPSE, whose ClubRig keeps its sweep whatever Kit's
-- engine switch for ECLIPSE (ClubRigLasers' header)
local SWEEP_VENUE = Kit.ShowVenues.hanmadang.Id
assert(SWEEP_VENUE ~= EclipseShowNames.Venue, "laser_aims: the sweep tests' venue is ECLIPSE")

-- ClubRig's record over no units (the drive is recorded), its rig holding the given Lasers model if any and naming
-- venue (nil: unset, the default venue, ECLIPSE) as its show venue
local function clubState(lasersModel: any, venue: string?): any
	local aim = LaserAims.club({
		dim = D.LED_DIM,
		headMin = D.HEAD_MIN,
		laserT = D.LASER_T,
		laserFan = math.rad(D.LASER_FAN),
		laserRise = math.rad(D.LASER_RISE),
		laserTilt = math.rad(D.LASER_TILT),
		laserTiltPeriod = D.LASER_TILT_PERIOD,
		laserSweep = math.rad(D.LASER_SWEEP),
		laserPeriod = D.LASER_PERIOD,
		laserMax = D.LASER_MAX_REACH,
		laserMinY = D.LASER_MIN_Z,
	})
	return {
		rig = {
			FindFirstChild = function(_self: any, name: string): any
				eq(name, BuildNames.Rig.Lasers, "the child looked for")
				return lasersModel
			end,
			GetAttribute = function(_self: any, name: string): any
				eq(name, VenueNames.Attr.Venue, "the attribute read")
				return venue
			end,
		},
		script = {},
		fx = { lasers = {}, laserAim = aim },
		rays = {},
		exclude = {},
		t = 0,
		fan = 1,
		spread = 1,
		hold = false,
		glow = 1,
		raving = false,
		fanT = nil,
	}
end

-- Catches: a rig with no Lasers model leaving the rays nothing of its own to pass through, or the sweep cast through the
-- wrong instance, so ClubRig's beams stop on their own emitters.
test(
	"club rig: the rays pass through its Lasers model, or its script without one; the sweep goes to the drive",
	function()
		table.clear(drives)
		local s = clubState(nil, SWEEP_VENUE)
		ClubRigLasers.step(s)
		eq(s.exclude[1], s.script, "no Lasers model: the script")
		eq(s.exclude[2], CHARACTERS, "no Lasers model: then the characters")
		eq(s.rays.FilterDescendantsInstances, s.exclude, "the rays' list")
		eq(#drives, 1, "one drive")
		eq(drives[1].units, s.fx.lasers, "the rig's lasers")
		eq(drives[1].aim, s.fx.laserAim.aim, "the sweep's aim")
		eq(drives[1].d, s.fx.laserAim.drive, "the sweep's drive")
		local model = {}
		s = clubState(model, SWEEP_VENUE)
		ClubRigLasers.step(s)
		eq(s.exclude[1], model, "with a Lasers model: the model")
	end
)

-- Catches: ClubRig keeping its last transparency across a rave. RaveRig writes the beams meanwhile, so if the memory
-- survived, the same fan afterwards would write no transparency and the rave's would stay on the beams.
test(
	"club raving: no drive and no rays while raving, the fan forgotten, so its transparency is written again",
	function()
		table.clear(drives)
		local s = clubState({}, SWEEP_VENUE)
		ClubRigLasers.step(s)
		eq(#drives, 1, "lit: one drive")
		local out = shot()
		s.fx.laserAim.aim(out, 1, {}, 1, 1)
		near(out.t.value, D.LASER_T, "lit: the full fan's transparency")
		local remembered = s.fanT
		near(remembered, D.LASER_T, "lit: remembered")
		-- the same fan with no rave between writes no transparency: what the forgetting has to change
		ClubRigLasers.step(s)
		out = shot()
		s.fx.laserAim.aim(out, 1, {}, 1, 1)
		eq(out.t, nil, "unchanged: no transparency")
		s.raving = true
		s.fan = 0
		table.clear(s.exclude)
		ClubRigLasers.step(s)
		eq(#drives, 2, "raving: no drive")
		eq(#s.exclude, 0, "raving: no rays set")
		eq(s.fanT, nil, "raving: forgotten")
		s.raving = false
		s.fan = 1
		ClubRigLasers.step(s)
		eq(#drives, 3, "after: driven")
		near(s.fanT, remembered, "after: the same fan")
		out = shot()
		s.fx.laserAim.aim(out, 1, {}, 1, 1)
		near(out.t.value, D.LASER_T, "after: the transparency written again")
	end
)

-- Catches: ClubRig sweeping ECLIPSE's lasers while the laser engine draws them (brief 55 item 12), so two writers
-- fight over the stacks' beams; or the switch silencing another venue's sweep.
test("club engine: ECLIPSE's rig sweeps nothing while Kit's engine sets are live; another venue's sweeps", function()
	local live = LaserVenueInput.eclipseLive(Kit.ShowVenues[EclipseShowNames.Venue].Rig, Kit.LaserRigNames)
	table.clear(drives)
	-- the venue attribute unset (the default venue) and set to ECLIPSE's
	local entries: { { venue: string? } } = { { venue = nil }, { venue = EclipseShowNames.Venue } }
	for _, entry in entries do
		local venue = entry.venue
		local s = clubState({}, venue)
		s.fanT = 1
		ClubRigLasers.step(s)
		eq(#drives, if live then 0 else 1, "ECLIPSE " .. tostring(venue) .. ": drives")
		eq(#s.exclude, if live then 0 else 2, "ECLIPSE " .. tostring(venue) .. ": rays")
		if live then
			eq(s.fanT, nil, "ECLIPSE " .. tostring(venue) .. ": the fan forgotten")
		end
		table.clear(drives)
	end
	local s = clubState({}, SWEEP_VENUE)
	ClubRigLasers.step(s)
	eq(#drives, 1, "another venue: one drive")
end)

-- Catches: the rave's lasers casting through the wrong instance, so they stop on their own emitters.
test("rave and room: the rays pass through the Lasers model, or the fallback without one", function()
	local fallback = {}
	local h = LaserAims.new(fallback)
	local c = kitRig()
	local ctx = context(kitLevel("Rave", false))
	local room = { frames = {}, values = ROOM_CLUB }
	LaserAims.write(h, ctx, c, params(CLUB_LASER.White), nil)
	eq(c.exclude[1], fallback, "write: the fallback")
	eq(c.exclude[2], CHARACTERS, "write: then the characters")
	LaserAims.writeRoom(h, ctx, c, params(CLUB_LASER.White), nil, room)
	eq(c.exclude[1], fallback, "room: the fallback")
	local model = {}
	c.lasersModel = model
	LaserAims.write(h, ctx, c, params(CLUB_LASER.White), nil)
	eq(c.exclude[1], model, "write: the model")
	LaserAims.writeRoom(h, ctx, c, params(CLUB_LASER.White), nil, room)
	eq(c.exclude[1], model, "room: the model")
end)

local function roomShot(
	h: any,
	ctx: any,
	c: any,
	colourName: string,
	accent: string?,
	rays: { any },
	k: number,
	safe: boolean?
): any
	local room = { frames = { { rays = rays, brightness = 1, width = 1 } }, values = ROOM_CLUB }
	c.units = { { beams = {} } }
	table.clear(drives)
	LaserAims.writeRoom(h, ctx, c, params(colourName), accent, room)
	local out = shot(safe)
	drives[1].aim(out, 1, {}, k, #rays)
	return out
end

-- Catches: the room's accent following Rave_ClubLaserColor at Rave and Event, where the level's fixtures decide.
test("room at a level: its fixtures decide the accent, whatever Rave_ClubLaserColor says", function()
	local Role = RoomNames.ColourRole
	local rays = { ray(0, 1, 1, Role.Accent, true), ray(0, 1, 1, Role.Base, true) }
	local h = LaserAims.new({})
	local c = kitRig()
	local out = roomShot(h, context(kitLevel("Event", true)), c, CLUB_LASER.White, RED, rays, 1)
	eq(out.key, RED, "the level takes it, under White")
	eq(out.accented, true, "the level takes it: accented")
	out = roomShot(h, context(kitLevel("Event", true)), c, CLUB_LASER.White, RED, rays, 2)
	eq(out.key, WHITE_KEY, "the level takes it: a base ray stays white")
	out = roomShot(h, context(kitLevel("Rave", false)), c, CLUB_LASER.Accent, RED, rays, 1)
	eq(out.key, WHITE_KEY, "the level refuses it, under Accent")
	eq(out.accented, false, "the level refuses it: not accented")
end)

-- Catches: a beam past the end of the frame's rays erroring or staying lit, or a dark ray making a sequence or being aimed.
test("room: a dark ray and a beam with no ray stay dark, unaimed, with no step made", function()
	local Role = RoomNames.ColourRole
	local rays = { ray(0.5, 0.5, 0, Role.Accent, true) }
	local h = LaserAims.new({})
	local c = kitRig()
	local ctx = context(nil)
	local before = made.numbers
	local out = roomShot(h, ctx, c, CLUB_LASER.Accent, VIOLET, rays, 1)
	eq(out.level, 0, "dark ray: dark")
	eq(out.dir, nil, "dark ray: no direction")
	eq(out.t, nil, "dark ray: no transparency")
	eq(out.key, VIOLET, "dark ray: still its role's colour")
	out = roomShot(h, ctx, c, CLUB_LASER.Accent, VIOLET, rays, 2)
	eq(out.level, 0, "no ray: dark")
	eq(out.dir, nil, "no ray: no direction")
	eq(out.key, WHITE_KEY, "no ray: white")
	eq(made.numbers, before, "no step made")
end)

-- Catches: a generator's ray past its range turning a beam beyond the fan or under the rise. Both limits of each are
-- checked, and against the rig's own limits, not RoomLights.pitch, which would hide a dropped clamp.
test("room: x held to the span and y to the rise and the tilt, at both limits", function()
	local Role = RoomNames.ColourRole
	local rays = { ray(1.5, 1.5, 1, Role.Base, true), ray(-1.5, -0.5, 1, Role.ImpactWhite, true) }
	local h = LaserAims.new({})
	local c = kitRig()
	local ctx = context(nil)
	local span = c.laserFan / 2 + c.laserSweep * ROOM_CLUB.SweepScale
	sameDir(roomShot(h, ctx, c, CLUB_LASER.White, nil, rays, 1).dir, span, c.laserTilt, "past the top")
	sameDir(roomShot(h, ctx, c, CLUB_LASER.White, nil, rays, 2).dir, -span, c.laserRise, "past the bottom")
end)

-- Catches: a room ray lighting a unit whose lens stands under LaserMinY, where its beam would cross a standing head.
test("room: a unit under LaserMinY makes no step and aims nothing, whatever its ray", function()
	local rays = { ray(0, 0, 1, RoomNames.ColourRole.Accent, true) }
	local before = made.numbers
	local out = roomShot(LaserAims.new({}), context(nil), kitRig(), CLUB_LASER.Accent, VIOLET, rays, 1, false)
	eq(made.numbers, before, "no step")
	eq(out.level, 0, "dark")
	eq(out.dir, nil, "no direction")
	eq(out.key, VIOLET, "its colour still")
end)

-- Catches: old transparencies staying on the beams after new values arrive, since a level's steps are cached by its
-- table and the room's by LaserT (RigClub clears them on new values); and clearLevels taking the colours with it.
test("clearLevels: a level's and the room's steps made once until cleared, the colours kept", function()
	local h = LaserAims.new({})
	local c = kitRig()
	local L = kitLevel("Rave", false)
	local ctx = context(L)
	beamScript.g, beamScript.yaw, beamScript.tilt, beamScript.accented = 1, 0, 0, false
	table.clear(drives)
	LaserAims.write(h, ctx, c, params(CLUB_LASER.White), nil)
	local d = drives[1]
	local colourBefore = h.beamColour(WHITE_KEY)
	local out = shot()
	d.aim(out, 1, {}, 1, 3)
	near(out.t.value, LEVELS.Rave.LaserT, "a full step at the level's LaserT")
	local first = out.t
	L.LaserT = LEVELS.Event.LaserT
	out = shot()
	d.aim(out, 1, {}, 1, 3)
	eq(out.t, first, "new values in the same table: the step cached")
	LaserAims.clearLevels(h)
	out = shot()
	d.aim(out, 1, {}, 1, 3)
	near(out.t.value, LEVELS.Event.LaserT, "cleared: the new LaserT")
	local rays = { ray(0, 0.5, 1, RoomNames.ColourRole.Base, true) }
	local roomFirst = roomShot(h, ctx, c, CLUB_LASER.White, nil, rays, 1).t
	eq(roomShot(h, ctx, c, CLUB_LASER.White, nil, rays, 1).t, roomFirst, "the room's step cached")
	LaserAims.clearLevels(h)
	local roomAfter = roomShot(h, ctx, c, CLUB_LASER.White, nil, rays, 1).t
	eq(roomAfter == roomFirst, false, "cleared: the room's step made again")
	near(roomAfter.value, roomFirst.value, "cleared: the room's step the same value")
	eq(h.beamColour(WHITE_KEY), colourBefore, "the colours kept")
end)

-- Catches: an accent change showing the old colour, since each key's colour is cached (RigClub clears them on new values).
test("clearColours: the new accents show on the next write, and not before", function()
	local h = LaserAims.new({})
	local c = kitRig()
	local ctx = context(nil)
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.White), VIOLET)
	local old, oldLens = h.beamColour(VIOLET), h.lensColour(VIOLET)
	ctx.accentLight[VIOLET], ctx.accentLens[VIOLET] = ctx.accentLight[RED], ctx.accentLens[RED]
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.White), VIOLET)
	eq(h.beamColour(VIOLET), old, "uncleared: the beam's colour cached")
	eq(h.lensColour(VIOLET), oldLens, "uncleared: the lens's colour cached")
	LaserAims.clearColours(h)
	LaserAims.writeClub(h, ctx, c, params(CLUB_LASER.White), VIOLET)
	eq(h.beamColour(VIOLET).seq, ctx.accentLight[RED], "cleared: the new beam colour")
	eq(h.lensColour(VIOLET), ctx.accentLens[RED], "cleared: the new lens colour")
end)

-- Catches: handing the lasers back with the club show's transparency when the rave never wrote over it, or with none
-- after it did (ctx.overLasers), which leaves the beams at the rave's.
test("handBack: no transparency unless over, then the club show's; the colours by the rig's units", function()
	local c = kitRig()
	local ctx = context(nil)
	table.clear(handBacks)
	LaserAims.handBack(ctx, c)
	eq(handBacks[1].units, c.units, "the units")
	eq(handBacks[1].rest, nil, "not over: no transparency")
	ctx.overLasers = true
	LaserAims.handBack(ctx, c)
	near(handBacks[2].rest.value, D.LASER_T, "over: the club show's transparency")
	local before = handedBack
	LaserAims.handBackColours(c)
	eq(handedBack, before + 1, "the colours handed back")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_aims failed")
end
