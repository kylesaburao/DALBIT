--!strict
-- CoordResolve: the pattern slot's runtime resolver, one per venue (brief 85 items 4 and 7). Each frame it maps the song
-- read (SongGrid's SongPos), the track's place in its venue's Kit playlist and REDUCE MOTION to every layer's
-- instructions: per fixture a level, a colour role, an accent share, whether it is in a fire and the beat that fire
-- began, the look's moving value, and for heads the named look. Each delivery path's owner reads its layer from the
-- frame (PatternSlot's header lists them); a layer the stage has no plan for is inactive and its path keeps its own.
-- frame gives nil when no pattern plays, and the caller then runs every path as it would with no coordination layer.
--
-- The rules (PatternSlot's, with the lasers builder's settled semantics):
--   - one time origin: the run's start (the section's first bar in the run), or a plan's own start when it has one
--     (RISER's iris and glide count from the section's start in every stage). Grids, step tables, HeadPlan.holdBars and
--     hot colour laps count from it; a reversed entry reads PatternSlot.sectionBeat's mirrored beat
--   - a plan plays from its stage's start, or its own start (an At from the section's start) when that is later, to its
--     stop (the next stage's start, or the section's end, when nil). A plan whose stop is past its stage's end keeps
--     playing in later stages that have no plan for its layer. A plan with afterBuild set plays only when the run's
--     afterBuild matches
--   - roles: Dark is off, though a dark heads plan with a look keeps aiming at it (RISER's black beat at Meet); Hold is
--     levels.base, still; Lead and Support fire on their grid (a Support plan with no order,
--     rule or grid takes the stage's lead plan's, PatternSlot.leadOf); a plan with no grid holds its base level
--   - the phase rule's rank and count are the order's own (a fixture's first group's 0-based rank among all the order's
--     groups, every layer's); plan.groups picks among the plan layer's own groups of the order (groupsFrom, numbered
--     1.. as FixtureOrders.groupsOf numbers them; all when nil), and rankSteps runs parallel to the picked groups (each
--     one's 0-based firing step in a lap, in place of the rule's place; the grid, fire length, latch and skips still
--     apply)
--   - a step table (levels.steps) reads steps[(step - place * #steps) mod #steps] for the member's place; the level is
--     base + (hot - base) * value, or with colours.mixBySteps the level stays base and the value is the accent's share.
--     lookSteps gives the look's value the same way, at the member's own place (each group its own lag), or stretched
--     over lookSpan from the plan's start, the last held
--   - a fire: PhaseRule.step's (bounce and the mirror pointer's return leg by the rule, skipCycles by the grid), and
--     with the rule's halves only the half the cycle's parity names, by the halves order's ranks (a site in both halves
--     fires in both; bothHalves: every half). A member in a fire shows hot (its
--     colour hot[cycle mod #hot + 1]); the step after shows tail; else base. A fire's beat is the step it began on,
--     snapped to the finest grid (Kit.ShowCoord.Grid.StepBeats) from its origin (a reversed entry's: its bar's line),
--     never before the plan's own start (a fire the grid ran on from earlier begins as the plan plays).
--     Under REDUCE MOTION nothing fires (a step table still steps)
--   - level shaping from the plan's start: risePerBar gives min(hot, base + risePerBar * bars started), so the first
--     bar already takes one rise, rampOver moves base to hot evenly,
--     fadeBeats fades in; colours.swapBeats swaps the base between hero and accent
--   - two plans on one fixture: the higher level shows, the later plan's colour on a tie
--   - the heads' looks: a HeadPlan's looks follow in turn, each held holdBars bars from the time origin, each move
--     landing on the next look's bar line; with move.land, a one-off move: the first look until land (from the plan's
--     start), then the last look held. headLook is the current look, headNext the one the next move lands on (nil: no
--     move to come; a reversed entry holds its current look), headLandBeat the track beat it lands on, headWindow the
--     move's window in beats (move.window) and headKind its kind (move.kind)
--   - the heads' handover (brief 85 round 2, the director's ruling on the spec's dark-change rule, INDEX.md item 6): in
--     the last hold of a run whose next run follows it directly and plays a pattern, when the next run's first look
--     differs from the look the heads would show on the line and one rule joins the current look to it (some pattern's
--     HeadPlan at the venue changes between the two with a lit move), the move to come is that move instead: it lands on
--     the run's end with that plan's window and kind, so the heads sweep lit into the next pattern's look. Looks no
--     rule joins stay as they are, and CoordVenueHeads makes the change dark after the line
--   - looks: each plan with a look adds its figure and beams to LayerOut.looks once a frame, and each fixture's lookOf
--     names the look of the plan that shows on it (0: none), so several figures on disjoint lasers compose; two lit
--     plans of one figure on one laser (BURST's halves A and B on beats 1 and 3) name a look of that figure with the
--     union of their beams (one table per pair, kept on the resolver), at the higher level and its colour as above
--     (LaserCoordOverlap finds such plans whose levels or colours could differ)
--   - a held run (a short section) and between hold the last frame shown, its fires off; nil when none was shown.
--     A held run holds only the look before it in the song: the frame before resolved this run or the run ending where
--     it starts (runs tile the track), so a seek or a mid-track join into it shows nothing held from elsewhere
--   - the variant (PatternSlot.variant at track's playlist index) patches each plan marked varies: its rule
--     (PhaseRule.patch) and its grid: lapBeats times lapScale, and skipCycles
-- API:
--   CoordResolve.groupsFrom(orders, layer, count) -> { [OrderName]: LayerGroups }
--     each order's groups holding one layer's fixtures (indices 1 .. count), each with its rank in the whole order,
--     and the order's group count
--   CoordResolve.new(input) -> Resolver
--     input: venue (a Kit.ShowVenues Id), patterns (each PatternSlot.check'd), counts (fixtures by layer), groups (by
--     layer, groupsFrom's), barBeats (Kit.ClubLife.BarBeats) and stepBeats (Kit.ShowCoord.Grid.StepBeats). It builds
--     every record a frame fills, so a frame allocates nothing
--   CoordResolve.track(r, playlistIndex)
--     the track's variants (its 0-based place in the venue's Kit playlist), for every pattern; once per track
--   CoordResolve.frame(r, pos, reduceMotion) -> Frame?
--     this frame's instructions in r.out (the same tables every frame), or nil (the header)
--   CoordResolve.laserFires(r, grid, reduceMotion) -> ({ Fire }, { Span })
--     the Lasers layer's fire onsets over a whole track (grid: SongGrid's), found by frame itself at every finest step
--     of every run: every fire a frame shows, at the beat it began on (its fireBeat) with every laser any frame shows in
--     it, sorted by beat, so the onsets the room's flash plan holds are the very fires the frames show; and the beat spans the
--     Lasers layer plays a pattern in. It resolves into a record of its own, so the frame the last frame call returned
--     (r.out, which a caller holds through the frame) and the held frame are as it found them
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_resolve.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordResolve. Mirror of studio/club/client/Show/Coord/CoordResolve.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local LaserNames = require("../Laser/LaserNames")
local PatternSlot = require("./PatternSlot")
local PhaseRule = require("./PhaseRule")
local SongGrid = require("./SongGrid")

type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type LayerPlan = CoordTypes.LayerPlan
type Grid = CoordTypes.Grid
type Rule = CoordTypes.PhaseRule
type SongPos = CoordTypes.SongPos
type SongRun = CoordTypes.SongRun
type Layer = CoordNames.Layer
type Colour = LaserNames.Colour

local ROLE = CoordNames.Role
local MOVE = CoordNames.Move
local HEADS = CoordNames.Layer.Heads
local POINTER_MODE = CoordNames.PointerMode
local COLOUR = LaserNames.Colour
local LASERS = CoordNames.Layer.Lasers
local HALF = 1 / 2
-- a fire's beat matches a scanned step within floating-point rounding
local ROUNDING = 1e-6

-- a look a plan draws: its figure (LayerPlan.look) and the figure's beams it lights (nil: every beam)
export type Look = { shape: string, beams: { number }? }

-- one layer's instructions (the header)
export type LayerOut = {
	active: boolean,
	count: number,
	level: { number },
	colour: { Colour },
	accentShare: { number },
	fire: { boolean },
	fireBeat: { number },
	value: { number },
	-- the looks the layer's plans draw this frame (looks[1 .. lookCount]) and each fixture's (an index into them; 0: none)
	looks: { Look },
	lookCount: number,
	lookOf: { number },
	heads: CoordTypes.HeadPlan?,
	headLook: CoordNames.HeadLookName?,
	-- with heads: the look the next move lands on (nil: none), the track beat it lands on and its window in beats
	headNext: CoordNames.HeadLookName?,
	headLandBeat: number,
	headWindow: number,
	headKind: CoordNames.MoveKind?,
}

export type Frame = {
	pattern: string,
	stage: number,
	lead: { Layer },
	variant: string?,
	held: boolean,
	layers: { [Layer]: LayerOut },
	landing: CoordTypes.LandingLevels,
}

export type Input = {
	venue: string,
	patterns: { Pattern },
	counts: { [Layer]: number },
	groups: { [Layer]: { [CoordNames.OrderName]: LayerGroups } },
	barBeats: number,
	stepBeats: number,
}

-- one layer's own groups of an order (FixtureOrders.groupsOf's numbering): each with its group's 0-based rank in the
-- whole order and its members (the layer's fixture indices), and the order's group count
export type LayerGroup = { rank: number, members: { number } }
export type LayerGroups = { count: number, groups: { LayerGroup } }

-- a laser fire onset over the track: its beat and the lasers (emitter indices) whose fire begins there
export type Fire = { beat: number, emitters: { number } }
export type Span = { startBeat: number, endBeat: number }

-- a plan's resolved addressing and timing for one track: each addressed fixture's order rank (0-based; nil: not
-- addressed) and its slot in the plan's covered groups (rankSteps' index), the order's count, each fixture's sides of
-- the halves order (a mask: bit 1 the order's rank 0 group, bit 2 its rank 1 group), and the effective rule and grid
type Resolved = {
	rank: { [number]: number },
	slot: { [number]: number },
	count: number,
	halfOf: { [number]: number }?,
	rule: Rule?,
	grid: Grid?,
}

-- the index of a look (a figure and its beams) among the layer's looks this frame, added when new; its record reused
local function lookIndex(layer: LayerOut, shape: string, beams: { number }?): number
	for k = 1, layer.lookCount do
		local look = layer.looks[k]
		if look.shape == shape and look.beams == beams then
			return k
		end
	end
	local k = layer.lookCount + 1
	layer.lookCount = k
	local look = layer.looks[k]
	if look == nil then
		layer.looks[k] = { shape = shape, beams = beams }
	else
		look.shape, look.beams = shape, beams
	end
	return k
end

-- the beams two looks of one figure light together (nil: every beam), one table per pair (made on its first use)
local function unionBeams(r: Resolver, a: { number }?, b: { number }?): { number }?
	if a == nil or b == nil then
		return nil
	end
	local byA = r.unions[a]
	if byA == nil then
		byA = {}
		r.unions[a] = byA
	end
	local made = byA[b]
	if made == nil then
		local joined = table.clone(a)
		for _, k in b do
			if table.find(joined, k) == nil then
				table.insert(joined, k)
			end
		end
		table.sort(joined)
		byA[b] = joined
		made = joined
	end
	return made
end

-- the look fixture i shows when look (lit at level) joins the look it already shows: the union look of one figure
-- when both are lit (the header), else 0
local function joinedLook(r: Resolver, layer: LayerOut, i: number, look: number, level: number): number
	local was = layer.lookOf[i]
	if look <= 0 or was <= 0 or was == look or level <= 0 or layer.level[i] <= 0 then
		return 0
	end
	local prev, mine = layer.looks[was], layer.looks[look]
	if prev.shape ~= mine.shape then
		return 0
	end
	return lookIndex(layer, mine.shape, unionBeams(r, prev.beams, mine.beams))
end

-- the frame's time for a plan
type Clock = {
	t: number,
	sinceStart: number,
	sectionBeats: number,
	-- the run's start in section beats, and the track beat t counts from
	runOffset: number,
	origin: number,
	-- a reversed entry, and the track beat of the bar holding the frame (a reversed fire's beat)
	reversed: boolean,
	barStart: number,
	reduceMotion: boolean,
}

export type Resolver = {
	input: Input,
	out: Frame,
	-- laserFires' own frame record, so its scan never writes the frame a caller holds (r.out)
	scanOut: Frame,
	shown: boolean,
	-- the run of the frame before (nil: none, or off the track's runs), for a held run's look before it
	lastRun: SongRun?,
	variants: { [Pattern]: CoordTypes.Variant? },
	resolved: { [LayerPlan]: Resolved },
	-- the union of two looks' beams, by the pair's beam lists (made once)
	unions: { [{ number }]: { [{ number }]: { number } } },
	-- a frame's record for laserFires' scan, and the frame's clock
	scan: SongPos,
	clock: Clock,
	-- the looks one rule joins at the venue: each lit HeadPlan move of its patterns, both ways (the header)
	joins: { [CoordNames.HeadLookName]: { [CoordNames.HeadLookName]: CoordTypes.HeadMove } },
	-- each run's first heads look (look nil: none), once per run and REDUCE MOTION
	firstLooks: { [boolean]: { [SongRun]: { look: CoordNames.HeadLookName? } } },
}

local CoordResolve = {}

function CoordResolve.groupsFrom(
	orders: CoordTypes.Orders,
	layer: Layer,
	count: number
): { [CoordNames.OrderName]: LayerGroups }
	local out: { [CoordNames.OrderName]: LayerGroups } = {}
	for name, order in orders do
		local groups: { LayerGroup } = {}
		for k, group in order.groups do
			local mine: { number } = {}
			for _, ref in group do
				if ref.layer == layer and ref.index >= 1 and ref.index <= count then
					table.insert(mine, ref.index)
				end
			end
			if #mine > 0 then
				table.insert(groups, { rank = k - 1, members = mine })
			end
		end
		out[name] = { count = #order.groups, groups = groups }
	end
	return out
end

local function newLayer(count: number): LayerOut
	return {
		active = false,
		count = count,
		level = table.create(count, 0),
		colour = table.create(count, COLOUR.Hero),
		accentShare = table.create(count, 0),
		fire = table.create(count, false),
		fireBeat = table.create(count, 0),
		value = table.create(count, 0),
		looks = {},
		lookCount = 0,
		lookOf = table.create(count, 0),
		heads = nil,
		headLook = nil,
		headNext = nil,
		headLandBeat = 0,
		headWindow = 0,
		headKind = nil,
	}
end

-- the looks one rule joins at venue (the header): every pair a lit HeadPlan move of the patterns changes between
local function joinsOf(
	patterns: { Pattern },
	venue: string
): { [CoordNames.HeadLookName]: { [CoordNames.HeadLookName]: CoordTypes.HeadMove } }
	local out: { [CoordNames.HeadLookName]: { [CoordNames.HeadLookName]: CoordTypes.HeadMove } } = {}
	local function join(a: CoordNames.HeadLookName, b: CoordNames.HeadLookName, move: CoordTypes.HeadMove)
		if a ~= b then
			out[a] = out[a] or {}
			out[b] = out[b] or {}
			out[a][b] = out[a][b] or move
			out[b][a] = out[b][a] or move
		end
	end
	local function stagesOf(stages: { Stage })
		for _, stage in stages do
			for _, p in stage.plans do
				local heads = p.heads
				local kind = if heads ~= nil then heads.move.kind else nil
				if heads ~= nil and kind ~= MOVE.Dark and kind ~= MOVE.Snap then
					local looks = heads.looks
					for k = 1, #looks - 1 do
						join(looks[k], looks[k + 1], heads.move)
					end
					join(looks[#looks], looks[1], heads.move)
				end
			end
		end
	end
	for _, pattern in patterns do
		for _, entry in pattern.entries do
			local plan = entry.venues[venue]
			if plan ~= nil then
				stagesOf(plan.stages)
				stagesOf(plan.reduced)
			end
		end
	end
	return out
end

-- an empty frame record with a layer of each count
local function newFrame(counts: { [Layer]: number }): Frame
	local layers: { [Layer]: LayerOut } = {}
	for layer, count in counts do
		layers[layer] = newLayer(count)
	end
	return {
		pattern = "",
		stage = 0,
		lead = {},
		variant = nil,
		held = false,
		layers = layers,
		landing = { base = 0, hot = 0 },
	}
end

function CoordResolve.new(input: Input): Resolver
	local r: Resolver = {
		input = input,
		out = newFrame(input.counts),
		scanOut = newFrame(input.counts),
		shown = false,
		lastRun = nil,
		variants = {},
		resolved = {},
		unions = {},
		scan = SongGrid.newPos(),
		joins = joinsOf(input.patterns, input.venue),
		firstLooks = { [true] = {}, [false] = {} },
		clock = {
			t = 0,
			sinceStart = 0,
			sectionBeats = 0,
			runOffset = 0,
			origin = 0,
			reversed = false,
			barStart = 0,
			reduceMotion = false,
		},
	}
	CoordResolve.track(r, 0)
	return r
end

-- the stage's lead plan's field for a Support plan without its own
local function inherit(plan: LayerPlan, lead: LayerPlan?): (string?, Rule?, Grid?)
	local order, rule, grid = plan.order, plan.rule, plan.grid
	if plan.role == ROLE.Support and lead ~= nil and lead ~= plan then
		order = if order ~= nil then order else lead.order
		rule = if rule ~= nil then rule else lead.rule
		grid = if grid ~= nil then grid else lead.grid
	end
	return order, rule, grid
end

-- each fixture's order rank and covered slot in a plan (the header); every fixture at rank 0 of 1 with no order
local function ranksOf(
	groups: LayerGroups?,
	covered: { number }?,
	count: number
): ({ [number]: number }, { [number]: number }, number)
	local rank: { [number]: number } = {}
	local slot: { [number]: number } = {}
	if groups == nil then
		for i = 1, count do
			rank[i], slot[i] = 0, 1
		end
		return rank, slot, 1
	end
	local picks: { number } = {}
	if covered ~= nil then
		picks = covered
	else
		for g = 1, #groups.groups do
			picks[g] = g
		end
	end
	for j, g in picks do
		local group = groups.groups[g]
		if group ~= nil then
			for _, i in group.members do
				if rank[i] == nil then
					rank[i], slot[i] = group.rank, j
				end
			end
		end
	end
	return rank, slot, math.max(1, groups.count)
end

local function patchedGrid(grid: Grid?, patch: CoordTypes.RulePatch?): Grid?
	if grid == nil or patch == nil or (patch.lapScale == nil and patch.skipCycles == nil) then
		return grid
	end
	local g = table.clone(grid)
	if patch.lapScale ~= nil then
		g.lapBeats = grid.lapBeats * patch.lapScale
	end
	if patch.skipCycles ~= nil then
		g.skipCycles = patch.skipCycles
	end
	return table.freeze(g)
end

local function resolve(r: Resolver, plan: LayerPlan, lead: LayerPlan?, variant: CoordTypes.Variant?): Resolved
	local input = r.input
	local count = input.counts[plan.layer] or 0
	local byOrder = input.groups[plan.layer] or {}
	local order, rule, grid = inherit(plan, lead)
	local varies = plan.varies == true or (plan.role == ROLE.Support and lead ~= nil and lead.varies == true)
	local patch = if varies and variant ~= nil then variant.patch else nil
	if rule ~= nil and patch ~= nil then
		local halves = rule.halves
		rule = PhaseRule.patch(rule, patch)
		if plan.bothHalves == true and halves ~= (rule :: Rule).halves then
			local kept = table.clone(rule :: Rule)
			kept.halves = halves
			rule = table.freeze(kept)
		end
	end
	if plan.bothHalves == true and rule ~= nil and rule.halves ~= nil then
		local kept = table.clone(rule)
		kept.halves = nil
		rule = table.freeze(kept)
	end
	grid = patchedGrid(grid, patch)
	local rank, slot, n = ranksOf(if order ~= nil then byOrder[order] else nil, plan.groups, count)
	local halfOf: { [number]: number }? = nil
	if rule ~= nil and rule.halves ~= nil then
		local halves = byOrder[rule.halves]
		if halves ~= nil then
			-- each fixture's sides as a mask, by its groups' ranks in the whole halves order (rank 0 the first side's
			-- bit, rank 1 the second's): a site on the line, in both groups, fires in both halves
			local map: { [number]: number } = {}
			for _, group in halves.groups do
				local bit = bit32.lshift(1, group.rank % 2)
				for _, i in group.members do
					map[i] = bit32.bor(map[i] or 0, bit)
				end
			end
			halfOf = map
		end
	end
	return {
		rank = rank,
		slot = slot,
		count = n,
		halfOf = halfOf,
		rule = rule,
		grid = grid,
	}
end

function CoordResolve.track(r: Resolver, playlistIndex: number)
	table.clear(r.resolved)
	table.clear(r.variants)
	for _, known in r.firstLooks do
		table.clear(known)
	end
	for _, pattern in r.input.patterns do
		local variant = PatternSlot.variant(pattern, playlistIndex)
		r.variants[pattern] = variant
		for _, entry in pattern.entries do
			local plan = entry.venues[r.input.venue]
			if plan ~= nil then
				for _, stages in { plan.stages, plan.reduced } do
					for _, stage in stages do
						local lead = PatternSlot.leadOf(stage)
						for _, p in stage.plans do
							r.resolved[p] = resolve(r, p, lead, variant)
						end
					end
				end
			end
		end
	end
	r.shown, r.lastRun = false, nil
end

-- a step table's value for a member at place, at step g
local function stepValue(steps: { number }, place: number, g: number): number
	local n = #steps
	local k = (g - math.floor(place * n + HALF)) % n
	return steps[k + 1]
end

-- whether a member at place fires at t (beats from the run's start) on the plan's grid and, with the rule's halves,
-- in the half the cycle's parity names; and the steps since it last fired
local function firesAt(res: Resolved, place: number, half: number?, t: number): (boolean, number)
	local grid = res.grid :: Grid
	local rule = res.rule
	local bounce = rule ~= nil and rule.bounce == true
	local mirror = rule ~= nil and rule.pointerMode == POINTER_MODE.Mirror
	local fires, since = PhaseRule.step(grid, place, t, bounce, mirror)
	if fires and half ~= nil and bit32.band(half, bit32.lshift(1, PhaseRule.cycle(grid, t) % 2)) == 0 then
		return false, math.huge
	end
	return fires, since
end

-- the beat (from the run's start) of the step the member's fire began on, t inside the fire: never before the plan's
-- own start (from, in t's terms), where a fire the grid ran on from earlier begins as the plan plays
local function fireStart(res: Resolved, place: number, half: number?, t: number, from: number): number
	local grid = res.grid :: Grid
	local step = grid.stepBeats
	local offset = grid.offsetBeats or 0
	local at = math.floor((t - offset) / step) * step + offset
	if grid.latch == true then
		local steps = math.max(1, math.floor(grid.lapBeats / step + HALF))
		return math.max(offset + (math.floor(place * steps + HALF) % steps) * step, from)
	end
	-- a fire that runs on from the step before (a fire longer than a step) began there: walk back while the member is
	-- still firing at the end of the step before
	local fire = math.max(1, math.ceil((grid.fireBeats or step) / step))
	for _ = 1, fire do
		if at - step < offset or not firesAt(res, place, half, at - ROUNDING) then
			break
		end
		at -= step
	end
	return math.max(at, from)
end

-- the place of fixture i in a plan: its covered slot's rankSteps step, else the rule's place of its order rank
local function placeOf(plan: LayerPlan, res: Resolved, i: number, run: SongRun): number
	local rank = res.rank[i]
	local rankSteps = plan.rankSteps
	local grid = res.grid
	if rankSteps ~= nil and grid ~= nil then
		local s = rankSteps[res.slot[i]] or 0
		return (s * grid.stepBeats / grid.lapBeats) % 1
	end
	local rule = res.rule
	if rule == nil then
		return 0
	end
	return PhaseRule.place(rule, rank, res.count, run.run)
end

-- the plan's base level shaped from the plan's start (the header), and its hot level
local function shaped(plan: LayerPlan, sinceStart: number, sectionBeats: number, barBeats: number): (number, number)
	local levels = plan.levels
	local base = levels.base
	local hot = if levels.hot ~= nil then levels.hot else base
	local rise = levels.risePerBar
	if rise ~= nil then
		base = math.min(hot, base + rise * (math.floor(sinceStart / barBeats) + 1))
	end
	local ramp = levels.rampOver
	if ramp ~= nil then
		local span = PatternSlot.atBeats(ramp, sectionBeats)
		local share = if span > 0 then math.clamp(sinceStart / span, 0, 1) else 1
		base = levels.base + (hot - levels.base) * share
	end
	local fade = levels.fadeBeats
	if fade ~= nil and fade > 0 then
		local share = math.clamp(sinceStart / fade, 0, 1)
		base *= share
		hot *= share
	end
	return base, hot
end

-- the plan's base colour at t (its swap)
local function baseColour(colours: CoordTypes.Colours, t: number): Colour
	local swap = colours.swapBeats
	if swap == nil or math.floor(t / swap) % 2 == 0 then
		return colours.base
	end
	return if colours.base == COLOUR.Hero then COLOUR.Accent else COLOUR.Hero
end

-- the look's value for a member at place (lookSteps, or stretched over lookSpan)
local function lookValue(
	plan: LayerPlan,
	grid: Grid?,
	place: number,
	t: number,
	sinceStart: number,
	sectionBeats: number
): number
	local steps = plan.lookSteps
	if steps == nil then
		return 0
	end
	local span = plan.lookSpan
	if span ~= nil then
		local beats = PatternSlot.atBeats(span, sectionBeats)
		local k = if beats > 0 then math.floor(math.clamp(sinceStart / beats, 0, 1) * #steps) else #steps
		return steps[math.clamp(k + 1, 1, #steps)]
	end
	local stepBeats = if grid ~= nil then grid.stepBeats else 1
	return stepValue(steps, place, math.floor(t / stepBeats))
end

-- the heads' look schedule on layer (the header): the current look, and the next one with the track beat its move lands
-- on and its window; none next for one look, after a one-off move has landed, and in a reversed entry
local function headSchedule(heads: CoordTypes.HeadPlan, layer: LayerOut, clock: Clock, barBeats: number)
	local looks, move = heads.looks, heads.move
	local land = move.land
	layer.headWindow = PatternSlot.atBeats(move.window, clock.sectionBeats)
	layer.headKind = move.kind
	if land ~= nil then
		-- a one-off move from the plan's start: the first look until it lands, then the last held
		local landAt = PatternSlot.atBeats(land, clock.sectionBeats)
		local landed = clock.sinceStart >= landAt
		layer.headLook = if landed then looks[#looks] else looks[1]
		layer.headNext = if landed or clock.reversed then nil else looks[#looks]
		layer.headLandBeat = clock.origin + clock.t - clock.sinceStart + landAt
		return
	end
	local hold = heads.holdBars * barBeats
	local k = math.floor(clock.t / hold)
	layer.headLook = looks[k % #looks + 1]
	layer.headNext = if #looks > 1 and not clock.reversed then looks[(k + 1) % #looks + 1] else nil
	layer.headLandBeat = clock.origin + (k + 1) * hold
end

-- one plan on its layer's fixtures
local function apply(r: Resolver, plan: LayerPlan, layer: LayerOut, clock: Clock, run: SongRun)
	local res = r.resolved[plan]
	if res == nil then
		return
	end
	local dark = plan.role == ROLE.Dark
	local base, hot = shaped(plan, clock.sinceStart, clock.sectionBeats, r.input.barBeats)
	local grid = res.grid
	-- a step table moves under REDUCE MOTION too (its slow wave); only fires stop there
	local stepping = not dark and plan.role ~= ROLE.Hold and grid ~= nil
	local firing = stepping and not clock.reduceMotion
	local stepped = plan.levels.steps
	local hotColours = plan.colours.hot
	local colour: Colour = baseColour(plan.colours, clock.t)
	local mix = plan.colours.mixBySteps == true
	local look = 0
	if plan.look ~= nil then
		look = lookIndex(layer, plan.look, plan.beams)
	end
	for i = 1, layer.count do
		local rank = res.rank[i]
		if rank ~= nil then
			local level = if dark then 0 else base
			local c: Colour = colour
			local share, fire, fireBeat = 0, false, 0
			local place = if dark then 0 else placeOf(plan, res, i, run)
			if stepping and grid ~= nil and stepped ~= nil then
				local value =
					stepValue(stepped, place, math.floor((clock.t - (grid.offsetBeats or 0)) / grid.stepBeats))
				if mix then
					share = value
				else
					level = base + (hot - base) * value
				end
			elseif firing and grid ~= nil and plan.levels.hot ~= nil then
				local half = if res.halfOf ~= nil then res.halfOf[i] else nil
				local fires, since = firesAt(res, place, half, clock.t)
				if fires then
					level, fire = hot, true
					local start = fireStart(res, place, half, clock.t, clock.t - clock.sinceStart)
					local snapped = math.floor(start / r.input.stepBeats + HALF) * r.input.stepBeats
					-- a reversed entry holds each bar still: its fires begin on the bar's line
					fireBeat = if clock.reversed then clock.barStart else clock.origin + snapped
					if hotColours ~= nil and #hotColours > 0 then
						c = hotColours[PhaseRule.cycle(grid, clock.t) % #hotColours + 1]
					end
				elseif since == 1 and plan.levels.tail ~= nil then
					level = plan.levels.tail
				end
			end
			local joined = joinedLook(r, layer, i, look, level)
			if level >= layer.level[i] then
				layer.level[i], layer.colour[i], layer.accentShare[i] = level, c, share
				layer.fire[i], layer.fireBeat[i] = fire, fireBeat
				layer.value[i] = lookValue(plan, grid, place, clock.t, clock.sinceStart, clock.sectionBeats)
				layer.lookOf[i] = if joined > 0 then joined else look
			elseif joined > 0 then
				layer.lookOf[i] = joined
			end
		end
	end
	local heads = plan.heads
	if heads ~= nil then
		layer.heads = heads
		headSchedule(heads, layer, clock, r.input.barBeats)
	end
end

-- the plan's window in section beats, given its stage's and the next stage's starts, and its own start
-- (the plan's own start, nil with none: its stage's), clipped to its stage's start
local function window(
	plan: LayerPlan,
	stageStart: number,
	nextStart: number,
	sectionBeats: number
): (number, number, number?)
	local own = if plan.start ~= nil then PatternSlot.atBeats(plan.start, sectionBeats) else nil
	local from = if own ~= nil then math.max(stageStart, own) else stageStart
	local to = if plan.stop ~= nil then PatternSlot.atBeats(plan.stop, sectionBeats) else nextStart
	return from, to, own
end

-- whether a plan plays at a section beat on run
local function plays(plan: LayerPlan, run: SongRun, sb: number, from: number, to: number): boolean
	if plan.afterBuild ~= nil and plan.afterBuild ~= run.afterBuild then
		return false
	end
	return sb >= from and sb < to
end

local function clearLayers(out: Frame)
	for _, layer in out.layers do
		layer.active, layer.lookCount, layer.heads, layer.headLook, layer.headNext = false, 0, nil, nil, nil
		layer.headKind = nil
		for i = 1, layer.count do
			layer.lookOf[i] = 0
			layer.level[i], layer.colour[i], layer.accentShare[i] = 0, COLOUR.Hero, 0
			layer.fire[i], layer.fireBeat[i], layer.value[i] = false, 0, 0
		end
	end
end

-- the held frame: the last shown, its fires off
local function held(r: Resolver): Frame?
	if not r.shown then
		return nil
	end
	local out = r.out
	out.held = true
	for _, layer in out.layers do
		for i = 1, layer.count do
			layer.fire[i] = false
		end
	end
	return out
end

-- plays one layer's plans of stages[k] (or a carried plan of an earlier stage) at section beat sb
local function playLayer(
	r: Resolver,
	layerName: Layer,
	layer: LayerOut,
	stages: { Stage },
	k: number,
	clock: Clock,
	run: SongRun,
	sb: number
)
	for j = k, 1, -1 do
		local stage = stages[j]
		local stageStart = PatternSlot.atBeats(stage.start, clock.sectionBeats)
		local nextStart = if stages[j + 1] ~= nil
			then PatternSlot.atBeats(stages[j + 1].start, clock.sectionBeats)
			else clock.sectionBeats
		local any = false
		for _, plan in stage.plans do
			if plan.layer == layerName and (j == k or plan.stop ~= nil) then
				any = any or j == k
				local from, to, own = window(plan, stageStart, nextStart, clock.sectionBeats)
				if plays(plan, run, sb, from, to) then
					layer.active = true
					-- a plan with its own start counts its grid and shaping from it, else from the run's and stage's
					local origin = if own ~= nil then own else clock.runOffset
					clock.t, clock.origin = sb - origin, run.sectionStartBeat + origin
					clock.sinceStart = sb - (if own ~= nil then own else stageStart)
					apply(r, plan, layer, clock, run)
				end
			end
		end
		if any or layer.active then
			return
		end
	end
end

-- the first look the heads show in run (its pattern's first stage's heads plan; nil: no pattern, a held run, no
-- heads plan, or a reversed entry with more than one look, whose first look depends on where it is entered)
local function firstLookOf(r: Resolver, run: SongRun, reduceMotion: boolean): CoordNames.HeadLookName?
	local pattern = if run.held then nil else PatternSlot.pick(r.input.patterns, run)
	if pattern == nil then
		return nil
	end
	local entry = PatternSlot.entryOf(pattern, run) :: CoordTypes.SectionEntry
	local plan = entry.venues[r.input.venue]
	local stages = if plan == nil then nil elseif reduceMotion then plan.reduced else plan.stages
	local stage = if stages ~= nil then stages[1] else nil
	if stage == nil then
		return nil
	end
	for _, p in stage.plans do
		local heads = p.heads
		if heads ~= nil and (p.afterBuild == nil or p.afterBuild == run.afterBuild) then
			return if entry.reversed == true and #heads.looks > 1 then nil else heads.looks[1]
		end
	end
	return nil
end

-- firstLookOf, once per run (the resolver's firstLooks)
local function firstLook(r: Resolver, run: SongRun, reduceMotion: boolean): CoordNames.HeadLookName?
	local known = r.firstLooks[reduceMotion]
	local found = known[run]
	if found == nil then
		found = { look = firstLookOf(r, run, reduceMotion) }
		known[run] = found
	end
	return found.look
end

-- the heads' handover into the next run (the header), on the Heads layer as frame left it
local function lookAhead(r: Resolver, layer: LayerOut, pos: SongPos, run: SongRun, reduceMotion: boolean)
	local current, nextRun = layer.headLook, pos.nextRun
	if layer.heads == nil or current == nil or nextRun == nil or nextRun.startBeat ~= run.endBeat then
		return
	end
	-- only the run's last hold: a move of its own landing before the line plays as it is
	if layer.headNext ~= nil and layer.headLandBeat < run.endBeat - ROUNDING then
		return
	end
	local want = firstLook(r, nextRun, reduceMotion)
	if want == nil or want == (layer.headNext or current) then
		return
	end
	if want == current then
		layer.headNext = nil
		return
	end
	local joined = r.joins[current]
	local move = if joined ~= nil then joined[want] else nil
	if move == nil then
		return
	end
	layer.headNext, layer.headLandBeat, layer.headKind = want, run.endBeat, move.kind
	layer.headWindow = PatternSlot.atBeats(move.window, run.sectionEndBeat - run.sectionStartBeat)
end

function CoordResolve.frame(r: Resolver, pos: SongPos, reduceMotion: boolean): Frame?
	local run = pos.run
	local last = r.lastRun
	r.lastRun = run
	if run == nil then
		return held(r)
	end
	local pattern = PatternSlot.pick(r.input.patterns, run)
	if pattern == nil then
		if run.held and last ~= run and (last == nil or last.endBeat ~= run.startBeat) then
			r.shown = false
		end
		return if run.held or run.section == CoordNames.Section.Between then held(r) else nil
	end
	local venue = r.input.venue
	local k = PatternSlot.stageIndexAt(pattern, venue, pos, reduceMotion)
	if k == 0 then
		return nil
	end
	local entry = PatternSlot.entryOf(pattern, run) :: CoordTypes.SectionEntry
	local plan = entry.venues[venue] :: CoordTypes.VenuePlan
	local stages = if reduceMotion then plan.reduced else plan.stages
	local stage = stages[k]
	local sectionBeats = run.sectionEndBeat - run.sectionStartBeat
	local sb = PatternSlot.sectionBeat(run, pos.beat, reduceMotion, r.input.barBeats, entry.reversed == true)
	local clock = r.clock
	clock.runOffset = run.startBeat - run.sectionStartBeat
	clock.t, clock.origin, clock.sinceStart = sb - clock.runOffset, run.startBeat, 0
	clock.sectionBeats, clock.reduceMotion, clock.reversed = sectionBeats, reduceMotion, entry.reversed == true
	local bar = r.input.barBeats
	clock.barStart = pos.beat - ((pos.beat - run.sectionStartBeat) % bar)
	local out = r.out
	clearLayers(out)
	for layerName, layer in out.layers do
		playLayer(r, layerName, layer, stages, k, clock, run, sb)
	end
	local heads = out.layers[HEADS]
	if heads ~= nil and heads.active then
		lookAhead(r, heads, pos, run, reduceMotion)
	end
	local variant = r.variants[pattern]
	out.pattern, out.stage, out.lead, out.held = pattern.name, k, stage.lead, false
	out.variant = if variant ~= nil then variant.name else nil
	out.landing = pattern.landing
	r.shown = true
	return out
end

function CoordResolve.laserFires(r: Resolver, grid: SongGrid.Grid, reduceMotion: boolean): ({ Fire }, { Span })
	-- the scan resolves into its own record from no frame shown, and puts the resolver's frame state back after
	local live, wasShown, wasLast = r.out, r.shown, r.lastRun
	r.out, r.shown, r.lastRun = r.scanOut, false, nil
	local fires: { Fire } = {}
	-- each fire by its beat on the finest grid, and the lasers already in it
	local byStep: { [number]: Fire } = {}
	local inFire: { [Fire]: { [number]: boolean } } = {}
	local spans: { Span } = {}
	local pos = r.scan
	local step = r.input.stepBeats
	for _, run in grid.runs do
		local n = math.floor((run.endBeat - run.startBeat) / step + HALF)
		local spanStart: number? = nil
		for s = 0, n - 1 do
			local beat = run.startBeat + s * step
			pos.beat, pos.run, pos.beatsIn, pos.step = beat, run, s * step, s
			local frame = CoordResolve.frame(r, pos, reduceMotion)
			local layer = if frame ~= nil and not frame.held then frame.layers[LASERS] else nil
			if layer ~= nil and layer.active then
				spanStart = if spanStart ~= nil then spanStart else beat
				for i = 1, layer.count do
					if layer.fire[i] then
						local at = layer.fireBeat[i]
						local key = math.floor(at / step + HALF)
						local fire = byStep[key]
						if fire == nil then
							fire = { beat = at, emitters = {} }
							byStep[key] = fire
							inFire[fire] = {}
							table.insert(fires, fire)
						end
						if not inFire[fire][i] then
							inFire[fire][i] = true
							table.insert(fire.emitters, i)
						end
					end
				end
			elseif spanStart ~= nil then
				table.insert(spans, { startBeat = spanStart, endBeat = beat })
				spanStart = nil
			end
		end
		if spanStart ~= nil then
			table.insert(spans, { startBeat = spanStart, endBeat = run.endBeat })
		end
	end
	table.sort(fires, function(a: Fire, b: Fire): boolean
		return a.beat < b.beat
	end)
	for _, fire in fires do
		table.sort(fire.emitters)
	end
	r.out, r.shown, r.lastRun = live, wasShown, wasLast
	return fires, spans
end

return table.freeze(CoordResolve)
