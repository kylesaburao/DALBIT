--!strict
-- Offline tests for the sky car probe's pure part (ReplicatedStorage.DalbitSkyCar.SkyCarProbe.missHeight; brief 80
-- item 3) on Kit's own probe values. They catch: a miss that reads the full probe reach over a car that is near the
-- street (so the ground not streamed in reads as high up), one that reads past HeightProbe or below zero, and a miss
-- with no known street that reads anything but HeightProbe.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_probe.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local SkyCarProbe = require("../SkyCarProbe")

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

test("a miss near a known street reads the height over it", function()
	local street = 1000
	check(SkyCarProbe.missHeight(street + F.ExitDrop, street, F) == F.ExitDrop, "height over the street")
	check(SkyCarProbe.missHeight(street - 5, street, F) == 0, "below the street reads zero")
end)

test("a miss more than HeightProbe over the street, or with no street, reads HeightProbe", function()
	check(SkyCarProbe.missHeight(1000 + 2 * F.HeightProbe, 1000, F) == F.HeightProbe, "far above the street")
	check(SkyCarProbe.missHeight(1000, nil, F) == F.HeightProbe, "no street")
end)

print(passed .. " passed, " .. #failed .. " failed")
if #failed > 0 then
	error("tests failed: " .. table.concat(failed, ", "))
end
