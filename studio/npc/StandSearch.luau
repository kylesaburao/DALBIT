--!strict
-- A standing place moved off a spot that has no room (a visit's bodyguard's stand at its table, LifeCelebParty), as a
-- pure rule over plan points, so the offline tests drive it. No Roblox API: the room check is passed in.
--
--   StandSearch.near(at, out, step, steps) -- the places tried round at, nearest first: at moved i steps along out
--                                          -- (a direction away from what it stands at, its length ignored) and j
--                                          -- steps across, i and j each -steps to steps, never at itself; equal
--                                          -- distances further out first, then the lower j
--   StandSearch.find(at, out, step, steps, isClear) -- the first of near's places whose isClear(p) is true, or nil
--   StandSearch.onLevel(y, level, step)    -- whether the floor found under a place, at height y, is the diners' own:
--                                          -- within step of level (the floor their seats are approached from)
--
-- A stand off a table's end, worked out from its seats, can fall on the table's top or on a patio heater beyond it
-- (a terrace grill seats its long sides only); a step out and across finds the floor beside it. A table's end against
-- a wall has no floor further out, so a step back along it and across finds the floor past its chairs; isClear keeps
-- the table and chairs themselves out, and onLevel the table's top: a step back can land on it, where a floor cast finds
-- the top and a body's room above it is clear.
-- Mirror of studio/npc/StandSearch.luau in the project folder.
local StandSearch = {}

export type Point = { number }

type Offset = { i: number, j: number, d: number }

function StandSearch.near(at: Point, out: Point, step: number, steps: number): { Point }
	local len = math.sqrt(out[1] ^ 2 + out[2] ^ 2)
	if len <= 0 or step <= 0 then
		return {}
	end
	local ox, oy = out[1] / len, out[2] / len
	-- across: out turned a quarter
	local ax, ay = -oy, ox
	local offsets: { Offset } = {}
	for i = -steps, steps do
		for j = -steps, steps do
			if i ~= 0 or j ~= 0 then
				table.insert(offsets, { i = i, j = j, d = math.sqrt(i * i + j * j) })
			end
		end
	end
	table.sort(offsets, function(a: Offset, b: Offset): boolean
		if a.d ~= b.d then
			return a.d < b.d
		end
		if a.i ~= b.i then
			return a.i > b.i
		end
		return a.j < b.j
	end)
	local list: { Point } = {}
	for _, o in offsets do
		table.insert(list, { at[1] + (ox * o.i + ax * o.j) * step, at[2] + (oy * o.i + ay * o.j) * step })
	end
	return list
end

function StandSearch.find(at: Point, out: Point, step: number, steps: number, isClear: (Point) -> boolean): Point?
	for _, p in StandSearch.near(at, out, step, steps) do
		if isClear(p) then
			return p
		end
	end
	return nil
end

function StandSearch.onLevel(y: number, level: number, step: number): boolean
	return math.abs(y - level) <= step
end

return table.freeze(StandSearch)
