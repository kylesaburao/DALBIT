--!strict
-- The club life's one shared state (ClubLife, the club's crowd): every value the ClubLife modules share that is set at
-- start or changes while the crowd runs, in one table. Owner: the ClubLife modules of ServerScriptService.DalbitClub,
-- started by ClubLife.server.luau (ClubLifeSetup fills the instances and the modules' values). No ClubLife module keeps
-- state of its own, and nothing lives in _G or shared.
--
-- The rule: every reader reads a field through the table (S.djs, S.primary, S.guest, S.eventOn), never a local copy,
-- since fields are replaced while the crowd runs (S.primary at each handover, S.guest per set, S.seats on a new
-- Building, S.eventOn on its attribute's change).
--
-- Fields (an NPC is NpcBody's record, which NpcBody, NpcWalk, ClubDance and the ClubLife modules add fields to, so its
-- type is loose on purpose; the club's own fields on it are listed under Npc below):
--   script                   -- the ClubLife Script: ClubDance's owner, and every loop runs while it has a parent
--   rng                      -- the one Random every draw comes from (their order is the cast's looks and choices)
--   cfg                      -- Kit.ClubLife with the floor raycast's exclusions (FloorExclude: the crowd, the house's NPCs)
--   config, crowd            -- ReplicatedStorage.ClubLife (the client values) and Workspace.<Kit.ClubLife.CrowdFolder>
--   clubState                -- ServerStorage.<Kit.ClubLife.Event.folder>, the club event's folder
--   dropSignal, guestEnded   -- its drop signal and the guest set's end (BindableEvents)
--   dalbit                   -- Workspace.Dalbit
--   clubDance                -- ClubDance.start's dancer moves (its npcs list holds every dancer it plays)
--   npcs                     -- every NPC ClubLife spawned, to free its claims
--   eventOn, eventGen, endGen -- the club event's Event; its changes counted, and its ends (a handover under way gives
--                            -- up when one comes)
--   seatsOf, seats           -- the Building the ECLIPSE seats were scanned from, and those seats
--   djs, primary             -- the booth's DJs (djs[1] is Hina, then the B2B DJs in rotation order) and the primary's
--                            -- index
--   guest                    -- the guest set under way (ClubLifeGuest), or nil
--   onAir                    -- the player on air (DjOnAir: Kit.ClubLife.Client.DjPlayers' first or second)
--   trips, bodies, tripSide, kinds -- a trip's key (a B2B DJ's look, or the guest's star key) -> true while its body is
--                            -- on its way, lounging or in the booth; its body once spawned or lent; the waiting spot's
--                            -- side it heads for; { kind = Guest, star } for the guest set's lent body
--   benched                  -- look -> true while a B2B DJ stays out of the booth for the guest set
--   gapLegs                  -- npc -> { route, from, to }: the leg each B2B DJ is on (B2B.gapBusy: one in the gap at once)
--   early                    -- look -> true while EarlyDjs wants it in the club before the event
--   vipDancing, lounging     -- the VIP dancers on the inlay and the early DJs lounging there (EarlyDjs.mayLounge)
--   djDownbeats, cues        -- a track key's first downbeat (DanceTempo.downbeat) and its parsed cues (ClubCues.parse)
--   connections              -- the connections ClubLife made, disconnected when its Script goes
--   warned                   -- reasons warned once (ClubLifeRules.firstTime)
-- Mirror of studio/club/ClubLifeState.luau in the project folder.

local D = require("./ClubLifeDeps")
local Cast = require("./ClubLifeCast")
local ClubDance = require("./ClubDance")

-- An NPC: NpcBody's record (model, root, humanoid, animator, align, name, cfg, baseTracks...) with the club's fields:
-- group, area, spot, seat, approach, clubber, dances, glass, dropTrack, role, slot, moving, aside, walkId, tween,
-- djStop, look. A table keyed by name, its values any: a typed record (NpcBody's fields and these) would check every
-- read, and ClubLifeDancer reads area, spot and glass with no nil check and hands the record to ClubDance as its Npc.
export type Npc = { [string]: any }
-- a trip's key: a B2B DJ's look, or the guest's star key
export type TripKey = Cast.DancerLook | string
export type Guest = {
	req: D.Request,
	key: string,
	star: string,
	tracks: number?,
	phase: string,
	changes: number,
	side: number?,
	npc: Npc?,
	clock: D.Clock,
}
export type TripKind = { kind: string, star: string }
-- Kit.ClubLife's, with the floor raycast's exclusions (FloorExclude) that ClubLifeSetup adds to its clone
export type Cfg = D.ClubCfg
-- ClubDance.start's crowd: its dancers (npcs), and the moves ClubLife asks of it (play, held, stint, rest)
export type Crowd = ClubDance.Crowd
-- a dancer and its track as ClubDance types them (its Body seam, ClubLifeSetup.startDance)
export type DanceNpc = ClubDance.Npc
export type DanceTrack = ClubDance.Track

export type State = {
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
	onAir: string,
	trips: { [TripKey]: boolean },
	bodies: { [TripKey]: Npc },
	tripSide: { [TripKey]: number },
	kinds: { [TripKey]: TripKind },
	benched: { [TripKey]: boolean },
	gapLegs: { [Npc]: D.Leg },
	early: { [TripKey]: boolean },
	vipDancing: number,
	lounging: number,
	djDownbeats: { [string]: number },
	cues: { [string]: D.Cues },
	connections: { RBXScriptConnection },
	warned: { [string]: boolean },
}

-- the state's starting values. The instances and values ClubLifeSetup makes (script, cfg, config, crowd, clubState,
-- dropSignal, guestEnded, dalbit, clubDance) are left out until it runs, before any other module reads them: the cast
-- to State says so, keeping each field's own type (the readers need no nil check for a value always there by then)
-- while still checking the fields given here
local S = {
	rng = Random.new(),
	npcs = {},
	eventOn = false,
	eventGen = 0,
	endGen = 0,
	seatsOf = nil,
	seats = {},
	djs = {},
	primary = 1,
	guest = nil,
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
	connections = {},
	warned = {},
} :: State

return S
