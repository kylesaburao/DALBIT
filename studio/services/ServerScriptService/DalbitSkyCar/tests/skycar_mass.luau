--!strict
-- Offline tests for the sky car's mass maths (ServerScriptService.DalbitSkyCar.SkyCarMass; brief 69 item 92's note).
-- They catch: a density that does not give the hull its whole mass over its volumes; a density outside the engine's
-- range reported as in it, or one inside reported as out; and no error for a hull with no volume or a mass that is not
-- positive. Test data only, no Kit. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_mass.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarMass = require("../SkyCarMass")

-- the tests' own tolerance for a float's last bits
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
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

test("the density times the volumes' sum is the mass", function()
	local volumes = { 12.5, 40, 7.25, 0.25 }
	local mass = 300
	local d, inRange = SkyCarMass.density(mass, volumes)
	local total = 0
	for _, v in volumes do
		total += d * v
	end
	check(math.abs(total - mass) < EPS, "the hull's mass is " .. total)
	check(inRange, "a density of " .. d .. " is in the engine's range")
end)

test("a density past either end of the range is reported out of it", function()
	local range = SkyCarMass.Range
	local _, high = SkyCarMass.density(range.Max * 2, { 1 })
	local _, low = SkyCarMass.density(range.Min / 2, { 1 })
	local _, atMax = SkyCarMass.density(range.Max, { 1 })
	local _, atMin = SkyCarMass.density(range.Min, { 1 })
	check(not high and not low, "a density outside the range reads as in it")
	check(atMax and atMin, "the range's own ends read as out of it")
end)

test("no volume, or no mass, errors", function()
	check(not pcall(SkyCarMass.density, 100, {}), "an empty hull gave a density")
	check(not pcall(SkyCarMass.density, 100, { 0, 0 }), "a hull of no volume gave a density")
	check(not pcall(SkyCarMass.density, 0, { 1 }), "a mass of 0 gave a density")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_mass: " .. table.concat(failed, ", "))
end
