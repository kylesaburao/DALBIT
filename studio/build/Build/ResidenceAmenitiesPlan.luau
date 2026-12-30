--!strict
-- Measured supports in ResidenceServices and ResidenceServicesWellness.
-- The saved fit-out owns the bodies. Local trim stays inside the outer edges
-- of the trays, cabinet tops and equipment in upper GUST metres.
local Rooms = require("./ResidenceRooms")
local Utility = require("./ResidenceUtilityPlan")
local R = Rooms.byId
local HALF = Rooms.wall / 2
local BOTH = table.freeze({ -1, 1 })
local change, showers, recovery = R.W03, R.W04, R.W06
local restV = recovery.v0 + 3.2
local tea = table.freeze({
	u = recovery.u0 + 5.3,
	v = restV,
	radius = 0.35,
	top = 0.48,
	cupX = 0.13,
	cupRadius = 0.065,
	cupTop = 0.57,
	potOffset = 0.17,
	potRadius = 0.105,
})
local lockers = table.freeze({ change.u0 + 1.3, change.u0 + 3.5 })
local towelU = change.u0 + 9
local towelV = change.v0 + 7.2

export type Cabinet = { room: Rooms.Room, u: number, v: number, yaw: number, width: number, depth: number, top: number }
local function cabinets(press: Utility.Station): { Cabinet }
	local list: { Cabinet } = {}
	local function add(r: Rooms.Room, u: number, v: number, yaw: number, w: number, d: number, h: number)
		table.insert(list, table.freeze({ room = r, u = u, v = v, yaw = yaw, width = w, depth = d, top = h }))
	end
	add(R.W01, press.u, press.v, 180, press.width, press.depth, press.top)
	add(R.W02, -50.7, R.W02.v0 + 0.52, 0, 4.4, 0.7, 2.15)
	for _, x in lockers do
		add(change, x - 0.37, change.v1 - 0.42, 180, 0.84, 0.52, 2.22)
	end
	add(change, towelU, towelV, 180, 2, 0.55, 0.91)
	add(change, change.u0 + 6.53, change.v1 - HALF - 0.35, 180, 0.86, 0.64, 0.78)
	add(recovery, recovery.u1 - 0.58, restV, 90, 2.4, 0.72, 0.9)
	local laundry, linen, shop = R.H02, R.H03, R.H05
	local sinkV = laundry.v0 + 0.65
	add(laundry, laundry.u0 + 3.14, sinkV, 0, 1.4, 0.8, 0.81)
	add(laundry, laundry.u1 - 0.93, sinkV, 0, 1.42, 0.8, 2.27)
	local sorting = Utility.sorting
	add(linen, sorting.u, sorting.v, 180, sorting.width, sorting.depth, sorting.top)
	add(linen, sorting.u, linen.v0 + 0.48, 0, sorting.width, sorting.depth, 0.74)
	add(linen, (linen.u0 + linen.u1) / 2 + 0.72, linen.v0 + 0.48, 0, 2.1, 0.68, 2.31)
	add(shop, shop.u1 - 1.52, Utility.bench.v, 0, 2.1, 0.84, 2.16)
	add(R.H07, R.H07.u1 - 0.65, R.H07.v1 - 3.5, 90, 4.6, 0.82, 2.26)
	return table.freeze(list)
end

export type Chaise = { room: Rooms.Room, u: number, v: number, front: number }
local function chaises(deck: typeof(Utility.deck(0, 0))): { Chaise }
	local list: { Chaise } = {}
	for _, side in BOTH do
		for _, x in deck.drums do
			table.insert(list, table.freeze({ room = R.W01, u = x + side * deck.halfPitch, v = deck.v, front = -1 }))
		end
		table.insert(list, table.freeze({ room = recovery, u = tea.u + side * 2, v = restV, front = 1 }))
	end
	return table.freeze(list)
end

-- The sauna shares the outer enclosure of the changing suite. Its return
-- stops short of the partition, leaving the pail and heater on the floor.
local start = change.u0 + HALF
local seats = 4
local hot = table.freeze({
	start = start,
	face = change.v0 + HALF,
	count = seats,
	pitch = (R.W05.u1 - HALF - start) / seats,
	frame = 0.82,
	cap = 0.89,
})
local halfBay = (showers.u1 - showers.u0) / 4
return table.freeze({
	cabinets = cabinets,
	chaises = chaises,
	daybed = table.freeze({
		tray = 0.6,
		endV = 1.15,
		foot = 0.43,
		footV = 0.98,
		cushion = 0.56,
		padStart = 0.07,
		padEnd = 1.11,
		bolsterV = 0.8,
		bolsterEnd = 0.48,
		bolsterRise = 0.39,
		seatFront = 0.05,
		seatBack = -0.71,
		runnerStart = 0.14,
		bands = table.freeze({ 0.032, 0.024, 0.212, 0.024, 0.032 }),
	}),
	tea = tea,
	lockers = lockers,
	valet = table.freeze({ x = 0.45, v = change.v1 - HALF - 0.2, reach = 0.23, roll = 0.055 }),
	bench = table.freeze({ u = change.u0 + 2.4, v = change.v0 + 6.45, width = 1.16, depth = 0.54 }),
	hot = hot,
	showerU = table.freeze({ showers.u0 + halfBay, showers.u1 - halfBay }),
	handset = table.freeze({
		wall = showers.v0 + HALF,
		line = 0.122,
		riser = 0.36,
		mount = 0.034,
		grip = 0.105,
		head = 0.074,
	}),
	treads = table.freeze({ u = -57, rows = table.freeze({ -8, -11.5, -15 }), halfWidth = 0.475, halfLength = 1.1 }),
	gymSeat = table.freeze({ u = -53.6, v = -5, width = 2.3, depth = 0.85, places = 2 }),
})
