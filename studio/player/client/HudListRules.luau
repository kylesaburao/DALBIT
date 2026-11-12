--!strict
-- The house ListRow's rules (brief 61 items 179 and 189; docs/ui-spec/moonlight-hud/components.md section 4 "ListRow"): a row's
-- kind, its look in a state and under the pointer, which presses pick, its tiers, the list's height and columns. Pure
-- Luau, no Roblox API: HudList draws from it (with HudLayout's list maths) and the offline test
-- (studio/player/tests/hud_list.luau) drives it on Kit.Display's tints and sizes.
--   HudListRules.Kind.<k>       a row's kind: Pick (pressed whole, no button inside), Action (its own button or words in
--                               the list's action column, the row itself never pressed) or Fact (a label and its number,
--                               never pressed: STATS, EVENTS)
--   HudListRules.kind(row) -> Kind   Action when the row has an action, a tag, a count or an amount (a GOALS row with
--                               or without its button), else Fact when it has a value, else Pick
--   HudListRules.hasColumn(rows) -> boolean   whether the list keeps an action column (RowActionWidth): any action
--                               row, so every row's values end on that column's one right edge
--   HudListRules.look(state, interaction, tints) -> RowLook   a pick row's paint: tint (the Led tint's transparency:
--                               Selected tints.press, else Hover tints.hover and Press tints.press on a row that takes a
--                               press, else clear), ring (the lit Led ring inside its edge: Selected only), name and
--                               detail strengths (Unavailable Dim; Selected both Full; else the name Full, the detail
--                               Rest) and presses (not Unavailable)
--   HudListRules.nameStrength(row) -> Strength   an action row's name: Rest on a row whose action column holds words
--                               (a settled goal's DONE), else Full
--   HudListRules.factStrength(row) -> Strength   a fact row's label: Full on a Selected row (the current one: tonight's
--                               night), else Rest
--   HudListRules.selected(rows) -> index?   the first Selected row
--   HudListRules.picks(rows, index) -> boolean   whether a press on row `index` reaches onPick: a Pick row that takes a
--                               press, and not the row already selected (HudLayout.listPress, no re-press)
--   HudListRules.Tier.<part>   each part's text tier, one home (components.md 1.2 and "ListRow"): Title a list's section
--                               title (TITLE), Name a pick or action row's name (VALUE; HudType.Label's fit steps it down
--                               a tier before it is cut), Detail a pick row's detail, Count an action row's count and
--                               Amount its reward (META, never above the name or the count), FactName a fact row's
--                               label (META) and FactValue its number (VALUE)
--   HudListRules.height(count, rowHeight, gap) -> px   the rows' scroll height: count rows rowHeight tall, gap apart,
--                               padded gap all round so a focus ring is never clipped (HudLayout.listHeight)
--   HudListRules.rowHeight(row, H) -> px   a row's height: a fact row H.ValueRowHeight, every other ButtonHeight (an
--                               action row with or without its button, so a list stands on one pitch)
--   HudListRules.gap(H) -> px   the gap between a list's rows, every kind: RowGap (an action list's buttons stand
--                               TargetSpacing apart; a fact list's pitch is ValueRowHeight and RowGap)
--   HudListRules.titleHeight(H) -> px   a list's section title row: H.ListLineHeight (TITLE words)
--   HudListRules.flush(rows) -> boolean   whether the list stands flush with its parent's edges: no pick row (action and
--                               fact rows have no pill, so no inset, as the boards draw them); its scroller reaches
--                               outset past the parent on every side, so a focus ring is still never clipped
--   HudListRules.outset(H) -> px   how far a flush list's scroller reaches past its parent: its RowGap padding
--   HudListRules.listHeight(rows, H) -> px   the height a list takes in its parent: its rows at their heights, gap apart,
--                               and (not flush) its RowGap padding above and below
--   HudListRules.canvasHeight(rows, H) -> px   its scroller's canvas: the rows, gap apart, padded RowGap all round
--   HudListRules.columnGap(W) -> px   the gap between an action row's columns (its name, count, reward and action):
--                               H.SectionGap (item 189.6)
--   HudListRules.columns(rows, measure, W) -> HudTypes.ListColumns   an action list's columns: the count's and the
--                               reward's each as wide as the list's widest (`measure` gives a count's px and an
--                               amount's drawn width, HudAmountRules.width: the coin form while the coin is set), the
--                               action column RowActionWidth on a list with any action row (always reserved), else 0
--   HudListRules.merge(a, b) -> HudTypes.ListColumns   the wider of two lists' columns, so lists stacked in one column
--                               (a GOALS group's sections) end their values on the same edges
--   HudListRules.fixedWidth(columns, W) -> px   a flush action row's width less its name: each column present (width
--                               over 0) columnGap after the part before it
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudListRules. Mirror of studio/player/client/HudListRules.luau in the
-- project folder.
local ButtonRoles = require("./ButtonRoles")
local HudLayout = require("./HudLayout")
local HudNames = require("./HudNames")
local HudTypes = require("./HudTypes")

export type Kind = "Pick" | "Action" | "Fact"
local Kind: { Pick: "Pick", Action: "Action", Fact: "Fact" } =
	table.freeze({ Pick = "Pick" :: "Pick", Action = "Action" :: "Action", Fact = "Fact" :: "Fact" })

-- Kit.Display's row heights and gap a list's height reads
export type Heights = { ButtonHeight: number, ValueRowHeight: number, ListLineHeight: number, RowGap: number }
-- Kit.Display's widths and gaps an action row's columns read
export type Widths = { RowActionWidth: number, SectionGap: number }
-- a count's and an amount's px at their tiers (HudFontMetrics' widths: the view's, or the model's offline)
export type Measure = { count: (text: string) -> number, amount: (spec: HudTypes.AmountSpec) -> number }

-- Kit.Display's tints: HighlightTransparency (hover) and SelectedFillTransparency (press, selected)
export type Tints = { hover: number, press: number }

export type RowLook = {
	tint: number,
	ring: boolean,
	name: HudNames.Strength,
	detail: HudNames.Strength,
	presses: boolean,
}

local PickState, Strength, Interaction = HudNames.PickState, HudNames.Strength, ButtonRoles.Interaction
local CLEAR = 1 -- no tint (Roblox's transparency scale)
local NO_BORDER = 0 -- a list's rows sit in a scroller with no border of its own

local HudListRules = {}

HudListRules.Kind = Kind
local Tier = HudNames.Tier
HudListRules.Tier = table.freeze({
	Title = Tier.Title,
	Name = Tier.Value,
	Detail = Tier.Meta,
	Count = Tier.Meta,
	Amount = Tier.Meta,
	FactName = Tier.Meta,
	FactValue = Tier.Value,
})

function HudListRules.kind(row: HudTypes.ListRowSpec): Kind
	if row.action ~= nil or row.tag ~= nil or row.count ~= nil or row.amount ~= nil then
		return Kind.Action
	end
	return if row.value ~= nil then Kind.Fact else Kind.Pick
end

function HudListRules.hasColumn(rows: { HudTypes.ListRowSpec }): boolean
	for _, row in rows do
		if HudListRules.kind(row) == Kind.Action then
			return true
		end
	end
	return false
end

function HudListRules.look(state: HudNames.PickState, interaction: ButtonRoles.Interaction, tints: Tints): RowLook
	if state == PickState.Unavailable then
		return { tint = CLEAR, ring = false, name = Strength.Dim, detail = Strength.Dim, presses = false }
	elseif state == PickState.Selected then
		return { tint = tints.press, ring = true, name = Strength.Full, detail = Strength.Full, presses = true }
	end
	local tint = if interaction == Interaction.Press
		then tints.press
		elseif interaction == Interaction.Hover then tints.hover
		else CLEAR
	return { tint = tint, ring = false, name = Strength.Full, detail = Strength.Rest, presses = true }
end

function HudListRules.nameStrength(row: HudTypes.ListRowSpec): HudNames.Strength
	return if row.action == nil and row.tag ~= nil then Strength.Rest else Strength.Full
end

function HudListRules.factStrength(row: HudTypes.ListRowSpec): HudNames.Strength
	return if row.state == PickState.Selected then Strength.Full else Strength.Rest
end

function HudListRules.selected(rows: { HudTypes.ListRowSpec }): number?
	for i, row in rows do
		if row.state == PickState.Selected then
			return i
		end
	end
	return nil
end

function HudListRules.picks(rows: { HudTypes.ListRowSpec }, index: number): boolean
	local row = rows[index]
	if row == nil or HudListRules.kind(row) ~= Kind.Pick or row.state == PickState.Unavailable then
		return false
	end
	return HudLayout.listPress(HudListRules.selected(rows), index, false)
end

function HudListRules.height(count: number, rowHeight: number, gap: number): number
	return HudLayout.listHeight(count, rowHeight, gap, gap, NO_BORDER)
end

function HudListRules.rowHeight(row: HudTypes.ListRowSpec, H: Heights): number
	return if HudListRules.kind(row) == Kind.Fact then H.ValueRowHeight else H.ButtonHeight
end

function HudListRules.gap(H: Heights): number
	return H.RowGap
end

function HudListRules.titleHeight(H: Heights): number
	return H.ListLineHeight
end

function HudListRules.flush(rows: { HudTypes.ListRowSpec }): boolean
	for _, row in rows do
		if HudListRules.kind(row) == Kind.Pick then
			return false
		end
	end
	return true
end

function HudListRules.outset(H: Heights): number
	return H.RowGap
end

-- the rows at their heights, gap apart
local function rowsHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	local h = math.max(0, #rows - 1) * HudListRules.gap(H)
	for _, row in rows do
		h += HudListRules.rowHeight(row, H)
	end
	return h
end

function HudListRules.listHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	return rowsHeight(rows, H) + (if HudListRules.flush(rows) then 0 else 2 * H.RowGap)
end

function HudListRules.canvasHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	return rowsHeight(rows, H) + 2 * H.RowGap
end

function HudListRules.columnGap(W: Widths): number
	return W.SectionGap
end

function HudListRules.columns(rows: { HudTypes.ListRowSpec }, measure: Measure, W: Widths): HudTypes.ListColumns
	local out: HudTypes.ListColumns = { count = 0, amount = 0, action = 0 }
	for _, row in rows do
		local count, amount = row.count, row.amount
		if count ~= nil then
			out.count = math.max(out.count, math.ceil(measure.count(count)))
		end
		if amount ~= nil then
			out.amount = math.max(out.amount, math.ceil(measure.amount(amount)))
		end
	end
	out.action = if HudListRules.hasColumn(rows) then W.RowActionWidth else 0
	return out
end

function HudListRules.merge(a: HudTypes.ListColumns, b: HudTypes.ListColumns): HudTypes.ListColumns
	return {
		count = math.max(a.count, b.count),
		amount = math.max(a.amount, b.amount),
		action = math.max(a.action, b.action),
	}
end

function HudListRules.fixedWidth(columns: HudTypes.ListColumns, W: Widths): number
	local w = 0
	for _, part in { columns.count, columns.amount, columns.action } do
		if part > 0 then
			w += HudListRules.columnGap(W) + part
		end
	end
	return w
end

return table.freeze(HudListRules)
