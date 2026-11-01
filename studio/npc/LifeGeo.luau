--!strict
-- The house life's geometry (6b3-L, the Life split): plan coordinates of world points (Kit.world's axes), boxes, an
-- instance by its dotted path, and a standing place snapped onto the floor under it. Owns nothing: the floor snap
-- reads LifeState.cfg (the house's floor exclusions), so it is called only after LifeSetup.init.
--
--   LifeGeo.ORIGIN, EAST, NORTH, UP        -- Kit.world's origin and its plan axes as world vectors
--   LifeGeo.planOf(v) -> x, y, z           -- plan coordinates of a world point
--   LifeGeo.flat(p) -> Vector3             -- p on the horizontal plane (Y 0)
--   LifeGeo.box(x0, y0, z0, x1, y1, z1)    -- a plan box's world min and max corners
--   LifeGeo.within(p, lo, hi) -> boolean   -- p inside the world box lo..hi
--   LifeGeo.find(root, path)               -- an instance under root by a dotted path ("Core.CoreMain.LiftLobby"), or nil
--   LifeGeo.SNAP_ABOVE                     -- how far above a place the floor is looked for (half an avatar)
--   LifeGeo.snap(v)                        -- the floor point under v (NpcWalk.floorUnder from SNAP_ABOVE), else v
--   LifeGeo.floorPoint(p, floor)           -- plan point p on Kit.Lifts floor `floor`, snapped
--   LifeGeo.floorAt(p) -> string?          -- the Kit.Lifts floor nearest a world point's height
-- Kit values: Kit.world, Kit.Lifts.Floors; Plan.AVATAR_H.
-- Mirror of studio/npc/LifeGeo.luau in the project folder.
local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any

local Kit, Plan, NpcWalk, HouseRules = D.Kit, D.Plan, D.NpcWalk, D.HouseRules
local FLOORS = Kit.Lifts.Floors

local LifeGeo = {}

-- plan coordinates of a world point (Kit.world's axes)
local ORIGIN = Kit.world(0, 0, 0)
local EAST, NORTH, UP = Kit.world(1, 0, 0) - ORIGIN, Kit.world(0, 1, 0) - ORIGIN, Kit.world(0, 0, 1) - ORIGIN
local function planOf(v: any): (number, number, number)
	local d = v - ORIGIN
	return d:Dot(EAST), d:Dot(NORTH), d:Dot(UP)
end

local function flat(p: any): any
	return Vector3.new(p.X, 0, p.Z)
end

local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): (any, any)
	local a, b = Kit.world(x0, y0, z0), Kit.world(x1, y1, z1)
	return a:Min(b), a:Max(b)
end

local function within(p: any, lo: any, hi: any): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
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

local function floorPoint(p: { number }, floor: string): any
	return snap(Kit.world(p[1], p[2], FLOORS[floor].z))
end

-- the Kit.Lifts floor nearest a world point's height
local function floorAt(p: any): string?
	local _, _, z = planOf(p)
	return HouseRules.floorAt(z, FLOORS)
end

LifeGeo.ORIGIN, LifeGeo.EAST, LifeGeo.NORTH, LifeGeo.UP = ORIGIN, EAST, NORTH, UP
LifeGeo.planOf = planOf
LifeGeo.flat = flat
LifeGeo.box = box
LifeGeo.within = within
LifeGeo.find = find
LifeGeo.SNAP_ABOVE = SNAP_ABOVE
LifeGeo.snap = snap
LifeGeo.floorPoint = floorPoint
LifeGeo.floorAt = floorAt

return LifeGeo
