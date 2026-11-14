--!strict
-- Offline test of the jog top's scrub arithmetic (DalbitMix/MixScrubRules.luau): the turn to song seconds, the clamp and the
-- backspin and chop classes (brief 61 items 205 and 206). Each test names the failure it catches; the turn length is a
-- stand-in for Kit.Display.JogTurnSeconds and the thresholds are MixConfig's. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_scrub_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixScrubRules = require("../MixScrubRules")

local Kind = MixNames.ScrubKind
local TURN = 2 -- seconds of music per full turn (any value: the rules take it as an argument)
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

test("wrapDegrees returns the shortest signed turn (a hand crossing the top would jump a whole turn)", function()
	expect(MixScrubRules.wrapDegrees(350) == -10 and MixScrubRules.wrapDegrees(-350) == 10)
	expect(MixScrubRules.wrapDegrees(10) == 10 and MixScrubRules.wrapDegrees(0) == 0)
	expect(MixScrubRules.wrapDegrees(180) == 180 and MixScrubRules.wrapDegrees(-180) == 180)
	expect(MixScrubRules.wrapDegrees(720 + 30) == 30)
end)

test(
	"a full turn moves one turn length of music, clockwise forward and counterclockwise back (the track follows the hand)",
	function()
		expect(MixScrubRules.seconds(360, TURN) == TURN and MixScrubRules.seconds(-180, TURN) == -TURN / 2)
		expect(MixScrubRules.follow(10, 90, TURN) == 10 + TURN / 4)
		expect(MixScrubRules.follow(10, -90, TURN) == 10 - TURN / 4)
		expect(MixScrubRules.follow(10, 350, TURN) == 10 - TURN * 10 / 360, "a turn over the top was not wrapped")
	end
)

test("the target is held inside the track (a scrub past either end would seek out of range)", function()
	expect(MixScrubRules.follow(0.2, -90, TURN, 100) == 0)
	expect(MixScrubRules.follow(99.8, 90, TURN, 100) == 100)
	expect(MixScrubRules.clampTarget(-5, 100) == 0 and MixScrubRules.clampTarget(150, 100) == 100)
	expect(MixScrubRules.clampTarget(150, nil) == 150 and MixScrubRules.clampTarget(5, 0) == 0)
end)

test(
	"a backward step is a backspin at the fast speed, a chop at the slow one and nothing under it (the sounds follow the hand's speed)",
	function()
		local dt = 0.1
		expect(MixScrubRules.kind(-MixConfig.Scrub.BackspinSpeed * dt, dt) == Kind.Backspin)
		expect(MixScrubRules.kind(-MixConfig.Scrub.BackspinSpeed * dt * 2, dt) == Kind.Backspin)
		expect(MixScrubRules.kind(-MixConfig.Scrub.ChopSpeed * dt, dt) == Kind.Chop)
		expect(MixScrubRules.kind(-MixConfig.Scrub.BackspinSpeed * dt * 0.99, dt) == Kind.Chop)
		expect(MixScrubRules.kind(-MixConfig.Scrub.ChopSpeed * dt * 0.99, dt) == Kind.None)
	end
)

test(
	"a forward or still step is never an event and a zero or tiny dt cannot make a huge speed (a first step would otherwise always backspin)",
	function()
		expect(MixScrubRules.kind(5, 0.1) == Kind.None and MixScrubRules.kind(0, 0.1) == Kind.None)
		expect(MixScrubRules.kind(-0.001, 0) == Kind.None, "a tiny step at dt 0 counted")
		expect(MixScrubRules.kind(-0.001, -1) == Kind.None)
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
