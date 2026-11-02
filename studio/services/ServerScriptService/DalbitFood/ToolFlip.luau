--!strict
-- A carried item's Tool flipping in and out of the hand (X15-01): the server's decision on each Equipped or Unequipped,
-- pure Luau on plain values with no Roblox API, so the offline test (tests/tool_flip.luau) drives it. The client equips
-- its own Tools (the hotbar's Humanoid:EquipTool) at any rate, and each flip the server applies welds or unwelds the
-- held copy that everyone sees (ToolHold), so one Tool's applied state changes at most once per gap; a flip inside the
-- gap waits out the rest of it, then the caller looks at the Tool again and applies the state it finds then, so a burst
-- ends in the Tool's real state.
--
--   ToolFlip.STEP.<s>   what a flip does: Apply, Wait or None
--   ToolFlip.flip(want, told, toldAt, now, gap, waiting) -> (Step, seconds)   want: the Tool in its owner's hand now;
--       told: the state last applied, at toldAt (nil: never); waiting: a later look is due already. None (0) when want
--       is told or a look is due; Apply (0) when toldAt is nil or gap or more has passed since it; else Wait with the
--       seconds left of the gap, after which the caller looks again
-- Types: Step.
-- ModuleScript at ServerScriptService.DalbitFood.ToolFlip. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolFlip.luau.
local ToolFlip = {}

export type Step = "Apply" | "Wait" | "None"

ToolFlip.STEP = table.freeze({
	Apply = "Apply" :: Step,
	Wait = "Wait" :: Step,
	None = "None" :: Step,
})
local STEP = ToolFlip.STEP

function ToolFlip.flip(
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

return table.freeze(ToolFlip)
