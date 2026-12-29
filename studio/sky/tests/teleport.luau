--!strict
-- Offline tests for the staff teleport's groups (brief 42 answers 49 and 61): the targets Kit publishes on the Panel
-- (Kit.Lifts.TeleportGroups, ExtraTeleports and the Panel's Teleports, TeleportLabels, TeleportGroupOf,
-- TeleportGroupIds and TeleportGroupLabels), the panel's grouping (studio/sky/client/TeleportTargets.luau) and the
-- server's acceptance by key (TeleportTargets.landable, then StaffRules.cue and word as Sky's TELEPORT target reads
-- a request and /tp). Kit is loaded three times in a shim environment (as studio/sky/tests/staff.luau's): as it is, with
-- a mock ExtraTeleports table in place of its empty one, and with the context plan beside it, as the place holds it,
-- for the Hanmadang stops, which are also held to the real SeoulPlan: its Root header and the three sections the stops
-- stand in (Site, Stadium, Production); the other sections are not read, so the suite never parses the whole plan.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/sky/tests/teleport.luau studio/build/Plan.luau kit studio/context/SeoulPlan.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local TeleportTargets = require("../client/TeleportTargets")
local StaffRules = require("../StaffRules")
local SkyNames = require("../client/SkyNames")
local ContextPlan = require("../../context/ContextPlan")
local SeoulPlanSite = require("../../context/SeoulPlanSite")
local SeoulPlanStadium = require("../../context/SeoulPlanStadium")
local SeoulPlanProduction = require("../../context/SeoulPlanProduction")
local BuildingFrame = require("../../build/BuildingFrame")
local FloorLanding = require("../../build/FloorLanding")

local planSrc: string?, kitSrc: string?, seoulSrc: string? = ...
assert(
	planSrc ~= nil and kitSrc ~= nil and seoulSrc ~= nil,
	"pass Plan.luau, Kit and SeoulPlan.luau source (see the header)"
)

-- the real SeoulPlan header with only the sections the stops stand in: the others read as empty tables
local SEOUL_SECTIONS: { [string]: any } = {
	["./SeoulPlanSite"] = SeoulPlanSite,
	["./SeoulPlanStadium"] = SeoulPlanStadium,
	["./SeoulPlanProduction"] = SeoulPlanProduction,
}
local SeoulPlan: any
do
	local f = assert(loadstring(seoulSrc, "SeoulPlan"))
	setfenv(f, {
		require = function(path: string): any
			return SEOUL_SECTIONS[path] or {}
		end,
	})
	SeoulPlan = f()
end

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path: string): any
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x: number?, y: number?, z: number?)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules: { [string]: any } = { ContextPlan = ContextPlan }
-- the DalbitBuild folder's parent as the place holds it: a DalbitContext with its ContextPlan
local CONTEXT_FOLDER, CONTEXT_MODULE = "DalbitContext", "ContextPlan"
local buildParent = {
	FindFirstChild = function(_, name: string): any
		if name ~= CONTEXT_FOLDER then
			return nil
		end
		return {
			FindFirstChild = function(_, child: string): any
				return if child == CONTEXT_MODULE then child else nil
			end,
		}
	end,
}
-- the warnings a load printed, by text
local warned: { string } = {}
local function load(src: string, name: string, up: any?): any
	local env = setmetatable({
		script = { Parent = { Plan = "Plan", Parent = up } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r: number, g: number, b: number)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r: number, g: number, b: number)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
		warn = function(text: string)
			table.insert(warned, text)
		end,
	}, { __index = getfenv(1) })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")

-- Kit's empty extra table, and the mock put in its place: a Below target listed before the Towers ones (the group
-- order is Kit's, not the table's), two Towers targets in their order, and three Kit must leave out (a key Moonlight's
-- floors hold, a label with the list separator, a group Kit doesn't name)
local EMPTY = "Kit.Lifts.ExtraTeleports = {}\n"
local MOCK = [[Kit.Lifts.ExtraTeleports = {
	{ key = "PIT", label = "PIT STAGE", group = Kit.Lifts.TeleportGroup.Below, x = 1, y = 2, z = -30 },
	{ key = "T1L", label = "T1 LOBBY", group = Kit.Lifts.TeleportGroup.Towers, x = 10, y = 20, z = 0 },
	{ key = "T1D", label = "T1 SKY DECK", group = Kit.Lifts.TeleportGroup.Towers, x = 10, y = 20, z = 400 },
	{ key = "150", label = "TAKEN", group = Kit.Lifts.TeleportGroup.Towers, x = 0, y = 0, z = 0 },
	{ key = "BAD", label = "A,B", group = Kit.Lifts.TeleportGroup.Below, x = 0, y = 0, z = 0 },
	{ key = "NOWHERE", label = "NOWHERE", group = "Elsewhere", x = 0, y = 0, z = 0 },
}
]]
local start = string.find(kitSrc, EMPTY, 1, true)
assert(start ~= nil, "Kit holds its empty ExtraTeleports line")
assert(string.find(kitSrc, EMPTY, start + 1, true) == nil, "Kit holds one ExtraTeleports line")
warned = {}
local mocked = load(string.sub(kitSrc, 1, start - 1) .. MOCK .. string.sub(kitSrc, start + #EMPTY), "KitMock")
local mockWarned = warned
warned = {}
local live = load(kitSrc, "KitLive", buildParent)
local liveWarned = warned

-- ---------------------------------------------------------------- harness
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

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local SEP = SkyNames.ListSeparator
local function split(list: string): { string }
	return string.split(list, SEP)
end
-- Moonlight's open floors lowest first, as the lifts' Floors less those Kit.Lifts.isClosed names (a closed floor has no
-- chip)
local function floorKeys(kit: any): { string }
	local keys = {}
	for key in kit.Lifts.Floors do
		if not kit.Lifts.isClosed(key) then
			table.insert(keys, key)
		end
	end
	table.sort(keys, function(a, b)
		return kit.Lifts.Floors[a].z < kit.Lifts.Floors[b].z
	end)
	return keys
end
-- the landings by key, as SkyStaff reads them: the floors' (FloorLanding.teleport's point, in numbers here, where no
-- Vector3 is) and the extra targets Kit placed
local function spotsOf(kit: any): { [string]: any }
	local spots = {}
	local t = kit.Lifts.Teleport
	for key in kit.Lifts.Floors do
		local l = FloorLanding.of(kit, key)
		local x, y, z = BuildingFrame.plateToWorld(l.frame, t.x, t.y, l.z)
		spots[key] = { X = x, Y = y, Z = z }
	end
	for _, extra in kit.Lifts.ExtraTeleports do
		if extra.teleport ~= nil then
			spots[extra.key] = extra.teleport
		end
	end
	return spots
end
local function groupsOf(panel: any): ({ TeleportTargets.Group }, { string })
	return TeleportTargets.groups(
		split(panel.Teleports),
		split(panel.TeleportLabels),
		split(panel.TeleportGroupOf),
		split(panel.TeleportGroupIds),
		split(panel.TeleportGroupLabels)
	)
end

-- ---------------------------------------------------------------- Kit as it is: the chips
test("Kit: the chips are Moonlight's open floors lowest first, each its key and English name, all Moonlight", function()
	local P, G = Kit.Atmosphere.Panel, Kit.Lifts.TeleportGroup
	local keys = floorKeys(Kit)
	local labels, groupOf = {}, {}
	for i, key in keys do
		labels[i] = key .. " " .. Kit.Lifts.Floors[key].en
		groupOf[i] = G.Moonlight
	end
	eq(P.Teleports, table.concat(keys, SEP), "the keys")
	eq(P.TeleportLabels, table.concat(labels, SEP), "the labels")
	eq(P.TeleportGroupOf, table.concat(groupOf, SEP), "every chip in Moonlight")
	eq(#Kit.Lifts.ExtraTeleports, 0, "no extra target with no context plan")
end)

test("Kit: the groups in order, Moonlight first, each label in capitals with no middle dot", function()
	local P, G = Kit.Atmosphere.Panel, Kit.Lifts.TeleportGroup
	eq(P.TeleportGroupIds, table.concat({ G.Moonlight, G.Towers, G.Hanmadang, G.Below }, SEP), "the order")
	for _, label in split(P.TeleportGroupLabels) do
		eq(label, string.upper(label), "in capitals: " .. label)
		eq(string.find(label, "\u{00B7}", 1, true), nil, "no middle dot: " .. label)
	end
	eq(#split(P.TeleportGroupLabels), #split(P.TeleportGroupIds), "a label per group")
end)

test("the panel: Moonlight alone draws one group with no sub-heading", function()
	local groups, skipped = groupsOf(Kit.Atmosphere.Panel)
	eq(#groups, 1, "one group")
	eq(groups[1].id, Kit.Lifts.TeleportGroup.Moonlight, "Moonlight")
	eq(#groups[1].chips, #floorKeys(Kit), "a chip per open floor")
	eq(#skipped, 0, "nothing left out")
	eq(TeleportTargets.headed(groups), false, "no sub-heading")
end)

-- ---------------------------------------------------------------- Kit with the mock extra table
test("Kit, mock: the extra targets publish group by group in Kit's order, table order within a group", function()
	local P, G = mocked.Atmosphere.Panel, mocked.Lifts.TeleportGroup
	local keys, groupOf = floorKeys(mocked), {}
	for i in keys do
		groupOf[i] = G.Moonlight
	end
	local floors = #keys
	table.insert(keys, "T1L")
	table.insert(keys, "T1D")
	table.insert(keys, "PIT")
	table.insert(groupOf, G.Towers)
	table.insert(groupOf, G.Towers)
	table.insert(groupOf, G.Below)
	eq(P.Teleports, table.concat(keys, SEP), "the keys")
	eq(P.TeleportGroupOf, table.concat(groupOf, SEP), "the groups")
	local labels = split(P.TeleportLabels)
	eq(labels[floors + 1], "T1 LOBBY", "the first tower chip's label")
	eq(labels[floors + 3], "PIT STAGE", "the pit's label")
	eq(#labels, #keys, "a label per key")
end)

test("Kit, mock: a taken key, a label with the separator and an unknown group warn and are left out", function()
	eq(#mockWarned, 3, "three warnings")
	local keys = split(mocked.Atmosphere.Panel.Teleports)
	eq(table.find(keys, "BAD"), nil, "the comma label")
	eq(table.find(keys, "NOWHERE"), nil, "the unknown group")
	local count = 0
	for _, key in keys do
		if key == "150" then
			count += 1
		end
	end
	eq(count, 1, "the floor's key once")
	local pit = mocked.Lifts.ExtraTeleports[1]
	local spot = mocked.world(pit.x, pit.y, pit.z)
	eq(pit.teleport.X, spot.X, "the landing's world x")
	eq(pit.teleport.Y, spot.Y, "the landing's world y")
	eq(pit.teleport.Z, spot.Z, "the landing's world z")
	eq(mocked.Lifts.ExtraTeleports[5].teleport, nil, "no landing for one left out")
end)

test("the panel, mock: Moonlight, SEOUL TOWERS and BELOW in order, each its chips, under sub-headings", function()
	local groups, skipped = groupsOf(mocked.Atmosphere.Panel)
	local G = mocked.Lifts.TeleportGroup
	eq(#skipped, 0, "nothing left out")
	eq(#groups, 3, "three groups")
	eq(groups[1].id, G.Moonlight, "first")
	eq(groups[2].id, G.Towers, "second")
	eq(groups[2].label, "SEOUL TOWERS", "the towers' sub-heading")
	eq(groups[2].chips[1].key, "T1L", "the towers' first chip")
	eq(groups[2].chips[2].label, "T1 SKY DECK", "the towers' second chip")
	eq(groups[3].label, "BELOW", "the third sub-heading")
	eq(groups[3].chips[1].key, "PIT", "the pit")
	eq(TeleportTargets.headed(groups), true, "sub-headings")
end)

test("the server, mock: a teleport to an extra target's key is taken, an unknown key refused", function()
	local accepted, missing = TeleportTargets.landable(split(mocked.Atmosphere.Panel.Teleports), spotsOf(mocked))
	eq(#missing, 0, "every published key has a landing")
	eq(StaffRules.cue(accepted, "T1D"), "T1D", "a tower's key")
	eq(StaffRules.cue(accepted, "PIT"), "PIT", "the pit's key")
	eq(StaffRules.cue(accepted, "150"), "150", "a floor's key")
	eq(StaffRules.word(accepted, " t1l"), "T1L", "/tp, any case")
	eq(StaffRules.cue(accepted, "NOWHERE"), nil, "a key Kit left out")
	eq(StaffRules.cue(accepted, "nope"), nil, "an unknown key")
	eq(StaffRules.cue(accepted, 3), nil, "not a string")
end)

-- ---------------------------------------------------------------- Kit with the context plan: the Hanmadang stops
local FLOOR_KEY, ENTRY_KEY = "Hanmadang_FLOOR", "Hanmadang_ENTRY"
test("staff targets follow built house lobbies, with the other groups unchanged", function()
	local panel, lifts = live.Atmosphere.Panel, live.Lifts
	local published = {
		keys = split(panel.Teleports),
		labels = split(panel.TeleportLabels),
		groupOf = split(panel.TeleportGroupOf),
	}
	local floors = { lifts.LOWER, lifts.MAIN }
	local function checkHouse(expected: string?)
		local out = TeleportTargets.available(published, lifts.TeleportGroup.Moonlight, floors)
		local accepted = TeleportTargets.landable(out.keys, spotsOf(live))
		eq(StaffRules.cue(accepted, lifts.Narae), expected, "panel")
		eq(StaffRules.word(accepted, lifts.Narae), expected, "/tp")
		eq(StaffRules.cue(accepted, lifts.STREET), nil, "no street lobby")
		eq(StaffRules.cue(accepted, lifts.MAIN), lifts.MAIN, "restaurant")
		eq(StaffRules.cue(accepted, FLOOR_KEY), FLOOR_KEY, "stadium")
		for i, key in out.keys do
			local j = assert(table.find(published.keys, key))
			eq(out.labels[i], published.labels[j], "label for " .. key)
			eq(out.groupOf[i], published.groupOf[j], "group for " .. key)
		end
	end
	checkHouse(nil)
	if live.DataCentre.Enabled then
		table.insert(floors, lifts.Narae)
		checkHouse(lifts.Narae)
	end
end)
-- the extra target with this key
local function stopOf(key: string): any
	for _, t in live.Lifts.ExtraTeleports do
		if t.key == key then
			return t
		end
	end
	error("no stop " .. key)
end

test("Kit, live: the HANMADANG group after the open floors, its two chips in order, under sub-headings", function()
	eq(#liveWarned, 0, "no warning")
	local groups, skipped = groupsOf(live.Atmosphere.Panel)
	eq(#skipped, 0, "nothing left out")
	eq(#groups, 2, "two groups")
	eq(groups[1].id, live.Lifts.TeleportGroup.Moonlight, "Moonlight first")
	eq(#groups[1].chips, #floorKeys(live), "a chip per open floor")
	local stadium = groups[2]
	eq(stadium.id, live.Lifts.TeleportGroup.Hanmadang, "Hanmadang second")
	eq(stadium.label, "HANMADANG", "its sub-heading")
	eq(#stadium.chips, 2, "two chips")
	eq(stadium.chips[1].key, FLOOR_KEY, "the floor's key")
	eq(stadium.chips[1].label, "FLOOR", "the floor's chip")
	eq(stadium.chips[2].key, ENTRY_KEY, "the entry's key")
	eq(stadium.chips[2].label, "MAIN ENTRY", "the entry's chip")
	for _, chip in stadium.chips do
		eq(chip.label, string.upper(chip.label), "in capitals: " .. chip.label)
		eq(string.find(chip.label, "\u{00B7}", 1, true), nil, "no middle dot: " .. chip.label)
	end
	eq(TeleportTargets.headed(groups), true, "sub-headings")
end)

test("the server, live: a chip and /tp both take the stops' keys, each with its world landing", function()
	local accepted, missing = TeleportTargets.landable(split(live.Atmosphere.Panel.Teleports), spotsOf(live))
	eq(#missing, 0, "every published key has a landing")
	eq(StaffRules.cue(accepted, FLOOR_KEY), FLOOR_KEY, "the floor's chip")
	eq(StaffRules.cue(accepted, ENTRY_KEY), ENTRY_KEY, "the entry's chip")
	eq(StaffRules.word(accepted, " hanmadang_floor"), FLOOR_KEY, "/tp to the floor, any case")
	eq(StaffRules.word(accepted, "HANMADANG_ENTRY"), ENTRY_KEY, "/tp to the entry, any case")
	for _, key in { FLOOR_KEY, ENTRY_KEY } do
		local stop = stopOf(key)
		local spot = live.world(stop.x, stop.y, stop.z)
		eq(stop.teleport.X, spot.X, key .. " world x")
		eq(stop.teleport.Y, spot.Y, key .. " world height")
		eq(stop.teleport.Z, spot.Z, key .. " world z")
	end
end)

-- whether the plan point stands inside the exclusion box, grown by margin
local function inBox(x: number, y: number, box: any, margin: number): boolean
	local a = math.rad(box.Yaw)
	local dx, dy = x - box.C[1], y - box.C[2]
	local along = dx * math.cos(a) + dy * math.sin(a)
	local across = -dx * math.sin(a) + dy * math.cos(a)
	return math.abs(along) <= box.S[1] / 2 + margin and math.abs(across) <= box.S[2] / 2 + margin
end

-- each unpitched part row (shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, as docs/detail-notes/seoul/rows.md) that
-- stands in the column over the plan point within CLEAR studs, from over a flush inlay to head height
local CLEAR, FLUSH, HEAD = 4, 0.1, 8
local function standing(rows: { { number } }, x: number, y: number): number
	local count = 0
	for _, r in rows do
		if r[9] == 0 and r[10] == 0 and r[4] + r[7] / 2 > FLUSH and r[4] - r[7] / 2 < HEAD then
			local a = math.rad(r[8])
			local dx, dy = x - r[2], y - r[3]
			local along = math.abs(dx * math.cos(a) + dy * math.sin(a)) - r[5] / 2
			local across = math.abs(-dx * math.sin(a) + dy * math.cos(a)) - r[6] / 2
			if along <= CLEAR and across <= CLEAR then
				count += 1
			end
		end
	end
	return count
end

local function clearOfParts(key: string, x: number, y: number)
	eq(standing(SeoulPlan.Site.Parts, x, y), 0, key .. " clear of the site's parts")
	eq(standing(SeoulPlan.Stadium.Parts, x, y), 0, key .. " clear of the stadium's parts")
	eq(standing(SeoulPlan.Production.Parts, x, y), 0, key .. " clear of the production's parts")
	for _, p in SeoulPlan.Site.Pieces do
		assert(math.max(math.abs(p[2] - x), math.abs(p[3] - y)) > CLEAR, key .. " clear of a site piece")
	end
end

test(
	"the real plan: the floor's stop stands in the audience floor's ring, clear of the stage and the pylons",
	function()
		local floor = SeoulPlan.Production.Spots.Floor
		local stop = stopOf(FLOOR_KEY)
		eq(stop.z, floor.Z + SeoulPlan.Root.z, "on the floor's level")
		local r = math.sqrt((stop.x - floor.Centre[1]) ^ 2 + (stop.y - floor.Centre[2]) ^ 2)
		assert(r > floor.InnerR and r < floor.OuterR, "inside the floor's ring, at " .. r)
		for _, box in floor.Exclusions do
			eq(inBox(stop.x, stop.y, box, CLEAR), false, "clear of " .. box.Id)
		end
		eq(stop.y, floor.Centre[2], "on the arrival axis")
		assert((floor.Centre[1] - stop.x) * live.Lifts.Teleport.toward > 0, "faces the stage")
		clearOfParts(FLOOR_KEY, stop.x, stop.y)
	end
)

test("the real plan: the entry's stop stands on the entry plaza on the axis, facing the entrance", function()
	local road = SeoulPlan.Site.District.Boulevard
	local stop = stopOf(ENTRY_KEY)
	local entrance = SeoulPlan.Root.landmarks.entrance
	eq(stop.z, SeoulPlan.Root.z, "on the street's level")
	eq(stop.y, road.y, "on the boulevard's centre line")
	eq(stop.y, entrance[2], "on the entrance's axis")
	assert(stop.x > road.endX, "east of the boulevard's end")
	assert((entrance[1] - stop.x) * live.Lifts.Teleport.toward > 0, "faces the entrance")
	clearOfParts(ENTRY_KEY, stop.x, stop.y)
end)

-- ---------------------------------------------------------------- the pure rules, on their own lists
test("groups: a group with no chip is hidden; a chip with no label or a group not listed is left out", function()
	local groups, skipped = TeleportTargets.groups(
		{ "A", "B", "C", "D" },
		{ "A ONE", "B TWO", "C THREE" },
		{ "Home", "Far", "Away", "Far" },
		{ "Home", "Near", "Far" },
		{ "HOME", "NEAR", "FAR" }
	)
	eq(#groups, 2, "Near has no chip")
	eq(groups[1].id, "Home", "the first")
	eq(groups[2].id, "Far", "the second")
	eq(#groups[2].chips, 1, "D has no label")
	eq(groups[2].chips[1].label, "B TWO", "B's label")
	eq(table.concat(skipped, " "), "C D", "C's group isn't listed, D has no label")
end)

test("groups: a group without a label is left out with its chips", function()
	local groups, skipped = TeleportTargets.groups({ "A", "B" }, { "A", "B" }, { "One", "Two" }, { "One", "Two" }, {
		"ONE",
	})
	eq(#groups, 1, "one group")
	eq(table.concat(skipped, " "), "B", "B's group has no label")
end)

test("landable: the keys with a landing in order, and the keys without one", function()
	local ok, missing = TeleportTargets.landable({ "A", "B", "C" }, { A = 1, C = 3 })
	eq(table.concat(ok, " "), "A C", "the landable")
	eq(table.concat(missing, " "), "B", "the missing")
end)

-- ---------------------------------------------------------------- the server's extra targets (SkyTeleports' rules)
test(
	"extend: the Seoul chips after Kit's, the panel's groups then holding them, Kit's lists left as they are",
	function()
		local panel = Kit.Atmosphere.Panel
		local published = {
			keys = split(panel.Teleports),
			labels = split(panel.TeleportLabels),
			groupOf = split(panel.TeleportGroupOf),
		}
		local before = #published.keys
		local T, B = Kit.Lifts.TeleportGroup.Towers, Kit.Lifts.TeleportGroup.Below
		local extras: { TeleportTargets.Extra } = {
			{ key = "Needle_Lobby", label = "L LOBBY", group = T, x = 1, y = 2, z = 0 },
			{ key = "Needle_SkyFloor", label = "270 SKY DECK", group = T, x = 1, y = 2, z = 2660 },
			{ key = "GoodsLift_DOCK", label = "B1 DOCK", group = B, x = 3, y = 4, z = -20 },
		}
		local out, accepted, refused = TeleportTargets.extend(published, extras, split(panel.TeleportGroupIds), SEP)
		eq(#refused, 0, "refused")
		eq(#accepted, 3, "accepted")
		eq(#published.keys, before, "Kit's lists unchanged")
		eq(#out.keys, before + 3, "the new keys")
		eq(out.keys[before + 2], "Needle_SkyFloor", "after Kit's, in order")
		local groups = TeleportTargets.groups(
			out.keys,
			out.labels,
			out.groupOf,
			split(panel.TeleportGroupIds),
			split(panel.TeleportGroupLabels)
		)
		eq(#groups, 3, "Moonlight, SEOUL TOWERS and BELOW")
		eq(groups[2].id, T, "the towers second")
		eq(groups[2].chips[2].label, "270 SKY DECK", "the sky deck's chip")
		eq(groups[3].chips[1].key, "GoodsLift_DOCK", "the dock under BELOW")
	end
)

test(
	"extend: a taken key, a key of two words, a label with the separator, no landing and no group are refused",
	function()
		local T = Kit.Lifts.TeleportGroup.Towers
		local published = { keys = { "150" }, labels = { "150 HALL" }, groupOf = { Kit.Lifts.TeleportGroup.Moonlight } }
		local ids = split(Kit.Atmosphere.Panel.TeleportGroupIds)
		local extras: { any } = {
			{ key = "150", label = "TAKEN", group = T, x = 0, y = 0, z = 0 },
			{ key = "TWO WORDS", label = "TWO", group = T, x = 0, y = 0, z = 0 },
			{ key = "SEP", label = "A" .. SEP .. "B", group = T, x = 0, y = 0, z = 0 },
			{ key = "NOWHERE", label = "NOWHERE", group = T, x = 0, y = 0 },
			{ key = "LOST", label = "LOST", group = "Elsewhere", x = 0, y = 0, z = 0 },
			{ key = "OK", label = "OK", group = T, x = 0, y = 0, z = 0 },
			{ key = "OK", label = "TWICE", group = T, x = 0, y = 0, z = 0 },
		}
		local out, accepted, refused = TeleportTargets.extend(published, extras, ids, SEP)
		eq(table.concat(refused, " "), "150 TWO WORDS SEP NOWHERE LOST OK", "refused, in order")
		eq(#accepted, 1, "one taken")
		eq(table.concat(out.keys, " "), "150 OK", "the lists")
	end
)

test(
	"towerGroups: each named tower its own group after its group, its name the heading; SEOUL TOWERS draws nothing",
	function()
		local panel = Kit.Atmosphere.Panel
		local T, B = Kit.Lifts.TeleportGroup.Towers, Kit.Lifts.TeleportGroup.Below
		local needle = { id = "Needle", label = "NEEDLE" }
		local extras: { TeleportTargets.Extra } = {
			{ key = "Needle_Lobby", label = "LOBBY", group = T, x = 1, y = 2, z = 0, tower = needle },
			{
				key = "Gust_Lobby",
				label = "LOBBY",
				group = T,
				x = 5,
				y = 6,
				z = 0,
				tower = { id = "Gust", label = "GUST" },
			},
			{ key = "Needle_SkyFloor", label = "SKY DECK", group = T, x = 1, y = 2, z = 2660, tower = needle },
			{
				key = "Odd_Lobby",
				label = "LOBBY",
				group = T,
				x = 7,
				y = 8,
				z = 0,
				tower = { id = "Odd", label = "A" .. SEP .. "B" },
			},
			{ key = "GoodsLift_DOCK", label = "B1 DOCK", group = B, x = 3, y = 4, z = -20 },
		}
		local ids, labels = split(panel.TeleportGroupIds), split(panel.TeleportGroupLabels)
		local tg = TeleportTargets.towerGroups(extras, ids, labels, SEP)
		eq(table.concat(tg.unheaded, " "), "Odd_Lobby", "a tower name with the separator stays under its group")
		eq(extras[1].group, T, "the extras unchanged")
		local at = table.find(tg.ids, T)
		assert(at ~= nil, "the towers' group kept")
		eq(tg.labels[at + 1], "NEEDLE", "NEEDLE right after it, first seen first")
		eq(tg.labels[at + 2], "GUST", "then GUST")
		eq(#tg.ids, #ids + 2, "two towers' groups added")
		eq(#tg.labels, #tg.ids, "a label per group")
		eq(tg.extras[1].group, tg.ids[at + 1], "NEEDLE's lobby in NEEDLE's group")
		eq(tg.extras[3].group, tg.ids[at + 1], "NEEDLE's sky deck in NEEDLE's group")
		eq(tg.extras[2].group, tg.ids[at + 2], "GUST's lobby in GUST's group")
		eq(tg.extras[4].group, T, "the odd tower's chip left under SEOUL TOWERS")
		eq(tg.extras[5].group, B, "the dock under BELOW")
		local published = {
			keys = split(panel.Teleports),
			labels = split(panel.TeleportLabels),
			groupOf = split(panel.TeleportGroupOf),
		}
		local out, _, refused =
			TeleportTargets.extend(published, { tg.extras[1], tg.extras[2], tg.extras[3], tg.extras[5] }, tg.ids, SEP)
		eq(#refused, 0, "every tower's chip taken")
		local groups = TeleportTargets.groups(out.keys, out.labels, out.groupOf, tg.ids, tg.labels)
		local heads = {}
		for _, g in groups do
			table.insert(heads, g.label)
		end
		eq(
			table.concat(heads, ","),
			"MOONLIGHT,NEEDLE,GUST,BELOW",
			"the headings: the towers' names in SEOUL TOWERS' place"
		)
		eq(groups[2].chips[1].label .. "," .. groups[2].chips[2].label, "LOBBY,SKY DECK", "NEEDLE's chips")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
