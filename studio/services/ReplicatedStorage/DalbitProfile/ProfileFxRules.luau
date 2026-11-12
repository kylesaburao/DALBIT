--!strict
-- The moving looks of worn pieces, pure (no Roblox API; the values are passed in) so tests/fx.luau drives it offline:
-- what a piece's effect (a Catalogue.Fx name) makes of the clock and the beat. ProfileFxClient is the glue that finds
-- the parts and writes these values to them.
--
--   ProfileFxRules.level(Fx, E, effect, t, beat) -> number
--       -- a glow's level, 1 (as built) down to 1 - Depth, for Pulse, Shimmer and Breathe: t the clock in seconds, beat
--       -- the beat's envelope 0 to 1 in ECLIPSE or the hall and nil elsewhere (Pulse then stays at 1; Shimmer sparkles alone).
--       -- Any other effect is 1
--   ProfileFxRules.beatAt(clubBeat, inClub, hallPulse, inHall) -> number?
--       -- the beat a part reads: ClubRig's Beat while the part is inside ECLIPSE, else the hall lights' HallPulse while it
--       -- is inside the hall's gate, else nil (either source nil when it isn't there)
--   ProfileFxRules.mix(E, t) -> number
--       -- Drift's mix, 0 (the part's own colour) to 1 (its target's), a smooth swing with the period, starting at 0
--   ProfileFxRules.isGlow(Fx, effect) -> boolean
--       -- whether level applies to the effect (the rest drift)
--   ProfileFxRules.transparency(rest, level) -> number
--       -- the part's transparency at a level: its rest value raised toward clear by the level's dip
-- E is Kit.Profile.Effects, Fx is Catalogue.Fx. Offline test: tests/fx.luau.
-- ModuleScript at ReplicatedStorage.DalbitProfile.ProfileFxRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau in the project folder.

export type Fx = { Pulse: string, Shimmer: string, Breathe: string, Drift: string }
export type Effects = {
	Pulse: { Depth: number },
	Shimmer: { PeriodA: number, PeriodB: number, Depth: number, BeatDepth: number },
	Breathe: { Period: number, Depth: number },
	Drift: { Period: number },
}

local TAU = 2 * math.pi

local ProfileFxRules = {}

-- the beat's dip: the glow at 1 on the beat and Depth lower between beats
local function beatLevel(depth: number, beat: number): number
	return 1 - depth * (1 - math.clamp(beat, 0, 1))
end

function ProfileFxRules.isGlow(Fx: Fx, effect: string): boolean
	return effect == Fx.Pulse or effect == Fx.Shimmer or effect == Fx.Breathe
end

function ProfileFxRules.level(Fx: Fx, E: Effects, effect: string, t: number, beat: number?): number
	if effect == Fx.Pulse then
		return if beat ~= nil then beatLevel(E.Pulse.Depth, beat) else 1
	elseif effect == Fx.Shimmer then
		local S = E.Shimmer
		local sparkle = 0.5 + 0.25 * (math.sin(TAU * t / S.PeriodA) + math.sin(TAU * t / S.PeriodB))
		local level = 1 - S.Depth * sparkle
		return if beat ~= nil then level * beatLevel(S.BeatDepth, beat) else level
	elseif effect == Fx.Breathe then
		local B = E.Breathe
		return 1 - B.Depth * (0.5 - 0.5 * math.cos(TAU * t / B.Period))
	end
	return 1
end

function ProfileFxRules.beatAt(clubBeat: number?, inClub: boolean, hallPulse: number?, inHall: boolean): number?
	if inClub then
		return clubBeat
	elseif inHall then
		return hallPulse
	end
	return nil
end

function ProfileFxRules.mix(E: Effects, t: number): number
	return 0.5 - 0.5 * math.cos(TAU * t / E.Drift.Period)
end

function ProfileFxRules.transparency(rest: number, level: number): number
	return rest + (1 - rest) * (1 - level)
end

return ProfileFxRules
