--!strict
-- Southern furniture fittings. Footprints are in upper GUST metres. +V is
-- the user side of cabinets and the direction an occupant faces at yaw 0.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local East = require("./Residence93EastDetails")
local D = require("./ResidenceSocialDecor")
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
		N.boxAt(m, "SilkCushion", a, b, SEAT_TOP + 0.19, 0.37, 0.14, 0.4, yaw + side * 8, slip, DECOR)
		a, b = F.offset(u, v, yaw, x, y + 0.138)
		N.boxAt(m, "WovenBand", a, b, SEAT_TOP + 0.19, 0.052, 0.024, 0.4, yaw + side * 8, P.Walnut, DECOR)
	end
end

-- Wrapped upholstery. The outermost arc is held to the drawing radius.
-- Each cushion faces the centre, with a continuous back on the outer arc.
export type Arc = { u: number, v: number, r: number, depth: number, start: number, span: number, count: number }
function Fit.crescent(parent: Instance, arc: Arc, finish: N.Finish)
	local model = N.model(parent, "Crescent")
	local step = arc.span / arc.count
	local back = Kit.Detail.SOFA_BACK_T * M
	local half = math.rad(step / 2)
	local outer = arc.r * math.cos(half)
	local inner = outer - arc.depth
	local seats: { BasePart } = {}
	for i = 1, arc.count do
		local yaw = arc.start + (i - 0.5) * step + 90
		local function radial(
			label: string,
			r: number,
			depth: number,
			z: number,
			h: number,
			stock: N.Finish,
			opts: N.Options?
		)
			local u, v = F.offset(arc.u, arc.v, yaw, 0, -r)
			local width = (2 * r - depth) * math.tan(half) - JOINT
			local extra = depth * math.tan(half)
			for _, side in BOTH do
				local x, y = F.offset(u, v, yaw, side * (width + extra) / 2, 0)
				local wing = Instance.new("WedgePart")
				wing.Name = "Gusset"
				wing.Size = Vector3.new(h, extra, depth) / M
				wing.CFrame = N.cf(x, y, z, yaw) * CFrame.Angles(0, 0, -side * math.pi / 2)
				Kit.finish(wing, stock, DECOR)
				wing.Parent = model
			end
			return N.boxAt(model, label, u, v, z, width, depth, h, yaw, stock, opts)
		end
		local centre = (outer + inner - back) / 2
		local top = SEAT_TOP
		radial("RecessedToe", centre, arc.depth - back - 0.1, 0.065, 0.13, P.Fin, nil)
		radial("Pad", centre, arc.depth - back, 0.13 + (top - 0.16) / 2, top - 0.16, finish, DECOR)
		local seat = radial("Place", centre, arc.depth - back, top - 0.015, 0.03, finish, SEAT)
		table.insert(seats, seat)
		radial("Spine", outer - back / 2, back, 0.46, 0.92, P.Walnut, nil)
		radial("Lumbar", outer - back - 0.04, 0.08, 0.645, 0.57, finish, DECOR)
		radial("Crown", outer - back / 2, back + 0.03, 0.94, 0.04, P.Brass, DECOR)
		if i % 2 == 1 then
			local x, y = F.offset(arc.u, arc.v, yaw, 0.21, -outer + back + 0.168)
			N.boxAt(model, "Silk", x, y, top + 0.195, 0.38, 0.16, 0.39, yaw, P.OatmealLinen, DECOR)
		end
	end
	-- Increasing polar angle runs left to right for an inward-facing user.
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
	N.boxAt(m, "Duct", u, v, h - 0.045, 0.55, 1.02, 0.09, 0, P.Hood, DECOR)
	for i = -4, 4 do
		N.boxAt(m, "Baffle", u, v + i * 0.106, h - 0.099, 0.53, 0.026, 0.018, 0, P.Fin, DECOR)
	end
end

function Fit.bins(parent: Instance, room: string, u: number, v: number, yaw: number, w: number, d: number, n: number)
	local m = N.model(parent, "RecordIsland")
	local t = East.at(m, u, v, yaw)
	t.panel("Inset", 0, 0, w - 0.14, d - 0.14, 0, 0.13, P.Fin)
	t.panel("Carcass", 0, 0, w, d, 0.13, 0.66, P.Walnut)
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
	N.boxAt(m, "Counter", u, v, top - BOARD / 2, w, d, BOARD, yaw, P.Walnut)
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
		board(drawer, "Face", x, front - BOARD / 2, width, BOARD, toe + JOINT, top - BOARD - JOINT, P.Walnut)
		for _, side in BOTH do
			board(drawer, "Runner", x + side * (width - BOARD) / 2, 0, BOARD, d - 2 * BOARD, h, h + 0.12, P.Fin)
		end
		board(drawer, "Back", x, 1.5 * BOARD - front, width - 2 * BOARD, BOARD, h, h + 0.12, P.Bark)
		local handle = board(drawer, "Grip", x, front + 0.025, width * 0.4, 0.05, top - 0.17, top - 0.12, P.Brass)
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
