--!strict
-- Which pedestrians have bodies (phase 5o, the ground pedestrians; brief 15 §1d, the director's call): every walker
-- is a position on the server; it has an R15 body only while a player is near. Pure Luau over plain points, so the
-- offline tests drive it.
--
-- A walker gains a body within inRadius of a player and keeps it out to outRadius (outRadius > inRadius, so one at the
-- edge does not flicker). The runtime sets inRadius past the client's streaming radius, so a body is made where the
-- player's client does not stream it yet and appears the way the district streams in, never in view.
--
--   StreetStream.want(walkers, players, bodied, inRadius, outRadius) -- the set { [k] = true } of walkers (points
--                     { x, y, z }, by index) that should have bodies; players: points; bodied: the set that has them
-- Mirror of studio/streets/StreetStream.luau in the project folder.
local StreetStream = {}

local function near(p: { number }, players: { { number } }, r: number): boolean
	for _, q in players do
		local dx, dy, dz = p[1] - q[1], p[2] - q[2], p[3] - q[3]
		if dx * dx + dy * dy + dz * dz <= r * r then
			return true
		end
	end
	return false
end

function StreetStream.want(
	walkers: { { number } },
	players: { { number } },
	bodied: { [number]: boolean },
	inRadius: number,
	outRadius: number
): { [number]: boolean }
	assert(outRadius > inRadius, "StreetStream.want: outRadius must exceed inRadius")
	local out = {}
	for k, p in walkers do
		if near(p, players, if bodied[k] then outRadius else inRadius) then
			out[k] = true
		end
	end
	return out
end

return StreetStream
