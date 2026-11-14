--!strict
-- The club life's names (ClubLife, the club's crowd): every string the ClubLife modules use as a name (instances they
-- find or make, attributes, the guest set's phases, a trip's wants, the modules found by name), so no ClubLife module
-- writes one as a literal. Pure Luau: no Roblox API, so the offline tests read it (studio/club/tests/clubliferules.luau).
--
-- The club's own names (the guest phases, the wants) are defined here. Attr and Inst.ClubLife copy ClubNames'
-- (studio/club/client/ClubNames.luau, in ReplicatedStorage), which the offline test (studio/club/tests/clubnames.luau)
-- checks are spelled the same; at run time the ClubLife modules read those names from ClubNames itself (ClubLifeDeps,
-- or a wait on ReplicatedStorage.DalbitClub). The rest are names other systems own, written here once with their owner:
--   ClubLifeNames.Attr.<a>    -- the attributes ClubLife publishes on ReplicatedStorage.ClubLife besides Kit.ClubLife.Client's
--                             -- (ClubMin, ClubMax, VestibuleMin, VestibuleMax, PitCenter, PitRadii) and AnimPrefix, the
--                             -- prefix of one Anim_<Name> per Kit.ClubLife.Anim id; and the shared beat's live switches
--                             -- (ShowBeatShake, ShowBeatDjs, ShowBeatDancers, ShowBeatNpcs: Kit.ClubLife.Client entries)
--   ClubLifeNames.Music.<a>   -- a zone player's attributes (studio/sound Playlists'): Track, TrackStart, PausedAt,
--                             -- NextStart, Zone (its zone, SoundNames.Attr.Zone); ZonePrefix, the prefix of a zone's
--                             -- folder in the Building's Sound (Sound_<zone>)
--   ClubLifeNames.Sky.<a>     -- ReplicatedStorage.SkySync's attributes the night clock reads (studio/sky Sky's):
--                             -- CycleStart, HoldAt, Cue
--   ClubLifeNames.Inst.<i>    -- instances found or made by name: the client values' Configuration (ClubLife), the
--                             -- house's NPC folder (Life's DalbitHouse), Workspace.Dalbit, its Building, Lower and Eclipse,
--                             -- the Building's Sound folder, the sky's DalbitSky and SkySync, a character's Head
--   ClubLifeNames.Class.<c>   -- class names made or checked (IsA)
--   ClubLifeNames.Module.<m>  -- the other folders' modules ClubLifeDeps waits for by name, and their folders; the
--                             -- sky's NightCount, found by name on first use (ClubLifeB2BLoop); the slot model's
--                             -- NpcAnimSlots, NpcAnimNames and NpcAnimPlace, found on first use (ClubAnim); ClubNames (the club's
--                             -- shared names, ClubLifeDeps and ClubLights wait for it); LifeNames (the
--                             -- house life's names, whose Module.StaffSpeech ClubLifeDeps finds); VenueHere and
--                             -- ClubThrowNames, which ClubThrow waits for; the LIGHTS cues' names and values,
--                             -- which ClubLights waits for; ClubZone, ECLIPSE's box test, which ClubMoments waits for;
--                             -- the stadium doors' StadiumDoorNames, StadiumDoorRules and StadiumDoorLeaves, which the
--                             -- door server (StadiumDoorState) and the crowd's door pass (StadiumDoorPass) wait for
--   ClubLifeNames.Phase.<p>   -- the guest set's phases: Wait, In, Deck, Out (ClubLifeGuest)
--   ClubLifeNames.Want.<w>    -- where a trip's body is wanted: Booth, Lounge, Gone (ClubLifeRules.wanted)
--   ClubLifeNames.TripKind.Guest -- a trip key's kind for the guest set's lent body
--   ClubLifeNames.Group.Club  -- the NpcWalk.stats group the club's NPCs count in
--   ClubLifeNames.Why.<r>     -- a walk's reasons: NoPath (NpcWalk.walkTo's), CouldNotSit (a seat reached but not sat in)
--   ClubLifeNames.Change.New  -- CueClock.step's change on a later track
--   ClubLifeNames.Cue.Drop    -- a drop cue's kind (ClubCues.KINDS)
--   ClubLifeNames.Base.Idle   -- NpcBody's idle base animation (a Kit.ClubLife.Default key)
--   ClubLifeNames.Side.North  -- HouseRules.post's north side
--   ClubLifeNames.Warn.<w>    -- the reasons of warnings said once (ClubLifeRules.firstTime)
--   ClubLifeNames.CastKind.<k> -- the fixed cast's kinds (an NPC's castKind): Pit, Vip
--   ClubLifeNames.Looks.<m>   -- the look data modules a venue's Crowd.Looks may name (siblings in DalbitClub)
--   ClubLifeNames.LookList.<l> -- a look data module's lists a venue reads: Crowd (CROWD_LOOKS), Djs (DJ_LOOKS)
-- Mirror of studio/club/ClubLifeNames.luau in the project folder.

local ClubLifeNames = {}

local function keyed(list: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end

ClubLifeNames.Attr = table.freeze({
	ClubMin = "ClubMin",
	ClubMax = "ClubMax",
	VestibuleMin = "VestibuleMin",
	VestibuleMax = "VestibuleMax",
	PitCenter = "PitCenter",
	PitRadii = "PitRadii",
	AnimPrefix = "Anim_",
	-- the shared beat's switches (Kit.ClubLife.ShowBeat, published as Client entries; ClubClientNames.Config's)
	ShowBeatShake = "ShowBeatShake",
	ShowBeatDjs = "ShowBeatDjs",
	ShowBeatDancers = "ShowBeatDancers",
	ShowBeatNpcs = "ShowBeatNpcs",
})
ClubLifeNames.Music = table.freeze({
	Track = "Track",
	TrackStart = "TrackStart",
	PausedAt = "PausedAt",
	NextStart = "NextStart",
	Zone = "Zone",
	ZonePrefix = "Sound_",
})
ClubLifeNames.Sky = keyed({ "CycleStart", "HoldAt", "Cue" })
ClubLifeNames.Inst = keyed({
	"ClubLife",
	"DalbitHouse",
	"Dalbit",
	"Building",
	"Lower",
	"Eclipse",
	"Sound",
	"DalbitSky",
	"SkySync",
	"Head",
})
ClubLifeNames.Class = keyed({ "Configuration", "Folder", "BindableEvent", "Seat", "ModuleScript" })
ClubLifeNames.Module = keyed({
	-- the build's data
	"DalbitBuild",
	"Kit",
	"Plan",
	"BuildNames",
	"BuildingFrame",
	-- the club's shared ones (ReplicatedStorage.DalbitClub)
	"DalbitClub",
	"ClubNames",
	"ClubCues",
	"CueMaps",
	"Show",
	"TrackData",
	"BeatMap",
	"ClubBeat",
	"VenueNames",
	"DanceTempo",
	"GlassHold",
	"DjPlan",
	"DjGearTimes",
	"VenueHere",
	"ClubThrowNames",
	"ClubLightsNames",
	"ClubLightsConfig",
	"ClubBlastsConfig",
	"ClubZone",
	"StadiumDoorNames",
	"StadiumDoorRules",
	"StadiumDoorLeaves",
	-- the sound's
	"DalbitSound",
	"Transport",
	-- the NPC modules (ServerScriptService.DalbitNpcs)
	"DalbitNpcs",
	"NpcBody",
	"NpcWalk",
	"Claims",
	"HouseRules",
	"ClubSpots",
	"SeatGroups",
	"Clubbers",
	"LifeNames",
	"LifeState",
	"NpcAnimSlots",
	"NpcAnimNames",
	"NpcAnimPlace",
	-- the sky's, found on first use
	"NightCount",
	-- the sky's crowd level rules (ReplicatedStorage.DalbitSky), the show core's keyed variation (Show), the club's
	-- one-time warner, and the context plans' folder (ServerStorage.DalbitContext)
	"VenueCrowdRules",
	"KeyedRandom",
	"ClubWarn",
	"DalbitContext",
})
ClubLifeNames.Phase = table.freeze({ Wait = "wait", In = "in", Deck = "deck", Out = "out" })
ClubLifeNames.Want = table.freeze({ Booth = "booth", Lounge = "lounge", Gone = "gone" })
ClubLifeNames.TripKind = table.freeze({ Guest = "guest" })
ClubLifeNames.Group = table.freeze({ Club = "club" })
ClubLifeNames.Why = table.freeze({ NoPath = "NoPath", CouldNotSit = "could not sit down" })
ClubLifeNames.Change = table.freeze({ New = "new" })
ClubLifeNames.Cue = table.freeze({ Drop = "drop" })
ClubLifeNames.Base = keyed({ "Idle" })
ClubLifeNames.Side = table.freeze({ North = "N" })
ClubLifeNames.CastKind = table.freeze({ Pit = "pit", Vip = "vip" })
ClubLifeNames.Looks = keyed({ "EventLooks", "RaveLookData" })
ClubLifeNames.LookList = table.freeze({ Crowd = "CROWD_LOOKS", Djs = "DJ_LOOKS" })
ClubLifeNames.Warn = keyed({
	"DropPayload",
	"NightClock",
	"StaffSpeech",
	"NoDeckHolder",
	"IncomingGone",
	"B2BTick",
})

return table.freeze(ClubLifeNames)
