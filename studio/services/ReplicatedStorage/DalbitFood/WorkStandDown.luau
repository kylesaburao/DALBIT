--!strict
-- The food hand stands down for a work tool (brief 61, docs/detail-notes/61/mech-design.md "The food hand stands
-- down"): while the character has a Tool out whose Kit.Food.Tools.GearAttribute is ToolNames.GEAR.Work (a role kit's
-- tool, WorkGear's), HandClient and HandTools take no press and draw no glow, so a knife's click never reaches the
-- diner's hand; the work client (WorkTools) has the press. Seated diners never hold work tools, so their hand is
-- unchanged. No Roblox globals: the character is passed in and only its methods are called, so the offline test
-- (tests/work_stand_down.luau) drives it with a stand-in.
--   WorkStandDown.isWork(gear) -> boolean            a gear attribute's value is a work tool's (pure)
--   WorkStandDown.out(character, gearAttr) -> boolean   the character's Tool out is a work tool (gearAttr:
--       Kit.Food.Tools.GearAttribute); false for no character or no Tool out. Cheap and allocation-free: HandClient asks
--       at each input and scan
-- ModuleScript at ReplicatedStorage.DalbitFood.WorkStandDown. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/WorkStandDown.luau.
local ToolNames = require("./ToolNames")

local WorkStandDown = {}

local TOOL = "Tool" -- Roblox's class of a Tool in hand (the character's child while out)

function WorkStandDown.isWork(gear: unknown): boolean
	return gear == ToolNames.GEAR.Work
end

function WorkStandDown.out(character: Model?, gearAttr: string): boolean
	if character == nil then
		return false
	end
	local tool = character:FindFirstChildOfClass(TOOL)
	return tool ~= nil and WorkStandDown.isWork(tool:GetAttribute(gearAttr))
end

return table.freeze(WorkStandDown)
