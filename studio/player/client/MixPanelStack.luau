--!strict
-- MixPanelStack: a two-line button's inside in the hall DJ panel (brief 61 items 215, 225; the WaveStrip board's SIZE and
-- BRAKE length): a small word at Kit.Display.LabelTextSize over its value at ChipTextSize, RowGap apart and centred, in one
-- 44 px target. Roblox glue; every size is Kit.Display's through HudText and every text HudText's.
--   MixPanelStack.new(button, hint, value) -> Stack   the two words in a column inside button (whose own text stays empty)
--   MixPanelStack.layout(stack, scale)                the gap and the text sizes at the panel's scale
--   MixPanelStack.text(stack, value)                  the value shown (the hint stays)
--   MixPanelStack.role(stack, role)                   both words in a HudText role (the button's look)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixPanelStack. Mirror of studio/player/client/MixPanelStack.luau.
local HudText = require("./HudText")

local CLEAR = 1
local CHILD = table.freeze({ Words = "Words", Hint = "Hint", Value = "Value" })
local ORDER = table.freeze({ Hint = 1, Value = 2 })

export type Stack = {
	list: UIListLayout,
	hint: TextLabel,
	value: TextLabel,
}

local MixPanelStack = {}

local function label(parent: Instance, size: string, order: number, name: string): TextLabel
	local t: TextLabel = HudText.new("TextLabel", nil, { size = size })
	t.Name = name
	t.Size = UDim2.fromScale(0, 0)
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.LayoutOrder = order
	t.Parent = parent
	return t
end

function MixPanelStack.new(button: TextButton, hint: string, value: string): Stack
	HudText.text(button, "")
	local words = Instance.new("Frame")
	words.Name = CHILD.Words
	words.BackgroundTransparency = CLEAR
	words.Size = UDim2.fromScale(1, 1)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = words
	local hintLabel = label(words, HudText.Size.Label, ORDER.Hint, CHILD.Hint)
	local valueLabel = label(words, HudText.Size.Chip, ORDER.Value, CHILD.Value)
	HudText.text(hintLabel, hint)
	HudText.text(valueLabel, value)
	words.Parent = button
	return { list = list, hint = hintLabel, value = valueLabel }
end

function MixPanelStack.layout(stack: Stack, scale: number)
	stack.list.Padding = UDim.new(0, 0)
	HudText.scale(stack.hint, scale)
	HudText.scale(stack.value, scale)
end

function MixPanelStack.text(stack: Stack, value: string)
	HudText.text(stack.value, value)
end

function MixPanelStack.role(stack: Stack, role: string)
	HudText.role(stack.hint, role)
	HudText.role(stack.value, role)
end

return table.freeze(MixPanelStack)
