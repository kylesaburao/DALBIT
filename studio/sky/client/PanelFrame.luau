--!strict
-- The STAFF panel's frame (brief 54 items 6 to 9; README section 15): its ScreenGui (SkyPanel, ResetOnSpawn false, the
-- Panel's DisplayOrder) with its UIScale, the disc that opens it, and the black-glass panel holding two columns: the
-- rail (PanelRail draws in frame.rail) and the one detail pane (each category's page in frame.pane, under its header).
-- The disc: the shared right-edge disc (ReplicatedStorage.DalbitPlayer.EdgeDisc, as every edge disc: the HUD spec's ID
-- badge icon, HudIcons badge; the Title its hover label), at its place among the right-edge discs
-- (Kit.Display.EdgeButtons, the Panel's EdgeName, from ReplicatedStorage.DalbitPlayer.EdgeSlot among the discs present
-- by Kit.Display.EdgePresence); it rests, and lights while the panel is open (EdgeDisc.lit). It sits under the GUI's
-- UIScale, so its place (EdgeSlot.place in screen px at the HUD scale, on touch over the jump button's box,
-- Kit.Display.EdgeJumpAttribute) uses the shared physical centre (EdgeSlot.relative).
-- The panel: a Frame with HudText's Panel plate and CornerRadius corners, placed by StaffLayout.frame beside the disc:
-- on a desktop the rail alone while closed and, open, the rail beside the disc with the pane beyond it, a vertical
-- HudLines rule between; on a phone (StaffLayout.phone: a touch-first device, TouchEnabled without KeyboardEnabled,
-- or a screen too narrow for the footprint) one column at a time, the rail while closed, the pane while
-- open. Each column is a ScrollingFrame (its thin bar ScrollBarWidth in its padding) with ColumnPadding inside on every
-- side, its canvas its content's height; a column taller than the panel scrolls (StaffLayout.scroll): its view stops
-- ColumnPadding above the panel's foot, a FadeHeight fade (the glass over its content, clear to GlassTransparency)
-- stands at the view's foot as the cue that more lies below, and the canvas ends FadeHeight under the content, so the
-- last line (the rail's build version) scrolls clear of the fade; rows never shrink.
-- The pane's header: its title (PaneTitleTextSize) on the left on a desktop; on a phone the back chip (the Panel's Title,
-- STAFF) left, the title centred and the close button right.
--   PanelFrame.new(ui, player, edge) -> Shell
--     ui: PanelUi's kit; player: the local player; edge: ReplicatedStorage.DalbitPlayer's EdgeSlot, EdgeDisc,
--     HudIcons, EdgeBox and HudViewport (Edge; HudViewport gives the screen and its touch, Studio's phone override).
--     Measures the back chip's label (yields).
--   frame.gui, frame.panel, frame.toggle   the ScreenGui, the panel's Frame and the disc's root (its press)
--   frame.rail                     the rail column's content frame (PanelRail's parent)
--   frame.pane                     the pane's content: its header first, then the pages (PanelControls.page)
--   frame.title                    the pane's title label
--   frame.back, frame.close        the phone's back chip and the pane's close button (their presses are the caller's)
--   frame.open(isOpen)             the pane shown or not, and the panel placed again
--   frame.railHeight(h)            the rail's content height (PanelRail's height), and the panel placed again
--   frame.revealRail(band)         the rail scrolled the least that shows a row (its band, PanelRail.band) whole,
--                                  its ring clear of the view's top and of the foot's fade (StaffLayout.reveal)
--   frame.rescale()                the UIScale by the viewport's height, the disc's place and the panel's
--   frame.refreshDisc()            the disc lit while the panel is open, at rest otherwise (EdgeDisc.lit)
-- The force seam: the SkyPanel ScreenGui's boolean attribute ForcePhone (SkyNames.PanelAttr.ForcePhone) overrides
-- phone mode while set, true for the phone's one column and false for the desktop's two; nil (unset) leaves it to
-- StaffLayout.phone. A playtest sets it from the client's command bar and the panel is placed again at once.
-- The ScreenGui and its connections (the pane's content size, the GUI's size, EdgeSlot.watch) are added to ui.scope.
-- Types: Shell, Edge, EdgeSlotApi, EdgeDiscApi, HudIconsApi, EdgeBoxApi, HudViewportApi.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelFrame. Mirror of studio/sky/client/PanelFrame.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelControls = require("./PanelControls")
local StaffLayout = require("./StaffLayout")

local O = N.Other

export type EdgeSlotApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeSlot))
export type EdgeDiscApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeDisc))
export type HudIconsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
export type EdgeBoxApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeBox))
export type HudViewportApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudViewport))
-- the shared edge modules the frame places and draws its disc with (EdgeBox reads the touch jump button's box), and
-- the screen it lays out for (HudViewport)
export type Edge = {
	slot: EdgeSlotApi,
	disc: EdgeDiscApi,
	icons: HudIconsApi,
	box: EdgeBoxApi,
	viewport: HudViewportApi,
}
-- a disc's handle, as EdgeDisc.new makes it
type Disc = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeDisc).new(nil, { name = "", icon = "", label = "" }))

export type Shell = {
	gui: ScreenGui,
	panel: Frame,
	toggle: TextButton,
	rail: Frame,
	pane: Frame,
	title: TextLabel,
	back: TextButton,
	close: TextButton,
	open: (isOpen: boolean) -> (),
	railHeight: (h: number) -> (),
	revealRail: (band: StaffLayout.Band) -> (),
	rescale: () -> (),
	refreshDisc: () -> (),
}

-- a column: its scrolling frame, its canvas padding, its content and its foot's fade
type Column = { scroll: ScrollingFrame, padding: UIPadding, content: Frame, fade: Frame }

local PanelFrame = {}

local CLEAR = 1
local HALF = 0.5
local DOWN = 90 -- degrees: a UIGradient turned to run top to bottom

-- The disc: the shared edge disc (the badge icon, the Title its hover label), set at its place by rescale.
local function disc(ui: PanelUi.Ui, gui: ScreenGui, edge: Edge): Disc
	local made =
		edge.disc.new(gui, { name = ui.values.EdgeName, icon = edge.icons.Name.badge, label = ui.values.Title })
	made.root.AnchorPoint = Vector2.new(HALF, HALF)
	return made
end

-- the glass panel, clipping its columns, hidden until the disc opens it
local function panelOf(ui: PanelUi.Ui, gui: ScreenGui): Frame
	local panel = Instance.new("Frame")
	panel.BorderSizePixel = 0
	panel.ClipsDescendants = true
	panel.Visible = false
	ui.hud.plate(panel, ui.hud.PlateRole.Panel)
	ui.corner(panel, UDim.new(0, ui.values.CornerRadius))
	panel.Parent = gui
	return panel
end

-- a column in the panel: a ScrollingFrame with ColumnPadding inside, its content frame, and its foot's fade over it
local function columnOf(ui: PanelUi.Ui, panel: Frame): Column
	local v, k = ui.values, ui.look
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = CLEAR
	scroll.BorderSizePixel = 0
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = v.ScrollBarWidth
	scroll.ScrollBarImageColor3 = k.Ring
	scroll.ScrollBarImageTransparency = k.RingTransparency
	scroll.CanvasSize = UDim2.new()
	local padding = ui.pad(scroll, v.ColumnPadding, v.ColumnPadding)
	scroll.Parent = panel
	local content = Instance.new("Frame")
	content.BackgroundTransparency = CLEAR
	content.Size = UDim2.fromScale(1, 1)
	content.Parent = scroll
	local fade = Instance.new("Frame")
	fade.BorderSizePixel = 0
	fade.BackgroundColor3 = k.Glass
	fade.BackgroundTransparency = 0
	fade.Visible = false
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = DOWN
	gradient.Transparency = NumberSequence.new(CLEAR, k.GlassTransparency)
	gradient.Parent = fade
	fade.Parent = panel
	return { scroll = scroll, padding = padding, content = content, fade = fade }
end

-- the pane's header: the title, the phone's back chip (STAFF) and close button
local function headerOf(ui: PanelUi.Ui, pane: Frame, icons: HudIconsApi): (Frame, TextLabel, TextButton, TextButton)
	local v = ui.values
	local head = Instance.new("Frame")
	head.BackgroundTransparency = CLEAR
	head.Size = UDim2.new(1, 0, 0, v.ChipHeight)
	head.LayoutOrder = ui.nextOrder()
	head.Parent = pane
	local title = PanelControls.title(ui, head, "", v.PaneTitleTextSize)
	title.AnchorPoint = Vector2.new(HALF, 0)
	title.Position = UDim2.fromScale(HALF, 0)
	local back = ui.hudChips.chip(head, { text = v.Title, kind = ui.names.ChipKind.Chip })
	local close = PanelControls.close(ui, head, icons)
	return head, title, back.root, close.root
end

-- a column at its place, its view and canvas by StaffLayout.scroll and its fade shown while it scrolls; hidden when not
-- shown. Its view, nil when hidden.
local function place(
	col: Column,
	at: StaffLayout.Column?,
	contentH: number,
	v: PanelUi.PanelValues
): StaffLayout.Scroll?
	col.scroll.Visible = at ~= nil
	if at == nil then
		col.fade.Visible = false
		return nil
	end
	local r = at.rect
	local view = StaffLayout.scroll(r.h, contentH, v.ColumnPadding, v.FadeHeight)
	col.scroll.Position = UDim2.fromOffset(r.x, r.y)
	col.scroll.Size = UDim2.fromOffset(r.w, view.viewH)
	col.padding.PaddingBottom = UDim.new(0, view.padBottom)
	col.scroll.CanvasSize = UDim2.fromOffset(0, view.canvasH)
	col.content.Size = UDim2.new(1, 0, 0, contentH)
	col.fade.Position = UDim2.fromOffset(r.x, r.y + view.viewH - v.FadeHeight)
	col.fade.Size = UDim2.fromOffset(r.w, v.FadeHeight)
	col.fade.Visible = view.scrolls
	return view
end

-- phone mode: the gui's ForcePhone attribute while it is a boolean, else StaffLayout.phone on the device's input
local function phoneMode(
	gui: ScreenGui,
	touchFirst: boolean,
	viewport: StaffLayout.Screen,
	at: StaffLayout.Disc,
	v: PanelUi.PanelValues,
	ringWidth: number
): boolean
	local forced = gui:GetAttribute(N.PanelAttr.ForcePhone)
	if type(forced) == "boolean" then
		return forced
	end
	return StaffLayout.phone(touchFirst, viewport, at, v, ringWidth)
end

function PanelFrame.new(ui: PanelUi.Ui, player: Player, edge: Edge): Shell
	local v, k = ui.values, ui.look
	local gui = Instance.new("ScreenGui")
	gui.Name = N.Inst.SkyPanel
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = v.DisplayOrder
	gui.Parent = player:WaitForChild(O.PlayerGui)
	ui.scope:add(gui)
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	edge.viewport.confine(gui)

	local edgeSlot = edge.slot
	local staffDisc = disc(ui, gui, edge)
	local toggle = staffDisc.root
	local panel = panelOf(ui, gui)
	local rail, paneCol = columnOf(ui, panel), columnOf(ui, panel)
	local paneList = Instance.new("UIListLayout")
	paneList.Padding = UDim.new(0, v.SectionGap)
	paneList.SortOrder = Enum.SortOrder.LayoutOrder
	paneList.Parent = paneCol.content
	local _, title, back, close = headerOf(ui, paneCol.content, edge.icons)
	local divider = ui.hudLines.rule(panel, { vertical = true })
	-- the phone's title stands between the back chip and the close button, each side kept as wide as the wider
	local side = math.max(ui.width(v.Title) + 2 * v.ChipPaddingX, v.ChipHeight) + v.RowGap
	local isOpen, railH = false, 0
	local railView: StaffLayout.Scroll? = nil -- the rail's view as last placed; nil while hidden
	local spacing = {
		ScreenMargin = v.ScreenMargin,
		ButtonSize = v.ButtonSize,
		ButtonGap = v.ButtonGap,
		RowGap = v.RowGap,
		TargetSpacing = v.TargetSpacing,
	}

	-- The UIScale by the viewport's height; the disc where EdgeSlot puts it; the panel by StaffLayout.frame from the
	-- shown columns' content heights. All in the GUI's own units (screen pixels over the scale).
	local function rescale()
		local screenOf = edge.viewport
		uiScale.Scale = ui.scale(screenOf.height(v.ReferenceHeight))
		local s = uiScale.Scale
		local px = screenOf.area(gui)
		local screen: StaffLayout.Screen = { w = px.X / s, h = px.Y / s }
		-- on a phone the open panel takes the rail's room: its cover leaves the STAFF disc alone in the edge column
		-- (EdgeSlot.standing; the house rule of every open edge panel), so no other column runs under the panel
		local shown = edgeSlot.standing(
			k.EdgeButtons,
			v.EdgeName,
			edgeSlot.shown(player, k.EdgePresence),
			player:GetAttribute(k.EdgeCoverAttribute)
		)
		local jump = edge.box.read(player, k.EdgeJumpAttribute, gui.AbsolutePosition)
		local jumpTop = if jump ~= nil then jump.y else nil
		local placed =
			edgeSlot.place(k.EdgeButtons, v.EdgeName, shown, px.Y, s, spacing, jumpTop, screenOf.safeRight(gui))
		if placed == nil then
			return -- the disc isn't present (staff revoked): the GUI is off and has nothing to place
		end
		local slot = edgeSlot.inUnits(placed, s) -- the GUI's own units, under the UIScale
		toggle.Size = UDim2.fromOffset(slot.size, slot.size)
		toggle.Position = UDim2.fromScale(edgeSlot.relative(placed, px.X, px.Y))
		toggle.Visible = edgeSlot.shows(v.EdgeName, player:GetAttribute(k.EdgeCoverAttribute))
		local at = { inset = slot.inset, rise = slot.rise, size = slot.size, right = true }
		local touchFirst = screenOf.touch(UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
		local phone = phoneMode(gui, touchFirst, { w = px.X, h = px.Y }, at, v, k.RingWidth)
		ui.setPhone(phone)
		edgeSlot.cover(player, k.EdgeCoverAttribute, v.EdgeName, phone and panel.Visible)
		local paneH = paneList.AbsoluteContentSize.Y / s
		local contentH = if phone
			then (if isOpen then paneH else railH)
			elseif isOpen then math.max(railH, paneH)
			else railH
		local f = StaffLayout.frame(screen, at, v, isOpen, phone, contentH)
		panel.Position = UDim2.fromOffset(f.panel.x, f.panel.y)
		panel.Size = UDim2.fromOffset(f.panel.w, f.panel.h)
		railView = place(rail, f.rail, railH, v)
		place(paneCol, f.pane, paneH, v)
		back.Visible, close.Visible = f.back, f.back
		title.TextXAlignment = if f.back then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		title.Size = if f.back then UDim2.new(1, -2 * side, 1, 0) else UDim2.fromScale(1, 1)
		local railAt, paneAt = f.rail, f.pane
		divider.Visible = railAt ~= nil and paneAt ~= nil
		if railAt ~= nil and paneAt ~= nil then
			divider.Position = UDim2.fromOffset(if f.paneLeft then railAt.rect.x else paneAt.rect.x, 0)
			divider.Size = UDim2.fromOffset(divider.Size.X.Offset, f.panel.h)
		end
	end
	ui.scope:add(function()
		edgeSlot.cover(player, k.EdgeCoverAttribute, v.EdgeName, false) -- the rail back, should the panel go while open
	end)
	ui.scope:add(paneList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale))
	ui.scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
	ui.scope:add(gui:GetAttributeChangedSignal(N.PanelAttr.ForcePhone):Connect(rescale))
	for _, c in edgeSlot.watch(player, k.EdgePresence, rescale, k.EdgeJumpAttribute, k.EdgeCoverAttribute) do
		ui.scope:add(c)
	end
	for _, c in edge.viewport.watch(rescale) do
		ui.scope:add(c)
	end

	return {
		gui = gui,
		panel = panel,
		toggle = toggle,
		rail = rail.content,
		pane = paneCol.content,
		title = title,
		back = back,
		close = close,
		open = function(open: boolean)
			isOpen = open
			rescale()
		end,
		railHeight = function(h: number)
			railH = h
			rescale()
		end,
		revealRail = function(band: StaffLayout.Band)
			local view = railView
			if view == nil then
				return -- the rail is hidden (a phone's open pane): its scroll stays, shown again as it was
			end
			local y = StaffLayout.reveal(view, rail.scroll.CanvasPosition.Y, band, v.ColumnPadding, k.RingWidth)
			rail.scroll.CanvasPosition = Vector2.new(0, y)
		end,
		rescale = rescale,
		refreshDisc = function()
			edge.disc.lit(staffDisc, panel.Visible)
		end,
	}
end

return table.freeze(PanelFrame)
