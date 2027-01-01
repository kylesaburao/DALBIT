--!strict
-- One folding landscape above the two western bays of the Promenade.
-- The mounted light bars supply the wall plane and lateral limits in
-- either construction or world coordinates. No floor or wall ownership.
local N = require("./ResidenceNative")
local C = require("./Residence93CraftKit")
local Figures = require("./ResidenceArtFiguresPlan")
local Relief = require("./Residence93Relief")
local Form = require("./Residence93Form")
local P, D, M = N.P, N.Kit.Detail, N.MetresPerStud
local GAP, GAUGE = D.PANELLING_REVEAL * M, D.BRASS_LINE_D * M
local REVEAL, DEPTH = D.BRASS_LINE * M, D.SHOE_D * M
local TURN = CFrame.Angles(math.pi / 2, 0, 0)
local NAME = table.freeze({
	root = "WestRiver",
	sky = "SilkGround",
	haze = "Mist",
	far = "Ridge",
	near = "Bluff",
	lip = "Bank",
	boat = "Ferry",
	light = "Lantern",
	wing = "Swallow",
	sail = "Sail",
})
local LEAVES = table.freeze({ "SpringHead", "Narrows", "Crossing", "Pavilion", "Estuary", "Cape" })
-- Quarter-panel stations, measured from the foot of the drawing. The two
-- recesses let the viewer see into the river from the middle landing.
local RECESS = 0.17
local HAZE = table.freeze({
	0.7,
	0.74,
	0.83,
	0.72,
	0.67,
	0.74,
	0.88,
	0.79,
	0.72,
	0.75,
	0.68,
	0.65,
	0.71,
	0.66,
	0.61,
	0.65,
	0.63,
	0.68,
	0.78,
	0.73,
	0.81,
	0.87,
	0.74,
	0.67,
	0.72,
})
local RIDGE = table.freeze({
	0.55,
	0.68,
	0.62,
	0.54,
	0.52,
	0.55,
	0.61,
	0.67,
	0.59,
	0.56,
	0.51,
	0.55,
	0.5,
	0.46,
	0.48,
	0.52,
	0.57,
	0.55,
	0.64,
	0.6,
	0.57,
	0.69,
	0.65,
	0.6,
	0.63,
})
local BLUFF = table.freeze({
	0.6,
	0.56,
	0.46,
	0.39,
	0.4,
	0.31,
	0.3,
	0.25,
	0.18,
	0.12,
	0.13,
	0.09,
	0.1,
	0.11,
	0.12,
	0.14,
	0.19,
	0.27,
	0.31,
	0.3,
	0.41,
	0.45,
	0.54,
	0.51,
	0.49,
})
local BANK = table.freeze({
	0.37,
	0.34,
	0.32,
	0.24,
	0.2,
	0.21,
	0.16,
	0.11,
	0.13,
	RECESS,
	RECESS,
	RECESS,
	0.13,
	RECESS,
	RECESS,
	RECESS,
	0.14,
	0.11,
	0.13,
	0.17,
	0.23,
	0.24,
	0.28,
	0.37,
	0.42,
})

-- A single interpolant spans every join. The plate either side is cut at
-- precisely the same height and tangent before the fine seam is opened.
local function level(knots: { number }, panel: number, x: number): number
	local station = (panel - 1 + x) * (#knots - 1) / #LEAVES
	local i = math.min(math.floor(station) + 1, #knots - 1)
	local t = station - (i - 1)
	local a, b = knots[math.max(1, i - 1)], knots[i]
	local c, d = knots[i + 1], knots[math.min(#knots, i + 2)]
	return b + t * ((c - a) + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))) / 2
end

-- Form a single carved silhouette with a full-depth return along its crest.
-- Cut locally so the small wedge tips never depend on the building offset.
local function bank(m: Model, cf: CFrame, w: number, h: number, panel: number)
	local function cut(key: string, knots: { number }, low: number, high: number, ink: N.Finish)
		local drawing = Relief.drawing(key, CFrame.new(), w, h)
		local count = 24
		for i = 1, count do
			local a, b = (i - 1) / count, i / count
			drawing.sheet(
				key,
				0,
				ink,
				{ { a, 0 }, { a, level(knots, panel, a) }, { b, level(knots, panel, b) }, { b, 0 } },
				90
			)
		end
		local pieces: { BasePart } = {}
		for _, piece in drawing.model:GetChildren() do
			assert(piece:IsA("BasePart"))
			local s, z = piece.Size, (high - low) / M
			piece.Size = if piece:IsA("Part") then Vector3.new(s.X, s.Y, z) else Vector3.new(z, s.Y, s.Z)
			piece.CFrame = CFrame.new(0, 0, (low + high) / (2 * M) - piece.Position.Z) * piece.CFrame
			table.insert(pieces, piece)
		end
		local plate = Form.combine(m, key, pieces, {}, ink, C.DECOR)
		plate.CFrame = cf * plate.CFrame
		plate.CanQuery = false
		drawing.model:Destroy()
	end
	cut(NAME.haze, HAZE, 0, GAUGE, P.Stone)
	cut(NAME.far, RIDGE, GAUGE, 2 * GAUGE, P.Celadon)
	local water = 0.42 * h
	C.solid(m, "Current", C.offset(cf, 0, (water - h) / 2, 2.5 * GAUGE) * TURN, w, water, GAUGE, 0, P.TealVelvet)
	cut(NAME.near, BLUFF, 3 * GAUGE, DEPTH, P.Fin)
	cut(NAME.lip, BANK, DEPTH, DEPTH * 3, P.Lacquer)
end

local function passage(p: Relief.Drawing)
	local y = RECESS + 0.033
	p.sheet(NAME.boat, 0, P.Brass, { { 0.29, y + 0.03 }, { 0.36, y - 0.013 }, { 0.63, y - 0.013 }, { 0.7, y + 0.015 } })
	p.sheet("Mast", 1, P.Fin, { { 0.472, y }, { 0.49, y }, { 0.481, y + 0.184 } })
	p.sheet(NAME.sail, 1, P.Ceramic, { { 0.317, y + 0.045 }, { 0.466, y + 0.034 }, { 0.466, y + 0.149 } })
	p.sheet(NAME.sail, 1, P.OatmealLinen, { { 0.498, y + 0.034 }, { 0.611, y + 0.053 }, { 0.498, y + 0.173 } })
	p.sheet("Wake", 1, P.Celadon, { { 0.212, y - 0.007 }, { 0.347, y - 0.015 }, { 0.304, y - 0.01 } })
end

local function house(p: Relief.Drawing)
	local y = RECESS + 0.034
	p.sheet("Pier", 0, P.Walnut, { { 0.29, y - 0.017 }, { 0.72, y - 0.017 }, { 0.65, y - 0.003 }, { 0.32, y - 0.003 } })
	for _, x in { 0.368, 0.452, 0.594, 0.668 } do
		p.sheet(
			"Post",
			0,
			P.Brass,
			{ { x, y - 0.003 }, { x + 0.016, y - 0.003 }, { x + 0.016, y + 0.09 }, { x, y + 0.09 } }
		)
	end
	p.sheet("Ridgepole", 0, P.Fin, { { 0.315, y + 0.094 }, { 0.73, y + 0.094 }, { 0.522, y + 0.172 } })
	p.sheet(
		"Eaves",
		1,
		P.Brass,
		{ { 0.298, y + 0.102 }, { 0.378, y + 0.072 }, { 0.669, y + 0.072 }, { 0.75, y + 0.102 } }
	)
	p.sheet("Cord", 1, P.Oxblood, { { 0.519, y + 0.005 }, { 0.533, y + 0.005 }, { 0.525, y + 0.085 } })
	p.disc(NAME.light, 2, P.Ceramic, 0.525, y + 0.008, 0.023)
	p.disc("Flame", 3, P.Brass, 0.525, y + 0.008, 0.014)
end

local function details(m: Model, cf: CFrame, w: number, h: number, panel: number)
	local p = Relief.drawing("Insert", cf, w, h)
	if panel == 3 or panel == 4 then
		local scene = Relief.drawing("Scene", C.offset(cf, 0, 0, 3 * GAUGE), w, h)
		if panel == 3 then
			passage(scene)
		else
			house(scene)
		end
		for _, part in scene.model:GetChildren() do
			part.Parent = p.model
		end
		scene.model:Destroy()
	end
	if panel == 4 then
		p.disc("Sun", 0, P.Brass, 0.629, 0.777, 0.138)
		p.disc("Vermilion", 1, P.Oxblood, 0.629, 0.777, 0.123)
	elseif panel == 5 or panel == 2 then
		for i, x in { 0.18, 0.4, 0.7 } do
			local y = level(HAZE, panel, x) + 0.045
			local r = if panel == 2 then 0.073 else 0.056
			local joint, shoulder = { x, y }, { x + r / 4, y + r / 3 }
			local dy = if i == 2 then r else r / 2
			p.sheet(NAME.wing, 0, P.Fin, { joint, shoulder, { x - r, y + dy } })
			p.sheet(NAME.wing, 0, P.Fin, { joint, shoulder, { x + 1.2 * r, y + r } })
		end
	end
	for _, piece in p.model:GetChildren() do
		assert(piece:IsA("BasePart"))
		piece.CanQuery = false
		piece.Parent = m
	end
	p.model:Destroy()
end

-- The four outer banks carry the same seasons as the promenade silks.
-- Give the cutter their exposed plane, with Y measured from the sill.
type Cutter = (Model, CFrame, number) -> ()
local function build(parent: Model, art: Instance, hall: Instance, carve: Cutter)
	local lamps = C.parts(hall, "Pelmet")
	local function nearest(title: string): BasePart
		local panel = C.part(C.one(art, title), Figures.names.opal)
		local lamp = lamps[1]
		for _, other in lamps do
			if (other.Position - panel.Position).Magnitude < (lamp.Position - panel.Position).Magnitude then
				lamp = other
			end
		end
		return lamp
	end
	local a, b = nearest(Figures.titles[1]), nearest(Figures.titles[2])
	local span = a.CFrame:PointToObjectSpace(b.Position)
	assert(a ~= b and math.abs(span.Z) + math.abs(span.Y) <= D.JOINT_TOL, "Residence93HallRiver: west light bars")
	local wall = a.CFrame * CFrame.new(span.X / 2, a.Size.Y / 2, a.Size.Z / 2) * CFrame.Angles(0, math.pi, 0)
	local width = (math.abs(span.X) + a.Size.X) * M
	local pitch = width / #LEAVES
	local w, h = pitch - GAP, N.Plan.ArtTop - N.Plan.AxisHead - 6 * REVEAL
	local group = N.model(parent, NAME.root)
	for index, title in LEAVES do
		local m = N.model(group, title)
		local x = (index - (#LEAVES + 1) / 2) * pitch
		local cf = C.offset(wall, x, 3 * REVEAL + h / 2, GAUGE)
		C.solid(m, NAME.sky, C.offset(cf, 0, 0, -GAUGE / 2) * TURN, w, h, GAUGE, 0, P.Ceramic)
		bank(m, cf, w, h, index)
		details(m, cf, w, h, index)
		if index <= 2 or index >= 5 then
			local face = C.offset(cf, 0, -h / 2, 3 * DEPTH) * CFrame.Angles(0, math.pi, 0)
			carve(m, face, if index <= 2 then index else index - 2)
		end
	end
	local mat = C.offset(wall, 0, 3 * REVEAL + h / 2, GAUGE) * TURN
	C.rim(group, "Slip", mat, width + 2 * GAUGE, h + 2 * GAUGE, 2 * GAUGE, GAUGE, GAUGE, P.Brass)
end

return table.freeze({ build = build, names = NAME, leaves = LEAVES })
