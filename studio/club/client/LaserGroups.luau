--!strict
-- The stadium's lasers in turns (brief 46 item 71): which of the rig's lasers fire together and which of a laser's rays
-- show. Pure Luau, numbers and strings only: no Roblox API, no Kit; values are passed in.
--   LaserGroups.COUNT
--     how many groups take turns: a third of the rig fires at a time
--   LaserGroups.assign(rows) -> { [id]: Entry }
--     every laser's group (1 to COUNT), its mirror partner and pair (the lower of the partners' two BindingKeys, the same
--     on both, which keys what they draw together), by BindingKey. rows are the plan's Production.Fixtures; a
--     row with no Aim isn't a laser and is left out. A partner stands across the bowl in the same class and at the same
--     height. A tower's rows pair with the tower half the towers on (sorted by Pylon), rows of a class at one height in
--     crossed order (the first with the last, by id); a ring's (Pylon RING) with the same class half way round, by id.
--     Partners share a group. Each tower pair's six mirror pairs and the rings' twelve are dealt out in turn, the
--     deal's start moved on one for each tower pair, so a group has eight tower pairs (two lasers on every tower) and
--     four ring pairs (two of each ring class, evenly round). A laser that finds no partner is left out
--   LaserGroups.lit(group, beat, stepBeats, burst) -> boolean
--     whether a group fires at this whole beat: one group for each stepBeats beats, in turn; every group on a burst. A nil
--     beat answers as beat 0. A caller that holds its current group through a nil beat passes the last beat it had
--   LaserGroups.with(mask, k) -> number
--     the lit-ray mask with ray k added (a bit per ray)
--   LaserGroups.keep(k, litMask) -> boolean
--     whether ray k stays lit: of the rays lit in litMask, up to MAX_KEPT (one beam a laser), nearest the fan's middle
--     first (KEEP_ORDER)
--   LaserGroups.level(k, q, valid, lit, burstLevel, litMask) -> number
--     ray k's level through the gate, q its own: with burstLevel (nil: no burst) every valid ray at that level, else its
--     own while its group is lit and keep holds it, else 0
--   LaserGroups.exempt(frame) -> boolean
--     a laser frame that selects its own lit lasers and beams: a tower shape, or limited; the gate leaves it alone
-- Allocation: only assign allocates. State: none. ModuleScript at ReplicatedStorage.DalbitClub.LaserGroups. Mirror of
-- studio/club/client/LaserGroups.luau. Test: studio/club/tests/show/laser_groups.luau.

local LaserGroups = {}

-- the groups taking turns and the rays kept per laser: their own definition, a third of the rig on one of five beams
local COUNT = 3
local MAX_KEPT = 1
-- the rays of a five-beam fan, nearest the middle first
local KEEP_ORDER = table.freeze({ 3, 2, 4, 1, 5 })
-- a ring row's Pylon, and the Aim of a row that isn't a laser
local RING = 0
local NO_AIM = ""
local KEY_JOIN = "|"

LaserGroups.COUNT = COUNT

export type Row = { BindingKey: string, Pylon: number, Aim: string?, Position: { z: number } }
export type Entry = { group: number, partner: string, pair: string }
export type Assignment = { [string]: Entry }
-- the fields of a laser frame the gate reads
export type Exempting = { shape: unknown?, limited: boolean? }

local function byId(a: Row, b: Row): boolean
	return a.BindingKey < b.BindingKey
end

local function pairUp(out: Assignment, a: Row, b: Row, group: number)
	local pair = if a.BindingKey < b.BindingKey then a.BindingKey else b.BindingKey
	out[a.BindingKey] = { group = group, partner = b.BindingKey, pair = pair }
	out[b.BindingKey] = { group = group, partner = a.BindingKey, pair = pair }
end

-- a tower's rows of a class at one height, in id order, by class and height
local function bucketKey(row: Row): string
	return (row.Aim :: string) .. KEY_JOIN .. tostring(row.Position.z)
end

local function bucketsOf(rows: { Row }): { [string]: { Row } }
	local buckets: { [string]: { Row } } = {}
	for _, row in rows do
		local key = bucketKey(row)
		local bucket = buckets[key]
		if bucket == nil then
			bucket = {}
			buckets[key] = bucket
		end
		table.insert(bucket, row)
	end
	return buckets
end

-- one tower pair's rows dealt into their mirror pairs and groups, the deal starting at start (0-based)
local function assignTowerPair(out: Assignment, mine: { Row }, theirs: { Row }, start: number)
	local myBuckets, theirBuckets = bucketsOf(mine), bucketsOf(theirs)
	local dealt = start
	for _, row in mine do
		local key = bucketKey(row)
		local bucket, across = myBuckets[key], theirBuckets[key]
		if across ~= nil and #across == #bucket then
			local partner = across[#bucket + 1 - (table.find(bucket, row) :: number)]
			pairUp(out, row, partner, dealt % COUNT + 1)
			dealt += 1
		end
	end
end

local function assignRings(out: Assignment, rings: { Row })
	local classes: { [string]: { Row } } = {}
	local names: { string } = {}
	for _, row in rings do
		local aim = row.Aim :: string
		local class = classes[aim]
		if class == nil then
			class = {}
			classes[aim] = class
			table.insert(names, aim)
		end
		table.insert(class, row)
	end
	table.sort(names)
	for _, aim in names do
		local class = classes[aim]
		local half = #class // 2
		for j = 1, half do
			pairUp(out, class[j], class[j + half], (j - 1) % COUNT + 1)
		end
	end
end

function LaserGroups.assign(rows: { Row }): Assignment
	local towers: { [number]: { Row } } = {}
	local numbers: { number } = {}
	local rings: { Row } = {}
	local lasers: { Row } = {}
	for _, row in rows do
		if row.Aim ~= nil and row.Aim ~= NO_AIM then
			table.insert(lasers, row)
		end
	end
	table.sort(lasers, byId)
	for _, row in lasers do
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
	local out: Assignment = {}
	local half = #numbers // 2
	for i = 1, half do
		assignTowerPair(out, towers[numbers[i]], towers[numbers[i + half]], i - 1)
	end
	assignRings(out, rings)
	return out
end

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

function LaserGroups.level(
	k: number,
	q: number,
	valid: boolean,
	lit: boolean,
	burstLevel: number?,
	litMask: number
): number
	if burstLevel ~= nil then
		return if valid then burstLevel else 0
	end
	return if lit and LaserGroups.keep(k, litMask) then q else 0
end

function LaserGroups.exempt(frame: Exempting): boolean
	return frame.shape ~= nil or frame.limited == true
end

return table.freeze(LaserGroups)
