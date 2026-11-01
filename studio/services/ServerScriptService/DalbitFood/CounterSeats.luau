--!strict
-- The communal counter's seat numbers, the pure rule (bug 5, the user: "SEAT 1 to 42 across"; Setting runs it, the
-- offline test tests/counter_seats.luau drives it with stand-ins). No Roblox API.
-- The lower floor's communal counter is cut into grill sections (keys Kit.Grills.Communal.Key .. k), but its stools
-- are numbered once across the whole counter: the south row west to east, then the north row west to east.
--
--   CounterSeats.isCounter(key, prefix) -> boolean
--       Whether a grill key is one of the counter's sections: it starts with prefix (Kit.Grills.Communal.Key).
--   CounterSeats.number(seats) -> { [seat] = n }
--       Numbers every counter seat 1..n. seats { PlanSeat } ({ seat, x, y }: x plan east, y plan north), the seats
--       of every section. The rows split at the middle of the seats' plan y span: the south row (y below it) first,
--       then the north row, each by x ascending (west to east), a tie by y ascending.
-- Mirror of studio/services/ServerScriptService/DalbitFood/CounterSeats.luau in the project folder.
local CounterSeats = {}

export type PlanSeat<S> = { seat: S, x: number, y: number }

type Entry<S> = { seat: S, x: number, south: boolean, y: number }

function CounterSeats.isCounter(key: string, prefix: string): boolean
	return prefix ~= "" and string.sub(key, 1, #prefix) == prefix
end

local function before<S>(a: Entry<S>, b: Entry<S>): boolean
	if a.south ~= b.south then
		return a.south
	end
	if a.x ~= b.x then
		return a.x < b.x
	end
	return a.y < b.y
end

function CounterSeats.number<S>(seats: { PlanSeat<S> }): { [S]: number }
	local lo, hi = math.huge, -math.huge
	for _, s in seats do
		lo, hi = math.min(lo, s.y), math.max(hi, s.y)
	end
	local mid = (lo + hi) / 2
	local order: { Entry<S> } = {}
	for _, s in seats do
		table.insert(order, { seat = s.seat, x = s.x, y = s.y, south = s.y < mid })
	end
	table.sort(order, before)
	local out: { [S]: number } = {}
	for i, e in order do
		out[e.seat] = i
	end
	return out
end

return table.freeze(CounterSeats)
