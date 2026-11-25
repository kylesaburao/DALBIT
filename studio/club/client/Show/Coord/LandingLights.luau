--!strict
-- LandingLights: the pure half of the real landing light (brief 85 item 6; round 2 item 12: off by
-- Kit.ShowCoord.Landing.Enabled until the released Play). Where a head's beam lands it places a wide SpotLight on the
-- beam's own line, distance r / tan(Angle / 2) back from the hit (r the pool's radius, Angle Kit's, never under 60
-- degrees), so the light follows the head every frame and lights dancers from the fixture's side. Up to Budget a player:
-- the lit spots nearest the player's character take a real light; every other lit spot keeps a toned-down drawn pool
-- (DrawnPoolTone), and no drawn disc lies under a real one. The client glue that owns the SpotLights calls it.
-- API:
--   LandingLights.newPick(capacity) -> LandingPick
--     a pick record with room for capacity spots, reused every frame
--   LandingLights.pick(spots, count, player, budget, out) -> number
--     fills out with spots[1 .. count]: real, the indices of the budget spots nearest player (ties by index), drawn the
--     rest; returns out.realCount. Allocates nothing
--   LandingLights.origin(spot, angleDegrees) -> (Vec3, number)
--     the light's position on the beam's line back from the hit, and that distance
-- Values: Kit.ShowCoord.Landing (Angle, Budget, Shadows, Brightness, BrightnessMax, RangeMargin, DrawnPoolTone).
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_landing.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.LandingLights. Mirror of studio/club/client/Show/Coord/LandingLights.luau.
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")

type Vec3 = CoordTypes.Vec3
type LandingSpot = CoordTypes.LandingSpot
type LandingPick = CoordTypes.LandingPick

local LandingLights = {}

function LandingLights.newPick(capacity: number): LandingPick
	return { real = table.create(capacity), realCount = 0, drawn = table.create(capacity), drawnCount = 0 }
end

function LandingLights.pick(
	spots: { LandingSpot },
	count: number,
	player: Vec3,
	budget: number,
	out: LandingPick
): number
	return CoordStub.notBuilt(spots, count, player, budget, out)
end

function LandingLights.origin(spot: LandingSpot, angleDegrees: number): (Vec3, number)
	return CoordStub.notBuilt(spot, angleDegrees)
end

return table.freeze(LandingLights)
