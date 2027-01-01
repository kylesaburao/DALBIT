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

function C.bottle(t: A.Frame, x: number, y: number, h: number, finish: N.Finish)
	t.round("Bottle", x, y, h, h + 0.21, 0.056, finish)
	t.round("Label", x, y, h + 0.058, h + 0.147, 0.058, P.Ceramic)
	t.round("Shoulder", x, y, h + 0.21, h + 0.238, 0.042, finish)
	t.round("Neck", x, y, h + 0.238, h + 0.31, 0.021, finish)
	t.round("Cork", x, y, h + 0.31, h + 0.327, 0.023, P.Fin)
end

local function goblet(t: A.Frame, x: number, y: number, h: number, served: boolean): BasePart
	local foot = t.round("Foot", x, y, h, h + 0.012, 0.049, P.Glass)
	local stem = t.round("Stem", x, y, h + 0.012, h + 0.098, 0.009, P.Crystal)
	local a, b = t.point(x, y)
	local body = Form.bowl(t.model, "Goblet", a, b, 0.116, 0.116, h + 0.098, h + 0.206, t.yaw, 0.058, 0.005, P.Crystal)
	local ring = Form.rim(t.model, "Lip", a, b, 0.116, 0.116, h + 0.206, h + 0.211, t.yaw, 0.058, 0.005, P.Crystal)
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
		t.panel("Shoulders", dx, y, 0.106, d * 0.6, h - 0.18, h - 0.11, shade, TRIM)
		t.panel("Jacket", dx, y, 0.125, d * 0.58, h - 1 - i % 3 * 0.12, h - 0.18, shade, TRIM)
		t.panel("Cuff", dx, y + d * 0.29, 0.072, 0.015, h - 0.86, h - 0.27, shade, TRIM)
	end
end

local function stockRow(t: A.Frame, x: number, w: number, d: number, z: number, kind: Stock, index: number)
	if kind == Stock.Towels or kind == Stock.Paper then
		for j = 1, 3 do
			local h = z + (j - 1) * 0.083
			t.panel(kind, x, 0, w * 0.81, d * 0.52, h, h + 0.083, if j == 2 then P.OatmealLinen else P.Ceramic, TRIM)
			t.panel("Edge", x, d * 0.26 + 0.006, w * 0.8, 0.012, h + 0.016, h + 0.035, P.Fin, TRIM)
		end
	elseif kind == Stock.Tea then
		for _, side in A.sides do
			local dx = x + side * w * 0.22
			t.round("TeaTin", dx, 0, z, z + 0.16, 0.088, P.Celadon)
			t.round("Lid", dx, 0, z + 0.16, z + 0.18, 0.089, P.Walnut)
		end
	elseif kind == Stock.China then
		for j = 1, 4 do
			t.round(
				"Bowl",
				x,
				0,
				z + (j - 1) * 0.049,
				z + j * 0.049,
				0.167,
				if j % 2 == 0 then P.Celadon else P.Ceramic
			)
		end
	elseif kind == Stock.Supply then
		t.panel("Caddy", x, 0, w * 0.79, d * 0.6, z, z + 0.235, P.Oak, TRIM)
		t.panel("Inset", x, d * 0.3 + 0.006, w * 0.28, 0.012, z + 0.14, z + 0.18, P.Fin, TRIM)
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
				t.round("Fill", dx, 0, z, z + h, 0.065, if i % 2 == 0 then P.Greens else P.Oak)
				t.round("Jar", dx, 0, z, z + h, 0.068, P.Glass)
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
	return t.panel(name, x, d / 2 - 0.058, w / 2 - 0.01, 0.03, B, h - B, P.SmokedBronze, TRIM)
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
	face.panel("Panel", 0, -0.015, leaf, 0.03, B, h - B, if glass then P.Glass else P.Oak, TRIM)
	for _, s in A.sides do
		face.panel("Stile", s * (leaf - B) / 2, 0.005, B, 0.01, B, h - B, P.Fin, TRIM)
	end
	local button = face.panel("RecessedPull", B - leaf / 2, 0.025, B, 0.03, grip - 0.076, grip + 0.076, P.Brass, TRIM)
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
	t.panel("Back", 0, (B - d) / 2, w, B, 0, h - B, P.Walnut)
	t.panel("Counter", 0, 0, w, d, h - B, h, if h <= 1 then P.Stone else P.Walnut)
	for i = 0, bays do
		t.panel("Stile", (i - bays / 2) * bay, (front + back) / 2, B, front - back, 0, h - B, P.Walnut)
	end
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		local clear = bay - B
		for j = 0, rows - 1 do
			local y = j * rise
			t.panel("Shelf", x, (front + back) / 2, clear, front - back, y, y + B, P.Oak)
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
	local face = t.panel("Front", 0, y - B / 2, w, B, z, z + h, P.Walnut, TRIM)
	t.panel("Tray", 0, -B / 2, w, d - B, z, z + B, P.Oak, TRIM)
	for _, s in A.sides do
		t.panel("Side", s * (w - B) / 2, -B / 2, B, d - B, z + B, z + h - B / 2, P.Oak, TRIM)
	end
	t.panel("Back", 0, B / 2 - y, w - 2 * B, B, z + B, z + h - B / 2, P.Oak, TRIM)
	local load = if stock == Stock.Paper then P.Ceramic else P.OatmealLinen
	t.panel(stock, 0, 0, w - 3 * B, d - 3 * B, z + B, z + h - B, load, TRIM)
	local grip = t.panel("Pull", 0, y + B / 2, w / 3, B, z + h * 0.57, z + h * 0.7, P.Brass, TRIM)
	R.slide(grip, m, R.Slide.Drawer, face.CFrame.LookVector * (d * 0.72 / N.MetresPerStud))
end
-- Centred on the appliance body. The datum allows a matching stacked pair.
local machine = table.freeze({ w = 0.86, d = 0.78, h = 0.94 })
C.machine = machine
function C.appliance(parent: Instance, room: string, u: number, v: number, yaw: number, z: number, dryer: boolean)
	local m = N.model(parent, if dryer then "Dryer" else "Washer")
	local t = A.at(m, u, v, yaw)
	local face = machine.d / 2
	t.panel("Housing", 0, 0, machine.w, machine.d, z, z + machine.h, P.Stainless)
	local function disc(name: string, x: number, h: number, y: number, d: number, r: number, finish: N.Finish)
		local a, b = t.point(x, face + y)
		local c, e = t.point(x, face + y + d)
		return N.tube(m, name, a, b, z + h, c, e, z + h, r, finish, TRIM)
	end
	disc("Bezel", 0, 0.42, 0, 0.035, 0.315, P.Grate)
	disc("Seal", 0, 0.42, 0.035, 0.015, 0.292, P.Stainless)
	local drum = disc("Drum", 0, 0.42, 0.05, 0.018, 0.265, P.EclipseGlass)
	t.panel("Fascia", 0, face + 0.012, 0.8, 0.024, z + 0.76, z + 0.9, P.Hood, TRIM)
	t.panel("Readout", -0.14, face + 0.03, 0.28, 0.012, z + 0.812, z + 0.848, if dryer then P.Glow else P.Celadon, TRIM)
	local knob = disc("Cycle", 0.273, 0.83, 0.024, 0.044, 0.056, P.Brass)
	R.device(knob, drum, R.Device.Laundry, room)
end
return table.freeze(C)
