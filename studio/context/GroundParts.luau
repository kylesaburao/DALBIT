--!strict
-- Kit's part helpers at street-relative heights, for the ground district's constructors (District and its siblings,
-- Shophouse and its siblings): every z given here is a height above the street, built at world height
-- DistrictPlan.GROUND_Z + z (Kit.Y0 belongs to the building and stays as it is). Plan x and y pass through unchanged.
--
-- Contract (each mirrors the Kit helper it names, with GROUND_Z added to its heights and nothing else changed):
--   GroundParts.Z                                                   the street's world height (DistrictPlan.GROUND_Z)
--   GroundParts.world(x, y, z) -> Vector3                           Kit.world
--   GroundParts.box(parent, name, x0, y0, z0, x1, y1, z1, finish, opts?) -> BasePart        Kit.box
--   GroundParts.boxAt(parent, name, cx, cy, cz, sx, sy, sz, yaw, finish, opts?) -> BasePart  Kit.boxAt
--   GroundParts.cylinder(parent, name, cx, cy, z0, z1, r, finish, opts?) -> BasePart         Kit.cylinder
--   GroundParts.segment(parent, name, x0, y0, z0, x1, y1, z1, w, finish, opts?) -> BasePart  Kit.segment
--   GroundParts.tube(parent, name, x0, y0, z0, x1, y1, z1, r, finish, opts?) -> BasePart     Kit.tube
--   GroundParts.run(parent, name, points, section, finish, opts?) -> { BasePart }            Kit.run, of plan points
--     ({x, y}) in the section's band z0..z1, or of points {x, y, z} with a section in any plane (no z0)
-- A height is added as GROUND_Z + z, so a caller that already holds a world height calls Kit itself.
-- ModuleScript at ServerStorage.DalbitContext.GroundParts. Mirror of studio/context/GroundParts.luau in the project
-- folder.
local BuildRoot = require(script.Parent.BuildRoot)
local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
local DP = require("./DistrictPlan")

-- a Kit finish ({ material, colour }) and a part's options (Kit.finish's opts)
export type Finish = { any }
export type Opts = { [string]: any }
-- a run's section: across (and depth) wide, in the band z0..z1 above the street or in the plane normal to `normal`
export type Section = { across: number, depth: number?, z0: number?, z1: number?, normal: { number }? }

local GroundParts = {}

local GZ: number = DP.GROUND_Z
GroundParts.Z = GZ

function GroundParts.world(x: number, y: number, z: number): Vector3
	return Kit.world(x, y, GZ + z)
end

function GroundParts.box(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	finish: Finish,
	opts: Opts?
): BasePart
	return Kit.box(parent, name, x0, y0, GZ + z0, x1, y1, GZ + z1, finish, opts)
end

function GroundParts.boxAt(
	parent: Instance,
	name: string,
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	yaw: number,
	finish: Finish,
	opts: Opts?
): BasePart
	return Kit.boxAt(parent, name, cx, cy, GZ + cz, sx, sy, sz, yaw, finish, opts)
end

function GroundParts.cylinder(
	parent: Instance,
	name: string,
	cx: number,
	cy: number,
	z0: number,
	z1: number,
	r: number,
	finish: Finish,
	opts: Opts?
): BasePart
	return Kit.cylinder(parent, name, cx, cy, GZ + z0, GZ + z1, r, finish, opts)
end

function GroundParts.segment(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	w: number,
	finish: Finish,
	opts: Opts?
): BasePart
	return Kit.segment(parent, name, x0, y0, GZ + z0, x1, y1, GZ + z1, w, finish, opts)
end

function GroundParts.tube(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	r: number,
	finish: Finish,
	opts: Opts?
): BasePart
	return Kit.tube(parent, name, x0, y0, GZ + z0, x1, y1, GZ + z1, r, finish, opts)
end

function GroundParts.run(
	parent: Instance,
	name: string,
	points: { { number } },
	section: Section,
	finish: Finish,
	opts: Opts?
): { BasePart }
	local sec = table.clone(section)
	local pts = points
	if sec.z0 ~= nil and sec.z1 ~= nil then
		sec.z0, sec.z1 = GZ + sec.z0, GZ + sec.z1
	else
		pts = {}
		for i, q in points do
			pts[i] = { q[1], q[2], GZ + q[3] }
		end
	end
	return Kit.run(parent, name, pts, sec, finish, opts)
end

return table.freeze(GroundParts)
