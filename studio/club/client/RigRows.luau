--!strict
-- The laser rig's plan data as the contract's records (brief 51 item 62; RigTypes): the stadium's Fixtures rows and
-- Anchors, and ECLIPSE's emitter and anchor tuples. Pure Luau, no Roblox API, no Kit: the venue's Rig and
-- Kit.LaserRigNames are passed in. The stadium's mirror partners are LaserGroups' (its tower and ring pairing), not a
-- second rule; ECLIPSE's are the plan's (each tuple's partner place, render_plan.py's).
--   RigRows.stadium(production, rig, names, warn) -> { Emitter }
--     one Emitter per laser row of production.Fixtures (Family the plan's Names.Family.Laser), in the rows' order: set
--     the row's Set (nil: names.Set.Towers), cluster the row's Cluster (nil: its Zone), yaw and tilt the row's in
--     radians, beams and stage its set's, partner LaserGroups.assign's over every laser row. A row whose set the rig
--     lacks, or whose Aim isn't its set's Aim, is left out, warned with its BindingKey
--   RigRows.stadiumAnchors(anchors) -> Anchors
--     the plan's Production.Anchors as the engine's record, azimuths in radians
--   RigRows.eclipse(plan, rig, names, warn) -> { Emitter }
--     one Emitter per tuple of ECLIPSE's new sets (CLUB_LASERS_BOOTH, then CLUB_LASERS_WALL), in the plan's order: id
--     RigRows.eclipseId(set, place), cluster by the set's Cluster rule (Set: the set's name; Wall: the set's name and
--     the tuple's face), yaw in radians, tilt level (the plan's lenses are built level), aim, beams and stage the set's,
--     partner the id of the tuple's partner place. A set the plan lacks gives none, warned; a tuple not in its set's
--     layout, or whose set the rig lacks or can't cluster, is left out, warned with its id; a partner that isn't
--     mutual is dropped, warned. Today's stacks (CLUB_LASERS) aren't read: their lens height and yaw are the build's
--   RigRows.eclipseId(set, place) -> string
--     an ECLIPSE emitter's id: its set's name and its place in the set's list
--   RigRows.eclipseAnchors(plan, warn) -> Anchors?
--     ECLIPSE's CLUB_LASER_* tuples as the engine's record; nil, warned once, while the plan lacks any of them
-- warn is a ClubWarn (ClubWarn.new("RigRows", ...)), which names the module and says each reason once per detail.
-- Allocation: each call builds its records. State: none. ModuleScript at ReplicatedStorage.DalbitClub.RigRows. Mirror of
-- studio/club/client/RigRows.luau. Test: studio/club/tests/show/laser_rig.luau.
local LaserGroups = require("./LaserGroups")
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

-- the laser rows, each read with the new sets' fields, and the fields LaserGroups pairs them by
local function laserRows(production: RigTypes.StadiumProduction): ({ RigTypes.StadiumRow }, { LaserGroups.Row })
	local rows: { RigTypes.StadiumRow } = {}
	local keyed: { LaserGroups.Row } = {}
	for _, row in production.Fixtures do
		if row.Family == production.Names.Family.Laser then
			table.insert(rows, row :: RigTypes.StadiumRow)
			local at: LaserGroups.Row =
				{ BindingKey = row.BindingKey, Pylon = row.Pylon, Aim = row.Aim, Position = { z = row.Position.z } }
			table.insert(keyed, at)
		end
	end
	return rows, keyed
end

function RigRows.stadium(
	production: RigTypes.StadiumProduction,
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	warn: Warn
): { Emitter }
	local rows, keyed = laserRows(production)
	local assignment = LaserGroups.assign(keyed)
	local out: { Emitter } = {}
	for _, row in rows do
		local setName = if row.Set ~= nil then row.Set else names.Set.Towers
		local set = rig.Sets[setName]
		if set == nil then
			warn("a laser row names a set the venue's Rig lacks; it is left out", row.BindingKey)
		elseif set.Aim ~= nil and set.Aim ~= row.Aim then
			warn("a laser row's Aim isn't its set's; it is left out", row.BindingKey)
		else
			local entry = assignment[row.BindingKey]
			table.insert(out, {
				id = row.BindingKey,
				set = setName,
				cluster = if row.Cluster ~= nil then row.Cluster else row.Zone,
				position = point(row.Position),
				yaw = math.rad(row.Yaw),
				tilt = math.rad(row.Tilt),
				aim = row.Aim,
				beams = set.Beams,
				partner = if entry ~= nil then entry.partner else nil,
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
