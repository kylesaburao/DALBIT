--!strict
-- The Building's systems (split from Build/init): its part of Build.SYSTEMS, each system's builder by name
-- (Structure, Core, Stair, Envelope, Room, Main, Portal, EastWing, Lower, Lighting, Spawn; Sound is Sound's), and the
-- helpers the fit-out reads. Owned by the Build's owner (studio/build).
--   Systems.systems: { [system]: Common.Builder }   Build/init merges it into its system registry
--   Systems.terraceGrill(f, gy)                     a terrace grill table at (TERRACE_X, gy) with its seating
--   Systems.cabana(f, cy)                           a cabana at (CABANA_X, cy) and its dressing
--   Systems.vipLevels(): (number, number)           the VIP ledge's top and its rail's top
--   Systems.barNorthLine()                          the glass bar's north glass line and its glassLine options
-- ModuleScript at ServerStorage.DalbitBuild.Build.Systems. Mirror of studio/build/Build/Systems.luau in the project
-- folder.
local Kit = require("../Kit")
local Club = require("./Club")
local Core = require("./Core")
local Dining = require("./Dining")
local Facade = require("./Facade")
local Furniture = require("./Furniture")
local GroundHall = require("./GroundHall")
local Raft = require("./Raft")
local Room = require("./Room")
local Service = require("./Service")
local Stair = require("./Stair")
local Structure = require("./Structure")
local Surfaces = require("./Surfaces")
local Walls = require("./Walls")
local Common = require("./Common")

local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail
local F, G, PLATE, rect, columnLabel, DOOR_SWING, FLUSH_LEAF, MULLION_IN, tintedLines =
	Common.F,
	Common.G,
	Common.PLATE,
	Common.rect,
	Common.columnLabel,
	Common.DOOR_SWING,
	Common.FLUSH_LEAF,
	Common.MULLION_IN,
	Common.tintedLines

type Builder = Common.Builder
type Rect = Common.Rect
type Finish = Common.Finish

local Systems: { [string]: Builder } = {}

-- With Kit.Room.Built the decks and the main slab stand behind the cladding's keep-out (Kit.Room.CladIn in from the
-- plate's edge, clad by Systems.Room), with no edge bands of their own, and the slab's ledge strips run on to the plate
-- edge over the cladding; without it the decks' bodies stand RECESS in from banded edges and the slab runs to the edge.
function Systems.Structure(f)
	local built = Kit.Room.Built
	local r = D.RECESS
	local inset = if built then Kit.Room.CladIn else r
	local inner = { inset, inset, PLATE - inset, PLATE - inset }
	local edges: { Structure.Edge } = if built
		then {}
		else {
			{ name = "EdgeSouth", axis = "x", c = 0, a0 = 0, a1 = PLATE, outward = -1, corners = "through" },
			{ name = "EdgeNorth", axis = "x", c = PLATE, a0 = 0, a1 = PLATE, outward = 1, corners = "through" },
			{ name = "EdgeWest", axis = "y", c = 0, a0 = r, a1 = PLATE - r, outward = -1, corners = "butt" },
			{ name = "EdgeEast", axis = "y", c = PLATE, a0 = r, a1 = PLATE - r, outward = 1, corners = "butt" },
		}
	-- the deck below carries the finishes FINISH_T under the datum, and drops under the pit and the lounge
	local below: { Structure.Body } = {}
	for _, b in Surfaces.minus(inner, { Plan.DANCE, Plan.CLUB_LOUNGE }) do
		local body: Structure.Body = { "Body", b, Plan.Z_LOWER - D.FINISH_T }
		table.insert(below, body)
	end
	local underPit: Structure.Body = { "BodyUnderPit", rect(Plan.DANCE), Plan.Z_LOWER - Plan.PIT_DEPTH - D.FINISH_T }
	table.insert(below, underPit)
	-- and under ECLIPSE's sunken sofa lounge
	local underLounge: Structure.Body =
		{ "BodyUnderLounge", rect(Plan.CLUB_LOUNGE), Plan.Z_LOWER - Plan.CLUB_LOUNGE_DROP - D.FINISH_T }
	table.insert(below, underLounge)
	Structure.deck(f, "MegaDeckBelow", below, Plan.Z_DECK_BOT, Plan.Z_LOWER, edges)
	local above: { Structure.Body } = { { "Body", inner } }
	Structure.deck(f, "MegaDeckAbove", above, Plan.Z_SOFFIT, Plan.Z_DECK_TOP, edges)
	-- the slab stops at the stair void, and under each water channel it is recessed to the
	-- bottom of the channel's basin
	local holes = { Plan.VOID }
	for _, ch in Plan.CHANNELS do
		table.insert(holes, ch)
	end
	local bodies: { Structure.Body } = {}
	for _, b in Surfaces.minus(if built then inner else { 0, 0, PLATE, PLATE }, holes) do
		local body: Structure.Body = { "Slab", b }
		table.insert(bodies, body)
	end
	local zBasin = Plan.Z_MAIN - Plan.CHANNEL_DROP - D.BASIN_D
	for _, ch in Plan.CHANNELS do
		local body: Structure.Body = { "Slab_ChannelRecess", rect(ch), zBasin }
		table.insert(bodies, body)
	end
	local x1, w = Plan.PORTAL_X1, PLATE - G
	local strips: { Structure.Body } = {
		{ "FacadeLedge_S", { 0, 0, Plan.INT_X, G } },
		{ "FacadeLedge_N", { 0, w, Plan.INT_X, PLATE } },
		{ "FacadeLedge_W", { 0, G, G, w } },
		{ "FacadeLedge_WingS", { x1, 0, PLATE, G } },
		{ "FacadeLedge_WingN", { x1, w, PLATE, PLATE } },
		{ "FacadeLedge_E", { w, G, PLATE, w } },
	}
	Structure.slab(f, "MainSlab", bodies, Plan.Z_LOWER_CEIL + D.FINISH_T, Plan.Z_MAIN - D.FINISH_T, strips)
	for _, c in Plan.COLS do
		Structure.megaColumn(f, "MegaColumn_" .. columnLabel(c), c[1], c[2], Plan.Z_LOWER, Plan.Z_SOFFIT)
	end
	Structure.cruciform(
		f,
		"CentreColumn_B2",
		Plan.CROSS[1],
		Plan.CROSS[2],
		Plan.CROSS_ARM,
		Plan.CROSS_SPAN,
		Plan.Z_LOWER,
		Plan.Z_SOFFIT
	)
end

function Systems.Core(f)
	-- each floor's service-lift door: on the core face its service landing names, that face's span (Kit.Lifts.Service)
	local SV = Kit.Lifts.Service
	local function serviceDoor(key)
		local face = SV.Landings[key].face
		local span = SV.Doors[face]
		return { face = face, span[1], span[2] }
	end
	local z0, z1 = Plan.Z_LOWER - D.FINISH_T, Plan.Z_LOWER_CEIL + D.FINISH_T
	local fl = Plan.FIRE_DOOR_LOWER
	Core.floor(f, "CoreLower", Plan.Z_LOWER, z0, z1, Walls.bands(Plan.Z_LOWER, Plan.Z_LOWER_CEIL, z0, z1), {
		south = { Plan.CORE_DOOR },
		service = serviceDoor(Kit.Lifts.LOWER),
		fire = { face = "north", fl[1], fl[2] },
	}, D.LOWER_LOBBY_SEED, Kit.Lifts.LOWER)
	local m0 = Plan.Z_MAIN - D.FINISH_T
	local fm = Plan.FIRE_DOOR_MAIN
	Core.floor(
		f,
		"CoreMain",
		Plan.Z_MAIN,
		m0,
		Plan.Z_SOFFIT,
		Walls.bands(Plan.Z_MAIN, Plan.Z_SOFFIT, m0, Plan.Z_SOFFIT),
		{
			south = { Plan.CORE_DOOR },
			service = serviceDoor(Kit.Lifts.MAIN),
			fire = { face = "lobby", fm[1], fm[2] },
		},
		D.LOBBY_SEED,
		Kit.Lifts.MAIN
	)
end

function Systems.Stair(f)
	Stair.stair(f, "MonolithicStair")
end

-- Both floors' facade on all four sides: the main floor's bays, and the lower floor's in front of its solid walls (house
-- Glass) and along UMBRA and ECLIPSE, which are open to it (Plan.TINTED_GLASS, in TintedGlass). Without Kit.Room.Built
-- the main floor's fins run over both floors, with fins under the open portal; with it every line is finless (brief 66
-- answers 3 and 21.4; every line passes noFins), and in front of HWA's solid walls every span the tints leave is in
-- TowerOak panels (Kit.Room.Finish.Oak; answer 21.17).
function Systems.Envelope(f)
	local built = Kit.Room.Built
	local zM, zS, zL, zC = Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_LOWER_CEIL
	for _, l in Facade.mainLines() do
		local name = assert(l.name, "Systems.Envelope: a main facade line has no name")
		if built then
			assert(l.opts, "Systems.Envelope: a main facade line has no options").noFins = true
		end
		Facade.facadeBays(f, "Glass" .. name, if built then nil else "Fins" .. name, l, zM, zS, zL, zS, l.opts)
	end
	for _, l in Facade.lowerLines() do
		local name = assert(l.name, "Systems.Envelope: a lower facade line has no name")
		local opts = assert(l.opts, "Systems.Envelope: a lower facade line has no options")
		if built then
			opts.noFins = true
		end
		local tinted: { { number } } = {}
		for _, t in tintedLines() do
			if t.axis == l.axis and t.c == l.c then
				table.insert(tinted, { t.a0, t.a1 })
			end
		end
		local tints: { Facade.Tint } = {}
		opts.tints = tints
		for _, s in tinted do
			table.insert(tints, { s[1], s[2], F.TintedGlass })
		end
		if built then
			for _, s in Room.cut(l.a0, l.a1, tinted) do
				table.insert(tints, { s[1], s[2], Kit.Room.Finish.Oak })
			end
		end
		Facade.facadeBays(f, "Glass" .. name, if built then nil else "Fins" .. name, l, zL, zC, zL, zC, opts)
	end
end

-- MOONLIGHT's walls as a room of GUST (brief 66 answer 21.23): the cladding, Build/Room's elements; in Build.SYSTEMS
-- only with Kit.Room.Built
function Systems.Room(f)
	Room.build(f)
end

function Systems.Main(f)
	local S = Kit.SLICE
	local bay = { S.x0, G, Plan.INT_X, S.y1 }
	Surfaces.tileField(f, "StoneFloor", bay, Plan.Z_MAIN, P.Stone, D.STONE_SEED, "rows", {}, true)
	local holes = { bay, rect(Plan.VOID), rect(Plan.CORE) }
	for _, ch in Plan.CHANNELS do
		table.insert(holes, rect(ch))
	end
	Surfaces.tileField(
		f,
		"StoneFloorInterior",
		{ G, G, Plan.INT_X, PLATE - G },
		Plan.Z_MAIN,
		P.Stone,
		D.INTERIOR_SEED,
		"rows",
		holes,
		false
	)
	Raft.raft(f, "OakRaft_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, Plan.Z_SOFFIT)
	-- kitchen east wall with its door to the service lift (leaf open flat against the wall,
	-- inside the kitchen)
	local m, flush = Kit.chunk("KitchenWall")
	local k = Plan.KITCHEN
	local wall = { axis = "y", a0 = k[2], a1 = k[4], c0 = k[3] - Plan.ROOM_WALL, c1 = k[3] }
	local zb = Plan.Z_MAIN - D.FINISH_T
	local d = Plan.KITCHEN_DOOR
	Walls.wall(
		m,
		"Wall",
		wall,
		zb,
		Plan.Z_MAIN + Plan.KITCHEN_WALL_H,
		F.KitchenWall,
		{ { d[1], d[2], zb, Plan.Z_MAIN + Plan.DOOR_H } }
	)
	Walls.door(m, "DoorLeaf", "swing", wall, d[1], d[2], Plan.Z_MAIN, F.KitchenWall, { side = -1, hinge = "a1" })
	flush(f)
end

-- Terrace grill at (TERRACE_X, gy), long axis north-south, with its vent and the seating
-- response, at the main floor's tier (Dining's chair and table finishes): Korean chairs,
-- every other one with a folded throw over its back (Service.blanket; on the east side the
-- odd places, on the west the even ones: half the chairs); its embers flicker on each client, with
-- no smoke, which the downdraft vent takes (opts.motion "flicker").
local function terraceGrill(f: Instance, gy: number)
	local zM = Plan.Z_MAIN
	local zTop = zM + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- the table's top (Furniture.tableGeometry)
	local function seat(odd)
		return function(m, label, x, y, yaw)
			Furniture.chair(m, "Chair_" .. label, x, y, yaw, zM, zM + Plan.SEAT_Z, zTop, nil, "korean", Dining.CHAIR)
			if
				(assert(tonumber(string.sub(label, 2)), "terraceGrill: a seat label without a number") % 2 == 1) == odd
			then
				Service.blanket(m, x, y, yaw, D.CHAIR_BACK_FRONT, zTop)
			end
		end
	end
	Furniture.grillTable(f, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy, zM, {
		rot = true,
		cover = "vent",
		seatResponse = true,
		detail = Dining.TABLE,
		sides = { seat(true), seat(false) },
		motion = "flicker",
	})
end

-- Cabana at (CABANA_X, cy), its posts down to the slab, and its dressing (Service.cabanaDressing:
-- its drapes tied back to the posts, the low table with drinks and a lantern, floor cushions, the fan).
local function cabana(f: Instance, cy: number)
	local zM = Plan.Z_MAIN
	Furniture.cabana(
		f,
		"Cabana_" .. Plan.CABANA_X .. "_" .. cy,
		Plan.CABANA_X,
		cy,
		zM - D.FINISH_T,
		zM,
		zM + Plan.LAWN_RISE,
		{}
	)
	local m, flush = Kit.chunk("CabanaDressing_" .. Plan.CABANA_X .. "_" .. cy)
	-- the canopy's underside, as Furniture.cabana hangs it: a fabric's thickness under the band
	local zCanopy = zM + Plan.CABANA - Plan.CABANA_BAND - D.FABRIC_T
	Service.cabanaDressing(m, Plan.CABANA_X, cy, zM + Plan.LAWN_RISE, zCanopy)
	flush(f)
end

-- The portal's shell, plus the slice's cabana and terrace grill (the grill here with the
-- seating response, a script outside the snapshot).
function Systems.Portal(f)
	local S = Kit.SLICE
	local zSlab = Plan.Z_MAIN - D.FINISH_T
	local zLawn = Plan.Z_MAIN + Plan.LAWN_RISE
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local mullions = { origin = G, pitch = Plan.PAVING }
	Facade.glassLine(
		f,
		"GlassInterior",
		{ axis = "y", c = x0, a0 = 0, a1 = PLATE, lo = "S", hi = "N" },
		zSlab,
		Plan.Z_SOFFIT,
		Plan.Z_MAIN,
		{ Plan.PORTAL_DOOR },
		{ endA0 = true, endA1 = true, mullions = mullions, panelSide = -1 }
	)
	Facade.glassLine(
		f,
		"GlassEast",
		{ axis = "y", c = x1, a0 = 0, a1 = PLATE, lo = "S", hi = "N" },
		zSlab,
		Plan.Z_SOFFIT,
		Plan.Z_MAIN,
		{ Plan.WING_DOOR },
		{ endA0 = true, endA1 = true, mullions = mullions, panelSide = -1 }
	)
	local L = Plan.LAWN_RECT
	local sliceLawn = { L[1], L[2], L[3], math.min(L[4], S.portalY1) }
	Surfaces.tileField(
		f,
		"Paving",
		{ x0, 0, x1, S.portalY1 },
		Plan.Z_MAIN,
		P.Paving,
		D.PAVING_SEED,
		"columns",
		{ sliceLawn },
		false
	)
	Surfaces.tileField(
		f,
		"PavingNorth",
		{ x0, S.portalY1, x1, PLATE },
		Plan.Z_MAIN,
		P.Paving,
		D.PAVING_N_SEED,
		"columns",
		{ rect(L) },
		false
	)
	-- the lawn surface and kerbs; the Lawn zone folder (its cabanas) sits beside it
	Surfaces.lawn(f, "LawnBed", rect(L), zSlab, zLawn, {})
	cabana(f, Plan.CABANA_Y[1])
	terraceGrill(f, Plan.TERRACE_Y[1])
	-- with Kit.Room.Built each end opens onto gust-hall's bridge (answer 21.19; Kit.Room.Gate), else a balustrade closes it
	local gate = if Kit.Room.Built then Kit.Room.Gate else nil
	Facade.portalEnd(f, "SouthEnd", x0, x1, 0, 1, zSlab, Plan.Z_MAIN, gate)
	Facade.portalEnd(f, "NorthEnd", x0, x1, PLATE, -1, zSlab, Plan.Z_MAIN, gate)
	Raft.soffit(f, "Soffit", { x0, 0, x1, PLATE }, Plan.Z_SOFFIT)
end

function Systems.EastWing(f)
	Surfaces.tileField(
		f,
		"StoneFloor",
		{ Plan.PORTAL_X1, G, PLATE - G, PLATE - G },
		Plan.Z_MAIN,
		P.Stone,
		D.WING_SEED,
		"rows",
		{},
		false
	)
end

-- The VIP ledge's top and its glass rails' top (Systems.Lower; Zones.Lower.Eclipse sets the booths
-- on the ledge and the LED strips on the rails).
local function vipLevels()
	local zVip = Plan.Z_LOWER + Plan.VIP_RISE
	return zVip, zVip + Plan.BALUSTRADE_H
end

-- The glass bar's three glass lines, sized by Club.glassBarLines so their glass meets at the corners (their
-- plan extents; the heights are each glassLine call's).
local function barLines()
	local _, lines = Club.glassBarLines(Plan.Z_LOWER, Plan.Z_LOWER_CEIL)
	return lines
end

-- The glass bar's north glass line and its glassLine options (Systems.Lower builds it; Zones.Lower.HwaDetail fits
-- its parked leaves' pulls, Facade.parkedPanels).
local function barNorthLine()
	local bg = Plan.BAR_GLASS
	for _, b in barLines() do
		if b.line.axis == "x" then
			return b.line,
				{
					endA0 = true,
					endA1 = true,
					mullions = { origin = bg[1], pitch = Plan.BAR_MULLION },
					panelSide = -1,
					stackHi = true,
					glass = F.BarGlass,
				}
		end
	end
	error("barNorthLine: Club.glassBarLines has no north line")
end

function Systems.Lower(f)
	local zL, zC = Plan.Z_LOWER, Plan.Z_LOWER_CEIL
	local z0, z1 = zL - D.FINISH_T, zC + D.FINISH_T
	local zDoor = zL + Plan.DOOR_H
	local bands = Walls.bands(zL, zC, z0, z1)
	local wi = Plan.LOWER_WALL[2]
	local po = MULLION_IN -- perimeter walls stand behind the facade mullions
	local P1 = PLATE - po
	local ix, iw = Plan.INT_X + Plan.INT_WALL / 2, Plan.INT_X + Plan.INT_WALL
	local py, pw = Plan.PARTITION_Y + Plan.PARTITION_T / 2, Plan.PARTITION_Y + Plan.PARTITION_T
	local function door(o)
		return { o[1], o[2], z0, zDoor }
	end
	-- floors
	local e = Plan.FLIGHT_W[2]
	Surfaces.tileField(
		f,
		"HwaFloor",
		{ wi, wi, Plan.INT_X, PLATE - wi },
		zL,
		F.HwaFloor,
		D.HWA_SEED,
		"rows",
		{ rect(Plan.CORE), { e[1], Plan.LANDING_Y, e[2], Plan.VOID[4] }, rect(Plan.SHAFT) },
		false,
		Plan.LOWER_TILE
	)
	-- UMBRA and ECLIPSE are open to their tinted facade: their floors run to its mullions
	Surfaces.boards(f, "UmbraFloor", { iw, po, P1, Plan.PARTITION_Y }, zL, F.UmbraFloor, D.PLANK)
	local club = { iw, pw, P1, P1 }
	Surfaces.sheet(f, "EclipseFloor", Surfaces.minus(club, { Plan.DANCE, Plan.CLUB_LOUNGE }), zL, F.EclipseFloor)
	-- ECLIPSE's sunken sofa lounge, CLUB_LOUNGE_DROP down along the north glass: its floor, and a riser
	-- FINISH_T thick just inside its rim on every side (the north one under the glass)
	local lounge, flushLounge = Kit.chunk("SunkenLounge")
	local lg, zLounge = Plan.CLUB_LOUNGE, zL - Plan.CLUB_LOUNGE_DROP
	Kit.box(lounge, "Floor", lg[1], lg[2], zLounge - D.FINISH_T, lg[3], lg[4], zLounge, F.ClubLoungeFloor)
	local lt = D.FINISH_T
	for _, q in
		{
			{ lg[1], lg[2], lg[3], lg[2] + lt },
			{ lg[1], lg[4] - lt, lg[3], lg[4] },
			{ lg[1], lg[2] + lt, lg[1] + lt, lg[4] - lt },
			{ lg[3] - lt, lg[2] + lt, lg[3], lg[4] - lt },
		}
	do
		Kit.box(lounge, "RimRiser", q[1], q[2], zLounge, q[3], q[4], zL, F.EclipseFloor)
	end
	-- a sunken floor: structure, locked
	Kit.structural(lounge)
	flushLounge(f)
	-- dance pit: rim riser, a DANCE_STEP-wide step at half depth, the floor at PIT_DEPTH; the step
	-- and the floor in polished black stone
	local pit, flushPit = Kit.chunk("DancePit")
	local dn = Plan.DANCE
	local st = Plan.DANCE_STEP
	local inner = { dn[1] + st, dn[2] + st, dn[3] - st, dn[4] - st }
	local zStep, zFloor = zL - Plan.PIT_DEPTH / 2, zL - Plan.PIT_DEPTH
	for _, r in Surfaces.minus(rect(dn), { inner }) do
		Kit.box(pit, "Step", r[1], r[2], zFloor - D.FINISH_T, r[3], r[4], zStep, F.PitFloor)
	end
	Kit.box(pit, "Floor", inner[1], inner[2], zFloor - D.FINISH_T, inner[3], inner[4], zFloor, F.PitFloor)
	local t = D.FINISH_T
	for _, r in
		{
			{ dn[1], dn[2], dn[3], dn[2] + t },
			{ dn[1], dn[4] - t, dn[3], dn[4] },
			{ dn[1], dn[2] + t, dn[1] + t, dn[4] - t },
			{ dn[3] - t, dn[2] + t, dn[3], dn[4] - t },
		}
	do
		Kit.box(pit, "RimRiser", r[1], r[2], zStep, r[3], r[4], zL, F.EclipseFloor)
	end
	-- the rim rail stands on the step just inside the rim, one run per stretch between openings
	for _, pts in Club.pitRailLines() do
		Facade.balustradeRun(pit, "RimRail", pts, zStep, zL + Plan.BALUSTRADE_H)
	end
	-- the pit's floor, steps and rim rail: structure, locked
	Kit.structural(pit)
	flushPit(f)
	-- VIP ledge, one riser up, railed outside its north, west and east edges but for the gap
	local vip, flushVip = Kit.chunk("VipLedge")
	local v = Plan.VIP_LEDGE
	local zVip, zRail = vipLevels()
	-- the ledge round the dance inlay's hole (CLUB_VIP_DANCE), which the inlay fills flush with its top
	for _, r in Surfaces.minus(rect(v), { Plan.CLUB_VIP_DANCE }) do
		Kit.box(vip, "Ledge", r[1], r[2], z0, r[3], r[4], zVip, F.EclipseFloor)
	end
	for _, pts in Club.vipRailLines() do
		Facade.balustradeRun(vip, "Rail", pts, zL, zRail)
	end
	-- a raised floor and its guards: structure, locked (the rail strips are their own chunk, unlocked)
	Kit.structural(vip)
	flushVip(f)
	-- the VIP dance inlay (Build.ClubRig lights its tiles through its ObjectValue VipDance): floor people walk on,
	-- locked with the ledge, as the pit's nosings with its steps
	local dance, flushDance = Kit.chunk("VipDance")
	Club.vipDanceFloor(dance, Plan.CLUB_VIP_DANCE, z0, zVip)
	Kit.structural(dance)
	flushDance(f)
	-- perimeter walls behind the facade, each length in its zone's finish; none along UMBRA and
	-- ECLIPSE, which are open to their tinted facade
	local walls, flushWalls = Kit.chunk("Walls")
	local function wall(
		name: string,
		axis: string,
		a0: number,
		a1: number,
		c0: number,
		c1: number,
		finish: Finish,
		openings: { { number } }?,
		banded: boolean?
	)
		Walls.wall(
			walls,
			name,
			{ axis = axis, a0 = a0, a1 = a1, c0 = c0, c1 = c1 },
			z0,
			z1,
			finish,
			openings or {},
			banded and bands or nil
		)
	end
	local W1 = PLATE - wi
	wall("PerimeterSouth_Hwa", "x", po, ix, po, wi, F.HwaWall, {}, true)
	wall("PerimeterNorth_Hwa", "x", po, ix, W1, P1, F.HwaWall, {}, true)
	wall("PerimeterWest_Hwa", "y", wi, W1, po, wi, F.HwaWall, {}, true)
	-- bar-lounge wall on the interior line and the ECLIPSE / UMBRA partition: one half per
	-- side; the two UMBRA doors are plain openings, each closed by a bookcase leaf (Zones.Lower.Umbra).
	-- UMBRA's and ECLIPSE's halves run on to the facade mullions, where their perimeter walls are gone
	wall(
		"InteriorWall_Hwa",
		"y",
		wi,
		W1,
		Plan.INT_X,
		ix,
		F.HwaWall,
		{ door(Plan.UMBRA_DOOR), door(Plan.CLUB_DOOR) },
		true
	)
	wall("InteriorWall_Umbra", "y", po, py, ix, iw, F.UmbraWall, { door(Plan.UMBRA_DOOR) })
	wall("InteriorWall_Eclipse", "y", py, P1, ix, iw, F.EclipseWall, { door(Plan.CLUB_DOOR) })
	wall("Partition_Umbra", "x", iw, P1, Plan.PARTITION_Y, py, F.UmbraWall, { door(Plan.SPEAK_DOOR) })
	wall("Partition_Eclipse", "x", iw, P1, py, pw, F.EclipseWall, { door(Plan.SPEAK_DOOR) })
	-- ECLIPSE vestibule; the flush door is built open flat against the bar-lounge wall on the HWA
	-- side, the inner door flat against the vestibule wall on the club side
	local vs, vt = Plan.VESTIBULE, Plan.VESTIBULE_WALL
	wall("VestibuleNorth", "x", vs[1], vs[3], vs[4] - vt, vs[4], F.EclipseWall)
	wall("VestibuleSouth", "x", vs[1], vs[3], vs[2], vs[2] + vt, F.EclipseWall)
	local vEast = { axis = "y", a0 = vs[2] + vt, a1 = vs[4] - vt, c0 = vs[3] - vt, c1 = vs[3] }
	Walls.wall(walls, "VestibuleEast", vEast, z0, z1, F.EclipseWall, { door(Plan.CLUB_DOOR) })
	local cd = Plan.CLUB_DOOR
	local _, flushLeaves = Walls.door(
		walls,
		FLUSH_LEAF,
		"swing",
		{ axis = "y", a0 = cd[1], a1 = cd[2], c0 = Plan.INT_X, c1 = iw },
		cd[1],
		cd[2],
		zL,
		F.ClubDoor,
		{ side = -1, hinge = "a1" }
	)
	-- the flush door swings, so the club stays unseen from HWA (F14): hinged at its north jamb on the
	-- HWA face, it closes into the opening flush with that face and opens out toward HWA, the way out
	-- of the club, clear of the vestibule's coat check (the swing turns the other way round, hence
	-- -DOOR_SWING); one prompt at the closed leaf's middle
	local leaf, cm = flushLeaves[1], (cd[1] + cd[2]) / 2
	Walls.swing(
		leaf,
		Plan.INT_X,
		cd[2],
		zL,
		cd[2] - cd[1],
		-DOOR_SWING,
		{ Plan.INT_X + D.LEAF_T / 2, cm },
		leaf,
		"Flush"
	)
	Walls.door(walls, "InnerDoorLeaf", "swing", vEast, cd[1], cd[2], zL, F.ClubInnerDoor, { side = 1, hinge = "a1" })
	flushWalls(f)
	-- private rooms: walnut walls, sliding-screen openings DOOR_H high (screens come with fit-out)
	local rooms, flushRooms = Kit.chunk("PrivateRooms")
	local rw, ri = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET
	local ny, wx = Plan.NORTH_ROOM_Y, Plan.WEST_ROOM_X
	local function roomWall(
		name: string,
		axis: string,
		a0: number,
		a1: number,
		c0: number,
		c1: number,
		openings: { { number } }?
	)
		Walls.wall(rooms, name, { axis = axis, a0 = a0, a1 = a1, c0 = c0, c1 = c1 }, z0, z1, F.RoomWall, openings or {})
	end
	for i, r in Plan.NORTH_ROOMS do
		local a, b = r[1], r[2]
		roomWall("NorthRoom" .. i .. "_W", "y", ny, W1, a, a + rw)
		roomWall("NorthRoom" .. i .. "_E", "y", ny, W1, b - rw, b)
		roomWall("NorthRoom" .. i .. "_Front", "x", a, b, ny, ny + rw, { door({ a + ri, b - ri }) })
	end
	for i, r in Plan.WEST_ROOMS do
		local b, d = r[1], r[2]
		roomWall("WestRoom" .. i .. "_S", "x", wi, wx, b, b + rw)
		roomWall("WestRoom" .. i .. "_N", "x", wi, wx, d - rw, d)
		roomWall("WestRoom" .. i .. "_Front", "y", b, d, wx - rw, wx, { door({ b + ri, d - ri }) })
	end
	flushRooms(f)
	-- glass bar: smoked-bronze glass (F.BarGlass) on three sides to the ceiling, double glass door with both leaves
	-- parked inside beside the opening
	-- (Club.glassBarLines sizes the three lines so their glass meets at the corners)
	local bg = Plan.BAR_GLASS
	local bar = Kit.folder(f, "GlassBar")
	local northLine, northOpts = barNorthLine()
	Facade.glassLine(bar, "GlassNorth", northLine, z0, zC, zL, { Plan.BAR_DOOR }, northOpts)
	for _, b in barLines() do
		if b.line.axis == "y" then
			Facade.glassLine(
				bar,
				b.name,
				b.line,
				z0,
				zC,
				zL,
				{},
				{ mullions = { origin = bg[2], pitch = Plan.BAR_MULLION }, panelSide = -1, glass = F.BarGlass }
			)
		end
	end
	-- ceilings: a finish skin under the slab per zone
	local ceil, flushCeil = Kit.chunk("Ceilings")
	local function skin(name: string, r: Rect, finish: Finish, holes: { Rect }?)
		for _, q in Surfaces.minus(r, holes or {}) do
			Kit.box(ceil, name, q[1], q[2], zC, q[3], q[4], zC + D.FINISH_T, finish)
		end
	end
	skin("CeilingHwa", { po, po, ix, P1 }, F.HwaCeiling, { rect(Plan.VOID), rect(Plan.CORE) })
	skin("CeilingUmbra", { ix, po, P1, py }, F.UmbraCeiling)
	skin("CeilingEclipse", { ix, py, P1, P1 }, F.EclipseCeiling)
	Kit.structural(ceil)
	flushCeil(f)
end

function Systems.Lighting(f)
	Raft.raftLights(f, "RaftLights_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, D.CARRIER_T)
	Raft.soffitLights(f, "PortalSoffitLights", { Plan.INT_X, 0, Plan.PORTAL_X1, PLATE }, Plan.Z_SOFFIT, D.CARRIER_T)
end

-- The player spawn (Build/GroundHall.spawn) in the 151 lobby, whichever hall Kit.Arrival stands the G lift hall in
function Systems.Spawn(f)
	GroundHall.spawn(f, Plan.Z_MAIN)
end

return {
	systems = Systems,
	terraceGrill = terraceGrill,
	cabana = cabana,
	vipLevels = vipLevels,
	barNorthLine = barNorthLine,
}
