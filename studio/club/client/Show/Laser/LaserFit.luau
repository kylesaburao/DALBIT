--!strict
-- LaserFit: how the laser engine (LaserPlan) fits a shape's members to a budget and a pool (brief 51 items 17 and 22,
-- brief 55 item 18). The rule, with no random draw:
--   - units: the members as units round the venue, a mirrored pair together (layout.partner, the pair's primary first),
--     else one laser, in the members' order;
--   - thin: at most count members, the most n units that fit taken evenly round the venue (unit floor((u - 1) * total
--     / n) + 1 for u = 1 .. n);
--   - turns (brief 55 item 33): thinned lasers take turns. A compile's Turns record counts, per thinning problem (the
--     candidate members and the count), how many runs have kept each unit; a run (newRun at each change of a stretch's
--     shapes) holds one set per problem. A new run takes, for each of the n even places in turn, of the units not yet
--     taken the one kept fewest times, the first at or after its place round the venue: so each run keeps the units
--     kept least, still spread round the venue, and every unit stays within one of every other however many runs a
--     track holds. Its first run is the even set. No turns record: the even set;
--   - whole: a roof shape (LaserVenueShapes.Roof) at the venue level numbers its spokes round its drawers, so it is drawn
--     by its whole core or not at all; fit takes all its members or none, any other shape's thinned evenly;
--   - a pool is a set of lasers a slot's layers may use: groupsFrom the lasers of count neighbour groups from the group
--     at place first in azimuth order round (layout.groupOrder); within a shape's members inside a pool (all of them for
--     a whole-core shape or no pool), in their order.
-- API:
--   LaserFit.units(layout, members) -> { { number } }
--   LaserFit.turns() -> Turns                     a compile's turns record, no run thinned yet
--   LaserFit.copy(turns) -> Turns                 a copy of a turns record as it stands (a run built again from it)
--   LaserFit.newRun(turns)                        starts a run: the next thinning of each problem takes its next set
--   LaserFit.thin(layout, members, count, turns?) -> { number }
--   LaserFit.whole(level, shape) -> boolean
--   LaserFit.fit(layout, level, shape, members, count, turns?) -> { number }
--   LaserFit.groupsFrom(layout, first, count) -> Pool
--   LaserFit.within(found, pool) -> { number }
-- Pure: no Roblox API, no Kit. Allocation: each call builds its result (thin and fit may return members itself); a
-- thinning with turns builds its problem's key. State: none here; a Turns record is its caller's, one per compile. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserFit. Mirror of
-- studio/club/client/Show/Laser/LaserFit.luau. Test: studio/club/tests/show/laser_fit.luau.
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")
local LaserVenueShapes = require("./LaserVenueShapes")

type Layout = LaserField.Layout

-- the lasers a slot's layers may use, as a set; nil for every laser
export type Pool = { [number]: boolean }
-- a compile's turns (the header): per thinning problem (its key), how many runs kept each unit, and the members this
-- run holds
export type Turns = { kept: { [string]: { number } }, held: { [string]: { number } } }

local LEVEL = LaserNames.Level
-- a thinning problem's key: its candidate members in order, and its count
local TURN_KEY = "%s/%d"
local MEMBER_SEP = ","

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

function LaserFit.turns(): Turns
	return { kept = {}, held = {} }
end

function LaserFit.copy(turns: Turns): Turns
	local kept: { [string]: { number } } = {}
	for key, counts in turns.kept do
		kept[key] = table.clone(counts)
	end
	return { kept = kept, held = table.clone(turns.held) }
end

function LaserFit.newRun(turns: Turns)
	table.clear(turns.held)
end

-- the units at n even places round the venue (the header's turn-0 rule): unit floor((u - 1) * total / n) + 1
local function evenUnits(total: number, n: number): { number }
	local out: { number } = {}
	for u = 1, n do
		out[u] = math.floor((u - 1) * total / n) + 1
	end
	return out
end

-- the units a new run takes (the header's turns): for each of n even places in turn, of the units not yet taken the one
-- kept fewest times so far, the first at or after its place round the venue
local function turnUnits(kept: { number }, total: number, n: number): { number }
	local taken: { [number]: boolean } = {}
	local out: { number } = {}
	for u, place in evenUnits(total, n) do
		local best, bestKept = place, math.huge
		for step = 0, total - 1 do
			local unit = (place - 1 + step) % total + 1
			if not taken[unit] and kept[unit] < bestKept then
				best, bestKept = unit, kept[unit]
			end
		end
		taken[best] = true
		out[u] = best
	end
	return out
end

-- the members of these units, in the units' order
local function membersOf(all: { { number } }, picked: { number }): { number }
	local out: { number } = {}
	for _, unit in picked do
		for _, i in all[unit] do
			table.insert(out, i)
		end
	end
	return out
end

function LaserFit.thin(layout: Layout, members: { number }, count: number, turns: Turns?): { number }
	if #members <= count then
		return members
	end
	local key = if turns ~= nil then string.format(TURN_KEY, table.concat(members, MEMBER_SEP), count) else ""
	if turns ~= nil and turns.held[key] ~= nil then
		return turns.held[key]
	end
	local all = LaserFit.units(layout, members)
	local kept: { number }? = nil
	if turns ~= nil then
		local held = turns.kept[key]
		if held == nil then
			held = table.create(#all, 0)
			turns.kept[key] = held
		end
		kept = held
	end
	for n = #all, 1, -1 do
		local picked: { number } = if kept ~= nil then turnUnits(kept, #all, n) else evenUnits(#all, n)
		local out = membersOf(all, picked)
		if #out <= count then
			if turns ~= nil and kept ~= nil then
				for _, unit in picked do
					kept[unit] += 1
				end
				turns.held[key] = out
			end
			return out
		end
	end
	return {}
end

function LaserFit.whole(level: string, shape: string): boolean
	return level == LEVEL.Venue and LaserVenueShapes.Roof[shape :: LaserNames.Shape] == true
end

function LaserFit.fit(
	layout: Layout,
	level: string,
	shape: string,
	members: { number },
	count: number,
	turns: Turns?
): { number }
	if LaserFit.whole(level, shape) then
		return if #members <= count then members else {}
	end
	return LaserFit.thin(layout, members, count, turns)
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
