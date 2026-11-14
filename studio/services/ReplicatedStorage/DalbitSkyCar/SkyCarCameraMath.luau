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
-- Types: Mat.
-- Test: tests/skycar_camera_math.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarCameraMath. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarCameraMath.luau.

export type Mat = { number }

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

return table.freeze(SkyCarCameraMath)
