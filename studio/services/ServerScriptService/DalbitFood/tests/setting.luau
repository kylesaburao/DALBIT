-- Offline tests for the live setting's layout (phase 6b1, brief 22 A5): SettingLayout on a stand-in table (a
-- rectangle as onTop); the empty setting's pieces during a sitting (brief 22 items 40 and 41: SettingPieces with
-- Setting.show and PlaceRules on a stand-in 6-top); and Setting's game-free surface. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitFood/tests/setting.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expectations are
-- worked out by hand from the stand-ins, not computed by the code under test.
local SettingLayout = require("../SettingLayout")
local SettingPieces = require("../SettingPieces")
local PlaceRules = require("../PlaceRules")
local Setting = require("../Setting")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function near(actual: number?, expected: number, what: string)
	if actual == nil or math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end
local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the stand-ins: a grill of pan 1 at the origin, its rim 0.2, a gap of 0.1, a grid 0.5 apart
local cfg = { Gap = 0.1, RimT = 0.2, Pitch = 0.5 }
-- a table top |x| <= hx, |z| <= hz: a circle is on it when it lies whole inside
local function table_(hx: number, hz: number)
	local calls = 0
	return function(x: number, z: number, r: number): boolean
		calls += 1
		return math.abs(x) + r <= hx and math.abs(z) + r <= hz
	end, function()
		return calls
	end
end

test("the grill and its rim are kept clear", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- 1 (pan) + 0.2 (rim) + 0.3 (r) + 0.1 (gap) = 1.6 from the centre at least
	eq(L:fits(1.55, 0, 0.3), false, "inside the clearance")
	eq(L:fits(1.65, 0, 0.3), true, "outside it")
end)

test("nearest: the closest grid point that fits, ties by angle, and it is taken", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- grid points: (1.5, 0) is 1.5 off (< 1.6); (1.5, 0.5) 1.58 (< 1.6); the eight at (+-1.5, +-1) and (+-1, +-1.5)
	-- are 1.80 off. Lowest angle first (atan2 from -pi): (-1.5, -1) at -2.55, then (-1, -1.5) at -2.16, 0.71 from the
	-- first (>= 0.3 + 0.3 + 0.1)
	local x, z = L:nearest(0.3)
	near(x, -1.5, "first x")
	near(z, -1, "first z")
	x, z = L:nearest(0.3)
	near(x, -1, "second x")
	near(z, -1.5, "second z")
	eq(#L:taken(), 3, "the grill and two circles")
end)

test("onTop rules out spots off the table", function()
	local onTop = table_(3, 1.2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- |z| + 0.3 <= 1.2 leaves |z| <= 0.9: the eight 1.80 off all have |z| >= 1. Of the four 2.0 off, (0, +-2) are off
	-- the table; (-2, 0) is at angle pi and (2, 0) at 0, so (2, 0) comes first
	local x, z = L:nearest(0.3)
	near(x, 2, "x")
	near(z, 0, "z")
end)

test("nothing fits: nil, nothing taken", function()
	local onTop = table_(1.5, 1.5)
	local L = SettingLayout.new(cfg, 0, 0, 1, 2, onTop)
	local x = L:nearest(0.3)
	eq(x, nil, "no spot")
	eq(#L:taken(), 1, "the grill only")
end)

test("fitsAll checks each circle against those laid, not against each other; takeAll lays them", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	local capsule = { { 2, 0, 0.3 }, { 2.3, 0, 0.3 } } -- overlapping: one piece
	eq(L:fitsAll(capsule), true, "a capsule fits")
	L:takeAll(capsule)
	eq(L:fits(2.6, 0.5, 0.3), false, "next to the capsule")
	eq(L:fitsAll({ { 2, 1.8, 0.3 } }), false, "over the table's edge (1.8 + 0.3 > 2)")
end)

test("onTop is asked only of points clear of the circles, once per point and radius", function()
	local onTop, calls = table_(3, 1.2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- the clear points before (2, 0) are the eight 1.80 off and (-2, 0)... by distance, then angle: the eight at 1.80
	-- (all off the top), then (0, -2) (angle -pi/2, off), (2, 0) (on): ten asked
	L:nearest(0.3)
	eq(calls(), 10, "first search")
	-- the second search meets the same nine off-top points from the cache; (2, 0) is now not clear; past it, (-2, 0)
	-- (angle pi) is the next point 2.0 off after (0, 2) (angle pi/2, off): two new asks
	L:nearest(0.3)
	eq(calls(), 12, "second search")
end)

test("nearestShape: the first grid point where every circle of the shape fits, all taken", function()
	local onTop = table_(3, 2)
	local L = SettingLayout.new(cfg, 0, 0, 1, 4, onTop)
	-- a pair along z, 1 apart, r 0.3: at (x, z) the circles (x, z - 0.5) and (x, z + 0.5). Each must be 1.6 off the
	-- centre and |z| + 0.5 + 0.3 <= 2. The nearest grid points by distance: (+-1.5, +-1) etc. at 1.80 fail (a circle at
	-- z 1.5 or 0.5 off with x 1.5 is 1.58 off; at z +-1.5 the outer circle reaches 2.3). (2, 0) and (-2, 0) at 2.0:
	-- circles (2, +-0.5) are 2.06 off and |0.5| + 0.3 <= 2: fit. By angle (2, 0) (0) beats (-2, 0) (pi); (0, +-2) fail
	local function pair(x: number, z: number)
		return { { x, z - 0.5, 0.3 }, { x, z + 0.5, 0.3 } }
	end
	local x, z = L:nearestShape(pair)
	near(x, 2, "x")
	near(z, 0, "z")
	eq(#L:taken(), 3, "the grill and the two circles")
	eq(L:clear(2, 0.5, 0.3), false, "taken")
end)

-- ---------------------------------------------------------------- the empty setting's pieces (brief 22 item 40)
-- A stand-in 6-top along x, the grill at the origin: plates at x = -4, 0, 4 on the north row (z = 2.2, anchors 1-3,
-- their diners facing -z) and the south row (z = -2.2, anchors 4-6, facing +z). Each place: its plate, the rice bowl
-- 0.95 to one side, the water cup 1.35 to the other, the chopstick rest 0.71 along and 0.48 toward the grill (the
-- build's offsets). Table-wide: an end-row shot glass (4.75, 1.2), the napkin box (4.75, 0.5), the utensil box
-- (-4.75, 0), a bud vase on the north row's line 1.625 past the west plate (-5.625, 2.2) and the table number
-- (5.2, 1). The rule's stand-in values: reach 1.45, toward 0.6.
local REACH, TOWARD = 1.45, 0.6
local KEEP = { NumberPlate = true }
local function part(name: string, x: number, z: number, transparency: number?, canQuery: boolean?)
	local query = if canQuery == nil then true else canQuery
	return { Name = name, x = x, z = z, Transparency = transparency or 0, CanQuery = query }
end
local function sixTop()
	local t = { parts = {}, anchors = {}, of = {} }
	for i, a in { { -4, 2.2, -1 }, { 0, 2.2, -1 }, { 4, 2.2, -1 }, { -4, -2.2, 1 }, { 0, -2.2, 1 }, { 4, -2.2, 1 } } do
		local x, z, fz = a[1], a[2], a[3]
		t.anchors[i] = { x, z, 0, fz }
		-- the first place's cup has its own transparency and no query: restore must give back exactly that
		local mine = {
			part("Plate", x, z),
			part("RiceBowl", x - 0.95, z),
			if i == 1 then part("WaterCup", x + 1.35, z, 0.25, false) else part("WaterCup", x + 1.35, z),
			part("ChopstickRest", x + 0.71, z + fz * 0.48),
		}
		t.of[i] = mine
		for _, p in mine do
			table.insert(t.parts, p)
		end
	end
	t.shot, t.napkin = part("Shot", 4.75, 1.2), part("NapkinBox", 4.75, 0.5)
	t.utensils, t.vase, t.number = part("UtensilBox", -4.75, 0), part("Vase", -5.625, 2.2), part("NumberPlate", 5.2, 1)
	t.wide = { t.shot, t.napkin, t.utensils, t.vase, t.number }
	for _, p in t.wide do
		table.insert(t.parts, p)
	end
	t.hidden = {}
	return t
end
-- whose place each part is (the table number left out, as Setting leaves out KeepVisible)
local function ownersOf(t)
	local centres = {}
	for _, p in t.parts do
		if not KEEP[p.Name] then
			centres[p] = { p.x, p.z }
		end
	end
	return SettingPieces.owners(centres, t.anchors, REACH, TOWARD)
end
-- the table as a sitting with places laid at the anchors in laid stands, shown and hidden
local function sit(t, laid: { [number]: boolean }, under: { [any]: boolean }?)
	Setting.show(t.parts, SettingPieces.hidden(ownersOf(t), laid, under or {}), t.hidden, KEEP)
end
local function shownCount(list): number
	local n = 0
	for _, p in list do
		if p.Transparency ~= 1 then
			n += 1
		end
	end
	return n
end

test("owners: each place's parts are its seat's; the end rows, the boxes and the vase are table-wide", function()
	local t = sixTop()
	local owners = ownersOf(t)
	for i = 1, 6 do
		for _, p in t.of[i] do
			eq(owners[p], i, "anchor " .. i .. "'s " .. p.Name)
		end
	end
	-- the shot: 1.25 from the plate at (4, 2.2) (within reach) but 1.0 toward the grill (past 0.6)
	eq(owners[t.shot], nil, "shot")
	-- the napkin box 1.86 off, the utensil box 2.32, the vase 1.625 on the plate's line: past the reach
	eq(owners[t.napkin], nil, "napkin box")
	eq(owners[t.utensils], nil, "utensil box")
	eq(owners[t.vase], nil, "vase")
	eq(owners[t.number], nil, "the table number is never a place's")
	-- a part 0.4 behind the middle north plate, toward its diner: that place's
	eq(SettingPieces.owners({ x = { 0, 2.6 } }, t.anchors, REACH, TOWARD).x, 2, "behind the plate")
end)

test("one diner of six: only their seat's empty place hides", function()
	local t = sixTop()
	sit(t, { [1] = true })
	eq(shownCount(t.of[1]), 0, "seat 1's four parts hidden")
	eq(t.of[1][1].CanQuery, false, "seat 1's plate unqueryable")
	for i = 2, 6 do
		eq(shownCount(t.of[i]), 4, "seat " .. i .. " keeps its empty place")
	end
	eq(shownCount(t.wide), 5, "the table-wide parts stay")
end)

test("a second diner, then the first leaves while the second stays: the first's place comes back exactly", function()
	local t = sixTop()
	sit(t, { [1] = true })
	sit(t, { [1] = true, [5] = true })
	eq(shownCount(t.of[1]) + shownCount(t.of[5]), 0, "seats 1 and 5 hidden")
	eq(shownCount(t.parts), 4 * 4 + 5, "the other four places and the table-wide parts shown")
	sit(t, { [5] = true })
	eq(shownCount(t.of[1]), 4, "seat 1 back")
	local cup = t.of[1][3]
	eq(cup.Transparency, 0.25, "its cup's own transparency")
	eq(cup.CanQuery, false, "its cup's own query")
	eq(t.of[1][1].CanQuery, true, "its plate queryable again")
	eq(shownCount(t.of[5]), 0, "seat 5 still hidden")
end)

test("SWITCH within the table: the old seat's empty place comes back, the new seat's hides", function()
	local t = sixTop()
	sit(t, { [5] = true })
	sit(t, { [6] = true })
	eq(shownCount(t.of[5]), 4, "seat 5 back")
	eq(shownCount(t.of[6]), 0, "seat 6 hidden")
end)

test("a move across tables: the old table's seat comes back, the new table's seat hides", function()
	local a, b = sixTop(), sixTop()
	sit(a, { [2] = true })
	sit(b, {})
	-- the place moves from table a's seat 2 to table b's seat 3 (a stays sat for its other diners: none laid)
	sit(a, {})
	sit(b, { [3] = true })
	eq(shownCount(a.parts), #a.parts, "table a all shown")
	eq(shownCount(b.of[3]), 0, "table b's seat 3 hidden")
	eq(shownCount(b.parts), #b.parts - 4, "the rest of table b shown")
end)

test("the sitting's end: everything back, exactly, nothing left remembered", function()
	local t = sixTop()
	sit(t, { [1] = true, [2] = true, [3] = true }, { [t.napkin] = true })
	Setting.show(t.parts, {}, t.hidden, KEEP)
	eq(shownCount(t.parts), #t.parts, "all shown")
	eq(t.of[1][3].Transparency, 0.25, "seat 1's cup's own transparency")
	eq(next(t.hidden), nil, "nothing remembered")
end)

test("register while sat: a new part hides only if its seat's place is laid", function()
	local t = sixTop()
	sit(t, { [1] = true })
	local spoon1, spoon3 = part("Spoon", -4 + 0.97, 2.2), part("Spoon", 4 + 0.97, 2.2)
	table.insert(t.parts, spoon1)
	table.insert(t.parts, spoon3)
	sit(t, { [1] = true })
	eq(spoon1.Transparency, 1, "seat 1's new spoon hidden")
	eq(spoon3.Transparency, 0, "seat 3's new spoon shown")
end)

test("table-wide parts never hide with the places; under the centre they do, but the table number never", function()
	local t = sixTop()
	local all = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true }
	sit(t, all)
	eq(shownCount(t.parts), 5, "every place hidden, the five table-wide parts shown")
	sit(t, all, { [t.napkin] = true, [t.number] = true })
	eq(t.napkin.Transparency, 1, "the napkin box under a centre entry hides")
	eq(t.number.Transparency, 0, "the table number stays")
	eq(t.shot.Transparency, 0, "the shot stays")
	-- a seat's part a centre entry went over (a 2-top's tight corner) hides too, its seat empty
	sit(t, {}, { [t.of[2][3]] = true })
	eq(t.of[2][3].Transparency, 1, "seat 2's cup under the centre")
	eq(shownCount(t.of[2]), 3, "the rest of seat 2's place stays")
end)

test("item 41: check, stand, no order: the place drops at once and its seat's empty place comes back", function()
	local t = sixTop()
	local seat = { n = 1 } -- seat 1, whose plate is anchor 1
	local player = { who = "player" }
	local function holdOf()
		return 180
	end
	local owners, checked = {}, { [player] = true }
	PlaceRules.claim(owners, { [seat] = player }, 0, holdOf, nil, checked)
	local function laid()
		local out = {}
		for _, o in owners do
			if o.seat == seat then
				out[1] = true
			end
		end
		return out
	end
	sit(t, laid())
	eq(shownCount(t.of[1]), 0, "seated: their place laid")
	PlaceRules.claim(owners, {}, 0.5, holdOf, nil, checked)
	sit(t, laid())
	eq(shownCount(t.of[1]), 4, "stood with no order since: the empty place back at the next pass")
end)

-- A 2-top as Dining's pairSetting builds it and Setting lays it (brief 22 item 40's fix): the top 4 along x by 5 across
-- (|x| <= 2, |z| <= 2.5), the grill's circle 1.16 (a small hood's 2.0 * GRILL_R 0.58: its pan 0.96 and the rim 0.2);
-- the house values Gap 0.06, Pitch 0.2; the centre's sizes from Kit (banchan 0.42, basket 0.35, the tool rest 0.575 by
-- 0.25 half). The planned places of both seats (Setting.planPlaces: plate, utensils, cup, dish) as laid circles; the
-- empty places of Props.places at both seats (the plate 1.7 off the axis; the chopsticks and their rest 0.71 along,
-- the spoon 0.97, the cup 1.35 on the diner's right; the rice bowl 0.95 on the left) as reserved parts.
local function twoTop(reserveWithGap: boolean)
	local cfg2 = { Gap = 0.06, RimT = 0.2, Pitch = 0.2 }
	local onTop = function(x: number, z: number, r: number): boolean
		return math.abs(x) + r <= 2 and math.abs(z) + r <= 2.5
	end
	local L = SettingLayout.new(cfg2, 0, 0, 0.96, 4.3, onTop)
	for _, c in {
		{ 0, 1.7, 0.572 }, { 0.845, 1.962, 0.213 }, { 0.845, 1.7, 0.213 }, { 0.845, 1.438, 0.213 },
		{ -0.72, 1.414, 0.088 }, { -0.762, 2.111, 0.13 }, { -0.762, 1.861, 0.13 },
		{ 0, -1.7, 0.572 }, { -0.845, -1.962, 0.213 }, { -0.845, -1.7, 0.213 }, { -0.845, -1.438, 0.213 },
		{ 0.72, -1.414, 0.088 }, { 0.762, -2.111, 0.13 }, { 0.762, -1.861, 0.13 },
	} do
		L:take(c[1], c[2], c[3])
	end
	-- the empty places: the north seat's diner faces -z, their right hand -x; the south's mirrored
	local parts = {}
	for _, sign in { 1, -1 } do
		local R, c = -sign, sign * 1.7
		for name, shape in {
			Plate = { 0, c, 0.55 },
			ChopstickRest = { R * 0.71, c - sign * 0.48, 1, 0, 0.3, 0.12 },
			Chopsticks = { R * 0.71, c, 0, 1, 1.2, 0.12 },
			SpoonBowl = { R * 0.97, c - sign * 0.35, 0.1 },
			Spoon = { R * 0.97, c + sign * 0.1, 0, 1, 0.7, 0.05 },
			RiceBowl = { -R * 0.95, c, 0.3 },
			WaterCup = { R * 1.35, c, 0.18 },
		} do
			local tag = (if sign > 0 then "N" else "S") .. name
			parts[tag] = SettingPieces.circles(shape)
			if reserveWithGap then
				L:takeAll(parts[tag])
			else
				L:reserve(parts[tag], tag)
			end
		end
	end
	local function toolShape(px: number, pz: number)
		-- across the line from the grill, a row of three circles of the rest's half width (Setting.layCentre's)
		local d = math.sqrt(px * px + pz * pz)
		local tx, tz = -pz / d, px / d
		local out = {}
		for i = 0, 2 do
			local o = -0.325 + 0.325 * i
			table.insert(out, { px + tx * o, pz + tz * o, 0.25 })
		end
		return out
	end
	return L, toolShape, parts
end

test("a 2-top's centre is complete with the other place still set (empty parts touched, not overlapped)", function()
	-- as before the fix, the empty places kept Gap clear: the second and third banchan find no room (TestPlace's
	-- "no room at GrillTable_81.5_200 for Banchan"). The spots (1.4, -1) and (-1.4, 1) are 0.554 from the spoons' bowls
	-- at (0.97, -1.35) and (-0.97, 1.35): clear of them (0.42 + 0.1) but not by Gap (0.58)
	local L, toolShape = twoTop(true)
	L:nearestShape(toolShape)
	local x, z0 = L:nearest(0.42)
	near(x, 1.4, "with Gap: the first banchan x")
	near(z0, 1, "with Gap: the first banchan z")
	eq((L:nearest(0.42)), nil, "with Gap: the second banchan finds no room")
	-- the fix: the same table, with or without a diner (both seats' empty parts are reserved either way)
	local parts
	L, toolShape, parts = twoTop(false)
	local z, tags
	x, z, tags = L:nearestShape(toolShape, true)
	near(x, -1.4, "tool rest x")
	near(z, -0.6, "tool rest z")
	eq(#tags, 0, "tool rest covers nothing")
	for i, at in { { 1.4, -1 }, { 1.4, 1 }, { -1.4, 1 } } do
		x, z, tags = L:nearest(0.42, true)
		near(x, at[1], "banchan " .. i .. " x")
		near(z, at[2], "banchan " .. i .. " z")
		eq(#tags, 0, "banchan " .. i .. " covers nothing")
	end
	x, z, tags = L:nearest(0.35, true)
	near(x, 1.6, "basket x")
	near(z, 0, "basket z")
	eq(#tags, 0, "the basket covers nothing: every empty part stays shown")
	-- a delivered item (no over) never lands over an empty part
	local dx, dz = L:nearest(0.3)
	for tag, circles in parts do
		eq(SettingPieces.meets({ { dx, dz, 0.3 } }, circles), false, "a delivered item over " .. tag)
	end
end)

test("reserve and over: touching a reserved part is clear; over overlaps one, names it and frees it", function()
	-- the stand-ins (grill 1, rim 0.2, gap 0.1, pitch 0.5) on a top |x| <= 2.5, |z| <= 0.5: a circle of 0.3 fits only at
	-- z = 0 and, clear of the grill (1.6 off), only at (2, 0) and (-2, 0), (2, 0) first (angle 0 before pi)
	local L = SettingLayout.new(cfg, 0, 0, 1, 3, function(x, z, r)
		return math.abs(x) + r <= 2.5 and math.abs(z) + r <= 0.5
	end)
	L:reserve({ { 2, 0.25, 0.1 } }, "east") -- 0.25 from (2, 0): overlaps a 0.3 there
	L:reserve({ { -2, 0.4, 0.1 } }, "west") -- 0.4 from (-2, 0): touches a 0.3 there
	eq(L:clear(2, 0, 0.3), false, "overlapping a reserved part is not clear")
	eq(L:clear(-2, 0, 0.3), true, "touching one is")
	local x, z, tags = L:nearest(0.3)
	near(x, -2, "first: the west spot, touching")
	eq(#tags, 0, "nothing covered")
	x = L:nearest(0.3)
	eq(x, nil, "without over: no room")
	x, z, tags = L:nearest(0.3, true)
	near(x, 2, "with over: the east spot")
	near(z, 0, "z")
	eq(tags[1], "east", "it covers the east part")
	eq(#tags, 1, "only that")
	eq(L:clear(2, 0.25, 0.01), false, "the spot is laid now")
	L = SettingLayout.new(cfg, 0, 0, 1, 3, function(x, z, r)
		return math.abs(x) + r <= 2.5 and math.abs(z) + r <= 0.5
	end)
	L:reserve({ { 2, 0.25, 0.1 } }, "east")
	L:nearest(0.3, true)
	L:nearest(0.3, true)
	eq(L:clear(2.3, 0.45, 0.01), true, "a covered part's circle is no longer kept (only the piece laid over it)")
end)

test("circles: a disc is one circle; a rectangle is squares along its length, each in its circle", function()
	local c = SettingPieces.circles({ 1, 2, 0.3 })
	eq(#c, 1, "disc")
	near(c[1][3], 0.3, "disc r")
	-- 0.6 long along x by 0.4: two squares 0.3 long, centres 0.15 either side, radius sqrt(0.2^2 + 0.15^2) = 0.25
	c = SettingPieces.circles({ 1, 2, 1, 0, 0.6, 0.4 })
	eq(#c, 2, "rect")
	near(c[1][1], 0.85, "first x")
	near(c[2][1], 1.15, "second x")
	near(c[1][2], 2, "z")
	near(c[1][3], 0.25, "r")
	-- given wider than long: 1.0 wide along z, so five squares of 0.2 along z, radius sqrt(0.1^2 + 0.1^2)
	c = SettingPieces.circles({ 0, 0, 1, 0, 0.2, 1 })
	eq(#c, 5, "turned")
	near(c[1][1], 0, "turned x")
	near(math.abs(c[1][2]), 0.4, "turned first z")
	near(c[1][3], math.sqrt(0.02), "turned r")
end)

test("meets: circles that overlap meet; touching or apart do not", function()
	eq(SettingPieces.meets({ { 0, 0, 1 } }, { { 1.5, 0, 1 } }), true, "overlap")
	eq(SettingPieces.meets({ { 0, 0, 1 } }, { { 2, 0, 1 } }), false, "touching")
	eq(SettingPieces.meets({ { 0, 0, 1 }, { 5, 0, 1 } }, { { 3, 3, 0.5 }, { 5, 1.5, 1 } }), true, "one pair of several")
end)

test("Setting without a game: no plate for an unknown table; equip with no sittings", function()
	eq(Setting.plateOf("Nowhere", {}), nil, "plateOf")
	local p = {}
	Setting.equip(p, { Cup = "glass1" })
	eq(Setting.setOf(p).Cup, "glass1", "stored")
	Setting.equip(p, nil)
	eq(Setting.setOf(p), nil, "cleared")
	eq(Setting.flairOf(p), nil, "no set, no look")
end)

test("Setting.onFlair: the hook runs after every equip with the player and their CHOPSTICKS id; set again it replaces", function()
	local p, ran = {}, {}
	Setting.onFlair(function(player, flairId)
		table.insert(ran, { player, flairId })
	end)
	Setting.equip(p, nil)
	Setting.equip(p, nil)
	eq(#ran, 2, "once per equip")
	eq(ran[1][1], p, "the player")
	eq(ran[1][2], nil, "cleared: no look, so the house pair")
	local other = {}
	Setting.onFlair(function(player)
		table.insert(ran, { other })
	end)
	Setting.equip(p, nil)
	eq(#ran, 3, "the replaced hook did not run again")
	eq(ran[3][1], other, "the new one did")
	Setting.onFlair(nil)
	Setting.equip(p, nil)
	eq(#ran, 3, "no hook, no call")
end)

test("Setting.unassign without a game: ends the desk's hold at that table only; false when nothing was held", function()
	local p = {}
	eq(Setting.unassign("Nowhere", p), false, "nothing held")
	Setting.lead(p, "Booked")
	eq(Setting.assigned(p, "Booked"), true, "held by the desk")
	eq(Setting.unassign("Elsewhere", p), false, "another table")
	eq(Setting.assigned(p, "Booked"), true, "hold kept")
	eq(Setting.unassign("Booked", p), true, "released")
	eq(Setting.assigned(p, "Booked"), false, "hold gone")
	eq(Setting.unassign("Booked", p), false, "released once")
end)

test("Setting.forgetAt: the player's move offer to that table and its published Seats folder go; others stay", function()
	local p, q = {}, {}
	local seat = {}
	local offers = { [p] = { key = "Booked", seat = seat }, [q] = { key = "Booked", seat = seat } }
	local published = { [p] = "Booked", [q] = "Booked" }
	eq(Setting.forgetAt("Elsewhere", p, offers, published), false, "another table: no offer ended")
	eq(offers[p] ~= nil, true, "offer kept")
	eq(published[p], "Booked", "published kept")
	eq(Setting.forgetAt("Booked", p, offers, published), true, "offer ended")
	eq(offers[p], nil, "offer gone")
	eq(published[p], nil, "published gone")
	eq(offers[q] ~= nil, true, "another player's offer kept")
	eq(published[q], "Booked", "another player's published kept")
	eq(Setting.forgetAt("Booked", p, offers, published), false, "ended once")
	-- a place published at the table with no offer there: the folder goes, no offer ended
	published[p] = "Booked"
	offers[p] = { key = "Elsewhere", seat = seat }
	eq(Setting.forgetAt("Booked", p, offers, published), false, "offer elsewhere kept")
	eq(published[p], nil, "published gone without an offer")
	eq(offers[p].key, "Elsewhere", "offer elsewhere untouched")
end)

test("Setting.supports: the field and the border band under it count as the top; the edge and a raised face do not", function()
	-- a stand-in cfg: TopTolerance 0.03, TopStep 0.04 (the border band two 0.02 steps under the field), Level 0.9
	local c = { TopTolerance = 0.03, TopStep = 0.04, Level = 0.9 }
	eq(Setting.supports(10, 1, 10, c), true, "the field")
	eq(Setting.supports(9.96, 1, 10, c), true, "the border band, 0.04 under")
	eq(Setting.supports(9.935, 1, 10, c), true, "within the band's tolerance, 0.065 under")
	eq(Setting.supports(9.92, 1, 10, c), false, "0.08 under: the edge's step")
	eq(Setting.supports(10.025, 1, 10, c), true, "0.025 over")
	eq(Setting.supports(10.04, 1, 10, c), false, "0.04 over: a table number's plate")
	eq(Setting.supports(10, 0.5, 10, c), false, "a slope")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
