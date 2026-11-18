--!strict
-- Offline tests for the NPC review's F4-10, F4-11 and F4-12 (studio/npc/PoseHold.luau, BoardSpots.luau and
-- Machine.abandon). Run from the repo root:
--     luau studio/npc/tests/partyfixes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. No clock is read:
-- end timers are simulated by calling expire with the ticket the start returned. The machine's config below is the
-- test's own.
local PoseHold = require("../PoseHold")
local BoardSpots = require("../BoardSpots")
local Machine = require("../Machine")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn :: () -> any)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- F4-10: the Pose slot holds one pose; a replaced pose's pending timer must not stop its replacement
test("F4-10: an earlier pose's timer does not stop the pose that replaced it", function()
	local h = PoseHold.new()
	local photo = PoseHold.start(h, "PhotoPose")
	local cook = PoseHold.start(h, "Cook")
	eq(PoseHold.expire(h, photo), false, "the photo's timer fires while Cook is held")
	eq(h.name, "Cook", "Cook is still held")
	eq(PoseHold.expire(h, cook), true, "Cook's own timer stops it")
	eq(h.name, nil)
end)

test("F4-10: a shorter later pose ends alone and the earlier timer then finds nothing to stop", function()
	local h = PoseHold.new()
	local cook = PoseHold.start(h, "Cook")
	local photo = PoseHold.start(h, "PhotoPose")
	eq(PoseHold.expire(h, photo), true)
	eq(PoseHold.expire(h, cook), false, "the stale Cook timer cannot stop whatever comes next")
	local next = PoseHold.start(h, "PhotoPose")
	eq(PoseHold.expire(h, cook), false, "still stale after a new pose starts")
	eq(PoseHold.expire(h, next), true)
end)

test("F4-10: an early stop of one pose name leaves a different held pose alone", function()
	local h = PoseHold.new()
	PoseHold.start(h, "Cook")
	PoseHold.start(h, "PhotoPose")
	eq(PoseHold.stop(h, "Cook"), false, "plating ends early while the photo pose is held")
	eq(h.name, "PhotoPose")
	eq(PoseHold.stop(h, "PhotoPose"), true)
	eq(PoseHold.stop(h, "PhotoPose"), false, "nothing held")
end)

-- F4-11: a member's spot follows the member, not its index, once the list is compacted
test("F4-11: a spot assigned by member survives a prune of an earlier member", function()
	local a, b, c = { name = "a" }, { name = "b" }, { name = "c" }
	local members = { a, b, c }
	local spots = { "s1", "s2", "s3" }
	local by = BoardSpots.assign(members, spots)
	table.remove(members, 1)
	for k, m in members do
		eq(by[m], if m == b then "s2" else "s3", m.name .. " at index " .. k)
	end
	eq(spots[1], "s1", "reading by index would give b the pruned member's spot")
end)

test("F4-11: a member past the ticket's spots has none", function()
	local a, b = {}, {}
	local by = BoardSpots.assign({ a, b }, { "s1" })
	eq(by[a], "s1")
	eq(by[b], nil)
end)

-- F4-12: a party with no guests does not wait to pay
local MCFG = {
	PartyMax = 6,
	GreetWait = 5,
	SeekTries = 3,
	OrderWait = 40,
	FoodWait = 300,
	PayWait = 40,
	Activities = {},
	ActivityGap = { 1, 2 },
	Venues = { Hwa = { host = true, order = true, stay = { 300, 600 } } },
}
local rng = {
	NextNumber = function(_: any, lo: number?, _hi: number?): number
		return lo or 0
	end,
	NextInteger = function(_: any, lo: number, _hi: number): number
		return lo
	end,
}

test("F4-12: Leave on an ordering party's empty table goes to Pay; abandon goes straight to Leave", function()
	local function seated(): any
		local p = Machine.new(1, 2, { "Hwa" }, 0, MCFG)
		for _, e in { "Arrived", "Greeted", "Found", "Arrived" } do
			Machine.handle(p, e, 0, MCFG, rng)
		end
		return p
	end
	local old = seated()
	Machine.handle(old, Machine.EVENT.Leave, 1, MCFG, rng)
	eq(old.state, Machine.STATE.Pay, "the Leave event pays first (what a seated party does)")
	for _, e in { "Order", "Wait", "Stay", "Pay" } do
		local p = seated()
		if e ~= "Order" then
			Machine.handle(p, Machine.EVENT.OrderTaken, 1, MCFG, rng)
		end
		if e == "Stay" or e == "Pay" then
			Machine.handle(p, Machine.EVENT.Served, 2, MCFG, rng)
		end
		if e == "Pay" then
			Machine.tick(p, 1e6, MCFG, rng)
		end
		eq(p.state, e, "set up in " .. e)
		eq(Machine.abandon(p, 3), true)
		eq(p.state, Machine.STATE.Leave, "from " .. e)
		eq(p.deadline, nil, "no PayWait timer")
		eq(p.early, true)
	end
	local gone = seated()
	gone.state = Machine.STATE.Gone
	eq(Machine.abandon(gone, 4), false, "Gone stays Gone")
	local leaving = seated()
	Machine.abandon(leaving, 5)
	eq(Machine.abandon(leaving, 6), false, "already leaving")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
