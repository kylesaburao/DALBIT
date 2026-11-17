--!strict
-- LaserFire: whether a fired beam is on at a frame (brief 76 items 1, 2, 5 and 9). Outside intro and calm, a shape's
-- beams fire in short bursts on the beat instead of staying lit while they move. Every burst starts on a grid counted
-- from its bar's downbeat, `every` beats apart, and lasts `on` beats. The rule by phase (Kit.LaserEngine.Engine.Fire):
--   - intro, calm, rest and between: steady, always on (no record);
--   - main: every EveryBeats.Main beats, on for OnBeats.Main;
--   - build: the gap quickens bar by bar (item 20: per bar), from BuildEveryBeats.From at the build's first bar to
--     BuildEveryBeats.To at its last, each bar's gap a straight step between them; on for OnBeats.Build;
--   - drop: rapid bursts up to the flash limit (item 5): the gap is the finest halving of a beat (1, 1/2, 1/4, ...)
--     that is still at least the flash gap at the stretch's fastest beat, so the bursts stay on the beat; on for
--     OnBeats.Drop.
-- The flash gap is 1 / DropBurstRate seconds (the flash limit itself: one laser's flashes a second at most). No gap is
-- shorter than it, so one laser's bursts never come faster than the limit by their own grid. A burst lasts at most half
-- its gap, so an off follows each on (item 1: "a short burst on, off between"). A fired beam snaps fully on and cuts off
-- with no fade (item 9).
--
-- API:
--   LaserFire.record(tuning, phase, bars, secondsPerBeat) -> Fire?   a stretch's firing record (nil: steady: intro,
--                                                   calm, rest and between, or no finite tempo): bars the shape's
--                                                   length its build ramp counts across (frame.bar 0 to bars - 1),
--                                                   secondsPerBeat the stretch's fastest beat
--   LaserFire.grid(tuning, fire, bar) -> (every, on) the burst grid's gap and a burst's length, in beats, in the frame's
--                                                   bar `bar` (frame.bar's terms)
--   LaserFire.burst(tuning, fire, frame) -> (start, on)   the burst holding the frame: its start in beats into the
--                                                   frame's bar (frame.beat's terms) and its length
--   LaserFire.isOn(tuning, fire, frame) -> boolean  whether a beam drawn in this frame is on: fire is the stretch's
--                                                   firing record (LaserDraw.Step.fire, nil: steady), frame its
--                                                   timing (LaserField.Frame)
-- Types: Tuning (Kit.LaserEngine.Engine.Fire), Fire (a stretch's firing record).
-- Pure: no Roblox API, no Kit, no random source. Allocation: record its record. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFire. Mirror of studio/club/client/Show/Laser/LaserFire.luau. Test:
-- studio/club/tests/show/laser_fire.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Frame = LaserFieldTypes.Frame

-- Kit.LaserEngine.Engine.Fire
export type Tuning = {
	OnBeats: { Main: number, Build: number, Drop: number },
	EveryBeats: { Main: number },
	BuildEveryBeats: { From: number, To: number },
	DropBurstRate: number,
}
-- a stretch's firing record: the phase whose rule it fires by; firstBar the frame.bar its build ramp starts at and bars
-- the bars the ramp runs across; everyBeats the flash gap in beats at the stretch's fastest beat (a drop: its own
-- gap, the header's drop rule); onBeats a burst's longest length, its phase's OnBeats
export type Fire = {
	phase: LaserNames.Phase,
	firstBar: number,
	bars: number,
	everyBeats: number,
	onBeats: number,
}

local PHASE = LaserNames.Phase
-- a burst lasts at most this share of its gap, so an off follows each on (the header)
local ON_SHARE = 1 / 2

local LaserFire = {}

-- the phases that fire in bursts, each burst's longest length
local function onBeatsOf(tuning: Tuning, phase: LaserNames.Phase): number?
	if phase == PHASE.Main then
		return tuning.OnBeats.Main
	elseif phase == PHASE.Build then
		return tuning.OnBeats.Build
	elseif phase == PHASE.Drop then
		return tuning.OnBeats.Drop
	end
	return nil
end

-- a drop's gap: the finest halving of a beat still at least the flash gap (both in beats)
local function dropGap(gapBeats: number): number
	local every = 1
	while every / 2 >= gapBeats do
		every /= 2
	end
	return math.max(every, gapBeats)
end

function LaserFire.record(tuning: Tuning, phase: LaserNames.Phase, bars: number, secondsPerBeat: number): Fire?
	local on = onBeatsOf(tuning, phase)
	local gapBeats = 1 / (tuning.DropBurstRate * secondsPerBeat)
	if on == nil or not (gapBeats > 0 and gapBeats < math.huge) then
		return nil
	end
	local every = if phase == PHASE.Drop then dropGap(gapBeats) else gapBeats
	return table.freeze({ phase = phase, firstBar = 0, bars = math.max(1, bars), everyBeats = every, onBeats = on })
end

function LaserFire.grid(tuning: Tuning, fire: Fire, bar: number): (number, number)
	local every = fire.everyBeats
	if fire.phase == PHASE.Main then
		every = math.max(tuning.EveryBeats.Main, every)
	elseif fire.phase == PHASE.Build then
		local ramp = tuning.BuildEveryBeats
		local last = fire.bars - 1
		local k = math.clamp(math.floor(bar) - fire.firstBar, 0, last)
		local share = if last > 0 then k / last else 1
		every = math.max(ramp.From + share * (ramp.To - ramp.From), every)
	end
	return every, math.min(fire.onBeats, every * ON_SHARE)
end

function LaserFire.burst(tuning: Tuning, fire: Fire, frame: Frame): (number, number)
	local every, on = LaserFire.grid(tuning, fire, frame.bar)
	return every * math.floor(math.max(frame.beat, 0) / every), on
end

function LaserFire.isOn(tuning: Tuning, fire: Fire?, frame: Frame): boolean
	if fire == nil then
		return true
	end
	local start, on = LaserFire.burst(tuning, fire, frame)
	return frame.beat - start < on
end

return table.freeze(LaserFire)
