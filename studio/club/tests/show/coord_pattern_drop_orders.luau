--!strict
-- Offline tests that the layer-local group numbers BURST and RISER's plans use (Burst.Groups, Riser.Groups) pick the
-- fixtures the README names, on the real venues through FixtureOrders.groupsOf: ECLIPSE's lasers, heads, pars, strobes
-- and LED by Rows, RingSites and Depth, and the stadium's lasers, heads, LED strips, LED bars and washes by Rings and
-- Blocks (the stadium's LED bars are its own layer, apart from the strips). Each check names the failure it catches.
-- The sites and orders are CoordPatternSites' (CoordSites over the venues' rigs, manifests and plans, the runtime's).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_drop_orders.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per check and ends with the totals; it exits with an error when a check fails.
local Burst = require("../../client/Show/Coord/Patterns/Burst")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local Riser = require("../../client/Show/Coord/Patterns/Riser")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Site = CoordTypes.Site
type Orders = CoordTypes.Orders
type FixtureRef = CoordTypes.FixtureRef

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local ORDER = CoordNames.Order
local LAYER = CoordNames.Layer

local function warn() end

-- the ids of a layer's groups of an order picked by `groups` (their layer-local numbers), joined, groups by "|"
local function pick(orders: Orders, order: string, layer: string, groups: { number }): string
	local all = FixtureOrders.groupsOf(orders, order, layer)
	local out: { string } = {}
	for _, g in groups do
		local ids: { string } = {}
		local members: { FixtureRef } = all[g] or {}
		for _, ref in members do
			table.insert(ids, ref.id)
		end
		table.sort(ids)
		table.insert(out, table.concat(ids, ","))
	end
	return table.concat(out, "|")
end

-- ECLIPSE ---------------------------------------------------------------------------------------------------------

local venues = CoordPatternSites.venues(Kit, Plan)
local eclipse = venues.eclipse.orders

local G = Burst.Groups
check(
	pick(eclipse, ORDER.Rows, LAYER.Lasers, G.RowsFan) == "Booth1,Booth2,Booth3,Booth4,Stacks1,Stacks2"
		and pick(eclipse, ORDER.Rows, LAYER.Lasers, G.RowsRungs) == "Walls4,Walls6|Walls3,Walls5|Walls1,Walls2",
	"BURST ECLIPSE: the fan is the DJ's six lasers and the rungs are rows 1 to 3, Walls4 and 6, 3 and 5, 1 and 2"
)
check(
	pick(eclipse, ORDER.Rows, LAYER.Heads, G.HeadRowsDjSide)
			== "flood_22.5,flood_337.5,outer_0|inner_135,inner_225,outer_270,outer_90"
		and pick(eclipse, ORDER.Rows, LAYER.Heads, G.HeadRowsAnswer)
			== "inner_315,inner_45|flood_157.5,flood_202.5,outer_180",
	"BURST ECLIPSE: the DJ side's head rows are 0 and 2 (H1 H9 H12, H2 H4 H6 H7), the answering rows 1 and 3"
)
check(
	pick(eclipse, ORDER.Rows, LAYER.Wash, G.ParsFront) == "Par292.5,Par67.5"
		and pick(eclipse, ORDER.Rows, LAYER.Wash, G.ParsBack) == "Par112.5,Par247.5",
	"BURST ECLIPSE: the front pars (67.5, 292.5) and back pars (112.5, 247.5) are the pars' groups 1 and 2"
)
do
	local led = FixtureOrders.groupsOf(eclipse, ORDER.Depth, LAYER.Led)
	local byGroup: { [number]: string } = {}
	for k, group in led do
		byGroup[k] = group[1].id
	end
	local D = G.LedDepth
	check(
		byGroup[D.Wall] == "wall"
			and byGroup[D.Dj] == "dj"
			and byGroup[D.HaloE] == "haloE"
			and byGroup[D.Corona] == "corona"
			and byGroup[D.HaloN] == "haloN"
			and byGroup[D.HaloS] == "haloS"
			and byGroup[D.Inner] == "inner"
			and byGroup[D.HaloW] == "haloW",
		"ECLIPSE LED: Depth's groups are the elements the plans name (wall, dj, haloE, corona, haloN, haloS, inner, haloW)"
	)
	local R = Riser.Groups.LedDepth
	check(
		R.Wall == D.Wall
			and R.Dj == D.Dj
			and R.HaloE == D.HaloE
			and R.Corona == D.Corona
			and R.HaloN == D.HaloN
			and R.HaloS == D.HaloS
			and R.Inner == D.Inner
			and R.HaloW == D.HaloW,
		"BURST and RISER number the LED's Depth groups alike"
	)
end
check(
	pick(eclipse, ORDER.RingSites, LAYER.Strobes, Riser.Groups.StrobesOuter) == "Strobe45|Strobe135|Strobe225|Strobe315"
		and pick(eclipse, ORDER.RingSites, LAYER.Strobes, Riser.Groups.StrobesInner) == "Strobe90|Strobe270",
	"RISER ECLIPSE: the strobes' outer four are groups 1 to 4 in ring order and the inner two groups 5 and 6"
)

-- the stadium ------------------------------------------------------------------------------------------------------

local stadium = venues.stadium.orders
local stageFront = LaserVenueInput.stageFront(SeoulShowPlan, warn)
assert(stageFront ~= nil, "the stadium's stage front")
local centre = venues.stadium.sites.planAnchors.centre
local siteById: { [string]: Site } = {}
for _, s in venues.stadium.sites.sites do
	siteById[s.ref.layer .. "/" .. s.ref.id] = s
end

-- a layer's Rings group's count and its nearest and farthest radius from the stage centre
local function ringStats(order: Orders, layer: string, group: number): (number, number, number)
	local members: { FixtureRef } = FixtureOrders.groupsOf(order, ORDER.Rings, layer)[group] or {}
	local low, high = math.huge, -math.huge
	for _, ref in members do
		local s = siteById[layer .. "/" .. ref.id]
		local r = math.sqrt((s.position.x - centre.x) ^ 2 + (s.position.y - centre.y) ^ 2)
		low, high = math.min(low, r), math.max(high, r)
	end
	return #members, low, high
end

-- a radius is on a ring when it is within a few studs of it
local RING_TOLERANCE = 3
local function near(r: number, want: number): boolean
	return math.abs(r - want) < RING_TOLERANCE
end

do
	local L = G.RingLasers
	local deckN, deckLow = ringStats(stadium, LAYER.Lasers, L.Deck)
	local innerN, innerLow = ringStats(stadium, LAYER.Lasers, L.Inner)
	local outerN, outerLow = ringStats(stadium, LAYER.Lasers, L.Outer)
	local pylonN, pylonLow, pylonHigh = ringStats(stadium, LAYER.Lasers, L.Pylon)
	local rimN, rimLow = ringStats(stadium, LAYER.Lasers, L.Rim)
	check(
		near(deckLow, 32)
			and deckN == 8
			and near(innerLow, 53)
			and innerN == 12
			and near(outerLow, 145)
			and outerN == 12,
		"BURST stadium lasers: Rings groups 1 to 3 are the deck (r 32), the inner hoop (r 53) and the outer hoop (r 145)"
	)
	check(
		pylonLow >= 165 - RING_TOLERANCE
			and pylonHigh <= 183 + RING_TOLERANCE
			and pylonN >= 16
			and near(rimLow, 220)
			and rimN == 12,
		"BURST stadium lasers: Rings group 4 is the pylons' lasers (r 165 to 183) and group 5 the rim hoop (r 220)"
	)
	check(
		Riser.Groups.RingLasers.Outer == L.Outer and Riser.Groups.RingLasers.Pylon == L.Pylon,
		"RISER's iris groups are the outer ring and the pylons, numbered as BURST's hoops"
	)
	local headsOk = true
	for k, r in { 89, 115, 139 } do
		local n, low = ringStats(stadium, LAYER.Heads, k)
		headsOk = headsOk and near(low, r) and n == 16
	end
	local pylonHeads, pylonHeadsLow = ringStats(stadium, LAYER.Heads, 4)
	check(
		headsOk and pylonHeads == 24 and pylonHeadsLow >= 165 - RING_TOLERANCE,
		"stadium heads: Rings groups 1 to 4 are the rings r 89, r 115, r 139 (16 each) and the pylon heads (24, on the pylons, r 165 to 183)"
	)
	local stripsOk = true
	for k, r in { 53, 68, 98, 122, 146 } do
		local n, low = ringStats(stadium, LAYER.Led, k)
		stripsOk = stripsOk and near(low, r) and n >= 1
	end
	check(
		stripsOk and #G.StripRings == 5 and #FixtureOrders.groupsOf(stadium, ORDER.Rings, LAYER.Led) == 5,
		"stadium LED strips: five Rings groups, r 53, 68, 98, 122 and 146, the outside ring last"
	)
end

do
	local function inEightBlocks(layer: string, total: number): boolean
		local groups = FixtureOrders.groupsOf(stadium, ORDER.Blocks, layer)
		local count = 0
		for _, g in groups do
			count += #g
		end
		return #groups == 8 and count == total
	end
	check(
		inEightBlocks(LAYER.Wash, 24) and inEightBlocks(LAYER.LedBars, 24),
		"stadium washes and LED bars: all 24 of each sit in the eight blocks, each block's plan reaching its own"
	)
	-- the front four blocks face the stage front: their washes' mean direction from the centre has a positive dot with it
	local front: { [number]: boolean } = {}
	for _, k in G.BlocksFront do
		front[k] = true
	end
	local ok = #G.BlocksFront == 4 and #G.BlocksBack == 4
	for k, group in FixtureOrders.groupsOf(stadium, ORDER.Blocks, LAYER.Wash) do
		local x, y = 0, 0
		for _, ref in group do
			local s = siteById[LAYER.Wash .. "/" .. ref.id]
			x += s.position.x - centre.x
			y += s.position.y - centre.y
		end
		local facing = x * math.cos(stageFront) + y * math.sin(stageFront) > 0
		ok = ok and facing == (front[k] == true)
	end
	check(ok, "BURST stadium: the washes' front four blocks (B7, B8, B1, B2) are the ones facing the stage front")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_pattern_drop_orders: " .. failed .. " failed")
end
