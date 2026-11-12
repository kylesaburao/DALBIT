--!strict
-- MixLineStand: stands a player where MixLineSpot.stand puts them (docs/detail-notes/61/dj-workflow.md sections 1 and 2, brief 61
-- items 153.4 and 167): a DJ who takes the decks on DJ_SPOT and a back to back guest at their deck's side, so the room sees who is
-- DJing and MixLine's on-air stamp (within MixConfig.Afk.StandRadiusStuds of DJ_SPOT) runs; at a handover the outgoing pair at the
-- booth's rear, and back to DJ_SPOT and the deck side when the handover is called off. Roblox glue; the placement maths is
-- MixLineSpot's and the move is DalbitLifts' LiftBodies.stand (the root HipHeight and half its height over the floor, still, the
-- place streamed in).
--   MixLineStand.new(world, liftAttribute, say) -> (player, stand) -> ()   world: Kit.world (plan x, y, z to a world point);
--       liftAttribute: Kit.Lifts.PlayerAttribute. The returned call turns the player's character to face stand.face and stands its
--       feet on stand.at, by MixLineFree's one step: the character is freed first from whatever holds it (its sitting, and every
--       joint or constraint from one of its parts to an anchored part outside it, each found by BasePart:GetJoints; a carried
--       prop's weld to an unanchored part moves with it and stays), then looked at again on
--       each Heartbeat and moved once nothing holds it, or placed anyway at MixLineConfig.Place.FreeSeconds (said once). A later
--       call for the same player replaces a placing still waiting. Not moved, said once per reason: no character, a dead one, or one
--       riding a lift car (the lift owns its riders)
-- ModuleScript at ServerScriptService.DalbitMix.MixLineStand. Runtime only; the freeing step is MixLineFree's
-- (tests/mix_line_free.luau) and the maths ReplicatedStorage.DalbitMix's tests/mix_line_stand.luau.
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local MixLineConfig = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixLineSpot = require("../../ReplicatedStorage/DalbitMix/MixLineSpot")
local LiftBodies = require(ServerScriptService.DalbitLifts.LiftBodies)
local MixLineFree = require("./MixLineFree")

type World = (x: number, y: number, z: number) -> Vector3

-- the classes GetJoints returns that hold nothing: a no-collision pair only stops two parts touching
local NOT_HOLDS = table.freeze({ NoCollisionConstraint = "NoCollisionConstraint" })
local MODULE = "DalbitMix.MixLineStand: "

local MixLineStand = {}

-- the parts a joint or constraint joins
local function ends(hold: Instance): (Instance?, Instance?)
	if hold:IsA("JointInstance") or hold:IsA("WeldConstraint") then
		local j = hold :: WeldConstraint
		return j.Part0, j.Part1
	elseif hold:IsA("Constraint") then
		local c = hold :: Constraint
		return if c.Attachment0 ~= nil then c.Attachment0.Parent else nil,
			if c.Attachment1 ~= nil then c.Attachment1.Parent else nil
	end
	return nil, nil
end

-- an end that pins the character: an anchored part outside it
local function pins(character: Model, other: Instance?): boolean
	return other ~= nil
		and other:IsA("BasePart")
		and (other :: BasePart).Anchored
		and not other:IsDescendantOf(character)
end

-- what holds the character now: its sitting, and each joint of its parts with whether it pins the character in place
local function bodyOf(character: Model, humanoid: Humanoid): MixLineFree.Body
	local joints: { MixLineFree.Joint<Instance> } = {}
	local seen: { [Instance]: boolean } = {}
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			for _, hold in part:GetJoints() do
				if not seen[hold] and NOT_HOLDS[hold.ClassName] == nil then
					seen[hold] = true
					local a, b = ends(hold)
					table.insert(joints, { joint = hold, holds = pins(character, a) or pins(character, b) })
				end
			end
		end
	end
	return { sitting = humanoid.Sit or humanoid.SeatPart ~= nil, joints = joints }
end

local function free(humanoid: Humanoid, plan: MixLineFree.Plan)
	for _, hold in plan.release do
		(hold :: Instance):Destroy()
	end
	if plan.unsit then
		humanoid.Sit = false
	end
end

function MixLineStand.new(
	world: World,
	liftAttribute: string,
	say: (reason: string, message: string) -> ()
): (player: Player, stand: MixLineSpot.Stand) -> ()
	local placing: { [Player]: number } = {} -- each player's latest placing; an older one still waiting stops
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
		local at = world(stand.at[1], stand.at[2], stand.at[3])
		local face = world(stand.face[1], stand.face[2], stand.face[3])
		local goal = CFrame.lookAt(at, Vector3.new(face.X, at.Y, face.Z))
		local mine = (placing[player] or 0) + 1
		placing[player] = mine
		local started = os.clock()
		local function step()
			if placing[player] ~= mine or character.Parent == nil then
				return -- a later placing took over, or the character is gone
			end
			local plan =
				MixLineFree.look(bodyOf(character, humanoid), os.clock() - started, MixLineConfig.Place.FreeSeconds)
			if plan.step == MixLineFree.Step.Free then
				free(humanoid, plan)
				RunService.Heartbeat:Once(step)
				return
			end
			if plan.step == MixLineFree.Step.GiveUp then
				free(humanoid, plan)
				say("stand:held", MODULE .. tostring(plan.reason))
			end
			placing[player] = nil
			LiftBodies.stand(character, root, goal)
		end
		step()
	end
end

return table.freeze(MixLineStand)
