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

-- Tokyo. Work in the recessed garment stack, behind the original hair,
-- hand and neck inlays. Each pattern gives height along the die and the
-- two cut edges. The same paper pattern turns over for the second lapel.
local function commuter(c: Canvas, jig: Folder)
	local function tailor(
		key: string,
		bottom: number,
		top: number,
		layer: number,
		ink: N.Finish,
		rows: Figures.Profile,
		pair: boolean?
	)
		local die = mould(jig, key, function(t)
			for i = 2, #rows do
				local a, b = rows[i - 1], rows[i]
				if t <= b[1] then
					local k = (t - a[1]) / (b[1] - a[1])
					local l, r = a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
					return (l + r) / 2, (r - l) / 2
				end
			end
			error("Residence93HallArt: incomplete pattern " .. key)
		end)
		c.dies[key] = die
		sweep(c, key, key, 0, bottom, 0, top, die.span, layer, ink)
		if pair then
			sweep(c, key, key, 0, bottom, 0, top, -die.span, layer, ink)
		end
	end
	local hem = 3.08
	tailor("HosieryLeft", 2.7, hem + 0.26, 4, P.Hood, { { 0, -0.42, -0.12 }, { 1, -0.434, -0.091 } })
	tailor("HosieryRight", 2.7, hem + 0.26, 4, P.Hood, { { 0, 0.18, 0.48 }, { 1, 0.137, 0.502 } })
	tailor("Skirt", hem, 4.57, 5, P.CharcoalWool, {
		{ 0, -0.552, 0.569 },
		{ 0.42, -0.552, 0.569 },
		{ 0.625, -0.548, 0.564 },
		{ 0.8, -0.511, 0.53 },
		{
			1,
			-0.415,
			0.434,
		},
	})
	tailor("Blazer", 3.86, 5.85, 7, K.Profile.Finish.BlackCloth, {
		{ 0, -0.52, 0.492 },
		{ 1 / 24, -0.591, 0.549 },
		{ 0.208, -0.478, 0.484 },
		{ 0.375, -0.408, 0.431 },
		{ 0.5, -0.438, 0.45 },
		{ 0.79, -0.59, 0.572 },
		{ 0.958, -0.701, 0.657 },
		{ 1, -0.679, 0.631 },
	})
	tailor(
		"Blouse",
		4.69,
		5.85,
		8,
		K.Profile.Finish.SilkIvory,
		{ { 0, -0.03, 0.041 }, { 0.46, -0.155, 0.175 }, { 1, -0.268, 0.229 } }
	)
	tailor(
		"LeftSleeve",
		3.43,
		5.84,
		9,
		P.CharcoalWool,
		{ { 0, -0.95, -0.73 }, { 0.49, -0.908, -0.55 }, { 0.84, -0.812, -0.485 }, { 1, -0.698, -0.45 } }
	)
	tailor(
		"RightSleeve",
		4.3,
		5.84,
		9,
		P.CharcoalWool,
		{ { 0, 0.565, 0.972 }, { 0.38, 0.483, 0.912 }, { 0.92, 0.44, 0.698 }, { 1, 0.44, 0.653 } }
	)
	tailor(NAME.turn, 4.71, 5.818, 10, P.CharcoalWool, {
		{ 0, 0.017, 0.036 },
		{ 0.625, 0.159, 0.374 },
		{ 0.75, 0.19, 0.381 },
		{ 19 / 24, 0.196, 0.307 },
		{ 20 / 24, 0.201, 0.347 },
		{ 1, 0.21, 0.292 },
	}, true)
	for _, side in SIDES do
		silk(c, side * 0.215, 5.79, side * 0.031, 4.752, side * 0.032, 11, P.Brass)
		silk(c, side * 0.129, 4.183, side * 0.457, 4.224, side * 0.051, 10, P.Fin)
		fold(c, side * 0.327, 3.88, side * 0.402, hem + 0.026, -side * 0.088, 6, K.Profile.Finish.BlackCloth)
	end
	fold(c, 0.095, 5.673, 0.021, 4.918, 0.062, 9, P.OatmealLinen)
	silk(c, -0.538, hem + 0.046, 0.552, hem + 0.046, -0.028, 6, P.Fin)
	pearl(c, 0.261, 5.426, 0.038, 12, P.Ceramic)
end

local function concert(c: Canvas)
	-- Crossed sweeps spread through the train, leaving the conductor's
	-- baton, waist brooch and bare hands in the clear.
	fold(c, 0.38, 4.38, -1.98, 1.56, 1.06, 1, P.RoyalVelvet)
	fold(c, -0.38, 4.37, 1.88, 1.45, -1.22, 2, P.TealVelvet)
	fold(c, 0.22, 4.37, -1.28, 1.38, 0.89, 3, P.TealVelvet)
	fold(c, -0.22, 4.36, 1.25, 1.43, -0.83, 4, P.RoyalVelvet)
	silk(c, -2.15, 1.49, 0.55, 2.08, -0.47, 5, P.Celadon)
	silk(c, -2.11, 1.45, 0.5, 2.04, -0.34, 6, P.Brass)
	silk(c, -0.62, 1.93, 2.22, 1.38, 0.53, 7, P.Fin)
	silk(c, -0.64, 1.87, 2.16, 1.37, 0.36, 8, P.Brass)
	silk(c, -0.55, 5.72, -0.89, 4.68, -0.44, 2, P.RoyalVelvet)
	silk(c, -0.87, 4.78, -0.12, 4.53, -0.24, 3, P.Celadon)
	silk(c, 0.54, 5.72, 0.83, 3.96, 0.44, 3, P.RoyalVelvet)
	silk(c, -0.41, 5.65, 0.38, 5.64, -0.4, 5, P.TealVelvet)
	silk(c, -0.38, 5.62, 0.35, 5.59, -0.18, 6, P.Brass)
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

local function opening(c: Canvas)
	fold(c, -0.78, 5.77, -0.68, 3.84, -0.58, 1, P.TealVelvet)
	silk(c, -0.87, 5.81, -0.68, 3.86, -0.27, 2, P.Brass)
	fold(c, 0.69, 5.72, 0.81, 4.7, 0.4, 2, P.RoyalVelvet)
	sweep(c, NAME.blade, NAME.turn, -0.57, 5.98, 0.07, 4.69, -0.31, 2, P.TealVelvet)
	silk(c, -0.55, 5.97, 0.07, 4.72, -0.19, 3, P.Brass)
	fold(c, 0.35, 4.58, -0.39, 1.95, -0.72, 1, P.RoyalVelvet)
	fold(c, 0.07, 4.25, 0.7, 1.89, -0.47, 3, P.TealVelvet)
	silk(c, -0.52, 2.09, 0.59, 2.14, -0.28, 5, P.Celadon)
	silk(c, 0.27, 4.24, 1.23, 4.31, -0.29, 4, P.CognacLeather)
	silk(c, -1.7, 4.22, -0.75, 3.53, 0.26, 3, P.Celadon)
	silk(c, -1.98, 4.09, -1.05, 3.68, -0.26, 4, P.TealVelvet)
end

local SERIES = table.freeze({ [2] = concert, [3] = november, [4] = opening })
local function portrait(group: Model, panel: Instance, index: number, dies: Stock)
	local glass = C.part(C.one(panel, "Mount"), "ChampagneGlass")
	local frame =
		C.offset(glass.CFrame, 0, -glass.Size.Y * M / 2 - N.Plan.Core.baseTop, glass.Size.Z * M / 2 + 12 * FOIL)
	SERIES[index]({ group = group, dies = dies, frame = frame, gauge = FOIL })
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
		for index, title in Figures.titles do
			local group = N.model(relief, title)
			if index == 1 then
				local base, stock = Drawing.tailoring(art)
				for _, p in stock do
					table.insert(old, p)
				end
				commuter({ group = group, frame = C.offset(base, 0, 0, -LEAF / 2), dies = dies, gauge = LEAF }, jig)
			else
				portrait(group, C.one(art, title), index, dies)
			end
		end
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

return table.freeze({ fit = fit, preview = preview, name = NAME.root })
