--!strict
-- Fitted suites. Local +V points toward the foot of a bed, viewer of a
-- picture or occupant of a desk. Keep the occupant frame of every Seat.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture").fitted
local A = require("./Residence93EastDetails")
local C = require("./Residence93EastCabinets")
local Decor = require("./ResidenceSocialDecor").fitted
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
	stand = "LampTable",
	plate = "Plate",
	light = "Wash",
	trim = "Edge",
	seam = "Stitch",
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
local function nightstand(parent: Instance, u: number, v: number, yaw: number, side: number, scheme: Scheme, w: number)
	local m = N.model(parent, NAME.stand)
	local t = A.at(m, u, v, yaw)
	local top = 0.57
	local d = 0.64
	Fit.pad(t, NAME.base, 0, 0, w - B, d - B, Floor, 0.11, 0.053, P.Fin)
	Fit.pad(t, "Well", 0, 0, w, d, 0.11, 0.278, 0.056, scheme.wood)
	for _, sign in SIDES do
		t.panel(NAME.side, sign * (w - B) / 2, 0, B, d, 0.278, top - B, scheme.wood)
	end
	C.drawer(m, u, v, yaw, w - 2 * B - WELT, d, 0.284, top - B - 0.29, C.Stock.Paper)
	A.rounded(t, w, d, top - B, top, 0.056, P.Stone)
	local a, b = t.point(side * (w / 2 - 0.24), -0.062)
	A.lamp(m, scheme.room, a, b, top, 0.58)
	local keys = -side * (w / 2 - 0.21)
	Fit.pad(t, NAME.plate, keys, 0.206, 0.32, 0.116, top, top + 0.015, 0.039, P.Fin, D)
	local controls: { R.Control } = { R.Control.Scene, R.Control.Brightness }
	for i = 1, #controls do
		local x = keys + 0.118 * (i - 1.5)
		local key = t.round("Touch", x, 0.206, top + 0.015, top + 0.028, 0.041, P.Brass)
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
	local r = d / 3
	Fit.pad(t, "Stuffing", x, y, w - 2 * WELT, d - 2 * WELT, z, mid, r - WELT, cloth, D)
	Fit.pad(t, "Piping", x, y, w, d, mid, mid + WELT, r, cord, D)
	Fit.pad(t, "Ticking", x, y, w - 2 * WELT, d - 2 * WELT, mid + WELT, z + h, r - WELT, cloth, D)
end

local function headboard(t: A.Frame, w: number, d: number, scheme: Scheme)
	local back = -d / 2
	t.panel("Backboard", 0, back - 0.13, w + 0.18, 0.04, Floor, HEAD, scheme.wood)
	Fit.pad(t, "Crown", 0, back - 0.075, w + 0.18, 0.15, HEAD, HEAD + B, 0.044, scheme.wood)
	local pitch = (w + 0.12) / 6
	for i = 1, 6 do
		local x = (i - 3.5) * pitch
		Fit.face(t, "Channel", x, back - 0.055, pitch - WELT, 0.11, 0.09, HEAD - WELT, 0.104, scheme.cloth)
		Fit.face(t, NAME.seam, x, back + 0.004, pitch - 3 * WELT, 0.008, 0.113, HEAD - 0.03, 0.087, scheme.accent, WELT)
	end
	local led = t.panel("ConcealedStrip", 0, back - 0.075, w, 0.052, HEAD + B, HEAD + B + WELT, P.Glow, D)
	S.light(led, scheme.room, Enum.NormalId.Top)
end

function S.bed(parent: Instance, u: number, v: number, yaw: number, w: number, d: number, scheme: Scheme): Model
	local m = N.model(parent, R.Bed)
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
	-- Locate the hips from the pillow end on every mattress length.
	local rest = 1.198 - d / 2
	local spread = sheet + 0.084 + WELT
	local endY = d / 2 - 0.41
	local piping, sham = S.woven(scheme.wood), S.woven(scheme.cloth)
	-- Narrow the standard tables to keep the whole group behind the
	-- bath jamb. Bring them just forward of the upholstered wings.
	local primary = scheme.room == R.Room.Primary
	local width = if primary then 0.64 else 0.54
	local offset = w / 2 + width / 2 + (if primary then 0.1 else 0.06)
	local along = (if primary then 0.255 else 0.34) + (scheme.tableInset or 0)
	for _, side in SIDES do
		local x = side * w / 4
		local a, b = t.point(side * offset, -d / 2 + along)
		nightstand(m, a, b, yaw, side, scheme, width)
		cushion(t, x, 0.32 - d / 2, sheet, w / 2 - 0.15, 0.494, 0.115, P.OatmealLinen, piping)
		cushion(t, x, 0.39 - d / 2, sheet + 0.115, w / 2 - 0.28, 0.398, 0.086, sham, LINEN)
		Fit.pad(t, "Duvet", x, 0.244, w / 2 - WELT, d - 0.66, sheet, spread, 0.079, P.OatmealLinen, D)
		local a0, b0 = t.point(x - w / 4 + WELT, 0.672 - d / 2)
		local a1, b1 = t.point(x + w / 4 - WELT, 0.672 - d / 2)
		N.tube(t.model, "Fold", a0, b0, spread, a1, b1, spread, 0.024, LINEN, D)
		local seat = t.panel("Rest", x, rest, w / 2 - 0.024, 0.595, spread - WELT, spread, P.OatmealLinen, Fit.support)
		table.insert(seats, seat)
		t.panel("Drop", side * (w + WELT) / 2, endY, WELT, 0.504, 0.225, spread + 0.037, scheme.accent, D)
		t.panel("Hem", side * (w + WELT) / 2, endY, WELT, 0.504, 0.205, 0.225, piping, D)
	end
	R.pair(seats[1], seats[2], R.Pose.Sleep)
	Fit.pad(t, "Coverlet", 0, endY, w, 0.504, spread, spread + 0.037, 0.035, scheme.accent, D)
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
	Fit.face(t, "Bezel", 0, 0.103, screenW + 0.048, 0.036, mid - h / 2 - 0.024, mid + h / 2 + 0.024, 0.037, P.Hood)
	local screen = t.panel("OLED", 0, 0.129, screenW, 0.016, mid - h / 2, mid + h / 2, P.Lacquer, D)
	Fit.face(t, "Soundbar", 0, 0.105, screenW * 0.75, 0.096, 0.482, 0.566, 0.038, P.Grate)
	local key = t.panel("Receiver", screenW * 0.336, 0.161, 0.082, 0.016, 0.498, 0.551, P.Brass, D)
	R.device(key, screen, R.Device.TV, room)
	for _, side in SIDES do
		t.panel(NAME.trim, side * (w / 2 - 0.036), 0.066, 0.018, 0.018, 0.11, 2.38, P.Brass, D)
		local a, b = t.point(side * screenW * 0.284, 0.153)
		local c, e = t.point(side * screenW * 0.284, 0.16)
		N.tube(m, "Driver", a, b, 0.524, c, e, 0.524, 0.03, P.Fin, D)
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
): Model
	local m = F.desk(parent, u, v, yaw, width, depth, TOP, wood)
	local t = A.at(m, u, v, yaw)
	Fit.pad(t, "Blotter", 0, 0, 1.01, depth * 0.83, TOP, TOP + WELT, 0.054, P.CognacLeather, D)
	for _, side in SIDES do
		Fit.pad(t, "Folio", side * 0.131, 0, 0.254, 0.336, TOP + WELT, TOP + 0.031, 0.018, P.Fabric, D)
	end
	t.panel("Bookmark", -0.053, 0.016, 0.018, 0.351, TOP + 0.031, TOP + 0.037, P.TealVelvet, D)
	local x, y = t.point(0.358, -0.04)
	local c, e = t.point(0.358, 0.127)
	N.tube(m, "Pen", x, y, TOP + WELT + 0.009, c, e, TOP + WELT + 0.009, 0.009, P.Brass, D)
	t.panel("Clip", 0.358, 0.092, 0.009, 0.065, TOP + WELT + 0.018, TOP + WELT + 0.025, P.Fin, D)
	local a, b = t.point(0.35 * width, -0.094)
	A.lamp(m, room, a, b, TOP, 0.636)
	a, b = t.point(-0.36 * width, -0.04)
	Decor.book(m, a, b, yaw, TOP, P.TealVelvet)
	a, b = t.point(0, depth / 2 + 0.66)
	A.chair(m, a, b, yaw + 180, 0.85, 0.78, P.CognacLeather)
	return m
end

function S.mirror(parent: Instance, room: string, u: number, v: number, yaw: number, width: number)
	local t = A.at(N.model(parent, "FullLength"), u, v, yaw)
	Fit.face(t, "Timber", 0, 0, width, 0.038, 0.14, 2.26, 0.056, P.Walnut)
	Fit.face(t, "Fillet", 0, 0.028, width - 0.016, 0.018, 0.148, 2.252, 0.048, P.Brass, 0.012)
	S.light(t.panel(NAME.light, 0, 0.028, width - 0.042, 0.018, 0.161, 2.239, P.Glow, D), room, Enum.NormalId.Front)
	local mirror = t.panel(NAME.glass, 0, 0.046, width - 0.14, 0.018, 0.21, 2.19, P.Stainless, D)
	R.mirror(mirror, Enum.NormalId.Front)
end

-- Wall lamps and lacquer borders are sized to the individual scroll.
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
	local Relief = require("./Residence93Relief")
	local paper = t.panel("Paper", 0, 0.036, w - 0.09, 0.017, 0.875, 2.595, P.OatmealLinen, D)
	Relief.hills(paper, phase).Parent = t.model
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
				local radius = math.min(rise * 0.325, 0.126)
				local jar = t.panel("MoonJar", x, 0, 2 * radius, 2 * radius, z, z + 2 * radius, P.Celadon, D)
				assert(jar:IsA("Part"))
				jar.Shape = Enum.PartType.Ball
				t.round("FootRing", x, 0, z, z + radius * 0.18, radius * 0.51, P.Ceramic)
				t.round("Mouth", x, 0, z + radius * 1.87, z + radius * 2.16, radius * 0.48, P.Ceramic)
				t.round("Opening", x, 0, z + radius * 2.16, z + radius * 2.16 + WELT, radius * 0.35, P.Grate)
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
					local spine = math.min((bay - B) / 16 - 0.005, 0.034)
					t.round("Spine", dx, 0.158, z, z + h, spine, stock[1 + (col + row + i) % #stock])
					t.round("Foil", dx, 0.158, z + 0.044, z + 0.064, spine + 0.003, P.Brass)
				end
			end
		end
	end
end

S.name = NAME
return table.freeze(S)
