--!strict
-- Offline tests for the show core's groupings (studio/club/client/Show/Groupings.luau) on the tests' synthetic rig
-- (rig.luau): all and distributed, mirror pairs matching Hammer.groups, neighbour groups, spatial banks and radial
-- sectors, each fallback named with reason Downgraded, fixtures without Aim ungrouped, zero fixtures (A01), the same
-- grouping whatever the manifest's order, the pair side, and the active-share subset (answer 17): its count, that it
-- is stable per cue and spread across the groups. Run from the repo root:
--     luau studio/club/tests/show/groupings.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SceneTypes = require("../../client/Show/SceneTypes")
local Groupings = require("../../client/Show/Groupings")
local Hammer = require("../../client/Show/Hammer")
local Patterns = require("../../client/Show/Patterns")
local Rig = require("./rig")
local Specs = require("./specs")

type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Grouping = ShowTypes.Grouping
type Grouped = SceneTypes.Grouped

local GROUPING = ShowNames.Grouping
local REASON = ShowNames.Reason
local TOLERANCE = 1e-9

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOLERANCE then
		error(string.format("%s: expected %.9f, got %.9f", what, b, a), 2)
	end
end

local function pit(): Zone
	for _, zone in Rig.manifest().zones do
		if zone.id == Rig.PIT then
			return zone
		end
	end
	error("no pit")
end

local function form(fixtures: { Fixture }, grouping: Grouping, groups: number): Grouped
	return Groupings.form(fixtures, grouping, pit(), groups, Specs.rigMirror())
end

-- the slots' group sizes
local function sizes(grouped: Grouped): { number }
	local out: { number } = {}
	for _, slot in grouped.slots do
		for g = #out + 1, slot.groupCount do
			out[g] = 0
		end
		out[slot.group] += 1
	end
	return out
end

test("all and distributed are one group by id rank", function()
	local fixtures = Rig.manifest().fixtures
	local all = form(fixtures, GROUPING.All, 1)
	eq(all.grouping, GROUPING.All, "all formed")
	eq(all.reason, nil, "no reason")
	for i, slot in all.slots do
		eq(slot.group, 1, "all group " .. i)
		near(slot.u, (i - 0.5) / #fixtures, "all u " .. i)
	end
	local spread = form(fixtures, GROUPING.Distributed, 1)
	for i, slot in spread.slots do
		eq(slot.groupCount, 1, "distributed count " .. i)
		near(slot.u, (i - 0.5) / #fixtures, "distributed u " .. i)
	end
end)

test("mirror pairs match Hammer.groups", function()
	local config = Rig.config({})
	local fixtures = config.manifest.fixtures
	local grouped = form(fixtures, GROUPING.MirrorPairs, 1)
	eq(grouped.grouping, GROUPING.MirrorPairs, "formed")
	eq(grouped.reason, nil, "no reason")
	local hammer = Hammer.groups(fixtures, config.hammer)
	assert(hammer.ok, "Hammer.groups")
	local h = hammer.value
	for i, f in fixtures do
		local slot = grouped.slots[i]
		eq(Groupings.side(slot), h.group[f.id], "side " .. f.id)
		local o = h.slot[f.id]
		if o ~= nil then
			near(2 * slot.u - 1, o, "fan slot " .. f.id)
		else
			local partner = slot.partner
			assert(partner ~= nil, "B has a partner " .. f.id)
			eq(fixtures[partner].id, h.partner[f.id], "partner " .. f.id)
			eq(grouped.slots[partner].partner, i, "the partner points back " .. f.id)
		end
	end
end)

test("mirror pairs without a plane or a pair fall back to distributed", function()
	local fixtures = Rig.manifest().fixtures
	local none = Groupings.form(fixtures, GROUPING.MirrorPairs, pit(), 1, nil)
	eq(none.grouping, GROUPING.Distributed, "no plane")
	eq(none.reason, REASON.Downgraded, "no plane reason")
	eq(none.asked, GROUPING.MirrorPairs, "asked")
	local mirror = Specs.rigMirror()
	mirror.maximumMismatch = 1e-6
	mirror.point = { x = 0.3, y = 0, z = 0 }
	local unpaired = Groupings.form(fixtures, GROUPING.MirrorPairs, pit(), 1, mirror)
	eq(unpaired.grouping, GROUPING.Distributed, "no pair")
	eq(unpaired.reason, REASON.Downgraded, "no pair reason")
end)

test("neighbour groups are contiguous round the centre, and too few fall back", function()
	local fixtures = Rig.manifest().fixtures
	local grouped = form(fixtures, GROUPING.NeighborGroups, 4)
	eq(grouped.grouping, GROUPING.NeighborGroups, "formed")
	local s = sizes(grouped)
	for g = 1, 4 do
		eq(s[g], 3, "group size " .. g)
	end
	-- head-01 (0 deg), head-09 (22.5) and head-05 (45) are the first three round from +x
	eq(grouped.slots[1].group, 1, "0 deg")
	eq(grouped.slots[9].group, 1, "22.5 deg")
	eq(grouped.slots[5].group, 1, "45 deg")
	local tight = form(fixtures, GROUPING.NeighborGroups, 7)
	eq(tight.grouping, GROUPING.Distributed, "fallback")
	eq(tight.reason, REASON.Downgraded, "fallback reason")
end)

test("spatial banks cut along the long axis", function()
	local fixtures = Rig.manifest().fixtures
	local grouped = form(fixtures, GROUPING.SpatialBanks, 3)
	eq(grouped.grouping, GROUPING.SpatialBanks, "formed")
	for i, f in fixtures do
		for j, g in fixtures do
			if grouped.slots[i].group < grouped.slots[j].group then
				assert(f.position.x <= g.position.x + TOLERANCE, "bank order " .. f.id .. " " .. g.id)
			end
		end
	end
	local over = form(fixtures, GROUPING.SpatialBanks, 13)
	eq(over.grouping, GROUPING.Distributed, "more banks than heads")
	eq(over.reason, REASON.Downgraded, "reason")
end)

test("radial sectors by angle, an empty sector falling back", function()
	local fixtures = Rig.manifest().fixtures
	local grouped = form(fixtures, GROUPING.RadialSectors, 4)
	eq(grouped.grouping, GROUPING.RadialSectors, "formed")
	for i, slot in grouped.slots do
		eq(slot.group, math.floor(slot.u * 4) + 1, "sector of " .. i)
		assert(slot.u >= 0 and slot.u < 1, "u in [0, 1)")
	end
	eq(grouped.slots[2].group, 2, "90 deg in the second sector")
	local thin = form(fixtures, GROUPING.RadialSectors, 16)
	eq(thin.grouping, GROUPING.Distributed, "radial -> neighbour -> distributed")
	eq(thin.reason, REASON.Downgraded, "reason")
	-- without the heads at 90, 135 and 157.5 degrees the second quarter is empty
	local gap: { Fixture } = {}
	for i, f in fixtures do
		if i ~= 2 and i ~= 6 and i ~= 10 then
			table.insert(gap, f)
		end
	end
	local quarters = form(gap, GROUPING.RadialSectors, 4)
	eq(quarters.grouping, GROUPING.NeighborGroups, "an empty sector falls back to neighbour groups")
	eq(quarters.reason, REASON.Downgraded, "neighbour reason")
end)

test("fixtures without Aim are ungrouped, zero fixtures form with no reason (A01)", function()
	local fixtures = Rig.manifest().fixtures
	fixtures[3].capabilities = { ShowNames.Capability.Intensity }
	local grouped = form(fixtures, GROUPING.Distributed, 1)
	eq(grouped.slots[3], Groupings.UNGROUPED, "ungrouped")
	near(grouped.slots[4].u, (3 - 0.5) / 11, "ranks skip it")
	local none = form({}, GROUPING.MirrorPairs, 1)
	eq(none.grouping, GROUPING.MirrorPairs, "formed as asked")
	eq(none.reason, nil, "no reason")
	eq(#none.slots, 0, "no slots")
end)

test("the manifest's order doesn't change a fixture's slot", function()
	local fixtures = Rig.manifest().fixtures
	local reversed: { Fixture } = {}
	for i = #fixtures, 1, -1 do
		table.insert(reversed, fixtures[i])
	end
	for _, grouping: Grouping in
		{ GROUPING.Distributed, GROUPING.NeighborGroups, GROUPING.SpatialBanks, GROUPING.RadialSectors }
	do
		local a, b = form(fixtures, grouping, 3), form(reversed, grouping, 3)
		for i = 1, #fixtures do
			local j = #fixtures + 1 - i
			eq(a.slots[i].group, b.slots[j].group, grouping .. " group " .. i)
			near(a.slots[i].u, b.slots[j].u, grouping .. " u " .. i)
		end
	end
end)

test("the pair side: odd groups A, even groups B", function()
	eq(Groupings.side({ group = 1, groupCount = 2, u = 0 }), Patterns.PairGroup.A, "1")
	eq(Groupings.side({ group = 2, groupCount = 2, u = 0 }), Patterns.PairGroup.B, "2")
	eq(Groupings.side({ group = 3, groupCount = 4, u = 0 }), Patterns.PairGroup.A, "3")
end)

local function litCount(lit: { boolean }): number
	local n = 0
	for _, on in lit do
		if on then
			n += 1
		end
	end
	return n
end

test("the active share lights ceil(share n), stable per cue (answer 17)", function()
	local fixtures = Rig.manifest().fixtures
	local grouped = form(fixtures, GROUPING.All, 1)
	for _, case in { { 0.25, 3 }, { 0.4, 5 }, { 0.1, 2 }, { 1, 12 }, { 0.7, 9 }, { 0.5, 6 } } do
		local lit = Groupings.lit(fixtures, grouped, case[1], "cue-a")
		eq(litCount(lit), case[2], "count at " .. case[1])
		local again = Groupings.lit(fixtures, grouped, case[1], "cue-a")
		for i = 1, #fixtures do
			eq(again[i], lit[i], "stable " .. i)
		end
	end
	local differs = false
	local first = Groupings.lit(fixtures, grouped, 0.25, "cue-a")
	for k = 1, 8 do
		local other = Groupings.lit(fixtures, grouped, 0.25, "cue-" .. k)
		for i = 1, #fixtures do
			differs = differs or other[i] ~= first[i]
		end
	end
	eq(differs, true, "keyed per cue")
end)

test("the lit subset spreads across the groups and inside them", function()
	local fixtures = Rig.manifest().fixtures
	local grouped = form(fixtures, GROUPING.NeighborGroups, 4)
	for k = 1, 6 do
		local key = "cue-" .. k
		local three = Groupings.lit(fixtures, grouped, 0.25, key)
		local seen: { [number]: boolean } = {}
		for i, on in three do
			if on then
				local g = grouped.slots[i].group
				eq(seen[g], nil, "one a group " .. key)
				seen[g] = true
			end
		end
		local five = Groupings.lit(fixtures, grouped, 0.4, key)
		local per: { number } = { 0, 0, 0, 0 }
		for i, on in five do
			if on then
				per[grouped.slots[i].group] += 1
			end
		end
		for g = 1, 4 do
			assert(per[g] >= 1 and per[g] <= 2, "group " .. g .. " lit " .. per[g])
		end
	end
	local single = form(fixtures, GROUPING.Distributed, 1)
	local lit = Groupings.lit(fixtures, single, 0.25, "cue-a")
	local us: { number } = {}
	for i, on in lit do
		if on then
			table.insert(us, single.slots[i].u)
		end
	end
	table.sort(us)
	for j = 2, #us do
		assert(us[j] - us[j - 1] > 3 / 12 - TOLERANCE, "spread inside the group")
	end
end)

test("a fixture without Aim is always lit", function()
	local fixtures = Rig.manifest().fixtures
	fixtures[3].capabilities = { ShowNames.Capability.Intensity }
	local grouped = form(fixtures, GROUPING.All, 1)
	local lit = Groupings.lit(fixtures, grouped, 0.1, "cue-a")
	eq(lit[3], true, "lit")
	eq(litCount(lit), 1 + math.ceil(0.1 * 11), "count")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " groupings test(s) failed: " .. table.concat(failed, "; "))
end
