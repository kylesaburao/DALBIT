--!strict
-- EnergyStep: the energy plan's step of each bar of a track (brief 55 item 18, "build in steps"), the one source of that
-- answer: the laser engine (LaserPlan) budgets its layers by it and the stadium's ring LEDs read it. The steps:
--   Calm   -- intros, breakdowns, outros, quiet main bars, rests and the pickup: up to Kit.LaserEngine.Engine.CalmBeams
--          -- slow beams (item 9)
--   Groove -- a main section, the steady groove: its fan moves on every laser at one beam each, to the venue's beam
--          -- cap (brief 76 item 16, Kit.LaserEngine.Engine.MainAllLasers), any other shape one neighbour group, up to
--          -- GrooveBeams beams
--   Build  -- a build: groups join with its steps, faster (brief 51 items 23 and 73)
--   Drop   -- a drop: the venue-wide shapes, to the venue's beam cap
-- A bar's step follows its score phase (LaserScore.phaseOf, on SectionMap's bars): between, intro, calm and rest are
-- Calm, main Groove, build Build, drop Drop.
--
-- API:
--   EnergyStep.Step: { Calm, Groove, Build, Drop }   the steps' names
--   EnergyStep.ofPhase(phase) -> Step                 a score phase's step
--   EnergyStep.compile(analysis, sections) -> Outcome<Steps>
--     the track's steps from SectionMap.compile(analysis, sections) (Kit.LaserEngine.Sections): one Moment per bar;
--     Reason.InvalidInput when the section map refuses the track
--   EnergyStep.at(steps, beat) -> Moment?
--     the bar's moment at a beat: { step, buildStep (the build's 2-bar step, SectionMap's buildStep; 0 outside a
--     build), barStart (the beat of the bar's downbeat, the pickup's first beat before the first downbeat) }; nil
--     before the first bar, at or past the track's end, or for a non-finite beat. Allocates nothing: the moments are
--     the compile's, frozen
-- Pure: no Roblox API and no Kit; every value is passed in. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.EnergyStep. Mirror of studio/club/client/Show/Laser/EnergyStep.luau. Test:
-- studio/club/tests/show/energy_step.luau.
local LaserNames = require("./LaserNames")
local LaserScore = require("./LaserScore")
local SectionMap = require("./SectionMap")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Phase = LaserNames.Phase

export type Step = "calm" | "groove" | "build" | "drop"
export type Moment = { step: Step, buildStep: number, barStart: number }
export type Steps = { map: SectionMap.Map, moments: { Moment } }

local STEP: { Calm: Step, Groove: Step, Build: Step, Drop: Step } =
	{ Calm = "calm", Groove = "groove", Build = "build", Drop = "drop" }
local PHASE = LaserNames.Phase
local OF_PHASE: { [Phase]: Step } = table.freeze({
	[PHASE.Between] = STEP.Calm,
	[PHASE.Intro] = STEP.Calm,
	[PHASE.Calm] = STEP.Calm,
	[PHASE.Rest] = STEP.Calm,
	[PHASE.Main] = STEP.Groove,
	[PHASE.Build] = STEP.Build,
	[PHASE.Drop] = STEP.Drop,
})

local EnergyStep = {}

EnergyStep.Step = table.freeze(STEP)

function EnergyStep.ofPhase(phase: Phase): Step
	return OF_PHASE[phase]
end

function EnergyStep.compile(analysis: ShowTypes.TrackAnalysis, sections: SectionMap.Params): Outcome<Steps>
	local outcome = SectionMap.compile(analysis, sections)
	if not outcome.ok then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local map = outcome.value
	local moments: { Moment } = table.create(#map.bars)
	for i, bar in map.bars do
		local moment: Moment = {
			step = OF_PHASE[LaserScore.phaseOf(bar)],
			buildStep = if bar.buildStep ~= nil then bar.buildStep else 0,
			barStart = bar.startBeat,
		}
		moments[i] = table.freeze(moment)
	end
	local steps: Steps = { map = map, moments = table.freeze(moments) }
	return { ok = true, value = table.freeze(steps) }
end

function EnergyStep.at(steps: Steps, beat: number): Moment?
	local bar = SectionMap.barAt(steps.map, beat)
	return if bar ~= nil then steps.moments[bar.index] else nil
end

return table.freeze(EnergyStep)
