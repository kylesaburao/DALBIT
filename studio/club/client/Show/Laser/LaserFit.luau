--!strict
-- LaserFit: how the laser engine (LaserPlan) fits a shape's members to a budget and a pool (brief 51 items 17 and 22,
-- brief 55 item 18). The rule, with no random draw:
--   - units: the members as units round the venue, a mirrored pair together (layout.partner, the pair's primary first),
--     else one laser, in the members' order;
--   - thin: at most count members, the most n units that fit taken evenly round the venue (unit floor((u - 1) * total /
--     n) + 1 for u = 1 .. n);
--   - whole: a roof shape (LaserVenueShapes.Roof) at the venue level numbers its spokes round its drawers, so it is drawn
--     by its whole core or not at all; fit takes all its members or none, any other shape's thinned evenly;
--   - a pool is a set of lasers a slot's layers may use: groupsFrom the lasers of count neighbour groups from the group
--     at place first in azimuth order round (layout.groupOrder); within a shape's members inside a pool (all of them for
--     a whole-core shape or no pool), in their order.
-- API:
--   LaserFit.units(layout, members) -> { { number } }
--   LaserFit.thin(layout, members, count) -> { number }
--   LaserFit.whole(level, shape) -> boolean
--   LaserFit.fit(layout, level, shape, members, count) -> { number }
--   LaserFit.groupsFrom(layout, first, count) -> Pool
--   LaserFit.within(found, pool) -> { number }
-- Pure: no Roblox API, no Kit. Allocation: each call builds its result (thin and fit may return members itself).
-- State: none. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserFit. Mirror of
-- studio/club/client/Show/Laser/LaserFit.luau. Test: studio/club/tests/show/laser_fit.luau.
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")
local LaserVenueShapes = require("./LaserVenueShapes")

type Layout = LaserField.Layout

-- the lasers a slot's layers may use, as a set; nil for every laser
export type Pool = { [number]: boolean }

local LEVEL = LaserNames.Level

local LaserFit = {}

function LaserFit.units(layout: Layout, members: { number }): { { number } }
	local inSet: { [number]: boolean } = {}
	for _, i in members do
		inSet[i] = true
	end
	local out: { { number } } = {}
	for _, i in members do
		local j = layout.partner[i]
		if j ~= nil and inSet[j] then
			if layout.primary[i] then
				table.insert(out, { i, j })
			end
		else
			table.insert(out, { i })
		end
	end
	return out
end

function LaserFit.thin(layout: Layout, members: { number }, count: number): { number }
	if #members <= count then
		return members
	end
	local all = LaserFit.units(layout, members)
	for n = #all, 1, -1 do
		local out: { number } = {}
		for u = 1, n do
			for _, i in all[math.floor((u - 1) * #all / n) + 1] do
				table.insert(out, i)
			end
		end
		if #out <= count then
			return out
		end
	end
	return {}
end

function LaserFit.whole(level: string, shape: string): boolean
	return level == LEVEL.Venue and LaserVenueShapes.Roof[shape :: LaserNames.Shape] == true
end

function LaserFit.fit(layout: Layout, level: string, shape: string, members: { number }, count: number): { number }
	if LaserFit.whole(level, shape) then
		return if #members <= count then members else {}
	end
	return LaserFit.thin(layout, members, count)
end

function LaserFit.groupsFrom(layout: Layout, first: number, count: number): Pool
	local order = layout.groupOrder
	local pool: Pool = {}
	for k = 0, math.min(count, #order) - 1 do
		for _, i in layout.groups[order[(first - 1 + k) % #order + 1]] do
			pool[i] = true
		end
	end
	return pool
end

function LaserFit.within(found: LaserDraw.Members, pool: Pool?): { number }
	if pool == nil or LaserFit.whole(found.level, found.shape) then
		return found.members
	end
	local out: { number } = {}
	for _, i in found.members do
		if pool[i] then
			table.insert(out, i)
		end
	end
	return out
end

return table.freeze(LaserFit)
