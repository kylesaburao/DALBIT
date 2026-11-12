--!strict
-- Offline tests for the house ListRow's rules (brief 61 item 179; components.md section 4 "ListRow"): the pure module
-- studio/player/client/HudListRules.luau, which HudList draws from, on Kit.Display's tints and sizes and Kit.MoonPanel's
-- words. It fails when a row's kind (pick, action or fact) or the list's action column is misread, when a state (Rest,
-- Selected, Unavailable) or a pointer (hover, press) paints the wrong tint, ring or strength or presses when it
-- shouldn't, when a press picks an unavailable, an action, a fact or the selected row, when a GOALS row without its
-- button loses its count and reward (read as a pick row, item C of g2's MOON fix round), or when the scroll height
-- leaves rows at their heights (ButtonHeight; a fact row LabelHeight; an action row with no button ListLineHeight)
-- apart by the list's gap (none with an action column, the GOALS boards' pitch; else RowGap) and padded RowGap. Run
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

test("height: rows at their heights, the list's gap apart, padded RowGap", function()
	local h, gap = D.ButtonHeight, D.RowGap
	eq(HudListRules.height(3, h, gap), 3 * h + 2 * gap + 2 * gap, "three rows")
	eq(HudListRules.height(0, h, gap), 2 * gap, "no rows, the padding")
	eq(HudListRules.rowHeight(FACT, D), D.LabelHeight, "a fact row")
	eq(HudListRules.rowHeight(ACTION, D), h, "an action row with its button")
	eq(HudListRules.rowHeight(TAGGED, D), D.ListLineHeight, "an action row with a tag: one line")
	eq(HudListRules.rowHeight(COUNTED, D), D.ListLineHeight, "an action row with no button: one line")
	eq(HudListRules.gap({ FACT, FACT }, D), gap, "a fact list: RowGap apart")
	eq(HudListRules.gap({ COUNTED, ACTION }, D), 0, "an action list: one pitch, no gap")
	eq(HudListRules.listHeight({ FACT, FACT }, D), 2 * D.LabelHeight + gap + 2 * gap, "fact rows")
	eq(
		HudListRules.listHeight({ COUNTED, TAGGED, ACTION }, D),
		2 * D.ListLineHeight + h + 2 * gap,
		"GOALS rows: lines and a button's row on one pitch"
	)
	assert(D.ListLineHeight < h and D.ListLineHeight >= D.LabelHeight, "a line row between a label and a button")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_list: " .. table.concat(failed, "; "))
end
