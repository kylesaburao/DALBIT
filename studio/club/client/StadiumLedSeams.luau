--!strict
-- The two inputs the stadium's ring LED patterns (StadiumLedPatterns, brief 57) take from the show, kept behind one small
-- seam each so they move to their owners' modules in a few lines:
--   - the energy step (brief 55 item 18's plan): which of Calm, Groove, Build and Drop a bar plays. Stands in for b1's
--     Show/Laser/EnergyStep (EnergyStep.compile(analysis, sections), EnergyStep.at(steps, beat), EnergyStep.Step);
--   - the per-run flash limit (brief 55 items 6 and 7): each run's flashes at least 1 / rate apart. Stands in for b1's
--     FlashGuard.emitter(state, key, t, rate) with FlashGuard.emitters().
--   StadiumLedSeams.Step: the energy steps' names (Calm, Groove, Build, Drop)
--   StadiumLedSeams.steps(tracks, sections, warn) -> Steps
--     a venue's holder over its logged analyses by Kit.Sound.Assets key (RaveRigVenue's handle.tracks), its section values
--     (Kit.LaserEngine.Sections) and a ClubWarn warner; one track held at a time, as HazeSwell holds its swell
--   StadiumLedSeams.stepAt(steps, trackKey, songTime) -> Now?
--     the playing track's beat (BeatMap of its analysis), beats a second (its mean BPM over 60), energy step, build step
--     (1 outside a build) and the bars since the step's stretch began, compiled on the first ask for trackKey. Each bar of
--     the track's SectionMap takes a step: the pickup, a dark bar, a rest, an intro, a breakdown or an outro Calm; a build
--     Build at its buildStep; a drop Drop; the rest (main, unknown) Groove. A stretch starts where the step changes, at a
--     drop's downbeat and where a new section of the same step begins (a build's bars stay one stretch). A beat before the
--     first bar or past the track's end is Calm. nil with no track (nil), and nil, warned once per track, for a key the
--     tracks don't hold, a track the section map or the beat map refuses, or one with no tempo. The record is reused
--   StadiumLedSeams.limiter(rate) -> Limiter
--   StadiumLedSeams.allow(limiter, key, t) -> boolean
--     whether key may flash at time t (seconds, a clock that only runs forward): its first flash, or at least 1 / rate after
--     its last accepted one; an accepted flash is remembered
-- Pure: no Roblox API and no Kit; every value is passed in. State: each holder's and limiter's own; the module holds none.
-- ModuleScript at ReplicatedStorage.DalbitClub.StadiumLedSeams. Mirror of studio/club/client/StadiumLedSeams.luau.
-- Test: studio/club/tests/show/stadium_led_patterns.luau.
local BeatMap = require("./Show/BeatMap")
local SectionMap = require("./Show/Laser/SectionMap")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Bar = SectionMap.Bar

export type Step = "calm" | "groove" | "build" | "drop"
local STEP: { Calm: Step, Groove: Step, Build: Step, Drop: Step } =
	{ Calm = "calm", Groove = "groove", Build = "build", Drop = "drop" }
table.freeze(STEP)

-- this frame's place in the track's energy plan
export type Now = { beat: number, bps: number, step: Step, buildStep: number, stepBar: number }

-- a track's steps: its maps, its tempo, and each bar's step, build step and bars into its stretch, by bar index
type Track = {
	map: SectionMap.Map,
	beats: BeatMap.BeatMap,
	bps: number,
	steps: { Step },
	buildSteps: { number },
	stepBars: { number },
}

export type Steps = {
	tracks: { [string]: TrackAnalysis },
	sections: SectionMap.Params,
	warn: ClubWarn.Warner,
	key: string?,
	track: Track?,
	now: Now,
}

export type Limiter = { gap: number, last: { [string]: number } }

local SECONDS_PER_MINUTE = 60
local FIRST_BUILD_STEP = 1 -- a bar's build step outside a build
local LABEL = ShowNames.SectionLabel

local StadiumLedSeams = {}
StadiumLedSeams.Step = STEP

local function stepOf(bar: Bar): Step
	if bar.number == 0 or bar.dark or bar.rest then
		return STEP.Calm
	elseif bar.label == LABEL.Build then
		return STEP.Build
	elseif bar.label == LABEL.Drop then
		return STEP.Drop
	elseif bar.label == LABEL.Intro or bar.label == LABEL.Breakdown or bar.label == LABEL.Outro then
		return STEP.Calm
	end
	return STEP.Groove
end

-- whether bar i starts a new stretch after bar i - 1
local function startsStretch(bars: { Bar }, steps: { Step }, i: number): boolean
	if i == 1 or steps[i] ~= steps[i - 1] or bars[i].dropStart then
		return true
	end
	return steps[i] ~= STEP.Build and bars[i].section ~= bars[i - 1].section
end

local function trackOf(map: SectionMap.Map, beats: BeatMap.BeatMap, bps: number): Track
	local bars = map.bars
	local steps: { Step }, buildSteps: { number }, stepBars: { number } = {}, {}, {}
	for i, bar in bars do
		steps[i] = stepOf(bar)
		local built = bar.buildStep
		buildSteps[i] = if steps[i] == STEP.Build and built ~= nil then built else FIRST_BUILD_STEP
		stepBars[i] = if startsStretch(bars, steps, i) then 0 else stepBars[i - 1] + 1
	end
	return { map = map, beats = beats, bps = bps, steps = steps, buildSteps = buildSteps, stepBars = stepBars }
end

function StadiumLedSeams.steps(
	tracks: { [string]: TrackAnalysis },
	sections: SectionMap.Params,
	warn: ClubWarn.Warner
): Steps
	return {
		tracks = tracks,
		sections = sections,
		warn = warn,
		key = nil,
		track = nil,
		now = { beat = 0, bps = 0, step = STEP.Calm, buildStep = FIRST_BUILD_STEP, stepBar = 0 },
	}
end

-- the held track's steps, compiled when trackKey is new
local function heldOf(s: Steps, trackKey: string): Track?
	if s.key == trackKey then
		return s.track
	end
	s.key, s.track = trackKey, nil
	local analysis = s.tracks[trackKey]
	if analysis == nil then
		s.warn("the track has no logged analysis; the ring LEDs keep the walls' own pattern", trackKey)
		return nil
	end
	local map = SectionMap.compile(analysis, s.sections)
	local beats = BeatMap.fromAnalysis(analysis)
	local bpm = BeatMap.meanBpm(analysis)
	if not map.ok or not beats.ok or bpm == nil then
		s.warn(
			"the section map, beat map or tempo refuses the track; the ring LEDs keep the walls' own pattern",
			trackKey
		)
		return nil
	end
	s.track = trackOf(map.value, beats.value, bpm / SECONDS_PER_MINUTE)
	return s.track
end

function StadiumLedSeams.stepAt(s: Steps, trackKey: string?, songTime: number): Now?
	if trackKey == nil then
		return nil
	end
	local track = heldOf(s, trackKey)
	if track == nil then
		return nil
	end
	local beat = BeatMap.beatAt(track.beats, songTime)
	if beat == nil then
		return nil
	end
	local now = s.now
	now.beat, now.bps = beat, track.bps
	local bar = SectionMap.barAt(track.map, beat)
	if bar == nil then
		now.step, now.buildStep, now.stepBar = STEP.Calm, FIRST_BUILD_STEP, 0
	else
		local i = bar.index
		now.step, now.buildStep, now.stepBar = track.steps[i], track.buildSteps[i], track.stepBars[i]
	end
	return now
end

function StadiumLedSeams.limiter(rate: number): Limiter
	return { gap = 1 / rate, last = {} }
end

function StadiumLedSeams.allow(l: Limiter, key: string, t: number): boolean
	local last = l.last[key]
	if last ~= nil and t - last < l.gap then
		return false
	end
	l.last[key] = t
	return true
end

return table.freeze(StadiumLedSeams)
