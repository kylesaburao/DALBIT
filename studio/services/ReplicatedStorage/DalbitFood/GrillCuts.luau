--!strict
-- Strips, cuts and grate room (phase 6b3-C; brief 22 item 43: "one grill order is 2 long strips, each cut into 4 bite
-- pieces with the scissors"; "each click cuts where your hand is, so 3 clicks make 4 pieces"; "long meat on the grill
-- is cut into pieces with the scissors", which brief 74 item 33 makes optional: a cut only makes smaller pieces; "the grill holds a fixed number of pieces ...
-- Full spots stop glowing"; its slots by table class are cfg.Capacity, brief 73). Pure Luau; numbers are cfg.Strip.
--
-- Room: a grill has grill.cap grate slots (cfg.Capacity). A whole piece takes GrillCuts.slotsOf (1, or its class's
-- Slots: a side takes more); a strip takes cfg.Strip.Pieces, the bites it will be cut into, and each cut shares its
-- slots by length, so cutting never needs room and a strip and its pieces always take the same grate.
--
-- A cut: `at` is a 0..1 fraction along the piece being cut, from its start end (pos - axis * length / 2, the end
-- nearer the strip's own start). The piece keeps its id and the part before `at`; a new piece takes the rest. Both
-- keep the seconds, since, the boost, the last placer and the NPC plan; the new one has the
-- strip's next cutIndex. A cut leaving a part shorter than cfg.Strip.MinPiece of the strip is refused (REASON.Short).
--
--   GrillCuts.slotsOf(cfg, cls)                 -- the slots a whole piece of class cls takes: its class's Slots (a side),
--                                                -- else GrillCuts.WHOLE_SLOTS
--   GrillCuts.used(grill)                       -- the slots the pieces take
--   GrillCuts.fits(grill, slots)                -- true when slots more fit
--   GrillCuts.actorOf(actor)                    -- the actor to store: nil for nobody (nil or 0)
--   GrillCuts.strip(grill, cut, cls, now, actor?, pos?, axis?) -- a new uncut strip's piece record (not yet on the
--                                                -- grill: Grill.placeStrip adds it)
--   GrillCuts.cut(grill, piece, at, actor?)     -- the new piece (already on the grill), or nil and a REASON
local GrillPiece = require("./GrillPiece")

type Piece = GrillPiece.Piece
type GrillRecord = GrillPiece.GrillRecord
type Actor = GrillPiece.Actor
type Pos = GrillPiece.Pos
type Axis = GrillPiece.Axis

local EPSILON = GrillPiece.EPSILON

local GrillCuts = {}

-- why a place, adopt or cut was refused
GrillCuts.REASON = table.freeze({ Full = "full", Short = "short", Whole = "whole" })

-- the slots a whole piece takes when its class names none (a bite, a whole slice of meat)
GrillCuts.WHOLE_SLOTS = 1

function GrillCuts.slotsOf(cfg: GrillPiece.Config, cls: string): number
	local class = cfg.Classes[cls]
	local slots = if class ~= nil then class.Slots else nil
	return if slots ~= nil then slots else GrillCuts.WHOLE_SLOTS
end

function GrillCuts.used(grill: GrillRecord): number
	local n = 0
	for _, p in grill.pieces do
		n += p.slots
	end
	return n
end

function GrillCuts.fits(grill: GrillRecord, slots: number): boolean
	return GrillCuts.used(grill) + slots <= grill.cap + EPSILON
end

-- a nobody actor (0) is stored as nil
function GrillCuts.actorOf(actor: Actor?): Actor?
	if actor == nil or actor == 0 then
		return nil
	end
	return actor
end

function GrillCuts.strip(
	grill: GrillRecord,
	cut: string,
	cls: string,
	now: number,
	actor: Actor?,
	pos: Pos?,
	axis: Axis?
): Piece
	local stripId = grill.nextStrip
	grill.nextStrip += 1
	grill.stripCuts[stripId] = 0
	local piece: Piece = {
		id = grill.nextId,
		cut = cut,
		cls = cls,
		since = now,
		secs = 0,
		frozen = false,
		strip = stripId,
		cutIndex = 0,
		len = 1,
		slots = grill.cfg.Strip.Pieces,
		actor = GrillCuts.actorOf(actor),
		pos = if pos ~= nil then { x = pos.x, z = pos.z } else nil,
		axis = if axis ~= nil then { x = axis.x, z = axis.z, length = axis.length } else nil,
	}
	grill.nextId += 1
	return piece
end

-- the two parts' centres and axes, when the piece lies somewhere known
local function split(piece: Piece, at: number): (Pos?, Axis?, Pos?, Axis?)
	local pos, axis = piece.pos, piece.axis
	if pos == nil or axis == nil then
		return pos, axis, pos, axis
	end
	local la, lb = axis.length * at, axis.length * (1 - at)
	local sx, sz = pos.x - axis.x * axis.length / 2, pos.z - axis.z * axis.length / 2
	local posA = { x = sx + axis.x * la / 2, z = sz + axis.z * la / 2 }
	local posB = { x = sx + axis.x * (la + lb / 2), z = sz + axis.z * (la + lb / 2) }
	return posA, { x = axis.x, z = axis.z, length = la }, posB, { x = axis.x, z = axis.z, length = lb }
end

function GrillCuts.cut(grill: GrillRecord, piece: Piece, at: number, actor: Actor?): (Piece?, string?)
	if piece.strip == 0 then
		return nil, GrillCuts.REASON.Whole
	end
	if at ~= at then
		return nil, GrillCuts.REASON.Short -- not a number
	end
	local min = grill.cfg.Strip.MinPiece
	local lenA, lenB = piece.len * at, piece.len * (1 - at)
	if lenA < min - EPSILON or lenB < min - EPSILON then
		return nil, GrillCuts.REASON.Short
	end
	local cuts = (grill.stripCuts[piece.strip] or 0) + 1
	grill.stripCuts[piece.strip] = cuts
	local posA, axisA, posB, axisB = split(piece, at)
	local b = piece.boost
	local slotsA = piece.slots * at
	local other: Piece = {
		id = grill.nextId,
		cut = piece.cut,
		cls = piece.cls,
		since = piece.since,
		secs = piece.secs,
		frozen = false,
		strip = piece.strip,
		cutIndex = cuts,
		len = lenB,
		slots = piece.slots - slotsA,
		actor = piece.actor,
		cutBy = GrillCuts.actorOf(actor),
		pos = posB,
		axis = axisB,
		boost = if b ~= nil then { from = b.from, untilAt = b.untilAt, rate = b.rate } else nil,
		grilled = piece.grilled,
		burned = piece.burned,
		clean = piece.clean,
		plan = piece.plan,
		distracted = piece.distracted,
		burnSeen = piece.burnSeen,
	}
	grill.nextId += 1
	piece.len, piece.slots, piece.pos, piece.axis = lenA, slotsA, posA, axisA
	piece.cutBy = GrillCuts.actorOf(actor)
	table.insert(grill.pieces, other)
	return other, nil
end

return GrillCuts
