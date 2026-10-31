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
