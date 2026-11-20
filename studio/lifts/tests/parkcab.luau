-- Offline test for the park lift's moving cab (brief 82 item 1 and 7: ParkCab.layout and swept): the cab's swept box,
-- from the park stop's level up to 151's, overlaps no hall.tower row of the hall table
-- (tools/rs/seoul-facades/data/hall_pieces.json) but the two fixed cabs' floor plates and ceiling panels it replaces, the
-- landing leaves standing in the glass planes the cab's own leaves and walls stay inside. ROWS is that table's extract:
-- every hall.tower row whose centre lies within a stud or so of the shaft's plan box (x 103 to 113.5, z -123 to -114),
-- as { class, x, y, z, sx, sy, sz } in the table's frame (x east, z south, y up, a box's centre and size). The cab is laid
-- out on Kit.Lifts.Park's values and the table's door spans (read from the landing leaves' rows); the table's frame
-- becomes plate terms by the plate's corner (K.PLATE_X0, K.PLATE_Z1), and the levels stay as y: a plate z is y less
-- Kit.Y0, an offset that moves no overlap. Plan.luau and Kit.luau are passed in as source text (as liftfields.luau
-- does). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/lifts/tests/parkcab.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LiftGeometry = require("../LiftGeometry")
local ParkCab = require("../ParkCab")
local LiftFixture = require("./LiftFixture")

local planSrc, kitSrc = ...
assert(planSrc ~= nil and kitSrc ~= nil, "pass Plan.luau and Kit.luau source (see the header)")
local F = LiftFixture.new(planSrc, kitSrc)
local KIT = F.KIT
local Axis = LiftGeometry.Axis

-- the table's K.PLATE_X0 (negated) and K.PLATE_Z1: plate x is x + PLATE_DX, plate y is PLATE_Y1 - z
local PLATE_DX, PLATE_Y1 = 68, 134
-- the cabs' levels (the table's K.MAIN_FLOOR and K.COURSE_Y1) and the door height (Plan.LIFT_DOOR_H)
local MAIN_Y, COURT_Y = 2032, 2001.2
local DOOR_H = F.PLAN.LIFT_DOOR_H
local EPS = 1e-6 -- the rows' float sums

local ROWS = {
	{ "shaftpost", 104.1, 2023.55, -122.6, 0.8, 44.9, 0.8 },
	{ "shaftpost", 112.3, 2023.55, -122.6, 0.8, 44.9, 0.8 },
	{ "shaftpost", 104.1, 2023.55, -114.4, 0.8, 44.9, 0.8 },
	{ "shaftpost", 112.3, 2023.55, -114.4, 0.8, 44.9, 0.8 },
	{ "shaftring", 108.2, 2011, -122.6, 7.4, 0.6, 0.6 },
	{ "shaftring", 108.2, 2031.3, -122.6, 7.4, 1, 0.6 },
	{ "shaftring", 108.2, 2041.8, -122.6, 7.4, 0.6, 0.6 },
	{ "shaftring", 108.2, 2045.6, -122.6, 7.4, 0.8, 0.6 },
	{ "shaftglass", 105.1, 2005.9, -122.6, 1.2, 9.6, 0.2 },
	{ "shaftglass", 111.3, 2005.9, -122.6, 1.2, 9.6, 0.2 },
	{ "shaftglass", 108.2, 2010.4, -122.6, 5, 0.6, 0.2 },
	{ "cab", 108.2, 2009.9, -122.6, 5, 0.4, 0.4 },
	{ "liftleaf", 106.95, 2005.45, -122.6, 2.5, 8.5, 0.2 },
	{ "liftleaf", 109.45, 2005.45, -122.6, 2.5, 8.5, 0.2 },
	{ "shaftglass", 108.2, 2021.05, -122.6, 7.4, 19.5, 0.2 },
	{ "shaftglass", 108.2, 2036.65, -122.6, 7.4, 9.7, 0.2 },
	{ "shaftglass", 108.2, 2043.65, -122.6, 7.4, 3.1, 0.2 },
	{ "shaftring", 108.2, 2011, -114.4, 7.4, 0.6, 0.6 },
	{ "shaftring", 108.2, 2031.3, -114.4, 7.4, 1, 0.6 },
	{ "shaftring", 108.2, 2041.8, -114.4, 7.4, 0.6, 0.6 },
	{ "shaftring", 108.2, 2045.6, -114.4, 7.4, 0.8, 0.6 },
	{ "shaftglass", 108.2, 2005.9, -114.4, 7.4, 9.6, 0.2 },
	{ "shaftglass", 108.2, 2021.05, -114.4, 7.4, 19.5, 0.2 },
	{ "shaftglass", 108.2, 2036.65, -114.4, 7.4, 9.7, 0.2 },
	{ "shaftglass", 108.2, 2043.65, -114.4, 7.4, 3.1, 0.2 },
	{ "shaftring", 104.1, 2011, -118.5, 0.6, 0.6, 7.4 },
	{ "shaftring", 104.1, 2031.3, -118.5, 0.6, 1, 7.4 },
	{ "shaftring", 104.1, 2041.8, -118.5, 0.6, 0.6, 7.4 },
	{ "shaftring", 104.1, 2045.6, -118.5, 0.6, 0.8, 7.4 },
	{ "shaftglass", 104.1, 2005.9, -118.5, 0.2, 9.6, 7.4 },
	{ "shaftglass", 104.1, 2021.05, -118.5, 0.2, 19.5, 7.4 },
	{ "shaftglass", 104.1, 2036.65, -118.5, 0.2, 9.7, 7.4 },
	{ "shaftglass", 104.1, 2043.65, -118.5, 0.2, 3.1, 7.4 },
	{ "shaftring", 112.3, 2011, -118.5, 0.6, 0.6, 7.4 },
	{ "shaftring", 112.3, 2031.3, -118.5, 0.6, 1, 7.4 },
	{ "shaftring", 112.3, 2041.8, -118.5, 0.6, 0.6, 7.4 },
	{ "shaftring", 112.3, 2045.6, -118.5, 0.6, 0.8, 7.4 },
	{ "shaftglass", 112.3, 2005.9, -118.5, 0.2, 9.6, 7.4 },
	{ "shaftglass", 112.3, 2021.05, -118.5, 0.2, 19.5, 7.4 },
	{ "shaftglass", 112.3, 2036.65, -121.6, 0.2, 9.7, 1.2 },
	{ "shaftglass", 112.3, 2036.65, -115.4, 0.2, 9.7, 1.2 },
	{ "shaftglass", 112.3, 2041.2, -118.5, 0.2, 0.6, 5 },
	{ "cab", 112.3, 2040.7, -118.5, 0.4, 0.4, 5 },
	{ "liftleaf", 112.3, 2036.25, -119.75, 0.2, 8.5, 2.5 },
	{ "liftleaf", 112.3, 2036.25, -117.25, 0.2, 8.5, 2.5 },
	{ "shaftglass", 112.3, 2043.65, -118.5, 0.2, 3.1, 7.4 },
	{ "cab", 108.2, 2001.15, -118.5, 7.4, 0.1, 7.4 },
	{ "cab", 108.2, 2031.9, -118.5, 7.4, 0.2, 7.4 },
	{ "cablight", 108.2, 2011.4, -118.5, 7.4, 0.2, 7.4 },
	{ "cablight", 108.2, 2042.2, -118.5, 7.4, 0.2, 7.4 },
}

type Box = ParkCab.Box

-- a row's plate box
local function plate(row: { any }): Box
	local x, y, z, sx, sy, sz = row[2], row[3], row[4], row[5], row[6], row[7]
	return {
		x0 = x - sx / 2 + PLATE_DX,
		x1 = x + sx / 2 + PLATE_DX,
		y0 = PLATE_Y1 - (z + sz / 2),
		y1 = PLATE_Y1 - (z - sz / 2),
		z0 = y - sy / 2,
		z1 = y + sy / 2,
	}
end

-- whether two boxes share volume (touching faces do not)
local function overlap(a: Box, b: Box): boolean
	return a.x0 < b.x1 and b.x0 < a.x1 and a.y0 < b.y1 and b.y0 < a.y1 and a.z0 < b.z1 and b.z0 < a.z1
end

F.test("the moving cab's swept box overlaps no hall.tower row but the fixed cabs' plates and lights", function()
	-- the cab floor's footprint: the floor plate rows' (the 7.4 square cab rows)
	local footprint: Box? = nil
	local leaves: { Box } = {}
	for _, row in ROWS do
		if row[1] == "cab" and row[5] == row[7] then
			footprint = plate(row)
		elseif row[1] == "liftleaf" then
			table.insert(leaves, plate(row))
		end
	end
	local f = footprint :: Box
	local inner = { f.x0, f.y0, f.x1, f.y1 }
	-- each stop's door: its leaves' extent along the wall, the wall its leaves stand on (the one the footprint's
	-- middle is furthest from)
	local mx, my = (f.x0 + f.x1) / 2, (f.y0 + f.y1) / 2
	local doors: { [string]: LiftGeometry.Door } = {}
	local function doorOf(onLevel: number): LiftGeometry.Door
		local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
		for _, b in leaves do
			if math.abs(b.z0 - onLevel) < EPS then
				lo[1], lo[2] = math.min(lo[1], b.x0), math.min(lo[2], b.y0)
				hi[1], hi[2] = math.max(hi[1], b.x1), math.max(hi[2], b.y1)
			end
		end
		local dx, dy = (lo[1] + hi[1]) / 2 - mx, (lo[2] + hi[2]) / 2 - my
		local k = if math.abs(dy) > math.abs(dx) then 2 else 1
		local d = if k == 1 then dx else dy
		local w = 3 - k
		return {
			axis = if k == 1 then Axis.X else Axis.Y,
			face = if d > 0 then hi[k] else lo[k],
			inward = if d > 0 then 1 else -1,
			a0 = lo[w],
			a1 = hi[w],
			mid = (lo[w] + hi[w]) / 2,
			x = (lo[k] + hi[k]) / 2,
		}
	end
	doors[KIT.Lifts.Park.MAIN] = doorOf(MAIN_Y)
	doors[KIT.Lifts.Park.COURT] = doorOf(COURT_Y)
	local pieces = ParkCab.layout(KIT.Lifts.Park, inner, MAIN_Y, doors, DOOR_H)
	-- the floor, the ceiling, the two blind walls and, on each door's face, two jambs, a head and two leaves
	F.eq(#pieces, 2 + 2 + 2 * 5, "the cab's parts")
	local sweep = ParkCab.swept(pieces, MAIN_Y - COURT_Y)
	local replaced = 0
	for _, row in ROWS do
		local b = plate(row)
		if row[1] == "cablight" or (row[1] == "cab" and row[5] == row[7]) then
			replaced += 1
		elseif overlap(sweep, b) then
			error(string.format("%s at x %s y %s z %s is in the cab's swept box", row[1], row[2], row[3], row[4]))
		end
	end
	F.eq(replaced, 4, "the fixed cab plates and lights skipped")
	-- not vacuous: the swept box does reach each fixed cab plate
	for _, row in ROWS do
		if row[1] == "cab" and row[5] == row[7] then
			F.eq(overlap(sweep, plate(row)), true, "the swept box reaches the cab plate at y " .. row[3])
		end
	end
end)

F.finish()
