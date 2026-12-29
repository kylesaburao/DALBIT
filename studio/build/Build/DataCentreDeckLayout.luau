--!strict
-- GUST U,V metres. Only exposed intervals get a balustrade. Stair mouths,
-- doors, the room walls and the rotated core are reserved before rail placement.
local Screens = require("./DataCentrePartitionLayout")
local Crossings = require("./DataCentrePartitionCrossings")
local WALK_SCREENS = table.clone(Screens.runs)
table.insert(WALK_SCREENS, Crossings.north)
table.freeze(WALK_SCREENS)
local Layout = {}
export type Rect = { number }
export type Edge = { alongU: boolean, line: number, lo: number, hi: number, inward: number }
export type Flight = { start: number, finish: number, top: number, bottom: number, steps: number }

function Layout.bounds(points: { Rect }): Rect
	local r = { math.huge, math.huge, -math.huge, -math.huge }
	for _, p in points do
		r[1], r[2] = math.min(r[1], p[1]), math.min(r[2], p[2])
		r[3], r[4] = math.max(r[3], p[1]), math.max(r[4], p[2])
	end
	return r
end

-- Key shared edges at the millimetre because study corners include yaw roundoff.
local function key(x: number): number
	return math.round(x * 1000)
end

local function side(out: { Edge }, r: Rect, axis: number, inward: number, all: { Rect })
	local other = 3 - axis
	local line = r[if inward == 1 then other else other + 2]
	local cuts: { Rect } = {}
	for _, neighbor in all do
		if key(neighbor[if inward == 1 then other + 2 else other]) == key(line) then
			table.insert(cuts, { neighbor[axis], neighbor[axis + 2] })
		end
	end
	table.sort(cuts, function(a, b)
		return a[1] < b[1]
	end)
	local cursor, stop = r[axis], r[axis + 2]
	local function add(limit: number)
		if key(limit) > key(cursor) then
			table.insert(out, { alongU = axis == 1, line = line, lo = cursor, hi = limit, inward = inward })
		end
	end
	for _, cut in cuts do
		add(math.min(stop, cut[1]))
		cursor = math.max(cursor, cut[2])
		if cursor >= stop then
			return
		end
	end
	add(stop)
end

function Layout.edges(decks: { Rect }, reserved: { Rect }): { Edge }
	local all = table.clone(decks)
	for _, r in reserved do
		table.insert(all, r)
	end
	local out: { Edge } = {}
	for _, r in decks do
		for axis = 1, 2 do
			side(out, r, axis, 1, all)
			side(out, r, axis, -1, all)
		end
	end
	return out
end

-- Each crossing meets two exposed deck edges at the outer jamb stations.
-- Keep the continuous edge below the deck for its channel and diffuser.
local function screenLine(edge: Edge): number?
	for _, run in WALK_SCREENS do
		if run.alongU == edge.alongU or run.line < edge.lo or run.line > edge.hi then
			continue
		end
		for _, gate in run.gates do
			if gate.floor > 0 and key(math.abs(edge.line - gate.station)) == key(Screens.HalfOpening) then
				return run.line
			end
		end
	end
	return nil
end

-- The fixed pocket skins support both rail ends and carry collision between them.
function Layout.guardRuns(edge: Edge): { Edge }
	local line = screenLine(edge)
	if line == nil then
		return { edge }
	end
	local first, last = table.clone(edge), table.clone(edge)
	first.hi, last.lo = line - Screens.HalfDepth, line + Screens.HalfDepth
	return { first, last }
end

-- Move the whole hanger along its pickup channel. Reserve a nut width
-- outside the drive so the adjuster remains accessible from the walk.
function Layout.pinPosition(edges: { Edge }, u: number, v: number, inset: number, nut: number): (number, number)
	local clearance = Screens.Drive + nut
	for _, edge in edges do
		local s, t = if edge.alongU then u else v, if edge.alongU then v else u
		if s < edge.lo or s > edge.hi or t ~= edge.line then
			continue
		end
		local line = screenLine(edge)
		if line ~= nil and math.abs(s - line) < clearance then
			s = line + (if s > line then clearance else -clearance)
		end
		t += inset * edge.inward
		u, v = if edge.alongU then s else t, if edge.alongU then t else s
	end
	return u, v
end

-- The north bridge wraps the hanger before reaching the rounded pan.
-- Leave only the portal approach (1–2) and the slanted core (7–8) open.
function Layout.lobbyEdges(p: { Rect }): { Edge }
	return {
		{ alongU = false, line = p[1][1], lo = p[1][2], hi = p[8][2], inward = 1 },
		{ alongU = false, line = p[2][1], lo = p[2][2], hi = p[3][2], inward = -1 },
		{ alongU = true, line = p[3][2], lo = p[3][1], hi = p[4][1], inward = 1 },
		{ alongU = false, line = p[4][1], lo = p[5][2], hi = p[4][2], inward = 1 },
		{ alongU = true, line = p[5][2], lo = p[5][1], hi = p[6][1], inward = 1 },
		{ alongU = false, line = p[6][1], lo = p[6][2], hi = p[7][2], inward = -1 },
	}
end

-- Keep the intermediate rest as deep as a clear aisle. Split the remaining
-- footprint equally between the two slopes, preserving the house riser limit.
function Layout.flights(landing: Rect, stairs: Rect, height: number, maxRiser: number, rest: number): { Flight }
	local flights: { Flight } = {}
	for _, sideIndex in { 1, 3 } do
		local start, finish = landing[sideIndex], stairs[sideIndex]
		local sign = math.sign(finish - start)
		local mid = (start + finish) / 2
		local steps = math.ceil(key(height) / (2 * key(maxRiser)))
		table.insert(
			flights,
			{ start = start, finish = mid - sign * rest / 2, top = height, bottom = height / 2, steps = steps }
		)
		table.insert(
			flights,
			{ start = mid + sign * rest / 2, finish = finish, top = height / 2, bottom = 0, steps = steps }
		)
	end
	return flights
end

-- U,height pairs at the newel, both ends of the rest and the stair foot.
function Layout.guardPath(upper: Flight, lower: Flight, newel: number): { Rect }
	local run = upper.finish - upper.start
	local crest = upper.top - newel * (upper.top - upper.bottom) / math.abs(run)
	return {
		{ upper.start + math.sign(run) * newel, crest },
		{ upper.finish, upper.bottom },
		{ lower.start, lower.top },
		{ lower.finish, lower.bottom },
	}
end

-- The bend posts stay at the ends of the rest. On the crossing stair
-- the two fixed pocket faces take the rail ends between those posts.
function Layout.stairSpans(path: { Rect }): { { Rect } }
	local a, b = path[2], path[3]
	local line = Crossings.stair.line
	if line < math.min(a[1], b[1]) or line > math.max(a[1], b[1]) then
		return { { path[1], a }, { a, b }, { b, path[4] } }
	end
	local depth = math.sign(b[1] - a[1]) * Screens.HalfDepth
	return {
		{ path[1], a },
		{ a, { line - depth, a[2] } },
		{ { line + depth, b[2] }, b },
		{ b, path[4] },
	}
end

return table.freeze(Layout)
