--!strict
-- General illumination only. Stations in upper GUST metres are set out in
-- clear bays between the existing pendants, task rails and ceiling features.
-- The height of a station is the exposed bottom face of the opal glass.
local Rooms = require("./ResidenceRooms")
local Layout = require("./ResidenceLayout")
local Ceilings = require("./ResidenceCeilingsPlan")
local R = Rooms.byId
local BOTH = table.freeze({ -1, 1 })
local BUTTON = 0.16 -- spun bronze radius
local DROP = 0.14 -- depth from finished lining to lens
local REACH = 11.4 -- overlap light from adjacent bays before the edge of the beam
local HALL_REACH = 15 -- the high lanterns also serve the floor outside the balcony
local ANGLE = 155 -- wide downlight for corners and circulation

export type Station = { u: number, v: number, top: number, h: number, radius: number, reach: number }
export type Group = { name: string, stations: { Station } }
local function group(groups: { Group }, name: string): { Station }
	local stations: { Station } = {}
	table.insert(groups, { name = name, stations = stations })
	return stations
end

local function button(stations: { Station }, u: number, v: number, top: number)
	table.insert(stations, { u = u, v = v, top = top, h = top - DROP, radius = BUTTON, reach = REACH })
end

-- Absolute stations on the reflected ceiling plan. Keep an independent
-- fitting in each enclosed toilet, shower, call booth and service store.
type Rows = { { number } }
local BAYS: { [string]: Rows } = table.freeze({
	P01 = { { 32.6, 6.8 } },
	P02 = { { 50, 11.9 }, { 59.5, 11.9 }, { 49.5, 17.5 }, { 55.5, 17.5 } },
	P03 = { { 61.7, 21.7 } },
	P04 = { { 51.4, 20.3 } },
	-- Split either side of the diagonal chamber and the bed canopy.
	P05 = { { 49.5, 31 }, { 55, 28 }, { 61, 29 }, { 57, 32.8 }, { 55, 39 }, { 49.5, 42 }, { 48.3, 37.5 } },
	P08 = { { 20, 41.6 }, { 25, 41.6 } },
	P09 = { { 20, 36 }, { 25, 36 } },
	P10 = { { 30.85, 35.5 }, { 34.5, 35.5 }, { 32.8, 40 } },
	P11 = { { 20.8, 27.3 }, { 26.2, 27.3 } },
	P12 = { { 30.5, 28.4 }, { 34.9, 28.4 } },
	P15 = { { 32.6, 15.5 } },
	Q01 = { { -58, 19 }, { -54, 26 }, { -60.5, 26 }, { -48.6, 19.5 }, { -49.8, 23.6 }, { -48.6, 27 } },
	Q02 = { { -32, 30 }, { -23, 30 }, { -26.5, 38 }, { -20.2, 38 } },
	Q03 = { { -34, 13 }, { -34, 20 } },
	Q04 = { { -55, 33.5 }, { -49.6, 39 } },
	Q05 = { { -55, 6.5 }, { -55, 13.5 } },
	A06 = { { 53, 3.5 }, { 53, -3.5 }, { 60, 3.5 }, { 60, -3.5 } },
	A07 = { { 32.6, -4 }, { 32.6, -6 }, { 35.25, -3.6 } },
	A07B = { { 38, -4 } },
	S01 = { { 51, -20 }, { 58, -20 }, { 51, -12 }, { 58, -12 } },
	S02 = { { 50, -31 }, { 57, -28 }, { 61, -32 }, { 50, -42 }, { 53, -41 } },
	S03 = { { 34, -18 }, { 34, -12 } },
	S04 = { { -36, -8 }, { -29.3, -8 } },
	S05 = { { 23, -26 }, { 28, -26 }, { 34, -26 } },
	S06 = { { 33.5, -35 } },
	S07 = { { 24.5, -35 } },
	-- Follow the dry side of the pool. Keep the hanging line clear
	-- of both the slatted soffit and the transfer pier.
	W01 = {
		{ -57, -29 },
		{ -50, -28 },
		{ -42, -28 },
		{ -34, -28 },
		{ -50, -36 },
		{ -46, -37 },
		{ -38, -37 },
		{
			-34,
			-35,
		},
	},
	W02 = { { -59, -8 }, { -52, -8 }, { -59, -16 }, { -52, -16 }, { -55, -21 } },
	W03 = { { -38, -17.5 }, { -37, -19.8 }, { -34.3, -21.8 }, { -32, -17.3 } },
	W04 = { { -32.1, -20.9 }, { -29.9, -20.9 } },
	W05 = { { -37.8, -22.4 } },
	W06 = { { -23.4, -25 } },
	H01 = { { -6, -24.8 } },
	H02 = { { 8, -35 } },
	H03 = { { 23, -43 }, { 23, -40.5 } },
	H04 = { { 6, -43 }, { 6, -40.5 } },
	H05 = { { 33, -41.2 } },
	H06 = { { -31.5, -14.5 } },
	H06B = { { -26, -33 }, { -21, -33 } },
	H07 = { { -32, -41 }, { -28, -38.5 }, { -21.5, -39.5 } },
	H09 = { { -32.5, 39.2 } },
	H10 = { { -7.1, -39.2 } },
})

local function rooms(groups: { Group }, lining: number)
	for _, r in Rooms.list do
		if r == R.P06 or r == R.P07 then
			continue -- included in the primary chamber group
		end
		local stations = group(groups, r.id)
		local top = r.ceiling - lining
		if r == R.P13 or r == R.P14 then
			local side = math.sign(r.u0)
			button(stations, side * 9.6, 30.5, top)
			button(stations, side * 5.5, 31, top)
			for _, v in { 36, 43 } do
				button(stations, (r.u1 + r.u0) / 2, v, top)
			end
		elseif r == R.H08 then
			-- Between successive task lights, on the south side of the rail.
			for i = 1, 9 do
				button(stations, r.u0 + (r.u1 - r.u0) * i / 10, r.v0 + 1, top)
			end
		else
			for _, p in assert(BAYS[r.id], `ResidenceLightPlan: missing room {r.id}`) do
				button(stations, p[1], p[2], top)
			end
		end
	end
end

local function galleries(groups: { Group }, l: Layout.Layout, lining: number)
	local stations = group(groups, "Gallery")
	local top = Rooms.galleryCeiling
	for _, field in Ceilings.returns() do
		local w, d = field.u1 - field.u0, field.v1 - field.v0
		local count = math.ceil(math.max(w, d) / l.AxisWidth)
		-- Alternate with the strip lights on the lined return.
		for i = 2, count, 2 do
			local t = (i - 0.5) / count
			button(
				stations,
				field.u0 + w * (if w > d then t else 0.5),
				field.v0 + d * (if w > d then 0.5 else t),
				top - lining
			)
		end
	end
	-- Inner promenade. Place a second, parallel row outside the oak spine.
	for _, s in BOTH do
		for _, v in { -8, 0, 8 } do
			button(stations, s * (l.Gallery[3][1] - 0.8), v, top)
		end
		for _, u in { -15, -7, 0, 7, 15 } do
			button(stations, u, s * (l.Gallery[5][2] - 0.8), top)
		end
		for _, hand in BOTH do
			button(stations, hand * 22, s * 16, top)
		end
	end
	-- Unlined courts between room ends, in the aisles either side of
	-- the piers and at the changes of direction on the outer walk.
	local function row(v: number, us: { number })
		for _, u in us do
			button(stations, u, v, top)
		end
	end
	row(1.5, { -57, -49, -41, -33, 33, 41, 48 })
	row(7, { -43, -34, -28, 42 })
	row(-6, { -43, 43 })
	row(12, { -39, -45, 39, 45 })
	row(-12, { -39, -45, 39, 45 })
	row(19, { -42, 42 })
	row(-20, { -43, 42 })
	row(22, { 33 })
	row(26, { -32, -22, -13, -5, 5, 13, 42 })
	row(-25, { -30, -15, -1, 7, 15, 42 })
	row(29, { -42 })
	row(-30, { -30, 42 })
	row(32, { 21, 28, 34 })
	row(-32, { -12, 12 })
	row(-35, { 1.2, 16.8 })
	row(38, { 1.2, 16.8, 28 })
	row(42, { -42, -14, 14, 42 })
	row(-42, { -43, -14, 14, 42 })
	row(46, { 0 })
	row(-45, { -50 })
	row(45, { -50 })
	for _, side in BOTH do
		button(stations, -61, side * 31, top)
		button(stations, -55, side * 38, top)
	end
end

local function hall(groups: { Group }, l: Layout.Layout, coffer: number)
	local core, ring = l.Core, l.Ring
	local lobby = group(groups, "Arrival")
	-- Mount over the returns, clear of lift headers and central diffusers.
	for _, v in BOTH do
		for _, u in { -5, 0, 5 } do
			button(lobby, u, v * (core.corridorHalfV + core.portalHalfV) / 2, core.corridorTop)
		end
	end
	local lower = group(groups, "Balcony")
	local lanterns = group(groups, "GrandHall")
	local function hang(u: number, v: number, top: number)
		table.insert(lanterns, { u = u, v = v, top = top, h = l.ArtTop, radius = 0.48, reach = HALL_REACH })
	end
	for _, side in BOTH do
		for _, u in { -7, 0, 7 } do
			button(lower, u, side * (core.halfV + ring.halfV) / 2, ring.bottom)
		end
		for _, sign in BOTH do
			button(lower, side * (core.halfU + ring.halfU) / 2, sign * 4.5, ring.bottom)
			-- Centre bays of the crossed coffers, either side of the stairs.
			hang(side * (l.Hall[3][1] - l.HallWall + core.halfU) / 2, sign * 4, l.Ceiling - coffer)
			hang(sign * 3.5, side * (l.Hall[5][2] - l.HallWall + core.halfV) / 2, l.Ceiling - coffer)
			hang(side * 18, sign * 9, l.Ceiling)
			hang(side * 10.5, sign * 15, l.Ceiling)
		end
	end
end

local function make(l: Layout.Layout, lining: number, coffer: number): { Group }
	local groups: { Group } = {}
	rooms(groups, lining)
	galleries(groups, l, lining)
	hall(groups, l, coffer)
	return groups
end
return table.freeze({ make = make, angle = ANGLE })
