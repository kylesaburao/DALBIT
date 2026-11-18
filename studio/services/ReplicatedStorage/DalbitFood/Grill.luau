--!strict
-- The grill model (phase 6b1, decisions 2, 5, 6, 17, 42 of docs/detail-notes/6b-design.md; v2 in 6b3-C, brief 22 item
-- 43, contract C4 in docs/detail-notes/6b/6b3-c4-grill.md). Pure Luau: no Roblox API, no waiting. The server runs it
-- authoritatively (one grill record per grill, mutated by place, flip, cut and take); the clients read pieces decoded
-- from a Part's attributes and colour the meat with stage and tone. Time is passed in (now, seconds; use one clock the
-- server and the clients share, e.g. workspace:GetServerTimeNow()) and randomness through rng (Random's NextNumber),
-- so the offline tests drive it exactly. Every number is in cfg (Kit.Food.Grill); the modules never require Kit.
--
-- Grill is the facade over small modules, each with its own contract in its header: GrillPiece (the record's types,
-- the constants, reading a piece: stages, state, look, sizzle), GrillCuts (strips, cuts, grate room), GrillFlare
-- (flare-ups), GrillGrate (grate dirt) and GrillChef (CHEF accounting). Nothing locks a piece: anyone places, flips,
-- cuts or takes any piece; a taken piece is returned to the caller (who owns plates), frozen at the moment it was
-- taken. An actor (a player's UserId or an NPC's key; 0 or nil for nobody) is stored as the piece's actor by place and
-- placeStrip, and by flip and adopt when given (nil there keeps the piece's actor; 0 clears it); a cut stores its
-- actor as cutBy.
--
--   Grill.new(size, cfg)                       -- an empty grill record; size is a key of cfg.Capacity. The record keeps
--                                              -- cfg for its own bookkeeping (flare-ups, dirt, strip room)
--   Grill.place(grill, cut, cls, now, actor?, pos?) -- a new raw whole piece (GrillCuts.slotsOf its class), side 1
--                                              -- down; the piece, or nil and REASON.Full when its slots don't fit
--   Grill.placeStrip(grill, cut, cls, now, actor?, pos?, axis?) -- a new raw strip (cfg.Strip.Pieces slots): the
--                                              -- piece, or nil and REASON.Full
--   Grill.lie(piece, pos, axis?)               -- a piece with no point of its own lies at pos (its centre on the grate),
--                                              -- along axis: the caller's free place for it (a cut then splits by position)
--   Grill.flip(grill, id, now, actor?, pos?)   -- turns the piece over (the other side cooks), laid at pos if given;
--                                              -- the piece, or nil if absent
--   Grill.cut(grill, id, at, now, actor?)      -- scissors at `at` (0..1 along the piece, GrillCuts): the new piece, or
--                                              -- nil and a REASON (Whole: not a strip's; Short: too near an end)
--   Grill.take(grill, id, now)                 -- removes the piece, frozen as of now, and returns it; nil if absent
--   Grill.adopt(grill, piece, now, actor?, pos?) -- a piece taken from another grill cooks on here (brief 22 item 38): a
--                                              -- new id (and a new strip id for a strip's piece), its sides' seconds
--                                              -- kept, the down side cooking from now; nil and REASON.Full without room
--   Grill.find(grill, id)                      -- the piece, or nil
--   Grill.full(grill)                          -- true when not one more slot is free
--   Grill.slotsOf(cfg, cls)                    -- the slots a whole piece of that class takes (GrillCuts)
--   Grill.used(grill)                          -- the slots taken
--   Grill.fits(grill, slots)                   -- true when slots more fit (a strip: cfg.Strip.Pieces)
--   Grill.needsCut(piece, cfg), Grill.pickable(piece, cfg) -- scissors first / chopsticks may take it
--   Grill.times(cls, cfg), Grill.sideSeconds(piece, side, now), Grill.stage(piece, side, now, cfg),
--   Grill.tone(piece, side, now, cfg), Grill.state(piece, now, cfg), Grill.look(piece, now, cfg),
--   Grill.isSide(piece, cfg)                   -- GrillPiece's readings
--   Grill.smoke(pieces, now, cfg)              -- the grill's smoke level 0..1 (the thickest piece); pieces is an array
--   Grill.sizzle(pieces, now, cfg)             -- the grill's sizzle level 0..1, the same way
--   Grill.step(grill, now, rng)                -- { Event }: flare-ups starting and dying (GrillFlare), SwapGrate due
--                                              -- (GrillGrate); call it as often as npcStep
--   Grill.douse(grill, now)                    -- water on the grill: the live flare goes out; true if there was one
--   Grill.flare(grill, now)                    -- the live flare, or nil
--   Grill.dirt(grill, now), Grill.grime(grill, now), Grill.needsSwap(grill, now) -- the grate's dirt (GrillGrate)
--   Grill.swapGrate(grill, now)                -- a clean grate
--   Grill.chefTally(pieces, now, cfg)          -- { [actor] = { grilled, burnt } } (GrillChef)
--   Grill.chefEarns(entry, minGrilled)         -- that tally earns CHEF
--   Grill.encode(piece)                        -- { [Grill.ATTR.x] = number | string | boolean } for Part:SetAttribute
--                                              -- (every key always present, so a re-encode clears an old value)
--   Grill.decode(attrs)                        -- the piece from such a table (Part:GetAttributes()), or nil if it has none
--   Grill.encodeGrill(grill, now)              -- { [Grill.GRILL_ATTR.x] = ... }: the flare and the grate for the grill Part
--   Grill.decodeGrill(attrs)                   -- { flare: Flare?, grime, needsSwap } from such a table
--   Grill.npcStep(grill, now, rng, cfg)        -- the actions an NPC diner takes now: { kind = ACTION.x, id, side?, at? }
--   Grill.helpStep(grill, now, cfg)            -- the flip a passing server or cook gives a neglected piece, or nil
--   Grill.turnOver(piece, now, cfg)            -- seconds the piece's down side has been done when it is one to turn, else nil
--   Grill.takeable(piece, now, cfg)            -- the piece is done and not burnt: one to take to a plate
--   Grill.visitStep(grill, now, cfg)           -- { Action } of one tableside visit: a Flip for each neglected piece, then
--                                              -- a Take for each done piece, at most cfg.VisitPieces of them
-- Actions are data: the caller applies Flip, Take and Cut through Grill.flip, Grill.take and Grill.cut (a Cut's `at`),
-- with the NPC's key as the actor, and acts on Burn (a puff of smoke, a laugh; sent once per piece, the first step
-- that sees any side burnt). npcStep keeps its random draws on the pieces (piece.plan, piece.distracted), so repeated
-- calls agree whatever their spacing; those fields are server-local and never encoded.
local GrillPiece = require("./GrillPiece")
local GrillCuts = require("./GrillCuts")
local GrillFlare = require("./GrillFlare")
local GrillGrate = require("./GrillGrate")
local GrillChef = require("./GrillChef")

local Grill = {}

export type Piece = GrillPiece.Piece
export type GrillRecord = GrillPiece.GrillRecord
export type Config = GrillPiece.Config
export type Flare = GrillPiece.Flare
export type Look = GrillPiece.Look
export type Event = GrillPiece.Event
export type Actor = GrillPiece.Actor
export type Pos = GrillPiece.Pos
export type Axis = GrillPiece.Axis
export type Rng = GrillPiece.Rng
export type Action = { kind: string, id: number, side: number?, at: number? }
export type GrillView = { flare: Flare?, grime: number, needsSwap: boolean }
export type ChefEntry = GrillChef.Entry

Grill.STAGES = GrillPiece.STAGES
Grill.STAGE = GrillPiece.STAGE
Grill.STATE = GrillPiece.STATE
Grill.KIND = GrillPiece.KIND
Grill.LOOK = GrillPiece.LOOK
Grill.EVENT = GrillPiece.EVENT
Grill.REASON = GrillCuts.REASON
Grill.ACTION = table.freeze({ Flip = "flip", Take = "take", Burn = "burn", Cut = "cut" })

-- the attribute names a piece is replicated under (the server sets them on a Part, the clients read them)
Grill.ATTR = table.freeze({
	Id = "PieceId",
	Cut = "Cut",
	Class = "Class",
	Down = "Down",
	DownAt = "DownAt",
	Secs1 = "Secs1",
	Secs2 = "Secs2",
	Frozen = "Frozen",
	Strip = "StripId",
	CutIndex = "CutIndex",
	Length = "PieceLen",
	Slots = "PieceSlots",
	Actor = "GrillActor",
	CutBy = "GrillCutBy",
	BoostFrom = "BoostFrom",
	BoostUntil = "BoostUntil",
	BoostRate = "BoostRate",
})

-- the attribute names a grill's flare and grate are replicated under (on the grill Part)
Grill.GRILL_ATTR = table.freeze({
	FlareFrom = "FlareFrom",
	FlareUntil = "FlareUntil",
	FlareSpot = "FlareSpot",
	FlareX = "FlareX",
	FlareZ = "FlareZ",
	FlareRadius = "FlareRadius",
	Grime = "Grime",
	NeedsSwap = "NeedsSwap",
})

local STAGE, ACTION, REASON = GrillPiece.STAGE, Grill.ACTION, GrillCuts.REASON
local NOBODY = 0 -- the encoded actor for nobody (Grill's contract: 0 or nil)
local UNBOOSTED = 1 -- the encoded boost rate when no flare is over a piece: the normal pace

-- ---------------------------------------------------------------- the grill record

function Grill.new(size: string, cfg: Config): GrillRecord
	local cap = cfg.Capacity[size]
	assert(cap ~= nil, "Grill: no capacity for size " .. tostring(size))
	return {
		size = size,
		cap = cap,
		pieces = {},
		nextId = 1,
		cfg = cfg,
		nextStrip = 1,
		stripCuts = {},
		fatSecs = 0,
		fatAt = -math.huge,
		fatOn = false,
		flareIn = nil,
		flare = nil,
		dirt = 0,
		swapRaisedAt = nil,
	}
end

Grill.used = GrillCuts.used
Grill.slotsOf = GrillCuts.slotsOf
Grill.fits = GrillCuts.fits

function Grill.full(grill: GrillRecord): boolean
	return not GrillCuts.fits(grill, 1)
end

function Grill.find(grill: GrillRecord, id: number): Piece?
	for _, p in grill.pieces do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function copyPos(pos: Pos?): Pos?
	return if pos ~= nil then { x = pos.x, z = pos.z } else nil
end

-- a new piece goes on: it takes the flare it lands in, and the fat count notes it
local function lay(grill: GrillRecord, piece: Piece, now: number): Piece
	table.insert(grill.pieces, piece)
	GrillFlare.enter(grill, piece, now)
	GrillFlare.touch(grill, now)
	return piece
end

function Grill.place(
	grill: GrillRecord,
	cut: string,
	cls: string,
	now: number,
	actor: Actor?,
	pos: Pos?
): (Piece?, string?)
	local slots = GrillCuts.slotsOf(grill.cfg, cls)
	if not GrillCuts.fits(grill, slots) then
		return nil, REASON.Full
	end
	local piece: Piece = {
		id = grill.nextId,
		cut = cut,
		cls = cls,
		down = 1,
		downAt = now,
		secs = { 0, 0 },
		frozen = false,
		strip = 0,
		cutIndex = 0,
		len = 1,
		slots = slots,
		actor = GrillCuts.actorOf(actor),
		pos = copyPos(pos),
	}
	grill.nextId += 1
	return lay(grill, piece, now), nil
end

function Grill.placeStrip(
	grill: GrillRecord,
	cut: string,
	cls: string,
	now: number,
	actor: Actor?,
	pos: Pos?,
	axis: Axis?
): (Piece?, string?)
	if not GrillCuts.fits(grill, grill.cfg.Strip.Pieces) then
		return nil, REASON.Full
	end
	return lay(grill, GrillCuts.strip(grill, cut, cls, now, actor, pos, axis), now), nil
end

local function setActor(piece: Piece, actor: Actor?)
	if actor ~= nil then
		piece.actor = GrillCuts.actorOf(actor)
	end
end

function Grill.lie(piece: Piece, pos: Pos, axis: Axis?)
	piece.pos = copyPos(pos)
	piece.axis = if axis ~= nil then { x = axis.x, z = axis.z, length = axis.length } else nil
end

function Grill.flip(grill: GrillRecord, id: number, now: number, actor: Actor?, pos: Pos?): Piece?
	local piece = Grill.find(grill, id)
	if piece == nil then
		return nil
	end
	piece.secs[piece.down] = GrillPiece.sideSeconds(piece, piece.down, now)
	piece.down = 3 - piece.down
	piece.downAt = now
	setActor(piece, actor)
	if pos ~= nil then
		piece.pos = copyPos(pos)
	end
	GrillFlare.enter(grill, piece, now)
	return piece
end

function Grill.cut(grill: GrillRecord, id: number, at: number, now: number, actor: Actor?): (Piece?, string?)
	local piece = Grill.find(grill, id)
	if piece == nil then
		return nil, nil
	end
	local other, why = GrillCuts.cut(grill, piece, at, actor)
	if other ~= nil then
		GrillFlare.touch(grill, now)
	end
	return other, why
end

function Grill.take(grill: GrillRecord, id: number, now: number): Piece?
	for i, p in grill.pieces do
		if p.id == id then
			p.secs[p.down] = GrillPiece.sideSeconds(p, p.down, now)
			p.downAt = now
			p.frozen = true
			GrillGrate.taken(grill, p, now)
			table.remove(grill.pieces, i)
			GrillFlare.touch(grill, now)
			return p
		end
	end
	return nil
end

function Grill.adopt(grill: GrillRecord, piece: Piece, now: number, actor: Actor?, pos: Pos?): (Piece?, string?)
	if not GrillCuts.fits(grill, piece.slots) then
		return nil, REASON.Full
	end
	local strip = 0
	if piece.strip ~= 0 then
		strip = grill.nextStrip
		grill.nextStrip += 1
		grill.stripCuts[strip] = 0
	end
	local axis = piece.axis
	local adopted: Piece = {
		id = grill.nextId,
		cut = piece.cut,
		cls = piece.cls,
		down = piece.down,
		downAt = now,
		secs = { piece.secs[1], piece.secs[2] },
		frozen = false,
		strip = strip,
		cutIndex = piece.cutIndex,
		len = piece.len,
		slots = piece.slots,
		actor = piece.actor,
		cutBy = piece.cutBy,
		pos = copyPos(pos),
		axis = if axis ~= nil then { x = axis.x, z = axis.z, length = axis.length } else nil,
		clean = piece.clean,
	}
	setActor(adopted, actor)
	grill.nextId += 1
	return lay(grill, adopted, now), nil
end

-- ---------------------------------------------------------------- reading a piece

Grill.times = GrillPiece.times
Grill.sideSeconds = GrillPiece.sideSeconds
Grill.stage = GrillPiece.stage
Grill.tone = GrillPiece.tone
Grill.state = GrillPiece.state
Grill.look = GrillPiece.look
Grill.isSide = GrillPiece.isSide
Grill.needsCut = GrillPiece.needsCut
Grill.pickable = GrillPiece.pickable

function Grill.smoke(pieces: { Piece }, now: number, cfg: Config): number
	local level = 0
	for _, p in pieces do
		level = math.max(level, GrillPiece.smoke(p, now, cfg))
	end
	return level
end

function Grill.sizzle(pieces: { Piece }, now: number, cfg: Config): number
	local level = 0
	for _, p in pieces do
		level = math.max(level, GrillPiece.sizzle(p, now, cfg))
	end
	return level
end

-- ---------------------------------------------------------------- flare-ups, the grate, CHEF

function Grill.step(grill: GrillRecord, now: number, rng: Rng): { Event }
	local events = GrillFlare.step(grill, now, rng)
	for _, e in GrillGrate.step(grill, now) do
		table.insert(events, e)
	end
	return events
end

Grill.douse = GrillFlare.douse
Grill.flare = GrillFlare.active
Grill.dirt = GrillGrate.dirt
Grill.grime = GrillGrate.grime
Grill.needsSwap = GrillGrate.needsSwap
Grill.swapGrate = GrillGrate.swap
Grill.chefTally = GrillChef.tally
Grill.chefEarns = GrillChef.earns

-- ---------------------------------------------------------------- replication

function Grill.encode(piece: Piece): { [string]: any }
	local A = Grill.ATTR
	local b = piece.boost
	return {
		[A.Id] = piece.id,
		[A.Cut] = piece.cut,
		[A.Class] = piece.cls,
		[A.Down] = piece.down,
		[A.DownAt] = piece.downAt,
		[A.Secs1] = piece.secs[1],
		[A.Secs2] = piece.secs[2],
		[A.Frozen] = piece.frozen,
		[A.Strip] = piece.strip,
		[A.CutIndex] = piece.cutIndex,
		[A.Length] = piece.len,
		[A.Slots] = piece.slots,
		[A.Actor] = if piece.actor ~= nil then piece.actor else NOBODY,
		[A.CutBy] = if piece.cutBy ~= nil then piece.cutBy else NOBODY,
		[A.BoostFrom] = if b ~= nil then b.from else 0,
		[A.BoostUntil] = if b ~= nil then b.untilAt else 0,
		[A.BoostRate] = if b ~= nil then b.rate else UNBOOSTED,
	}
end

local function num(v: any, default: number): number
	return if type(v) == "number" then v else default
end

local function actorFrom(v: any): Actor?
	if (type(v) == "number" and v ~= NOBODY) or (type(v) == "string" and v ~= "") then
		return v
	end
	return nil
end

function Grill.decode(attrs: { [string]: any }): Piece?
	local A = Grill.ATTR
	if type(attrs[A.Class]) ~= "string" or type(attrs[A.DownAt]) ~= "number" then
		return nil
	end
	local rate = num(attrs[A.BoostRate], UNBOOSTED)
	local boost = nil
	if rate ~= UNBOOSTED then
		boost = { from = num(attrs[A.BoostFrom], 0), untilAt = num(attrs[A.BoostUntil], 0), rate = rate }
	end
	return {
		id = num(attrs[A.Id], 0),
		cut = if type(attrs[A.Cut]) == "string" then attrs[A.Cut] else "",
		cls = attrs[A.Class],
		down = num(attrs[A.Down], 1),
		downAt = attrs[A.DownAt],
		secs = { num(attrs[A.Secs1], 0), num(attrs[A.Secs2], 0) },
		frozen = attrs[A.Frozen] == true,
		strip = num(attrs[A.Strip], 0),
		cutIndex = num(attrs[A.CutIndex], 0),
		len = num(attrs[A.Length], 1),
		slots = num(attrs[A.Slots], 1),
		actor = actorFrom(attrs[A.Actor]),
		cutBy = actorFrom(attrs[A.CutBy]),
		boost = boost,
	}
end

function Grill.encodeGrill(grill: GrillRecord, now: number): { [string]: any }
	local G = Grill.GRILL_ATTR
	local flare = GrillFlare.active(grill, now)
	local pos = if flare ~= nil then flare.pos else nil
	return {
		[G.FlareFrom] = if flare ~= nil then flare.from else 0,
		[G.FlareUntil] = if flare ~= nil then flare.untilAt else 0,
		[G.FlareSpot] = pos ~= nil,
		[G.FlareX] = if pos ~= nil then pos.x else 0,
		[G.FlareZ] = if pos ~= nil then pos.z else 0,
		[G.FlareRadius] = if flare ~= nil then flare.radius else 0,
		[G.Grime] = GrillGrate.grime(grill, now),
		[G.NeedsSwap] = GrillGrate.needsSwap(grill, now),
	}
end

function Grill.decodeGrill(attrs: { [string]: any }): GrillView
	local G = Grill.GRILL_ATTR
	local from, untilAt = num(attrs[G.FlareFrom], 0), num(attrs[G.FlareUntil], 0)
	local flare: Flare? = nil
	if untilAt > from then
		flare = {
			from = from,
			untilAt = untilAt,
			pos = if attrs[G.FlareSpot] == true
				then { x = num(attrs[G.FlareX], 0), z = num(attrs[G.FlareZ], 0) }
				else nil,
			radius = num(attrs[G.FlareRadius], 0),
			seed = 0,
		}
	end
	return { flare = flare, grime = num(attrs[G.Grime], 0), needsSwap = attrs[G.NeedsSwap] == true }
end

-- ---------------------------------------------------------------- NPC diners and staff

local function span(range: { number }, rng: Rng): number
	return rng:NextNumber(range[1], range[2])
end

-- when the piece's down side reached the stage's seconds (its downAt when it was already past them)
local function reachedAt(piece: Piece, seconds: number): number
	return piece.downAt + math.max(0, seconds - piece.secs[piece.down])
end

-- the NPC diners' plan for the piece's current down side: the moment they act on it. Drawn once, the first time the
-- side is seen done, and kept on the piece. A distracted diner (cfg.NpcDistractChance, rolled once per piece, for its
-- first side) misses the side until it has burnt, then reacts after cfg.NpcLateReact; the rest after cfg.NpcReact.
local function planFor(piece: Piece, rng: Rng, cfg: Config)
	local plan = piece.plan
	if plan ~= nil and plan.downAt == piece.downAt and plan.down == piece.down then
		return plan
	end
	local t = GrillPiece.times(piece.cls, cfg)
	local readyAt
	if piece.distracted == nil then
		piece.distracted = rng:NextNumber() < cfg.NpcDistractChance
	end
	if piece.distracted then
		piece.distracted = false
		readyAt = reachedAt(piece, t.burnt) + span(cfg.NpcLateReact, rng)
	else
		readyAt = reachedAt(piece, t.done) + span(cfg.NpcReact, rng)
	end
	plan = { down = piece.down, downAt = piece.downAt, readyAt = readyAt }
	piece.plan = plan
	return plan
end

local function cooked(stage: string): boolean
	return stage == STAGE.Done or stage == STAGE.Burnt
end

-- what a diner does with a piece whose plan is due: a strip's long piece is cut first; a one-sided side, or a piece
-- done on both sides, is taken; else it is flipped
local function dueAction(piece: Piece, now: number, cfg: Config): Action
	local flips = GrillPiece.class(cfg, piece.cls).Flip
	local other = GrillPiece.stage(piece, 3 - piece.down, now, cfg)
	if flips and not cooked(other) then
		return { kind = ACTION.Flip, id = piece.id }
	elseif GrillPiece.needsCut(piece, cfg) then
		return { kind = ACTION.Cut, id = piece.id, at = cfg.Strip.NpcCutAt }
	end
	return { kind = ACTION.Take, id = piece.id }
end

function Grill.npcStep(grill: GrillRecord, now: number, rng: Rng, cfg: Config): { Action }
	local actions: { Action } = {}
	for _, piece in grill.pieces do
		for side = 1, 2 do
			if not piece.burnSeen and (GrillPiece.stage(piece, side, now, cfg)) == STAGE.Burnt then
				piece.burnSeen = true
				table.insert(actions, { kind = ACTION.Burn, id = piece.id, side = side })
			end
		end
		if cooked((GrillPiece.stage(piece, piece.down, now, cfg))) then
			local plan = planFor(piece, rng, cfg)
			if now >= plan.readyAt then
				table.insert(actions, dueAction(piece, now, cfg))
			end
		end
	end
	return actions
end

-- how long the piece's down side has been done when it is one to turn over (a flipping class whose down side is done and
-- not burnt and whose other side is not cooked yet), else nil
function Grill.turnOver(piece: Piece, now: number, cfg: Config): number?
	local stage = GrillPiece.stage(piece, piece.down, now, cfg)
	local other = GrillPiece.stage(piece, 3 - piece.down, now, cfg)
	if GrillPiece.class(cfg, piece.cls).Flip and stage == STAGE.Done and not cooked(other) then
		return GrillPiece.sideSeconds(piece, piece.down, now) - GrillPiece.times(piece.cls, cfg).done
	end
	return nil
end

-- whether the piece is done (both sides of a flipping class) and not yet burnt: one to take to a plate
function Grill.takeable(piece: Piece, now: number, cfg: Config): boolean
	return GrillPiece.state(piece, now, cfg) == GrillPiece.STATE.Done
end

-- the piece a passing server or cook flips: its down side has been done for cfg.HelpAfter seconds and is not yet
-- burnt, and the other side still needs cooking; the most neglected first. One-sided classes need no flip. Nobody is
-- locked out of a piece.
function Grill.helpStep(grill: GrillRecord, now: number, cfg: Config): Action?
	local best, bestOver = nil, -1
	for _, piece in grill.pieces do
		local over = Grill.turnOver(piece, now, cfg)
		if over ~= nil and over >= cfg.HelpAfter and over > bestOver then
			best, bestOver = piece, over
		end
	end
	if best ~= nil then
		return { kind = ACTION.Flip, id = best.id }
	end
	return nil
end

-- what one tableside visit does now: a flip for every piece helpStep would turn (the most neglected first), then a take
-- for each piece that is done, at most cfg.VisitPieces takes (the lowest ids first). The caller applies them in order,
-- the actor being the visitor.
function Grill.visitStep(grill: GrillRecord, now: number, cfg: Config): { Action }
	local limit = cfg.VisitPieces
	if limit == nil then
		error("Grill.visitStep: cfg has no VisitPieces (Kit.Food.Grill)", 2)
	end
	local flips: { { id: number, over: number } } = {}
	local takes: { number } = {}
	for _, piece in grill.pieces do
		local over = Grill.turnOver(piece, now, cfg)
		if over ~= nil and over >= cfg.HelpAfter then
			table.insert(flips, { id = piece.id, over = over })
		elseif Grill.takeable(piece, now, cfg) then
			table.insert(takes, piece.id)
		end
	end
	table.sort(flips, function(a, b)
		if a.over ~= b.over then
			return a.over > b.over
		end
		return a.id < b.id
	end)
	table.sort(takes)
	local out: { Action } = {}
	for _, f in flips do
		table.insert(out, { kind = ACTION.Flip, id = f.id })
	end
	for i = 1, math.min(limit, #takes) do
		table.insert(out, { kind = ACTION.Take, id = takes[i] })
	end
	return out
end

return Grill
