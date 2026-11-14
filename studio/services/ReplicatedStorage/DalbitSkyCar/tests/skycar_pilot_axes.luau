--!strict
-- Offline tests for the pilot's move and turn (ReplicatedStorage.DalbitSkyCar.SkyCarPilotAxes; brief 69 items 3, 33,
-- 34) with Kit's own keys and dead zone. They catch: a forward key that reads back or a right key that turns left, or
-- opposite keys that don't cancel; a stick read with its Y as turn or its forward as back, a stick that steers inside
-- the dead zone or rests past it, or an axis past 1; a touch move read off the camera (forward along the look not
-- forward, the camera's right not a right turn, a camera turned round not followed) or a straight-down camera that
-- steers; and sources summed rather than ranked (keys over stick over touch).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_axes.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarPilotAxes = require("../SkyCarPilotAxes")

local KEYS = Kit.SkyCar.Flight.Keys
local DEAD = KEYS.StickDeadzone
-- the tests' tolerance: a float's rounding
local EPS = 1e-9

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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > EPS then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function pair(m: number, t: number, em: number, et: number, what: string)
	near(m, em, what .. " move")
	near(t, et, what .. " turn")
end

test("keys: forward and back move, left and right turn, opposites cancel", function()
	local m, t = SkyCarPilotAxes.keys(true, false, false, false)
	pair(m, t, 1, 0, "forward")
	m, t = SkyCarPilotAxes.keys(false, true, false, false)
	pair(m, t, -1, 0, "back")
	m, t = SkyCarPilotAxes.keys(false, false, true, false)
	pair(m, t, 0, -1, "left")
	m, t = SkyCarPilotAxes.keys(false, false, false, true)
	pair(m, t, 0, 1, "right")
	m, t = SkyCarPilotAxes.keys(true, true, true, true)
	pair(m, t, 0, 0, "all four")
	m, t = SkyCarPilotAxes.keys(false, false, false, false)
	pair(m, t, 0, 0, "none")
end)

test("stick: Y forward moves, X right turns, each within -1..1", function()
	local m, t = SkyCarPilotAxes.stick(0, 1, DEAD)
	pair(m, t, 1, 0, "full forward")
	m, t = SkyCarPilotAxes.stick(0, -1, DEAD)
	pair(m, t, -1, 0, "full back")
	m, t = SkyCarPilotAxes.stick(1, 0, DEAD)
	pair(m, t, 0, 1, "full right")
	m, t = SkyCarPilotAxes.stick(-0.5, 0.5, DEAD)
	pair(m, t, 0.5, -0.5, "forward left")
	m, t = SkyCarPilotAxes.stick(2, -2, DEAD)
	pair(m, t, -1, 1, "past the rim")
end)

test("stick: rest inside Kit's dead zone, live just past it", function()
	assert(DEAD > 0, "Kit.SkyCar.Flight.Keys.StickDeadzone is above 0")
	local m, t = SkyCarPilotAxes.stick(DEAD * 0.6, DEAD * 0.6, DEAD)
	pair(m, t, 0, 0, "inside")
	local past = DEAD * 1.01
	m, t = SkyCarPilotAxes.stick(0, past, DEAD)
	pair(m, t, past, 0, "past")
end)

test("touch: a world move against the camera's level look", function()
	-- a camera looking down -Z (Roblox's forward): -Z is forward, +X a right turn
	local m, t = SkyCarPilotAxes.world(0, -1, 0, -1)
	pair(m, t, 1, 0, "along the look")
	m, t = SkyCarPilotAxes.world(1, 0, 0, -1)
	pair(m, t, 0, 1, "the look's right")
	m, t = SkyCarPilotAxes.world(0, 1, 0, -1)
	pair(m, t, -1, 0, "against the look")
	-- the camera turned to look down +X: +X is forward, +Z a right turn; a look with a tilt reads the same
	m, t = SkyCarPilotAxes.world(1, 0, 0.5, 0)
	pair(m, t, 1, 0, "along a turned look")
	m, t = SkyCarPilotAxes.world(0, 1, 0.5, 0)
	pair(m, t, 0, 1, "a turned look's right")
	m, t = SkyCarPilotAxes.world(1, 0, 0, 0)
	pair(m, t, 0, 0, "a straight-down look")
end)

test("pick: keys over the stick over touch, never summed", function()
	local m, t = SkyCarPilotAxes.pick(1, 0, 0, 1, -1, -1)
	pair(m, t, 1, 0, "keys held")
	m, t = SkyCarPilotAxes.pick(0, 0, 0.5, -0.5, 1, 1)
	pair(m, t, 0.5, -0.5, "stick past rest")
	m, t = SkyCarPilotAxes.pick(0, 0, 0, 0, -1, 0.25)
	pair(m, t, -1, 0.25, "touch")
	m, t = SkyCarPilotAxes.pick(0, 0, 0, 0, 0, 0)
	pair(m, t, 0, 0, "all at rest")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
