# Phase 6a notes: NPCs (offline stage)

Builder b4, brief `docs/prompts/14-npcs-prep.md`, branch `6a`. The place is held by others, so this stage is
design, questions and offline code. Place work (seat discovery against the live Building, Play pathing, looks and
captures, the ClubLife re-gate) comes when the director hands b4 the place.

## The design

### Customers: parties
Customers come as **parties of 1 to 6** (round 1, rec). A party arrives by lift on the floor of its first venue.
On the main floor the host greets it with a bow (**greet only, no escort**: round 1, rec). It is seated together
at one table, orders, eats, pays and leaves. Some parties go on to UMBRA or ECLIPSE afterwards, following the
brand's Fire, Shadow, Darkness evening (`docs/BRAND.md`). An itinerary is a list of venues, e.g. `Hwa>Umbra`.

The party's state machine is `studio/npc/Machine.luau` (pure Luau, so it runs in the offline tests):

| State | What happens | Leaves by |
|---|---|---|
| Arrive | out of the lift into its floor's lobby | Arrived: Greet (venue with a host) or Seek; Failed: Gone |
| Greet | at the host desk, waiting for the host's bow | Greeted, or GreetWait: Seek |
| Seek | the runtime asks Seating for a table in the leg's venue | Found: ToSeats; NoSeats: next leg or Leave |
| ToSeats | walking to the table | Arrived: Order (venue with service) or Stay; Failed: Seek, then next leg or Leave after SeekTries |
| Order | a server comes with a tablet | Served, or OrderWait: Wait |
| Wait | the food is on its way | Served (tray), or FoodWait: Stay |
| Stay | eating, grilling, chatting, toasting (HWA), drinks (UMBRA), the club (ECLIPSE) | the stay ends: Pay, or the next leg where no bill comes |
| Pay | a server brings the bill | Billed, or PayWait: next leg or Leave |
| Leave | back to the lift | Arrived or Failed: Gone |

Every wait has a timer, so a missing server never strands a party. An early **Leave** (the population controller
giving tables back to players) makes a seated party pay first, then walk out. Nobody vanishes in view, and the rest
of the itinerary is skipped. In ECLIPSE (`club` venue) the guests dance and sit one by one beside the 12 club
dancers, sharing their pit spots and seats through `Claims`.

While seated, each guest draws an animation every `ActivityGap` seconds from the venue's and state's weights
(`Machine.activity`): Eat, Grill, Chat, Drink, Toast, Laugh.

### Giving way to players: the seat reserve
Round 1 (rec): players always find a table. `studio/npc/Seating.luau` keeps `FreeTablesFloor` tables free in every
zone (all of them in a zone that small), so an NPC party only takes a table when one more stays free after it.
`studio/npc/Population.luau` caps customers at `Cap` and at the house's customer seats less `SeatsPerPlayer` per
player. When players take a zone's free tables, `Seating.evictions` names the zone and `Population.leavers` sends
home the parties furthest into their stay. They pay and walk out. The house also thins as players arrive (round 3,
rec): customers are `Cap` less `ThinPerPlayer` per player, never under `ThinFloor` (36 less one per player, at
least 12). The seat reserve alone would only bite at about 60 players.

Arrivals: one party every `ArrivalGap` seconds. Its size comes from `PartySizes` and its itinerary from
`Itineraries`. A party that can't be seated now is tried again after `RetryGap`. At server start the house fills
at once (warm), each party placed part-way through its stay.

### Staff and the service queue
Seated parties raise jobs in `studio/npc/Service.luau`: Order (tablet), Serve (tray), Bill. A server covers some
zones and takes the oldest open job in them. A finished job sends the party its event (Served, Billed). The
server machine is `studio/npc/Staff.luau`: AtPost, then ToPickup (Serve only: the kitchen pass upstairs, the service
lift downstairs), ToTable, Acting for `ActTime`, Returning. The host keeps a queue of arrivals and greets them in
turn (`GreetTime`). By round 3, against the rec, a player sitting down raises a Visit: a server comes by with the
tablet, a look only, with no menu and no event. The host greets players too.

The roster (round 2, rec, about 17): the host at the host desk; 4 main-floor servers (south and core-side dining,
north dining, terrace and east wing, a floater); 2 lower HWA servers, who fetch from the service lift; 2 cooks on
the kitchen line and 1 at the pass; bartenders at the glass bar, UMBRA's bar and ECLIPSE's service bar; a DJ at
the hall's console (Hina stays in ECLIPSE); ECLIPSE's coat check, security at the podium and the VIP host. Players
replace them in 6c, which is out of this release's scope.

Uniforms (round 2, rec): HWA front of house in a black shirt and trousers with a long charcoal apron, the host in
a black suit; the kitchen in white chef coats; UMBRA's bartender in a black waistcoat over a white shirt; ECLIPSE's
staff all in black, security in a black suit. Customers come from a curated pool of about 40 smart-casual evening
looks, each used by at most one NPC at a time and judged once from captures. Parties arrive and leave by lift, and
the doors open client-side (round 2, rec). Speech is gestures plus the host's line, "어서 오세요" over "Welcome to
DALBIT" (round 3, rec). Hoods drop at NPC tables too (round 3, rec).

### Shared mechanics with ECLIPSE life (integrator's decisions)
- `studio/npc/NpcBody.luau` (spawn from a look, enter, own and hold, seat and unseat, the state animator) and
  `studio/npc/NpcWalk.luau` (paths, sidestep round players, walkTo, floorUnder, seat approaches) were moved out of
  6e's ClubLife **unchanged**. ClubLife now requires them with Kit.ClubLife's values. They read every value from a
  cfg table, never Kit, so the 6a script passes its own (its agent radius among them).
- `studio/npc/Claims.luau` is the one registry of reserved seats and pit spots for every NPC script on the
  server. Seats are keyed by the Seat instance and pit spots by `"Pit:" .. index`. ClubLife frees its claims when
  destroyed.
- All are Rojo-mapped into `ServerScriptService.DalbitNpcs`. ClubLife's behaviour is meant to be identical. It is
  re-gated in Play (6e's gate) once b4 holds the place.
- Agent radius is set per route: 2 on the aisles (as 6e), at most 1.5 into UMBRA's groups (U10), and at most 5 as
  the G1 ceiling on the stair. NPCs are 1.2x like 6e (6e-17). Seated NPCs are welded to their anchored seats, as
  in ClubLife. Every 6a NPC model carries the CollectionService tag `DalbitNpc` (agreed with b3 for 5d's NPC
  footsteps). The NPCs live in their own Workspace folder, not `DalbitCrowd`, which ClubLife clears on start.

### Sound (agreed with b3, 5d)
5d owns the walla beds, grill sizzle, kitchen bustle and footsteps. 6a sets a `WallaLevel` attribute (0..1) on
each walla zone's `Sound_<zone>` model from that zone's seated count. The zones are provisional until 5d's round
3: Dining, Hwa, Umbra. 6a may add one-shots (the host's greeting, kitchen calls) as `Kit.Sound.Assets` entries
from the licensed library, with the plan sent to b3 first.

### Animations
Round 1 (rec): 11 new keyframed animations built with 6e's pipeline (`studio/anim/build_anims.py`) and uploaded by
the user. Seated, upper body only: Eat, Drink, Chat, Laugh, Toast, Grill. Standing staff, upper body only: Bow,
Cook, Pour, CarryTray, Tablet. They play at Action priority over the default walk, idle and sit.

## Questions and answers
Round 1 (the user, 2026-10-30, all rec; brief 14 §5): parties of 1–6; the seat reserve; the host greets only;
about 10 custom animations through the 6e pipeline.
Round 2 (the user, 2026-10-30, all rec; brief 14 §5 item 2): Q5 lift doors open client-side, Q6 the full roster
of about 17, Q7 uniforms by venue, Q8 a curated pool of about 40 customer looks.
Round 3 (the user, 2026-10-30; brief 14 §5 item 3): Q9 thin by one per player, at least 12 (rec); Q10 hoods drop at
NPC tables (rec); Q11 gestures plus the host's line (rec); Q12 **servers also visit seated players with the
tablet**, a look only (against the rec of host only), and the host greets players.
Scope (the user): 6a ends at built, gated NPCs; no 6b. Place order 5c2, 5j, 5c3, 5d, then 6a.

## Code and tests
- Pure (offline-tested): `studio/npc/` Claims, Machine, Service, Seating, Population, Staff, HouseRules, ClubSpots,
  HouseLookData (the 40 customer looks and the staff's uniforms, with shoes, garments and each look's intent);
  SeatGroups' grouping functions.
- Runtime: `studio/npc/Life.server.luau` (ServerScriptService.DalbitNpcs.Life: parties, staff, the host, visits,
  walla), NpcBody, NpcWalk, NpcLooks (describe, restPose and build, shared with ClubLooks; an optional shoe pair),
  HouseLooks (wears HouseLookData's looks, then their garments), Garments (the apron, the chef front and the waistcoat
  from Parts welded to the rig, the user's round 4; `catalog.md` section 5), SeatGroups; `studio/npc/client/HouseClient.client.luau` (the host's bubble).
- Lifts: `studio/lifts/Lifts.luau` (ServerScriptService.DalbitLifts.Lifts), the contract agreed with b1 for 5o:
  `arrive(floor, n, timeout)` and `depart(floor, n, timeout)` return tickets with spots and open, done or close.
  Floors "150" (lower) and "151" (main), and every value, are in `Kit.Lifts`. The stub slides the existing doors
  client-side (`studio/lifts/LiftStub.client.luau`, ReplicatedStorage.DalbitLifts.LiftStub), so the user's round 2
  Q5 holds if 6a ships before 5o (the director). 5o replaces the stub's insides and deletes LiftStub. In the stub,
  departing guests vanish in the lobby once the doors shut.
- Swing doors: a walk into or out of UMBRA or ECLIPSE holds the three swing doors open (`HoldOpen`, as the
  pathfinding gate does; `Kit.Npc.Doors`), so the bookcases visibly swing for NPCs and the club leaks while they
  pass.
- The two lower servers also serve UMBRA's tables (no UMBRA server in the round 2 roster; its bartender keeps the
  bar). Walla zones follow 5d: Dining (main-floor dining and the east wing), Hwa and Umbra.
- Values: `Kit.Npc` (party, staff, roster, posts, work loops, the 11 animation ids, club guests, walla, the garments'
  colours) and
  `Kit.Lifts`. Body and walk values reference `Kit.ClubLife`, one source.
- Tests, from the repo root: `luau studio/npc/tests/run.luau` (27: the machine, the service queue, seating,
  population, staff, claims, and a simulated three-hour evening with 40 players arriving),
  `luau studio/npc/tests/seatgroups.luau` (18), `luau studio/npc/tests/life.luau` (22: the runtime's pure rules,
  with plan-region checks of greet, regroup and lift spots), `sh studio/npc/tests/kit.sh` (19: Kit's 6a cross-references, against the real Kit with Roblox stubs), `luau studio/npc/tests/looks.luau` (12: every look's
  slots, kinds and intent, no twins with the club, the roster's uniforms, the garments).
- `luau-analyze`: only Roblox globals and types are unknown (no definitions file is installed).
- ClubLife now uses NpcBody, NpcWalk, Claims, ClubSpots and NpcLooks. Every move was audited as identical (the pit's
  85 spots in the same order). It is re-gated in Play with 6e's gate when b4 holds the place.
- Animations: 11 in `studio/anim/out` (Eat, Drink, Chat, Laugh, Toast, Grill, Bow, Cook, Pour, CarryTray, Tablet),
  uploaded by the user, ids in `Kit.Npc.Anim`; contact sheets in `anim-sheets/`.
- Seat-group approaches: `plans/npc_approaches.py`, results in `approaches.md`; seat groups and posts in
  `seat-groups.md`.

- Review (an independent read-only subagent, after the runtime was written): nine findings, all fixed. Parties
  already going no longer cause repeat evictions; only seated players evict; stragglers are set onto their seats;
  ClubLife's floor rays ignore the house's NPCs; club seat claims are per guest; a server passes over an
  unreachable job for `JobCooldown`; failed threads mark their guests and Arrive has a deadline (`ArriveLimit`); a
  failed rescan after a Building swap is retried; Visits are posted only where a server works.
- Looks (round 4): a shoe slot in NpcLooks (the club's looks build as before); Part garments in
  `studio/npc/Garments.luau` (Apron, ChefFront, Waistcoat, welded to the torso, sized from the rig's parts, colours
  from the Palette through `Kit.Npc.Garments`); the data in `studio/npc/HouseLookData.luau` (40 customers, 17 staff
  looks over 7 uniforms, each with its intent for the Sonnet judge); picks and reasons in `catalog.md` section 5.

## Play checklist (when b4 holds the place)
1. Life starts with every module mapped and no errors; ClubLife's 6e gate passes again (dancers and Hina unchanged,
   pit spots shared without collisions).
2. Every animation id loads in DALBIT (group-owned); NPCs are 1.2x, tagged `DalbitNpc`, with no names shown.
3. Lifts on both floors: the stub pairs the leaves, each slides its own width; arrivals appear once the doors are
   open; the doors close after done or close.
4. The host's greet spots clear the door path and the desk; the bow and the two-line bubble show; a player leaving
   the core is greeted once.
5. Seat approaches at every group type, UMBRA at radius 1.5 and the communal counter; the forced sit after a failed
   walk.
6. Hoods and vents respond at NPC tables (round 3).
7. The swing doors open for NPC walks and close after.
8. Cross-floor parties use the stair; HWA parties reach UMBRA and ECLIPSE.
9. Servers: table points on the floor, the pickups at the pass and the service lift, CarryTray and Tablet; counter
   gaps at every post.
10. The hall DJ at the console; door staff's occasional Tablet.
11. Club guests dance facing the console, sit, regroup in the vestibule and leave.
12. Seated activities play over the sit pose without breaking it.
13. WallaLevel once 5d's Sound_Dining, Sound_Hwa and Sound_Umbra exist.
14. A seated player gets one Visit; player tables evict NPC parties, which pay and walk out.
15. The warm start fills about 36 customers; a long session keeps every party within its bounds (the ROADMAP gate:
    a full evening without getting stuck).
16. A Building swap re-warms the house.
17. Looks: the clothing rule's judgement is done (TestPlace, 2026-10-30: all 100 house, street, keeper and club looks
    pass the Sonnet judge from front and side captures; DECISIONS 6a-29). In DALBIT: every look wears its listed items
    and garments, and three lineup rows (the staff, then customers) still read right under the house's dusk light.
18. Stragglers set onto their seats; servers reach UMBRA's wall-backed seats through the approach points; club
    dancers never stand or sit on house guests.
19. Walk back (6a-27): a dancer pushed a little off its spot shuffles back dancing; pushed off the pit, it stops,
    walks back on the navmesh facing its way and dances again; a walker held up by a player waits and re-plans and is
    not set anywhere; only a truly stuck walker is set onto its goal, with a "set onto" warning naming the reason
    (NoPath or Stuck). Re-run ClubLife's 6e gate with this. A leaving party gathers in the lift lobby before it
    calls; a guest held off its door spot past BoardPatience is set onto it (the warning names BoardPatience).
