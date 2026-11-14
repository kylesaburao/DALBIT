--!strict
-- Offline tests for a sky car's Dests attribute's reading (ReplicatedStorage.DalbitSkyCar.SkyCarDests). They catch a
-- destination lost or reordered, a name cut at its spaces, a malformed piece taken as a bay (a raw key on screen) or
-- not counted, and an empty attribute read as one empty destination. The text is built from SkyCarNames.Dests'
-- separators, never written out. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_dests.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarDests = require("../SkyCarDests")
local SkyCarNames = require("../SkyCarNames")

local SEP = SkyCarNames.Dests

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- test data: two bays as a car's Dests would carry them
local function pair(key: string, name: string): string
	return key .. SEP.Pair .. name
end

test("two destinations in order, names with spaces kept", function()
	local text = pair("TestAway", "TEST AWAY") .. SEP.Entry .. pair("TestHome", "TEST HOME BAY")
	local dests, bad = SkyCarDests.decode(text)
	assert(bad == 0, "no fault: " .. bad)
	assert(#dests == 2, "two: " .. #dests)
	assert(dests[1].key == "TestAway" and dests[1].name == "TEST AWAY", "the first")
	assert(dests[2].key == "TestHome" and dests[2].name == "TEST HOME BAY", "the second")
end)

test("an empty attribute is no destination and no fault", function()
	local dests, bad = SkyCarDests.decode("")
	assert(#dests == 0 and bad == 0, "none")
end)

test("malformed pieces are left out and counted", function()
	local text = table.concat({ "NoPair", pair("", "NO KEY"), pair("NoName", ""), pair("Good", "GOOD") }, SEP.Entry)
	local dests, bad = SkyCarDests.decode(text)
	assert(bad == 3, "three faults: " .. bad)
	assert(#dests == 1 and dests[1].key == "Good", "the good one alone")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_dests: " .. table.concat(failed, ", "))
end
