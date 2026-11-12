--!strict
-- MixLineCardView: the hall DJ line's turn-end card on the screen (the Moments board's "Turn end" and "other set words", the
-- States board's "Skipped by a vote"; brief 61 BC-CARDS-1). It draws a MixLineView.Card as a glass plate with CornerRadius
-- corners, PanelPadding in at the sides and SectionGap at the top and bottom: the headline word at MessageTextSize with its
-- detail dim beside it at LabelTextSize (on a line of its own when they don't fit), a hairline rule over the pay lines (none
-- without one: the headline sits straight above its button), each pay line's label
-- with its value right-aligned, and the action as a full-width button: REJOIN DJ LINE in the Primary role
-- (MainButtonHeight), or the bar's DJ LINE BACK IN unavailable in the Secondary role. Its box is LeftStackRules.card's
-- from the words' estimated widths (HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate, a bound above the face's
-- advance), worked out once when it is built, so the card never changes size while it shows; only the action's words are
-- set again (the bar's clock). Sizes are reference px under the stack's UIScale; values are Kit.Display's through HudLook.
--   MixLineCardView.buttonRole(part) -> HudNames.ButtonRole   a MixLineView.Part's PartRole as the button role HudChips draws
--                                                 (Primary, Danger, else Secondary), for every button of the line's cards
--   MixLineCardView.shape(card) -> string        what a rebuild keys on: the card's lines and its action's verb and role
--   MixLineCardView.detail(card) -> string?      the headline's detail: its grades, or JOBS and the jobs' pay; each pay,
--                                                 a line's or the detail's, a MOON amount (MixNames' MoonPay words)
--   MixLineCardView.new(parent, card, order, room, send) -> Built   the card in `parent` at LayoutOrder `order`, no wider
--                                                 than `room` reference px; send(verb) when the action is pressed
--   MixLineCardView.retext(built, card)           the action's words again
--   MixLineCardView.focusTarget(built) -> GuiObject?   the action's button when it can be pressed (gamepad focus)
--   MixLineCardView.destroy(built)
-- Types: Built. ModuleScript at ReplicatedStorage.DalbitPlayer.MixLineCardView. Mirror of
-- studio/player/client/MixLineCardView.luau in the project folder.
local MixLineView = require("../DalbitMix/MixLineView")
local MixNames = require("../DalbitMix/MixNames")
local Amount = require("./Amount")
local AmountRules = require("./AmountRules")
local HudChips = require("./HudChips")
local HudLayout = require("./HudLayout")
local HudLines = require("./HudLines")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local LeftStackRules = require("./LeftStackRules")

export type Built = { frame: Frame, shape: string, action: HudChips.Chip?, usable: boolean }

local NAME =
	table.freeze({ Card = "Card", Head = "Head", Word = "Word", Detail = "Detail", Pay = "Pay", Action = "Action" })
local SHAPE_SEPARATOR = ","
local N = HudLook.Name
local PartRole = MixLineView.PartRole
local Words = MixNames.Words
local CLEAR = 1 -- a frame that only holds others
local RIGHT = 1 -- a value's AnchorPoint X and its share of its line

local MixLineCardView = {}

function MixLineCardView.shape(card: MixLineView.Card): string
	local action = card.action
	local keys: { string } =
		{ NAME.Card, tostring(#card.lines), if MixLineCardView.detail(card) ~= nil then NAME.Detail else "" }
	if action ~= nil then
		table.insert(
			keys,
			(if action.verb ~= nil then action.verb else "") .. (if action.role ~= nil then action.role else "")
		)
	end
	return table.concat(keys, SHAPE_SEPARATOR)
end

local function spacing(): LeftStackRules.CardSpacing
	return {
		PadX = HudLook.number(N.PanelPadding),
		PadY = HudLook.number(N.SectionGap),
		Gap = HudLook.number(N.RowGap),
		HeadGap = HudLook.number(N.SectionGap),
		WordHeight = 0, -- set from the word's text size once it is made
		RowHeight = HudLook.number(N.LabelHeight),
		Hairline = HudLook.number(N.Hairline),
	}
end

local function holder(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = CLEAR
	f.BorderSizePixel = 0
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.Parent = parent
	return f
end

-- words on a label (a MOON amount in them drawn by Amount)
local function label(parent: Instance, words: string, size: string, role: string): TextLabel
	local l = HudText.new("TextLabel", parent, { size = size, role = role }) :: TextLabel
	l.AutomaticSize = Enum.AutomaticSize.X
	Amount.into(l, words, { size = size :: HudNames.TextSizeName, role = role :: HudNames.TextRole })
	return l
end

-- words' estimated width at a label's text size (an amount's words, never narrower than its coin and figure)
local function estimate(words: string, l: TextLabel): number
	return HudLayout.estimateWidth(AmountRules.plain(words), l.TextSize, HudLook.number(N.TextAdvanceEstimate))
end

-- a pay as a MOON amount: +, the coin and the MOON, or MixNames' MoonPay words
local function pay(moon: number): string
	return AmountRules.amount(tostring(moon), string.format(Words.MoonPay, moon), AmountRules.Sign.Plus)
end

-- the headline's dim detail: the turn's grades, or JOBS with its pay; nil for none
function MixLineCardView.detail(card: MixLineView.Card): string?
	if card.detail ~= nil then
		return card.detail
	end
	local jobs = card.jobs
	return if jobs ~= nil then string.format(Words.LabelValue, Words.Jobs, pay(jobs)) else nil
end

function MixLineCardView.buttonRole(part: MixLineView.Part): HudNames.ButtonRole
	local Role = HudNames.ButtonRole
	if part.role == PartRole.Primary then
		return Role.Primary
	elseif part.role == PartRole.Danger then
		return Role.Danger
	end
	return Role.Secondary
end

-- the headline: the word, and its detail beside it or (split) on the line under it; returns the labels
local function head(frame: Frame, card: MixLineView.Card, words: string?): (TextLabel, TextLabel?)
	local row = holder(frame, NAME.Head, 0, 0, 0, 0)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, HudLook.number(N.SectionGap))
	list.Parent = row
	local word = label(row, card.word, HudText.Size.Message, HudText.Role.Primary)
	word.Name = NAME.Word
	word.LayoutOrder = 1
	word.Size = UDim2.fromOffset(0, word.TextSize)
	local detail: TextLabel? = nil
	if words ~= nil then
		local d = label(row, words, HudText.Size.Label, HudText.Role.Secondary)
		d.Name = NAME.Detail
		d.LayoutOrder = 2
		d.Size = UDim2.fromOffset(0, HudLook.number(N.LabelHeight))
		detail = d
	end
	return word, detail
end

-- a pay line (placed later): its label at the left, its value right-aligned; returns the row and its least width
local function payLine(frame: Frame, line: MixLineView.PayLine, h: number): (Frame, number)
	local row = holder(frame, NAME.Pay, 0, 0, 0, h)
	local name = label(row, line.label, HudText.Size.Label, HudText.Role.Primary)
	name.Size = UDim2.fromOffset(0, h)
	local words = pay(line.moon)
	local value = label(row, words, HudText.Size.Label, HudText.Role.Primary)
	value.Size = UDim2.fromOffset(0, h)
	value.AnchorPoint = Vector2.new(RIGHT, 0)
	value.Position = UDim2.fromScale(RIGHT, 0)
	return row, estimate(line.label, name) + HudLook.number(N.SectionGap) + estimate(words, value)
end

-- the action (placed later) as a full-width button in a holder of its own: the Footer kind takes its parent's width
local function action(frame: Frame, part: MixLineView.Part, send: (verb: string) -> ()): (Frame, HudChips.Chip)
	local verb = part.verb
	local slot = holder(frame, NAME.Action, 0, 0, 0, 0)
	local chip = HudChips.chip(slot, {
		text = part.text,
		kind = HudNames.ChipKind.Footer,
		role = MixLineCardView.buttonRole(part),
		state = if verb ~= nil then HudNames.State.Lit else HudNames.State.Unavailable,
		size = HudText.Size.Label,
		onActivated = function()
			if verb ~= nil then
				send(verb)
			end
		end,
	})
	return slot, chip
end

-- the card's parts placed down from its top in the box LeftStackRules.card gives
function MixLineCardView.new(
	parent: Instance,
	card: MixLineView.Card,
	order: number,
	room: number,
	send: (verb: string) -> ()
): Built
	local frame = Instance.new("Frame")
	frame.Name = NAME.Card
	frame.LayoutOrder = order
	HudText.plate(frame, HudText.PlateRole.Panel)
	HudLook.corner(frame, HudLook.number(N.CornerRadius))
	local C = spacing()
	local detailWords = MixLineCardView.detail(card)
	local word, detail = head(frame, card, detailWords)
	C.WordHeight = word.TextSize
	local headWidths = { estimate(card.word, word) }
	if detail ~= nil and detailWords ~= nil then
		table.insert(headWidths, estimate(detailWords, detail))
	end
	local rows: { Frame }, pays: { number } = {}, {}
	for i, line in card.lines do
		rows[i], pays[i] = payLine(frame, line, C.RowHeight)
	end
	local slot: Frame?, chip: HudChips.Chip?, size: LeftStackRules.Size? = nil, nil, nil
	local part = card.action
	if part ~= nil then
		slot, chip = action(frame, part, send)
		local c = chip :: HudChips.Chip
		size = {
			w = estimate(c.label.Text, c.label) + 2 * HudLook.number(N.ChipPaddingX),
			h = HudLook.role(c.role).height,
		}
	end
	local box = LeftStackRules.card(C, headWidths, pays, size, room)
	local inner = box.w - 2 * C.PadX
	local headRow = word.Parent :: Frame
	headRow.Position = UDim2.fromOffset(C.PadX, C.PadY)
	headRow.Size = UDim2.fromOffset(inner, C.WordHeight)
	local y = C.PadY + C.WordHeight
	if box.split and detail ~= nil then
		detail.Parent = frame
		detail.Position = UDim2.fromOffset(C.PadX, y + C.Gap)
		y += C.Gap + C.RowHeight
	end
	if box.rule then
		local rule = HudLines.rule(frame)
		rule.Position = UDim2.fromOffset(C.PadX, y + C.Gap)
		rule.Size = UDim2.fromOffset(inner, C.Hairline)
		y += C.Gap + C.Hairline
	end
	for _, row in rows do
		y += C.Gap
		row.Position = UDim2.fromOffset(C.PadX, y)
		row.Size = UDim2.fromOffset(inner, C.RowHeight)
		y += C.RowHeight
	end
	if slot ~= nil and size ~= nil then
		slot.Position = UDim2.fromOffset(C.PadX, y + C.Gap)
		slot.Size = UDim2.fromOffset(inner, size.h)
	end
	frame.Size = UDim2.fromOffset(box.w, box.h)
	frame.Parent = parent
	return {
		frame = frame,
		shape = MixLineCardView.shape(card),
		action = chip,
		usable = part ~= nil and part.verb ~= nil,
	}
end

function MixLineCardView.retext(built: Built, card: MixLineView.Card)
	local chip, part = built.action, card.action
	if chip ~= nil and part ~= nil then
		HudChips.text(chip, part.text)
	end
end

function MixLineCardView.focusTarget(built: Built): GuiObject?
	local chip = built.action
	return if chip ~= nil and built.usable then chip.root else nil
end

function MixLineCardView.destroy(built: Built)
	if built.action ~= nil then
		HudChips.destroy(built.action)
	end
	built.frame:Destroy()
end

return table.freeze(MixLineCardView)
