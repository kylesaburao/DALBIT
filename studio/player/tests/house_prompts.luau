--!strict
-- Offline tests for the house prompt look's rules (studio/player/client/HousePromptRules.luau): which prompts are
-- restyled and drawn, which parents a drawn prompt stands on and when one is given back to Roblox's style, what the
-- cap shows per input, the sub-line, the billboard's offset, the pill's size from its parts, and which released input
-- ends the pill's hold. The KeyCode names are
-- Roblox's Enum.KeyCode names; the tap word stands for Kit's, and the px values passed to keyCap and size are plain
-- stand-ins for Kit.Display's. Run from the repo root:
--     luau studio/player/tests/house_prompts.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HousePromptRules = require("../client/HousePromptRules")

local Input = HousePromptRules.Input
local Mark = HousePromptRules.Mark
local Parent = HousePromptRules.Parent
local Reason = HousePromptRules.Reason
local TAP = "tap word" -- stand-in for Kit's

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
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

test("adopt: only an unmarked default-style prompt without PromptOff", function()
	eq(HousePromptRules.adopt(false, false, nil), true, "default, not off")
	eq(HousePromptRules.adopt(true, false, nil), false, "PromptOff")
	eq(HousePromptRules.adopt(false, true, nil), false, "already Custom: its maker's")
	eq(HousePromptRules.adopt(true, true, nil), false, "both")
end)

test("adopt: a marked prompt is not taken again", function()
	eq(HousePromptRules.adopt(false, true, Mark.Adopted), false, "found again, already adopted")
	eq(HousePromptRules.adopt(false, false, Mark.Returned), false, "given back: Roblox's for good")
end)

test("stands on: the real prompts' parents", function()
	eq(HousePromptRules.standsOn(Parent.Attachment, false), true, "lift call: Attachment on the call panel")
	eq(HousePromptRules.standsOn(Parent.Attachment, false), true, "seat: Attachment on the Seat")
	eq(HousePromptRules.standsOn(Parent.Attachment, false), true, "door: Attachment named Prompt on the leaf")
	eq(HousePromptRules.standsOn(Parent.BasePart, false), true, "tablet: the tablet part")
	eq(HousePromptRules.standsOn(Parent.Model, true), true, "Model with a PrimaryPart")
	eq(HousePromptRules.standsOn(Parent.Model, false), false, "Model without a PrimaryPart")
	eq(HousePromptRules.standsOn(Parent.Other, false), false, "Folder")
end)

test("check: drawable prompts build, the rest are given back with a reason", function()
	eq(HousePromptRules.check(Parent.Attachment, false, true), nil, "lift, seat and door prompts")
	eq(HousePromptRules.check(Parent.BasePart, false, true), nil, "tablet prompt")
	eq(HousePromptRules.check(Parent.Model, true, true), nil, "Model with a PrimaryPart")
	eq(HousePromptRules.check(Parent.Model, false, true), Reason.NoPart, "Model without a PrimaryPart")
	eq(HousePromptRules.check(Parent.Other, false, true), Reason.NoPart, "Folder: left Default")
	eq(HousePromptRules.check(Parent.Attachment, false, false), Reason.NoCap, "no cap for the input")
	eq(HousePromptRules.check(Parent.Other, false, false), Reason.NoPart, "no part comes first")
end)

test("given back: a returned prompt is never drawn, even if found Custom", function()
	eq(HousePromptRules.draws(Mark.Returned == Mark.Adopted, false, true), false, "returned")
	eq(HousePromptRules.draws(Mark.Adopted == Mark.Adopted, false, true), true, "adopted")
end)

test("draws: only adopted prompts still Custom, and not once PromptOff", function()
	eq(HousePromptRules.draws(true, false, true), true, "adopted")
	eq(HousePromptRules.draws(true, true, true), false, "adopted, then PromptOff")
	eq(HousePromptRules.draws(true, false, false), false, "adopted, its maker's style put back")
	eq(HousePromptRules.draws(false, false, true), false, "another's Custom prompt")
end)

test("cap: the key on a keyboard, in a key cap", function()
	local text, isKey = HousePromptRules.cap(Input.Keyboard, "E", "ButtonX", TAP)
	eq(text, "E", "text")
	eq(isKey, true, "key cap")
end)

test("cap: the button on a gamepad, less its prefix", function()
	local prefix = HousePromptRules.Name.GamepadPrefix
	local text, isKey = HousePromptRules.cap(Input.Gamepad, "E", prefix .. "X", TAP)
	eq(text, "X", "face button")
	eq(isKey, true, "key cap")
	eq((HousePromptRules.cap(Input.Gamepad, "E", prefix .. "R2", TAP)), "R2", "trigger")
	eq((HousePromptRules.cap(Input.Gamepad, "E", "DPadUp", TAP)), "DPadUp", "no prefix: as named")
	eq((HousePromptRules.cap(Input.Gamepad, "E", prefix, TAP)), prefix, "the prefix alone stays")
end)

test("cap: the tap word on touch, never a key cap", function()
	local text, isKey = HousePromptRules.cap(Input.Touch, "E", "ButtonX", TAP)
	eq(text, TAP, "text")
	eq(isKey, false, "a word")
end)

test("sub-line: the ObjectText, none when empty", function()
	eq(HousePromptRules.subLine("JUMPSTYLE PAIR"), "JUMPSTYLE PAIR", "object text")
	eq(HousePromptRules.subLine(""), nil, "empty")
end)

test("offset: UIOffset px as shares of the billboard's size", function()
	local x, y = HousePromptRules.offset(10, -20, 100, 40)
	eq(x, 0.1, "x")
	eq(y, -0.5, "y")
	local zx, zy = HousePromptRules.offset(10, 10, 0, 0)
	eq(zx, 0, "0 wide")
	eq(zy, 0, "0 tall")
end)

-- stand-in px for the pill's spacing (gap, right padding, column gap) and a key cap's side and inset
local GAP, PAD_RIGHT, UNIT, CAP, KEY_PAD = 8, 20, 4, 28, 8

local function parts(
	capW: number,
	capH: number,
	subW: number?,
	subH: number?,
	scale: number,
	isKey: boolean?
): HousePromptRules.Parts
	return {
		capW = capW,
		capH = capH,
		actionW = 60,
		actionH = 14,
		subW = subW,
		subH = subH,
		padLeft = HousePromptRules.padLeft(isKey ~= false, GAP, PAD_RIGHT),
		gap = GAP,
		padRight = PAD_RIGHT,
		unit = UNIT,
		scale = scale,
	}
end

test("key cap: at least its side square, wider for long words", function()
	local w, h = HousePromptRules.keyCap(9, CAP, KEY_PAD)
	eq(w, CAP, "short key: the side")
	eq(h, CAP, "height: the side")
	local lw, lh = HousePromptRules.keyCap(40, CAP, KEY_PAD)
	eq(lw, 40 + 2 * KEY_PAD, "long key: words and insets")
	eq(lh, CAP, "long key height")
end)

test("size: the cap taller than the action alone", function()
	local w, h = HousePromptRules.size(parts(CAP, CAP, nil, nil, 1))
	eq(w, GAP + CAP + GAP + 60 + PAD_RIGHT, "width")
	eq(h, GAP + CAP + GAP, "height")
end)

test("size: a sub-line widens and deepens the column", function()
	local w, h = HousePromptRules.size(parts(CAP, CAP, 90, 12, 1))
	eq(w, GAP + CAP + GAP + 90 + PAD_RIGHT, "width: the wider sub-line")
	eq(h, GAP + (14 + UNIT + 12) + GAP, "height: the column, taller than the cap")
	local nw = HousePromptRules.size(parts(CAP, CAP, 30, 12, 1))
	eq(nw, GAP + CAP + GAP + 60 + PAD_RIGHT, "a narrower sub-line keeps the action's width")
end)

test("left padding: RowGap before a key cap, the words' padding before the touch word (item 74)", function()
	eq(HousePromptRules.padLeft(true, GAP, PAD_RIGHT), GAP, "a key cap")
	eq(HousePromptRules.padLeft(false, GAP, PAD_RIGHT), PAD_RIGHT, "a word")
end)

test("size: a touch word as the cap", function()
	local w, h = HousePromptRules.size(parts(25, 12, nil, nil, 1, false))
	eq(w, PAD_RIGHT + 25 + GAP + 60 + PAD_RIGHT, "width: the word stands in as far as the action's right end")
	eq(h, GAP + 14 + GAP, "height: the action, taller than the word")
end)

test("size: at the HUD scale, rounded up to whole px", function()
	local w, h = HousePromptRules.size(parts(CAP, CAP, nil, nil, 2))
	eq(w, 2 * (GAP + CAP + GAP + 60 + PAD_RIGHT), "doubled width")
	eq(h, 2 * (GAP + CAP + GAP), "doubled height")
	local fw, fh = HousePromptRules.size(parts(CAP, CAP, nil, nil, 0.75))
	eq(fw, math.ceil(0.75 * (GAP + CAP + GAP + 60 + PAD_RIGHT)), "fractional width")
	eq(fh, math.ceil(0.75 * (GAP + CAP + GAP)), "fractional height")
	eq(fh, 33, "33 from 44 * 0.75")
	local _, hh = HousePromptRules.size(parts(CAP, CAP + 1, nil, nil, 0.5))
	eq(hh, math.ceil((GAP + CAP + 1 + GAP) * 0.5), "45 * 0.5 rounds up")
	eq(hh, 23, "22.5 up to 23")
end)

test("settled: a laid-out size, not a 0 read", function()
	eq(HousePromptRules.settled(120, 44), true, "laid out")
	eq(HousePromptRules.settled(0, 0), false, "before the first layout")
	eq(HousePromptRules.settled(120, 0), false, "0 tall")
	eq(HousePromptRules.settled(0, 44), false, "0 wide")
end)

test("endsHold: the input that began the hold ends it, wherever it is released", function()
	eq(HousePromptRules.endsHold(true, false, false), true, "the same touch")
	eq(HousePromptRules.endsHold(false, false, false), false, "another touch")
	eq(HousePromptRules.endsHold(false, true, true), true, "the mouse button, released off the pill")
	eq(HousePromptRules.endsHold(false, true, false), false, "a touch while the mouse holds")
	eq(HousePromptRules.endsHold(false, false, true), false, "the mouse while a touch holds")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("house prompt tests failed: " .. table.concat(failed, "; "))
end
