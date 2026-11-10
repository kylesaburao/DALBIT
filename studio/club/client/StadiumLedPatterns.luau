--!strict
-- The stadium's ring LED patterns (brief 57): the 30 LED strip runs on the five rings (SeoulShowPlan's
-- Production.ArchDomains, each one sector of a ring) play patterns in turn with the music's energy steps, in place of
-- ECLIPSE's wall patterns, on frames where the room gives no levels of its own or only ones alike on every run (flat,
-- below). Pure Luau, no Roblox API and no Kit: every value is passed in.
--   StadiumLedPatterns.new(deps) -> Patterns
--     deps.rows       the plan's ArchDomains rows: id, group (the sector's zone, deps.sectorPrefix and its number, the
--                     sectors running clockwise from the arrival azimuth), sampleCount, direction (1: samples run
--                     clockwise) and radius. A run's ring is its radius' rank, 1 the innermost. A row whose group
--                     doesn't start with deps.sectorPrefix isn't a ring run (the fork lines and other walls) and is left
--                     to the walls' own pattern without a warning; a sector row whose number after the prefix isn't a
--                     whole number of at least 1, or whose sampleCount isn't a whole count of at least 1, is left out,
--                     warned once
--     deps.values     Kit.StadiumLedPatterns
--     deps.maxRate    the venue's flash cap (Show.Flash.MaxRate), flashes a second
--     deps.allowFlash the per-run flash limit (FlashGuard.emitter at maxRate): whether the run with this domain id may
--                     flash at a clock time
--     deps.warn       Roblox's warn
--   StadiumLedPatterns.frame(p, now, dt, hit) -> { [string]: { number } }
--     every run's levels this frame by domain id, one per sample (a list of sampleCount, its column order), each 0..1.
--     now is StadiumLedSeams.stepAt's: its energy step picks a list of patterns (MENUS), and the pattern is the list's
--     entry floor(now.stepBar / values.PatternBars) in turn, so it changes only on a bar line, with no random draw. A
--     step with an opener (OPENS) plays it through its stretch's first values.PatternBars bars, then its list in turn
--     from floor((now.stepBar - values.PatternBars) / values.PatternBars), never the opener again:
--       Calm    a chase, a ring-to-ring ripple; lit at values.CalmPeak, slow (values.StepBeats.Calm beats a step)
--       Groove  alternating segments, a sector sweep, a chase; on the beat
--       Build   the groove's three and the ripple, values.BuildFold times faster at each build step
--       Drop    opens on a unison hold at values.Hold, then the groove's three fast in turn; each drop hit (hit,
--               VenueLevel.hit's level) lifts every sample to at least hit times values.Peak: the unison flash
--     The patterns (a step: values.StepBeats of the step's beats, over the build's fold; held, halving by BuildFold, to at
--     most maxRate steps a second at now.bps):
--       chase      a lit arc values.ChaseArc of a turn wide laps each ring every values.ChaseSteps steps, odd rings
--                  clockwise and even ones the other way, gliding
--       ripple     one ring lit a step: the innermost, then outward in turn, then back
--       alternate  the even sectors, then the odd ones, swapping each step
--       sweep      one sector lit a step, clockwise round the bowl
--       hold       every sample at values.Hold
--     Lit samples sit at the peak, the rest at values.Low. A flash is a sample rising within one frame from at most
--     values.FlashFrom to at least values.FlashRise; a run with one asks deps.allowFlash once (its domain id, the
--     patterns' own clock), and when refused its rising samples hold the last frame's levels. The lists are reused
--   StadiumLedPatterns.flat(p, led) -> boolean
--     whether the room's levels led (by domain id) are alike round the bowl: the mean of each run's samples led holds lies
--     within values.FlatSpread of every other run's. A path field (aurora, drift, counter_rotation) paints the same
--     profile along every run, so its runs' means agree and it is flat however it varies along a run. False when led
--     holds none of the runs. A flat room row leaves the ring runs to the patterns, so no room row lights the whole bowl
--     in unison
--   StadiumLedPatterns.roomWins(p, led, track, now) -> boolean
--     whether the room's levels led (nil: no room row) show on the runs this frame in place of the patterns: led given and
--     not flat. Decided on the first frame of each bar (now's bar and inBars, StadiumLedSeams.stepAt's) from that
--     frame's levels and held for the bar, so the runs switch at most once a bar; decided again at once when the room
--     row appears or goes (led nil or not), the track (its key) changes, or with no now (no step: every frame)
--   StadiumLedPatterns.patternOf(p, now) -> Pattern  the pattern frame plays at now (above)
--   StadiumLedPatterns.flashed(p) -> { [string]: boolean }  each run's last frame: whether it flashed (by domain id)
--   StadiumLedPatterns.idle(p, dt): a frame showing other levels (the room's, reduce motion, a staff cue): the clock runs,
--     and the next frame's flashes count from values.Low
--   StadiumLedPatterns.Pattern: the patterns' names; StadiumLedPatterns.Menus: each energy step's list;
--   StadiumLedPatterns.Opens: the steps that open their stretch on a pattern of their own (Drop: hold)
-- Allocation per frame: none. State: each Patterns' own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumLedPatterns. Mirror of studio/club/client/StadiumLedPatterns.luau.
-- Test: studio/club/tests/show/stadium_led_patterns.luau.
local StadiumLedSeams = require("./StadiumLedSeams")

type Step = StadiumLedSeams.Step
type Now = StadiumLedSeams.Now

local MODULE = "StadiumLedPatterns"
local TURN = 2 * math.pi
local STEP = StadiumLedSeams.Step

export type Pattern = "chase" | "ripple" | "alternate" | "sweep" | "hold"
local PATTERN: { Chase: Pattern, Ripple: Pattern, Alternate: Pattern, Sweep: Pattern, Hold: Pattern } = {
	Chase = "chase",
	Ripple = "ripple",
	Alternate = "alternate",
	Sweep = "sweep",
	Hold = "hold",
}
table.freeze(PATTERN)

local CALM: { Pattern } = { PATTERN.Chase, PATTERN.Ripple }
local GROOVE: { Pattern } = { PATTERN.Alternate, PATTERN.Sweep, PATTERN.Chase }
local BUILD: { Pattern } = { PATTERN.Alternate, PATTERN.Sweep, PATTERN.Chase, PATTERN.Ripple }
local DROP: { Pattern } = { PATTERN.Alternate, PATTERN.Sweep, PATTERN.Chase }
local MENUS: { [Step]: { Pattern } } = {
	[STEP.Calm] = table.freeze(CALM),
	[STEP.Groove] = table.freeze(GROOVE),
	[STEP.Build] = table.freeze(BUILD),
	[STEP.Drop] = table.freeze(DROP),
}
table.freeze(MENUS)
-- the pattern a step's stretch opens on, for its first PatternBars bars
local OPENS: { [Step]: Pattern } = { [STEP.Drop] = PATTERN.Hold }
table.freeze(OPENS)

-- Kit.StadiumLedPatterns
export type Values = {
	PatternBars: number,
	StepBeats: { Calm: number, Groove: number, Build: number, Drop: number },
	ChaseSteps: number,
	ChaseArc: number,
	BuildFold: number,
	Low: number,
	CalmPeak: number,
	Peak: number,
	Hold: number,
	FlashFrom: number,
	FlashRise: number,
	FlatSpread: number,
}

-- one ArchDomains row (the generated plan's type, named through typeof so the module is never loaded here)
export type Row = typeof(require("../DalbitShared/SeoulShowPlan").Production.ArchDomains[1])

export type Deps = {
	rows: { Row },
	sectorPrefix: string,
	values: Values,
	maxRate: number,
	allowFlash: (key: string, t: number) -> boolean,
	warn: (message: string) -> (),
}

-- a run: its ring rank, its sector, each sample's place round the ring (a share of a turn, clockwise from the arrival
-- azimuth), this frame's levels and the last frame's
type Run = {
	id: string,
	ring: number,
	sector: number,
	at: { number },
	levels: { number },
	prev: { number },
}

-- the room-or-patterns decision held for a bar: whether one stands, the bar it was made in, the room row's presence and
-- the track then, and whether the room won
type Latch = {
	held: boolean,
	bar: number,
	inBars: boolean,
	room: boolean,
	track: string?,
	wins: boolean,
}

export type Patterns = {
	deps: Deps,
	latch: Latch,
	runs: { Run },
	rings: number,
	sectors: number,
	out: { [string]: { number } },
	flashes: { [string]: boolean },
	clock: number,
	fresh: boolean,
}

local StadiumLedPatterns = {}
StadiumLedPatterns.Pattern = PATTERN
StadiumLedPatterns.Menus = MENUS
StadiumLedPatterns.Opens = OPENS

-- whether the row's group names a ring sector (starts with the prefix)
local function isSectorGroup(group: string, prefix: string): boolean
	return string.sub(group, 1, #prefix) == prefix
end

-- a sector group's number, nil when what follows the prefix isn't a whole number of at least 1
local function sectorOf(group: string, prefix: string): number?
	local n = tonumber(string.sub(group, #prefix + 1))
	return if n ~= nil and n >= 1 and n == math.floor(n) then n else nil
end

-- each sample's place round the ring: its sector's start and its share of the sector, in its run's direction
local function placesOf(row: Row, sector: number, sectors: number): { number }
	local count, at = row.sampleCount, {}
	for i = 1, count do
		local along = if row.direction >= 0 then (i - 0.5) / count else (count - i + 0.5) / count
		at[i] = (sector - 1 + along) / sectors
	end
	return at
end

-- the rows that are sector runs, with their sector numbers; rows outside the sectors are not ring runs and are passed
-- over, and sector rows with a bad number or sample count are warned once
local function sectorRows(deps: Deps): ({ Row }, { number }, number)
	local kept: { Row }, sectorList: { number }, sectors, skipped = {}, {}, 0, 0
	for _, row in deps.rows do
		if isSectorGroup(row.group, deps.sectorPrefix) then
			local sector = sectorOf(row.group, deps.sectorPrefix)
			local count = row.sampleCount
			if sector == nil or count < 1 or count ~= math.floor(count) then
				skipped += 1
			else
				table.insert(kept, row)
				table.insert(sectorList, sector)
				sectors = math.max(sectors, sector)
			end
		end
	end
	if skipped > 0 then
		deps.warn(
			string.format(
				"%s: %d ring sector LED runs have no valid sector number or samples; they keep the walls' own pattern",
				MODULE,
				skipped
			)
		)
	end
	return kept, sectorList, sectors
end

-- each distinct radius' rank, 1 the smallest
local function ranksOf(rows: { Row }): ({ [number]: number }, number)
	local radii: { number }, seen: { [number]: boolean } = {}, {}
	for _, row in rows do
		if not seen[row.radius] then
			seen[row.radius] = true
			table.insert(radii, row.radius)
		end
	end
	table.sort(radii)
	local rank: { [number]: number } = {}
	for i, r in radii do
		rank[r] = i
	end
	return rank, #radii
end

function StadiumLedPatterns.new(deps: Deps): Patterns
	local rows, sectorList, sectors = sectorRows(deps)
	local rank, rings = ranksOf(rows)
	local runs: { Run }, out: { [string]: { number } }, flashes: { [string]: boolean } = {}, {}, {}
	for i, row in rows do
		local levels, prev =
			table.create(row.sampleCount, deps.values.Low), table.create(row.sampleCount, deps.values.Low)
		local run: Run = {
			id = row.id,
			ring = rank[row.radius],
			sector = sectorList[i],
			at = placesOf(row, sectorList[i], sectors),
			levels = levels,
			prev = prev,
		}
		table.insert(runs, run)
		out[row.id] = levels
		flashes[row.id] = false
	end
	return {
		deps = deps,
		latch = { held = false, bar = 0, inBars = false, room = false, track = nil, wins = false },
		runs = runs,
		rings = rings,
		sectors = sectors,
		out = out,
		flashes = flashes,
		clock = 0,
		fresh = true,
	}
end

-- the step's beats a pattern step, and the build's fold
local function stepBeatsOf(v: Values, step: Step): number
	local beats = v.StepBeats
	if step == STEP.Calm then
		return beats.Calm
	elseif step == STEP.Build then
		return beats.Build
	elseif step == STEP.Drop then
		return beats.Drop
	end
	return beats.Groove
end

-- pattern steps a beat: the step's, the build's fold on top, halved by BuildFold until a run steps at most maxRate a second
local function stepsPerBeat(deps: Deps, now: Now): number
	local v = deps.values
	local fold = if now.step == STEP.Build then v.BuildFold ^ (now.buildStep - 1) else 1
	local per = fold / stepBeatsOf(v, now.step)
	while now.bps * per > deps.maxRate do
		per /= v.BuildFold
	end
	return per
end

-- how lit (0..1) a run's sample at place `at` is under the pattern, `steps` pattern steps into the song
local function litOf(p: Patterns, pattern: Pattern, run: Run, at: number, steps: number): number
	local v = p.deps.values
	if pattern == PATTERN.Chase then
		local dir = if run.ring % 2 == 1 then 1 else -1
		local head = (dir * steps / v.ChaseSteps) % 1
		local d = math.abs(at - head)
		d = math.min(d, 1 - d)
		return if d < v.ChaseArc / 2 then (1 + math.cos(TURN * d / v.ChaseArc)) / 2 else 0
	end
	local step = math.floor(steps)
	if pattern == PATTERN.Ripple then
		local period = math.max(2 * (p.rings - 1), 1)
		local k = step % period
		local lit = if k < p.rings then k + 1 else 2 * p.rings - 1 - k
		return if run.ring == lit then 1 else 0
	elseif pattern == PATTERN.Alternate then
		return if run.sector % 2 == step % 2 then 1 else 0
	elseif pattern == PATTERN.Sweep then
		return if run.sector == step % p.sectors + 1 then 1 else 0
	end
	return 1
end

-- the run's levels this frame, before the flash limit
local function fill(p: Patterns, run: Run, pattern: Pattern, steps: number, peak: number, lift: number)
	local v = p.deps.values
	local levels = run.levels
	for i, at in run.at do
		local level = if pattern == PATTERN.Hold
			then v.Hold
			else v.Low + (peak - v.Low) * litOf(p, pattern, run, at, steps)
		levels[i] = math.max(level, lift)
	end
end

-- the run's flashes through the limit: a refused one holds its rising samples at the last frame's levels
local function limit(p: Patterns, run: Run)
	local v = p.deps.values
	local levels, prev = run.levels, run.prev
	local rising = false
	for i, level in levels do
		if prev[i] <= v.FlashFrom and level >= v.FlashRise then
			rising = true
			break
		end
	end
	local allowed = rising and p.deps.allowFlash(run.id, p.clock)
	if rising and not allowed then
		for i, level in levels do
			if prev[i] <= v.FlashFrom and level >= v.FlashRise then
				levels[i] = prev[i]
			end
		end
	end
	p.flashes[run.id] = allowed
	for i, level in levels do
		prev[i] = level
	end
end

function StadiumLedPatterns.flat(p: Patterns, led: { [string]: { number } }): boolean
	local lo, hi = math.huge, -math.huge
	for _, run in p.runs do
		local levels = led[run.id]
		if levels ~= nil and #levels > 0 then
			local sum = 0
			for _, level in levels do
				sum += level
			end
			local mean = sum / #levels
			lo = math.min(lo, mean)
			hi = math.max(hi, mean)
		end
	end
	return hi >= lo and hi - lo <= p.deps.values.FlatSpread
end

function StadiumLedPatterns.roomWins(p: Patterns, led: { [string]: { number } }?, track: string?, now: Now?): boolean
	local latch = p.latch
	local room = led ~= nil
	if
		latch.held
		and now ~= nil
		and now.bar == latch.bar
		and now.inBars == latch.inBars
		and room == latch.room
		and track == latch.track
	then
		return latch.wins
	end
	latch.held, latch.room, latch.track = now ~= nil, room, track
	if now ~= nil then
		latch.bar, latch.inBars = now.bar, now.inBars
	end
	latch.wins = led ~= nil and not StadiumLedPatterns.flat(p, led)
	return latch.wins
end

function StadiumLedPatterns.patternOf(p: Patterns, now: Now): Pattern
	local bars = p.deps.values.PatternBars
	local menu: { Pattern } = MENUS[now.step]
	local open: Pattern? = OPENS[now.step]
	if open == nil then
		return menu[math.floor(now.stepBar / bars) % #menu + 1]
	elseif now.stepBar < bars then
		return open
	end
	return menu[math.floor((now.stepBar - bars) / bars) % #menu + 1]
end

function StadiumLedPatterns.frame(p: Patterns, now: Now, dt: number, hit: number): { [string]: { number } }
	local deps = p.deps
	local v = deps.values
	p.clock += dt
	if p.fresh then
		p.fresh = false
		for _, run in p.runs do
			for i in run.prev do
				run.prev[i] = v.Low
			end
		end
	end
	local pattern: Pattern = StadiumLedPatterns.patternOf(p, now)
	local peak = if now.step == STEP.Calm then v.CalmPeak else v.Peak
	local lift = if now.step == STEP.Drop then hit * v.Peak else v.Low
	local steps = now.beat * stepsPerBeat(deps, now)
	for _, run in p.runs do
		fill(p, run, pattern, steps, peak, lift)
		limit(p, run)
	end
	return p.out
end

function StadiumLedPatterns.flashed(p: Patterns): { [string]: boolean }
	return p.flashes
end

function StadiumLedPatterns.idle(p: Patterns, dt: number)
	p.clock += dt
	p.fresh = true
end

return table.freeze(StadiumLedPatterns)
