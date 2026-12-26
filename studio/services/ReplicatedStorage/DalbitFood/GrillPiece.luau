--!strict
-- Reading a grill piece (phase 6b3-C; brief 22 item 43; contract C4, docs/detail-notes/6b/6b3-c4-grill.md): the
-- record's types, the constant tables every grill module and caller compares against, and the pure functions that
-- tell a piece's cooking at any moment. No Roblox API, no requires, no state: Grill (the facade) re-exports all of it.
--
-- A piece cooks through as one: its doneness is the seconds it has cooked. State is analytic: a piece stores the
-- seconds it had cooked (secs) as of when it last went on the grill (since) and, while a flare-up is over it, one boost
-- { from, untilAt, rate }: between max(from, since) and untilAt it cooks at rate times the normal pace (GrillFlare sets
-- it; one flare at a time per grill, so one segment is enough). A taken piece is frozen: its secs are final as of since.
-- A piece goes raw, browning, done, burnt by its seconds against its class's times (cfg.Classes[cls]).
--
-- A piece's seconds s, with D = DoneAt, W = DoneWindow, C = cfg.CharDelay, burntAt = D + W + C:
--   raw      s < BrowningAt                 fraction 0..1 across the stage
--   browning BrowningAt <= s < D            fraction 0..1 across the stage
--   done     D <= s < burntAt               fraction 0 through the window, then 0..1 over the C seconds it chars
--   burnt    s >= burntAt                   fraction 0..1 over BurntDeepen, then 1 (still edible)
--
-- A class is meat (KIND.Meat) or a grill side (KIND.Side: kimchi, garlic, mushroom). Fatty classes (Fatty = true) feed
-- flare-ups (GrillFlare).
--
--   GrillPiece.class(cfg, cls)                 -- the class's config; errors on an unknown class
--   GrillPiece.times(cls, cfg)                 -- { browning, done, burnt }: the seconds a piece reaches each stage
--   GrillPiece.seconds(piece, now)             -- the seconds the piece has cooked at now (the boost included)
--   GrillPiece.stage(piece, now, cfg)          -- STAGE value, fraction 0..1
--   GrillPiece.tone(piece, now, cfg)           -- one number 0..4: stage index (raw 0 .. burnt 3) plus fraction
--   GrillPiece.state(piece, now, cfg)          -- STATE value: Raw, Cooking, Done, Burnt
--   GrillPiece.isSide(piece, cfg)              -- a grill side (no CHEF credit)
--   GrillPiece.look(piece, now, cfg)           -- the Look record for the client's model and sizzle (below)
--   GrillPiece.smoke(piece, now, cfg)          -- one piece's smoke 0..1
--   GrillPiece.sizzle(piece, now, cfg)         -- one piece's sizzle 0..1: loud on landing, softer once it is done,
--                                              -- quieter still once burnt
--   GrillPiece.needsCut(piece, cfg)            -- a strip's piece longer than cfg.Strip.BiteMax: an NPC diner cuts it
--   GrillPiece.portions(piece, cfg)            -- the bite-sized pieces it is worth: a whole piece 1; a strip's piece its
--                                              -- share of the strip's cfg.Strip.Pieces, rounded, at least 1
local GrillPiece = {}

-- the stages of a piece, in order (FoodTone.STAGES carries the same names, so a Look's stages feed FoodTone directly)
GrillPiece.STAGE = table.freeze({ Raw = "raw", Browning = "browning", Done = "done", Burnt = "burnt" })
GrillPiece.STAGES = table.freeze({ "raw", "browning", "done", "burnt" })
-- a whole piece's state
GrillPiece.STATE = table.freeze({ Raw = "raw", Cooking = "cooking", Done = "done", Burnt = "burnt" })
-- a class's kind (Kit.Food.Grill.Classes[cls].Kind)
GrillPiece.KIND = table.freeze({ Meat = "meat", Side = "side" })
-- item 43's doneness looks: raw pink; browning showing at the edges; golden; burnt black with a smoke wisp
GrillPiece.LOOK = table.freeze({
	Raw = "raw",
	Edges = "edges",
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
	since: number, -- when it last went on the grill (frozen: when it was taken off)
	secs: number, -- the seconds it had cooked as of since
	frozen: boolean, -- taken off the grill: nothing cooks any more
	strip: number, -- the strip it was cut from (a grill-unique id), 0 for a piece placed whole
	cutIndex: number, -- 0 for a strip's first piece; n for the piece the strip's nth cut split off
	len: number, -- its share of the strip's length (1 uncut; 1 for a whole piece)
	slots: number, -- grate slots it takes (a whole piece 1; a strip cfg.Strip.Pieces, shared by its cuts)
	actor: Actor?, -- the last to place it (CHEF credit), nil for nobody
	cutBy: Actor?, -- the last to cut it, nil for nobody
	pos: Pos?, -- its centre on the grate, when the caller gave one
	axis: Axis?, -- a strip piece's lie, when the caller gave one
	boost: Boost?, -- the flare-up over it, if any
	sideBites: number?, -- bites left on a partly eaten side
	grilled: boolean?, -- CHEF Done credit already accepted
	burned: boolean?, -- CHEF burn already accepted
	clean: boolean?, -- its burn was already counted as grate dirt (or swapped away)
	-- server-local, never encoded: the NPC diners' draws (Grill.npcStep)
	plan: any?,
	distracted: boolean?,
	burnSeen: boolean?,
}

export type ClassConfig = {
	Kind: string,
	Fatty: boolean,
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
	PlayerRoom: number?, -- slots NPC diners leave free at a grill a player sits at (Grill.npcMayAdd)
	VisitPieces: number?, -- pieces a tableside visit takes at most (Grill.visitStep)
	Strip: { Pieces: number, BiteMax: number, MinPiece: number, NpcCutAt: number },
	Flare: { Every: { number }, Lasts: number, Radius: number, Rate: number },
	Dirt: { PerBurnt: number, SwapAt: number, RetryAfter: number },
}

-- what the client draws and plays for one piece: the look, its top and edges (the face up and the face down, showing at
-- the rim; the piece cooks through as one, so both show its stage) as FoodTone stages and fractions, the smoke wisp,
-- and the piece's sizzle level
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

function GrillPiece.seconds(piece: Piece, now: number): number
	local s = piece.secs
	if piece.frozen then
		return s
	end
	s += math.max(0, now - piece.since)
	local b = piece.boost
	if b ~= nil then
		local from, to = math.max(b.from, piece.since), math.min(now, b.untilAt)
		if to > from then
			s += (b.rate - 1) * (to - from)
		end
	end
	return s
end

function GrillPiece.stage(piece: Piece, now: number, cfg: Config): (string, number)
	local t = GrillPiece.times(piece.cls, cfg)
	local s = GrillPiece.seconds(piece, now)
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

function GrillPiece.tone(piece: Piece, now: number, cfg: Config): number
	local stage, fraction = GrillPiece.stage(piece, now, cfg)
	return STAGE_INDEX[stage] + fraction
end

function GrillPiece.isSide(piece: Piece, cfg: Config): boolean
	return GrillPiece.class(cfg, piece.cls).Kind == GrillPiece.KIND.Side
end

-- each stage's state: raw is Raw, browning is Cooking, done Done, burnt Burnt
local STATE_OF = table.freeze({
	[STAGE.Raw] = STATE.Raw,
	[STAGE.Browning] = STATE.Cooking,
	[STAGE.Done] = STATE.Done,
	[STAGE.Burnt] = STATE.Burnt,
})

function GrillPiece.state(piece: Piece, now: number, cfg: Config): string
	return STATE_OF[(GrillPiece.stage(piece, now, cfg))]
end

-- one piece's smoke: none while raw, rising through browning to cfg.SmokeDone at done, holding through the window,
-- then rising to 1 as it chars; a taken piece does not smoke
function GrillPiece.smoke(piece: Piece, now: number, cfg: Config): number
	if piece.frozen then
		return 0
	end
	local stage, f = GrillPiece.stage(piece, now, cfg)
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
-- (cfg.SizzleRaw), rising to full as it nears done, softening to cfg.SizzleDone once it is done, and to
-- cfg.SizzleBurnt once it has burnt dry
function GrillPiece.sizzle(piece: Piece, now: number, cfg: Config): number
	if piece.frozen then
		return 0
	end
	local stage = GrillPiece.stage(piece, now, cfg)
	if stage == STAGE.Burnt then
		return cfg.SizzleBurnt
	elseif stage == STAGE.Done then
		return cfg.SizzleDone
	end
	local t = GrillPiece.times(piece.cls, cfg)
	local progress = math.min(1, GrillPiece.seconds(piece, now) / t.done)
	return cfg.SizzleRaw + (1 - cfg.SizzleRaw) * progress
end

-- each stage's look: browning shows at the edges, done is golden
local LOOK_OF = table.freeze({
	[STAGE.Raw] = LOOK.Raw,
	[STAGE.Browning] = LOOK.Edges,
	[STAGE.Done] = LOOK.Golden,
	[STAGE.Burnt] = LOOK.Burnt,
})

function GrillPiece.look(piece: Piece, now: number, cfg: Config): Look
	local stage, fraction = GrillPiece.stage(piece, now, cfg)
	local look = LOOK_OF[stage]
	return {
		look = look,
		top = stage,
		topFraction = fraction,
		edge = stage,
		edgeFraction = fraction,
		wisp = look == LOOK.Burnt,
		sizzle = GrillPiece.sizzle(piece, now, cfg),
	}
end

function GrillPiece.needsCut(piece: Piece, cfg: Config): boolean
	return piece.strip ~= 0 and piece.len > cfg.Strip.BiteMax + GrillPiece.EPSILON
end

function GrillPiece.portions(piece: Piece, cfg: Config): number
	if piece.strip == 0 then
		return 1
	end
	return math.max(1, math.round(piece.len * cfg.Strip.Pieces))
end

return GrillPiece
