--!strict
-- Cut the mounted pictures in their own frames, in either construction
-- or world coordinates. The folded paper templates locate the petals and
-- their stems. Keep the artists' heads, hands, city plates and flower centres.
-- preview returns detached relief and exact withdrawals. fit is for a fresh
-- detached apartment only.
local N = require("./ResidenceNative")
local Survey = require("./Residence93FitoutSurvey")
local Art = require("./ResidenceArt")
local Figures = require("./ResidenceArtFiguresPlan")
local Drawing = require("./ResidenceArtFigures")
local C = require("./Residence93CraftKit")
local Relief = require("./Residence93Relief")
local Form = require("./Residence93Form")
local River = require("./Residence93HallRiver")
local K, M, P = N.Kit, N.MetresPerStud, N.P
local D = K.Detail
local LEAF = D.SEAM_W * M / 2
local FOIL = D.WELT_D * M / 2
local NAME = table.freeze({
	root = "HallRelief",
	paper = "Brush",
	petal = "Petal",
	blank = "Leaf",
	blade = "Frond",
	arc = "Silk",
	wave = "Fold",
	stud = "Pearl",
	trim = "Fillet",
	turn = "Lapel",
	stem = "Stem",
	bud = "Bud",
})
local SIDES = table.freeze({ -1, 1 })
local TURN = CFrame.Angles(math.pi / 2, 0, 0)
type Die = { part: BasePart, pivot: Vector3, scale: Vector3, offset: number, span: number }
type Stock = { [string]: Die }
type Canvas = { group: Model, frame: CFrame, dies: Stock, gauge: number }

-- One normalized stamping tool per silhouette. T runs from stem to tip.
-- The two edges can turn together, as in the hanging folds, or independently,
-- as in a cupped petal. Cut across the paper, joining the actual sloped edges.
local function mould(jig: Folder, key: string, shape: (number) -> (number, number)): Die
	local nodes: { { number } } = {}
	local lo, hi = math.huge, -math.huge
	local sections = 24 -- stations along one drawn outline
	for i = 0, sections do
		local t = i / sections
		local centre, half = shape(t)
		lo, hi = math.min(lo, centre - half), math.max(hi, centre + half)
		table.insert(nodes, { t, centre - half, centre + half })
	end
	local plane = Relief.drawing(key, CFrame.new(), 2, 2)
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		plane.sheet(key, 0, P.Ceramic, { { a[2], a[1] }, { a[3], a[1] }, { b[3], b[1] }, { b[2], b[1] } })
	end
	local blanks: { BasePart } = {}
	for _, part in plane.model:GetChildren() do
		assert(part:IsA("BasePart"))
		-- Thicken the blank for CSG. Keep the first operand axis-aligned.
		local s = part.Size
		if part:IsA("Part") then
			part.Size = Vector3.new(s.X, s.Y, 1)
			table.insert(blanks, 1, part)
		else
			part.Size = Vector3.new(1, s.Y, s.Z)
			table.insert(blanks, part)
		end
	end
	local blank = Form.combine(jig, key, blanks, {}, P.Ceramic, C.DECOR)
	plane.model:Destroy()
	local box, size = blank.ExtentsCFrame, blank.ExtentsSize
	local right = (box.RightVector - blank.CFrame.RightVector).Magnitude
	local up = (box.UpVector - blank.CFrame.UpVector).Magnitude
	assert(math.max(right, up) < D.JOINT_TOL, "Residence93HallArt: tilted mould")
	local function fraction(v: Vector3): Vector3
		return Vector3.new(v.X / size.X, v.Y / size.Y, v.Z / size.Z)
	end
	return {
		part = blank,
		pivot = fraction(box:PointToObjectSpace(blank.Position)),
		scale = fraction(blank.Size),
		offset = (hi + lo) / (2 * (hi - lo)),
		span = hi - lo,
	}
end

local function tools(jig: Folder): Stock
	return {
		[NAME.arc] = mould(jig, NAME.arc, function(t)
			local bow = t * (1 - t)
			return bow, bow * (0.23 + 0.47 * t)
		end),
		[NAME.wave] = mould(jig, NAME.wave, function(t)
			local rise = t * (1 - t)
			return 4 * rise * (t - 0.5), rise * (0.59 + t)
		end),
		[NAME.petal] = mould(jig, NAME.petal, function(t)
			return t * (1 - t) * 0.45, (0.16 + t) * math.sqrt(t * (1 - t))
		end),
		[NAME.blade] = mould(jig, NAME.blade, function(t)
			local rise = t * (1 - t)
			return -rise * 0.58, rise * (1.63 - t)
		end),
	}
end

-- A mark starts and ends on the chord. The sign of its width reverses
-- the curl. X/Y are in the same metre frame as the original portrait drawing.
local function sweep(
	c: Canvas,
	key: string,
	name: string,
	fromX: number,
	fromY: number,
	toX: number,
	toY: number,
	width: number,
	layer: number,
	finish: N.Finish
)
	local die = c.dies[key]
	local x, y = toX - fromX, toY - fromY
	local length = math.sqrt(x * x + y * y)
	local shape = die.part:Clone()
	assert(shape:IsA("UnionOperation"))
	local size = Vector3.new(math.abs(width), length, c.gauge) / M
	local function scale(v: Vector3): Vector3
		return Vector3.new(v.X * size.X, v.Y * size.Y, v.Z * size.Z)
	end
	local face = C.offset(c.frame, (fromX + toX) / 2, (fromY + toY) / 2, -(layer - 0.5) * c.gauge)
		* CFrame.Angles(0, if width < 0 then math.pi else 0, 0)
	local turn = math.atan2(-math.sign(width) * x, y)
	shape.Name = name
	shape.Size = scale(die.scale)
	shape.CFrame = face
		* CFrame.Angles(0, 0, turn)
		* CFrame.new(die.offset * size.X, 0, 0)
		* CFrame.new(scale(die.pivot))
	shape.UsePartColor = true
	K.finish(shape, finish, C.DECOR)
	shape.CanQuery = false
	shape.Parent = c.group
end

local function pearl(c: Canvas, x: number, y: number, r: number, layer: number, tone: N.Finish)
	local at = C.offset(c.frame, x, y, -(layer - 0.5) * c.gauge)
	C.solid(c.group, NAME.stud, at * TURN, 2 * r, 2 * r, c.gauge, r, tone)
end

local function fold(c: Canvas, x: number, y: number, a: number, b: number, w: number, layer: number, tone: N.Finish)
	sweep(c, NAME.wave, NAME.wave, x, y, a, b, w, layer, tone)
end

local function silk(c: Canvas, x: number, y: number, a: number, b: number, w: number, layer: number, tone: N.Finish)
	sweep(c, NAME.arc, NAME.arc, x, y, a, b, w, layer, tone)
end

type Plate = (string, number, N.Finish, Figures.Profile) -> ()

local function cutter(group: Model, frame: CFrame): Plate
	return function(key, layer, finish, rows)
		local p = Relief.drawing(key, CFrame.new(), 1, 1)
		for i = 2, #rows do
			local a, b = rows[i - 1], rows[i]
			p.sheet(key, 0, finish, {
				{ a[2] + 0.5, a[1] + 0.5 },
				{ a[3] + 0.5, a[1] + 0.5 },
				{ b[3] + 0.5, b[1] + 0.5 },
				{ b[2] + 0.5, b[1] + 0.5 },
			})
		end
		local blanks: { BasePart } = {}
		for _, piece in p.model:GetChildren() do
			assert(piece:IsA("BasePart"))
			local s, t = piece.Size, LEAF / M
			piece.Size = if piece:IsA("Part") then Vector3.new(s.X, s.Y, t) else Vector3.new(t, s.Y, s.Z)
			piece.CFrame = CFrame.new(0, 0, -piece.Position.Z) * piece.CFrame
			table.insert(blanks, piece)
		end
		local plate = Form.combine(group, key, blanks, {}, finish, C.DECOR)
		plate.CFrame = C.offset(frame, 0, 0, -layer * LEAF) * plate.CFrame
		plate.CanQuery = false
		p.model:Destroy()
	end
end

local HEM = 2.84
local INKS: { [string]: N.Finish } = table.freeze({
	Skirt = P.Hood,
	Blazer = P.Hood,
	LeftSleeve = P.Hood,
	RightSleeve = P.Hood,
	Welt = P.Black,
	[NAME.turn] = P.Black,
})
local TONE: N.Finish = { P.Ceramic[1], P.Stone[2] }
local WHITE = K.Profile.Finish.SilkIvory

local function lower(cut: Plate)
	for _, x in { -0.26, 0.34 } do
		cut("Figure", 3, TONE, {
			{ 1.052, x - 0.079, x + 0.201 },
			{ 1.159, x - 0.086, x + 0.116 },
			{ 1.278, x - 0.081, x + 0.074 },
			{ 1.441, x - 0.088, x + 0.081 },
			{ 1.795, x - 0.13, x + 0.12 },
			{ 2.074, x - 0.161, x + 0.139 },
			{ 2.21, x - 0.165, x + 0.144 },
			{ 2.382, x - 0.156, x + 0.138 },
			{ 2.521, x - 0.146, x + 0.133 },
			{ 2.63, x - 0.15, x + 0.142 },
			{ HEM + 0.12, x - 0.18, x + 0.164 },
		})
		cut("Heel", 2, P.Hood, {
			{ 0.91, x - 0.09, x - 0.037 },
			{ 1.01, x - 0.091, x - 0.023 },
			{ 1.121, x - 0.106, x + 0.013 },
		})
		cut("Court", 4, P.Hood, {
			{ 0.91, x + 0.132, x + 0.356 },
			{ 0.94, x + 0.082, x + 0.412 },
			{ 0.983, x + 0.027, x + 0.39 },
			{ 1.026, x - 0.052, x + 0.314 },
			{ 1.048, x - 0.108, x + 0.248 },
			{ 1.076, x - 0.109, x + 0.191 },
			{ 1.094, x - 0.111, x + 0.075 },
			{ 1.14, x - 0.105, x - 0.025 },
			{ 1.181, x - 0.102, x - 0.065 },
		})
	end
	cut("Skirt", 5, INKS.Skirt, {
		{ HEM, -0.516, 0.542 },
		{ 3.348, -0.526, 0.552 },
		{ 3.748, -0.532, 0.556 },
		{ 4.125, -0.462, 0.47 },
	})
end

local function upper(cut: Plate)
	cut("Blazer", 7, INKS.Blazer, {
		{ 3.582, -0.534, 0.53 },
		{ 3.618, -0.574, 0.571 },
		{ 3.799, -0.564, 0.567 },
		{ 4.042, -0.509, 0.521 },
		{ 4.355, -0.431, 0.451 },
		{ 4.541, -0.414, 0.429 },
		{ 4.743, -0.432, 0.447 },
		{ 5.212, -0.543, 0.531 },
		{ 5.619, -0.644, 0.612 },
		{ 5.827, -0.69, 0.641 },
		{ 5.925, -0.463, 0.432 },
	})
	cut("Blouse", 8, WHITE, {
		{ 4.682, -0.048, 0.029 },
		{ 5.32, -0.196, 0.179 },
		{ 5.825, -0.242, 0.228 },
	})
	cut("LeftSleeve", 8, INKS.LeftSleeve, {
		{ 3.523, -0.956, -0.704 },
		{ 4.328, -0.929, -0.586 },
		{ 4.619, -0.909, -0.544 },
		{ 5.57, -0.795, -0.446 },
		{ 5.757, -0.754, -0.403 },
		{ 5.84, -0.671, -0.398 },
	})
	cut("RightSleeve", 8, INKS.RightSleeve, {
		{ 4.326, 0.568, 0.958 },
		{ 4.58, 0.487, 0.937 },
		{ 5.598, 0.427, 0.736 },
		{ 5.77, 0.42, 0.706 },
		{ 5.835, 0.406, 0.646 },
	})
end

local function edges(cut: Plate, side: number)
	local function pair(key: string, layer: number, finish: N.Finish, rows: Figures.Profile)
		if side < 0 then
			for _, row in rows do
				row[2], row[3] = -row[3], -row[2]
			end
		end
		cut(key, layer, finish, rows)
	end
	pair(NAME.turn, 9, INKS[NAME.turn], {
		{ 4.599, 0.008, 0.014 },
		{ 4.908, 0.051, 0.14 },
		{ 5.311, 0.123, 0.324 },
		{ 5.483, 0.152, 0.39 },
		{ 5.537, 0.164, 0.269 },
		{ 5.588, 0.174, 0.343 },
		{ 5.85, 0.211, 0.26 },
	})
	pair("Collar", 10, WHITE, {
		{ 5.44, 0.216, 0.221 },
		{ 5.605, 0.112, 0.251 },
		{ 5.748, 0.015, 0.209 },
		{ 5.815, 0.159, 0.188 },
	})
	pair("Welt", 8, INKS.Welt, {
		{ 3.906, 0.421, 0.472 },
		{ 3.962, 0.148, 0.462 },
		{ 4.022, 0.147, 0.183 },
	})
end

local function commuter(group: Model, frame: CFrame)
	local cut = cutter(group, frame)
	lower(cut)
	upper(cut)
	for _, side in SIDES do
		edges(cut, side)
	end
	cut("Cuff", 7, WHITE, { { 3.468, -0.944, -0.711 }, { 3.54, -0.936, -0.719 } })
	cut("Cuff", 7, WHITE, { { 4.27, 0.623, 0.94 }, { 4.35, 0.596, 0.931 } })
	cut("Placket", 9, P.Stone, { { 4.738, -0.037, -0.011 }, { 5.789, -0.026, -0.005 } })
	for _, y in { 4.899, 5.12, 5.341, 5.562 } do
		local at = C.offset(frame, 0.017, y, -10 * LEAF) * TURN
		C.solid(group, "Button", at, 0.054, 0.054, LEAF, 0.027, K.Profile.Finish.Pearl)
	end
end

local function november(c: Canvas)
	fold(c, 0.03, 5.98, -2.04, 5.91, -0.71, 1, P.Oxblood)
	fold(c, -0.05, 5.98, -1.94, 5.88, -0.49, 2, P.Brass)
	fold(c, 0.28, 5.95, 0.48, 4.82, 0.43, 3, P.Oxblood)
	silk(c, -0.69, 5.67, -1.03, 3.67, -0.44, 2, P.CognacLeather)
	silk(c, -0.66, 5.64, -0.95, 3.75, -0.26, 3, P.Fin)
	silk(c, 0.58, 5.71, 0.72, 4.04, 0.42, 2, P.Fin)
	fold(c, -0.28, 4.29, -1.64, 2.13, 0.8, 2, P.CognacLeather)
	fold(c, -0.25, 4.31, -1.55, 2.11, 0.61, 3, P.Walnut)
	fold(c, 0.23, 4.31, 0.82, 1.98, -0.6, 4, P.Fin)
	silk(c, -1.45, 2.16, 0.65, 2.14, -0.35, 5, P.Brass)
	silk(c, 0.35, 4.76, 1.54, 4.19, 0.45, 5, P.CognacLeather)
end

local function portrait(group: Model, panel: Instance, dies: Stock)
	local glass = C.part(C.one(panel, "Mount"), "ChampagneGlass")
	local frame =
		C.offset(glass.CFrame, 0, -glass.Size.Y * M / 2 - N.Plan.Core.baseTop, glass.Size.Z * M / 2 + 12 * FOIL)
	november({ group = group, dies = dies, frame = frame, gauge = FOIL })
end

local function concertStrips(art: Instance, old: { Instance })
	local picture = C.one(art, Figures.titles[2])
	local inlay = C.one(C.one(picture, Figures.names.portrait), Figures.names.inlay)
	local light = C.part(picture, Figures.names.opal)
	local origin = C.offset(light.CFrame, 0, -light.Size.Y * M / 2 - N.Plan.Core.baseTop, -light.Size.Z * M / 2 - LEAF)
	local bars = C.parts(inlay, NAME.trim)
	local tol = D.JOINT_TOL
	local function remove(layer: number, x: number, y: number, a: number, b: number, width: number, tone: string)
		local depth, gauge = Figures.depth(LEAF, layer)
		local at = C.offset(origin, (x + a) / 2, (y + b) / 2, -depth) * CFrame.Angles(0, 0, math.atan2(b - y, a - x))
		local size = Vector3.new(math.sqrt((a - x) ^ 2 + (b - y) ^ 2), width, gauge) / M
		local match: BasePart? = nil
		for _, p in bars do
			if (at.Position - p.Position).Magnitude <= tol and (p.Size - size).Magnitude <= tol then
				assert(
					match == nil
						and p:IsA("Part")
						and p.Shape == Enum.PartType.Block
						and (p.CFrame.RightVector - at.RightVector).Magnitude <= tol
						and (p.CFrame.UpVector - at.UpVector).Magnitude <= tol
						and p.Material == P[tone][1],
					"Residence93HallArt: altered Concert strip"
				)
				match = p
			end
		end
		assert(match ~= nil, "Residence93HallArt: missing Concert strip")
		table.insert(old, match)
	end
	for _, side in SIDES do
		Figures.ranks(side, remove)
	end
end

local function sprig(
	c: Canvas,
	x: number,
	y: number,
	a: number,
	b: number,
	width: number,
	layer: number,
	stock: N.Finish
)
	sweep(c, NAME.blade, NAME.stem, x, y, a, b, width, layer, stock)
end

-- Add the curling tips at the outer edges of the blossom spray and a
-- spray of falling petals below the branch. Leave the metal centres exposed.
local function spring(c: Canvas)
	silk(c, -1.34, -0.69, -0.14, -0.07, 0.21, 6, P.Walnut)
	silk(c, -0.94, -0.28, -0.96, 0.58, -0.11, 7, P.Bark)
	sprig(c, -0.94, 0.16, -0.61, 0.54, 0.16, 7, P.TealVelvet)
	sprig(c, -0.93, 0.08, -1.29, 0.24, -0.12, 8, P.Celadon)
	sprig(c, -0.55, -0.32, -0.26, -0.53, 0.16, 7, P.TealVelvet)
	sprig(c, 0.19, 0.31, 0.16, 0.75, 0.1, 7, P.Celadon)
	sprig(c, 0.47, 0.06, 0.81, -0.14, -0.18, 8, P.TealVelvet)
	sprig(c, 0.86, 0.15, 1.19, 0.38, -0.14, 7, P.TealVelvet)
	for _, p in { { 0.06, -0.16 }, { 0.63, -0.36 }, { 0.92, -0.67 }, { 0.21, -0.71 } } do
		sweep(c, NAME.petal, NAME.bud, p[1], p[2], p[1] + 0.12, p[2] - 0.08, 0.076, 6, P.Oxblood)
	end
end

local function summer(c: Canvas)
	sprig(c, -0.17, -0.75, 1.27, -0.51, -0.25, 6, P.Celadon)
	silk(c, -0.21, -0.81, 1.23, -0.54, -0.14, 7, P.Brass)
	sprig(c, 0.84, -0.61, 1.08, 0.44, 0.087, 4, P.TealVelvet)
	sweep(c, NAME.petal, NAME.bud, 1.07, 0.33, 1.22, 0.69, 0.19, 6, P.Oxblood)
	sprig(c, 1.07, 0.33, 1.26, 0.59, 0.09, 7, P.TealVelvet)
	pearl(c, 0.91, -0.64, 0.038, 8, P.Ceramic)
	pearl(c, 0.8, -0.67, 0.021, 8, P.Ceramic)
end

local function autumn(c: Canvas)
	silk(c, -0.97, -0.84, -0.85, -0.07, 0.12, 3, P.TealVelvet)
	sprig(c, -0.91, -0.47, -1.3, -0.39, -0.16, 4, P.Celadon)
	sprig(c, 0.01, -0.1, 0.41, 0.34, -0.2, 3, P.TealVelvet)
	sprig(c, -0.07, -0.54, -0.47, -0.13, 0.18, 4, P.Celadon)
	sprig(c, 0.52, -0.71, 1.29, -0.73, 0.21, 3, P.TealVelvet)
	silk(c, 0.67, -0.61, 1.22, -0.7, 0.09, 4, P.Brass)
end

local function winter(c: Canvas)
	silk(c, 1.37, -0.76, 0.51, -0.22, -0.24, 4, P.Bark)
	silk(c, 0.69, -0.21, -0.78, -0.08, 0.18, 8, P.Ceramic)
	silk(c, 0.58, -0.14, 0.32, 0.73, 0.14, 6, P.Fin)
	for _, spot in
		{
			{ -1.21, 0.6 },
			{ -1.15, -0.29 },
			{ -0.56, -0.53 },
			{ -0.17, 0.54 },
			{ 0.12, 0.26 },
			{ 0.85, 0.24 },
			{
				1.25,
				0.7,
			},
			{
				1.18,
				-0.09,
			},
		}
	do
		pearl(c, spot[1], spot[2], 0.034, 8, P.Ceramic)
	end
end

-- Read the broad edge and stem directly from each folded pair, including
-- its depth amongst the individual blossoms. Work in the paper's frame,
-- so the two north and two south subjects preserve their handedness.
local function petal(c: Canvas, p: BasePart, index: number): boolean
	local cf = c.frame:ToObjectSpace(p.CFrame)
	if cf.RightVector.Z < 0 then
		return false
	end
	local size = p.Size * M
	local centre = cf.Position * M - cf.UpVector * (size.Y / 2)
	local a, b = centre - cf.LookVector * (size.Z / 2), centre + cf.LookVector * (size.Z / 2)
	local layer = math.round(size.X / c.gauge)
	local leaf = index == 4 or (index == 3 and layer < 5) or (index == 2 and layer > 10)
	local profile = if leaf then NAME.blade else NAME.petal
	local tone: N.Finish = { p.Material, p.Color }
	local thickness = size.Y * (if index == 4 then 1.16 else 1.89)
	sweep(c, profile, profile, a.X, a.Y, b.X, b.Y, thickness, layer, tone)
	if leaf and index ~= 4 then
		silk(c, a.X, a.Y, b.X, b.Y, -size.Y * 0.47, layer + 0.5, P.Brass)
	end
	return true
end

local SEASONS = table.freeze({ spring, summer, autumn, winter })
-- Direct folded halves in the four installed subjects, in Art.seasons order.
local HALVES = table.freeze({ 0, 32, 174, 56 })
local function seasonal(group: Model, source: Instance, index: number, dies: Stock, old: { Instance })
	local papers = C.parts(source, NAME.paper)
	local paper = papers[1]
	for _, p in papers do
		if p.Size.X > paper.Size.X then
			paper = p
		end
	end
	local c = {
		frame = paper.CFrame * CFrame.new(0, 0, paper.Size.Z / 2),
		group = group,
		dies = dies,
		gauge = paper.Size.Z * M,
	}
	if index > 1 then
		local leaves = C.parts(source, NAME.blank)
		assert(#leaves == HALVES[index], "Residence93HallArt: unexpected stock " .. source.Name)
		local sprays = 0
		for _, p in leaves do
			assert(p:IsA("WedgePart"), "Residence93HallArt: expected folded leaf")
			table.insert(old, p)
			if petal(c, p, index) then
				sprays += 1
			end
		end
		assert(2 * sprays == #leaves, "Residence93HallArt: missing half of a petal")
	end
	SEASONS[index](c)
end

-- Plum, lotus, maple and snow are set into the dark bank, facing the
-- stair. Keep the two smaller sprays low beside the crossing.
local function bank(c: Canvas, season: number)
	local function petalAt(x: number, y: number, dx: number, dy: number, ink: N.Finish)
		sweep(c, NAME.petal, NAME.bud, x, y, x + dx, y + dy, 0.112, 2, ink)
	end
	if season == 1 then
		silk(c, -0.62, 0.13, 0.57, 0.67, 0.14, 1, P.Brass)
		sprig(c, -0.34, 0.35, -0.54, 0.59, 0.105, 2, P.Celadon)
		sprig(c, 0.32, 0.63, 0.58, 0.48, 0.115, 2, P.Celadon)
		for i = 1, 5 do
			local angle = i * 2 * math.pi / 5
			petalAt(0.04, 0.56, 0.21 * math.sin(angle), 0.21 * math.cos(angle), P.OatmealLinen)
		end
		pearl(c, 0.04, 0.56, 0.053, 3, P.Oxblood)
	elseif season == 2 then
		sprig(c, -0.19, 0.12, 0.61, 0.17, -0.11, 1, P.Celadon)
		silk(c, -0.18, 0.11, 0.58, 0.16, -0.06, 2, P.Brass)
		for i = -1, 1 do
			petalAt(0.28, 0.19, 0.21 * i, 0.275 - 0.115 * math.abs(i), P.Ceramic)
		end
		pearl(c, 0.28, 0.214, 0.042, 3, P.Brass)
		pearl(c, -0.079, 0.168, 0.024, 2, P.Ceramic)
	elseif season == 3 then
		silk(c, 0.23, 0.08, -0.36, 0.21, -0.082, 1, P.Brass)
		for i = -2, 2 do
			local a = 0.78 * i - 0.35
			local r = 0.279 - 0.04 * math.abs(i)
			local x, y = -0.36 + r * math.sin(a), 0.21 + r * math.cos(a)
			sprig(c, -0.36, 0.21, x, y, 0.109, 2, P.Oxblood)
			silk(c, -0.36, 0.21, x, y, -0.039, 3, P.Brass)
		end
	else
		silk(c, -0.63, 0.624, 0.58, 0.13, -0.184, 1, P.Brass)
		silk(c, -0.63, 0.64, 0.47, 0.23, -0.149, 2, P.Ceramic)
		sprig(c, -0.21, 0.32, 0.031, 0.73, 0.103, 2, P.Celadon)
		for _, point in { { -0.51, 0.78 }, { -0.44, 0.29 }, { 0.42, 0.54 }, { 0.19, 0.397 } } do
			pearl(c, point[1], point[2], 0.037, 1, P.Ceramic)
		end
	end
end

local function insert(art: Instance): (Model, { BasePart })
	local frame, parts = Drawing.footing(art)
	local group = Instance.new("Model")
	group.Name = Figures.titles[1]
	commuter(group, frame)
	return group, parts
end

local function preview(root: Instance): (Model, { Instance })
	local art = C.one(root, Survey.names.art)
	assert(art:FindFirstChild(NAME.root) == nil, "Residence93HallArt: already fitted")
	local hall = C.one(art, Art.promenade)
	local old: { Instance } = {}
	concertStrips(art, old)
	local relief = Instance.new("Model")
	relief.Name = NAME.root
	local jig = Instance.new("Folder")
	local ok, failure = pcall(function()
		local dies = tools(jig)
		local base, stock = Drawing.tailoring(art)
		for _, p in stock do
			table.insert(old, p)
		end
		commuter(N.model(relief, Figures.titles[1]), base)
		local third = Figures.titles[3]
		portrait(N.model(relief, third), C.one(art, third), dies)
		for index, title in Art.seasons do
			seasonal(N.model(relief, title), C.one(hall, title), index, dies, old)
		end
		River.build(relief, art, hall, function(panel, frame, index)
			local name = Art.seasons[index]
			bank({ group = N.model(panel, name), frame = frame, dies = dies, gauge = FOIL }, index)
		end)
	end)
	jig:Destroy()
	if not ok then
		relief:Destroy()
		error(failure)
	end
	return relief, old
end

local function fit(root: Instance)
	assert(root ~= game and not root:IsDescendantOf(game), "Residence93HallArt: detached construction only")
	local relief, cuts = preview(root)
	for _, item in cuts do
		item:Destroy()
	end
	relief.Parent = C.one(root, Survey.names.art)
end

return table.freeze({ fit = fit, preview = preview, insert = insert, name = NAME.root, inks = INKS })
