--!strict
-- The house Pane (brief 61 items 177.2, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 5 "Pane"), a
-- Fusion component: the glass plate a view's groups sit on. It places groups and never restyles one: each slot
-- (header, preview, price, stack) is a clear frame that takes the group's root (an Instance or Fusion children) and is
-- as tall as that root; the slots stand in Roblox's own layout objects, the gaps from Kit.Display through HudLook. Its
-- maths is HudPaneRules' (pure, offline tested).
-- API (HudProps.PaneApi):
--   HudPane.Pane(scope, props: HudProps.PaneProps) -> Frame   the Pane, cleaned with scope; you parent it and place it
--       (a screen region's box, HudRegions'):
--       - props.layout   Tall (one column: header, SectionGap, preview, BlockGap, price, SectionGap, stack) or Compact
--                        (the header over two columns BlockGap apart: the preview taking the rest of the width, and a
--                        StackWidth column of the price, SectionGap, the stack), fixed for its life;
--       - props.height   the one height of all its states, its tallest (HudPaneRules.fixed), px at ReferenceHeight: a
--                        number or a state; the content flows from the top, the spare room at the bottom;
--       - props.plate    the plate role (HudText.plate: Panel, the default, day and night glass, or Solid) with its
--                        GlassEdge line, CornerRadius corners and PanelPadding inside;
--       - props.nested   an EdgePanel's body: no plate, corners or padding of its own (the EdgePanel's apply);
--       - props.scale    the HUD scale `s` (a number or a state); the Pane lays out at max(PanelMinScale, s)
--                        (HudPaneRules.scale, a UIScale); nil for a nested Pane, which its EdgePanel scales;
--       - props.header, props.preview, props.price, props.stack   each slot's child (HudPaneHeader's, the preview's,
--                        HudPriceBlock's, HudActionStack's root), or nil for an empty slot.
--       Its width: Tall, StackWidth and the padding each side (PaneWidth padded); Compact, its parent's. Its root carries
--       the attribute HudNames.Attr.HudPane true (the box the in-Studio overlap gate, studio/gates/hud_overlap.luau,
--       holds its leaves inside).
-- Kit values (Kit.Display, through HudLook): SectionGap, BlockGap, PanelPadding, StackWidth, CornerRadius,
-- PanelMinScale; the plate's colours are HudText.plate's.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudPane. Mirror of studio/player/client/HudPane.luau in the project
-- folder.
local Fusion = require("../Packages/Fusion")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPaneRules = require("./HudPaneRules")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudTypes = require("./HudTypes")

type Scope = HudProps.Scope
type Child = Fusion.Child

local N = HudLook.Name
local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
-- the slots' and blocks' names in the explorer
local NAME = table.freeze({
	Header = "Header",
	Preview = "Preview",
	Price = "Price",
	Stack = "Stack",
	Top = "Top",
	Column = "Column",
	Columns = "Columns",
})
-- their order in their lists: header over preview, price over stack, the column after the preview
local ORDER = table.freeze({ Header = 1, Preview = 2, Price = 1, Stack = 2, Top = 1, Column = 3 })

local function gaps(nested: boolean): HudTypes.PaneGaps
	return {
		sectionGap = HudLook.number(N.SectionGap),
		blockGap = HudLook.number(N.BlockGap),
		padding = if nested then 0 else HudLook.number(N.PanelPadding),
	}
end

-- a list `gap` px apart, in LayoutOrder from the top left
local function list(scope: Scope, direction: Enum.FillDirection, gap: number): Instance
	return scope:New("UIListLayout")({
		FillDirection = direction,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	})
end

-- a clear block as wide as its parent (or `width` px) and as tall as what it holds
local function block(scope: Scope, name: string, order: number, width: number?, children: { Child }): Frame
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = CLEAR,
		Size = if width ~= nil then UDim2.fromOffset(width, 0) else UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		[Children] = children,
	}) :: Frame
end

-- a slot: a clear block that takes a group's root
local function slot(scope: Scope, name: string, order: number, child: Child?): Frame
	return block(scope, name, order, nil, if child ~= nil then { child } else {})
end

-- the Tall body: [header, preview] SectionGap apart, BlockGap, [price, stack] SectionGap apart
local function tall(scope: Scope, g: HudTypes.PaneGaps, slots: HudTypes.PaneSlots): { Child }
	local vertical = Enum.FillDirection.Vertical
	return {
		list(scope, vertical, g.blockGap),
		block(scope, NAME.Top, ORDER.Top, nil, { list(scope, vertical, g.sectionGap), slots.header, slots.preview }),
		block(scope, NAME.Column, ORDER.Column, nil, { list(scope, vertical, g.sectionGap), slots.price, slots.stack }),
	}
end

-- the Compact body: the header, SectionGap, then the preview (the rest of the width) and the StackWidth column
-- BlockGap apart
local function compact(scope: Scope, g: HudTypes.PaneGaps, slots: HudTypes.PaneSlots): { Child }
	local vertical, horizontal = Enum.FillDirection.Vertical, Enum.FillDirection.Horizontal
	scope:Hydrate(slots.preview)({
		Size = UDim2.fromScale(0, 0),
		[Children] = { scope:New("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	local column = block(
		scope,
		NAME.Column,
		ORDER.Column,
		HudLook.number(N.StackWidth),
		{ list(scope, vertical, g.sectionGap), slots.price, slots.stack }
	)
	return {
		list(scope, vertical, g.sectionGap),
		slots.header,
		block(scope, NAME.Columns, ORDER.Column, nil, { list(scope, horizontal, g.blockGap), slots.preview, column }),
	}
end

-- the plate, its corners and padding, unless nested
local function dress(scope: Scope, root: Frame, props: HudProps.PaneProps, g: HudTypes.PaneGaps)
	if props.nested == true then
		return
	end
	HudText.plate(root, if props.plate ~= nil then props.plate else HudText.PlateRole.Panel)
	local pad = UDim.new(0, g.padding)
	scope:Hydrate(root)({
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, HudLook.number(N.CornerRadius)) }),
			scope:New("UIPadding")({ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad }),
		},
	})
end

-- the UIScale at max(PanelMinScale, s), when the Pane has its own scale
local function scaled(scope: Scope, root: Frame, s: HudProps.UsedAs<number>?)
	if s == nil then
		return
	end
	local floor = HudLook.number(N.PanelMinScale)
	scope:New("UIScale")({
		Scale = scope:Computed(function(use): number
			return HudPaneRules.scale(use(s), floor)
		end),
		Parent = root,
	})
end

local function Pane(scope: Scope, props: HudProps.PaneProps): Frame
	local nested = props.nested == true
	local g = gaps(nested)
	local slots: HudTypes.PaneSlots = {
		header = slot(scope, NAME.Header, ORDER.Header, props.header),
		preview = slot(scope, NAME.Preview, ORDER.Preview, props.preview),
		price = slot(scope, NAME.Price, ORDER.Price, props.price),
		stack = slot(scope, NAME.Stack, ORDER.Stack, props.stack),
	}
	local width = HudPaneRules.width(props.layout, g, HudLook.number(N.StackWidth))
	local height = props.height
	local body = if props.layout == HudNames.PaneLayout.Compact then compact(scope, g, slots) else tall(scope, g, slots)
	local root = scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = scope:Computed(function(use): UDim2
			local h = use(height)
			return if width ~= nil then UDim2.fromOffset(width, h) else UDim2.new(1, 0, 0, h)
		end),
		[Fusion.Attribute(HudNames.Attr.HudPane)] = true,
		[Children] = body,
	}) :: Frame
	dress(scope, root, props, g)
	scaled(scope, root, props.scale)
	return root
end

local HudPane: HudProps.PaneApi = table.freeze({ Pane = Pane })

return HudPane
