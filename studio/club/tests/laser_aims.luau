--!strict
-- Offline tests for ECLIPSE's aim inputs (studio/club/client/LaserAims.luau): the club sweep's sums and what hold and a dark
-- fan leave out, the rave's beam under ClubRave.beam (a scripted beam), a unit under LaserMinY making no transparency step,
-- the room's rays (an invalid ray dark, the accent only where the lasers take it, a unit with no frame holding with
-- one warning), the colour keys and each key's colour made once, the caches cleared, and the rays' exclude list. The whole
-- laser trace is studio/club/tests/show/laser_pin.luau's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/laser_aims.luau studio/club/client/LaserAims.luau
-- The runner passes LaserAims' source in as `...`; it runs under this test's stand-ins for the Roblox globals and for
-- LaserSystem (the calls recorded). It prints one line per test and ends with the totals; it exits with an error when a
-- test fails.
local ClubRaveReal = require("../client/ClubRave")
local RoomLights = require("../client/RoomLights")
local RoomNames = require("../client/Show/RoomNames")

local source = ...
assert(type(source) == "string", "laser_aims: run it by the command in its header")

local VIOLET, RED = ClubRaveReal.VIOLET, ClubRaveReal.RED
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
-- what the stand-in for BeamCast.characters appends (the real one: beam_cast and laser_pin)
local CHARACTERS = {}
local handedBack = 0
local drives: { any }, colourCalls: { any } = {}, {}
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
local chunk = assert(loadstring(source, "LaserAims"))
setfenv(chunk, env)
local LaserAims: any = chunk()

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
	LaserAims.write(h, ctx, c, params("Accent"), VIOLET)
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
	eq(out.key, "White", "white")
	eq(out.dir, nil, "dark: no direction")
	eq(out.t, nil, "dark: no transparency")
	-- the level's fixtures don't take the accent: white
	local white = level(false)
	ctx.state.L = white
	beamScript.g, beamScript.accented = 1, true
	out = shot()
	d.aim(out, 1, {}, 1, 3)
	eq(out.key, "White", "fixtures off: white")
	eq(out.accented, false, "fixtures off: not accented")
	ctx.state.L = L
end)

test("rave: a unit under LaserMinY makes no step and aims nothing", function()
	local h = LaserAims.new({})
	local c = rig()
	local ctx = context(level(false))
	table.clear(drives)
	LaserAims.write(h, ctx, c, params("White"), nil)
	beamScript.g, beamScript.accented = 1, false
	local before = made.numbers
	local out = shot(false)
	drives[1].aim(out, 1, {}, 1, 3)
	eq(made.numbers, before, "no step")
	eq(out.level, 0, "dark")
	eq(out.dir, nil, "no direction")
	eq(out.key, "White", "its colour still")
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
		LaserAims.writeRoom(h, ctx, c, params("Accent"), RED, room)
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
		eq(out.key, "White", "base: white")
		eq(out.dir, nil, "invalid: no direction")
		-- White at Club: no accent
		table.clear(drives)
		LaserAims.writeRoom(h, ctx, c, params("White"), RED, room)
		out = shot()
		drives[1].aim(out, 1, {}, 1, 2)
		eq(out.key, "White", "not taken: white")
		eq(out.accented, false, "not taken: not accented")
		-- a unit with no frame holds, with one warning; the other's frame stays by its own index
		h = LaserAims.new({})
		table.clear(warnings)
		table.clear(drives)
		c.units = { { beams = {} }, { beams = {} } }
		LaserAims.writeRoom(h, ctx, c, params("White"), RED, { frames = { [2] = frame }, values = ROOM_VALUES })
		LaserAims.writeRoom(h, ctx, c, params("White"), RED, { frames = { [2] = frame }, values = ROOM_VALUES })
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
	LaserAims.writeClub(h, ctx, c, params("Blue"), VIOLET)
	eq(#colourCalls, 0, "Blue")
	eq(handedBack, 1, "Blue hands the built colours back")
	LaserAims.writeClub(h, ctx, c, params("White"), VIOLET)
	eq(colourCalls[1].key, "White", "White")
	LaserAims.writeClub(h, ctx, c, params("Accent"), nil)
	eq(colourCalls[2].key, "White", "Accent with none")
	LaserAims.writeClub(h, ctx, c, params("Accent"), VIOLET)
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
	eq(h.beamColour("White").seq, c.white, "white")
	eq(h.lensColour("White"), c.lensWhite, "the lens's white")
	LaserAims.clearColours(h)
	eq(next(h.beamSeqs), nil, "beams cleared")
	eq(next(h.lensColours), nil, "lenses cleared")
	-- the written keys go stale, for the next write; unwritten ones stay nil
	local written: any, unwritten: any = { colour = "White" }, {}
	c.units = { { beams = { written, unwritten }, colour = "White" } }
	LaserAims.writeClub(h, ctx, c, params("White"), nil)
	LaserAims.clearColours(h)
	eq(written.colour == "White" or written.colour == nil, false, "a written key stale")
	eq(unwritten.colour, nil, "an unwritten key nil")
	eq(c.units[1].colour == "White" or c.units[1].colour == nil, false, "the lens's key stale")
end)

test("the lens's key: its lit beams' accent, with none lit any beam's, else white", function()
	local h = LaserAims.new({})
	local c = rig()
	table.clear(drives)
	LaserAims.write(h, context(level(true)), c, params("Accent"), RED)
	local key = h.lens.key
	eq(key(true, true, true), RED, "a lit beam takes it")
	eq(key(true, false, true), "White", "lit, only a dark one takes it")
	eq(key(false, false, true), RED, "none lit, one takes it")
	eq(key(false, false, false), "White", "none takes it")
	LaserAims.write(h, context(level(true)), c, params("Accent"), nil)
	eq(key(true, true, true), "White", "no accent")
end)

test("exclude: own, then BeamCast's characters; the list reused", function()
	local params_: any, list: { any }, own: any = {}, { "stale" }, {}
	LaserAims.exclude(params_, list, own)
	eq(#list, 2, "own and the characters")
	eq(list[1], own, "own first")
	eq(list[2], CHARACTERS, "BeamCast.characters appended")
	eq(params_.FilterDescendantsInstances, list, "set")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_aims failed")
end
