--!strict
-- The front roles' jobs as rules (brief 61 item 44): the coat rail's book, the waiting guests' queue, the one-per-gap gate,
-- the keyed one-in-N pick, the ledge's newcomers and the front offers. Pure Luau on plain values, no game access; its only
-- requires are WorkNames and JobRules, so the offline tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/front.luau).
-- ModuleScript at ReplicatedStorage.DalbitWork.FrontRules.
--
--   FrontRules.allow(last, now, gap) -> boolean   a job of a kind that last happened at last (nil: never) may happen at now
--                                           when gap seconds have passed; a clock gone back allows nothing
--   FrontRules.oneIn(unit, n) -> boolean    a keyed draw unit in [0, 1) is the one in n; n below 1 is every one
--   FrontRules.unit(n) -> number           the n-th value of a fixed low-discrepancy sequence in [0, 1): a keyed draw that takes
--                                           nothing from any Random, so the same night draws the same
--   FrontRules.pick(list, n) -> string?     the n-th order's drink: the list in turn, so orders spread over it
--   FrontRules.drinks(items, place, class, skip) -> { string }  the keys of items (MenuData's: key, class, places) of class
--                                           served at place, but those in skip, sorted
--   FrontRules.rectOf(plan, name) -> { number }?  the plan's rect of that name { x0, y0, x1, y1 }; nil when it is none
--   FrontRules.numberOf(plan, name) -> number?   the plan's number of that name; nil when it is none
--   FrontRules.onLedge(rect, x, y, z, floorZ, ceilingZ) -> boolean  inside the ledge rectangle on the lower floor
--   FrontRules.newRail(slots) -> Rail       an empty rail of slots hooks
--   FrontRules.hang(rail, owner, wrap) -> Coat?   owner's coat on the first free hook, with the next ticket number (1 to
--                                           wrap, then again); nil when the rail is full or the owner's coat hangs already
--   FrontRules.lift(rail, ticket) -> Coat?  the coat of that ticket taken down; nil when none hangs
--   FrontRules.coatOf(rail, owner) -> Coat? the coat the owner left
--   FrontRules.oldestCoat(rail, accept) -> Coat?  the oldest hung coat (the lowest seq) whose owner accept(owner) takes; nil when none
--   FrontRules.rekey(rail, ticket, owner) -> Coat?  the coat of that ticket given to owner, ticket and hook kept; nil when none
--                                           hangs or owner's coat hangs already
--   FrontRules.hung(rail) -> { Coat }       the coats in hook order
--   FrontRules.full(rail) -> boolean
--   FrontRules.newQueue() -> Queue          waiting guests, oldest first
--   FrontRules.join(queue, id, now)         id waits since now (once)
--   FrontRules.first(queue) -> any?         the longest waiting
--   FrontRules.serve(queue, id, now, deadline) -> boolean   remove the order, credit only a waiting guest before expiry
--   FrontRules.leave(queue, id) -> boolean  id waits no more; whether it was waiting
--   FrontRules.expired(queue, now, seconds) -> { any }  those waiting seconds or more, oldest first (not removed)
--   FrontRules.newcomers(known, present) -> { any }   the ids in present (an array) not in known, known now holding exactly
--                                           present: a guest stepping onto the ledge for the first time, again after leaving
--   FrontRules.boothFits(seats, size) -> boolean  a VIP booth (seats: { occupied, disabled, claimed, held }) takes a party of size:
--                                           enough seats, none occupied or disabled, none claimed by anyone but the booth's own hold
--   FrontRules.boothPick(booths, size) -> string?  the key of the first booth { key, seats } by key that takes it
--   FrontRules.offers(s) -> { Offer }       the front prompts: s = { verbs (the chip's, a set of WorkNames.Verb), ready (a set
--                                           of WorkNames.Offer names a guest is waiting for), at = each offer's place }
--                                           each { id, verb, at } for a ready verb the chip has, in a panel's order
--   FrontRules.fronts(verbs) -> boolean     the chip (verbs: a set of WorkNames.Verb) has a front prompt, so it works at a
--                                           post stand; a chip with none (a DJ's DECKS) needs no stand
--   FrontRules.newFloor() -> Floor         the guest floor's book: per worked post, when a guest last came or the post opened
--   FrontRules.floorSync(floor, worked, now)  worked (a set of post names) are the posts with a player on them now: a newly
--                                           worked post starts its window at now, an unworked one is forgotten
--   FrontRules.floorJob(floor, post, now)   a guest came to post (a natural job or the floor's own): its window starts again;
--                                           nothing for an unworked post
--   FrontRules.floorDue(floor, now, window) -> { string }  the worked posts that saw no guest for window seconds, sorted; a
--                                           clock gone back makes none due
-- Types: Floor, Rail, Coat, Queue, Offer (JobRules.Offer), Item (a MenuData item's key, class and places), SeatView, Booth, OfferState.
local JobRules = require("./JobRules")
local WorkNames = require("./WorkNames")

local Offer = WorkNames.Offer

local FrontRules = {}

local GOLDEN = 0.6180339887498949 -- the conjugate of the golden ratio: n * GOLDEN mod 1 spreads evenly whatever n counts to

export type Coat = { slot: number, ticket: number, owner: any, seq: number } -- seq: the order hung in, never wrapped
export type Floor = { since: { [string]: number } }
export type Rail = { slots: number, hooks: { [number]: Coat }, issued: number }
export type Queue = { ids: { any }, since: { [any]: number } }
export type Offer = JobRules.Offer
export type Item = { key: string, class: string, places: { string } }
export type SeatView = { occupied: boolean, disabled: boolean, claimed: boolean, held: boolean }
export type Booth = { key: string, seats: { SeatView } }
export type OfferState = {
	verbs: { [string]: boolean },
	ready: { [string]: boolean },
	at: { [string]: any },
}

-- the front offers in the order a panel lists them
local ORDER: { string } = {
	Offer.TakeCoat,
	Offer.ReturnCoat,
	Offer.WaveIn,
	Offer.HoldBack,
	Offer.Welcome,
	Offer.SeatVip,
	Offer.PourTower,
}

function FrontRules.allow(last: number?, now: number, gap: number): boolean
	return last == nil or (now >= last and now - last >= gap)
end

function FrontRules.newFloor(): Floor
	return { since = {} }
end

function FrontRules.floorSync(floor: Floor, worked: { [string]: boolean }, now: number)
	for post in floor.since do
		if worked[post] ~= true then
			floor.since[post] = nil
		end
	end
	for post, on in worked do
		if on and floor.since[post] == nil then
			floor.since[post] = now
		end
	end
end

function FrontRules.floorJob(floor: Floor, post: string, now: number)
	if floor.since[post] ~= nil then
		floor.since[post] = now
	end
end

function FrontRules.floorDue(floor: Floor, now: number, window: number): { string }
	local out: { string } = {}
	for post, since in floor.since do
		if now >= since and now - since >= window then
			table.insert(out, post)
		end
	end
	table.sort(out)
	return out
end

function FrontRules.oneIn(unit: number, n: number): boolean
	return n <= 1 or unit < 1 / n
end

function FrontRules.unit(n: number): number
	return (n * GOLDEN) % 1
end

function FrontRules.pick(list: { string }, n: number): string?
	return list[(n - 1) % #list + 1]
end

function FrontRules.drinks(items: { Item }, place: string, class: string, skip: { string }): { string }
	local out: { string } = {}
	for _, item in items do
		if item.class == class and table.find(item.places, place) ~= nil and table.find(skip, item.key) == nil then
			table.insert(out, item.key)
		end
	end
	table.sort(out)
	return out
end

function FrontRules.rectOf(plan: { [string]: unknown }, name: string): { number }?
	local r = plan[name]
	if type(r) ~= "table" then
		return nil
	end
	local rect = r :: { unknown }
	local x0, y0, x1, y1 = rect[1], rect[2], rect[3], rect[4]
	if type(x0) == "number" and type(y0) == "number" and type(x1) == "number" and type(y1) == "number" then
		return { x0, y0, x1, y1 }
	end
	return nil
end

function FrontRules.numberOf(plan: { [string]: unknown }, name: string): number?
	local n = plan[name]
	return if type(n) == "number" then n else nil
end

function FrontRules.onLedge(
	rect: { number },
	x: number,
	y: number,
	z: number,
	floorZ: number,
	ceilingZ: number
): boolean
	return z >= floorZ and z < ceilingZ and x >= rect[1] and x <= rect[3] and y >= rect[2] and y <= rect[4]
end

function FrontRules.newRail(slots: number): Rail
	return { slots = slots, hooks = {}, issued = 0 }
end

function FrontRules.coatOf(rail: Rail, owner: any): Coat?
	for _, coat in rail.hooks do
		if coat.owner == owner then
			return coat
		end
	end
	return nil
end

function FrontRules.hang(rail: Rail, owner: any, wrap: number): Coat?
	if FrontRules.coatOf(rail, owner) ~= nil then
		return nil
	end
	for slot = 1, rail.slots do
		if rail.hooks[slot] == nil then
			rail.issued += 1
			local coat: Coat = { slot = slot, ticket = (rail.issued - 1) % wrap + 1, owner = owner, seq = rail.issued }
			rail.hooks[slot] = coat
			return coat
		end
	end
	return nil
end

function FrontRules.lift(rail: Rail, ticket: number): Coat?
	for slot, coat in rail.hooks do
		if coat.ticket == ticket then
			rail.hooks[slot] = nil
			return coat
		end
	end
	return nil
end

function FrontRules.oldestCoat(rail: Rail, accept: (owner: any) -> boolean): Coat?
	local oldest: Coat? = nil
	for _, coat in rail.hooks do
		if accept(coat.owner) and (oldest == nil or coat.seq < oldest.seq) then
			oldest = coat
		end
	end
	return oldest
end

function FrontRules.rekey(rail: Rail, ticket: number, owner: any): Coat?
	if FrontRules.coatOf(rail, owner) ~= nil then
		return nil
	end
	for _, coat in rail.hooks do
		if coat.ticket == ticket then
			coat.owner = owner
			return coat
		end
	end
	return nil
end

function FrontRules.hung(rail: Rail): { Coat }
	local out: { Coat } = {}
	for slot = 1, rail.slots do
		local coat = rail.hooks[slot]
		if coat ~= nil then
			table.insert(out, coat)
		end
	end
	return out
end

function FrontRules.full(rail: Rail): boolean
	return #FrontRules.hung(rail) >= rail.slots
end

function FrontRules.newQueue(): Queue
	return { ids = {}, since = {} }
end

function FrontRules.join(queue: Queue, id: any, now: number)
	if queue.since[id] == nil then
		queue.since[id] = now
		table.insert(queue.ids, id)
	end
end

function FrontRules.first(queue: Queue): any?
	return queue.ids[1]
end

function FrontRules.leave(queue: Queue, id: any): boolean
	local i = table.find(queue.ids, id)
	if i == nil then
		return false
	end
	table.remove(queue.ids, i)
	queue.since[id] = nil
	return true
end

function FrontRules.serve(queue: Queue, id: any, now: number, deadline: number): boolean
	return FrontRules.leave(queue, id) and now < deadline
end

function FrontRules.expired(queue: Queue, now: number, seconds: number): { any }
	local out = {}
	for _, id in queue.ids do
		if now - queue.since[id] >= seconds then
			table.insert(out, id)
		end
	end
	return out
end

function FrontRules.newcomers(known: { [any]: boolean }, present: { any }): { any }
	local here: { [any]: boolean } = {}
	local out = {}
	for _, id in present do
		here[id] = true
		if known[id] ~= true then
			table.insert(out, id)
		end
	end
	for id in known do
		if here[id] ~= true then
			known[id] = nil
		end
	end
	for id in here do
		known[id] = true
	end
	return out
end

-- whether a VIP booth takes a party of size now: seats for them, and each seat unoccupied, enabled and either unclaimed or held
-- only by the booth's own VIP hold (held: VipBooths' attribute). A seat anyone else holds or sits on is never given away
function FrontRules.boothFits(seats: { SeatView }, size: number): boolean
	if size < 1 or #seats < size then
		return false
	end
	for _, seat in seats do
		if seat.occupied or seat.disabled or (seat.claimed and not seat.held) then
			return false
		end
	end
	return true
end

-- the key of the first booth (by key) that takes a party of size; nil when none does
function FrontRules.boothPick(booths: { Booth }, size: number): string?
	local sorted = table.clone(booths)
	table.sort(sorted, function(a: Booth, b: Booth): boolean
		return a.key < b.key
	end)
	for _, booth in sorted do
		if FrontRules.boothFits(booth.seats, size) then
			return booth.key
		end
	end
	return nil
end

function FrontRules.fronts(verbs: { [string]: boolean }): boolean
	for _, offer in ORDER do
		if verbs[offer] == true then
			return true
		end
	end
	return false
end

function FrontRules.offers(s: OfferState): { Offer }
	local out: { Offer } = {}
	for _, offer in ORDER do
		local at = s.at[offer]
		if s.verbs[offer] == true and s.ready[offer] == true and at ~= nil then
			table.insert(out, { id = offer, verb = offer, at = at })
		end
	end
	return out
end

return FrontRules
