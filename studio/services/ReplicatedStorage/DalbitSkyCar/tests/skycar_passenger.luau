--!strict
-- Offline tests for a passenger's flying readout (ReplicatedStorage.DalbitSkyCar.SkyCarPassenger; brief 69 items 18 and
-- 40) on Kit's own flight values. They catch: a passenger who is told the car is low (the jump and RUN back on the
-- phone) when it is higher than the pilot's step-out drop, or high when it is within it; a moving car read as stopped;
-- and a passenger readout that carries a control's held flag or the pilot's TURN BACK.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_passenger.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarPassenger = require("../SkyCarPassenger")

local F = Kit.SkyCar.Flight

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

test("low and stopped follow the pilot's thresholds, edges included", function()
	check(SkyCarPassenger.readout(0, F.ExitDrop, F.ExitDrop, 0, F).low, "not low at the step-out drop")
	check(not SkyCarPassenger.readout(0, F.ExitDrop + 1, F.ExitDrop + 1, 0, F).low, "low above the step-out drop")
	check(SkyCarPassenger.readout(F.StillSpeed, 50, 50, 0, F).stopped, "moving at StillSpeed")
	check(not SkyCarPassenger.readout(F.StillSpeed + 1, 50, 50, 0, F).stopped, "stopped while moving")
end)

test("a probe miss reads high for the flags and carries no clearance, whatever the altitude", function()
	local r = SkyCarPassenger.readout(0, F.HeightProbe, nil, 0, F)
	check(r.clearance == nil, "a miss carries a clearance")
	check(r.height == F.HeightProbe and not r.low, "a miss reads low")
	check(r.altitude == 0, "the altitude follows the argument")
end)

test("a passenger's readout carries the speed and height and no control state", function()
	local r = SkyCarPassenger.readout(31, 310, 310, 2000, F)
	check(
		r.speed == 31 and r.height == 310 and r.clearance == 310 and r.altitude == 2000,
		"speed, clearance or altitude"
	)
	check(not (r.limit or r.locked or r.up or r.down or r.boost), "a flag is on")
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
