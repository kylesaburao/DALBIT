--!strict
-- Loose equipment and support points, upper GUST metres. The service and
-- wellness fit-outs are installed separately. Their private station offsets
-- below are measurements of the saved furniture, independent of Detail.
local Rooms = require("./ResidenceRooms")
local R = Rooms.byId

export type Station = { u: number, v: number, width: number, depth: number, top: number }
local function station(u: number, v: number, width: number, depth: number, top: number): Station
	return table.freeze({ u = u, v = v, width = width, depth = depth, top = top })
end

-- Leave a clear aisle on each side of the rowing mat. The south edge
-- finishes before the movement bay and the north stays below the gym door.
local gym = R.W02
local beltEdge, benchEdge = gym.u0 + 4.1, gym.u1 - 3.21
local rower = station((beltEdge + benchEdge) / 2, gym.v0 + 10.8, 1.14, 3, 0.022)

-- Pool drums sit midway between each pair of loungers. The linen press
-- occupies the centre of the same strip, set back from the footrests.
local function deck(left: number, right: number)
	local v = R.W01.v1 - 1.5
	return table.freeze({
		drums = table.freeze({ left + 4.1, right - 4.1 }),
		halfPitch = 1.1,
		v = v,
		drumRadius = 0.31,
		drumTop = 0.4,
		press = station((left + right) / 2, v + 0.52, 3.4, 0.8, 0.9),
	})
end

-- Hardware and vessels on the drum. Radius includes the coasters.
local cups = table.freeze({
	table.freeze({ du = -0.127, dv = -0.074 }),
	table.freeze({ du = 0.127, dv = -0.074 }),
})

local function middle(r: Rooms.Room): number
	return (r.u0 + r.u1) / 2
end

local laundry, linen, shop, av = R.H02, R.H03, R.H05, R.H06
local shelves = table.freeze({
	[R.H01.id] = station(R.H01.u0 + 1.45, R.H01.v1 - 0.59, 2.35, 0.58, 1.93),
	[R.H04.id] = station(middle(R.H04), R.H04.v1 - 0.53, 6.8, 0.72, 2.4),
	[shop.id] = station(shop.u0 + 2.56, shop.v1 - 0.57, 4.15, 0.7, 2.28),
})

-- Keep the west entry to bulk storage outside the stock run. Restrict
-- the monitor and keyboard to the end of the desk away from the door.
local function stockRun(s: Station): Station
	if s ~= shelves[R.H04.id] then
		return s
	end
	local left = R.H04.u0 + Rooms.wall / 2 + Rooms.doorMin
	local right = s.u + s.width / 2
	return station((left + right) / 2, s.v, right - left, s.depth, s.top)
end

return table.freeze({
	stockRun = stockRun,
	deck = deck,
	tray = table.freeze({ radius = 0.268, cups = cups, coaster = 0.07, flaskV = 0.098, flaskRadius = 0.079 }),
	rower = rower,
	beltEdge = beltEdge,
	benchEdge = benchEdge,
	bucket = station(R.W03.u0 + 0.65, R.W03.v0 + 1.46, 0.38, 0.38, 0.34),
	drying = table.freeze({ u = laundry.u1 - 0.58, v = laundry.v0 + 3.7, axis = 1.79, radius = 0.033 }),
	folding = station(laundry.u0 + 4, laundry.v1 - 1, 4.2, 1.1, 0.92),
	sorting = station(middle(linen) + 2.98, linen.v1 - 0.48, 2, 0.68, 0.91),
	bench = station(shop.u0 + 2.56, shop.v0 + 0.7, 4.15, 0.95, 0.95),
	console = station(av.u1 - 2.36, av.v0 + 0.52, 0.86, 0.7, 0.94),
	shelves = shelves,
	filters = table.freeze({ first = R.H07.u0 + 5.27, pitch = 1.72, valveV = R.H07.v0 + 1.55, height = 2 }),
})
