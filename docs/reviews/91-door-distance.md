# Brief 91 item 32 — automatic door distance

Reviewed `9dd588662..fe943078d` against item 32 on main `fdf8e7737`. The owner requested shorter opening distances, clear occupied thresholds and a separate TestPlace3 check.

## 1. Medium — a sprint from a nearby stop can reach a visibly closed door

At SouthPortal, pause on centre seven studs away until the door shuts. Sprint straight through. In the controller fixture at 60 Hz and 22.4 studs/s, the player reached 1.4 studs from the plane after 0.25 s. With the first motion notification held until that frame, the client still showed the fully closed displacement of 6.244 studs. Delivering the notification immediately parked it open. Even with synchronous delivery, the local leaf jumped from 5.718 studs displacement to zero in one frame while the shared stroke had cleared only 0.689 studs per side for the fixture's 1.5-stud body. This is visual clipping and a snap. Server geometry stays open.

- `studio/services/ReplicatedStorage/DalbitShared/DataCentreDoor.luau:14,70–73,193–195` sets `local IDLE = 6` and returns `0, 0, false` when the moving leaf cannot clear the body.
- `studio/services/ReplicatedStorage/DalbitShared/DataCentreDoorClient.client.luau:109,132–135,163–174` checks `requiredGap(p, origin)` only during pose updates. A settled door calls `stop()` and waits for motion replication or expiry. A local approach alone cannot wake it.
- `studio/services/ReplicatedStorage/DalbitShared/tests/data_centre_door.luau:374–385` calls `tick(1)` before moving to `body / 2` and expects `pose(0)`. This proves fallback after receipt and accepts the snap.

**Direction** — Cover nearby sprint restarts before the first motion notification and exercise both delayed delivery and the visible transition in the controller fixture.

## Offline evidence

I checked the five changed files with `git diff 9dd588662..fe943078d` and read the candidate controllers. Centre approach distances from the formulas fell from 24.452 studs at either pace to 10.94 walking and 14.716 sprinting for pairs, 13.02 and 17.628 for singles. Parallel Operations traffic outside the throat does not project through the door. The adjoining transverse lanes at enclosed doors intentionally anticipate turns, so continuing straight down those lanes can still trigger a stroke.

I ran `data_centre_door.luau` with `python3 -B`, `luau_bundle.bundle_text` and `luau` over stdin. I supplied the header fixtures and resolved imports before loadstring, following the BuildNames symlink directly. All ten PASS groups completed, including both directions, diagonal and aisle turns, stair traversal and pauses, floor isolation, hold, reversal, streaming, expiry and cleanup. I then added only in-memory fixture inputs for the two restart probes above, stepping 15 frames and withholding the change signal in one run. Neither controller was modified.

No Studio or Play access in this review. Live acceleration, replication timing, animation and TestPlace3 results remain unverified. Construction and broad gates were outside scope.

## Recheck of 52f271893 — local finding resolved

I reviewed `git diff fe943078d..52f271893 -- studio`, reran the amended door fixture with the same in-memory bundle method and repeated my original SouthPortal probes independently of the new cancellation sequence. All 11 PASS groups completed. Both immediate and withheld notification produced local half-gaps of 1.284, 1.409 and 1.500 studs on frames 13–15. Delivering the delayed command at contact left displacement unchanged at 4.744 studs. The leaf cleared the tested body without the original snap.

The guard applies to the local player. The shared stroke alone still gave a 0.689-stud half-gap at the same instant. A remote observer may see a different gap, depending on avatar replication timing. I did not verify remote player appearance or live Play.
