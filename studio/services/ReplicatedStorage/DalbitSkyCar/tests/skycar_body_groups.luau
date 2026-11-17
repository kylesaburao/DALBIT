--!strict
-- Offline tests for the sky car's collision groups (ReplicatedStorage.DalbitSkyCar.SkyCarBodyGroups; brief 69 item 73).
-- They catch: an underside part that is not in the collision hull (SkyCarNames.Hull), so it would never collide at all;
-- the belly shell, a nozzle, a leg strut or a pad left out, so a person under it could hold the car up; the cabin
-- floor, a door or the dome in it, so a rider would fall through or walk through a door; two groups sharing a name; a
-- rule naming a group that is not registered; and the underside colliding with characters. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_body_groups.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local SkyCarBodyGroups = require("../SkyCarBodyGroups")
local SkyCarNames = require("../SkyCarNames")

local PART = SkyCarNames.Part
local GROUP = SkyCarBodyGroups.Group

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

test("the underside is part of the collision hull, and isUnderside answers for exactly its names", function()
	local hull: { [string]: boolean } = {}
	for _, name in SkyCarNames.Hull do
		hull[name] = true
	end
	for _, name in SkyCarBodyGroups.Underside do
		check(hull[name] == true, name .. " is underside but not in the collision hull")
		check(SkyCarBodyGroups.isUnderside(name), name .. " is listed but isUnderside says no")
	end
	local listed: { [string]: boolean } = {}
	for _, name in SkyCarBodyGroups.Underside do
		listed[name] = true
	end
	for _, name in SkyCarNames.Hull do
		check(
			SkyCarBodyGroups.isUnderside(name) == (listed[name] == true),
			name .. ": isUnderside disagrees with the list"
		)
	end
end)

test("the shell, every nozzle, every leg strut and pad are underside", function()
	check(SkyCarBodyGroups.isUnderside(PART.Body.Shell), "the belly shell is not underside")
	for _, group in { PART.Pods, PART.Cruise } do
		for _, t in group do
			check(SkyCarBodyGroups.isUnderside(t.Nozzle), t.Nozzle .. " is not underside")
		end
	end
	for _, l in PART.Legs do
		check(SkyCarBodyGroups.isUnderside(l.Strut), l.Strut .. " is not underside")
		check(SkyCarBodyGroups.isUnderside(l.Pad), l.Pad .. " is not underside")
	end
end)

test("the cabin floor, the doors and the dome still meet characters", function()
	local body = PART.Body
	for _, name in { body.Floor, body.Dome, body.Spine, body.Hoops } do
		check(not SkyCarBodyGroups.isUnderside(name), name .. " is underside")
	end
	for _, d in PART.Doors do
		check(not SkyCarBodyGroups.isUnderside(d.Panel), d.Panel .. " is underside")
		check(not SkyCarBodyGroups.isUnderside(d.Glass), d.Glass .. " is underside")
	end
end)

test("the groups are distinct and registered, and the underside never collides with characters", function()
	local seen: { [string]: boolean } = {}
	for _, name in SkyCarBodyGroups.Groups do
		check(not seen[name], name .. " registered twice")
		seen[name] = true
	end
	for _, name in { GROUP.Underside, GROUP.Characters } do
		check(seen[name] == true, name .. " is a group but never registered")
	end
	local apart = false
	for _, rule in SkyCarBodyGroups.Rules do
		check(seen[rule.a] == true and seen[rule.b] == true, "a rule names an unregistered group")
		local pair = (rule.a == GROUP.Underside and rule.b == GROUP.Characters)
			or (rule.a == GROUP.Characters and rule.b == GROUP.Underside)
		apart = apart or (pair and not rule.collide)
	end
	check(apart, "no rule keeps the underside from colliding with characters")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_body_groups: " .. table.concat(failed, ", "))
end
