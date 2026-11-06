--!strict
-- A swapping DJ's walk along its route's points: the server moves the body by the plan, so nothing fails or gets stuck and
-- the timing is exact (DjSwapRoute.length over the speed). The pure half: no Roblox API, the points and the time passed
-- in. VenueStage's swap adapters move the anchored body each frame to the feet this gives. No module state.
--
--   DjSwapWalk.new(points, from, upto, speed) -> Walk
--       -- a walk from points[from] on to points[upto] at speed studs a second, measured flat as a humanoid's WalkSpeed is;
--       -- a speed of 0 or less arrives on its first step
--   DjSwapWalk.step(walk, dt) -> boolean
--       -- moves on dt seconds: walk.x, y, z the feet (each leg's height runs evenly along its flat run) and walk.yaw the
--       -- way it faces, radians from plan +x, along the leg (held over a leg with no flat run); true once at points[upto]
-- Allocation: new makes the record; step allocates nothing.
-- ModuleScript at ServerScriptService.DalbitClub.DjSwapWalk. Mirror of studio/club/DjSwapWalk.luau in the project folder.
-- Test: studio/club/tests/djswaps.luau.
local DjRotation = require("./DjRotation")

type Point = DjRotation.Point

export type Walk = {
	points: { Point },
	upto: number,
	speed: number,
	leg: number, -- the leg under way ends at points[leg]
	along: number, -- flat studs along it
	x: number,
	y: number,
	z: number,
	yaw: number,
}

local DjSwapWalk = {}

function DjSwapWalk.new(points: { Point }, from: number, upto: number, speed: number): Walk
	local at = points[from]
	return {
		points = points,
		upto = upto,
		speed = speed,
		leg = from + 1,
		along = 0,
		x = at.x,
		y = at.y,
		z = at.z,
		yaw = 0,
	}
end

-- the walk's feet on its leg, a share of the way along, and its yaw when the leg has a flat run
local function put(w: Walk, a: Point, b: Point, run: number, share: number)
	w.x, w.y, w.z = a.x + share * (b.x - a.x), a.y + share * (b.y - a.y), a.z + share * (b.z - a.z)
	if run > 0 then
		w.yaw = math.atan2(b.y - a.y, b.x - a.x)
	end
end

function DjSwapWalk.step(w: Walk, dt: number): boolean
	local points = w.points
	local left = if w.speed > 0 then w.speed * dt else math.huge
	while w.leg <= w.upto do
		local a, b = points[w.leg - 1], points[w.leg]
		local run = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
		local rest = run - w.along
		if left < rest then
			w.along += left
			put(w, a, b, run, w.along / run)
			return false
		end
		left -= rest
		put(w, a, b, run, 1)
		w.leg += 1
		w.along = 0
	end
	return true
end

return table.freeze(DjSwapWalk)
