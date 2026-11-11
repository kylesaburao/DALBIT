--!strict
-- Offline tests for the stadium lasers' mirror partners (RigRows.partners under Kit's Rig.Mirror rule), on the real
-- plan's rows: every laser one partner, partners mutual, in one class, at one height, at one place (a pylon's lasers at
-- one distance from their pylon's centre, the plan's Pylons columns, since the compounds stand where the plan puts
-- them; a ring's at one radius of the bowl), on opposite halves of the bowl (the first half turn of azimuth and the
-- second), the plan's crossed pairs; a rule other than Round gives none, warned.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_groups.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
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
	-- each pylon's centre on plan: the mean of its columns
	local pylonCentres: { [number]: { x: number, y: number } } = {}
	for _, pylon: any in P.Pylons do
		local x, y = 0, 0
		for _, column in pylon.Columns do
			x += column.x
			y += column.y
		end
		pylonCentres[pylon.Index] = { x = x / #pylon.Columns, y = y / #pylon.Columns }
	end
	-- a row's distance from its pylon's centre, or a ring's from the floor's centre
	local function radius(r: any): number
		local found = pylonCentres[r.Pylon]
		local centre = if found ~= nil then found else P.Spots.Floor.Centre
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
	check(count == #list and #list > 0, `every laser has a partner, no other row has ({count} of {#list})`)
	check(mutual, "partners name each other")
	check(class and height, "partners share a class and a height")
	check(round, "partners stand at one place on their pylons or rings")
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

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
