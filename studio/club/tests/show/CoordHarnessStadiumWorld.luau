--!strict
-- The stadium coordination harness's world (brief 85 round 2; not a suite): the stadium's real client runtime, run
-- offline on CoordHarnessStadiumRoblox's fakes with Kit's pattern slot and landing light on, over one real track.
--   CoordHarnessStadiumWorld.new(opts, ...) -> World, ... the suite's `...`: Kit's source, studio/npc/tests/kit.luau's
--   text, then each of SOURCES' files (studio/club/client/<name>.luau) in that order. It
--     - loads Kit through KitShim and views it with Kit.ShowCoord.Pattern.Enabled and Landing.Enabled true (the
--       committed Kit.luau stays off; every module that reads the flags at load reads this view);
--     - loads SOURCES' modules on first require in the fakes' globals, over CoordHarnessStadiumModules' pure ones, with
--       ListenerClock the harness's clock (now: the frames' seconds) in place of the mix's server clock;
--     - lays out what the stadium's runtime finds by name: ReplicatedStorage's shared folder with the venue's plan
--       module (SeoulShowPlan), the sky's folder with BowlRoof and SkyLit, the club's folder with the venue's Manifest and
--       Room modules (SeoulManifest, SeoulRoom), Lighting at noon (no dusk, so no wall breathes), the local player's
--       reduce motion (opts.reduce), the zone's music player tagged Kit.Sound.PlacedTag in the venue's zone, playing
--       opts.track, and the rig (CoordHarnessStadiumRig) in the zone, with the stadium's own LED walls (not the towers');
--     - starts the venue's show session as RaveRig does (RaveRigVenue.start over the venue's entry, its bus, the club's
--       folder, SeoulShowPlan and VenueBeams.of the entry) and the rig's session (RigStadium.start, no on-air source, no
--       sight: it runs every frame);
--     - a ring floor: workspace:Raycast hits the plan floor's plane (RigStadiumSetup.floorOf's height) for a ray that
--       reaches it going down, so the cones land and the lasers end there.
--   world.frame(t, dt): the music at song time t, one render frame of dt seconds: the render steps bound (RigSession's
--     frame; RaveRoblox.stepBound), then RenderStepped
--   world.seek(t): the music moved to t with no frame (the next frame reads it as a jump, VenueStep.jumped)
--   world.viewer(r): workspace.CurrentCamera a camera on the floor, r studs east (+X) of the heads' centre (the mean of
--     the rig's heads' Display plates) at a standing head's height (Plan.AVATAR_H) over floorY, as a player stands in
--     Play; nil: no camera (the default: the cones' beams don't dim near a viewer, StadiumCones.dim)
-- World fields: env, kit (the flags-on view), modules, rig (CoordHarnessStadiumRig's), show (the show handle), session,
-- plan, place, floorY, music, clock, venueId, track and trackAttr (the music's track attribute).
local CoordHarnessStadiumModules = require("./CoordHarnessStadiumModules")
local CoordHarnessStadiumRig = require("./CoordHarnessStadiumRig")
local CoordHarnessStadiumRoblox = require("./CoordHarnessStadiumRoblox")
local RaveRoblox = require("../RaveRoblox")
local PlaceNames = require("../../../build/PlaceNames")
local Plan = require("../../../build/Plan")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local BuildingFrame = require("../../../build/BuildingFrame")
local SkyNames = require("../../../sky/client/SkyNames")
local SoundNames = require("../../../sound/client/SoundNames")
local BeatMap = require("../../client/Show/BeatMap")
local ClubClientNames = require("../../client/ClubClientNames")
local CueMaps = require("../../client/CueMaps")
local StadiumRigNames = require("../../client/StadiumRigNames")
local TrackData = require("../../client/Show/TrackData")
local VenueConfig = require("../../VenueConfig")
local VenueFrame = require("../../client/VenueFrame")

type Fake = CoordHarnessStadiumRoblox.Fake

-- the runtime sources the world loads in the fakes' globals, in the suites' header order (studio/club/client/<name>.luau)
local SOURCES = table.freeze({
	"BeamCast",
	"ClubBeatPlace",
	"ClubBlasts",
	"ClubRigConfig",
	"ClubRigFixtures",
	"ClubRigLed",
	"ClubRigState",
	"CoordVenue",
	"DjLight",
	"LandingRig",
	"LaserAims",
	"LaserFan",
	"LaserSystem",
	"RaveRigState",
	"RaveRigVenue",
	"RigCache",
	"RigSession",
	"RigStadium",
	"RigStadiumSetup",
	"RigWatch",
	"StadiumBlasts",
	"StadiumCones",
	"StadiumDjLights",
	"StadiumFixtures",
	"StadiumHaze",
	"StadiumHeads",
	"StadiumLaserStops",
	"StadiumLasers",
	"StadiumLightsCues",
	"StadiumRig",
	"StadiumRings",
	"StadiumStrips",
	"StadiumStrobes",
	"VenueEvent",
	"VenueHere",
	"VenuePlans",
	"VenueStickWash",
})

local NAMES = table.freeze({
	Folder = "Folder",
	Configuration = "Configuration",
	Model = "Model",
	ModuleScript = "ModuleScript",
	AudioPlayer = "AudioPlayer",
	Part = "Part",
	Camera = "Camera",
	Club = "DalbitClub",
	Zone = "Zone",
	Floor = "Floor",
	Lighting = "Lighting",
	ReplicatedStorage = "ReplicatedStorage",
	Players = "Players",
	RunService = "RunService",
	ListenerClock = "ListenerClock",
	Kit = "Kit",
	Noon = 12,
	Long = 1e6,
})

export type Opts = { track: string, reduce: boolean?, sight: ((number) -> boolean)? }
export type World = {
	env: CoordHarnessStadiumRoblox.Env,
	kit: any,
	modules: { [any]: any },
	rig: CoordHarnessStadiumRig.Rig,
	show: any,
	session: any,
	plan: any,
	place: VenueFrame.Place,
	floorY: number,
	music: Fake,
	clock: { t: number },
	venueId: string,
	track: string,
	trackAttr: string,
	frame: (t: number, dt: number) -> (),
	seek: (t: number) -> (),
	viewer: (r: number?) -> (),
}

local CoordHarnessStadiumWorld = {}
CoordHarnessStadiumWorld.SOURCES = SOURCES

-- Kit with the pattern slot and the landing light on (brief 85 item 26's flags), every other value Kit's
local function flagsOn(Kit: any): any
	local coord = Kit.ShowCoord
	local pattern = table.clone(coord.Pattern)
	pattern.Enabled = true
	local landing = table.clone(coord.Landing)
	landing.Enabled = true
	local view = setmetatable({ Pattern = pattern, Landing = landing }, { __index = coord })
	return setmetatable({ ShowCoord = view }, { __index = Kit })
end

-- Kit's colours made the fakes' Color3 in place (Kit's stubs make them plain { R, G, B } tables, which have no Lerp):
-- each unfrozen table holding exactly those three numbers takes the fakes' Color3 metatable
local function colours(t: any, seen: { [any]: boolean }, meta: any)
	if seen[t] then
		return
	end
	seen[t] = true
	for _, v in t do
		if type(v) == "table" and getmetatable(v) == nil then
			local n = 0
			for _ in v do
				n += 1
			end
			if n == 3 and type(v.R) == "number" and type(v.G) == "number" and type(v.B) == "number" then
				if not table.isfrozen(v) then
					setmetatable(v, meta)
				end
			else
				colours(v, seen, meta)
			end
		end
	end
end

local function moduleScript(
	env: CoordHarnessStadiumRoblox.Env,
	modules: { [any]: any },
	name: string,
	parent: Fake,
	m: any
)
	local inst = env.new(NAMES.ModuleScript, name, parent)
	modules[inst] = m
end

-- the floor's plane: a ray going down that reaches floorY hits it, facing up
local function floorCast(env: CoordHarnessStadiumRoblox.Env, floorY: number, floor: Fake)
	local up = env.v3(0, 1, 0)
	env.raycast = function(origin: Fake, direction: Fake): Fake?
		if direction.Y >= 0 then
			return nil
		end
		local s = (floorY - origin.Y) / direction.Y
		if s < 0 or s > 1 then
			return nil
		end
		local at = origin + direction * s
		return { Position = at, Normal = up, Instance = floor, Distance = direction.Magnitude * s }
	end
end

-- the venue's Configuration as the server's VenueConfig publishes it, for what the rig reads (ClubBeatPlace's shared
-- beat, the cues' and blasts' waits): Kit.ClubLife.Client's values, the entry's own (VenueConfig.overrides) and its
-- lists' tempos and cue maps (VenueConfig.tracks); and DalbitPlayer.Emotes' prefixes (Kit.Emotes', which are
-- Kit.ClubLife's TempoAttribute and CueMapAttribute)
local function publish(env: CoordHarnessStadiumRoblox.Env, Kit: any, venue: any, replicated: Fake)
	local config = env.new(NAMES.Configuration, venue.Names.Config, replicated)
	local function put(name: string, value: any)
		if type(value) == "table" and value.R ~= nil then
			config:SetAttribute(name, env.color(value.R, value.G, value.B))
		else
			config:SetAttribute(name, value)
		end
	end
	for name, value in Kit.ClubLife.Client do
		put(name, value)
	end
	for name, value in VenueConfig.overrides(venue) do
		put(name, value)
	end
	local lists = { Kit.Sound.Playlists[venue.Lists.Club] or {}, Kit.Sound.Party[venue.Lists.Hard] or {} }
	local tracks = VenueConfig.tracks(lists, { Kit = Kit, TrackData = TrackData, CueMaps = CueMaps, BeatMap = BeatMap })
	for name, value in tracks do
		put(name, value)
	end
	local player = env.new(NAMES.Folder, ClubClientNames.Inst.DalbitPlayer, replicated)
	local emotes = env.new(NAMES.Folder, ClubClientNames.Inst.Emotes, player)
	emotes:SetAttribute(ClubClientNames.Emotes.TempoPrefix, Kit.ClubLife.TempoAttribute)
	emotes:SetAttribute(ClubClientNames.Emotes.CueMapPrefix, Kit.ClubLife.CueMapAttribute)
end

function CoordHarnessStadiumWorld.new(opts: Opts, ...: string): World
	local args = { ... }
	local kitSrc, stubsSrc = args[1], args[2]
	assert(#args == 2 + #SOURCES, "CoordHarnessStadiumWorld: pass Kit, the stubs and the sources its header lists")
	local sources: { [string]: string } = {}
	for i, name in SOURCES do
		sources[name] = args[2 + i]
	end
	local env = CoordHarnessStadiumRoblox.new()
	local loaded = require("../KitShim")(kitSrc, stubsSrc)
	colours(loaded, {}, getmetatable(env.color(0, 0, 0)))
	local Kit = flagsOn(loaded)
	local clock = { t = 0 }
	local modules: { [any]: any } = CoordHarnessStadiumModules.pure()
	modules[CoordHarnessStadiumModules.Shared .. NAMES.Kit] = Kit
	modules[CoordHarnessStadiumModules.Mix .. NAMES.ListenerClock] = {
		now = function(): number
			return clock.t
		end,
	}
	setmetatable(modules :: any, {
		__index = function(map: { [any]: any }, key: any): any
			local src = if type(key) == "string" then sources[key] else nil
			if src == nil then
				return nil
			end
			local m = env.load(src, key, map)
			rawset(map, key, m)
			return m
		end,
	})

	local venue = Kit.ShowVenues.hanmadang
	local venueId: string = venue.Id
	local replicated = env.service(NAMES.ReplicatedStorage)
	moduleScript(env, modules, venue.Plan, env.new(NAMES.Folder, PlaceNames.Shared, replicated), SeoulShowPlan)
	local sky = env.new(NAMES.Folder, SkyNames.Folder, replicated)
	moduleScript(env, modules, SkyNames.Module.BowlRoof, sky, require("../../../sky/client/BowlRoof"))
	moduleScript(env, modules, SkyNames.Module.SkyLit, sky, require("../../../sky/client/SkyLit"))
	local club = env.new(NAMES.Folder, NAMES.Club, replicated)
	moduleScript(env, modules, venue.Manifest, club, modules.SeoulManifest)
	moduleScript(env, modules, venue.Room, club, modules.SeoulRoom)
	env.service(NAMES.Lighting).ClockTime = NAMES.Noon
	local player = env.service(NAMES.Players).LocalPlayer
	player:SetAttribute(Kit.House.ReduceMotion, opts.reduce == true)

	local place = VenueFrame.place(BuildingFrame, VenueFrame.raised(Kit.Site, SeoulShowPlan.Root.z))
	local floorY = SeoulShowPlan.Root.z + SeoulShowPlan.Production.Spots.Floor.Z
	local zone = env.new(NAMES.Model, venue.Zone, env.workspace)
	floorCast(env, floorY, env.new(NAMES.Part, NAMES.Floor, zone))
	local bus = modules.RaveBuses.of(venueId)
	local fixtures = modules.SeoulRoom.fixtures(SeoulShowPlan, Kit, bus.LED)
	-- the stadium's own walls (the rig's runs, the bars' and reveals' rings and the stadium wall's lines); the towers'
	-- lines (SeoulShowPlan.Towers.ArchDomains) take the same path, far off, and aren't made, to keep a run's frames short
	local towers: { [string]: boolean } = {}
	for _, row in SeoulShowPlan.Towers.ArchDomains do
		towers[row.id] = true
	end
	local walls = {}
	for _, wall in fixtures.led.LedWalls do
		if not towers[wall.key] then
			table.insert(walls, wall)
		end
	end
	local rig = CoordHarnessStadiumRig.build({
		env = env,
		plan = SeoulShowPlan,
		place = place,
		parent = zone,
		walls = walls,
		stripNames = modules.StadiumStrips.Names,
		venueId = venueId,
	})
	local music = env.new(NAMES.AudioPlayer, NAMES.AudioPlayer, zone, {
		TimePosition = 0,
		TimeLength = NAMES.Long,
		PlaybackSpeed = 1,
		IsPlaying = true,
	})
	music:SetAttribute(Kit.Sound.PlacedZoneAttribute, venue.Zone)
	music:SetAttribute(SoundNames.Attr.Track, opts.track)
	env.tag(music, Kit.Sound.PlacedTag)

	local warn = env.globals.warn
	publish(env, Kit, venue, replicated)
	local beams = modules.VenueBeams.of(venue, modules.ClubWarn.new("CoordHarnessStadiumWorld", warn))
	local show = modules.RaveRigVenue.start({
		venueId = venueId,
		venue = venue,
		bus = bus,
		module = club,
		plan = SeoulShowPlan,
		beams = beams,
		warn = warn,
	})
	local session = modules.RigStadium.start({
		rig = rig.model,
		venueId = venueId,
		venue = venue,
		bus = bus,
		zone = zone,
		fallback = zone,
		track = SoundNames.Attr.Track,
		show = show,
		beams = beams,
		sight = opts.sight,
		warn = warn,
	})
	local rendered = env.service(NAMES.RunService).RenderStepped
	local world: World = {
		env = env,
		kit = Kit,
		modules = modules,
		rig = rig,
		show = show,
		session = session,
		plan = SeoulShowPlan,
		place = place,
		floorY = floorY,
		music = music,
		clock = clock,
		venueId = venueId,
		track = opts.track,
		trackAttr = SoundNames.Attr.Track,
		frame = function(t: number, dt: number)
			clock.t += dt
			music.TimePosition = t
			RaveRoblox.stepBound(env.service(NAMES.RunService), dt)
			env.fire(rendered, dt)
		end,
		seek = function(t: number)
			music.TimePosition = t
		end,
		viewer = function(r: number?)
			if r == nil then
				env.workspace.CurrentCamera = nil
				return
			end
			local sum, n = env.v3(0, 0, 0), 0
			for _, head in rig.heads do
				sum += head:FindFirstChild(StadiumRigNames.Display).CFrame.Position
				n += 1
			end
			local at = env.v3(sum.X / n + r, floorY + Plan.AVATAR_H, sum.Z / n)
			env.workspace.CurrentCamera =
				env.new(NAMES.Camera, NAMES.Camera, env.workspace, { CFrame = env.cframe(at) })
		end,
	}
	return world
end

return table.freeze(CoordHarnessStadiumWorld)
