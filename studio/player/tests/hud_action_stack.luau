--!strict
-- Offline tests for the house ActionStack's rules (brief 61 items 175, 177 and 179; components.md section 4
-- "ActionStack"): the pure module studio/player/client/HudActionStackRules.luau, which HudActionStack draws from, on
-- Kit.Display's sizes and button tokens. It fails when the stack's height leaves slots x ButtonHeight with RowGap between,
-- when a row's widths stop being one Stack or two Halves that fill the stack, when the rules' filled looks part from
-- Kit's filled faces (ButtonRoles.filled), when one of the item pane's nine states stops passing, when a broken stack
-- (too many rows, a Tertiary, a pair with its filled half on the left, two filled, a ring above the filled) passes or
-- names the
-- wrong rule, or when more rows than slots are drawn. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/hud_action_stack.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`. It prints one line
-- per test and ends with the totals; it exits with an error when a test fails.
local ButtonRoles = require("../client/ButtonRoles")
local HudActionStackRules = require("../client/HudActionStackRules")
local HudNames = require("../client/HudNames")
local HudTypes = require("../client/HudTypes")
local KitArg = require("./kit_arg")

local Kit = KitArg.load(...)
local D = Kit.Display
local W = Kit.MoonPanel
local Role, Width, Kind, NoticeKind = HudNames.Role, HudNames.Width, HudNames.StackRowKind, HudNames.NoticeKind
local Token, Reason = ButtonRoles.Token, HudActionStackRules.Reason
local SLOTS = 2 -- the item pane's stack (components.md section 6)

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

local function tokens(look: HudNames.ButtonRole): ButtonRoles.Tokens
	local function at(token: string): any
		return D[ButtonRoles.attr(look, token)]
	end
	return {
		fill = at(Token.Fill),
		fillTransparency = at(Token.FillTransparency),
		textRest = at(Token.TextRest),
		textLit = at(Token.TextLit),
		ring = at(Token.Ring),
		ringTransparency = at(Token.RingTransparency),
		ringLitTransparency = at(Token.RingLitTransparency),
		focus = at(Token.Focus),
		height = at(Token.Height),
	}
end

local function noop() end

local function button(role: HudNames.Role, text: string, main: boolean?): HudTypes.ButtonSpec
	return { role = role, main = main, text = text, onActivated = noop }
end

local function one(spec: HudTypes.ButtonSpec): HudTypes.StackRow
	return { kind = Kind.One, button = spec }
end

local function pair(keep: HudTypes.ButtonSpec, commit: HudTypes.ButtonSpec): HudTypes.StackRow
	return { kind = Kind.Pair, keep = keep, commit = commit }
end

local function notice(kind: HudNames.NoticeKind, text: string): HudTypes.StackRow
	return { kind = Kind.Notice, notice = { kind = kind, text = text } }
end

local BUY = button(Role.Spend, W.Cancel, true)
local GIFT = button(Role.Secondary, W.Cancel)

test("height: slots rows ButtonHeight tall, RowGap apart, fixed by the slots", function()
	local h, gap = D.ButtonHeight, D.RowGap
	eq(HudActionStackRules.height(SLOTS, h, gap), SLOTS * h + (SLOTS - 1) * gap, "two slots")
	eq(HudActionStackRules.height(1, h, gap), h, "one slot has no gap")
	eq(HudActionStackRules.height(0, h, gap), 0, "no slots")
end)

test("widths: a One is a Stack, a Pair two Halves filling the stack, a Notice none", function()
	eq(table.concat(HudActionStackRules.widths(one(BUY)), " "), Width.Stack, "One")
	local halves = HudActionStackRules.widths(pair(GIFT, BUY))
	eq(table.concat(halves, " "), Width.Half .. " " .. Width.Half, "Pair")
	eq(#HudActionStackRules.widths(notice(NoticeKind.Done, W.Done)), 0, "Notice")
	local sizes: ButtonRoles.Sizes = {
		buttonHeight = D.ButtonHeight,
		compactHeight = D.ButtonCompactHeight,
		stackWidth = D.StackWidth,
		rowGap = D.RowGap,
		rowActionWidth = D.RowActionWidth,
		chipPaddingX = D.ChipPaddingX,
		panelWidth = ButtonRoles.panelContent(Kit.Lifts.Hud.Width, D.RingWidth, D.PanelPadding),
	}
	local half = ButtonRoles.width(Width.Half, sizes, 0)
	eq(2 * half + D.RowGap, D.StackWidth, "two halves and the gap fill the stack")
	eq(ButtonRoles.width(Width.Stack, sizes, 0), D.StackWidth, "a Stack is the stack's width")
end)

test("filled: the rules' filled looks are Kit's filled faces, for every role with and without main", function()
	for _, role: HudNames.Role in ButtonRoles.Roles do
		for _, main in { false, true } do
			local spec = button(role, W.Cancel, main)
			local look = ButtonRoles.look(role, main)
			eq(HudActionStackRules.filled(spec), ButtonRoles.filled(tokens(look)), role .. " main " .. tostring(main))
		end
	end
end)

test(
	"check: the item pane's states are house stacks, a pair any two choices with its filled half on the right",
	function()
		local states: { [string]: { HudTypes.StackRow } } = {
			rest = { one(BUY), one(GIFT) },
			confirm = { pair(button(Role.Secondary, W.Cancel), button(Role.Spend, W.Cancel, true)) },
			short = { one(button(Role.Spend, W.GetMoon, true)), one(GIFT) },
			owned = { one(button(Role.Primary, W.Cancel)), one(GIFT) },
			worn = { one(button(Role.Secondary, W.Cancel)), one(GIFT) },
			robux = { one(button(Role.Robux, W.Cancel, true)), one(button(Role.Robux, W.Cancel)) },
			bought = { notice(NoticeKind.Done, W.Done), one(button(Role.Primary, W.Cancel)) },
			failed = { notice(NoticeKind.Failed, W.DidntGoThrough), one(button(Role.Spend, W.TryAgain, true)) },
			giftTo = { pair(button(Role.Secondary, W.Cancel), button(Role.Spend, W.Cancel, true)) },
			buyOrGift = { pair(button(Role.Spend, W.Cancel), button(Role.Secondary, W.Cancel)) },
		}
		for name, rows in states do
			local ok, reason = HudActionStackRules.check(rows, SLOTS)
			eq(ok, true, name .. " (" .. tostring(reason) .. ")")
		end
	end
)

test("check: each broken stack fails on its rule", function()
	local cases: { { rows: { HudTypes.StackRow }, reason: string } } = {
		{ rows = { one(BUY), one(GIFT), one(GIFT) }, reason = Reason.Slots },
		{ rows = { one(BUY), one(button(Role.Tertiary, W.Cancel)) }, reason = Reason.Tertiary },
		{ rows = { pair(BUY, button(Role.Secondary, W.Cancel)) }, reason = Reason.Pair },
		{ rows = { one(BUY), one(button(Role.Primary, W.Cancel)) }, reason = Reason.Filled },
		{ rows = { one(GIFT), one(BUY) }, reason = Reason.Order },
	}
	for _, case in cases do
		local ok, reason = HudActionStackRules.check(case.rows, SLOTS)
		eq(ok, false, case.reason)
		eq(reason, case.reason, "the rule named")
	end
end)

test("shown: the first slots rows are drawn, fewer leave the rest empty", function()
	local rows = { one(BUY), one(GIFT), one(GIFT) }
	eq(#HudActionStackRules.shown(rows, SLOTS), SLOTS, "more rows than slots")
	eq(HudActionStackRules.shown(rows, SLOTS)[1], rows[1], "in order")
	eq(#HudActionStackRules.shown({ one(BUY) }, SLOTS), 1, "fewer rows")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_action_stack: " .. table.concat(failed, "; "))
end
