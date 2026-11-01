--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the cones' places round the rig, the pure half of RaveRig's cone layout, so
-- the offline tests (studio/club/tests/coneplaces.luau) drive it. The cones are the moving heads (each at its tilt
-- pivot) and the pars (each at its lens), given as plain points. They are mirrored across the rig's middle line (the
-- plan line along X through their mean Z):
--   ConePlaces.places(points) -> { places, half, count }
--     places[i] for points[i]:
--       side    -1 or 1 along Z, or 0 for a cone whose own mirror image is nearest itself (on the line)
--       pair    with Kit's Mirror, its place in a half: the side -1 and line cones ranked by their angle round the
--               rig's middle from the DJ's end (east, +X), each side 1 cone taking its partner's (the cone nearest
--               its mirror image); nil for a side 1 cone whose partner has none
--       own     without it, its own place round the whole rig, by around
--       around  its bearing round the rig's middle, radians counter-clockwise in plan from +X, 0 .. 2 pi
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
		local d = math.sqrt(dx * dx + dy * dy + dz * dz)
		if d < best then
			best, at = d, k
		end
	end
	return at
end

function ConePlaces.places(points: { Point }): Layout
	local n = #points
	local cx, cz = 0, 0
	for _, p in points do
		cx, cz = cx + p.x / n, cz + p.z / n
	end
	local work: { Work } = {}
	local ranked: { Work }, round: { Work } = {}, {}
	for i, p in points do
		local partner = nearest(points, p.x, p.y, 2 * cz - p.z)
		local e: Work = {
			point = p,
			partner = partner,
			side = if partner == i then 0 else math.sign(p.z - cz),
			round = 0,
			around = math.atan2(cz - p.z, p.x - cx) % TURN,
			pair = nil,
			own = 0,
		}
		if e.side <= 0 then
			e.round = math.atan2(math.abs(cz - p.z), p.x - cx)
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
