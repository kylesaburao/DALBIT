--!strict
-- The two inputs the stadium's ring LED patterns (StadiumLedPatterns, brief 57) take from the show:
--   - the energy step (brief 55 item 18's plan), Show/Laser/EnergyStep's, the one source the lasers read too, with the bars
--     since its stretch began;
--   - the per-run flash limit (brief 55 items 6 and 7): each run's flashes at least 1 / rate apart. It stands in for b1's
--     FlashGuard.emitters(), FlashGuard.emitter(state, key, t, rate) and FlashGuard.emitterKey(family, emitterId?), with
--     their shapes and rules, so the switch is the three calls.
--   StadiumLedSeams.Step: EnergyStep.Step (Calm, Groove, Build, Drop)
--   StadiumLedSeams.steps(tracks, sections, warn) -> Steps
--     a venue's holder over its logged analyses by Kit.Sound.Assets key (RaveRigVenue's handle.tracks), its section values
--     (Kit.LaserEngine.Sections) and a ClubWarn warner; one track held at a time, as HazeSwell holds its swell
--   StadiumLedSeams.stepAt(steps, trackKey, songTime) -> Now?
--     the playing track's beat (BeatMap of its analysis), beats a second (its mean BPM over 60), energy step and build
--     step (EnergyStep.at's, at least 1, so 1 outside a build), the bars since the step's stretch began and the bar it is
--     in (bar: the section map's bar index, inBars true; before the first bar or past the track's end, inBars false and
--     bar the count of BarBeats beats from beat 0), compiled on the
--     first ask for trackKey (EnergyStep.compile). A stretch starts where the step changes, at a drop's downbeat and where
--     a new section of the same step begins (a build's bars stay one stretch). A beat before the first bar or past the
--     track's end is Calm. nil with no track (nil), and nil, warned once per track, for a key the tracks don't hold, a
--     track EnergyStep or the beat map refuses, or one with no tempo. The record is reused
--   StadiumLedSeams.emitters() -> Emitters
--   StadiumLedSeams.emitter(state, key, t, rate) -> boolean
--     whether key may flash at time t (seconds): its first flash; the same t as its last accepted one (the same flash); a
--     t before its last (a seek back, and the key starts again); else when t is at least 1 / rate after its last. A
--     non-finite t or rate is refused. An accepted flash is remembered
--   StadiumLedSeams.emitterKey(family, emitterId?) -> string: an emitter's key, the family alone with no id
-- Pure: no Roblox API and no Kit; every value is passed in. State: each holder's and emitter state's own; the module
-- holds none. ModuleScript at ReplicatedStorage.DalbitClub.StadiumLedSeams. Mirror of
-- studio/club/client/StadiumLedSeams.luau. Test: studio/club/tests/show/stadium_led_patterns.luau.
local BeatMap = require("./Show/BeatMap")
local EnergyStep = require("./Show/Laser/EnergyStep")
local SectionMap = require("./Show/Laser/SectionMap")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Bar = SectionMap.Bar

export type Step = EnergyStep.Step
local STEP = EnergyStep.Step

-- this frame's place in the track's energy plan
export type Now = {
	beat: number,
	bps: number,
	step: Step,
	buildStep: number,
	stepBar: number,
	bar: number,
	inBars: boolean,
}

-- a track's steps: EnergyStep's, its beat map, its tempo, and each bar's bars into its stretch, by bar index
type Track = {
	steps: EnergyStep.Steps,
	beats: BeatMap.BeatMap,
	bps: number,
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

-- each key's last accepted flash time
export type Emitters = { last: { [string]: number } }

local SECONDS_PER_MINUTE = 60
local FIRST_BUILD_STEP = 1 -- a bar's build step outside a build
local KEY_SEP = "/" -- between an emitter key's family and its id

local StadiumLedSeams = {}
StadiumLedSeams.Step = STEP

-- whether bar i starts a new stretch after bar i - 1
local function startsStretch(bars: { Bar }, moments: { EnergyStep.Moment }, i: number): boolean
	if i == 1 or moments[i].step ~= moments[i - 1].step or bars[i].dropStart then
		return true
	end
	return moments[i].step ~= STEP.Build and bars[i].section ~= bars[i - 1].section
end

local function trackOf(steps: EnergyStep.Steps, beats: BeatMap.BeatMap, bps: number): Track
	local bars, moments = steps.map.bars, steps.moments
	local stepBars: { number } = table.create(#bars)
	for i in bars do
		stepBars[i] = if startsStretch(bars, moments, i) then 0 else stepBars[i - 1] + 1
	end
	return { steps = steps, beats = beats, bps = bps, stepBars = stepBars }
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
		now = {
			beat = 0,
			bps = 0,
			step = STEP.Calm,
			buildStep = FIRST_BUILD_STEP,
			stepBar = 0,
			bar = 0,
			inBars = false,
		},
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
	local steps = EnergyStep.compile(analysis, s.sections)
	local beats = BeatMap.fromAnalysis(analysis)
	local bpm = BeatMap.meanBpm(analysis)
	if not steps.ok or not beats.ok or bpm == nil then
		s.warn(
			"the energy steps, beat map or tempo refuse the track; the ring LEDs keep the walls' own pattern",
			trackKey
		)
		return nil
	end
	s.track = trackOf(steps.value, beats.value, bpm / SECONDS_PER_MINUTE)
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
	local bar = SectionMap.barAt(track.steps.map, beat)
	local moment = EnergyStep.at(track.steps, beat)
	if bar == nil or moment == nil then
		-- before the first bar or past the track's end: Calm
		now.step, now.buildStep, now.stepBar = STEP.Calm, FIRST_BUILD_STEP, 0
		now.bar, now.inBars = math.floor(beat / s.sections.BarBeats), false
	else
		now.step = moment.step
		now.buildStep = math.max(moment.buildStep, FIRST_BUILD_STEP)
		now.stepBar = track.stepBars[bar.index]
		now.bar, now.inBars = bar.index, true
	end
	return now
end

function StadiumLedSeams.emitters(): Emitters
	return { last = {} }
end

function StadiumLedSeams.emitter(state: Emitters, key: string, t: number, rate: number): boolean
	if not BeatMap.isFinite(t) or not BeatMap.isFinite(rate) then
		return false
	end
	local last = state.last[key]
	if last ~= nil and t > last and t - last < 1 / rate then
		return false
	end
	state.last[key] = t
	return true
end

function StadiumLedSeams.emitterKey(family: string, emitterId: string?): string
	return if emitterId ~= nil then family .. KEY_SEP .. emitterId else family
end

return table.freeze(StadiumLedSeams)
