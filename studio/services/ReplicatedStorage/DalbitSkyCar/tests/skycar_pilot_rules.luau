--!strict
-- Offline tests for the player-flown sky car's checks (ReplicatedStorage.DalbitSkyCar.SkyCarPilotRules; brief 69 items
-- 1, 13, 18, 24-27, 35, 47 and 48). They catch: access read from other attributes than the VIP pass's and the staff
-- flag's, or from a truthy value that is not true; a non-VIP non-staff player allowed to fly or shown FLY; RIDE hidden
-- from anyone; a staff member with VIP given the VIP plate; a seat taken while the car moves, the pilot's seat taken,
-- or behind LOCK by a stranger (and LOCK keeping out the owner or one on the owner's friend list); stepping out up
-- high; a player sending another player's car away, staff not asked to confirm, or an owner asked to; and the summon
-- cooldown's countdown off by its Kit.SkyCar.Pilot time or not rounded up to whole seconds; FLY's pill drawn over
-- RIDE's or overlapping it (item 68), or apart by other than Kit.Display's RowGap past the two rings, at any scale. Kit comes in as source
-- text with the stubs' host (studio/npc/tests/kitload.luau loads it). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_rules.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarPilotRules = require("../SkyCarPilotRules")

type Access = SkyCarPilotRules.Access
type Seat = SkyCarPilotRules.Seat

local C = Kit.SkyCar
local P = C.Pilot
local Plate, SendAway, Summon, Refusal =
	SkyCarPilotRules.Plate, SkyCarPilotRules.SendAway, SkyCarPilotRules.Summon, SkyCarPilotRules.Refusal

local NOBODY: Access = { vip = false, staff = false }
local VIP: Access = { vip = true, staff = false }
local STAFF: Access = { vip = false, staff = true }
local BOTH: Access = { vip = true, staff = true }
local OWNER, OTHER, STAFFER, FRIEND = 101, 202, 303, 404
-- the clock at a summon
local T0 = 1000
-- a moment, well under every Kit.SkyCar.Pilot time, for "just before" a deadline
local BEFORE = 0.01

-- ---------------------------------------------------------------- harness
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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

-- a seat request: a free, stopped, unlocked car asked by a stranger, with the fields given replaced
-- the owner's friends, as the glue's friend list gives them
local FRIENDS: { [number]: boolean } = { [FRIEND] = true }
type SeatOver = { passengers: number?, stopped: boolean?, locked: boolean?, player: number? }
local function pick<T>(v: T?, default: T): T
	return if v ~= nil then v else default
end
-- a seat request: a stopped, unlocked car of OWNER's with one passenger, asked by a stranger, with the fields given
local function seat(over: SeatOver): Seat
	return {
		passengers = pick(over.passengers, 1),
		stopped = pick(over.stopped, true),
		locked = pick(over.locked, false),
		player = pick(over.player, OTHER),
		owner = OWNER,
		friends = FRIENDS,
	}
end

-- ---------------------------------------------------------------- tests
test("access reads the VIP pass's and the staff flag's attributes, true only", function()
	local names = SkyCarPilotRules.accessNames(Kit.Store, Kit.Atmosphere.Staff)
	eq(names.vip, Kit.Store.PassAttributePrefix .. Kit.Store.VipPass, "the VIP attribute")
	eq(names.staff, Kit.Atmosphere.Staff.attribute, "the staff attribute")
	local attrs: { [string]: unknown } = { [names.vip] = true, [names.staff] = 1 }
	local a = SkyCarPilotRules.access(names, function(name: string): unknown
		return attrs[name]
	end)
	check(a.vip and not a.staff, "VIP from true; staff not from a truthy 1")
end)

test("VIP or staff may fly and see FLY; everyone sees RIDE", function()
	for _, a in { VIP, STAFF, BOTH } do
		check(SkyCarPilotRules.mayFly(a), "VIP or staff flies")
		local p = SkyCarPilotRules.prompts(a)
		check(p.fly and p.ride, "FLY and RIDE")
	end
	check(not SkyCarPilotRules.mayFly(NOBODY), "a player with neither does not fly")
	local p = SkyCarPilotRules.prompts(NOBODY)
	check(not p.fly and p.ride, "RIDE alone")
end)

test("the plate: STAFF for staff, with VIP too; VIP for VIP; none for neither", function()
	eq(SkyCarPilotRules.plate(STAFF), Plate.Staff, "staff")
	eq(SkyCarPilotRules.plate(BOTH), Plate.Staff, "staff with VIP")
	eq(SkyCarPilotRules.plate(VIP), Plate.Vip, "VIP")
	eq(SkyCarPilotRules.plate(NOBODY), nil, "neither")
	eq(SkyCarPilotRules.plateWord(Plate.Vip, C), P.Plates.Vip, "VIP word")
	eq(SkyCarPilotRules.plateWord(Plate.Staff, C), P.Plates.Staff, "STAFF word")
end)

test("a seat: only while stopped, and never the pilot's seat (cfg.Seats - 1 passengers)", function()
	eq(SkyCarPilotRules.canRide(seat({}), C), nil, "a free seat in a stopped car")
	eq(SkyCarPilotRules.canRide(seat({ stopped = false }), C), Refusal.Moving, "a moving car")
	eq(SkyCarPilotRules.canRide(seat({ passengers = C.Seats - 2 }), C), nil, "the last passenger seat")
	eq(
		SkyCarPilotRules.canRide(seat({ passengers = C.Seats - 1 }), C),
		Refusal.Full,
		"every passenger seat taken: the pilot's seat stays theirs, aboard or away"
	)
end)

test("LOCK keeps strangers out, not the owner or the owner's friends", function()
	eq(SkyCarPilotRules.canRide(seat({ locked = true }), C), Refusal.Locked, "a stranger")
	eq(SkyCarPilotRules.canRide(seat({ locked = true, player = FRIEND }), C), nil, "a friend")
	eq(SkyCarPilotRules.canRide(seat({ locked = true, player = OWNER }), C), nil, "the owner")
	eq(SkyCarPilotRules.canRide(seat({}), C), nil, "unlocked: anyone")
	eq(
		SkyCarPilotRules.canRide(seat({ locked = true, player = FRIEND, passengers = C.Seats - 1 }), C),
		Refusal.Full,
		"a friend still needs a free seat"
	)
end)

test("stepping out only when low", function()
	eq(SkyCarPilotRules.canExit(true), nil, "low")
	eq(SkyCarPilotRules.canExit(false), Refusal.TooHigh, "high")
end)

test("send away: the owner's own is instant, staff confirm, others refused", function()
	local kind, refusal = SkyCarPilotRules.sendAway(OWNER, OWNER, false)
	check(kind == SendAway.Instant and refusal == nil, "the owner")
	kind, refusal = SkyCarPilotRules.sendAway(OWNER, OWNER, true)
	check(kind == SendAway.Instant and refusal == nil, "a staff owner's own car: instant")
	kind, refusal = SkyCarPilotRules.sendAway(STAFFER, OWNER, true)
	check(kind == SendAway.Confirm and refusal == nil, "staff, another's car")
	kind, refusal = SkyCarPilotRules.sendAway(OTHER, OWNER, false)
	check(kind == nil and refusal == Refusal.NotYours, "a player, another's car")
end)

test("the summon cooldown counts down from Kit.SkyCar.Pilot.SummonCooldown", function()
	eq(SkyCarPilotRules.cooldownLeft(nil, T0, C), 0, "never summoned")
	eq(SkyCarPilotRules.cooldownLeft(T0, T0, C), P.SummonCooldown, "at the summon")
	eq(SkyCarPilotRules.cooldownLeft(T0, T0 + P.SummonCooldown, C), 0, "at its end")
	eq(SkyCarPilotRules.cooldownLeft(T0, T0 + 2 * P.SummonCooldown, C), 0, "long after")
	check(SkyCarPilotRules.cooldownLeft(T0, T0 + P.SummonCooldown - BEFORE, C) > 0, "just before its end")
end)

test("the VIP section: Ready, Wait with whole seconds, Locked with GET VIP", function()
	local s = SkyCarPilotRules.section(VIP, 0, false)
	check(s.summon == Summon.Ready and s.wait == 0 and not s.getVip and not s.sendAway, "VIP, ready, no car")
	s = SkyCarPilotRules.section(STAFF, P.SummonCooldown - BEFORE, true)
	check(s.summon == Summon.Wait and s.wait == P.SummonCooldown, "staff waiting: rounded up")
	check(not s.getVip and s.sendAway, "staff: no GET VIP; SEND AWAY with a car out")
	s = SkyCarPilotRules.section(NOBODY, 0, false)
	check(s.summon == Summon.Locked and s.getVip, "neither: locked, GET VIP")
	s = SkyCarPilotRules.section(NOBODY, P.SummonCooldown, false)
	check(s.summon == Summon.Locked and s.wait == 0, "neither: locked even with a wait")
end)

test("flyDrop: FLY's pill stands under RIDE's, the house rings and RowGap between them, at the scale", function()
	local D = Kit.Display
	-- stand-in px heights of the two pills: RIDE with a sub-line is the taller
	local rideH, flyH = 46, 36
	for _, scale in { 1, 1.5 } do
		local drop = SkyCarPilotRules.flyDrop(rideH, flyH, D, scale)
		check(drop < 0, "FLY drawn over RIDE at scale " .. scale)
		-- the gap between the pills' facing edges, less the rings drawn outside each
		local gap = -drop - rideH / 2 - flyH / 2 - 2 * D.RingWidth * scale
		check(math.abs(gap - D.RowGap * scale) < 1e-9, "not a RowGap between the pills at scale " .. scale)
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pilot_rules: " .. table.concat(failed, ", "))
end
