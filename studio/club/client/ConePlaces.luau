--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the cones' places round the rig, the pure half of RaveRig's cone layout, so
-- the offline tests (studio/club/tests/coneplaces.luau) drive it. The cones are the moving heads (each at its tilt
-- pivot) and the pars (each at its lens), given as plain points in the plate's terms (x and y in plan, z up; the caller
-- turns world positions into the plate's axes, so the places turn with the Building, and only their offsets from one
-- another count, so the plate's origin doesn't). They are mirrored across the rig's middle line (the plan line along x
-- through their mean y):
--   ConePlaces.places(points) -> { places, half, count }
--     places[i] for points[i]:
--       side    -1 or 1 along plan -y (the pit box's own Z, as RaveRigCones aims along it), or 0 for a cone whose own
--               mirror image is nearest itself (on the line)
--       pair    with Kit's Mirror, its place in a half: the side -1 and line cones ranked by their angle round the
--               rig's middle from the DJ's end (east, plan +x), each side 1 cone taking its partner's (the cone nearest
--               its mirror image); nil for a side 1 cone whose partner has none
--       own     without it, its own place round the whole rig, by around
--       around  its bearing round the rig's middle, radians counter-clockwise in plan from +x, 0 .. 2 pi
--     half: how many places pair runs over; count: how many own does
-- ModuleScript at ReplicatedStorage.DalbitClub.ConePlaces. Mirror of studio/club/client/ConePlaces.luau in the project
-- folder.
local ConePlaces = {}

local TURN = 2 * math.pi -- a full turn, in radians

export type Point = { x: number, y: number, z: number }
export type Place = { side: number, pair: number?, own: number, around: number }
export type Layout = { places: { Place }, half: number, count: number }

type Work = { point: Point, partner: number, side: number, round: number, around: number, pair: number?, own: number }

-- the index of the point nearest (x, y, z): the first of equals
local function nearest(points: { Point }, x: number, y: number, z: number): number
	local best, at = math.huge, 0
	for k, q in points do
		local dx, dy, dz = q.x - x, q.y - y, q.z - z
		local d = math.sqrt(dx * dx + dz * dz + dy * dy)
		if d < best then
			best, at = d, k
		end
	end
	return at
end

function ConePlaces.places(points: { Point }): Layout
	local n = #points
	local cx, cy = 0, 0
	for _, p in points do
		cx, cy = cx + p.x / n, cy + p.y / n
	end
	local work: { Work } = {}
	local ranked: { Work }, round: { Work } = {}, {}
	for i, p in points do
		local partner = nearest(points, p.x, 2 * cy - p.y, p.z)
		local e: Work = {
			point = p,
			partner = partner,
			side = if partner == i then 0 else math.sign(cy - p.y),
			round = 0,
			around = math.atan2(p.y - cy, p.x - cx) % TURN,
			pair = nil,
			own = 0,
		}
		if e.side <= 0 then
			e.round = math.atan2(math.abs(p.y - cy), p.x - cx)
			table.insert(ranked, e)
		end
		work[i] = e
		table.insert(round, e)
	end
	table.sort(ranked, function(p: Work, q: Work): boolean
		return p.round < q.round
	end)
	for k, e in ranked do
		e.pair = k
	end
	for _, e in work do
		if e.pair == nil then
			e.pair = work[e.partner].pair
		end
	end
	table.sort(round, function(p: Work, q: Work): boolean
		return p.around < q.around
	end)
	for k, e in round do
		e.own = k
	end
	local places: { Place } = {}
	for i, e in work do
		places[i] = { side = e.side, pair = e.pair, own = e.own, around = e.around }
	end
	return { places = places, half = #ranked, count = #round }
end

return table.freeze(ConePlaces)
