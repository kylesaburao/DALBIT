--!strict
-- PERFECT and hot (brief 74 items 1 and 2), pure Luau with no Roblox API.
--
--   BiteRules.grade(piece, cfg) -> Grade   Burnt when a cooked side reached DoneAt + DoneWindow + CharDelay (the
--       other grades are judged before that), else Perfect when each cooked side's frozen seconds lie in [DoneAt, DoneAt +
--       DoneWindow) (a one-sided class, Flip false, judges its more-cooked side; a grill side, a class of Kind GrillPiece.KIND.Side,
--       is never Perfect: decision Q2), else Done when each cooked side reached DoneAt, else Under. An unknown class is Under
--   BiteRules.hot(piece, now, cooledAt, seconds) -> boolean   frozen, taken off at downAt, now - downAt < seconds and
--       cooledAt nil (a blown piece is cool)
-- Types: Piece, ClassCfg, Cfg. Values: cfg is Kit.Food.Grill (Classes, CharDelay); seconds is Kit.Food.Eat.Hot.Seconds.
-- ModuleScript at ReplicatedStorage.DalbitFood.BiteRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau.
local EatDepthNames = require("./EatDepthNames")
local GrillPiece = require("./GrillPiece")

-- a taken piece as Grill.encode freezes it (the Grill.ATTR names, lower-cased)
export type Piece = { class: string, secs1: number, secs2: number, frozen: boolean, downAt: number? }
export type ClassCfg = { Kind: string, Flip: boolean, DoneAt: number, DoneWindow: number }
export type Cfg = { Classes: { [string]: ClassCfg }, CharDelay: number }

local BiteRules = {}

local GRADE = EatDepthNames.GRADE

-- the side seconds a class is judged on: both sides when it flips, else the more-cooked one
local function judged(piece: Piece, class: ClassCfg): (number, number)
	if class.Flip then
		return math.min(piece.secs1, piece.secs2), math.max(piece.secs1, piece.secs2)
	end
	local cooked = math.max(piece.secs1, piece.secs2)
	return cooked, cooked
end

function BiteRules.grade(piece: Piece, cfg: Cfg): EatDepthNames.Grade
	local class = cfg.Classes[piece.class]
	if class == nil then
		return GRADE.Under
	end
	local least, most = judged(piece, class)
	local windowEnd = class.DoneAt + class.DoneWindow
	if most >= windowEnd + cfg.CharDelay then
		return GRADE.Burnt
	end
	if least < class.DoneAt then
		return GRADE.Under
	end
	if class.Kind == GrillPiece.KIND.Side or most >= windowEnd then
		return GRADE.Done
	end
	return GRADE.Perfect
end

function BiteRules.hot(piece: Piece, now: number, cooledAt: number?, seconds: number): boolean
	local downAt = piece.downAt
	if not piece.frozen or downAt == nil or cooledAt ~= nil then
		return false
	end
	return now - downAt < seconds
end

return BiteRules
