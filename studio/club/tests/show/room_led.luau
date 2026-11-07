--!strict
-- Offline tests for the LED walls, glass lines and door leak on the show's scenes (studio/club/client/RoomLed.luau) on
-- the real Plan and Kit, through ECLIPSE's fixtures (EclipseRoom.fixtures): a fake RoomShow frame reaching the bus's led
-- field (each wall's panel at Col c, Row r showing sample c at entry (r - 1) * Cols + c, as ClubRig reads it; the glass
-- by line Order; the leak at 1); the field nil on BASELINE (no row), under calm, with no room, without hasArch and with
-- every switch off or absent; a group switched off leaving its keys out while the others stay; a missing domain or a
-- size mismatch leaving its key out, warned once; the same tables every frame; and a real venue session over
-- EclipseRoom's room values giving the bus each wall's levels on the frames with a row. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_led.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local RoomLed = require("../../client/RoomLed")
local EclipseRoom = require("../../client/EclipseRoom")
local EclipseManifest = require("../../client/EclipseManifest")
local RaveBuses = require("../../client/RaveBuses")
local VenueShow = require("../../client/VenueShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local TrackCues = require("../../client/Show/TrackCues")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Frame = VenueShow.Frame
type ArchFrame = RoomTypes.ArchFrame

local TOL = 1e-9
-- a fake domain's level for sample i: its own base plus a step per sample, so every entry is told apart
local STEP = 1e-3

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

local LED = RaveBuses.new().LED
local FIX = EclipseRoom.fixtures(Plan, Kit, LED)
local ALL_ON = { Families = { LedWalls = true, Glass = true, Leak = true } }

-- every LED fixture, in groups' order
local function fixtures(): { RoomLed.Fixture }
	local out: { RoomLed.Fixture } = {}
	for _, list in { FIX.led.LedWalls, FIX.led.Glass, FIX.led.Leak } do
		for _, f in list do
			table.insert(out, f)
		end
	end
	return out
end

-- a fake arch frame per fixture's domain (k-th: sample i at k / 10 + i * STEP), less the domain skip names; count
-- overrides one domain's sample count
local function archOf(skip: string?, count: { [string]: number }?): { ArchFrame }
	local arch: { ArchFrame } = {}
	for k, f in fixtures() do
		if f.domainId ~= skip then
			local n = if count ~= nil and count[f.domainId] ~= nil then count[f.domainId] else f.cols
			local levels: { number } = {}
			for i = 1, n do
				levels[i] = k / 10 + i * STEP
			end
			table.insert(arch, { domainId = f.domainId, levels = levels, accentShares = table.create(n, 0) })
		end
	end
	return arch
end

-- a session frame with a fake room output: the arch frames given, hasArch, and a row or none
local function frameOf(arch: { ArchFrame }?, hasArch: boolean, row: boolean): Frame
	local room = if arch ~= nil then (({ arch = arch, hasArch = hasArch }) :: unknown) :: RoomShow.RoomOutput else nil
	return {
		heads = {},
		headCount = 0,
		headsHeld = false,
		room = room,
		row = if row then (({}) :: unknown) :: RoomTypes.RoomRow else nil,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 0,
		events = {},
		puffs = {},
	}
end

local function handleOf(show: RoomLed.ShowInput, warnings: { string }): (RoomLed.Handle, RaveBuses.Bus)
	local bus = RaveBuses.new()
	local h = RoomLed.new({
		show = show,
		groups = FIX.led,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}, bus)
	return h, bus
end

-- the bus entry ClubRig reads for wall w's panel at (col, row) (ClubRigLed.walls)
local function panel(levels: { number }, f: RoomLed.Fixture, col: number, row: number): number
	return levels[(row - 1) * f.cols + col]
end

test("a frame's walls reach every panel by Col and Row, the glass by Order, the leak at 1", function()
	local warnings = {}
	local h, bus = handleOf(ALL_ON, warnings)
	local arch = archOf(nil, nil)
	RoomLed.write(h, frameOf(arch, true, true), false)
	local led = bus.led
	assert(led ~= nil, "no led field")
	for _, f in fixtures() do
		local got = led[f.key]
		assert(got ~= nil, f.key .. ": no levels")
		eq(#got, f.cols * f.rows, f.key .. " entries")
		local levels = RoomLed.levelsOf(arch, f.domainId)
		assert(levels ~= nil, f.domainId .. ": no domain")
		for row = 1, f.rows do
			for col = 1, f.cols do
				near(panel(got, f, col, row), levels[col], f.key .. " Col " .. col .. " Row " .. row)
			end
		end
	end
	local glass = FIX.led.Glass[1]
	local glassLevels = RoomLed.levelsOf(arch, glass.domainId) :: { number }
	for order = 1, glass.cols do
		near((led[LED.Glass] :: { number })[order], glassLevels[order], "glass line Order " .. order)
	end
	near((led[LED.Leak] :: { number })[1], (RoomLed.levelsOf(arch, FIX.led.Leak[1].domainId) :: { number })[1], "leak")
	eq(RoomLed.isActive(h), true, "active")
	eq(#warnings, 0, "warnings")
end)

test("the field is nil on BASELINE, under calm, with no room, without hasArch, and with every switch off", function()
	local h, bus = handleOf(ALL_ON, {})
	local arch = archOf(nil, nil)
	local cases: { { what: string, frame: Frame, calm: boolean } } = {
		{ what = "BASELINE (no row)", frame = frameOf(arch, true, false), calm = false },
		{ what = "calm", frame = frameOf(arch, true, true), calm = true },
		{ what = "no room", frame = frameOf(nil, true, true), calm = false },
		{ what = "no arch", frame = frameOf(arch, false, true), calm = false },
	}
	for _, c in cases do
		RoomLed.write(h, frameOf(arch, true, true), false)
		assert(bus.led ~= nil, c.what .. ": no field before")
		RoomLed.write(h, c.frame, c.calm)
		eq(bus.led, nil, c.what)
		eq(RoomLed.isActive(h), false, c.what .. " active")
	end
	for _, show in { { Families = {} }, { Families = { LedWalls = false, Glass = false, Leak = false } } } do
		local warnings = {}
		local off, offBus = handleOf(show, warnings)
		RoomLed.write(off, frameOf(arch, true, true), false)
		eq(offBus.led, nil, "every switch off or absent")
		eq(#warnings, 0, "warnings with the switches off")
	end
end)

test("a group switched off leaves its keys out; the others stay", function()
	local arch = archOf(nil, nil)
	local h, bus = handleOf({ Families = { LedWalls = true, Leak = true } }, {})
	RoomLed.write(h, frameOf(arch, true, true), false)
	local led = bus.led :: { [string]: { number } }
	assert(led ~= nil, "no led field")
	assert(led[LED.Wall] ~= nil and led[LED.Face] ~= nil and led[LED.Leak] ~= nil, "a switched-on group is missing")
	eq(led[LED.Glass], nil, "the glass, switched off")
	local g, gbus = handleOf({ Families = { Glass = true } }, {})
	RoomLed.write(g, frameOf(arch, true, true), false)
	local gled = gbus.led :: { [string]: { number } }
	assert(gled[LED.Glass] ~= nil, "the glass alone")
	eq(gled[LED.Wall], nil, "the wall, switched off")
	eq(gled[LED.Face], nil, "the face, switched off")
	eq(gled[LED.Leak], nil, "the leak, switched off")
end)

test("a missing domain or a size mismatch leaves its key out, warned once", function()
	local warnings = {}
	local h, bus = handleOf(ALL_ON, warnings)
	local wall = FIX.led.LedWalls[1]
	for _ = 1, 3 do
		RoomLed.write(h, frameOf(archOf(wall.domainId, nil), true, true), false)
	end
	local led = bus.led :: { [string]: { number } }
	eq(led[wall.key], nil, "the wall with no domain")
	assert(led[LED.Face] ~= nil and led[LED.Glass] ~= nil, "the other groups")
	eq(#warnings, 1, "warnings for the missing domain")
	local glass = FIX.led.Glass[1]
	for _ = 1, 3 do
		RoomLed.write(h, frameOf(archOf(nil, { [glass.domainId] = glass.cols + 1 }), true, true), false)
	end
	led = bus.led :: { [string]: { number } }
	eq(led[glass.key], nil, "the glass with the wrong size")
	assert(led[wall.key] ~= nil, "the wall, back with its domain")
	eq(#warnings, 2, "warnings for the size mismatch")
	-- every fixture failing: the field is nil
	local only = archOf(nil, nil)
	for _, a in only do
		a.domainId ..= "_other"
	end
	RoomLed.write(h, frameOf(only, true, true), false)
	eq(bus.led, nil, "no fixture filled")
end)

test("a switch on with no fixture for it warns once", function()
	local warnings = {}
	local bus = RaveBuses.new()
	RoomLed.new({
		show = ALL_ON,
		groups = { LedWalls = FIX.led.LedWalls, Glass = {}, Leak = FIX.led.Leak },
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}, bus)
	eq(#warnings, 1, "warnings")
end)

test("the field and its lists are the same tables every frame", function()
	local h, bus = handleOf(ALL_ON, {})
	RoomLed.write(h, frameOf(archOf(nil, nil), true, true), false)
	local led = bus.led :: { [string]: { number } }
	local wall = led[LED.Wall]
	RoomLed.write(h, frameOf(archOf(nil, nil), true, true), false)
	eq(bus.led, led, "the field")
	eq((bus.led :: { [string]: { number } })[LED.Wall], wall, "the wall's list")
	RoomLed.off(h)
	eq(bus.led, nil, "off")
end)

test("a real session over EclipseRoom's room gives the bus each wall's levels on the frames with a row", function()
	local warnings: { string } = {}
	local cueKit = Kit.ClubLife.Show.Cues
	local cueParams: TrackCues.CueParams = {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
	local session = VenueShow.new({
		venueId = "room_led",
		show = { Heads = true },
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = EclipseManifest.build(Plan, Kit),
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		room = EclipseRoom.build(Plan, Kit, function(message: string)
			table.insert(warnings, message)
		end),
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	local keys: { string } = {}
	for key in TrackData do
		table.insert(keys, key)
	end
	table.sort(keys)
	local key = keys[1]
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
	assert(session.prepare(key, nil, comfort), "prepare failed")
	local h, bus = handleOf(ALL_ON, warnings)
	local input: VenueShow.Input = { trackKey = key, songTime = 0, comfort = comfort, jumped = false }
	local lit, dark = 0, 0
	local t = 0
	while t < TrackData[key].duration do
		input.songTime = t
		local frame = session.step(input)
		RoomLed.write(h, frame, false)
		local room = frame.room
		if frame.row ~= nil and room ~= nil and room.hasArch then
			lit += 1
			local led = bus.led :: { [string]: { number } }
			assert(led ~= nil, t .. ": no field on a frame with a row")
			for _, f in fixtures() do
				local levels = RoomLed.levelsOf(room.arch, f.domainId) :: { number }
				for row = 1, f.rows do
					for col = 1, f.cols do
						near(panel(led[f.key], f, col, row), levels[col], f.key .. " at " .. t)
					end
				end
			end
		else
			dark += 1
			eq(bus.led, nil, t .. ": the field on a frame with no row")
		end
		t += 1
	end
	assert(lit > 0, "no frame had a row")
	eq(#warnings, 0, "warnings (" .. table.concat(warnings, "; ") .. ")")
	print(string.format("      (%d frames with a row, %d without)", lit, dark))
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("room_led: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
