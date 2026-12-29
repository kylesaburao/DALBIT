--!strict
-- Dalbit builder: places everything from Plan (layout) and Kit (finishes, details, helpers) through the parametric
-- constructors in the child modules. Owned by the Build's owner (studio/build).
--   Build.slice(root)                 builds the vertical slice under root
--   Build.building(root)              builds the whole shell on both floors plus the slice's interior: one system folder
--                                     per entry in Build.SYSTEMS (Build.system), then the fit-out, one zone folder
--                                     inside its system's folder per entry in Build.ZONES (Build.zone), the grills'
--                                     sizzle (Build.sizzle), the props, one Props folder inside its zone's folder per
--                                     entry in Build.PROPS (Build.props), the shared client motion script
--                                     (Build.motion) and last the building frame (Build.onFrame)
--   Build.system(root, name)          builds one system into its folder under root
--   Build.zone(root, system, name)    builds one zone without rebuilding its system, then names its tablet places'
--                                     seats again (Build.placeSeats)
--   Build.props(root, system, name)   builds one zone's props
--   Build.placeSeats(root, zone)      PlaceSeats.place
--   Build.CLUB_RIG_TUNING             the ClubRig script's tuning attributes (ZonesClub)
--   Build.<Child>                     the constructor modules (Structure, Facade, Walls, Fitout, Club, Service, ...)
-- The registries. Build.SYSTEMS, Build.ZONES and Build.PROPS list what is built, in build order, by name; the builders
-- come from the child modules that own them, each module exporting its part of one registry (Common.Builder, a
-- function that builds into the folder it is given; Common.Registry, { [system]: { [zone]: Builder } }):
--   systems   Systems.systems, Sound.systems, DataCentre.systems: { [system]: Builder }
--   zones     ZonesMain, ZonesLowerBars, ZonesLowerHwa, ZonesHwaDecor, HwaDetail, ZonesClub, ZonesUmbra (.zones) and
--             the zones built in their own constructor modules (Circulation, Architecture, RoomSteps), wired here
--   props     PropZonesMain.props, PropZonesLower.props
-- Build/init merges each registry's parts once, at load: a system or zone that two parts both define is an error. A
-- child adds a zone by defining it in its part and listing it in the order here. The modules' shared layout values
-- and helpers are Common's; a zone module reads an earlier one's helpers through its exports, never this module.
-- ModuleScript at ServerStorage.DalbitBuild.Build. Mirror of studio/build/Build/init.luau in the project folder; the
-- child modules are mirrored in studio/build/Build/.
local Kit = require("./Kit")
local BuildNames = require("./BuildNames")
local Common = require(script.Common)
local Systems = require(script.Systems)
local Sound = require(script.Sound)
local DataCentre = require(script.DataCentre)
local ZonesMain = require(script.ZonesMain)
local ZonesLowerBars = require(script.ZonesLowerBars)
local ZonesLowerHwa = require(script.ZonesLowerHwa)
local ZonesHwaDecor = require(script.ZonesHwaDecor)
local HwaDetail = require(script.HwaDetail)
local ZonesClub = require(script.ZonesClub)
local ZonesUmbra = require(script.ZonesUmbra)
local PlaceSeats = require(script.PlaceSeats)
local PropZonesMain = require(script.PropZonesMain)
local PropZonesLower = require(script.PropZonesLower)
local Plan, P, D = Kit.Plan, Kit.Palette, Kit.Detail

type Builder = Common.Builder
type Registry = Common.Registry
-- a grill to give a sizzle (Build.sizzle): its model and its grill top
type Grill = { model: Instance, at: Vector3 }

local Build = {}
local Structure = require(script.Structure)
Build.Structure = Structure
Build.Facade = require(script.Facade)
Build.Surfaces = require(script.Surfaces)
Build.Raft = require(script.Raft)
Build.Furniture = require(script.Furniture)
Build.Walls = require(script.Walls)
Build.Core = require(script.Core)
Build.Stair = require(script.Stair)
Build.Fitout = require(script.Fitout)
Build.Props = require(script.Props)
Build.Club = require(script.Club)
Build.ClubLasers = require(script.ClubLasers)
Build.Dining = require(script.Dining)
Build.Hall = require(script.Hall)
Build.HallGear = require(script.HallGear)
Build.HallLights = require(script.HallLights)
Build.Service = require(script.Service)
Build.Circulation = require(script.Circulation)
Build.Architecture = require(script.Architecture)
Build.Ink = require(script.Ink)
Build.OnFrame = require(script.OnFrame)
Build.GroundHall = require(script.GroundHall)
Build.Room = require(script.Room)
Build.RoomSteps = require(script.RoomSteps)

-- Temporary bounds on the slice's cut edges and its spawn; removed as the rest of the
-- floor is built.
local function sliceBounds(folder: Instance, S: typeof(Kit.SLICE), z0: number, z1: number)
	local m, flush = Kit.chunk("Temporary")
	local t = D.BOUND_T
	Kit.box(m, "Bound_West", S.x0 - t, S.y0, z0, S.x0, S.y1, z1, P.Invisible)
	Kit.box(m, "Bound_NorthInterior", S.x0, S.y1, z0, Plan.INT_X, S.y1 + t, z1, P.Invisible)
	Kit.box(m, "Bound_NorthPortal", Plan.INT_X, S.portalY1, z0, S.x1, S.portalY1 + t, z1, P.Invisible)
	Kit.box(m, "Bound_EastWingOpening", S.x1, Plan.WING_DOOR[1], z0, S.x1 + t, S.portalY1, z1, P.Invisible)
	local spawn = Kit.boxAt(
		m,
		"SliceSpawn",
		Plan.SLICE_SPAWN[1],
		Plan.SLICE_SPAWN[2],
		z0 - D.FINISH_T / 2,
		D.SPAWN,
		D.SPAWN,
		D.FINISH_T,
		Plan.SLICE_SPAWN_YAW,
		P.Invisible,
		{ className = "SpawnLocation", decor = true }
	)
	spawn.Duration = 0
	return flush(folder)
end

function Build.slice(root: Instance): Instance
	local S = Kit.SLICE
	local function folder(name: string): Instance
		return Kit.folder(root, name)
	end
	local zSlab = Plan.Z_MAIN - D.FINISH_T
	local zLawn = Plan.Z_MAIN + Plan.LAWN_RISE
	local portal = { Plan.INT_X, S.y0, S.x1, S.portalY1 }

	local structure = folder("Structure")
	local slab: { Structure.Body } = {
		{ "Slab_Interior", { S.x0, S.y0, Plan.INT_X, S.y1 } },
		{ "Slab_Portal", portal },
	}
	local ledge: { Structure.Body } = { { "FacadeLedge", { S.x0, S.y0, Plan.INT_X, Plan.GLASS_IN } } }
	Build.Structure.slab(structure, "MainSlab", slab, Plan.Z_LOWER_CEIL, zSlab, ledge)
	local bodies: { Structure.Body } = {
		{ "Body_Interior", { S.x0, S.y0, Plan.INT_X, S.y1 } },
		{ "Body_Portal", portal },
	}
	local edge = { x0 = S.x0, x1 = S.x1, y = S.y0, outward = -1 }
	Build.Structure.megaDeck(structure, "MegaDeckBelow", bodies, Plan.Z_DECK_BOT, Plan.Z_LOWER, edge)
	Build.Structure.megaDeck(structure, "MegaDeckAbove", bodies, Plan.Z_SOFFIT, Plan.Z_DECK_TOP, edge)
	local b1 = Plan.COLS[2]
	Build.Structure.megaColumn(structure, "MegaColumn_B1", b1[1], b1[2], Plan.Z_LOWER, Plan.Z_SOFFIT)

	Build.Facade.facadeBays(folder("Facade"), "SouthGlass", "KineticFins", {
		axis = "x",
		c = Plan.GLASS_IN,
		outward = -1,
		a0 = S.x0,
		a1 = Plan.INT_X,
		origin = Plan.GLASS_IN,
	}, Plan.Z_MAIN, Plan.Z_SOFFIT, Plan.Z_LOWER, Plan.Z_SOFFIT)

	local interior = folder("Interior")
	Build.Surfaces.tileField(
		interior,
		"StoneFloor",
		{ S.x0, Plan.GLASS_IN, Plan.INT_X, S.y1 },
		Plan.Z_MAIN,
		P.Stone,
		D.STONE_SEED,
		"rows",
		{},
		true
	)
	Build.Raft.raft(interior, "OakRaft_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, Plan.Z_SOFFIT)

	local furniture = folder("Furniture")
	local ty = Plan.SOUTH_TABLE_Y[1]
	for i, tx in Plan.SOUTH_TABLE_X do
		Build.Furniture.grillTable(furniture, "GrillTable_" .. tx .. "_" .. ty, tx, ty, Plan.Z_MAIN, {
			cover = "hood",
			zRaft = Plan.Z_RAFT,
			seatResponse = i == 1,
		})
	end
	local gy = Plan.TERRACE_Y[1]
	Build.Furniture.grillTable(
		furniture,
		"TerraceGrill_" .. Plan.TERRACE_X .. "_" .. gy,
		Plan.TERRACE_X,
		gy,
		Plan.Z_MAIN,
		{ rot = true, cover = "vent" }
	)

	local portalFolder = folder("Portal")
	local mullions = { origin = Plan.GLASS_IN, pitch = Plan.PAVING }
	Build.Facade.glassLine(
		portalFolder,
		"GlassInterior",
		{ axis = "y", c = Plan.INT_X, a0 = S.y0, a1 = S.portalY1, lo = "S", hi = "N" },
		zSlab,
		Plan.Z_SOFFIT,
		Plan.Z_MAIN,
		{ Plan.PORTAL_DOOR },
		{ endA0 = true, mullions = mullions, panelSide = -1 }
	)
	Build.Facade.glassLine(
		portalFolder,
		"GlassEast",
		{ axis = "y", c = S.x1, a0 = S.y0, a1 = S.portalY1, lo = "S", hi = "N" },
		zSlab,
		Plan.Z_SOFFIT,
		Plan.Z_MAIN,
		{ Plan.WING_DOOR },
		{ endA0 = true, mullions = mullions, panelSide = -1 }
	)
	local L = Plan.LAWN_RECT
	local lawn = { L[1], L[2], L[3], math.min(L[4], S.portalY1) }
	Build.Surfaces.tileField(
		portalFolder,
		"Paving",
		portal,
		Plan.Z_MAIN,
		P.Paving,
		D.PAVING_SEED,
		"columns",
		{ lawn },
		false
	)
	Build.Surfaces.lawn(portalFolder, "Lawn", lawn, zSlab, zLawn, { N = L[4] > S.portalY1 })
	local cy = Plan.CABANA_Y[1]
	Build.Furniture.cabana(
		portalFolder,
		"Cabana_" .. Plan.CABANA_X .. "_" .. cy,
		Plan.CABANA_X,
		cy,
		zSlab,
		Plan.Z_MAIN,
		zLawn,
		{ "W", "E" }
	)
	Build.Facade.portalEnd(portalFolder, "SouthEnd", Plan.INT_X, S.x1, S.y0, 1, zSlab, Plan.Z_MAIN)
	Build.Raft.soffit(portalFolder, "Soffit", portal, Plan.Z_SOFFIT)

	local lighting = folder("Lighting")
	Build.Raft.raftLights(lighting, "RaftLights_South", Plan.SOUTH_RAFT, Plan.Z_RAFT, D.CARRIER_T)
	Build.Raft.soffitLights(lighting, "PortalSoffitLights", portal, Plan.Z_SOFFIT, D.CARRIER_T)

	sliceBounds(folder("SliceBounds"), S, Plan.Z_MAIN, Plan.Z_SOFFIT)
	return root
end

-- ---------------------------------------------------------------- the registries
-- The system builders of every part in one map; a system two parts both define is an error.
local function mergeSystems(parts: { { [string]: Builder } }): { [string]: Builder }
	local out: { [string]: Builder } = {}
	for _, part in parts do
		for name, build in part do
			assert(out[name] == nil, "Build.SYSTEMS: two builders for system " .. name)
			out[name] = build
		end
	end
	return out
end

-- The zone builders of every part in one registry; a zone two parts both define is an error.
local function mergeZones(what: string, parts: { Registry }): Registry
	local out: Registry = {}
	for _, part in parts do
		for system, zones in part do
			local into = out[system]
			if into == nil then
				into = {}
				out[system] = into
			end
			for zone, build in zones do
				assert(into[zone] == nil, what .. ": two builders for zone " .. system .. "/" .. zone)
				into[zone] = build
			end
		end
	end
	return out
end

-- Phase 5c3's zones and the room of GUST's steps: wired here, built in their own modules.
local wired: Registry = {
	Main = {
		Restrooms = function(f: Instance)
			Build.Circulation.restrooms(f, "main")
		end,
		Lobby = function(f: Instance)
			Build.Circulation.lobby(f, "main")
		end,
		Stair = function(f: Instance)
			Build.Circulation.stair(f)
		end,
		Architecture = function(f: Instance)
			Build.Architecture.main(f)
		end,
	},
	Lower = {
		Restrooms = function(f: Instance)
			Build.Circulation.restrooms(f, "lower")
		end,
		Lobby = function(f: Instance)
			Build.Circulation.lobby(f, "lower")
		end,
	},
	-- the room of GUST's sitting steps on the west face and the north-west corner (Build/RoomSteps); in Build.ZONES
	-- only with Kit.Room.Built
	Room = {
		Steps = function(f: Instance)
			Build.RoomSteps.build(f)
		end,
	},
}

local SYSTEM_BUILDERS = mergeSystems({ Systems.systems, Sound.systems, DataCentre.systems })
local ZONE_BUILDERS = mergeZones("Build.ZONES", {
	ZonesMain.zones,
	ZonesLowerBars.zones,
	ZonesLowerHwa.zones,
	ZonesHwaDecor.zones,
	HwaDetail.zones,
	ZonesClub.zones,
	ZonesUmbra.zones,
	wired,
})
local PROP_BUILDERS = mergeZones("Build.PROPS", { PropZonesMain.props, PropZonesLower.props })

-- Systems in build order, each built into its own folder under the Building.
local S = BuildNames.Systems
Build.SYSTEMS = {
	S.Structure,
	S.Core,
	S.Stair,
	S.Envelope,
	S.Main,
	S.Portal,
	S.EastWing,
	S.Lower,
	S.Lighting,
	S.Spawn,
	BuildNames.Sound.Folder,
}

if Kit.DataCentre.Enabled then
	table.insert(Build.SYSTEMS, Kit.DataCentre.Root)
end

function Build.system(root: Instance, name: string): Instance
	local f = Kit.folder(root, name)
	SYSTEM_BUILDERS[name](f)
	return f
end

-- Fit-out zones in build order, each {system, zone}: built into the system's folder.
Build.ZONES = {
	{ "Main", "Hall" },
	{ "Main", "Lounge" },
	{ "Main", "Dining" },
	{ "EastWing", "Dining" },
	{ "Main", "Kitchen" },
	{ "Portal", "Terrace" },
	{ "Portal", "Lawn" },
	{ "Portal", "Garden" },
	{ "Lower", "Bar" },
	{ "Lower", "Communal" },
	{ "Lower", "BarLounge" },
	{ "Lower", "Rooms" },
	{ "Lower", "HwaOpen" },
	{ "Lower", "Nook" },
	{ "Lower", "HwaExtras" },
	{ "Lower", "HwaDecor" },
	{ "Lower", "HwaDetail" },
	{ "Lower", "HwaCoves" },
	{ "Lower", "HwaCeiling" },
	{ "Lower", "Eclipse" },
	{ "Lower", "Umbra" },
	{ "Main", "Restrooms" },
	{ "Lower", "Restrooms" },
	{ "Main", "Lobby" },
	{ "Lower", "Lobby" },
	{ "Main", "Stair" },
	{ "Main", "Architecture" },
	{ "Main", "Water" },
}

-- The room of GUST (Systems.Room after Systems.Envelope, and its zone Room.Steps last) is listed only with
-- Kit.Room.Built, so without it the Building has no Room folder.
if Kit.Room.Built then
	local envelope = assert(table.find(Build.SYSTEMS, S.Envelope), "Build.SYSTEMS: no Envelope")
	table.insert(Build.SYSTEMS, envelope + 1, S.Room)
	table.insert(Build.ZONES, { S.Room, "Steps" })
end

function Build.zone(root: Instance, system: string, name: string): Instance
	local zones = ZONE_BUILDERS[system]
	local build = if zones ~= nil then zones[name] else nil
	if not build then
		error("Build.zone: no zone " .. system .. "/" .. name)
	end
	local f = Kit.folder(Kit.folder(root, system), name)
	build(f)
	Build.placeSeats(root, system .. "." .. name)
	return f
end

Build.placeSeats = PlaceSeats.place
Build.CLUB_RIG_TUNING = ZonesClub.CLUB_RIG_TUNING

-- Props folders in build order, each {system, zone}: built into a Props folder inside the
-- zone's folder.
Build.PROPS = {
	{ "Main", "Dining" },
	{ "EastWing", "Dining" },
	{ "Main", "Kitchen" },
	{ "Main", "Hall" },
	{ "Portal", "Terrace" },
	{ "Lower", "Bar" },
	{ "Lower", "Communal" },
	{ "Lower", "BarLounge" },
	{ "Lower", "Rooms" },
	{ "Lower", "HwaOpen" },
	{ "Lower", "Nook" },
	{ "Lower", "HwaExtras" },
	{ "Lower", "HwaDecor" },
	{ "Lower", "Eclipse" },
	{ "Lower", "Umbra" },
}

function Build.props(root: Instance, system: string, name: string): Instance
	local zones = PROP_BUILDERS[system]
	local build = if zones ~= nil then zones[name] else nil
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
function Build.motion(root: Instance): Instance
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
function Build.sizzle(root: Instance)
	local Z = Kit.Sound.Sizzle
	local sound = Kit.folder(root, BuildNames.Sound.Folder)
	local split = Kit.world(0, 0, Plan.Z_LOWER_CEIL).Y
	local floors: { [string]: { Grill } } = { Main = {}, Lower = {} }
	for _, d in root:GetDescendants() do
		local at = if d:IsA("Model") then d:GetAttribute(BuildNames.GrillTables.SizzleAt) else nil
		if typeof(at) == "Vector3" then
			table.insert(if at.Y > split then floors.Main else floors.Lower, { model = d, at = at })
		end
	end
	local prefix = BuildNames.Pieces.SizzlePrefix
	for floor, grills in floors do
		local old = sound:FindFirstChild(prefix .. floor)
		if old then
			old:Destroy()
		end
		table.sort(grills, function(a, b)
			return a.at.X < b.at.X or (a.at.X == b.at.X and a.at.Z < b.at.Z)
		end)
		local m, flush = Kit.chunk(prefix .. floor)
		local loops: { Instance } = {}
		for i, key in Z.loops do
			loops[i] = Kit.Audio.player(m, key, true, true)
		end
		local dealt: { number } = {}
		for i, g in grills do
			-- the loop whose nearest grill already dealt is farthest away; on a tie, the next in turn
			local best: number?, bestGap = nil, -1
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
			local chosen = assert(best, "Build.sizzle: no sizzle loop")
			dealt[i] = chosen
			local c = Instance.new("Part")
			c.Name = prefix .. i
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
			Kit.Audio.wire(c, loops[chosen], fader)
			Kit.Audio.wire(c, fader, e)
			local found = g.model:FindFirstChild(BuildNames.GrillTables.Sizzle)
			local ref = if found ~= nil and found:IsA("ObjectValue") then found else Instance.new("ObjectValue")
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
function Build.onFrame(root: Instance)
	Build.OnFrame.set(root, Kit.Building, Kit.Y0)
end

function Build.building(root: Instance): Instance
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
