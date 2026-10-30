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
home the parties furthest into their stay. They pay and walk out. With about 400 seats this reserve lowers the NPC
count only at about 60 players. Whether the house should also thin visibly as players arrive is a round 3 note.

Arrivals: one party every `ArrivalGap` seconds. Its size comes from `PartySizes` and its itinerary from
`Itineraries`. A party that can't be seated now is tried again after `RetryGap`. At server start the house fills
at once (warm), each party placed part-way through its stay.

### Staff and the service queue
Seated parties raise jobs in `studio/npc/Service.luau`: Order (tablet), Serve (tray), Bill. A server covers some
zones and takes the oldest open job in them. A finished job sends the party its event (Served, Billed). The
roster, posts and uniforms are round 2 (Q6, Q7).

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
Round 2 (sent 2026-10-30): Q5 lift arrival (doors open client-side, rec), Q6 staff roster (about 17, rec), Q7
uniforms by venue (rec), Q8 a curated pool of about 40 customer looks (rec).
Round 3 (to send): hoods dropping at NPC tables, chat bubbles or gestures only, thinning with players.

## Code and tests
- `studio/npc/`: Claims, Machine, Service, Seating, Population (pure), NpcBody and NpcWalk (runtime).
- `luau studio/npc/tests/run.luau` runs the offline tests: the machine's paths, timers, early leave and stray
  events; the service queue; the seat reserve and best fit; arrivals and leavers; claims. It also runs a simulated
  three-hour evening of the pure modules together, with 40 players arriving in the second hour. It checks that no
  party is stuck past its bound, customers stay under the ceiling, and a broken zone floor is mended within a bill.
- `luau-analyze` reports no errors on the pure modules except the Roblox global `script` in Population's require
  line. On the runtime modules it reports only Roblox globals (no definitions file is installed).
- Seat-group approaches: `plans/npc_approaches.py`, results in `approaches.md`.
