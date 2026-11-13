--!strict
-- The shared HUD's one-of-N choices (docs/detail-notes/36/hud-components.md "HudTracks"; the spec's design-system.md
-- 5.5 and 5.6): the tab track, which owns the content beneath it, and the list box, a choice over a list of any length.
-- Every look value is Kit.Display's through HudLook, every text a HudText text, every place from HudLayout (pure).
-- Sizes are px at Kit.Display.ReferenceHeight: put a track under its panel's UIScale.
-- API:
--   HudTracks.tabs(parent, opts: TabsOptions) -> Tabs: a track (TrackFill, a RingWidth TrackBorder line inside its
--     edge, TrackPadding padding and gaps) of TabHeight tabs, no outline, Label-size text in the Secondary role; the
--     selected tab a Led (or `accent`) tint at SelectedFillTransparency with Primary text (a solid Led face is the
--     PRIMARY button role's alone); a ghost tab (opts.ghost[label]) in the Disabled role with the crescent, not
--     selectable. `columns` (default all in one row) wraps more labels into rows: one row is fully round, more take
--     TrackRadius. Width is yours (root.Size X); its height follows the rows.
--     onSelect(index, label) fires on a press of a selectable tab, never for a choice made by code.
--   HudTracks.select(tabs, index): the selected tab (a ghost tab warns and stays unselected).
--     `unavailable` (label -> true) draws those tabs at the unavailable strength (the Disabled role, no fill), not
--     selectable and without the crescent (unlike a ghost).
--   HudTracks.ghost(tabs, label, ghosted): a tab ghosted or selectable.
--   HudTracks.available(tabs, label, available): a tab selectable or unavailable.
--   HudTracks.pendingTab(tabs, index, still) -> stop: a Led outline (HudPulse.outline) on that tab until stop; `still`
--     holds it steady. Nothing else draws a tab's outline. A tab that doesn't exist warns and draws nothing.
--   HudTracks.track(parent, opts: TrackOptions) -> Track: a selection track (note n1: words in a track always mean pick
--     one), each option as wide as its words (`padX` px inside each side, default ChipPaddingX) and `height` px tall
--     (the MOON panel's TargetHeight), never narrower than it is tall, fully round, Label-size words in the Secondary
--     role; the chosen one the Led tint at SelectedFillTransparency with Primary words. Across (the default): the
--     options TrackPadding apart in the track's fill and TrackBorder line (as the tabs), as wide as its options;
--     `padding` (inside the line), `gap` (between options) and `line` (its width) px in place of TrackPadding,
--     TrackPadding and RingWidth (the MOON panel's compact tab track). `widths` (px, by option: the words' widths from
--     the caller's model, HudFontMetrics) sizes each option across at its words' width and padX each side, never
--     narrower than it is tall, its words centred in it, so the drawn track is its model's width (the MOON tab track,
--     the MOON phone slot strip), widened by a pill. `bare`: across without its own fill and line, `padding` inside its edge, for a caller
--     that draws them round a fixed frame (HudTracks.frame) the track scrolls inside (the MOON phone slot strip).
--   HudTracks.frame(frame, line?): the track's fill and `line` px line (default RingWidth) inside `frame`'s edge, fully
--     round: a bare track's frame.
--     `vertical`: the options one under another, each its parent's width (root.Size X is yours), no fill or line, each
--     word at the left and, for a label in `pills`, a pill (HudChips.tag with `pill`'s words, `pillPadX` px inside its
--     ends) RowGap in from the option's right. Each option takes the Led focus ring (HudChips.focus): outside an option
--     across, just inside its edge on a vertical one (its list scrolls flush to its lane).
--     onSelect(index, label) fires on a press of an option not chosen, never for a choice made by code.
--   HudTracks.pick(track, index?): the chosen option (nil: none); an index that doesn't exist warns and keeps it.
--   HudTracks.pill(track, label, shown): an option's pill shown or hidden: vertical, RowGap in from its right;
--     across, RowGap after its words, the option widening to hold it. opts.pills draws them at the start either way.
--   HudTracks.list(parent, opts: ListOptions) -> List: a list box (the track's fill and line, ListRadius corners) of
--     `rows` (default OptionRows) OptionHeight options TrackPadding apart: a two-digit number and the name, the
--     selected one Led-tinted (SelectedFillTransparency) with Primary text and its state on the right; a ScrollBarWidth
--     scrollbar on the right whose thumb is HudLayout.thumb's (ScrollThumbMin its least share), shown when the items
--     don't fit; no count. `keep` (HudText.Keep.Track) keeps the names' own case. onSelect(index) fires on a press,
--     never for a choice by code: on an option not selected, and on the selected one too when `repress` is true
--     (default false; HudLayout.listPress). Width is yours (root.Size X); height HudLayout.listHeight.
--   HudTracks.items(list, items): its items (the selection stays when its index still exists). Each option keeps the
--     row its key (Item.key, default its name) had (HudLayout.rowPlan), so a hover or press on it survives a refresh;
--     only the rows of options gone are destroyed and only new options get rows.
--   HudTracks.choose(list, index?, state?): the selected option and the state it shows (nil: none).
--   HudTracks.scrollTo(list, index): scrolls the least that brings option `index` into view.
--   HudTracks.pendingOption(list, index, still) -> stop: a Led outline (HudPulse.outline) on that option's row until
--     stop, selected or not (the selected row's tint leaves its edge plain). It stays on the row through
--     HudTracks.items; a row destroyed takes it along and stop stays safe. An option that doesn't exist warns and draws
--     nothing.
--   HudTracks.destroy(handle): destroys its root, which ends every connection it holds.
-- Handles hold only connections on their own instances, so root:Destroy() ends them.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTracks. Mirror of studio/player/client/HudTracks.luau in the project
-- folder.
local HudChips = require("./HudChips")
local HudIcons = require("./HudIcons")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudPulse = require("./HudPulse")
local HudText = require("./HudText")

local N = HudLook.Name
local WARN = "DalbitPlayer.HudTracks: "

local HudTracks = {}

export type TabsOptions = {
	labels: { string },
	selected: number?,
	columns: number?,
	ghost: { [string]: boolean }?,
	unavailable: { [string]: boolean }?,
	accent: Color3?,
	onSelect: ((index: number, label: string) -> ())?,
}

export type Tabs = {
	root: Frame,
	labels: { string },
	buttons: { TextButton },
	texts: { TextLabel },
	crescents: { [number]: Frame },
	selected: number?,
	ghosted: { [string]: boolean },
	unavailable: { [string]: boolean },
	accent: Color3?,
}

export type TrackOptions = {
	labels: { string },
	height: number,
	selected: number?,
	vertical: boolean?,
	padX: number?,
	pill: string?,
	pillPadX: number?,
	pills: { [string]: boolean }?,
	padding: number?,
	gap: number?,
	line: number?,
	widths: { number }?,
	bare: boolean?,
	onSelect: ((index: number, label: string) -> ())?,
}

export type Track = {
	root: Frame,
	labels: { string },
	buttons: { TextButton },
	texts: { TextLabel },
	pills: { [number]: Frame },
	selected: number?,
	vertical: boolean,
	pill: string?,
	pillPadX: number?,
}

-- an option: its name, its state, and its key (default its name), which keeps its row across HudTracks.items
export type Item = { name: string, state: string?, key: string? }

export type ListOptions = {
	items: { Item },
	selected: number?,
	rows: number?,
	keep: string?,
	repress: boolean?,
	onSelect: ((index: number) -> ())?,
}

-- an option's row; index its place now (it moves with its key when the items change)
type Row = {
	button: TextButton,
	number: TextLabel,
	name: TextLabel,
	state: TextLabel,
	index: number,
}

export type List = {
	root: Frame,
	scroller: ScrollingFrame,
	bar: Frame,
	thumb: Frame,
	rows: number,
	items: { Item },
	options: { Row },
	selected: number?,
	state: string?,
	keep: string?,
	repress: boolean,
	onSelect: ((index: number) -> ())?,
}

-- the Roblox properties whose changes a list box follows
local WATCHED: { string } = table.freeze({ "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" })

-- the format of an option's two-digit number
local NUMBER_FORMAT = "%02d"

-- a frame filled with Led at the track's strength, its TrackBorder line (`width` px, default RingWidth) inside its edge
-- (the spec's border-box)
local function track(frame: Frame, width: number?)
	frame.BackgroundColor3 = HudLook.color(N.Led)
	frame.BackgroundTransparency = HudLook.number(N.TrackFillTransparency)
	frame.BorderSizePixel = 0
	local line = HudLook.stroke(
		frame,
		HudLook.color(N.Led),
		HudLook.number(N.TrackBorderTransparency),
		if width ~= nil then width else HudLook.number(N.RingWidth)
	)
	line.BorderStrokePosition = Enum.BorderStrokePosition.Inner
end

-- padding on every side of `frame`
local function pad(frame: GuiObject, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	p.PaddingTop, p.PaddingBottom = UDim.new(0, px), UDim.new(0, px)
	p.Parent = frame
end

-- ---------------------------------------------------------------- tabs

-- a tab that can be selected: neither a ghost nor unavailable
local function selectable(tabs: Tabs, label: string): boolean
	return tabs.ghosted[label] ~= true and tabs.unavailable[label] ~= true
end

local function paintTab(tabs: Tabs, index: number)
	local button, text = tabs.buttons[index], tabs.texts[index]
	local isSelected = tabs.selected == index
	local label = tabs.labels[index]
	local isGhost = tabs.ghosted[label] == true or tabs.unavailable[label] == true
	button.BackgroundColor3 = if tabs.accent ~= nil then tabs.accent else HudLook.color(N.Led)
	button.BackgroundTransparency = if isSelected then HudLook.number(N.SelectedFillTransparency) else 1
	if button.Active == isGhost then -- written only on a change, so a repaint never touches a press under way
		button.Active = not isGhost
	end
	local role = if isSelected
		then HudText.Role.Primary
		elseif isGhost then HudText.Role.Disabled
		else HudText.Role.Secondary
	HudText.role(text, role)
end

local function paintTabs(tabs: Tabs)
	for i in tabs.buttons do
		paintTab(tabs, i)
	end
end

-- the crescent (HudIcons moon, the small size, Disabled) a ghost tab shows before its label, made the first time
local function crescent(tabs: Tabs, index: number, shown: boolean)
	local made: Frame? = tabs.crescents[index]
	if made ~= nil then
		made.Visible = shown
	elseif shown then
		tabs.crescents[index] = HudIcons.new(
			tabs.buttons[index],
			HudIcons.Name.moon,
			{ size = HudNames.IconSize.S, role = HudText.Role.Disabled }
		)
	end
end

local function tabButton(inner: Frame, label: string, index: number, columns: number): (TextButton, TextLabel)
	local tabH, gap = HudLook.number(N.TabHeight), HudLook.number(N.TrackPadding)
	local xs, xo, ws, wo = HudLayout.tabSpan(index, columns, gap)
	local _, y = HudLayout.tabPlace(index, columns, 0, tabH, gap)
	local button: TextButton = HudText.new("TextButton", nil)
	button.BorderSizePixel = 0
	button.Position = UDim2.new(xs, xo, 0, y)
	button.Size = UDim2.new(ws, wo, 0, tabH)
	HudLook.corner(button)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, HudLook.number(N.RowGap))
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = button
	local text: TextLabel = HudText.new("TextLabel", nil, { text = label, size = HudText.Size.Label })
	text.AutomaticSize = Enum.AutomaticSize.X
	text.Size = UDim2.fromScale(0, 1)
	text.LayoutOrder = 1
	text.Parent = button
	button.Parent = inner
	return button, text
end

function HudTracks.tabs(parent: Instance?, opts: TabsOptions): Tabs
	local count = #opts.labels
	local rows, columns = HudLayout.tabRows(count, opts.columns)
	local border, padding = HudLook.number(N.RingWidth), HudLook.number(N.TrackPadding)
	local root = Instance.new("Frame")
	root.Size = UDim2.new(1, 0, 0, HudLayout.tabsHeight(rows, HudLook.number(N.TabHeight), padding, padding, border))
	track(root)
	HudLook.corner(root, if rows > 1 then HudLook.number(N.TrackRadius) else nil)
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size = UDim2.fromScale(1, 1)
	pad(inner, border + padding)
	inner.Parent = root
	local tabs: Tabs = {
		root = root,
		labels = table.clone(opts.labels),
		buttons = {},
		texts = {},
		crescents = {},
		selected = nil,
		ghosted = if opts.ghost ~= nil then table.clone(opts.ghost) else {},
		unavailable = if opts.unavailable ~= nil then table.clone(opts.unavailable) else {},
		accent = opts.accent,
	}
	for i, label in opts.labels do
		local button, text = tabButton(inner, label, i, columns)
		tabs.buttons[i], tabs.texts[i] = button, text
		button.Activated:Connect(function()
			if not selectable(tabs, label) or tabs.selected == i then
				return
			end
			HudTracks.select(tabs, i)
			if opts.onSelect ~= nil then
				opts.onSelect(i, label)
			end
		end)
	end
	for i, label in tabs.labels do
		crescent(tabs, i, tabs.ghosted[label] == true)
	end
	if opts.selected ~= nil then
		HudTracks.select(tabs, opts.selected)
	end
	paintTabs(tabs)
	if parent ~= nil then
		root.Parent = parent
	end
	return tabs
end

function HudTracks.pendingTab(tabs: Tabs, index: number, still: boolean): () -> ()
	local button: TextButton? = tabs.buttons[index]
	if button == nil then
		warn(WARN .. "pendingTab: no tab " .. tostring(index) .. "; no outline")
		return function() end
	end
	local stop = HudPulse.outline(button, HudLook.color(N.Led), still)
	return stop
end

function HudTracks.select(tabs: Tabs, index: number)
	local label = tabs.labels[index]
	if label == nil then
		warn(WARN .. "select: no tab " .. tostring(index) .. "; the selection stays")
		return
	end
	if not selectable(tabs, label) then
		warn(WARN .. "select: tab " .. label .. " is a ghost or unavailable (not selectable); the selection stays")
		return
	end
	tabs.selected = index
	paintTabs(tabs)
end

function HudTracks.ghost(tabs: Tabs, label: string, ghosted: boolean)
	local index = table.find(tabs.labels, label)
	if index == nil then
		warn(WARN .. "ghost: no tab " .. label)
		return
	end
	tabs.ghosted[label] = ghosted
	if ghosted and tabs.selected == index then
		tabs.selected = nil
	end
	crescent(tabs, index, ghosted)
	paintTabs(tabs)
end

function HudTracks.available(tabs: Tabs, label: string, available: boolean)
	local index = table.find(tabs.labels, label)
	if index == nil then
		warn(WARN .. "available: no tab " .. label)
		return
	end
	tabs.unavailable[label] = not available
	if not available and tabs.selected == index then
		tabs.selected = nil
	end
	paintTabs(tabs)
end

-- ---------------------------------------------------------------- selection track

local function paintOption(picks: Track, index: number)
	local isChosen = picks.selected == index
	picks.buttons[index].BackgroundTransparency = if isChosen then HudLook.number(N.SelectedFillTransparency) else 1
	HudText.role(picks.texts[index], if isChosen then HudText.Role.Primary else HudText.Role.Secondary)
end

function HudTracks.pick(picks: Track, index: number?)
	if index ~= nil and picks.labels[index] == nil then
		warn(WARN .. "pick: no option " .. tostring(index) .. "; the choice stays")
		return
	end
	picks.selected = index
	for i in picks.buttons do
		paintOption(picks, i)
	end
end

function HudTracks.pill(picks: Track, label: string, shown: boolean)
	local index = table.find(picks.labels, label)
	if index == nil then
		warn(WARN .. "pill: no option " .. label .. " in the track; no pill")
		return
	end
	local made: Frame? = picks.pills[index]
	if made ~= nil then
		made.Visible = shown
	elseif shown then
		local words = if picks.pill ~= nil then picks.pill else ""
		local button = picks.buttons[index]
		local tag = HudChips.tag(button, words, { padX = picks.pillPadX })
		if picks.vertical then
			tag.root.AnchorPoint = Vector2.new(1, 0.5)
			tag.root.Position = UDim2.new(1, -HudLook.number(N.RowGap), 0.5, 0)
		else
			-- across, the pill RowGap after the words, the option widening to hold it (the compact slot track)
			local row = Instance.new("UIListLayout")
			row.FillDirection = Enum.FillDirection.Horizontal
			row.VerticalAlignment = Enum.VerticalAlignment.Center
			row.SortOrder = Enum.SortOrder.LayoutOrder
			row.Padding = UDim.new(0, HudLook.number(N.RowGap))
			row.Parent = button
			picks.texts[index].LayoutOrder = 1
			tag.root.LayoutOrder = 2
		end
		picks.pills[index] = tag.root
	end
end

-- an option's button and words: across, as wide as its words; vertical, its track's width with the words at the left
local function optionButton(
	picks: Track,
	label: string,
	index: number,
	height: number,
	padX: number,
	width: number?
): TextButton
	local button: TextButton = HudText.new("TextButton", nil)
	button.BackgroundColor3 = HudLook.color(N.Led)
	button.BorderSizePixel = 0
	button.LayoutOrder = index
	HudLook.corner(button)
	HudChips.focus(button, nil, picks.vertical)
	if width == nil or picks.vertical then
		local least = Instance.new("UISizeConstraint")
		least.MinSize = Vector2.new(height, height)
		least.Parent = button
	end
	local text: TextLabel = HudText.new("TextLabel", nil, { text = label, size = HudText.Size.Label })
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.AutomaticSize = Enum.AutomaticSize.X
	if picks.vertical then
		button.Size = UDim2.new(1, 0, 0, height)
		text.Position = UDim2.new(0, padX, 0.5, 0)
		text.Size = UDim2.fromOffset(0, height)
	elseif width ~= nil then
		-- the model's width: the words (never less than the option's height inside its padding) and padX each side,
		-- so the option is max(words + 2 padX, height) with no size floor of its own; a pill (HudTracks.pill) widens it
		button.Size = UDim2.fromOffset(0, height)
		button.AutomaticSize = Enum.AutomaticSize.X
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, padX), UDim.new(0, padX)
		inset.Parent = button
		text.AutomaticSize = Enum.AutomaticSize.None
		text.Position = UDim2.fromScale(0, 0.5)
		-- its word box in whole px (the engine's TextBounds are): a caller's model in whole px is drawn exactly
		text.Size = UDim2.new(0, math.ceil(math.max(width, height - 2 * padX)), 1, 0)
		text.TextXAlignment = Enum.TextXAlignment.Center
	else
		button.Size = UDim2.fromOffset(0, height)
		button.AutomaticSize = Enum.AutomaticSize.X
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.PaddingRight = UDim.new(0, padX), UDim.new(0, padX)
		inset.Parent = button
		text.Position = UDim2.fromScale(0, 0.5)
		text.Size = UDim2.fromScale(0, 1)
	end
	text.Parent = button
	picks.texts[index] = text
	return button
end

-- the track's frame: across, the fill and line round its options in a row (opts' padding, gap and line, each default
-- the house's); vertical, a clear column
local function trackFrame(opts: TrackOptions, vertical: boolean): Frame
	local root = Instance.new("Frame")
	root.BorderSizePixel = 0
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	if vertical then
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 0)
		root.AutomaticSize = Enum.AutomaticSize.Y
	else
		local house = HudLook.number(N.TrackPadding)
		local bare = opts.bare == true
		local border = if bare then 0 elseif opts.line ~= nil then opts.line else HudLook.number(N.RingWidth)
		local padding = if opts.padding ~= nil then opts.padding else house
		local gap = if opts.gap ~= nil then opts.gap else house
		list.FillDirection = Enum.FillDirection.Horizontal
		list.Padding = UDim.new(0, gap)
		root.Size = UDim2.fromOffset(0, HudLayout.tabsHeight(1, opts.height, gap, padding, border))
		root.AutomaticSize = Enum.AutomaticSize.X
		if bare then
			root.BackgroundTransparency = 1
		else
			track(root, border)
			HudLook.corner(root)
		end
		pad(root, border + padding)
	end
	list.Parent = root
	return root
end

function HudTracks.track(parent: Instance?, opts: TrackOptions): Track
	local vertical = opts.vertical == true
	local padX = if opts.padX ~= nil then opts.padX else HudLook.number(N.ChipPaddingX)
	local t: Track = {
		root = trackFrame(opts, vertical),
		labels = table.clone(opts.labels),
		buttons = {},
		texts = {},
		pills = {},
		selected = nil,
		vertical = vertical,
		pill = opts.pill,
		pillPadX = opts.pillPadX,
	}
	for i, label in opts.labels do
		local widths = if vertical then nil else opts.widths
		local button = optionButton(t, label, i, opts.height, padX, if widths ~= nil then widths[i] else nil)
		t.buttons[i] = button
		button.Activated:Connect(function()
			if t.selected == i then
				return
			end
			HudTracks.pick(t, i)
			if opts.onSelect ~= nil then
				opts.onSelect(i, label)
			end
		end)
		button.Parent = t.root
		if opts.pills ~= nil and opts.pills[label] == true then
			HudTracks.pill(t, label, true)
		end
	end
	HudTracks.pick(t, opts.selected)
	if parent ~= nil then
		t.root.Parent = parent
	end
	return t
end

function HudTracks.frame(frame: Frame, line: number?)
	track(frame, line)
	HudLook.corner(frame)
end

-- ---------------------------------------------------------------- list box

local function paintRow(list: List, index: number)
	local row = list.options[index]
	local isSelected = list.selected == index
	row.button.BackgroundTransparency = if isSelected then HudLook.number(N.SelectedFillTransparency) else 1
	local role = if isSelected then HudText.Role.Primary else HudText.Role.Secondary
	HudText.role(row.number, role)
	HudText.role(row.name, role)
	local state = if isSelected then list.state else nil
	HudText.text(row.state, if state ~= nil then state else "")
	row.state.Visible = state ~= nil
end

local function paintRows(list: List)
	for i in list.options do
		paintRow(list, i)
	end
end

local function rowText(button: TextButton, order: number, opts: HudText.Options): TextLabel
	local text: TextLabel = HudText.new("TextLabel", nil, opts)
	text.Size = UDim2.fromScale(0, 1)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.LayoutOrder = order
	text.Parent = button
	return text
end

local function optionRow(list: List, index: number, item: Item): Row
	local button: TextButton = HudText.new("TextButton", nil)
	button.BackgroundColor3 = HudLook.color(N.Led)
	button.BorderSizePixel = 0
	button.Size = UDim2.new(1, 0, 0, HudLook.number(N.OptionHeight))
	button.LayoutOrder = index
	HudLook.corner(button)
	local inset = Instance.new("UIPadding")
	inset.PaddingLeft = UDim.new(0, HudLook.number(N.ChipPaddingX))
	inset.PaddingRight = UDim.new(0, HudLook.number(N.ChipPaddingX))
	inset.Parent = button
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, HudLook.number(N.RowGap))
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = button
	local label = HudText.Size.Label
	local number = rowText(button, 1, { text = string.format(NUMBER_FORMAT, index), size = label })
	local name = rowText(button, 2, { text = item.name, size = label, keep = list.keep })
	name.AutomaticSize = Enum.AutomaticSize.None
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = name
	local state = rowText(button, 3, { size = label, role = HudText.Role.Primary })
	local row: Row = { button = button, number = number, name = name, state = state, index = index }
	button.Activated:Connect(function()
		local at = row.index
		if not HudLayout.listPress(list.selected, at, list.repress) then
			return
		end
		HudTracks.choose(list, at, list.items[at].state)
		if list.onSelect ~= nil then
			list.onSelect(at)
		end
	end)
	button.Parent = list.scroller
	return row
end

-- the scrolled share of the list (0 top, 1 end) from its canvas, in the canvas's own px
local function scrolledShare(list: List): number
	local s = list.scroller
	local span = s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y
	if span <= 0 then
		return 0
	end
	return HudLayout.clamp01(s.CanvasPosition.Y / span)
end

local function paintThumb(list: List)
	local total = #list.items
	list.bar.Visible = total > list.rows
	local first = HudLayout.firstAt(scrolledShare(list), list.rows, total)
	local height, top = HudLayout.thumb(list.rows, total, first, HudLook.number(N.ScrollThumbMin))
	list.thumb.Size = UDim2.fromScale(1, height)
	list.thumb.Position = UDim2.fromScale(0, top)
end

local function canvas(list: List)
	local total, option, gap = #list.items, HudLook.number(N.OptionHeight), HudLook.number(N.TrackPadding)
	list.scroller.CanvasSize = UDim2.fromOffset(0, math.max(total * option + (total - 1) * gap, 0))
end

local function scrollParts(root: Frame, rowsH: number): (ScrollingFrame, Frame, Frame)
	local barW, gap = HudLook.number(N.ScrollBarWidth), HudLook.number(N.TrackPadding)
	local inset = HudLook.number(N.RingWidth) + gap
	local scroller = Instance.new("ScrollingFrame")
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollBarThickness = 0
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.Position = UDim2.fromOffset(inset, inset)
	scroller.Size = UDim2.new(1, -2 * inset - barW - gap, 0, rowsH)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroller
	scroller.Parent = root
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -inset, 0, inset)
	bar.Size = UDim2.fromOffset(barW, rowsH)
	bar.BackgroundColor3 = HudLook.color(N.Led)
	bar.BackgroundTransparency = HudLook.number(N.TrackBorderTransparency)
	bar.BorderSizePixel = 0
	HudLook.corner(bar)
	bar.Parent = root
	local thumb = Instance.new("Frame")
	thumb.BackgroundColor3 = HudLook.color(N.Led)
	thumb.BackgroundTransparency = HudLook.number(N.RingTransparency)
	thumb.BorderSizePixel = 0
	HudLook.corner(thumb)
	thumb.Parent = bar
	return scroller, bar, thumb
end

function HudTracks.list(parent: Instance?, opts: ListOptions): List
	local rows = if opts.rows ~= nil then opts.rows else HudLook.number(N.OptionRows)
	local option, gap, border =
		HudLook.number(N.OptionHeight), HudLook.number(N.TrackPadding), HudLook.number(N.RingWidth)
	local root = Instance.new("Frame")
	root.Size = UDim2.new(1, 0, 0, HudLayout.listHeight(rows, option, gap, gap, border))
	track(root)
	HudLook.corner(root, HudLook.number(N.ListRadius))
	local scroller, bar, thumb = scrollParts(root, HudLayout.listHeight(rows, option, gap, 0, 0))
	local list: List = {
		root = root,
		scroller = scroller,
		bar = bar,
		thumb = thumb,
		rows = rows,
		items = {},
		options = {},
		selected = opts.selected,
		state = nil,
		keep = opts.keep,
		repress = opts.repress == true,
		onSelect = opts.onSelect,
	}
	for _, prop in WATCHED do
		scroller:GetPropertyChangedSignal(prop):Connect(function()
			paintThumb(list)
		end)
	end
	HudTracks.items(list, opts.items)
	if opts.selected ~= nil then
		local item = opts.items[opts.selected]
		HudTracks.choose(list, opts.selected, if item ~= nil then item.state else nil)
	end
	if parent ~= nil then
		root.Parent = parent
	end
	return list
end

-- an option's key: its own, else its name
local function keyOf(item: Item): string
	return if item.key ~= nil then item.key else item.name
end

function HudTracks.items(list: List, items: { Item })
	-- each option keeps the row its key had (HudLayout.rowPlan), so a hover or press on it carries on; only the rows
	-- of options gone are destroyed, and only new options get new rows
	local oldKeys, newKeys = {}, {}
	for i, item in list.items do
		oldKeys[i] = keyOf(item)
	end
	for i, item in items do
		newKeys[i] = keyOf(item)
	end
	local plan = HudLayout.rowPlan(oldKeys, newKeys)
	local kept: { [number]: boolean } = {}
	for _, old in plan do
		kept[old] = true
	end
	for i, row in list.options do
		if kept[i] ~= true then
			row.button:Destroy()
		end
	end
	list.items = table.clone(items)
	local options: { Row } = {}
	for i, item in list.items do
		local old = plan[i]
		if old ~= nil then
			local row = list.options[old]
			row.index = i
			row.button.LayoutOrder = i
			HudText.text(row.number, string.format(NUMBER_FORMAT, i))
			HudText.text(row.name, item.name)
			options[i] = row
		else
			options[i] = optionRow(list, i, item)
		end
	end
	list.options = options
	if list.selected ~= nil and list.items[list.selected] == nil then
		list.selected, list.state = nil, nil
	end
	canvas(list)
	paintRows(list)
	paintThumb(list)
end

function HudTracks.choose(list: List, index: number?, state: string?)
	if index ~= nil and list.items[index] == nil then
		warn(WARN .. "choose: no option " .. tostring(index) .. "; nothing is selected")
		index, state = nil, nil
	end
	list.selected, list.state = index, state
	paintRows(list)
end

function HudTracks.pendingOption(list: List, index: number, still: boolean): () -> ()
	local row = list.options[index]
	if row == nil then
		warn(WARN .. "pendingOption: no option " .. tostring(index) .. "; no outline")
		return function() end
	end
	local stopOutline = HudPulse.outline(row.button, HudLook.color(N.Led), still)
	return stopOutline
end

function HudTracks.scrollTo(list: List, index: number)
	local total = #list.items
	if list.items[index] == nil then
		warn(WARN .. "scrollTo: no option " .. tostring(index))
		return
	end
	local current = HudLayout.firstAt(scrolledShare(list), list.rows, total)
	local first = HudLayout.firstFor(index, math.floor(current + 0.5), list.rows, total)
	local s = list.scroller
	local span = s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y
	if span > 0 then
		s.CanvasPosition = Vector2.new(0, HudLayout.shareOf(first, list.rows, total) * span)
	else
		-- not laid out yet: the canvas in its own (reference) px
		s.CanvasPosition =
			Vector2.new(0, HudLayout.listOffset(first, HudLook.number(N.OptionHeight), HudLook.number(N.TrackPadding)))
	end
	paintThumb(list)
end

function HudTracks.destroy(handle: Tabs | List)
	handle.root:Destroy()
end

return HudTracks
