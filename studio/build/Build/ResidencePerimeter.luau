--!strict
-- Built-ins for Joinery.Perimeter, in construction space. All work faces
-- the passage, with the case back against the finished reveal or wall.
local N = require("./ResidenceNative")
local F = require("./ResidenceFurniture")
local Decor = require("./ResidenceSocialDecor")
local Plan = require("./ResidencePerimeterPlan")
local Shell = require("./ResidenceShell")
local P, D, S = N.P, N.Kit.Detail, N.MetresPerStud
local BOARD = D.BOARD_T * S
local SEAM = D.SEAM_W * S
local LINE = D.INLAY_STEP * S
local SEAT = N.Kit.Plan.SEAT_Z * S
local EDGE = D.BASE_INSET * S
local SILL = N.Kit.Residence.NorthSill
local BOTH = table.freeze({ -1, 1 })
local TRIM = table.freeze({ decor = true })
type Run = Plan.Run
type Finish = N.Finish

local function at(run: Run, x: number, y: number): (number, number)
	return F.offset(run.u, run.v, run.yaw, x, y)
end

local function detail(
	m: Instance,
	run: Run,
	name: string,
	x: number,
	y: number,
	w: number,
	d: number,
	lo: number,
	hi: number,
	finish: Finish
)
	local u, v = at(run, x, y)
	N.boxAt(m, name, u, v, (lo + hi) / 2, w, d, hi - lo, run.yaw, finish, TRIM)
end

local function folios(m: Instance, run: Run, x: number, top: number): number
	local u, v = at(run, x, 0)
	local high = Decor.book(m, u, v, run.yaw - 6, top, P.CognacLeather)
	return Decor.book(m, u, v, run.yaw + 8, high, if run.v > 0 then P.TealVelvet else P.Oxblood)
end

local function teaTray(m: Instance, run: Run, x: number, top: number): number
	local tray = top + D.TRAY_T * S
	local length = D.TRAY_L * S
	local width = D.TRAY_W * S
	detail(m, run, "LacquerTray", x, 0, length, width, top, tray, P.Lacquer)
	local r = D.CABANA_CUP_R * S
	local foot = tray + D.TRIVET_T * S
	local rim = foot + D.CABANA_CUP_H * S
	for _, side in BOTH do
		local y = side * (width - SEAM) / 2
		detail(m, run, "GiltEdge", x, y, length, SEAM, tray, tray + LINE, P.Brass)
		local u, v = at(run, x + side * length / 3, EDGE)
		N.cylinder(m, "Saucer", u, v, tray, foot, r * 2, P.Ceramic, TRIM)
		N.cylinder(m, "Cup", u, v, foot, rim, r, P.Celadon, TRIM)
		N.cylinder(m, "Tea", u, v, rim, rim + LINE, r - LINE, P.Walnut, TRIM)
	end
	local u, v = at(run, x, -EDGE)
	local radius = D.TEAPOT_R * S
	local shoulder = tray + radius
	local lid = shoulder + SEAM
	N.cylinder(m, "Caddy", u, v, tray, shoulder, radius, P.Celadon, TRIM)
	N.cylinder(m, "Lid", u, v, shoulder, lid, radius - LINE, P.Ceramic, TRIM)
	N.cylinder(m, "Finial", u, v, lid, lid + SEAM, SEAM, P.Brass, TRIM)
	return math.max(lid + SEAM, rim + LINE)
end

-- A roll rests behind the cushion, supported independently of the working
-- Seat. Each pull-out blanket drawer occupies the recess between the feet.
local function settle(m: Instance, run: Run, x: number, width: number, places: number): number
	local radius = (SILL - SEAT - EDGE) / 2
	local cloth = if run.v > 0 then P.TealVelvet else P.CognacLeather
	local depth = run.depth - 2 * radius
	local u, v = at(run, x, radius)
	local bench = F.bench(m, u, v, run.yaw, width, depth, places, cloth)
	local y = radius - run.depth / 2
	detail(bench, run, "BackRail", x, y, width, 2 * radius, 0, SEAT, P.Walnut)
	local h = SEAT + radius
	local pitch = width / places
	for i = 1, places do
		local centre = x + (i - (places + 1) / 2) * pitch
		local span = (pitch - SEAM) / 2
		local a, b = at(run, centre - span, y)
		local c, d = at(run, centre + span, y)
		N.tube(bench, "Bolster", a, b, h, c, d, h, radius, P.OatmealLinen, TRIM)
		for _, side in BOTH do
			local edge = centre + side * span
			a, b = at(run, edge, y)
			c, d = at(run, edge + side * SEAM / 3, y)
			N.tube(bench, "Cord", a, b, h, c, d, h, radius - LINE, cloth, TRIM)
		end
	end
	local foot = math.min(width / 4, N.Kit.LiftHall.BENCH_PLINTH_W * S)
	local clear = width - 3 * foot
	local high = SEAT - D.CUSHION_T * S - BOARD
	local front = run.depth / 2 - EDGE
	detail(bench, run, "Chest", x, radius - BOARD / 2, clear, depth - 2 * EDGE - BOARD, SEAM, high, P.Walnut)
	for i = 1, places do
		local centre = x + (i - (places + 1) / 2) * clear / places
		detail(
			bench,
			run,
			"Drawer",
			centre,
			front - BOARD / 2,
			clear / places - LINE,
			BOARD,
			SEAM + LINE,
			high - LINE,
			P.Oak
		)
		detail(bench, run, "Tab", centre, front + SEAM / 2, EDGE, SEAM, high / 2, high / 2 + SEAM, P.Brass)
	end
	return h + radius
end

local function reading(m: Instance, run: Run): number
	local endBay = D.TRAY_L * S + 2 * SEAM
	local width = run.width - 2 * endBay
	local top = settle(m, run, 0, width, run.places)
	for _, side in BOTH do
		local x = side * (width + endBay) / 2
		local u, v = at(run, x, 0)
		local cabinet = F.cabinet(m, u, v, run.yaw, endBay, run.depth, SEAT, P.Walnut)
		local objects: (Instance, Run, number, number) -> number = if side == math.sign(run.u) then folios else teaTray
		top = math.max(top, objects(cabinet, run, x, SEAT))
	end
	return top
end

local function tea(m: Instance, run: Run): number
	local centre = run.width / 3
	local width = (run.width - centre) / run.places
	local cabinet = F.cabinet(m, run.u, run.v, run.yaw, centre, run.depth, SEAT, P.Oak)
	local top = teaTray(cabinet, run, 0, SEAT)
	for _, side in BOTH do
		top = math.max(top, settle(m, run, side * (width + centre) / 2, width, 1))
	end
	return top
end

-- Bound quilts beside a cradle of individually rolled towels. Both stacks
-- stay below the sill on top of their low oak press.
local function linen(m: Instance, run: Run): number
	local press = F.cabinet(m, run.u, run.v, run.yaw, run.width, run.depth, SEAT, P.Oak)
	local accent = if run.v > 0 then P.TealVelvet else P.Oxblood
	local x = run.width / 3
	local top = SEAT
	for i = 1, 3 do
		local w, d = D.TRAY_L * S - i * SEAM, run.depth - i * SEAM
		local cloth = if i == 2 then accent else P.OatmealLinen
		detail(press, run, "Fold", -x, 0, w, d, top, top + BOARD, cloth)
		detail(press, run, "Hem", -x, (d + LINE) / 2, w - SEAM, LINE, top + LINE, top + BOARD - LINE, P.CognacLeather)
		top += BOARD
	end
	local r = (SILL - SEAT - EDGE) / 2
	for i = -1, 1 do
		local centre = x + 2 * r * i
		local u, v = at(run, centre, -run.depth / 3)
		local a, b = at(run, centre, run.depth / 3)
		local colour = if i == 0 then accent else P.OatmealLinen
		N.tube(press, "Towel", u, v, SEAT + r, a, b, SEAT + r, r, colour, TRIM)
		local c, d = at(run, centre, run.depth / 3 + LINE)
		N.tube(press, "Spiral", a, b, SEAT + r, c, d, SEAT + r, r / 2, P.CharcoalWool, TRIM)
	end
	return math.max(top, SEAT + 2 * r, folios(press, run, 0, SEAT))
end

-- Fan three arching stems out of one throat, with paired leaves and
-- bronze seed heads. Width is the entire planting cell, not the stalk.
local function spray(m: Instance, run: Run, x: number, bottom: number, width: number, height: number)
	local baseU, baseV = at(run, x, 0)
	for stem = -1, 1 do
		local side = stem * width / 4
		local rise = height * (1 - math.abs(stem) / 4 + stem / 12)
		local knee = bottom + rise / 2
		local u, v = at(run, x + side / 3, 0)
		local a, b = at(run, x + side, stem * EDGE)
		local top = bottom + rise
		N.tube(m, "Stem", baseU, baseV, bottom, u, v, knee, LINE, P.Bark, TRIM)
		N.tube(m, "Tip", u, v, knee, a, b, top, LINE, P.Bark, TRIM)
		for _, sign in BOTH do
			local t = 0.5 + sign / 4
			local leaf = knee + t * (top - knee)
			local c, d = at(run, x + side * (1 + 2 * t) / 3 + sign * width / 6, sign * run.depth / 3)
			local finish = if sign > 0 then P.Foliage else P.Lawn
			N.segment(m, "Leaf", u + (a - u) * t, v + (b - v) * t, leaf, c, d, leaf + rise / 5, BOARD, finish, TRIM)
		end
		N.cylinder(m, "Seed", a, b, top, top + EDGE, SEAM, P.Brass, TRIM)
	end
end

local function console(m: Instance, run: Run): number
	local base = N.Kit.Plan.TABLE_TOP_Z * S
	local cabinet = F.cabinet(m, run.u, run.v, run.yaw, run.width, run.depth, base, P.Walnut)
	local top = base + BOARD
	detail(cabinet, run, "LacquerCap", 0, 0, run.width, run.depth, base, top, P.Lacquer)
	local hand = math.sign(run.v)
	local cell = run.width / 3
	local x = hand * cell
	local u, v = at(run, x, 0)
	local r = run.depth / 4
	local neck = top + 2 * r
	local lip = neck + r
	local finish = if run.u < 0 then P.Celadon else P.Ceramic
	N.cylinder(cabinet, "Foot", u, v, top, top + SEAM, r / 2, P.Brass, TRIM)
	N.cylinder(cabinet, "Belly", u, v, top + SEAM, neck, r, finish, TRIM)
	N.cylinder(cabinet, "Neck", u, v, neck, lip, r / 3, finish, TRIM)
	N.cylinder(cabinet, "Mouth", u, v, lip, lip + LINE, r / 2, P.Brass, TRIM)
	spray(cabinet, run, x, lip + LINE, cell, cell)
	folios(cabinet, run, -x, top)
	for _, side in BOTH do
		local body = top + r * (1 + side / 3)
		local glaze = if side == hand then P.Ceramic else P.Celadon
		u, v = at(run, side * r, side * EDGE)
		N.cylinder(cabinet, "Jar", u, v, top, body, r - SEAM, glaze, TRIM)
		N.cylinder(cabinet, "Cover", u, v, body, body + SEAM, r - BOARD, P.Walnut, TRIM)
		N.cylinder(cabinet, "Button", u, v, body + SEAM, body + EDGE, SEAM, P.Brass, TRIM)
	end
	return lip + LINE + cell + EDGE
end

local function garden(m: Instance, run: Run): number
	local soil = SEAT + EDGE
	local height = if run.width > run.depth * 4 then 1.8 else 1.28
	local body = if run.v > 0 then P.Oak else P.Walnut
	local w, d = run.width, run.depth
	N.boxAt(m, "Plinth", run.u, run.v, EDGE / 2, w - 2 * EDGE, d - 2 * EDGE, EDGE, run.yaw, P.Fin)
	N.boxAt(m, "Trough", run.u, run.v, (EDGE + SEAT) / 2, w, d, SEAT - EDGE, run.yaw, body)
	detail(m, run, "Band", 0, 0, w, d, SEAT, SEAT + SEAM, P.Brass)
	detail(m, run, "Moss", 0, 0, w - SEAM, d - SEAM, SEAT + SEAM, soil, P.Lawn)
	local count = math.max(2, math.floor(w / d))
	local cell = w / count
	for i = 1, count do
		local x = (i - (count + 1) / 2) * cell
		local scale = if i % 2 == 0 then 1 else 0.65
		spray(m, run, x, soil, cell, height * scale)
		local u, v = at(run, x - cell / 4, d / 4)
		N.cylinder(m, "Pebble", u, v, soil, soil + BOARD, EDGE * scale, P.BlackStone, TRIM)
	end
	return soil + height + EDGE
end

local DRAW: { [Plan.Kind]: (Instance, Run) -> number } = table.freeze({
	reading = reading,
	tea = tea,
	linen = linen,
	console = console,
	garden = garden,
})

local function build(parent: Instance)
	local views = Shell.views()
	for _, run in Plan.runs do
		local m, flush = N.Kit.chunk(run.name)
		local high = DRAW[run.kind](m, run)
		for _, window in views do
			if
				window.face == run.face
				and window.lo < run.station + run.width / 2
				and window.hi > run.station - run.width / 2
			then
				assert(high < window.sill, `ResidencePerimeter: {run.name} obscures a view`)
			end
		end
		flush(parent)
	end
end

return table.freeze({ build = build })
