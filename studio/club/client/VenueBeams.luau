--!strict
-- A show venue's beam limits (brief 42 answer 140: the stadium's heads and lasers reach the roof, ECLIPSE's stay as
-- they are): the optional Beams record of a venue's Kit.ShowVenues entry, read and checked once, and applied where the
-- show takes its reach and tilt. Pure Luau, no Roblox API and no Kit: the entry, the Kit view, the manifest and a
-- warner are passed in. A venue with no Beams (ECLIPSE) gets every value back unchanged, the very same tables.
--   VenueBeams.of(entry, warn) -> Beams
--     entry.Beams (each field optional; no Beams is VenueBeams.NONE):
--       HeadRange    studs, finite and positive: the heads' reach, the show core's Throw (Kit.ClubLife.Show.Throw)
--       HeadTiltMax  degrees from straight down (ClubRig's TiltMax and Kit.Detail.HEAD_TILT_MAX's convention: 90 is
--                    level), in (0, MAX_TILT_DEG]: the heads' tilt cap
--       LaserRange   studs, finite and positive: the lasers' reach (ClubRig's LaserMax)
--     as { headRange, headTiltMax, laserRange }: headTiltMax in the show core's tilt (radians, 0 level, positive up,
--     the degrees less a quarter turn, as EclipseManifest's tiltMax). A field that isn't a number in its range, or a
--     Beams that isn't a table, is left out (nil: today's value), warned through warn with the venue's id as detail
--   VenueBeams.kit(kit, beams) -> EclipseShow.KitInput
--     the Kit view the heads' show reads (EclipseShow.config's BASELINE reach, RaveShow's aim points): kit itself
--     without headRange; else a view of the same tables but ClubLife.Show, a copy whose Throw is headRange
--   VenueBeams.manifest(manifest, beams, warn) -> Manifest
--     the heads' manifest: manifest itself without headTiltMax; else a copy whose fixtures with limits take headTiltMax
--     as their tiltMax. A fixture whose tiltMin or rest tilt lies above it keeps its own limits, warned with its id
--   VenueBeams.laserMax(beams, built) -> number
--     the lasers' reach: laserRange, else built (the rig's LaserMax)
-- State: none. Test: studio/club/tests/show/venue_beams.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueBeams. Mirror of studio/club/client/VenueBeams.luau.
local ClubWarn = require("./ClubWarn")
local EclipseShow = require("./EclipseShow")
local ShowTypes = require("./Show/ShowTypes")

type KitInput = EclipseShow.KitInput
type Manifest = ShowTypes.Manifest
type Fixture = ShowTypes.Fixture
type Warner = ClubWarn.Warner

local QUARTER = math.pi / 2 -- a quarter turn: the core's tilt of a beam straight down is -QUARTER
local MAX_TILT_DEG = 180 -- the steepest cap from straight down: straight up

-- the parts of a Kit.ShowVenues entry it reads: its id and its Beams (unknown until checked)
export type Entry = { Id: string, Beams: unknown? }
-- the venue's checked limits; nil: today's value
export type Beams = { headRange: number?, headTiltMax: number?, laserRange: number? }
-- a Beams record before its checks
type Raw = { HeadRange: unknown?, HeadTiltMax: unknown?, LaserRange: unknown? }

local VenueBeams = {}

-- a venue with no Beams: every value today's
VenueBeams.NONE = table.freeze({}) :: Beams

-- v as a finite number in (lo, hi], or nil
local function within(v: unknown, lo: number, hi: number): number?
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge or v <= lo or v > hi then
		return nil
	end
	return v
end

-- field v checked into (lo, hi]: nil when absent, nil and warned when out of its range
local function field(v: unknown, lo: number, hi: number, reason: string, warn: Warner, id: string): number?
	if v == nil then
		return nil
	end
	local n = within(v, lo, hi)
	if n == nil then
		warn(reason, id)
	end
	return n
end

function VenueBeams.of(entry: Entry, warn: Warner): Beams
	local beams = entry.Beams
	if beams == nil then
		return VenueBeams.NONE
	end
	if type(beams) ~= "table" then
		warn("the venue's Beams is not a table; its heads and lasers keep today's limits", entry.Id)
		return VenueBeams.NONE
	end
	local raw = beams :: Raw
	local id = entry.Id
	local tilt = field(
		raw.HeadTiltMax,
		0,
		MAX_TILT_DEG,
		"the venue's Beams.HeadTiltMax is not a number of degrees from straight down in its range; "
			.. "its heads keep today's tilt cap",
		warn,
		id
	)
	return table.freeze({
		headRange = field(
			raw.HeadRange,
			0,
			math.huge,
			"the venue's Beams.HeadRange is not a finite positive number of studs; its heads keep today's reach",
			warn,
			id
		),
		headTiltMax = if tilt ~= nil then math.rad(tilt) - QUARTER else nil,
		laserRange = field(
			raw.LaserRange,
			0,
			math.huge,
			"the venue's Beams.LaserRange is not a finite positive number of studs; its lasers keep today's reach",
			warn,
			id
		),
	})
end

function VenueBeams.kit(kit: KitInput, beams: Beams): KitInput
	local range = beams.headRange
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

function VenueBeams.manifest(manifest: Manifest, beams: Beams, warn: Warner): Manifest
	local tiltMax = beams.headTiltMax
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

function VenueBeams.laserMax(beams: Beams, built: number): number
	local range = beams.laserRange
	return if range ~= nil then range else built
end

return table.freeze(VenueBeams)
