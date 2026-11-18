--!strict
-- Offline tests for PlayKitGoRules and PlayKitSkyRules (brief 70 item 2). They catch: a teleport key list that drops a
-- panel key with a landing, keeps one with none or repeats one; an unknown key not refused with the known keys named;
-- a root rise that ignores HipHeight or half the root; a sky cue list missing the cycle cue or unsorted; an invalid
-- cue accepted; and a cue's ease read as over before its seconds pass. Test data only. Run from the repo root:
--     luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PlayKitGoRules = require("../PlayKitGoRules")
local PlayKitSkyRules = require("../PlayKitSkyRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		table.insert(failed, name)
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

-- a point stand-in: the rules only pass landings through
type Point = { n: number }
local landings: { [string]: Point } = { A = { n = 1 }, B = { n = 2 }, Z = { n = 3 }, C = { n = 4 } }

test("keys: panel order first, then the rest sorted; no landing dropped, none repeated", function()
	local keys = PlayKitGoRules.keys({ "B", "Q", "A", "B" }, landings)
	assert(table.concat(keys, " ") == "B A C Z", table.concat(keys, " "))
end)

test("resolve: a known key lands, an unknown one names the known keys", function()
	local spot = PlayKitGoRules.resolve("Z", landings)
	assert(spot ~= nil and spot.n == 3)
	local none, why = PlayKitGoRules.resolve("X", landings)
	assert(none == nil and why ~= nil and string.find(why, "A B C Z", 1, true) ~= nil, tostring(why))
end)

test("rootRise: HipHeight and half the root", function()
	assert(PlayKitGoRules.rootRise(2, 3) == 3.5)
end)

test("cues: sorted key names, then the cycle cue", function()
	local cues = PlayKitSkyRules.cues({ "Night", "Golden" }, "Cycle")
	assert(table.concat(cues, " ") == "Golden Night Cycle", table.concat(cues, " "))
end)

test("check: a valid cue passes, an invalid one lists the valid", function()
	local cues = { "Golden", "Cycle" }
	assert(PlayKitSkyRules.check("Golden", cues) == nil)
	local why = PlayKitSkyRules.check("Dusk", cues)
	assert(why ~= nil and string.find(why, "Golden Cycle", 1, true) ~= nil, tostring(why))
end)

test("ready: over only once the ease has passed; a cue never applied is ready", function()
	assert(not PlayKitSkyRules.ready(10, 0, 20))
	assert(PlayKitSkyRules.ready(20, 0, 20))
	assert(PlayKitSkyRules.ready(0, nil, 20))
end)

test("applied: only a CueAt at or after the set time counts; a missing or older one does not", function()
	assert(not PlayKitSkyRules.applied(nil, 10))
	assert(not PlayKitSkyRules.applied(9.9, 10))
	assert(PlayKitSkyRules.applied(10, 10))
	assert(PlayKitSkyRules.applied(11, 10))
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
