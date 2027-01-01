# Brief 93 controls and housekeeping review

**Offline pass for [items 118–123](../prompts/93-residence-detail.md#latest-owner-direction).** I reviewed the changes from `ac750af48` through `273f41506` in `next93-integrate`, including the individual working changes before integration, and rechecked the vacuum correction at `6ef770a02`. Both medium findings are resolved.

## 1. A vacuum could spend the quiet interval in the walkway (Medium)

At `9b45f5fc4`, `studio/services/ReplicatedStorage/DalbitShared/ResidenceVacuumClient.client.luau:85` checks `if m.model == nil and Round.expired(m.work, now) then`. In the same directory, `ResidenceVacuumRound.luau:134–136` waits for `now - age * Service.Cycle >= WORK`. Lines 86–88 return `false` during quiet time. Together these let a machine resume too late to dock and then stop wherever it is. The timing condition also exists in the base revision.

I followed LibraryWalk for the first 80 seconds of cycle 3 using the real client in the streamed-floor fixture. I moved the camera out of range, confirmed that the machine disappeared and returned to its last position at 470 seconds. The vacuum resumed 26.96 m from the dock. At both 480 and 539 seconds it was stationary, motor off, 23.99 m from the dock. The pure round controller showed the same failure for all four routes.

**Resolved in `6ef770a02`.** I repeated the same client test. The machine returned at its dock with the motor off, exactly 0 m from the contacts at 470, 480 and 539 seconds. I also reproduced all four timely returns in the pure round controller. The client checks for a missed recall only while the machine is hidden.

## 2. A delayed private door skipped the start of closing (Medium)

**Resolved in `273f41506`.** In the development version of `studio/services/ReplicatedStorage/DalbitShared/ResidenceDoor.luau:180–182`, `state.start -= state.finish - deadline` moved the start into the past. I passed a fully open displayed pose to `Door.follow` with a 200 ms delay. The first frame skipped 12.02% of the travel and the next frame ran at full speed. A 150 ms delay skipped 4.47%.

I repeated both samples on the integrated code. Each close began at the displayed pose and reached the server deadline. Over the first 1/60 second, the two closes averaged 14.62% and 12.50% of nominal speed respectively. A command received after its deadline still seeks the completed state.

## Evidence

| Items | What I verified |
| --- | --- |
| 118–119 | The server fixture exercised 27 private doors in both directions and left 24 shared openings automatic. The client covered four sound profiles, approach, hold, obstruction reversal, streaming and teardown. The direct motor and catch gain factors are 4 and 6. I measured paired motor volume 0.66 and opening catch volume 0.297 in the mock, with attenuation bounds of 16 and 30 studs. The wall and upper reading room tests retained muffling. |
| 120 | I traced the front faces in the vanity, dressing and shoe bench constructors. The mirror fixture projected a moving avatar and room fitting onto square, tall and narrow panes. It also checked first-person decal visibility, obstruction from both viewpoints, reuse of 48 stationary fitting poses and removal of the local display. Only the nearest eligible mirror draws. The scene omits other players, samples nearby fittings and preserves the handedness of asymmetric mesh details. |
| 121 | I traced the three attendant routes to server time. The rig fixture verified occupied charging bays, crossing a stationary visitor, mid-task streaming, tool contact, return and teardown. No player roster drives the schedule. |
| 122 | The authored piano and vinyl outputs match the two room keys. The server and media fixtures verified automatic starts, independent off and restart actions, preserved mute and start time on rebinding, and playback after speaker stream-in. The DJ decks start idle. |
| 123 | Uninterrupted cycles covered all four routes, turns and charging contacts. The client fixture kept a visitor and a solid on the cleaner, recorded zero player or obstacle queries and verified 16 noncolliding parts. The support probe checks the installed structural floor. |

I used `git diff`, `git show` and `git diff --check` on the residence Luau paths. I ran five tests directly with `luau` and eight through `luau -O2` in memory, using the header source arguments, `python3 -B studio/gates/kit_source.py` for Kit and source paths for symlinked imports. The 13 supplied tests passed.

- Direct tests were `residence_door`, `residence93_runtime`, `residence_robot`, `residence_vacuum` and `residence_vacuum_round`.
- Fixtures were `residence93_bindings`, `residence93_private_doors`, `residence93_reflection`, `residence_ambience`, `residence_door_client`, `residence_media`, `residence_robot_rig` and `residence_vacuum_client`.

This review excluded Studio, Play and broad runs. It does not establish live mirror pixels, audible volume at a normal approach, asset availability, network timing or player movement in the installed residence. I did not run the full furnished build, plan, snapshot, lock or joint checks.

## Follow-up on robot movement

I checked [item 124](../prompts/93-residence-detail.md#latest-owner-direction) and [Brief 91 item 44](../prompts/91-data-centre.md) against the robot constructors, client motion and service schedules.

### NARAE

Each of the twelve inspectors works at a fixed cabinet. `studio/npc/DataCentreRobot.luau:47–64` sets one root per station with a clock offset and two inspection targets. The client poses the rig there. `studio/npc/client/DataCentreRobotMotion.luau:111–129` keeps a support foot planted as the sensor and waist turn to inspect the aisle. There are no intermediate walking points. `studio/npc/DataCentreStaff.server.luau:221–229` runs the three human rounds separately. I ran `data_centre_robot` and `data_centre_robot_work` directly and `data_centre_robot_stations` with the Kit fixture. All passed, including station spacing and target, boot and tool alignment.

### Floor vacuums

At `850f2649e`, the vacuums follow tangent arcs through the lane ends and the approach to each fitted charger. The wheels reverse on recall. The fixed cleaning lanes keep the obstacle-free behavior of item 123.

I passed the direct vacuum, round and residence robot tests and the client fixture. An independent Luau probe sampled 25 departure times for each of six starting lanes on four routes. With frame durations of 10–190 ms and random seed 712, all 600 runs reached the dock by 458.69 seconds. Across 1,314,338 moving frames I found zero in-place turns. Excluding the final contact, displacement per elapsed second ranged from 0.358 to 0.360 m/s. The late stream-in client case still returned at zero distance from the charging contacts.

### Residence attendants

I sampled the first gait revision on `next93-attendants` over `b9aa88186` at 60 Hz. Before the revision, the Gardener, Housekeeper and Technician spent 10.37, 23.62 and 6.91 seconds respectively turning in place per round. The revision reduced each to zero while retaining all four skims, four dusting positions, three gauges, two valves and three charging poses. Projecting the two tread footprints while their heights overlapped showed no intersections on the authored route or with 40 mm intermediate offsets.

I also combined the server and path reader from `next93-narae` with the walking code in memory. The server calls `NpcWalk.newPath`, which wraps Roblox pathfinding, then reuses the path for the undirected spans. The `residence_robot_paths` fixture counted 30 searches. Direct paths, unavailable paths, jumps, incomplete paths, wrong floors and unsuitable detours kept the authored route. I added 40 mm deviations to the stand-in path’s midpoints. The sampled gait traversed the returned points on all 29 qualifying legs and kept the original task schedule. These measurements concern the development revisions and the simulated path provider. Only Play can establish the actual native paths in the installed apartment.

### Final source inspection

I found no remaining runtime blocker in the combined working files. I inspected `5a9aff3a0`, `70434cf6e` and the pending client and scheduler changes in `next93-attendants`. The native route producer limits the lateral offset to the fitted allowance and reserves both ends of a walk. The later gait shares position and velocity at the quadratic corner joins. The client keeps the current schedule during travel and adopts a late route at acquisition or at the charger.

**Integration dependency (Medium, corrected in the working files).** In `70434cf6e`, `studio/services/ReplicatedStorage/DalbitShared/ResidenceStaff.luau:266` still calls `path(leg.a, leg.b, points)`. Pairing that revision with the new client would pass a pose where the helper reads a segment on the first accepted native detour. Include the working change to `path(leg, points)` with the client.

The later corner interpolation, tighter path filter and client adoption received source inspection only. The earlier measurements do not establish the final search counts or tread clearances. I left the last client fixture update and integrated execution to the builder.
