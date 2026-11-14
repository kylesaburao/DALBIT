--!strict
-- MixBrakeRules: the arithmetic of BRAKE and its spin-up, pure (values passed in, no Roblox API); requires MixConfig only
-- (brief 61 item 213). A deck winds down to a stop, or spins back up, over a Ramp: its speed factor (a share of the deck's
-- set speed) runs linearly from `from` to `to` in `seconds` after the deck's anchor, then holds at `to`. A deck with no ramp
-- has seconds 0. DeckMath applies a ramp to a deck's position and audio rate; it requires this module.
--   MixBrakeRules.NoRamp                           the ramp of a deck winding or spinning nothing: seconds 0
--   MixBrakeRules.isBeats(beats) -> boolean        whether beats is one of MixConfig.Brake.Beats
--   MixBrakeRules.beatsOr(beats) -> number         beats when it is one of the lengths, else MixConfig.Brake.DefaultBeats
--   MixBrakeRules.length(beats, bpm) -> number?    the seconds of a full wind-down or spin-up over `beats` beats at `bpm` (the deck's
--                                                  effective BPM), nil when bpm is not above 0
--   MixBrakeRules.factor(ramp, elapsed) -> number  the speed factor `elapsed` seconds after the ramp began
--   MixBrakeRules.distance(ramp, elapsed) -> number  the share of the set speed's travel (factor integrated over elapsed): multiply by the
--                                                  set speed for song seconds
--   MixBrakeRules.active(ramp, elapsed) -> boolean whether the factor is still moving
--   MixBrakeRules.windDown(factor, length) -> Ramp the ramp from `factor` to a stop over a full wind-down of `length` seconds (it
--                                                  takes that share of it)
--   MixBrakeRules.spinUp(factor, length) -> Ramp   the ramp from `factor` to full speed over a full spin-up of `length` seconds
--   MixBrakeRules.rebase(ramp, elapsed) -> Ramp    the rest of the ramp `elapsed` seconds in (the same slope); once it is over, the ramp that
--                                                  holds its end factor (seconds 0)
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_brake_rules.luau.
local MixConfig = require("./MixConfig")

export type Ramp = { from: number, to: number, seconds: number }

local FULL = 1
local STOPPED = 0

local MixBrakeRules = {}

MixBrakeRules.NoRamp = table.freeze({ from = FULL, to = FULL, seconds = 0 } :: Ramp)

function MixBrakeRules.isBeats(beats: number): boolean
	return table.find(MixConfig.Brake.Beats, beats) ~= nil
end

function MixBrakeRules.beatsOr(beats: number): number
	if MixBrakeRules.isBeats(beats) then
		return beats
	end
	return MixConfig.Brake.DefaultBeats
end

function MixBrakeRules.length(beats: number, bpm: number): number?
	if bpm <= 0 then
		return nil
	end
	return beats * 60 / bpm
end

function MixBrakeRules.factor(ramp: Ramp, elapsed: number): number
	if ramp.seconds <= 0 then
		return ramp.to
	end
	return ramp.from + (ramp.to - ramp.from) * math.clamp(elapsed / ramp.seconds, 0, 1)
end

function MixBrakeRules.distance(ramp: Ramp, elapsed: number): number
	if elapsed <= 0 then
		return 0
	end
	local ramped = math.min(elapsed, ramp.seconds)
	local travelled = ramp.from * ramped
	if ramp.seconds > 0 then
		travelled += (ramp.to - ramp.from) * ramped * ramped / (2 * ramp.seconds)
	end
	return travelled + ramp.to * (elapsed - ramped)
end

function MixBrakeRules.active(ramp: Ramp, elapsed: number): boolean
	return elapsed < ramp.seconds
end

function MixBrakeRules.windDown(factor: number, length: number): Ramp
	return { from = factor, to = STOPPED, seconds = length * factor }
end

function MixBrakeRules.spinUp(factor: number, length: number): Ramp
	return { from = factor, to = FULL, seconds = length * (FULL - factor) }
end

function MixBrakeRules.rebase(ramp: Ramp, elapsed: number): Ramp
	if not MixBrakeRules.active(ramp, elapsed) then
		return { from = ramp.to, to = ramp.to, seconds = 0 }
	end
	return { from = MixBrakeRules.factor(ramp, elapsed), to = ramp.to, seconds = ramp.seconds - elapsed }
end

return table.freeze(MixBrakeRules)
