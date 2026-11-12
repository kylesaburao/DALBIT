-- Offline tests for the typed sky properties (the module studio/sky/client/SkyProps.luau): its accessor table's shape
-- and `missing`, the check SkyCycle runs on every key and the rain's tables. Run from the repo root:
--     luau studio/sky/tests/skyprops.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The groups below
-- are the tests' own (Kit.Atmosphere.Keys' shape, not its numbers), so the expectations don't move when Kit is tuned.
local SkyProps = require("../client/SkyProps")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

test("every accessor is a frozen getter and setter pair", function()
	eq(table.isfrozen(SkyProps.GROUPS), true, "GROUPS frozen")
	for group, props in SkyProps.GROUPS do
		eq(table.isfrozen(props), true, group .. " frozen")
		for prop, accessor in props do
			eq(type(accessor.get), "function", group .. "." .. prop .. ".get")
			eq(type(accessor.set), "function", group .. "." .. prop .. ".set")
		end
	end
end)

test("a key whose every group and property has an accessor passes, its ClockTime skipped", function()
	local key = {
		ClockTime = 12,
		Lighting = { Brightness = 1, ExposureCompensation = 0 },
		Atmosphere = { Density = 0.3, Haze = 2 },
		SunRaysEffect = { Intensity = 0 },
		Sky = { StarCount = 0, SunAngularSize = 0 },
	}
	eq(SkyProps.missing(key), nil, "missing")
end)

test("a group with no accessors is named", function()
	eq(SkyProps.missing({ ClockTime = 12, Bloom = { Intensity = 1 } }), "Bloom", "missing group")
end)

test("a property with no accessor is named with its group", function()
	eq(SkyProps.missing({ Lighting = { Brightness = 1, ShadowSoftness = 0.2 } }), "Lighting.ShadowSoftness", "missing prop")
end)

test("the interior's ambients have accessors though no key sets Ambient", function()
	eq(SkyProps.missing({ Lighting = { Ambient = 1, OutdoorAmbient = 1 } }), nil, "ambients")
end)

test("an interior's Scale reaches the sky's reflection though no key sets it", function()
	local scale = {
		Lighting = { EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1 },
		Atmosphere = { Density = 1, Haze = 1 },
	}
	eq(SkyProps.missing(scale), nil, "the interior's scaled properties")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skyprops: " .. table.concat(failed, ", "))
end
