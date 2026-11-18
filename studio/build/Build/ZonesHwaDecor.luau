--!strict
-- HWA lower's decor, coves and ceiling (split from Build/init): zones Lower.HwaDecor (the column wraps, scrolls,
-- tea alcove, art screen, west nook and lounge pocket), Lower.HwaCoves and Lower.HwaCeiling. Owned by the Build's
-- owner (studio/build).
--   ZonesHwaDecor.zones: Common.Registry   its part of Build.ZONES; Build/init merges it
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesHwaDecor. Mirror of studio/build/Build/ZonesHwaDecor.luau in the project
-- folder.
local Kit = require("../Kit")
local Fitout = require("./Fitout")
local Furniture = require("./Furniture")
local Ink = require("./Ink")
local Common = require("./Common")
local ZonesLowerBars = require("./ZonesLowerBars")
local ZonesLowerHwa = require("./ZonesLowerHwa")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, zL, FACING, HWA_SOBAN, HWA_CUSHION, HWA_DOWNLIGHT_FINISH, HWA_SERVICE_FINISH, HWA_SERVICES, square =
	Common.F,
	Common.zL,
	Common.FACING,
	Common.HWA_SOBAN,
	Common.HWA_CUSHION,
	Common.HWA_DOWNLIGHT_FINISH,
	Common.HWA_SERVICE_FINISH,
	Common.HWA_SERVICES,
	Common.square
local hwaDuct, NOOK_CHAIR = ZonesLowerBars.hwaDuct, ZonesLowerBars.NOOK_CHAIR
local HWA_SHELVING, shelvingTop = ZonesLowerHwa.HWA_SHELVING, ZonesLowerHwa.shelvingTop

type Finish = Common.Finish
-- a painting's plane (Build/Ink) as the byeongpung hands it on, with its span s0..s1 across the panels
type ScreenPlane = Ink.Plane & { s0: number, s1: number }

local Zones: Common.Registry = { Lower = {} }

-- HWA lower's decor in its empty spots (brief 21: docs/prompts/21-hwa-lower-decor.md):
-- - the column wraps: on A1 and B1 walnut benches following the round (COL_BENCH_ARCS, one Seat a bay) and drink
--   ledges (COL_LEDGE_ARCS, Fitout.ledgeRing's arc); on B2 an L of bench in each inside corner (COL_CROSS_BENCHES,
--   one Seat a leg) round a walnut corner table (COL_CROSS_CORNERS) and a ledge on its north arm's end
--   (COL_CROSS_LEDGES); every bench's back plane and every ledge's on the cladding's face (CLAD_PROUD);
-- - a hanging scroll at each of COL_ART_PANELS and WEST_NOOK_PANEL, ink landscapes and calligraphy in turn
--   (Build/Ink), each with its picture light;
-- - the tea alcove under the landing: its platform (structure, locked, its own chunk first), the soban without a
--   grill, four floor cushions facing it, a brass table lamp at its north end;
-- - the art screen at the stair foot: a byeongpung painted with an ink landscape under the moon, its picture light
--   on the core's south face;
-- - the west nook at A2: its two ledges, two standing high-tops, two cognac wing chairs facing the pocket with round
--   side tables and reading lamps, the library shelving with its ladder on the south room wall;
-- - A1's lounge pocket: two cognac wing chairs face to face across a round low table, a floor lamp on its glass side.
local HWA_WRAP = { kick = F.HwaPiping, body = F.LowerSeat, seat = F.HwaSeat, back = F.HwaSeat, trim = F.HwaTrim }
local HWA_LEDGE = { top = F.LowerSeat, frame = F.HwaPiping, trim = F.HwaTrim } -- walnut on charcoal, as the wraps
local HWA_STANDING =
	{ field = F.HwaTop, border = F.LowerSeat, inlay = F.HwaTrim, frame = F.LowerSeat, trim = F.HwaTrim }
local HWA_SIDE_TABLE = { collar = F.HwaTrim, base = { trim = F.HwaTrim } }
local SCROLL = { mount = F.ScrollMount, paper = F.InkPaper, rod = F.LowerSeat, trim = F.HwaTrim, glow = P.Glow }

-- A plan facing (degrees anticlockwise from plan east) as a seat's FACING yaw.
local function facingYaw(th: number): number
	return th - 90
end

-- One bay of a wrap bench: its back plane through plan (x, y), facing out along plan angle th (degrees anticlockwise
-- from plan east), width(o) its width at o out from the back plane (an arc's bays meet at their outer corners; a
-- straight bench's are its whole width): the back pad COL_BENCH_BACK deep up WRAP_BACK_H over the seat; in front of
-- it the walnut body on its kick (set back KICK_D) up to the cushion, the cushion to the seat, the brass line on the
-- body's front under it (lift lower: an arc's every other bay sets its line COPLANAR_SET down, so the neighbours'
-- lines, lapping at their inner corners, don't share a plane), and the Seat in the cushion's top.
local function wrapBay(
	m: Instance,
	x: number,
	y: number,
	th: number,
	width: (o: number) -> number,
	depth: number,
	zFloor: number,
	lift: number
)
	local nx, ny = math.cos(math.rad(th)), math.sin(math.rad(th))
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.WRAP_CUSHION_T
	local function piece(
		name: string,
		o0: number,
		o1: number,
		z0: number,
		z1: number,
		finish: Finish,
		opts: { decor: boolean }?
	)
		local o = (o0 + o1) / 2
		return Kit.boxAt(m, name, x + nx * o, y + ny * o, (z0 + z1) / 2, o1 - o0, width(o1), z1 - z0, th, finish, opts)
	end
	local b = Plan.COL_BENCH_BACK
	piece("WrapBack", 0, b, zSeat, zSeat + D.WRAP_BACK_H, HWA_WRAP.back)
	piece("WrapBackBase", 0, b, zFloor + D.KICK_H, zSeat, HWA_WRAP.body)
	piece("WrapKick", 0, depth - D.KICK_D, zFloor, zFloor + D.KICK_H, HWA_WRAP.kick)
	piece("WrapBody", b, depth, zFloor + D.KICK_H, zc, HWA_WRAP.body)
	piece("WrapCushion", b, depth, zc, zSeat, HWA_WRAP.seat)
	piece(
		"WrapEdge",
		depth,
		depth + D.BRASS_LINE_D,
		zc - D.BRASS_LINE - lift,
		zc - lift,
		HWA_WRAP.trim,
		{ decor = true }
	)
	-- the Seat turned as a seat facing out (its own x along the bench), not as the bay's pieces (their x out)
	local o = (b + depth) / 2
	Kit.boxAt(
		m,
		"Seat",
		x + nx * o,
		y + ny * o,
		zSeat - D.PANEL_T / 2,
		width(depth),
		depth - b,
		D.PANEL_T,
		facingYaw(th),
		HWA_WRAP.seat,
		{ className = "Seat", Transparency = P.Invisible.Transparency }
	)
end

-- A wrap bench along an arc sector {cx, cy, r0, r1, a0, a1} (COL_BENCH_ARCS): one bay a seat, as many as whole
-- SEAT_PITCH fit along its front.
local function arcBench(m: Instance, sec: { number }, zFloor: number)
	local cx, cy, r0, r1, a0, a1 = table.unpack(sec)
	local rb = r0 + D.CLAD_PROUD
	local n = math.max(1, math.floor(math.rad(a1 - a0) * r1 / Plan.SEAT_PITCH))
	local half = math.rad(a1 - a0) / n / 2
	for k = 0, n - 1 do
		local th = a0 + (a1 - a0) * (k + 1 / 2) / n
		local t = math.rad(th)
		wrapBay(m, cx + rb * math.cos(t), cy + rb * math.sin(t), th, function(o: number): number
			return 2 * (rb + o) * math.sin(half)
		end, r1 - rb, zFloor, k % 2 * D.COPLANAR_SET)
	end
end

-- A straight wrap bench over rect {x0, y0, x1, y1, facing} (COL_CROSS_BENCHES), its back on the side away from its
-- facing: one bay a whole SEAT_PITCH of its length.
local function rectBench(m: Instance, b: { number }, zFloor: number)
	local x0, y0, x1, y1, th = table.unpack(b)
	local alongX = th == 90 or th == 270
	local len = alongX and x1 - x0 or y1 - y0
	local n = math.max(1, math.floor(len / Plan.SEAT_PITCH))
	local w = len / n
	local back = ({ [90] = y0, [270] = y1, [0] = x0, [180] = x1 })[th]
	local s = (th == 90 or th == 0) and 1 or -1
	local bp = back + s * D.CLAD_PROUD
	local depth = (alongX and y1 - y0 or x1 - x0) - D.CLAD_PROUD
	for k = 0, n - 1 do
		local a = (alongX and x0 or y0) + w * (k + 1 / 2)
		-- an L's two legs' lines lap in the corner before its table: the leg along y sets its line down
		wrapBay(m, alongX and a or bp, alongX and bp or a, th, function(): number
			return w
		end, depth, zFloor, alongX and 0 or D.COPLANAR_SET)
	end
end

-- A hanging scroll on a column's face at plan (x, y), facing plan angle th (COL_ART_PANELS): the mount, the paper
-- inset with its painting (paint(m, plane), Build/Ink), the rods, the two cords up to their ceiling plates; over it a
-- picture light on an arm from the column.
local function hangingScroll(m: Instance, x: number, y: number, th: number, paint: (Instance, Ink.Plane) -> ())
	local nx, ny = math.cos(math.rad(th)), math.sin(math.rad(th))
	local ux, uy = -ny, nx -- to the right, seen from the front
	local o0 = D.CLAD_PROUD + D.SCROLL_GAP
	local hw, zC = D.SCROLL_W / 2, Plan.Z_LOWER_CEIL
	local z0 = zL + D.SCROLL_Z0
	local z1 = z0 + D.SCROLL_H
	local function at(a: number, o: number): (number, number)
		return x + ux * a + nx * o, y + uy * a + ny * o
	end
	local mx, my = at(0, o0 + D.SCROLL_T / 2)
	Kit.boxAt(
		m,
		"ScrollMount",
		mx,
		my,
		(z0 + z1) / 2,
		D.SCROLL_T,
		D.SCROLL_W,
		D.SCROLL_H,
		th,
		SCROLL.mount,
		{ decor = true }
	)
	local pw = D.SCROLL_W - 2 * D.SCROLL_SIDE
	local pz0, pz1 = z0 + D.SCROLL_FOOT, z1 - D.SCROLL_TOP
	local px, py = at(0, o0 + D.SCROLL_T + D.INK_T / 2)
	Kit.boxAt(m, "ScrollPaper", px, py, (pz0 + pz1) / 2, D.INK_T, pw, pz1 - pz0, th, SCROLL.paper, { decor = true })
	local ox, oy = at(-pw / 2, o0 + D.SCROLL_T + D.INK_T)
	paint(m, {
		origin = Kit.world(ox, oy, pz0),
		u = Kit.world(ux, uy, 0) - Kit.world(0, 0, 0),
		n = Kit.world(nx, ny, 0) - Kit.world(0, 0, 0),
		width = pw,
		height = pz1 - pz0,
	})
	local oc = o0 + D.SCROLL_T / 2
	local rr = D.SCROLL_ROD_R
	for _, rod in
		{
			{ name = "ScrollRod", z = z1 + rr, r = rr, half = hw + rr },
			{ name = "ScrollFootRod", z = z0 - 2 * rr, r = 2 * rr, half = hw + 2 * rr },
		}
	do
		local ax, ay = at(-rod.half, oc)
		local bx, by = at(rod.half, oc)
		Kit.tube(m, rod.name, ax, ay, rod.z, bx, by, rod.z, rod.r, SCROLL.rod, { decor = true })
		for _, e in { -1, 1 } do
			local cx0, cy0 = at(e * rod.half, oc)
			local cx1, cy1 = at(e * (rod.half + rod.r), oc)
			Kit.tube(
				m,
				"ScrollRodCap",
				cx0,
				cy0,
				rod.z,
				cx1,
				cy1,
				rod.z,
				rod.r + D.COLLAR_D,
				SCROLL.trim,
				{ decor = true }
			)
		end
	end
	for _, e in { -1, 1 } do
		local cx, cy = at(e * (hw - D.SCROLL_SIDE), oc)
		Kit.tube(
			m,
			"ScrollCord",
			cx,
			cy,
			z1 + 2 * rr,
			cx,
			cy,
			zC - D.PICTURE_PLATE / 2,
			D.SCROLL_CORD_R,
			SCROLL.trim,
			{ decor = true }
		)
		Kit.boxAt(
			m,
			"ScrollHanger",
			cx,
			cy,
			zC - D.PICTURE_PLATE / 4,
			D.PICTURE_PLATE,
			D.PICTURE_PLATE,
			D.PICTURE_PLATE / 2,
			th,
			SCROLL.trim,
			{ decor = true }
		)
	end
	-- the picture light: a plate on the cladding's face, an arm out over the scroll's top, a bar across its end with
	-- the lit strip under it
	local zl = z1 + D.SCROLL_LIGHT_RISE
	local px0, py0 = at(0, D.PICTURE_PLATE / 4) -- on the column's face (no cladding band at this height)
	Kit.boxAt(
		m,
		"PictureLightPlate",
		px0,
		py0,
		zl,
		D.PICTURE_PLATE / 2,
		D.PICTURE_PLATE,
		D.PICTURE_PLATE,
		th,
		SCROLL.trim,
		{ decor = true }
	)
	local ae = o0 + D.PICTURE_ARM
	local ax, ay = at(0, D.PICTURE_PLATE / 2)
	local bx, by = at(0, ae)
	Kit.segment(m, "PictureLightArm", ax, ay, zl, bx, by, zl, D.PICTURE_BAR / 2, SCROLL.trim, { decor = true })
	local cx, cy = at(0, ae + D.PICTURE_BAR / 2)
	Kit.boxAt(
		m,
		"PictureLightBar",
		cx,
		cy,
		zl,
		D.PICTURE_BAR,
		D.SCROLL_W,
		D.PICTURE_BAR,
		th,
		SCROLL.trim,
		{ decor = true }
	)
	local glow = Kit.boxAt(
		m,
		"PictureLightGlow",
		cx,
		cy,
		zl - D.PICTURE_BAR / 2 - D.INK_T / 2,
		D.PICTURE_BAR / 2,
		D.SCROLL_W - D.PICTURE_BAR,
		D.INK_T,
		th,
		SCROLL.glow,
		{ decor = true, CastShadow = false }
	)
	Kit.light(glow, "PictureLight")
end

-- The scrolls' paintings in turn: an ink landscape (a tall one, its moon high, fixed by its index) and calligraphy,
-- the lines of SCROLL_LINES in turn.
local function scrollPainting(i: number): (Instance, Ink.Plane) -> ()
	return function(m: Instance, plane: Ink.Plane)
		if i % 2 == 1 then
			Ink.landscape(
				m,
				plane,
				F.InkPaper[2],
				0,
				1,
				{ seed = D.HWA_TREE_SEED + i, tall = true, moon = D.SCROLL_MOON, pines = D.SCROLL_PINES }
			)
		else
			local lines = D.SCROLL_LINES
			Ink.calligraphy(m, plane, F.InkPaper[2], { text = lines[(i // 2 - 1) % #lines + 1] })
		end
	end
end

-- A chair's back side from the plan facing it looks toward.
local function backOf(th: number): string
	return ({ [0] = "W", [90] = "S", [180] = "E", [270] = "N" })[th % 360]
end

-- A cognac wing chair at plan (x, y) facing plan angle th, as the reading nook's.
local function wingChair(m: Instance, name: string, x: number, y: number, th: number)
	local chair = Instance.new("Model")
	chair.Name = name
	Fitout.loungeChair(
		chair,
		square(x, y, Plan.CLUB_CHAIR_HALF),
		backOf(th),
		zL,
		zL + Plan.SEAT_Z,
		zL + D.NOOK_WING_H,
		NOOK_CHAIR,
		{ shape = "wing", seatD = D.CLUB_SEAT_D, tuft = true, throw = true }
	)
	chair.Parent = m
	return chair
end

function Zones.Lower.HwaDecor(f)
	-- the column wraps
	for i, sec in Plan.COL_BENCH_ARCS do
		local m, flush = Kit.chunk("WrapBench_" .. i)
		arcBench(m, sec, zL)
		flush(f)
	end
	for i, b in Plan.COL_CROSS_BENCHES do
		local m, flush = Kit.chunk("CrossBench_" .. i)
		rectBench(m, b, zL)
		flush(f)
	end
	local m, flush = Kit.chunk("CrossCornerTables")
	local zt = zL + Plan.SEAT_Z + D.WRAP_TABLE_RISE
	local arm, cx, cy = Plan.CROSS_ARM / 2, Plan.CROSS[1], Plan.CROSS[2]
	for _, c in Plan.COL_CROSS_CORNERS do
		-- off the cladding's face on its two sides against the arms
		local r = { c[1], c[2], c[3], c[4] }
		local sx, sy = c[1] > cx and 1 or -1, c[2] > cy and 1 or -1
		local ix, iy = sx > 0 and 1 or 3, sy > 0 and 2 or 4
		r[ix] = cx + sx * (arm + D.CLAD_PROUD)
		r[iy] = cy + sy * (arm + D.CLAD_PROUD)
		Kit.box(
			m,
			"CornerKick",
			r[1] + D.KICK_D,
			r[2] + D.KICK_D,
			zL,
			r[3] - D.KICK_D,
			r[4] - D.KICK_D,
			zL + D.KICK_H,
			HWA_WRAP.kick
		)
		Kit.box(m, "CornerTable", r[1], r[2], zL + D.KICK_H, r[3], r[4], zt, HWA_WRAP.body)
		Kit.trimRect(m, "CornerTableInlay", r, zt, zt + D.INLAY_STEP, D.INLAY_W, HWA_WRAP.trim, { decor = true })
	end
	flush(f)
	for i, sec in Plan.COL_LEDGE_ARCS do
		m, flush = Kit.chunk("WrapLedge_" .. i)
		local arc = { arc = { sec[5], sec[6] }, setDown = true }
		Fitout.ledgeRing(m, sec[1], sec[2], sec[3] + D.CLAD_PROUD, sec[4], zL, HWA_LEDGE, arc)
		flush(f)
	end
	for i, l in Plan.COL_CROSS_LEDGES do
		m, flush = Kit.chunk("CrossLedge_" .. i)
		local face = ({ [90] = FACING.N, [270] = FACING.S, [0] = FACING.E, [180] = FACING.W })[l[5]]
		local s = l[5] == 90 and 1 or -1
		local yLine = (s > 0 and l[2] or l[4]) + s * D.CLAD_PROUD -- on the cladding's face
		Fitout.ledge(m, l[1], yLine, l[3], yLine, face, zL, HWA_LEDGE, { setDown = true })
		flush(f)
	end
	-- the scrolls
	local panels = table.clone(Plan.COL_ART_PANELS)
	table.insert(panels, Plan.WEST_NOOK_PANEL)
	for i, q in panels do
		m, flush = Kit.chunk("Scroll_" .. i)
		hangingScroll(m, q[1], q[2], q[3], scrollPainting(i))
		flush(f)
	end
	-- the tea alcove
	m, flush = Kit.chunk("TeaPlatform")
	local zP = Fitout.platform(
		m,
		Plan.TEA_ALCOVE,
		zL,
		Plan.TEA_ALCOVE_RISE,
		{ kick = F.HwaPiping, riser = F.RoomWall, deck = P.Oak, nosing = F.HwaTrim },
		{ open = { W = true, E = true, S = true, N = true } }
	)
	flush(f)
	m, flush = Kit.chunk("TeaSoban")
	local g = Fitout.soban(m, Plan.TEA_SOBAN, zP, HWA_SOBAN, {})
	for _, c in Plan.TEA_CUSHIONS do
		Fitout.floorCushion(m, c[1], c[2], facingYaw(c[3]), zP, HWA_CUSHION)
	end
	Fitout.lamp(m, g.cx, Plan.TEA_SOBAN[4] - D.TEA_LAMP_SET, g.zTop, F.HwaTrim, { kind = "brass" })
	flush(f)
	-- the art screen and its light
	m, flush = Kit.chunk("ArtScreen")
	local ar = Plan.ART_SCREEN
	Fitout.byeongpung(m, ar, "N", zL, { frame = F.ScreenFrame, panel = F.InkPaper }, {
		art = function(mm: Instance, plane: ScreenPlane)
			Ink.landscape(
				mm,
				plane,
				F.InkPaper[2],
				plane.s0,
				plane.s1,
				{ seed = D.HWA_TREE_SEED, moon = D.ART_SCREEN_MOON, pines = D.ART_SCREEN_PINES }
			)
		end,
	})
	Fitout.pictureLight(
		m,
		"x",
		(ar[1] + ar[3]) / 2,
		Plan.CORE[2],
		-1,
		zL + D.BYEONG_H + D.PICTURE_PLATE,
		{ frame = F.HwaTrim, glow = P.Glow }
	)
	flush(f)
	-- the west nook
	for i, sec in Plan.WEST_NOOK_LEDGES do
		m, flush = Kit.chunk("NookLedge_" .. i)
		Fitout.ledgeRing(m, sec[1], sec[2], sec[3] + D.CLAD_PROUD, sec[4], zL, HWA_LEDGE, { arc = { sec[5], sec[6] } })
		flush(f)
	end
	for i, t in Plan.WEST_NOOK_TABLES do
		m, flush = Kit.chunk("NookHighTop_" .. i)
		Furniture.highTop(m, "StandingTop", t[1], t[2], Plan.CLUB_HIGHTOP_R, zL, zL + Plan.COUNTER_Z, HWA_STANDING)
		flush(f)
	end
	for i, c in Plan.WEST_NOOK_CHAIRS do
		m, flush = Kit.chunk("NookReading_" .. i)
		wingChair(m, "WingChair", c[1], c[2], c[3])
		local sx, sy = Plan.WEST_NOOK_SIDES[i][1], Plan.WEST_NOOK_SIDES[i][2]
		local zs = zL + Plan.LOUNGE_TABLE_H
		local side = table.clone(HWA_SIDE_TABLE)
		side.base = { r = Plan.WEST_NOOK_SIDE_R / 2, trim = F.HwaTrim }
		Fitout.roundTable(m, sx, sy, Plan.WEST_NOOK_SIDE_R, zL, zs, D.LOUNGE_TOP_T, F.LowerSeat, F.HwaTrim, side)
		Fitout.lamp(m, sx, sy, zs, F.HwaTrim, { kind = "brass" })
		flush(f)
	end
	for i, r in Plan.WEST_NOOK_SHELVES do
		m, flush = Kit.chunk("NookLibrary_" .. i)
		Fitout.wallShelves(m, "x", r[1], r[3], r[2], 1, zL, shelvingTop(), HWA_SHELVING, {
			depth = Plan.HWA_SHELF_D,
			ladder = { a = (r[1] + r[3]) / 2, frame = F.LowerSeat, trim = F.HwaTrim },
		})
		flush(f)
	end
	-- A1's lounge pocket
	m, flush = Kit.chunk("A1Lounge")
	for i, c in Plan.A1_LOUNGE_CHAIRS do
		wingChair(m, "WingChair_" .. i, c[1], c[2], c[3])
	end
	local t = Plan.A1_LOUNGE_TABLE
	local low = table.clone(HWA_SIDE_TABLE)
	low.base = { r = Plan.CLUB_TABLE_HALF / 2, trim = F.HwaTrim }
	Fitout.roundTable(
		m,
		t[1],
		t[2],
		Plan.CLUB_TABLE_HALF,
		zL,
		zL + Plan.LOUNGE_TABLE_H,
		D.LOUNGE_TOP_T,
		F.LowerSeat,
		F.HwaTrim,
		low
	)
	local lp = Plan.A1_LOUNGE_LAMP
	Fitout.floorLamp(
		m,
		(lp[1] + lp[3]) / 2,
		(lp[2] + lp[4]) / 2,
		zL,
		{ frame = F.HwaPiping, trim = F.HwaTrim, shade = F.Upholstery }
	)
	flush(f)
end

-- HWA ceiling coves (F21), each Fitout.cove under the lower ceiling: along the bar-lounge wall's
-- west face, between the two runs square to it, which keep the corners; along the south wall's
-- north face east of the glass bar; along the north room fronts' south face; along the west room
-- fronts' east face, one run per row of adjoining rooms.
function Zones.Lower.HwaCoves(f)
	local zC, wi, cd = Plan.Z_LOWER_CEIL, Plan.LOWER_WALL[2], D.COVE_D
	local m, flush = Kit.chunk("Coves")
	Fitout.cove(m, "y", wi + cd, Plan.NORTH_ROOM_Y - cd, Plan.INT_X, -1, zC, F.HwaCove)
	Fitout.cove(m, "x", Plan.BAR_GLASS[3], Plan.INT_X, wi, 1, zC, F.HwaCove)
	Fitout.cove(m, "x", wi, Plan.INT_X, Plan.NORTH_ROOM_Y, -1, zC, F.HwaCove)
	local runs = {}
	for _, r in Plan.WEST_ROOMS do
		local last = runs[#runs]
		if last and last[2] == r[1] then
			last[2] = r[2]
		else
			table.insert(runs, { r[1], r[2] })
		end
	end
	for _, run in runs do
		Fitout.cove(m, "y", run[1], run[2], Plan.WEST_ROOM_X, 1, zC, F.HwaCove)
	end
	-- the coves are ceiling architecture: structure, locked, with the glow strip hidden in each ledge
	Kit.structural(m)
	flush(f)
end

-- HWA lower's ceiling (phase 5c2): the hidden downlights (Fitout.downlight; fittings, unlocked), HwaDown over the
-- seating (HWA_DOWN_SEATING) and HwaWalkDown over the walkways (HWA_DOWN_WALK), each flush under the lower ceiling,
-- or for the trench's, flush in the communal duct's underside (hwaDuct: its openings, zUnder); and the ceiling
-- services (I6, Fitout.ceilingService; structure, locked) at HWA_CEILING_SERVICES, their kinds in HWA_SERVICES' order.
function Zones.Lower.HwaCeiling(f)
	local zC, duct = Plan.Z_LOWER_CEIL, hwaDuct()
	local inDuct = {}
	for _, c in duct.downlights do
		inDuct[c] = true
	end
	for _, set in { { Plan.HWA_DOWN_SEATING, "HwaDown" }, { Plan.HWA_DOWN_WALK, "HwaWalkDown" } } do
		local m, flush = Kit.chunk(set[2])
		for _, c in set[1] do
			local light = Instance.new("Model")
			light.Name = "Downlight_" .. c[1] .. "_" .. c[2]
			Fitout.downlight(
				light,
				c[1],
				c[2],
				inDuct[c] and duct.zUnder + D.DOWNLIGHT_H or zC,
				HWA_DOWNLIGHT_FINISH,
				set[2]
			)
			light.Parent = m
		end
		flush(f)
	end
	local m, flush = Kit.chunk("Services")
	for i, c in Plan.HWA_CEILING_SERVICES do
		local kind = HWA_SERVICES[(i - 1) % #HWA_SERVICES + 1]
		local service = Instance.new("Model")
		service.Name = "Service_" .. c[1] .. "_" .. c[2]
		Fitout.ceilingService(service, kind, c[1], c[2], zC, HWA_SERVICE_FINISH)
		service.Parent = m
	end
	flush(f)
end

return {
	zones = Zones,
}
