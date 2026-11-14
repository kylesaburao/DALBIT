--!strict
-- The sky car camera's rotation (brief 68 items 54 and 57; docs/detail-notes/68/runtime.md "The camera"): which rotation
-- SkyCarCamera lays on the camera about its focus, as plain numbers, so the offline test drives it. Pure Luau, no Roblox
-- API. A Mat is a rotation's nine numbers row by row (R00, R01, R02, R10, ... R22), the order CFrame:GetComponents gives
-- them after the position; each function writes the caller's `out` and allocates nothing, so the glue calls it per frame.
--   SkyCarCameraMath.new() -> Mat                      the identity, a record for the caller to keep
--   SkyCarCameraMath.relative(now, sit, out)           out = now * sit^T: the car's turn since the rider sat, so the
--                                                      camera takes the car's motion from that moment and never jumps
--                                                      at the sit
--   SkyCarCameraMath.level(m, out)                     out = the turn about the world's up that gives m's heading: the
--                                                      heading of m's look (-Z), made flat; where that is vertical, the
--                                                      heading of its right (+X). REDUCE MOTION's rotation (item 57: the
--                                                      horizon stays level, the camera still turns with the car), and
--                                                      the part of the last rotation kept when the rider leaves the seat
--   SkyCarCameraMath.set(out, src)                     copies src into out
-- The pilot's chase view (brief 69 items 19 and 68) works in the chase frame: its origin the hull box's centre, +Y up,
-- -Z the pilot's facing (the way the car flies, item 29) and +Z behind, turned only about +Y (level):
--   SkyCarCameraMath.heading(lookX, lookZ, sign) -> number   the chase frame's turn about +Y (radians; CFrame.Angles(0,
--                                                      h, 0)'s look is (-sin h, 0, -cos h)) for Root's look and the
--                                                      pilot's bench sign (+1 facing Root's look, -1 the other way)
--   SkyCarCameraMath.ease(from, to, dt, ease) -> number   a heading eased toward another with the time constant ease
--                                                      (seconds; 0 snaps), the short way round
--   SkyCarCameraMath.seat(zoom, cfg) -> boolean         the player's zoom (studs from the camera to its focus) is in
--                                                      to the seat view: under cfg.SeatZoom
--   SkyCarCameraMath.chase(hull, tx, ty, tz, zoom, pitch, cfg) -> (x, y, z)   the camera's point in the chase frame,
--                                                      looking at the target (tx, ty, tz): zoom studs back from it at
--                                                      the player's pitch (radians, + looking down) held within
--                                                      cfg.LookDownMin and LookDownMax (degrees), then raised to at least
--                                                      cfg.OverHull over the hull's top as the most lean (hull.tilt) can
--                                                      lift it, and moved back to at least the hull's half-length plus
--                                                      cfg.BehindHull behind its rear bound. So for any zoom, pitch and
--                                                      lean the camera is above the hull's box and behind it, never
--                                                      inside or under it
-- Types: Mat, Hull, ChaseConfig.
-- Test: tests/skycar_camera_math.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarCameraMath. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarCameraMath.luau.

export type Mat = { number }
-- the hull's box's half extents in studs (length along the pilot's facing, width across, height up) and the most it
-- leans (radians, pitch or roll)
export type Hull = { length: number, width: number, height: number, tilt: number }
-- Kit.SkyCar.ChaseView's: studs and degrees as above; HeadingEase (seconds) is the glue's heading ease
export type ChaseConfig = {
	BehindHull: number,
	OverHull: number,
	LookDownMin: number,
	LookDownMax: number,
	SeatZoom: number,
	HeadingEase: number,
}

-- a flat heading shorter than this has no direction: its vector is (nearly) vertical
local TINY = 1e-9

local SkyCarCameraMath = {}

function SkyCarCameraMath.new(): Mat
	return { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
end

function SkyCarCameraMath.set(out: Mat, src: Mat)
	for i = 1, 9 do
		out[i] = src[i]
	end
end

function SkyCarCameraMath.relative(now: Mat, sit: Mat, out: Mat)
	-- out[r][c] = sum_k now[r][k] * sit[c][k] (sit transposed)
	for r = 0, 2 do
		local a, b, c = now[r * 3 + 1], now[r * 3 + 2], now[r * 3 + 3]
		for col = 0, 2 do
			out[r * 3 + col + 1] = a * sit[col * 3 + 1] + b * sit[col * 3 + 2] + c * sit[col * 3 + 3]
		end
	end
end

function SkyCarCameraMath.level(m: Mat, out: Mat)
	-- the yaw turn by t about +Y is [[cos t, 0, sin t], [0, 1, 0], [-sin t, 0, cos t]]: its look (-Z) is
	-- (-sin t, 0, -cos t) and its right (+X) is (cos t, 0, -sin t)
	local s, c = m[3], m[9]
	local n = math.sqrt(s * s + c * c)
	if n < TINY then
		s, c = -m[7], m[1]
		n = math.sqrt(s * s + c * c)
	end
	if n < TINY then
		s, c, n = 0, 1, 1
	end
	s, c = s / n, c / n
	out[1], out[2], out[3] = c, 0, s
	out[4], out[5], out[6] = 0, 1, 0
	out[7], out[8], out[9] = -s, 0, c
end

function SkyCarCameraMath.heading(lookX: number, lookZ: number, sign: number): number
	return math.atan2(-lookX * sign, -lookZ * sign)
end

function SkyCarCameraMath.ease(from: number, to: number, dt: number, ease: number): number
	-- the difference the short way round, in [-pi, pi)
	local d = (to - from + math.pi) % (2 * math.pi) - math.pi
	if ease <= 0 then
		return from + d
	end
	return from + d * (1 - math.exp(-dt / ease))
end

function SkyCarCameraMath.seat(zoom: number, cfg: ChaseConfig): boolean
	return zoom < cfg.SeatZoom
end

function SkyCarCameraMath.chase(
	hull: Hull,
	tx: number,
	ty: number,
	tz: number,
	zoom: number,
	pitch: number,
	cfg: ChaseConfig
): (number, number, number)
	local p = math.clamp(pitch, math.rad(cfg.LookDownMin), math.rad(math.max(cfg.LookDownMin, cfg.LookDownMax)))
	local d = math.max(zoom, 0)
	-- the box's top as the most lean lifts its corners: a turn by tilt raises a corner by at most its reach times sin
	local top = hull.height + (hull.length + hull.width) * math.sin(math.abs(hull.tilt)) + math.max(cfg.OverHull, 0)
	local back = 2 * hull.length + math.max(cfg.BehindHull, 0)
	return tx, math.max(ty + d * math.sin(p), top), math.max(tz + d * math.cos(p), back)
end

return table.freeze(SkyCarCameraMath)
