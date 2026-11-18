--!strict
-- The main floor's props (split from Build/init): Main (Dining, Kitchen, Hall), EastWing (Dining) and Portal
-- (Terrace), and the table settings and numbers the lower floor's props read. Owned by the Build's owner
-- (studio/build).
--   PropZonesMain.props: Common.Registry                its part of Build.PROPS; Build/init merges it
--   PropZonesMain.SOBAN_SETTING                         the soban's setting chunk's name
--   PropZonesMain.lowerNumbers()                        the lower floor's table numbers by setting chunk name
--   PropZonesMain.settings(f, tables, rot, zFloor, seats, opts, numbers)   a table setting on each grill table
-- ModuleScript at ServerStorage.DalbitBuild.Build.PropZonesMain. Mirror of studio/build/Build/PropZonesMain.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local Dining = require("./Dining")
local Fitout = require("./Fitout")
local Furniture = require("./Furniture")
local Hall = require("./Hall")
local HallGear = require("./HallGear")
local Props = require("./Props")
local Service = require("./Service")
local Common = require("./Common")
local ZonesMain = require("./ZonesMain")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, Tables = Common.F, Common.Tables
local kitchenLayout = ZonesMain.kitchenLayout

type Centre = Common.Centre

local PropZones: Common.Registry = { Main = {}, EastWing = {}, Portal = {} }

local SOBAN_SETTING = BuildNames.GrillTables.SobanSetting -- the soban's setting chunk's name (PropZones.Lower.Rooms)

-- The name of the setting chunk of the grill table centred on {tx, ty}.
local function settingName(t: Centre): string
	return "TableSetting_" .. t[1] .. "_" .. t[2]
end

-- The lower floor's table numbers (brief 22 item 33; L2) by setting chunk name, running on from the terrace's (which
-- run on from the main floor's, PropZones.Portal.Terrace). Number order from the plan: HWA's open floor south to
-- north, then the private rooms along their fronts from the south-west, the west rooms' places south to north (the
-- platform room's soban in its place) and the north rooms' west to east. Every lower setting with a number plate
-- (Props.spreadSetting's) is numbered; the communal trench's sections have none.
local function lowerNumbers(): { [string]: number }
	local function sorted(list: { Centre }, k: number): { Centre }
		table.sort(list, function(p, q)
			return p[k] < q[k]
		end)
		return list
	end
	local west: { Centre } = Tables.westRooms()
	local s = Plan.WEST_SOBAN
	table.insert(west, { (s[1] + s[3]) / 2, (s[2] + s[4]) / 2, name = SOBAN_SETTING })
	local out: { [string]: number }, n = {}, Dining.placeCount() + #Tables.terrace()
	for _, run in { sorted(Tables.hwaOpen(), 2), sorted(west, 2), sorted(Tables.northRooms(), 1) } do
		for _, t in run do
			n += 1
			out[t.name or settingName(t)] = n
		end
	end
	return out
end

-- A table setting (Props.tableSetting, with its opts) on each grill table centred on {tx, ty} in `tables`,
-- long axis north-south when `rot`, on the floor zFloor (default the main floor), seating `seats`
-- (Furniture.tableGeometry's default when nil), one chunk each; with `numbers` (lowerNumbers) each with its table
-- number's digits on its number plate (Dining.numberPlate).
local function settings(
	f: Instance,
	tables: { Centre },
	rot: boolean,
	zFloor: number?,
	seats: number?,
	opts: Props.SettingOpts?,
	numbers: { [string]: number }?
)
	for _, t in tables do
		local name = settingName(t)
		local m, flush = Kit.chunk(name)
		Props.tableSetting(
			m,
			Furniture.tableGeometry(t[1], t[2], zFloor or Plan.Z_MAIN, { rot = rot, seats = seats }),
			opts
		)
		if numbers then
			Dining.numberPlate(m, (assert(numbers[name], "settings: no table number for " .. name)))
		end
		flush(f)
	end
end

-- Main-floor dining west of the portal and the east wing: every grill place's setting with its table number, the
-- stations' tableware (Dining.props).
function PropZones.Main.Dining(f)
	Dining.props(f, false)
end

function PropZones.EastWing.Dining(f)
	Dining.props(f, true)
end

-- Terrace: the settings of every terrace grill, the slice's (in Portal) included, as the main
-- floor's (Dining.SETTING), each with its number plate, numbered on from the main floor's
-- indoor grill places.
function PropZones.Portal.Terrace(f)
	local n = Dining.placeCount()
	for _, t in Tables.terrace() do
		local m, flush = Kit.chunk(settingName(t))
		Props.tableSetting(m, Furniture.tableGeometry(t[1], t[2], Plan.Z_MAIN, { rot = true }), Dining.SETTING)
		n += 1
		Dining.numberPlate(m, n)
		flush(f)
	end
	-- the drinks cart's (Service.cartLayout): in each fridge, on its base and its shelf, CART_FRIDGE_ROWS rows of
	-- bottles along it, soju glass in the north one and white makgeolli in the south; on the guest side's south end a
	-- tray of CART_GLASSES upturned tumblers; between the stools a napkin box and a utensil box along the counter; none
	-- on the tablet place's footprint (Props.offTablet)
	local L = Service.cartLayout()
	local m, flush = Kit.chunk("CartBottles")
	for _, fr in L.fridges do
		local inside = Fitout.vitrineLayout(fr.rect, fr.back, Plan.Z_MAIN, L.zUnder, L.fridgeOpts)
		local q = inside.rect
		local rows = D.CART_FRIDGE_ROWS
		local levels = { inside.zFloor }
		for _, z in inside.shelves do
			table.insert(levels, z)
		end
		local count = math.max(1, math.floor((q[3] - q[1]) / D.CASE_BOTTLE_PITCH))
		for _, z in levels do
			for k = 1, rows do
				-- row k of rows across the fridge's depth (plan y), along its width (plan x)
				local yA = q[2] + (k - 1) * (q[4] - q[2]) / rows
				for _, p in Props.row({ q[1], yA, q[3], yA + (q[4] - q[2]) / rows }, count) do
					Props.bottle(m, p[1], p[2], z, fr.soju and F.BarSoju or P.Ceramic)
				end
			end
		end
	end
	flush(f)
	m, flush = Kit.chunk("CartWare")
	local at = Service.cartTabletAt(L)
	local cc, e = Plan.CART_COUNTER, D.CART_EDGE
	local g = D.CART_GLASS_TRAY / 2
	local gx, gy = cc[1] + e + g, cc[2] + e + g
	Props.offTablet(m, at, function(p)
		local zt = Props.tray(p, gx, gy, L.zTop, D.CART_GLASS_TRAY, D.CART_GLASS_TRAY, 0)
		for _, q in Props.row({ gx - g, gy - g / 2, gx + g, gy + g / 2 }, D.CART_GLASSES) do
			Props.tumbler(p, q[1], q[2], zt)
		end
	end)
	local mid = (L.stools[1][2] + L.stools[#L.stools][2]) / 2
	local xw = cc[1] + e + D.NAPKIN_W
	Props.offTablet(m, at, function(p)
		Props.napkinBox(p, xw, mid - D.NAPKIN_L, L.zTop, 90)
	end)
	Props.offTablet(m, at, function(p)
		Props.utensilBox(p, xw, mid + D.UTENSIL_BOX_L, L.zTop, 90)
	end)
	flush(f)
end

-- Hall: the DJ's two players, mixer, cables and headphones on the console (Build/HallGear); the host desk's top, the meat
-- fridge's trays, the coffee bar's kit, the wine wall's bottles, the lotus and the vases
-- (Build/Hall).
function PropZones.Main.Hall(f)
	HallGear.build(f)
	Hall.props(f)
end

-- Kitchen (kitchenLayout), one chunk per object: on the first range two pans side by side along
-- the line on its burners, on the second two steaming stockpots (H6), on each griddle a pan and two
-- meat slices (beef on the first, pork on the last), pan handles toward the cook (east); on the
-- butcher block a cut of each meat (H5); on each dish rack stack plate stacks (H4); in the cooking
-- line's south bay a utensil crock and seasoning tins, in its north bay a tray of food and tongs;
-- along the pass between the gantry's posts and the printer gastronorm trays of food with bowl
-- stacks at both ends; the pantry (H3) on the wall shelves: onggi jars of gochujang and doenjang
-- along the lower one, rice sacks and seasoning tins on the upper one; in the butcher case trays
-- of beef and pork cuts on its floor in front of the shelf and on the shelf.
function PropZones.Main.Kitchen(f)
	local K = kitchenLayout()
	local zTop = K.zTop
	local foods = { P.Beef, P.Pork, P.Greens, P.Kimchi }
	local function food(i: number)
		return foods[(i - 1) % #foods + 1]
	end
	local zPlate = zTop - D.RECESS -- appliance plates (Fitout.appliance)
	local zBurner = zPlate + D.RANGE_BURNER_H -- a range's burners (Service.lineFittings)
	for i, u in K.units do
		local m, flush = Kit.chunk(u.name .. "_" .. i)
		local p = u.plate
		local px = (p[1] + p[3]) / 2
		local ys = Props.spread(p[2], p[4], 2)
		if u.stock then
			for _, y in ys do
				Service.stockpot(m, px, y, zBurner)
			end
		elseif u.name == "Range" then
			for _, y in ys do
				Props.pan(m, px, y, zBurner, 0)
			end
		else
			Props.pan(m, px, ys[1], zPlate, 0)
			for j, x in Props.spread(p[1], p[3], 2) do
				Props.slice(m, x, ys[2], zPlate, Props.alternate(j) * D.CUT_YAW, i == 1 and P.Beef or P.Pork)
			end
		end
		flush(f)
	end
	local block = K.block
	local m, flush = Kit.chunk("ButcherBlockCuts")
	local zb = zTop + D.BUTCHER_BLOCK_H
	local by = (block[2] + block[4]) / 2
	for j, x in Props.spread(block[1], block[3], 2) do
		Props.cut(m, x, by, zb, Props.alternate(j) * D.CUT_YAW, j == 1 and P.Beef or P.Pork)
	end
	flush(f)
	m, flush = Kit.chunk("DishRackPlates")
	local zr = zTop + D.DISH_RACK_STACK * D.DISH_RACK_H
	for _, r in K.racks do
		for _, c in Props.row(r, D.DISH_PLATE_STACKS) do
			Props.plateStack(m, c[1], c[2], zr)
		end
	end
	flush(f)
	local line = K.line
	local lx = (line[1] + line[3]) / 2
	m, flush = Kit.chunk("LineTools_South")
	for i, y in Props.spread(line[2], K.a0, D.LINE_TOOL_CELLS) do
		if i == 1 then
			Props.crock(m, lx, y, zTop)
		else
			Props.tin(m, lx, y, zTop)
		end
	end
	flush(f)
	m, flush = Kit.chunk("LineTools_North")
	local ys = Props.spread(K.a1, line[4], 2)
	Props.gastronorm(m, lx, ys[1], zTop, 90, P.Greens)
	Props.tongs(m, lx, ys[2], zTop, 90)
	flush(f)
	m, flush = Kit.chunk("PassService")
	local pass = K.pass
	local service = { pass[1] + D.GANTRY_IN + D.GANTRY_W, pass[2], K.printer[1] - D.PRINTER_GAP, pass[4] }
	local slots, yaw = Props.row(service, D.PASS_SLOTS)
	for i, c in slots do
		if i <= D.PASS_BOWL_SLOTS or i > #slots - D.PASS_BOWL_SLOTS then
			Props.bowlStack(m, c[1], c[2], zTop)
		else
			Props.gastronorm(m, c[1], c[2], zTop, yaw, food(i))
		end
	end
	flush(f)
	local lower, upper = K.shelves[1], K.shelves[2]
	m, flush = Kit.chunk("Pantry_Jars")
	for _, c in Props.row(lower.rect, D.PANTRY_JARS) do
		Props.onggi(m, c[1], c[2], lower.z1, D.PANTRY_JAR_R, D.PANTRY_JAR_H)
	end
	flush(f)
	m, flush = Kit.chunk("Pantry_Sacks")
	local r = upper.rect
	local mid = (r[2] + r[4]) / 2
	for _, c in Props.row({ r[1], r[2], r[3], mid }, D.RICE_SACKS) do
		Service.riceSack(m, c[1], c[2], upper.z1)
	end
	for _, c in Props.row({ r[1], mid, r[3], r[4] }, D.PANTRY_TINS) do
		Props.tin(m, c[1], c[2], upper.z1)
	end
	flush(f)
	local case = Fitout.caseLayout(K.butcher, K.butcherFront, K.zCase, K.zWall)
	for _, level in
		{
			{ name = "Floor", rect = case.floor, z = case.zFloor },
			{ name = "Shelf", rect = case.shelf, z = case.zShelf },
		}
	do
		m, flush = Kit.chunk("Butcher" .. level.name)
		local trays, tyaw = Props.row(level.rect, D.BUTCHER_TRAYS)
		for i, c in trays do
			local zt = Props.tray(m, c[1], c[2], level.z, D.BUTCHER_TRAY_L, D.BUTCHER_TRAY_D, tyaw)
			local sx, sy = D.BUTCHER_TRAY_L, D.BUTCHER_TRAY_D
			if tyaw ~= 0 then
				sx, sy = sy, sx
			end
			for j, cc in Props.row(Props.rect(c[1], c[2], sx, sy), D.CUTS_PER_TRAY) do
				Props.cut(
					m,
					cc[1],
					cc[2],
					zt,
					tyaw + Props.alternate(j) * D.CUT_YAW,
					Props.alternate(i) < 0 and P.Beef or P.Pork
				)
			end
		end
		flush(f)
	end
end

return {
	props = PropZones,
	SOBAN_SETTING = SOBAN_SETTING,
	lowerNumbers = lowerNumbers,
	settings = settings,
}
