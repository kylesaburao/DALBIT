--!strict
-- MixLineStand: stands a player where MixLineSpot.stand puts them (docs/detail-notes/61/dj-workflow.md sections 1 and 2, brief 61
-- items 153.4 and 167): a DJ who takes the decks on DJ_SPOT and a back to back guest at their deck's side, so the room sees who is
-- DJing and MixLine's on-air stamp (within MixConfig.Afk.StandRadiusStuds of DJ_SPOT) runs; at a handover the outgoing pair at the
-- booth's rear, and back to DJ_SPOT and the deck side when the handover is called off. Roblox glue; the placement maths is
-- MixLineSpot's and the move is DalbitLifts' LiftBodies.place, the one shared step: the character is freed first from whatever
-- holds it (a seat, a lift ride, a paired dance), then stood on the floor, still, the place streamed in (LiftBodies' header has
-- its waits and warnings).
--   MixLineStand.new(world) -> (player, stand) -> ()   world: the venue's plan x, y, z to a world point (MixVenue's: the
--       building frame's for a venue on the Building, Kit.world's on the site). The returned call turns the player's character
--       to face stand.face and stands its feet on stand.at
-- ModuleScript at ServerScriptService.DalbitMix.MixLineStand. Runtime only; the freeing step is DalbitLifts' LiftHolds
-- (studio/lifts/tests/lift_holds.luau) and the maths ReplicatedStorage.DalbitMix's tests/mix_line_stand.luau.
local ServerScriptService = game:GetService("ServerScriptService")

local MixLineSpot = require("../../ReplicatedStorage/DalbitMix/MixLineSpot")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type World = (x: number, y: number, z: number) -> Vector3

local MixLineStand = {}

function MixLineStand.new(world: World): (player: Player, stand: MixLineSpot.Stand) -> ()
	return function(player: Player, stand: MixLineSpot.Stand)
		local at = world(stand.at[1], stand.at[2], stand.at[3])
		local face = world(stand.face[1], stand.face[2], stand.face[3])
		LiftBodies.place(player, CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z)))
	end
end

return table.freeze(MixLineStand)
