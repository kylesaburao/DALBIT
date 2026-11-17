--!strict
-- LaserFire: whether a fired beam is on at a frame (brief 76 items 1, 2, 5 and 9). Outside intro and calm, a shape's
-- beams fire in short bursts on the beat instead of staying lit while they move. Every burst starts on a grid counted
-- from its bar's downbeat, `every` beats apart, and lasts `on` beats. The rule by phase (Kit.LaserEngine.Fire):
--   - intro, calm, rest and between: steady, always on (no record);
--   - main: every EveryBeats.Main beats, on for OnBeats.Main;
--   - build: the gap quickens bar by bar (item 20: per bar), from BuildEveryBeats.From at the build's first bar to
--     BuildEveryBeats.To at its last, each bar's gap a straight step between them; on for OnBeats.Build;
--   - drop: rapid bursts up to the flash limit (item 5), at DropBurstRate a second, kept on the beat: the gap is the
--     coarsest halving of a beat (1, 1/2, 1/4, ...) that still reaches DropBurstRate at the stretch's fastest beat, and
--     never under the flash gap; on for OnBeats.Drop.
-- No gap is ever shorter than the flash gap (Fire.gapBeats), so one laser's bursts never come faster than the limit by
-- their own grid. A burst never lasts past half its gap, so an off always follows each on (item 1: "a short burst on,
-- off between"). A fired beam snaps fully on and cuts off with no fade (item 9).
--
-- API:
--   LaserFire.record(tuning, phase, bars, secondsPerBeat, gapSeconds) -> Fire?   a stretch's firing record (nil:
--                                                   steady: intro, calm, rest and between, or no finite tempo): bars
--                                                   the shape's length its build ramp counts across (frame.bar 0 to
--                                                   bars - 1), secondsPerBeat the stretch's fastest beat, gapSeconds
--                                                   the flash gap (1 / Kit.ClubLife.Show.Flash.MaxRate)
--   LaserFire.burst(tuning, fire, frame) -> (start, every, on)   the burst holding the frame: its start, in beats into
--                                                   the frame's bar (frame.beat's terms), its grid's gap and its length
--   LaserFire.isOn(tuning, fire, frame) -> boolean  whether a beam drawn in this frame is on: fire is the stretch's
--                                                   firing record (LaserDraw.Step.fire, nil: steady), frame its
--                                                   timing (LaserField.Frame)
-- Types: Tuning (Kit.LaserEngine.Fire), Fire (a stretch's firing record).
-- Pure: no Roblox API, no Kit, no random source. Allocation: record its record. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFire. Mirror of studio/club/client/Show/Laser/LaserFire.luau. Test:
-- studio/club/tests/show/laser_fire.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

type Frame = LaserFieldTypes.Frame

-- Kit.LaserEngine.Fire
export type Tuning = {
	OnBeats: { Main: number, Build: number, Drop: number },
	EveryBeats: { Main: number },
	BuildEveryBeats: { From: number, To: number },
	DropBurstRate: number,
}
-- a stretch's firing record: the phase whose rule it fires by; firstBar the frame.bar its build ramp starts at and bars
-- the bars the ramp runs across; gapBeats the flash gap in beats at the stretch's fastest beat, and dropBeats a drop's
-- gap (the header's drop rule; the flash gap elsewhere)
export type Fire = {
	phase: LaserNames.Phase,
	firstBar: number,
	bars: number,
	gapBeats: number,
	dropBeats: number,
}

local PHASE = LaserNames.Phase
-- a burst lasts at most this share of its gap, so an off follows each on (the header)
local ON_SHARE = 1 / 2

local LaserFire = {}

-- the phases that fire in bursts
local FIRED: { [string]: boolean } = table.freeze({ [PHASE.Main] = true, [PHASE.Build] = true, [PHASE.Drop] = true })

-- a drop's gap: the coarsest halving of a beat that reaches the burst rate at the fastest beat, never under the flash gap
local function dropGap(tuning: Tuning, secondsPerBeat: number, gapBeats: number): number
	local wanted = math.max(1 / (tuning.DropBurstRate * secondsPerBeat), gapBeats)
	local every = 1
	while every / 2 >= wanted do
		every /= 2
	end
	return every
end

function LaserFire.record(
	tuning: Tuning,
	phase: LaserNames.Phase,
	bars: number,
	secondsPerBeat: number,
	gapSeconds: number
): Fire?
	local gapBeats = gapSeconds / secondsPerBeat
	if not FIRED[phase] or not (secondsPerBeat > 0 and gapBeats > 0 and gapBeats < math.huge) then
		return nil
	end
	local drop = if phase == PHASE.Drop then dropGap(tuning, secondsPerBeat, gapBeats) else gapBeats
	return table.freeze({ phase = phase, firstBar = 0, bars = math.max(1, bars), gapBeats = gapBeats, dropBeats = drop })
end

-- the grid's gap and the burst's length at the frame (the header's rule by phase)
local function grid(tuning: Tuning, fire: Fire, frame: Frame): (number, number)
	local every, on
	if fire.phase == PHASE.Main then
		every, on = tuning.EveryBeats.Main, tuning.OnBeats.Main
	elseif fire.phase == PHASE.Build then
		local ramp = tuning.BuildEveryBeats
		local last = fire.bars - 1
		local bar = math.clamp(math.floor(frame.bar) - fire.firstBar, 0, last)
		local share = if last > 0 then bar / last else 1
		every, on = ramp.From + share * (ramp.To - ramp.From), tuning.OnBeats.Build
	else
		every, on = fire.dropBeats, tuning.OnBeats.Drop
	end
	every = math.max(every, fire.gapBeats)
	return every, math.min(on, every * ON_SHARE)
end

function LaserFire.burst(tuning: Tuning, fire: Fire, frame: Frame): (number, number, number)
	local every, on = grid(tuning, fire, frame)
	local into = math.max(frame.beat, 0)
	return every * math.floor(into / every), every, on
end

function LaserFire.isOn(tuning: Tuning, fire: Fire?, frame: Frame): boolean
	if fire == nil then
		return true
	end
	local start, _, on = LaserFire.burst(tuning, fire, frame)
	return frame.beat - start < on
end

return table.freeze(LaserFire)
