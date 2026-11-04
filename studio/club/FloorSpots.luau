--!strict
-- A venue's dancing spots on a ring floor (brief 42 answer 39 item 8): the stadium's form, an annulus round its stage
-- platform with compound boxes cut out. ECLIPSE keeps its oval pit spots through ClubSpots. Pure: no Roblox API, no
-- Kit, no state; points are plan points { x, y, z } (z the height), and the caller passes the floor (the venue plan's
-- Floor), the spacing and the inset (Kit.ClubLife.SpotSpacing and Kit.ClubLife.SpotInset), so the offline tests
-- (studio/club/tests/crowdflow.luau) drive it.
--
--   FloorSpots.ring(floor, spacing, inset) -> { Point }
--       -- the spots on a spacing grid from floor.Centre (plan x and y), at floor.Z: every spot at least InnerR + inset
--       -- and at most OuterR - inset from the centre, and outside every exclusion box grown by inset on each side
--       -- (boxes test plan x and y only); in a fixed order, nearest the centre first, then by angle anticlockwise
--       -- from plan +x; empty when spacing is not positive or the inset leaves no ring (the caller warns)
-- Mirror of studio/club/FloorSpots.luau in the project folder.

local FloorSpots = {}

export type Point = { x: number, y: number, z: number }
export type Box = { min: Point, max: Point }
export type Floor = {
	Centre: Point,
	InnerR: number,
	OuterR: number,
	Z: number,
	Exclusions: { Box },
}

type Cell = { i: number, j: number, r2: number, angle: number }

local TURN = 2 * math.pi

local function excluded(x: number, y: number, boxes: { Box }, inset: number): boolean
	for _, box in boxes do
		local x0, x1 = math.min(box.min.x, box.max.x) - inset, math.max(box.min.x, box.max.x) + inset
		local y0, y1 = math.min(box.min.y, box.max.y) - inset, math.max(box.min.y, box.max.y) + inset
		if x >= x0 and x <= x1 and y >= y0 and y <= y1 then
			return true
		end
	end
	return false
end

local function before(a: Cell, b: Cell): boolean
	if a.r2 ~= b.r2 then
		return a.r2 < b.r2
	end
	return a.angle < b.angle
end

function FloorSpots.ring(floor: Floor, spacing: number, inset: number): { Point }
	local inner, outer = floor.InnerR + inset, floor.OuterR - inset
	if spacing <= 0 or outer < inner then
		return {}
	end
	local cx, cy = floor.Centre.x, floor.Centre.y
	local reach = math.floor(outer / spacing)
	local cells: { Cell } = {}
	for i = -reach, reach do
		for j = -reach, reach do
			local dx, dy = i * spacing, j * spacing
			local r2 = dx * dx + dy * dy
			if
				r2 >= inner * inner
				and r2 <= outer * outer
				and not excluded(cx + dx, cy + dy, floor.Exclusions, inset)
			then
				table.insert(cells, { i = i, j = j, r2 = i * i + j * j, angle = math.atan2(j, i) % TURN })
			end
		end
	end
	table.sort(cells, before)
	local out: { Point } = table.create(#cells)
	for _, c in cells do
		table.insert(out, { x = cx + c.i * spacing, y = cy + c.j * spacing, z = floor.Z })
	end
	return out
end

return table.freeze(FloorSpots)
