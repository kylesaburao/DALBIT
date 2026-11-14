--!strict
-- The house Pane (brief 61 items 177.2, 179 and 184; docs/ui-spec/moonlight-hud/components.md section 5 "Pane"), a
-- Fusion component: the glass plate a view's groups sit on. It places groups and never restyles one: each slot
-- (header, preview, price, stack) is a clear frame that takes the group's root (an Instance or Fusion children) and is
-- as tall as that root; the slots stand in Roblox's own layout objects, the gaps from Kit.Display through HudLook. Its
-- maths is HudPaneRules' (pure, offline tested).
-- API (HudProps.PaneApi):
--   HudPane.Pane(scope, props: HudProps.PaneProps) -> Frame   the Pane, cleaned with scope; you parent it and place it
--       (a screen region's box, HudRegions'):
--       - props.layout   Tall (one column: header, SectionGap, preview, BlockGap, price, SectionGap, stack), Compact
--                        (the header over two columns BlockGap apart: the preview taking the rest of the width, and a
--                        StackWidth column of the price, SectionGap, the stack) or Slot (the lift slot's one column:
--                        header, SectionGap, preview, SectionGap, stack; no price slot), fixed for its life;
--       - props.width    the Slot layout's width, px at ReferenceHeight (a number or a state): its screen sets it (the
--                        lift slot's Kit.Lifts.Hud.Width, or its content's); a Slot without one raises;
--       - props.height   the one height of all its states, its tallest (HudPaneRules.fixed), px at ReferenceHeight: a
--                        number or a state; the content flows from the top, the spare room at the bottom;
--       - props.plate    the plate role (HudText.plate: Panel, the default, day and night glass, or Solid) with its
--                        GlassEdge line, CornerRadius corners and PanelPadding inside;
--       - props.nested   an EdgePanel's body: no plate, corners or padding of its own (the EdgePanel's apply);
--       - props.scale    the HUD scale `s` (a number or a state); the Pane lays out at max(PanelMinScale, s)
--                        (HudPaneRules.scale, a UIScale); nil for a nested Pane, which its EdgePanel scales;
--       - props.header, props.preview, props.price, props.stack   each slot's child (HudPaneHeader's, the preview's,
--                        HudPriceBlock's, HudActionStack's root), or nil for an empty slot.
--       Its width: Tall, StackWidth and the padding each side (PaneWidth padded); Compact, its parent's; Slot, its
--       props.width. Its root carries
--       the attribute HudNames.Attr.HudPane true (the box the in-Studio overlap gate, studio/gates/hud_overlap.luau,
--       holds its leaves inside).
--   HudPane.Faded(scope, props: HudProps.FadedPaneProps<T>) -> Frame   a Pane (its own plate, never nested) whose words
--       cross-fade between states (the SKY CAR HUD boards' Metrics section 8): its groups stand in two text layers over
--       the one plate, each built by props.layer on its own words. The front layer follows props.words; when
--       props.key of the words changes, HudPaneRules.fade moves them to the other layer, which fades in over props.time
--       as the old layer fades out with its last words (a cut when props.still() is true: the player's reduce motion);
--       the same key, or words coming or going, change the front layer in place. A layer is a CanvasGroup the whole
--       Pane's box with PanelPadding inside it, so a focused button's outline (ButtonFocusGap and RingWidth past its
--       edge, HudPaneRules.clearsFocus) is never cut; the layer behind has Interactable off and hides once faded out,
--       and front names the layer in front for a caller's focus. The plate, the corners and the scale are the root's
--       and never fade.
--   HudPane.front(pane) -> GuiObject?   a faded Pane's front layer (where its focusable buttons are); nil for a Pane
--       with no layers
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
type UsedAs<T> = HudProps.UsedAs<T>

local N = HudLook.Name
local Children = Fusion.Children
local peek = Fusion.peek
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
	Layer = "Layer",
	CanvasGroup = "CanvasGroup", -- a layer's class
})
-- their order in their lists: header over preview, price over stack, the column after the preview
local ORDER = table.freeze({ Header = 1, Preview = 2, Price = 1, Stack = 3, Top = 1, Column = 3 })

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

-- the Slot body: header, preview and stack SectionGap apart (the lift slot's: no price)
local function lift(scope: Scope, g: HudTypes.PaneGaps, slots: HudTypes.PaneSlots): { Child }
	return { list(scope, Enum.FillDirection.Vertical, g.sectionGap), slots.header, slots.preview, slots.stack }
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

-- the padding on every side
local function padding(scope: Scope, g: HudTypes.PaneGaps): Instance
	local pad = UDim.new(0, g.padding)
	return scope:New("UIPadding")({ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad })
end

-- the plate and its corners, and its padding when `padded` (a faded Pane's layers hold the padding instead)
local function plated(scope: Scope, root: Frame, plate: HudTypes.Plate?, g: HudTypes.PaneGaps, padded: boolean)
	HudText.plate(root, if plate ~= nil then plate else HudText.PlateRole.Panel)
	local corner = scope:New("UICorner")({ CornerRadius = UDim.new(0, HudLook.number(N.CornerRadius)) })
	scope:Hydrate(root)({
		[Children] = if padded then { corner, padding(scope, g) } else { corner },
	})
end

-- the plate, its corners and padding, unless nested
local function dress(scope: Scope, root: Frame, props: HudProps.PaneProps, g: HudTypes.PaneGaps)
	if props.nested == true then
		return
	end
	plated(scope, root, props.plate, g, true)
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

-- the slots, each taking its group's root
local function slotsOf(scope: Scope, groups: HudProps.PaneLayer): HudTypes.PaneSlots
	return {
		header = slot(scope, NAME.Header, ORDER.Header, groups.header),
		preview = slot(scope, NAME.Preview, ORDER.Preview, groups.preview),
		price = slot(scope, NAME.Price, ORDER.Price, groups.price),
		stack = slot(scope, NAME.Stack, ORDER.Stack, groups.stack),
	}
end

-- the layout's body over its slots
local function body(
	scope: Scope,
	layout: HudNames.PaneLayout,
	g: HudTypes.PaneGaps,
	slots: HudTypes.PaneSlots
): { Child }
	return if layout == HudNames.PaneLayout.Compact
		then compact(scope, g, slots)
		elseif layout == HudNames.PaneLayout.Slot then lift(scope, g, slots)
		else tall(scope, g, slots)
end

-- the root: its size (the layout's width, or the Slot's props.width) and the HudPane attribute
local function rootOf(
	scope: Scope,
	layout: HudNames.PaneLayout,
	g: HudTypes.PaneGaps,
	width: UsedAs<number>?,
	height: UsedAs<number>,
	children: { Child }
): Frame
	local fixedWidth = HudPaneRules.width(layout, g, HudLook.number(N.StackWidth))
	if layout == HudNames.PaneLayout.Slot and width == nil then
		error("HudPane: a Slot Pane needs its width", 3)
	end
	return scope:New("Frame")({
		Name = script.Name,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = scope:Computed(function(use): UDim2
			local h = use(height)
			if layout == HudNames.PaneLayout.Slot and width ~= nil then
				return UDim2.fromOffset(use(width), h)
			end
			return if fixedWidth ~= nil then UDim2.fromOffset(fixedWidth, h) else UDim2.new(1, 0, 0, h)
		end),
		[Fusion.Attribute(HudNames.Attr.HudPane)] = true,
		[Children] = children,
	}) :: Frame
end

local function Pane(scope: Scope, props: HudProps.PaneProps): Frame
	local g = gaps(props.nested == true)
	local slots =
		slotsOf(scope, { header = props.header, preview = props.preview, price = props.price, stack = props.stack })
	local layout: HudNames.PaneLayout = props.layout
	local root = rootOf(scope, layout, g, props.width, props.height, body(scope, layout, g, slots))
	dress(scope, root, props, g)
	scaled(scope, root, props.scale)
	return root
end

-- one text layer: the whole Pane's box with the padding inside, in front (shown, pressed) or behind (faded out, inert)
local function layer<T>(
	scope: Scope,
	props: HudProps.FadedPaneProps<T>,
	g: HudTypes.PaneGaps,
	at: number,
	words: UsedAs<T>,
	front: UsedAs<number>,
	info: UsedAs<TweenInfo>
): CanvasGroup
	local slots = slotsOf(scope, props.layer(scope, words))
	local faded = scope:Tween(
		scope:Computed(function(use): number
			return HudPaneRules.goal(at, use(front))
		end),
		info
	)
	local children: { Child } = { padding(scope, g), body(scope, props.layout, g, slots) }
	return scope:New("CanvasGroup")({
		Name = NAME.Layer,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		LayoutOrder = at,
		GroupTransparency = faded,
		Interactable = scope:Computed(function(use): boolean
			return use(front) == at
		end),
		Visible = scope:Computed(function(use): boolean
			return use(front) == at or use(faded) < 1
		end),
		[Children] = children,
	}) :: CanvasGroup
end

-- the cross-fade's easing over `seconds`
local function easing(seconds: number): TweenInfo
	return TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

local function Faded<T>(scope: Scope, props: HudProps.FadedPaneProps<T>): Frame
	local g = gaps(false)
	local now = peek(props.words)
	local state: HudTypes.PaneFade = { front = 1, key = props.key(now) }
	local front = scope:Value(state.front)
	local info = scope:Value(easing(props.time))
	local words = {}
	local layers: { Child } = {}
	for at = 1, HudPaneRules.layers do
		words[at] = scope:Value(now)
		table.insert(layers, layer(scope, props, g, at, words[at], front, info))
	end
	scope:Observer(props.words):onChange(function()
		local w = peek(props.words)
		local seconds: number?
		state, seconds = HudPaneRules.fade(state, props.key(w), props.still(), props.time)
		if seconds ~= nil then
			info:set(easing(seconds))
		end
		words[state.front]:set(w)
		front:set(state.front)
	end)
	local root = rootOf(scope, props.layout, g, props.width, props.height, layers)
	plated(scope, root, props.plate, g, false)
	scaled(scope, root, props.scale)
	return root
end

local function front(pane: GuiObject): GuiObject?
	for _, child in pane:GetChildren() do
		if child.Name == NAME.Layer and child:IsA(NAME.CanvasGroup) and (child :: CanvasGroup).Interactable then
			return child :: GuiObject
		end
	end
	return nil
end

local HudPane: HudProps.PaneApi = table.freeze({ Pane = Pane, Faded = Faded, front = front })

return HudPane
