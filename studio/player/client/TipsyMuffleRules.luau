--!strict
-- Tipsy's muffle as numbers (brief 37 answers 105 to 115): pure Luau, no Roblox API, every time passed in. Its rules
-- are Kit.Food.Tipsy (`rules`: Steps and Muffle). It says how muffled everything the drinker hears is: a low-pass
-- cutoff in Hz (Muffle.ClearHz is no muffle) and a soft echo's wet share of the mix, 0 to 1. Applying them to the
-- sound (the mixer's) is not here. Driven by the offline tests (studio/player/tests/tipsy_muffle.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyMuffleRules. Mirror of studio/player/client/TipsyMuffleRules.luau
-- in the project folder.
--
-- The rules (the user's):
--   - per level (Muffle.CutoffHz): TIPSY none, MERRY a slight dulling, WOBBLY clearly muffled, SPINNING heavily
--     muffled but still recognisable; the echo (Muffle.EchoWet) joins from Muffle.EchoFrom, SPINNING;
--   - REDUCE MOTION turns the muffle and the echo off, and photo mode clears them while it lasts;
--   - a change eases over Muffle.Ease seconds, the cutoff in octaves; leaving photo mode eases back in;
--   - the muffle breathes with the screen sway (TipsyFxRules.swayPhase): Muffle.Breathe of its depth either way.
-- Each frame the applier calls step (eased toward the level's target), then breathe on the eased cutoff, and applies
-- the result. Both return numbers, so the frame allocates nothing.
--
-- API:
--   target(rules, level, reduceMotion, photoMode) -> (cutoffHz, echoWet)   the level's muffle to ease toward;
--                                                    (ClearHz, 0) when sober, under REDUCE MOTION or in photo mode
--   step(rules, cutoffHz, echoWet, level, reduceMotion, photoMode, dt) -> (cutoffHz, echoWet)
--                                                    one frame of dt seconds toward the target (exponential, Ease
--                                                    seconds; the cutoff in octaves); in photo mode straight to clear
--   breathe(rules, cutoffHz, sway, reduceMotion) -> cutoffHz    the eased cutoff swelled by sway (-1 to 1; 1 most
--                                                    muffled): Breathe of its depth in octaves under ClearHz, never
--                                                    above ClearHz; unchanged under REDUCE MOTION or when clear
local TipsyFxRules = require("./TipsyFxRules")

local TipsyMuffleRules = {}

-- Kit.Food.Tipsy.Muffle
export type Muffle = {
	ClearHz: number,
	CutoffHz: { number },
	EchoFrom: number,
	EchoWet: number,
	Breathe: number,
	Ease: number,
}

export type Rules = { Steps: { number }, Muffle: Muffle }

local function finite(x: number): boolean
	return x == x and math.abs(x) ~= math.huge
end

function TipsyMuffleRules.target(
	rules: Rules,
	level: number,
	reduceMotion: boolean,
	photoMode: boolean
): (number, number)
	local m = rules.Muffle
	if reduceMotion or photoMode or not finite(level) or level < 1 then
		return m.ClearHz, 0
	end
	local top = math.min(math.floor(level), #rules.Steps)
	local wet = if top >= m.EchoFrom then m.EchoWet else 0
	return m.CutoffHz[top], wet
end

-- a cutoff in octaves under ClearHz (0 at clear); a bad or out-of-range cutoff reads as clear
local function octavesUnder(m: Muffle, hz: number): number
	if not finite(hz) or hz <= 0 or hz >= m.ClearHz then
		return 0
	end
	return math.log(m.ClearHz / hz, 2)
end

function TipsyMuffleRules.step(
	rules: Rules,
	cutoffHz: number,
	echoWet: number,
	level: number,
	reduceMotion: boolean,
	photoMode: boolean,
	dt: number
): (number, number)
	local m = rules.Muffle
	local hz, wet = TipsyMuffleRules.target(rules, level, reduceMotion, photoMode)
	if photoMode then
		return hz, wet
	end
	local depth = TipsyFxRules.approach(octavesUnder(m, cutoffHz), octavesUnder(m, hz), dt, m.Ease)
	local mix = if finite(echoWet) then math.clamp(echoWet, 0, 1) else 0
	return m.ClearHz / 2 ^ depth, TipsyFxRules.approach(mix, wet, dt, m.Ease)
end

function TipsyMuffleRules.breathe(rules: Rules, cutoffHz: number, sway: number, reduceMotion: boolean): number
	local m = rules.Muffle
	local depth = octavesUnder(m, cutoffHz)
	if reduceMotion or depth <= 0 or not finite(sway) then
		return cutoffHz
	end
	local swell = m.Breathe * depth * math.clamp(sway, -1, 1)
	return math.min(cutoffHz / 2 ^ swell, m.ClearHz)
end

return table.freeze(TipsyMuffleRules)
