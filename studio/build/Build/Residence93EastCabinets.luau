--!strict
-- Fitted double bays at ground level. A sliding leaf stacks over the
-- fixed light within each bay. Depth includes the tracks, pull projects
-- 40 mm. Seat under-drawers pull forward as a single tray and its load.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local Form = require("./Residence93Form")
local A = require("./Residence93EastDetails")
local R = require("./Residence93")
local P, B, TRIM = N.P, A.board, A.trim
local Stock = table.freeze({
	Towels = "Towels",
	Coats = "Coats",
	Tea = "Tea",
	Supply = "Supply",
	Wine = "Wine",
	China = "China",
	Glass = "Glass",
	Spices = "Spices",
	Paper = "Paper",
	Chilled = "Chilled",
})
export type Stock = string
local C = { Stock = Stock }

-- Glass panes suppress translucent parts behind them. Use the same
-- opaque casts as the glass-sided bar, retaining each bottle's tint.
local finishes = N.Kit.Finish
function C.bottle(t: A.Frame, x: number, y: number, h: number, finish: N.Finish)
	local glaze = if finish == P.SojuGlass
		then finishes.BarSoju
		elseif finish == P.BrownGlass then finishes.BarBrown
		else finishes.BarIce
	t.round("Bottle", x, y, h, h + 0.19, 0.056, glaze)
	local a, b = t.point(x, y)
	Form.rim(t.model, "Label", a, b, 0.116, 0.116, h + 0.058, h + 0.147, t.yaw, 0.058, 0.003, P.Ceramic)
	t.round("Shoulder", x, y, h + 0.134, h + 0.246, 0.056, glaze).Shape = Enum.PartType.Ball
	t.round("Neck", x, y, h + 0.241, h + 0.31, 0.021, glaze)
	t.round("Cork", x, y, h + 0.31, h + 0.327, 0.023, P.Fin)
end

local function goblet(t: A.Frame, x: number, y: number, h: number, served: boolean): BasePart
	-- The glass served on an open counter remains clear.
	local stock = if served then P.Crystal else finishes.BarIce
	local foot = t.round("Foot", x, y, h, h + 0.012, 0.049, if served then P.Glass else stock)
	local stem = t.round("Stem", x, y, h + 0.012, h + 0.098, 0.009, stock)
	local a, b = t.point(x, y)
	local body = Form.bowl(t.model, "Goblet", a, b, 0.116, 0.116, h + 0.098, h + 0.206, t.yaw, 0.058, 0.005, stock)
	local ring = Form.rim(t.model, "Lip", a, b, 0.116, 0.116, h + 0.206, h + 0.211, t.yaw, 0.058, 0.005, stock)
	if served then
		R.prop(body, { foot, stem, ring })
	end
	return body
end

function C.glass(t: A.Frame, x: number, y: number, h: number): BasePart
	return goblet(t, x, y, h, true)
end

local function jackets(t: A.Frame, x: number, w: number, d: number, h: number)
	local y = -0.03
	local a, b = t.point(x - w / 2, y)
	local c, e = t.point(x + w / 2, y)
	N.tube(t.model, "Rail", a, b, h, c, e, h, 0.018, P.Brass, TRIM)
	local n = math.floor(w / 0.17)
	for i = 1, n do
		local dx = x + w * ((i - 0.5) / n - 0.5)
		local shade = if i % 3 == 0 then P.CharcoalWool elseif i % 2 == 0 then P.OatmealLinen else P.TealVelvet
		t.round("Hanger", dx, y, h - 0.11, h, 0.013, P.Brass)
		A.edge(t, "Shoulders", 0.05, dx, y, 0.106, d * 0.6, h - 0.18, h - 0.11, shade, TRIM)
		A.edge(t, "Jacket", 0.055, dx, y, 0.125, d * 0.58, h - 1 - i % 3 * 0.12, h - 0.18, shade, TRIM)
		A.face(t, "Cuff", 0.033, dx, y + d * 0.29, 0.072, 0.015, h - 0.86, h - 0.27, shade, TRIM)
	end
end

local function stockRow(t: A.Frame, x: number, w: number, d: number, z: number, kind: Stock, index: number)
	if kind == Stock.Towels or kind == Stock.Paper then
		for j = 1, 3 do
			local h = z + (j - 1) * 0.083
			A.edge(
				t,
				kind,
				0.04,
				x,
				0,
				w * 0.81,
				d * 0.52,
				h,
				h + 0.083,
				if j == 2 then P.OatmealLinen else P.Ceramic,
				TRIM
			)
			A.face(t, "Edge", 0.009, x, d * 0.26 + 0.006, w * 0.8, 0.012, h + 0.016, h + 0.035, P.Fin, TRIM)
		end
	elseif kind == Stock.Tea then
		for _, side in A.sides do
			local dx = x + side * w * 0.22
			t.round("TeaTin", dx, 0, z, z + 0.16, 0.088, P.Celadon)
			t.round("Lid", dx, 0, z + 0.16, z + 0.18, 0.089, P.Walnut)
			t.round("Finial", dx, 0, z + 0.18, z + 0.202, 0.022, P.Brass)
		end
	elseif kind == Stock.China then
		for j = 1, 4 do
			local a, b = t.point(x, 0)
			local r = math.min(w * 0.43, d * 0.31, 0.167) - 0.007 * (j - 1)
			local bottom = z + (j - 1) * 0.041
			Form.bowl(
				t.model,
				"Bowl",
				a,
				b,
				2 * r,
				2 * r,
				bottom,
				bottom + 0.049,
				t.yaw,
				r,
				0.008,
				if j % 2 == 0 then P.Celadon else P.Ceramic
			)
		end
	elseif kind == Stock.Supply then
		local a, b = t.point(x, 0)
		Form.bowl(t.model, "Caddy", a, b, w * 0.79, d * 0.6, z, z + 0.235, t.yaw, 0.045, 0.016, P.Oak)
		A.edge(t, "Liner", 0.041, x, 0, w * 0.79 - 0.034, d * 0.6 - 0.034, z + 0.016, z + 0.213, P.CharcoalWool, TRIM)
		A.face(t, "Inset", 0.02, x, d * 0.3 + 0.006, w * 0.28, 0.012, z + 0.14, z + 0.18, P.Fin, TRIM)
	else
		local count = math.max(1, math.floor(w / 0.18))
		for i = 1, count do
			local dx = x + w * ((i - 0.5) / count - 0.5)
			if kind == Stock.Wine then
				C.bottle(t, dx, 0, z, if (i + index) % 3 == 1 then P.SojuGlass else P.BrownGlass)
			elseif kind == Stock.Glass then
				goblet(t, dx, 0, z, false)
			else
				local h = if (i + index) % 2 == 0 then 0.195 else 0.242
				t.round("Fill", dx, 0, z + 0.004, z + h - 0.012, 0.065, if i % 2 == 0 then P.Greens else P.Oak)
				local a, b = t.point(dx, 0)
				local body = if i % 2 == 0 then finishes.BarSoju else finishes.BarBrown
				Form.bowl(t.model, "Jar", a, b, 0.136, 0.136, z, z + h, t.yaw, 0.068, 0.003, body)
				t.round(
					"Lid",
					dx,
					0,
					z + h,
					z + h + 0.024,
					0.069,
					if kind == Stock.Chilled then P.Stainless else P.Walnut
				)
			end
		end
	end
end

local function fixedLight(t: A.Frame, name: string, x: number, w: number, d: number, h: number): BasePart
	return A.face(t, name, 0.019, x, d / 2 - 0.058, w / 2 - 0.01, 0.03, B, h - B, P.SmokedBronze, TRIM)
end

-- Close the first half-bay against the blind return with a second fixed light.
function C.cornerPane(t: A.Frame, width: number, d: number, h: number): BasePart
	local bays, _, bay = F.shelfLayout(width, h)
	local clear = bay - B
	local first = (1 - bays) * bay / 2
	return fixedLight(t, "CornerGlass", first - clear / 4, clear, d, h)
end

local function doors(t: A.Frame, x: number, w: number, d: number, h: number, kind: Stock, fixed: boolean?)
	fixedLight(t, "FixedLight", x + w / 4, w, d, h)
	if fixed then
		return
	end
	local isCoats = kind == Stock.Coats
	local glass = kind == Stock.Wine or kind == Stock.Glass or kind == Stock.Chilled or kind == Stock.China
	local leaf = w / 2 - 0.01
	local front = d / 2
	local grip = math.min(h * 0.65, 1.18)
	local m = N.model(t.model, "SlidingFront")
	local a, b = t.point(x - w / 4, front)
	local face = A.at(m, a, b, t.yaw)
	A.face(face, "Panel", 0.019, 0, -0.015, leaf, 0.03, B, h - B, if glass then P.Glass else P.Oak, TRIM)
	for _, s in A.sides do
		A.edge(face, "Stile", 0.018, s * (leaf - B) / 2, 0.005, B, 0.01, B, h - B, P.Fin, TRIM)
	end
	local p, q = face.point(B - leaf / 2, 0.025)
	local profile = N.cf(p, q, grip, t.yaw) * CFrame.Angles(math.pi / 2, 0, 0)
	local button = Form.rimAt(m, "RecessedPull", profile, B, 0.152, 0.03, B / 2, 0.009, P.Brass)
	R.slide(
		button,
		m,
		if isCoats then R.Slide.Wardrobe else R.Slide.Cabinet,
		button.CFrame.RightVector * (w / 2 / N.MetresPerStud)
	)
end

function C.case(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	h: number,
	stock: Stock,
	fixedFirst: boolean?
): Model
	local m = N.model(parent, stock)
	local t = A.at(m, u, v, yaw)
	local bays, rows, bay, rise = F.shelfLayout(w, h)
	if stock == Stock.Coats then
		rows = 1
	end
	local front = d / 2 - 0.09
	local back = B - d / 2
	A.edge(t, "Back", 0.012, 0, (B - d) / 2, w, B, 0, h - B, P.Walnut)
	A.edge(t, "Counter", 0.041, 0, 0, w, d, h - B, h, if h <= 1 then P.Stone else P.Walnut)
	for i = 0, bays do
		A.edge(t, "Stile", 0.018, (i - bays / 2) * bay, (front + back) / 2, B, front - back, 0, h - B, P.Walnut)
	end
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		local clear = bay - B
		for j = 0, rows - 1 do
			local y = j * rise
			A.edge(t, "Shelf", 0.025, x, (front + back) / 2, clear, front - back, y, y + B, P.Oak)
			if stock == Stock.Coats then
				jackets(t, x, clear, d, h - 0.15)
			else
				stockRow(t, x, clear, d, y + B, stock, i + j)
			end
		end
		doors(t, x, clear, d, h, stock, fixedFirst and i == 1)
	end
	if fixedFirst then
		C.cornerPane(t, w, d, h)
	end
	return m
end

function C.drawer(
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	w: number,
	d: number,
	z: number,
	h: number,
	stock: Stock
)
	local m = N.model(parent, "PullOut")
	local t = A.at(m, u, v, yaw)
	local y = d / 2
	A.face(t, "Front", 0.023, 0, y - B / 2, w, B, z, z + h, P.Walnut, TRIM)
	A.edge(t, "Tray", 0.013, 0, -B / 2, w, d - B, z, z + B, P.Oak, TRIM)
	for _, s in A.sides do
		A.edge(t, "Side", 0.016, s * (w - B) / 2, -B / 2, B, d - B, z + B, z + h - B / 2, P.Oak, TRIM)
	end
	A.edge(t, "Back", 0.012, 0, B / 2 - y, w - 2 * B, B, z + B, z + h - B / 2, P.Oak, TRIM)
	local load = if stock == Stock.Paper then P.Ceramic else P.OatmealLinen
	A.edge(t, stock, 0.037, 0, 0, w - 3 * B, d - 3 * B, z + B, z + h - B, load, TRIM)
	local grip = A.edge(t, "Pull", 0.018, 0, y + B / 2, w / 3, B, z + h * 0.57, z + h * 0.7, P.Brass, TRIM)
	R.slide(grip, m, R.Slide.Drawer, grip.CFrame.LookVector * (d * 0.72 / N.MetresPerStud))
end
-- Centred on the appliance body. The datum allows a matching stacked pair.
local machine = table.freeze({ w = 0.86, d = 0.78, h = 0.94 })
C.machine = machine
function C.appliance(parent: Instance, room: string, u: number, v: number, yaw: number, z: number, dryer: boolean)
	local m = N.model(parent, if dryer then "Dryer" else "Washer")
	local t = A.at(m, u, v, yaw)
	local face = machine.d / 2
	A.face(t, "Housing", 0.072, 0, 0, machine.w, machine.d, z, z + machine.h, P.Stainless)
	local function disc(name: string, x: number, h: number, y: number, d: number, r: number, finish: N.Finish)
		local a, b = t.point(x, face + y)
		local c, e = t.point(x, face + y + d)
		return N.tube(m, name, a, b, z + h, c, e, z + h, r, finish, TRIM)
	end
	local function gasket(name: string, y: number, d: number, r: number, width: number, finish: N.Finish)
		local a, b = t.point(0, face + y)
		Form.rimAt(
			m,
			name,
			N.cf(a, b, z + 0.42, yaw) * CFrame.Angles(math.pi / 2, 0, 0),
			2 * r,
			2 * r,
			d,
			r,
			width,
			finish
		)
	end
	disc("Basket", 0, 0.42, 0, 0.012, 0.292, P.Grate)
	gasket("Bezel", 0.0175, 0.035, 0.315, 0.023, P.Grate)
	gasket("Seal", 0.0425, 0.015, 0.292, 0.027, P.Stainless)
	for i = 1, 8 do
		local theta = math.rad(i * 45)
		disc("Perforation", math.cos(theta) * 0.213, 0.42 + math.sin(theta) * 0.213, 0.012, 0.006, 0.029, P.Fin)
	end
	local drum = disc("Drum", 0, 0.42, 0.05, 0.018, 0.265, P.EclipseGlass)
	A.face(t, "Fascia", 0.026, 0, face + 0.012, 0.8, 0.024, z + 0.76, z + 0.9, P.Hood, TRIM)
	A.face(
		t,
		"Readout",
		0.018,
		-0.14,
		face + 0.03,
		0.28,
		0.012,
		z + 0.812,
		z + 0.848,
		if dryer then P.Glow else P.Celadon,
		TRIM
	)
	local knob = disc("Cycle", 0.273, 0.83, 0.024, 0.044, 0.056, P.Brass)
	R.device(knob, drum, R.Device.Laundry, room)
end
return table.freeze(C)
