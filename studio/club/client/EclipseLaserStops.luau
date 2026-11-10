--!strict
-- What stops an ECLIPSE laser's beam on the laser engine (brief 51 items 79 and 92, brief 55 items 8 and 13): for
-- EclipseLasers, the one raycast filter every engine laser casts with. Roblox glue over the bound lasers' models.
-- The Exclude list: every bound laser's model (a beam never stops on its own body or another laser's), and every
-- player's character (BeamCast.characters with no NPC folders: ECLIPSE's NPCs stop a beam, as today's lasers' rays,
-- LaserAims.exclude). So the halo's heads, floods, cables and line arrays (brief 55 item 13), the walls, the glass, the
-- ceiling and the floor all stop a beam, which stays lit to there; only a drawn beam that dips under the crowd
-- clearance goes dark (EclipseLasers' latch, item 8).
--   EclipseLaserStops.new() -> Stops
--   EclipseLaserStops.setLasers(stops, models)
--     the bound lasers' models; the list is built again at the next params
--   EclipseLaserStops.watch(stops, scope)
--     a player joining or a character spawning (Players.PlayerAdded, each player's CharacterAdded, into scope) builds
--     the list again at the next params
--   EclipseLaserStops.params(stops) -> RaycastParams
--     the one Exclude params, its list built again only after a change above
-- Allocation per frame: none; the list when a laser binds or a character spawns. State: each Stops record's own; the
-- module holds none. ModuleScript at ReplicatedStorage.DalbitClub.EclipseLaserStops. Mirror of
-- studio/club/client/EclipseLaserStops.luau.
local Players = game:GetService("Players")

local BeamCast = require("./BeamCast")
local Scope = require("../DalbitShared/Scope")

export type Stops = {
	models: { Instance },
	params: RaycastParams,
	stale: boolean,
}

local EclipseLaserStops = {}

function EclipseLaserStops.new(): Stops
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	return { models = {}, params = params, stale = true }
end

function EclipseLaserStops.setLasers(stops: Stops, models: { Instance })
	stops.models = models
	stops.stale = true
end

function EclipseLaserStops.watch(stops: Stops, scope: Scope.Scope)
	local function stale()
		stops.stale = true
	end
	local function watchPlayer(player: Player)
		scope:add(player.CharacterAdded:Connect(stale))
	end
	scope:add(Players.PlayerAdded:Connect(function(player: Player)
		watchPlayer(player)
		stale()
	end))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
end

function EclipseLaserStops.params(stops: Stops): RaycastParams
	if stops.stale then
		stops.stale = false
		local list: { Instance } = table.clone(stops.models)
		BeamCast.characters(list)
		stops.params.FilterDescendantsInstances = list
	end
	return stops.params
end

return table.freeze(EclipseLaserStops)
