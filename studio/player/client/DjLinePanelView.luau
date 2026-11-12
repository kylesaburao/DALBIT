--!strict
-- DjLinePanelView: the DJ LINE panel on the screen (brief 61 items 159, 165, 177 and 179; docs/detail-notes/61/dj-ui/
-- DjLine.dc.html and PhoneDjLine.dc.html, on the components of docs/ui-spec/moonlight-hud/components.md). It composes the
-- house components where MixLinePanelLayout.panel puts them, on one glass plate (HudText.plate Panel, CornerRadius corners,
-- its edge line outside the plate) under a UIScale of the panel's scale:
--   - the heading DJ LINE, a HudType Label on the Title tier, and every text part a Label on its tier (Item the Value
--     tier, or Heading where the layout stepped it down to LabelTextSize; Label the Heading tier; Hint the Meta tier);
--   - every MOON amount a HudAmount (the coin and its figure) on the Value tier, or Heading for a Label one;
--   - every row of buttons a HudActionStack (Wide: one One row a button; Halves: one Pair row, keep left, commit right),
--     each a HudButton in its role (PRIMARY Primary, SECONDARY and CANCEL Secondary, DANGER Danger, SPEND Spend, the solid
--     spend Spend `main`, Robux Robux) with its price on the button (a MOON Amount, or R$ and its number), at Rest while it
--     can be pressed, Unavailable otherwise, and Pending while its press waits;
--   - the rule a HudLines rule.
-- A press calls deps.press(row, part). The parts are built again only when the rows' shape changes (their ids, forms and
-- parts' kinds, and the layout's size); otherwise the components' specs change in place, so a clock ticking never
-- replaces a button under a press. Sizes are reference px under the UIScale; every look value is Kit.Display's through
-- the components.
--   DjLinePanelView.new(parent, deps) -> View   deps.press(row, part): a button was pressed
--   view.frame                                   the plate (its box is what the caller publishes as the panel's EdgeBox)
--   view.render(rows, panel, rect, scale)        draw `rows` (MixLinePanel.Row) laid out as `panel` (MixLinePanelLayout.Panel)
--                                                at `rect` (screen px, the drawn box with its edge line) under UIScale `scale`
--   view.pending(row, part)                      that button shows Pending while its press waits; nil row ends it
--   view.button(row, part) -> GuiObject?         a drawn button (the gamepad's focus)
--   view.destroy()
--   DjLinePanelView.display() -> MixLinePanelLayout.Display   Kit.Display's spacing and sizes the layout reads
--   DjLinePanelView.measure                      the layout's Measure: words by HudFontMetrics in capitals, a MOON amount
--                                                by HudAmountRules.width as HudAmount draws it
-- Types: View, Deps. ModuleScript at ReplicatedStorage.DalbitPlayer.DjLinePanelView. Mirror of
-- studio/player/client/DjLinePanelView.luau in the project folder.
local MixLinePanel = require("../DalbitMix/MixLinePanel")
local MixLinePanelLayout = require("../DalbitMix/MixLinePanelLayout")
local MixNames = require("../DalbitMix/MixNames")
local Kit = require("../DalbitShared/Kit")
local Fusion = require("../Packages/Fusion")
local Amount = require("./Amount")
local HudActionStack = require("./HudActionStack")
local HudAmount = require("./HudAmount")
local HudAmountRules = require("./HudAmountRules")
local HudFontMetrics = require("./HudFontMetrics")
local HudLines = require("./HudLines")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudProps = require("./HudProps")
local HudText = require("./HudText")
local HudType = require("./HudType")
local HudTypes = require("./HudTypes")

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

type Scope = HudProps.Scope
-- a drawn text or amount part and the state its component follows
type Drawn = { root: GuiObject, text: Fusion.Value<HudTypes.TextSpec>?, amount: Fusion.Value<HudTypes.AmountSpec>? }
-- a drawn row of buttons: its ActionStack, the rows state it follows and its model row's index
type Stack = { root: Frame, rows: Fusion.Value<{ HudTypes.StackRow }>, row: number }

local NAME = table.freeze({ Panel = "DjLinePanel", Part = "Part", Heading = "Heading", Rule = "Rule" })
local PartRole, Tier, Form = MixLinePanel.PartRole, MixLinePanel.Tier, MixLinePanel.Form
local Kind, Align = MixLinePanelLayout.Kind, MixLinePanelLayout.Align
local Role, State, Currency = HudNames.Role, HudNames.ButtonState, HudNames.Currency
local HudTier, RowKind = HudNames.Tier, HudNames.StackRowKind
local N = HudLook.Name
local SEPARATOR = ","
local KEY_FORMAT = "%d:%d" -- a part's key: its row and its index in the row
local MIDDLE, RIGHT = 0.5, 1 -- a part's AnchorPoint: the middle of its row's height, its right edge
local WORDS: HudAmountRules.Words = Kit.MoonPanel
local ROLE: { [string]: HudNames.Role } = table.freeze({
	[PartRole.Primary] = Role.Primary,
	[PartRole.Secondary] = Role.Secondary,
	[PartRole.Cancel] = Role.Secondary,
	[PartRole.Danger] = Role.Danger,
	[PartRole.Spend] = Role.Spend,
	[PartRole.SpendMain] = Role.Spend,
	[PartRole.Robux] = Role.Robux,
})
-- a part's tier on the components' tiers
local TIER: { [string]: HudNames.Tier } = table.freeze({
	[Tier.Title] = HudTier.Title,
	[Tier.Item] = HudTier.Value,
	[Tier.Label] = HudTier.Heading,
	[Tier.Hint] = HudTier.Meta,
})

local DjLinePanelView = {}

function DjLinePanelView.display(): MixLinePanelLayout.Display
	local D = Kit.Display
	return {
		ReferenceHeight = D.ReferenceHeight,
		MaxScale = D.MaxScale,
		ScreenMargin = D.ScreenMargin,
		ButtonGap = D.ButtonGap,
		PanelPadding = D.PanelPadding,
		SectionGap = D.SectionGap,
		RowGap = D.RowGap,
		TightGap = D.TightGap,
		Hairline = D.Hairline,
		RingWidth = D.RingWidth,
		ButtonHeight = D.ButtonHeight,
		PaneWidth = D.PaneWidth,
		TargetSpacing = D.TargetSpacing,
		LabelTextSize = D.LabelTextSize,
		ChipTextSize = D.ChipTextSize,
		MessageTextSize = D.MessageTextSize,
	}
end

-- words as drawn, in capitals
local function wordWidth(text: string, px: number): number
	return HudFontMetrics.width(string.upper(text), px)
end

local function moonSpec(moon: number, tier: HudNames.Tier): HudTypes.AmountSpec
	return { currency = Currency.Moon, value = moon, tier = tier, strength = nil, sign = nil }
end

DjLinePanelView.measure = table.freeze({
	text = wordWidth,
	amount = function(moon: number, size: number): number
		return HudAmountRules.width(
			moonSpec(moon, HudTier.Value),
			WORDS,
			size,
			Amount.iconShown(),
			wordWidth,
			Kit.Display
		)
	end,
}) :: MixLinePanelLayout.Measure

local function keyOf(row: number, part: number): string
	return string.format(KEY_FORMAT, row, part)
end

-- a text or amount part's tier: its own, or Heading where the layout stepped an Item down to LabelTextSize
local function tierOf(part: MixLinePanel.Part, size: number): HudNames.Tier
	if part.tier == Tier.Item and size == Kit.Display.LabelTextSize then
		return HudTier.Heading
	end
	return TIER[part.tier]
end

local function textSpec(text: string, tier: HudNames.Tier): HudTypes.TextSpec
	return { tier = tier, strength = nil, text = text, keep = nil, align = nil }
end

-- a button part's spec: its role, its price on the button, its state, and its press
local function buttonSpec(part: MixLinePanel.Part, pending: boolean, press: () -> ()): HudTypes.ButtonSpec
	local price: HudTypes.AmountSpec? = nil
	local moon, robux = part.amount, part.robux
	if moon ~= nil then
		price = moonSpec(moon, HudTier.Value)
	elseif robux ~= nil then
		price = { currency = Currency.Robux, value = robux, tier = HudTier.Value, strength = nil, sign = nil }
	end
	local role = part.role or PartRole.Secondary
	return {
		role = ROLE[role],
		main = if role == PartRole.SpendMain then true else nil,
		text = part.text,
		price = price,
		icon = nil,
		key = nil,
		state = if pending then State.Pending elseif part.enabled then State.Rest else State.Unavailable,
		onActivated = press,
	}
end

-- what a rebuild keys on: the rows' ids, forms and parts' kinds, and the layout's box
local function shapeOf(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel): string
	local keys: { string } = { tostring(panel.w), tostring(panel.h), tostring(#panel.parts) }
	for _, row in rows do
		table.insert(keys, row.id .. row.form)
		for _, part in row.parts do
			table.insert(keys, part.kind .. part.tier)
		end
	end
	for _, p in panel.parts do
		table.insert(keys, p.kind .. tostring(p.size))
	end
	return table.concat(keys, SEPARATOR)
end

-- a part's place: its rect's left (or right edge, right-aligned), the middle of its row's height
local function anchor(g: GuiObject, rect: MixLinePanelLayout.Rect, align: string)
	local right = align == Align.Right
	g.AnchorPoint = Vector2.new(if right then RIGHT else 0, MIDDLE)
	g.Position = UDim2.fromOffset(if right then rect.x + rect.w else rect.x, rect.y + rect.h * MIDDLE)
end

-- a drawn button in an ActionStack: slot `slot`'s TextButton, the one at `side` of a Pair
local function buttonIn(stack: Frame, slot: number, side: number?): GuiObject?
	for _, child in stack:GetChildren() do
		if child:IsA("Frame") and child.LayoutOrder == slot then
			local found: { TextButton } = {}
			for _, d in child:GetDescendants() do
				if d:IsA("TextButton") then
					table.insert(found, d)
				end
			end
			if side == nil then
				return found[1]
			end
			for _, b in found do
				if b.LayoutOrder == side then
					return b
				end
			end
		end
	end
	return nil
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
	local inset = HudLook.number(N.RingWidth) -- the edge line stands outside the plate
	local built: Scope? = nil
	local drawn: { [string]: Drawn } = {}
	local stacks: { Stack } = {}
	local shape = ""
	local lastRows: { MixLinePanel.Row } = {}
	local pendingKey: string? = nil

	local function clear()
		if built ~= nil then
			Fusion.doCleanup(built)
			built = nil
		end
		drawn, stacks = {}, {}
	end

	-- each stack's rows from the model's row: One rows of a Wide row, one Pair of a Halves row
	local function stackRows(i: number): { HudTypes.StackRow }
		local row = lastRows[i]
		local specs: { HudTypes.ButtonSpec } = {}
		for j, part in row.parts do
			specs[j] = buttonSpec(part, pendingKey == keyOf(i, j), function()
				deps.press(i, j)
			end)
		end
		if row.form == Form.Halves then
			return { { kind = RowKind.Pair, keep = specs[1], commit = specs[2] } }
		end
		local out: { HudTypes.StackRow } = {}
		for _, spec in specs do
			table.insert(out, { kind = RowKind.One, button = spec })
		end
		return out
	end

	local function newPart(scope: Scope, p: MixLinePanelLayout.Part, part: MixLinePanel.Part): Drawn
		local tier: HudNames.Tier = tierOf(part, p.size)
		local moon = part.amount
		if p.kind == Kind.Amount and moon ~= nil then
			local spec: Fusion.Value<HudTypes.AmountSpec> = scope:Value(moonSpec(moon, tier))
			return { root = HudAmount.Amount(scope, { spec = spec }), text = nil, amount = spec }
		end
		local spec: Fusion.Value<HudTypes.TextSpec> = scope:Value(textSpec(part.text, tier))
		return { root = HudType.Label(scope, { spec = spec }), text = spec, amount = nil }
	end

	local function build(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel)
		clear()
		local scope: Scope = Fusion.scoped(Fusion)
		built = scope
		for _, p in panel.parts do
			local rowIndex, partIndex = p.row, p.part
			local root: GuiObject? = nil
			if p.kind == Kind.Rule then
				local rule = HudLines.rule(frame)
				rule.Name = NAME.Rule
				rule.Position = UDim2.fromOffset(p.rect.x, p.rect.y)
				rule.Size = UDim2.fromOffset(p.rect.w, p.rect.h)
				table.insert(scope, rule)
			elseif p.kind == Kind.Heading then
				local heading = HudType.Label(scope, { spec = textSpec(MixNames.Words.DjLine, HudTier.Title) })
				heading.Name = NAME.Heading
				anchor(heading, p.rect, p.align)
				root = heading
			elseif p.kind == Kind.Stack and rowIndex ~= nil then
				local state: Fusion.Value<{ HudTypes.StackRow }> = scope:Value(stackRows(rowIndex))
				local stack = HudActionStack.ActionStack(scope, { slots = p.slots or 1, rows = state })
				stack.Position = UDim2.fromOffset(p.rect.x, p.rect.y)
				table.insert(stacks, { root = stack, rows = state, row = rowIndex })
				root = stack
			elseif rowIndex ~= nil and partIndex ~= nil then
				local d = newPart(scope, p, rows[rowIndex].parts[partIndex])
				anchor(d.root, p.rect, p.align)
				drawn[keyOf(rowIndex, partIndex)] = d
				root = d.root
			end
			if root ~= nil then
				if root.Name ~= NAME.Heading then
					root.Name = NAME.Part
				end
				root.Parent = frame
			end
		end
	end

	-- the specs again, each part where the layout puts it
	local function retext(rows: { MixLinePanel.Row }, panel: MixLinePanelLayout.Panel)
		for _, p in panel.parts do
			local rowIndex, partIndex = p.row, p.part
			local d = if rowIndex ~= nil and partIndex ~= nil then drawn[keyOf(rowIndex, partIndex)] else nil
			if d ~= nil and rowIndex ~= nil and partIndex ~= nil then
				local part = rows[rowIndex].parts[partIndex]
				local tier: HudNames.Tier = tierOf(part, p.size)
				local moon = part.amount
				if d.amount ~= nil and moon ~= nil then
					d.amount:set(moonSpec(moon, tier))
				elseif d.text ~= nil then
					d.text:set(textSpec(part.text, tier))
				end
				anchor(d.root, p.rect, p.align)
			end
		end
		for _, s in stacks do
			s.rows:set(stackRows(s.row))
		end
	end

	local view = {} :: View
	view.frame = frame
	function view.render(rows, panel, rect, s)
		scale.Scale = s
		frame.Position = UDim2.fromOffset(rect.x + inset * s, rect.y + inset * s)
		frame.Size = UDim2.fromOffset(panel.w, panel.h)
		lastRows = rows
		local wanted = shapeOf(rows, panel)
		if wanted ~= shape then
			shape = wanted
			build(rows, panel)
		else
			retext(rows, panel)
		end
	end
	function view.pending(row, part)
		local key = if row ~= nil and part ~= nil then keyOf(row, part) else nil
		if key == pendingKey then
			return
		end
		pendingKey = key
		for _, s in stacks do
			s.rows:set(stackRows(s.row))
		end
	end
	function view.button(row, part)
		for _, s in stacks do
			if s.row == row then
				local halves = lastRows[row] ~= nil and lastRows[row].form == Form.Halves
				return if halves then buttonIn(s.root, 1, part) else buttonIn(s.root, part, nil)
			end
		end
		return nil
	end
	function view.destroy()
		clear()
		frame:Destroy()
	end
	return view
end

return table.freeze(DjLinePanelView)
