--!strict
-- The house life's geometry (6b3-L, the Life split): plan coordinates of world points and directions on the Building
-- (the building frame, Kit.Building) and the world points of plan points, plate boxes, an instance by its dotted path,
-- a standing place snapped onto the floor under it, the staff sites (StaffSites: SKY GATE's park, Kit.Npc.ParkSite,
-- from its page) and the floor or site a world point is on. Owns nothing that changes: the sites are built once at
-- load, and the floor snap reads LifeState.cfg (the house's floor exclusions), so it is called only after
-- LifeSetup.init.
--
--   LifeGeo.planOf(v) -> x, y, z           -- plan coordinates of a world point on the Building (BuildingFrame.toPlate)
--   LifeGeo.planVector(v) -> x, y, z       -- plan components of a world direction (BuildingFrame.worldVectorToPlate)
--   LifeGeo.world(x, y, z) -> Vector3      -- a plan point on the Building as a world point (BuildingFrame.toWorld)
--   LifeGeo.flat(p) -> Vector3             -- p on the horizontal plane (Y 0)
--   LifeGeo.box(x0, y0, z0, x1, y1, z1)    -- a plan box on the Building as its plate min and max corners ({ X, Y, Z }:
--                                          -- plan x, y and z, as Kit.clubPlate's)
--   LifeGeo.within(p, lo, hi) -> boolean   -- world point p inside the plate box lo..hi (p taken into the plate)
--   LifeGeo.find(root, path)               -- an instance under root by a dotted path ("Core.CoreMain.LiftLobby"), or nil
--   LifeGeo.SNAP_ABOVE                     -- how far above a place the floor is looked for (half an avatar)
--   LifeGeo.snap(v)                        -- the floor point under v (NpcWalk.floorUnder from SNAP_ABOVE), else v
--   LifeGeo.floorWorld(x, y, floor)        -- plan point x, y on Kit.Lifts floor `floor` as a world point, unsnapped:
--                                          -- through the floor's landing (FloorLanding.of: its frame, at its level on
--                                          -- it): the Building's floors on Kit.Building, G on the G hall's frame or the
--                                          -- site's by Kit.Arrival, the Sky Garden on the site's
--   LifeGeo.floorPoint(p, floor)           -- plan point p on Kit.Lifts floor `floor` (floorWorld), snapped
--   LifeGeo.PARK_PAGE                      -- the park's page (SkyGateParkPlan) the park's site comes from, or nil
--                                          -- without it (LifeSkyCar reads its EDGES and JEONGJA_ROUTE)
--   LifeGeo.SITES                          -- the staff sites (StaffSites.of), frozen: the park's from its page
--                                          -- (ServerStorage.DalbitContext's PlaceNames.SkyGateParkPlan) when the place
--                                          -- has it, else none (warned once at load); a page POST or PICKUP outside its
--                                          -- BOX is warned
--   LifeGeo.floorAt(p, levels?) -> string? -- where world point p is: a site's key inside its box (in its frame),
--                                          -- else the floor whose world height (Kit.Npc.FloorLevels, or levels: a
--                                          -- subset of it) is nearest p's height (StaffSites.floorAt)
--   LifeGeo.floorNear(p, band) -> string?  -- floorAt's floor when p's height lies within band of it, else nil
--                                          -- (HouseRules.floorNear)
-- Kit values: Kit.Building, Kit.Lifts.Floors (their landings, FloorLanding), Kit.Npc (FloorLevels, ParkSite);
-- Plan.AVATAR_H.
-- Mirror of studio/npc/LifeGeo.luau in the project folder.
local ServerStorage = game:GetService("ServerStorage")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local M = require("./LifeNames").Module
local StaffSites = require("./StaffSites")

local Kit, Plan, NpcWalk, HouseRules, BuildingFrame = D.Kit, D.Plan, D.NpcWalk, D.HouseRules, D.BuildingFrame
local FloorLanding = D.FloorLanding
local LEVELS = Kit.Npc.FloorLevels
-- each lift floor's landing (its frame and level), once: Kit's frames and Kit.Arrival are fixed at its load
local LANDINGS: { [string]: any } = {}
for key in Kit.Lifts.Floors do
	LANDINGS[key] = FloorLanding.of(Kit, key)
end

-- the staff sites, once: the park's from its page in the context folder, found by the build's place names (the one name
-- of them that table can't give is its own)
type PlaceNamesT = typeof(require(ServerStorage.DalbitBuild.PlaceNames))
-- the park's page, its type from its fixed location (never run)
type ParkPage = typeof(require(ServerStorage.DalbitContext.SkyGateParkPlan))
local NAMES = table.freeze({ PlaceNames = "PlaceNames", Module = "ModuleScript" })
local SITES: { StaffSites.Site } = {}
local PARK_PAGE: ParkPage? = nil
do
	local P = require(ServerStorage:WaitForChild(M.DalbitBuild):WaitForChild(NAMES.PlaceNames)) :: PlaceNamesT
	local context = ServerStorage:FindFirstChild(P.Context)
	local module = if context ~= nil then context:FindFirstChild(P.SkyGateParkPlan) else nil
	if context ~= nil and module ~= nil and module:IsA(NAMES.Module) then
		local page = require(context:WaitForChild(P.SkyGateParkPlan)) :: ParkPage
		PARK_PAGE = page
		local site, outside = StaffSites.of(Kit.Npc.ParkSite, page, BuildingFrame)
		for _, name in outside do
			warn("LifeGeo: the park page's " .. name .. " lies outside its BOX, so it does not read as the park's site")
		end
		table.insert(SITES, site)
	else
		warn("LifeGeo: no " .. P.SkyGateParkPlan .. " in ServerStorage." .. P.Context .. ": the park has no staff site")
	end
	table.freeze(SITES)
end

local LifeGeo = {}

-- plan coordinates of a world point on the Building, and plan components of a world direction (its frame)
local function planOf(v: Vector3): (number, number, number)
	return BuildingFrame.toPlate(Kit.Building, v)
end

local function planVector(v: Vector3): (number, number, number)
	return BuildingFrame.worldVectorToPlate(Kit.Building, v.X, v.Y, v.Z)
end

local function world(x: number, y: number, z: number): Vector3
	return BuildingFrame.toWorld(Kit.Building, x, y, z)
end

local function flat(p: any): any
	return Vector3.new(p.X, 0, p.Z)
end

-- a plate box's corner: plan x, y and z
export type Corner = { X: number, Y: number, Z: number }

local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): (Corner, Corner)
	local lo = { X = math.min(x0, x1), Y = math.min(y0, y1), Z = math.min(z0, z1) }
	local hi = { X = math.max(x0, x1), Y = math.max(y0, y1), Z = math.max(z0, z1) }
	return lo, hi
end

local function within(p: Vector3, lo: Corner, hi: Corner): boolean
	local x, y, z = planOf(p)
	return x >= lo.X and x <= hi.X and y >= lo.Y and y <= hi.Y and z >= lo.Z and z <= hi.Z
end

-- an instance under root by a dotted path ("Core.CoreMain.LiftLobby"), or nil
local function find(root: any, path: string): any
	local node = root
	for _, name in string.split(path, ".") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- a post or a standing place found on the floor from half an avatar above its floor's height: over any plinth or ledge
-- it stands on, under any hood
local SNAP_ABOVE = Plan.AVATAR_H / 2
local function snap(v: any): any
	return NpcWalk.floorUnder(v, SNAP_ABOVE, S.cfg) or v
end

local function floorWorld(x: number, y: number, floor: string): Vector3
	local l = LANDINGS[floor]
	return BuildingFrame.toWorld(l.frame, x, y, l.z)
end

local function floorPoint(p: { number }, floor: string): any
	return snap(floorWorld(p[1], p[2], floor))
end

-- where a world point is: a staff site's key inside its box, else the floor whose world height is nearest its height
-- (each floor's level in its own frame: Kit.Npc.FloorLevels)
local function floorAt(p: Vector3, levels: { [string]: { z: number } }?): string?
	return StaffSites.floorAt(SITES, p.X, p.Y, p.Z, levels or LEVELS, BuildingFrame)
end

local function floorNear(p: Vector3, band: number): string?
	return HouseRules.floorNear(p.Y, LEVELS, band)
end

LifeGeo.planOf = planOf
LifeGeo.planVector = planVector
LifeGeo.world = world
LifeGeo.flat = flat
LifeGeo.box = box
LifeGeo.within = within
LifeGeo.find = find
LifeGeo.SNAP_ABOVE = SNAP_ABOVE
LifeGeo.snap = snap
LifeGeo.floorWorld = floorWorld
LifeGeo.floorPoint = floorPoint
LifeGeo.PARK_PAGE = PARK_PAGE
LifeGeo.SITES = SITES
LifeGeo.floorAt = floorAt
LifeGeo.floorNear = floorNear

return LifeGeo
