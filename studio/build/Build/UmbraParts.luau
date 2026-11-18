--!strict
-- UMBRA's pieces (phase 5c2; split from Build/init): its furniture finishes, bookcase doors, banquettes, clusters,
-- tables, walls, piano, library, glazing and coffer reveals, which its zone (ZonesUmbra) and its props
-- (PropZonesLower) build from. Owned by the Build's owner (studio/build).
--   UmbraParts.UMBRA_SEATING, UMBRA_BOOTH                       the seating's and the booths' finishes
--   UmbraParts.bookcases(): { Bookcase }                        the two bookcase doors; umbraDoorCasing(m, b),
--                                                               umbraDoorHardware(m, b) and shelfGlow(m, b) build on one
--   UmbraParts.banquettes(), umbraTables(), umbraWalls()        the banquette runs, every table, the two walls
--   UmbraParts.clusterSeats(c), clusterSeatFinishes(),
--   underChandelier(x, y), isCardTable(c)                       the clusters' seats and velvets
--   UmbraParts.clubSeat(...), clubTable(m, x, y), cardTable(m, x, y)   a club chair or sofa, a round table, the card table
--   UmbraParts.umbraPiano(), libraryRuns(), hintShelf(L)        the piano corner, the library's runs, the hint shelf
--   UmbraParts.glazingDetail(m, zSoffit, covers), cofferReveals(m, zC)   the glazing's detail and the coffers' reveals
-- Types: Bookcase, Wall.
-- ModuleScript at ServerStorage.DalbitBuild.Build.UmbraParts. Mirror of studio/build/Build/UmbraParts.luau in the project
-- folder.
local Kit = require("../Kit")
local Fitout = require("./Fitout")
local Surfaces = require("./Surfaces")
local Common = require("./Common")
local ZonesLowerBars = require("./ZonesLowerBars")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Rect = Common.Rect
type Point = Common.Point

-- One of UMBRA's two bookcase doors (bookcases).
export type Bookcase = {
	name: string,
	r: Rect,
	face: string,
	width: number,
	hinge: Point,
	hint: boolean?,
	club: boolean?,
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	hingeA: number,
}
-- One of UMBRA's two walls (umbraWalls): a wall line (axis, c, out into UMBRA) from a0 to a1, whether it carries
-- pilasters, and the spans {a0, a1} along it that pieces cover.
export type Wall = {
	axis: string,
	c: number,
	out: number,
	a0: number,
	a1: number,
	pilasters: boolean,
	covers: { { number } },
}
-- A row of Plan.UMBRA_CLUSTERS: its table's plan x and y, its turn, and its seats ({angle, distance, n, twist} each).
type Cluster = { any }
local F, PLATE, G, MULLION_IN, inMullions, tintedLines, zL, OPPOSITE, FACING =
	Common.F,
	Common.PLATE,
	Common.G,
	Common.MULLION_IN,
	Common.inMullions,
	Common.tintedLines,
	Common.zL,
	Common.OPPOSITE,
	Common.FACING
local booth = ZonesLowerBars.booth

-- UMBRA's furniture (phase 5c2; its own fabrics, item 7): teal velvet seats with gold piping on lacquer frames
-- with gold sabots and trim, cream throws, lacquer-topped shelves; table tops (A7) a dark-stone field in a lacquer
-- border with a gold inlay; its small round tables on turned lacquer pedestals with gold collars, a spider plate
-- and a disc base with a gold rim; the card table's top a teal baize field
local UMBRA_SEATING = {
	seat = F.UmbraSeat,
	piping = F.UmbraPiping,
	frame = F.UmbraFrame,
	trim = F.UmbraGold,
	throw = F.UmbraThrow,
	top = F.UmbraFrame,
}
local UMBRA_TOP = { field = P.BlackStone, border = F.UmbraFrame, inlay = F.UmbraGold }
local UMBRA_ROUND = { top = UMBRA_TOP, collar = F.UmbraGold, spider = F.UmbraFrame, base = { trim = F.UmbraGold } }
local UMBRA_CARD = {
	top = { field = F.UmbraSeat, border = F.UmbraFrame, inlay = F.UmbraGold },
	frame = F.UmbraFrame,
	trim = F.UmbraGold,
}
-- UMBRA's booths stand on the tinted glass (A11): low lacquered backs with tufted teal pads under gold-inlaid
-- lacquer cap rails, welted teal cushions on an unlit toe recess, round A7 tables with gold rims on turned
-- pedestals
local UMBRA_BOOTH = {
	frame = F.UmbraFrame,
	back = F.UmbraFrame,
	cushion = F.UmbraSeat,
	table = F.UmbraFrame,
	rim = F.UmbraGold,
	pad = F.UmbraSeat,
	tuft = F.UmbraPiping,
	rail = { finish = F.UmbraFrame, inlay = F.UmbraGold },
	plinth = {},
	welt = F.UmbraPiping,
	top = UMBRA_TOP,
	trim = F.UmbraGold,
}

-- UMBRA's two bookcase doors (F17), each: its name; the closed leaf's rect in its opening, as deep as
-- the wall less LEAF_T and flush with UMBRA's face; the side its shelves face (HWA, ECLIPSE); the
-- opening's width; and its hinge on UMBRA's face (UMBRA_DOOR's north jamb, SPEAK_DOOR's east
-- jamb), about which it is parked swung DOOR_SWING into UMBRA, flat on the wall over its plan
-- footprint (UMBRA_DOOR_LEAF, SPEAK_DOOR_LEAF); hint: the leaf carries the bookcase hint (item 9), a lit shelf and
-- the F8 lever book; club marks the one into ECLIPSE. Its UMBRA side (5c3-29): the wall face it opens in, as a wall
-- line (axis, c, out into UMBRA), the opening a0..a1 along it, and the hinge's position a along it.
local function bookcases(): { Bookcase }
	local iw, py = Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y
	local ud, sd = Plan.UMBRA_DOOR, Plan.SPEAK_DOOR
	return {
		{
			name = "Bookcase_Hwa",
			r = { Plan.INT_X + D.LEAF_T, ud[1], iw, ud[2] },
			face = "W",
			width = ud[2] - ud[1],
			hinge = { iw, ud[2] },
			hint = true,
			axis = "y",
			c = iw,
			out = 1,
			a0 = ud[1],
			a1 = ud[2],
			hingeA = ud[2],
		},
		{
			name = "Bookcase_Eclipse",
			r = { sd[1], py, sd[2], py + Plan.PARTITION_T - D.LEAF_T },
			face = "N",
			width = sd[2] - sd[1],
			hinge = { sd[2], py },
			club = true,
			axis = "x",
			c = py,
			out = -1,
			a0 = sd[1],
			a1 = sd[2],
			hingeA = sd[2],
		},
	}
end

-- A bookcase door's casing on UMBRA's face (5c3-29), for bookcases() entry b: CASING_W members CASING_PROUD off the
-- face, up the latch-side jamb and across the head over DOOR_H; none on the hinge side, where the leaf turns through
-- and parks flat on the wall. The leaf's far corner sweeps a circle of radius hypot(width, the leaf's depth) about the
-- hinge, a little past the latch jamb, so the casing's inner edge stands that radius from the hinge (clear of the
-- swing, a narrow reveal of wall between it and the opening). Returns: latch, the side of the hinge the latch is on
-- (+1/-1 along the face); inner and outer, the jamb's edges along the face; zHead, the head's centre line.
local function doorCasing(b: Bookcase)
	local depth = (b.axis == "y") and (b.r[3] - b.r[1]) or (b.r[4] - b.r[2])
	local latch = (b.a0 < b.hingeA) and -1 or 1
	local inner = b.hingeA + latch * math.sqrt(b.width * b.width + depth * depth)
	return {
		latch = latch,
		inner = inner,
		outer = inner + latch * D.CASING_W,
		zHead = zL + Plan.DOOR_H + D.CASING_W / 2,
	}
end

-- The casing (doorCasing) of bookcase door b in model m: a Kit.run from the latch jamb's foot up and across the head
-- to the hinge line, each piece structure (fixed architecture, as the casings 5c3-22 locks); its finish UmbraGold,
-- UMBRA's brass (README section 7).
local function umbraDoorCasing(m: Instance, b: Bookcase)
	local k, w, d = doorCasing(b), D.CASING_W, D.CASING_PROUD
	local o = b.c + b.out * d / 2
	local function pt(a: number, z: number): { number }
		return b.axis == "x" and { a, o, z } or { o, a, z }
	end
	local a = (k.inner + k.outer) / 2
	for _, p in
		Kit.run(
			m,
			"DoorCasing",
			{ pt(a, zL), pt(a, k.zHead), pt(b.hingeA, k.zHead) },
			{ across = w, depth = d, normal = b.axis == "x" and { 0, b.out, 0 } or { b.out, 0, 0 } },
			F.UmbraGold
		)
	do
		Kit.structural(p)
	end
end

-- The UMBRA face's hardware on bookcase leaf b, built closed in its model m (5c3-29), so it swings with the leaf: a
-- push plate PUSH_PLATE_W by PUSH_PLATE_H, HARDWARE_T on the leaf's UMBRA face, and over it a pull bar DOOR_PULL_L
-- long on two standoffs DOOR_PULL_SET out, both DOOR_PULL_IN in from the latch edge and centred COUNTER_Z up (a
-- hand's height), as the club's door pull; in UmbraGold, decor. The leaf opens into UMBRA, so it is pulled from
-- here. Parked open, its UMBRA face lies on the wall and the hardware sits in it, out of sight.
local function umbraDoorHardware(m: Instance, b: Bookcase)
	local latch = doorCasing(b).latch
	local edge = (latch < 0) and b.a0 or b.a1
	local a = edge - latch * D.DOOR_PULL_IN
	local zc, hl, pr, set = zL + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_R, D.DOOR_PULL_SET
	local function wp(o: number, z: number): (number, number, number)
		local q = b.c + b.out * o
		if b.axis == "x" then
			return a, q, z
		end
		return q, a, z
	end
	local pw, t = D.PUSH_PLATE_W / 2, D.HARDWARE_T
	local x0, y0 = wp(0, zc)
	local x1, y1 = wp(t, zc)
	-- the plate's width runs along the face
	local px, py = b.axis == "x" and pw or 0, b.axis == "y" and pw or 0
	Kit.box(
		m,
		"PushPlate",
		math.min(x0, x1) - px,
		math.min(y0, y1) - py,
		zc - D.PUSH_PLATE_H / 2,
		math.max(x0, x1) + px,
		math.max(y0, y1) + py,
		zc + D.PUSH_PLATE_H / 2,
		F.UmbraGold,
		{ decor = true }
	)
	local ax, ay, az = wp(set, zc - hl)
	local bx, by, bz = wp(set, zc + hl)
	Kit.tube(m, "PullBar", ax, ay, az, bx, by, bz, pr, F.UmbraGold, { decor = true })
	for _, z in { zc - hl + pr, zc + hl - pr } do
		local sx, sy, sz = wp(0, z)
		local ex, ey, ez = wp(set, z)
		Kit.tube(m, "PullStandoff", sx, sy, sz, ex, ey, ez, pr / 2, F.UmbraGold, { decor = true })
	end
end

-- Whether a back face on plan line c across `axis` ("x": a line along plan x at y = c) stands on a
-- tinted facade line, within a mullion's depth (backs stand inside the mullions).
local function onTintedGlass(axis, c)
	for _, t in tintedLines() do
		if t.axis == axis and math.abs(t.c - c) <= D.MULLION_D then
			return true
		end
	end
	return false
end

-- The side a seat faces for plan yaw `yaw` (FACING's inverse).
local function facingSide(yaw)
	for side, y in FACING do
		if y == yaw then
			return side
		end
	end
	error("no side faces yaw " .. tostring(yaw))
end

-- UMBRA's banquette runs (Plan.UMBRA_BANQUETTES, {x0, y0, x1, y1, the plan yaw its seats face}),
-- each: r, the run inside the mullions; facing and back, the sides its seats face and its back
-- stands on; glass, whether that back stands on the tinted facade; and per table position along the
-- run (UMBRA_BANQUETTE_TABLES, in the same order) a = the position, tableAt = the small table's
-- centre CLUB_CHAIR_GAP + CLUB_TABLE_HALF out from the bench's front, chairAt = the club chair's
-- CLUB_CHAIR_OFF further out.
local function banquettes()
	local out = {}
	for i, b in Plan.UMBRA_BANQUETTES do
		local r = inMullions({ b[1], b[2], b[3], b[4] })
		local facing = facingSide(b[5])
		local back = OPPOSITE[facing]
		local alongX = facing == "N" or facing == "S"
		local faceOf = { S = r[2], N = r[4], W = r[1], E = r[3] }
		local sign = (facing == "N" or facing == "E") and 1 or -1
		local run = {
			r = r,
			facing = facing,
			back = back,
			glass = onTintedGlass(alongX and "x" or "y", faceOf[back]),
			tables = {},
		}
		for _, a in Plan.UMBRA_BANQUETTE_TABLES[i] do
			local tc = faceOf[facing] + sign * (Plan.CLUB_CHAIR_GAP + Plan.CLUB_TABLE_HALF)
			local cc = tc + sign * Plan.CLUB_CHAIR_OFF
			table.insert(run.tables, {
				a = a,
				tableAt = alongX and { a, tc } or { tc, a },
				chairAt = alongX and { a, cc } or { cc, a },
			})
		end
		table.insert(out, run)
	end
	return out
end

-- An UMBRA cluster's seats (Plan.UMBRA_CLUSTERS {cx, cy, yaw, seats}, each seat {angle, dist, n,
-- twist}): per seat its centre, dist from the table at plan angle angle + yaw, its n, and its yaw.
-- A seat built facing north has yaw 0 (Kit.yaw turns counter-clockwise like plan angles), so one
-- facing plan angle phi has yaw phi - 90; facing the table turned by twist, phi = angle + yaw + 180
-- + twist, so its yaw is angle + yaw + 90 + twist.
local function clusterSeats(c: Cluster)
	local out = {}
	for _, s in c[4] do
		local th = s[1] + c[3]
		local t = math.rad(th)
		table.insert(
			out,
			{ x = c[1] + s[2] * math.cos(t), y = c[2] + s[2] * math.sin(t), n = s[3], yaw = th + 90 + s[4] }
		)
	end
	return out
end

-- Whether plan point p is one of Plan.UMBRA_CHANDELIERS (they hang over the clusters with a rug).
local function underChandelier(x: number, y: number): boolean
	for _, c in Plan.UMBRA_CHANDELIERS do
		if c[1] == x and c[2] == y then
			return true
		end
	end
	return false
end

-- Whether UMBRA cluster c's table is the card table (Plan.UMBRA_CARD_TABLE, F4).
local function isCardTable(c: Cluster): boolean
	return c[1] == Plan.UMBRA_CARD_TABLE[1] and c[2] == Plan.UMBRA_CARD_TABLE[2]
end

-- Each UMBRA cluster's velvet (5c3-27), by its index in Plan.UMBRA_CLUSTERS: the first cluster's is TealVelvet
-- (F.UmbraSeat); every later one takes the other velvet from its nearest earlier cluster's (nearest by table centre,
-- the earlier in Plan order on a tie), TealVelvet or RoyalVelvet (F.UmbraSeatRoyal). So the colours alternate from
-- each cluster to its neighbour round the room and split about half and half; only clusters standing in a triangle
-- (an odd ring of neighbours) can't all differ, and there the later one differs from its nearest. A cluster's seats
-- and its rug's field take its velvet.
local function clusterSeatFinishes()
	local C = Plan.UMBRA_CLUSTERS
	local out = { F.UmbraSeat }
	for k = #out + 1, #C do
		local nearest, best = 1, math.huge
		for j = 1, k - 1 do
			local dx, dy = C[k][1] - C[j][1], C[k][2] - C[j][2]
			local d = dx * dx + dy * dy
			if d < best then
				nearest, best = j, d
			end
		end
		out[k] = out[nearest] == F.UmbraSeat and F.UmbraSeatRoyal or F.UmbraSeat
	end
	return out
end

-- Every UMBRA table's centre and top {x, y, z, r, kind}: the clusters' (kind "club", or "card" for the card
-- table), the banquettes' (small round tables at LOUNGE_TABLE_H, "club") and the booths' (round,
-- BOOTH_TABLE_HALF, at table height, "booth").
local function umbraTables()
	local out = {}
	local zLow = zL + Plan.LOUNGE_TABLE_H
	for _, c in Plan.UMBRA_CLUSTERS do
		table.insert(out, { c[1], c[2], zLow, Plan.CLUB_TABLE_HALF, kind = isCardTable(c) and "card" or "club" })
	end
	for _, b in banquettes() do
		for _, t in b.tables do
			table.insert(out, { t.tableAt[1], t.tableAt[2], zLow, Plan.CLUB_TABLE_HALF, kind = "club" })
		end
	end
	for _, x0 in Plan.UMBRA_BOOTH_X do
		local t = Fitout.boothTable(inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)), "S")
		table.insert(
			out,
			{ t[1], t[2], zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T, Plan.BOOTH_TABLE_HALF, kind = "booth" }
		)
	end
	return out
end

-- UMBRA's two wall faces (its south and east sides are tinted glass): each {axis, c (the face), out
-- (into UMBRA), a0, a1, pilasters (whether it carries them), covers}; covers stand against the face,
-- each {b0, b1}: the door openings and parked bookcase leaves, the library wall (with its fireplace), the humidor,
-- the back-bar and a banquette run on a wall. The bar-lounge wall carries no pilasters: the 12-wide spine runs
-- along it.
local function umbraWalls(): { Wall }
	local iw, py = Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y
	local sl, ub = Plan.SPEAK_DOOR_LEAF, Plan.UMBRA_BACK
	local ul, lb, hu = Plan.UMBRA_DOOR_LEAF, Plan.UMBRA_LIBRARY, Plan.UMBRA_HUMIDOR
	-- each door's cover reaches out over its casing on the latch side (doorCasing)
	local cased = {}
	for _, b in bookcases() do
		local k = doorCasing(b)
		cased[b.name] = { math.min(k.outer, b.a0), math.max(k.outer, b.a1) }
	end
	local partition = { cased.Bookcase_Eclipse, { sl[1], sl[3] }, { ub[1], ub[3] }, { lb[1], lb[3] }, { hu[1], hu[3] } }
	for _, b in banquettes() do
		if not b.glass and b.back == "N" then
			table.insert(partition, { b.r[1], b.r[3] })
		end
	end
	return {
		{
			axis = "y",
			c = iw,
			out = 1,
			a0 = MULLION_IN,
			a1 = py,
			pilasters = false,
			covers = { cased.Bookcase_Hwa, { ul[2], ul[4] }, { lb[2], lb[4] } },
		},
		{ axis = "x", c = py, out = -1, a0 = iw, a1 = PLATE - MULLION_IN, pilasters = true, covers = partition },
	}
end

-- An UMBRA club armchair (n = 1) or two-seat sofa (n = 2) centred on plan (x, y), turned by plan yaw `yaw` from
-- facing north (A13, A14, A5, A6): a Fitout.loungeChair "club" in UMBRA_SEATING inside its box, 2 x CLUB_CHAIR_HALF
-- deep and n times as wide, less CLUB_CHAIR_PROUD all round so nothing stands out of the box; arms as wide as the
-- lounge sofas' (SOFA_ARM_W, up to SOFA_ARM_H), its tufted back up to CLUB_BACK_H, n Seats CLUB_SEAT_D deep against
-- the back at SEAT_Z; a sofa with a throw on each back cushion. Built about the origin and placed (Fitout.place).
-- seat: its upholstery (default UMBRA_SEATING's, F.UmbraSeat; a cluster's from clusterSeatFinishes).
local function clubSeat(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	yaw: number,
	n: number,
	seat: Common.Finish?
): Model
	local m = Instance.new("Model")
	m.Name = name
	local h, p = Plan.CLUB_CHAIR_HALF, D.CLUB_CHAIR_PROUD
	local f = UMBRA_SEATING
	if seat then
		f = table.clone(UMBRA_SEATING)
		f.seat = seat
	end
	Fitout.loungeChair(m, { -n * h + p, -h + p, n * h - p, h - p }, "S", zL, zL + Plan.SEAT_Z, zL + D.CLUB_BACK_H, f, {
		shape = "club",
		arms = { w = D.SOFA_ARM_W, z = zL + D.SOFA_ARM_H },
		seatD = D.CLUB_SEAT_D,
		n = n,
		tuft = true,
		throw = n > 1,
	})
	Fitout.place(m, x, y, yaw)
	m.Parent = parent
	return m
end

-- A small round UMBRA table (CLUB_TABLE_HALF, A7) centred on plan (x, y), its top at LOUNGE_TABLE_H, the height
-- of the bar lounge's low tables, whose seats share SEAT_Z with UMBRA's club chairs: UMBRA_ROUND's top, turned
-- pedestal, spider and disc base, a gold rim.
local function clubTable(m: Instance, x: number, y: number)
	Fitout.roundTable(
		m,
		x,
		y,
		Plan.CLUB_TABLE_HALF,
		zL,
		zL + Plan.LOUNGE_TABLE_H,
		D.LOUNGE_TOP_T,
		F.UmbraFrame,
		F.UmbraGold,
		UMBRA_ROUND
	)
end

-- The card table (F4) centred on plan (x, y), on a club table's footprint (2 x CLUB_TABLE_HALF, square) and at its
-- height: a low counter table, lacquer with gold sabots, its top a teal baize field (UMBRA_CARD).
local function cardTable(m: Instance, x: number, y: number)
	local h = Plan.CLUB_TABLE_HALF
	Fitout.counterTable(m, { x - h, y - h, x + h, y + h }, zL, zL + Plan.LOUNGE_TABLE_H, UMBRA_CARD, { low = true })
end

-- UMBRA's piano corner from Plan.UMBRA_PIANO {x, y, yaw} (render_plan's umbra_piano_parts): the case's centre and
-- the way its keyboard faces; the bench's rect at the keyboard, CHAIR_W by CHAIR_DEPTH; the floor lamp's,
-- UMBRA_LAMP_S square beside the bench on the case's west edge; the rug's under them, from the tail to two chair
-- depths past the keyboard.
local function umbraPiano()
	local p = Plan.UMBRA_PIANO
	local s = p[3] == Plan.FACE_N and 1 or -1
	local W, L, ls, cd = Plan.UMBRA_PIANO_W, Plan.UMBRA_PIANO_L, Plan.UMBRA_LAMP_S, Plan.CHAIR_DEPTH
	local case = { p[1] - W / 2, p[2] - L / 2, p[1] + W / 2, p[2] + L / 2 }
	local k = p[2] + s * L / 2
	local tail, far = p[2] - s * L / 2, k + s * 2 * cd
	return {
		x = p[1],
		y = p[2],
		yaw = p[3],
		bench = { p[1] - Plan.CHAIR_W / 2, math.min(k, k + s * cd), p[1] + Plan.CHAIR_W / 2, math.max(k, k + s * cd) },
		lamp = { case[1], math.min(k, k + s * ls), case[1] + ls, math.max(k, k + s * ls) },
		rug = { case[1], math.min(tail, far), case[3], math.max(tail, far) },
	}
end

-- The library wall's runs {a0, a1} along the west wall (Plan.UMBRA_LIBRARY), either side of the fireplace set into
-- it (Plan.UMBRA_FIREPLACE): each meets the fireplace's jamb at the fireplace's edge.
local function libraryRuns()
	local lb, fp = Plan.UMBRA_LIBRARY, Plan.UMBRA_FIREPLACE
	return { { lb[2], fp[2] }, { fp[4], lb[4] } }
end

-- The shelf of a bookcase leaf's layout L (Fitout.bookcaseLayout) that carries the hint's glow under it: the middle
-- one. The books on the level under it are L.levels at the same index.
local function hintShelf(L)
	return math.ceil(#L.shelves / 2)
end

-- The bookcase hint's glow (item 9) on leaf b (bookcases) in model m: a Glow strip GLOW_W deep along the open front
-- of the hint shelf's underside, DIFFUSER_T thick, its BackBar light shining down on the books under it.
local function shelfGlow(m: Instance, b: Bookcase)
	local L = Fitout.bookcaseLayout(b.r, b.face, zL, zL + Plan.DOOR_H)
	local z = L.shelves[hintShelf(L)] - D.WALL_SHELF_T
	local q, g = L.between, D.GLOW_W
	local strip = ({
		W = { q[1], q[2], q[1] + g, q[4] },
		E = { q[3] - g, q[2], q[3], q[4] },
		S = { q[1], q[2], q[3], q[2] + g },
		N = { q[1], q[4] - g, q[3], q[4] },
	})[b.face]
	local glow = Kit.box(
		m,
		"ShelfGlow",
		strip[1],
		strip[2],
		z - D.DIFFUSER_T,
		strip[3],
		strip[4],
		z,
		P.Glow,
		{ decor = true, CastShadow = false }
	)
	Kit.light(glow, "BackBar")
	return glow
end

-- UMBRA's tinted glazing (I10): its runs along the south and east glass, each {axis, c (the mullions' inner face),
-- into (+1/-1, into UMBRA), a0, a1}, the run along x first. Where the two meet in the corner, the run along x keeps
-- the corner for the sill, the run along y for the pocket and its blinds; the fascias meet there in an L.
local function umbraGlazing()
	local room = { Plan.INT_X + Plan.INT_WALL, MULLION_IN, PLATE - MULLION_IN, Plan.PARTITION_Y }
	local out = {}
	for _, t in tintedLines() do
		if t.axis == "x" and t.c == G then
			table.insert(
				out,
				1,
				{ axis = "x", c = room[2], into = 1, a0 = math.max(t.a0, room[1]), a1 = math.min(t.a1, room[3]) }
			)
		elseif t.axis == "y" and t.c == PLATE - G then
			table.insert(
				out,
				{ axis = "y", c = room[3], into = -1, a0 = math.max(t.a0, room[2]), a1 = math.min(t.a1, room[4]) }
			)
		end
	end
	return out
end

-- I10 mullion detail on UMBRA's tinted glazing (umbraGlazing) in model m, under the bulkhead's underside zSoffit:
-- per run, a lacquer sill UMBRA_SILL_D deep and UMBRA_SILL_H high in front of the facade's sill, wherever nothing
-- in `covers` (plan rects: booths, banquettes, pots, the console) stands against the glass; the shade pocket's
-- lacquer fascia DOOR_T thick BLIND_POCKET_D in from the mullions, BLIND_POCKET_H under the bulkhead; and in each bay
-- between the mullions (every FIN_STEP from the glass line) a blind rolled in the pocket (a BLIND_R roll) and lowered
-- BLIND_DROP under it, cream, on a gold bottom bar. The sills and fascias are structure (Kit.structural); the blinds
-- are not.
local function glazingDetail(m: Instance, zSoffit: number, covers: { Rect })
	local runs = umbraGlazing()
	local pd, ph, sd, ft = D.BLIND_POCKET_D, D.BLIND_POCKET_H, D.UMBRA_SILL_D, D.DOOR_T
	local function corner(g, a)
		for _, o in runs do
			if o ~= g and o.c == a then
				return true
			end
		end
		return false
	end
	for _, g in runs do
		local function box(name, a0, a1, o0, o1, z0, z1, finish, opts)
			local c0, c1 = g.c + g.into * o0, g.c + g.into * o1
			if g.axis == "x" then
				return Kit.box(m, name, a0, math.min(c0, c1), z0, a1, math.max(c0, c1), z1, finish, opts)
			end
			return Kit.box(m, name, math.min(c0, c1), a0, z0, math.max(c0, c1), a1, z1, finish, opts)
		end
		-- at a shared corner the run along y gives way to the other's sill, the run along x to its pocket and blinds
		local inA0, inA1 = corner(g, g.a0), corner(g, g.a1)
		local yRun = g.axis == "y"
		local function trim(a0: number, a1: number, d: number, own: boolean): (number, number)
			return (inA0 and own) and a0 + d or a0, (inA1 and own) and a1 - d or a1
		end
		-- the sill, where nothing stands against the glass
		local holes = {}
		for _, r in covers do
			local near = g.axis == "x" and (g.into > 0 and r[2] or r[4]) or (g.into > 0 and r[1] or r[3])
			if near == g.c then
				table.insert(holes, g.axis == "x" and { r[1], r[3] } or { r[2], r[4] })
			end
		end
		table.sort(holes, function(p, q)
			return p[1] < q[1]
		end)
		local s0, s1 = trim(g.a0, g.a1, sd, yRun)
		for _, h in holes do
			if h[1] > s0 then
				Kit.structural(box("Sill", s0, math.min(h[1], s1), 0, sd, zL, zL + D.UMBRA_SILL_H, F.UmbraFrame))
			end
			s0 = math.max(s0, h[2])
		end
		if s1 > s0 then
			Kit.structural(box("Sill", s0, s1, 0, sd, zL, zL + D.UMBRA_SILL_H, F.UmbraFrame))
		end
		-- the pocket's fascia
		local f0, f1 = trim(g.a0, g.a1, yRun and pd + ft or pd, true)
		Kit.structural(box("BlindPocket", f0, f1, pd, pd + ft, zSoffit - ph, zSoffit, F.UmbraFrame))
		-- the blinds, bay by bay
		local b0, b1 = trim(g.a0, g.a1, pd, not yRun)
		local bays, a = {}, b0
		local k = math.ceil((b0 - G) / Plan.FIN_STEP)
		local mu = G + k * Plan.FIN_STEP
		while mu < b1 do
			if mu - D.MULLION / 2 > a then
				table.insert(bays, { a, mu - D.MULLION / 2 })
			end
			a = mu + D.MULLION / 2
			mu += Plan.FIN_STEP
		end
		if b1 > a then
			table.insert(bays, { a, b1 })
		end
		local zr = zSoffit - ph / 2
		local zb = zSoffit - ph - D.BLIND_DROP
		local o = pd / 2
		for _, bay in bays do
			local p0, p1
			if g.axis == "x" then
				p0, p1 = { bay[1], g.c + g.into * o }, { bay[2], g.c + g.into * o }
			else
				p0, p1 = { g.c + g.into * o, bay[1] }, { g.c + g.into * o, bay[2] }
			end
			Kit.tube(m, "BlindRoll", p0[1], p0[2], zr, p1[1], p1[2], zr, D.BLIND_R, F.Upholstery)
			local t = D.BLIND_T / 2
			box("Blind", bay[1], bay[2], o - t, o + t, zb, zr, F.Upholstery)
			local bh = D.BLIND_BAR / 2
			box("BlindBar", bay[1], bay[2], o - bh, o + bh, zb - D.BLIND_BAR, zb, F.UmbraGold)
		end
	end
	return m
end

-- The gold reveal lines on UMBRA's coffer beams (Plan.UMBRA_COFFERS, item 19) in model m, under the ceiling zC, like
-- the bulkhead's: BRASS_LINE high on each beam's lower edges, BRASS_LINE_D proud of its sides, along both sides
-- between the beams crossing it and across each free end (where a beam stops short of a chandelier or at the
-- coffer field's edge). At a crossing the line along x runs to the beam along y and keeps the corner, and the line
-- along y stops at it, so the two meet flush round every bay's corner.
local function cofferReveals(m: Instance, zC: number)
	local w, d = Plan.UMBRA_COFFER_W / 2, D.BRASS_LINE_D
	local z0 = zC - D.COFFER_D
	local z1 = z0 + D.BRASS_LINE
	local alongX, alongY = {}, {}
	for _, c in Plan.UMBRA_COFFERS do
		if c[2] == c[4] then
			table.insert(alongX, { c[1], c[2] - w, c[3], c[2] + w })
		else
			table.insert(alongY, { c[1] - w, c[2], c[1] + w, c[4] })
		end
	end
	local function lines(q, holes)
		for _, r in Surfaces.minus(q, holes) do
			Kit.box(m, "CofferReveal", r[1], r[2], z0, r[3], r[4], z1, F.UmbraGold, { decor = true })
		end
	end
	local held = {}
	for _, b in alongX do
		lines({ b[1], b[2] - d, b[3], b[2] }, alongY)
		lines({ b[1], b[4], b[3], b[4] + d }, alongY)
		lines({ b[1] - d, b[2] - d, b[1], b[4] + d }, alongY)
		lines({ b[3], b[2] - d, b[3] + d, b[4] + d }, alongY)
		table.insert(held, { b[1] - d, b[2] - d, b[3] + d, b[4] + d })
	end
	for _, b in alongY do
		lines({ b[1] - d, b[2], b[1], b[4] }, held)
		lines({ b[3], b[2], b[3] + d, b[4] }, held)
		lines({ b[1] - d, b[2] - d, b[3] + d, b[2] }, held)
		lines({ b[1] - d, b[4], b[3] + d, b[4] + d }, held)
	end
	return m
end

return {
	UMBRA_SEATING = UMBRA_SEATING,
	UMBRA_BOOTH = UMBRA_BOOTH,
	bookcases = bookcases,
	umbraDoorCasing = umbraDoorCasing,
	umbraDoorHardware = umbraDoorHardware,
	banquettes = banquettes,
	clusterSeats = clusterSeats,
	underChandelier = underChandelier,
	isCardTable = isCardTable,
	clusterSeatFinishes = clusterSeatFinishes,
	umbraTables = umbraTables,
	umbraWalls = umbraWalls,
	clubSeat = clubSeat,
	clubTable = clubTable,
	cardTable = cardTable,
	umbraPiano = umbraPiano,
	libraryRuns = libraryRuns,
	hintShelf = hintShelf,
	shelfGlow = shelfGlow,
	glazingDetail = glazingDetail,
	cofferReveals = cofferReveals,
}
