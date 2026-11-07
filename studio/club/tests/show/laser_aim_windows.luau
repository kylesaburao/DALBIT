--!strict
-- The laser aim windows' derivation (brief 51 items 69, 78, 84, 89 and 93): each aim class's window in Kit's ShowVenues
-- Rig.Aims comes from the rules, not from a picked angle. It prints each class's derived Low (and, once item 93's facing
-- rule settles the targets each laser gets, its High and Pan) beside Kit's, and asserts one thing: Kit's window equals
-- the derivation, within float epsilon. The failure it catches: a Kit window that drifted from its rule (an edited
-- number), so the windows keep one source.
--
-- Low, by item 69's clearance (Rig.Clearance.OverFloor over the crowd's floor) on the class's set (Rig.Sets):
--   - a set whose lenses stand at or over LensMin (studs over the floor): its lowest lens stands LensMin - OverFloor
--     over the clearance plane. At the plane (no height over it) the lowest tilt whose whole ray stays at or over the
--     plane over the crowd is level: any dip from the plane toward the floor it faces runs under it;
--   - pending, printed and not asserted: a lens set over the plane (its lowest dip depends on the far edge of the crowd
--     inside its facing half-space, item 93), a stage set (item 84's deck lens and item 78's DJs' heads, not yet in the
--     plan's data), today's stadium Towers (each lens's lowest is LaserScan.lowest's, from the plan at run time, until
--     item 93's facing spans), and a set with one fixed Lens (ECLIPSE's stacks: Kit derives its own window).
-- High and Pan: pending on item 93 (each laser draws the part of a shape it faces), printed as Kit's.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_aim_windows.luau kit studio/npc/tests/kit.luau
-- It prints one INFO line per class, one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local RigTypes = require("../../client/RigTypes")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

-- degrees: a derived angle and Kit's agree when they differ by float rounding only
local EPS = 1e-9

type Derived = { low: number?, why: string }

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

-- a set's Low by item 69's clearance (the header), or nil with the reason it is pending
local function lowOf(set: RigTypes.KitSet, overFloor: number): Derived
	if set.Stage then
		return { low = nil, why = "pending: a stage set (item 84's deck lens, item 78's DJs' heads)" }
	end
	if set.Lens ~= nil then
		return { low = nil, why = "Kit's own window (one fixed lens height)" }
	end
	local lensMin = set.LensMin
	if lensMin == nil then
		return { low = nil, why = "pending: each lens's lowest from the plan at run time (item 93)" }
	end
	local over = lensMin - overFloor
	if over < 0 then
		return { low = nil, why = `its LensMin stands {-over} studs under the clearance plane` }
	end
	if over > 0 then
		return { low = nil, why = "pending: a lens over the plane dips by its facing half-space (item 93)" }
	end
	return { low = 0, why = "its lowest lens stands at the clearance plane: level" }
end

local function fmt(v: number?): string
	return if v ~= nil then string.format("%.6g", v) else "-"
end

local names: RigTypes.KitNames = Kit.LaserRigNames
local venueIds: { string } = {}
for id in Kit.ShowVenues do
	table.insert(venueIds, id)
end
table.sort(venueIds)
for _, id in venueIds do
	local rig: RigTypes.KitRig? = Kit.ShowVenues[id].Rig
	if rig ~= nil then
		local setNames: { string } = {}
		for name in rig.Sets do
			table.insert(setNames, name)
		end
		table.sort(setNames)
		for _, name in setNames do
			local set = rig.Sets[name]
			-- today's Towers carry no Aim: each row carries its own class (Out, Down, Wall, Speaker), all pending
			local classes: { string } = if set.Aim ~= nil
				then { set.Aim }
				else { names.Aim.Out, names.Aim.Down, names.Aim.Wall, names.Aim.Speaker }
			for _, class in classes do
				local window = rig.Aims[class]
				local d = lowOf(set, rig.Clearance.OverFloor)
				local low = if window ~= nil then window.Low else nil
				local high = if window ~= nil then window.High else nil
				local pan = if window ~= nil then window.Pan else nil
				print(
					`INFO {id} {name} {class}: Low derived {fmt(d.low)} Kit {fmt(low)}, High Kit {fmt(high)}, `
						.. `Pan Kit {fmt(pan)} ({d.why})`
				)
				local derived = d.low
				if derived ~= nil then
					check(
						low ~= nil and math.abs(low - derived) <= EPS,
						`{id} {class}: Kit's Low is the clearance rule's ({fmt(derived)})`
					)
				end
			end
		end
	end
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`laser_aim_windows: {failed} check(s) failed`)
end
