--!strict
-- Run by: sh studio/club/tests/show/eclipse_proofs.sh [--plain] [ref]
-- Prints ECLIPSE's show core as one canonical text, so two trees can be compared byte for byte: same text, same values
-- at compile level. eclipse_proofs.sh runs it on the working tree and on a ref and compares the two. Each line is either
-- laser-free or a LASER_ line that holds laser values only, so a change to the lasers alone shows as LASER_ lines (and
-- the flash budget's lines below). A value is a laser value when its key, at any depth, names the lasers: LASER_WORD in
-- the key in any case, or a key in LASER_KEYS. A line and its LASER_ line hold every value of the whole between them.
-- The lines:
--   KITSHOW and LASER_KITSHOW: Kit.ClubLife.Show in full; VENUESHOW: that the venue reads that same table;
--   ROOM and LASER_ROOM: every value EclipseRoom.build returns on the real Plan and Kit;
--   per track of Kit.Sound.Party.Eclipse, through VenueTrack.compile in normal motion at the venue's flash cap:
--     CUES and LASER_CUES: the compiled cue entries (the laser side their rows' laser rows);
--     ONSETS and LASER_ONSETS: the flash onsets, the lasers' family on the laser side;
--     ACCEPTED and LASER_ACCEPTED: the onsets the flash guard accepts, the lasers' request ids (RoomShow.requestId) on
--     the laser side;
--     LASER_FRAMES: the laser ray count and a hash of the rays' x, y and intensity, from RoomShow.evaluate at
--     SAMPLE_RATE;
--     OUTPUT and LASER_OUTPUT: a hash of RoomShow's output over the same samples, split by the output's top-level keys:
--     the lasers' frames and hasLasers on the laser side; context, architecture, wash, strobe and atmosphere on the other;
--     ROOMRATE: the highest rate of the plan's accepted cluster starts over the guard's window, every family together,
--     and the cap Flash.MaxRate; CALMRATE: the same for the reduced-motion plan (which accepts no flash) against
--     Flash.CalmRate;
--     NOLASER_ACCEPTED, NOLASER_ROOMRATE and NOLASER_OUTPUT: ACCEPTED, ROOMRATE and OUTPUT again for the room with no
--     lasers: the guard's plan over every other family's onsets (noLaserPlan) and a fresh compile played with the gates
--     over it (withPlan). They read no laser value, so a change to the lasers alone leaves them the same.
-- The flash budget is shared: every family's onsets go through one FlashGuard plan (RoomShow.compile), where a laser
-- onset can start or join another family's cluster and takes budget before the events' lower rank. So a change to the
-- lasers alone can also move ACCEPTED, ROOMRATE and, through the architecture's flash gate, OUTPUT; the NOLASER_ lines
-- show those lines' values without the lasers. CUES and ONSETS read no flash plan, so they have no NOLASER_ line.
-- Every hash step's operand stays where % is exact, so the plain interpreter and native code print the same text.
-- It does not cover reduced motion, forced scenes, the moving heads' evaluate or what the Roblox renderers do with these
-- values. It compares nothing itself: it exits nonzero only on an error, and ends with DONE. To run it alone, from the
-- repo root, give luau_bundle.py this file and the sources `kit studio/npc/tests/kit.luau`.
local kitSrc, stubsSrc = ...
local Beat = require("../../client/Show/Beat")
local ClubWarn = require("../../client/ClubWarn")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local FlashGuard = require("../../client/Show/FlashGuard")
local RaveShow = require("../../client/RaveShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local Semantic = require("../../client/Show/Semantic")
local TrackData = require("../../client/Show/TrackData")
local VenueTrack = require("../../client/VenueTrack")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

local SAMPLE_RATE = 10 -- samples a second of song time
local HASH_MOD = 2147483647
local HASH_BASE = 31
-- Below this magnitude, x % HASH_MOD has an exact product; past it, native code and the VM round that product differently.
local HASH_EXACT = 2 ^ 53 - HASH_MOD
local NUMBER_TEXT = "%.17g"
local RAY_SCALE = 1e6
local RAY_Y_WEIGHT = 7
local RAY_INTENSITY_WEIGHT = 13
local OUTPUT_SCALE = 1e9
local TOKEN_NONFINITE = -1
local TOKEN_TRUE = -2
local TOKEN_FALSE = -3
local TOKEN_OTHER = -4
-- a key naming the lasers holds a laser value, matched in lower case: Kit's Lasers, Families.Lasers, Flash.Rank.Lasers
-- and the rows' laser; the room's lasers, rows' laser and flash rank's lasers; the onsets' lasers family; the output's
-- lasers and hasLasers
local LASER_WORD = "laser"
-- keys that hold laser values without LASER_WORD in their name: Kit.ClubLife.Show.RoomClub, the lasers at Club
local LASER_KEYS: { [any]: boolean } = table.freeze({ RoomClub = true })
local LASER_PREFIX = "LASER_"
local NOLASER_PREFIX = "NOLASER_"
local RATE_FORMAT = "%.3f"
local LASER_REQUEST = RoomShow.requestId(RoomNames.RoomFamily.Lasers, "")

local function sortedKeys(t: { [any]: any }): { any }
	local keys = {}
	local texts: { [any]: string } = {} -- each key's tostring, computed once
	for k in t do
		table.insert(keys, k)
		texts[k] = tostring(k)
	end
	table.sort(keys, function(a: any, b: any): boolean
		return texts[a] < texts[b]
	end)
	return keys
end

-- Each table's sorted keys, kept per table for this run: RoomShow fills its output tables in place, so one table holds
-- the same keys frame after frame. A key count and membership check on every call re-sorts a table whose keys changed.
type KnownKeys = { keys: { any }, set: { [any]: boolean } }
local knownKeys: { [any]: KnownKeys } = {}

local function memoSortedKeys(t: { [any]: any }): { any }
	local known = knownKeys[t]
	if known ~= nil then
		local count = 0
		for k in t do
			if known.set[k] == nil then
				count = -1
				break
			end
			count += 1
		end
		if count == #known.keys then
			return known.keys
		end
	end
	local keys = sortedKeys(t)
	local set: { [any]: boolean } = {}
	for _, k in keys do
		set[k] = true
	end
	knownKeys[t] = { keys = keys, set = set }
	return keys
end

local function canon(v: any): string
	if type(v) == "table" then
		local out = {}
		for _, k in sortedKeys(v) do
			table.insert(out, tostring(k) .. "=" .. canon(v[k]))
		end
		return "{" .. table.concat(out, ",") .. "}"
	elseif type(v) == "number" then
		return string.format(NUMBER_TEXT, v)
	elseif type(v) == "function" then
		return "fn"
	end
	return tostring(v)
end

-- h folded with s, byte by byte
local function foldText(h: number, s: string): number
	for i = 1, #s do
		h = (h * HASH_BASE + string.byte(s, i)) % HASH_MOD
	end
	return h
end

-- h folded with the integer n, which is below HASH_EXACT in magnitude
local function foldInteger(h: number, n: number): number
	return (h * HASH_BASE + n % HASH_MOD) % HASH_MOD
end

-- h folded with v's whole value: table keys in sorted order, strings byte by byte, numbers to OUTPUT_SCALE, or by their
-- NUMBER_TEXT when the scaled number passes HASH_EXACT
local function digest(h: number, v: any): number
	local kind = type(v)
	if kind == "table" then
		for _, k in memoSortedKeys(v) do
			h = digest(digest(h, k), v[k])
		end
		return h
	elseif kind == "string" then
		return foldText(h, v)
	end
	local n = TOKEN_OTHER
	if kind == "number" then
		local finite = v == v and v ~= math.huge and v ~= -math.huge
		n = if finite then math.floor(v * OUTPUT_SCALE) else TOKEN_NONFINITE
		if math.abs(n) >= HASH_EXACT then
			return foldText(h, string.format(NUMBER_TEXT, v))
		end
	elseif kind == "boolean" then
		n = if v then TOKEN_TRUE else TOKEN_FALSE
	end
	return foldInteger(h, n)
end

-- h folded with a ray's x, y and intensity as one weighted sum, or by their NUMBER_TEXT when the sum passes HASH_EXACT
-- (or is NaN, which also fails the comparison)
local function foldRay(h: number, ray: any): number
	local x = math.floor(ray.x * RAY_SCALE)
	local y = RAY_Y_WEIGHT * math.floor(ray.y * RAY_SCALE)
	local level = RAY_INTENSITY_WEIGHT * math.floor(ray.intensity * RAY_SCALE)
	local sum = x + y + level
	if math.abs(sum) < HASH_EXACT then
		return foldInteger(h, sum)
	end
	h = foldText(h, string.format(NUMBER_TEXT, ray.x))
	h = foldText(h, string.format(NUMBER_TEXT, ray.y))
	return foldText(h, string.format(NUMBER_TEXT, ray.intensity))
end

-- each key's laser test, computed once
local laserKeyOf: { [any]: boolean } = {}

-- whether the key k holds a laser value
local function isLaserKey(k: any): boolean
	local known = laserKeyOf[k]
	if known == nil then
		known = LASER_KEYS[k] == true or string.find(string.lower(tostring(k)), LASER_WORD, 1, true) ~= nil
		laserKeyOf[k] = known
	end
	return known
end

-- v split in two copies: the laser-free one, with every laser key at any depth left out, and the laser one, with only
-- the laser keys and the tables that lead to them (empty when v holds none)
local function partition(v: { [any]: any }): ({ [any]: any }, { [any]: any })
	local free: { [any]: any }, laser: { [any]: any } = {}, {}
	for k, x in v do
		if isLaserKey(k) then
			laser[k] = x
		elseif type(x) == "table" then
			local f, l = partition(x)
			free[k] = f
			if next(l) ~= nil then
				laser[k] = l
			end
		else
			free[k] = x
		end
	end
	return free, laser
end

-- the name line of v's laser-free half and its LASER_ line, each after the track key when there is one
local function printSplit(name: string, key: string?, free: any, laser: any)
	if key ~= nil then
		print(name, key, canon(free))
		print(LASER_PREFIX .. name, key, canon(laser))
	else
		print(name, canon(free))
		print(LASER_PREFIX .. name, canon(laser))
	end
end

local function printPartition(name: string, key: string?, v: { [any]: any })
	local free, laser = partition(v)
	printSplit(name, key, free, laser)
end

-- the accepted ids split by family: the lasers' request ids, and every other family's
local function splitAccepted(ids: { [string]: boolean }): ({ [string]: boolean }, { [string]: boolean })
	local free: { [string]: boolean }, laser: { [string]: boolean } = {}, {}
	for id, ok in ids do
		if string.sub(id, 1, #LASER_REQUEST) == LASER_REQUEST then
			laser[id] = ok
		else
			free[id] = ok
		end
	end
	return free, laser
end

-- h folded with the output's top-level keys on one side (laser: the laser keys; otherwise the rest) and their values,
-- as digest folds a table
local function digestSide(h: number, output: { [any]: any }, laser: boolean): number
	for _, k in memoSortedKeys(output) do
		if isLaserKey(k) == laser then
			h = digest(digest(h, k), output[k])
		end
	end
	return h
end

local function warnLine(m: string)
	print("WARN " .. m)
end

local venue = Kit.ShowVenues.eclipse
local room = EclipseRoom.build(Plan, Kit, warnLine)
printPartition("KITSHOW", nil, Kit.ClubLife.Show)
print("VENUESHOW", rawequal(venue.Show, Kit.ClubLife.Show))
printPartition("ROOM", nil, room)

local deps: any = {
	venueId = venue.Id,
	show = venue.Show,
	kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
	manifest = EclipseManifest.build(Plan, Kit),
	hardTracks = Kit.Sound.Party[venue.Lists.Hard],
	tracks = TrackData,
	baselineSource = function(_i: string, _t: number, _b: number): any
		return { intensity = 0 }
	end,
	room = room,
	trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("eclipse_dump", warnLine)),
	warn = warnLine,
}
local comfort: any = { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }

local flashKit = venue.Show.Flash

-- every sample of the track t at SAMPLE_RATE where its clock and semantic stream answer: show evaluated, then frame
-- with its output
local function play(t: any, show: any, duration: number, frame: (output: any) -> ())
	local sample, state, inputs = t.sample, t.state, t.inputs
	for i = 0, math.floor(duration * SAMPLE_RATE) do
		local song = i / SAMPLE_RATE
		if Beat.sample(t.clock, song, sample) and Semantic.at(show.semantic, song, state) then
			inputs.beat, inputs.beatSeconds = sample.beat, sample.period
			inputs.accent = state.accent or RoomNames.Accent.AccentA
			inputs.allAccent, inputs.energy = state.allAccent, state.energy
			inputs.reduceMotion, inputs.flashMaxRate = false, t.flashMaxRate
			RoomShow.evaluate(show, song, inputs)
			frame(show.output)
		end
	end
end

-- the guard's normal-motion plan over a compiled room's onsets of every family but the lasers, with the room's flash
-- params: the plan a room with no lasers compiles, since no other family's onsets read the lasers (RoomShow
-- familyOnsets)
local function noLaserPlan(r: any): any
	local requests: { RoomTypes.FlashRequest } = {}
	for family, onsets in r.onsets do
		if family ~= RoomNames.RoomFamily.Lasers then
			for _, onset in onsets do
				local id = RoomShow.requestId(family, onset.id)
				table.insert(requests, { time = onset.time, family = family, priority = onset.priority, id = id })
			end
		end
	end
	local plan = FlashGuard.compile(requests, room.flash, false)
	if not plan.ok then
		error("eclipse_dump: the no-laser flash plan failed: " .. tostring(plan.reason))
	end
	return plan.value
end

-- the compiled room r with plan as its flash plan and every family's gate over it, as RoomShow.compile makes them
local function withPlan(r: any, plan: any): any
	local show = table.clone(r)
	show.flash = plan
	show.laserGate = FlashGuard.gate(plan, RoomNames.RoomFamily.Lasers, room.flashTolerance)
	show.archGate = FlashGuard.gate(plan, RoomNames.RoomFamily.Architecture, room.flashTolerance)
	show.headsGate = FlashGuard.gate(plan, RoomNames.RoomFamily.Heads, room.flashTolerance)
	return show
end

-- the plan's highest rate of accepted cluster starts over the guard's window, and the cap it is held to
local function printRate(name: string, key: string, plan: any, cap: number)
	local most = 0
	for _, start in plan.starts do
		most = math.max(most, FlashGuard.count(plan, start - room.flash.window, start))
	end
	print(name, key, string.format(RATE_FORMAT, most / room.flash.window), string.format(RATE_FORMAT, cap))
end

-- one track's lines with the room as compiled
local function printTrack(key: string, duration: number)
	local t: any = VenueTrack.compile(deps, key, duration, comfort, ClubWarn.new("compile", warnLine))
	local r = t.room
	printPartition("CUES", key, r.cues.entries)
	printPartition("ONSETS", key, r.onsets)
	local acceptedFree, acceptedLaser = splitAccepted(FlashGuard.acceptedIds(r.flash))
	printSplit("ACCEPTED", key, acceptedFree, acceptedLaser)
	local rays, n, free, laser = 0, 0, 0, 0
	play(t, r, duration, function(output: any)
		for _, f in output.lasers do
			for _, ray in f.rays do
				rays = foldRay(rays, ray)
				n += 1
			end
		end
		free = digestSide(free, output, false)
		laser = digestSide(laser, output, true)
	end)
	print(LASER_PREFIX .. "FRAMES", key, n, rays)
	print("OUTPUT", key, free)
	print(LASER_PREFIX .. "OUTPUT", key, laser)
	printRate("ROOMRATE", key, r.flash, flashKit.MaxRate)
	printRate("CALMRATE", key, r.calmFlash, flashKit.CalmRate)
end

-- one track's NOLASER_ lines: a fresh compile (its own rigs and output) played under the plan with no laser onsets
local function printBare(key: string, duration: number)
	local t: any = VenueTrack.compile(deps, key, duration, comfort, ClubWarn.new("compile", warnLine))
	local plan = noLaserPlan(t.room)
	print(NOLASER_PREFIX .. "ACCEPTED", key, canon(FlashGuard.acceptedIds(plan)))
	printRate(NOLASER_PREFIX .. "ROOMRATE", key, plan, flashKit.MaxRate)
	local free = 0
	play(t, withPlan(t.room, plan), duration, function(output: any)
		free = digestSide(free, output, false)
	end)
	print(NOLASER_PREFIX .. "OUTPUT", key, free)
end

for _, key in Kit.Sound.Party.Eclipse do
	printTrack(key, TrackData[key].duration)
	printBare(key, TrackData[key].duration)
end
print("DONE")
