--!strict
-- A05 court furniture, in upper GUST metres. Build into Detail.Courts
-- before Build.onFrame. Keep the exposed perimeter and both pier walks free.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Plan = require("./ResidenceCourtsPlan")
local floor = require("./ResidenceFloorsPlan").top
local P, D, S = N.P, N.Kit.Detail, N.MetresPerStud
local BOTH = table.freeze({ -1, 1 })
local TRIM = table.freeze({ decor = true })
local SEAM = D.SEAM_W * S
local LINE = D.INLAY_STEP * S
local BOARD = D.BOARD_T * S
local LAMP_HEIGHT = 0.65
local END_TOP = 0.56
type Piece = Plan.Piece

local function books(parent: Instance, u: number, v: number, p: Piece)
	local m = F.desk(parent, u, v, p.yaw, p.width, p.depth, END_TOP, P.Oak)
	local h = Decor.book(m, u, v, 0, END_TOP, P.TealVelvet)
	Decor.book(m, u, v, 12, h, P.CognacLeather)
end

local function lamp(parent: Instance, u: number, v: number, p: Piece)
	local m = F.cabinet(parent, u, v, p.yaw, p.width, p.depth, END_TOP, P.Walnut)
	F.lamp(m, u, v, p.yaw, LAMP_HEIGHT, END_TOP)
end

-- Slatted low backs and a pair of linen rolls behind the seat panels.
local function bench(parent: Instance, u: number, v: number, p: Piece)
	local back = D.SOFA_BACK_T * S
	local a, b = F.offset(u, v, p.yaw, 0, back / 2)
	local cloth = if v > 0 then P.TealVelvet else P.CognacLeather
	local m = F.bench(parent, a, b, p.yaw, p.width, p.depth - back, Plan.places.bench, cloth)
	local seat = N.Kit.Plan.SEAT_Z * S
	local r = (back - BOARD) / 2
	local rail = seat + 2 * r
	local spine = (BOARD - p.depth) / 2
	local n = math.floor(p.width / (2 * BOARD))
	local pitch = p.width / n
	for i = 1, n do
		local x, y = F.offset(u, v, p.yaw, (i - (n + 1) / 2) * pitch, spine)
		N.boxAt(m, "Slat", x, y, rail / 2, BOARD, BOARD, rail, p.yaw, P.Walnut, TRIM)
	end
	a, b = F.offset(u, v, p.yaw, 0, spine)
	F.surface(m, a, b, p.yaw, p.width, BOARD, rail, rail + BOARD, P.Oak)
	a, b = F.offset(u, v, p.yaw, 0, spine + back / 2)
	F.surface(m, a, b, p.yaw, p.width, back - BOARD, seat - BOARD, seat, P.Walnut)
	for _, side in BOTH do
		local x = side * p.width / Plan.places.bench
		local y = spine + back / 2
		local half = p.width / (2 * Plan.places.bench) - SEAM
		local x0, y0 = F.offset(u, v, p.yaw, x - half, y)
		local x1, y1 = F.offset(u, v, p.yaw, x + half, y)
		N.tube(m, "Roll", x0, y0, seat + r, x1, y1, seat + r, r, P.OatmealLinen, TRIM)
	end
end

local function tea(parent: Instance, u: number, v: number, p: Piece)
	local h = 0.51
	local m = F.desk(parent, u, v, p.yaw, p.width, p.depth, h, P.Walnut)
	local tray = D.TEA_TRAY * S
	local base = h + D.TRAY_T * S
	F.surface(m, u, v, 0, tray, tray, h, base, P.Fin)
	local r = D.TEAPOT_R * S
	local shoulder = base + D.TEAPOT_H * S
	local lid = shoulder + D.ONGGI_LID_H * S
	N.cylinder(m, "Foot", u, v, base, base + SEAM, r * D.ONGGI_SHOULDER, P.Ceramic, TRIM)
	N.cylinder(m, "Celadon", u, v, base + SEAM, shoulder, r, P.Celadon, TRIM)
	N.cylinder(m, "Lid", u, v, shoulder, lid, r * D.ONGGI_SHOULDER, P.Ceramic, TRIM)
	N.cylinder(m, "Knob", u, v, lid, lid + SEAM, SEAM, P.Brass, TRIM)
	N.tube(m, "Spout", u, v + r / 2, base + r, u, v + 2 * r, shoulder, SEAM, P.Celadon, TRIM)
	N.tube(m, "Grip", u, v - r / 2, base + r, u, v - tray / 2, base + r, SEAM, P.Walnut, TRIM)
	local foot = h + D.TRIVET_T * S
	local rim = foot + D.CABANA_CUP_H * S
	local cup = D.CABANA_CUP_R * S
	for _, side in BOTH do
		local x = u + side * (p.width / 2 - D.TEA_CUP_IN * S / 2)
		N.cylinder(m, "Saucer", x, v, h, foot, 2 * cup, P.Ceramic, TRIM)
		N.cylinder(m, "Cup", x, v, foot, rim, cup, P.Celadon, TRIM)
		N.cylinder(m, "Tea", x, v, rim, rim + LINE, cup - LINE, P.Walnut, TRIM)
	end
end

-- Thirteen intersections per side fit the Kit stones. The two line
-- directions cross at different heights, with the stones on the top course.
local function board(parent: Instance, u: number, v: number, p: Piece)
	local h = N.Kit.Plan.TABLE_TOP_Z * S
	local m = F.desk(parent, u, v, p.yaw, p.width, p.depth, h, P.Walnut)
	local top = h + D.BADUK_H * S
	local size = D.BADUK_S * S
	F.surface(m, u, v, 0, size, size, h, top, P.Oak)
	local span = size - 2 * D.BADUK_BORDER_IN * S
	local half = 6
	local step = span / (2 * half)
	local ink = D.BADUK_LINE * S / 2
	local surface = top + 2 * LINE
	for i = -half, half do
		F.surface(m, u + i * step, v, 0, ink, span + ink, top, top + LINE, P.Hood)
		F.surface(m, u, v + i * step, 0, span + ink, ink, top + LINE, surface, P.Hood)
	end
	for _, pos in { { 0, 0 }, { -3, -3 }, { 3, 3 }, { -3, 3 }, { 3, -3 } } do
		N.cylinder(
			m,
			"Star",
			u + pos[1] * step,
			v + pos[2] * step,
			surface,
			surface + LINE,
			D.BADUK_STAR * S,
			P.Hood,
			TRIM
		)
	end
	local bowl = D.BADUK_BOWL_R * S
	local rim = h + D.BADUK_BOWL_H * S
	local stone = D.BADUK_STONE * S
	local thick = D.BADUK_STONE_H * S
	for _, side in BOTH do
		local finish = if side > 0 then P.Ceramic else P.Black
		local x, y = u + side * size / 3, v + side * (size + p.depth) / 4
		N.cylinder(m, "Bowl", x, y, h, rim, bowl, P.Oak, TRIM)
		N.cylinder(m, "Well", x, y, rim, rim + LINE, bowl - LINE, P.Walnut, TRIM)
		for i = 1, D.BADUK_STONES do
			local angle = 2 * math.pi * i / D.BADUK_STONES
			local a, b = x + math.cos(angle) * bowl / 2, y + math.sin(angle) * bowl / 2
			N.cylinder(m, "Supply", a, b, rim + LINE, rim + LINE + thick, stone, finish, TRIM)
		end
		for _, pos in { { -4, 3 }, { -3, 4 }, { -4, 4 }, { -2, 3 }, { 1, 3 }, { 2, -2 }, { 3, -1 }, { -2, -1 } } do
			local a, b = u + side * pos[1] * step, v + side * pos[2] * step
			N.cylinder(m, "Stone", a, b, surface, surface + thick, stone, finish, TRIM)
		end
	end
end

-- Two travel cases on an open oak rack. Brass clasps straddle each handle.
local function luggage(parent: Instance, u: number, v: number, p: Piece)
	local h = 0.39
	local m = F.desk(parent, u, v, p.yaw, p.width, p.depth, h, P.Oak)
	local w, d = p.width / 2 - 3 * SEAM, p.depth / 2
	for _, side in BOTH do
		local x = u + side * p.width / 4
		local top = h + (if side > 0 then 0.42 else 0.54)
		local skin = if side > 0 then P.CharcoalWool else P.CognacLeather
		F.surface(m, x, v, 0, w, d, h, top, skin)
		for _, sign in BOTH do
			local strap = x + sign * w / 3
			F.surface(m, strap, v, 0, BOARD, d + 2 * LINE, h, top + LINE, P.Walnut)
			F.surface(m, strap, v + d / 2 + LINE * 2, 0, BOARD, LINE * 2, top - 2 * BOARD, top - BOARD, P.Brass)
			F.surface(m, x + sign * w / 7, v, 0, SEAM, SEAM, top, top + BOARD, P.Fin)
		end
		F.surface(m, x, v, 0, 2 * w / 7 + SEAM, SEAM, top + BOARD, top + BOARD + SEAM, P.CognacLeather)
	end
end

local function drinks(parent: Instance, u: number, v: number, p: Piece)
	local h = 0.92
	local m = F.cabinet(parent, u, v, p.yaw, p.width, p.depth, h, P.Oak)
	local counter = h + BOARD
	F.surface(m, u, v, 0, p.width, p.depth, h, counter, P.BlackStone)
	local endOffset = p.width / 2 - D.LAMP_INSET * S
	F.lamp(m, u - endOffset, v, 0, LAMP_HEIGHT, counter)
	local tray = counter + D.TRAY_T * S
	for _, side in BOTH do
		local x = u + side * p.width / 6
		F.surface(m, x, v, 0, D.TRAY_L * S, D.TRAY_W * S, counter, tray, P.Brass)
		for i = -1, 1 do
			local a = x + i * D.TRAY_L * S / 4
			if side < 0 then
				local finish = if i == 0 then P.SojuGlass else P.BrownGlass
				local neck = tray + D.DECANTER_H * S
				local stopper = neck + D.NECK_H * S
				local w = D.DECANTER_W * S
				F.surface(m, a, v, 0, w, w, tray, neck, finish)
				N.cylinder(m, "Neck", a, v, neck, stopper, D.NECK_R * S, finish, TRIM)
				N.cylinder(m, "Stopper", a, v, stopper, stopper + D.STOPPER_H * S, D.STOPPER_R * S, P.Crystal, TRIM)
			else
				for _, row in BOTH do
					Decor.tumbler(m, a, v + row * D.TRAY_W * S / 4, tray)
				end
			end
		end
	end
	Decor.book(m, u + endOffset, v, 0, counter, P.Oxblood)
end

type Render = (Instance, number, number, Piece) -> ()
local DRAW: { [Plan.Kind]: Render } = table.freeze({
	board = board,
	tea = tea,
	luggage = luggage,
	drinks = drinks,
	books = books,
	lamp = lamp,
	bench = bench,
	tree = function(m: Instance, u: number, v: number, p: Piece)
		F.planter(m, u, v, p.yaw, p.width / 2, 1.7)
	end,
	settee = function(m: Instance, u: number, v: number, p: Piece)
		Decor.sofa(m, u, v, p.yaw, p.width, p.depth, Plan.places.settee, P.CognacLeather)
	end,
	armchair = function(m: Instance, u: number, v: number, p: Piece)
		F.sofa(m, u, v, p.yaw, p.width, p.depth, Plan.places.armchair, P.TealVelvet)
	end,
	chair = function(m: Instance, u: number, v: number, p: Piece)
		F.chair(m, u, v, p.yaw, p.width, p.depth, P.OatmealLinen)
	end,
})

local function build(parent: Instance)
	for _, c in Plan.courts do
		local m, flush = N.Kit.chunk(c.name)
		local cloth = if c.u < 0 then P.CharcoalWool else P.OatmealLinen
		local edge = if c.v > 0 then P.TealVelvet else P.Oxblood
		local rug = Decor.rug(m, c.u, c.v, 0, c.width, c.depth, cloth, edge)
		-- The courts keep the original stone, so a pad takes up the room veneer depth.
		F.surface(rug, c.u, c.v, 0, c.width, c.depth, 0, floor, edge)
		for _, p in c.items do
			DRAW[p.kind](m, c.u + p.x, c.v + p.y, p)
		end
		flush(parent)
	end
end

return table.freeze({ build = build })
