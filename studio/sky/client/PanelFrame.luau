--!strict
-- The STAFF panel's frame (README section 15): its ScreenGui (SkyPanel, ResetOnSpawn false, the Panel's DisplayOrder)
-- with its UIScale, the disc that opens it, the black-glass panel with its heading (the Panel's Title) and the list
-- that scrolls the sections, and their placement.
-- The disc: the shared right-edge disc (ReplicatedStorage.DalbitPlayer.EdgeDisc, as every edge disc: the HUD spec's ID
-- badge icon, HudIcons badge; the Title its hover label), at its place among the right-edge discs
-- (Kit.Display.EdgeButtons, the Panel's EdgeName, from ReplicatedStorage.DalbitPlayer.EdgeSlot among the discs present
-- by Kit.Display.EdgePresence); it rests, and lights while the panel is open (EdgeDisc.lit). It sits under the GUI's
-- UIScale, so its root stays ButtonSize and EdgeSlot places it in the GUI's own units, as the dance disc.
-- The panel: a plain transparent Frame (no CanvasGroup, so its controls take the pointer at once) the Panel's Width
-- wide, holding the glass sheet (HudText's Panel plate, CornerRadius, PanelPadding, ScrollPadding more on the right)
-- inset by the hairline's thickness, left of the disc and centred on it as far as the screen's ScreenMargin allows;
-- the heading STAFF on its row (the row's right half kept as frame.version, where PanelVersion shows the build
-- version), HudLines' rule, then
-- the list: a ScrollingFrame as tall as its content, at most the Panel's MaxHeight of the screen and never past
-- ScreenMargin from the screen's top or bottom, its thin scroll bar (ScrollBarWidth) centred in the sheet's right
-- padding (PanelLayout.scroll) so the sections keep the content width whether it shows or not.
--   PanelFrame.new(ui, player, edge) -> Shell
--     ui: PanelUi's kit; player: the local player; edge: ReplicatedStorage.DalbitPlayer's EdgeSlot, EdgeDisc and
--     HudIcons (Edge).
--   frame.gui, frame.panel, frame.toggle   the ScreenGui, the panel's Frame and the disc's root (its press)
--   frame.list                     where the sections go (ui.section(frame.list))
--   frame.version                  the heading row's right half, empty until PanelVersion shows the build version
--   frame.rescale()                the UIScale by the viewport's height and the disc's, the list's and the panel's places
--   frame.refreshDisc()            the disc lit while the panel is open, at rest otherwise (EdgeDisc.lit)
-- The ScreenGui and its connections (the list's content size, the GUI's size, EdgeSlot.watch) are added to ui.scope.
-- Types: Shell, Edge, EdgeSlotApi, EdgeDiscApi, HudIconsApi.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelFrame. Mirror of studio/sky/client/PanelFrame.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local PanelLayout = require("./PanelLayout")

local O = N.Other

export type EdgeSlotApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeSlot))
export type EdgeDiscApi = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeDisc))
export type HudIconsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))
-- the shared edge modules the frame places and draws its disc with
export type Edge = { slot: EdgeSlotApi, disc: EdgeDiscApi, icons: HudIconsApi }
-- a disc's handle, as EdgeDisc.new makes it
type Disc = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeDisc).new(nil, { name = "", icon = "", label = "" }))

export type Shell = {
	gui: ScreenGui,
	panel: Frame,
	toggle: TextButton,
	list: ScrollingFrame,
	version: TextLabel,
	rescale: () -> (),
	refreshDisc: () -> (),
}

local PanelFrame = {}

-- The disc: the shared edge disc (the badge icon, the Title its hover label), set at its place by rescale.
local function disc(ui: PanelUi.Ui, gui: ScreenGui, edge: Edge): Disc
	local made =
		edge.disc.new(gui, { name = ui.values.EdgeName, icon = edge.icons.Name.badge, label = ui.values.Title })
	made.root.AnchorPoint = Vector2.new(1, 0.5)
	return made
end

-- The panel and its glass sheet: the Panel's Width, inset by the hairline's thickness, PanelPadding inside and
-- ScrollPadding more on the right, its children listed.
local function sheetOf(ui: PanelUi.Ui, gui: ScreenGui): (Frame, Frame)
	local v, k = ui.values, ui.look
	local stroke = k.RingWidth
	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromOffset(v.Width, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	panel.Parent = gui
	ui.pad(panel, stroke, stroke)
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 0)
	sheet.AutomaticSize = Enum.AutomaticSize.Y
	sheet.BorderSizePixel = 0
	ui.hud.plate(sheet, ui.hud.PlateRole.Panel)
	ui.corner(sheet, UDim.new(0, v.CornerRadius))
	sheet.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, v.PanelPadding)
	pad.PaddingRight = UDim.new(0, v.PanelPadding + v.ScrollPadding)
	pad.PaddingTop = UDim.new(0, v.PanelPadding)
	pad.PaddingBottom = UDim.new(0, v.PanelPadding)
	pad.Parent = sheet
	local sheetList = Instance.new("UIListLayout")
	sheetList.SortOrder = Enum.SortOrder.LayoutOrder
	sheetList.Parent = sheet
	return panel, sheet
end

-- The list in `sheet`. The frame clips what it holds, and a chip's hairline is drawn outside the chip, so the frame
-- reaches `clip` px past the content on every side (into the sheet's padding) and pads it back in: the hairline's
-- thickness, whole pixels, and one more for its antialiased edge. The sheet's list layout places `holder` (the
-- content's width), and the frame stands in it clip px to the left, PanelLayout.scroll's width and side paddings.
local function listOf(
	ui: PanelUi.Ui,
	sheet: Frame,
	clip: number,
	geo: PanelLayout.Scroll
): (ScrollingFrame, Frame, UIListLayout)
	local k = ui.look
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	list.ScrollBarThickness = geo.barW
	list.ScrollBarImageColor3 = k.Ring
	list.ScrollBarImageTransparency = k.RingTransparency
	list.Position = UDim2.fromOffset(-clip, 0)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = ui.nextOrder()
	holder.Parent = sheet
	list.Parent = holder
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, geo.left)
	pad.PaddingRight = UDim.new(0, geo.right)
	pad.PaddingTop = UDim.new(0, clip)
	pad.PaddingBottom = UDim.new(0, clip)
	pad.Parent = list
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list, holder, layout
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

	local edgeSlot = edge.slot
	local staffDisc = disc(ui, gui, edge)
	local toggle = staffDisc.root
	local panel, sheet = sheetOf(ui, gui)
	local version = ui.row(ui.section(sheet), v.Title)
	ui.rule(sheet)
	local barW, clip = v.ScrollBarWidth, math.ceil(k.RingWidth) + 1
	local geo = PanelLayout.scroll(ui.contentW, v.PanelPadding, v.ScrollPadding, barW, clip)
	local list, holder, layout = listOf(ui, sheet, clip, geo)

	-- The panel round the list: the hairline inset and PanelPadding top and bottom, the heading and its rule.
	local chrome = (k.RingWidth + v.PanelPadding) * 2 + v.LabelHeight + v.SectionGap
	local spacing =
		{ ScreenMargin = v.ScreenMargin, ButtonSize = v.ButtonSize, ButtonGap = v.ButtonGap, RowGap = v.RowGap }
	-- The UIScale by the viewport's height, and the list's height: its content's, at most MaxHeight of the screen less
	-- the chrome, and at most the screen less ScreenMargin over and under the panel. The disc stands where EdgeSlot
	-- puts it on this screen; the panel beside it, centred on it, moved to stay ScreenMargin inside the screen's top
	-- and bottom. All in the GUI's own units (screen pixels over the scale).
	local function rescale()
		local camera = workspace.CurrentCamera
		uiScale.Scale = ui.scale(if camera ~= nil then camera.ViewportSize.Y else nil)
		local screenH = gui.AbsoluteSize.Y / uiScale.Scale
		local shown = edgeSlot.shown(player, k.EdgePresence)
		local slot = edgeSlot.place(k.EdgeButtons, v.EdgeName, shown, screenH, 1, spacing)
		if slot == nil then
			return -- the disc isn't present (staff revoked): the GUI is off and has nothing to place
		end
		toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
		local panelMax = math.min(v.MaxHeight * screenH, screenH - 2 * v.ScreenMargin)
		local contentH = layout.AbsoluteContentSize.Y / uiScale.Scale + clip * 2
		local h = math.max(0, math.min(contentH, panelMax - chrome))
		holder.Size = UDim2.new(1, 0, 0, h)
		list.Size = UDim2.fromOffset(geo.listW, h)
		-- how far the panel's centre may stand off the middle
		local room = math.max(0, screenH / 2 - v.ScreenMargin - (h + chrome) / 2)
		local x = -(slot.inset + slot.size + v.ButtonGap)
		panel.Position = UDim2.new(1, x, 0.5, -math.clamp(slot.rise, -room, room))
	end
	ui.scope:add(layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale))
	ui.scope:add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale))
	for _, c in edgeSlot.watch(player, k.EdgePresence, rescale) do
		ui.scope:add(c)
	end

	local function refreshDisc()
		edge.disc.lit(staffDisc, panel.Visible)
	end
	return {
		gui = gui,
		panel = panel,
		toggle = toggle,
		list = list,
		version = version,
		rescale = rescale,
		refreshDisc = refreshDisc,
	}
end

return table.freeze(PanelFrame)
