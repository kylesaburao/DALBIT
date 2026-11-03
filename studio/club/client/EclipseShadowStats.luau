--!strict
-- The shadow run's counts (brief 41 item 12): what EclipseShadow tallies each frame of the show core's output beside
-- today's rig, kept apart from the script so the offline test drives it. Pure Luau, no Roblox API; values passed in.
--   EclipseShadowStats.new(fixtures) -> Stats    one run's counts over the manifest's fixtures, all zero
--   EclipseShadowStats.observe(stats, intents, count, dt)
--     one frame: frames + 1; aimed, the intents this frame with both pan and tilt; and rate, the largest share of a
--     fixture's rate cap any aimed fixture's pan or tilt step used since the last take (|step| / (cap * dt)), over
--     fixtures aimed in the frame before too. A frame of dt 0 or less counts but measures no step.
--   EclipseShadowStats.forget(stats)   drops the poses a step is measured from (a seek, a track change, a pause), so
--                                      the jump to the new place is never read as a move
--   EclipseShadowStats.aimFits(stats, origin, point, throw) -> boolean
--     the world aim point is finite and within throw (relative tolerance AIM_TOLERANCE) of its fixture's origin; a
--     point that isn't counts in badAim
--   EclipseShadowStats.jumped(pos, lastPos, dt, rate, gap) -> boolean
--     the song position moved more than gap seconds off its run (lastPos + dt * rate): a seek or a restart
--   EclipseShadowStats.take(stats) -> number   the rate since the last take, and starts the next window at 0
-- Fields of Stats (this module is their one writer): frames, errors (EclipseShadow adds a failed step), skipped (a
-- step refused with a reason), aimed, badAim, rate.
-- Test: studio/club/tests/show/eclipse_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.EclipseShadowStats. Mirror of studio/club/client/EclipseShadowStats.luau.
local ShowTypes = require("./Show/ShowTypes")

type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent
type Vec3 = ShowTypes.Vec3

-- the share of throw an aim point's distance may exceed it by: rounding in the beam's rotation only
local AIM_TOLERANCE = 1e-6

export type Stats = {
	fixtures: { Fixture },
	frames: number,
	errors: number,
	skipped: number,
	aimed: number,
	badAim: number,
	rate: number,
	-- each fixture's pose last frame, valid where had[i]
	had: { boolean },
	pan: { number },
	tilt: { number },
}

local EclipseShadowStats = {}

local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

function EclipseShadowStats.new(fixtures: { Fixture }): Stats
	local n = #fixtures
	return {
		fixtures = fixtures,
		frames = 0,
		errors = 0,
		skipped = 0,
		aimed = 0,
		badAim = 0,
		rate = 0,
		had = table.create(n, false),
		pan = table.create(n, 0),
		tilt = table.create(n, 0),
	}
end

function EclipseShadowStats.forget(stats: Stats)
	for i in stats.had do
		stats.had[i] = false
	end
end

-- the share of fixture i's caps its step from last frame's pose used
local function stepShare(stats: Stats, i: number, pan: number, tilt: number, dt: number): number
	local limits = stats.fixtures[i].limits
	if not stats.had[i] or dt <= 0 or limits == nil then
		return 0
	end
	local panShare = math.abs(pan - stats.pan[i]) / (limits.panVelocity * dt)
	local tiltShare = math.abs(tilt - stats.tilt[i]) / (limits.tiltVelocity * dt)
	return math.max(panShare, tiltShare)
end

function EclipseShadowStats.observe(stats: Stats, intents: { FixtureIntent }, count: number, dt: number)
	stats.frames += 1
	local aimed = 0
	for i = 1, math.min(count, #stats.fixtures) do
		local intent = intents[i]
		local pan, tilt = intent.pan, intent.tilt
		if pan ~= nil and tilt ~= nil then
			aimed += 1
			stats.rate = math.max(stats.rate, stepShare(stats, i, pan, tilt, dt))
			stats.had[i], stats.pan[i], stats.tilt[i] = true, pan, tilt
		else
			stats.had[i] = false
		end
	end
	stats.aimed = aimed
end

function EclipseShadowStats.aimFits(stats: Stats, origin: Vec3, point: Vec3, throw: number): boolean
	local dx, dy, dz = point.x - origin.x, point.y - origin.y, point.z - origin.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	local fits = finite(d) and d <= throw * (1 + AIM_TOLERANCE)
	if not fits then
		stats.badAim += 1
	end
	return fits
end

function EclipseShadowStats.jumped(pos: number, lastPos: number, dt: number, rate: number, gap: number): boolean
	return math.abs(pos - lastPos - dt * rate) > gap
end

function EclipseShadowStats.take(stats: Stats): number
	local r = stats.rate
	stats.rate = 0
	return r
end

return table.freeze(EclipseShadowStats)
