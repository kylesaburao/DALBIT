--!strict
-- Offline tests for the strobes and the wash on the show's scenes (studio/club/client/RoomStrobe.luau and
-- RoomWash.luau) and the bus's colour roles (RoomRoles.luau): RoomRoles mapping every colour role; a fake session
-- frame reaching bus.strobe (true at a strength above 0, false at 0) and bus.wash (from the room's own wash to each
-- colour role's bus role by the sample's mix, an ambient sample's rescaled by the venue's floor, a bad floor warned once
-- and unscaled, the one reused record), each nil on BASELINE (no row), under Normal or reduce motion (calm), with its
-- switch off or absent, with no room and while its family has no intent, the wash also on a bus with no ROLE (warned
-- once with the switch on); neither writing any other bus field; and a real venue
-- session over a logged track and the tests' room values (fixtures/roomvenue) driving both: the strobes on through
-- the room's accepted onset windows and off between them, the wash following the frame's sample. Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_strobewash.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local RoomRoles = require("../../client/RoomRoles")
local RoomStrobe = require("../../client/RoomStrobe")
local RoomWash = require("../../client/RoomWash")
local RaveBuses = require("../../client/RaveBuses")
local VenueShow = require("../../client/VenueShow")
local EclipseManifest = require("../../client/EclipseManifest")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local TrackCues = require("../../client/Show/TrackCues")
local roomVenue = require("./fixtures/roomvenue")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Frame = VenueShow.Frame
type Session = VenueShow.Session
type ColourRole = RoomTypes.ColourRole
type ComfortPolicy = ShowTypes.ComfortPolicy

local FRAME = 1 / 30
local NORMAL: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }
-- a fake strobe strength and wash mix
local STRENGTH, MIX = 0.6, 0.35
-- the venue's floor, the row intensity that shows the ambient wash in full
local FLOOR = Kit.ClubLife.Show.Arch.floor
local ROLES = table.freeze({ White = "W", Accent = "A", Blue = "B", Wash = "H" })
local COLOUR = RoomNames.ColourRole
-- every colour role and its bus role in ROLES
local ROLE_CASES: { { role: ColourRole, bus: string } } = {
	{ role = COLOUR.Base, bus = ROLES.Wash },
	{ role = COLOUR.Accent, bus = ROLES.Accent },
	{ role = COLOUR.ImpactWhite, bus = ROLES.White },
	{ role = COLOUR.Ambient, bus = ROLES.Blue },
}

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

-- a warning where none is expected fails the test
local function failOnWarn(message: string)
	error("unexpected warning: " .. message, 2)
end

-- the venue's Show values with each module's switch given (nil: absent)
local function strobeShow(on: boolean?): { Families: RoomStrobe.Switches }
	return { Families = { Strobes = on } }
end
local function washShow(on: boolean?): { Families: RoomWash.Switches }
	return { Families = { Wash = on } }
end
-- the mix RoomWash writes for a sample of this role and mix at the venue's floor
local function shownMix(role: ColourRole, mix: number): number
	return if role == COLOUR.Ambient then math.min(mix / FLOOR, 1) else mix
end

-- a fake session frame: a room output with the strobe strength and wash sample given, hasArch and hasWash set, and
-- a room row (row false: none, BASELINE)
local function fakeFrame(strobe: number, role: ColourRole, row: boolean, mix: number?): Frame
	local room = (
		{
			lasers = {},
			arch = {},
			atmosphere = {},
			wash = { role = role, mix = if mix ~= nil then mix else MIX },
			strobe = strobe,
			hasLasers = true,
			hasArch = true,
			hasWash = true,
			hasAtmosphere = false,
		} :: unknown
	) :: RoomShow.RoomOutput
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

-- the bus's fields other than the one a module writes, as a comparable string
local function others(bus: RaveBuses.Bus, own: string): string
	local keys: { string } = {}
	for k, v in (bus :: unknown) :: { [string]: unknown } do
		if k ~= own then
			table.insert(keys, k .. "=" .. tostring(v))
		end
	end
	table.sort(keys)
	return table.concat(keys, ",")
end

test("RoomRoles: every colour role as the bus's role", function()
	for _, case in ROLE_CASES do
		eq(RoomRoles.of(ROLES, case.role), case.bus, case.role)
	end
	local bus = RaveBuses.new()
	eq(RoomRoles.of(bus.ROLE, COLOUR.Base), bus.ROLE.Wash, "the shared ROLE's base")
end)

test("RoomStrobe: the strength as bus.strobe, true above 0 and false at 0; no other field written", function()
	local bus = RaveBuses.new()
	local before = others(bus, "strobe")
	local h = RoomStrobe.new({ show = strobeShow(true) }, bus)
	RoomStrobe.write(h, fakeFrame(STRENGTH, COLOUR.Base, true), false)
	eq(bus.strobe, true, "a strength above 0")
	RoomStrobe.write(h, fakeFrame(0, COLOUR.Base, true), false)
	eq(bus.strobe, false, "a strength of 0")
	eq(others(bus, "strobe"), before, "the bus's other fields")
	RoomStrobe.write(h, fakeFrame(STRENGTH, COLOUR.Base, true), false)
	RoomStrobe.off(h)
	eq(bus.strobe, nil, "off")
end)

test("RoomStrobe: nil on BASELINE, calm, the switch off or absent, no room and no architecture", function()
	local bus = RaveBuses.new()
	local on = RoomStrobe.new({ show = strobeShow(true) }, bus)
	local function after(h: RoomStrobe.Handle, frame: Frame, calm: boolean, what: string)
		RoomStrobe.write(on, fakeFrame(STRENGTH, COLOUR.Base, true), false)
		eq(bus.strobe, true, what .. ": set first")
		RoomStrobe.write(h, frame, calm)
		eq(bus.strobe, nil, what)
	end
	after(on, fakeFrame(STRENGTH, COLOUR.Base, false), false, "BASELINE (no row)")
	after(on, fakeFrame(STRENGTH, COLOUR.Base, true), true, "calm")
	after(RoomStrobe.new({ show = strobeShow(false) }, bus), fakeFrame(STRENGTH, COLOUR.Base, true), false, "off")
	after(RoomStrobe.new({ show = strobeShow(nil) }, bus), fakeFrame(STRENGTH, COLOUR.Base, true), false, "absent")
	local noRoom = fakeFrame(STRENGTH, COLOUR.Base, true)
	noRoom.room = nil
	after(on, noRoom, false, "no room")
	local noArch = fakeFrame(STRENGTH, COLOUR.Base, true)
	local room = noArch.room :: RoomShow.RoomOutput
	room.hasArch = false
	after(on, noArch, false, "no architecture")
end)

test("RoomWash: from the room's wash to each role's bus role by the mix, one record; no other field written", function()
	local bus = RaveBuses.new()
	local before = others(bus, "wash")
	local h = RoomWash.new({ show = washShow(true), floor = FLOOR, warn = failOnWarn }, bus)
	local record: RaveBuses.Wash? = nil
	for _, case in ROLE_CASES do
		RoomWash.write(h, fakeFrame(0, case.role, true), false)
		local wash = bus.wash
		assert(wash ~= nil, "no wash for " .. case.role)
		eq(wash.from, bus.ROLE.Wash, case.role .. ": from")
		eq(wash.to, RoomRoles.of(bus.ROLE, case.role), case.role .. ": to")
		eq(wash.mix, shownMix(case.role, MIX), case.role .. ": mix")
		if record ~= nil then
			assert(rawequal(record, wash), "a new record for " .. case.role)
		end
		record = wash
	end
	eq(others(bus, "wash"), before, "the bus's other fields")
	RoomWash.off(h)
	eq(bus.wash, nil, "off")
end)

test("RoomWash: an ambient sample is full at the venue's floor; Base and Accent keep the sample's mix", function()
	local bus = RaveBuses.new()
	local h = RoomWash.new({ show = washShow(true), floor = FLOOR, warn = failOnWarn }, bus)
	local function mixOf(role: ColourRole, mix: number): number
		RoomWash.write(h, fakeFrame(0, role, true, mix), false)
		local wash = bus.wash
		assert(wash ~= nil, "no wash for " .. role)
		return wash.mix
	end
	eq(mixOf(COLOUR.Ambient, FLOOR), 1, "ambient at the floor")
	eq(mixOf(COLOUR.Ambient, FLOOR / 2), 0.5, "ambient at half the floor")
	eq(mixOf(COLOUR.Ambient, 0), 0, "ambient at nothing")
	local function keeps(role: ColourRole)
		eq(mixOf(role, FLOOR), FLOOR, role .. " at the floor")
		eq(mixOf(role, FLOOR / 2), FLOOR / 2, role .. " at half the floor")
	end
	keeps(COLOUR.Base)
	keeps(COLOUR.Accent)
end)

test("RoomWash: a floor that isn't positive is warned once and the ambient mix stays unscaled", function()
	local bus = RaveBuses.new()
	for _, floor in { 0, -FLOOR, 0 / 0, math.huge } do
		local warnings: { string } = {}
		local h = RoomWash.new({
			show = washShow(true),
			floor = floor,
			warn = function(m: string)
				table.insert(warnings, m)
			end,
		}, bus)
		RoomWash.write(h, fakeFrame(0, COLOUR.Ambient, true), false)
		RoomWash.write(h, fakeFrame(0, COLOUR.Ambient, true), false)
		local wash = bus.wash
		assert(wash ~= nil, "no wash at floor " .. floor)
		eq(wash.mix, MIX, "unscaled at floor " .. floor)
		eq(#warnings, 1, "warned once at floor " .. floor)
	end
end)

test("RoomWash: nil on BASELINE, calm, the switch off or absent, no room and no wash", function()
	local bus = RaveBuses.new()
	local on = RoomWash.new({ show = washShow(true), floor = FLOOR, warn = failOnWarn }, bus)
	local function after(h: RoomWash.Handle, frame: Frame, calm: boolean, what: string)
		RoomWash.write(on, fakeFrame(0, COLOUR.Accent, true), false)
		assert(bus.wash ~= nil, what .. ": set first")
		RoomWash.write(h, frame, calm)
		eq(bus.wash, nil, what)
	end
	after(on, fakeFrame(0, COLOUR.Accent, false), false, "BASELINE (no row)")
	after(on, fakeFrame(0, COLOUR.Accent, true), true, "calm")
	local off = RoomWash.new({ show = washShow(false), floor = FLOOR, warn = failOnWarn }, bus)
	after(off, fakeFrame(0, COLOUR.Accent, true), false, "off")
	local absent = RoomWash.new({ show = washShow(nil), floor = FLOOR, warn = failOnWarn }, bus)
	after(absent, fakeFrame(0, COLOUR.Accent, true), false, "absent")
	local noRoom = fakeFrame(0, COLOUR.Accent, true)
	noRoom.room = nil
	after(on, noRoom, false, "no room")
	local noWash = fakeFrame(0, COLOUR.Accent, true)
	local room = noWash.room :: RoomShow.RoomOutput
	room.hasWash = false
	after(on, noWash, false, "no wash")
end)

test("RoomWash: a bus with no ROLE keeps its own wash, warned once with the switch on", function()
	local warnings: { string } = {}
	local function collect(m: string)
		table.insert(warnings, m)
	end
	local bus: RoomWash.WashBus = { wash = nil, ROLE = nil }
	local h = RoomWash.new({ show = washShow(true), floor = FLOOR, warn = collect }, bus)
	RoomWash.write(h, fakeFrame(0, COLOUR.Accent, true), false)
	RoomWash.write(h, fakeFrame(0, COLOUR.Accent, true), false)
	eq(bus.wash, nil, "no ROLE")
	eq(#warnings, 1, "warned once")
	local quiet = RoomWash.new({ show = washShow(false), floor = FLOOR, warn = collect }, bus)
	RoomWash.write(quiet, fakeFrame(0, COLOUR.Accent, true), false)
	eq(#warnings, 1, "no warning with the switch off")
end)

local trackKeys: { string } = {}
for key in TrackData do
	table.insert(trackKeys, key)
end
table.sort(trackKeys)

local DARK: ShowTypes.BaselineLight = table.freeze({ intensity = 0 })
local MANIFEST = EclipseManifest.build(Plan, Kit)
local KIT = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }
local CUE_KIT = Kit.ClubLife.Show.Cues
local CUE_PARAMS: TrackCues.CueParams = {
	peakMargin = CUE_KIT.PeakMargin,
	peakMax = CUE_KIT.PeakMax,
	burstRise = CUE_KIT.BurstRise,
	burstWindow = CUE_KIT.BurstWindow,
	burstGap = CUE_KIT.BurstGap,
}
local function cuesOf(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
	return TrackCues.fromAnalysis(analysis, CUE_PARAMS)
end

-- a real session over ECLIPSE's manifest with the tests' room values, its warnings collected
local function sessionOf(warnings: { string }): Session
	return VenueShow.new({
		venueId = "room_strobewash",
		show = { Heads = true },
		kit = KIT,
		manifest = MANIFEST,
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return DARK
		end,
		room = roomVenue(false),
		trackCues = cuesOf,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
end

test("a real session's frames: the strobes through the accepted onset windows, the wash on the sample", function()
	local session = sessionOf({})
	local key: string? = nil
	for _, k in trackKeys do
		if key == nil and session.prepare(k, nil, NORMAL) then
			local track = session.trackOf(k)
			if track ~= nil and track.room ~= nil then
				key = k
			end
		end
	end
	assert(key ~= nil, "no logged track compiled a room")
	local trackKey = key :: string
	local bus = RaveBuses.new()
	local strobe = RoomStrobe.new({ show = strobeShow(true) }, bus)
	local wash = RoomWash.new({ show = washShow(true), floor = FLOOR, warn = failOnWarn }, bus)
	local input: VenueShow.Input = { trackKey = trackKey, songTime = 0, comfort = NORMAL, jumped = false }
	local on, between, washed, none = 0, 0, 0, 0
	local t = 0
	while t < TrackData[trackKey].duration do
		input.songTime = t
		local frame = session.step(input)
		RoomStrobe.write(strobe, frame, false)
		RoomWash.write(wash, frame, false)
		local room = frame.room
		if frame.row ~= nil and room ~= nil and room.hasArch then
			eq(bus.strobe, room.strobe > 0, "bus.strobe at " .. t)
			if bus.strobe == true then
				on += 1
			else
				between += 1
			end
		else
			eq(bus.strobe, nil, "bus.strobe with no row or architecture at " .. t)
			none += 1
		end
		local w = bus.wash
		if frame.row ~= nil and room ~= nil and room.hasWash then
			assert(w ~= nil, "no wash at " .. t)
			eq(w.from, bus.ROLE.Wash, "from at " .. t)
			eq(w.to, RoomRoles.of(bus.ROLE, room.wash.role), "to at " .. t)
			eq(w.mix, shownMix(room.wash.role, room.wash.mix), "mix at " .. t)
			washed += 1
		else
			eq(w, nil, "bus.wash with no row or wash at " .. t)
		end
		t += FRAME
	end
	assert(on > 0, "the strobes never flashed")
	assert(between > 0, "the strobes never rested inside a row")
	assert(washed > 0, "the wash never followed the show")
	print(
		string.format(
			"      %s: strobe on %d, between %d, no row %d, wash %d frames",
			trackKey,
			on,
			between,
			none,
			washed
		)
	)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("room_strobewash: " .. table.concat(failed, ", "))
end
