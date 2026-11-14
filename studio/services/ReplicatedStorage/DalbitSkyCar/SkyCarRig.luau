--!strict
-- The sky car rigs' point maths (brief 68 item 76; docs/detail-notes/68/runtime.md "The cars"): where a point of a rig's
-- part stands at a level, and how a door's gas strut spans its two ends, by SkyCarNames' sign rule (RigOpenDeg and
-- RigRangeDeg are the right-handed turns the motion applies, RigTravel the studs it slides). Pure Luau, no Roblox API,
-- on plain numbers with several returns, so SkyCarMotion calls it each frame a door moves without making a table, and
-- the offline tests check the same maths.
--   SkyCarRig.turn(px, py, pz, ax, ay, az, deg, x, y, z) -> (x, y, z)
--       the point (x, y, z) turned about the axis through (px, py, pz) along (ax, ay, az) by deg degrees,
--       right-handed (as CFrame.fromAxisAngle); the axis need not be unit, and a degenerate one leaves the point
--   SkyCarRig.slide(ax, ay, az, studs, x, y, z) -> (x, y, z)
--       the point moved studs along the axis (made unit; a degenerate one leaves the point)
--   SkyCarRig.span(fx, fy, fz, tx, ty, tz) -> (cx, cy, cz, ux, uy, uz, length)
--       a strut from (fx, fy, fz) to (tx, ty, tz): its centre, the unit direction its length (its X) runs along, from
--       the first end to the second, and its length. Two ends at one point give the direction (1, 0, 0) and length 0
-- Test: tests/skycar_rig.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarRig. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRig.luau.
local SkyCarVec = require("./SkyCarVec")

local SkyCarRig = {}

local function unit(x: number, y: number, z: number): (number, number, number, boolean)
	local n = math.sqrt(x * x + y * y + z * z)
	if n ~= n or n < SkyCarVec.TINY then
		return 0, 0, 0, false
	end
	return x / n, y / n, z / n, true
end

function SkyCarRig.turn(
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	deg: number,
	x: number,
	y: number,
	z: number
): (number, number, number)
	local ux, uy, uz, ok = unit(ax, ay, az)
	if not ok then
		return x, y, z
	end
	local a = math.rad(deg)
	local c, s = math.cos(a), math.sin(a)
	-- Rodrigues: v cos + (u x v) sin + u (u . v)(1 - cos), about the point
	local vx, vy, vz = x - px, y - py, z - pz
	local d = (ux * vx + uy * vy + uz * vz) * (1 - c)
	local cx, cy, cz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	return px + vx * c + cx * s + ux * d, py + vy * c + cy * s + uy * d, pz + vz * c + cz * s + uz * d
end

function SkyCarRig.slide(
	ax: number,
	ay: number,
	az: number,
	studs: number,
	x: number,
	y: number,
	z: number
): (number, number, number)
	local ux, uy, uz = unit(ax, ay, az)
	return x + ux * studs, y + uy * studs, z + uz * studs
end

function SkyCarRig.span(
	fx: number,
	fy: number,
	fz: number,
	tx: number,
	ty: number,
	tz: number
): (number, number, number, number, number, number, number)
	local dx, dy, dz = tx - fx, ty - fy, tz - fz
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	local ux, uy, uz, ok = unit(dx, dy, dz)
	if not ok then
		ux, uy, uz = 1, 0, 0
	end
	return (fx + tx) / 2, (fy + ty) / 2, (fz + tz) / 2, ux, uy, uz, length
end

return table.freeze(SkyCarRig)
