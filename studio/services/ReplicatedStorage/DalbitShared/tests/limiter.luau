--!strict
-- Offline tests for the shared per-sender rate limit Limiter (ReplicatedStorage.DalbitShared.Limiter). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/limiter.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The gaps are the
-- tests' own, so a Kit change never breaks a rule's test.
local Limiter = require("../Limiter")
local SayOnce = require("../SayOnce")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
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

local GAPS = { pick = 0.5, sip = 1 }

local function quiet(): ({ string }, SayOnce.Say)
	local out: { string } = {}
	return out, SayOnce.new(function(message: string)
		table.insert(out, message)
	end)
end

test("an act goes through once per gap", function()
	local _, say = quiet()
	local l = Limiter.new(GAPS, say)
	eq(l.allow("p1", "pick", 10), true, "the first")
	eq(l.allow("p1", "pick", 10.2), false, "inside the gap")
	eq(l.allow("p1", "pick", 10.5), true, "at the gap")
end)

test("a refused act never moves the last time", function()
	local _, say = quiet()
	local l = Limiter.new(GAPS, say)
	eq(l.allow("p1", "sip", 0), true, "the first")
	eq(l.allow("p1", "sip", 0.9), false, "refused")
	eq(l.allow("p1", "sip", 1), true, "a gap after the first, not after the refused")
end)

test("acts and senders are counted apart", function()
	local _, say = quiet()
	local l = Limiter.new(GAPS, say)
	eq(l.allow("p1", "pick", 0), true, "p1 pick")
	eq(l.allow("p1", "sip", 0), true, "p1 sip, another act")
	eq(l.allow("p2", "pick", 0), true, "p2 pick, another sender")
	eq(l.allow("p2", "pick", 0.1), false, "p2 pick again")
end)

test("an unknown act is refused and warned of once", function()
	local out, say = quiet()
	local l = Limiter.new(GAPS, say)
	eq(l.allow("p1", "throw", 0), false, "refused")
	eq(l.allow("p1", "throw", 100), false, "still refused")
	eq(l.allow("p1", "juggle", 0), false, "another unknown")
	eq(#out, 2, "one warning per unknown act")
end)

test("forget drops a sender's record", function()
	local _, say = quiet()
	local l = Limiter.new(GAPS, say)
	eq(l.allow("p1", "pick", 5), true, "the first")
	l.forget("p1")
	eq(l.allow("p1", "pick", 5.1), true, "a rejoin starts fresh")
	eq(l.allow("p2", "pick", 5.1), true, "forgetting one unknown sender is harmless")
	l.forget("nobody")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("limiter tests failed: " .. table.concat(failed, ", "))
end
