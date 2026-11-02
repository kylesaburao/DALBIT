# Bug triage, 2026-10-31 (d2, the bug-triage director)

Owner of this file: d2 (session started by the director k-bbq-roblox-51). Read-only triage: per bug the cause, the
evidence (file:line), the owning builder, the proposed fix and the user's ruling in their words. The director routes
each ruled fix to its owner.

Read at: main `0aed7e52` (bugs 3, 6, 7, 8 at `13a75309`, spot-checked at `48005cef`; the commits between touch gates, tests and one type annotation); b2's integration branch `6b3-b2` `e88d21dd` (bugs 1, 2, 4, 5).

## 1. Orders dropped; drinks cart orders never arrive and are lost on a move (brief 23 item 13, HEXA bug 1)

- **Cause, part A: "drops every order after the first" (the HEXA run).** Not a latch. `admit` refuses a request
  silently on three tests only: a bad key, the per-player rate limit (`OrderGap` 2 s), and `mayOrderAt`
  (seated at that table on main; `Tables.mayOrder` on 6b3-b2). The limiter only records allowed requests, so it can't
  block later orders. The HEXA agent fired the remote for Cart_Garden, GlassBar_1 and Jeongja_1 while seated
  elsewhere (or less than 2 s apart), and `mayOrderAt` or the limiter refused them, as designed. A probe artifact, not
  the user's bug. The real fault is that every refusal is silent: no reason reaches the player.
- **Cause, part B: "lost when the diner moves to another table" (proven by code).** A tablet place (the cart, the
  bars, the jeongja) has no setting and so no "place" in Setting. A move only follows a diner through
  `Setting.onMoved`, which only fires when the player had a place. Sitting down at a grill table after the cart
  therefore never calls `placeMoved`: the open cart ticket is not moved (`FoodBus.move`), the menu doesn't follow
  (`MenuServer.follow`), and the cart meal ends after `SittingGrace`, so the order and its progress vanish from the
  panel. The ticket itself keeps the cart's key and still goes to the empty cart stool. Same on 6b3-b2 (FoodMoves
  hooks only `Setting.onMoved`).
- **Cause, part C: "never seemed to come" (not proven).** The cart's bar lane is served (static roster), and
  b4's HEXA run saw one Cart_1 order made, picked up, served and the bartender return, after turn 2 widened
  CART_STRIP to 4.5 because the bartender stuck (b23-q9). The user's sighting may predate that widening, or be
  part B (the user moved before it came). A missing delivery also only warns in the server log
  (`Food: ... is at no table the house serves`), never to the player.
- **Evidence:**
  - `studio/services/ServerScriptService/DalbitFood/MenuServer.luau:176-192` (`admit`, silent `return`s; same on
    6b3-b2 at 176-190); `MenuRules.luau:136-160` (the limiter records only allowed requests);
  - `Food.server.luau:1017-1019` (`mayOrderAt`: seated there), `:1025-1036` (`toKitchen` warns only);
  - `Tables.luau:28-35` (a tablet place has no setting); `Setting.luau:1189-1197` (`placeOf` reads only settings),
    `:1405-1413` (`Setting.move` needs `placeOf`), `:1360-1396` (`moveAcross` fires `onMoved`);
  - `Food.server.luau:1197-1218` (`placeMoved`: `MenuServer.follow` and `FoodBus.move` only from `onMoved`),
    `:975-977` (the meal ends after `SittingGrace` at a tablet place);
  - `studio/npc/LifeFood.luau:142-170` (a player's order) and `FoodRules.luau:442-465` (`ticketMove`: a mover's own
    personal classes follow).
- **Owner:** b2 (DalbitFood: Food/FoodMoves, Setting, MenuServer; DalbitBars is b2's too). The cart bartender's walk
  is b1's (studio/npc) only if a fresh Play run still shows a cart order not delivered.
- **Proposed fix:**
  1. When a player sits at another table (grill or tablet place) while they have open tickets at a tablet place,
     run the same move as a SWITCH: their own drink tickets follow (`FoodRules.ticketMove`, `FoodBus.move`), the menu
     follows (`MenuServer.follow`) and the switch card shows (brief 22 item 38), so drinks in flight follow the diner.
  2. No silent refusals: `admit` and the order path send the player a short reason (a toast) when an order is
     refused or can't be delivered, and `toKitchen`'s warning goes to the player too.
  3. Then one TestPlace2 Play check: order at the drinks cart, wait for delivery; order again and move to a grill
     table before it arrives.
- **Ruling (the user, 2026-10-31):** "Follow + no silent refusals" (the recommended option): sitting anywhere else carries open cart drinks and the menu with the diner (switch card shown), every refused or undeliverable order tells the player why in a toast, then one test-place check of order then deliver, and order then move.

- **Follow-up (the user, 2026-10-31 night):** the switch card exists only for Setting places, and cart, bar and
  jeongja tablet places make none (b2). "Follow with a toast": drinks follow at once with the toast YOUR DRINKS FOLLOW
  YOU, with no ask-first card. "Drinks only": cart food stays where it was ordered, with the toast YOUR FOOD STAYS WHERE
  YOU ORDERED.

## 2. Loungers' food lands on the floor (HEXA bug 2)

- **Cause (proven by code and plan):** the wind portal's loungers (Cart_Garden, 10 loungers, no tablet) have no
  surface beside them. The portal garden builds loungers and umbrellas only (`Plan.LOUNGER_X` 150 to 178, 7 apart,
  3.2 wide, so 3.8 gaps; umbrellas in gaps 1 and 4). SeatServe finds no top within reach and no tablet, so as
  written (its step 3 and 4) the first glass goes to the hand and everything else is laid on the paving. SeatServe is
  doing what its contract says; the gap is that the loungers were given nowhere to put food. 6b3-b2 doesn't change
  SeatServe.
- **Evidence:** `SeatServe.luau:1-20` (steps 1 to 4); `studio/build/Build/init.luau:1296-1311` (loungers and
  umbrellas, no table); `studio/build/Plan.luau:308-310`; `docs/detail-notes/6b/interfaces.md:398` (Cart_Garden,
  10 loungers, no tablet); DECISIONS b23-8 (the cart's lane carries to the portal loungers).
- **Owner:** b6 (Plan and Build: a new side table) if the fix is furniture; b2 (SeatServe) if the fix is a laying
  rule.
- **Proposed fix:** a small oak side table in each gap between loungers, at lounge-table height, so every lounger has
  one in reach; in the two umbrella gaps the umbrella pole stands through the table's centre (a patio umbrella table).
  Through `plans/render_plan.py` first (walkability checks). SeatServe then finds it as a top with no code change.
  Build note: each table is its own chunk (Model), never inside a `Lounger_*` or `Umbrella_*` chunk, because SeatServe
  skips the seat's own furniture Model whole; centred along the lounger's length, level with its Seat (the Seat spans
  the whole lounger, `Fitout.luau:367`), so the top lies within `Kit.Seats.Reach` (4, the diner's reach,
  `Kit.Food.Eat.Reach`) of the seat.
- **Ruling (the user, 2026-10-31):** "Side table in each gap" (the recommended option): a small oak side table at lounge height in each gap between the wind portal's loungers, the umbrella pole through the table in the two umbrella gaps; through the plan's walkability checks first. Owner b6 (Plan and Build); no SeatServe change.

## 3. F9 NoPath or Stuck for NPCs (HEXA bug 3)

- **Cause (the print is proven; the root causes are not):** all four lines come from one Life path in studio/npc. The
  walker (`NpcWalk`) fails with NoPath (no computed path and no direct fallback) or Stuck (no progress for StuckTime),
  `LifeWalk.walkWant` tries its points, then sets the NPC onto its place with a warning that carries the from and to
  plan coordinates. The handoff didn't record those coordinates. Likely causes per NPC (from the code, unproven):
  - Jaewon (Gather, a leaving guest): each lift door has two wait spots; when too few are free, guests are sent to a
    shared spot (`HouseRules` adds the same spot again), so one walks into a body already standing there.
  - ServerLowerB (Post): three lower servers share one post strip along the service lift's north face, beside the
    pickup; `LifePlaces.place` quietly falls back to the bare slot when no slot is clear, so B may walk into A or C.
  - Joonho (Spot, an ECLIPSE pit dancer): pit spots sit 2 in from the pit's edge (`SpotInset` 2) with an agent
    radius of 2 on 4-stud voxels, so edge spots can fall off the walkable area.
  - Taeho (Regroup, a celebrity guard): the regroup sends the whole party (5 stars and their guards) at once through
    the VIP ledge's 6-wide gap with plain walks, not the guards' follow, so bodies block each other.
- **Evidence:** `studio/npc/NpcWalk.luau:1292` (NoPath), `:1374-1380` (Stuck); `LifeWalk.luau:142-161`, `:197-208`
  (the warning), `:427-452`; `HouseRules.luau:358-366` (shared spots); `LifePlaces.luau:133-144`, `:177-230`;
  `studio/build/Kit.luau:5400-5403` (`SpotSpacing` 4, `SpotInset` 2, `AgentRadius` 2); `LifeSeek.luau:52-66`
  (regroup with `setWants`). No offline gate covers wait spots, posts, pit spots or regroup points.
- **Owner:** b1 (studio/npc, DalbitCeleb). The pit spot values are `Kit.ClubLife` (b4 agrees).
- **Proposed fix:** fix the four likely causes: no shared lift wait spots (extra guests stand in a second row
  behind the door's spots); the lower servers spread along their post strip or get their own spots, and
  `LifePlaces.place` warns when it falls back to an unchecked slot; pit spots kept further in from the pit's edge
  (`SpotInset` at least the agent radius plus a voxel, or spots the walker rejects dropped); guards follow their stars
  when regrouping (`Visit.withGuards`), with the regroup test extended to the largest visit. The next test-place run
  checks the four warnings are gone.
- **Ruling (the user, 2026-10-31):** "Fix all four likely causes" (the recommended option). Owner b1; the pit spot
  value with b4.

## 4. YOU and TABLE limits count only in-progress orders (brief 22 item 46)

- **Cause:** on main, the open items count only tickets with a state word (sent, cooking, chef's plate, on its way);
  delivery frees the slot, so food piles up.
- **Already fixed on 6b3-b2** (d084bee7, "item 46 limits count what the table holds"), not on main yet:
  `FoodMeals.openAt` adds the delivered items still on the table (`TableHolds.count`) to the orders in progress.
  A delivered item counts until it is finished (emptied, `FoodRules.finished`) or cleared; a drink's bottle doesn't
  count as an extra item; banchan count one item per pair. At an Open table (6b3's walk-up tables) the TABLE cap is
  one diner's (`Kit.Food.Open.CapDiners`).
- **Evidence:** main `Food.server.luau:846-881` (`openItems`/`openAt`: tickets only); 6b3-b2
  `FoodMeals.luau:118-195` and `TableHolds.luau:1-20`.
- **Owner:** b2. Lands when 6b3-b2 merges.
- **Open point for the user** (brief 22 item 46 asked to confirm it): an emptied plate or glass frees its slot at
  once, before a server clears it away. That is how 6b3-b2 does it.
- **Ruling (the user, 2026-10-31):** "Free when emptied" (the recommended option): an emptied plate or glass stops counting at once, as 6b3-b2 already does. Closes when 6b3-b2 merges.

## 5. The lower communal table's seats repeat SEAT 1 to 4 (brief 22 item 47)

- **Cause (proven by code):** the lower floor's long communal counter (21 stools a side) is split into grill
  sections of four stools, two facing two (`Kit.Npc.CommunalRun` 2), each its own table key (`Communal1`,
  `Communal2`, ...), so a party's group and a grill section are the same stools. Setting numbers seats per table key
  (`numbersOf` over `Tables.seatsOf(key)`), so every section counts 1 to 4.
- **Evidence:** `studio/build/Build/init.luau:1570-1603` (`communalSections`, keys `Kit.Grills.Communal.Key .. k`);
  `studio/build/Kit.luau:8536` (`CommunalRun = 2`); `Setting.luau:877-900` (`numbersOf`),
  `PlaceRules.luau:68-98` (`number`: clockwise within one key).
- **Owner:** b2 (Setting's numbering and the labels). Not b1: the NPC seat groups only define the sections.
- **Proposed fix:** number the communal counter's seats across the whole counter, SEAT 1 to 42, in one order
  (south row west to east, then north row), wherever a seat number shows (the seat prompt, the tablet, the switch
  card, the party HUD). The sections stay as they are for the grills and parties.
- **Ruling (the user, 2026-10-31):** "SEAT 1 to 42 across" (the recommended option): one number per stool across the whole counter (south row west to east, then north row), everywhere a seat number shows; the grill sections stay as they are. Owner b2.

## 6. RELEASE of a booked room keeps the booker's table (brief 29 item 9)

- **Cause (proven by code):** booking a room never writes to Setting, and RELEASE undoes only what booking wrote
  (the booking, its seat claims, the booked seats, the plate and glow looks, the room's published state). The table
  assignment that stays is Setting's: the place the booker took by sitting at the room's table (`owners`), or the
  desk's lead hold (`leads`) when they came through a party or join hold. `Setting.assigned` reads both, so the
  tablet and CHECK still treat the booker as that table's diner. Leaving the server already clears both
  (`Setting.leave`); only RELEASE misses them.
- **Evidence:** `studio/npc/HostDesk.luau:730-749` (`release`: no Setting call), `:714` (`book`), `:309-311`, `:383`
  (`Setting.lead`); `Setting.luau:1201-1203` (`assigned`), `:1259-1273` (`leave`); `Food.server.luau:616`, `:1023`.
- **Owner:** b1 (HostDesk), with b2 adding the Setting call (Setting is b2's).
- **Proposed fix:** on RELEASE, for each of the room's tables, end the desk's holds there (clears the lead) and drop
  the booker's place there through a new `Setting.unassign(key, player)` (Setting.leave's per-table part, without
  marking the place checked, so a still-seated booker isn't left with a "checked" place).
- **Ruling (the user, 2026-10-31):** "Release clears it" (the recommended option): releasing ends the booker's hold
  and their place at every table in that room, as if they had never sat there; a booker still seated can sit and
  order again normally.

## 7. A held photocard clips into the arm (brief 23 item 14)

- **Cause (the offset is proven; the clip is inferred from the geometry):** the card is welded at the fingers' grip
  point, then moved `up` 0.36 along the hand's +Y, which points up the arm toward the elbow, and only `out` 0.1 in
  front of the hand. So the card's centre sits back along the forearm, inside it. Nothing raises the arm: there is no
  card-hold animation (none in `Kit.Celeb.Anim`, `studio/anim/out` or USER_REQUIRED_ACTIONS), so the card follows
  the hanging idle or walk arm.
- **Evidence:** `studio/services/ServerScriptService/DalbitCeleb/Celeb.luau:103-124` (`attach`:
  `... * CFrame.Angles(g.tilt, 0, 0) * CFrame.new(0, g.up, 0)`); `Kit.luau:11229` (out 0.1, up 0.4, tilt 15);
  `CelebRuntime.luau:218-230` (`hold` only welds).
- **Owner:** b1 (DalbitCeleb).
- **Proposed fix:** the card hangs from the fingers in front of the hand, face out, clear of the arm (flip the `up`
  term to point away from the arm and raise `out` past the hand's half depth); the arm stays as it is, no upload.
- **Grip term checked:** `CelebCard.grip` (`CelebCard.luau:299-301`) turns `tilt` to radians and makes `up` the card's
  height times 0.4, so the broken term is `CFrame.new(0, g.up, 0)`: Kit's comment means "standing up from the
  fingers", but with the arm hanging the hand's +Y points to the elbow.
- **Ruling (the user, 2026-10-31):** "Move it out of the arm" (the recommended option), no hold-out arm pose.

## 8. The STAFF panel's VISIT chips do nothing (brief 23 item 15)

- **Cause (the wiring is intact; two faults proven, which one the user hit is not):** the chip fires the staff
  panel's remote, the sky server checks it and calls the celebrity runtime's `visit`. Then:
  - every refusal is silent: the sky server throws away `visit`'s answer ("Full", "Unknown");
  - "Full" counts parties already leaving: a visit may start only while fewer than `Overlap` 2 visits are active, and a
    visit sent home stays in that list until its party has left the building. Tonight's own visits and leaving
    parties fill both slots (b4's HEXA run saw exactly this: a second visit refused as Full while one was leaving);
  - a started visit waits silently until a table is free for it.
- **Evidence:** `studio/sky/Sky.server.luau:1038-1046` (`visit` drops the result); `CelebRuntime.luau:193-205`
  (`R.visit` returns the action), `:177-191` (`sendHome` keeps the visit); `CelebRules.luau:196-198` (`canStart`);
  `Kit.luau:11191` (`Overlap = 2`); `LifeParties.luau:268` (`R.gone`); `LifeController.luau:172-186` (waits for a table).
- **Owner:** b1 (DalbitCeleb) for the count; b5 (studio/sky: Sky.server and the panel) for showing the reason.
- **Proposed fix:** a visit sent home or leaving frees its slot at once (`canStart` counts only visits not going
  home), and the panel shows a short reason when a press is refused or the visit waits for a table.
- **Ruling (the user, 2026-10-31):** "Raise the limit to 3, show the reason, AND free slot on leave" (the user's own
  answer, combining the options): `Kit.Celeb.Overlap` 3 (`Kit.luau:11191`); a visit sent home or leaving frees its slot at once; the
  staff panel shows the reason for a refused press or a visit waiting for a table. Owners b1 (DalbitCeleb: the count
  and `Overlap`) and b5 (studio/sky: Sky.server passes the answer on, the panel shows it).

## 9. Console error: asset 203785492 "has the wrong type" (TestPlace4's Play run)

- **Cause (already traced in 5c1):** not the place. The id is in no property of the place's instances and in none
  of its scripts, and the three errors start as Studio's plugins load: Studio or a plugin.
- **Evidence:** `studio/Workspace.README.lua:4046-4049`; `docs/DECISIONS.md:1032-1034`;
  `docs/detail-notes/5c1.md:155-157`; no match for `203785492` anywhere under `studio/` or `plans/` at `0aed7e52`.
- **Owner:** none.
- **Proposed fix:** none; close as known. Keep README's console-errors note.
- **Ruling (the user, 2026-10-31):** "Close as not ours" (the recommended option). Closed; no fix.

**Bug 3 follow-up (the user, 2026-10-31 night):** the second wait row behind the lift lobby's door spots doesn't fit:
it would stand in the core door's walking line (b1). The user chose "Only no sharing": no spot is ever shared, a guest
who finds no free wait spot waits where they are, and fans' spot release is unchanged.
