-- Dalbit builder: places everything from Plan (layout) and Kit (finishes, details,
-- helpers) through the parametric constructors in the child modules.
-- Build.slice(root) builds the vertical slice under root. Build.building(root) builds the
-- whole shell on both floors plus the slice's interior, one system folder per entry in
-- Build.SYSTEMS (Build.system(root, name) builds one of them), then the fit-out, one zone
-- folder inside its system's folder per entry in Build.ZONES (Build.zone(root, system, name)
-- builds one zone without rebuilding its system), then the props, one Props folder inside its
-- zone's folder per entry in Build.PROPS (Build.props(root, system, name) builds one).
-- Mirror of studio/build/Build.luau in the project folder; the child modules are
-- mirrored in studio/build/Build/.
local Kit = require(script.Parent.Kit)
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
	Build.Facade.portalEnd(portalFolder, "SouthEnd", Plan.INT_X, S.x1, S.y0, 1, zSlab, Plan.Z_MAIN, Plan.Z_SOFFIT)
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
local PLATE, G = Plan.PLATE, Plan.GLASS_IN

local function rect(r)
	return { r[1], r[2], r[3], r[4] }
end

-- Swing doors are built parked open, turned this many plan degrees about the hinge from closed
-- (a half turn, flat against the wall).
local DOOR_SWING = 180
-- the ECLIPSE flush door's leaf: Systems.Lower builds it, Systems.Sound finds it for ClubMuffle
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

-- the slice's two: the south row at SOUTH_TABLE_Y[1] (Systems.Main)
function Tables.slice()
	local out = {}
	for _, tx in Plan.SOUTH_TABLE_X do
		table.insert(out, { tx, Plan.SOUTH_TABLE_Y[1] })
	end
	return out
end

-- the main floor's other chair tables: the south rows past the slice's, core-side, north rows
function Tables.dining()
	local out = {}
	for _, ty in Plan.SOUTH_TABLE_Y do
		if ty ~= Plan.SOUTH_TABLE_Y[1] then
			for _, tx in Plan.SOUTH_TABLE_X do
				table.insert(out, { tx, ty })
			end
		end
	end
	for _, tx in Plan.CORE_SIDE_TABLE_X do
		table.insert(out, { tx, Plan.CORE_SIDE_TABLE_Y })
	end
	for _, tx in Plan.NORTH_TABLE_X do
		for _, ty in Plan.NORTH_TABLE_Y do
			table.insert(out, { tx, ty })
		end
	end
	return out
end

-- the north banquette's
function Tables.banquette()
	local out = {}
	for _, tx in Plan.BANQUETTE_TABLE_X do
		table.insert(out, { tx, Plan.BANQUETTE_TABLE_Y })
	end
	return out
end

-- the east wing's, along its axis
function Tables.wing()
	local out = {}
	for _, ty in Plan.WING_TABLE_Y do
		table.insert(out, { Plan.WING_TABLE_X, ty })
	end
	return out
end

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

-- Every grill with the seating response, by floor (Main, Lower), each {x, y, zFloor, zTop}: its plan centre, its
-- floor and its top. The tables above, and the west platform's soban (Zones.Lower.Rooms) on the lower floor. The
-- sizzle (Systems.Sound) reads them; each grill's sizzle is named Kit.Sound.sizzleName(x, y, zFloor).
function Tables.grills()
	local function add(out, lists, zFloor)
		for _, list in lists do
			for _, t in list do
				table.insert(out, { t[1], t[2], zFloor, Furniture.tableGeometry(t[1], t[2], zFloor, {}).zTop })
			end
		end
		return out
	end
	local main = add({}, { Tables.slice(), Tables.dining(), Tables.banquette(), Tables.wing(), Tables.terrace() }, Plan.Z_MAIN)
	local lower = add({}, { Tables.northRooms(), Tables.westRooms(), Tables.hwaOpen() }, Plan.Z_LOWER)
	local soban = Build.Fitout.sobanGeometry(Plan.WEST_SOBAN, Plan.Z_LOWER + Plan.WEST_PLATFORM_RISE)
	table.insert(lower, { soban.cx, soban.cy, Plan.Z_LOWER, soban.zTop })
	return { Main = main, Lower = lower }
end

-- The slice's kept interior, built by the same calls as Build.slice so its parts match; here
-- every table has the seating response (a script, outside the snapshot).
local function sliceTables(folder)
	for _, t in Tables.slice() do
		Furniture.grillTable(folder, "GrillTable_" .. t[1] .. "_" .. t[2], t[1], t[2], Plan.Z_MAIN, {
			cover = "hood", zRaft = Plan.Z_RAFT, seatResponse = true,
		})
	end
end

local Systems = {}

function Systems.Structure(f)
	local r = D.RECESS
	local inner = { r, r, PLATE - r, PLATE - r }
	local edges = {
		{ name = "EdgeSouth", axis = "x", c = 0, a0 = 0, a1 = PLATE, outward = -1 },
		{ name = "EdgeNorth", axis = "x", c = PLATE, a0 = 0, a1 = PLATE, outward = 1 },
		{ name = "EdgeWest", axis = "y", c = 0, a0 = r, a1 = PLATE - r, outward = -1 },
		{ name = "EdgeEast", axis = "y", c = PLATE, a0 = r, a1 = PLATE - r, outward = 1 },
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
	for _, b in Surfaces.minus({ 0, 0, PLATE, PLATE }, holes) do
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
	local names = { "A", "B", "C" }
	for _, c in Plan.COLS do
		local label = names[table.find(Plan.RING, c[1])] .. table.find(Plan.RING, c[2])
		Build.Structure.megaColumn(f, "MegaColumn_" .. label, c[1], c[2], Plan.Z_LOWER, Plan.Z_SOFFIT)
	end
	Build.Structure.cruciform(f, "CentreColumn_B2", Plan.CROSS[1], Plan.CROSS[2], Plan.CROSS_ARM, Plan.CROSS_SPAN,
		Plan.Z_LOWER, Plan.Z_SOFFIT)
end

function Systems.Core(f)
	local z0, z1 = Plan.Z_LOWER - D.FINISH_T, Plan.Z_LOWER_CEIL + D.FINISH_T
	local sl, fl = Plan.SVC_DOOR_LOWER, Plan.FIRE_DOOR_LOWER
	Build.Core.floor(f, "CoreLower", Plan.Z_LOWER, z0, z1, Walls.bands(Plan.Z_LOWER, Plan.Z_LOWER_CEIL, z0, z1), {
		south = { Plan.CORE_DOOR },
		service = { face = "north", sl[1], sl[2] },
		fire = { face = "north", fl[1], fl[2] },
	}, D.LOWER_LOBBY_SEED)
	local m0 = Plan.Z_MAIN - D.FINISH_T
	local sm, fm = Plan.SVC_DOOR_MAIN, Plan.FIRE_DOOR_MAIN
	Build.Core.floor(f, "CoreMain", Plan.Z_MAIN, m0, Plan.Z_SOFFIT, Walls.bands(Plan.Z_MAIN, Plan.Z_SOFFIT, m0,
		Plan.Z_SOFFIT), {
		south = { Plan.CORE_DOOR },
		service = { face = "west", sm[1], sm[2] },
		fire = { face = "lobby", fm[1], fm[2] },
	}, D.LOBBY_SEED)
end

function Systems.Stair(f)
	Build.Stair.stair(f, "MonolithicStair")
end

-- Both floors' facade on all four sides: main-floor bays with fins over both floors, the
-- lower floor's glass in front of its solid walls (house Glass) and along UMBRA and ECLIPSE, which
-- are open to it (Plan.TINTED_GLASS, in TintedGlass), fins under the open portal.
function Systems.Envelope(f)
	local w = PLATE - G
	local x0, x1 = Plan.INT_X, Plan.PORTAL_X1
	local zM, zS, zL, zC = Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_LOWER_CEIL
	local main = {
		{ "South", "x", G, -1, G, x0, { cornerA0 = true } },
		{ "North", "x", w, 1, G, x0, { cornerA0 = true } },
		{ "West", "y", G, -1, G, w, {} },
		{ "WingSouth", "x", G, -1, x1, w, { cornerA1 = true } },
		{ "WingNorth", "x", w, 1, x1, w, { cornerA1 = true } },
		{ "East", "y", w, 1, G, w, {} },
	}
	for _, l in main do
		Facade.facadeBays(f, "Glass" .. l[1], "Fins" .. l[1],
			{ axis = l[2], c = l[3], outward = l[4], a0 = l[5], a1 = l[6], origin = G }, zM, zS, zL, zS, l[7])
	end
	local lower = {
		{ "LowerSouth", "x", G, -1, G, x0, { noFins = true, cornerA0 = true } },
		{ "LowerSouthPortal", "x", G, -1, x0, x1, {} },
		{ "LowerSouthWing", "x", G, -1, x1, w, { noFins = true, cornerA1 = true } },
		{ "LowerNorth", "x", w, 1, G, x0, { noFins = true, cornerA0 = true } },
		{ "LowerNorthPortal", "x", w, 1, x0, x1, {} },
		{ "LowerNorthWing", "x", w, 1, x1, w, { noFins = true, cornerA1 = true } },
		{ "LowerWest", "y", G, -1, G, w, { noFins = true } },
		{ "LowerEast", "y", w, 1, G, w, { noFins = true } },
	}
	for _, l in lower do
		l[7].tints = {}
		for _, t in tintedLines() do
			if t.axis == l[2] and t.c == l[3] then
				table.insert(l[7].tints, { t.a0, t.a1, F.TintedGlass })
			end
		end
		Facade.facadeBays(f, "Glass" .. l[1], "Fins" .. l[1],
			{ axis = l[2], c = l[3], outward = l[4], a0 = l[5], a1 = l[6], origin = G }, zL, zC, zL, zC, l[7])
	end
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
	sliceTables(Kit.folder(f, "Furniture"))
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
-- response.
local function terraceGrill(f, gy)
	Furniture.grillTable(f, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy, Plan.Z_MAIN,
		{ rot = true, cover = "vent", seatResponse = true })
end

-- Cabana at (CABANA_X, cy), its posts down to the slab, drapes on its west and east sides
-- hanging to the lawn.
local function cabana(f, cy)
	Furniture.cabana(f, "Cabana_" .. Plan.CABANA_X .. "_" .. cy, Plan.CABANA_X, cy, Plan.Z_MAIN - D.FINISH_T,
		Plan.Z_MAIN, Plan.Z_MAIN + Plan.LAWN_RISE, { "W", "E" })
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
	Facade.portalEnd(f, "SouthEnd", x0, x1, 0, 1, zSlab, Plan.Z_MAIN, Plan.Z_SOFFIT)
	Facade.portalEnd(f, "NorthEnd", x0, x1, PLATE, -1, zSlab, Plan.Z_MAIN, Plan.Z_SOFFIT)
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
	-- the rim rail stands on the step just inside the rim
	local sd = D.SHOE_D / 2
	local cxm, cym = (dn[1] + dn[3]) / 2, (dn[2] + dn[4]) / 2
	for _, s in Plan.PIT_RAILS do
		local ax, ay, bx, by = s[1], s[2], s[3], s[4]
		if ax == bx then
			local x = ax + (ax < cxm and sd or -sd)
			Facade.balustrade(pit, "RimRail", x, ay, x, by, zStep, zL + Plan.BALUSTRADE_H)
		else
			local y = ay + (ay < cym and sd or -sd)
			Facade.balustrade(pit, "RimRail", ax, y, bx, y, zStep, zL + Plan.BALUSTRADE_H)
		end
	end
	-- the pit's floor, steps and rim rail: structure, locked
	Kit.structural(pit)
	flushPit(f)
	-- VIP ledge, one riser up, railed outside its north, west and east edges but for the gap
	local vip, flushVip = Kit.chunk("VipLedge")
	local v = Plan.VIP_LEDGE
	local zVip, zRail = vipLevels()
	Kit.box(vip, "Ledge", v[1], v[2], z0, v[3], v[4], zVip, F.EclipseFloor)
	for _, r in Plan.VIP_RAILS do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		if r[3] - r[1] < r[4] - r[2] then
			Facade.balustrade(vip, "Rail", cx, r[2], cx, r[4], zL, zRail)
		else
			Facade.balustrade(vip, "Rail", r[1], cy, r[3], cy, zL, zRail)
		end
	end
	-- a raised floor and its guards: structure, locked (the rail strips are their own chunk, unlocked)
	Kit.structural(vip)
	flushVip(f)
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
	-- glass bar: glass on three sides to the ceiling, double glass door with both leaves parked
	-- inside beside the opening
	local bg, bt = Plan.BAR_GLASS, Plan.BAR_GLASS_T
	local bar = Kit.folder(f, "GlassBar")
	Facade.glassLine(bar, "GlassNorth", { axis = "x", c = bg[4] - bt / 2, a0 = bg[1], a1 = bg[3], lo = "W", hi = "E" },
		z0, zC, zL, { Plan.BAR_DOOR },
		{ endA0 = true, endA1 = true, mullions = { origin = bg[1], pitch = Plan.BAR_MULLION }, panelSide = -1,
			stackHi = true })
	for _, side in { { "GlassWest", bg[1] + bt / 2 }, { "GlassEast", bg[3] - bt / 2 } } do
		Facade.glassLine(bar, side[1], { axis = "y", c = side[2], a0 = bg[2], a1 = bg[4] - bt, lo = "S", hi = "N" },
			z0, zC, zL, {}, { mullions = { origin = bg[2], pitch = Plan.BAR_MULLION }, panelSide = -1 })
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

function Systems.Spawn(f)
	local m, flush = Kit.chunk("Spawn")
	local s = Plan.LOBBY_SPAWN
	local spawn = Kit.boxAt(m, "LobbySpawn", s[1], s[2], Plan.Z_MAIN - D.FINISH_T / 2, D.SPAWN, D.SPAWN, D.FINISH_T,
		Plan.LOBBY_SPAWN_YAW, P.Invisible, { className = "SpawnLocation", decor = true })
	spawn.Duration = 0
	flush(f)
end

-- Sound (README section 14, Kit.Sound): per zone a hidden carrier SOUND_Z above its floor at each of
-- its plan points, with an AudioEmitter rolling off by the zone's mode between its near and far, and
-- one AudioPlayer per sound wired to every emitter of its zone, so they play in step: looping, or a
-- one-shot the server plays (ServerScriptService.DalbitSound). After a player, an AudioFilter where
-- its asset has a lowpass, and an AudioFader for a faded sound, which the server sets. A voiced zone
-- has carriers instead of plan points, each with its own players, which the server moves. A
-- muffled zone's sounds run player -> AudioFader -> AudioFilter -> emitters, and its ClubMuffle sets
-- the fader and filter on each client by where the listener is and whether a door into ECLIPSE on its
-- side is open (the flush door here; UMBRA's zone adds its bookcase); a second path takes the set's
-- bass alone, player -> BassFader -> BassFilter, to carriers at HWA's and UMBRA's points, and
-- ClubMuffle sets that fader too. Then the sizzle: per floor one player per Kit.Sound.Sizzle loop and,
-- at each grill's top (Tables.grills), a carrier named Kit.Sound.sizzleName with an emitter and a
-- fader, wired from the loop whose nearest table already dealt is farthest away, so that neighbours
-- play different loops; the table's seating response sets that fader.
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
		Hwa = on(Plan.LOUNGE_GROUPS, zL),
		-- the DJ, the dance floor's corners, the VIP ledge, the service bar and the SW corner's wall speaker
		Eclipse = {
			centre(Plan.DJ_PLATFORM, zL), { Plan.DANCE[1], Plan.DANCE[2], zL }, { Plan.DANCE[3], Plan.DANCE[2], zL },
			{ Plan.DANCE[1], Plan.DANCE[4], zL }, { Plan.DANCE[3], Plan.DANCE[4], zL }, centre(Plan.VIP_LEDGE, zL),
			centre(Plan.SERVICE_BAR, zL), { Plan.CLUB_SW_SOUND[1], Plan.CLUB_SW_SOUND[2], zL },
		},
		Umbra = on(Plan.UMBRA_CHANDELIERS, zL),
		Fire = { centre(Plan.UMBRA_FIREPLACE, zL) },
		Record = { centre(Plan.UMBRA_GRAMOPHONE, zL) },
		Kitchen = { centre(Plan.KITCHEN, zM) },
		-- the voices wait at the plate's centre on the lower floor until the server moves one
		Scrape = { { half, half, zL } },
	}
	points.Lift = points.Lobby
	-- rain where the glass is: the main floor's dining rafts (along its north and south glass, and the wing's) and
	-- the portal; on the lower floor, the private rooms' tables along its north and west glass
	points.Rain = join(points.Dining, points.Portal)
	points.RainLower = on(join(Tables.northRooms(), Tables.westRooms()), zL)
	local function wire(parent, from, to)
		local w = Instance.new("Wire")
		w.SourceInstance = from
		w.TargetInstance = to
		w.Parent = parent
	end
	local t = D.CARRIER_T / 2
	-- a hidden carrier named `name` at plan (p[1], p[2]) and world height of plan z, with an emitter rolling off by
	-- roll's mode, near and far
	local function carrier(m, name, p, z, roll)
		local c = Kit.box(m, name, p[1] - t, p[2] - t, z - t, p[1] + t, p[2] + t, z + t, P.Invisible, { decor = true })
		c.AudioCanCollide = false
		local e = Instance.new("AudioEmitter")
		e.DistanceAttenuationMode = roll.mode
		e.DistanceAttenuationBounds = NumberRange.new(roll.near, roll.far)
		e.Parent = c
		return c, e
	end
	local function newPlayer(parent, key, oneShot)
		local a = S.Assets[key]
		local player = Instance.new("AudioPlayer")
		player.Name = key
		player.Asset = "rbxassetid://" .. a.id
		player.Volume = a.volume
		player.Looping = not oneShot
		player.AutoPlay = not oneShot
		player.Parent = parent
		return player
	end
	-- key's player in `parent` with its filter and fader (see above) in `parent`; returns the player and the chain's
	-- last instance
	local function chain(parent, key, zone)
		local player = newPlayer(parent, key, zone.oneShot)
		local out = player
		local cut = S.Assets[key].lowpass
		if cut then
			local filter = Instance.new("AudioFilter")
			filter.Name = key .. "Filter"
			filter.FilterType = S.lowpassFilter
			filter.Frequency = cut
			filter.Parent = parent
			wire(parent, out, filter)
			out = filter
		end
		local level = zone.faded and zone.faded[key]
		if level then
			local fader = Instance.new("AudioFader")
			fader.Name = key .. "Fader"
			fader.Volume = level
			fader.Parent = parent
			wire(parent, out, fader)
			out = fader
		end
		return player, out
	end
	for name, zone in S.Zones do
		local m, flush = Kit.chunk("Sound_" .. name)
		if zone.voices then
			local p = points[name][1]
			for i = 1, zone.voices do
				local c, e = carrier(m, "Voice_" .. i, p, p[3] + D.SOUND_Z, zone)
				for _, key in zone.sounds do
					local _, out = chain(c, key, zone)
					wire(c, out, e)
				end
			end
			flush(f)
			continue
		end
		local emitters = {}
		for i, p in points[name] do
			local _, e = carrier(m, "Emitter_" .. i, p, p[3] + D.SOUND_Z, zone)
			table.insert(emitters, e)
		end
		for _, key in zone.sounds do
			local player, out = chain(m, key, zone)
			if zone.muffle then
				local M = S.Muffle
				local fader = Instance.new("AudioFader")
				fader.Name = key .. "Fader"
				fader.Parent = m
				local filter = Instance.new("AudioFilter")
				filter.Name = key .. "Filter"
				filter.FilterType = M.filter
				filter.Frequency = M.Inside.frequency
				filter.Parent = m
				wire(m, player, fader)
				wire(m, fader, filter)
				out = filter
				-- the bass path: off the same player, to HWA's and UMBRA's points
				local bassFader = Instance.new("AudioFader")
				bassFader.Name = key .. "BassFader"
				bassFader.Volume = M.Inside.bass
				bassFader.Parent = m
				local bassFilter = Instance.new("AudioFilter")
				bassFilter.Name = key .. "BassFilter"
				bassFilter.FilterType = M.Bass.filter
				bassFilter.Frequency = M.Bass.frequency
				bassFilter.Parent = m
				wire(m, player, bassFader)
				wire(m, bassFader, bassFilter)
				for i, p in join(points.Hwa, points.Umbra) do
					local _, e = carrier(m, "Bass_" .. i, p, p[3] + D.SOUND_Z, M.Bass)
					wire(m, bassFilter, e)
				end
				local muffle = script.ClubMuffle:Clone()
				local inMin, inMax = Kit.clubBox()
				muffle:SetAttribute("InsideMin", inMin)
				muffle:SetAttribute("InsideMax", inMax)
				for _, state in { "Inside", "Open", "Closed", "Above" } do
					muffle:SetAttribute(state .. "Frequency", M[state].frequency)
					muffle:SetAttribute(state .. "Volume", M[state].volume)
					muffle:SetAttribute(state .. "Bass", M[state].bass)
				end
				muffle:SetAttribute("Interval", M.interval)
				for k, v in {
					Door = f.Parent.Lower:FindFirstChild(FLUSH_LEAF, true), Fader = fader, Filter = filter, BassFader = bassFader,
				} do
					local ref = Instance.new("ObjectValue")
					ref.Name = k
					ref.Value = v
					ref.Parent = muffle
				end
				-- the flush door opens onto HWA, the lower floor west of the club's wall
				local roomMin, roomMax = Kit.lowerRoom(0, 0, Plan.INT_X, PLATE)
				muffle.Door:SetAttribute("RoomMin", roomMin)
				muffle.Door:SetAttribute("RoomMax", roomMax)
				muffle.Enabled = true
				muffle.Parent = m
			end
			for _, e in emitters do
				wire(m, out, e)
			end
		end
		flush(f)
	end
	local Z = S.Sizzle
	for floor, grills in Tables.grills() do
		local m, flush = Kit.chunk("Sizzle_" .. floor)
		local loops = {}
		for i, key in Z.loops do
			loops[i] = newPlayer(m, key, false)
		end
		local dealt = {}
		for i, g in grills do
			-- the loop whose nearest table already dealt is farthest away; on a tie, the next in turn
			local best, bestGap = nil, -1
			for k = 0, #loops - 1 do
				local loop = (i - 1 + k) % #loops + 1
				local gap = math.huge
				for j = 1, i - 1 do
					if dealt[j] == loop then
						gap = math.min(gap, math.sqrt((grills[j][1] - g[1]) ^ 2 + (grills[j][2] - g[2]) ^ 2))
					end
				end
				if gap > bestGap then
					best, bestGap = loop, gap
				end
			end
			dealt[i] = best
			local c, e = carrier(m, Kit.Sound.sizzleName(g[1], g[2], g[3]), g, g[4], Z)
			local fader = Instance.new("AudioFader")
			fader.Name = "Fader"
			fader.Volume = Z.rest
			fader.Parent = c
			wire(c, loops[best], fader)
			wire(c, fader, e)
		end
		flush(f)
	end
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
local Club = Build.Club
local Zones = { Main = {}, EastWing = {}, Portal = {}, Lower = {} } -- Zones[system][zone](folder)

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
-- stone cubes, standing tables.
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
end

-- Lounge: two groups of facing low sofas across an oak table with a lamp, and the bare tree
-- on its plinth between them.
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
			Fitout.sofa(sofa, { sx[1], ty - h, sx[2], ty + h }, backs[i], zM, zM + Plan.SEAT_Z, zM + Plan.LOUNGE_SOFA_H)
			sofa.Parent = m
		end
		local th = Plan.LOUNGE_TABLE_HALF
		local zTable = zM + Plan.LOUNGE_TABLE_H
		Fitout.loungeTable(m, { tx[1], ty - th, tx[2], ty + th }, zM, zTable)
		Fitout.lamp(m, (tx[1] + tx[2]) / 2, ty + th - D.LAMP_INSET, zTable)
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

-- Main-floor grill table at (tx, ty), its hood hanging from the raft, with the seating
-- response; sides as Furniture.grillTable takes them (default both chairs).
local function diningTable(f, tx, ty, sides)
	Furniture.grillTable(f, "GrillTable_" .. tx .. "_" .. ty, tx, ty, Plan.Z_MAIN, {
		cover = "hood", zRaft = Plan.Z_RAFT, seatResponse = true, sides = sides,
	})
end

-- Main-floor dining: the core-side and north rafts, every indoor table but the slice's two
-- (Systems.Main), and the north banquette. A banquette table has chairs on its south side;
-- on its north side the banquette's Seats, built into the table's model so its seating
-- response sees them, and the banquette's cushion runs between them.
function Zones.Main.Dining(f)
	local zM = Plan.Z_MAIN
	zoneRaft(f, "CoreSide", Plan.CORE_RAFT)
	for i, r in Plan.NORTH_RAFTS do
		zoneRaft(f, "North" .. i, r)
	end
	for _, t in Tables.dining() do
		diningTable(f, t[1], t[2])
	end
	-- the banquette's glass side stands inside the facade mullions
	local b = Plan.BANQUETTE
	local bench = { b[1], b[2], b[3], b[4] - D.MULLION_D / 2 }
	local zSeat = zM + Plan.SEAT_Z
	local spans = {}
	local function benchSeat(m, label, x, _, yaw)
		table.insert(spans, Fitout.banquetteSeat(m, "BenchSeat_" .. label, bench, "N", x, zSeat, yaw))
	end
	for _, t in Tables.banquette() do
		diningTable(f, t[1], t[2], { benchSeat, true })
	end
	local m, flush = Kit.chunk("Banquette")
	Fitout.banquette(m, bench, "N", zM, zSeat, zM + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T, spans)
	flush(f)
end

-- East wing dining: the wing raft round C1-C3 and the tables along the wing's axis.
function Zones.EastWing.Dining(f)
	zoneRaft(f, "Wing", Plan.WING_RAFT)
	for _, t in Tables.wing() do
		diningTable(f, t[1], t[2])
	end
end

-- The open kitchen's layout: zTop, zWall (work tops, counter wall); xWall (the east wall's
-- inside face); clip(r) (a footprint stopped at that face and at the parked door leaf); pass;
-- line (the west counter), with cx, cy its centre and a0..a1 the run of its units, each
-- {name, b0, b1, plate} (the appliance's span along the line and its plate); isl, ix, iy, sink,
-- tap (the island, its centre, the sink cut and the tap block); butcher, butcherFront, zCase
-- (the display case, the side it faces and its body's top); shelves, each {rect, z0, z1},
-- from the lowest; back (the upstand between the west facade and the kitchen, standing inside
-- the mullions).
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
	-- the appliances centred along the west counter, LINE_UNIT each
	local names = { "Griddle", "Range", "Griddle" }
	local u = D.LINE_UNIT
	K.cx, K.cy = (line[1] + line[3]) / 2, (line[2] + line[4]) / 2
	K.a0, K.a1 = K.cy - #names * u / 2, K.cy + #names * u / 2
	K.units = {}
	for i, name in names do
		local b0 = K.a0 + (i - 1) * u
		table.insert(K.units, { name = name, b0 = b0, b1 = b0 + u, plate = Fitout.plate(line, "E", b0, b0 + u) })
	end
	-- the sink centred in the island's top, the tap block on the basin's east edge
	local isl = Plan.KITCHEN_ISLAND
	local ix, iy = (isl[1] + isl[3]) / 2, (isl[2] + isl[4]) / 2
	K.isl, K.ix, K.iy = isl, ix, iy
	K.sink = { ix - D.SINK_W / 2, iy - D.SINK_L / 2, ix + D.SINK_W / 2, iy + D.SINK_L / 2 }
	K.tap = { K.sink[3], iy - D.TAP / 2, K.sink[3] + D.TAP, iy + D.TAP / 2 }
	K.butcher, K.butcherFront, K.zCase = rect(Plan.BUTCHER), "S", zM + D.BUTCHER_BODY_H
	-- two wall shelves on the east wall's inside face, from the kitchen's south end to the door
	K.shelves = {}
	for i = 1, 2 do
		local z = zM + Plan.AVATAR_H + D.WALL_SHELF_CLEAR + (i - 1) * D.WALL_SHELF_STEP
		table.insert(K.shelves, { rect = { xWall - D.WALL_SHELF_D, k[2], xWall, d[1] }, z0 = z, z1 = z + D.WALL_SHELF_T })
	end
	local b = Plan.KITCHEN_BACK
	K.back = { b[1] + D.MULLION_D / 2, b[2], b[3], b[4] }
	return K
end

-- Open kitchen (F4): the kitchen raft; stainless counters on their plan footprints with work
-- tops at COUNTER_Z: the west counter as the cooking line (griddles and a range set in its
-- top, knob rails and doors under them, fridge doors either side) under a trough hood hung
-- from the raft, the island with its sink and doors on its west and east faces, the pass open
-- to north dining above its top; the glass butcher case facing the hall between the
-- KITCHEN_COUNTER_H counter-wall pieces; a stainless upstand filling the strip between the west
-- facade and the kitchen up to KITCHEN_COUNTER_H, one part so its faces are flat (it closes
-- the strip behind the lounge sofas); two wall shelves above head height on the east
-- wall's inside face, south of its door. Where footprints overlap, the counter wall and the
-- pass keep the corners and the west counter runs between them; nothing passes the east
-- wall's inside face, and a counter that meets the wall where its door leaf is parked
-- (Systems.Main) stops at the leaf. The layout comes from kitchenLayout, shared with the
-- kitchen's props.
function Zones.Main.Kitchen(f)
	local zM = Plan.Z_MAIN
	local K = kitchenLayout()
	local zTop, zWall = K.zTop, K.zWall
	local zKick, zUnder = zM + D.KICK_H, zTop - D.TOP_T
	local line, cx, cy, a0, a1 = K.line, K.cx, K.cy, K.a0, K.a1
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
	for _, bay in { { line[2], a0 }, { a1, line[4] } } do
		Fitout.doors(m, "FridgeDoor", line, "E", bay[1], bay[2], zKick, zUnder - D.SEAM_W, P.Stainless)
	end
	flush(f)
	-- the trough hood over the appliances, its hangers under the raft's west fascia where the
	-- hood's centreline lies west of the raft
	m, flush = Kit.chunk("TroughHood")
	local hx = math.max(cx, Plan.KITCHEN_RAFT[1] + D.FASCIA_T / 2)
	Fitout.troughHood(m, cx, cy, zTop + D.TROUGH_CLEAR, hx, Plan.Z_RAFT)
	flush(f)
	-- island: the sink centred in its top with the tap block on the basin's east edge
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
	-- pass: panel seams on its dining face
	m, flush = Kit.chunk("Pass")
	Fitout.counter(m, "Pass", K.pass, zM, zTop, P.Stainless, { kick = { S = true, N = true }, seams = { N = true } })
	flush(f)
	-- butcher display facing the hall, between the counter-wall pieces
	m, flush = Kit.chunk("ButcherDisplay")
	Fitout.displayCase(m, K.butcher, K.butcherFront, zM, K.zCase, zWall)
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
end

-- Terrace: every terrace grill but the slice's (Systems.Portal).
function Zones.Portal.Terrace(f)
	for i, t in Tables.terrace() do
		if i > 1 then
			terraceGrill(f, t[2])
		end
	end
end

-- Lawn: every cabana but the slice's (Systems.Portal).
function Zones.Portal.Lawn(f)
	for _, cy in Plan.CABANA_Y do
		if cy ~= Plan.CABANA_Y[1] then
			cabana(f, cy)
		end
	end
end

-- Garden (F8, F10): in each planter bay a board-formed concrete trough with low grass and one
-- multi-stem angular tree (Bark stems, Foliage tips, its own seed per bay; segments that
-- start below head height collide, the rest are decor); at each open end a row of oak loungers
-- and a long dark-stone bench, their backs toward the portal's middle, facing out.
function Zones.Portal.Garden(f)
	local zM = Plan.Z_MAIN
	local zRim = zM + Plan.PLANTER_H
	local zGrass = zRim - D.PLANTER_GRASS_DROP
	for i, r in Plan.PLANTER_BAYS do
		local m, flush = Kit.chunk("Planter_" .. r[2])
		Fitout.trough(m, rect(r), zM, zRim, zGrass, P.Concrete, P.Lawn)
		Fitout.tree(m, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, zGrass, {
			height = D.PLANTER_TREE_H, trunk = D.PLANTER_TREE_TRUNK, stems = D.PLANTER_TREE_STEMS,
			levels = D.PLANTER_TREE_LEVELS, lean = D.PLANTER_TREE_LEAN, kink = D.PLANTER_TREE_KINK,
			branch = D.PLANTER_TREE_BRANCH, branchLen = D.PLANTER_TREE_BRANCH_LEN, taper = D.PLANTER_TREE_TAPER,
			seed = D.PLANTER_TREE_SEED + i, finish = P.Bark, collideBelow = zM + Plan.AVATAR_H,
			foliage = { finish = P.Foliage, size = D.FOLIAGE },
		})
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
	for _, row in Plan.LOUNGER_ROWS do
		local back, yaw = facing(row)
		for _, x in Plan.LOUNGER_X do
			local m, flush = Kit.chunk("Lounger_" .. x .. "_" .. row[1])
			Fitout.lounger(m, { x - h, row[1], x + h, row[2] }, back, zM, zM + D.LOUNGER_Z + D.CUSHION_T, zM + D.LOUNGER_BACK_H, yaw)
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
	field = F.HwaTop, border = F.HwaTop, inlay = F.HwaTrim, well = P.Stainless, cabinet = P.Hood, trim = F.HwaTrim,
}
local HWA_SOBAN = { field = F.LowerSeat, border = F.LowerSeat, inlay = F.HwaTrim, well = P.Stainless, frame = F.LowerSeat }
local HWA_CUSHION = { seat = F.HwaSeat, piping = F.HwaPiping, tassel = F.HwaTrim }

-- Square rect of half-side h centred on plan (x, y).
local function square(x, y, h)
	return { x - h, y - h, x + h, y + h }
end

-- ECLIPSE's furniture finishes (phase 5c1): stools; table, ledge and bar tops (A7: a polished field, a
-- black border, a brass inlay); ledges; upholstered seating.
local CLUB_STOOL = { seat = F.ClubSeat, piping = F.ClubPiping, frame = F.ClubFurniture, trim = F.ClubTrim }
local CLUB_TOP = { field = F.ClubTop, border = F.ClubFurniture, inlay = F.ClubTrim }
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
local function lowerBars()
	return {
		Bar = {
			counter = rect(Plan.BAR_COUNTER), front = "N", finish = P.Walnut, edge = "brass", rail = P.Brass,
			stools = Plan.BAR_STOOLS, seat = F.LowerSeat, post = P.Hood,
			back = rect(Plan.BACK_BAR), wall = "S", backFinish = P.Walnut, glow = P.Glow, glowLight = "BackBar",
			bottles = { F.BarSoju, F.BarBrown },
		},
		Service = {
			counter = rect(Plan.SERVICE_BAR), front = "E", finish = F.ClubFurniture, edge = "led",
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
			},
			stoolKind = "bar", stoolFinishes = CLUB_STOOL,
			backOpts = { underGlow = P.LedWhite },
		},
		Umbra = {
			counter = rect(Plan.UMBRA_BAR), front = "S", finish = P.BlackStone, edge = "brass", line = F.UmbraGold,
			rail = F.UmbraGold, stools = Plan.UMBRA_STOOLS, seat = F.UmbraSeat, post = F.UmbraFrame,
			back = rect(Plan.UMBRA_BACK), wall = "N", backFinish = F.UmbraFrame, shelf = P.Walnut, glow = P.Glow,
			glowLight = "BackBar",
			bottles = { P.SojuGlass, P.BrownGlass },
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

-- Bar b (lowerBars): the counter up to COUNTER_Z on a kick all round, its edge line and the foot
-- rail along its front at FOOTREST_Z; the bar stools facing it, their seats' tops at BAR_SEAT_Z;
-- the back-bar against its wall, cabinet to COUNTER_Z, panel to DOOR_H.
local function lowerBar(f, name, b)
	local zTop = zL + Plan.COUNTER_Z
	local m, flush = Kit.chunk(name .. "Counter")
	local d = b.detail
	if d then
		local staff = OPPOSITE[b.front]
		local zWork = Fitout.barCounter(m, "Counter", b.counter, b.front, zL, zTop, d.counter,
			{ underBar = true, ledLight = "Led" })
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
	flush(f)
	m, flush = Kit.chunk(name .. "Stools")
	for i, c in barStools(b) do
		if b.stoolKind then
			Furniture.stool(m, "Stool_" .. i, c[1], c[2], FACING[OPPOSITE[b.front]], zL, zL + Plan.BAR_SEAT_Z, b.stoolKind,
				b.stoolFinishes)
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
-- the centreline, TRENCH_INSET in from each end), and its two rows of stools, each {side, stools}
-- with the stools' centres COMMUNAL_STOOL_SET out from that long side.
local function communal()
	local c = rect(Plan.COMMUNAL)
	local mid, w = (c[2] + c[4]) / 2, Plan.TRENCH_W / 2
	local C = {
		counter = c,
		zTop = zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T,
		trench = { c[1] + Plan.TRENCH_INSET, mid - w, c[3] - Plan.TRENCH_INSET, mid + w },
		rows = {},
	}
	for _, row in { { "S", c[2] - Plan.COMMUNAL_STOOL_SET }, { "N", c[4] + Plan.COMMUNAL_STOOL_SET } } do
		local stools = {}
		for _, x in Plan.COMMUNAL_STOOLS do
			table.insert(stools, { x, row[2] })
		end
		table.insert(C.rows, { side = row[1], stools = stools })
	end
	return C
end

-- A bar-lounge group's four seats round its table centred on g, each {x, y, back}: LOUNGE_SEAT_OFF
-- out on each side, its back on the side away from the table.
local function loungeSeats(g)
	local o = Plan.LOUNGE_SEAT_OFF
	return { { g[1], g[2] + o, "N" }, { g[1], g[2] - o, "S" }, { g[1] + o, g[2], "E" }, { g[1] - o, g[2], "W" } }
end

-- A U booth's square rect with its south-west corner at plan (x0, y0); the lower floor's booths
-- open north, their back arm on the south side.
local function booth(x0, y0)
	return { x0, y0, x0 + Plan.BOOTH, y0 + Plan.BOOTH }
end
-- ECLIPSE's VIP booths (A11): black frames, ClubLeather cushions with welts, tufted back pads, brass-inlaid
-- cap rails, lit toe recesses, the A7 table on a turned pedestal
local CLUB_BOOTH = {
	frame = F.ClubFurniture, back = F.ClubFurniture, cushion = F.ClubSeat, table = F.ClubFurniture,
	pad = F.ClubSeat, tuft = F.ClubPiping, rail = { finish = F.ClubFurniture, inlay = F.ClubTrim },
	plinth = { line = F.ClubLine, light = "Led" }, welt = F.ClubPiping, top = CLUB_TOP, trim = F.ClubTrim,
}
-- UMBRA's booths stand on the tinted glass: low lacquered backs with gold top lines, teal cushions,
-- round dark-stone tables with gold rims
local UMBRA_BOOTH = {
	frame = F.UmbraFrame, back = F.UmbraFrame, cushion = F.UmbraSeat, table = P.BlackStone, rim = F.UmbraGold,
	cap = F.UmbraGold,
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
-- footprint (UMBRA_DOOR_LEAF, SPEAK_DOOR_LEAF); club marks the one into ECLIPSE.
local function bookcases()
	local iw, py = Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y
	local ud, sd = Plan.UMBRA_DOOR, Plan.SPEAK_DOOR
	return {
		{
			name = "Bookcase_Hwa", r = { Plan.INT_X + D.LEAF_T, ud[1], iw, ud[2] }, face = "W", width = ud[2] - ud[1],
			hinge = { iw, ud[2] },
		},
		{
			name = "Bookcase_Eclipse", r = { sd[1], py, sd[2], py + Plan.PARTITION_T - D.LEAF_T }, face = "N",
			width = sd[2] - sd[1], hinge = { sd[2], py }, club = true,
		},
	}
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

-- Every UMBRA table's centre and top {x, y, z, r}: the clusters', the banquettes' (small round
-- tables at LOUNGE_TABLE_H) and the booths' (round, BOOTH_TABLE_HALF, at table height).
local function umbraTables()
	local out = {}
	local zLow = zL + Plan.LOUNGE_TABLE_H
	for _, c in Plan.UMBRA_CLUSTERS do
		table.insert(out, { c[1], c[2], zLow, Plan.CLUB_TABLE_HALF })
	end
	for _, b in banquettes() do
		for _, t in b.tables do
			table.insert(out, { t.tableAt[1], t.tableAt[2], zLow, Plan.CLUB_TABLE_HALF })
		end
	end
	for _, x0 in Plan.UMBRA_BOOTH_X do
		local t = Fitout.boothTable(inMullions(booth(x0, Plan.UMBRA_BOOTH_Y)), "S")
		table.insert(out, { t[1], t[2], zL + Plan.TABLE_TOP_Z + Plan.TABLE_TOP_T, Plan.BOOTH_TABLE_HALF })
	end
	return out
end

-- UMBRA's two wall faces (its south and east sides are tinted glass): each {axis, c (the face), out
-- (into UMBRA), a0, a1, pilasters (whether it carries them), covers}; covers stand against the face,
-- each {b0, b1}: the door openings and parked bookcase leaves, the back-bar and a banquette run on a
-- wall. The bar-lounge wall carries no pilasters: the 12-wide spine runs along it.
local function umbraWalls()
	local iw, py = Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y
	local sd, sl, ub = Plan.SPEAK_DOOR, Plan.SPEAK_DOOR_LEAF, Plan.UMBRA_BACK
	local ud, ul = Plan.UMBRA_DOOR, Plan.UMBRA_DOOR_LEAF
	local partition = { { sd[1], sd[2] }, { sl[1], sl[3] }, { ub[1], ub[3] } }
	for _, b in banquettes() do
		if not b.glass and b.back == "N" then
			table.insert(partition, { b.r[1], b.r[3] })
		end
	end
	return {
		{ axis = "y", c = iw, out = 1, a0 = MULLION_IN, a1 = py, pilasters = false, covers = { { ud[1], ud[2] }, { ul[2], ul[4] } } },
		{ axis = "x", c = py, out = -1, a0 = iw, a1 = PLATE - MULLION_IN, pilasters = true, covers = partition },
	}
end

-- An UMBRA club armchair (n = 1) or two-seat sofa (n = 2) centred on plan (x, y), turned by plan yaw
-- `yaw` from facing north: 2 x CLUB_CHAIR_HALF deep and n times that wide; a Lacquer base; TealVelvet
-- arms as wide as the lounge sofas' (SOFA_ARM_W, up to SOFA_ARM_H; a chair's seat between them is
-- 2 x CLUB_CHAIR_HALF less both arms), a back as thick as theirs (SOFA_BACK_T) up to CLUB_BACK_H,
-- and a deep cushion CUSHION_T thick with its top at SEAT_Z: n Seats CLUB_SEAT_D deep against the
-- back, a plain cushion in front. Built about the origin and placed (Fitout.place).
local function clubSeat(parent, name, x, y, yaw, n)
	local m = Instance.new("Model")
	m.Name = name
	local h = Plan.CLUB_CHAIR_HALF
	Fitout.seatBlock(m, { -n * h, -h, n * h, h }, "S", zL, zL + Plan.SEAT_Z, zL + D.CLUB_BACK_H, {
		frame = F.UmbraFrame, back = F.UmbraSeat, seat = F.UmbraSeat, seatT = D.CUSHION_T, seats = n,
		backT = D.SOFA_BACK_T, seatD = D.CLUB_SEAT_D, arms = { w = D.SOFA_ARM_W, z = zL + D.SOFA_ARM_H },
	})
	Fitout.place(m, x, y, yaw)
	m.Parent = parent
	return m
end

-- A small round UMBRA table (CLUB_TABLE_HALF) centred on plan (x, y): BlackStone, its top at
-- LOUNGE_TABLE_H, the height of the bar lounge's low tables, whose seats share SEAT_Z with UMBRA's club
-- chairs; a gold rim.
local function clubTable(m, x, y)
	Fitout.roundTable(m, x, y, Plan.CLUB_TABLE_HALF, zL, zL + Plan.LOUNGE_TABLE_H, D.LOUNGE_TOP_T, P.BlackStone,
		F.UmbraGold)
end

-- Glass bar (F13): the walnut counter with its brass line and foot rail, seven stools, the walnut
-- back-bar with its glow strips.
function Zones.Lower.Bar(f)
	lowerBar(f, "Bar", lowerBars().Bar)
end

-- Communal grill (F19): the dark-stone counter at table height, built round its ember trench (no
-- CSG); the trench with its grate, brass rim and downdraft slots, nothing overhead; a row of low
-- walnut block stools along each long side, facing it.
function Zones.Lower.Communal(f)
	local C = communal()
	local m, flush = Kit.chunk("CommunalCounter")
	Fitout.block(m, "Counter", C.counter, zL, C.zTop, P.BlackStone,
		{ kick = ALL_SIDES, holes = { Fitout.trenchHole(C.trench) } })
	Fitout.emberTrench(m, C.trench, zL + D.KICK_H, C.zTop, P.BlackStone)
	flush(f)
	for _, row in C.rows do
		m, flush = Kit.chunk("Stools_" .. row.side)
		for i, s in row.stools do
			Furniture.stool(m, "Stool_" .. i, s[1], s[2], FACING[OPPOSITE[row.side]], zL, zL + Plan.SEAT_Z, "block",
				{ seat = F.LowerSeat })
		end
		flush(f)
	end
end

-- Bar lounge: per group a square dark-stone low table with a brass lamp LAMP_INSET in from its
-- north-east corner, and four walnut seat blocks facing it, each with its back on the side away from
-- the table.
function Zones.Lower.BarLounge(f)
	for _, g in Plan.LOUNGE_GROUPS do
		local m, flush = Kit.chunk("LoungeGroup_" .. g[1] .. "_" .. g[2])
		Fitout.loungeTable(m, square(g[1], g[2], Plan.LOUNGE_LOW_HALF), zL, zL + Plan.LOUNGE_TABLE_H, P.BlackStone)
		local c = Plan.LOUNGE_LOW_HALF - D.LAMP_INSET
		Fitout.lamp(m, g[1] + c, g[2] + c, zL + Plan.LOUNGE_TABLE_H)
		for _, s in loungeSeats(g) do
			local seat = Instance.new("Model")
			seat.Name = "SeatBlock_" .. s[3]
			Fitout.seatBlock(seat, square(s[1], s[2], Plan.LOUNGE_SEAT_HALF), s[3], zL, zL + Plan.SEAT_Z,
				zL + Plan.LOUNGE_SOFA_H, { frame = F.LowerSeat })
			seat.Parent = m
		end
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

-- Private rooms (F20, E3, A16, A17): in every room but the restroom room (left empty, its front open) the grill
-- tables (hwaGrillTable); the screens in each front (Fitout.screenFrontGaps with kumiko, north room 4 with its
-- second gap), up to DOOR_H under the shell's head panel; a sideboard on each back wall (ROOM_SIDEBOARDS), a
-- byeongpung behind each west-room table and the soban (BYEONGPUNG), a coat rack by each walk-in gap
-- (ROOM_COAT_RACKS). West room 2's floor seating: the raised platform (structure, locked, its own chunk first),
-- then the soban with its grill, its 4 floor cushions facing it, its detailed hood on a rod from the ceiling hung as
-- over a table (from the soban's own floor, Fitout.sobanGeometry) and the seating response, all in one model.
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
		local gaps = { Plan.NORTH_SCREEN_DOORS[i] }
		for k, e in Plan.NORTH_ROOM_EXTRA_TABLES do
			if e[1] + 1 == i then
				table.insert(gaps, Plan.NORTH_EXTRA_SCREEN_DOORS[k])
			end
		end
		table.sort(gaps, function(a, b)
			return a[1] < b[1]
		end)
		Fitout.screenFrontGaps(m, "x", r[1] + ri, r[2] - ri, gaps, Plan.NORTH_ROOM_Y + rw / 2, 1, r[1] + rw, r[2] - rw, zL,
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
	m, flush = Kit.chunk("Soban")
	local g = Fitout.soban(m, Plan.WEST_SOBAN, zP, HWA_SOBAN, { grill = true })
	for _, c in Plan.WEST_PLATFORM_CUSHIONS do
		Fitout.floorCushion(m, c[1], c[2], c[1] > g.cx and FACING.W or FACING.E, zP, HWA_CUSHION)
	end
	Furniture.hood(m, g.cx, g.cy, g.hoodR, g.zU - Plan.TABLE_TOP_Z, Plan.Z_LOWER_CEIL, true)
	Furniture.seatResponse(m, Kit.Sound.sizzleName(g.cx, g.cy, zL))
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
end

-- HWA lower's open floor (phase 5c2): the two 4-seat grill tables (HWA_OPEN_TABLES), long axis east-west, as the
-- private rooms' (hwaGrillTable).
function Zones.Lower.HwaOpen(f)
	for _, t in Tables.hwaOpen() do
		hwaGrillTable(f, t, false)
	end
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
-- the console's LED face, the lasers on the DJ stacks fanned toward the pit centre (built dark), the north
-- glass's LED lines, and the ClubRig motion script (driven by the club's set, so Systems.Sound comes first;
-- breathing the halo's glow with the set's swell and the corona's with the halo's; firing the lasers on bursts;
-- sweeping the VIP ledge with the heads marked Vip; reaching the door's leak through the ObjectValue Door).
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
	flush(f)
	m, flush = Kit.chunk("Haze")
	for i, q in Plan.CLUB_HAZE do
		Club.hazeMachine("Haze_" .. i, q[1], q[2], zP, Club.toward(q[1], q[2], pitX, pitY), true).Parent = m
	end
	flush(f)
	-- the rig, streamed to a client whole (StreamingEnabled is on), so its script starts with every piece
	local rig, flushRig = Kit.chunk("Rig")
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	rig:SetAttribute("Cue", "Music")
	flushRig(f)
	local rings = {
		{ oval = Plan.HALO_OUTER, heads = Plan.HALO_OUTER_HEADS, strobes = Plan.HALO_OUTER_STROBES,
			cables = Plan.HALO_OUTER_CABLES, pars = Plan.WASH_PARS },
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
	m, flush = Kit.chunk("Lasers")
	for i, q in Plan.CLUB_LASERS do
		Club.laser("Laser_" .. i, q[1], q[2], zP + Plan.SPEAKER_H, Club.toward(q[1], q[2], pitX, pitY), clubBox,
			D.LASER_MIN_Z, zC).Parent = m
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
	-- can light (vipReach), written on the head as VipLo and VipHi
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
		local lo, hi = vipReach(head.Pan.Tilt:GetAttribute("Pivot").Position, vipMin, vipMax,
			Kit.Light.ClubHead.Range * D.HEAD_VIP_REACH)
		head:SetAttribute("VipLo", lo)
		head:SetAttribute("VipHi", hi)
	end
	for k, val in {
		PanSpeed = D.HEAD_PAN_SPEED, TiltSpeed = D.HEAD_TILT_SPEED,
		SpeedMin = D.HEAD_SPEED_MIN, TiltMax = D.HEAD_TILT_MAX, ScanPeriod = D.HEAD_SCAN_PERIOD,
		ScanRatio = D.HEAD_SCAN_RATIO, SpreadMin = D.HEAD_SPREAD_MIN, VipPeriod = D.HEAD_VIP_PERIOD,
		HeadMin = D.HEAD_MIN, HeadFlash = D.HEAD_FLASH, HeadBrightness = Kit.Light.ClubHead.Brightness,
		White = Kit.LightColorLed, LensWhite = F.ClubLens[2],
		WashA = Kit.LightColorUv, WashB = Kit.LightColorBlue, LensA = F.ClubUv[2], LensB = F.ClubBlue[2],
		WashAngle = D.WASH_ANGLE, WashRange = D.WASH_RANGE, WashLevel = D.WASH_LEVEL, WashLens = D.WASH_LENS,
		BurstAngle = Kit.Light.ClubHead.Angle, CoreTurn = D.WASH_CORE_TURN, CoreSharp = D.WASH_CORE_SHARP,
		PhraseMin = D.WASH_PHRASE_MIN * D.WASH_BAR, PhraseMax = D.WASH_PHRASE_MAX * D.WASH_BAR,
		WashFade = D.WASH_FADE_BARS * D.WASH_BAR, BeamT = D.BEAM_T, BeamGlowT = D.BEAM_GLOW_T,
		BeamGlowW = D.BEAM_GLOW_W, BeamClear = D.BEAM_HEAD_CLEAR, LensR = D.HEAD_LENS_R,
		HazeBrightness = D.HAZE_WASH_BRIGHTNESS, BeamCoreW = D.BEAM_CORE_W, HazeBurst = D.HAZE_WASH_BURST,
		BeamSoft = D.HEAD_BEAM_SOFT, BeamSwell = D.HEAD_BEAM_SWELL, BeamEase = D.HEAD_BEAM_EASE,
		ParBrightness = Kit.Light.ClubPar.Brightness, BeamCapLength = D.BEAM_CAP_LEN, BeamFadeSteps = D.BEAM_FADE_STEPS,
		FlashMaxRate = D.FLASH_MAX_RATE, FlashOn = D.FLASH_ON, StrobeBrightness = Kit.Light.ClubStrobe.Brightness,
		LevelSmooth = D.LEVEL_SMOOTH, PeakFall = D.CLUB_PEAK_FALL, Quiet = D.CLUB_QUIET, DropFast = D.DROP_FAST,
		DropSlow = D.DROP_SLOW, DropRatio = D.DROP_RATIO, DropTime = D.DROP_TIME, DropCooldown = D.DROP_COOLDOWN,
		Dim = D.LED_DIM, LedMode = D.LED_MODE, LedWave = D.LED_WAVE, LedBrightness = Kit.Light.ClubLedWall.Brightness,
		LaserFan = D.LASER_FAN, LaserTilt = D.LASER_TILT, LaserTiltPeriod = D.LASER_TILT_PERIOD, LaserRise = D.LASER_RISE,
		LaserMax = D.LASER_MAX_REACH, LaserMinY = Kit.world(0, 0, D.LASER_MIN_Z).Y, LaserSweep = D.LASER_SWEEP,
		LaserPeriod = D.LASER_PERIOD, GlassChase = D.GLASS_LINE_CHASE, MotionSmooth = D.MOTION_SMOOTH,
		LedSmooth = D.LED_SMOOTH, HeadEase = D.HEAD_EASE, ClockResync = D.CLOCK_RESYNC, LedBase = D.LED_BASE,
		LedKnee = D.LED_KNEE, LedPeak = D.LED_PEAK, HeadRange = Kit.Light.ClubHead.Range,
		LeakBrightness = Kit.Light.ClubDoorLeak.Brightness, PitMin = pitMin, PitMax = pitMax,
		GlowMin = D.HALO_GLOW_MIN, LevelLo = D.HALO_LEVEL_LO, LevelHi = D.HALO_LEVEL_HI,
		SwellTau = D.HALO_SWELL_TAU, CoronaGlow = D.CORONA_GLOW, CoronaBrightness = Kit.Light.Corona.Brightness,
		LaserFade = D.LASER_FADE, LaserT = D.LASER_T, BurstRatio = D.CLUB_BURST_RATIO, BurstSwell = D.CLUB_BURST_SWELL,
		BurstHold = D.CLUB_BURST_HOLD, BurstCool = D.CLUB_BURST_COOL,
	} do
		motion:SetAttribute(k, val)
	end
	for k, val in { Music = f.Parent.Parent.Sound["Sound_" .. CLUB_SOUND[1]][CLUB_SOUND[2]], Door = leak } do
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
	local w = D.GLOW_W / 2
	local m, flush = Kit.chunk("DjPlatform")
	local zP, console, zConsole = clubConsole()
	local p = inMullions(Plan.DJ_PLATFORM)
	-- the plinth is a raised floor: structure, locked; the console, stacks and monitors stay editable
	Kit.structural(Kit.box(m, "Plinth", p[1], p[2], zL, p[3], p[4], zP, F.ClubFurniture))
	Fitout.block(m, "Console", console, zP, zConsole, F.ClubFurniture, { kick = ALL_SIDES, led = "W" })
	for i, q in Plan.DJ_CLUB_SPEAKERS do
		Club.speakerStack("Speaker_" .. i, inMullions(q), zP, zP + Plan.SPEAKER_H, "W").Parent = m
	end
	-- a booth monitor at each end of the console on the DJ's side, turned toward the DJ's spot
	local djx, djy = (console[3] + p[3]) / 2, (console[2] + console[4]) / 2
	for i, y in { console[2] + D.MONITOR_W / 2, console[4] - D.MONITOR_W / 2 } do
		local x = console[3] + D.MONITOR_D / 2
		Club.monitor("Monitor_" .. i, x, y, zP, Club.toward(x, y, djx, djy)).Parent = m
	end
	flush(f)
	local zVip, zRail = vipLevels()
	for _, x0 in Plan.VIP_BOOTH_X do
		m, flush = Kit.chunk("VipBooth_" .. x0)
		Fitout.booth(m, booth(x0, Plan.VIP_BOOTH_Y), "S", zVip, CLUB_BOOTH)
		flush(f)
	end
	m, flush = Kit.chunk("VipRailStrips")
	for _, r in Plan.VIP_RAILS do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		local z1 = zRail + D.DIFFUSER_T
		local q = r[3] - r[1] < r[4] - r[2] and { cx - w, r[2], cx + w, r[4] } or { r[1], cy - w, r[3], cy + w }
		local strip = Kit.box(m, "RailStrip", q[1], q[2], zRail, q[3], q[4], z1, P.LedWhite, { decor = true })
		Kit.light(strip, "RailStrip")
	end
	flush(f)
	lowerBar(f, "ServiceBar", lowerBars().Service)
	clubFurniture(f)
	clubRig(f)
end

-- UMBRA (F17, U1-U9): dense, teal and gold. The lacquered bulkhead round the room with its gold
-- reveal, the coffer beams (Plan.UMBRA_COFFERS, centre lines, UMBRA_COFFER_W wide) and the chandeliers
-- (Plan.UMBRA_CHANDELIERS); the clusters (Plan.UMBRA_CLUSTERS): a small round table and its turned
-- club chairs and sofa, an inlaid rug turned with the cluster under each one with a chandelier; the
-- banquette runs with their small tables and club chairs, a low lacquered back with a gold top line
-- on the tinted glass, an upholstered back with a backlit panel over each table's bay on a wall;
-- the booths on the glass, with low lacquered backs, gold top lines and round tables; the bar, gold
-- edge and foot rail, teal stools, the lacquered back-bar with walnut shelves; the potted trees
-- (Plan.UMBRA_PLANTS) in the glazed south corners; pilasters and sconces on the walls; the two bookcase doors, each its own Model
-- built parked open with the DoorSwing script.
function Zones.Lower.Umbra(f)
	local zC = Plan.Z_LOWER_CEIL
	local iw = Plan.INT_X + Plan.INT_WALL
	local room = { iw, MULLION_IN, PLATE - MULLION_IN, Plan.PARTITION_Y }
	local zSoffit = zC - D.UMBRA_SOFFIT_DROP
	-- ceiling: bulkhead, coffer beams, chandeliers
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
	-- the bulkhead and coffers are ceiling architecture: structure, locked
	Kit.structural(m)
	flush(f)
	for i, c in Plan.UMBRA_CHANDELIERS do
		m, flush = Kit.chunk("Chandelier_" .. i)
		Fitout.chandelier(m, c[1], c[2], zL + D.CHANDELIER_Z, zC, F.UmbraGold, P.Crystal, P.Glow)
		flush(f)
	end
	-- clusters, each with its rug when it has a chandelier: the rug square reaches RUG_MARGIN past the
	-- farthest seat's outer edge (dist + CLUB_CHAIR_HALF)
	local rugFinish = { field = F.UmbraSeat, band = F.Upholstery, line = F.UmbraGold }
	for k, c in Plan.UMBRA_CLUSTERS do
		m, flush = Kit.chunk("Cluster_" .. k)
		clubTable(m, c[1], c[2])
		for j, s in clusterSeats(c) do
			clubSeat(m, "ClubSeat_" .. j, s.x, s.y, s.yaw, s.n)
		end
		if underChandelier(c[1], c[2]) then
			local reach = 0
			for _, s in c[4] do
				reach = math.max(reach, s[2] + Plan.CLUB_CHAIR_HALF)
			end
			local rug = Instance.new("Model")
			rug.Name = "Rug"
			Fitout.rug(rug, reach + D.RUG_MARGIN, zL, rugFinish)
			Fitout.place(rug, c[1], c[2], c[3])
			rug.Parent = m
		end
		flush(f)
	end
	-- banquette runs: two cushion Seats per table at SEAT_PITCH about it
	local zSeat, zBack = zL + Plan.SEAT_Z, zL + D.BOOTH_BACK_H
	for i, b in banquettes() do
		m, flush = Kit.chunk("Banquette_" .. i)
		local spans = {}
		for _, t in b.tables do
			for _, s in { -1, 1 } do
				table.insert(spans, Fitout.banquetteSeat(m, "BenchSeat", b.r, b.back, t.a + s * Plan.SEAT_PITCH / 2, zSeat,
					FACING[b.facing], nil, F.UmbraSeat))
			end
		end
		local finishes = b.glass and { rail = F.UmbraFrame, body = F.UmbraFrame, cushion = F.UmbraSeat, cap = F.UmbraGold }
			or { rail = F.UmbraSeat, body = F.UmbraFrame, cushion = F.UmbraSeat }
		Fitout.banquette(m, b.r, b.back, zL, zSeat, zBack, spans, finishes)
		for j, t in b.tables do
			clubTable(m, t.tableAt[1], t.tableAt[2])
			clubSeat(m, "ClubSeat_" .. j, t.chairAt[1], t.chairAt[2], FACING[b.back], 1)
		end
		if not b.glass then
			-- a backlit panel over each table's bay on the wall behind
			local alongX = b.back == "N" or b.back == "S"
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
	-- stands on the glass, and a slim angular tree from the pot's middle
	local hp = Plan.UMBRA_POT / 2
	for i, c in Plan.UMBRA_PLANTS do
		m, flush = Kit.chunk("PottedTree_" .. i)
		local pot = inMullions({ c[1] - hp, c[2] - hp, c[1] + hp, c[2] + hp })
		local zPot = zL + D.UMBRA_POT_H
		Kit.box(m, "Pot", pot[1], pot[2], zL, pot[3], pot[4], zPot, F.UmbraFrame)
		Fitout.tree(m, (pot[1] + pot[3]) / 2, (pot[2] + pot[4]) / 2, zPot, {
			height = D.UMBRA_TREE_H, trunk = D.PLANTER_TREE_TRUNK, stems = D.PLANTER_TREE_STEMS,
			levels = D.PLANTER_TREE_LEVELS, lean = D.UMBRA_TREE_LEAN, kink = D.UMBRA_TREE_KINK,
			branch = D.UMBRA_TREE_BRANCH, branchLen = D.UMBRA_TREE_BRANCH_LEN, taper = D.PLANTER_TREE_TAPER,
			seed = D.UMBRA_TREE_SEED + i, finish = P.Bark, collideBelow = zL + Plan.AVATAR_H,
			foliage = { finish = P.Foliage, size = D.UMBRA_FOLIAGE },
		})
		flush(f)
	end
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
	for _, b in bookcases() do
		local leaf, flushLeaf = Kit.chunk(b.name)
		local back = Fitout.bookcase(leaf, b.r, b.face, zL, zL + Plan.DOOR_H, F.Bookcase, F.BookcaseInside)
		Walls.park(leaf, b.hinge[1], b.hinge[2], DOOR_SWING)
		Walls.swing(leaf, b.hinge[1], b.hinge[2], zL, b.width, DOOR_SWING,
			{ (b.r[1] + b.r[3]) / 2, (b.r[2] + b.r[4]) / 2 }, back, "Bookcase")
		flushLeaf(f)
		if b.club then
			-- a door into ECLIPSE: ClubMuffle opens the set to UMBRA while it is open (built after
			-- Systems.Sound, so the zone adds the reference, replacing a rebuilt zone's)
			local muffle = f.Parent.Parent.Sound["Sound_" .. CLUB_SOUND[1]].ClubMuffle
			local ref = muffle:FindFirstChild("Door_" .. b.name) or Instance.new("ObjectValue")
			ref.Name = "Door_" .. b.name
			ref.Value = leaf
			-- it opens onto UMBRA: east of the club's west wall, south of the partition
			local roomMin, roomMax = Kit.lowerRoom(Plan.INT_X + Plan.INT_WALL, 0, PLATE, Plan.PARTITION_Y)
			ref:SetAttribute("RoomMin", roomMin)
			ref:SetAttribute("RoomMax", roomMax)
			ref.Parent = muffle
		end
	end
end

-- Fit-out zones in build order, each {system, zone}: built into the system's folder.
Build.ZONES = {
	{ "Main", "Hall" }, { "Main", "Lounge" }, { "Main", "Dining" }, { "EastWing", "Dining" }, { "Main", "Kitchen" },
	{ "Portal", "Terrace" }, { "Portal", "Lawn" }, { "Portal", "Garden" },
	{ "Lower", "Bar" }, { "Lower", "Communal" }, { "Lower", "BarLounge" }, { "Lower", "Rooms" }, { "Lower", "HwaOpen" },
	{ "Lower", "HwaCoves" }, { "Lower", "Eclipse" }, { "Lower", "Umbra" },
}

function Build.zone(root, system, name)
	local build = Zones[system] and Zones[system][name]
	if not build then
		error("Build.zone: no zone " .. system .. "/" .. name)
	end
	local f = Kit.folder(Kit.folder(root, system), name)
	build(f)
	return f
end

-- ---------------------------------------------------------------- props
local Props = Build.Props
local PropZones = { Main = {}, EastWing = {}, Portal = {}, Lower = {} } -- PropZones[system][zone](folder)

-- A table setting (Props.tableSetting, with its opts) on each grill table centred on {tx, ty} in `tables`,
-- long axis north-south when `rot`, on the floor zFloor (default the main floor), seating `seats`
-- (Furniture.tableGeometry's default when nil), one chunk each.
local function settings(f, tables, rot, zFloor, seats, opts)
	for _, t in tables do
		local m, flush = Kit.chunk("TableSetting_" .. t[1] .. "_" .. t[2])
		Props.tableSetting(m, Furniture.tableGeometry(t[1], t[2], zFloor or Plan.Z_MAIN, { rot = rot, seats = seats }), opts)
		flush(f)
	end
end

-- Main-floor dining: the settings of every indoor chair and banquette table, the slice's two
-- (in Main/Furniture) included.
function PropZones.Main.Dining(f)
	settings(f, Tables.slice())
	settings(f, Tables.dining())
	settings(f, Tables.banquette())
end

function PropZones.EastWing.Dining(f)
	settings(f, Tables.wing())
end

-- Terrace: the settings of every terrace grill, the slice's (in Portal) included.
function PropZones.Portal.Terrace(f)
	settings(f, Tables.terrace(), true)
end

-- Hall: the DJ's two decks and mixer centred on the console, a menu stack centred on the
-- host desk.
function PropZones.Main.Hall(f)
	local _, c, zc = djConsole()
	local m, flush = Kit.chunk("DjGear")
	Props.djGear(m, (c[1] + c[3]) / 2, (c[2] + c[4]) / 2, zc)
	flush(f)
	local hd, zd = hostDesk()
	m, flush = Kit.chunk("Menus")
	Props.menus(m, (hd[1] + hd[3]) / 2, (hd[2] + hd[4]) / 2, zd)
	flush(f)
end

-- Kitchen (kitchenLayout), one chunk per object: on the range two pans side by side along the
-- line, on each griddle a pan and two meat slices (beef on the first, pork on the last), pan
-- handles toward the cook (east); on the island a cutting board in each quarter beside the
-- sink, a knife on its far half and two pieces of food on its near half; in the cooking
-- line's south bay a utensil crock and seasoning tins, in its north bay a tray of food and
-- tongs; along the pass gastronorm trays of food with bowl stacks at both ends; on the lower
-- wall shelf plate stacks at its south end, then bottles, and bottles along the upper one,
-- soju and beer alternately; in the butcher case trays of beef and pork cuts on its floor in
-- front of the shelf and on the shelf.
function PropZones.Main.Kitchen(f)
	local K = kitchenLayout()
	local zTop = K.zTop
	local foods = { P.Beef, P.Pork, P.Greens, P.Kimchi }
	local function food(i)
		return foods[(i - 1) % #foods + 1]
	end
	local zPlate = zTop - D.RECESS -- appliance plates (Fitout.appliance)
	for i, u in K.units do
		local m, flush = Kit.chunk(u.name .. "_" .. i)
		local p = u.plate
		local px = (p[1] + p[3]) / 2
		local ys = Props.spread(p[2], p[4], 2)
		if u.name == "Range" then
			for _, y in ys do
				Props.pan(m, px, y, zPlate, 0)
			end
		else
			Props.pan(m, px, ys[1], zPlate, 0)
			for j, x in Props.spread(p[1], p[3], 2) do
				Props.slice(m, x, ys[2], zPlate, Props.alternate(j) * D.CUT_YAW, i == 1 and P.Beef or P.Pork)
			end
		end
		flush(f)
	end
	local isl, sink = K.isl, K.sink
	for i, by in { (isl[2] + sink[2]) / 2, (sink[4] + isl[4]) / 2 } do
		for j, bx in Props.spread(isl[1], isl[3], 2) do
			local m, flush = Kit.chunk("Board_" .. bx .. "_" .. by)
			local zb = Props.board(m, bx, by, zTop, 0)
			local q = D.BOARD_W / 2 / 2 -- the middle of the board's far and near halves
			Props.knife(m, bx, by + q, zb, (j - 1) * 180)
			for k, fx in Props.spread(bx - D.BOARD_L / 2, bx + D.BOARD_L / 2, 2) do
				Props.cut(m, fx, by - q, zb, Props.alternate(k) * D.CUT_YAW, k == 1 and food(i + j - 1) or P.Greens)
			end
			flush(f)
		end
	end
	local line = K.line
	local lx = (line[1] + line[3]) / 2
	local m, flush = Kit.chunk("LineTools_South")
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
	local slots, yaw = Props.row(K.pass, D.PASS_SLOTS)
	for i, c in slots do
		if i <= D.PASS_BOWL_SLOTS or i > #slots - D.PASS_BOWL_SLOTS then
			Props.bowlStack(m, c[1], c[2], zTop)
		else
			Props.gastronorm(m, c[1], c[2], zTop, yaw, food(i))
		end
	end
	flush(f)
	for i, s in K.shelves do
		m, flush = Kit.chunk("ShelfContents_" .. i)
		local r, n = s.rect, D.UPPER_BOTTLES
		if i == 1 then
			local stacks = { r[1], r[2], r[3], r[2] + D.SHELF_STACKS * D.SHELF_CELL }
			for _, c in Props.row(stacks, D.SHELF_STACKS) do
				Props.plateStack(m, c[1], c[2], s.z1)
			end
			r, n = { r[1], stacks[4], r[3], r[4] }, D.LOWER_BOTTLES
		end
		for j, c in Props.row(r, n) do
			Props.bottle(m, c[1], c[2], s.z1, Props.alternate(j) < 0 and P.SojuGlass or P.BrownGlass)
		end
		flush(f)
	end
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

-- Glass bar: opaque bottles on the back-bar; shakers and ice tongs in turn along the counter.
-- Nothing transparent: the bar is glass on three sides.
function PropZones.Lower.Bar(f)
	local b = lowerBars().Bar
	backBarBottles(f, "BackBar", b)
	local m, flush = Kit.chunk("BarTools")
	local z = zL + Plan.COUNTER_Z
	local cells, yaw = Props.row(b.counter, 2 * D.BAR_TOOL_SETS)
	for i, c in cells do
		if Props.alternate(i) < 0 then
			Props.shaker(m, c[1], c[2], z)
		else
			Props.tongs(m, c[1], c[2], z, yaw)
		end
	end
	flush(f)
end

-- Communal counter: at each stool a plate PLATE_EDGE in from the counter's edge and chopsticks across
-- the counter beside it on the diner's right; a banchan between every second stool and the next,
-- kimchi and greens in turn; beef and pork slices in turn along the trench's grate, either side of
-- its centreline.
function PropZones.Lower.Communal(f)
	local C = communal()
	local c, z = C.counter, C.zTop
	local beside = D.PLATE_R + D.CHOPSTICK_GAP + D.CHOPSTICK_W / 2
	local inset = D.PLATE_EDGE + D.PLATE_R
	for _, row in C.rows do
		local m, flush = Kit.chunk("Settings_" .. row.side)
		-- a diner on the south row faces north, their right hand east; the other way round on the north
		local right = row.side == "S" and 1 or -1
		local py = row.side == "S" and c[2] + inset or c[4] - inset
		local k = 0
		for i, s in row.stools do
			Props.plate(m, s[1], py, z)
			Props.chopsticks(m, s[1] + right * beside, py, z, 90)
			local nextStool = row.stools[i + 1]
			if Props.alternate(i) < 0 and nextStool then
				k += 1
				Props.banchan(m, (s[1] + nextStool[1]) / 2, py, z, Props.alternate(k) < 0 and P.Kimchi or P.Greens)
			end
		end
		flush(f)
	end
	local m, flush = Kit.chunk("TrenchSlices")
	local t = C.trench
	local mid, q = (t[2] + t[4]) / 2, (t[4] - t[2]) / 2 / 2 -- half way from the centreline to the rim
	for i, x in Props.spread(t[1], t[3], D.TRENCH_SLICES) do
		local s = Props.alternate(i)
		Props.slice(m, x, mid + s * q, z - D.GRATE_DROP, s * D.CUT_YAW, s < 0 and P.Beef or P.Pork)
	end
	flush(f)
end

-- Bar lounge: a soju bottle in the middle of each table and a tumbler toward each seat, half way
-- to the table's edge.
function PropZones.Lower.BarLounge(f)
	local z = zL + Plan.LOUNGE_TABLE_H
	local h = Plan.LOUNGE_LOW_HALF / 2
	for _, g in Plan.LOUNGE_GROUPS do
		local m, flush = Kit.chunk("Drinks_" .. g[1] .. "_" .. g[2])
		Props.bottle(m, g[1], g[2], z, P.SojuGlass)
		for _, s in loungeSeats(g) do
			Props.tumbler(m, g[1] + math.sign(s[1] - g[1]) * h, g[2] + math.sign(s[2] - g[2]) * h, z)
		end
		flush(f)
	end
end

-- Private rooms: the full spread (B1, B4, B6-B8) on every table and the soban (on the platform), and a framed
-- picture (F5) ROOM_ART_W wide at the middle of each room's side wall over the seated heads: a north room's west
-- wall, a west room's south wall; none in the restroom room.
function PropZones.Lower.Rooms(f)
	local spread = { spread = true }
	settings(f, Tables.northRooms(), false, zL, ROOM_SEATS, spread)
	settings(f, Tables.westRooms(), true, zL, ROOM_SEATS, spread)
	local m, flush = Kit.chunk("SobanSetting")
	Props.tableSetting(m, Fitout.sobanGeometry(Plan.WEST_SOBAN, zL + Plan.WEST_PLATFORM_RISE), spread)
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

-- HWA lower's open floor: the full spread on both tables.
function PropZones.Lower.HwaOpen(f)
	settings(f, Tables.hwaOpen(), false, zL, ROOM_SEATS, { spread = true })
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

-- ECLIPSE's under-bar props (Fitout.underBarLayout): SPEED_BOTTLES bottles standing in each station's stretch
-- of the speed rail; per station: on a mat a shaker and two jiggers; in a garnish tray GARNISH_CELLS fills
-- (kimchi red, greens, onion white and pork pink in turn); on the washer's rack RACK_GLASSES tumblers.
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
			Props.bottle(m, x, y, L.zRail + D.SPEED_RAIL_T, F.ClubBottles[(k - 1) % #F.ClubBottles + 1])
		end
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		if c.kind == "mat" then
			local z = zWork + 2 * D.MAT_T
			local s = (a1 - a0) / 2 / 2
			Props.shaker(m, alongX and cx - s or cx, alongX and cy or cy - s, z)
			for _, o in { 0, s } do
				Props.jigger(m, alongX and cx + o or cx, alongX and cy or cy + o, z, F.ClubSteel)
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

-- ECLIPSE: the club DJ's gear along the console (north-south, Club.djGear); the service back-bar (mixed
-- bottles, glass racks, an ice trough) and its under-bar (bottles in the speed rail, tools, garnish, glasses);
-- bottle service on each VIP booth's table (Props.bottleService); champagne on every cell of the champagne
-- wall; the tea lights (clubTeaLights): one on every cocktail table, two on each coffee table and one at each
-- VIP rail stool; tickets, a tip jar and a card reader on the coat check.
function PropZones.Lower.Eclipse(f)
	local _, c, zc = clubConsole()
	local m, flush = Kit.chunk("DjGear")
	Club.djGear(m, (c[1] + c[3]) / 2, (c[2] + c[4]) / 2, zc, 90)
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
		local t = Fitout.boothTable(booth(x0, Plan.VIP_BOOTH_Y), "S")
		Props.bottleService(m, t[1], t[2], zt, bottleService)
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

-- UMBRA: bottles on the back-bar; a tumbler on the bar in front of each stool, a quarter of the
-- counter's depth in from its front; a small gold lamp and a tumbler pair on every table
-- (umbraTables); books on every level of both bookcases, BOOKS from alternate ends, tones from
-- Kit.Finish.Books in turn, heights stepping down BOOK_DROP over BOOK_SIZES. The books are built
-- closed in the leaf's frame and parked with it; an ObjectValue "Carry" in the leaf points the
-- DoorSwing script at them.
function PropZones.Lower.Umbra(f)
	local b = lowerBars().Umbra
	backBarBottles(f, "BackBar", b)
	local m, flush = Kit.chunk("BarTumblers")
	local r = b.counter
	local y = r[2] + (r[4] - r[2]) / 2 / 2
	for _, s in barStools(b) do
		Props.tumbler(m, s[1], y, zL + Plan.COUNTER_Z)
	end
	flush(f)
	for i, t in umbraTables() do
		m, flush = Kit.chunk("TableTop_" .. i)
		Fitout.lamp(m, t[1], t[2], t[3], F.UmbraGold)
		glassPair(m, t[1], t[2], t[3], t[4])
		flush(f)
	end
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
				Props.book(books, alongX and a or across, alongX and across or a, z, h, yaw, finish)
			end
		end
		Walls.park(books, bc.hinge[1], bc.hinge[2], DOOR_SWING)
		local leaf = f.Parent:FindFirstChild(bc.name)
		if leaf then
			local carry = Instance.new("ObjectValue")
			carry.Name = "Carry"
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
	{ "Lower", "Eclipse" }, { "Lower", "Umbra" },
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

function Build.building(root)
	for _, name in Build.SYSTEMS do
		Build.system(root, name)
	end
	for _, z in Build.ZONES do
		Build.zone(root, z[1], z[2])
	end
	for _, z in Build.PROPS do
		Build.props(root, z[1], z[2])
	end
	return root
end

return Build
