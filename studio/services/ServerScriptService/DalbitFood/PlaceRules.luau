--!strict
-- A diner's place at a table, the pure rules (brief 22 items 27-29, the user; Setting runs them, the offline tests
-- tests/places.luau drive them with stand-ins). No Roblox API.
--
--   PlaceRules.claim(owners, seated, now, holdOf, present?, checked?) -> claims, dropped
--       The one-place rule. owners { [diner] = { seat, lastAt, checked? } } is the table's, kept between passes;
--       seated { [seat] = diner } is who has settled there this pass; present { [diner] = true } every other diner on
--       one of the table's seats this pass (just sat, or sliding along a bench). A seated diner with no place takes
--       their seat as it (a claim { diner, seat }), unless another diner's place is there (PlaceRules.free; held while
--       that diner is away), where they get none while it lasts and claim at the pass after it ends; every seated or
--       present diner's lastAt is now; a diner neither, off the table's seats for holdOf(diner) seconds or more, is
--       dropped, and at once when their place is checked (item 41: a place re-taken after the CHECK with no order since
--       has no hold). checked { [diner] = true }: the diners whose place the CHECK released (Setting.release); a claim
--       by one is a checked place, and the mark goes with it, or when that diner is neither seated nor present. Moving
--       to another seat changes nothing: the place stays the first seat's.
--   PlaceRules.ordered(owners, checked, diner)
--       The diner ordered (item 41): their checked place, or the claim they make next (checked), holds as usual again.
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
--   PlaceRules.placeSeatOf(owners, seat, diner?) -> seat?
--       The seat whose place serves the diner sitting on seat (diner nil: nobody sits there): their own place's seat;
--       with no place of their own, seat itself unless another diner's place is there (held while that diner is away),
--       then nil; with nobody there, seat.
--   PlaceRules.blocked(owners, settled) -> { [diner] = seat }
--       The settled diners (settled { [seat] = diner }) with no place at the table whose seat holds another diner's
--       place (claim gave them none): Setting tells a player so (the note over that place).
-- Mirror of studio/services/ServerScriptService/DalbitFood/PlaceRules.luau in the project folder.
local PlaceRules = {}

export type Owner = { seat: any, lastAt: number, at: number?, checked: boolean? }

function PlaceRules.claim(
	owners: { [any]: Owner },
	seated: { [any]: any },
	now: number,
	holdOf: (any) -> number,
	present: { [any]: boolean }?,
	checked: { [any]: boolean? }?
)
	local claims, dropped = {}, {}
	local here = if present ~= nil then table.clone(present) else {}
	local marks: { [any]: boolean? } = if checked ~= nil then checked else {}
	for seat, diner in seated do
		here[diner] = true
		-- another diner's place on this seat (held while they are away) is not theirs: none till it ends
		if owners[diner] == nil and PlaceRules.free(owners, seat, diner) then
			owners[diner] = { seat = seat, lastAt = now, checked = marks[diner] }
			marks[diner] = nil
			table.insert(claims, { diner = diner, seat = seat })
		end
	end
	for diner in marks do
		if not here[diner] then
			marks[diner] = nil
		end
	end
	for diner, o in owners do
		if here[diner] then
			o.lastAt = now
		elseif o.checked or now - o.lastAt >= holdOf(diner) then
			owners[diner] = nil
			table.insert(dropped, diner)
		end
	end
	return claims, dropped
end

function PlaceRules.ordered(owners: { [any]: Owner }, checked: { [any]: boolean? }, diner: any)
	checked[diner] = nil
	local o = owners[diner]
	if o ~= nil then
		o.checked = nil
	end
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

function PlaceRules.placeSeatOf(owners: { [any]: Owner }, seat: any, diner: any?): any?
	if diner == nil then
		return seat
	end
	local own = owners[diner]
	if own ~= nil then
		return own.seat
	end
	if PlaceRules.free(owners, seat, diner) then
		return seat
	end
	return nil
end

function PlaceRules.blocked(owners: { [any]: Owner }, settled: { [any]: any }): { [any]: any }
	local out = {}
	for seat, diner in settled do
		if owners[diner] == nil and not PlaceRules.free(owners, seat, diner) then
			out[diner] = seat
		end
	end
	return out
end

return PlaceRules
