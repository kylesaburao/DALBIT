--!strict
-- Gallery elevations in metres from the centre of each mat.
local Plan = require("./ResidenceGalleryPlan")
type Bay = Plan.Bay
export type Paper = { x: number, width: number, w: number, h: number, hand: number }
export type Mark = {
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number,
	round: boolean,
	rise: number,
	layer: number,
	colour: string,
}
local BOTH = table.freeze({ -1, 1 })
local DIPTYCH = "diptych"
local BRASS, INK, BLACK, WHITE = "Brass", "Lacquer", "Hood", "Ceramic"
local GREEN, TEAL, LINEN, RED, BLUE = "Celadon", "TealVelvet", "OatmealLinen", "Oxblood", "RoyalVelvet"

local function papers(bay: Bay, index: number, rebate: number): { Paper }
	local hand = if index % 2 == 0 then -1 else 1
	local function paper(x: number, width: number, turn: number): Paper
		return { x = x, width = width, w = width - 3 * rebate, h = bay.height - 3 * rebate, hand = turn * hand }
	end
	if bay.medium == DIPTYCH then
		local width = (bay.width - rebate) / 2
		local offset = (width + rebate) / 2
		return { paper(-offset, width, -1), paper(offset, width, 1) }
	end
	return { paper(0, bay.width, 1) }
end

local function moon(w: number, h: number, hand: number): (number, number, number)
	return hand * w / 12, h / 7, math.min(w, h)
end

local function reed(w: number, h: number, side: number, i: number): (number, number)
	return side * w * (0.385 + i / 60), h * (0.22 + i / 14 + side / 11)
end

type Drawing = {
	peak: (string, number, number, number, number, number, string) -> (),
	stroke: (string, number, number, number, number, number, number, string) -> (),
	dot: (string, number, number, number, number, string) -> (),
}
local function drawing(marks: { Mark }): Drawing
	local function stroke(
		name: string,
		layer: number,
		x: number,
		y: number,
		w: number,
		h: number,
		angle: number,
		colour: string
	)
		table.insert(marks, {
			name = name,
			layer = layer,
			x = x,
			y = y,
			w = w,
			h = h,
			angle = angle,
			colour = colour,
			rise = 0,
			round = false,
		})
	end
	local function dot(name: string, layer: number, x: number, y: number, diameter: number, colour: string)
		table.insert(marks, {
			name = name,
			layer = layer,
			x = x,
			y = y,
			w = diameter,
			h = diameter,
			angle = 0,
			colour = colour,
			rise = 0,
			round = true,
		})
	end
	local function peak(
		name: string,
		layer: number,
		start: number,
		tip: number,
		base: number,
		top: number,
		colour: string
	)
		stroke(name, layer, (start + tip) / 2, (base + top) / 2, math.abs(tip - start), top - base, 0, colour)
		marks[#marks].rise = math.sign(tip - start)
	end
	return { stroke = stroke, dot = dot, peak = peak }
end

-- Ink birds over pale ridges, with the grove stepping up from the
-- foreground. The pine boughs sit across the trunk like brush sweeps.
type Landscape = { grove: { number }, sun: string }
local LANDSCAPES: { [string]: Landscape } = table.freeze({
	Mist = table.freeze({ grove = table.freeze({ -0.4, -0.31, 0.38 }), sun = GREEN }),
	HighPass = table.freeze({ grove = table.freeze({ -0.38, 0.29, 0.39 }), sun = LINEN }),
	Foothills = table.freeze({ grove = table.freeze({ -0.42, -0.33, -0.24, 0.33, 0.42 }), sun = "Oak" }),
	Dawn = table.freeze({ grove = table.freeze({ -0.39, -0.3 }), sun = RED }),
})
local function ink(d: Drawing, p: Paper, name: string, leaf: number)
	local w, h, hand = p.w, p.h, p.hand
	local grove = LANDSCAPES[name].grove
	for i, station in grove do
		local x = station * w * hand
		local height = h * (0.32 + 0.085 * math.sin(2 * i + #grove))
		local bottom = -h * 0.46
		d.stroke("Pine", 3, x, bottom + height / 2, leaf * 1.5, height, 0, "Walnut")
		for tier = 1, 4 do
			local bough = (6 - tier) * math.min(w * 0.012, height * 0.072)
			local y = bottom + height * (0.36 + tier * 0.15)
			local side = if tier % 2 == 0 then hand else -hand
			d.stroke("Bough", 4, x + side * bough / 8, y, bough, height * 0.084, side * 0.19, INK)
		end
	end
	for i = 1, #grove do
		local x = hand * w * (0.12 - i * 0.077)
		local y = h * (0.33 + math.abs(3 - i) * 0.045)
		local span = h * (0.045 - i * 0.003)
		for _, side in BOTH do
			d.stroke("Wing", 0, x + side * span / 2, y, span * 0.9, leaf, side * 0.39, BLACK)
		end
	end
	d.dot("Sunrise", 1, hand * w / 4, h / 4, h * 0.195, LANDSCAPES[name].sun)
	for i = -1, 1 do
		d.stroke("Cloud", 2, hand * w / 4, h * (0.24 + 0.034 * i), h * (0.13 - math.abs(i) * 0.035), leaf, 0, WHITE)
	end
end

-- Lunar phases inlaid on the porcelain face. Outside the disc the woven
-- heads follow the extreme tips of the reeds, above broken water glints.
type Phase = { colour: string, offset: number, diameter: number, stars: number }
local PHASES: { [string]: Phase } = table.freeze({
	Orbit = table.freeze({ colour = GREEN, offset = 0.04, diameter = 0.39, stars = 5 }),
	HarvestMoon = table.freeze({ colour = LINEN, offset = 0, diameter = 0.46, stars = 7 }),
	Balance = table.freeze({ colour = TEAL, offset = -0.095, diameter = 0.31, stars = 3 }),
	Crescent = table.freeze({ colour = INK, offset = 0.061, diameter = 0.41, stars = 4 }),
})
local function moonlight(d: Drawing, p: Paper, name: string, leaf: number)
	local w, h, hand = p.w, p.h, p.hand
	local x, y, size = moon(w, h, hand)
	local phase = PHASES[name]
	local face = x + hand * (leaf + phase.offset * size)
	local r = size * phase.diameter / 2
	d.dot("Phase", 2, face, y, r * 2, phase.colour)
	for i = 1, phase.stars do
		local a = math.pi * (0.16 + 0.68 * (i - 1) / (phase.stars - 1))
		d.dot("Star", 3, face + r * 0.72 * math.cos(a), y + r * 0.72 * math.sin(a), r / 8, BRASS)
	end
	-- Three reflected streaks below the arc of stars.
	for i = 1, 3 do
		local width = r * (1.55 - i * 0.32)
		d.stroke("MoonWash", 3, face + hand * r * 0.14 * math.cos(i), y - r * 0.19 * i, width, leaf, 0, WHITE)
	end
	for _, side in BOTH do
		for i = 1, 6 do
			local station, height = reed(w, h, side, i)
			local scale = w / 60
			d.stroke(
				"SeedHead",
				1,
				station,
				height - h / 2,
				scale * 0.68,
				scale * 3,
				side * 0.08,
				if i % 2 == 0 then BRASS else LINEN
			)
		end
		for i = 1, 4 do
			local length = size * (0.07 + 0.028 * math.sin(i * 2 + side))
			d.stroke("Ripple", 0, x + side * size * (0.25 - i / 38), -h * (0.205 + i / 20), length, leaf, 0, GREEN)
		end
	end
end
local N = table.freeze({
	branch = "Branch",
	trunk = "Trunk",
	needle = "Needle",
	petal = "Petal",
	bud = "Bud",
	pollen = "Pollen",
	tail = "Tail",
	plume = "Plume",
	leg = "Leg",
	neck = "Neck",
	mist = "Mist",
	peak = "Summit",
	shade = "Cliff",
	star = "Starlight",
	ground = "Ground",
	orbit = "Moon",
	reflection = "Glimmer",
	leaf = "Blade",
	eave = "Eave",
	post = "Post",
	rock = "Outcrop",
})
local STONE, SILVER, BRONZE, UMBER = "Stone", "Stainless", "Fin", "Walnut"
local function brush(
	d: Drawing,
	name: string,
	z: number,
	x: number,
	y: number,
	a: number,
	b: number,
	width: number,
	colour: string
)
	local dx, dy = a - x, b - y
	d.stroke(name, z, (x + a) / 2, (y + b) / 2, math.sqrt(dx * dx + dy * dy), width, math.atan2(dy, dx), colour)
end

local function blossom(d: Drawing, x: number, y: number, r: number, colour: string)
	for i = 1, 5 do
		local a = i * math.pi * 2 / 5
		d.dot(N.petal, 9, x + math.cos(a) * r * 0.614, y + math.sin(a) * r * 0.614, r * 0.695, colour)
	end
	d.dot(N.pollen, 10, x, y, r * 0.659, BRASS)
	for i = 1, 3 do
		local a = i * math.pi * 2 / 3
		d.dot(N.bud, 11, x + math.sin(a) * r * 0.182, y + math.cos(a) * r * 0.182, r * 0.138, WHITE)
	end
end

local function plum(d: Drawing, p: Paper, side: number, colour: string, tilt: number)
	local w, h, size = p.w * side, p.h, math.min(p.w, p.h)
	local nodes = {
		{ -0.443, -0.46 },
		{ -0.31, -0.175 },
		{ -0.343, 0.004 },
		{ -0.13, 0.118 },
		{ 0.028, 0.315 },
		{
			0.316,
			0.417,
		},
	}
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		brush(
			d,
			N.branch,
			5 + i % 2,
			a[1] * w,
			a[2] * h * tilt,
			b[1] * w,
			b[2] * h * tilt,
			size * (0.07 - i * 0.01),
			INK
		)
	end
	for _, twig in
		{ { 2, 0.041, -0.073 }, { 3, -0.4, 0.245 }, { 4, 0.188, 0.165 }, { 5, -0.096, 0.392 }, { 6, 0.425, 0.274 } }
	do
		local from = nodes[twig[1]]
		local x, y = twig[2] * w, twig[3] * h * tilt
		brush(d, N.branch, 7, from[1] * w, from[2] * h * tilt, x, y, size * 0.014, UMBER)
		d.dot(N.bud, 8, x, y, size * 0.041, colour)
	end
	for i, point in
		{
			{ -0.376, 0.17 },
			{ -0.286, 0.038 },
			{ -0.153, 0.105 },
			{ -0.06, 0.222 },
			{ 0.054, 0.322 },
			{ 0.214, 0.378 },
			{ 0.102, 0.152 },
			{ -0.043, -0.093 },
			{ -0.193, -0.145 },
		}
	do
		blossom(
			d,
			point[1] * w,
			point[2] * h * tilt,
			size * (0.042 + 0.006 * (i % 3)),
			if i % 4 == 0 then WHITE else colour
		)
	end
end

local function pine(d: Drawing, x: number, y: number, scale: number, side: number)
	local w = scale * side
	local trunk = { { 0, 0 }, { 0.087, 0.247 }, { 0.012, 0.426 }, { 0.082, 0.658 }, { 0.218, 0.744 } }
	for i = 2, #trunk do
		local a, b = trunk[i - 1], trunk[i]
		brush(
			d,
			N.trunk,
			5 + i % 2,
			x + a[1] * w,
			y + a[2] * scale,
			x + b[1] * w,
			y + b[2] * scale,
			(0.094 - 0.014 * i) * scale,
			UMBER
		)
	end
	for i, bough in
		{ { 2, 0.307, 0.332 }, { 3, -0.041, 0.436 }, { 4, 0.323, 0.571 }, { 4, -0.023, 0.673 }, { 5, 0.19, 0.786 } }
	do
		local a = trunk[bough[1]]
		local u, v = x + w * bough[2], y + scale * bough[3]
		brush(d, N.branch, 7, x + w * a[1], y + scale * a[2], u, v, scale * 0.025, INK)
		local spread = scale * (0.129 + 0.018 * (i % 3))
		for j = -2, 2 do
			local t = j * 0.623
			brush(
				d,
				N.needle,
				8 + (j + 2) % 3,
				u + spread * 0.11 * j,
				v,
				u + spread * math.sin(t),
				v + spread * 0.46 * math.cos(t),
				scale * 0.045,
				if j % 2 == 0 then TEAL else INK
			)
		end
	end
end

local function crane(d: Drawing, x: number, y: number, scale: number, side: number, flying: boolean)
	local w = scale * side
	local function stroke(
		name: string,
		z: number,
		a: number,
		b: number,
		u: number,
		v: number,
		t: number,
		colour: string
	)
		brush(d, name, z, x + a * w, y + b * scale, x + u * w, y + v * scale, t * scale, colour)
	end
	for _, sign in BOTH do
		local leg = 0.06 * sign
		if flying then
			stroke(N.leg, 5 + sign, leg, 0, -0.507, leg * 0.46, 0.014, INK)
		else
			stroke(N.leg, 5, leg, 0, leg - 0.037, -0.387, 0.014, INK)
			stroke(N.leg, 6, leg - 0.037, -0.387, leg + 0.045, -0.4, 0.016, INK)
		end
	end
	local head = if flying then 0.465 else 0.154
	local top = if flying then 0.144 else 0.366
	local turn = if flying then 0.327 else 0.223
	stroke(N.neck, 6, 0.097, 0.012, turn, top * 0.54, 0.067, BLACK)
	stroke(N.neck, 7, turn, top * 0.54, head, top, 0.058, BLACK)
	stroke(N.neck, 8, turn, top * 0.54, head, top, 0.02, WHITE)
	stroke("Bill", 9, head, top, head + 0.153, top - 0.055, 0.022, BRONZE)
	d.dot("Crown", 10, x + head * w, y + (top + 0.02) * scale, 0.119 * scale, RED)
	d.dot("Cheek", 11, x + head * w, y + top * scale, 0.105 * scale, WHITE)
	d.dot("Eye", 12, x + (head + 0.019) * w, y + top * scale, 0.023 * scale, INK)
	for i = 1, 3 do
		stroke(N.tail, 5 + i, -0.057, -0.018, -0.329 + i * 0.023, -0.148 + i * 0.06, 0.061, INK)
	end
	d.dot("Breast", 9, x + 0.067 * w, y, 0.233 * scale, WHITE)
	d.dot("Mantle", 10, x - 0.052 * w, y + 0.007 * scale, 0.235 * scale, STONE)
	for i = 0, 4 do
		local h = if flying then 0.162 + i * 0.051 else -0.119 + i * 0.049
		local u = if flying then -0.379 + i * 0.069 else -0.223 + i * 0.021
		stroke(N.plume, 11 + i, 0.046, 0, u, h, 0.049, if i % 2 == 0 then WHITE else SILVER)
		if flying then
			stroke(N.tail, 12 + i, u, h, u - 0.072, h + 0.065, 0.043, BLACK)
		end
	end
end

local function pavilion(d: Drawing, x: number, y: number, s: number)
	d.stroke(N.rock, 4, x, y, s, 0.07 * s, 0, BRONZE)
	for i = -2, 2 do
		d.stroke(N.post, 5, x + i * 0.157 * s, y + 0.19 * s, 0.044 * s, 0.315 * s, 0, UMBER)
	end
	d.stroke(N.eave, 6, x, y + 0.372 * s, 0.954 * s, 0.071 * s, 0, INK)
	for _, side in BOTH do
		d.peak(N.eave, 7, x + side * 0.387 * s, x, y + 0.406 * s, y + 0.634 * s, TEAL)
		brush(d, N.eave, 8, x + side * 0.392 * s, y + 0.375 * s, x + side * 0.548 * s, y + 0.478 * s, s * 0.043, INK)
	end
	d.dot(N.bud, 8, x, y + 0.657 * s, s * 0.094, BRASS)
end

local function mountains(d: Drawing, p: Paper, side: number, colour: string)
	local w, h = p.w * side, p.h
	local base = -0.48 * h
	for i, summit in
		{
			{ -0.48, -0.306, 0.034, 0.036 },
			{ 0.034, 0.269, 0.48, -0.128 },
			{ -0.48, -0.151, 0.163, -0.229 },
			{
				0.163,
				0.396,
				0.48,
				-0.174,
			},
		}
	do
		local layer = if i <= 2 then 3 else 4
		local rock = if i <= 2 then colour else BRONZE
		for _, edge in { summit[1], summit[3] } do
			d.peak(N.peak, layer, w * edge, w * summit[2], base, h * summit[4], rock)
		end
	end
end

local function sky(d: Drawing, x: number, y: number, r: number, shade: string)
	d.dot(N.orbit, 1, x, y, 2 * r, BRASS)
	d.dot("Haze", 2, x, y, 1.864 * r, shade)
	for i = -1, 1 do
		d.stroke(
			N.mist,
			3,
			x + 0.33 * r * math.sin(i),
			y + r * (-0.344 + i * 0.183),
			r * (1.913 - i * 0.297),
			r * 0.075,
			0,
			WHITE
		)
	end
end
local function orbit(d: Drawing, p: Paper, side: number, shade: string, moonY: number)
	local w, h, s = p.w * side, p.h, math.min(p.w, p.h)
	d.stroke(N.ground, 0, 0, 0, p.w, h, 0, INK)
	local x, y = 0.164 * w, moonY * h
	local r = 0.242 * s
	d.dot(N.orbit, 1, x, y, 2 * r, shade)
	d.dot("Umbra", 2, x + 0.053 * s * side, y + 0.022 * s, 1.765 * r, BLUE)
	d.dot("Satellite", 2, -0.287 * w, 0.26 * h, 0.161 * s, STONE)
	for i = 1, 13 do
		local dx = -0.431 + 0.066 * i
		local dy = 0.373 + 0.07 * math.sin(i * 5)
		d.dot(N.star, 3, dx * w, dy * h, s * (0.009 + 0.004 * (i % 3)), WHITE)
	end
	mountains(d, p, side, TEAL)
	for i = 1, 5 do
		d.stroke(
			N.reflection,
			5,
			x + 0.064 * w * math.sin(i),
			h * (-0.175 - i * 0.048),
			(0.41 - i * 0.052) * s,
			0.015 * s,
			0,
			shade
		)
	end
	for _, a in BOTH do
		brush(d, N.shade, 6, -0.277 * w, 0.035 * h, (-0.277 + 0.113 * a) * w, 0.113 * h, s * 0.027, SILVER)
	end
	d.dot("Cockpit", 7, -0.277 * w, 0.035 * h, 0.059 * s, BRASS)
end

local function scene(d: Drawing, p: Paper, name: string)
	local w, h, s = p.w, p.h, math.min(p.w, p.h)
	local side = if p.x < 0 then 1 else -1
	if name == "Nightfall" then
		orbit(d, p, side, if side == 1 then GREEN else BRASS, if side == 1 then 0.132 else 0.182)
	elseif name == "Pendulum" or name == "Undertow" then
		orbit(d, p, p.hand, if name == "Pendulum" then WHITE else GREEN, 0.176)
		pine(d, -0.371 * w * p.hand, -0.44 * h, 0.536 * s, p.hand)
	else
		d.stroke(N.ground, 0, 0, 0, w, h, 0, if name == "Indigo" then GREEN else STONE)
		if name == "Persimmon" or name == "Counterweight" or name == "Spindle" then
			plum(d, p, side, RED, if name == "Spindle" then -1 else 1)
			sky(d, -side * w * 0.272, 0.27 * h, s * 0.103, LINEN)
			if name ~= "Spindle" then
				crane(d, -side * w * 0.212, -0.217 * h, 0.497 * s, side, false)
			end
		else
			local turn = if p.x == 0 then p.hand else side
			local flight = name == "Tide" or name == "Indigo"
			sky(d, 0.229 * w * turn, 0.266 * h, 0.133 * s, if flight then RED else LINEN)
			mountains(d, p, turn, GREEN)
			pine(d, -0.317 * w * turn, -0.434 * h, 0.672 * s, turn)
			crane(d, 0.167 * w * turn, if flight then 0.046 * h else -0.112 * h, 0.519 * s, turn, flight)
			if name == "Tide" then
				crane(d, -0.047 * w, 0.086 * h, 0.549 * s, turn, true)
				crane(d, 0.349 * w, -0.152 * h, 0.472 * s, turn, true)
				pavilion(d, 0.314 * w, -0.413 * h, 0.366 * s)
			elseif name == "Spool" and side == 1 then
				pavilion(d, -0.09 * w, -0.347 * h, 0.279 * s)
			end
		end
	end
end
local function marks(bay: Bay, paper: Paper, leaf: number): { Mark }
	local result: { Mark } = {}
	local d = drawing(result)
	if bay.medium == "ink" then
		ink(d, paper, bay.name, leaf)
		pavilion(d, 0.103 * paper.w * paper.hand, -0.346 * paper.h, 0.345 * paper.h)
		pine(d, -0.217 * paper.w * paper.hand, -0.432 * paper.h, 0.522 * paper.h, paper.hand)
	elseif bay.medium == "moon" then
		moonlight(d, paper, bay.name, leaf)
		for _, side in BOTH do
			for i = 1, 5 do
				local x, height = reed(paper.w, paper.h, side, i)
				local y = height - 0.619 * paper.h
				brush(d, N.leaf, 2, x, y, x - side * 0.061 * paper.w, y + 0.079 * paper.h, leaf, GREEN)
			end
		end
	else
		scene(d, paper, bay.name)
	end
	return result
end
local function stock(bay: Bay, leaf: number): number
	return if bay.medium == "ink" or bay.medium == "moon" then leaf else leaf / 2
end

local function inventory(bay: Bay, rebate: number): { [string]: number }
	if bay.medium == DIPTYCH then
		return { Patch = 14, Fold = 7 }
	elseif bay.medium == "scroll" then
		return { Beam = 1, Wire = 2, Inlay = 3, Roundel = 2 }
	elseif bay.medium == "panorama" then
		local count = math.ceil((bay.width - 3 * rebate) / (2 * rebate))
		return { Glaze = count, Roundel = count }
	end
	return {}
end
return table.freeze({ papers = papers, marks = marks, stock = stock, moon = moon, reed = reed, inventory = inventory })
