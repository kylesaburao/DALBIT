--!strict
-- PatternPlan: which stretches of a track play a high-energy laser pattern (brief 46 items 62 and 64), compiled once per
-- track. A phrase's energy is its mean Energy over the track's top phrase mean. A cue with a room row, inside a phrase,
-- takes a pattern when the stretch is at least minBeats, so a drop's four-beat landing keeps its own look, and:
--   - a calm row: never outside a drop, a drop phrase (dropShare of its beats in drop sections) or a phrase holding a major
--     drop (a peak), and inside one by the rules below;
--   - on a track in the hard set: its phrases holding a peak, then its drop phrases, then the others, each kind loudest
--     first, while each brings the patterns' time nearer hardShare of the track's phrase time. A calm row's stretch off a
--     drop doesn't fire or count;
--   - on any other track: its row has rapid and the phrase's energy reaches rapid.minEnergy; or the phrase holds a peak;
--     or it is a drop phrase and its energy reaches params.minEnergy.
-- Otherwise, and on BASELINE (no row), the scene's own look plays. Patterns take turns: the track's first phrase with a pattern fires, the next draws
-- shapes, and so on; a phrase's stretches share one pattern, so a pattern changes only on a phrase. rapid_fire's step is
-- fastStep at fastEnergy and over, else slowStep, through Comfort.subdivision at the stretch's tempo and the flash cap, so a
-- 16th past the cap plays as an 8th; tower_shapes' sequenceStep goes through the same rule. Before the first phrase start the grid runs back by the first phrase's length.
--
-- API:
--   PatternPlan.pick(params, rapid, drop, peak, energy, calm?) -> boolean
--     whether a phrase's stretch on a track outside the hard set takes a pattern, by the rules above;
--   PatternPlan.compile(input) -> Outcome<Plan>
--     the plan's spans in beat order, each with its LaserRow (a look of RoomNames' RapidFire or TowerShapes), frozen.
--     Reason.InvalidInput for invalid params or a non-positive flash cap;
--   PatternPlan.rowAt(plan, beat) -> LaserRow?
--     the pattern's row at a beat, nil for the scene's own look. A binary search that allocates nothing.
-- Pure: no Roblox API, no Kit and no venue names. Test: studio/club/tests/show/patternplan.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.PatternPlan. Mirror of studio/club/client/Show/PatternPlan.luau.
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Energy = require("./Energy")
local RoomNames = require("./RoomNames")
local RoomTypes = require("./RoomTypes")
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type LaserRow = RoomTypes.LaserRow
type LaserRapid = RoomTypes.LaserRapid
type LaserPattern = RoomTypes.LaserPattern
type LaserPatternParams = RoomTypes.LaserPatternParams
type Outcome<T> = ShowTypes.Outcome<T>

export type PlanInput = {
	analysis: ShowTypes.TrackAnalysis,
	clock: RoomTypes.BeatClock,
	cues: RoomTypes.RoomCues,
	-- the beats of the track's major drops (the semantic stream's peaks)
	peakBeats: { number },
	hard: boolean,
	params: LaserPatternParams,
	-- the flash cap, flashes a second
	maxRate: number,
}

export type Span = { pattern: LaserPattern, row: LaserRow }
export type Plan = { spans: { Span }, starts: { number } }

-- one phrase of the grid: its beats, its energy over the track's top phrase, and what the rules read
type Phrase = { startBeat: number, endBeat: number, energy: number, drop: boolean, peak: boolean }

local LOOK = RoomNames.LaserLook
local PATTERN = RoomNames.LaserPattern
local REL = RoomNames.Relationship

local PatternPlan = {}

local function positive(x: number): boolean
	return x > 0 and x < math.huge
end

local function unit(x: number): boolean
	return x >= 0 and x <= 1
end

local function validParams(p: LaserPatternParams): boolean
	local energies = unit(p.minEnergy) and unit(p.fastEnergy) and unit(p.dropShare) and unit(p.hardShare)
	local steps = positive(p.fastStep) and positive(p.slowStep) and positive(p.hitEvery) and positive(p.firePeriod)
	local fire = p.fireDuty > 0 and p.fireDuty <= 1 and #p.fireGroups > 0 and positive(p.groupBars)
	local groups = positive(p.chaseSectors)
		and positive(p.alternateSectors)
		and unit(p.randomShare)
		and positive(p.turnBeats)
	local shapes = #p.shapeOffsets > 0 and positive(p.shapeBars) and positive(p.cutBeats) and positive(p.whiteBeats)
	local calm = positive(p.sequenceStep) and unit(p.calmDim) and positive(p.calmFadeBeats)
	return energies and steps and fire and groups and shapes and calm and positive(p.minBeats)
end

function PatternPlan.pick(
	params: LaserPatternParams,
	rapid: LaserRapid?,
	drop: boolean,
	peak: boolean,
	energy: number,
	calm: boolean?
): boolean
	if calm == true and not (drop or peak) then
		return false
	end
	if peak or (rapid ~= nil and energy >= rapid.minEnergy) then
		return true
	end
	return drop and energy >= params.minEnergy
end

-- the beats of [a, b) that lie in drop sections
local function dropBeats(sections: { ShowTypes.Section }, a: number, b: number): number
	local total = 0
	for _, s in sections do
		if s.label == ShowNames.SectionLabel.Drop then
			total += math.max(0, math.min(b, s.endBeat) - math.max(a, s.startBeat))
		end
	end
	return total
end

-- the grid's bounds over the cues' beats: the clock's phrase starts, the first phrase's length before the first, through
-- the last cue's end
local function boundsOf(input: PlanInput): { number }
	local starts, entries = input.clock.phrases, input.cues.entries
	local first, last = entries[1].startBeat, entries[#entries].endBeat
	if #starts == 0 then
		return { first, last }
	end
	local bounds: { number } = {}
	local length = if #starts > 1 then starts[2] - starts[1] else last - starts[1]
	if first < starts[1] then
		table.insert(bounds, if length > 0 then starts[1] - length else first)
	end
	table.move(starts, 1, #starts, #bounds + 1, bounds)
	table.insert(bounds, math.max(last, starts[#starts] + 1))
	return bounds
end

local function phrasesOf(input: PlanInput): { Phrase }
	local bounds = boundsOf(input)
	local map = input.clock.map
	local track = Energy.build(input.analysis, map)
	local phrases: { Phrase } = {}
	local top = 0
	for i = 1, #bounds - 1 do
		local a, b = bounds[i], bounds[i + 1]
		local from, to = BeatMap.timeAt(map, a), BeatMap.timeAt(map, b)
		local mean = if from ~= nil and to ~= nil then Energy.mean(track, from, to) else 0
		top = math.max(top, mean)
		local peak = false
		for _, beat in input.peakBeats do
			peak = peak or (beat >= a and beat < b)
		end
		local drop = dropBeats(input.analysis.sections, a, b) >= input.params.dropShare * (b - a)
		table.insert(phrases, { startBeat = a, endBeat = b, energy = mean, drop = drop, peak = peak })
	end
	for _, phrase in phrases do
		phrase.energy = if top > 0 then phrase.energy / top else 0
	end
	return phrases
end

-- the seconds from one beat to another, 0 off the map
local function secondsOf(map: BeatMap.BeatMap, a: number, b: number): number
	local from, to = BeatMap.timeAt(map, a), BeatMap.timeAt(map, b)
	return if from ~= nil and to ~= nil then to - from else 0
end

-- the seconds of a phrase's stretches long enough for a pattern, calm rows' only when withCalm
local function stretchSeconds(input: PlanInput, phrase: Phrase, withCalm: boolean): number
	local total = 0
	for _, entry in input.cues.entries do
		local a, b = math.max(entry.startBeat, phrase.startBeat), math.min(entry.endBeat, phrase.endBeat)
		local row = entry.row
		if row ~= nil and b - a >= input.params.minBeats and (withCalm or row.laser.calm ~= true) then
			total += secondsOf(input.clock.map, a, b)
		end
	end
	return total
end

-- a phrase's place in a hard-set track's order: a peak's, a drop's, then any other
local function tierOf(phrase: Phrase): number
	return if phrase.peak then 1 elseif phrase.drop then 2 else 3
end

-- the phrases a hard-set track gives its patterns: by tier, the loudest first (ties the earliest), while each brings the
-- patterns' time nearer hardShare of the track's phrase time
local function hardPhrases(input: PlanInput, phrases: { Phrase }): { [Phrase]: boolean }
	local total = 0
	for _, phrase in phrases do
		total += secondsOf(input.clock.map, phrase.startBeat, phrase.endBeat)
	end
	local ordered = table.clone(phrases)
	table.sort(ordered, function(a: Phrase, b: Phrase): boolean
		local tierA, tierB = tierOf(a), tierOf(b)
		if tierA ~= tierB then
			return tierA < tierB
		elseif a.energy ~= b.energy then
			return a.energy > b.energy
		end
		return a.startBeat < b.startBeat
	end)
	local chosen: { [Phrase]: boolean } = {}
	local target = input.params.hardShare * total
	local taken = 0
	for _, phrase in ordered do
		local seconds = stretchSeconds(input, phrase, phrase.drop or phrase.peak)
		if seconds > 0 and taken + seconds / 2 <= target then
			chosen[phrase] = true
			taken += seconds
		end
	end
	return chosen
end

-- the step asked for at the stretch's tempo, under the cap
local function stepOf(input: PlanInput, asked: number, startBeat: number, endBeat: number): number
	local map = input.clock.map
	local from, to = BeatMap.timeAt(map, startBeat), BeatMap.timeAt(map, endBeat)
	if from == nil or to == nil or to <= from then
		return asked
	end
	return Comfort.subdivision((to - from) / (endBeat - startBeat), asked, input.maxRate)
end

local function spanOf(
	input: PlanInput,
	pattern: LaserPattern,
	phrase: Phrase,
	own: LaserRow,
	startBeat: number,
	endBeat: number,
	firstShape: number
): Span
	local p = input.params
	local bar = input.clock.beatsPerBar
	local fire = pattern == PATTERN.Fire
	local asked = if phrase.energy >= p.fastEnergy then p.fastStep else p.slowStep
	local stepBeats = if fire then stepOf(input, asked, startBeat, endBeat) else p.shapeBars * bar
	local span: RoomTypes.LaserSpan = table.freeze({
		anchorBeat = phrase.startBeat,
		startBeat = startBeat,
		endBeat = endBeat,
		stepBeats = stepBeats,
		sequenceBeats = stepOf(input, p.sequenceStep, startBeat, endBeat),
		groupBeats = p.groupBars * bar,
		firstShape = firstShape,
		restShare = own.activeShare,
	})
	local row: LaserRow = table.freeze({
		look = if fire then LOOK.RapidFire else LOOK.TowerShapes,
		relationship = if fire then p.fireRelationship else REL.Identical,
		periodBeats = if fire then p.firePeriod else stepBeats,
		activeShare = 1,
		span = span,
	})
	return table.freeze({ pattern = pattern, row = row })
end

function PatternPlan.compile(input: PlanInput): Outcome<Plan>
	local p = input.params
	if not validParams(p) or not positive(input.maxRate) then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local spans: { Span }, starts: { number } = {}, {}
	local turns, shapes = 0, 0
	local phrases = phrasesOf(input)
	local chosen = if input.hard then hardPhrases(input, phrases) else nil
	for _, phrase in phrases do
		local pattern: LaserPattern? = nil
		local firstShape = shapes
		for _, entry in input.cues.entries do
			local a, b = math.max(entry.startBeat, phrase.startBeat), math.min(entry.endBeat, phrase.endBeat)
			local row = entry.row
			if row ~= nil and b - a >= p.minBeats then
				local own = row.laser
				local inDrop = phrase.drop or phrase.peak
				local takes = if chosen == nil
					then PatternPlan.pick(p, own.rapid, phrase.drop, phrase.peak, phrase.energy, own.calm)
					else chosen[phrase] == true and (own.calm ~= true or inDrop)
				if takes then
					if pattern == nil then
						turns += 1
						pattern = if turns % 2 == 1 then PATTERN.Fire else PATTERN.Shapes
						if pattern == PATTERN.Shapes then
							local every = p.shapeBars * input.clock.beatsPerBar
							shapes += math.ceil((phrase.endBeat - phrase.startBeat) / every)
						end
					end
					table.insert(spans, spanOf(input, pattern :: LaserPattern, phrase, own, a, b, firstShape))
					table.insert(starts, a)
				end
			end
		end
	end
	return { ok = true, value = table.freeze({ spans = table.freeze(spans), starts = table.freeze(starts) }) }
end

function PatternPlan.rowAt(plan: Plan, beat: number): LaserRow?
	local k = BeatMap.bisectRight(plan.starts, beat)
	if k == 0 then
		return nil
	end
	local row = plan.spans[k].row
	local span = row.span
	return if span ~= nil and beat < span.endBeat then row else nil
end

return table.freeze(PatternPlan)
