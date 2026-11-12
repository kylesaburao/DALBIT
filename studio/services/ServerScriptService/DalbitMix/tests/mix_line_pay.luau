--!strict
-- Offline test of the turn-end card's pay (DalbitMix/MixLinePay.luau): one SHIFT's and one JOB's MOON for a player, the play
-- multiplier applied as the profile credits it (ProfileMultiplier). The store and earnings are the test's own (the
-- multiplier's factors included), so a change to Kit's values never changes what the rule is held to. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_pay.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLinePay = require("../MixLinePay")

local STORE = {
	Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 },
	VipPass = "Vip",
	DoublePass = "DoubleMoon",
	PassOrder = { "Vip", "DoubleMoon", "GiftItems" },
	PassAttributePrefix = "Pass_",
}
local EARN = { Shift = 50, Job = 5 }
local STAFF = "Staff"
local VIP = STORE.PassAttributePrefix .. STORE.VipPass
local DOUBLE = STORE.PassAttributePrefix .. STORE.DoublePass
local GIFT = STORE.PassAttributePrefix .. STORE.PassOrder[3]

local passed, failed = 0, {}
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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the pay over players whose attributes are `attrs` by user id (a missing id: a player who has left)
local function payOf(attrs: { [number]: { [string]: unknown } })
	return MixLinePay.new({
		store = STORE,
		earn = EARN,
		staffAttribute = STAFF,
		attribute = function(id: number, name: string): unknown
			local held = attrs[id]
			return if held ~= nil then held[name] else nil
		end,
	})
end

test("no pass pays the base SHIFT and JOB", function()
	local pay = payOf({ [1] = {} })
	eq(pay.shift(1), EARN.Shift, "SHIFT")
	eq(pay.job(1), EARN.Job, "JOB")
end)

test("VIP alone pays 1.5x, each grant rounded to the nearest whole, halves up (a JOB's 7.5 is 8)", function()
	local pay = payOf({ [1] = { [VIP] = true } })
	eq(pay.shift(1), 75, "SHIFT")
	eq(pay.job(1), 8, "JOB")
end)

test("DOUBLE MOON alone pays 2x, both passes 3x", function()
	local pay = payOf({ [1] = { [DOUBLE] = true }, [2] = { [VIP] = true, [DOUBLE] = true } })
	eq(pay.shift(1), 100, "DOUBLE MOON SHIFT")
	eq(pay.job(1), 10, "DOUBLE MOON JOB")
	eq(pay.shift(2), 150, "both SHIFT")
	eq(pay.job(2), 15, "both JOB")
end)

test("a pass published false is not held, and a pass that is no multiplier's changes nothing", function()
	local pay = payOf({ [1] = { [VIP] = false, [DOUBLE] = false, [GIFT] = true } })
	eq(pay.shift(1), EARN.Shift, "SHIFT")
	eq(pay.job(1), EARN.Job, "JOB")
end)

test("STAFF earn no multiplier, whatever passes they hold", function()
	local pay = payOf({ [1] = { [STAFF] = true, [VIP] = true, [DOUBLE] = true } })
	eq(pay.shift(1), EARN.Shift, "SHIFT")
	eq(pay.job(1), EARN.Job, "JOB")
end)

test("a player who has left reads as holding nothing: the base pay", function()
	local pay = payOf({})
	eq(pay.shift(9), EARN.Shift, "SHIFT")
	eq(pay.job(9), EARN.Job, "JOB")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
