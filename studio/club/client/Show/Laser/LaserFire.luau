--!strict
-- LaserFire: whether a fired beam is on at a frame (brief 76 items 1, 2, 5, 9, 24 and 25). Outside intro and calm, a
-- shape's beams fire in short bursts on the beat instead of staying lit while they move. Every burst starts on a grid
-- counted from its bar's downbeat, `every` beats apart, and lasts OnShare of that gap. The rule by phase
-- (Kit.LaserEngine.Engine.Fire):
--   - intro, calm, rest and between: steady, always on (no record);
--   - main: every EveryBeats.Main beats;
--   - build: the gap quickens bar by bar (item 20: per bar), from BuildEveryBeats.From at the build's first bar to
--     BuildEveryBeats.To at its last, each bar's gap a straight step between them;
--   main's and a build's gap is then raised to the least gap and snapped to a whole number of bursts a bar (the largest
--   count whose gap is still at least it), so the bar line never cuts a burst;
--   - drop: rapid bursts up to the flash limit (item 5): the gap is the finest halving of a beat (1, 1/2, 1/4, ...) that
--     is still at least the least gap at the stretch's fastest beat, so the bursts stay on the beat. A drop's first bar
--     (item 24: "as fast as a flash can still be seen") takes the PeakHoldFrames least gap and may also step by
--     PeakDivisors of a beat (item 25: thirds and sixths).
-- The least gap is the larger of the flash gap, 1 / DropBurstRate seconds (the flash limit itself: one laser's flashes
-- a second at most), and the hold over OnShare: a burst fills OnShare of its gap and lasts at least its hold, HoldFrames
-- (PeakHoldFrames in a drop's first bar) over FramesPerSecond seconds (item 24: "every laser flash holds at least about
-- 4 frames"). OnShare is under 1, so an off follows
-- each on (item 1: "a short burst on, off between"). A fired beam snaps fully on and cuts off with no fade (item 9).
-- The same hold binds every other flash a laser fires on its own (the strobe lattice, the chase steps): floors gives
-- the engine their least on-time and gap in beats at a stretch's fastest beat.
--
-- API:
--   LaserFire.record(tuning, phase, bars, secondsPerBeat, dropStart, barBeats) -> Fire?   a stretch's firing record
--                                                   (nil: steady: intro, calm, rest and between, or no finite tempo):
--                                                   bars the shape's length its build ramp counts across (frame.bar 0
--                                                   to bars - 1), secondsPerBeat the stretch's fastest beat, dropStart
--                                                   whether the stretch opens a drop (its first bar is the peak bar),
--                                                   barBeats the beats in a bar
--   LaserFire.grid(tuning, fire, bar) -> (every, on) the burst grid's gap and a burst's length, in beats, in the frame's
--                                                   bar `bar` (frame.bar's terms)
--   LaserFire.burst(tuning, fire, frame) -> (start, on)   the burst holding the frame: its start in beats into the
--                                                   frame's bar (frame.beat's terms) and its length
--   LaserFire.isOn(tuning, fire, frame) -> boolean  whether a beam drawn in this frame is on: fire is the stretch's
--                                                   firing record (LaserDraw.Step.fire, nil: steady), frame its
--                                                   timing (LaserField.Frame)
--   LaserFire.pieceHolds(tuning, fire, frame, stepBeats) -> boolean   whether the burst's piece inside the frame's
--                                                   step lasts at least the stretch's hold (a drop's first bar's peak
--                                                   hold): a shape that moves its lit place every stepBeats (from the
--                                                   shape's first bar) shows a burst only in pieces that hold, so a
--                                                   burst a step boundary clips never leaves a sliver
--   LaserFire.floors(tuning, secondsPerBeat) -> (on, gap)   the least a laser's flash lasts and the least gap between
--                                                   two, in beats at that beat length: HoldFrames' seconds, and that
--                                                   over OnShare with the flash gap as its floor (0, 0 for no finite
--                                                   beat)
--   LaserFire.halving(gapBeats) -> number           the finest halving of a beat (1, 1/2, 1/4, ...) at least gapBeats
--                                                   (gapBeats itself when over a beat)
-- Types: Tuning (Kit.LaserEngine.Engine.Fire), Fire (a stretch's firing record).
-- Pure: no Roblox API, no Kit, no random source. Allocation: record its record. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFire. Mirror of studio/club/client/Show/Laser/LaserFire.luau. Test:
-- studio/club/tests/show/laser_fire.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Frame = LaserFieldTypes.Frame

-- Kit.LaserEngine.Engine.Fire
export type Tuning = {
	FramesPerSecond: number,
	HoldFrames: number,
	PeakHoldFrames: number,
	OnShare: number,
	PeakDivisors: { number },
	EveryBeats: { Main: number },
	BuildEveryBeats: { From: number, To: number },
	DropBurstRate: number,
}
-- a stretch's firing record: the phase whose rule it fires by; firstBar the frame.bar its build ramp starts at and bars
-- the bars the ramp runs across; everyBeats the least gap in beats at the stretch's fastest beat (a drop: its own
-- gap, the header's drop rule); peakEveryBeats a drop's first bar's gap (nil: no peak bar, the stretch's own gap);
-- barBeats the beats in a bar; holdBeats and peakHoldBeats the hold in beats at the stretch's fastest beat, a drop's
-- first bar's the peak one (nil with peakEveryBeats)
export type Fire = {
	phase: LaserNames.Phase,
	firstBar: number,
	bars: number,
	everyBeats: number,
	peakEveryBeats: number?,
	barBeats: number,
	holdBeats: number,
	peakHoldBeats: number?,
}

local PHASE = LaserNames.Phase
-- slack on a bar's count of gaps, so a gap that divides the bar exactly keeps its count in floating point
local COUNT_SLACK = 1e-9

local LaserFire = {}

-- whether the phase fires in bursts
local function fires(phase: LaserNames.Phase): boolean
	return phase == PHASE.Main or phase == PHASE.Build or phase == PHASE.Drop
end

-- the finest halving of a beat still at least gapBeats (gapBeats itself when over a beat)
function LaserFire.halving(gapBeats: number): number
	local every = 1
	while every / 2 >= gapBeats do
		every /= 2
	end
	return math.max(every, gapBeats)
end

-- the finest of the halvings and the beat's divisors still at least gapBeats
local function finest(gapBeats: number, divisors: { number }): number
	local every = LaserFire.halving(gapBeats)
	for _, divisor in divisors do
		local length = 1 / divisor
		if length >= gapBeats and length < every then
			every = length
		end
	end
	return every
end

-- a hold of frames frames, in seconds
local function holdSeconds(tuning: Tuning, frames: number): number
	return frames / tuning.FramesPerSecond
end

-- the least gap in beats at secondsPerBeat for a hold of frames frames: its seconds over OnShare, never under the flash gap
local function leastGap(tuning: Tuning, frames: number, secondsPerBeat: number): number
	return math.max(holdSeconds(tuning, frames) / tuning.OnShare, 1 / tuning.DropBurstRate) / secondsPerBeat
end

-- the gap snapped to the bar: its bar over the whole number of gaps it holds, so the gap is at least as long
local function onBar(every: number, barBeats: number): number
	return barBeats / math.max(1, math.floor(barBeats / every + COUNT_SLACK))
end

local function isFinite(x: number): boolean
	return x > 0 and x < math.huge
end

function LaserFire.floors(tuning: Tuning, secondsPerBeat: number): (number, number)
	local gap = leastGap(tuning, tuning.HoldFrames, secondsPerBeat)
	if not isFinite(gap) then
		return 0, 0
	end
	return holdSeconds(tuning, tuning.HoldFrames) / secondsPerBeat, gap
end

function LaserFire.record(
	tuning: Tuning,
	phase: LaserNames.Phase,
	bars: number,
	secondsPerBeat: number,
	dropStart: boolean,
	barBeats: number
): Fire?
	local gap = leastGap(tuning, tuning.HoldFrames, secondsPerBeat)
	if not fires(phase) or not isFinite(gap) then
		return nil
	end
	local every = gap
	local peak: number? = nil
	local peakHold: number? = nil
	if phase == PHASE.Drop then
		every = LaserFire.halving(gap)
		if dropStart then
			peak = finest(leastGap(tuning, tuning.PeakHoldFrames, secondsPerBeat), tuning.PeakDivisors)
			peakHold = holdSeconds(tuning, tuning.PeakHoldFrames) / secondsPerBeat
		end
	end
	return table.freeze({
		phase = phase,
		firstBar = 0,
		bars = math.max(1, bars),
		everyBeats = every,
		peakEveryBeats = peak,
		barBeats = barBeats,
		holdBeats = holdSeconds(tuning, tuning.HoldFrames) / secondsPerBeat,
		peakHoldBeats = peakHold,
	})
end

function LaserFire.grid(tuning: Tuning, fire: Fire, bar: number): (number, number)
	local every = fire.everyBeats
	if fire.phase == PHASE.Main then
		every = onBar(math.max(tuning.EveryBeats.Main, every), fire.barBeats)
	elseif fire.phase == PHASE.Build then
		local ramp = tuning.BuildEveryBeats
		local last = fire.bars - 1
		local k = math.clamp(math.floor(bar) - fire.firstBar, 0, last)
		local share = if last > 0 then k / last else 1
		every = onBar(math.max(ramp.From + share * (ramp.To - ramp.From), every), fire.barBeats)
	elseif fire.peakEveryBeats ~= nil and math.floor(bar) <= fire.firstBar then
		every = fire.peakEveryBeats
	end
	return every, every * tuning.OnShare
end

function LaserFire.burst(tuning: Tuning, fire: Fire, frame: Frame): (number, number)
	local every, on = LaserFire.grid(tuning, fire, frame.bar)
	return every * math.floor(math.max(frame.beat, 0) / every), on
end

function LaserFire.pieceHolds(tuning: Tuning, fire: Fire, frame: Frame, stepBeats: number): boolean
	if not (stepBeats > 0) then
		return true
	end
	local start, on = LaserFire.burst(tuning, fire, frame)
	local peak = fire.peakHoldBeats
	local holdBeats = if peak ~= nil and math.floor(frame.bar) <= fire.firstBar then peak else fire.holdBeats
	-- the step holding the frame: steps count from the shape's first bar, so a bar's start is whole bars in
	local barStart = math.floor(frame.bar) * frame.barBeats
	local stepStart = math.floor((barStart + frame.beat) / stepBeats) * stepBeats - barStart
	return math.min(start + on, stepStart + stepBeats) - math.max(start, stepStart) >= holdBeats
end

function LaserFire.isOn(tuning: Tuning, fire: Fire?, frame: Frame): boolean
	if fire == nil then
		return true
	end
	local start, on = LaserFire.burst(tuning, fire, frame)
	return frame.beat - start < on
end

return table.freeze(LaserFire)
