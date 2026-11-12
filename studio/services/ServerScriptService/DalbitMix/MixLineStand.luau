--!strict
-- MixLineStand: stands a player where MixLineSpot.stand puts them (docs/detail-notes/61/dj-workflow.md sections 1 and 2, brief 61
-- items 153.4 and 167): a DJ who takes the decks on DJ_SPOT and a back to back guest at their deck's side, so the room sees who is
-- DJing and MixLine's on-air stamp (within MixConfig.Afk.StandRadiusStuds of DJ_SPOT) runs; at a handover the outgoing pair at the
-- booth's rear, and back to DJ_SPOT and the deck side when the handover is called off. Roblox glue; the placement maths is
-- MixLineSpot's and the move is DalbitLifts' LiftBodies.stand (the root HipHeight and half its height over the floor, still, the
-- place streamed in).
--   MixLineStand.new(world, liftAttribute, say) -> (player, stand) -> ()   world: Kit.world (plan x, y, z to a world point);
--       liftAttribute: Kit.Lifts.PlayerAttribute. The returned call turns the player's character to face stand.face and stands its
--       feet on stand.at. A seated character is let out of its seat first. Not moved, said once per reason: no character, a
--       dead one, or one riding a lift car (the lift owns its riders)
-- ModuleScript at ServerScriptService.DalbitMix.MixLineStand. Runtime only; the maths is tested by
-- ReplicatedStorage.DalbitMix's tests/mix_line_stand.luau.
local ServerScriptService = game:GetService("ServerScriptService")

local MixLineSpot = require("../../ReplicatedStorage/DalbitMix/MixLineSpot")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)

type World = (x: number, y: number, z: number) -> Vector3

local SEAT_WELD = "SeatWeld" -- the weld a Seat makes to its occupant (Roblox's name)
local MODULE = "DalbitMix.MixLineStand: "

local MixLineStand = {}

-- lets a seated character out of its seat (the seat's weld goes first, so the move doesn't drag the seat along)
local function unseat(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	if seat == nil then
		return
	end
	local weld = seat:FindFirstChild(SEAT_WELD)
	if weld ~= nil then
		weld:Destroy()
	end
	humanoid.Sit = false
end

function MixLineStand.new(
	world: World,
	liftAttribute: string,
	say: (reason: string, message: string) -> ()
): (player: Player, stand: MixLineSpot.Stand) -> ()
	return function(player: Player, stand: MixLineSpot.Stand)
		local character = player.Character
		local humanoid, root = LiftBodies.rootOf(character)
		if character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
			say(
				"stand:body",
				MODULE .. "a player the DJ line moves in the booth has no living character, so they stay where they are"
			)
			return
		end
		if player:GetAttribute(liftAttribute) ~= nil then
			say("stand:lift", MODULE .. "a player the DJ line moves in the booth rides a lift car, so they stay in it")
			return
		end
		unseat(humanoid)
		local at = world(stand.at[1], stand.at[2], stand.at[3])
		local face = world(stand.face[1], stand.face[2], stand.face[3])
		LiftBodies.stand(character, root, CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z)))
	end
end

return table.freeze(MixLineStand)
