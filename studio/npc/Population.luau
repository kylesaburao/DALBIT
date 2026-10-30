-- The population controller (phase 6a): how many NPC customers the house holds, when the next party arrives and
-- who it is, and which parties go home early when players need their tables. Pure Luau, no Roblox API: the runtime
-- passes in what it sees (players, customers, the seat groups) and a canSeat check, so the offline tests drive it.
--
-- Customers number at most customersMax: cfg.Cap (the user's 30 to 40) less cfg.ThinPerPlayer for each player, never
-- under cfg.ThinFloor (the house thins as players arrive, the user's round 3), and never more than the house's
-- customer seats less cfg.SeatsPerPlayer for each player (the seat reserve, the user's round 1; Seating keeps each
-- zone's free tables). Parties arrive one at a time, cfg.ArrivalGap apart, a size drawn from cfg.PartySizes and an
-- itinerary from cfg.Itineraries ("Hwa>Umbra": HWA, then UMBRA); one that can't be seated in its first venue now is
-- tried again after cfg.RetryGap. At server start the house fills at once (warm), each party placed part-way
-- through its stay by the runtime, so the evening is already going.
--
--   Population.new(now)                         -- the controller's state
--   Population.customersMax(players, seats, cfg) -- the customer ceiling
--   Population.itinerary(key)                   -- "Hwa>Umbra" -> { "Hwa", "Umbra" }
--   Population.arrival(state, view, now, cfg, rng, warm) -- the next party { size, itinerary } or nil
--       view = { players, customers, seats, canSeat = function(venue, size) -> boolean }
--   Population.leavers(parties, view, evictions, cfg)    -- the parties to send home early, in order
--       parties: the party records (Machine); evictions: Seating.evictions; zoneOf(party) gives a party's zone
-- Mirror of studio/npc/Population.luau in the project folder.
local Population = {}

-- the shared weighted pick: by instance in the place, by path in the offline tests
local Machine = require(if script then script.Parent.Machine else "./Machine")
local pick = Machine.pick

export type State = { nextArrival: number }
export type View = {
	players: number,
	customers: number, -- guests in the house now (every party not Gone, by size)
	seats: number, -- the house's customer seats
	canSeat: (string, number) -> boolean,
	zoneOf: ((any) -> string?)?,
}

function Population.new(now: number): State
	return { nextArrival = now }
end

function Population.customersMax(players: number, seats: number, cfg): number
	local thinned = math.max(cfg.ThinFloor, cfg.Cap - players * cfg.ThinPerPlayer)
	return math.max(0, math.min(thinned, seats - players * cfg.SeatsPerPlayer))
end

function Population.itinerary(key: string): { string }
	return string.split(key, ">")
end

-- The next party, or nil (not time yet, the house full, or nowhere to seat it). warm ignores the arrival timing.
function Population.arrival(state: State, view: View, now: number, cfg, rng, warm: boolean?): { size: number,
	itinerary: { string } }?
	if not warm and now < state.nextArrival then
		return nil
	end
	local room = Population.customersMax(view.players, view.seats, cfg) - view.customers
	if room <= 0 then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	-- a size that fits the room left: the drawn size, else the largest smaller one with weight
	local sizes = {}
	for size, w in cfg.PartySizes do
		if size <= room then
			sizes[size] = w
		end
	end
	local size = pick(sizes, rng)
	local route = pick(cfg.Itineraries, rng)
	if not size or not route then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	local itinerary = Population.itinerary(route)
	if not view.canSeat(itinerary[1], size) then
		state.nextArrival = now + cfg.RetryGap
		return nil
	end
	state.nextArrival = now + rng:NextNumber(cfg.ArrivalGap[1], cfg.ArrivalGap[2])
	return { size = size, itinerary = itinerary }
end

-- The parties to send home early: first in each zone Seating.evictions names, as many as it names, those furthest
-- into their stay first (they would leave soonest anyway); then, while the house holds more customers than
-- customersMax allows, the seated parties furthest into their stay anywhere. Parties already going are not chosen
-- again, and what they will give back (their guests, their table's zone) counts against what is asked for.
function Population.leavers(parties: { any }, view: View, evictions: { [string]: number }, cfg): { any }
	local candidates = {}
	for _, p in parties do
		if not p.early and (p.state == "Order" or p.state == "Wait" or p.state == "Stay") then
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
	local excess = view.customers - Population.customersMax(view.players, view.seats, cfg)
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
