--!strict
-- InputGate: whether a world input reaches the food clients (the hand, HandClient; the food and drink tools, HandTools;
-- FoodClient's clicks and keys). Pure Luau on plain values, no Roblox API: each client reads its own inputs and passes
-- them in. Photo mode (brief 36 panel 15, brief 37 answer 56: every other HUD element is hidden) stands them all
-- down: while the LocalPlayer's Kit.PhotoMode.Attribute is true no aim, no hover glow or ghost, no press, no drop and no
-- gamepad bite reaches the table, so a drag to look around takes nothing and nothing glows in the shot.
--
--   InputGate.photo(value) -> boolean              the photo-mode attribute's value means photo mode is on (only true)
--   InputGate.reaches(processed, photo) -> boolean  an input reaches the world: no UI took it (gameProcessedEvent false)
--                                                   and photo mode is off (photo: the attribute's raw value)
-- ModuleScript at ReplicatedStorage.DalbitFood.InputGate. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/InputGate.luau. Tests: tests/input_gate.luau.
local InputGate = {}

function InputGate.photo(value: unknown): boolean
	return value == true
end

function InputGate.reaches(processed: boolean, photo: unknown): boolean
	return not processed and not InputGate.photo(photo)
end

return table.freeze(InputGate)
