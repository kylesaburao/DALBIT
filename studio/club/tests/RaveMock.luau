--!strict
-- The rave tests' mock rig (rave.luau's header names the set; not a suite), over RaveRoblox's fake Roblox:
--   RaveMock.new(suite) -> the mock for one part (suite: RaveSuite.new's), with
--     world(opts): workspace's Dalbit.Building with the Rig (its ClubRig script and parts), ReplicatedStorage (ClubLife
--       with Kit's client values, SkySync, DalbitClub with the modules and RaveRig, DalbitPlayer's MixOnAir: opts.onAir,
--       a test's stand-in, else one whose new gives nil), the local player;
--     run(w, name, src), play(w, from, frames, reversed?, each?, dt?), level(t), DT and FRAMES: a script run in a world and
--       its frames at 60 a second;
--     writes(opts, scripts, reversed?, keep?): a run's writes, every one or those a keep passes
--       (RaveRoblox.keepAny); openLog(keep?) and closeLog() around a test's own run; once(fn) fn's results kept per first
--       two arguments (by identity), for a run several tests read the same way and none changes;
--     the log filters and checks the parts share, over RaveRoblox's targets (offHaze, offStick, offLens, onHazeEmitter,
--       hazeWrites, sameLogs, byFrame, isLoop), the Kit views (withShow, withHeads, KIT_TODAY, ROOM_OFF, ROOM_ON), the rig's values (TRACK_CLUB,
--       TRACK_HARD, TEST_MAP, RIG_ATTRS, LED_WHITE, BUILT_BLUE, BUILT_LENS, ROOM_TILES, tileAt, FLASH_HEADS) and the bus
--       helpers (clearBus, withPoses).
-- Its state is RaveRoblox.state and the world each run makes. Each world stands on Kit.Site, whatever Kit.Building is.
-- Its Kit is RaveSuite's flags-off view (Kit.ShowCoord's Pattern.Enabled and Landing.Enabled off), so DalbitClub holds
-- no pattern-slot or landing-light module: these parts are the flags-off regression set, and the coord harness suites
-- (club/tests/show/coord_harness_eclipse*, coord_harness_stadium*) run the same rigs with the flags on.
local RaveSuite = require("./RaveSuite")
local RaveRoblox = require("./RaveRoblox")
local ClubRave = require("../client/ClubRave")
local ClubCues = require("../client/ClubCues")
local HaloShow = require("../client/HaloShow")
local ConePlaces = require("../client/ConePlaces")
local RigCache = require("../client/RigCache")
local RaveRigNames = require("../client/RaveRigNames")
local ClubFixtures = require("../client/ClubFixtures")
local ClubRigLocator = require("../client/ClubRigLocator")
local ClubClientNames = require("../client/ClubClientNames")
local ClubMusic = require("../client/ClubMusic")
local ClubLightsNames = require("../client/ClubLightsNames")
local SoundNames = require("../../sound/client/SoundNames")
local ClubNames = require("../client/ClubNames")
local RaveNames = require("../client/RaveNames")
local ClubSweep = require("../client/ClubSweep")
local ClubWarn = require("../client/ClubWarn")
local InlayTiles = require("../client/InlayTiles")
local RaveShow = require("../client/RaveShow")
local RaveHeadCues = require("../client/RaveHeadCues")
local EclipseManifest = require("../client/EclipseManifest")
local EclipseRoom = require("../client/EclipseRoom")
local VenueTrack = require("../client/VenueTrack")
local EclipseShow = require("../client/EclipseShow")
local EclipseShowNames = require("../client/EclipseShowNames")
local TrackData = require("../client/Show/TrackData")
local RoomTypes = require("../client/Show/RoomTypes")
local FlashGuard = require("../client/Show/FlashGuard")
local CoordNames = require("../client/Show/Coord/CoordNames")
local CoordSites = require("../client/Show/Coord/CoordSites")
local CoordVenueLamps = require("../client/CoordVenueLamps")
local RoomNames = require("../client/Show/RoomNames")
local RaveRigRoom = require("../client/RaveRigRoom")
local RoomLights = require("../client/RoomLights")
local RoomHaze = require("../client/RoomHaze")
local HazeSwell = require("../client/HazeSwell")
local RoomBus = require("../client/RoomBus")
local RigFamilies = require("../client/RigFamilies")
local BuildNames = require("../../build/BuildNames")
local BuildingFrame = require("../../build/BuildingFrame")
local PlaceNames = require("../../build/PlaceNames")
local VenueNames = require("../client/VenueNames")
local PreparedTracks = require("../client/PreparedTracks")
local VenueRigs = require("../client/VenueRigs")
local RaveBuses = require("../client/RaveBuses")
local BusColour = require("../client/BusColour")
local StepTint = require("../client/StepTint")
local VenueShow = require("../client/VenueShow")
local VenueShows = require("../client/VenueShows")
local VenueStep = require("../client/VenueStep")
local VenueBeams = require("../client/VenueBeams")
local VenueAt = require("../client/VenueAt")
local VenueFrame = require("../client/VenueFrame")
local SavedFrame = require("../client/SavedFrame")
local LaserVenueInput = require("../client/Show/Laser/LaserVenueInput")
local RoomShow = require("../client/Show/RoomShow")
local ShowTypes = require("../client/Show/ShowTypes")
local Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope")
local ProximityGate = require("../../services/ReplicatedStorage/DalbitShared/ProximityGate")

local RaveMock = {}

-- a module only the laser engine's ECLIPSE path uses: reading any field fails the test, since no world here turns it on
local function engineOnly(name: string): any
	return setmetatable({}, {
		__index = function(_, key: string)
			error("RigClub used " .. name .. "." .. key .. " with ECLIPSE's laser engine off")
		end,
	})
end

type Helper = RaveSuite.Helper
-- one part's mock: its constants, and the helpers over the fake world (RaveSuite.Helper)
export type Mock = {
	TRACK_CLUB: string,
	TRACK_HARD: string,
	TEST_MAP: string,
	RIG_ATTRS: { [string]: any },
	LED_WHITE: any,
	BUILT_BLUE: any,
	BUILT_LENS: any,
	sceneShow: Helper,
	roomModule: Helper,
	withShow: Helper,
	ROOM_OFF: any,
	ROOM_ON: any,
	KIT_TODAY: any,
	ROOM_TILES: any,
	tileAt: Helper,
	world: Helper,
	envFor: Helper,
	run: Helper,
	level: Helper,
	DT: number,
	play: Helper,
	FRAMES: number,
	writes: Helper,
	once: Helper,
	offHaze: Helper,
	offStick: Helper,
	offLens: Helper,
	onHazeEmitter: Helper,
	hazeWrites: Helper,
	sameLogs: Helper,
	withHeads: Helper,
	byFrame: Helper,
	isLoop: Helper,
	FLASH_HEADS: any,
	clearBus: Helper,
	withPoses: Helper,
	openLog: Helper,
	closeLog: Helper,
}

function RaveMock.new(suite: RaveSuite.Suite): Mock
	local state = RaveRoblox.state
	local openLog = RaveRoblox.openLog
	local closeLog = RaveRoblox.closeLog
	local logWrite = RaveRoblox.logWrite
	local wanted = RaveRoblox.wanted
	local propTarget = RaveRoblox.propTarget
	local targetsOf = RaveRoblox.targetsOf
	local targetFilter = RaveRoblox.targetFilter
	local lineHead = RaveRoblox.lineHead
	local rigSrc = suite.rigSrc
	local baseSrc = suite.baseSrc
	local raveSrc = suite.raveSrc
	local partSrcs = suite.partSrcs
	local clubPartSrcs = suite.clubPartSrcs
	local RAVE_PARTS = suite.RAVE_PARTS
	local CLUB_PARTS = suite.CLUB_PARTS
	local enumProxy = suite.enumProxy
	local GLOBALS = suite.GLOBALS
	local Kit = suite.Kit
	local Plan = suite.Plan
	local CLIENT = suite.CLIENT
	local data = RaveRoblox.data
	local signal = RaveRoblox.signal
	local methods = RaveRoblox.methods
	local new = RaveRoblox.new
	local put = RaveRoblox.put
	local v3 = RaveRoblox.v3
	local Vector3 = RaveRoblox.Vector3
	local cframe = RaveRoblox.cframe
	local color = RaveRoblox.color
	local NumberSequence = RaveRoblox.NumberSequence
	local ColorSequence = RaveRoblox.ColorSequence
	-- one world: workspace's Dalbit.Building with the Rig (its ClubRig script and parts), ReplicatedStorage (ClubLife with
	-- Kit's client values, SkySync, DalbitClub with the modules and RaveRig), the local player
	local TRACK_CLUB = Kit.Sound.Playlists.Eclipse[1]
	local TRACK_HARD = Kit.Sound.Party.Eclipse[1]
	local TEST_MAP = "4 drop, 14 break, 18 build, 22 drop, 32 break"
	local RIG_ATTRS = {
		PanSpeed = 90,
		TiltSpeed = 90,
		SpeedMin = 0.3,
		TiltMax = 60,
		ScanPeriod = 7,
		ScanRatio = 1.3,
		SpreadMin = 0.4,
		VipPeriod = 20,
		HeadMin = 0.2,
		HeadFlash = 1,
		HeadBrightness = 3,
		White = color(1, 1, 1),
		LensWhite = color(1, 1, 1),
		WashA = color(0.5, 0, 1),
		WashB = color(0, 0, 1),
		LensA = color(0.6, 0.1, 1),
		LensB = color(0.1, 0.1, 1),
		WashAngle = 90,
		WashRange = 20,
		WashLevel = 0.3,
		WashLens = 0.2,
		BurstAngle = 30,
		CoreTurn = 6,
		CoreSharp = 4,
		PhraseMin = 16,
		PhraseMax = 32,
		WashFade = 2,
		BeamT = 0.6,
		BeamGlowT = 0.8,
		BeamGlowW = 2,
		BeamClear = 6,
		LensR = 0.3,
		HazeBrightness = 1,
		BeamCoreW = 1,
		HazeBurst = 0.5,
		BeamSoft = 0.3,
		BeamSwell = 0.6,
		BeamEase = 1,
		ParBrightness = 2,
		BeamCapLength = 20,
		BeamFadeSteps = 8,
		-- the older ClubRig the comparisons run (BASE) read the floor's rate here; today's build writes none
		FlashMaxRate = Kit.Detail.FLASH_CALM_RATE,
		FlashOn = Kit.ClubLife.Show.Flash.OnSeconds, -- the older ClubRigs and RaveRig read it; today's ClubRig reads Kit
		StrobeBrightness = 5,
		LevelSmooth = 0.1,
		PeakFall = 0.1,
		Quiet = 0.01,
		DropFast = 0.2,
		DropSlow = 3,
		DropRatio = 1.6,
		DropTime = 1,
		DropCooldown = 8,
		Dim = Kit.Detail.LED_DIM,
		LedMode = 8,
		LedWave = 2,
		LedBrightness = 1,
		LaserFan = Kit.Detail.LASER_FAN,
		LaserTilt = Kit.Detail.LASER_TILT,
		LaserTiltPeriod = 9,
		LaserRise = 2,
		LaserMax = 60,
		LaserMinY = 5,
		LaserSweep = Kit.Detail.LASER_SWEEP,
		LaserPeriod = 5,
		GlassChase = 3,
		MotionSmooth = 2,
		LedSmooth = 0.5,
		HeadEase = 0.2,
		ClockResync = 5,
		LedBase = 0.15,
		LedKnee = 0.6,
		LedPeak = 0.5,
		HeadRange = 30,
		LeakBrightness = 1,
		PitBox = cframe(v3(0, -2, 0)),
		PitSize = v3(38, 0, 72),
		-- the same pit as its corners, under the names the one-file ClubRig revision the tests run (rave.sh's BASE) reads
		PitMin = v3(-19, -2, -36),
		PitMax = v3(19, -2, 36),
		GlowMin = Kit.Detail.HALO_GLOW_MIN,
		LevelLo = 0.05,
		LevelHi = 0.2,
		SwellTau = 4,
		CoronaGlow = Kit.Detail.CORONA_GLOW,
		CoronaBrightness = 1,
		LaserFade = 1,
		LaserT = Kit.Detail.LASER_T,
		BurstRatio = 1.3,
		BurstSwell = 0.5,
		BurstHold = 4,
		BurstCool = 8,
	}

	-- the loop's built colour (the LED white), one object, so a restore is checked by identity; the lasers' built blue, and
	-- their lenses' (the build's ClubBlue, the rig's LensB)
	local LED_WHITE = color(1, 1, 1)
	local BUILT_BLUE = ColorSequence.new(color(0.1, 0.25, 1))
	local BUILT_LENS = RIG_ATTRS.LensB

	-- RaveShow, its show's scene the given one (a scene, or a function of the song time; nil: the plan's), so a run picks
	-- the room's scene
	local function sceneShow(scene: any): any
		if scene == nil then
			return RaveShow
		end
		return setmetatable({
			new = function(deps: any)
				local built = RaveShow.new(deps)
				if built.ok then
					built.value.sceneAt = function(_: any, t: any)
						return if type(scene) == "function" then scene(t) else scene
					end
				end
				return built
			end,
		}, { __index = RaveShow })
	end
	-- RaveRigRoom, with frames (fake(h, c) -> lasers?, arch?) fed through its seam in place of the generators' after each
	-- step (nil: the module as it is)
	local function roomModule(frames: any): any
		if frames == nil then
			return RaveRigRoom
		end
		return setmetatable({
			step = function(h: any, ctx: any, c: any, ...)
				RaveRigRoom.step(h, ctx, c, ...)
				local lasers, arch = frames(h, c)
				RaveRigRoom.feed(h, c, lasers, arch)
			end,
		}, { __index = RaveRigRoom })
	end

	-- Kit with Kit.ClubLife.Show's fields overridden (every other value the repo's)
	local function withShow(fields: { [string]: any })
		local show = setmetatable(table.clone(fields), { __index = Kit.ClubLife.Show })
		local life = setmetatable({ Show = show }, { __index = Kit.ClubLife })
		-- the ECLIPSE venue's Show is Kit.ClubLife.Show (one table, two names), so the venue runner reads the same
		local eclipse = setmetatable({ Show = show }, { __index = Kit.ShowVenues[VenueNames.Default] })
		local venues = setmetatable({ [VenueNames.Default] = eclipse }, { __index = Kit.ShowVenues })
		return setmetatable({ ClubLife = life, ShowVenues = venues }, { __index = Kit })
	end
	-- a Kit view with the flash cap at the floor. The older ClubRig the comparisons run (BASE) has one
	-- rate, FlashMaxRate, the floor's value, so a run beside it takes opts.floorCap to compare writes at one rate
	local function atFloor(kit: any)
		local calm = Kit.Detail.FLASH_CALM_RATE
		local flash = setmetatable({ MaxRate = calm }, { __index = kit.ClubLife.Show.Flash })
		local show = setmetatable({ Flash = flash }, { __index = kit.ClubLife.Show })
		local life = setmetatable({ Show = show }, { __index = kit.ClubLife })
		local detail = setmetatable({ FLASH_CAP_RATE = calm }, { __index = kit.Detail })
		return setmetatable({ ClubLife = life, Detail = detail }, { __index = kit })
	end
	-- the room's families (brief 41 item 20) off and on: the runs of today's code take them off
	local ROOM_OFF = table.freeze({ Lasers = false, Loop = false })
	local ROOM_ON = table.freeze({ Lasers = true, Loop = true })
	local KIT_TODAY = withShow({ Families = ROOM_OFF })
	-- the VIP inlay's tiles in a world with opts.room: the Build's tiles 1 to ROOM_TILES, in that child order unless
	-- opts.tiles lists the Build's numbers in child order
	local ROOM_TILES = 3
	-- the Build's VIP tile k's centre (Club.vipDanceFloor's grid: columns outside, rows inside), in world X and Z
	local function tileAt(k: number)
		local r, s, n = Plan.CLUB_VIP_DANCE, Plan.VIP_DANCE_TILE, Plan.VIP_DANCE_TILES
		local column, row = (k - 1) // n[2], (k - 1) % n[2]
		return v3(r[1] + (column + 0.5) * s, 0, -(r[2] + (row + 0.5) * s))
	end

	-- kit with ECLIPSE's laser engine off (its Booth and Walls sets not live, every other value kit's): the worlds here
	-- run ClubRig's and the rave's laser sweep, the path ECLIPSE takes while Kit's switch is off (brief 55 item 5). The
	-- engine's path, live in the repo's Kit, is the laser suites' (laser_stadium, laser_aims' club engine test)
	local function sweepKit(kit: any): any
		local names = Kit.LaserRigNames.Set
		local entry = table.clone(kit.ShowVenues[VenueNames.Default])
		local rig = table.clone(entry.Rig)
		local sets = table.clone(rig.Sets)
		for _, name in { names.Booth, names.Walls } do
			local set = table.clone(sets[name])
			set.Live = false
			sets[name] = set
		end
		rig.Sets = sets
		entry.Rig = rig
		local venues = table.clone(kit.ShowVenues)
		venues[VenueNames.Default] = entry
		return setmetatable({ ShowVenues = venues }, { __index = kit })
	end

	-- the place's MixOnAir where no player DJ venue plays ECLIPSE's zone: no composer, so the rig follows the house alone
	local NO_AIR = table.freeze({
		new = function(): any
			return nil
		end,
	})

	local function world(opts: any)
		local w = { handlers = {}, deferred = {}, time = 0 }
		local game = new("DataModel", "game")
		local ws = new("Workspace", "Workspace", game)
		function methods.GetServerTimeNow()
			return w.time
		end
		function methods.Raycast()
			return nil
		end
		function methods.BulkMoveTo(_: any, parts: any, frames: any)
			local log = state.log
			if state.posesOn and log then
				for i, p in parts do
					local target = propTarget(p, "Pose")
					if wanted(target) then
						logWrite(log, target, tostring(frames[i]))
					end
				end
			end
		end
		function methods.GetPlayers()
			return {}
		end
		-- the rig's box (ClubRig's distance gate): a unit box at the origin; the world has no camera, so the gate has no
		-- distance and the frames run
		function methods.GetBoundingBox()
			return cframe(v3(0, 0, 0)), v3(1, 1, 1)
		end
		local rs = new("ReplicatedStorage", "ReplicatedStorage", game)
		local players = new("Players", "Players", game)
		local lp = new("Player", "LocalPlayer", players)
		put(players, "LocalPlayer", lp)
		local runService = new("RunService", "RunService", game)
		local rendered = signal()
		put(runService, "RenderStepped", rendered)
		w.rendered, w.runService = rendered, runService
		-- CollectionService: the instances by tag (w.tagged, which a test fills before RaveRig runs) and one added and one
		-- removed signal for every tag (the tests use one tag, VenueNames.Tag.Rig)
		local collection = new("CollectionService", "CollectionService", game)
		w.tagged, w.tagAdded, w.tagRemoved = {}, signal(), signal()
		function methods.GetTagged(_: any, tag: any)
			return table.clone(w.tagged[tag] or {})
		end
		function methods.GetInstanceAddedSignal()
			return w.tagAdded
		end
		function methods.GetInstanceRemovedSignal()
			return w.tagRemoved
		end
		-- the warnings the scripts give (a list a test reads)
		w.warns = {}
		local services =
			{ RunService = runService, ReplicatedStorage = rs, Players = players, CollectionService = collection }
		function methods.GetService(_: any, name: any)
			return assert(services[name], "GetService " .. name)
		end
		-- ClubLife: Kit's client values, the test's maps and tempo
		local life = new("Configuration", "ClubLife", rs)
		for k, v in CLIENT do
			-- Kit's colours (the shim's plain tables) as the mock's Color3
			data[life].attrs[k] = type(v) == "table" and v.R and color(v.R, v.G, v.B) or v
		end
		-- the club's box (ClubLife.server's, in the plate's terms: X plan x, Y plan y, Z plan z), round the mock's pit, for
		-- the silhouette haze's field
		data[life].attrs.ClubMin, data[life].attrs.ClubMax = v3(-60, -80, -2), v3(60, 80, 18)
		-- the cones' bus is the module's, shared by every world: none carried over from the last
		ClubRave.bus.active = false
		local busTables: { any } =
			{ ClubRave.bus.heads, ClubRave.bus.aim, ClubRave.bus.headWhite, ClubRave.bus.pars, ClubRave.bus.parWhite }
		for _, t in busTables do
			table.clear(t)
		end
		-- the room's families (brief 41 item 20), nil: ClubRig's own
		local bus0 = ClubRave.bus
		bus0.strobe, bus0.wash, bus0.led, bus0.vip, bus0.haze = nil, nil, nil, nil, nil
		-- with opts.conesOff, Kit's Cones.Enabled switch off
		if opts.conesOff then
			data[life].attrs[ClubRave.CONE_PREFIX .. "Enabled"] = false
		end
		data[life].attrs["CueMap_" .. TRACK_CLUB] = TEST_MAP
		data[life].attrs["CueMap_" .. TRACK_HARD] = TEST_MAP
		if opts.tempo then
			data[life].attrs["Tempo_" .. TRACK_HARD] = opts.tempo
			data[life].attrs["Tempo_" .. TRACK_CLUB] = opts.tempo
		end
		local sky = new("Configuration", "SkySync", rs)
		data[sky].attrs.Event = opts.event == true
		data[lp].attrs[CLIENT.ReduceMotion] = opts.calm == true
		local club = new("Folder", "DalbitClub", rs)
		-- with opts.violet, HaloShow's violet is at least that (so the colour runs whatever its patterns give)
		local haloModule: any = HaloShow
		if opts.violet then
			haloModule = {
				RINGS = HaloShow.RINGS,
				params = HaloShow.params,
				glow = function(...)
					local g, v = HaloShow.glow(...)
					return g, math.max(v or 0, opts.violet)
				end,
			}
		end
		for name, m in
			{
				ClubCues = ClubCues,
				ClubRave = ClubRave,
				HaloShow = haloModule,
				ConePlaces = ConePlaces,
				RigCache = RigCache,
				RaveRigNames = RaveRigNames,
				ClubFixtures = ClubFixtures,
				ClubRigLocator = { acquire = ClubRigLocator.forWorkspace((ws :: unknown) :: Instance, PlaceNames) },
				ClubClientNames = ClubClientNames,
				ClubMusic = ClubMusic,
				ClubLightsNames = ClubLightsNames,
				ClubNames = ClubNames,
				ClubSweep = ClubSweep,
				ClubWarn = ClubWarn,
				InlayTiles = InlayTiles,
				RaveShow = sceneShow(opts.scene),
				RaveHeadCues = RaveHeadCues,
				EclipseManifest = EclipseManifest,
				EclipseRoom = EclipseRoom,
				VenueTrack = VenueTrack,
				EclipseShow = EclipseShow,
				EclipseShowNames = EclipseShowNames,
				RaveRigRoom = roomModule(opts.frames),
				RoomLights = RoomLights,
				RaveNames = RaveNames,
				RoomHaze = RoomHaze,
				HazeSwell = HazeSwell,
				RoomBus = RoomBus,
				RigFamilies = RigFamilies,
				VenueNames = VenueNames,
				PreparedTracks = PreparedTracks,
				VenueRigs = VenueRigs,
				RaveBuses = RaveBuses,
				BusColour = BusColour,
				StepTint = StepTint,
				-- the pattern slot's lamps' rules (ClubRig's parts and RigClub read them; no pattern plays here)
				CoordVenueLamps = CoordVenueLamps,
				VenueShow = VenueShow,
				VenueShows = VenueShows,
				VenueStep = VenueStep,
				VenueBeams = VenueBeams,
				-- the drive for a rig with no ClubRig (the stadium's): opts.stadium (rave_runner's stand-in), else none, every
				-- rig here carrying ClubRig, so RaveRig never starts it and a start fails the test
				RigStadium = opts.stadium or {
					start = function()
						error("RaveRig started RigStadium for a rig carrying ClubRig")
					end,
				},
				-- the laser engine's ECLIPSE glue (RigClub's, only while Kit's Booth and Walls sets are live): no world here
				-- runs it, so a use fails the test
				EclipseLasers = engineOnly("EclipseLasers"),
				RigStadiumSetup = engineOnly("RigStadiumSetup"),
				StadiumLightsCues = engineOnly("StadiumLightsCues"),
				VenueAt = VenueAt,
				-- a venue's frame as its lasers take it (RigClub hands ECLIPSE's in)
				VenueFrame = VenueFrame,
				-- the saved show data's points on the rig's place (RaveRigCones' heads)
				SavedFrame = SavedFrame,
				-- the venue plan finder; no rig here names a Plan (every venue runs on the house Plan), so a lookup fails the test
				VenuePlans = {
					find = function()
						error("RaveRig looked up a venue plan module")
					end,
				},
			}
		do
			local ms = new("ModuleScript", name :: any, club)
			data[ms].module = m
		end
		-- RaveRig's parts and ClubRig's, from their sources (run in the mock's globals on their first require)
		for k, name in RAVE_PARTS do
			local ms = new("ModuleScript", name, club)
			data[ms].source, data[ms].sourceName = partSrcs[k], name
		end
		for k, name in CLUB_PARTS do
			local ms = new("ModuleScript", name, club)
			data[ms].source, data[ms].sourceName = clubPartSrcs[k], name
		end
		-- the show core's logged analyses (RaveRig builds the heads' show from them with Kit.ClubLife.Show.Heads)
		local showFolder = new("Folder", "Show", club)
		data[new("ModuleScript", "TrackData", showFolder)].module = TrackData
		-- the room generators' types (LaserAims requires them for its room frames)
		data[new("ModuleScript", "RoomTypes", showFolder)].module = RoomTypes
		-- the room's show (RigClub's engine glue types its frames by it)
		data[new("ModuleScript", "RoomShow", showFolder)].module = RoomShow
		-- the laser engine's venue inputs (RigClub and ClubRigLasers read ECLIPSE's switch, LaserVenueInput.eclipseLive)
		data[new("ModuleScript", "LaserVenueInput", new("Folder", "Laser", showFolder))].module = LaserVenueInput
		-- the show core's types (RaveRigVenue requires them for the session's records)
		data[new("ModuleScript", "ShowTypes", showFolder)].module = ShowTypes
		-- the flash limiter and the room's names (ClubRig keys each lamp's flash limit by them)
		data[new("ModuleScript", "FlashGuard", showFolder)].module = FlashGuard
		data[new("ModuleScript", "RoomNames", showFolder)].module = RoomNames
		-- the coordination layer's names and sites (ClubRig's parts name the lamp layers and LED elements by them)
		local coordFolder = new("Folder", "Coord", showFolder)
		data[new("ModuleScript", "CoordNames", coordFolder)].module = CoordNames
		data[new("ModuleScript", "CoordSites", coordFolder)].module = CoordSites
		-- the player DJ's on-air module (RaveRig's PlayerOnAir finds DalbitPlayer.MixOnAir by name): opts.onAir (a test's
		-- stand-in for MixOnAir), else one for a place where no player DJ venue plays ECLIPSE's zone (new gives nil)
		local playerDj = new("Folder", "DalbitPlayer", rs)
		data[new("ModuleScript", "MixOnAir", playerDj)].module = opts.onAir or NO_AIR
		-- the listener clock (ClubRigLevels and ClubLightsRig read it): the world's own time, undelayed
		local mixFolder = new("Folder", "DalbitMix", rs)
		data[new("ModuleScript", "ListenerClock", mixFolder)].module = {
			now = function(): number
				return w.time
			end,
		}
		-- the sound system's names (RaveRig reads the set's Track by them)
		data[new("ModuleScript", "SoundNames", new("Folder", "DalbitSound", rs))].module = SoundNames
		-- the build's names (ClubRig reads the rig's parts and attributes by BuildNames.Rig)
		local shared = new("Folder", "DalbitShared", rs)
		data[new("ModuleScript", "BuildNames", shared)].module = BuildNames
		-- the building frame (RigClub's and ClubRigFixtures' plan angles: world directions in the plate's terms)
		data[new("ModuleScript", "BuildingFrame", shared)].module = BuildingFrame
		-- the place's names (RaveRig finds a venue's Plan module in the shared folder PlaceNames.Shared names)
		data[new("ModuleScript", "PlaceNames", shared)].module = PlaceNames
		-- Kit and Plan (RaveRig reads Kit.ClubLife.Show.Heads and .Families; with opts.kit, that Kit in place of the repo's
		-- with the room's families off), its Building Kit.Site (Kit.world's mapping, which the worlds lay the rig out in):
		-- the parities against BASE (a frame-unaware ClubRig) and rave_golden hold only on that frame
		local kit = setmetatable({ Building = Kit.Site }, { __index = sweepKit(opts.kit or KIT_TODAY) })
		data[new("ModuleScript", "Kit", shared)].module = if opts.floorCap then atFloor(kit) else kit
		data[new("ModuleScript", "Plan", shared)].module = Plan
		data[new("ModuleScript", "Scope", shared)].module = Scope
		data[new("ModuleScript", "ProximityGate", shared)].module = ProximityGate
		-- the rig
		local building = new("Folder", "Building", new("Folder", "Dalbit", ws))
		local rig = new("Model", "Rig", new("Folder", "Eclipse", building))
		local headsFolder = new("Folder", "Heads", rig)
		-- with opts.floods, Kit's floods alone (the last heads by number, so here every one), each lit and showing its
		-- beams as built (their attachments at the lens, as a head's, so with Kit's cones on they run as heads), and the
		-- DJ front light
		if opts.floods then
			for i = 1, CLIENT.RaveCone_Floods do
				local pan = new("Model", "Pan", new("Model", "Head_" .. i, headsFolder))
				local tilt = new("Model", "Tilt", pan)
				data[pan].attrs.Pivot = cframe(v3(4 * i, 14, 0))
				data[tilt].attrs.Pivot = cframe(v3(4 * i, 13, 0))
				local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(4 * i, 12, 0)), Transparency = 0 })
				new("SpotLight", "SpotLight", lens, { Enabled = true, Brightness = 3 })
				new("Attachment", "Origin", lens, { Position = v3(0, 0, 0) })
				new("Attachment", "End", lens, { Position = v3(0, 0, 0) })
				new("Beam", "Core", lens, { Enabled = true })
				new("Beam", "Glow", lens, { Enabled = true })
			end
		end
		-- with opts.heads, a head at each of its plan places (x, z) for ClubRig and RaveRig both: Pan and Tilt pivots, a
		-- lens with its light and its beams
		for i, q in opts.heads or {} do
			local pan = new("Model", "Pan", new("Model", "Head_" .. i, headsFolder))
			local tilt = new("Model", "Tilt", pan)
			data[pan].attrs.Pivot = cframe(v3(q[1], 14, q[2]))
			data[tilt].attrs.Pivot = cframe(v3(q[1], 13, q[2]))
			local lens = new("Part", "Lens", tilt, { CFrame = cframe(v3(q[1], 12, q[2])), Transparency = 0 })
			new("SpotLight", "SpotLight", lens, { Brightness = 0 })
			new("Attachment", "Origin", lens, { Position = v3(0, 0, 0) })
			new("Attachment", "End", lens, { Position = v3(0, 0, 0) })
			new("Beam", "Core", lens, { Enabled = false })
			new("Beam", "Glow", lens, { Enabled = false })
		end
		local strobes = new("Model", "Strobes", rig)
		for i = 1, 2 do
			local lens = new("Part", "Lens", new("Model", "Strobe_" .. i, strobes), { Transparency = 0.85 })
			new("SpotLight", "SpotLight", lens, { Brightness = 0 })
		end
		local lasers = new("Model", "Lasers", rig)
		for i = 1, 2 do
			local lens = new(
				"Part",
				"Lens",
				new("Model", "Laser_" .. i, lasers),
				{ CFrame = cframe(v3(10 * i, 8, 0)), Color = BUILT_LENS, Transparency = 0 }
			)
			local origin = new("Attachment", "Origin", lens, { Position = v3(0.05, 0, 0) })
			for k = 1, 7 do
				local target = new("Attachment", "Target", lens, { Position = v3(10, 1, 0) })
				data[target].attrs.Index = k
				new("Beam", "Beam", lens, {
					Attachment0 = origin,
					Attachment1 = target,
					Width0 = 0.05,
					Width1 = 0.05,
					Enabled = false,
					Brightness = 1,
					Color = BUILT_BLUE,
				})
			end
		end
		local wall = new("Model", "LedWall", rig)
		data[wall].attrs.Cols, data[wall].attrs.Rows = 2, 1
		for col = 1, 2 do
			local p = new("Part", "Panel", wall)
			data[p].attrs.Col, data[p].attrs.Row = col, 1
		end
		new("SurfaceLight", "Light", new("Part", "LedBacking", wall))
		local glassLines = new("Model", "GlassLines", rig)
		for k = 1, 2 do
			data[new("Part", "Line", glassLines)].attrs.Order = k
		end
		local halo = new("Model", "Halo", rig)
		for r, radius in { 15, 8 } do
			local ring = new("Model", "Ring_" .. r, halo)
			for k = 0, 7 do
				local a = k * math.pi / 4
				new(
					"Part",
					"Glow",
					ring,
					{ Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)), Color = LED_WHITE }
				)
				new("Part", "Band", ring, { Position = v3(radius * math.cos(a), 13, -radius * math.sin(a)) })
			end
		end
		local corona = new("Model", "Corona", rig)
		for k = 0, 7 do
			local a = k * math.pi / 4
			new("Part", "Glow", corona, { Position = v3(19 * math.cos(a), 16, -19 * math.sin(a)), Color = LED_WHITE })
		end
		for k = 0, 1 do
			local carrier = new("Part", "Carrier", corona, { Position = v3(19 * math.cos(k * math.pi), 16, 0) })
			new("SurfaceLight", "Light", carrier, { Color = LED_WHITE })
		end
		local washModel = new("Model", "Wash", rig)
		-- the column over the pit: the haze's box, which the accent's patches drift through
		local hazeBox = new("Part", "HazeWash", washModel, { Position = v3(0, 6, 0), Size = v3(24, 8, 40) })
		new("ParticleEmitter", "Haze", hazeBox, { Rate = 4, Lifetime = { Max = 6 }, Enabled = false })
		-- the white mist round it (17o)
		local mistBox = new("Part", "HazeWash", washModel, { Position = v3(0, 4, 50), Size = v3(40, 4, 20) })
		new(
			"ParticleEmitter",
			"Mist",
			mistBox,
			{ Rate = 1, Brightness = 0.5, Color = ColorSequence.new(LED_WHITE), Enabled = true }
		)
		local pars = new("Model", "Pars", rig)
		-- three pars across the rig: either side of its middle line and on it (the cones' chase and mirror)
		for i, z in { -12, 12, 0 } do
			new(
				"SpotLight",
				"SpotLight",
				new("Part", "Lens", new("Model", "Par_" .. i, pars), { Position = v3(0, 12, z) })
			)
		end
		-- the ClubRig script and the set's player
		local cs = new("Script", "ClubRig", rig)
		for k, v in RIG_ATTRS do
			data[cs].attrs[k] = v
		end
		data[rig].attrs.Cue = opts.cue
		local music = new("AudioPlayer", "Music", nil, { TimePosition = 0, PlaybackSpeed = 1 })
		data[music].attrs.Track = opts.track
		new("ObjectValue", "Music", cs, { Value = music })
		-- with opts.room, the door's leak (its light) and the VIP inlay (ROOM_TILES tiles), which stream in (else absent)
		local leak = nil
		if opts.room then
			leak = new("Part", "DoorLeak", rig, { Transparency = 0.85 })
			new("SurfaceLight", "Light", leak, { Brightness = 0 })
			local inlay = new("Model", "VipDance", rig)
			local order = opts.tiles
			if order == nil then
				order = {}
				for k = 1, ROOM_TILES do
					order[k] = k
				end
			end
			for _, k in order do
				new("Part", "DanceTile", inlay, { Transparency = 0.85, Position = tileAt(k) })
			end
			new("ObjectValue", "VipDance", cs, { Value = inlay })
		end
		new("ObjectValue", "Door", cs, { Value = leak })
		if opts.floods then
			w.dj = new("SurfaceLight", "DjFront", new("Part", "Console", rig), { Brightness = 1, Color = LED_WHITE })
			new("ObjectValue", "DjLight", cs, { Value = w.dj })
		end
		local raveScript = new("Script", "RaveRig", club)
		w.game, w.ws, w.rig, w.music, w.life, w.sky, w.lp, w.club = game, ws, rig, music, life, sky, lp, club
		w.scripts = { ClubRig = cs, RaveRig = raveScript }
		w.analyzers = {}
		if opts.angles then
			w.angles = function(x: any, y: any, z: any)
				return cframe(v3(x, y, z))
			end
		end
		return w
	end

	-- the mock's globals in world w for the script or module s: its string requires resolve from s's parent, and a module
	-- with a source (one of RAVE_PARTS) runs in the same globals, as s's sibling, on its first require
	local envFor: Helper
	envFor = function(w: any, s: any)
		return setmetatable({
			game = w.game,
			workspace = w.ws,
			script = s,
			require = function(m: any)
				-- a string require ("./Name" a sibling, "../Folder/Name" one in the parent's folder), as Roblox's
				if type(m) == "string" then
					local at = s.Parent
					for part in string.gmatch(m, "[^/]+") do
						if part == ".." then
							at = data[at].parent
						elseif part ~= "." then
							at = methods.FindFirstChild(at, part)
						end
					end
					m = at
				end
				local d = data[m]
				if d ~= nil and d.module == nil and d.source ~= nil then
					local f = assert(loadstring(d.source, d.sourceName))
					setfenv(f, envFor(w, m))
					d.module = f()
				end
				return assert(d and d.module, "require " .. tostring(m))
			end,
			Instance = {
				new = function(class: any)
					local o = new(class, class)
					if class == "AudioAnalyzer" then
						put(o, "RmsLevel", 0)
						table.insert(w.analyzers, o)
					end
					return o
				end,
			},
			Vector3 = Vector3,
			Color3 = { new = color },
			NumberSequence = NumberSequence,
			ColorSequence = ColorSequence,
			NumberRange = RaveRoblox.NumberRange,
			Vector2 = RaveRoblox.Vector2,
			CFrame = {
				new = cframe,
				-- no turn, or with w.angles (opts.angles) the angles as a position, so a pose's writes carry its turns
				Angles = w.angles or function()
					return cframe(Vector3.zero)
				end,
			},
			NumberSequenceKeypoint = {
				new = function(_: any, v: any)
					return v
				end,
			},
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Enum = enumProxy("Enum"),
			task = {
				defer = function(fn: any, ...)
					local args = table.pack(...)
					table.insert(w.deferred, {
						fn = function()
							fn(table.unpack(args, 1, args.n))
						end,
						writer = state.writer,
					})
				end,
				-- a yield is no wait offline: the deferred work runs on to its end
				wait = function() end,
			},
			warn = function(message: any)
				table.insert(w.warns, tostring(message))
			end,
		}, { __index = GLOBALS })
	end

	-- a script's source run in world w as `name`, its handlers labelled with it
	-- a ClubRig from before the building frame (BASE's) reads ClubLife's club box in world terms, so
	-- its world publishes the box as ClubLife then did: the plate box at the identity frame (Kit.world's X = x, Y = z,
	-- Z = -y)
	local function worldBox(w: any)
		local attrs = data[w.life].attrs
		local lo, hi = attrs.ClubMin, attrs.ClubMax
		attrs.ClubMin, attrs.ClubMax = v3(lo.X, lo.Z, -hi.Y), v3(hi.X, hi.Z, -lo.Y)
	end
	local function run(w: any, name: string, src: string)
		if src == baseSrc then
			worldBox(w)
		end
		local f = assert(loadstring(src, name))
		setfenv(f, envFor(w, w.scripts[name]))
		state.writer = name
		f()
		state.writer = "-"
	end

	-- the music's level at time t: a kick each beat at 120 BPM over a slow swell, the same in every run
	local function level(t: number): number
		local kick = (t * 2) % 1 < 0.08 and 0.25 or 0
		return 0.08 + 0.06 * (1 + math.sin(t / 3)) + kick
	end

	-- plays world w for `seconds` at 60 frames a second, or a frame time dt if given, from frame `from` (the music's
	-- TimePosition with it), the render steps bound (RaveRoblox.stepBound: by priority, ties in bind order or reversed),
	-- then the connected handlers in their connection order (or reversed), then the deferred work;
	-- `each(frame)` runs before each frame if given
	local DT = 1 / 60
	local function play(w: any, from: number, frames: number, reversed: boolean?, each: ((number) -> ())?, dt: number?)
		local step: number = if dt ~= nil then dt else DT
		for f = from, from + frames - 1 do
			state.frame = f
			w.time = f * step
			put(w.music, "TimePosition", f * step)
			for _, a in w.analyzers do
				put(a, "RmsLevel", level(f * step))
			end
			if each then
				each(f)
			end
			RaveRoblox.stepBound(w.runService, step, reversed)
			local hs = w.rendered.handlers
			local n = #hs
			for k = 1, n do
				local h = hs[reversed and n + 1 - k or k]
				if not h.off then
					state.writer = h.writer
					h.fn(step)
				end
			end
			local queue = w.deferred
			w.deferred = {}
			for _, d in queue do
				state.writer = d.writer
				d.fn()
			end
			state.writer = "-"
		end
	end

	local FRAMES = 8 * 60

	-- a run's writes (with a keep, those it passes): today's ClubRig alone, or the hooked ClubRig with RaveRig
	local function writes(opts: any, scripts: { string }, reversed: boolean?, keep: any?)
		local w = world(opts)
		for _, name in scripts do
			-- today's ClubRig and BASE's (Base, run as the ClubRig script)
			local src = name == "Base" and baseSrc or name == "ClubRig" and rigSrc or raveSrc
			run(w, if name == "Base" then "ClubRig" else name, src)
		end
		openLog(keep)
		play(w, 0, FRAMES, reversed)
		local out = closeLog()
		return out, w
	end
	-- fn with its results kept per its first two arguments (by identity, nil a key of its own): one run for tests that read
	-- the same run, so none may change what it returns
	local ONCE_NONE = {}
	local function once(fn: Helper): Helper
		local memo: { [any]: { [any]: any } } = {}
		return function(a: any?, b: any?)
			local ka: any, kb: any = if a == nil then ONCE_NONE else a, if b == nil then ONCE_NONE else b
			local byB = memo[ka]
			if byB == nil then
				byB = {}
				memo[ka] = byB
			end
			local kept = byB[kb]
			if kept == nil then
				kept = table.pack(fn(a, b))
				byB[kb] = kept
			end
			return table.unpack(kept, 1, kept.n)
		end
	end

	-- the lines off the pit's haze (the Wash model: its emitters and the accent's patches), which the silhouette haze
	-- (brief 18 item 50) runs at Density times today's rate at every level
	local offHaze = targetFilter(function(target: string): boolean
		-- (a patch's writes before it is parented read from its own name)
		return not (string.find(target, "%.Wash%.") ~= nil or string.find(target, "^Haze%a+%.") ~= nil)
	end)
	-- the lines off the wash colour ClubRig publishes for the glowsticks (brief 27: ClubLife's StickWashAttribute)
	local STICK_MARK = "%.ClubLife@" .. Kit.ClubLife.StickWashAttribute .. "$"
	local offStick = targetFilter(function(target: string): boolean
		return string.find(target, STICK_MARK) == nil
	end)
	-- the lines off the laser lenses' transparency, which ClubRig's hook writes with their beams (brief 19 item 12)
	local offLens = targetFilter(function(target: string): boolean
		return string.find(target, "%.Lasers%.[^%.]+%.Lens%.Transparency$") == nil
	end)
	-- the haze emitter's writes in a log, keyed by frame and property ("<frame> <prop>"), the patches' aside
	local onHazeEmitter = RaveRoblox.onTarget("%.Wash%.HazeWash%.Haze%.%a+$")
	local function hazeWrites(lines: { string }): { [string]: string }
		local out = {}
		for _, line in onHazeEmitter(lines) do
			local f: any, prop: any, v: any = string.match(line, "^(%d+) %S+ [^=]*%.Wash%.HazeWash%.Haze%.(%a+)=(.*)$")
			if f then
				out[f .. " " .. prop] = v
			end
		end
		return out
	end

	local function sameLogs(a: { string }, b: { string }, what: string)
		local i = RaveRoblox.firstDifference(a, b)
		if i ~= nil then
			error(
				what
					.. ": first difference at write "
					.. i
					.. ": '"
					.. tostring(a[i])
					.. "' vs '"
					.. tostring(b[i])
					.. "'",
				2
			)
		end
	end

	-- Kit with Kit.ClubLife.Show.Heads set to on (true: the heads through the show core, RaveShow; false: RaveRig's own
	-- cone maths), the room's families off
	local function withHeads(on: any)
		return withShow({ Heads = on, Families = ROOM_OFF })
	end

	-- per frame, the properties each writer set (attributes aside)
	local isAttribute = RaveRoblox.memoTarget(function(target: string): boolean
		return string.find(target, "@") ~= nil
	end)
	local function byFrame(lines: { string })
		local frames = {}
		local targets = targetsOf(lines)
		for i, line in lines do
			local target = targets[i]
			if not isAttribute(target) then
				local f: any, who: any = lineHead(line, target)
				frames[f] = frames[f] or {}
				frames[f][target] = frames[f][target] or {}
				frames[f][target][who] = true
			end
		end
		return frames
	end

	-- a write's target is the loop's (a halo glow line or the corona)
	local isLoop = RaveRoblox.memoTarget(function(target: string): boolean
		return string.find(target, "%.Halo%.") ~= nil or string.find(target, "%.Corona%.") ~= nil
	end)
	-- ---------------------------------------------------------------- the heads' own drop flash (the bus's headDown)
	-- heads at plan places round the mock rig (x, z), for ClubRig and RaveRig both (world's opts.heads)
	local FLASH_HEADS = { { 10, 0 }, { 8, -10 }, { 8, 10 }, { 0, -14 }, { 0, 14 }, { -8, -10 }, { -8, 10 } }
	-- the bus cleared, as RaveRigCones.off leaves it, so nothing a test scripted reaches the next
	local function clearBus()
		local bus = ClubRave.bus
		bus.active, bus.accel, bus.blend, bus.headDown, bus.headBoost = false, nil, nil, nil, nil
		bus.strobe, bus.wash, bus.led, bus.vip, bus.haze = nil, nil, nil, nil, nil
		table.clear(bus.heads)
		table.clear(bus.aim)
		table.clear(bus.headWhite)
		table.clear(bus.pars)
		table.clear(bus.parWhite)
	end

	-- runs fn with every BulkMoveTo logged (each part's path and its frame; world's BulkMoveTo writes them while posesOn),
	-- as a golden dump sees the poses
	local function withPoses(fn: Helper)
		state.posesOn = true
		local ok, err = pcall(fn)
		state.posesOn = false
		if not ok then
			error(err, 0)
		end
	end

	return {
		TRACK_CLUB = TRACK_CLUB,
		TRACK_HARD = TRACK_HARD,
		TEST_MAP = TEST_MAP,
		RIG_ATTRS = RIG_ATTRS,
		LED_WHITE = LED_WHITE,
		BUILT_BLUE = BUILT_BLUE,
		BUILT_LENS = BUILT_LENS,
		sceneShow = sceneShow,
		roomModule = roomModule,
		withShow = withShow,
		ROOM_OFF = ROOM_OFF,
		ROOM_ON = ROOM_ON,
		KIT_TODAY = KIT_TODAY,
		ROOM_TILES = ROOM_TILES,
		tileAt = tileAt,
		world = world,
		envFor = envFor,
		run = run,
		level = level,
		DT = DT,
		play = play,
		FRAMES = FRAMES,
		writes = writes,
		once = once,
		offHaze = offHaze,
		offStick = offStick,
		offLens = offLens,
		onHazeEmitter = onHazeEmitter,
		hazeWrites = hazeWrites,
		sameLogs = sameLogs,
		withHeads = withHeads,
		byFrame = byFrame,
		isLoop = isLoop,
		FLASH_HEADS = FLASH_HEADS,
		clearBus = clearBus,
		withPoses = withPoses,
		openLog = openLog,
		closeLog = closeLog,
	}
end

return table.freeze(RaveMock)
