--!strict
-- The room lasers' turns and chase (brief 46 item 71), as Show/Lasers and LaserLooks play rapid_fire: which group fires on
-- a beat, which of a laser's rays show, and each projector's place in the chase. Pure Luau, numbers and strings only: no
-- Roblox API, no Kit; values are passed in. The stadium's lasers are the laser engine's (brief 51); a laser's mirror
-- partner is RigRows.partners'.
--   LaserGroups.COUNT
--     how many groups take turns: a third of the rig fires at a time
--   LaserGroups.lit(group, beat, stepBeats, burst) -> boolean
--     whether a group fires at this whole beat: one group for each stepBeats beats, in turn; every group on a burst. A nil
--     beat answers as beat 0. A caller that holds its current group through a nil beat passes the last beat it had
--   LaserGroups.with(mask, k) -> number
--     the lit-ray mask with ray k added (a bit per ray)
--   LaserGroups.keep(k, litMask) -> boolean
--     whether ray k stays lit: of the rays lit in litMask, up to MAX_KEPT (one beam a laser), nearest the fan's middle
--     first (KEEP_ORDER)
--   LaserGroups.chaseRings(projectors) -> { number }
--     each projector's position in rapid_fire's chase, in [0, 1), by its index in projectors: its coordinate with no pair;
--     with one, its pair's, the same on both partners: the pair's first projector's coordinate folded so the far half of
--     the ring lies on the near half, as a pair's even rank among its group's pairs in that order. The towers' azimuths
--     clump, so even ranks and not the folded position itself leave no sector of a group empty
-- Allocation: only chaseRings allocates. State: none. ModuleScript at ReplicatedStorage.DalbitClub.LaserGroups. Mirror of
-- studio/club/client/LaserGroups.luau. Test: studio/club/tests/show/laser_groups.luau.

local LaserGroups = {}

-- the groups taking turns and the rays kept per laser: their own definition, a third of the rig on one of five beams
local COUNT = 3
local MAX_KEPT = 1
-- the rays of a five-beam fan, nearest the middle first
local KEEP_ORDER = table.freeze({ 3, 2, 4, 1, 5 })
-- the chase's bucket for pairs with no group
local NO_GROUP = 0
-- a pair's partners stand about half a turn apart, so twice a ring position lays the far half on the near half
local FOLD = 2
-- a rank's position sits in the middle of its even share of the ring
local RANK_MIDDLE = 0.5

LaserGroups.COUNT = COUNT

-- the fields of a projector chaseRings reads
export type ChaseMember = { coordinate: number, group: number?, pair: string? }

function LaserGroups.lit(group: number, beat: number?, stepBeats: number, burst: boolean): boolean
	if burst then
		return true
	end
	local at = if beat ~= nil then beat else 0
	return math.floor(at / stepBeats) % COUNT + 1 == group
end

function LaserGroups.with(mask: number, k: number): number
	return bit32.bor(mask, bit32.lshift(1, k - 1))
end

function LaserGroups.keep(k: number, litMask: number): boolean
	local kept = 0
	for _, ray in KEEP_ORDER do
		if bit32.btest(litMask, bit32.lshift(1, ray - 1)) then
			if ray == k then
				return true
			end
			kept += 1
			if kept == MAX_KEPT then
				return false
			end
		end
	end
	return false
end

type ChasePair = { key: string, folded: number }

local function byFolded(a: ChasePair, b: ChasePair): boolean
	if a.folded ~= b.folded then
		return a.folded < b.folded
	end
	return a.key < b.key
end

function LaserGroups.chaseRings(projectors: { ChaseMember }): { number }
	local rings: { number } = table.create(#projectors, 0)
	local byGroup: { [number]: { ChasePair } } = {}
	local known: { [string]: boolean } = {}
	for j, p in projectors do
		rings[j] = p.coordinate
		local key = p.pair
		if key ~= nil and known[key] == nil then
			known[key] = true
			local group = if p.group ~= nil then p.group else NO_GROUP
			local members = byGroup[group]
			if members == nil then
				members = {}
				byGroup[group] = members
			end
			table.insert(members, { key = key, folded = (FOLD * p.coordinate) % 1 })
		end
	end
	local ranked: { [string]: number } = {}
	for _, members in byGroup do
		table.sort(members, byFolded)
		for rank, member in members do
			ranked[member.key] = (rank - RANK_MIDDLE) / #members
		end
	end
	for j, p in projectors do
		local key = p.pair
		if key ~= nil then
			rings[j] = ranked[key]
		end
	end
	return rings
end

return table.freeze(LaserGroups)
