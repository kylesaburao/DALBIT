--!strict
-- Offline tests for the profile Request remote's admission ProfileRequests
-- (ServerScriptService.DalbitProfile.ProfileRequests), composed with the shared limiter Limiter and SayOnce as the profile
-- server composes them (review F3-02): junk never reaches the limiter, and each action applies at most one per gap.
-- Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The actions, the gap
-- and the clock are the tests' own, so a Kit change never breaks a rule's test.
local ProfileRequests = require("../ProfileRequests")
local Limiter = require("../../../ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../../ReplicatedStorage/DalbitShared/SayOnce")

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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local ACTIONS: ProfileRequests.Actions = {
	Buy = "Buy",
	Gift = "Gift",
	Equip = "Equip",
	Hold = "Hold",
	BuyRobux = "BuyRobux",
	FreeMoment = "FreeMoment",
	UnlockRole = "UnlockRole",
}
local GAP = 0.25 -- a binary fraction, so a time exactly one gap on adds up exactly
local D = ProfileRequests.Dropped

-- a server's wiring: one limiter keyed by the player, its said warnings recorded by reason
type Rig = {
	admit: (who: string, action: unknown, now: number) -> string?,
	forget: (who: string) -> (),
	said: { [string]: string },
	warnings: { string },
}
local function rig(): Rig
	local gaps = ProfileRequests.requestGaps(ACTIONS, GAP)
	local warnings: { string } = {}
	local function record(message: string)
		table.insert(warnings, message)
	end
	local limiter: Limiter.Limiter<string> = Limiter.new(gaps, SayOnce.new(record))
	local said: { [string]: string } = {}
	local sayOnce = SayOnce.new(record)
	local function say(reason: string, message: string)
		said[reason] = message
		sayOnce(reason, message)
	end
	return {
		admit = function(who: string, action: unknown, now: number): string?
			return ProfileRequests.admit(action, gaps, function(a: string): boolean
				return limiter.allow(who, a, now)
			end, say)
		end,
		forget = limiter.forget,
		said = said,
		warnings = warnings,
	}
end

local function never(_: string): boolean
	error("reached the limiter", 2)
end

test("the gaps hold every action and nothing else", function()
	local gaps = ProfileRequests.requestGaps(ACTIONS, GAP)
	for _, name in
		{
			ACTIONS.Buy,
			ACTIONS.Gift,
			ACTIONS.Equip,
			ACTIONS.Hold,
			ACTIONS.BuyRobux,
			ACTIONS.FreeMoment,
			ACTIONS.UnlockRole,
		}
	do
		eq(gaps[name], GAP, name)
	end
	local count = 0
	for _ in gaps do
		count += 1
	end
	eq(count, 7, "the gaps count")
end)

test("junk never reaches the limiter and is warned under its fixed reason", function()
	local gaps = ProfileRequests.requestGaps(ACTIONS, GAP)
	local long = string.rep("x", 100000)
	local cases: { { value: unknown, reason: string } } = {
		{ value = nil, reason = D.NotText },
		{ value = 0 / 0, reason = D.NotText },
		{ value = {}, reason = D.NotText },
		{ value = true, reason = D.NotText },
		{ value = "Steal", reason = D.NoAction },
		{ value = long, reason = D.NoAction },
		{ value = "buy", reason = D.NoAction },
	}
	for i, case in cases do
		local said: { [string]: string } = {}
		local got = ProfileRequests.admit(case.value, gaps, never, function(reason: string, message: string)
			said[reason] = message
		end)
		eq(got, nil, "case " .. i .. " admitted")
		eq(said[case.reason] ~= nil, true, "case " .. i .. " said " .. case.reason)
		eq(string.find(said[case.reason], long, 1, true), nil, "case " .. i .. " carries the client's value")
		eq(string.find(said[case.reason], "Steal", 1, true), nil, "case " .. i .. " carries the client's value")
	end
end)

test("junk is warned once per reason however often it comes", function()
	local r = rig()
	for k = 1, 50 do
		r.admit("A", nil, k)
		r.admit("A", "junk" .. k, k)
		r.admit("A", {}, k)
	end
	eq(#r.warnings, 2, "one warning per reason")
	eq(r.admit("A", ACTIONS.Buy, 100), ACTIONS.Buy, "BUY after the junk: junk took no turn")
end)

test("an alternating Equip burst applies one per gap", function()
	local r = rig()
	local applied = 0
	local step = 0.005 -- two hundred a second
	local t0, span = 10, 1
	local n = math.floor(span / step)
	for k = 0, n - 1 do
		if r.admit("A", ACTIONS.Equip, t0 + k * step) ~= nil then
			applied += 1
		end
	end
	eq(applied, math.ceil(span / GAP), "applied within the span")
	eq(r.said[D.Limited] ~= nil, true, "the held-back requests warned")
	eq(#r.warnings, 1, "warned once")
end)

test("an action applies again at exactly the gap, not before", function()
	local r = rig()
	eq(r.admit("A", ACTIONS.Hold, 10), ACTIONS.Hold, "the first")
	eq(r.admit("A", ACTIONS.Hold, 10 + GAP / 2), nil, "inside the gap")
	eq(r.admit("A", ACTIONS.Hold, 10 + GAP), ACTIONS.Hold, "at the gap")
end)

test("different actions each pass, and players are apart", function()
	local r = rig()
	eq(r.admit("A", ACTIONS.Buy, 10), ACTIONS.Buy, "BUY")
	eq(r.admit("A", ACTIONS.Gift, 10), ACTIONS.Gift, "GIFT at the same time")
	eq(r.admit("A", ACTIONS.Equip, 10), ACTIONS.Equip, "EQUIP at the same time")
	eq(r.admit("A", ACTIONS.Hold, 10), ACTIONS.Hold, "HOLD at the same time")
	eq(r.admit("B", ACTIONS.Buy, 10), ACTIONS.Buy, "another player's BUY")
	eq(r.admit("A", ACTIONS.Buy, 10.05), nil, "A's BUY again inside the gap")
end)

test("an extra action gets the gap and is admitted like the others", function()
	local extra = "GiftTargets"
	local gaps = ProfileRequests.requestGaps(ACTIONS, GAP, { extra })
	eq(gaps[extra], GAP, "the extra action's gap")
	eq(gaps[ACTIONS.Buy], GAP, "the actions keep theirs")
	eq(ProfileRequests.requestGaps(ACTIONS, GAP)[extra], nil, "no extra without it")
	local limiter: Limiter.Limiter<string> = Limiter.new(gaps, SayOnce.new(function(_: string) end))
	local function admit(t: number): (string?, string?)
		return ProfileRequests.admit(extra, gaps, function(a: string): boolean
			return limiter.allow("A", a, t)
		end, function(_: string, _: string) end)
	end
	eq(admit(10), extra, "admitted")
end)

test("a held-back action is named as the second value; junk and admitted ones are not", function()
	local gaps = ProfileRequests.requestGaps(ACTIONS, GAP)
	local function quiet(_: string, _: string) end
	local name, held = ProfileRequests.admit(ACTIONS.Buy, gaps, function(_: string): boolean
		return false
	end, quiet)
	eq(name, nil, "held back")
	eq(held, ACTIONS.Buy, "named")
	name, held = ProfileRequests.admit(ACTIONS.Buy, gaps, function(_: string): boolean
		return true
	end, quiet)
	eq(name, ACTIONS.Buy, "admitted")
	eq(held, nil, "nothing held back")
	name, held = ProfileRequests.admit("Steal", gaps, never, quiet)
	eq(name == nil and held == nil, true, "junk names nothing")
end)

test("forget clears a player's record", function()
	local r = rig()
	eq(r.admit("A", ACTIONS.Equip, 10), ACTIONS.Equip, "the first")
	eq(r.admit("A", ACTIONS.Equip, 10.01), nil, "inside the gap")
	r.forget("A")
	eq(r.admit("A", ACTIONS.Equip, 10.02), ACTIONS.Equip, "after forget")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
