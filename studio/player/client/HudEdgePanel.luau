--!strict
-- The house EdgePanel (brief 61 items 179 and 184; docs/ui-spec/moonlight-hud/components.md section 5 "EdgePanel"),
-- a Fusion component: a Pane that a right-edge Disc opens, over EdgeSlot (one panel open at a time, the disc's toggle)
-- and EdgeBox (its box published, so the hotbar and the SlotPills keep clear of it). It never places itself:
-- HudRegions' Panel region gives its place beside the rail.
-- API (HudProps.EdgePanelApi):
--   HudEdgePanel.EdgePanel(scope, props: HudProps.EdgePanelProps) -> (Frame, EdgeSlot.Panel)   the panel and its
--       EdgeSlot.Panel (open, close, toggle, isOpen: its disc calls toggle), cleaned with scope (its EdgeSlot.panel
--       and EdgeBox connections with it, the panel closed); you parent the frame and place it:
--       - props.player   the LocalPlayer (EdgeSlot's and EdgeBox's attributes are on it);
--       - props.name     its disc's name in Kit.Display.EdgeButtons (its EdgeSlot.panel name and its EdgeBox attribute,
--                        EdgeBox.name of Kit.Display.EdgeBoxAttribute), fixed for its life;
--       - props.width, props.height   its fixed size per tab set, px at ReferenceHeight (the tallest of its tabs'):
--                        numbers or states;
--       - props.scale    the HUD scale `s` (a number or a state); it lays out at max(PanelMinScale, s)
--                        (HudPaneRules.scale, a UIScale);
--       - props.header, props.tabs, props.body   its blocks' children, top down BlockGap apart: the PaneHeader, the
--                        Track of tabs and the body (a nested HudPane, or the tab's own content); nil for none;
--       - compact + bodyHeight select physical pixels, with a fixed header, tabs (tabsVisible defaults to compact),
--         and optional footer of footerHeight below the scrolling body. onScrollFrame receives the frame once
--         after initial layout, before parenting. The caller scopes its own canvas listeners.
--       - props.onOpen   called with true or false each time it opens or closes, after it shows or hides.
--       It is the Panel plate (HudText.plate, with its GlassEdge line), CornerRadius corners and PanelPadding inside,
--       and shows only while open; there is no close button (its disc toggles it). Its frame shows inside EdgeSlot's
--       apply, before EdgeSlot names it in Kit.Display.EdgeOpenAttribute, so its EdgeBox is there when a reader looks.
-- Kit values (Kit.Display): EdgeOpenAttribute, EdgePresence, EdgeBoxAttribute, BlockGap, PanelPadding, CornerRadius,
-- PanelMinScale.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudEdgePanel. Mirror of studio/player/client/HudEdgePanel.luau in the
-- project folder.
local Rules = require("./HudControlRules")
local EdgeBox = require("./EdgeBox")
local EdgeSlot = require("./EdgeSlot")
local Fusion = require("../Packages/Fusion")
local HudLines = require("./HudLines")
local HudLook = require("./HudLook")
local HudPaneRules = require("./HudPaneRules")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local Kit = require("../DalbitShared/Kit")

type Scope = HudProps.Scope
type Child = Fusion.Child

local N = HudLook.Name
local Children = Fusion.Children
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Header = "Header", Tabs = "Tabs", Body = "Body", Footer = "Footer" })
local ORDER = table.freeze({ Header = 1, Tabs = 2, Body = 3, Footer = 4 })

-- a block: a clear frame as wide as the panel and as tall as what it holds
local function block(scope: Scope, name: string, order: number, child: Child?): Frame
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = CLEAR,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		[Children] = if child ~= nil then { child } else {},
	}) :: Frame
end

-- Physical-pixel panels keep the same origin through size changes. Only the
-- middle scrolls. The caller supplies the capped outer height and full canvas.
local function scrolling(
	scope: Scope,
	props: HudProps.EdgePanelProps,
	compact: HudProps.UsedAs<boolean>,
	bodyHeight: HudProps.UsedAs<number>
): Frame
	local root = scope:New("Frame")({ Name = props.name, Visible = false }) :: Frame
	local edge = HudText.plate(root, HudText.PlateRole.Panel)
	local corner = HudLook.corner(root)
	local heading = block(scope, NAME.Header, ORDER.Header, props.header)
	local divider = HudLines.rule(heading)
	divider.AnchorPoint = Vector2.new(0, 1)
	divider.Position = UDim2.fromScale(0, 1)
	local tabs = block(scope, NAME.Tabs, ORDER.Tabs, props.tabs)
	local footerHeight, tabsVisible = props.footerHeight, props.tabsVisible
	local footer = if props.footer ~= nil then block(scope, NAME.Footer, ORDER.Footer, props.footer) else nil
	if footer ~= nil then
		footer.AutomaticSize = Enum.AutomaticSize.None
		footer.Parent = root
	end
	for _, row in { heading, tabs } do
		row.AutomaticSize = Enum.AutomaticSize.None
		row.Parent = root
	end
	-- Reserve a lane in the panel padding so the content width stays constant.
	local bar = HudLook.number(N.ScrollBarWidth)
	local body = scope:New("ScrollingFrame")({
		Name = NAME.Body,
		Parent = root,
		BackgroundTransparency = CLEAR,
		BorderSizePixel = 0,
		ScrollBarThickness = bar,
		ScrollBarImageColor3 = HudLook.color(N.Led),
		ScrollBarImageTransparency = 0,
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		[Fusion.Children] = props.body,
	}) :: ScrollingFrame
	local function update()
		local style = HudLook.screen(Fusion.peek(compact))
		local height = Fusion.peek(props.height)
		local width = Fusion.peek(props.width)
		local pad = style.Pad
		root.Size = UDim2.fromOffset(width, height)
		root.BackgroundColor3 = style.Glass
		root.BackgroundTransparency = style.GlassTransparency
		edge.Transparency = style.EdgeTransparency
		divider.BackgroundTransparency = style.EdgeTransparency
		corner.CornerRadius = UDim.new(0, style.Radius)
		local rows = 0
		local showTabs = Rules.tabs(Fusion.peek(compact), if tabsVisible ~= nil then Fusion.peek(tabsVisible) else nil)
		for _, row in { heading, tabs } do
			row.Visible = if row == heading then props.header ~= nil else props.tabs ~= nil and showTabs
			row.Position = UDim2.fromOffset(pad, pad + rows * (style.Target + style.Gap))
			row.Size = UDim2.new(1, -2 * pad, 0, style.Target)
			if row.Visible then
				rows += 1
			end
		end
		local actionHeight = if footer ~= nil and footerHeight ~= nil then Fusion.peek(footerHeight) else 0
		local top, room, footerTop = Rules.body(height, pad, rows, style.Target, style.Gap, actionHeight)
		if footer ~= nil then
			footer.Visible = actionHeight > 0
			footer.Position = UDim2.fromOffset(pad, footerTop)
			footer.Size = UDim2.new(1, -2 * pad, 0, math.max(0, actionHeight))
		end
		body.Position = UDim2.fromOffset(pad, top)
		body.Size = UDim2.new(1, bar - 2 * pad, 0, room)
		body.CanvasSize = UDim2.fromOffset(0, Fusion.peek(bodyHeight))
	end
	scope:Observer(compact):onChange(update)
	scope:Observer(props.width):onChange(update)
	scope:Observer(props.height):onChange(update)
	if tabsVisible ~= nil then
		scope:Observer(tabsVisible):onChange(update)
	end
	if footerHeight ~= nil then
		scope:Observer(footerHeight):onChange(update)
	end
	scope:Observer(bodyHeight):onBind(update)
	if props.onScrollFrame ~= nil then
		props.onScrollFrame(body)
	end
	return root
end
local function plate(scope: Scope, props: HudProps.EdgePanelProps): Frame
	local width, height, s = props.width, props.height, props.scale
	local floor = HudLook.number(N.PanelMinScale)
	local pad = UDim.new(0, HudLook.number(N.PanelPadding))
	local root = scope:New("Frame")({
		Name = props.name,
		Visible = false,
		Size = scope:Computed(function(use): UDim2
			return UDim2.fromOffset(use(width), use(height))
		end),
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, HudLook.number(N.CornerRadius)) }),
			scope:New("UIPadding")({ PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad }),
			scope:New("UIScale")({
				Scale = scope:Computed(function(use): number
					return HudPaneRules.scale(use(s), floor)
				end),
			}),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, HudLook.number(N.BlockGap)),
			}),
			block(scope, NAME.Header, ORDER.Header, props.header),
			block(scope, NAME.Tabs, ORDER.Tabs, props.tabs),
			block(scope, NAME.Body, ORDER.Body, props.body),
		},
	}) :: Frame
	HudText.plate(root, HudText.PlateRole.Panel)
	return root
end

local function EdgePanel(scope: Scope, props: HudProps.EdgePanelProps): (Frame, EdgeSlot.Panel)
	local root = if props.compact ~= nil and props.bodyHeight ~= nil
		then scrolling(scope, props, props.compact, props.bodyHeight)
		else plate(scope, props)
	local attribute = EdgeBox.name(Kit.Display.EdgeBoxAttribute, props.name)
	for _, connection in EdgeBox.publish(props.player, root, attribute) do
		table.insert(scope, connection)
	end
	local onOpen = props.onOpen
	local panel = EdgeSlot.panel(
		props.player,
		HudLook.text(N.EdgeOpenAttribute),
		HudLook.text(N.EdgePresence),
		props.name,
		function(isOpen: boolean)
			root.Visible = isOpen -- at once, so the box is published before EdgeSlot names the panel open
			if onOpen ~= nil then
				onOpen(isOpen)
			end
			EdgeBox.write(props.player, root, attribute)
		end
	)
	for _, connection in panel.connections do
		table.insert(scope, connection)
	end
	table.insert(scope, function()
		panel.close()
	end)
	return root, panel
end

local HudEdgePanel: HudProps.EdgePanelApi = table.freeze({ EdgePanel = EdgePanel })

return HudEdgePanel
