--!strict
-- ECLIPSE's room builder (brief 41 items 19 to 21, docs/detail-notes/show-control/venues.md section 1, `Room`): the
-- venue values the show's RoomShow takes (VenueTrack.RoomVenue), built from the Plan and Kit values the Build builds
-- from, never from loaded Instances (invariant I02), as EclipseManifest does for the heads. Pure Luau, no Roblox API and
-- no state: the caller passes Plan and Kit in.
--   EclipseRoom.build(plan, kit, warn?) -> VenueTrack.RoomVenue
--     rows        each scene's room row by Show/ShowNames.SceneId, from Kit.ClubLife.Show.Rooms (keyed by SceneId field
--                 name), every string narrowed through Show/RoomNames; a row naming a value RoomNames lacks, or a key
--                 that is no SceneId field name or is BASELINE (answer 19: today's room), is left out, warned
--     semantic    Show.Semantic's EnergyStep and MaxLate, and the accent policy of the rave's Event level (Rave.Levels
--                 .Event: its Accent the base, its DropAccent from each drop to the first phrase start at least
--                 Rave.DropMinBeats after it, the whole room in DropAccent through a peak drop's first
--                 Rave.PeakRedBeats beats), the accents by EclipseRoom.Accents; the renderers paint the frame's own
--                 RaveFrame accent, so this policy shapes the generators' roles only
--     lasers      the two laser units (Plan.CLUB_LASERS, RoomLights.projectors about the halo's centre, Kit.Detail
--                 .LASER_BEAMS rays each, ids RoomLights.Id.Projector .. their place) and Show.Lasers
--     arch        the domains below and Show.Arch
--     events      the emitters (jets: the CO2 nozzles' ids, ClubBlastsLayout.nozzleIds left to right; confetti: the
--                 one confetti box, ClubBlastsNames.Made.Confetti; sparks: none, ECLIPSE has no sparks) and each event
--                 family's params from Show.Events, each burst as long as its renderer's (ClubBlastsConfig's Co2 and
--                 Confetti Seconds; sparks take the jets')
--     flash, flashTolerance  Show.Flash: MaxRate, Window, ClusterWindow, Rank by RoomNames.RoomFamily field name, and
--                 Tolerance
--     beatsPerBar Rave.BarBeats
--     atmosphere(trackKey, clock)  RoomHaze.zones over the Plan and Rave.Haze (the zones RoomHaze.write reads, in its
--                 order), RoomHaze.params of Show.Atmosphere keyed by the track, the bar starts (clock.downbeats) as
--                 the puff beats (Show.Atmosphere.Puffs: an eligible bar start puffs)
--   The domains, in this order:
--     the halo's two rings and the corona, ids HaloShow.RINGS (Outer, Inner, Corona: RaveRigRoom.feed and RaveRigLoop
--       read them by ring), each one sample per Glow part as Club.halo and Club.corona cut them
--       (EclipseRoomGeometry), its origin the plan angle of the first part RigCache sorts (about the mean of both
--       halo rings' parts, RigCache's centre), so sample i is RigCache's segment i; radius RoomLights.domains'
--     the LED wall and the console's LED face (paths, one sample per panel column as Club.ledWall lays them, south to
--       north), the north glass's lines (a path, one sample per line run in Order), the door leak (one sample) and the
--       VIP dance inlay (a path, one sample per tile, Plan.VIP_DANCE_TILES' columns then rows), each radius its
--       middle's plan distance from the halo's centre over the widest ring's mean semi-axis, at most 1. RoomLed and
--       RoomVip write the five to the bus over EclipseRoom.fixtures, each frame through the rig session's RoomBus
--   EclipseRoom.Domain: the five path domains' ids
--   EclipseRoom.fixtures(plan, kit, led) -> Fixtures
--     the map from those domains to the bus's fields, from the same Plan and Kit values (led: the bus's LED names,
--     RaveBus.LED, so no name is retyped here):
--       led.LedWalls  the LED wall (led.Wall) and the console's LED face (led.Face), each its domain's columns (sample i
--                     the panels at Col i, south to north as Club.ledWall lays them) and Club.ledWall's rows over its
--                     height (the wall from the DJ plinth up Plan.SPEAKER_H; the face from its kick up to its glow
--                     strip, Plan.COUNTER_Z less GLOW_W and LED_GAP)
--       led.Glass     the north glass (led.Glass), one column per line run (sample i line Order i), one row
--       led.Leak      the door leak (led.Leak), one column, one row
--       vip           the VIP dance inlay, one level per tile (sample i the Build's i-th DanceTile: Plan.VIP_DANCE_TILES'
--                     columns then rows)
--   EclipseRoom.Accents: the rave's accent names (ClubRave.VIOLET, RED) as the room's accents (A, B)
-- Test: studio/club/tests/show/eclipse_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.EclipseRoom. Mirror of
-- studio/club/client/EclipseRoom.luau.
local ClubBlastsConfig = require("./ClubBlastsConfig")
local ClubBlastsLayout = require("./ClubBlastsLayout")
local ClubBlastsNames = require("./ClubBlastsNames")
local ClubRave = require("./ClubRave")
local Geometry = require("./EclipseRoomGeometry")
local HaloShow = require("./HaloShow")
local RaveBuses = require("./RaveBuses")
local RoomHaze = require("./RoomHaze")
local RoomLed = require("./RoomLed")
local RoomLights = require("./RoomLights")
local RoomNames = require("./Show/RoomNames")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local RoomVip = require("./RoomVip")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local VenueTrack = require("./VenueTrack")

type SceneId = ShowTypes.SceneId
type RoomRow = RoomTypes.RoomRow
type RoomAccent = RoomTypes.RoomAccent
type ArchDomain = RoomTypes.ArchDomain
type EventFamily = RoomTypes.EventFamily
type EventSequence = RoomTypes.EventSequence
type Rect = { number }
type Point = { number }

-- one scene's rows as Kit writes them (Show/RoomNames' values as strings)
export type RowInput = {
	laser: { look: string, relationship: string, periodBeats: number, activeShare: number },
	arch: { field: string, intensity: number, periodBeats: number },
	atmosphere: { preset: string, multiplier: number, responseSeconds: number },
	events: { jets: string, confetti: string, sparks: string },
}
export type EventInput = {
	Cooldown: number,
	Cap: number,
	Sequences: { string },
	Stagger: number,
	MinIntensity: number,
	MaxLate: number,
	Flash: boolean,
	Priority: number,
}

-- the Plan values the room reads
export type PlanInput = RoomHaze.PlanInput & {
	CLUB_LASERS: { Point },
	HALO_OUTER: Rect,
	HALO_INNER: Rect,
	CORONA: Rect,
	CLUB_LED_WALL: Rect,
	DJ_CLUB: Rect,
	GLASS_IN: number,
	FIN_STEP: number,
	CLUB_DOOR: { number },
	CLUB_VIP_DANCE: Rect,
	VIP_DANCE_TILES: { number },
	Z_LOWER: number,
	DJ_PLINTH: number,
	SPEAKER_H: number,
	COUNTER_Z: number,
}

-- the Kit values the room reads
export type KitInput = {
	Detail: Geometry.Detail & {
		LASER_BEAMS: number,
		MULLION: number,
		MULLION_D: number,
		LED_PANEL: number,
		LED_FACE_PANEL: number,
		LED_GAP: number,
		KICK_D: number,
		KICK_H: number,
	},
	ClubLife: {
		Show: {
			Rooms: { [string]: RowInput },
			Lasers: RoomTypes.LaserParams,
			Arch: RoomTypes.ArchParams,
			Atmosphere: RoomHaze.AtmosphereInput,
			Semantic: { EnergyStep: number, MaxLate: number },
			Events: { [string]: EventInput },
			Flash: {
				MaxRate: number,
				Window: number,
				ClusterWindow: number,
				Tolerance: number,
				Rank: { [string]: number },
			},
		},
		Rave: RoomHaze.RaveInput & {
			BarBeats: number,
			DropMinBeats: number,
			PeakRedBeats: number,
			Levels: { Event: { Accent: string, DropAccent: string, DropPhrases: number } },
		},
	},
}

-- the bus's fields the room's LED and VIP domains reach (EclipseRoom.fixtures)
export type Fixtures = { led: RoomLed.Groups, vip: RoomVip.Fixture }

-- the LED runs' and the inlay's sample counts and rows, as the Build cuts them
type Counts = {
	wallCols: number,
	wallRows: number,
	faceCols: number,
	faceRows: number,
	lines: number,
	tiles: number,
}

local MODULE = "EclipseRoom"

local EclipseRoom = {}

EclipseRoom.Domain = table.freeze({
	LedWall = "led_wall",
	LedFace = "led_face",
	Glass = "glass_lines",
	Leak = "door_leak",
	Vip = "vip_dance",
})

local ACCENTS: { [string]: RoomAccent } = {
	[ClubRave.VIOLET] = RoomNames.Accent.AccentA,
	[ClubRave.RED] = RoomNames.Accent.AccentB,
}
EclipseRoom.Accents = table.freeze(ACCENTS)

-- each Show/RoomNames table's values as a map from each value to itself, to narrow Kit's strings (each cloned under its
-- union first: a frozen record's values iterate untyped)
local LOOKS: { [string]: RoomTypes.LaserLook } = {}
for _, v: RoomTypes.LaserLook in table.clone(RoomNames.LaserLook) :: { [string]: RoomTypes.LaserLook } do
	LOOKS[v] = v
end
local RELATIONSHIPS: { [string]: RoomTypes.Relationship } = {}
for _, v: RoomTypes.Relationship in table.clone(RoomNames.Relationship) :: { [string]: RoomTypes.Relationship } do
	RELATIONSHIPS[v] = v
end
local FIELDS: { [string]: RoomTypes.ArchField } = {}
for _, v: RoomTypes.ArchField in table.clone(RoomNames.ArchField) :: { [string]: RoomTypes.ArchField } do
	FIELDS[v] = v
end
local PRESETS: { [string]: RoomTypes.AtmospherePreset } = {}
for _, v: RoomTypes.AtmospherePreset in
	table.clone(RoomNames.AtmospherePreset) :: { [string]: RoomTypes.AtmospherePreset }
do
	PRESETS[v] = v
end
local PERMISSIONS: { [string]: RoomTypes.EventPermission } = {}
for _, v: RoomTypes.EventPermission in table.clone(RoomNames.EventPermission) :: { [string]: RoomTypes.EventPermission } do
	PERMISSIONS[v] = v
end
local SEQUENCES: { [string]: EventSequence } = {}
for _, v: EventSequence in table.clone(RoomNames.EventSequence) :: { [string]: EventSequence } do
	SEQUENCES[v] = v
end
local SCENES: { [string]: SceneId } = table.clone(ShowNames.SceneId)
local FAMILIES: { [string]: RoomTypes.RoomFamily } = table.clone(RoomNames.RoomFamily)
local EVENT_FAMILIES: { [string]: EventFamily } = table.clone(RoomNames.EventFamily)

type Warn = (message: string) -> ()

-- one Kit row as a RoomRow, nil when it names a value RoomNames lacks
local function rowOf(r: RowInput): RoomRow?
	local l, a, at, e = r.laser, r.arch, r.atmosphere, r.events
	local look: RoomTypes.LaserLook? = LOOKS[l.look]
	local rel: RoomTypes.Relationship? = RELATIONSHIPS[l.relationship]
	local field: RoomTypes.ArchField? = FIELDS[a.field]
	local preset: RoomTypes.AtmospherePreset? = PRESETS[at.preset]
	local jets: RoomTypes.EventPermission? = PERMISSIONS[e.jets]
	local confetti: RoomTypes.EventPermission? = PERMISSIONS[e.confetti]
	local sparks: RoomTypes.EventPermission? = PERMISSIONS[e.sparks]
	if
		look == nil
		or rel == nil
		or field == nil
		or preset == nil
		or jets == nil
		or confetti == nil
		or sparks == nil
	then
		return nil
	end
	return {
		laser = { look = look, relationship = rel, periodBeats = l.periodBeats, activeShare = l.activeShare },
		arch = { field = field, intensity = a.intensity, periodBeats = a.periodBeats },
		atmosphere = { preset = preset, multiplier = at.multiplier, responseSeconds = at.responseSeconds },
		events = { jets = jets, confetti = confetti, sparks = sparks },
	}
end

local function rowsOf(rooms: { [string]: RowInput }, warn: Warn): { [SceneId]: RoomRow }
	local out: { [SceneId]: RoomRow } = {}
	for name, r in rooms do
		local scene: SceneId? = SCENES[name]
		local row = if scene ~= nil and scene ~= ShowNames.SceneId.Baseline then rowOf(r) else nil
		if scene ~= nil and row ~= nil then
			out[scene] = row
		else
			warn(
				MODULE
					.. ": a room row is no scene's, BASELINE's, or names a value Show/RoomNames lacks; left out: "
					.. name
			)
		end
	end
	return out
end

local function semanticOf(kit: KitInput, warn: Warn): RoomTypes.SemanticParams
	local rave, s = kit.ClubLife.Rave, kit.ClubLife.Show.Semantic
	local level = rave.Levels.Event
	local base: RoomAccent? = ACCENTS[level.Accent]
	local drop: RoomAccent? = ACCENTS[level.DropAccent]
	if level.DropPhrases ~= 1 then
		warn(MODULE .. ": the Event level's DropPhrases isn't 1; the room's drop accent holds one phrase")
	end
	if base == nil or drop == nil then
		warn(MODULE .. ": the Event level's accents aren't the rave's; the room's semantic stream has no accent")
		return { energyStep = s.EnergyStep, maxLate = s.MaxLate }
	end
	return {
		energyStep = s.EnergyStep,
		maxLate = s.MaxLate,
		accent = {
			base = base,
			drop = drop,
			dropMinBeats = rave.DropMinBeats,
			peakAllBeats = rave.PeakRedBeats,
			peakAll = drop,
		},
	}
end

-- the halo's rings and the corona as ring domains, with the halo's centre and the widest ring's mean semi-axis
local function ringDomains(plan: PlanInput, kit: KitInput): ({ ArchDomain }, Point, number)
	local d = kit.Detail
	local ovals = { plan.HALO_OUTER, plan.HALO_INNER, plan.CORONA }
	local glows =
		{ Geometry.haloGlows(ovals[1], d), Geometry.haloGlows(ovals[2], d), Geometry.coronaGlows(ovals[3], d) }
	local halo = table.clone(glows[1])
	table.move(glows[2], 1, #glows[2], #halo + 1, halo)
	local cx, cy = Geometry.centre(halo)
	local rings: { RoomLights.Ring } = {}
	local widest = 0
	for k, name in HaloShow.RINGS do
		local r = Geometry.ring(glows[k], cx, cy)
		table.insert(rings, { id = name, oval = ovals[k], count = r.count, origin = r.origin })
		widest = math.max(widest, (ovals[k][3] + ovals[k][4]) / 2)
	end
	return RoomLights.domains(rings), { cx, cy }, widest
end

-- a path domain of count samples whose middle is at plan (x, y)
local function path(id: string, count: number, x: number, y: number, centre: Point, widest: number): ArchDomain
	local dist = math.sqrt((x - centre[1]) ^ 2 + (y - centre[2]) ^ 2)
	return {
		id = id,
		topology = RoomNames.DomainTopology.Path,
		sampleCount = count,
		origin = 0,
		direction = 1,
		radius = if widest > 0 then math.min(1, dist / widest) else 1,
	}
end

-- the north glass's run: from the club's west wall to the east glass's mullions (Build/init.luau's GlassLines)
local function glassRun(plan: PlanInput, kit: KitInput): (number, number)
	return plan.INT_X + plan.INT_WALL, plan.PLATE - (plan.GLASS_IN + kit.Detail.MULLION_D / 2)
end

-- the LED face's span along the console (Build/init.luau's LedFace: in from its kick at each end)
local function faceSpan(plan: PlanInput, kit: KitInput): (number, number)
	local console, d = plan.DJ_CLUB, kit.Detail
	return console[2] + d.KICK_D, console[4] - d.KICK_D
end

local function countsOf(plan: PlanInput, kit: KitInput): Counts
	local d, lw = kit.Detail, plan.CLUB_LED_WALL
	local f0, f1 = faceSpan(plan, kit)
	local g0, g1 = glassRun(plan, kit)
	-- the heights as Build/init.luau's LedWall and LedFace give Club.ledWall: the DJ plinth's top, the console's top
	local zP = plan.Z_LOWER + plan.DJ_PLINTH
	local zConsole = zP + plan.COUNTER_Z
	local tiles = plan.VIP_DANCE_TILES
	return {
		wallCols = Geometry.columns(lw[2], lw[4], d.LED_PANEL, d.MULLION),
		wallRows = Geometry.columns(zP, zP + plan.SPEAKER_H, d.LED_PANEL, d.MULLION),
		faceCols = Geometry.columns(f0, f1, d.LED_FACE_PANEL, d.MULLION),
		faceRows = Geometry.columns(zP + d.KICK_H, zConsole - d.GLOW_W - d.LED_GAP, d.LED_FACE_PANEL, d.MULLION),
		lines = Geometry.glassLines(g0, g1, plan.GLASS_IN, plan.FIN_STEP),
		tiles = tiles[1] * tiles[2],
	}
end

local function domainsOf(plan: PlanInput, kit: KitInput): { ArchDomain }
	local D, n = EclipseRoom.Domain, countsOf(plan, kit)
	local out, centre, widest = ringDomains(plan, kit)
	local lw, console = plan.CLUB_LED_WALL, plan.DJ_CLUB
	table.insert(out, path(D.LedWall, n.wallCols, (lw[1] + lw[3]) / 2, (lw[2] + lw[4]) / 2, centre, widest))
	local f0, f1 = faceSpan(plan, kit)
	table.insert(out, path(D.LedFace, n.faceCols, console[1], (f0 + f1) / 2, centre, widest))
	local g0, g1 = glassRun(plan, kit)
	table.insert(out, path(D.Glass, n.lines, (g0 + g1) / 2, plan.PLATE - plan.GLASS_IN, centre, widest))
	local door = plan.CLUB_DOOR
	table.insert(out, path(D.Leak, 1, plan.INT_X, (door[1] + door[2]) / 2, centre, widest))
	local v = plan.CLUB_VIP_DANCE
	table.insert(out, path(D.Vip, n.tiles, (v[1] + v[3]) / 2, (v[2] + v[4]) / 2, centre, widest))
	return out
end

function EclipseRoom.fixtures(plan: PlanInput, kit: KitInput, led: RaveBuses.LedGroups): Fixtures
	local D, n = EclipseRoom.Domain, countsOf(plan, kit)
	return {
		led = {
			LedWalls = {
				{ domainId = D.LedWall, key = led.Wall, cols = n.wallCols, rows = n.wallRows },
				{ domainId = D.LedFace, key = led.Face, cols = n.faceCols, rows = n.faceRows },
			},
			Glass = { { domainId = D.Glass, key = led.Glass, cols = n.lines, rows = 1 } },
			Leak = { { domainId = D.Leak, key = led.Leak, cols = 1, rows = 1 } },
		},
		vip = { domainId = D.Vip, count = n.tiles },
	}
end

-- one family's params, nil when a sequence names a value RoomNames lacks
local function familyOf(e: EventInput, duration: number): RoomTypes.EventFamilyParams?
	local sequences: { EventSequence } = {}
	for _, name in e.Sequences do
		local s: EventSequence? = SEQUENCES[name]
		if s == nil then
			return nil
		end
		table.insert(sequences, s)
	end
	return {
		cooldown = e.Cooldown,
		cap = e.Cap,
		sequences = sequences,
		stagger = e.Stagger,
		duration = duration,
		minIntensity = e.MinIntensity,
		maxLate = e.MaxLate,
		flash = e.Flash,
		priority = e.Priority,
	}
end

local function eventsOf(kit: KitInput, warn: Warn): RoomShow.EventConfig
	local F = RoomNames.EventFamily
	local co2, confetti = ClubBlastsConfig.Co2, ClubBlastsConfig.Confetti
	local seconds: { [EventFamily]: number } =
		{ [F.Jets] = co2.Seconds, [F.Confetti] = confetti.Seconds, [F.Sparks] = co2.Seconds }
	local params: RoomTypes.EventParams = {}
	for name, e in kit.ClubLife.Show.Events do
		local family: EventFamily? = EVENT_FAMILIES[name]
		local duration = if family ~= nil then seconds[family] else nil
		local p = if duration ~= nil then familyOf(e, duration) else nil
		if family ~= nil and p ~= nil then
			params[family] = p
		else
			warn(MODULE .. ": an event family's values name no event-row family or sequence; left out: " .. name)
		end
	end
	return {
		emitters = {
			[F.Jets] = ClubBlastsLayout.nozzleIds(ClubBlastsNames.Made.NozzlePrefix, co2),
			[F.Confetti] = { ClubBlastsNames.Made.Confetti },
		},
		params = params,
	}
end

local function flashOf(kit: KitInput): RoomTypes.FlashParams
	local f = kit.ClubLife.Show.Flash
	local rank: RoomTypes.FlashRank = {}
	for name: string, family: RoomTypes.RoomFamily in FAMILIES do
		local r = f.Rank[name]
		if r ~= nil then
			rank[family] = r
		end
	end
	return { maxRate = f.MaxRate, window = f.Window, clusterWindow = f.ClusterWindow, rank = rank }
end

local function noWarn(_message: string) end

function EclipseRoom.build(plan: PlanInput, kit: KitInput, warn: Warn?): VenueTrack.RoomVenue
	local say: Warn = if warn ~= nil then warn else noWarn
	local show = kit.ClubLife.Show
	local zones = RoomHaze.zones(plan, kit.ClubLife.Rave.Haze)
	local atmosphere = show.Atmosphere
	return {
		rows = rowsOf(show.Rooms, say),
		semantic = semanticOf(kit, say),
		lasers = {
			projectors = RoomLights.projectors(plan.CLUB_LASERS, plan.HALO_OUTER, kit.Detail.LASER_BEAMS),
			params = show.Lasers,
		},
		arch = { domains = domainsOf(plan, kit), params = show.Arch },
		events = eventsOf(kit, say),
		flash = flashOf(kit),
		flashTolerance = show.Flash.Tolerance,
		beatsPerBar = kit.ClubLife.Rave.BarBeats,
		atmosphere = function(trackKey: string, clock: RoomTypes.BeatClock): RoomShow.AtmosphereConfig
			return { zones = zones, params = RoomHaze.params(atmosphere, trackKey), puffBeats = clock.downbeats }
		end,
	}
end

return table.freeze(EclipseRoom)
