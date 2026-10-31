# 6b2 survey notes (builder4's subagents, 2026-10-31)

## ECLIPSE booth and a guest DJ (HEXA, decisions 56, 72)

- Roster: ClubLife's local `djs` (ClubLife.server.luau:833-837), Hina always `djs[1]`;
  B2B DJs appended at their waiting spot (:1225-1236), removed on leaving (:1271-1279).
  Rotation is index arithmetic in studio/club/B2B.luau (nextPrimary :247, primaryAt :251,
  primaryFor :255, upcoming :269, eventOff :276), index 1 hard-coded as Hina.
- Rotation runs only in the event (`b2bLoop` :1393-1475); outside it :1460-1468 forces Hina
  primary every tick (the guest needs an exception there).
- `trip(look, side)` (:1187-1305) is the whole walk-in, booth and walk-out lifecycle from in
  front of the lower service lift door; `look` is a parameter; `wanted()` (:1190) keys on
  eventOn and early[look]: a guest needs its own condition.
- The booth has three spots (B.Deck and two B.Wait, Kit:5770; clearance asserts
  Kit:5812-5856); B.Djs = 3 (Kit:5713). A fourth body needs new spots and asserts.
- Early-DJ lounging on the VIP tiles (:1239-1265, EarlyDjs.mayLounge, VipMax Kit:5357) is a
  template for bodies on the VIP floor; no VIP-rail standing code exists.
- Tests: studio/club/tests/b2b.luau, early.luau, djplan.luau, djgear.luau, cueclock.luau.

## The 6a house and a star's party (decisions 48-51, 69)

L = studio/npc/Life.server.luau, K = studio/build/Kit.luau.
- Arrivals: `pass()` (L:2277) -> `Population.arrival` (Population.luau:84: size from
  PartySizes K:7638, itinerary from Itineraries K:7642, `canSeat`) -> `newParty` (L:1164,
  Machine.new) -> `arrive` by lift (L:1345) -> host desk (`arriveStep` L:1420) -> `seek`
  (L:1480) -> `Seating.choose` (Seating.luau:57, by venue only, a random best-fit table,
  keeping the zone's FreeTablesFloor 2, K:7690). Plug-in: a sibling of
  `Population.eventArrival` (Population.luau:126) returning kind "Star"; a fixed-member branch
  in `newParty`; a zone/table filter in `seek` (Kit.Npc.Zones K:~7697: "Lower.Rooms",
  "Portal.Terrace"); the ECLIPSE VIP leg reuses the event parties' `p.vip` spot set (L:416).
- Cap: `customersMax` (Population.luau:~66): Cap 47 less ThinPerPlayer per player, at least
  ThinFloor 16, at most the seats less SeatsPerPlayer 6 per player (K:7675-7678), times
  CrowdScale. Thinning exists only for players (`Population.leavers`, Population.luau:161,
  via `Seating.evictions` or customers over the ceiling, applied L:2342 through Machine's
  Leave: pay, then go). No path sends a party home for an NPC arrival: decision 69's "thin
  to make room" is new code, most simply the star party's size added to `excess` in
  `leavers`. Event parties sit outside the count (L:2300-2310): the fans' precedent.
- Walking: no formation or follow; each member walks its own point (`setWants` L:1260,
  `walkerLoop` L:1024, NpcWalk.walkTo NpcWalk.luau:486); the party moves on when all arrive
  or RegroupWait 4 s after the first (`verdict` L:1270). Group stand points: `standing()`
  (L:1304, HouseRules.spread with PartyGap/PartyRow): a diamond is a new spread function.
  Standing staff: POSTS (L:450-466), `place()` (L:472), anchored by `hold(npc, true)`
  (L:2078), "Watch" work for door staff (K:7840); walk then hold: a "Walk" want with reset
  and face (L:793) and a "Stand" want (L:1017).
- Host: post `HouseRules.post(Plan.HOST_DESK, "S", CounterGap)` (L:441), greet spot (L:442);
  GreetWait, GreetTime, GreetGap, GreetReach, Client.HostLine (K:7665, 7673, 7771-7773);
  queue Staff.luau:124-137 driven by `hostStep` (L:2126). Lobby spots `HouseRules.lobbySpots`
  (L:432, claimed L:1314); players in the core box by Plan.CORE / LOBBY_H (L:506).
- Animations (Kit.Npc.Anim K:7744-7758): Eat, Drink, Chat, Laugh, Toast, Grill, Bow, Cook,
  Pour, CarryTray, Tablet; one-shots Drink, Laugh, Toast, Bow (K:7761); play with
  `overlay(npc, name)` (L:543).
- Looks: HouseLooks.build (HouseLooks.luau:36) -> NpcLooks.build (NpcLooks.luau:247) ->
  Garments.dress; pools in HouseLookData.luau; the look-check (ROADMAP.md:53, DECISIONS
  1412, 1550-1553), deny-list tests studio/npc/tests/lookrules.luau.

## The Sky Garden's 181 service door and the jeongja (decisions 18, 27, 60)

studio/context/skygarden_plan.py; heights over the 181 floor (RISER 1).
- A closed west service door already exists at 181: Core.floor (Core.luau:156-196) always
  builds ServiceLiftDoor; SkyGarden.luau:99-111 passes face "west" and
  SG.CORE181.service = {152, 160} (skygarden_plan.py:51, SVC_DOOR from SVC_DOOR_MAIN;
  exported :1470). So 181's face is west, as 151's.
- Outside it, a level-0 moss bed (38, 94, 44, 229), 6 deep, not walkable; beyond it the
  observation deck DECK (1, 1, 38, 239) at level 1 (lines 94, 101-102), walkable at width 8;
  the deck strip x 28.3-38 by the door is 9.7 clear (the west column's ring ends at 28.3);
  a bench (11.8-14.2, 152.5-162.5) and a telescope (4, 145) clear of it.
- The north face is blocked by terrace fill and beds (T1 at level 2, T2 at 4): not usable.
- Needed: a paved pad ("service door", (38, 152, 44, 160), 0, "walk") in `walks()`
  (lines 333-359), one riser to the deck; a walk target ("service door", 40, 156) in
  `check_walk()`'s targets (1184-1194). `floor_obstacles()` (283-287) cuts the bed round
  every level-0 walk. The pad is exactly 8 wide: the check passes a corridor of exactly 2r.
- Walkability: `walk_grid()` (1081-1106), 0.5-stud grid; `check_walk()` (1130-1211) floods
  from the core's south door, one riser a move; obstacles `obstacles_mask` (1040-1065).
- The jeongja: PAV (136, 56) (line 151); plinth (124, 44, 148, 68) at level 1, maru
  (130, 50, 142, 62) at level 2; the 4 x 4 tea table at (136, 56), top 1.4 over the maru
  (TEA line 170; SkyGarden.luau:385-393); the railing's 4-wide west entry x 130.8,
  y 54-58 (1073-1078).
- Route from the lobby: core door x 62-74 -> axis walk (60, 94, 76, 116) -> garden walk
  (38, 82, 229, 94) -> pool landing (62, 74, 74, 82) at level 1 -> 11 stepping stones ->
  the plinth's west face at y 56 -> the maru entry -> the table. From the service door:
  pad -> deck south to the garden walk -> the same.
- Stones: 4.67-5.36 across, gaps 0.18-0.44, sharp turns at the first (yaw -89 to -29);
  checked only as a chain (narrowest >= 4, gaps <= 1). A tray-carrying NPC barely fits; the
  entry is about 3.7 clear inside the railing; the west floor cushion (x about 131-133.4,
  y 54.8-57.2) sits in the entry line and is not in the obstacle mask. The pool is wadeable
  (water 0.6 deep, the Water part decor).

## The terrace cart's place (decisions 29, 59)

plans/render_plan.py, the portal's south end (x 144-200):
- Loungers one rect (148.4, 10, 179.6, 18), centres x 150/157/164/171/178; umbrellas only in
  Kit (Kit.luau L2917-2925) at x 153.5 and 174.5; bench (156, 26, 184, 30); lean rail
  (144, 0.8, 200, 1.6); telescopes at x 185 and 192 (targets y 6.2, width 6); planters
  (191, 14, 198, 26), (191, 28, 198, 40), (191, 46, 198, 57), herb bay (191, 59, 198, 71),
  pine (191, 73, 198, 84); southmost grill (156.2, 58, 167.8, 70); cabana (175, 60, 187, 72);
  lawn (174, 46, 188, 194), walkable. Every south-end target is width 6; the portal's one
  width-12 target is (152, 97) inside the door (PORTAL_DOOR y 90-104 on x 144).
- Gaps: lounger east end to planters 11.4 (the way to the telescopes); bench east end to
  planters 7; loungers to bench 8.
- The spot literally beside the loungers (180.4, 14, 191, 24) closes the telescope way to
  4.4: rejected. Candidate A (179.9, 36, 191, 46): a 3-wide bartender strip x 188-191, a
  4-deep counter x 184-188, stools centred on x 181; 6.00 off the bench, back on the planters
  at the 28-40 bay and the 40-46 break, 14 from the cabana; 0 unreachable with its target
  (176.9, 41); visible from the door. Candidate B (y 31-41) closes the bench passage.
- Register: `reg("main", "drinks cart", ...)` (L711) and
  `target("main", "drinks cart", [...], CLEAR_AISLE)` (L795) in `extras_main` (L461-546).
