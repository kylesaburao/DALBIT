--!strict
-- HeadLooks: the named head looks (brief 85 item 5), a floor target per head for each look, built once per venue from
-- the heads' own data (CoordTypes.HeadSite: ECLIPSE's manifest, the stadium's SeoulManifest) and Kit.ShowCoord.Heads'
-- values. ECLIPSE: Columns (straight down), Crown (each pool a share of the way in toward the floor centre), Spread (the
-- same share out). The stadium, every look one figure centred on the stage: Rings, Spiral, OneRing, TightRing. Both:
-- Meet (every pool on the venue's meeting point in front of the DJ). The looks are CoordNames.HeadLook's; a pylon head
-- keeps its own circle where a look says so.
-- API:
--   HeadLooks.build(venue, heads, anchors, values) -> Outcome<{ [HeadLookName]: HeadLook }>
--     every look the venue has, each with one target per head in heads' order; InvalidInput for no heads or a value
--     out of range
--   HeadLooks.pose(look, i, fixture) -> RestPose?
--     head i's pan and tilt aimed at its target in look (Show/Aim, under the fixture's limits); nil when unreachable
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_headlooks.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.HeadLooks. Mirror of studio/club/client/Show/Coord/HeadLooks.luau.
local CoordNames = require("./CoordNames")
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type HeadLook = CoordTypes.HeadLook
type HeadSite = CoordTypes.HeadSite

-- Kit.ShowCoord.Heads (its package fills the table and this type)
export type Values = {}

local HeadLooks = {}

function HeadLooks.build(
	venue: string,
	heads: { HeadSite },
	anchors: CoordTypes.Anchors,
	values: Values
): Outcome<{ [CoordNames.HeadLookName]: HeadLook }>
	return CoordStub.notBuilt(venue, heads, anchors, values)
end

function HeadLooks.pose(look: HeadLook, i: number, fixture: ShowTypes.Fixture): ShowTypes.RestPose?
	return CoordStub.notBuilt(look, i, fixture)
end

return table.freeze(HeadLooks)
