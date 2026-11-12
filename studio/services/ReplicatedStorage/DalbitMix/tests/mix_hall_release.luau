--!strict
-- Offline test of when the DJ system gives the hall back to the house (DalbitMix/MixHallRelease.luau, brief 61 items 153.2 and
-- 146.3) over the real MixLineRules. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_hall_release.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixHallRelease = require("../MixHallRelease")
local MixLineRules = require("../MixLineRules")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local DJ, NEXT = 11, 22
local NOW = 1000
local HELD, NOT_HELD = true, false

-- a line with a DJ on the decks
local function onDecks(): MixLineRules.Line
	local line = MixLineRules.new()
	MixLineRules.join(line, DJ, NOW)
	MixLineRules.takeDecks(line, DJ, NOW)
	return line
end

test("an empty line while the house holds the decks releases the hall (the hall stayed claimed for good)", function()
	expect(MixHallRelease.due(HELD, MixLineRules.new()), "no release with nobody on, called, waiting or incoming")
end)

test("the house not holding the decks keeps the hall (a release with a DJ's music still playing)", function()
	expect(not MixHallRelease.due(NOT_HELD, MixLineRules.new()), "released while the house holds nothing")
end)

test(
	"someone waiting in the line keeps the hall while the house holds (the next DJ found the house music back)",
	function()
		local line = MixLineRules.new()
		MixLineRules.join(line, NEXT, NOW)
		expect(#line.queue == 1 and line.turn == nil, "the rig's line is not one player waiting")
		expect(not MixHallRelease.due(HELD, line), "released with a player waiting")
	end
)

test("a DJ on the decks keeps the hall (a take that arrives while a release is due wins)", function()
	local line = onDecks()
	expect(line.turn ~= nil and #line.queue == 0, "the rig's DJ is not on the decks")
	expect(not MixHallRelease.due(HELD, line), "released under a DJ on the decks")
end)

test(
	"a paused line counts as empty: the hall goes back to the house with players still waiting (the event night)",
	function()
		local line = MixLineRules.new()
		MixLineRules.join(line, NEXT, NOW)
		MixLineRules.setClosed(line, true, NOW, {})
		expect(#line.queue == 1 and line.turn == nil, "the paused line is not one player waiting")
		expect(MixHallRelease.due(HELD, line), "a paused line kept the hall from the house")
		MixLineRules.setClosed(line, false, NOW, {})
		expect(line.turn == nil and line.entries[NEXT].calledAt ~= nil, "resuming did not call the player waiting")
		expect(not MixHallRelease.due(HELD, line), "released with a player called after the line resumed")
	end
)

test("the release waits for the held deck's end, and an end already passed or unknown releases now", function()
	expect(MixHallRelease.at(NOW + 90, NOW) == NOW + 90, "the release did not wait for the held deck's end")
	expect(MixHallRelease.at(NOW - 5, NOW) == NOW, "an end in the past released in the past")
	expect(MixHallRelease.at(nil, NOW) == NOW, "an unknown end did not release now")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_hall_release: " .. #failed .. " failed")
end
