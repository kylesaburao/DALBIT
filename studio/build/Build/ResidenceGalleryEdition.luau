--!strict
-- Outer gallery relief drawings in metres from each mat centre. Both the
-- backing and its added marks use these divisions. Layers count out from
-- the mat in leaves of the same stock as the original cut silhouettes.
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
	layer: number,
	colour: string,
}
local BOTH = table.freeze({ -1, 1 })
local WEAVE = "weave"
local BRASS, INK, BLACK, WHITE = "Brass", "Lacquer", "Hood", "Ceramic"
local GREEN, TEAL, LINEN, RED, BLUE = "Celadon", "TealVelvet", "OatmealLinen", "Oxblood", "RoyalVelvet"
local QUARTER = math.pi / 2

local function papers(bay: Bay, index: number, rebate: number): { Paper }
	local hand = if index % 2 == 0 then -1 else 1
	local function paper(x: number, width: number, turn: number): Paper
		return { x = x, width = width, w = width - 3 * rebate, h = bay.height - 3 * rebate, hand = turn * hand }
	end
	if bay.medium == WEAVE then
		local width = (bay.width - rebate) / 2
		local offset = (width + rebate) / 2
		return { paper(-offset, width, -1), paper(offset, width, 1) }
	end
	return { paper(0, bay.width, 1) }
end

local function cloth(hand: number, w: number, h: number, patch: (number, number, number, number) -> ())
	local count = if hand < 0 then 3 else 4
	local pitch = w / count
	for i = 1, count do
		patch((i - 0.5) * pitch - w / 2, pitch, math.sin(i * hand) * h / 4, i * 2 + hand)
	end
end

local function wave(hand: number, w: number, h: number, rebate: number, tile: (number, number, number, number) -> ())
	local count = math.ceil(w / (2 * rebate))
	local pitch = w / count
	for i = 1, count do
		local t = (i - 0.5) / count
		local swell = hand * math.sin(4 * math.pi * t) + math.cos(6 * math.pi * t) / 2
		tile((t - 0.5) * w, pitch, h * (0.58 + 0.18 * swell), t)
	end
end

local function weight(w: number, h: number, side: number, hand: number, line: number): (number, number, number)
	local length = if side == hand then h / 4 else h / 2
	return side * w / 4, h / 4 - line / 2 - length, length
end

local function moon(w: number, h: number, hand: number): (number, number, number)
	return hand * w / 12, h / 7, math.min(w, h)
end

local function reed(w: number, h: number, side: number, i: number): (number, number)
	return side * w * (0.385 + i / 60), h * (0.22 + i / 14 + side / 11)
end

type Drawing = {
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
		table.insert(
			marks,
			{ name = name, layer = layer, x = x, y = y, w = w, h = h, angle = angle, colour = colour, round = false }
		)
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
			round = true,
		})
	end
	return { stroke = stroke, dot = dot }
end

-- The larger swatch carries the motif, with running stitches along the
-- opposite hem. Each emblem turns with the alternating folds.
type Emblem = (Drawing, number, number, number, number) -> ()
local function fruit(d: Drawing, x: number, y: number, r: number, turn: number)
	d.dot("Rind", 1, x, y, r * 1.8, BRASS)
	d.dot("Fruit", 2, x, y - r / 16, r * 1.5, RED)
	d.stroke("Calyx", 3, x, y + r * 0.65, r, r * 0.25, turn * 0.22, TEAL)
	d.dot("Blush", 3, x + turn * r / 3, y, r / 3, LINEN)
end
local function flower(d: Drawing, x: number, y: number, r: number, turn: number)
	for i = 1, 5 do
		local a = turn * QUARTER + i * math.pi * 2 / 5
		d.dot("Petal", 1, x + r * 0.62 * math.cos(a), y + r * 0.62 * math.sin(a), r * 0.71, BLUE)
	end
	d.dot("Pollen", 1, x, y, r * 0.48, BRASS)
end
local function star(d: Drawing, x: number, y: number, r: number, turn: number)
	d.stroke("Aster", 1, x, y, r * 1.35, r * 1.35, QUARTER / 2, BLUE)
	d.stroke("Flare", 2, x, y, r * 0.9, r * 0.9, turn * QUARTER / 4, LINEN)
	d.dot("Seed", 3, x, y, r * 0.48, BRASS)
end
local function spool(d: Drawing, x: number, y: number, r: number, turn: number)
	d.stroke("Bobbin", 1, x, y, r * 1.1, r * 1.5, 0, TEAL)
	for i = -1, 1 do
		d.stroke("Thread", 2, x, y + r * 0.42 * i, r * 1.3, r * 0.2, turn * 0.18, LINEN)
	end
end
local EMBROIDERY: { [string]: Emblem } =
	table.freeze({ Persimmon = fruit, Indigo = flower, Nightfall = star, Spool = spool })
local function weave(d: Drawing, p: Paper, name: string, leaf: number)
	cloth(p.hand, p.w, p.h, function(x, pitch, split, index)
		local turn = -math.sign(split)
		local r = pitch / 3
		EMBROIDERY[name](d, x, (split + turn * p.h / 2) / 2, r, turn)
		local thread = if index % 4 == 1 then BRASS else WHITE
		for j = -2, 2 do
			d.stroke(
				"RunningStitch",
				1,
				x + j * pitch / 5.5,
				-turn * (p.h / 2 - 3 * leaf),
				pitch / 9,
				leaf,
				p.hand * 0.22,
				thread
			)
		end
	end)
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

-- A second swimming line on each celadon slip. In Tide the return is
-- above the troughs, in Undertow the current curls back into the swell.
type Current = { turns: number, slip: string, bead: string }
local CURRENTS: { [string]: Current } = table.freeze({
	Tide = table.freeze({ turns = 3, slip = TEAL, bead = BRASS }),
	Undertow = table.freeze({ turns = 4, slip = INK, bead = GREEN }),
})
local function tiles(d: Drawing, p: Paper, name: string, leaf: number, rebate: number)
	local current = CURRENTS[name]
	wave(p.hand, p.w, p.h, rebate, function(x, pitch, top, t)
		local cut = top * (0.44 + 0.18 * math.sin(2 * current.turns * math.pi * t))
		local width = pitch - 4 * leaf
		local base = -p.h / 2 + leaf
		d.stroke("Current", 1, x, base + cut / 2, width, cut, 0, current.slip)
		d.stroke("Foam", 1, x, base + cut + leaf * 2, width, leaf * 2, 0, WHITE)
		d.dot(
			"Bubble",
			1,
			x,
			top - p.h / 2 + pitch / 2,
			width * (0.5 + 0.22 * math.cos(t * math.pi * 12)),
			current.bead
		)
	end)
end

-- The five mobiles use distinct wheel divisions and matching pivot stones.
-- A thin annulus of the original brass boss shows around the inset stone.
type Wheel = { divisions: number, stone: string }
local WHEELS: { [string]: Wheel } = table.freeze({
	Fulcrum = table.freeze({ divisions = 3, stone = RED }),
	Pendulum = table.freeze({ divisions = 8, stone = GREEN }),
	Counterweight = table.freeze({ divisions = 4, stone = "Stainless" }),
	Equinox = table.freeze({ divisions = 6, stone = WHITE }),
	Spindle = table.freeze({ divisions = 12, stone = TEAL }),
})
local function mobile(d: Drawing, p: Paper, name: string, line: number)
	local w, h, hand = p.w, p.h, p.hand
	local wheel = WHEELS[name]
	local size = math.min(w, h)
	local pivot = h / 4
	d.dot("Axle", 1, 0, pivot, size / 6, INK)
	d.dot("Bearing", 2, 0, pivot, size / 8, BRASS)
	d.dot("Pivot", 3, 0, pivot, size / 12, wheel.stone)
	local x, drop = weight(w, h, hand, hand, line)
	local y = drop - size / 6
	d.dot("Hub", 2, x, y, size / 9, wheel.stone)
	d.dot("Pin", 3, x, y, size / 26, BRASS)
	for i = 1, wheel.divisions do
		local a = 2 * math.pi * i / wheel.divisions + QUARTER
		local u, v = math.cos(a), math.sin(a)
		d.stroke("Ray", 1, x + u * size * 0.104, y + v * size * 0.104, size * 0.048, size / 82, a, BRASS)
		d.dot("Rivet", 1, x + u * size * 0.145, y + v * size * 0.145, size / 50, wheel.stone)
	end
	local counter, shoulder = weight(w, h, -hand, hand, line)
	local step = size / 18
	for i = 1, 3 do
		d.stroke("Gauge", 1, counter, shoulder - step * (i - 0.5), (2 * i - 0.5) * step, step / 3, 0, BRASS)
	end
	for _, side in BOTH do
		local anchor = side * w / 4
		d.stroke("Clasp", 1, anchor, pivot, step, step, QUARTER / 2, INK)
		d.dot("Fastener", 2, anchor, pivot, step * 0.6, WHITE)
		d.dot("Finial", 1, side * w * 0.415, pivot, step, wheel.stone)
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

local function marks(bay: Bay, paper: Paper, leaf: number, line: number, rebate: number): { Mark }
	local result: { Mark } = {}
	local d = drawing(result)
	local name = bay.name
	if bay.medium == WEAVE then
		weave(d, paper, name, leaf)
	elseif bay.medium == "tiles" then
		tiles(d, paper, name, leaf, rebate)
	elseif bay.medium == "mobile" then
		mobile(d, paper, name, line)
	elseif bay.medium == "moon" then
		moonlight(d, paper, name, leaf)
	else
		ink(d, paper, name, leaf)
	end
	return result
end

return table.freeze({
	papers = papers,
	marks = marks,
	cloth = cloth,
	wave = wave,
	weight = weight,
	moon = moon,
	reed = reed,
})
