--!strict
-- The content-sized MOON tabs' groups drawn side by side (brief 61 S6; the Tabs board's STATS and EVENTS, PhoneStats and
-- PhoneEvents), for STATS and EVENTS. The shape and its arithmetic are MoonContentRules'; this draws it on the engine's
-- automatic sizes, so the panel reads its content size from the body (MoonLayout "Content" sizing) and a value that
-- changes in place widens or narrows its group.
--   MoonContentView.new(b, look, V) -> View   one groups row in tab box b (already cleared); V is Kit.MoonPanel by name
--   view.root                  the row (AutomaticSize XY, groups top-aligned; its list stretches each item to the row's
--                              height, so a divider is as tall as the tallest group with no Scale height of its own)
--   view.group(heading, state?) -> Group   the next group, a divider (ContentGroupGap wide, a hairline centred) before it
--                              after the first; its heading in the Title tier with `state` (the Tag tier) at its right
--   group.fact(label, value) -> Fact       a row LabelHeight tall, RowGap under the last: the label (Body tier) in the
--                              group's left column, the value (Value tier) right-aligned in its right column; the heading
--                              is the first row of both columns, so a group is as wide as its longest label plus
--                              LabelValueGap plus its longest value, state and heading words included
--   group.state                the heading's state label, nil without one
--   fact.label, fact.value     the two TextLabels, for updating in place
--   fact.setShown(shown)       the row in or out of the group (both cells; the others close up)
--   MoonContentView.placed(b, look, V, placement) -> View   the groups where MoonTabFit placed them (STATS): the root
--                              the placement's size, each view.group(...) in the next placed box with its labels at the
--                              box's left edge and its values on its right edge, the dividers at the placed gaps'
--                              centres; a group past the placement's boxes warns and stands empty
--   MoonContentView.divider(look, parent, V)   the divider between two groups as parent's next child: ContentGroupGap
--                              wide, a hairline centred, as tall as the row: parent's horizontal UIListLayout stretches
--                              it (ItemLineAlignment Stretch, as view.root's and GOALS' root's). A divider never sizes
--                              itself by Scale against an automatically sized row, which would hold the row (and a
--                              content tab's panel) at the tallest height it ever had (board-check R3-6)
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonContentView. Mirror of
-- studio/player/client/MoonContentView.luau in the project folder.
local HudLines = require("./HudLines")
local MoonLook = require("./MoonLook")
local MoonTabFit = require("./MoonTabFit")
local MoonType = require("./MoonType")

type Look = MoonLook.Look

-- Kit.MoonPanel, as far as the view reads it
export type Panel = { LabelValueGap: number, ContentGroupGap: number }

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

local TIER = MoonType.Tier
local CLEAR = 1
local LEFT_ANCHOR, CENTRE_Y = 0, 0.5

-- a clear auto-sized frame listing its children across or down, `gap` apart, to the right when `right`; `stretch`: each
-- item as tall as the row
local function holder(across: boolean, gap: number, right: boolean, stretch: boolean?): Frame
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
	if right then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	end
	if stretch == true then
		list.ItemLineAlignment = Enum.ItemLineAlignment.Stretch
	end
	list.Parent = f
	return f
end

-- a cell h tall in `column`, as wide as its words (none: a blank cell), with the words centred down it
local function cell(look: Look, column: Frame, h: number, label: TextLabel?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(0, h)
	f.AutomaticSize = Enum.AutomaticSize.X
	if label ~= nil then
		label.AnchorPoint = Vector2.new(LEFT_ANCHOR, CENTRE_Y)
		label.Position = UDim2.fromScale(LEFT_ANCHOR, CENTRE_Y)
		label.Parent = f
	end
	look.place(f, column)
	return f
end

-- the divider between two groups: ContentGroupGap wide, the hairline centred, as tall as the row (its parent's list
-- stretches it)
local function divider(look: Look, parent: Frame, V: Panel)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(V.ContentGroupGap, 0)
	local rule = HudLines.rule(nil, { vertical = true })
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0)
	rule.Size = UDim2.new(0, rule.Size.X.Offset, 1, 0)
	rule.Parent = f
	look.place(f, parent)
end

local function newGroup(
	look: Look,
	parent: Frame,
	V: Panel,
	heading: string,
	state: string?,
	box: MoonTabFit.Box?
): Group
	local labels = holder(false, look.rowGap, false)
	local values = holder(false, look.rowGap, true)
	if box ~= nil then
		-- a placed group: its box, the labels at its left edge and the values on its right edge
		local f = Instance.new("Frame")
		f.BackgroundTransparency = CLEAR
		f.BorderSizePixel = 0
		f.Position, f.Size = UDim2.fromOffset(box.x, box.y), UDim2.fromOffset(box.width, box.height)
		f.Parent = parent
		values.AnchorPoint, values.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
		labels.Parent, values.Parent = f, f
	else
		local body = holder(true, V.LabelValueGap, false)
		look.place(body, parent)
		look.place(labels, body)
		look.place(values, body)
	end
	cell(look, labels, look.labelH, look.text(nil, TIER.Title, heading))
	local stateLabel: TextLabel? = if state ~= nil then look.text(nil, TIER.Tag, state) else nil
	cell(look, values, look.labelH, stateLabel)
	local group: Group = {
		state = stateLabel,
		fact = function(label: string, value: string): Fact
			local name = look.text(nil, TIER.Body, label)
			local number = look.text(nil, TIER.Value, value)
			local left = cell(look, labels, look.labelH, name)
			local right = cell(look, values, look.labelH, number)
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

MoonContentView.divider = divider

-- a vertical divider at a placed gap's centre (MoonTabFit's dividers), as tall as its line
local function placedDivider(parent: Frame, d: MoonTabFit.Box)
	local rule = HudLines.rule(parent, { vertical = true, length = d.height })
	rule.AnchorPoint, rule.Position = Vector2.new(0.5, 0), UDim2.fromOffset(d.x, d.y)
end

function MoonContentView.placed(b: Frame, look: Look, V: Panel, placement: MoonTabFit.Placement): View
	local root = Instance.new("Frame")
	root.BackgroundTransparency = CLEAR
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(placement.width, placement.height)
	look.place(root, b)
	for _, d in placement.dividers do
		placedDivider(root, d)
	end
	local count = 0
	return {
		root = root,
		group = function(heading: string, state: string?): Group
			count += 1
			local box = placement.boxes[count]
			if box == nil then
				warn("MoonContentView.placed: a group past the placement's " .. #placement.boxes .. " is left out")
				box = { x = 0, y = 0, width = 0, height = 0 }
			end
			return newGroup(look, root, V, heading, state, box)
		end,
	}
end

function MoonContentView.new(b: Frame, look: Look, V: Panel): View
	local root = holder(true, 0, false, true)
	look.place(root, b)
	local count = 0
	local view: View = {
		root = root,
		group = function(heading: string, state: string?): Group
			if count > 0 then
				divider(look, root, V)
			end
			count += 1
			return newGroup(look, root, V, heading, state)
		end,
	}
	return view
end

return table.freeze(MoonContentView)
