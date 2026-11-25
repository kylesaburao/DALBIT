--!strict
-- FixtureOrders: each venue's named, ordered groups every fixture type is addressed by (brief 85 item 2), derived at
-- runtime from the fixtures' own data, never from hard-coded indices: ECLIPSE from its manifest (EclipseManifest) and the
-- laser layout (LaserFieldLayout), the stadium from SeoulShowPlan's rows (Azimuth, Mount, Pylon) through SeoulManifest.
-- The rules (counts, the ring sort keys) are Kit.ShowCoord.Orders' by venue id. It calls Groupings, Mirror and
-- LaserFieldLayout where they already answer (the mirror pairs, a layout's azimuth order) and changes none of them.
--   CoordNames.Order.All       one group, every site
--   CoordNames.Order.Rows      ECLIPSE: by distance from the DJ (anchors.dj), front to back, Rows groups
--   CoordNames.Order.Quarters  ECLIPSE: round the room from the DJ by the north side, Quarters groups (the halo's arcs)
--   CoordNames.Order.Mirror    pairs across the mirror line (anchors.mirrorNormal through anchors.centre), from the line
--                              outward
--   CoordNames.Order.Halves    the two sides of the mirror line (ECLIPSE north then south; the stadium front then back)
--   CoordNames.Order.Blocks    the stadium: Blocks slices, one per pylon, each the bearings nearest it, B1 at the stage
--                              front and rising by bearing
--   CoordNames.Order.Rings     the stadium: by radius from the stage, sorted by RingSort's keys
--   CoordNames.Order.Stations  a chase's stops, which may mix layers (CAROUSEL's quarters and fence sides)
-- No per-fixture randomness: every order is a function of the sites and anchors, ties by id.
-- API:
--   FixtureOrders.build(venue, sites, anchors, rules) -> Outcome<Orders>
--     every order the venue's rules name, over sites (every layer's fixtures, CoordTypes.Site); InvalidInput for a site
--     with no id, duplicate ids or rules that name no venue order
--   FixtureOrders.rankOf(order, ref) -> number?
--     the first group (0-based rank) holding ref; nil when the order doesn't hold it
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_orders.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.FixtureOrders. Mirror of studio/club/client/Show/Coord/FixtureOrders.luau.
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Site = CoordTypes.Site
type Anchors = CoordTypes.Anchors
type Order = CoordTypes.Order
type Orders = CoordTypes.Orders
type FixtureRef = CoordTypes.FixtureRef

local FixtureOrders = {}

function FixtureOrders.build(
	venue: string,
	sites: { Site },
	anchors: Anchors,
	rules: CoordTypes.OrderRules
): Outcome<Orders>
	return CoordStub.notBuilt(venue, sites, anchors, rules)
end

function FixtureOrders.rankOf(order: Order, ref: FixtureRef): number?
	return CoordStub.notBuilt(order, ref)
end

return table.freeze(FixtureOrders)
