--!strict
-- Offline test of what a bite shows and sounds like to those nearby (brief 74 items 1, 2 and 4): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau (the BiteMoment payload, whose sound plays where, the
-- word's range, the heat of a Tool's copy and of a piece laid on a plate). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/eat_fx_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own sounds and seconds, so the expectations don't move when Kit's are tuned.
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

local SOUNDS = { Nod = "toast", Huff = "exhale", NewWrap = "clink" }
local MOMENT = EatDepthNames.MOMENT
local HOT = 5
local function piece(downAt: number?, frozen: boolean?): any
	return { class = "Pork", secs1 = 1, secs2 = 1, frozen = frozen ~= false, downAt = downAt }
end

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
	local wrap = { kind = MOMENT.NewWrap, reaction = "Huff" }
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

-- catches: steam on a cooled or blown Tool, or none on a hot one
test("a Tool is hot until its ToolHotUntil, and not for a missing or past one", function()
	eq(EatFxRules.toolHotUntil(100, 99), 100, "hot")
	eq(EatFxRules.toolHotUntil(100, 100), nil, "at its end")
	eq(EatFxRules.toolHotUntil(100, 101), nil, "cooled by time or a blow, which sets it to the blow's moment")
	eq(EatFxRules.toolHotUntil(nil, 1), nil, "none")
	eq(EatFxRules.toolHotUntil("soon", 1), nil, "not a number")
end)

-- catches: steam on a blown, unfrozen or time-cooled piece, or none while it is hot
test("a frozen piece on a plate steams for Seconds after it left the grill, never a blown or unfrozen one", function()
	eq(EatFxRules.plateHotUntil(piece(10), nil, HOT, 12), 10 + HOT, "hot")
	eq(EatFxRules.plateHotUntil(piece(10), nil, HOT, 15), nil, "cooled by time")
	eq(EatFxRules.plateHotUntil(piece(10), 11, HOT, 12), nil, "blown cool")
	eq(EatFxRules.plateHotUntil(piece(10, false), nil, HOT, 12), nil, "not frozen: still on the grill")
	eq(EatFxRules.plateHotUntil(piece(nil), nil, HOT, 12), nil, "no DownAt")
	eq(EatFxRules.plateHotUntil(piece(10), "never", HOT, 12), 10 + HOT, "a non-number CooledAt is no blow")
end)

-- a table entry's attributes as the server lays a frozen grill piece (Grill.ATTR names), the test's own entry names
local COOLED, HELD = "CooledAt", "Held"
local function entry(over: { [string]: any }?): { [string]: any }
	local attrs: { [string]: any } = { Class = "Pork", DownAt = 10, Secs1 = 1, Secs2 = 1, Frozen = true }
	if over ~= nil then
		for k, v in over do
			attrs[k] = v
		end
	end
	return attrs
end

-- catches: steam on a dish, a piece still on the grill or a piece in a hand (whose Tool steams)
test("a table entry steams while it is a frozen grill piece laid down, hot and not blown", function()
	eq(EatFxRules.entryHotUntil(entry(), COOLED, HELD, HOT, 12), 10 + HOT, "laid on a plate")
	eq(EatFxRules.entryHotUntil(entry(), COOLED, HELD, HOT, 20), nil, "cooled by time")
	eq(EatFxRules.entryHotUntil(entry({ CooledAt = 11 }), COOLED, HELD, HOT, 12), nil, "blown cool, then laid down")
	eq(EatFxRules.entryHotUntil(entry({ Held = true }), COOLED, HELD, HOT, 12), nil, "in a hand: its Tool steams")
	eq(EatFxRules.entryHotUntil(entry({ Frozen = false }), COOLED, HELD, HOT, 12), nil, "still on the grill")
	eq(EatFxRules.entryHotUntil({ Pivot = 1 }, COOLED, HELD, HOT, 12), nil, "a dish, no grill piece")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("eat_fx_rules: " .. table.concat(failed, ", "))
end
