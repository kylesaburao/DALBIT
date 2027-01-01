--!strict
-- Edit-only surface and general lighting package outside the grand hall.
-- Floors and backing rafts are fixed architecture. Fittings remain editable.
-- buildMatchedFloors stages only the Dining and Piers models in construction coordinates.
-- floorGroup lays a selected schedule with its original grain and tone indices.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Form = require("./Residence93Form")
local R = require("./Residence93")
local Floors = require("./ResidenceFloorsPlan")
local Ground = require("./Residence93FinishesPlan")
local Overhead = require("./Residence93FinishesCeiling")
local Cut = require("./Residence93FinishesCut")
local K, P, M = N.Kit, N.P, N.MetresPerStud
local ANGLE = require("./ResidenceLightPlan").angle
local S, G, H = Floors.stock, Ground.stock, Overhead.stock
local LINE = K.Detail.BRASS_LINE_D * M
local TRIM = K.Detail.BRASS_LINE * M
local GAP = K.Detail.PANELLING_REVEAL * M
local GOLDEN = math.pi * (3 - math.sqrt(5)) -- break up repeated board and stone tones
local HARDWARE: N.Options = table.freeze({ decor = true })
local ROOF: N.Options = table.freeze({ CanCollide = true })
local NAME = table.freeze({
	floor = "Floors",
	ceiling = "Ceilings",
	lights = "Lights",
	tray = "Tray",
	edge = "CoveReturn",
	lens = "Opal",
	reveal = "GiltReveal",
	opal = "Ribbon",
	bezel = "Bezel",
	socket = "Housing",
	slot = "AirReturn",
	vane = "DiffuserFin",
	baffle = "Baffle",
	sleeve = "Lampholder",
	cap = "CoveCap",
	gasket = "Gasket",
})
local FINISH: { [string]: N.Finish } = table.freeze({
	[S.Oak] = P.Oak,
	[S.Walnut] = P.Walnut,
	[S.Border] = P.Walnut,
	[S.String] = P.Brass,
	[S.Parquet] = P.Oak,
	[S.Slate] = P.BlackStone,
	[S.Tile] = P.Ceramic,
	[S.Sill] = P.Fin,
	[S.Paver] = P.Paving,
	[G.chevron] = P.Oak,
	[G.dark] = P.Walnut,
	[G.primary] = P.Oak,
	[G.pier] = P.Paving,
	[G.pierKey] = P.Stone,
	[G.pierEdge] = P.Fin,
	[G.mosaic] = P.Ceramic,
	[G.chip] = P.Fin,
	[G.stone] = P.Stone,
	[G.gravel] = P.Concrete,
	[G.spa] = P.Paving,
	[G.grill] = P.Walnut,
	[G.slat] = P.Oak,
	[G.cinema] = P.CharcoalWool,
	[G.karaoke] = P.TealVelvet,
	[G.carpet] = P.CharcoalWool,
	[G.binding] = P.OatmealLinen,
	[H.oak] = P.Oak,
	[H.dark] = P.CharcoalWool,
	[H.cream] = P.OatmealLinen,
	[H.smoke] = P.Walnut,
	[H.wet] = P.Stone,
	[H.back] = P.Charcoal,
	[H.roof] = P.Charcoal,
	[H.channel] = P.Fin,
	[H.casing] = P.Oak,
})

-- Local +Z of a WedgePart points to the square end. Roll the grain frame
-- so its X is vertical and Y runs toward the high corner in the cut table.
local function wedge(p: Cut.Part, frame: CFrame, height: number, metresPerStud: number): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = Vector3.new(height, p.d, p.w) / metresPerStud
	part.CFrame = frame * CFrame.Angles(0, math.pi / 2, -p.hand * math.pi / 2)
	return part
end

local function sheet(parent: Instance, p: Cut.Part, stock: string, lo: number, hi: number, opts: N.Options): BasePart
	local finish = assert(FINISH[stock], `Residence93Finishes: unknown material {stock}`)
	local centre = (lo + hi) / 2
	if p.hand == 0 then
		return N.boxAt(parent, stock, p.u, p.v, centre, p.w, p.d, hi - lo, p.yaw, finish, opts)
	end
	local part = wedge(p, N.cf(p.u, p.v, centre, p.yaw), hi - lo, M)
	part.Name = stock
	K.finish(part, finish, opts)
	part.Parent = parent
	return part
end

-- Cut at the origin with one stud of thickness so even the fine string
-- mitres survive. Cut.parts orders these as the grain-aligned centre and
-- two ends pointing inward. Scale the union and its offset together.
local function floorDie(parent: Instance, stock: string, pattern: { Cut.Part }): UnionOperation
	local core, left, right = pattern[1], pattern[2], pattern[3]
	local height = Floors.top
	local middle = Instance.new("Part")
	middle.Anchored = true
	middle.CFrame = CFrame.new()
	middle.Size = Vector3.new(core.w, height, core.d) / height
	local function tip(p: Cut.Part, side: number): WedgePart
		local frame = CFrame.new(side * (core.w + p.w) / (2 * height), 0, 0)
		local part = wedge(p, frame * K.yaw(if side < 0 then 0 else 180), height, height)
		part.Anchored = true
		return part
	end
	local parts: { BasePart } = { middle, tip(left, -1), tip(right, 1) }
	local die = Form.combine(parent, stock, parts, {}, FINISH[stock], HARDWARE)
	local size = Vector3.new(core.w + left.w + right.w, height, core.d)
	assert(
		die:IsA("UnionOperation") and (die.Size - size / height).Magnitude <= K.Detail.JOINT_TOL,
		`Residence93Finishes: incorrect {stock} die bounds`
	)
	die.Size = size / M
	die.CFrame = CFrame.new(die.Position * (height / M - 1)) * die.CFrame
	return die
end

local function floorGroup(parent: Instance, name: string, group: { Ground.Panel }): Model
	local m, flush = K.chunk(name)
	local dies: { [{ Cut.Part }]: UnionOperation } = {}
	for _, piece in group do
		local pattern, p = piece.pattern, piece.part
		if pattern ~= nil and p.hand ~= 0 then
			continue -- both mitres are part of the centre's stamp
		end
		local finish = FINISH[piece.stock]
		local opts: N.Options = { decor = true, CastShadow = false }
		local timber = finish == P.Oak or finish == P.Walnut
		if timber or finish == P.Stone or finish == P.Paving or finish == P.Ceramic then
			local shade = K.Detail.TILE_TONE * (if timber then 3 else 1)
			opts.color = K.tone(finish[2], math.round(shade * math.sin(GOLDEN * piece.index)))
		end
		if pattern == nil then
			sheet(m, p, piece.stock, 0, Floors.top, opts)
		else
			local cached: UnionOperation? = dies[pattern]
			local die = if cached ~= nil then cached else floorDie(m, piece.stock, pattern)
			dies[pattern] = die
			local part = die:Clone()
			part.Name = piece.stock
			part.CFrame = N.cf(p.u, p.v, Floors.top / 2, p.yaw) * die.CFrame
			part.UsePartColor = true
			K.finish(part, finish, opts)
			part.Parent = m
		end
	end
	for _, die in dies do
		die:Destroy()
	end
	return K.structural(flush(parent))
end

-- Use the full schedule for earlier claims, but construct only the single
-- unframed replacement model in the writer's detached staging folder.
local function buildSalon(parent: Instance): Model
	local name = Ground.names.salon
	return floorGroup(parent, name, Ground.make(N.Plan)[name])
end

local function buildFern(parent: Instance): Model
	local name = Ground.names.fern
	return floorGroup(parent, name, Ground.make(N.Plan)[name])
end

local function buildMatchedFloors(stage: Instance)
	assert(not stage:IsDescendantOf(game), "Residence93Finishes: detached stage required")
	local groups = Ground.make(N.Plan)
	for _, name in { Ground.names.dining, Ground.names.piers } do
		floorGroup(stage, name, groups[name])
	end
end

local function expose(part: BasePart, s: Overhead.Light, preset: string, face: Enum.NormalId)
	local light = K.light(part, preset, face)
	light.Angle = ANGLE
	light.Range = K.Light.RaftDown.Range
	R.light(light, s.room)
	R.glow(part, s.room)
end

-- The two open rings expose the recessed opal from below. Cylinder
-- local X faces up in the residence frame.
local function button(parent: Instance, s: Overhead.Light)
	local top, r = s.top, Overhead.radius
	local base = top - TRIM
	local aperture = r - LINE
	local function collar(name: string, bottom: number, high: number, radius: number, finish: N.Finish)
		Form.rim(
			parent,
			name,
			s.u,
			s.v,
			2 * radius,
			2 * radius,
			bottom,
			high,
			0,
			radius,
			radius - aperture,
			finish,
			HARDWARE
		)
	end
	N.cylinder(parent, NAME.socket, s.u, s.v, top - LINE, top, r - GAP, P.Fin, HARDWARE)
	collar(NAME.baffle, base + GAP, top - LINE, r - GAP, P.Hood)
	collar(NAME.bezel, base, base + GAP, r, P.Brass)
	N.cylinder(parent, NAME.sleeve, s.u, s.v, base + LINE, top - LINE, aperture, P.Fin, HARDWARE)
	local lens = N.cylinder(parent, NAME.lens, s.u, s.v, base + GAP, base + LINE, aperture, P.Glow, HARDWARE)
	expose(lens, s, "Soffit", Enum.NormalId.Left)
end

-- Folded returns, two shielded ribbons and a recessed centre diffuser.
-- Cap both ends so the side section also reads from an upper landing.
local function cove(parent: Instance, s: Overhead.Light)
	local w, half = s.width, 2 * TRIM
	local function rail(
		name: string,
		y: number,
		width: number,
		depth: number,
		start: number,
		stop: number,
		finish: N.Finish
	)
		local u, v = F.offset(s.u, s.v, s.yaw, 0, y)
		return N.boxAt(
			parent,
			name,
			u,
			v,
			s.top - (start + stop) / 2,
			width,
			depth,
			stop - start,
			s.yaw,
			finish,
			HARDWARE
		)
	end
	rail(NAME.tray, 0, w, 2 * half, 0, LINE, P.Walnut)
	for _, side in { -1, 1 } do
		local y = side * (half - LINE)
		rail(NAME.edge, y, w, 2 * LINE, LINE, TRIM, P.Fin)
		rail(NAME.reveal, y, w, 2 * LINE, TRIM, TRIM + GAP, P.Brass)
		local lip = rail(NAME.opal, side * (half - 2 * LINE - GAP), w - 2 * LINE, 2 * GAP, LINE, 2 * LINE, P.Glow)
		R.glow(lip, s.room)
		-- Recessed dark ventilation slot with a projecting bronze fin.
		local vent = side * (LINE + TRIM) / 2
		rail(NAME.slot, vent, w - 2 * LINE, TRIM - LINE, LINE, LINE + GAP, P.Hood)
		rail(NAME.vane, vent, w - 2 * LINE, GAP, LINE + GAP, TRIM, P.Fin)
		rail(NAME.gasket, side * (LINE + GAP / 2), w - 2 * LINE, GAP, LINE + GAP, TRIM, P.Hood)
		local u, v = F.offset(s.u, s.v, s.yaw, side * (w - LINE) / 2, 0)
		N.boxAt(
			parent,
			NAME.edge,
			u,
			v,
			s.top - (LINE + TRIM) / 2,
			LINE,
			2 * half - 4 * LINE,
			TRIM - LINE,
			s.yaw,
			P.Fin,
			HARDWARE
		)
		N.boxAt(
			parent,
			NAME.cap,
			u,
			v,
			s.top - TRIM - GAP / 2,
			LINE,
			2 * half - 4 * LINE,
			GAP,
			s.yaw,
			P.Brass,
			HARDWARE
		)
	end
	local lens = rail(NAME.lens, 0, w - 2 * LINE, 2 * LINE, LINE, 2 * LINE + GAP, P.Glow)
	expose(lens, s, "RaftDown", Enum.NormalId.Bottom)
end

local function build(parent: Instance)
	local floors = K.folder(parent, NAME.floor)
	for name, group in Ground.make(N.Plan) do
		floorGroup(floors, name, group)
	end
	local schedule = Overhead.make(N.Plan, LINE, GAP)
	local m, flush = K.chunk(NAME.ceiling)
	for _, p in schedule.panels do
		local roof = p.stock == H.roof or p.stock == H.back
		local panel = sheet(m, p.part, p.stock, p.bottom, p.top, if roof then ROOF else HARDWARE)
		if roof then
			K.structural(panel)
		end
	end
	flush(parent)
	local lights, install = K.chunk(NAME.lights)
	for _, s in schedule.lights do
		if s.width > 0 then
			cove(lights, s)
		else
			button(lights, s)
		end
	end
	install(parent)
end

return table.freeze({
	build = build,
	floorGroup = floorGroup,
	buildSalon = buildSalon,
	buildFern = buildFern,
	buildMatchedFloors = buildMatchedFloors,
	names = NAME,
})
