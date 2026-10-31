-- A diner's place at a table, the pure rules (brief 22 items 27-29, the user; Setting runs them, the offline tests
-- tests/places.luau drive them with stand-ins). No Roblox API.
--
--   PlaceRules.claim(owners, seated, now, holdOf) -> claims, dropped
--       The one-place rule. owners { [diner] = { seat, lastAt } } is the table's, kept between passes; seated
--       { [seat] = diner } is who sits there this pass. A seated diner with no place takes their seat as it (a claim
--       { diner, seat }); every seated diner's lastAt is now; a diner off the table's seats for holdOf(diner) seconds
--       or more is dropped. Moving to another seat changes nothing: the place stays the first seat's.
--   PlaceRules.number(seats, centre, from) -> { [seat] = n }
--       Numbers a table's seats 1..n clockwise seen from above (plan x east, plan y north), from the seat nearest the
--       plan point `from` (the number plate). seats { { seat, x, y } } in plan; centre { x, y }. Seats at one bearing
--       go nearer the centre first, after the start.
--   PlaceRules.settled(before, seated, sliding) -> { [seat] = diner }
--       The diners that have settled in their seats: on the same seat at the pass before (before { [seat] = diner })
--       and this one (seated), and not sliding (sliding { [diner] = true }). A bench's open end, sat on for a moment
--       before the slide along the bench (SeatPrompts' and Life's Tick), never settles: only a settled diner claims.
--   PlaceRules.free(owners, seat, diner) -> boolean
--       Whether a diner may move their place to seat: no other diner's place is there.
-- Mirror of studio/services/ServerScriptService/DalbitFood/PlaceRules.luau in the project folder.
local PlaceRules = {}

export type Owner = { seat: any, lastAt: number, at: number? }

function PlaceRules.claim(owners: { [any]: Owner }, seated: { [any]: any }, now: number, holdOf: (any) -> number)
	local claims, dropped = {}, {}
	for seat, diner in seated do
		local o = owners[diner]
		if o then
			o.lastAt = now
		else
			owners[diner] = { seat = seat, lastAt = now }
			table.insert(claims, { diner = diner, seat = seat })
		end
	end
	for diner, o in owners do
		if now - o.lastAt >= holdOf(diner) then
			owners[diner] = nil
			table.insert(dropped, diner)
		end
	end
	return claims, dropped
end

function PlaceRules.number(seats: { { any } }, centre: { number }, from: { number }): { [any]: number }
	local function bearing(x: number, y: number): number
		return math.atan2(y - centre[2], x - centre[1])
	end
	local start, startD = nil, math.huge
	for _, s in seats do
		local d = (s[2] - from[1]) ^ 2 + (s[3] - from[2]) ^ 2
		if d < startD then
			start, startD = s, d
		end
	end
	if not start then
		return {}
	end
	local a0 = bearing(start[2], start[3])
	local order = {}
	for _, s in seats do
		-- clockwise from above is the bearing decreasing: how far past the start, in [0, 2 pi)
		local turn = (a0 - bearing(s[2], s[3])) % (2 * math.pi)
		if s == start then
			turn = -1 -- first, before a seat at its bearing nearer the centre
		end
		local r = (s[2] - centre[1]) ^ 2 + (s[3] - centre[2]) ^ 2
		table.insert(order, { seat = s[1], turn = turn, r = r })
	end
	table.sort(order, function(a, b)
		if math.abs(a.turn - b.turn) > 1e-6 then
			return a.turn < b.turn
		end
		return a.r < b.r
	end)
	local out = {}
	for i, o in order do
		out[o.seat] = i
	end
	return out
end

function PlaceRules.settled(before: { [any]: any }, seated: { [any]: any }, sliding: { [any]: boolean })
	local out = {}
	for seat, diner in seated do
		if before[seat] == diner and not sliding[diner] then
			out[seat] = diner
		end
	end
	return out
end

function PlaceRules.free(owners: { [any]: Owner }, seat: any, diner: any): boolean
	for other, o in owners do
		if other ~= diner and o.seat == seat then
			return false
		end
	end
	return true
end

return PlaceRules
