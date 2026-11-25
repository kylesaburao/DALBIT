--!strict
-- Offline tests for PhaseRule (brief 85 item 3, studio/club/client/Show/Coord/PhaseRule.luau): each rule's places for a
-- small order, the same input giving the same output, a chase spanning one full cycle, mirror pairs sharing a place,
-- odd and even alternating, blocks each a chase step, the run's reversal, pointers and mirror pointers, a variant's
-- patch, the grid's step (offset, fire length, skipped cycle, latch, once, bounce, tail count) and LaserSync's four
-- modes expressed as rules and compared with LaserSync.offset on a small layout. Each check names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_phase.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserSync = require("../../client/Show/Laser/LaserSync")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Rule = CoordTypes.PhaseRule
type Grid = CoordTypes.Grid

local RULE = CoordNames.Rule
local POINTER_MODE = CoordNames.PointerMode
local SYNC = LaserNames.Sync
local SYNC_TUNING = Kit.LaserEngine.Shapes.Sync
-- the small order the rules are read on, and a run that isn't reversed (run 1 of its slot)
local N = 8
local RUN = 1
-- floating-point rounding only
local ROUNDING = 1e-9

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

local function near(a: number, b: number): boolean
	return math.abs(a - b) < ROUNDING
end

local function places(rule: Rule, count: number, run: number): { number }
	local out = {}
	for r = 0, count - 1 do
		out[r + 1] = PhaseRule.place(rule, r, count, run)
	end
	return out
end

local function sameList(a: { number }, b: { number }): boolean
	if #a ~= #b then
		return false
	end
	for i, v in a do
		if not near(v, b[i]) then
			return false
		end
	end
	return true
end

-- unison ------------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.Unison }, N, RUN)
	local allZero = true
	for _, v in p do
		allZero = allZero and v == 0
	end
	check(allZero, "unison puts every rank at 0")
end

-- chase -------------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.Chase }, N, RUN)
	local even = true
	for r = 1, N do
		even = even and near(p[r], (r - 1) / N)
	end
	check(even, "a chase puts rank r of n at r / n of the cycle")
	check(near(p[N] + 1 / N, 1), "a chase spans one full cycle: the last rank is one step short of the turn")
	check(
		sameList(p, places({ kind = RULE.Chase }, N, RUN)),
		"the same rule, rank and count give the same places every call"
	)
	local inRange = true
	for _, v in p do
		inRange = inRange and v >= 0 and v < 1
	end
	check(inRange, "every place lies in [0, 1)")
end

-- wave --------------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.Wave, span = 1 / 2 }, N, RUN)
	check(
		near(p[1], 0) and near(p[N], (N - 1) / N / 2) and p[N] < 1 / 2,
		"a half-cycle wave spreads the ranks over half a turn"
	)
end

-- pointers ------------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.Chase, pointers = 2 }, N, RUN)
	check(
		near(p[1], p[5]) and near(p[2], p[6]) and not near(p[1], p[2]),
		"two chase pointers put stations half a turn apart on the same place"
	)
	local m = places({ kind = RULE.Chase, pointerMode = POINTER_MODE.Mirror }, N, RUN)
	local paired = near(m[1], 0)
	for r = 1, N - 1 do
		paired = paired and near(m[r + 1], m[N - r + 1])
	end
	check(paired, "mirror pointers leave rank 0 and put ranks r and n - r on one place")
	check(near(m[N / 2 + 1], 1 / 2), "mirror pointers meet opposite at half a cycle")
end

-- mirror ------------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.Mirror }, N, RUN)
	local pairsEqual = true
	for r = 1, N do
		pairsEqual = pairsEqual and near(p[r], p[N - r + 1])
	end
	check(pairsEqual, "mirror puts ranks r and n - 1 - r on one place")
	check(
		near(p[N / 2], 0) and p[1] > p[2] and p[2] > p[3] and p[3] > p[4],
		"mirror fires the pair nearest the line first and the ends last"
	)
	local odd = places({ kind = RULE.Mirror }, 5, RUN)
	check(near(odd[3], 0) and near(odd[1], odd[5]) and odd[1] > odd[2], "an odd order's middle rank leads alone")
end

-- odd and even ------------------------------------------------------------------------------------------------------
do
	local p = places({ kind = RULE.OddEven }, N, RUN)
	local alternates = true
	for r = 1, N do
		alternates = alternates and near(p[r], if (r - 1) % 2 == 0 then 0 else 1 / 2)
	end
	check(alternates, "odd and even alternate: even ranks at 0, odd ranks half a cycle on")
end

-- blocks ------------------------------------------------------------------------------------------------------------
do
	local blocks = places({ kind = RULE.Blocks }, N, RUN)
	check(
		sameList(blocks, places({ kind = RULE.Chase }, N, RUN)),
		"blocks put each block one chase step apart, one per rank"
	)
	-- two fixtures of a block are one rank of the order: they read the same rank and so share a phase
	check(
		near(PhaseRule.place({ kind = RULE.Blocks }, 3, N, RUN), PhaseRule.place({ kind = RULE.Blocks }, 3, N, RUN)),
		"fixtures of one block share its phase"
	)
end

-- reversal and patch --------------------------------------------------------------------------------------------------
do
	local rule: Rule = { kind = RULE.Chase, reverseEachRun = true }
	local forward = places(rule, N, 1)
	local back = places(rule, N, 2)
	local reversed = true
	for r = 1, N do
		-- rank k reads as (n - k) % n: 0-based rank r - 1 takes the place of rank (n - r + 1) % n
		reversed = reversed and near(back[r], forward[(N - (r - 1)) % N + 1])
	end
	check(reversed, "reverseEachRun turns the chase on the slot's even runs, rank 0 staying first")
	check(near(back[1], 0), "a reversed chase starts on the same first rank (the reversed CAROUSEL phrase's station 1)")
	check(sameList(forward, places(rule, N, 3)), "reverseEachRun leaves odd runs forward")
	check(
		sameList(places({ kind = RULE.Chase }, N, 2), places({ kind = RULE.Chase }, N, 1)),
		"a rule without reverseEachRun ignores the run"
	)

	local patched = PhaseRule.patch(
		{ kind = RULE.Chase, span = 1, reverseEachRun = true },
		{ span = 1 / 2, reverseEachRun = false }
	)
	check(
		patched.kind == RULE.Chase and patched.span == 1 / 2 and patched.reverseEachRun == false,
		"a patch replaces each field it sets, a false included, and keeps the rest"
	)
end

-- mirror pointers over a lap -----------------------------------------------------------------------------------------
do
	-- CAROUSEL MIRROR: step j fires stations {p, 8 - p}, p = j when j <= 4, else 8 - j
	local grid: Grid = { stepBeats = 1 / 4, lapBeats = 2 }
	local rule: Rule = { kind = RULE.Chase, pointerMode = POINTER_MODE.Mirror }
	local steps = N
	local ok = true
	local twice = true
	for j = 0, steps - 1 do
		local p = if j <= steps / 2 then j else steps - j
		for station = 0, N - 1 do
			local place = PhaseRule.place(rule, station, N, RUN)
			local fires = PhaseRule.step(grid, place, j / 4, false, true)
			ok = ok and fires == (station == p or station == (steps - p) % steps)
		end
	end
	check(ok, "a mirror pointer's lap fires stations {p, 8 - p} at step j, out to the back and back again")
	for station = 0, N - 1 do
		local place = PhaseRule.place(rule, station, N, RUN)
		local count = 0
		for j = 0, steps - 1 do
			if PhaseRule.step(grid, place, j / 4, false, true) then
				count += 1
			end
		end
		twice = twice and count == (if station == 0 or station == N / 2 then 1 else 2)
	end
	check(twice, "every mirror station but 0 and the back fires twice a lap; those two once")
	check(
		not PhaseRule.step(grid, PhaseRule.place(rule, 1, N, RUN), 2 / 4, false, true)
			and not PhaseRule.step(grid, PhaseRule.place(rule, 1, N, RUN), 2 / 4),
		"without the mirror flag a member fires once a lap"
	)
	-- the tail counts from the latest fire, the return leg included
	local _, since = PhaseRule.step(grid, PhaseRule.place(rule, 2, N, RUN), 2, false, true)
	check(since == 2, "a mirror member's tail counts from its return fire")
	local ten: Grid = { stepBeats = 1 / 4, lapBeats = 2, skipEvery = 4, skipCycles = { 1, 2 } }
	check(
		PhaseRule.step(ten, 0, 0)
			and not PhaseRule.step(ten, 0, 2)
			and not PhaseRule.step(ten, 0, 4)
			and PhaseRule.step(ten, 0, 6),
		"skipCycles names the cycles of each skipEvery block left out"
	)
end

-- a fire shorter than a step ----------------------------------------------------------------------------------------
do
	local strobe: Grid = { stepBeats = 1 / 4, lapBeats = 2, fireBeats = 1 / 8 }
	check(
		PhaseRule.step(strobe, 0, 0)
			and PhaseRule.step(strobe, 0, 1 / 8 - ROUNDING)
			and not PhaseRule.step(strobe, 0, 1 / 8)
			and not PhaseRule.step(strobe, 0, 1 / 4 - ROUNDING),
		"a fire of half a step lasts exactly that long, not a whole step"
	)
	local _, tail = PhaseRule.step(strobe, 0, 1 / 4)
	check(tail == 1, "the step after a half-step fire reads tail 1")
	local longer: Grid = { stepBeats = 1 / 4, lapBeats = 2, fireBeats = 3 / 8 }
	check(
		PhaseRule.step(longer, 0, 3 / 8 - ROUNDING) and not PhaseRule.step(longer, 0, 3 / 8),
		"a fire of one and a half steps ends at its exact beat"
	)
end

-- the grid's step -----------------------------------------------------------------------------------------------------
do
	local grid: Grid = { stepBeats = 1 / 4, lapBeats = 2 }
	-- eight steps a cycle: rank 3 of 8 fires on step 3, at beat 3/4, and on step 3 of every cycle
	local place = 3 / 8
	local fires = {}
	for g = 0, 15 do
		fires[g] = (PhaseRule.step(grid, place, g / 4))
	end
	check(
		fires[3] and fires[11] and not fires[2] and not fires[4] and not fires[10],
		"a member fires on its step of every cycle and only then"
	)
	local _, since = PhaseRule.step(grid, place, 4 / 4)
	check(since == 1, "the step after a fire reads 1 steps since")
	local _, two = PhaseRule.step(grid, place, 5 / 4)
	check(two == 2, "the second step after a fire reads 2")
	local before, never = PhaseRule.step(grid, place, 2 / 4)
	check(not before and never == math.huge, "a member that has not yet fired reads no tail")

	local offset: Grid = { stepBeats = 1 / 4, lapBeats = 2, offsetBeats = 1 / 2 }
	check(
		PhaseRule.step(offset, 0, 1 / 2) and not PhaseRule.step(offset, 0, 0),
		"a grid's offset starts its cycle after the leader's"
	)

	local long: Grid = { stepBeats = 1 / 4, lapBeats = 2, fireBeats = 1 / 2 }
	local on = PhaseRule.step(long, 0, 1 / 4)
	local off, tail = PhaseRule.step(long, 0, 2 / 4)
	check(on and off == false and tail == 1, "a fire lasts fireBeats, then the tail counts from 1")

	local skip: Grid = { stepBeats = 1 / 4, lapBeats = 2, skipEvery = 4 }
	check(
		PhaseRule.step(skip, 0, 2 * 2) and not PhaseRule.step(skip, 0, 3 * 2),
		"skipEvery leaves out the last of every n cycles"
	)

	local once: Grid = { stepBeats = 1 / 4, lapBeats = 2, once = true }
	check(PhaseRule.step(once, 0, 0) and not PhaseRule.step(once, 0, 2), "a once grid fires in its first cycle only")

	local latch: Grid = { stepBeats = 1 / 4, lapBeats = 2, latch = true }
	check(
		not PhaseRule.step(latch, place, 2 / 4)
			and PhaseRule.step(latch, place, 3 / 4)
			and PhaseRule.step(latch, place, 7),
		"a latched member holds lit from its first fire on"
	)

	check(
		PhaseRule.step(grid, place, 3 / 4, true)
			and not PhaseRule.step(grid, place, 2 + 3 / 4, true)
			and PhaseRule.step(grid, place, 2 + 4 / 4, true),
		"bounce mirrors the member's step every second cycle"
	)
	check(
		PhaseRule.cycle(grid, 0) == 0 and PhaseRule.cycle(grid, 2) == 1 and PhaseRule.cycle(grid, 5) == 2,
		"cycle counts the grid's laps from 0"
	)
end

-- LaserSync's four modes ----------------------------------------------------------------------------------------------
do
	local count = 6
	local waveRank, side, quarter = {}, {}, {}
	for i = 1, count do
		waveRank[i] = i - 1
		side[i] = if i % 2 == 1 then 1 else -1
		quarter[i] = if i % 3 == 0 then 0 else 1
	end
	local layout: any = { syncPlace = { side = side, waveRank = waveRank, quarter = quarter } }
	local lapGrid: Grid = { stepBeats = 1 / 4, lapBeats = count * SYNC_TUNING.WaveLagBeats }
	local ok = true
	for i = 1, count do
		local wave = PhaseRule.place({ kind = RULE.Chase }, waveRank[i], count, RUN)
		local lag, sign = LaserSync.offset(SYNC_TUNING, SYNC.Wave, layout, i)
		ok = ok and near(PhaseRule.lag(lapGrid, wave), lag) and sign == 1
		local together = PhaseRule.lag(lapGrid, PhaseRule.place({ kind = RULE.Unison }, waveRank[i], count, RUN))
		ok = ok
			and near(together, (LaserSync.offset(SYNC_TUNING, SYNC.Together, layout, i)))
			and near(together, (LaserSync.offset(SYNC_TUNING, SYNC.Mirrored, layout, i)))
			and near(together, (LaserSync.offset(SYNC_TUNING, SYNC.Kaleidoscope, layout, i)))
	end
	check(
		ok,
		"a chase over the lasers' wave ranks gives LaserSync's wave lag; unison gives its other three modes' lag 0"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_phase: " .. failed .. " failed")
end
