--!strict
-- The hall DJ booth's way on and off (brief 66 answer 25): the booth's plinth strip, where the DJ's post stands, is off
-- the navmesh on the turned Building, so a walk to or from a post on it goes by scripted hops (a Walk want's path and
-- hops, LifeWalk.followRoute) between a stand on the open hall floor and the post. Pure: Plan's values passed in, plan
-- points out ({ x, y, z }, z the plan height: the hall floor's Z_MAIN, the plinth's top Z_MAIN + DJ_PLINTH, as Build
-- lays the booth).
--
-- The booth (Plan): the plinth DJ_BASE, the console DJ_CONSOLE on its hall (north) side, the strip the plinth south of
-- the console, and a speaker slab DJ_SPEAKERS at each end with a slot of open floor between it and the plinth. A slot
-- opens to the hall at its mouth, north of the speaker and the console both.
--
--   DjWay.inward(plan, post, toward, inset) -> Way? -- the way in to post (plan x, y) when it stands on the strip, else
--                                     -- nil: the stand (inset north of the slot's mouth, on the slot's centre line;
--                                     -- walked), then hops to the mouth, into the slot on the post's row, up onto the
--                                     -- strip (as far past the plinth's edge as the slot's middle is short of it) and
--                                     -- along to the post. Of the two slots, the one with the shorter way from toward
--                                     -- (the walk's other end, plan x, y): the stand from toward plus the strip to post;
--                                     -- a tie takes the first of DJ_SPEAKERS
--   DjWay.outward(way) -> Way         -- the way out from the post: inward's points reversed, from the one after the
--                                     -- post to the stand, every one a hop
-- A Way is { points, hops }: hops the set of points' indices reached by a scripted hop, the rest walked.
-- Mirror of studio/npc/DjWay.luau in the project folder.

export type Point = { number }
export type Way = { points: { Point }, hops: { [number]: boolean } }
export type BoothPlan = {
	DJ_BASE: { number },
	DJ_CONSOLE: { number },
	DJ_SPEAKERS: { { number } },
	DJ_PLINTH: number,
	Z_MAIN: number,
}

local DjWay = {}

-- the slot beside speaker s: its x span between the speaker's inner face and the plinth's end facing it
local function slotSpan(base: { number }, s: { number }): (number, number, number)
	if s[3] <= base[1] then
		return s[3], base[1], base[1]
	end
	return base[3], s[1], base[3]
end

local function onStrip(plan: BoothPlan, post: { number }): boolean
	local b = plan.DJ_BASE
	return post[1] >= b[1] and post[1] <= b[3] and post[2] >= b[2] and post[2] <= plan.DJ_CONSOLE[2]
end

-- the inward way through the slot beside speaker s, and its length's two open parts (toward to the stand, the strip)
local function through(
	plan: BoothPlan,
	s: { number },
	post: { number },
	toward: { number },
	inset: number
): (Way, number)
	local base = plan.DJ_BASE
	local x0, x1, edge = slotSpan(base, s)
	local mid = (x0 + x1) / 2
	local onto = edge + (edge - mid)
	local mouth = math.max(s[4], base[4])
	local floor, top = plan.Z_MAIN, plan.Z_MAIN + plan.DJ_PLINTH
	local row = post[2]
	local points: { Point } = {
		{ mid, mouth + inset, floor },
		{ mid, mouth, floor },
		{ mid, row, floor },
		{ onto, row, top },
		{ post[1], post[2], top },
	}
	local stand = points[1]
	local cost = math.sqrt((stand[1] - toward[1]) ^ 2 + (stand[2] - toward[2]) ^ 2) + math.abs(post[1] - onto)
	local hops: { [number]: boolean } = {}
	for i = 2, #points do
		hops[i] = true
	end
	return { points = points, hops = hops }, cost
end

function DjWay.inward(plan: BoothPlan, post: { number }, toward: { number }, inset: number): Way?
	if not onStrip(plan, post) then
		return nil
	end
	local best: Way?, least = nil, math.huge
	for _, s in plan.DJ_SPEAKERS do
		local way, cost = through(plan, s, post, toward, inset)
		if cost < least then
			best, least = way, cost
		end
	end
	return best
end

function DjWay.outward(way: Way): Way
	local points: { Point } = {}
	local hops: { [number]: boolean } = {}
	for i = #way.points - 1, 1, -1 do
		table.insert(points, way.points[i])
		hops[#points] = true
	end
	return { points = points, hops = hops }
end

return table.freeze(DjWay)
