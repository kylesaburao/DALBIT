--!strict
-- The customer party's state machine (phase 6a). Pure Luau: no Roblox API, no waiting. The runtime (DalbitNpcs'
-- Life script) does the walking, sitting and animating, and reports what happened as events; the machine decides
-- what the party does next. Time is passed in (now, seconds) and randomness through rng (Random's NextNumber and
-- NextInteger), so the offline tests drive it exactly.
--
-- A party (a drawn one 1 to cfg.PartyMax guests, the user's round 1; a given one its own size) follows an itinerary
-- of venues, e.g. { "Hwa", "Umbra" }: the evening runs Fire, Shadow, Darkness (docs/BRAND.md). Per venue cfg.Venues[name] is its profile:
--   host    greet at the host desk on arrival (the host bows; the user's round 1: greet only, no escort)
--   order   a server takes the order, brings the food and the bill
--   stay    { min, max } seconds at the seats (or in the club)
--   club    ECLIPSE: the guests dance and sit one by one, with the club's dancers, rather than at one table
--
-- States, in order (a leg is one venue of the itinerary):
--   Arrive   out of the lift into its floor's lobby                   Arrived -> Greet or Seek; Failed -> Gone
--   Greet    at the host desk, waiting for the host's bow             Greeted, or GreetWait -> Seek
--   Seek     the runtime looks for seats in the leg's venue           Found -> ToSeats; NoSeats -> next leg or Leave
--   ToSeats  walking to them                                          Arrived -> Order or Stay; Failed -> Seek, after
--                                                                     SeekTries -> next leg or Leave; Taken (its table
--                                                                     was taken on the way, brief 29 answer 7) -> Seek,
--                                                                     no try spent: it picks again, and moves on only
--                                                                     when no table is free (NoSeats)
--   Order    seated, a server is called                               OrderTaken, or OrderWait -> Wait
--   Wait     the order is in the kitchen (Kitchen's tickets)          Served, or FoodWait -> Stay
--   Stay     eating (HWA), drinking (UMBRA) or in the club            the stay ends -> Pay or next leg
--   Pay      the bill is called                                       Billed, or PayWait -> next leg or Leave
--   Leave    walking back to the lift                                 Arrived or Failed -> Gone
--   Gone     the runtime removes the party
-- Entering Wait, by the event or by the timer, is when the party's order goes to the kitchen. Served is the last
-- tray of that order reaching the table; FoodWait only stands in for a kitchen that never delivers.
-- Leave (the event) from Arrive to Pay asks the party to go early (the population controller, to give tables back
-- to players): a seated party that orders cuts its meal short and pays first; nobody vanishes in view. An early
-- party skips the rest of its itinerary.
--
--   Machine.new(id, size, itinerary, now, cfg, max) -- a party record in Arrive; size 1 to max, max cfg.PartyMax
--                                               -- unless given (a party whose people are given, not drawn: a
--                                               -- celebrity visit's, or its fans', counts its own size)
--   Machine.handle(party, event, now, cfg, rng) -- applies an event (see EVENT); true when the state changed
--   Machine.STATE, Machine.EVENT                -- the states' and events' names; STATES and EVENTS list them in order
--   Machine.abandon(party, now)                 -- a party with no guests left: to Leave at once, no Pay; true when it moved
--   Machine.tick(party, now, cfg, rng)          -- applies a timer that ran out; true when the state changed
--   Machine.venue(party)                        -- the leg's venue name
--   Machine.seated(party)                       -- true in Order, Wait, Stay and Pay
--   Machine.pick(weights, rng)                  -- a key of { [key] = weight } at random by weight
--   Machine.activity(party, cfg, rng)           -- a seated guest's next { anim, duration } for the party's state
-- Mirror of studio/npc/Machine.luau in the project folder.
local Machine = {}

export type Venue = { host: boolean, order: boolean, stay: { number }, club: boolean? }
export type Party = {
	id: number,
	size: number,
	itinerary: { string },
	leg: number,
	state: string,
	since: number, -- when the state began
	deadline: number?, -- when the state's timer runs out, if it has one
	tries: number, -- failed walks to seats on this leg
	early: boolean, -- asked to leave early
}
-- the machine's values (Kit.Npc in the place; the offline tests give their own)
export type Cfg = {
	PartyMax: number,
	Venues: { [string]: Venue },
	GreetWait: number,
	OrderWait: number,
	FoodWait: number,
	PayWait: number,
	SeekTries: number,
	Activities: { [string]: { [string]: { [string]: number } } },
	ActivityGap: { number },
}
export type Rng = { NextNumber: (any, number?, number?) -> number, NextInteger: (any, number, number) -> number }

-- the states and events by name: every comparison and transition reads them from here
local STATE = table.freeze({
	Arrive = "Arrive",
	Greet = "Greet",
	Seek = "Seek",
	ToSeats = "ToSeats",
	Order = "Order",
	Wait = "Wait",
	Stay = "Stay",
	Pay = "Pay",
	Leave = "Leave",
	Gone = "Gone",
})
local EVENT = table.freeze({
	Arrived = "Arrived",
	Failed = "Failed",
	Greeted = "Greeted",
	Found = "Found",
	NoSeats = "NoSeats",
	OrderTaken = "OrderTaken",
	Served = "Served",
	Billed = "Billed",
	Leave = "Leave",
	Taken = "Taken",
})
Machine.STATE = STATE
Machine.EVENT = EVENT
Machine.STATES = table.freeze({
	STATE.Arrive,
	STATE.Greet,
	STATE.Seek,
	STATE.ToSeats,
	STATE.Order,
	STATE.Wait,
	STATE.Stay,
	STATE.Pay,
	STATE.Leave,
	STATE.Gone,
})
Machine.EVENTS = table.freeze({
	EVENT.Arrived,
	EVENT.Failed,
	EVENT.Greeted,
	EVENT.Found,
	EVENT.NoSeats,
	EVENT.OrderTaken,
	EVENT.Served,
	EVENT.Billed,
	EVENT.Leave,
	EVENT.Taken,
})

-- the key of cfg.Activities[venue] that weights the animations of a state with no entry of its own
local ACTIVITY_DEFAULT = "Default"

local SEATED = table.freeze({ Order = true, Wait = true, Stay = true, Pay = true })

local function profile(party: Party, cfg: Cfg): Venue
	local v = cfg.Venues[party.itinerary[party.leg]]
	assert(v, "Machine: no venue profile for " .. tostring(party.itinerary[party.leg]))
	return v
end

local function span(range: { number }, rng: Rng): number
	return rng:NextNumber(range[1], range[2])
end

local function enter(party: Party, state: string, now: number, timer: number?)
	party.state = state
	party.since = now
	party.deadline = if timer ~= nil then now + timer else nil
end

-- the next leg in its venue's Seek, or Leave when the itinerary is done or the party is going early
local function nextLeg(party: Party, now: number)
	if not party.early and party.leg < #party.itinerary then
		party.leg += 1
		party.tries = 0
		enter(party, STATE.Seek, now)
	else
		enter(party, STATE.Leave, now)
	end
end

-- seated at last: order, or straight to the stay
local function seated(party: Party, now: number, cfg: Cfg, rng: Rng)
	local v = profile(party, cfg)
	if v.order then
		enter(party, STATE.Order, now, cfg.OrderWait)
	else
		enter(party, STATE.Stay, now, span(v.stay, rng))
	end
end

-- the stay is over: pay where a server brings bills, else on to the next leg
local function stayOver(party: Party, now: number, cfg: Cfg)
	if profile(party, cfg).order then
		enter(party, STATE.Pay, now, cfg.PayWait)
	else
		nextLeg(party, now)
	end
end

function Machine.new(id: number, size: number, itinerary: { string }, now: number, cfg: Cfg, max: number?): Party
	local ceiling = if max ~= nil then max else cfg.PartyMax
	assert(size >= 1 and size <= ceiling, "Machine: party size out of range")
	assert(#itinerary >= 1, "Machine: empty itinerary")
	for _, name in itinerary do
		assert(cfg.Venues[name], "Machine: unknown venue " .. tostring(name))
	end
	local party = {
		id = id,
		size = size,
		itinerary = table.clone(itinerary),
		leg = 1,
		tries = 0,
		early = false,
		state = STATE.Arrive,
		since = now,
		deadline = nil,
	}
	return party
end

function Machine.venue(party: Party): string
	return party.itinerary[party.leg]
end

function Machine.seated(party: Party): boolean
	return SEATED[party.state] == true
end

-- A party with no guests left: it goes straight to Leave (nobody is there to pay), from any state before Leave.
function Machine.abandon(party: Party, now: number): boolean
	local s = party.state
	if s == STATE.Leave or s == STATE.Gone then
		return false
	end
	party.early = true
	enter(party, STATE.Leave, now)
	return true
end

-- Applies event to party at now. Events that mean nothing in the party's state are ignored (false), so a late
-- report from the runtime (a server finishing after the timer moved on) is harmless.
function Machine.handle(party: Party, event: string, now: number, cfg: Cfg, rng: Rng): boolean
	local s = party.state
	if s == STATE.Gone then
		return false
	end
	if event == EVENT.Leave then
		if s == STATE.Leave then
			return false
		end
		party.early = true
		if s == STATE.Order or s == STATE.Wait or s == STATE.Stay then
			stayOver(party, now, cfg)
		elseif s ~= STATE.Pay then
			enter(party, STATE.Leave, now)
		end
		return true
	end
	if s == STATE.Arrive then
		if event == EVENT.Arrived then
			if profile(party, cfg).host then
				enter(party, STATE.Greet, now, cfg.GreetWait)
			else
				enter(party, STATE.Seek, now)
			end
			return true
		elseif event == EVENT.Failed then
			enter(party, STATE.Gone, now)
			return true
		end
	elseif s == STATE.Greet then
		if event == EVENT.Greeted then
			enter(party, STATE.Seek, now)
			return true
		end
	elseif s == STATE.Seek then
		if event == EVENT.Found then
			enter(party, STATE.ToSeats, now)
			return true
		elseif event == EVENT.NoSeats then
			nextLeg(party, now)
			return true
		end
	elseif s == STATE.ToSeats then
		if event == EVENT.Arrived then
			seated(party, now, cfg, rng)
			return true
		elseif event == EVENT.Failed then
			party.tries += 1
			if party.tries < cfg.SeekTries then
				enter(party, STATE.Seek, now)
			else
				nextLeg(party, now)
			end
			return true
		elseif event == EVENT.Taken then
			enter(party, STATE.Seek, now)
			return true
		end
	elseif s == STATE.Order then
		if event == EVENT.OrderTaken then
			enter(party, STATE.Wait, now, cfg.FoodWait)
			return true
		end
	elseif s == STATE.Wait then
		if event == EVENT.Served then
			enter(party, STATE.Stay, now, span(profile(party, cfg).stay, rng))
			return true
		end
	elseif s == STATE.Pay then
		if event == EVENT.Billed then
			nextLeg(party, now)
			return true
		end
	elseif s == STATE.Leave then
		if event == EVENT.Arrived or event == EVENT.Failed then
			enter(party, STATE.Gone, now)
			return true
		end
	end
	return false
end

-- A timer that ran out moves the party on as if the awaited thing happened: nobody waits for ever on a server.
function Machine.tick(party: Party, now: number, cfg: Cfg, rng: Rng): boolean
	if not party.deadline or now < party.deadline then
		return false
	end
	local s = party.state
	if s == STATE.Greet then
		enter(party, STATE.Seek, now)
	elseif s == STATE.Order then
		enter(party, STATE.Wait, now, cfg.FoodWait)
	elseif s == STATE.Wait then
		enter(party, STATE.Stay, now, span(profile(party, cfg).stay, rng))
	elseif s == STATE.Stay then
		stayOver(party, now, cfg)
	elseif s == STATE.Pay then
		nextLeg(party, now)
	else
		party.deadline = nil
		return false
	end
	return true
end

function Machine.pick(weights: { [any]: number }, rng: Rng): any
	local keys, total = {}, 0
	for key, w in weights do
		if w > 0 then
			table.insert(keys, key)
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	-- a fixed order, so the same rng draws give the same pick on every run
	table.sort(keys, function(x, y)
		return tostring(x) < tostring(y)
	end)
	local r = rng:NextNumber(0, total)
	for _, key in keys do
		r -= weights[key]
		if r < 0 then
			return key
		end
	end
	return keys[#keys]
end

-- A seated guest's next animation and how long until the next pick: cfg.Activities[venue][state] weights the
-- animation names (cfg.Activities[venue].Default when the state has none); cfg.ActivityGap is the time between picks.
function Machine.activity(party: Party, cfg: Cfg, rng: Rng): { anim: string?, duration: number }
	local byVenue: { [string]: { [string]: number } } = cfg.Activities[Machine.venue(party)] or {}
	local weights: { [string]: number } = byVenue[party.state] or byVenue[ACTIVITY_DEFAULT] or {}
	return { anim = Machine.pick(weights, rng), duration = span(cfg.ActivityGap, rng) }
end

return Machine
