--!strict
-- Whether any player sees a spot (ClubLife): the club's bodies appear and go only where no player's head has a clear
-- line to them. State in the venue's ClubLifeState (S.cfg's floor raycast exclusions and S.sight), S first.
--
--   ClubLifeSight.unseen(S, feet) -> boolean
--       -- no player's head has a clear line to a body standing at feet (the characters, the NPCs and the lift doors
--       -- don't block it: every lift door leaf, a landing's or a car's, moves only on the clients, so the server's stay
--       -- shut while a player may see through them open, as from the service car standing open at the lower floor)
-- Mirror of studio/club/ClubLifeSight.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local D = require("./ClubLifeDeps")
local N = require("./ClubLifeNames")
local State = require("./ClubLifeState")

local Kit = D.Kit
local C = Kit.ClubLife

type S = State.State

local ClubLifeSight = {}

function ClubLifeSight.unseen(S: S, feet: Vector3): boolean
	local chest = feet + Vector3.new(0, C.AgentHeight / 2, 0)
	local ignore = table.clone(S.cfg.FloorExclude) -- the crowd and the house's NPCs
	for _, leaf in CollectionService:GetTagged(Kit.Lifts.LeafTag) do
		table.insert(ignore, leaf)
	end
	for _, plr in Players:GetPlayers() do
		if plr.Character ~= nil then
			table.insert(ignore, plr.Character)
		end
	end
	S.sight.FilterDescendantsInstances = ignore
	for _, plr in Players:GetPlayers() do
		local head = if plr.Character ~= nil then plr.Character:FindFirstChild(N.Inst.Head) :: BasePart? else nil
		if head ~= nil and workspace:Raycast(head.Position, chest - head.Position, S.sight) == nil then
			return false
		end
	end
	return true
end

return table.freeze(ClubLifeSight)
