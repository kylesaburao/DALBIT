--!strict
-- A client-played NPC animation's published records (brief 61 item 242): what a body's server writes into a slot
-- attribute (NpcAnimNames.SlotAttr) and each client reads back, packed in one string so a client never reads half a
-- record. Pure (no Roblox API), so servers, clients and the offline tests share it.
--   NpcAnimRecord.encode(record) -> (string?, string?) -- the record packed; nil and the reason when a field is out
--                                               -- of its range (the caller warns: this module calls no Roblox API)
--   NpcAnimRecord.decode(text) -> Record?       -- the record; nil for malformed text, the wrong field count or another
--                                               -- format version
--   NpcAnimRecord.encodePath(path) -> (string?, string?) -- a Path slot's record packed; nil and the reason when
--                                               -- out of range
--   NpcAnimRecord.decodePath(text) -> PathRecord? -- as decode, for a Path slot
--   NpcAnimRecord.Version, NpcAnimRecord.Sep    -- the format version every packed record starts with, the field
--                                               -- separator
-- A Record: id (the animation's asset id, a positive integer: all a client needs to load the track), clock (an
-- NpcAnimNames.Clock name: the clock start is on), start (seconds on that clock the track's position 0 plays at),
-- rate (playback speed, 0 or more), looped; and optionally name (the animation's name: a dance's DanceBeats/DanceTempo
-- name, which the client's beat lock steers by, and the logs), lag (seconds the body starts after start: a crowd
-- moment's or pair's ripple), beats (a moment's or pair's length in beats), weight (0 or more), priority (an
-- NpcAnimNames.Priority name), fade (seconds, 0 or more) and seq (a whole number 0 or more, bumped so the same id
-- replays as a new one-shot), track (the song a Music record's start is in: its Kit.Sound.Assets key, as the venue's
-- player publishes it; a client holds the record until its own clock reaches that track, so a record stamped on a new
-- song is not placed on the old one a listener still hears).
-- A PathRecord (an anchored body's walk): clock, start, duration (seconds, 0 or more), from and to (Pose: feet x, y, z
-- in studs and yaw in radians about the vertical, the body upright). The client builds the CFrame.
-- Packed: fields joined by Sep, numbers by tostring (Luau's shortest form that reads back to the same number, so a
-- stamp near 1.8e9 round-trips exactly), booleans as 1 and 0, an absent optional field empty:
--   record: Version, id, clock, start, rate, looped, name, lag, beats, weight, priority, fade, seq, track
--   path:   Version, clock, start, duration, from x, y, z, yaw, to x, y, z, yaw
-- e.g. "2,102599872092043,music,312.5,1.25,1,Shuffle,0.12,8,,Action,0.2,3,Neon" and
-- "2,server,1763112345.678901,2.5,10,2,30,0,14,2,30,1.5707963267948966".
-- ModuleScript at ServerScriptService.DalbitNpcs.NpcAnimRecord and, through the symlink
-- studio/npc/client/NpcAnimRecord.luau, at ReplicatedStorage.DalbitNpcs.NpcAnimRecord (one source). Tested by
-- studio/npc/tests/npcanim.luau.
local NpcAnimNames = require("./NpcAnimNames")

local NpcAnimRecord = {}

export type Clock = string -- an NpcAnimNames.Clock name
export type Slot = string -- an NpcAnimNames.Slot name

export type Record = {
	id: number,
	clock: Clock,
	start: number,
	rate: number,
	looped: boolean,
	name: string?,
	lag: number?,
	beats: number?,
	weight: number?,
	priority: string?,
	fade: number?,
	seq: number?,
	track: string?,
}

export type Pose = { x: number, y: number, z: number, yaw: number }

export type PathRecord = {
	clock: Clock,
	start: number,
	duration: number,
	from: Pose,
	to: Pose,
}

local MODULE = "NpcAnimRecord"
local VERSION = "2"
local SEP = ","
local TRUE, FALSE = "1", "0"
local EMPTY = ""
local RECORD_FIELDS = 14
local PATH_FIELDS = 12
-- a packed number: digits with an optional fraction and exponent (tonumber alone also reads nan, inf, hex and spaces)
local PLAIN = "^%-?%d+%.?%d*$"
local EXPONENT = "^%-?%d+%.?%d*[eE][%-%+]?%d+$"

NpcAnimRecord.Version = VERSION
NpcAnimRecord.Sep = SEP

local CLOCKS: { [string]: boolean } =
	table.freeze({ [NpcAnimNames.Clock.Music] = true, [NpcAnimNames.Clock.Server] = true })
local PRIORITIES: { [string]: boolean } = {}
for _, name in NpcAnimNames.Priority do
	PRIORITIES[name] = true
end
table.freeze(PRIORITIES)

-- ---------------------------------------------------------------- ranges
local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local function atLeast0(x: number?): boolean
	return x == nil or (finite(x) and x >= 0)
end

local function whole(x: number): boolean
	return finite(x) and x == math.floor(x)
end

-- a text field: not empty (that reads back as absent) and free of the separator
local function plainText(text: string): boolean
	return text ~= EMPTY and string.find(text, SEP, 1, true) == nil
end

local function validRecord(r: Record): boolean
	local seq = r.seq
	local lag = r.lag
	local beats = r.beats
	local name = r.name
	local track = r.track
	local priority = r.priority
	return whole(r.id)
		and r.id > 0
		and CLOCKS[r.clock] == true
		and finite(r.start)
		and atLeast0(r.rate)
		and (name == nil or plainText(name))
		and (track == nil or plainText(track))
		and (lag == nil or finite(lag))
		and (beats == nil or (finite(beats) and beats > 0))
		and atLeast0(r.weight)
		and (priority == nil or PRIORITIES[priority] == true)
		and atLeast0(r.fade)
		and (seq == nil or (whole(seq) and seq >= 0))
end

local function validPose(p: Pose): boolean
	return finite(p.x) and finite(p.y) and finite(p.z) and finite(p.yaw)
end

local function validPath(p: PathRecord): boolean
	return CLOCKS[p.clock] == true
		and finite(p.start)
		and atLeast0(p.duration)
		and validPose(p.from)
		and validPose(p.to)
end

-- ---------------------------------------------------------------- fields
local function num(field: string): number?
	if string.match(field, PLAIN) == nil and string.match(field, EXPONENT) == nil then
		return nil
	end
	return tonumber(field)
end

-- an optional number field: (true, nil) when empty, (true, n) when a number, false when malformed
local function optNum(field: string): (boolean, number?)
	if field == EMPTY then
		return true, nil
	end
	local n = num(field)
	return n ~= nil, n
end

local function bool(field: string): boolean?
	if field == TRUE then
		return true
	elseif field == FALSE then
		return false
	end
	return nil
end

local function optText(field: string): string?
	return if field == EMPTY then nil else field
end

local function numText(x: number?): string
	return if x ~= nil then tostring(x) else EMPTY
end

-- ---------------------------------------------------------------- records
function NpcAnimRecord.encode(r: Record): (string?, string?)
	if not validRecord(r) then
		return nil, MODULE .. ": a record out of range (id " .. tostring(r.id) .. ")"
	end
	return table.concat({
		VERSION,
		tostring(r.id),
		r.clock,
		tostring(r.start),
		tostring(r.rate),
		if r.looped then TRUE else FALSE,
		if r.name ~= nil then r.name else EMPTY,
		numText(r.lag),
		numText(r.beats),
		numText(r.weight),
		if r.priority ~= nil then r.priority else EMPTY,
		numText(r.fade),
		numText(r.seq),
		if r.track ~= nil then r.track else EMPTY,
	}, SEP)
end

function NpcAnimRecord.decode(text: string): Record?
	local f = string.split(text, SEP)
	if #f ~= RECORD_FIELDS or f[1] ~= VERSION then
		return nil
	end
	local id, start, rate, looped = num(f[2]), num(f[4]), num(f[5]), bool(f[6])
	local okLag, lag = optNum(f[8])
	local okBeats, beats = optNum(f[9])
	local okWeight, weight = optNum(f[10])
	local okFade, fade = optNum(f[12])
	local okSeq, seq = optNum(f[13])
	if id == nil or start == nil or rate == nil or looped == nil then
		return nil
	elseif not (okLag and okBeats and okWeight and okFade and okSeq) then
		return nil
	end
	local r: Record = {
		id = id,
		clock = f[3],
		start = start,
		rate = rate,
		looped = looped,
		name = optText(f[7]),
		lag = lag,
		beats = beats,
		weight = weight,
		priority = optText(f[11]),
		fade = fade,
		seq = seq,
		track = optText(f[14]),
	}
	return if validRecord(r) then r else nil
end

-- ---------------------------------------------------------------- paths
function NpcAnimRecord.encodePath(p: PathRecord): (string?, string?)
	if not validPath(p) then
		return nil, MODULE .. ": a path out of range"
	end
	local a, b = p.from, p.to
	return table.concat({
		VERSION,
		p.clock,
		tostring(p.start),
		tostring(p.duration),
		tostring(a.x),
		tostring(a.y),
		tostring(a.z),
		tostring(a.yaw),
		tostring(b.x),
		tostring(b.y),
		tostring(b.z),
		tostring(b.yaw),
	}, SEP)
end

function NpcAnimRecord.decodePath(text: string): PathRecord?
	local f = string.split(text, SEP)
	if #f ~= PATH_FIELDS or f[1] ~= VERSION then
		return nil
	end
	local n: { number } = {}
	for i = 3, PATH_FIELDS do
		local v = num(f[i])
		if v == nil then
			return nil
		end
		n[i] = v
	end
	local p: PathRecord = {
		clock = f[2],
		start = n[3],
		duration = n[4],
		from = { x = n[5], y = n[6], z = n[7], yaw = n[8] },
		to = { x = n[9], y = n[10], z = n[11], yaw = n[12] },
	}
	return if validPath(p) then p else nil
end

return table.freeze(NpcAnimRecord)
