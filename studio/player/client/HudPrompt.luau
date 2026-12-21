--!strict
-- World prompt pill. The input hint fills its left end. Changing the hint, words or
-- screen size leaves the same hit target and hold fill alive. HousePrompts owns input.
local Fusion = require("../Packages/Fusion")
local HudEndCap = require("./HudEndCap")
local HudLook = require("./HudLook")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local Rules = require("./HousePromptRules")
local CENTRE = Vector2.new(0.5, 0.5)
local MID = UDim2.fromScale(0.5, 0.5)
local FULL = UDim2.fromScale(1, 1)

export type Handle = {
	button: ImageButton,
	fill: Frame,
	pending: Frame,
	update: (boolean, number, string?, string, string) -> (number, number),
}

local function Prompt(scope: HudProps.Scope, billboard: BillboardGui): Handle
	local compact = scope:Value(false)
	local button = scope:New("ImageButton")({
		Size = FULL,
		AutoButtonColor = false,
		Selectable = false,
		BorderSizePixel = 0,
		Parent = billboard,
	}) :: ImageButton
	HudLook.corner(button)
	local look = HudLook.screen(false)
	button.BackgroundColor3 = look.Glass
	button.BackgroundTransparency = look.GlassTransparency
	local fill = scope:New("Frame")({
		BackgroundColor3 = HudLook.color(HudLook.Name.Led),
		BackgroundTransparency = HudLook.number(HudLook.Name.HighlightTransparency),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = button,
	}) :: Frame
	HudLook.corner(fill)
	local pending = scope:New("Frame")({
		BackgroundTransparency = 1,
		Size = FULL,
		Parent = button,
		ZIndex = button.ZIndex + 2,
	}) :: Frame
	HudLook.corner(pending)
	HudLook.stroke(
		button,
		HudLook.color(HudLook.Name.Led),
		look.EndRingTransparency,
		HudLook.number(HudLook.Name.RingWidth)
	).BorderStrokePosition =
		Enum.BorderStrokePosition.Inner
	local key: TextLabel = HudText.new("TextLabel", nil, {})
	table.insert(scope, key)
	key.AnchorPoint = CENTRE
	key.Position = MID
	key.Size = FULL
	local arrow = HudEndCap.Arrow(scope, compact)
	local content: { Fusion.Child } = { key, arrow }
	local cap = HudEndCap.EndCap(scope, { button = button, compact = compact, content = content })
	cap.Parent = button
	local action: TextLabel = HudText.new("TextLabel", button, {})
	local sub: TextLabel = HudText.new("TextLabel", button, { role = HudText.Role.Secondary })
	action.TextXAlignment = Enum.TextXAlignment.Left
	sub.TextXAlignment = Enum.TextXAlignment.Left

	local function update(small: boolean, room: number, hint: string?, words: string, detail: string): (number, number)
		compact:set(small)
		local style = HudLook.screen(small)
		local row = Rules.layout(HudText.upper(words), HudText.upper(detail), room, style)
		local column = row.w - row.start - style.PromptPad
		local height = if row.detail == "" then row.h else row.h / 2
		action.Position = UDim2.fromOffset(row.start, 0)
		action.Size = UDim2.fromOffset(column, height)
		sub.Position = UDim2.fromOffset(row.start, height)
		sub.Size = action.Size
		sub.Visible = row.detail ~= ""
		HudText.pixels(action, style.PromptText)
		HudText.pixels(sub, style.Meta)
		HudText.pixels(key, style.PromptKey)
		HudText.text(action, row.action)
		HudText.text(sub, row.detail)
		key.Visible = hint ~= nil
		arrow.Visible = hint == nil
		if hint ~= nil then
			HudText.text(key, hint)
		end
		return row.w, row.h
	end
	return { button = button, fill = fill, pending = pending, update = update }
end

return table.freeze({ Prompt = Prompt })
