--!strict
-- TablesideRules: TABLESIDE GRILL's pure rules (brief 61 item 57, docs/detail-notes/61/phase3-design.md). Every time is
-- the server's clock, passed in. No Roblox API; requires TablesideNames and the grill's Grill (the piece readings).
-- ReplicatedStorage.DalbitTableside.TablesideRules.
--
--   TablesideRules.requestAllowed(onGrill, meatPlates) -> (boolean, string?)   a request needs something to grill: a
--                                       piece on the grill or a MeatPlate entry on the table; else false and
--                                       TablesideNames.Reason.NothingToGrill
--   TablesideRules.press(asked, onGrill, meatPlates) -> Press   what a press on the chip does: Cancel while asked, else
--                                       Post when there is something to grill, else Refuse
--   TablesideRules.chip(asked, onGrill, meatPlates) -> Chip   the chip's state: Asked, else Request, else OrderFirst
--   TablesideRules.visitDone(taken, cfg) -> boolean   a visit that has taken cfg.Pieces pieces is finished
--   TablesideRules.idleExpired(since, now, cfg) -> boolean   a request idle since `since` closes after cfg.IdleSeconds
--   TablesideRules.paysVisit(requested, taken, lastPaid, now, cfg) -> boolean   a visit pays when it took cfg.Pieces
--                                       pieces and either was asked for or is a cfg.TableGap past the table's last
--                                       paid unrequested visit (lastPaid nil: none yet)
--   TablesideRules.turnPick(pieces, now, cfg) -> number?   the id of the piece to turn: any whose down side is done and
--                                       whose other side is not (Grill.turnOver), the most neglected first, the lowest
--                                       id on a tie; staff may turn any such piece, so cfg.Grill.HelpAfter is not asked
--   TablesideRules.takePick(pieces, now, cfg) -> number?   the id of the piece to take: a done one (Grill.takeable), the
--                                       lowest id
-- Types: Config (TablesideConfig's).
local Grill = require("../DalbitFood/Grill")
local TablesideConfig = require("./TablesideConfig")
local TablesideNames = require("./TablesideNames")

export type Config = TablesideConfig.Config

local Chip, Press = TablesideNames.Chip, TablesideNames.Press

local TablesideRules = {}

function TablesideRules.requestAllowed(onGrill: number, meatPlates: number): (boolean, string?)
	if onGrill > 0 or meatPlates > 0 then
		return true, nil
	end
	return false, TablesideNames.Reason.NothingToGrill
end

function TablesideRules.press(asked: boolean, onGrill: number, meatPlates: number): TablesideNames.Press
	if asked then
		return Press.Cancel
	end
	if TablesideRules.requestAllowed(onGrill, meatPlates) then
		return Press.Post
	end
	return Press.Refuse
end

function TablesideRules.chip(asked: boolean, onGrill: number, meatPlates: number): TablesideNames.Chip
	if asked then
		return Chip.Asked
	end
	if TablesideRules.requestAllowed(onGrill, meatPlates) then
		return Chip.Request
	end
	return Chip.OrderFirst
end

function TablesideRules.visitDone(taken: number, cfg: Config): boolean
	return taken >= cfg.Pieces
end

function TablesideRules.idleExpired(since: number, now: number, cfg: Config): boolean
	return now - since >= cfg.IdleSeconds
end

function TablesideRules.paysVisit(
	requested: boolean,
	taken: number,
	lastPaid: number?,
	now: number,
	cfg: Config
): boolean
	if not TablesideRules.visitDone(taken, cfg) then
		return false
	end
	return requested or lastPaid == nil or now - lastPaid >= cfg.TableGap
end

function TablesideRules.turnPick(pieces: { Grill.Piece }, now: number, cfg: Config): number?
	local best: number?, bestOver = nil, -math.huge
	for _, piece in pieces do
		local over = Grill.turnOver(piece, now, cfg.Grill)
		if over ~= nil and (over > bestOver or (over == bestOver and best ~= nil and piece.id < best)) then
			best, bestOver = piece.id, over
		end
	end
	return best
end

function TablesideRules.takePick(pieces: { Grill.Piece }, now: number, cfg: Config): number?
	local best: number? = nil
	for _, piece in pieces do
		if Grill.takeable(piece, now, cfg.Grill) and (best == nil or piece.id < best) then
			best = piece.id
		end
	end
	return best
end

return table.freeze(TablesideRules)
