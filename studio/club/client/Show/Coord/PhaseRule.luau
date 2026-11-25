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
-- reverseEachRun turns the direction (rank r reads as n - 1 - r) on every even run of the slot in a section (run is
-- SongRun.run, 1-based); bounce runs every second cycle back (step's argument, from the cycle the grid counts); halves
-- fires one side of the named order a cycle, in turn: the caller reads the cycle with PhaseRule.cycle and fires the
-- side the cycle's parity names.
-- LaserSync's four modes (LaserSync.offset(tuning, sync, layout, i) -> lag beats, sign) in these terms: together and
-- mirrored and kaleidoscope are the unison rule (lag 0; the sign is the layout's, not a phase); wave is the chase rule
-- over the n lasers in waveRank order, place = waveRank / n, with a grid whose lapBeats is n * WaveLagBeats, so
-- PhaseRule.lag(grid, place) = waveRank * WaveLagBeats (coord_phase checks this against LaserSync.offset).
-- API:
--   PhaseRule.place(rule, rank, count, run) -> number
--     the 0-based rank's place in its cycle, in cycles [0, 1); run is the SongRun.run (its reversal)
--   PhaseRule.step(grid, place, beatsIn, bounce) -> (boolean, number)
--     whether a member at place fires at beatsIn on grid (its step, lap, offset, fire length, skipped cycle and latch),
--     and the steps since it last fired (0 while it fires, 1 on the step after, math.huge before its first fire; the
--     tail level reads 1); bounce (optional, false when nil) mirrors the member's step every second cycle; allocates
--     nothing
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
		r = count - 1 - rank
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

function PhaseRule.step(grid: Grid, place: number, beatsIn: number, bounce: boolean?): (boolean, number)
	local steps = math.max(1, math.floor(grid.lapBeats / grid.stepBeats + HALF))
	local t = beatsIn - (grid.offsetBeats or 0)
	if t < 0 then
		return false, math.huge
	end
	local g = math.floor(t / grid.stepBeats)
	local s0 = math.floor(place * steps + HALF) % steps
	local fire = 1
	if grid.fireBeats ~= nil then
		fire = math.max(1, math.floor(grid.fireBeats / grid.stepBeats + HALF))
	end
	local skip = grid.skipEvery or 0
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
		if bounce == true and c % 2 == 1 then
			sc = steps - 1 - s0
		end
		local candidate = c * steps + sc
		local left = skip >= 1 and (c + 1) % skip == 0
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
	if since < fire then
		return true, 0
	end
	return false, since - fire + 1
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
