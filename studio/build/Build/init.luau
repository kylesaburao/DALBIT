-- Dalbit builder: places everything from Plan (layout) and Kit (finishes, details,
-- helpers) through the parametric constructors in the child modules.
-- Build.slice(root) builds the vertical slice under root. Build.building(root) builds the
-- whole shell on both floors plus the slice's interior, one system folder per entry in
-- Build.SYSTEMS (Build.system(root, name) builds one of them), then the fit-out, one zone
-- folder inside its system's folder per entry in Build.ZONES (Build.zone(root, system, name)
-- builds one zone without rebuilding its system), then the props, one Props folder inside its
-- zone's folder per entry in Build.PROPS (Build.props(root, system, name) builds one), and last
-- the shared client motion script (Build.motion(root)).
-- Mirror of studio/build/Build.luau in the project folder; the child modules are
-- mirrored in studio/build/Build/.
local Kit = require(script.Parent.Kit)
local BuildNames = require(script.Parent.BuildNames)
local PlaceNames = require(script.Parent.PlaceNames)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

local Build = {
	Structure = require(script.Structure),
	Facade = require(script.Facade),
	Surfaces = require(script.Surfaces),
	Raft = require(script.Raft),
	Furniture = require(script.Furniture),
	Walls = require(script.Walls),
	Core = require(script.Core),
	Stair = require(script.Stair),
	Fitout = require(script.Fitout),
	Props = require(script.Props),
	Club = require(script.Club),
	ClubLasers = require(script.ClubLasers),
	Dining = require(script.Dining),
	Hall = require(script.Hall),
	HallGear = require(script.HallGear),
	HallLights = require(script.HallLights),
	Service = require(script.Service),
	Circulation = require(script.Circulation),
	Architecture = require(script.Architecture),
	Ink = require(script.Ink),
	OnFrame = require(script.OnFrame),
	GroundHall = require(script.GroundHall),
	Room = require(script.Room),
	RoomSteps = require(script.RoomSteps),
}

-- Temporary bounds on the slice's cut edges and its spawn; removed as the rest of the
-- floor is built.
local function sliceBounds(folder, S, z0, z1)
	local m, flush = Kit.chunk("Temporary")
	local t = D.BOUND_T
	Kit.box(m, "Bound_West", S.x0 - t, S.y0, z0, S.x0, S.y1, z1, P.Invisible)
	Kit.box(m, "Bound_NorthInterior", S.x0, S.y1, z0, Plan.INT_X, S.y1 + t, z1, P.Invisible)
	Kit.box(m, "Bound_NorthPortal", Plan.INT_X, S.portalY1, z0, S.x1, S.portalY1 + t, z1, P.Invisible)
	Kit.box(m, "Bound_EastWingOpening", S.x1, Plan.WING_DOOR[1], z0, S.x1 + t, S.portalY1, z1, P.Invisible)
	local spawn = Kit.boxAt(m, "SliceSpawn", Plan.SLICE_SPAWN[1], Plan.SLICE_SPAWN[2], z0 - D.FINISH_T / 2, D.SPAWN,
		D.SPAWN, D.FINISH_T, Plan.SLICE_SPAWN_YAW, P.Invisible, { className = "SpawnLocation", decor = true })
	spawn.Duration = 0
	return flush(folder)
end

function Build.slice(root)
	local S = Kit.SLICE
	local function folder(name)
		return Kit.folder(root, name)
	end
	local zSlab = Plan.Z_MAIN - D.FINISH_T
	local zLawn = Plan.Z_MAIN + Plan.LAWN_RISE
	local portal = { Plan.INT_X, S.y0, S.x1, S.portalY1 }

	local structure = folder("Structure")
	Build.Structure.slab(structure, "MainSlab", {
		{ "Slab_Interior", { S.x0, S.y0, Plan.INT_X, S.y1 } },
		{ "Slab_Portal", portal },
	}, Plan.Z_LOWER_CEIL, zSlab, { { "FacadeLedge", { S.x0, S.y0, Plan.INT_X, Plan.GLASS_IN } } })
	local bodies = {
		{ "Body_Interior", { S.x0, S.y0, Plan.INT_X, S.y1 } },
		{ "Body_Portal", portal },
	}
	local edge = { x0 = S.x0, x1 = S.x1, y = S.y0, outward = -1 }
	Build.Structure.megaDeck(structure, "MegaDeckBelow", bodies, Plan.Z_DECK_BOT, Plan.Z_LOWER, edge)
	Build.Structure.megaDeck(structure, "MegaDeckAbove", bodies, Plan.Z_SOFFIT, Plan.Z_DECK_TOP, edge)
	local b1 = Plan.COLS[2]
	Build.Structure.megaColumn(structure, "MegaColumn_B1", b1[1], b1[2], Plan.Z_LOWER, Plan.Z_SOFFIT)

	Build.Facade.facadeBays(folder("Facade"), "SouthGlass", "KineticFins", {
		axis = "x", c = Plan.GLASS_IN, outward = -1, a0 = S.x0, a1 = Plan.INT_X, origin = Plan.GLASS_IN,
	}, Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_SOFFIT)

	local interior = folder("Interior")
	Build.Surfaces.tileField(interior, "StoneFloor", { S.x0, Plan.GLASS_IN, Plan.INT_X, S.y1 }, Plan.Z_MAIN, P.Stone,
		D.STONE_SEED, "rows", {}, true)
	Build.Raft.raft(interior, "OakRaft_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, Plan.Z_SOFFIT)

	local furniture = folder("Furniture")
	local ty = Plan.SOUTH_TABLE_Y[1]
	for i, tx in Plan.SOUTH_TABLE_X do
		Build.Furniture.grillTable(furniture, "GrillTable_" .. tx .. "_" .. ty, tx, ty, Plan.Z_MAIN, {
			cover = "hood", zRaft = Plan.Z_RAFT, seatResponse = i == 1,
		})
	end
	local gy = Plan.TERRACE_Y[1]
	Build.Furniture.grillTable(furniture, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy,
		Plan.Z_MAIN, { rot = true, cover = "vent" })

	local portalFolder = folder("Portal")
	local mullions = { origin = Plan.GLASS_IN, pitch = Plan.PAVING }
	Build.Facade.glassLine(portalFolder, "GlassInterior",
		{ axis = "y", c = Plan.INT_X, a0 = S.y0, a1 = S.portalY1, lo = "S", hi = "N" },
		zSlab, Plan.Z_SOFFIT, Plan.Z_MAIN, { Plan.PORTAL_DOOR }, { endA0 = true, mullions = mullions, panelSide = -1 })
	Build.Facade.glassLine(portalFolder, "GlassEast",
		{ axis = "y", c = S.x1, a0 = S.y0, a1 = S.portalY1, lo = "S", hi = "N" },
		zSlab, Plan.Z_SOFFIT, Plan.Z_MAIN, { Plan.WING_DOOR }, { endA0 = true, mullions = mullions, panelSide = -1 })
	local L = Plan.LAWN_RECT
	local lawn = { L[1], L[2], L[3], math.min(L[4], S.portalY1) }
	Build.Surfaces.tileField(portalFolder, "Paving", portal, Plan.Z_MAIN, P.Paving, D.PAVING_SEED, "columns", { lawn },
		false)
	Build.Surfaces.lawn(portalFolder, "Lawn", lawn, zSlab, zLawn, { N = L[4] > S.portalY1 })
	local cy = Plan.CABANA_Y[1]
	Build.Furniture.cabana(portalFolder, "Cabana_" .. Plan.CABANA_X .. "_" .. cy, Plan.CABANA_X, cy, zSlab, Plan.Z_MAIN,
		zLawn, { "W", "E" })
	Build.Facade.portalEnd(portalFolder, "SouthEnd", Plan.INT_X, S.x1, S.y0, 1, zSlab, Plan.Z_MAIN)
	Build.Raft.soffit(portalFolder, "Soffit", portal, Plan.Z_SOFFIT)

	local lighting = folder("Lighting")
	Build.Raft.raftLights(lighting, "RaftLights_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, D.CARRIER_T)
	Build.Raft.soffitLights(lighting, "PortalSoffitLights", portal, Plan.Z_SOFFIT, D.CARRIER_T)

	sliceBounds(folder("SliceBounds"), S, Plan.Z_MAIN, Plan.Z_SOFFIT)
	return root
end

-- ---------------------------------------------------------------- full shell
local F = Kit.Finish
local Walls, Surfaces, Facade, Furniture = Build.Walls, Build.Surfaces, Build.Facade, Build.Furniture
local Club = Build.Club
local PLATE, G = Plan.PLATE, Plan.GLASS_IN

local function rect(r)
	return { r[1], r[2], r[3], r[4] }
end

-- A mega-column's grid label (A1 ... C3) from its plan centre c in Plan.COLS: the RING letter of its x, the RING
-- number of its y.
local function columnLabel(c)
	return ({ "A", "B", "C" })[table.find(Plan.RING, c[1])] .. table.find(Plan.RING, c[2])
end

-- Swing doors are built parked open, turned this many plan degrees about the hinge from closed
-- (a half turn, flat against the wall).
local DOOR_SWING = 180
-- the ECLIPSE flush door's leaf: Systems.Lower builds it, Systems.Sound finds it for MusicRooms
local FLUSH_LEAF = "FlushDoorLeaf"
-- the club's set: its Kit.Sound zone and asset, which Systems.Sound names its chunk and player by and
-- ECLIPSE's light rig follows
local CLUB_SOUND = { "Eclipse", "MusicEclipse" }

-- The lower facade mullions' inner faces stand this far in from the plate's edges: walls and
-- furniture against the facade stop there.
local MULLION_IN = G + D.MULLION_D / 2

-- Rect r stopped at the lower facade mullions' inner faces (the plan runs some rects to the glass
-- line).
local function inMullions(r)
	local lo, hi = MULLION_IN, PLATE - MULLION_IN
	return { math.max(r[1], lo), math.max(r[2], lo), math.min(r[3], hi), math.min(r[4], hi) }
end

-- The tinted lower facade runs (Plan.TINTED_GLASS, lines {x0, y0, x1, y1}), each {axis, c, a0, a1}:
-- a line along plan `axis` at c across it.
local function tintedLines()
	local out = {}
	for _, t in Plan.TINTED_GLASS do
		if t[2] == t[4] then
			table.insert(out, { axis = "x", c = t[2], a0 = t[1], a1 = t[3] })
		else
			table.insert(out, { axis = "y", c = t[1], a0 = t[2], a1 = t[4] })
		end
	end
	return out
end

-- The grill tables' centres {tx, ty} from Plan, by where they stand; the furniture and the
-- table settings both read them from here.
local Tables = {}

-- the lower floor's north private rooms': one per room, then the second ones (NORTH_ROOM_EXTRA_TABLES)
function Tables.northRooms()
	local out = {}
	for _, r in Plan.NORTH_ROOMS do
		table.insert(out, { r[3], Plan.NORTH_ROOM_TABLE_Y })
	end
	for _, e in Plan.NORTH_ROOM_EXTRA_TABLES do
		table.insert(out, { e[2], Plan.NORTH_ROOM_TABLE_Y })
	end
	return out
end

-- the lower floor's west private rooms', long axis north-south: each room's WEST_ROOM_TABLES (none in the restroom
-- room, one in the platform room)
function Tables.westRooms()
	local out = {}
	for _, ys in Plan.WEST_ROOM_TABLES do
		for _, y in ys do
			table.insert(out, { Plan.WEST_ROOM_TABLE_X, y })
		end
	end
	return out
end

-- HWA lower's open floor's (phase 5c2), long axis east-west
function Tables.hwaOpen()
	local out = {}
	for _, t in Plan.HWA_OPEN_TABLES do
		table.insert(out, { t[1], t[2] })
	end
	return out
end

-- the terrace's, the slice's first (Systems.Portal)
function Tables.terrace()
	local out = {}
	for _, gy in Plan.TERRACE_Y do
		table.insert(out, { Plan.TERRACE_X, gy })
	end
	return out
end

local Systems = {}

-- With Kit.Room.Built the decks and the main slab stand behind the cladding's keep-out (Kit.Room.CladIn in from the
-- plate's edge, clad by Systems.Room), with no edge bands of their own, and the slab's ledge strips run on to the plate
-- edge over the cladding; without it the decks' bodies stand RECESS in from banded edges and the slab runs to the edge.
function Systems.Structure(f)
	local built = Kit.Room.Built
	local r = D.RECESS
	local inset = if built then Kit.Room.CladIn else r
	local inner = { inset, inset, PLATE - inset, PLATE - inset }
	local edges = if built
		then {}
		else {
			{ name = "EdgeSouth", axis = "x", c = 0, a0 = 0, a1 = PLATE, outward = -1, corners = "through" },
			{ name = "EdgeNorth", axis = "x", c = PLATE, a0 = 0, a1 = PLATE, outward = 1, corners = "through" },
			{ name = "EdgeWest", axis = "y", c = 0, a0 = r, a1 = PLATE - r, outward = -1, corners = "butt" },
			{ name = "EdgeEast", axis = "y", c = PLATE, a0 = r, a1 = PLATE - r, outward = 1, corners = "butt" },
		}
	-- the deck below carries the finishes FINISH_T under the datum, and drops under the pit and the lounge
	local below = {}
	for _, b in Surfaces.minus(inner, { Plan.DANCE, Plan.CLUB_LOUNGE }) do
		table.insert(below, { "Body", b, Plan.Z_LOWER - D.FINISH_T })
	end
	table.insert(below, { "BodyUnderPit", rect(Plan.DANCE), Plan.Z_LOWER - Plan.PIT_DEPTH - D.FINISH_T })
	-- and under ECLIPSE's sunken sofa lounge
	table.insert(below, { "BodyUnderLounge", rect(Plan.CLUB_LOUNGE), Plan.Z_LOWER - Plan.CLUB_LOUNGE_DROP - D.FINISH_T })
	Build.Structure.deck(f, "MegaDeckBelow", below, Plan.Z_DECK_BOT, Plan.Z_LOWER, edges)
	Build.Structure.deck(f, "MegaDeckAbove", { { "Body", inner } }, Plan.Z_SOFFIT, Plan.Z_DECK_TOP, edges)
	-- the slab stops at the stair void, and under each water channel it is recessed to the
	-- bottom of the channel's basin
	local holes = { Plan.VOID }
	for _, ch in Plan.CHANNELS do
		table.insert(holes, ch)
	end
	local bodies = {}
	for _, b in Surfaces.minus(if built then inner else { 0, 0, PLATE, PLATE }, holes) do
		table.insert(bodies, { "Slab", b })
	end
	local zBasin = Plan.Z_MAIN - Plan.CHANNEL_DROP - D.BASIN_D
	for _, ch in Plan.CHANNELS do
		table.insert(bodies, { "Slab_ChannelRecess", rect(ch), zBasin })
	end
	local x1, w = Plan.PORTAL_X1, PLATE - G
	Build.Structure.slab(f, "MainSlab", bodies, Plan.Z_LOWER_CEIL + D.FINISH_T, Plan.Z_MAIN - D.FINISH_T, {
		{ "FacadeLedge_S", { 0, 0, Plan.INT_X, G } }, { "FacadeLedge_N", { 0, w, Plan.INT_X, PLATE } },
		{ "FacadeLedge_W", { 0, G, G, w } }, { "FacadeLedge_WingS", { x1, 0, PLATE, G } },
		{ "FacadeLedge_WingN", { x1, w, PLATE, PLATE } }, { "FacadeLedge_E", { w, G, PLATE, w } },
	})
	for _, c in Plan.COLS do
		Build.Structure.megaColumn(f, "MegaColumn_" .. columnLabel(c), c[1], c[2], Plan.Z_LOWER, Plan.Z_SOFFIT)
	end
	Build.Structure.cruciform(f, "CentreColumn_B2", Plan.CROSS[1], Plan.CROSS[2], Plan.CROSS_ARM, Plan.CROSS_SPAN,
		Plan.Z_LOWER, Plan.Z_SOFFIT)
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
	Build.Core.floor(f, "CoreLower", Plan.Z_LOWER, z0, z1, Walls.bands(Plan.Z_LOWER, Plan.Z_LOWER_CEIL, z0, z1), {
		south = { Plan.CORE_DOOR },
		service = serviceDoor(Kit.Lifts.LOWER),
		fire = { face = "north", fl[1], fl[2] },
	}, D.LOWER_LOBBY_SEED, Kit.Lifts.LOWER)
	local m0 = Plan.Z_MAIN - D.FINISH_T
	local fm = Plan.FIRE_DOOR_MAIN
	Build.Core.floor(f, "CoreMain", Plan.Z_MAIN, m0, Plan.Z_SOFFIT, Walls.bands(Plan.Z_MAIN, Plan.Z_SOFFIT, m0,
		Plan.Z_SOFFIT), {
		south = { Plan.CORE_DOOR },
		service = serviceDoor(Kit.Lifts.MAIN),
		fire = { face = "lobby", fm[1], fm[2] },
	}, D.LOBBY_SEED, Kit.Lifts.MAIN)
end

function Systems.Stair(f)
	Build.Stair.stair(f, "MonolithicStair")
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
		if built then
			l.opts.noFins = true
		end
		Facade.facadeBays(f, "Glass" .. l.name, if built then nil else "Fins" .. l.name, l, zM, zS, zL, zS, l.opts)
	end
	for _, l in Facade.lowerLines() do
		if built then
			l.opts.noFins = true
		end
		local tinted = {}
		for _, t in tintedLines() do
			if t.axis == l.axis and t.c == l.c then
				table.insert(tinted, { t.a0, t.a1 })
			end
		end
		l.opts.tints = {}
		for _, s in tinted do
			table.insert(l.opts.tints, { s[1], s[2], F.TintedGlass })
		end
		if built then
			for _, s in Build.Room.cut(l.a0, l.a1, tinted) do
				table.insert(l.opts.tints, { s[1], s[2], Kit.Room.Finish.Oak })
			end
		end
		Facade.facadeBays(f, "Glass" .. l.name, if built then nil else "Fins" .. l.name, l, zL, zC, zL, zC, l.opts)
	end
end

-- MOONLIGHT's walls as a room of GUST (brief 66 answer 21.23): the cladding, Build/Room's elements; in Build.SYSTEMS
-- only with Kit.Room.Built
function Systems.Room(f)
	Build.Room.build(f)
end

function Systems.Main(f)
	local S = Kit.SLICE
	local bay = { S.x0, G, Plan.INT_X, S.y1 }
	Surfaces.tileField(f, "StoneFloor", bay, Plan.Z_MAIN, P.Stone, D.STONE_SEED, "rows", {}, true)
	local holes = { bay, rect(Plan.VOID), rect(Plan.CORE) }
	for _, ch in Plan.CHANNELS do
		table.insert(holes, rect(ch))
	end
	Surfaces.tileField(f, "StoneFloorInterior", { G, G, Plan.INT_X, PLATE - G }, Plan.Z_MAIN, P.Stone,
		D.INTERIOR_SEED, "rows", holes, false)
	Build.Raft.raft(f, "OakRaft_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, Plan.Z_SOFFIT)
	-- kitchen east wall with its door to the service lift (leaf open flat against the wall,
	-- inside the kitchen)
	local m, flush = Kit.chunk("KitchenWall")
	local k = Plan.KITCHEN
	local wall = { axis = "y", a0 = k[2], a1 = k[4], c0 = k[3] - Plan.ROOM_WALL, c1 = k[3] }
	local zb = Plan.Z_MAIN - D.FINISH_T
	local d = Plan.KITCHEN_DOOR
	Walls.wall(m, "Wall", wall, zb, Plan.Z_MAIN + Plan.KITCHEN_WALL_H, F.KitchenWall,
		{ { d[1], d[2], zb, Plan.Z_MAIN + Plan.DOOR_H } })
	Walls.door(m, "DoorLeaf", "swing", wall, d[1], d[2], Plan.Z_MAIN, F.KitchenWall, { side = -1, hinge = "a1" })
	flush(f)
end

-- Terrace grill at (TERRACE_X, gy), long axis north-south, with its vent and the seating
-- response, at the main floor's tier (Build.Dining's chair and table finishes): Korean chairs,
-- every other one with a folded throw over its back (Build.Service.blanket; on the east side the
-- odd places, on the west the even ones: half the chairs); its embers flicker on each client, with
-- no smoke, which the downdraft vent takes (opts.motion "flicker").
local function terraceGrill(f, gy)
	local Dining = Build.Dining :: any
	local zM = Plan.Z_MAIN
	local zTop = zM + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T -- the table's top (Furniture.tableGeometry)
	local function seat(odd)
		return function(m, label, x, y, yaw)
			Furniture.chair(m, "Chair_" .. label, x, y, yaw, zM, zM + Plan.SEAT_Z, zTop, nil, "korean", Dining.CHAIR)
			if (tonumber(string.sub(label, 2)) % 2 == 1) == odd then
				Build.Service.blanket(m, x, y, yaw, D.CHAIR_BACK_FRONT, zTop)
			end
		end
	end
	Furniture.grillTable(f, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy, zM, {
		rot = true, cover = "vent", seatResponse = true, detail = Dining.TABLE, sides = { seat(true), seat(false) },
		motion = "flicker",
	})
end

-- Cabana at (CABANA_X, cy), its posts down to the slab, and its dressing (Build.Service.cabanaDressing:
-- its drapes tied back to the posts, the low table with drinks and a lantern, floor cushions, the fan).
local function cabana(f, cy)
	local zM = Plan.Z_MAIN
	Furniture.cabana(f, "Cabana_" .. Plan.CABANA_X .. "_" .. cy, Plan.CABANA_X, cy, zM - D.FINISH_T, zM,
		zM + Plan.LAWN_RISE, {})
	local m, flush = Kit.chunk("CabanaDressing_" .. Plan.CABANA_X .. "_" .. cy)
	-- the canopy's underside, as Furniture.cabana hangs it: a fabric's thickness under the band
	local zCanopy = zM + Plan.CABANA - Plan.CABANA_BAND - D.FABRIC_T
	Build.Service.cabanaDressing(m, Plan.CABANA_X, cy, zM + Plan.LAWN_RISE, zCanopy)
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
	Facade.glassLine(f, "GlassInterior", { axis = "y", c = x0, a0 = 0, a1 = PLATE, lo = "S", hi = "N" },
		zSlab, Plan.Z_SOFFIT, Plan.Z_MAIN, { Plan.PORTAL_DOOR },
		{ endA0 = true, endA1 = true, mullions = mullions, panelSide = -1 })
	Facade.glassLine(f, "GlassEast", { axis = "y", c = x1, a0 = 0, a1 = PLATE, lo = "S", hi = "N" },
		zSlab, Plan.Z_SOFFIT, Plan.Z_MAIN, { Plan.WING_DOOR },
		{ endA0 = true, endA1 = true, mullions = mullions, panelSide = -1 })
	local L = Plan.LAWN_RECT
	local sliceLawn = { L[1], L[2], L[3], math.min(L[4], S.portalY1) }
	Surfaces.tileField(f, "Paving", { x0, 0, x1, S.portalY1 }, Plan.Z_MAIN, P.Paving, D.PAVING_SEED, "columns",
		{ sliceLawn }, false)
	Surfaces.tileField(f, "PavingNorth", { x0, S.portalY1, x1, PLATE }, Plan.Z_MAIN, P.Paving, D.PAVING_N_SEED,
		"columns", { rect(L) }, false)
	-- the lawn surface and kerbs; the Lawn zone folder (its cabanas) sits beside it
	Surfaces.lawn(f, "LawnBed", rect(L), zSlab, zLawn, {})
	cabana(f, Plan.CABANA_Y[1])
	terraceGrill(f, Plan.TERRACE_Y[1])
	-- with Kit.Room.Built each end opens onto gust-hall's bridge (answer 21.19; Kit.Room.Gate), else a balustrade closes it
	local gate = if Kit.Room.Built then Kit.Room.Gate else nil
	Facade.portalEnd(f, "SouthEnd", x0, x1, 0, 1, zSlab, Plan.Z_MAIN, gate)
	Facade.portalEnd(f, "NorthEnd", x0, x1, PLATE, -1, zSlab, Plan.Z_MAIN, gate)
	Build.Raft.soffit(f, "Soffit", { x0, 0, x1, PLATE }, Plan.Z_SOFFIT)
end

function Systems.EastWing(f)
	Surfaces.tileField(f, "StoneFloor", { Plan.PORTAL_X1, G, PLATE - G, PLATE - G }, Plan.Z_MAIN, P.Stone,
		D.WING_SEED, "rows", {}, false)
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
				{ endA0 = true, endA1 = true, mullions = { origin = bg[1], pitch = Plan.BAR_MULLION }, panelSide = -1,
					stackHi = true, glass = F.BarGlass }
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
	Surfaces.tileField(f, "HwaFloor", { wi, wi, Plan.INT_X, PLATE - wi }, zL, F.HwaFloor, D.HWA_SEED, "rows",
		{ rect(Plan.CORE), { e[1], Plan.LANDING_Y, e[2], Plan.VOID[4] }, rect(Plan.SHAFT) }, false, Plan.LOWER_TILE)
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
	for _, q in { { lg[1], lg[2], lg[3], lg[2] + lt }, { lg[1], lg[4] - lt, lg[3], lg[4] },
		{ lg[1], lg[2] + lt, lg[1] + lt, lg[4] - lt }, { lg[3] - lt, lg[2] + lt, lg[3], lg[4] - lt } } do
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
	for _, r in { { dn[1], dn[2], dn[3], dn[2] + t }, { dn[1], dn[4] - t, dn[3], dn[4] },
		{ dn[1], dn[2] + t, dn[1] + t, dn[4] - t }, { dn[3] - t, dn[2] + t, dn[3], dn[4] - t } } do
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
	local function wall(name, axis, a0, a1, c0, c1, finish, openings, banded)
		Walls.wall(walls, name, { axis = axis, a0 = a0, a1 = a1, c0 = c0, c1 = c1 }, z0, z1, finish, openings or {},
			banded and bands or nil)
	end
	local W1 = PLATE - wi
	wall("PerimeterSouth_Hwa", "x", po, ix, po, wi, F.HwaWall, {}, true)
	wall("PerimeterNorth_Hwa", "x", po, ix, W1, P1, F.HwaWall, {}, true)
	wall("PerimeterWest_Hwa", "y", wi, W1, po, wi, F.HwaWall, {}, true)
	-- bar-lounge wall on the interior line and the ECLIPSE / UMBRA partition: one half per
	-- side; the two UMBRA doors are plain openings, each closed by a bookcase leaf (Zones.Lower.Umbra).
	-- UMBRA's and ECLIPSE's halves run on to the facade mullions, where their perimeter walls are gone
	wall("InteriorWall_Hwa", "y", wi, W1, Plan.INT_X, ix, F.HwaWall,
		{ door(Plan.UMBRA_DOOR), door(Plan.CLUB_DOOR) }, true)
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
	local _, flushLeaves = Walls.door(walls, FLUSH_LEAF, "swing", { axis = "y", c0 = Plan.INT_X, c1 = iw }, cd[1],
		cd[2], zL, F.ClubDoor, { side = -1, hinge = "a1" })
	-- the flush door swings, so the club stays unseen from HWA (F14): hinged at its north jamb on the
	-- HWA face, it closes into the opening flush with that face and opens out toward HWA, the way out
	-- of the club, clear of the vestibule's coat check (the swing turns the other way round, hence
	-- -DOOR_SWING); one prompt at the closed leaf's middle
	local leaf, cm = flushLeaves[1], (cd[1] + cd[2]) / 2
	Walls.swing(leaf, Plan.INT_X, cd[2], zL, cd[2] - cd[1], -DOOR_SWING, { Plan.INT_X + D.LEAF_T / 2, cm }, leaf, "Flush")
	Walls.door(walls, "InnerDoorLeaf", "swing", vEast, cd[1], cd[2], zL, F.ClubInnerDoor, { side = 1, hinge = "a1" })
	flushWalls(f)
	-- private rooms: walnut walls, sliding-screen openings DOOR_H high (screens come with fit-out)
	local rooms, flushRooms = Kit.chunk("PrivateRooms")
	local rw, ri = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET
	local ny, wx = Plan.NORTH_ROOM_Y, Plan.WEST_ROOM_X
	local function roomWall(name, axis, a0, a1, c0, c1, openings)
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
			Facade.glassLine(bar, b.name, b.line, z0, zC, zL, {},
				{ mullions = { origin = bg[2], pitch = Plan.BAR_MULLION }, panelSide = -1, glass = F.BarGlass })
		end
	end
	-- ceilings: a finish skin under the slab per zone
	local ceil, flushCeil = Kit.chunk("Ceilings")
	local function skin(name, r, finish, holes)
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
	Build.Raft.raftLights(f, "RaftLights_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, D.CARRIER_T)
	Build.Raft.soffitLights(f, "PortalSoffitLights", { Plan.INT_X, 0, Plan.PORTAL_X1, PLATE }, Plan.Z_SOFFIT,
		D.CARRIER_T)
end

-- The player spawn (Build/GroundHall.spawn) where Kit.Arrival puts it: in the 151 lobby under Kit.ARRIVAL.Site; under
-- Gust the G elevator hall in GUST's ground hall holds it (GroundHall.build, on its own frame, never in the Building)
function Systems.Spawn(f)
	if Kit.Arrival == Kit.ARRIVAL.Site then
		Build.GroundHall.spawn(f, Plan.Z_MAIN)
	end
end

-- HWA's sound points (Kit.Sound.Zones.Hwa, DECISIONS 5d-34), a regular spread over its open floor: the floor inside
-- the perimeter wall (LOWER_WALL), west of the club's wall and south of the north rooms, cut into cells about `pitch`
-- square. The holes are the core, the stair (its void), the centre column's arms, the columns and the west rooms. A
-- cell at least HWA_COVER open gets a point at the centre of its open part, sampled a stud apart (the plan's unit),
-- or at the open spot nearest that centre when it falls in a hole, so the points hug the holes rather than leave the
-- floor beside them bare. The private rooms' points are their tables (Systems.Sound).
local HWA_COVER = 0.15 -- a cell less open than this is a sliver beside a hole, which its neighbours cover
local function hwaPoints(pitch)
	local wi = Plan.LOWER_WALL[2]
	local box = { wi, wi, Plan.INT_X, Plan.NORTH_ROOM_Y }
	local c, arm, span = Plan.CROSS, Plan.CROSS_ARM / 2, Plan.CROSS_SPAN / 2
	local holes = {
		rect(Plan.CORE), rect(Plan.VOID), { c[1] - span, c[2] - arm, c[1] + span, c[2] + arm },
		{ c[1] - arm, c[2] - span, c[1] + arm, c[2] + span },
	}
	for _, r in Plan.WEST_ROOMS do
		table.insert(holes, { 0, r[1], Plan.WEST_ROOM_X, r[2] })
	end
	for _, col in Plan.COLS do
		local r = Plan.COL_R
		table.insert(holes, { col[1] - r, col[2] - r, col[1] + r, col[2] + r })
	end
	local function open(x, y)
		for _, h in holes do
			if x > h[1] and x < h[3] and y > h[2] and y < h[4] then
				return false
			end
		end
		return true
	end
	local nx = math.max(1, math.round((box[3] - box[1]) / pitch))
	local ny = math.max(1, math.round((box[4] - box[2]) / pitch))
	local cw, ch = (box[3] - box[1]) / nx, (box[4] - box[2]) / ny
	local out = {}
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local x0, y0 = box[1] + i * cw, box[2] + j * ch
			local spots, sx, sy, total = {}, 0, 0, 0
			for u = 0.5, cw, 1 do
				for v = 0.5, ch, 1 do
					total += 1
					if open(x0 + u, y0 + v) then
						table.insert(spots, { x0 + u, y0 + v })
						sx += x0 + u
						sy += y0 + v
					end
				end
			end
			if #spots >= HWA_COVER * total then
				local p = { sx / #spots, sy / #spots }
				if not open(p[1], p[2]) then
					local best = math.huge
					for _, s in spots do
						local d = (s[1] - p[1]) ^ 2 + (s[2] - p[2]) ^ 2
						if d < best then
							best, p = d, s
						end
					end
				end
				table.insert(out, p)
			end
		end
	end
	return out
end

-- A door into ECLIPSE for MusicRooms (`music`): an ObjectValue Door_<name> holding the door's leaf (DoorSwing
-- publishes its Open attribute), with the music zone of the room it opens onto (Room) and its opening's centre at
-- plan (p[1], p[2]) at ear height above the lower floor (At), from which the set's spill fades (Kit.Sound.Muffle). Run
-- again, it replaces the reference.
local function clubDoor(music, name, leaf, room, p)
	local N = BuildNames.MusicRooms
	local ref = music:FindFirstChild(N.DoorPrefix .. name) or Instance.new("ObjectValue")
	ref.Name = N.DoorPrefix .. name
	ref.Value = leaf
	ref:SetAttribute(N.DoorRoom, room)
	ref:SetAttribute(N.At, Kit.world(p[1], p[2], Plan.Z_LOWER + D.SOUND_Z))
	ref.Parent = music
end

-- Sound (README section 14, Kit.Sound): per zone a hidden carrier SOUND_Z above its floor at each of
-- its plan points, with an AudioEmitter rolling off by the zone's mode between its near and far, and
-- one AudioPlayer per sound wired to every emitter of its zone, so they play in step: looping, or a
-- one-shot the server plays (ServerScriptService.DalbitSound). After a player, an AudioFilter where
-- its asset has a lowpass, and an AudioFader for a faded sound, which the server or MusicRooms sets. A
-- muffled zone's sounds run player -> AudioFader -> AudioFilter -> emitters. Then MusicRooms, the client
-- script that sets every music zone's fader (and the muffled zone's filter) by where the listener is
-- (Kit.Sound.Rooms): a Zone_<zone> ObjectValue per music zone holding its fader, with its floor, whether it is
-- the floor's first (Rest) and its rooms (Room<i>, world Rects), and a Door_<name> per door into ECLIPSE (the flush
-- door here; UMBRA's zone adds its bookcase). The grills' sizzle is Build.sizzle's, after the zones. Built with
-- Kit.Audio.
function Systems.Sound(f)
	local S, zM, zL = Kit.Sound, Plan.Z_MAIN, Plan.Z_LOWER
	local function centre(r, z)
		return { (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, z }
	end
	local function on(list, z)
		local out = {}
		for _, p in list do
			table.insert(out, { p[1], p[2], z })
		end
		return out
	end
	local function join(...)
		local out = {}
		for _, list in { ... } do
			table.move(list, 1, #list, #out + 1, out)
		end
		return out
	end
	local half = PLATE / 2
	local portalX = (Plan.INT_X + Plan.PORTAL_X1) / 2
	local roomTables = join(Tables.northRooms(), Tables.westRooms())
	local points = {
		Lobby = { centre(Plan.LOBBY, zM), centre(Plan.LOBBY, zL) },
		Water = { centre(Plan.CHANNELS[1], zM), centre(Plan.CHANNELS[2], zM) },
		Dj = on({ Plan.DJ_SPOT }, zM),
		Dining = {
			centre(Plan.NORTH_RAFTS[1], zM), centre(Plan.NORTH_RAFTS[2], zM), centre(Plan.SOUTH_RAFT, zM),
			centre(Plan.WING_RAFT, zM),
		},
		-- the portal's two halves
		Portal = { centre({ Plan.INT_X, 0, Plan.PORTAL_X1, half }, zM), centre({ Plan.INT_X, half, Plan.PORTAL_X1, PLATE }, zM) },
		-- the portal's two open ends
		City = { { portalX, 0, zM }, { portalX, PLATE, zM } },
		-- the open floor's spread and every private room's tables
		Hwa = on(join(hwaPoints(S.Zones.Hwa.pitch), roomTables), zL),
		-- the DJ, the dance floor's corners, the VIP ledge, the service bar and the SW corner's two wall speakers
		Eclipse = {
			centre(Plan.DJ_PLATFORM, zL), { Plan.DANCE[1], Plan.DANCE[2], zL }, { Plan.DANCE[3], Plan.DANCE[2], zL },
			{ Plan.DANCE[1], Plan.DANCE[4], zL }, { Plan.DANCE[3], Plan.DANCE[4], zL }, centre(Plan.VIP_LEDGE, zL),
			centre(Plan.SERVICE_BAR, zL), { Plan.CLUB_SW_SOUND[1], Plan.CLUB_SW_SOUND[2], zL },
			{ Plan.CLUB_SW_CORNER_SOUND[1], Plan.CLUB_SW_CORNER_SOUND[2], zL },
		},
		Umbra = on(Plan.UMBRA_CHANDELIERS, zL),
		Fire = { centre(Plan.UMBRA_FIREPLACE, zL) },
		Record = { centre(Plan.UMBRA_GRAMOPHONE, zL) },
		Kitchen = { centre(Plan.KITCHEN, zM) },
	}
	points.Lift = points.Lobby
	-- rain where the glass is: the main floor's dining rafts (along its north and south glass, and the wing's) and
	-- the portal; on the lower floor, the private rooms' tables along its north and west glass
	points.Rain = join(points.Dining, points.Portal)
	points.RainLower = on(roomTables, zL)
	local M = S.Muffle
	for name, zone in S.Zones do
		local m, flush = Kit.chunk(PlaceNames.SoundPrefix .. name)
		local emitters = {}
		for i, p in points[name] do
			local _, e = Kit.Audio.carrier(m, "Emitter_" .. i, p, p[3] + D.SOUND_Z, zone)
			table.insert(emitters, e)
		end
		for _, key in zone.sounds do
			local player, out = Kit.Audio.chain(m, key, zone)
			if zone.muffle then
				local fader = Instance.new("AudioFader")
				fader.Name = key .. BuildNames.Sound.FaderSuffix
				fader.Parent = m
				local filter = Instance.new("AudioFilter")
				filter.Name = key .. BuildNames.Sound.FilterSuffix
				filter.FilterType = M.filter
				filter.Frequency = M.Inside.frequency
				filter.Parent = m
				Kit.Audio.wire(m, player, fader)
				Kit.Audio.wire(m, fader, filter)
				out = filter
			end
			for _, e in emitters do
				Kit.Audio.wire(m, out, e)
			end
		end
		flush(f)
	end
	-- MusicRooms. Dining's rooms: north dining from its rafts' south edge; south dining east of the hall's east water
	-- channel and south of the way to the portal door; the east wing to its glass line. The hall, the lobby, the
	-- kitchen, core-side dining and the portal are the main floor's rest (the DJ). ECLIPSE's room is the club box's
	-- footprint; UMBRA's is the UMBRA box's footprint (Kit.umbraBox: east of the club's wall up to the club box, the
	-- partition's doorway included); HWA is the lower floor's rest.
	-- Each room is its footprint on plate z = 0 in construction space, corners lo and hi, stamped as a box
	-- (OnFrame.box) whose height is not tested.
	local R = S.Rooms
	local function footprint(lo, hi)
		return { Vector3.new(lo.X, Kit.Y0, lo.Z), Vector3.new(hi.X, Kit.Y0, hi.Z) }
	end
	local function planRoom(x0, y0, x1, y1)
		local a, b = Kit.world(x0, y0, 0), Kit.world(x1, y1, 0)
		return footprint(a:Min(b), a:Max(b))
	end
	local rooms = {
		Dining = {
			planRoom(0, math.min(Plan.NORTH_RAFTS[1][2], Plan.NORTH_RAFTS[2][2]), Plan.INT_X, PLATE),
			planRoom(Plan.CHANNELS[2][3], 0, Plan.INT_X, Plan.PORTAL_DOOR[1]),
			planRoom(Plan.PORTAL_X1, 0, PLATE, PLATE),
		},
		Eclipse = { footprint(Kit.clubBox()) },
		Umbra = { footprint(Kit.umbraBox()) },
	}
	local N, names = BuildNames.MusicRooms, BuildNames.Sound
	local music = script[BuildNames.Templates.MusicRooms]:Clone()
	music:SetAttribute(N.Interval, R.interval)
	music:SetAttribute(N.Fade, R.fade)
	-- the floor's weight runs from the lower ceiling up to the main floor's level
	music:SetAttribute(N.FloorLow, Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y)
	music:SetAttribute(N.FloorHigh, Kit.world(0, 0, zM).Y)
	music:SetAttribute(N.InsideFrequency, M.Inside.frequency)
	music:SetAttribute(N.InsideVolume, M.Inside.volume)
	music:SetAttribute(N.OpenFrequency, M.Open.frequency)
	music:SetAttribute(N.OpenVolume, M.Open.volume)
	music:SetAttribute(N.OpenReach, M.Open.reach)
	-- R's keys are the floors' names
	for _, floor in { N.Floors.Main, N.Floors.Lower } do
		for i, name in R[floor] do
			local key, zone = S.Playlists[name][1], f[PlaceNames.SoundPrefix .. name]
			local ref = Instance.new("ObjectValue")
			ref.Name = N.ZonePrefix .. name
			ref.Value = zone[key .. names.FaderSuffix]
			ref:SetAttribute(N.Floor, floor)
			ref:SetAttribute(N.Rest, i == 1)
			for k, r in rooms[name] or {} do
				local cf, size = Build.OnFrame.box(r[1], r[2])
				ref:SetAttribute(N.RoomPrefix .. k, cf)
				ref:SetAttribute(N.RoomSizePrefix .. k, size)
			end
			if S.Zones[name].muffle then
				local filter = Instance.new("ObjectValue")
				filter.Name = N.Filter
				filter.Value = zone[key .. names.FilterSuffix]
				filter.Parent = ref
			end
			ref.Parent = music
		end
	end
	-- the flush door opens onto HWA, the lower floor's rest
	local cd = Plan.CLUB_DOOR
	clubDoor(music, FLUSH_LEAF, f.Parent.Lower:FindFirstChild(FLUSH_LEAF, true), R.Lower[1],
		{ Plan.INT_X + Plan.INT_WALL / 2, (cd[1] + cd[2]) / 2 })
	music.Enabled = true
	music.Parent = f
end

Build.SYSTEMS = {
	"Structure", "Core", "Stair", "Envelope", "Main", "Portal", "EastWing", "Lower", "Lighting", "Spawn", "Sound",
}

function Build.system(root, name)
	local f = Kit.folder(root, name)
	Systems[name](f)
	return f
end

-- ---------------------------------------------------------------- fit-out
local Fitout = Build.Fitout
local Zones = { Main = {}, EastWing = {}, Portal = {}, Lower = {}, Room = {} } -- Zones[system][zone](folder)

-- The host desk's rect and top, against the core east of the core door.
local function hostDesk()
	return rect(Plan.HOST_DESK), Plan.Z_MAIN + Plan.COUNTER_Z
end

-- The DJ's plinth top, and the console's rect and top on it.
local function djConsole()
	local zP = Plan.Z_MAIN + Plan.DJ_PLINTH
	return zP, rect(Plan.DJ_CONSOLE), zP + Plan.COUNTER_Z
end

-- Entrance hall: host desk and wordmarks, DJ monolith, walkable water channels with their
-- stone cubes, standing tables; then phase 5c3's hall and host side (Build/Hall: the waiting
-- lounge, meat fridge, coffee bar, living and wine walls, head planters, vase plinths, seokdeung,
-- the hanji field with the moon, the hanji lantern).
function Zones.Main.Hall(f)
	local zM = Plan.Z_MAIN
	-- host desk against the core east of the core door, brass line and wordmark on its front
	local desk, flushDesk = Kit.chunk("HostDesk")
	local hd, zDesk = hostDesk()
	Fitout.block(desk, "Desk", hd, zM, zDesk, P.BlackStone,
		{ kick = { S = true, W = true, E = true }, brass = "S" })
	Fitout.wordmark(desk, "Wordmark", (hd[1] + hd[3]) / 2, hd[2], zM + D.WORDMARK_DESK_Z, -1)
	flushDesk(f)
	-- the core's wordmark, on its south face west of the core door
	local mark, flushMark = Kit.chunk("CoreWordmark")
	local w = Plan.WORDMARK
	Fitout.wordmark(mark, "Wordmark", (w[1] + w[3]) / 2, Plan.CORE[2], zM + D.WORDMARK_CORE_Z, -1)
	flushMark(f)
	-- DJ: console on a plinth that also carries the DJ's spot behind it, brass line on its
	-- hall face; a speaker slab standing on the floor at each side
	local dj, flushDj = Kit.chunk("DjBooth")
	local zP, console, zConsole = djConsole()
	local b = Plan.DJ_BASE
	-- the plinth is a raised floor: structure, locked; the console and speakers are not
	Kit.structural(Kit.box(dj, "Plinth", b[1], b[2], zM, b[3], b[4], zP, P.BlackStone))
	Fitout.block(dj, "Console", console, zP, zConsole, P.BlackStone,
		{ kick = { S = true, N = true, W = true, E = true }, brass = "N" })
	for _, s in Plan.DJ_SPEAKERS do
		Kit.box(dj, "Speaker", s[1], s[2], zM, s[3], s[4], zM + Plan.SPEAKER_H, P.Hood)
	end
	flushDj(f)
	-- water channels: the floor's tiles and the slab stop round them (Systems.Main, Structure)
	local zWater = zM - Plan.CHANNEL_DROP
	for _, ch in Plan.CHANNELS do
		local m, flush = Kit.chunk("WaterChannel_" .. ch[1])
		local cubes = {}
		for _, c in Plan.CHANNEL_CUBES do
			if c[1] >= ch[1] and c[3] <= ch[3] then
				table.insert(cubes, c)
			end
		end
		-- the channel sits in the slab's recess: structure, locked, its cubes included
		Kit.structural(Fitout.channel(m, rect(ch), zM, zWater, zWater - D.BASIN_D, cubes))
		flush(f)
	end
	for _, sx in Plan.STAND_X do
		for _, sy in Plan.STAND_Y do
			local m, flush = Kit.chunk("StandingTable_" .. sx .. "_" .. sy)
			Fitout.standingTable(m, sx, sy, zM)
			flush(f)
		end
	end
	Build.Hall.build(f)
	Build.HallLights.build(f)
end

-- Lounge: a group of facing low sofas across an oak table with a lamp on a rug, at each of
-- Plan.LOUNGE_Y (one: the restroom block stands where the north group was), and the bare tree on
-- its plinth north of it.
function Zones.Main.Lounge(f)
	local zM = Plan.Z_MAIN
	local backs = { "W", "E" } -- each sofa's back on the group's outer side
	local tx = Plan.LOUNGE_TABLE_X
	for _, ty in Plan.LOUNGE_Y do
		local m, flush = Kit.chunk("LoungeGroup_" .. ty)
		local h = Plan.LOUNGE_SOFA_HALF
		for i, sx in Plan.LOUNGE_SOFA_X do
			local sofa = Instance.new("Model")
			sofa.Name = "Sofa_" .. backs[i]
			Fitout.sofa(sofa, { sx[1], ty - h, sx[2], ty + h }, backs[i], zM, zM + Plan.SEAT_Z, zM + Plan.LOUNGE_SOFA_H,
				F.MainSeat)
			sofa.Parent = m
		end
		local th = Plan.LOUNGE_TABLE_HALF
		local zTable = zM + Plan.LOUNGE_TABLE_H
		Fitout.loungeTable(m, { tx[1], ty - th, tx[2], ty + th }, zM, zTable)
		Fitout.lamp(m, (tx[1] + tx[2]) / 2, ty + th - D.LAMP_INSET, zTable)
		-- the rug under the whole group, as the waiting lounge's (Build/Hall)
		local sx = Plan.LOUNGE_SOFA_X
		local rug = Instance.new("Model")
		rug.Name = "Rug"
		Fitout.rug(rug, (sx[#sx][2] - sx[1][1]) / 2, zM, { field = F.MainSeat, band = F.Upholstery, line = F.RugLine })
		Fitout.place(rug, (sx[1][1] + sx[#sx][2]) / 2, ty, 0)
		rug.Parent = m
		flush(f)
	end
	local m, flush = Kit.chunk("LoungeTree")
	local c, h = Plan.LOUNGE_TREE, Plan.LOUNGE_PLINTH / 2
	local zTop = zM + D.TREE_PLINTH_H
	Kit.box(m, "Plinth", c[1] - h, c[2] - h, zM, c[1] + h, c[2] + h, zTop, P.BlackStone)
	Fitout.tree(m, c[1], c[2], zTop, {
		height = D.TREE_H, trunk = D.TREE_TRUNK, stems = D.TREE_STEMS, levels = D.TREE_LEVELS,
		lean = D.TREE_LEAN, kink = D.TREE_KINK, branch = D.TREE_BRANCH, branchLen = D.TREE_BRANCH_LEN,
		taper = D.TREE_TAPER, seed = D.TREE_SEED, finish = P.Bark, collideBelow = zM + Plan.AVATAR_H,
	})
	flush(f)
end

-- The plan's raft cut-outs (Plan.RAFT_CUTOUTS) that lie inside raft rect r.
local function cutoutsIn(r)
	local out = {}
	for _, c in Plan.RAFT_CUTOUTS do
		if c[1] >= r[1] and c[2] >= r[2] and c[3] <= r[3] and c[4] <= r[4] then
			table.insert(out, c)
		end
	end
	return out
end

-- Oak raft over r at Z_RAFT with its cut-outs, and its lights (around the cut-outs).
local function zoneRaft(f, name, r)
	local cutouts = cutoutsIn(r)
	Build.Raft.raft(f, "OakRaft_" .. name, r, Plan.Z_RAFT, Plan.Z_SOFFIT, cutouts)
	Build.Raft.raftLights(f, "RaftLights_" .. name, r, Plan.Z_RAFT, D.CARRIER_T, cutouts)
end

-- Main-floor dining: the core-side and north rafts, then every dining piece west of the portal (Build.Dining.zone):
-- the grill tables, 2-tops and booths, the north banquette, the floor-seating platform, the hall's window ledges and
-- the service stations.
function Zones.Main.Dining(f)
	zoneRaft(f, "CoreSide", Plan.CORE_RAFT)
	for i, r in Plan.NORTH_RAFTS do
		zoneRaft(f, "North" .. i, r)
	end
	Build.Dining.zone(f, false)
end

-- East wing dining: the wing raft round C1-C3, then the wing's dining pieces (Build.Dining.zone): the banquette on
-- the portal glass with its tables, the 2-tops down the middle, the window bar on the east glass, the station.
function Zones.EastWing.Dining(f)
	zoneRaft(f, "Wing", Plan.WING_RAFT)
	Build.Dining.zone(f, true)
end

-- The open kitchen's layout: zTop, zWall (work tops, counter wall); xWall (the east wall's
-- inside face); clip(r) (a footprint stopped at that face and at the parked door leaf); pass;
-- line (the west counter), with cx, cy its centre and a0..a1 the run of its units, each
-- {name, b0, b1, plate, stock} (the appliance's span along the line, its plate, and on the
-- stockpot range stock = true), and bays, the fridge bays either side {a0, a1}; isl, ix, iy
-- (the island and its centre); block (the butcher block over its south half); dish, racks (the
-- dishwasher along its north edge and the rack stacks at its ends), sink, tap (the sink cut,
-- long along plan x, between the dishwasher and the island's middle, and the tap block);
-- butcher, butcherFront, zCase (the display case, the side it faces and its body's top);
-- shelves, each {rect, z0, z1}, from the lowest (the pantry); zClear (the underside of
-- anything hung over a walkway: above head height, as the lowest shelf); walkIn {y0, y1} (the
-- walk-in door's frame on the east wall, WALKIN_GAP north of the counter-wall piece) and
-- handSink {y0, y1} (between the walk-in's parked leaf and the kitchen door); printer (the
-- ticket printer on the pass); back (the upstand between the west facade and the kitchen,
-- standing inside the mullions).
local function kitchenLayout()
	local K = {}
	local zM = Plan.Z_MAIN
	K.zTop, K.zWall = zM + Plan.COUNTER_Z, zM + Plan.KITCHEN_COUNTER_H
	local k, d = Plan.KITCHEN, Plan.KITCHEN_DOOR
	local xWall = k[3] - Plan.ROOM_WALL
	K.xWall = xWall
	local leaf = { xWall - D.LEAF_T, d[2], xWall, d[2] + (d[2] - d[1]) }
	function K.clip(r)
		local x1 = math.min(r[3], xWall)
		if r[2] < leaf[4] and r[4] > leaf[2] then
			x1 = math.min(x1, leaf[1])
		end
		return { r[1], r[2], x1, r[4] }
	end
	local south = Plan.KITCHEN_SOUTH
	K.pass = K.clip(Plan.KITCHEN_PASS)
	local w = Plan.KITCHEN_WEST
	local line = { w[1], south[1][4], w[3], K.pass[2] }
	K.line = line
	-- the appliances centred along the west counter, LINE_UNIT each, from the south (the user's answer)
	local names = { "Griddle", "Range", "Range", "Griddle" }
	assert(#names == D.LINE_UNITS, "kitchenLayout: the line's units and Kit.Detail.LINE_UNITS disagree")
	local u = D.LINE_UNIT
	K.cx, K.cy = (line[1] + line[3]) / 2, (line[2] + line[4]) / 2
	K.a0, K.a1 = K.cy - #names * u / 2, K.cy + #names * u / 2
	K.units = {}
	local ranges = 0
	for i, name in names do
		local b0 = K.a0 + (i - 1) * u
		if name == "Range" then
			ranges += 1
		end
		table.insert(K.units, {
			name = name, b0 = b0, b1 = b0 + u, plate = Fitout.plate(line, "E", b0, b0 + u),
			stock = name == "Range" and ranges == 2, -- the second range carries the stockpots (H6)
		})
	end
	K.bays = { { line[2], K.a0 }, { K.a1, line[4] } }
	-- the island: the butcher block over its south half; along its north edge the dishwasher between
	-- two rack stacks; the sink between the dishwasher and the island's middle
	local isl = Plan.KITCHEN_ISLAND
	local ix, iy = (isl[1] + isl[3]) / 2, (isl[2] + isl[4]) / 2
	K.isl, K.ix, K.iy = isl, ix, iy
	local bi = D.BUTCHER_BLOCK_IN
	K.block = { isl[1] + bi, isl[2] + bi, isl[3] - bi, iy - bi }
	local dy1 = isl[4] - D.DISH_IN
	local dy0 = dy1 - D.DISH_D
	local rx0, rx1 = isl[1] + D.DISH_IN, isl[3] - D.DISH_IN
	K.racks = {
		{ rx0, dy1 - D.DISH_RACK_S, rx0 + D.DISH_RACK_S, dy1 },
		{ rx1 - D.DISH_RACK_S, dy1 - D.DISH_RACK_S, rx1, dy1 },
	}
	K.dish = { rx0 + D.DISH_RACK_S + D.DISH_GAP, dy0, rx1 - D.DISH_RACK_S - D.DISH_GAP, dy1 }
	local sy = (iy + dy0) / 2
	K.sink = { ix - D.SINK_L / 2, sy - D.SINK_W / 2, ix + D.SINK_L / 2, sy + D.SINK_W / 2 }
	K.tap = { K.sink[3], sy - D.TAP / 2, K.sink[3] + D.TAP, sy + D.TAP / 2 }
	K.butcher, K.butcherFront, K.zCase = rect(Plan.BUTCHER), "S", zM + D.BUTCHER_BODY_H
	K.zClear = zM + Plan.AVATAR_H + D.WALL_SHELF_CLEAR
	-- two wall shelves on the east wall's inside face, from the kitchen's south end to the door
	K.shelves = {}
	for i = 1, 2 do
		local z = K.zClear + (i - 1) * D.WALL_SHELF_STEP
		table.insert(K.shelves, { rect = { xWall - D.WALL_SHELF_D, k[2], xWall, d[1] }, z0 = z, z1 = z + D.WALL_SHELF_T })
	end
	-- the walk-in door north of the counter-wall piece, its leaf parked north of it; the hand sink
	-- centred between the leaf and the kitchen door
	local wy0 = 0
	for _, r in south do
		if r[3] >= xWall then
			wy0 = math.max(wy0, r[4])
		end
	end
	wy0 += D.WALKIN_GAP
	K.walkIn = { wy0, wy0 + D.WALKIN_W }
	local leafEnd = K.walkIn[2] + D.WALKIN_W - 2 * D.WALKIN_FRAME_W
	local hm = (leafEnd + d[1]) / 2
	K.handSink = { hm - D.HAND_SINK_W / 2, hm + D.HAND_SINK_W / 2 }
	-- the ticket printer at the pass's east end, inside the gantry's east post
	local px1 = K.pass[3] - D.GANTRY_IN - D.GANTRY_W - D.PRINTER_GAP
	local pm = (K.pass[2] + K.pass[4]) / 2
	K.printer = { px1 - D.PRINTER_W, pm - D.PRINTER_D / 2, px1, pm + D.PRINTER_D / 2 }
	local b = Plan.KITCHEN_BACK
	K.back = { b[1] + D.MULLION_D / 2, b[2], b[3], b[4] }
	return K
end

-- Open kitchen (F4, H1-H6): the kitchen raft; stainless counters on their plan footprints with
-- work tops at COUNTER_Z: the west counter as the cooking line (griddle, range, stockpot range,
-- griddle set in its top with burners, a grease lip, knob rails, knobs and doors under them,
-- fridge doors with displays either side) under a trough hood hung from the raft, the island
-- (the butcher block with its knife block over its south half; the dish pit's dishwasher, rack
-- stacks and sink over its north half) with doors on its west and east faces, the pass open to
-- north dining above its top with its heat-lamp gantry, ticket rail and printer; the glass
-- butcher case facing the hall between the KITCHEN_COUNTER_H counter-wall pieces with the meat
-- rail over the aisle behind it; a stainless upstand filling the strip between the west facade
-- and the kitchen up to KITCHEN_COUNTER_H, one part so its faces are flat (it closes the strip
-- behind the lounge sofas); on the east wall's inside face the two pantry shelves above head
-- height south of its door, the walk-in door with its strip curtain and parked leaf, and the
-- hand sink; the pot rack over the island. Where footprints overlap, the counter wall and the
-- pass keep the corners and the west counter runs between them; nothing passes the east wall's
-- inside face, and a counter that meets the wall where its door leaf is parked (Systems.Main)
-- stops at the leaf. The layout comes from kitchenLayout, shared with the kitchen's props.
function Zones.Main.Kitchen(f)
	local Service = Build.Service
	local zM = Plan.Z_MAIN
	local K = kitchenLayout()
	local zTop, zWall = K.zTop, K.zWall
	local zKick, zUnder = zM + D.KICK_H, zTop - D.TOP_T
	local line, cx, cy = K.line, K.cx, K.cy
	zoneRaft(f, "Kitchen", Plan.KITCHEN_RAFT)
	-- cooking line: the appliances centred along the west counter, fridge doors in the bays
	-- either side
	local m, flush = Kit.chunk("WestCounter")
	local cuts = {}
	for _, unit in K.units do
		table.insert(cuts, { unit.plate, D.TOP_T })
	end
	Fitout.counter(m, "Counter", line, zM, zTop, P.Stainless, { kick = { E = true }, fronts = { E = true }, cuts = cuts })
	for _, unit in K.units do
		Fitout.appliance(m, unit.name, line, "E", unit.b0, unit.b1, zM, zTop)
	end
	for _, bay in K.bays do
		Fitout.doors(m, "FridgeDoor", line, "E", bay[1], bay[2], zKick, zUnder - D.SEAM_W, P.Stainless)
	end
	Service.lineFittings(m, line, K.units, K.bays, zTop, zKick, zUnder - D.SEAM_W)
	flush(f)
	-- the trough hood over the appliances, its hangers under the raft's west fascia where the
	-- hood's centreline lies west of the raft
	m, flush = Kit.chunk("TroughHood")
	local hx = math.max(cx, Plan.KITCHEN_RAFT[1] + D.FASCIA_T / 2)
	Fitout.troughHood(m, cx, cy, zTop + D.TROUGH_CLEAR, hx, Plan.Z_RAFT)
	flush(f)
	-- island: the sink in its north half with the tap block on the basin's east end
	m, flush = Kit.chunk("Island")
	local isl, sink, tap = K.isl, K.sink, K.tap
	Fitout.counter(m, "Island", isl, zM, zTop, P.Stainless, {
		kick = { S = true, N = true, W = true, E = true }, fronts = { W = true, E = true }, seams = { S = true, N = true },
		cuts = { { sink, D.SINK_D } },
	})
	local zSink = zTop - D.SINK_D
	Kit.box(m, "Basin", sink[1], sink[2], zSink, sink[3], sink[4], zSink + D.TOP_T, P.Stainless,
		{ color = Kit.tone(P.Stainless[2], -D.SINK_TONE) })
	Kit.box(m, "Tap", tap[1], tap[2], zTop, tap[3], tap[4], zTop + D.TAP_H, P.Stainless)
	for _, side in { "W", "E" } do
		Fitout.doors(m, "Door", isl, side, isl[2], isl[4], zKick, zUnder - D.SEAM_W, P.Stainless)
	end
	flush(f)
	m, flush = Kit.chunk("ButcherBlock")
	Service.butcherBlock(m, K.block, zTop)
	flush(f)
	m, flush = Kit.chunk("DishPit")
	Service.dishPit(m, K.dish, K.racks, zTop)
	flush(f)
	m, flush = Kit.chunk("PotRack")
	Service.potRack(m, isl, K.zClear, Plan.Z_RAFT)
	flush(f)
	-- pass: panel seams on its dining face; the gantry, ticket rail and printer on it
	m, flush = Kit.chunk("Pass")
	Fitout.counter(m, "Pass", K.pass, zM, zTop, P.Stainless, { kick = { S = true, N = true }, seams = { N = true } })
	Service.pass(m, K.pass, zTop, K.printer)
	flush(f)
	-- butcher display facing the hall, between the counter-wall pieces; the meat rail behind it
	m, flush = Kit.chunk("ButcherDisplay")
	Fitout.displayCase(m, K.butcher, K.butcherFront, zM, K.zCase, zWall)
	flush(f)
	m, flush = Kit.chunk("MeatRail")
	Service.meatRail(m, K.butcher, K.zClear, Plan.Z_RAFT)
	flush(f)
	for _, r in Plan.KITCHEN_SOUTH do
		local c = K.clip(r)
		m, flush = Kit.chunk("CounterWall_" .. c[1])
		-- full height to zWall: structure, locked
		Kit.structural(Fitout.block(m, "CounterWall", c, zM, zWall, F.KitchenWall, { kick = { S = true, N = true } }))
		flush(f)
	end
	m, flush = Kit.chunk("BackUpstand")
	local b = K.back
	Kit.structural(Kit.box(m, "BackUpstand", b[1], b[2], zM, b[3], b[4], zWall, F.KitchenWall))
	flush(f)
	-- wall shelves on the east wall's inside face, from the kitchen's south end to the door
	m, flush = Kit.chunk("WallShelves")
	for _, s in K.shelves do
		local r = s.rect
		Kit.box(m, "WallShelf", r[1], r[2], s.z0, r[3], r[4], s.z1, P.Stainless)
	end
	flush(f)
	m, flush = Kit.chunk("WalkIn")
	Service.walkIn(m, K.xWall, K.walkIn[1], K.walkIn[2], zM, zM + D.WALKIN_H)
	flush(f)
	m, flush = Kit.chunk("HandSink")
	Service.handSink(m, K.xWall, K.handSink[1], K.handSink[2], zTop)
	flush(f)
end

-- The hall's water (K2): a ripple sheet over each channel (Build.Service.ripples).
function Zones.Main.Water(f)
	Build.Service.ripples(f)
end

-- Terrace: every terrace grill but the slice's (Systems.Portal); a patio heater at each of
-- Plan.HEATERS; a string of lights over each terrace grill's row from glass line to glass
-- line, its one real light over the grill (Build.Service.lightString); and the drinks cart
-- (Build.Service.cart, Plan's CART_*: phase 6b2).
function Zones.Portal.Terrace(f)
	local Service = Build.Service
	for i, t in Tables.terrace() do
		if i > 1 then
			terraceGrill(f, t[2])
		end
	end
	for _, h in Plan.HEATERS do
		local m, flush = Kit.chunk("Heater_" .. h[2])
		Service.heater(m, h[1], h[2], Plan.Z_MAIN)
		flush(f)
	end
	for _, t in Tables.terrace() do
		local m, flush = Kit.chunk("LightString_" .. t[2])
		Service.lightString(m, t[2], t[1])
		flush(f)
	end
	local m, flush = Kit.chunk(Kit.Cart.Model)
	Service.cart(m)
	flush(f)
end

-- Lawn: every cabana but the slice's (Systems.Portal), and the low game table with its floor
-- cushions at Plan.GAME_TABLE.
function Zones.Portal.Lawn(f)
	for _, cy in Plan.CABANA_Y do
		if cy ~= Plan.CABANA_Y[1] then
			cabana(f, cy)
		end
	end
	local m, flush = Kit.chunk("GameTable")
	local g = Plan.GAME_TABLE
	Build.Service.gameTable(m, g[1], g[2], Plan.Z_MAIN + Plan.LAWN_RISE)
	flush(f)
end

-- Garden (F8, F10, J4): in each planter bay a board-formed concrete trough with low grass and
-- one multi-stem angular tree (Bark stems, Foliage tips, its own seed per bay; segments that start
-- below head height collide, the rest are decor; its canopy sways), except the pine bays
-- (Plan.PINE_BAYS), which grow a pine, and the herb bay (Plan.HERB_BAY), which keeps its tree in an
-- oak-edged herb box; at each open end a row of very rich oak loungers (Build.Service.lounger) with
-- two umbrellas in the gaps after the UMBRELLA_GAPS loungers and a long dark-stone bench, their backs
-- toward the portal's middle, facing out; on each end's balustrade a lean rail (with Kit.Room.Built up to the opening's
-- west gate post); and the telescopes (Plan.TELESCOPES; with Kit.Room.Built those outside the opening), looking out of
-- the nearer end.
function Zones.Portal.Garden(f)
	local Service = Build.Service
	local zM = Plan.Z_MAIN
	local zRim = zM + Plan.PLANTER_H
	local zGrass = zRim - D.PLANTER_GRASS_DROP
	local collide = zM + Plan.AVATAR_H
	for i, r in Plan.PLANTER_BAYS do
		local m, flush = Kit.chunk("Planter_" .. r[2])
		Fitout.trough(m, rect(r), zM, zRim, zGrass, P.Concrete, P.Lawn)
		local x, y = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		-- PINE_BAYS and HERB_BAY are render_plan.py's 0-based bay indices: Luau's bay i is index i - 1
		if table.find(Plan.PINE_BAYS, i - 1) then
			Service.pine(m, x, y, zGrass, D.PLANTER_TREE_SEED + i, collide)
		else
			Fitout.tree(m, x, y, zGrass, {
				height = D.PLANTER_TREE_H, trunk = D.PLANTER_TREE_TRUNK, stems = D.PLANTER_TREE_STEMS,
				levels = D.PLANTER_TREE_LEVELS, lean = D.PLANTER_TREE_LEAN, kink = D.PLANTER_TREE_KINK,
				branch = D.PLANTER_TREE_BRANCH, branchLen = D.PLANTER_TREE_BRANCH_LEN, taper = D.PLANTER_TREE_TAPER,
				seed = D.PLANTER_TREE_SEED + i, finish = P.Bark, collideBelow = collide,
				foliage = { finish = P.Foliage, size = D.FOLIAGE }, sway = true,
			})
		end
		if i - 1 == Plan.HERB_BAY then
			Service.herbs(m, rect(r), zGrass)
		end
		flush(f)
	end
	-- a row at the north end faces north (yaw 0) with its backs on the south side, and the
	-- other way round at the south end
	local function facing(row)
		if (row[1] + row[2]) / 2 > PLATE / 2 then
			return "S", 0
		end
		return "N", 180
	end
	local h = Plan.LOUNGER_HALF
	local lx = Plan.LOUNGER_X
	for _, row in Plan.LOUNGER_ROWS do
		local back, yaw = facing(row)
		for _, x in lx do
			local m, flush = Kit.chunk("Lounger_" .. x .. "_" .. row[1])
			Service.lounger(m, { x - h, row[1], x + h, row[2] }, back, zM, zM + D.LOUNGER_Z + D.CUSHION_T,
				zM + D.LOUNGER_BACK_H, yaw)
			flush(f)
		end
		for _, g in D.UMBRELLA_GAPS do
			local ux = (lx[g] + lx[g + 1]) / 2
			local m, flush = Kit.chunk("Umbrella_" .. ux .. "_" .. row[1])
			Service.umbrella(m, ux, (row[1] + row[2]) / 2, zM)
			flush(f)
		end
	end
	-- a side table in each gap (Plan.LOUNGER_TABLE_X, at the row's middle), each its own chunk outside any lounger's
	-- Model so SeatServe finds its top for the loungers either side; an umbrella gap's pole stands through its middle
	local th = Plan.LOUNGER_TABLE_HALF
	for _, row in Plan.LOUNGER_ROWS do
		local ty = (row[1] + row[2]) / 2
		for _, tx in Plan.LOUNGER_TABLE_X do
			local m, flush = Kit.chunk("LoungerTable_" .. tx .. "_" .. row[1])
			Fitout.loungeTable(m, { tx - th, ty - th, tx + th, ty + th }, zM, zM + Plan.LOUNGE_TABLE_H, P.Oak, {
				legs = { frame = P.Oak, trim = P.Brass, joinery = P.Walnut },
			})
			flush(f)
		end
	end
	local bx = Plan.BENCH_X
	for _, row in Plan.BENCH_ROWS do
		local _, yaw = facing(row)
		local m, flush = Kit.chunk("Bench_" .. row[1])
		Fitout.bench(m, { bx[1], row[1], bx[2], row[2] }, zM, zM + Plan.SEAT_Z, yaw, P.BlackStone)
		flush(f)
	end
	-- with Kit.Room.Built, the corridor ends' opening (the user, 21.19: "Yes, drop and shorten"; Kit.Room.Gate, a
	-- frozen-Plan change on the user's word): a lean rail stops on the west gate post (Kit.Room.LeanRailEnd), one lying
	-- wholly east of it is not built, and a telescope standing inside the opening is not built
	local built, gate, railEnd = Kit.Room.Built, Kit.Room.Gate, Kit.Room.LeanRailEnd
	for _, r in Plan.LEAN_RAILS do
		if not built or r[1] < railEnd then
			local m, flush = Kit.chunk("LeanRail_" .. r[2])
			Service.leanRail(m, if built then { r[1], r[2], math.min(r[3], railEnd), r[4] } else r, zM)
			flush(f)
		end
	end
	for _, t in Plan.TELESCOPES do
		if not built or t[1] <= gate[1] or t[1] >= gate[2] then
			local m, flush = Kit.chunk("Telescope_" .. t[1] .. "_" .. t[2])
			Service.telescope(m, t[1], t[2], zM, if t[2] < PLATE / 2 then -1 else 1)
			flush(f)
		end
	end
end

-- ---------------------------------------------------------------- lower-floor fit-out
-- Layouts shared by the lower floor's zones and their props. Heights are read from Plan above the
-- lower floor zL.
local zL = Plan.Z_LOWER
local ALL_SIDES = { S = true, N = true, W = true, E = true }
local OPPOSITE = { S = "N", N = "S", W = "E", E = "W" }
local FACING = { N = 0, S = 180, W = 90, E = -90 } -- the plan yaw of a seat facing toward a side
local ROOM_SEATS = 4 -- HWA lower's grill tables (private rooms, open floor) seat 4 (README section 11)
-- HWA lower's grill tables (phase 5c2): Korean modern chairs (A1), the detailed table (A7-A10), its finishes also the
-- soban's (Fitout.soban: field, border, inlay, well, frame), and the floor cushions'
local HWA_CHAIR = {
	frame = F.LowerSeat, seat = F.HwaSeat, piping = F.HwaPiping, trim = F.HwaTrim, joinery = F.HwaJoinery,
	wear = F.HwaPiping,
}
local HWA_TABLE = {
	field = F.HwaTop, border = F.HwaTop, inlay = F.HwaTrim, well = F.GrillWell, cabinet = P.Hood, trim = F.HwaTrim,
}
local HWA_SOBAN =
	{ field = F.LowerSeat, border = F.LowerSeat, inlay = F.HwaTrim, well = F.GrillWell, frame = F.LowerSeat }
local WEST_SOBAN = "Soban" -- the west platform's soban: its chunk's name, which the food runtime keys its grill by
local HWA_CUSHION = { seat = F.HwaSeat, piping = F.HwaPiping, tassel = F.HwaTrim }
-- HWA lower's detailed stools (communal, glass bar; phase 5c2): charcoal wool on walnut frames, brass trim
local HWA_STOOL = { seat = F.HwaSeat, piping = F.HwaPiping, frame = F.LowerSeat, trim = F.HwaTrim }
-- the glass bar's under-bar stations in order along it (Fitout.underBar): no glass washer, whose rack's glasses would
-- be transparent behind the bar's Glass
local HWA_STATIONS = { "mat", "well", "garnish", "mat", "garnish", "well", "mat" }
-- the communal duct (E5): dark sheet, dark joint collars, brass hangers; its louvres (E7): brass frames, dark blades
local HWA_DUCT_FINISH = { body = P.Hood, collar = P.Grate, hanger = F.HwaTrim }
local HWA_LOUVRE_FINISH = { frame = F.HwaTrim, blade = P.Grate }
-- HWA lower's hidden downlights (item 5): a black ring round a recessed diffuser; its ceiling services (I6): brass
-- sprinklers, black detectors and plates, dark grilles, in this repeating order over the services' points
local HWA_DOWNLIGHT_FINISH = { ring = P.Hood, glow = P.Glow }
local HWA_SERVICE_FINISH = { trim = F.HwaTrim, body = P.Hood, grille = P.Grate }
local HWA_SERVICES = { "sprinkler", "detector", "sprinkler", "speaker", "sprinkler", "diffuser" }

-- Square rect of half-side h centred on plan (x, y).
local function square(x, y, h)
	return { x - h, y - h, x + h, y + h }
end

-- ECLIPSE's furniture finishes (phase 5c1): stools; table, ledge and bar tops (A7: a polished field, a
-- black border, a brass inlay); ledges; upholstered seating.
local CLUB_STOOL = { seat = F.ClubSeat, piping = F.ClubPiping, frame = F.ClubFurniture, trim = F.ClubTrim }
local CLUB_TOP = { field = F.ClubTop, border = F.ClubFurniture, inlay = F.ClubTrim }
-- UMBRA's bar stools (C8): teal velvet with gold piping on lacquer legs with gold sabots
local UMBRA_STOOL = { seat = F.UmbraSeat, piping = F.UmbraPiping, frame = F.UmbraFrame, trim = F.UmbraGold }
local CLUB_LEDGE = { top = F.ClubTop, frame = F.ClubFurniture, trim = F.ClubTrim }
local CLUB_SEATING = {
	seat = F.ClubSeat, piping = F.ClubPiping, frame = F.ClubFurniture, top = F.ClubTop, trim = F.ClubTrim, throw = F.ClubThrow,
}
-- the service bar's under-bar stations in order along it (Fitout.underBar): two bartenders' stations either
-- side of the glass washer, each a mat with its tools, an ice well and a garnish tray
local CLUB_STATIONS = { "mat", "well", "garnish", "washer", "garnish", "well", "mat" }

-- The lower floor's three bars, each: its counter (rect) with the front on side `front`, the
-- counter's finish, `edge` (the Fitout.block option, "brass" or "led", on the front's top edge),
-- `line` (the brass line's finish, default Brass) and the foot rail's finish; stools along the
-- front at `stools` (plan positions along it), with their seat and post finishes; the back-bar
-- (rect), the wall side it stands against, its finish, its shelves' finish (default its finish) and
-- its strips' finish; and the two bottle finishes on it, in turn. The glass bar's bottles are
-- opaque: it is glass on three sides, and Roblox does not draw a transparent part behind Glass.
-- tablet: its menu place (phase 6b2, a Kit.Bars.Places entry's), whose first group's tablet place stands on its counter.
local function lowerBars()
	return {
		Bar = {
			counter = rect(Plan.BAR_COUNTER), front = "N", finish = P.Walnut, edge = "brass", rail = P.Brass,
			tablet = "GlassBar",
			stools = Plan.BAR_STOOLS, seat = F.LowerSeat, post = P.Hood,
			back = rect(Plan.BACK_BAR), wall = "S", backFinish = P.Walnut, glow = P.Glow, glowLight = "BackBar",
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
			stoolKind = "counter", stoolFinishes = HWA_STOOL, stoolOpts = { back = true, joinery = F.HwaJoinery, swivel = true },
			backOpts = { mirrors = { mirror = F.HwaMirror, frame = F.HwaTrim } },
		},
		Service = {
			counter = rect(Plan.SERVICE_BAR), front = "E", finish = F.ClubFurniture, edge = "led", tablet = "Eclipse",
			rail = F.ClubTrim, stools = Plan.SERVICE_STOOLS, seat = F.ClubFurniture, post = P.Hood,
			back = rect(Plan.SERVICE_BACK), wall = "W", backFinish = F.ClubFurniture, glow = P.LedWhite,
			glowLight = "BackBarLed",
			bottles = { P.SojuGlass, P.BrownGlass },
			-- phase 5c1: the C2 front and C3 under-bar (Fitout.barCounter, Fitout.underBar), a beer tower on the
			-- top's staff half, the detailed backless stools (C8), the back-bar's under-glow
			detail = {
				counter = { body = F.ClubFurniture, top = F.ClubTop, bumper = F.ClubSeat, kick = F.ClubTrim, led = P.LedWhite },
				underBar = { steel = F.ClubSteel, mat = F.ClubPiping, ice = F.ClubIce },
				stations = CLUB_STATIONS,
				tower = { steel = F.ClubSteel, mat = F.ClubPiping, handles = { F.ClubFixture, P.Ceramic } },
				railBottles = F.ClubBottles,
			},
			stoolKind = "bar", stoolFinishes = CLUB_STOOL,
			backOpts = { underGlow = P.LedWhite },
		},
		Umbra = {
			counter = rect(Plan.UMBRA_BAR), front = "S", finish = P.BlackStone, edge = "brass", line = F.UmbraGold,
			tablet = "Umbra",
			rail = F.UmbraGold, stools = Plan.UMBRA_STOOLS, seat = F.UmbraSeat, post = F.UmbraFrame,
			back = rect(Plan.UMBRA_BACK), wall = "N", backFinish = F.UmbraFrame, shelf = P.Walnut, glow = P.Glow,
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
			stoolKind = "counter", stoolFinishes = UMBRA_STOOL, stoolOpts = { back = true, swivel = true },
			backOpts = { mirrors = { mirror = F.UmbraMirror, frame = F.UmbraGold } },
		},
	}
end

-- The stool centres {x, y} of bar b: BAR_STOOL_SET out from its counter's front, at its stools.
local function barStools(b)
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
local function barPlace(place)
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
local function barTabletAt(b)
	if not b.tablet then
		return nil
	end
	local r, inset = b.counter, Kit.Food.Table.TabletInset
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local at = ({ N = { cx, r[4] - inset }, S = { cx, r[2] + inset }, E = { r[3] - inset, cy },
		W = { r[1] + inset, cy } })[b.front]
	return CFrame.new(Kit.world(at[1], at[2], zL + Plan.COUNTER_Z)) * Kit.yaw(FACING[OPPOSITE[b.front]])
end

-- Bar b (lowerBars): the counter up to COUNTER_Z on a kick all round, its edge line and the foot
-- rail along its front at FOOTREST_Z; the bar stools facing it, their seats' tops at BAR_SEAT_Z;
-- the back-bar against its wall, cabinet to COUNTER_Z, panel to DOOR_H. With b.tablet (phase 6b2,
-- decision 24) its tablet place (Kit.tabletPlace) at barTabletAt; its seats are named once the zones
-- it serves are built (Build.placeSeats).
local function lowerBar(f, name, b)
	local zTop = zL + Plan.COUNTER_Z
	local m, flush = Kit.chunk(name .. "Counter")
	local d = b.detail
	if d then
		local staff = OPPOSITE[b.front]
		local zWork = Fitout.barCounter(m, "Counter", b.counter, b.front, zL, zTop, d.counter,
			{ underBar = true, ledLight = "Led", edge = b.edge })
		Fitout.underBar(m, b.counter, staff, zWork, d.stations, d.underBar)
		-- the beer tower in the middle of the top's staff half, its taps toward the staff
		local r = b.counter
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local q = Fitout.underBarLayout(r, staff, zWork, d.stations).rail
		local tx, ty = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2
		local alongX = b.front == "N" or b.front == "S"
		Club.beerTower(m, alongX and cx or (tx + cx) / 2, alongX and (ty + cy) / 2 or cy, zTop, Club.SIDE_YAW[staff],
			d.tower)
	else
		Fitout.block(m, "Counter", b.counter, zL, zTop, b.finish,
			{ kick = ALL_SIDES, [b.edge] = b.front, lineFinish = b.line })
	end
	Fitout.footRail(m, b.counter, b.front, zL + Plan.FOOTREST_Z, b.rail)
	if b.tablet then
		local bar = barPlace(b.tablet)
		local top = assert(m:FindFirstChild("CounterTop"), "lowerBar: " .. name .. " has no CounterTop")
		local g = bar.groups[1]
		Kit.tabletPlace(top, barTabletAt(b), bar.place, g.key, g.name)
	end
	flush(f)
	m, flush = Kit.chunk(name .. "Stools")
	for i, c in barStools(b) do
		if b.stoolKind then
			Furniture.stool(m, "Stool_" .. i, c[1], c[2], FACING[OPPOSITE[b.front]], zL, zL + Plan.BAR_SEAT_Z, b.stoolKind,
				b.stoolFinishes, b.stoolOpts)
		else
			Furniture.stool(m, "Stool_" .. i, c[1], c[2], FACING[OPPOSITE[b.front]], zL, zL + Plan.BAR_SEAT_Z, "post",
				{ seat = b.seat, post = b.post })
		end
	end
	flush(f)
	m, flush = Kit.chunk(name .. "BackBar")
	Fitout.backBar(m, b.back, b.wall, zL, zTop, zL + Plan.DOOR_H, b.backFinish, b.glow, b.shelf, b.glowLight, b.backOpts)
	flush(f)
end

-- The communal counter (F19): its rect and top (table height), its ember trench (TRENCH_W wide on
-- the centreline, TRENCH_INSET in from each end) and the grate's top (GRATE_DROP under the counter's), and its two rows
-- of stools, south then north, each {side, sign (-1 south, +1 north), edge (the counter's long side it sits along),
-- stools} with the stools' centres COMMUNAL_STOOL_SET out from that long side, west to east.
local function communal()
	local c = rect(Plan.COMMUNAL)
	local mid, w = (c[2] + c[4]) / 2, Plan.TRENCH_W / 2
	local zTop = zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
	local C = {
		counter = c,
		zTop = zTop,
		zGrate = zTop - D.GRATE_DROP,
		trench = { c[1] + Plan.TRENCH_INSET, mid - w, c[3] - Plan.TRENCH_INSET, mid + w },
		rows = {},
	}
	for _, row in { { "S", -1, c[2] }, { "N", 1, c[4] } } do
		local stools = {}
		for _, x in Plan.COMMUNAL_STOOLS do
			table.insert(stools, { x, row[3] + row[2] * Plan.COMMUNAL_STOOL_SET })
		end
		table.insert(C.rows, { side = row[1], sign = row[2], edge = row[3], stools = stools })
	end
	return C
end

-- The communal counter's grill sections (6b1, brief 22 item 7): the NPCs' seat groups at the counter, so a section and
-- a party's group are the same stools. SeatGroups.rows (ServerScriptService.DalbitNpcs.SeatGroups, the one owner of
-- the grouping) over the rows' stools along the counter, Kit.Npc.CommunalRun facing pairs a section, as
-- SeatGroups.scan groups the built Stools_S and Stools_N. Returns the sections west to east, each {key (Kit.Grills
-- Communal key and its number), members ({row, stool} indices into C.rows), x0, x1 (its span along the trench: the
-- trench's ends at the counter's ends, else half way between its end stools and its neighbours')}, and of[row][stool],
-- the stool's section number.
local function communalSections(C)
	local npcs = game:GetService("ServerScriptService"):FindFirstChild("DalbitNpcs")
	local module = npcs and npcs:FindFirstChild("SeatGroups")
	assert(module, "communalSections: no ServerScriptService.DalbitNpcs.SeatGroups (the grill sections are its groups)")
	local SeatGroups = require(module)
	local positions, of = {}, {}
	for r, row in C.rows do
		positions[r], of[r] = {}, {}
		for i, s in row.stools do
			positions[r][i] = s[1]
		end
	end
	local sections = {}
	for k, group in SeatGroups.rows(positions, Kit.Npc.CommunalRun) do
		local lo, hi = math.huge, -math.huge
		for _, ri in group do
			of[ri[1]][ri[2]] = k
			local x = positions[ri[1]][ri[2]]
			lo, hi = math.min(lo, x), math.max(hi, x)
		end
		sections[k] = { key = Kit.Grills.Communal.Key .. k, members = group, lo = lo, hi = hi }
	end
	local t = C.trench
	for k, s in sections do
		s.x0 = k == 1 and t[1] or (sections[k - 1].hi + s.lo) / 2
		s.x1 = k == #sections and t[3] or (s.hi + sections[k + 1].lo) / 2
	end
	return sections, of
end

-- The free span along the counter between a row's places at its stools i and i + 1: from one place's reach to the
-- next's (Build.Props.placeReach); a diner on the south row faces north, their right hand east, the other way round on
-- the north.
local function communalGap(row, i)
	local reach = Build.Props.placeReach()
	local east, west = row.sign < 0 and reach.right or reach.left, row.sign < 0 and reach.left or reach.right
	return row.stools[i][1] + east, row.stools[i + 1][1] - west
end

-- A U booth's square rect with its south-west corner at plan (x0, y0); the lower floor's booths
-- open north, their back arm on the south side.
local function booth(x0, y0)
	return { x0, y0, x0 + Plan.BOOTH, y0 + Plan.BOOTH }
end
-- A VIP booth's table's two places, plan {x, y} on its middle line across the booth: the champagne tower's
-- (Kit.Bars.Tower.PlaceName, Footprint round) toward the open north end and the bottle service's (Props.bottleService,
-- its tray TRAY_W deep with its rim) toward the back, the table's depth left over shared equally by the three gaps
-- (the table's edge, between them, the table's edge).
local function vipTablePlaces(x0)
	local c = Fitout.boothTable(booth(x0, Plan.VIP_BOOTH_Y), "S")
	local h, rt, rs = Plan.BOOTH_TABLE_HALF, Kit.Bars.Tower.Footprint, D.TRAY_W / 2 + D.TRAY_RIM
	local gap = (2 * h - 2 * rt - 2 * rs) / 3
	assert(gap > 0, "vipTablePlaces: a VIP booth's table holds the tower and the bottle service")
	return { c[1], c[2] + h - gap - rt }, { c[1], c[2] - h + gap + rs }
end
-- ECLIPSE's VIP booths (A11): black frames, ClubLeather cushions with welts, tufted back pads, brass-inlaid
-- cap rails, lit toe recesses, the A7 table on a turned pedestal
local CLUB_BOOTH = {
	frame = F.ClubFurniture, back = F.ClubFurniture, cushion = F.ClubSeat, table = F.ClubFurniture,
	pad = F.ClubSeat, tuft = F.ClubPiping, rail = { finish = F.ClubFurniture, inlay = F.ClubTrim },
	plinth = { line = F.ClubLine, light = "Led" }, welt = F.ClubPiping, top = CLUB_TOP, trim = F.ClubTrim,
}
-- UMBRA's furniture (phase 5c2; its own fabrics, item 7): teal velvet seats with gold piping on lacquer frames
-- with gold sabots and trim, cream throws, lacquer-topped shelves; table tops (A7) a dark-stone field in a lacquer
-- border with a gold inlay; its small round tables on turned lacquer pedestals with gold collars, a spider plate
-- and a disc base with a gold rim; the card table's top a teal baize field
local UMBRA_SEATING = {
	seat = F.UmbraSeat, piping = F.UmbraPiping, frame = F.UmbraFrame, trim = F.UmbraGold, throw = F.UmbraThrow,
	top = F.UmbraFrame,
}
local UMBRA_TOP = { field = P.BlackStone, border = F.UmbraFrame, inlay = F.UmbraGold }
local UMBRA_ROUND = { top = UMBRA_TOP, collar = F.UmbraGold, spider = F.UmbraFrame, base = { trim = F.UmbraGold } }
local UMBRA_CARD = {
	top = { field = F.UmbraSeat, border = F.UmbraFrame, inlay = F.UmbraGold }, frame = F.UmbraFrame, trim = F.UmbraGold,
}
-- UMBRA's booths stand on the tinted glass (A11): low lacquered backs with tufted teal pads under gold-inlaid
-- lacquer cap rails, welted teal cushions on an unlit toe recess, round A7 tables with gold rims on turned
-- pedestals
local UMBRA_BOOTH = {
	frame = F.UmbraFrame, back = F.UmbraFrame, cushion = F.UmbraSeat, table = F.UmbraFrame, rim = F.UmbraGold,
	pad = F.UmbraSeat, tuft = F.UmbraPiping, rail = { finish = F.UmbraFrame, inlay = F.UmbraGold }, plinth = {},
	welt = F.UmbraPiping, top = UMBRA_TOP, trim = F.UmbraGold,
}

-- The club DJ's plinth top, and the console's rect and top on the plinth.
local function clubConsole()
	local zP = zL + Plan.DJ_PLINTH
	return zP, rect(Plan.DJ_CLUB), zP + Plan.COUNTER_Z
end

-- UMBRA's two bookcase doors (F17), each: its name; the closed leaf's rect in its opening, as deep as
-- the wall less LEAF_T and flush with UMBRA's face; the side its shelves face (HWA, ECLIPSE); the
-- opening's width; and its hinge on UMBRA's face (UMBRA_DOOR's north jamb, SPEAK_DOOR's east
-- jamb), about which it is parked swung DOOR_SWING into UMBRA, flat on the wall over its plan
-- footprint (UMBRA_DOOR_LEAF, SPEAK_DOOR_LEAF); hint: the leaf carries the bookcase hint (item 9), a lit shelf and
-- the F8 lever book; club marks the one into ECLIPSE. Its UMBRA side (5c3-29): the wall face it opens in, as a wall
-- line (axis, c, out into UMBRA), the opening a0..a1 along it, and the hinge's position a along it.
local function bookcases()
	local iw, py = Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y
	local ud, sd = Plan.UMBRA_DOOR, Plan.SPEAK_DOOR
	return {
		{
			name = "Bookcase_Hwa", r = { Plan.INT_X + D.LEAF_T, ud[1], iw, ud[2] }, face = "W", width = ud[2] - ud[1],
			hinge = { iw, ud[2] }, hint = true, axis = "y", c = iw, out = 1, a0 = ud[1], a1 = ud[2], hingeA = ud[2],
		},
		{
			name = "Bookcase_Eclipse", r = { sd[1], py, sd[2], py + Plan.PARTITION_T - D.LEAF_T }, face = "N",
			width = sd[2] - sd[1], hinge = { sd[2], py }, club = true, axis = "x", c = py, out = -1, a0 = sd[1],
			a1 = sd[2], hingeA = sd[2],
		},
	}
end

-- A bookcase door's casing on UMBRA's face (5c3-29), for bookcases() entry b: CASING_W members CASING_PROUD off the
-- face, up the latch-side jamb and across the head over DOOR_H; none on the hinge side, where the leaf turns through
-- and parks flat on the wall. The leaf's far corner sweeps a circle of radius hypot(width, the leaf's depth) about the
-- hinge, a little past the latch jamb, so the casing's inner edge stands that radius from the hinge (clear of the
-- swing, a narrow reveal of wall between it and the opening). Returns: latch, the side of the hinge the latch is on
-- (+1/-1 along the face); inner and outer, the jamb's edges along the face; zHead, the head's centre line.
local function doorCasing(b)
	local depth = (b.axis == "y") and (b.r[3] - b.r[1]) or (b.r[4] - b.r[2])
	local latch = (b.a0 < b.hingeA) and -1 or 1
	local inner = b.hingeA + latch * math.sqrt(b.width * b.width + depth * depth)
	return {
		latch = latch, inner = inner, outer = inner + latch * D.CASING_W, zHead = zL + Plan.DOOR_H + D.CASING_W / 2,
	}
end

-- The casing (doorCasing) of bookcase door b in model m: a Kit.run from the latch jamb's foot up and across the head
-- to the hinge line, each piece structure (fixed architecture, as the casings 5c3-22 locks); its finish UmbraGold,
-- UMBRA's brass (README section 7).
local function umbraDoorCasing(m, b)
	local k, w, d = doorCasing(b), D.CASING_W, D.CASING_PROUD
	local o = b.c + b.out * d / 2
	local function pt(a, z)
		return b.axis == "x" and { a, o, z } or { o, a, z }
	end
	local a = (k.inner + k.outer) / 2
	for _, p in Kit.run(m, "DoorCasing", { pt(a, zL), pt(a, k.zHead), pt(b.hingeA, k.zHead) },
		{ across = w, depth = d, normal = b.axis == "x" and { 0, b.out, 0 } or { b.out, 0, 0 } }, F.UmbraGold) do
		Kit.structural(p)
	end
end

-- The UMBRA face's hardware on bookcase leaf b, built closed in its model m (5c3-29), so it swings with the leaf: a
-- push plate PUSH_PLATE_W by PUSH_PLATE_H, HARDWARE_T on the leaf's UMBRA face, and over it a pull bar DOOR_PULL_L
-- long on two standoffs DOOR_PULL_SET out, both DOOR_PULL_IN in from the latch edge and centred COUNTER_Z up (a
-- hand's height), as the club's door pull; in UmbraGold, decor. The leaf opens into UMBRA, so it is pulled from
-- here. Parked open, its UMBRA face lies on the wall and the hardware sits in it, out of sight.
local function umbraDoorHardware(m, b)
	local latch = doorCasing(b).latch
	local edge = (latch < 0) and b.a0 or b.a1
	local a = edge - latch * D.DOOR_PULL_IN
	local zc, hl, pr, set = zL + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_R, D.DOOR_PULL_SET
	local function wp(o, z)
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
	Kit.box(m, "PushPlate", math.min(x0, x1) - px, math.min(y0, y1) - py, zc - D.PUSH_PLATE_H / 2,
		math.max(x0, x1) + px, math.max(y0, y1) + py, zc + D.PUSH_PLATE_H / 2, F.UmbraGold, { decor = true })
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
			r = r, facing = facing, back = back, glass = onTintedGlass(alongX and "x" or "y", faceOf[back]),
			tables = {},
		}
		for _, a in Plan.UMBRA_BANQUETTE_TABLES[i] do
			local tc = faceOf[facing] + sign * (Plan.CLUB_CHAIR_GAP + Plan.CLUB_TABLE_HALF)
			local cc = tc + sign * Plan.CLUB_CHAIR_OFF
			table.insert(run.tables, {
				a = a, tableAt = alongX and { a, tc } or { tc, a }, chairAt = alongX and { a, cc } or { cc, a },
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
local function clusterSeats(c)
	local out = {}
	for _, s in c[4] do
		local th = s[1] + c[3]
		local t = math.rad(th)
		table.insert(out, { x = c[1] + s[2] * math.cos(t), y = c[2] + s[2] * math.sin(t), n = s[3], yaw = th + 90 + s[4] })
	end
	return out
end

-- Whether plan point p is one of Plan.UMBRA_CHANDELIERS (they hang over the clusters with a rug).
local function underChandelier(x, y)
	for _, c in Plan.UMBRA_CHANDELIERS do
		if c[1] == x and c[2] == y then
			return true
		end
	end
	return false
end

-- Whether UMBRA cluster c's table is the card table (Plan.UMBRA_CARD_TABLE, F4).
local function isCardTable(c)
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
		table.insert(out, { t[1], t[2], zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T, Plan.BOOTH_TABLE_HALF, kind = "booth" })
	end
	return out
end

-- UMBRA's two wall faces (its south and east sides are tinted glass): each {axis, c (the face), out
-- (into UMBRA), a0, a1, pilasters (whether it carries them), covers}; covers stand against the face,
-- each {b0, b1}: the door openings and parked bookcase leaves, the library wall (with its fireplace), the humidor,
-- the back-bar and a banquette run on a wall. The bar-lounge wall carries no pilasters: the 12-wide spine runs
-- along it.
local function umbraWalls()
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
			axis = "y", c = iw, out = 1, a0 = MULLION_IN, a1 = py, pilasters = false,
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
local function clubSeat(parent, name, x, y, yaw, n, seat)
	local m = Instance.new("Model")
	m.Name = name
	local h, p = Plan.CLUB_CHAIR_HALF, D.CLUB_CHAIR_PROUD
	local f = UMBRA_SEATING
	if seat then
		f = table.clone(UMBRA_SEATING)
		f.seat = seat
	end
	Fitout.loungeChair(m, { -n * h + p, -h + p, n * h - p, h - p }, "S", zL, zL + Plan.SEAT_Z, zL + D.CLUB_BACK_H,
		f, {
			shape = "club", arms = { w = D.SOFA_ARM_W, z = zL + D.SOFA_ARM_H }, seatD = D.CLUB_SEAT_D, n = n, tuft = true,
			throw = n > 1,
		})
	Fitout.place(m, x, y, yaw)
	m.Parent = parent
	return m
end

-- A small round UMBRA table (CLUB_TABLE_HALF, A7) centred on plan (x, y), its top at LOUNGE_TABLE_H, the height
-- of the bar lounge's low tables, whose seats share SEAT_Z with UMBRA's club chairs: UMBRA_ROUND's top, turned
-- pedestal, spider and disc base, a gold rim.
local function clubTable(m, x, y)
	Fitout.roundTable(m, x, y, Plan.CLUB_TABLE_HALF, zL, zL + Plan.LOUNGE_TABLE_H, D.LOUNGE_TOP_T, F.UmbraFrame,
		F.UmbraGold, UMBRA_ROUND)
end

-- The card table (F4) centred on plan (x, y), on a club table's footprint (2 x CLUB_TABLE_HALF, square) and at its
-- height: a low counter table, lacquer with gold sabots, its top a teal baize field (UMBRA_CARD).
local function cardTable(m, x, y)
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
		x = p[1], y = p[2], yaw = p[3],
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
local function shelfGlow(m, b)
	local L = Fitout.bookcaseLayout(b.r, b.face, zL, zL + Plan.DOOR_H)
	local z = L.shelves[hintShelf(L)] - D.WALL_SHELF_T
	local q, g = L.between, D.GLOW_W
	local strip = ({
		W = { q[1], q[2], q[1] + g, q[4] }, E = { q[3] - g, q[2], q[3], q[4] },
		S = { q[1], q[2], q[3], q[2] + g }, N = { q[1], q[4] - g, q[3], q[4] },
	})[b.face]
	local glow = Kit.box(m, "ShelfGlow", strip[1], strip[2], z - D.DIFFUSER_T, strip[3], strip[4], z, P.Glow,
		{ decor = true, CastShadow = false })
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
			table.insert(out, 1, { axis = "x", c = room[2], into = 1, a0 = math.max(t.a0, room[1]), a1 = math.min(t.a1, room[3]) })
		elseif t.axis == "y" and t.c == PLATE - G then
			table.insert(out, { axis = "y", c = room[3], into = -1, a0 = math.max(t.a0, room[2]), a1 = math.min(t.a1, room[4]) })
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
local function glazingDetail(m, zSoffit, covers)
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
		local function trim(a0, a1, d, own)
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
local function cofferReveals(m, zC)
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
local function hwaDuct()
	local r, sk, h = rect(Plan.HWA_DUCT), D.DUCT_SKIN, D.DOWNLIGHT / 2
	local alongX = r[3] - r[1] >= r[4] - r[2]
	local duct = {
		rect = r, zCeil = Plan.Z_LOWER_CEIL, zUnder = D.HWA_DUCT_UNDER, louvres = {}, downlights = {}, holes = {},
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
local function stoolSeat(stool)
	local found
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
local function communalGrills(f, C, seats)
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
		grill:SetAttribute(G.TabletAt,
			CFrame.new(Kit.world((lo + hi) / 2, y, C.zTop)) * Kit.yaw(FACING[OPPOSITE[first.side]]))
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
	Fitout.block(m, "Counter", c, zL, zU, P.BlackStone,
		{ kick = ALL_SIDES, holes = { hole }, brass = { S = true, N = true }, lineFinish = F.HwaTrim })
	for _, q in Surfaces.minus(c, { hole }) do
		Kit.box(m, "CounterTop", q[1], q[2], zm, q[3], q[4], C.zTop, F.HwaTop)
	end
	for _, q in Surfaces.minus({ c[1], c[2] + D.TOP_EDGE_IN, c[3], c[4] - D.TOP_EDGE_IN }, { hole }) do
		Kit.box(m, "CounterEdge", q[1], q[2], zU, q[3], q[4], zm, F.HwaTop)
	end
	Fitout.emberTrench(m, C.trench, zL + D.KICK_H, C.zTop, P.BlackStone,
		{ liner = P.Stainless, ledge = F.HwaTop, hooks = F.HwaTrim })
	flush(f)
	m, flush = Kit.chunk("Duct")
	local duct = hwaDuct()
	local r = duct.rect
	Fitout.duct(m, r[1], r[2], r[3], r[4], duct.zCeil, HWA_DUCT_FINISH, { holes = duct.holes, joints = duct.joints })
	for _, q in duct.louvres do
		Fitout.louvre(m, q, duct.zUnder, HWA_LOUVRE_FINISH)
	end
	flush(f)
	local seats = {}
	for r, row in C.rows do
		m, flush = Kit.chunk("Stools_" .. row.side)
		seats[r] = {}
		for i, s in row.stools do
			local stool = Furniture.stool(m, "Stool_" .. i, s[1], s[2], FACING[OPPOSITE[row.side]], zL, zL + Plan.SEAT_Z,
				"counter", HWA_STOOL, { back = true, stretchers = false })
			seats[r][i] = stoolSeat(stool)
		end
		flush(f)
	end
	communalGrills(f, C, seats)
end

-- HWA lower's lounge seating (phase 5c2): the lounge chairs (A13, A14, A5, A6) in charcoal wool on walnut with brass
-- sabots, cream throws; the reading nook's armchairs in cognac leather; the low tables' A7 tops on walnut legs.
local HWA_LOUNGE = {
	frame = F.LowerSeat, seat = F.HwaSeat, piping = F.HwaPiping, trim = F.HwaTrim, throw = F.HwaThrow, wear = F.HwaPiping,
}
local NOOK_CHAIR = { frame = F.LowerSeat, seat = F.NookLeather, piping = F.HwaPiping, trim = F.HwaTrim, throw = F.HwaThrow }
local HWA_LOW_TABLE = {
	top = { field = F.HwaTop, border = F.HwaTop, inlay = F.HwaTrim },
	legs = { frame = F.LowerSeat, trim = F.HwaTrim, joinery = F.HwaJoinery },
}

-- The bar lounge's horseshoe booths (brief 20): charcoal wool (HwaSeat) on a walnut plinth (LowerSeat) with brass
-- piping (HwaTrim), round a round dark-stone low table (HWA_LOW_TABLE's top) on a walnut pedestal with brass collars.
local HWA_BOOTH = {
	frame = F.LowerSeat, seat = F.HwaSeat, piping = F.HwaTrim, table = F.LowerSeat, top = HWA_LOW_TABLE.top,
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

-- An HWA lower grill table (phase 5c2) centred on t {x, y} on the lower floor, long axis north-south when rot: 4 Korean
-- modern chairs, the detailed table and hood, the hood on a rod from the ceiling, with the seating response.
local function hwaGrillTable(f, t, rot)
	Furniture.grillTable(f, "GrillTable_" .. t[1] .. "_" .. t[2], t[1], t[2], zL, {
		rot = rot, seats = ROOM_SEATS, cover = "hood", zRaft = Plan.Z_LOWER_CEIL, seatResponse = true,
		chairFinish = F.LowerSeat, chairKind = "korean", chairF = HWA_CHAIR, detail = HWA_TABLE, hood = "detailed",
	})
end

-- The west room left unfurnished for the 5c3 restroom pair (Plan.WEST_RESTROOM_ROOM, 0-based): its Luau index.
local function restroomRoom()
	return Plan.WEST_RESTROOM_ROOM + 1
end

-- North room i's walk-in gaps along its front, in order: its screen door and any second one (NORTH_ROOM_EXTRA_TABLES,
-- whose first field is the 0-based room index).
local function northRoomGaps(i)
	local gaps = { Plan.NORTH_SCREEN_DOORS[i] }
	for k, e in Plan.NORTH_ROOM_EXTRA_TABLES do
		if e[1] + 1 == i then
			table.insert(gaps, Plan.NORTH_EXTRA_SCREEN_DOORS[k])
		end
	end
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	return gaps
end

-- The floor-seating platform's room (A16) and the sides of WEST_PLATFORM that stand off its walls (open, stepped).
local function platformSides()
	local room, pl, rw = Plan.WEST_ROOMS[Plan.WEST_PLATFORM_ROOM + 1], Plan.WEST_PLATFORM, Plan.ROOM_WALL
	return {
		W = pl[1] > Plan.LOWER_WALL[2] or nil,
		E = pl[3] < Plan.WEST_ROOM_X - rw or nil,
		S = pl[2] > room[1] + rw or nil,
		N = pl[4] < room[2] - rw or nil,
	}
end

-- Rect q lies on the platform (in WEST_PLATFORM's plan rect).
local function onPlatform(q)
	local pl = Plan.WEST_PLATFORM
	return q[1] >= pl[1] and q[2] >= pl[2] and q[3] <= pl[3] and q[4] <= pl[4]
end

-- The Kit.Party room whose front a door plate's plan reserve q stands on (Plan.NORTH_DOOR_PLATES, WEST_DOOR_PLATES:
-- x0, y0, x1, y1, face): the room's rect edge toward the corridor (its `out`) is the reserve's back, and the reserve
-- lies along that edge within the rect. Returns the room, the plan axis its front runs along, `out` (+1/-1 across
-- it), the front's corridor face across it, the reserve's span a0..a1 along it and the room rect's r0..r1 along it.
local function doorPlateRoom(q)
	for _, room in Kit.Party.Rooms do
		local r, o = room.rect, room.out
		local axis = o[2] ~= 0 and "x" or "y"
		local k = axis == "x" and 2 or 1 -- a rect's index of the coordinate across the front; 3 - k along it
		local j, out = 3 - k, o[1] + o[2]
		local front = out < 0 and r[k] or r[k + 2]
		local back = out < 0 and q[k + 2] or q[k]
		if math.abs(back - front) < 1e-6 and q[j] >= r[j] and q[j + 2] <= r[j + 2] then
			return room, axis, out, front, q[j], q[j + 2], r[j], r[j + 2]
		end
	end
	error(string.format("doorPlateRoom: no room's front under the door plate %s", table.concat(q, ", ")))
end

-- Private rooms (F20, E3, A16, A17): in every room but the restroom room (left empty, its front open) the grill
-- tables (hwaGrillTable); the screens in each front (Fitout.screenFrontGaps with kumiko, north room 4 with its
-- second gap), up to DOOR_H under the shell's head panel; a sideboard on each back wall (ROOM_SIDEBOARDS), a
-- byeongpung behind each west-room table and the soban (BYEONGPUNG), a coat rack by each walk-in gap
-- (ROOM_COAT_RACKS). West room 2's floor seating: the raised platform (structure, locked, its own chunk first),
-- then the soban with its grill, its 4 floor cushions facing it, its detailed hood on a rod from the ceiling hung as
-- over a table (from the soban's own floor, Fitout.sobanGeometry) and the seating response, all in one model. Each
-- furnished room's hidden downlight, and one more over north room 4's bay past column B3 (ROOM_DOWNLIGHTS,
-- Kit.Light.RoomDown; fittings, unlocked), as HWA's. Each booked room's brass door plates (NORTH_DOOR_PLATES,
-- WEST_DOOR_PLATES; below).
function Zones.Lower.Rooms(f)
	for _, set in { { Tables.northRooms(), false }, { Tables.westRooms(), true } } do
		for _, t in set[1] do
			hwaGrillTable(f, t, set[2])
		end
	end
	local rw, ri, zDoor = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET, zL + Plan.DOOR_H
	local screen = { kumiko = F.ScreenFrame }
	for i, r in Plan.NORTH_ROOMS do
		local m, flush = Kit.chunk("NorthRoom" .. i .. "_Screens")
		Fitout.screenFrontGaps(m, "x", r[1] + ri, r[2] - ri, northRoomGaps(i), Plan.NORTH_ROOM_Y + rw / 2, 1, r[1] + rw, r[2] - rw, zL,
			zDoor, screen)
		flush(f)
	end
	for i, r in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local m, flush = Kit.chunk("WestRoom" .. i .. "_Screens")
			Fitout.screenFrontGaps(m, "y", r[1] + ri, r[2] - ri, { Plan.WEST_SCREEN_DOORS[i] }, Plan.WEST_ROOM_X - rw / 2, -1,
				r[1] + rw, r[2] - rw, zL, zDoor, screen)
			flush(f)
		end
	end
	-- the floor seating
	local m, flush = Kit.chunk("Platform")
	local zP = Fitout.platform(m, Plan.WEST_PLATFORM, zL, Plan.WEST_PLATFORM_RISE,
		{ kick = F.HwaPiping, riser = F.RoomWall, deck = P.Oak, nosing = F.HwaTrim }, { open = platformSides() })
	flush(f)
	m, flush = Kit.chunk(WEST_SOBAN)
	local g = Fitout.soban(m, Plan.WEST_SOBAN, zP, HWA_SOBAN, { grill = true })
	for _, c in Plan.WEST_PLATFORM_CUSHIONS do
		Fitout.floorCushion(m, c[1], c[2], c[1] > g.cx and FACING.W or FACING.E, zP, HWA_CUSHION)
	end
	Furniture.hood(m, g.cx, g.cy, g.hoodR, g.zU - Plan.TABLE_TOP_Z, Plan.Z_LOWER_CEIL, true)
	Furniture.seatResponse(m, g)
	flush(f)
	-- the rooms' dressing, against their back walls and inside their screens
	local case = { frame = F.LowerSeat, top = F.HwaTop, body = F.LowerSeat, trim = F.HwaTrim, pull = F.HwaTrim }
	for _, r in Plan.ROOM_SIDEBOARDS do
		m, flush = Kit.chunk("Sideboard_" .. r[1] .. "_" .. r[2])
		Fitout.sideboard(m, r, r[1] > Plan.LOWER_WALL[2] and "N" or "W", zL, zL + D.SIDEBOARD_H, case, { legs = true })
		flush(f)
	end
	for _, r in Plan.BYEONGPUNG do
		m, flush = Kit.chunk("Byeongpung_" .. r[1] .. "_" .. r[2])
		Fitout.byeongpung(m, r, "W", onPlatform(r) and zP or zL, { frame = F.ScreenFrame, panel = F.Upholstery })
		flush(f)
	end
	for _, r in Plan.ROOM_COAT_RACKS do
		m, flush = Kit.chunk("CoatRack_" .. r[1] .. "_" .. r[2])
		Fitout.coatRack(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, zL, case)
		flush(f)
	end
	-- each room's hidden downlight and the split room's second bay's (item 25), as HWA's (Fitout.downlight) flush under
	-- the ceiling, in RoomDown
	m, flush = Kit.chunk("RoomDown")
	for _, c in Plan.ROOM_DOWNLIGHTS do
		local light = Instance.new("Model")
		light.Name = "Downlight_" .. c[1] .. "_" .. c[2]
		Fitout.downlight(light, c[1], c[2], Plan.Z_LOWER_CEIL, HWA_DOWNLIGHT_FINISH, "RoomDown")
		light.Parent = m
	end
	flush(f)
	-- the door plates (brief 29; DECISIONS b29-plates-2 and -5): a blank one-line house sign plate (Circulation.plate,
	-- plateHeight at SIGN_LINE, in SignPlate brass) over each plan reserve's span, centred PLAQUE_Z up, standing toward
	-- the corridor; its back on the wall's corridor face where the span is on a wall stub (north room 1's), on the
	-- screen frame's corridor face where it is in the room's screened opening (the frames, MULLION deep, stand on the
	-- wall's centre line inside the wall line). Each is tagged Kit.Party.Plate.Tag with its room's id in
	-- Plate.RoomAttribute, where HostDesk writes the booker's name
	m, flush = Kit.chunk("DoorPlates")
	local Q, h = Kit.Party.Plate, Build.Circulation.plateHeight(1, D.SIGN_LINE)
	for _, set in { Plan.NORTH_DOOR_PLATES, Plan.WEST_DOOR_PLATES } do
		for _, plates in set do
			for _, q in plates do
				local room, axis, out, c, a0, a1, r0, r1 = doorPlateRoom(q)
				if a0 >= r0 + ri and a1 <= r1 - ri then
					c -= out * (rw - D.MULLION) / 2
				end
				local p = Build.Circulation.plate(m, "DoorPlate", axis, a0, a1, c, out, zL + D.PLAQUE_Z, h)
				p:SetAttribute(Q.RoomAttribute, room.id)
				p:AddTag(Q.Tag)
			end
		end
	end
	flush(f)
end

-- HWA lower's open floor (phase 5c2): the two 4-seat grill tables (HWA_OPEN_TABLES), long axis east-west, as the
-- private rooms' (hwaGrillTable).
function Zones.Lower.HwaOpen(f)
	for _, t in Tables.hwaOpen() do
		hwaGrillTable(f, t, false)
	end
end

-- HWA lower's casework, planters and screens (phase 5c2): the lit cases (walnut, the aging cabinet with a salt-brick
-- back; the fridges matte black), the planters (walnut, a brass lip), the slatted screens and the wall shelving.
local HWA_CASE = { frame = F.LowerSeat, back = F.LowerSeat, glass = P.Glass, shelf = F.LowerSeat, glow = P.Glow }
local AGING_CASE = { frame = F.LowerSeat, back = F.SaltBrick, glass = P.Glass, glow = P.Glow }
local HWA_FRIDGE = { frame = P.Hood, back = P.Hood, glass = P.Glass, shelf = P.Stainless, glow = P.Glow }
local HWA_PLANTER = { box = F.LowerSeat, lip = F.HwaTrim, soil = P.Bark }
local HWA_SLATS = { plinth = F.HwaPiping, frame = F.ScreenFrame, slat = F.ScreenFrame }
local HWA_SHELVING = { frame = F.LowerSeat, board = F.LowerSeat }

-- The tree in HWA planter i (Fitout.tree's spec): UMBRA's slim angular tree, HWA_TREE_H high.
local function hwaTree(i)
	return {
		height = D.HWA_TREE_H, trunk = D.PLANTER_TREE_TRUNK, stems = D.PLANTER_TREE_STEMS, levels = D.PLANTER_TREE_LEVELS,
		lean = D.UMBRA_TREE_LEAN, kink = D.UMBRA_TREE_KINK, branch = D.UMBRA_TREE_BRANCH,
		branchLen = D.UMBRA_TREE_BRANCH_LEN, taper = D.PLANTER_TREE_TAPER, seed = D.HWA_TREE_SEED + i, finish = P.Bark,
		collideBelow = zL + Plan.AVATAR_H, foliage = { finish = P.Foliage, size = D.UMBRA_FOLIAGE },
	}
end

-- A thin plan rect's centre plane: its run axis ("x" or "y"), its ends along it and its centre across it.
local function centrePlane(r)
	if r[3] - r[1] >= r[4] - r[2] then
		return "x", r[1], r[3], (r[2] + r[4]) / 2
	end
	return "y", r[2], r[4], (r[1] + r[3]) / 2
end

-- HWA_SHELVES as wall runs, each {axis, a0, a1, c (the wall face), out (into the room)}: a run whose low edge is
-- on the perimeter wall's face stands out from it; the others stand out from their far edge (a room wall).
local function hwaShelves()
	local wi, out = Plan.LOWER_WALL[2], {}
	for _, r in Plan.HWA_SHELVES do
		local axis, a0, a1 = centrePlane(r)
		local lo = axis == "x" and r[2] or r[1]
		local hi = axis == "x" and r[4] or r[3]
		local onWall = lo == wi
		table.insert(out, { axis = axis, a0 = a0, a1 = a1, c = onWall and lo or hi, out = onWall and 1 or -1 })
	end
	return out
end

-- The HWA shelving's height: up to the door head, under the ceiling coves.
local function shelvingTop()
	return zL + Plan.DOOR_H
end

-- An HWA planter box's half side: its HWA_PLANTER square less the lip's RECESS (Fitout.planter), so the lip stays on
-- the registered square and neighbouring planters' lips meet flush.
local function planterHalf()
	return Plan.HWA_PLANTER / 2 - D.RECESS
end

-- The UMBRA-door nook (phase 5c2, item 9) on the bar-lounge wall's HWA face: the reading corner at NOOK_READING (two
-- wing chairs in cognac leather facing each other across a small square side table, a floor lamp between the table
-- and the wall), the rug before the door over NOOK_RUG, the lit glass case north of the door and the plant group (three
-- planters) south of it (NOOK_DISPLAYS), the waiting bench (NOOK_BENCH: lift seats, an arm at each end), the picture
-- light over the bookcase door, and a warm Glow leak line up each jamb in the reveal in front of the leaf (no light).
function Zones.Lower.Nook(f)
	local ix, ud = Plan.INT_X, Plan.UMBRA_DOOR
	local m, flush = Kit.chunk("ReadingNook")
	local nx, ny = Plan.NOOK_READING[1], Plan.NOOK_READING[2]
	local co = Plan.CLUB_CHAIR_OFF
	for _, s in { { ny + co, "N" }, { ny - co, "S" } } do
		local chair = Instance.new("Model")
		chair.Name = "WingChair_" .. s[2]
		Fitout.loungeChair(chair, square(nx, s[1], Plan.CLUB_CHAIR_HALF), s[2], zL, zL + Plan.SEAT_Z, zL + D.NOOK_WING_H,
			NOOK_CHAIR, { shape = "wing", seatD = D.CLUB_SEAT_D, tuft = true, throw = true })
		chair.Parent = m
	end
	local b = D.FLOOR_LAMP_BASE / 2
	Fitout.loungeTable(m, square(nx - b, ny, D.NOOK_SIDE_HALF), zL, zL + Plan.LOUNGE_TABLE_H, F.HwaTop, HWA_LOW_TABLE)
	Fitout.floorLamp(m, nx + Plan.CLUB_TABLE_HALF - b, ny, zL, { frame = F.HwaPiping, trim = F.HwaTrim, shade = F.Upholstery })
	flush(f)
	m, flush = Kit.chunk("NookRug")
	local rr = Plan.NOOK_RUG
	Fitout.rug(m, { (rr[3] - rr[1]) / 2, (rr[4] - rr[2]) / 2 }, zL, { field = F.HwaSeat, band = F.Upholstery, line = F.HwaTrim })
	Fitout.place(m, (rr[1] + rr[3]) / 2, (rr[2] + rr[4]) / 2, 0)
	flush(f)
	m, flush = Kit.chunk("NookCase")
	Fitout.vitrine(m, Plan.NOOK_DISPLAYS[1], "E", zL, zL + D.VITRINE_H, HWA_CASE, nil, { shelves = D.FRIDGE_SHELVES })
	flush(f)
	local pots = Build.Props.row(Plan.NOOK_DISPLAYS[2], math.round(Plan.NOOK_DISPLAY_L / Plan.HWA_PLANTER))
	for i, p in pots do
		m, flush = Kit.chunk("NookPlanter_" .. i)
		Fitout.planter(m, square(p[1], p[2], planterHalf()), zL, HWA_PLANTER, hwaTree(#Plan.HWA_PLANTERS + i))
		flush(f)
	end
	m, flush = Kit.chunk("NookBench")
	local nb = Plan.NOOK_BENCH
	Fitout.loungeBanquette(m, nb, FACING.W, zL, math.round((nb[4] - nb[2]) / Plan.SEAT_PITCH), HWA_LOUNGE, {
		backD = D.SOFA_BACK_T, backH = Plan.LOUNGE_SOFA_H, lo = "arm", hi = "arm", liftSeat = F.HwaTrim, tuft = true,
	})
	flush(f)
	m, flush = Kit.chunk("BookcaseHint")
	Fitout.pictureLight(m, "y", (ud[1] + ud[2]) / 2, ix, -1, zL + Plan.DOOR_H + D.PICTURE_PLATE,
		{ frame = F.HwaTrim, glow = P.Glow })
	local t = D.DIFFUSER_T
	for _, y in { { ud[1], ud[1] + t }, { ud[2] - t, ud[2] } } do
		Kit.box(m, "LeakLine", ix, y[1], zL, ix + D.LEAF_T, y[2], zL + Plan.DOOR_H, P.Glow, { decor = true, CastShadow = false })
	end
	flush(f)
end

-- The E6 floor inlay at the stair foot (HWA_INLAY), INLAY_T on the floor: an HwaTrim ring INLAY_RING wide round
-- it; inside, whole INLAY_TILE tiles in a checker of the dark stone a TONE either way; at its centre the logo plate
-- INLAY_PLATE square in its own ring, "화 HWA" in brass on its top, upright to guests coming down the stair.
local function hwaInlay(m)
	local r, w = Plan.HWA_INLAY, D.INLAY_RING
	local z1 = zL + D.INLAY_T
	local o = { decor = true }
	Kit.trimRect(m, "InlayRing", r, zL, z1, w, F.HwaTrim, o)
	local x0, y0 = r[1] + w, r[2] + w
	local n = math.round((r[3] - r[1] - 2 * w) / D.INLAY_TILE)
	local s = (r[3] - r[1] - 2 * w) / n
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local hole = D.INLAY_PLATE / 2 + w
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local q = { x0 + i * s, y0 + j * s, x0 + (i + 1) * s, y0 + (j + 1) * s }
			local inside = q[1] >= cx - hole and q[3] <= cx + hole and q[2] >= cy - hole and q[4] <= cy + hole
			if not inside then
				local tone = (i + j) % 2 == 0 and D.TONE or -D.TONE
				Kit.box(m, "InlayTile", q[1], q[2], zL, q[3], q[4], z1, P.BlackStone,
					{ decor = true, color = Kit.tone(P.BlackStone[2], tone) })
			end
		end
	end
	Kit.trimRect(m, "InlayPlateRing", square(cx, cy, hole), zL, z1, w, F.HwaTrim, o)
	local plate = Kit.box(m, "InlayPlate", cx - hole + w, cy - hole + w, zL, cx + hole - w, cy + hole - w, z1, P.BlackStone, o)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.WORDMARK_PPS
	gui.LightInfluence = D.WORDMARK_LIGHT
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "화 HWA"
	label.Font = D.SIGN_FONT
	label.TextSize = D.INLAY_TEXT * D.WORDMARK_PPS
	label.TextColor3 = F.HwaTrim[2]
	-- a Top-face SurfaceGui on an unturned part reads with its top toward plan west; guests come down the stair
	-- heading plan north (the flights run north to the stair foot), so the lettering turns a right angle clockwise
	label.Rotation = 90
	label.Parent = gui
	gui.Parent = plate
end

-- The aging cabinet's salt-brick wall (SaltBrick): courses SALT_BRICK_H high (as many whole courses as fit, sized to
-- fill) across the inside L (Fitout.vitrineLayout) from its floor to its top, laid in running bond (every other course
-- starts with a half brick) SALT_BRICK_L long, SALT_BRICK_D proud of the back panel, each brick a TILE_TONE either way.
local function saltBricks(m, r, back, L)
	local q = L.rect
	local alongX = back == "N" or back == "S"
	local a0, a1 = alongX and q[1] or q[2], alongX and q[3] or q[4]
	local face = ({ S = q[2], N = q[4], W = q[1], E = q[3] })[back]
	local out = (back == "S" or back == "W") and 1 or -1
	local rows = math.floor((L.zTop - L.zFloor) / D.SALT_BRICK_H)
	local h = (L.zTop - L.zFloor) / rows
	local n = math.round((a1 - a0) / D.SALT_BRICK_L)
	local bl = (a1 - a0) / n
	for k = 0, rows - 1 do
		local z = L.zFloor + k * h
		local shift = k % 2 * bl / 2
		for j = 0, n do
			local b0, b1 = math.max(a0, a0 + j * bl - shift), math.min(a1, a0 + (j + 1) * bl - shift)
			if b1 > b0 then
				local tone = Build.Props.alternate(j + k) * D.TILE_TONE
				Fitout.offFace(m, "SaltBrick", alongX and "x" or "y", b0, b1, face, out, 0, D.SALT_BRICK_D, z, z + h,
					F.SaltBrick, { color = Kit.tone(F.SaltBrick[2], tone) })
			end
		end
	end
end

-- HWA lower's extras (phase 5c2, furniture-design §3.6): the E6 inlay at the stair foot (floor: structure, its own
-- chunk first); the lit dry-aging cabinet (AGING_CABINET: hanging rails, a salt-brick back) and the lit soju fridge
-- (SOJU_FRIDGE) on the core's south face, the kimchi fridge (KIMCHI_FRIDGE), each against the wall behind its approach; the slatted screens (HWA_SCREENS)
-- up to the door head; the planters with their trees (HWA_PLANTERS); the wall shelving (HWA_SHELVES, the two in the
-- A1 pocket meeting in its corner: one height, one board step).
function Zones.Lower.HwaExtras(f)
	local m, flush = Kit.chunk("Inlay")
	hwaInlay(m)
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("AgingCabinet")
	local ac = Plan.AGING_CABINET
	local L = Fitout.vitrine(m, ac, "N", zL, zL + D.VITRINE_H, AGING_CASE, nil, { rails = D.AGING_RAILS })
	saltBricks(m, ac, "N", L)
	flush(f)
	for _, c in { { "SojuFridge", Plan.SOJU_FRIDGE, "N" }, { "KimchiFridge", Plan.KIMCHI_FRIDGE, "E" } } do
		m, flush = Kit.chunk(c[1])
		Fitout.vitrine(m, c[2], c[3], zL, zL + D.VITRINE_H, HWA_FRIDGE, nil, { shelves = D.FRIDGE_SHELVES })
		flush(f)
	end
	for i, r in Plan.HWA_SCREENS do
		m, flush = Kit.chunk("SlatScreen_" .. i)
		local axis, a0, a1, c = centrePlane(r)
		Fitout.slatScreen(m, axis, a0, a1, c, zL, zL + Plan.DOOR_H, HWA_SLATS)
		flush(f)
	end
	for i, c in Plan.HWA_PLANTERS do
		m, flush = Kit.chunk("Planter_" .. i)
		Fitout.planter(m, square(c[1], c[2], planterHalf()), zL, HWA_PLANTER, hwaTree(i))
		flush(f)
	end
	for i, s in hwaShelves() do
		m, flush = Kit.chunk("Shelving_" .. i)
		Fitout.wallShelves(m, s.axis, s.a0, s.a1, s.c, s.out, zL, shelvingTop(), HWA_SHELVING, { depth = Plan.HWA_SHELF_D })
		flush(f)
	end
end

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
local HWA_STANDING = { field = F.HwaTop, border = F.LowerSeat, inlay = F.HwaTrim, frame = F.LowerSeat, trim = F.HwaTrim }
local HWA_SIDE_TABLE = { collar = F.HwaTrim, base = { trim = F.HwaTrim } }
local SCROLL = { mount = F.ScrollMount, paper = F.InkPaper, rod = F.LowerSeat, trim = F.HwaTrim, glow = P.Glow }

-- A plan facing (degrees anticlockwise from plan east) as a seat's FACING yaw.
local function facingYaw(th)
	return th - 90
end

-- One bay of a wrap bench: its back plane through plan (x, y), facing out along plan angle th (degrees anticlockwise
-- from plan east), width(o) its width at o out from the back plane (an arc's bays meet at their outer corners; a
-- straight bench's are its whole width): the back pad COL_BENCH_BACK deep up WRAP_BACK_H over the seat; in front of
-- it the walnut body on its kick (set back KICK_D) up to the cushion, the cushion to the seat, the brass line on the
-- body's front under it (lift lower: an arc's every other bay sets its line COPLANAR_SET down, so the neighbours'
-- lines, lapping at their inner corners, don't share a plane), and the Seat in the cushion's top.
local function wrapBay(m, x, y, th, width, depth, zFloor, lift)
	local nx, ny = math.cos(math.rad(th)), math.sin(math.rad(th))
	local zSeat = zFloor + Plan.SEAT_Z
	local zc = zSeat - D.WRAP_CUSHION_T
	local function piece(name, o0, o1, z0, z1, finish, opts)
		local o = (o0 + o1) / 2
		return Kit.boxAt(m, name, x + nx * o, y + ny * o, (z0 + z1) / 2, o1 - o0, width(o1), z1 - z0, th, finish, opts)
	end
	local b = Plan.COL_BENCH_BACK
	piece("WrapBack", 0, b, zSeat, zSeat + D.WRAP_BACK_H, HWA_WRAP.back)
	piece("WrapBackBase", 0, b, zFloor + D.KICK_H, zSeat, HWA_WRAP.body)
	piece("WrapKick", 0, depth - D.KICK_D, zFloor, zFloor + D.KICK_H, HWA_WRAP.kick)
	piece("WrapBody", b, depth, zFloor + D.KICK_H, zc, HWA_WRAP.body)
	piece("WrapCushion", b, depth, zc, zSeat, HWA_WRAP.seat)
	piece("WrapEdge", depth, depth + D.BRASS_LINE_D, zc - D.BRASS_LINE - lift, zc - lift, HWA_WRAP.trim, { decor = true })
	-- the Seat turned as a seat facing out (its own x along the bench), not as the bay's pieces (their x out)
	local o = (b + depth) / 2
	Kit.boxAt(m, "Seat", x + nx * o, y + ny * o, zSeat - D.PANEL_T / 2, width(depth), depth - b, D.PANEL_T,
		facingYaw(th), HWA_WRAP.seat, { className = "Seat", Transparency = P.Invisible.Transparency })
end

-- A wrap bench along an arc sector {cx, cy, r0, r1, a0, a1} (COL_BENCH_ARCS): one bay a seat, as many as whole
-- SEAT_PITCH fit along its front.
local function arcBench(m, sec, zFloor)
	local cx, cy, r0, r1, a0, a1 = table.unpack(sec)
	local rb = r0 + D.CLAD_PROUD
	local n = math.max(1, math.floor(math.rad(a1 - a0) * r1 / Plan.SEAT_PITCH))
	local half = math.rad(a1 - a0) / n / 2
	for k = 0, n - 1 do
		local th = a0 + (a1 - a0) * (k + 1 / 2) / n
		local t = math.rad(th)
		wrapBay(m, cx + rb * math.cos(t), cy + rb * math.sin(t), th, function(o)
			return 2 * (rb + o) * math.sin(half)
		end, r1 - rb, zFloor, k % 2 * D.COPLANAR_SET)
	end
end

-- A straight wrap bench over rect {x0, y0, x1, y1, facing} (COL_CROSS_BENCHES), its back on the side away from its
-- facing: one bay a whole SEAT_PITCH of its length.
local function rectBench(m, b, zFloor)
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
		wrapBay(m, alongX and a or bp, alongX and bp or a, th, function()
			return w
		end, depth, zFloor, alongX and 0 or D.COPLANAR_SET)
	end
end

-- A hanging scroll on a column's face at plan (x, y), facing plan angle th (COL_ART_PANELS): the mount, the paper
-- inset with its painting (paint(m, plane), Build/Ink), the rods, the two cords up to their ceiling plates; over it a
-- picture light on an arm from the column.
local function hangingScroll(m, x, y, th, paint)
	local nx, ny = math.cos(math.rad(th)), math.sin(math.rad(th))
	local ux, uy = -ny, nx -- to the right, seen from the front
	local o0 = D.CLAD_PROUD + D.SCROLL_GAP
	local hw, zC = D.SCROLL_W / 2, Plan.Z_LOWER_CEIL
	local z0 = zL + D.SCROLL_Z0
	local z1 = z0 + D.SCROLL_H
	local function at(a, o)
		return x + ux * a + nx * o, y + uy * a + ny * o
	end
	local mx, my = at(0, o0 + D.SCROLL_T / 2)
	Kit.boxAt(m, "ScrollMount", mx, my, (z0 + z1) / 2, D.SCROLL_T, D.SCROLL_W, D.SCROLL_H, th, SCROLL.mount,
		{ decor = true })
	local pw = D.SCROLL_W - 2 * D.SCROLL_SIDE
	local pz0, pz1 = z0 + D.SCROLL_FOOT, z1 - D.SCROLL_TOP
	local px, py = at(0, o0 + D.SCROLL_T + D.INK_T / 2)
	Kit.boxAt(m, "ScrollPaper", px, py, (pz0 + pz1) / 2, D.INK_T, pw, pz1 - pz0, th, SCROLL.paper, { decor = true })
	local ox, oy = at(-pw / 2, o0 + D.SCROLL_T + D.INK_T)
	paint(m, {
		origin = Kit.world(ox, oy, pz0), u = Kit.world(ux, uy, 0) - Kit.world(0, 0, 0),
		n = Kit.world(nx, ny, 0) - Kit.world(0, 0, 0), width = pw, height = pz1 - pz0,
	})
	local oc = o0 + D.SCROLL_T / 2
	local rr = D.SCROLL_ROD_R
	for _, rod in { { "ScrollRod", z1 + rr, rr, hw + rr }, { "ScrollFootRod", z0 - 2 * rr, 2 * rr, hw + 2 * rr } } do
		local ax, ay = at(-rod[4], oc)
		local bx, by = at(rod[4], oc)
		Kit.tube(m, rod[1], ax, ay, rod[2], bx, by, rod[2], rod[3], SCROLL.rod, { decor = true })
		for _, e in { -1, 1 } do
			local cx0, cy0 = at(e * rod[4], oc)
			local cx1, cy1 = at(e * (rod[4] + rod[3]), oc)
			Kit.tube(m, "ScrollRodCap", cx0, cy0, rod[2], cx1, cy1, rod[2], rod[3] + D.COLLAR_D, SCROLL.trim, { decor = true })
		end
	end
	for _, e in { -1, 1 } do
		local cx, cy = at(e * (hw - D.SCROLL_SIDE), oc)
		Kit.tube(m, "ScrollCord", cx, cy, z1 + 2 * rr, cx, cy, zC - D.PICTURE_PLATE / 2, D.SCROLL_CORD_R, SCROLL.trim,
			{ decor = true })
		Kit.boxAt(m, "ScrollHanger", cx, cy, zC - D.PICTURE_PLATE / 4, D.PICTURE_PLATE, D.PICTURE_PLATE,
			D.PICTURE_PLATE / 2, th, SCROLL.trim, { decor = true })
	end
	-- the picture light: a plate on the cladding's face, an arm out over the scroll's top, a bar across its end with
	-- the lit strip under it
	local zl = z1 + D.SCROLL_LIGHT_RISE
	local px0, py0 = at(0, D.PICTURE_PLATE / 4) -- on the column's face (no cladding band at this height)
	Kit.boxAt(m, "PictureLightPlate", px0, py0, zl, D.PICTURE_PLATE / 2, D.PICTURE_PLATE, D.PICTURE_PLATE, th,
		SCROLL.trim, { decor = true })
	local ae = o0 + D.PICTURE_ARM
	local ax, ay = at(0, D.PICTURE_PLATE / 2)
	local bx, by = at(0, ae)
	Kit.segment(m, "PictureLightArm", ax, ay, zl, bx, by, zl, D.PICTURE_BAR / 2, SCROLL.trim, { decor = true })
	local cx, cy = at(0, ae + D.PICTURE_BAR / 2)
	Kit.boxAt(m, "PictureLightBar", cx, cy, zl, D.PICTURE_BAR, D.SCROLL_W, D.PICTURE_BAR, th, SCROLL.trim,
		{ decor = true })
	local glow = Kit.boxAt(m, "PictureLightGlow", cx, cy, zl - D.PICTURE_BAR / 2 - D.INK_T / 2, D.PICTURE_BAR / 2,
		D.SCROLL_W - D.PICTURE_BAR, D.INK_T, th, SCROLL.glow, { decor = true, CastShadow = false })
	Kit.light(glow, "PictureLight")
end

-- The scrolls' paintings in turn: an ink landscape (a tall one, its moon high, fixed by its index) and calligraphy,
-- the lines of SCROLL_LINES in turn.
local function scrollPainting(i)
	return function(m, plane)
		if i % 2 == 1 then
			Build.Ink.landscape(m, plane, F.InkPaper[2], 0, 1, { seed = D.HWA_TREE_SEED + i, tall = true,
				moon = D.SCROLL_MOON, pines = D.SCROLL_PINES })
		else
			local lines = D.SCROLL_LINES
			Build.Ink.calligraphy(m, plane, F.InkPaper[2], { text = lines[(i // 2 - 1) % #lines + 1] })
		end
	end
end

-- A chair's back side from the plan facing it looks toward.
local function backOf(th)
	return ({ [0] = "W", [90] = "S", [180] = "E", [270] = "N" })[th % 360]
end

-- A cognac wing chair at plan (x, y) facing plan angle th, as the reading nook's.
local function wingChair(m, name, x, y, th)
	local chair = Instance.new("Model")
	chair.Name = name
	Fitout.loungeChair(chair, square(x, y, Plan.CLUB_CHAIR_HALF), backOf(th), zL, zL + Plan.SEAT_Z, zL + D.NOOK_WING_H,
		NOOK_CHAIR, { shape = "wing", seatD = D.CLUB_SEAT_D, tuft = true, throw = true })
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
		Kit.box(m, "CornerKick", r[1] + D.KICK_D, r[2] + D.KICK_D, zL, r[3] - D.KICK_D, r[4] - D.KICK_D, zL + D.KICK_H,
			HWA_WRAP.kick)
		Kit.box(m, "CornerTable", r[1], r[2], zL + D.KICK_H, r[3], r[4], zt, HWA_WRAP.body)
		Kit.trimRect(m, "CornerTableInlay", r, zt, zt + D.INLAY_STEP, D.INLAY_W, HWA_WRAP.trim, { decor = true })
	end
	flush(f)
	for i, sec in Plan.COL_LEDGE_ARCS do
		m, flush = Kit.chunk("WrapLedge_" .. i)
		Fitout.ledgeRing(m, sec[1], sec[2], sec[3] + D.CLAD_PROUD, sec[4], zL, HWA_LEDGE, { arc = { sec[5], sec[6] } })
		flush(f)
	end
	for i, l in Plan.COL_CROSS_LEDGES do
		m, flush = Kit.chunk("CrossLedge_" .. i)
		local face = ({ [90] = FACING.N, [270] = FACING.S, [0] = FACING.E, [180] = FACING.W })[l[5]]
		local s = l[5] == 90 and 1 or -1
		local yLine = (s > 0 and l[2] or l[4]) + s * D.CLAD_PROUD -- on the cladding's face
		Fitout.ledge(m, l[1], yLine, l[3], yLine, face, zL, HWA_LEDGE)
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
	local zP = Fitout.platform(m, Plan.TEA_ALCOVE, zL, Plan.TEA_ALCOVE_RISE,
		{ kick = F.HwaPiping, riser = F.RoomWall, deck = P.Oak, nosing = F.HwaTrim },
		{ open = { W = true, E = true, S = true, N = true } })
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
		art = function(mm, plane)
			Build.Ink.landscape(mm, plane, F.InkPaper[2], plane.s0, plane.s1,
				{ seed = D.HWA_TREE_SEED, moon = D.ART_SCREEN_MOON, pines = D.ART_SCREEN_PINES })
		end,
	})
	Fitout.pictureLight(m, "x", (ar[1] + ar[3]) / 2, Plan.CORE[2], -1, zL + D.BYEONG_H + D.PICTURE_PLATE,
		{ frame = F.HwaTrim, glow = P.Glow })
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
			depth = Plan.HWA_SHELF_D, ladder = { a = (r[1] + r[3]) / 2, frame = F.LowerSeat, trim = F.HwaTrim },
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
	Fitout.roundTable(m, t[1], t[2], Plan.CLUB_TABLE_HALF, zL, zL + Plan.LOUNGE_TABLE_H, D.LOUNGE_TOP_T, F.LowerSeat,
		F.HwaTrim, low)
	local lp = Plan.A1_LOUNGE_LAMP
	Fitout.floorLamp(m, (lp[1] + lp[3]) / 2, (lp[2] + lp[4]) / 2, zL,
		{ frame = F.HwaPiping, trim = F.HwaTrim, shade = F.Upholstery })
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
			Fitout.downlight(light, c[1], c[2], inDuct[c] and duct.zUnder + D.DOWNLIGHT_H or zC, HWA_DOWNLIGHT_FINISH, set[2])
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

-- ---------------------------------------------------------------- HWA lower's all-zone detail (phase 5c2)
-- A room's inside walls as a closed loop of wall faces round its inside rect q, counter-clockwise from the south-west
-- corner (south, east, north, west): each {axis, c (the face across `axis`), a0, a1 (its ends in travel order),
-- inward (+1/-1 across, into the room)}.
local function roomLoop(q)
	return {
		{ axis = "x", c = q[2], a0 = q[1], a1 = q[3], inward = 1 },
		{ axis = "y", c = q[3], a0 = q[2], a1 = q[4], inward = -1 },
		{ axis = "x", c = q[4], a0 = q[3], a1 = q[1], inward = -1 },
		{ axis = "y", c = q[1], a0 = q[4], a1 = q[2], inward = 1 },
	}
end

local function segLen(s)
	return math.abs(s.a1 - s.a0)
end

-- The distance t along wall face s (from its a0) of plan coordinate a along it.
local function alongSeg(s, a)
	return (s.a1 > s.a0 and 1 or -1) * (a - s.a0)
end

-- The plan coordinate along s at distance t from its a0.
local function segAt(s, t)
	return s.a0 + (s.a1 > s.a0 and t or -t)
end

-- The plan point {x, y, z} at distance t along wall face s, o off it into the room.
local function wallPoint(s, t, o, z)
	local a, c = segAt(s, t), s.c + s.inward * o
	if s.axis == "x" then
		return { a, c, z }
	end
	return { c, a, z }
end

-- The span {t0, t1} along wall face s that plan rect r covers where r comes within depth d of the face, or nil.
local function touchSpan(s, r, d)
	local lo, hi, b0, b1 = r[2], r[4], r[1], r[3]
	if s.axis == "y" then
		lo, hi, b0, b1 = r[1], r[3], r[2], r[4]
	end
	local near = s.inward > 0 and lo - s.c or s.c - hi
	local far = s.inward > 0 and hi - s.c or s.c - lo
	if near >= d or far <= 0 then
		return nil
	end
	local t0, t1 = alongSeg(s, b0), alongSeg(s, b1)
	t0, t1 = math.max(math.min(t0, t1), 0), math.min(math.max(t0, t1), segLen(s))
	return t1 > t0 and { t0, t1 } or nil
end

-- Spans {t0, t1} less each of the cuts.
local function minusSpans(spans, cuts)
	for _, c in cuts do
		local out = {}
		for _, sp in spans do
			if c[2] <= sp[1] or c[1] >= sp[2] then
				table.insert(out, sp)
			else
				if c[1] > sp[1] then
					table.insert(out, { sp[1], c[1] })
				end
				if c[2] < sp[2] then
					table.insert(out, { c[2], sp[2] })
				end
			end
		end
		spans = out
	end
	return spans
end

-- The trim runs (Kit.trimRun points) w deep off a room's walls at height z: spans[i] lists the stretches {t0, t1} of
-- loop face i the trim runs along (any shorter than w left out). A stretch that reaches its face's end joins the
-- next face's stretch that starts at its start through their shared corner point; any other end is free, on its
-- point (a jamb, a piece's side, a wall face). The loop must be broken somewhere.
local function loopRuns(loop, spans, w, z)
	local flat = {}
	for i, list in spans do
		table.sort(list, function(p, q)
			return p[1] < q[1]
		end)
		for _, sp in list do
			if sp[2] - sp[1] >= w then
				table.insert(flat, { i = i, t0 = sp[1], t1 = sp[2] })
			end
		end
	end
	local n = #flat
	local function joins(k)
		local p, q = flat[k], flat[k % n + 1]
		return q.i == p.i % #loop + 1 and p.t1 == segLen(loop[p.i]) and q.t0 == 0
	end
	local start
	for k = 1, n do
		if not joins((k - 2) % n + 1) then
			start = k
			break
		end
	end
	local runs, run = {}, nil
	if not start then
		return runs
	end
	local h = w / 2
	for j = 0, n - 1 do
		local f = flat[(start - 1 + j) % n + 1]
		local s = loop[f.i]
		if not run then
			run = { wallPoint(s, f.t0, h, z) }
		end
		if joins((start - 1 + j) % n + 1) then
			table.insert(run, wallPoint(s, segLen(s) - h, h, z))
		else
			table.insert(run, wallPoint(s, f.t1, h, z))
			table.insert(runs, run)
			run = nil
		end
	end
	return runs
end

-- I2 panelling (walnut slats with brass reveals) on wall face s over t0..t1 from zb to zt: a frame of PANEL_RAIL
-- rails PANELLING_D deep round the field (Kit.trimFrame); inside it a brass backing in the back half of that depth,
-- and walnut slats about PANELLING_SLAT wide in the front half, PANELLING_REVEAL apart and from the frame, filling
-- it exactly. A field too narrow for one slat is left bare.
local function panelField(m, s, t0, t1, zb, zt)
	local w, pd, rv = D.PANEL_RAIL, D.PANELLING_D, D.PANELLING_REVEAL
	local lo, hi = math.min(segAt(s, t0), segAt(s, t1)), math.max(segAt(s, t0), segAt(s, t1))
	if hi - lo < 2 * w + D.PANELLING_SLAT then
		return
	end
	Kit.trimFrame(m, "PanelRail", s.axis, lo, hi, s.c + s.inward * pd / 2, zb, zt, w, pd, F.RoomWall)
	local i0, i1, z0, z1 = lo + w, hi - w, zb + w, zt - w
	Fitout.offFace(m, "PanelReveal", s.axis, i0, i1, s.c, s.inward, 0, pd / 2, z0, z1, F.HwaTrim)
	local n = math.max(1, math.round((i1 - i0 - rv) / (D.PANELLING_SLAT + rv)))
	local sw = (i1 - i0 - (n + 1) * rv) / n
	for k = 0, n - 1 do
		local a = i0 + rv + k * (sw + rv)
		Fitout.offFace(m, "PanelSlat", s.axis, a, a + sw, s.c, s.inward, pd / 2, pd, z0, z1, F.RoomWall)
	end
end

-- One private room's wall trim (I2, I3) in m: the room's inside rect q, its front face index `front` in roomLoop(q)
-- with the screen opening o0..o1 along it and the parked leaves' spans, its back face index `back`. Skirting
-- (SKIRTING_H high, SKIRTING_D deep, Kit.trimRun) round the floor from jamb to jamb, stopping at the parked leaves,
-- at each byeongpung (its frames stand on the wall) and at the floor-seating platform's riser face (WEST_PLATFORM,
-- when it stands in the room; its kick is a shadow recess behind), and again on the platform's deck along the walls
-- it backs onto; a crown (CROWN_H, CROWN_D) round
-- under the ceiling (Kit.trimRect); and panelling fields (panelField) on the back wall between the skirting or the
-- top of the piece standing against it (a sideboard, a byeongpung, the platform's skirting) and the crown, split
-- where those tops change. The sideboards stand on legs set back from the wall, so the skirting runs behind them.
local function roomTrim(m, q, front, o0, o1, leaves, back)
	local loop = roomLoop(q)
	local zC, zSk = Plan.Z_LOWER_CEIL, zL + D.SKIRTING_H
	local pl, open = Plan.WEST_PLATFORM, platformSides()
	local zDeck = zL + Plan.WEST_PLATFORM_RISE
	local riser = rect(pl)
	for side in open do
		riser = Fitout.inset(riser, side, D.NOSING_OVER)
	end
	-- a byeongpung's span along a wall face, BYEONG_FRAME / 2 wider each side: its frames' posts turn with its folds,
	-- so their corners stand that far past its rect at most
	local fw = D.BYEONG_FRAME / 2
	local function byeongSpan(s, r, d)
		local sp = touchSpan(s, r, d)
		return sp and { sp[1] - fw, sp[2] + fw }
	end
	local floorSpans, deckSpans = {}, {}
	for i, s in loop do
		local byeong = {}
		for _, r in Plan.BYEONGPUNG do
			local sp = byeongSpan(s, r, D.SKIRTING_D)
			if sp then
				table.insert(byeong, sp)
			end
		end
		local cuts = table.clone(byeong)
		local sp = touchSpan(s, riser, D.SKIRTING_D)
		if sp then
			table.insert(cuts, sp)
		end
		if i == front then
			table.insert(cuts, { alongSeg(s, o0), alongSeg(s, o1) })
			for _, l in leaves do
				local t0, t1 = alongSeg(s, l[1]), alongSeg(s, l[2])
				table.insert(cuts, { math.min(t0, t1), math.max(t0, t1) })
			end
		end
		floorSpans[i] = minusSpans({ { 0, segLen(s) } }, cuts)
		local deck = touchSpan(s, pl, D.SKIRTING_D)
		deckSpans[i] = deck and minusSpans({ deck }, byeong) or {}
	end
	local zm = D.SKIRTING_H / 2
	for _, set in { { floorSpans, zL }, { deckSpans, zDeck } } do
		for _, run in loopRuns(loop, set[1], D.SKIRTING_D, set[2] + zm) do
			Kit.trimRun(m, "Skirting", run, { 0, 0, 1 }, D.SKIRTING_D, D.SKIRTING_H, F.HwaPiping)
		end
	end
	Kit.trimRect(m, "Crown", q, zC - D.CROWN_H, zC, D.CROWN_D, F.RoomWall)
	-- the panelling's foot along the back wall: the tops of the pieces against it over the skirting's
	local s = loop[back]
	local tops = {}
	local function top(sp, z)
		if sp then
			table.insert(tops, { math.max(sp[1], 0), math.min(sp[2], segLen(s)), z })
		end
	end
	for _, r in Plan.ROOM_SIDEBOARDS do
		top(touchSpan(s, r, D.PANELLING_D), zL + D.SIDEBOARD_H)
	end
	for _, r in Plan.BYEONGPUNG do
		top(byeongSpan(s, r, D.PANELLING_D), (onPlatform(r) and zDeck or zL) + D.BYEONG_H)
	end
	top(touchSpan(s, pl, D.PANELLING_D), zDeck + D.SKIRTING_H)
	local cuts = { 0, segLen(s) }
	for _, t in tops do
		table.insert(cuts, t[1])
		table.insert(cuts, t[2])
	end
	table.sort(cuts)
	local fields = {}
	for k = 1, #cuts - 1 do
		local t0, t1 = cuts[k], cuts[k + 1]
		if t1 > t0 then
			local zb = zSk
			for _, t in tops do
				if t[1] < t1 and t[2] > t0 then
					zb = math.max(zb, t[3])
				end
			end
			local last = fields[#fields]
			if last and last[3] == zb then
				last[2] = t1
			else
				table.insert(fields, { t0, t1, zb })
			end
		end
	end
	for _, fd in fields do
		panelField(m, s, fd[1], fd[2], fd[3], zC - D.CROWN_H)
	end
end

-- HWA lower's all-zone detail (phase 5c2: I2, I3, I4, I5, I7, I9, L4), its own zone so the Lower and Structure rows
-- stay as built:
-- - in each private room but the restroom room, the wall trim (roomTrim), its own chunk;
-- - the column cladding (I5) on HWA's columns: a stone base CLAD_BASE_H high on the column's base ring and brass bands
--   CLAD_BAND_H high on its top, at the door heads and under the ceiling, all as proud as the rings (decor, not in the
--   plan's column check); on the cruciform B2 the base only, round its cross;
-- - the threshold strips (I9): brass, THRESHOLD_T on the tiles across the glass bar's door between its jambs and
--   each room's walk-in gaps between their screens, as deep as the jambs and stiles; and in the flush door's
--   opening through the bar-lounge wall, flush with both floors;
-- (each structure, locked: wall cladding, column, floor)
-- - the glass bar's parked door leaves' pulls (I4, Facade.parkedPanels): a brass bar on standoffs (as a decor door's)
--   up the leading stile of each leaf's open face;
-- - the exit signs (I7) at HWA_EXIT_SIGNS: the house's exit sign (Circulation.exitSign) hung EXIT_SIGN_DROP under
--   the ceiling on its rods, its face toward the sign's plan yaw (north or south);
-- - a staff-only plate (L4) on the core's north face over the service-lift door.
-- The bar-lounge wall stays unpanelled (build-design 6 R9: its reading by the bookcase door is b1's call).
function Zones.Lower.HwaDetail(f)
	local rw, ri, wi, wx = Plan.ROOM_WALL, Plan.ROOM_OPEN_INSET, Plan.LOWER_WALL[2], Plan.WEST_ROOM_X
	local ny, W1 = Plan.NORTH_ROOM_Y, PLATE - wi
	local zC, zDoor = Plan.Z_LOWER_CEIL, zL + Plan.DOOR_H
	for i, r in Plan.NORTH_ROOMS do
		local m, flush = Kit.chunk("NorthRoom" .. i .. "_Trim")
		local o0, o1 = r[1] + ri, r[2] - ri
		roomTrim(m, { r[1] + rw, ny + rw, r[2] - rw, W1 }, D.ROOM_FACE_S, o0, o1,
			Fitout.screenLeaves(o0, o1, northRoomGaps(i), r[1] + rw, r[2] - rw), D.ROOM_FACE_N)
		Kit.structural(m)
		flush(f)
	end
	for i, r in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local m, flush = Kit.chunk("WestRoom" .. i .. "_Trim")
			local o0, o1 = r[1] + ri, r[2] - ri
			roomTrim(m, { wi, r[1] + rw, wx - rw, r[2] - rw }, D.ROOM_FACE_E, o0, o1,
				Fitout.screenLeaves(o0, o1, { Plan.WEST_SCREEN_DOORS[i] }, r[1] + rw, r[2] - rw), D.ROOM_FACE_W)
			Kit.structural(m)
			flush(f)
		end
	end
	-- column cladding
	local zBase, bh = zL + D.RING_H, D.CLAD_BAND_H
	local zBaseTop = zBase + D.CLAD_BASE_H
	local cr = Plan.COL_R + D.CLAD_PROUD
	local decor = { decor = true }
	for _, c in Plan.COLS do
		if c[1] < Plan.INT_X then
			local m, flush = Kit.chunk("Cladding_" .. columnLabel(c))
			Kit.cylinder(m, "CladBase", c[1], c[2], zBase, zBaseTop, cr, F.HwaFloor, decor)
			for _, z in { zBaseTop, zDoor - bh, zC - bh } do
				Kit.cylinder(m, "CladBand", c[1], c[2], z, z + bh, cr, F.HwaTrim, decor)
			end
			Kit.structural(m)
			flush(f)
		end
	end
	local m, flush = Kit.chunk("Cladding_B2")
	local cx, cy = Plan.CROSS[1], Plan.CROSS[2]
	local a, b = Plan.CROSS_ARM / 2 + D.CLAD_PROUD, Plan.CROSS_SPAN / 2 + D.CLAD_PROUD
	Kit.box(m, "CladBase", cx - a, cy - b, zBase, cx + a, cy + b, zBaseTop, F.HwaFloor, decor)
	Kit.box(m, "CladBase", cx - b, cy - a, zBase, cx - a, cy + a, zBaseTop, F.HwaFloor, decor)
	Kit.box(m, "CladBase", cx + a, cy - a, zBase, cx + b, cy + a, zBaseTop, F.HwaFloor, decor)
	Kit.structural(m)
	flush(f)
	-- thresholds
	m, flush = Kit.chunk("Thresholds")
	local zT = zL + D.THRESHOLD_T
	local line, lineOpts = barNorthLine()
	local bd, h = Plan.BAR_DOOR, D.MULLION_D / 2
	Kit.box(m, "Threshold", bd[1], line.c - h, zL, bd[2], line.c + h, zT, F.HwaTrim, decor)
	local mu = D.MULLION / 2
	for i in Plan.NORTH_ROOMS do
		for _, g in northRoomGaps(i) do
			local c = ny + rw / 2
			Kit.box(m, "Threshold", g[1], c - mu, zL, g[2], c + mu, zT, F.HwaTrim, decor)
		end
	end
	for i in Plan.WEST_ROOMS do
		if i ~= restroomRoom() then
			local g, c = Plan.WEST_SCREEN_DOORS[i], wx - rw / 2
			Kit.box(m, "Threshold", c - mu, g[1], zL, c + mu, g[2], zT, F.HwaTrim, decor)
		end
	end
	local cd = Plan.CLUB_DOOR
	Kit.box(m, "Threshold", Plan.INT_X, cd[1], zL - D.FINISH_T, Plan.INT_X + Plan.INT_WALL, cd[2], zL, F.HwaTrim)
	Kit.structural(m)
	flush(f)
	-- the glass bar's door pulls: on the leaf nearest the line its line-side face, on the farthest its far face
	m, flush = Kit.chunk("BarDoorPulls")
	local panels = Facade.parkedPanels(line, bd, lineOpts)
	local zc, hl, set, pr = zL + Plan.COUNTER_Z, D.DOOR_PULL_L / 2, D.DOOR_PULL_SET, D.DOOR_PULL_R
	local function pull(q, out)
		local lead = q.p0 >= bd[2] and q.p0 + D.MULLION / 2 or q.p1 - D.MULLION / 2
		local face = line.c + q.off + out * h
		local function pt(o, z)
			return lead, face + out * o, z
		end
		local ax, ay, az = pt(set, zc - hl)
		local bx, by, bz = pt(set, zc + hl)
		Kit.tube(m, "PullBar", ax, ay, az, bx, by, bz, pr, F.HwaTrim, decor)
		for _, z in { zc - hl + pr, zc + hl - pr } do
			local sx, sy, sz = pt(0, z)
			local ex, ey, ez = pt(set, z)
			Kit.tube(m, "PullStandoff", sx, sy, sz, ex, ey, ez, pr / 2, F.HwaTrim, decor)
		end
	end
	local near, far = panels[1], panels[1]
	for _, q in panels do
		near = math.abs(q.off) < math.abs(near.off) and q or near
		far = math.abs(q.off) > math.abs(far.off) and q or far
	end
	for _, q in panels do
		local away = q.off > 0 and 1 or -1
		if q == near then
			pull(q, -away)
		end
		if q == far then
			pull(q, away)
		end
	end
	flush(f)
	-- the glass bar's door portal (brief 21 item 12): brass casings on the walkway side of the north line, the jambs on
	-- the opening's edges from the floor to the door head and the head across both, meeting flush on the head's
	-- underside; the lit line centred in the reveal (the jambs' inner faces and the head's soffit), the jambs' runs
	-- meeting the head's flush; the BAR plaque over the head on the transom glass, its halo behind it
	m, flush = Kit.chunk("BarPortal")
	local pw, pd, lw, lt = D.BAR_PORTAL_W, D.BAR_PORTAL_D, D.BAR_PORTAL_LED_W, D.BAR_PORTAL_LED_T
	local o0, o1 = h, h + pd -- off the line's centre, walkway side (the parked leaves are on the other)
	local l0 = o0 + (pd - lw) / 2
	local zHead = zDoor + pw
	local function side(name, a0, a1, z0, z1, oo0, oo1, finish)
		return Fitout.offFace(m, name, "x", a0, a1, line.c, 1, oo0, oo1, z0, z1, finish, decor)
	end
	side("PortalJambW", bd[1] - pw, bd[1], zL, zDoor, o0, o1, F.BarPortal)
	side("PortalJambE", bd[2], bd[2] + pw, zL, zDoor, o0, o1, F.BarPortal)
	side("PortalHead", bd[1] - pw, bd[2] + pw, zDoor, zHead, o0, o1, F.BarPortal)
	side("PortalLineW", bd[1], bd[1] + lt, zL, zDoor - lt, l0, l0 + lw, F.BarPortalLed)
	side("PortalLineE", bd[2] - lt, bd[2], zL, zDoor - lt, l0, l0 + lw, F.BarPortalLed)
	Kit.light(side("PortalLineHead", bd[1], bd[2], zDoor - lt, zDoor, l0, l0 + lw, F.BarPortalLed), "BarPortal")
	local pcx, phw, pha = (bd[1] + bd[2]) / 2, D.BAR_PLAQUE_W / 2, D.BAR_PLAQUE_HALO
	local pz0 = zHead + D.BAR_PLAQUE_SET
	local pz1 = pz0 + D.BAR_PLAQUE_H
	local g = D.GLASS_T / 2 -- the transom glass's walkway face
	local halo = side("PlaqueHalo", pcx - phw - pha, pcx + phw + pha, pz0 - pha, pz1 + pha, g, g + lt, F.BarPortalLed)
	Kit.light(halo, "BarPlaque", Fitout.SIDE_FACE[Fitout.outSide("x", 1)])
	local face = side("BarPlaque", pcx - phw, pcx + phw, pz0, pz1, g + lt, g + lt + D.PLAQUE_T, F.BarPlaque)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Fitout.SIDE_FACE[Fitout.outSide("x", 1)]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.PLAQUE_PPS
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "BAR"
	label.Font = D.SIGN_FONT
	label.TextSize = D.BAR_PLAQUE_TEXT * D.PLAQUE_PPS
	label.TextColor3 = Kit.LightColor
	label.Parent = gui
	gui.Parent = face
	flush(f)
	-- exit signs
	m, flush = Kit.chunk("ExitSigns")
	local zFoot = zC - D.EXIT_SIGN_DROP - D.EXIT_SIGN_H
	for _, e in Plan.HWA_EXIT_SIGNS do
		local x, y, yaw = e[1], e[2], e[3]
		assert(yaw == Fitout.FACING.N or yaw == Fitout.FACING.S, "HWA_EXIT_SIGNS: a sign faces north or south")
		local out = yaw == Fitout.FACING.N and 1 or -1
		Build.Circulation.exitSign(m, "x", x, y - out * D.EXIT_SIGN_T / 2, out, zFoot, zC)
	end
	flush(f)
	-- the staff-only plate over the service-lift door
	m, flush = Kit.chunk("StaffSign")
	local sl, ssw, ssh = Plan.SVC_DOOR_LOWER, D.STAFF_SIGN_W / 2, D.STAFF_SIGN_H
	local scx, scz = (sl[1] + sl[2]) / 2, zDoor + ssh
	local plate = Fitout.offFace(m, "StaffSign", "x", scx - ssw, scx + ssw, Plan.CORE[4], 1, 0, D.PLAQUE_T,
		scz - ssh / 2, scz + ssh / 2, F.HwaTrim, decor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Fitout.SIDE_FACE[Fitout.outSide("x", 1)]
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = D.PLAQUE_PPS
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = P.Invisible.Transparency
	label.Text = "직원 전용\nSTAFF ONLY"
	label.Font = D.SIGN_FONT
	label.TextSize = D.STAFF_SIGN_TEXT * D.PLAQUE_PPS
	label.TextColor3 = F.HwaPiping[2]
	label.Parent = gui
	gui.Parent = plate
	flush(f)
end

-- A model built by a Club constructor, parented into `parent` and yielded on, as Kit.chunk's flush does.
local function flushModel(m, parent)
	m.Parent = parent
	task.wait()
	return m
end

-- The part of the VIP ledge (world box lo..hi, its top at lo.Y) a moving head whose tilt axis is at `origin`
-- can light within `range` (its Range times HEAD_VIP_REACH): the ledge's top within the head's reach (the
-- horizontal radius sqrt(range^2 - height^2) round the point under it), as an axis-aligned box. Of the two boxes that keep the
-- ledge's whole extent along one axis (clipped to the reach) and limit the other until the far corners are in
-- reach, the larger. Asserts that the reach meets the ledge. Returns the box's corners lo, hi (world).
local function vipReach(origin, lo, hi, range)
	local up = origin.Y - lo.Y
	assert(range > up, "Build: a VIP head's Range does not reach down to the VIP ledge")
	local r = math.sqrt(range * range - up * up)
	local c = Vector2.new(origin.X, origin.Z)
	local nearest = Vector2.new(math.clamp(c.X, lo.X, hi.X), math.clamp(c.Y, lo.Z, hi.Z))
	assert((nearest - c).Magnitude < r, "Build: a VIP head's reach misses the VIP ledge")
	local best, bestArea
	for _, axes in { { "X", "Z" }, { "Z", "X" } } do
		local k, o = axes[1], axes[2]
		local k0, k1 = math.max(lo[k], origin[k] - r), math.min(hi[k], origin[k] + r)
		local far = math.max(math.abs(k0 - origin[k]), math.abs(k1 - origin[k]))
		local reach = math.sqrt(math.max(r * r - far * far, 0))
		local o0, o1 = math.max(lo[o], origin[o] - reach), math.min(hi[o], origin[o] + reach)
		local area = (k1 - k0) * (o1 - o0)
		if k1 > k0 and o1 > o0 and not (bestArea and bestArea >= area) then
			local b0, b1 = { Y = lo.Y }, { Y = hi.Y }
			b0[k], b1[k], b0[o], b1[o] = k0, k1, o0, o1
			best, bestArea = { Vector3.new(b0.X, b0.Y, b0.Z), Vector3.new(b1.X, b1.Y, b1.Z) }, area
		end
	end
	assert(best, "Build: no box of the VIP ledge lies within a VIP head's reach")
	return best[1], best[2]
end

-- ECLIPSE's light rig and club detail (phase 5c1, Build.Club): the flush door's HWA face (LED frame,
-- violet leak, plaque) in DoorFace; the pit's lit nosings; the VIP ceiling speaker pair aimed at the
-- ledge's middle at ear height and the service bar's wall speaker (its lowest point at CLUB_RIG_MIN_Z)
-- aimed at the bar's front; the haze machines on the DJ platform, aimed at the pit centre. Then the Rig
-- model (streamed whole): the halo (Plan.HALO_OUTER and HALO_INNER, its underside at HALO_Z) with the moving
-- heads and strobes on its rings, the corona (Plan.CORONA) flush under the ceiling round it with its lights
-- (Plan.CORONA_LIGHTS), the colour wash's haze over the pit (item 17: Wash, its band HAZE_WASH_LO to _HI), the
-- line arrays on their cables aimed at the pit centre, the LED wall behind the DJ and
-- the console's LED face, the lasers (built dark: the laser engine's on their mounts once its sets are live, else
-- the two on the DJ stacks fanned toward the pit centre), the north
-- glass's LED lines, and the ClubRig motion script (driven by the club's set, so Systems.Sound comes first;
-- breathing the halo's glow with the set's swell and the corona's with the halo's; firing the lasers on bursts;
-- sweeping the VIP ledge with the heads marked Vip; reaching the door's leak through the ObjectValue Door and the VIP
-- dance inlay through VipDance).
-- The club's haze (item 17) into m, each box a Club.hazeBox. The colour wash (Haze, ClubRig drives it): a column
-- over the pit dn, half a puff in from its rim, from HAZE_WASH_LO to HAZE_WASH_HI, at HAZE_WASH_DENSITY and
-- HAZE_WASH_T; round it HAZE_RINGS rings HAZE_SIZE wide (each four boxes: north and south across, west and east
-- between), from half a puff over the club's floor, each HAZE_RING_FALL as dense and as opaque as the one inside, so
-- the haze thins past the rim with no edge. The white mist (Mist, steady): the rest of the club's plan, club, half a
-- puff in from its walls and glass, outside the pit and the vestibule, at HAZE_MIST_DENSITY and HAZE_MIST_T in
-- LightColorLed at HAZE_MIST_BRIGHTNESS. Every box's rate is its density times its plan area.
local function washHaze(m, dn, club)
	local h = D.HAZE_SIZE / 2
	local zFloor, zTop = Plan.Z_LOWER + h, D.HAZE_WASH_HI
	local function area(r)
		return (r[3] - r[1]) * (r[4] - r[2])
	end
	local function wash(r, z0, k)
		local f = D.HAZE_RING_FALL ^ k
		Club.hazeBox(m, "Haze", r, z0, zTop, D.HAZE_WASH_DENSITY * f * area(r), 1 - (1 - D.HAZE_WASH_T) * f,
			Kit.LightColorUv, D.HAZE_WASH_BRIGHTNESS, false)
	end
	wash({ dn[1] + h, dn[2] + h, dn[3] - h, dn[4] - h }, D.HAZE_WASH_LO, 0)
	for k = 1, D.HAZE_RINGS do
		local i, o = D.HAZE_SIZE * (k - 1), D.HAZE_SIZE * k
		local a = { dn[1] - i, dn[2] - i, dn[3] + i, dn[4] + i }
		local b = { dn[1] - o, dn[2] - o, dn[3] + o, dn[4] + o }
		for _, r in { { b[1], a[4], b[3], b[4] }, { b[1], b[2], b[3], a[2] }, { b[1], a[2], a[1], a[4] },
			{ a[3], a[2], b[3], a[4] } } do
			wash(r, zFloor, k)
		end
	end
	local c = { club[1] + h, club[2] + h, club[3] - h, club[4] - h }
	local v = Plan.VESTIBULE
	local vx = v[3] + h
	for _, r in {
		{ c[1], c[2], c[3], dn[2] }, { c[1], dn[4], c[3], c[4] }, { dn[3], dn[2], c[3], dn[4] },
		{ vx, dn[2], dn[1], dn[4] }, { c[1], dn[2], vx, v[2] - h }, { c[1], v[4] + h, vx, dn[4] },
	} do
		Club.hazeBox(m, "Mist", r, zFloor, zTop, D.HAZE_MIST_DENSITY * area(r), D.HAZE_MIST_T, Kit.LightColorLed,
			D.HAZE_MIST_BRIGHTNESS, true)
	end
end

-- The ClubRig script's tuning attributes (Build.ClubRig and RaveRig read them): placeless values only, so the Build's
-- last step leaves them as they are (Build/OnFrame.luau); a world point, CFrame, direction or height the rig needs
-- goes on the script under its own BuildNames.Rig name and in OnFrame.CARRY.
local CLUB_RIG_TUNING = table.freeze({
	PanSpeed = D.HEAD_PAN_SPEED,
	TiltSpeed = D.HEAD_TILT_SPEED,
	SpeedMin = D.HEAD_SPEED_MIN,
	TiltMax = D.HEAD_TILT_MAX,
	ScanPeriod = D.HEAD_SCAN_PERIOD,
	ScanRatio = D.HEAD_SCAN_RATIO,
	SpreadMin = D.HEAD_SPREAD_MIN,
	VipPeriod = D.HEAD_VIP_PERIOD,
	HeadMin = D.HEAD_MIN,
	HeadFlash = D.HEAD_FLASH,
	HeadBrightness = Kit.Light.ClubHead.Brightness,
	White = Kit.LightColorLed,
	LensWhite = F.ClubLens[2],
	WashA = Kit.LightColorUv,
	WashB = Kit.LightColorBlue,
	LensA = F.ClubUv[2],
	LensB = F.ClubBlue[2],
	WashAngle = D.WASH_ANGLE,
	WashRange = D.WASH_RANGE,
	WashLevel = D.WASH_LEVEL,
	WashLens = D.WASH_LENS,
	BurstAngle = Kit.Light.ClubHead.Angle,
	CoreTurn = D.WASH_CORE_TURN,
	CoreSharp = D.WASH_CORE_SHARP,
	PhraseMin = D.WASH_PHRASE_MIN * D.WASH_BAR,
	PhraseMax = D.WASH_PHRASE_MAX * D.WASH_BAR,
	WashFade = D.WASH_FADE_BARS * D.WASH_BAR,
	BeamT = D.BEAM_T,
	BeamGlowT = D.BEAM_GLOW_T,
	BeamGlowW = D.BEAM_GLOW_W,
	BeamClear = D.BEAM_HEAD_CLEAR,
	LensR = D.HEAD_LENS_R,
	HazeBrightness = D.HAZE_WASH_BRIGHTNESS,
	BeamCoreW = D.BEAM_CORE_W,
	HazeBurst = D.HAZE_WASH_BURST,
	BeamSoft = D.HEAD_BEAM_SOFT,
	BeamSwell = D.HEAD_BEAM_SWELL,
	BeamEase = D.HEAD_BEAM_EASE,
	ParBrightness = Kit.Light.ClubPar.Brightness,
	BeamCapLength = D.BEAM_CAP_LEN,
	BeamFadeSteps = D.BEAM_FADE_STEPS,
	FlashOn = D.FLASH_ON,
	StrobeBrightness = Kit.Light.ClubStrobe.Brightness,
	LevelSmooth = D.LEVEL_SMOOTH,
	PeakFall = D.CLUB_PEAK_FALL,
	Quiet = D.CLUB_QUIET,
	DropFast = D.DROP_FAST,
	DropSlow = D.DROP_SLOW,
	DropRatio = D.DROP_RATIO,
	DropTime = D.DROP_TIME,
	DropCooldown = D.DROP_COOLDOWN,
	Dim = D.LED_DIM,
	LedMode = D.LED_MODE,
	LedWave = D.LED_WAVE,
	LedBrightness = Kit.Light.ClubLedWall.Brightness,
	LaserFan = D.LASER_FAN,
	LaserTilt = D.LASER_TILT,
	LaserTiltPeriod = D.LASER_TILT_PERIOD,
	LaserRise = D.LASER_RISE,
	LaserMax = D.LASER_MAX_REACH,
	LaserSweep = D.LASER_SWEEP,
	LaserPeriod = D.LASER_PERIOD,
	GlassChase = D.GLASS_LINE_CHASE,
	MotionSmooth = D.MOTION_SMOOTH,
	LedSmooth = D.LED_SMOOTH,
	HeadEase = D.HEAD_EASE,
	ClockResync = D.CLOCK_RESYNC,
	LedBase = D.LED_BASE,
	LedKnee = D.LED_KNEE,
	LedPeak = D.LED_PEAK,
	HeadRange = Kit.Light.ClubHead.Range,
	LeakBrightness = Kit.Light.ClubDoorLeak.Brightness,
	GlowMin = D.HALO_GLOW_MIN,
	LevelLo = D.HALO_LEVEL_LO,
	LevelHi = D.HALO_LEVEL_HI,
	SwellTau = D.HALO_SWELL_TAU,
	CoronaGlow = D.CORONA_GLOW,
	CoronaBrightness = Kit.Light.Corona.Brightness,
	LaserFade = D.LASER_FADE,
	LaserT = D.LASER_T,
	BurstRatio = D.CLUB_BURST_RATIO,
	BurstSwell = D.CLUB_BURST_SWELL,
	BurstHold = D.CLUB_BURST_HOLD,
	BurstCool = D.CLUB_BURST_COOL,
})
Build.CLUB_RIG_TUNING = CLUB_RIG_TUNING

local function clubRig(f)
	local zC = Plan.Z_LOWER_CEIL
	local dn = Plan.DANCE
	local pitX, pitY = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
	local zVip = vipLevels()
	local zP, console, zConsole = clubConsole()
	-- the club's walls and glass in plan: the lasers' beams end on them at rest
	local clubBox = { Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, PLATE - MULLION_IN, PLATE - MULLION_IN }
	local cd = Plan.CLUB_DOOR
	local m, flush = Kit.chunk("DoorFace")
	local leak = Club.doorFace(m, "y", Plan.INT_X, -1, cd[1], cd[2], zL, zL + Plan.DOOR_H, Plan.CLUB_DOOR_PLAQUE)
	flush(f)
	m, flush = Kit.chunk("PitNosings")
	Club.pitNosings(m, dn, Plan.DANCE_STEP, zL, zL - Plan.PIT_DEPTH / 2, Plan.PIT_RAILS, D.FINISH_T)
	-- the nosings are locked with the steps they edge
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("Speakers")
	local v = Plan.VIP_LEDGE
	local vipAim = { (v[1] + v[3]) / 2, (v[2] + v[4]) / 2, zVip + D.SOUND_Z }
	for i, q in Plan.CLUB_VIP_SPEAKERS do
		Club.ceilingSpeaker("VipSpeaker_" .. i, q[1], q[2], zC, vipAim).Parent = m
	end
	local bs, sb = Plan.CLUB_BAR_SPEAKER, Plan.SERVICE_BAR
	Club.wallSpeaker("BarSpeaker", bs[1], bs[2], Plan.CLUB_RIG_MIN_Z, { sb[3], bs[2], zL + D.SOUND_Z }).Parent = m
	local ws, wa = Plan.CLUB_SW_SPEAKER, Plan.CLUB_SW_SOUND
	Club.wallSpeaker("SwSpeaker", ws[1], ws[2], Plan.CLUB_RIG_MIN_Z, { wa[1], wa[2], zL + D.SOUND_Z }).Parent = m
	local cs, ca = Plan.CLUB_SW_CORNER_SPEAKER, Plan.CLUB_SW_CORNER_SOUND
	Club.wallSpeaker("SwCornerSpeaker", cs[1], cs[2], Plan.CLUB_RIG_MIN_Z, { ca[1], ca[2], zL + D.SOUND_Z }).Parent = m
	flush(f)
	m, flush = Kit.chunk("Haze")
	-- on the club floor in front of the south speakers (the DJs' way into the booth is the gap beside it), then on
	-- the platform beside the console's north end, each aimed at the pit
	local hazes = {}
	for _, q in Plan.CLUB_HAZE_FLOOR do
		table.insert(hazes, { q[1], q[2], zL })
	end
	for _, q in Plan.CLUB_HAZE do
		table.insert(hazes, { q[1], q[2], zP })
	end
	for i, q in hazes do
		Club.hazeMachine("Haze_" .. i, q[1], q[2], q[3], Club.toward(q[1], q[2], pitX, pitY), true).Parent = m
	end
	flush(f)
	-- the rig, streamed to a client whole (StreamingEnabled is on), so its script starts with every piece
	local rig, flushRig = Kit.chunk("Rig")
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local RN = BuildNames.Rig
	rig:SetAttribute(RN.Cue, RN.CueDefault)
	-- the rig's show venue and tag (docs/detail-notes/show-control/venues.md section 2): ECLIPSE's
	rig:SetAttribute(RN.Venue, Kit.ShowVenues.eclipse.Id)
	rig:AddTag(RN.Tag)
	flushRig(f)
	local rings = {
		{ oval = Plan.HALO_OUTER, heads = Plan.HALO_OUTER_HEADS, strobes = Plan.HALO_OUTER_STROBES,
			cables = Plan.HALO_OUTER_CABLES, pars = Plan.WASH_PARS, floods = D.HALO_FLOODS },
		{ oval = Plan.HALO_INNER, heads = Plan.HALO_INNER_HEADS, strobes = Plan.HALO_INNER_STROBES,
			cables = Plan.HALO_INNER_CABLES },
	}
	Club.halo(rig, rings, D.HALO_Z, zC)
	Club.corona(rig, Plan.CORONA, Plan.CORONA_LIGHTS, zC)
	m, flush = Kit.chunk("Wash")
	washHaze(m, dn, clubBox)
	flush(rig)
	for i, q in Plan.CLUB_ARRAYS do
		flushModel(Club.lineArray("Array_" .. i, q[1], q[2], D.HALO_Z, zC, pitX, pitY), rig)
	end
	-- the LED wall: CLUB_LED_WALL_T deep against the east glass, its glass side MULLION_D/2 in from the
	-- glass line, from the DJ plinth to the speaker stacks' top
	local lw = Plan.CLUB_LED_WALL
	m, flush = Kit.chunk("LedWall")
	Club.ledWall(m, "y", lw[2], lw[4], lw[3] - D.MULLION_D / 2, -1, zP, zP + Plan.SPEAKER_H, D.LED_PANEL, "ClubLedWall",
		Plan.CLUB_LED_WALL_T - 2 * D.CLUB_LINE)
	flush(rig)
	-- the console's LED face on its pit side, under its LED strip and over its kick
	m, flush = Kit.chunk("LedFace")
	Club.ledWall(m, "y", console[2] + D.KICK_D, console[4] - D.KICK_D, console[1], -1, zP + D.KICK_H,
		zConsole - D.GLOW_W - D.LED_GAP, D.LED_FACE_PANEL)
	flush(rig)
	-- the lasers: the laser engine's twelve on their mounts (Build/ClubLasers) once Kit's Booth and Walls sets are both
	-- live (the rule LaserVenueInput.eclipseLive reads), else today's two on the stacks for ClubRig's sweep
	local laserSets, laserSet = Kit.ShowVenues.eclipse.Rig.Sets, Kit.LaserRigNames.Set
	if laserSets[laserSet.Booth].Live and laserSets[laserSet.Walls].Live then
		m, flush = Kit.chunk(RN.EngineLasers)
		Build.ClubLasers.eclipse(m, zP + Plan.SPEAKER_H, zC)
	else
		m, flush = Kit.chunk(RN.Lasers)
		for i, q in Plan.CLUB_LASERS do
			Club.laser("Laser_" .. i, q[1], q[2], zP + Plan.SPEAKER_H, Club.toward(q[1], q[2], pitX, pitY), clubBox,
				D.LASER_MIN_Z, zC).Parent = m
		end
	end
	flush(rig)
	-- the north glass's mullions and sill along ECLIPSE, from its west wall to the east glass's sill
	m, flush = Kit.chunk("GlassLines")
	Club.glassLines(m, "x", PLATE - G, -1, Plan.INT_X + Plan.INT_WALL, PLATE - MULLION_IN, G, Plan.FIN_STEP, zL, zC)
	flush(rig)
	local motion = script.ClubRig:Clone()
	local inner = { dn[1] + Plan.DANCE_STEP, dn[2] + Plan.DANCE_STEP, dn[3] - Plan.DANCE_STEP, dn[4] - Plan.DANCE_STEP }
	local function box(r, z)
		local a, b = Kit.world(r[1], r[2], z), Kit.world(r[3], r[4], z)
		return a:Min(b), a:Max(b)
	end
	local pitMin, pitMax = box(inner, zL - Plan.PIT_DEPTH)
	local vipMin, vipMax = box(v, zVip)
	-- the VIP sweep: the HEAD_VIP_HEADS heads nearest the VIP ledge's middle in plan (ties to the lower angle),
	-- numbered as Club.halo numbers them (on through the rings in order), each sweeping the part of the ledge it
	-- can light (vipReach), written on the head as its box (OnFrame.box): VipBox and VipSize
	local vipMid = Vector2.new((v[1] + v[3]) / 2, (v[2] + v[4]) / 2)
	local near = {}
	for _, ring in rings do
		for _, deg in ring.heads do
			local x, y = Club.oval(ring.oval, math.rad(deg))
			table.insert(near, { n = #near + 1, deg = deg, d = (Vector2.new(x, y) - vipMid).Magnitude })
		end
	end
	table.sort(near, function(p, q)
		if p.d ~= q.d then
			return p.d < q.d
		end
		return p.deg < q.deg
	end)
	for k = 1, D.HEAD_VIP_HEADS do
		local head = rig.Heads["Head_" .. near[k].n]
		local lo, hi = vipReach(head.Pan.Tilt:GetAttribute(BuildNames.Motion.Pivot).Position, vipMin, vipMax,
			Kit.Light.ClubHead.Range * D.HEAD_VIP_REACH)
		local vipBox, vipSize = Build.OnFrame.box(lo, hi)
		head:SetAttribute(BuildNames.Rig.VipBox, vipBox)
		head:SetAttribute(BuildNames.Rig.VipSize, vipSize)
	end
	for k, val in CLUB_RIG_TUNING do
		motion:SetAttribute(k, val)
	end
	local R = BuildNames.Rig
	motion:SetAttribute(R.LaserMinY, Kit.world(0, 0, D.LASER_MIN_Z).Y)
	local pitBox, pitSize = Build.OnFrame.box(pitMin, pitMax)
	motion:SetAttribute(R.PitBox, pitBox)
	motion:SetAttribute(R.PitSize, pitSize)
	-- VipDance: the VIP dance inlay Systems.Lower built in this zone's system folder (none in a zone built alone);
	-- DjLight: the DJ front light on the console (RaveRig drives it)
	local platform = f:FindFirstChild("DjPlatform")
	local consoleBody = platform and platform:FindFirstChild("Console")
	for k, val in { Music = f.Parent.Parent.Sound["Sound_" .. CLUB_SOUND[1]][CLUB_SOUND[2]], Door = leak,
		VipDance = f.Parent:FindFirstChild("VipDance"), DjLight = consoleBody and consoleBody:FindFirstChild("DjFront") } do
		local ref = Instance.new("ObjectValue")
		ref.Name = k
		ref.Value = val
		ref.Parent = motion
	end
	motion.Enabled = true
	motion.Parent = rig
end

-- The VIP champagne wall's arguments for Club.bottleWall and Club.bottleWallSpots: on the partition's
-- ECLIPSE face over VIP_CHAMPAGNE_WALL, from BACKLIT_GAP over the booths' cap rails.
local function champagneWall()
	local c = Plan.PARTITION_Y + Plan.PARTITION_T
	local w = Plan.VIP_CHAMPAGNE_WALL
	return "x", w[1], w[2], c, 1, vipLevels() + D.BOOTH_BACK_H + D.CAP_RAIL_T + D.BACKLIT_GAP, D.CHAMPAGNE_ROWS
end

-- The sunken lounge's floor.
local function loungeFloor()
	return zL - Plan.CLUB_LOUNGE_DROP
end

-- Where each ECLIPSE table's tea lights stand, for the TeaLights props and the table pucks beside them (one owner,
-- so the two can't drift apart): kind "cocktail" (t a CLUB_BANQUETTE_TABLES entry: one at its centre), "coffee" (t
-- a CLUB_SOFA_GROUPS entry: two along it, half its half-length out from its centre) or "rail" (t a VIP_RAIL_TABLE
-- entry, i its index: one at each stool, on the table's middle line). Returns a list of plan {x, y}.
local function clubTeaLights(kind, t, i)
	if kind == "cocktail" then
		return { { t[1], t[2] } }
	elseif kind == "coffee" then
		local h = Plan.CLUB_COFFEE_HALF[1] / 2
		return { { t[1] - h, t[2] }, { t[1] + h, t[2] } }
	end
	local out = {}
	for _, x in Plan.VIP_RAIL_STOOLS[i] do
		table.insert(out, { x, (t[2] + t[4]) / 2 })
	end
	return out
end

-- A sofa's ends along it (Fitout.loungeBanquette's lo and hi): the one facing the city across a U's foot
-- runs under the side sofas' ends, a corner CLUB_SOFA_D long at each end; a side sofa's open (north) end
-- is an arm.
local function sofaEnds(s)
	if s[5] == Plan.FACE_N then
		return Plan.CLUB_SOFA_D, Plan.CLUB_SOFA_D
	end
	return nil, "arm"
end

-- ECLIPSE's furniture and dressing (phase 5c1; the furniture families of Furniture and Fitout): the
-- coat check (rail, hangers, coats) and the security podium in the vestibule, the photo wall; leaning
-- ledges on the pit's west and north rail runs (on posts) and on the wall lines (on brackets), drink-ledge
-- rings round C2 and C3; high-tops with counter stools and standing tops; the lounge banquettes along the
-- glass and in the west alcove (toe-lit, shelved, tufted) with cocktail tables; the sunken lounge's sofas
-- round lit coffee tables, its step's lit nosings and the mirror panels in its north bays; the VIP rail
-- tables with bar stools, the host stand, the restroom door and the champagne wall; the acoustic panels. Every
-- table carries its pucks (item 15, Club.tablePuck) in its own chunk: one at a high-top's or standing top's centre,
-- one beside each tea light (clubTeaLights) on the low tables and the VIP rail tables, away from the guests.
local function clubFurniture(f)
	local zVip = vipLevels()
	local zTop = zL + Plan.COUNTER_Z
	-- the vestibule
	local vs = Plan.VESTIBULE
	local m, flush = Kit.chunk("CoatCheck")
	Club.coatCheck(m, rect(Plan.COAT_CHECK), "S", zL, vs[4] - Plan.VESTIBULE_WALL, {
		body = F.ClubFurniture, top = F.ClubTop, trim = F.ClubTrim, coats = F.Coats,
	})
	flush(f)
	local LECTERN = { body = F.ClubFurniture, top = F.ClubTop, trim = F.ClubTrim, screen = F.ClubLens }
	m, flush = Kit.chunk("SecurityPodium")
	Club.lectern(m, rect(Plan.SECURITY_PODIUM), "W", zL, LECTERN)
	flush(f)
	m, flush = Kit.chunk("PhotoWall")
	local pw = Plan.PHOTO_WALL
	local paxis, pout = Club.faceAxis(pw[3])
	Club.photoWall(m, paxis, pw[1], pw[2], vs[2] + Plan.VESTIBULE_WALL, pout, zL, zL + Plan.DOOR_H,
		{ panel = F.ClubPlaque, halo = F.ClubLine, mark = F.ClubTrim, markInner = F.ClubFurniture }, "ClubPhoto")
	flush(f)
	-- leaning ledges and the column rings
	for i, s in Plan.PIT_LEDGES do
		m, flush = Kit.chunk("PitLedge_" .. i)
		Fitout.ledge(m, s[1], s[2], s[3], s[4], s[1] == s[3] and Plan.FACE_W or Plan.FACE_N, zL, CLUB_LEDGE, { posts = true })
		flush(f)
	end
	for i, s in Plan.CLUB_WALL_LEDGES do
		m, flush = Kit.chunk("WallLedge_" .. i)
		Fitout.ledge(m, s[1], s[2], s[3], s[4], s[5], zL, CLUB_LEDGE)
		flush(f)
	end
	for _, c in Plan.CLUB_COL_RINGS do
		m, flush = Kit.chunk("ColumnRing_" .. c[1] .. "_" .. c[2])
		Fitout.ledgeRing(m, c[1], c[2], Plan.COL_R, Plan.CLUB_COL_RING_R, zL, CLUB_LEDGE)
		flush(f)
	end
	-- high-tops with their stools, and the standing tops
	local hightop = { field = F.ClubTop, border = F.ClubFurniture, inlay = F.ClubTrim, frame = F.ClubFurniture,
		trim = F.ClubTrim }
	local stool = { kind = "counter", finishes = CLUB_STOOL, zSeat = zL + Plan.BAR_SEAT_Z }
	for i, t in Plan.CLUB_HIGHTOPS do
		m, flush = Kit.chunk("HighTop_" .. i)
		Furniture.highTop(m, "HighTop", t[1], t[2], Plan.CLUB_HIGHTOP_R, zL, zTop, hightop,
			{ stools = Plan.CLUB_HIGHTOP_STOOLS[i], stool = stool })
		Club.tablePuck(m, t[1], t[2], zTop, { "TablePuck" })
		flush(f)
	end
	for i, t in Plan.CLUB_STANDING_TOPS do
		m, flush = Kit.chunk("StandingTop_" .. i)
		Furniture.highTop(m, "StandingTop", t[1], t[2], Plan.CLUB_HIGHTOP_R, zL, zTop, hightop)
		Club.tablePuck(m, t[1], t[2], zTop, { "TablePuck" })
		flush(f)
	end
	-- the lounge banquettes (their glass-side backs inside the mullions) and their cocktail tables
	local zLow = zL + Plan.LOUNGE_TABLE_H
	local cocktail = {
		top = CLUB_TOP, collar = F.ClubTrim, spider = F.ClubFurniture, base = { r = Plan.CLUB_COCKTAIL_R / 2, trim = F.ClubTrim },
	}
	for i, b in Plan.CLUB_BANQUETTES do
		m, flush = Kit.chunk("Banquette_" .. i)
		Fitout.loungeBanquette(m, inMullions({ b[1], b[2], b[3], b[4] }), b[5], zL, Plan.CLUB_BANQUETTE_SEATS[i],
			CLUB_SEATING, {
				backD = Plan.CLUB_BANQUETTE_BACK, tuft = true, shelf = true, toe = { line = F.ClubLine, light = "Led" },
			})
		for _, t in Plan.CLUB_BANQUETTE_TABLES[i] do
			Fitout.roundTable(m, t[1], t[2], Plan.CLUB_COCKTAIL_R, zL, zLow, D.LOUNGE_TOP_T, F.ClubFurniture, nil, cocktail)
			for _, q in clubTeaLights("cocktail", t) do
				local x, y = Club.puckBeside(q[1], q[2], b[5])
				Club.tablePuck(m, x, y, zLow, { "TablePuckLow", "TablePuckUp" })
			end
		end
		flush(f)
	end
	-- the sunken lounge: sofas round lit coffee tables, the step's nosings, mirrors in the north bays
	local zLg = loungeFloor()
	local covers = {}
	for i, s in Plan.CLUB_SOFAS do
		m, flush = Kit.chunk("Sofa_" .. i)
		local lo, hi = sofaEnds(s)
		Fitout.loungeBanquette(m, { s[1], s[2], s[3], s[4] }, s[5], zLg, Plan.CLUB_SOFA_SEATS[i], CLUB_SEATING, {
			backD = Plan.CLUB_SOFA_D - Plan.CLUB_BANQUETTE_SEAT, tuft = true, throws = true, lo = lo, hi = hi,
		})
		table.insert(covers, { s[1], s[2], s[3], s[4] })
		flush(f)
	end
	local ch = Plan.CLUB_COFFEE_HALF
	for i, g in Plan.CLUB_SOFA_GROUPS do
		m, flush = Kit.chunk("CoffeeTable_" .. i)
		Fitout.loungeTable(m, { g[1] - ch[1], g[2] - ch[2], g[1] + ch[1], g[2] + ch[2] }, zLg, zLg + Plan.LOUNGE_TABLE_H,
			F.ClubFurniture, { top = CLUB_TOP, glow = { line = F.ClubLine, light = "Led" }, trim = F.ClubTrim })
		-- toward the U's open north side (its foot sofa faces north)
		for _, q in clubTeaLights("coffee", g) do
			local x, y = Club.puckBeside(q[1], q[2], Plan.FACE_N)
			Club.tablePuck(m, x, y, zLg + Plan.LOUNGE_TABLE_H, { "TablePuckLow", "TablePuckUp" })
		end
		flush(f)
	end
	m, flush = Kit.chunk("LoungeNosings")
	Club.rimLines(m, Plan.CLUB_LOUNGE, zL, { "S", "W", "E" }, covers)
	-- the nosings are locked with the steps they edge
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("Mirrors")
	local lg = Plan.CLUB_LOUNGE
	Club.mirrorPanels(m, "x", PLATE - G, -1, lg[1], lg[3], G, Plan.FIN_STEP, zL, Plan.Z_LOWER_CEIL, D.MIRROR_EVERY,
		F.ClubMirror)
	flush(f)
	-- the VIP ledge: rail tables with their stools facing the pit, the host stand, the restroom door, the
	-- champagne wall over the booths
	for i, t in Plan.VIP_RAIL_TABLE do
		m, flush = Kit.chunk("VipRailTable_" .. i)
		Fitout.counterTable(m, rect(t), zVip, zVip + Plan.COUNTER_Z,
			{ top = CLUB_TOP, frame = F.ClubFurniture, trim = F.ClubTrim }, { foot = "S" })
		for j, x in Plan.VIP_RAIL_STOOLS[i] do
			Furniture.stool(m, "Stool_" .. j, x, Plan.VIP_RAIL_STOOL_Y, Plan.FACE_N, zVip, zVip + Plan.BAR_SEAT_Z, "bar",
				CLUB_STOOL)
		end
		-- toward the rail (the stools face north)
		for _, q in clubTeaLights("rail", t, i) do
			local x, y = Club.puckBeside(q[1], q[2], Plan.FACE_N)
			Club.tablePuck(m, x, y, zVip + Plan.COUNTER_Z, { "TablePuck" })
		end
		flush(f)
	end
	m, flush = Kit.chunk("VipHostStand")
	Club.lectern(m, rect(Plan.VIP_HOST_STAND), "S", zVip, LECTERN, { lamp = true })
	flush(f)
	m, flush = Kit.chunk("VipRestroomDoor")
	local rd = Plan.VIP_RESTROOM_DOOR
	Club.decorDoor(m, "x", rd[1], rd[2], Plan.PARTITION_Y + Plan.PARTITION_T, 1, zVip, zVip + Plan.DOOR_H,
		{ casing = F.ClubFurniture, leaf = F.ClubDoor, trim = F.ClubTrim }, "VIP")
	-- a door that never opens is cladding on the partition: structure, locked
	Kit.structural(m)
	flush(f)
	m, flush = Kit.chunk("ChampagneWall")
	local ax, a0, a1, c, out, z0, rows = champagneWall()
	Club.bottleWall(m, ax, a0, a1, c, out, z0, rows, { frame = F.ClubFurniture, glow = F.ClubLine }, "BackBarLed")
	flush(f)
	-- acoustic panels on the wall faces, from above the ledges, banquettes and booth backs to ACOUSTIC_TOP
	m, flush = Kit.chunk("AcousticPanels")
	for _, r in Plan.CLUB_ACOUSTIC_RUNS do
		local axis, o = Club.faceAxis(r[5])
		local along = axis == "x" and { r[1], r[3] } or { r[2], r[4] }
		Club.acousticPanels(m, axis, along[1], along[2], axis == "x" and r[2] or r[1], o, zL + D.BOOTH_BACK_H,
			zL + D.ACOUSTIC_TOP, F.ClubAcoustic)
	end
	flush(f)
end

-- ECLIPSE (F14-F16): the DJ's black plinth, console (white strip on its pit face), speaker stacks and booth
-- monitors; the two black VIP booths on the ledge; a white strip on top of each VIP rail; the black
-- service bar (Fitout.block, white strip on its front) with its stools and back-bar; the coat-check
-- counter and the security podium; then the light rig and club detail (clubRig).
function Zones.Lower.Eclipse(f)
	local m, flush = Kit.chunk("DjPlatform")
	local zP, console, zConsole = clubConsole()
	local p = inMullions(Plan.DJ_PLATFORM)
	-- the plinth is a raised floor: structure, locked; the console, stacks and monitors stay editable
	Kit.structural(Kit.box(m, "Plinth", p[1], p[2], zL, p[3], p[4], zP, F.ClubFurniture))
	Fitout.block(m, "Console", console, zP, zConsole, F.ClubFurniture, { kick = ALL_SIDES, led = "W" })
	-- the DJ front light (brief 18 item 38) on the console's DJ side, lighting the DJs' faces; RaveRig drives it
	Kit.light(m:FindFirstChild("Console"), "DjFront", Fitout.SIDE_FACE.E)
	for i, q in Plan.DJ_CLUB_SPEAKERS do
		Club.speakerStack("Speaker_" .. i, inMullions(q), zP, zP + Plan.SPEAKER_H, "W").Parent = m
	end
	-- a booth monitor at each end of the console on the DJ's side, turned toward the deck spot (Kit.ClubLife.B2B.Deck)
	local djx, djy = table.unpack(Kit.ClubLife.B2B.Deck)
	for i, y in { console[2] + D.MONITOR_W / 2, console[4] - D.MONITOR_W / 2 } do
		local x = console[3] + D.MONITOR_D / 2
		Club.monitor("Monitor_" .. i, x, y, zP, Club.toward(x, y, djx, djy)).Parent = m
	end
	flush(f)
	local zVip, zRail = vipLevels()
	for _, x0 in Plan.VIP_BOOTH_X do
		m, flush = Kit.chunk("VipBooth_" .. x0)
		local r = booth(x0, Plan.VIP_BOOTH_Y)
		Fitout.booth(m, r, "S", zVip, CLUB_BOOTH)
		-- the champagne tower's place (phase 6b2, Kit.Bars.Tower): an Attachment on the table's top (vipTablePlaces)
		local c = vipTablePlaces(x0)
		local part = m:FindFirstChildWhichIsA("BasePart")
		local at = Instance.new("Attachment")
		at.Name = Kit.Bars.Tower.PlaceName
		local zTop = zVip + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T
		at.CFrame = part.CFrame:ToObjectSpace(CFrame.new(Kit.world(c[1], c[2], zTop)))
		at.Parent = part
		flush(f)
	end
	m, flush = Kit.chunk("VipRailStrips")
	for _, pts in Club.vipRailLines() do
		local r = Club.vipStripRun(pts, zRail)
		for _, strip in Kit.run(m, r.name, r.points, r.section, r.finish, r.opts) do
			if strip.Name == r.name then
				Kit.light(strip, "RailStrip")
			end
		end
	end
	flush(f)
	lowerBar(f, "ServiceBar", lowerBars().Service)
	clubFurniture(f)
	clubRig(f)
end

-- UMBRA (F17, U1-U9; phase 5c2): dense, teal and gold. The lacquered bulkhead round the room with its gold
-- reveal, the coffer beams (Plan.UMBRA_COFFERS, centre lines, UMBRA_COFFER_W wide) with their gold reveal lines
-- (cofferReveals) under the lacquered ceiling, the chandeliers (Plan.UMBRA_CHANDELIERS) and the wicker fans in the
-- coffer bays (Plan.UMBRA_FANS); the clusters (Plan.UMBRA_CLUSTERS): a small round A7 table (cluster 1's the square
-- card table) and its club chairs and sofa (clubSeat), an inlaid rug turned with the cluster under each one with a
-- chandelier; the banquette runs (A12) with their small tables and club chairs, a low back with a shelf on the
-- tinted glass, a booth-high back with a shelf and a backlit panel over each table's bay on a wall; the booths on
-- the glass (A11, UMBRA_BOOTH); the bar, gold edge and foot rail, teal stools, the lacquered back-bar with walnut
-- shelves; the potted trees (Plan.UMBRA_PLANTS) in the glazed south corners; the piano corner in the foyer
-- (umbraPiano); the library wall on the west wall (Plan.UMBRA_LIBRARY, libraryRuns) with its rolling ladder and the
-- fireplace set into it (Plan.UMBRA_FIREPLACE); the humidor on the partition (Plan.UMBRA_HUMIDOR); the gramophone's
-- console on the east glass (Plan.UMBRA_GRAMOPHONE); pilasters and sconces on the walls where nothing covers them;
-- the I10 detail on the tinted glazing (glazingDetail); the brass threshold in the HWA door's opening; the two
-- bookcase doors, each its own Model built parked open with the DoorSwing script, the HWA one with its lit shelf
-- (shelfGlow).
function Zones.Lower.Umbra(f)
	local zC = Plan.Z_LOWER_CEIL
	local iw = Plan.INT_X + Plan.INT_WALL
	local room = { iw, MULLION_IN, PLATE - MULLION_IN, Plan.PARTITION_Y }
	local zSoffit = zC - D.UMBRA_SOFFIT_DROP
	-- ceiling: bulkhead, coffer beams and their reveals, chandeliers, fans
	local m, flush = Kit.chunk("Ceiling")
	Fitout.soffit(m, room, D.UMBRA_SOFFIT_W, zSoffit, zC, F.UmbraFrame, F.UmbraGold)
	local w = Plan.UMBRA_COFFER_W / 2
	for _, c in Plan.UMBRA_COFFERS do
		if c[2] == c[4] then
			Kit.box(m, "Coffer", c[1], c[2] - w, zC - D.COFFER_D, c[3], c[2] + w, zC, F.UmbraFrame)
		else
			Kit.box(m, "Coffer", c[1] - w, c[2], zC - D.COFFER_D, c[1] + w, c[4], zC, F.UmbraFrame)
		end
	end
	cofferReveals(m, zC)
	-- the bulkhead, coffers and their reveals are ceiling architecture: structure, locked
	Kit.structural(m)
	flush(f)
	for i, c in Plan.UMBRA_CHANDELIERS do
		m, flush = Kit.chunk("Chandelier_" .. i)
		Fitout.chandelier(m, c[1], c[2], zL + D.CHANDELIER_Z, zC, F.UmbraGold, P.Crystal, P.Glow)
		flush(f)
	end
	for i, c in Plan.UMBRA_FANS do
		m, flush = Kit.chunk("Fan_" .. i)
		Fitout.ceilingFan(m, c[1], c[2], zC, { frame = F.UmbraGold, blade = F.UmbraWicker })
		flush(f)
	end
	-- clusters, each in its velvet (clusterSeatFinishes), with its rug when it has a chandelier: the rug square
	-- reaches RUG_MARGIN past the farthest seat's outer edge (dist + CLUB_CHAIR_HALF), its field in the cluster's
	-- velvet, matching its seats, its band and gold lines as every UMBRA rug's
	local rugFinish = { field = F.UmbraSeat, band = F.Upholstery, line = F.UmbraGold }
	local velvets = clusterSeatFinishes()
	for k, c in Plan.UMBRA_CLUSTERS do
		m, flush = Kit.chunk("Cluster_" .. k)
		if isCardTable(c) then
			cardTable(m, c[1], c[2])
		else
			clubTable(m, c[1], c[2])
		end
		for j, s in clusterSeats(c) do
			clubSeat(m, "ClubSeat_" .. j, s.x, s.y, s.yaw, s.n, velvets[k])
		end
		if underChandelier(c[1], c[2]) then
			local reach = 0
			for _, s in c[4] do
				reach = math.max(reach, s[2] + Plan.CLUB_CHAIR_HALF)
			end
			local rug = Instance.new("Model")
			rug.Name = "Rug"
			Fitout.rug(rug, reach + D.RUG_MARGIN, zL, { field = velvets[k], band = rugFinish.band, line = rugFinish.line })
			Fitout.place(rug, c[1], c[2], c[3])
			rug.Parent = m
		end
		flush(f)
	end
	-- banquette runs (A12, Fitout.loungeBanquette): two Seats to a table over its span, SEAT_PITCH either side of it,
	-- a plain cushion between the spans; an arm at an end where one fits clear of the spans; tufted, a throw on each
	-- Seat's back cushion, a shelf with a gold inlay on the back; on the glass low (LOUNGE_BACK_H), on a wall booth
	-- high with a backlit panel over each table's bay on the wall behind
	for i, b in banquettes() do
		m, flush = Kit.chunk("Banquette_" .. i)
		local alongX = b.facing == "N" or b.facing == "S"
		local lo, hi = alongX and b.r[1] or b.r[2], alongX and b.r[3] or b.r[4]
		local spans = {}
		for _, t in b.tables do
			table.insert(spans, { t.a - Plan.SEAT_PITCH, t.a + Plan.SEAT_PITCH })
		end
		table.sort(spans, function(p, q)
			return p[1] < q[1]
		end)
		local zBack = zL + (b.glass and D.LOUNGE_BACK_H or D.BOOTH_BACK_H)
		Fitout.loungeBanquette(m, b.r, FACING[b.facing], zL, #spans, UMBRA_SEATING, {
			backD = Plan.CLUB_BANQUETTE_BACK, backH = zBack - zL, spans = spans, tuft = true, throws = true, shelf = true,
			lo = spans[1][1] - lo >= D.SOFA_ARM_W and "arm" or nil,
			hi = hi - spans[#spans][2] >= D.SOFA_ARM_W and "arm" or nil,
		})
		for j, t in b.tables do
			clubTable(m, t.tableAt[1], t.tableAt[2])
			clubSeat(m, "ClubSeat_" .. j, t.chairAt[1], t.chairAt[2], FACING[b.back], 1)
		end
		if not b.glass then
			local face = ({ S = b.r[2], N = b.r[4], W = b.r[1], E = b.r[3] })[b.back]
			local out = (b.back == "N" or b.back == "E") and -1 or 1
			local z0 = zBack + D.BACKLIT_GAP
			for _, t in b.tables do
				Fitout.backlitPanel(m, alongX and "x" or "y", t.a - Plan.SEAT_PITCH + D.BACKLIT_GAP,
					t.a + Plan.SEAT_PITCH - D.BACKLIT_GAP, face, out, z0, z0 + D.BACKLIT_H, F.UmbraGold, F.Screen, P.Glow)
			end
		end
		flush(f)
	end
	for _, x0 in Plan.UMBRA_BOOTH_X do
		m, flush = Kit.chunk("Booth_" .. x0)
		Fitout.booth(m, inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)), "S", zL, UMBRA_BOOTH)
		flush(f)
	end
	lowerBar(f, "UmbraBar", lowerBars().Umbra)
	-- potted trees: a lacquered pot UMBRA_POT square at each plant, inside the mullions where it
	-- stands on the glass, and a slim angular tree from the pot's middle, its canopy swaying
	local hp = Plan.UMBRA_POT / 2
	local pots = {}
	for i, c in Plan.UMBRA_PLANTS do
		m, flush = Kit.chunk("PottedTree_" .. i)
		local pot = inMullions({ c[1] - hp, c[2] - hp, c[1] + hp, c[2] + hp })
		table.insert(pots, pot)
		local zPot = zL + D.UMBRA_POT_H
		Kit.box(m, "Pot", pot[1], pot[2], zL, pot[3], pot[4], zPot, F.UmbraFrame)
		Fitout.tree(m, (pot[1] + pot[3]) / 2, (pot[2] + pot[4]) / 2, zPot, {
			height = D.UMBRA_TREE_H, trunk = D.PLANTER_TREE_TRUNK, stems = D.PLANTER_TREE_STEMS,
			levels = D.PLANTER_TREE_LEVELS, lean = D.UMBRA_TREE_LEAN, kink = D.UMBRA_TREE_KINK,
			branch = D.UMBRA_TREE_BRANCH, branchLen = D.UMBRA_TREE_BRANCH_LEN, taper = D.PLANTER_TREE_TAPER,
			seed = D.UMBRA_TREE_SEED + i, finish = P.Bark, collideBelow = zL + Plan.AVATAR_H,
			foliage = { finish = P.Foliage, size = D.UMBRA_FOLIAGE }, sway = true,
		})
		flush(f)
	end
	-- the piano corner: the black lacquer baby grand with its gold casters and teal bench, a reading lamp beside the
	-- bench reaching over it, on an inlaid rug from the tail to two chair depths past the keyboard (rect, as the
	-- clusters' rugs)
	local pc = umbraPiano()
	m, flush = Kit.chunk("PianoCorner")
	local rug = Instance.new("Model")
	rug.Name = "Rug"
	local rr = pc.rug
	Fitout.rug(rug, { (rr[3] - rr[1]) / 2, (rr[4] - rr[2]) / 2 }, zL, rugFinish)
	Fitout.place(rug, (rr[1] + rr[3]) / 2, (rr[2] + rr[4]) / 2, 0)
	rug.Parent = m
	Fitout.piano(m, pc.x, pc.y, pc.yaw, zL,
		{ case = F.UmbraFrame, keys = P.Ceramic, trim = F.UmbraGold, seat = F.UmbraSeat, piping = F.UmbraPiping })
	local l, bn = pc.lamp, pc.bench
	local lx, ly = (l[1] + l[3]) / 2, (l[2] + l[4]) / 2
	Fitout.floorLamp(m, lx, ly, zL, { frame = F.UmbraFrame, trim = F.UmbraGold, shade = F.Screen },
		math.deg(math.atan2((bn[2] + bn[4]) / 2 - ly, (bn[1] + bn[3]) / 2 - lx)))
	flush(f)
	-- the library wall: walnut shelving from the floor to the bulkhead, UMBRA_LIBRARY_D deep, its rolling ladder parked
	-- on the run north of the fireplace (clear of the spine by cluster 5); the fireplace between the runs, its hearth
	-- UMBRA_HEARTH_D out, its stone surround, hearth and walnut mantel structure (Fitout.fireplace); the mantel's ends
	-- run into the runs' end uprights. Over each shelf bay a BookcaseSpot (5c3-28) grazing down the shelves, on a hidden
	-- carrier (CARRIER_T square, not queryable) under the bulkhead, its back on the shelves' front
	local runs = libraryRuns()
	local t = D.CARRIER_T
	for i, run in runs do
		m, flush = Kit.chunk("Library_" .. i)
		local opts = { depth = Plan.UMBRA_LIBRARY_D }
		Fitout.wallShelves(m, "y", run[1], run[2], iw, 1, zL, zSoffit, { frame = F.Bookcase, board = F.Bookcase }, {
			depth = opts.depth,
			ladder = i == #runs and { a = (run[1] + run[2]) / 2, frame = F.Bookcase, trim = F.UmbraGold } or nil,
		})
		local x = iw + opts.depth
		for _, bay in Fitout.wallShelvesLayout(run[1], run[2], zL, zSoffit, opts).bays do
			local a = (bay[1] + bay[2]) / 2
			local carrier = Kit.box(m, "BookSpot", x, a - t / 2, zSoffit - t, x + t, a + t / 2, zSoffit, P.Invisible,
				{ decor = true, CastShadow = false })
			carrier.CanQuery = false
			Kit.light(carrier, "BookcaseSpot")
		end
		flush(f)
	end
	local fp = Plan.UMBRA_FIREPLACE
	m, flush = Kit.chunk("Fireplace")
	Fitout.fireplace(m, "y", fp[2], fp[4], iw, 1, zL,
		{ hearth = P.BlackStone, surround = P.BlackStone, firebox = P.Hood, mantel = F.Bookcase, log = P.Bark },
		{ depth = Plan.UMBRA_LIBRARY_D, hearth = Plan.UMBRA_HEARTH_D })
	flush(f)
	-- the humidor and whisky case: a lit glass vitrine on the partition, as high as the back-bar beside it
	m, flush = Kit.chunk("Humidor")
	Fitout.vitrine(m, Plan.UMBRA_HUMIDOR, "N", zL, zL + Plan.DOOR_H,
		{ frame = F.UmbraFrame, back = F.Bookcase, glass = P.Glass, shelf = P.Walnut, glow = P.Glow }, "CaseGlow",
		{ shelves = D.HUMIDOR_SHELVES })
	flush(f)
	-- the gramophone's record console against the east glass, inside the mullions
	local console = inMullions(Plan.UMBRA_GRAMOPHONE)
	m, flush = Kit.chunk("GramophoneConsole")
	Fitout.sideboard(m, console, "E", zL, zL + D.SIDEBOARD_H,
		{ body = F.UmbraFrame, top = P.BlackStone, trim = F.UmbraGold, pull = F.UmbraGold }, { legs = true })
	flush(f)
	-- the walls: pilasters about PILASTER_STEP apart up to the bulkhead, a sconce in the middle of each
	-- bay, none where something covers the face
	m, flush = Kit.chunk("WallDetail")
	for _, face in umbraWalls() do
		local len = face.a1 - face.a0
		local n = math.max(1, math.round(len / D.PILASTER_STEP))
		local bay = len / n
		local function clear(a, half)
			for _, c in face.covers do
				if a + half > c[1] and a - half < c[2] then
					return false
				end
			end
			return true
		end
		for i = 1, n do
			local a = face.a0 + (i - 1) * bay
			if face.pilasters and i > 1 and clear(a, D.PILASTER_W / 2) then
				Fitout.pilaster(m, face.axis, a, face.c, face.out, zL, zSoffit, F.UmbraFrame, F.UmbraGold)
			end
			local s = a + bay / 2
			if clear(s, D.SCONCE_W / 2) then
				Fitout.sconce(m, face.axis, s, face.c, face.out, zL + D.SCONCE_Z, F.UmbraGold, P.Glow)
			end
		end
	end
	flush(f)
	-- I10 on the tinted glazing: sills clear of what stands against the glass
	m, flush = Kit.chunk("Glazing")
	local covers = { console }
	for _, x0 in Plan.UMBRA_BOOTH_X do
		table.insert(covers, inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)))
	end
	for _, b in banquettes() do
		table.insert(covers, b.r)
	end
	for _, pot in pots do
		table.insert(covers, pot)
	end
	glazingDetail(m, zSoffit, covers)
	flush(f)
	-- the threshold in the HWA bookcase door's opening through the bar-lounge wall: brass, flush with both floors, as
	-- the flush door's (structure, locked); the leaf swings over it
	local ud = Plan.UMBRA_DOOR
	m, flush = Kit.chunk("Threshold")
	Kit.box(m, "Threshold", Plan.INT_X, ud[1], zL - D.FINISH_T, iw, ud[2], zL, F.HwaTrim)
	Kit.structural(m)
	flush(f)
	for _, b in bookcases() do
		local leaf, flushLeaf = Kit.chunk(b.name)
		local back = Fitout.bookcase(leaf, b.r, b.face, zL, zL + Plan.DOOR_H, F.Bookcase, F.BookcaseInside)
		umbraDoorHardware(leaf, b)
		if b.hint then
			shelfGlow(leaf, b)
		end
		Walls.park(leaf, b.hinge[1], b.hinge[2], DOOR_SWING)
		Walls.swing(leaf, b.hinge[1], b.hinge[2], zL, b.width, DOOR_SWING,
			{ (b.r[1] + b.r[3]) / 2, (b.r[2] + b.r[4]) / 2 }, back, "Bookcase")
		flushLeaf(f)
		-- its UMBRA face read as a door (5c3-29): the casing on the fixed wall; and its shut face lit (item 30), a
		-- DoorFaceSpot on a hidden carrier under the bulkhead DOOR_H out into UMBRA, turned to the face's middle
		m, flush = Kit.chunk(b.name .. "Casing")
		umbraDoorCasing(m, b)
		local a, t = (b.a0 + b.a1) / 2, D.CARRIER_T
		local q = b.c + b.out * Plan.DOOR_H
		local function at(u, v, z)
			return b.axis == "x" and Kit.world(u, v, z) or Kit.world(v, u, z)
		end
		local carrier = Kit.boxAt(m, "DoorSpot", 0, 0, 0, t, t, t, 0, P.Invisible, { decor = true, CastShadow = false })
		carrier.CFrame = CFrame.lookAt(at(a, q, zSoffit - t / 2), at(a, b.c, zL + Plan.DOOR_H / 2))
		carrier.CanQuery = false
		Kit.light(carrier, "DoorFaceSpot")
		flush(f)
		if b.club then
			-- a door into ECLIPSE: MusicRooms lets the set spill into UMBRA by it while it is open (built after
			-- Systems.Sound, so the zone adds the reference, replacing a rebuilt zone's)
			clubDoor(f.Parent.Parent.Sound.MusicRooms, b.name, leaf, "Umbra",
				{ (b.r[1] + b.r[3]) / 2, (b.r[2] + b.r[4]) / 2 })
		end
	end
end

-- Phase 5c3's new zones: wired here, built in their modules.
function Zones.Main.Restrooms(f)
	Build.Circulation.restrooms(f, "main")
end
function Zones.Lower.Restrooms(f)
	Build.Circulation.restrooms(f, "lower")
end
function Zones.Main.Lobby(f)
	Build.Circulation.lobby(f, "main")
end
function Zones.Lower.Lobby(f)
	Build.Circulation.lobby(f, "lower")
end
function Zones.Main.Stair(f)
	Build.Circulation.stair(f)
end
function Zones.Main.Architecture(f)
	Build.Architecture.main(f)
end
-- the room of GUST's sitting steps on the west face and the north-west corner (Build/RoomSteps); in Build.ZONES only
-- with Kit.Room.Built
function Zones.Room.Steps(f)
	Build.RoomSteps.build(f)
end

-- Fit-out zones in build order, each {system, zone}: built into the system's folder.
Build.ZONES = {
	{ "Main", "Hall" }, { "Main", "Lounge" }, { "Main", "Dining" }, { "EastWing", "Dining" }, { "Main", "Kitchen" },
	{ "Portal", "Terrace" }, { "Portal", "Lawn" }, { "Portal", "Garden" },
	{ "Lower", "Bar" }, { "Lower", "Communal" }, { "Lower", "BarLounge" }, { "Lower", "Rooms" }, { "Lower", "HwaOpen" },
	{ "Lower", "Nook" }, { "Lower", "HwaExtras" }, { "Lower", "HwaDecor" }, { "Lower", "HwaDetail" }, { "Lower", "HwaCoves" },
	{ "Lower", "HwaCeiling" }, { "Lower", "Eclipse" }, { "Lower", "Umbra" },
	{ "Main", "Restrooms" }, { "Lower", "Restrooms" }, { "Main", "Lobby" }, { "Lower", "Lobby" }, { "Main", "Stair" },
	{ "Main", "Architecture" },
	{ "Main", "Water" },
}

-- The room of GUST (Systems.Room after Systems.Envelope, and its zone Zones.Room.Steps last) is listed only with
-- Kit.Room.Built, so without it the Building has no Room folder.
if Kit.Room.Built then
	local envelope = assert(table.find(Build.SYSTEMS, "Envelope"), "Build.SYSTEMS: no Envelope")
	table.insert(Build.SYSTEMS, envelope + 1, "Room")
	table.insert(Build.ZONES, { "Room", "Steps" })
end

function Build.zone(root, system, name)
	local build = Zones[system] and Zones[system][name]
	if not build then
		error("Build.zone: no zone " .. system .. "/" .. name)
	end
	local f = Kit.folder(Kit.folder(root, system), name)
	build(f)
	Build.placeSeats(root, system .. "." .. name)
	return f
end

-- The tablet places whose seats are a zone's Seats (phase 6b2; brief 23 answer 11: one menu, each group its own TABLE):
-- each its key, menu place, MENU title (name), whether it has a tablet, and its sources, a list of { zone =
-- "<System>.<Zone>", holder = a pattern the Seat's outermost Model under the zone matches, or nil for every Seat }. A
-- place with a tablet has its Attachment built with its tablet (a bar's counter, Build's lowerBar; the cart, Build.Service)
-- in its first source's zone; one without is built here. The lower bars' groups (decision 24: Kit.Bars.Places) and the
-- cart's (decisions 29, 68: Kit.Cart's own stools, Home, then each of Serves)
local function seatPlaces()
	local out = {}
	for _, bar in Kit.Bars.Places do
		for _, g in bar.groups do
			local sources = {}
			for _, z in g.zones do
				table.insert(sources, { zone = Kit.Bars.System .. "." .. z })
			end
			table.insert(out, { key = g.key, place = bar.place, name = g.name, tablet = g.tablet ~= false,
				sources = sources })
		end
	end
	local C = Kit.Cart
	table.insert(out, { key = C.Key, place = C.Place, name = C.Name, tablet = true, sources = { C.Home } })
	for _, g in C.Serves do
		table.insert(out, { key = g.key, place = C.Place, name = g.name, tablet = false, sources = { g } })
	end
	return out
end

-- The folder of zone `zone` ("<System>.<Zone>") under the Building `root`, or nil before it is built.
local function zoneFolder(root, zone)
	local system, name = string.match(zone, "^(%w+)%.(%w+)$")
	local sf = root:FindFirstChild(system)
	return sf and sf:FindFirstChild(name)
end

-- The Seats of source `s` (seatPlaces) built so far under the Building `root`.
local function sourceSeats(root, s)
	local zf = zoneFolder(root, s.zone)
	local out = {}
	for _, d in (zf and zf:GetDescendants() or {}) do
		if d:IsA("Seat") then
			local holder, node = d, d.Parent
			while node and node ~= zf do
				if node:IsA("Model") then
					holder = node
				end
				node = node.Parent
			end
			if not s.holder or string.match(holder.Name, s.holder) then
				table.insert(out, d)
			end
		end
	end
	return out
end

-- The tablet place of seatPlaces' sp (by its key) under its sources' zone folders built so far, or nil.
local function placeOf(root, sp)
	local TP = Kit.Food.Table
	for _, s in sp.sources do
		local zf = zoneFolder(root, s.zone)
		for _, d in (zf and zf:GetDescendants() or {}) do
			if d:IsA("Attachment") and d:HasTag(TP.TabletPlaceTag)
				and d:GetAttribute(TP.TabletPlaceKeyAttribute) == sp.key then
				return d
			end
		end
	end
	return nil
end

-- A tablet place with no tablet for `seats` (seatPlaces' sp): its Attachment on the first Seat, at the seats' centre on
-- the floor under them (the highest Kit.Lifts floor at or below their mean height), turned as its sitters face on the
-- mean (where they face each other and that mean is nothing, as the first Seat faces). Nothing reads where it stands:
-- it marks the group.
local function seatlessPlace(sp, seats)
	local sum, look = Vector3.zero, Vector3.zero
	for _, seat in seats do
		sum += seat.Position
		look += Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
	end
	local mid = sum / #seats
	local z = -math.huge
	for _, f in Kit.Lifts.Floors do
		if Kit.Y0 + f.z <= mid.Y and f.z > z then
			z = f.z
		end
	end
	if z == -math.huge then
		z = mid.Y - Kit.Y0
	end
	local at = Vector3.new(mid.X, Kit.Y0 + z, mid.Z)
	if look.Magnitude < 1e-6 then
		local first = seats[1].CFrame.LookVector
		look = Vector3.new(first.X, 0, first.Z)
	end
	return Kit.tabletPlace(seats[1], CFrame.lookAt(at, at + look.Unit), sp.place, sp.key, sp.name, false)
end

-- After zone `zone` ("<System>.<Zone>") is built into the Building `root`: every tablet place of seatPlaces with a
-- source in that zone names its seats again, every Seat of its sources built so far, in its seat Folder
-- (Kit.tabletSeat, each called by the Seat's parent); so the seats are right whichever of its zones is built or rebuilt
-- last. A place with a tablet whose own zone is not built yet waits for it; one with none is built again on its seats.
function Build.placeSeats(root, zone)
	for _, sp in seatPlaces() do
		local mine = false
		for _, s in sp.sources do
			mine = mine or s.zone == zone
		end
		if not mine then
			continue
		end
		local seats = {}
		for _, s in sp.sources do
			for _, d in (sourceSeats(root, s)) do
				table.insert(seats, d)
			end
		end
		local place = placeOf(root, sp)
		if not sp.tablet then
			if place then
				place:Destroy()
			end
			place = #seats > 0 and seatlessPlace(sp, seats) or nil
		end
		local list = place and place:FindFirstChild(Kit.Grills.SeatList)
		if list then
			list:ClearAllChildren()
			for _, d in seats do
				Kit.tabletSeat(list, d, d.Parent.Name)
			end
		end
	end
end

-- ---------------------------------------------------------------- props
local Props = Build.Props
local PropZones = { Main = {}, EastWing = {}, Portal = {}, Lower = {} } -- PropZones[system][zone](folder)

local SOBAN_SETTING = BuildNames.GrillTables.SobanSetting -- the soban's setting chunk's name (PropZones.Lower.Rooms)

-- The name of the setting chunk of the grill table centred on {tx, ty}.
local function settingName(t)
	return "TableSetting_" .. t[1] .. "_" .. t[2]
end

-- The lower floor's table numbers (brief 22 item 33; L2) by setting chunk name, running on from the terrace's (which
-- run on from the main floor's, PropZones.Portal.Terrace). Number order from the plan: HWA's open floor south to
-- north, then the private rooms along their fronts from the south-west, the west rooms' places south to north (the
-- platform room's soban in its place) and the north rooms' west to east. Every lower setting with a number plate
-- (Props.spreadSetting's) is numbered; the communal trench's sections have none.
local function lowerNumbers()
	local function sorted(list, k)
		table.sort(list, function(p, q)
			return p[k] < q[k]
		end)
		return list
	end
	local west = Tables.westRooms()
	local s = Plan.WEST_SOBAN
	table.insert(west, { (s[1] + s[3]) / 2, (s[2] + s[4]) / 2, name = SOBAN_SETTING })
	local out, n = {}, Build.Dining.placeCount() + #Tables.terrace()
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
local function settings(f, tables, rot, zFloor, seats, opts, numbers)
	for _, t in tables do
		local name = settingName(t)
		local m, flush = Kit.chunk(name)
		Props.tableSetting(m, Furniture.tableGeometry(t[1], t[2], zFloor or Plan.Z_MAIN, { rot = rot, seats = seats }), opts)
		if numbers then
			Build.Dining.numberPlate(m, assert(numbers[name], "settings: no table number for " .. name))
		end
		flush(f)
	end
end

-- Main-floor dining west of the portal and the east wing: every grill place's setting with its table number, the
-- stations' tableware (Build.Dining.props).
function PropZones.Main.Dining(f)
	Build.Dining.props(f, false)
end

function PropZones.EastWing.Dining(f)
	Build.Dining.props(f, true)
end

-- Terrace: the settings of every terrace grill, the slice's (in Portal) included, as the main
-- floor's (Build.Dining.SETTING), each with its number plate, numbered on from the main floor's
-- indoor grill places.
function PropZones.Portal.Terrace(f)
	local Dining = Build.Dining :: any
	local n = Dining.placeCount()
	for _, t in Tables.terrace() do
		local m, flush = Kit.chunk(settingName(t))
		Props.tableSetting(m, Furniture.tableGeometry(t[1], t[2], Plan.Z_MAIN, { rot = true }), Dining.SETTING)
		n += 1
		Dining.numberPlate(m, n)
		flush(f)
	end
	-- the drinks cart's (Build.Service.cartLayout): in each fridge, on its base and its shelf, CART_FRIDGE_ROWS rows of
	-- bottles along it, soju glass in the north one and white makgeolli in the south; on the guest side's south end a
	-- tray of CART_GLASSES upturned tumblers; between the stools a napkin box and a utensil box along the counter; none
	-- on the tablet place's footprint (Props.offTablet)
	local L = Build.Service.cartLayout()
	local m, flush = Kit.chunk("CartBottles")
	for _, fr in L.fridges do
		local inside = Fitout.vitrineLayout(fr.rect, fr.back, Plan.Z_MAIN, L.zUnder, L.fridgeOpts)
		local q = inside.rect
		local n = D.CART_FRIDGE_ROWS
		local levels = { inside.zFloor }
		for _, z in inside.shelves do
			table.insert(levels, z)
		end
		local count = math.max(1, math.floor((q[3] - q[1]) / D.CASE_BOTTLE_PITCH))
		for _, z in levels do
			for k = 1, n do
				-- row k of n across the fridge's depth (plan y), along its width (plan x)
				local yA = q[2] + (k - 1) * (q[4] - q[2]) / n
				for _, p in Props.row({ q[1], yA, q[3], yA + (q[4] - q[2]) / n }, count) do
					Props.bottle(m, p[1], p[2], z, fr.soju and F.BarSoju or P.Ceramic)
				end
			end
		end
	end
	flush(f)
	m, flush = Kit.chunk("CartWare")
	local at = Build.Service.cartTabletAt(L)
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
	Build.HallGear.build(f)
	Build.Hall.props(f)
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
	local Service = Build.Service
	local K = kitchenLayout()
	local zTop = K.zTop
	local foods = { P.Beef, P.Pork, P.Greens, P.Kimchi }
	local function food(i)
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
	for _, level in { { "Floor", case.floor, case.zFloor }, { "Shelf", case.shelf, case.zShelf } } do
		m, flush = Kit.chunk("Butcher" .. level[1])
		local trays, tyaw = Props.row(level[2], D.BUTCHER_TRAYS)
		for i, c in trays do
			local zt = Props.tray(m, c[1], c[2], level[3], D.BUTCHER_TRAY_L, D.BUTCHER_TRAY_D, tyaw)
			local sx, sy = D.BUTCHER_TRAY_L, D.BUTCHER_TRAY_D
			if tyaw ~= 0 then
				sx, sy = sy, sx
			end
			for j, cc in Props.row(Props.rect(c[1], c[2], sx, sy), D.CUTS_PER_TRAY) do
				Props.cut(m, cc[1], cc[2], zt, tyaw + Props.alternate(j) * D.CUT_YAW,
					Props.alternate(i) < 0 and P.Beef or P.Pork)
			end
		end
		flush(f)
	end
end

-- ---------------------------------------------------------------- lower-floor props
-- Bottles along every level of bar b's back-bar (Fitout.backBarLayout), its two kinds in turn.
local function backBarBottles(f, name, b)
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
local function glassPair(m, x, y, z, h)
	for _, s in { -1, 1 } do
		Props.tumbler(m, x + s * h / 2, y, z)
	end
end

-- A bar's under-bar props (Fitout.underBarLayout; ECLIPSE's service bar, the glass bar): SPEED_BOTTLES bottles
-- (detail.railBottles in turn) standing in each station's stretch of the speed rail; per station: on a mat a shaker
-- and two jiggers (in the under-bar's steel); in a garnish tray GARNISH_CELLS fills (kimchi red, greens, onion white
-- and pork pink in turn); on the washer's rack RACK_GLASSES tumblers.
local function underBarProps(f, b)
	local d = b.detail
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
				Props.block(m, "Garnish", alongX and a or cx, alongX and cy or a, zWork + D.GN_H - D.FOOD_H,
					alongX and w or dpt, alongX and dpt or w, D.FOOD_H + D.FOOD_H, 0, fills[(j - 1) % #fills + 1])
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
local function settingOf(m, key, build)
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
			cx = (c[1] + c[3]) / 2, cy = (c[2] + c[4]) / 2, along = { 1, 0 }, depth = c[4] - c[2], zTop = z, places = {},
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
local function hwaTeaLight(m, x, y, z)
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
		local function on(r, a)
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
local function caseLevels(L)
	local out = { L.zFloor }
	for _, z in L.shelves do
		table.insert(out, z)
	end
	return out
end

-- Centres along the long axis of a case's inside L, about `pitch` apart: {x, y} each.
local function caseRow(L, pitch)
	local q = L.rect
	return (Props.row(q, math.max(1, math.floor(math.max(q[3] - q[1], q[4] - q[2]) / pitch))))
end

-- A small onggi jar (ONGGI_SMALL of a big one) in the Onggi glaze, standing on z.
local function smallOnggi(m, x, y, z)
	return Props.onggi(m, x, y, z, D.ONGGI_R * D.ONGGI_SMALL, D.ONGGI_H * D.ONGGI_SMALL, F.Onggi)
end

-- A kimchi jar: a small onggi's size in kimchi with a matte black lid, opaque.
local function kimchiJar(m, x, y, z)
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
	local kinds = { smallOnggi, Props.bowlStack, function(mm, x, y, z)
		return Props.decanter(mm, x, y, z, F.BarBrown)
	end }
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
			Props.block(m, "HangingCut", x, y, zh - D.AGING_CUT_H, D.AGING_CUT_W, D.AGING_CUT_D, D.AGING_CUT_H,
				alongX and 0 or 90, k % 2 == 1 and P.Beef or P.Pork)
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
		local function at(a)
			if s.axis == "x" then
				return a, across
			end
			return across, a
		end
		local function fit(b0, b1, w)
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
				Props.book(m, x, y, zs[4], D.BOOK_H - (n - 1) % D.BOOK_SIZES * D.BOOK_DROP, yaw,
					F.Books[(n - 1) % #F.Books + 1])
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
				Props.book(m, a, y, lv.z, D.BOOK_H - (n - 1) % D.BOOK_SIZES * D.BOOK_DROP, FACING.N,
					F.Books[(n - 1) % #F.Books + 1])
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
	Build.Dining.numberPlate(m, assert(numbers[SOBAN_SETTING], "PropZones.Lower.Rooms: no table number for the soban"))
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
local function clubBackBarProps(f, b)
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
				local z = Props.block(m, "GlassRack", c[1], c[2], level.z, D.PANEL_W / 2, depth, D.RACK_T, yaw, F.ClubPiping)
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
				Props.champagne(m, mid[1] + (yaw == 0 and a or 0), mid[2] + (yaw == 0 and 0 or a), level.z + D.FOOT_H,
					P.SojuGlass, F.ClubTrim)
			end
		else
			for j, c in Props.row(level.rect, D.BACK_BAR_BOTTLES) do
				local glass = bottles[(j - 1) % #bottles + 1]
				local shapes = { Props.bottle, Props.spirit, Props.champagne }
				shapes[(i + j) % #shapes + 1](m, c[1], c[2], level.z, glass, F.ClubTrim)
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
		tray = F.ClubFurniture, rim = F.ClubTrim, bucket = F.ClubSteel, ice = F.ClubIce, glass = P.SojuGlass,
		foil = F.ClubTrim, tip = F.ClubLens, flute = P.Glass,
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
			Props.block(m, "ReaderScreen", x, cy + D.READER_D / 2 / 2, zr, D.READER_W - D.SEAM_W, D.READER_D / 2 / 2,
				D.FOOT_H, 0, F.ClubLens)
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
local function salonHang(m, face, a0, a1, z0, z1, canvases)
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
			Props.frame(m, face.axis, b0, b1, face.c, face.out, band[1], band[2],
				{ frame = F.UmbraGold, canvas = canvases[(k - 1) % #canvases + 1] })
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
	Props.gramophone(m, (console[1] + console[3]) / 2, (console[2] + console[4]) / 2, zL + D.SIDEBOARD_H, FACING.W + 90,
		{ body = P.Walnut, trim = F.UmbraGold, record = F.UmbraFrame })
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
				Props.book(m, x, Props.alternate(li) < 0 and lv.b0 + o or lv.b1 - o, lv.z,
					D.BOOK_H - ((j - 1) % D.BOOK_SIZES) * D.BOOK_DROP, 90, F.Books[(k - 1) % #F.Books + 1])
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
		local k = 0
		for li, z in L.levels do
			for j = 1, D.BOOKS do
				local o = (j - 1) * D.BOOK_W + D.BOOK_W / 2
				local a = Props.alternate(li) < 0 and a0 + o or a1 - o
				local h = D.BOOK_H - ((j - 1) % D.BOOK_SIZES) * D.BOOK_DROP
				k += 1
				local finish = F.Books[(k - 1) % #F.Books + 1]
				if bc.hint and li == hintShelf(L) and j == 1 then
					-- the lever: built on its own, then named and moved in with the others
					local one = Instance.new("Model")
					Props.book(one, alongX and a or across, alongX and across or a, z, h, yaw, finish)
					local lever = one:FindFirstChildWhichIsA("BasePart")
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
		local leaf = f.Parent:FindFirstChild(bc.name)
		if leaf then
			local carry = Instance.new("ObjectValue")
			carry.Name = BuildNames.Doors.Carry
			carry.Value = books
			carry.Parent = leaf
		end
		flushBooks(f)
	end
end

-- Props folders in build order, each {system, zone}: built into a Props folder inside the
-- zone's folder.
Build.PROPS = {
	{ "Main", "Dining" }, { "EastWing", "Dining" }, { "Main", "Kitchen" }, { "Main", "Hall" }, { "Portal", "Terrace" },
	{ "Lower", "Bar" }, { "Lower", "Communal" }, { "Lower", "BarLounge" }, { "Lower", "Rooms" }, { "Lower", "HwaOpen" },
	{ "Lower", "Nook" }, { "Lower", "HwaExtras" }, { "Lower", "HwaDecor" }, { "Lower", "Eclipse" }, { "Lower", "Umbra" },
}

function Build.props(root, system, name)
	local build = PropZones[system] and PropZones[system][name]
	if not build then
		error("Build.props: no props for zone " .. system .. "/" .. name)
	end
	local f = Kit.folder(Kit.folder(Kit.folder(root, system), name), "Props")
	build(f)
	return f
end

-- The shared client motion script (Build.Ambient; README section 13) into root, once: a clone with every Kit.Motion
-- value as its attribute, enabled (RunContext Client, so it runs on each client and never on the server). It moves
-- the pieces under root that the constructors tagged. Returns the script.
function Build.motion(root)
	local old = root:FindFirstChild(BuildNames.Templates.Ambient)
	if old then
		old:Destroy()
	end
	local motion = script[BuildNames.Templates.Ambient]:Clone()
	for k, val in Kit.Motion do
		motion:SetAttribute(k, val)
	end
	motion.Enabled = true
	motion.Parent = root
	return motion
end

-- The grills' sizzle (README section 14, DECISIONS 5d-11), built once the zones are: every model under root that
-- carries its grill's top as SizzleAt (a grill table's, Furniture.seatResponse; a communal trench section's,
-- communalGrills). Per floor (Main above the lower ceiling, else Lower) a chunk Sizzle_<floor> in root's Sound folder
-- holds one player per Kit.Sound.Sizzle loop and, at each grill, a hidden carrier with an emitter and a fader (no
-- smoke), wired from the loop whose nearest grill already dealt is farthest away (grills in plan order), so that
-- neighbours play different loops; the model's ObjectValue Sizzle names its fader, which a grill table's seating
-- response and the food client set. Run again after rebuilding a zone with grills: it replaces the chunks and the
-- references.
function Build.sizzle(root)
	local Z = Kit.Sound.Sizzle
	local sound = Kit.folder(root, BuildNames.Sound.Folder)
	local split = Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y
	local floors = { Main = {}, Lower = {} }
	for _, d in root:GetDescendants() do
		local at = d:IsA("Model") and d:GetAttribute(BuildNames.GrillTables.SizzleAt)
		if at then
			table.insert(at.Y > split and floors.Main or floors.Lower, { model = d, at = at })
		end
	end
	for floor, grills in floors do
		local old = sound:FindFirstChild("Sizzle_" .. floor)
		if old then
			old:Destroy()
		end
		table.sort(grills, function(a, b)
			return a.at.X < b.at.X or (a.at.X == b.at.X and a.at.Z < b.at.Z)
		end)
		local m, flush = Kit.chunk("Sizzle_" .. floor)
		local loops = {}
		for i, key in Z.loops do
			loops[i] = Kit.Audio.player(m, key, true, true)
		end
		local dealt = {}
		for i, g in grills do
			-- the loop whose nearest grill already dealt is farthest away; on a tie, the next in turn
			local best, bestGap = nil, -1
			for k = 0, #loops - 1 do
				local loop = (i - 1 + k) % #loops + 1
				local gap = math.huge
				for j = 1, i - 1 do
					if dealt[j] == loop then
						gap = math.min(gap, (grills[j].at - g.at).Magnitude)
					end
				end
				if gap > bestGap then
					best, bestGap = loop, gap
				end
			end
			dealt[i] = best
			local c = Instance.new("Part")
			c.Name = "Sizzle_" .. i
			c.Size = Vector3.one * D.CARRIER_T
			c.CFrame = CFrame.new(g.at)
			Kit.finish(c, P.Invisible, { decor = true })
			c.AudioCanCollide = false
			c.Parent = m
			local e = Kit.Audio.emitter(c, Z)
			local fader = Instance.new("AudioFader")
			fader.Name = "Fader"
			fader.Volume = Z.rest
			fader.Parent = c
			Kit.Audio.wire(c, loops[best], fader)
			Kit.Audio.wire(c, fader, e)
			local ref = g.model:FindFirstChild(BuildNames.GrillTables.Sizzle) or Instance.new("ObjectValue")
			ref.Name = BuildNames.GrillTables.Sizzle
			ref.Value = fader
			ref.Parent = g.model
		end
		flush(sound)
	end
end

-- The Build's last step (Build/OnFrame.luau): sets the finished Building under root on its building frame
-- (Kit.Building), carrying the stamped attributes that hold a place. It does nothing at the identity frame. A build
-- made system by system (Build.system, Build.zone, Build.sizzle, Build.props, Build.motion) ends with it too.
function Build.onFrame(root)
	Build.OnFrame.set(root, Kit.Building, Kit.Y0)
end

function Build.building(root)
	for _, name in Build.SYSTEMS do
		Build.system(root, name)
	end
	for _, z in Build.ZONES do
		Build.zone(root, z[1], z[2])
	end
	Build.sizzle(root)
	for _, z in Build.PROPS do
		Build.props(root, z[1], z[2])
	end
	Build.motion(root)
	Build.onFrame(root)
	return root
end

return Build
