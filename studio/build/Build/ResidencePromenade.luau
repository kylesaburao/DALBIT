--!strict
-- A04 and A05 interior settings. Build once into empty Joinery.Promenade
-- in the construction frame. Rugs sit on the continuous oak field at G.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Homes = require("./ResidencePrivatePlan")
local Plan = require("./ResidencePromenadePlan")
local floor = require("./ResidenceFloorsPlan").top
local P, D, S = N.P, N.Kit.Detail, N.MetresPerStud
local TRIM = table.freeze({ decor = true })
local BOTH = table.freeze({ -1, 1 })
local BOARD = D.BOARD_T * S
local SEAM = D.SEAM_W * S
local EDGE = 0.008 -- book boards, cuffs and stationery
local END = 0.54 -- companion tables, just above a seated elbow
local CHEST = 0.78
local PALETTE = table.freeze({ P.CognacLeather, P.OatmealLinen, P.TealVelvet, P.CharcoalWool, P.Oxblood })
local PLACES = Plan.places
type Finish = N.Finish
type Piece = Plan.Piece

-- The centre and front belong to the individual piece. All objects on
-- top are located in that same frame, including the two facing desks.
type Site = {
	parent: Instance,
	u: number,
	v: number,
	yaw: number,
	cloth: Finish,
	accent: Finish,
	point: (number, number) -> (number, number),
}

local function stack(m: Instance, u: number, v: number, yaw: number, h: number, cloth: Finish)
	local top = Decor.book(m, u, v, yaw, h, P.Oxblood)
	Decor.book(m, u, v, yaw + 9, top, cloth)
end

-- A cased folio opens flat on the leather blotter. One loose sheet
-- overlaps the corner. The brass pen rests on a separate walnut block.
local function folio(s: Site, m: Instance, h: number)
	local u, v = s.point(0, 0.035)
	local mat = h + EDGE
	F.surface(m, u, v, s.yaw, 1.24, 0.66, h, mat, P.CognacLeather)
	F.surface(m, u, v, s.yaw, 0.71, 0.46, mat, mat + EDGE, P.Fin)
	for _, side in BOTH do
		local a, b = s.point(side * 0.172, 0.035)
		F.surface(m, a, b, s.yaw, 0.33, 0.437, mat + EDGE, mat + SEAM, P.Ceramic)
	end
	local a, b = s.point(-0.22, 0.11)
	F.surface(m, a, b, s.yaw - 12, 0.23, 0.294, mat + SEAM, mat + SEAM + EDGE, P.OatmealLinen)
	a, b = s.point(0.48, 0.06)
	F.surface(m, a, b, s.yaw, 0.114, 0.39, mat, mat + EDGE, P.Walnut)
	local pen = mat + 2 * EDGE
	local x, y = s.point(0.48, -0.08)
	local xx, yy = s.point(0.48, 0.15)
	local tipU, tipV = s.point(0.48, 0.2)
	N.tube(m, "Pen", x, y, pen, xx, yy, pen, EDGE, P.Fin, TRIM)
	N.tube(m, "Nib", xx, yy, pen, tipU, tipV, pen, EDGE, P.Brass, TRIM)
end

local function writing(s: Site, p: Piece)
	local h = Homes.deskHeight
	local m = F.desk(s.parent, s.u, s.v, s.yaw, p.width, p.depth, h, P.Walnut)
	folio(s, m, h)
	local u, v = s.point(-1.03, -0.19)
	F.lamp(m, u, v, s.yaw, 0.68, h)
	u, v = s.point(-0.86, 0.22)
	Decor.tumbler(m, u, v, h)
	u, v = s.point(0.98, 0)
	stack(m, u, v, s.yaw - 14, h, s.accent)
end

-- Stereo pair with brass dust caps. Local +V faces the listener.
local function speaker(s: Site, m: Instance, x: number, h: number)
	local u, v = s.point(x, -0.06)
	F.surface(m, u, v, s.yaw, 0.35, 0.42, h, h + 0.54, P.Walnut)
	local face = 0.15
	local a, b = s.point(x, face)
	local c, d = s.point(x, face + SEAM)
	local e, f = s.point(x, face + SEAM + EDGE)
	for i, r in { 0.124, 0.059 } do
		local z = h + (if i == 1 then 0.18 else 0.42)
		N.tube(m, "Cone", a, b, z, c, d, z, r, P.Fin, TRIM)
		N.tube(m, "Dome", c, d, z, e, f, z, r / 3, P.Brass, TRIM)
	end
end

local function record(s: Site, p: Piece)
	local h = Homes.deskHeight
	local m = F.desk(s.parent, s.u, s.v, s.yaw, p.width, p.depth, h, P.Oak)
	for _, side in BOTH do
		speaker(s, m, side * 1.12, h)
	end
	local u, v = s.point(0, 0.02)
	local base = h + 0.094
	F.surface(m, u, v, s.yaw, 1.05, 0.72, h, base, P.Fin)
	u, v = s.point(-0.11, 0.02)
	local top = base + BOARD
	N.cylinder(m, "Platter", u, v, base, top, 0.306, P.Brass, TRIM)
	N.cylinder(m, "Vinyl", u, v, top, top + EDGE, 0.297, P.Black, TRIM)
	N.cylinder(m, "Label", u, v, top + EDGE, top + 2 * EDGE, 0.085, s.accent, TRIM)
	N.cylinder(m, "Spindle", u, v, top + 2 * EDGE, top + SEAM, EDGE, P.Brass, TRIM)
	local x, y = s.point(0.39, -0.21)
	local z = top + 2 * SEAM
	N.cylinder(m, "Pivot", x, y, base, z, 0.058, P.Walnut, TRIM)
	local a, b = s.point(0.14, 0.116)
	N.tube(m, "Tonearm", x, y, z, a, b, z, EDGE, P.Brass, TRIM)
	F.surface(m, a, b, s.yaw, 0.052, 0.084, top + EDGE, z - EDGE, P.Fin)
	for i, finish in { P.Brass, P.Oak, s.accent } do
		x, y = s.point(0.42 - i * 0.062, 0.31)
		N.cylinder(m, "Control", x, y, base, base + SEAM, 0.023, finish, TRIM)
	end
end

local function water(s: Site, p: Piece)
	local m = F.desk(s.parent, s.u, s.v, s.yaw, p.width, p.depth, END, P.BlackStone)
	local tray = END + SEAM
	F.surface(m, s.u, s.v, s.yaw, 0.54, 0.94, END, tray, P.Brass)
	N.cylinder(m, "Carafe", s.u, s.v, tray, tray + 0.234, 0.116, P.Glass, TRIM)
	N.cylinder(m, "Neck", s.u, s.v, tray + 0.234, tray + 0.313, 0.056, P.Glass, TRIM)
	N.cylinder(m, "Stopper", s.u, s.v, tray + 0.313, tray + 0.355, 0.065, P.Walnut, TRIM)
	for _, side in BOTH do
		local a, b = s.point(side * 0.095, side * 0.3)
		N.cylinder(m, "Coaster", a, b, tray, tray + EDGE, 0.092, s.cloth, TRIM)
		Decor.tumbler(m, a, b, tray + EDGE)
	end
end

-- A shoulder, gathered neck and contrasting glazed rim. Vary the
-- proportions across a run of three on the lacquered display stand.
local function jar(m: Instance, u: number, v: number, h: number, r: number, glaze: Finish)
	local shoulder = h + r * 1.58
	local neck = shoulder + r * 0.32
	N.cylinder(m, "Foot", u, v, h, h + SEAM, r * 0.6, P.Fin, TRIM)
	N.cylinder(m, "Glaze", u, v, h + SEAM, shoulder, r, glaze, TRIM)
	N.cylinder(m, "Shoulder", u, v, shoulder, neck, r * 0.78, glaze, TRIM)
	N.cylinder(m, "Collar", u, v, neck, neck + BOARD, r * 0.49, P.Walnut, TRIM)
	N.cylinder(m, "Rim", u, v, neck + BOARD, neck + BOARD + EDGE, r * 0.58, P.Brass, TRIM)
end

local function pottery(s: Site, p: Piece)
	local m = F.cabinet(s.parent, s.u, s.v, s.yaw, p.width, p.depth, CHEST, P.Oak)
	local u, v = s.point(-p.width / 4, 0)
	F.surface(m, u, v, s.yaw, 1.67, 0.5, CHEST, CHEST + BOARD, P.Fin)
	local pots = { P.Ceramic, P.Celadon, P.Lacquer }
	for i, r in { 0.165, 0.22, 0.129 } do
		u, v = s.point(-p.width / 4 + (i - 2) * 0.54, 0)
		jar(m, u, v, CHEST + BOARD, r, pots[i])
	end
	u, v = s.point(p.width / 4, 0)
	stack(m, u, v, s.yaw, CHEST, s.accent)
	for i = 1, 2 do
		u, v = s.point(p.width / 2 - 0.18 - i * 0.164, 0)
		N.cylinder(m, "Votive", u, v, CHEST, CHEST + 0.086 * i, 0.069, P.SmokedBronze, TRIM)
		N.cylinder(m, "Wax", u, v, CHEST + 0.086 * i, CHEST + 0.086 * i + EDGE, 0.06, P.Ceramic, TRIM)
	end
end

local function folios(s: Site, p: Piece)
	local h = Homes.counter + BOARD
	local m = F.shelf(s.parent, s.u, s.v, s.yaw, p.width, p.depth, h, P.Walnut)
	local bays, rows, bay, rise = F.shelfLayout(p.width, h)
	local w, d = D.BOOK_W * S, D.BOOK_D * S
	for i = 1, bays do
		local x = (i - (bays + 1) / 2) * bay
		for j = 1, rows do
			local bottom = BOARD + (j - 1) * rise
			local first = x - bay / 2 + BOARD / 2
			local count = math.min(D.BOOKS, math.floor((bay - BOARD) / w))
			if (i + j) % 2 == 0 then
				first = x + bay / 2 - BOARD / 2 - count * w
			end
			for k = 1, count do
				local a = first + (k - 0.5) * w
				local u, v = s.point(a, BOARD / 2)
				local top = bottom
					+ math.min(rise - BOARD - SEAM, D.BOOK_H * S)
					- ((i + j + k) % D.BOOK_SIZES) * D.BOOK_DROP * S
				local finish = PALETTE[(k + j * i) % #PALETTE + 1]
				F.surface(m, u, v, s.yaw, w - EDGE, d, bottom, top, finish)
				u, v = s.point(a, (BOARD + d + EDGE) / 2)
				F.surface(m, u, v, s.yaw, w - EDGE, EDGE, top - 2 * SEAM, top - SEAM, P.Brass)
			end
		end
	end
	local u, v = s.point(p.width / 4, 0)
	stack(m, u, v, s.yaw, h, s.accent)
	u, v = s.point(-p.width / 4, 0)
	jar(m, u, v, h, 0.136, P.Celadon)
end

local function low(s: Site, p: Piece)
	local top = 0.415
	local m = F.desk(s.parent, s.u, s.v, s.yaw, p.width, p.depth, top, P.Walnut)
	local u, v = s.point(-0.54, 0)
	stack(m, u, v, s.yaw - 12, top, s.accent)
	u, v = s.point(0.42, 0)
	jar(m, u, v, top, 0.131, P.Ceramic)
	u, v = s.point(0, 0.18)
	Decor.tumbler(m, u, v, top)
end

local function linen(s: Site, p: Piece)
	local m = F.cabinet(s.parent, s.u, s.v, s.yaw, p.width, p.depth, END, P.Oak)
	local r = p.width / 8
	for _, i in { -1, 0, 1 } do
		local a, b = s.point(i * r * 2, -0.24)
		local x, y = s.point(i * r * 2, 0.24)
		local c, d = s.point(i * r * 2, 0.19)
		local z = END + r
		N.tube(m, "Roll", a, b, z, c, d, z, r, P.OatmealLinen, TRIM)
		N.tube(m, "Cuff", c, d, z, x, y, z, r, s.accent, TRIM)
	end
end

-- The brass shoe and walnut rail sit on the arm only. Keep both ends
-- of the upholstered seat and the centre of the back clear.
local function occasional(s: Site, p: Piece)
	local m = F.sofa(s.parent, s.u, s.v, s.yaw, p.width, p.depth, PLACES.occasional, s.accent)
	local arm = math.min(D.SOFA_ARM_W * S, p.width / (PLACES.occasional + 2) / 2)
	local h = D.SOFA_ARM_H * S
	for _, side in BOTH do
		local u, v = s.point(side * (p.width - arm) / 2, BOARD / 2)
		F.surface(m, u, v, s.yaw, arm - SEAM, p.depth - 3 * BOARD, h, h + EDGE, P.Brass)
		F.surface(m, u, v, s.yaw, arm - 2 * SEAM, p.depth - 4 * BOARD, h + EDGE, h + SEAM, P.Walnut)
	end
end

local function bench(s: Site, p: Piece)
	local back = D.BACK_T * S
	local u, v = s.point(0, back / 2)
	local m = F.bench(s.parent, u, v, s.yaw, p.width, p.depth - back, PLACES.bench, s.cloth)
	local height = N.Kit.Plan.SEAT_Z * S + back
	local rear = (BOARD - p.depth) / 2
	u, v = s.point(0, rear)
	F.surface(m, u, v, s.yaw, p.width, BOARD, 0, height, P.Walnut)
	F.surface(m, u, v, s.yaw, p.width, BOARD, height, height + EDGE, P.Brass)
	local r = (back - BOARD) / 2
	local tip = p.width / 2 - BOARD
	local y = rear + back / 2
	local x0, y0 = s.point(-tip, y)
	local x1, y1 = s.point(tip, y)
	N.tube(m, "Bolster", x0, y0, height - r, x1, y1, height - r, r, s.accent, TRIM)
	for _, side in BOTH do
		local a, b = s.point(side * p.width / 2, y)
		local c, d = s.point(side * tip, y)
		N.tube(m, "EndCap", a, b, height - r, c, d, height - r, r, P.Brass, TRIM)
	end
end

local function foot(s: Site, p: Piece)
	local top = N.Kit.Plan.SEAT_Z * S
	local base = top - BOARD * 3
	N.boxAt(s.parent, "Hassock", s.u, s.v, base / 2, p.width - SEAM, p.depth - SEAM, base, s.yaw, P.Walnut)
	F.surface(s.parent, s.u, s.v, s.yaw, p.width, p.depth, base, base + EDGE, s.accent)
	F.surface(s.parent, s.u, s.v, s.yaw, p.width - EDGE, p.depth - EDGE, base + EDGE, top, s.cloth)
end

type Draw = (Site, Piece) -> ()
local DRAW: { [Plan.Kind]: Draw } = table.freeze({
	low = low,
	writing = writing,
	water = water,
	record = record,
	pottery = pottery,
	folios = folios,
	linen = linen,
	foot = foot,
	sofa = function(s: Site, p: Piece)
		Decor.sofa(s.parent, s.u, s.v, s.yaw, p.width, p.depth, PLACES.sofa, s.cloth)
	end,
	chair = function(s: Site, p: Piece)
		F.chair(s.parent, s.u, s.v, s.yaw, p.width, p.depth, s.accent)
	end,
	occasional = occasional,
	bench = bench,
	lamp = function(s: Site, p: Piece)
		local m = F.cabinet(s.parent, s.u, s.v, s.yaw, p.width, p.depth, END, P.Walnut)
		F.lamp(m, s.u, s.v, s.yaw, 0.61, END)
	end,
	light = function(s: Site)
		F.lamp(s.parent, s.u, s.v, s.yaw, 1.43, Decor.rugTop)
	end,
	journals = function(s: Site, p: Piece)
		local m = F.desk(s.parent, s.u, s.v, s.yaw, p.width, p.depth, END, P.Oak)
		stack(m, s.u, s.v, s.yaw, END, s.accent)
	end,
	tree = function(s: Site, p: Piece)
		-- Reserve the tips of the angled sprays inside the plan bounds.
		F.planter(s.parent, s.u, s.v, s.yaw, p.width * 0.46, 1.65)
	end,
})

local function build(parent: Instance)
	for _, g in Plan.make(N.Plan) do
		local m, flush = N.Kit.chunk(g.name)
		local cloth = if g.u > 0 then P.OatmealLinen else P.CharcoalWool
		local accent = if g.v > 0 then P.TealVelvet else P.CognacLeather
		if not g.fitted then
			local rug = Decor.rug(m, g.u, g.v, g.yaw, g.width, g.depth, cloth, accent)
			F.surface(rug, g.u, g.v, g.yaw, g.width, g.depth, 0, floor, accent)
		end
		for _, p in g.pieces do
			local u, v = F.offset(g.u, g.v, g.yaw, p.x, p.y)
			local yaw = g.yaw + p.yaw
			DRAW[p.kind]({
				parent = m,
				u = u,
				v = v,
				yaw = yaw,
				cloth = cloth,
				accent = accent,
				point = function(x: number, y: number)
					return F.offset(u, v, yaw, x, y)
				end,
			}, p)
		end
		flush(parent)
	end
end

return table.freeze({ build = build })
