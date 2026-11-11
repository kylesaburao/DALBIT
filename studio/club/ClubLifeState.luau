--!strict
-- A venue's club life state (ClubLife, the club's crowd): every value the ClubLife modules share for one venue that is
-- set at start or changes while its crowd runs, in one table per venue. ClubLifeState.new(venue, geo, rng) makes a
-- venue's at its starting values; ClubLifeVenues makes one per venue and hands it to every ClubLife call for that
-- venue (each function takes it first, as S). Owner: the ClubLife modules of ServerScriptService.DalbitClub
-- (ClubLifeSetup fills the instances and the modules' values). No ClubLife module keeps state of its own, two venues'
-- states share no table, and nothing lives in _G or shared. Loads offline (its other folders' types are types only).
--
-- The rule: every reader reads a field through the table (S.djs, S.primary, S.guest, S.eventOn), never a local copy,
-- since fields are replaced while the crowd runs (S.primary at each handover, S.guest per set, S.seats on a new
-- Building, S.eventOn on its attribute's change).
--
-- Fields (an NPC is NpcBody's record, which NpcBody, NpcWalk, ClubDance and the ClubLife modules add fields to, so its
-- type is loose on purpose; the club's own fields on it are listed under Npc below):
--   venue, geo               -- the venue (ClubLifeVenue's: its names, music and Claims keys) and its geometry
--                            -- (ClubLifeGeo's)
--   script                   -- the ClubLife Script: ClubDance's owner, and every loop runs while it has a parent
--   rng                      -- the venue's Random every draw comes from (their order is the cast's looks and choices)
--   cfg                      -- Kit.ClubLife with the floor raycast's exclusions (FloorExclude: the crowd, the house's NPCs)
--   config, crowd            -- ReplicatedStorage.<venue.names.config> (the client values) and
--                            -- Workspace.<venue.names.crowd>
--   clubState                -- ServerStorage.<venue.names.event.folder>, the club event's folder
--   dropSignal, guestEnded   -- its drop signal and the guest set's end (BindableEvents)
--   dalbit                   -- Workspace.Dalbit
--   beatSource               -- the venue's shared beat source (ClubLifeDeps.sourceFor over its values)
--   speech                   -- the staff speech's lookup (ClubLifeDeps.staffSpeech): the module once found, whether
--                            -- its require failed
--   sight                    -- the RaycastParams the trips' sight test refills at each use (ClubLifeTrip)
--   clubDance                -- ClubDance.start's dancer moves (its npcs list holds every dancer it plays)
--   npcs                     -- every NPC ClubLife spawned, to free its claims
--   eventOn, eventGen, endGen -- the club event's Event; its changes counted, and its ends (a handover under way gives
--                            -- up when one comes)
--   seatsOf, seats           -- the Building the venue's seats were scanned from, and those seats
--   djs, primary             -- the booth's DJs (djs[1] is Hina, then the B2B DJs in rotation order) and the primary's
--                            -- index
--   guest                    -- the guest set under way (ClubLifeGuest), or nil
--   deck, deckAside, deckWalking -- the player deck's seam over the club's Configuration (ClubDeck, made by ClubLifeDeck.step),
--                            -- whether Hina stands aside for the player at the deck, and whether her walk to or from the
--                            -- waiting spot is under way; deckHypeAt, the HYPE time last answered with a drop
--   onAir                    -- the player on air (DjOnAir: Kit.ClubLife.Client.DjPlayers' first or second)
--   trips, bodies, tripSide, kinds -- a trip's key (a B2B DJ's look, or the guest's star key) -> true while its body is
--                            -- on its way, lounging or in the booth; its body once spawned or lent; the waiting spot's
--                            -- side it heads for; { kind = Guest, star } for the guest set's lent body
--   benched                  -- look -> true while a B2B DJ stays out of the booth for the guest set
--   gapLegs                  -- npc -> { route, from, to }: the leg each B2B DJ is on (B2B.gapBusy: one in the gap at once)
--   early                    -- look -> true while EarlyDjs wants it in the club before the event
--   vipDancing, lounging     -- the VIP dancers on the inlay and the early DJs lounging there (EarlyDjs.mayLounge)
--   djDownbeats, cues        -- a track key's first downbeat (DanceTempo.downbeat) and its parsed cues (ClubCues.parse)
--   castOn                   -- the crowd level wants the fixed cast in the club (not Off; always while the venue's
--                            -- Crowd.Runner is off): ClubLifeLevel's
--   crowdLevel, crowdWarn    -- the crowd level's reader (VenueSignals.level's: read, changed) and the venue's level
--                            -- warner (a ClubWarn), while its Crowd.Runner is on (ClubLifeLevel.bind's), else nil
--   castLooks, vipLooks      -- the fixed cast as drawn at start: the pit's entries and the VIP floor's looks
--   castBodies               -- castKind -> slot -> the fixed cast's body in the club for that slot (ClubLifeSpawn's;
--                            -- cleared as one is removed), so a cast that left at Off comes back slot for slot
--   connections              -- the connections ClubLife made, disconnected when its Script goes
--   warned                   -- reasons warned once (ClubLifeRules.firstTime)
--   heldDoors                -- a swing door's Kit.Npc.Doors name -> its leaf and counted hold (ClubLifeDoors'), once found
-- Mirror of studio/club/ClubLifeState.luau in the project folder.

local Cast = require("./ClubLifeCast")
local ClubDance = require("./ClubDance")
local GuestSet = require("./GuestSet")
local CueClock = require("./CueClock")
local B2B = require("./B2B")
local Venue = require("./ClubLifeVenue")
local Geo = require("./ClubLifeGeo")
local DoorHold = require("./DoorHold")
local ClubDeck = require("./ClubDeck")

-- the other folders' modules: each one's type from its fixed location (a type only, never run)
type StaffSpeech = typeof(require(game:GetService("ServerScriptService").DalbitNpcs.StaffSpeech))

-- An NPC: NpcBody's record (model, root, humanoid, animator, align, name, cfg, baseTracks...) with the club's fields:
-- group, area, spot, seat, approach, clubber, dances, glass, dropTrack, role, slot, moving, aside, walkId, tween,
-- djStop, look, castKind and castSlot (the fixed cast's: ClubLifeNames.CastKind, and its place in castLooks or
-- vipLooks), leaving (an extra dancer on its way out), outside (ClubLifeExit's: past the venue's door). A table keyed by name, its values any: a typed record (NpcBody's fields and these) would check every
-- read, and ClubLifeDancer reads area, spot and glass with no nil check and hands the record to ClubDance as its Npc.
export type Npc = { [string]: any }
-- a trip's key: a B2B DJ's look, or the guest's star key
export type TripKey = Cast.DancerLook | string
export type Guest = {
	req: GuestSet.Request,
	key: string,
	star: string,
	tracks: number?,
	phase: string,
	changes: number,
	side: number?,
	npc: Npc?,
	clock: CueClock.Clock,
}
export type TripKind = { kind: string, star: string }
-- Kit.ClubLife's, with the floor raycast's exclusions (FloorExclude) that ClubLifeSetup adds to its clone
export type Cfg = typeof(require(game:GetService("ServerStorage").DalbitBuild.Kit).ClubLife)
-- ClubDance.start's crowd: its dancers (npcs), and the moves ClubLife asks of it (play, held, stint, rest)
export type Crowd = ClubDance.Crowd
-- a dancer and its track as ClubDance types them (its Body seam, ClubLifeSetup.startDance)
export type DanceNpc = ClubDance.Npc
export type DanceTrack = ClubDance.Track
-- a track's parsed cues, as ClubCues.parse returns them
export type Cues = typeof((require(game:GetService("ReplicatedStorage").DalbitClub.ClubCues).parse()))
-- a venue's shared beat source (ClubBeat.new's, ClubLifeDeps.sourceFor)
export type BeatSource = ClubDance.BeatSource
-- the staff speech's lookup (ClubLifeDeps.staffSpeech)
export type SpeechLookup = { found: StaffSpeech?, failed: boolean }

-- an event look (EventLooks.LOOKS'; a type only, never run, so this module loads offline)
export type EventLook = typeof(require("./EventLooks").LOOKS[1])
-- a swing door a walk holds (ClubLifeDoors'): its leaf, its hold, and when it stands open and settled for a walker (os.clock)
export type HeldDoor = { door: Instance, hold: DoorHold.Hold, readyAt: number }
-- a venue's crowd level reader (VenueSignals.Level's shape)
export type CrowdLevel = { read: () -> string?, changed: (callback: () -> ()) -> () -> () }

export type State = {
	venue: Venue.Venue,
	geo: Geo.Geo,
	beatSource: BeatSource,
	speech: SpeechLookup,
	sight: RaycastParams,
	script: Script,
	rng: Random,
	cfg: Cfg,
	config: Configuration,
	crowd: Folder,
	clubState: Folder,
	dropSignal: BindableEvent,
	guestEnded: BindableEvent,
	dalbit: Instance,
	clubDance: Crowd,
	npcs: { Npc },
	eventOn: boolean,
	eventGen: number,
	endGen: number,
	seatsOf: Instance?,
	seats: { Seat },
	djs: { Npc },
	primary: number,
	guest: Guest?,
	deck: ClubDeck.Deck?,
	deckAside: boolean,
	deckWalking: boolean,
	deckHypeAt: number,
	onAir: string,
	trips: { [TripKey]: boolean },
	bodies: { [TripKey]: Npc },
	tripSide: { [TripKey]: number },
	kinds: { [TripKey]: TripKind },
	benched: { [TripKey]: boolean },
	gapLegs: { [Npc]: B2B.Leg },
	early: { [TripKey]: boolean },
	vipDancing: number,
	lounging: number,
	djDownbeats: { [string]: number },
	cues: { [string]: Cues },
	castOn: boolean,
	crowdLevel: CrowdLevel?,
	crowdWarn: ((reason: string, detail: string?) -> ())?,
	castLooks: { Cast.Entry },
	vipLooks: { EventLook },
	castBodies: { [string]: { [number]: Npc } },
	connections: { RBXScriptConnection },
	warned: { [string]: boolean },
	heldDoors: { [string]: HeldDoor },
}

-- a venue's state at its starting values. The instances and values ClubLifeSetup makes (script, cfg, config, crowd,
-- clubState, dropSignal, guestEnded, dalbit, beatSource, clubDance) are left out until it runs, before any other module
-- reads them: the cast to State says so, keeping each field's own type (the readers need no nil check for a value
-- always there by then) while still checking the fields given here
local function new(venue: Venue.Venue, geo: Geo.Geo, rng: Random, sight: RaycastParams): State
	return {
		venue = venue,
		geo = geo,
		speech = { found = nil, failed = false },
		sight = sight,
		rng = rng,
		npcs = {},
		eventOn = false,
		eventGen = 0,
		endGen = 0,
		seatsOf = nil,
		seats = {},
		djs = {},
		primary = 1,
		guest = nil,
		deck = nil,
		deckAside = false,
		deckWalking = false,
		deckHypeAt = 0,
		onAir = "",
		trips = {},
		bodies = {},
		tripSide = {},
		kinds = {},
		benched = {},
		gapLegs = {},
		early = {},
		vipDancing = 0,
		lounging = 0,
		djDownbeats = {},
		cues = {},
		castOn = true,
		crowdLevel = nil,
		crowdWarn = nil,
		castLooks = {},
		vipLooks = {},
		castBodies = {},
		connections = {},
		warned = {},
		heldDoors = {},
	} :: State
end

return table.freeze({ new = new })
