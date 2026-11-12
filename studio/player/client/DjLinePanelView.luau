--!strict
-- DjLinePanelView: the DJ LINE panel on the screen (brief 61 items 159 and 165; docs/detail-notes/61/dj-ui/DjLine.dc.html and
-- PhoneDjLine.dc.html). It draws MixLinePanel.model's rows where MixLinePanelLayout.panel puts them: one glass plate
-- (HudText.plate Panel, CornerRadius corners, its edge line outside the frame) under a UIScale of the panel's scale, the
-- heading DJ LINE at LabelTextSize, each text part at its tier's size (Title MessageTextSize, Item ChipTextSize, Label and
-- Hint LabelTextSize; Hint in the Secondary text role, the rest Primary), each button a HudChips Footer in its role
-- (PRIMARY Primary, SECONDARY Secondary, DANGER Danger, CANCEL the Cancel kind, SPEND SpendRing, the solid spend SpendMain,
-- Robux RobuxRing) with its price after its words (MixNames.Words.PricedButton), at Rest while it can be pressed and
-- Unavailable otherwise, and the rule a HudLines rule. A press calls deps.press(row, part). The parts are built again only
-- when the rows' shape changes (their ids, forms, kinds, roles and whether each button can be pressed, and the layout's
-- size); otherwise only the words change, so a clock ticking never replaces a button under a press. Sizes are reference px
-- under the UIScale; every look value is Kit.Display's through HudLook and HudText.
--   DjLinePanelView.new(parent, deps) -> View   deps.press(row, part): a button was pressed
--   view.frame                                   the plate (its box is what the caller publishes as the panel's EdgeBox)
--   view.render(rows, panel, rect, scale)        draw `rows` (MixLinePanel.Row) laid out as `panel` (MixLinePanelLayout.Panel)
--                                                at `rect` (screen px, the box with its edge line) under UIScale `scale`
--   view.pending(row, part)                      that button's edge pulses while its press waits (HudChips.pending); nil
--                                                row ends it
--   view.button(row, part) -> GuiObject?         a drawn button (the gamepad's focus)
--   view.destroy()
--   DjLinePanelView.display() -> MixLinePanelLayout.Display   Kit.Display's spacing and sizes the layout reads
--   DjLinePanelView.measure(text, size) -> number   a text's estimated width at `size` px (HudLayout.estimateWidth at
--                                                Kit.Display.TextAdvanceEstimate, a bound above the face's advance)
-- Types: View, Deps. ModuleScript at ReplicatedStorage.DalbitPlayer.DjLinePanelView. Mirror of
-- studio/player/client/DjLinePanelView.luau in the project folder.
local MixLinePanel = require("../DalbitMix/MixLinePanel")
local MixLinePanelLayout = require("../DalbitMix/MixLinePanelLayout")
local MixNames = require("../DalbitMix/MixNames")
local Kit = require("../DalbitShared/Kit")
local HudChips = require("./HudChips")
local HudLayout = require("./HudLayout")
local HudLines = require("./HudLines")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")

export type Deps = { press: (row: number, part: number) -> () }
export type View = {
	frame: Frame,
	render: (
		rows: { MixLinePanel.Row },
		panel: MixLinePanelLayout.Panel,
		rect: MixLinePanelLayout.Rect,
		scale: number
	) -> (),
	pending: (row: number?, part: number?) -> (),
	button: (row: number, part: number) -> GuiObject?,
	destroy: () -> (),
}

local NAME = table.freeze({ Panel = "DjLinePanel", Part = "Part", Heading = "Heading", Rule = "Rule" })
local PartRole, Tier = MixLinePanel.PartRole, MixLinePanel.Tier
local Kind, Align = MixLinePanelLayout.Kind, MixLinePanelLayout.Align
local Role, ChipKind, State = HudNames.ButtonRole, HudNames.ChipKind, HudNames.State
local N = HudLook.Name
local SEPARATOR = ","
local KEY_FORMAT = "%d:%d" -- a part's key: its row and its index in the row
local BUTTON_ROLE: { [string]: HudNames.ButtonRole } = table.freeze({
	[PartRole.Primary] = Role.Primary,
	[PartRole.Secondary] = Role.Secondary,
	[PartRole.Danger] = Role.Danger,
	[PartRole.Spend] = Role.SpendRing,
	[PartRole.SpendMain] = Role.SpendMain,
	[PartRole.Robux] = Role.RobuxRing,
})
local TEXT_SIZE: { [string]: string } = table.freeze({
	[Tier.Title] = HudText.Size.Message,
	[Tier.Item] = HudText.Size.Chip,
	[Tier.Label] = HudText.Size.Label,
	[Tier.Hint] = HudText.Size.Label,
})
local X_ALIGN: { [string]: Enum.TextXAlignment } = table.freeze({
	[Align.Left] = Enum.TextXAlignment.Left,
	[Align.Right] = Enum.TextXAlignment.Right,
	[Align.Centre] = Enum.TextXAlignment.Center,
})

local DjLinePanelView = {}

function DjLinePanelView.display(): MixLinePanelLayout.Display
	local D = Kit.Display
	return {
		Unit = D.Unit,
		ReferenceHeight = D.ReferenceHeight,
		MaxScale = D.MaxScale,
		ScreenMargin = D.ScreenMargin,
		ButtonGap = D.ButtonGap,
		PanelPadding = D.PanelPadding,
		SectionGap = D.SectionGap,
		RowGap = D.RowGap,
		ChipPaddingX = D.ChipPaddingX,
		PillLargePaddingX = D.PillLargePaddingX,
		Hairline = D.Hairline,
		RingWidth = D.RingWidth,
		LabelHeight = D.LabelHeight,
		TargetHeight = D.TargetHeight,
		MainButtonHeight = D.MainButtonHeight,
		TargetSpacing = D.TargetSpacing,
		LabelTextSize = D.LabelTextSize,
		ChipTextSize = D.ChipTextSize,
		MessageTextSize = D.MessageTextSize,
	}
end

function DjLinePanelView.measure(text: string, size: number): number
	return HudLayout.estimateWidth(text, size, Kit.Display.TextAdvanceEstimate)
end

local function keyOf(row: number, part: number): string
	return string.format(KEY_FORMAT, row, part)
end

-- a button's words: its own, with its price after them
local function wordsOf(part: MixLinePanel.Part): string
	return if part.price ~= nil then string.format(MixNames.Words.PricedButton, part.text, part.price) else part.text
end

local function textRole(part: MixLinePanel.Part): string
	return if part.tier == Tier.Hint then HudText.Role.Secondary else HudText.Role.Primary
end

-- what a rebuild keys on: the rows' ids, forms and parts (kinds, roles, live), and the layout's box
local function shapeOf(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel): string
	local keys: { string } = { tostring(panel.w), tostring(panel.h), tostring(#panel.parts) }
	for _, row in rows do
		table.insert(keys, row.id .. row.form)
		for _, part in row.parts do
			table.insert(keys, part.kind .. (part.role or "") .. tostring(part.enabled) .. part.tier)
		end
	end
	return table.concat(keys, SEPARATOR)
end

local function place(g: GuiObject, rect: MixLinePanelLayout.Rect, inset: number)
	g.Position = UDim2.fromOffset(rect.x - inset, rect.y - inset)
	g.Size = UDim2.fromOffset(rect.w, rect.h)
end

function DjLinePanelView.new(parent: Instance, deps: Deps): View
	local frame = Instance.new("Frame")
	frame.Name = NAME.Panel
	frame.Visible = false
	HudText.plate(frame, HudText.PlateRole.Panel)
	HudLook.corner(frame, HudLook.number(N.CornerRadius))
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	frame.Parent = parent
	local inset = HudLook.number(N.RingWidth) -- the edge line stands outside the frame
	local labels: { [string]: TextLabel } = {}
	local chips: { [string]: HudChips.Chip } = {}
	local drawn: { Instance } = {}
	local shape = ""
	local stopPending: (() -> ())? = nil

	local function clear()
		if stopPending ~= nil then
			stopPending()
			stopPending = nil
		end
		for _, chip in chips do
			HudChips.destroy(chip)
		end
		for _, inst in drawn do
			inst:Destroy()
		end
		labels, chips, drawn = {}, {}, {}
	end

	local function newLabel(words: string, size: string, role: string, rect: MixLinePanelLayout.Rect, align: string)
		local label = HudText.new("TextLabel", frame, { text = words, size = size, role = role }) :: TextLabel
		label.Name = NAME.Part
		label.TextXAlignment = X_ALIGN[align]
		place(label, rect, inset)
		table.insert(drawn, label)
		return label
	end

	local function newButton(
		rowIndex: number,
		partIndex: number,
		part: MixLinePanel.Part,
		rect: MixLinePanelLayout.Rect
	)
		local holder = Instance.new("Frame")
		holder.Name = NAME.Part
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0
		place(holder, rect, inset)
		holder.Parent = frame
		table.insert(drawn, holder)
		local cancel = part.role == PartRole.Cancel
		local chip = HudChips.chip(holder, {
			text = wordsOf(part),
			kind = if cancel then ChipKind.Cancel else ChipKind.Footer,
			role = if cancel then nil else BUTTON_ROLE[part.role or PartRole.Secondary],
			state = if part.enabled then State.Rest else State.Unavailable,
			size = HudText.Size.Label,
			height = rect.h,
			onActivated = function()
				deps.press(rowIndex, partIndex)
			end,
		})
		chips[keyOf(rowIndex, partIndex)] = chip
	end

	local function build(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel)
		clear()
		for _, p in panel.parts do
			local rowIndex, partIndex = p.row, p.part
			if p.kind == Kind.Rule then
				local rule = HudLines.rule(frame)
				rule.Name = NAME.Rule
				place(rule, p.rect, inset)
				table.insert(drawn, rule)
			elseif p.kind == Kind.Heading then
				local heading =
					newLabel(MixNames.Words.DjLine, HudText.Size.Label, HudText.Role.Primary, p.rect, p.align)
				heading.Name = NAME.Heading
			elseif rowIndex ~= nil and partIndex ~= nil then
				local part = rows[rowIndex].parts[partIndex]
				if p.kind == Kind.Button then
					newButton(rowIndex, partIndex, part, p.rect)
				else
					-- a phone's value stepped down to the label tier (MixLinePanelLayout) draws at LabelTextSize
					local size = if p.size == Kit.Display.LabelTextSize
						then HudText.Size.Label
						else TEXT_SIZE[part.tier]
					labels[keyOf(rowIndex, partIndex)] = newLabel(part.text, size, textRole(part), p.rect, p.align)
				end
			end
		end
	end

	-- the words again, each part where the layout puts it
	local function retext(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel)
		for _, p in panel.parts do
			local rowIndex, partIndex = p.row, p.part
			if rowIndex ~= nil and partIndex ~= nil then
				local part = rows[rowIndex].parts[partIndex]
				local key = keyOf(rowIndex, partIndex)
				local label: TextLabel?, chip: HudChips.Chip? = labels[key], chips[key]
				if label ~= nil then
					HudText.text(label, part.text)
					place(label, p.rect, inset)
				elseif chip ~= nil then
					HudChips.text(chip, wordsOf(part))
				end
			end
		end
	end

	local view = {} :: View
	view.frame = frame
	function view.render(rows, panel, rect, s)
		scale.Scale = s
		frame.Position = UDim2.fromOffset(rect.x + inset * s, rect.y + inset * s)
		frame.Size = UDim2.fromOffset(panel.w - 2 * inset, panel.h - 2 * inset)
		local wanted = shapeOf(rows, panel)
		if wanted ~= shape then
			shape = wanted
			build(rows, panel)
		else
			retext(rows, panel)
		end
	end
	function view.pending(row, part)
		if stopPending ~= nil then
			stopPending()
			stopPending = nil
		end
		if row == nil or part == nil then
			return
		end
		local chip = chips[keyOf(row, part)]
		if chip ~= nil then
			stopPending = HudChips.pending(chip, false)
		end
	end
	function view.button(row, part)
		local chip = chips[keyOf(row, part)]
		return if chip ~= nil then chip.root else nil
	end
	function view.destroy()
		clear()
		frame:Destroy()
	end
	return view
end

return table.freeze(DjLinePanelView)
