--!strict
-- A lift floor's landing (brief 66, docs/detail-notes/66/move-plan.md section 7: a landing frame per floor): the frame
-- the floor stands on and its finished floor's level on it, with the world points, heights and rides that follow.
-- Owned by gust-sky (studio/build). Kit holds the data (Kit.Lifts.Floors[key].frame, a Kit.FRAME name, and .level, a
-- plate z; Kit.Frames, the frames by name); this module derives every world value from it, so nothing world-placed is
-- computed at Kit's load. The Building's floors stand on Kit.Building, the street's on Kit.GroundHall or Kit.Site by
-- Kit.Arrival, the Sky Garden's and every tower bank's on Kit.Site.
--
-- A Landing is { frame: BuildingFrame.Frame, z: number }: a floor's point at plate (x, y), dz over its floor, stands at
-- BuildingFrame.plateToWorld(frame, x, y, z + dz). Its height is its floor's world Y, frame.y0 + z: two floors on
-- different frames compare by height, never by z.
--
-- API (numbers in, numbers out, unless it says Vector3 or CFrame, built only when called):
--   FloorLanding.of(kit, key): Landing                       Kit.Lifts.Floors[key]'s landing (an error for a key Kit
--                                                            does not have, or a frame name Kit.Frames does not)
--   FloorLanding.site(kit, z): Landing                       a floor on the site at level z (a tower bank's)
--   FloorLanding.height(l): number                           its floor's world Y
--   FloorLanding.sameTurn(a, b): boolean                     whether the two frames differ at most in y0, so a ride
--                                                            between them is a straight rise of height(b) - height(a)
--   FloorLanding.carry(a, b, wx, wy, wz, yaw): (wx, wy, wz, yaw)
--                                                            a world point and a world yaw (degrees about +Y) on a's
--                                                            floor carried to b's: the same plate point and plate yaw,
--                                                            the same height over the floor (a ride's move)
--   FloorLanding.cframe(l, constructionY0): CFrame           the CFrame taking construction space with this floor at
--                                                            plate z = 0 onto the world: cframe(l, Y0) * Kit.world(x,
--                                                            y, dz) is the floor's point at plate (x, y), dz over it.
--                                                            A ride's move is cframe(b, Y0) * cframe(a, Y0):Inverse()
--   FloorLanding.teleport(l, t): (Vector3, Vector3)          the staff landing (t: Kit.Lifts.Teleport, { x, y, toward
--                                                            }) on this floor and the world direction it faces, toward
--                                                            along plate x turned by the frame
-- Values: none of its own. Pure Luau apart from cframe and teleport.
-- ModuleScript at ServerStorage.DalbitBuild.FloorLanding (Kit's sibling). Mirror of studio/build/FloorLanding.luau in
-- the project folder. Tested offline by studio/build/tests/floor_landing.luau.
local BuildingFrame = require("./BuildingFrame")

type Frame = BuildingFrame.Frame

export type Landing = { frame: Frame, z: number }
-- the Kit pieces read here: each floor's frame name and level, and the frames by name
export type FloorData = { frame: string, level: number }
export type KitData = { Lifts: { Floors: { [string]: FloorData } }, Frames: { [string]: Frame }, Site: Frame }
-- the staff landing's plan point and the way it faces along plate x (Kit.Lifts.Teleport)
export type Teleport = { x: number, y: number, toward: number }

local MODULE = "FloorLanding: "

local FloorLanding = {}

function FloorLanding.of(kit: KitData, key: string): Landing
	local f = kit.Lifts.Floors[key]
	assert(f ~= nil, MODULE .. "Kit.Lifts.Floors has no floor " .. key)
	local frame = kit.Frames[f.frame]
	assert(frame ~= nil, MODULE .. "floor " .. key .. " names no frame of Kit.Frames: " .. tostring(f.frame))
	return { frame = frame, z = f.level }
end

function FloorLanding.site(kit: KitData, z: number): Landing
	return { frame = kit.Site, z = z }
end

function FloorLanding.height(l: Landing): number
	return l.frame.y0 + l.z
end

function FloorLanding.sameTurn(a: Landing, b: Landing): boolean
	local f, g = a.frame, b.frame
	return f.plateX == g.plateX
		and f.plateY == g.plateY
		and f.siteX == g.siteX
		and f.siteY == g.siteY
		and f.yaw == g.yaw
end

function FloorLanding.carry(
	a: Landing,
	b: Landing,
	wx: number,
	wy: number,
	wz: number,
	yaw: number
): (number, number, number, number)
	local x, y, z = BuildingFrame.worldToPlate(a.frame, wx, wy, wz)
	local px, py, pz = BuildingFrame.plateToWorld(b.frame, x, y, z - a.z + b.z)
	return px, py, pz, yaw - a.frame.yaw + b.frame.yaw
end

function FloorLanding.cframe(l: Landing, constructionY0: number): CFrame
	return BuildingFrame.cframe(l.frame, constructionY0) * CFrame.new(0, l.z, 0)
end

function FloorLanding.teleport(l: Landing, t: Teleport): (Vector3, Vector3)
	return BuildingFrame.toWorld(l.frame, t.x, t.y, l.z), BuildingFrame.toWorldVector(l.frame, t.toward, 0, 0)
end

return table.freeze(FloorLanding)
