--!strict
-- CoordVenueOrders: the pure part of CoordVenue's bind (brief 85 items 2, 5 and 7): a venue's fixture sites in, the
-- orders every plan addresses, each layer's fixture count and ids, the head sites and the named head looks out; and the
-- resolver over them. CoordVenue calls it on a track change, and a test calls the same functions.
--   CoordVenueOrders.LandingCount: the landing light is one layer member
--   CoordVenueOrders.sites(input) -> Outcome<Bound>
--     input: venue (a Kit.ShowVenues entry's Id), sites (CoordSites.eclipse's or .stadium's VenueSites), manifest (the
--     heads' manifest the sites' Heads layer was built from), rules (Kit.ShowCoord.Orders[venue]), heads
--     (Kit.ShowCoord.Heads, by venue id). FixtureOrders.build runs over sites.sites with sites.planAnchors, and the All
--     order also holds the landing light's one member; HeadLooks.build runs over the head sites with sites.worldAnchors.
--     InvalidInput when FixtureOrders.build fails (the reason is its own). A venue whose looks don't build (a missing or
--     bad Kit value) still gives its orders: Bound.headLooks is nil and the head looks are the session's aims
--   CoordVenueOrders.allOrder(counts) -> Orders
--     the one order every layer has when no sites are given: All, one group of every fixture
--   CoordVenueOrders.resolver(input) -> CoordResolve.Resolver
--     input: venue, patterns, orders, counts (by layer), barBeats, stepBeats and trackIndex (the track's 0-based place in
--     its venue's playlist): CoordResolve.groupsFrom for each layer, CoordResolve.new, CoordResolve.track
--   Bound: sites (the VenueSites), orders, counts (each layer's fixture count: Lasers, Heads, Wash, Strobes, Led and
--     LedBars from the sites, Landing one), ids (each layer's CoordSites ids by index: the stadium's models are named
--     by them), headSites (one a manifest fixture), headLooks (HeadLooks.build's, nil when the venue has none)
-- Pure: no Roblox API, no Kit (the tables are passed in). Test: studio/club/tests/show/coord_venue_orders.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.CoordVenueOrders. Mirror of studio/club/client/CoordVenueOrders.luau.
local CoordNames = require("./Show/Coord/CoordNames")
local CoordResolve = require("./Show/Coord/CoordResolve")
local CoordSites = require("./Show/Coord/CoordSites")
local CoordTypes = require("./Show/Coord/CoordTypes")
local FixtureOrders = require("./Show/Coord/FixtureOrders")
local HeadLooks = require("./Show/Coord/HeadLooks")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Orders = CoordTypes.Orders
type Layer = CoordNames.Layer

local LAYER = CoordNames.Layer
local ORDER = CoordNames.Order
local LANDING_COUNT = 1
local LANDING_ID = "Landing"

export type Bound = {
	sites: CoordSites.VenueSites,
	orders: Orders,
	counts: { [Layer]: number },
	ids: { [Layer]: { string } },
	headSites: { CoordTypes.HeadSite },
	headLooks: { [CoordNames.HeadLookName]: CoordTypes.HeadLook }?,
}

export type SitesInput = {
	venue: string,
	sites: CoordSites.VenueSites,
	manifest: ShowTypes.Manifest,
	rules: CoordTypes.OrderRules,
	heads: HeadLooks.Values,
}

export type ResolverInput = {
	venue: string,
	patterns: { CoordTypes.Pattern },
	orders: Orders,
	counts: { [Layer]: number },
	barBeats: number,
	stepBeats: number,
	trackIndex: number,
}

local CoordVenueOrders = {}

CoordVenueOrders.LandingCount = LANDING_COUNT

function CoordVenueOrders.allOrder(counts: { [Layer]: number }): Orders
	local all: { CoordTypes.FixtureRef } = {}
	for layer, count in counts do
		for i = 1, count do
			table.insert(all, { layer = layer, index = i, id = layer .. i })
		end
	end
	local name = ORDER.All
	return { [name] = { name = name, groups = { all } } }
end

-- the heads as HeadLooks reads them: the manifest fixture's pivot, a pylon head by its site's pylon, and in a bowl
-- venue a ring head's ring its whole-stud plan radius from the floor centre
local function headSitesOf(
	sites: CoordSites.VenueSites,
	manifest: ShowTypes.Manifest,
	bowl: boolean
): { CoordTypes.HeadSite }
	local out: { CoordTypes.HeadSite } = {}
	local centre = sites.planAnchors.centre
	for _, site in sites.sites do
		if site.ref.layer == LAYER.Heads then
			local fixture = manifest.fixtures[site.ref.index]
			local pylon = site.pylon ~= nil and site.pylon ~= 0
			local ring = nil
			if bowl and not pylon then
				ring = math.round(math.sqrt((site.position.x - centre.x) ^ 2 + (site.position.y - centre.y) ^ 2))
			end
			out[site.ref.index] = { id = site.ref.id, pivot = fixture.position, ring = ring, pylon = pylon }
		end
	end
	return out
end

function CoordVenueOrders.sites(input: SitesInput): Outcome<Bound>
	local sites = input.sites
	local built = FixtureOrders.build(input.venue, sites.sites, sites.planAnchors, input.rules)
	if not built.ok then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local counts: { [Layer]: number } = { [LAYER.Landing] = LANDING_COUNT }
	local ids: { [Layer]: { string } } = { [LAYER.Landing] = { LANDING_ID } }
	for _, site in sites.sites do
		local layer = site.ref.layer
		counts[layer] = math.max(counts[layer] or 0, site.ref.index)
		local list = ids[layer] or {}
		ids[layer] = list
		list[site.ref.index] = site.ref.id
	end
	local orders = built.value
	local all = orders[ORDER.All]
	table.insert(all.groups[1], { layer = LAYER.Landing, index = LANDING_COUNT, id = LANDING_ID })
	local venueValues = input.heads[input.venue]
	local headSites = headSitesOf(sites, input.manifest, venueValues ~= nil and venueValues.Bowl ~= nil)
	local looks = HeadLooks.build(input.venue, headSites, sites.worldAnchors, input.heads)
	return {
		ok = true,
		value = {
			sites = sites,
			orders = orders,
			counts = counts,
			ids = ids,
			headSites = headSites,
			headLooks = if looks.ok then looks.value else nil,
		},
	}
end

function CoordVenueOrders.resolver(input: ResolverInput): CoordResolve.Resolver
	local groups = {}
	for layer, count in input.counts do
		groups[layer] = CoordResolve.groupsFrom(input.orders, layer, count)
	end
	local r = CoordResolve.new({
		venue = input.venue,
		patterns = input.patterns,
		counts = input.counts,
		groups = groups,
		barBeats = input.barBeats,
		stepBeats = input.stepBeats,
	})
	CoordResolve.track(r, input.trackIndex)
	return r
end

return table.freeze(CoordVenueOrders)
