--!strict
-- Southern furniture fittings. Footprints are in upper GUST metres. +V is
-- the user side of cabinets and the direction an occupant faces at yaw 0.
local N = require("./ResidenceNative")
local Form = require("./Residence93Form")
local F = require("./ResidenceFurniture").fitted
local East = require("./Residence93EastDetails")
local D = require("./ResidenceSocialDecor").fitted
local R = require("./Residence93")
local Plan = require("./Residence93Plan")
local P, M, Kit = N.P, N.MetresPerStud, N.Kit
local Joinery = require("./Residence93SuitesFit")
local DECOR, BOTH, SEAT = Joinery.decor, Joinery.sides, Joinery.seat
local JOINT = Kit.Detail.SEAM_W * M
local SEAT_TOP = Kit.Plan.SEAT_Z * M
local BOARD = Kit.Detail.BOARD_T * M
local Fit = {
	both = BOTH,
	decor = DECOR,
	seat = SEAT,
	seatTop = SEAT_TOP,
	floor = require("./ResidenceFloorsPlan").top,
}

-- Profile frames run across local X, rise on +Y and advance along -Z.
-- The diagonal in each span is a real slope. Its low edge sinks into
-- the web so the union has one continuous skin and no exposed joints.
export type Node = { at: number, rise: number }
function Fit.profile(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	nodes: { Node },
	finish: N.Finish,
	opts: N.Options?
)
	local operands = Instance.new("Folder")
	local parts: { BasePart } = {}
	local function span(lo: number, hi: number, base: number, top: number, flip: boolean?)
		local p: BasePart
		if flip ~= nil then
			p = Instance.new("WedgePart")
		else
			p = Instance.new("Part")
		end
		p.Size = Vector3.new(width, top - base, hi - lo) / M
		p.CFrame = cf
			* CFrame.new(0, (base + top) / (2 * M), -(lo + hi) / (2 * M))
			* CFrame.Angles(0, if flip == true then math.pi else 0, 0)
		Kit.finish(p, finish, DECOR)
		p.Parent = operands
		table.insert(parts, p)
	end
	local low = math.huge
	for _, node in nodes do
		low = math.min(low, node.rise)
	end
	span(nodes[1].at, nodes[#nodes].at, 0, low / 2)
	for i = 2, #nodes do
		local a, b = nodes[i - 1], nodes[i]
		local lower, upper = math.min(a.rise, b.rise), math.max(a.rise, b.rise)
		span(a.at, b.at, low / 3, lower)
		if upper - lower > 0.0001 then
			span(a.at, b.at, lower - 0.0015, upper, b.rise > a.rise)
		end
	end
	local solid = Form.combine(parent, name, parts, {}, finish, opts)
	operands:Destroy()
	return solid
end

-- A bent shell follows the arc about local Y with its midpoint on +Z.
-- Two radial planes and a bore leave genuine inner and outer returns.
function Fit.arc(
	parent: Instance,
	name: string,
	cf: CFrame,
	inner: number,
	outer: number,
	angle: number,
	h: number,
	stock: N.Finish
)
	assert(angle > 0 and angle <= 180 and inner > 0 and outer > inner, "annular section")
	-- Work in the tangent frame, cutting from a blank sized to the
	-- actual chord. A full round blank would envelop the entire lounge.
	local operands = Instance.new("Folder")
	local half = math.rad(angle / 2)
	local from = inner * math.cos(half)
	local function blank(x: number, y: number, z: number, frame: CFrame)
		local p = Instance.new("Part")
		p.Size = Vector3.new(x, y, z) / M
		p.CFrame = frame
		Kit.finish(p, stock, DECOR)
		p.Parent = operands
		return p
	end
	local function drill(r: number)
		local p = blank(h + 0.12, 2 * r, 2 * r, CFrame.Angles(0, 0, math.pi / 2))
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local core = blank(2 * outer * math.sin(half), h, outer - from, CFrame.new(0, 0, (outer + from) / (2 * M)))
	local side = 2 * outer + 0.08
	local plate = blank(side, h + 0.04, side, CFrame.new())
	local outside = Form.combine(operands, "Outside", { plate }, { drill(outer) }, stock, DECOR)
	local cuts: { BasePart } = { drill(inner), outside }
	if angle < 180 then
		for _, s in BOTH do
			local plane = CFrame.Angles(0, s * half, 0) * CFrame.new(s * outer / M, 0, 0)
			table.insert(cuts, blank(outer * 2, h + 0.06, outer * 2.2, plane))
		end
	end
	local solid = Form.combine(parent, name, { core }, cuts, stock, DECOR)
	solid.CFrame = cf * solid.CFrame
	solid.CanQuery = false
	operands:Destroy()
	return solid
end

function Fit.bead(parent: Instance, name: string, u: number, v: number, h: number, r: number, stock: N.Finish)
	local p = N.boxAt(parent, name, u, v, h, 2 * r, 2 * r, 2 * r, 0, stock, DECOR)
	assert(p:IsA("Part"), "sphere")
	p.Shape = Enum.PartType.Ball
	return p
end

-- A vertical milled face reads left-to-right from +V. Width and height
-- follow the face, with depth normal to it.
function Fit.face(
	parent: Instance,
	name: string,
	frame: CFrame,
	w: number,
	h: number,
	d: number,
	r: number,
	stock: N.Finish
)
	return Form.place(parent, name, frame * CFrame.Angles(math.pi / 2, 0, 0), w, h, d, r, stock, DECOR)
end

function Fit.bezel(
	parent: Instance,
	name: string,
	frame: CFrame,
	w: number,
	h: number,
	d: number,
	r: number,
	lip: number,
	stock: N.Finish
)
	return Form.rimAt(parent, name, frame * CFrame.Angles(math.pi / 2, 0, 0), w, h, d, r, lip, stock, DECOR)
end

function Fit.wall(name: string): Plan.Wall
	for _, wall in Plan.walls do
		if wall.name == name then
			return wall
		end
	end
	error("Residence south: missing wall " .. name)
end

-- Upholstery uses house textiles with the ink, moss and bronze tones
-- drawn from the existing swatches. Keep their material local to the piece.
local function cloth(source: N.Finish, dye: N.Finish, ground: N.Finish): N.Finish
	local a, b = dye[2] :: Color3, ground[2] :: Color3
	return table.freeze({ source[1], Color3.new((a.R + b.R) / 2, (a.G + b.G) / 2, (a.B + b.B) / 2) })
end
Fit.ink = cloth(P.CognacLeather, P.RoyalVelvet, P.Lacquer)
Fit.moss = cloth(P.CharcoalWool, P.Foliage, P.TealVelvet)
Fit.taupe = cloth(P.CharcoalWool, P.Fin, P.CharcoalWool)

-- Each new light is linked once at its fixture. Fixed task lights use
-- Kit.light directly so ambient scene changes can't turn them off.
function Fit.lamp(parent: Instance, room: string, u: number, v: number, base: number)
	local m = F.lamp(parent, u, v, 0, if base == 0 then 1.45 else 0.51, base)
	for _, item in m:GetDescendants() do
		if item:IsA("Light") then
			R.light(item, room)
			local shade = item.Parent
			if shade and shade:IsA("BasePart") then
				R.glow(shade, room)
			end
		end
	end
end

function Fit.panel(parent: Instance, room: string, u: number, v: number, yaw: number)
	East.panel(parent, u, v, yaw, room)
	local a, b = F.offset(u, v, yaw, 0, 0.012)
	local c, d = F.offset(u, v, yaw, 0, 0.051)
	N.tube(parent, "Trim", a, b, 1.29, c, d, 1.29, 0.07, P.Fin, DECOR)
	local x, y = F.offset(u, v, yaw, 0, 0.065)
	local knob = N.tube(parent, "Volume", c, d, 1.29, x, y, 1.29, 0.054, P.Brass, DECOR)
	R.control(knob, R.Control.Volume, room)
end

function Fit.seats(model: Model, places: number)
	local seats: { Seat } = {}
	for _, p in model:GetChildren() do
		if p:IsA("Seat") then
			table.insert(seats, p)
		end
	end
	assert(#seats == places, "Residence south: upholstery seat count")
	-- Furniture pads are emitted left to right along the local U axis.
	for i = 1, places, 2 do
		if i < places then
			R.pair(seats[i], seats[i + 1], R.Pose.Sit)
		else
			R.seat(seats[i], R.Pose.Sit)
		end
	end
end

function Fit.sofa(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	n: number,
	finish: N.Finish
)
	local m = F.sofa(parent, u, v, yaw, w, d, n, finish)
	Fit.seats(m, n)
	-- Round the crest into a stitched front edge at each end. Keep the
	-- bolster clear of seated shoulders and the approach clear of throws.
	local h = Kit.Detail.LOUNGE_BACK_H * M - Kit.Detail.CUSHION_TOP_GAP * M
	local y = Kit.Detail.SOFA_BACK_T * M - d / 2
	local arm = F.sofaArm(w, n)
	local x1, y1 = F.offset(u, v, yaw, -w / 2 + arm, y - 0.02)
	local x2, y2 = F.offset(u, v, yaw, w / 2 - arm, y - 0.02)
	N.tube(m, "RolledCrest", x1, y1, h, x2, y2, h, 0.035, finish, DECOR)
	for _, side in BOTH do
		local x = (w / 2 - arm - 0.22) * side
		local a, b = F.offset(u, v, yaw, x, y + 0.06)
		local slip = if finish == P.OatmealLinen then Fit.moss else P.OatmealLinen
		local cf = N.cf(a, b, SEAT_TOP + 0.192, yaw + side * 8) * CFrame.Angles(-0.136, 0, side * 0.086)
		Fit.face(m, "SilkCushion", cf, 0.37, 0.4, 0.14, 0.074, slip)
		Fit.bezel(m, "Seam", cf, 0.381, 0.411, 0.015, 0.08, 0.012, P.CognacLeather)
		Fit.face(m, "WovenBand", cf * CFrame.new(0, 0, -0.074 / M), 0.052, 0.394, 0.009, 0.019, P.Walnut)
	end
end

-- Wrapped upholstery. The outermost arc is held to the drawing radius.
-- Each cushion faces the centre, with a continuous back on the outer arc.
export type Arc = {
	u: number,
	v: number,
	r: number,
	depth: number,
	start: number,
	span: number,
	count: number,
	screenU: number?,
}
function Fit.crescent(parent: Instance, arc: Arc, finish: N.Finish)
	local model = N.model(parent, "Crescent")
	local back = Kit.Detail.SOFA_BACK_T * M
	local step = arc.span / arc.count
	local half = math.rad(step / 2)
	local outer = arc.r
	local inner = outer - arc.depth
	local mid = (outer + inner - back) / 2 - outer * (1 - math.cos(half))
	local seats: { BasePart } = {}
	local top = SEAT_TOP
	local function bearing(i: number)
		return arc.start + 90 + (i - 0.5) * step
	end
	-- Cut each profile once in its own tangent frame. Keep the cut's
	-- local offset before installing the first section as the clone source.
	local jig = Instance.new("Folder")
	local function section(
		name: string,
		ri: number,
		ro: number,
		h: number,
		rise: number,
		stock: N.Finish,
		angle: number
	)
		local shape = Fit.arc(jig, name, CFrame.new(), ri, ro, angle, rise, stock)
		assert(shape:IsA("UnionOperation"), name)
		local offset = shape.CFrame
		return function(i: number)
			local piece = if i == 1 then shape else shape:Clone()
			piece.Name = name
			piece.UsePartColor = true
			Kit.finish(piece, stock, DECOR)
			piece.CanQuery = false
			piece.CFrame = N.cf(arc.u, arc.v, h, bearing(i)) * offset
			piece.Parent = model
		end
	end
	local function sweep(name: string, ri: number, ro: number, h: number, rise: number, stock: N.Finish)
		local place = section(name, ri, ro, h, rise, stock, step)
		for i = 1, arc.count do
			place(i)
		end
	end
	sweep("RecessedToe", inner + 0.092, outer - 0.074, 0.065, 0.13, P.Fin)
	sweep("Spine", outer - back, outer, 0.525, 0.79, P.Walnut)
	sweep("Inlay", outer - back, outer, 0.924, 0.008, P.Brass)
	sweep("Crown", outer - back - 0.027, outer + 0.006, 0.956, 0.056, finish)
	sweep("SeatWelt", inner - 0.003, inner + 0.026, top - 0.039, 0.017, P.CognacLeather)
	local angle = step - math.deg(JOINT / mid)
	local pad = section("Pad", inner, outer - back, (0.13 + top) / 2, top - 0.13, finish, angle)
	local lumbar = section("Lumbar", outer - back - 0.098, outer - back, (0.925 + top) / 2, 0.925 - top, finish, angle)
	local width = 2 * math.sin(half) * inner - JOINT
	for i = 1, arc.count do
		local yaw = bearing(i)
		pad(i)
		lumbar(i)
		local x, y = F.offset(arc.u, arc.v, yaw, 0, -mid)
		local depth = 2 * math.min(mid - inner, (outer - back) * math.cos(half) - mid)
		N.boxAt(model, "Support", x, y, top / 2 - 0.025, width, depth, top - 0.05, yaw, P.Invisible)
		-- At the karaoke wings the line of sight is off the radius.
		-- Turn the occupant to the display within the pad's footprint.
		local view = arc.screenU
		-- Stagger the last three places slightly so a seated neighbour
		-- clears even the near vertical edge of the display.
		if view ~= nil then
			local place = if arc.start < 0 then arc.count + 1 - i else i
			local shift = if place == 5 then 0.13 elseif place == 4 then -0.035 elseif place == 3 then -0.055 else 0
			x, y = F.offset(x, y, yaw, 0, -shift)
		end
		local aim = if view ~= nil then 90 + math.deg(math.atan2(y - arc.v, x - view)) else yaw
		local seatWidth = if view ~= nil then math.min(width, depth) * 0.81 else width
		local seatDepth = if view ~= nil then seatWidth else depth
		table.insert(
			seats,
			N.boxAt(model, "Place", x, y, top - 0.019, seatWidth, seatDepth, 0.04, aim, P.Invisible, SEAT)
		)
		local post = outer - back - 0.11
		local u, v = F.offset(arc.u, arc.v, yaw, 0, -post)
		N.tube(
			model,
			"KidneyRoll",
			u - 0.24 * math.cos(math.rad(yaw)),
			v - 0.24 * math.sin(math.rad(yaw)),
			top + 0.1,
			u + 0.24 * math.cos(math.rad(yaw)),
			v + 0.24 * math.sin(math.rad(yaw)),
			top + 0.1,
			0.099,
			Fit.taupe,
			DECOR
		)
		if i % 2 == 1 and (view == nil or i == 3) then
			u, v = F.offset(arc.u, arc.v, yaw, 0.173, -post + 0.12)
			local frame = N.cf(u, v, top + 0.203, yaw) * CFrame.Angles(-0.15, 0, 0.104)
			Fit.face(model, "Silk", frame, 0.384, 0.406, 0.143, 0.073, P.OatmealLinen)
			Fit.bezel(model, "SilkCord", frame, 0.395, 0.417, 0.021, 0.078, 0.015, P.CognacLeather)
		end
	end
	jig:Destroy()
	for i = 1, arc.count, 2 do
		if i < arc.count then
			R.pair(seats[i], seats[i + 1], R.Pose.Sit)
		else
			R.seat(seats[i], R.Pose.Sit)
		end
	end
end

function Fit.vent(parent: Instance, u: number, v: number, h: number)
	local m = N.model(parent, "OffsetReturn")
	Form.rounded(m, "Duct", u, v, 0.55, 1.02, h - 0.082, h, 0, 0.064, P.Hood, DECOR)
	Form.rim(m, "Rebate", u, v, 0.554, 1.024, h - 0.113, h - 0.081, 0, 0.066, 0.023, P.Brass, DECOR)
	for i = -4, 4 do
		local blade = N.boxAt(m, "Baffle", u, v + i * 0.106, h - 0.097, 0.489, 0.064, 0.013, 0, P.Fin, DECOR)
		blade.CFrame *= CFrame.Angles(math.rad(28), 0, 0)
	end
end

function Fit.bins(parent: Instance, room: string, u: number, v: number, yaw: number, w: number, d: number, n: number)
	local m = N.model(parent, "RecordIsland")
	local t = East.at(m, u, v, yaw)
	t.panel("Inset", 0, 0, w - 0.14, d - 0.14, 0, 0.13, P.Fin)
	Form.rounded(m, "Carcass", u, v, w, d, 0.13, 0.655, yaw, 0.086, P.Walnut)
	Form.rounded(m, "Ledgelip", u, v, w, d, 0.655, 0.66, yaw, 0.086, P.Brass)
	local back = N.cf(u, v, 0.394, yaw) * CFrame.new(0, 0, (d / 2 + 0.003) / M)
	Fit.bezel(m, "BackInlay", back, w - 0.21, 0.387, 0.008, 0.075, 0.011, P.Brass)
	local bay = (w - BOARD) / n
	for i = 0, n do
		t.panel("Divider", (i - n / 2) * bay, 0, BOARD, d, 0.66, 0.9, P.Walnut)
	end
	for i = 1, n do
		local x, y = t.point((i - (n + 1) / 2) * bay, 0)
		local tray = N.model(m, "RecordBin")
		local slot = East.at(tray, x, y, yaw)
		slot.panel("Lip", 0, (BOARD - d) / 2, bay - BOARD, BOARD, 0.66, 0.876, P.Fin)
		-- Leave one pitch between the stack and the removable front sleeve.
		local pitch = 0.036
		local count = math.floor((d - 2 * BOARD) / pitch) - 1
		for j = 1, count do
			local colour = if (i + j) % 3 == 1 then Fit.ink elseif j % 4 == 0 then P.TealVelvet else P.Oak
			slot.panel("Album", 0, BOARD - d / 2 + (j - 0.5) * pitch, 0.36, 0.03, 0.66, 1.02, colour, DECOR)
		end
		local a, b = slot.point(0, d / 2 - 0.031)
		local lipA, lipB = slot.point(0, d / 2 - 0.006)
		N.tube(tray, "Keeper", lipA - 0.198, lipB, 0.68, lipA + 0.198, lipB, 0.68, 0.008, P.Brass, DECOR)
		Fit.sleeve(tray, room, a, b, yaw, 0.66, if i % 2 == 0 then Fit.ink else P.CognacLeather)
	end
end

function Fit.sleeve(parent: Instance, room: string, u: number, v: number, yaw: number, base: number, colour: N.Finish)
	local x, y = F.offset(u, v, yaw, 0, 0.016)
	local jacket = N.boxAt(parent, "Sleeve", u, v, base + 0.18, 0.36, 0.032, 0.36, yaw, colour, DECOR)
	local a, b = F.offset(u, v, yaw, 0, 0.026)
	local disc = N.tube(parent, "DiscPrint", x, y, base + 0.18, a, b, base + 0.18, 0.138, P.Lacquer, DECOR)
	x, y = F.offset(u, v, yaw, 0, 0.031)
	local label = N.tube(parent, "Label", a, b, base + 0.18, x, y, base + 0.18, 0.057, P.Oak, DECOR)
	R.device(label, jacket, R.Device.Sleeve, room)
	R.prop(jacket, { disc, label })
end

-- A bank of separate pull-outs with usable interiors. The drawer and its
-- contents are one moving model, the bronze finger pull stays on the model.
export type Stock = (Model, number, number, number, number) -> ()
function Fit.drawers(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	top: number,
	count: number,
	stock: Stock
)
	local m = N.model(parent, "Sideboard")
	local toe = 0.12
	local pitch = w / count
	local function board(
		p: Instance,
		name: string,
		x: number,
		y: number,
		width: number,
		depth: number,
		low: number,
		high: number,
		finish: N.Finish
	)
		local a, b = F.offset(u, v, yaw, x, y)
		return N.boxAt(p, name, a, b, (low + high) / 2, width, depth, high - low, yaw, finish, DECOR)
	end
	N.boxAt(m, "Plinth", u, v, toe / 2, w - 0.09, d - 0.09, toe, yaw, P.Fin)
	Form.rounded(m, "Counter", u, v, w, d, top - BOARD, top, yaw, 0.035, P.Walnut)
	Form.rim(m, "EdgeInlay", u, v, w - 0.026, d - 0.026, top, top + 0.003, yaw, 0.028, 0.008, P.Brass, DECOR)
	local rear = N.cf(u, v, (toe + top - BOARD) / 2, yaw) * CFrame.new(0, 0, (d / 2 + 0.002) / M)
	Fit.bezel(m, "BackBead", rear, w - 0.117, top - toe - BOARD - 0.098, 0.006, 0.045, 0.009, P.Oak)
	board(m, "Lining", 0, (BOARD - d) / 2, w, BOARD, toe, top - BOARD, P.Bark)
	for i = 0, count do
		local x = if i == 0 then (BOARD - w) / 2 elseif i == count then (w - BOARD) / 2 else i * pitch - w / 2
		board(m, "Divider", x, BOARD / 2, BOARD, d - BOARD, toe, top - BOARD, P.Walnut)
	end
	local front = d / 2
	local travel = N.cf(u, v, 0, yaw).LookVector * ((d - 4 * BOARD) / M)
	for i = 1, count do
		local x = (i - (count + 1) / 2) * pitch
		local width = pitch - 2 * BOARD - JOINT
		local drawer = N.model(m, "Pullout")
		local h = toe + BOARD + JOINT
		board(drawer, "Bottom", x, 0, width, d - 2 * BOARD, h - BOARD, h, P.Fin)
		local faceH = top - BOARD - toe - 2 * JOINT
		local panel = N.cf(u, v, toe + JOINT + faceH / 2, yaw) * CFrame.new(x / M, 0, (BOARD / 2 - front) / M)
		Fit.face(drawer, "Face", panel, width, faceH, BOARD, 0.022, P.Walnut)
		Fit.bezel(
			drawer,
			"RaisedBead",
			panel * CFrame.new(0, 0, -(BOARD / 2 + 0.003) / M),
			width - 0.072,
			faceH - 0.084,
			0.007,
			0.028,
			0.01,
			P.Oak
		)
		for _, side in BOTH do
			board(drawer, "Runner", x + side * (width - BOARD) / 2, 0, BOARD, d - 2 * BOARD, h, h + 0.12, P.Fin)
		end
		board(drawer, "Back", x, 1.5 * BOARD - front, width - 2 * BOARD, BOARD, h, h + 0.12, P.Bark)
		local grip = N.cf(u, v, top - 0.145, yaw) * CFrame.new(x / M, 0, -(front + 0.039) / M)
		local handle = Fit.face(drawer, "Grip", grip, width * 0.4, 0.05, 0.022, 0.022, P.Brass)
		for _, side in BOTH do
			board(
				drawer,
				"Return",
				x + side * (width * 0.2 - 0.028),
				front + 0.014,
				0.031,
				0.028,
				top - 0.16,
				top - 0.13,
				P.Brass
			)
		end
		local a, b = F.offset(u, v, yaw, x, 0)
		stock(drawer, a, b, h, i)
		R.slide(handle, drawer, R.Slide.Drawer, travel)
	end
end

function Fit.folios(drawer: Model, u: number, v: number, h: number, index: number)
	local cover = if index % 2 == 1 then P.CognacLeather else P.OatmealLinen
	local top = D.book(drawer, u, v, 0, h, cover)
	D.book(drawer, u, v, 0, top, P.Lacquer)
end

return table.freeze(Fit)
