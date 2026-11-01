--!strict
-- Offline tests for the house prompt look's rules (studio/player/client/HousePromptRules.luau): which prompts are
-- restyled and drawn, which parents a drawn prompt stands on and when one is given back to Roblox's style, what the
-- cap shows per input, the sub-line, and the billboard's offset. The KeyCode names are
-- Roblox's Enum.KeyCode names; the tap word stands for Kit's. Run from the repo root:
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("house prompt tests failed: " .. table.concat(failed, "; "))
end
