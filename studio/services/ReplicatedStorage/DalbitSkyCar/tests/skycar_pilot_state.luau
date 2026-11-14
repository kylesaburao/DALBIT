--!strict
-- Offline tests for the pilot's shared state (ReplicatedStorage.DalbitSkyCar.SkyCarPilotState; brief 69). They catch:
-- an EXIT up high that reaches the exit action or misses the TOO HIGH flash, an EXIT low that doesn't reach it; a
-- LOCK that misses its action; onChanged firing on every frame's fraction of a stud or missing a flag or whole-stud
-- change; a release that leaves a touch button held or piloting on; a disconnect that keeps listening; and the edges
-- that miss their listeners. Test data only, no Kit. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_state.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarFlightNames = require("../SkyCarFlightNames")
local SkyCarPilotState = require("../SkyCarPilotState")

local BUTTON = SkyCarFlightNames.Button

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

local exits, locks = 0, 0
SkyCarPilotState.wire({
	lock = function()
		locks += 1
	end,
	exit = function()
		exits += 1
	end,
})

local function fields(speed: number, height: number, low: boolean): SkyCarPilotState.Fields
	return { speed = speed, height = height, limit = false, low = low, stopped = false }
end

test("EXIT up high flashes TOO HIGH and never exits; low it exits", function()
	local high = 0
	local stop = SkyCarPilotState.onTooHigh(function()
		high += 1
	end)
	SkyCarPilotState.publish(fields(0, 50, false))
	SkyCarPilotState.exit()
	check(high == 1 and exits == 0, "up high: " .. high .. " flashes, " .. exits .. " exits")
	SkyCarPilotState.publish(fields(0, 1, true))
	SkyCarPilotState.exit()
	check(high == 1 and exits == 1, "low: " .. high .. " flashes, " .. exits .. " exits")
	stop()
	SkyCarPilotState.publish(fields(0, 50, false))
	SkyCarPilotState.exit()
	check(high == 1, "a disconnected listener still hears")
end)

test("LOCK reaches its action", function()
	SkyCarPilotState.lock()
	check(locks == 1, "locks " .. locks)
end)

test("onChanged fires on whole studs and flags, not on fractions", function()
	SkyCarPilotState.publish(fields(10.2, 20.2, false))
	local n = 0
	local stop = SkyCarPilotState.onChanged(function()
		n += 1
	end)
	SkyCarPilotState.publish(fields(10.7, 20.9, false))
	check(n == 0, "fired on a fraction")
	SkyCarPilotState.publish(fields(11.1, 20.9, false))
	check(n == 1, "missed a whole stud of speed")
	SkyCarPilotState.publish(fields(11.1, 20.9, true))
	check(n == 2, "missed a flag")
	SkyCarPilotState.setLocked(true)
	check(n == 3 and SkyCarPilotState.readout.locked, "missed the lock")
	stop()
end)

test("release lets every button go and ends piloting", function()
	SkyCarPilotState.press(BUTTON.Up, true)
	SkyCarPilotState.press(BUTTON.Boost, true)
	check(SkyCarPilotState.held(BUTTON.Up), "a pressed button is not held")
	SkyCarPilotState.release()
	check(not SkyCarPilotState.held(BUTTON.Up) and not SkyCarPilotState.held(BUTTON.Boost), "a button stays held")
	check(not SkyCarPilotState.readout.piloting, "piloting stays on")
end)

test("the flight's edges reach their listeners", function()
	local flew, roof = 0, nil :: boolean?
	local a = SkyCarPilotState.onFlew(function()
		flew += 1
	end)
	local b = SkyCarPilotState.onTouchdown(function(on: boolean)
		roof = on
	end)
	SkyCarPilotState.flew()
	SkyCarPilotState.touchdown(true)
	check(flew == 1 and roof == true, "an edge was missed")
	a()
	b()
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_pilot_state: " .. table.concat(failed, ", "))
end
