--!strict
-- The held item and the act context (part of Eat; phase 6b1, brief 31 B0): pure Luau on a world of functions, no
-- Roblox API. It owns what each diner holds (the held record), the per-diner rate limit, the act listeners, and the
-- acts that take or put back a held item: pick, drop and forget.
--
--   EatHold.new(world, cfg, Interact) -> Ctx   the shared act context the other act modules (EatFood, EatDrinks) use:
--       ctx.held[char] (the HeldRecord), ctx.hold(char, rec) (the record in hand, then each ctx.onHold hook: EatFood's
--       sets the bites it gives), ctx.emit(char, act, item, info?) (each ctx.listeners
--       function, with the act's ActInfo when the act has one), ctx.facts(char, target) (Interact.check's facts),
--       ctx.allowed(char, act, target, forced?) (the check, then the rate limit), ctx.finish(char) (each ctx.onRelease
--       hook, EatFood's keeps a half-eaten food's bites on its entry; then the item goes back and the character's
--       attributes clear, its bites left too), ctx.stow(char) (a carried tool put away, brief 37: each ctx.onRelease
--       hook, then the character's attributes clear; the item does not go back, its model stays the caller's),
--       ctx.mayHold(char, kind) -> ok, why? (each ctx.gates rule on a Hand.ITEM kind about to go into the hand, before
--       anything is lifted: the tools' carry limit), ctx.settle(char) (each ctx.onSettle hook on the held record, as
--       the hand ends without a place: standing, death, leaving; EatHand's puts a piece lifted off a grill back on it,
--       before ctx.finish), ctx.gesture(char, act) (an NPC's gesture), ctx.limiter
--   EatHold.pick(ctx, char, model, forced?) -> ok, why?   picks up a dish's food (HeldKind Food), a glass or a bottle;
--       forced skips the rate limit (an NPC's pick-up for a toast)
--   EatHold.acts(ctx) -> HoldActs   { pick, drop, forget, heldOf, seatInfo, onAct }, Eat's API for them
-- Types: Diner, Entry, HeldRecord, Facts, Cfg, Limiter, InteractRules, HoldWorld, ActInfo, Ctx, HoldActs.
-- Values: cfg is Kit.Food.Eat (Gaps, Piece, Reach, Bites) with Levels (Kit.Food.Models.Levels). The world's functions are
-- Eat.core's (Eat.luau); the game's are EatWorld's and EatHeldModel's.
local EatNames = require("./EatNames")

local ACT, HELD, WHY = EatNames.ACT, EatNames.HELD, EatNames.WHY

-- a character Model (a player's or an NPC's), or a test's stand-in
export type Diner = any
-- a TableItems entry (or a held model), or a test's stand-in
export type Entry = any
-- what a diner holds: its HeldKind and HeldItem, the entry's recipe, the held model (the entry for a glass or a bottle,
-- the chopsticks for food), the entry it came from, the bites taken of it and the bites it gives in all (bitesTotal,
-- Kit.Food.Eat.Bites, set by EatFood's hold hook; nil for a drink)
-- The hand's fields (6b3, C3; EatHand writes them): its Hand.ITEM kind (the HeldKind attribute), the utensil, the
-- return target (HeldFrom, a Hand.ref), whether the source entry itself is in the hand (whole), and a piece lifted off
-- a grill (its grill key and frozen record)
export type HeldRecord = {
	kind: string?,
	item: string?,
	recipe: string?,
	model: Entry,
	source: Entry,
	bites: number,
	bitesTotal: number?,
	hand: string?,
	utensil: string?,
	from: string?,
	whole: boolean?,
	laid: Entry?, -- the entry a Place laid off it (EatHand): where its bites left are kept
	grill: { key: string, piece: any }?,
	dipped: boolean?, -- C3's Dipped (EatFood's dip)
	wrap: { string }?, -- C3's Wrap: the wrapped items' keys (EatFood's wrap)
	tool: boolean?, -- a carried food or drink tool out (brief 37, ToolHold's): its source is the carried entry
}
-- Interact.check's facts
export type Facts = {
	alive: boolean,
	seatKey: string?,
	held: string?,
	tool: boolean?, -- a carried tool is out (the held record's tool)
	fill: number?,
	targetKey: string?,
	targetKind: string?,
	targetHeld: boolean?,
	distance: number?,
	empty: boolean?,
}
-- Kit.Food.Eat's values the acts read, and Kit.Food.Models.Levels
export type Cfg = {
	Gaps: { [string]: number },
	Piece: string,
	Reach: number,
	Bites: { [string]: number },
	Sips: { [string]: number },
	PourShots: number,
	Levels: { string },
}
export type Limiter = {
	allow: (who: Diner, act: string, now: number) -> boolean,
	forget: (who: Diner) -> (),
}
-- Interact (ReplicatedStorage.DalbitFood.Interact): the rules Eat uses
export type InteractRules = {
	ACTS: { string },
	check: (act: string, facts: Facts, cfg: Cfg) -> (boolean, string?),
	limiter: (gaps: { [string]: number }) -> Limiter,
	heldKindOf: (kind: string?, piece: string) -> string?,
	bite: (levels: { string }, perStep: number, taken: number) -> string,
	sip: (fill: number, sips: number) -> number,
	pour: (bottleFill: number, shots: number) -> number?,
	sipsFor: (recipe: string?, cfg: Cfg) -> number,
	toastMembers: (diners: { any }) -> ({ any }, { any }),
}
-- the world functions holding reads
export type HoldWorld = {
	now: () -> number,
	spawn: (fn: (...any) -> (), ...any) -> (),
	alive: (char: Diner) -> boolean,
	isPlayer: (char: Diner) -> boolean,
	seatKey: (char: Diner) -> string?,
	tableOf: (entry: Entry) -> string?,
	kindOf: (entry: Entry) -> string?,
	holderOf: (entry: Entry) -> Diner?,
	distance: (char: Diner, entry: Entry) -> number?,
	level: (entry: Entry) -> string?,
	fill: (entry: Entry) -> number,
	item: (entry: Entry) -> string?,
	recipeOf: (entry: Entry) -> string?,
	hold: (char: Diner, entry: Entry) -> Entry?,
	holdFood: (char: Diner, source: Entry) -> Entry?,
	release: (char: Diner, rec: HeldRecord) -> (),
	setHeld: (char: Diner, item: string?, kind: string?) -> (),
	play: (char: Diner, act: string) -> (),
	seatInfo: (seat: any) -> (string?, { any }?),
	-- the hand's Utensil and HeldFrom (EatHeldModel's; cleared as an item goes back)
	setHand: ((char: Diner, utensil: string?, from: string?) -> ())?,
	-- C3's BitesLeft (EatHeldModel's; cleared as an item goes back)
	setBitesLeft: ((char: Diner, left: number?) -> ())?,
}
-- what an act heard by a listener adds (brief 74; Eat.onAct's optional 4th argument, EatFood sends it for a bite): kind
-- the Hand.ITEM kind eaten, grade a piece's EatDepthNames.GRADE, hot whether it was hot, first whether it was the item's
-- first bite, contents a wrap's encoded contents (WrapRules.encode), sauce its sauce, perfect whether a PERFECT piece is
-- in it
export type ActInfo = {
	kind: string?,
	grade: string?,
	hot: boolean?,
	first: boolean?,
	contents: string?,
	sauce: string?,
	perfect: boolean?,
}
export type Listener = (char: Diner, act: string, item: string?, info: ActInfo?) -> ()
export type HoldHook = (char: Diner, rec: HeldRecord) -> ()
-- a rule on a Hand.ITEM kind about to go into a diner's hand: ok, or false and a Hand.REASON
export type Gate = (char: Diner, kind: string) -> (boolean, string?)
export type Ctx = {
	world: HoldWorld,
	cfg: Cfg,
	Interact: InteractRules,
	limiter: Limiter,
	held: { [Diner]: HeldRecord },
	listeners: { Listener },
	onHold: { HoldHook },
	onRelease: { HoldHook },
	onSettle: { HoldHook },
	gates: { Gate },
	hold: (char: Diner, rec: HeldRecord) -> (),
	settle: (char: Diner) -> (),
	stow: (char: Diner) -> (),
	mayHold: (char: Diner, kind: string) -> (boolean, string?),
	emit: (char: Diner, act: string, item: string?, info: ActInfo?) -> (),
	facts: (char: Diner, target: Entry?) -> Facts,
	finish: (char: Diner) -> (),
	allowed: (char: Diner, act: string, target: Entry?, forced: boolean?) -> (boolean, string?),
	gesture: (char: Diner, act: string) -> (),
}
export type HoldActs = {
	pick: (char: Diner, model: Entry) -> (boolean, string?),
	drop: (char: Diner) -> (boolean, string?),
	forget: (char: Diner) -> (),
	heldOf: (char: Diner) -> (string?, string?),
	seatInfo: (seat: any) -> (string?, { any }?),
	onAct: (fn: Listener) -> (),
}

local EatHold = {}

-- the metatable of a weak-keyed table
local WEAK = table.freeze({ __mode = "k" })

function EatHold.new(world: HoldWorld, cfg: Cfg, Interact: InteractRules): Ctx
	for _, act in ACT :: { [string]: string } do
		assert(table.find(Interact.ACTS, act) ~= nil, "EatHold: EatNames.ACT." .. act .. " is not one of Interact.ACTS")
	end
	local held: { [Diner]: HeldRecord } = {}
	local listeners: { Listener } = {}
	local onHold: { HoldHook } = {}
	local onRelease: { HoldHook } = {}
	local onSettle: { HoldHook } = {}
	local gates: { Gate } = {}
	local limiter = Interact.limiter(cfg.Gaps)

	-- the record in hand, then the hooks, at once (EatFood's sets the bites before the act is heard)
	local function hold(char: Diner, rec: HeldRecord)
		held[char] = rec
		for _, fn in onHold do
			fn(char, rec)
		end
	end

	local function emit(char: Diner, act: string, item: string?, info: ActInfo?)
		for _, fn in listeners do
			world.spawn(fn, char, act, item, info)
		end
	end

	local function facts(char: Diner, target: Entry?): Facts
		local rec = held[char]
		local hasTarget = target ~= nil
		return {
			alive = world.alive(char),
			seatKey = world.seatKey(char),
			held = if rec ~= nil then rec.kind else nil,
			tool = rec ~= nil and rec.tool == true,
			fill = if rec ~= nil and rec.model ~= nil then world.fill(rec.model) else nil,
			targetKey = if hasTarget then world.tableOf(target) else nil,
			targetKind = if hasTarget then world.kindOf(target) else nil,
			targetHeld = if hasTarget then world.holderOf(target) ~= nil else nil,
			distance = if hasTarget then world.distance(char, target) else nil,
			empty = if hasTarget then world.level(target) == cfg.Levels[#cfg.Levels] else nil,
		}
	end

	-- the hand empty: the character's attributes clear (its utensil and bites left too)
	local function emptied(char: Diner)
		world.setHeld(char, nil, nil)
		local setHand = world.setHand
		if setHand ~= nil then
			setHand(char, nil, nil)
		end
		local setBitesLeft = world.setBitesLeft
		if setBitesLeft ~= nil then
			setBitesLeft(char, nil)
		end
	end

	-- the record out of the hand, each release hook run on it; nil when the hand was empty
	local function takeOut(char: Diner): HeldRecord?
		local rec = held[char]
		held[char] = nil
		if rec ~= nil then
			for _, fn in onRelease do
				fn(char, rec)
			end
		end
		return rec
	end

	local function finish(char: Diner)
		local rec = takeOut(char)
		if rec ~= nil then
			world.release(char, rec)
		end
		emptied(char)
	end

	-- the hand ends without a place (standing, death, leaving): each settle hook on the record still in hand
	local function settle(char: Diner)
		local rec = held[char]
		if rec == nil then
			return
		end
		for _, fn in onSettle do
			fn(char, rec)
		end
	end

	-- a carried tool put away: out of the hand without going back anywhere (ToolHold keeps its model)
	local function stow(char: Diner)
		takeOut(char)
		emptied(char)
	end

	local function mayHold(char: Diner, kind: string): (boolean, string?)
		for _, gate in gates do
			local ok, why = gate(char, kind)
			if not ok then
				return false, why
			end
		end
		return true, nil
	end

	-- the act stands: Interact's check, then the rate limit (unless forced, as an NPC's toast pick-up), so only an act
	-- that would stand spends the diner's gap
	local function allowed(char: Diner, act: string, target: Entry?, forced: boolean?): (boolean, string?)
		local ok, why = Interact.check(act, facts(char, target), cfg)
		if not ok then
			return false, why
		end
		if forced ~= true and not limiter.allow(char, act, world.now()) then
			return false, WHY.rate
		end
		return true, nil
	end

	local function gesture(char: Diner, act: string)
		if not world.isPlayer(char) then
			world.play(char, act)
		end
	end

	local ctx: Ctx = {
		world = world,
		cfg = cfg,
		Interact = Interact,
		limiter = limiter,
		held = held,
		listeners = listeners,
		onHold = onHold,
		onRelease = onRelease,
		onSettle = onSettle,
		gates = gates,
		hold = hold,
		settle = settle,
		stow = stow,
		mayHold = mayHold,
		emit = emit,
		facts = facts,
		finish = finish,
		allowed = allowed,
		gesture = gesture,
	}
	setmetatable(ctx.held, WEAK) -- weak-keyed, so a gone diner drops out
	return ctx
end

function EatHold.pick(ctx: Ctx, char: Diner, model: Entry, forced: boolean?): (boolean, string?)
	local world = ctx.world
	local ok, why = ctx.allowed(char, ACT.pick, model, forced)
	if not ok then
		return false, why
	end
	local kind = ctx.Interact.heldKindOf(world.kindOf(model), ctx.cfg.Piece)
	local item, recipe = world.item(model), world.recipeOf(model)
	local inHand = if kind == HELD.Food then world.holdFood(char, model) else world.hold(char, model)
	if inHand == nil then
		return false, WHY.noHand
	end
	local rec: HeldRecord = { kind = kind, item = item, recipe = recipe, model = inHand, source = model, bites = 0 }
	ctx.hold(char, rec)
	world.setHeld(char, rec.item, kind)
	ctx.emit(char, ACT.pick, rec.item)
	return true, nil
end

function EatHold.acts(ctx: Ctx): HoldActs
	local world, held = ctx.world, ctx.held

	local function pick(char: Diner, model: Entry): (boolean, string?)
		return EatHold.pick(ctx, char, model, false)
	end

	local function drop(char: Diner): (boolean, string?)
		local ok, why = ctx.allowed(char, ACT.drop, nil)
		if not ok then
			return false, why
		elseif held[char].tool == true then
			return false, WHY.busy -- a carried tool is put away or put back through the tools (brief 37)
		end
		local item = held[char].item
		ctx.finish(char)
		ctx.emit(char, ACT.drop, item)
		return true, nil
	end

	-- the character is going (death, respawn, leaving, an NPC removed): its item goes back, with no rate limit
	local function forget(char: Diner)
		if held[char] ~= nil then
			ctx.settle(char)
			ctx.finish(char)
		end
		ctx.limiter.forget(char)
	end

	local function heldOf(char: Diner): (string?, string?)
		local rec = held[char]
		if rec == nil then
			return nil, nil
		end
		return rec.kind, rec.item
	end

	local function seatInfo(seat: any): (string?, { any }?)
		return world.seatInfo(seat)
	end

	local function onAct(fn: Listener)
		table.insert(ctx.listeners, fn)
	end

	return { pick = pick, drop = drop, forget = forget, heldOf = heldOf, seatInfo = seatInfo, onAct = onAct }
end

return EatHold
