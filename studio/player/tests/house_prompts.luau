--!strict
-- Offline tests for the house prompt look's rules (studio/player/client/HousePromptRules.luau): which prompts are
-- restyled and drawn, which parents a drawn prompt stands on and when one is given back to Roblox's style, what the
-- cap shows per input, the sub-line, the billboard's offset, the pill's size from its parts, which released input
-- ends the pill's hold, and fixed flush end geometry across the screen matrix. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/house_prompts.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HousePromptRules = require("../client/HousePromptRules")
local Font = require("../client/HudFontMetrics")
local TypeRules = require("../client/HudTypeRules")
local Residence = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules")
local Names = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names")
local KitArg = require("./kit_arg")
local ScreenMatrix = require("./screen_matrix")

local Kit = KitArg.load(...)

local Input = HousePromptRules.Input
local Mark = HousePromptRules.Mark
local Parent = HousePromptRules.Parent
local Reason = HousePromptRules.Reason
local TAP = "tap word" -- stand-in for Kit's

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

local CAP, KEY_PAD = Kit.Display.KeyCapSize, Kit.Display.KeyPaddingX
test("key cap: at least its side square, wider for long words", function()
	local w, h = HousePromptRules.keyCap(9, CAP, KEY_PAD)
	eq(w, CAP, "short key: the side")
	eq(h, CAP, "height: the side")
	local lw, lh = HousePromptRules.keyCap(40, CAP, KEY_PAD)
	eq(lw, 40 + 2 * KEY_PAD, "long key: words and insets")
	eq(lh, CAP, "long key height")
end)

test("endsHold: the input that began the hold ends it, wherever it is released", function()
	eq(HousePromptRules.endsHold(true, false, false), true, "the same touch")
	eq(HousePromptRules.endsHold(false, false, false), false, "another touch")
	eq(HousePromptRules.endsHold(false, true, true), true, "the mouse button, released off the pill")
	eq(HousePromptRules.endsHold(false, true, false), false, "a touch while the mouse holds")
	eq(HousePromptRules.endsHold(false, false, true), false, "the mouse while a touch holds")
end)

local function promptLook(phone: boolean): HousePromptRules.Look
	local D = Kit.Display
	return {
		Prompt = if phone then D.ScreenCompactPrompt else D.ScreenPrompt,
		PromptText = if phone then D.ScreenCompactPromptText else D.ScreenPromptText,
		PromptPad = if phone then D.ScreenCompactPromptPad else D.ScreenPromptPad,
		PromptGap = D.ScreenPromptGap,
		Meta = if phone then D.ScreenCompactMeta else D.ScreenMeta,
	}
end

test("a flush key and fixed height through new words, long details and their removal", function()
	local D = Kit.Display
	for _, screen in ScreenMatrix.Screens do
		local look = promptLook(screen.phone)
		local single = HousePromptRules.layout("MENU", "", screen.w, look)
		local long = string.rep("TABLE ", screen.w)
		local pair = HousePromptRules.layout("MENU", long, screen.w, look)
		local changed = HousePromptRules.layout(long, "", screen.w, look)
		eq(single.start, single.h + D.ScreenPromptGap, screen.name .. " flush cap")
		eq(single.h >= D.ScreenTarget, true, screen.name .. " target")
		eq(pair.h, single.h, screen.name .. " add detail")
		eq(changed.h, single.h, screen.name .. " remove detail")
		eq(pair.action, single.action, screen.name .. " preserve action")
		assert(pair.w <= screen.w and changed.w <= screen.w, screen.name)
		assert(pair.detail ~= "" and changed.action ~= "", screen.name)
		for _, row in { single, pair, changed } do
			assert(row.start + row.column <= row.w - look.PromptGap, screen.name .. " end padding")
			assert(row.column > TypeRules.box(row.action, look.PromptText, Font.width), screen.name .. " action")
			assert(row.column > TypeRules.box(row.detail, look.Meta, Font.width), screen.name .. " detail")
		end
	end
end)

test("bedroom controls fit the measured text without changing the pill or caption", function()
	local state = Residence.room(Names.Room.Suite02)
	local brightness = Residence.label(state, Names.Control.Brightness)
	eq(brightness, "BRIGHTNESS", "full caption")
	local words = { "SLEEP", "SIT UP", "LEAN CLOSER", "LEAN AWAY", "LIE DOWN", "SOAK", "RECLINE" }
	for _, control: Names.Control in Residence.Kinds.control do
		local room = Residence.room(Names.Room.Suite02)
		local seen: { [string]: boolean } = {}
		local word = Residence.label(room, control)
		while not seen[word] do
			seen[word] = true
			table.insert(words, word)
			Residence.control(room, control)
			word = Residence.label(room, control)
		end
	end
	for _, screen in ScreenMatrix.Screens do
		local look = promptLook(screen.phone)
		-- Suite 02 settled TextBounds.X and outer billboard widths measured in Play.
		local measured = if screen.phone then 80 else 85
		local pill = HousePromptRules.layout(brightness, "", screen.w, look)
		eq(pill.w, if screen.phone then 153 else 168, screen.name .. " width")
		assert(pill.column >= TypeRules.boxOf(measured), screen.name .. " measured BRIGHTNESS")
		for _, word in words do
			local row = HousePromptRules.layout(word, "", screen.w, look)
			eq(row.action, word, screen.name .. " action")
			local box = TypeRules.box(word, look.PromptText, Font.width)
			eq(row.w, row.start + box + look.PromptPad, screen.name .. " hit target")
			assert(row.column > box and row.start + row.column <= row.w - look.PromptGap, word)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("house prompt tests failed: " .. table.concat(failed, "; "))
end
