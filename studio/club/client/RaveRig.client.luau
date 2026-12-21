--!strict
-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"), on each client. At Club (a club track on a normal
-- night) it runs HaloShow's calm patterns on the overhead loop (the halo's two glow lines and the corona); at Rave and
-- Event it also drives every laser beam on its own (its on and off, angle, sweep direction and speed), wider and faster
-- than the club show, and flashes the heads and strobes on the beat through ClubRig. At Normal (a staff cue other than
-- Music that is not a lease, or the player's reduce motion on) it writes nothing and ClubRig's show runs as it is.
-- Staff cues as leases (brief 41 item 20, RaveLevel's header): with any show family switch on (ClubRave.SHOW_SWITCHES
-- in Kit.ClubLife.Show, read once at start), the cues Off and Strobe keep the level and run as scoped overrides. Under
-- Off it asks the loop alone, writes the loop dark, puts the heads' and pars' levels at 0 on the bus (the heads' aims
-- going on), puffs no haze and hands the DJ front light back; under Strobe ClubRig's own Strobe flashes the heads and
-- strobes. With every switch off, every cue other than Music is Normal.
-- The pure half (the levels, the clock, the sections, the laser patterns) is ClubRave's; the loop's patterns and colour
-- are HaloShow's; its cache of the rig's parts and values RigCache's (the cones' places round the rig ConePlaces').
-- The level: Event while ReplicatedStorage.SkySync's event flag (ClubLife's EventAttribute names it) is on (the staff's
-- event mode), Rave while the club set's Track is one of the hard tracks (ClubLife's Rave_Hard) or while the local
-- player's ClubLightsNames.Player.Sweep is true (the staff's LASER SWEEP, which ClubLightsRig sets: every laser group
-- then sweeps in unison, RaveLasers' s.unison), else Club.
-- Ownership: it sets the rig attribute ClubLife's Rave_Own names (on this client only) to a scope: Rave_OwnLoop at
-- Club, Rave_OwnAll at Rave and Event. A ClubRig with the rave hook leaves it the loop (and, under Rave_OwnAll, the
-- lasers) and answers the scope on the attribute Rave_Yield names; only then does this script write them ("own"), so
-- the two never write one property in the same frame. Under Rave_OwnAll it flashes the heads and strobes by setting
-- the attribute Rave_Flash names to the level's FlashBoost for FlashOn seconds on each flash beat (ClubRig keeps
-- the flash cap and lights those flashes FlashBoost times as bright); at Club it never does. With no answer after
-- Rave_HookWait seconds (a ClubRig without the hook): at Rave and Event it writes the lasers and the loop after ClubRig
-- each frame instead ("over"), deferred from its RenderStepped handler, so they run once every RenderStepped handler
-- has, before the frame renders, with no beat flashes; at Club it leaves ClubRig's show.
-- The loop's colour: each Glow part (and each corona light) takes its built Color lerped toward ClubRig's LensA (the
-- ClubUv lens's violet) by HaloShow's violet, in Rave_ColorSteps steps, each colour made once, written only on a step
-- change. Handing anything back, in the frame it stops asking for it: the loop's, the beams' and the laser lenses'
-- built colours exactly (ClubRig never writes them) and the beams' built widths (nor those), and, after "over", the
-- beams' club transparency and the lenses' built one; ClubRig takes the rest again on its next frame.
-- The clock: a track with a published tempo (ClubLife's Tempo_<key>, BPM) runs on a beat grid anchored on its cue
-- map's first drop (the track's start with no drop in the map), beats = (TimePosition - anchor) * BPM / 60; any other
-- runs on ClubRig's Beat onsets (the rig's Beat reaching 1), the beat's length the last onset gap (Rave_NominalBeat
-- until there is one), re-anchored on each drop. A phrase is Rave_PhraseBeats beats. A beat faster than ClubRig's
-- Kit.Detail.FLASH_CALM_RATE is counted half time (ClubRave.tempoBeat, ClubRave.onset), so a beat's flash stays on the floor.
-- The sections come from the track's cue map (ClubLife's CueMap_<key>, ClubCues.parse, a drop's peak flag where the map
-- carries one; ClubRig warns of the entries it can't read) against the set's TimePosition, else from ClubRig's detector
-- (its Drop count and Burst). While the player carries PausedAt the music's TimePosition holds, so the grid and the
-- sections hold too. A seek (TimePosition jumping more than a beat) moves the grid and the sections with it and starts
-- the onset clock's phrase there.
-- The lasers keep the club show's rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and
-- LaserTilt above level, never down; each lit beam ends where a ray along it hits (characters and the lasers
-- excluded), at most LaserMax; an emitter whose lens stands under LaserMinY stays dark. Each beam's transparency
-- moves in BeamFadeSteps steps, each step's NumberSequence made once per level.
-- Each laser's lens follows its beams (brief 19 item 12), in the lens colour the heads pair with its beams' light colour
-- (LensWhite for White, the accent's lens colour, LensWhite toned ClubLaserTone toward it at Club; ClubRig's built
-- blue lens at Normal): at Club it takes its beams' colour while ClubRig lights it with them; at Rave and Event it is
-- lit as its brightest lit beam (Transparency Dim * (1 - its step)) and at Dim while none is, in the accent while any
-- lit beam takes it (with none lit, while any of its beams does), else white, so even a dim lens never shows an old
-- accent beside the room's.
-- The heads through the show core (brief 41 item 13): with Kit.ClubLife.Show.Heads on (read once at start), the heads'
-- aims, levels and speed share on the bus come from the show core's BASELINE (RaveShow.fill, its light the levels and
-- white this script puts on the bus first) in place of this script's own head aim; the pars, the shaft, the cone
-- opening, the lasers, the halo, the flashes, the DJ front light, the levels and the handshake stay this script's. A
-- special moment and its ease stay this script's as below (its aim, speed, acceleration and blend); the core's intents
-- resume once the ease ends. The heads' sections, levels and moments come from a second State (RaveHeadCues) on the
-- logged track's cue list (RaveShow.cuesOf; a track with none keeps the Kit cue map); every other fixture keeps the Kit
-- map. A frame the core gives a reason for keeps this script's own cone maths, warned once per reason and track. At
-- start it compiles every Show/TrackData track's show, one a frame, off its frame handler. Off, the heads run today's
-- code.
-- The lasers and the loop on the room generators (brief 41 item 20): with Kit.ClubLife.Show.Families.Lasers or .Loop
-- on, in every scene the heads' plan picks but BASELINE (answer 19), at Club, Rave and Event, RaveRigRoom gives the
-- room's frames (RoomLights) and LaserAims and RaveRigLoop write them in place of ClubRave.lasers and HaloShow;
-- at Club this script asks Rave_OwnAll while the room drives the lasers (with no beat flashes: Club has no level
-- values). Under BASELINE, a switch off or at Normal, today's code.
-- Values: the rave's from ReplicatedStorage.ClubLife (Kit.ClubLife.Rave), the rig's from ClubRig's own build
-- attributes. Names: RaveNames' (through ClubRave), the music player's SoundNames', the rest RaveRigNames'. A rig part
-- it can't read (a laser with no lens, a head with no pivot, a wash with no haze) is left out with one warning.
-- Its parts: this script is the venue runner (below); RigSession is one rig's frame order and shared writers, RigClub its
-- drive here (the rig's and ClubLife's streams, the handshake with ClubRig, the hand-backs, the beat flashes and the frame's
-- hooks); the rest are their strict siblings, each handed the session's one frame record:
--   RaveRigState   the frame record and each field's writer
--   RaveRigBeat    the beat clock, the sections and the special moments
--   RaveRigCones   the cones on the bus, the heads through the show core (RaveShow, RaveHeadCues) with the flag on
--   LaserAims      the lasers' aims and colours, on LaserSystem (the beams and lenses)
--   RaveRigLoop    the overhead loop's glow and colour
--   RaveRigRoom    the lasers' and the loop's room frames (RoomLights) and the scope they need at Club
--   RaveRigHaze    the haze machines' puffs on a drop
--   RoomHaze       the haze and mist on the show's scenes (Kit.ClubLife.Show.Families.Haze): the bus's haze field,
--                  nil under BASELINE, Normal, reduce motion, the switch off or with no room show (hazeFrame's
--                  fields from the venue session's evaluated RoomShow); its puffs replace the drop's own
--   RaveRigDj      the DJ front light
-- The venue runner (brief 41 item 21, docs/detail-notes/show-control/venues.md sections 2 to 4): this script finds the
-- show rigs and runs one RigSession per rig (RigClub's drive: everything above, per rig), through
-- VenueRigs.registry. It finds rigs by the CollectionService tag VenueNames.Tag.Rig (the tagged rigs already present
-- and those added), and through ClubRigLocator (a ClubRig script arriving is its rig arriving,
-- ClubFixtures.rigOf), the Building found by its folders' ChildAdded with no yield. Build tags the ECLIPSE rig, so on a
-- current build that second path only meets a rig already running, which add ignores; it stays so a place whose Building
-- was built without the tag still runs its show. A
-- rig outside the Workspace (a stored copy where clients see it) warns once and runs nothing. A
-- rig's venue is its VenueNames.Attr.Venue (nil: VenueNames.Default); each session writes only RaveBuses.of(its venue
-- id) and reads its venue's Kit.ShowVenues entry. A rig whose venue id names no venue warns once and runs nothing; a
-- venue whose rigs run no session (no Rave values: a dormant venue, VenueRigs.idle) warns once per venue and runs
-- nothing. A rig's session stops (its Scope cleaned, everything handed back) when the rig leaves the place or loses
-- its tag (a rig the Building path found keeps its session while it is in the place). Each rig session gets its own
-- venue show session (RaveRigVenue.start over the venue's entry: its manifest, hard list and the heads' BASELINE on
-- its bus), through the drive's deps.show (RigClub's header: the heads, the room's families and the blasts read it).
-- The session's builders read the venue's plan (VenueRigs.plan): the module its entry's Plan names in
-- ReplicatedStorage's shared folder (PlaceNames.Shared, VenuePlans.find: by name with no yield, required under
-- pcall), else the house Plan. A venue whose Plan module isn't there or fails to load warns once, naming the venue and
-- the module, and its rigs run nothing (RigSession.idle).
-- Out of sight (F7-04): each rig's session gets a RigSight over its rig's bounding box, so a rig far from the camera runs
-- no show: Kit.ClientGate.ClubRig for a rig with a ClubRig script (ClubRig's own values, so the two wake together; RigClub
-- also follows ClubRig's Dormant), Kit.ClientGate.Stadium for a rig with none; RigSession releases the session while the
-- rig is out of sight and runs it again when it is not.
-- A rig with no ClubRig script (RaveRigNames.Rig.Script; the Seoul stadium's) runs RigStadium's drive in place of
-- RigClub's (DRIVES below): its venue show session alone drives it, with no ClubRig handshake (RigStadium's header). A rig
-- is told by its ClubRig script at its start: the stadium's rig streams Atomic and ECLIPSE's streams whole (RigClub's
-- header), arriving with its script. Both drives are handed the same deps (RigSession.RigDeps) and the player DJ's on-air
-- source for the venue's Zone (PlayerOnAir.new over ReplicatedStorage.DalbitPlayer.MixOnAir, found with no yield: while a
-- player DJ holds the venue's music its lights follow the deck on air; nil for a zone no player DJ venue plays), its watches
-- in a scope of the rig's own, cleaned as the rig's session stops; a place without the module warns once and its rigs follow
-- the house music alone.
-- The venue show session and RigClub take the venue's beam limits (VenueBeams.of its entry's Beams, a bad
-- value warned once per venue): the heads' reach and tilt cap and the lasers' reach, today's where the venue sets none
-- (ECLIPSE). RigStadium reads VenueBeams itself: its heads get the tilt cap and reach through its venue show session's
-- manifest and Kit view, and its lasers run at most their built reach and stop at their first hit (LaserFan).
-- Nothing it sets replicates. Script (RunContext Client) at ReplicatedStorage.DalbitClub.RaveRig. Mirror of
-- studio/club/client/RaveRig.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClubRigLocator = require("./ClubRigLocator")
local N = require("./RaveRigNames")
local RaveBuses = require("./RaveBuses")
local RaveRigVenue = require("./RaveRigVenue")
local ClubMusic = require("./ClubMusic")
local PlayerOnAir = require("./PlayerOnAir")
local RigClub = require("./RigClub")
local RigSession = require("./RigSession")
local RigSight = require("./RigSight")
local RigStadium = require("./RigStadium")
local VenueNames = require("./VenueNames")
local VenueRigs = require("./VenueRigs")
local VenuePlans = require("./VenuePlans")
local VenueBeams = require("./VenueBeams")
local ClubRave = require("./ClubRave")
local ClubWarn = require("./ClubWarn")
local Kit = require("../DalbitShared/Kit")
local Plan = require("../DalbitShared/Plan")
local Scope = require("../DalbitShared/Scope")
-- the sound system's names, once its folder has replicated
ReplicatedStorage:WaitForChild(N.Module.SoundFolder):WaitForChild(N.Module.SoundNames)
local SoundNames = require("../DalbitSound/SoundNames")

local MODULE = "RaveRig"

type Venue = RigSession.Venue
type Session = RigSession.Session
type VenuePlan = RaveRigVenue.VenuePlan

-- the script's own lifetime, cleaned as it is destroyed; each rig's removal watch, disconnected at its removal
local scope = Scope.new()
local watches: { [Instance]: RBXScriptConnection } = {}

-- each rig's on-air watches' cleanup, run as its session stops
local airs: { [Instance]: () -> () } = {}

-- one warning per reason (venue ids, rig shapes)
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] == nil then
		warned[key] = true
		warn(MODULE .. ": " .. message)
	end
end

-- a drive's start, handed the player DJ's on-air source for the rig's venue's zone when this place has one
type Start = (deps: RigSession.RigDeps, onAir: ClubMusic.OnAir?) -> Session
local function withAir(start: Start): (deps: RigSession.RigDeps) -> Session
	return function(deps: RigSession.RigDeps): Session
		local air = Scope.new()
		local onAir, missing = PlayerOnAir.new(deps.venue.Zone, air)
		if missing ~= nil then
			warnOnce(PlayerOnAir.Names.OnAir, missing)
			return start(deps)
		end
		local before: (() -> ())? = airs[deps.rig]
		if before ~= nil then
			before()
		end
		airs[deps.rig] = function()
			air:clean()
		end
		return start(deps, onAir)
	end
end

-- the drive a rig runs, by whether it carries a ClubRig script (N.Rig.Script)
local DRIVES: { [boolean]: (deps: RigSession.RigDeps) -> Session } = table.freeze({
	[true] = withAir(RigClub.start),
	[false] = withAir(RigStadium.start),
})

-- the Kit.ClientGate entry a rig's sight reads, by the same key (a rig with a ClubRig script sleeps and wakes with
-- ClubRig, so its entry is ClubRig's)
local GATES: { [boolean]: RigSight.Values } = table.freeze({
	[true] = Kit.ClientGate.ClubRig,
	[false] = Kit.ClientGate.Stadium,
})

-- a venue's bad beam limits, one warning per reason and venue
local warnBeams = ClubWarn.new("VenueBeams", warn)

-- a venue's plan data module by its entry's Plan name (VenuePlans.find), cast to the house Plan's type
-- (RaveRigVenue.VenuePlan), or nil and why
local function findPlan(name: string): (VenuePlan?, string?)
	local loaded, missing = VenuePlans.find(name)
	if loaded == nil then
		return nil, missing
	end
	return loaded :: VenuePlan, nil
end

-- the names the registry resolves a rig's venue by: VenueNames' own, in VenueRigs.Names' shape
local rigNames: VenueRigs.Names =
	table.freeze({ Attr = table.freeze({ Venue = VenueNames.Attr.Venue }), Default = VenueNames.Default })
local registry = VenueRigs.registry({
	venues = Kit.ShowVenues,
	names = rigNames,
	start = function(rig: Model, venue: Venue): Session
		local reason = VenueRigs.idle(venue, ClubRave.SHOW_SWITCHES)
		if reason ~= nil then
			-- a venue whose rigs run no session: an idle one, which holds and hands back nothing
			warnOnce(reason, reason)
			return RigSession.idle()
		end
		local plan, missing = VenueRigs.plan(venue, Plan, findPlan)
		if plan == nil then
			-- a venue whose plan can't be loaded: its rigs run nothing rather than its builders over another plan
			local why = if missing ~= nil then missing else MODULE .. ": venue " .. venue.Id .. " has no plan"
			warnOnce(why, why)
			return RigSession.idle()
		end
		local bus = RaveBuses.of(venue.Id)
		local beams = VenueBeams.of(venue, warnBeams)
		local module = script.Parent
		local show = if module ~= nil
			then RaveRigVenue.start({
				venueId = venue.Id,
				venue = venue,
				bus = bus,
				module = module,
				plan = plan,
				beams = beams,
				warn = warn,
			})
			else nil
		local zone = rig.Parent
		local hasScript = rig:FindFirstChild(N.Rig.Script) ~= nil
		return DRIVES[hasScript]({
			rig = rig,
			venueId = venue.Id,
			venue = venue,
			bus = bus,
			zone = if zone ~= nil then zone else rig,
			fallback = script,
			track = SoundNames.Attr.Track,
			show = show,
			beams = beams,
			sight = RigSight.of(rig, GATES[hasScript]),
			warn = warn,
		})
	end,
	stop = RigSession.stop,
	warn = warn,
})

-- a rig's session stopped and its watch dropped
local function remove(rig: Instance)
	local watch: RBXScriptConnection? = watches[rig]
	if watch ~= nil then
		watches[rig] = nil
		watch:Disconnect()
	end
	if registry:session(rig :: Model) ~= nil then
		registry:remove(rig :: Model)
	end
	local stopAir: (() -> ())? = airs[rig]
	if stopAir ~= nil then
		airs[rig] = nil
		stopAir()
	end
end

-- a rig's session started (once), watched for its leaving the place
local function add(rig: Instance)
	if not rig:IsA("Model") then
		warnOnce(rig:GetFullName(), "a " .. rig.ClassName .. " carries the show rig tag; only a rig model runs a show")
		return
	end
	if not rig:IsDescendantOf(workspace) then
		warnOnce(
			rig:GetFullName(),
			"a rig outside the Workspace carries the show rig tag (a stored copy); it runs no show"
		)
		return
	end
	local watching: RBXScriptConnection? = watches[rig]
	if watching ~= nil then
		return
	end
	watches[rig] = rig.AncestryChanged:Connect(function()
		if not rig:IsDescendantOf(game) then
			remove(rig)
		end
	end)
	registry:add(rig, rig:GetAttribute(VenueNames.Attr.Venue))
end

-- the tagged rigs, present and to come, and their untagging
for _, rig in CollectionService:GetTagged(VenueNames.Tag.Rig) do
	add(rig)
end
scope:add(CollectionService:GetInstanceAddedSignal(VenueNames.Tag.Rig):Connect(add))
scope:add(CollectionService:GetInstanceRemovedSignal(VenueNames.Tag.Rig):Connect(remove))

-- an ECLIPSE rig built without the tag (the header's reason this stays): a ClubRig script in the Building is its rig
-- arriving
local readRig, releaseRig = ClubRigLocator.acquire(function(inst)
	local rig = inst.Parent
	if rig ~= nil then
		add(rig)
	end
end)
scope:add(releaseRig)
-- Wake the shared reader when either folder arrives or leaves, even with no music reader active.
local folders = Scope.new()
scope:add(function()
	folders:clean()
end)
local function refreshBuilding()
	folders:clean()
	local root = workspace:FindFirstChild(N.Place.Root)
	local building = if root ~= nil then root:FindFirstChild(N.Place.Building) else nil
	if root ~= nil then
		folders:add(root.AncestryChanged:Connect(refreshBuilding))
	end
	if building ~= nil then
		folders:add(building.AncestryChanged:Connect(refreshBuilding))
	else
		local parent = if root ~= nil then root else workspace
		local name = if root ~= nil then N.Place.Building else N.Place.Root
		folders:add(parent.ChildAdded:Connect(function(child)
			if child.Name == name then
				refreshBuilding()
			end
		end))
	end
	readRig()
end
refreshBuilding()

-- destroyed (a script sync): every session stopped and handed back to ClubRig
local stopping: RBXScriptConnection
stopping = script.Destroying:Connect(function()
	stopping:Disconnect()
	scope:clean()
	local rigs = {}
	for rig in watches do
		table.insert(rigs, rig)
	end
	for _, rig in rigs do
		remove(rig)
	end
end)
