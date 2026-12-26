--!strict
-- The visible tray's carry, Life's side (brief 22 item 42; docs/detail-notes/6b/interfaces.md "6b3" C6 "The visible
-- tray"): which trays a server holds, when they are set down, and what FoodBus.Delivered says afterwards. Pure Luau with
-- no requires and no Roblox API: every instance is opaque and every act on one goes through the Ops the runtime passes
-- in (LifeJobs fills them), so the offline test (tests/traycarry.luau) drives it.
--
-- A tray set is one Kitchen ticket's trays (FoodBus.trayFor's list, bottom first), kept in the sets book by ticket id
-- (LifeState's trays) from the moment they are filled until the ticket is delivered (TrayCarry.finish). It is filled
-- once: at a Carry's pickup, or for a tray that rides the service car when its runner takes the Lift job. A fill that
-- gives no tray (FoodBus.trayFor not filled, an error, nil or an empty list) is warned and marks the set missing: that
-- ticket is delivered as before (Delivered with no carried), so nothing is lost.
-- Two trays (or more, when a server carries two tickets) are stacked on the one weld point at the grip hand, each board
-- welded on the one below (Ops.weld) a rise clear of the pieces on that lower tray now (TrayCarry.stack: Ops.measure
-- each time it stacks, an emptied tray giving its board alone), never more than Ops.riseMax (a higher reading is warned
-- and held at it), the one-handed CarryTray animation holding the bottom board. No weld goes live with a tray away
-- from where it holds it: a grip places the bottom tray at the hand (Ops.placeHeld) first, the stack places each tray
-- at its rise on the one below (Ops.placeOn) before its weld, and the grip's weld and the parenting come last, so every
-- piece keeps the offset from its board it was built with (a tray's pieces are welded to its board by WeldConstraints
-- made where it was built). For the service car's rack, whose load takes one Model a ticket, two trays go into one holder Model
-- (PrimaryPart the bottom board) and come out of it as they come off the rack.
-- A server's hand: the sets it holds, the stack's welds and the grip's weld. Each step (TrayCarry.handStep) it takes
-- the ready sets of the tickets it carries now (a Carry from its pickup to the table and through its act, a Lift from
-- the pass to the service car). A set whose ticket it no longer carries (its act ended, a new job, Returning, any other
-- state) is let go that step: a Lift's not set down goes back for the rack's load; a set down one (empty, or full when
-- its table was gone) is destroyed and stays in the book for the ticket's delivery (TrayCarry.finish); any other (a
-- Carry given back or dropped) is destroyed and leaves the book at once, so a second taker's fill never leaves two
-- copies. A set-down re-stacks the hand on its next step, so no board keeps a rise measured over food that has left. A set another server still holds (not set down) is filled again
-- for this one, once: a hand never holds two sets of one ticket, so two servers on one ticket hold one set each and
-- never fill it again each step. A re-grip that finds no grip hand unparents the trays (Ops.loose), so no tray is left
-- in a body with no weld. At its post (the clock-in drop too) every tray it holds is destroyed.
--
--   TrayCarry.WHY                       the reasons a fill gives no tray (Ops.warn's reason): NoFood, NotList, Empty
--   TrayCarry.WARN                      the other warnings' reasons: NotLaid (delivered with its trays not set down),
--                                       NoHand (a server with no grip hand), NoBoard (a tray with no board to stack on
--                                       or by: that pair is not welded), TallStack (a rise over Ops.riseMax, held at it)
--   TrayCarry.DELIVERY                  what Delivered does for a delivered ticket: Plain (fired as before, no carry),
--                                       Carried (fired with carried = true), None (not fired: no tray was set down)
--   TrayCarry.list(got) -> ({ Tray }?, why?)   trayFor's result as a list of trays, or nil and the reason
--   TrayCarry.fill(sets, ticket, ops) -> Set   the ticket's set (its id's in the book, else filled now)
--   TrayCarry.ready(set) -> boolean     whether a server may take it: trays, not on the rack, nobody holding it
--   TrayCarry.rackModel(set, ops) -> Tray?     the one Model for the rack (the tray, or a holder of the stack); nil
--                                       for a missing set
--   TrayCarry.offRack(set, model, ops)  the rack's model back as the set's trays (a holder emptied and destroyed)
--   TrayCarry.newHand() -> Hand
--   TrayCarry.holds(hand) -> boolean    whether the hand holds any tray
--   TrayCarry.handStep(hand, who, step, sets, ops)   step: { tickets (the ticket records it carries now), lift (they
--                                       are a Lift's), atPost }; the hand as above, re-gripped (re-stacked) when it
--                                       changed or a set in it was set down
--   TrayCarry.setDown(hand, id, ops) -> boolean?, Receipt? (only on the first complete lay)    at TraySetDown, the held set of ticket id: Ops.setDown once per
--                                       tray, the hand marked to re-stack; whether any returned true, or nil when the
--                                       hand holds no such set
--   TrayCarry.delivery(set?) -> Delivery
--   TrayCarry.finish(sets, id, ops) -> Delivery   the ticket was delivered: its set leaves the book, and a set never
--                                       set down is warned and, when nobody holds it and it is off the rack, destroyed
--   TrayCarry.prune(sets, alive, ops)   destroys the sets of tickets gone (alive(id) false) that nobody holds and that
--                                       are off the rack
--   TrayCarry.clear(sets, ops)          destroys every set in the book (the house going)
--   TrayCarry.reset(sets, hands, release, ops) -> Reset   a new Building (its ticket ids start again) or the house
--                                       going: every hand let go of its sets and emptied (its welds and grip undone),
--                                       each set on or for the service car's rack handed to release(rack) first (true
--                                       when it took the model off the car), then every set destroyed and the book
--                                       left empty; the counts, for the caller's warning
--   TrayCarry.stack(trays, ops) -> { Tray }   each tray placed (Ops.placeOn) and then welded (Ops.weld) on the one
--                                       below it at TrayCarry.rise over Ops.measure's now; the welds
--   TrayCarry.top(m) -> number          a measured tray's top over its board's centre: its highest piece on it, or its
--                                       board's own top when it is empty
--   TrayCarry.rise(top, gap, half, max) -> (number, boolean)   a stacked board's centre above the one below it: the
--                                       lower tray's top, the gap, the upper board's half thickness, held at max; and
--                                       whether it was held
-- Mirror of studio/npc/TrayCarry.luau in the project folder.
local TrayCarry = {}

-- an instance the runtime made (a tray Model, a holder, a weld): opaque here
export type Tray = any

export type Ops = {
	-- FoodBus.trayFor(ticket)'s result, or nil when the food side is not running (an error is warned and nil)
	fill: (ticket: any) -> any,
	-- FoodBus.setDown(ticket, tray): true when its pieces are laid (an error is warned and false)
	setDown: (ticket: any, tray: Tray) -> (boolean, Player?),
	-- a tray's board half thickness and the tops (over the board's centre) of the pieces on it now; nil with no board
	measure: (tray: Tray) -> Measure?,
	-- the tray moved whole (its board and every piece on it) so its board sits where the grip's weld holds it at who's
	-- grip hand; nothing moved when who has no grip hand or the tray no board
	placeHeld: (who: any, tray: Tray) -> (),
	-- the upper tray moved whole so its board sits rise studs above lower's board's centre, where its weld holds it
	placeOn: (lower: Tray, upper: Tray, rise: number) -> (),
	-- upper's board welded on lower's board, rise studs above its centre (upper placed there first); the weld
	weld: (lower: Tray, upper: Tray, rise: number) -> Tray,
	-- the gap between a stacked board and the top of the tray below it, and the most a board may stand above the one
	-- below it (Kit.Npc.TrayStackGap, TrayRiseMax)
	gap: number,
	riseMax: number,
	-- destroys welds
	unweld: (welds: { Tray }) -> (),
	-- one Model holding the trays, PrimaryPart the bottom board
	bundle: (trays: { Tray }) -> Tray,
	-- the trays out of the holder (unparented), the holder destroyed
	unbundle: (holder: Tray, trays: { Tray }) -> (),
	-- the bottom tray welded at who's grip hand (placed there first) and every tray under its body; the weld, or nil
	-- (no hand: nothing moved)
	grip: (who: any, trays: { Tray }) -> Tray?,
	-- the trays unparented
	loose: (trays: { Tray }) -> (),
	destroy: (tray: Tray) -> (),
	-- a rate-limited warning, by its reason
	warn: (reason: string, message: string) -> (),
}

export type Measure = { half: number, tops: { number } }

export type Set = {
	ticket: any, -- Kitchen's ticket record (its key follows a move)
	id: number,
	trays: { Tray },
	missing: boolean,
	holder: any?, -- the server whose hand has it
	lift: boolean, -- taken for a Lift: it goes back for the rack's load
	rack: Tray?, -- the Model on (or for) the service car's rack
	welds: { Tray }, -- the stack's welds while it is bundled for the rack
	laid: boolean, -- set down (TrayCarry.setDown ran)
	carried: boolean, -- some setDown returned true
}

-- restack: a set in it was set down since its last grip, so its stack is measured again on the next step
export type Hand = { sets: { Set }, welds: { Tray }, grip: Tray?, restack: boolean }

export type Step = { tickets: { any }, lift: boolean, atPost: boolean }

-- what TrayCarry.reset did: the book's sets destroyed, the sets taken out of hands, the racks release took off the car
export type Reset = { sets: number, held: number, released: number }

export type Why = "NoFood" | "NotList" | "Empty"
export type Delivery = "Plain" | "Carried" | "None"

TrayCarry.WHY = table.freeze({
	NoFood = "NoFood" :: Why,
	NotList = "NotList" :: Why,
	Empty = "Empty" :: Why,
})

TrayCarry.DELIVERY = table.freeze({
	Plain = "Plain" :: Delivery,
	Carried = "Carried" :: Delivery,
	None = "None" :: Delivery,
})

-- the warnings' reasons other than a fill's
local WARN = table.freeze({ NotLaid = "NotLaid", NoHand = "NoHand", NoBoard = "NoBoard", TallStack = "TallStack" })
TrayCarry.WARN = WARN

local MODULE = "TrayCarry: "

local function ticketName(ticket: any): string
	return "ticket " .. tostring(if type(ticket) == "table" then ticket.id else ticket)
end

function TrayCarry.list(got: any): ({ Tray }?, Why?)
	if got == nil then
		return nil, TrayCarry.WHY.NoFood
	end
	if type(got) ~= "table" then
		return nil, TrayCarry.WHY.NotList
	end
	local out = {}
	for _, tray in ipairs(got) do
		if tray ~= nil then
			table.insert(out, tray)
		end
	end
	if #out == 0 then
		return nil, TrayCarry.WHY.Empty
	end
	return out, nil
end

function TrayCarry.fill(sets: { [number]: Set }, ticket: any, ops: Ops): Set
	local id = ticket.id
	local have = sets[id]
	if have ~= nil then
		return have
	end
	local trays, why = TrayCarry.list(ops.fill(ticket))
	if trays == nil then
		ops.warn(
			tostring(why),
			MODULE
				.. ticketName(ticket)
				.. ": FoodBus.trayFor gave no tray ("
				.. tostring(why)
				.. "); it is delivered as before, not carried"
		)
	end
	local set: Set = {
		ticket = ticket,
		id = id,
		trays = if trays ~= nil then trays else {},
		missing = trays == nil,
		holder = nil,
		lift = false,
		rack = nil,
		welds = {},
		laid = false,
		carried = false,
	}
	sets[id] = set
	return set
end

function TrayCarry.ready(set: Set): boolean
	return not set.missing and set.rack == nil and set.holder == nil and not set.laid
end

function TrayCarry.rackModel(set: Set, ops: Ops): Tray?
	if set.missing or #set.trays == 0 then
		return nil
	end
	if set.rack == nil then
		if #set.trays == 1 then
			set.rack = set.trays[1]
		else
			set.welds = TrayCarry.stack(set.trays, ops)
			set.rack = ops.bundle(set.trays)
		end
	end
	return set.rack
end

function TrayCarry.offRack(set: Set, model: Tray, ops: Ops)
	if model ~= set.trays[1] then
		ops.unbundle(model, set.trays)
	end
	ops.unweld(set.welds)
	set.welds = {}
	set.rack = nil
end

function TrayCarry.newHand(): Hand
	return { sets = {}, welds = {}, grip = nil, restack = false }
end

function TrayCarry.holds(hand: Hand?): boolean
	return hand ~= nil and #hand.sets > 0
end

local function destroySet(set: Set, ops: Ops)
	ops.unweld(set.welds)
	set.welds = {}
	if set.rack ~= nil and set.rack ~= set.trays[1] then
		ops.destroy(set.rack)
	end
	set.rack = nil
	for _, tray in set.trays do
		ops.destroy(tray)
	end
	set.trays = {}
end

-- the hand's trays, bottom first: its sets' in the order it took them
local function trays(hand: Hand): { Tray }
	local out = {}
	for _, set in hand.sets do
		for _, tray in set.trays do
			table.insert(out, tray)
		end
	end
	return out
end

-- the stack and the grip made again over the hand's trays
local function regrip(hand: Hand, who: any, ops: Ops)
	ops.unweld(hand.welds)
	if hand.grip ~= nil then
		ops.unweld({ hand.grip })
	end
	hand.welds, hand.grip, hand.restack = {}, nil, false
	local all = trays(hand)
	if #all == 0 then
		return
	end
	-- every tray where its weld will hold it before any weld is made or any tray parented: the bottom at the hand, then
	-- each one above at its rise on the one below (TrayCarry.stack), so every piece keeps its place on its board
	ops.placeHeld(who, all[1])
	hand.welds = TrayCarry.stack(all, ops)
	hand.grip = ops.grip(who, all)
	if hand.grip == nil then
		-- no weld holds them: unparented, so no tray is left in the body free to the physics
		ops.loose(all)
		local name = if type(who) == "table" and who.name ~= nil then who.name else who
		ops.warn(WARN.NoHand, MODULE .. tostring(name) .. " has no grip hand: its trays are carried unseen")
	end
end

-- whether the hand holds a set of ticket id (its own, or one the book has since filled again for another server)
local function holdsId(hand: Hand, id: number): boolean
	for _, set in hand.sets do
		if set.id == id then
			return true
		end
	end
	return false
end

-- the sets it carries now, taken where they are ready; a set another server holds is filled again for this one, once:
-- a hand that holds a set of the ticket takes no other, so two servers on one ticket never fill it again each step
local function take(hand: Hand, who: any, step: Step, sets: { [number]: Set }, ops: Ops): boolean
	local changed = false
	for _, ticket in step.tickets do
		if holdsId(hand, ticket.id) then
			continue
		end
		local set = TrayCarry.fill(sets, ticket, ops)
		if set.holder ~= nil and set.holder ~= who and not set.laid then
			sets[set.id] = nil
			set = TrayCarry.fill(sets, ticket, ops)
		end
		if set.holder == nil and TrayCarry.ready(set) then
			set.holder = who
			set.lift = step.lift
			table.insert(hand.sets, set)
			changed = true
		end
	end
	return changed
end

-- the sets whose tickets it no longer carries, and all at its post: a Lift's not set down back for the rack; a set down
-- one destroyed but kept in the book for its delivery (TrayCarry.finish reads laid and carried there); else destroyed
-- and out of the book
local function drop(hand: Hand, step: Step, sets: { [number]: Set }, ops: Ops): boolean
	local carrying: { [any]: boolean } = {}
	for _, ticket in step.tickets do
		carrying[ticket.id] = true
	end
	local changed = false
	for i = #hand.sets, 1, -1 do
		local set = hand.sets[i]
		if step.atPost or not carrying[set.id] then
			table.remove(hand.sets, i)
			set.holder = nil
			changed = true
			if set.lift and not step.atPost and not set.laid then
				ops.loose(set.trays)
			else
				destroySet(set, ops)
				if sets[set.id] == set and not set.laid then
					sets[set.id] = nil
				end
			end
		end
	end
	return changed
end

function TrayCarry.handStep(hand: Hand, who: any, step: Step, sets: { [number]: Set }, ops: Ops)
	local dropped = drop(hand, step, sets, ops)
	local taken = if step.atPost then false else take(hand, who, step, sets, ops)
	if dropped or taken or hand.restack then
		regrip(hand, who, ops)
	end
end

export type Receipt = { ticket: any, diner: Player }

function TrayCarry.setDown(hand: Hand, id: number, ops: Ops): (boolean?, Receipt?)
	for _, set in hand.sets do
		if set.id == id then
			if not set.laid then
				set.laid = true
				hand.restack = true
				local complete = not set.missing and #set.trays > 0
				for _, tray in set.trays do
					local laid, diner = ops.setDown(set.ticket, tray)
					if laid then
						set.carried = true
					end
					if not laid or diner == nil or diner ~= set.ticket.owner then
						complete = false
					end
				end
				if complete then
					return true, { ticket = set.ticket, diner = set.ticket.owner }
				end
			end
			return set.carried, nil
		end
	end
	return nil, nil
end

function TrayCarry.delivery(set: Set?): Delivery
	if set == nil or set.missing or not set.laid then
		return TrayCarry.DELIVERY.Plain
	end
	return if set.carried then TrayCarry.DELIVERY.Carried else TrayCarry.DELIVERY.None
end

function TrayCarry.finish(sets: { [number]: Set }, id: number, ops: Ops): Delivery
	local set = sets[id]
	sets[id] = nil
	if set ~= nil and not set.missing and not set.laid then
		ops.warn(
			WARN.NotLaid,
			MODULE .. ticketName(set.ticket) .. " was delivered without its trays set down; it is laid as before"
		)
		if set.holder == nil and set.rack == nil then
			destroySet(set, ops)
		end
	end
	return TrayCarry.delivery(set)
end

function TrayCarry.prune(sets: { [number]: Set }, alive: (id: number) -> boolean, ops: Ops)
	for id, set in sets do
		if set.holder == nil and set.rack == nil and not alive(id) then
			sets[id] = nil
			destroySet(set, ops)
		end
	end
end

function TrayCarry.clear(sets: { [number]: Set }, ops: Ops)
	for id, set in sets do
		sets[id] = nil
		destroySet(set, ops)
	end
end

-- a hand's sets let go and its welds and grip undone; a set the book no longer has (filled again for another server)
-- is destroyed here, the rest with the book
local function empty(hand: Hand, sets: { [number]: Set }, ops: Ops): number
	local held = #hand.sets
	for _, set in hand.sets do
		set.holder = nil
		if sets[set.id] ~= set then
			destroySet(set, ops)
		end
	end
	ops.unweld(hand.welds)
	if hand.grip ~= nil then
		ops.unweld({ hand.grip })
	end
	hand.sets, hand.welds, hand.grip, hand.restack = {}, {}, nil, false
	return held
end

function TrayCarry.reset(sets: { [number]: Set }, hands: { Hand }, release: (rack: Tray) -> boolean, ops: Ops): Reset
	local out: Reset = { sets = 0, held = 0, released = 0 }
	for _, hand in hands do
		out.held += empty(hand, sets, ops)
	end
	for id, set in sets do
		sets[id] = nil
		if set.rack ~= nil and release(set.rack) then
			out.released += 1
		end
		destroySet(set, ops)
		out.sets += 1
	end
	return out
end

function TrayCarry.top(m: Measure): number
	local top = m.half
	for _, t in m.tops do
		top = math.max(top, t)
	end
	return top
end

function TrayCarry.rise(top: number, gap: number, half: number, max: number): (number, boolean)
	local rise = top + gap + half
	if rise > max then
		return max, true
	end
	return rise, false
end

function TrayCarry.stack(all: { Tray }, ops: Ops): { Tray }
	local welds = {}
	for i = 2, #all do
		local lower, upper = ops.measure(all[i - 1]), ops.measure(all[i])
		if lower == nil or upper == nil then
			ops.warn(WARN.NoBoard, MODULE .. "a stacked tray has no board: that pair is not welded")
			continue
		end
		local rise, held = TrayCarry.rise(TrayCarry.top(lower), ops.gap, upper.half, ops.riseMax)
		if held then
			ops.warn(
				WARN.TallStack,
				MODULE .. "a stacked board measured over the most a board may rise; it is held at that height"
			)
		end
		ops.placeOn(all[i - 1], all[i], rise)
		table.insert(welds, ops.weld(all[i - 1], all[i], rise))
	end
	return welds
end

return table.freeze(TrayCarry)
