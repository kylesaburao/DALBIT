--!strict
-- Offline tests for the room families on the bus (studio/club/client/RoomBus.luau), the rig session's one call a frame
-- for the strobes, wash, LED walls, glass, leak and VIP inlay, end to end on the house Plan and Kit: a real venue session
-- over EclipseRoom's room values and fixtures, stepped through VenueStep over a logged track, its frames written to a
-- bus as RaveRigSession writes them. On every frame bus.strobe, wash, led and vip equal what the room output says
-- (each by its writer's rule: strobe, led and vip on a row with architecture, wash on a row with a wash) and all four
-- are nil without a row (BASELINE included, nothing carried over from a lit frame); on a lit frame the Normal level and
-- the staff's Off lease leave all four nil (calm) while the Strobe lease doesn't; each switch off leaves its own field
-- or keys nil and the others written; off and a nil frame clear all four; with no fixtures the strobes and wash still
-- run and the LED and inlay stay nil. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_bus.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local RoomBus = require("../../client/RoomBus")
local RoomLed = require("../../client/RoomLed")
local RoomRoles = require("../../client/RoomRoles")
local RoomNames = require("../../client/Show/RoomNames")
local EclipseRoom = require("../../client/EclipseRoom")
local EclipseManifest = require("../../client/EclipseManifest")
local RaveBuses = require("../../client/RaveBuses")
local RaveNames = require("../../client/RaveNames")
local VenueShow = require("../../client/VenueShow")
local VenueStep = require("../../client/VenueStep")
local RoomShow = require("../../client/Show/RoomShow")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local TrackCues = require("../../client/Show/TrackCues")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Frame = VenueShow.Frame
type Bus = RaveBuses.Bus

-- the song-time step between the frames checked
local STEP = 0.25
-- the rave's levels and leases (RaveNames'): a lit level, Normal, and the staff's two leases
local CLUB, NORMAL = RaveNames.CLUB, RaveNames.NORMAL
local OFF, STROBE = RaveNames.LEASE.OFF, RaveNames.LEASE.STROBE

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

local function collect(into: { string }): (message: string) -> ()
	return function(message: string)
		table.insert(into, message)
	end
end

local COMFORT: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
local CUE_KIT = Kit.ClubLife.Show.Cues
local CUE_PARAMS: TrackCues.CueParams = {
	peakMargin = CUE_KIT.PeakMargin,
	peakMax = CUE_KIT.PeakMax,
	burstRise = CUE_KIT.BurstRise,
	burstWindow = CUE_KIT.BurstWindow,
	burstGap = CUE_KIT.BurstGap,
}

-- a real venue session over ECLIPSE's manifest and EclipseRoom's room values, its warnings collected
local function sessionOf(warnings: { string }): VenueShow.Session
	return VenueShow.new({
		venueId = "room_bus",
		show = { Heads = true },
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = EclipseManifest.build(Plan, Kit),
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		room = EclipseRoom.build(Plan, Kit, collect(warnings)),
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, CUE_PARAMS)
		end,
		warn = collect(warnings),
	})
end

-- Kit's Show switches with some overridden (every other switch Kit's)
local function showWith(families: { [string]: boolean }): RoomBus.ShowInput
	local merged = table.clone(Kit.ClubLife.Show.Families)
	for k, v in families do
		merged[k] = v
	end
	return { Families = merged, Arch = Kit.ClubLife.Show.Arch }
end

-- the house fixtures as the room families take them
local function houseFixtures(bus: Bus): RoomBus.Fixtures
	local f = EclipseRoom.fixtures(Plan, Kit, bus.LED)
	return { led = f.led, vip = f.vip }
end

-- a bus and the room families on it, over the house fixtures (or none)
local function busOf(show: RoomBus.ShowInput, fixtures: boolean, warnings: { string }): (RoomBus.Handle, Bus)
	local bus = RaveBuses.new()
	local h = RoomBus.new({
		show = show,
		fixtures = if fixtures then houseFixtures(bus) else nil,
		warn = collect(warnings),
	}, bus)
	return h, bus
end

-- every bus LED key the house fixtures fill
local function ledFixtures(): { RoomLed.Fixture }
	local f = EclipseRoom.fixtures(Plan, Kit, RaveBuses.new().LED).led
	local all: { RoomLed.Fixture } = {}
	for _, group in { f.LedWalls, f.Glass, f.Leak } do
		for _, fixture in group do
			table.insert(all, fixture)
		end
	end
	return all
end
local LED_FIXTURES = ledFixtures()
local VIP_DOMAIN = EclipseRoom.Domain.Vip

-- the bus's four fields against the frame's room output, each by its writer's rule; returns whether the frame was lit
local function check(bus: Bus, frame: Frame, at: string): boolean
	local room, row = frame.room, frame.row
	local arch = row ~= nil and room ~= nil and room.hasArch
	local washed = row ~= nil and room ~= nil and room.hasWash
	if not arch then
		eq(bus.strobe, nil, "strobe with no row or architecture" .. at)
		eq(bus.led, nil, "led with no row or architecture" .. at)
		eq(bus.vip, nil, "vip with no row or architecture" .. at)
	else
		local out = room :: RoomShow.RoomOutput
		eq(bus.strobe, out.strobe > 0, "strobe" .. at)
		local led = bus.led
		assert(led ~= nil, "no led on a lit frame" .. at)
		for _, f in LED_FIXTURES do
			local levels = RoomLed.levelsOf(out.arch, f.domainId) :: { number }
			local list = led[f.key]
			assert(list ~= nil, "no " .. f.key .. at)
			for r = 1, f.rows do
				for c = 1, f.cols do
					eq(list[(r - 1) * f.cols + c], levels[c], f.key .. " col " .. c .. " row " .. r .. at)
				end
			end
		end
		local vip = bus.vip
		assert(vip ~= nil, "no vip on a lit frame" .. at)
		local tiles = RoomLed.levelsOf(out.arch, VIP_DOMAIN) :: { number }
		eq(#vip, #tiles, "vip tiles" .. at)
		for i, level in tiles do
			eq(vip[i], level, "vip tile " .. i .. at)
		end
	end
	local w = bus.wash
	if not washed then
		eq(w, nil, "wash with no row or wash" .. at)
	else
		local out = room :: RoomShow.RoomOutput
		assert(w ~= nil, "no wash on a washed frame" .. at)
		eq(w.from, bus.ROLE.Wash, "wash from" .. at)
		eq(w.to, RoomRoles.of(bus.ROLE, out.wash.role), "wash to" .. at)
		local sample = out.wash
		local ambient = sample.role == RoomNames.ColourRole.Ambient
		local mix = if ambient then math.min(sample.mix / Kit.ClubLife.Show.Arch.floor, 1) else sample.mix
		eq(w.mix, mix, "wash mix" .. at)
	end
	return arch and washed
end

local function allNil(bus: Bus, what: string)
	eq(bus.strobe, nil, what .. ": strobe")
	eq(bus.wash, nil, what .. ": wash")
	eq(bus.led, nil, what .. ": led")
	eq(bus.vip, nil, what .. ": vip")
end

-- the first logged track whose room compiles, prepared on the session
local function trackOn(session: VenueShow.Session): string
	local keys: { string } = {}
	for key in TrackData do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		if session.prepare(key, nil, COMFORT) then
			local track = session.trackOf(key)
			if track ~= nil and track.room ~= nil then
				return key
			end
		end
	end
	error("no logged track compiled a room")
end

-- the lit frame's checks: calm, the leases, each switch off, off, no frame and no fixtures
local function litChecks(frame: Frame, at: string)
	local warnings: { string } = {}
	local h, bus = busOf(Kit.ClubLife.Show, true, warnings)
	RoomBus.write(h, frame, NORMAL, nil)
	allNil(bus, "Normal" .. at)
	RoomBus.write(h, frame, CLUB, OFF)
	allNil(bus, "the Off lease" .. at)
	RoomBus.write(h, frame, CLUB, STROBE)
	check(bus, frame, " under the Strobe lease" .. at)
	assert(bus.strobe ~= nil, "the Strobe lease left the strobes ClubRig's" .. at)
	RoomBus.off(h)
	allNil(bus, "off" .. at)
	RoomBus.write(h, frame, CLUB, nil)
	RoomBus.write(h, nil, CLUB, nil)
	allNil(bus, "no frame" .. at)
	local LED = bus.LED
	-- each non-LED switch off: its own field nil, the others written
	local cases: { { off: { [string]: boolean }, what: string, strobe: boolean, wash: boolean, vip: boolean } } = {
		{ off = { Strobes = false }, what = "Strobes", strobe = false, wash = true, vip = true },
		{ off = { Wash = false }, what = "Wash", strobe = true, wash = false, vip = true },
		{ off = { Vip = false }, what = "Vip", strobe = true, wash = true, vip = false },
	}
	for _, case in cases do
		local hOff, busOff = busOf(showWith(case.off), true, warnings)
		RoomBus.write(hOff, frame, CLUB, nil)
		eq(busOff.strobe ~= nil, case.strobe, case.what .. " off: strobe" .. at)
		eq(busOff.wash ~= nil, case.wash, case.what .. " off: wash" .. at)
		eq(busOff.vip ~= nil, case.vip, case.what .. " off: vip" .. at)
		eq(busOff.led ~= nil, true, case.what .. " off: led" .. at)
	end
	-- each LED switch off: its keys out of bus.led, the others written
	local groups: { { off: { [string]: boolean }, what: string, keys: { string } } } = {
		{ off = { LedWalls = false }, what = "LedWalls", keys = { LED.Wall, LED.Face } },
		{ off = { Glass = false }, what = "Glass", keys = { LED.Glass } },
		{ off = { Leak = false }, what = "Leak", keys = { LED.Leak } },
	}
	for _, g in groups do
		local hOff, busOff = busOf(showWith(g.off), true, warnings)
		RoomBus.write(hOff, frame, CLUB, nil)
		local led = busOff.led :: { [string]: { number } }
		for _, key in g.keys do
			eq(led[key], nil, g.what .. " off: " .. key .. at)
		end
		local kept = 0
		for _ in led do
			kept += 1
		end
		eq(kept, #LED_FIXTURES - #g.keys, g.what .. " off: the other LED keys" .. at)
		assert(busOff.strobe ~= nil and busOff.vip ~= nil, g.what .. " off: the others written" .. at)
	end
	eq(#warnings, 0, "warnings (" .. table.concat(warnings, "; ") .. ")")
	local quiet = showWith({ LedWalls = false, Glass = false, Leak = false, Vip = false })
	local hBare, busBare = busOf(quiet, false, warnings)
	RoomBus.write(hBare, frame, CLUB, nil)
	assert(busBare.strobe ~= nil and busBare.wash ~= nil, "no fixtures: the strobes and wash written" .. at)
	eq(busBare.led, nil, "no fixtures: led" .. at)
	eq(busBare.vip, nil, "no fixtures: vip" .. at)
	eq(#warnings, 0, "no fixtures, switches off: warnings")
	busOf(Kit.ClubLife.Show, false, warnings)
	assert(#warnings > 0, "no fixtures with the switches on: no warning")
end

test("RoomBus.calm: Normal or the Off lease; a lit level or the Strobe lease isn't", function()
	eq(RoomBus.calm(NORMAL, nil), true, "Normal")
	eq(RoomBus.calm(NORMAL, STROBE), true, "Normal under the Strobe lease")
	eq(RoomBus.calm(CLUB, OFF), true, "the Off lease")
	eq(RoomBus.calm(CLUB, nil), false, "Club")
	eq(RoomBus.calm(CLUB, STROBE), false, "the Strobe lease")
end)

test("a real session's frames reach the bus's four fields as the room output says; none without a row", function()
	local warnings: { string } = {}
	local session = sessionOf(warnings)
	local key = trackOn(session)
	local stepper = VenueStep.new(session, TrackData, COMFORT)
	local h, bus = busOf(Kit.ClubLife.Show, true, warnings)
	local lit, dark, cleared, checked = 0, 0, 0, false
	local wasLit = false
	local t = 0
	while t < TrackData[key].duration do
		VenueStep.begin(stepper, key, t, nil, false, nil)
		local frame = VenueStep.frame(stepper)
		local at = " at " .. t
		if not checked and frame.row ~= nil and frame.room ~= nil and frame.room.hasArch and frame.room.hasWash then
			litChecks(frame, at)
			checked = true
		end
		RoomBus.write(h, frame, CLUB, nil)
		if check(bus, frame, at) then
			lit += 1
			wasLit = true
		elseif frame.row == nil then
			dark += 1
			allNil(bus, "no row" .. at)
			if wasLit then
				cleared += 1
			end
			wasLit = false
		end
		t += STEP
	end
	assert(checked, "no frame had a row with architecture and a wash")
	assert(lit > 0, "no frame was lit")
	assert(cleared > 0, "no lit frame was followed by one without a row")
	eq(#warnings, 0, "warnings (" .. table.concat(warnings, "; ") .. ")")
	print(
		string.format("      %s: %d lit frames, %d without a row (%d right after a lit one)", key, lit, dark, cleared)
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("room_bus: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
