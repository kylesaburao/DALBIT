--!strict
-- PERFECT and hot (brief 74 items 1 and 2), pure Luau with no Roblox API.
--
--   BiteRules.grade(piece, cfg) -> Grade   Burnt when its frozen seconds reached DoneAt + DoneWindow + CharDelay, else
--       Perfect when they lie in [DoneAt, DoneAt + DoneWindow) (a grill side, a class of Kind GrillPiece.KIND.Side, is
--       never Perfect: decision Q2), else Done when they reached DoneAt, else Under. An unknown class is Under
--   BiteRules.hot(piece, now, cooledAt, seconds) -> boolean   frozen, taken off at since, now - since < seconds and
--       cooledAt nil (a blown piece is cool): hotAt over hotUntil
--   BiteRules.hotUntil(piece, seconds) -> number?   when a frozen piece taken off at since stops being hot (since +
--       seconds, the Tool's Kit.Food.Tools.ToolAttr.HotUntil); nil when it is not a frozen piece with a since
--   BiteRules.hotAt(hotUntil, cooledAt, now) -> boolean   the one hot test, on the server and the client: hotUntil set,
--       now before it and not blown cool (cooledAt nil)
--   BiteRules.toolHeat(piece, cooledAt, cfg, seconds) -> (Grade?, number?)   the grade and the heat's end a piece's Tool
--       shows (Kit.Food.Tools.ToolAttr Grade and HotUntil): grade is BiteRules.grade, hotUntil is BiteRules.hotUntil
--       capped at cooledAt when that is set (a blown piece reads cold at once: hotAt over the capped value is false from
--       cooledAt on); nil, nil when piece is nil
-- Types: Piece, ClassCfg, Cfg. Values: cfg is Kit.Food.Grill (Classes, CharDelay); seconds is Kit.Food.Eat.Hot.Seconds.
-- ModuleScript at ReplicatedStorage.DalbitFood.BiteRules. Mirror of studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau.
local EatDepthNames = require("./EatDepthNames")
local GrillPiece = require("./GrillPiece")

-- a taken piece as Grill.encode freezes it: its class, its seconds, whether it is frozen and when it was taken (since)
export type Piece = { class: string, secs: number, frozen: boolean, since: number? }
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

function BiteRules.hotUntil(piece: Piece, seconds: number): number?
	local since = piece.since
	if not piece.frozen or since == nil then
		return nil
	end
	return since + seconds
end

function BiteRules.hotAt(hotUntil: number?, cooledAt: number?, now: number): boolean
	return hotUntil ~= nil and cooledAt == nil and now < hotUntil
end

function BiteRules.toolHeat(
	piece: Piece?,
	cooledAt: number?,
	cfg: Cfg,
	seconds: number
): (EatDepthNames.Grade?, number?)
	if piece == nil then
		return nil, nil
	end
	local hotUntil = BiteRules.hotUntil(piece, seconds)
	if hotUntil ~= nil and cooledAt ~= nil then
		hotUntil = math.min(hotUntil, cooledAt)
	end
	return BiteRules.grade(piece, cfg), hotUntil
end

function BiteRules.hot(piece: Piece, now: number, cooledAt: number?, seconds: number): boolean
	return BiteRules.hotAt(BiteRules.hotUntil(piece, seconds), cooledAt, now)
end

return BiteRules
