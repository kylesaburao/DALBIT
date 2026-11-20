--!strict
-- Offline tests for the laser engine's chase shapes (studio/club/client/Show/Laser/LaserChaseShapes.luau and its parts
-- LaserChaseRuns, LaserChaseFalls and LaserChaseCommon; brief 76 items 3, 12, 14 and 15) on the shape fixture's venues,
-- the stadium's today and ECLIPSE's built, one case a venue for the 5 s test budget
-- (studio/club/tests/show/fixtures/lasershapes.luau, Shapes.sampled), each layout with
-- the lasers' places round the room its own (syncPlace, LaserFieldLayout's), as the engine draws them.
-- Each check names the failure it catches:
--   - a shape not listed ready or one beam, or claimed outside the room level and the chase family;
--   - a lit beam that is non-finite, breaks the clearance (LaserHeadroom's rule, and sampled along it), stands behind
--     its laser, or a laser lighting more than one beam (item 12: the caps hold through the plan's thinning, at one
--     beam per laser); a frame drawn differently twice;
--   - the fired order: the room chase's single beam round the room then its doubled pair back; call and response's
--     left half, right half, then everyone; stack-up's lasers joining round the room each beat and the whole room
--     lit before the build's last beat; the zig-zag's one beam left and right in turn outward from the stage; the
--     waterfall's beams top to bottom in turn round the room; the starfield's one fixed order, every star rising and
--     fading softly (Beam.level under its peak at both ends of its glow, never a hard flash);
--   - timing: the lit set changes only on its shape's step grid from the shape's first bar;
--   - a frame lighting nothing (LaserFrame would draw a fallback);
--   - two on-edges of one laser closer than one emitter's flash gap (1 / Kit.ClubLife.Show.Flash.MaxRate s) at the
--     fastest club tempo (Kit.ClubLife.B2B.TempoRange's top) and the fastest steps (a build's last turn, the fast
--     chase step), on every member list: all lasers, thinned to the venue's cap, one to four lasers;
--   - a laser's lit step shorter than the flash floor the engine gives at the club's slowest and its fastest tempo
--     tempo (brief 76 item 24: LaserFire.floors on Kit.LaserEngine.Engine.Fire; the room chase doubles its step to hold
--     it, every other shape's step holds it already);
--   - lit beams over the venue's cap (Kit.LaserEngine.Engine.BeamCap) on a layer thinned to it.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_chase_shapes.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserChaseShapes.luau studio/club/client/Show/Laser/LaserChaseRuns.luau studio/club/client/Show/Laser/LaserChaseFalls.luau studio/club/client/Show/Laser/LaserChaseCommon.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local sources = { select(3, ...) }
local LaserChaseShapes = require("../../client/Show/Laser/LaserChaseShapes")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Shape = LaserNames.Shape

local SHAPE = LaserNames.Shape
local TUNING = Kit.LaserEngine.Shapes
local CHASE = TUNING.Room.Chase
local BAR_BEATS: number = Kit.LaserEngine.Sections.BarBeats
-- samples a beat: every step of every shape (the shortest a build's room chase step, an eighth of a beat) starts on one
local PER_BEAT = 16
-- the sample's place inside its slot, so no sample falls on a step's boundary
local SAMPLE_AT = 1 / 2
-- the shape length stack-up is drawn over (a build's), bars
local BUILD_BARS = Kit.LaserEngine.Score.ShapeBars.Default
local FIRE: LaserFire.Tuning = Kit.LaserEngine.Engine.Fire
-- the tempos the flash floor is checked at: the club's slowest and fastest
local FLOOR_BPMS = { Kit.ClubLife.B2B.TempoRange[1], Kit.ClubLife.B2B.TempoRange[2] }
-- samples a beat when measuring a lit step: fine enough that a step of the floor's size holds several
local RUN_PER_BEAT = 64
-- the lasers the flash floor's scan runs on, the first of the layout's order: a step lasts the same for every laser, so
-- a few keep the suite inside the 5 s test budget
local RUN_LASERS = 4
-- the flash gap in beats at the fastest club tempo
local GAP_BEATS = (Kit.ClubLife.B2B.TempoRange[2] / 60) / Kit.ClubLife.Show.Flash.MaxRate

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- the module's shapes are the chase family's room shapes, all ready and all one beam
do
	local bad: { string } = {}
	for _, shape in LaserChaseShapes.Shapes do
		if
			LaserChaseShapes.Ready[shape] ~= true
			or LaserChaseShapes.OneBeam[shape] ~= true
			or LaserNames.LevelOf[shape] ~= LaserNames.Level.Room
			or LaserNames.FamilyOf[shape] ~= LaserNames.Family.Chase
		then
			table.insert(bad, shape)
		end
	end
	-- every room-level chase-family shape is drawn here
	local want: { string } = {}
	for shape, level in LaserNames.LevelOf do
		if level == LaserNames.Level.Room and LaserNames.FamilyOf[shape] == LaserNames.Family.Chase then
			table.insert(want, shape)
		end
	end
	table.sort(want)
	check(
		table.concat(want, " ") == table.concat(LaserChaseShapes.Shapes, " ") and #bad == 0,
		`every chase shape is ready, one beam, room level and chase family ({table.concat(bad, " ")})`
	)
	local found = Shapes.randomRequires(table.concat(sources, "\n"))
	check(#found == 0, `the chase modules name no random source {table.concat(found, ", ")}`)
end

local function warnNone(_reason: string, _detail: string?) end
local cases = Shapes.sampled(Shapes.cases(Kit, Plan, warnNone))

-- safety and determinism on the fixture's frame sweep
for _, case in cases do
	local bad: { [string]: { string } } = { finite = {}, clear = {}, behind = {}, one = {}, same = {} }
	for _, shape in LaserChaseShapes.Shapes do
		local s = Shapes.run(Kit, LaserChaseShapes.evaluate, shape, case, false)
		local counts = { finite = s.nonFinite, clear = s.breaks + s.sampledBreaks, behind = s.behind }
		for key, n in counts do
			if n > 0 then
				table.insert(bad[key], shape)
			end
		end
		local a, b = case.build(), case.build()
		local over, differs = false, false
		for _, frame in Shapes.frames(Kit, a) do
			LaserField.clear(a)
			LaserField.clear(b)
			LaserChaseShapes.evaluate(shape, a, frame, nil)
			LaserChaseShapes.evaluate(shape, b, frame, nil)
			differs = differs or not Shapes.same(a, b)
			for _, beams in a.beams do
				local n = 0
				for _, beam in beams do
					n += if beam.lit then 1 else 0
				end
				over = over or n > 1
			end
		end
		if over then
			table.insert(bad.one, shape)
		end
		if differs then
			table.insert(bad.same, shape)
		end
	end
	local function named(list: { string }): string
		return if #list == 0 then "" else " (" .. table.concat(list, ", ") .. ")"
	end
	check(#bad.finite == 0, `{case.name}: every chase beam's target is finite{named(bad.finite)}`)
	check(#bad.clear == 0, `{case.name}: every lit chase beam keeps the clearance{named(bad.clear)}`)
	check(#bad.behind == 0, `{case.name}: no lit chase beam stands behind its laser{named(bad.behind)}`)
	check(#bad.one == 0, `{case.name}: no laser lights more than one chase beam{named(bad.one)}`)
	check(#bad.same == 0, `{case.name}: the same frame on two layouts draws the same chase beams{named(bad.same)}`)
end

-- the timeline: every sample's lit beam per laser (its fan place, 0 dark) and level
type Sample = { beat: number, beam: { [number]: number }, level: { [number]: number } }

local function frameAt(layout: Layout, beat: number, turnBars: number, length: number, flashOn: number?): Frame
	local x, y, z = LaserField.meetPoint(layout.anchors, TUNING, 0, layout.meetZ)
	return {
		bar = beat / BAR_BEATS,
		length = length,
		beat = beat % BAR_BEATS,
		barBeats = BAR_BEATS,
		turnBars = turnBars,
		chaseStep = Kit.LaserEngine.Score.ChaseStep.Fast,
		meet = { x = x, y = y, z = z },
		energy = 1,
		hold = 0,
		holdBeats = math.huge,
		shift = 0,
		flashOn = flashOn,
	}
end

local function timeline(layout: Layout, shape: Shape, members: { number }, beats: number, turnBars: number): { Sample }
	local out: { Sample } = {}
	for n = 0, beats * PER_BEAT - 1 do
		local beat = (n + SAMPLE_AT) / PER_BEAT
		LaserField.clear(layout)
		LaserChaseShapes.evaluate(shape, layout, frameAt(layout, beat, turnBars, BUILD_BARS), members)
		local s: Sample = { beat = beat, beam = {}, level = {} }
		for _, i in members do
			local first = LaserField.fanBeams(layout, i)
			s.beam[i] = 0
			for k, b in layout.beams[i] do
				if b.lit then
					s.beam[i] = k - first + 1
					s.level[i] = if b.level ~= nil then b.level else 1
				end
			end
		end
		table.insert(out, s)
	end
	return out
end

-- the members in waveRank order
local function ring(layout: Layout, members: { number }): { number }
	local place = layout.syncPlace
	local out = table.clone(members)
	table.sort(out, function(a: number, b: number): boolean
		return place.waveRank[a] < place.waveRank[b] or (place.waveRank[a] == place.waveRank[b] and a < b)
	end)
	return out
end

-- the lit members of a sample, sorted
local function litSet(s: Sample, members: { number }): string
	local out: { string } = {}
	for _, i in members do
		if s.beam[i] > 0 then
			table.insert(out, tostring(i))
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end

local function setOf(list: { number }): string
	local out: { string } = {}
	for _, i in list do
		table.insert(out, tostring(i))
	end
	table.sort(out)
	return table.concat(out, " ")
end

-- general checks on a timeline: no empty frame, changes on the step grid, the flash gap per laser, the cap
local function general(
	samples: { Sample },
	members: { number },
	stepBeats: number,
	cap: number?
): (boolean, boolean, number, boolean)
	local nonEmpty, onGrid, capped = true, true, true
	local minGap = math.huge
	local lastOn: { [number]: number } = {}
	for n, s in samples do
		local lit = 0
		for _, i in members do
			if s.beam[i] > 0 then
				lit += 1
				local prev = samples[n - 1]
				if prev ~= nil and prev.beam[i] == 0 then
					local at = s.beat - SAMPLE_AT / PER_BEAT
					if lastOn[i] ~= nil then
						minGap = math.min(minGap, at - lastOn[i])
					end
					lastOn[i] = at
				end
			end
		end
		nonEmpty = nonEmpty and lit > 0
		capped = capped and (cap == nil or lit <= cap)
		local prev = samples[n - 1]
		if prev ~= nil and litSet(prev, members) ~= litSet(s, members) then
			local boundary = s.beat - SAMPLE_AT / PER_BEAT
			local steps = boundary / stepBeats
			onGrid = onGrid and math.abs(steps - math.round(steps)) < 1 / (2 * PER_BEAT * stepBeats)
		end
	end
	return nonEmpty, onGrid, minGap, capped
end

-- each shape's step (beats) at a turn speed
local function stepOf(shape: Shape, turnBars: number): number
	if shape == SHAPE.RoomChase then
		return Kit.LaserEngine.Score.ChaseStep.Fast * turnBars / TUNING.TurnBars.Main * BAR_BEATS
	elseif shape == SHAPE.CallResponse or shape == SHAPE.StackUp then
		return 1
	elseif shape == SHAPE.Zigzag then
		return CHASE.ZigzagStepBeats
	elseif shape == SHAPE.Waterfall then
		return Kit.LaserEngine.Score.ChaseStep.Fast * BAR_BEATS
	end
	return CHASE.StarfieldStepBeats
end

-- each shape's cycle in beats over a member list
local function cycleBeats(layout: Layout, shape: Shape, members: { number }, turnBars: number, flashOn: number?): number
	local bars, steps =
		LaserChaseShapes.cycle(shape, layout, frameAt(layout, 0, turnBars, BUILD_BARS, flashOn), members)
	return math.max(1, math.ceil(bars * steps * BAR_BEATS))
end

local function venueCap(case: Shapes.Case): number
	local id = if string.find(case.name, "stadium") ~= nil
		then Kit.ShowVenues.hanmadang.Id
		else Kit.ShowVenues.eclipse.Id
	return Kit.LaserEngine.Engine.BeamCap[id]
end

-- the shapes whose order shows only over two cycles of every live laser: each laser starts a lag after the one before
local TWO_CYCLE_ORDER: { [Shape]: true } = { [SHAPE.Waterfall] = true }

-- the order checks, on every live laser
local ORDER: { [Shape]: (layout: Layout, samples: { Sample }, members: { number }) -> boolean } = {
	[SHAPE.RoomChase] = function(layout, samples, members)
		local r, n = ring(layout, members), #members
		local step = stepOf(SHAPE.RoomChase, TUNING.TurnBars.Main)
		local ok = true
		for _, s in samples do
			local t = math.floor(s.beat / step)
			local at = t % n
			local want: { number }
			if (t // (n * CHASE.RoomChaseLaps)) % 2 == 0 then
				want = { r[at + 1] }
			else
				local back = n - 1 - at
				want = { r[back + 1], r[(back + n // 2) % n + 1] }
				if n // 2 == 0 then
					want = { r[back + 1] }
				end
			end
			ok = ok and litSet(s, members) == setOf(want)
		end
		return ok
	end,
	[SHAPE.CallResponse] = function(layout, samples, members)
		local place = layout.syncPlace
		local left, right = {}, {}
		for _, i in members do
			table.insert(if place.side[i] == 1 then left else right, i)
		end
		local ok = true
		local phrase = CHASE.CallBars + CHASE.AnswerBars + CHASE.TogetherBars
		for _, s in samples do
			local into = (s.beat / BAR_BEATS) % phrase
			local want = if into < CHASE.CallBars
				then left
				elseif into < CHASE.CallBars + CHASE.AnswerBars then right
				else members
			if #want == 0 then
				want = members
			end
			ok = ok and litSet(s, members) == setOf(want)
		end
		return ok
	end,
	[SHAPE.StackUp] = function(layout, samples, members)
		local r, n = ring(layout, members), #members
		local each = math.max(1, math.ceil(n / (BUILD_BARS * BAR_BEATS - 1)))
		local ok, full = true, false
		for _, s in samples do
			local b = math.floor(s.beat)
			local want = table.move(r, 1, math.min(n, (b + 1) * each), 1, {})
			ok = ok and litSet(s, members) == setOf(want)
			full = full or (#want == n and s.beat < BUILD_BARS * BAR_BEATS - 1)
		end
		return ok and full
	end,
	[SHAPE.Zigzag] = function(layout, samples, members)
		local place = layout.syncPlace
		local step = CHASE.ZigzagStepBeats
		-- the first pass: one beam, and the sides in turn while both have lasers left, each side outward
		local seen: { number } = {}
		local ok = true
		for _, s in samples do
			if s.beat >= #members * step then
				break
			end
			local lit = {}
			for _, i in members do
				if s.beam[i] > 0 then
					table.insert(lit, i)
				end
			end
			ok = ok and #lit == 1
			if #lit == 1 and seen[#seen] ~= lit[1] then
				table.insert(seen, lit[1])
			end
		end
		local left, right = 0, 0
		for _, i in members do
			if place.side[i] == 1 then
				left += 1
			else
				right += 1
			end
		end
		ok = ok and #seen == #members
		for k = 2, #seen do
			local a, b = seen[k - 1], seen[k]
			local both = k <= 2 * math.min(left, right)
			ok = ok and (not both or place.side[a] ~= place.side[b])
			-- outward: a side's next laser is further round from the stage on its own side
			local prevSame: number? = nil
			for j = k - 1, 1, -1 do
				if place.side[seen[j]] == place.side[b] then
					prevSame = seen[j]
					break
				end
			end
			if prevSame ~= nil then
				local rising = place.waveRank[b] > place.waveRank[prevSame]
				ok = ok and rising == (place.side[b] == 1)
			end
		end
		return ok
	end,
	[SHAPE.Waterfall] = function(layout, samples, members)
		local r = ring(layout, members)
		local step = stepOf(SHAPE.Waterfall, TUNING.TurnBars.Main)
		local ok = true
		-- each laser's beams top to bottom, one a step, each laser starting the lag after the one before it
		local start: { [number]: number } = {}
		for n, s in samples do
			local prev = samples[n - 1]
			for _, i in members do
				local c = s.beam[i]
				if prev == nil or c == 0 then
					continue
				end
				if prev.beam[i] == 0 then
					start[i] = start[i] or math.floor(s.beat / step)
					ok = ok and c == 1
				elseif prev.beam[i] ~= c then
					ok = ok and c == prev.beam[i] + 1
				end
			end
		end
		local round = math.max(#r * CHASE.WaterfallLagSteps, TUNING.FanBeams)
		for k = 2, #r do
			local a, b = start[r[k - 1]], start[r[k]]
			ok = ok and a ~= nil and b ~= nil and (b - a) % round == CHASE.WaterfallLagSteps
		end
		return ok
	end,
	[SHAPE.Starfield] = function(_layout, samples, members)
		local ok = true
		-- each glow: one run, soft at both ends (its level under its peak), and each laser's glows a whole cycle apart:
		-- one fixed order
		local cycle = #members * CHASE.StarfieldStepBeats
		local runStart: { [number]: number } = {}
		local runPeak: { [number]: number } = {}
		local lastOn: { [number]: number } = {}
		local glows = 0
		for n, s in samples do
			local prev = samples[n - 1]
			for _, i in members do
				local lit = s.beam[i] > 0
				local was = prev ~= nil and prev.beam[i] > 0
				if lit then
					local level = s.level[i]
					ok = ok and level >= 0 and level <= 1
					-- a glow under way at the timeline's start is left out
					if not was and prev ~= nil then
						runStart[i], runPeak[i] = level, level
						glows += 1
						local on = s.beat - SAMPLE_AT / PER_BEAT
						ok = ok and (lastOn[i] == nil or math.abs(on - lastOn[i] - cycle) < 1 / PER_BEAT)
						lastOn[i] = on
					end
					if runPeak[i] ~= nil then
						runPeak[i] = math.max(runPeak[i], level)
					end
				elseif was and prev ~= nil and runStart[i] ~= nil then
					ok = ok and runStart[i] < runPeak[i] and prev.level[i] < runPeak[i]
				end
			end
		end
		return ok and glows > 0
	end,
}

for _, case in cases do
	local layout = case.build()
	local cap = venueCap(case)
	local lists: { [string]: { number } } = {
		all = table.clone(layout.order),
		cap = table.move(layout.order, 1, math.min(cap, #layout.order), 1, {}),
		one = { layout.order[1] },
		two = table.move(layout.order, 1, 2, 1, {}),
		three = table.move(layout.order, 1, 3, 1, {}),
		four = table.move(layout.order, 1, 4, 1, {}),
	}
	for _, shape in LaserChaseShapes.Shapes do
		local orderOk, nonEmpty, onGrid, gapOk, capOk = true, true, true, true, true
		local worst = math.huge
		for listName, members in lists do
			for _, turnBars in { TUNING.TurnBars.Main, TUNING.TurnBars.Drop } do
				-- every live laser's cycle is the longest: it runs at the main speed alone (the order check's), through one
				-- cycle unless the shape's order spans two, and the shorter lists through two at both speeds
				if listName == "all" and turnBars ~= TUNING.TurnBars.Main then
					continue
				end
				local cycles = if listName == "all" and not TWO_CYCLE_ORDER[shape] then 1 else 2
				local beats = cycles * cycleBeats(layout, shape, members, turnBars)
				local samples = timeline(layout, shape, members, beats, turnBars)
				local ne, grid, gap, capped =
					general(samples, members, stepOf(shape, turnBars), if listName == "cap" then cap else nil)
				nonEmpty, onGrid, capOk = nonEmpty and ne, onGrid and grid, capOk and capped
				worst = math.min(worst, gap)
				gapOk = gapOk and gap >= GAP_BEATS
				if listName == "all" and turnBars == TUNING.TurnBars.Main then
					orderOk = orderOk and ORDER[shape](layout, samples, members)
				end
			end
		end
		check(orderOk, `{case.name}: {shape} fires in its order`)
		check(nonEmpty, `{case.name}: {shape} lights a beam in every frame`)
		check(onGrid, `{case.name}: {shape}'s lit lasers change only on its step grid`)
		check(
			gapOk,
			`{case.name}: {shape}'s on-edges of one laser are at least the flash gap apart ({worst} beats, gap {GAP_BEATS})`
		)
		check(capOk, `{case.name}: {shape} on a layer thinned to the cap lights at most {cap} beams`)
	end
end

-- the shortest lit step of one laser in any member, in beats, over two cycles of a shape drawn with a flash floor; a run
-- that touches the window's start or end is left out
local function shortestRun(layout: Layout, shape: Shape, members: { number }, turnBars: number, flashOn: number): number
	local beats = 2 * cycleBeats(layout, shape, members, turnBars, flashOn)
	local least = math.huge
	local start: { [number]: number? } = {}
	local was: { [number]: boolean } = {}
	for n = 0, beats * RUN_PER_BEAT - 1 do
		local beat = (n + SAMPLE_AT) / RUN_PER_BEAT
		LaserField.clear(layout)
		LaserChaseShapes.evaluate(shape, layout, frameAt(layout, beat, turnBars, BUILD_BARS, flashOn), members)
		for _, i in members do
			local lit = false
			for _, b in layout.beams[i] do
				lit = lit or b.lit
			end
			local before = was[i]
			if lit and before == false then
				start[i] = n
			elseif not lit and before == true then
				local from = start[i]
				if from ~= nil then
					least = math.min(least, (n - from) / RUN_PER_BEAT)
				end
				start[i] = nil
			end
			was[i] = lit
		end
	end
	return least
end

-- a laser's lit step holds a flash at the slowest and the fastest club tempo (brief 76 item 24)
for _, case in cases do
	local layout = case.build()
	local members = table.move(layout.order, 1, math.min(RUN_LASERS, #layout.order), 1, {})
	for _, shape in LaserChaseShapes.Shapes do
		local holds, worst, want = true, math.huge, 0
		for _, bpm in FLOOR_BPMS do
			local flashOn = LaserFire.floors(FIRE, 60 / bpm)
			for _, turnBars in { TUNING.TurnBars.Main, TUNING.TurnBars.Drop } do
				local run = shortestRun(layout, shape, members, turnBars, flashOn)
				holds = holds and run >= flashOn - 1 / RUN_PER_BEAT
				if run < worst then
					worst, want = run, flashOn
				end
			end
		end
		check(holds, `{case.name}: {shape}'s lit step holds a flash at every club tempo ({worst} beats, floor {want})`)
	end
end

print(`laser chase shapes: {passed} passed, {failed} failed`)
if failed > 0 then
	error(`laser chase shapes: {failed} failed`)
end
