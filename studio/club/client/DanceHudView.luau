--!strict
-- The DANCE HUD's GUI (DanceHud), built in code (ResetOnSpawn false) and scaled with the viewport's height.
-- The disc: an eclipse, a dark disc with DANCE centred by a list and a ring (the corona) in the edge discs' Rest role
-- until the disc is active (DanceHudLook), at its EdgeSlot place on the right edge, clear of the thumbstick (bottom
-- left) and the jump button (bottom right).
-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness so the
-- sheet's border stroke is not clipped; left of the disc, centred on it as far as the screen's margins allow. The glass
-- holds the head, which stays (the tabs, side by side across the content's width; the RANDOM and GLOWSTICKS toggles;
-- under them, RowGap down, the THROW pill across the content's width, shown only in ECLIPSE with glowsticks on;
-- the speed slider, last, then an LED rule), and the body, which scrolls when the glass has no room for it (one grid of
-- chips per tab, only the open tab's shown, then in ECLIPSE the camera-shake slider under a rule). PanelPadding inside
-- the panel, SectionGap between its sections, RowGap between chips and rows (DanceHudWidgets).
-- The chips are as wide as the longest name (or RANDOM, GLOWSTICKS, THROW) at ChipTextSize, or a shop dance's name,
-- RowGap and its price at LabelTextSize on one row (MoonRules.pricedWidth), plus ChipPaddingX each side, rounded up to
-- the Unit, over every tab, so the panel keeps its width from tab to tab, and wide enough that the tab row fits across
-- the content (DanceHudLayout.chipWidth); MoveColumns of them, RowGap apart. A shop dance's chip shows its name, then
-- RowGap and its smaller price on the same row (the price shown while dimmed), the two centred together by a list.
--
--   DanceHudView.build(c, spec) -> View   spec: { player, tabs, slices, shakeValue, onShake(value), speedValue,
--                                          onSpeed(value), readSpeed(value?) } (the sliders' DanceHudSlider specs)
--   DanceHudView.rescale(view, c, player) the UIScale by the viewport's height (Kit.ClubLife.Client's ReferenceHeight,
--                                          MinScale and MaxScale); the disc where EdgeSlot puts it on this screen (in
--                                          the GUI's own units, among the discs present by Kit.Display.EdgePresence);
--                                          the glass as tall as the head and as much of the body as fits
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
local DanceHudSlider = require("./DanceHudSlider")
local playerFolder = ReplicatedStorage.DalbitPlayer
local HudText = require(playerFolder.HudText)
local EdgeSlot = require(playerFolder.EdgeSlot)
local MoonRules = require(playerFolder.MoonRules)
local ProfileState = require(playerFolder.ProfileState)

local DanceHudView = {}

type Slice = DanceHudRules.Slice
type Config = DanceHudConfig.Config
type Widgets = DanceHudWidgets.Widgets

-- a chip: its button and ring, and a shop dance's own labels (its name and price)
export type Chip = { button: TextButton, stroke: UIStroke, texts: { TextLabel }?, price: TextLabel? }
export type Spec = {
	player: Player,
	tabs: { DanceHudRules.Tab },
	slices: { Slice },
	shakeValue: number,
	onShake: (number) -> (),
	speedValue: number?,
	onSpeed: (number) -> (),
	readSpeed: DanceHudSlider.Read,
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
	tabChips: { Chip },
	tabGrids: { Frame },
	random: Chip,
	sticks: Chip,
	throw: Chip,
	moveChips: { [Slice]: Chip },
	shakeBox: Frame,
	speed: DanceHudSlider.Slider,
	connections: { RBXScriptConnection },
	placeWarned: boolean, -- whether rescale has warned that the disc has no place
}

-- a dance chip's width over every tab (DanceHudLayout.chipWidth)
local function chipWidth(c: Config, tabs: { DanceHudRules.Tab }, slices: { Slice }): number
	local sizing = { ChipPaddingX = c.chipPadX, Unit = c.unit, RowGap = c.rowGap } -- MoonRules' chip sizing
	local textW = 0
	for _, word in { N.Word.Random, N.Word.Glowsticks, N.Word.Throw } do
		textW = math.max(textW, HudText.width(word, N.Size.Chip))
	end
	local pricedW = 0
	for _, slice in slices do
		local nameW = HudText.width(slice.name, N.Size.Chip)
		textW = math.max(textW, nameW)
		if slice.price ~= nil then
			local priceW = HudText.width(ProfileState.price(slice.price), N.Size.Label)
			pricedW = math.max(pricedW, MoonRules.pricedWidth(nameW, priceW, sizing))
		end
	end
	local tabW = 0
	for _, tab in tabs do
		tabW = math.max(tabW, HudText.width(tab.group.name, N.Size.Chip) + c.chipPadX * 2)
	end
	local baseW = math.max(MoonRules.chipWidth(textW, sizing), pricedW)
	return DanceHudLayout.chipWidth(baseW, tabW, #tabs, c.columns, c.rowGap, c.unit)
end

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

-- the panel, its glass, the head and the body
local function sheet(w: Widgets, c: Config, contentW: number): (CanvasGroup, Frame, Frame, ScrollingFrame, UIListLayout)
	local panel = Instance.new("CanvasGroup")
	panel.Size = UDim2.fromOffset(contentW + (c.panelPad + c.stroke) * 2, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	w.padding(panel, c.stroke, c.stroke, c.stroke)

	local glass = Instance.new("Frame")
	glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the head's and the body's
	glass.BackgroundColor3 = c.panelColor
	glass.BackgroundTransparency = c.panelAlpha
	glass.BorderSizePixel = 0
	w.corner(glass, UDim.new(0, c.cornerRadius))
	w.hairline(glass)
	w.stack(glass)
	glass.Parent = panel

	local head = Instance.new("Frame")
	head.BackgroundTransparency = 1
	head.Size = UDim2.fromScale(1, 0)
	head.AutomaticSize = Enum.AutomaticSize.Y
	head.LayoutOrder = 1
	w.padding(head, c.panelPad, c.panelPad, 0)
	w.stack(head)
	head.Parent = glass

	local body = Instance.new("ScrollingFrame")
	body.Size = UDim2.fromScale(1, 0) -- its height is set by rescale
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = c.stroke
	body.ScrollBarImageColor3 = c.ledColor
	body.ScrollBarImageTransparency = c.hairAlpha
	body.LayoutOrder = 2
	w.padding(body, 0, c.panelPad, c.panelPad)
	local bodyList = w.stack(body)
	body.Parent = glass
	return panel, glass, head, body, bodyList
end

-- the tabs: one pill each, side by side across the content's width, RowGap apart
local function tabRow(w: Widgets, c: Config, head: Frame, tabs: { DanceHudRules.Tab }, contentW: number): { Chip }
	local box, list = w.section(head)
	box.AutomaticSize = Enum.AutomaticSize.None
	box.Size = UDim2.new(1, 0, 0, c.chipH)
	list.FillDirection = Enum.FillDirection.Horizontal
	local width = DanceHudLayout.tabWidth(contentW, #tabs, c.rowGap)
	local chips = {}
	for i, tab in tabs do
		local b, s = w.pill(box, tab.group.name, UDim2.fromOffset(width, c.chipH))
		b.LayoutOrder = i
		chips[i] = { button = b, stroke = s }
	end
	return chips
end

-- a shop dance's chip: its name, then RowGap and its smaller price on the same row, centred together by a list
local function shopChip(w: Widgets, c: Config, grid: Frame, slice: Slice): Chip
	local b, s = w.pill(grid, "", UDim2.new())
	local lines = Instance.new("UIListLayout")
	lines.FillDirection = Enum.FillDirection.Horizontal
	lines.Padding = UDim.new(0, c.rowGap)
	lines.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lines.VerticalAlignment = Enum.VerticalAlignment.Center
	lines.SortOrder = Enum.SortOrder.LayoutOrder
	lines.Parent = b
	local name =
		HudText.new(N.Class.TextLabel, b, { text = slice.name, size = N.Size.Chip, role = N.Role.Secondary }) :: TextLabel
	name.AutomaticSize = Enum.AutomaticSize.XY
	name.LayoutOrder = 1
	local amount = slice.price
	if amount == nil then
		warn("DanceHudView: the shop dance " .. slice.name .. " has no price; its chip shows none")
	end
	local priceText = if amount ~= nil then ProfileState.price(amount) else ""
	local price =
		HudText.new(N.Class.TextLabel, b, { text = priceText, size = N.Size.Label, role = N.Role.Disabled }) :: TextLabel
	price.AutomaticSize = Enum.AutomaticSize.XY
	price.LayoutOrder = 2
	return { button = b, stroke = s, texts = { name, price }, price = price }
end

-- the body's grids: one per tab, only the first shown
local function grids(
	w: Widgets,
	c: Config,
	body: ScrollingFrame,
	tabs: { DanceHudRules.Tab }
): ({ Frame }, { [Slice]: Chip })
	local tabGrids, chips = {}, {}
	for i, tab in tabs do
		local g = w.grid(body)
		g.Visible = i == 1
		tabGrids[i] = g
		for j, slice in tab.slices do
			local chip
			if slice.item ~= nil then
				chip = shopChip(w, c, g, slice)
			else
				local b, s = w.pill(g, slice.name, UDim2.new())
				chip = { button = b, stroke = s }
			end
			chip.button.LayoutOrder = j
			chips[slice] = chip
		end
	end
	return tabGrids, chips
end

-- in ECLIPSE: the camera-shake slider's section (the gap and the slider as the head's are, SectionGap apart)
local function shakeSection(w: Widgets, c: Config, body: ScrollingFrame, spec: Spec): (Frame, DanceHudSlider.Slider)
	local box, list = w.section(body)
	box.Visible = false
	list.Padding = UDim.new()
	w.gapBetween(box, true)
	local slider = DanceHudSlider.new(w, c, {
		parent = box,
		name = N.Word.Shake,
		min = c.shake.min,
		max = c.shake.max,
		step = c.shake.step,
		value = spec.shakeValue,
		onChange = spec.onShake,
	})
	return box, slider
end

function DanceHudView.build(c: Config, spec: Spec): View
	local playerGui = spec.player:WaitForChild(N.Inst.PlayerGui)
	local chipW = chipWidth(c, spec.tabs, spec.slices)
	local contentW = DanceHudLayout.contentWidth(chipW, c.columns, c.rowGap)
	local w = DanceHudWidgets.new(c, chipW)

	local gui = Instance.new("ScreenGui")
	gui.Name = N.Inst.Gui
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = c.displayOrder
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local toggle, rim, word = disc(w, c, gui)
	local panel, glass, head, body, bodyList = sheet(w, c, contentW)
	panel.Parent = gui

	local tabChips = tabRow(w, c, head, spec.tabs, contentW)
	w.gapBetween(head, false)
	-- the toggles, under the tabs whatever the tab, then THROW (hidden until DanceHudLook shows it), RowGap apart
	local actionBox = w.section(head)
	local actions = w.grid(actionBox)
	local randomButton, randomStroke = w.pill(actions, N.Word.Random, UDim2.new())
	randomButton.LayoutOrder = 1
	local sticksButton, sticksStroke = w.pill(actions, N.Word.Glowsticks, UDim2.new())
	sticksButton.LayoutOrder = 2
	local throwButton, throwStroke = w.pill(actionBox, N.Word.Throw, UDim2.new(1, 0, 0, c.chipH))
	throwButton.LayoutOrder = w.nextOrder()
	throwButton.Visible = false
	w.gapBetween(head, false)

	local tabGrids, moveChips = grids(w, c, body, spec.tabs)
	local shakeBox, shake = shakeSection(w, c, body, spec)
	-- the speed slider, last in the head, then the rule over the body
	local speed = DanceHudSlider.new(w, c, {
		parent = head,
		name = N.Word.Speed,
		min = c.speed.min,
		max = c.speed.max,
		value = spec.speedValue,
		onChange = spec.onSpeed,
		read = spec.readSpeed,
	})
	w.gapBetween(head, true)
	gui.Parent = playerGui

	local connections = table.clone(shake.connections)
	table.move(speed.connections, 1, #speed.connections, #connections + 1, connections)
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
		tabChips = tabChips,
		tabGrids = tabGrids,
		random = { button = randomButton, stroke = randomStroke },
		sticks = { button = sticksButton, stroke = sticksStroke },
		throw = { button = throwButton, stroke = throwStroke },
		moveChips = moveChips,
		shakeBox = shakeBox,
		speed = speed,
		connections = connections,
		placeWarned = false,
	}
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
	local bodyH = DanceHudLayout.bodyHeight(screenH, c.margin, c.stroke, headH, contentH, c.panelPad)
	view.body.Size = UDim2.new(1, 0, 0, bodyH)
	view.glass.Size = UDim2.new(1, 0, 0, headH + bodyH)
	local panelH = view.panel.AbsoluteSize.Y / s
	local rise = DanceHudLayout.panelRise(screenH, c.margin, panelH, slot.rise)
	view.panel.Position = UDim2.new(1, -(slot.inset + slot.size + c.buttonGap), 0.5, -rise)
end

return table.freeze(DanceHudView)
