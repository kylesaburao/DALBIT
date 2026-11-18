--!strict
-- The look of a full diner (brief 74 item 15), pure Luau with no Roblox API, so the offline test (tests/full_rules.luau)
-- drives it with its own seconds and a chosen random. FullLook is the glue. The meal's bites passing Full.Bites set the
-- player's MealFullAt (server time); from then, now and then, a sigh or a pat plays on the player's own client, GapMin
-- to GapMax seconds apart, its chance fading to 0 over FadeSeconds. Look only: nothing is ever limited.
--
--   FullRules.chance(now, fullAt, cfg) -> number   1 at fullAt, falling in a line to 0 FadeSeconds later
--   FullRules.gap(roll, cfg) -> number             the seconds to the next try: GapMin at roll 0 to GapMax at roll 1
--   FullRules.due(roll, now, fullAt, cfg) -> boolean   a try plays when roll (0..1) falls under the chance
--   FullRules.pick(roll) -> string                 the clip: Sigh below half, else Pat (Kit.Food.Eat.React.Clips names)
--   FullRules.mayPlay(state) -> boolean            only while seated or idle, with no use gesture playing and no emote
-- Types: Cfg, State. Values: cfg is Kit.Food.Eat.Full (FadeSeconds, GapMin, GapMax).
-- ModuleScript at ReplicatedStorage.DalbitFood.FullRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/FullRules.luau.

export type Cfg = { FadeSeconds: number, GapMin: number, GapMax: number }
export type State = { seated: boolean, idle: boolean, using: boolean, emoting: boolean }

local FullRules = {}

-- the two clips, by their Kit.Food.Eat.React.Clips names
FullRules.CLIP = table.freeze({ Sigh = "Sigh", Pat = "Pat" })
local HALF = 0.5

function FullRules.chance(now: number, fullAt: number, cfg: Cfg): number
	if cfg.FadeSeconds <= 0 then
		return 0
	end
	return 1 - math.clamp((now - fullAt) / cfg.FadeSeconds, 0, 1)
end

function FullRules.gap(roll: number, cfg: Cfg): number
	return cfg.GapMin + math.clamp(roll, 0, 1) * (cfg.GapMax - cfg.GapMin)
end

function FullRules.due(roll: number, now: number, fullAt: number, cfg: Cfg): boolean
	return roll < FullRules.chance(now, fullAt, cfg)
end

function FullRules.pick(roll: number): string
	return if roll < HALF then FullRules.CLIP.Sigh else FullRules.CLIP.Pat
end

function FullRules.mayPlay(state: State): boolean
	return (state.seated or state.idle) and not state.using and not state.emoting
end

return table.freeze(FullRules)
