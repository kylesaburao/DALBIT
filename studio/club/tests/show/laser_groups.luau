--!strict
-- Offline tests for the stadium's laser turns (studio/club/client/LaserGroups.luau), on the real plan's rows and the real
-- room's projector sides: every laser in one group, partners in one group and pair key, in one class, at one height and radius, on
-- opposite sides; 24 lit at every beat and 2 on every tower; every laser on a burst; a nil beat answers one group; keep
-- gives min(lit, 1) nearest the middle; the gate's level; the exempt frames. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_groups.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserGroups = require("../../client/LaserGroups")
local SeoulRoom = require("../../client/SeoulRoom")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local P = SeoulPlan.Production
local STEP = Kit.ShowVenues.hanmadang.Beams.LaserStepBeats
local LASERS, TOWERS, TOWER_LIT, RING_PAIRS = 72, 8, 2, 12
local PER_GROUP = LASERS // LaserGroups.COUNT
local KEPT = 1

local rows: { [string]: any } = {}
local list: { any } = {}
for _, row: any in P.Fixtures do
	if row.Family == P.Names.Family.Laser then
		rows[row.BindingKey] = row
		table.insert(list, row)
	end
end
local sides: { [string]: number } = {}
for _, p in SeoulRoom.build(SeoulPlan, Kit, print).lasers.projectors do
	sides[p.id] = p.side
end
local assigned = LaserGroups.assign(P.Fixtures :: any)

-- every laser once, and no head row
do
	local count, known = 0, true
	for id, e in assigned do
		count += 1
		known = known and rows[id] ~= nil and e.group >= 1 and e.group <= LaserGroups.COUNT
	end
	check(count == LASERS and #list == LASERS and known, `every laser has one group, no other row has ({count})`)
end

-- partners
do
	local centre = P.Spots.Floor.Centre
	local function radius(r: any): number
		local dx, dy = r.Position.x - centre.x, r.Position.y - centre.y
		return math.sqrt(dx * dx + dy * dy)
	end
	local mutual, oneGroup, class, height, round, opposite = true, true, true, true, true, true
	for id, e in assigned do
		local other = assigned[e.partner]
		local a, b = rows[id], rows[e.partner]
		mutual = mutual and other ~= nil and other.partner == id and e.partner ~= id
		oneGroup = oneGroup and other.group == e.group
		class = class and a.Aim == b.Aim
		height = height and a.Position.z == b.Position.z
		round = round and math.abs(radius(a) - radius(b)) < 0.01
		opposite = opposite and sides[id] == -sides[e.partner]
	end
	local keyed = true
	for id, e in assigned do
		keyed = keyed and e.pair == (if id < e.partner then id else e.partner)
	end
	check(keyed, "partners share a pair key, the lower of their ids")
	local carried = true
	for _, p in SeoulRoom.build(SeoulPlan, Kit, print).lasers.projectors do
		carried = carried and p.pair == assigned[p.id].pair
	end
	check(carried, "the room's projectors carry their pair key")
	check(mutual, "partners name each other")
	check(oneGroup, "partners share a group")
	check(class and height, "partners share a class and a height")
	check(round, "partners stand at one radius")
	check(opposite, "partners stand on opposite sides of the room")
	check(
		assigned.Laser029.partner == "Laser046" and assigned.Laser030.partner == "Laser045",
		"Wall crosses the columns"
	)
	check(
		assigned.Laser031.partner == "Laser048" and assigned.Laser032.partner == "Laser047",
		"Speaker crosses the columns"
	)
	check(
		assigned.Laser001.partner == "Laser009" and assigned.Laser002.partner == "Laser010",
		"Out meets the tower across"
	)
	check(
		assigned.Laser017.partner == "Laser023" and assigned.Laser061.partner == "Laser067",
		"a ring meets its far side"
	)
end

-- the turns
do
	local exact, towers, rings = true, true, true
	for beat = 0, 11 do
		local total, ringLit = 0, 0
		local perTower: { [number]: number } = {}
		for id, e in assigned do
			if LaserGroups.lit(e.group, beat, STEP, false) then
				total += 1
				local pylon = rows[id].Pylon
				if pylon == 0 then
					ringLit += 1
				else
					perTower[pylon] = (perTower[pylon] or 0) + 1
				end
			end
		end
		exact = exact and total == PER_GROUP
		rings = rings and ringLit == 2 * RING_PAIRS // LaserGroups.COUNT
		for t = 1, TOWERS do
			towers = towers and perTower[t] == TOWER_LIT
		end
	end
	check(exact, `{PER_GROUP} lit at every beat`)
	check(towers, `{TOWER_LIT} lasers on every tower at every beat`)
	check(rings, "the rings' share at every beat")
	local all = 0
	for _, e in assigned do
		all += if LaserGroups.lit(e.group, 7, STEP, true) then 1 else 0
	end
	check(all == LASERS, "every laser on a burst")
	local held = 0
	for g = 1, LaserGroups.COUNT do
		held += if LaserGroups.lit(g, nil, STEP, false) then 1 else 0
	end
	check(held == 1 and LaserGroups.lit(1, nil, STEP, false), "a nil beat answers one group")
	check(
		LaserGroups.lit(1, 0, 2, false) and LaserGroups.lit(1, 1.9, 2, false) and LaserGroups.lit(2, 2, 2, false),
		"stepBeats paces the turns"
	)
end

-- a group's classes vary
do
	local classes: { [string]: boolean } = {}
	for id, e in assigned do
		if e.group == 1 then
			classes[rows[id].Aim] = true
		end
	end
	local n = 0
	for _ in classes do
		n += 1
	end
	check(n == 4, "a group holds every class")
end

-- keep
do
	local right, middle = true, true
	for mask = 0, 31 do
		local lit, kept = 0, 0
		for k = 1, 5 do
			lit += if bit32.btest(mask, bit32.lshift(1, k - 1)) then 1 else 0
			local on = LaserGroups.keep(k, mask)
			kept += if on then 1 else 0
			right = right and (not on or bit32.btest(mask, bit32.lshift(1, k - 1)))
		end
		right = right and kept == math.min(lit, KEPT)
	end
	local whole = 0
	for k = 1, 5 do
		whole = LaserGroups.with(whole, k)
	end
	middle = LaserGroups.keep(3, whole)
	for _, k in { 1, 2, 4, 5 } do
		middle = middle and not LaserGroups.keep(k, whole)
	end
	-- with the middle dark the next in order holds the one beam
	local outer = LaserGroups.with(LaserGroups.with(0, 2), 4)
	check(
		LaserGroups.keep(2, outer) and not LaserGroups.keep(4, outer),
		"with the middle dark, keep takes ray 2 over 4"
	)
	check(right, "keep gives min(lit, 1) of the lit rays, for every mask")
	check(middle, "keep takes the middle one of five")
	check(LaserGroups.with(0, 1) == 1 and LaserGroups.with(1, 3) == 5, "with sets a ray's bit")
end

-- the gate's level
do
	local mask = LaserGroups.with(LaserGroups.with(0, 1), 3)
	check(LaserGroups.level(3, 0.5, true, true, nil, mask) == 0.5, "a kept ray in a lit group holds its own level")
	check(LaserGroups.level(3, 0.5, true, false, nil, mask) == 0, "a ray in a resting group is dark")
	check(LaserGroups.level(2, 0, true, true, nil, mask) == 0, "a ray the row left dark stays dark")
	check(LaserGroups.level(2, 0, true, true, 0.8, mask) == 0.8, "a burst lights a ray the row left dark")
	check(LaserGroups.level(2, 0, false, true, 0.8, mask) == 0, "a burst respects valid")
end

-- exempt
check(LaserGroups.exempt({ shape = {} }), "a tower shape is exempt")
check(LaserGroups.exempt({ limited = true }), "a limited frame is exempt")
check(not LaserGroups.exempt({}) and not LaserGroups.exempt({ limited = false }), "any other frame isn't")

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
