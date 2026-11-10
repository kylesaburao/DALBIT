--!strict
-- Offline test of ECLIPSE's laser-engine units and mounts (studio/build/Build/ClubLaserLayout.luau, the layout
-- Build/ClubLasers builds; brief 55 items 5, 10, 11, 12 and 14) on the real Kit and Plan:
--   - every lens's centre is its plan point: the booth's and the walls' tuples, the stacks' Kit Lens over the club's
--     floor ahead of each stack's centre;
--   - the booth's bar runs between the speaker stacks' inner faces, its top level with their tops, each laser hung on a
--     hang bolt from its base to the bar;
--   - the north glass's pair hang on pendants whose ceiling cups meet the ceiling; every other wall laser stands on two
--     bracket arms from its wall's face, its back clear of the deeper acoustic panels;
--   - the booth's and the walls' units are the bar unit (brief 51 item 48; brief 59 item 2, the user's size): a base, a
--     stem and a housing LASER_UNIT_D x LASER_UNIT_L x LASER_UNIT_H with LASER_UNIT_LENSES lenses, the centre one the
--     Lens on the unit's axis, its row-mates LensRow pieces LASER_UNIT_PITCH apart at its height, the stem meeting the
--     base and the housing; the stacks' unit is Club.laser's seven pieces; every piece
--     has a size;
--   - the names Build gives agree with the client's binding: the emitter ids (RigRows.eclipseId) and the targets'
--     prefix (StadiumRigNames.TargetPrefix).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/build/tests/club_lasers.luau kit studio/npc/tests/kit.luau
-- It prints one line per check and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local BuildNames = require("../BuildNames")
local Layout = require("../Build/ClubLaserLayout")
local KitLoad = require("../../npc/tests/kitload")
local Plan = require("../Plan")
local RigRows = require("../../club/client/RigRows")
local StadiumRigNames = require("../../club/client/StadiumRigNames")

type Piece = Layout.Piece
type Point = Layout.Point

local Kit = KitLoad.load(kitSrc, stubsSrc, Plan)
local D = Kit.Detail
local SETS = Kit.LaserRigNames.Set
local RIG = Kit.ShowVenues.eclipse.Rig
local N = Layout.Names
-- studs: float tolerance
local EPS = 1e-9
-- the pieces of one yoke unit (Club.laser's seven)
local UNIT_PIECES = 7
-- a bar unit's pieces besides its lenses: the base, the stem and the housing
local BAR_BODY = 3
-- a tuple's fields: x, y, z, yaw; the wall set's face sixth
local X, Y, Z, YAW, FACE = 1, 2, 3, 4, 6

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

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

local function named(pieces: { Piece }, name: string): { Piece }
	local out: { Piece } = {}
	for _, p in pieces do
		if p.name == name then
			table.insert(out, p)
		end
	end
	return out
end

local function lensOf(pieces: { Piece }): Piece
	local lenses = named(pieces, N.Lens)
	assert(#lenses == 1, "club_lasers: a laser with no lens or two")
	return lenses[1]
end

local function at(p: Piece, q: Point): boolean
	return near(p.x, q.x) and near(p.y, q.y) and near(p.z, q.z)
end

local function sized(pieces: { Piece }): boolean
	for _, p in pieces do
		if not (p.sa > 0 and p.sb > 0 and p.sz > 0) then
			return false
		end
	end
	return true
end

local d = Layout.dimsOf(D)
local zFloor = Plan.Z_LOWER
local zStack = zFloor + Plan.DJ_PLINTH + Plan.SPEAKER_H

-- a bar unit's piece count, and whether its lens row, housing and stem are the header's
local BAR_COUNT = BAR_BODY + D.LASER_UNIT_LENSES

-- the gap between two stacked pieces' facing faces (0 when they meet)
local function gapBetween(a: Piece, b: Piece): number
	return math.abs(a.z - b.z) - (a.sz + b.sz) / 2
end

local function barRow(pieces: { Piece }, yaw: number): boolean
	local lens = lensOf(pieces)
	local row = named(pieces, N.LensRow)
	local housing, stem, base = named(pieces, N.Housing), named(pieces, N.Stem), named(pieces, N.Base)
	if #row ~= D.LASER_UNIT_LENSES - 1 or #housing ~= 1 or #stem ~= 1 or #base ~= 1 then
		return false
	end
	local h = housing[1]
	local t = math.rad(yaw)
	-- across the aim (plan left of yaw) from the housing's centre
	local function across(p: Piece): number
		return -(p.x - h.x) * math.sin(t) + (p.y - h.y) * math.cos(t)
	end
	local ok = near(across(lens), 0) and h.sa == D.LASER_UNIT_D and h.sb == D.LASER_UNIT_L and h.sz == D.LASER_UNIT_H
	local offsets: { number } = {}
	for _, p in row do
		ok = ok and near(p.z, lens.z) and p.sb == lens.sb and p.sa == lens.sa
		table.insert(offsets, across(p))
	end
	table.sort(offsets)
	-- the row-mates stand a pitch apart either side of the Lens, none on it
	for k, a in offsets do
		local slot = if k <= #offsets / 2 then k - 1 - #offsets / 2 else k - #offsets / 2
		ok = ok and near(a, slot * D.LASER_UNIT_PITCH)
	end
	return ok and near(gapBetween(h, stem[1]), 0) and near(gapBetween(stem[1], base[1]), 0)
end

-- the booth
do
	local rows = Plan.CLUB_LASERS_BOOTH
	local yaw = rows[1][YAW]
	local lenses: { Point } = {}
	for _, t in rows do
		table.insert(lenses, { x = t[X], y = t[Y], z = t[Z] })
	end
	local u = Layout.barUnit(d)
	local x = Layout.centreOf(u, lenses[1], yaw)
	local south, north = Plan.DJ_CLUB_SPEAKERS[1], Plan.DJ_CLUB_SPEAKERS[2]
	local bar, units = Layout.bar(d, u, lenses, yaw, { x, south[4] }, { x, north[2] }, zStack)
	check(#units == #rows, "booth: a unit per tuple")
	local placed, rowed = true, true
	for k, pieces in units do
		local bolts = named(pieces, N.HangBolt)
		rowed = rowed and barRow(pieces, yaw)
		placed = placed
			and at(lensOf(pieces), lenses[k])
			and #pieces == BAR_COUNT + 1
			and #bolts == 1
			and near(bolts[1].z + bolts[1].sz / 2, zStack - d.barH)
			and sized(pieces)
	end
	check(placed, "booth: each lens at its tuple, hung on a bolt up to the bar's underside")
	check(rowed, "booth: each unit a bar unit, its Lens the centre of a row a pitch apart, its stem on its base")
	check(
		near(bar.sa, north[2] - south[4]) and near(bar.y, (north[2] + south[4]) / 2) and near(bar.x, x),
		"booth: the bar runs between the stacks' inner faces through the units' centres"
	)
	check(near(bar.z + bar.sz / 2, zStack) and bar.sz == D.LASER_BAR_H, "booth: the bar's top is the stacks' tops")
end

-- the walls
do
	local pendants, brackets = 0, 0
	local placed, rowed = true, true
	local u = Layout.barUnit(d)
	for _, t in Plan.CLUB_LASERS_WALL do
		local lens = { x = t[X], y = t[Y], z = t[Z] }
		if t[FACE] == Plan.FACE_S then
			pendants += 1
			local pieces = Layout.pendant(d, u, lens, t[YAW], Plan.Z_LOWER_CEIL)
			local cup, cable = named(pieces, N.CeilingCup), named(pieces, N.Cable)
			rowed = rowed and barRow(pieces, t[YAW])
			placed = placed
				and at(lensOf(pieces), lens)
				and #pieces == BAR_COUNT + 3
				and #cup == 1
				and near(cup[1].z + cup[1].sz / 2, Plan.Z_LOWER_CEIL)
				and #cable == 1
				and near(cable[1].z + cable[1].sz / 2, cup[1].z - cup[1].sz / 2)
				and sized(pieces)
		else
			brackets += 1
			local pieces = Layout.bracket(d, u, lens, t[YAW], Plan.CLUB_LASER_STANDOFF)
			local arms = named(pieces, N.BracketArm)
			rowed = rowed and barRow(pieces, t[YAW])
			local yaw = math.rad(t[YAW])
			local ux, uy = math.cos(yaw), math.sin(yaw)
			-- each arm's back end: its centre back half its length along the yaw, on the wall's face line
			local onWall = #arms == 2
			for _, a in arms do
				local bx, by = a.x - ux * a.sa / 2, a.y - uy * a.sa / 2
				onWall = onWall and near((lens.x - bx) * ux + (lens.y - by) * uy, Plan.CLUB_LASER_STANDOFF)
			end
			local cx, cy = Layout.centreOf(u, lens, t[YAW])
			local back = (lens.x - cx) * ux + (lens.y - cy) * uy + u.back
			placed = placed
				and at(lensOf(pieces), lens)
				and #pieces == BAR_COUNT + 2
				and onWall
				and Plan.CLUB_LASER_STANDOFF - back > 2 * D.ACOUSTIC_D
				and sized(pieces)
		end
	end
	check(pendants == 2 and brackets == 4, "walls: the north glass's pair on pendants, the other four on brackets")
	check(
		placed,
		"walls: each lens at its tuple; cups at the ceiling, arms from the wall's face, backs clear of panels"
	)
	check(rowed, "walls: each unit a bar unit, its Lens the centre of a row a pitch apart, its stem on its base")
end

-- the stacks: Club.laser's place, the lens at the set's Kit Lens
do
	local floor = Plan.CLUB_LASER_FLOOR
	local lens = RIG.Sets[SETS.Stacks].Lens
	local placed = #Plan.CLUB_LASERS == RIG.Sets[SETS.Stacks].Count
	for _, q in Plan.CLUB_LASERS do
		local yaw = math.deg(math.atan2(floor[Y] - q[Y], floor[X] - q[X]))
		local pieces, at3 = Layout.onTop(d, q[X], q[Y], zStack, yaw)
		local ahead = math.sqrt((at3.x - q[X]) ^ 2 + (at3.y - q[Y]) ^ 2)
		placed = placed
			and #pieces == UNIT_PIECES
			and near(at3.z - zFloor, lens)
			and near(ahead, Layout.lensAhead(d))
			and at(lensOf(pieces), at3)
	end
	check(placed, "stacks: each unit on its stack's top, its lens at the set's Kit Lens over the floor")
end

-- the names agree with the client's binding
do
	local ids = true
	for _, set in { SETS.Booth, SETS.Walls, SETS.Stacks } do
		for k = 1, RIG.Sets[set].Count do
			ids = ids and set .. tostring(k) == RigRows.eclipseId(set, k)
		end
	end
	check(ids, "names: Build's laser models are the client's emitter ids (RigRows.eclipseId)")
	check(
		BuildNames.Rig.TargetPrefix == StadiumRigNames.TargetPrefix,
		"names: the targets' prefix is the client's (StadiumRigNames.TargetPrefix)"
	)
	check(N.Lens == BuildNames.Rig.Lens, "names: the lens is BuildNames.Rig.Lens")
end

-- a stand-off too short for the unit is refused
do
	local t = Plan.CLUB_LASERS_WALL[1]
	local u = Layout.barUnit(d)
	local ok = pcall(function()
		Layout.bracket(d, u, { x = t[X], y = t[Y], z = t[Z] }, t[YAW], u.ahead)
	end)
	check(not ok, "bracket: a stand-off inside the unit's length errors")
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
