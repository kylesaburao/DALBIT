--!strict
-- Additional fixed fittings for the installed Private suites, in construction
-- space. Nothing here owns a seat, a light or a physical walking surface.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Rooms = require("./ResidenceRooms")
local Home = require("./ResidencePrivatePlan")
local Plan = require("./ResidenceSuitesPlan")
local P, D, S = N.P, N.Kit.Detail, N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })
local DECOR = table.freeze({ decor = true })
local BOARD, BRASS, SEAM = D.BOARD_T * S, D.BRASS_LINE_D * S, D.SEAM_W * S
local COUNTER = Home.counter
local SLAB = D.FINISH_T * S
local EDGE = 0.009 -- rebate for each layer of marquetry
local LINEN, TEAL, LEATHER = P.OatmealLinen, P.TealVelvet, P.CognacLeather
local STOCK: Plan.Stock = table.freeze({
	seam = SEAM,
	board = BOARD,
	inset = D.BASE_INSET * S,
	brass = BRASS,
})
type Room = Rooms.Room
type Finish = N.Finish

-- All offsets are relative to the saved furniture centre and its front.
local function mount(m: Instance, u: number, v: number, yaw: number)
	local function panel(
		name: string,
		x: number,
		y: number,
		w: number,
		d: number,
		low: number,
		high: number,
		finish: Finish
	)
		local a, b = F.offset(u, v, yaw, x, y)
		N.boxAt(m, name, a, b, (low + high) / 2, w, d, high - low, yaw, finish, DECOR)
	end
	local function tube(
		name: string,
		x: number,
		y: number,
		h: number,
		x1: number,
		y1: number,
		h1: number,
		r: number,
		finish: Finish
	)
		local a, b = F.offset(u, v, yaw, x, y)
		local c, d = F.offset(u, v, yaw, x1, y1)
		N.tube(m, name, a, b, h, c, d, h1, r, finish, DECOR)
	end
	return panel, tube
end

-- A second, inset field and paired metal keys frame each existing pull.
local function inlay(
	m: Instance,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	height: number,
	finish: Finish
)
	local panel = mount(m, u, v, yaw)
	local face = depth / 2 - BRASS
	for _, f in Plan.fields(STOCK, height, F.cabinetLayout(width, height)) do
		panel("Inset", f.x, face + EDGE / 2, f.width, EDGE, f.low, f.high, finish)
		for _, side in BOTH do
			local x = f.x + side * (f.width / 2 - SEAM)
			panel("Key", x, face + EDGE * 1.5, EDGE, EDGE, f.low + SEAM, f.high - SEAM, P.Brass)
		end
	end
end

local function entrance(m: Instance, r: Room)
	inlay(m, r.u0 + 0.56, 6.8, -90, 5.6, 0.68, 2.55, P.Walnut)
end

-- The channels bed into the rear timber spine. Cord wraps the uncovered
-- front ends of the two arms, with a fringe on the outside of the throw.
local function tailor(m: Instance, s: Plan.Settee)
	local panel, tube = mount(m, s.u, s.v, s.yaw)
	local arm = F.sofaArm(s.width, s.places)
	local half, rear = s.width / 2, -s.depth / 2
	local deck = (N.Kit.Plan.SEAT_Z - D.CUSHION_T) * S
	local top, high = D.SOFA_ARM_H * S, D.LOUNGE_BACK_H * S
	local pitch = s.width / s.places
	for i = 1, s.places do
		local x = (i - (s.places + 1) / 2) * pitch
		panel("Saddle", x, rear - EDGE, pitch - SEAM, 2 * EDGE, deck + SEAM, high - SEAM, LEATHER)
		for j = -2, 2 do
			local a = x + j * pitch / 6
			tube("Cord", a, rear - 2 * EDGE, deck + 2 * SEAM, a, rear - 2 * EDGE, high - 2 * SEAM, EDGE, LINEN)
		end
	end
	for _, side in BOTH do
		local x = side * (half - arm / 2)
		local edge = arm / 2 - SEAM
		panel("ArmEnd", x, -rear + EDGE / 2, 2 * edge, EDGE, deck + SEAM, top - SEAM, LEATHER)
		for _, sign in BOTH do
			local a = x + sign * (edge - EDGE)
			tube("Cord", a, -rear + EDGE, deck + SEAM, a, -rear + EDGE, top - SEAM, EDGE, LINEN)
		end
	end
	local span = math.min(0.55, s.depth / 2)
	local hem = top - 0.34
	for i = -5, 5 do
		local y = span * i / 12
		tube(
			"Tassel",
			half + SEAM / 2,
			y,
			hem,
			half + SEAM / 2,
			y,
			hem - 0.076,
			EDGE,
			if i % 2 == 0 then LINEN else TEAL
		)
	end
end

local function living(m: Instance, r: Room)
	local a = Home.living
	local face = r.v0 + Rooms.wall / 2
	inlay(m, a.u, face + 0.27, 0, 5.5, 0.5, 0.52, P.Walnut)
	for _, side in BOTH do
		local u = a.u + side * 2.15
		for i = -5, 5 do
			local x = u + i * 0.099
			N.cylinder(
				m,
				"Tambour",
				x,
				face + 0.24,
				0.69,
				2.65,
				0.032,
				if i == -side * 5 then P.Brass else P.Walnut,
				DECOR
			)
		end
	end
	local v = face + 0.34
	N.boxAt(m, "Soundbar", a.u, v, 0.58, 2.45, 0.23, 0.12, 0, P.Lacquer, DECOR)
	for i = -4, 4 do
		local x = a.u + i * 0.254
		N.tube(m, "Driver", x, v + 0.115, 0.58, x, v + 0.126, 0.58, 0.044, P.Fin, DECOR)
		N.tube(m, "Dome", x, v + 0.126, 0.58, x, v + 0.137, 0.58, 0.019, P.Brass, DECOR)
	end
	-- Lacquered remote and buttons in the unoccupied front corner.
	local x, y = a.tableU - 0.61, a.tableV + 0.5
	local panel, tube = mount(m, x, y, -9)
	local h = a.tableTop + 0.025
	panel("Remote", 0, 0, 0.078, 0.23, a.tableTop, h, P.Lacquer)
	tube("Dial", 0, 0.065, h, 0, 0.065, h + EDGE, 0.026, P.Stainless)
	for i = 0, 2 do
		panel("Button", 0, -0.073 + i * 0.032, 0.047, 0.015, h, h + EDGE, P.Fin)
	end
end

local function breakfast(m: Instance, _r: Room)
	local b = Home.breakfast
	inlay(m, b.teaU, b.teaV, 180, 1.55, 0.57, COUNTER, TEAL)
	for i = -1, 1 do
		local x = b.u + i * b.pitch
		local h = Home.deskHeight
		N.cylinder(m, "Saucer", x, b.v, h, h + EDGE, 0.059, P.Fin, DECOR)
		N.cylinder(m, "Condiment", x, b.v, h + EDGE, h + 0.057, 0.051, P.Ceramic, DECOR)
		N.cylinder(m, "Lid", x, b.v, h + 0.057, h + 0.069, 0.054, TEAL, DECOR)
		N.cylinder(m, "Knob", x, b.v, h + 0.069, h + 0.086, 0.015, P.Brass, DECOR)
	end
end

local function kitchen(m: Instance, _r: Room)
	inlay(m, 51.4, 21.7, 180, 3.1, 1.05, COUNTER - SLAB, P.Walnut)
	inlay(m, 51.625, 24.325, 180, 6.05, 0.59, COUNTER - SLAB, P.Fin)
	inlay(m, 49.83, 16.58, 0, 1.4, 0.68, 2.43, P.Fin)
	local x, v = 48.67, 20.55
	N.boxAt(m, "ControlRail", x + EDGE, v, 1.065, 2 * EDGE, 0.65, 0.13, 0, P.Stainless, DECOR)
	for _, side in BOTH do
		local y = v + side * 0.224
		N.tube(m, "OvenDial", x + 2 * EDGE, y, 1.065, x + 0.06, y, 1.065, 0.052, P.Fin, DECOR)
		N.tube(m, "DialInsert", x + 0.06, y, 1.065, x + 0.068, y, 1.065, 0.037, P.Brass, DECOR)
		for i = -1, 1 do
			N.boxAt(m, "Vent", x + EDGE, v + i * 0.21, 1.065 + side * 0.122, 2 * EDGE, 0.16, 0.018, 0, P.Fin, DECOR)
		end
	end
	for i = -2, 2 do
		N.tube(
			m,
			"Selector",
			x + 2 * EDGE,
			v + i * 0.048,
			1.065,
			x + 0.032,
			v + i * 0.048,
			1.065,
			0.015,
			P.Lacquer,
			DECOR
		)
	end
	-- Coffee press and cups on the pantry counter, beside the grinder.
	local u, y = 50.02, 18.49
	local h = COUNTER + 0.026
	N.cylinder(m, "PressFoot", u, y, COUNTER, h, 0.106, P.Fin, DECOR)
	N.cylinder(m, "Press", u, y, h, h + 0.21, 0.09, P.BrownGlass, DECOR)
	N.cylinder(m, "Lid", u, y, h + 0.21, h + 0.236, 0.095, P.Fin, DECOR)
	N.cylinder(m, "Rod", u, y, h + 0.236, h + 0.31, EDGE, P.Brass, DECOR)
	N.cylinder(m, "Cap", u, y, h + 0.31, h + 0.34, 0.031, P.Walnut, DECOR)
	for _, side in BOTH do
		Decor.tumbler(m, u + 0.24, y + side * 0.097, COUNTER)
	end
end

local function bedroom(m: Instance, _r: Room)
	local b, n, head, throw = Home.bed, Plan.night, Plan.head, Plan.throw
	local panel, tube = mount(m, b.u, b.v, b.yaw)
	local face = -head.face
	-- Corded channels stand in the upholstered bays. Start above the shams
	-- and leave the outer ends open behind each lamp.
	for i = -3, 3 do
		local x = i * head.pitch
		local low = if math.abs(i) <= 1 then b.top + 0.4 else head.bottom + SEAM
		for j = -2, 2 do
			local t = x + j * head.pad / 5
			tube("Flute", t, face, low, t, face, head.top - SEAM, 0.041, if j == 0 then LEATHER else LINEN)
		end
		for _, side in BOTH do
			local t = x + side * (head.pad / 2 - EDGE)
			tube("Binding", t, face, head.bottom + EDGE, t, face, head.top - EDGE, EDGE, P.Brass)
		end
	end
	panel(
		"Crown",
		0,
		-(head.back + head.oak) / 2,
		b.wing * 2,
		head.back - head.oak,
		head.edge,
		head.edge + 0.025,
		P.Brass
	)
	-- A woven band across each edge of the folded blanket. The short ropes
	-- sit on the fabric and end at the mattress edge, clear of the view.
	for _, d in { throw.start + SEAM, throw.stop - SEAM } do
		for i = -1, 1 do
			local y = -d + i * 2 * EDGE
			panel("WovenBand", 0, y, b.width, EDGE, throw.top, throw.top + EDGE, if i == 0 then LEATHER else LINEN)
		end
	end
	for _, side in BOTH do
		local t, station = side * n.t, b.head - n.depth / 2
		local u, v = F.offset(b.u, b.v, b.yaw, t, -station)
		inlay(m, u, v, b.yaw, n.width, n.depth, n.height, P.Walnut)
		local x = t - side * n.width / 3
		local y = -station + n.depth / 4
		tube("Coaster", x, y, n.height, x, y, n.height + EDGE, 0.087, LEATHER)
		u, v = F.offset(b.u, b.v, b.yaw, x, y)
		Decor.tumbler(m, u, v, n.height + EDGE)
		for i = -4, 4 do
			local distance = (throw.start + throw.stop) / 2 + i * (throw.stop - throw.start) / 10
			local edge = side * (b.width / 2 + 0.016)
			tube("Fringe", edge, -distance, 0.24, edge, -distance, 0.17, EDGE, LINEN)
		end
	end
	local u, v = F.offset(b.u, b.v, b.yaw, 0, -b.consoleD)
	inlay(m, u, v, b.yaw + 180, 4.7, 0.52, b.consoleTop, LEATHER)
end

local function reading(m: Instance, _r: Room)
	local a = Home.reading
	local x, v, h = 61.15, a.cabinetV, a.cabinetTop
	inlay(m, x, v, 0, 2.73, 0.38, h, P.Walnut)
	F.surface(m, x, v, 0, 0.69, 0.31, h, h + EDGE, LEATHER)
	for _, side in BOTH do
		local u = x + side * 0.144
		F.surface(m, u, v, 0, 0.282, 0.27, h + EDGE, h + 3 * EDGE, P.Ceramic)
		for i = 1, 3 do
			F.surface(m, u, v - 0.076 + i * 0.04, 0, 0.2 / i, EDGE, h + 3 * EDGE, h + 4 * EDGE, P.Fin)
		end
	end
	N.boxAt(m, "Ribbon", x + 0.06, v + 0.038, h + 4 * EDGE, 0.016, 0.237, EDGE, 0, P.Oxblood, DECOR)
end

local function foyer(m: Instance, r: Room)
	local a, b = r.poly[1], r.poly[2]
	local yaw = math.deg(math.atan2(b[2] - a[2], b[1] - a[1]))
	local u, v = F.offset(a[1], a[2], yaw, 4.61, 0.42)
	inlay(m, u, v, yaw, 1.75, 0.4, 0.8, LEATHER)
	local x, y = F.offset(u, v, yaw, 0.48, 0)
	Decor.book(m, x, y, yaw, 0.8, TEAL)
end

local function dressing(m: Instance, r: Room)
	local v = (r.v0 + r.v1) / 2
	local run = r.u0 + 0.625
	for _, side in BOTH do
		inlay(m, run, v + side * 1.76, -90, 1.48, 0.65, 2.56, P.Walnut)
		inlay(m, r.u1 - 0.725, v + side * 1.75, 90, 1.5, 0.65, 2.56, P.Walnut)
	end
	inlay(m, run + 0.025, v, -90, 2.04, 0.6, 0.66, LEATHER)
	inlay(m, 22.7, v, 0, 2.34, 0.92, COUNTER - SLAB, P.Walnut)
	-- Brass hanger shoulders, front plackets and contrasting folded hems.
	for i = 1, 8 do
		local y = v + (i - 4.5) * 0.19
		for _, side in BOTH do
			N.tube(m, "Hanger", run, y, 2.06, run + side * 0.192, y, 1.925, EDGE, P.Brass, DECOR)
		end
		local x = run + 0.22
		local shade = if i % 3 == 0 then LEATHER else LINEN
		N.boxAt(m, "Placket", x + EDGE / 2, y, 1.41, EDGE, 0.023, 0.98, 0, shade, DECOR)
		N.boxAt(m, "Cuff", x + EDGE / 2, y, 0.855, EDGE, 0.115, 0.046, 0, shade, DECOR)
	end
end

local function bath(m: Instance, r: Room)
	for _, side in BOTH do
		local u = if side < 0 then r.u0 + 0.6 else r.u1 - 0.6
		local v, h = 39.56, Home.vanityTop
		inlay(m, u, v, side * 90, 3.12, 0.56, h - SLAB, P.Walnut)
		local y = v - 0.95
		F.surface(m, u, y, 0, 0.37, 0.76, h, h + 0.032, P.BlackStone)
		local base = h + 0.032
		for i = -1, 1 do
			local at = y + i * 0.208
			local high = base + 0.166 + i * 0.045
			N.cylinder(m, "Bottle", u, at, base, high, 0.077, if i == 0 then P.Celadon else P.BrownGlass, DECOR)
			N.cylinder(m, "Collar", u, at, high, high + 0.025, 0.04, P.Brass, DECOR)
			N.cylinder(m, "Pump", u, at, high + 0.025, high + 0.08, 0.014, P.Fin, DECOR)
			N.boxAt(m, "Spout", u - side * 0.032, at, high + 0.09, 0.117, 0.032, 0.02, 0, P.Brass, DECOR)
		end
	end
	-- Slatted cedar bath bridge spanning the two 1.05 m rim edges.
	local u, v, top = 32.22, 42.4, 0.62
	for _, side in BOTH do
		N.boxAt(m, "Bearer", u, v + side * (1.05 - SLAB) / 2, top + EDGE, 0.45, SLAB, 2 * EDGE, 0, P.Walnut, DECOR)
	end
	for i = -3, 3 do
		F.surface(m, u + i * 0.063, v, 0, 0.053, 1.05, top + 2 * EDGE, top + 5 * EDGE, P.Oak)
	end
	local base = top + 5 * EDGE
	Decor.book(m, u, v + 0.22, 7, base, LEATHER)
	N.cylinder(m, "SoapDish", u, v - 0.26, base, base + 0.032, 0.126, P.Celadon, DECOR)
	F.surface(m, u, v - 0.26, -14, 0.122, 0.081, base + 0.032, base + 0.088, P.Ceramic)
end

local function library(m: Instance, r: Room)
	-- Brass arrises on the actual shelving grid. The uprights run through
	-- while the shelf bands die against them, clear of the book spines.
	local width, height = 6.7, 2.76
	local bays, rows, pitch, rise = F.shelfLayout(width, height)
	for _, side in BOTH do
		local v = if side < 0 then r.v0 + 0.46 else r.v1 - 0.46
		local face = v - side * (0.21 + EDGE)
		for i = 0, bays do
			local x = 22.1 + (i - bays / 2) * pitch
			N.boxAt(m, "Filet", x, face, height / 2, BOARD, 2 * EDGE, height, 0, P.Walnut, DECOR)
			for j = 0, rows do
				local h = j * rise + BOARD / 2
				N.tube(m, "Stud", x, face - side * EDGE, h, x, face - side * 2 * EDGE, h, EDGE, P.Brass, DECOR)
			end
		end
		for i = 1, bays do
			local x = 22.1 + (i - (bays + 1) / 2) * pitch
			for j = 0, rows do
				local h = j * rise + BOARD / 2
				N.boxAt(m, "GiltEdge", x, face, h, pitch - BOARD, 2 * EDGE, EDGE, 0, P.Brass, DECOR)
			end
		end
	end
end

local function court(m: Instance, r: Room)
	local x, v = 32.5, r.v1 - 0.74
	local deck = (N.Kit.Plan.SEAT_Z - D.CUSHION_T) * S
	for _, side in BOTH do
		N.boxAt(m, "Band", x, v + side * (0.34 + EDGE / 2), deck - BOARD / 2, 2.32, EDGE, BOARD / 2, 0, P.Brass, DECOR)
	end
	for i = 0, 11 do
		local angle = i * 30
		local u, y = F.offset(x, 27, angle, 1.97, 0)
		N.boxAt(m, "KerbKey", u, y, 0.26 + EDGE / 2, 0.062, 0.24, EDGE, angle, P.Brass, DECOR)
	end
end

local function studio(m: Instance, r: Room)
	local s = Home.studio
	local u, v = (r.u0 + r.u1) / 2, s.deskV
	local side = math.sign(u)
	inlay(m, side * 5.64, r.v0 + 0.6, 0, 3.9, 0.76, COUNTER, P.Walnut)
	inlay(m, side * 9.63, 33.04, 0, 2.23, 0.56, 2.39, LEATHER)
	inlay(m, side * 3.59, s.sofaV, -90 * side, 3.79, 0.63, Home.deskHeight, P.Walnut)
	local h = Home.deskHeight + 0.021
	for i = -4, 4 do
		for j = -1, 1 do
			N.boxAt(m, "Keycap", u + i * 0.055, v - 0.26 + j * 0.05, h + EDGE / 2, 0.046, 0.04, EDGE, 0, P.Fin, DECOR)
		end
	end
end

local function utility(m: Instance, _r: Room)
	local face = Home.foldV + 0.53
	for _, side in BOTH do
		local x = Home.foldU + side * 0.54
		for i = -2, 2 do
			local a = x + i * 0.109
			N.tube(m, "Program", a, face, 0.8, a, face + 0.016, 0.8, 0.022, P.Stainless, DECOR)
		end
		local y = Home.foldV + 0.58
		N.tube(m, "Hub", x, y, 0.41, x, y + EDGE, 0.41, 0.135, P.Fin, DECOR)
		N.tube(m, "Inset", x, y + EDGE, 0.41, x, y + 2 * EDGE, 0.41, 0.114, P.Water, DECOR)
		local a = x + side * 0.31
		N.boxAt(m, "Latch", a, y - 0.03, 0.41, 0.061, 0.08, 0.17, 0, P.Fin, DECOR)
	end
end

local DRAW: { [string]: (Instance, Room) -> () } = table.freeze({
	P01 = entrance,
	P02 = living,
	P03 = breakfast,
	P04 = kitchen,
	P05 = bedroom,
	P06 = reading,
	P07 = foyer,
	P08 = dressing,
	P09 = dressing,
	P10 = bath,
	P11 = library,
	P12 = court,
	P13 = studio,
	P14 = studio,
	P15 = utility,
})
local FACE = table.freeze({ decor = true, CastShadow = false })
local function picture(p: Plan.Picture, frame: CFrame): Model
	local model = Instance.new("Model")
	model.Name = p.title
	local origin = frame * N.cf(p.u, p.v, p.h, p.yaw)
	for _, mark in Plan.marks(p) do
		local depth = mark.layer * D.COPLANAR_SET * S
		local pose = origin * CFrame.new(mark.x / S, mark.y / S, depth / (2 * S))
		local part: BasePart
		if mark.rise ~= 0 then
			part = Instance.new("WedgePart")
			part.Size = Vector3.new(depth, mark.h, mark.w) / S
			part.CFrame = pose * CFrame.Angles(0, mark.rise * math.pi / 2, 0)
		elseif mark.round then
			local disc = Instance.new("Part")
			disc.Shape = Enum.PartType.Cylinder
			part = disc
			part.Size = Vector3.new(depth, mark.h, mark.w) / S
			part.CFrame = pose * CFrame.Angles(0, math.pi / 2, 0)
		else
			part = Instance.new("Part")
			part.Size = Vector3.new(mark.w, mark.h, depth) / S
			part.CFrame = pose * CFrame.Angles(0, 0, mark.angle)
		end
		part.Name = mark.name
		N.Kit.finish(part, P[mark.colour], FACE)
		part.Parent = model
	end
	return model
end

local function child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), parent.Name .. " missing " .. name)
end

local function paintings(residence: Instance, archive: Instance, frame: CFrame)
	assert(#archive:GetChildren() == 0, "ResidenceSuites: expected empty archive")
	local private = child(residence, "Private")
	local suites = child(child(residence, "Joinery"), "Suites")
	local changes: { { target: Instance, parts: { Instance }, image: Model } } = {}
	for _, p in Plan.pictures do
		local target = child(suites, p.id)
		assert(target:FindFirstChild(p.title) == nil, p.title .. " already present")
		local source = target
		local removed: { Instance } = {}
		local backing = child(child(private, p.id), "Furnishings")
		local ground: Instance
		if p.id == Rooms.byId.P01.id then
			source = child(backing, "Valley")
			ground = child(source, "Ground")
			local overlay = child(target, source.Name)
			assert(overlay:IsA("Model") and #overlay:GetDescendants() == 161, "Valley assembly")
			for _, part in overlay:GetDescendants() do
				assert(
					part:IsA("BasePart") and part.Anchored and not part.CanCollide and not part.Locked,
					"Valley part"
				)
			end
			table.insert(removed, overlay)
		else
			ground = child(backing, "PresentationPanel")
		end
		assert(ground:IsA("BasePart"), p.title)
		local normal = if p.yaw == 0 then ground.Size.Z else ground.Size.X
		local centre = frame * N.cf(p.u, p.v, p.h, p.yaw) * CFrame.new(0, 0, -normal / 2)
		assert((ground.Position - centre.Position).Magnitude <= D.JOINT_TOL, p.title .. " mount")
		local children = source:GetChildren()
		local names: { string } = {}
		for _, item in children do
			table.insert(names, item.Name)
		end
		for _, i in Plan.selection(p.id, names) do
			local item = children[i]
			assert(
				item:IsA("Part")
					and item.Anchored
					and not item.CanCollide
					and not item.Locked
					and #item:GetChildren() == 0,
				item.Name
			)
			table.insert(removed, item)
		end
		table.insert(changes, { target = target, parts = removed, image = picture(p, frame) })
	end
	for _, change in changes do
		local folder = N.Kit.folder(archive, change.target.Name)
		for _, part in change.parts do
			part.Parent = folder
		end
		change.image.Parent = change.target
	end
end

local function build(parent: Instance)
	local sofas = Plan.settees()
	for _, room in Rooms.list do
		local draw = DRAW[room.id]
		if draw ~= nil then
			local m = N.model(parent, room.id)
			draw(m, room)
			for _, s in sofas do
				if s.room == room then
					tailor(N.model(m, "Tailoring"), s)
				end
			end
			for _, p in Plan.pictures do
				if p.id == room.id then
					picture(p, CFrame.identity).Parent = m
				end
			end
		end
	end
end
return table.freeze({ build = build, paintings = paintings })
