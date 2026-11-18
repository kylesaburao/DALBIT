--!strict
-- Offline test of HintRules (ReplicatedStorage/DalbitFood), with the real Kit (Kit comes in as source text with the stubs' host; studio/npc/tests/kitload.luau
-- loads it), Plan straight from studio/build. Each test names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/hint_rules.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local HintRules = require("../../../ReplicatedStorage/DalbitFood/HintRules")
local words = Kit.Food.Eat.Hints
local idle: HintRules.State = { toolOut = false, cookedPiece = false, hot = false, leafOnPlate = false }
local function with(change: { [string]: boolean }): HintRules.State
	local s = table.clone(idle) :: any
	for k, v in change do
		s[k] = v
	end
	return s
end

local passed, failed = 0, {} :: { string }
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test("the hint order is Kit's Hints.Ids", function()
	local all = with({ toolOut = true, cookedPiece = true, hot = true, leafOnPlate = true })
	local seen: { [string]: boolean } = {}
	for _, id in Kit.Settings.Hints.Ids :: { string } do
		assert((HintRules.due(all, seen) :: string?) == id, "expected " .. id .. " next")
		seen[id] = true
	end
	assert(HintRules.due(all, seen) == nil, "a hint after all are seen")
end)

test("device: a gamepad alone is Gamepad, a touch screen without a mouse is Touch, anything else Keyboard", function()
	-- catches a laptop with a touch screen and a mouse told to TAP, and a console pad told to CLICK
	local function input(touch: boolean, mouse: boolean, keyboard: boolean, gamepad: boolean): HintRules.Input
		return { touch = touch, mouse = mouse, keyboard = keyboard, gamepad = gamepad }
	end
	assert(HintRules.device(input(false, false, false, true)) == "Gamepad", "pad alone")
	assert(HintRules.device(input(true, false, false, true)) == "Touch", "a phone with a pad is Touch")
	assert(HintRules.device(input(true, false, false, false)) == "Touch", "a phone")
	assert(HintRules.device(input(true, true, true, false)) == "Keyboard", "a touch laptop")
	assert(HintRules.device(input(false, true, true, true)) == "Keyboard", "a desk with a pad beside it")
end)

test("no hint with no tool out", function()
	assert(
		HintRules.due(with({ cookedPiece = true, hot = true, leafOnPlate = true }), {}) == nil,
		"hinted with no tool"
	)
end)

test("Eat is due on the first tool out", function()
	assert(HintRules.due(with({ toolOut = true }), {}) == "Eat", "no Eat")
end)

test("Wrap needs a cooked piece and a leaf on the plate", function()
	local seen = { Eat = true }
	assert(HintRules.due(with({ toolOut = true, cookedPiece = true }), seen) == nil, "Wrap with no leaf")
	assert(HintRules.due(with({ toolOut = true, leafOnPlate = true }), seen) == nil, "Wrap with no cooked piece")
	assert(HintRules.due(with({ toolOut = true, cookedPiece = true, leafOnPlate = true }), seen) == "Wrap", "no Wrap")
end)

test("Blow needs a hot piece", function()
	local seen = { Eat = true, Wrap = true }
	assert(HintRules.due(with({ toolOut = true, cookedPiece = true }), seen) == nil, "Blow on a cool piece")
	assert(HintRules.due(with({ toolOut = true, cookedPiece = true, hot = true }), seen) == "Blow", "no Blow")
end)

test("a seen hint is never due again and a later one is not held back", function()
	local s = with({ toolOut = true, hot = true })
	assert(HintRules.due(s, { Eat = true }) == "Blow", "Blow held back by a seen Eat")
	assert(HintRules.due(s, { Eat = true, Blow = true }) == nil, "Blow again")
end)

test("no FEED A FRIEND hint exists", function()
	assert(#Kit.Settings.Hints.Ids == 3 and rawget(words, "Feed") == nil, "a feeding hint came back")
end)

test("text: Eat by device, the others one text", function()
	assert(HintRules.text("Eat", "Keyboard", words) == words.Eat.Keyboard, "keyboard")
	assert(HintRules.text("Eat", "Touch", words) == words.Eat.Touch, "touch")
	assert(HintRules.text("Eat", "Gamepad", words) == words.Eat.Gamepad, "gamepad")
	assert(HintRules.text("Wrap", "Touch", words) == words.Wrap, "wrap")
	assert(HintRules.text("Blow", "Gamepad", words) == words.Blow, "blow")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
