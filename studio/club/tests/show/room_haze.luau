--!strict
-- Offline tests for the haze on the show's scenes (studio/club/client/RoomHaze.luau) on the real Plan and Kit: the
-- pit and field zones from Plan, Kit.world and RaveHaze's cutter; Kit's atmosphere rows matching the catalogue
-- fixture (b3's room_specs.py) for all sixteen scenes, a row for every SceneId but BASELINE; the bus's haze nil with the
-- switch off, under Normal or reduce motion, with no track or score, under BASELINE, and on a bus with no ROLE; a fake generator's sample
-- reaching the bus field (zone densities, accent patches, mist, roles, burst); a puff firing once on forward play and
-- never on a seek (I06), its lift cleared by one, and the peak rule; Kit's calibration compiling on the real
-- Show/Atmosphere; and two venues stepping side by side, each bus holding only its own venue's haze. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_haze.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local RoomHaze = require("../../client/RoomHaze")
local RaveHaze = require("../../client/RaveHaze")
local Atmosphere = require("../../client/Show/Atmosphere")
local BeatMap = require("../../client/Show/BeatMap")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local RoomSpecs = require("./fixtures/roomspecs")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type AtmosphereSample = RoomTypes.AtmosphereSample
type RoomEvent = RoomTypes.RoomEvent
type ShowScore = ShowTypes.ShowScore
type ColourRole = RoomTypes.ColourRole

local TOL = 1e-9
-- the synthetic tracks' tempo: a beat every half second, BEATS beats long
local BEAT_SECONDS = 0.5
local BEATS = 400
-- the fake generator's sample: its lift and mist share, and the time before which it has no intent (BASELINE)
local FAKE_LIFT, FAKE_MIST = 0.1, 0.5
-- the fake puffs: a pulse cloud's at PUFF_AT, an impact plume's later
local PUFF_AT, PUFF_INTENSITY, PUFF_SECONDS = 10, 0.5, 2
local IMPACT_AT = 30
local FRAME = 1 / 30
local ROLES = table.freeze({ White = "W", Accent = "A", Blue = "B", Wash = "H" })
local TRACK = "RoomHazeTestTrack"

local passed, failed = 0, {}
local function test(name: string, body: () -> ())
	local ok, err = pcall(function(): unknown
		body()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(what .. ": " .. a .. " vs " .. b, 2)
	end
end

local beatTimes = table.create(BEATS)
for i = 1, BEATS do
	beatTimes[i] = (i - 1) * BEAT_SECONDS
end
local mapOutcome = BeatMap.new(beatTimes, 0)
assert(mapOutcome.ok, "beat map")
local MAP = mapOutcome.value

-- a score of (scene, beats) cues back to back from beat 0
local function scoreOf(list: { { any } }): ShowScore
	local cues: { ShowTypes.ScoreCue } = {}
	local beat = 0
	for i, c in list do
		table.insert(cues, {
			id = "cue" .. i,
			sceneId = c[1],
			startBeat = beat,
			endBeat = beat + c[2],
			variation = 0,
			variationKey = "v" .. i,
		})
		beat += c[2]
	end
	return {
		trackKey = TRACK,
		seed = 1,
		analysisRevision = 1,
		venueRevision = 1,
		presetRevision = 1,
		compilerVersion = 1,
		cues = cues,
	}
end

-- the fake generator: no intent before baselineUntil, then each zone at its weight, the role it is given
type FakeTrack = { baselineUntil: number, puffs: { RoomEvent }, zones: { RoomTypes.AtmosphereZone } }
local function puff(id: string, time: number, intensity: number): RoomEvent
	return {
		id = id,
		time = time,
		maxLate = FRAME * 2,
		recovery = ShowNames.Recovery.SkipOnSeek,
		family = RoomNames.EventFamily.Puffs,
		emitterIds = {},
		duration = PUFF_SECONDS,
		intensity = intensity,
		seed = 1,
	}
end
local function fakeGenerator(baselineUntil: number): RoomHaze.Generator<FakeTrack>
	return {
		compile = function(input)
			local events = { puff("p1", PUFF_AT, PUFF_INTENSITY), puff("p2", IMPACT_AT, 1) }
			return { ok = true, value = { baselineUntil = baselineUntil, puffs = events, zones = input.zones } }
		end,
		newSample = Atmosphere.newSample,
		sample = function(track: FakeTrack, zoneIndex: number, songTime: number, role: ColourRole, out): boolean
			if songTime < track.baselineUntil then
				return false
			end
			out.density, out.lift, out.mistShare, out.patchPhase = track.zones[zoneIndex].weight, FAKE_LIFT, FAKE_MIST, 0
			out.role = role
			return true
		end,
		puffs = function(track: FakeTrack)
			return track.puffs
		end,
	}
end

type Bus = { haze: RoomHaze.HazeField?, ROLE: RoomHaze.Roles? }
local function newBus(): Bus
	return { haze = nil, ROLE = ROLES }
end
local function frame(songTime: number, jumped: boolean?): RoomHaze.Frame
	return { trackKey = TRACK, songTime = songTime, jumped = jumped == true, calm = false, accent = false }
end

-- a handle over show (Kit.ClubLife.Show unless given) and the generator, every warning collected
local function handle<T>(gen: RoomHaze.Generator<T>, score: ShowScore?, show: any?, rave: any?): (any, Bus, { string })
	local warnings: { string } = {}
	local bus = newBus()
	local h = RoomHaze.new({
		show = if show ~= nil then show else Kit.ClubLife.Show,
		rave = if rave ~= nil then rave else Kit.ClubLife.Rave,
		plan = Plan,
		atmosphere = gen,
		scoreOf = function(_key: string)
			return score, if score ~= nil then MAP else nil
		end,
		warn = function(m: string)
			table.insert(warnings, m)
		end,
	}, bus)
	return h, bus, warnings
end

local ORBIT = scoreOf({ { ShowNames.SceneId.Orbit, BEATS - 1 } })
local H = Kit.ClubLife.Rave.Haze

test("zones: the pit at Base, the field at Density - Base over the cutter's columns", function()
	local zones, columns = RoomHaze.zones(Plan, H)
	check(#zones == 2, "two zones")
	check(zones[1].id == RoomHaze.Zone.Pit and zones[2].id == RoomHaze.Zone.Field, "ids")
	near(zones[1].weight, H.Base, "pit weight")
	near(zones[2].weight, H.Density - H.Base, "field weight")
	-- the club box (Kit.clubBox's corners), the pit (the manifest's inset) and the vestibule (ClubLifeGeo's) by
	-- Kit.world
	local function rect(a: any, b: any): { number }
		return { math.min(a.X, b.X), math.min(a.Z, b.Z), math.max(a.X, b.X), math.max(a.Z, b.Z) }
	end
	local club = rect(
		Kit.world(Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, 0),
		Kit.world(Plan.PLATE, Plan.PLATE, 0)
	)
	local d, s = Plan.DANCE, Plan.DANCE_STEP
	local pit = rect(Kit.world(d[1] + s, d[2] + s, 0), Kit.world(d[3] - s, d[4] - s, 0))
	local v, vw = Plan.VESTIBULE, Plan.VESTIBULE_WALL
	local vest = rect(Kit.world(v[1], v[2] - vw, 0), Kit.world(v[3] + vw, v[4] + vw, 0))
	local cells = RaveHaze.hazeField(club[1], club[2], club[3], club[4], pit, H.Cell, H.Spread, vest)
	check(columns > 0 and columns == #cells, "columns " .. columns .. " vs " .. #cells)
end)

test("Kit's rows match the catalogue for all sixteen scenes; every SceneId but BASELINE has one", function()
	local count = 0
	for name, rows in Kit.ClubLife.Show.Rooms do
		count += 1
		local spec = RoomSpecs[string.lower(name)]
		check(spec ~= nil, name .. " is a catalogue scene")
		local a, b = rows.atmosphere, spec.atmosphere
		check(a.preset == b.preset, name .. " preset")
		near(a.multiplier, b.multiplier, name .. " multiplier")
		near(a.responseSeconds, b.responseSeconds, name .. " response")
	end
	local specs = 0
	for _ in RoomSpecs do
		specs += 1
	end
	check(count == specs, "every catalogue scene in Kit")
	local _, _, warnings = handle(fakeGenerator(0), ORBIT)
	check(#warnings == 0, "no scene without a row: " .. table.concat(warnings, "; "))
end)

test("the bus's haze is nil with the switch off, under Normal, with no track or score, and under BASELINE", function()
	local off = table.clone(Kit.ClubLife.Show)
	off.Families = { Haze = false }
	local h, bus = handle(fakeGenerator(0), ORBIT, off)
	RoomHaze.write(h, frame(5))
	check(bus.haze == nil and not RoomHaze.isActive(h), "switch off")
	local h2, bus2 = handle(fakeGenerator(0), ORBIT)
	local calm = frame(5)
	calm.calm = true
	RoomHaze.write(h2, calm)
	check(bus2.haze == nil, "Normal")
	local none = frame(5)
	none.trackKey = nil
	RoomHaze.write(h2, none)
	check(bus2.haze == nil, "no track")
	local h3, bus3 = handle(fakeGenerator(0), nil)
	RoomHaze.write(h3, frame(5))
	check(bus3.haze == nil, "no score")
	local h4, bus4 = handle(fakeGenerator(100), ORBIT)
	RoomHaze.write(h4, frame(5))
	check(bus4.haze == nil, "BASELINE (the generator's false)")
	RoomHaze.write(h4, frame(101))
	check(bus4.haze ~= nil, "a scene after it")
	RoomHaze.off(h4)
	check(bus4.haze == nil and not RoomHaze.isActive(h4), "off")
end)

test("a bus with no ROLE (RaveBus without its haze field) keeps the haze its own, warned once", function()
	local h, bus, warnings = handle(fakeGenerator(0), ORBIT)
	bus.ROLE = nil
	RoomHaze.write(h, frame(5))
	RoomHaze.write(h, frame(5 + FRAME))
	check(bus.haze == nil and not RoomHaze.isActive(h), "nil")
	check(#warnings == 1, "warned once: " .. #warnings)
end)

test("a fake sample reaches the bus field", function()
	local h, bus = handle(fakeGenerator(0), ORBIT)
	RoomHaze.write(h, frame(5))
	local f = bus.haze
	assert(f ~= nil, "set")
	near(f.pit, H.Base, "pit")
	near(f.field, H.Density - H.Base, "field, no accent")
	near(f.patch, 0, "no patches with no accent")
	near(f.mist, H.MistShare * FAKE_MIST, "mist")
	check(f.role == ROLES.Wash, "base as the wash")
	near(f.burst :: number, FAKE_LIFT, "burst the lift")
	local accent = frame(5 + FRAME)
	accent.accent = true
	RoomHaze.write(h, accent)
	local g = bus.haze
	assert(g ~= nil, "set with an accent")
	local mix = Kit.ClubLife.Rave.Mix
	local share = mix.Accent / (mix.White + mix.Accent)
	near(g.patch, (H.Density - H.Base) * share, "patches")
	near(g.field + g.patch, H.Density - H.Base, "field and patches whole")
	check(g.role == ROLES.Accent, "accent")
end)

test("a puff fires once on forward play, never on a seek, and a seek clears its lift", function()
	local h, bus = handle(fakeGenerator(0), ORBIT)
	local fired: { string } = {}
	local t = PUFF_AT - 1
	while t < PUFF_AT + 1 do
		for _, e in RoomHaze.write(h, frame(t)) do
			table.insert(fired, e.id)
		end
		t += FRAME
	end
	check(#fired == 1 and fired[1] == "p1", "fired once: " .. table.concat(fired, ","))
	local f = bus.haze
	assert(f ~= nil, "set at the puff")
	check((f.burst :: number) > FAKE_LIFT, "the puff lifts the burst")
	-- a seek back before it and over it in one jump: nothing fires, the lift cleared
	RoomHaze.write(h, frame(PUFF_AT - 3, true))
	local jumped = RoomHaze.write(h, frame(PUFF_AT + FRAME / 2, true))
	check(#jumped == 0, "a seek fires nothing")
	local g = bus.haze
	assert(g ~= nil, "set after the seek")
	near(g.burst :: number, FAKE_LIFT, "lift cleared")
	-- a seek just before the impact, then on through it: it fires, as a peak
	RoomHaze.write(h, frame(IMPACT_AT - 1, true))
	local peak: RoomEvent? = nil
	t = IMPACT_AT - 1 + FRAME
	while t < IMPACT_AT + 1 do
		for _, e in RoomHaze.write(h, frame(t)) do
			peak = e
		end
		t += FRAME
	end
	assert(peak ~= nil, "impact fired")
	check(RoomHaze.isPeak(h, peak), "an impact is a peak puff")
	check(not RoomHaze.isPeak(h, puff("x", 0, PUFF_INTENSITY)), "a pulse cloud's is not")
end)

test("Kit's calibration compiles on the real Atmosphere; BASELINE leaves the haze its own", function()
	local score = scoreOf({ { ShowNames.SceneId.Baseline, 32 }, { ShowNames.SceneId.Orbit, 64 }, { ShowNames.SceneId.Hammer, 64 } })
	local h, bus, warnings = handle(Atmosphere, score)
	RoomHaze.write(h, frame(4))
	check(#warnings == 0, "compiled: " .. table.concat(warnings, "; "))
	check(bus.haze == nil, "BASELINE")
	RoomHaze.write(h, frame(32 * BEAT_SECONDS + 20))
	local f = bus.haze
	assert(f ~= nil, "ORBIT sets it")
	check(f.pit > 0 and f.field > 0 and f.mist > 0, "densities")
	check(f.role == ROLES.Wash, "role")
end)

test("two venues step side by side, each bus its own", function()
	local raveB = table.clone(Kit.ClubLife.Rave)
	raveB.Haze = table.clone(H)
	raveB.Haze.Base = H.Base / 2
	local showB = table.clone(Kit.ClubLife.Show)
	showB.Families = { Haze = false }
	local a, busA = handle(fakeGenerator(0), ORBIT)
	local b, busB = handle(fakeGenerator(0), ORBIT, nil, raveB)
	local c, busC = handle(fakeGenerator(0), ORBIT, showB)
	for i = 0, 10 do
		RoomHaze.write(a, frame(5 + i * FRAME))
		RoomHaze.write(b, frame(50 + i * FRAME))
		RoomHaze.write(c, frame(5 + i * FRAME))
	end
	local fa, fb = busA.haze, busB.haze
	assert(fa ~= nil and fb ~= nil, "venues A and B set")
	check(fa ~= fb, "two field records")
	near(fa.pit, H.Base, "venue A's pit")
	near(fb.pit, H.Base / 2, "venue B's pit")
	check(busC.haze == nil, "venue C off, A and B on")
end)

print(("room_haze: %d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("room_haze: " .. table.concat(failed, ", "))
end
