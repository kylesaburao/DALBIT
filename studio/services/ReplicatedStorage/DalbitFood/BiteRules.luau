--!strict
-- PERFECT (brief 74 item 2), pure Luau with no Roblox API.
--
--   BiteRules.grade(piece, cfg) -> Grade   Burnt when its frozen seconds reached DoneAt + DoneWindow + CharDelay, else
--       Perfect when they lie in [DoneAt, DoneAt + DoneWindow) (a grill side, a class of Kind GrillPiece.KIND.Side, is
--       never Perfect: decision Q2), else Done when they reached DoneAt, else Under. An unknown class is Under
--   BiteRules.toolGrade(piece, cfg) -> Grade?   the grade a piece's Tool shows (Kit.Food.Tools.ToolAttr.Grade): BiteRules.grade,
--       nil when piece is nil
-- Types: Piece, ClassCfg, Cfg. Values: cfg is Kit.Food.Grill (Classes, CharDelay).
-- ModuleScript at ReplicatedStorage.DalbitFood.BiteRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau.
local EatDepthNames = require("./EatDepthNames")
local GrillPiece = require("./GrillPiece")

-- a taken piece as Grill.encode freezes it: its class and its seconds
export type Piece = { class: string, secs: number }
export type ClassCfg = { Kind: string, DoneAt: number, DoneWindow: number }
export type Cfg = { Classes: { [string]: ClassCfg }, CharDelay: number }

local BiteRules = {}

local GRADE = EatDepthNames.GRADE

function BiteRules.grade(piece: Piece, cfg: Cfg): EatDepthNames.Grade
	local class = cfg.Classes[piece.class]
	if class == nil then
		return GRADE.Under
	end
	local secs = piece.secs
	local windowEnd = class.DoneAt + class.DoneWindow
	if secs >= windowEnd + cfg.CharDelay then
		return GRADE.Burnt
	end
	if secs < class.DoneAt then
		return GRADE.Under
	end
	if class.Kind == GrillPiece.KIND.Side or secs >= windowEnd then
		return GRADE.Done
	end
	return GRADE.Perfect
end

function BiteRules.toolGrade(piece: Piece?, cfg: Cfg): EatDepthNames.Grade?
	if piece == nil then
		return nil
	end
	return BiteRules.grade(piece, cfg)
end

return BiteRules
