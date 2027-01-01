# Brief 93 apartment runtime review

I reviewed items 65–68 and 72 offline at `32cdb7189..e21b2fd97`. One low-severity issue affected item 66 at the requested revision. I verified its correction separately in `02d09752c`. I found no other actionable defect in the five items.

## 1. Low severity — The gallery air starts inside the Fern Study

At `e21b2fd97`, `studio/services/ReplicatedStorage/DalbitShared/Residence93Plan.luau:47` defines `Fern = room(-upperU, 29, -54, 38.4)`. The actual wall continues to the diagonal glass at `studio/build/Build/Residence93Plan.luau:175` through `diagonal + three.u0`. In `studio/services/ReplicatedStorage/DalbitShared/ResidenceAmbienceRules.luau:34–36,51`, the quiet test uses `if inside(room, u, v) then` and the fallback is `return R.Gallery`.

I evaluated the real zone function at U −55 m. Walking north from V 38.2 to 40.4 m changes the result from `nil` to `Gallery` while still in Suite 02's study. The general air loop therefore starts in that corner.

Keep the whole study quiet through the chamfer. **Resolved in the later build.** I reran both points with `02d09752c` and got `nil` twice. Its updated `tests/residence_ambience.luau:272–273` also confirmed the corner is inside the residence with zero automatic players.

## Evidence

I used `git show`, `git diff --stat` and `git diff --check 32cdb7189..e21b2fd97 -- studio/services studio/sky`. The runtime and sky diff covers 29 files and passed the whitespace check. The build worktree advanced from `b64e5593b` during review. I used commit blobs for the differing plan and ambience code and checked the other runtime paths against the requested revision.

| Item | Checks and results |
| --- | --- |
| 65 | I evaluated the pinned wall and leaf planners. The 50 moving fit-out doors comprise 29 singles, 17 opposed pairs and four telescoping sets. Both heavy corridor doors are under the lift lobby and use the separate residence portal tag. The door client fixture passed travel, reversal, stop, late-load and teardown checks for all four profiles. |
| 66 | I traced the new sources through the residence mixer, server volume attributes and existing media client. The ambience, tower boundary and media fixtures passed. They covered one spatial player across the three spa basins, garden and west water, ventilation, quiet rooms, streaming, door isolation and manual playback. The original test omitted the Fern Study corner. I reran the original and corrected ambience fixtures with their corresponding rules. |
| 67 | The sky fixture passed seven camera and time samples through one strike, checking brightness, exposure, outdoor ambient, rain, entry, exit, reduced motion and expiry. The data centre retained the visual strike. The existing thunder policy remains separate. |
| 68 | The drive and client fixtures passed lane changes, player and obstacle holds, resumption, streaming and cleanup. The four planned sweep envelopes measure 66, 14, 21 and 43 m long by 3.55 m wide. The fixture built 16 parts per local machine. These are client-local routes and can differ between viewers. |
| 72 | I traced the installed path and step names to the constructors. The lap tank measures 25 × 4 m with 1.17 m of water. The pool fixture passed the lift calculation at 30, 60 and 120 Hz for three drafts, step exclusions, simulated jump and re-entry, loose assembly cleanup and exclusion of the hot tub, plunge and backup. The implementation requests the Humanoid swimming state and applies custom vertical forces, leaving terrain unchanged. |

I ran `luau` directly on `residence_vacuum.luau` and `residence93_shared_plan.luau` and repeated the shared plan identity assertions with the pinned Build module. I ran seven fixtures through `luau -O2 --codegen` in memory with the test headers' source arguments, `kit_source.kit_chunk(ref="e21b2fd97")` and relative imports resolved to their source files. They were `residence93_pool`, `residence_ambience`, `residence_door_client`, `residence_media`, `residence_vacuum_client`, `tower_sound` and `residence_flash`. All passed.

This branch review excluded Studio, Play and workspace-wide runs. I could not verify live audio or asset loading, rendered lightning, installed obstacle clearance, replicated physics, actual swim controls or entry and exit over the coping. The offline pool test simulates Humanoid state changes and numerically integrates only the vertical force.
