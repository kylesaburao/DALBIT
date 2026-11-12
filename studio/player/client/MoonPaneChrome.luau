--!strict
-- The MOON item pane's frame parts (README section 30; BC-MOON-4 and 5; the boards Shop, PhoneItem, PhoneEquip,
-- PhoneViewPass, PhoneConfirm, PhoneGift, PhoneGiftConfirm and Tablet): what MoonPane draws round its rows. Sizes are
-- Kit.MoonPanel's and Kit.Display's by name (draw.V, draw.D); every word a Kit.MoonPanel word on a MoonType tier through
-- MoonLook.text. The sizes and the rules are MoonPaneCompact's and MoonPaneView's (pure).
--   MoonPaneChrome.overlay(look, draw, frame, opts) -> Overlay   on the preview `frame`: the views' track (opts.labels,
--       more than one; opts.onView(index) on a pick), NEW (opts.isNew), the hint (MoonPaneView.hint: DRAG TO TURN, or
--       on a gamepad (opts.pad) RS TURN and Y ON ME OR ON SHOW, each cap a HudChips.key) and, compact with opts.back,
--       BACK (TERTIARY). Wide: the track at the top left, NEW at the top right, the hint at the bottom left. Compact
--       (opts.compact): BACK at the top left and the track at the top right, RowGap in; the hint at the bottom right
--       and NEW at the bottom left. overlay.track (HudTracks.Track?), overlay.back (GuiObject?), overlay.setPad(on)
--       (the hint for the last input)
--   MoonPaneChrome.itemRow(look, draw, parent, item, price?)   the compact item's row (CompactItemRowHeight): the name
--       (ITEM), its slot (TAG) or GIFT FROM tag and its line (BODY, cut short at its end) at the left; the price (PRICE,
--       Dim when price.dim) and its right words (BODY) at the right
--   MoonPaneChrome.cells(look, draw, parent, height) -> Frame   a row `height` tall across `parent` for equal cells,
--       RowGap apart; the caller sizes each child with cellSize
--   MoonPaneChrome.cellSize(count, gap, height) -> UDim2   one of `count` equal cells `gap` apart (MoonPaneCompact.cell)
--   MoonPaneChrome.actionRow(look, draw, parent, parts, rowW, chip, say) -> Frame   the compact item's action row (a cells
--       row's parts, MoonPaneRules.Row): MoonPaneCompact.cellCount equal cells across rowW px, RowGap apart, each part in
--       its own: buttons alone fill their cell (shared equally, by Scale); words (a label at the left, cut short at its end, or a
--       status at the right, TAG) beside its buttons at the right, each MoonPaneCompact.part's width, wrapped in the row
--       where one line won't hold them and cut short (said once by `say`) where the wrapped lines still don't fit.
--       chip(holder, b, i, width) draws a button (the pane's, which presses it) and returns it; the row is its tallest
--       cell's height
--   MoonPaneChrome.mini(look, draw, parent, item, priceWords?, list, back?) -> (Frame, GuiObject?)   GIFT TO's mini item
--       row (PhoneGift, TargetHeight): BACK (with back; returned second), the thumb frame (GiftThumb square; the caller
--       mounts the item's still picture in it; returned first), the name (ITEM) and the price (VALUE at Rest), and at the
--       right GIFT TO's heading (TAG) with WAITING after it while the list is asked for
--   MoonPaneChrome.grid(look, draw, parent, rowH) -> Frame   GIFT TO's recipients, GiftColumns across GiftColumnGap
--       apart, RowGap between rows, each cell rowH tall
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonPaneChrome. Mirror of studio/player/client/MoonPaneChrome.luau in
-- the project folder.
local AmountRules = require("./AmountRules")
local ButtonRoles = require("./ButtonRoles")
local HudChips = require("./HudChips")
local HudLayout = require("./HudLayout")
local HudText = require("./HudText")
local HudNames = require("./HudNames")
local HudTracks = require("./HudTracks")
local MoonLook = require("./MoonLook")
local MoonPaneCompact = require("./MoonPaneCompact")
local MoonPaneRules = require("./MoonPaneRules")
local MoonPaneView = require("./MoonPaneView")
local MoonType = require("./MoonType")

export type OverlayOptions = {
	labels: { string },
	onView: (index: number) -> (),
	isNew: boolean,
	compact: boolean,
	pad: boolean,
	back: (() -> ())?,
}
export type Overlay = { track: HudTracks.Track?, back: GuiObject?, setPad: (on: boolean) -> () }
-- the pane's button maker for the action row: b in `holder` (its LayoutOrder i) `width` px wide
export type Chip = (holder: Frame, b: MoonPaneRules.Button, i: number, width: number) -> GuiObject
-- the pane's once-per-reason warning (SayOnce.Say): reason, message
export type Say = (reason: string, message: string) -> ()

local TIER, STRENGTH = MoonType.Tier, MoonType.Strength
local MODULE = "MoonPaneChrome: "
local CUT = "ActionWordsCut" -- the warning's reason: words cut short in an action cell
local TEXT_SIZE = "TextSize" -- a size name's Kit.Display key ends so (HudText's sizes: ChipTextSize, LabelTextSize)
local CLEAR = 1
local TOP_LEFT, TOP_RIGHT = Vector2.new(0, 0), Vector2.new(1, 0)
local BOTTOM_LEFT, BOTTOM_RIGHT = Vector2.new(0, 1), Vector2.new(1, 1)

local MoonPaneChrome = {}

local function clearFrame(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	return f
end

-- `inst` at a corner of its parent, `inset` px in from both its edges
local function corner(inst: GuiObject, at: Vector2, inset: number)
	inst.AnchorPoint = at
	inst.Position = UDim2.new(at.X, if at.X == 0 then inset else -inset, at.Y, if at.Y == 0 then inset else -inset)
end

-- a horizontal list in `f`, its items centred down it
local function across(look: MoonLook.Look, f: GuiObject, gap: number): UIListLayout
	local list = look.list(f, gap, true)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	return list
end

-- a frame that grows to fill what its row leaves (UIFlexItem Fill), clipping what runs past it
local function filling(): Frame
	local f = clearFrame()
	f.Size = UDim2.fromScale(0, 1)
	f.ClipsDescendants = true
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = f
	return f
end

-- BACK: a TERTIARY chip
local function backChip(parent: Instance?, words: string, back: () -> ()): GuiObject
	return HudChips.chip(parent, { text = words, role = HudNames.ButtonRole.Tertiary, onActivated = back }).root
end

function MoonPaneChrome.overlay(look: MoonLook.Look, draw: MoonLook.Draw, frame: Frame, opts: OverlayOptions): Overlay
	local V, D = draw.V, draw.D
	local inset = D.RowGap
	local hint: Frame? = nil
	-- the hint drawn anew for the last input, in its corner
	local function setPad(on: boolean)
		if hint ~= nil then
			hint:Destroy()
		end
		local made = clearFrame()
		made.AutomaticSize = Enum.AutomaticSize.XY
		across(look, made, D.RowGap)
		for _, part in MoonPaneView.hint(on, opts.labels, V) do
			local cap = part.cap
			if cap ~= nil then
				look.place(HudChips.key(nil, cap).root, made)
			end
			look.place(look.text(nil, TIER.Body, part.words), made)
		end
		corner(made, if opts.compact then BOTTOM_RIGHT else BOTTOM_LEFT, inset)
		made.Parent = frame
		hint = made
	end
	local out: Overlay = { track = nil, back = nil, setPad = setPad }
	if #opts.labels > 1 then
		local track = look.track(frame, opts.labels, { selected = 1, onSelect = opts.onView })
		corner(track.root, if opts.compact then TOP_RIGHT else TOP_LEFT, inset)
		out.track = track
	end
	local back = opts.back
	if opts.compact and back ~= nil then
		local chip = backChip(frame, V.Back, back)
		corner(chip, TOP_LEFT, inset)
		out.back = chip
	end
	if opts.isNew then
		local pill = HudChips.pill(frame, { text = V.New, size = HudNames.PillSize.Small })
		corner(pill.root, if opts.compact then BOTTOM_LEFT else TOP_RIGHT, inset)
	end
	setPad(opts.pad)
	return out
end

function MoonPaneChrome.itemRow(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	parent: Instance,
	item: MoonPaneRules.PaneItem,
	price: MoonPaneRules.PriceRow?
)
	local V, D = draw.V, draw.D
	local f = look.row(parent, V.CompactItemRowHeight)
	across(look, f, D.SectionGap)
	local left = filling()
	left.LayoutOrder = 1
	across(look, left, D.RowGap)
	look.place(look.text(nil, TIER.Item, item.name), left)
	local from = item.from
	if from ~= nil then
		look.tag(left, from, look.nameKeep)
	else
		look.place(look.text(nil, TIER.Tag, item.slotWord), left)
	end
	if item.line ~= nil then
		local line = look.text(nil, TIER.Body, item.line)
		line.AutomaticSize = Enum.AutomaticSize.None
		line.Size = UDim2.fromScale(0, 1)
		line.TextTruncate = Enum.TextTruncate.AtEnd
		local grow = Instance.new("UIFlexItem")
		grow.FlexMode = Enum.UIFlexMode.Fill
		grow.Parent = line
		look.place(line, left)
	end
	left.Parent = f
	if price == nil then
		return
	end
	local right = clearFrame()
	right.LayoutOrder = 2
	right.AutomaticSize = Enum.AutomaticSize.X
	right.Size = UDim2.fromScale(0, 1)
	across(look, right, D.RowGap)
	look.place(look.text(nil, TIER.Price, price.words, { strength = if price.dim then STRENGTH.Dim else nil }), right)
	if price.right ~= nil then
		look.place(look.text(nil, TIER.Body, price.right), right)
	end
	right.Parent = f
end

function MoonPaneChrome.cellSize(count: number, gap: number, height: number): UDim2
	local scale, offset = MoonPaneCompact.cell(count, gap)
	return UDim2.new(scale, offset, 0, height)
end

function MoonPaneChrome.cells(look: MoonLook.Look, draw: MoonLook.Draw, parent: Instance, height: number): Frame
	local f = look.row(parent, height)
	across(look, f, draw.D.RowGap)
	return f
end

-- a text's estimated width at a size name's px (HudLayout; a MOON amount by its words, AmountRules.plain)
local function estimate(D: any, text: string, size: string): number
	return HudLayout.estimateWidth(AmountRules.plain(text), D[size .. TEXT_SIZE], D.TextAdvanceEstimate)
end

-- a part's sizes for MoonPaneCompact.part: its first button's width and words' room, its words' own width, its button's
-- height and a line of its words
local function partSizes(draw: MoonLook.Draw, part: MoonPaneRules.Row, tier: MoonType.Tier): MoonPaneCompact.PartSizes
	local D, V = draw.D, draw.V
	local first = part.buttons[1]
	local text = if part.label ~= nil then part.label else part.status
	local size = MoonType.look(tier).size
	return {
		want = if first ~= nil then MoonPaneView.buttonWidth(first, V, D) else 0,
		least = if first ~= nil then estimate(D, first.words, HudText.Size.Chip) + 2 * D.ChipPaddingX else 0,
		words = if text ~= nil then estimate(D, text, size) else 0,
		rowH = if first ~= nil then D[ButtonRoles.attr(first.role, ButtonRoles.Token.Height)] else D.LabelHeight,
		lineH = D[size .. TEXT_SIZE] * D.LineHeight,
	}
end

-- one part in its cell `cellW` wide (MoonPaneCompact.part); its height. Words that don't fit the row, even wrapped, are
-- cut short at their end and said once (`say`)
local function actionPart(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	cell: Frame,
	part: MoonPaneRules.Row,
	cellW: number,
	chip: Chip,
	say: Say
): number
	local D = draw.D
	local isLabel = part.label ~= nil
	local tier: MoonType.Tier = if isLabel then part.tier else TIER.Tag
	local fit = MoonPaneCompact.part(cellW, partSizes(draw, part, tier), part, D.RowGap)
	local wordsW, buttonW = fit.words, fit.button
	local h = D.LabelHeight
	local holder = clearFrame()
	holder.AnchorPoint, holder.Position = TOP_RIGHT, UDim2.fromScale(1, 0)
	holder.Size = UDim2.fromScale(0, 1)
	holder.AutomaticSize = Enum.AutomaticSize.X
	across(look, holder, D.RowGap).HorizontalAlignment = Enum.HorizontalAlignment.Right
	holder.Parent = cell
	local alone = part.label == nil and part.status == nil
	local each = (buttonW - (#part.buttons - 1) * D.RowGap) / math.max(1, #part.buttons)
	for i, b in part.buttons do
		local made = chip(holder, b, i, each)
		h = math.max(h, made.Size.Y.Offset)
		if alone then
			-- buttons alone take equal shares of the cell by Scale, so they follow the cell's width as it is laid out
			made.Size = MoonPaneChrome.cellSize(#part.buttons, D.RowGap, made.Size.Y.Offset)
		end
	end
	if alone then
		holder.AutomaticSize = Enum.AutomaticSize.None
		holder.Size = UDim2.fromScale(1, 1)
	end
	local words = if part.label ~= nil then part.label else part.status
	if words ~= nil and not fit.fits then
		say(
			CUT,
			MODULE
				.. words
				.. " is cut short in its action cell: "
				.. math.floor(wordsW)
				.. " px left beside its button"
		)
	end
	if words ~= nil and wordsW > 0 then
		local t = look.text(cell, tier, words, {
			strength = if isLabel then part.strength else nil,
		})
		t.AutomaticSize = Enum.AutomaticSize.None
		t.Size = UDim2.new(0, wordsW, 1, 0)
		t.AnchorPoint = if isLabel then TOP_LEFT else TOP_RIGHT
		t.Position = UDim2.fromScale(if isLabel then 0 else 1, 0)
		t.TextXAlignment = if isLabel then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
		t.TextWrapped = fit.lines > 1
		t.TextTruncate = Enum.TextTruncate.AtEnd
	end
	return h
end

function MoonPaneChrome.actionRow(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	parent: Instance,
	parts: { MoonPaneRules.Row },
	rowW: number,
	chip: Chip,
	say: Say
): Frame
	local D, V = draw.D, draw.V
	local count = MoonPaneCompact.cellCount(#parts, V)
	local scale, offset = MoonPaneCompact.cell(count, D.RowGap)
	local f = MoonPaneChrome.cells(look, draw, parent, 0)
	local h = 0
	local cells: { Frame } = {}
	for i, part in parts do
		local cell = clearFrame()
		cell.LayoutOrder = i
		cell.Parent = f
		h = math.max(h, actionPart(look, draw, cell, part, rowW * scale + offset, chip, say))
		table.insert(cells, cell)
	end
	for _, cell in cells do
		cell.Size = MoonPaneChrome.cellSize(count, D.RowGap, h)
	end
	f.Size = UDim2.new(1, 0, 0, h)
	return f
end

function MoonPaneChrome.mini(
	look: MoonLook.Look,
	draw: MoonLook.Draw,
	parent: Instance,
	item: MoonPaneRules.PaneItem,
	priceWords: string?,
	list: MoonPaneRules.List,
	back: (() -> ())?
): (Frame, GuiObject?)
	local V, D = draw.V, draw.D
	local f = look.row(parent, D.TargetHeight)
	across(look, f, D.SectionGap)
	local left = filling()
	left.LayoutOrder = 1
	across(look, left, D.RowGap)
	local backButton: GuiObject? = nil
	if back ~= nil then
		backButton = backChip(nil, V.Back, back)
		look.place(backButton :: GuiObject, left)
	end
	local thumb = clearFrame()
	thumb.Size = UDim2.fromOffset(V.GiftThumb, V.GiftThumb)
	look.corner(thumb, look.cardCorner)
	look.place(thumb, left)
	look.place(look.text(nil, TIER.Item, item.name), left)
	if priceWords ~= nil then
		look.place(look.text(nil, TIER.Value, priceWords, { strength = STRENGTH.Rest }), left)
	end
	left.Parent = f
	local right = clearFrame()
	right.LayoutOrder = 2
	right.AutomaticSize = Enum.AutomaticSize.X
	right.Size = UDim2.fromScale(0, 1)
	across(look, right, D.RowGap)
	look.place(look.text(nil, TIER.Tag, list.heading), right)
	if list.empty ~= nil then
		look.place(look.text(nil, TIER.Tag, list.empty), right)
	end
	right.Parent = f
	return thumb, backButton
end

function MoonPaneChrome.grid(look: MoonLook.Look, draw: MoonLook.Draw, parent: Instance, rowH: number): Frame
	local V, D = draw.V, draw.D
	local f = clearFrame()
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellPadding = UDim2.fromOffset(V.GiftColumnGap, D.RowGap)
	grid.CellSize = MoonPaneChrome.cellSize(V.GiftColumns, V.GiftColumnGap, rowH)
	grid.Parent = f
	look.place(f, parent)
	return f
end

return table.freeze(MoonPaneChrome)
