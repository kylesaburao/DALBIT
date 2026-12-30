--!strict
-- Private wet room beyond the sleeping chamber. U,V in upper GUST metres.
-- The chamber lining belongs to the door package. New tile on the west
-- overlays the existing fabric, while both exterior runs sit on the shell.
local Rooms = require("./ResidenceRooms")
local Shell = require("./ResidenceShellPlan")
local Floors = require("./ResidenceFloorsPlan")
local SQRT = math.sqrt(2)
local BORDER = Rooms.wall / 2
local GAP = Floors.joint
local APPROACH = 1.2 -- unobstructed depth into the room from both jambs
local WC_DEPTH = 0.72 -- ResidencePlumbing.WC floor rectangle in metres

export type Tile = { u: number, v: number, endU: number, depth: number, slope: number }
type Run = { west: number, north: number, sum: number, difference: number }

-- The two oblique walls are perpendicular. Intersect their inset lines
-- with one another and the square returns, in order from the south point.
local function contour(r: Run, inset: number): Rooms.Polygon
	local west, north = r.west + inset, r.north - inset
	local sum, difference = r.sum - inset * SQRT, r.difference - inset * SQRT
	return {
		{ west, west - difference },
		{ (sum + difference) / 2, (sum - difference) / 2 },
		{ sum - north, north },
		{ west, north },
	}
end

-- Finish each row with one splayed cut. Retain a whole module plus the
-- offcut at the end rather than leaving a narrow strip at the mitre.
local function field(p: Rooms.Polygon): { Tile }
	local tiles: { Tile } = {}
	local module = 3 * Floors.stave
	local west = p[1][1]
	for i = 1, 2 do
		local a, b = p[i], p[i + 1]
		local slope = (b[1] - a[1]) / (b[2] - a[2])
		local rows = math.ceil((b[2] - a[2]) / module)
		local pitch = (b[2] - a[2]) / rows
		for row = 1, rows do
			local v = a[2] + pitch * (row - 0.5)
			local endU = a[1] + (v - a[2]) * slope
			local columns = math.max(1, math.floor((endU - west - pitch / 2) / module))
			for col = 1, columns do
				local last = col == columns
				table.insert(tiles, {
					u = west + (col - 1) * module + (if col == 1 then 0 else GAP / 2),
					v = v,
					endU = if last then endU else west + col * module - GAP / 2,
					depth = pitch - 2 * GAP,
					slope = if last then slope else 0,
				})
			end
		end
	end
	return tiles
end

local function make(reveal: number)
	local tip = Rooms.sleep[3]
	local opening = Shell.chamber()
	local lining = 1.5 * reveal
	local wall = {
		west = tip[1] + Rooms.wall / 2 + lining,
		north = Rooms.innerGlass[5][2] - Rooms.wall,
		sum = opening.endB[1] + opening.endB[2],
		difference = tip[1] - tip[2] - (Rooms.wall / 2 + lining) * SQRT,
	}
	local faces = contour(wall, reveal)
	local west, north = faces[4][1], faces[4][2]
	local a, b = faces[2], faces[3]
	-- The WC return stays behind the near jamb. Its open end faces the
	-- linen press, leaving a full door width to turn into the alcove.
	local screenU = opening.f[1] - APPROACH / SQRT - Rooms.wall
	local back = screenU - wall.difference + Rooms.wall
	local endV = back + 1.54
	local showerU = b[1] - Rooms.wall / 2
	local showerV = north - 2.05
	local pressV = endV + reveal + Rooms.doorMin
	local wallLine = contour(wall, reveal / 2)
	return {
		lining = { wallLine[2], wallLine[3], wallLine[4], wallLine[1] },
		faces = faces,
		border = contour(wall, BORDER / 2),
		tiles = field(contour(wall, BORDER)),
		vanity = { u = (a[1] + b[1]) / 2, v = (a[2] + b[2]) / 2, width = 3.12, depth = 0.68, yaw = 135 },
		shower = { u = showerU, v = showerV, head = (west + showerU) / 2 },
		press = { start = pressV, stop = showerV - Rooms.wall, depth = 0.48 },
		wc = {
			u = (west + screenU) / 2,
			back = back,
			v = back + WC_DEPTH / 2,
			front = back + WC_DEPTH,
			screenU = screenU,
			endV = endV,
			startV = screenU - wall.difference,
		},
	}
end

export type Drawing = typeof(make(0))
return table.freeze({ make = make, approach = APPROACH, border = BORDER, top = Floors.top + GAP })
