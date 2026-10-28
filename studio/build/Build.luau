-- Dalbit builder: places everything from Plan (layout) and Kit (finishes, details,
-- helpers) through the parametric constructors in the child modules.
-- Build.slice(root) builds the vertical slice under root. Build.building(root) builds the
-- whole shell on both floors plus the slice's interior, one system folder per entry in
-- Build.SYSTEMS; Build.system(root, name) builds one of them.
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

-- The slice's kept interior, built by the same calls as Build.slice so its parts match.
local function sliceTables(folder)
	local ty = Plan.SOUTH_TABLE_Y[1]
	for i, tx in Plan.SOUTH_TABLE_X do
		Furniture.grillTable(folder, "GrillTable_" .. tx .. "_" .. ty, tx, ty, Plan.Z_MAIN, {
			cover = "hood", zRaft = Plan.Z_RAFT, seatResponse = i == 1,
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
	local bodies = {}
	for _, b in Surfaces.minus({ 0, 0, PLATE, PLATE }, { Plan.VOID }) do
		table.insert(bodies, { "Slab", b })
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
	Surfaces.tileField(f, "StoneFloorInterior", { G, G, Plan.INT_X, PLATE - G }, Plan.Z_MAIN, P.Stone,
		D.INTERIOR_SEED, "rows", { bay, rect(Plan.VOID), rect(Plan.CORE) }, false)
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
	Surfaces.lawn(f, "Lawn", rect(L), zSlab, zLawn, {})
	local cy = Plan.CABANA_Y[1]
	Furniture.cabana(f, "Cabana_" .. Plan.CABANA_X .. "_" .. cy, Plan.CABANA_X, cy, zSlab, Plan.Z_MAIN, zLawn,
		{ "W", "E" })
	local gy = Plan.TERRACE_Y[1]
	Furniture.grillTable(f, "TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy, Plan.TERRACE_X, gy, Plan.Z_MAIN,
		{ rot = true, cover = "vent" })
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

function Build.building(root)
	for _, name in Build.SYSTEMS do
		Build.system(root, name)
	end
	return root
end

return Build
