--!strict
-- The house life's geometry (6b3-L, the Life split): plan coordinates of world points and directions on the Building
-- (the building frame, Kit.Building) and the world points of plan points, plate boxes, an instance by its dotted path,
-- a standing place snapped onto the floor under it, and the floor a world height is on. Owns nothing: the floor snap
-- reads LifeState.cfg (the house's floor exclusions), so it is called only after LifeSetup.init.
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
--   LifeGeo.floorAt(p, levels?) -> string? -- the floor whose world height (Kit.Npc.FloorLevels, or levels: a subset of
--                                          -- it) is nearest world point p's height (HouseRules.floorAt)
--   LifeGeo.floorNear(p, band) -> string?  -- floorAt's floor when p's height lies within band of it, else nil
--                                          -- (HouseRules.floorNear)
-- Kit values: Kit.Building, Kit.Lifts.Floors (their landings, FloorLanding), Kit.Npc.FloorLevels; Plan.AVATAR_H.
-- Mirror of studio/npc/LifeGeo.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any

local Kit, Plan, NpcWalk, HouseRules, BuildingFrame = D.Kit, D.Plan, D.NpcWalk, D.HouseRules, D.BuildingFrame
local FloorLanding = D.FloorLanding
local LEVELS = Kit.Npc.FloorLevels
-- each lift floor's landing (its frame and level), once: Kit's frames and Kit.Arrival are fixed at its load
local LANDINGS: { [string]: any } = {}
for key in Kit.Lifts.Floors do
	LANDINGS[key] = FloorLanding.of(Kit, key)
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

-- the floor whose world height is nearest a world point's (each floor's level in its own frame: Kit.Npc.FloorLevels)
local function floorAt(p: Vector3, levels: { [string]: { z: number } }?): string?
	return HouseRules.floorAt(p.Y, levels or LEVELS)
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
LifeGeo.floorAt = floorAt
LifeGeo.floorNear = floorNear

return LifeGeo
