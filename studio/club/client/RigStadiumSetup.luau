--!strict
-- The setup half of a show rig's session for a rig with no ClubRig script (RigStadium is the session and its frame, and
-- names this contract's deps): a plain module of named functions over RigStadium's deps, each called once at the
-- session's start. Warnings carry RigStadium's name (MODULE, exported for it).
--   RigStadiumSetup.MODULE                                    the session's name on its warnings
--   RigStadiumSetup.bodiesOf(venue) -> { string }             the Workspace folders of every NPC body the venue's rays can meet
--   RigStadiumSetup.values(venue, beams, floorY) -> heads, lasers, cones?    the values below
--   RigStadiumSetup.paletteOf() -> VenueColours.Palette       the rig's colours
--   RigStadiumSetup.levelsOf(deps, show, beams, emitters) -> Levels?    the heads' BASELINE levels
--   RigStadiumSetup.planOf(entry) -> plan?, why?              the venue's plan module
--   RigStadiumSetup.bowlRoofOf(deps) -> BowlRoof?               the sky's BowlRoof module
--   RigStadiumSetup.floorOf(plan) -> number?                  the plan floor's world height
--   RigStadiumSetup.hazeOf(deps, plan, missing) -> Handle?    the bowl's haze, started
--   RigStadiumSetup.musicOf(scope, zone) -> () -> AudioPlayer?  the venue's placed player, read each frame
--   RigStadiumSetup.stripsOf(deps, show, scope, watch, keys, white) -> Strips?   the LED strips and bars
--   RigStadiumSetup.stadiumRunsOf(plan) -> { [string]: boolean }?   the stadium wall's run keys (nil with no plan)
--   RigStadiumSetup.duskOf(deps) -> (() -> boolean)?          whether it is dusk now, read each frame
--   RigStadiumSetup.strobesOf(deps, show, watch, emitters) -> Strobes?  the LED bars' strobe lights
--   RigStadiumSetup.fixturesOf(deps, watch, keys, washRange) -> Fixtures?  the washes and cabinets
--   RigStadiumSetup.ringsOf(deps, plan, floorY, watch, scope) -> Rings?  the five rings' ride
--   RigStadiumSetup.ringLedsOf(deps, show, plan, strips, emitters, clock) -> RingLeds?  the ring LED runs' patterns
--   RigStadiumSetup.stripKeysOf(show) -> { [string]: string }   each LED strip's flash limiter key by its wall key
--   emitters is the session's one flash limiter state (FlashGuard.emitters, brief 55 items 6, 7 and 23): every lamp's
--   flashes, each under its own key, at the venue's Show.Flash.MaxRate
--   The head levels run on ECLIPSE's published rave values (ClubRave.params of Kit.ClubLife.Client, Kit's publishing of
--   Kit.ClubLife.Rave), the venue's hard list (Kit.Sound.Party of its Lists.Hard), Kit.ClubLife.Tempo, the heads' cue list
--   of the venue's Show.Cues (RaveShow.trackCues) and its Show.Flash.MaxRate; a venue whose Rave isn't Kit.ClubLife.Rave
--   (published values of its own don't exist) or whose values don't parse warns once and its heads' BASELINE stays dark.
--   Colours, ECLIPSE's: white Kit.LightColorLed, blue Kit.LightColorBlue, each room accent's by RoomSettings.Accents
--   (violet Kit.LightColorUv, red Kit.ClubLife.Rave.RedLight). Values: the heads' light Kit.Light.ClubHead's Brightness,
--   its beams' Kit.Detail.BEAM_T and BEAM_GLOW_T, its lens's and Display's dim Kit.Detail.LED_DIM, its SpotLight Angle the
--   Beams' headAngle (nil: the built one); with every cone value set (VenueBeams.hasCones) the drawn cones and floor patches
--   (StadiumCones, from the Beams' cone and patch values and the plan floor's world height, Root.z +
--   Production.Spots.Floor.Z of the venue's plan module) stand in for the built beams; the lasers' the venue's
--   Show.RoomClub (LaserT, LaserBrightness, LaserWidth), the width times the Beams' laserWidth, the brightness the Beams'
--   laserBrightness, a coloured beam's its laserBrightnessColour (nil: the same), the lens's dim Kit.Detail.LED_DIM and
--   LightEmission its laserEmission where set (nil: the room's, the built emission), a still beam's casts and its written
--   lengths on the Beams' coneRefresh and coneStep; every level in Kit.Detail.BEAM_FADE_STEPS steps. At Rave and Event
--   the lasers take the venue's Rave.Levels' LaserT and LaserWidth (times the Beams' laserWidth; LaserFan.looks); their two
--   brightnesses stay the Beams'.
--   The venue's plan is the module the entry's Plan names in ReplicatedStorage's shared folder (PlaceNames.Shared, found
--   by VenuePlans.find, as the runner finds it); the sky's BowlRoof is in ReplicatedStorage.DalbitSky, found with no yield.
--   The bowl's haze (StadiumHaze): its values the venue entry's Haze (StadiumHaze.Values), toned by the venue's
--   Rave.Haze.Tone. An entry with no Haze, a Haze that isn't a table, no Plan, or a Plan module that isn't there or fails
--   to load warns once with the reason and runs no haze; the rig runs as without it.
--   The music is the venue's placed player: the AudioPlayer tagged Kit.Sound.PlacedTag whose
--   Kit.Sound.PlacedZoneAttribute is the venue's Zone (the tagged ones present and those added; dropped when untagged).
--   The LED strips and bars, with the venue's Show.Families.LedWalls true (else, or with no deps.show.fixtures, warned,
--   they stay as built): StadiumStrips over deps.show.fixtures' led and bars, the plan's platform reveals and the rings'
--   underside lines. The look is ECLIPSE's: Kit.Detail LED_DIM, LED_MODE, LED_WAVE, LED_BASE, LED_PEAK and LED_KNEE, and
--   Kit.Light.ClubLedWall's Brightness for a wall's light (these have none). The strips' tints are the room accents'
--   colours and, on a hit, Kit.LightColorLed; the walls in white (stadiumRunsOf) keep their built Tower white.
--   The stadium wall's runs (brief 56 items 53 and 57): the keys of the plan's Production.ArchDomains rows whose group isn't a
--   sector's (SeoulRoom.isSectorGroup over Names.Zone.SectorPrefix): seoul_show_runs.client_domains puts the stadium's
--   house.stadium.<role>.NNN runs (its STADIUM_GROUP) after the rig's there, so these are the fork lines and the wall's lines.
--   Dusk: the sky's lit rule (SkyLit, found in ReplicatedStorage's sky folder with no yield, as BowlRoof is) over Kit.Atmosphere.Sun at the
--   garden uplights' hour (Kit.Atmosphere.DayNight.kinds.GardenUplight, DayNight's), on Lighting.ClockTime; no SkyLit
--   module, or one that fails to load, warns once and gives nil (the walls never breathe).
--   The LED bars' strobe lights: StadiumStrobes over deps.show.fixtures' bars; no bars warned, none bound.
--   The ring LED runs' patterns, with strips and a plan (none with no strips; no plan warned, the runs keeping the walls'
--   own pattern): StadiumLedPatterns over the plan's Production.ArchDomains and its Names.Zone.SectorPrefix, at
--   Kit.StadiumLedPatterns and the venue's Show.Flash.MaxRate, each run's flashes through FlashGuard.emitter at that
--   rate on emitters at clock() (the session's clock, which the strips' hits share), keyed FlashGuard.emitterKey(the
--   architecture family, its domain id), the key its wall's strip hit asks (stripKeysOf); their energy steps
--   StadiumLedSeams.steps (EnergyStep) over deps.show's tracks and Kit.LaserEngine.Sections.
--   The drum washes, haze cabinets and sensor and monitor lenses: StadiumFixtures, the first two's keys SeoulRoom.keys of
--   the plan; all warned and left as built with no plan.
--   The rings' ride: StadiumRings over the venue entry's Ripple (RingRipple.Values) and the venue's shared beat
--   (ClubBeatPlace.source, required at the call, since it waits for the published Configuration). An entry with no Ripple, or
--   no plan or floor, warns once and the rings stay at the top.
-- State: none at module level; what each function makes is its session's. Nothing it sets replicates. ModuleScript at
-- ReplicatedStorage.DalbitClub.RigStadiumSetup. Mirror of studio/club/client/RigStadiumSetup.luau.
-- Test: python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_session.luau (its header has the sources).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubRave = require("./ClubRave")
local RigSession = require("./RigSession")
local RaveShow = require("./RaveShow")
local RaveRigVenue = require("./RaveRigVenue")
local RoomSettings = require("./RoomSettings")
local RoomNames = require("./Show/RoomNames")
local RigWatch = require("./RigWatch")
local RingRipple = require("./RingRipple")
local SeoulRoom = require("./SeoulRoom")
local LaserFan = require("./LaserFan")
local StadiumHeads = require("./StadiumHeads")
local StadiumCones = require("./StadiumCones")
local StadiumFixtures = require("./StadiumFixtures")
local StadiumHaze = require("./StadiumHaze")
local StadiumLedPatterns = require("./StadiumLedPatterns")
local StadiumLedSeams = require("./StadiumLedSeams")
local StadiumMoments = require("./StadiumMoments")
local StadiumRings = require("./StadiumRings")
local StadiumStrips = require("./StadiumStrips")
local StadiumStrobes = require("./StadiumStrobes")
local VenueBeams = require("./VenueBeams")
local VenueColours = require("./VenueColours")
local VenueHeadLevels = require("./VenueHeadLevels")
local VenuePlans = require("./VenuePlans")
local ClubWarn = require("./ClubWarn")
local ShowTypes = require("./Show/ShowTypes")
local FlashGuard = require("./Show/FlashGuard")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local SkyNames = require("../DalbitSky/SkyNames")

-- the sky's BowlRoof type from its static path; bowlRoofOf finds it by name
type BowlRoofModule = typeof(require(ReplicatedStorage.DalbitSky.BowlRoof))
-- the sky's lit rule's type from its static path; duskOf finds it by name
type SkyLitModule = typeof(require(ReplicatedStorage.DalbitSky.SkyLit))

local MODULE = "RigStadium"
-- the LED strips' and ring LED runs' flash family: the architecture tier's (FlashGuard's ranks)
local RING_FAMILY: RoomNames.RoomFamily = RoomNames.RoomFamily.Architecture

type Venue = RigSession.Venue
export type Deps = {
	rig: Model,
	venueId: string,
	venue: Venue,
	show: RaveRigVenue.Handle?,
	bus: ClubRave.Bus,
	track: string,
	sight: RigSession.Sight?,
	warn: (message: string) -> (),
}
-- the ring LED runs' patterns and the energy steps they follow
export type RingLeds = { patterns: StadiumLedPatterns.Patterns, steps: StadiumLedSeams.Steps }
-- the venue entry fields the plan lookup and the haze read (a Kit.ShowVenues entry; only the stadium's has a Haze and a
-- Plan)
type HazeEntry = { Id: string, Plan: string?, Haze: unknown? }
-- the venue entry field the rings' ride reads (only the stadium's has it)
type RippleEntry = { Ripple: unknown? }
-- the fields of a venue's plan module the cones read, each checked as it is read
type FloorPlan = { Root: { z: number }?, Production: { Spots: { Floor: { Z: number }? }? }? }

-- the Workspace folders of every NPC body the venue's rays can meet: the house's, ECLIPSE's and the streets' (DJs walk
-- in their venue's crowd folder), and this venue's
local function bodiesOf(venue: Venue): { string }
	local bodies = table.clone(Kit.Npc.BodyFolders)
	table.insert(bodies, venue.Names.Crowd)
	return bodies
end

-- the beams' opacity, fade, width cap and dimming values, or nil when any is unset
local function coneLookOf(b: VenueBeams.Beams): StadiumCones.Look?
	local restT, peakT, restLevel, fadePower, segments =
		b.coneRestT, b.conePeakT, b.coneRestLevel, b.coneFadePower, b.coneSegments
	local widthCap, closeNear, closeFar, closeMin, closeSteps =
		b.coneWidthCapLength, b.coneCloseNear, b.coneCloseFar, b.coneCloseMin, b.coneCloseSteps
	if
		restT == nil
		or peakT == nil
		or restLevel == nil
		or fadePower == nil
		or segments == nil
		or widthCap == nil
		or closeNear == nil
		or closeFar == nil
		or closeMin == nil
		or closeSteps == nil
	then
		return nil
	end
	return {
		restT = restT,
		peakT = peakT,
		restLevel = restLevel,
		fadePower = fadePower,
		segments = segments,
		widthCap = widthCap,
		closeNear = closeNear,
		closeFar = closeFar,
		closeMin = closeMin,
		closeSteps = closeSteps,
	}
end

-- the venue's cone values, or nil when any is unset (VenueBeams.hasCones: the venue draws no cones) or the plan gives
-- no floor (start warns it)
local function conesOf(b: VenueBeams.Beams, floorY: number?): StadiumCones.Values?
	if not VenueBeams.hasCones(b) or floorY == nil then
		return nil
	end
	local angle, reach, refresh, step, brightness =
		b.headAngle, b.coneReach, b.coneRefresh, b.coneStep, b.coneBrightness
	local coreT, glowT, glowWidth, glowTexture = b.coneCoreT, b.coneGlowT, b.coneGlowWidth, b.coneGlowTexture
	local look = coneLookOf(b)
	local patchT, patchBrightness, haloScale, lift, thick, stretchMax =
		b.patchT, b.patchBrightness, b.patchHaloScale, b.patchLift, b.patchThick, b.patchStretchMax
	if
		angle == nil
		or reach == nil
		or refresh == nil
		or step == nil
		or brightness == nil
		or coreT == nil
		or glowT == nil
		or glowWidth == nil
		or look == nil
		or glowTexture == nil
		or patchT == nil
		or patchBrightness == nil
		or haloScale == nil
		or lift == nil
		or thick == nil
		or stretchMax == nil
	then
		return nil
	end
	return {
		angle = angle,
		reach = reach,
		refresh = refresh,
		step = step,
		brightness = brightness,
		coreT = coreT,
		glowT = glowT,
		glowWidth = glowWidth,
		look = look,
		glowTexture = glowTexture,
		patchT = patchT,
		patchBrightness = patchBrightness,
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
	}
	local levels = venue.Rave.Levels
	laserValues.looks = LaserFan.looks(
		laserValues,
		{ [ClubRave.RAVE] = levels.Rave, [ClubRave.EVENT] = levels.Event },
		if width ~= nil then width else 1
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
local function levelsOf(
	deps: Deps,
	show: RaveRigVenue.Handle,
	beams: VenueBeams.Beams,
	emitters: FlashGuard.EmitterState
): VenueHeadLevels.Levels?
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
		emitters = emitters,
		calmRate = venue.Show.Flash.CalmRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		warn = deps.warn,
		momentFactor = StadiumMoments.factor(show.manifest, P.cones, beams, deps.warn),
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

-- the sky folder's module of this name, loaded, or nil, warned (what is lost with it: lost) when it is missing or fails
local function skyModuleOf(deps: Deps, name: string, lost: string): unknown?
	local sky = ReplicatedStorage:FindFirstChild(SkyNames.Folder)
	local found = if sky ~= nil then sky:FindFirstChild(name) else nil
	if found == nil or not found:IsA("ModuleScript") then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): no " .. name .. " module in the sky's folder" .. lost)
		return nil
	end
	local ok, loaded = pcall(require, found)
	if not ok then
		deps.warn(
			MODULE .. " (" .. deps.venueId .. "): " .. name .. " failed to load (" .. tostring(loaded) .. ")" .. lost
		)
		return nil
	end
	return loaded
end

-- the sky's BowlRoof module, or nil, warned
local function bowlRoofOf(deps: Deps): BowlRoofModule?
	local loaded = skyModuleOf(deps, SkyNames.Module.BowlRoof, "")
	return if loaded ~= nil then loaded :: BowlRoofModule else nil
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
	keys: SeoulRoom.Keys?,
	white: { [string]: boolean }?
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
		white = white,
		scope = scope,
		warn = deps.warn,
	})
end

-- the venue's LED bars' strobe lights, watching through watch, or nil, warned, with no bars
local function strobesOf(
	deps: Deps,
	show: RaveRigVenue.Handle,
	watch: RigWatch.Watch,
	emitters: FlashGuard.EmitterState
): StadiumStrobes.Strobes?
	local fixtures = show.fixtures
	local bars = if fixtures ~= nil then fixtures.bars else nil
	if bars == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): the venue has no LED bars; it has no strobe lights")
		return nil
	end
	return StadiumStrobes.new({
		venueId = deps.venueId,
		bars = bars,
		watch = watch,
		warn = deps.warn,
		emitters = emitters,
		maxRate = deps.venue.Show.Flash.MaxRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
	})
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

-- the five rings' ride (the header's), or nil, warned, with no Ripple, plan or floor
local function ringsOf(
	deps: Deps,
	plan: unknown?,
	floorY: number?,
	watch: RigWatch.Watch,
	scope: Scope.Scope
): StadiumRings.Rings?
	local entry: RippleEntry = deps.venue
	local ripple = entry.Ripple
	if ripple == nil or type(ripple) ~= "table" or plan == nil or floorY == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): no Ripple, plan or floor; the rings stay at the top")
		return nil
	end
	return StadiumRings.new({
		venueId = deps.venueId,
		rig = deps.rig,
		plan = plan :: StadiumRings.Plan,
		values = ripple :: RingRipple.Values,
		floorY = floorY,
		source = function(venue: string)
			return require("./ClubBeatPlace").source(venue)
		end,
		watch = watch,
		scope = scope,
		warn = deps.warn,
	})
end

-- the ring LED runs' patterns (the header's), or nil with no strips, warned with no plan
local function ringLedsOf(
	deps: Deps,
	show: RaveRigVenue.Handle,
	plan: unknown?,
	strips: StadiumStrips.Strips?,
	emitters: FlashGuard.EmitterState,
	clock: () -> number
): RingLeds?
	if strips == nil then
		return nil
	end
	if plan == nil then
		deps.warn(MODULE .. " (" .. deps.venueId .. "): no plan; the ring LEDs keep the walls' own pattern")
		return nil
	end
	local production = (plan :: SeoulRoom.PlanInput).Production
	local maxRate = deps.venue.Show.Flash.MaxRate
	-- each run's emitter key, made once
	local keys: { [string]: string } = {}
	for _, row in production.ArchDomains do
		keys[row.id] = FlashGuard.emitterKey(RING_FAMILY, row.id)
	end
	return {
		patterns = StadiumLedPatterns.new({
			rows = production.ArchDomains,
			sectorPrefix = production.Names.Zone.SectorPrefix,
			values = Kit.StadiumLedPatterns,
			maxRate = maxRate,
			allowFlash = function(id: string, _t: number): boolean
				local key = keys[id]
				return FlashGuard.emitter(emitters, if key ~= nil then key else id, clock(), maxRate)
			end,
			warn = deps.warn,
		}),
		steps = StadiumLedSeams.steps(
			show.tracks,
			Kit.LaserEngine.Sections,
			ClubWarn.new(MODULE .. " (" .. deps.venueId .. ")", deps.warn)
		),
	}
end

-- the stadium wall's run keys (the header's), or nil with no plan
local function stadiumRunsOf(plan: unknown?): { [string]: boolean }?
	if plan == nil then
		return nil
	end
	local production = (plan :: SeoulRoom.PlanInput).Production
	local prefix = production.Names.Zone.SectorPrefix
	local runs: { [string]: boolean } = {}
	for _, row in production.ArchDomains do
		if not SeoulRoom.isSectorGroup(row.group, prefix) then
			runs[row.id] = true
		end
	end
	return runs
end

-- whether it is dusk now (the header's), or nil, warned, with no SkyLit module
local function duskOf(deps: Deps): (() -> boolean)?
	local loaded = skyModuleOf(deps, SkyNames.Module.SkyLit, "; the walls never breathe")
	if loaded == nil then
		return nil
	end
	local hours = (loaded :: SkyLitModule)(Kit.Atmosphere.Sun)
	local at: number = Kit.Atmosphere.DayNight.kinds.GardenUplight
	return function(): boolean
		return hours.lit(at, Lighting.ClockTime)
	end
end

-- each LED strip's flash limiter key by its wall key (the ring runs' key for a ring run's wall), made once
local function stripKeysOf(show: RaveRigVenue.Handle): { [string]: string }
	local keys: { [string]: string } = {}
	local fixtures = show.fixtures
	if fixtures ~= nil then
		for _, wall in fixtures.led.LedWalls do
			keys[wall.key] = FlashGuard.emitterKey(RING_FAMILY, wall.key)
		end
	end
	return keys
end

return table.freeze({
	MODULE = MODULE,
	bodiesOf = bodiesOf,
	values = values,
	paletteOf = paletteOf,
	levelsOf = levelsOf,
	planOf = planOf,
	bowlRoofOf = bowlRoofOf,
	floorOf = floorOf,
	hazeOf = hazeOf,
	musicOf = musicOf,
	stripsOf = stripsOf,
	strobesOf = strobesOf,
	fixturesOf = fixturesOf,
	ringsOf = ringsOf,
	ringLedsOf = ringLedsOf,
	stripKeysOf = stripKeysOf,
	stadiumRunsOf = stadiumRunsOf,
	duskOf = duskOf,
})
