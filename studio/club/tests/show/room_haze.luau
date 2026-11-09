--!strict
-- Offline tests for the haze on the show's scenes (studio/club/client/RoomHaze.luau) on the real Plan and Kit: the
-- pit and field zones from Plan, Kit.world and RaveHaze's cutter; Kit's atmosphere rows matching the catalogue
-- fixture (b3's room_specs.py) for all sixteen scenes, a row for every SceneId but BASELINE; Kit's calibration
-- compiling on the real Show/Atmosphere through atmosphereConfig; the bus's haze nil with the switch off, under Normal
-- or reduce motion, with no show, with no atmosphere (BASELINE) and on a bus with no ROLE; a fake RoomShow frame
-- reaching the bus field (zone densities, accent patches, mist, every role, burst); the drop's swell (brief 51 items
-- 28 and 71) lifting only the burst, never past a full puff's, and nothing while the bus's haze is off; a puff firing once on forward play
-- and never on a seek or a join (I06), its lift cleared by a seek, and the peak rule; and two venues stepping side by
-- side, each bus holding only its own venue's haze. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/room_haze.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local RoomHaze = require("../../client/RoomHaze")
local RaveHaze = require("../../client/RaveHaze")
local Atmosphere = require("../../client/Show/Atmosphere")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local RoomSpecs = require("./fixtures/roomspecs")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type AtmosphereSample = RoomTypes.AtmosphereSample
type RoomEvent = RoomTypes.RoomEvent
type ColourRole = RoomTypes.ColourRole

local TOL = 1e-9
-- the fake sample's lift and mist share
local FAKE_LIFT, FAKE_MIST = 0.1, 0.5
-- the fake puffs: a pulse cloud's at PUFF_AT, an impact plume's later
local PUFF_AT, PUFF_INTENSITY, PUFF_SECONDS = 10, 0.5, 2
local IMPACT_AT = 30
local FRAME = 1 / 30
local ROLES = table.freeze({ White = "W", Accent = "A", Blue = "B", Wash = "H" })
local TRACK = "RoomHazeTestTrack"
-- every scene by its ShowNames.SceneId field name
local SCENE_BY_NAME: { [string]: ShowTypes.SceneId } = table.clone(ShowNames.SceneId)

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

-- a fake RoomShow output: each zone's sample at its zone's weight (a field density of 1), FAKE_LIFT and FAKE_MIST,
-- in role; and the show's puffs, a pulse cloud's at PUFF_AT and an impact plume's at IMPACT_AT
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
local PUFFS: { RoomEvent } = { puff("p1", PUFF_AT, PUFF_INTENSITY), puff("p2", IMPACT_AT, 1) }

type Bus = { haze: RoomHaze.HazeField?, ROLE: RoomHaze.Roles? }
local function newBus(): Bus
	return { haze = nil, ROLE = ROLES }
end

-- Kit.ClubLife.Show with the haze's switch on (Kit ships it off until the venue session feeds it)
local SHOW_ON = table.clone(Kit.ClubLife.Show)
SHOW_ON.Families = { Haze = true }

-- a handle over show and rave (Kit.ClubLife's, the haze's switch on, unless given), every warning collected
local function handle(show: any?, rave: any?): (RoomHaze.Handle, Bus, { string })
	local warnings: { string } = {}
	local bus = newBus()
	local h = RoomHaze.new({
		show = if show ~= nil then show else SHOW_ON,
		rave = if rave ~= nil then rave else Kit.ClubLife.Rave,
		plan = Plan,
		warn = function(m: string)
			table.insert(warnings, m)
		end,
	}, bus)
	return h, bus, warnings
end

-- the fake frame at songTime: the handle's zones each at its weight, the show's puffs
local function frame(h: RoomHaze.Handle, songTime: number, jumped: boolean?, role: ColourRole?): RoomHaze.Frame
	local samples: { AtmosphereSample } = {}
	for i, zone in h.zones do
		samples[i] = {
			density = zone.weight,
			lift = FAKE_LIFT,
			patchPhase = 0,
			mistShare = FAKE_MIST,
			role = if role ~= nil then role else RoomNames.ColourRole.Base,
		}
	end
	return {
		puffs = PUFFS,
		hasAtmosphere = true,
		atmosphere = samples,
		songTime = songTime,
		jumped = jumped == true,
		calm = false,
		accent = false,
		swell = 0,
	}
end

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
	-- the catalogue's row whose scene id is name in lower case
	local function specOf(name: string): RoomTypes.RoomRow?
		for id, row in RoomSpecs do
			if id == string.lower(name) then
				return row
			end
		end
		return nil
	end
	local count = 0
	for name, rows in Kit.ClubLife.Show.Rooms do
		count += 1
		local spec = specOf(name)
		assert(spec ~= nil, name .. " is a catalogue scene")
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
	local h, _, warnings = handle()
	check(#warnings == 0, "no scene without a row: " .. table.concat(warnings, "; "))
	for _, id: ShowTypes.SceneId in SCENE_BY_NAME do
		check((h.rows[id] ~= nil) == (id ~= ShowNames.SceneId.Baseline), "row for " .. id)
	end
end)

test("Kit's calibration compiles on the real Atmosphere through atmosphereConfig", function()
	local h = handle()
	local cfg = RoomHaze.atmosphereConfig(h, TRACK, { 8, 16, 24 })
	check(cfg.zones == h.zones and cfg.params.puffs.seedKey == TRACK, "zones and seed")
	local spans: { RoomTypes.AtmosphereSpan } = {
		{ startTime = 0, endTime = 16, row = nil },
		{ startTime = 16, endTime = 48, row = h.rows[ShowNames.SceneId.Orbit] },
		{ startTime = 48, endTime = 80, row = h.rows[ShowNames.SceneId.Hammer] },
	}
	local made = Atmosphere.compile({ spans = spans, zones = cfg.zones, params = cfg.params })
	check(made.ok, "compiled: " .. (if made.ok then "" else made.reason))
	assert(made.ok, "compiled")
	local out = Atmosphere.newSample()
	check(not Atmosphere.sample(made.value, 1, 8, RoomNames.ColourRole.Base, out), "BASELINE has no sample")
	check(Atmosphere.sample(made.value, 1, 30, RoomNames.ColourRole.Base, out) and out.density > 0, "ORBIT's pit")
end)

test("the bus's haze is nil with the switch off, under Normal, with no show, no atmosphere or no ROLE", function()
	local off = table.clone(Kit.ClubLife.Show)
	off.Families = { Haze = false }
	local h, bus, warnings = handle(off)
	bus.ROLE = nil
	RoomHaze.write(h, frame(h, 5))
	check(bus.haze == nil and not RoomHaze.isActive(h) and #warnings == 0, "switch off, no warning")
	local h2, bus2 = handle()
	local calm = frame(h2, 5)
	calm.calm = true
	RoomHaze.write(h2, calm)
	check(bus2.haze == nil, "Normal")
	local none = frame(h2, 5)
	none.puffs = nil
	RoomHaze.write(h2, none)
	check(bus2.haze == nil, "no show")
	local baseline = frame(h2, 5)
	baseline.hasAtmosphere = false
	RoomHaze.write(h2, baseline)
	check(bus2.haze == nil, "BASELINE")
	RoomHaze.write(h2, frame(h2, 6))
	check(bus2.haze ~= nil and RoomHaze.isActive(h2), "a scene")
	RoomHaze.off(h2)
	check(bus2.haze == nil and not RoomHaze.isActive(h2), "off")
	local h3, bus3, warned = handle()
	bus3.ROLE = nil
	RoomHaze.write(h3, frame(h3, 5))
	RoomHaze.write(h3, frame(h3, 5 + FRAME))
	check(bus3.haze == nil and #warned == 1, "no ROLE: nil, warned once (" .. #warned .. ")")
end)

test("a fake frame reaches the bus field", function()
	local h, bus = handle()
	RoomHaze.write(h, frame(h, 5))
	local f = bus.haze
	assert(f ~= nil, "set")
	near(f.pit, H.Base, "pit")
	near(f.field, H.Density - H.Base, "field, no accent")
	near(f.patch, 0, "no patches with no accent")
	near(f.mist, H.MistShare * FAKE_MIST, "mist")
	check(f.role == ROLES.Wash, "base as the wash")
	near(f.burst :: number, FAKE_LIFT, "burst the lift")
	local accent = frame(h, 5 + FRAME, false, RoomNames.ColourRole.Accent)
	accent.accent = true
	RoomHaze.write(h, accent)
	local g = bus.haze
	assert(g ~= nil, "set with an accent")
	local mix = Kit.ClubLife.Rave.Mix
	local share = mix.Accent / (mix.White + mix.Accent)
	near(g.patch, (H.Density - H.Base) * share, "patches")
	near(g.field + g.patch, H.Density - H.Base, "field and patches whole")
	check(g.role == ROLES.Accent, "accent")
	RoomHaze.write(h, frame(h, 5 + 2 * FRAME, false, RoomNames.ColourRole.ImpactWhite))
	check((bus.haze :: RoomHaze.HazeField).role == ROLES.White, "impact white")
	RoomHaze.write(h, frame(h, 5 + 3 * FRAME, false, RoomNames.ColourRole.Ambient))
	check((bus.haze :: RoomHaze.HazeField).role == ROLES.Blue, "ambient")
end)

test("the drop's swell lifts the burst up to a full puff's and leaves the densities; none while off", function()
	local h, bus = handle()
	for _, swell in { 0, FAKE_LIFT / 2, (1 + FAKE_LIFT) / 2, 1, 2 } do
		local f = frame(h, 5)
		f.swell = swell
		RoomHaze.write(h, f)
		local g = bus.haze
		assert(g ~= nil, "set")
		near(g.burst :: number, math.min(math.max(swell, FAKE_LIFT), 1), "burst at swell " .. swell)
		near(g.pit, H.Base, "pit unchanged at swell " .. swell)
		near(g.field, H.Density - H.Base, "field unchanged at swell " .. swell)
	end
	local calm = frame(h, 5)
	calm.swell, calm.calm = 1, true
	RoomHaze.write(h, calm)
	check(bus.haze == nil, "no swell while the bus's haze is off")
end)

test("a puff fires once on forward play, never on a seek, and a seek clears its lift", function()
	local h, bus = handle()
	local fired: { string } = {}
	local t = PUFF_AT - 1
	while t < PUFF_AT + 1 do
		for _, e in RoomHaze.write(h, frame(h, t)) do
			table.insert(fired, e.id)
		end
		t += FRAME
	end
	check(#fired == 1 and fired[1] == "p1", "fired once: " .. table.concat(fired, ","))
	local f = bus.haze
	assert(f ~= nil, "set at the puff")
	check((f.burst :: number) > FAKE_LIFT, "the puff lifts the burst")
	-- a seek back before it and over it in one jump: nothing fires, the lift cleared
	RoomHaze.write(h, frame(h, PUFF_AT - 3, true))
	local jumped = RoomHaze.write(h, frame(h, PUFF_AT + FRAME / 2, true))
	check(#jumped == 0, "a seek fires nothing")
	local g = bus.haze
	assert(g ~= nil, "set after the seek")
	near(g.burst :: number, FAKE_LIFT, "lift cleared")
	-- a seek just before the impact, then on through it: it fires, as a peak
	RoomHaze.write(h, frame(h, IMPACT_AT - 1, true))
	local peak: RoomEvent? = nil
	t = IMPACT_AT - 1 + FRAME
	while t < IMPACT_AT + 1 do
		for _, e in RoomHaze.write(h, frame(h, t)) do
			peak = e
		end
		t += FRAME
	end
	assert(peak ~= nil, "impact fired")
	check(RoomHaze.isPeak(h, peak), "an impact is a peak puff")
	check(not RoomHaze.isPeak(h, puff("x", 0, PUFF_INTENSITY)), "a pulse cloud's is not")
	-- joining at a puff (the first frame of a show is a join) fires nothing
	local j = handle()
	check(#RoomHaze.write(j, frame(j, PUFF_AT)) == 0, "a join fires nothing")
end)

test("two venues step side by side, each bus its own", function()
	local raveB = table.clone(Kit.ClubLife.Rave)
	raveB.Haze = table.clone(H)
	raveB.Haze.Base = H.Base / 2
	local showB = table.clone(Kit.ClubLife.Show)
	showB.Families = { Haze = false }
	local a, busA = handle()
	local b, busB = handle(nil, raveB)
	local c, busC = handle(showB)
	for i = 0, 10 do
		RoomHaze.write(a, frame(a, 5 + i * FRAME))
		RoomHaze.write(b, frame(b, 50 + i * FRAME))
		RoomHaze.write(c, frame(c, 5 + i * FRAME))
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
