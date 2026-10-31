# 6b1 service lift and communal trench: handover notes (builder4 to builder3)

builder4 held B1 (brief 22 item 7) briefly on 2026-10-31 before the user moved it to 6b2
(brief 23). No code or place work was done. These are the facts found and the interface
proposal sent to builder2 (then withdrawn, so builder3 can agree its own).

## Facts found

- Plan (`plans/render_plan.py`): `SVC_LIFT = (CORE[0] + CORE_WALL, LOBBY[3] + LOBBY_WALL,
  AXIS_X - 6, CORE[3] - CORE_WALL)` (about {46, 151, 62, 162}); `SVC_DOOR_MAIN = (152, 160)`
  (core west face, y range, the kitchen side); `SVC_DOOR_LOWER = (SVC_LIFT[0] + 2,
  SVC_LIFT[0] + 10)` (core north face, x range, toward the communal counter);
  `STAFF_ROUTE` starts at the lower door's middle.
- The door today: `studio/build/Build/Core.luau:195`, `Walls.door(leaves, "ServiceLiftDoor",
  "closed", ...)` with `F.ServiceDoor`; structural and locked (decision 61). Its trims:
  `Architecture.luau` 479, 535 (`ServiceLiftCasing`), 699 (`Threshold_ServiceLift`);
  `Circulation.luau` 1185; `Build/init.luau` 266, 273 and 2934 (the STAFF ONLY sign beside
  `SVC_DOOR_LOWER`).
- No car and no shaft exist. The passenger lifts are a stationary ride and teleport
  (README §22: doors shut, RideNear 4 s between 150 and 151, PivotTo, streaming wait, doors
  open); their code is `studio/lifts/` (Lifts 1247 lines, Dispatch 806, LiftBuild 527,
  LiftClient 670). Cars are built at server start into `Workspace.DalbitLifts`, outside the
  Building.
- Lower servers today post at the "ServiceLift" pickup in front of the closed lower door
  (`Kit.luau` ~7796-7837: ServerLowerA/B/C, post and pickup "ServiceLift"). ECLIPSE's B2B
  DJs also appear and leave in front of that door (README §14, "ECLIPSE B2B"): the car's
  opening must not break their route.
- builder2's b2-food (`studio/npc/Kitchen.luau`): ticket stages plate -> lift (a Lift job,
  the pass loads the tray at 151) -> ride (a pure timer, `cfg.LiftRide[floor]`, Kit
  `LiftRide = { [Kit.Lifts.LOWER] = Kit.Lifts.Dwell + Kit.Lifts.RideNear }`) -> carry (a
  Carry job from the 150 pickup). `Staff.luau`: Lift = "to the service lift on 151 to load
  the tray, then back".
- builder2's Grill (`DalbitFood/Grill.luau`): pure, `Grill.new(size, cfg)` with size a key
  of `cfg.Capacity`; place, flip, take by piece id; encode/decode to Part attributes.

## The proposal sent to builder2 (withdrawn; a starting point)

1. A `ServiceLift` module in `studio/lifts`, on the passenger lifts' stationary ride; one
   car, floors 150 and 151 (181 a later entry, brief 23 item 4); values in a
   `Kit.Lifts.Service` block. Kitchen stays pure.
2. Kitchen's ride stage ends on a real arrival, `Kitchen.arrive(k, id, now)`, with
   `cfg.LiftRide` kept as the fallback bound (no car in a test place, a stuck ride).
3. Server API: `stand(floor) -> CFrame` (load and unload point, replacing the "ServiceLift"
   post); `load(from, to, tray, ticketId) -> boolean` (onto a free rack slot, sends the car);
   `Arrived` (ticketId, floor) when the doors open with the tray aboard; `unload(ticketId) ->
   tray`; `rackFree(floor)`. Rack of 4 slots (two shelves of two).
4. Anyone rides (28) with call panels and a car panel as the passenger lifts. Runners don't
   ride in 6b1 (26); the car takes an NPC rider ticket for 6b2's 181 (27).
5. The tray is builder2's (main 11d994e: trays, ceramics and tablet stay with builder2): one
   Model with a PrimaryPart, handed in on load and back on unload.
6. Communal trench: split into grill sections (about one Grill per four stools), each a Grill
   record with a "Trench" capacity; one live setting per stool, banchan every few stools (43).
7. One tablet per trench section from builder2's tablet constructor.

## For 6b2 (builder4)

The 181 stop (decision 27, brief 23 item 4) needs the car to take a third floor key and a
service door in the garden's 181 lobby through `skygarden_plan.py`; builder4 will agree the
car's floor-list hook with builder3.

## builder2's answers (2026-10-31): the proposal is the B1 contract

builder2 accepted the proposal as the B1 contract and forwards it to builder3:
1-4 accepted as written (ServiceLift in studio/lifts, Kit.Lifts.Service; `Kitchen.arrive`
added by builder2 with cfg.LiftRide the fallback; stand, load, Arrived, unload, rackFree, 4
slots; anyone rides, runners don't in 6b1).
5. The tray is `FoodModels.tray` (decision 40), one Model with a PrimaryPart; its footprint
   comes from Kit.Food.Models with builder2's A2 report.
6. Grill registration: a Part tagged "DalbitGrill" (CollectionService); its top face's centre
   is the cooking plane's centre, its X and Z sizes the cooking area; attributes GrillSize (a
   Kit.Food.Grill.Capacity key; the trench adds "Trench") and GrillKey (a unique string). Its
   seats are the Seats under the nearest ancestor Model holding Seats, or an ObjectValue
   "Seats" pointing at a folder. One section per 4 stools is fine.
7. The trench's owner places one tablet per section with `FoodModels.tablet` and sets its
   GrillKey attribute to the section's key; builder2's runtime adds the prompt.
