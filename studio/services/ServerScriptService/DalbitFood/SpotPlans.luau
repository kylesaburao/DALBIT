--!strict
-- Where the spots of an Open surface go (brief 70 item 6, F1-17; docs/detail-notes/6b/interfaces.md "6b3" C1): pure
-- arithmetic on flat points and a surface's footprint (Tables.boxOf's Box), driven by SettingSpots and the offline test
-- (tests/spot_plans.luau). No Roblox API and no requires: every size is passed in from Kit by the caller.
--
--   SpotPlans.dish(box, anchor, r, clear) -> Point?, string?
--       the scrap dish's centre on a surface, one per surface: the surface's centre, or, where that is within clear of the
--       anchor (the tablet's foot), slid along the surface's longer side, away from the anchor, to the nearest point
--       clear of it while the dish still lies whole on the surface (r in from its ends). nil and the reason (a string)
--       when the surface has no room for a dish of radius r (a point, a surface narrower than the dish, or no clear
--       spot on its longer side)
--   SpotPlans.flank(box, marker, r, clear) -> Point?, string?   beside the service axis of a reserved top
--   SpotPlans.stand(box, seat, reach) -> Area?
--       a seat's Stand area on a surface: the part of the surface within reach of the seat along each of the surface's
--       axes (a rectangle on the surface's axes); nil when the seat is further than reach past the surface's edge on
--       either axis (or the surface is a point), so a seat far from a surface has none
--   SpotPlans.nearestStand(surfaces, seat, reach) -> Surface?, Area?
--       the surface (a Box and the height of its top) nearest the seat, by the studs from the seat to its edge, among
--       those SpotPlans.stand gives the seat an area on, with that area; nil when none does. The candidates for a seat
--       with no Stand area on its own surface are the bare ledges and rails (Tables.setDownOf)
-- A Box is Tables.boxOf's: its centre (cx, cz), its X axis's flat direction (ax, az) and its half extents (hx, hz). The
-- surface's Z axis is (-az, ax), as the Pivot written from the Box turns it (SettingSpots.open).
local SpotPlans = {}

export type Box = { cx: number, cz: number, ax: number, az: number, hx: number, hz: number }
export type Point = { x: number, z: number }
-- a surface a Stand area can lie on: its footprint and the height of its top
export type Surface = { box: Box, top: number }
-- a rectangle on a surface's axes: its centre (x, z) on the flat, its width w along the surface's X and depth d along Z
export type Area = { x: number, z: number, w: number, d: number }

-- the surface's longer axis: its unit direction (ux, uz) and the half extent along it
local function longer(box: Box): (number, number, number)
	if box.hx >= box.hz then
		return box.ax, box.az, box.hx
	end
	return -box.az, box.ax, box.hz
end

-- the least slide t >= 0 along a unit direction that leaves a point clear of the anchor: w = (wx, wz) is the point less
-- the anchor, wu its component along the direction slid (the sign included), and the point starts within clear
local function clearSlide(wx: number, wz: number, wu: number, clear: number): number
	local disc = wu * wu - (wx * wx + wz * wz) + clear * clear
	return -wu + math.sqrt(math.max(0, disc))
end

function SpotPlans.dish(box: Box, anchor: Point?, r: number, clear: number): (Point?, string?)
	if box.hx < r or box.hz < r then
		return nil, "the surface is narrower than the scrap dish"
	end
	local centre: Point = { x = box.cx, z = box.cz }
	if anchor == nil then
		return centre, nil
	end
	local wx, wz = box.cx - anchor.x, box.cz - anchor.z
	if wx * wx + wz * wz >= clear * clear then
		return centre, nil
	end
	local ux, uz, along = longer(box)
	local wu = wx * ux + wz * uz
	-- away from the anchor (a tie goes along +u): the shorter slide; the other way is longer, so it fits no sooner
	local away = if wu >= 0 then 1 else -1
	local t = clearSlide(wx, wz, away * wu, clear)
	if t > along - r then
		return nil, "no clear spot on the surface for the scrap dish beside the tablet"
	end
	return { x = box.cx + away * t * ux, z = box.cz + away * t * uz }, nil
end

-- The bottle tray and tower stand on opposite ends of the same axis. Keep the dish on the other axis.
function SpotPlans.flank(box: Box, marker: Point, r: number, clear: number): (Point?, string?)
	local dx, dz = marker.x - box.cx, marker.z - box.cz
	local u = dx * box.ax + dz * box.az
	local v = -dx * box.az + dz * box.ax
	local across = math.abs(u) > math.abs(v)
	local ax, az = if across then -box.az else box.ax, if across then box.ax else box.az
	local side = (if across then box.hz else box.hx) - r
	if math.min(box.hx, box.hz) < r then
		return nil, "the dish does not fit beside the service area"
	end
	local x, z = box.cx + ax * side, box.cz + az * side
	if (x - marker.x) ^ 2 + (z - marker.z) ^ 2 < clear ^ 2 then
		return nil, "the tower needs the available space"
	end
	return { x = x, z = z }, nil
end

function SpotPlans.stand(box: Box, seat: Point, reach: number): Area?
	local rx, rz = seat.x - box.cx, seat.z - box.cz
	local su = rx * box.ax + rz * box.az
	local sv = -rx * box.az + rz * box.ax
	local u0, u1 = math.max(-box.hx, su - reach), math.min(box.hx, su + reach)
	local v0, v1 = math.max(-box.hz, sv - reach), math.min(box.hz, sv + reach)
	if u1 <= u0 or v1 <= v0 then
		return nil
	end
	local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
	return {
		x = box.cx + box.ax * mu - box.az * mv,
		z = box.cz + box.az * mu + box.ax * mv,
		w = u1 - u0,
		d = v1 - v0,
	}
end

-- the studs from a point to the surface's edge (0 over it)
local function gapTo(box: Box, seat: Point): number
	local rx, rz = seat.x - box.cx, seat.z - box.cz
	local over = math.max(math.abs(rx * box.ax + rz * box.az) - box.hx, 0)
	local across = math.max(math.abs(-rx * box.az + rz * box.ax) - box.hz, 0)
	return math.sqrt(over * over + across * across)
end

function SpotPlans.nearestStand(surfaces: { Surface }, seat: Point, reach: number): (Surface?, Area?)
	local best: Surface?, bestArea: Area?, bestGap = nil, nil, math.huge
	for _, surface in surfaces do
		local area = SpotPlans.stand(surface.box, seat, reach)
		local gap = gapTo(surface.box, seat)
		if area ~= nil and gap < bestGap then
			best, bestArea, bestGap = surface, area, gap
		end
	end
	return best, bestArea
end

return table.freeze(SpotPlans)
