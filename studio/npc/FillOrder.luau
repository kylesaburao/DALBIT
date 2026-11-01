--!strict
-- Who of a party takes which of its standing places (the greeting's rows by the host desk, LifeArrive), as a pure rule
-- over plan points, so the offline tests drive it. No Roblox API.
--
--   FillOrder.farFirst(places, from) -> { number } -- the places' indices, the farthest from plan point from first (a
--                         -- tie: the lower index first)
--   FillOrder.byGroup(places, group, from) -> { Point } -- member k's place: within each group (group[k], a bodyguard
--                         -- or not), the members in order take that group's places farthest from from first
--
-- The party walks in from from (the core door) and its members arrive about in order (the leader, its guards with it,
-- then the rest in the formation's order). Its places stand SpotGap apart (Kit.Npc.PartyGap), so two bodies standing
-- side by side leave less than a body's width between them: a member whose place lies beyond places already taken
-- meets a wall of bodies and is stuck. Taken farthest first, every member's way in passes only places still empty.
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

function FillOrder.byGroup(places: { Point }, group: { boolean }, from: Point): { Point }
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
		for i, j in FillOrder.farFirst(mine, from) do
			out[members[i]] = mine[j]
		end
	end
	return out
end

return table.freeze(FillOrder)
