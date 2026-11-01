--!strict
-- The house prompt look's rules (HousePrompts.client, docs/detail-notes/36/hud-components.md "The house prompt look";
-- brief 36 answer 15, the HUD spec's panel 16 and design-system 5.9): pure Luau on plain values, no Roblox API, driven
-- by the offline tests (studio/player/tests/house_prompts.luau).
-- Which prompts the house look takes: one found in Roblox's default style without HudNames.Attr.PromptOff true is
-- restyled (Style Custom) and drawn; one already Custom when found (its maker draws it, or hides it on purpose) and one
-- with PromptOff true are left alone, and an adopted prompt stops being drawn once its PromptOff turns true or its
-- maker puts another style back.
-- What its cap shows for the input the prompt was shown for: on a keyboard the key (KeyboardKeyCode's name) in a key
-- cap, on a gamepad the button (GamepadKeyCode's name less its "Button" prefix: X, A, R2) in a key cap, on a touch
-- screen the tap word as a word (a gesture is written, never drawn as a key: design-system 5.9).
-- API:
--   HousePromptRules.Input.<i>       the inputs a prompt is shown for: Keyboard, Gamepad, Touch
--   HousePromptRules.Name.<n>        the names the script writes: Billboard (each drawn prompt's BillboardGui),
--                                    GamepadPrefix (the part of a gamepad KeyCode's name a cap leaves out)
--   HousePromptRules.adopt(isOff, isCustom) -> boolean     whether a prompt found now is restyled and drawn
--   HousePromptRules.draws(adopted, isOff, isCustom) -> boolean: whether a shown prompt is drawn
--   HousePromptRules.cap(input, keyboard, gamepad, tap) -> (text, isKey): the cap's words and whether they go in a key
--                                    cap (keyboard and gamepad the KeyCode names, tap the touch word)
--   HousePromptRules.subLine(objectText) -> string?        the sub-line, nil when the prompt has no ObjectText
--   HousePromptRules.offset(offsetX, offsetY, sizeX, sizeY) -> (x, y): the BillboardGui's SizeOffset that moves it by
--                                    the prompt's UIOffset px at its size in px (shares of the size); 0 on a 0 side
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HousePromptRules. Mirror of studio/player/client/HousePromptRules.luau
-- in the project folder.

export type Input = "Keyboard" | "Gamepad" | "Touch"

local Input: { Keyboard: Input, Gamepad: Input, Touch: Input } = table.freeze({
	Keyboard = "Keyboard" :: Input,
	Gamepad = "Gamepad" :: Input,
	Touch = "Touch" :: Input,
})

local HousePromptRules = {
	Input = Input,
	Name = table.freeze({
		Billboard = "HousePrompt",
		GamepadPrefix = "Button",
	}),
}

function HousePromptRules.adopt(isOff: boolean, isCustom: boolean): boolean
	return not isOff and not isCustom
end

function HousePromptRules.draws(adopted: boolean, isOff: boolean, isCustom: boolean): boolean
	return adopted and not isOff and isCustom
end

-- a gamepad KeyCode's name without the prefix every face button and trigger carries (ButtonX -> X)
local function button(name: string): string
	local prefix = HousePromptRules.Name.GamepadPrefix
	if #name > #prefix and string.sub(name, 1, #prefix) == prefix then
		return string.sub(name, #prefix + 1)
	end
	return name
end

function HousePromptRules.cap(input: Input, keyboard: string, gamepad: string, tap: string): (string, boolean)
	if input == Input.Gamepad then
		return button(gamepad), true
	elseif input == Input.Touch then
		return tap, false
	end
	return keyboard, true
end

function HousePromptRules.subLine(objectText: string): string?
	return if objectText ~= "" then objectText else nil
end

function HousePromptRules.offset(offsetX: number, offsetY: number, sizeX: number, sizeY: number): (number, number)
	local x = if sizeX ~= 0 then offsetX / sizeX else 0
	local y = if sizeY ~= 0 then offsetY / sizeY else 0
	return x, y
end

return table.freeze(HousePromptRules)
