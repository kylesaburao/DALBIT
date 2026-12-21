--!strict
-- Offline tests for the house PaneHeader's rules (brief 61 item 179; components.md section 4 "PaneHeader"): the pure
-- module studio/player/client/HudPaneHeaderRules.luau, which HudPaneHeader draws from. It fails when a header's parts
-- leave BACK, TITLE, tag, trailing order, when a part shows that the spec doesn't hold (or the title goes), or when a
-- trailing button of another role than Tertiary passes. Run from the repo root:
--     luau studio/player/tests/hud_pane_header.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudNames = require("../client/HudNames")
local HudPaneHeaderRules = require("../client/HudPaneHeaderRules")
local HudTypes = require("../client/HudTypes")

local Part, Reason, Role = HudPaneHeaderRules.Part, HudPaneHeaderRules.Reason, HudNames.Role
local TITLE, TAG, MORE = "GAT 2100", "OWNED", "MORE" -- sample words (the drawing's)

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

local function noop() end

test("parts: BACK, TITLE, tag, trailing, each only when held", function()
	local full: HudTypes.HeaderSpec = {
		title = TITLE,
		back = noop,
		tag = TAG,
		trailing = { role = Role.Tertiary, text = MORE, onActivated = noop },
	}
	local order: { HudPaneHeaderRules.Part } = { Part.Back, Part.Title, Part.Tag, Part.Trailing }
	eq(table.concat(HudPaneHeaderRules.parts(full), " "), table.concat(order, " "), "every part")
	eq(table.concat(HudPaneHeaderRules.parts({ title = TITLE }), " "), Part.Title, "the title alone")
	eq(table.concat(HudPaneHeaderRules.parts({ title = TITLE, tag = "" }), " "), Part.Title, "an empty tag")
end)

test("breadcrumb collapses before the title and drops repeated status", function()
	eq(HudPaneHeaderRules.breadcrumb(TITLE, 90, 90), "‹  " .. TITLE, "parent fits")
	eq(HudPaneHeaderRules.breadcrumb(TITLE, 89, 90), "‹", "one pixel short")
	eq(#HudPaneHeaderRules.parts({ title = MORE, parent = TITLE, back = noop, tag = TITLE }), 2, "duplicate status")
end)

test("check: a trailing button is Tertiary", function()
	local ok = HudPaneHeaderRules.check({
		title = TITLE,
		trailing = { role = Role.Tertiary, text = MORE, onActivated = noop },
	})
	eq(ok, true, "Tertiary")
	local bad, reason = HudPaneHeaderRules.check({
		title = TITLE,
		trailing = { role = Role.Secondary, text = MORE, onActivated = noop },
	})
	eq(bad, false, "Secondary")
	eq(reason, Reason.Trailing, "the rule named")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_pane_header: " .. table.concat(failed, "; "))
end
