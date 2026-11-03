--!strict
-- Offline tests for the show venues' names table (studio/club/client/VenueNames.luau): every name a non-empty string,
-- each table frozen, the default venue ECLIPSE's manifest venue id and the rig's music name RaveRigNames'. Run from the
-- repo root:
--     luau studio/club/tests/show/venuenames.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local VenueNames = require("../../client/VenueNames")
local EclipseShowNames = require("../../client/EclipseShowNames")
local RaveRigNames = require("../../client/RaveRigNames")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function named(value: unknown, what: string)
	assert(type(value) == "string" and value ~= "", what .. ": not a non-empty string")
end

test("every name is a non-empty string and every table is frozen", function()
	assert(table.isfrozen(VenueNames), "VenueNames not frozen")
	local groups: { [string]: { [string]: string } } = {
		Attr = VenueNames.Attr,
		Tag = VenueNames.Tag,
		Rig = VenueNames.Rig,
	}
	for groupName, group in groups do
		assert(table.isfrozen(group), groupName .. " not frozen")
		for key, value in group do
			named(value, groupName .. "." .. key)
		end
	end
	named(VenueNames.Default, "Default")
end)

test("the default venue is ECLIPSE's and the rig's music name is RaveRig's", function()
	assert(VenueNames.Default == EclipseShowNames.Venue, "Default is not EclipseShowNames.Venue")
	assert(VenueNames.Rig.Music == RaveRigNames.Rig.Music, "Rig.Music is not RaveRigNames.Rig.Music")
end)

test("the rig and fixture tags and the attributes are distinct", function()
	assert(VenueNames.Tag.Rig ~= VenueNames.Tag.Fixture, "the rig and fixture tags are the same")
	assert(VenueNames.Attr.Venue ~= VenueNames.Attr.Run, "the venue and run attributes are the same")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " venue names test(s) failed: " .. table.concat(failed, "; "))
end
