--!strict
-- Offline tests for the stadium's laser turns (studio/club/client/LaserGroups.luau), on the real plan's rows and the real
-- room's projector sides: every laser in one group, partners in one group and pair key, in one class, at one height and
-- radius, on opposite sides; 24 lit at every beat and 2 on every tower; every laser on a burst; a nil beat answers one group; keep
-- gives min(lit, 1) nearest the middle; the gate's level; the exempt frames; rapid_fire on the real rig, every group, over
-- variations: no lit laser without its lit partner, at most a group lit, no dark chase step, the alternate family's turns
-- even halves of every group. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_groups.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserGroups = require("../../client/LaserGroups")
local LaserLooks = require("../../client/Show/LaserLooks")
local Lasers = require("../../client/Show/Lasers")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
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

-- the chase's places: partners alike, each group's pairs even over the sectors in folded azimuth order, none empty
do
	local venue = SeoulRoom.build(SeoulPlan, Kit, print).lasers
	local sectors = assert(venue.params.patterns, "patterns").chaseSectors
	local made = Lasers.new(venue.projectors)
	assert(made.ok, "rig")
	local rings = made.value.chaseRings
	local at: { [string]: number } = {}
	for j, p in made.value.projectors do
		at[p.id] = rings[j]
	end
	local alike, filled = true, true
	for id, e in assigned do
		alike = alike and at[id] == at[e.partner]
	end
	for g = 1, LaserGroups.COUNT do
		for sector = 0, sectors - 1 do
			local found = false
			for id, e in assigned do
				found = found or (e.group == g and math.floor(at[id] * sectors) == sector)
			end
			filled = filled and found
		end
	end
	check(alike, "partners take one place in the chase")
	check(filled, "every group has a pair in every sector")
	local plain = LaserGroups.chaseRings({ { coordinate = 0.3 }, { coordinate = 0.8 } })
	check(plain[1] == 0.3 and plain[2] == 0.8, "a projector with no pair keeps its coordinate")
	local unitRing = true
	for _, ring in rings do
		unitRing = unitRing and ring >= 0 and ring < 1
	end
	check(unitRing, "every place in the chase is on the ring")
	local folded = LaserGroups.chaseRings({
		{ coordinate = 0.1, pair = "A" },
		{ coordinate = 0.3, pair = "B" },
		{ coordinate = 0.6, pair = "A" },
		{ coordinate = 0.8, pair = "B" },
	})
	check(folded[1] == folded[3] and folded[2] == folded[4] and folded[1] < folded[2], "pairs rank by folded azimuth")
end

-- rapid_fire on the real rig: every group, over variations
do
	local VARIATIONS, HOLDS, BEAT_SECONDS, ON_STEP = 20, 4, 0.5, 0.01
	local room = SeoulRoom.build(SeoulPlan, Kit, print)
	local venue = room.lasers
	local patterns = assert(venue.params.patterns, "patterns")
	local made = Lasers.new(venue.projectors)
	assert(made.ok, "rig")
	local rig = made.value
	local frames = Lasers.frames(rig)
	local partnerOf: { number } = {}
	do
		local index: { [string]: number } = {}
		for j, p in rig.projectors do
			index[p.id] = j
		end
		for j, p in rig.projectors do
			partnerOf[j] = index[assigned[p.id].partner]
		end
	end
	local function litMask(frame: RoomTypes.LaserFrame): number
		local mask = 0
		for k, ray in frame.rays do
			if ray.intensity > 0 then
				mask = LaserGroups.with(mask, k)
			end
		end
		return mask
	end
	local lonely, most, darkChase = {} :: { [string]: number }, 0, 0
	-- the alternate family's turns (LaserLooks.Group, by step), and the lasers each lights, by group
	local turnCount = 0
	for _ in LaserLooks.Group do
		turnCount += 1
	end
	local alternateTurns: { { [number]: { [string]: boolean } } } = {}
	for g = 1, LaserGroups.COUNT do
		alternateTurns[g] = {}
		for t = 0, turnCount - 1 do
			alternateTurns[g][t] = {}
		end
	end
	local function noteAlternate()
		local turn = rig.state.step % turnCount
		for j, frame in frames do
			if litMask(frame) ~= 0 then
				local p = rig.projectors[j]
				alternateTurns[assert(p.group, "grouped")][turn][p.id] = true
			end
		end
	end
	local played = {} :: { [string]: boolean }
	local start = 32
	for _, step in { patterns.fastStep, patterns.slowStep } do
		local groupBeats = patterns.groupBars * room.beatsPerBar
		local length = HOLDS * groupBeats
		local row: RoomTypes.LaserRow = {
			look = RoomNames.LaserLook.RapidFire,
			relationship = patterns.fireRelationship,
			periodBeats = patterns.firePeriod,
			activeShare = 1,
			span = {
				anchorBeat = start,
				startBeat = start,
				endBeat = start + length,
				stepBeats = step,
				sequenceBeats = patterns.sequenceStep,
				groupBeats = groupBeats,
				firstShape = 0,
				firstGroup = 0,
				restShare = 0,
			},
		}
		for variation = 0, VARIATIONS - 1 do
			for n = 0, length / step - 1 do
				local beat = start + n * step + ON_STEP
				local ctx: RoomTypes.RoomContext = {
					songTime = beat * BEAT_SECONDS,
					beat = beat,
					beatSeconds = BEAT_SECONDS,
					cueStartBeat = start,
					cueEndBeat = start + length,
					variation = variation,
					accent = RoomNames.Accent.AccentA,
					allAccent = false,
					energy = 1,
					reduceMotion = false,
					flashMaxRate = math.huge,
				}
				assert(Lasers.evaluate(rig, row, ctx, venue.params, nil), "evaluates")
				local family = rig.state.fireGroup
				played[family] = true
				if family == RoomNames.FireGroup.Alternate then
					noteAlternate()
				end
				local lit = 0
				for j, frame in frames do
					local mine = litMask(frame)
					if mine ~= 0 then
						lit += 1
						if mine ~= litMask(frames[partnerOf[j]]) then
							lonely[family] = (lonely[family] or 0) + 1
						end
					end
				end
				most = math.max(most, lit)
				if family == RoomNames.FireGroup.Chase and lit == 0 then
					darkChase += 1
				end
			end
		end
	end
	for _, family in patterns.fireGroups do
		check(played[family] == true, `{family} plays`)
		check(
			lonely[family] == nil,
			`{family}: every lit laser's partner lit on the same ray ({lonely[family] or 0} not)`
		)
	end
	check(most == PER_GROUP, `at most {PER_GROUP} lasers lit ({most})`)
	check(darkChase == 0, `no chase step is dark ({darkChase})`)
	-- in every group the alternate family's turns light equal shares of the group, apart, together the whole group: an
	-- uneven split (16 and 8 when the ring's mirror pairs fall unevenly in its sectors) fails
	local alternate = RoomNames.FireGroup.Alternate
	local even = true
	for g, turns in alternateTurns do
		local counts: { number } = {}
		local union: { [string]: boolean } = {}
		local total = 0
		for t = 0, turnCount - 1 do
			local n = 0
			for id in turns[t] do
				n += 1
				if union[id] == nil then
					union[id] = true
					total += 1
				end
			end
			counts[t + 1] = n
			even = even and n * turnCount == PER_GROUP
		end
		even = even and total == PER_GROUP
		print(`  group {g}: {alternate} turns light {table.concat(counts, " and ")} of {total}`)
	end
	check(
		even,
		`{alternate}: every group's turns light {PER_GROUP // turnCount} lasers each, apart, {PER_GROUP} together`
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
