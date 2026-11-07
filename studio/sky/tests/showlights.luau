--!strict
-- Offline tests for the show venues' LIGHTS and LASERS requests (the pure module studio/sky/SkyShowLights.luau): a word
-- alone and a venue's id with the word are taken, anything else refused; each venue's presses are their own control, an
-- own-channel word its own within its venue; a chat command names a word only; set applies the word with the venue
-- named, or none. The words, ids and players are the tests' own. Run from the repo root:
--     luau studio/sky/tests/showlights.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyShowLights = require("../SkyShowLights")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local WORDS = { "Strobe", "Fog", "Auto" }
local IDS = { "club", "arena" }
local OWN = { "Fog" }
local SEP = " "

-- the tests' stand-in for a requesting player: set passes it through untouched
type Who = { name: string }
type Last = { word: string?, venue: string?, player: Who? }

-- a target whose apply records its last call
local function made(): (SkyShowLights.Target<Who>, Last)
	local last: Last = { word = nil, venue = nil, player = nil }
	local target = SkyShowLights.target(WORDS, IDS, OWN, SEP, function(word: string, venueId: string?, player: Who)
		last.word, last.venue, last.player = word, venueId, player
	end)
	return target, last
end

test("read: a word alone, a venue with its word, anything else refused", function()
	local word, id = SkyShowLights.read("Strobe", WORDS, IDS, SEP)
	eq(word, "Strobe", "alone: the word")
	eq(id, nil, "alone: no venue")
	word, id = SkyShowLights.read("arena Fog", WORDS, IDS, SEP)
	eq(word, "Fog", "the word")
	eq(id, "arena", "the venue")
	eq((SkyShowLights.read("moon Fog", WORDS, IDS, SEP)), nil, "a venue that isn't one")
	eq((SkyShowLights.read("arena Spin", WORDS, IDS, SEP)), nil, "a word that isn't one")
	eq((SkyShowLights.read("arena Fog extra", WORDS, IDS, SEP)), nil, "three words")
	eq((SkyShowLights.read("Fog arena", WORDS, IDS, SEP)), nil, "the word first")
	eq((SkyShowLights.read("", WORDS, IDS, SEP)), nil, "nothing")
end)

test("ok and chat: the value as sent, chat a word alone", function()
	local target = made()
	eq(target.ok("club Strobe"), "club Strobe", "a venue's press")
	eq(target.ok("Auto"), "Auto", "a word alone")
	eq(target.ok("club"), nil, "a venue alone")
	eq(target.chat("strobe"), "Strobe", "a chat word in any case")
	eq(target.chat("club strobe"), nil, "chat names no venue")
end)

test("control: each venue its own, an own-channel word its own within it", function()
	local target = made()
	local control = target.control :: (string) -> string?
	eq(control("Strobe"), nil, "a word alone: the request's one control")
	eq(control("Fog"), "Fog", "an own-channel word alone")
	eq(control("club Strobe"), "club", "a venue's cue")
	eq(control("club Auto"), "club", "the cues share their venue's")
	eq(control("club Fog"), "club Fog", "an own channel in a venue")
	eq(control("arena Strobe") ~= control("club Strobe"), true, "another venue's press never waits on it")
end)

test("set: the word with its venue, or none; a value that isn't one applies nothing", function()
	local target, last = made()
	local who: Who = { name = "staff" }
	target.set("arena Strobe", who)
	eq(last.word, "Strobe", "the word")
	eq(last.venue, "arena", "the venue")
	eq(last.player, who, "the player")
	target.set("Fog", who)
	eq(last.word, "Fog", "a word alone")
	eq(last.venue, nil, "no venue: the caller's venueOf")
	last.word = nil
	target.set("moon Fog", who)
	eq(last.word, nil, "refused: nothing applied")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
