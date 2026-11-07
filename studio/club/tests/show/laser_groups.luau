--!strict
-- Offline tests for the room lasers' turns and chase helpers (studio/club/client/LaserGroups.luau) and the stadium lasers'
-- mirror partners (RigRows.partners under Kit's Rig.Mirror rule), on the real plan's rows: every laser one partner,
-- partners mutual, in one class, at one height and radius, on opposite halves of the bowl (the first half turn of
-- azimuth and the second), the plan's crossed pairs; a rule other than Round gives none, warned; keep gives min(lit, 1)
-- nearest the middle; with sets a ray's bit; chaseRings keeps a lone coordinate and ranks pairs by folded azimuth.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_groups.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserGroups = require("../../client/LaserGroups")
local RigRows = require("../../client/RigRows")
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
local LASERS = 72
local KEPT = 1
-- the share of a turn that splits the bowl into its two mirrored halves
local HALF_TURN = 0.5

local rows: { [string]: any } = {}
local list: { any } = {}
local keyed: { RigRows.PairRow } = {}
for _, row: any in P.Fixtures do
	if row.Family == P.Names.Family.Laser then
		rows[row.BindingKey] = row
		table.insert(list, row)
		table.insert(
			keyed,
			{ BindingKey = row.BindingKey, Pylon = row.Pylon, Aim = row.Aim, Position = { z = row.Position.z } }
		)
	end
end
-- a row's half of the bowl by its azimuth: -1 the first half turn, +1 the second
local function sideOf(row: any): number
	return if (row.Azimuth % 360) / 360 < HALF_TURN then -1 else 1
end
local warnings: { string } = {}
local function warn(reason: string, _detail: string?)
	table.insert(warnings, reason)
end
local names = Kit.LaserRigNames
local assigned = RigRows.partners(keyed, Kit.ShowVenues.hanmadang.Rig.Mirror.Rule, names, warn)

-- partners
do
	local centre = P.Spots.Floor.Centre
	local function radius(r: any): number
		local dx, dy = r.Position.x - centre.x, r.Position.y - centre.y
		return math.sqrt(dx * dx + dy * dy)
	end
	local count, mutual, class, height, round, opposite = 0, true, true, true, true, true
	for id, partner in assigned do
		count += 1
		local a, b = rows[id], rows[partner]
		mutual = mutual and b ~= nil and assigned[partner] == id and partner ~= id
		class = class and a.Aim == b.Aim
		height = height and a.Position.z == b.Position.z
		round = round and math.abs(radius(a) - radius(b)) < 0.01
		opposite = opposite and sideOf(a) == -sideOf(b)
	end
	check(count == LASERS and #list == LASERS, `every laser has a partner, no other row has ({count})`)
	check(mutual, "partners name each other")
	check(class and height, "partners share a class and a height")
	check(round, "partners stand at one radius")
	check(opposite, "partners stand on opposite sides of the room")
	check(assigned.Laser029 == "Laser046" and assigned.Laser030 == "Laser045", "Wall crosses the columns")
	check(assigned.Laser031 == "Laser048" and assigned.Laser032 == "Laser047", "Speaker crosses the columns")
	check(assigned.Laser001 == "Laser009" and assigned.Laser002 == "Laser010", "Out meets the tower across")
	check(assigned.Laser017 == "Laser023" and assigned.Laser061 == "Laser067", "a ring meets its far side")
end

check(
	next(RigRows.partners(keyed, names.Mirror.Across, names, warn)) == nil and #warnings == 1,
	"a mirror rule other than Round gives the stadium's rows no partners, warned"
)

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

do
	local plain = LaserGroups.chaseRings({ { coordinate = 0.3 }, { coordinate = 0.8 } })
	check(plain[1] == 0.3 and plain[2] == 0.8, "a projector with no pair keeps its coordinate")
	local folded = LaserGroups.chaseRings({
		{ coordinate = 0.1, pair = "A" },
		{ coordinate = 0.3, pair = "B" },
		{ coordinate = 0.6, pair = "A" },
		{ coordinate = 0.8, pair = "B" },
	})
	check(folded[1] == folded[3] and folded[2] == folded[4] and folded[1] < folded[2], "pairs rank by folded azimuth")
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
