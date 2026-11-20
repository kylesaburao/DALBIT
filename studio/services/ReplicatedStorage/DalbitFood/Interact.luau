--!strict
-- The food loop's interaction rules (phase 6b1, decisions 2, 5, 6, 8, 9, 22, e; brief 22 A1 and A6): pure Luau on plain
-- values, no Roblox API and no requires, shared by the client (FoodClient: what a click means) and the server (Eat:
-- whether an act stands, and how far a dish or glass empties), and driven by the offline tests
-- (studio/services/ServerScriptService/DalbitFood/tests/eat.luau). Every number is in cfg (Kit.Food.Eat's values by
-- name: a table on the server, an attribute reader on a client). Nothing here restricts a player beyond the brief's
-- checks: seated at that table or holding; the reach; the rate limits.
--
--   Interact.click(state, target, cfg)   -> intent or nil: what a click on `target` means for a diner in `state`
--       state  { seated: boolean, near: boolean (the target within cfg.Reach), held: HeldKind?, modifier: boolean }
--       target { kind: "piece" | "meat" | "food" | "glass" | "bottle" | nil, key: GrillKey?, id (the TableItems
--                entry's name), pieceId, pieceState (Grill.state), ownHeld: boolean (the clicker's own held model) }
--       intent { remote: "Grill" | "Act", args: { ... } (the remote's arguments), anim: act key of cfg.Anims? }
--       the modifier makes any click a toast, whatever the hand holds (brief 37 answer 32)
--   Interact.toast()                     -> intent: the toast, with any hand (a click with the modifier, or the toast key)
--   Interact.drop(held)                  -> intent, or nil when nothing is held (check's "drop" rule): putting the held item back
--   Interact.gapOf(intent)               -> the limiter's key for an intent: GRILL_GAP for the Grill remote, else the act
--   Interact.targetOf(foodKind, isPiece) -> the click target's kind of a table item: a taken grill piece is food; no FoodKind,
--                                           none; Meat, Glass and Bottle are their own; any other FoodKind is food
--   Interact.check(act, facts, cfg)      -> true, or false and a reason: the server's test of an act
--       facts { alive, seatKey (the diner's grill table, or nil), held (HeldKind?), tool (a carried tool is out, brief
--               37), targetKey (the item's grill), targetKind (FoodKind or cfg.Piece), targetHeld (someone holds it),
--               distance (studs, root to target), fill (the held glass's or bottle's Fill), level (the target's Level),
--               empty (a dish with nothing left) }
--       the toast stands with any hand (brief 37 answers 32, 88): the toaster raises the tool out, a drink, or an empty
--       hand
--   Interact.limiter(gaps)               -> { allow(who, act, now) -> boolean }: one diner's acts of a kind at most one
--                                           per gaps[act] seconds
--   Interact.bite(levels, perStep, taken) -> the level a dish shows after `taken` bites at perStep bites a level step
--   Interact.sip(fill, sips)             -> the fill after one sip of a glass that takes `sips` sips from full
--   Interact.pour(bottleFill, shots)     -> the bottle's fill after one pour, or nil when it is empty
--   Interact.canToast(held, tool)        -> whether a diner joins another's toast: a drink in hand (a Glass or a
--                                           Bottle HeldKind: a glass, a cup, a bottle, the water bottle) or any tool out
--                                           (tool true: even an emptied glass, or food)
--   Interact.toastMembers(diners)        -> members, toPick: diners { model, held, npc, glass?, tool?, caller? };
--                                           members are the toaster (caller, whatever the hand) and every diner
--                                           canToast admits; toPick are NPC diners with a free hand and a glass to pick
--                                           up
--   Interact.sipsFor(recipe, cfg)        -> the sips a glass of that recipe (SojuGlass, BeerGlass) gives from full
-- Names (frozen tables, the one place a string is spelled): REMOTE (an intent's remote), ACT and ACTS (the Act remote's
-- acts, by name and in order), GRILL_ACT and GRILL (the Grill remote's), GRILL_GAP (its limiter key), TARGET (a click
-- target's kind), FOOD_KIND (the FoodKind values a click tells apart), HELD (the held kinds) and PIECE_STATE (the
-- Grill.state values a click tells apart).
-- Types: State, Target, Intent, Facts, Cfg, ToastDiner, Limiter.
local Interact = {}

-- a diner's state for a click
export type State = { seated: boolean?, near: boolean?, held: string?, modifier: boolean? }
-- what a click lands on (pieceId is Grill's piece id)
export type Target = {
	kind: string?,
	key: string?,
	id: string?,
	pieceId: any?,
	pieceState: string?,
	ownHeld: boolean?,
}
-- a click's meaning: the remote, its arguments and the act's gesture
export type Intent = { remote: string, args: { any }, anim: string? }
-- the server's facts for a check
export type Facts = {
	alive: boolean,
	seatKey: string?,
	held: string?,
	tool: boolean?,
	fill: number?,
	targetKey: string?,
	targetKind: string?,
	targetHeld: boolean?,
	distance: number?,
	level: string?,
	empty: boolean?,
}
-- the values a check reads (Kit.Food.Eat's)
export type Cfg = { Piece: string, Reach: number }
-- a diner the toast considers
export type ToastDiner = { model: any, held: string?, npc: boolean, glass: any?, tool: boolean?, caller: boolean? }
export type Limiter = {
	allow: (who: any, act: string, now: number) -> boolean,
	forget: (who: any) -> (),
}

-- the remotes an intent names
Interact.REMOTE = table.freeze({ Grill = "Grill", Act = "Act" })
-- the acts (the Act remote's first argument) and the Grill remote's
Interact.ACT = table.freeze({
	pick = "pick",
	bite = "bite",
	sip = "sip",
	pour = "pour",
	toast = "toast",
	drop = "drop",
})
Interact.ACTS = table.freeze({
	Interact.ACT.pick,
	Interact.ACT.bite,
	Interact.ACT.sip,
	Interact.ACT.pour,
	Interact.ACT.toast,
	Interact.ACT.drop,
})
Interact.GRILL_ACT = table.freeze({ place = "place", take = "take" })
Interact.GRILL = table.freeze({ Interact.GRILL_ACT.place, Interact.GRILL_ACT.take })
-- the limiter's key for the Grill remote's acts (Kit.Food.Eat.Gaps names it)
Interact.GRILL_GAP = "grill"
-- the kinds a click lands on
Interact.TARGET = table.freeze({ Piece = "piece", Meat = "meat", Food = "food", Glass = "glass", Bottle = "bottle" })
-- the FoodKind values a click tells apart (Kit.Food.Eat.KindAttribute's)
Interact.FOOD_KIND = table.freeze({ Meat = "Meat", Glass = "Glass", Bottle = "Bottle" })
-- the held kinds (HeldKind)
Interact.HELD = table.freeze({ Food = "Food", Glass = "Glass", Bottle = "Bottle" })
-- Grill.state's values a click tells apart
Interact.PIECE_STATE = table.freeze({ Done = "done", Burnt = "burnt" })

local ACT, GRILL_ACT, TARGET, HELD = Interact.ACT, Interact.GRILL_ACT, Interact.TARGET, Interact.HELD

-- the held kinds that join a toast as they are: a drink in hand (Hand.DRINKS' kinds by their legacy HeldKind)
local TOAST_HELD: { [string]: boolean } = table.freeze({ [HELD.Glass] = true, [HELD.Bottle] = true })

-- the item kinds a seated diner picks up, and the held kind each becomes
local PICK_HELD: { [string]: string } = table.freeze({
	Plate = HELD.Food,
	Stew = HELD.Food,
	Banchan = HELD.Food,
	Glass = HELD.Glass,
	Bottle = HELD.Bottle,
})

-- a click target's kind by its FoodKind: Meat, Glass and Bottle are their own
local KIND_TARGET: { [string]: string } = table.freeze({
	[Interact.FOOD_KIND.Meat] = TARGET.Meat,
	[Interact.FOOD_KIND.Glass] = TARGET.Glass,
	[Interact.FOOD_KIND.Bottle] = TARGET.Bottle,
})

-- the held kind a picked item becomes, or nil when it cannot be held; `piece` is cfg.Piece (a taken piece is food)
function Interact.heldKindOf(kind: string?, piece: string): string?
	if kind == piece then
		return HELD.Food
	end
	return if kind ~= nil then PICK_HELD[kind] else nil
end

-- ---------------------------------------------------------------- the client: what a click means

local function grill(action: string, target: Target, anim: string): Intent
	local arg = if action == GRILL_ACT.place then target.id else target.pieceId
	return { remote = Interact.REMOTE.Grill, args = { action, target.key, arg }, anim = anim }
end

function Interact.toast(): Intent
	return { remote = Interact.REMOTE.Act, args = { ACT.toast }, anim = nil }
end

function Interact.drop(held: string?): Intent?
	if held == nil then
		return nil
	end
	return { remote = Interact.REMOTE.Act, args = { ACT.drop }, anim = nil }
end

function Interact.gapOf(intent: Intent): string
	return if intent.remote == Interact.REMOTE.Grill then Interact.GRILL_GAP else intent.args[1]
end

function Interact.targetOf(foodKind: string?, isPiece: boolean): string?
	if isPiece then
		return TARGET.Food
	end
	if foodKind == nil then
		return nil
	end
	local named = KIND_TARGET[foodKind]
	return if named ~= nil then named else TARGET.Food
end

function Interact.click(state: State, clicked: Target?, _cfg: any?): Intent?
	local target: Target = if clicked ~= nil then clicked else {}
	local held = state.held
	-- a toast: the modifier with any hand, a drink, food or nothing (brief 37 answer 32), on any click
	if state.modifier then
		return Interact.toast()
	end
	local kind = target.kind
	-- the grill goes on with a hand full: placing and taking need a seat at the table; a piece still cooking is left to
	-- cook (no flip, brief 74 item 34), so a click on it means nothing
	if state.seated and state.near and target.key then
		if kind == TARGET.Meat then
			return grill(GRILL_ACT.place, target, GRILL_ACT.place)
		elseif kind == TARGET.Piece then
			local done = target.pieceState == Interact.PIECE_STATE.Done
				or target.pieceState == Interact.PIECE_STATE.Burnt
			return if done then grill(GRILL_ACT.take, target, GRILL_ACT.take) else nil
		end
	end
	if held == HELD.Bottle then
		if kind == TARGET.Glass and not target.ownHeld and state.near then
			return { remote = Interact.REMOTE.Act, args = { ACT.pour, target.key, target.id }, anim = ACT.pour }
		end
		return nil
	elseif held == HELD.Glass then
		return { remote = Interact.REMOTE.Act, args = { ACT.sip }, anim = ACT.sip }
	elseif held == HELD.Food then
		return { remote = Interact.REMOTE.Act, args = { ACT.bite }, anim = ACT.bite }
	end
	-- an empty hand picks nothing by a click on the world: the hand picks (its target snaps to the nearest item, the
	-- topmost first; Remotes.Hand), so a click on whatever the pointer lands on never takes an item
	return nil
end

-- ---------------------------------------------------------------- the server: whether an act stands

function Interact.check(act: string, facts: Facts, cfg: Cfg): (boolean, string?)
	if not facts.alive then
		return false, "dead"
	end
	local held = facts.held
	if act == ACT.pick then
		if held ~= nil then
			return false, "handFull"
		elseif facts.seatKey == nil then
			return false, "notSeated"
		elseif facts.targetKey ~= facts.seatKey then
			return false, "otherTable"
		elseif facts.targetHeld then
			return false, "taken"
		elseif Interact.heldKindOf(facts.targetKind, cfg.Piece) == nil then
			return false, "notPickable"
		elseif facts.empty then
			return false, "empty"
		elseif facts.distance == nil or facts.distance > cfg.Reach then
			return false, "far"
		end
		return true
	elseif act == ACT.bite then
		return held == HELD.Food, if held == HELD.Food then nil else "noFood"
	elseif act == ACT.sip then
		if held ~= HELD.Glass then
			return false, "noGlass"
		elseif (facts.fill or 0) <= 0 then
			return false, "emptyGlass"
		end
		return true
	elseif act == ACT.pour then
		if held ~= HELD.Bottle then
			return false, "noBottle"
		elseif (facts.fill or 0) <= 0 then
			return false, "emptyBottle"
		elseif facts.targetKind ~= Interact.FOOD_KIND.Glass then
			return false, "notAGlass"
		elseif facts.distance == nil or facts.distance > cfg.Reach then
			return false, "far"
		end
		return true
	elseif act == ACT.toast then
		return true
	elseif act == ACT.drop then
		return held ~= nil, if held ~= nil then nil else "nothingHeld"
	elseif table.find(Interact.GRILL, act) ~= nil then
		if facts.seatKey == nil then
			return false, "notSeated"
		elseif facts.targetKey ~= facts.seatKey then
			return false, "otherTable"
		end
		return true
	end
	return false, "unknownAct"
end

function Interact.limiter(gaps: { [string]: number }): Limiter
	local last: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
	local self = {}
	function self.allow(who: any, act: string, now: number): boolean
		local gap = gaps[act]
		if gap == nil then
			return false
		end
		local mine = last[who]
		if not mine then
			mine = {}
			last[who] = mine
		end
		local at = mine[act]
		if at and now - at < gap then
			return false
		end
		mine[act] = now
		return true
	end
	function self.forget(who: any)
		last[who] = nil
	end
	return self
end

-- ---------------------------------------------------------------- emptying in stages

function Interact.bite(levels: { string }, perStep: number, taken: number): string
	local i = 1 + math.floor(taken / perStep)
	return levels[math.min(i, #levels)]
end

-- fills are kept as whole steps of 1/n so repeated sips land exactly on 0
local function step(fill: number, n: number): number
	return math.max(0, math.floor(fill * n + 0.5) - 1) / n
end

function Interact.sip(fill: number, sips: number): number
	return step(fill, sips)
end

function Interact.pour(bottleFill: number, shots: number): number?
	if bottleFill <= 0 then
		return nil
	end
	return step(bottleFill, shots)
end

function Interact.sipsFor(recipe: string?, cfg: { Sips: { [string]: number } }): number
	local sips = if recipe ~= nil then cfg.Sips[recipe] else nil
	return if sips ~= nil then sips else cfg.Sips.Default
end

-- ---------------------------------------------------------------- the toast

function Interact.canToast(held: string?, tool: boolean?): boolean
	return tool == true or (held ~= nil and TOAST_HELD[held] == true)
end

function Interact.toastMembers(diners: { ToastDiner }): ({ any }, { ToastDiner })
	local members: { any }, toPick: { ToastDiner } = {}, {}
	for _, d in diners do
		if d.caller == true or Interact.canToast(d.held, d.tool) then
			table.insert(members, d.model)
		elseif d.npc and d.held == nil and d.glass ~= nil then
			table.insert(members, d.model)
			table.insert(toPick, d)
		end
	end
	return members, toPick
end

return Interact
