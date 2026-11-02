--!strict
-- The emote and dance remotes' per-player rate limit (Emotes.server, through DalbitShared.Limiter): the acts a player's
-- reports are limited by and each act's gap from Kit.Emotes. Pure Luau, no Roblox API, so the offline test
-- (studio/player/tests/emote_limits.luau) drives it with the shared Limiter.
--   EmoteLimits.ACT.<a>          -- the limited acts: Playing (a dance reported), Emote (a wheel emote started), Cheers
--                                -- (CHEERS TO ALL asked) and Sticks (the glowsticks toggled on)
--   EmoteLimits.gaps(E) -> gaps  -- each act's gap in seconds for Limiter.new: Playing, Emote and Cheers E.ReportGap,
--                                -- Sticks E.SticksGap (E is Kit.Emotes)
-- Types: Act, Values, Gaps.
-- ModuleScript at ServerScriptService.DalbitPlayer.EmoteLimits. Mirror of studio/player/EmoteLimits.luau in the
-- project folder.
local EmoteLimits = {}

export type Act = "Playing" | "Emote" | "Cheers" | "Sticks"
-- the Kit.Emotes values the gaps come from
export type Values = { ReportGap: number, SticksGap: number }
-- act -> seconds, the shape Limiter.new takes (DalbitShared.Limiter's Gaps)
export type Gaps = { [string]: number }

EmoteLimits.ACT = table.freeze({
	Playing = "Playing" :: Act,
	Emote = "Emote" :: Act,
	Cheers = "Cheers" :: Act,
	Sticks = "Sticks" :: Act,
})
local ACT = EmoteLimits.ACT

function EmoteLimits.gaps(values: Values): Gaps
	local gaps: Gaps = {}
	gaps[ACT.Playing] = values.ReportGap
	gaps[ACT.Emote] = values.ReportGap
	gaps[ACT.Cheers] = values.ReportGap
	gaps[ACT.Sticks] = values.SticksGap
	return table.freeze(gaps)
end

return table.freeze(EmoteLimits)
