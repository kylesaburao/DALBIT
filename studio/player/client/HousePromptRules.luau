--!strict
-- The house prompt look's rules (HousePrompts.client, docs/detail-notes/36/hud-components.md "The house prompt look";
-- brief 36 answer 15, the HUD spec's panel 16 and design-system 5.9): pure Luau on plain values, no Roblox API, driven
-- by the offline tests (studio/player/tests/house_prompts.luau). It requires only a pure module (EdgeSlot).
-- Which prompts the house look takes: one found in Roblox's default style without HudNames.Attr.PromptOff true and
-- without a house mark (HudNames.Attr.PromptHouse) is restyled (Style Custom) and marked Mark.Adopted on the prompt;
-- one already Custom when found (its maker draws it, or hides it on purpose), one with PromptOff true and one marked
-- at all are left alone. An adopted prompt stops being drawn once its PromptOff turns true or its maker puts another
-- style back.
-- Failing open: a shown adopted prompt the script can't draw (its parent is not an Attachment, a BasePart or a Model
-- with a PrimaryPart, no cap for the input, or an error while building the pill) goes back to Roblox's default style,
-- marked Mark.Returned, so Roblox draws it and the script never takes it again.
-- What its cap shows for the input the prompt was shown for: on a keyboard the key (KeyboardKeyCode's name) in a key
-- cap, on a gamepad the button (GamepadKeyCode's name less its "Button" prefix: X, A, R2) in a key cap, on a touch
-- screen the tap word as a word (a gesture is written, never drawn as a key: design-system 5.9).
-- API:
--   HousePromptRules.Input.<i>       the inputs a prompt is shown for: Keyboard, Gamepad, Touch
--   HousePromptRules.Name.<n>        the names the script writes: Billboard (each drawn prompt's BillboardGui),
--                                    GamepadPrefix (the part of a gamepad KeyCode's name a cap leaves out)
--   HousePromptRules.Mark.<m>        the house mark's values: Adopted (true, restyled by the script), Returned (false,
--                                    given back to Roblox's style)
--   HousePromptRules.Parent.<p>      a prompt's parent kinds: Attachment, BasePart, Model, Other
--   HousePromptRules.Reason.<r>      why a prompt is given back: NoPart, NoCap (the warning's words)
--   HousePromptRules.adopt(isOff, isCustom, mark) -> boolean  whether a prompt found now is restyled (mark: the
--                                    prompt's house mark, nil when it has none)
--   HousePromptRules.draws(adopted, isOff, isCustom) -> boolean: whether a shown prompt is drawn
--   HousePromptRules.standsOn(parent, hasPrimaryPart) -> boolean: whether a prompt under that parent kind has a part
--                                    for its billboard (an Attachment, a BasePart, a Model with a PrimaryPart)
--   HousePromptRules.check(parent, hasPrimaryPart, hasCap) -> Reason?: nil when a drawn prompt can be built, else why
--                                    it is given back
--   HousePromptRules.cap(input, keyboard, gamepad, tap) -> (text, isKey): the cap's words and whether they go in a key
--                                    cap (keyboard and gamepad the KeyCode names, tap the touch word)
--   HousePromptRules.subLine(objectText) -> string?        the sub-line, nil when the prompt has no ObjectText
--   HousePromptRules.offset(offsetX, offsetY, sizeX, sizeY) -> (x, y): the BillboardGui's SizeOffset that moves it by
--                                    the prompt's UIOffset px at its size in px (shares of the size); 0 on a 0 side
--   HousePromptRules.keyCap(textW, capSize, padX) -> (w, h): a key cap's box: its words `padX` in from each side, at
--                                    least `capSize` square (HudChips.key)
--   HousePromptRules.padLeft(isKey, gap, padX) -> px: the pill's left padding before its cap: `gap` (RowGap) before a
--                                    key cap, which stands concentric in the round end; `padX` (PillLargePaddingX)
--                                    before a word (the touch word), as the words stand from the right end (brief 68
--                                    item 74)
--   HousePromptRules.size(parts: Parts) -> (w, h): the pill's px size at its scale, from its parts' unscaled px
--                                    sizes: `padLeft` (HousePromptRules.padLeft's) in on the left, `gap` (RowGap) on
--                                    the top and bottom and `padRight` (PillLargePaddingX) on the right round a row of
--                                    the cap, `gap`, then a column of the action over the sub-line `unit` apart (no
--                                    sub-line when its size is nil), at least `minH` tall (the row's floor, fit's);
--                                    both sides times `scale`, rounded up to whole px
--   HousePromptRules.phone(w, h, touch, shortSide) -> boolean: whether a screen `w` by `h` px is a phone: touch first,
--                                    and its short side `shortSide` px or less (EdgeSlot.phone); a small window with a
--                                    mouse is not one
--   HousePromptRules.fit(w, h, touch, hud, smallest, D: Fit) -> (scale, minH): the pill's scale and its row's floor
--                                    in unscaled px on a screen `w` by `h` px whose HUD scale is `hud`
--                                    (SettingsRules.scale; `smallest`: the pill's smallest text size, px at
--                                    ReferenceHeight). The scale is `hud`, and on a phone (phone, at D.PhoneShortSide)
--                                    at least D.LabelTextSize / `smallest`, so every text is at least the house's
--                                    D.LabelTextSize device px. On every touch screen the floor is D.TargetHeight
--                                    device px at that scale (rounded up to whole unscaled px), so the press target is
--                                    at least the house's D.TargetHeight tall; without touch there is no floor
--   HousePromptRules.settled(w, h) -> boolean: whether a measured size is laid out (both sides above 0); a 0 read
--                                    (a new billboard before its first layout) is not
--   HousePromptRules.endsHold(same, heldMouse, endedMouse) -> boolean: whether an input ending anywhere on the screen
--                                    ends the pill's hold: the very input that began it (`same`, a touch), or the
--                                    primary mouse button when the hold began with it (both `heldMouse` and
--                                    `endedMouse`), as HudInputs' drag ends
-- Types: Input, Parent, Reason, Parts ({ capW, capH, actionW, actionH, subW?, subH?, padLeft, gap, padRight, unit,
-- minH, scale }), Fit (Kit.Display's values fit reads).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HousePromptRules. Mirror of studio/player/client/HousePromptRules.luau
-- in the project folder.

local EdgeSlot = require("./EdgeSlot")

export type Input = "Keyboard" | "Gamepad" | "Touch"
export type Parent = "Attachment" | "BasePart" | "Model" | "Other"
export type Reason = "no Attachment, BasePart or PrimaryPart to stand on" | "no cap for the input"
-- the pill's parts, px at the HUD's reference size (before `scale`); subW and subH nil when there is no sub-line
export type Parts = {
	capW: number,
	capH: number,
	actionW: number,
	actionH: number,
	subW: number?,
	subH: number?,
	padLeft: number,
	gap: number,
	padRight: number,
	unit: number,
	minH: number, -- the row's floor (fit's): 0 for none
	scale: number,
}
-- Kit.Display's values fit reads: the phone's short side and the house's text and target minimums
export type Fit = {
	PhoneShortSide: number,
	LabelTextSize: number,
	TargetHeight: number,
}

local Input: { Keyboard: Input, Gamepad: Input, Touch: Input } = table.freeze({
	Keyboard = "Keyboard" :: Input,
	Gamepad = "Gamepad" :: Input,
	Touch = "Touch" :: Input,
})

local Parent: { Attachment: Parent, BasePart: Parent, Model: Parent, Other: Parent } = table.freeze({
	Attachment = "Attachment" :: Parent,
	BasePart = "BasePart" :: Parent,
	Model = "Model" :: Parent,
	Other = "Other" :: Parent,
})

local Reason: { NoPart: Reason, NoCap: Reason } = table.freeze({
	NoPart = "no Attachment, BasePart or PrimaryPart to stand on" :: Reason,
	NoCap = "no cap for the input" :: Reason,
})

local HousePromptRules = {
	Input = Input,
	Parent = Parent,
	Reason = Reason,
	Mark = table.freeze({
		Adopted = true,
		Returned = false,
	}),
	Name = table.freeze({
		Billboard = "HousePrompt",
		GamepadPrefix = "Button",
	}),
}

function HousePromptRules.adopt(isOff: boolean, isCustom: boolean, mark: boolean?): boolean
	return mark == nil and not isOff and not isCustom
end

function HousePromptRules.draws(adopted: boolean, isOff: boolean, isCustom: boolean): boolean
	return adopted and not isOff and isCustom
end

function HousePromptRules.standsOn(parent: Parent, hasPrimaryPart: boolean): boolean
	if parent == Parent.Attachment or parent == Parent.BasePart then
		return true
	end
	return parent == Parent.Model and hasPrimaryPart
end

function HousePromptRules.check(parent: Parent, hasPrimaryPart: boolean, hasCap: boolean): Reason?
	if not HousePromptRules.standsOn(parent, hasPrimaryPart) then
		return Reason.NoPart
	elseif not hasCap then
		return Reason.NoCap
	end
	return nil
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

function HousePromptRules.keyCap(textW: number, capSize: number, padX: number): (number, number)
	return math.max(capSize, textW + 2 * padX), capSize
end

function HousePromptRules.padLeft(isKey: boolean, gap: number, padX: number): number
	return if isKey then gap else padX
end

function HousePromptRules.size(parts: Parts): (number, number)
	local columnW, columnH = parts.actionW, parts.actionH
	if parts.subW ~= nil and parts.subH ~= nil then
		columnW = math.max(columnW, parts.subW)
		columnH += parts.unit + parts.subH
	end
	local w = parts.padLeft + parts.capW + parts.gap + columnW + parts.padRight
	local h = math.max(parts.gap + math.max(parts.capH, columnH) + parts.gap, parts.minH)
	return math.ceil(w * parts.scale), math.ceil(h * parts.scale)
end

function HousePromptRules.phone(w: number, h: number, touch: boolean, shortSide: number): boolean
	return touch and EdgeSlot.phone(w, h, shortSide)
end

function HousePromptRules.fit(
	w: number,
	h: number,
	touch: boolean,
	hud: number,
	smallest: number,
	D: Fit
): (number, number)
	local scale = hud
	if HousePromptRules.phone(w, h, touch, D.PhoneShortSide) then
		scale = math.max(hud, D.LabelTextSize / smallest)
	end
	return scale, if touch then math.ceil(D.TargetHeight / scale) else 0
end

function HousePromptRules.settled(w: number, h: number): boolean
	return w > 0 and h > 0
end

function HousePromptRules.endsHold(same: boolean, heldMouse: boolean, endedMouse: boolean): boolean
	return same or (heldMouse and endedMouse)
end

return table.freeze(HousePromptRules)
