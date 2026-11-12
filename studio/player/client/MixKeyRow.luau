--!strict
-- MixKeyRow: draws the hall DJ panel's key hint row (brief 61 item 157 BC-DJ-19; the Main board's keyboard row and the States
-- board's gamepad row) in the KeyRow rect MixPanelLayout keeps clear over the panel: a glass pill from the rect's left, as tall as
-- the rect and as wide as its row, each cap a HudChips key cap and each word Secondary text at the label size, RowGap apart, at
-- the panel's scale. The row's tokens are MixKeyHints'. Roblox glue; every look value Kit.Display's (HudLook, HudText, HudChips).
--   MixKeyRow.new(parent, scope) -> KeyRow
--   row.show(rect?, tokens, scale)   shows the tokens in rect (parent's px); nil hides it. The caps and words are made again only
--                                    when the tokens change (the input kind)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MixKeyRow. Mirror of studio/player/client/MixKeyRow.luau.
local HudChips = require("./HudChips")
local HudLook = require("./HudLook")
local HudText = require("./HudText")
local MixKeyHints = require("../DalbitMix/MixKeyHints")
local Scope = require("../DalbitShared/Scope")

local Name = HudLook.Name
local CLEAR = 1
local NAME = "MixKeyRow"

export type KeyRow = {
	show: (rect: { x: number, y: number, w: number, h: number }?, tokens: { MixKeyHints.Token }, scale: number) -> (),
}

local MixKeyRow = {}

local function signature(tokens: { MixKeyHints.Token }): string
	local parts: { string } = {}
	for _, t in tokens do
		table.insert(parts, t.kind .. t.text)
	end
	return table.concat(parts, "|")
end

function MixKeyRow.new(parent: Instance, scope: Scope.Scope): KeyRow
	local pill = Instance.new("Frame")
	pill.Name = NAME
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Visible = false
	HudText.plate(pill, HudText.PlateRole.Panel)
	HudLook.corner(pill)
	local pad = Instance.new("UIPadding")
	local side = UDim.new(0, HudLook.number(Name.PanelPadding))
	pad.PaddingLeft, pad.PaddingRight = side, side
	pad.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, HudLook.number(Name.RowGap))
	layout.Parent = pill
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = pill
	pill.Parent = parent
	scope:add(pill)

	local items: { GuiObject } = {}
	local drawn = ""
	local function build(tokens: { MixKeyHints.Token })
		for _, item in items do
			item:Destroy()
		end
		table.clear(items)
		for index, t in tokens do
			local item: GuiObject
			if t.kind == MixKeyHints.TokenKind.Cap then
				item = HudChips.key(pill, t.text).root
			else
				local word = HudText.new(
					"TextLabel",
					pill,
					{ text = t.text, size = HudText.Size.Label, role = HudText.Role.Secondary }
				)
				word.AutomaticSize = Enum.AutomaticSize.XY
				word.BackgroundTransparency = CLEAR
				item = word
			end
			item.LayoutOrder = index
			table.insert(items, item)
		end
	end

	return {
		show = function(rect, tokens, scale)
			if rect == nil then
				pill.Visible = false
				return
			end
			local key = signature(tokens)
			if key ~= drawn then
				drawn = key
				build(tokens)
			end
			uiScale.Scale = scale
			pill.Position = UDim2.fromOffset(rect.x, rect.y)
			pill.Size = UDim2.fromOffset(0, rect.h / scale)
			pill.Visible = true
		end,
	}
end

return MixKeyRow
