--!strict
-- ECLIPSE's crowd (phase 6e, README section on ECLIPSE): publishes the club's client values and runs the club's
-- NPCs, the pit's Dancers, the VIP floor's VipDancers and Hina, the DJ, in Workspace.DalbitCrowd (outside the
-- Building, so its snapshot is unchanged). Values come from Kit.ClubLife; geometry from Plan, never typed.
--
-- Client values: ReplicatedStorage.ClubLife (a Configuration) carries one attribute per Kit.ClubLife.Client entry
-- (same name and value), the club's geometry in world space (ClubMin and ClubMax: the club box, Kit.clubBox, from the pit
-- floor to the ceiling; VestibuleMin and VestibuleMax: the vestibule with its walls, which the club box contains;
-- PitCenter: the pit floor's centre; PitRadii: the pit's world x and z half-extents, the semi-axes of its inscribed
-- oval) and one attribute Anim_<Name> per Kit.ClubLife.Anim id. They are all set before any NPC spawns.
--
-- VIP floor (phase 5q, the user): VipDancers more dancers, in EventLooks' looks, dance on the VIP ledge's lit dance
-- inlay all the time and never sit: its spots (ClubSpots.vipSpots, the inlay's tile centres, VipPreferred taken first)
-- are claimed, drifted between and walked back to as the pit's are. Each dancer keeps to its own area, the pit or the
-- VIP floor.
-- Dancers: each cycles dance -> sit -> dance for ever (no sitting during the club event, below). It dances at a free spot in the pit (spots on a SpotSpacing
-- grid inside the pit floor's oval, SpotInset in from its edges) for DanceTime seconds, then walks to a free Seat in
-- the ECLIPSE zone (Workspace.Dalbit.Building.Lower.Eclipse, the VIP ledge included, found again after a Building
-- swap; a seat with an Occupant or one another NPC is heading for is skipped; a bench seat with no near place to stand
-- is taken from its bench's open end and slid into, and left the same way: SeatGroups.bench, NpcWalk.slide), sits for
-- SitTime seconds, and walks back to a free spot. At start about
-- StartDancing of them dance and the rest sit, each part-way through its time, so they come and go one at a time.
-- Walking uses PathfindingService (AgentRadius from Kit, no jumping; the pit is reached by its steps). A walker with
-- no progress for BlockedTime re-plans; truly stuck (no path, or no progress for StuckTime) it tries another seat or
-- spot; stuck on every try for a spot, or stuck walking back to its own, it is reset onto the spot, the reason warned:
-- the only time an NPC moves without walking after it spawns, besides a sitter's slide along a bench. A walker making progress is never reset, however long it takes. A walker steps aside from a
-- player just ahead of it.
--
-- While it dances a dancer drifts: every DriftGap seconds it walks at DriftSpeed to a free spot DriftReach from its
-- own (giving up its old spot), its dance playing over the walk. Pushed more than SpotReach off its spot, it shuffles
-- back after SettleTime; pushed off the floor's reach (further than WalkBackReach), or not back by DriftTimeout, it stops
-- dancing and walks back on the navmesh as a plain walk, then dances again. It faces the DJ the whole time (an AlignOrientation, AutoRotate off), so it shuffles across
-- the floor rather than turning round, and a new spot's facing is a smooth turn, not a jump.
--
-- The experienced clubbers (brief 18 item 25): ClubberShare of the Dancers slots (Clubbers.isClubber, so
-- Clubbers.count of them; within the fixed cast, not extra) wear the dancers' part of ClubberLookData's looks
-- (Clubbers.partition, ClubberDancerLooks of them; the Life script's clubber guests wear the rest, so no look is
-- worn twice over); the rest wear the dancer looks. A clubber takes a free pit spot among the ClubberBooth share
-- nearest the DJ booth (ClubSpots.nearBooth) whenever one is free there, for its first spot and each drift, and never
-- a VIP spot. It carries npc.clubber, which b1's ClubDance weights its moves by. The cast dances all night already, so no stay rule applies here (the house's
-- clubber guests' is the Life script's).
-- The club event (phase 5q): while ServerStorage.<Kit.ClubLife.Event.folder>'s Event attribute is true (the folder
-- and its attributes made here when missing), every dancer dances: a sitter stands and walks to a free spot, a stint
-- is held till the event ends, and nobody goes to sit; then the cycle resumes, each stint running on part-way through
-- a new one. The event's extra dancers are the Life script's (by lift, as the club's
-- customers come), which writes their count, EventDancers, on the same folder; this script's dancers are a fixed cast at
-- every crowd level.
--
-- The B2B (brief 18 item 14; values Kit.ClubLife.B2B, the schedule ClubLife's B2B module): when the event starts, the
-- two B2B DJs (ClubLooks.B2B) walk in from the service lift to the booth's waiting spots (trip, below), shoulder to
-- shoulder either side of the deck, and the three share the booth in turn, Hina first:
-- the primary stands at the deck (Hina's spot) and plays the DJ loops; the others dance the club's Dances at their
-- waiting spots, react to the crowd, and play DropMove on each drop; the primary hands over every HandoverPhrases
-- phrases (B2B's grid on the playing track's published tempo, cue map or NominalBpm) and after a track change, once
-- the DJ at the decks has mixed the new track in (B2B.swapAt), round-robin, a short sidestep (the outgoing DJ by the
-- back line to the waiting spot the incoming one left). The next DJ in the rotation (DjNext) stands beside the free
-- player (B2B.handoverSlots) and preps on the free gear (each client's DjGear); the third hypes. Every DJ at a spot
-- faces the crowd exactly (Kit.ClubLife.B2B.Facing, plan -x). When the event ends Hina takes the deck back, and the B2B DJs walk back out to the service lift and are removed there, unseen; an event that changes while
-- they walk turns them round. Each DJ model in the booth carries DjRole, DjSlot and DjNext (Kit.ClubLife.Client) for
-- the clients, and ReplicatedStorage.ClubLife carries DjOnAir, DjMixEnd and DjHandoverAt (dropLoop, b2bLoop).
-- The guest set (6b2, decisions 56 and 72; the rules GuestSet's, values Kit.ClubLife.GuestSet and the star's
-- Kit.Celeb.Stars[star].guestSet): a visiting DJ (HEXA) plays with its own body, one body per star (6b2 interfaces
-- 15). The house walks the star from its visit party's ECLIPSE leg to the hand-over point (GuestSet.Front, the B2B
-- route's last navmesh point at the DJ front) and lends it there (GuestSet.start with the body); the club takes it on
-- (its trip, from that route point: Workspace.<CrowdFolder> while it has it, so the clients' DjGear sees it) through
-- the scripted gap legs to a free waiting spot, or in the event to the waiting spot of the next B2B DJ due
-- (GuestSet.replaced), who walks out for the set (benched) and back in after it; a B2B DJ due in while the guest has
-- the booth stays out the same way (the booth keeps its three spots). On the spot it takes the deck at once
-- (handover; Hina steps to a waiting spot and hypes), and the B2B's rotation holds; it mixes in the star's
-- guestSet.tracks new tracks (counted on its own CueClock's track changes) and hands back at the last one's swap
-- (B2B.swapAt, GuestSet.handBack): to Hina outside the event, to the next in the rotation in it; then it walks back
-- out to the hand-over point and is given back to the house (GuestSet.show(star, false): unanchored, its DJ attributes
-- cleared, back in its own folder). A stop (the visit sent home) ends the set at once the same way. The event ending
-- mid-set leaves it the deck (B2B.eventOff's keep); outside the event Hina is primary every tick but while the guest
-- has the deck. The club spawns no body for a visiting star (the house walks the rail group's members to the rail).
-- The set's end fires ServerStorage.<Event.folder>.<GuestSet.Ended> (starKey, played).
-- The drop signal: ServerStorage.<Event.folder>.<Kit.ClubLife.DropSignal>, a BindableEvent this script alone fires,
-- once per cue entry of the playing ECLIPSE track's map (Kit.ClubLife.Cues) as its time passes, with { track, kind,
-- time, peak } (CueClock steps the map each Tick at the player's place in its track: Track, TrackStart, PausedAt;
-- a track change or a seek resets it); a track with an empty map fires nothing. The hype DJs' drop move listens; the
-- B2B's track changes are the same clock's. A track's tempo for the B2B is its <TempoAttribute><key> BPM on
-- ReplicatedStorage.ClubLife when published, else its map's or NominalBpm.
--
-- Physics: the NPCs are solid, unanchored and server-owned, their parts NpcHeft times their material's density, so a
-- player walking into one pushes it a little; FallingDown and Ragdoll are off, so a push never topples one. A sitter is
-- welded to its anchored seat. The DJs' roots are anchored at the club console's edge, facing the crowd, and move by
-- CFrame.
--
-- Animation runs here, so it replicates: dances from Kit.ClubLife.Anim, the move changing every MoveChange seconds;
-- ClubDance picks each move (by the set mix for the kind of track, at the track's tempo and on its beat, with the
-- crowd moments on its peaks and the Jumpstyle pairs); walk, idle and sit from
-- Kit.ClubLife.Default by a small state animator (sitting -> Sit, moving -> Walk, else Idle), since the built
-- characters have no Animate script. The primary DJ rotates the DjLoops every DjLoopTime seconds and now and then
-- plays one of the DjReacts; its drop hands-up is ClubShake's, on each client. An id of 0 (not uploaded yet) is skipped. Every NPC
-- updates at Tick, not per frame. Destroying this script removes the crowd and the client values and frees its NPCs'
-- seats and spots.
--
-- Bodies, animation and walking are the shared modules in ServerScriptService.DalbitNpcs (NpcBody, NpcWalk), given
-- Kit.ClubLife's values; the pit spots are ClubSpots'; seats and pit spots are reserved in its Claims, which every NPC
-- script shares, so the house's NPCs and the dancers never head for the same one.
--
-- The modules (ServerScriptService.DalbitClub; each one's header is its contract), this Script the wiring alone:
--   ClubLifeNames      every name the modules use (pure)
--   ClubLifeDeps       the modules required once, in their fixed order
--   ClubLifeState      the one shared state, owned by these modules
--   ClubLifeGeo        the club's geometry in world space, the dancing areas and the B2B route's points
--   ClubLifeRules      the decisions as pure functions (spots, the DJ's loop, a trip's wants and moves, the schedule)
--   ClubLifeStint      a dancer's stint, one Tick at a time (pure)
--   ClubLifeCast       the fixed cast's looks (pure)
--   ClubLifeSetup      the client values, the crowd folder, the event's folder and signals, the teardown
--   ClubLifeMusic      the ECLIPSE player's track, the DJs' tempo, the drop signal and its listener
--   ClubLifeSpots      bodies, dancing spots and seats
--   ClubLifeDancer     the pit's and the VIP floor's dancers
--   ClubLifeDj         a DJ's role, act and scripted walks
--   ClubLifeBooth      the rotation, the handovers and the event's end
--   ClubLifeTrip       the B2B DJs' and the guest's way in and out, and the lounge
--   ClubLifeGuest      the guest set
--   ClubLifeB2BLoop    the B2B's controller, the night clock and the stand-aside
--   ClubLifeSpawn      the cast at start
-- Offline tests: studio/club/tests/clubliferules.luau, clublifestint.luau, clublifecast.luau.
--
-- Startup order: the modules required (waiting for each); the client values published and the crowd folder made
-- (ClubLifeSetup.publish); the floor raycast's exclusions (floorExclude); the event's folder, its change and its
-- signals (event); the teardown on this Script's Destroying; the wait for Workspace.Dalbit.Building.Lower.Eclipse
-- (findBuilding: the clients see the values before it); ClubDance (startDance); the drop listener (listenDrops); then
-- the cast (its looks drawn, Hina and the B2B's controller, the drop signal's loop, the pit's dancers, the VIP floor's).
-- Mirror of studio/club/ClubLife.server.luau in the project folder.
local DalbitClub = script.Parent
require(DalbitClub.ClubLifeDeps)
local S = require(DalbitClub.ClubLifeState)
local Setup = require(DalbitClub.ClubLifeSetup)
local Music = require(DalbitClub.ClubLifeMusic)
local Spawn = require(DalbitClub.ClubLifeSpawn)

Setup.publish(script)
Setup.floorExclude()
Setup.event()
table.insert(S.connections, script.Destroying:Connect(Setup.teardown))
Setup.findBuilding()
Setup.startDance()
Setup.listenDrops()

local dancerLooks, hinaLook = Spawn.cast()
Spawn.hina(hinaLook)
task.spawn(Music.dropLoop)
Spawn.dancers(dancerLooks)
Spawn.vip()
