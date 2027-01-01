--!strict
-- Marquetry for the private residence. The substrate is the local datum in
-- construction or installed coordinates. Each insert is returned detached.
local N = require("./ResidenceNative")
local Cut = require("./Residence93FinishesCut")
local Room = require("./Residence93Names").Room
local P, M = N.P, N.MetresPerStud
local OPTIONS = table.freeze({ decor = true, CastShadow = false })
local GAUGE = N.Kit.Detail.SEAM_W * M / 5
local FRONT = CFrame.Angles(0, math.pi, 0)
local NAME = table.freeze({
	moon = "Moon",
	rim = "Halo",
	flight = "Swift",
	distant = "Granite",
	middle = "Spur",
	near = "Headland",
	reflection = "Moonpath",
	wave = "Current",
	light = "Facet",
	reed = "Sedge",
	ink = "Brush",
	bud = "Blossom",
})
local Relief = {}

-- Smooth glazed colours keep the grain continuous over a cut seam.
local function glaze(ground: N.Finish, tint: N.Finish, weight: number): N.Finish
	local a, b = ground[2] :: Color3, tint[2] :: Color3
	return table.freeze({
		P.Ceramic[1],
		Color3.new(a.R + weight * (b.R - a.R), a.G + weight * (b.G - a.G), a.B + weight * (b.B - a.B)),
	})
end
local HAZE = glaze(P.Celadon, P.RoyalVelvet, 0.24)
local SHALE = glaze(P.TealVelvet, P.Stainless, 0.31)
local JADE = glaze(P.TealVelvet, P.Celadon, 0.09)
local RIVER = glaze(P.Lacquer, P.TealVelvet, 0.56)
local FOAM = glaze(P.Celadon, P.Ceramic, 0.5)

-- Unit coordinates run from lower left to upper right as seen by the
-- viewer. +Z faces out from the exposed sheet. Size and frame are read
-- directly from the backing to keep a remounted work on the same plane.
local function panel(name: string, pose: CFrame, w: number, h: number, gauge: number)
	local model = Instance.new("Model")
	model.Name = name
	local function mount(p: BasePart, key: string, size: Vector3, cf: CFrame, finish: N.Finish)
		p.Name = key
		p.Size = size / M
		p.CFrame = pose * cf
		N.Kit.finish(p, finish, OPTIONS)
		p.Parent = model
	end
	local function sheet(key: string, layer: number, finish: N.Finish, path: Cut.Path, angle: number?)
		local points: Cut.Path = {}
		for _, p in path do
			table.insert(points, { (p[1] - 0.5) * w, (p[2] - 0.5) * h })
		end
		for _, c in Cut.parts(points, angle or 0) do
			local centre = CFrame.new(c.u / M, c.v / M, (layer + 0.5) * gauge / M)
			local yaw = math.rad(c.yaw)
			if c.hand == 0 then
				mount(
					Instance.new("Part"),
					key,
					Vector3.new(c.w, c.d, gauge),
					centre * CFrame.Angles(0, 0, yaw),
					finish
				)
			else
				-- Wedge +Z runs along the cut to its high end. +Y points
				-- toward the third vertex, on either side of that line.
				local roll = if c.hand < 0 then yaw + math.pi else yaw
				local turn = CFrame.Angles(0, 0, roll) * CFrame.Angles(0, c.hand * math.pi / 2, 0)
				mount(Instance.new("WedgePart"), key, Vector3.new(gauge, c.d, c.w), centre * turn, finish)
			end
		end
	end
	local function disc(key: string, layer: number, finish: N.Finish, x: number, y: number, radius: number)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		local centre = CFrame.new((x - 0.5) * w / M, (y - 0.5) * h / M, (layer + 0.5) * gauge / M)
		local diameter = 2 * h * radius
		mount(p, key, Vector3.new(gauge, diameter, diameter), centre * CFrame.Angles(0, math.pi / 2, 0), finish)
	end
	return { model = model, sheet = sheet, disc = disc }
end
type Panel = typeof(panel("", FRONT, 0, 0, 0))

local function wall(name: string, mat: BasePart): Panel
	local plane = mat.CFrame * FRONT * CFrame.new(0, 0, mat.Size.Z / 2)
	return panel(name, plane, mat.Size.X * M, mat.Size.Y * M, GAUGE)
end

-- The lower edge may run along a riverbank or the bottom of the picture.
-- Adjacent cuts share the same two vertices all the way to the crest.
local function shore(p: Panel, key: string, layer: number, finish: N.Finish, base: number, knots: Cut.Path)
	for i = 2, #knots do
		local a, b = knots[i - 1], knots[i]
		p.sheet(key, layer, finish, { { a[1], base }, a, b, { b[1], base } }, 90)
	end
end

local function swift(p: Panel, layer: number, colour: N.Finish, x: number, y: number, span: number)
	local joint = { x, y }
	local shoulder = { x + span * 0.05, y + span * 0.23 }
	p.sheet(NAME.flight, layer, colour, { joint, shoulder, { x - span * 0.64, y + span * 0.62 } })
	p.sheet(NAME.flight, layer, colour, { joint, shoulder, { x + span * 0.51, y + span * 0.89 } })
end

local function moon(p: Panel, x: number, y: number, r: number, finish: N.Finish)
	p.disc(NAME.rim, 0, P.Brass, x, y, r)
	p.disc(NAME.moon, 1, finish, x, y, r * 0.935)
end

-- Slivers narrow in perspective toward the far bank. Off-centre tips
-- break the moon's reflection into separate flashes on the current.
local function glints(p: Panel, x: number, layer: number, low: number, high: number)
	for _, mark in
		{
			{ -0.031, 0.933, 0.037, 0.92, 0.001, 0.965 },
			{ -0.049, 0.865, 0.013, 0.832, -0.008, 0.887 },
			{ 0.012, 0.795, 0.061, 0.81, 0.022, 0.84 },
			{ -0.033, 0.73, 0.039, 0.672, 0.009, 0.755 },
			{ -0.069, 0.607, -0.008, 0.641, -0.04, 0.584 },
			{ -0.015, 0.532, 0.084, 0.55, 0.011, 0.594 },
			{ -0.074, 0.461, 0.029, 0.393, -0.007, 0.476 },
			{ 0.018, 0.336, 0.097, 0.353, 0.042, 0.387 },
			{ -0.105, 0.256, 0.058, 0.202, -0.039, 0.299 },
			{ -0.014, 0.129, 0.079, 0.084, 0.034, 0.166 },
		}
	do
		local function point(i: number)
			return { x + mark[i], low + (high - low) * mark[i + 1] }
		end
		p.sheet(NAME.reflection, layer, if mark[1] < -0.04 then P.Brass else FOAM, { point(1), point(3), point(5) })
	end
end

local function skiff(p: Panel)
	local hull, canvas = "Skiff", "SilkSail"
	p.sheet(hull, 4, P.Lacquer, { { 0.32, 0.209 }, { 0.347, 0.178 }, { 0.433, 0.178 }, { 0.455, 0.209 } })
	p.sheet(canvas, 4, P.Brass, { { 0.344, 0.228 }, { 0.382, 0.217 }, { 0.382, 0.323 } })
	p.sheet(canvas, 4, P.Ceramic, { { 0.387, 0.217 }, { 0.435, 0.235 }, { 0.387, 0.387 } })
	p.sheet(NAME.wave, 4, SHALE, { { 0.272, 0.16 }, { 0.414, 0.171 }, { 0.346, 0.146 } })
	p.sheet(NAME.wave, 4, P.Brass, { { 0.358, 0.129 }, { 0.46, 0.154 }, { 0.43, 0.137 } })
end

function Relief.han(ground: BasePart): Model
	local p = wall("HanRiver", ground)
	local x, horizon, edge = 0.687, 0.331, 0.041
	moon(p, x, 0.726, 0.148, P.Ceramic)
	shore(p, NAME.distant, 0, HAZE, horizon, {
		{ 0.02, 0.57 },
		{ 0.081, 0.601 },
		{ 0.106, 0.657 },
		{ 0.14, 0.64 },
		{ 0.186, 0.746 },
		{ 0.201, 0.759 },
		{ 0.222, 0.84 },
		{ 0.237, 0.856 },
		{ 0.262, 0.768 },
		{ 0.28, 0.786 },
		{ 0.305, 0.69 },
		{ 0.326, 0.679 },
		{ 0.371, 0.558 },
		{ 0.423, 0.63 },
		{ 0.444, 0.609 },
		{ 0.465, 0.562 },
		{ 0.524, 0.519 },
		{ 0.545, 0.473 },
		{ 0.585, 0.449 },
		{ 0.639, 0.39 },
		{ 0.701, 0.409 },
		{ 0.738, 0.447 },
		{ 0.778, 0.458 },
		{ 0.818, 0.523 },
		{ 0.853, 0.492 },
		{ 0.927, 0.61 },
		{ 0.948, 0.626 },
		{ 0.98, 0.698 },
	})
	p.sheet(NAME.light, 1, FOAM, { { 0.237, 0.856 }, { 0.227, 0.716 }, { 0.18, 0.615 } })
	p.sheet(NAME.light, 1, SHALE, { { 0.237, 0.856 }, { 0.262, 0.768 }, { 0.282, 0.58 } })
	p.sheet(NAME.light, 1, FOAM, { { 0.423, 0.63 }, { 0.388, 0.547 }, { 0.4, 0.535 } })
	shore(p, NAME.middle, 2, SHALE, horizon, {
		{ 0.02, 0.499 },
		{ 0.093, 0.474 },
		{ 0.151, 0.51 },
		{ 0.179, 0.557 },
		{ 0.21, 0.55 },
		{ 0.268, 0.636 },
		{ 0.29, 0.63 },
		{ 0.352, 0.52 },
		{ 0.404, 0.487 },
		{ 0.435, 0.446 },
		{ 0.51, 0.417 },
		{ 0.59, 0.361 },
		{ 0.709, 0.355 },
		{ 0.783, 0.414 },
		{ 0.831, 0.427 },
		{ 0.873, 0.478 },
		{ 0.927, 0.506 },
		{ 0.98, 0.59 },
	})
	shore(p, "River", 0, RIVER, edge, { { 0.02, horizon }, { 0.98, horizon } })
	shore(p, NAME.near, 3, JADE, 0.3, {
		{ 0.02, 0.635 },
		{ 0.064, 0.598 },
		{ 0.126, 0.48 },
		{ 0.169, 0.45 },
		{ 0.211, 0.437 },
		{ 0.252, 0.384 },
		{ 0.377, 0.35 },
		{ 0.484, 0.3 },
	})
	shore(p, NAME.near, 3, P.Lacquer, 0.252, {
		{ 0.743, 0.252 },
		{ 0.849, 0.29 },
		{ 0.899, 0.351 },
		{ 0.942, 0.363 },
		{ 0.98, 0.427 },
	})
	shore(p, NAME.near, 4, P.Lacquer, edge, {
		{ 0.02, 0.287 },
		{ 0.075, 0.217 },
		{ 0.11, 0.207 },
		{ 0.148, 0.136 },
		{ 0.209, 0.123 },
		{ 0.243, 0.091 },
		{ 0.332, edge },
	})
	glints(p, x, 2, edge, horizon)
	skiff(p)
	swift(p, 0, P.Brass, 0.467, 0.784, 0.046)
	swift(p, 0, FOAM, 0.534, 0.742, 0.029)
	swift(p, 0, FOAM, 0.438, 0.867, 0.024)
	return p.model
end

-- A set of four scrolls on ochre linen. Read the folded landscape from
-- either end, with a different high point, sky opening and flock in each.
local SCROLLS = table.freeze({
	table.freeze({ zenith = 0.69, height = 0.763, side = 1, ink = SHALE }),
	table.freeze({ zenith = 0.39, height = 0.692, side = -1, ink = P.Fin }),
	table.freeze({ zenith = 0.34, height = 0.793, side = 1, ink = JADE }),
	table.freeze({ zenith = 0.6, height = 0.737, side = -1, ink = RIVER }),
})
function Relief.hills(paper: BasePart, phase: number): Model
	local p = wall("Pass", paper)
	local scene = assert(SCROLLS[phase], "Residence93: missing scroll")
	local function turn(x: number): number
		return if scene.side == 1 then x else 1 - x
	end
	local function hill(key: string, layer: number, tone: N.Finish, path: Cut.Path)
		for _, q in path do
			q[1] = turn(q[1])
		end
		shore(p, key, layer, tone, 0.02, path)
	end
	moon(p, turn(scene.zenith), scene.height, 0.122, P.Ceramic)
	local top = if phase < 3 then 0.782 else 0.554
	hill(NAME.distant, 2, HAZE, {
		{ 0.016, 0.584 },
		{ 0.081, 0.515 },
		{ 0.154, 0.574 },
		{ 0.176, 0.65 },
		{ 0.213, top },
		{ 0.24, top - 0.016 },
		{ 0.282, 0.573 },
		{ 0.316, 0.552 },
		{ 0.369, 0.469 },
		{ 0.461, 0.417 },
		{ 0.523, 0.355 },
		{ 0.66, 0.309 },
		{ 0.742, 0.423 },
		{ 0.791, 0.44 },
		{ 0.891, 0.614 },
		{ 0.919, 0.607 },
		{ 0.984, 0.722 },
	})
	local pass = 0.48 + 0.04 * phase
	hill(NAME.middle, 3, scene.ink, {
		{ 0.016, 0.468 },
		{ 0.112, 0.442 },
		{ 0.185, 0.363 },
		{ 0.22, 0.354 },
		{ 0.284, 0.273 },
		{ 0.389, 0.248 },
		{ pass, 0.179 },
		{ 0.761, 0.344 },
		{ 0.833, 0.362 },
		{ 0.906, 0.473 },
		{ 0.984, 0.497 },
	})
	hill(NAME.near, 4, P.Lacquer, {
		{ 0.016, 0.358 },
		{ 0.073, 0.311 },
		{ 0.134, 0.222 },
		{ 0.231, 0.203 },
		{ 0.322, 0.122 },
		{ pass, 0.063 },
		{ 0.738, 0.126 },
		{ 0.812, 0.148 },
		{ 0.984, 0.297 },
	})
	local x = if scene.zenith > 0.5 then 0.416 else 0.625
	swift(p, 0, P.Lacquer, turn(x), 0.734, scene.side * 0.059)
	swift(p, 0, P.Fin, turn(x + 0.086), 0.673, scene.side * 0.038)
	p.sheet(NAME.light, 5, P.Brass, { { turn(0.016), 0.358 }, { turn(0.073), 0.311 }, { turn(0.166), 0.186 } })
	return p.model
end

-- Bent blades taper out from a single clump. The individual leaves break
-- over one another at their roots, then splay in the same breeze.
local function sedge(p: Panel, x: number, hand: number)
	local function point(u: number, v: number)
		return { x + hand * u, v }
	end
	local function blade(y: number, a: number, b: number, c: number, h: number, layer: number, finish: N.Finish)
		local left, right = point(a, y), point(a + 0.012, y)
		p.sheet(NAME.reed, layer, finish, { point(b, 0.03), left, right })
		p.sheet(NAME.reed, layer, finish, { left, right, point(c, h) })
	end
	blade(0.266, -0.024, 0.012, -0.084, 0.386, 0, JADE)
	blade(0.244, 0.047, 0.003, 0.137, 0.344, 1, P.Brass)
	blade(0.41, 0.019, -0.003, 0.104, 0.598, 2, P.Celadon)
	blade(0.153, 0.093, 0.028, 0.188, 0.196, 2, SHALE)
	blade(0.132, -0.035, 0.022, -0.071, 0.148, 3, P.Brass)
end

local GALLERY = table.freeze({ mat = "Mat", phase = "Phase", strip = "Inlay" })
local CUTS: { [string]: boolean } =
	table.freeze({ Reed = true, SeedHead = true, Blade = true, Ripple = true, MoonWash = true })

-- Keep the existing phase, stars, mat and full-width frame inlays. The
-- gallery's mat faces out along +Z. Return its displaced marks separately
-- so a caller can journal them without changing any mounted object.
function Relief.banks(printModel: Model, edition: Model?): (Model, { BasePart })
	local mat = printModel:FindFirstChild(GALLERY.mat)
	local phase = (edition or printModel):FindFirstChild(GALLERY.phase)
	assert(mat and mat:IsA("BasePart") and phase and phase:IsA("BasePart"), "Residence93: lunar print")
	local removed: { BasePart } = {}
	local function collect(model: Model)
		for _, part in model:GetChildren() do
			if
				part:IsA("BasePart") and (CUTS[part.Name] or (part.Name == GALLERY.strip and part.Size.X < mat.Size.X))
			then
				table.insert(removed, part)
			end
		end
	end
	collect(printModel)
	if edition ~= nil then
		collect(edition)
	end

	local pose = mat.CFrame * CFrame.new(0, 0, mat.Size.Z / 2)
	local p = panel("Marsh", pose, mat.Size.X * M, mat.Size.Y * M, GAUGE)
	local x = 0.5 + pose:PointToObjectSpace(phase.Position).X / mat.Size.X
	local side = if x > 0.5 then 1 else -1
	local left = if side > 0 then 0.113 else 0.887
	sedge(p, left, side)
	glints(p, x, 1, 0.031, 0.327)
	shore(p, NAME.near, 4, RIVER, 0.022, {
		{ left - 0.096 * side, 0.127 },
		{ left - 0.067 * side, 0.095 },
		{ left, 0.107 },
		{ left + 0.048 * side, 0.063 },
		{ left + 0.216 * side, 0.022 },
	})
	swift(p, 0, HAZE, 1 - left, 0.652, 0.054)
	swift(p, 0, SHALE, 1 - left - side * 0.091, 0.755, 0.036)
	return p.model, removed
end

function Relief.remount(printModel: Model)
	local marsh, marks = Relief.banks(printModel)
	for _, mark in marks do
		mark:Destroy()
	end
	marsh.Parent = printModel
end

-- Three ink studies. Vary the bend of the bough and placement of the buds
-- on the broad horizontal paper, facing the desk's northward seats.
function Relief.study(paper: BasePart, room: string): Model
	local pose = paper.CFrame * CFrame.new(0, paper.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	local p = panel("Plum", pose, paper.Size.X * M, paper.Size.Z * M, GAUGE / 2)
	local function at(x: number, y: number)
		return { if room == Room.StudioB then 1 - x else x, if room == Room.Library then 1 - y else y }
	end
	local base, elbow, bend = at(0.141, 0.147), at(0.324, 0.494), at(0.557, 0.543)
	p.sheet(NAME.ink, 0, P.Lacquer, { base, at(0.204, 0.178), elbow })
	p.sheet(NAME.ink, 0, P.Lacquer, { elbow, at(0.3, 0.431), bend })
	p.sheet(NAME.ink, 1, P.Fin, { bend, at(0.524, 0.527), at(0.734, 0.866) })
	p.sheet(NAME.ink, 1, P.Fin, { elbow, at(0.344, 0.481), at(0.261, 0.763) })
	p.sheet(NAME.ink, 1, P.Fin, { bend, at(0.55, 0.568), at(0.856, 0.459) })
	local leaf = "PlumLeaf"
	local function sprig(a: number, b: number, x: number, y: number, colour: N.Finish)
		local start, tip = at(a, b), at(x, y)
		local c, d = a + (x - a) * 0.43, b + (y - b) * 0.43
		local dx, dy = (b - y) * 0.15, (x - a) * 0.32
		p.sheet(leaf, 1, colour, { start, at(c + dx, d + dy), tip })
		p.sheet(leaf, 1, JADE, { start, at(c - dx, d - dy), tip })
	end
	sprig(0.273, 0.37, 0.113, 0.421, RIVER)
	sprig(0.302, 0.6, 0.396, 0.78, SHALE)
	sprig(0.539, 0.544, 0.471, 0.755, RIVER)
	sprig(0.668, 0.513, 0.777, 0.364, SHALE)
	sprig(0.667, 0.75, 0.82, 0.673, RIVER)
	local aspect = paper.Size.Z / paper.Size.X
	local function bloom(point: { number }, radius: number, colour: N.Finish)
		local x, y = point[1], point[2]
		for i = 1, 5 do
			local angle = i * math.pi * 2 / 5 + x
			p.disc(
				NAME.bud,
				2,
				colour,
				x + math.cos(angle) * radius * aspect,
				y + math.sin(angle) * radius,
				radius * 0.57
			)
		end
		p.disc("Pollen", 3, P.Brass, x, y, radius * 0.5)
	end
	bloom(at(0.261, 0.763), 0.064, SHALE)
	bloom(at(0.856, 0.459), 0.052, P.Fin)
	bloom(at(0.734, 0.866), 0.043, JADE)
	bloom(at(0.628, 0.69), 0.038, P.OatmealLinen)
	bloom(at(0.391, 0.485), 0.061, JADE)

	return p.model
end

-- Share the same physical sheet cutter for additional ornament. The face
-- frame is centred in studs, looking into the backing along its LookVector.
export type Drawing = Panel
function Relief.drawing(name: string, face: CFrame, w: number, h: number): Drawing
	return panel(name, face, w, h, GAUGE)
end
return table.freeze(Relief)
