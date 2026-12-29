--!strict
-- Run: python3 studio/gates/luau_bundle.py studio/build/tests/data_centre_decks.luau kit studio/npc/tests/kit.luau
-- Pinned circulation plan. Walk connected deck seams from the top stair, with
-- both rail shoes subtracted. No rail may cross a full-width junction.
local kitSrc, stubsSrc = ...
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../Plan")
local A = require("../Build/DataCentreLayout")
local Layout = require("../Build/DataCentreDeckLayout")
local D = require("../Build/DataCentreKitDecks")
local C = KitLoad.load(kitSrc, stubsSrc, Plan).DataCentre
local scale = C.MetresPerStud
local primary = Plan.CLEAR_PRIMARY * scale
local aisle = Plan.CLEAR_AISLE * scale
local width = A.landing[3] - A.landing[1]
local margins = width - A.walkwayLevels.net
local decks: { Layout.Rect } = table.clone(A.walkwayDecks)
assert(width - 2 * D.Grating >= aisle, "solid central lane")
assert(margins / 4 >= D.PinRadius, "rod inside guard")
for _, cafe in A.cafes do
	table.insert(decks, Layout.bounds(cafe.footprint))
end
table.insert(decks, C.LocalApron)
table.insert(decks, A.bridges[2])
local edges = Layout.edges(decks, { A.landing, A.room, C.LocalShaft })
local function open(a: Layout.Rect, b: Layout.Rect): boolean
	for axis = 1, 2 do
		local other = 3 - axis
		local lo, hi = math.max(a[axis], b[axis]), math.min(a[axis + 2], b[axis + 2])
		if hi - lo - margins < primary then
			continue
		end
		if a[other] ~= b[other + 2] and a[other + 2] ~= b[other] then
			continue
		end
		local line = math.max(a[other], b[other])
		for _, edge in edges do
			if edge.alongU == (axis == 1) and edge.line == line then
				assert(edge.hi <= lo or edge.lo >= hi, "rail across shared deck")
			end
		end
		return true
	end
	return false
end
local queue: { Layout.Rect } = { A.landing }
local seen: { [number]: boolean } = {}
local cursor = 1
while cursor <= #queue do
	for i, r in decks do
		if not seen[i] and open(queue[cursor], r) then
			table.insert(queue, r)
			seen[i] = true
		end
	end
	cursor += 1
end
assert(#queue == #decks + 1, "all walks, approaches and cafe pans reached")
assert(open(A.bridges[2], A.room), "operations portal")
local apron, shaft = C.LocalApron, C.LocalShaft
assert(apron[1] == shaft[3] and apron[2] == shaft[2], "apron touches lift face")
for _, e in edges do
	if not e.alongU and e.line == shaft[3] then
		assert(e.hi <= shaft[2] or e.lo >= shaft[4], "lift threshold")
	end
end
local s = A.stairs
assert(s[4] - s[2] - margins >= primary, "finished stair width")
local flights = Layout.flights(A.landing, s, A.walkwayLevels.top, Plan.STAIR_RISER * scale, aisle)
for i, f in flights do
	local drop = f.top - f.bottom
	assert(math.round(drop * 1000) <= math.round(Plan.STAIR_RISER * scale * 1000) * f.steps, "house riser limit")
	assert(math.abs(f.finish - f.start) > drop, "positive going beyond rise")
	if i % 2 == 0 then
		assert(f.top == flights[i - 1].bottom and f.bottom == 0, "rest to floor")
		assert(f.finish == s[i - 1], "foot lands at apron")
		local upper = flights[i - 1]
		local path = Layout.guardPath(upper, f, D.Newel)
		local direction = math.sign(f.finish - f.start)
		assert(path[1][1] == upper.start + direction * D.Newel, "newel meets glass")
		assert(path[1][2] > upper.bottom and path[1][2] < upper.top, "newel seats on slope")
		assert(
			path[2][1] == upper.finish and path[3][1] == f.start and path[2][2] == path[3][2],
			"flat guard between slopes"
		)
		assert(path[4][1] == f.finish and path[4][2] == f.bottom, "guard at stair foot")
	else
		for _, r in A.walkwayDecks do
			if r[4] > s[2] and r[2] < s[4] then
				assert(r[1] >= math.abs(f.finish) or r[3] <= -math.abs(f.finish), "deck above upper flight")
			end
		end
	end
end
print("PASS", #decks, "linked decks", #edges, "open-edge guards", #flights, "flights", flights[1].steps, "rises each")
print(
	"PASS clear studs",
	A.walkwayLevels.net / scale,
	(s[4] - s[2] - margins) / scale,
	(apron[3] - apron[1] - margins) / scale,
	"headroom",
	(A.walkwayLevels.lowest - flights[1].bottom) / scale
)
