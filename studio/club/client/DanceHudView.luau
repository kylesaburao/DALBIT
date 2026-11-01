--!strict
-- The DANCE HUD's GUI (DanceHud), built in code (ResetOnSpawn false) and scaled with the viewport's height, to the HUD
-- spec's dance panel (docs/ui-spec/moonlight-hud/docs/panels/05-dance.md, brief 36 answers 8, 12 and 16).
-- The disc: an eclipse, a dark disc with DANCE centred by a list and a ring (the corona) in the edge discs' Rest role
-- until the disc is active (DanceHudLook), at its EdgeSlot place on the right edge, clear of the thumbstick (bottom
-- left) and the jump button (bottom right).
-- The panel: a CanvasGroup PanelWidth wide (so it fades whole) holding the ink sheet (PanelColor at PanelTransparency,
-- its BorderThickness edge line at PanelEdgeTransparency, CornerRadius), inset by the edge line so it is not clipped;
-- left of the disc, centred on it as far as the screen's margins allow. PanelPadding inside the sheet, with the
-- ScrollGutter added on the right; SectionGap between its sections. The sheet holds the head, which stays: the tab
-- track (DanceHudControls.tabs); the controls row (RANDOM, a RowActionWidth chip, at the left; GLOWSTICKS and its switch
-- at the right); the THROW chip across the row, shown only in ECLIPSE with glowsticks on; the speed slider (its rail's
-- labels at each SpeedTickStep); in ECLIPSE the shake slider (labels at each ShakeTickStep); then the rule. Under it the
-- body scrolls when the sheet has no room for it: one grid per tab, only the open tab's shown, with its thin scrollbar
-- (ScrollBarWidth at ScrollBarTransparency) SectionGap right of the grid, in the panel's right padding.
-- A grid is MoveColumns equal columns RowGap apart (DanceHudLayout.columnWidth), its chips ChipHeight tall and placed by
-- placeChips: the single chips first, then each shop dance the player may not use on a row of its own after them,
-- spanning it (DanceHudRules.spans, DanceHudLayout.flow), its name, then its lock and price (ProfileState.price) on one
-- row, ChipPaddingX between the name and the lock, RowGap between the lock and the price.
--
--   DanceHudView.build(c, spec) -> View   spec: { player, tabs, slices, shakeValue, onShake(value), speedValue,
--                                          onSpeed(value), readSpeed(value?), onTab(index), onSticks(on) }
--   DanceHudView.placeChips(view, c, playable)   every grid's chips placed by playable(slice) (spanning or not), each
--                                          grid as tall as its rows
--   DanceHudView.rescale(view, c, player) the UIScale by the viewport's height (Kit.ClubLife.Client's ReferenceHeight,
--                                          MinScale and MaxScale); the disc where EdgeSlot puts it on this screen (in
--                                          the GUI's own units, among the discs present by Kit.Display.EdgePresence);
--                                          the sheet as tall as the head and as much of the body as fits
--                                          (DanceHudLayout.bodyHeight); the panel left of the disc, its rise kept
--                                          ScreenMargin inside the screen (DanceHudLayout.panelRise)
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudView. Mirror of studio/club/client/DanceHudView.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudLayout = require("./DanceHudLayout")
local DanceHudRules = require("./DanceHudRules")
local DanceHudWidgets = require("./DanceHudWidgets")
local DanceHudControls = require("./DanceHudControls")
local DanceHudSlider = require("./DanceHudSlider")
local playerFolder = ReplicatedStorage.DalbitPlayer
local HudText = require(playerFolder.HudText)
local EdgeSlot = require(playerFolder.EdgeSlot)
local ProfileState = require(playerFolder.ProfileState)

local DanceHudView = {}

type Slice = DanceHudRules.Slice
type Config = DanceHudConfig.Config
type Widgets = DanceHudWidgets.Widgets

-- a chip: its button and ring, and a shop dance's own labels (its name and price) and its lock and price row
export type Chip = { button: TextButton, stroke: UIStroke, texts: { TextLabel }?, price: Frame? }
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
}
export type View = {
	gui: ScreenGui,
	uiScale: UIScale,
	toggle: TextButton,
	rim: UIStroke,
	toggleWord: TextLabel,
	panel: CanvasGroup,
	glass: Frame,
	head: Frame,
	body: ScrollingFrame,
	bodyList: UIListLayout,
	tabs: { DanceHudRules.Tab },
	tabTrack: DanceHudControls.Tabs,
	tabGrids: { Frame },
	colW: number,
	random: Chip,
	sticks: DanceHudControls.Switch,
	throw: Chip,
	throwBox: Frame,
	moveChips: { [Slice]: Chip },
	shake: DanceHudSlider.Slider,
	speed: DanceHudSlider.Slider,
	connections: { RBXScriptConnection },
	placeWarned: boolean, -- whether rescale has warned that the disc has no place
}

-- the disc: a dark round button, its word centred by a list, its ring in the edge discs' Rest role
local function disc(w: Widgets, c: Config, gui: ScreenGui): (TextButton, UIStroke, TextLabel)
	local toggle = HudText.new(N.Class.TextButton) :: TextButton
	toggle.Size = UDim2.fromOffset(c.buttonSize, c.buttonSize)
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.BackgroundColor3 = c.panelColor
	toggle.BackgroundTransparency = c.panelAlpha
	toggle.BorderSizePixel = 0
	w.corner(toggle, DanceHudWidgets.ROUND)
	local rim = HudText.ring(toggle, N.Ring.Rest) :: UIStroke
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = toggle
	local word = w.label(toggle, N.Word.Dance, UDim2.new(), N.Role.Secondary)
	word.AutomaticSize = Enum.AutomaticSize.XY
	toggle.Parent = gui
	return toggle, rim, word
end

-- the panel, its ink sheet, the head and the body
local function sheet(w: Widgets, c: Config): (CanvasGroup, Frame, Frame, ScrollingFrame, UIListLayout)
	local panel = Instance.new("CanvasGroup")
	panel.Size = UDim2.fromOffset(c.panelW, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	w.padding(panel, c.border, c.border, c.border)

	local glass = Instance.new("Frame")
	glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the head's and the body's
	glass.BackgroundColor3 = c.panelColor
	glass.BackgroundTransparency = c.panelAlpha
	glass.BorderSizePixel = 0
	w.corner(glass, UDim.new(0, c.cornerRadius))
	w.hairline(glass).Transparency = c.edgeAlpha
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
	body.Parent = glass
	return panel, glass, head, body, bodyList
end

-- the controls row: RANDOM at the left; GLOWSTICKS and its switch at the right, SectionGap apart
local function controls(
	w: Widgets,
	c: Config,
	head: Frame,
	spec: Spec
): (DanceHudControls.Chip, DanceHudControls.Switch)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, c.chipH)
	row.LayoutOrder = w.nextOrder()
	local random = DanceHudControls.chip(w, c, row, N.Word.Random, UDim.new(0, c.rowActionW))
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
	local sticks = DanceHudControls.switch(w, c, right, { on = false, accent = c.accent, onChange = spec.onSticks })
	sticks.root.LayoutOrder = 2
	right.Parent = row
	row.Parent = head
	return random, sticks
end

-- a text of a shop dance's chip, at ChipTextSize in the Secondary role until the look sets it
local function chipText(parent: Instance, text: string, order: number): TextLabel
	local t = HudText.new(N.Class.TextLabel, parent, { text = text, size = N.Size.Chip, role = N.Role.Secondary })
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.LayoutOrder = order
	return t
end

-- a row of `parent`'s children in order, `gap` apart, centred both ways
local function centredRow(parent: Instance, gap: number)
	local lines = Instance.new("UIListLayout")
	lines.FillDirection = Enum.FillDirection.Horizontal
	lines.Padding = UDim.new(0, gap)
	lines.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lines.VerticalAlignment = Enum.VerticalAlignment.Center
	lines.SortOrder = Enum.SortOrder.LayoutOrder
	lines.Parent = parent
end

-- a shop dance's chip: its name, then its lock and price, on one row centred together
local function shopChip(w: Widgets, c: Config, grid: Frame, slice: Slice): Chip
	local b, s = w.pill(grid, "", UDim2.new())
	centredRow(b, c.chipPadX)
	local name = chipText(b, slice.name, 1)
	local priceRow = Instance.new("Frame")
	priceRow.BackgroundTransparency = 1
	priceRow.AutomaticSize = Enum.AutomaticSize.XY
	priceRow.LayoutOrder = 2
	centredRow(priceRow, c.rowGap)
	DanceHudControls.lock(c, priceRow).LayoutOrder = 1
	local amount = slice.price
	if amount == nil then
		warn("DanceHudView: the shop dance " .. slice.name .. " has no price; its chip shows none")
	end
	local price = chipText(priceRow, if amount ~= nil then ProfileState.price(amount) else "", 2)
	priceRow.Parent = b
	return { button = b, stroke = s, texts = { name, price }, price = priceRow }
end

-- the body's grids: one per tab, only the first shown; their chips placed by placeChips
local function grids(
	c: Config,
	w: Widgets,
	body: ScrollingFrame,
	tabs: { DanceHudRules.Tab }
): ({ Frame }, { [Slice]: Chip })
	local tabGrids, chips = {}, {}
	for i, tab in tabs do
		local g = Instance.new("Frame")
		g.BackgroundTransparency = 1
		g.Size = UDim2.fromScale(1, 0)
		g.LayoutOrder = i
		g.Visible = i == 1
		g.Parent = body
		tabGrids[i] = g
		for _, slice in tab.slices do
			if slice.item ~= nil then
				chips[slice] = shopChip(w, c, g, slice)
			else
				local b, s = w.pill(g, slice.name, UDim2.new())
				chips[slice] = { button = b, stroke = s }
			end
		end
	end
	return tabGrids, chips
end

-- a slider's rail labels: min to max in steps, each in multiples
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
	local speed = DanceHudSlider.new(w, c, {
		parent = head,
		name = N.Word.Speed,
		min = c.speed.min,
		max = c.speed.max,
		value = spec.speedValue,
		onChange = spec.onSpeed,
		read = spec.readSpeed,
		ticks = ticksOf(c, c.speed.min, c.speed.max, c.speedTickStep),
	})
	local shake = DanceHudSlider.new(w, c, {
		parent = head,
		name = N.Word.Shake,
		min = c.shake.min,
		max = c.shake.max,
		step = c.shake.step,
		value = spec.shakeValue,
		onChange = spec.onShake,
		ticks = ticksOf(c, c.shake.min, c.shake.max, c.shakeTickStep),
	})
	shake.root.Visible = false
	return speed, shake
end

-- every connection the view's parts hold, for the HUD to end with its GUI
local function gather(lists: { { RBXScriptConnection } }): { RBXScriptConnection }
	local out = {}
	for _, list in lists do
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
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
	local toggle, rim, word = disc(w, c, gui)
	local panel, glass, head, body, bodyList = sheet(w, c)
	panel.Parent = gui

	local labels = {}
	for i, tab in spec.tabs do
		labels[i] = tab.group.name
	end
	local tabTrack = DanceHudControls.tabs(w, c, head, contentW, {
		labels = labels,
		selected = 1,
		accent = c.accent,
		onSelect = function(index: number)
			spec.onTab(index)
		end,
	})
	local random, sticks = controls(w, c, head, spec)
	local throw = DanceHudControls.chip(w, c, head, N.Word.Throw, UDim.new(1, 0))
	throw.root.Visible = false
	local speed, shake = sliders(w, c, head, spec)
	DanceHudControls.rule(w, c, head)
	local tabGrids, moveChips = grids(c, w, body, spec.tabs)
	gui.Parent = playerGui

	return {
		gui = gui,
		uiScale = uiScale,
		toggle = toggle,
		rim = rim,
		toggleWord = word,
		panel = panel,
		glass = glass,
		head = head,
		body = body,
		bodyList = bodyList,
		tabs = spec.tabs,
		tabTrack = tabTrack,
		tabGrids = tabGrids,
		colW = DanceHudLayout.columnWidth(contentW, c.columns, c.rowGap),
		random = { button = random.button, stroke = random.stroke },
		sticks = sticks,
		throw = { button = throw.button, stroke = throw.stroke },
		throwBox = throw.root,
		moveChips = moveChips,
		shake = shake,
		speed = speed,
		connections = gather({ tabTrack.connections, sticks.connections, speed.connections, shake.connections }),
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
			local button = view.moveChips[slice].button
			button.Position = UDim2.fromOffset(x, y)
			button.Size = UDim2.fromOffset(width, height)
		end
		view.tabGrids[i].Size = UDim2.new(1, 0, 0, DanceHudLayout.gridHeight(rows, c.chipH, c.rowGap))
	end
end

function DanceHudView.rescale(view: View, c: Config, player: Player)
	local camera = workspace.CurrentCamera
	local referenceH = c.live(N.Config.ReferenceHeight)
	local viewH = if camera ~= nil then camera.ViewportSize.Y else referenceH
	view.uiScale.Scale = DanceHudLayout.scale(viewH, referenceH, c.live(N.Config.MinScale), c.live(N.Config.MaxScale))
	local s = view.uiScale.Scale -- as the UIScale holds it
	local screenH = view.gui.AbsoluteSize.Y / s
	local spacing = { ScreenMargin = c.margin, ButtonSize = c.buttonSize, ButtonGap = c.buttonGap, RowGap = c.rowGap }
	local shown = EdgeSlot.shown(player, c.edgePresence)
	local slot = EdgeSlot.place(c.edgeButtons, c.disc, shown, screenH, 1, spacing) -- the GUI's own units: scale 1
	if slot == nil then
		if not view.placeWarned then
			view.placeWarned = true
			warn("DanceHudView.rescale: the disc " .. c.disc .. " has no place among the edge discs; the HUD stays put")
		end
		return
	end
	view.toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	local headH = view.head.AbsoluteSize.Y / s
	local contentH = view.bodyList.AbsoluteContentSize.Y / s
	local pads = c.sectionGap + c.panelPad -- the body's padding above and below its grid
	local bodyH = DanceHudLayout.bodyHeight(screenH, c.margin, c.border, headH, contentH, pads)
	view.body.Size = UDim2.new(view.body.Size.X, UDim.new(0, bodyH))
	view.glass.Size = UDim2.new(1, 0, 0, headH + bodyH)
	local panelH = view.panel.AbsoluteSize.Y / s
	local rise = DanceHudLayout.panelRise(screenH, c.margin, panelH, slot.rise)
	view.panel.Position = UDim2.new(1, -(slot.inset + slot.size + c.buttonGap), 0.5, -rise)
end

return table.freeze(DanceHudView)
