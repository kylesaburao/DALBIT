# Arrival lag run: TestPlace3 (placeId 115358272845375)

Measurement only: nothing is fixed. One Play run in which one player rides G to 150, then 151, then back, with the dining
rooms populated; for each arrival the report gives the instances each client script creates, the doors' Landing duration,
whether streaming finished before the doors opened, and the long frames with the script active in them. Why it is built this
way, and what it cannot measure: attribution.md (same folder).

Folder: docs/detail-notes/26/arrival-lag/ (run build.sh after editing src/; the item12-probe folder holds the lean ride probes used for brief 26 item 12)
Every snippet below is a file in `snippets/`; paste the whole file as `code`, with the datamodel named in its heading
(`datamodel_type` Edit, Server or Client) and the `studio_id` of the instance whose placeId is 115358272845375
(`list_roblox_studios` first; never pick by position). Each call yields; none waits longer than about 25 s (the longest is C3).
Rules: no edits to any repo file, no commits, no `git checkout` in the Rojo-served worktree, no saving or publishing the
place, no Studio call beyond these.

## Step 0: two blockers (check before anything else)

1. **The place must run main's scripts.** The served worktree was at 1f090c55 (257 commits behind main). Compare
   `git -C /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-testplace3 rev-parse HEAD` with
   `git -C /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox rev-parse main`. If they differ, stop and ask the director to move the
   checkout (fast-forward only; a runner never runs `git checkout` under a live Rojo serve, and a restart loses Rojo for good).
   Do this before E3: Rojo overwrites a patched script when its file changes.
2. **Floor G must be served.** Run E0 (below). The line `lifts serve floors` must list `150`, `151` and `G`. G needs
   DalbitDistrict.Block_DALBIT.CoreG.LiftLobby (TestPlace3 started empty). If G is missing, tell the director; the harness
   then measures only 150 and 151 (C2 chooses that sequence by itself and says so), which does not cover the user's G legs.
   Do not build the district yourself without the director's word.

## Step 1: Edit mode (Play stopped)

1. **E0_preflight.luau (Edit).** Read-only. Needs: `ServerStorage.DalbitBuild.Kit` loads, `Workspace.Dalbit.Building` true, the
   DalbitLifts, DalbitNpcs, DalbitFood scripts and ReplicatedStorage modules `true`, `lifts serve floors` as above.
   It also prints StreamingEnabled and SignalBehavior (record both in the results) and lists the client scripts that E3 will
   patch. Duplicated full names in that list are a problem for E9's checksum record: report them.
2. **E2_install.luau (Edit).** Creates the library, the client probe and the server probe (generated from `src/` by
   `build.sh`; about 30 KB). Expect `installed: lib ... client ... server ...`. If the call is refused as too large, run it as
   three calls: copy the file, keep the header and `make` helper and one source/`make` pair per call (library, client, server).
3. **E3_patch.luau (Edit).** Patches every client script (parameter `SKIP` at its top). Expect `patched N scripts (M
   RunService substitutions), skipped 0`. If a script's Source cannot be written the call errors: stop and report.

## Step 2: Play, then fill the house

4. `start_stop_play` with is_start true. Then `get_console_output`: no errors from `__ArrivalLag`, `__ArrivalLagClient`,
   `__ArrivalLagServer` or any patched script (a syntax error in a patched script would show here: stop, run step 7 and report).
5. **C1_sanity.luau (Client).** Needs `Ready true`, the Config floors, six `Lift<i>` rows. Its last lines say whether
   execute_luau shares the game's module copies (informational only).
6. **Wait for the house to fill.** Wait 60 s after Play starts (release-check section 1.1), then **S2_population.luau
   (Server)**. Pass: `DalbitHouse bodies` at least `floor` (Kit.Npc.ThinFloor), at least half of the bodies seated, and the
   Tables and Settings rows list table folders on both floors 150 and 151. If the tables are empty, wait another 30 s and run S2
   again; if they stay empty, the TableDetail path is not being exercised: report that and continue.
   Optional stress pass (a second Play run, same steps): **S1_crowd.luau (Server)** sets the house to its highest crowd level
   first, then wait as above. The first run uses the default level, which is what players meet.

## Step 3: the ride

7. **C2_start.luau (Client).** Picks an idle passenger car, builds the floor sequence from the live floors (G, 150, 151, 150,
   G) and starts the autopilot. Expect `started: car Lift1, floors G,150,151,150,G`. The autopilot, in the game's VM:
   records the idle baseline, stands the character in the car's Cab (client PivotTo, as release-check does), waits for the
   LiftCar attribute, then for each floor fires `LiftRequest:FireServer(car, "Floor", key)`, waits for the ride to end and
   the doors to open, and keeps recording until the window after the doors has passed. The first ride (to G from the car's
   home floor) is a warm-up that is measured and reported like the rest. If the status says `not aboard`, run
   **S4_teleport_fallback.luau (Server)** and C2 again.
8. **C3_poll.luau (Client)**: repeat until `Done=true`. Status shows `ride k/N to <floor>`. An `error:` status ends the run:
   keep it for the results, run C4 and S3 for what was recorded, then go to step 12.
9. **S3_server_summary.luau (Server)**: the server's ride lines (copy them whole into the results).
10. **C4_collect.luau (Client)**: the client report (copy it whole into the results). If a late event matters, run
    **C5_dump.luau (Client)**, wait a second, run C4 again.
11. `get_console_output`: list any errors or warnings from our scripts that appeared during the run.

## Step 4: stop and restore (always, even after a failure)

12. `start_stop_play` with is_start false.
13. **E9_restore.luau (Edit).** Expect `restored N scripts; every checksum matches` with N equal to E3's count. A listed
    problem (markers not found, or a checksum differing) means a script changed under the patch (for example a Rojo sync):
    report the script, and tell the director, who re-syncs from the repo. Do not save the place.
14. **E0_preflight.luau (Edit)** again: `leftovers: __ArrivalLag in ReplicatedStorage: false`.

## What the runner writes

Create `results.md` in the folder above. Header: date, studio_id, the checkout commit of the worktree (from step 0),
StreamingEnabled, SignalBehavior, crowd level, S2's counts, the server header line (Kit.Lifts and Kit.Food.Detail values). Then
the server summary (S3) and the client report (C4) verbatim, then one table per arrival in the format below, filled from them.
State plainly any "no single script" frame (engine or untimed handler; see attribution.md section 4). Do not interpret
beyond "which script, how many ms, how many instances".

### Table per arrival

```
Arrival N: <from> -> <to>, car LiftK                                (N = 1 is the warm-up to G)
Landing (server)        : none | <s> s                            (Loading true to false; S3)
Streaming complete first: yes, before RideEnd | yes, released after <s> s | NO, doors opened at Kit.Lifts.ArrivalLoadMax
Second stream request   : returned <s> s from RideEnd | pending     (S3)
Doors                   : Opening +<s>, Open +<s> from RideEnd       (S3)
Baseline frame median <ms>; long-frame threshold <ms>

script | R inst | R ms | A inst | A ms | A mx | B inst | B ms | B mx        (client report; A = RideEnd + 2 s, B = Opening + 2 s)
...one row per script with any instances or ms, largest A + B ms first...

Instances added by bucket, window A / window B / window R (top buckets; W:<ClientFolder> is TableDetail's own, the rest of W: is streamed)
Longest frames in A and B: +<ms> after window start | gap <ms> | owner script or "no single script" | scripts in frame (ms) | added
TableDetail scans that swapped tables during this arrival: <time>, <tables changed>, <near now>
```

Per arrival, the user's three outputs read off it: (a) the A, B and R `inst` columns per script (and the bucket rows for
what a script makes with Clone); (b) the Landing and streaming lines; (c) the longest frames in A and B with their owner.

## If something does not behave

- `LiftCar never named ...`: the character was not seen aboard (stale client position or the car moved). S4, then C2.
- `no idle passenger car right now`: NPC parties hold the cars; wait a few seconds and run C2 again.
- `no ride started within 6 s`: the car was already at that floor, or the request was refused (player not in the Cab).
- A ride that stops at another floor is reported by the client report as `car stopped at X`; it is a measured arrival like
  the rest (an NPC party's hall call locked to the car).
- Studio unfocused can throttle frames; keep the Studio window in front during the ride.
