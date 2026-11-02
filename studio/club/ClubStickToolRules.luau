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
--   ClubStickToolRules.STEP.<s>       -- what a flip of the Tool does: Apply, Wait or None
--   ClubStickToolRules.flip(want, told, toldAt, now, gap, waiting) -> (Step, seconds) -- the sticks in the hands follow
--                                     -- the Tool at most once per gap: want is the Tool's state now (held), told the
--                                     -- state last applied and toldAt when (nil: never), waiting whether a later look
--                                     -- is due already. None (0) when want is told or a look is due; Apply (0) when
--                                     -- gap or more has passed since toldAt; else Wait with the seconds left of the
--                                     -- gap, after which the caller looks again and applies the state it finds then
-- Types: Act, Step.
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

export type Step = "Apply" | "Wait" | "None"

ClubStickToolRules.STEP = table.freeze({
	Apply = "Apply" :: Step,
	Wait = "Wait" :: Step,
	None = "None" :: Step,
})
local STEP = ClubStickToolRules.STEP

function ClubStickToolRules.flip(
	want: boolean,
	told: boolean,
	toldAt: number?,
	now: number,
	gap: number,
	waiting: boolean
): (Step, number)
	if want == told then
		return STEP.None, 0
	elseif toldAt == nil or now - toldAt >= gap then
		return STEP.Apply, 0
	elseif waiting then
		return STEP.None, 0
	end
	return STEP.Wait, toldAt + gap - now
end

return table.freeze(ClubStickToolRules)
