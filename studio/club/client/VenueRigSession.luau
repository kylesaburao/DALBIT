--!strict
-- A show rig's session for a rig with no ClubRig script (brief 42 answers 143 and 144: the Seoul stadium's), on each
-- client: RaveRig's runner starts it in place of RaveRigSession for such a rig, with the same start, idle and stop
-- shape (RaveRigSession.Session). There is no ClubRig handshake: the venue's show session alone drives the rig, rendered
-- by StadiumRig, and the session is the venue bus's one writer: the heads' BASELINE levels (VenueHeadLevels) and the room's
-- strobe, wash, LED and VIP fields (RoomBus, the writer path ECLIPSE's session runs too). The strips read the bus's led,
-- the session's colours its wash and the bars' strobe lights its strobe; nothing on the stadium reads its vip.
--   VenueRigSession.start(deps) -> RaveRigSession.Session
--     deps.rig      the rig model (tagged VenueNames.Tag.Rig; its fixture models stream in with it)
--     deps.venueId  the rig's venue id (a Kit.ShowVenues key); deps.venue its entry
--     deps.show     the venue's show session (RaveRigVenue.start's handle: its manifest, session, stepper and comfort)
--     deps.bus      the venue's bus (RaveBuses.of its id), the one RaveRigVenue's heads' BASELINE light reads: this
--                   session alone writes its head levels and whites and its room fields (no ClubRig reads it, so it
--                   stays inactive)
--     deps.track    the music player's attribute naming the playing Kit.Sound.Assets key (SoundNames.Attr.Track)
--     deps.warn     Roblox's warn
--     A session that runs warns once at its start of any family the stadium doesn't turn into light (RigFamilies.check
--     over RigFamilies.Stadium).
--     The session is the venue's VenueShows entry while it runs (set at start, cleared at stop). The music is the
--     venue's placed player: the AudioPlayer tagged Kit.Sound.PlacedTag whose Kit.Sound.PlacedZoneAttribute is the
--     venue's Zone (the tagged ones present and those added; dropped when untagged). Each RenderStepped frame: the
--     comfort record (deps.show.comfort) takes the local player's reduce motion (Kit.House.ReduceMotion) and the
--     venue's Show.Flash.MaxRate; the frame's input is set (VenueStep.begin: the player's track, its TimePosition and
--     TimeLength, whether it jumped by VenueStep.jumped at the venue's Rave.NominalBeat, the venue having no beat
--     clock, and the forced scene: the rig model's attribute named the venue's Show.ForceScene, for a Play check, set
--     locally on a client and read every frame, EclipseShow.sceneId of it, a value naming no scene warned once and playing
--     the plan, cleared the plan); the heads' BASELINE levels go on the bus (VenueHeadLevels.write: the track, its
--     TimePosition, the last session frame's energy as the swell, the player's reduce motion as calm, the venue's own event: VenueEvent); the session
--     steps once (VenueStep.frame); the bus's room fields take the frame (RoomBus.write, over the venue's Show.Families with
--     the families RigFamilies.Stadium lists absent off (RigFamilies.present), its Show.Arch and deps.show.fixtures, at
--     Normal under the player's reduce motion, else the heads' level, Club with none); the session's colours take the frame's accent, that wash and whether the
--     level's lasers take the accent (VenueColours.frame, VenueHeadLevels.lasersTakeAccent; true with no levels) and the
--     frame's hits (VenueColours.hits: the room's laser frames and strobe strength; none under a staff cue), and
--     StadiumRig renders the frame in them, the heads at the level's FlashBoost on a flash (VenueHeadLevels.flashBoost); then the LED strips and bars, and the washes and cabinets (below); then the
--     rig model's Swell (ClubNames.Signal.Swell, as ClubRig's: the DANCE disc's breath reads it): the frame's energy
--     as a level (VenueLevel.step) over Kit.Detail.HALO_SWELL_TAU. With no music
--     player the rig rests dark, its head levels and room fields cleared, its Swell unset and the strips, bars, reveals, washes
--     and cabinets as built, warned once. The head levels run on ECLIPSE's published rave values (ClubRave.params of
--     Kit.ClubLife.Client, Kit's publishing of Kit.ClubLife.Rave), the venue's hard list (Kit.Sound.Party of its
--     Lists.Hard), Kit.ClubLife.Tempo, the heads' cue list of the venue's Show.Cues (RaveShow.trackCues) and its
--     Show.Flash.MaxRate; a venue whose Rave isn't Kit.ClubLife.Rave (published values of its own don't exist) or
--     whose values don't parse warns once and its heads' BASELINE stays dark. The venue's Beams are read once at start
--     (VenueBeams.of, a bad value warned once). Colours, ECLIPSE's: white Kit.LightColorLed, blue Kit.LightColorBlue,
--     each room accent's by RoomSettings.Accents (violet Kit.LightColorUv, red Kit.ClubLife.Rave.RedLight). Values: the
--     heads' light Kit.Light.ClubHead's Brightness, its beams' Kit.Detail.BEAM_T and BEAM_GLOW_T, its lens's and Display's dim
--     Kit.Detail.LED_DIM, its SpotLight Angle the Beams' headAngle
--     (nil: the built one); with every cone value set (VenueBeams.hasCones) the drawn cones and floor patches
--     (StadiumCones, from the Beams' cone and patch values and the plan floor's world height, Root.z +
--     Production.Spots.Floor.Z of the venue's plan module) stand in for the built beams, and a plan that is missing or
--     has no floor warns once and draws no cones; the lasers' the venue's
--     Show.RoomClub (LaserT, LaserBrightness, LaserWidth), the width times the Beams' laserWidth,
--     the brightness the Beams' laserBrightness, a coloured beam's its laserBrightnessColour (nil: the same), the lens's dim
--     Kit.Detail.LED_DIM and
--     LightEmission its laserEmission where set (nil: the room's, the
--     built emission), a still beam's casts and its written lengths on the Beams' coneRefresh and coneStep, its scan and
--     longest length the Beams' VenueBeams.laserScan and laserReach (LaserFan); every level in Kit.Detail.BEAM_FADE_STEPS
--     steps. At Rave and Event (VenueHeadLevels.level, each frame before the render) the lasers take the venue's
--     Rave.Levels' LaserT, LaserWidth (times the Beams' laserWidth) and SweepScale (LaserFan.looks, ECLIPSE's span from
--     Kit.Detail.LASER_FAN and LASER_SWEEP); their two brightnesses stay the Beams'.
--     On a BASELINE phrase the lasers show ECLIPSE's look for the level (StadiumBaseLasers.step, in place of the room's
--     frames, on ECLIPSE's published rave values, the room's projectors and the heads' State): its ease Kit.Detail.LASER_FADE
--     and the flash gap, its Club sweep Kit.Detail's LASER_FAN, LASER_SWEEP, LASER_PERIOD, LASER_TILT_PERIOD, HEAD_SPREAD_MIN
--     and DROP_TIME, Show.RoomClub's SweepScale and ClubLife's CueLead. None with no head levels or with the venue's
--     Show.Families.Lasers off, and none shows under reduce motion or a dark cue.
--     The venue's plan is the module the entry's Plan names in ReplicatedStorage's shared folder (PlaceNames.Shared,
--     found once at start by VenuePlans.find, as the runner finds it); the cones, the haze and StadiumRig's lasers' stops
--     share it, the stops with the sky's DryZone (ReplicatedStorage.DalbitSky, found with no yield): either missing
--     warns once and the casts run with no limit.
--     The bowl's haze (StadiumHaze) starts with the rig: its values the venue entry's Haze (StadiumHaze.Values). Each frame it eases toward the session frame's energy
--     (StadiumHaze.write after VenueColours.frame, so its colour is this frame's wash, toned by the venue's Rave.Haze.Tone), and with no music toward thin (energy nil) in its own colour. An entry
--     with no Haze, a Haze that isn't a table, no Plan, or a Plan module that isn't there or fails to load warns once
--     with the reason and runs no haze; the rig runs as without it.
--     The stadium's CO2 jets, fog and confetti (StadiumBlasts) start with the rig too, each frame's after VenueColours.frame
--     (StadiumBlasts.frame) and with no music StadiumBlasts.idle; an entry with no Blasts warns once and runs none.
--     The staff's LIGHTS cues (StadiumLightsCues, its sweep over the handle's room's projectors) step each frame after
--     VenueStep.frame, on top of it: the session still steps and the haze, blasts and wash still run. A dark cue holds the
--     heads, cones and lasers dark (StadiumRig.render's over), the strips and bars at dark, the bars' strobe lights off and
--     the washes and cabinets as built; a strips cue shows them full or dark in place of the bus's levels and the wall's
--     pattern; a held cue (STROBE BURST) leaves the heads, cones, lasers, washes and cabinets as they stand, so the strips'
--     gate, which the bars' strobe lights share, is the only flash in the stadium, with no recompile of the room; a sweep's
--     laser frames replace the room's. With no music the cue is cleared, and the session's stop stops it.
--     The LED bars' strobe lights (StadiumStrobes over deps.show.fixtures' bars; no bars warned, none bound): each frame after
--     the strips, on the bus's strobe, or a staff cue's lit in its place (StadiumStrobes.lit). Off with no music.
--     The LED strips and bars, with the venue's Show.Families.LedWalls true (else, or with no deps.show.fixtures, warned,
--     they stay as built): StadiumStrips over deps.show.fixtures' led and bars, the plan's platform reveals and the rings'
--     underside lines. Each frame StadiumStrips.write: the bus's led levels, the colours' stripTint, the music's TimePosition, steady under reduce
--     motion (there at time 0, the level bars' pattern, whose every 1-row panel holds LedPeak), and the level: the frame's
--     energy over its running peak for the track, eased over Kit.Detail.LED_SMOOTH (VenueLevel.step), lifted on each hit
--     (VenueLevel.hit: each accepted strobe where there's a room row, each beat of the heads' grid on BASELINE, at most
--     Show.Flash.MaxRate a second, eased off over Kit.Detail.LED_SMOOTH; StadiumStrips.write). The washes and cabinets keep
--     the level unlifted. The look is
--     ECLIPSE's: Kit.Detail LED_DIM, LED_MODE, LED_WAVE, LED_BASE, LED_PEAK and LED_KNEE, and Kit.Light.ClubLedWall's
--     Brightness for a wall's light (these have none). The colour: each panel tints toward frame.accent's colour (the rig's
--     accents, as the heads' and lasers') in the venue's Rave.ColorSteps, on BASELINE and under reduce motion too, and shows
--     Kit.LightColorLed on a hit (VenueColours.stripTint), the built colour with no room.
--     The drum washes, haze cabinets and sensor and monitor lenses (StadiumFixtures, the first two's keys SeoulRoom.keys of the
--     plan; all warned and left as built with no plan): each frame after the strips, on the session's colours' wash, that
--     level, calm the reduce motion; StadiumFixtures.dark with no music and under a dark cue.
--     The DJ front lights on the platform's counters (StadiumDjLights), on the heads' levels, on the scope.
--     The glowsticks' wash: each frame after VenueColours.frame the colours' wash goes on the venue's Configuration
--     (VenueStickWash, for StickColor), held with no music, cleared at stop.
--     With no show session (deps.show nil: the venue's heads off or its manifest missing) it warns and runs nothing
--     (RaveRigSession.idle)
--   RaveRigSession.stop(session) stops it: its connections off, the cones and the haze destroyed (its Scope cleaned:
--     StadiumRig.close, StadiumHaze.stop, StadiumStrips' watches), the rig back as built (StadiumRig.rest,
--     StadiumStrips.rest, StadiumStrobes.rest, StadiumFixtures.rest), its Swell unset and the bus's head levels and room fields cleared
-- State: each session's own; the module holds none. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.VenueRigSession. Mirror of studio/club/client/VenueRigSession.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render.luau (its header has the sources).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubNames = require("./ClubNames")
local ClubRave = require("./ClubRave")
local EclipseShow = require("./EclipseShow")
local RaveRigSession = require("./RaveRigSession")
local RaveShow = require("./RaveShow")
local RaveRigVenue = require("./RaveRigVenue")
local RoomBus = require("./RoomBus")
local RoomSettings = require("./RoomSettings")
local RigFamilies = require("./RigFamilies")
local RigWatch = require("./RigWatch")
local SeoulRoom = require("./SeoulRoom")
local LaserFan = require("./LaserFan")
local StadiumHeads = require("./StadiumHeads")
local StadiumLightsCues = require("./StadiumLightsCues")
local StadiumBaseLasers = require("./StadiumBaseLasers")
local StadiumBlasts = require("./StadiumBlasts")
local StadiumCones = require("./StadiumCones")
local StadiumDjLights = require("./StadiumDjLights")
local StadiumFixtures = require("./StadiumFixtures")
local StadiumHaze = require("./StadiumHaze")
local StadiumRig = require("./StadiumRig")
local StadiumStrips = require("./StadiumStrips")
local StadiumStrobes = require("./StadiumStrobes")
local VenueBeams = require("./VenueBeams")
local VenueColours = require("./VenueColours")
local VenueEvent = require("./VenueEvent")
local VenueHeadLevels = require("./VenueHeadLevels")
local VenueAt = require("./VenueAt")
local VenueStickWash = require("./VenueStickWash")
local VenueLevel = require("./VenueLevel")
local VenueShow = require("./VenueShow")
local VenueShows = require("./VenueShows")
local VenueStep = require("./VenueStep")
local VenuePlans = require("./VenuePlans")
local ClubWarn = require("./ClubWarn")
local ShowTypes = require("./Show/ShowTypes")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyNames = require("../DalbitSky/SkyNames")

-- the sky's dry zone's type from its static path; dryZoneOf finds it by name
type DryZoneModule = typeof(require(ReplicatedStorage.DalbitSky.DryZone))

local MODULE = "VenueRigSession"
local SWELL = ClubNames.Signal.Swell
-- the song time the strips stand at under reduce motion: the level bars' pattern, every 1-row panel full
local STILL_TIME = 0
-- the strips' share of their tint while there is a room: all of it
local TINT_FULL = 1
-- the strobe strength with no room or under a staff cue: no flash
local NO_FLASH = 0

type Session = RaveRigSession.Session
type Venue = RaveRigSession.Venue
export type Deps = {
	rig: Model,
	venueId: string,
	venue: Venue,
	show: RaveRigVenue.Handle?,
	bus: ClubRave.Bus,
	track: string,
	warn: (message: string) -> (),
}
-- the venue entry fields the plan lookup and the haze read (a Kit.ShowVenues entry; only the stadium's has a Haze and a
-- Plan)
type HazeEntry = { Id: string, Plan: string?, Haze: unknown? }
-- the fields of a venue's plan module the cones read, each checked as it is read
type FloorPlan = { Root: { z: number }?, Production: { Spots: { Floor: { Z: number }? }? }? }

local VenueRigSession = {}

-- the Workspace folders of every NPC body the venue's rays can meet: the house's, ECLIPSE's and the streets' (DJs walk
-- in their venue's crowd folder), and this venue's
local function bodiesOf(venue: Venue): { string }
	local bodies = table.clone(Kit.Npc.BodyFolders)
	table.insert(bodies, venue.Names.Crowd)
	return bodies
end

-- the venue's cone values, or nil when any is unset (VenueBeams.hasCones: the venue draws no cones) or the plan gives
-- no floor (start warns it)
local function conesOf(b: VenueBeams.Beams, floorY: number?): StadiumCones.Values?
	if not VenueBeams.hasCones(b) or floorY == nil then
		return nil
	end
	local angle, count, reach, refresh, step, brightness, coneT =
		b.headAngle, b.coneBeams, b.coneReach, b.coneRefresh, b.coneStep, b.coneBrightness, b.coneT
	local patchT, haloScale, lift, thick, stretchMax =
		b.patchT, b.patchHaloScale, b.patchLift, b.patchThick, b.patchStretchMax
	if
		angle == nil
		or count == nil
		or reach == nil
		or refresh == nil
		or step == nil
		or brightness == nil
		or coneT == nil
		or patchT == nil
		or haloScale == nil
		or lift == nil
		or thick == nil
		or stretchMax == nil
	then
		return nil
	end
	return {
		angle = angle,
		count = count,
		reach = reach,
		refresh = refresh,
		step = step,
		brightness = brightness,
		coneT = coneT,
		patchT = patchT,
		image = b.patchImage,
		haloScale = haloScale,
		lift = lift,
		thick = thick,
		stretchMax = stretchMax,
		floorY = floorY,
	}
end

-- the heads', the lasers' and the cones' values (the header's)
local function values(
	venue: Venue,
	beams: VenueBeams.Beams,
	floorY: number?
): (StadiumHeads.Values, LaserFan.Values, StadiumCones.Values?)
	local head, D, room = Kit.Light.ClubHead, Kit.Detail, venue.Show.RoomClub
	local cones = conesOf(beams, floorY)
	local width, brightness = beams.laserWidth, beams.laserBrightness
	local headValues: StadiumHeads.Values = {
		brightness = head.Brightness,
		coreT = D.BEAM_T,
		glowT = D.BEAM_GLOW_T,
		steps = D.BEAM_FADE_STEPS,
		dim = D.LED_DIM,
		angle = beams.headAngle,
		cones = cones ~= nil,
	}
	local laserValues: LaserFan.Values = {
		laserT = room.LaserT,
		brightness = if brightness ~= nil then brightness else room.LaserBrightness,
		brightnessColour = beams.laserBrightnessColour,
		dim = D.LED_DIM,
		width = if width ~= nil then room.LaserWidth * width else room.LaserWidth,
		steps = D.BEAM_FADE_STEPS,
		emission = beams.laserEmission,
		refresh = beams.coneRefresh,
		step = beams.coneStep,
		scan = VenueBeams.laserScan(beams),
		reach = beams.laserReach,
	}
	local levels = venue.Rave.Levels
	laserValues.looks = LaserFan.looks(
		laserValues,
		{ [ClubRave.RAVE] = levels.Rave, [ClubRave.EVENT] = levels.Event },
		room,
		if width ~= nil then width else 1,
		D.LASER_FAN / 2,
		D.LASER_SWEEP
	)
	return headValues, laserValues, cones
end

-- a colour as the show's Vec3
local function vec(c: Color3): ShowTypes.Vec3
	return { x = c.R, y = c.G, z = c.B }
end

-- each room accent's colour, ECLIPSE's (the header's), through RoomSettings.Accents' pairing
local function accentColours(): { [string]: Color3 }
	local byName: { [string]: Color3 } = {
		[ClubRave.VIOLET] = Kit.LightColorUv,
		[ClubRave.RED] = Kit.ClubLife.Rave.RedLight,
	}
	local out: { [string]: Color3 } = {}
	for name, accent in RoomSettings.Accents do
		out[accent] = byName[name]
	end
	return out
end

-- the strips' tints: each room accent's colour and the hit's white
local function stripColours(): { [string]: Color3 }
	local out = accentColours()
	out[VenueColours.HitTint] = Kit.LightColorLed
	return out
end

-- the rig's colours
local function paletteOf(): VenueColours.Palette
	local accents: { [string]: ShowTypes.Vec3 } = {}
	for accent, colour in accentColours() do
		accents[accent] = vec(colour)
	end
	return { white = vec(Kit.LightColorLed), blue = vec(Kit.LightColorBlue), accents = accents }
end

-- the heads' BASELINE levels on ECLIPSE's published rave values (the header's), or nil, warned, when the venue's Rave
-- isn't ECLIPSE's or the values don't parse
local function levelsOf(deps: Deps, show: RaveRigVenue.Handle): VenueHeadLevels.Levels?
	local venue = deps.venue
	local P = if venue.Rave == Kit.ClubLife.Rave then ClubRave.params(Kit.ClubLife.Client) else nil
	if P == nil then
		deps.warn(
			MODULE
				.. " ("
				.. deps.venueId
				.. "): the venue's Rave has no published values (it isn't Kit.ClubLife.Rave, or they don't parse); "
				.. "its heads' BASELINE stays dark"
		)
		return nil
	end
	-- the venue's hard set (a Lists.Hard naming no Kit.Sound.Party list: none, which RaveRigVenue's hard list warns)
	local lists: { [string]: { string } } = Kit.Sound.Party
	local list = lists[venue.Lists.Hard]
	local hard: { [string]: boolean } = {}
	if list ~= nil then
		for _, key in list do
			hard[key] = true
		end
	end
	return VenueHeadLevels.new({
		params = P,
		heads = #show.manifest.fixtures,
		hard = hard,
		tracks = show.tracks,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(venue.Show.Cues, ClubWarn.new(MODULE, deps.warn)),
		flashMaxRate = venue.Show.Flash.MaxRate,
		flashOn = Kit.Detail.FLASH_ON,
		warn = deps.warn,
	})
end

-- the venue's plan module, or nil and why
local function planOf(entry: HazeEntry): (unknown?, string?)
	local name = entry.Plan
	if name == nil then
		return nil, "the venue names no Plan"
	end
	return VenuePlans.find(name)
end

-- the sky's DryZone module, or nil, warned
local function dryZoneOf(deps: Deps): DryZoneModule?
	local sky = ReplicatedStorage:FindFirstChild(SkyNames.Folder)
	local found = if sky ~= nil then sky:FindFirstChild(SkyNames.Module.DryZone) else nil
	if found == nil or not found:IsA("ModuleScript") then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): no DryZone module in the sky's folder")
		return nil
	end
	local ok, loaded = pcall(require, found)
	if not ok then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): DryZone failed to load (" .. tostring(loaded) .. ")")
		return nil
	end
	return loaded :: DryZoneModule
end

-- the world height of the plan's floor (the Seoul transform: Y = Root.z + plan z), or nil when the plan has none
local function floorOf(plan: unknown): number?
	if type(plan) ~= "table" then
		return nil
	end
	local p = plan :: FloorPlan
	local root, production = p.Root, p.Production
	local spots = if production ~= nil then production.Spots else nil
	local floor = if spots ~= nil then spots.Floor else nil
	if root == nil or floor == nil then
		return nil
	end
	return root.z + floor.Z
end

-- the venue's haze values and plan, or nil and why (the header's); plan and missing are planOf's answer
local function hazeInputs(
	entry: HazeEntry,
	plan: unknown?,
	missing: string?
): (StadiumHaze.Values?, StadiumHaze.PlanInput?, string?)
	local haze = entry.Haze
	if haze == nil then
		return nil, nil, "the venue has no Haze"
	end
	if type(haze) ~= "table" then
		return nil, nil, "the venue's Haze is not a table"
	end
	if plan == nil then
		return nil, nil, missing
	end
	return haze :: StadiumHaze.Values, plan :: StadiumHaze.PlanInput, nil
end

-- the bowl's haze, started, or nil, warned, when the venue's inputs are missing
local function hazeOf(deps: Deps, venuePlan: unknown?, missing: string?): StadiumHaze.Handle?
	local haze, plan, why = hazeInputs(deps.venue, venuePlan, missing)
	if haze == nil or plan == nil then
		local reason = if why ~= nil then why else "its haze inputs are missing"
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason .. "; the bowl has no haze")
		return nil
	end
	return StadiumHaze.start(plan, haze, deps.warn, deps.venue.Rave.Haze.Tone)
end

-- the venue's placed music player, kept current as players are tagged and untagged: a reader of it
local function musicOf(scope: Scope.Scope, zone: string): () -> AudioPlayer?
	local music: AudioPlayer? = nil
	local function take(inst: Instance)
		if inst:IsA("AudioPlayer") and inst:GetAttribute(Kit.Sound.PlacedZoneAttribute) == zone then
			music = inst
		end
	end
	for _, inst in CollectionService:GetTagged(Kit.Sound.PlacedTag) do
		take(inst)
	end
	scope:add(CollectionService:GetInstanceAddedSignal(Kit.Sound.PlacedTag):Connect(take))
	scope:add(CollectionService:GetInstanceRemovedSignal(Kit.Sound.PlacedTag):Connect(function(inst: Instance)
		if inst == music then
			music = nil
		end
	end))
	return function(): AudioPlayer?
		local m = music
		return if m ~= nil and m.Parent ~= nil then m else nil
	end
end

-- the venue's LED strips and bars (the header's), watching in scope, or nil when its LED walls are off or, warned, it has
-- no fixtures
local function stripsOf(
	deps: Deps,
	show: RaveRigVenue.Handle,
	scope: Scope.Scope,
	watch: RigWatch.Watch,
	keys: SeoulRoom.Keys?
): StadiumStrips.Strips?
	if deps.venue.Show.Families.LedWalls ~= true then
		return nil
	end
	local fixtures = show.fixtures
	if fixtures == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue has no LED fixtures; its strips stay as built")
		return nil
	end
	local D = Kit.Detail
	return StadiumStrips.new({
		venueId = deps.venueId,
		rig = deps.rig,
		walls = fixtures.led.LedWalls,
		bars = fixtures.bars,
		reveals = if keys ~= nil then keys.reveals else nil,
		underside = keys ~= nil,
		watch = watch,
		look = {
			dim = D.LED_DIM,
			ledMode = D.LED_MODE,
			ledWave = D.LED_WAVE,
			ledBright = Kit.Light.ClubLedWall.Brightness,
			ledBase = D.LED_BASE,
			ledPeak = D.LED_PEAK,
			ledKnee = D.LED_KNEE,
		},
		accents = stripColours(),
		colorSteps = deps.venue.Rave.ColorSteps,
		scope = scope,
		warn = deps.warn,
	})
end

-- the venue's LED bars' strobe lights, watching through watch, or nil, warned, with no bars
local function strobesOf(deps: Deps, show: RaveRigVenue.Handle, watch: RigWatch.Watch): StadiumStrobes.Strobes?
	local fixtures = show.fixtures
	local bars = if fixtures ~= nil then fixtures.bars else nil
	if bars == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue has no LED bars; it has no strobe lights")
		return nil
	end
	return StadiumStrobes.new({ venueId = deps.venueId, bars = bars, watch = watch, warn = deps.warn })
end

-- the room's fields off the bus, the strips and bars as built and the strobe lights off
local function roomOff(roomBus: RoomBus.Handle, strips: StadiumStrips.Strips?, strobes: StadiumStrobes.Strobes?)
	RoomBus.off(roomBus)
	if strips ~= nil then
		StadiumStrips.rest(strips)
	end
	if strobes ~= nil then
		StadiumStrobes.rest(strobes)
	end
end

-- the strips and bars this frame, from the bus's levels; lit (a staff cue's, nil: none) holds them full or dark, with no
-- levels or pattern
local function stripsWrite(
	strips: StadiumStrips.Strips?,
	levels: { [string]: { number } }?,
	frame: VenueShow.Frame,
	colours: VenueColours.Colours,
	pos: number,
	calm: boolean,
	level: number,
	lit: boolean?,
	hit: number?
)
	if strips == nil then
		return
	end
	local share = if frame.room ~= nil then TINT_FULL else nil
	local tint = VenueColours.stripTint(colours, frame.accent)
	if lit ~= nil then
		StadiumStrips.write(strips, nil, share, tint, STILL_TIME, lit, 0)
	else
		StadiumStrips.write(strips, levels, share, tint, if calm then STILL_TIME else pos, calm, level, hit)
	end
end

-- the level the room's fields are written at: Normal under reduce motion, where the heads' levels give none, else the
-- heads' level, Club with none
local function busLevelOf(levels: VenueHeadLevels.Levels?, calm: boolean): string
	if calm then
		return ClubRave.NORMAL
	end
	local level = if levels ~= nil then VenueHeadLevels.level(levels) else nil
	return if level ~= nil then level else ClubRave.CLUB
end

-- the washes and cabinets over the plan's keys, or nil, warned, with no plan
local function fixturesOf(
	deps: Deps,
	watch: RigWatch.Watch,
	keys: SeoulRoom.Keys?,
	washRange: number?
): StadiumFixtures.Fixtures?
	if keys == nil then
		deps.warn(
			MODULE .. " (" .. deps.venueId .. "): no plan to name the drum washes and haze cabinets; they stay as built"
		)
		return nil
	end
	return StadiumFixtures.new({
		venueId = deps.venueId,
		venue = deps.venue,
		keys = keys,
		watch = watch,
		accents = accentColours(),
		washRange = washRange,
		warn = deps.warn,
	})
end

-- the lasers' BASELINE look (the header's), or nil with no head levels or the venue's lasers switched off
local function baseLasersOf(
	deps: Deps,
	show: RaveRigVenue.Handle,
	levels: VenueHeadLevels.Levels?
): StadiumBaseLasers.Base?
	local venue = deps.venue
	if levels == nil or venue.Show.Families.Lasers ~= true then
		return nil
	end
	local D = Kit.Detail
	return StadiumBaseLasers.new({
		params = levels.deps.params,
		projectors = if show.room ~= nil then show.room.lasers.projectors else nil,
		values = {
			flashGap = 1 / venue.Show.Flash.MaxRate,
			fade = D.LASER_FADE,
			fan = D.LASER_FAN,
			sweep = D.LASER_SWEEP,
			span = D.LASER_FAN / 2 + D.LASER_SWEEP * venue.Show.RoomClub.SweepScale,
			period = D.LASER_PERIOD,
			tiltPeriod = D.LASER_TILT_PERIOD,
			spreadMin = D.HEAD_SPREAD_MIN,
			dropTime = D.DROP_TIME,
			lead = Kit.ClubLife.Client.CueLead,
		},
		warn = deps.warn,
	})
end

-- the frame handler over the rig, the show and the music
local function renderer(
	deps: Deps,
	show: RaveRigVenue.Handle,
	rig: StadiumRig.Rig,
	music: () -> AudioPlayer?,
	levels: VenueHeadLevels.Levels?,
	haze: StadiumHaze.Handle?,
	roomBus: RoomBus.Handle,
	colours: VenueColours.Colours,
	blasts: StadiumBlasts.Handle?,
	strips: StadiumStrips.Strips?,
	strobes: StadiumStrobes.Strobes?,
	fixtures: StadiumFixtures.Fixtures?,
	cues: StadiumLightsCues.Handle?,
	sticks: VenueStickWash.Publisher,
	baseLasers: StadiumBaseLasers.Base?
)
	local player = Players.LocalPlayer
	local venue, comfort, stepper = deps.venue, show.comfort, show.stepper
	local lastPos: number? = nil
	-- the last session frame's energy: the heads' swell
	local energy = 0
	local lit, warned = false, false
	local ledLevel = VenueLevel.new()
	local swell = VenueLevel.new()
	local ledHit = VenueLevel.newHit()
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local event = VenueEvent.new(deps.venueId)
	return function(dt: number)
		local m = music()
		if m == nil then
			if lit then
				lit = false
				StadiumRig.rest(rig)
				VenueHeadLevels.clear(deps.bus)
				roomOff(roomBus, strips, strobes)
				if baseLasers ~= nil then
					StadiumBaseLasers.clear(baseLasers)
				end
				VenueLevel.clear(ledLevel)
				VenueLevel.clearHit(ledHit)
				VenueLevel.clear(swell)
				deps.rig:SetAttribute(SWELL, nil)
				if fixtures ~= nil then
					StadiumFixtures.dark(fixtures)
				end
				if cues ~= nil then
					StadiumLightsCues.clear(cues)
				end
			end
			if not warned then
				warned = true
				deps.warn(
					MODULE
						.. " ("
						.. deps.venueId
						.. "): no music player for zone "
						.. venue.Zone
						.. "; the rig rests dark"
				)
			end
			lastPos = nil
			if haze ~= nil then
				StadiumHaze.write(haze, nil, dt, nil)
			end
			if blasts ~= nil then
				StadiumBlasts.idle(blasts)
			end
			return
		end
		local value = m:GetAttribute(deps.track)
		local pos = m.TimePosition
		local jumped = VenueStep.jumped(pos, lastPos, dt, m.PlaybackSpeed, venue.Rave.NominalBeat)
		lastPos = pos
		local calm = player ~= nil and player:GetAttribute(Kit.House.ReduceMotion) == true
		local track = if type(value) == "string" then value else nil
		comfort.reduceMotion = calm
		comfort.flashMaxRate = venue.Show.Flash.MaxRate
		local asked = deps.rig:GetAttribute(venue.Show.ForceScene)
		local forced: ShowTypes.SceneId? = EclipseShow.sceneId(asked)
		if asked ~= nil and forced == nil then
			warnOnce("the rig's forced scene names no scene; it plays the plan", tostring(asked))
		end
		VenueStep.begin(stepper, track, pos, m.TimeLength, jumped, forced)
		if levels ~= nil then
			VenueHeadLevels.write(levels, deps.bus, track, pos, energy, calm, VenueEvent.on(event))
		end
		local frame = VenueStep.frame(stepper)
		energy = frame.energy
		RoomBus.write(roomBus, frame, busLevelOf(levels, calm), nil)
		local takes = if levels ~= nil then VenueHeadLevels.lasersTakeAccent(levels) else true
		VenueColours.frame(colours, frame.accent, deps.bus.wash, takes)
		VenueStickWash.write(sticks, colours.wash)
		if haze ~= nil then
			StadiumHaze.write(haze, energy, dt, colours.wash)
		end
		if blasts ~= nil then
			StadiumBlasts.frame(blasts, m, track, calm, dt, frame.puffs)
		end
		local over = if cues ~= nil then StadiumLightsCues.step(cues, track, pos, calm) else nil
		local room = frame.room
		if over ~= nil or room == nil then
			VenueColours.hits(colours, nil, NO_FLASH)
		else
			VenueColours.hits(colours, (VenueStep.lasers(frame)), room.strobe)
		end
		StadiumRig.look(rig, if levels ~= nil then VenueHeadLevels.level(levels) else nil)
		local boost = if levels ~= nil
			then VenueHeadLevels.flashBoost(levels, frame.row == nil, colours.headHit)
			else nil
		local base = if baseLasers ~= nil and levels ~= nil
			then StadiumBaseLasers.step(
				baseLasers,
				VenueHeadLevels.state(levels),
				frame.row == nil,
				(VenueStep.lasers(frame)) ~= nil,
				over ~= nil and over.dark,
				pos,
				dt
			)
			else nil
		StadiumRig.render(rig, frame, colours, dt, over, boost, base)
		local level = VenueLevel.step(ledLevel, track, energy, dt, Kit.Detail.LED_SMOOTH)
		local beat = if levels ~= nil then VenueHeadLevels.beat(levels) else nil
		local hit = VenueLevel.hit(
			ledHit,
			frame.row ~= nil,
			colours.stripHit,
			beat,
			dt,
			Kit.Detail.LED_SMOOTH,
			1 / venue.Show.Flash.MaxRate
		)
		stripsWrite(strips, deps.bus.led, frame, colours, pos, calm, level, if over ~= nil then over.lit else nil, hit)
		if strobes ~= nil then
			StadiumStrobes.write(strobes, StadiumStrobes.lit(deps.bus.strobe, over, calm))
		end
		if fixtures ~= nil then
			if over ~= nil and over.dark then
				StadiumFixtures.dark(fixtures)
			elseif over == nil or over.hold ~= true then
				StadiumFixtures.write(fixtures, frame, colours.wash, level, calm)
			end
		end
		deps.rig:SetAttribute(SWELL, VenueLevel.step(swell, track, energy, dt, Kit.Detail.HALO_SWELL_TAU))
		lit = true
	end
end

function VenueRigSession.start(deps: Deps): Session
	local show = deps.show
	if show == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue runs no show session; its rig stays as built")
		return RaveRigSession.idle()
	end
	RigFamilies.check(deps.venueId, deps.venue.Show, RigFamilies.Stadium, deps.warn)
	local scope = Scope.new()
	local beams = VenueBeams.of(deps.venue, ClubWarn.new(MODULE, deps.warn))
	local plan, missing = planOf(deps.venue)
	local floorY = floorOf(plan)
	if floorY == nil and VenueBeams.hasCones(beams) then
		local reason = if missing ~= nil then missing else "the venue's plan has no floor"
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason .. "; the venue draws no cones")
	end
	local heads, lasers, cones = values(deps.venue, beams, floorY)
	if plan == nil then
		local reason = if missing ~= nil then missing else "no plan"
		deps.warn(MODULE .. " (" .. deps.venueId .. "): " .. reason .. "; the lasers cast with no limit")
	end
	local rig = StadiumRig.new(deps.rig, {
		manifest = show.manifest,
		heads = heads,
		lasers = lasers,
		cones = cones,
		plan = if plan ~= nil then plan :: StadiumRig.Plan else nil,
		dryZone = dryZoneOf(deps),
		bodies = bodiesOf(deps.venue),
		warn = deps.warn,
	})
	scope:add(function()
		StadiumRig.close(rig)
	end)
	StadiumRig.watch(rig, scope)
	local haze = hazeOf(deps, plan, missing)
	if haze ~= nil then
		scope:add(function()
			StadiumHaze.stop(haze)
		end)
	end
	local session = show.session
	VenueShows.set(deps.venueId, session)
	scope:add(function()
		VenueShows.clear(deps.venueId, session)
		show.stop()
	end)
	local music = musicOf(scope, deps.venue.Zone)
	local levels = levelsOf(deps, show)
	StadiumDjLights.start(deps.rig, levels, deps.bus, scope, deps.venueId, deps.warn)
	local roomBus = RoomBus.new({
		show = {
			Families = RigFamilies.present(deps.venue.Show.Families, RigFamilies.Stadium),
			Arch = deps.venue.Show.Arch,
		},
		fixtures = show.fixtures,
		warn = deps.warn,
	}, deps.bus)
	local colours = VenueColours.new(paletteOf(), deps.bus.ROLE, deps.warn)
	local blasts = StadiumBlasts.start({
		venueId = deps.venueId,
		entry = deps.venue,
		plan = plan,
		missing = missing,
		session = session,
		colours = colours,
		warn = deps.warn,
	})
	if blasts ~= nil then
		scope:add(function()
			StadiumBlasts.stop(blasts)
		end)
	end
	local watch = RigWatch.new(deps.rig, scope)
	local keys = if plan ~= nil then SeoulRoom.keys(plan :: SeoulRoom.PlanInput) else nil
	local strips = stripsOf(deps, show, scope, watch, keys)
	local strobes = strobesOf(deps, show, watch)
	local fixtures = fixturesOf(deps, watch, keys, beams.washRange)
	local cues = StadiumLightsCues.start({
		venueId = deps.venueId,
		entry = deps.venue,
		projectors = if show.room ~= nil then show.room.lasers.projectors else nil,
		warn = deps.warn,
	})
	if cues ~= nil then
		scope:add(function()
			StadiumLightsCues.stop(cues)
		end)
	end
	local sticks = VenueStickWash.new(VenueAt.namedConfig(deps.venue), deps.warn)
	scope:add(
		RunService.RenderStepped:Connect(
			renderer(
				deps,
				show,
				rig,
				music,
				levels,
				haze,
				roomBus,
				colours,
				blasts,
				strips,
				strobes,
				fixtures,
				cues,
				sticks,
				baseLasersOf(deps, show, levels)
			)
		)
	)
	return {
		scope = scope,
		release = function()
			StadiumRig.rest(rig)
			VenueHeadLevels.clear(deps.bus)
			roomOff(roomBus, strips, strobes)
			if fixtures ~= nil then
				StadiumFixtures.rest(fixtures)
			end
			deps.rig:SetAttribute(SWELL, nil)
			VenueStickWash.clear(sticks)
		end,
	}
end

return table.freeze(VenueRigSession)
