-- The customer party's state machine (phase 6a). Pure Luau: no Roblox API, no waiting. The runtime (DalbitNpcs'
-- Life script) does the walking, sitting and animating, and reports what happened as events; the machine decides
-- what the party does next. Time is passed in (now, seconds) and randomness through rng (Random's NextNumber and
-- NextInteger), so the offline tests drive it exactly.
--
-- A party (1 to 6 guests, the user's round 1) follows an itinerary of venues, e.g. { "Hwa", "Umbra" }: the evening
-- runs Fire, Shadow, Darkness (docs/BRAND.md). Per venue cfg.Venues[name] is its profile:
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
--   Machine.new(id, size, itinerary, now, cfg)  -- a party record in Arrive
--   Machine.handle(party, event, now, cfg, rng) -- applies an event (see EVENTS); true when the state changed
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
export type Rng = { NextNumber: (any, number?, number?) -> number, NextInteger: (any, number, number) -> number }

Machine.STATES = table.freeze({ "Arrive", "Greet", "Seek", "ToSeats", "Order", "Wait", "Stay", "Pay", "Leave", "Gone" })
Machine.EVENTS = table.freeze({ "Arrived", "Failed", "Greeted", "Found", "NoSeats", "OrderTaken", "Served", "Billed", "Leave",
	"Taken" })

local SEATED = table.freeze({ Order = true, Wait = true, Stay = true, Pay = true })

local function profile(party: Party, cfg): Venue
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
	party.deadline = timer and now + timer or nil
end

-- the next leg in its venue's Seek, or Leave when the itinerary is done or the party is going early
local function nextLeg(party: Party, now: number)
	if not party.early and party.leg < #party.itinerary then
		party.leg += 1
		party.tries = 0
		enter(party, "Seek", now)
	else
		enter(party, "Leave", now)
	end
end

-- seated at last: order, or straight to the stay
local function seated(party: Party, now: number, cfg, rng: Rng)
	local v = profile(party, cfg)
	if v.order then
		enter(party, "Order", now, cfg.OrderWait)
	else
		enter(party, "Stay", now, span(v.stay, rng))
	end
end

-- the stay is over: pay where a server brings bills, else on to the next leg
local function stayOver(party: Party, now: number, cfg)
	if profile(party, cfg).order then
		enter(party, "Pay", now, cfg.PayWait)
	else
		nextLeg(party, now)
	end
end

function Machine.new(id: number, size: number, itinerary: { string }, now: number, cfg): Party
	assert(size >= 1 and size <= cfg.PartyMax, "Machine: party size out of range")
	assert(#itinerary >= 1, "Machine: empty itinerary")
	for _, name in itinerary do
		assert(cfg.Venues[name], "Machine: unknown venue " .. tostring(name))
	end
	local party = { id = id, size = size, itinerary = table.clone(itinerary), leg = 1, tries = 0, early = false,
		state = "Arrive", since = now, deadline = nil }
	return party
end

function Machine.venue(party: Party): string
	return party.itinerary[party.leg]
end

function Machine.seated(party: Party): boolean
	return SEATED[party.state] == true
end

-- Applies event to party at now. Events that mean nothing in the party's state are ignored (false), so a late
-- report from the runtime (a server finishing after the timer moved on) is harmless.
function Machine.handle(party: Party, event: string, now: number, cfg, rng: Rng): boolean
	local s = party.state
	if s == "Gone" then
		return false
	end
	if event == "Leave" then
		if s == "Leave" then
			return false
		end
		party.early = true
		if s == "Order" or s == "Wait" or s == "Stay" then
			stayOver(party, now, cfg)
		elseif s ~= "Pay" then
			enter(party, "Leave", now)
		end
		return true
	end
	if s == "Arrive" then
		if event == "Arrived" then
			if profile(party, cfg).host then
				enter(party, "Greet", now, cfg.GreetWait)
			else
				enter(party, "Seek", now)
			end
			return true
		elseif event == "Failed" then
			enter(party, "Gone", now)
			return true
		end
	elseif s == "Greet" then
		if event == "Greeted" then
			enter(party, "Seek", now)
			return true
		end
	elseif s == "Seek" then
		if event == "Found" then
			enter(party, "ToSeats", now)
			return true
		elseif event == "NoSeats" then
			nextLeg(party, now)
			return true
		end
	elseif s == "ToSeats" then
		if event == "Arrived" then
			seated(party, now, cfg, rng)
			return true
		elseif event == "Failed" then
			party.tries += 1
			if party.tries < cfg.SeekTries then
				enter(party, "Seek", now)
			else
				nextLeg(party, now)
			end
			return true
		elseif event == "Taken" then
			enter(party, "Seek", now)
			return true
		end
	elseif s == "Order" then
		if event == "OrderTaken" then
			enter(party, "Wait", now, cfg.FoodWait)
			return true
		end
	elseif s == "Wait" then
		if event == "Served" then
			enter(party, "Stay", now, span(profile(party, cfg).stay, rng))
			return true
		end
	elseif s == "Pay" then
		if event == "Billed" then
			nextLeg(party, now)
			return true
		end
	elseif s == "Leave" then
		if event == "Arrived" or event == "Failed" then
			enter(party, "Gone", now)
			return true
		end
	end
	return false
end

-- A timer that ran out moves the party on as if the awaited thing happened: nobody waits for ever on a server.
function Machine.tick(party: Party, now: number, cfg, rng: Rng): boolean
	if not party.deadline or now < party.deadline then
		return false
	end
	local s = party.state
	if s == "Greet" then
		enter(party, "Seek", now)
	elseif s == "Order" then
		enter(party, "Wait", now, cfg.FoodWait)
	elseif s == "Wait" then
		enter(party, "Stay", now, span(profile(party, cfg).stay, rng))
	elseif s == "Stay" then
		stayOver(party, now, cfg)
	elseif s == "Pay" then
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
function Machine.activity(party: Party, cfg, rng: Rng): { anim: string?, duration: number }
	local byVenue = cfg.Activities[Machine.venue(party)] or {}
	local weights = byVenue[party.state] or byVenue.Default or {}
	return { anim = Machine.pick(weights, rng), duration = span(cfg.ActivityGap, rng) }
end

return Machine
