--!strict
-- PhaseRule: one function family that places each member of an ordered group in a cycle by rule (brief 85 item 3),
-- generalising LaserSync.offset's place-to-lag idea (a laser's place in its layout gives its lag) from lasers to every
-- layer and every named order. "Phase" here is a place in a cycle, not the laser score's song phase (LaserNames.Phase).
-- Seeded and repeatable: a function of the rule, the rank and the count alone, never per-fixture random (no
-- KeyedRandom). Ranks are 0-based, in the order's rank order (group k of an Order is rank k - 1).
--   unison     every rank at 0
--   chase      rank r of n at span * r / n of the cycle (span 1: one full turn; the last rank sits one step short of
--              the turn). pointers (same mode) k: the place is k times that, wrapped, so k pointers spread evenly
--              round the order share one cycle that the grid sets 1/k of a turn long (two opposite pointers over eight
--              stations: stations 0 and 4 fire together). pointerMode mirror: two pointers leave rank 0, one each way
--              round, so ranks r and n - r share a place and the pair meets opposite at distance n / 2 (the return
--              leg is the grid's bounce)
--   wave       the same as chase over a share of a turn (span 0.5: a half-cycle wave)
--   mirror     the order read left to right across the mirror line, by distance from it: the pair nearest the line
--              first, ranks r and n - 1 - r sharing a place, the pairs spread over span; an odd order's middle rank
--              leads alone
--   odd_even   even ranks at 0, odd ranks half a cycle on
--   blocks     each block one chase step (the stadium's eight): span * r / n, pointers not used
-- reverseEachRun turns the direction on every even run of the slot in a section (run is SongRun.run, 1-based): chase
-- and wave read rank r as (n - r) % n, so rank 0 stays first and the rest run the other way round (the reversed
-- CAROUSEL phrase keeps its first station); the other rules read r as n - 1 - r. bounce runs every second cycle back
-- (step's argument, from the cycle the grid counts); halves fires one side of the named order a cycle, in turn: the
-- caller reads the cycle with PhaseRule.cycle and fires the side the cycle's parity names.
-- LaserSync's four modes (LaserSync.offset(tuning, sync, layout, i) -> lag beats, sign) in these terms: together and
-- mirrored and kaleidoscope are the unison rule (lag 0; the sign is the layout's, not a phase); wave is the chase rule
-- over the n lasers in waveRank order, place = waveRank / n, with a grid whose lapBeats is n * WaveLagBeats, so
-- PhaseRule.lag(grid, place) = waveRank * WaveLagBeats (coord_phase checks this against LaserSync.offset).
-- API:
--   PhaseRule.place(rule, rank, count, run) -> number
--     the 0-based rank's place in its cycle, in cycles [0, 1); run is the SongRun.run (its reversal)
--   PhaseRule.step(grid, place, beatsIn, bounce, mirror) -> (boolean, number)
--     whether a member at place fires at beatsIn on grid (its step, lap, offset, fire length, skipped cycle and latch),
--     and the steps since it last fired (0 while it fires, which lasts exactly grid.fireBeats, a part of a step
--     included, 1 on the step after, math.huge before its first fire; the
--     tail level reads 1); bounce (optional, false when nil) mirrors the member's step every second cycle; mirror
--     (optional, false when nil) is a mirror-pointer member (the rule's pointerMode mirror): its pointer goes out and
--     back inside one cycle, so a member whose step s is neither 0 nor half the steps fires again at (steps - s) %
--     steps (CAROUSEL MIRROR: stations 0 and steps / 2 fire once a lap, every other station twice); allocates nothing
--     grid.skipCycles, when set with skipEvery, names the 0-based cycles of each skipEvery-long block left out
--   PhaseRule.cycle(grid, beatsIn) -> number
--     the 0-based cycle beatsIn falls in (0 before the grid's offset), for halves and bounce
--   PhaseRule.lag(grid, place) -> number
--     the beats place sits behind the cycle's start (place * lapBeats), unstepped, for a continuous lag such as
--     LaserSync's
--   PhaseRule.patch(rule, patch) -> PhaseRule
--     a variant's patch on a rule: each field the patch sets replaces the rule's
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_phase.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.PhaseRule. Mirror of studio/club/client/Show/Coord/PhaseRule.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")

type Rule = CoordTypes.PhaseRule
type Grid = CoordTypes.Grid

local RULE = CoordNames.Rule
local POINTER_MODE = CoordNames.PointerMode

-- the odd ranks' place: half a cycle on (the definition of the odd_even rule)
local HALF = 1 / 2

local function frac(x: number): number
	return x - math.floor(x)
end

local PhaseRule = {}

function PhaseRule.place(rule: Rule, rank: number, count: number, run: number): number
	assert(count >= 1, "PhaseRule.place: an order has at least one rank")
	local kind = rule.kind
	local span = rule.span or 1
	local r = rank
	if rule.reverseEachRun == true and run % 2 == 0 then
		if kind == RULE.Chase or kind == RULE.Wave then
			r = (count - rank) % count
		else
			r = count - 1 - rank
		end
	end
	if kind == RULE.Unison then
		return 0
	elseif kind == RULE.OddEven then
		return if r % 2 == 1 then HALF else 0
	elseif kind == RULE.Mirror then
		local pairCount = math.ceil(count / 2)
		local distance = math.min(r, count - 1 - r)
		-- distance counts from the order's ends in; the pair nearest the line (the largest distance) leads
		return frac(span * (pairCount - 1 - distance) / pairCount)
	elseif kind == RULE.Blocks then
		return frac(span * r / count)
	end
	-- chase and wave
	if rule.pointerMode == POINTER_MODE.Mirror then
		return frac(span * math.min(r, count - r) / count)
	end
	return frac((rule.pointers or 1) * span * r / count)
end

function PhaseRule.step(
	grid: Grid,
	place: number,
	beatsIn: number,
	bounce: boolean?,
	mirror: boolean?
): (boolean, number)
	local steps = math.max(1, math.floor(grid.lapBeats / grid.stepBeats + HALF))
	local t = beatsIn - (grid.offsetBeats or 0)
	if t < 0 then
		return false, math.huge
	end
	local g = math.floor(t / grid.stepBeats)
	local s0 = math.floor(place * steps + HALF) % steps
	-- the fire window in beats, exact (a fire shorter than a step, a strobe flash, isn't rounded up to one) and its
	-- length in whole steps for the tail count (never under 1)
	local fireBeats = grid.fireBeats or grid.stepBeats
	local fire = math.max(1, math.floor(fireBeats / grid.stepBeats + HALF))
	local skip = grid.skipEvery or 0
	local skipCycles = grid.skipCycles
	-- the mirror pointer's return step (the same step when it has no second fire)
	local back = (steps - s0) % steps
	local once = grid.once == true
	local lap = math.floor(g / steps)
	-- the latest cycle that has begun the member's fire and wasn't left out: this one, or an earlier one
	local c = if once then 0 else lap
	local tries = if once then 1 else skip + 2
	local found = false
	local start = 0
	for _ = 1, tries do
		if c < 0 then
			break
		end
		local sc = s0
		local sc2 = back
		if bounce == true and c % 2 == 1 then
			sc = steps - 1 - s0
			sc2 = steps - 1 - back
		end
		-- the cycle's latest fire that has begun, else its first
		local candidate = c * steps + sc
		if mirror == true and sc2 ~= sc then
			local other = c * steps + sc2
			local begun = candidate <= g
			if if begun then (other <= g and other > candidate) else other < candidate then
				candidate = other
			end
		end
		local left = false
		if skip >= 1 then
			left = if skipCycles ~= nil then table.find(skipCycles, c % skip) ~= nil else (c + 1) % skip == 0
		end
		if candidate <= g and not left then
			found = true
			start = candidate
			break
		end
		c -= 1
	end
	if not found then
		return false, math.huge
	end
	if grid.latch == true then
		return true, 0
	end
	local since = g - start
	if t - start * grid.stepBeats < fireBeats then
		return true, 0
	end
	return false, math.max(1, since - fire + 1)
end

function PhaseRule.cycle(grid: Grid, beatsIn: number): number
	return math.max(0, math.floor((beatsIn - (grid.offsetBeats or 0)) / grid.lapBeats))
end

function PhaseRule.lag(grid: Grid, place: number): number
	return place * grid.lapBeats
end

function PhaseRule.patch(rule: Rule, patch: CoordTypes.RulePatch): Rule
	local function pick<T>(new: T?, old: T?): T?
		if new ~= nil then
			return new
		end
		return old
	end
	return table.freeze({
		kind = patch.kind or rule.kind,
		span = pick(patch.span, rule.span),
		pointers = pick(patch.pointers, rule.pointers),
		pointerMode = pick(patch.pointerMode, rule.pointerMode),
		reverseEachRun = pick(patch.reverseEachRun, rule.reverseEachRun),
		bounce = pick(patch.bounce, rule.bounce),
		halves = pick(patch.halves, rule.halves),
	})
end

return table.freeze(PhaseRule)
