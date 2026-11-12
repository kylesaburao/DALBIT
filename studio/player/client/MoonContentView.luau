--!strict
-- The content-sized MOON tabs' groups drawn side by side (brief 61 S6 and item 189; the Tabs board's EVENTS and
-- PhoneEvents), for EVENTS. The groups fill the tab box's width, each its content's width and an equal share of the
-- spare width (MoonTabFit's fill rule), BlockGap apart with no divider (the Tabs board), on HudListRules' tiers and heights so they read as STATS' fact lists do; the engine's
-- automatic sizes give the height, so the panel reads its content size from the body (MoonLayout "Content" sizing).
--   MoonContentView.new(b, look, V) -> View   one groups row in tab box b (already cleared), as wide as the box; V is
--                              Kit.MoonPanel by name (its RowGap and SectionGap, Kit.Display's copied)
--   view.root                  the row (as wide as its box, AutomaticSize Y, groups top-aligned)
--   view.group(heading, state?) -> Group   the next group: its title row (HudListRules.Tier.Title words,
--                              HudListRules.titleHeight tall) with `state` (META, Rest) at its right, then
--                              MoonContentRules.titleGap more before its first fact
--   group.fact(label, value) -> Fact       a row ValueRowHeight tall, RowGap under the last: the label (Tier.FactName,
--                              Rest) in the group's left column, the number (Tier.FactValue) in its right column,
--                              right-aligned on the group's right edge; the title is the first row of both columns
--   group.state                the title's state label, nil without one
--   fact.label, fact.value     the two TextLabels, for updating in place
--   fact.setShown(shown)       the row in or out of the group (both cells; the others close up)
-- Kit values: Kit.Display's BlockGap, ButtonHeight, ListLineHeight and ValueRowHeight; Kit.MoonPanel's RowGap and
-- SectionGap; the tiers are HudListRules.Tier's.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonContentView. Mirror of
-- studio/player/client/MoonContentView.luau in the project folder.
local HudListRules = require("./HudListRules")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local HudType = require("./HudType")
local MoonContentRules = require("./MoonContentRules")
local MoonLook = require("./MoonLook")

type Look = MoonLook.Look

-- Kit.MoonPanel, as far as the view reads it
export type Panel = { RowGap: number, SectionGap: number }

export type Fact = {
	label: TextLabel,
	value: TextLabel,
	setShown: (shown: boolean) -> (),
}
export type Group = {
	state: TextLabel?,
	fact: (label: string, value: string) -> Fact,
}
export type View = {
	root: Frame,
	group: (heading: string, state: string?) -> Group,
}

local MoonContentView = {}

local N = HudLook.Name
local TIER = HudListRules.Tier
local CLEAR = 1
local LEFT_ANCHOR, CENTRE_Y = 0, 0.5

-- the heights and gaps a group reads (MoonContentRules.Heights)
local function heights(V: Panel): MoonContentRules.Heights
	return {
		ButtonHeight = HudLook.number(N.ButtonHeight),
		ValueRowHeight = HudLook.number(N.ValueRowHeight),
		ListLineHeight = HudLook.number(N.ListLineHeight),
		RowGap = V.RowGap,
		SectionGap = V.SectionGap,
	}
end

-- a clear frame listing its children across or down, `gap` apart, to the right when `right`
local function holder(across: boolean, gap: number, right: boolean?): (Frame, UIListLayout)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.new()
	f.AutomaticSize = Enum.AutomaticSize.XY
	local list = Instance.new("UIListLayout")
	list.FillDirection = if across then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, gap)
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	if right == true then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	end
	list.Parent = f
	return f, list
end

-- one line of words on a tier at a strength (HudType.look), as wide and tall as its words
local function text(tier: HudNames.Tier, words: string, strength: HudNames.Strength?): TextLabel
	local t = HudType.look(tier, strength)
	local made: HudText.Options = { size = t.size, role = t.role, text = words }
	local label: TextLabel = HudText.new("TextLabel", nil, made)
	label.Size = UDim2.new()
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.TextWrapped = false
	return label
end

-- a cell h tall in `column`, as wide as its words (none: a blank cell), with the words centred down its top `band` px
local function cell(look: Look, column: Frame, h: number, band: number, label: TextLabel?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(0, h)
	f.AutomaticSize = Enum.AutomaticSize.X
	if label ~= nil then
		label.AnchorPoint = Vector2.new(LEFT_ANCHOR, CENTRE_Y)
		label.Position = UDim2.fromOffset(0, band / 2)
		label.Parent = f
	end
	look.place(f, column)
	return f
end

local function newGroup(look: Look, parent: Frame, V: Panel, heading: string, state: string?): Group
	local H = heights(V)
	local titleH = HudListRules.titleHeight(H)
	local titleCell = titleH + MoonContentRules.titleGap(H)
	local factH = H.ValueRowHeight
	-- the group: its content's width grown by an equal share of the row's spare width (never narrower than its words,
	-- MoonTabFit's fill rule), its label column at the left, its numbers at the right
	local body, bodyList = holder(true, H.RowGap)
	bodyList.HorizontalFlex = Enum.UIFlexAlignment.SpaceBetween
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Grow
	flex.Parent = body
	look.place(body, parent)
	local labels = holder(false, H.RowGap)
	local values = holder(false, H.RowGap, true)
	look.place(labels, body)
	look.place(values, body)
	cell(look, labels, titleCell, titleH, text(TIER.Title, heading))
	local stateLabel: TextLabel? = if state ~= nil then text(TIER.Count, state, HudNames.Strength.Rest) else nil
	cell(look, values, titleCell, titleH, stateLabel)
	local group: Group = {
		state = stateLabel,
		fact = function(label: string, value: string): Fact
			local name = text(TIER.FactName, label, HudNames.Strength.Rest)
			local number = text(TIER.FactValue, value)
			local left = cell(look, labels, factH, factH, name)
			local right = cell(look, values, factH, factH, number)
			return {
				label = name,
				value = number,
				setShown = function(shown: boolean)
					left.Visible, right.Visible = shown, shown
				end,
			}
		end,
	}
	return group
end

function MoonContentView.new(b: Frame, look: Look, V: Panel): View
	local root = holder(true, HudLook.number(N.BlockGap))
	root.Size = UDim2.fromScale(1, 0)
	root.AutomaticSize = Enum.AutomaticSize.Y
	look.place(root, b)
	local view: View = {
		root = root,
		group = function(heading: string, state: string?): Group
			return newGroup(look, root, V, heading, state)
		end,
	}
	return view
end

return table.freeze(MoonContentView)
