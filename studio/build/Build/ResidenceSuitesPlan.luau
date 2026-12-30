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

export type Picture = {
	id: string,
	title: string,
	u: number,
	v: number,
	h: number,
	yaw: number,
	width: number,
	height: number,
}
local function studio(r: Rooms.Room, title: string): Picture
	local side = math.sign(r.u0)
	return {
		id = r.id,
		title = title,
		u = side * 3.46,
		v = Home.studio.sofaV,
		h = 1.94,
		yaw = side * 90,
		width = 3.39,
		height = 1.76,
	}
end
local valley: Picture = table.freeze({
	id = R.P01.id,
	title = "RiverPass",
	u = 33.3,
	v = R.P01.v1 - Rooms.wall / 2 - 0.12,
	h = 1.85,
	yaw = 0,
	width = 3.82,
	height = 2.02,
})
local pictures: { Picture } = table.freeze({
	valley,
	table.freeze(studio(R.P13, "SpringCrane")),
	table.freeze(studio(R.P14, "LakePavilion")),
})

export type Mark = {
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number,
	layer: number,
	colour: string,
	round: boolean,
	rise: number,
}
local BRASS, INK, BLACK, WHITE = "Brass", "Lacquer", "Hood", "Ceramic"
local GREEN, RED, INDIGO, PAPER = "TealVelvet", "Oxblood", "RoyalVelvet", "Stone"
local BRONZE, WOOD, GREY = "Fin", "Walnut", "Charcoal"
local function ink(marks: { Mark })
	local function cut(
		name: string,
		colour: string,
		layer: number,
		x: number,
		y: number,
		w: number,
		h: number,
		angle: number,
		round: boolean,
		rise: number
	)
		table.insert(marks, {
			name = name,
			colour = colour,
			layer = layer,
			x = x,
			y = y,
			w = w,
			h = h,
			angle = angle,
			round = round,
			rise = rise,
		})
	end
	local function disc(name: string, colour: string, layer: number, x: number, y: number, radius: number)
		cut(name, colour, layer, x, y, radius * 2, radius * 2, 0, true, 0)
	end
	local function line(name: string, colour: string, layer: number, width: number, p: { number })
		for i = 1, #p - 2, 2 do
			local x, y = p[i], p[i + 1]
			local dx, dy = p[i + 2] - x, p[i + 3] - y
			cut(
				name,
				colour,
				layer + (i - 1) / 2 % 2,
				x + dx / 2,
				y + dy / 2,
				math.sqrt(dx * dx + dy * dy),
				width,
				math.atan2(dy, dx),
				false,
				0
			)
		end
	end
	local function bank(name: string, colour: string, layer: number, base: number, p: { number })
		for i = 1, #p - 2, 2 do
			local x, a, b = (p[i] + p[i + 2]) / 2, p[i + 1], p[i + 3]
			local width, low = p[i + 2] - p[i], math.min(a, b)
			if low > base then
				cut(name, colour, layer, x, (base + low) / 2, width, low - base, 0, false, 0)
			end
			if a ~= b then
				cut(name, colour, layer, x, (a + b) / 2, width, math.abs(b - a), 0, false, math.sign(b - a))
			end
		end
	end
	return line, disc, bank
end

local function river(marks: { Mark })
	local line, disc, bank = ink(marks)
	disc("Dawn", BRASS, 1, 0.49, 0.51, 0.295)
	disc("Sun", RED, 2, 0.49, 0.51, 0.255)
	bank("CloudPeaks", BRONZE, 3, -0.38, {
		-1.82,
		0.02,
		-1.56,
		0.31,
		-1.44,
		0.22,
		-1.13,
		0.73,
		-0.96,
		0.55,
		-0.81,
		0.64,
		-0.51,
		0.17,
		-0.38,
		0.27,
		-0.12,
		-0.04,
		0.22,
		0.21,
		0.38,
		0.16,
		0.82,
		0.32,
		1.14,
		0.61,
		1.32,
		0.39,
		1.82,
		0.57,
	})
	line("Snow", WHITE, 4, 0.034, { -1.44, 0.22, -1.13, 0.73, -0.96, 0.55, -0.81, 0.64, -0.65, 0.39 })
	line("Snow", WHITE, 4, 0.028, { 0.89, 0.39, 1.14, 0.61, 1.32, 0.39 })
	bank("Foothill", GREY, 6, -0.46, {
		-1.82,
		0.22,
		-1.51,
		0.08,
		-1.27,
		0.21,
		-1.09,
		0.09,
		-0.97,
		0.12,
		-0.71,
		-0.15,
		-0.36,
		-0.23,
		0.04,
		-0.17,
		0.34,
		-0.25,
		0.79,
		-0.07,
		1.21,
		0.19,
		1.59,
		0.1,
		1.82,
		0.32,
	})
	bank("River", GREEN, 7, -0.92, { -1.82, -0.36, 1.82, -0.36 })
	bank("Spur", INK, 8, -0.66, { -1.82, 0.12, -1.46, -0.19, -1.2, -0.3, -1.07, -0.48, -0.67, -0.6, -0.35, -0.66 })
	bank("Spur", BLACK, 8, -0.93, { 0.37, -0.93, 0.67, -0.83, 1.1, -0.74, 1.27, -0.47, 1.82, -0.34 })
	for i, p in { { -0.9, -0.31, 0.68 }, { -0.13, -0.12, 0.46 }, { 0.29, -0.28, 1.26 }, { 0.81, 0.15, 0.79 } } do
		local x, y, w = p[1], p[2], p[3]
		line("Mist", PAPER, 9, 0.03, { x - w / 2, y, x + w / 2, y })
		line("Mist", WHITE, 9, 0.012, { x - w / 4, y - 0.046, x + w / i / 2, y - 0.046 })
	end
	for _, p in { { -0.27, 0.41 }, { -0.02, 0.61 }, { 0.14, 0.55 } } do
		local x, y = p[1], p[2]
		line(
			"Flight",
			INK,
			7,
			0.017,
			{ x - 0.11, y + 0.04, x - 0.04, y + 0.035, x, y, x + 0.044, y + 0.067, x + 0.092, y + 0.077 }
		)
	end
	for _, p in
		{
			{ -1.65, -0.79, -0.77 },
			{ -0.64, -0.76, -0.38 },
			{ -0.44, -0.81, 0.31 },
			{ 0.08, -0.86, 0.29 },
			{ 0.57, -0.64, 1.05 },
			{ 0.31, -0.58, 0.75 },
			{ 0.88, -0.52, 1.18 },
			{ 0.37, -0.43, 0.54 },
		}
	do
		line("Glint", BRASS, 9, 0.013, { p[1], p[2], p[3], p[2] })
	end
	line("Hull", INK, 10, 0.063, { -0.39, -0.62, -0.25, -0.7, 0.12, -0.7, 0.28, -0.61 })
	line("Mast", WOOD, 12, 0.021, { -0.1, -0.67, -0.1, -0.07 })
	bank("Sail", WHITE, 13, -0.57, { -0.36, -0.57, -0.13, -0.12 })
	bank("Sail", BRASS, 13, -0.55, { -0.074, -0.15, 0.17, -0.55 })
end

local function pine(marks: { Mark })
	local line = ink(marks)
	line("Pine", BLACK, 10, 0.081, { 1.61, -0.68, 1.4, -0.39, 1.52, -0.08, 1.26, 0.16, 1.32, 0.4, 1.09, 0.63 })
	for _, p in
		{
			{ 1.4, -0.39, 0.79, -0.21 },
			{ 1.52, -0.08, 1.64, 0.15 },
			{ 1.26, 0.16, 0.81, 0.31 },
			{ 1.32, 0.4, 1.51, 0.53 },
			{ 1.09, 0.63, 0.96, 0.74 },
		}
	do
		local x, y = p[3], p[4]
		line("Bough", BLACK, 12, 0.036, { p[1], p[2], x, y })
		for j = -4, 4 do
			local u = x + j * 0.036
			local v = y + math.cos(j * 0.42) * 0.058
			line(
				"Needles",
				if j % 2 == 0 then INK else GREEN,
				13 + math.abs(j % 2),
				0.051,
				{ u, v - 0.062, u - 0.033, v + 0.026 }
			)
		end
		line("Bough", BLACK, 15, 0.025, { x - 0.14, y - 0.043, x, y, x + 0.124, y - 0.031 })
	end
end

local function spring(marks: { Mark })
	local line, disc, bank = ink(marks)
	bank("Silk", PAPER, 1, -0.81, { -1.62, 0.81, 1.62, 0.81 })
	disc("Sun", RED, 2, 0.66, 0.34, 0.37)
	line("Trunk", WOOD, 3, 0.094, { -1.56, -0.74, -1.25, -0.41, -1.29, 0.05, -1.08, 0.27, -0.94, 0.72 })
	line("Branch", INK, 5, 0.046, { -1.29, 0.05, -0.84, 0.17, -0.59, 0.46, -0.2, 0.51, 0.05, 0.67 })
	line("Branch", INK, 5, 0.036, { -1.25, -0.41, -0.94, -0.23, -0.59, -0.19, -0.26, 0.06 })
	for i, p in
		{
			{ -1.25, 0.07, -1.45, 0.44 },
			{ -1.07, 0.28, -1.18, 0.64 },
			{ -0.94, 0.64, -0.76, 0.7 },
			{ -0.84, 0.17, -0.53, 0.1 },
			{ -0.59, 0.46, -0.38, 0.66 },
			{ -0.2, 0.51, -0.07, 0.34 },
			{ -0.94, -0.23, -0.72, -0.44 },
			{ -0.59, -0.19, -0.4, -0.33 },
			{ -0.26, 0.06, -0.14, 0.17 },
		}
	do
		line("Twig", WOOD, 7, 0.024, p)
		for j = 0, 1 do
			local x, y = p[3] + j * (p[1] - p[3]) * 0.55, p[4] + j * (p[2] - p[4]) * 0.55
			local size = if j == 0 then 0.048 else 0.03
			for k = 1, 5 do
				local a = k * math.pi * 2 / 5 + i
				disc(
					"Petal",
					if i % 3 == j then RED else WHITE,
					8 + k,
					x + size * math.cos(a),
					y + size * math.sin(a),
					size * 0.76
				)
			end
			disc("Pollen", BRASS, 14, x, y, size * 0.54)
		end
	end
	for i = 1, 2 do
		local x = 0.56 + i * 0.068
		line("Leg", BLACK, 4, 0.02, { x, -0.24, x - 0.064, -0.51, x - 0.044, -0.69, x - 0.12, -0.72 })
	end
	line("Neck", BLACK, 5, 0.09, { 0.47, -0.08, 0.28, 0.13, 0.32, 0.34, 0.53, 0.45 })
	disc("Head", WHITE, 7, 0.54, 0.45, 0.096)
	disc("Crown", RED, 8, 0.54, 0.53, 0.046)
	disc("Eye", BLACK, 9, 0.51, 0.46, 0.019)
	line("Beak", BRASS, 9, 0.033, { 0.59, 0.43, 0.86, 0.38 })
	for i = 1, 6 do
		disc("Wing", WHITE, 6 + i, 0.5 + i * 0.082, -0.12 - i * 0.017, 0.244 - i * 0.018)
		line("Plume", BLACK, 13 + i, 0.052, { 0.73 + i * 0.048, -0.12 - i * 0.038, 1.31 - i * 0.045, -0.4 - i * 0.042 })
	end
end

local function pavilion(marks: { Mark })
	local line, disc, bank = ink(marks)
	bank("Dusk", INDIGO, 1, -0.81, { -1.62, 0.81, 1.62, 0.81 })
	disc("Moon", WHITE, 2, -0.82, 0.42, 0.25)
	bank("Hills", GREEN, 3, -0.56, {
		-1.62,
		0.29,
		-1.31,
		0.13,
		-1.08,
		0.18,
		-0.85,
		0.02,
		-0.59,
		0.14,
		-0.29,
		-0.16,
		0.26,
		0.04,
		0.84,
		0.27,
		1.23,
		0.55,
		1.62,
		0.23,
	})
	bank("Lake", INK, 4, -0.81, { -1.62, -0.29, 1.62, -0.29 })
	for i = 1, 9 do
		local x, y = -0.79 + math.sin(i) * 0.093, -0.3 - i * 0.048
		line(
			"Ripple",
			if i % 2 == 1 then PAPER else BRASS,
			5,
			0.013,
			{ x - 0.31 + i * 0.021, y, x + 0.26 - i * 0.023, y }
		)
	end
	local x = 0.41
	line("Platform", PAPER, 5, 0.074, { x - 0.75, -0.39, x + 0.75, -0.39 })
	for _, t in { -0.53, -0.18, 0.18, 0.53 } do
		line("Pillar", RED, 6, 0.067, { x + t, -0.35, x + t, 0.23 })
		line("Foot", BRASS, 7, 0.087, { x + t, -0.35, x + t, -0.29 })
	end
	for _, t in { -0.355, 0, 0.355 } do
		line("Silk", BRASS, 5, 0.265, { x + t, -0.31, x + t, 0.16 })
		disc("Lantern", WHITE, 7, x + t, 0.04, 0.048)
	end
	for _, side in BOTH do
		local e = x + side * 0.75
		line("Eave", BRASS, 11, 0.031, { x, 0.15, e - side * 0.16, 0.17, e, 0.25 })
		line("Tile", GREY, 10, 0.035, { x, 0.55, x + side * 0.21, 0.54, e - side * 0.14, 0.31, e, 0.29 })
	end
	bank(
		"Roof",
		BLACK,
		8,
		0.15,
		{ x - 0.75, 0.29, x - 0.61, 0.31, x - 0.21, 0.54, x + 0.21, 0.54, x + 0.61, 0.31, x + 0.75, 0.29 }
	)
	for _, side in BOTH do
		for j = 1, 7 do
			local u = side * j
			line("Rib", BRONZE, 9, 0.018, { x + u * 0.029, 0.52, x + u * 0.082, 0.19 })
		end
	end
	for i = 1, 5 do
		local t = 1.06 + i * 0.088
		local h = 0.72 - math.abs(3 - i) * 0.104
		line("Bamboo", BLACK, 10 + i, 0.021, { t, -0.76, t + 0.034, h })
		for j = 1, 4 do
			local y = h - j * 0.21
			line("Leaf", if j % 2 == 0 then GREEN else INK, 16 + j, 0.047, { t, y, t - 0.14, y + 0.081 })
		end
	end
end

local function marks(p: Picture): { Mark }
	local result: { Mark } = {}
	if p.id == valley.id then
		river(result)
		pine(result)
	elseif p.id == R.P13.id then
		spring(result)
	else
		pavilion(result)
	end
	return result
end

local saved: { [string]: { [string]: number } } = table.freeze({
	P01 = table.freeze({ Ridge = 10 }),
	P13 = table.freeze({ Disc = 1, Field = 1, Ascend = 5, Descend = 5 }),
	P14 = table.freeze({ Disc = 1, Field = 1, Wave = 39 }),
})
local function selection(id: string, names: { string }): { number }
	local missing = table.clone(saved[id])
	local result: { number } = {}
	for i, name in names do
		if missing[name] ~= nil then
			missing[name] -= 1
			table.insert(result, i)
		end
	end
	for name, count in missing do
		assert(count == 0, id .. " unexpected " .. name)
	end
	return result
end
return table.freeze({
	settees = settees,
	night = NIGHT,
	head = HEAD,
	throw = THROW,
	fields = fields,
	pictures = pictures,
	marks = marks,
	selection = selection,
})
