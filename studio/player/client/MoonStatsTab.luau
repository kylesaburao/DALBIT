--!strict
-- The MOON panel's STATS tab (README section 30; brief 36 panel 08; brief 61 S6 and item 185, the Tabs board and
-- PhoneStats): State's statRows (MoonRules.stats) as one group per Kit.Profile.StatGroups name, each group's heading
-- over its facts, a fact's label Secondary and its value Primary on the group's right edge (MoonContentView).
-- Screen space is MoonTabFit's, from the tab's model, never measured from the drawing: `fit` places the groups in the
-- body's room (side by side while they fit, else wrapped; a compact line fills the panel's width, the spare room in
-- its gaps) and gives the panel its content size (MoonTabs' fit); the drawing stands each group in its placed box with
-- a divider centred in each gap. A group's size is MoonContentRules' on MoonTextWidths' widths at the Label size; a
-- placement other than the one drawn draws the tab again.
--   MoonStatsTab.new(state) -> Tab   the tab over the panel's state (MoonHudState: its view's statRows)
--   tab.render(b, draw)              tab box b drawn from draw.state (b already cleared)
--   tab.fit(room) -> MoonTabFit.Fit?   the content size in that room; nil until a view arrives
-- Kit values: Kit.MoonPanel's ContentGroupGap, LabelHeight, RowGap, LabelValueGap, Unavailable and the room's sizes
-- (MoonTabFit.RoomTokens); Kit.Display's BlockGap.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonStatsTab. Mirror of studio/player/client/MoonStatsTab.luau in
-- the project folder.
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local Kit = require("../DalbitShared/Kit")
local MoonContentRules = require("./MoonContentRules")
local MoonContentView = require("./MoonContentView")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local MoonRules = require("./MoonRules")
local MoonTabFit = require("./MoonTabFit")
local MoonTabs = require("./MoonTabs")
local MoonTextWidths = require("./MoonTextWidths")

type Draw = MoonLook.Draw
export type Tab = { render: MoonTabs.Render, fit: MoonTabs.Fit }
-- the model in a room: the groups and their placement
type Model = { groups: { MoonContentRules.Group }, placement: MoonTabFit.Placement }

local MoonStatsTab = {}

local D, V = Kit.Display, Kit.MoonPanel
local GAPS: MoonTabFit.Gaps = { across = V.ContentGroupGap, down = D.BlockGap }
local ROOM: MoonTabFit.RoomTokens = V
local STATS = MoonNames.Tab.Stats
local SIZE: HudNames.TextSizeName = HudNames.TextSizeName.Label -- every STATS text's size (the Title, Body and Value tiers of MoonType)

function MoonStatsTab.new(state: MoonHudState.State): Tab
	local widths = MoonTextWidths.new()
	local laid: MoonTabFit.Room? = nil -- the room the panel last laid STATS out in
	local drawn: string? = nil -- the placement last drawn (MoonTabFit.key)
	local shownDraw: Draw? = nil

	local function measure(text: string): number
		return widths.width(text, SIZE)
	end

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
			sizes[i] =
				{ width = MoonContentRules.groupWidth(g, measure, V), height = MoonContentRules.groupHeight(g, V) }
		end
		return { groups = groups, placement = MoonTabFit.place(sizes, room, GAPS) }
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
		local content = MoonContentView.placed(b, draw.look, V, m.placement)
		for _, g in m.groups do
			local group = content.group(g.heading, g.state)
			for _, f in g.facts do
				group.fact(f.label, f.value)
			end
		end
		widths.measure(redraw)
	end

	return { render = render, fit = fit }
end

return table.freeze(MoonStatsTab)
