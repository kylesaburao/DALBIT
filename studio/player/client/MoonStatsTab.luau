--!strict
-- The MOON panel's STATS tab (README section 30; brief 36 panel 08; brief 61 S6, items 184, 185 and 189, the Tabs board
-- and PhoneStats), a Fusion tree of the house components: State's statRows (MoonRules.stats) as one group per
-- Kit.Profile.StatGroups name, each a title row (HudType.Label on HudListRules.Tier.Title, RowGap in from the group's
-- edge, HudListRules.titleHeight tall), MoonContentRules.titleGap, then a HudList of fact rows
-- (MoonContentRules.factRows: a META label and its VALUE number on the group's one right edge).
-- Screen space is MoonTabFit's, from the tab's model, never measured from the drawing: `fit` places the groups in the
-- data tab's room (MoonTabFit.dataRoom: wide, the panel's HeaderMinWidth floor; side by side while they fit, else
-- wrapped). Wide, a line fills that room, its groups BlockGap apart with no divider (the Tabs board); a compact line
-- fills the panel's width, the spare room in its gaps, a divider centred in each. It gives the panel its content size
-- (MoonTabs' fit); each group stands in its placed box, the content the room's lead down. A group's size is MoonContentRules.factWidth and factHeight on
-- MoonTabFit.measure's widths; a placement other than the one drawn draws the tab again. Each drawing's Fusion scope is
-- cleaned when its root goes.
--   MoonStatsTab.new(state) -> Tab   the tab over the panel's state (MoonHudState: its view's statRows)
--   tab.render(b, draw)              tab box b drawn from draw.state (b already cleared)
--   tab.fit(room) -> MoonTabFit.Fit?   the content size in that room; nil until a view arrives
-- Kit values: Kit.Display's RowGap, SectionGap, ListLineHeight, ValueRowHeight, ButtonHeight and BlockGap; Kit.MoonPanel's
-- ContentGroupGap, ContentGroupGapMost, Unavailable and the room's sizes (MoonTabFit.roomTokens).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local Fusion = require("../Packages/Fusion")
local HudLines = require("./HudLines")
local HudList = require("./HudList")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local Kit = require("../DalbitShared/Kit")
local MoonContentRules = require("./MoonContentRules")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")

type Draw = MoonLook.Draw
type Scope = HudProps.Scope
export type Tab = { render: MoonTabs.Render, fit: MoonTabs.Fit }
-- the model in a room: the groups and their placement
type Model = { groups: { MoonContentRules.Group }, placement: MoonTabFit.Placement }

local MoonStatsTab = {}

local D, V = Kit.Display, Kit.MoonPanel
local Children = Fusion.Children
local GAPS: MoonTabFit.Gaps =
	{ across = V.ContentGroupGap, most = V.ContentGroupGapMost, down = D.BlockGap, fill = D.BlockGap }
local HEIGHTS: MoonContentRules.Heights = D
local ROOM = MoonTabFit.roomTokens(V, D)
local MEASURE = MoonTabFit.measure(D)
local STATS = MoonNames.Tab.Stats
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local TIER = HudListRules.Tier
local CLASS = table.freeze({ Frame = "Frame", List = "UIListLayout", Padding = "UIPadding", Flex = "UIFlexItem" })

local function clear(scope: Scope, props: { [any]: any }): Frame
	props.BackgroundTransparency = CLEAR
	props.BorderSizePixel = 0
	return scope:New(CLASS.Frame)(props) :: Frame
end

-- a group's title row: its words filling the left (HudType.Label's fit: a tier down, then cut, never past their box),
-- its state (META, Rest) at the right, RowGap in from the group's edges and RowGap after the words
local function heading(scope: Scope, g: MoonContentRules.Group): Frame
	local words = HudType.Label(scope, { spec = { tier = TIER.Title, text = g.heading }, fit = {} })
	scope:Hydrate(words)({
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 1),
		[Children] = { scope:New(CLASS.Flex)({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	local kids: { Fusion.Child } = {
		scope:New(CLASS.Padding)({ PaddingLeft = UDim.new(0, D.RowGap), PaddingRight = UDim.new(0, D.RowGap) }),
		scope:New(CLASS.List)({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, D.RowGap),
		}),
		words,
	}
	local state = g.state
	if state ~= nil then
		local tag =
			HudType.Label(scope, { spec = { tier = TIER.Count, strength = HudNames.Strength.Rest, text = state } })
		tag.LayoutOrder = 2
		table.insert(kids, tag)
	end
	return clear(
		scope,
		{ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, HudListRules.titleHeight(HEIGHTS)), [Children] = kids }
	)
end

local function group(scope: Scope, g: MoonContentRules.Group, box: MoonTabFit.Box): Frame
	local rows = MoonContentRules.factRows(g)
	return clear(scope, {
		Position = UDim2.fromOffset(box.x, box.y),
		Size = UDim2.fromOffset(box.width, box.height),
		[Children] = {
			scope:New(CLASS.List)({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			heading(scope, g),
			clear(scope, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, MoonContentRules.titleGap(HEIGHTS)) }),
			clear(scope, {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, HudListRules.listHeight(rows, HEIGHTS)),
				[Children] = {
					HudList.List(scope, {
						rows = rows,
						onPick = function() end, -- fact rows only: none is pressed
					}),
				},
			}),
		},
	})
end

local function dividers(scope: Scope, p: MoonTabFit.Placement): { Fusion.Child }
	local out: { Fusion.Child } = {}
	for _, d in p.dividers do
		local rule = HudLines.rule(nil, { vertical = true, length = d.height })
		table.insert(scope, rule)
		rule.AnchorPoint, rule.Position = Vector2.new(0.5, 0), UDim2.fromOffset(d.x, d.y)
		table.insert(out, rule)
	end
	return out
end

function MoonStatsTab.new(state: MoonHudState.State): Tab
	local laid: MoonTabFit.Room? = nil -- the room the panel last laid STATS out in
	local drawn: string? = nil -- the placement last drawn (MoonTabFit.key)
	local shownDraw: Draw? = nil

	local function redraw()
		local d = shownDraw
		if d ~= nil and d.state.shown == STATS then
			d.render()
		end
	end

	local function model(room: MoonTabFit.Room): Model?
		local view = state.view
		if view == nil then
			return nil
		end
		local groups = MoonContentRules.groups(MoonRules.stats(view.statRows, V))
		local sizes: { MoonTabFit.Size } = {}
		for i, g in groups do
			sizes[i] = {
				width = MoonContentRules.factWidth(g, MEASURE, D.RowGap),
				height = MoonContentRules.factHeight(g, HEIGHTS),
			}
		end
		return { groups = groups, placement = MoonTabFit.place(sizes, MoonTabFit.dataRoom(room, ROOM), GAPS) }
	end

	local function fit(room: MoonTabFit.Room): MoonTabFit.Fit?
		laid = room
		local m = model(room)
		if m == nil then
			return nil
		end
		if drawn ~= nil and drawn ~= MoonTabFit.key(m.placement) then
			drawn = nil
			task.defer(redraw)
		end
		return MoonTabFit.content(m.placement, room)
	end

	local function render(b: Frame, draw: Draw)
		shownDraw = draw
		-- not laid out in this mode yet: drawn in the panel's last body, then again once the panel lays it out
		local last = laid
		local room: MoonTabFit.Room = if last ~= nil and last.mode == draw.mode
			then last
			else MoonTabFit.firstRoom(draw.state.mode, draw.state.panelW, draw.state.bodyH, ROOM)
		local m = model(room)
		if m == nil then
			draw.look.note(b, HudText.Role.Disabled, V.Unavailable)
			return
		end
		drawn = MoonTabFit.key(m.placement)
		local scope: Scope = Fusion.scoped(Fusion)
		local kids: { Fusion.Child } = dividers(scope, m.placement)
		for i, g in m.groups do
			table.insert(kids, group(scope, g, m.placement.boxes[i]))
		end
		local root = clear(scope, {
			Size = UDim2.fromOffset(m.placement.width, m.placement.height),
			[Children] = kids,
		})
		-- the drawing's scope ends with its root (the connection is the scope's, cleaned with it)
		table.insert(
			scope,
			root.Destroying:Connect(function()
				Fusion.doCleanup(scope)
			end)
		)
		draw.look.place(root, b)
	end

	return { render = render, fit = fit }
end

return table.freeze(MoonStatsTab)
