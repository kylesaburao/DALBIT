--!strict
-- The house ListRow's rules (brief 61 item 179; docs/ui-spec/moonlight-hud/components.md section 4 "ListRow"): a row's
-- kind, its look in a state and under the pointer, which presses pick, and the list's height and action column. Pure
-- Luau, no Roblox API: HudList draws from it (with HudLayout's list maths) and the offline test
-- (studio/player/tests/hud_list.luau) drives it on Kit.Display's tints and sizes.
--   HudListRules.Kind.<k>       a row's kind: Pick (pressed whole, no button inside), Action (its own button or tag in
--                               the list's action column, the row itself never pressed) or Fact (a label and its value,
--                               never pressed: STATS)
--   HudListRules.kind(row) -> Kind   Action when the row has an action, a tag, a count or an amount (a GOALS row with
--                               or without its button), else Fact when it has a value, else Pick
--   HudListRules.hasColumn(rows) -> boolean   whether the list keeps an action column (RowActionWidth): any action
--                               row, so every row's values end on that column's one right edge
--   HudListRules.look(state, interaction, tints) -> RowLook   a pick row's paint: tint (the Led tint's transparency:
--                               Selected tints.press, else Hover tints.hover and Press tints.press on a row that takes a
--                               press, else clear), ring (the lit Led ring inside its edge: Selected only), name and
--                               detail strengths (Unavailable Dim; Selected both Full; else the name Full, the detail
--                               Rest) and presses (not Unavailable)
--   HudListRules.selected(rows) -> index?   the first Selected row
--   HudListRules.picks(rows, index) -> boolean   whether a press on row `index` reaches onPick: a Pick row that takes a
--                               press, and not the row already selected (HudLayout.listPress, no re-press)
--   HudListRules.height(count, rowHeight, gap) -> px   the rows' scroll height: count rows rowHeight tall, gap apart,
--                               padded gap all round so a focus ring is never clipped (HudLayout.listHeight)
--   HudListRules.rowHeight(row, H) -> px   a row's height: a Fact row H.LabelHeight, an Action row with no button in
--                               it H.ListLineHeight (the GOALS boards' line), every other ButtonHeight
--   HudListRules.gap(rows, H) -> px   the gap between a list's rows: none in a list with an action column (the GOALS
--                               boards' rows stand on one pitch, a button's row its ButtonHeight), else RowGap
--   HudListRules.listHeight(rows, H) -> px   a list's scroll height: its rows at their heights, gap(rows) apart, padded
--                               RowGap all round (height's rule for rows of mixed kinds)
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
export type Heights = { ButtonHeight: number, LabelHeight: number, ListLineHeight: number, RowGap: number }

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
	local kind = HudListRules.kind(row)
	if kind == Kind.Fact then
		return H.LabelHeight
	end
	return if kind == Kind.Action and row.action == nil then H.ListLineHeight else H.ButtonHeight
end

function HudListRules.gap(rows: { HudTypes.ListRowSpec }, H: Heights): number
	return if HudListRules.hasColumn(rows) then 0 else H.RowGap
end

function HudListRules.listHeight(rows: { HudTypes.ListRowSpec }, H: Heights): number
	local h = 2 * H.RowGap + math.max(0, #rows - 1) * HudListRules.gap(rows, H)
	for _, row in rows do
		h += HudListRules.rowHeight(row, H)
	end
	return h
end

return table.freeze(HudListRules)
