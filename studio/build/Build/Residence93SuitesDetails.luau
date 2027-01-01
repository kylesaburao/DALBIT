--!strict
-- Fitted suites. Local +V points toward the foot of a bed, viewer of a
-- picture or occupant of a desk. Keep the occupant frame of every Seat.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Decor = require("./ResidenceSocialDecor")
local Fit = require("./Residence93SuitesFit")
local R = require("./Residence93")
local Home = require("./ResidencePrivatePlan")
local Floor = require("./ResidenceFloorsPlan").top
local P, B, D, SIDES = N.P, A.board, A.trim, A.sides
local WELT = N.Kit.Detail.WELT_D * N.MetresPerStud
local HEAD = 1.47
local TASK = "CaseGlow"
local LINEN = N.Kit.Finish.Upholstery
local TOP = Home.deskHeight
local S = {}
export type Scheme = { room: string, wood: N.Finish, cloth: N.Finish, accent: N.Finish, tableInset: number? }
local NAME = table.freeze({
	plate = "Plate",
	light = "Wash",
	trim = "Edge",
	seam = "Stitch",
	moon = "Moon",
	base = "Foot",
	glass = "DressingMirror",
	side = "Return",
})

-- Borrow only the palette colour. Woven cloth stays matte and opaque.
function S.woven(tone: N.Finish): N.Finish
	return { P.OatmealLinen[1], tone[2] }
end

function S.light(panel: BasePart, room: string, side: Enum.NormalId)
	R.glow(panel, room)
	R.light(N.Kit.light(panel, TASK, side), room)
end

-- The bedside keys sit on the inner edge of each table, clear of the
-- shaded lamp. A pull-out tray uses the same runner as the fitted kitchen.
local function nightstand(parent: Instance, u: number, v: number, yaw: number, side: number, scheme: Scheme)
	local m = N.model(parent, "LampTable")
	local t = A.at(m, u, v, yaw)
	local top = 0.57
	local w = 0.64
	t.panel(NAME.base, 0, 0, w - B, w - B, Floor, 0.11, P.Fin)
	t.panel("Well", 0, 0, w, w, 0.11, 0.278, scheme.wood)
	for _, sign in SIDES do
		t.panel(NAME.side, sign * (w - B) / 2, 0, B, w, 0.278, top - B, scheme.wood)
	end
	C.drawer(m, u, v, yaw, w - 2 * B - WELT, w, 0.284, top - B - 0.29, C.Stock.Paper)
	A.rounded(t, w, w, top - B, top, 0.056, P.Stone)
	local a, b = t.point(side * 0.08, -0.062)
	A.lamp(m, scheme.room, a, b, top, 0.58)
	t.panel(NAME.plate, -side * 0.11, 0.206, 0.32, 0.116, top, top + 0.015, P.Fin, D)
	local controls: { R.Control } = { R.Control.Scene, R.Control.Brightness }
	for i = 1, #controls do
		local x = -side * 0.11 + 0.118 * (i - 1.5)
		local key = t.panel("Touch", x, 0.206, 0.086, 0.082, top + 0.015, top + 0.028, P.Brass, D)
		R.control(key, controls[i], scheme.room)
	end
end

local function cushion(
	t: A.Frame,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	h: number,
	cloth: N.Finish,
	cord: N.Finish
)
	local mid = z + h / 2
	t.panel("Stuffing", x, y, w - 2 * WELT, d - 2 * WELT, z, mid, cloth, D)
	t.panel("Piping", x, y, w, d, mid, mid + WELT, cord, D)
	t.panel("Ticking", x, y, w - 2 * WELT, d - 2 * WELT, mid + WELT, z + h, cloth, D)
end

local function headboard(t: A.Frame, w: number, d: number, scheme: Scheme)
	local back = -d / 2
	t.panel("Backboard", 0, back - 0.13, w + 0.18, 0.04, Floor, HEAD, scheme.wood)
	t.panel("Crown", 0, back - 0.075, w + 0.18, 0.15, HEAD, HEAD + B, scheme.wood)
	local pitch = (w + 0.12) / 6
	for i = 1, 6 do
		local x = (i - 3.5) * pitch
		t.panel("Channel", x, back - 0.055, pitch - WELT, 0.11, 0.09, HEAD - WELT, scheme.cloth)
		t.panel(NAME.seam, x, back + 0.004, WELT, 0.008, 1, HEAD - 0.068, scheme.accent, D)
	end
	local led = t.panel("ConcealedStrip", 0, back - 0.075, w, 0.052, HEAD + B, HEAD + B + WELT, P.Glow, D)
	S.light(led, scheme.room, Enum.NormalId.Top)
end

function S.bed(parent: Instance, u: number, v: number, yaw: number, w: number, d: number, scheme: Scheme): Model
	local m = N.model(parent, "King")
	local t = A.at(m, u, v, yaw)
	local top = Home.bed.top
	t.panel("Recess", 0, 0, w - 0.23, d - 0.23, Floor, 0.14, P.BlackStone)
	A.rounded(t, w, d, 0.14, 0.28, 0.12, scheme.wood)
	A.rounded(t, w - 0.04, d - 0.04, 0.28, 0.36, 0.12, scheme.cloth)
	A.rounded(t, w - 0.07, d - 0.07, 0.36, top, 0.12, LINEN)
	A.rounded(t, w - 0.04, d - 0.04, top, top + 0.038, 0.104, S.woven(P.Ceramic))
	local sheet = top + 0.038
	headboard(t, w, d, scheme)
	local seats: { BasePart } = {}
	local spread = sheet + 0.084
	local endY = d / 2 - 0.41
	local piping, sham = S.woven(scheme.wood), S.woven(scheme.cloth)
	for _, side in SIDES do
		local x = side * w / 4
		local a, b = t.point(side * (w / 2 + 0.42), -d / 2 + 0.255 + (scheme.tableInset or 0))
		nightstand(m, a, b, yaw, side, scheme)
		cushion(t, x, 0.32 - d / 2, sheet, w / 2 - 0.15, 0.494, 0.165, P.OatmealLinen, piping)
		cushion(t, x, 0.39 - d / 2, sheet + 0.165, w / 2 - 0.28, 0.398, 0.118, sham, LINEN)
		t.panel("Duvet", x, 0.244, w / 2 - WELT, d - 0.66, sheet, spread, P.OatmealLinen, D)
		t.panel("Fold", x, 0.672 - d / 2, w / 2 - WELT, 0.18, spread, spread + 0.046, LINEN, D)
		local seat = t.panel("Rest", x, 0.048, w / 2 - 0.024, 0.595, spread, spread + WELT, P.OatmealLinen, Fit.seat)
		table.insert(seats, seat)
		t.panel("Drop", side * (w + WELT) / 2, endY, WELT, 0.504, 0.225, spread + 0.037, scheme.accent, D)
		t.panel("Hem", side * (w + WELT) / 2, endY, WELT, 0.504, 0.205, 0.225, piping, D)
	end
	R.pair(seats[1], seats[2], R.Pose.Sleep)
	t.panel("Coverlet", 0, endY, w, 0.504, spread, spread + 0.037, scheme.accent, D)
	for i = 1, 3 do
		t.panel(NAME.seam, 0, endY + 0.17 - i * 0.028, w, WELT, spread + 0.037, spread + 0.044, sham, D)
	end
	return m
end

-- Free-standing, finished on both sides. The display is mounted on this
-- solid spine, never on the adjacent automatic door or inside its pocket.
function S.television(parent: Instance, room: string, u: number, v: number, yaw: number, w: number, wood: N.Finish)
	local m = N.model(parent, "MediaSpine")
	local t = A.at(m, u, v, yaw)
	t.panel(NAME.base, 0, 0, w, 0.204, Floor, 0.11, P.BlackStone)
	t.panel("SolidBacking", 0, 0, w, 0.114, 0.11, 2.38, wood)
	local screenW = math.min(w - 0.19, 2.18)
	local h = screenW * 9 / 16
	local mid = 1.32
	t.panel("Bracket", 0, 0.071, screenW * 0.4, 0.028, mid - 0.24, mid + 0.24, P.Fin)
	t.panel("Bezel", 0, 0.103, screenW + 0.048, 0.036, mid - h / 2 - 0.024, mid + h / 2 + 0.024, P.Hood)
	local screen = t.panel("OLED", 0, 0.129, screenW, 0.016, mid - h / 2, mid + h / 2, P.Lacquer, D)
	t.panel("Soundbar", 0, 0.105, screenW * 0.75, 0.096, 0.482, 0.566, P.Grate, D)
	local key = t.panel("Receiver", screenW * 0.336, 0.161, 0.082, 0.016, 0.498, 0.551, P.Brass, D)
	R.device(key, screen, R.Device.TV, room)
	for _, side in SIDES do
		t.panel(NAME.trim, side * (w / 2 - 0.036), 0.066, 0.018, 0.018, 0.11, 2.38, P.Brass, D)
	end
end

function S.desk(
	parent: Instance,
	room: string,
	u: number,
	v: number,
	yaw: number,
	width: number,
	depth: number,
	wood: N.Finish
)
	local m = F.desk(parent, u, v, yaw, width, depth, TOP, wood)
	local t = A.at(m, u, v, yaw)
	t.panel("Blotter", 0, 0, 1.01, depth * 0.83, TOP, TOP + WELT, P.CognacLeather, D)
	for _, side in SIDES do
		t.panel("Folio", side * 0.131, 0, 0.254, 0.336, TOP + WELT, TOP + 0.031, P.Fabric, D)
	end
	for i = 1, 6 do
		t.panel("Hand", 0.12, -0.13 + 0.026 * i, 0.13 + 0.023 * (i % 3), 0.007, TOP + 0.031, TOP + 0.038, P.Fin, D)
	end
	t.panel("Pen", 0.358, 0.044, 0.016, 0.167, TOP + WELT, TOP + 0.03, P.Brass, D)
	local a, b = t.point(0.35 * width, -0.094)
	A.lamp(m, room, a, b, TOP, 0.636)
	a, b = t.point(-0.36 * width, -0.04)
	Decor.book(m, a, b, yaw, TOP, P.TealVelvet)
	a, b = t.point(0, depth / 2 + 0.66)
	A.chair(m, a, b, yaw + 180, 0.85, 0.78, P.CognacLeather)
end

function S.mirror(parent: Instance, room: string, u: number, v: number, yaw: number, width: number)
	local t = A.at(N.model(parent, "FullLength"), u, v, yaw)
	t.panel("Timber", 0, 0, width, 0.038, 0.14, 2.26, P.Walnut, D)
	S.light(t.panel(NAME.light, 0, 0.028, width - 0.042, 0.018, 0.161, 2.239, P.Glow, D), room, Enum.NormalId.Front)
	local mirror = t.panel(NAME.glass, 0, 0.046, width - 0.14, 0.018, 0.21, 2.19, P.Stainless, D)
	R.mirror(mirror, Enum.NormalId.Front)
end

-- A framed moon over stepped foothills. The offset slats form a continuous
-- silhouette at corridor distance and three distinct reliefs close up.
function S.moon(
	parent: Instance,
	room: string,
	u: number,
	v: number,
	yaw: number,
	w: number,
	wood: N.Finish,
	phase: number
)
	local t = A.at(N.model(parent, "InkHills"), u, v, yaw)
	t.panel("LacquerFrame", 0, 0, w, 0.055, 0.83, 2.64, P.Lacquer, D)
	t.panel("Paper", 0, 0.036, w - 0.09, 0.017, 0.875, 2.595, P.OatmealLinen, D)
	local x = 0.219 * w * math.cos(phase)
	local a, b = t.point(x, 0.045)
	local c, d = t.point(x, 0.065)
	N.tube(t.model, NAME.moon, a, b, 2.26, c, d, 2.26, 0.221, P.Brass, D)
	local span = w - 0.14
	local count = math.ceil(span / 0.095)
	for layer, tone in { wood, P.Fin, P.BlackStone } do
		for i = 1, count do
			local step = (i - 0.5) / count
			local crest = 1.97
				- layer * 0.232
				+ 0.23 * math.sin(step * 7 + layer + phase)
				+ 0.077 * math.sin(step * 19 + phase)
			t.panel("Ridge", span * (step - 0.5), 0.058 + 0.013 * layer, span / count, 0.013, 0.9, crest, tone, D)
		end
	end
	t.panel("Canopy", 0, 0.109, w, 0.163, 2.64, 2.68, wood, D)
	S.light(t.panel(NAME.light, 0, 0.16, w - 0.2, 0.041, 2.621, 2.64, P.Glow, D), room, Enum.NormalId.Bottom)
end

function S.shelves(parent: Instance, u: number, v: number, yaw: number, width: number, height: number, wood: N.Finish)
	local m = F.shelf(parent, u, v, yaw, width, 0.39, height, wood)
	local t = A.at(m, u, v, yaw)
	local bays, rows, bay, rise = F.shelfLayout(width, height)
	local stock = { P.TealVelvet, P.CognacLeather, P.OatmealLinen, P.Fin, P.Walnut }
	for col = 1, bays do
		local x = (col - (bays + 1) / 2) * bay
		for row = 1, rows do
			local z = B + (row - 1) * rise
			if (row + col) % 3 == 1 then
				t.round("MoonJar", x, 0, z, z + rise * 0.52, 0.118, P.Celadon)
				t.round("Mouth", x, 0, z + rise * 0.52, z + rise * 0.62, 0.059, P.Ceramic)
			else
				for i = 1, 6 do
					local dx = x + (i - 3.5) * (bay - B) / 8
					local h = rise * (0.6 + ((i + row) % 3) * 0.064)
					t.panel(
						"Monograph",
						dx,
						0.024,
						(bay - B) / 8 - 0.008,
						0.268,
						z,
						z + h,
						stock[1 + (col + row + i) % #stock],
						D
					)
					t.panel("Spine", dx, 0.163, (bay - B) / 11, 0.01, z + 0.044, z + 0.064, P.Brass, D)
				end
			end
		end
	end
end

return table.freeze(S)
