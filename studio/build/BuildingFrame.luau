--!strict
-- The building frame (docs/detail-notes/66/move-plan.md section 8, "The frame"): where the Building's plate stands on
-- the site. Owned by gust-sky (studio/build). Kit names the live frame (Kit.Building, plain data: Kit requires no
-- module but Plan and KitPalette, so its offline loaders need nothing new); a script converts by requiring this module
-- beside the Kit it reads and passing Kit.Building in.
--
-- Three spaces:
-- - plate: the plan's own terms (x east, y north, z up from the lower finished floor, plan z = 0), as Plan.luau and
--   the constructors give them;
-- - construction: the space the Build constructs in, Kit.world's (x, Kit.Y0 + z, -y) with Kit.Y0 its height datum;
-- - world: where the finished Building stands, the construction space carried by the frame (Build's last step,
--   Build/OnFrame.luau).
--
-- A Frame is plain numbers, so it is safe to build and read where Vector3 and CFrame are stubs (Kit loads offline
-- behind studio/npc/tests/kit.luau's stand-ins):
--   plateX, plateY  the plate point (plan x, y) that stands on the site point
--   siteX, siteY    that site point, in the site's plan terms (Kit.world's x and y: world X = x, world Z = -y)
--   yaw             degrees in plan terms, counter-clockwise from plan +x toward plan +y (Kit.yaw's convention), so a
--                   positive yaw is a positive turn about world +Y
--   y0              the world height of plate z = 0
-- A plate point (x, y, z) stands at world (x', y0 + z, -y') with, for c, s the cosine and sine of the yaw,
--   x' = siteX + c (x - plateX) - s (y - plateY),   y' = siteY + s (x - plateX) + c (y - plateY).
-- At the identity frame (every field 0) each conversion is exact: x - 0, 1 * x and x - 0 * y give x back, so the
-- numbers equal Kit.world's; only the sign of a zero can differ (0 + -0 is 0), which no caller sees, since
-- Snapshot writes -0 as 0 and -0 == 0.
--
-- API (f a Frame; numbers in, numbers out, unless it says Vector3 or CFrame, which are built only when called):
--   BuildingFrame.isIdentity(f): boolean                          every field 0: nothing moves
--   BuildingFrame.yawRadians(f): number                           the turn about world +Y
--   BuildingFrame.plateToWorld(f, x, y, z): (wx, wy, wz)          a plate point's world point
--   BuildingFrame.worldToPlate(f, wx, wy, wz): (x, y, z)          its exact inverse
--   BuildingFrame.plateVectorToWorld(f, x, y, z): (wx, wy, wz)    a plate direction's world direction (no translation)
--   BuildingFrame.worldVectorToPlate(f, wx, wy, wz): (x, y, z)    its inverse
--   BuildingFrame.worldYawToPlate(f, deg): number                 a world yaw about +Y (an Orientation's Y, degrees)
--                                                                 less the frame's yaw, brought back into [-180, 180]
--                                                                 by at most one turn (180 and -180 stay as they are)
--   BuildingFrame.toWorld(f, x, y, z): Vector3                    plateToWorld as a Vector3
--   BuildingFrame.toWorldVector(f, x, y, z): Vector3              plateVectorToWorld as a Vector3
--   BuildingFrame.toPlate(f, p: Vector3): (x, y, z)               worldToPlate of a Vector3
--   BuildingFrame.cframe(f, constructionY0): CFrame               the CFrame taking construction space (datum
--                                                                 constructionY0, which is Kit.Y0) onto the frame:
--                                                                 F * Kit.world(x, y, z) == toWorld(f, x, y, z)
--   BuildingFrame.setModel(f, constructionY0, model)              a model built at run time in construction space (with
--                                                                 Kit's part helpers) set on the frame once:
--                                                                 model:PivotTo(cframe(f, constructionY0) *
--                                                                 model:GetPivot()); at the identity frame it returns at
--                                                                 once and touches nothing. A model placed relative to a
--                                                                 built part needs no call: the part stands on the frame
-- Values: none of its own; the live frame is Kit.Building. Pure Luau apart from the three Vector3/CFrame builders and
-- setModel.
-- ModuleScript at ServerStorage.DalbitBuild.BuildingFrame (Kit's sibling) and, for the clients,
-- ReplicatedStorage.DalbitShared.BuildingFrame. Mirror of studio/build/BuildingFrame.luau in the project folder.
-- Tested offline by studio/build/tests/building_frame.luau.

export type Frame = {
	plateX: number,
	plateY: number,
	siteX: number,
	siteY: number,
	yaw: number,
	y0: number,
}

local HALF_TURN = 180
local FULL_TURN = 360

local BuildingFrame = {}

function BuildingFrame.isIdentity(f: Frame): boolean
	return f.plateX == 0 and f.plateY == 0 and f.siteX == 0 and f.siteY == 0 and f.yaw == 0 and f.y0 == 0
end

function BuildingFrame.yawRadians(f: Frame): number
	return math.rad(f.yaw)
end

-- A plate direction (dx, dy) turned by the frame's yaw, in plan terms.
local function turn(f: Frame, dx: number, dy: number): (number, number)
	local r = math.rad(f.yaw)
	local c, s = math.cos(r), math.sin(r)
	return c * dx - s * dy, s * dx + c * dy
end

-- A plan-terms direction (dx, dy) turned back by the frame's yaw.
local function unturn(f: Frame, dx: number, dy: number): (number, number)
	local r = math.rad(f.yaw)
	local c, s = math.cos(r), math.sin(r)
	return c * dx + s * dy, c * dy - s * dx
end

function BuildingFrame.plateToWorld(f: Frame, x: number, y: number, z: number): (number, number, number)
	local tx, ty = turn(f, x - f.plateX, y - f.plateY)
	return f.siteX + tx, f.y0 + z, -(f.siteY + ty)
end

function BuildingFrame.worldToPlate(f: Frame, wx: number, wy: number, wz: number): (number, number, number)
	local dx, dy = unturn(f, wx - f.siteX, -wz - f.siteY)
	return f.plateX + dx, f.plateY + dy, wy - f.y0
end

function BuildingFrame.plateVectorToWorld(f: Frame, x: number, y: number, z: number): (number, number, number)
	local tx, ty = turn(f, x, y)
	return tx, z, -ty
end

function BuildingFrame.worldVectorToPlate(f: Frame, wx: number, wy: number, wz: number): (number, number, number)
	local dx, dy = unturn(f, wx, -wz)
	return dx, dy, wy
end

function BuildingFrame.worldYawToPlate(f: Frame, deg: number): number
	local d = deg - f.yaw
	if d > HALF_TURN then
		return d - FULL_TURN
	elseif d < -HALF_TURN then
		return d + FULL_TURN
	end
	return d
end

function BuildingFrame.toWorld(f: Frame, x: number, y: number, z: number): Vector3
	return Vector3.new(BuildingFrame.plateToWorld(f, x, y, z))
end

function BuildingFrame.toWorldVector(f: Frame, x: number, y: number, z: number): Vector3
	return Vector3.new(BuildingFrame.plateVectorToWorld(f, x, y, z))
end

function BuildingFrame.toPlate(f: Frame, p: Vector3): (number, number, number)
	return BuildingFrame.worldToPlate(f, p.X, p.Y, p.Z)
end

function BuildingFrame.cframe(f: Frame, constructionY0: number): CFrame
	return CFrame.new(f.siteX, f.y0, -f.siteY)
		* CFrame.Angles(0, BuildingFrame.yawRadians(f), 0)
		* CFrame.new(-f.plateX, -constructionY0, f.plateY)
end

function BuildingFrame.setModel(f: Frame, constructionY0: number, model: Model)
	if BuildingFrame.isIdentity(f) then
		return
	end
	model:PivotTo(BuildingFrame.cframe(f, constructionY0) * model:GetPivot())
end

return table.freeze(BuildingFrame)
