--!strict
-- The shared HUD's one-of-N choices (docs/detail-notes/36/hud-components.md "HudTracks"; the spec's design-system.md
-- 5.5 and 5.6): the tab track, which owns the content beneath it, and the list box, a choice over a list of any length.
-- Every look value is Kit.Display's through HudLook, every text a HudText text, every place from HudLayout (pure).
-- Sizes are px at Kit.Display.ReferenceHeight: put a track under its panel's UIScale.
-- API:
--   HudTracks.tabs(parent, opts: TabsOptions) -> Tabs: a track (TrackFill, a RingWidth TrackBorder line inside its
--     edge, TrackPadding padding and gaps) of TabHeight tabs, no outline, Label-size text in the Secondary role; the
--     selected tab a solid Led (or `accent`) fill with Inverted (ink) text; a ghost tab (opts.ghost[label]) in the
--     Disabled role with the crescent, not selectable. `columns` (default all in one row) wraps more labels into
--     rows: one row is fully round, more take TrackRadius. Width is yours (root.Size X); its height follows the rows.
--     onSelect(index, label) fires on a press of a selectable tab, never for a choice made by code.
--   HudTracks.select(tabs, index): the selected tab (a ghost tab warns and stays unselected).
--     `unavailable` (label -> true) draws those tabs at the unavailable strength (the Disabled role, no fill), not
--     selectable and without the crescent (unlike a ghost).
--   HudTracks.ghost(tabs, label, ghosted): a tab ghosted or selectable.
--   HudTracks.available(tabs, label, available): a tab selectable or unavailable.
--   HudTracks.pendingTab(tabs, index, still) -> stop: a Led outline (HudPulse.outline) on that tab until stop; `still`
--     holds it steady. Nothing else draws a tab's outline. A tab that doesn't exist warns and draws nothing.
--   HudTracks.list(parent, opts: ListOptions) -> List: a list box (the track's fill and line, ListRadius corners) of
--     `rows` (default OptionRows) OptionHeight options TrackPadding apart: a two-digit number and the name, the
--     selected one Led-filled with ink text and its state on the right; a ScrollBarWidth scrollbar on the right whose
--     thumb is HudLayout.thumb's (ScrollThumbMin its least share), shown when the items don't fit; no count. `keep`
--     (HudText.Keep.Track) keeps the names' own case. onSelect(index) fires on a press, never for a choice by code: on
--     an option not selected, and on the selected one too when `repress` is true (default false; HudLayout.listPress).
--     Width is yours (root.Size X); height HudLayout.listHeight.
--   HudTracks.items(list, items): its items (the selection stays when its index still exists). Each option keeps the
--     row its key (Item.key, default its name) had (HudLayout.rowPlan), so a hover or press on it survives a refresh;
--     only the rows of options gone are destroyed and only new options get rows.
--   HudTracks.choose(list, index?, state?): the selected option and the state it shows (nil: none).
--   HudTracks.scrollTo(list, index): scrolls the least that brings option `index` into view.
--   HudTracks.pendingOption(list, index, still) -> stop: an outline (HudPulse.outline) on that option's row until stop, in
--     Led, or InvertInk while the row is the selected (Led-filled) one, so its edge shows; its colour follows the selection
--     (a press selects the row until the refresh shows the state in force). It stays on the row through HudTracks.items; a
--     row destroyed takes it along and stop stays safe. An option that doesn't exist warns and draws nothing.
--   HudTracks.destroy(handle): destroys its root, which ends every connection it holds.
-- Handles hold only connections on their own instances, so root:Destroy() ends them.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudTracks. Mirror of studio/player/client/HudTracks.luau in the project
-- folder.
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
	pendingEdge: UIStroke?, -- the pending outline on its button, while one runs (HudTracks.pendingOption)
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

-- a frame filled with Led at the track's strength, its TrackBorder line inside its edge (the spec's border-box)
local function track(frame: Frame)
	frame.BackgroundColor3 = HudLook.color(N.Led)
	frame.BackgroundTransparency = HudLook.number(N.TrackFillTransparency)
	frame.BorderSizePixel = 0
	local line = HudLook.stroke(
		frame,
		HudLook.color(N.Led),
		HudLook.number(N.TrackBorderTransparency),
		HudLook.number(N.RingWidth)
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
	button.BackgroundTransparency = if isSelected then 0 else 1
	if button.Active == isGhost then -- written only on a change, so a repaint never touches a press under way
		button.Active = not isGhost
	end
	local role = if isSelected
		then HudText.Role.Inverted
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

-- ---------------------------------------------------------------- list box

-- a pending outline's colour on a row: its edge against the row's fill
local function pendingColour(isSelected: boolean): Color3
	return HudLook.color(if isSelected then N.InvertInk else N.Led)
end

local function paintRow(list: List, index: number)
	local row = list.options[index]
	local isSelected = list.selected == index
	row.button.BackgroundTransparency = if isSelected then 0 else 1
	local role = if isSelected then HudText.Role.Inverted else HudText.Role.Secondary
	HudText.role(row.number, role)
	HudText.role(row.name, role)
	local state = if isSelected then list.state else nil
	HudText.text(row.state, if state ~= nil then state else "")
	row.state.Visible = state ~= nil
	if row.pendingEdge ~= nil then
		row.pendingEdge.Color = pendingColour(isSelected)
	end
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
	local state = rowText(button, 3, { size = label, role = HudText.Role.Inverted })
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
	local stopOutline, edge = HudPulse.outline(row.button, pendingColour(list.selected == index), still)
	row.pendingEdge = edge
	return function()
		stopOutline()
		if row.pendingEdge == edge then
			row.pendingEdge = nil
		end
	end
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
