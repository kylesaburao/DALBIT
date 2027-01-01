# Brief 93, item 112 — service stations

I reviewed `c8a7cda15..9107164e3`, including `b4387e7ee`. Item 112 requires permanent wall backing, contact alignment and clear approaches for all three cupboards and four vacuum bases. Items 86 and 89 establish the attendants’ tasks and docking cycle.

**Verdict — pass after recheck.** The physical fit and migration passed in the original review. I reproduced the visitor-delay collision on `946ced269` and verified that `9399182b1` resolves it.

## 1. Medium, resolved — a visitor delay could put two attendants in the same space on the old route

`studio/services/ReplicatedStorage/DalbitShared/ResidenceStaff.luau:73–78` sets `local cross, bank = 2.18, 46.28` and `walk(bank, 7.96)`. The housekeeper follows the adjacent gallery segment at u = 46.52 via `walk(corner.u, corner.v)` on line 162. The two paths run in opposite directions just 0.24 m apart. In `studio/npc/client/ResidenceRobotClient.client.luau:45–60`, `Motion.advance(clock, leg, t, now, gap(station.worker.root.Position))` lets a player delay one shell independently. The undelayed rounds in `studio/npc/tests/residence_robot.luau` never encounter this timing.

I used the real client and welded bodies from the `residence_robot_rig` fixture, with a camera at (48, 2, 6) and one visitor at (46.52, 1, 6.5) in apartment metres. Run the mock heartbeat at 30 Hz from second 188 through 223. Move the visitor east from second 211 using `46.52 + math.clamp(3 * (now - 211), 0, 3.2)`. The housekeeper waits at v = 8.034 m, then resumes as the gardener walks north. At 215.2 seconds the waists are 0.2792 m apart. The midpoint of the two actual Yoke centres falls inside both cylinders, with 22.8 and 27.6 mm to the nearest surfaces. The visible shells interpenetrate.

**Direction** — Keep the two attendants clear of each other through a visitor hold and release, and exercise the delayed crossing in the rig fixture.

## Focused recheck of `946ced269..9399182b1`

- `git diff --check 946ced269 9399182b1` passed. The production change is confined to the gardener’s path in `ResidenceStaff.luau:67–93`. The west bank at u = 37.61 replaces the east bank, with the approach and return turns reversed. The cupboard position, working points, contacts, service journal and other two routes are unchanged.
- I ran the same independent delayed crossing on both revisions with the original client fixture and 1,051 heartbeat samples per revision. Both workers were visible throughout. Minimum waist separation rose from 0.2792 m to 5.9566 m. The housekeeper held at v = 8.034 m through second 210 and moved again after the visitor left. The updated `residence_robot_rig` test passed separately, including the pond contact, visitor holds, charging return and cleanup.
- `luau -O2 studio/npc/tests/residence_robot.luau` passed. Each pair of staff routes remains at least 2.4535 m apart when their clocks can vary independently. The gardener travels 42.414 m in 105.808 s, performs four skims and returns to the same contacts.
- The furnished staff check in `residence93_fit` passed for all three attendants. For the gardener I repeated it with door geometry and low trim included. The closest face along the 12 movement segments was the west side of the pond foundation, 0.475 m from the centreline. That leaves 50 mm beyond the 0.425 m sweep radius.

## Independently verified on the original station revisions

- `git diff --check c8a7cda15 9107164e3` passed. I ran `luau -O2` on `studio/npc/tests/residence_robot.luau` and the shared `tests/residence_vacuum.luau` and `tests/residence_vacuum_round.luau`. Normal nearest east pass was 6.575 m. The ordinary routes returned at least 71.888 s before the end of a 540 s cycle.
- I used `python3 -B` with `git cat-file --batch` and `luau -O2` over stdin to load the pinned Build and client sources into the project fixtures. The focused `residence_robot_rig`, `residence93_vacuum_docks` and `residence_vacuum_client` checks passed. Each machine has two contacts. Minimum clearances from the body to the wall, the rotor to a tread and the parked machine to the walk each measured 3.5 mm.
- With the furnished construction fixture I ran the staff, ring and vacuum sections of `residence93_fit` and the charger checks in `residence93_vacuum_fit`. All 24 lane departures and recalls passed. All four bases registered against full-width solid wall toes on Ink, SalonTrack, ArtWall and East01. The three attendant routes gave 12, 28 and 11 movement segments, with 0.499 m minimum centreline distance to a face. The 12-segment circulation loop retained its 2 m half-width.
- I independently sampled a 133 × 211 grid on each walnut back against the actual wall geometry. All 84,189 samples met PrepSouth, Ink or Equipment within joint tolerance. Maximum computed gap was under 0.000001 m. The framed `residence93_service` check passed for plate height, charging contacts, cupboard entry and restore.
- Beyond the simulated historical fixture, I loaded the actual `c8a7cda15` staff, vacuum, dock and service implementations and installed their additive journal on the framed architecture fixture. `Residence93Service.luau:158–199` migrated the four children twice, each time previewing two pages, matching fresh geometry and preserving the same service folder and original Installed journal. Each reverse operation recovered the baseline rows and original parent for every descendant of the 188-part set. The earlier additive restore then recovered the original empty-service baseline. The framed architecture subset had 4,557 rows after migration. This is a fixture count only.

## Resolution

| Finding | Status | Evidence |
| --- | --- | --- |
| 1 | Resolved at `9399182b1` | The delayed crossing and furnished west-bank approach both passed |

The checks were offline with mocked world and streaming support. I did not inspect the live installation, run Play or invoke broad gates.
