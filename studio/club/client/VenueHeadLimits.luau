--!strict
-- A show venue's head limits (brief 42 answer 140: the stadium's heads reach the roof, ECLIPSE's stay as they are): the
-- two fields of a venue's Kit.ShowVenues Beams record that change the compiled show, read and checked once, and applied
-- where the show takes its reach and tilt. The offline show compile (docs/detail-notes/45-precomputed-shows/tools) uses
-- this module alone, so it reads no other Beams field; VenueBeams builds on it and checks the rest for the runtime.
-- Pure Luau, no Roblox API and no Kit: the entry, the Kit view, the manifest and a warner are passed in. A venue with no
-- Beams (ECLIPSE) gets every value back unchanged, the very same tables.
--   VenueHeadLimits.of(entry, warn) -> Limits
--     record, then check; no record is VenueHeadLimits.NONE
--   VenueHeadLimits.record(entry, warn) -> Record?
--     entry.Beams as a table: nil when it has none; nil and warned through warn with the venue's id as detail when it
--     isn't a table
--   VenueHeadLimits.check(record, id, warn) -> Limits
--     the two fields, each optional, HeadTiltMax first:
--       HeadTiltMax  degrees from straight down (ClubRig's TiltMax and Kit.Detail.HEAD_TILT_MAX's convention: 90 is
--                    level), in (0, MAX_TILT_DEG]: the heads' tilt cap
--       HeadRange    studs, positive: the heads' reach, the show core's Throw (Kit.ClubLife.Show.Throw)
--     as headRange and headTiltMax, in the show core's tilt (radians, 0 level, positive up, the degrees less a quarter
--     turn, as EclipseManifest's tiltMax). A field that isn't a number in its range is left out (nil: today's value),
--     warned through warn with id as detail
--   VenueHeadLimits.kit(kit, limits) -> EclipseShow.KitInput
--     the Kit view the heads' show reads (EclipseShow.config's BASELINE reach, RaveShow's aim points): kit itself
--     without headRange; else a view of the same tables but ClubLife.Show, a copy whose Throw is headRange
--   VenueHeadLimits.manifest(manifest, limits, warn) -> Manifest
--     the heads' manifest: manifest itself without headTiltMax; else a copy whose fixtures with limits take headTiltMax
--     as their tiltMax. A fixture whose tiltMin or rest tilt lies above it keeps its own limits, warned with its id
--   VenueHeadLimits.rangeOf(lo, hi, closed, whole, what) -> Range, VenueHeadLimits.POSITIVE
--     a field's range: a finite number over lo (or at it, when closed) up to hi, whole when whole; what names it in a
--     warning
--   VenueHeadLimits.field(v, name, r, keeps, id, warn) -> number?
--     Beams field v named name checked into r: nil when absent, nil and warned (with what keeps today's) when out of r
-- State: none. Test: studio/club/tests/show/venue_head_limits.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueHeadLimits. Mirror of studio/club/client/VenueHeadLimits.luau.
local ClubWarn = require("./ClubWarn")
local EclipseShow = require("./EclipseShow")
local ShowTypes = require("./Show/ShowTypes")

type KitInput = EclipseShow.KitInput
type Manifest = ShowTypes.Manifest
type Fixture = ShowTypes.Fixture
type Warner = ClubWarn.Warner

local QUARTER = math.pi / 2 -- a quarter turn: the core's tilt of a beam straight down is -QUARTER
local MAX_TILT_DEG = 180 -- the steepest cap from straight down: straight up
local INF = math.huge

-- the parts of a Kit.ShowVenues entry it reads: its id and its Beams (unknown until checked)
export type Entry = { Id: string, Beams: unknown? }
-- the fields of a Beams record it reads, before their checks
export type Record = { HeadRange: unknown?, HeadTiltMax: unknown? }
-- the venue's checked head limits; nil: today's value (VenueHeadLimits.check gives each one's unit and range)
export type Limits = { headRange: number?, headTiltMax: number? }
export type Range = { lo: number, hi: number, closed: boolean, whole: boolean, what: string }

local VenueHeadLimits = {}

-- a venue with no Beams: every value today's
VenueHeadLimits.NONE = table.freeze({}) :: Limits

function VenueHeadLimits.rangeOf(lo: number, hi: number, closed: boolean, whole: boolean, what: string): Range
	return table.freeze({ lo = lo, hi = hi, closed = closed, whole = whole, what = what })
end

VenueHeadLimits.POSITIVE = VenueHeadLimits.rangeOf(0, INF, false, false, "a finite positive number")
local TILT =
	VenueHeadLimits.rangeOf(0, MAX_TILT_DEG, false, false, "a number of degrees from straight down in its range")

-- v as a finite number in r, or nil
local function within(v: unknown, r: Range): number?
	if type(v) ~= "number" or v ~= v or v == INF or v == -INF or v > r.hi then
		return nil
	end
	if v < r.lo or (v == r.lo and not r.closed) or (r.whole and v % 1 ~= 0) then
		return nil
	end
	return v
end

function VenueHeadLimits.field(v: unknown, name: string, r: Range, keeps: string, id: string, warn: Warner): number?
	if v == nil then
		return nil
	end
	local n = within(v, r)
	if n == nil then
		warn("the venue's Beams." .. name .. " is not " .. r.what .. "; " .. keeps, id)
	end
	return n
end

function VenueHeadLimits.record(entry: Entry, warn: Warner): Record?
	local beams = entry.Beams
	if beams == nil then
		return nil
	end
	if type(beams) ~= "table" then
		warn("the venue's Beams is not a table; its heads and lasers keep today's limits", entry.Id)
		return nil
	end
	return beams :: Record
end

function VenueHeadLimits.check(record: Record, id: string, warn: Warner): Limits
	local field = VenueHeadLimits.field
	local tilt = field(record.HeadTiltMax, "HeadTiltMax", TILT, "its heads keep today's tilt cap", id, warn)
	local range =
		field(record.HeadRange, "HeadRange", VenueHeadLimits.POSITIVE, "its heads keep today's reach", id, warn)
	return table.freeze({
		headRange = range,
		headTiltMax = if tilt ~= nil then math.rad(tilt) - QUARTER else nil,
	})
end

function VenueHeadLimits.of(entry: Entry, warn: Warner): Limits
	local record = VenueHeadLimits.record(entry, warn)
	if record == nil then
		return VenueHeadLimits.NONE
	end
	return VenueHeadLimits.check(record, entry.Id, warn)
end

function VenueHeadLimits.kit(kit: KitInput, limits: Limits): KitInput
	local range = limits.headRange
	if range == nil then
		return kit
	end
	local life = kit.ClubLife
	local show = table.clone(life.Show)
	show.Throw = range
	return {
		Detail = kit.Detail,
		ClubLife = { Tempo = life.Tempo, Cues = life.Cues, Rave = life.Rave, Show = show },
		Sound = kit.Sound,
	}
end

-- fixture f with tiltMax as its tilt cap, or f itself (warned) when its tilt floor or rest lies above it
local function capped(f: Fixture, tiltMax: number, warn: Warner): Fixture
	local limits = f.limits
	if limits == nil then
		return f
	end
	local rest = f.rest
	if limits.tiltMin > tiltMax or (rest ~= nil and rest.tilt > tiltMax) then
		warn("a head's tilt floor or rest lies above the venue's Beams.HeadTiltMax; it keeps its own tilt cap", f.id)
		return f
	end
	local l = table.clone(limits)
	l.tiltMax = tiltMax
	local out = table.clone(f)
	out.limits = l
	return out
end

function VenueHeadLimits.manifest(manifest: Manifest, limits: Limits, warn: Warner): Manifest
	local tiltMax = limits.headTiltMax
	if tiltMax == nil then
		return manifest
	end
	local fixtures: { Fixture } = table.create(#manifest.fixtures)
	for i, f in manifest.fixtures do
		fixtures[i] = capped(f, tiltMax, warn)
	end
	local out = table.clone(manifest)
	out.fixtures = fixtures
	return out
end

return table.freeze(VenueHeadLimits)
