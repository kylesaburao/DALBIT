--!strict
-- The food loop's shared references (phase 6b1; docs/detail-notes/6b/interfaces.md, "FoodBus"): one ModuleScript the
-- house (DalbitNpcs.Life) and the food runtime (ServerScriptService.DalbitFood.Food) both require, so neither requires
-- the other. Each side fills its own fields at start; a field still nil means that side is not running, and every
-- caller checks for it.
--
-- Life fills:
--   FoodBus.kitchen                 -- its Kitchen (studio/npc/Kitchen.luau), on its service queue; replaced with the queue
--                                   -- on a new Building. Kitchen time is Life's clock, os.clock()
--   FoodBus.order(spec)             -- a player's order: spec { owner (the Player), key (the grill key or the TabletPlace
--                                   -- Key), seat (optional), destination (tablet only), items ({ [kitchen class] = n }), payload, place (the
--                                   -- tablet's Place, a Kit.Food.Menu.Places key; nil reads as the kitchen's route) };
--                                   -- Life adds the table's service area and floor and prints the tickets (Kitchen.order,
--                                   -- isPlayer): at a place with a bar, what the bar makes goes in its lane
--                                   -- (Kitchen.lane) while a bartender covers it, else everything is the kitchen's.
--                                   -- Returns them, or nil when a ticket would have nobody to carry it (no server
--                                   -- covers the seat's table, and the bar does not make it all)
--   FoodBus.bill(seat?, destination?)              -- a player's CHECK: a server brings the check to that seat's table (a Bill job at
--                                   -- Kit.Npc.Priority.Bill, above every other job), the table an order from the seat
--                                   -- gets (FoodBus.placeOf's place: a seat in no seat group is a one-seat table whose
--                                   -- area is its place). Posted in that area where a server covers it; on a ride-along
--                                   -- floor with nobody there, in Kit.Food.Kitchen.RideZone with the floor to ride to,
--                                   -- so a main-floor server rides up with it. False where nobody can bring it
--   FoodBus.move(ticket, classes?, key, seat?, place, destination?) -- a player's open ticket going to another table (brief 22 item
--                                   -- 38): classes ({ [kitchen class] = n }) split off it first (Kitchen.split; nil
--                                   -- moves it whole), then re-keyed to key and seat with the area and floor an order
--                                   -- there gets (Kitchen.rekey), its Carry walking there (a server already walking it
--                                   -- turns); returns the moved ticket, or nil when it stays
--   FoodBus.postJob(kind, key, spotId?, opts?) -- a table's own job (contract C6; a Service.KIND table kind: WipeSpill,
--                                   -- SwapGrate, ReplaceWater, EmptyScrap, ClearPot, ClearOpenTable, GrillFor) at the table with
--                                   -- that key (a grill key or a TabletPlace Key) and spot (a C1 spot id; nil: the whole
--                                   -- table). Returns the job's id (Service's job.id, a number), or nil when nobody
--                                   -- covers that table's area (the food side warns). One open job per (kind, key,
--                                   -- spotId): a repost replaces one not yet taken, and returns the id of one a taker
--                                   -- is already on. opts.priority (default Kit.Npc.Priority.Party). LifeJobs fills it
--   FoodBus.dropJob(kind, key, spotId?) -- a table job taken off the queue (a cancelled REQUEST GRILL): the same (kind, key, spotId)
--                                   -- postJob took; its taker, if any, turns back and no JobDone fires. LifeJobs fills it
--   FoodBus.groupFor(key)           -- the seat group (SeatGroups' Group) a table key names, or nil: the tables an NPC
--                                   -- party orders at with no grill and no tablet place (Food.foodSpec's g.key, a holder's
--                                   -- full name, "#<k>" after it for one of several tables carved from it). Nil until Life
--                                   -- fills it; the food side then resolves the holder by the key's path (FoodTray)
-- and fires:
--   FoodBus.JobDone                 -- (BindableEvent) a table job's taker finished it (an NPC or a clocked-in player):
--                                   -- { kind, key, spot, id }, spot the spotId or nil, id the number postJob returned
--                                   -- (one id type end to end: the food side keys its jobs by it unconverted)
--   FoodBus.Delivered               -- (BindableEvent) each tray Kitchen.update delivers: { owner, key, ticket, batch,
--                                   -- isPlayer, items, payload, born, lift, lane, place, seat, times, complete,
--                                   -- carried }; owner is the Player for a player's tray and nil for a party's (a party
--                                   -- record does not cross the event); lane is Kit.Food.Kitchen.Zone or a bar's
--                                   -- "Bar:<Place>"; seat the order's Seat, if seated. carried is true when a
--                                   -- server carried the ticket on its trays (trayFor at the pickup, setDown at the
--                                   -- table) and some setDown returned true: the food side lays nothing more. When
--                                   -- none returned true Life fires nothing for that ticket; a ticket with no trays
--                                   -- (trayFor not filled, nil or empty, warned) fires with carried nil and is laid as
--                                   -- before (Life's TrayCarry)
--   Delivered also carries bar, barToken and destination. A bar tray fires only after commitBar succeeds.
--   setBars(ops?) registers synchronous reserve(ticket), trim(remaining ticket), cancel(token), commit(tray)
--   and reset() callbacks. cancel returns true only when it released a pending reservation.
--   The food runtime supplies destinationFor(key, seat?), current(destination) and surface(id) from Tables.
-- The food runtime fills (the grills' state and models are its own):
--   FoodBus.visit(key)              -- an NPC server's finished GrillFor job at that grill (TABLESIDE GRILL): FoodGrill.visit grills,
--                                   -- then takes the done pieces onto the diners' plates; the pieces taken. Life calls it just before
--                                   -- JobDone fires, only when the taker is an NPC server (a player's visit is the player's own acts)
--   FoodBus.grillSeam               -- the grill's side of a staff player's GRILL FOR GUESTS visit (DalbitTableside.Tableside reads it at
--                                   -- each call; nil until the food runtime fills it): now() (the grill's clock), load(key) (pieces on
--                                   -- the grill, MeatPlates), pieces(key) (the grill's records), hasDiner(key), plated(key) (a diner's
--                                   -- plate to take onto), requested(key) (a diner's REQUEST GRILL is open), ensureJob(key) (the GrillFor
--                                   -- job is open at the table, posted at player priority when it is not), reach(character, key)
--                                   -- (Tables.staffReach), take(key, id) (a
--                                   -- done piece onto a diner's plate, the requester's first, credited as the Grill remote's take is),
--                                   -- onCleared(fn) -> unsubscribe (fn(key) when a sitting ends)
--   FoodBus.grillStaff              -- (optional) true while some player on shift could take a GrillFor (DalbitTableside.Tableside fills it
--                                   -- from DalbitWork's TablesideHooks; nil is false). Life's servers pass over a GrillFor job younger than
--                                   -- FoodBus.grillCoverSeconds while it is true, so the player's visit comes first
--   FoodBus.grillCoverSeconds       -- (optional) seconds an open GrillFor waits for a player before the servers answer it (DalbitWork's
--                                   -- WorkConfig.CoverSeconds, which Tableside fills: DalbitNpcs does not require DalbitWork); nil: no wait
--   FoodBus.keyOf(seat)             -- the grill key a Seat belongs to, or nil (grills only)
--   FoodBus.placeOf(seat)           -- the key and menu place of a Seat's table: a grill's key and its tablet's Place, or
--                                   -- a TabletPlace's Key and Place; nil, nil elsewhere (Life's NPC parties order by it)
--   FoodBus.hasFood(key)            -- whether delivered food stands on that grill's table
--   FoodBus.npcGrill(key, rng)      -- an NPC party's grilling step at its table: places a piece now and then from a raw
--                                   -- meat plate, runs Grill.npcStep and applies it (a take goes on a seated diner's
--                                   -- plate); returns the actions taken ({ kind = "place" | "take" | "burn" })
--   FoodBus.npcBite(character, seat, kind) -- (DalbitFood fills it at start; nil: the food runtime is not running) an NPC diner's
--                                   -- bite or sip at its seat, as the animation starts: character (Model), seat (Seat), kind
--                                   -- (BiteKind, FoodBus.BiteKinds.Bite "bite" | .Sip "sip"). The food side takes the nearest
--                                   -- unfinished dish (bite) or glass (sip) within reach of the seat down the stages a
--                                   -- player's bite does; true if something was eaten, false if nothing is in reach
--                                   -- (LifeBites ends the eat as NoFood)
--   FoodBus.trayFor(ticket)         -- the visible tray (interfaces.md C6): ticket is Kitchen's ticket record (its id,
--                                   -- key, owner, items and payload are read); returns { Model }, one or two
--                                   -- unparented walnut trays (the food side decides the split) with PrimaryPart Board,
--                                   -- every part welded to it, unanchored and massless, carrying the order's own pieces,
--                                   -- each tagged with the spot kind it lands on (DalbitFood.FoodTray)
--   FoodBus.trayForJob(kind, key, spotId?) -- a table job's tray (C6; SwapGrate and ReplaceWater have no ticket):
--                                   -- { Model }, one tray as trayFor's carrying the clean grate (SwapGrate, tagged for
--                                   -- the Grill spot) or the full steel water bottle (ReplaceWater, for the Bottle
--                                   -- spot); {} and a warning for a kind that carries nothing (DalbitFood.FoodTray)
--   FoodBus.setDown(ticket, tray) -> boolean, Player? (seated diner on a real lay)
--                                   -- at TraySetDown (Kit.Npc.StaffAct.Carry, as the server's act ends), once per tray
--                                   -- (the ticket's id and key are read): its pieces
--                                   -- laid at the ticket's table (the delivery's entries and marks) and gone from the
--                                   -- tray; true. False, warned, when the table is
--                                   -- gone (the tray keeps its pieces) or the tray is not one trayFor filled.
--                                   -- For a trayForJob tray, setDown(job, tray) takes the job record in place of the
--                                   -- ticket (JobDone's { kind, key, spot, id }; Service's job, which carries only its
--                                   -- kind, is matched by kind): the load leaves the tray and the table is unchanged
--                                   -- (the job's end is JobDone's); true. False, warned, when the record is another
--                                   -- job's or the table is gone
--   FoodBus.help(key)               -- a passing staff's Grill.helpStep at that grill, applied; the action, or nil
--   FoodBus.sendGift(from, key, itemKey, payload) -- a gift's ticket for a table with a seated party (NPC parties
--                                   -- count): true, or false and a reason
--   FoodBus.collectEmpty(npc, vessel) -- a server collecting an empty glass or cup (brief 37 answers 29 and 81): vessel a
--                                   -- TableItems entry (a Configuration) tagged Kit.Food.Tools.EmptyTag at the table or
--                                   -- place its Kit.Food.Tools.SpotKeyAttribute names, npc the server's Model; true when
--                                   -- it was removed and its spot freed, false when it is gone or already taken
--                                   -- (skipped). Nil until the food side fills it; Life's servers then skip tidying
-- Gifts (6c's, builder5): FoodBus.setGiftRule(fn) sets the rule fn(fromPlayer, toTableKey, itemKey) -> ok, reason?;
-- FoodBus.gift(fromPlayer, toTableKey, itemKey) is refused ("NoRule") with no rule and when the rule says no, else it
-- sends a normal ticket for that table at player priority with the payload FoodBus.giftPayload gives ({ giftFrom
-- (UserId), giftName (DisplayName), basket { [itemKey] = 1 } }); true, or false and the reason. The food runtime marks
-- the delivered models GiftFrom and GiftName and fires ServerStorage.DalbitFood.GiftDelivered (fromUserId, toTableKey,
-- itemKey, recipients: the Players seated there).
-- Routes (6b2's, builder4): FoodBus.setRoute(where, fn) gives a place staff walk on, where a floor (a Kit.Lifts floor
-- key) or a staff site (a StaffSites key, such as Kit.Npc.ParkSite, the park's, which Bars routes), a route fn(npc,
-- from: Vector3, to: Vector3) -> { Vector3 }?, hops? : the waypoints a server goes by from from to to there, in order,
-- as bare feet-height Vector3s (Life makes them the walker's waypoints; followed instead of a planned path; to itself
-- is the walk's goal), or nil for the normal pathfinding; hops, a set { [index] = true } of the waypoints reached by a
-- scripted step (not on the navmesh: a stepping stone), the server set onto each after a stroll's time (Life's
-- Food.followRoute), the others walked. fn nil clears it. On a floor or staff site with a route, a server's walks there
-- (to a table, its pickup and its post, and back to the service lift's landing) ask it first (Life).
-- FoodBus.route(where, npc, from, to) is that ask, where the floor or staff site the server stands on
-- (LifeGeo.floorAt): fn's waypoints and hops (a table, else nil), or nil (no where, no route, nil, an empty list or an
-- error, warned)
-- Mirror of studio/npc/FoodBus.luau in the project folder.
export type GrillSeam = {
	now: () -> number,
	load: (key: string) -> (number, number),
	pieces: (key: string) -> { any },
	hasDiner: (key: string) -> boolean,
	plated: (key: string) -> boolean,
	requested: (key: string) -> boolean,
	ensureJob: (key: string) -> boolean,
	reach: (character: Instance, key: string) -> boolean,
	take: (key: string, id: number) -> any?,
	onCleared: (fn: (key: string) -> ()) -> () -> (),
}

-- What an NPC diner's act takes down: a bite from a dish or a sip from a glass.
export type BiteKind = "bite" | "sip"

local FoodBus = {}

FoodBus.BiteKinds = { Bite = "bite" :: BiteKind, Sip = "sip" :: BiteKind }

FoodBus.giftRule = nil :: ((from: any, key: string, itemKey: string) -> (boolean, string?))?
FoodBus.sendGift = nil :: ((from: any, key: string, itemKey: string, payload: any) -> (boolean, string?))?

FoodBus.routes = {} :: { [string]: (npc: any, from: Vector3, to: Vector3) -> { Vector3 }? }

function FoodBus.setRoute(where: string, fn)
	FoodBus.routes[where] = fn
end

function FoodBus.route(where: string?, npc: any, from: Vector3, to: Vector3): ({ Vector3 }?, { [number]: boolean }?)
	local fn: any = if where ~= nil then FoodBus.routes[where] else nil
	if fn == nil then
		return nil, nil
	end
	local ok, points, hops = pcall(fn, npc, from, to)
	if not ok then
		local say: any = warn or print -- offline (the tests) there is no warn
		say("FoodBus: the route on " .. tostring(where) .. ": " .. tostring(points))
		return nil, nil
	end
	if type(points) ~= "table" or #points == 0 then
		return nil, nil
	end
	return points, if type(hops) == "table" then hops else nil
end

function FoodBus.setGiftRule(fn)
	FoodBus.giftRule = fn
end

function FoodBus.giftPayload(from, itemKey: string)
	return { giftFrom = from.UserId, giftName = from.DisplayName, basket = { [itemKey] = 1 } }
end

function FoodBus.gift(from, key: string, itemKey: string): (boolean, string?)
	local rule = FoodBus.giftRule
	if not rule then
		return false, "NoRule"
	end
	local ok, why = rule(from, key, itemKey)
	if not ok then
		return false, why or "Refused"
	end
	if not FoodBus.sendGift then
		return false, "NotRunning"
	end
	return FoodBus.sendGift(from, key, itemKey, FoodBus.giftPayload(from, itemKey))
end

export type Destination = {
	key: string,
	surface: string,
	anchor: Attachment,
	place: string,
	class: string,
	pivot: CFrame,
	size: Vector3,
	seat: Seat?,
	tablet: boolean,
}
export type Bars = {
	reserve: (ticket: any) -> number?,
	trim: (ticket: any) -> (),
	cancel: (token: number) -> boolean,
	commit: (tray: any) -> (boolean, boolean?),
	reset: () -> (),
}

FoodBus.destinationFor = nil :: ((key: string, seat: Seat?) -> Destination?)?
FoodBus.current = nil :: ((destination: Destination) -> boolean)?
FoodBus.surface = nil :: ((id: string) -> Destination?)?
FoodBus.move = nil :: ((
	ticket: any,
	classes: { [string]: number }?,
	key: string,
	seat: Seat?,
	place: string?,
	destination: Destination?
) -> any)?
FoodBus.bill = nil :: ((seat: Seat?, destination: Destination?) -> boolean)?
FoodBus.reserveBar = nil :: ((ticket: any) -> number?)?
FoodBus.cancelBar = nil :: ((token: number) -> boolean)?
FoodBus.trimBar = nil :: ((ticket: any) -> ())?
FoodBus.commitBar = nil :: ((tray: any) -> (boolean, boolean?))?
FoodBus.resetBars = nil :: (() -> ())?

function FoodBus.setBars(ops: Bars?)
	local reset = FoodBus.resetBars
	if reset ~= nil then
		reset()
	end
	FoodBus.reserveBar = if ops ~= nil then ops.reserve else nil
	FoodBus.cancelBar = if ops ~= nil then ops.cancel else nil
	FoodBus.trimBar = if ops ~= nil then ops.trim else nil
	FoodBus.commitBar = if ops ~= nil then ops.commit else nil
	FoodBus.resetBars = if ops ~= nil then ops.reset else nil
end

-- The kitchen may already have retired this ticket. A repeated completion is neither a lay nor a new loss.
function FoodBus.finishBar(tray: any, canLay: boolean): (boolean, boolean)
	local token, cancel = tray.barToken, tray.cancelBar
	if token == nil or cancel == nil then
		return false, false
	end
	local commit, current = FoodBus.commitBar, FoodBus.current
	if canLay and commit ~= nil and current ~= nil and tray.destination ~= nil and current(tray.destination) then
		local ok, laid, lost = pcall(commit, tray)
		if ok then
			return laid, lost == true or (not laid and cancel(token))
		end
		local say: (string) -> () = warn or print
		say("FoodBus: bar delivery failed: " .. tostring(laid))
	end
	return false, cancel(token)
end

FoodBus.kitchen = nil :: any
-- FoodHooks tells a player when the house loses a required worker after accepting their ticket.
FoodBus.cancelled = nil :: ((player: Player) -> ())?
FoodBus.order = nil :: ((spec: any) -> { any }?)?
FoodBus.keyOf = nil :: ((seat: any) -> string?)?
FoodBus.placeOf = nil :: ((seat: any) -> (string?, string?))?
FoodBus.hasFood = nil :: ((key: string) -> boolean)?
FoodBus.npcGrill = nil :: ((key: string, rng: any) -> { any })?
FoodBus.npcBite = nil :: ((character: Model, seat: Seat, kind: BiteKind) -> boolean)?
FoodBus.help = nil :: ((key: string) -> any?)?
FoodBus.grillSeam = nil :: GrillSeam?
FoodBus.grillStaff = nil :: (() -> boolean)?
FoodBus.grillCoverSeconds = nil :: number?
FoodBus.visit = nil :: ((key: string) -> number)?
FoodBus.dropJob = nil :: ((kind: string, key: string, spotId: string?) -> ())?
FoodBus.postJob = nil :: ((kind: string, key: string, spotId: string?, opts: { priority: number? }?) -> number?)?
FoodBus.trayFor = nil :: ((ticket: any) -> { any })?
FoodBus.trayForJob = nil :: ((kind: string, key: string, spotId: string?) -> { any })?
FoodBus.setDown = nil :: ((ticket: any, tray: any) -> (boolean, Player?))?
FoodBus.collectEmpty = nil :: ((npc: Model, vessel: Configuration) -> boolean)?

-- a seat group as FoodBus.groupFor gives it: the part of SeatGroups' Group the food side reads
export type Group = { key: string, seats: { Seat }, centre: Vector3 }
FoodBus.groupFor = nil :: ((key: string) -> Group?)?

-- the events' names (each BindableEvent's Name)
FoodBus.EVENT = table.freeze({ Delivered = "Delivered", JobDone = "JobDone" })

-- a BindableEvent where the game has one; offline (the tests) a stand-in with Fire and Event:Connect
local function event(name: string): any
	if Instance then
		local e = Instance.new("BindableEvent")
		e.Name = name
		return e
	end
	local handlers: { (...any) -> () } = {}
	return {
		Fire = function(_, ...)
			for _, h in handlers do
				h(...)
			end
		end,
		Event = {
			Connect = function(_, h)
				table.insert(handlers, h)
			end,
		},
	}
end

FoodBus.Delivered = event(FoodBus.EVENT.Delivered)
FoodBus.JobDone = event(FoodBus.EVENT.JobDone)

return FoodBus
