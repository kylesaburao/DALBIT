--!strict
-- Offline tests for the VIP dance inlay on the show's scenes (studio/club/client/RoomVip.luau) on the real Plan and Kit,
-- through ECLIPSE's fixture (EclipseRoom.fixtures): a fake RoomShow frame reaching the bus's vip field (tile i the
-- inlay domain's sample i); the field nil on BASELINE (no row), under calm, with no room, without hasArch, with the
-- switch off or absent, and with no inlay fixture (warned once with the switch on); a missing domain or a size mismatch
-- leaving the field nil, warned once; the same list every frame; and a real venue session over EclipseRoom's room
-- values giving the bus the inlay's levels on the frames with a row. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_vip.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local RoomVip = require("../../client/RoomVip")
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
-- a fake inlay level for tile i: a base plus a step per tile, so every tile is told apart
local BASE, STEP = 0.2, 1e-3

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

local FIX = EclipseRoom.fixtures(Plan, Kit, RaveBuses.new().LED)
local ON = { Families = { Vip = true } }

-- a fake arch list: the inlay's frame (count samples; the fixture's by default) under id, beside an LED wall's
local function archOf(id: string, count: number?): { ArchFrame }
	local n = if count ~= nil then count else FIX.vip.count
	local levels: { number } = {}
	for i = 1, n do
		levels[i] = BASE + i * STEP
	end
	local wall = FIX.led.LedWalls[1]
	return {
		{ domainId = wall.domainId, levels = table.create(wall.cols, 1), accentShares = table.create(wall.cols, 0) },
		{ domainId = id, levels = levels, accentShares = table.create(n, 0) },
	}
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

local function handleOf(
	show: RoomVip.ShowInput,
	vip: RoomVip.Fixture?,
	warnings: { string }
): (RoomVip.Handle, RaveBuses.Bus)
	local bus = RaveBuses.new()
	local h = RoomVip.new({
		show = show,
		vip = vip,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}, bus)
	return h, bus
end

test("a frame's inlay reaches the bus by tile", function()
	local warnings = {}
	local h, bus = handleOf(ON, FIX.vip, warnings)
	RoomVip.write(h, frameOf(archOf(FIX.vip.domainId, nil), true, true), false)
	local vip = bus.vip
	assert(vip ~= nil, "no vip field")
	eq(#vip, FIX.vip.count, "tiles")
	for i = 1, FIX.vip.count do
		near(vip[i], BASE + i * STEP, "tile " .. i)
	end
	eq(RoomVip.isActive(h), true, "active")
	eq(bus.led, nil, "the led field, RoomLed's")
	eq(#warnings, 0, "warnings")
end)

test("the field is nil on BASELINE, under calm, with no room, without hasArch, and with the switch off", function()
	local h, bus = handleOf(ON, FIX.vip, {})
	local arch = archOf(FIX.vip.domainId, nil)
	local cases: { { what: string, frame: Frame, calm: boolean } } = {
		{ what = "BASELINE (no row)", frame = frameOf(arch, true, false), calm = false },
		{ what = "calm", frame = frameOf(arch, true, true), calm = true },
		{ what = "no room", frame = frameOf(nil, true, true), calm = false },
		{ what = "no arch", frame = frameOf(arch, false, true), calm = false },
	}
	for _, c in cases do
		RoomVip.write(h, frameOf(arch, true, true), false)
		assert(bus.vip ~= nil, c.what .. ": no field before")
		RoomVip.write(h, c.frame, c.calm)
		eq(bus.vip, nil, c.what)
		eq(RoomVip.isActive(h), false, c.what .. " active")
	end
	for _, show in { { Families = {} }, { Families = { Vip = false } } } do
		local warnings = {}
		local off, offBus = handleOf(show, FIX.vip, warnings)
		RoomVip.write(off, frameOf(arch, true, true), false)
		eq(offBus.vip, nil, "the switch off or absent")
		eq(#warnings, 0, "warnings with the switch off")
	end
end)

test("no inlay fixture: the field nil, warned once with the switch on", function()
	local warnings = {}
	local h, bus = handleOf(ON, nil, warnings)
	RoomVip.write(h, frameOf(archOf(FIX.vip.domainId, nil), true, true), false)
	eq(bus.vip, nil, "no inlay")
	eq(#warnings, 1, "warnings")
	local quiet = {}
	handleOf({ Families = {} }, nil, quiet)
	eq(#quiet, 0, "warnings with the switch off")
end)

test("a missing domain or a size mismatch leaves the field nil, warned once", function()
	local warnings = {}
	local h, bus = handleOf(ON, FIX.vip, warnings)
	for _ = 1, 3 do
		RoomVip.write(h, frameOf(archOf(FIX.vip.domainId .. "_other", nil), true, true), false)
	end
	eq(bus.vip, nil, "missing domain")
	eq(#warnings, 1, "warnings for the missing domain")
	for _ = 1, 3 do
		RoomVip.write(h, frameOf(archOf(FIX.vip.domainId, FIX.vip.count - 1), true, true), false)
	end
	eq(bus.vip, nil, "size mismatch")
	eq(#warnings, 2, "warnings for the size mismatch")
end)

test("the field is the same list every frame", function()
	local h, bus = handleOf(ON, FIX.vip, {})
	RoomVip.write(h, frameOf(archOf(FIX.vip.domainId, nil), true, true), false)
	local vip = bus.vip
	RoomVip.write(h, frameOf(archOf(FIX.vip.domainId, nil), true, true), false)
	eq(bus.vip, vip, "the list")
	RoomVip.off(h)
	eq(bus.vip, nil, "off")
end)

test("a real session over EclipseRoom's room gives the bus the inlay's levels on the frames with a row", function()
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
		venueId = "room_vip",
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
	local h, bus = handleOf(ON, FIX.vip, warnings)
	local input: VenueShow.Input = { trackKey = key, songTime = 0, comfort = comfort, jumped = false }
	local lit = 0
	local t = 0
	while t < TrackData[key].duration do
		input.songTime = t
		local frame = session.step(input)
		RoomVip.write(h, frame, false)
		local room = frame.room
		if frame.row ~= nil and room ~= nil and room.hasArch then
			lit += 1
			local vip = bus.vip :: { number }
			assert(vip ~= nil, t .. ": no field on a frame with a row")
			local levels = RoomLed.levelsOf(room.arch, FIX.vip.domainId) :: { number }
			for i = 1, FIX.vip.count do
				near(vip[i], levels[i], "tile " .. i .. " at " .. t)
			end
		else
			eq(bus.vip, nil, t .. ": the field on a frame with no row")
		end
		t += 1
	end
	assert(lit > 0, "no frame had a row")
	eq(#warnings, 0, "warnings (" .. table.concat(warnings, "; ") .. ")")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("room_vip: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
