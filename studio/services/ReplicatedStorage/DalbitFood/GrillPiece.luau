--!strict
-- Reading a grill piece (phase 6b3-C; brief 22 item 43; contract C4, docs/detail-notes/6b/6b3-c4-grill.md): the
-- record's types, the constant tables every grill module and caller compares against, and the pure functions that
-- tell a piece's cooking at any moment. No Roblox API, no requires, no state: Grill (the facade) re-exports all of it.
--
-- A piece has two sides; the side facing down cooks. State is analytic: a piece stores which side is down (down, 1 or
-- 2), when it went down (downAt), the seconds each side had before that (secs[1], secs[2]) and, while a flare-up is
-- over it, one boost { from, untilAt, rate }: between max(from, downAt) and untilAt the down side cooks at rate times
-- the normal pace (GrillFlare sets it; one flare at a time per grill, so one segment is enough). A side goes raw,
-- browning, done, burnt by its seconds against its class's times (cfg.Classes[cls]).
--
-- A side's seconds s, with D = DoneAt, W = DoneWindow, C = cfg.CharDelay, burntAt = D + W + C:
--   raw      s < BrowningAt                 fraction 0..1 across the stage
--   browning BrowningAt <= s < D            fraction 0..1 across the stage
--   done     D <= s < burntAt               fraction 0 through the window, then 0..1 over the C seconds it chars
--   burnt    s >= burntAt                   fraction 0..1 over BurntDeepen, then 1 (still edible)
--
-- A class is meat (KIND.Meat) or a grill side (KIND.Side: kimchi, garlic, mushroom); a class with Flip = false is
-- one-sided: it is done once its more-cooked side is done, so it never needs a flip (a flip is still allowed and
-- loses nothing). Fatty classes (Fatty = true) feed flare-ups (GrillFlare).
--
--   GrillPiece.class(cfg, cls)                 -- the class's config; errors on an unknown class
--   GrillPiece.times(cls, cfg)                 -- { browning, done, burnt }: the seconds a side reaches each stage
--   GrillPiece.sideSeconds(piece, side, now)   -- the seconds a side has cooked at now (the boost included)
--   GrillPiece.stage(piece, side, now, cfg)    -- STAGE value, fraction 0..1
--   GrillPiece.tone(piece, side, now, cfg)     -- one number 0..4: stage index (raw 0 .. burnt 3) plus fraction
--   GrillPiece.state(piece, now, cfg)          -- STATE value: Raw, Cooking, Done (both sides, or the one side of a
--                                              -- one-sided class), Burnt (any side)
--   GrillPiece.isSide(piece, cfg)              -- a grill side (no CHEF credit)
--   GrillPiece.look(piece, now, cfg)           -- the Look record for the client's model and sizzle (below)
--   GrillPiece.smoke(piece, now, cfg)          -- one piece's smoke 0..1
--   GrillPiece.sizzle(piece, now, cfg)         -- one piece's sizzle 0..1: loud on landing, softer once its down side
--                                              -- is done, quieter still once burnt
--   GrillPiece.needsCut(piece, cfg)            -- a strip's piece longer than cfg.Strip.BiteMax: scissors first
--   GrillPiece.pickable(piece, cfg)            -- chopsticks may take it (not needsCut)
local GrillPiece = {}

-- the stages of a side, in order (FoodTone.STAGES carries the same names, so a Look's stages feed FoodTone directly)
GrillPiece.STAGE = table.freeze({ Raw = "raw", Browning = "browning", Done = "done", Burnt = "burnt" })
GrillPiece.STAGES = table.freeze({ "raw", "browning", "done", "burnt" })
-- a whole piece's state
GrillPiece.STATE = table.freeze({ Raw = "raw", Cooking = "cooking", Done = "done", Burnt = "burnt" })
-- a class's kind (Kit.Food.Grill.Classes[cls].Kind)
GrillPiece.KIND = table.freeze({ Meat = "meat", Side = "side" })
-- item 43's doneness looks: the top raw pink; the down side browning shows at the edges; the browned side up after a
-- flip; golden both sides; burnt black with a smoke wisp
GrillPiece.LOOK = table.freeze({
	Raw = "raw",
	Edges = "edges",
	Flipped = "flipped",
	Golden = "golden",
	Burnt = "burnt",
})

-- what Grill.step reports for the caller to act on: a flare-up starting (show the flames at its spot) or dying out,
-- and the grate wanting a swap (post the SwapGrate job)
GrillPiece.EVENT = table.freeze({ FlareStart = "flareStart", FlareOut = "flareOut", SwapGrate = "swapGrate" })

export type Event = { kind: string, at: number }
export type Rng = { NextNumber: (any, number?, number?) -> number }
export type Actor = number | string -- a player's UserId or an NPC's key; 0 or nil is nobody
export type Pos = { x: number, z: number } -- a point on the grill's plane, in the caller's frame (studs)
-- a strip piece's lie: the unit direction along its length, and its length in studs
export type Axis = { x: number, z: number, length: number }
export type Boost = { from: number, untilAt: number, rate: number }

export type Piece = {
	id: number,
	cut: string, -- the menu item's name, for the meat's model
	cls: string, -- a key of cfg.Classes
	down: number, -- 1 or 2: the side facing down
	downAt: number, -- when that side went down
	secs: { number }, -- each side's seconds as of downAt
	frozen: boolean, -- taken off the grill: nothing cooks any more
	strip: number, -- the strip it was cut from (a grill-unique id), 0 for a piece placed whole
	cutIndex: number, -- 0 for a strip's first piece; n for the piece the strip's nth cut split off
	len: number, -- its share of the strip's length (1 uncut; 1 for a whole piece)
	slots: number, -- grate slots it takes (a whole piece 1; a strip cfg.Strip.Pieces, shared by its cuts)
	actor: Actor?, -- the last to place or flip it (CHEF credit), nil for nobody
	cutBy: Actor?, -- the last to cut it, nil for nobody
	pos: Pos?, -- its centre on the grate, when the caller gave one
	axis: Axis?, -- a strip piece's lie, when the caller gave one
	boost: Boost?, -- the flare-up over it, if any
	clean: boolean?, -- its burn was already counted as grate dirt (or swapped away)
	-- server-local, never encoded: the NPC diners' draws (Grill.npcStep)
	plan: any?,
	distracted: boolean?,
	burnSeen: boolean?,
}

export type ClassConfig = {
	Kind: string,
	Fatty: boolean,
	Flip: boolean,
	BrowningAt: number,
	DoneAt: number,
	DoneWindow: number,
	Slots: number?, -- grate slots a whole piece of this class takes (a side more than a bite); nil takes WHOLE_SLOTS
}

export type Config = {
	Classes: { [string]: ClassConfig },
	CharDelay: number,
	BurntDeepen: number,
	Capacity: { [string]: number },
	SmokeDone: number,
	SizzleRaw: number,
	SizzleDone: number,
	SizzleBurnt: number,
	NpcReact: { number },
	NpcDistractChance: number,
	NpcLateReact: { number },
	HelpAfter: number,
	VisitPieces: number?, -- pieces a tableside visit takes at most (Grill.visitStep)
	Strip: { Pieces: number, BiteMax: number, MinPiece: number, NpcCutAt: number },
	Flare: { Every: { number }, Lasts: number, Radius: number, Rate: number },
	Dirt: { PerBurnt: number, SwapAt: number, RetryAfter: number },
}

-- what the client draws and plays for one piece: the look, its top (the side up) and edges (the side down, showing at
-- the rim) as FoodTone stages and fractions, the smoke wisp, and the piece's sizzle level
export type Look = {
	look: string,
	top: string,
	topFraction: number,
	edge: string,
	edgeFraction: number,
	wisp: boolean,
	sizzle: number,
}

export type Times = { browning: number, done: number, burnt: number }

-- a flare-up: its spot (pos, nil when its seed piece had none, and radius in studs), its seconds (from, untilAt) and
-- the piece it started under (seed)
export type Flare = { from: number, untilAt: number, pos: Pos?, radius: number, seed: number }

-- one grill (Grill.new). The grill keeps the cfg it was made with (cfg), which its mutations read: fat seconds for
-- flare-ups, grate dirt, strip slots
export type GrillRecord = {
	size: string,
	cap: number,
	pieces: { Piece },
	nextId: number,
	cfg: Config,
	nextStrip: number,
	stripCuts: { [number]: number }, -- cuts made on each strip so far
	-- flare-ups (GrillFlare): fatty grilling seconds banked as of fatAt, whether a fatty piece has been on since
	-- fatAt (fatOn), the fatty seconds that bring the next flare (flareIn, drawn at the first step), the live flare
	fatSecs: number,
	fatAt: number,
	fatOn: boolean,
	flareIn: number?,
	flare: Flare?,
	-- grate dirt (GrillGrate): counted dirt (burnt pieces taken off since the last swap), when SwapGrate was last raised
	-- since the last swap (nil: not raised)
	dirt: number,
	swapRaisedAt: number?,
}

local STAGE, STATE, LOOK = GrillPiece.STAGE, GrillPiece.STATE, GrillPiece.LOOK
local STAGE_INDEX = table.freeze({ [STAGE.Raw] = 0, [STAGE.Browning] = 1, [STAGE.Done] = 2, [STAGE.Burnt] = 3 })
-- a length tolerance: strip shares are sums of fractions
GrillPiece.EPSILON = 1e-6

function GrillPiece.class(cfg: Config, cls: string): ClassConfig
	local c = cfg.Classes[cls]
	assert(c ~= nil, "GrillPiece: unknown class " .. tostring(cls))
	return c
end

function GrillPiece.times(cls: string, cfg: Config): Times
	local c = GrillPiece.class(cfg, cls)
	return { browning = c.BrowningAt, done = c.DoneAt, burnt = c.DoneAt + c.DoneWindow + cfg.CharDelay }
end

function GrillPiece.sideSeconds(piece: Piece, side: number, now: number): number
	local s = piece.secs[side]
	if side ~= piece.down or piece.frozen then
		return s
	end
	s += math.max(0, now - piece.downAt)
	local b = piece.boost
	if b ~= nil then
		local from, to = math.max(b.from, piece.downAt), math.min(now, b.untilAt)
		if to > from then
			s += (b.rate - 1) * (to - from)
		end
	end
	return s
end

function GrillPiece.stage(piece: Piece, side: number, now: number, cfg: Config): (string, number)
	local t = GrillPiece.times(piece.cls, cfg)
	local s = GrillPiece.sideSeconds(piece, side, now)
	if s < t.browning then
		return STAGE.Raw, s / t.browning
	elseif s < t.done then
		return STAGE.Browning, (s - t.browning) / (t.done - t.browning)
	elseif s < t.burnt then
		local windowEnd = t.burnt - cfg.CharDelay
		return STAGE.Done, math.max(0, s - windowEnd) / cfg.CharDelay
	end
	return STAGE.Burnt, math.min(1, (s - t.burnt) / cfg.BurntDeepen)
end

function GrillPiece.tone(piece: Piece, side: number, now: number, cfg: Config): number
	local stage, fraction = GrillPiece.stage(piece, side, now, cfg)
	return STAGE_INDEX[stage] + fraction
end

function GrillPiece.isSide(piece: Piece, cfg: Config): boolean
	return GrillPiece.class(cfg, piece.cls).Kind == GrillPiece.KIND.Side
end

-- the side that has cooked more (the down side on a tie)
local function moreCooked(piece: Piece, now: number): number
	local other = 3 - piece.down
	if GrillPiece.sideSeconds(piece, other, now) > GrillPiece.sideSeconds(piece, piece.down, now) then
		return other
	end
	return piece.down
end

function GrillPiece.state(piece: Piece, now: number, cfg: Config): string
	if not GrillPiece.class(cfg, piece.cls).Flip then
		local stage = GrillPiece.stage(piece, moreCooked(piece, now), now, cfg)
		if stage == STAGE.Raw then
			return STATE.Raw
		elseif stage == STAGE.Browning then
			return STATE.Cooking
		end
		return if stage == STAGE.Done then STATE.Done else STATE.Burnt
	end
	local a = GrillPiece.stage(piece, 1, now, cfg)
	local b = GrillPiece.stage(piece, 2, now, cfg)
	if a == STAGE.Burnt or b == STAGE.Burnt then
		return STATE.Burnt
	elseif a == STAGE.Done and b == STAGE.Done then
		return STATE.Done
	elseif a == STAGE.Raw and b == STAGE.Raw then
		return STATE.Raw
	end
	return STATE.Cooking
end

-- one piece's smoke: none while raw, rising through browning to cfg.SmokeDone at done, holding through the window,
-- then rising to 1 as it chars; only the side facing down smokes, and a taken piece does not
function GrillPiece.smoke(piece: Piece, now: number, cfg: Config): number
	if piece.frozen then
		return 0
	end
	local stage, f = GrillPiece.stage(piece, piece.down, now, cfg)
	if stage == STAGE.Raw then
		return 0
	elseif stage == STAGE.Browning then
		return cfg.SmokeDone * f
	elseif stage == STAGE.Done then
		return cfg.SmokeDone + (1 - cfg.SmokeDone) * f
	end
	return 1
end

-- one piece's sizzle (item 43: "the sizzle softens when a side is done"): loud from the moment it lands
-- (cfg.SizzleRaw), rising to full as the down side nears done, softening to cfg.SizzleDone once it is done, and to
-- cfg.SizzleBurnt once it has burnt dry
function GrillPiece.sizzle(piece: Piece, now: number, cfg: Config): number
	if piece.frozen then
		return 0
	end
	local stage = GrillPiece.stage(piece, piece.down, now, cfg)
	if stage == STAGE.Burnt then
		return cfg.SizzleBurnt
	elseif stage == STAGE.Done then
		return cfg.SizzleDone
	end
	local t = GrillPiece.times(piece.cls, cfg)
	local progress = math.min(1, GrillPiece.sideSeconds(piece, piece.down, now) / t.done)
	return cfg.SizzleRaw + (1 - cfg.SizzleRaw) * progress
end

local function lookOf(piece: Piece, now: number, cfg: Config): string
	local state = GrillPiece.state(piece, now, cfg)
	if state == STATE.Burnt then
		return LOOK.Burnt
	elseif state == STATE.Done then
		return LOOK.Golden
	end
	local up = GrillPiece.stage(piece, 3 - piece.down, now, cfg)
	if up ~= STAGE.Raw then
		return LOOK.Flipped
	end
	local down = GrillPiece.stage(piece, piece.down, now, cfg)
	return if down ~= STAGE.Raw then LOOK.Edges else LOOK.Raw
end

function GrillPiece.look(piece: Piece, now: number, cfg: Config): Look
	local look = lookOf(piece, now, cfg)
	local flips = GrillPiece.class(cfg, piece.cls).Flip
	-- a one-sided class shows its more-cooked side on both faces (a garlic slice or kimchi keeps no raw top)
	local edgeSide = if flips then piece.down else moreCooked(piece, now)
	local edge, edgeFraction = GrillPiece.stage(piece, edgeSide, now, cfg)
	local top, topFraction = edge, edgeFraction
	if flips then
		top, topFraction = GrillPiece.stage(piece, 3 - piece.down, now, cfg)
	end
	return {
		look = look,
		top = top,
		topFraction = topFraction,
		edge = edge,
		edgeFraction = edgeFraction,
		wisp = look == LOOK.Burnt,
		sizzle = GrillPiece.sizzle(piece, now, cfg),
	}
end

function GrillPiece.needsCut(piece: Piece, cfg: Config): boolean
	return piece.strip ~= 0 and piece.len > cfg.Strip.BiteMax + GrillPiece.EPSILON
end

function GrillPiece.pickable(piece: Piece, cfg: Config): boolean
	return not GrillPiece.needsCut(piece, cfg)
end

return GrillPiece
