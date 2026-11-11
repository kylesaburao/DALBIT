--!strict
-- The front roles' jobs as rules (brief 61 item 44): the coat rail's book, the waiting guests' queue, the one-per-gap gate,
-- the keyed one-in-N pick, the ledge's newcomers and the front offers. Pure Luau on plain values, no game access; its only
-- require is WorkNames, so the offline tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/front.luau).
-- ModuleScript at ReplicatedStorage.DalbitWork.FrontRules.
--
--   FrontRules.allow(last, now, gap) -> boolean   a job of a kind that last happened at last (nil: never) may happen at now
--                                           when gap seconds have passed; a clock gone back allows nothing
--   FrontRules.oneIn(unit, n) -> boolean    a keyed draw unit in [0, 1) is the one in n; n below 1 is every one
--   FrontRules.newRail(slots) -> Rail       an empty rail of slots hooks
--   FrontRules.hang(rail, owner, wrap) -> Coat?   owner's coat on the first free hook, with the next ticket number (1 to
--                                           wrap, then again); nil when the rail is full or the owner's coat hangs already
--   FrontRules.lift(rail, ticket) -> Coat?  the coat of that ticket taken down; nil when none hangs
--   FrontRules.coatOf(rail, owner) -> Coat? the coat the owner left
--   FrontRules.hung(rail) -> { Coat }       the coats in hook order
--   FrontRules.full(rail) -> boolean
--   FrontRules.newQueue() -> Queue          waiting guests, oldest first
--   FrontRules.join(queue, id, now)         id waits since now (once)
--   FrontRules.first(queue) -> any?         the longest waiting
--   FrontRules.leave(queue, id) -> boolean  id waits no more; whether it was waiting
--   FrontRules.expired(queue, now, seconds) -> { any }  those waiting seconds or more, oldest first (not removed)
--   FrontRules.newcomers(known, present) -> { any }   the ids in present (an array) not in known, known now holding exactly
--                                           present: a guest stepping onto the ledge for the first time, again after leaving
--   FrontRules.offers(s) -> { Offer }       the front prompts: s = { verbs (the chip's, a set of WorkNames.Verb), ready (a set
--                                           of WorkNames.Offer names a guest is waiting for), at = each offer's place }
--                                           each { id, verb, at } for a ready verb the chip has, in a panel's order
-- Types: Rail, Coat, Queue, Offer, OfferState.
local WorkNames = require("./WorkNames")

local Offer = WorkNames.Offer

local FrontRules = {}

export type Coat = { slot: number, ticket: number, owner: any }
export type Rail = { slots: number, hooks: { [number]: Coat }, issued: number }
export type Queue = { ids: { any }, since: { [any]: number } }
export type Offer = { id: string, verb: string, at: any }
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

function FrontRules.oneIn(unit: number, n: number): boolean
	return n <= 1 or unit < 1 / n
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
			local coat: Coat = { slot = slot, ticket = (rail.issued - 1) % wrap + 1, owner = owner }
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
