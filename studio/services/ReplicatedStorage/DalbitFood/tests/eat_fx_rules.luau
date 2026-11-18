--!strict
-- Offline test of what a bite shows and sounds like to those nearby (brief 74 items 2 and 4): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau (the BiteMoment payload, whose sound plays where, the
-- word's range). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/eat_fx_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own sounds, so the expectations don't move when Kit's are tuned.
local EatDepthNames = require("../EatDepthNames")
local EatFxRules = require("../EatFxRules")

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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local SOUNDS = { Nod = "toast", Grimace = "exhale", NewWrap = "clink" }
local MOMENT = EatDepthNames.MOMENT

-- catches: a client acting on a payload's reaction that is no sound key, or losing the kind of a good one
test("a payload parses to its kind and a known reaction; an unknown reaction is dropped, the kind kept", function()
	local m = EatFxRules.parse(true, { kind = MOMENT.Perfect, reaction = "Nod" }, SOUNDS)
	assert(m ~= nil, "a parsed moment")
	eq(m.kind, MOMENT.Perfect)
	eq(m.reaction, "Nod")
	local odd = EatFxRules.parse(true, { kind = MOMENT.Bite, reaction = "Dance" }, SOUNDS)
	assert(odd ~= nil, "a parsed moment")
	eq(odd.kind, MOMENT.Bite)
	eq(odd.reaction, nil, "a reaction that is no sound key")
end)

-- catches: a forged BiteMoment (a non-Model character, a string, an unknown kind) reaching the word or the sound
test("a forged payload is dropped: no Model, not a table, an unknown or missing kind", function()
	eq(EatFxRules.parse(false, { kind = MOMENT.Bite }, SOUNDS), nil, "no Model")
	eq(EatFxRules.parse(true, "Perfect", SOUNDS), nil, "a string")
	eq(EatFxRules.parse(true, nil, SOUNDS), nil, "nil")
	eq(EatFxRules.parse(true, { kind = "Godmode" }, SOUNDS), nil, "unknown kind")
	eq(EatFxRules.parse(true, { reaction = "Nod" }, SOUNDS), nil, "no kind")
	eq(EatFxRules.parse(true, { kind = { MOMENT.Perfect } }, SOUNDS), nil, "a table kind")
end)

-- catches: the eater hearing its own reaction twice, or a NEW WRAP going silent for anyone
test("others hear the reaction; the eater, who played it on pressing, hears only a NEW WRAP's", function()
	local nod = { kind = MOMENT.Perfect, reaction = "Nod" }
	eq(EatFxRules.soundKey(nod, false, "NewWrap"), "Nod", "another player's client")
	eq(EatFxRules.soundKey(nod, true, "NewWrap"), nil, "the eater's own client")
	local wrap = { kind = MOMENT.NewWrap, reaction = "Grimace" }
	eq(EatFxRules.soundKey(wrap, true, "NewWrap"), "NewWrap", "the eater hears the wrap")
	eq(EatFxRules.soundKey(wrap, false, "NewWrap"), "NewWrap", "others hear the wrap")
	eq(EatFxRules.soundKey({ kind = MOMENT.Bite }, false, "NewWrap"), nil, "a plain bite has no reaction")
end)

-- catches: the PERFECT chime at full volume, or a plain bite playing quietly
test("a PERFECT bite plays at the word's volume share, any other at full", function()
	eq(EatFxRules.soundShare({ kind = MOMENT.Perfect }, 0.4), 0.4)
	eq(EatFxRules.soundShare({ kind = MOMENT.Bite }, 0.4), 1)
	eq(EatFxRules.soundShare({ kind = MOMENT.NewWrap }, 0.4), 1)
end)

-- catches: the word shown past its reach, or hidden on its edge
test("the word shows within the reach, on its edge too", function()
	eq(EatFxRules.wordShown(10, 40), true)
	eq(EatFxRules.wordShown(40, 40), true, "on the edge")
	eq(EatFxRules.wordShown(40.1, 40), false)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eat_fx_rules: " .. table.concat(failed, ", "))
end
