--!strict
-- The away timer's sweep (brief 31, 6b3): the thin ring round a player's way-back disc starts a full circle and sweeps
-- shut clockwise from twelve o'clock to nothing over the place's hold, counted from the server's away start (the Dine
-- attribute Kit.Food.Place.AwaySinceAttribute, a workspace:GetServerTimeNow() time) so every clock agrees. Pure Luau:
-- no Roblox services, no requires; the times and the hold are passed in (PlaceClient reads them from Dine and Kit).
-- Ring in the world and at the screen edge both draw from these numbers.
--
--   AwayRing.sweep(since, now, hold) -> Sweep: how far the ring has run at server time `now`
--       left    fraction of the ring still showing, 1 (full) to 0 (shut)
--       erased  degrees swept away clockwise from twelve o'clock, 0 to 360 (360 * (1 - left))
--       done    true once the hold has run out (left is 0)
--       A `now` before `since` counts as the start (a clock a hair behind), and a hold of 0 or less is done at once.
--   AwayRing.halves(erased) -> Halves: the UIGradient rotations (degrees) for the two half rings
--       right   the right half's, min(erased, 180)
--       left    the left half's, max(erased, 180)
--
-- How it is drawn (PlaceClient, built-in UI only, no images). The ring is two clipping Frames, one over the right half
-- of the ring's square and one over the left (ClipsDescendants), each holding a full-size circle Frame with no fill and
-- a UIStroke (the ring); a UIGradient on each stroke carries a hard step in its Transparency: invisible up to the
-- gradient's midline, visible beyond it. A gradient's Rotation turns its direction clockwise, so the visible side is the
-- points p with p . (cos r, sin r) > 0 (screen y down). On the right half that is the whole half at r = 0, the half
-- less its top-right quadrant at r = 90 (twelve to three o'clock erased) and nothing at r = 180: the right half erases
-- clockwise from twelve o'clock to six as r runs 0 to 180. On the left half the whole half shows at r = 180, the half
-- less its bottom-left quadrant at r = 270 (six to nine erased) and nothing at r = 360: it erases from six o'clock up to
-- twelve. So each half's rotation is the erased angle clamped to that half (halves).
local AwayRing = {}

export type Sweep = { left: number, erased: number, done: boolean }
export type Halves = { right: number, left: number }

local FULL = 360 -- degrees round
local HALF = FULL / 2

function AwayRing.sweep(since: number, now: number, hold: number): Sweep
	if hold <= 0 then
		return { left = 0, erased = FULL, done = true }
	end
	local ran = math.clamp((now - since) / hold, 0, 1)
	return { left = 1 - ran, erased = FULL * ran, done = ran >= 1 }
end

function AwayRing.halves(erased: number): Halves
	local angle = math.clamp(erased, 0, FULL)
	return { right = math.min(angle, HALF), left = math.max(angle, HALF) }
end

return AwayRing
