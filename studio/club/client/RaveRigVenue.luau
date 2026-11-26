--!strict
-- A show rig's venue show session (brief 41 items 16, 20 and 21, docs/detail-notes/show-control/venues.md section 4),
-- for RaveRig's runner on each client: it builds the rig's one VenueShow from its Kit.ShowVenues entry, which the rig
-- session (RigSession, deps.show) then reads through its VenueStep, so the venue's show compiles once per track.
--   RaveRigVenue.start(deps) -> Handle?
--     deps.venueId, deps.venue: the rig's venue id and its Kit.ShowVenues entry; deps.bus: its venue's bus (the heads'
--     BASELINE reads the levels the rig puts there); deps.module: the instance whose children are the venue's
--     modules (ReplicatedStorage.DalbitClub); deps.plan: the plan the venue's builders read (venues.md section 4: the
--     module the venue's Plan names, which the runner finds through VenueRigs.plan, else the house Plan); deps.beams:
--     the venue's beam limits (VenueBeams.of its entry); deps.warn: Roblox's warn. The session's values:
--       - manifest: the venue's Manifest builder module (deps.module's child named venue.Manifest, typed as
--         EclipseManifest's) over deps.plan, its heads' tilt cap the venue's (VenueBeams.manifest: deps.beams'
--         headTiltMax, else the builder's);
--       - room: the venue's Room builder module (deps.module's child named venue.Room, typed as EclipseRoom's) over
--         deps.plan (VenueTrack.RoomVenue); nil, warned once, when the module isn't there or when the venue names
--         none while a Show.Families switch is on:
--         the heads still run and the room's families keep today's code (handle.room nil);
--       - trackCues: RaveShow.showCues of the venue's Show.Cues, the drops the room's semantic stream and events read
--         (the heads' cue list, RaveRigCones');
--       - hardTracks: Kit.Sound.Party[venue.Lists.Hard] (none, warned, when the venue has no such list);
--       - the heads' BASELINE light: RaveShow.baselineSource over the bus's head levels;
--       - speedScale: BASELINE's speed share scale, the Manifest module's speedScale(Kit.ClubLife.Rave.Cones, the
--         cones its build reads) when it exports one
--         (EclipseManifest's: its caps are the moments'), else OWN_CAPS (its caps are its renderer's own);
--       - kit: the venue's Kit view, VenueBeams.kit of Kit (ECLIPSE's Show is Kit.ClubLife.Show; the heads' Throw
--         deps.beams' headRange where the venue sets one), tracks: Show/TrackData, less the one track key
--         Workspace's EclipseShowNames.Attr.NoData names (read once here, EclipseShow.withhold, its line warned), so a
--         Play check runs that key as a listed track with no data.
--     The session loads published tracks lazily through PreparedTracks; startup performs no repertoire warm-up.
--     nil, warned once, with venue.Show.Heads off (the heads keep
--     today's code and nothing else reads a session yet), a Manifest module that isn't there or a BASELINE source
--     that can't be made
--   handle.session    the venue's VenueShow session
--   handle.stepper    its VenueStep, over handle.comfort (the rig writes reduceMotion and flashMaxRate each frame)
--   handle.manifest   the heads' manifest the session compiles
--   handle.kit        the venue's Kit view the session reads (the heads' renderer, RaveRigCones, reads the same)
--   handle.tracks     the logged analyses the session, its stepper and the heads' renderer read (deps' tracks above)
--   handle.room       the room values the session compiles (nil: none; the rig session then keeps RoomLights)
--   handle.fixtures   the venue's LED groups, inlay and lit bars, its Room builder's fixtures over the same plan, Kit and
--                     the bus's LED names: EclipseRoom.fixtures for ECLIPSE and SeoulRoom.fixtures for the
--                     stadium, both read by RigSession's RoomBus; nil with no Room builder (or its module missing) or one that exports no fixtures, so the
--                     LED and VIP writers stay off
--   handle.coord      the venue's pattern slot (brief 85: CoordVenue.new over the manifest and the venue's CoordVenueSites; nil with
--                     Kit.ShowCoord.Pattern.Enabled off), whose feed is the session's deps.coord (the room's flash plan
--                     takes the slot's laser fires) and which the rig's lasers, heads and landing light read
--   handle.stop()     the handle lifecycle hook (no background preparation to stop)
-- State: each handle's own; the module holds none. ModuleScript at ReplicatedStorage.DalbitClub.RaveRigVenue. Mirror of
-- studio/club/client/RaveRigVenue.luau.
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local EclipseShow = require("./EclipseShow")
local EclipseShowNames = require("./EclipseShowNames")
local RaveBuses = require("./RaveBuses")
local RaveShow = require("./RaveShow")
local RoomBus = require("./RoomBus")
local ShowTypes = require("./Show/ShowTypes")
local TrackData = require("./Show/TrackData")
local VenueBeams = require("./VenueBeams")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")
local VenueTrack = require("./VenueTrack")
local PreparedTracks = require("./PreparedTracks")
local Kit = require("../DalbitShared/Kit")
-- the pattern slot's glue (brief 85), loaded only with Kit.ShowCoord.Pattern.Enabled on (its lamps' rules,
-- CoordVenueLamps, load either way: the renderers read them)
local CoordVenue = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenue") else nil
local CoordVenueSites = if Kit.ShowCoord.Pattern.Enabled then require("./CoordVenueSites") else nil
type CoordHandle = typeof(require("./CoordVenue").NoHandle)

-- a venue's manifest builder module, typed by ECLIPSE's from its fixed place beside this module (a type only, never
-- run; P5): the module found by the venue's Manifest name is cast to it. Its build, and its BASELINE speed share scale
-- when its caps aren't its renderer's own (EclipseManifest's; SeoulManifest has none)
type ManifestBuilder = {
	build: typeof(require("./EclipseManifest").build),
	speedScale: typeof(require("./EclipseManifest").speedScale)?,
}
-- a venue's room builder module, typed by ECLIPSE's the same way: its build, and its fixtures when its room has LED
-- groups, an inlay or lit bars (EclipseRoom's and SeoulRoom's)
type RoomBuilder = {
	build: typeof(require("./EclipseRoom").build),
	fixtures: ((plan: VenuePlan, kit: typeof(Kit), led: RaveBuses.LedGroups) -> RoomBus.Fixtures)?,
}
-- the plan a venue's builders read, typed as the house Plan, ECLIPSE's builders' input, from its fixed place (a type
-- only, never run here; P5): a venue's own Plan module has its own builders' shape and is cast to this, as its
-- builder modules are cast to ECLIPSE's
export type VenuePlan = typeof(require("../DalbitShared/Plan"))
type TrackAnalysis = ShowTypes.TrackAnalysis

local MODULE = "RaveRigVenue"
-- BASELINE's speed share scale for a manifest whose caps are its renderer's own: the share as it is
local OWN_CAPS = 1

-- a venue's entry (Kit.ShowVenues' shape: ECLIPSE's)
export type Venue = typeof(Kit.ShowVenues.eclipse)
export type Deps = {
	venueId: string,
	venue: Venue,
	bus: ClubRave.Bus,
	module: Instance,
	plan: VenuePlan,
	beams: VenueBeams.Beams,
	warn: (message: string) -> (),
}
export type Handle = {
	session: VenueShow.Session,
	stepper: VenueStep.Stepper,
	manifest: ShowTypes.Manifest,
	kit: EclipseShow.KitInput,
	tracks: { [string]: TrackAnalysis },
	room: VenueTrack.RoomVenue?,
	fixtures: RoomBus.Fixtures?,
	comfort: ShowTypes.ComfortPolicy,
	-- the venue's pattern slot (brief 85; nil with Kit.ShowCoord.Pattern.Enabled off)
	coord: CoordHandle,
	stop: () -> (),
}

local RaveRigVenue = {}

-- the venue's manifest builder, or nil when its module isn't there
local function builderOf(deps: Deps): ManifestBuilder?
	local found = deps.module:FindFirstChild(deps.venue.Manifest)
	if found == nil or not found:IsA("ModuleScript") then
		return nil
	end
	return require(found :: ModuleScript) :: ManifestBuilder
end

-- the venue's room values and fixtures over plan, or nil (warned once) when it names no Room builder or the module
-- isn't there
local function roomOf(
	deps: Deps,
	plan: VenuePlan,
	warnOnce: ClubWarn.Warner
): (VenueTrack.RoomVenue?, RoomBus.Fixtures?)
	local name: string? = deps.venue.Room
	if name == nil then
		local families: { [string]: boolean } = deps.venue.Show.Families
		for _, on in families do
			if on then
				warnOnce("the venue names no Room builder; its room families keep today's code", deps.venueId)
				break
			end
		end
		return nil, nil
	end
	local found = deps.module:FindFirstChild(name)
	if found == nil or not found:IsA("ModuleScript") then
		warnOnce("the venue's Room module isn't there; its room keeps today's code", name)
		return nil, nil
	end
	local builder = require(found :: ModuleScript) :: RoomBuilder
	local fixtures = if builder.fixtures ~= nil then builder.fixtures(plan, Kit, deps.bus.LED) else nil
	return builder.build(plan, Kit, deps.warn), fixtures
end

-- the venue's hard set's track keys (none, warned, when Kit.Sound.Party has no such list)
local function hardOf(venue: Venue, warnOnce: ClubWarn.Warner): { string }
	local lists: { [string]: { string } } = Kit.Sound.Party
	local hard = lists[venue.Lists.Hard]
	if hard == nil then
		warnOnce("the venue's hard list names no Kit.Sound.Party list; every track plays the club set", venue.Id)
		return {}
	end
	return hard
end

-- The current venue lists define shipped coverage independently of which generated modules happen to exist.
local function requiredPrepared(venue: Venue, hard: { string }): { [string]: boolean }
	local required: { [string]: boolean } = {}
	local playlists: { [string]: { string } } = Kit.Sound.Playlists
	local club = playlists[venue.Lists.Club]
	if club ~= nil then
		for _, key in club do
			required[key] = true
		end
	end
	for _, key in hard do
		required[key] = true
	end
	return required
end

function RaveRigVenue.start(deps: Deps): Handle?
	local venue = deps.venue
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	if not venue.Show.Heads then
		warnOnce("the venue's heads are off; its rigs run no show session and keep today's code", deps.venueId)
		return nil
	end
	local builder = builderOf(deps)
	if builder == nil then
		warnOnce("the venue's Manifest module isn't there; its heads keep today's cones", venue.Manifest)
		return nil
	end
	local plan = deps.plan
	local manifest = VenueBeams.manifest(builder.build(plan, Kit), deps.beams, warnOnce)
	local kit = VenueBeams.kit(Kit, deps.beams)
	local bus = deps.bus
	local source = RaveShow.baselineSource(manifest, function(n: number): (number?, boolean)
		return bus.heads[n], bus.headWhite[n] == true
	end, deps.warn)
	if source == nil then
		return nil
	end
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = 0, reduceMotion = false }
	local room, fixtures = roomOf(deps, plan, warnOnce)
	-- a Play check's one track run as if it had no data (EclipseShowNames.Attr.NoData), warned when set
	local tracks, withheld = EclipseShow.withhold(TrackData, workspace:GetAttribute(EclipseShowNames.Attr.NoData))
	if withheld ~= nil then
		deps.warn(withheld)
	end
	local hard = hardOf(venue, warnOnce)
	local coord = if CoordVenue ~= nil and CoordVenueSites ~= nil
		then CoordVenue.new({
			venueId = deps.venueId,
			manifest = manifest,
			sites = CoordVenueSites.hook(
				deps.venueId,
				Kit.ShowVenues.eclipse.Id,
				Kit.ShowVenues.hanmadang.Id,
				plan,
				manifest,
				deps.warn
			),
			warn = deps.warn,
		})
		else nil
	local session = VenueShow.new({
		venueId = deps.venueId,
		show = venue.Show,
		kit = kit,
		manifest = manifest,
		hardTracks = hard,
		requiredPrepared = requiredPrepared(venue, hard),
		tracks = tracks,
		baselineSource = source,
		speedScale = if builder.speedScale ~= nil then builder.speedScale(Kit.ClubLife.Rave.Cones) else OWN_CAPS,
		room = room,
		trackCues = RaveShow.showCues(venue.Show.Cues, warnOnce),
		warn = deps.warn,
		numerics = function(key: string)
			return PreparedTracks.get(deps.venueId, key)
		end,
		coord = if CoordVenue ~= nil and coord ~= nil then CoordVenue.feed(coord) else nil,
	})
	return {
		session = session,
		stepper = VenueStep.new(session, tracks, comfort),
		manifest = manifest,
		kit = kit,
		tracks = tracks,
		room = room,
		fixtures = fixtures,
		comfort = comfort,
		coord = coord,
		stop = function() end,
	}
end

return table.freeze(RaveRigVenue)
