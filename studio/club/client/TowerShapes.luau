--!strict
-- The stadium's tower shapes (brief 46 item 64): where a truss tower's laser aims while the towers draw a shape on each
-- other. Each lens fires across the ring at the tower a rotation step away, at that tower's column nearest the lens, with a
-- still fan of beams evenly up the column's top share. The aim is direct, not through a class's scan window. Pure Luau,
-- no Roblox API: values are passed in, and world terms are the Seoul data's: X = x, Z = -y, Y = Root.z + z.
--   TowerShapes.target(index, offset, count) -> number
--     the Index of the tower offset steps round a ring of count towers from tower index
--   TowerShapes.column(pylons, index, offset, planX, planY) -> Column?
--     the column of tower index's target nearest the plan point; nil when pylons has no such tower or it has no columns
--   TowerShapes.low(values, base, wall, top) -> number
--     the fan's low end on a column whose top is at top, on a tower standing at base: values.topShare of the height from
--     base, measured down from top, held at wall, the plan's Production.LaserWall.Z, the lowest a stadium laser fires
--   TowerShapes.height(values, base, wall, top, k, n) -> number
--     beam k of n's plan z, evenly from the low end (beam 1) to top (beam n)
--   TowerShapes.aim(fromX, fromY, fromZ, column, worldY, past) -> (x, y, z, reach)
--     the world unit direction from a world point to the column's axis at the world height, and the beam's longest length:
--     the distance plus past
-- Values.perTower is SeoulRoom's, which gives that many of each tower's lasers a shape to draw.
-- Allocation: none. State: none. Kit values: hanmadang.Show.TowerShapes (Values). ModuleScript at
-- ReplicatedStorage.DalbitClub.TowerShapes. Mirror of studio/club/client/TowerShapes.luau.
-- Test: studio/club/tests/show/tower_shapes.luau.
local LaserScan = require("./LaserScan")

export type Column = LaserScan.Column
export type Pylon = LaserScan.Pylon
export type Values = { topShare: number, past: number, perTower: number }

local TowerShapes = {}

function TowerShapes.target(index: number, offset: number, count: number): number
	return (index - 1 + offset) % count + 1
end

function TowerShapes.column(pylons: { Pylon }, index: number, offset: number, planX: number, planY: number): Column?
	local pylon: Pylon? = pylons[TowerShapes.target(index, offset, #pylons)]
	if pylon == nil then
		return nil
	end
	local nearest: Column? = nil
	local best = math.huge
	for _, column in pylon.Columns do
		local dx, dy = column.x - planX, column.y - planY
		local d = dx * dx + dy * dy
		if d < best then
			nearest, best = column, d
		end
	end
	return nearest
end

function TowerShapes.low(values: Values, base: number, wall: number, top: number): number
	return math.max(wall, top - values.topShare * (top - base))
end

function TowerShapes.height(values: Values, base: number, wall: number, top: number, k: number, n: number): number
	local low = TowerShapes.low(values, base, wall, top)
	local across = if n > 1 then (k - 1) / (n - 1) else 1 / 2
	return low + (top - low) * across
end

function TowerShapes.aim(
	fromX: number,
	fromY: number,
	fromZ: number,
	column: Column,
	worldY: number,
	past: number
): (number, number, number, number)
	local run = math.sqrt((column.x - fromX) ^ 2 + (column.y + fromZ) ^ 2)
	local rise = worldY - fromY
	local x, y, z = LaserScan.direction(LaserScan.bearing(fromX, fromZ, column.x, column.y), math.atan2(rise, run))
	return x, y, z, math.sqrt(run * run + rise * rise) + past
end

return table.freeze(TowerShapes)
