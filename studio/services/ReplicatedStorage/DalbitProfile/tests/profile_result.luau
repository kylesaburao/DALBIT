--!strict
-- Offline tests for ProfileResult (ReplicatedStorage.DalbitProfile.ProfileResult), the Result remote's contract: which
-- payloads are well formed (the client's check) and that payload() freezes a good one and refuses a bad one. Run from
-- the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The actions and
-- items are the tests' own.
local ProfileResult = require("../ProfileResult")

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

local S, R = ProfileResult.Status, ProfileResult.Reason
local BUY = "Buy"

test("every status and reason name is its own value", function()
	for key, value in S do
		eq(value, key, "Status." .. key)
	end
	for key, value in R do
		eq(value, key, "Reason." .. key)
	end
	eq(ProfileResult.Names.GiftTargets ~= nil and ProfileResult.Names.Remote ~= nil, true, "the names")
end)

test("well-formed payloads are valid", function()
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, item = "gat" }), true, "an ok")
	eq(ProfileResult.valid({ action = BUY, status = S.Failed, reason = R.Short, item = "gat" }), true, "a failure")
	eq(ProfileResult.valid({ action = BUY, status = S.Sent, item = "gat", recipient = 42 }), true, "a gift sent")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, targets = { 1, 2 } }), true, "targets")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, targets = {} }), true, "no targets")
end)

test("a failure needs a reason, and only a failure has one", function()
	eq(ProfileResult.valid({ action = BUY, status = S.Failed }), false, "no reason")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, reason = R.Short }), false, "a reason on ok")
	eq(ProfileResult.valid({ action = BUY, status = S.Failed, reason = "Nope" }), false, "an unknown reason")
end)

test("wrong types are not valid", function()
	eq(ProfileResult.valid(nil), false, "nil")
	eq(ProfileResult.valid("Ok"), false, "a string")
	eq(ProfileResult.valid({ status = S.Ok }), false, "no action")
	eq(ProfileResult.valid({ action = BUY, status = "Done" }), false, "an unknown status")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, item = 7 }), false, "a number item")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, kind = true }), false, "a boolean kind")
	eq(ProfileResult.valid({ action = BUY, status = S.Sent, recipient = 1.5 }), false, "a fractional recipient")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, targets = { "a" } }), false, "a text target")
	eq(ProfileResult.valid({ action = BUY, status = S.Ok, targets = 3 }), false, "a number for targets")
end)

test("payload freezes a good one and refuses a bad one", function()
	local p = ProfileResult.payload({ action = BUY, status = S.Ok, targets = { 1 } })
	eq(table.isfrozen(p), true, "the payload frozen")
	eq(table.isfrozen(p.targets :: { number }), true, "its targets frozen")
	eq(pcall(ProfileResult.payload, { action = BUY, status = S.Failed }), false, "a failure with no reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
