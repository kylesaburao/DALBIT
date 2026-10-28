-- Dalbit builder: places everything from Plan (layout) and Kit (finishes, details,
-- helpers) through the parametric constructors in the child modules. Build.slice(root)
-- builds the whole vertical slice under root.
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

return Build
