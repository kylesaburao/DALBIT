--!strict
-- The show core's path-rate check (brief 41 item 5): how fast a head's joints turn to follow a moving target, and how
-- much of a path's size its rate caps allow, so a scene lowers its spread explicitly (reason Downgraded, I12) instead
-- of asking for a path the head can't follow. Used at compile time by BaselineScan and Orbit.
--
-- A rate is measured by a forward difference: the pose at the target (the 2 pi candidate nearest the fixture's rest)
-- and the pose a STEP seconds later along the target's velocity, the second solved nearest the first so a wrap never
-- reads as a turn. A sample whose beam lies within the SINGULAR_COSINE cone of the pan axis is skipped: there the pan
-- rate is unbounded for any path that passes the head's foot point (docs/07 "Periodic bounds and singularities"),
-- and the renderer's caps carry that pass. Unreachable samples are skipped too; the scene reports them per frame.
--
-- API:
--   PathRate.STEP, PathRate.SINGULAR_COSINE                 the difference step (seconds) and the skipped cone
--   PathRate.rates(fixture, rest, point, velocity) -> (number?, number?)
--       |dpan/dt| and |dtilt/dt| (rad/s) following a target at point moving at velocity (units/s); nil when either
--       end is unreachable or the beam is inside the singular cone
--   PathRate.headroom(limits, panRate, tiltRate) -> number
--       min(panVelocity / panRate, tiltVelocity / tiltRate), math.huge for a still path: a path scaled by s turns
--       about s times as fast, so a scale up to headroom * speed share fits the caps the renderer may use (the linear
--       approximation is exact for small paths and documented, not a guarantee near the foot point)
-- Allocates what Aim.aimAt returns. Pure: no Roblox API, no Kit; requires ShowTypes, Aim and Vec.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.PathRate. Mirror of studio/club/client/Show/PathRate.luau.
local ShowTypes = require("./ShowTypes")
local Aim = require("./Aim")
local Vec = require("./Vec")

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose

local PathRate = {}

-- the forward difference's step in seconds: short against any beat, long against rounding
PathRate.STEP = 1e-3
-- |cos tilt| below this is within about 5.7 degrees of the pan axis, where the pan rate is skipped
PathRate.SINGULAR_COSINE = 0.1

function PathRate.rates(fixture: Fixture, rest: RestPose, point: Vec3, velocity: Vec3): (number?, number?)
	local here = Aim.aimAt(fixture, point, rest)
	if not here.ok or math.abs(math.cos(here.value.tilt)) < PathRate.SINGULAR_COSINE then
		return nil, nil
	end
	local there = Aim.aimAt(fixture, Vec.add(point, Vec.scale(velocity, PathRate.STEP)), here.value)
	if not there.ok then
		return nil, nil
	end
	local pan = math.abs(there.value.pan - here.value.pan) / PathRate.STEP
	local tilt = math.abs(there.value.tilt - here.value.tilt) / PathRate.STEP
	return pan, tilt
end

function PathRate.headroom(limits: Limits, panRate: number, tiltRate: number): number
	local room = math.huge
	if panRate > 0 then
		room = math.min(room, limits.panVelocity / panRate)
	end
	if tiltRate > 0 then
		room = math.min(room, limits.tiltVelocity / tiltRate)
	end
	return room
end

return table.freeze(PathRate)
