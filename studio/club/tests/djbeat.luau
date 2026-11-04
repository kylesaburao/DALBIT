--!strict
-- Offline tests for the DJs' beat-grid siblings (brief 41 item 20): DjPlan.gridFrom, DjPlan.digOn and DjPlan.idleOn
-- (studio/club/client/DjPlan.luau) over a constant tempo, where they plan what DjPlan.dig and DjPlan.idle plan, and over
-- a beat map whose tempo changes mid-track (studio/club/client/Show/BeatMap.luau, the map ClubBeat reads), where every
-- idle slot ends on the map's bar lines. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/djbeat.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...` for KitShim (beside this test), which loads
-- Kit for the real idle pool and DropClear. It prints one line per test and ends with the totals; it exits with an error
-- when a test fails. The animation times and the tempi are the tests' own, chosen so the arithmetic is exact (a beat of
-- a power of two seconds), so a constant-tempo plan matches today's step for step.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local DjPlan = require("../client/DjPlan")
local ClubCues = require("../client/ClubCues")
local BeatMap = require("../client/Show/BeatMap")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-9

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function truthy(v: boolean, what: string)
	if not v then
		error(what, 2)
	end
end

-- the tests' DjGearTimes (djplan.luau's shape)
local TIMES: DjPlan.Times = {
	DjgLoad = { length = 3, loop = false },
	DjgPhonesUp = { length = 2, loop = true, beats = 4 },
	DjgFilter = { length = 2, loop = true, beats = 4 },
	DjgRide = { length = 2, loop = true, beats = 4 },
}
for _, p in { "A", "B" } do
	TIMES["DjgMixCue" .. p] = { length = 1, hit = 0.5, loop = false }
	TIMES["DjgJogFind" .. p] = { length = 2, loop = false }
	TIMES["DjgCue" .. p] = { length = 1, hit = 0.5, loop = false }
	TIMES["DjgPlay" .. p] = { length = 1.5, hit = 0.75, loop = false }
	TIMES["DjgNudge" .. p] = { length = 1, hit = 0.25, loop = false }
end

local CFG: DjPlan.Cfg = {
	stepGap = 0.25,
	phonesHold = 2,
	mixPhrases = 1,
	peakDrop = "DjgDropSlam",
	dropWeights = { DjgDropSlam = 1 },
	idle = Kit.ClubLife.Gear.Idle, -- the real pool
	dropClear = Kit.ClubLife.Gear.DropClear,
	phraseBeats = 32,
	barBeats = 4,
	prepYield = 0.25,
	hypeBeats = 8,
	lateShare = 0.5,
}
local PLAYERS = { "A", "B" }
local BPM = 120 -- a beat of half a second
local BEAT = 60 / BPM
local DOWNBEAT = 2 -- the first downbeat's song seconds
local TRACK, DROP_EVERY, MIX_END = 240, 64, 16
local TRACKS = 40

-- a simulated track: a build and drop every DROP_EVERY seconds from the first downbeat, a peak at the last
local function state(key: string, start: number, hyped: boolean, company: boolean, onAir: string, mixEnd: number?)
	local parts, t = {}, DOWNBEAT
	while t + DROP_EVERY < TRACK - 16 do
		table.insert(parts, string.format("%.2f build", t + DROP_EVERY - 8))
		table.insert(parts, string.format("%.2f drop", t + DROP_EVERY))
		t += DROP_EVERY
	end
	local cues = ClubCues.parse(table.concat(parts, ", ") .. " peak")
	local s: DjPlan.IdleState = {
		trackStart = start,
		nextStart = start + TRACK,
		mixEnd = mixEnd,
		downbeat = DOWNBEAT,
		bpm = BPM,
		key = key,
		cues = cues,
		onAir = onAir,
		players = PLAYERS,
		hyped = hyped,
		company = company,
		times = TIMES,
		cfg = CFG,
	}
	return s
end

-- the constant tempo's grid, as ClubBeat's would give it: beat 0 on the first downbeat
local function constant(start: number): DjPlan.Grid
	return DjPlan.gridFrom(start, function(song: number): number?
		return (song - DOWNBEAT) / BEAT
	end, function(b: number): number?
		return DOWNBEAT + b * BEAT
	end)
end

local function sameStep(a: DjPlan.Step?, b: DjPlan.Step?, what: string)
	if a == nil or b == nil then
		eq(a == nil, b == nil, what .. ": present")
		return
	end
	eq(a.name, b.name, what .. ": name")
	eq(a.start, b.start, what .. ": start")
	eq(a.length, b.length, what .. ": length")
	eq(a.prio, b.prio, what .. ": prio")
	eq(a.entry, b.entry, what .. ": entry")
	eq(a.control, b.control, what .. ": control")
	eq(a.loop, b.loop, what .. ": loop")
end

test("a constant tempo: digOn and idleOn plan what dig and idle plan, every flag", function()
	local compared = 0
	for i = 1, TRACKS do
		for _, hyped in { false, true } do
			for _, company in { false, true } do
				for _, onAir in PLAYERS do
					for _, mixed in { true, false } do
						local mixEnd: number? = if mixed then MIX_END else nil
						local start = 1000 + i * 1000
						local s = state("EclipseTrack" .. i, start, hyped, company, onAir, mixEnd)
						local what = string.format(
							"track %d hyped %s company %s on air %s",
							i,
							tostring(hyped),
							tostring(company),
							onAir
						)
						local grid = constant(start)
						sameStep(DjPlan.digOn(s, grid), DjPlan.dig(s), what .. " dig")
						local today, ours = DjPlan.idle(s), DjPlan.idleOn(s, grid)
						eq(#ours, #today, what .. ": the step count")
						for k, x in today do
							sameStep(ours[k], x, what .. " step " .. k)
						end
						compared += #today
					end
				end
			end
		end
	end
	truthy(compared > 0, "no steps compared")
end)

-- a beat map at BPM until CHANGE song seconds, then at FAST bpm, a knot each beat over the track
local FAST = 128 -- a beat of 0.46875 s, exact
local CHANGE = 100
local function changing(start: number, length: number): (DjPlan.Grid, (number) -> number?)
	local times, t = {}, DOWNBEAT
	while t <= length do
		table.insert(times, t)
		t += if t < CHANGE then BEAT else 60 / FAST
	end
	local made = BeatMap.new(times, 0)
	if not made.ok then
		error("the test's beat map: " .. made.reason)
	end
	local map = made.value
	local function timeOf(b: number): number?
		return BeatMap.timeAt(map, b)
	end
	return DjPlan.gridFrom(start, function(song: number): number?
		return BeatMap.beatAt(map, song)
	end, timeOf),
		timeOf
end

-- whether server time x is a bar line of the map (within EPS)
local function onBar(start: number, timeOf: (number) -> number?, x: number): boolean
	for k = 0, math.ceil(TRACK / (60 / FAST) / CFG.barBeats) do -- the faster tempo's bars bound the count
		local at = timeOf(k * CFG.barBeats)
		if at ~= nil and math.abs(start + at - x) < EPS then
			return true
		end
	end
	return false
end

test("a tempo change: idle slots and the dig land on the map's bar lines, not 60 / bpm's", function()
	local digs, past = 0, 0
	for i = 1, TRACKS do
		local start = 1000 + i * 1000
		local s = state("EclipseTrack" .. i, start, i % 2 == 0, false, "A", MIX_END)
		local grid, timeOf = changing(start, TRACK + 8)
		local steps = DjPlan.idleOn(s, grid)
		local reach = start
		for _, x in steps do
			truthy(x.start <= reach + CFG.stepGap + EPS, "a gap before " .. x.name .. " at " .. x.start)
			reach = math.max(reach, x.start + x.length)
			if x.prio == DjPlan.PRIO.dig then
				digs += 1
				truthy(onBar(start, timeOf, x.start), string.format("the dig at %.4f off the bar lines", x.start))
			elseif x.entry ~= DjPlan.FREE_DECK then
				local e = x.start + x.length
				local cut = e == s.nextStart
				for _, y in steps do
					cut = cut or (y.prio == DjPlan.PRIO.dig and y.start == e)
				end
				truthy(cut or onBar(start, timeOf, e), string.format("%s ends at %.4f off the bar lines", x.name, e))
				if e > start + CHANGE and not cut then
					past += 1
				end
			end
		end
		-- the free deck's prep ends on its last step, so the chain may stop a step's gap short (as idle's does)
		local nextStart = start + TRACK
		truthy(reach >= nextStart - CFG.stepGap - EPS, string.format("covered to %.4f of %.4f", reach, nextStart))
	end
	eq(digs, TRACKS, "a dig on every track")
	truthy(past > 0, "no slot ended after the change")
	-- a bar line after the change at FAST is no bar line at BPM: the grid is what places them
	local _, timeOf = changing(0, TRACK + 8)
	local k = math.ceil(((CHANGE - DOWNBEAT) / BEAT + 3 * CFG.barBeats) / CFG.barBeats)
	local at = timeOf(k * CFG.barBeats) :: number
	truthy(math.abs(((at - DOWNBEAT) / BEAT / CFG.barBeats) % 1) > 0.01, "the test's bar lines coincide")
end)

test("a beat map shorter than the track: the chain still ends at the next start", function()
	local start = 7000
	local s = state("EclipseShort", start, false, false, "B", MIX_END)
	local grid = changing(start, TRACK / 2)
	local steps = DjPlan.idleOn(s, grid)
	local reach = start
	for _, x in steps do
		truthy(x.length > 0, "an empty slot at " .. x.start)
		reach = math.max(reach, x.start + x.length)
	end
	truthy(
		reach >= start + TRACK - CFG.stepGap - EPS,
		"covered to the next start (a free-deck pack may end a gap short)"
	)
end)

test("no grid answer: no dig, and an idle still covering the track", function()
	local start = 8000
	local s = state("EclipseNone", start, false, false, "A", nil)
	local none = DjPlan.gridFrom(start, function(_: number): number?
		return nil
	end, function(_: number): number?
		return nil
	end)
	eq(DjPlan.digOn(s, none) == nil, true, "no dig")
	local steps = DjPlan.idleOn(s, none)
	local last = steps[#steps]
	truthy(
		last ~= nil and last.start + last.length >= start + TRACK - CFG.stepGap - EPS,
		"covered to the next start (a free-deck pack may end a gap short)"
	)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DjBeat test(s) failed: " .. table.concat(failed, "; "))
end
