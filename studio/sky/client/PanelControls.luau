--!strict
-- The STAFF panel's controls (brief 54 items 7 and 9; README section 15): what the rail and the detail pane are drawn
-- from, through the shared components (HudChips, HudText) and laid out by StaffLayout.flow. Every chip and pill is
-- sized from its measured label (ui.width: HudText's measure) plus ChipPaddingX each side, ChipHeight tall, RowGap apart,
-- wrapping to a new row in the pane's content width (ui.paneW) rather than squeezing; only a label wider than the
-- column is cut short at its end (StaffLayout.flow's clipped), so no label passes its control's edge. Measuring
-- yields: build at start, never per frame.
--   PanelControls.Kind.<k>         Setting (an outlined chip; selected: the full ring and a light fill) or Action (a
--                                  filled pill: a one-shot action; lit while what it started runs)
--   PanelControls.page(ui, parent) -> Frame   a category's controls, its groups SectionGap apart; hidden until shown
--   PanelControls.group(ui, parent, heading?) -> Frame   a group: its heading (LabelTextSize, Secondary) and its rows,
--                                  RowGap apart
--   PanelControls.chips(ui, parent, labels, kind, onPress, alts?) -> { Chip }   a flow of chips or pills, each calling
--                                  onPress(its index); alts[i] the other words chip i may show (sized for the widest)
--   PanelControls.headed(ui, parent, heading, labels, onPress, alts?) -> { Chip }   a heading left and pills right on
--                                  one row (MUSIC's TRACKS with SKIP and PAUSE); under the heading when they don't fit
--   PanelControls.setting(ui, chip, on), PanelControls.action(ui, chip, on)   a setting selected or not; a pill lit or
--                                  at rest
--   PanelControls.choice(ui, parent, labels, onChoose) -> Choice   the VENUE chip row (item 10): settings, one chosen;
--                                  a press (or choice.choose(i)) chooses it and calls onChoose(i)
--   PanelControls.title(ui, parent, text, px) -> TextLabel   a title at px (the Panel's RailTitleTextSize or
--                                  PaneTitleTextSize), Primary
--   PanelControls.close(ui, parent, icons) -> Chip   the close button: a Square chip, HudIcons' plus with each stroke
--                                  turned an eighth of a turn to a cross, at its parent's right, centred on its height
--                                  (its press is the caller's)
--   PanelControls.row(ui, parent, height) -> Row   a row button `height` tall, fully round, ChipPaddingX inside, its
--                                  ring (Lit) shown only while selected; PanelControls.selectRow(ui, row, on)
--   PanelControls.list(ui, parent, opts) -> List   list rows (tracks, acts) CategoryHeight tall, RailGap apart: the
--                                  name left (cut short at its end), a tag on the right only on the chosen row with a
--                                  state (PLAYING, ON STAGE). opts: tags (every word a tag may show, measured for its
--                                  room), keep (a HudText.Keep reason for the names), repress (a press on the chosen row
--                                  reaches onSelect too), onSelect(index).
--   PanelControls.items(ui, list, items), PanelControls.choose(ui, list, index?, state?)   its rows' names, and the
--                                  chosen row with its tag
-- Every connection is in ui.scope. Types: Kind, Row, List, Choice, Item.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelControls. Mirror of studio/sky/client/PanelControls.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelUi = require("./PanelUi")
local StaffLayout = require("./StaffLayout")

local ROLE, CLASS, SIZE = N.Role, N.Class, N.Size

type HudIconsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudIcons))

local PanelControls = {}

PanelControls.Kind = table.freeze({ Setting = "Setting", Action = "Action" })
export type Kind = string

-- a list row's option: its name, the state its tag shows while it is the chosen row, and its key
export type Item = { name: string, state: string?, key: string? }
export type Row = { button: TextButton, ring: UIStroke }
type ListRow = { row: Row, name: TextLabel, tag: TextLabel, tagRoot: Frame }
export type List = {
	frame: Frame,
	rows: { ListRow },
	items: { Item },
	chosen: number?,
	keep: string?,
	reserve: number,
	repress: boolean,
	onSelect: (index: number) -> (),
}
export type Choice = { chips: { PanelUi.Chip }, index: () -> number, choose: (index: number) -> () }

local CLEAR = 1 -- a face fully clear
local ROUND = UDim.new(0.5, 0) -- a corner half the height: fully round ends
local HALF = 0.5 -- centred on the cross axis
local CROSS_TURN = 45 -- degrees: HudIcons' plus strokes turned an eighth of a turn are the close button's cross

-- a frame of rows stacked `gap` apart, as tall as they are, the next in order under parent
local function stack(ui: PanelUi.Ui, parent: Instance, gap: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = ui.nextOrder()
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, gap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	f.Parent = parent
	return f
end

function PanelControls.page(ui: PanelUi.Ui, parent: Instance): Frame
	local page = stack(ui, parent, ui.values.SectionGap)
	page.Visible = false
	return page
end

-- a one-line label LabelHeight tall, left
local function headingOf(ui: PanelUi.Ui, parent: Instance, text: string): TextLabel
	local l = ui.label(parent, text, UDim2.new(1, 0, 0, ui.values.LabelHeight), ROLE.Secondary)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.LayoutOrder = ui.nextOrder()
	return l
end

function PanelControls.group(ui: PanelUi.Ui, parent: Instance, heading: string?): Frame
	local g = stack(ui, parent, ui.values.RowGap)
	if heading ~= nil then
		headingOf(ui, g, heading)
	end
	return g
end

-- each chip's label width: the widest of its words and its alternates', measured
local function widths(ui: PanelUi.Ui, labels: { string }, alts: { { string } }?): { number }
	local out: { number } = {}
	for i, text in labels do
		local w = ui.width(text)
		local others = if alts ~= nil then alts[i] else nil
		if others ~= nil then
			for _, other in others do
				w = math.max(w, ui.width(other))
			end
		end
		out[i] = w
	end
	return out
end

-- a chip of `kind` under frame (placed by the caller), its look from the house kit
local function chipOf(ui: PanelUi.Ui, frame: Frame, text: string, kind: Kind, onPress: () -> ()): PanelUi.Chip
	local K = ui.names.ChipKind
	if kind == PanelControls.Kind.Action then
		return ui.hudChips.chip(frame, {
			text = text,
			kind = K.Footer,
			accent = ui.look.Led,
			fill = true,
			onActivated = onPress,
		})
	end
	return ui.hudChips.chip(frame, {
		text = text,
		kind = K.Chip,
		accent = ui.look.Led,
		maxWidth = ui.paneW,
		onActivated = onPress,
	})
end

-- chips placed by a flow's rects in a frame as tall as the flow, x moved by `shift`
local function placed(
	ui: PanelUi.Ui,
	parent: Instance,
	labels: { string },
	kind: Kind,
	onPress: (index: number) -> (),
	flow: StaffLayout.Flow,
	shift: number
): ({ PanelUi.Chip }, Frame)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = CLEAR
	frame.Size = UDim2.new(1, 0, 0, flow.height)
	frame.LayoutOrder = ui.nextOrder()
	local out: { PanelUi.Chip } = {}
	for i, rect in flow.rects do
		local chip = chipOf(ui, frame, labels[i], kind, function()
			onPress(i)
		end)
		chip.root.AutomaticSize = Enum.AutomaticSize.None
		chip.root.Size = UDim2.fromOffset(rect.w, rect.h)
		chip.root.Position = UDim2.fromOffset(rect.x + shift, rect.y)
		-- a label that fits by its measure is never cut short: under the panel's UIScale its text draws at a scaled
		-- size whose width can pass the scaled measure by a fraction of a px, which would ellipsize a box sized exactly
		-- to it; that fraction lies inside ChipPaddingX. Only a label wider than the column is cut short at its end.
		chip.label.TextTruncate = if rect.clipped then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
		out[i] = chip
	end
	frame.Parent = parent
	return out, frame
end

function PanelControls.chips(
	ui: PanelUi.Ui,
	parent: Instance,
	labels: { string },
	kind: Kind,
	onPress: (index: number) -> (),
	alts: { { string } }?
): { PanelUi.Chip }
	local v = ui.values
	local flow = StaffLayout.flow(widths(ui, labels, alts), ui.paneW, v.RowGap, v.ChipPaddingX, v.ChipHeight)
	return (placed(ui, parent, labels, kind, onPress, flow, 0))
end

function PanelControls.headed(
	ui: PanelUi.Ui,
	parent: Instance,
	heading: string,
	labels: { string },
	onPress: (index: number) -> (),
	alts: { { string } }?
): { PanelUi.Chip }
	local v = ui.values
	local room = ui.paneW - ui.width(heading, SIZE.Label) - v.RowGap
	local flow = StaffLayout.flow(widths(ui, labels, alts), room, v.RowGap, v.ChipPaddingX, v.ChipHeight)
	local last = flow.rects[#flow.rects]
	if last == nil or last.y > 0 or last.clipped then
		headingOf(ui, parent, heading) -- they don't fit beside it: the heading over them
		return PanelControls.chips(ui, parent, labels, PanelControls.Kind.Action, onPress, alts)
	end
	local chips, frame = placed(ui, parent, labels, PanelControls.Kind.Action, onPress, flow, 0)
	local shift = ui.paneW - (last.x + last.w) -- the pills against the right edge
	for i, rect in flow.rects do
		chips[i].root.Position = UDim2.fromOffset(rect.x + shift, rect.y)
	end
	local l = ui.label(frame, heading, UDim2.new(0, room, 1, 0), ROLE.Secondary)
	l.TextXAlignment = Enum.TextXAlignment.Left
	return chips
end

function PanelControls.setting(ui: PanelUi.Ui, chip: PanelUi.Chip, on: boolean)
	ui.hudChips.fill(chip, on)
	ui.hudChips.state(chip, if on then ui.names.State.Lit else ui.names.State.Rest, ui.fade)
end

function PanelControls.action(ui: PanelUi.Ui, chip: PanelUi.Chip, on: boolean)
	ui.hudChips.state(chip, if on then ui.names.State.Lit else ui.names.State.Rest, ui.fade)
end

function PanelControls.choice(
	ui: PanelUi.Ui,
	parent: Instance,
	labels: { string },
	onChoose: (index: number) -> ()
): Choice
	local group = PanelControls.group(ui, parent, PanelUi.WORDS.Venue)
	local index = 1
	local chips: { PanelUi.Chip }
	local function choose(i: number)
		index = i
		for at, chip in chips do
			PanelControls.setting(ui, chip, at == i)
		end
		onChoose(i)
	end
	chips = PanelControls.chips(ui, group, labels, PanelControls.Kind.Setting, choose)
	return {
		chips = chips,
		index = function(): number
			return index
		end,
		choose = choose,
	}
end

function PanelControls.title(ui: PanelUi.Ui, parent: Instance, text: string, px: number): TextLabel
	local l = ui.hud.new(CLASS.TextLabel, parent, { text = text, size = SIZE.Chip, role = ROLE.Primary })
	-- the title's own px over the chip size it is made at: HudText's one way to a size off its names
	ui.hud.scale(l, px / ui.look.ChipTextSize)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	return l
end

function PanelControls.close(ui: PanelUi.Ui, parent: Instance, icons: HudIconsApi): PanelUi.Chip
	local chip = ui.hudChips.chip(parent, { kind = ui.names.ChipKind.Square, icon = icons.Name.plus })
	chip.root.AnchorPoint = Vector2.new(1, HALF)
	chip.root.Position = UDim2.fromScale(1, HALF)
	local icon = chip.icon
	if icon == nil then
		warn("PanelControls.close: the chip drew no icon, so the close button shows no cross")
		return chip
	end
	-- each stroke turned about its own centre (both of the plus's strokes are centred on the icon's); the icon frame's
	-- own Rotation doesn't show on its strokes in Play, so the plus would stay upright
	for _, stroke in icon:GetChildren() do
		if stroke:IsA("GuiObject") then
			stroke.Rotation += CROSS_TURN
		end
	end
	return chip
end

function PanelControls.row(ui: PanelUi.Ui, parent: Instance, height: number): Row
	local b: TextButton = ui.hud.new(CLASS.TextButton, nil, { text = "" })
	b.AutoButtonColor = false
	b.BorderSizePixel = 0
	b.BackgroundColor3 = ui.look.Led
	b.BackgroundTransparency = CLEAR
	b.Size = UDim2.new(1, 0, 0, height)
	b.LayoutOrder = ui.nextOrder()
	ui.corner(b, ROUND)
	ui.pad(b, ui.values.ChipPaddingX, 0)
	local ring = ui.hud.ring(b, ui.hud.RingRole.Lit)
	ring.Enabled = false
	b.Parent = parent
	return { button = b, ring = ring }
end

function PanelControls.selectRow(ui: PanelUi.Ui, row: Row, on: boolean)
	row.ring.Enabled = on
	row.button.BackgroundTransparency = if on then ui.look.AccentFillTransparency else CLEAR
end

export type ListOptions = {
	tags: { string },
	keep: string?,
	repress: boolean?,
	onSelect: (index: number) -> (),
}

function PanelControls.list(ui: PanelUi.Ui, parent: Instance, opts: ListOptions): List
	local v = ui.values
	local widest = 0
	for _, word in opts.tags do
		widest = math.max(widest, ui.width(word, SIZE.Label))
	end
	return {
		frame = stack(ui, parent, v.RailGap),
		rows = {},
		items = {},
		chosen = nil,
		keep = opts.keep,
		reserve = widest + 2 * ui.look.TagPaddingX + v.RowGap,
		repress = opts.repress == true,
		onSelect = opts.onSelect,
	}
end

-- list row i, made on first need: its name left (room kept for the tag) and its tag right, hidden
local function listRow(ui: PanelUi.Ui, list: List, i: number): ListRow
	local made = list.rows[i]
	if made ~= nil then
		return made
	end
	local row = PanelControls.row(ui, list.frame, ui.values.CategoryHeight)
	local name = ui.hud.new(CLASS.TextLabel, row.button, { text = "", size = SIZE.Chip, keep = list.keep })
	name.Size = UDim2.new(1, -list.reserve, 1, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local tag = ui.hudChips.tag(row.button, "")
	tag.root.AnchorPoint = Vector2.new(1, HALF)
	tag.root.Position = UDim2.fromScale(1, HALF)
	tag.root.Visible = false
	ui.scope:add(row.button.Activated:Connect(function()
		if i <= #list.items and (i ~= list.chosen or list.repress) then
			list.onSelect(i)
		end
	end))
	local out: ListRow = { row = row, name = name, tag = tag.label, tagRoot = tag.root }
	list.rows[i] = out
	return out
end

function PanelControls.items(ui: PanelUi.Ui, list: List, items: { Item })
	list.items = items
	for i, item in items do
		local r = listRow(ui, list, i)
		ui.hud.text(r.name, item.name)
		r.row.button.Visible = true
	end
	for i = #items + 1, #list.rows do
		list.rows[i].row.button.Visible = false
	end
end

function PanelControls.choose(ui: PanelUi.Ui, list: List, index: number?, state: string?)
	list.chosen = index
	for i, r in list.rows do
		local on = i == index
		PanelControls.selectRow(ui, r.row, on)
		r.tagRoot.Visible = on and state ~= nil
		if on and state ~= nil then
			ui.hud.text(r.tag, state)
		end
	end
end

return table.freeze(PanelControls)
