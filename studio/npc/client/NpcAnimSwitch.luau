--!strict
-- The switch between the server-played and the client-played NPC animation (brief 61 item 242): the server mirrors
-- Kit.Npc.ClientAnim at start onto ReplicatedStorage.DalbitNpcs' NpcAnimNames.Attr.ClientAnim attribute, and every
-- client reads it there (servers read Kit.Npc.ClientAnim itself, NpcAnimSlots.enabled, so none depends on start
-- order). Off (or not yet published), the server plays every NPC's tracks as it always has; on, it publishes slot
-- records (NpcAnimRecord) and each client plays them.
--   NpcAnimSwitch.enabled() -> boolean   -- whether the clients play the NPCs' animation: the attribute is true
--   NpcAnimSwitch.publish(on)            -- the server's one writer: sets the attribute (on: Kit.Npc.ClientAnim)
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimSwitch.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NpcNames = require("./NpcNames")
local NpcAnimNames = require("./NpcAnimNames")

local NpcAnimSwitch = {}

local function holder(): Instance
	return ReplicatedStorage:WaitForChild(NpcNames.Inst.DalbitNpcs)
end

function NpcAnimSwitch.enabled(): boolean
	return holder():GetAttribute(NpcAnimNames.Attr.ClientAnim) == true
end

function NpcAnimSwitch.publish(on: boolean)
	holder():SetAttribute(NpcAnimNames.Attr.ClientAnim, on)
end

return table.freeze(NpcAnimSwitch)
