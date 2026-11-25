--!strict
-- FixtureOrders: each venue's named, ordered groups every fixture type is addressed by (brief 85 item 2), derived at
-- runtime from the fixtures' own data, never from hard-coded indices: the caller builds sites (CoordTypes.Site) from
-- ECLIPSE's manifest and laser layout or the stadium's SeoulShowPlan rows (Azimuth, Pylon), and the venue's rules are
-- Kit.ShowCoord.Orders' (CoordTypes.OrderRules). It calls none of Groupings, Mirror and LaserFieldLayout and changes none.
-- Frame: sites and anchors are in the plan frame (x east, y north; z is ignored). The room axis runs from anchors.dj
-- (the floor point in front of the DJ) to anchors.centre; angles about the centre count counter-clockwise (east to
-- north) from the direction of the DJ, so "round the room by the north side" is rising angle.
-- The orders (CoordNames.Order), each a list of groups, group k being rank k - 1. A group holds the fixtures of every
-- layer that has a k-th part, the parts cut per layer:
--   All       one group, every site
--   Rows      Rules.Rows groups by distance from the DJ along the room axis, front to back: a layer's sites at one
--             distance (within Rules.Tie of the extent) are one level and the layer's levels are cut at its largest
--             gaps (a tie of gaps cuts the nearer one), so a layer with fewer levels than rows fills the first rows
--   Quarters  Rules.Quarters arcs round the room from the DJ's: the heads cut into equal counts by angle with the first
--             arc centred on the DJ (the halo's arcs), every other layer's site in the arc whose centre angle is
--             nearest (a tie to the earlier arc; a site on the centre has no angle and is in none)
--   Mirror    pairs across the mirror line (anchors.mirrorNormal through anchors.centre) from the line outward: a
--             layer's sites on opposite sides pair by the least distance between one's reflection and the other, the
--             sites nearest the line first; a site on the line, or with no partner, is a group of its own
--   Halves    the positive side of the mirror line, then the negative; a site on the line (within Rules.Tie) is in both.
--             With Rules.Blocks each block is whole in the half its pylon's bearing is on, so no fixture of a block is
--             split from it and none is in both
--   Blocks    Rules.Blocks: one slice per pylon, counted from the sites' pylon numbers; a site is in the slice whose
--             pylon's bearing is nearest its own, the slices numbered from the pylon nearest the stage front (the
--             direction of anchors.dj) by rising bearing. A bearing is the site's azimuth (degrees) or its place's
--   Rings     the sites by radius from the centre, each group sorted by Rules.RingSort's keys: with Rules.RingEdges one
--             group per band between the edges (a band with no site is left out); else Rules.Rings groups, a layer's
--             rings cut at its largest radius gaps (a tie of gaps cutting the inner) and the layers' k-th rings joined,
--             so ECLIPSE's two strobe rings are the inner pair, then the outer four by azimuth
--   Stations  Rules.Stations stops round the room: each Quarters arc is Stations / Quarters stops on from the one before,
--             the first stop holding the first arc; the lasers are in the stops Rules.Fence names them in (by id; a
--             laser of no list is in none); the strobes, which CAROUSEL leaves dark, and the sites
--             Rules.StationsLeave names are in none
-- Mirror's pairing (Mirror.mirrorPairs) isn't used: it needs a centre tolerance and a maximum mismatch no rule gives, and
-- it leaves a site beside the line solo, where these orders also need the rank from the line outward.
-- Three per-site orders hold one site of a layer in each group, a layer's k-th site in group k (so a group mixes the
-- layers' k-th sites; address one layer through groupsOf). Sites within Rules.Tie of the extent are tied and go by id:
--   Lanes     a layer's sites by place across the mirror line, from the negative side (ECLIPSE: south) to the positive
--   Depth     a layer's sites by distance from the DJ along the room axis, nearest first
--   RingSites a layer's sites by ring, the outer ring first (the rings of Rings, by Rules.RingEdges or Rules.Rings), each
--             ring by Rules.RingSort's keys; built only where the rules cut rings
-- No per-fixture randomness: every order is a function of the sites, anchors and rules, ties by id.
-- API:
--   FixtureOrders.build(venue, sites, anchors, rules) -> Outcome<Orders>
--     every order the rules name, over sites (every layer's fixtures), plus All, Mirror, Halves, Lanes and Depth; InvalidInput for a
--     site with no id, a ref twice, anchors with no room axis, rules naming no order, Blocks with no pylon site, or
--     Stations with no Quarters to divide it
--   FixtureOrders.rankOf(order, ref) -> number?
--     the first group (0-based rank) holding ref; nil when the order doesn't hold it
--   FixtureOrders.groupsOf(orders, orderName, layer) -> { { FixtureRef } }
--     one layer's own groups of an order, numbered 1.. in the order's rank: each group's members of that layer, a group
--     with none left out (a plan's `groups` index these); empty when the order isn't built
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_orders.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.FixtureOrders. Mirror of studio/club/client/Show/Coord/FixtureOrders.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Site = CoordTypes.Site
type Anchors = CoordTypes.Anchors
type Order = CoordTypes.Order
type Orders = CoordTypes.Orders
type FixtureRef = CoordTypes.FixtureRef
type Rules = CoordTypes.OrderRules
type Groups = { { FixtureRef } }

local ORDER = CoordNames.Order
local LAYER = CoordNames.Layer
local SORT = CoordNames.SortKey
local TURN = 2 * math.pi
local HALF_TURN_DEGREES = 180
local TURN_DEGREES = 360
-- a ref's key in the duplicate check: the layer and id are joined by a character no name holds
local KEY_SEPARATOR = "\0"

-- the room's frame
type Frame = {
	cx: number,
	cy: number,
	-- the room axis, unit, from the DJ toward the centre
	axisX: number,
	axisY: number,
	-- the mirror line's unit normal
	normalX: number,
	normalY: number,
	djX: number,
	djY: number,
	-- the angle of the DJ's direction from the centre
	djAngle: number,
	-- the rules' tie share, and in studs: that share of the largest distance of a site from the centre
	share: number,
	tie: number,
}

-- a pair's refs and its distance from the mirror line
type Part = { refs: { FixtureRef }, from: number }

local FixtureOrders = {}

local function invalid(): Outcome<Orders>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function refLess(a: FixtureRef, b: FixtureRef): boolean
	if a.layer ~= b.layer then
		return a.layer < b.layer
	end
	return a.id < b.id
end

local function sortedRefs(sites: { Site }): { Site }
	local ordered = table.clone(sites)
	table.sort(ordered, function(a: Site, b: Site): boolean
		return refLess(a.ref, b.ref)
	end)
	return ordered
end

-- the room's frame; nil without an axis (the DJ on the centre) or a mirror normal
local function frameOf(sites: { Site }, anchors: Anchors, rules: Rules): Frame?
	local ax, ay = anchors.centre.x - anchors.dj.x, anchors.centre.y - anchors.dj.y
	local nx, ny = anchors.mirrorNormal.x, anchors.mirrorNormal.y
	local axisLength, normalLength = math.sqrt(ax * ax + ay * ay), math.sqrt(nx * nx + ny * ny)
	if axisLength == 0 or normalLength == 0 then
		return nil
	end
	local extent = 0
	for _, site in sites do
		local dx, dy = site.position.x - anchors.centre.x, site.position.y - anchors.centre.y
		extent = math.max(extent, math.sqrt(dx * dx + dy * dy))
	end
	local share = rules.Tie or 0
	return {
		cx = anchors.centre.x,
		cy = anchors.centre.y,
		axisX = ax / axisLength,
		axisY = ay / axisLength,
		normalX = nx / normalLength,
		normalY = ny / normalLength,
		djX = anchors.dj.x,
		djY = anchors.dj.y,
		djAngle = math.atan2(-ay, -ax),
		share = share,
		tie = share * extent,
	}
end

-- distance from the DJ point along the room axis
local function depthOf(f: Frame, site: Site): number
	return (site.position.x - f.djX) * f.axisX + (site.position.y - f.djY) * f.axisY
end

-- signed distance from the mirror line, positive on the normal's side
local function lateralOf(f: Frame, site: Site): number
	return (site.position.x - f.cx) * f.normalX + (site.position.y - f.cy) * f.normalY
end

-- the place along the room axis from the centre
local function alongOf(f: Frame, site: Site): number
	return (site.position.x - f.cx) * f.axisX + (site.position.y - f.cy) * f.axisY
end

-- distance from the centre in the plan
local function radiusOf(f: Frame, site: Site): number
	local dx, dy = site.position.x - f.cx, site.position.y - f.cy
	return math.sqrt(dx * dx + dy * dy)
end

-- counter-clockwise angle about the centre from the DJ's direction, in [-pi, pi)
local function angleOf(f: Frame, site: Site): number
	local angle = math.atan2(site.position.y - f.cy, site.position.x - f.cx) - f.djAngle
	return (angle + math.pi) % TURN - math.pi
end

-- the sites of each layer, layers in name order, sites in id order
local function byLayer(sites: { Site }): ({ string }, { [string]: { Site } })
	local layers: { [string]: { Site } } = {}
	local names: { string } = {}
	for _, site in sites do
		local list = layers[site.ref.layer]
		if list == nil then
			list = {}
			layers[site.ref.layer] = list
			table.insert(names, site.ref.layer)
		end
		table.insert(list, site)
	end
	table.sort(names)
	for _, list in layers do
		table.sort(list, function(a: Site, b: Site): boolean
			return a.ref.id < b.ref.id
		end)
	end
	return names, layers
end

-- every layer's k-th part joined into the k-th group, as many groups as the most any layer has
local function join(parts: { Groups }): Groups
	local groups: Groups = {}
	for _, layerGroups in parts do
		for k, members in layerGroups do
			local group = groups[k]
			if group == nil then
				group = {}
				groups[k] = group
			end
			for _, ref in members do
				table.insert(group, ref)
			end
		end
	end
	return groups
end

-- rows ------------------------------------------------------------------------------------------------------------

-- one layer's sites cut into at most count groups by a measure: sites within f.tie of each other are one level and
-- the levels are cut at the count - 1 largest gaps, a tie of gaps cutting the nearer (the lower measure)
local function cutLevels(f: Frame, list: { Site }, count: number, measure: (Site) -> number): { { Site } }
	local sorted = table.clone(list)
	local value: { [Site]: number } = {}
	for _, site in sorted do
		value[site] = measure(site)
	end
	table.sort(sorted, function(a: Site, b: Site): boolean
		if value[a] ~= value[b] then
			return value[a] < value[b]
		end
		return a.ref.id < b.ref.id
	end)
	local levels: { { Site } } = {}
	local levelValue: { number } = {}
	for _, site in sorted do
		local last = #levels
		if last > 0 and value[site] - levelValue[last] <= f.tie then
			table.insert(levels[last], site)
		else
			table.insert(levels, { site })
			table.insert(levelValue, value[site])
		end
	end
	if #levels <= count then
		return levels
	end
	local gaps: { number } = {}
	for k = 1, #levels - 1 do
		gaps[k] = k
	end
	table.sort(gaps, function(a: number, b: number): boolean
		local ga, gb = levelValue[a + 1] - levelValue[a], levelValue[b + 1] - levelValue[b]
		if ga ~= gb then
			return ga > gb
		end
		return a < b
	end)
	local cut: { [number]: boolean } = {}
	for i = 1, count - 1 do
		cut[gaps[i]] = true
	end
	local groups: { { Site } } = { {} }
	for k, level in levels do
		for _, site in level do
			table.insert(groups[#groups], site)
		end
		if cut[k] then
			table.insert(groups, {})
		end
	end
	return groups
end

local function refsOf(groups: { { Site } }): Groups
	local out: Groups = {}
	for k, group in groups do
		out[k] = {}
		for _, site in group do
			table.insert(out[k], site.ref)
		end
	end
	return out
end

-- one layer's sites cut into at most count rows by distance from the DJ
local function rowsOf(f: Frame, list: { Site }, count: number): Groups
	return refsOf(cutLevels(f, list, count, function(site: Site): number
		return depthOf(f, site)
	end))
end

-- quarters --------------------------------------------------------------------------------------------------------

-- the heads' arcs: the sites by angle cut into count runs of equal size (the first runs a site longer for a
-- remainder), the first run centred on the DJ's direction
local function arcsOf(f: Frame, list: { Site }, count: number): Groups
	local sorted = table.clone(list)
	local angle: { [Site]: number } = {}
	for _, site in sorted do
		angle[site] = angleOf(f, site)
	end
	table.sort(sorted, function(a: Site, b: Site): boolean
		if angle[a] ~= angle[b] then
			return angle[a] < angle[b]
		end
		return a.ref.id < b.ref.id
	end)
	local total = #sorted
	local arcs: Groups = {}
	if total == 0 then
		for k = 1, count do
			arcs[k] = {}
		end
		return arcs
	end
	local base, extra = total // count, total % count
	local nearest = 1
	for i, site in sorted do
		if math.abs(angle[site]) < math.abs(angle[sorted[nearest]]) then
			nearest = i
		end
	end
	local start = nearest - 1 - (base + (if extra > 0 then 1 else 0) - 1) // 2
	local at = 0
	for k = 1, count do
		local arc: { FixtureRef } = {}
		for _ = 1, base + (if k <= extra then 1 else 0) do
			table.insert(arc, sorted[(start + at) % total + 1].ref)
			at += 1
		end
		arcs[k] = arc
	end
	return arcs
end

-- every other layer's sites each in the arc whose centre angle is nearest (a tie to the earlier arc)
local function nearestArcs(f: Frame, list: { Site }, count: number): Groups
	local arcs: Groups = {}
	for k = 1, count do
		arcs[k] = {}
	end
	for _, site in list do
		if radiusOf(f, site) <= f.tie then
			continue
		end
		local angle = angleOf(f, site)
		local best, bestGap = 1, math.huge
		for k = 1, count do
			local centre = (k - 1) * TURN / count
			local gap = math.abs((angle - centre + math.pi) % TURN - math.pi)
			if gap < bestGap - f.share then
				best, bestGap = k, gap
			end
		end
		table.insert(arcs[best], site.ref)
	end
	return arcs
end

-- each layer's arcs by layer name
local function quartersOf(f: Frame, sites: { Site }, count: number): { [string]: Groups }
	local names, layers = byLayer(sites)
	local out: { [string]: Groups } = {}
	for _, name in names do
		out[name] = if name == LAYER.Heads then arcsOf(f, layers[name], count) else nearestArcs(f, layers[name], count)
	end
	return out
end

-- mirror ----------------------------------------------------------------------------------------------------------

local function mirrorOf(f: Frame, list: { Site }): Groups
	local positive: { Site } = {}
	local negative: { Site } = {}
	local parts: { Part } = {}
	local distance: { [Site]: number } = {}
	for _, site in list do
		local lateral = lateralOf(f, site)
		distance[site] = math.abs(lateral)
		if lateral > f.tie then
			table.insert(positive, site)
		elseif lateral < -f.tie then
			table.insert(negative, site)
		else
			table.insert(parts, { refs = { site.ref }, from = 0 })
		end
	end
	local function nearer(a: Site, b: Site): boolean
		if distance[a] ~= distance[b] then
			return distance[a] < distance[b]
		end
		return a.ref.id < b.ref.id
	end
	table.sort(positive, nearer)
	table.sort(negative, nearer)
	local used: { [Site]: boolean } = {}
	for _, a in positive do
		local best: Site? = nil
		local bestCost = math.huge
		for _, b in negative do
			if not used[b] then
				local cost = math.sqrt((alongOf(f, a) - alongOf(f, b)) ^ 2 + (distance[a] - distance[b]) ^ 2)
				if cost < bestCost then
					best, bestCost = b, cost
				end
			end
		end
		if best ~= nil then
			used[best] = true
			table.insert(parts, { refs = { a.ref, best.ref }, from = math.min(distance[a], distance[best]) })
		else
			table.insert(parts, { refs = { a.ref }, from = distance[a] })
		end
	end
	for _, b in negative do
		if not used[b] then
			table.insert(parts, { refs = { b.ref }, from = distance[b] })
		end
	end
	table.sort(parts, function(a: Part, b: Part): boolean
		if a.from ~= b.from then
			return a.from < b.from
		end
		return refLess(a.refs[1], b.refs[1])
	end)
	local groups: Groups = {}
	for _, part in parts do
		table.insert(groups, part.refs)
	end
	return groups
end

-- blocks ----------------------------------------------------------------------------------------------------------

-- a bearing in degrees, [0, 360): the site's azimuth or its place's
local function bearingOf(f: Frame, site: Site): number
	if site.azimuth ~= nil then
		return site.azimuth % TURN_DEGREES
	end
	return math.deg(math.atan2(site.position.y - f.cy, site.position.x - f.cx)) % TURN_DEGREES
end

local function bearingGap(a: number, b: number): number
	return math.abs((a - b + HALF_TURN_DEGREES) % TURN_DEGREES - HALF_TURN_DEGREES)
end

-- each pylon's bearing (the mean of its sites' bearings), numbered from the pylon nearest the stage front by rising
-- bearing; nil with no pylon site
local function pylonBearings(f: Frame, sites: { Site }): { number }?
	local sums: { [number]: { x: number, y: number } } = {}
	for _, site in sites do
		local pylon = site.pylon
		if pylon ~= nil and pylon >= 1 then
			local sum = sums[pylon] or { x = 0, y = 0 }
			local bearing = math.rad(bearingOf(f, site))
			sum.x += math.cos(bearing)
			sum.y += math.sin(bearing)
			sums[pylon] = sum
		end
	end
	local bearings: { number } = {}
	for _, sum in sums do
		table.insert(bearings, math.deg(math.atan2(sum.y, sum.x)) % TURN_DEGREES)
	end
	if #bearings == 0 then
		return nil
	end
	table.sort(bearings)
	local front = math.deg(math.atan2(f.djY - f.cy, f.djX - f.cx)) % TURN_DEGREES
	local first = 1
	for i, bearing in bearings do
		if bearingGap(bearing, front) < bearingGap(bearings[first], front) then
			first = i
		end
	end
	local numbered: { number } = {}
	for k = 0, #bearings - 1 do
		table.insert(numbered, bearings[(first - 1 + k) % #bearings + 1])
	end
	return numbered
end

local function blocksOf(f: Frame, sites: { Site }, bearings: { number }): Groups
	local groups: Groups = {}
	for k = 1, #bearings do
		groups[k] = {}
	end
	for _, site in sortedRefs(sites) do
		local bearing = bearingOf(f, site)
		local best, bestGap = 1, math.huge
		for k, pylon in bearings do
			local gap = bearingGap(bearing, pylon)
			if gap < bestGap then
				best, bestGap = k, gap
			end
		end
		table.insert(groups[best], site.ref)
	end
	return groups
end

-- rings -----------------------------------------------------------------------------------------------------------

-- whether a sorts before b by one key (its radius, its bearing or its id), nil when they tie on it
local function keyBefore(f: Frame, a: Site, b: Site, key: string): boolean?
	if key == SORT.Id then
		if a.ref.id == b.ref.id then
			return nil
		end
		return a.ref.id < b.ref.id
	end
	local va = if key == SORT.Radius then radiusOf(f, a) else bearingOf(f, a)
	local vb = if key == SORT.Radius then radiusOf(f, b) else bearingOf(f, b)
	if va == vb then
		return nil
	end
	return va < vb
end

-- a group of sites sorted by the sort keys, as refs
local function sortedRing(f: Frame, band: { Site }, keys: { CoordNames.SortKey }): { FixtureRef }
	table.sort(band, function(a: Site, b: Site): boolean
		for _, key in keys do
			local before = keyBefore(f, a, b, key)
			if before ~= nil then
				return before
			end
		end
		return refLess(a.ref, b.ref)
	end)
	local ring: { FixtureRef } = {}
	for _, site in band do
		table.insert(ring, site.ref)
	end
	return ring
end

-- the rings between the edges
local function ringsByEdges(f: Frame, sites: { Site }, edges: { number }, keys: { CoordNames.SortKey }): Groups
	local bands: { { Site } } = {}
	for k = 1, #edges + 1 do
		bands[k] = {}
	end
	for _, site in sites do
		local radius = radiusOf(f, site)
		local band = 1
		for _, edge in edges do
			if radius >= edge then
				band += 1
			end
		end
		table.insert(bands[band], site)
	end
	local rings: Groups = {}
	for _, band in bands do
		if #band > 0 then
			table.insert(rings, sortedRing(f, band, keys))
		end
	end
	return rings
end

-- one layer's rings cut at its largest radius gaps, inner first
local function layerRingsByCount(f: Frame, list: { Site }, count: number, keys: { CoordNames.SortKey }): Groups
	local rings: Groups = {}
	for _, band in
		cutLevels(f, list, count, function(site: Site): number
			return radiusOf(f, site)
		end)
	do
		table.insert(rings, sortedRing(f, band, keys))
	end
	return rings
end

-- each layer's rings cut at its largest radius gaps, the k-th rings of the layers joined
local function ringsByCount(
	f: Frame,
	layers: { [string]: { Site } },
	names: { string },
	count: number,
	keys: { CoordNames.SortKey }
): Groups
	local parts: { Groups } = {}
	for _, name in names do
		table.insert(parts, layerRingsByCount(f, layers[name], count, keys))
	end
	return join(parts)
end

-- per-site orders ---------------------------------------------------------------------------------------------------

-- a value on the tie's grid, so sites within a tie of each other compare equal and go by id
local function onGrid(f: Frame, value: number): number
	if f.tie > 0 then
		return math.floor(value / f.tie + 0.5)
	end
	return value
end

-- one layer's sites, one to a group, ordered by a measure then id
local function perSite(f: Frame, list: { Site }, measure: (Frame, Site) -> number): Groups
	local sorted = table.clone(list)
	local value: { [Site]: number } = {}
	for _, site in sorted do
		value[site] = onGrid(f, measure(f, site))
	end
	table.sort(sorted, function(a: Site, b: Site): boolean
		if value[a] ~= value[b] then
			return value[a] < value[b]
		end
		return a.ref.id < b.ref.id
	end)
	local groups: Groups = {}
	for k, site in sorted do
		groups[k] = { site.ref }
	end
	return groups
end

-- one layer's sites, one to a group, by ring from the outer ring in
local function ringSitesOf(f: Frame, list: { Site }, rules: Rules): Groups
	local keys = rules.RingSort or {}
	local rings = if rules.RingEdges ~= nil
		then ringsByEdges(f, list, rules.RingEdges, keys)
		else layerRingsByCount(f, list, rules.Rings or 1, keys)
	local groups: Groups = {}
	for k = #rings, 1, -1 do
		for _, ref in rings[k] do
			table.insert(groups, { ref })
		end
	end
	return groups
end

-- stations --------------------------------------------------------------------------------------------------------

-- the stops round the room; nil without Quarters dividing Stations
local function stationsOf(f: Frame, sites: { Site }, rules: Rules): Groups?
	local stations, quarters = rules.Stations, rules.Quarters
	if stations == nil or quarters == nil or quarters < 1 or stations % quarters ~= 0 then
		return nil
	end
	local spacing = stations // quarters
	local groups: Groups = {}
	for k = 1, stations do
		groups[k] = {}
	end
	local names, layers = byLayer(sites)
	local arcs = quartersOf(f, sites, quarters)
	local leave: { [string]: boolean } = {}
	local leaving = rules.StationsLeave
	if leaving ~= nil then
		for _, id in leaving do
			leave[id] = true
		end
	end
	for _, name in names do
		if name == LAYER.Lasers then
			local fence = rules.Fence or {}
			for k = 1, math.min(stations, #fence) do
				for _, id in fence[k] do
					for _, site in layers[name] do
						if site.ref.id == id then
							table.insert(groups[k], site.ref)
						end
					end
				end
			end
		elseif name ~= LAYER.Strobes then
			for q, members in arcs[name] do
				for _, ref in members do
					if not leave[ref.id] then
						table.insert(groups[(q - 1) * spacing + 1], ref)
					end
				end
			end
		end
	end
	return groups
end

-- build -----------------------------------------------------------------------------------------------------------

local function allOf(sites: { Site }): Groups
	local group: { FixtureRef } = {}
	for _, site in sortedRefs(sites) do
		table.insert(group, site.ref)
	end
	return { group }
end

local function halvesOf(f: Frame, sites: { Site }): Groups
	local first: { FixtureRef } = {}
	local second: { FixtureRef } = {}
	for _, site in sortedRefs(sites) do
		local lateral = lateralOf(f, site)
		if lateral >= -f.tie then
			table.insert(first, site.ref)
		end
		if lateral <= f.tie then
			table.insert(second, site.ref)
		end
	end
	return { first, second }
end

-- the halves of a venue with blocks: each block whole, in the first half when its pylon's bearing is on the mirror
-- normal's positive side
local function halvesByBlocks(f: Frame, sites: { Site }, bearings: { number }): Groups
	local first: { FixtureRef } = {}
	local second: { FixtureRef } = {}
	for k, members in blocksOf(f, sites, bearings) do
		local bearing = math.rad(bearings[k])
		local side = math.cos(bearing) * f.normalX + math.sin(bearing) * f.normalY
		for _, ref in members do
			table.insert(if side >= 0 then first else second, ref)
		end
	end
	return { first, second }
end

function FixtureOrders.build(_venue: string, sites: { Site }, anchors: Anchors, rules: Rules): Outcome<Orders>
	local seen: { [string]: boolean } = {}
	for _, site in sites do
		local key = site.ref.layer .. KEY_SEPARATOR .. site.ref.id
		if site.ref.id == "" or seen[key] then
			return invalid()
		end
		seen[key] = true
	end
	local f = frameOf(sites, anchors, rules)
	if f == nil then
		return invalid()
	end
	local names, layers = byLayer(sites)
	local orders: Orders = {}
	local function put(name: string, groups: Groups)
		orders[name] = { name = name, groups = groups }
	end
	local named = false
	put(ORDER.All, allOf(sites))
	local bearings = if rules.Blocks == true then pylonBearings(f, sites) else nil
	if rules.Blocks == true and bearings == nil then
		return invalid()
	end
	put(ORDER.Halves, if bearings ~= nil then halvesByBlocks(f, sites, bearings) else halvesOf(f, sites))
	local mirror: { Groups } = {}
	for _, name in names do
		table.insert(mirror, mirrorOf(f, layers[name]))
	end
	put(ORDER.Mirror, join(mirror))
	local lanes: { Groups } = {}
	local depths: { Groups } = {}
	for _, name in names do
		table.insert(lanes, perSite(f, layers[name], lateralOf))
		table.insert(depths, perSite(f, layers[name], depthOf))
	end
	put(ORDER.Lanes, join(lanes))
	put(ORDER.Depth, join(depths))
	if rules.Rows ~= nil then
		named = true
		local rows: { Groups } = {}
		for _, name in names do
			table.insert(rows, rowsOf(f, layers[name], rules.Rows))
		end
		put(ORDER.Rows, join(rows))
	end
	if rules.Quarters ~= nil then
		named = true
		local parts: { Groups } = {}
		local arcs = quartersOf(f, sites, rules.Quarters)
		for _, name in names do
			table.insert(parts, arcs[name])
		end
		put(ORDER.Quarters, join(parts))
	end
	if bearings ~= nil then
		named = true
		put(ORDER.Blocks, blocksOf(f, sites, bearings))
	end
	if rules.RingEdges ~= nil then
		named = true
		put(ORDER.Rings, ringsByEdges(f, sites, rules.RingEdges, rules.RingSort or {}))
	elseif rules.Rings ~= nil then
		named = true
		put(ORDER.Rings, ringsByCount(f, layers, names, rules.Rings, rules.RingSort or {}))
	end
	if rules.RingEdges ~= nil or rules.Rings ~= nil then
		local ringSites: { Groups } = {}
		for _, name in names do
			table.insert(ringSites, ringSitesOf(f, layers[name], rules))
		end
		put(ORDER.RingSites, join(ringSites))
	end
	if rules.Stations ~= nil then
		named = true
		local stations = stationsOf(f, sites, rules)
		if stations == nil then
			return invalid()
		end
		put(ORDER.Stations, stations)
	end
	if not named then
		return invalid()
	end
	return { ok = true, value = orders }
end

function FixtureOrders.groupsOf(orders: Orders, orderName: string, layer: string): Groups
	local out: Groups = {}
	local order = orders[orderName]
	if order == nil then
		return out
	end
	for _, group in order.groups do
		local own: { FixtureRef } = {}
		for _, ref in group do
			if ref.layer == layer then
				table.insert(own, ref)
			end
		end
		if #own > 0 then
			table.insert(out, own)
		end
	end
	return out
end

function FixtureOrders.rankOf(order: Order, ref: FixtureRef): number?
	for k, group in order.groups do
		for _, member in group do
			if member.layer == ref.layer and member.id == ref.id then
				return k - 1
			end
		end
	end
	return nil
end

return table.freeze(FixtureOrders)
