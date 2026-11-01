--!strict
-- Who of a party takes which of its standing places (the greeting's rows by the host desk, LifeArrive), as a pure rule
-- over plan points, so the offline tests drive it. No Roblox API.
--
--   FillOrder.farFirst(places, from) -> { number } -- the places' indices, the farthest from plan point from first (a
--                         -- tie: the lower index first)
--   FillOrder.byGroup(places, group, from, star, at) -> { Point } -- member k's place: within each group (group[k], a
--                         -- bodyguard or not), the members in order take that group's places farthest from from
--                         -- first; star (optional, a member index outside the guards' group) takes its group's place
--                         -- nearest at (the row's front centre; a tie: the one nearer from, then the lower index), and
--                         -- the rest of its group the others, farthest first
--   FillOrder.starGoes(done, waited, limit) -> boolean -- whether a held star walks now: every other member's walk done
--                         -- (done[k] true for each), or waited (seconds held) at limit or past it
--
-- The party walks in from from (the core door) and its members arrive about in order (the leader, its guards with it,
-- then the rest in the formation's order). Its places stand SpotGap apart (Kit.Npc.PartyGap), so two bodies standing
-- side by side leave less than a body's width between them: a member whose place lies beyond places already taken
-- meets a wall of bodies and is stuck. Taken farthest first, every member's way in passes only places still empty.
-- A visit's star takes the front centre but walks there last (it holds by the door until the others stand, starGoes):
-- its way in from the door passes the front row's door-side place, so it waits for nothing in its way.
-- Mirror of studio/npc/FillOrder.luau in the project folder.
local FillOrder = {}

export type Point = { number }

local function dist2(p: Point, q: Point): number
	return (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2
end

function FillOrder.farFirst(places: { Point }, from: Point): { number }
	local order: { number } = {}
	for i in ipairs(places) do
		table.insert(order, i)
	end
	table.sort(order, function(a: number, b: number): boolean
		local da, db = dist2(places[a], from), dist2(places[b], from)
		if da ~= db then
			return da > db
		end
		return a < b
	end)
	return order
end

-- the index in places of the one nearest at (a tie: the one nearer from, then the lower index)
local function nearest(places: { Point }, at: Point, from: Point): number
	local best = 1
	for i = 2, #places do
		local d, bd = dist2(places[i], at), dist2(places[best], at)
		if d < bd or (d == bd and dist2(places[i], from) < dist2(places[best], from)) then
			best = i
		end
	end
	return best
end

function FillOrder.byGroup(places: { Point }, group: { boolean }, from: Point, star: number?, at: Point?): { Point }
	local out: { Point } = {}
	for _, which in { true, false } do
		local members: { number } = {}
		local mine: { Point } = {}
		for k, p in ipairs(places) do
			if group[k] == which then
				table.insert(members, k)
				table.insert(mine, p)
			end
		end
		local starAt = if star ~= nil and at ~= nil and group[star] == which then table.find(members, star) else nil
		if starAt ~= nil and at ~= nil then
			local j = nearest(mine, at, from)
			out[star :: number] = mine[j]
			table.remove(members, starAt)
			table.remove(mine, j)
		end
		for i, j in FillOrder.farFirst(mine, from) do
			out[members[i]] = mine[j]
		end
	end
	return out
end

function FillOrder.starGoes(done: { boolean }, waited: number, limit: number): boolean
	if waited >= limit then
		return true
	end
	for _, d in done do
		if not d then
			return false
		end
	end
	return true
end

return table.freeze(FillOrder)
