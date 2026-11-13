--!strict
-- A MOON data tab of fact groups (brief 61 items 184, 185, 189 and 192.1; the accepted Tabs board's STATS and EVENTS,
-- PhoneStats and PhoneEvents), a Fusion tree of the house components, which MoonStatsTab and MoonEventsTab each make
-- over their own groups (MoonContentRules.Group). Each group is a title row (HudType.Label on HudListRules.Tier.Title,
-- HudListRules.titleHeight tall; its state at the right content edge: META words at Rest, or a Tag pill,
-- HudChips.tag), MoonContentRules.titleGap, then a flush HudList of fact rows (MoonContentRules.factRows), with no
-- inset of its own.
-- Screen space is MoonTabFit's, from the tab's model, never measured from the drawing: `fit` places the groups in the
-- data tab's room (MoonTabFit.dataRoom: wide, the panel's floor; compact, SectionGap clear of the body's right,
-- MoonTabFit.clearRoom: on a phone room the tab's declared columns, `compact`, else the Tabs board's lines) and gives the panel its content size (MoonTabs' fit); each
-- group stands in its placed box. A placement other than the one drawn draws the tab again; `update` sets the drawn
-- rows and states in place while the placement holds. Each drawing's Fusion scope is cleaned when its root goes.
--   MoonFactTab.new(spec) -> Tab   spec: { name (the tab's MoonNames.Tab), groups () -> { Group }? (nil: no source yet,
--       the tab notes Kit.MoonPanel.Unavailable), compact { { string } }? (the phone board's columns of group ids) }
--   tab.render(b, draw)   tab box b (emptied first) drawn from the groups now
--   tab.fit(room) -> MoonTabFit.Fit?   the content size in that room; nil while there are no groups
--   tab.update()          the groups again: in place while their placement holds, else the tab drawn anew while shown
-- Kit values: Kit.Display's RowGap, SectionGap, TagPaddingX, ListLineHeight, ValueRowHeight, ButtonHeight and BlockGap;
-- Kit.MoonPanel's Unavailable and the room's sizes (MoonTabFit.roomTokens).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonFactTab. Mirror of studio/player/client/MoonFactTab.luau in the
-- project folder.
local Fusion = require("../Packages/Fusion")
local HudChips = require("./HudChips")
local HudList = require("./HudList")
local HudListRules = require("./HudListRules")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonContentRules = require("./MoonContentRules")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")

type Draw = MoonLook.Draw
type Scope = HudProps.Scope
type Group = MoonContentRules.Group
export type Spec = { name: string, groups: () -> { Group }?, compact: { { string } }? }
export type Tab = { render: MoonTabs.Render, fit: MoonTabs.Fit, update: () -> () }
-- the model in a room: the groups and their placement
type Model = { groups: { Group }, placement: MoonTabFit.Placement }
-- a drawn group's state objects, set in place by update
type Drawn = { rows: Fusion.Value<{ HudTypes.ListRowSpec }>, state: Fusion.Value<string> }

local MoonFactTab = {}

local D, V = Kit.Display, Kit.MoonPanel
local Children = Fusion.Children
local TIER = HudListRules.Tier
local HEIGHTS: MoonContentRules.Heights = D
local WIDTHS: MoonContentRules.Widths = D
local ROOM = MoonTabFit.roomTokens(V, D)
local MEASURE = MoonTabFit.measure(D)
local CLEAR = 1 -- a fully clear frame (Roblox's transparency scale)
local CLASS = table.freeze({ Frame = "Frame", List = "UIListLayout", Flex = "UIFlexItem" })
local NONE = "" -- a state with no words: its label hidden

local function clear(scope: Scope, props: { [any]: any }): Frame
	props.BackgroundTransparency = CLEAR
	props.BorderSizePixel = 0
	return scope:New(CLASS.Frame)(props) :: Frame
end

-- a group's title row: its words filling the left (HudType.Label's fit), its state at the right content edge, RowGap
-- after the words: META words at Rest, or a Tag pill; all in the row's words frame (MoonNames.Gui.SectionWords:
-- MoonHeadings hides it while the row is partly past a scroll edge)
local function title(scope: Scope, g: Group, state: Fusion.Value<string>): Frame
	local words = HudType.Label(scope, { spec = { tier = TIER.Title, text = g.heading }, fit = {} })
	scope:Hydrate(words)({
		LayoutOrder = 1,
		Size = UDim2.fromScale(0, 1),
		[Children] = { scope:New(CLASS.Flex)({ FlexMode = Enum.UIFlexMode.Fill }) },
	})
	local kids: { Fusion.Child } = {
		scope:New(CLASS.List)({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, D.RowGap),
		}),
		words,
	}
	if g.tag == true then
		local tag = HudChips.tag(nil, Fusion.peek(state))
		table.insert(scope, tag.root)
		tag.root.LayoutOrder = 2
		table.insert(
			scope,
			scope:Observer(state):onChange(function()
				HudText.text(tag.label, Fusion.peek(state))
			end)
		)
		table.insert(kids, tag.root)
	elseif g.state ~= nil then
		local label = HudType.Label(scope, {
			spec = scope:Computed(function(use): HudTypes.TextSpec
				return { tier = TIER.Count, strength = HudNames.Strength.Rest, text = use(state) }
			end),
		})
		label.LayoutOrder = 2
		table.insert(kids, label)
	end
	local held = clear(scope, { Name = MoonNames.Gui.SectionWords, Size = UDim2.fromScale(1, 1), [Children] = kids })
	return clear(
		scope,
		{ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, HudListRules.titleHeight(HEIGHTS)), [Children] = { held } }
	)
end

local function group(scope: Scope, g: Group, box: MoonTabFit.Box, drawn: Drawn): Frame
	local rows = Fusion.peek(drawn.rows)
	return clear(scope, {
		Position = UDim2.fromOffset(box.x, box.y),
		Size = UDim2.fromOffset(box.width, box.height),
		[Children] = {
			scope:New(CLASS.List)({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			title(scope, g, drawn.state),
			clear(scope, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, MoonContentRules.titleGap(HEIGHTS)) }),
			clear(scope, {
				LayoutOrder = 3,
				Size = UDim2.new(1, 0, 0, HudListRules.listHeight(rows, HEIGHTS)),
				[Children] = {
					HudList.List(scope, {
						rows = drawn.rows,
						onPick = function() end, -- fact rows only: none is pressed
					}),
				},
			}),
		},
	})
end

-- a group's state's words (none: hidden)
local function stateOf(g: Group): string
	return if g.state ~= nil then g.state else NONE
end

function MoonFactTab.new(spec: Spec): Tab
	local laid: MoonTabFit.Room? = nil -- the room the panel last laid the tab out in
	local drawnKey: string? = nil -- the placement last drawn (MoonTabFit.key)
	local drawnGroups: { Drawn }? = nil -- the last drawing's state objects
	local shownDraw: Draw? = nil

	local function redraw()
		local d = shownDraw
		if d ~= nil and d.state.shown == spec.name then
			d.render()
		end
	end

	local function model(room: MoonTabFit.Room): Model?
		local groups = spec.groups()
		if groups == nil then
			return nil
		end
		local sizes: { MoonTabFit.Size } = {}
		local ids: { string } = {}
		for i, g in groups do
			sizes[i] = {
				width = MoonContentRules.factWidth(g, MEASURE, WIDTHS),
				height = MoonContentRules.factHeight(g, HEIGHTS),
			}
			ids[i] = if g.id ~= nil then g.id else g.heading
		end
		-- the phone boards' columns on a phone only (the house phone rule); elsewhere the Tabs board's arrangement
		local compact = spec.compact
		local columns = if compact ~= nil and room.phone == true then MoonTabFit.columnsOf(ids, compact) else nil
		return {
			groups = groups,
			placement = MoonTabFit.place(
				sizes,
				MoonTabFit.clearRoom(MoonTabFit.dataRoom(room, ROOM), D.SectionGap),
				D.BlockGap,
				columns
			),
		}
	end

	local function fit(room: MoonTabFit.Room): MoonTabFit.Fit?
		laid = room
		local m = model(room)
		if m == nil then
			return nil
		end
		if drawnKey ~= nil and drawnKey ~= MoonTabFit.key(m.placement) then
			drawnKey = nil
			task.defer(redraw)
		end
		return MoonTabFit.content(m.placement, room)
	end

	local function render(b: Frame, draw: Draw)
		shownDraw = draw
		draw.look.clear(b)
		drawnGroups = nil
		-- not laid out in this mode yet: drawn in the panel's last body, then again once the panel lays it out
		local last = laid
		local room: MoonTabFit.Room = if last ~= nil and last.mode == draw.mode
			then last
			else MoonTabFit.firstRoom(draw.state.mode, draw.state.panelW, draw.state.bodyH, ROOM, draw.state.phone)
		local m = model(room)
		if m == nil then
			draw.look.note(b, HudText.Role.Disabled, V.Unavailable)
			return
		end
		drawnKey = MoonTabFit.key(m.placement)
		local scope: Scope = Fusion.scoped(Fusion)
		local made: { Drawn } = {}
		local kids: { Fusion.Child } = {}
		for i, g in m.groups do
			made[i] = { rows = scope:Value(MoonContentRules.factRows(g)), state = scope:Value(stateOf(g)) }
			table.insert(kids, group(scope, g, m.placement.boxes[i], made[i]))
		end
		drawnGroups = made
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

	local function update()
		local room, made = laid, drawnGroups
		if room == nil or made == nil then
			return
		end
		local m = model(room)
		if m == nil or #m.groups ~= #made or MoonTabFit.key(m.placement) ~= drawnKey then
			redraw()
			return
		end
		for i, g in m.groups do
			made[i].rows:set(MoonContentRules.factRows(g))
			made[i].state:set(stateOf(g))
		end
	end

	return { render = render, fit = fit, update = update }
end

return table.freeze(MoonFactTab)
