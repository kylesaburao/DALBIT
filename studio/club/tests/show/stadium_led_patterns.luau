--!strict
-- Offline tests for the stadium's ring LED patterns (studio/club/client/StadiumLedPatterns.luau, brief 57) and their
-- energy step (studio/club/client/StadiumLedSeams.luau), each run's flashes through FlashGuard's per-emitter limit
-- (studio/club/client/Show/FlashGuard.luau, its rules studio/club/tests/show/flashguard.luau), on the real plan's
-- ArchDomains rows (studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau), every track TrackData holds and
-- the values in Kit.StadiumLedPatterns, Kit.LaserEngine.Sections and the stadium's Show.Flash. They check the user's
-- answers: the six patterns' shapes (a chase whose direction alternates ring by ring, a ripple from the innermost ring
-- out and back by radius, odd and even sectors swapping each step, the sectors swept in turn, a unison hold only in a
-- drop stretch's first PatternBars bars and a drop hit's unison flash), each energy step's patterns and speed (a build
-- faster at each build step), patterns changing
-- only on bar lines with no random draw, each run's flashes at most Show.Flash.MaxRate a second over whole tracks at
-- the highest tempo TrackData holds and over a long build and drop at it, at 60 frames a second and on uneven frames,
-- the energy steps EnergyStep's with the bars of each stretch counted, a flat room row (its runs' means within
-- FlatSpread, a path field's same profile on every run among them) told from one whose runs differ, the room-or-patterns
-- decision held for a bar (made again at once when the row or the track changes), and the cap held as frames switch
-- between the patterns and a room row whose runs differ and as a room field
-- crosses FlatSpread every few frames, with at most one switch a bar. Reduce
-- motion, the room's levels and a staff cue taking precedence are the session's (studio/club/tests/stadium_render_leds.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_led_patterns.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local StadiumLedPatterns = require("../../client/StadiumLedPatterns")
local StadiumLedSeams = require("../../client/StadiumLedSeams")
local FlashGuard = require("../../client/Show/FlashGuard")
local BeatMap = require("../../client/Show/BeatMap")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local EnergyStep = require("../../client/Show/Laser/EnergyStep")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local VenueLevel = require("../../client/VenueLevel")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Now = StadiumLedSeams.Now
type Step = StadiumLedSeams.Step
type Pattern = StadiumLedPatterns.Pattern
type Patterns = StadiumLedPatterns.Patterns
type TrackAnalysis = ShowTypes.TrackAnalysis

local V: StadiumLedPatterns.Values = Kit.StadiumLedPatterns
local SECTIONS: SectionMap.Params = Kit.LaserEngine.Sections
local MAX_RATE: number = Kit.ShowVenues.hanmadang.Show.Flash.MaxRate
local LED_SMOOTH: number = Kit.Detail.LED_SMOOTH
local ROWS = SeoulPlan.Production.ArchDomains
local PREFIX = SeoulPlan.Production.Names.Zone.SectorPrefix
local STEP = StadiumLedSeams.Step
local PATTERN = StadiumLedPatterns.Pattern
local TOL = 1e-9
-- a frame long enough that the flash limit never holds a step: the patterns' shapes alone
local LONG_DT = 1
-- the frame rates the cap is checked at: 60 a second, and uneven frames between 1/90 and 1/24 of a second
local FRAME_60 = 1 / 60
local UNEVEN: { number } = { 1 / 24, 1 / 90, 1 / 45, 1 / 30, 1 / 75 }
-- the synthetic build and drop's length, seconds each
local LONG_STRETCH = 60
-- a mid-step offset, in steps, so a sampled beat sits well inside a pattern step
local MID = 0.5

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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local warnings: { string } = {}
local function record(message: string)
	table.insert(warnings, message)
end

-- fresh patterns over the plan, each run's flashes through an emitter limit at the venue's cap
local function newPatterns(): Patterns
	local emitters = FlashGuard.emitters()
	return StadiumLedPatterns.new({
		rows = ROWS,
		sectorPrefix = PREFIX,
		values = V,
		maxRate = MAX_RATE,
		allowFlash = function(key: string, t: number): boolean
			return FlashGuard.emitter(emitters, key, t, MAX_RATE)
		end,
		warn = record,
	})
end

local function nowOf(step: Step, beat: number, stepBar: number, buildStep: number?, bps: number?): Now
	return {
		beat = beat,
		bps = if bps ~= nil then bps else 2,
		step = step,
		buildStep = if buildStep ~= nil then buildStep else 1,
		stepBar = stepBar,
		bar = math.floor(beat / SECTIONS.BarBeats),
		inBars = true,
	}
end

-- the first stretch bar at which the step plays the pattern
local function barFor(p: Patterns, step: Step, pattern: Pattern): number
	for bar = 0, 64 do
		if StadiumLedPatterns.patternOf(p, nowOf(step, 0, bar)) == pattern then
			return bar
		end
	end
	error(`no bar of {step} plays {pattern}`)
end

-- each run's brightest level this frame, by id
local function topOf(out: { [string]: { number } }, id: string): number
	local top = -math.huge
	for _, level in out[id] do
		top = math.max(top, level)
	end
	return top
end

-- the place round its ring of a ring's brightest sample
local function headOf(p: Patterns, out: { [string]: { number } }, ring: number): number
	local best, at = -math.huge, 0
	for _, run in p.runs do
		if run.ring == ring then
			for i, level in out[run.id] do
				if level > best then
					best, at = level, run.at[i]
				end
			end
		end
	end
	return at
end

-- the signed shortest turn from a to b, in (-0.5, 0.5]
local function turnFrom(a: number, b: number): number
	local d = (b - a) % 1
	return if d > 0.5 then d - 1 else d
end

-- the set of rings (or sectors) whose runs are lit at level, every other run at Low; nil when a run is neither
local function litSet(
	p: Patterns,
	out: { [string]: { number } },
	level: number,
	byRing: boolean
): { [number]: boolean }?
	local set: { [number]: boolean } = {}
	for _, run in p.runs do
		local key = if byRing then run.ring else run.sector
		for _, l in out[run.id] do
			if math.abs(l - level) < TOL then
				set[key] = true
			elseif math.abs(l - V.Low) >= TOL then
				return nil
			end
		end
	end
	return set
end

local function onlyMember(set: { [number]: boolean }?): number?
	if set == nil then
		return nil
	end
	local one: number? = nil
	for k in set do
		if one ~= nil then
			return nil
		end
		one = k
	end
	return one
end

test("the plan's runs: each ring sector's run, its ring the rank of its radius", function()
	local p = newPatterns()
	local radii: { [number]: boolean }, rings, sectors, sectorRows = {}, 0, 0, 0
	for _, row in ROWS do
		if string.sub(row.group, 1, #PREFIX) ~= PREFIX then
			continue
		end
		sectorRows += 1
		if not radii[row.radius] then
			radii[row.radius] = true
			rings += 1
		end
		sectors = math.max(sectors, tonumber(string.sub(row.group, #PREFIX + 1)) :: number)
	end
	check(
		#p.runs == sectorRows and #warnings == 0,
		`every sector row is a run ({#p.runs} of {sectorRows}), none warned`
	)
	check(p.rings == rings and p.sectors == sectors, `{p.rings} rings, {p.sectors} sectors`)
	local byId: { [string]: number } = {}
	for _, row in ROWS do
		byId[row.id] = row.radius
	end
	for _, a in p.runs do
		for _, b in p.runs do
			check((byId[a.id] < byId[b.id]) == (a.ring < b.ring), `ring order by radius: {a.id}, {b.id}`)
		end
	end
	for s = 1, sectors do
		local count = 0
		for _, run in p.runs do
			count += if run.sector == s then 1 else 0
		end
		check(count == rings, `sector {s} holds one run a ring ({count})`)
	end
end)

-- the plan's rows and extra copies of its first row under other ids and groups
local function rowsWith(extra: { { id: string, group: string } }): { StadiumLedPatterns.Row }
	local rows: { StadiumLedPatterns.Row } = table.clone(ROWS)
	for _, e in extra do
		local row = table.clone(ROWS[1])
		row.id, row.group = e.id, e.group
		table.insert(rows, row)
	end
	return rows
end

test(
	"rows outside the sectors are passed over unwarned; a sector row with no valid number is left out, warned",
	function()
		local said: { string } = {}
		local function patternsOver(rows: { StadiumLedPatterns.Row }): Patterns
			table.clear(said)
			return StadiumLedPatterns.new({
				rows = rows,
				sectorPrefix = PREFIX,
				values = V,
				maxRate = MAX_RATE,
				allowFlash = function(): boolean
					return true
				end,
				warn = function(message: string)
					table.insert(said, message)
				end,
			})
		end
		local plain = #patternsOver(ROWS).runs
		local forks = patternsOver(rowsWith({
			{ id = "test.fork_line.001", group = "test.fork" },
			{ id = "test.fork_line.002", group = "test.fork" },
		}))
		check(#forks.runs == plain and #said == 0, `fork lines: {#forks.runs} runs of {plain}, {#said} warnings`)
		local bad = patternsOver(rowsWith({
			{ id = "test.bad.001", group = PREFIX .. "x" },
			{ id = "test.bad.002", group = PREFIX .. "0" },
		}))
		check(#bad.runs == plain, `bad sector numbers are left out ({#bad.runs} of {plain})`)
		check(#said == 1 and string.find(said[1], "2", 1, true) ~= nil, `warned once for both ({#said})`)
	end
)

test("the chase laps each ring, odd rings clockwise and even ones the other way", function()
	local p = newPatterns()
	local bar = barFor(p, STEP.Groove, PATTERN.Chase)
	local before = table.create(p.rings, 0)
	local out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, 0, bar), LONG_DT, 0)
	for ring = 1, p.rings do
		before[ring] = headOf(p, out, ring)
	end
	-- an eighth of a lap on
	out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, V.ChaseSteps / 8, bar), LONG_DT, 0)
	for ring = 1, p.rings do
		local moved = turnFrom(before[ring], headOf(p, out, ring))
		local want = if ring % 2 == 1 then 1 else -1
		check(moved * want > 0 and math.abs(moved) < 0.25, `ring {ring} moves {moved} of a turn`)
	end
end)

test("the ripple lights the innermost ring, then outward in turn by radius, and back, dim when calm", function()
	local p = newPatterns()
	local bar = barFor(p, STEP.Calm, PATTERN.Ripple)
	local period = 2 * (p.rings - 1)
	for k = 0, 2 * period - 1 do
		local beat = (k + MID) * V.StepBeats.Calm
		local out = StadiumLedPatterns.frame(p, nowOf(STEP.Calm, beat, bar), LONG_DT, 0)
		local m = k % period
		local want = if m < p.rings then m + 1 else 2 * p.rings - 1 - m
		local lit = onlyMember(litSet(p, out, V.CalmPeak, true))
		check(lit == want, `step {k}: ring {tostring(lit)} lit, want {want}`)
	end
end)

test("alternating segments: the even sectors, then the odd ones, swapping each beat in the groove", function()
	local p = newPatterns()
	local bar = barFor(p, STEP.Groove, PATTERN.Alternate)
	for k = 0, 7 do
		local out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, (k + MID) * V.StepBeats.Groove, bar), LONG_DT, 0)
		local set = litSet(p, out, V.Peak, false)
		check(set ~= nil, `step {k}: every run lit or unlit`)
		local lit: { [number]: boolean } = if set ~= nil then set else {}
		for s = 1, p.sectors do
			check((lit[s] == true) == (s % 2 == k % 2), `step {k}: sector {s}`)
		end
	end
end)

test("the sector sweep lights the six sectors in turn round the bowl, one a beat", function()
	local p = newPatterns()
	local bar = barFor(p, STEP.Groove, PATTERN.Sweep)
	for k = 0, 2 * p.sectors - 1 do
		local out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, (k + MID) * V.StepBeats.Groove, bar), LONG_DT, 0)
		local lit = onlyMember(litSet(p, out, V.Peak, false))
		check(lit == k % p.sectors + 1, `step {k}: sector {tostring(lit)}`)
	end
end)

test("the drop opens on a unison hold, and a drop hit flashes every run together to the peak", function()
	local p = newPatterns()
	for bar = 0, V.PatternBars - 1 do
		check(StadiumLedPatterns.patternOf(p, nowOf(STEP.Drop, 0, bar)) == PATTERN.Hold, `drop bar {bar} holds`)
	end
	local out = StadiumLedPatterns.frame(p, nowOf(STEP.Drop, 0.25, 0), LONG_DT, 0)
	for _, run in p.runs do
		for _, l in out[run.id] do
			check(math.abs(l - V.Hold) < TOL, `{run.id} holds at Hold ({l})`)
		end
	end
	out = StadiumLedPatterns.frame(p, nowOf(STEP.Drop, 0.5, 0), LONG_DT, 1)
	local flashed = StadiumLedPatterns.flashed(p)
	for _, run in p.runs do
		check(flashed[run.id], `{run.id} flashes on the hit`)
		for _, l in out[run.id] do
			check(math.abs(l - V.Peak) < TOL, `{run.id} at the peak on the hit ({l})`)
		end
	end
	-- outside a drop a hit lifts nothing: the beat's unison is the drop's accent alone
	local bar = barFor(p, STEP.Groove, PATTERN.Alternate)
	out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, MID, bar), LONG_DT, 1)
	check(litSet(p, out, V.Peak, false) ~= nil, "the groove's alternation stands through a hit")
end)

test("past its first PatternBars bars a drop cycles alternate, sweep and chase and never holds again", function()
	local p = newPatterns()
	local order: { Pattern } = { PATTERN.Alternate, PATTERN.Sweep, PATTERN.Chase }
	check(StadiumLedPatterns.Opens[STEP.Drop] == PATTERN.Hold, "the drop opens on the hold")
	for bar = V.PatternBars, 64 do
		local pattern = StadiumLedPatterns.patternOf(p, nowOf(STEP.Drop, 0, bar))
		local want = order[math.floor((bar - V.PatternBars) / V.PatternBars) % #order + 1]
		check(pattern == want, `drop bar {bar}: {pattern}, want {want}`)
	end
	for _, step in { STEP.Calm, STEP.Groove, STEP.Build } do
		check(StadiumLedPatterns.Opens[step] == nil, `{step} has no opener`)
		for bar = 0, 64 do
			check(StadiumLedPatterns.patternOf(p, nowOf(step, 0, bar)) ~= PATTERN.Hold, `{step} bar {bar} never holds`)
		end
	end
end)

-- odd and even swaps in one beat of a build at a build step and tempo
local function swapsABeat(buildStep: number, bps: number): number
	local p = newPatterns()
	local bar = barFor(p, STEP.Build, PATTERN.Alternate)
	-- one beat sampled from just past a beat line to just past the next, so each step line inside it is crossed once
	local samples, swaps, last = 960, 0, nil
	local from = 8 + MID / samples
	for i = 0, samples do
		local beat = from + i / samples
		local out = StadiumLedPatterns.frame(p, nowOf(STEP.Build, beat, bar, buildStep, bps), LONG_DT, 0)
		local even = topOf(out, p.runs[1].id) > V.Low
		if last ~= nil and even ~= last then
			swaps += 1
		end
		last = even
	end
	return swaps
end

test("a build goes faster at each build step, held within the flash cap", function()
	-- at a beat a second the cap leaves room for the folds
	local slow = 1
	for buildStep = 1, 3 do
		local want = V.BuildFold ^ (buildStep - 1) / V.StepBeats.Build
		local got = swapsABeat(buildStep, slow)
		check(got == want, `build step {buildStep}: {got} swaps a beat, want {want}`)
	end
	-- at a fast tempo a high step is held to at most MaxRate steps a second
	local fast = 3
	local got = swapsABeat(8, fast)
	check(got * fast <= MAX_RATE and got >= 1, `a high build step at {fast} beats a second: {got} swaps a beat`)
end)

test("the groove steps on the beat and calm slower", function()
	check(V.StepBeats.Groove == 1, "the groove's step is a beat")
	check(V.StepBeats.Calm > V.StepBeats.Groove and V.CalmPeak < V.Peak, "calm is slower and dimmer")
	check(V.StepBeats.Drop <= V.StepBeats.Groove, "a drop is at least as fast as the groove")
end)

-- the highest tempo TrackData holds, its key and beats a second
local function fastest(): (string, number)
	local key, top = "", 0
	for k, analysis in TrackData do
		local bpm = BeatMap.meanBpm(analysis)
		if bpm ~= nil and bpm > top then
			key, top = k, bpm
		end
	end
	return key, top / 60
end

-- each run's flash times, by the module's own definition, over a run of frames: frames(i) -> (now, dt, hit) until nil
type Counter = { prev: { [string]: { number } }, times: { [string]: { number } }, clock: number }
local function newCounter(p: Patterns): Counter
	local c: Counter = { prev = {}, times = {}, clock = 0 }
	for _, run in p.runs do
		c.prev[run.id] = table.create(#run.levels, V.Low)
		c.times[run.id] = {}
	end
	return c
end
local function count(c: Counter, out: { [string]: { number } }, dt: number)
	c.clock += dt
	for id, levels in out do
		local prev, rose = c.prev[id], false
		for i, l in levels do
			rose = rose or (prev[i] <= V.FlashFrom and l >= V.FlashRise)
			prev[i] = l
		end
		if rose then
			table.insert(c.times[id], c.clock)
		end
	end
end
-- the most flashes any run makes in a second (any window (t - 1, t]), and the total
local function busiest(c: Counter): (number, number)
	local most, total = 0, 0
	for _, times in c.times do
		total += #times
		local from = 1
		for i, t in times do
			while times[from] <= t - 1 do
				from += 1
			end
			most = math.max(most, i - from + 1)
		end
	end
	return most, total
end

-- the strips' hit source (VenueLevel.hit) the session hands the patterns: unlimited, so each run's own limit
-- (allowFlash) is the one on its flash, as in RigStadium. No strip asks here (no keys), so the limiter is never called
local function sourceHit(): VenueLevel.Hit
	return VenueLevel.newHit({}, function(): boolean
		return false
	end)
end

-- the frame lengths: 60 a second, or the uneven cycle
local function dtAt(i: number, uneven: boolean): number
	return if uneven then UNEVEN[i % #UNEVEN + 1] else FRAME_60
end

-- a whole track through the seams and the patterns, each frame's levels and pattern handed to visit
local function playTrack(
	key: string,
	uneven: boolean,
	visit: (now: Now, out: { [string]: { number } }, dt: number, p: Patterns) -> ()
)
	local steps = StadiumLedSeams.steps(TrackData, SECTIONS, function() end)
	local p = newPatterns()
	local hits = sourceHit()
	local duration = TrackData[key].duration
	local t, i = 0, 0
	while t < duration do
		local dt = dtAt(i, uneven)
		t += dt
		i += 1
		local now = StadiumLedSeams.stepAt(steps, key, t)
		assert(now ~= nil, "a logged track has a step at every time")
		local hit = VenueLevel.hit(hits, false, false, math.floor(now.beat), dt, LED_SMOOTH) :: number
		visit(now, StadiumLedPatterns.frame(p, now, dt, hit), dt, p)
	end
end

test(
	"on the fastest track every run flashes at most MaxRate a second, at 60 frames a second and on uneven ones",
	function()
		local key, bps = fastest()
		check(bps > 0, "TrackData has a tempo")
		for _, uneven in { false, true } do
			local c: Counter? = nil
			playTrack(key, uneven, function(_: Now, out: { [string]: { number } }, dt: number, p: Patterns)
				if c == nil then
					c = newCounter(p)
				end
				count(c :: Counter, out, dt)
			end)
			local most, total = busiest(c :: Counter)
			print(`      {key} at {bps * 60} BPM, uneven {uneven}: {total} flashes, at most {most} a run a second`)
			check(total > 0 and most <= MAX_RATE, `at most {MAX_RATE} a second ({most})`)
		end
	end
)

test("a long build and drop at the fastest tempo keep every run within MaxRate a second", function()
	local _, bps = fastest()
	local barBeats = SECTIONS.BarBeats
	for _, uneven in { false, true } do
		local p = newPatterns()
		local c = newCounter(p)
		local hits = sourceHit()
		local t, i = 0, 0
		while t < 2 * LONG_STRETCH do
			local dt = dtAt(i, uneven)
			t += dt
			i += 1
			local beat = t * bps
			local bar = math.floor(beat / barBeats)
			local building = t < LONG_STRETCH
			local now = if building
				then nowOf(STEP.Build, beat, bar, 1 + math.floor(bar / SECTIONS.BuildStepBars), bps)
				else nowOf(STEP.Drop, beat, bar, 1, bps)
			local hit = VenueLevel.hit(hits, false, false, math.floor(beat), dt, LED_SMOOTH) :: number
			count(c, StadiumLedPatterns.frame(p, now, dt, hit), dt)
		end
		local most, total = busiest(c)
		check(total > 0 and most <= MAX_RATE, `uneven {uneven}: at most {MAX_RATE} a second ({most} of {total})`)
	end
end)

-- a room's levels on every run by id: each sample at level
local function roomOf(p: Patterns, level: number): { [string]: { number } }
	local led: { [string]: { number } } = {}
	for _, run in p.runs do
		led[run.id] = table.create(#run.levels, level)
	end
	return led
end

-- a room's levels whose runs differ: the odd runs (in the plan's order) at level, the even ones at Low
local function acrossRuns(p: Patterns, level: number): { [string]: { number } }
	local led: { [string]: { number } } = {}
	for i, run in p.runs do
		led[run.id] = table.create(#run.levels, if i % 2 == 1 then level else V.Low)
	end
	return led
end

-- a path field's levels: one profile along every run, from Low at its first sample to Peak at its last (ArchLooks.lobeAt
-- reads each run's own along, so every run paints alike)
local function pathField(p: Patterns): { [string]: { number } }
	local led: { [string]: { number } } = {}
	for _, run in p.runs do
		local n = #run.levels
		local list = table.create(n, V.Low)
		for i = 1, n do
			list[i] = if n > 1 then V.Low + (V.Peak - V.Low) * (i - 1) / (n - 1) else V.Peak
		end
		led[run.id] = list
	end
	return led
end

-- a run's mean over led
local function meanOf(led: { [string]: { number } }, id: string): number
	local sum = 0
	for _, l in led[id] do
		sum += l
	end
	return sum / #led[id]
end

test("a room row is flat when its runs' means agree within FlatSpread, and not when they differ", function()
	local p = newPatterns()
	check(V.FlatSpread > 0 and V.FlatSpread < V.FlashFrom - V.Low, "FlatSpread is under a flash's rest")
	check(StadiumLedPatterns.flat(p, roomOf(p, V.Low)), "every run dark is flat")
	check(StadiumLedPatterns.flat(p, roomOf(p, V.Peak)), "every run at one level is flat")
	check(StadiumLedPatterns.flat(p, pathField(p)), "one profile along every run is flat")
	check(not StadiumLedPatterns.flat(p, acrossRuns(p, V.Peak)), "runs at different levels are not flat")
	local near = roomOf(p, V.Hold)
	local first, last = p.runs[1].id, p.runs[#p.runs].id
	for i in near[first] do
		near[first][i] = V.Hold + V.FlatSpread / 2
	end
	check(StadiumLedPatterns.flat(p, near), "a run within FlatSpread of the rest keeps the row flat")
	for i in near[last] do
		near[last][i] = V.Hold - V.FlatSpread
	end
	check(not StadiumLedPatterns.flat(p, near), "runs whose means lie further apart than FlatSpread are not flat")
	local other = roomOf(p, V.Hold)
	other.wall = { V.Low, V.Peak }
	check(StadiumLedPatterns.flat(p, other), "levels of walls that aren't ring runs don't count")
	check(not StadiumLedPatterns.flat(p, { wall = { V.Low } }), "a room holding none of the runs is not flat")
end)

test("a path field's row leaves the runs to the patterns, and runs whose means differ win", function()
	local p = newPatterns()
	local field = pathField(p)
	local lo, hi = math.huge, -math.huge
	for _, levels in field do
		for _, l in levels do
			lo, hi = math.min(lo, l), math.max(hi, l)
		end
	end
	check(hi - lo > V.FlatSpread, `the field varies along a run by more than FlatSpread ({hi - lo})`)
	local bar = barFor(p, STEP.Groove, PATTERN.Alternate)
	local now = nowOf(STEP.Groove, MID, bar)
	check(not StadiumLedPatterns.roomWins(p, field, "a", now), "the path field: the patterns")
	local out = StadiumLedPatterns.frame(p, now, LONG_DT, 0)
	check(litSet(p, out, V.Peak, false) ~= nil, "the runs show the alternation, not the field in unison")
	local differ = pathField(p)
	local id = p.runs[1].id
	for i in differ[id] do
		differ[id][i] = V.Low
	end
	check(meanOf(field, id) - meanOf(differ, id) > V.FlatSpread, "one run's mean moved by more than FlatSpread")
	check(StadiumLedPatterns.roomWins(p, differ, "b", now), "runs whose means differ: the room")
end)

test("switching between the patterns and a differing room row keeps every run within MaxRate", function()
	local key, bps = fastest()
	check(bps > 0, "TrackData has a tempo")
	-- frames on each side before a switch, in turn: every frame, then longer stretches
	local SPANS: { number } = { 1, 2, 3, 5, 8, 13 }
	for _, uneven in { false, true } do
		local steps = StadiumLedSeams.steps(TrackData, SECTIONS, function() end)
		local p = newPatterns()
		local c = newCounter(p)
		local hits = sourceHit()
		-- the room's levels sit at FlashFrom, so only the patterns' rises count: the room's own flashes are its strobe guard's
		local flatRoom, differRoom = roomOf(p, V.FlashFrom), acrossRuns(p, V.FlashFrom)
		local duration = TrackData[key].duration
		local t, i, spanAt, left, flat, switches = 0, 0, 1, SPANS[1], true, 0
		while t < duration do
			local dt = dtAt(i, uneven)
			t += dt
			i += 1
			left -= 1
			if left <= 0 then
				flat, switches = not flat, switches + 1
				spanAt = spanAt % #SPANS + 1
				left = SPANS[spanAt]
			end
			local now = StadiumLedSeams.stepAt(steps, key, t)
			assert(now ~= nil, "a logged track has a step at every time")
			local hit = VenueLevel.hit(hits, false, false, math.floor(now.beat), dt, LED_SMOOTH) :: number
			local room = if flat then flatRoom else differRoom
			if StadiumLedPatterns.flat(p, room) then
				count(c, StadiumLedPatterns.frame(p, now, dt, hit), dt)
			else
				StadiumLedPatterns.idle(p, dt)
				count(c, room, dt)
			end
		end
		local most, total = busiest(c)
		print(`      {key}, uneven {uneven}: {switches} switches, {total} flashes, at most {most} a run a second`)
		check(switches > 0 and total > 0 and most <= MAX_RATE, `at most {MAX_RATE} a second ({most})`)
	end
end)

test(
	"the room-or-patterns decision holds for a bar, and is made again at once when the row or the track changes",
	function()
		local p = newPatterns()
		local flatRoom, differRoom = roomOf(p, V.FlashFrom), acrossRuns(p, V.FlashFrom)
		local barBeats = SECTIONS.BarBeats
		local first, second = nowOf(STEP.Groove, MID, 0), nowOf(STEP.Groove, barBeats + MID, 1)
		check(not StadiumLedPatterns.roomWins(p, flatRoom, "a", first), "a flat row at the bar's start: the patterns")
		check(
			not StadiumLedPatterns.roomWins(p, differRoom, "a", first),
			"a row whose runs differ later in the bar: still the patterns"
		)
		check(
			StadiumLedPatterns.roomWins(p, differRoom, "a", second),
			"the next bar's first frame decides again: the room"
		)
		check(StadiumLedPatterns.roomWins(p, flatRoom, "a", second), "a flat row later in that bar: still the room")
		check(not StadiumLedPatterns.roomWins(p, nil, "a", second), "the row going: the patterns at once")
		check(
			StadiumLedPatterns.roomWins(p, differRoom, "a", second),
			"a row whose runs differ appearing mid bar: the room at once"
		)
		check(not StadiumLedPatterns.roomWins(p, flatRoom, "b", second), "a new track decides at once: the patterns")
		check(StadiumLedPatterns.roomWins(p, differRoom, "b", nil), "with no step it decides every frame")
		check(not StadiumLedPatterns.roomWins(p, flatRoom, "b", nil), "with no step it decides every frame again")
		local outro = table.clone(second)
		outro.inBars = false
		check(StadiumLedPatterns.roomWins(p, differRoom, "b", outro), "leaving the section map's bars decides again")
	end
)

test("a room field crossing FlatSpread every few frames switches at most once a bar, within MaxRate", function()
	local key, bps = fastest()
	check(bps > 0, "TrackData has a tempo")
	-- frames each side of a crossing, in turn
	local SPANS: { number } = { 1, 2, 3, 4, 5 }
	for _, uneven in { false, true } do
		local steps = StadiumLedSeams.steps(TrackData, SECTIONS, function() end)
		local p = newPatterns()
		local c = newCounter(p)
		local hits = sourceHit()
		-- the room's levels sit at FlashFrom, so only the patterns' rises count: the room's own flashes are its strobe
		-- guard's. The crossing side has one run twice FlatSpread above the rest
		local under, over = roomOf(p, V.FlashFrom), roomOf(p, V.FlashFrom)
		for i in over[p.runs[1].id] do
			over[p.runs[1].id][i] = V.FlashFrom + 2 * V.FlatSpread
		end
		local duration = TrackData[key].duration
		local t, i, spanAt, left, flat = 0, 0, 1, SPANS[1], true
		local lastWins: boolean? = nil
		local barKey, inBars, switchesInBar, crossings, switches, most = -1, false, 0, 0, 0, 0
		while t < duration do
			local dt = dtAt(i, uneven)
			t += dt
			i += 1
			left -= 1
			if left <= 0 then
				flat, crossings = not flat, crossings + 1
				spanAt = spanAt % #SPANS + 1
				left = SPANS[spanAt]
			end
			local now = StadiumLedSeams.stepAt(steps, key, t)
			assert(now ~= nil, "a logged track has a step at every time")
			if now.bar ~= barKey or now.inBars ~= inBars then
				barKey, inBars, switchesInBar = now.bar, now.inBars, 0
			end
			local hit = VenueLevel.hit(hits, false, false, math.floor(now.beat), dt, LED_SMOOTH) :: number
			local room = if flat then under else over
			local wins = StadiumLedPatterns.roomWins(p, room, key, now)
			if lastWins ~= nil and wins ~= lastWins then
				switches += 1
				switchesInBar += 1
				most = math.max(most, switchesInBar)
			end
			lastWins = wins
			if wins then
				StadiumLedPatterns.idle(p, dt)
				count(c, room, dt)
			else
				count(c, StadiumLedPatterns.frame(p, now, dt, hit), dt)
			end
		end
		local busiestRun, total = busiest(c)
		print(
			`      {key}, uneven {uneven}: {crossings} crossings, {switches} switches (at most {most} a bar), {total} flashes, at most {busiestRun} a run a second`
		)
		check(crossings > switches and switches > 0, "the field crosses far more often than the runs switch")
		check(most <= 1, `at most one switch a bar ({most})`)
		check(total > 0 and busiestRun <= MAX_RATE, `at most {MAX_RATE} a second ({busiestRun})`)
	end
end)

test("patterns change only on bar lines, and a track plays the same every time", function()
	local key = fastest()
	local map = SectionMap.compile(TrackData[key], SECTIONS)
	assert(map.ok, "the fastest track's section map")
	local seen: { [Step]: boolean } = {}
	local lastPattern: Pattern? = nil
	local lastBar: number? = nil
	local sums: { number } = {}
	playTrack(key, false, function(now: Now, out: { [string]: { number } }, _: number, p: Patterns)
		local pattern: Pattern = StadiumLedPatterns.patternOf(p, now)
		local barOf = SectionMap.barAt(map.value, now.beat)
		local bar = if barOf ~= nil then barOf.index else 0
		if lastPattern ~= nil and pattern ~= lastPattern then
			check(bar ~= lastBar, `a pattern changes at beat {now.beat} inside bar {bar}`)
		end
		seen[now.step] = true
		lastPattern, lastBar = pattern, bar
		local sum = 0
		for _, levels in out do
			for _, l in levels do
				sum += l
			end
		end
		table.insert(sums, sum)
	end)
	check(seen[STEP.Groove] == true and seen[STEP.Drop] == true, "the track plays a groove and a drop")
	local again = 0
	playTrack(key, false, function(_: Now, out: { [string]: { number } }, _: number, _: Patterns)
		again += 1
		local sum = 0
		for _, levels in out do
			for _, l in levels do
				sum += l
			end
		end
		check(sum == sums[again], `frame {again} plays the same`)
	end)
end)

test("the steps are EnergyStep's (a build's step at least 1), each stretch's bars counted from 0", function()
	local steps = StadiumLedSeams.steps(TrackData, SECTIONS, function() end)
	for key, analysis in TrackData do
		local energy = EnergyStep.compile(analysis, SECTIONS)
		local beats = BeatMap.fromAnalysis(analysis)
		if energy.ok and beats.ok then
			local bars = energy.value.map.bars
			for i, bar in bars do
				local mid = BeatMap.timeAt(beats.value, (bar.startBeat + bar.endBeat) / 2) :: number
				local now = StadiumLedSeams.stepAt(steps, key, mid) :: Now
				local moment = energy.value.moments[i]
				check(now.step == moment.step, `{key} bar {i}: EnergyStep's step`)
				check(now.buildStep == math.max(moment.buildStep, 1), `{key} bar {i}: the build step`)
				local fresh = i == 1 or moment.step ~= energy.value.moments[i - 1].step or bar.dropStart
				check(not fresh or now.stepBar == 0, `{key} bar {i}: a new stretch starts at 0`)
				check(now.stepBar >= 0 and now.stepBar == math.floor(now.stepBar), `{key} bar {i}: stretch bar`)
			end
		end
	end
end)

test("a track with no analysis gives no step, warned once; no track gives none", function()
	local said: { string } = {}
	local steps = StadiumLedSeams.steps(TrackData, SECTIONS, function(reason: string, detail: string?)
		table.insert(said, reason .. (if detail ~= nil then detail else ""))
	end)
	check(StadiumLedSeams.stepAt(steps, nil, 10) == nil, "no track: no step")
	check(StadiumLedSeams.stepAt(steps, "NoSuchTrack", 10) == nil, "an unknown track: no step")
	check(StadiumLedSeams.stepAt(steps, "NoSuchTrack", 20) == nil and #said == 1, `warned once ({#said})`)
end)

test("a refused flash holds the run's rising samples, and after idle the next frame counts from Low", function()
	local refuse = false
	local p = StadiumLedPatterns.new({
		rows = ROWS,
		sectorPrefix = PREFIX,
		values = V,
		maxRate = MAX_RATE,
		allowFlash = function(): boolean
			return not refuse
		end,
		warn = record,
	})
	local bar = barFor(p, STEP.Groove, PATTERN.Alternate)
	StadiumLedPatterns.frame(p, nowOf(STEP.Groove, MID, bar), LONG_DT, 0)
	refuse = true
	local out = StadiumLedPatterns.frame(p, nowOf(STEP.Groove, 1 + MID, bar), LONG_DT, 0)
	for _, run in p.runs do
		check(topOf(out, run.id) <= V.FlashFrom or run.sector % 2 == 0, `{run.id}: refused, the odd sectors stay down`)
		check(not StadiumLedPatterns.flashed(p)[run.id], `{run.id}: no flash`)
	end
	StadiumLedPatterns.idle(p, LONG_DT)
	refuse = false
	StadiumLedPatterns.frame(p, nowOf(STEP.Groove, MID, bar), LONG_DT, 0)
	local any = false
	for _, run in p.runs do
		any = any or StadiumLedPatterns.flashed(p)[run.id]
	end
	check(any, "after idle a lit run counts as a flash")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_led_patterns: " .. table.concat(failed, ", "))
end
