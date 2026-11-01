--!strict
-- An arriving party's lift cars (LifeArrive), as pure rules over plain values, so the offline tests drive them. No
-- Roblox API: a ticket's spots and points are whatever its Lifts gives, passed through untouched.
--
--   ArriveSpots.assign(counts, n) -- guest k (1 to n) -> { ticket, spot }: the cars' spots in turn (counts[i] the
--                                 -- spots of ticket i), never one spot twice; nil for a guest past the last spot
--   ArriveSpots.short(counts, n)  -- how many guests the spots leave out (0 when they hold everyone)
--   ArriveSpots.join(tickets)     -- one ticket over several cars' (Lifts.arrive's): its floor and car the first's, its
--                                 -- spots theirs in order, aboard any car, carAt (the car a point is aboard, or nil),
--                                 -- ready and open each car's (true when every one is), done every one's
--
-- A car holds Lifts.board's spots and no more (two rows of three in a passenger car); a party bigger than that (a whole
-- idol group's visit and its entourage) arrives in as many cars as it needs, so no two guests are set onto one spot
-- (two bodies on one spot push apart, one into the car's door frame).
-- Mirror of studio/npc/ArriveSpots.luau in the project folder.
local ArriveSpots = {}

-- a guest's place: the ticket (its index in the cars' list) and its spot there
export type Place = { ticket: number, spot: number }

-- Lifts.arrive's ticket as Life uses it: S its spots' type, P a point's (CFrame and Vector3 in the place)
export type Ticket<S, P> = {
	floor: string,
	car: string,
	spots: { S },
	ready: (() -> boolean)?,
	open: () -> boolean,
	aboard: (P) -> boolean,
	done: () -> (),
}

-- the joined ticket: Ticket's fields over every car, and the car a point is aboard
export type Joined<S, P> = {
	floor: string,
	car: string,
	spots: { S },
	ready: () -> boolean,
	open: () -> boolean,
	aboard: (P) -> boolean,
	carAt: (P) -> string?,
	done: () -> (),
	tickets: { Ticket<S, P> },
}

function ArriveSpots.assign(counts: { number }, n: number): { [number]: Place }
	local out: { [number]: Place } = {}
	local k = 0
	for i, count in counts do
		for j = 1, count do
			if k >= n then
				return out
			end
			k += 1
			out[k] = { ticket = i, spot = j }
		end
	end
	return out
end

function ArriveSpots.short(counts: { number }, n: number): number
	local total = 0
	for _, count in counts do
		total += count
	end
	return math.max(0, n - total)
end

function ArriveSpots.join<S, P>(tickets: { Ticket<S, P> }): Joined<S, P>
	assert(#tickets > 0, "ArriveSpots.join: no tickets")
	local spots: { S } = {}
	for _, t in tickets do
		table.move(t.spots, 1, #t.spots, #spots + 1, spots)
	end
	local function carAt(p: P): string?
		for _, t in tickets do
			if t.aboard(p) then
				return t.car
			end
		end
		return nil
	end
	-- every car's step, each one asked even after one says no, so no car is left held for the party
	local function every(step: (Ticket<S, P>) -> boolean): boolean
		local all = true
		for _, t in tickets do
			if not step(t) then
				all = false
			end
		end
		return all
	end
	return {
		floor = tickets[1].floor,
		car = tickets[1].car,
		spots = spots,
		ready = function(): boolean
			return every(function(t: Ticket<S, P>): boolean
				local ready = t.ready
				return if ready ~= nil then ready() else t.open()
			end)
		end,
		open = function(): boolean
			return every(function(t: Ticket<S, P>): boolean
				return t.open()
			end)
		end,
		aboard = function(p: P): boolean
			return carAt(p) ~= nil
		end,
		carAt = carAt,
		done = function()
			for _, t in tickets do
				t.done()
			end
		end,
		tickets = tickets,
	}
end

return table.freeze(ArriveSpots)
