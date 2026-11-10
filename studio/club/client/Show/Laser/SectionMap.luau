--!strict
-- SectionMap: which section each bar of a track is (brief 51 items 2, 23 and 25; brief 55 items 2 to 4), compiled once per track from its
-- TrackAnalysis. It is the one owner of that answer: the laser score (LaserScore) and the haze swell read it.
--
-- Bars come from the analysis' downbeats (through Beat.build, which validates them): bar k runs from downbeat k to the
-- next, the last to the track's last knot. Beats before the first downbeat form a pickup bar (number 0, as
-- Beat.sample counts bars). Each bar takes:
--   - label: the analysis section holding its first beat (build on a lead-in bar, below); unknown reads as main;
--   - section: that section's index, so a caller can tell two adjacent sections of one label apart;
--   - energy: its mean Energy over the track's loudest bar's, in [0, 1] (0 for every bar of a silent track);
--   - phraseLine: its first beat is a phrase start;
--   - leadIn (item 73): a drop with no marked build right before it takes the params.LeadInBars bars before its
--     downbeat as a build (label build, leadIn true), or as many as sit after the previous drop run or marked build and
--     past the pickup (a shorter build when the drop is close; none when no bar is free). A lead-in that would reach the
--     track's opening (its first bar after any pickup) takes only params.OpeningLeadInBars bars (brief 55 item 26: a
--     short ramp into an early drop), the bars before keeping their own section. A marked build keeps its length;
--   - build steps (item 23): a build's bars step every params.BuildStepBars bars from its start (buildStep
--     1, 2, ...); its last bar is lastBuildBar; when the next bar starts a drop, that last bar carries darkBeat, the
--     beat of darkness just before the drop's downbeat (the drop's downbeat less one beat);
--   - dropStart: the first bar of a run of drop bars, or the first downbeat's bar when the run starts on the pickup (the
--     drop's downbeat; map.dropBeats lists them all);
--   - high: a drop bar, or one whose energy reaches params.HighEnergy;
--   - rest (item 25): after params.RestAfterBars high bars in a row, the next params.RestBars high bars rest (a calm
--     look), then the count starts again. A drop's first bar starts the count afresh, so a rest never falls in a drop's
--     first params.RestAfterBars bars, and a build bar never rests;
--   - quiet (brief 55 item 4): a main bar that isn't high, a rest or the pickup, with energy at most params.QuietEnergy:
--     a softer stretch, which plays the calm set (LaserScore). No bar is dark: lasers are lit through every section, the
--     only darkness a build's dark beat (brief 55 items 2 and 3).
--
-- API:
--   SectionMap.compile(analysis, params) -> Outcome<Map>
--     the frozen map; Reason.InvalidInput when Beat.build refuses the analysis, the params aren't valid or the track
--     has no bar
--   SectionMap.barAt(map, beat) -> Bar?
--     the bar holding a beat number: a binary search over the bars' starts that allocates nothing; nil before the
--     first bar, at or past the track's end, or for a non-finite beat
-- Pure: no Roblox API, no Kit and no keyed or random pick (the map is a function of the analysis and params alone).
-- Test: studio/club/tests/show/laser_sectionmap.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.SectionMap. Mirror of studio/club/client/Show/Laser/SectionMap.luau.
local Beat = require("../Beat")
local BeatMap = require("../BeatMap")
local Energy = require("../Energy")
local RoomTypes = require("../RoomTypes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type TrackAnalysis = ShowTypes.TrackAnalysis
type SectionLabel = ShowTypes.SectionLabel

-- Kit.LaserEngine.Sections (plus the bar's beats, Kit.ClubLife.BarBeats)
export type Params = {
	BarBeats: number,
	BuildStepBars: number,
	LeadInBars: number,
	OpeningLeadInBars: number,
	RestAfterBars: number,
	RestBars: number,
	HighEnergy: number,
	QuietEnergy: number,
}

export type Bar = {
	index: number,
	number: number,
	startBeat: number,
	endBeat: number,
	label: SectionLabel,
	section: number,
	energy: number,
	phraseLine: boolean,
	buildStep: number?,
	lastBuildBar: boolean,
	leadIn: boolean,
	darkBeat: number?,
	dropStart: boolean,
	high: boolean,
	rest: boolean,
	quiet: boolean,
}

export type Map = {
	trackKey: string,
	bars: { Bar },
	starts: { number },
	endBeat: number,
	dropBeats: { number },
}

local LABEL = ShowNames.SectionLabel

local SectionMap = {}

local function invalid(): Outcome<Map>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function wholeCount(x: number): boolean
	return BeatMap.isFinite(x) and x >= 1 and x == math.floor(x)
end

local function unitShare(x: number): boolean
	return BeatMap.isFinite(x) and x >= 0 and x <= 1
end

local function validParams(p: Params): boolean
	local counts = wholeCount(p.BarBeats)
		and wholeCount(p.BuildStepBars)
		and wholeCount(p.LeadInBars)
		and wholeCount(p.OpeningLeadInBars)
		and wholeCount(p.RestAfterBars)
		and wholeCount(p.RestBars)
	return counts and unitShare(p.HighEnergy) and unitShare(p.QuietEnergy)
end

-- the bars' [start, end) beats: a pickup before the first downbeat, then one per downbeat to the track's last knot
local function barEdges(firstBeat: number, endBeat: number, downbeats: { number }): ({ number }, { number })
	local starts, ends = {}, {}
	local function add(a: number, b: number)
		if b > a then
			table.insert(starts, a)
			table.insert(ends, b)
		end
	end
	if #downbeats == 0 then
		add(firstBeat, endBeat)
		return starts, ends
	end
	add(firstBeat, math.min(downbeats[1], endBeat))
	for i, d in downbeats do
		local nextBeat = if i < #downbeats then downbeats[i + 1] else endBeat
		add(math.max(d, firstBeat), math.min(nextBeat, endBeat))
	end
	return starts, ends
end

-- the index of the section holding beat, 0 when none does
local function sectionAt(sections: { ShowTypes.Section }, beat: number): number
	for i, s in sections do
		if beat >= s.startBeat and beat < s.endBeat then
			return i
		end
	end
	return 0
end

-- each bar's mean energy over the loudest bar's
local function barEnergies(analysis: TrackAnalysis, map: BeatMap.BeatMap, starts: { number }, ends: { number })
	local track = Energy.build(analysis, map)
	local raw, top = table.create(#starts), 0
	for i = 1, #starts do
		local t0, t1 = BeatMap.timeAt(map, starts[i]), BeatMap.timeAt(map, ends[i])
		local e = if t0 ~= nil and t1 ~= nil then Energy.mean(track, t0, t1) else 0
		raw[i] = e
		top = math.max(top, e)
	end
	for i = 1, #raw do
		raw[i] = if top > 0 then raw[i] / top else 0
	end
	return raw
end

local function newBar(index: number, startBeat: number, endBeat: number, downbeats: { number }): Bar
	return {
		index = index,
		number = BeatMap.bisectRight(downbeats, startBeat),
		startBeat = startBeat,
		endBeat = endBeat,
		label = LABEL.Main,
		section = 0,
		energy = 0,
		phraseLine = false,
		buildStep = nil,
		lastBuildBar = false,
		leadIn = false,
		darkBeat = nil,
		dropStart = false,
		high = false,
		rest = false,
		quiet = false,
	}
end

-- the bars with their labels, energies, phrase lines, drop starts and high flags
local function labelBars(analysis: TrackAnalysis, clock: RoomTypes.BeatClock, params: Params): { Bar }
	local starts, ends = barEdges(analysis.firstBeat, analysis.firstBeat + #analysis.beats - 1, clock.downbeats)
	local energies = barEnergies(analysis, clock.map, starts, ends)
	local phraseSet: { [number]: boolean } = {}
	for _, p in clock.phrases do
		phraseSet[p] = true
	end
	local bars: { Bar } = table.create(#starts)
	for i = 1, #starts do
		local bar = newBar(i, starts[i], ends[i], clock.downbeats)
		local s = sectionAt(analysis.sections, bar.startBeat)
		local label: SectionLabel = if s > 0 then analysis.sections[s].label else LABEL.Unknown
		if label == LABEL.Unknown then
			label = LABEL.Main
		end
		bar.label = label
		bar.section = s
		bar.energy = energies[i]
		bar.phraseLine = phraseSet[bar.startBeat] == true
		local isDrop = bar.label == LABEL.Drop
		-- a drop lands on a downbeat: one that starts on the pickup lands on the first downbeat
		local before = bars[i - 1]
		bar.dropStart = isDrop
			and bar.number > 0
			and (before == nil or before.label ~= LABEL.Drop or before.number == 0)
		bar.high = isDrop or bar.energy >= params.HighEnergy
		bars[i] = bar
	end
	return bars
end

-- a drop with no marked build right before it takes the params.LeadInBars bars before its downbeat as its build (brief
-- 51 item 73), or as many as there are: only bars after the previous drop run or marked build and past the pickup, so
-- a drop close to the last one gets a shorter build, and one with no such bar gets none. A lead-in that would reach the
-- track's opening takes only the params.OpeningLeadInBars bars before the drop (brief 55 item 26: a short ramp); the
-- bars before them keep their own section
local function markLeadIns(bars: { Bar }, params: Params)
	for i, bar in bars do
		local before = bars[i - 1]
		if not bar.dropStart or (before ~= nil and before.label == LABEL.Build) then
			continue
		end
		local first = i
		while first > 1 and i - first < params.LeadInBars do
			local candidate = bars[first - 1]
			if candidate.label == LABEL.Drop or candidate.label == LABEL.Build or candidate.number == 0 then
				break
			end
			first -= 1
		end
		-- a lead-in reaching the track's opening (its first bar after any pickup) is the short ramp (brief 55 item 26)
		local opening = first == 1 or bars[first - 1].number == 0
		if opening then
			first = math.max(first, i - params.OpeningLeadInBars)
		end
		for k = first, i - 1 do
			bars[k].label = LABEL.Build
			bars[k].leadIn = true
		end
	end
end

-- a build run's steps, its last bar and, before a drop, its dark beat
local function markBuilds(bars: { Bar }, params: Params)
	local runStart = 0
	for i, bar in bars do
		if bar.label ~= LABEL.Build then
			runStart = 0
			continue
		end
		if runStart == 0 then
			runStart = i
		end
		bar.buildStep = (i - runStart) // params.BuildStepBars + 1
		local nextBar = bars[i + 1]
		if nextBar == nil or nextBar.label ~= LABEL.Build then
			bar.lastBuildBar = true
			if nextBar ~= nil and nextBar.dropStart then
				bar.darkBeat = nextBar.startBeat - 1
			end
		end
	end
end

local function markRests(bars: { Bar }, params: Params)
	local run, resting = 0, 0
	for _, bar in bars do
		if not bar.high then
			run, resting = 0, 0
		elseif bar.dropStart then
			-- a drop's landing starts a new high stretch: its first bars never rest
			run, resting = 1, 0
		elseif resting > 0 then
			bar.rest = bar.label ~= LABEL.Build
			resting -= 1
		else
			run += 1
			if run >= params.RestAfterBars then
				run, resting = 0, params.RestBars
			end
		end
	end
end

-- the quiet main bars (the header)
local function markQuiet(bars: { Bar }, params: Params)
	for _, bar in bars do
		local soft = not bar.high and not bar.rest and bar.energy <= params.QuietEnergy
		bar.quiet = soft and bar.number > 0 and bar.label == LABEL.Main
	end
end

function SectionMap.compile(analysis: TrackAnalysis, params: Params): Outcome<Map>
	if not validParams(params) then
		return invalid()
	end
	local clockOutcome = Beat.build(analysis, params.BarBeats)
	if not clockOutcome.ok then
		return invalid()
	end
	local bars = labelBars(analysis, clockOutcome.value, params)
	if #bars == 0 then
		return invalid()
	end
	markLeadIns(bars, params)
	markBuilds(bars, params)
	markRests(bars, params)
	markQuiet(bars, params)
	local starts: { number } = table.create(#bars)
	local dropBeats: { number } = {}
	for i, bar in bars do
		starts[i] = bar.startBeat
		if bar.dropStart then
			table.insert(dropBeats, bar.startBeat)
		end
		table.freeze(bar)
	end
	local map: Map = table.freeze({
		trackKey = analysis.key,
		bars = table.freeze(bars),
		starts = table.freeze(starts),
		endBeat = bars[#bars].endBeat,
		dropBeats = table.freeze(dropBeats),
	})
	return { ok = true, value = map }
end

function SectionMap.barAt(map: Map, beat: number): Bar?
	if not BeatMap.isFinite(beat) or beat >= map.endBeat then
		return nil
	end
	local k = BeatMap.bisectRight(map.starts, beat)
	if k == 0 then
		return nil
	end
	return map.bars[k]
end

return table.freeze(SectionMap)
