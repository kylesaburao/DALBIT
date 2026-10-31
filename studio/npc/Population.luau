-- The population controller (phase 6a): how many NPC customers the house holds, when the next party arrives and
-- who it is, and which parties go home early when players need their tables. Pure Luau, no Roblox API: the runtime
-- passes in what it sees (players, customers, the seat groups) and a canSeat check, so the offline tests drive it.
--
-- Customers number at most customersMax: cfg.Cap (the user's 30 to 40) less cfg.ThinPerPlayer for each player, never
-- under cfg.ThinFloor (the house thins as players arrive, the user's round 3), and never more than the house's
-- customer seats less cfg.SeatsPerPlayer for each player (the seat reserve, the user's round 1; Seating keeps each
-- zone's free tables). The crowd level (phase 5q) scales Cap and ThinFloor by cfg.CrowdScale[level] (an unknown
-- level reads as cfg.Crowd.default's); the seat reserve and the thinning per player stay as they are. A lower level
-- only stops arrivals: the leavers' ceiling holds at the old scale (settle) until the customers have fallen under the
-- new one, so nobody is sent home for it. Parties arrive one at a time, cfg.ArrivalGap apart, a size drawn from cfg.PartySizes and an
-- itinerary from cfg.Itineraries ("Hwa>Umbra": HWA, then UMBRA); one that can't be seated in its first venue now is
-- tried again after cfg.RetryGap. Of the parties bound for a club venue, cfg.ClubberShare (Clubbers.isClubber over
-- their count, no draw) are the experienced clubbers' (brief 18 item 25): they come for the club alone (the itinerary
-- from its club leg on) and the runtime dresses them in the clubbers' looks. At server start the house fills at once (warm), each party placed part-way
-- through its stay by the runtime, so the evening is already going.
-- The club event's dancers (phase 5q): while the event is on, parties of EventItinerary arrive cfg.EventGap apart
-- until cfg.VipEventDancers are in or on their way to the VIP floor and cfg.EventDancers to the pit (the VIP floor's
-- first); they are outside the customers and the leavers (the runtime keeps them apart), and leave when the event
-- ends.
-- The celebrity visits (phase 6b2, decisions 51 and 69): a visit waiting to come in (ServerScriptService.DalbitCeleb's,
-- handed in by the runtime) arrives as soon as its first venue can seat it (starArrival), RetryGap after the last try
-- that could not. It counts toward customersMax but never waits for room under it: while it waits, and once it is in,
-- the leavers thin the house to make room (view.incoming adds the waiting visits' sizes to the excess, and arrivals
-- leave that room for them), and a visit's party (keep) is never chosen as a leaver.
--
--   Population.new(now)                         -- the controller's state
--   Population.crowdScale(level, cfg)           -- a crowd level's factor; unknown or missing -> the default level's
--   Population.customersMax(players, seats, cfg, scale) -- the customer ceiling at scale (default 1)
--   Population.settle(state, scale, view, cfg)  -- the leavers' scale after a level change (the view's leaveScale)
--   Population.eventArrival(state, view, now, cfg, rng) -- the next event party { size, itinerary, vip } or nil
--       view = { event (on), extras, vipExtras (the pit's and the VIP floor's event guests in or on their way),
--                canSeat = function(venue, size, vip) -> boolean }
--   Population.itinerary(key)                   -- "Hwa>Umbra" -> { "Hwa", "Umbra" }
--   Population.arrival(state, view, now, cfg, rng, warm) -- the next party { size, itinerary, clubber } or nil
--       view = { players, customers, seats, canSeat = function(venue, size) -> boolean, scale, leaveScale, incoming }
--   Population.starArrival(state, view, now, cfg) -- the first waiting visit that can be seated now, or nil
--       view = { visits (waiting, in order: { seated, itinerary, zones, ... }),
--                canSeat = function(venue, seated, zones, visit) -> boolean }
--   Population.leavers(parties, view, evictions, cfg)    -- the parties to send home early, in order
--       parties: the party records (Machine; keep: a visit's, never chosen); evictions: Seating.evictions; zoneOf(party)
--       gives a party's zone; view.incoming: the waiting visits' sizes, counted as customers already
-- Mirror of studio/npc/Population.luau in the project folder.
local Population = {}

-- the shared weighted pick: by instance in the place, by path in the offline tests
local Machine = require(if script then script.Parent.Machine else "./Machine")
local pick = Machine.pick
local Clubbers = require(if script then script.Parent.Clubbers else "./Clubbers")

export type State = { nextArrival: number, nextEvent: number, nextStar: number, leaveScale: number?,
	clubParties: number }
export type View = {
	players: number,
	customers: number, -- guests in the house now (every party not Gone, by size; the event's left out)
	seats: number, -- the house's customer seats
	canSeat: (string, number) -> boolean,
	zoneOf: ((any) -> string?)?,
	scale: number?, -- the crowd level's factor for arrivals (default 1)
	leaveScale: number?, -- the factor the leavers' ceiling uses (settle's; default scale)
	incoming: number?, -- the sizes of the celebrity visits waiting to come in (leavers counts them as in)
}
export type StarView = {
	visits: { any }, -- the waiting visits, in order: each { seated, itinerary, zones (nil: anywhere) }
	canSeat: (string, number, { [string]: number }?, any) -> boolean, -- room in the venue for seated, in zones (the
	-- visit itself last, for a venue that places every member)
}
export type EventView = {
	event: boolean, -- the club event is on
	extras: number, -- its pit guests in the house or on their way (every staying event party's, by size)
	vipExtras: number, -- its VIP floor guests, the same way
	canSeat: (string, number, boolean) -> boolean, -- room in the venue for size; vip: on the VIP floor
}

function Population.new(now: number): State
	return { nextArrival = now, nextEvent = now, nextStar = now, clubParties = 0 }
end

function Population.crowdScale(level: any, cfg): number
	return cfg.CrowdScale[level] or cfg.CrowdScale[cfg.Crowd.default]
end

function Population.customersMax(players: number, seats: number, cfg, scale: number?): number
	local k = scale or 1
	local thinned = math.max(math.round(cfg.ThinFloor * k), math.round(cfg.Cap * k) - players * cfg.ThinPerPlayer)
	return math.max(0, math.min(thinned, seats - players * cfg.SeatsPerPlayer))
end

-- The leavers' scale for this pass: a rise takes effect at once; after a drop the old (higher) scale holds until the
-- customers fit under the new level's ceiling, so the house thins by fewer arrivals, not by early leavers.
function Population.settle(state: State, scale: number, view: View, cfg): number
	local held = state.leaveScale
	if not held or scale >= held or view.customers <= Population.customersMax(view.players, view.seats, cfg, scale)
	then
		held = scale
	end
	state.leaveScale = held
	return held
end

function Population.itinerary(key: string): { string }
	return string.split(key, ">")
end

-- a party size that fits room: drawn from cfg.PartySizes among the sizes no larger than room
local function sizeFor(room: number, cfg, rng): number?
	local sizes = {}
	for size, w in cfg.PartySizes do
		if size <= room then
			sizes[size] = w
		end
	end
	return pick(sizes, rng)
end

-- The next party, or nil (not time yet, the house full, or nowhere to seat it). warm ignores the arrival timing.
function Population.arrival(state: State, view: View, now: number, cfg, rng, warm: boolean?): { size: number,
	itinerary: { string }, clubber: boolean }?
	if not warm and now < state.nextArrival then
		return nil
	end
	-- the waiting visits are counted in, so the room the leavers make for them is not filled again
	local room = Population.customersMax(view.players, view.seats, cfg, view.scale) - view.customers
		- (view.incoming or 0)
	if room <= 0 then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	local size = sizeFor(room, cfg, rng)
	local route = pick(cfg.Itineraries, rng)
	if not size or not route then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	local itinerary = Population.itinerary(route)
	-- the experienced clubbers: the club-bound party that is a clubber slot (Clubbers.isClubber over the club-bound
	-- parties seated so far) comes for the club alone, its itinerary from the club leg on
	local leg = Clubbers.clubLeg(itinerary, cfg.Venues)
	local clubber = leg ~= nil and Clubbers.isClubber(state.clubParties + 1, cfg.ClubberShare)
	if clubber then
		itinerary = table.move(itinerary, leg :: number, #itinerary, 1, {})
	end
	if not view.canSeat(itinerary[1], size) then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	if leg then
		state.clubParties += 1
	end
	state.nextArrival = now + rng:NextNumber(cfg.ArrivalGap[1], cfg.ArrivalGap[2])
	return { size = size, itinerary = itinerary, clubber = clubber }
end

-- The next event party, or nil (the event off, not time yet, every dancer wanted already in or on their way, or no
-- room for one): for the VIP floor while it wants dancers and has room, else for the pit; a size from cfg.PartySizes
-- that fits the dancers still wanted there, cfg.EventGap after the last.
function Population.eventArrival(state: State, view: EventView, now: number, cfg, rng): { size: number,
	itinerary: { string }, vip: boolean }?
	if not view.event or now < state.nextEvent then
		return nil
	end
	local itinerary = Population.itinerary(cfg.EventItinerary)
	for _, vip in { true, false } do
		local wanted = if vip then cfg.VipEventDancers - view.vipExtras else cfg.EventDancers - view.extras
		local size = sizeFor(wanted, cfg, rng)
		if size and view.canSeat(itinerary[1], size, vip) then
			state.nextEvent = now + rng:NextNumber(cfg.EventGap[1], cfg.EventGap[2])
			return { size = size, itinerary = itinerary, vip = vip }
		end
	end
	state.nextEvent = now + cfg.RetryGap
	return nil
end

-- The next celebrity visit, or nil: the first waiting visit its first venue can seat now (in its zones), else nil and
-- the next try cfg.RetryGap on. No room under the ceiling is needed: the visit counts toward it once in, and the
-- leavers make the room.
function Population.starArrival(state: State, view: StarView, now: number, cfg): any?
	if #view.visits == 0 or now < state.nextStar then
		return nil
	end
	for _, v in view.visits do
		if view.canSeat(v.itinerary[1], v.seated, v.zones, v) then
			return v
		end
	end
	state.nextStar = now + cfg.RetryGap
	return nil
end

-- The parties to send home early: first in each zone Seating.evictions names, as many as it names, those furthest
-- into their stay first (they would leave soonest anyway); then, while the house holds more customers than
-- customersMax allows (at view.leaveScale; the waiting visits, view.incoming, counted in), the seated parties
-- furthest into their stay anywhere, never a visit's (keep). Parties already going are not chosen
-- again, and what they will give back (their guests, their table's zone) counts against what is asked for.
function Population.leavers(parties: { any }, view: View, evictions: { [string]: number }, cfg): { any }
	local candidates = {}
	for _, p in parties do
		if not p.early and not p.keep and (p.state == "Order" or p.state == "Wait" or p.state == "Stay") then
			table.insert(candidates, p)
		end
	end
	-- furthest into the stay first: Stay before Wait before Order, then the earliest start
	local rank = { Stay = 1, Wait = 2, Order = 3 }
	table.sort(candidates, function(a, b)
		if rank[a.state] ~= rank[b.state] then
			return rank[a.state] < rank[b.state]
		end
		if a.since ~= b.since then
			return a.since < b.since
		end
		return a.id < b.id
	end)
	local out, chosen = {}, {}
	local need = table.clone(evictions)
	local zoneOf = view.zoneOf
	-- parties already going early still count in customers and still hold their tables until they are gone: what
	-- they will give back is taken off what is asked for, so they are not replaced by more leavers every pass
	local excess = view.customers + (view.incoming or 0)
		- Population.customersMax(view.players, view.seats, cfg, view.leaveScale or view.scale)
	for _, p in parties do
		if p.early and p.state ~= "Gone" then
			excess -= p.size
			-- an early party holds its table until it has paid (in Leave the table is already free)
			local z = p.state == "Pay" and zoneOf and zoneOf(p)
			if z and need[z] then
				need[z] -= 1
			end
		end
	end
	if zoneOf then
		for _, p in candidates do
			local z = zoneOf(p)
			if z and (need[z] or 0) > 0 then
				need[z] -= 1
				chosen[p] = true
				table.insert(out, p)
			end
		end
	end
	for _, p in out do
		excess -= p.size
	end
	for _, p in candidates do
		if excess <= 0 then
			break
		end
		if not chosen[p] then
			chosen[p] = true
			table.insert(out, p)
			excess -= p.size
		end
	end
	return out
end

return Population
