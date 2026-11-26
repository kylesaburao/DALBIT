--!strict
-- Offline tests for the pattern registry and CoordVenue's pure bind (brief 85 items 2, 5 and 7; studio/club/client/
-- Show/Coord/CoordPatterns.luau, studio/club/client/CoordVenueOrders.luau): the six patterns are registered in the
-- spec's pick order and none is refused by PatternSlot.check (the test pattern is not among them); the slot picks the
-- spec's pattern for each section and phrase; on the real venues' sites (CoordSites) the bound orders hold every layer's
-- fixtures and the landing light's member, the counts and ids are the sites', the head sites give each head looks, a
-- site set FixtureOrders refuses gives no bound, and the resolver builds over them. Each check names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_venue_orders.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check and the totals; it
-- exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local CoordVenueSites = require("../../client/CoordVenueSites")
local EclipseManifest = require("../../client/EclipseManifest")
local PatternChecks = require("./PatternChecks")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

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

local LAYER = CoordNames.Layer
local ORDER = CoordNames.Order
local SECTION = CoordNames.Section
local HEAD_LOOK = CoordNames.HeadLook
local values = PatternValues.fromKit(Kit)
local venues = CoordPatternSites.venues(Kit, Plan)

-- the registry ------------------------------------------------------------------------------------------------------

local refused: { string } = {}
local patterns = CoordPatterns.build(values, function(message: string)
	table.insert(refused, message)
end)
local names: { string } = {}
for _, pattern in patterns do
	table.insert(names, pattern.name)
end
check(#refused == 0, "PatternSlot.check refuses none of the six patterns: " .. table.concat(refused, "; "))
check(
	table.concat(names, ",") == "runway,carousel,kick_wave,riser,burst,canopy",
	"the registry holds the six patterns in the spec's pick order, and not the test pattern ("
		.. table.concat(names, ",")
		.. ")"
)

-- the pattern the slot picks for a run of a section's phrase: the spec's pick (intro RUNWAY, main CAROUSEL on the odd
-- phrases and KICK WAVE on the even, build RISER, drop BURST, calm and rest CANOPY, outro RUNWAY)
local function picked(section: CoordNames.Section, phrase: number, reversed: boolean): string?
	local run = table.clone(PatternChecks.runOf(values.phraseBeats, phrase))
	run.section, run.reversed = section, reversed
	local pattern = PatternSlot.pick(patterns, run)
	return if pattern ~= nil then pattern.name else nil
end
check(
	picked(SECTION.Intro, 1, false) == "runway"
		and picked(SECTION.Main, 1, false) == "carousel"
		and picked(SECTION.Main, 2, false) == "kick_wave"
		and picked(SECTION.Build, 1, false) == "riser"
		and picked(SECTION.Drop, 1, false) == "burst"
		and picked(SECTION.Calm, 1, false) == "canopy"
		and picked(SECTION.Rest, 1, false) == "canopy"
		and picked(SECTION.Outro, 1, true) == "runway"
		and picked(SECTION.Between, 1, false) == nil,
	"the slot picks RUNWAY, CAROUSEL, KICK WAVE, RISER, BURST, CANOPY and RUNWAY by section and phrase, and nothing between"
)

-- the bound sites ----------------------------------------------------------------------------------------------------

local function bound(venue: CoordPatternSites.Venue, manifest: ShowTypes.Manifest): CoordVenueOrders.Bound
	local out = CoordVenueOrders.sites({
		venue = venue.id,
		sites = venue.sites,
		manifest = manifest,
		rules = Kit.ShowCoord.Orders[venue.id],
		heads = Kit.ShowCoord.Heads,
	})
	assert(out.ok, venue.id .. ": CoordVenueOrders.sites")
	return out.value
end

local function memberCount(orders: CoordTypes.Orders, layer: string): number
	local n = 0
	for _, group in orders[ORDER.All].groups do
		for _, ref in group do
			n += if ref.layer == layer then 1 else 0
		end
	end
	return n
end

for _, case in
	{
		{
			venue = venues.eclipse,
			manifest = EclipseManifest.build(Plan, Kit),
			looks = { HEAD_LOOK.Columns, HEAD_LOOK.Crown },
		},
		{
			venue = venues.stadium,
			manifest = SeoulManifest.build(SeoulShowPlan, Kit),
			looks = { HEAD_LOOK.Rings, HEAD_LOOK.Spiral },
		},
	}
do
	local venue, manifest = case.venue, case.manifest
	local out = bound(venue, manifest)
	local siteCount: { [string]: number } = {}
	local idsMatch = true
	for _, site in venue.sites.sites do
		local layer = site.ref.layer
		siteCount[layer] = (siteCount[layer] or 0) + 1
		idsMatch = idsMatch and out.ids[layer][site.ref.index] == site.ref.id
	end
	local countsMatch = true
	for layer, n in siteCount do
		countsMatch = countsMatch and out.counts[layer] == n and memberCount(out.orders, layer) == n
	end
	check(countsMatch and idsMatch, venue.id .. ": each layer's count, ids and All members are the sites'")
	check(
		out.counts[LAYER.Landing] == CoordVenueOrders.LandingCount and memberCount(out.orders, LAYER.Landing) == 1,
		venue.id .. ": the landing light is one member of the All order"
	)
	check(
		out.counts[LAYER.Lasers] == #venue.layout.emitters and out.counts[LAYER.Heads] == #manifest.fixtures,
		venue.id .. ": the lasers are the rig's emitters and the heads the manifest's fixtures"
	)
	local looks = out.headLooks
	local has = looks ~= nil
	for _, name in case.looks do
		has = has and looks ~= nil and looks[name] ~= nil
	end
	check(
		#out.headSites == #manifest.fixtures and has,
		venue.id .. ": a head site per manifest fixture, and the venue's head looks built over the world anchors"
	)
	local r = CoordVenueOrders.resolver({
		venue = venue.id,
		patterns = patterns,
		orders = out.orders,
		counts = out.counts,
		barBeats = values.barBeats,
		stepBeats = values.stepBeats,
		trackIndex = 0,
	})
	check(r ~= nil, venue.id .. ": the resolver builds over the bound orders and counts")
end

-- a pylon head has no ring and a ring head has one, in the stadium only
do
	local out = bound(venues.stadium, SeoulManifest.build(SeoulShowPlan, Kit))
	local ringed, pylons = 0, 0
	for _, head in out.headSites do
		ringed += if head.ring ~= nil then 1 else 0
		pylons += if head.pylon == true then 1 else 0
	end
	check(
		ringed > 0 and pylons > 0 and ringed + pylons == #out.headSites,
		`the stadium's heads are ring heads with a ring or pylon heads ({ringed} ring, {pylons} pylon)`
	)
	local eclipse = bound(venues.eclipse, EclipseManifest.build(Plan, Kit))
	local anyRing = false
	for _, head in eclipse.headSites do
		anyRing = anyRing or head.ring ~= nil
	end
	check(not anyRing, "ECLIPSE's heads carry no ring (its looks are a room's)")
end

-- the sites hook, failure and the no-sites order ----------------------------------------------------------------------------------------

do
	local doubled = table.clone(venues.eclipse.sites)
	local sites = table.clone(doubled.sites)
	table.insert(sites, sites[1])
	doubled.sites = sites
	local out = CoordVenueOrders.sites({
		venue = venues.eclipse.id,
		sites = doubled,
		manifest = EclipseManifest.build(Plan, Kit),
		rules = Kit.ShowCoord.Orders[venues.eclipse.id],
		heads = Kit.ShowCoord.Heads,
	})
	check(not out.ok, "a site twice is refused (no bound; CoordVenue then addresses every layer as one group)")
	local all = CoordVenueOrders.allOrder({ [LAYER.Lasers] = 3, [LAYER.Heads] = 2 })
	check(
		#all[ORDER.All].groups == 1 and #all[ORDER.All].groups[1] == 5,
		"allOrder is one group of every fixture of every layer"
	)
end

-- the sites hook: each venue's gives its sites over the rig's emitters (the ids the runtime addresses), an unknown venue
-- none, with a warning
do
	local warned = 0
	local function warn(_: string)
		warned += 1
	end
	local eclipseId, stadiumId = values.eclipse, values.hanmadang
	local eclipseHook =
		CoordVenueSites.hook(eclipseId, eclipseId, stadiumId, Plan, EclipseManifest.build(Plan, Kit), warn)
	local stadiumHook = CoordVenueSites.hook(
		stadiumId,
		eclipseId,
		stadiumId,
		SeoulShowPlan,
		SeoulManifest.build(SeoulShowPlan, Kit),
		warn
	)
	local eclipseOut = if eclipseHook ~= nil then eclipseHook(venues.eclipse.layout.emitters) else nil
	local stadiumOut = if stadiumHook ~= nil then stadiumHook(venues.stadium.layout.emitters) else nil
	check(
		eclipseOut ~= nil
			and eclipseOut.ok
			and stadiumOut ~= nil
			and stadiumOut.ok
			and #eclipseOut.value.sites == #venues.eclipse.sites.sites
			and #stadiumOut.value.sites == #venues.stadium.sites.sites
			and warned == 0,
		"each venue's sites hook gives its CoordSites over the rig's emitters, with no warning"
	)
	check(
		CoordVenueSites.hook("nowhere", eclipseId, stadiumId, Plan, EclipseManifest.build(Plan, Kit), warn) == nil
			and warned == 1,
		"a venue with no sites gets no hook, warned once"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_venue_orders: " .. failed .. " failed")
end
