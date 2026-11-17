--!strict
-- STUB (brief 74 S1): PERFECT and hot, pure Luau with no Roblox API. Every function errors "not yet" until S1 builds it.
--
--   BiteRules.grade(piece, cfg) -> Grade   Perfect when each cooked side's frozen seconds lie in [DoneAt, DoneAt +
--       DoneWindow) (a one-sided class uses its cooked side; a grill side, a class of Kind "side", is never Perfect:
--       decision Q2), Done when it is done but not Perfect, Burnt when burnt (DoneAt + DoneWindow + CharDelay), else Under
--   BiteRules.hot(piece, now, cooledAt, seconds) -> boolean   frozen, now - DownAt < seconds and not cooled
-- Types: Piece, ClassCfg, Cfg. Values: cfg is Kit.Food.Grill (Classes, CharDelay); seconds is Kit.Food.Eat.Hot.Seconds.
-- ModuleScript at ReplicatedStorage.DalbitFood.BiteRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau.
local EatDepthNames = require("./EatDepthNames")

-- a taken piece as Grill.encode freezes it (the Grill.ATTR names, lower-cased)
export type Piece = { class: string, secs1: number, secs2: number, frozen: boolean, downAt: number? }
export type ClassCfg = { Kind: string, Flip: boolean, DoneAt: number, DoneWindow: number }
export type Cfg = { Classes: { [string]: ClassCfg }, CharDelay: number }

local BiteRules = {}

function BiteRules.grade(_piece: Piece, _cfg: Cfg): EatDepthNames.Grade
	error("BiteRules.grade: not yet")
end

function BiteRules.hot(_piece: Piece, _now: number, _cooledAt: number?, _seconds: number): boolean
	error("BiteRules.hot: not yet")
end

return BiteRules
