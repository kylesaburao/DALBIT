--!strict
-- Oriented physical top in plate coordinates. Prefer the seat's BarRules spot,
-- then the free point closest to the diner or tablet on a bounded lattice.
local Reservations = require("./BarReservations")
type Spot = Reservations.Spot
export type Top = {
	x: number,
	y: number,
	z: number,
	ax: number,
	ay: number,
	hx: number,
	hy: number,
}
type Point = { x: number, y: number }
local BarSpace = {}

function BarSpace.clear(spot: Spot, taken: { Spot }): boolean
	for _, other in taken do
		local dx = math.max(0, math.abs(spot.x - other.x) - (other.hx or 0))
		local dy = math.max(0, math.abs(spot.y - other.y) - (other.hy or 0))
		if dx ^ 2 + dy ^ 2 < (spot.r + other.r) ^ 2 then
			return false
		end
	end
	return true
end

function BarSpace.inside(top: Top, spot: Spot): boolean
	local x, y = spot.x - top.x, spot.y - top.y
	return math.abs(x * top.ax + y * top.ay) + spot.r <= top.hx and math.abs(y * top.ax - x * top.ay) + spot.r <= top.hy
end

function BarSpace.find(top: Top, origin: Point, r: number, yaw: number, step: number, taken: { Spot }): Spot?
	local w, h = top.hx - r, top.hy - r
	if w < 0 or h < 0 then
		return nil
	end
	local best: Spot? = nil
	local distance = math.huge
	local nx, ny = math.ceil(w / step), math.ceil(h / step)
	local candidate: Spot = { x = 0, y = 0, z = top.z, yaw = yaw, r = r }
	for i = -nx, nx do
		local u = i * w / math.max(1, nx)
		for j = -ny, ny do
			local v = j * h / math.max(1, ny)
			candidate.x = top.x + u * top.ax - v * top.ay
			candidate.y = top.y + u * top.ay + v * top.ax
			local d = (candidate.x - origin.x) ^ 2 + (candidate.y - origin.y) ^ 2
			if d < distance and BarSpace.clear(candidate, taken) then
				best = table.clone(candidate)
				distance = d
			end
		end
	end
	return best
end

return BarSpace
