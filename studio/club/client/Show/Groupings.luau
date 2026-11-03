--!strict
-- The show core's groupings (brief 41 item 15): a scene's grouping of the manifest's Aim fixtures (a fixture with
-- limits and the Aim capability), each Aim fixture given a GroupSlot (SceneTypes), and the lit subset a scene's active
-- share picks. Deterministic: every order is by fixture id (ties in a geometric order go to the smaller id), so the
-- same manifest always groups the same way, and the grouping comes from the whole manifest, never a streamed subset.
--
-- form(fixtures, grouping, zone, groups, mirror) -> Grouped. With n Aim fixtures, rank r in a grouping's order:
--   - all: one group, u = (r - 0.5) / n in id order, so a slot-reading pattern still spreads the heads (IGNITION's
--     fan); all and distributed form the same slots and differ only in the grouping they name;
--   - distributed: one group, u = (r - 0.5) / n in id order;
--   - mirror_pairs: Mirror.mirrorPairs across mirror (same Fixture.zoneId pairs only), as Hammer.groups does: group 1
--     the left fixtures and the solos, in id order with u = (r - 0.5) / their count, group 2 the right fixtures with
--     their partner's u; partner is the other's manifest index. No plane, an invalid plane or no pair formed falls
--     back to distributed;
--   - neighbor_groups: the order round the zone centre (the angle atan2(dz, dx) on the floor plane), cut into groups
--     equal-count contiguous groups (group = floor((r - 1) groups / n) + 1), u = (r - 0.5) / n. Fewer than two
--     fixtures a group (n < 2 groups) falls back to distributed;
--   - spatial_banks: the order along the zone's long horizontal axis (x when halfExtents.x >= halfExtents.z, else z),
--     cut into equal-count banks as neighbor_groups; u = (r - 0.5) / n. n < groups falls back to distributed;
--   - radial_sectors: groups equal sectors of angle round the zone centre from +x, a fixture's sector its angle's,
--     u its angle in turns, [0, 1). An empty sector falls back to neighbor_groups (and on to distributed).
--   A fallback names the grouping formed and reason Downgraded (I12): a scene is never dropped for its grouping. No
--   Aim fixture (A01) forms the asked grouping with no slots to give. A fixture without Aim holds UNGROUPED.
-- lit(fixtures, grouped, share, variationKey) -> { boolean }: per manifest fixture, whether it is lit at active share
--   share in (0, 1]: k = ceil(share n) of the n Aim fixtures (LIT_TOLERANCE absorbs float error in share n). The k are
--   dealt round the groups in turn from a keyed first group, one each a round, never more than a group holds; inside a
--   group of m taking q, the members (by u, then index) at floor(offset + (j - 0.5) m / q) mod m for j = 1..q, offset
--   keyed per group, so the lit heads spread inside the group too. Keys: KeyedRandom over (variationKey, the group),
--   so the subset is fixed per cue. A fixture without Aim is always lit.
-- side(slot) -> PairGroup: Patterns.pairedPulse's group for a slot, A for an odd group, B for an even one (mirror
--   pairs: the left and solo fixtures A, the right B, as HAMMER's).
-- aims(fixture) -> boolean: whether the fixture aims.
-- validGroups(groups) -> boolean: whether a SceneSpec.groups is a finite integer >= 1.
-- Compile time only: it allocates freely. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames, SceneTypes,
-- KeyedRandom, Mirror, Patterns and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Groupings. Mirror of
-- studio/club/client/Show/Groupings.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local KeyedRandom = require("./KeyedRandom")
local Mirror = require("./Mirror")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Grouping = ShowTypes.Grouping
type MirrorPlane = ShowTypes.MirrorPlane
type Reason = ShowTypes.Reason
type GroupSlot = SceneTypes.GroupSlot
type Grouped = SceneTypes.Grouped
type PairGroup = Patterns.PairGroup

-- an Aim fixture in a grouping's order: its manifest index, id and order key
type Member = { index: number, id: string, key: number }

local GROUPING = ShowNames.Grouping
local REASON = ShowNames.Reason
local TAU = 2 * math.pi
-- a slot's centre: rank r of n sits at (r - CENTRE) / n
local CENTRE = 0.5
-- the fewest fixtures a neighbour group holds
local NEIGHBOR_MIN = 2
-- mirror_pairs' two groups: the left and solo fixtures, then the right
local LEFT_GROUP = 1
local RIGHT_GROUP = 2
-- the float error absorbed when share * n is a whole number
local LIT_TOLERANCE = 1e-9
-- pairs of groups: an odd group pulses as A
local PARITY = 2

local Groupings = {}

Groupings.UNGROUPED = table.freeze({ group = 1, groupCount = 1, u = CENTRE }) :: GroupSlot

function Groupings.aims(f: Fixture): boolean
	return f.limits ~= nil and table.find(f.capabilities, ShowNames.Capability.Aim) ~= nil
end

local function byKey(a: Member, b: Member): boolean
	return a.key < b.key or (a.key == b.key and a.id < b.id)
end

local function members(fixtures: { Fixture }, key: (Fixture) -> number): { Member }
	local out: { Member } = {}
	for i, f in fixtures do
		if Groupings.aims(f) then
			table.insert(out, { index = i, id = f.id, key = key(f) })
		end
	end
	table.sort(out, byKey)
	return out
end

local function noKey(_f: Fixture): number
	return 0
end

-- the fixture's angle round the zone centre on the floor plane, in turns [0, 1)
local function turnsOf(zone: Zone): (Fixture) -> number
	return function(f: Fixture): number
		local a = math.atan2(f.position.z - zone.center.z, f.position.x - zone.center.x)
		return (a % TAU) / TAU
	end
end

local function blank(fixtures: { Fixture }): { GroupSlot }
	return table.create(#fixtures, Groupings.UNGROUPED)
end

local function result(asked: Grouping, formed: Grouping, slots: { GroupSlot }): Grouped
	local reason: Reason? = if asked ~= formed then REASON.Downgraded else nil
	return table.freeze({ asked = asked, grouping = formed, reason = reason, slots = table.freeze(slots) })
end

-- one group, u by rank in the members' order
local function single(fixtures: { Fixture }, ordered: { Member }): { GroupSlot }
	local slots = blank(fixtures)
	for r, m in ordered do
		slots[m.index] = table.freeze({ group = 1, groupCount = 1, u = (r - CENTRE) / #ordered })
	end
	return slots
end

-- equal-count contiguous groups over the members' order
local function chunked(fixtures: { Fixture }, ordered: { Member }, groups: number): { GroupSlot }
	local slots = blank(fixtures)
	local n = #ordered
	for r, m in ordered do
		local group = math.floor((r - 1) * groups / n) + 1
		slots[m.index] = table.freeze({ group = group, groupCount = groups, u = (r - CENTRE) / n })
	end
	return slots
end

local function mirrored(fixtures: { Fixture }, mirror: MirrorPlane): { GroupSlot }?
	local sites: { Mirror.Site } = {}
	local indexOf: { [string]: number } = {}
	for i, f in fixtures do
		if Groupings.aims(f) then
			table.insert(sites, { id = f.id, position = f.position, compatibility = f.zoneId })
			indexOf[f.id] = i
		end
	end
	local paired =
		Mirror.mirrorPairs(sites, mirror.point, mirror.normal, mirror.centerTolerance, mirror.maximumMismatch)
	if not paired.ok or #paired.value.pairs == 0 then
		return nil
	end
	local lefts: { string } = table.clone(paired.value.solo)
	local partnerOf: { [string]: string } = {}
	for _, pair in paired.value.pairs do
		table.insert(lefts, pair.left)
		partnerOf[pair.left] = pair.right
	end
	table.sort(lefts)
	local slots = blank(fixtures)
	for r, id in lefts do
		local u = (r - CENTRE) / #lefts
		local right = partnerOf[id]
		local rightIndex = if right ~= nil then indexOf[right] else nil
		slots[indexOf[id]] = table.freeze({ group = LEFT_GROUP, groupCount = RIGHT_GROUP, u = u, partner = rightIndex })
		if right ~= nil and rightIndex ~= nil then
			slots[rightIndex] =
				table.freeze({ group = RIGHT_GROUP, groupCount = RIGHT_GROUP, u = u, partner = indexOf[id] })
		end
	end
	return slots
end

local function sectors(fixtures: { Fixture }, ordered: { Member }, groups: number): { GroupSlot }?
	local slots = blank(fixtures)
	local filled: { boolean } = table.create(groups, false)
	for _, m in ordered do
		local group = math.min(math.floor(m.key * groups), groups - 1) + 1
		filled[group] = true
		slots[m.index] = table.freeze({ group = group, groupCount = groups, u = m.key })
	end
	if table.find(filled, false) ~= nil then
		return nil
	end
	return slots
end

-- the long horizontal axis' coordinate
local function alongOf(zone: Zone): (Fixture) -> number
	local onX = zone.halfExtents.x >= zone.halfExtents.z
	return function(f: Fixture): number
		return if onX then f.position.x else f.position.z
	end
end

local function neighbors(fixtures: { Fixture }, zone: Zone, groups: number): { GroupSlot }?
	local ordered = members(fixtures, turnsOf(zone))
	if #ordered < NEIGHBOR_MIN * groups then
		return nil
	end
	return chunked(fixtures, ordered, groups)
end

-- the asked grouping's slots, or nil when the rig can't form it
local function formed(
	fixtures: { Fixture },
	grouping: Grouping,
	zone: Zone,
	groups: number,
	mirror: MirrorPlane?
): { GroupSlot }?
	if grouping == GROUPING.All or grouping == GROUPING.Distributed then
		return single(fixtures, members(fixtures, noKey))
	elseif grouping == GROUPING.MirrorPairs then
		return if mirror ~= nil then mirrored(fixtures, mirror) else nil
	elseif grouping == GROUPING.NeighborGroups then
		return neighbors(fixtures, zone, groups)
	elseif grouping == GROUPING.SpatialBanks then
		local ordered = members(fixtures, alongOf(zone))
		return if #ordered >= groups then chunked(fixtures, ordered, groups) else nil
	end
	return sectors(fixtures, members(fixtures, turnsOf(zone)), groups)
end

-- the grouping each one falls back to
local FALLBACK: { [Grouping]: Grouping } = table.freeze({
	[GROUPING.MirrorPairs] = GROUPING.Distributed,
	[GROUPING.NeighborGroups] = GROUPING.Distributed,
	[GROUPING.SpatialBanks] = GROUPING.Distributed,
	[GROUPING.RadialSectors] = GROUPING.NeighborGroups,
})

function Groupings.form(
	fixtures: { Fixture },
	grouping: Grouping,
	zone: Zone,
	groups: number,
	mirror: MirrorPlane?
): Grouped
	if #members(fixtures, noKey) == 0 then
		return result(grouping, grouping, blank(fixtures))
	end
	local current: Grouping? = grouping
	while current ~= nil do
		local slots = formed(fixtures, current, zone, groups, mirror)
		if slots ~= nil then
			return result(grouping, current, slots)
		end
		current = FALLBACK[current]
	end
	-- distributed always forms, so the chain above always returns
	return result(grouping, GROUPING.Distributed, single(fixtures, members(fixtures, noKey)))
end

-- how many of each group's members are lit: k dealt round the groups from first, one a round
local function quotas(sizes: { number }, k: number, first: number): { number }
	local count = #sizes
	local q: { number } = table.create(count, 0)
	local left = k
	while left > 0 do
		for step = 0, count - 1 do
			local g = (first - 1 + step) % count + 1
			if left > 0 and q[g] < sizes[g] then
				q[g] += 1
				left -= 1
			end
		end
	end
	return q
end

local function groupKey(variationKey: string, group: number): number
	return KeyedRandom.unit({ variationKey, KeyedRandom.fromInt(group) })
end

function Groupings.lit(fixtures: { Fixture }, grouped: Grouped, share: number, variationKey: string): { boolean }
	local lit: { boolean } = table.create(#fixtures, true)
	local byGroup: { { Member } } = {}
	local n = 0
	for i, f in fixtures do
		if Groupings.aims(f) then
			local slot = grouped.slots[i]
			for g = #byGroup + 1, slot.groupCount do
				byGroup[g] = {}
			end
			table.insert(byGroup[slot.group], { index = i, id = f.id, key = slot.u })
			lit[i] = false
			n += 1
		end
	end
	if n == 0 then
		return lit
	end
	local k = math.min(n, math.ceil(share * n - LIT_TOLERANCE))
	local sizes: { number } = {}
	for g, group in byGroup do
		table.sort(group, function(a: Member, b: Member): boolean
			return a.key < b.key or (a.key == b.key and a.index < b.index)
		end)
		sizes[g] = #group
	end
	local first = math.floor(groupKey(variationKey, 0) * #byGroup) + 1
	local q = quotas(sizes, k, first)
	for g, group in byGroup do
		local m, take = #group, q[g]
		local offset = groupKey(variationKey, g) * m
		for j = 1, take do
			lit[group[math.floor(offset + (j - CENTRE) * m / take) % m + 1].index] = true
		end
	end
	return lit
end

function Groupings.side(slot: GroupSlot): PairGroup
	return if slot.group % PARITY == 1 then Patterns.PairGroup.A else Patterns.PairGroup.B
end

function Groupings.validGroups(groups: number): boolean
	return Vec.finite(groups) and groups >= 1 and groups == math.floor(groups)
end

return table.freeze(Groupings)
