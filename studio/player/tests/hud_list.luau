--!strict
-- Offline tests for the house ListRow's rules (brief 61 items 179 and 189; components.md section 4 "ListRow"): the pure
-- module studio/player/client/HudListRules.luau, which HudList draws from, on Kit.Display's tints and sizes and
-- Kit.MoonPanel's words. It fails when a row's kind (pick, action or fact) or the list's action column is misread, when a
-- state (Rest, Selected, Unavailable) or a pointer (hover, press) paints the wrong tint, ring or strength or presses when
-- it shouldn't, when a press picks an unavailable, an action, a fact or the selected row, when a GOALS row without its
-- button loses its count and reward (read as a pick row, item C of g2's MOON fix round), when the scroll height leaves
-- rows off their pitch (item 189.1: an action row ButtonHeight with or without its button, its buttons at least
-- TargetSpacing apart; a fact row ValueRowHeight on a 28 px pitch; padded RowGap, inside a pick list's height, outside a
-- flush list's, its outset holding a focus ring), when a part's tier outranks the
-- name (the reward or count above it) or a title stops outranking a row's name, or when an action list's columns
-- aren't each its widest value, SectionGap apart, with the action column reserved on every row. Run
-- from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_list.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HudListRules = require("../client/HudListRules")
local HudNames = require("../client/HudNames")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local W = Kit.MoonPanel
local PickState, Strength, Role = HudNames.PickState, HudNames.Strength, HudNames.Role
local Interaction, Kind = ButtonRoles.Interaction, HudListRules.Kind
local TINTS: HudListRules.Tints = { hover = D.HighlightTransparency, press = D.SelectedFillTransparency }
local CLEAR = 1 -- no tint

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function pick(state: HudNames.PickState): HudTypes.ListRowSpec
	return { name = W.Done, detail = W.Done, state = state }
end

local function noop() end

local ACTION: HudTypes.ListRowSpec =
	{ name = W.Done, state = PickState.Rest, action = { role = Role.Secondary, text = W.Done, onActivated = noop } }
local TAGGED: HudTypes.ListRowSpec = { name = W.Done, state = PickState.Rest, tag = W.Done }
local FACT: HudTypes.ListRowSpec = { name = W.Done, state = PickState.Rest, value = W.Done }
-- a GOALS row with no button: its count and reward alone
local COUNTED: HudTypes.ListRowSpec = {
	name = W.Done,
	state = PickState.Rest,
	count = W.Done,
	amount = { currency = HudNames.Currency.Moon, value = 20, tier = HudNames.Tier.Value, sign = true },
}

test("kind: a row with an action, a tag, a count or an amount is an action row, else a fact or a pick row", function()
	eq(HudListRules.kind(pick(PickState.Rest)), Kind.Pick, "pick")
	eq(HudListRules.kind(ACTION), Kind.Action, "action")
	eq(HudListRules.kind(TAGGED), Kind.Action, "tag")
	eq(HudListRules.kind(COUNTED), Kind.Action, "a count and reward without a button")
	eq(HudListRules.picks({ COUNTED }, 1), false, "a counted row is never pressed whole")
	eq(HudListRules.kind(FACT), Kind.Fact, "fact")
	eq(HudListRules.hasColumn({ FACT, FACT }), false, "a fact list has no column")
	eq(HudListRules.hasColumn({ pick(PickState.Rest), pick(PickState.Rest) }), false, "a pick list has no column")
	eq(HudListRules.hasColumn({ pick(PickState.Rest), TAGGED }), true, "one action row keeps the column")
end)

test("look: Rest by the pointer, Selected tinted and ringed with all words full, Unavailable dim", function()
	local idle = HudListRules.look(PickState.Rest, Interaction.Idle, TINTS)
	eq(idle.tint, CLEAR, "rest idle")
	eq(idle.ring, false, "rest has no ring")
	eq(idle.name, Strength.Full, "rest name")
	eq(idle.detail, Strength.Rest, "rest detail")
	eq(idle.presses, true, "rest presses")
	eq(HudListRules.look(PickState.Rest, Interaction.Hover, TINTS).tint, D.HighlightTransparency, "hover")
	eq(HudListRules.look(PickState.Rest, Interaction.Press, TINTS).tint, D.SelectedFillTransparency, "press")
	local selected = HudListRules.look(PickState.Selected, Interaction.Idle, TINTS)
	eq(selected.tint, D.SelectedFillTransparency, "selected tint")
	eq(selected.ring, true, "selected ring")
	eq(selected.detail, Strength.Full, "selected detail")
	local off = HudListRules.look(PickState.Unavailable, Interaction.Press, TINTS)
	eq(off.tint, CLEAR, "unavailable takes no tint")
	eq(off.name, Strength.Dim, "unavailable name")
	eq(off.detail, Strength.Dim, "unavailable detail")
	eq(off.presses, false, "unavailable takes no press")
end)

test("picks: a pick row that presses and isn't already selected", function()
	local rows = { pick(PickState.Rest), pick(PickState.Selected), pick(PickState.Unavailable), ACTION }
	eq(HudListRules.selected(rows), 2, "the selected row")
	eq(HudListRules.picks(rows, 1), true, "a rest row")
	eq(HudListRules.picks(rows, 2), false, "the selected row again")
	eq(HudListRules.picks(rows, 3), false, "an unavailable row")
	eq(HudListRules.picks(rows, 4), false, "an action row")
	eq(HudListRules.picks({ FACT }, 1), false, "a fact row")
	eq(HudListRules.picks(rows, 9), false, "no such row")
end)

test("height: every row on its kind's pitch, RowGap apart, padded RowGap", function()
	local h, gap = D.ButtonHeight, D.RowGap
	eq(HudListRules.height(3, h, gap), 3 * h + 2 * gap + 2 * gap, "three rows")
	eq(HudListRules.height(0, h, gap), 2 * gap, "no rows, the padding")
	eq(HudListRules.rowHeight(FACT, D), D.ValueRowHeight, "a fact row")
	eq(HudListRules.rowHeight(ACTION, D), h, "an action row with its button")
	eq(HudListRules.rowHeight(TAGGED, D), h, "an action row with DONE: the same pitch")
	eq(HudListRules.rowHeight(COUNTED, D), h, "an action row with no button: the same pitch")
	eq(HudListRules.gap(D), gap, "every list: RowGap apart")
	assert(HudListRules.gap(D) >= D.TargetSpacing, "two SWAP buttons in a row stand TargetSpacing apart")
	eq(D.ValueRowHeight + HudListRules.gap(D), 28, "the fact rows' 28 px pitch (item 189.1)")
	eq(HudListRules.listHeight({ FACT, FACT }, D), 2 * D.ValueRowHeight + gap, "fact rows: flush, no padding in")
	eq(HudListRules.listHeight({ COUNTED, TAGGED, ACTION }, D), 3 * h + 2 * gap, "GOALS rows: one pitch, flush")
	eq(HudListRules.listHeight({ pick(PickState.Rest) }, D), h + 2 * gap, "a pick list keeps its padding in")
	eq(
		HudListRules.canvasHeight({ FACT, FACT }, D),
		2 * D.ValueRowHeight + gap + 2 * gap,
		"the canvas holds the padding"
	)
	eq(HudListRules.titleHeight(D), D.ListLineHeight, "a title row")
	assert(HudListRules.titleHeight(D) >= D.MessageTextSize, "a TITLE line fits its row")
	assert(D.ValueRowHeight >= D.ChipTextSize, "a VALUE line fits a fact row")
end)

test("tiers: the title outranks a row's name; the count and reward never outrank the name", function()
	local T = HudListRules.Tier
	-- a tier's px: Kit.Display.Tier<Name>Size names its <Size>TextSize
	local function tierPx(t: HudNames.Tier): number
		return D[D["Tier" .. t .. "Size"] .. "TextSize"]
	end
	assert(tierPx(T.Title) > tierPx(T.Name), "the title over the name")
	eq(T.FactValue, HudNames.Tier.Value, "a fact's number on VALUE (item 189.6)")
	eq(T.Amount, T.Count, "the reward on the count's tier and tone")
	assert(tierPx(T.Amount) <= tierPx(HudNames.Tier.Heading), "the reward no bigger than the name's stepped-down tier")
	eq(HudListRules.nameStrength(TAGGED), Strength.Rest, "a settled row's name at Rest")
	eq(HudListRules.nameStrength(ACTION), Strength.Full, "an open row's name at Full")
	eq(HudListRules.factStrength(FACT), Strength.Rest, "a fact's label at Rest")
	local current = table.clone(FACT)
	current.state = PickState.Selected
	eq(HudListRules.factStrength(current), Strength.Full, "the current fact's label at Full")
end)

test("columns: count and reward each the list's widest, the action column reserved, SectionGap apart", function()
	local measure: HudListRules.Measure = {
		count = function(text: string): number
			return 10 * #text
		end,
		amount = function(spec: HudTypes.AmountSpec): number
			return spec.value
		end,
	}
	local wide = table.clone(COUNTED)
	wide.count = W.Done .. W.Done
	local cols = HudListRules.columns({ COUNTED, wide, TAGGED }, measure, D)
	eq(cols.count, 20 * #W.Done, "the widest count")
	eq(cols.amount, 20, "the widest reward")
	eq(cols.action, D.RowActionWidth, "an action list reserves its column")
	eq(HudListRules.columns({ FACT }, measure, D).action, 0, "a fact list has none")
	eq(HudListRules.columnGap(D), D.SectionGap, "columns SectionGap apart (item 189.6)")
	eq(
		HudListRules.fixedWidth(cols, D),
		3 * D.SectionGap + cols.count + cols.amount + cols.action,
		"a flush row less its name: no inset"
	)
	local merged = HudListRules.merge(cols, { count = 0, amount = 99, action = 0 })
	eq(merged.amount, 99, "merged: the wider reward")
	eq(merged.count, cols.count, "merged: the wider count")
end)

test("flush: action and fact lists meet their parent's edges, their scroller's padding outside it", function()
	eq(HudListRules.flush({ FACT, COUNTED, ACTION }), true, "action and fact rows: flush")
	eq(HudListRules.flush({ pick(PickState.Rest), ACTION }), false, "a pick row keeps the inset")
	local out = HudListRules.outset(D)
	assert(out >= D.ButtonFocusGap + D.RingWidth, "the outset holds a button's focus ring")
	assert(out <= W.CompactPadding and out <= D.BlockGap / 2, "the outset stays inside the panel's padding and gaps")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_list: " .. table.concat(failed, "; "))
end
