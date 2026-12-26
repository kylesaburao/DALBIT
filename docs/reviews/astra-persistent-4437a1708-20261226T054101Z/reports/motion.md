# Motion review

Start UTC 2026-12-26T05:42:40Z
Deadline UTC 2026-12-26T06:27:40Z (+2700s)
Assignment — transport, sky travel and streets at 4437a1708.

## Review record

- 05:43:50Z — Verified main `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78` via `git rev-parse HEAD` and no tracked changes via `git status --short --branch`. Inventory gives 360 paths and 3,270,269 bytes for motion. Read the reviewer contract, rules and lift contracts (Workspace README §§22,24,25 and brief 82). The registry query required at startup returned old project snippets in the same batch that delivered the independence instruction. I set these aside, opened no prior review, plan or rollout, and use only this checkout and my own checks for evidence. Traced LiftLoop → LiftState → LiftBodies → LiftCars and the client load/glide readers. Early Loaded clearing Ride is intentional, since Glide reads Riding/GlideFrom/GlideTo separately. Still checking dispatch, ticket interactions, transport UI, sky and streets.

### MOTION-01 | Medium | Confirmed | Performance | Lift occupancy scans duplicate spatial queries and resample every player for every car

- Server lift occupancy. `studio/lifts/LiftLoop.luau:194-218,310-315` runs `aboardIn(car)` for each car at `L.Scan` (`studio/build/Kit.luau:11024`, 0.1 s). Stationary cars, including all idle cars, enter `studio/lifts/LiftState.luau:147-160`. `studio/lifts/LiftBodies.luau:165-174,186-198,211-231` first asks for `rootsIn(cab.CFrame, cab.Size)`, then `bodiesIn(cab.CFrame, cab.Size)`. Both call `workspace:GetPartBoundsInBox(cf, size, overlap)` with identical parameters, without a yield. It then calls `Players:GetPlayers()` per car and resolves each character and root, projecting the same position via both `localXY` and `planZ` (lines 126–145).
- Trigger and effect. Even if every player is dining elsewhere and all cars are empty, C stationary cars and P players cost 2C cab queries, C player lists and 2CP calls to the common projection `planOf` per scan for occupancy alone. At the configured cadence, six idle passenger cars and 20 rooted players would request about 120 cab queries and 2,400 projections per second before the separate doorway and rescue checks. These are source counts for that example, not elapsed time or FPS. The first query only needs NPC roots, available in the same part result. `LiftGeometry.aboard` at `studio/lifts/LiftGeometry.luau:456-460` short-circuits touching bodies after both projections have already been evaluated.
- Direction. Classify touching players and NPC roots from one cab query, and reuse a per-scan rider snapshot and frame samples for the fallback test.
- Verification and risk. Compare query, projection and allocation counts for identical empty, occupied and moving banks, then compare the exact boarded sets including accessory contact, jumped roots and rotated landings. Moderate complexity. Keep on-demand remote checks fresh and preserve the distinct NPC root rule and moving car override. Shared scan state must expire between scans.

### MOTION-02 | Low | Confirmed | Reliability | Departed lift riders stay referenced until the same car rides again

- Server rider bookkeeping. `studio/lifts/Lifts.luau:283-284,367-385` owns the server-long runtime. The only removal listener in this subsystem is `Players.PlayerRemoving:Connect(S.requests.forget)`. `studio/lifts/LiftState.luau:101,120` initializes a strong Player-keyed table. `studio/lifts/LiftCars.luau:153-157` records `S.carried[player] = { car = car, floor = floor, offset = ... }` after a move.
- Reproduction by tracing all writes with `rg -n 'carried|PlayerRemoving|forgetRider' studio/lifts`. Disconnect as a rider after landing, before stepping out or being set out. The next scan only runs rescue for `Players:GetPlayers()` (`studio/lifts/LiftLoop.luau:222-229`). Set-out only iterates present players, and forgetting a specific model requires a player lookup (`studio/lifts/LiftCars.luau:190-210,377-387`). The departure listener only forgets limiter state. The remaining removal at `studio/lifts/LiftLoop.luau:68-72` waits for that car's next RideStart. An idle car can retain the departed Player and record for the rest of the server. This is bounded by the riders left by each car's last trip.
- Direction. Clear the carried player key in the existing owner’s PlayerRemoving path.
- Verification and risk. A rider removal after landing must leave no carried key without requiring another ride and preserve a different rider’s rescue. Small local lifecycle change, independent of the normal death and arrival waits.


### MOTION-03 | Medium | Confirmed | Bug | A late doorway crossing delays the promised rider rescue

- Lift dispatch. `docs/prompts/18-qol.md:146-147` items 43 and 44 require moving a stranded rider into the hall after 20 s and allowing an unrelated body to hold the doorway. `studio/lifts/Dispatch.luau:490-503` records the rider deadline in `car.holds[KEEP]`. `studio/lifts/LiftLoop.luau:211-220` → `studio/lifts/LiftGeometry.luau:432-440` → `studio/lifts/Dispatch.luau:884-903` extends `car.deadline = self.t + self.cfg.dwell` for a crossing. At lines 689–698 `math.max(car.deadline, self:_holdEnd(car) or car.deadline)` delays the entire Open transition and lines 636–651 send `EVENT.Strand` only during that transition. `studio/lifts/LiftLoop.luau:87-88` cannot set the rider out until it receives the event.
- Reproduced using Luau's read-only REPL and the actual Dispatch module, reading RideNear, SlideTime, Dwell, StrandTimeout, ReopenLimit and ArrivalLoadMax from `studio/build/Kit.luau:10931-10947,11013-11024`. One car at 151, aboard true, call 150 at 0. Doors open at 5. A second character crosses the doorway once at 24 (`blocked`). Step at 25 returns zero events, kept false, doors Open. Actual Strand is at 29 with DoorsClosing. A later overlapping dwell can extend this further. Until then the original player stays in the car even though dispatch considers the keep over.
- Direction. Expire the rider keep and emit the set-out separately from the door dwell, preserving rider overrides.
- Regression and risk. `luau studio/lifts/tests/run.luau` passed 54/54, but the combined case at `studio/lifts/tests/run.luau:1161-1167` blocks early enough that the added dwell has ended. Check a crossing one second before the keep expires, one Strand event at timeout, uninterrupted doorway hold and a rider override. Moderate change to dispatch timing with shared-NPC and player semantics.

- 05:45:08Z — Traced Dispatch routing, reservation, overrule, arrival, hold and permit paths through LiftArrive, LiftDepart, LiftRules and the existing soak. Verified the late-crossing case above independently. Dropped the possible extra stop after a player's takeover of a reserved car because Dispatch's contract expressly retains the party call. Next checking the rider HUD, spatial transforms, service trays and lifecycle readers, then sky cars, streets and weather.


### MOTION-04 | Medium | Confirmed | Reliability | Missing floor 151 aborts lift startup even when other banks can run

- Lift initialization. `studio/build/Kit.luau:11259-11267,11486-11503` defines closed floors and optional G. `studio/lifts/LiftBanks.luau:155-179` filters closed or missing lobbies. With G and 150 present but 151 absent, `studio/lifts/Lifts.luau:288-304,319-342` sets `S.started = true` and accepts `local moon = #floors >= 2`. `studio/lifts/LiftGeometry.luau:590-607` puts `home = cfg.MAIN` on both passenger specs unconditionally. `studio/lifts/LiftBanks.luau:290-296` passes that home to `studio/lifts/Dispatch.luau:311-313`, which asserts that it exists among the filtered floors.
- Reproduced in the Luau REPL using the checked-in Plan, LiftGeometry.banks with Kit's passenger names, service stops and live list G,150, and Dispatch.new with the resulting homes. West reported floors G,150, home 151 and 3 cars. Result `false ... Dispatch.luau:313: Dispatch: no home floor for car Lift1`. The current Closed list is empty. The trigger is an incomplete build or a main-floor closure, not a claim about the deployed world.
- Expected independent banks to remain available per `studio/lifts/Lifts.luau:19-22`. Actual failure precedes tower/park startup, remote registration and `S.ready` (lines 355–385), and the started flag blocks retry. The existing closure test `studio/lifts/tests/closed.luau:15-23` only selects LOWER.
- Direction. Validate the required home before enabling the house banks and isolate failure from the separate tower and park banks.
- Regression and risk. Exercise each missing single lobby with another bank available, including G and 150 alone. Moderate. The geometry and car records also use MAIN (`studio/lifts/LiftBuild.luau:643-648`, `studio/lifts/LiftParts.luau:96`), so changing only the dispatch home would split the physical and logical start.

### MOTION-05 | Medium | Strong evidence | Reliability | Landing indicators can permanently cache incomplete display contents

- Lift client. `studio/lifts/LiftBuild.luau:551-574,580-599` builds landing models through `studio/build/Kit.luau:6663-6669` without specifying an atomic streaming mode. `studio/lifts/LiftParts.luau:544-567,795-825` constructs a display with a starting floor and a call LED with initially blank numbers and hidden arrows. The client explicitly anticipates partial delivery (`studio/lifts/client/LiftDisplays.luau:83-88`).
- Trigger and trace. If a tagged landing plate and its SurfaceGui are present when the frame runs but a label, arrow or LED row has not arrived, `studio/lifts/client/LiftDisplays.luau:131-172` saves a partial `record`. At lines 291-300 the only retry conditions are `rec == nil or rec.gui.Parent ~= plate`. At lines 305-329 `rows = gui:GetChildren()` similarly freezes even an empty list for the lifetime of that GUI. Only losing the tagged part clears it (lines 274-282). The next hall change can wake the car but still reuses the incomplete record. A late floor label keeps its initial text or the call window misses the assigned number for as long as that plate remains streamed in.
- Expected subsequent state changes to update the complete display. Verified the cache inputs and invalidation branches against the builder and `studio/lifts/client/LiftWorld.luau:106-133,189-207`, which watches tag membership. Actual replication ordering and frequency were not measured. This applies to partial delivery, not an assertion that every ride experiences it.
- Direction. Invalidate on relevant descendant changes or admit only complete display records.
- Regression and risk. Present the same SurfaceGui in stages, add a row or floor label after the first draw, and verify the next assignment and floor. Moderate. Keep watchers scoped to the streamed part and avoid keeping every car awake indefinitely on malformed displays.


- 05:48:19Z — Followed LiftTravel, TravelSlot, TravelLayout, PilotTravel, SkyCarTravel and HudFocus binding and checked briefs 69, 75, 80 and 88. The unavailable high-exit button still receives Activated because HudButton sets Active in every state. Dropped a suspected empty-picker failure after checking SkyCarRide.restView. Direct, read-only `luau studio/lifts/tests/<name>.luau` passed dispatch_stops, glide, lift_holds, liftframe, liftnames, liftread, liftrules, lifts, liftwake, parkgeometry, rumble, service and towers. Fixture bundle runners create a temporary clone and were left out under the no-writes requirement. Main remaining risks are ownership transitions, flight termination, role checks, sky and street simulation.

### MOTION-06 | Medium | Strong evidence | Bug | Gamepad pilots have no normal route to LOCK

- Player-flown car controls. `docs/prompts/69-player-sky-car.md:51-52,105-106,133-134` specifies the pilot's friends-only lock, full controller support and B to exit. `studio/build/Kit.luau:16575-16580` sets `Lock = table.freeze({ "L" })`. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau:113-122,169-177` binds only these codes. The other input path through `studio/services/ReplicatedStorage/DalbitSkyCar/PilotTravel.luau:83-104,139-144` wires the LOCK button to `State.lock` but sets `hit.Selectable = false` for every control.
- Trigger and effect. A pilot using only a controller can fly and exit but cannot select LOCK to restrict a car's free seats or unlock them using normal HUD navigation. `studio/player/client/HudFocus.luau:31-45` rejects nonselectable objects and `studio/services/ReplicatedStorage/DalbitSkyCar/TravelSlot.luau:88-99` only enters focus for a picker, which PilotTravel does not install. Searched both action consumers and Kit mappings. No controller cursor route was found in these systems. No claim about external cursor emulation or a device run.
- Direction. Provide a controller-reachable LOCK path that leaves flight steering and B intact.
- Regression and risk. Exercise LOCK then UNLOCK with just controller actions while piloting. `studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_hud_view.luau:96-100` checks that LOCK has no gamepad keycap, not whether the underlying action is reachable. Small to moderate cost, dependent on the shared selection model or the pilot's binding map.


### MOTION-07 | Medium | Confirmed | Reliability | A malformed Seoul lift record aborts both lift and sky startup before validation

- Lift directory and staff panel integration. `studio/lifts/SeoulBanks.luau:37-42` catches a failed require but calls the reader directly. `studio/lifts/LiftFields.luau:73-89,93-117` accepts floors with a number for z and copies unchecked display and teleport fields. `studio/lifts/LiftTowerRows.luau:762-770` calls `LiftFields.chips(towers, cfg.below)` before `studio/lifts/LiftBanks.luau:544-551` can call LiftTowers.check. `studio/lifts/LiftTowers.luau:498-520` passes labels through to `studio/lifts/LiftFields.luau:143-156`, where `tp.label .. CHIP_JOIN .. tp.en` requires them.
- Read-only REPL reproduction. Call the real LiftTowerRows.seoul with Root.z = 0, Below.LiftFields containing one record with id X, group Below, floors.a = {z=1, teleport={1,2}, en="Dock"} and cfg.below = "Below". Result `LiftFields.luau:156: attempt to concatenate nil with string`. A directory with no id also errors at 148. Expected one refused record with the rest still available as in `studio/lifts/tests/liftfields.luau:181-193`. This concerns incomplete generated data. No malformed record is alleged in the shipped plan.
- Impact. Every bank's startup at `studio/lifts/Lifts.luau:307` stops. The same uncaught read in `studio/sky/SkyTeleports.luau:40-49` and `studio/sky/Sky.server.luau:247,505,526` precedes publishing sky configuration and starting staff support.
- Direction. Validate chip inputs before transforming or labeling each record and retain per-record diagnostics.
- Regression and risk. Exercise one bad label, one missing named id and one malformed teleport alongside a valid chip and valid bank through seoul. Moderate. The pure reader is shared between the panel and the dispatch builders, and tower headings and unnamed chip order must survive.

- 05:50:40Z — Recovered after automatic context compaction around 05:48:51–05:50:10 by reading my report and the audit contract. Reproduced the two invalid-record failures above. Lift ownership spans Lifts' single server runtime and dispatch objects, car state attributes on the server, and client-side movement, prompts and local displays. No unqualified top-level assignments surfaced in a focused lift-source search. A separate service handle owns tray attachments. Sampled legacy lift HUD and fixture inputs without counting them as proof of the current travel overlay. Next tracing the pilot and fleet state machines, then sky and streets.


## Lifts coverage

```
D studio/lifts/Dispatch.luau
D studio/lifts/DispatchStops.luau
D studio/lifts/LiftArrive.luau
D studio/lifts/LiftBanks.luau
D studio/lifts/LiftBodies.luau
S studio/lifts/LiftBuild.luau
D studio/lifts/LiftCars.luau
S studio/lifts/LiftConfig.luau
D studio/lifts/LiftDepart.luau
D studio/lifts/LiftFields.luau
S studio/lifts/LiftFrame.luau
D studio/lifts/LiftGeometry.luau
S studio/lifts/LiftHolds.luau
D studio/lifts/LiftLoop.luau
S studio/lifts/LiftParts.luau
D studio/lifts/LiftRules.luau
S studio/lifts/LiftServer.meta.json
S studio/lifts/LiftServer.server.luau
D studio/lifts/LiftState.luau
D studio/lifts/LiftTowerRows.luau
D studio/lifts/LiftTowers.luau
S studio/lifts/LiftTypes.luau
D studio/lifts/Lifts.luau
S studio/lifts/ParkCab.luau
S studio/lifts/ParkGeometry.luau
S studio/lifts/ParkLift.luau
D studio/lifts/SeoulBanks.luau
S studio/lifts/ServiceBuild.luau
D studio/lifts/ServiceLift.luau
S studio/lifts/client/Glide.luau
D studio/lifts/client/LiftClient.client.luau
S studio/lifts/client/LiftClient.meta.json
D studio/lifts/client/LiftDisplays.luau
D studio/lifts/client/LiftDoors.luau
D studio/lifts/client/LiftGlide.luau
S studio/lifts/client/LiftGui.luau
S studio/lifts/client/LiftHud.luau
S studio/lifts/client/LiftHudLayout.luau
D studio/lifts/client/LiftLoad.luau
S studio/lifts/client/LiftNames.luau
D studio/lifts/client/LiftPrompts.luau
D studio/lifts/client/LiftRead.luau
S studio/lifts/client/LiftRide.luau
D studio/lifts/client/LiftTravel.luau
D studio/lifts/client/LiftWake.luau
D studio/lifts/client/LiftWorld.luau
S studio/lifts/client/Rumble.luau
S studio/lifts/tests/LiftFixture.luau
S studio/lifts/tests/arrival.luau
D studio/lifts/tests/closed.luau
S studio/lifts/tests/dispatch_stops.luau
S studio/lifts/tests/glide.luau
S studio/lifts/tests/hud.luau
S studio/lifts/tests/lift_holds.luau
S studio/lifts/tests/liftfields.luau
S studio/lifts/tests/liftframe.luau
S studio/lifts/tests/liftnames.luau
S studio/lifts/tests/liftread.luau
S studio/lifts/tests/liftrules.luau
S studio/lifts/tests/lifts.luau
S studio/lifts/tests/liftwake.luau
S studio/lifts/tests/parkcab.luau
S studio/lifts/tests/parkgeometry.luau
S studio/lifts/tests/rumble.luau
D studio/lifts/tests/run.luau
S studio/lifts/tests/service.luau
S studio/lifts/tests/towerbanks.luau
S studio/lifts/tests/towers.luau
```

### MOTION-08 | Low | Confirmed | Bug | The owner send-away reply can include a staff-only fleet list

- Sky car panel. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRemote.luau:12-17` defines the staff rows as staff only. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:265-269` checks staff for the standalone list. The separate post-send refresh at lines 242–248 uses only `refusal == nil and r.car ~= nil` to decide whether to send that same Rows reply.
- Evidence. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCheck.luau:89-106` validates the optional car number's shape. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau:345-352` and `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules.luau:157-164` correctly allow an owner's send independently of staff. That success does not imply permission to receive the staff list. For an owner action carrying a car reference, the current code also returns the other cars' plate class, pilot display name, registry id and rider count (SkyCarPilots lines 509–526). The normal VIP UI omits the reference. No authority to dismiss another player's car follows from this finding.
- Direction. Apply the same staff requirement to every Rows reply, including refreshes.
- Verification and risk. A defensive role matrix should verify reply kinds on successful owner and staff sends and on failed sends. Small local change, preserving the owner Section update and the staff panel's immediate refresh. Verified by source control flow only.


### MOTION-09 | Medium | Confirmed | Bug | A seated pilot keeps the fifth passenger out

- Player cars. `docs/prompts/69-player-sky-car.md:24-25,97-99,154-157` specifies pilot plus five, a pilot in either centre seat and a reward for carrying five. `studio/build/Kit.luau:16381-16382` sets six seats in benches of three. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotSeats.luau:132-141` records every occupant, including the pilot. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau:90-95,195-211` passes this complete set to `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau:183-189,207-220` for both seat selection and commitment. It excludes an available centre unless `c ~= i and taken[c] ~= true` for another centre, even when that other centre *is the pilot's*.
- Reproduced in Luau with the actual centres(6,3) and passengerSeat functions. Mark seat 2 occupied, accept every permitted free seat in index order, then repeat with seat 5 occupied. Both runs board four passengers, leaving the opposite centre empty but ineligible. With no pilot the same loop boards five and leaves the pilot a centre. In the pilot-first case the fifth rider gets Full and the CarriedFive condition in `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau:370-375` cannot be met.
- Direction. Reserve one open centre while a pilot still needs it and release that reservation when the pilot is seated.
- Regression and risk. Check pilot-first on both benches, pilot-last with five passengers, departure and retake, and pilot departure between selection and seating. `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau:295-316,475-503` currently tests an anonymous occupied centre and directly supplies a full passenger count. Small to moderate, requiring a distinction between the actual pilot and an ordinary centre-seat occupant.


### MOTION-10 | High | Confirmed | Bug | High-altitude dismissal ejects riders into open air and pilot death can strand them aloft

- Player-car recovery. `docs/prompts/69-player-sky-car.md:85-86,90-96,158-160` requires safe set-down on dismissal or owner departure, and a descent to a safe drop after pilot death. This is ordinary flight altitude. In the offline REPL the actual `studio/context/ContextPlan.luau:5,31` returned street −2000, OWN.top 2000 and mast 240. `studio/build/Kit.luau:23-30,16529,16545,16564` maps z directly to height and allows at least 4,340 studs above street, but HeightProbe looks only 800 down. Even a flight at the restaurant's altitude over an open road has roughly 2,000 studs below it.
- Trace. At that position with riders, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau:100-116` classifies a miss as high, and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:193-202,205-228` uses that same probe distance for descent. A miss returns false. The `if not landed then` branch immediately calls `setOut(car)` and returns done. Lines 148–170 compute points beside the current doors, and `studio/lifts/LiftBodies.luau:252-260,347-355,366-401` frees and places riders there without looking for a floor. The empty car flies away. Updraft is area-limited to specific edges (`studio/Workspace.README.lua:7514-7542`). I did not measure the downstream fall or other rescue systems.
- A reset or death uses the same missed descent, but `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:233-243` leaves the car anchored. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau:234-247,284-288` keeps living passengers seated high up, and `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau:215-223,314-327` suspends the reserve while occupied. No autonomous retry follows. Distinct outcomes of the same missing recovery destination.
- Direction. Require a reachable supported destination across the permitted flight envelope or a known safe fallback before finishing either recovery.
- Regression and risk. Check the high-over-street case, no surface to the city boundary, a narrow roof and a disappearing surface for both recovery types. Verify riders are freed only within ExitDrop of a supported standing point and a reset car can become empty. Moderate to large. This crosses scripted flights, seat ownership, streaming and the reserve timer. The pure low(800,{ExitDrop=6}) returned false. World callbacks were inspected offline.


- 05:53:22Z — Traced PilotServer, PilotBoard, PilotApply, PilotPlace, PilotFlights, PilotSeats, Pilots and PilotCheck across role checks, seat ownership, dismissal and flight recovery. Reproduced the asymmetric seating result and checked the city height directly against ContextPlan. Rejected the theory that a paused replacement advances past obstacles because `SkyCarFleet.luau:331-335` shifts the start on every paused tick. Passenger boarding rechecks the same car and character after a yielding friendship lookup, so that specific race is also guarded. Next examining the lookup lifetime, summon search cost, shared controls and the scheduled fleet.


### MOTION-11 | High | Confirmed | Bug | A successful ground probe still produces a sideways excursion and abrupt half-turn during descent

- Scripted landing path, independent of MOTION-10. For a ground hit within 800 studs, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:193-202` promises a straight descent (lines 20–24). `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau:61-65,90-106,109-121` uses the car's current position and HoverLow climb for the start, the ground directly below with the ordinary Climb at the end, and **the same heading** at both ends. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau:267-285,356-377` scales both horizontal Bézier handles by `cfg.TangentShare * SkyCarVec.len(SkyCarVec.sub(topB, topA))`, including the full vertical separation. At the midpoint the tangent reverses. These poses go straight to PivotTo with riders aboard. The recovery path has no lateral sweep.
- Reproduced using the real SkyCarPilotPlace.spotPad, moveConfig, SkyCarPath.plan and pose, Kit settings from `studio/build/Kit.luau:16350,16391-16406,16785-16793`, start (0,300,0) facing +X with climb 0.5, target (0,0,0) facing +X with climb 30. At 4.49 s look.x was +1. At 4.50 s position was (121.725,165.25,0) and look.x −1. At 4.51 s look.x stayed −1. From 790 studs the excursion reached 342.225 studs. From 10 studs it climbed to 20.25 at midpoint. A car can sweep through surrounding buildings and whip passengers around before returning to the intended landing. No physical collision or camera measurements were made.
- Direction. Give a vertical set-down a monotone path that preserves its horizontal position and heading on both server and client.
- Regression and risk. Check intermediate world pose, successive look-vector dot products, and monotone height for drops below and above Climb. `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau:284-291` checks only for NaN on this path. Moderate. Keep normal pad approaches, summon paths and replicated pose reconstruction consistent.


### MOTION-12 | High | Confirmed | Performance | One blocked summon can rebuild and sample the same approach shape 2,736 times synchronously

- Sky car server. A player summoning from under a broad roof can have level floor space but no clear flight path. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:93-121,213-240` runs the entire search inline. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau:105-116,135-138,144-181,245-264` tests 342 candidates and up to 8 bearings per suitable point for Kit's 12-stud step and 120 reach (`studio/build/Kit.luau:16801-16808`). Each bearing rebuilds a 256-interval arc table and samples every corridor point before the first obstruction check (`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau:120,244-265,304-307`). The constant 400-out, 300-up shape differs only by translation and yaw. Work scales with suitable candidates × bearings × (arc samples + corridor samples). `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau:79-96,139-162` also rebuilds player exclusions per query or sweep.
- Measurement. In the local Luau REPL, timed the real candidates → pick → dropIn → corridor with os.clock, Kit flight values, the 8×4×12 example box from `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau:362`, flat floor, N locations fitting and every bearing blocked. N=10 cost 27.7 ms, N=34 cost 93.7 ms, N=171 cost 484 ms, and N=342 cost 974 and 1,009 ms on two runs. The last case computed 2,736 plans and 216,144 potential sweep segments. These are synthetic CPU timings without any world queries, not measured server or map timings. Actual sweeps short-circuit on a hit and an open first bearing exits immediately.
- Frequency and impact. One search per eligible summon. A failure starts no summon cooldown (`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau:285-294` is reached only after finding a spot). The request limiter's gap is 1 s per player versus the 30 s successful cooldown (`studio/build/Kit.luau:16757,16764-16766`). A difficult search can consume a long server frame for everyone.
- Direction. Reuse the local approach corridor, transform it as needed, share the search's exclusions and bound work per frame.
- Verification and risk. Compare returned spots and bearings, measured plans, casts and main-thread frame time in an open plaza, lobby and blocked hall. Moderate. Retain the safe overhead sweep and search order, and revalidate player and world state if yielding.


### MOTION-13 | Medium | Strong evidence | Reliability | Friends-only boarding reuses stale relationships and can restore a departed player's cache

- Player car LOCK, `docs/prompts/69-player-sky-car.md:51-52`. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau:76-77,164-188` saves both true and false under the passenger Player and owner id. `if known ~= nil then return known` keeps that result across later boarding attempts, lock changes, car replacements and even an owner leaving and rejoining while the passenger stays. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau:149-153,171-190` rechecks character and car eligibility but passes that old answer to `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules.luau:140-150`. A new friend previously refused can remain refused and a former friend previously accepted can remain accepted.
- Lifetime. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:407-415` calls forget for the departing passenger once. If the asynchronous lookup returns successfully after removal, lines 173–179 of the probe recreate its strong Player key, with no later cleanup. Verified these are the only cache writes and invalidation path. The current external friendship service's own update latency was not tested.
- Direction. Bound each answer's lifetime, invalidate both sides of a departed pair and reject late cache writes for departed players.
- Regression and risk. Compare the next locked boarding after changing the relationship in both directions and verify a callback completed after removal cannot retain the passenger. Small to moderate. Preserve the failed-lookup refusal, existing post-yield eligibility checks and reasonable service call frequency.


### MOTION-14 | Medium | Confirmed | Bug | Multiple riders can be placed on the same spot when leaving a car

- Exit placement. In `studio/services/ServerScriptService/DalbitSkyCar/SkyCarRiders.luau:121-125,132-156,232-237`, SKIP picks `exitFrame(pad, bodies())` **before** RequestStreamAroundAsync yields, up to 10 s (`studio/build/Kit.luau:10947,16623`). Each rider has a private snapshot from `studio/services/ServerScriptService/DalbitSkyCar/SkyCarCabin.luau:51-61`. Overlapping requests on an empty arrival deck pick the same first spot and both keep it through the wait. The post-wait tests validate rider and seat but never occupancy at the destination. The normal set-out loop at SkyCarRiders lines 364–378 instead passes a shared taken list.
- The player-car equivalent is deterministic even without a yield. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau:299` has two doors, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:362-368` supplies two attachments and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:148-169` places passenger k at `spots[(k - 1) % #spots + 1]`. With three or more riders, the same position is reused irrespective of free space. This is separate from the height problem and occurs on level ground.
- Reproduced the allocations with the real `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPads.luau:205-214` and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarSpots.luau:136-150`. Two independent empty snapshots return 1 and 1, marking the first spot taken returns 2. The actual SkyCarPilotPlace.exitPoses with opposing doors and the set-out index expression gives 1,2,1,2,1,2. Riders overlap on arrival instead of using available space. Subsequent character collision and crowd frequency were not measured.
- Direction. Allocate distinct supported standing positions per arrival, checking or reserving at commitment through any delayed placement.
- Regression and risk. Exercise simultaneous SKIPs with delayed stream completion and a group dismissal with more riders than doors. Moderate. Keep stale-request cancellation intact, avoid blocking other arrivals on a cancelled request, and account for bodies already on deck.


- 05:56:23Z — Measured the blocked summon path in direct Luau calls. Traced SkyCarMachine → Fleet → Riders, Trips and its LifeSkyCar consumer, then the passenger camera, lock and render updates. Rejected an empty-seat countdown flight because SkyCarFleet.due converts it to Emptied. The LifeSkyCar double finish is guarded by SkyCarTrips.finish's open check, and the post-go exit at the far bay is intentional. The scheduled registry, car attributes, model and per-car scopes are released together at adoption. Following the remaining deferred callbacks, pad lights, Start replication and visibility work before moving to weather and street simulation.


### MOTION-15 | Low | Confirmed | Bug | A player summon can light an unrelated landing pad

- Bay lights. Brief 68 item 34 requests lights on the pad receiving the car. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:106-121` and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau:97-106` give a summon at an arbitrary spot the same From, To and Flying state as a pad approach. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau:230-237` raises padGlow on any scripted descent. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau:791-812` picks the nearest streamed light group provided `(centre - to).Magnitude < (centre - from).Magnitude`, with no pad identity or maximum distance. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau:140-170` applies that level to the entire ring.
- Example in local coordinates. A car summoned 60 studs east of a streamed pad, with the scripted sky point another 400 east and 300 up, passes that comparison even though it lands well off the pad. A second car can then overwrite that group's level independently. A missing destination group due to streaming can also make a different group win. The exact choice follows from the source, with no live light observation.
- Direction. Associate a destination with the actual receiving pad and leave unrelated and non-pad arrivals out of the light controller.
- Regression and risk. Check a scheduled landing, an off-pad summon, two concurrent descents and the intended group's late stream-in. `studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pose.luau:386-388` exercises the fade but not pad assignment. Small to moderate, depending on how pad identity is conveyed.


### MOTION-16 | Low | Confirmed | Quality | The character collision owner cannot tell which group a late part should join

- Collision state across both car types. `docs/prompts/75-walking-out-of-a-sky-car.md:33-39` requires the leaving group to persist until the character clears the cabin. `studio/player/BodyGroups.server.luau:18-31` keeps the join callback for the character's lifetime. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeavers.luau:86-120` alone knows the active window. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau:54-75` sets the current descendants to Leaving but hardcodes `GROUPS.Characters` for all DescendantAdded callbacks. It has no current group to consult.
- Concrete inconsistency. A body part or late appearance added during the two-second window or extended overlap gets Characters alongside the rest of the same avatar in Leaving. A collidable new part can still catch the cabin because only Leaving is exempt from Interior (`studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau:52-60`). The mixed group assignment follows directly from the two callbacks. Its frequency and actual physical impact were not measured.
- Direction. Give the one group owner the character's active target group for both bulk changes and new descendants.
- Regression and risk. Add a collidable part before the leave window, during it and after the clear check, then repeat with an immediate reseat. Small. Preserve disconnect and removal cleanup for both NPC and player users.


- Correction to MOTION-16. The brief path is `docs/prompts/75-sky-car-exit.md:33-39`. The longer filename above is incorrect.


### MOTION-17 | Medium | Confirmed | Bug | Pausing a replacement flight drops its active steering offset in one frame

- Replacement docking, `docs/prompts/69-player-sky-car.md:62-63,192-193`. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:345-350` pauses the replacement if a player car enters the remaining corridor. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau:325-347,370-378` freezes elapsed flight time by moving car.start forward each Heartbeat. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarSteering.luau:96-109` treats `rec.start ~= car.start` as a *new flight*, discards both previous eases and clears Steer and SteerAt. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSteer.luau:45-70,145-153` consequently returns zero at the reset, even if it chooses the same target. The vertical displacement vanishes as the car is supposed to hold still.
- Reproduced the pure calculation using SkyCarPilotPlace.approach for home at the origin facing +X, Kit's `studio/build/Kit.luau:16598-16609` steering data and the pilot glue fixture's 8×4×12 car. Place a stationary piloted car 30 studs sideways from the t=11.5 s route pose. It clears the corridor with margin 4 but lies within PassReach 40. Looking forward in the actual 13 samples every 0.5 s from second 3 gave target +40 by second 6, applied +40 from 9.5 to 11.5. A car at lateral distance 15 there blocks the remaining corridor. Moving Start by 0.016 as in paused tick and initializing the new record gave applied offset 0. This can snap a replacement 40 studs vertically when it encounters an obstruction. No physical jolt was measured.
- Direction. Keep steering state tied to flight identity, freezing and resuming the effective steering clock with the flight.
- Regression and risk. Check continuity of the complete server and client poses at pause, over a long hold, and on resume with active avoidance. Moderate. Clearing stale steering at an actual new departure is still necessary.


- Related cost in MOTION-17. Every replicated pause-time Start change also calls `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau:407-436,475-480` to recreate the same path. A local batch of 600 calls to SkyCarPath.plan for that approach took 46.1 ms total and rebuilt 154,200 curve samples. This scales with replicated changes per paused replacement per client. The replication cadence is unmeasured. Compare plan counts and allocations across a ten-second hold before and after separating clock updates from plan identity.

### MOTION-18 | Medium | Confirmed | Performance | The fleet scans players for every car every frame to answer a booking-time question

- Scheduled cars. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau:131-141,284-292,325-329,486` walks the player list on **every Heartbeat for every car**, including flying, returning, held and landed cars. It reads Character, PrimaryPart and the distance to the car. This proximity flag's gameplay use is `studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau:124-141,148-158`, where NPC claims defer to players near a free home car. The old Near attribute still replicates changes into `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau:483-484,555`, but `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau:140-147,281-283,352-385` determines hover from state alone. I found no production read of look.near.
- Cost and impact. With four scheduled cars and 30 players outside their reach, 60 heartbeats per second means 7,200 root-distance checks per second even when nobody is booking. This is an example count at that cadence, not an elapsed-time measurement. A cached false also allows an NPC booking before the first scan or just after a nearby player arrives.
- Direction. Check current proximity only for eligible home cars while claiming or querying one, and retire the unused pose path after confirming consumers.
- Regression and risk. Count checks and replicated Near writes with empty bays, active flights and repeated NPC booking attempts. Check an immediately arriving player keeps priority. Small to moderate. Avoid introducing repeated scans across ready and book and keep the explicit trip hold.


### MOTION-19 | Medium | Confirmed | Performance | Settled sky cars keep the full visual update loop alive on every client

- Car client. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:349-355` makes every car Persistent. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau:451-465` runs motion and sound for all of them before every camera update. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau:335-384,630-654,699-710,722-787,815-842` rebuilds a rest CFrame and traverses all the belts, doors, legs, nozzles, glows, lamps and plates, even for a settled, empty, docked car far outside view. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau:352-385` recalculates every easing target, and `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSound.luau:109-121` polls loop properties. There are meaningful write guards for unchanged joints, fades and sound. They leave the traversal and property reads in place.
- Frequency. With the usual six seats, two fades each, four pod glows and two cruise glows, four intact idle cars at 60 fps mean 240 motion calls and 4,320 transparency comparisons per client per second before lamp fades. More persistent cars add linearly. This is a call count, not measured lag.
- Direction. Sleep settled local visuals until relevant attributes, seat occupancy, owner availability or a timed transition require another step.
- Regression and risk. Measure visits to applyParts and frame time on stationary distant cars, then compare first motion, interrupted fade, restored owner name, pad fade and rider camera. Moderate. Keep moving or piloted cars and all outstanding transitions active, and account for authoritative pose corrections.

- 05:59:00Z — Direct Luau runs passed skycar_mass, skycar_spots, skycar_hud_model, skycar_pilot_state, skycar_pilot_remote, skycar_vec, skycar_dests, skycar_rig, skycar_camera_math, skycar_rider_lock, skycar_remote_names, travel_layout and vip_request. Validated the replacement hold's changed Start against steering and client replan. The earlier elapsed-time observation remains correct for the nominal route, but not its vertical adjustment. Tagged seats have one collision group owner and roster cleanup. Still to inspect the flight sensor and control edge cases, then the sky and street systems.


### MOTION-20 | Medium | Confirmed | Reliability | The sky car client retains one cleanup scope per car and cannot release nested scopes

- Client lifecycle. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.client.luau:160-181,211-213` runs `local carScope = scope:add(Scope.new())` on every new model. Car destruction cleans that inner object but leaves it in the client-long parent's items forever. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSeatWatch.luau:29-32,60-70,98-100` also adds a nested scope for the current Humanoid's SeatPart listener, used at `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau:133-139`. The helper `studio/services/ReplicatedStorage/DalbitShared/Scope.luau:23-30,36-69` accepts functions or objects with Disconnect or Destroy. A Scope exposes only clean. Parent cleanup warns and skips the current child. The same unsupported shape occurs in `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarChatBox.luau:65-84`, for which I found no active caller.
- Reproduction. In the local Luau REPL, adding 100 real scopes and cleaning each child left parent:size() = 100. Adding one child with a cleanup function then cleaning the parent left child:size() = 1 and the function uncalled. In standalone Luau the warning itself reports a missing warn global at line 61. In Roblox the source warns instead of dispatching the cleanup. The retained entries grow with total summons and replacements, including those of other players, even if each cleans promptly on removal.
- Direction. Keep live child scopes in a removable owner collection and register actual cleanup functions for a parent's remaining children.
- Regression and risk. Check many summon/despawn cycles maintain a bounded owner size, then dispose with a live character and car and verify no listener remains. Small to moderate. Avoid changing the shared cleanup convention or cleaning an active car twice.


### MOTION-21 | Low | Confirmed | Quality | Three different rules for refreshing the readout can leave visible values stale

- Pilot HUD. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotState.luau:161-188` updates the record but fires onChanged only on changes to **floored studs** or flags. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau:45-85,225-235` copies that record on notification and compares **rounded metres**. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudView.luau:109-133` formats those metres and separately hides clearance above the configured range. `studio/services/ReplicatedStorage/DalbitSkyCar/PilotTravel.luau:196-198` displays that snapshot.
- Reproduced with the actual state and view modules, `studio/build/Plan.luau:15`, `studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau:21`, and `studio/build/Kit.luau:15992-15996,16670-16673`. Publish stationary readings with altitude, clearance and height 300 then 300.15, same flags. The desired values change from 95 M and 95 M BELOW to 96 M and an empty clearance. The change listener ran only once across both calls. Unless another event happens, the first reading stays visible.
- Another independent cache inside the same HUD at lines 158–189 uses the last sampled passenger words even after a pilot reading has replaced the shared display. Re-entering passenger mode with the previous passenger key skips the refresh. The competing invalidation rules are the maintenance risk. `studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_state.luau:81-93` asserts whole-stud behavior alone.
- Direction. Use one display equivalence rule at the last published reading, invalidated on mode transitions.
- Regression and risk. Check a substud metre threshold, both directions through 300, and passenger → pilot → passenger returning to the same location. Small. Retain low/stopped transitions and avoid rebuilding the whole HUD on every physics tick.


### MOTION-22 | Medium | Confirmed | Reliability | The template check can pass a car whose cabin cannot be cleared before lift-off

- Scheduled departure. `docs/prompts/68-sky-car.md:362-365` requires all standing occupants to be set out before movement. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarWorld.luau:125-135` decides whether to run based on SkyCarBuild.missing. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:100-133,226-236` checks named rig models, seats and attachments but omits the two parts used for cabin bounds, and hull assembly only warns if a part is missing. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau:303-309` names them FloorPlate and DomeGlass.
- Reproduction by tracing a template with just DomeGlass absent or renamed. Startup still accepts it. Both calls through `studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau:234-236,337-346` reach `studio/services/ServerScriptService/DalbitSkyCar/SkyCarCabin.luau:86-104`, which warns and returns immediately when either bound is missing. The fleet then moves by PivotTo even with a standing body. The normal recipes do include both parts (`studio/build/SkyCarRecipes.luau:441,3589`). This is the failure mode for an incomplete template.
- Direction. Validate required cabin bounds before the car can depart and distinguish a failed clearance check from an empty cabin.
- Regression and risk. Test the actual runtime required-parts contract with each missing bound and an invalid class. `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_model.luau:76-88` tests SkyCarModel.missing on the stand-in, a separate definition. Small to moderate. Keep optional decorative trim distinct from movement requirements.


## Sky car server coverage

```
S studio/services/ServerScriptService/DalbitSkyCar/SkyCar.meta.json
D studio/services/ServerScriptService/DalbitSkyCar/SkyCar.server.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodies.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarCabin.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarCar.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarCity.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeave.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarLeavers.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarLimits.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarMass.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotBoard.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCars.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCheck.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotEffects.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotFlights.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotRemotes.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotSeats.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarRemotes.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarRiders.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarSpots.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarSteering.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau
D studio/services/ServerScriptService/DalbitSkyCar/SkyCarWorld.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_bodies.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_city.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_mass.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_model.luau
D studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_pilot_glue.luau
S studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_spots.luau
```

- 06:02:53Z — Reproduced Scope cleanup retaining the child and skipping its callback in direct Luau, and the missed 95→96 M altitude display boundary from 300 to 300.15 studs. Traced the incomplete template through the clearance checks. Rejected a camera restoration concern after tracing the photo-mode transition back through the camera contract. Automatic context compaction interrupted inspection from approximately 06:01:44 to 06:02:48 UTC. Finishing the shared sky car modules and beginning staff and weather controls next.

### MOTION-23 | Low | Strong evidence | Bug | Releasing one of two held keys can cut thrust on the remaining key

Pilot input. `studio/build/Kit.luau:16575-16585` gives Forward both W and Up and Boost both Shift keys. `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau:137-153,213-227` binds all aliases together. The callback takes no InputObject and every End sets `input.held[name] = false`. Press W, press Up, release Up while still holding W. For that action sequence the movement read becomes zero until another Begin, although one forward control remains held. Shift and mixed trigger/keyboard holds share the defect. Source trace only, verify simultaneous events in Studio. Track physical inputs per action, retaining cancellation, unbind and text-focus behavior. Small local change plus a transition test for both orders of release and cancellation.

### MOTION-24 | Medium | Confirmed | Bug | Summoning beside another parked sky car can place both cars in the same space

Server placement under `studio/services/ServerScriptService/DalbitSkyCar/`. Brief 69 items 9–11 require an open spot beside the player while leaving reserved cars available. `SkyCarPilotServer.luau:93-121,274-278` uses the same folder for the cars and the probe. `SkyCarPilotProbe.luau:79-95,139-161` builds `{ folder }` into the exclusion list for both open and sweep. `SkyCarPilotPlace.luau:161-179` takes the first fitting, clear candidate. `SkyCarPilotApply.luau:96-121` starts the drop with no reservation or recheck, and `SkyCarBuild.luau:367` parents the new car into the excluded folder. On clear ground, let a VIP summon and step back, then let a second VIP stand on the same mark facing the same direction and summon before the first car leaves. The first parked car cannot make either query reject the identical footprint. Car-to-car collision remains enabled in `SkyCarBodyGroups.luau:53-58`. Overlap follows from the filter and deterministic candidate order. Physics effects upon boarding were not run. Reserve inbound destinations as well as checking parked footprints, keeping people and supporting surfaces out of the obstacle test. Moderate scope across probe and registry, with reservation cleanup on abort and removal. Verify both staggered and simultaneous summons and an immediately vacated spot.

## Shared sky car controls, presentation and tests coverage

```
D studio/services/ReplicatedStorage/DalbitSkyCar/PilotTravel.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarCamera.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarCameraMath.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarChatBox.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarClient.meta.json
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarDests.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlightNames.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlown.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHud.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHud.meta.json
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudLayout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudModel.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudPanel.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudState.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarHudView.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarInputKind.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMachine.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMarker.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMarker.meta.json
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMotion.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarNames.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPadLights.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPads.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPassenger.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPath.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilot.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotAxes.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHud.meta.json
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudLayout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudPanel.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotHudView.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotInput.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotLink.meta.json
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotNames.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRemote.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotState.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilots.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPose.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarProbe.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarReadoutPill.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRide.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRiderLock.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRig.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSeatWatch.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSound.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarStaffFlow.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarSteer.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarTravel.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarTypes.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVec.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVip.client.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVip.meta.json
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVipFlow.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVipTab.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/TravelLayout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/TravelParts.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/TravelSlot.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/VipRequest.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/VipTravel.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_camera_math.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_dests.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_flight.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_flown.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_layout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_model.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_hud_view.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_machine.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_names.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pads.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_passenger.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_path.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_axes.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_hud_layout.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_hud_view.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_remote.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_rules.luau
D studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilot_state.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pilots.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_pose.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_probe.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_remote_names.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_ride.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_rider_lock.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_rig.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_staff_flow.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_steer.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_trip.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_vec.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_vip_flow.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_layout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_matrix.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/vip_request.luau
```

### MOTION-25 | Medium | Strong evidence | Reliability | An older banner can replace a newer announcement after filtering finishes late

STAFF → BANNER. `studio/sky/client/PanelBanner.luau:49-53,101-104` sends a sequence and uses LatestReply for the edit box. `studio/sky/Sky.server.luau:611-614,847-855,963-981` orders dispatches only. `studio/sky/SkyBanner.luau:17-33` awaits two filter operations, then unconditionally calls `publishBanner(shown)` and echoes the sequence. Send A, then B after 0.6 seconds (above `studio/build/Kit.luau:2445`'s 0.5 s gap). If B finishes first, everybody sees B, then stale A with a new timestamp. No delayed response can clear the wrong draft, but the public display remains unordered. Simulate reversed completion and filter failure, keeping the broadcast filter mandatory and the existing chat route without client IDs. Small to moderate change to order accepted broadcasts on the server or discard superseded results, including correct replies and departed senders. Asynchronous trace, no live latency measurement.

### MOTION-26 | Low | Confirmed | Bug | Invalid staff chat words still switch event mode and start drone shows

`studio/sky/SkyCommands.luau:41-47` forwards the parsed text to each chat reader. `studio/sky/StaffRules.luau:127-129` returns nil both for absent and unmatched words. `studio/sky/Sky.server.luau:863-870,902-906` treats either case as the bare alias. A staff typo such as `/event onn` can turn off an active staff event, restoring all saved settings, and `/drones of` requests On. Only bare commands have the default semantics documented at lines 110–111,137–138 and `docs/DECISIONS.md:1548`. The permission and automatic-night lock still apply. Small parser correction to distinguish whitespace-only input from an unrecognized argument. Cover bare, case-insensitive valid, misspelled and whitespace cases for both commands.

### MOTION-27 | Medium | Confirmed | Reliability | Group membership retries only exclude completed failures

`studio/sky/SkyStaff.luau:5-12,117-162` promises one answer per player with failures retried only after Staff.retry. `isStaff` checks member and failedAt before `player:IsInGroupAsync`, setting neither until after it yields. The joining check and any accepted command during that yield each start another lookup. `studio/sky/Sky.server.luau:942-960` limits requests by attribute before mark, not by lookup in progress. `studio/build/Kit.luau:2450,11423,11743` sets a 30 s retry, while requests on the same control are admitted 0.1 s apart. A one-second stall admits the initial join call plus up to ten more Luau calls per active control, independent of any platform deduplication. A second effect is that `isStaff` returns a successful answer after departure at 140–142, allowing request to recreate `turns[player]` at Sky.server lines 919–924 after cleanup at 535–544. `applyRequest` still guards presence. Hold the membership response across a command and removal, then resolve it, and assert one lookup, fail-closed behavior and no retained state. Small shared lookup and post-yield liveness check, taking care that valid initial requests aren't silently dropped. Existing `studio/sky/tests/staff.luau:831-838` covers only completed failures.

- 06:05:30Z — Completed the 97 assigned replicated car files and sampled the car actions in PanelSkyCars. The 26 standalone `studio/sky/tests/` scripts all passed by their own final output. Carriers, staff, stafflayout and teleport use bundled fixtures and were inspected only. Traced SkyStaff, SkyCommands, StaffRules, SkyBanner, SkyVisit and SkyDj through Sky.server's admission and control tables and checked decisions 5d-19, 5q-b3 and 5q-en and briefs 18, 49 and 54. Rejected a permission bypass because execution rechecks presence, membership and the lock. The later answer in brief 18 item 15 explicitly supersedes item 12's staff override. PhotoHold follows new children and re-disables a re-enabled staff panel. Remaining sky work covers venue controls, time, weather and rendering, then streets.

- 06:05:42Z — The preceding status timestamp was drafted before the write. The actual append was 06:05:42 UTC. For MOTION-26 the exact drone command documentation is Sky.server lines 135–137.

### MOTION-28 | Medium | Confirmed | Quality | The STAFF screen tests still verify a retired frame and rail

`studio/sky/client/SkyPanel.client.luau:18,80,151-157` now constructs `StaffWindow`, whose `StaffWindow.luau:48-89,112-142` uses WorkSurface and a live horizontal scroller. Runtime reference search found no caller of `studio/sky/client/PanelFrame.luau:204-337` or `studio/sky/client/PanelRail.luau:81-142`. Both still ship via `default.project.json:107-108`, 479 lines combined. `studio/sky/client/PanelUi.luau:19-21` still names PanelFrame as the owner of phone mode. `studio/sky/tests/stafflayout.luau:93-109,131-245,272-335` exercises frame, rail, fade, reveal and phone geometry for that shell. Changing the active pane width or slot placement cannot affect those assertions, so a clipping regression can pass all of them. Preserve the still-live StaffLayout.flow tests (`studio/sky/client/PanelControls.luau:190,204`), retire obsolete ownership references, and exercise the live page, slot, phone width and return scroll path on the supported screens. Moderate scope, coordinate mapped file removal and shared HUD tests. No claim of measured clipping.

### MOTION-29 | Low | Confirmed | Bug | LASERS status always reads AUTO during a forced level

STAFF. `docs/prompts/54-staff-dashboard.md:28` requires the chosen venue's active FAN, GROUP or VENUE level, with AUTO after expiry. `studio/sky/client/PanelLasers.luau:44-61` sends the correct venue and watches LaserAt, then always calls `PanelLayout.laserState(nil, laser.Label, auto)`. `studio/sky/client/PanelLayout.luau:251-254` returns auto for nil. `studio/club/ClubLights.luau:165-175` stamps the level and time. Trigger a force, return to the category list during its bars and read the summary. Acknowledged gap in `studio/Workspace.README.lua:4118-4119`, not a failed dispatch. `studio/sky/tests/panellayout.luau:208-210` covers the formatter independently. Pass active per-venue force state through to the summary and test start, venue change and expiry. Moderate dependency on `studio/club/client/Show/Laser/LaserForce.luau:8-13,29-30` because a raw last press outlives the force.

### MOTION-30 | Low | Confirmed | Bug | AUTO pending uses the visible rig even when STAFF is controlling another venue

`studio/sky/client/PanelLights.luau:140-159` uses `player:GetAttribute(RUNNING)` for LightsRow.pends, but waits and sends on venues.chosen(). `studio/sky/client/LightsRow.luau:34-35,46-48` returns false for AUTO pressed while the local rig is idle. Remain in an idle venue, select the other venue while a cue runs there, and press AUTO. `studio/club/ClubLights.luau:147-151` clears the remote cue's At, but the chip never starts pending. Conversely, with a local cue and a remote venue already on AUTO, it pulses to timeout waiting for nil to change to nil. Brief 49 items 1 and 7 and brief 54 item 2 require the pending decision on the state being changed. The visible-rig lighting policy itself is documented at PanelLights lines 8–13. Base AUTO's pending decision on the chosen configuration via `studio/sky/client/PanelVenues.luau:135-139`. Small change with a two-venue test of both crossed states.

### MOTION-31 | Low | Confirmed | Bug | Pressing a selected TIME, RAIN or venue crowd setting starts a five-second wait

`docs/prompts/49-staff-pending.md` item 7 excludes a setting already in force. `studio/sky/client/PanelTime.luau:31-34`, `PanelRain.luau:26-29` and `PanelVenueCrowd.luau:67-70` all unconditionally start a pulse on the setting. `studio/sky/client/PanelControls.luau:140-146,220-223` paints it Lit and `studio/player/client/HudChips.luau:514-516` still calls its handler. Press Auto while rain is already Auto. The watched value stays Auto and `studio/sky/client/PendingRules.luau:36-52` requires a change to end the pulse, so only the timer at `PanelPending.luau:47-51` and `studio/build/Kit.luau:2468` clears it. This also sends unnecessary remote requests. Small common correction to suppress the wait on unchanged settings while allowing requests that cancel an earlier choice still in transit. Test lit and unlit presses and a quick change back. The music list has its own guard at PanelControls lines 323,343–347.

### MOTION-32 | Low | Confirmed | Reliability | Weather teardown leaves a cloud layer no controller will update

`studio/sky/client/Weather.client.luau:102-110,128-132,139-144` creates its own Clouds only when Terrain has none, sets Cover on that handle and destroys only its camera folder at shutdown. Destroy the running script during rain and start a fresh instance. Its predecessor's Terrain child survives at the last Cover, so the new script's existence guard skips ownership and a dry cue leaves it overcast indefinitely. The same teardown when dry prevents future rain cover. This is a controller restart path, not a normal respawn claim. Destroy only the owned handle in teardown. Small change. Check both weather states and preserve any pre-existing artist-authored Clouds.

- 06:08:25Z — Traced the active StaffWindow slots, PanelControls, pending bookkeeping and cross-venue requests into ClubLights. Rejected a current-track repeat because PanelControls forbids repress unless explicitly opted in. Read the user weather and street decisions in the b5 design and followed SkyStorm, SkyCycle, Weather, Lightning, CityLights and CityRoots. The towers are Persistent under Workspace README lines 5333–5340 and 7666, so a routine tower stream-out leak is not established. Following rain masks and whether the clock and weather redo work unrelated to their changes.

### MOTION-33 | Medium | Confirmed | Performance | Cached rain geometry still rewrites every carrier on camera movement

Client weather. `studio/sky/client/RainPlan.luau:295-300,364-378,399-407` reuses the exact output array in the same 24-stud far cell at the same height, below the cap. `StreetRain.client.luau:119-136,142-176` still converts every box after an 8-stud move. `RainPool.luau:105-126` always queues every carrier in show. `StreetRain.client.luau:87-112` rewrites CFrame, Size, Lifetime and Rate regardless of changes. Direct Luau calls with WeatherConfig.Street, constant ground 0, level camera at Y=5, axis-aligned wind and 10° lean gave 80 open-ground boxes at X=0,8,16. At 8 and 16 the same array was returned, 0 slots made and 80 shown again. That is 320 unnecessary property assignments per hit at steady intensity, plus conversion and show records. Up to 10 checks/s (`studio/build/Kit.luau:2306`) and 320 boxes plus 64 separate glass faces (`WeatherConfig.luau:99,115-116`). Existing rainplan test reported 4.9 ms cold and 2.4 ms warm for the capped busy scene in this run, but its lines 664–681 omit the geometry cache and emitter application. Those figures are planner-only CLI measurements. Skip unchanged per-slot writes using box identity or an equivalent diff. Preserve reselection past the cap, moving wet glass and rate-only fades. Moderate complexity. Compare engine writes, allocations and update time over repeated level walks, jumps, storms and cell boundaries.

### MOTION-34 | Medium | Strong evidence | Reliability | Overlapping city screen arrivals can start independent recurring redraws

`studio/sky/client/CityScreens.client.luau:88-104,114-125,137-145,195-218,235-241` clears `ticking` before draw. On a new line draw calls HudText.width, which explicitly yields in `studio/player/client/HudText.luau:405-420`. Add one tagged panel while another screen's first text measure is unresolved. The second add sees nil, enters tick again and both continuations schedule a new tick. Each survives at `studio/sky/client/ScreenConfig.luau:38`'s one-second interval, with only the last handle tracked. The same race can paint an older line over a new one. This requires overlapping tag arrival and a yielding measurement, not just simultaneous existing parts enumerated serially. Small change to retain one loop owner while measuring and coalesce incoming redraws. Test a held width result, two arrivals and final removal, tracking timer count and displayed generation.

### MOTION-35 | Low | Confirmed | Performance | A lightning flash or banner change reloads every static sky configuration

`studio/sky/client/SkyCycle.client.luau:123-175,483-487` subscribes to all attributes, marks one dirty flag and rebuilds all of v, validates every property and recomputes the timeline on the next heartbeat. `studio/sky/client/SkyRead.luau:7-14` calls GetAttributes and GetChildren on every Configuration. Changes on one frame coalesce. A single dynamic update still walks at least the 11 tower records and nine cloud carrier records, excluding keys, segments, staff titles and other branches (`studio/context/ContextPlan.luau:548-644,718-720`, `studio/sky/SkyValues.luau:168-172`, `studio/sky/SkyCarriers.luau:58-67`). This runs on all clients for each flash, roughly one per 11 seconds in a storm per `studio/sky/client/WeatherConfig.luau:33`, as well as on unrelated banner and drone changes. Counts only. Separate the dynamic root fields used for weather and cues from the static configuration and preserve explicit rebuilds on genuine config edits. Small to moderate, with live edit invalidation risk. Profile GetChildren calls, garbage and frame time per flash, banner and actual key change before and after.

### MOTION-36 | Medium | Confirmed | Bug | The south drone swarm flies through the SE tower while its clearance test passes

Brief 34 show. `studio/sky/SkyDrones.luau:42-52` publishes Kit.Building's transformed origin and basis. `studio/sky/client/Drones.client.luau:57-63,140-151` composes those vectors with `DroneConfig.luau:120-123` and live drift. `studio/sky/tests/drones.luau:646-648,661-705` instead compares untransformed swarm coordinates to the site's towers and routes. All 30 tests passed.

Direct Luau reproduction with the current frame (`studio/build/Kit.luau:43-50`, `studio/build/BuildingFrame.luau:91-94`), DroneShow.at at t=96, DroneFlight.travel and drift for k=457, then plateToWorld of the South point yields world (463.929, 682.299, 423.702), full brightness. The center is 63.822 studs horizontally from SE's axis (420,470 in world X,Z), inside its glass even for any yaw. `studio/context/ContextPlan.luau:14,114-135,589-595` and `ContextDesignsNature.luau:69-108,124-126` give half-width at least 120 × 0.6 − 3 = 69 for this uninterrupted shaft above the knot and below 880. `ContextStack.luau:244-262` and `ContextMembers.luau:54-72` fill it with box masses. This breaks the claimed 40-stud clearance (`studio/Workspace.README.lua:2311-2317`). The lit formation can be clipped. No physical collision claim, drones are noncolliding. Moderate change to reconcile swarm placement with site-space towers and routes and regenerate the clearance check in that same frame. Test all shapes, drift and transitions with the current building transform and include the Seoul towers.

- 06:11:37Z — Validated SkyCycle reloads and the city screen text-measurement yield. Timed the existing busy-street rain planner and reproduced 80 unchanged carrier updates on a cache hit. The passing drone clearance suite exposed a frame mismatch when checked against BuildingFrame and the actual ContextStack glass. Confirmed one fully lit drone inside the SE shaft. Next reviewing drone startup, future-time behavior, sky coverage accounting and the ground district.

### MOTION-37 | Low | Confirmed | Bug | The public banner disappears before the STAFF summary's deadline

`studio/build/Kit.luau:2559-2563` gives eight seconds at full opacity plus a one-second fade each way. `studio/sky/client/PanelLayout.luau:243-249` and `studio/sky/tests/panellayout.luau:147-151` agree with `studio/Workspace.README.lua:4121-4131`. `studio/sky/client/Banner.client.luau:94-124` instead uses `at + B.Hold` to start fading, making a timely arrival fully opaque for seven seconds and inactive after nine. A new arrival at second 8.5 sees nothing. Direct Luau at send time 100 and now 109.5 returned 0.5 seconds left for the rail and −1.5 for show. Share one absolute fade/hold/fade schedule, including late arrivals and reduce motion. Small dependency on top-band reservations and staff category timing. Test both readers just before and after each boundary, also while photo mode covers the banner.

### MOTION-38 | Medium | Confirmed | Performance | Every joining client constructs the entire inactive drone show

`studio/sky/client/Drones.client.luau:45-51,66-107,155-161,165-193` builds all shapes, parts, billboards, and image labels before checking live state. `DroneConfig.luau:63,120-123` sets 600 drones × two swarms × three Instances = 3,600 retained Instances plus the folder on every client, even one leaving before any automatic or staff show. The heartbeat correctly stops and the folder is detached, but all arrays retain the pool. Four direct CLI runs of DroneShow.shapes, DroneFlight.drones and gusts took 1.55–1.72 ms for the pure part only. The costs of Instances, images and rendering are unmeasured. Consider staged preparation near a scheduled show with bounded work and clock-based catch-up for unscheduled starts, keeping pool reuse during active performances. Moderate change. Compare initial join time, peak frame duration, memory retained without a show, and first visible frame on a live join or immediate staff press. Avoid shifting all construction into a visible first-frame stall.

## Sky, weather, event controls, staff and displays coverage

```
S studio/sky/Sky.meta.json
D studio/sky/Sky.server.luau
D studio/sky/SkyBanner.luau
S studio/sky/SkyCarriers.luau
D studio/sky/SkyCommands.luau
D studio/sky/SkyDj.luau
D studio/sky/SkyDrones.luau
D studio/sky/SkyMoments.luau
D studio/sky/SkyShowLights.luau
D studio/sky/SkyStaff.luau
D studio/sky/SkyStorm.luau
D studio/sky/SkyTeleports.luau
S studio/sky/SkyValues.luau
D studio/sky/SkyVenueCrowd.luau
D studio/sky/SkyVisit.luau
D studio/sky/StaffRules.luau
D studio/sky/client/Banner.client.luau
S studio/sky/client/Banner.meta.json
S studio/sky/client/BannerNames.luau
S studio/sky/client/BowlRoof.luau
S studio/sky/client/BowlZone.luau
D studio/sky/client/CityLights.client.luau
S studio/sky/client/CityLights.meta.json
D studio/sky/client/CityRoots.luau
D studio/sky/client/CityScreens.client.luau
S studio/sky/client/CityScreens.meta.json
S studio/sky/client/CrowdRow.luau
S studio/sky/client/DawnMist.luau
D studio/sky/client/DayNight.client.luau
S studio/sky/client/DayNight.meta.json
D studio/sky/client/DroneConfig.luau
D studio/sky/client/DroneFlight.luau
D studio/sky/client/DroneShow.luau
D studio/sky/client/Drones.client.luau
S studio/sky/client/Drones.meta.json
S studio/sky/client/DryZoneLive.luau
S studio/sky/client/HallDj.luau
S studio/sky/client/IndoorHaze.luau
S studio/sky/client/Interior.luau
D studio/sky/client/Lightning.client.luau
S studio/sky/client/Lightning.meta.json
D studio/sky/client/LightsRow.luau
D studio/sky/client/NightCount.luau
S studio/sky/client/Outdoors.luau
D studio/sky/client/PanelBanner.luau
D studio/sky/client/PanelControls.luau
D studio/sky/client/PanelCrowd.luau
S studio/sky/client/PanelCrowds.luau
D studio/sky/client/PanelDrones.luau
S studio/sky/client/PanelFrame.luau
D studio/sky/client/PanelLasers.luau
S studio/sky/client/PanelLayout.luau
D studio/sky/client/PanelLights.luau
D studio/sky/client/PanelMusic.luau
D studio/sky/client/PanelPending.luau
S studio/sky/client/PanelRail.luau
D studio/sky/client/PanelRain.luau
D studio/sky/client/PanelSkyCars.luau
D studio/sky/client/PanelTeleport.luau
D studio/sky/client/PanelTime.luau
S studio/sky/client/PanelUi.luau
D studio/sky/client/PanelVenueCrowd.luau
D studio/sky/client/PanelVenues.luau
S studio/sky/client/PanelVersion.luau
S studio/sky/client/PanelVisit.luau
D studio/sky/client/PendingRules.luau
D studio/sky/client/RainFade.luau
S studio/sky/client/RainLevel.luau
S studio/sky/client/RainParts.luau
D studio/sky/client/RainPlan.luau
D studio/sky/client/RainPool.luau
S studio/sky/client/ScreenConfig.luau
S studio/sky/client/ScreenContent.luau
S studio/sky/client/SkyCarRowLayout.luau
D studio/sky/client/SkyClock.luau
D studio/sky/client/SkyCycle.client.luau
S studio/sky/client/SkyCycle.meta.json
S studio/sky/client/SkyEvent.luau
S studio/sky/client/SkyLit.luau
S studio/sky/client/SkyMaskGrid.luau
D studio/sky/client/SkyMaskLive.luau
S studio/sky/client/SkyNames.luau
D studio/sky/client/SkyPanel.client.luau
S studio/sky/client/SkyPanel.meta.json
S studio/sky/client/SkyProps.luau
D studio/sky/client/SkyRead.luau
S studio/sky/client/StaffLayout.luau
D studio/sky/client/StaffWindow.luau
S studio/sky/client/StormPlan.luau
D studio/sky/client/StreetRain.client.luau
S studio/sky/client/StreetRain.meta.json
S studio/sky/client/StreetSharedNames.luau
S studio/sky/client/TeleportTargets.luau
S studio/sky/client/VenueCrowdRow.luau
S studio/sky/client/VenueCrowdRules.luau
S studio/sky/client/VersionText.luau
S studio/sky/client/VisitRow.luau
D studio/sky/client/Weather.client.luau
S studio/sky/client/Weather.meta.json
D studio/sky/client/WeatherConfig.luau
S studio/sky/client/WetGlass.luau
S studio/sky/tests/bannernames.luau
S studio/sky/tests/bowlroof.luau
S studio/sky/tests/bowlzone.luau
S studio/sky/tests/carriers.luau
S studio/sky/tests/cityroots.luau
D studio/sky/tests/drones.luau
S studio/sky/tests/halldj.luau
S studio/sky/tests/indoorhaze.luau
S studio/sky/tests/interior.luau
S studio/sky/tests/moments.luau
S studio/sky/tests/nights.luau
D studio/sky/tests/panellayout.luau
D studio/sky/tests/pendingrules.luau
D studio/sky/tests/rainplan.luau
S studio/sky/tests/rainpool.luau
S studio/sky/tests/screens.luau
S studio/sky/tests/showlights.luau
S studio/sky/tests/skycarrowlayout.luau
S studio/sky/tests/skyclock.luau
S studio/sky/tests/skymaskgrid.luau
S studio/sky/tests/skynames.luau
S studio/sky/tests/skyprops.luau
S studio/sky/tests/staff.luau
D studio/sky/tests/stafflayout.luau
S studio/sky/tests/storm.luau
S studio/sky/tests/streetsharednames.luau
S studio/sky/tests/teleport.luau
S studio/sky/tests/venuecrowd.luau
S studio/sky/tests/versiontext.luau
S studio/sky/tests/wetglass.luau
```

### MOTION-39 | Medium | Strong evidence | Reliability | Street pedestrians and keepers release their spawn guard one frame too early

`studio/streets/Streets.server.luau:91-125,161-169` and `studio/streets/StreetKeepers.luau:87-114,136-144` clear spawning as soon as NpcBody.spawn returns, but publish npc only after NpcBody.enter returns. `studio/npc/NpcBody.luau:380-391` parents the body then explicitly calls `task.wait()`. If the asynchronous catalogue build completes just before a stream pass, that pass can see no body and no pending build and launch a second one. Both use the same generation, neither discards a superseded success, and the last assignment leaves the earlier model untracked. `studio/streets/StreetWalk.luau:193-201` uses generation and parentage, so both tasks can continue against one route record. One-second stream cadence is in `studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:23`. Hold enter over a stream pass and count models, registrations and work loops before and after stream-out. Keep the guard through publication, recheck generation and demand after yields, and release it on all exits. Moderate shared lifecycle change. Engine scheduling frequency unmeasured.

### MOTION-40 | Medium | Confirmed | Reliability | A single catalogue failure retires an NPC, but repeat enter failures rebuild every second

`studio/streets/StreetLooks.luau:104-107` reaches `studio/npc/NpcLooks.luau:230-249`'s humanoid creation call. A thrown load error becomes nil at `studio/npc/NpcBody.luau:332-336`. `studio/streets/Streets.server.luau:95-101,117-122,166-168` and `StreetKeepers.luau:91-97,105-110,142-143` permanently set failed after one build error. A later successful service recovery or player re-entry cannot restore that pedestrian, vendor or performer. In contrast, if entering the model repeatedly errors, it is destroyed with no failure state and rebuilt every StreamTick despite the keeper contract at lines 5–8. A persistent failure can repeat catalogue work and logging once per second per wanted NPC. Exercise one thrown build followed by recovery and a sustained enter error. Distinguish permanent invalid looks from temporary failures and use bounded delayed retries consistently across both stages. Moderate change dependent on spawn ownership, with a cap to avoid a burst on district arrival.

- 06:15:46Z — Completed sky coverage and traced the banner deadline, drone shape generation and pool lifetime. Street standalone tests passed looks 17, run 29, streetdodge 15, streetlife 9 and streetnames 4. Streetguests needs bundling. Read StreetState, Streets.server, StreetKeepers, StreetGuests and StreetGuestWalk against NpcBody, LifeParties and GUST HallRelease. Rejected busker retention after nightfall as intentional per StreetPerformers lines 8–10. Rechecked MOTION-16 per director. Automatic compaction from approximately 06:14:20 UTC to this update. Investigating moving car dodge, walking and guest release next.

### MOTION-41 | Medium | Confirmed | Reliability | Two simultaneous lift arrivals can exceed the street guest cap

**House → lift → street admission.** `studio/streets/StreetGuests.luau:43-49` checks “count + n <= Kit.Streets.GuestMax” in room, then hand increments unconditionally. `studio/npc/LifeLeave.luau:245-258` calls room before “pcall(ticket.landed, C.LiftWait)”. That yields for the doors in `studio/lifts/LiftDepart.luau:254-260`. Passenger banks dispatch independently (`studio/build/Kit.luau:10979`). The only count mutation on admission follows this wait via `studio/npc/LifeParties.luau:79-89`. There is no reservation or second check.

**Trigger and impact.** With eight guests still walking out, two departing four-person parties both see room under 12. Both land before anyone leaves. The count goes 8 → 12 → 16, admitting four extra bodies and walks at a busy hall. Four fits the party limit of six. See `studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:39` and `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:35`. This is a source interleaving, with live frequency unknown. The sequential cases in `studio/streets/tests/streetguests.luau:128-143` never interleave room calls this way.

**Small correction and verification.** Reserve n places atomically at the shut-car decision, consume them on successful transfers and return unused places on failure, timeout or reset. Medium complexity across StreetGuests and LifeLeave. Preserve the intended removal inside a closed car if full. Test the two pending tickets in both landing orders and with one timeout, verifying active + reserved never exceeds 12 and all counts drain to zero.

### MOTION-42 | Low | Strong evidence | Reliability | Street shutdown loses ownership of pending passenger bodies

**Shutdown between handover and the next street pass.** `studio/npc/LifeParties.luau:79-98` clears “m.npc = nil” before handing the body to StreetGuests so House cleanup skips it. Only `studio/streets/StreetGuestWalk.luau:190-200` moves the model under the street folder. Until then it can still be parented under Life. `studio/streets/Streets.server.luau:175-191` resets StreetGuests and destroys that folder on script destruction. `studio/streets/StreetGuests.luau:73-78` simply sets “pending = {}”, abandoning those other models. An in-flight landing after reset can likewise hand into a stopped queue. `studio/streets/tests/streetguests.luau:180-190` verifies empty state after reset, without checking the bodies.

**Effect and check.** Destroy Streets alone while Life remains active just after hand and before take. Expect every transferred body removed or returned to an owner. A visible NPC can remain in the lift or hall without a walker. This concerns script replacement or failure while the server survives. Whole-server shutdown removes the world. No live cleanup trace was run.

**Small correction.** Have the receiver dispose of pending bodies on reset and reject stale transfers before Life relinquishes its reference. Verify reset before take, after take and during ticket.landed, with exactly one destroy per surviving body and zero remaining claims. Small to medium across the transfer interface. Keep the current generation distinct from any subsequently restarted street.


### MOTION-43 | Medium | Confirmed | Bug | A parked sky car can send a pedestrian hundreds of studs off course

**Street routing around still cars.** `studio/streets/StreetDodge.luau:212-253` intersects two tangents and trusts any positive distance “s” when the cross product exceeds 0.001. As the endpoints approach opposite edges of the keep-out the intersection recedes arbitrarily far in comparison with a street piece, well before that threshold. `studio/streets/StreetWalk.luau:126-133,203-212,300-306` sends this point straight to walkTo with a straight fallback and an onWay guard checking life and moving-car orders. A changed still-car waypoint does not cancel that trip. Pieces are normally at most 48 studs (`studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:30`).

**Independent Luau reproduction.** StreetDodge.around, one stationary car at (0,0,0), r=15, PassRoom=2, StillUnder=1, LowUnder=4, StillOver=6. From feet (-17.1,0,0) to (17.1,0) the function returned (0,157.4228759641765). At ±17.01 the z result was 495.849544966738. Legal flat inputs, both endpoints outside the radius, a 34.2-stud piece in the first case. Expect a local detour hugging the car. A walker can leave its route, try an unrelated crossing or request a path far off the pavement. The returned point is measured, actual walking distance depends on navigation. `studio/streets/tests/streetdodge.luau:157-194` covers unobstructed legs and endpoints inside, missing this near-edge transition.

**Small correction and check.** Bound the excess compared with the footprint and the remaining piece. Use a short sequence of exterior points or a bounded intermediate tangent and recompute if the intersection is too far. Medium geometry change. Verify clearance of every sub-leg, progress without oscillation and a bounded waypoint for near-edge, asymmetric, centreline and just-inside cases. Clamping the far point alone could cut through the car.


### MOTION-44 | Medium | Strong evidence | Bug | A fast low pass can end before pedestrians get their first dodge order

**Sky car × Streets.** Brief `docs/prompts/69-player-sky-car.md:55-56,211-214` calls for pedestrians to step aside and gives a boosted speed near 99 studs/s. `studio/streets/StreetDodgePass.luau:44-69,109-129` keeps positions only when a car is already inside the height band, so its first qualifying velocity defaults to “Vector3.zero”. `studio/streets/StreetDodge.luau:57-70,127-149` excludes that car from moving threats. Period 0.5 s (`studio/streets/Streets.server.luau:190-192,210`, `studio/services/ReplicatedStorage/DalbitShared/KitStreets.luau:22`). Boost can drive horizontal and downward inputs together, down to 32 studs/s before settling (`studio/build/Kit.luau:16514-16519,16547-16550`, `studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarFlight.luau:420-438`).

**Reproduction.** Luau calls into StreetDodge.band and asides with one stationary walker at origin, r=15, z=0, AsideRoom 4, StillUnder 1 and AheadTime 2 (`studio/build/Kit.luau:12514-12528`). Band [-4,24]. Take three half-second samples of (x,y) at (-60,26), (-10.5,10), (39,2), allowing descent to ease below 10. The first is outside, the second gets zero velocity, the third already passed. All three return no aside. With (vx,vy)=(99,-32) entered at the middle sample, asides returns an order. The source permits losing the whole reaction even with a nearby actor throughout. These are input samples, not a live flight or damage observation.

**Small correction and test.** Retain cheap root history through a pre-entry margin while limiting GetBoundingBox to qualifying cars. Project the crossing into the low band early enough to move. Medium complexity. Replay steep and shallow passes with phase offsets and ordinary overflights, asserting timely orders without false dodges high above the street. Include stream-in and sparse ticks.


- 06:18:23Z — Checked StreetGuests handoff through LifeLeave.ride, LiftDepart.landed and LifeParties.handOver. Identified non-atomic room checks and shutdown between hand and take. Reproduced tangent-detour distances and a missing first low-pass order in pure Luau. Rejected ordinary parked hover bob as a moving threat since the nominal speed stays below StillUnder. Checking real DistrictPlan signal windows, performance props and StreetRoute tracking next.

### MOTION-45 | Low | Strong evidence | Bug | Recreated pedestrians can lose their curb spot and bypass the wait for green

**Streaming crossing state.** The curb contract is a separate lane per body (`studio/Workspace.README.lua:6087-6091`). `studio/streets/Streets.server.luau:76-88,108-119` increments gen and projects actual feet onto the leg when dropping a walker, but retains wk.lane. A new body starts at the centre line (`studio/streets/StreetState.luau:347-348`). The previous lane can now be awarded to another walker (“h.wk.gen ~= h.gen” in `studio/streets/StreetWalk.luau:178-189`), yet the restored walker trusts the old match and waits on the centre, without a fresh claim or curb positioning (`studio/streets/StreetWalk.luau:87-92,216-234`).

**Check and impact.** Drop two waiting bodies on red and recreate them before the next walk phase. Both spawn on the centre point even with three free lanes. If a dodging or displaced waiting body instead stood a fraction ahead of the curb on removal, projection makes it an in-progress crossing. The switch is exact “w.s <= 0” in `studio/streets/StreetRoute.luau:191-205` and StreetWalk. Direct Luau using DistrictPlan, KitStreets and StreetRoute on Boulevard crossing SW leg 3 (-78,-246) to (-78,-154), t=10, dt=0.5, advanced s=0 to 0 but s=0.01 to 3.01 during vehicle green. No initial spread point starts on a crossing. All 14 crossing legs fit the 18 s window at nominal speed, so neither initial spacing nor insufficient green explains this.

**Small correction and verification.** Keep the distinction between waiting and committed crossings through stream-out. Invalidate a dropped lane and reacquire a real spot before entering at a curb. Test two restored walkers, slight curb drift and a genuinely mid-crossing walker. Medium complexity across Streets, StreetState and StreetWalk. Preserve continuity after a genuine departure and handle a full curb separately.


### MOTION-46 | Medium | Strong evidence | Bug | A walker stops animating its raised hand while its open umbrella stays welded for that pose

**Street rain props.** `studio/streets/StreetLifeConfig.luau:20-22,31-36` specifies the pole along the hand’s −Y with UmbrellaWalk, +Y with the arm hanging. The uploaded ID is nonzero. `studio/streets/StreetUmbrellas.luau:137-148,151-182` constructs the umbrella using “id ~= 0” as the raised flag even on a stationary NPC. On stopping it stops the overlay without changing the weld or removing the prop. `studio/streets/StreetProps.luau:52-64,82-93,104-110,132` fixes each part’s C0, “if raised then -1 else 1”. `studio/anim/anims/sets/features34.py:73-79,202-208` confirms the special wrist pose is authored into that overlay.

**Trigger and effect.** Rain starts during a pedestrian red light or a moving carrier stops for the busker. The canopy remains roughly 3.6 studs along the wrong local axis as the hand hangs, pointing below the grip rather than covering the walker in the documented neutral pose. The signed offset mismatch is source-confirmed. The exact appearance depends on the replicated idle animation and rig. No render was observed.

**Small correction and check.** Preserve a static umbrella-holding pose while stopped or switch the weld transform with the real pose. Keep dry, moving, idle and missing-animation cases distinct. Low to medium complexity across StreetUmbrellas, StreetProps and NpcAnimSlots. Measure canopy-versus-hand world Y on a wet idle → walk → curb → dry cycle. Do not disturb a different owner’s overlay or rebuild the prop on every tick.


## Ground district coverage

```
D studio/streets/StreetActs.luau
D studio/streets/StreetDodge.luau
D studio/streets/StreetDodgePass.luau
D studio/streets/StreetGuestWalk.luau
D studio/streets/StreetGuests.luau
D studio/streets/StreetKeepers.luau
D studio/streets/StreetLifeConfig.luau
S studio/streets/StreetLookData.luau
D studio/streets/StreetLooks.luau
S studio/streets/StreetNames.luau
D studio/streets/StreetPerformers.luau
D studio/streets/StreetProps.luau
D studio/streets/StreetRain.luau
D studio/streets/StreetRoute.luau
D studio/streets/StreetSignal.luau
D studio/streets/StreetState.luau
D studio/streets/StreetStream.luau
D studio/streets/StreetUmbrellas.luau
D studio/streets/StreetWalk.luau
S studio/streets/Streets.meta.json
D studio/streets/Streets.server.luau
S studio/streets/tests/looks.luau
D studio/streets/tests/run.luau
D studio/streets/tests/streetdodge.luau
D studio/streets/tests/streetguests.luau
D studio/streets/tests/streetlife.luau
S studio/streets/tests/streetnames.luau
```

- 06:21:10Z — Verified all 8 DistrictPlan routes, 125 legs, 14 crossings and three available lanes per crossing. The longest crossing is 92 studs and takes 15.33 s at plan pace within an 18 s window. Traced lane restore and wet prop state through StreetWalk, StreetUmbrellas, NpcWalk and the animation source. Rejected an unreachable busker watch because 5 of 330 eligible piece ends fall inside WatchReach, and rejected a rain speed overwrite because NpcWalk falls back to the humanoid’s WalkSpeed. Checked performer tags, Sound, StaffSpeech and vendor timing. Next checking coverage accounting and source citations, then challenging the highest-impact traces.

### MOTION-47 | High | Strong evidence | Bug | A successful landing check can still put a rider beyond a roof edge

**Forced exit on a low car.** This requires neither a missed ray nor a scripted descent. On OWNER leave or staff send-away, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:148-169,205-219` takes “if glue.probe.low(car.root) then setOut(car)” and places each rider at a fixed offset from a door. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau:108-116` probes under the root only. `studio/lifts/LiftBodies.luau:366-399` frees the rider and calls stand with that CFrame. There is no check for a supporting surface beneath either exit. The safe set-down promise is in `docs/prompts/69-player-sky-car.md:85-86,95-96`. The deck-edge rule at lines 189–190 checks legs during flight. A car can have all four legs supported and still lack a floor 11 studs from its centre.

**Independent Luau check.** Actual door points (0,−6.2,±8) with ground −6.2 in `studio/build/SkyCarRecipes.luau:6235-6265` map through `studio/build/Build/SkyCar.luau:150-151,429-441` and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau:157-159`. At clearance 2, SkyCarPilotCheck.low returned true. SkyCarPilotPlace.exitPoses returned ±11 on X with `studio/build/Kit.luau:16545,16813` ExitDrop=6 and ExitOut=3. See `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotCheck.luau:119-121` and `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau:222-229`. On an illustrative deck ending at local x=9 the +11 exit is unsupported. With two riders both sides are used. The geometry calculation is measured, no live deck or fall was tested.

**Small correction and verification.** Test clearance, headroom and ground at each proposed exit before placement. Place both riders on distinct supported inward points or retain them until a suitable surface is found. Medium scope across the car probe, placement and dismissal. Replay a wide floor, both orientations of the ledge and a thin centre support. Coordinate with MOTION-14’s spacing and MOTION-10’s missed-ray handling.


### MOTION-48 | Low | Confirmed | Quality | The duplicate boarding point test exercises a different validator than production

**Sky car model contract.** `studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_model.luau:76-88` explicitly checks doubled RideAt detection. Its stand-in-only validator `studio/services/ServerScriptService/DalbitSkyCar/SkyCarModel.luau:416-438` groups every matching piece and rejects “#found > 1”. With the counts at `studio/build/Kit.luau:16381-16385`, a direct Luau call on 64 stand-in pieces reported zero problems and duplicating Door1.RideAt returned “Door1.RideAt is there more than once”.

**Actual path and cost of drift.** `studio/services/ServerScriptService/DalbitSkyCar/SkyCarWorld.luau:125-135` calls SkyCarBuild.missing. Its separate name list and “template:FindFirstChild(need.name, true)” in `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:100-132,146-149,362-365` accept any first Attachment. The second matching boarding point can never be diagnosed. A stale duplicate with a different offset can silently control both prompt and exit location. This is independent of missing cabin parts in MOTION-22. No duplicate is alleged in the present recipes.

**Small correction and check.** Share required-name multiplicity and class checks between a normalized template listing and the pure model check. Exercise two different offsets in both insertion orders through the production adapter as well as the stand-in. Moderate complexity. Limit uniqueness to required semantic names, since cosmetic geometry can legitimately repeat.


- 06:23:49Z — Compared every coverage row to the 360-path inventory. Checked 254 source path/line references at that stage, including the corrected brief filename and file lengths. Rechecked sky-car recovery after owner leave, dismissal and pilot death. With the actual construction recipe, both low door offsets and a finite ledge, reproduced one unsupported exit. Verified the separate duplicate-name validators on a 64-piece model and a repeated boarding point. Next checking adjacent placement, state lifetime and final evidence consistency.

### MOTION-49 | Low | Confirmed | Performance | The server resamples the whole remaining replacement route every Heartbeat

**Scheduled car replacement.** `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:319-350,355-368,416-418` stores the initial path in r.path, then calls “corridor(fleetCar.plan, since, size)” for each airborne replacement on each Heartbeat. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau:245-264,267-291` allocates and fills a complete ordered time list, evaluates every remaining pose, then rescales both chord endpoints again for each player car. This repeats even when there are no player cars left. While held, since is effectively frozen by `studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau:331-335`. Unlike MOTION-17 this cost occurs on the server during ordinary uninterrupted approaches too.

**Measurement.** Local Luau, 240 calls at t=11.5 on SkyCarPilotPlace.approach, home (0,0,0), out +X, `studio/build/Kit.luau:16391-16405,16783-16784,16801` values, illustrative size (16,12,26) and distant players’ cars at (−500+i,0,0), margin 4. Rebuilding the same 21 samples and checking clear took 16.5, 19.6, 27.5 and 48.3 ms total for 0, 1, 4 and 12 other cars respectively. Reusing that corridor for the repeated instant took 0.006, 2.1, 9.2 and 29.7 ms respectively. With the 8×4×12 pilot glue fixture the 43-sample version took 98.6 ms total for 12 cars. These measure pure CPU work, not server frame times.

**Direction and verification.** For R replacements, K samples and N cars the clear case is O(RK + RKN) per tick. Reuse the initial sorted samples and scaled chord endpoints, search only the suffix after since and compute the current partial chord. Skip clearance when N=0 and release any hold. Moderate complexity. Compare worst-tick time and allocations, keeping every pause decision and the endpoint overlap test identical across lift, glide, descent, resume and departure of the last blocking car.

- Citation correction for MOTION-49. ApproachMargin = 4 is at `studio/build/Kit.luau:16800`, one line above 16801. Reproduction also uses `studio/build/Kit.luau:16350` for the lift and descent times.

## Full paths for file-local references and reproduced errors

- MOTION-04 — `studio/lifts/Dispatch.luau:313`
- MOTION-07 — `studio/lifts/LiftFields.luau:156`
- MOTION-24 — `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:93-121,274-278`, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau:79-95,139-161`, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau:161-179`, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:96-121`, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:367`, `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBodyGroups.luau:53-58`
- MOTION-28 — `studio/sky/client/StaffWindow.luau:48-89,112-142`
- MOTION-31 — `docs/prompts/49-staff-pending.md:18`, `studio/sky/client/PanelRain.luau:26-29`, `studio/sky/client/PanelVenueCrowd.luau:67-70`, `studio/sky/client/PanelPending.luau:47-51`
- MOTION-33 — `studio/sky/client/StreetRain.client.luau:119-136,142-176`, `studio/sky/client/RainPool.luau:105-126`, `studio/sky/client/StreetRain.client.luau:87-112`, `studio/sky/client/WeatherConfig.luau:99,115-116`
- MOTION-36 — `studio/sky/client/DroneConfig.luau:120-123`, `studio/context/ContextDesignsNature.luau:69-108,124-126`, `studio/context/ContextStack.luau:244-262`, `studio/context/ContextMembers.luau:54-72`
- MOTION-38 — `studio/sky/client/DroneConfig.luau:63,120-123`
- MOTION-40 — `studio/streets/StreetKeepers.luau:91-97,105-110,142-143`

### MOTION-50 | Medium | Strong evidence | Reliability | A flight goal that precedes profile readiness is discarded

**Pilot rewards.** `docs/prompts/69-player-sky-car.md:154-157,202-203` requires progress to survive event delivery. Flight access depends on VIP or staff attributes (`studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules.luau:111-116`). Staff is set independently at join in `studio/sky/SkyStaff.luau:147-162`. Meanwhile `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:212-217,676-701` hides the state until after the initial load attempt. A prolonged attempt leaves a window where a permitted pilot can already fly.

**Evidence and effect.** Observe emits each movement or landing edge at `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau:183-193`. `studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau:325-329` calls glue.bump synchronously. `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:97-105,148-152` returns false for this missing state. SkyCarPilotServer lines 288–293 only warn “could not be counted”. There is no retained event when ready becomes true. Staying in the same flight cannot reproduce its takeoff edge. Later flights can still qualify. No actual slow profile joins were observed.

**Small correction and check.** Hold a session-scoped intent for an unready profile, consume exactly once when ready, and drop on removal. Do not blindly retry an ambiguous grant failure. Moderate coordination with the profile owner. Delay the first load while a permitted pilot takes off and lands, release it, assert exactly one qualifying count per event and check departure before load completion.


- 06:26:51Z — Measured the per-Heartbeat approach clearance with changing car counts and checked controller cleanup against SkyCarPilots.ownerLeft. Rejected a retained summon timestamp because ownerLeft explicitly deletes it. Followed the pilot goal dispatch through ProfileApiRuntime and Profile.server readiness. Appended exact full paths for file-local references. Final pass covers all item fields, coverage totals, ownership boundaries and remaining unverified behavior.

## Scope boundaries and evidence summary

- **50 findings** comprising 4 High, 29 Medium and 17 Low. 37 Confirmed and 13 Strong evidence. Categories are 22 Bug, 16 Reliability, 8 Performance and 4 Quality. Highest impact traces are MOTION-10 (unsuccessful height probe), MOTION-11 (trajectory after a successful probe), MOTION-12 (synchronous blocked summon) and MOTION-47 (unsupported exits despite a low centre).
- **360 distinct paths** compared directly with the assigned inventory, no duplicate or omitted path. D 170, S 190, M 0. The breakdown D/S is lifts 29/39, car server 29/8, car shared 33/64, sky 57/74, streets 22/5. Sampled files include test fixtures and data. Depth here is a review classification, with no assertion of exhaustive branch coverage.
- **58 standalone test scripts passed** by their own outputs. Lifts 14 including run, car 13, sky 26 and streets 5. Separate pure function calls isolated specific cases. No bundled-fixture suite, workspace gate, engine, live datastore, multiplayer, physics, device, rendering or production performance checks. Timings depend on local hardware and synthetic inputs. Structural review cannot prove a live template or map matches the checked-in builders.
- **Ownership.** Lifts and Dispatch own bank movement, reservations and door transitions. LiftBodies bridges live characters to ticket and placement consumers. The fleet controls scheduled travel. SkyCarPilots owns player car state while PilotServer, Board and Apply control physical occupancy, access and recovery. ProfileApi owns awards. Sky.server holds the shared sky clock and command routing, with panel state and effects on individual clients. Streets owns simulated positions and live bodies after the handoff from Life. Transfer of physical ownership across a yield, frame-dependent recovery and timing between independently replicated attributes deserve joint verification by these owners.
- **Evidence limits.** The direct checks did not establish real-user frequency, frame loss, visible player falls, or live deployment state. The report includes negative checks and prior-entry corrections. In particular the superseding citation for MOTION-16 is `docs/prompts/75-sky-car-exit.md:33-39`, and the margin in MOTION-49 is at `studio/build/Kit.luau:16800`. No source, tests, gate, Studio or repository history changes were made.


- 2026-12-26T06:27:43Z — Reconciled 360 paths and 3,270,269 bytes directly against the inventory. Confirmed 50 sequential findings, severity and confidence totals, report fences and superseding citations. Longest logged progress interval was 249 seconds.

End UTC 2026-12-26T06:27:43Z. Elapsed 2703 seconds.
