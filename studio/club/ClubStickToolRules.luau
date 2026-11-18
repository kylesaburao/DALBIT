--!strict
-- The glowsticks Tool's decisions (ClubStickTool, beside it): pure Luau on plain values, no Roblox API, so the offline
-- test (studio/club/tests/sticktool.luau) drives it.
--   ClubStickToolRules.ACT.<a>        -- what a set call does: Equip, Unequip or None
--   ClubStickToolRules.act(want, inHand, alive) -> Act -- a set call's act: Equip when the sticks are wanted, the Tool
--                                     -- isn't in the character's hand and the character lives; Unequip when they are
--                                     -- not wanted and this Tool is the one in hand (another tool in hand stays);
--                                     -- None otherwise (asking for the state it is in, or on with no living character)
--   ClubStickToolRules.held(inHand, alive) -> boolean -- whether the sticks are on: the Tool in the character's hand
--                                     -- and the character alive (a dead character's Tool is off)
-- A flip's step (at most once per gap) is ToolFlip's (ServerScriptService.DalbitFood.ToolFlip), which ClubStickTool
-- calls directly.
-- Types: Act.
-- ModuleScript at ServerScriptService.DalbitClub.ClubStickToolRules. Mirror of studio/club/ClubStickToolRules.luau in
-- the project folder.

local ClubStickToolRules = {}

export type Act = "Equip" | "Unequip" | "None"

ClubStickToolRules.ACT = table.freeze({
	Equip = "Equip" :: Act,
	Unequip = "Unequip" :: Act,
	None = "None" :: Act,
})
local ACT = ClubStickToolRules.ACT

function ClubStickToolRules.act(want: boolean, inHand: boolean, alive: boolean): Act
	if want and not inHand and alive then
		return ACT.Equip
	elseif not want and inHand then
		return ACT.Unequip
	end
	return ACT.None
end

function ClubStickToolRules.held(inHand: boolean, alive: boolean): boolean
	return inHand and alive
end

return table.freeze(ClubStickToolRules)
