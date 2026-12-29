--!strict
-- The lower floor's bars and communal counter (split from Build/init): zones Lower.Bar, Lower.Communal and
-- Lower.BarLounge, and the bar and booth layouts the club, UMBRA and the props read. Owned by the Build's owner
-- (studio/build).
--   ZonesLowerBars.seatGroups()                     shared grouping rules for communal grills and tablet seats
--   ZonesLowerBars.zones: Common.Registry               its part of Build.ZONES; Build/init merges it
--   ZonesLowerBars.lowerBars(): { Bar, Service, Umbra }  the three bars; lowerBar(f, name, b) builds one
--   ZonesLowerBars.barStools(b), barTabletAt(b)          a bar's stool centres and its tablet place's CFrame
--   ZonesLowerBars.communal(), communalSections(C)       the communal counter and its grill sections
--   ZonesLowerBars.booth(x0, y0), vipTablePlaces(x0)     a U booth's rect and a VIP booth table's two places
--   ZonesLowerBars.hwaDuct()                             the communal duct's layout
--   ZonesLowerBars.HWA_LOUNGE, NOOK_CHAIR, HWA_LOW_TABLE the lounge seating's finishes
-- Types: Bar, BarDetail, Communal, CommunalRow, Section, Duct.
-- ModuleScript at ServerStorage.DalbitBuild.Build.ZonesLowerBars. Mirror of studio/build/Build/ZonesLowerBars.luau in the project
-- folder.
local Kit = require("../Kit")
local BuildNames = require("../BuildNames")
local Club = require("./Club")
local Fitout = require("./Fitout")
local Furniture = require("./Furniture")
local Props = require("./Props")
local Surfaces = require("./Surfaces")
local Common = require("./Common")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, rect, zL, ALL_SIDES, OPPOSITE, FACING, HWA_STOOL, HWA_STATIONS, HWA_DUCT_FINISH, HWA_LOUVRE_FINISH, CLUB_STOOL, UMBRA_STOOL, CLUB_STATIONS =
	Common.F,
	Common.rect,
	Common.zL,
	Common.ALL_SIDES,
	Common.OPPOSITE,
	Common.FACING,
	Common.HWA_STOOL,
	Common.HWA_STATIONS,
	Common.HWA_DUCT_FINISH,
	Common.HWA_LOUVRE_FINISH,
	Common.CLUB_STOOL,
	Common.UMBRA_STOOL,
	Common.CLUB_STATIONS

type Rect = Common.Rect
type Point = Common.Point
type Finish = Common.Finish
type SeatGroups = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.SeatGroups))

-- A lower bar's detailed counter (Fitout.barCounter), under-bar (Fitout.underBar), beer tower and rail bottles.
export type BarDetail = {
	counter: { [string]: Finish },
	underBar: { [string]: Finish },
	stations: { string },
	tower: { steel: Finish, mat: Finish, handles: { Finish } },
	railBottles: { Finish },
}
-- One of the lower floor's three bars (lowerBars).
export type Bar = {
	counter: Rect,
	front: string,
	finish: Finish,
	edge: string,
	line: Finish?,
	rail: Finish,
	tablet: string?,
	stools: { number },
	seat: Finish,
	post: Finish,
	back: Rect,
	wall: string,
	backFinish: Finish,
	shelf: Finish?,
	glow: Finish,
	glowLight: string,
	bottles: { Finish },
	detail: BarDetail?,
	stoolKind: string?,
	stoolFinishes: { [string]: Finish }?,
	stoolOpts: { back: boolean?, joinery: Finish?, swivel: boolean? }?,
	backOpts: { mirrors: { mirror: Finish, frame: Finish }?, underGlow: Finish? },
}
-- One row of the communal counter's stools: its side, sign (-1 south, +1 north), edge (the counter's long side it
-- sits along) and the stools' centres.
export type CommunalRow = { side: string, sign: number, edge: number, stools: { Point } }
-- The communal counter (communal).
export type Communal = { counter: Rect, zTop: number, zGrate: number, trench: Rect, rows: { CommunalRow } }
-- A communal grill section (communalSections).
export type Section = { key: string, members: { { number } }, lo: number, hi: number, x0: number, x1: number }
-- The communal duct (hwaDuct).
export type Duct = {
	rect: Rect,
	zCeil: number,
	zUnder: number,
	louvres: { Rect },
	downlights: { Point },
	holes: { Rect },
	joints: { number },
}

local Zones: Common.Registry = { Lower = {} }

-- The lower floor's three bars, each: its counter (rect) with the front on side `front`, the
-- counter's finish, `edge` (the Fitout.block option, "brass" or "led", on the front's top edge),
-- `line` (the brass line's finish, default Brass) and the foot rail's finish; stools along the
-- front at `stools` (plan positions along it), with their seat and post finishes; the back-bar
-- (rect), the wall side it stands against, its finish, its shelves' finish (default its finish) and
-- its strips' finish; and the two bottle finishes on it, in turn. The glass bar's bottles are
-- opaque: it is glass on three sides, and Roblox does not draw a transparent part behind Glass.
-- tablet: its menu place (phase 6b2, a Kit.Bars.Places entry's), whose first group's tablet place stands on its counter.
local function lowerBars(): { Bar: Bar, Service: Bar, Umbra: Bar }
	return {
		Bar = {
			counter = rect(Plan.BAR_COUNTER),
			front = "N",
			finish = P.Walnut,
			edge = "brass",
			rail = P.Brass,
			tablet = "GlassBar",
			stools = Plan.BAR_STOOLS,
			seat = F.LowerSeat,
			post = P.Hood,
			back = rect(Plan.BACK_BAR),
			wall = "S",
			backFinish = P.Walnut,
			glow = P.Glow,
			glowLight = "BackBar",
			bottles = { F.BarSoju, F.BarBrown },
			-- phase 5c2: the C2 front with a brass edge line, the C3 under-bar (opaque ice and speed-rail bottles), a
			-- beer tower, the detailed stools with backs (C8), mirrors in the back-bar (C5)
			detail = {
				counter = { body = P.Walnut, top = F.HwaTop, bumper = F.HwaSeat, kick = F.HwaTrim },
				underBar = { steel = P.Stainless, mat = F.HwaPiping, ice = F.BarIce },
				stations = HWA_STATIONS,
				tower = { steel = P.Stainless, mat = F.HwaPiping, handles = { F.LowerSeat, F.HwaTrim } },
				railBottles = { F.BarSoju, F.BarBrown },
			},
			stoolKind = "counter",
			stoolFinishes = HWA_STOOL,
			stoolOpts = { back = true, joinery = F.HwaJoinery, swivel = true },
			backOpts = { mirrors = { mirror = F.HwaMirror, frame = F.HwaTrim } },
		},
		Service = {
			counter = rect(Plan.SERVICE_BAR),
			front = "E",
			finish = F.ClubFurniture,
			edge = "led",
			tablet = "Eclipse",
			rail = F.ClubTrim,
			stools = Plan.SERVICE_STOOLS,
			seat = F.ClubFurniture,
			post = P.Hood,
			back = rect(Plan.SERVICE_BACK),
			wall = "W",
			backFinish = F.ClubFurniture,
			glow = P.LedWhite,
			glowLight = "BackBarLed",
			bottles = { P.SojuGlass, P.BrownGlass },
			-- phase 5c1: the C2 front and C3 under-bar (Fitout.barCounter, Fitout.underBar), a beer tower on the
			-- top's staff half, the detailed backless stools (C8), the back-bar's under-glow
			detail = {
				counter = {
					body = F.ClubFurniture,
					top = F.ClubTop,
					bumper = F.ClubSeat,
					kick = F.ClubTrim,
					led = P.LedWhite,
				},
				underBar = { steel = F.ClubSteel, mat = F.ClubPiping, ice = F.ClubIce },
				stations = CLUB_STATIONS,
				tower = { steel = F.ClubSteel, mat = F.ClubPiping, handles = { F.ClubFixture, P.Ceramic } },
				railBottles = F.ClubBottles,
			},
			stoolKind = "bar",
			stoolFinishes = CLUB_STOOL,
			backOpts = { underGlow = P.LedWhite },
		},
		Umbra = {
			counter = rect(Plan.UMBRA_BAR),
			front = "S",
			finish = P.BlackStone,
			edge = "brass",
			line = F.UmbraGold,
			tablet = "Umbra",
			rail = F.UmbraGold,
			stools = Plan.UMBRA_STOOLS,
			seat = F.UmbraSeat,
			post = F.UmbraFrame,
			back = rect(Plan.UMBRA_BACK),
			wall = "N",
			backFinish = F.UmbraFrame,
			shelf = P.Walnut,
			glow = P.Glow,
			glowLight = "BackBar",
			bottles = { P.SojuGlass, P.BrownGlass },
			-- phase 5c2: the C2 front in dark stone with a teal bumper and a gold edge line and kick, the C3 under-bar, a
			-- beer tower, the detailed stools with backs (C8), mirrors in gold frames in the back-bar (C5)
			detail = {
				counter = { body = P.BlackStone, top = P.BlackStone, bumper = F.UmbraSeat, kick = F.UmbraGold },
				underBar = { steel = P.Stainless, mat = P.Hood, ice = P.Crystal },
				stations = CLUB_STATIONS,
				tower = { steel = P.Stainless, mat = P.Hood, handles = { F.UmbraGold, P.Ceramic } },
				railBottles = { P.SojuGlass, P.BrownGlass },
			},
			stoolKind = "counter",
			stoolFinishes = UMBRA_STOOL,
			stoolOpts = { back = true, swivel = true },
			backOpts = { mirrors = { mirror = F.UmbraMirror, frame = F.UmbraGold } },
		},
	}
end

-- The stool centres {x, y} of bar b: BAR_STOOL_SET out from its counter's front, at its stools.
local function barStools(b: Bar): { Point }
	local r, set, out = b.counter, Plan.BAR_STOOL_SET, {}
	for _, a in b.stools do
		if b.front == "N" then
			table.insert(out, { a, r[4] + set })
		elseif b.front == "S" then
			table.insert(out, { a, r[2] - set })
		elseif b.front == "E" then
			table.insert(out, { r[3] + set, a })
		else
			table.insert(out, { r[1] - set, a })
		end
	end
	return out
end

-- The bar of Kit.Bars.Places whose menu place is `place`.
local function barPlace(place: string)
	for _, bar in Kit.Bars.Places do
		if bar.place == place then
			return bar
		end
	end
	error("barPlace: no bar " .. tostring(place) .. " in Kit.Bars.Places")
end

-- The world CFrame of bar b's tablet place (b.tablet), or nil for a bar with none: on the counter's top in the middle
-- of its length, the tablet's inset (Kit.Food.Table.TabletInset) in from the front, turned as the stools' sitters
-- face. lowerBar builds the place there and the bar's counter props keep off its footprint (Props.offTablet).
local function barTabletAt(b: Bar): CFrame?
	if not b.tablet then
		return nil
	end
	local r, inset = b.counter, Kit.Food.Table.TabletInset
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local at = ({
		N = { cx, r[4] - inset },
		S = { cx, r[2] + inset },
		E = { r[3] - inset, cy },
		W = { r[1] + inset, cy },
	})[b.front]
	return CFrame.new(Kit.world(at[1], at[2], zL + Plan.COUNTER_Z)) * Kit.yaw(FACING[OPPOSITE[b.front]])
end

-- Bar b (lowerBars): the counter up to COUNTER_Z on a kick all round, its edge line and the foot
-- rail along its front at FOOTREST_Z; the bar stools facing it, their seats' tops at BAR_SEAT_Z;
-- the back-bar against its wall, cabinet to COUNTER_Z, panel to DOOR_H. With b.tablet (phase 6b2,
-- decision 24) its tablet place (Kit.tabletPlace) at barTabletAt; its seats are named once the zones
-- it serves are built (Build.placeSeats).
local function lowerBar(f: Instance, name: string, b: Bar)
	local zTop = zL + Plan.COUNTER_Z
	local m, flush = Kit.chunk(name .. "Counter")
	local d = b.detail
	if d then
		local staff = OPPOSITE[b.front]
		local zWork = Fitout.barCounter(
			m,
			"Counter",
			b.counter,
			b.front,
			zL,
			zTop,
			d.counter,
			{ underBar = true, ledLight = "Led", edge = b.edge }
		)
		Fitout.underBar(m, b.counter, staff, zWork, d.stations, d.underBar)
		-- the beer tower in the middle of the top's staff half, its taps toward the staff
		local r = b.counter
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local q = Fitout.underBarLayout(r, staff, zWork, d.stations).rail
		local tx, ty = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2
		local alongX = b.front == "N" or b.front == "S"
		Club.beerTower(
			m,
			alongX and cx or (tx + cx) / 2,
			alongX and (ty + cy) / 2 or cy,
			zTop,
			Club.SIDE_YAW[staff],
			d.tower
		)
	else
		Fitout.block(
			m,
			"Counter",
			b.counter,
			zL,
			zTop,
			b.finish,
			{ kick = ALL_SIDES, [b.edge] = b.front, lineFinish = b.line }
		)
	end
	Fitout.footRail(m, b.counter, b.front, zL + Plan.FOOTREST_Z, b.rail)
	if b.tablet then
		local bar = barPlace(b.tablet)
		local top = assert(m:FindFirstChild(BuildNames.Pieces.CounterTop), "lowerBar: " .. name .. " has no CounterTop")
		local g = bar.groups[1]
		assert(top:IsA("BasePart"), "lowerBar: expected counter part")
		local foot = assert(barTabletAt(b), "lowerBar: missing tablet foot")
		Kit.tabletPlace({
			part = top,
			foot = top.CFrame:ToObjectSpace(foot),
			place = bar.place,
			key = g.key,
			name = g.name,
			class = Kit.Food.Table.Class.Open,
			surface = g.key,
		})
	end
	flush(f)
	m, flush = Kit.chunk(name .. "Stools")
	for i, c in barStools(b) do
		if b.stoolKind then
			Furniture.stool(
				m,
				"Stool_" .. i,
				c[1],
				c[2],
				FACING[OPPOSITE[b.front]],
				zL,
				zL + Plan.BAR_SEAT_Z,
				b.stoolKind,
				b.stoolFinishes,
				b.stoolOpts
			)
		else
			Furniture.stool(
				m,
				"Stool_" .. i,
				c[1],
				c[2],
				FACING[OPPOSITE[b.front]],
				zL,
				zL + Plan.BAR_SEAT_Z,
				"post",
				{ seat = b.seat, post = b.post }
			)
		end
	end
	flush(f)
	m, flush = Kit.chunk(name .. "BackBar")
	Fitout.backBar(
		m,
		b.back,
		b.wall,
		zL,
		zTop,
		zL + Plan.DOOR_H,
		b.backFinish,
		b.glow,
		b.shelf,
		b.glowLight,
		b.backOpts
	)
	flush(f)
end

-- The communal counter (F19): its rect and top (table height), its ember trench (TRENCH_W wide on
-- the centreline, TRENCH_INSET in from each end) and the grate's top (GRATE_DROP under the counter's), and its two rows
-- of stools, south then north, each {side, sign (-1 south, +1 north), edge (the counter's long side it sits along),
-- stools} with the stools' centres COMMUNAL_STOOL_SET out from that long side, west to east.
local function communal(): Communal
	local c = rect(Plan.COMMUNAL)
	local mid, w = (c[2] + c[4]) / 2, Plan.TRENCH_W / 2
	local zTop = zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	local C: Communal = {
		counter = c,
		zTop = zTop,
		zGrate = zTop - D.GRATE_DROP,
		trench = { c[1] + Plan.TRENCH_INSET, mid - w, c[3] - Plan.TRENCH_INSET, mid + w },
		rows = {},
	}
	for _, row in { { side = "S", sign = -1, edge = c[2] }, { side = "N", sign = 1, edge = c[4] } } do
		local stools: { Point } = {}
		for _, x in Plan.COMMUNAL_STOOLS do
			table.insert(stools, { x, row.edge + row.sign * Plan.COMMUNAL_STOOL_SET })
		end
		table.insert(C.rows, { side = row.side, sign = row.sign, edge = row.edge, stools = stools })
	end
	return C
end

local function seatGroups(): SeatGroups
	local npcs = game:GetService("ServerScriptService"):FindFirstChild(BuildNames.Runtime.Npcs)
	local module = if npcs ~= nil then npcs:FindFirstChild(BuildNames.Runtime.SeatGroups) else nil
	assert(
		module ~= nil and module:IsA("ModuleScript"),
		"seatGroups: no ServerScriptService.DalbitNpcs.SeatGroups (the grill sections are its groups)"
	)
	return require(module) :: SeatGroups
end

-- The communal counter's grill sections (6b1, brief 22 item 7): the NPCs' seat groups at the counter, so a section and
-- a party's group are the same stools. SeatGroups.rows (ServerScriptService.DalbitNpcs.SeatGroups, the one owner of
-- the grouping) over the rows' stools along the counter, Kit.Npc.CommunalRun facing pairs a section, as
-- SeatGroups.scan groups the built Stools_S and Stools_N. Returns the sections west to east, each {key (Kit.Grills
-- Communal key and its number), members ({row, stool} indices into C.rows), x0, x1 (its span along the trench: the
-- trench's ends at the counter's ends, else half way between its end stools and its neighbours')}, and of[row][stool],
-- the stool's section number.
local function communalSections(C: Communal): ({ Section }, { { number } })
	local SeatGroups = seatGroups()
	local positions: { { number } }, of: { { number } } = {}, {}
	for r, row in C.rows do
		positions[r], of[r] = {}, {}
		for i, s in row.stools do
			positions[r][i] = s[1]
		end
	end
	local spans: { { key: string, members: { { number } }, lo: number, hi: number } } = {}
	for k, group in SeatGroups.rows(positions, Kit.Npc.CommunalRun) do
		local lo, hi = math.huge, -math.huge
		for _, ri in group do
			of[ri[1]][ri[2]] = k
			local x = positions[ri[1]][ri[2]]
			lo, hi = math.min(lo, x), math.max(hi, x)
		end
		spans[k] = { key = Kit.Grills.Communal.Key .. k, members = group, lo = lo, hi = hi }
	end
	local t = C.trench
	local sections: { Section } = {}
	for k, s in spans do
		sections[k] = {
			key = s.key,
			members = s.members,
			lo = s.lo,
			hi = s.hi,
			x0 = if k == 1 then t[1] else (spans[k - 1].hi + s.lo) / 2,
			x1 = if k == #spans then t[3] else (s.hi + spans[k + 1].lo) / 2,
		}
	end
	return sections, of
end

-- The free span along the counter between a row's places at its stools i and i + 1: from one place's reach to the
-- next's (Props.placeReach); a diner on the south row faces north, their right hand east, the other way round on
-- the north.
local function communalGap(row: CommunalRow, i: number): (number, number)
	local reach = Props.placeReach()
	local east, west = row.sign < 0 and reach.right or reach.left, row.sign < 0 and reach.left or reach.right
	return row.stools[i][1] + east, row.stools[i + 1][1] - west
end

-- A U booth's square rect with its south-west corner at plan (x0, y0); the lower floor's booths
-- open north, their back arm on the south side.
local function booth(x0: number, y0: number): Rect
	return { x0, y0, x0 + Plan.BOOTH, y0 + Plan.BOOTH }
end
-- A VIP booth's table's two places, plan {x, y} on its middle line across the booth: the champagne tower's
-- (Kit.Bars.Tower.PlaceName, Footprint round) toward the open north end and the bottle service's (Props.bottleService,
-- its tray TRAY_W deep with its rim) toward the back, the table's depth left over shared equally by the three gaps
-- (the table's edge, between them, the table's edge).
local function vipTablePlaces(x0: number): (Point, Point)
	local c = Fitout.boothTable(booth(x0, Plan.VIP_BOOTH_Y), "S")
	local tower, service = Kit.vipTableOffsets()
	return { c[1], c[2] + tower }, { c[1], c[2] - service }
end

-- Glass bar (F13): the walnut counter with its brass line and foot rail, seven stools, the walnut
-- back-bar with its glow strips.
function Zones.Lower.Bar(f)
	lowerBar(f, "Bar", lowerBars().Bar)
end

-- The communal duct (E5, item 21) over HWA_DUCT under the lower ceiling: its louvres (E7, HWA_LOUVRES, each across
-- the duct inside its side skins), the trench downlights' squares (the HWA_DOWN_SEATING points inside it, DOWNLIGHT
-- square), all left open in its underside (holes); its joints midway between each louvre and the next downlight
-- along it, so no collar crosses a louvre or a downlight;
-- zUnder, its underside's height (Kit.Detail.HWA_DUCT_UNDER), in which the downlights' rings sit flush
-- (Fitout.downlight at zUnder + DOWNLIGHT_H).
local function hwaDuct(): Duct
	local r, sk, h = rect(Plan.HWA_DUCT), D.DUCT_SKIN, D.DOWNLIGHT / 2
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local duct: Duct = {
		rect = r,
		zCeil = Plan.Z_LOWER_CEIL,
		zUnder = D.HWA_DUCT_UNDER,
		louvres = {},
		downlights = {},
		holes = {},
		joints = {},
	}
	for _, c in Plan.HWA_DOWN_SEATING do
		if c[1] > r[1] and c[1] < r[3] and c[2] > r[2] and c[2] < r[4] then
			table.insert(duct.downlights, c)
			table.insert(duct.holes, { c[1] - h, c[2] - h, c[1] + h, c[2] + h })
		end
	end
	for _, q in Plan.HWA_LOUVRES do
		local l = alongX and { q[1], r[2] + sk, q[3], r[4] - sk } or { r[1] + sk, q[2], r[3] - sk, q[4] }
		table.insert(duct.louvres, l)
		table.insert(duct.holes, l)
		-- the louvre's far end along the duct, and the near edge of the first downlight opening beyond it
		local e, nextLight = alongX and q[3] or q[4], math.huge
		for _, c in duct.downlights do
			local a = (alongX and c[1] or c[2]) - h
			if a > e then
				nextLight = math.min(nextLight, a)
			end
		end
		if nextLight < math.huge then
			table.insert(duct.joints, (e + nextLight) / 2)
		end
	end
	table.sort(duct.joints)
	return duct
end

-- A built stool's one Seat.
local function stoolSeat(stool: Instance): Instance
	local found: Instance? = nil
	for _, d in stool:GetDescendants() do
		if d:IsA("Seat") then
			assert(not found, "stoolSeat: more than one Seat in " .. stool.Name)
			found = d
		end
	end
	return assert(found, "stoolSeat: no Seat in " .. stool.Name)
end

-- The communal trench's grill sections (6b1, brief 22 item 7; communalSections, Kit.Grills): per section a Model named
-- by its key in the Grills chunk, carrying the section's grill top as SizzleAt (as a grill table's model does:
-- Kit.world of the section's mid x, the trench's mid y and the counter's top, the grate GRATE_DROP under it), so that
-- Build.sizzle gives it a sizzle carrier and fader (no smoke: the trench has downdraft extraction only, F19); in it an
-- invisible Part over the grate (Transparency 1, no collisions, touches, queries or shadow) from the grate bars' bottom
-- to their top (the cooking plane), the section's span along the trench and the trench's width across, named and keyed
-- by its key, tagged and sized as a trench grill; its tablet's place (TabletAt): on the first row's (the south's)
-- counter edge, the foot's south face on the edge, in the free span (communalGap) west of the section's last stool on
-- that row, between the places, clear of the trench and the slices on the grate; turned as the row's stools, so its
-- screen tips back toward the diners; and its seats: a Folder of ObjectValues, one per Seat of its stools on both rows,
-- named by the row's side and the stool's number, which the Part's Seats ObjectValue names. seats[row][stool]: the
-- built Seats.
local function communalGrills(f: Instance, C: Communal, seats: { { Instance } })
	local G = Kit.Grills
	local t, zg = C.trench, C.zGrate
	local first = C.rows[1]
	local m, flush = Kit.chunk("Grills")
	for _, s in communalSections(C) do
		local section = Kit.chunk(s.key)
		section:SetAttribute(BuildNames.GrillTables.SizzleAt, Kit.world((s.x0 + s.x1) / 2, (t[2] + t[4]) / 2, C.zTop))
		local grill =
			Kit.box(section, s.key, s.x0, t[2], zg - D.GRATE_BAR, s.x1, t[4], zg, P.Invisible, { decor = true })
		grill.CanQuery = false
		grill:AddTag(G.Tag)
		grill:SetAttribute(G.Key, s.key)
		grill:SetAttribute(G.Size, G.Communal.Size)
		local last = 0
		for _, ri in s.members do
			if ri[1] == 1 then
				last = math.max(last, ri[2])
			end
		end
		assert(last > 1, "communalGrills: " .. s.key .. " has no stool on the first row with a place west of it")
		local lo, hi = communalGap(first, last - 1)
		local y = first.edge - first.sign * D.HOST_TABLET_STAND / 2
		grill:SetAttribute(
			G.TabletAt,
			CFrame.new(Kit.world((lo + hi) / 2, y, C.zTop)) * Kit.yaw(FACING[OPPOSITE[first.side]])
		)
		local list = Instance.new("Folder")
		list.Name = G.SeatList
		for _, ri in s.members do
			local v = Instance.new("ObjectValue")
			v.Name = C.rows[ri[1]].side .. "_" .. ri[2]
			v.Value = seats[ri[1]][ri[2]]
			v.Parent = list
		end
		list.Parent = grill
		local ref = Instance.new("ObjectValue")
		ref.Name = G.Seats
		ref.Value = list
		ref.Parent = grill
		section.Parent = m
	end
	flush(f)
end

-- Communal grill (F19, E2, E5, E7): the dark-stone counter at table height, built round its ember trench (no CSG),
-- a brass line along both long faces under its top, the top in the A7 edge profile along them (its lower half set in
-- TOP_EDGE_IN); the trench with its grate, brass rim and downdraft slots, a stainless liner, a raised plate ledge and
-- the cooks' tongs on a rail at each end; the shallow duct over it (hwaDuct; structure, locked by its constructors, its
-- own chunk); a row of low detailed stools with backs along each long side, facing it; the trench's grill sections
-- (communalGrills, their own chunk).
function Zones.Lower.Communal(f)
	local C = communal()
	local m, flush = Kit.chunk("CommunalCounter")
	local c, hole = C.counter, Fitout.trenchHole(C.trench)
	local zU = C.zTop - Plan.TABLE_TOP_T
	local zm = (zU + C.zTop) / 2
	Fitout.block(
		m,
		"Counter",
		c,
		zL,
		zU,
		P.BlackStone,
		{ kick = ALL_SIDES, holes = { hole }, brass = { S = true, N = true }, lineFinish = F.HwaTrim }
	)
	for _, q in Surfaces.minus(c, { hole }) do
		Kit.box(m, BuildNames.Pieces.CounterTop, q[1], q[2], zm, q[3], q[4], C.zTop, F.HwaTop)
	end
	for _, q in Surfaces.minus({ c[1], c[2] + D.TOP_EDGE_IN, c[3], c[4] - D.TOP_EDGE_IN }, { hole }) do
		Kit.box(m, "CounterEdge", q[1], q[2], zU, q[3], q[4], zm, F.HwaTop)
	end
	Fitout.emberTrench(
		m,
		C.trench,
		zL + D.KICK_H,
		C.zTop,
		P.BlackStone,
		{ liner = P.Stainless, ledge = F.HwaTop, hooks = F.HwaTrim }
	)
	flush(f)
	m, flush = Kit.chunk("Duct")
	local duct = hwaDuct()
	local r = duct.rect
	Fitout.duct(m, r[1], r[2], r[3], r[4], duct.zCeil, HWA_DUCT_FINISH, { holes = duct.holes, joints = duct.joints })
	for _, q in duct.louvres do
		Fitout.louvre(m, q, duct.zUnder, HWA_LOUVRE_FINISH)
	end
	flush(f)
	local seats: { { Instance } } = {}
	for ri, row in C.rows do
		m, flush = Kit.chunk("Stools_" .. row.side)
		seats[ri] = {}
		for i, s in row.stools do
			local stool = Furniture.stool(
				m,
				"Stool_" .. i,
				s[1],
				s[2],
				FACING[OPPOSITE[row.side]],
				zL,
				zL + Plan.SEAT_Z,
				"counter",
				HWA_STOOL,
				{ back = true, stretchers = false }
			)
			seats[ri][i] = stoolSeat(stool)
		end
		flush(f)
	end
	communalGrills(f, C, seats)
end

-- HWA lower's lounge seating (phase 5c2): the lounge chairs (A13, A14, A5, A6) in charcoal wool on walnut with brass
-- sabots, cream throws; the reading nook's armchairs in cognac leather; the low tables' A7 tops on walnut legs.
local HWA_LOUNGE = {
	frame = F.LowerSeat,
	seat = F.HwaSeat,
	piping = F.HwaPiping,
	trim = F.HwaTrim,
	throw = F.HwaThrow,
	wear = F.HwaPiping,
}
local NOOK_CHAIR =
	{ frame = F.LowerSeat, seat = F.NookLeather, piping = F.HwaPiping, trim = F.HwaTrim, throw = F.HwaThrow }
local HWA_LOW_TABLE = {
	top = { field = F.HwaTop, border = F.HwaTop, inlay = F.HwaTrim },
	legs = { frame = F.LowerSeat, trim = F.HwaTrim, joinery = F.HwaJoinery },
}

-- The bar lounge's horseshoe booths (brief 20): charcoal wool (HwaSeat) on a walnut plinth (LowerSeat) with brass
-- piping (HwaTrim), round a round dark-stone low table (HWA_LOW_TABLE's top) on a walnut pedestal with brass collars.
local HWA_BOOTH = {
	frame = F.LowerSeat,
	seat = F.HwaSeat,
	piping = F.HwaTrim,
	table = F.LowerSeat,
	top = HWA_LOW_TABLE.top,
	trim = F.HwaTrim,
}

-- Bar lounge (brief 20): per group (LOUNGE_GROUPS) a horseshoe booth (Fitout.horseshoe, HWA_BOOTH) open toward its
-- LOUNGE_BOOTH_OPEN, its seats on one model (one bench to the NPCs' SeatGroups), with its table and brass lamp.
function Zones.Lower.BarLounge(f)
	for i, g in Plan.LOUNGE_GROUPS do
		local m, flush = Kit.chunk("LoungeBooth_" .. g[1] .. "_" .. g[2])
		Fitout.horseshoe(m, g[1], g[2], Plan.LOUNGE_BOOTH_OPEN[i], zL, HWA_BOOTH)
		flush(f)
	end
end

return {
	zones = Zones,
	seatGroups = seatGroups,
	lowerBars = lowerBars,
	barStools = barStools,
	barTabletAt = barTabletAt,
	lowerBar = lowerBar,
	communal = communal,
	communalSections = communalSections,
	booth = booth,
	vipTablePlaces = vipTablePlaces,
	hwaDuct = hwaDuct,
	HWA_LOUNGE = HWA_LOUNGE,
	NOOK_CHAIR = NOOK_CHAIR,
	HWA_LOW_TABLE = HWA_LOW_TABLE,
}
