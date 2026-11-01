--!strict
-- The lift ride's camera rumble (phase 5o; docs/detail-notes/5o/lifts.md): pure Luau, plain numbers, so LiftClient
-- draws it and the offline tests (studio/lifts/tests/rumble.luau) drive it. Three parts over a ride of length d
-- seconds, at t seconds since its start (the car's RideT0 on the server clock):
--   the jolt     as the car departs, after the doors shut: a dip and rebound of JoltCycles, dying out over JoltTime;
--   the rumble   through the ride: smoothed noise (math.noise, RumbleFreq cells a second) on x, y and the roll,
--                rising over RampIn from the start and fading over RampOut to the end, as the hum; its strength is
--                d / RideFar of full (at most full), so a far ride rumbles more than the short 150 and 151 hop;
--   the settle   a single soft dip over the last SettleTime before the doors open.
-- Each part is 0 at its window's ends and the whole is 0 before the start and from the end on, so nothing jumps and the
-- PivotTo at the ride's end moves an unshaken camera. Values are Kit.Lifts.Rumble's (and RideFar), by those names.
-- ModuleScript at ReplicatedStorage.DalbitLifts.Rumble. Mirror of studio/lifts/client/Rumble.luau in the project folder.
local Rumble = {}

-- Kit.Lifts.Rumble's values and RideFar, by those names
export type Params = {
	JoltTime: number,
	JoltCycles: number,
	JoltMove: number,
	JoltRoll: number,
	RampIn: number,
	RampOut: number,
	RideFar: number,
	RumbleFreq: number,
	RumbleMove: number,
	RumbleRoll: number,
	SettleTime: number,
	SettleMove: number,
	SettleRoll: number,
}

-- 0 at u <= 0 rising smoothly to 1 at u >= 1, flat at both ends
local function ease(u: number): number
	return (1 - math.cos(math.pi * math.clamp(u, 0, 1))) / 2
end

-- noise track k at time s: smooth, within -1..1 (math.noise runs about -0.5..0.5). Each track runs midway between
-- two lattice rows (on a row the noise is 0), two rows from the next track's, so no two share a row
local function track(s: number, k: number): number
	return math.clamp(2 * math.noise(s, 2 * k + 1 / 2), -1, 1)
end

-- the camera's offset in its own frame at t seconds into a ride of d seconds: x right, y up (studs), and the roll about
-- the view (radians)
function Rumble.at(t: number, d: number, p: Params): (number, number, number)
	if t <= 0 or t >= d then
		return 0, 0, 0
	end
	local x, y, roll = 0, 0, 0
	-- the jolt: a sine of JoltCycles under a falling ease, 0 at its start and its end
	local u = t / p.JoltTime
	if u < 1 then
		local w = (1 - ease(u)) * math.sin(2 * math.pi * p.JoltCycles * u)
		y -= p.JoltMove * w
		roll += math.rad(p.JoltRoll) * w
	end
	-- the rumble: the ramps' product times the ride's share of a far ride
	local k = ease(t / p.RampIn) * ease((d - t) / p.RampOut) * math.min(d / p.RideFar, 1)
	if k > 0 then
		local s = t * p.RumbleFreq
		x += p.RumbleMove * k * track(s, 0)
		y += p.RumbleMove * k * track(s, 1)
		roll += math.rad(p.RumbleRoll) * k * track(s, 2)
	end
	-- the settle: one dip, eased in and out, ending at the ride's end
	local v = (t - (d - p.SettleTime)) / p.SettleTime
	if v > 0 then
		local w = (1 - math.cos(2 * math.pi * v)) / 2
		y -= p.SettleMove * w
		roll += math.rad(p.SettleRoll) * w
	end
	return x, y, roll
end

return Rumble
