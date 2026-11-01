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

-- the acts (the Act remote's first argument) and the Grill remote's
Interact.ACTS = table.freeze({ "pick", "bite", "sip", "pour", "toast", "drop" })
Interact.GRILL = table.freeze({ "place", "flip", "take" })

-- the held kinds that join a toast as they are: a drink in hand (Hand.DRINKS' kinds by their legacy HeldKind)
local TOAST_HELD: { [string]: boolean } = table.freeze({ Glass = true, Bottle = true })

-- the item kinds a seated diner picks up, and the held kind each becomes
local PICK_HELD: { [string]: string } = table.freeze({
	Plate = "Food",
	Stew = "Food",
	Banchan = "Food",
	Glass = "Glass",
	Bottle = "Bottle",
})

-- the held kind a picked item becomes, or nil when it cannot be held; `piece` is cfg.Piece (a taken piece is food)
function Interact.heldKindOf(kind: string?, piece: string): string?
	if kind == piece then
		return "Food"
	end
	return if kind ~= nil then PICK_HELD[kind] else nil
end

-- ---------------------------------------------------------------- the client: what a click means

local function grill(action: string, target: Target, anim: string): Intent
	local arg = if action == "place" then target.id else target.pieceId
	return { remote = "Grill", args = { action, target.key, arg }, anim = anim }
end

function Interact.click(state: State, clicked: Target?, _cfg: any?): Intent?
	local target: Target = if clicked ~= nil then clicked else {}
	local held = state.held
	-- a toast: the modifier with any hand, a drink, food or nothing (brief 37 answer 32), on any click
	if state.modifier then
		return { remote = "Act", args = { "toast" }, anim = nil }
	end
	local kind = target.kind
	-- the grill goes on with a hand full: placing, flipping and taking need a seat at the table
	if state.seated and state.near and target.key then
		if kind == "meat" then
			return grill("place", target, "place")
		elseif kind == "piece" then
			local done = target.pieceState == "done" or target.pieceState == "burnt"
			return grill(if done then "take" else "flip", target, if done then "take" else "flip")
		end
	end
	if held == "Bottle" then
		if kind == "glass" and not target.ownHeld and state.near then
			return { remote = "Act", args = { "pour", target.key, target.id }, anim = "pour" }
		end
		return nil
	elseif held == "Glass" then
		return { remote = "Act", args = { "sip" }, anim = "sip" }
	elseif held == "Food" then
		return { remote = "Act", args = { "bite" }, anim = "bite" }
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
	if act == "pick" then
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
	elseif act == "bite" then
		return held == "Food", if held == "Food" then nil else "noFood"
	elseif act == "sip" then
		if held ~= "Glass" then
			return false, "noGlass"
		elseif (facts.fill or 0) <= 0 then
			return false, "emptyGlass"
		end
		return true
	elseif act == "pour" then
		if held ~= "Bottle" then
			return false, "noBottle"
		elseif (facts.fill or 0) <= 0 then
			return false, "emptyBottle"
		elseif facts.targetKind ~= "Glass" then
			return false, "notAGlass"
		elseif facts.distance == nil or facts.distance > cfg.Reach then
			return false, "far"
		end
		return true
	elseif act == "toast" then
		return true
	elseif act == "drop" then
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
