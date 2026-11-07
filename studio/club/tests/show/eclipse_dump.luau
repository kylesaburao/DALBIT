--!strict
-- Run by: sh studio/club/tests/show/eclipse_proofs.sh [--plain] [ref]
-- Prints ECLIPSE's show core as one canonical text, so two trees can be compared byte for byte: same text, same values
-- at compile level. eclipse_proofs.sh runs it on the working tree and on a ref and compares the two. The lines:
--   KITSHOW, VENUESHOW: Kit.ClubLife.Show in full, and that the venue reads that same table;
--   ROOM: every value EclipseRoom.build returns on the real Plan and Kit;
--   per track of Kit.Sound.Party.Eclipse, through VenueTrack.compile in normal motion at the venue's flash cap:
--     CUES and ONSETS: the compiled cue entries and flash onsets; ACCEPTED: the onsets the flash guard accepts;
--     FRAMES: the laser ray count and a hash of the rays' x, y and intensity, from RoomShow.evaluate at SAMPLE_RATE;
--     OUTPUT: a hash of RoomShow's whole output over the same samples (context, lasers, architecture, wash, strobe,
--     atmosphere).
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

local function warnLine(m: string)
	print("WARN " .. m)
end

local venue = Kit.ShowVenues.eclipse
local room = EclipseRoom.build(Plan, Kit, warnLine)
print("KITSHOW", canon(Kit.ClubLife.Show))
print("VENUESHOW", rawequal(venue.Show, Kit.ClubLife.Show))
print("ROOM", canon(room))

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

for _, key in Kit.Sound.Party.Eclipse do
	local t: any = VenueTrack.compile(deps, key, TrackData[key].duration, comfort, ClubWarn.new("compile", warnLine))
	local r = t.room
	print("CUES", key, canon(r.cues.entries))
	print("ONSETS", key, canon(r.onsets))
	print("ACCEPTED", key, canon(FlashGuard.acceptedIds(r.flash)))
	local sample, state, inputs = t.sample, t.state, t.inputs
	local rays, n, whole = 0, 0, 0
	for i = 0, math.floor(TrackData[key].duration * SAMPLE_RATE) do
		local song = i / SAMPLE_RATE
		if Beat.sample(t.clock, song, sample) and Semantic.at(r.semantic, song, state) then
			inputs.beat, inputs.beatSeconds = sample.beat, sample.period
			inputs.accent = state.accent or RoomNames.Accent.AccentA
			inputs.allAccent, inputs.energy = state.allAccent, state.energy
			inputs.reduceMotion, inputs.flashMaxRate = false, t.flashMaxRate
			RoomShow.evaluate(r, song, inputs)
			for _, f in r.output.lasers do
				for _, ray in f.rays do
					rays = foldRay(rays, ray)
					n += 1
				end
			end
			whole = digest(whole, r.output)
		end
	end
	print("FRAMES", key, n, rays)
	print("OUTPUT", key, whole)
end
print("DONE")
