--!strict
-- CHEF accounting (phase 6b3-C; brief 22 item 43: "+10 MOON CHEF at CHECK if you grilled at least 3 pieces and none
-- burnt, one per meal"; "a burnt piece counts against whoever last placed or flipped it. A piece a tablemate rescued
-- and finished counts for them"; grill sides "don't count toward CHEF"). Pure Luau.
--
-- A piece's actor is the last to place or flip it (a cut does not change it: the cutter is cutBy). So whoever turned
-- a piece last owns its outcome: a tablemate who flips a neglected piece and sees it done takes the credit, and a
-- piece left to burn after someone's flip counts against them. Only meat counts; pieces still raw or cooking count for
-- nobody yet, and a piece with no actor (nil or 0) is skipped.
--
--   GrillChef.tally(pieces, now, cfg)   -- { [actor] = { grilled, burnt } } over pieces (plated or still on the grill)
--   GrillChef.earns(entry, minGrilled)  -- an actor's tally earns CHEF: at least minGrilled grilled, none burnt (the
--                                       -- caller passes the C7 hook's count)
local GrillPiece = require("./GrillPiece")

type Piece = GrillPiece.Piece
type Config = GrillPiece.Config
type Actor = GrillPiece.Actor

export type Entry = { grilled: number, burnt: number }

local STATE = GrillPiece.STATE

local GrillChef = {}

function GrillChef.tally(pieces: { Piece }, now: number, cfg: Config): { [Actor]: Entry }
	local out: { [Actor]: Entry } = {}
	for _, p in pieces do
		local actor = p.actor
		if actor ~= nil and actor ~= 0 and not GrillPiece.isSide(p, cfg) then
			local state = GrillPiece.state(p, now, cfg)
			if state == STATE.Done or state == STATE.Burnt then
				local entry = out[actor]
				if entry == nil then
					entry = { grilled = 0, burnt = 0 }
					out[actor] = entry
				end
				if state == STATE.Done then
					entry.grilled += 1
				else
					entry.burnt += 1
				end
			end
		end
	end
	return out
end

function GrillChef.earns(entry: Entry?, minGrilled: number): boolean
	return entry ~= nil and entry.burnt == 0 and entry.grilled >= minGrilled
end

return GrillChef
