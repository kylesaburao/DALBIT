--!strict
-- LandingLights: the pure half of the real landing light (brief 85 item 6; round 2 item 12: off by
-- Kit.ShowCoord.Landing.Enabled until the released Play). Where a head's beam lands it places a wide SpotLight on the
-- beam's own line, distance r / tan(Angle / 2) back from the hit (r the pool's radius, Angle Kit's, never under 60
-- degrees), so the light follows the head every frame and lights dancers from the fixture's side. Up to Budget a player:
-- the lit spots nearest the player's character take a real light; every other lit spot keeps a toned-down drawn pool
-- (DrawnPoolTone), and no drawn disc lies under a real one. The client glue that owns the SpotLights calls it.
-- Each venue's rig keeps its own lights in its own client Folder under workspace, named for the venue, so two venues'
-- lights are never read as one.
-- API:
--   LandingLights.Names -> { Folder, Carrier, Separator }: the Folder names' stem, the carrier parts' name, and what
--     joins the stem to a venue id
--   LandingLights.folderName(venue) -> string
--     the Folder name of the venue's lights: Names.Folder, Names.Separator, then the venue id (a Kit.ShowVenues key)
--   LandingLights.newPick(capacity) -> LandingPick
--     a pick record with room for capacity spots, reused every frame
--   LandingLights.pick(spots, count, player, budget, out) -> number
--     fills out with spots[1 .. count]: real, the indices of the budget spots nearest player (nearest first, ties by
--     index), drawn the rest (by index); returns out.realCount. Read only the first realCount and drawnCount entries.
--     Allocates nothing once out has grown to its size
--   LandingLights.distance(radius, angleDegrees) -> number
--     radius / tan(angleDegrees / 2): how far back from the hit the light stands so its cone just covers the pool
--   LandingLights.origin(spot, angleDegrees) -> (Vec3, number)
--     the light's position on the beam's line back from the hit, and that distance (distance of the spot's radius)
--   LandingLights.range(radius, distance, margin) -> number
--     the light's Range: from where it stands distance back to the pool's rim (the cone's edge), plus margin
--   LandingLights.RangeMax: the longest Range a SpotLight takes (an engine limit, not a tuning value)
--   LandingLights.stand(radius, throw, angleDegrees, clear, margin) -> (number?, number)
--     where a spot's light stands and how wide it opens: its distance back from the hit, radius / tan(angleDegrees / 2),
--     or throw - clear when that is shorter (throw the beam's length from its fixture to the hit: the light stays clear
--     studs in front of the fixture, so the fixture's own body never shadows it), and its Angle, widened then to
--     2 atan(radius / distance) so the cone still just covers the pool (Angle 60 or more, never narrower); nil distance
--     when the throw leaves no room or the light's range would pass RangeMax (it would never reach the pool's rim), and
--     the spot keeps its fixture's own light or pool
-- Values: Kit.ShowCoord.Landing (Angle, Budget, Shadows, Brightness, BrightnessMax, RangeMargin, DrawnPoolTone).
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_landing.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.LandingLights. Mirror of studio/club/client/Show/Coord/LandingLights.luau.
local CoordTypes = require("./CoordTypes")

type Vec3 = CoordTypes.Vec3
type LandingSpot = CoordTypes.LandingSpot
type LandingPick = CoordTypes.LandingPick

local NAMES = table.freeze({ Folder = "LandingLights", Carrier = "LandingLight", Separator = "_" })
-- Roblox caps a SpotLight's Range at 60 studs (the SpotLight reference: 0 to 60); a longer one is clamped
local RANGE_MAX = 60

local LandingLights = {}
LandingLights.Names = NAMES
LandingLights.RangeMax = RANGE_MAX

function LandingLights.folderName(venue: string): string
	return NAMES.Folder .. NAMES.Separator .. venue
end

function LandingLights.newPick(capacity: number): LandingPick
	return { real = table.create(capacity), realCount = 0, drawn = table.create(capacity), drawnCount = 0 }
end

-- the squared distance from a spot's hit to the player
local function farness(spots: { LandingSpot }, index: number, player: Vec3): number
	local hit = spots[index].hit
	local dx, dy, dz = hit.x - player.x, hit.y - player.y, hit.z - player.z
	return dx * dx + dy * dy + dz * dz
end

-- index added to list (count entries) in ascending order of index
local function addByIndex(list: { number }, count: number, index: number)
	local at = count + 1
	while at > 1 and list[at - 1] > index do
		list[at] = list[at - 1]
		at -= 1
	end
	list[at] = index
end

function LandingLights.pick(
	spots: { LandingSpot },
	count: number,
	player: Vec3,
	budget: number,
	out: LandingPick
): number
	local real, drawn = out.real, out.drawn
	local realCount, drawnCount = 0, 0
	for i = 1, count do
		local d = farness(spots, i, player)
		local leaving: number? = nil
		if realCount < budget then
			realCount += 1
		elseif realCount > 0 and d < farness(spots, real[realCount], player) then
			-- the farthest real spot gives way: it is the one drawn, and i takes its place
			leaving = real[realCount]
		else
			addByIndex(drawn, drawnCount, i)
			drawnCount += 1
			continue
		end
		-- i enters real in order of nearness, behind any spot as near (the earlier index stays ahead)
		local at = realCount
		while at > 1 and farness(spots, real[at - 1], player) > d do
			real[at] = real[at - 1]
			at -= 1
		end
		real[at] = i
		if leaving ~= nil then
			addByIndex(drawn, drawnCount, leaving)
			drawnCount += 1
		end
	end
	out.realCount, out.drawnCount = realCount, drawnCount
	return realCount
end

function LandingLights.distance(radius: number, angleDegrees: number): number
	return radius / math.tan(math.rad(angleDegrees) / 2)
end

function LandingLights.range(radius: number, distance: number, margin: number): number
	return math.sqrt(distance * distance + radius * radius) + margin
end

function LandingLights.stand(
	radius: number,
	throw: number,
	angleDegrees: number,
	clear: number,
	margin: number
): (number?, number)
	local distance = LandingLights.distance(radius, angleDegrees)
	local angle = angleDegrees
	local room = throw - clear
	if room < distance then
		if room <= 0 then
			return nil, angle
		end
		distance = room
		angle = 2 * math.deg(math.atan(radius / distance))
	end
	if LandingLights.range(radius, distance, margin) > RANGE_MAX then
		return nil, angle
	end
	return distance, angle
end

function LandingLights.origin(spot: LandingSpot, angleDegrees: number): (Vec3, number)
	local d = LandingLights.distance(spot.radius, angleDegrees)
	local hit, dir = spot.hit, spot.direction
	return { x = hit.x - dir.x * d, y = hit.y - dir.y * d, z = hit.z - dir.z * d }, d
end

return table.freeze(LandingLights)
