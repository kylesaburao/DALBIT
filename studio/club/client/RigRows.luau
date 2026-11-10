--!strict
-- The laser rig's plan data as the contract's records (brief 51 item 62; RigTypes): the stadium's Fixtures rows and
-- Anchors, and ECLIPSE's emitter and anchor tuples. Pure Luau, no Roblox API, no Kit: the venue's Rig and
-- Kit.LaserRigNames are passed in. ECLIPSE's mirror partners are the plan's (each tuple's partner place,
-- render_plan.py's).
--   RigRows.stadium(production, rig, names, warn) -> { Emitter }
--     one Emitter per laser row of production.Fixtures (Family the plan's Names.Family.Laser), in the rows' order: set
--     the row's Set (nil: names.Set.Towers), cluster the row's Cluster (nil: its Zone), yaw and tilt the row's in
--     radians, beams and stage its set's, partner RigRows.partners' over every laser row. A row whose set the rig
--     lacks, or whose Aim isn't its set's Aim, is left out, warned with its BindingKey
--   RigRows.partners(rows, rule, names, warn) -> { [BindingKey]: BindingKey }
--     each laser row's mirror partner under the venue's Rig.Mirror.Rule (item 6). Round (names.Mirror.Round): partners
--     stand half a turn apart about the floor's centre in the same class at the same height. A tower's rows (Pylon over
--     0) pair with the tower half the towers on (towers sorted by Pylon), rows of a class at one height in crossed order
--     (the first with the last, by BindingKey); a ring's rows (Pylon 0) with the same class half way round, by
--     BindingKey. A row that finds no partner has none. Any other rule gives no partners, warned: the stadium's rows
--     are laid out for Round
--   RigRows.stadiumAnchors(anchors) -> Anchors
--     the plan's Production.Anchors as the engine's record, azimuths in radians
--   RigRows.eclipse(plan, rig, names, warn) -> { Emitter }
--     one Emitter per tuple of ECLIPSE's sets (CLUB_LASERS_BOOTH, then CLUB_LASERS_WALL, then the stacks' CLUB_LASERS:
--     brief 55 item 12), in the plan's order: id RigRows.eclipseId(set, place), cluster by the set's Cluster rule (Set:
--     the set's name; Wall: the set's name and the tuple's face), tilt level (every lens is built level), aim, beams and
--     stage the set's. A booth or wall tuple's yaw is its own in radians and its partner the id of its partner place. A
--     stack's lens stands at its set's Lens over the club's floor (the tuples' datum), facing the floor's centre
--     (CLUB_LASER_FLOOR, as the build turns it), its partner the stack nearest its mirror image across the line through
--     the stage point and the floor's centre (the venue's Across rule, render_plan.py's laser_partners). A set the plan
--     lacks gives none, warned; a tuple not in its set's layout, or whose set the rig lacks or can't cluster, is left
--     out, warned with its id; a partner that isn't mutual is dropped, warned; the stacks with no stage or floor anchor,
--     or a stacks set with no Lens, are left out, warned
--   RigRows.eclipseId(set, place) -> string
--     an ECLIPSE emitter's id: its set's name and its place in the set's list
--   RigRows.eclipseAnchors(plan, warn) -> Anchors?
--     ECLIPSE's CLUB_LASER_* tuples as the engine's record; nil, warned once, while the plan lacks any of them
-- warn is a ClubWarn (ClubWarn.new("RigRows", ...)), which names the module and says each reason once per detail.
-- Allocation: each call builds its records. State: none. ModuleScript at ReplicatedStorage.DalbitClub.RigRows. Mirror of
-- studio/club/client/RigRows.luau. Test: studio/club/tests/show/laser_rig.luau.
local RigTypes = require("./RigTypes")

type Emitter = RigTypes.Emitter
type Anchors = RigTypes.Anchors
type Gap = RigTypes.Gap
type Point = RigTypes.Point
export type Warn = (reason: string, detail: string?) -> ()

local TUPLE, HALO = RigTypes.TUPLE, RigTypes.HALO

local RigRows = {}

local function point(p: Point): Point
	return { x = p.x, y = p.y, z = p.z }
end

-- the fields a row is paired by
export type PairRow = { BindingKey: string, Pylon: number, Aim: string, Position: { z: number } }

-- a ring row's Pylon
local RING = 0
local KEY_JOIN = "|"

-- the laser rows, each read with the new sets' fields
local function laserRows(production: RigTypes.StadiumProduction): { RigTypes.StadiumRow }
	local rows: { RigTypes.StadiumRow } = {}
	for _, row in production.Fixtures do
		if row.Family == production.Names.Family.Laser then
			table.insert(rows, row :: RigTypes.StadiumRow)
		end
	end
	return rows
end

local function byId(a: PairRow, b: PairRow): boolean
	return a.BindingKey < b.BindingKey
end

local function pairUp(out: { [string]: string }, a: PairRow, b: PairRow)
	out[a.BindingKey] = b.BindingKey
	out[b.BindingKey] = a.BindingKey
end

-- rows by class and height, each list in BindingKey order
local function bucketsOf(rows: { PairRow }): { [string]: { PairRow } }
	local buckets: { [string]: { PairRow } } = {}
	for _, row in rows do
		local key = row.Aim .. KEY_JOIN .. tostring(row.Position.z)
		local bucket = buckets[key]
		if bucket == nil then
			bucket = {}
			buckets[key] = bucket
		end
		table.insert(bucket, row)
	end
	return buckets
end

-- one tower's rows paired with the opposite tower's, a class at one height in crossed order
local function pairTowers(out: { [string]: string }, mine: { PairRow }, theirs: { PairRow })
	local myBuckets, theirBuckets = bucketsOf(mine), bucketsOf(theirs)
	for key, bucket in myBuckets do
		local across = theirBuckets[key]
		if across ~= nil and #across == #bucket then
			for k, row in bucket do
				pairUp(out, row, across[#bucket + 1 - k])
			end
		end
	end
end

-- the ring rows, each class paired half way round
local function pairRings(out: { [string]: string }, rings: { PairRow })
	local classes: { [string]: { PairRow } } = {}
	for _, row in rings do
		local class = classes[row.Aim]
		if class == nil then
			class = {}
			classes[row.Aim] = class
		end
		table.insert(class, row)
	end
	for _, class in classes do
		local half = #class // 2
		for j = 1, half do
			pairUp(out, class[j], class[j + half])
		end
	end
end

function RigRows.partners(rows: { PairRow }, rule: string, names: RigTypes.KitNames, warn: Warn): { [string]: string }
	local out: { [string]: string } = {}
	if rule ~= names.Mirror.Round then
		warn("the venue's mirror rule isn't Round; the stadium's lasers have no partners", rule)
		return out
	end
	local sorted = table.clone(rows)
	table.sort(sorted, byId)
	local towers: { [number]: { PairRow } } = {}
	local numbers: { number } = {}
	local rings: { PairRow } = {}
	for _, row in sorted do
		if row.Pylon == RING then
			table.insert(rings, row)
		else
			local tower = towers[row.Pylon]
			if tower == nil then
				tower = {}
				towers[row.Pylon] = tower
				table.insert(numbers, row.Pylon)
			end
			table.insert(tower, row)
		end
	end
	table.sort(numbers)
	local half = #numbers // 2
	for i = 1, half do
		pairTowers(out, towers[numbers[i]], towers[numbers[i + half]])
	end
	pairRings(out, rings)
	return out
end

function RigRows.stadium(
	production: RigTypes.StadiumProduction,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	warn: Warn
): { Emitter }
	local rows = laserRows(production)
	local keyed: { PairRow } = {}
	for _, row in rows do
		table.insert(
			keyed,
			{ BindingKey = row.BindingKey, Pylon = row.Pylon, Aim = row.Aim, Position = { z = row.Position.z } }
		)
	end
	local partner = RigRows.partners(keyed, rig.Mirror.Rule, names, warn)
	local out: { Emitter } = {}
	for _, row in rows do
		local setName = if row.Set ~= nil then row.Set else names.Set.Towers
		local set = rig.Sets[setName]
		if set == nil then
			warn("a laser row names a set the venue's Rig lacks; it is left out", row.BindingKey)
		elseif set.Aim ~= nil and set.Aim ~= row.Aim then
			warn("a laser row's Aim isn't its set's; it is left out", row.BindingKey)
		else
			table.insert(out, {
				id = row.BindingKey,
				set = setName,
				cluster = if row.Cluster ~= nil then row.Cluster else row.Zone,
				position = point(row.Position),
				yaw = math.rad(row.Yaw),
				tilt = math.rad(row.Tilt),
				aim = row.Aim,
				beams = set.Beams,
				partner = partner[row.BindingKey],
				stage = set.Stage,
			})
		end
	end
	return out
end

function RigRows.stadiumAnchors(anchors: RigTypes.StadiumAnchors): Anchors
	local gaps: { Gap } = {}
	for _, g in anchors.RingGaps do
		table.insert(gaps, {
			innerR = g.InnerR,
			outerR = g.OuterR,
			from = math.rad(g.From),
			to = math.rad(g.To),
			zBuilt = g.Z.Built,
			zLowest = g.Z.Lowest,
		})
	end
	local halo, stands = anchors.Halo, anchors.Stands
	return {
		stage = point(anchors.Stage),
		floorCentre = point(anchors.FloorCentre),
		halo = { centre = { x = halo.Centre.x, y = halo.Centre.y }, rx = halo.Radius, ry = halo.Radius, z = halo.Z },
		ceiling = anchors.Ceiling.Z,
		ringGaps = gaps,
		stands = { innerR = stands.InnerR, outerR = stands.OuterR, zMin = stands.ZMin, zMax = stands.ZMax },
	}
end

local function tuplePoint(t: { number }): Point
	return { x = t[TUPLE.X], y = t[TUPLE.Y], z = t[TUPLE.Z] }
end

function RigRows.eclipseId(set: string, place: number): string
	return set .. tostring(place)
end

-- a tuple's cluster key by its set's Cluster rule; nil for a rule ECLIPSE's tuples can't key
local function eclipseCluster(set: string, rule: string, row: { number }, names: RigTypes.KitNames): string?
	if rule == names.Cluster.Set then
		return set
	elseif rule == names.Cluster.Wall and row[TUPLE.Face] ~= nil then
		return set .. tostring(row[TUPLE.Face])
	end
	return nil
end

-- the id of a tuple's mirror partner: its partner place's, when that tuple names this one back
local function eclipsePartner(set: string, rows: { { number } }, place: number, warn: Warn): string?
	local p = rows[place][TUPLE.Partner]
	local back = if rows[p] ~= nil then rows[p][TUPLE.Partner] else nil
	if back ~= place then
		warn("an ECLIPSE laser's mirror partner isn't mutual; it mirrors nothing", RigRows.eclipseId(set, place))
		return nil
	end
	return RigRows.eclipseId(set, p)
end

-- one set's tuples (each `width` places long) as emitters, appended to out
local function eclipseSet(
	setName: string,
	rows: { { number } },
	width: number,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	warn: Warn,
	out: { Emitter }
)
	local set = rig.Sets[setName]
	for place, row in rows do
		local id = RigRows.eclipseId(setName, place)
		local cluster = if set ~= nil then eclipseCluster(setName, set.Cluster, row, names) else nil
		if set == nil or set.Aim == nil or cluster == nil then
			warn("an ECLIPSE laser's set is missing from the Rig, has no aim or can't cluster it; it is left out", id)
		elseif #row ~= width then
			warn("an ECLIPSE laser tuple isn't its set's layout; it is left out", id)
		else
			table.insert(out, {
				id = id,
				set = setName,
				cluster = cluster,
				position = tuplePoint(row),
				yaw = math.rad(row[TUPLE.Yaw]),
				tilt = 0,
				aim = set.Aim,
				beams = set.Beams,
				partner = eclipsePartner(setName, rows, place, warn),
				stage = set.Stage,
			})
		end
	end
end

-- (x, y) reflected across the line through a and b
local function across(a: { number }, b: { number }, x: number, y: number): (number, number)
	local ux, uy = b[TUPLE.X] - a[TUPLE.X], b[TUPLE.Y] - a[TUPLE.Y]
	local len = math.sqrt(ux * ux + uy * uy)
	ux, uy = ux / len, uy / len
	local t = (x - a[TUPLE.X]) * ux + (y - a[TUPLE.Y]) * uy
	local fx, fy = a[TUPLE.X] + t * ux, a[TUPLE.Y] + t * uy
	return 2 * fx - x, 2 * fy - y
end

-- each stack's place's mirror partner: the stack nearest its mirror image (render_plan.py's laser_partners)
local function stackPartners(rows: { { number } }, stage: { number }, floor: { number }): { number }
	local out: { number } = {}
	for place, q in rows do
		local mx, my = across(stage, floor, q[TUPLE.X], q[TUPLE.Y])
		local best, bestD = place, math.huge
		for k, r in rows do
			local d = (r[TUPLE.X] - mx) ^ 2 + (r[TUPLE.Y] - my) ^ 2
			if d < bestD then
				best, bestD = k, d
			end
		end
		out[place] = best
	end
	return out
end

-- the stacks (CLUB_LASERS: x and y only) as emitters, appended to out
local function eclipseStacks(
	plan: RigTypes.EclipsePlan,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	warn: Warn,
	out: { Emitter }
)
	local setName = names.Set.Stacks
	local set = rig.Sets[setName]
	local stage, floor = plan.CLUB_LASER_STAGE, plan.CLUB_LASER_FLOOR
	local lens = if set ~= nil then set.Lens else nil
	local cluster = if set ~= nil then eclipseCluster(setName, set.Cluster, {}, names) else nil
	if set == nil or set.Aim == nil or lens == nil or cluster == nil or stage == nil or floor == nil then
		warn("ECLIPSE's stacks have no set with an aim, Lens and cluster, or no stage and floor anchors; left out")
		return
	end
	local rows = plan.CLUB_LASERS
	local partners = stackPartners(rows, stage, floor)
	for place, q in rows do
		local x, y = q[TUPLE.X], q[TUPLE.Y]
		local p = partners[place]
		local mutual = partners[p] == place and p ~= place
		if not mutual then
			warn(
				"an ECLIPSE laser's mirror partner isn't mutual; it mirrors nothing",
				RigRows.eclipseId(setName, place)
			)
		end
		table.insert(out, {
			id = RigRows.eclipseId(setName, place),
			set = setName,
			cluster = cluster,
			position = { x = x, y = y, z = lens },
			yaw = math.atan2(floor[TUPLE.Y] - y, floor[TUPLE.X] - x),
			tilt = 0,
			aim = set.Aim,
			beams = set.Beams,
			partner = if mutual then RigRows.eclipseId(setName, p) else nil,
			stage = set.Stage,
		})
	end
end

function RigRows.eclipse(
	plan: RigTypes.EclipsePlan,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	warn: Warn
): { Emitter }
	local out: { Emitter } = {}
	local lists = {
		{ set = names.Set.Booth, rows = plan.CLUB_LASERS_BOOTH, width = TUPLE.Partner },
		{ set = names.Set.Walls, rows = plan.CLUB_LASERS_WALL, width = TUPLE.Face },
	}
	for _, list in lists do
		local rows = list.rows
		if rows == nil then
			warn("ECLIPSE's plan has no tuples for a laser set yet; it has no emitters", list.set)
		else
			eclipseSet(list.set, rows, list.width, rig, names, warn, out)
		end
	end
	eclipseStacks(plan, rig, names, warn, out)
	return out
end

function RigRows.eclipseAnchors(plan: RigTypes.EclipsePlan, warn: Warn): Anchors?
	local stage, floor, halo, ceiling =
		plan.CLUB_LASER_STAGE, plan.CLUB_LASER_FLOOR, plan.CLUB_LASER_HALO, plan.CLUB_LASER_CEILING
	if stage == nil or floor == nil or halo == nil or ceiling == nil then
		warn("ECLIPSE's plan has no laser anchors yet; the venue has none")
		return nil
	end
	return {
		stage = tuplePoint(stage),
		floorCentre = tuplePoint(floor),
		halo = {
			centre = { x = halo[HALO.X], y = halo[HALO.Y] },
			rx = halo[HALO.RX],
			ry = halo[HALO.RY],
			z = halo[HALO.Z],
		},
		ceiling = ceiling,
	}
end

return table.freeze(RigRows)
