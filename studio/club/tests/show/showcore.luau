--!strict
-- Offline tests for the show core's entry point (studio/club/client/Show/ShowCore.luau) on the tests' synthetic rig
-- (rig.luau): zero fixtures (A01), an odd count (A02), determinism across evaluation order and of a late join (A04,
-- A11), a backward seek, flash subdivisions at 150 and 200 BPM never above 3 a second, reduce motion that lowers and
-- never raises, BASELINE's light capped by hardMax, every pan and tilt inside its limits with its beam on the pit
-- floor, unreachable targets and missing capabilities reported, the out table reused without growth, and new's
-- explicit failures. Run from the repo root:
--     luau studio/club/tests/show/showcore.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local ShowCore = require("../../client/Show/ShowCore")
local Aim = require("../../client/Show/Aim")
local Vec = require("../../client/Show/Vec")
local Rig = require("./rig")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type SceneId = ShowTypes.SceneId

local SCENE = ShowNames.SceneId
local REASON = ShowNames.Reason
local ALL: { SceneId } = { SCENE.Baseline, SCENE.Orbit, SCENE.Hammer }
local NORMAL: ComfortPolicy = { flashMaxRate = 3, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = 3, reduceMotion = true }
-- the evaluation frame rate the tests step at, and the aim tolerance
local FRAME = 1 / 60
local TOLERANCE = 1e-6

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

local function build(config: ShowConfig): Show
	local made = ShowCore.new(config)
	if not made.ok then
		error("ShowCore.new failed: " .. made.reason, 2)
	end
	return made.value
end

local function duration(config: ShowConfig): number
	return config.analysis.beats[#config.analysis.beats]
end

local function sameIntent(a: FixtureIntent, b: FixtureIntent, what: string)
	eq(a.fixtureId, b.fixtureId, what .. " id")
	eq(a.pan, b.pan, what .. " pan")
	eq(a.tilt, b.tilt, what .. " tilt")
	eq(a.speed, b.speed, what .. " speed")
	eq(a.intensity, b.intensity, what .. " intensity")
	eq(a.valid, b.valid, what .. " valid")
	eq(a.reason, b.reason, what .. " reason")
end

local function snapshot(show: Show, t: number, comfort: ComfortPolicy): { FixtureIntent }
	local out: { FixtureIntent } = {}
	show.evaluate(t, comfort, out)
	return out
end

test("zero fixtures compile and evaluate to nothing (A01)", function()
	local config = Rig.config(ALL)
	config.manifest.fixtures = {}
	local show = build(config)
	local out: { FixtureIntent } = {}
	eq(show.evaluate(30, NORMAL, out), 0, "count")
	eq(#out, 0, "nothing written")
end)

test("an odd count plays every scene (A02)", function()
	local config = Rig.config(ALL)
	table.remove(config.manifest.fixtures, 1)
	local show = build(config)
	local out: { FixtureIntent } = {}
	for t = 0, duration(config), 0.5 do
		eq(show.evaluate(t, NORMAL, out), 11, "count at " .. t)
	end
end)

test("intents agree across evaluation order and across shows (A04)", function()
	local config = Rig.config(ALL)
	local a, b = build(config), build(config)
	local times = { 3, 17.5, 41, 56.25, 70, 99 }
	local forward = {}
	for i, t in times do
		forward[i] = snapshot(a, t, NORMAL)
	end
	for i = #times, 1, -1 do
		local again = snapshot(b, times[i], NORMAL)
		for j, intent in again do
			sameIntent(intent, forward[i][j], "t " .. times[i] .. " fixture " .. j)
		end
	end
end)

test("a late join equals a client that evaluated every frame, and a backward seek agrees (A11)", function()
	local config = Rig.config(ALL)
	local show = build(config)
	local running: { FixtureIntent } = {}
	local target = 52
	local t = 0
	while t < target do
		show.evaluate(t, NORMAL, running)
		t += FRAME
	end
	show.evaluate(target, NORMAL, running)
	local joined = snapshot(build(config), target, NORMAL)
	for i, intent in joined do
		sameIntent(running[i], intent, "late join fixture " .. i)
	end
	show.evaluate(10, NORMAL, running)
	local fresh = snapshot(build(config), 10, NORMAL)
	for i, intent in fresh do
		sameIntent(running[i], intent, "seek back fixture " .. i)
	end
end)

-- HAMMER's onsets per second across the whole rig: a fixture's rise through the floor-peak midpoint
local function flashRate(bpm: number): number
	local config = Rig.config({ SCENE.Hammer })
	config.analysis = Rig.analysis(bpm)
	local show = build(config)
	local mid = (config.hammer.floor + config.hammer.peak) / 2
	local out: { FixtureIntent } = {}
	local wasLit = false
	local onsets = 0
	local span = duration(config)
	local step = 1 / 480
	for i = 0, math.floor(span / step) do
		show.evaluate(i * step, NORMAL, out)
		local lit = false
		for _, intent in out do
			lit = lit or intent.intensity > mid
		end
		if lit and not wasLit then
			onsets += 1
		end
		wasLit = lit
	end
	return onsets / span
end

test("HAMMER never flashes above 3 a second at 150 and 200 BPM (I04)", function()
	for _, bpm in { 150, 200 } do
		local rate = flashRate(bpm)
		assert(rate > 0 and rate <= NORMAL.flashMaxRate, string.format("%d BPM: %.3f a second", bpm, rate))
	end
end)

test("reduce motion lowers speed and intensity and never raises them", function()
	local config = Rig.config(ALL)
	local show = build(config)
	local normal, calm = {}, {}
	for t = 0, duration(config), 0.37 do
		show.evaluate(t, NORMAL, normal)
		show.evaluate(t, CALM, calm)
		for i, intent in normal do
			local c = calm[i]
			assert(c.intensity <= intent.intensity + 1e-12, "intensity at " .. t)
			local s, cs = intent.speed, c.speed
			if s ~= nil and cs ~= nil then
				assert(cs <= s + 1e-12, "speed at " .. t)
			end
		end
	end
end)

test("BASELINE's light is the injected light capped by hardMax", function()
	local config = Rig.config({ SCENE.Baseline })
	local show = build(config)
	local out: { FixtureIntent } = {}
	local capped = false
	for t = 0, 30, 0.25 do
		show.evaluate(t, NORMAL, out)
		for _, intent in out do
			local want = math.min(Rig.baselineSource(intent.fixtureId, t, 0).intensity, Rig.HARD_MAX)
			eq(intent.intensity, want, "intensity at " .. t)
			capped = capped or want == Rig.HARD_MAX
		end
	end
	assert(capped, "the cap applied somewhere")
end)

test("every pan and tilt is inside its limits and its beam lands in a target zone", function()
	local config = Rig.config(ALL)
	local show = build(config)
	local out: { FixtureIntent } = {}
	local fixtures = config.manifest.fixtures
	local zones = config.manifest.zones
	local aimed = 0
	for t = 0, duration(config), 0.29 do
		show.evaluate(t, NORMAL, out)
		for i, intent in out do
			local f = fixtures[i]
			local l = f.limits :: ShowTypes.Limits
			local pan, tilt = intent.pan, intent.tilt
			if pan ~= nil and tilt ~= nil then
				assert(pan >= l.panMin and pan <= l.panMax, "pan in range")
				assert(tilt >= l.tiltMin and tilt <= l.tiltMax, "tilt in range")
				local beam = Aim.toWorld(f.rotation, Aim.direction(pan, tilt))
				local inZone = false
				for _, z in zones do
					local floorY = z.center.y - z.halfExtents.y
					local hit = Vec.add(f.position, Vec.scale(beam, (floorY - f.position.y) / beam.y))
					local inside = math.abs(hit.x - z.center.x) <= z.halfExtents.x + TOLERANCE
						and math.abs(hit.z - z.center.z) <= z.halfExtents.z + TOLERANCE
					inZone = inZone or (beam.y < 0 and inside)
				end
				-- a VIP head mid-blend aims between its two zones
				local blending = config.baselineScan.alternates[f.id] ~= nil
				assert(inZone or blending, string.format("%s at %.2f lands off every zone", f.id, t))
				aimed += 1
			end
		end
	end
	assert(aimed > 0, "something aimed")
end)

test("an unreachable head and a head without Aim are reported, never clamped", function()
	local config = Rig.config(ALL)
	local up = Rig.fixture("up", Rig.RING_OUTER, Rig.OUTER, 60, 0)
	local limits = up.limits :: ShowTypes.Limits
	limits.tiltMin, limits.tiltMax = 0.2, 1
	up.rest = { pan = 0, tilt = 0.5 }
	local blind = Rig.fixture("blind", Rig.RING_OUTER, Rig.OUTER, 120, 0)
	blind.capabilities = { ShowNames.Capability.Intensity }
	blind.limits, blind.rest = nil, nil
	table.insert(config.manifest.fixtures, up)
	table.insert(config.manifest.fixtures, blind)
	local show = build(config)
	local out: { FixtureIntent } = {}
	local n = #config.manifest.fixtures
	for t = 0, duration(config), 1.3 do
		show.evaluate(t, NORMAL, out)
		eq(out[n - 1].pan, nil, "unreachable pan")
		eq(out[n - 1].reason, REASON.Unreachable, "unreachable reason")
		eq(out[n - 1].valid, true, "unreachable stays valid")
		eq(out[n].pan, nil, "blind pan")
		eq(out[n].speed, nil, "blind speed")
		eq(out[n].reason, REASON.MissingCapability, "blind reason")
	end
end)

test("the out table is reused without growth, entries past the count untouched", function()
	local config = Rig.config(ALL)
	local show = build(config)
	local spare: FixtureIntent = { fixtureId = "spare", intensity = 0.5, valid = true }
	local out: { FixtureIntent } = {}
	local n = show.evaluate(0, NORMAL, out)
	out[n + 1] = spare
	local records = table.clone(out)
	for t = 0, duration(config), 0.5 do
		show.evaluate(t, if t % 2 == 0 then NORMAL else CALM, out)
	end
	eq(#out, n + 1, "no growth")
	for i, record in records do
		eq(out[i], record, "record " .. i .. " reused")
	end
	eq(spare.fixtureId, "spare", "spare untouched")
end)

test("a song time that isn't finite is dark and invalid", function()
	local show = build(Rig.config(ALL))
	local out: { FixtureIntent } = {}
	show.evaluate(0 / 0, NORMAL, out)
	for _, intent in out do
		eq(intent.valid, false, "valid")
		eq(intent.intensity, 0, "dark")
		eq(intent.reason, REASON.InvalidInput, "reason")
	end
end)

test("new fails explicitly on a bad schema, a bad clock and bad scene parameters", function()
	local schema = Rig.config(ALL)
	schema.manifest.schemaVersion = ShowNames.SchemaVersion + 1
	local a = ShowCore.new(schema)
	eq(a.ok, false, "schema")
	local clock = Rig.config(ALL)
	clock.analysis.beats = { 0 }
	local b = ShowCore.new(clock)
	eq(b.ok, false, "clock")
	local hammer = Rig.config(ALL)
	hammer.hammer.width = 2 * hammer.hammer.every
	local c = ShowCore.new(hammer)
	eq(c.ok, false, "hammer width")
	if not c.ok then
		eq(c.reason, REASON.InvalidInput, "hammer reason")
	end
	local unused = Rig.config({ SCENE.Baseline })
	unused.hammer.width = 2 * unused.hammer.every
	eq(ShowCore.new(unused).ok, true, "an unused scene's parameters aren't checked")
end)

test("the score is fixed per track and carries its identity (I05, I09)", function()
	local config = Rig.config(ALL)
	local show = build(config)
	eq(show.score.trackKey, Rig.TRACK, "track")
	eq(show.score.venueRevision, config.manifest.revision, "venue revision")
	eq(#show.score.cues, #config.analysis.phrases, "a cue per phrase")
	eq(table.isfrozen(show.score), true, "frozen")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("showcore tests failed: " .. table.concat(failed, ", "))
end
