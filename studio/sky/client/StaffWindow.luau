--!strict
-- STAFF uses one edge opening. A detail temporarily hosts its live category
-- controller so typing, pending requests and venue selection survive refreshes.
local GuiService = game:GetService("GuiService")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local EdgeBox = require("../DalbitPlayer/EdgeBox")
local EdgeDisc = require("../DalbitPlayer/EdgeDisc")
local EdgeSlot = require("../DalbitPlayer/EdgeSlot")
local HudIcons = require("../DalbitPlayer/HudIcons")
local HudLook = require("../DalbitPlayer/HudLook")
local HudNames = require("../DalbitPlayer/HudNames")
local Sheet = require("../DalbitPlayer/WorkSheet")
local Surface = require("../DalbitPlayer/WorkSurface")
local Layout = require("./PanelLayout")
local PanelUi = require("./PanelUi")
local N = require("./SkyNames")
local D, W, G = Kit.Display, PanelUi.WORDS, Layout.Group
local GROUPS = table.freeze({ [G.Everywhere] = W.Everywhere, [G.Venues] = W.Venues, [G.People] = W.People })
local Window = {}
export type Handle = { gui: ScreenGui, pane: Frame, version: TextLabel, refresh: () -> (), close: () -> () }
function Window.new(
	ui: PanelUi.Ui,
	player: Player,
	titles: { [string]: string },
	sections: { [string]: PanelUi.Section },
	pages: { [string]: Frame }
): Handle
	local life = Fusion.scoped(Fusion)
	local v = ui.values
	local name = v.EdgeName
	local gui = Surface.gui(life, N.Inst.SkyPanel, v.DisplayOrder)
	local storage = life:New("Frame")({ Parent = gui, Visible = false }) :: Frame
	local version = ui.label(storage, "", UDim2.new(), N.Role.Secondary)
	local edge: EdgeSlot.Panel
	local disc = EdgeDisc.new(gui, {
		name = name,
		icon = HudIcons.Name.badge,
		label = v.Title,
		onActivated = function()
			edge.toggle()
		end,
	})
	local opened = false
	local selected: string? = nil
	local saved = Vector2.zero
	local draw: () -> ()
	ui.paneW = math.min(ui.paneW, HudLook.screen(true).Inner)
	local view = Surface.new({
		name = N.Inst.SkyPanel,
		gui = gui,
		disc = name,
		invoker = disc.root,
		back = function()
			edge.close()
		end,
		visible = function(on, phone)
			EdgeSlot.cover(player, D.EdgeCoverAttribute, name, on and phone)
			ui.setPhone(phone)
		end,
		slot = function(scope, frame, key)
			local page = pages[key]
			local scroller = scope:New("ScrollingFrame")({
				Parent = frame,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollingDirection = Enum.ScrollingDirection.X,
				CanvasSize = UDim2.fromOffset(ui.paneW, 0),
				ScrollBarThickness = 0,
			}) :: ScrollingFrame
			page.Size = UDim2.fromOffset(ui.paneW, 0)
			page.Parent = scroller
			page.Visible = true
			local height = page.AbsoluteSize.Y
			table.insert(
				scope,
				page:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					if selected == key and page.AbsoluteSize.Y ~= height then
						height = page.AbsoluteSize.Y
						draw()
					end
				end)
			)
			table.insert(scope, function()
				page.Visible = false
				page.Parent = storage
			end)
		end,
	})
	local buttons: { [string]: Sheet.Action } = {}
	local function back()
		local previous = selected
		local focused = GuiService.SelectedObject ~= nil
		selected = nil
		draw()
		view.body.CanvasPosition = saved
		if previous and focused then
			GuiService.SelectedObject = view.button(buttons[previous])
		end
	end
	local function choose(key: string)
		saved = view.body.CanvasPosition
		selected = key
		local openedSection = sections[key].opened
		if openedSection then
			openedSection()
		end
		sections[key].refresh()
		draw()
	end
	draw = function()
		if not opened then
			return
		end
		local key = selected
		if key then
			local page = Sheet.page(titles[key], nil, nil, nil)
			page.header.parent = v.Title
			page.header.back = back
			table.insert(page.rows, { slot = key, height = math.max(D.ScreenTarget, pages[key].AbsoluteSize.Y) })
			view.show(page)
			return
		end
		local page = Sheet.page(v.Title, "STAFF ONLY", nil, nil)
		page.wide = true
		for _, group in Layout.GROUPS do
			Sheet.line(page, GROUPS[group.name], nil, HudNames.Tier.Meta)
			local category = Sheet.categories(page)
			for _, id in group.sections do
				local state = sections[id].rail()
				local action = category(titles[id], state, function()
					choose(id)
				end)
				buttons[id] = action
			end
		end
		if version.Text ~= "" then
			Sheet.line(page, version.Text, nil, HudNames.Tier.Meta)
		end
		view.show(page)
	end
	edge = EdgeSlot.panel(player, D.EdgeOpenAttribute, D.EdgePresence, name, function(on)
		opened = on
		selected = nil
		EdgeDisc.lit(disc, on)
		if on then
			draw()
		else
			view.show(nil)
		end
	end)
	for _, connections in
		{
			edge.connections,
			EdgeBox.publish(player, view.root, EdgeBox.name(D.EdgeBoxAttribute, name)),
		}
	do
		for _, c in connections do
			ui.scope:add(c)
		end
	end
	ui.scope:add(version:GetPropertyChangedSignal("Text"):Connect(draw))
	ui.scope:add(function()
		view.destroy()
		EdgeDisc.destroy(disc)
		Fusion.doCleanup(life)
	end)
	return { gui = gui, pane = storage, version = version, refresh = draw, close = edge.close }
end
return table.freeze(Window)
