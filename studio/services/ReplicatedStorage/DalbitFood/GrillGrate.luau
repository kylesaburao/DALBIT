--!strict
-- Grate dirt (phase 6b3-C; brief 22 item 43: "after a few burnt pieces the grate darkens, and a server comes to swap
-- in a clean one"). Pure Luau; numbers are cfg.Dirt.
--
-- Every burnt piece adds cfg.Dirt.PerBurnt once. The count is analytic: grill.dirt holds the burnt pieces taken off
-- since the last swap (GrillGrate.taken counts each as it leaves), and a burnt piece still on the grate counts as long
-- as it lies there, so no step is needed to see it. A piece marked clean (counted already, or burnt before a swap or
-- before it was adopted from another grill) is not counted again.
--
--   GrillGrate.dirt(grill, now)        -- the grate's dirt
--   GrillGrate.grime(grill, now)       -- 0..1: dirt over cfg.Dirt.SwapAt, for the grate's darkening
--   GrillGrate.needsSwap(grill, now)   -- dirt has reached cfg.Dirt.SwapAt: the SwapGrate job is due
--   GrillGrate.taken(grill, piece, now) -- a piece leaves the grate: its burn, if any, joins grill.dirt
--   GrillGrate.markClean(grill, piece, now) -- a burnt piece's burn is not counted on this grate
--   GrillGrate.swap(grill, now)        -- a clean grate: dirt 0, the burnt pieces on it no longer count
--   GrillGrate.step(grill, now)        -- { Event }: SwapGrate when the grate first needs a swap, and again each
--                                      -- cfg.Dirt.RetryAfter seconds while it still does (a job dropped before the
--                                      -- swap is posted anew); none after a swap until it needs one again
local GrillPiece = require("./GrillPiece")

type Piece = GrillPiece.Piece
type GrillRecord = GrillPiece.GrillRecord
type Event = GrillPiece.Event

local GrillGrate = {}

local function burnt(grill: GrillRecord, piece: Piece, now: number): boolean
	return piece.clean ~= true and GrillPiece.state(piece, now, grill.cfg) == GrillPiece.STATE.Burnt
end

function GrillGrate.dirt(grill: GrillRecord, now: number): number
	local d = grill.dirt
	for _, p in grill.pieces do
		if burnt(grill, p, now) then
			d += grill.cfg.Dirt.PerBurnt
		end
	end
	return d
end

function GrillGrate.grime(grill: GrillRecord, now: number): number
	return math.min(1, GrillGrate.dirt(grill, now) / grill.cfg.Dirt.SwapAt)
end

function GrillGrate.needsSwap(grill: GrillRecord, now: number): boolean
	return GrillGrate.dirt(grill, now) >= grill.cfg.Dirt.SwapAt
end

function GrillGrate.taken(grill: GrillRecord, piece: Piece, now: number)
	if burnt(grill, piece, now) then
		grill.dirt += grill.cfg.Dirt.PerBurnt
		piece.clean = true
	end
end

function GrillGrate.markClean(grill: GrillRecord, piece: Piece, now: number)
	if burnt(grill, piece, now) then
		piece.clean = true
	end
end

function GrillGrate.swap(grill: GrillRecord, now: number)
	for _, p in grill.pieces do
		GrillGrate.markClean(grill, p, now)
	end
	grill.dirt = 0
	grill.swapRaisedAt = nil
end

function GrillGrate.step(grill: GrillRecord, now: number): { Event }
	local raisedAt = grill.swapRaisedAt
	if raisedAt ~= nil and now - raisedAt < grill.cfg.Dirt.RetryAfter then
		return {}
	end
	if not GrillGrate.needsSwap(grill, now) then
		return {}
	end
	grill.swapRaisedAt = now
	return { { kind = GrillPiece.EVENT.SwapGrate, at = now } }
end

return GrillGrate
