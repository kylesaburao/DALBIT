--!strict
-- A show venue's beam limits and looks (brief 42 answer 140: the stadium's heads and lasers reach the roof, ECLIPSE's
-- stay as they are; brief 44: the stadium's heads draw cones with floor patches, its lasers thicker and brighter): the
-- optional Beams record of a venue's Kit.ShowVenues entry, read and checked once, and applied where the show takes its
-- reach and tilt. Pure Luau, no Roblox API and no Kit: the entry, the Kit view, the manifest and a warner are passed
-- in. A venue with no Beams (ECLIPSE) gets every value back unchanged, the very same tables.
--   VenueBeams.of(entry, warn) -> Beams
--     entry.Beams (each field optional; no Beams is VenueBeams.NONE), every number finite, PatchImage a string:
--       HeadRange    studs, positive: the heads' reach, the show core's Throw (Kit.ClubLife.Show.Throw)
--       HeadTiltMax  degrees from straight down (ClubRig's TiltMax and Kit.Detail.HEAD_TILT_MAX's convention: 90 is
--                    level), in (0, MAX_TILT_DEG]: the heads' tilt cap
--       LaserRange   studs, positive: the lasers' reach (ClubRig's LaserMax)
--       HeadAngle    degrees in (0, MAX_ANGLE_DEG]: the heads' SpotLight Angle and the drawn cone's full opening
--       ConeBeams    a whole number, at least CONE_BEAMS_MIN: the corners sampled round each cone's far ring for its one
--                    length
--       ConeReach    studs, positive: a cone's length when its axis hits nothing
--       ConeRefresh  seconds, positive: between a still head's raycasts
--       ConeStep     studs, positive: the least change in a cone's length that is written
--       HeadLitShare  in (0, 1]: the share of the overhead ring heads lit at any instant (StadiumHeadCap)
--       HeadRestStepBeats, HeadRestGroups  whole numbers, positive: the beats a selection step lasts and the groups of azimuths
--                    that step in turn
--       HeadRestFade  seconds, positive: a head's fade as it stands down or comes back
--       ConeBrightness  in [0, BRIGHTNESS_MAX]: the cone's two beams' Beam.Brightness
--       ConeCoreT, ConeGlowT  in [0, 1]: their opacities' ratio sets the glow's opacity against the core's
--       ConeGlowWidth  at least 1: the glow's widths over the core's
--       ConeRestT, ConePeakT  in [0, 1]: the core's transparency at the lens at ConeRestLevel and at a full level
--       ConeRestLevel  in (0, 1]: the head's level at which the core stands at ConeRestT
--       ConeFadePower  positive: the power of (1 - t) the beams' opacity falls by along their length
--       ConeSegments  a whole number, positive: each beam's Beam.Segments
--       ConeWidthCapLength  studs, positive: the length past which a beam's width stops growing
--       ConeCloseNear, ConeCloseFar  studs, positive: a viewer's distance from a beam at or under which it dims to
--                    ConeCloseMin, and at or over which it doesn't dim
--       ConeCloseMin  in (0, 1]: what's left of a beam's opacity at ConeCloseNear
--       ConeCloseSteps  a whole number, positive: the steps the dimming moves in
--       ConeGlowTexture  the glow's texture's content id: a non-empty string, else its heads draw no cones
--       PatchT              in [0, 1]: the floor pool's transparency at a full level, uniform over its image
--       PatchBrightness     in [0, BRIGHTNESS_MAX]: the floor pool's Beam.Brightness
--       PatchImage          the pool's image's content id; empty is none (the cones draw and StadiumCones warns of no pools)
--       PatchHaloScale      at least 1: the pool's rim radius over the cone's own radius
--       PatchLift, PatchThick  studs, positive: the pool's height over the surface hit (and the cone's corners' over the
--                           plan's floor), the size of its part
--       PatchStretchMax     at least 1: the pool ellipse's stretch along the beam's lean at most
--       LaserWidth   positive: the lasers' width scale over the room's
--       LaserBrightness  in [0, BRIGHTNESS_MAX]: the lasers' Beam.Brightness
--       LaserBrightnessColour  in [0, BRIGHTNESS_MAX]: a laser's Beam.Brightness while it shows a colour, not white
--       LaserEmission    in [0, EMISSION_MAX]: the lasers' Beam.LightEmission
--       LaserReach   studs, positive: a scanning laser beam's longest length
--       LaserPanOut, LaserPanIn  degrees in (0, MAX_PAN_DEG]: the pan either side of the bowl's centre, for the classes
--                    built to face out (Out, Down) and in (Wall, Speaker)
--       LaserPitchOutHigh, LaserPitchDownHigh, LaserPitchInHigh
--                    degrees of elevation in [-MAX_PITCH_DEG, MAX_PITCH_DEG]: what a ray's y climbs to, per class (Out,
--                    Down, and Wall with Speaker), from the lowest its lens may aim (LaserScan.lowest)
--       LaserPitchCurve  positive: the power y climbs by
--       WashRange    studs in (0, LIGHT_RANGE_MAX]: a lit drum wash's SpotLight Range
--     as the same names in camelCase: headTiltMax in the show core's tilt (radians, 0 level, positive up, the degrees
--     less a quarter turn, as EclipseManifest's tiltMax), the rest as given. A field that isn't a number in its range,
--     or a Beams that isn't a table, is left out (nil: today's value), warned through warn with the venue's id as
--     detail; a PatchImage or a ConeGlowTexture that isn't a string likewise, and an empty ConeGlowTexture
--   VenueBeams.hasCones(beams) -> boolean
--     true when every cone and patch field is set (headAngle, coneBeams, coneReach, coneRefresh, coneStep,
--     coneBrightness, coneCoreT, coneGlowT, coneGlowWidth, coneRestT, conePeakT, coneRestLevel, coneFadePower,
--     coneSegments, coneWidthCapLength, coneCloseNear, coneCloseFar, coneCloseMin, coneCloseSteps, coneGlowTexture, patchT,
--     patchBrightness, patchHaloScale, patchLift, patchThick, patchStretchMax): the venue draws cones only then; patchImage
--     isn't among them, as it says only whether they have pools
--   VenueBeams.headCap(beams) -> StadiumHeadCap.Values?
--     the ring heads' cap with its four fields set; else nil, no cap
--   VenueBeams.laserScan(beams) -> LaserScan.Classes?
--     every class's window in radians when every pan and pitch field is set; else nil: the lasers run their built fans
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
local LaserScan = require("./LaserScan")
local ShowTypes = require("./Show/ShowTypes")
local StadiumHeadCap = require("./StadiumHeadCap")

type KitInput = EclipseShow.KitInput
type Manifest = ShowTypes.Manifest
type Fixture = ShowTypes.Fixture
type Warner = ClubWarn.Warner

local QUARTER = math.pi / 2 -- a quarter turn: the core's tilt of a beam straight down is -QUARTER
local MAX_TILT_DEG = 180 -- the steepest cap from straight down: straight up
local MAX_ANGLE_DEG = 180 -- a SpotLight's widest Angle (the SpotLight reference: 0 to 180)
local MAX_PAN_DEG = 180 -- a pan's widest half: all the way round
local MAX_PITCH_DEG = 90 -- an elevation's limit: straight up or straight down
local CONE_BEAMS_MIN = 3 -- the fewest corners that go round a cone's far ring rather than along a line
local BRIGHTNESS_MAX = 10000 -- Beam.Brightness's top (the Beam reference: 0 to 10000)
local EMISSION_MAX = 1 -- Beam.LightEmission's top (the Beam reference: 0 to 1)
local SCALE_MIN = 1 -- a scale that may not shrink: a halo no smaller than its core, a stretch no shorter than a circle
local LIGHT_RANGE_MAX = 60 -- a SpotLight's longest Range (the SpotLight reference: 0 to 60)
local INF = math.huge

-- the parts of a Kit.ShowVenues entry it reads: its id and its Beams (unknown until checked)
export type Entry = { Id: string, Beams: unknown? }
-- the venue's checked limits and looks; nil: today's value (VenueBeams.of gives each one's unit and range)
export type Beams = {
	headRange: number?,
	headTiltMax: number?,
	laserRange: number?,
	headAngle: number?,
	headLitShare: number?,
	headRestStepBeats: number?,
	headRestGroups: number?,
	headRestFade: number?,
	coneBeams: number?,
	coneReach: number?,
	coneRefresh: number?,
	coneStep: number?,
	coneBrightness: number?,
	coneCoreT: number?,
	coneGlowT: number?,
	coneGlowWidth: number?,
	coneRestT: number?,
	conePeakT: number?,
	coneRestLevel: number?,
	coneFadePower: number?,
	coneSegments: number?,
	coneWidthCapLength: number?,
	coneCloseNear: number?,
	coneCloseFar: number?,
	coneCloseMin: number?,
	coneCloseSteps: number?,
	coneGlowTexture: string?,
	patchT: number?,
	patchBrightness: number?,
	patchImage: string?,
	patchHaloScale: number?,
	patchLift: number?,
	patchThick: number?,
	patchStretchMax: number?,
	laserWidth: number?,
	laserBrightness: number?,
	laserBrightnessColour: number?,
	laserEmission: number?,
	laserReach: number?,
	laserPanOut: number?,
	laserPanIn: number?,
	laserPitchOutHigh: number?,
	laserPitchDownHigh: number?,
	laserPitchInHigh: number?,
	laserPitchCurve: number?,
	washRange: number?,
}
-- a Beams record before its checks
type Raw = {
	HeadRange: unknown?,
	HeadTiltMax: unknown?,
	LaserRange: unknown?,
	HeadAngle: unknown?,
	HeadLitShare: unknown?,
	HeadRestStepBeats: unknown?,
	HeadRestGroups: unknown?,
	HeadRestFade: unknown?,
	ConeBeams: unknown?,
	ConeReach: unknown?,
	ConeRefresh: unknown?,
	ConeStep: unknown?,
	ConeBrightness: unknown?,
	ConeCoreT: unknown?,
	ConeGlowT: unknown?,
	ConeGlowWidth: unknown?,
	ConeRestT: unknown?,
	ConePeakT: unknown?,
	ConeRestLevel: unknown?,
	ConeFadePower: unknown?,
	ConeSegments: unknown?,
	ConeWidthCapLength: unknown?,
	ConeCloseNear: unknown?,
	ConeCloseFar: unknown?,
	ConeCloseMin: unknown?,
	ConeCloseSteps: unknown?,
	ConeGlowTexture: unknown?,
	PatchT: unknown?,
	PatchBrightness: unknown?,
	PatchImage: unknown?,
	PatchHaloScale: unknown?,
	PatchLift: unknown?,
	PatchThick: unknown?,
	PatchStretchMax: unknown?,
	LaserWidth: unknown?,
	LaserBrightness: unknown?,
	LaserBrightnessColour: unknown?,
	LaserEmission: unknown?,
	LaserReach: unknown?,
	LaserPanOut: unknown?,
	LaserPanIn: unknown?,
	LaserPitchOutHigh: unknown?,
	LaserPitchDownHigh: unknown?,
	LaserPitchInHigh: unknown?,
	LaserPitchCurve: unknown?,
	WashRange: unknown?,
}

-- a field's range: a finite number over lo (or at it, when closed) up to hi, whole when whole; what names it in a
-- warning
type Range = { lo: number, hi: number, closed: boolean, whole: boolean, what: string }

local function rangeOf(lo: number, hi: number, closed: boolean, whole: boolean, what: string): Range
	return table.freeze({ lo = lo, hi = hi, closed = closed, whole = whole, what = what })
end

local POSITIVE = rangeOf(0, INF, false, false, "a finite positive number")
local TILT = rangeOf(0, MAX_TILT_DEG, false, false, "a number of degrees from straight down in its range")
local ANGLE = rangeOf(0, MAX_ANGLE_DEG, false, false, "a number of degrees in a SpotLight's range")
local COUNT = rangeOf(CONE_BEAMS_MIN, INF, true, true, "a whole number of corners, enough to go round a cone")
local UNIT = rangeOf(0, 1, true, false, "a transparency from 0 to 1")
local SHARE = rangeOf(0, 1, false, false, "a share over 0 and up to 1")
local WHOLE = rangeOf(0, INF, false, true, "a whole positive number")
local SCALE = rangeOf(SCALE_MIN, INF, true, false, "a finite scale of at least " .. SCALE_MIN)
local BRIGHTNESS = rangeOf(0, BRIGHTNESS_MAX, true, false, "a Beam brightness in its range")
local EMISSION = rangeOf(0, EMISSION_MAX, true, false, "a Beam light emission in its range")
local PAN = rangeOf(0, MAX_PAN_DEG, false, false, "a pan's half in degrees in its range")
local PITCH = rangeOf(-MAX_PITCH_DEG, MAX_PITCH_DEG, true, false, "an elevation in degrees in its range")
local LIGHT_RANGE = rangeOf(0, LIGHT_RANGE_MAX, false, false, "a number of studs in a SpotLight's Range")

local VenueBeams = {}

-- a venue with no Beams: every value today's
VenueBeams.NONE = table.freeze({}) :: Beams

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

-- the pool's image: a non-empty string, else nil (warned when it is anything but a string or nothing)
local function imageOf(v: unknown, id: string, warn: Warner): string?
	if type(v) == "string" then
		return if v ~= "" then v else nil
	end
	if v ~= nil then
		warn("the venue's Beams.PatchImage is not a string; its cones draw no floor pools", id)
	end
	return nil
end

-- the glow's texture: a non-empty string, else nil (warned when it is anything else; absent is only unset)
local function glowTextureOf(v: unknown, id: string, warn: Warner): string?
	if type(v) == "string" and v ~= "" then
		return v
	end
	if v ~= nil then
		warn("the venue's Beams.ConeGlowTexture is not a content id; its heads draw no cones", id)
	end
	return nil
end

function VenueBeams.of(entry: Entry, warn: Warner): Beams
	local beams = entry.Beams
	if beams == nil then
		return VenueBeams.NONE
	end
	local id = entry.Id
	if type(beams) ~= "table" then
		warn("the venue's Beams is not a table; its heads and lasers keep today's limits", id)
		return VenueBeams.NONE
	end
	local raw = beams :: Raw
	-- field v named name checked into r: nil when absent, nil and warned (with what keeps today's) when out of r
	local function field(v: unknown, name: string, r: Range, keeps: string): number?
		if v == nil then
			return nil
		end
		local n = within(v, r)
		if n == nil then
			warn("the venue's Beams." .. name .. " is not " .. r.what .. "; " .. keeps, id)
		end
		return n
	end
	local cones, lasers = "its heads draw no cones", "its lasers keep the room's look"
	local fans = "its lasers run their built fans"
	local uncapped = "its ring heads have no cap"
	local outHigh = field(raw.LaserPitchOutHigh, "LaserPitchOutHigh", PITCH, fans)
	local downHigh = field(raw.LaserPitchDownHigh, "LaserPitchDownHigh", PITCH, fans)
	local inHigh = field(raw.LaserPitchInHigh, "LaserPitchInHigh", PITCH, fans)
	local curve = field(raw.LaserPitchCurve, "LaserPitchCurve", POSITIVE, fans)
	local tilt = field(raw.HeadTiltMax, "HeadTiltMax", TILT, "its heads keep today's tilt cap")
	return table.freeze({
		headRange = field(raw.HeadRange, "HeadRange", POSITIVE, "its heads keep today's reach"),
		headTiltMax = if tilt ~= nil then math.rad(tilt) - QUARTER else nil,
		laserRange = field(raw.LaserRange, "LaserRange", POSITIVE, "its lasers keep today's reach"),
		headAngle = field(raw.HeadAngle, "HeadAngle", ANGLE, cones),
		headLitShare = field(raw.HeadLitShare, "HeadLitShare", SHARE, uncapped),
		headRestStepBeats = field(raw.HeadRestStepBeats, "HeadRestStepBeats", WHOLE, uncapped),
		headRestGroups = field(raw.HeadRestGroups, "HeadRestGroups", WHOLE, uncapped),
		headRestFade = field(raw.HeadRestFade, "HeadRestFade", POSITIVE, uncapped),
		coneBeams = field(raw.ConeBeams, "ConeBeams", COUNT, cones),
		coneReach = field(raw.ConeReach, "ConeReach", POSITIVE, cones),
		coneRefresh = field(raw.ConeRefresh, "ConeRefresh", POSITIVE, cones),
		coneStep = field(raw.ConeStep, "ConeStep", POSITIVE, cones),
		coneBrightness = field(raw.ConeBrightness, "ConeBrightness", BRIGHTNESS, cones),
		coneCoreT = field(raw.ConeCoreT, "ConeCoreT", UNIT, cones),
		coneGlowT = field(raw.ConeGlowT, "ConeGlowT", UNIT, cones),
		coneGlowWidth = field(raw.ConeGlowWidth, "ConeGlowWidth", SCALE, cones),
		coneRestT = field(raw.ConeRestT, "ConeRestT", UNIT, cones),
		conePeakT = field(raw.ConePeakT, "ConePeakT", UNIT, cones),
		coneRestLevel = field(raw.ConeRestLevel, "ConeRestLevel", SHARE, cones),
		coneFadePower = field(raw.ConeFadePower, "ConeFadePower", POSITIVE, cones),
		coneSegments = field(raw.ConeSegments, "ConeSegments", WHOLE, cones),
		coneWidthCapLength = field(raw.ConeWidthCapLength, "ConeWidthCapLength", POSITIVE, cones),
		coneCloseNear = field(raw.ConeCloseNear, "ConeCloseNear", POSITIVE, cones),
		coneCloseFar = field(raw.ConeCloseFar, "ConeCloseFar", POSITIVE, cones),
		coneCloseMin = field(raw.ConeCloseMin, "ConeCloseMin", SHARE, cones),
		coneCloseSteps = field(raw.ConeCloseSteps, "ConeCloseSteps", WHOLE, cones),
		coneGlowTexture = glowTextureOf(raw.ConeGlowTexture, id, warn),
		patchT = field(raw.PatchT, "PatchT", UNIT, cones),
		patchBrightness = field(raw.PatchBrightness, "PatchBrightness", BRIGHTNESS, cones),
		patchImage = imageOf(raw.PatchImage, id, warn),
		patchHaloScale = field(raw.PatchHaloScale, "PatchHaloScale", SCALE, cones),
		patchLift = field(raw.PatchLift, "PatchLift", POSITIVE, cones),
		patchThick = field(raw.PatchThick, "PatchThick", POSITIVE, cones),
		patchStretchMax = field(raw.PatchStretchMax, "PatchStretchMax", SCALE, cones),
		laserWidth = field(raw.LaserWidth, "LaserWidth", POSITIVE, lasers),
		laserBrightness = field(raw.LaserBrightness, "LaserBrightness", BRIGHTNESS, lasers),
		laserBrightnessColour = field(raw.LaserBrightnessColour, "LaserBrightnessColour", BRIGHTNESS, lasers),
		laserEmission = field(raw.LaserEmission, "LaserEmission", EMISSION, lasers),
		laserReach = field(raw.LaserReach, "LaserReach", POSITIVE, fans),
		laserPanOut = field(raw.LaserPanOut, "LaserPanOut", PAN, fans),
		laserPanIn = field(raw.LaserPanIn, "LaserPanIn", PAN, fans),
		laserPitchOutHigh = outHigh,
		laserPitchDownHigh = downHigh,
		laserPitchInHigh = inHigh,
		laserPitchCurve = curve,
		washRange = field(raw.WashRange, "WashRange", LIGHT_RANGE, "its drum washes keep their built reach"),
	})
end

function VenueBeams.hasCones(beams: Beams): boolean
	return beams.headAngle ~= nil
		and beams.coneBeams ~= nil
		and beams.coneReach ~= nil
		and beams.coneRefresh ~= nil
		and beams.coneStep ~= nil
		and beams.coneBrightness ~= nil
		and beams.coneCoreT ~= nil
		and beams.coneGlowT ~= nil
		and beams.coneGlowWidth ~= nil
		and beams.coneRestT ~= nil
		and beams.conePeakT ~= nil
		and beams.coneRestLevel ~= nil
		and beams.coneFadePower ~= nil
		and beams.coneSegments ~= nil
		and beams.coneWidthCapLength ~= nil
		and beams.coneCloseNear ~= nil
		and beams.coneCloseFar ~= nil
		and beams.coneCloseMin ~= nil
		and beams.coneCloseSteps ~= nil
		and beams.coneGlowTexture ~= nil
		and beams.patchT ~= nil
		and beams.patchBrightness ~= nil
		and beams.patchHaloScale ~= nil
		and beams.patchLift ~= nil
		and beams.patchThick ~= nil
		and beams.patchStretchMax ~= nil
end

function VenueBeams.headCap(beams: Beams): StadiumHeadCap.Values?
	local share, stepBeats, groups, fade =
		beams.headLitShare, beams.headRestStepBeats, beams.headRestGroups, beams.headRestFade
	if share == nil or stepBeats == nil or groups == nil or fade == nil then
		return nil
	end
	return table.freeze({ share = share, stepBeats = stepBeats, groups = groups, fade = fade })
end

-- a class's window in radians from its degrees
local function windowOf(pan: number, high: number, curve: number): LaserScan.Window
	return table.freeze({ pan = math.rad(pan), high = math.rad(high), curve = curve })
end

function VenueBeams.laserScan(beams: Beams): LaserScan.Classes?
	local panOut, panIn = beams.laserPanOut, beams.laserPanIn
	local outHigh, downHigh = beams.laserPitchOutHigh, beams.laserPitchDownHigh
	local inHigh, curve = beams.laserPitchInHigh, beams.laserPitchCurve
	if panOut == nil or panIn == nil or outHigh == nil or downHigh == nil or inHigh == nil or curve == nil then
		return nil
	end
	return table.freeze({
		out = windowOf(panOut, outHigh, curve),
		down = windowOf(panOut, downHigh, curve),
		inward = windowOf(panIn, inHigh, curve),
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
