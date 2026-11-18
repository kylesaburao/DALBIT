--!strict
-- Offline test of a bite's moment on the hotbar ring (brief 74 item 15): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/HotbarMoment.luau (the kind of a bite, the level over time, Reduce
-- Motion). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_moment.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own seconds, so the expectations don't move when Kit's are tuned.
local EatDepthNames = require("../EatDepthNames")
local HotbarMoment = require("../HotbarMoment")
local HotbarRing = require("../HotbarRing")

local passed, failed = 0, {} :: { string }

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
		return nil
	end)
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

local function near(actual: number?, expected: number, what: string?)
	if actual == nil or math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local CFG = { Flash = { Seconds = 0.8 }, Pulse = { Seconds = 0.4, Depth = 0.5 } }
local K = HotbarRing.MOMENT
local MOMENT = EatDepthNames.MOMENT

-- catches: a PERFECT bite or NEW WRAP pulsing softly, or a plain bite flashing
test("a PERFECT bite or a NEW WRAP flashes, any other bite pulses", function()
	eq(HotbarMoment.kindOf(MOMENT.Perfect), K.Flash)
	eq(HotbarMoment.kindOf(MOMENT.NewWrap), K.Flash)
	eq(HotbarMoment.kindOf(MOMENT.Bite), K.Pulse)
end)

-- catches: the flash and the pulse sharing one length
test("each kind runs its own seconds", function()
	eq(HotbarMoment.seconds(K.Flash, CFG), 0.8)
	eq(HotbarMoment.seconds(K.Pulse, CFG), 0.4)
end)

-- catches: a flash that starts dim, never ends or lingers past its seconds
test("a flash starts at level 1 and eases to over at its end", function()
	near(HotbarMoment.level(K.Flash, 0, CFG, false), 1, "start")
	local mid = HotbarMoment.level(K.Flash, 0.4, CFG, false)
	assert(mid ~= nil and mid > 0 and mid < 0.5, "eased below the linear half: " .. tostring(mid))
	eq(HotbarMoment.level(K.Flash, 0.8, CFG, false), nil, "at its end")
	eq(HotbarMoment.level(K.Flash, 5, CFG, false), nil, "long after")
end)

-- catches: a pulse as strong as a flash
test("a pulse peaks at its Depth, softer than a flash", function()
	near(HotbarMoment.level(K.Pulse, 0, CFG, false), CFG.Pulse.Depth, "peak")
	eq(HotbarMoment.level(K.Pulse, 0.4, CFG, false), nil, "over")
end)

-- catches: a flash or pulse animating with Reduce Motion on
test("Reduce Motion gives no moment: the ring holds its lit strength", function()
	eq(HotbarMoment.level(K.Flash, 0, CFG, true), nil, "flash")
	eq(HotbarMoment.level(K.Pulse, 0, CFG, true), nil, "pulse")
end)

-- catches: a negative elapsed time drawing a moment
test("a time before the moment began is no moment", function()
	eq(HotbarMoment.level(K.Flash, -0.1, CFG, false), nil)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hotbar_moment: " .. table.concat(failed, ", "))
end
