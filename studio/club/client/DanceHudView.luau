--!strict
-- The DANCE HUD's GUI (DanceHud), built in code (ResetOnSpawn false) and scaled with the viewport's height, to the HUD
-- spec's dance panel (docs/ui-spec/moonlight-hud/docs/panels/05-dance.md, brief 36 answers 8, 12 and 16). Every
-- control is a shared HUD component (ReplicatedStorage.DalbitPlayer, docs/detail-notes/36/hud-components.md) with the
-- accent UvViolet (the AccentColor) wherever it takes one; this module builds the ink sheet around them and places them.
-- The disc: EdgeDisc (its note icon, EdgeIcons.Dance; the hover label DANCE; the violet ring while lit), at its EdgeSlot
-- place on the right edge, clear of the thumbstick (bottom left) and on touch over the jump button (bottom right). It sits under the
-- GUI's UIScale, so its root stays ButtonSize, and its place (EdgeSlot.place in screen px at the HUD scale, as every
-- disc's) is taken into the GUI's own units (EdgeSlot.inUnits).
-- The panel: a plain transparent Frame (no CanvasGroup, so its controls take the pointer at once) PanelWidth wide,
-- shown at once, holding the ink sheet (PanelColor at PanelTransparency, its BorderThickness edge line at
-- PanelEdgeTransparency, CornerRadius), inset by the edge line;
-- left of the disc, centred on it as far as the screen's margins allow. PanelPadding inside the sheet, with the
-- ScrollGutter added on the right; SectionGap between its sections. The sheet holds the head, which stays: the tab
-- track (HudTracks.tabs); the controls row (RANDOM, a HudChips RowAction, at the left; GLOWSTICKS and its
-- HudInputs.switch at the right); the THROW chip across the row (a HudChips Footer), shown only in ECLIPSE with
-- glowsticks on; the speed slider (its readout a multiple, its rail's labels at each SpeedTickStep); in ECLIPSE the
-- shake slider (its readout a percent of the tuned shake, no rail labels), both DanceHudSlider's; then the rule
-- (HudLines.rule): these form the dock under the tab track. The dock stays in the head while the list keeps
-- MinListRows rows under it (DanceHudLayout.fit); on a short screen it moves under the grids in the list's scroll, so
-- the moves open first and the controls are a scroll away. Under the head the body scrolls when the sheet has no room for it: one grid per tab, only the open tab's
-- shown, with its thin scrollbar (ScrollBarWidth at ScrollBarTransparency) SectionGap right of the grid, in the panel's
-- right padding.
-- A grid is MoveColumns equal columns RowGap apart (DanceHudLayout.columnWidth), each dance a HudChips Footer chip on the
-- ink (ink = true) in a cell frame placed by placeChips (DanceHudLayout.cellBox: inset by the chip's outward ring): the
-- single chips first, then each shop dance the player may not use on a row of its own after them, spanning it
-- (DanceHudRules.spans, DanceHudLayout.flow). A shop dance's chip shows its name, then its lock (HudIcons lock at
-- IconSize S) and price (ProfileState.price, a MOON amount drawn by Amount) on one row in the Disabled role,
-- ChipPaddingX between the name and the lock, RowGap between the lock and the price; the lock and price show only
-- while the player may not use it. A shop dance's chip is pressable (HudChips): Unavailable in look, it still takes
-- a tap, which opens the MOON panel's SHOP at it (spec.onChoose: DanceHudDance.choose, ProfileState.openShop).
--
--   DanceHudView.build(c, spec) -> View   spec: { player, tabs, slices, shakeValue, onShake(value), speedValue,
--                                          onSpeed(value), readSpeed(value?), onTab(index), onSticks(on), onRandom(),
--                                          onThrow(), onChoose(slice), onDisc() }
--   DanceHudView.placeChips(view, c, playable)   every grid's chips placed by playable(slice) (spanning or not), each
--                                          grid as tall as its rows
--   DanceHudView.rescale(view, c, player) the UIScale by the viewport's height (Kit.ClubLife.Client's ReferenceHeight,
--                                          MinScale and MaxScale); the disc where EdgeSlot puts it on this screen (in
--                                          the GUI's own units, among the discs present by Kit.Display.EdgePresence,
--                                          on touch over the jump button's box, Kit.Display.EdgeJumpAttribute);
--                                          the sheet as tall as the head and as much of the body as fits
--                                          (DanceHudLayout.fit: bodyHeight, and where the dock stands); the panel left of the disc rail (clear of its
--                                          columns by ButtonGap, DanceHudLayout.panelInset), its rise kept
--                                          ScreenMargin inside the screen (DanceHudLayout.panelRise); the panel at its
--                                          own UIScale (DanceHudLayout.panelScale), laid out at max(PanelMinScale, the
--                                          HUD scale) so its text stays at LabelTextSize or more on a phone
-- The screen is HudViewport's (Studio's phone override). The components hold their connections on their own instances,
-- so they end with the GUI.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudView. Mirror of studio/club/client/DanceHudView.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudLayout = require("./DanceHudLayout")
local DanceHudRules = require("./DanceHudRules")
local DanceHudWidgets = require("./DanceHudWidgets")
local DanceHudSlider = require("./DanceHudSlider")
local playerFolder = ReplicatedStorage.DalbitPlayer
local Amount = require(playerFolder.Amount)
local HudText = require(playerFolder.HudText)
local HudViewport = require(playerFolder.HudViewport)
local EdgeSlot = require(playerFolder.EdgeSlot)
local EdgeBox = require(playerFolder.EdgeBox)
local ProfileState = require(playerFolder.ProfileState)
local HudNames = require(playerFolder.HudNames)
local HudChips = require(playerFolder.HudChips)
local HudTracks = require(playerFolder.HudTracks)
local HudInputs = require(playerFolder.HudInputs)
local HudLines = require(playerFolder.HudLines)
local HudIcons = require(playerFolder.HudIcons)
local EdgeDisc = require(playerFolder.EdgeDisc)
local EdgeIcons = require(playerFolder.EdgeIcons)

local DanceHudView = {}

type Slice = DanceHudRules.Slice
type Config = DanceHudConfig.Config
type Widgets = DanceHudWidgets.Widgets

-- a dance's chip: its cell (placed by placeChips), the shared chip in it, and a shop dance's lock and price row
export type Chip = { cell: Frame, chip: HudChips.Chip, price: Frame? }
export type Spec = {
	player: Player,
	tabs: { DanceHudRules.Tab },
	slices: { Slice },
	shakeValue: number,
	onShake: (number) -> (),
	speedValue: number?,
	onSpeed: (number) -> (),
	readSpeed: DanceHudSlider.Read,
	onTab: (index: number) -> (),
	onSticks: (on: boolean) -> (),
	onRandom: () -> (),
	onThrow: () -> (),
	onChoose: (slice: Slice) -> (),
	onDisc: () -> (),
}
export type View = {
	gui: ScreenGui,
	uiScale: UIScale,
	panelScale: UIScale, -- the panel's own, on top of the GUI's: it lays out at max(PanelMinScale, the HUD scale)
	disc: EdgeDisc.Disc,
	panel: Frame,
	glass: Frame,
	head: Frame,
	body: ScrollingFrame,
	dock: Frame, -- the controls, THROW, sliders and rule: in the head, or under the grids in the body's list when short
	docked: boolean, -- whether the dock is in the head
	bodyList: UIListLayout,
	tabs: { DanceHudRules.Tab },
	tabTrack: HudTracks.Tabs,
	tabGrids: { Frame },
	colW: number,
	random: HudChips.Chip,
	sticks: HudInputs.Switch,
	throw: HudChips.Chip,
	moveChips: { [Slice]: Chip },
	shake: DanceHudSlider.Slider,
	speed: DanceHudSlider.Slider,
	placeWarned: boolean, -- whether rescale has warned that the disc has no place
}

-- the panel, its ink sheet, the head and the body
local function sheet(w: Widgets, c: Config): (Frame, UIScale, Frame, Frame, ScrollingFrame, UIListLayout)
	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromOffset(c.panelW, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	w.padding(panel, c.border, c.border, c.border)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel

	local glass = Instance.new("Frame")
	glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the head's and the body's
	glass.BackgroundColor3 = c.panelColor
	glass.BackgroundTransparency = c.panelAlpha
	glass.BorderSizePixel = 0
	w.corner(glass, UDim.new(0, c.cornerRadius))
	w.hairline(glass, c.edgeAlpha)
	w.stack(glass)
	glass.Parent = panel

	local padRight = c.panelPad + c.gutter
	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.fromScale(1, 0)
	head.AutomaticSize = Enum.AutomaticSize.Y
	head.LayoutOrder = 1
	w.padding(head, c.panelPad, c.panelPad, 0, padRight)
	w.stack(head).Padding = UDim.new(0, c.sectionGap)
	head.Parent = glass

	local inset = DanceHudLayout.scrollBarInset(padRight, c.sectionGap, c.barThick)
	local body = Instance.new("ScrollingFrame")
	body.Size = UDim2.new(1, -inset, 0, 0) -- its height is set by rescale
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = c.barThick
	body.ScrollBarImageColor3 = c.ledColor
	body.ScrollBarImageTransparency = c.barAlpha
	body.LayoutOrder = 2
	w.padding(body, c.sectionGap, c.panelPad, c.panelPad, c.sectionGap + c.barThick)
	local bodyList = w.stack(body)
	bodyList.Padding = UDim.new(0, c.sectionGap) -- between the grid and the dock when the dock scrolls with it
	body.Parent = glass
	return panel, panelScale, glass, head, body, bodyList
end

-- the controls row: RANDOM at the left; GLOWSTICKS and its switch at the right, SectionGap apart
local function controls(w: Widgets, c: Config, head: Frame, spec: Spec): (HudChips.Chip, HudInputs.Switch)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, c.chipH)
	row.LayoutOrder = w.nextOrder()
	local random = HudChips.chip(row, {
		text = N.Word.Random,
		kind = HudNames.ChipKind.RowAction,
		ink = true,
		accent = c.accent,
		onActivated = spec.onRandom,
	})
	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.AnchorPoint = Vector2.new(1, 0.5)
	right.Position = UDim2.fromScale(1, 0.5)
	right.Size = UDim2.fromScale(0, 1)
	right.AutomaticSize = Enum.AutomaticSize.X
	local list = w.stack(right)
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, c.sectionGap)
	local label = w.label(right, N.Word.Glowsticks, UDim2.fromOffset(0, c.labelH), N.Role.Primary)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.LayoutOrder = 1
	local sticks = HudInputs.switch(right, { on = false, accent = c.accent, onChange = spec.onSticks })
	sticks.root.LayoutOrder = 2
	right.Parent = row
	row.Parent = head
	return random, sticks
end

-- a shop dance's lock and price, after its name in its chip's row: the Disabled role (shown only while unavailable)
local function priceRow(c: Config, chip: HudChips.Chip, amount: number?, name: string): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.LayoutOrder = chip.label.LayoutOrder + 1
	local lines = Instance.new("UIListLayout")
	lines.FillDirection = Enum.FillDirection.Horizontal
	lines.Padding = UDim.new(0, c.rowGap)
	lines.VerticalAlignment = Enum.VerticalAlignment.Center
	lines.SortOrder = Enum.SortOrder.LayoutOrder
	lines.Parent = row
	-- the chip's row sets its items RowGap apart; the name stands ChipPaddingX from the lock
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, c.chipPadX - c.rowGap)
	pad.Parent = row
	local lock = HudIcons.new(row, HudIcons.Name.lock, { size = HudNames.IconSize.S, role = N.Role.Disabled })
	lock.LayoutOrder = 1
	if amount == nil then
		warn("DanceHudView: the shop dance " .. name .. " has no price; its chip shows none")
	end
	local text = if amount ~= nil then ProfileState.price(amount) else ""
	local price = HudText.new(N.Class.TextLabel, row, { size = N.Size.Chip, role = N.Role.Disabled })
	price.AutomaticSize = Enum.AutomaticSize.XY
	Amount.into(price, text, { size = HudNames.TextSizeName.Chip, role = HudNames.TextRole.Disabled })
	price.LayoutOrder = 2
	row.Parent = chip.root
	return row
end

-- a dance's cell and its chip: Footer-shaped on the ink, the accent for the playing dance, a tap to choose it (a shop
-- dance's chip takes the tap while Unavailable too, so it opens the MOON panel's SHOP at it: HudChips' pressable)
local function danceChip(c: Config, grid: Frame, slice: Slice, spec: Spec): Chip
	local cell = Instance.new("Frame")
	cell.BackgroundTransparency = 1
	cell.Parent = grid
	local chip = HudChips.chip(cell, {
		text = slice.name,
		kind = HudNames.ChipKind.Footer,
		ink = true,
		accent = c.accent,
		height = c.chipH - 2 * c.border, -- the cell's height inside the chip's outward ring (DanceHudLayout.cellBox)
		pressable = slice.item ~= nil,
		onActivated = function()
			spec.onChoose(slice)
		end,
	})
	local price = if slice.item ~= nil then priceRow(c, chip, slice.price, slice.name) else nil
	return { cell = cell, chip = chip, price = price }
end

-- the body's grids: one per tab, only the first shown; their chips placed by placeChips
local function grids(c: Config, body: ScrollingFrame, spec: Spec): ({ Frame }, { [Slice]: Chip })
	local tabGrids, chips = {}, {}
	for i, tab in spec.tabs do
		local g = Instance.new("Frame")
		g.BackgroundTransparency = 1
		g.Size = UDim2.fromScale(1, 0)
		g.LayoutOrder = i
		g.Visible = i == 1
		g.Parent = body
		tabGrids[i] = g
		for _, slice in tab.slices do
			chips[slice] = danceChip(c, g, slice, spec)
		end
	end
	return tabGrids, chips
end

-- the speed slider's rail labels: min to max in steps, each in multiples
local function ticksOf(c: Config, min: number, max: number, step: number): { DanceHudSlider.Tick }
	local out = {}
	for _, v in DanceHudLayout.ticks(min, max, step) do
		local text = DanceHudRules.timesText(v, c.decimals, N.Word.Times)
		table.insert(out, { text = text, at = DanceHudLayout.fractionOf(v, min, max) })
	end
	return out
end

-- the two sliders in the head: speed, then shake (hidden until DanceHud shows it in ECLIPSE)
local function sliders(w: Widgets, c: Config, head: Frame, spec: Spec): (DanceHudSlider.Slider, DanceHudSlider.Slider)
	local speed = DanceHudSlider.new({
		parent = head,
		order = w.nextOrder(),
		label = N.Word.Speed,
		min = c.speed.min,
		max = c.speed.max,
		value = spec.speedValue,
		readout = function(v: number): string
			return DanceHudRules.timesText(v, c.decimals, N.Word.Times)
		end,
		onChange = spec.onSpeed,
		read = spec.readSpeed,
		ticks = ticksOf(c, c.speed.min, c.speed.max, c.speedTickStep),
	})
	local shake = DanceHudSlider.new({
		parent = head,
		order = w.nextOrder(),
		label = N.Word.Shake,
		min = c.shake.min,
		max = c.shake.max,
		step = c.shake.step,
		value = spec.shakeValue,
		readout = function(v: number): string
			return DanceHudRules.percentText(v, N.Word.Percent)
		end,
		onChange = spec.onShake,
		-- the value as it is (the default until set), with no notches
		read = function(v: number?): (number, { number }?)
			return if v ~= nil then v else c.shake.default, nil
		end,
	})
	shake.root.Visible = false
	return speed, shake
end

-- the head: the tab track, the controls, THROW, the sliders and the rule, in that order
local function fillHead(w: Widgets, c: Config, head: Frame, spec: Spec)
	local labels = {}
	for i, tab in spec.tabs do
		labels[i] = tab.group.name
	end
	local tabTrack = HudTracks.tabs(head, {
		labels = labels,
		selected = 1,
		accent = c.accent,
		onSelect = function(index: number)
			spec.onTab(index)
		end,
	})
	tabTrack.root.LayoutOrder = w.nextOrder()
	local dock = Instance.new("Frame")
	dock.BackgroundTransparency = 1
	dock.Size = UDim2.fromScale(1, 0)
	dock.AutomaticSize = Enum.AutomaticSize.Y
	dock.LayoutOrder = w.nextOrder()
	w.stack(dock).Padding = UDim.new(0, c.sectionGap)
	dock.Parent = head
	local random, sticks = controls(w, c, dock, spec)
	local throw = HudChips.chip(dock, {
		text = N.Word.Throw,
		kind = HudNames.ChipKind.Footer,
		ink = true,
		accent = c.accent,
		onActivated = spec.onThrow,
	})
	throw.root.LayoutOrder = w.nextOrder()
	throw.root.Visible = false
	local speed, shake = sliders(w, c, dock, spec)
	HudLines.rule(dock).LayoutOrder = w.nextOrder()
	return tabTrack, dock, random, sticks, throw, speed, shake
end

function DanceHudView.build(c: Config, spec: Spec): View
	local playerGui = spec.player:WaitForChild(N.Inst.PlayerGui)
	local contentW = DanceHudLayout.contentWidth(c.panelW, c.border, c.panelPad, c.gutter)
	local w = DanceHudWidgets.new(c)

	local gui = Instance.new("ScreenGui")
	gui.Name = N.Inst.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = c.displayOrder
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local disc = EdgeDisc.new(gui, {
		name = c.disc,
		icon = EdgeIcons.Dance,
		label = N.Word.Dance,
		accent = c.accent,
		onActivated = spec.onDisc,
	})
	disc.root.AnchorPoint = Vector2.new(1, 0.5)
	local panel, panelScale, glass, head, body, bodyList = sheet(w, c)
	panel.Parent = gui

	local tabTrack, dock, random, sticks, throw, speed, shake = fillHead(w, c, head, spec)
	local tabGrids, moveChips = grids(c, body, spec)
	gui.Parent = playerGui
	HudViewport.confine(gui)

	return {
		gui = gui,
		uiScale = uiScale,
		disc = disc,
		panel = panel,
		panelScale = panelScale,
		glass = glass,
		head = head,
		body = body,
		dock = dock,
		docked = true,
		bodyList = bodyList,
		tabs = spec.tabs,
		tabTrack = tabTrack,
		tabGrids = tabGrids,
		colW = DanceHudLayout.columnWidth(contentW, c.columns, c.rowGap),
		random = random,
		sticks = sticks,
		throw = throw,
		moveChips = moveChips,
		shake = shake,
		speed = speed,
		placeWarned = false,
	}
end

function DanceHudView.placeChips(view: View, c: Config, playable: (Slice) -> boolean)
	for i, tab in view.tabs do
		local spans = {}
		for j, slice in tab.slices do
			spans[j] = DanceHudRules.spans(slice, playable(slice))
		end
		local places, rows = DanceHudLayout.flow(spans, c.columns)
		for j, slice in tab.slices do
			local x, y, width, height = DanceHudLayout.cellBox(places[j], view.colW, c.chipH, c.rowGap, c.border)
			local cell = view.moveChips[slice].cell
			cell.Position = UDim2.fromOffset(x, y)
			cell.Size = UDim2.fromOffset(width, height)
		end
		view.tabGrids[i].Size = UDim2.new(1, 0, 0, DanceHudLayout.gridHeight(rows, c.chipH, c.rowGap))
	end
end

function DanceHudView.rescale(view: View, c: Config, player: Player)
	local referenceH = c.live(N.Config.ReferenceHeight)
	local viewH = HudViewport.height(referenceH)
	view.uiScale.Scale = DanceHudLayout.scale(viewH, referenceH, c.live(N.Config.MinScale), c.live(N.Config.MaxScale))
	local s = view.uiScale.Scale -- as the UIScale holds it
	local area = HudViewport.area(view.gui)
	local screenPx = area.Y
	local spacing = {
		ScreenMargin = c.margin,
		ButtonSize = c.buttonSize,
		ButtonGap = c.buttonGap,
		RowGap = c.rowGap,
		TargetSpacing = c.targetSpacing,
	}
	-- on a phone the open panel takes the rail's room: its cover leaves its own disc standing alone in the edge column
	-- (EdgeSlot.cover, standing; the house rule, as the MOON panel's), so no other column runs under the panel
	local phone = EdgeSlot.phone(area.X, area.Y, c.phoneShortSide)
	EdgeSlot.cover(player, c.edgeCoverAttribute, c.disc, phone and player:GetAttribute(c.edgeOpenAttribute) == c.disc)
	local keep = player:GetAttribute(c.edgeCoverAttribute)
	local shown = EdgeSlot.standing(c.edgeButtons, c.disc, EdgeSlot.shown(player, c.edgePresence), keep)
	local jump = EdgeBox.read(player, c.edgeJumpAttribute, view.gui.AbsolutePosition)
	local jumpTop, safeRight = if jump ~= nil then jump.y else nil, HudViewport.safeRight(view.gui)
	local px = EdgeSlot.place(c.edgeButtons, c.disc, shown, screenPx, s, spacing, jumpTop, safeRight)
	local slot = if px ~= nil then EdgeSlot.inUnits(px, s) else nil -- the GUI's own units, under the UIScale
	if slot == nil then
		if not view.placeWarned then
			view.placeWarned = true
			warn("DanceHudView.rescale: the disc " .. c.disc .. " has no place among the edge discs; the HUD stays put")
		end
		return
	end
	view.disc.root.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	view.disc.root.Visible = EdgeSlot.shows(c.disc, keep)
	-- the panel's own units: its UIScale on top of the GUI's lays it out at max(PanelMinScale, s), so its text and
	-- targets draw at their reference size on a phone; its place stays in the GUI's units
	local k = DanceHudLayout.panelScale(s, c.panelMinScale)
	view.panelScale.Scale = k
	local panelPx = s * k
	local tabsH = c.panelPad + view.tabTrack.root.AbsoluteSize.Y / panelPx -- the head with only its tab track
	local dockH = view.dock.AbsoluteSize.Y / panelPx
	local gridsH = 0
	for _, grid in view.tabGrids do
		if grid.Visible then
			gridsH += grid.AbsoluteSize.Y / panelPx
		end
	end
	local pads = c.sectionGap + c.panelPad -- the body's padding above and below its grid
	local rows = c.minListRows
	local minBody = DanceHudLayout.gridHeight(rows, c.chipH, c.rowGap) + pads
	local docked, bodyH =
		DanceHudLayout.fit(screenPx / panelPx, c.margin, c.border, tabsH, dockH, c.sectionGap, gridsH, pads, minBody)
	if docked ~= view.docked then
		view.docked = docked
		view.dock.LayoutOrder = if docked then view.tabTrack.root.LayoutOrder + 1 else #view.tabs + 1
		view.dock.Parent = if docked then view.head else view.body
	end
	local headH = if docked then tabsH + c.sectionGap + dockH else tabsH
	view.body.Size = UDim2.new(view.body.Size.X, UDim.new(0, bodyH))
	view.glass.Size = UDim2.new(1, 0, 0, headH + bodyH)
	local panelH = view.panel.AbsoluteSize.Y / panelPx
	local rise = DanceHudLayout.panelRise(screenPx / panelPx, c.margin, panelH, slot.rise / k) * k
	-- clear of the whole rail: with the panel's disc in the first of several columns, the others stand beside it
	local _, discs = EdgeSlot.index(c.edgeButtons, c.disc, shown)
	local rail = EdgeSlot.extent(discs, screenPx, s, spacing, jumpTop, safeRight) / s
	view.panel.Position = UDim2.new(1, -DanceHudLayout.panelInset(slot.inset, slot.size, c.buttonGap, rail), 0.5, -rise)
end

return table.freeze(DanceHudView)
