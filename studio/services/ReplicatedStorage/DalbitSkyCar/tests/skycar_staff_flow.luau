--!strict
-- Offline tests for the staff panel's SKY CARS section flow (ReplicatedStorage.DalbitSkyCar.SkyCarStaffFlow; brief 69
-- items 27, 47, 48; the boards docs/ui-spec/player-sky-car/Staff.dc.html states 1 to 5) on Kit's own words. Each phase and
-- event is covered once. They catch: a send that skips its confirm, asks about two rows at once or sends on NO; a count
-- that doesn't read SEND AWAY? while asked or loses the cars out; a row that loses its plate, pilot or riders of the
-- car's seats; a sent car whose row never shows SENT, never leaves, or leaves at once; a pending send that never gives up
-- or isn't undone by a refusal; and a list with no cars that isn't the empty state.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_staff_flow.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarStaffFlow = require("../SkyCarStaffFlow")

local SCREEN = Kit.SkyCar.Screen
local W = SCREEN.Words
local Phase, Press = SkyCarStaffFlow.Phase, SkyCarStaffFlow.Press
local NOW = 500
local HOLD = SCREEN.ResultHold
local GUARD = Kit.Display.ConfirmGuard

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
local function check(cond: boolean, message: string)
	if not cond then
		error(message, 2)
	end
end

local function flow(): SkyCarStaffFlow.Flow
	return SkyCarStaffFlow.new({
		words = W,
		seats = Kit.SkyCar.Seats,
		hold = HOLD,
		pending = Kit.SkyCar.Hud.PendingMax,
		guard = Kit.Display.ConfirmGuard,
	})
end
local PLATE = Kit.SkyCar.Pilot.Plates
local THREE = {
	{ car = 1, plate = PLATE.Vip, pilot = "Kimmin_Hanwoo", riders = 2 },
	{ car = 2, plate = PLATE.Vip, pilot = "Dragonfly_Hanwoo_99x", riders = 5 },
	{ car = 3, plate = PLATE.Staff, pilot = "Sora", riders = 0 },
}

test("a double press on SEND AWAY never lands on YES: YES takes no press inside the guard, then sends", function()
	local f = flow()
	SkyCarStaffFlow.rows(f, THREE, NOW)
	SkyCarStaffFlow.press(f, Press.Send, 2, NOW)
	-- fails if the second click of a double click sends another player's car away
	check(SkyCarStaffFlow.press(f, Press.Yes, 2, NOW) == nil, "YES sent at once")
	check(SkyCarStaffFlow.press(f, Press.Yes, 2, NOW + GUARD / 2) == nil, "YES sent inside the guard")
	check(SkyCarStaffFlow.show(f).rows[2].phase == Phase.Confirm, "the pair went away on a guarded press")
	check(SkyCarStaffFlow.press(f, Press.Yes, 2, NOW + GUARD) == 2, "YES didn't send after the guard")
end)

test("three cars out: a row each with the plate, the pilot and riders of the seats, SEND AWAY, the count", function()
	local f = flow()
	SkyCarStaffFlow.rows(f, THREE, NOW)
	local s = SkyCarStaffFlow.show(f)
	check(#s.rows == 3 and not s.empty, "rows " .. #s.rows)
	check(s.count == string.format(W.OutFormat, 3), "count " .. s.count)
	check(s.rows[2].pilot == "Dragonfly_Hanwoo_99x" and s.rows[2].plate == PLATE.Vip, "name or plate")
	check(s.rows[2].riders == string.format(W.RidersFormat, 5, Kit.SkyCar.Seats), "riders " .. s.rows[2].riders)
	check(s.rows[3].action == W.SendAway and s.rows[3].plate == PLATE.Staff, "action or staff plate")
end)

test("SEND AWAY asks first: NO and YES on that row, the count reads SEND AWAY?, one row asks at a time", function()
	local f = flow()
	SkyCarStaffFlow.rows(f, THREE, NOW)
	check(SkyCarStaffFlow.press(f, Press.Send, 2, NOW) == nil, "the send skipped its confirm")
	local s = SkyCarStaffFlow.show(f)
	check(
		s.count == W.SendAwayAsk
			and s.rows[2].phase == Phase.Confirm
			and s.rows[2].no == W.No
			and s.rows[2].yes == W.Yes,
		"no question"
	)
	SkyCarStaffFlow.press(f, Press.Send, 3, NOW)
	local t = SkyCarStaffFlow.show(f)
	check(t.rows[2].phase == Phase.Rest and t.rows[3].phase == Phase.Confirm, "two rows ask")
	SkyCarStaffFlow.press(f, Press.No, 3, NOW)
	check(SkyCarStaffFlow.show(f).count == string.format(W.OutFormat, 3), "the count stays SEND AWAY? after NO")
end)

test(
	"YES sends that car once; the row is pending until its car is gone, then SENT for its hold, then leaves",
	function()
		local f = flow()
		SkyCarStaffFlow.rows(f, THREE, NOW)
		SkyCarStaffFlow.press(f, Press.Send, 2, NOW)
		check(SkyCarStaffFlow.press(f, Press.Yes, 2, NOW + GUARD) == 2, "YES didn't send car 2")
		check(SkyCarStaffFlow.press(f, Press.Yes, 2, NOW + GUARD) == nil, "a second YES")
		check(SkyCarStaffFlow.show(f).rows[2].phase == Phase.Sending, "not sending")
		SkyCarStaffFlow.rows(f, { THREE[1], THREE[3] }, NOW + 2)
		local s = SkyCarStaffFlow.show(f)
		check(#s.rows == 3 and s.rows[2].phase == Phase.Sent and s.rows[2].action == W.Sent, "no SENT")
		check(s.count == string.format(W.OutFormat, 3), "the sent car left the count at once")
		SkyCarStaffFlow.tick(f, NOW + 2 + HOLD - 0.1)
		check(#SkyCarStaffFlow.show(f).rows == 3, "the row left early")
		SkyCarStaffFlow.tick(f, NOW + 2 + HOLD)
		local after = SkyCarStaffFlow.show(f)
		check(#after.rows == 2 and after.count == string.format(W.OutFormat, 2), "the sent row stayed")
	end
)

test("a pending send gives up at its limit, and a refusal returns the row to rest", function()
	local f = flow()
	SkyCarStaffFlow.rows(f, THREE, NOW)
	SkyCarStaffFlow.press(f, Press.Send, 1, NOW)
	SkyCarStaffFlow.press(f, Press.Yes, 1, NOW + GUARD)
	SkyCarStaffFlow.tick(f, NOW + GUARD + Kit.SkyCar.Hud.PendingMax)
	check(SkyCarStaffFlow.show(f).rows[1].phase == Phase.Rest, "still pending")
	SkyCarStaffFlow.press(f, Press.Send, 1, NOW)
	SkyCarStaffFlow.press(f, Press.Yes, 1, NOW + GUARD)
	SkyCarStaffFlow.failed(f, NOW + 1)
	check(SkyCarStaffFlow.show(f).rows[1].phase == Phase.Rest, "a refusal left it pending")
end)

test(
	"a car that leaves on its own drops from the list; a new car joins in order; no cars is the empty state",
	function()
		local f = flow()
		SkyCarStaffFlow.rows(f, THREE, NOW)
		SkyCarStaffFlow.rows(f, { THREE[3], THREE[1] }, NOW + 1)
		local s = SkyCarStaffFlow.show(f)
		check(#s.rows == 2 and s.rows[1].car == 1 and s.rows[2].car == 3, "order or membership")
		SkyCarStaffFlow.rows(f, {}, NOW + 2)
		local e = SkyCarStaffFlow.show(f)
		check(e.empty and e.count == string.format(W.OutFormat, 0), "the empty state")
	end
)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
