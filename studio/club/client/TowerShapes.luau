--!strict
-- The stadium's tower shapes (brief 46 item 64): where a truss tower's laser aims while the towers draw a shape on each
-- other. Each lens fires across the ring at the tower a rotation step away, at that tower's column nearest the lens, with a
-- fan of beams up the column that the show's scan moves. The aim is direct, not through a class's scan window. Pure Luau,
-- no Roblox API: values are passed in, and world terms are the Seoul data's: X = x, Z = -y, Y = Root.z + z.
--   TowerShapes.target(index, offset, count) -> number
--     the Index of the tower offset steps round a ring of count towers from tower index
--   TowerShapes.column(pylons, index, offset, planX, planY) -> Column?
--     the column of tower index's target nearest the plan point; nil when pylons has no such tower or it has no columns
--   TowerShapes.low(values, wall) -> number
--     the plan z a fan's low end stands at: wall.Z (the plan's Production.LaserWall, the lowest a stadium laser fires), else
--     values.lowZ while the plan names no wall
--   TowerShapes.height(values, low, top, scan, k, n) -> number
--     beam k of n's plan z up a column whose top is at top: the fan spans values.fanShare of the height from low to top,
--     and scan (held to 0..1) places it there: at 0 beam 1 stands at low, at 1 beam n at top
--   TowerShapes.aim(fromX, fromY, fromZ, column, worldY, past) -> (x, y, z, reach)
--     the world unit direction from a world point to the column's axis at the world height, and the beam's longest length:
--     the distance plus past
-- Allocation: none. State: none. Kit values: hanmadang.Show.TowerShapes (Values). ModuleScript at
-- ReplicatedStorage.DalbitClub.TowerShapes. Mirror of studio/club/client/TowerShapes.luau.
-- Test: studio/club/tests/show/tower_shapes.luau.
local LaserScan = require("./LaserScan")

export type Column = LaserScan.Column
export type Pylon = LaserScan.Pylon
export type Values = { lowZ: number, fanShare: number, past: number }
export type Wall = LaserScan.Wall
-- a frame's shape (RoomTypes.LaserFrame.shape): the rotation step to the target, the level, white on a refire's onset, and
-- the fan's place up the tower
export type Shape = { offset: number, level: number, white: boolean, scan: number }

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

function TowerShapes.low(values: Values, wall: Wall?): number
	return if wall ~= nil then wall.Z else values.lowZ
end

function TowerShapes.height(values: Values, low: number, top: number, scan: number, k: number, n: number): number
	local share = values.fanShare
	local place = (1 - share) * math.clamp(scan, 0, 1)
	local across = if n > 1 then share * (k - 1) / (n - 1) else share / 2
	return low + (top - low) * (place + across)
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
