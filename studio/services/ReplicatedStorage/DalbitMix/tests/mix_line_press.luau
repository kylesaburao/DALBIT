--!strict
-- Offline test of a DJ LINE panel press waiting on the server (DalbitMix/MixLinePress.luau; the DjLine board's states 15 and 16):
-- at rest for PendingSeconds, then waiting (dimmed, pulsing, further presses ignored) until the line answers; a JOIN or LEAVE
-- the line never answers reads COULDN'T JOIN for the notice's time; any other press goes back to rest. Every time is read
-- from MixLineConfig. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_press.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineConfig = require("../MixLineConfig")
local MixLinePress = require("../MixLinePress")
local MixNames = require("../MixNames")

local Look = MixLinePress.Look
local Verb = MixNames.Verb
local P = MixLineConfig.Panel
local NOTICE = MixLineConfig.Notice.Seconds
local NOW = 1000
local EPS = 1e-3

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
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

test("no press: at rest, never busy, no change to wait for", function()
	local p = MixLinePress.new()
	expect(MixLinePress.look(p, NOW) == Look.Rest and not MixLinePress.busy(p, NOW), "a fresh press is out")
	expect(MixLinePress.nextChange(p, NOW) == nil, "a fresh press waits for something")
end)

test("a JOIN: at rest for PendingSeconds (no flicker), then waiting, busy all the while", function()
	local p = MixLinePress.new()
	MixLinePress.press(p, Verb.JoinLine, NOW)
	expect(MixLinePress.look(p, NOW + P.PendingSeconds - EPS) == Look.Rest, "dimmed before PendingSeconds")
	expect(MixLinePress.busy(p, NOW), "a second press is taken before PendingSeconds")
	expect(MixLinePress.nextChange(p, NOW) == NOW + P.PendingSeconds, "the dim comes at no set time")
	expect(MixLinePress.look(p, NOW + P.PendingSeconds) == Look.Waiting, "not waiting after PendingSeconds")
	expect(MixLinePress.busy(p, NOW + P.PendingSeconds), "a second press is taken while waiting")
end)

test("an answer ends the wait at once: back at rest, not busy", function()
	local p = MixLinePress.new()
	MixLinePress.press(p, Verb.JoinLine, NOW)
	MixLinePress.answer(p)
	local later = NOW + P.PendingSeconds
	expect(MixLinePress.look(p, later) == Look.Rest and not MixLinePress.busy(p, later), "the answer is ignored")
end)

test("a JOIN or LEAVE with no answer reads COULDN'T JOIN for the notice's time, then rests", function()
	local told: { string } = { Verb.JoinLine, Verb.LeaveLine }
	for _, verb in told do
		local p = MixLinePress.new()
		MixLinePress.press(p, verb, NOW)
		local at = NOW + P.AnswerSeconds
		expect(MixLinePress.look(p, at - EPS) == Look.Waiting, verb .. ": refused early")
		expect(MixLinePress.look(p, at) == Look.Refused, verb .. ": no COULDN'T JOIN")
		expect(not MixLinePress.busy(p, at), verb .. ": busy while refused, so JOIN can't be pressed again")
		expect(MixLinePress.nextChange(p, at) == at + NOTICE, verb .. ": the refusal never ends")
		expect(MixLinePress.look(p, at + NOTICE) == Look.Rest, verb .. ": the refusal outlives the notice's time")
	end
end)

test("any other press with no answer goes back to rest: no COULDN'T JOIN for a vote", function()
	local p = MixLinePress.new()
	MixLinePress.press(p, Verb.VoteYes, NOW)
	local at = NOW + P.AnswerSeconds
	expect(MixLinePress.look(p, at) == Look.Rest, "a vote reads COULDN'T JOIN")
	expect(MixLinePress.nextChange(p, at) == nil, "a vote's press waits on")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
