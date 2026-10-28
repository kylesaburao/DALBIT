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

-- the terrace's, the slice's first (Systems.Portal)
function Tables.terrace()
	local out = {}
	for _, gy in Plan.TERRACE_Y do
		table.insert(out, { Plan.TERRACE_X, gy })
	end
	return out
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
	-- the deck below carries the finishes FINISH_T under the datum, and drops under the pit
	local below = {}
	for _, b in Surfaces.minus(inner, { Plan.DANCE }) do
		table.insert(below, { "Body", b, Plan.Z_LOWER - D.FINISH_T })
	end
	table.insert(below, { "BodyUnderPit", rect(Plan.DANCE), Plan.Z_LOWER - Plan.PIT_DEPTH - D.FINISH_T })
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
-- lower floor's glass in front of its solid walls, fins under the open portal.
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
-- response; its ember light only when `lights`.
local function terraceGrill(f, gy, lights)
	Furniture.grillTable(f, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy, Plan.Z_MAIN,
		{ rot = true, cover = "vent", seatResponse = true, lights = lights })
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
	terraceGrill(f, Plan.TERRACE_Y[1], true)
	Facade.portalEnd(f, "SouthEnd", x0, x1, 0, 1, zSlab, Plan.Z_MAIN, Plan.Z_SOFFIT)
	Facade.portalEnd(f, "NorthEnd", x0, x1, PLATE, -1, zSlab, Plan.Z_MAIN, Plan.Z_SOFFIT)
	Build.Raft.soffit(f, "Soffit", { x0, 0, x1, PLATE }, Plan.Z_SOFFIT)
end

function Systems.EastWing(f)
	Surfaces.tileField(f, "StoneFloor", { Plan.PORTAL_X1, G, PLATE - G, PLATE - G }, Plan.Z_MAIN, P.Stone,
		D.WING_SEED, "rows", {}, false)
end

function Systems.Lower(f)
	local zL, zC = Plan.Z_LOWER, Plan.Z_LOWER_CEIL
	local z0, z1 = zL - D.FINISH_T, zC + D.FINISH_T
	local zDoor = zL + Plan.DOOR_H
	local bands = Walls.bands(zL, zC, z0, z1)
	local wi = Plan.LOWER_WALL[2]
	local po = G + D.MULLION_D / 2 -- perimeter walls stand behind the facade mullions
	local ix, iw = Plan.INT_X + Plan.INT_WALL / 2, Plan.INT_X + Plan.INT_WALL
	local py, pw = Plan.PARTITION_Y + Plan.PARTITION_T / 2, Plan.PARTITION_Y + Plan.PARTITION_T
	local function door(o, hidden)
		return { o[1], o[2], z0, zDoor, hidden = hidden }
	end
	-- floors
	local e = Plan.FLIGHT_W[2]
	Surfaces.tileField(f, "HwaFloor", { wi, wi, Plan.INT_X, PLATE - wi }, zL, F.HwaFloor, D.HWA_SEED, "rows",
		{ rect(Plan.CORE), { e[1], Plan.LANDING_Y, e[2], Plan.VOID[4] }, rect(Plan.SHAFT) }, false, Plan.LOWER_TILE)
	Surfaces.boards(f, "UmbraFloor", { iw, wi, PLATE - wi, Plan.PARTITION_Y }, zL, F.UmbraFloor, D.PLANK)
	local club = { iw, pw, PLATE - wi, PLATE - wi }
	Surfaces.sheet(f, "EclipseFloor", Surfaces.minus(club, { Plan.DANCE }), zL, F.EclipseFloor)
	-- dance pit: rim riser, a DANCE_STEP-wide step at half depth, the floor at PIT_DEPTH
	local pit, flushPit = Kit.chunk("DancePit")
	local dn = Plan.DANCE
	local st = Plan.DANCE_STEP
	local inner = { dn[1] + st, dn[2] + st, dn[3] - st, dn[4] - st }
	local zStep, zFloor = zL - Plan.PIT_DEPTH / 2, zL - Plan.PIT_DEPTH
	for _, r in Surfaces.minus(rect(dn), { inner }) do
		Kit.box(pit, "Step", r[1], r[2], zFloor - D.FINISH_T, r[3], r[4], zStep, F.EclipseFloor)
	end
	Kit.box(pit, "Floor", inner[1], inner[2], zFloor - D.FINISH_T, inner[3], inner[4], zFloor, F.EclipseFloor)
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
	flushPit(f)
	-- VIP ledge, one riser up, railed outside its north, west and east edges but for the gap
	local vip, flushVip = Kit.chunk("VipLedge")
	local v = Plan.VIP_LEDGE
	local zVip = zL + Plan.VIP_RISE
	Kit.box(vip, "Ledge", v[1], v[2], z0, v[3], v[4], zVip, F.EclipseFloor)
	for _, r in Plan.VIP_RAILS do
		local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
		if r[3] - r[1] < r[4] - r[2] then
			Facade.balustrade(vip, "Rail", cx, r[2], cx, r[4], zL, zVip + Plan.BALUSTRADE_H)
		else
			Facade.balustrade(vip, "Rail", r[1], cy, r[3], cy, zL, zVip + Plan.BALUSTRADE_H)
		end
	end
	flushVip(f)
	-- perimeter walls behind the facade, each length in its zone's finish
	local walls, flushWalls = Kit.chunk("Walls")
	local function wall(name, axis, a0, a1, c0, c1, finish, openings, banded)
		Walls.wall(walls, name, { axis = axis, a0 = a0, a1 = a1, c0 = c0, c1 = c1 }, z0, z1, finish, openings or {},
			banded and bands or nil)
	end
	local P1 = PLATE - po
	local W1 = PLATE - wi
	wall("PerimeterSouth_Hwa", "x", po, ix, po, wi, F.HwaWall, {}, true)
	wall("PerimeterSouth_Umbra", "x", ix, P1, po, wi, F.UmbraWall)
	wall("PerimeterNorth_Hwa", "x", po, ix, W1, P1, F.HwaWall, {}, true)
	wall("PerimeterNorth_Eclipse", "x", ix, P1, W1, P1, F.EclipseWall)
	wall("PerimeterWest_Hwa", "y", wi, W1, po, wi, F.HwaWall, {}, true)
	wall("PerimeterEast_Umbra", "y", wi, py, W1, P1, F.UmbraWall)
	wall("PerimeterEast_Eclipse", "y", py, W1, W1, P1, F.EclipseWall)
	-- bar-lounge wall on the interior line and the ECLIPSE / UMBRA partition: one half per
	-- side; the UMBRA doors are hidden (built as wall, walk-through)
	wall("InteriorWall_Hwa", "y", wi, W1, Plan.INT_X, ix, F.HwaWall,
		{ door(Plan.UMBRA_DOOR, true), door(Plan.CLUB_DOOR) }, true)
	wall("InteriorWall_Umbra", "y", wi, py, ix, iw, F.UmbraWall, { door(Plan.UMBRA_DOOR, true) })
	wall("InteriorWall_Eclipse", "y", py, W1, ix, iw, F.EclipseWall, { door(Plan.CLUB_DOOR) })
	wall("Partition_Umbra", "x", iw, W1, Plan.PARTITION_Y, py, F.UmbraWall, { door(Plan.SPEAK_DOOR, true) })
	wall("Partition_Eclipse", "x", iw, W1, py, pw, F.EclipseWall, { door(Plan.SPEAK_DOOR, true) })
	-- ECLIPSE vestibule; the flush door and the inner door stand open flat against the wall,
	-- on the club side
	local vs, vt = Plan.VESTIBULE, Plan.VESTIBULE_WALL
	wall("VestibuleNorth", "x", vs[1], vs[3], vs[4] - vt, vs[4], F.EclipseWall)
	wall("VestibuleSouth", "x", vs[1], vs[3], vs[2], vs[2] + vt, F.EclipseWall)
	local vEast = { axis = "y", a0 = vs[2] + vt, a1 = vs[4] - vt, c0 = vs[3] - vt, c1 = vs[3] }
	Walls.wall(walls, "VestibuleEast", vEast, z0, z1, F.EclipseWall, { door(Plan.CLUB_DOOR) })
	local cd = Plan.CLUB_DOOR
	Walls.door(walls, "FlushDoorLeaf", "swing", { axis = "y", c0 = Plan.INT_X, c1 = iw }, cd[1], cd[2], zL,
		F.ClubDoor, { side = 1, hinge = "a1" })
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

Build.SYSTEMS = { "Structure", "Core", "Stair", "Envelope", "Main", "Portal", "EastWing", "Lower", "Lighting", "Spawn" }

function Build.system(root, name)
	local f = Kit.folder(root, name)
	Systems[name](f)
	return f
end

-- ---------------------------------------------------------------- fit-out
local Fitout = Build.Fitout
local Zones = { Main = {}, EastWing = {}, Portal = {} } -- Zones[system][zone](folder)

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
	Kit.box(dj, "Plinth", b[1], b[2], zM, b[3], b[4], zP, P.BlackStone)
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
		Fitout.channel(m, rect(ch), zM, zWater, zWater - D.BASIN_D, cubes)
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

-- Oak raft over r at Z_RAFT with its cut-outs, and its light carriers (around the cut-outs)
-- without their lights.
local function zoneRaft(f, name, r)
	local cutouts = cutoutsIn(r)
	Build.Raft.raft(f, "OakRaft_" .. name, r, Plan.Z_RAFT, Plan.Z_SOFFIT, cutouts)
	Build.Raft.raftLights(f, "RaftLights_" .. name, r, Plan.Z_RAFT, D.CARRIER_T, false, cutouts)
end

-- Main-floor grill table at (tx, ty), its hood hanging from the raft, with the seating
-- response and without lights; sides as Furniture.grillTable takes them (default both chairs).
local function diningTable(f, tx, ty, sides)
	Furniture.grillTable(f, "GrillTable_" .. tx .. "_" .. ty, tx, ty, Plan.Z_MAIN, {
		cover = "hood", zRaft = Plan.Z_RAFT, seatResponse = true, lights = false, sides = sides,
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
		Fitout.block(m, "CounterWall", c, zM, zWall, F.KitchenWall, { kick = { S = true, N = true } })
		flush(f)
	end
	m, flush = Kit.chunk("BackUpstand")
	local b = K.back
	Kit.box(m, "BackUpstand", b[1], b[2], zM, b[3], b[4], zWall, F.KitchenWall)
	flush(f)
	-- wall shelves on the east wall's inside face, from the kitchen's south end to the door
	m, flush = Kit.chunk("WallShelves")
	for _, s in K.shelves do
		local r = s.rect
		Kit.box(m, "WallShelf", r[1], r[2], s.z0, r[3], r[4], s.z1, P.Stainless)
	end
	flush(f)
end

-- Terrace: every terrace grill but the slice's (Systems.Portal), without lights.
function Zones.Portal.Terrace(f)
	for i, t in Tables.terrace() do
		if i > 1 then
			terraceGrill(f, t[2], false)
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

-- Fit-out zones in build order, each {system, zone}: built into the system's folder.
Build.ZONES = {
	{ "Main", "Hall" }, { "Main", "Lounge" }, { "Main", "Dining" }, { "EastWing", "Dining" }, { "Main", "Kitchen" },
	{ "Portal", "Terrace" }, { "Portal", "Lawn" }, { "Portal", "Garden" },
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
local PropZones = { Main = {}, EastWing = {}, Portal = {} } -- PropZones[system][zone](folder)

-- A table setting (Props.tableSetting) on each grill table centred on {tx, ty} in `tables`,
-- long axis north-south when `rot`, one chunk each.
local function settings(f, tables, rot)
	for _, t in tables do
		local m, flush = Kit.chunk("TableSetting_" .. t[1] .. "_" .. t[2])
		Props.tableSetting(m, Furniture.tableGeometry(t[1], t[2], Plan.Z_MAIN, { rot = rot }))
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

-- Props folders in build order, each {system, zone}: built into a Props folder inside the
-- zone's folder.
Build.PROPS = {
	{ "Main", "Dining" }, { "EastWing", "Dining" }, { "Main", "Kitchen" }, { "Main", "Hall" }, { "Portal", "Terrace" },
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
