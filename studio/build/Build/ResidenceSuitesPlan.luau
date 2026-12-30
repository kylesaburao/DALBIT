--!strict
-- Setting out the fitted trim, in residence metres. The datums not exposed
-- by ResidencePrivatePlan are measurements of the installed Private pieces.
local Home = require("./ResidencePrivatePlan")
local Rooms = require("./ResidenceRooms")
local R = Rooms.byId
local BOTH = table.freeze({ -1, 1 })

export type Settee = {
	room: Rooms.Room,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	places: number,
}

local function settees(): { Settee }
	local result: { Settee } = {}
	local function add(room: Rooms.Room, u: number, v: number, yaw: number, w: number, d: number, places: number)
		table.insert(result, { room = room, u = u, v = v, yaw = yaw, width = w, depth = d, places = places })
	end
	local a, b, c, s = Home.living, Home.reading, Home.library, Home.studio
	add(R.P02, a.u, a.v, 180, a.width, a.depth, a.places)
	add(R.P02, a.windowU, a.windowV, -90, a.windowWidth, a.windowDepth, 2)
	add(R.P06, b.u, b.v, 0, b.w, b.d, 2)
	add(R.P11, c.u, c.v, 180, c.w, c.d, 2)
	for _, room in { R.P13, R.P14 } do
		local sign = math.sign(room.u0)
		add(room, sign * s.sofaU, s.sofaV, sign * 90, s.sofaWidth, s.sofaDepth, 2)
	end
	return result
end

-- Bed coordinates follow the R031 outward axis. Station increases from
-- the glass toward the head. The two lamp consoles end at the mattress head.
local bed = Home.bed
local NIGHT = table.freeze({ t = 1.75, depth = 0.65, width = 0.7, height = 0.55 })
local HEAD = table.freeze({
	oak = bed.head + 0.15,
	face = bed.head + 0.05,
	pitch = 0.77,
	pad = 0.75,
	top = 1.47,
	bottom = 0.34,
	edge = 1.55,
	back = 8.35,
	wingDepth = 0.15,
})
local THROW = table.freeze({ start = bed.foot + 0.07, stop = bed.foot + 0.61, top = bed.top + 0.14 })

-- Leave a reveal on all four sides of each door and fit the relief wholly
-- behind its original pull. Tall fronts also have a field above the pull.
export type Stock = {
	seam: number,
	board: number,
	inset: number,
	brass: number,
}
export type Field = { x: number, width: number, low: number, high: number }

local function fields(stock: Stock, height: number, doors: number, bay: number, kick: number, grip: number): { Field }
	local bottom = kick + 2 * stock.seam
	local top = height - stock.board
	local result: { Field } = {}
	local function add(x: number, low: number, high: number)
		table.insert(result, { x = x, width = bay - 3 * stock.seam, low = low, high = high })
	end
	for i = 1, doors do
		local x = (i - (doors + 1) / 2) * bay
		add(x, bottom, grip - stock.brass - stock.seam)
		if grip < top - stock.inset then
			add(x, grip + stock.seam, top - 2 * stock.seam)
		end
	end
	return result
end

-- Valley is viewed from the south. The moon is set straight on the stone
-- above the saddle. The ink work steps out from the existing ridge faces.
local WALL = R.P01.v1 - Rooms.wall / 2
local VALLEY = table.freeze({
	centre = 33.3,
	half = 1.91,
	base = 0.84,
	top = 2.86,
	ground = WALL - 0.12,
	ridge = WALL - 0.18,
	light = WALL - 0.35,
})
export type Stroke = {
	name: string,
	x: number,
	h: number,
	x1: number,
	h1: number,
	depth: number,
	radius: number,
	finish: string,
}

local INK, METAL, MIST, GREEN = "Lacquer", "Brass", "Ceramic", "TealVelvet"
local function landscape(): { Stroke }
	local result: { Stroke } = {}
	local function line(name: string, finish: string, depth: number, radius: number, points: { number })
		for i = 1, #points - 2, 2 do
			table.insert(result, {
				name = name,
				x = points[i],
				h = points[i + 1],
				x1 = points[i + 2],
				h1 = points[i + 3],
				depth = depth,
				radius = radius,
				finish = finish,
			})
		end
	end
	-- A pale, broken snow line catches the ten stepped slabs at their crests.
	line("Snowline", MIST, 0.012, 0.016, {
		-1.77,
		1.67,
		-1.55,
		1.76,
		-1.34,
		2.16,
		-1.19,
		2.02,
		-0.92,
		2.45,
		-0.75,
		2.17,
		-0.51,
		1.98,
		-0.32,
		1.69,
		-0.16,
		1.74,
		0.06,
		1.38,
		0.27,
		1.48,
		0.51,
		1.55,
		0.74,
		1.97,
		0.9,
		2.08,
		1.11,
		1.71,
		1.37,
		1.59,
		1.73,
		1.49,
	})
	for i, outcrop in { { -1.34, 2.16 }, { -0.92, 2.45 }, { -0.51, 1.98 }, { 0.9, 2.08 } } do
		local x, h = outcrop[1], outcrop[2]
		for j = 1, 3 do
			local dx = (if i == 4 then -1 else 1) * j * 0.045
			line("Scree", METAL, 0.03, 0.009, { x + dx / 2, h - j * 0.086, x + dx, h - j * 0.086 - 0.098 })
		end
	end
	for i, drift in { { -1.74, -0.59, 1.58 }, { -0.96, 0.28, 1.47 }, { 0.14, 1.67, 1.64 } } do
		local x, endX, h = drift[1], drift[2], drift[3]
		line("Fog", MIST, 0.042, 0.019, { x, h, endX, h })
		line("Fog", METAL, 0.042, 0.009, { x + i * 0.12, h - 0.055, endX - 0.08, h - 0.055 })
	end
	-- Broken reflections lead from the ridge gap to the foreground.
	for i = 1, 9 do
		local x = 0.19 + math.sin(i * 1.2) * i * 0.027
		local w = 0.066 + i * 0.034
		local h = 1.405 - i * 0.05
		line("Reflection", if i % 3 == 0 then MIST else METAL, 0.014, 0.012, { x - w, h, x + w, h })
	end
	for _, bird in { { -0.41, 2.46 }, { -0.17, 2.61 }, { 0.07, 2.54 }, { 0.9, 2.43 } } do
		local x, h = bird[1], bird[2]
		line(
			"Flight",
			INK,
			0.01,
			0.01,
			{ x - 0.095, h + 0.04, x - 0.04, h + 0.036, x, h, x + 0.054, h + 0.06, x + 0.1, h + 0.066 }
		)
	end
	return result
end

local PINE, TRUNK_DEPTH = "Pine", 0.073
local TRUNK =
	table.freeze({ { 1.57, 0.99 }, { 1.44, 1.34 }, { 1.49, 1.67 }, { 1.35, 1.93 }, { 1.4, 2.19 }, { 1.21, 2.42 } })
local function valley(): { Stroke }
	local strokes = landscape()
	-- The windswept tree is carved in profile. Boughs branch at the bends
	-- in the trunk, with staggered rows of dark needles over the lighter tips.
	local function stem(x: number, h: number, x1: number, h1: number, r: number, depth: number, finish: string)
		table.insert(strokes, {
			name = PINE,
			x = x,
			h = h,
			x1 = x1,
			h1 = h1,
			depth = depth,
			radius = r,
			finish = finish,
		})
	end
	local trunk = TRUNK
	for i = 2, #trunk do
		local p, q = trunk[i - 1], trunk[i]
		stem(p[1], p[2], q[1], q[2], 0.049 - i * 0.005, TRUNK_DEPTH, INK)
		for _, side in BOTH do
			local x = q[1] + side * (if side < 0 then 0.39 else 0.19) * (7 - i) / 5
			local h = q[2] + 0.08 + side * 0.038
			stem(q[1], q[2], x, h, 0.015, 0.079, INK)
			local span = (7 - i) * 0.026
			stem(x - span, h, x + span, h, 0.029, 0.096, GREEN)
			for j = -2, 2 do
				local a = x + j * span / 3
				stem(a, h, a - 0.041, h + 0.096 - math.abs(j) * 0.026, 0.017, 0.117, if j == 0 then METAL else INK)
			end
		end
	end
	return strokes
end

return table.freeze({
	settees = settees,
	night = NIGHT,
	head = HEAD,
	throw = THROW,
	fields = fields,
	art = VALLEY,
	moon = table.freeze({ x = 0.36, h = 2.32, radius = 0.255 }),
	pine = PINE,
	trunk = TRUNK,
	trunkDepth = TRUNK_DEPTH,
	valley = valley,
})
