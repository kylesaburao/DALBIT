--!strict
-- PatternSlot: the slot a pattern plays in (brief 85 items 4 and 7). A pattern is data (CoordTypes.Pattern): when it
-- plays, which layer leads each stage, and each layer's look, order, phase rule and beat grid, per section and venue,
-- with its REDUCE MOTION form and per-track variants. The slot plays it, so a new pattern drops in without new code.
-- Roles (item 4): the stage's lead layers draw the picture, Support plans fire in the leader's order, Hold plans keep a
-- still base look, Dark plans are off. A Support plan with no order, rule or grid of its own takes the stage's first
-- lead plan's (leadOf). The flash gate (Kit.Detail.FLASH_CAP_RATE a second per emitter), the beam caps
-- (Kit.LaserEngine's), clearance and REDUCE MOTION (no flashes) stay where they are and apply to every layer.
-- Delivery, each path's own owner: lasers only through LaserEngine (a frame context field, as ctx.force), heads through
-- intent overrides (as StadiumMoments writes them: nil keeps today's show), strobes, pars and washes through the bus, the
-- LED through its frame. With no pattern active, or Kit.ShowCoord.Pattern.Enabled off, every path is unchanged; the
-- runtime resolver is Show/Coord/CoordResolve.
-- Time in a section: an At is share * the section's length + beats from the section's start. A reversed entry (the
-- outro) plays its section backwards bar for bar: bar k of n plays bar n + 1 - k from that bar's start, held for the
-- bar; under REDUCE MOTION it plays continuously backwards (sectionBeat). A reversed stage plays where the mirrored
-- beat lies strictly after its start, so it holds whole bars.
-- API:
--   PatternSlot.check(pattern, fadeBeats) -> Outcome<Pattern>
--     the pattern when every name it uses is CoordNames' (and its colours LaserNames.Colour's) and every At, grid and
--     level is in range: an At's share in [0, 1] and beats finite; a grid's step positive, its lap a whole number of
--     steps, its offset and fire length non-negative, skipEvery a whole number and skipCycles each a cycle of it; every
--     level, tail and step value in [0, 1]; landing levels finite and non-negative; a variant list, when given,
--     non-empty; and every venue plan with stages and a REDUCE MOTION form held to the spec's rule (INDEX: "no strobe,
--     no white and no level rise faster than a 4-beat fade", fadeBeats Kit.ShowCoord.Grid.ReduceFadeBeats): no lit
--     strobe plan, no white, and no level rising faster than dark to full over fadeBeats: no fire (a grid with a hot
--     above base), no rise a bar, no step-table step, ramp, or (after the section's start) snap on or fade in steeper.
--     InvalidInput else
--   PatternSlot.pick(patterns, run) -> Pattern?
--     the first pattern whose entry plays run's section (and phrase parity: odd phrases 1, 3, 5 ...); nil when none
--     does, and for a held run (the look before it holds: the resolver's) and between
--   PatternSlot.entryOf(pattern, run) -> SectionEntry?
--     the pattern's entry that plays run (pick's test), nil when none does
--   PatternSlot.variant(pattern, playlistIndex) -> Variant?
--     the track's variant: list[(playlistIndex + offset) % #list + 1], playlistIndex the track's 0-based place in its
--     venue's Kit playlist (never its place in a shuffle); nil with no variants
--   PatternSlot.stageAt(pattern, venue, pos, reduceMotion) -> Stage?
--     the stage playing at pos for venue (the REDUCE MOTION form when reduceMotion), the variant applied by the
--     caller's PhaseRule.patch; nil when the pattern has no plan for the venue, pos is off its run, the run plays no
--     entry of it or pos is before its first stage
--   PatternSlot.stageIndexAt(pattern, venue, pos, reduceMotion) -> number
--     stageAt's stage's index in its list (0: none)
--   PatternSlot.sectionBeat(run, beat, reduceMotion, barBeats, reversed) -> number
--     the beat of the section the pattern reads at a beat of the track (the reversal above)
--   PatternSlot.atBeats(at, sectionBeats) -> number
--     an At's beats from the section's start, for a section sectionBeats long
--   PatternSlot.leadOf(stage) -> LayerPlan?
--     the stage's first lead layer's first plan: the order, rule and grid a Support plan without its own takes
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_patternslot.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.PatternSlot. Mirror of studio/club/client/Show/Coord/PatternSlot.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local LaserNames = require("../Laser/LaserNames")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type Variant = CoordTypes.Variant
type LayerPlan = CoordTypes.LayerPlan
type SectionEntry = CoordTypes.SectionEntry
type At = CoordTypes.At
type Grid = CoordTypes.Grid
type SongRun = CoordTypes.SongRun

local PARITY = CoordNames.Parity
local WHITE = LaserNames.Colour.White
-- a lap's step count is whole within floating-point rounding
local ROUNDING = 1e-9
local HALF = 1 / 2

local PatternSlot = {}

-- whether a name is one of a frozen name table's values
local function named<V>(names: { [string]: V }, value: unknown): boolean
	if value == nil then
		return false
	end
	for _, v in names do
		if v == value then
			return true
		end
	end
	return false
end

local function finite(x: number?): boolean
	return x ~= nil and x == x and x ~= math.huge and x ~= -math.huge
end

local function isShare(x: number?): boolean
	return x ~= nil and finite(x) and x >= 0 and x <= 1
end

local function whole(x: number?): boolean
	return x ~= nil and finite(x) and x == math.floor(x)
end

local function positive(x: number?): boolean
	return x ~= nil and finite(x) and x > 0
end

local function validAt(at: At?): boolean
	return at == nil or (isShare(at.share) and finite(at.beats))
end

local function validSkips(grid: Grid): boolean
	local every, cycles = grid.skipEvery, grid.skipCycles
	if every ~= nil and not (whole(every) and every >= 1) then
		return false
	end
	if cycles == nil then
		return true
	end
	if every == nil then
		return false
	end
	for _, c in cycles do
		if not (whole(c) and c >= 0 and c < every) then
			return false
		end
	end
	return true
end

local function validGrid(grid: Grid?): boolean
	if grid == nil then
		return true
	end
	local step, lap = grid.stepBeats, grid.lapBeats
	if not (positive(step) and positive(lap)) then
		return false
	end
	local steps = lap / step
	if math.abs(steps - math.floor(steps + HALF)) > ROUNDING then
		return false
	end
	local offset, fire = grid.offsetBeats, grid.fireBeats
	if (offset ~= nil and not (finite(offset) and offset >= 0)) or (fire ~= nil and not positive(fire)) then
		return false
	end
	return validSkips(grid)
end

local function validSteps(steps: { number }?): boolean
	if steps == nil then
		return true
	end
	if #steps == 0 then
		return false
	end
	for _, v in steps do
		if not isShare(v) then
			return false
		end
	end
	return true
end

local function validRule(rule: CoordTypes.PhaseRule?): boolean
	if rule == nil then
		return true
	end
	return named(CoordNames.Rule, rule.kind)
		and (rule.pointerMode == nil or named(CoordNames.PointerMode, rule.pointerMode))
		and (rule.halves == nil or named(CoordNames.Order, rule.halves))
		and (rule.span == nil or positive(rule.span))
		and (rule.pointers == nil or (whole(rule.pointers) and (rule.pointers :: number) >= 1))
end

local function validColours(colours: CoordTypes.Colours, reduced: boolean): boolean
	if not named(LaserNames.Colour, colours.base) or (reduced and colours.base == WHITE) then
		return false
	end
	local hot = colours.hot
	if hot ~= nil then
		for _, c in hot do
			if not named(LaserNames.Colour, c) or (reduced and c == WHITE) then
				return false
			end
		end
	end
	return colours.swapBeats == nil or positive(colours.swapBeats)
end

local function validLevels(levels: CoordTypes.Levels): boolean
	return isShare(levels.base)
		and (levels.hot == nil or isShare(levels.hot))
		and (levels.tail == nil or isShare(levels.tail))
		and (levels.risePerBar == nil or finite(levels.risePerBar))
		and validAt(levels.rampOver)
		and (levels.fadeBeats == nil or (finite(levels.fadeBeats) and (levels.fadeBeats :: number) >= 0))
		and validSteps(levels.steps)
end

local function validHeads(heads: CoordTypes.HeadPlan?): boolean
	if heads == nil then
		return true
	end
	if #heads.looks == 0 or not (whole(heads.holdBars) and heads.holdBars >= 1) then
		return false
	end
	for _, look in heads.looks do
		if not named(CoordNames.HeadLook, look) then
			return false
		end
	end
	return named(CoordNames.Move, heads.move.kind) and validAt(heads.move.window) and validAt(heads.move.land)
end

-- the most a plan's level may rise a beat under REDUCE MOTION: a fade from dark to full over fadeBeats (the spec's "no
-- level rise faster than a 4-beat fade", Kit.ShowCoord.Grid.ReduceFadeBeats)
local function riseLimit(fadeBeats: number): number
	return 1 / fadeBeats
end

-- the steepest rise a beat of a step table read one value a step (the wrap from the last value to the first included)
local function steepest(steps: { number }, scale: number, stepBeats: number): number
	local most = 0
	for k, v in steps do
		local nextValue = steps[k % #steps + 1]
		most = math.max(most, (nextValue - v) * scale / stepBeats)
	end
	return most
end

-- whether a REDUCE MOTION plan is still enough (the header): not a strobe that lights, no white, and no level rise faster
-- than riseLimit: no fire (a jump from base to a higher hot on a grid), no rise a bar, no step from one step-table value to
-- the next, no ramp, and for a plan that starts after its section's start (its own start, or a later stage's) no snap
-- on or fade in steeper than the limit
local function stillEnough(plan: LayerPlan, fadeBeats: number, opening: boolean): boolean
	local levels = plan.levels
	local base = levels.base
	local hot = if levels.hot ~= nil then levels.hot else base
	local top = math.max(base, hot)
	local limit = riseLimit(fadeBeats)
	if plan.layer == CoordNames.Layer.Strobes and plan.role ~= CoordNames.Role.Dark and top > 0 then
		return false
	end
	if plan.role == CoordNames.Role.Dark or top <= 0 then
		return true
	end
	if levels.risePerBar ~= nil and levels.risePerBar > 0 then
		return false
	end
	local grid, steps = plan.grid, levels.steps
	if grid ~= nil and steps ~= nil then
		if steepest(steps, hot - base, grid.stepBeats) > limit then
			return false
		end
	elseif grid ~= nil and hot > base then
		return false
	end
	local ramp = levels.rampOver
	if ramp ~= nil and ramp.share == 0 and hot > base and (ramp.beats <= 0 or (hot - base) / ramp.beats > limit) then
		return false
	end
	local own = plan.start
	if opening and (own == nil or (own.share == 0 and own.beats <= 0)) then
		return true
	end
	local fade = levels.fadeBeats
	local start = if ramp ~= nil then base else top
	return start <= 0 or (fade ~= nil and fade > 0 and start / fade <= limit)
end

local function validPlan(plan: LayerPlan, reduced: boolean, fadeBeats: number, opening: boolean): boolean
	if not (named(CoordNames.Layer, plan.layer) and named(CoordNames.Role, plan.role)) then
		return false
	end
	if plan.order ~= nil and not named(CoordNames.Order, plan.order) then
		return false
	end
	if reduced and not stillEnough(plan, fadeBeats, opening) then
		return false
	end
	return validRule(plan.rule)
		and validGrid(plan.grid)
		and validLevels(plan.levels)
		and validColours(plan.colours, reduced)
		and validSteps(plan.lookSteps)
		and validAt(plan.start)
		and validAt(plan.stop)
		and validHeads(plan.heads)
end

local function validStages(stages: { Stage }, reduced: boolean, fadeBeats: number): boolean
	if #stages == 0 then
		return false
	end
	for _, stage in stages do
		if not validAt(stage.start) then
			return false
		end
		for _, layer in stage.lead do
			if not named(CoordNames.Layer, layer) then
				return false
			end
		end
		for _, plan in stage.plans do
			local opening = stage.start.share == 0 and stage.start.beats <= 0
			if not validPlan(plan, reduced, fadeBeats, opening) then
				return false
			end
		end
	end
	return true
end

local function validVariants(variants: CoordTypes.Variants?): boolean
	if variants == nil then
		return true
	end
	if not whole(variants.offset) or #variants.list == 0 then
		return false
	end
	for _, v in variants.list do
		local patch = v.patch
		if patch.kind ~= nil and not named(CoordNames.Rule, patch.kind) then
			return false
		end
		if patch.halves ~= nil and not named(CoordNames.Order, patch.halves) then
			return false
		end
		if patch.pointerMode ~= nil and not named(CoordNames.PointerMode, patch.pointerMode) then
			return false
		end
	end
	return true
end

local function validEntry(entry: SectionEntry, fadeBeats: number): boolean
	if not named(CoordNames.Section, entry.section) or (entry.parity ~= nil and not named(PARITY, entry.parity)) then
		return false
	end
	for _, plan in entry.venues do
		if not (validStages(plan.stages, false, fadeBeats) and validStages(plan.reduced, true, fadeBeats)) then
			return false
		end
	end
	return true
end

function PatternSlot.check(pattern: Pattern, fadeBeats: number): Outcome<Pattern>
	local landing = pattern.landing
	local ok = positive(fadeBeats)
		and pattern.name ~= ""
		and #pattern.entries > 0
		and finite(landing.base)
		and landing.base >= 0
		and finite(landing.hot)
		and landing.hot >= 0
		and validVariants(pattern.variants)
	for _, entry in pattern.entries do
		ok = ok and validEntry(entry, fadeBeats)
	end
	if not ok then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	return { ok = true, value = pattern }
end

function PatternSlot.entryOf(pattern: Pattern, run: SongRun): SectionEntry?
	local odd = run.phrase % 2 == 1
	for _, entry in pattern.entries do
		if entry.section == run.section then
			local parity = entry.parity
			if parity == nil or (parity == PARITY.Odd) == odd then
				return entry
			end
		end
	end
	return nil
end

function PatternSlot.pick(patterns: { Pattern }, run: SongRun): Pattern?
	if run.held or run.section == CoordNames.Section.Between then
		return nil
	end
	for _, pattern in patterns do
		if PatternSlot.entryOf(pattern, run) ~= nil then
			return pattern
		end
	end
	return nil
end

function PatternSlot.variant(pattern: Pattern, playlistIndex: number): Variant?
	local variants = pattern.variants
	if variants == nil or #variants.list == 0 then
		return nil
	end
	local list = variants.list
	return list[(playlistIndex + variants.offset) % #list + 1]
end

function PatternSlot.atBeats(at: At, sectionBeats: number): number
	return at.share * sectionBeats + at.beats
end

function PatternSlot.sectionBeat(
	run: SongRun,
	beat: number,
	reduceMotion: boolean,
	barBeats: number,
	reversed: boolean
): number
	local into = beat - run.sectionStartBeat
	if not reversed then
		return into
	end
	local length = run.sectionEndBeat - run.sectionStartBeat
	if reduceMotion then
		return math.max(0, length - into)
	end
	-- bar for bar: bar k of n plays bar n + 1 - k from its start
	local bars = math.max(1, math.floor(length / barBeats + HALF))
	local k = math.clamp(math.floor(into / barBeats), 0, bars - 1)
	return (bars - 1 - k) * barBeats
end

-- the entry's plan for venue and the stage list it plays, when pos is on a run the pattern plays
local function stagesAt(
	pattern: Pattern,
	venue: string,
	pos: CoordTypes.SongPos,
	reduceMotion: boolean
): ({ Stage }?, SectionEntry?)
	local run = pos.run
	if run == nil or pos.beat < run.startBeat or pos.beat >= run.endBeat then
		return nil, nil
	end
	local entry = PatternSlot.entryOf(pattern, run)
	if entry == nil then
		return nil, nil
	end
	local plan = entry.venues[venue]
	if plan == nil then
		return nil, nil
	end
	return if reduceMotion then plan.reduced else plan.stages, entry
end

function PatternSlot.stageIndexAt(
	pattern: Pattern,
	venue: string,
	pos: CoordTypes.SongPos,
	reduceMotion: boolean
): number
	local stages, entry = stagesAt(pattern, venue, pos, reduceMotion)
	if stages == nil or entry == nil then
		return 0
	end
	local run = pos.run :: SongRun
	local length = run.sectionEndBeat - run.sectionStartBeat
	local into = pos.beat - run.sectionStartBeat
	local reversed = entry.reversed == true
	-- reversed: the stage of the mirrored beat, holding whole bars (the header)
	local at = if reversed then length - into else into
	local found = 0
	for i, stage in stages do
		local start = PatternSlot.atBeats(stage.start, length)
		if start < at or (not reversed and start == at) then
			found = i
		end
	end
	return found
end

function PatternSlot.stageAt(pattern: Pattern, venue: string, pos: CoordTypes.SongPos, reduceMotion: boolean): Stage?
	local k = PatternSlot.stageIndexAt(pattern, venue, pos, reduceMotion)
	if k == 0 then
		return nil
	end
	local stages = stagesAt(pattern, venue, pos, reduceMotion)
	return if stages ~= nil then stages[k] else nil
end

function PatternSlot.leadOf(stage: Stage): LayerPlan?
	local lead = stage.lead[1]
	if lead == nil then
		return nil
	end
	for _, plan in stage.plans do
		if plan.layer == lead then
			return plan
		end
	end
	return nil
end

return table.freeze(PatternSlot)
