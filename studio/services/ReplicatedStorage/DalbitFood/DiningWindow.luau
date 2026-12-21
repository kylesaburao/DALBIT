--!strict
-- One prompt-opened dining pane per owner. Supply a full-screen GUI, call show
-- for each new snapshot, and close for seat/range loss. No remote subscriptions.
local Fusion = require("../Packages/Fusion")
local EdgeSlot = require("../DalbitPlayer/EdgeSlot")
local HousePromptRules = require("../DalbitPlayer/HousePromptRules")
local HudHost = require("../DalbitPlayer/HudHost")
local HudViewport = require("../DalbitPlayer/HudViewport")
local HudLook = require("../DalbitPlayer/HudLook")
local HudLayout = require("../DalbitPlayer/HudLayout")
local HudRail = require("../DalbitPlayer/HudRail")
local HudRegions = require("../DalbitPlayer/HudRegions")
local HudEdgePanel = require("../DalbitPlayer/HudEdgePanel")
local HudPaneHeader = require("../DalbitPlayer/HudPaneHeader")
local HudFocus = require("../DalbitPlayer/HudFocus")
local HudModal = require("../DalbitPlayer/HudModal")
local HudProps = require("../DalbitPlayer/HudProps")
local Kit = require("../DalbitShared/Kit")
local Page = require("./DiningPage")
local Components = require("./DiningComponents")
local Layout = require("./DiningLayout")
local Window = {}
export type Handle = { show: (Page.Page) -> (), close: () -> (), isOpen: () -> boolean }
local D = Kit.Display
local function slot(scope: HudProps.Scope): Frame
	return scope:New("Frame")({ BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }) :: Frame
end
local function rightEdge(player: Player, name: string, screen: HudViewport.Snapshot, gap: number): number
	local safe = screen.safe
	local right = screen.w - safe.right
	if screen.phone then
		return right - gap
	end
	local _, count = EdgeSlot.index(D.EdgeButtons, name, EdgeSlot.shown(player, D.EdgePresence))
	local jump = screen.movement.Jump
	return right
		- gap
		- EdgeSlot.extent(
			count,
			screen.h - safe.top - safe.bottom,
			screen.scale,
			D,
			if jump ~= nil then jump.y - safe.top else nil,
			safe.right
		)
end
function Window.new(scope: HudProps.Scope, gui: ScreenGui, player: Player, name: string, dismiss: () -> ()): Handle
	local header, tabs, footer = slot(scope), slot(scope), slot(scope)
	local width, height, canvas, foot = scope:Value(0), scope:Value(0), scope:Value(0), scope:Value(0)
	local compact, hasTabs = scope:Value(false), scope:Value(false)
	local scroll: ScrollingFrame
	local opened = false
	local anchor = HudLayout.anchor()
	local current: Page.Page? = nil
	local drawn: Page.Page? = nil
	local drawnPlan: Layout.Plan? = nil
	local content: HudProps.Scope? = nil
	local function clear()
		if content ~= nil then
			Fusion.doCleanup(content)
			content = nil
		end
		drawn = nil
	end
	local function changed(on: boolean)
		opened = on
		if on then
			anchor = HudLayout.anchor()
		else
			current = nil
			dismiss()
		end
		HudHost.flush()
	end
	local root, edge = HudEdgePanel.EdgePanel(scope, {
		name = name,
		player = player,
		width = width,
		height = height,
		scale = 1,
		compact = compact,
		header = header,
		tabs = tabs,
		tabsVisible = hasTabs,
		footer = footer,
		footerHeight = foot,
		bodyHeight = canvas,
		onScrollFrame = function(frame)
			scroll = frame
		end,
		onOpen = changed,
	})
	root.Active = true
	root.Parent = gui
	local function release()
		HudFocus.leave(root)
		HudModal.shared().hold(name, false)
		EdgeSlot.cover(player, D.EdgeCoverAttribute, name, false)
		clear()
	end
	table.insert(scope, release)
	local plan: Layout.Plan? = nil
	local function measure(screen: HudViewport.Snapshot): HudRegions.Claim?
		local page = current
		if not opened or page == nil then
			return nil
		end
		local phone = screen.phone == true
		local m = HudLook.screen(phone)
		local right = rightEdge(player, name, screen, m.Gap)
		if phone and name == Kit.Food.Menu.EdgeSelf then
			right = Layout.menuRight(screen, right, m)
		end
		local wanted = (if page.grid or #page.tabs > 0 then 2 * m.Inner else m.Inner) + 2 * m.Pad
		local mid = if anchor.top == nil
				or anchor.w ~= screen.w
				or anchor.h ~= screen.h
			then HudRail.midpoint(screen.origin)
			else nil
		local minimum = { w = 4 * m.Target + 2 * m.Pad, h = 2 * (m.Target + m.Pad) + m.Gap }
		local probe = HudLayout.panel(screen, right, wanted, screen.h, m.Gap, table.clone(anchor), mid, minimum)
		if probe.w <= 0 then
			return nil
		end
		local layout =
			Layout.plan(page, m, probe.w - 2 * m.Pad, phone, Components.measure, D.IconSmall + D.RowGap, probe.h)
		Layout.fit(layout, m, probe.h)
		plan = layout
		minimum.h = layout.fixed + m.Target
		local at = HudLayout.panel(screen, right, probe.w, layout.height, m.Gap, anchor, mid, minimum)
		if at.w <= 0 or at.h <= 0 then
			return nil
		end
		return {
			at = at,
			region = HudRegions.Region.Panel,
			visible = true,
			size = { w = at.w, h = at.h },
			priority = HudHost.Priority.Panel,
			disc = name,
		}
	end
	local function apply(box: HudRegions.Rect?, screen: HudViewport.Snapshot)
		local page, layout = current, plan
		if box == nil or page == nil or layout == nil then
			root.Visible = false
			if drawn ~= nil then
				release()
			end
			return
		end
		local phone = screen.phone == true
		root.Position = UDim2.fromOffset(box.x, box.y)
		root.Visible = true
		height:set(box.h)
		if
			drawn == page
			and drawnPlan ~= nil
			and drawnPlan.canvas == layout.canvas
			and drawnPlan.scrollTabs == layout.scrollTabs
			and drawnPlan.scrollActions == layout.scrollActions
			and Fusion.peek(width) == box.w
			and Fusion.peek(compact) == phone
		then
			return
		end
		clear()
		local child = Fusion.scoped(Fusion)
		content, drawn = child, page
		drawnPlan = layout
		width:set(box.w)
		compact:set(phone)
		foot:set(layout.footer)
		canvas:set(layout.canvas)
		hasTabs:set(#page.tabs > 0 and not layout.scrollTabs)
		local m = HudLook.screen(phone)
		local inner = box.w - 2 * m.Pad
		local titleWidth = inner
		local tag = page.tag
		if name == Kit.Food.Menu.EdgeSelf then
			local prompt = HousePromptRules.layout(Kit.Food.Menu.Title, "", inner, m)
			local room, exit = Layout.menuHeader(inner, m, prompt)
			titleWidth = room
			Components.menuExit(child, header, exit, prompt, phone, edge.close)
			if
				page.back ~= nil
				or (
					tag ~= nil
					and Components.measure(page.title, m.Title) + m.Gap + Components.measure(tag, m.Meta) > room
				)
			then
				tag = nil
			end
		end
		local title = HudPaneHeader.PaneHeader(child, {
			compact = compact,
			spec = {
				title = page.title,
				tag = tag,
				parent = page.parent,
				back = page.back,
			},
		})
		title.Size = UDim2.fromOffset(titleWidth, m.Target)
		title.Parent = header
		if #page.tabs > 0 then
			local strip = tabs
			if layout.scrollTabs then
				strip = slot(child)
				strip.Size = UDim2.new(1, 0, 0, HudLook.screen(phone).Target)
				strip.Parent = scroll
			end
			Components.categories(child, strip, page, layout, HudLook.screen(phone))
		end
		local first = Components.body(child, scroll, page, layout, phone)
		for i, action in page.actions do
			local button = Components.button(
				child,
				if layout.scrollActions then scroll else footer,
				action,
				layout.actions[i],
				phone
			)
			if first == nil and not action.disabled and not action.pending then
				first = button
			end
		end
		HudModal.shared().hold(name, true)
		EdgeSlot.cover(player, D.EdgeCoverAttribute, name, phone)
		HudFocus.enter(root, nil, page.back or edge.close, first)
	end
	table.insert(scope, HudHost.claim(name, measure, apply))
	local function show(page: Page.Page)
		current = page
		if opened then
			HudHost.invalidate()
		else
			edge.open()
		end
	end
	return { show = show, isOpen = edge.isOpen, close = edge.close }
end
return table.freeze(Window)
