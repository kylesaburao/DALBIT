--!strict
-- ECLIPSE's room builder (brief 41 items 19 to 21, docs/detail-notes/show-control/venues.md section 1, `Room`): the
-- venue values the show's RoomShow takes (VenueTrack.RoomVenue), built from the Plan and Kit values the Build builds
-- from, never from loaded Instances (invariant I02), as EclipseManifest does for the heads. Pure Luau, no Roblox API and
-- no state: the caller passes Plan and Kit in.
--   EclipseRoom.build(plan, kit, warn?) -> VenueTrack.RoomVenue
--     RoomSettings.room over Kit (the rows, semantic, flash, beats a bar, the lasers', architecture's, events' and
--     atmosphere's params: ECLIPSE's settings, which every venue's room shares) and ECLIPSE's own records:
--     projectors  the two laser units (Plan.CLUB_LASERS, RoomLights.projectors about the halo's centre, Kit.Detail
--                 .LASER_BEAMS rays each, ids RoomLights.Id.Projector .. their place); none while the laser engine
--                 draws ECLIPSE's lasers (below), so the room's laser rows draw nothing
--     laserHost   while the engine takes ECLIPSE's lasers over (LaserVenueInput.eclipseLive of the venue's Rig, Kit
--                 .ShowVenues[EclipseShowNames.Venue]: brief 51 item 83, brief 55 item 5), its engine: LaserHost over
--                 LaserVenueInput.eclipse of the plan and Kit, whose onsets the room's flash plan takes (VenueTrack) and
--                 whose frames RigClub renders; prepared on first use. A plan with no laser anchors builds none, warned.
--                 Not live, none: ECLIPSE keeps today's laser looks
--     domains     the domains below
--     emitters    jets: the CO2 nozzles' ids, ClubBlastsLayout.nozzleIds left to right; confetti: the one confetti box,
--                 ClubBlastsNames.Made.Confetti; sparks: none, ECLIPSE has no sparks
--     zones       RoomHaze.zones over the Plan and Rave.Haze (the zones RoomHaze.write reads, in its order)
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
--   EclipseRoom.Accents: RoomSettings.Accents (the rave's accent names as the room's accents)
-- Test: studio/club/tests/show/eclipse_room.luau. ModuleScript at ReplicatedStorage.DalbitClub.EclipseRoom. Mirror of
-- studio/club/client/EclipseRoom.luau.
local ClubBlastsConfig = require("./ClubBlastsConfig")
local ClubBlastsLayout = require("./ClubBlastsLayout")
local ClubBlastsNames = require("./ClubBlastsNames")
local Geometry = require("./EclipseRoomGeometry")
local ClubWarn = require("./ClubWarn")
local EclipseShowNames = require("./EclipseShowNames")
local HaloShow = require("./HaloShow")
local LaserHost = require("./Show/Laser/LaserHost")
local LaserVenueInput = require("./Show/Laser/LaserVenueInput")
local RaveBuses = require("./RaveBuses")
local RoomHaze = require("./RoomHaze")
local RoomLed = require("./RoomLed")
local RoomLights = require("./RoomLights")
local RoomNames = require("./Show/RoomNames")
local RoomSettings = require("./RoomSettings")
local RoomTypes = require("./Show/RoomTypes")
local RoomVip = require("./RoomVip")
local VenueTrack = require("./VenueTrack")
local RigTypes = require("./RigTypes")

local MODULE = "EclipseRoom"

type ArchDomain = RoomTypes.ArchDomain
type Rect = { number }
type Point = { number }

export type RowInput = RoomSettings.RowInput
export type EventInput = RoomSettings.EventInput

-- the Plan values the room reads
export type PlanInput = RoomHaze.PlanInput & RigTypes.EclipsePlan & {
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
export type KitInput = LaserVenueInput.Kit & {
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
		Show: RoomSettings.ShowInput,
		Rave: RoomHaze.RaveInput & RoomSettings.RaveInput,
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

local EclipseRoom = {}

EclipseRoom.Domain = table.freeze({
	LedWall = "led_wall",
	LedFace = "led_face",
	Glass = "glass_lines",
	Leak = "door_leak",
	Vip = "vip_dance",
})

EclipseRoom.Accents = RoomSettings.Accents

type Warn = RoomSettings.Warn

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

local function noWarn(_message: string) end

-- the venue's laser engine while it takes ECLIPSE's lasers over, nil otherwise (the header's laserHost)
local function hostOf(plan: PlanInput, kit: KitInput, say: Warn): LaserHost.Host?
	local venue = kit.ShowVenues[EclipseShowNames.Venue]
	if venue == nil or not LaserVenueInput.eclipseLive(venue.Rig, kit.LaserRigNames) then
		return nil
	end
	local warnOnce = ClubWarn.new(MODULE, say)
	local input = LaserVenueInput.eclipse(plan, kit, EclipseShowNames.Venue, warnOnce)
	if input == nil then
		warnOnce("the engine takes ECLIPSE's lasers over, but the plan has no laser anchors; they stay dark")
		return nil
	end
	return LaserHost.new(input, kit, warnOnce)
end

function EclipseRoom.build(plan: PlanInput, kit: KitInput, warn: Warn?): VenueTrack.RoomVenue
	local say: Warn = if warn ~= nil then warn else noWarn
	local co2 = ClubBlastsConfig.Co2
	local F = RoomNames.EventFamily
	local host = hostOf(plan, kit, say)
	local room = RoomSettings.room(kit, say, {
		projectors = if host ~= nil
			then {}
			else RoomLights.projectors(plan.CLUB_LASERS, plan.HALO_OUTER, kit.Detail.LASER_BEAMS),
		domains = domainsOf(plan, kit),
		emitters = {
			[F.Jets] = ClubBlastsLayout.nozzleIds(ClubBlastsNames.Made.NozzlePrefix, co2),
			[F.Confetti] = { ClubBlastsNames.Made.Confetti },
		},
		zones = RoomHaze.zones(plan, kit.ClubLife.Rave.Haze),
	})
	room.laserHost = host
	return room
end

return table.freeze(EclipseRoom)
