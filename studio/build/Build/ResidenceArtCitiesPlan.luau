--!strict
-- A04 backplates, in portrait metres from the frame centre and finished floor.
-- The sky is the illuminated Opal itself. Eight cut planes fill the half-leaf
-- behind the brass halo. Positive frame Z points away from the viewer.
local NAMES = table.freeze({ "Tokyo", "Seoul", "Shanghai", "Vancouver" })
local LAYERS = 8
local BOTH = table.freeze({ -1, 1 })
local PEARL, SILVER, STONE, GOLD = "Ceramic", "Stainless", "Paving", "Brass"
local TEAL, SAGE, SMOKE, IRON = "TealVelvet", "Celadon", "Concrete", "Fin"
local RED, AMBER, CLAY, BLUE = "Oxblood", "Oak", "Walnut", "RoyalVelvet"
local CUT = table.freeze({
	ridge = "Ridgeline",
	facet = "Facet",
	cap = "Snow",
	office = "Highrise",
	window = "Window",
	rail = "Rail",
	beam = "Beam",
	lamp = "Lamp",
	reflection = "Reflection",
	pier = "Pier",
	deck = "Deck",
	mast = "Mast",
	truss = "Truss",
	sail = "Sail",
	eave = "Eave",
	orb = "Orb",
})

export type Mark = {
	name: string,
	layer: number,
	ink: string,
	x: number,
	y: number,
	w: number,
	h: number,
	angle: number,
	round: boolean,
	rise: number,
}
type Scene = { edge: number, foot: number, marks: { Mark } }

local function plate(
	s: Scene,
	name: string,
	layer: number,
	ink: string,
	x: number,
	y: number,
	w: number,
	h: number
): Mark
	local cut =
		{ name = name, layer = layer, ink = ink, x = x, y = y, w = w, h = h, angle = 0, round = false, rise = 0 }
	table.insert(s.marks, cut)
	return cut
end
local function disc(s: Scene, name: string, layer: number, ink: string, x: number, y: number, r: number)
	plate(s, name, layer, ink, x, y, 2 * r, 2 * r).round = true
end
local function line(
	s: Scene,
	name: string,
	layer: number,
	ink: string,
	a: number,
	b: number,
	x: number,
	y: number,
	width: number
)
	local dx, dy = x - a, y - b
	plate(s, name, layer, ink, (a + x) / 2, (b + y) / 2, math.sqrt(dx * dx + dy * dy), width).angle = math.atan2(dy, dx)
end
local function taper(
	s: Scene,
	name: string,
	layer: number,
	ink: string,
	a: number,
	b: number,
	base: number,
	peak: number
)
	plate(s, name, layer, ink, (a + b) / 2, (base + peak) / 2, math.abs(b - a), peak - base).rise = math.sign(b - a)
end

-- The paired wedges share a summit. A short snowfield follows the upper
-- slopes at the exact pitch of the rock, leaving a dark spur down its face.
local function summit(
	s: Scene,
	layer: number,
	ink: string,
	a: number,
	x: number,
	b: number,
	base: number,
	peak: number,
	snow: number
)
	for _, edge in { a, b } do
		taper(s, CUT.ridge, layer, ink, edge, x, base, peak)
		if snow > 0 then
			local fraction = if edge < x then snow else snow * 0.64
			taper(s, CUT.cap, layer + 1, PEARL, x + (edge - x) * fraction, x, peak - (peak - base) * fraction, peak)
		end
	end
end

-- Distant blocks leave the ridge visible. The closer facades carry an
-- alternating lit and unlit ribbon, plus a vertical blade of reflected sky.
local function skyline(s: Scene, bank: number, heights: { number }, phase: number, shade: string, light: string)
	local pitch = 2 * s.edge / #heights
	for i, high in heights do
		local x = -s.edge + (i - 0.5) * pitch
		local beyond = high + 0.22 + 0.45 * math.cos(i * phase) ^ 2
		plate(
			s,
			CUT.office,
			3,
			if i % 2 == 0 then SILVER else SMOKE,
			x,
			(bank + beyond) / 2,
			pitch * 0.91,
			beyond - bank
		)
		local width = pitch * (if i % 3 == 0 then 0.66 else 0.83)
		local glass = if i % 2 == 0 then IRON else shade
		plate(s, CUT.office, 4, glass, x, (bank + high) / 2, width, high - bank)
		plate(s, CUT.facet, 5, light, x - width * 0.37, (bank + high) / 2, width * 0.1, high - bank)
		-- Recessed plant rooms, split crowns and aerials give each
		-- near block a distinct outline against its paler neighbour.
		if (i + phase) % 3 == 0 then
			plate(s, CUT.deck, 4, shade, x, high + 0.063, width * 0.68, 0.126)
			plate(s, CUT.mast, 4, IRON, x + width * 0.178, high + 0.245, 0.025, 0.238)
			disc(s, CUT.lamp, 5, PEARL, x + width * 0.178, high + 0.364, 0.027)
		elseif (i + phase) % 3 == 1 then
			for _, side in BOTH do
				local height = 0.15 + side * 0.058
				plate(s, CUT.deck, 4, shade, x + side * width * 0.248, high + height / 2, width * 0.368, height)
			end
		end
		local rows = math.floor((high - bank) / 0.17)
		for j = 1, rows do
			if (i * phase + j) % 4 ~= 0 then
				local y = high - (j - 0.25) * 0.17
				local lamps = if (i + j) % 3 == 0 then AMBER else PEARL
				local span = if j % 3 == 0 then 0.31 else 0.55
				plate(s, CUT.window, 5, lamps, x + width * 0.09, y, width * span, 0.048)
			end
		end
	end
end

local function evening(s: Scene, x: number, y: number, sky: string)
	disc(s, "Afterglow", 1, sky, x, y, 0.49)
	disc(s, "Sun", 2, PEARL, x, y, 0.377)
	for i = -2, 2 do
		local u = x + math.sin(2 * i) * 0.13
		plate(s, "Cirrus", 3, if i % 2 == 0 then STONE else AMBER, u, y - 0.23 + i * 0.087, 0.91 - 0.068 * i, 0.027)
	end
	for i = 1, 8 do
		local u = -x + 0.41 * math.sin(i * 2)
		disc(s, "FirstStars", 1, if i % 2 == 0 then PEARL else GOLD, u, 6.46 + i * 0.157, 0.018 + 0.005 * (i % 3))
	end
end

-- River glints break into narrower fragments towards the viewer. Keep the
-- brightest clusters near the centre, under the lights on either bank.
local function water(s: Scene, bank: number, colour: string, phase: number)
	local depth = bank - s.foot
	plate(s, "Water", 1, colour, 0, bank - depth / 2, s.edge * 2, depth)
	local columns = 13
	local pitch = 2 * s.edge / columns
	for i = 1, columns do
		local x = (i - (columns + 1) / 2) * pitch
		local ink = if i % 3 == 0 then AMBER elseif i % 2 == 1 then SILVER else SAGE
		for j = 1, 5 do
			local dx = pitch * 0.13 * math.sin(i + j * phase)
			local y = bank - depth * (j + 0.14 * math.cos(i + j)) / 6
			plate(s, CUT.reflection, 2, ink, x + dx, y, pitch * (0.83 - 0.108 * j), 0.025 + 0.021 * math.cos(j + i) ^ 2)
		end
	end
end

-- Tokyo Tower. Open red lattice, white sleeves and two observation levels.
-- The taper changes pitch at the lower deck, above the flared legs.
local function tokyoTower(s: Scene)
	local x = 2.03
	local nodes = { { 3.21, 0.448 }, { 3.88, 0.29 }, { 4.6, 0.178 }, { 5.22, 0.136 }, { 5.79, 0.096 }, { 6.32, 0.061 } }
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		local ink = if i == 4 then PEARL else RED
		for _, side in BOTH do
			local u, v = x + side * a[2], x + side * b[2]
			line(s, CUT.truss, 6, ink, u, a[1] + 0.012, v, b[1] - 0.012, 0.064)
			line(
				s,
				CUT.truss,
				if side < 0 then 7 else 8,
				if i % 2 == 0 then GOLD else PEARL,
				u,
				a[1] + 0.094,
				x - side * b[2],
				b[1] - 0.094,
				0.027
			)
		end
	end
	for i, node in nodes do
		local y, r = node[1], node[2]
		local lookout = i == 3 or i == 6
		plate(
			s,
			CUT.deck,
			7,
			if lookout then IRON else RED,
			x,
			y,
			2 * r + (if lookout then 0.23 else 0.065),
			if lookout then 0.15 else 0.048
		)
		if lookout then
			plate(s, CUT.window, 8, PEARL, x, y, 2 * r + 0.165, 0.047)
		end
	end
	local base = nodes[#nodes][1] + 0.075
	for i = 1, 8 do
		plate(s, CUT.mast, 6, if i % 2 == 0 then RED else PEARL, x, base + (i - 0.5) * 0.136, 0.111 - 0.009 * i, 0.136)
	end
	disc(s, CUT.lamp, 7, GOLD, x, base + 8 * 0.136, 0.055)
end

local function tokyo(s: Scene)
	evening(s, -1.94, 6.7, RED)
	summit(s, 1, SMOKE, -s.edge, -1.61, 0.62, 3.02, 5.89, 0.28)
	local street = 1.54
	water(s, street, IRON, 2)
	skyline(
		s,
		street,
		{ 3.72, 4.09, 3.17, 3.58, 4.01, 3.41, 3.03, 3.54, 3.79, 4.27, 3.61, 3.26, 3.1, 3.54 },
		3,
		CLAY,
		AMBER
	)
	tokyoTower(s)
	-- A local train on the viaduct, seen above its lit shopfronts.
	for i = -2, 2 do
		local x = i * 0.996
		plate(s, CUT.pier, 6, SMOKE, x, (s.foot + 2.13) / 2, 0.106, 2.13 - s.foot)
		plate(s, CUT.deck, 6, STONE, x, 2.565, 0.97, 0.45)
		plate(s, CUT.rail, 7, TEAL, x, 2.404, 0.97, 0.069)
		plate(s, CUT.deck, 6, SILVER, x, 2.831, 0.55, 0.082)
		line(s, "Pantograph", 7, IRON, x - 0.22, 2.872, x + 0.09, 3.037, 0.032)
		plate(s, CUT.rail, 8, IRON, x + 0.09, 3.037, 0.17, 0.042)
		for j = -2, 2 do
			plate(s, CUT.window, 7, if math.abs(j) == 2 then IRON else GOLD, x + j * 0.182, 2.615, 0.131, 0.152)
		end
	end
	plate(s, CUT.beam, 6, IRON, 0, 2.22, 2 * s.edge, 0.18)
	plate(s, CUT.rail, 7, GOLD, 0, 2.31, 2 * s.edge, 0.045)
	plate(s, "Catenary", 6, IRON, 0, 3.052, 2 * s.edge, 0.02)
end

-- A hilltop pavilion on the opposite bank. Upswept roof tips flank
-- the stepped ridge and small brass finial.
local function pavilion(s: Scene)
	local x = -1.917
	for j = -2, 2 do
		plate(s, CUT.pier, 6, CLAY, x + j * 0.169, 4.386, 0.061, 0.695)
	end
	plate(s, CUT.beam, 7, RED, x, 4.663, 0.788, 0.109)
	plate(s, CUT.eave, 6, TEAL, x, 4.774, 1.093, 0.081)
	for _, side in BOTH do
		taper(s, CUT.eave, 6, TEAL, x + side * 0.465, x, 4.8145, 5.063)
		line(s, CUT.eave, 7, IRON, x + side * 0.41, 4.761, x + side * 0.581, 4.868, 0.049)
		line(s, CUT.eave, 7, GOLD, x + side * 0.066, 5.064, x + side * 0.417, 4.875, 0.018)
	end
	disc(s, CUT.lamp, 7, GOLD, x, 5.093, 0.05)
end

-- Namsan and the N Seoul Tower. Rings around the observation drum, a
-- bright antenna tip and a continuous paired arch across the Han.
local function seoul(s: Scene)
	local bank = 2.57
	evening(s, -1.82, 6.93, SAGE)
	summit(s, 1, SAGE, -s.edge, -2.15, -0.51, bank, 5.97, 0)
	summit(s, 2, SMOKE, -s.edge, -1.37, 0.17, bank, 5.19, 0)
	summit(s, 1, SAGE, -0.35, 1.33, s.edge, bank, 5.43, 0)
	summit(s, 2, TEAL, 0.17, 1.72, s.edge, bank, 4.94, 0)
	water(s, bank, TEAL, 3)
	skyline(
		s,
		bank,
		{ 3.99, 3.52, 4.04, 3.87, 3.62, 4.11, 3.66, 3.94, 3.77, 3.58, 3.72, 3.96, 3.45, 3.6, 3.52 },
		2,
		CLAY,
		STONE
	)
	local x = 1.72
	pavilion(s)
	plate(s, "Namsan", 4, STONE, x, 5.315, 0.105, 1.07)
	plate(s, CUT.facet, 5, GOLD, x + 0.033, 5.29, 0.032, 1.02)
	plate(s, CUT.mast, 4, SILVER, x, 6.63, 0.056, 1.56)
	for i = 1, 3 do
		plate(
			s,
			CUT.deck,
			5,
			if i == 2 then SAGE else PEARL,
			x,
			5.955 + i * 0.131,
			0.47 - math.abs(i - 2) * 0.068,
			0.115
		)
		plate(s, CUT.window, 6, IRON, x, 5.955 + i * 0.131, 0.39 - math.abs(i - 2) * 0.068, 0.052)
	end
	for i = 1, 5 do
		plate(s, CUT.mast, 5, if i % 2 == 0 then RED else GOLD, x, 6.49 + i * 0.16, 0.105 - i * 0.01, 0.075)
	end
	disc(s, CUT.lamp, 5, PEARL, x, 7.43, 0.049)
	plate(s, CUT.deck, 5, IRON, x, 5.868, 0.296, 0.077)
	plate(s, CUT.beam, 6, IRON, 0, 2.51, s.edge * 2, 0.153)
	plate(s, CUT.rail, 7, GOLD, 0, 2.51, s.edge * 2, 0.039)
	for i = -1, 1 do
		plate(s, CUT.pier, 4, SMOKE, i * 1.194, 2.13, 0.16, 0.66)
	end
	for _, side in BOTH do
		local mid = side * 1.762
		for j = -5, 5 do
			local u = mid + j * 0.139
			local h = 3.14 - j * j * 0.019
			plate(s, "Hanger", 6, PEARL, u, (2.59 + h) / 2, 0.021, h - 2.59)
			disc(s, CUT.lamp, 8, PEARL, u, h, 0.039)
			if j < 5 then
				local a, b = u + 0.139, h - (2 * j + 1) * 0.019
				line(s, CUT.truss, 7, RED, u + 0.012, h + (b - h) * 0.086, a - 0.012, b - (b - h) * 0.086, 0.054)
			end
		end
	end
end

-- The Shanghai Tower's curving facade: change the offset and width of
-- each course together, then trace the twisting seam in stainless steel.
local function twist(s: Scene, bank: number)
	local step = 0.156
	for i = 1, 30 do
		local t = (i - 0.5) / 30
		local x = -1.94 + 0.078 * math.sin(5 * t)
		local w = 0.712 - 0.257 * t
		local y = bank + (i - 0.5) * step
		local seam = x + 0.31 * w * math.sin(5 * t + 1)
		plate(s, "ShanghaiTower", 6, TEAL, x, y, w, step)
		plate(s, CUT.window, 7, if i % 5 == 0 then AMBER else SAGE, x, y, w * 0.91, 0.041)
		plate(s, CUT.facet, 8, SILVER, seam, y, 0.039, step)
	end
end

-- The Pearl's sloping tripod carries two spherical decks and a third
-- small observation pod tucked under the red antenna.
local function pearl(s: Scene, bank: number)
	local x = 1.97
	plate(s, CUT.mast, 6, SILVER, x, (bank + 7.36) / 2, 0.058, 7.36 - bank)
	for _, side in BOTH do
		plate(s, CUT.mast, 6, STONE, x + side * 0.112, (bank + 5.71) / 2, 0.065, 5.71 - bank)
		line(s, CUT.truss, 6, CLAY, x + side * 0.527, bank, x + side * 0.21, 3.69, 0.093)
	end
	for _, node in { { 3.78, 0.407 }, { 5.638, 0.326 }, { 6.66, 0.123 } } do
		local y, r = node[1], node[2]
		disc(s, CUT.orb, 7, RED, x, y, r)
		disc(s, "Pearl", 8, AMBER, x - r * 0.31, y + r * 0.454, r * 0.247)
		for i = -1, 1 do
			plate(
				s,
				CUT.window,
				8,
				if i == 0 then GOLD else PEARL,
				x,
				y + i * r * 0.165,
				r * (1.88 - math.abs(i) * 0.22),
				r * 0.078
			)
		end
	end
	for i = 1, 4 do
		plate(s, CUT.mast, 7, RED, x, 6.77 + i * 0.148, 0.082, 0.059)
	end
	for i = 1, 3 do
		plate(s, CUT.deck, 7, IRON, x, 4.33 + i * 0.23, 0.334, 0.063)
	end
end
local function shanghai(s: Scene)
	local bank = 2.39
	evening(s, -1.43, 6.94, RED)
	water(s, bank, IRON, 4)
	skyline(
		s,
		bank,
		{ 4.79, 4.21, 4.85, 4.27, 5.14, 4.06, 3.85, 4.45, 4.23, 3.69, 4.44, 4.93, 3.83, 4.21, 3.94, 3.56 },
		3,
		BLUE,
		SILVER
	)
	twist(s, bank)
	pearl(s, bank)
	-- The stepped customs house and its clock face rise behind the quay.
	plate(s, CUT.deck, 6, STONE, 1.19, 3.397, 0.383, 2.014)
	plate(s, CUT.deck, 6, AMBER, 1.19, 4.484, 0.251, 0.16)
	disc(s, "Clock", 7, IRON, 1.19, 4.176, 0.145)
	line(s, "MinuteHand", 8, PEARL, 1.19, 4.176, 1.19, 4.288, 0.018)
	line(s, "HourHand", 8, PEARL, 1.199, 4.185, 1.276, 4.185, 0.018)
	for j = 1, 12 do
		local a = math.pi * j / 6
		disc(s, "Hour", 8, GOLD, 1.19 + 0.128 * math.cos(a), 4.176 + 0.128 * math.sin(a), 0.009)
	end
	for i = 1, 4 do
		plate(s, CUT.window, 7, CLAY, 1.19, 2.38 + i * 0.347, 0.224, 0.148)
	end
	-- The Bund promenade under the towers, low lamps facing the ferry.
	plate(s, CUT.rail, 4, CLAY, 0, bank - 0.066, s.edge * 2, 0.132)
	for i = -8, 8 do
		local x = i * 0.302
		disc(s, CUT.lamp, 5, if i % 2 == 0 then PEARL else GOLD, x, bank - 0.055, 0.037)
		plate(s, CUT.reflection, 3, if i % 2 == 0 then RED else GOLD, x, bank - 0.315, 0.053, 0.266)
	end
end

-- North Shore peaks, Burrard Inlet and the five asymmetric white roof
-- sails of Canada Place. The ferry moves through a seam of gold light.
local function vancouver(s: Scene)
	local bank = 2.51
	evening(s, -1.88, 7.262, SAGE)
	water(s, bank, TEAL, 5)
	summit(s, 1, SMOKE, -s.edge, -1.62, -0.42, bank, 6.63, 0.31)
	summit(s, 1, SILVER, -0.42, 1.68, s.edge, bank, 6.53, 0.28)
	summit(s, 2, SAGE, -s.edge, -2.31, -0.59, bank, 5.14, 0.2)
	summit(s, 2, SAGE, -0.59, 0.84, s.edge, bank, 5.33, 0.21)
	skyline(s, bank, { 4.17, 3.66, 4.28, 3.56, 3.91, 4.18, 4.07, 3.71, 3.57, 4.18, 3.62, 4.35, 4.02 }, 2, TEAL, SAGE)
	-- Harbour Centre's saucer on the far shore.
	plate(s, "HarbourCentre", 6, SMOKE, -1.24, 3.724, 0.112, 2.428)
	plate(s, CUT.deck, 7, IRON, -1.24, 4.721, 0.485, 0.185)
	plate(s, CUT.window, 8, SAGE, -1.24, 4.721, 0.408, 0.067)
	plate(s, CUT.mast, 6, SILVER, -1.24, 5.038, 0.032, 0.2)
	for i = 1, 5 do
		local x = 0.922 + (i - 1) * 0.327
		local top = 3.33 + i * 0.11
		taper(s, CUT.sail, 6, PEARL, x - 0.248, x, 2.736, top)
		taper(s, CUT.sail, 6, STONE, x + 0.061, x, 2.736, top)
		line(s, CUT.mast, 7, SILVER, x, 2.736, x, top + 0.059, 0.021)
	end
	plate(s, CUT.deck, 6, IRON, 1.589, 2.623, 1.837, 0.226)
	plate(s, CUT.window, 7, AMBER, 1.589, 2.623, 1.69, 0.083)
	plate(s, "Ferry", 4, PEARL, -1.75, 1.84, 1.061, 0.201)
	plate(s, CUT.deck, 4, STONE, -1.81, 2.021, 0.736, 0.161)
	plate(s, CUT.mast, 4, GOLD, -1.88, 2.215, 0.046, 0.227)
	for i = -2, 2 do
		plate(s, CUT.window, 5, TEAL, -1.81 + i * 0.134, 2.021, 0.09, 0.076)
	end
	plate(s, "Wake", 4, PEARL, -2.19, 1.697, 0.606, 0.031)
end

local SCENES = table.freeze({ tokyo, seoul, shanghai, vancouver })
local function draw(index: number, halfWidth: number, bottom: number, leaf: number): { Mark }
	local scene: Scene = { edge = halfWidth - 2 * leaf, foot = bottom + 2 * leaf, marks = {} }
	SCENES[index](scene)
	return scene.marks
end

local function depth(leaf: number, layer: number): (number, number)
	local stock = leaf / (LAYERS * 2)
	return leaf - (layer - 0.5) * stock, stock
end

return table.freeze({ names = NAMES, draw = draw, depth = depth })
