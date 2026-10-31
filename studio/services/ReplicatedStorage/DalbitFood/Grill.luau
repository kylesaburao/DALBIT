-- The grill model (phase 6b1, decisions 2, 5, 6, 17, 42 of docs/detail-notes/6b-design.md). Pure Luau: no Roblox API,
-- no waiting, no requires. The server runs it authoritatively (one grill record per grill, mutated by place, flip and
-- take); the clients read pieces decoded from a Part's attributes and colour the meat with stage and tone. Time is
-- passed in (now, seconds; use one clock the server and the clients share, e.g. workspace:GetServerTimeNow()) and
-- randomness through rng (Random's NextNumber), so the offline tests drive it exactly. Every number is in cfg
-- (Kit.Food.Grill); the module never requires Kit.
--
-- A piece has two sides; the side facing down cooks. State is analytic, not ticked: a piece stores which side is down
-- (down, 1 or 2), when it went down (downAt) and the seconds each side had before that (secs[1], secs[2]), so any
-- reader computes a side's seconds at any now. A side goes raw, browning, done, burnt by its seconds against its
-- class's times (cfg.Classes[cls]). Nothing locks a piece: no function takes an actor, so anyone places, flips or
-- takes any piece; a taken piece is returned to the caller (who owns plates), frozen at the moment it was taken.
--
-- A side's seconds s, with D = DoneAt, W = DoneWindow, C = CharDelay, burntAt = D + W + C:
--   raw      s < BrowningAt                 fraction 0..1 across the stage
--   browning BrowningAt <= s < D            fraction 0..1 across the stage
--   done     D <= s < burntAt               fraction 0 through the window, then 0..1 over the C seconds it chars
--   burnt    s >= burntAt                   fraction 0..1 over BurntDeepen, then 1 (still edible, no penalty)
--
--   Grill.new(size, cfg)                      -- an empty grill record { size, cap, pieces, nextId }; size is a key of cfg.Capacity
--   Grill.place(grill, cut, cls, now)         -- a new raw piece, side 1 down; piece, or nil and "full" at capacity
--   Grill.flip(grill, id, now)                -- turns the piece over (the other side cooks); the piece, or nil if absent
--   Grill.take(grill, id, now)                -- removes the piece, frozen as of now, and returns it; nil if absent
--   Grill.adopt(grill, piece, now)            -- a piece taken from another grill cooks on here (brief 22 item 38: a
--                                             -- table's grill pieces follow its last diner): a new id, its sides'
--                                             -- seconds kept, the down side cooking from now; nil and "full" at capacity
--   Grill.find(grill, id)                     -- the piece, or nil
--   Grill.full(grill)                         -- true when no more pieces fit
--   Grill.times(cls, cfg)                     -- { browning, done, burnt }: the seconds a side reaches each stage
--   Grill.sideSeconds(piece, side, now)       -- the seconds a side has cooked at now
--   Grill.stage(piece, side, now, cfg)        -- "raw" | "browning" | "done" | "burnt", fraction 0..1 (above)
--   Grill.tone(piece, side, now, cfg)         -- one continuous number 0..4: stage index (raw 0 .. burnt 3) plus fraction
--   Grill.state(piece, now, cfg)              -- "raw" | "cooking" | "done" (both sides done) | "burnt" (any side burnt)
--   Grill.smoke(pieces, now, cfg)             -- the grill's smoke level 0..1 (the thickest piece); pieces is an array
--   Grill.sizzle(pieces, now, cfg)            -- the grill's sizzle level 0..1, the same way
--   Grill.encode(piece)                       -- { [Grill.ATTR.x] = number | string | boolean } for Part:SetAttribute
--   Grill.decode(attrs)                       -- the piece from such a table (Part:GetAttributes()), or nil if it has none
--   Grill.npcStep(grill, now, rng, cfg)       -- the actions an NPC diner takes now: { kind = "flip" | "take" | "burn", id, side? }
--   Grill.helpStep(grill, now, cfg)           -- the flip a passing server or cook gives a neglected piece, or nil
-- Actions are data: the caller applies "flip" and "take" through Grill.flip and Grill.take, and acts on "burn" (a
-- puff of smoke, a laugh; sent once per piece, the first step that sees any side burnt). npcStep keeps its random
-- draws on the pieces (piece.plan, piece.distracted), so repeated calls agree whatever their spacing; those fields are
-- server-local and never encoded.
local Grill = {}

export type Piece = {
	id: number,
	cut: string, -- the menu item's name, for the meat's model
	cls: string, -- a key of cfg.Classes
	down: number, -- 1 or 2: the side facing down
	downAt: number, -- when that side went down
	secs: { number }, -- each side's seconds as of downAt
	frozen: boolean, -- taken off the grill: nothing cooks any more
	plan: any?,
	distracted: boolean?,
	burnSeen: boolean?,
}
export type GrillRecord = { size: string, cap: number, pieces: { Piece }, nextId: number }
export type Rng = { NextNumber: (any, number?, number?) -> number }
export type Action = { kind: string, id: number, side: number? }

Grill.STAGES = table.freeze({ "raw", "browning", "done", "burnt" })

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
})

local STAGE_INDEX = table.freeze({ raw = 0, browning = 1, done = 2, burnt = 3 })

local function class(cfg, cls: string)
	local c = cfg.Classes[cls]
	assert(c, "Grill: unknown class " .. tostring(cls))
	return c
end

local function span(range: { number }, rng: Rng): number
	return rng:NextNumber(range[1], range[2])
end

-- ---------------------------------------------------------------- the grill record

function Grill.new(size: string, cfg): GrillRecord
	local cap = cfg.Capacity[size]
	assert(cap, "Grill: no capacity for size " .. tostring(size))
	return { size = size, cap = cap, pieces = {}, nextId = 1 }
end

function Grill.full(grill: GrillRecord): boolean
	return #grill.pieces >= grill.cap
end

function Grill.find(grill: GrillRecord, id: number): Piece?
	for _, p in grill.pieces do
		if p.id == id then
			return p
		end
	end
	return nil
end

function Grill.place(grill: GrillRecord, cut: string, cls: string, now: number): (Piece?, string?)
	if Grill.full(grill) then
		return nil, "full"
	end
	local piece: Piece = {
		id = grill.nextId,
		cut = cut,
		cls = cls,
		down = 1,
		downAt = now,
		secs = { 0, 0 },
		frozen = false,
	}
	grill.nextId += 1
	table.insert(grill.pieces, piece)
	return piece
end

function Grill.sideSeconds(piece: Piece, side: number, now: number): number
	local s = piece.secs[side]
	if side == piece.down and not piece.frozen then
		s += math.max(0, now - piece.downAt)
	end
	return s
end

function Grill.flip(grill: GrillRecord, id: number, now: number): Piece?
	local piece = Grill.find(grill, id)
	if not piece then
		return nil
	end
	piece.secs[piece.down] = Grill.sideSeconds(piece, piece.down, now)
	piece.down = 3 - piece.down
	piece.downAt = now
	return piece
end

function Grill.take(grill: GrillRecord, id: number, now: number): Piece?
	for i, p in grill.pieces do
		if p.id == id then
			p.secs[p.down] = Grill.sideSeconds(p, p.down, now)
			p.downAt = now
			p.frozen = true
			table.remove(grill.pieces, i)
			return p
		end
	end
	return nil
end

function Grill.adopt(grill: GrillRecord, piece: Piece, now: number): (Piece?, string?)
	if Grill.full(grill) then
		return nil, "full"
	end
	local adopted: Piece = {
		id = grill.nextId,
		cut = piece.cut,
		cls = piece.cls,
		down = piece.down,
		downAt = now,
		secs = { piece.secs[1], piece.secs[2] },
		frozen = false,
	}
	grill.nextId += 1
	table.insert(grill.pieces, adopted)
	return adopted
end

-- ---------------------------------------------------------------- reading a piece

function Grill.times(cls: string, cfg): { [string]: number }
	local c = class(cfg, cls)
	return { browning = c.BrowningAt, done = c.DoneAt, burnt = c.DoneAt + c.DoneWindow + cfg.CharDelay }
end

function Grill.stage(piece: Piece, side: number, now: number, cfg): (string, number)
	local t = Grill.times(piece.cls, cfg)
	local s = Grill.sideSeconds(piece, side, now)
	if s < t.browning then
		return "raw", s / t.browning
	elseif s < t.done then
		return "browning", (s - t.browning) / (t.done - t.browning)
	elseif s < t.burnt then
		local windowEnd = t.burnt - cfg.CharDelay
		return "done", math.max(0, s - windowEnd) / cfg.CharDelay
	end
	return "burnt", math.min(1, (s - t.burnt) / cfg.BurntDeepen)
end

function Grill.tone(piece: Piece, side: number, now: number, cfg): number
	local stage, fraction = Grill.stage(piece, side, now, cfg)
	return STAGE_INDEX[stage] + fraction
end

function Grill.state(piece: Piece, now: number, cfg): string
	local a = Grill.stage(piece, 1, now, cfg)
	local b = Grill.stage(piece, 2, now, cfg)
	if a == "burnt" or b == "burnt" then
		return "burnt"
	elseif a == "done" and b == "done" then
		return "done"
	elseif a == "raw" and b == "raw" then
		return "raw"
	end
	return "cooking"
end

-- one piece's smoke: none while raw, rising through browning to cfg.SmokeDone at done, holding through the window,
-- then rising to 1 as it chars; only the side facing down smokes, and a taken piece does not
local function pieceSmoke(piece: Piece, now: number, cfg): number
	if piece.frozen then
		return 0
	end
	local stage, f = Grill.stage(piece, piece.down, now, cfg)
	if stage == "raw" then
		return 0
	elseif stage == "browning" then
		return cfg.SmokeDone * f
	elseif stage == "done" then
		return cfg.SmokeDone + (1 - cfg.SmokeDone) * f
	end
	return 1
end

-- one piece's sizzle: loud from the moment it lands (cfg.SizzleRaw), rising to full at done, which it keeps through
-- the window and the charring; a burnt side has dried out (cfg.SizzleBurnt)
local function pieceSizzle(piece: Piece, now: number, cfg): number
	if piece.frozen then
		return 0
	end
	local stage = Grill.stage(piece, piece.down, now, cfg)
	if stage == "burnt" then
		return cfg.SizzleBurnt
	end
	local t = Grill.times(piece.cls, cfg)
	local progress = math.min(1, Grill.sideSeconds(piece, piece.down, now) / t.done)
	return cfg.SizzleRaw + (1 - cfg.SizzleRaw) * progress
end

function Grill.smoke(pieces: { Piece }, now: number, cfg): number
	local level = 0
	for _, p in pieces do
		level = math.max(level, pieceSmoke(p, now, cfg))
	end
	return level
end

function Grill.sizzle(pieces: { Piece }, now: number, cfg): number
	local level = 0
	for _, p in pieces do
		level = math.max(level, pieceSizzle(p, now, cfg))
	end
	return level
end

-- ---------------------------------------------------------------- replication

function Grill.encode(piece: Piece): { [string]: any }
	local A = Grill.ATTR
	return {
		[A.Id] = piece.id,
		[A.Cut] = piece.cut,
		[A.Class] = piece.cls,
		[A.Down] = piece.down,
		[A.DownAt] = piece.downAt,
		[A.Secs1] = piece.secs[1],
		[A.Secs2] = piece.secs[2],
		[A.Frozen] = piece.frozen,
	}
end

function Grill.decode(attrs: { [string]: any }): Piece?
	local A = Grill.ATTR
	if type(attrs[A.Class]) ~= "string" or type(attrs[A.DownAt]) ~= "number" then
		return nil
	end
	return {
		id = attrs[A.Id] or 0,
		cut = attrs[A.Cut] or "",
		cls = attrs[A.Class],
		down = attrs[A.Down] or 1,
		downAt = attrs[A.DownAt],
		secs = { attrs[A.Secs1] or 0, attrs[A.Secs2] or 0 },
		frozen = attrs[A.Frozen] == true,
	}
end

-- ---------------------------------------------------------------- NPC diners and staff

-- when the piece's down side reached the stage's seconds (its downAt when it was already past them)
local function reachedAt(piece: Piece, seconds: number): number
	return piece.downAt + math.max(0, seconds - piece.secs[piece.down])
end

-- the NPC diners' plan for the piece's current down side: the moment they act on it. Drawn once, the first time the
-- side is seen done, and kept on the piece. A distracted diner (cfg.NpcDistractChance, rolled once per piece, for its
-- first side) misses the side until it has burnt, then reacts after cfg.NpcLateReact; the rest after cfg.NpcReact.
local function planFor(piece: Piece, rng: Rng, cfg)
	local plan = piece.plan
	if plan and plan.downAt == piece.downAt and plan.down == piece.down then
		return plan
	end
	local t = Grill.times(piece.cls, cfg)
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

function Grill.npcStep(grill: GrillRecord, now: number, rng: Rng, cfg): { Action }
	local actions: { Action } = {}
	for _, piece in grill.pieces do
		for side = 1, 2 do
			if not piece.burnSeen and (Grill.stage(piece, side, now, cfg)) == "burnt" then
				piece.burnSeen = true
				table.insert(actions, { kind = "burn", id = piece.id, side = side })
			end
		end
		local stage = Grill.stage(piece, piece.down, now, cfg)
		if stage == "done" or stage == "burnt" then
			local plan = planFor(piece, rng, cfg)
			if now >= plan.readyAt then
				local other = Grill.stage(piece, 3 - piece.down, now, cfg)
				local kind = if other == "done" or other == "burnt" then "take" else "flip"
				table.insert(actions, { kind = kind, id = piece.id })
			end
		end
	end
	return actions
end

-- the piece a passing server or cook flips: its down side has been done for cfg.HelpAfter seconds and is not yet
-- burnt, and the other side still needs cooking; the most neglected first. Nobody is locked out of a piece.
function Grill.helpStep(grill: GrillRecord, now: number, cfg): Action?
	local best, bestOver = nil, -1
	for _, piece in grill.pieces do
		local stage = Grill.stage(piece, piece.down, now, cfg)
		local other = Grill.stage(piece, 3 - piece.down, now, cfg)
		if stage == "done" and (other == "raw" or other == "browning") then
			local t = Grill.times(piece.cls, cfg)
			local over = Grill.sideSeconds(piece, piece.down, now) - t.done
			if over >= cfg.HelpAfter and over > bestOver then
				best, bestOver = piece, over
			end
		end
	end
	if best then
		return { kind = "flip", id = best.id }
	end
	return nil
end

return Grill
