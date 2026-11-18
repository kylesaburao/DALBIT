--!strict
-- The lower floor's props (split from Build/init): Lower (Bar, Communal, BarLounge, Nook, HwaExtras, HwaDecor, Rooms,
-- HwaOpen, Eclipse, Umbra). Owned by the Build's owner (studio/build).
--   PropZonesLower.props: Common.Registry   its part of Build.PROPS; Build/init merges it
-- ModuleScript at ServerStorage.DalbitBuild.Build.PropZonesLower. Mirror of studio/build/Build/PropZonesLower.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local Club = require("./Club")
local Dining = require("./Dining")
local Fitout = require("./Fitout")
local Props = require("./Props")
local Walls = require("./Walls")
local Common = require("./Common")
local Systems = require("./Systems")
local ZonesLowerBars = require("./ZonesLowerBars")
local ZonesLowerHwa = require("./ZonesLowerHwa")
local ZonesClub = require("./ZonesClub")
local UmbraParts = require("./UmbraParts")
local PropZonesMain = require("./PropZonesMain")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, DOOR_SWING, inMullions, Tables, zL, OPPOSITE, FACING, ROOM_SEATS, WEST_SOBAN =
	Common.F,
	Common.DOOR_SWING,
	Common.inMullions,
	Common.Tables,
	Common.zL,
	Common.OPPOSITE,
	Common.FACING,
	Common.ROOM_SEATS,
	Common.WEST_SOBAN
local vipLevels = Systems.vipLevels
local lowerBars, barStools, barTabletAt, communal, communalSections, vipTablePlaces =
	ZonesLowerBars.lowerBars,
	ZonesLowerBars.barStools,
	ZonesLowerBars.barTabletAt,
	ZonesLowerBars.communal,
	ZonesLowerBars.communalSections,
	ZonesLowerBars.vipTablePlaces
local restroomRoom, hwaShelves, shelvingTop =
	ZonesLowerHwa.restroomRoom, ZonesLowerHwa.hwaShelves, ZonesLowerHwa.shelvingTop
local champagneWall, loungeFloor, clubTeaLights =
	ZonesClub.champagneWall, ZonesClub.loungeFloor, ZonesClub.clubTeaLights
local bookcases, umbraTables, umbraWalls, libraryRuns, hintShelf =
	UmbraParts.bookcases, UmbraParts.umbraTables, UmbraParts.umbraWalls, UmbraParts.libraryRuns, UmbraParts.hintShelf
local SOBAN_SETTING, lowerNumbers, settings =
	PropZonesMain.SOBAN_SETTING, PropZonesMain.lowerNumbers, PropZonesMain.settings

type Bar = ZonesLowerBars.Bar
type Vitrine = Common.Vitrine
type Finish = Common.Finish

local PropZones: Common.Registry = { Lower = {} }

-- Bottles along every level of bar b's back-bar (Fitout.backBarLayout), its two kinds in turn.
local function backBarBottles(f: Instance, name: string, b: Bar)
	local L = Fitout.backBarLayout(b.back, b.wall, zL + Plan.COUNTER_Z, zL + Plan.DOOR_H)
	for i, level in L.levels do
		local m, flush = Kit.chunk(name .. "Bottles_" .. i)
		for j, c in Props.row(level.rect, D.BACK_BAR_BOTTLES) do
			Props.bottle(m, c[1], c[2], level.z, Props.alternate(j) < 0 and b.bottles[1] or b.bottles[2])
		end
		flush(f)
	end
end

-- Two tumblers on the square table of half-side h centred on (x, y) at z, along plan x, half way
-- from its centre to each edge.
local function glassPair(m: Instance, x: number, y: number, z: number, h: number)
	for _, s in { -1, 1 } do
		Props.tumbler(m, x + s * h / 2, y, z)
	end
end

-- A bar's under-bar props (Fitout.underBarLayout; ECLIPSE's service bar, the glass bar): SPEED_BOTTLES bottles
-- (detail.railBottles in turn) standing in each station's stretch of the speed rail; per station: on a mat a shaker
-- and two jiggers (in the under-bar's steel); in a garnish tray GARNISH_CELLS fills (kimchi red, greens, onion white
-- and pork pink in turn); on the washer's rack RACK_GLASSES tumblers.
local function underBarProps(f: Instance, b: Bar)
	local d = assert(b.detail, "underBarProps: a bar without its under-bar")
	local staff = OPPOSITE[b.front]
	local L = Fitout.underBarLayout(b.counter, staff, Fitout.barWorkZ(zL + Plan.COUNTER_Z), d.stations)
	local m, flush = Kit.chunk("UnderBar")
	local zWork = Fitout.barWorkZ(zL + Plan.COUNTER_Z)
	local alongX = staff == "N" or staff == "S"
	local q = L.rail
	local fills = { P.Kimchi, P.Greens, P.Ceramic, P.Pork }
	local k = 0
	for _, c in L.cells do
		local r = c.rect
		local a0, a1 = alongX and r[1] or r[2], alongX and r[3] or r[4]
		for _, a in Props.spread(a0, a1, D.SPEED_BOTTLES) do
			k += 1
			local x, y = alongX and a or (q[1] + q[3]) / 2, alongX and (q[2] + q[4]) / 2 or a
			Props.bottle(m, x, y, L.zRail + D.SPEED_RAIL_T, d.railBottles[(k - 1) % #d.railBottles + 1])
		end
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		if c.kind == "mat" then
			local z = zWork + 2 * D.MAT_T
			local s = (a1 - a0) / 2 / 2
			Props.shaker(m, alongX and cx - s or cx, alongX and cy or cy - s, z)
			for _, o in { 0, s } do
				Props.jigger(m, alongX and cx + o or cx, alongX and cy or cy + o, z, d.underBar.steel)
			end
		elseif c.kind == "garnish" then
			for j, a in Props.spread(a0, a1, D.GARNISH_CELLS) do
				local w = (a1 - a0) / D.GARNISH_CELLS - D.SEAM_W
				local dpt = (alongX and r[4] - r[2] or r[3] - r[1]) - D.SEAM_W
				Props.block(
					m,
					"Garnish",
					alongX and a or cx,
					alongX and cy or a,
					zWork + D.GN_H - D.FOOD_H,
					alongX and w or dpt,
					alongX and dpt or w,
					D.FOOD_H + D.FOOD_H,
					0,
					fills[(j - 1) % #fills + 1]
				)
			end
		elseif c.kind == "washer" then
			for _, a in Props.spread(a0, a1, D.RACK_GLASSES) do
				Props.tumbler(m, alongX and a or cx, alongX and cy or a, zWork + D.RACK_T)
			end
		end
	end
	flush(f)
end

-- Glass bar: opaque bottles on the back-bar; the under-bar's props (underBarProps); shakers and ice tongs in turn
-- along the counter; a tasting flight (E4) along the front PLATE_EDGE in from its face before the FLIGHT_AT-th stool
-- from each end; none on its tablet place's footprint (Props.offTablet). Nothing transparent: the bar is glass on three
-- sides.
function PropZones.Lower.Bar(f)
	local b = lowerBars().Bar
	backBarBottles(f, "BackBar", b)
	underBarProps(f, b)
	local tablet = barTabletAt(b)
	local m, flush = Kit.chunk("Flights")
	local stools = barStools(b)
	-- the glass bar's front is its north side (lowerBars)
	local y = b.counter[4] - D.PLATE_EDGE - D.FLIGHT_CUP_R - D.SETTING_GAP
	for _, i in { D.FLIGHT_AT, #stools + 1 - D.FLIGHT_AT } do
		Props.offTablet(m, tablet, function(p)
			Props.flight(p, stools[i][1], y, zL + Plan.COUNTER_Z, 0)
		end)
	end
	flush(f)
	m, flush = Kit.chunk("BarTools")
	local z = zL + Plan.COUNTER_Z
	local cells, yaw = Props.row(b.counter, 2 * D.BAR_TOOL_SETS)
	for i, c in cells do
		Props.offTablet(m, tablet, function(p)
			if Props.alternate(i) < 0 then
				Props.shaker(p, c[1], c[2], z)
			else
				Props.tongs(p, c[1], c[2], z, yaw)
			end
		end)
	end
	flush(f)
end

-- Build into a scratch Model with build(scratch), then move its pieces into m, each marked as a piece of grill key's
-- empty setting (Kit.Grills.SettingOf; the food runtime's Setting hides them while a party sits there).
local function settingOf(m: Instance, key: string, build: (scratch: Model) -> ())
	local scratch = Instance.new("Model")
	build(scratch)
	for _, piece in scratch:GetChildren() do
		piece:SetAttribute(Kit.Grills.SettingOf, key)
		piece.Parent = m
	end
	scratch:Destroy()
end

-- Communal counter: at each stool its place (Props.places: plate, rice bowl, spoon, chopsticks on a rest, water cup),
-- an empty counter's cutlery set (no food or drink: the diners' centre and their orders bring those). Every place is
-- its stool's grill section's empty setting (settingOf, communalSections).
function PropZones.Lower.Communal(f)
	local C = communal()
	local c, z = C.counter, C.zTop
	local sections, of = communalSections(C)
	for r, row in C.rows do
		local m, flush = Kit.chunk("Settings_" .. row.side)
		local sign = row.sign
		local g = {
			cx = (c[1] + c[3]) / 2,
			cy = (c[2] + c[4]) / 2,
			along = { 1, 0 },
			depth = c[4] - c[2],
			zTop = z,
			places = {},
		}
		for i, s in row.stools do
			settingOf(m, sections[of[r][i]].key, function(into)
				g.places = { { a = s[1] - g.cx, sign = sign } }
				Props.places(into, g)
			end)
		end
		flush(f)
	end
end

-- A tea light (B9) in HWA lower: a brass holder, a cream candle, a warm glow for its flame.
local function hwaTeaLight(m: Instance, x: number, y: number, z: number)
	Props.teaLight(m, x, y, z, F.HwaTrim, P.Ceramic, P.Glow)
end

-- Bar lounge: on each booth's round table (Fitout.horseshoeLayout) a soju bottle in the middle and a tumbler toward
-- each seat, half way to the table's edge (B4); a tea light (B9) and a standing menu card (B6) on the lamp's circle
-- (LAMP_INSET in from the edge) at the seams either side of the middle seat, across the table from the lamp, the card
-- facing the opening.
function PropZones.Lower.BarLounge(f)
	local z = zL + Plan.LOUNGE_TABLE_H
	local h = Plan.LOUNGE_BOOTH_TABLE_R / 2
	local c = Plan.LOUNGE_BOOTH_TABLE_R - D.LAMP_INSET
	for i, g in Plan.LOUNGE_GROUPS do
		local L = Fitout.horseshoeLayout(g[1], g[2], Plan.LOUNGE_BOOTH_OPEN[i])
		local function on(r: number, a: number): (number, number)
			return g[1] + r * math.cos(math.rad(a)), g[2] + r * math.sin(math.rad(a))
		end
		local m, flush = Kit.chunk("Drinks_" .. g[1] .. "_" .. g[2])
		Props.bottle(m, g[1], g[2], z, P.SojuGlass)
		for _, s in L.seats do
			local x, y = on(h, s.angle)
			Props.tumbler(m, x, y, z)
		end
		-- the middle seat's seams: half a seat's turn either side of the banquette's middle
		local far = (L.a0 + L.a1) / 2
		local x, y = on(c, far - L.per / 2)
		hwaTeaLight(m, x, y, z)
		x, y = on(c, far + L.per / 2)
		-- facing the opening: a card facing east (plan direction 0) turned by the opening's direction
		Props.menuCard(m, x, y, z, FACING.E + L.open)
		flush(f)
	end
end

-- The levels of a case's inside L (Fitout.vitrineLayout): its floor, then each shelf's top.
local function caseLevels(L: Vitrine): { number }
	local out = { L.zFloor }
	for _, z in L.shelves do
		table.insert(out, z)
	end
	return out
end

-- Centres along the long axis of a case's inside L, about `pitch` apart: {x, y} each.
local function caseRow(L: Vitrine, pitch: number): { { number } }
	local q = L.rect
	return (Props.row(q, math.max(1, math.floor(math.max(q[3] - q[1], q[4] - q[2]) / pitch))))
end

-- A small onggi jar (ONGGI_SMALL of a big one) in the Onggi glaze, standing on z.
local function smallOnggi(m: Instance, x: number, y: number, z: number): number
	return Props.onggi(m, x, y, z, D.ONGGI_R * D.ONGGI_SMALL, D.ONGGI_H * D.ONGGI_SMALL, F.Onggi)
end

-- A kimchi jar: a small onggi's size in kimchi with a matte black lid, opaque.
local function kimchiJar(m: Instance, x: number, y: number, z: number): number
	local r, h = D.ONGGI_R * D.ONGGI_SMALL, D.ONGGI_H * D.ONGGI_SMALL
	local zl = Props.disc(m, "KimchiJar", x, y, z, r, h - D.ONGGI_LID_H, P.Kimchi)
	return Props.disc(m, "KimchiJarLid", x, y, zl, r, D.ONGGI_LID_H, P.Hood)
end

-- The UMBRA-door nook: in the glass case, on its floor and each shelf, a row of small onggi jars, bowl stacks and
-- brown decanters in turn, opaque behind the glass; on the reading side table, two books lying one on the other and
-- a tea light.
function PropZones.Lower.Nook(f)
	local m, flush = Kit.chunk("CaseCeramics")
	local L = Fitout.vitrineLayout(Plan.NOOK_DISPLAYS[1], "E", zL, zL + D.VITRINE_H, { shelves = D.FRIDGE_SHELVES })
	local kinds = {
		smallOnggi,
		Props.bowlStack,
		function(mm, x, y, z)
			return Props.decanter(mm, x, y, z, F.BarBrown)
		end,
	}
	for _, z in caseLevels(L) do
		for i, p in caseRow(L, D.PROP_PITCH) do
			kinds[(i - 1) % #kinds + 1](m, p[1], p[2], z)
		end
	end
	flush(f)
	m, flush = Kit.chunk("SideTable")
	local x, y = Plan.NOOK_READING[1] - D.FLOOR_LAMP_BASE / 2, Plan.NOOK_READING[2]
	local z = zL + Plan.LOUNGE_TABLE_H
	for i = 1, D.SIDE_TABLE_BOOKS do
		z = Props.block(m, "Book", x, y, z, D.BOOK_H, D.BOOK_D, D.BOOK_W, (i - 1) * D.MENU_YAW, F.Books[i])
	end
	hwaTeaLight(m, x - D.NOOK_SIDE_HALF / 2, y + D.NOOK_SIDE_HALF / 2, zL + Plan.LOUNGE_TABLE_H)
	flush(f)
end

-- HWA lower's extras: in the aging cabinet AGING_CUTS cuts on each rail, beef and pork fat caps in turn, each on a
-- hook; in the soju fridge, on its floor and each shelf, a row of bottles, soju glass and white makgeolli in turn; in
-- the kimchi fridge rows of kimchi jars; on the wall shelving, per bay, the bottom board a big onggi jar each
-- 2 PROP_PITCH, the next small jars, the next bowl stacks each 2 PROP_PITCH, the next a row of books over half the bay,
-- and the boards above kept bare.
function PropZones.Lower.HwaExtras(f)
	local m, flush = Kit.chunk("AgingCuts")
	local L = Fitout.vitrineLayout(Plan.AGING_CABINET, "N", zL, zL + D.VITRINE_H, { rails = D.AGING_RAILS })
	local k = 0
	for _, q in L.rails do
		local alongX = q[2] == q[4]
		for _, a in Props.spread(alongX and q[1] or q[2], alongX and q[3] or q[4], D.AGING_CUTS) do
			local x, y = alongX and a or q[1], alongX and q[2] or a
			local zh = q[5] - D.AGING_HOOK
			Props.block(m, "Hook", x, y, zh, D.HOOK_POST, D.HOOK_POST, D.AGING_HOOK, 0, P.Stainless)
			k += 1
			Props.block(
				m,
				"HangingCut",
				x,
				y,
				zh - D.AGING_CUT_H,
				D.AGING_CUT_W,
				D.AGING_CUT_D,
				D.AGING_CUT_H,
				alongX and 0 or 90,
				k % 2 == 1 and P.Beef or P.Pork
			)
		end
	end
	flush(f)
	m, flush = Kit.chunk("SojuBottles")
	L = Fitout.vitrineLayout(Plan.SOJU_FRIDGE, "N", zL, zL + D.VITRINE_H, { shelves = D.FRIDGE_SHELVES })
	for _, z in caseLevels(L) do
		for i, p in caseRow(L, D.CASE_BOTTLE_PITCH) do
			Props.bottle(m, p[1], p[2], z, i % 2 == 1 and F.BarSoju or P.Ceramic)
		end
	end
	flush(f)
	m, flush = Kit.chunk("KimchiJars")
	L = Fitout.vitrineLayout(Plan.KIMCHI_FRIDGE, "E", zL, zL + D.VITRINE_H, { shelves = D.FRIDGE_SHELVES })
	for _, z in caseLevels(L) do
		for _, p in caseRow(L, D.PROP_PITCH) do
			kimchiJar(m, p[1], p[2], z)
		end
	end
	flush(f)
	local z1 = shelvingTop()
	for i, s in hwaShelves() do
		m, flush = Kit.chunk("ShelfProps_" .. i)
		local S = Fitout.wallShelvesLayout(s.a0, s.a1, zL, z1, { depth = Plan.HWA_SHELF_D })
		local across = s.c + s.out * S.depth / 2
		local yaw = s.axis == "x" and 0 or 90
		local function at(a: number): (number, number)
			if s.axis == "x" then
				return a, across
			end
			return across, a
		end
		local function fit(b0: number, b1: number, w: number): { number }
			return Props.spread(b0, b1, math.max(1, math.floor((b1 - b0) / w)))
		end
		for _, bay in S.bays do
			local b0, b1 = bay[1], bay[2]
			local zs = S.boards
			for _, a in fit(b0, b1, 2 * D.PROP_PITCH) do
				local x, y = at(a)
				Props.onggi(m, x, y, zs[1], D.ONGGI_R, D.ONGGI_H, F.Onggi)
			end
			for _, a in fit(b0, b1, D.PROP_PITCH) do
				local x, y = at(a)
				smallOnggi(m, x, y, zs[2])
			end
			for _, a in fit(b0, b1, 2 * D.PROP_PITCH) do
				local x, y = at(a)
				Props.bowlStack(m, x, y, zs[3])
			end
			for n, a in fit(b0, (b0 + b1) / 2, D.BOOK_W) do
				local x, y = at(a)
				Props.book(
					m,
					x,
					y,
					zs[4],
					D.BOOK_H - (n - 1) % D.BOOK_SIZES * D.BOOK_DROP,
					yaw,
					F.Books[(n - 1) % #F.Books + 1]
				)
			end
		end
		flush(f)
	end
end

-- HWA lower's decor (brief 21): on the west nook's library shelving, per bay, every board a row of books over most of
-- the bay and an onggi jar at its end; on the tea soban a tray with a celadon teapot and a cup at each cushion; a tea
-- light on each standing high-top and each of B2's corner tables.
function PropZones.Lower.HwaDecor(f)
	for i, r in Plan.WEST_NOOK_SHELVES do
		local m, flush = Kit.chunk("LibraryBooks_" .. i)
		local S = Fitout.wallShelvesLayout(r[1], r[3], zL, shelvingTop(), { depth = Plan.HWA_SHELF_D })
		local y = r[2] + Plan.HWA_SHELF_D / 2
		for _, lv in S.levels do
			local b0, b1 = lv.b0, lv.b1
			local jar = b1 - D.PROP_PITCH / 2
			local end0 = jar - D.PROP_PITCH / 2
			for n, a in Props.spread(b0, end0, math.max(1, math.floor((end0 - b0) / D.BOOK_W))) do
				Props.book(
					m,
					a,
					y,
					lv.z,
					D.BOOK_H - (n - 1) % D.BOOK_SIZES * D.BOOK_DROP,
					FACING.N,
					F.Books[(n - 1) % #F.Books + 1]
				)
			end
			smallOnggi(m, jar, y, lv.z)
		end
		flush(f)
	end
	local m, flush = Kit.chunk("TeaSet")
	local g = Fitout.sobanGeometry(Plan.TEA_SOBAN, zL + Plan.TEA_ALCOVE_RISE)
	Props.tray(m, g.cx, g.cy, g.zTop, D.TEA_TRAY, D.TEA_TRAY, 0)
	Props.onggi(m, g.cx, g.cy, g.zTop + D.TRAY_T, D.TEAPOT_R, D.TEAPOT_H, P.Celadon)
	for _, c in Plan.TEA_CUSHIONS do
		local dx = c[1] < g.cx and 1 or -1
		Props.waterCup(m, c[1] + dx * (Plan.FLOOR_CUSHION / 2 + D.TEA_CUP_IN), c[2], g.zTop)
	end
	flush(f)
	m, flush = Kit.chunk("DecorTeaLights")
	for _, t in Plan.WEST_NOOK_TABLES do
		hwaTeaLight(m, t[1], t[2], zL + Plan.COUNTER_Z)
	end
	for _, c in Plan.COL_CROSS_CORNERS do
		hwaTeaLight(m, (c[1] + c[3]) / 2, (c[2] + c[4]) / 2, zL + Plan.SEAT_Z + D.WRAP_TABLE_RISE + D.INLAY_STEP)
	end
	flush(f)
end

-- Private rooms: the full spread (B1, B4, B6-B8) on every table and the soban (on the platform), each with its table
-- number (lowerNumbers), and a framed picture (F5) ROOM_ART_W wide at the middle of each room's side wall over the
-- seated heads: a north room's west wall, a west room's south wall; none in the restroom room.
function PropZones.Lower.Rooms(f)
	local spread, numbers = { spread = true }, lowerNumbers()
	settings(f, Tables.northRooms(), false, zL, ROOM_SEATS, spread, numbers)
	settings(f, Tables.westRooms(), true, zL, ROOM_SEATS, spread, numbers)
	-- the soban's setting, marked as its grill's (keyed by the soban chunk's name, as the food runtime keys a grill
	-- table by its model's): it stands too far from the soban for the runtime's nearest-chunk match
	local m, flush = Kit.chunk(SOBAN_SETTING)
	settingOf(m, WEST_SOBAN, function(scratch)
		Props.tableSetting(scratch, Fitout.sobanGeometry(Plan.WEST_SOBAN, zL + Plan.WEST_PLATFORM_RISE), spread)
	end)
	Dining.numberPlate(m, (assert(numbers[SOBAN_SETTING], "PropZones.Lower.Rooms: no table number for the soban")))
	flush(f)
	local rw, wi, h = Plan.ROOM_WALL, Plan.LOWER_WALL[2], D.ROOM_ART_W / 2
	local z0, art = zL + D.ROOM_ART_Z, { frame = F.ScreenFrame, canvas = F.Upholstery }
	for i, r in Plan.NORTH_ROOMS do
		m, flush = Kit.chunk("NorthRoom" .. i .. "_Art")
		local a = (Plan.NORTH_ROOM_Y + rw + Plan.PLATE - wi) / 2
		Props.frame(m, "y", a - h, a + h, r[1] + rw, 1, z0, z0 + D.ROOM_ART_H, art)
		flush(f)
	end
	for i, r in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			m, flush = Kit.chunk("WestRoom" .. i .. "_Art")
			local a = (wi + Plan.WEST_ROOM_X - rw) / 2
			Props.frame(m, "x", a - h, a + h, r[1] + rw, 1, z0, z0 + D.ROOM_ART_H, art)
			flush(f)
		end
	end
end

-- HWA lower's open floor: the full spread on both tables, each with its table number (lowerNumbers).
function PropZones.Lower.HwaOpen(f)
	settings(f, Tables.hwaOpen(), false, zL, ROOM_SEATS, { spread = true }, lowerNumbers())
end

-- ECLIPSE's service back-bar (phase 5c1): on the cabinet top a glass rack (RACK_GLASSES tumblers) at each end
-- and an ice trough with champagne in the middle; on every shelf level BACK_BAR_BOTTLES bottles in mixed glass
-- (Kit.Finish.ClubBottles in turn) and shapes (round, square spirit, champagne in turn).
local function clubBackBarProps(f: Instance, b: Bar)
	local L = Fitout.backBarLayout(b.back, b.wall, zL + Plan.COUNTER_Z, zL + Plan.DOOR_H)
	local bottles = F.ClubBottles
	for i, level in L.levels do
		local m, flush = Kit.chunk("ServiceBackBar_" .. i)
		if i == 1 then
			local cells, yaw = Props.row(level.rect, D.RACK_GLASSES)
			local r = level.rect
			local depth = math.min(r[3] - r[1], r[4] - r[2])
			for _, k in { 1, #cells } do
				local c = cells[k]
				local z =
					Props.block(m, "GlassRack", c[1], c[2], level.z, D.PANEL_W / 2, depth, D.RACK_T, yaw, F.ClubPiping)
				for _, a in Props.spread(-D.PANEL_W / 2 / 2, D.PANEL_W / 2 / 2, D.RACK_GLASSES / 2) do
					for _, s in { -1, 1 } do
						local ox, oy = yaw == 0 and a or s * depth / 2 / 2, yaw == 0 and s * depth / 2 / 2 or a
						Props.tumbler(m, c[1] + ox, c[2] + oy, z)
					end
				end
			end
			local mid = cells[#cells // 2 + 1]
			local zt = Props.block(m, "IceTrough", mid[1], mid[2], level.z, D.PANEL_W, depth, D.GN_H, yaw, F.ClubSteel)
			Props.block(m, "Ice", mid[1], mid[2], zt, D.PANEL_W - D.SEAM_W, depth - D.SEAM_W, D.FOOD_H, yaw, F.ClubIce)
			for _, a in Props.spread(-D.PANEL_W / 2, D.PANEL_W / 2, D.BUCKET_BOTTLES + 1) do
				Props.champagne(
					m,
					mid[1] + (yaw == 0 and a or 0),
					mid[2] + (yaw == 0 and 0 or a),
					level.z + D.FOOT_H,
					P.SojuGlass,
					F.ClubTrim
				)
			end
		else
			for j, c in Props.row(level.rect, D.BACK_BAR_BOTTLES) do
				local glass = bottles[(j - 1) % #bottles + 1]
				-- round, square spirit, champagne in turn (the cap and the foil ClubTrim; a round bottle has neither)
				local shape = (i + j) % 3
				if shape == 0 then
					Props.bottle(m, c[1], c[2], level.z, glass)
				elseif shape == 1 then
					Props.spirit(m, c[1], c[2], level.z, glass, F.ClubTrim)
				else
					Props.champagne(m, c[1], c[2], level.z, glass, F.ClubTrim)
				end
			end
		end
		flush(f)
	end
end

-- ECLIPSE: the club DJ's gear along the console (north-south, Club.djGear); the service back-bar (mixed
-- bottles, glass racks, an ice trough) and its under-bar (bottles in the speed rail, tools, garnish, glasses);
-- bottle service on each VIP booth's table (Props.bottleService); champagne on every cell of the champagne
-- wall; the tea lights (clubTeaLights): one on every cocktail table, two on each coffee table and one at each
-- VIP rail stool; tickets, a tip jar and a card reader on the coat check.
function PropZones.Lower.Eclipse(f)
	local m, flush = Kit.chunk("DjGear")
	Club.djGear(m, Club.djGearSite())
	flush(f)
	local service = lowerBars().Service
	clubBackBarProps(f, service)
	underBarProps(f, service)
	local zt = vipLevels() + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	local bottleService = {
		tray = F.ClubFurniture,
		rim = F.ClubTrim,
		bucket = F.ClubSteel,
		ice = F.ClubIce,
		glass = P.SojuGlass,
		foil = F.ClubTrim,
		tip = F.ClubLens,
		flute = P.Glass,
	}
	for _, x0 in Plan.VIP_BOOTH_X do
		m, flush = Kit.chunk("BottleService_" .. x0)
		local tower, t = vipTablePlaces(x0)
		Props.offFootprint(m, CFrame.new(Kit.world(tower[1], tower[2], zt)), Kit.Bars.Tower.Footprint, function(p)
			Props.bottleService(p, t[1], t[2], zt, bottleService)
		end)
		flush(f)
	end
	m, flush = Kit.chunk("Champagne")
	for _, s in Club.bottleWallSpots(champagneWall()) do
		Props.champagne(m, s[1], s[2], s[3], P.SojuGlass, F.ClubTrim)
	end
	flush(f)
	local zTop = zL + Plan.COUNTER_Z
	m, flush = Kit.chunk("TeaLights")
	local zLow = zL + Plan.LOUNGE_TABLE_H
	for _, run in Plan.CLUB_BANQUETTE_TABLES do
		for _, t in run do
			for _, q in clubTeaLights("cocktail", t) do
				Props.teaLight(m, q[1], q[2], zLow, P.Glass, P.Ceramic, F.ClubLens)
			end
		end
	end
	local zLg = loungeFloor() + Plan.LOUNGE_TABLE_H
	for _, g in Plan.CLUB_SOFA_GROUPS do
		for _, q in clubTeaLights("coffee", g) do
			Props.teaLight(m, q[1], q[2], zLg, P.Glass, P.Ceramic, F.ClubLens)
		end
	end
	local zv = vipLevels() + Plan.COUNTER_Z
	for i, t in Plan.VIP_RAIL_TABLE do
		for _, q in clubTeaLights("rail", t, i) do
			Props.teaLight(m, q[1], q[2], zv, P.Glass, P.Ceramic, F.ClubLens)
		end
	end
	flush(f)
	-- the coat check's counter: tickets, the tip jar and the card reader in thirds along it
	m, flush = Kit.chunk("CoatCheckProps")
	local cc = Plan.COAT_CHECK
	local cy = (cc[2] + cc[4]) / 2
	local items = {
		function(x)
			local z = zTop
			for _ = 1, D.TICKETS do
				z = Props.block(m, "Ticket", x, cy, z, D.TICKET_L, D.TICKET_W, D.TICKET_T, 0, P.Ceramic)
			end
		end,
		function(x)
			Props.disc(m, "TipJar", x, cy, zTop, D.JAR_R, D.JAR_H, P.Glass)
			Props.disc(m, "Coins", x, cy, zTop + D.FOOT_H, D.JAR_R - D.FOOT_H, D.FOOD_H, F.ClubTrim)
		end,
		function(x)
			local zr = Props.block(m, "CardReader", x, cy, zTop, D.READER_W, D.READER_D, D.READER_H, 0, F.ClubFixture)
			Props.block(
				m,
				"ReaderScreen",
				x,
				cy + D.READER_D / 2 / 2,
				zr,
				D.READER_W - D.SEAM_W,
				D.READER_D / 2 / 2,
				D.FOOT_H,
				0,
				F.ClubLens
			)
		end,
	}
	for i, x in Props.spread(cc[1], cc[3], #items) do
		items[i](x)
	end
	flush(f)
end

-- A salon hang (F5) in model m on wall line l {x0, y0, x1, y1} (Plan.UMBRA_ART), on UMBRA's wall face `face`
-- (umbraWalls), from a0 to a1 along it and between z0 and z1: columns about ART_PITCH wide, each two gold frames
-- (Props.frame) ART_GAP apart and in from the column's and the band's edges, the lower one ART_SPLIT of the band
-- high in one column and the rest in the next, in turn; canvases from `canvases` in turn.
local function salonHang(
	m: Instance,
	face: UmbraParts.Wall,
	a0: number,
	a1: number,
	z0: number,
	z1: number,
	canvases: { Finish }
)
	local g = D.ART_GAP
	local n = math.max(1, math.round((a1 - a0) / D.ART_PITCH))
	local col = (a1 - a0) / n
	local k = 0
	for i = 1, n do
		local b0, b1 = a0 + (i - 1) * col + g / 2, a0 + i * col - g / 2
		local share = Props.alternate(i) < 0 and D.ART_SPLIT or 1 - D.ART_SPLIT
		local zs = z0 + share * (z1 - z0)
		for _, band in { { z0 + g / 2, zs - g / 2 }, { zs + g / 2, z1 - g / 2 } } do
			k += 1
			Props.frame(
				m,
				face.axis,
				b0,
				b1,
				face.c,
				face.out,
				band[1],
				band[2],
				{ frame = F.UmbraGold, canvas = canvases[(k - 1) % #canvases + 1] }
			)
		end
	end
	return m
end

-- UMBRA: bottles on the back-bar; the under-bar's props (underBarProps); a tumbler on the bar in front of each stool, a
-- quarter of the counter's depth in from its front; shakers and gold jiggers in turn along the counter's middle
-- (BAR_TOOL_SETS of each); none of the counter's on its tablet place's footprint (Props.offTablet); on every table
-- (umbraTables) a gold fringe lamp in the middle, a tumbler pair either side of it along plan x and a tea light in
-- glass half way to its north edge; menus half way to a booth table's south edge; cards and chips on the card table,
-- half way to its north and south edges, the deck in place of the tea light; the gramophone on its console, facing the
-- room; in the humidor (Fitout.vitrineLayout) decanters and cigar boxes; books on the library's levels
-- (Fitout.wallShelvesLayout); the salon hang in gold frames on the art lines (Plan.UMBRA_ART) between the doors' head
-- height and the bulkhead, the partition's line clear of the library's end; books on every level of both bookcases,
-- BOOKS from alternate ends, tones from Kit.Finish.Books in turn, heights stepping down BOOK_DROP over BOOK_SIZES, on
-- the HWA leaf the first book of the lit level (hintShelf) the F8 lever, a Part "Lever" with an "Opens" attribute
-- naming the leaf. The books are built closed in the leaf's frame and parked with it; an ObjectValue "Carry" in the
-- leaf points the DoorSwing script at them.
function PropZones.Lower.Umbra(f)
	local b = lowerBars().Umbra
	backBarBottles(f, "BackBar", b)
	underBarProps(f, b)
	local tablet = barTabletAt(b)
	local m, flush = Kit.chunk("BarTumblers")
	local r = b.counter
	local y = r[2] + (r[4] - r[2]) / 2 / 2
	for _, s in barStools(b) do
		Props.offTablet(m, tablet, function(p)
			Props.tumbler(p, s[1], y, zL + Plan.COUNTER_Z)
		end)
	end
	flush(f)
	m, flush = Kit.chunk("BarTools")
	local tools = Props.row(r, 2 * D.BAR_TOOL_SETS)
	for i, c in tools do
		Props.offTablet(m, tablet, function(p)
			if Props.alternate(i) < 0 then
				Props.shaker(p, c[1], c[2], zL + Plan.COUNTER_Z)
			else
				Props.jigger(p, c[1], c[2], zL + Plan.COUNTER_Z, F.UmbraGold)
			end
		end)
	end
	flush(f)
	for i, t in umbraTables() do
		m, flush = Kit.chunk("TableTop_" .. i)
		Fitout.lamp(m, t[1], t[2], t[3], F.UmbraGold, { kind = "fringe" })
		glassPair(m, t[1], t[2], t[3], t[4])
		if t.kind == "card" then
			Props.cards(m, t[1], t[2] + t[4] / 2, t[3], 0)
			Props.chips(m, t[1], t[2] - t[4] / 2, t[3], 0, { P.Ceramic, F.UmbraFrame, F.UmbraGold })
		else
			Props.teaLight(m, t[1], t[2] + t[4] / 2, t[3], P.Glass, P.Ceramic, P.Glow)
		end
		if t.kind == "booth" then
			Props.menus(m, t[1], t[2] - t[4] / 2, t[3])
		end
		flush(f)
	end
	local zSoffit = Plan.Z_LOWER_CEIL - D.UMBRA_SOFFIT_DROP
	local console = inMullions(Plan.UMBRA_GRAMOPHONE)
	m, flush = Kit.chunk("Gramophone")
	-- facing west into the room: Props' yaws are plan angles, a quarter turn on from FACING's
	Props.gramophone(
		m,
		(console[1] + console[3]) / 2,
		(console[2] + console[4]) / 2,
		zL + D.SIDEBOARD_H,
		FACING.W + 90,
		{ body = P.Walnut, trim = F.UmbraGold, record = F.UmbraFrame }
	)
	flush(f)
	-- the humidor: on its floor and each shelf a row of brown decanters and cigar boxes in turn, opaque behind its glass
	m, flush = Kit.chunk("HumidorProps")
	local H = Fitout.vitrineLayout(Plan.UMBRA_HUMIDOR, "N", zL, zL + Plan.DOOR_H, { shelves = D.HUMIDOR_SHELVES })
	for _, z in caseLevels(H) do
		for i, p in caseRow(H, D.PROP_PITCH) do
			if Props.alternate(i) < 0 then
				Props.decanter(m, p[1], p[2], z, F.BarBrown)
			else
				Props.cigarBox(m, p[1], p[2], z, 0, F.UmbraGold)
			end
		end
	end
	flush(f)
	-- the library: on every level of every bay, BOOKS from alternate ends, as on the bookcases
	local iw = Plan.INT_X + Plan.INT_WALL
	local k = 0
	for i, run in libraryRuns() do
		m, flush = Kit.chunk("LibraryBooks_" .. i)
		local S = Fitout.wallShelvesLayout(run[1], run[2], zL, zSoffit, { depth = Plan.UMBRA_LIBRARY_D })
		local x = iw + S.depth / 2
		for li, lv in S.levels do
			for j = 1, D.BOOKS do
				local o = (j - 1) * D.BOOK_W + D.BOOK_W / 2
				k += 1
				Props.book(
					m,
					x,
					Props.alternate(li) < 0 and lv.b0 + o or lv.b1 - o,
					lv.z,
					D.BOOK_H - ((j - 1) % D.BOOK_SIZES) * D.BOOK_DROP,
					90,
					F.Books[(k - 1) % #F.Books + 1]
				)
			end
		end
		flush(f)
	end
	m, flush = Kit.chunk("Art")
	local canvases = { F.Upholstery, F.UmbraSeat, P.Walnut, F.UmbraFrame }
	local lb = Plan.UMBRA_LIBRARY
	for _, l in Plan.UMBRA_ART do
		local axis = l[2] == l[4] and "x" or "y"
		local c = axis == "x" and l[2] or l[1]
		for _, face in umbraWalls() do
			if face.axis == axis and face.c == c then
				local a0, a1 = axis == "x" and l[1] or l[2], axis == "x" and l[3] or l[4]
				if axis == "x" and lb[4] == c then
					a0 = math.max(a0, lb[3])
				end
				a1 = math.min(a1, face.a1)
				salonHang(m, face, a0, a1, zL + Plan.DOOR_H + D.ART_GAP, zSoffit - D.ART_GAP, canvases)
			end
		end
	end
	flush(f)
	for _, bc in bookcases() do
		local L = Fitout.bookcaseLayout(bc.r, bc.face, zL, zL + Plan.DOOR_H)
		local books, flushBooks = Kit.chunk(bc.name .. "_Books")
		local bw = L.between
		local alongX = bc.face == "S" or bc.face == "N"
		local a0, a1 = alongX and bw[1] or bw[2], alongX and bw[3] or bw[4]
		local across = alongX and (bw[2] + bw[4]) / 2 or (bw[1] + bw[3]) / 2
		local yaw = alongX and 0 or 90
		local nb = 0
		for li, z in L.levels do
			for j = 1, D.BOOKS do
				local o = (j - 1) * D.BOOK_W + D.BOOK_W / 2
				local a = Props.alternate(li) < 0 and a0 + o or a1 - o
				local h = D.BOOK_H - ((j - 1) % D.BOOK_SIZES) * D.BOOK_DROP
				nb += 1
				local finish = F.Books[(nb - 1) % #F.Books + 1]
				if bc.hint and li == hintShelf(L) and j == 1 then
					-- the lever: built on its own, then named and moved in with the others
					local one = Instance.new("Model")
					Props.book(one, alongX and a or across, alongX and across or a, z, h, yaw, finish)
					local lever = assert(
						one:FindFirstChildWhichIsA("BasePart"),
						"PropZones.Lower.Umbra: a lever book with no part"
					)
					lever.Name = "Lever"
					lever:SetAttribute(BuildNames.Doors.Opens, bc.name)
					lever.Parent = books
					one:Destroy()
				else
					Props.book(books, alongX and a or across, alongX and across or a, z, h, yaw, finish)
				end
			end
		end
		Walls.park(books, bc.hinge[1], bc.hinge[2], DOOR_SWING)
		local leaf = assert(f.Parent, "PropZones.Lower.Umbra: props outside their zone"):FindFirstChild(bc.name)
		if leaf then
			local carry = Instance.new("ObjectValue")
			carry.Name = BuildNames.Doors.Carry
			carry.Value = books
			carry.Parent = leaf
		end
		flushBooks(f)
	end
end

return {
	props = PropZones,
}
