--!strict
-- Repeated fittings for the furnished east and north drawings. All positions
-- and edge heights in upper GUST metres. Local +V faces the occupant.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local D = require("./ResidenceSocialDecor").fitted
local Form = require("./Residence93Form")
local R = require("./Residence93")
local P, K, S = N.P, N.Kit, N.MetresPerStud
local Fit = require("./Residence93SuitesFit")
local TRIM, SIDES = Fit.decor, Fit.sides
local BOARD = K.Detail.BOARD_T * S
local TOP = K.Plan.LOUNGE_TABLE_H * S
local A = { trim = TRIM, sides = SIDES, board = BOARD, low = TOP, dining = K.Plan.TABLE_TOP_Z * S }

-- Keep the casework, contents, handles and travel vectors on the same axes.
function A.at(parent: Instance, u: number, v: number, yaw: number)
	local f = Fit.at(parent, u, v, yaw)
	return { point = f.point, panel = f.panel, round = f.post, model = parent, yaw = yaw }
end
export type Frame = typeof(A.at(Instance.new("Model"), 0, 0, 0))

-- Keep the centred support and its curved corners in one finished slab.
function A.rounded(t: Frame, w: number, d: number, lo: number, hi: number, r: number, finish: N.Finish): BasePart
	local u, v = t.point(0, 0)
	return Form.rounded(t.model, "Centre", u, v, w, d, lo, hi, t.yaw, r, finish)
end

-- The furniture constructor emits pads from the sitter's left to right.
-- Pair neighbouring pads. End seats of odd groups also work individually.
local function seating(m: Model, pose: R.Pose)
	local spots: { Seat } = {}
	for _, p in m:GetChildren() do
		if p:IsA("Seat") then
			table.insert(spots, p)
		end
	end
	for i = 1, #spots, 2 do
		if i == #spots then
			R.seat(spots[i], pose)
		else
			R.pair(spots[i], spots[i + 1], pose)
		end
	end
end

-- In plan the mould lies on its bed. Stand it on edge for curved
-- elevations while keeping depth and the installed face register.
function A.edge(
	t: Frame,
	name: string,
	radius: number,
	x: number,
	y: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	local a, b = t.point(x, y)
	return Form.rounded(t.model, name, a, b, w, d, lo, hi, t.yaw, math.min(radius, w / 2, d / 2), finish, opts)
end
function A.face(
	t: Frame,
	name: string,
	radius: number,
	x: number,
	y: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	finish: N.Finish,
	opts: N.Options?
): BasePart
	local a, b = t.point(x, y)
	local cf = N.cf(a, b, (lo + hi) / 2, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0)
	return Form.place(t.model, name, cf, w, hi - lo, d, math.min(radius, w / 2, (hi - lo) / 2), finish, opts)
end

function A.sofa(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	n: number,
	cloth: N.Finish
): Model
	local m = D.sofa(parent, u, v, yaw, w, d, n, cloth)
	seating(m, R.Pose.Sit)
	local t = A.at(m, u, v, yaw)
	local h = K.Detail.SOFA_ARM_H * S
	local arm = F.sofaArm(w, n)
	local back = K.Detail.LOUNGE_BACK_H * S
	for _, sign in SIDES do
		local x = sign * (w - arm) / 2
		local a, b = t.point(x, (d - arm) / 2)
		local c, e = t.point(x, (arm - d) / 2)
		N.tube(m, "RolledArm", a, b, h, c, e, h, arm / 2, cloth, TRIM)
		for _, side in SIDES do
			t.round("EndRoll", x, side * (d - arm) / 2, h - arm / 2, h + arm / 2, arm / 2, cloth).Shape =
				Enum.PartType.Ball
		end
	end
	local pitch = (w - 2 * arm) / n
	local seam = K.Detail.SEAM_W * S
	for i = 1, n do
		local x = (i - (n + 1) / 2) * pitch
		A.face(t, "FlutedBack", 0.1, x, -(d + BOARD) / 2, pitch - seam, BOARD, 0.21, back - BOARD, cloth, TRIM)
		A.face(
			t,
			"Channel",
			0.014,
			x,
			-d / 2 - BOARD - seam / 2,
			2 * seam,
			seam,
			0.25,
			back - 2 * BOARD,
			P.Walnut,
			TRIM
		)
	end
	return m
end

function A.chair(parent: Instance, u: number, v: number, yaw: number, w: number, d: number, cloth: N.Finish): Model
	local m = F.chair(parent, u, v, yaw, w, d, cloth)
	seating(m, R.Pose.Sit)
	local t = A.at(m, u, v, yaw)
	local top = (K.Plan.SEAT_Z + K.Detail.STOOL_BACK_H) * S
	local post = K.Detail.BACK_T * S
	for _, sign in SIDES do
		local a, b = t.point(sign * (w / 2 - post / 2), (post - d) / 2)
		local c, e = t.point(sign * (w / 2 - post / 2), d / 5)
		N.tube(m, "Wing", a, b, top - BOARD, c, e, top - 5 * BOARD, post / 2, cloth, TRIM)
		t.round("Ferrule", sign * (w / 2 - post / 2), d / 5, K.Plan.SEAT_Z * S, top - 5 * BOARD, BOARD / 2, P.Brass)
	end
	return m
end

function A.bench(parent: Instance, u: number, v: number, yaw: number, w: number, d: number, n: number, cloth: N.Finish)
	seating(F.bench(parent, u, v, yaw, w, d, n, cloth), R.Pose.Sit)
end

function A.stool(parent: Instance, u: number, v: number, yaw: number, w: number, d: number)
	seating(F.stool(parent, u, v, yaw, w, d, K.Plan.BAR_SEAT_Z * S, P.CognacLeather), R.Pose.Sit)
end

function A.lamp(parent: Instance, room: string, u: number, v: number, base: number, height: number)
	for _, p in F.lamp(parent, u, v, 0, height, base):GetDescendants() do
		if p:IsA("Light") then
			R.light(p, room)
		end
	end
end

function A.rug(parent: Instance, u: number, v: number, w: number, d: number)
	D.rug(parent, u, v, 0, w, d, P.OatmealLinen, P.CharcoalWool)
end

function A.table(parent: Instance, u: number, v: number, yaw: number, w: number, d: number): Frame
	local m = N.model(parent, "LacquerTable")
	local t = A.at(m, u, v, yaw)
	local base = TOP - BOARD
	A.edge(t, "Foot", 0.15, 0, 0, w * 0.58, d * 0.52, 0, BOARD, P.Fin)
	A.edge(t, "Plinth", 0.13, 0, 0, w * 0.45, d * 0.46, BOARD, base - BOARD, P.Walnut)
	A.edge(
		t,
		"Ribbon",
		math.min(w, d) / 6 - BOARD,
		0,
		0,
		w - 2 * BOARD,
		d - 2 * BOARD,
		base - BOARD,
		base,
		P.Brass,
		TRIM
	)
	A.rounded(t, w, d, base, TOP, math.min(w, d) / 6, P.Walnut)
	return t
end

function A.books(parent: Instance, u: number, v: number, yaw: number, w: number, d: number)
	local t = A.table(parent, u, v, yaw, w, d)
	local a, b = t.point(-w / 5, 0)
	local h = D.book(t.model, a, b, yaw, TOP, P.Lacquer)
	D.book(t.model, a, b, yaw + 6, h, P.CognacLeather)
	a, b = t.point(w * 0.31, 0)
	D.tumbler(t.model, a, b, TOP)
end

-- The cup is also the grip for served coffee. Keep the foot, rolled lip
-- and pierced handle as siblings for the handheld copy.
function A.cup(t: Frame, x: number, y: number, z: number, r: number, h: number, finish: N.Finish): BasePart
	local a, b = t.point(x, y)
	local wall = math.min(0.006, r * 0.12, h * 0.1)
	local foot = Form.rim(t.model, "Foot", a, b, r * 1.38, r * 1.38, z, z + wall, 0, r * 0.69, wall, finish)
	local cup = Form.bowl(t.model, "Cup", a, b, r * 2, r * 2, z + wall, z + h - wall, 0, r, wall, finish)
	local lip = Form.rim(t.model, "Lip", a, b, r * 2, r * 2, z + h - wall, z + h, 0, r, wall, P.Brass)
	local c, e = t.point(x + 1.29 * r, y)
	local profile = N.cf(c, e, z + 0.52 * h, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0)
	local handle = Form.rimAt(
		t.model,
		"Handle",
		profile,
		r * 0.58 + wall,
		h * 0.62,
		wall * 2.2,
		math.min(r * 0.285, h * 0.3),
		wall * 1.4,
		finish
	)
	R.prop(cup, { foot, lip, handle })
	return cup
end

-- Returns the recessed dish. Rest food in its well, inside the gold lip.
function A.plate(t: Frame, x: number, y: number, z: number, r: number, h: number, finish: N.Finish): BasePart
	local a, b = t.point(x, y)
	local wall = math.min(h / 4, r / 10)
	Form.rim(t.model, "PlateFoot", a, b, 1.29 * r, 1.29 * r, z, z + wall, t.yaw, 0.645 * r, wall, finish)
	local body = Form.bowl(t.model, "Dish", a, b, r * 2, r * 2, z + wall, z + h - wall, t.yaw, r, wall, finish)
	Form.rim(t.model, "GiltEdge", a, b, r * 2, r * 2, z + h - wall, z + h, t.yaw, r, wall, P.Brass)
	return body
end

function A.tea(t: Frame, x: number, y: number, z: number)
	local m = t.model
	local a, b = t.point(x, y)
	Form.bowl(m, "TeaTray", a, b, 0.654, 0.654, z, z + 0.024, t.yaw, 0.327, 0.012, P.Lacquer)
	Form.rim(m, "Lip", a, b, 0.654, 0.654, z + 0.024, z + 0.029, t.yaw, 0.327, 0.012, P.Brass)
	local base = z + 0.012
	t.round("FootRing", x, y + 0.064, base, base + 0.024, 0.078, P.Celadon)
	t.round("Pot", x, y + 0.064, base + 0.003, base + 0.203, 0.1, P.Celadon).Shape = Enum.PartType.Ball
	t.round("Lid", x, y + 0.064, base + 0.175, base + 0.204, 0.078, P.Ceramic)
	t.round("Knob", x, y + 0.064, base + 0.204, base + 0.233, 0.024, P.Walnut)
	a, b = t.point(x - 0.128, y + 0.064)
	Form.rimAt(
		m,
		"PotHandle",
		N.cf(a, b, base + 0.112, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0),
		0.127,
		0.158,
		0.029,
		0.061,
		0.021,
		P.Walnut
	)
	a, b = t.point(x + 0.064, y + 0.064)
	local c, e = t.point(x + 0.171, y + 0.064)
	N.tube(m, "Spout", a, b, base + 0.106, c, e, base + 0.156, 0.024, P.Celadon, TRIM)
	Form.rim(m, "Mouth", c, e, 0.048, 0.048, base + 0.156, base + 0.193, t.yaw, 0.024, 0.007, P.Celadon)
	for _, s in SIDES do
		local dx, dy = x + s * 0.131, y - 0.133
		A.plate(t, dx, dy, base, 0.095, 0.018, P.Walnut)
		A.cup(t, dx, dy, base + 0.009, 0.057, 0.082, P.Ceramic)
		t.round("Tea", dx, dy, base + 0.022, base + 0.073, 0.05, P.BrownGlass)
	end
end

function A.drum(parent: Instance, u: number, v: number, r: number): Frame
	local m = N.model(parent, "Drum")
	N.cylinder(m, "Foot", u, v, 0, BOARD, r * 0.85, P.BlackStone)
	N.cylinder(m, "Stem", u, v, BOARD, TOP - BOARD * 2, r * 0.55, P.Oak)
	local lip = r - BOARD / 2
	Form.rim(m, "Ring", u, v, lip * 2, lip * 2, TOP - BOARD * 2, TOP - BOARD, 0, lip, r * 0.54, P.Brass)
	for i = 0, 5 do
		local a, b = F.offset(u, v, i * 60, r * 0.57, 0)
		local c, e = F.offset(u, v, i * 60, r * 0.76, 0)
		N.tube(m, "Brace", a, b, TOP - BOARD * 2, c, e, BOARD, BOARD * 0.47, P.Walnut, TRIM)
	end
	N.cylinder(m, "Top", u, v, TOP - BOARD, TOP, r, P.Lacquer)
	return A.at(m, u, v, 0)
end

function A.panel(parent: Instance, u: number, v: number, yaw: number, room: string, central: boolean?)
	local t = A.at(N.model(parent, "ScenePanel"), u, v, yaw)
	local width = if central then 0.39 else 0.28
	A.face(t, "Plate", 0.028, 0, 0, width, 0.028, 1.02, 1.18, P.Fin, TRIM)
	local keys: { R.Control } = { R.Control.Scene, R.Control.Brightness }
	if central then
		table.insert(keys, R.Control.Central)
	end
	for i = 1, #keys do
		local x = 0.11 * (i - (#keys + 1) / 2)
		local button = A.face(t, "Switch", 0.02, x, 0.021, 0.092, 0.014, 1.055, 1.145, P.Lacquer, TRIM)
		A.face(t, "Indicator", 0.004, x, 0.032, 0.018 * i, 0.008, 1.078, 1.086, P.Glow, TRIM)
		R.control(button, keys[i], room)
	end
	A.face(t, "Outlet", 0.025, 0, 0, width, 0.027, 0.23, 0.34, P.Fin, TRIM)
	for _, s in SIDES do
		A.face(t, "Socket", 0.032, s * 0.058, 0.016, 0.064, 0.01, 0.253, 0.317, P.Hood, TRIM)
		for _, pin in SIDES do
			A.face(t, "Contact", 0.005, s * 0.058 + pin * 0.013, 0.023, 0.01, 0.004, 0.28, 0.29, P.Fin, TRIM)
		end
	end
end
return table.freeze(A)
