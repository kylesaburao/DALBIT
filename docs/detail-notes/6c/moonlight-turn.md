# 6c1's MOONLIGHT turn: the checklist

The order of 6c1's merge and place run in MOONLIGHT (placeId `104997607967276`), with who does each step and how to
check it. It was prepared offline against 6c-builder5 at 542c48a5, with origin/main at ae0df403 trial-merged on top.
Builder5 reruns part 1 on the final head. The rules behind it are in `docs/ops/rojo.md`, `place.md`, `build.md` and
`gates.md`. The single Rojo restart is brief 25 answer 2 (the user: "delete and I will reconnect").

**The director's calls (2026-10-31), which override the options below where they differ:**
- **One delete commit with four deletes:** EventsHud.client.luau and EventsHud.meta.json, the ProfileParts stub
  (`ServerScriptService/DalbitProfile/ProfileParts.luau`), builder2's FoodModels stub and builder1's SettingModels
  stub (`ServerScriptService/DalbitFood/`, both marked "Removed at 6c1's merge"). Check first that nothing requires the
  old paths.
- **Restart order: the serve stops first (step 2.3).** At builder5's turn the director stops 34872 and the main
  auto-pull loop, builder5 merges, the director restarts 34872 and the user reconnects. Then builder5's Studio
  subagent deletes by hand in MOONLIGHT every orphan the four deletes leave (step 2.8). The director handles the
  test-place checkouts.
- **District: the whole district, trial-diffed (part 4).** Build it as an unparented sibling and diff it against the
  live district. Swap only if every difference is expected (Market_1 and Shop_boutique). Name the backup
  `DalbitDistrict_Pre6c1`. If an old `DalbitDistrict_Pre5o` backup is in the way, report what it holds to the
  director before anything deletes it.

## The final numbers (2026-10-31, branch 6c1-moonlight at the delete commit over origin/main 6ed72903)

These replace parts 3 and 4's counts, which predate the look fixes. Both come from the mocks, main against this head.
- **Deletes** (`git diff --name-status --diff-filter=DR origin/main HEAD`): `D EventsHud.client.luau`,
  `EventsHud.meta.json` (git pairs it as R100 with the new, identical `MoonHud.meta.json`; it is a delete and an add),
  `D DalbitFood/FoodModels.luau`, `D DalbitFood/SettingModels.luau`. The ProfileParts stub was never on main, so it
  leaves no file there; in MOONLIGHT it exists only if a test place's sync put it there, which it did not.
- **Building** (`build_mock_test.py`): 56,746 parts, 448 lights, 268 shadowed becomes 56,732, 448, 267. Only
  `Main/Lobby` moves: 101 parts, 4 lights, 4 shadowed becomes 87, 4, 3 (LiftPlanterSpot 3 to 2 in the whole Building,
  LiftVitrineGlow 0 to 1, unshadowed). Every other zone row is identical.
- **District** (`district_counts.py`): 104,142 parts, 485 lights becomes 104,463, 501. Only `Block_DALBIT` moves
  (13,583 parts, 108 lights becomes 13,904, 124), and in it only `Market_1` (159 parts becomes 122) and the new
  `Shop_boutique` (358 parts, 16 lights). Every other region model, Traffic and the sound models are identical.
  The whole-district trial diff must show exactly that; anything else means the live district isn't main's build.
- **Offline gates on this head:** build_mock ALL PASS, joints_mock JOINTS PASS, circulation build ALL PASS and joints ALL
  PASS, boutique 9 passed, liftbuild 14 passed, screen_text ALL PASS, npc kit 54 passed, render_plan 0 unreachable on
  both levels, export_luau equals Plan.luau, district_plan checks PASS and equals DistrictPlan.luau.

## 1. Before the merge (builder5, offline, on the final 6c-builder5 head)

1. Merge origin/main into 6c-builder5. In the trial merge, only `docs/DECISIONS.md` conflicted (both sides appended
   rows); the code merged clean. After this merge, main fast-forwards to 6c-builder5.
2. The delete commits. Run these from the 6c-builder5 worktree with a clean tree. First check the ProfileParts
   stub:
   ```sh
   # only a one-line stub requiring ReplicatedStorage.DalbitProfile.ProfileParts goes
   cat studio/services/ServerScriptService/DalbitProfile/ProfileParts.luau
   # nothing may still require it from beside it (expect no output)
   grep -rn 'script.Parent:WaitForChild("ProfileParts")\|script.Parent.ProfileParts\|"../ProfileParts"' studio/services/ServerScriptService/DalbitProfile
   ```
   - **If 6c1-merge-prep is merged into 6c-builder5** (it carries this checklist and the harnesses), `cff540ff` is
     already in the history: it deletes EventsHud.client.luau and EventsHud.meta.json and edits the notes line.
     Delete the stub in a commit of its own:
     ```sh
     git rm studio/services/ServerScriptService/DalbitProfile/ProfileParts.luau
     git commit -m "6c1 MOONLIGHT merge: delete the ProfileParts stub"
     ```
   - **If it isn't merged**, use one commit:
     ```sh
     git cherry-pick cff540ff
     git rm studio/services/ServerScriptService/DalbitProfile/ProfileParts.luau
     git commit --amend -m "6c1 MOONLIGHT merge: delete EventsHud (brief 25 answer 2) and the ProfileParts stub"
     ```
     If the cherry-pick conflicts on the notes line, run `git rm` on the two EventsHud paths instead and edit that line
     by hand ("its EVENTS tab is the EVENTS dialog").
   - Either way, if the ProfileParts stub has a meta file beside it, `git rm` that too. Then check that
     `git diff --name-status --diff-filter=DR origin/main HEAD` lists the two EventsHud files and the stub. The stub
     may show as an R (renamed to ReplicatedStorage) rather than a D.
3. Builder2's two stubs: `studio/services/ServerScriptService/DalbitFood/FoodModels.luau` and `SettingModels.luau`.
   Brief 22 item 26 says they are deleted at 6c1's merge under the same restart, but it doesn't say who deletes them.
   The director decides: builder2 lands the deletes on main in the same window, or builder5 adds both paths to the
   `git rm` above. Nothing requires them: their headers say so, and on main the only FoodModels require in
   `DalbitFood` is `Eat.luau`'s `shared:WaitForChild("FoodModels")`.
4. Rerun the offline gates and counts (part 5's commands). Every number in parts 3 and 4 must still hold, or be
   explained by the late fixes (flair, panel, items, boutique look).
5. Send the director `READY TO MERGE 6c1` with the head sha and the list of deletes.

## 2. The merge and the one restart

| # | Who | Step | Verify |
|---|---|---|---|
| 1 | director | Release MOONLIGHT to builder5 as the holder. Confirm that builder2's stub deletes are in (step 1.3). | builder5 confirms. |
| 2 | director | Pause the auto-pull loop in the main checkout. | The loop's process is gone. |
| 3 | director | Decide when the serve restarts. rojo.md and brief 25 answer 2 document merge, then restart: while the serve is up, Rojo removes deleted scripts from the place live, but a vanished watched file can crash the serve (change_processor NotFound). The other option is to stop the serve first: one deliberate disconnect, no crash, but no live removal (see step 8). | Note the choice for step 8. |
| 4 | builder5 | Push 6c-builder5 to main as a fast-forward (`git push origin 6c-builder5:main`). | The push is not forced. `git diff --name-status --diff-filter=DR <old main> <new main>` lists exactly the D and R entries from step 1.5. |
| 5 | director | In the main checkout, run `git fetch origin main && git merge --ff-only origin/main`. | `git log -1` is the pushed sha. |
| 6 | director | Start `rojo serve default.project.json` in the background (stop it first if it is still up from the documented order), then ask the user (AskUserQuestion) to press Connect with Two-Way Sync off. | The three conditions in rojo.md hold: the session lock exists, `curl` answers, and the lock's Value is set. |
| 7 | director | Restart the auto-pull loop. Handle the test-place checkouts that can't fast-forward past a delete (brief 25 answer 2; TestPlace5 holds 6c1's run). | The loop is running. Each test place's checkout is listed in DIRECTOR-HANDOFF. |
| 8 | director (a Sonnet read) | Read the synced tree. | These are gone: `ReplicatedStorage.DalbitPlayer.EventsHud`, `ServerScriptService.DalbitProfile.ProfileParts`, and `ServerScriptService.DalbitFood.FoodModels` and `.SettingModels` if they were deleted. These exist: `ReplicatedStorage.DalbitProfile.ProfileParts`, `ServerStorage.DalbitContext.DistrictPlan`'s `BOUTIQUE`, and `ServerStorage.DalbitBuild.Plan.LOBBY_VITRINE_D`. If the serve was down when the deletes landed, check `ReplicatedStorage.DalbitPlayer.EventsHud` first: `default.project.json` maps that folder with `$ignoreUnknownInstances` true, so a Connect won't remove the orphan. The `DalbitProfile` and `DalbitFood` stubs sit in plain directories under `studio/services/`, so a Connect should remove them. Builder5's Studio subagent deletes any orphan that survives by hand: with no file behind it, Rojo won't bring it back. |

## 3. Rebuild zone 1: the 151 lift hall (Building, `Main/Lobby`), builder5's Studio subagent

- **Module.** `Build.Circulation.lobby(f, "main")` (`Zones.Main.Lobby`).
- **Folder.** `Workspace.Dalbit.Building.Main.Lobby`.
- **Not a props zone.** `Main/Lobby` has no `Build.PROPS` entry.
- **What changes.** The vitrine replaces the hall's north-east planter. The 150 and G halls build the "lower" pieces,
  which are unchanged.

Steps:

1. **Build.** From a fresh clone (`local c = game.ServerStorage.DalbitBuild:Clone()`), require `Build` and `S`
   (Snapshot) from that same clone, then build an unparented sibling:
   `local root = Instance.new("Folder"); Build.zone(root, "Main", "Lobby")`.
2. **Diff.** `S.diff(workspace.Dalbit.Building.Main.Lobby, root.Main.Lobby, false)` must read:
   - `a (total) count 105`
   - `b (total) count 91`
   - 33 lines removed and 19 added.

   Removed: 32 parts (Culm 5, Leaves 15, PlanterLip 4, PlanterWall 4, PlanterKick 1, Soil 1, LiftPlanterSpot 1, and
   1 of the 4 LiftDownlight) and the planter's SpotLight. Added: 18 parts (VitrineRail 4, VitrinePost 3, VitrineGlass 2,
   VitrineLining 2, VitrineShelf 2, VitrineKick 1, VitrinePlinth 1, VitrineTop 1, VitrineCap 1, VitrineGlow 1) and the
   `LiftVitrineGlow` SurfaceLight.

   The new folder also holds:
   - six Attachments, `Featured1` to `Featured6`, tagged `Kit.Profile.Display.AnchorTag`;
   - one `Prompt` Attachment with its ProximityPrompt.

   Snapshot lines don't show these, so check them by name.

   Any other line means the live zone isn't main's build: stop, and tell the director.
3. **Swap.**
   - Rename the live `Main.Lobby` to `Building_MainLobby_Pre6c1` and move it to ServerStorage.
   - Parent the new `Lobby` into `Workspace.Dalbit.Building.Main`.
4. **Expected after the swap.**
   - The Building keeps 448 lights: the planter's SpotLight goes and the vitrine's SurfaceLight comes. The mock has
     shadowed lights going 268 to 267.
   - In the mock, the Building's parts go 56,746 to 56,732.
   - building.sums: `Main/Lobby count 105` becomes `count 91`, and `(total) count 57786` becomes `count 57772`. Every
     other row stays byte-identical. Baseline the new Main/Lobby checksum and the new total from the live retake: the
     mock can't give checksums.
5. **No other Building zone changes.**
   - `Systems.Sound` now reads UMBRA's room from `Kit.umbraBox()`. That gives the same X/Z extents as the old
     `Kit.worldRect(INT_X + INT_WALL, 0, PLATE, PARTITION_Y + PARTITION_T)`, so MusicRooms' room is unchanged and no
     Sound, Eclipse or Umbra rebuild follows.
   - In the mock, main and 6c1 build every other zone with the same counts.
   - The slice is unchanged: 536 parts and 9 lights (545 lines, as in `vertical-slice.sums`).

## 4. Rebuild zone 2: the boutique (district, `Block_DALBIT`), builder5's Studio subagent

- **Modules.** `Shophouse.build` (marketFront) with `Shops.build`'s boutique, for DistrictPlan building 771. That is the
  sunken market unit (80, -72, 104, -42), which `District.regionAt` puts in `Block_DALBIT`.
- **What changes.** Only two models in `Workspace.DalbitDistrict.Block_DALBIT`, by `district_counts.py`'s diff of main
  against 6c1:

  | Model | main | 6c1 |
  |---|---|---|
  | `Market_1` (the market units' shopfronts; 771 leaves it) | 159 parts, 0 lights | 122 parts, 0 lights |
  | `Shop_boutique` (the shell, the shopfront, the lit fascia and the interior) | none | 200 parts, 4 lights |
  | `Block_DALBIT` | 13,583 parts, 108 lights | 13,746 parts, 112 lights (+163, +4) |

  Every other region model, and Traffic, keeps the same counts. Traffic and DistrictSound don't read SHOPS.

Steps:

1. **Build.**
   - From a fresh tree (`Build5o.fresh()`), run `Build5o.spawn("district", folder)` into an unparented Folder.
   - Poll `Build5o.status("district")` until it reads done.
   - This is the only district constructor: nothing builds one unit alone.
2. **Check.**
   - The built `Block_DALBIT.Market_1` must read 122 parts and 0 lights, and `Shop_boutique` 200 parts and 4 lights.
   - The live `Block_DALBIT.Market_1` must read 159 parts and 0 lights. If it reads anything else, the live district
     isn't main's build: stop, and tell the director.
3. **Swap two children, not the district.**
   - Rename the live `Block_DALBIT.Market_1` to `DalbitDistrict_Market_1_Pre6c1` and move it to ServerStorage.
   - Parent the built `Market_1`, then the built `Shop_boutique`, into the live `Block_DALBIT`, with a `task.wait()`
     after each move. Each is one constructor chunk, so each moves whole.
   - Drop the rest of the unparented build.
   - No documented precedent covers a swap inside a region model. The documented alternative is
     `Build5o.swap("district", folder)`, which moves the whole district (about a hundred thousand parts in the mock).
     It names its backup `DalbitDistrict_Pre5o` and refuses if that backup exists, so it needs that name free.
4. **After the swap.** `Build5o.counts(workspace.DalbitDistrict.Block_DALBIT)` reads +163 parts and +4 lights against
   the count taken before the swap. Take that count before step 3.

## 5. Gates

Builder5's subagents run these. The offline ones run in the worktree, the Studio ones in MOONLIGHT.

**Offline.** Run these on the final head; each must end with the line shown. At 542c48a5 with main merged, every one
did:

| Command | Last line |
|---|---|
| `python3 studio/gates/tests/build_mock_test.py` | `ALL PASS` |
| `python3 studio/gates/tests/joints_mock_test.py` | `JOINTS PASS` |
| `python3 studio/gates/tests/circulation_build_test.py` | `ALL PASS` (73 checks) |
| `luau studio/gates/tests/circulation_joints_test.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)" "$(cat studio/build/Build/Circulation.luau)" "$(cat studio/build/Build/Stair.luau)"` | `ALL PASS` |
| `python3 studio/context/tests/boutique.py` | `5 passed, 0 failed` |
| `luau studio/context/tests/district.luau -a ...` (gates.md) | `ALL PASS` |
| `python3 studio/lifts/tests/liftbuild.py` | `13 passed, 0 failed` |
| `cd plans && python3 render_plan.py OUT.svg` | `0 unreachable` on both levels |
| `cd studio/context && python3 district_plan.py OUT.svg OUT.boutique.svg OUT.luau` | `checks PASS`; `OUT.luau` equals `DistrictPlan.luau` |
| `cd plans && python3 export_luau.py OUT.luau` | `OUT.luau` equals `Plan.luau` |

To redo the expected diffs:

- **Building.** Run `build_mock_test.py` in a main checkout and in the merged head, then diff the outputs: only
  `Main/Lobby` should move.
- **District.** Run `python3 studio/context/tests/district_counts.py Block_DALBIT` in both, then diff.

**Studio.**

- **Locks gate.** Run it after both swaps, with the Building, `DalbitContext` and `DalbitDistrict` as roots. Pass: every
  structural part locked and anchored, and no non-structural part locked. The vitrine is lobby furniture, so it is
  unlocked; the lobby's 18 architrave parts are structural and locked.
- **Building rows.** `S.rows(workspace.Dalbit.Building, false)` must match part 3's numbers. Write the result to
  `studio/snapshots/building.sums`.
- **The slice.** An unparented `Build.slice` gives rows equal to `vertical-slice.sums`.
- **The part cap.** Add the Building's (-14) and the district's (+163) changes to the cap count.
- **No joints gate in Studio.** The joints gate runs offline only (`joints_mock_test.py` and the boutique's own run).

## 6. Play check, save and record

1. **Play run (builder5's Sonnet subagent, one run in MOONLIGHT).** Check:
   - the vitrine's six featured items fill;
   - its SHOP prompt and a boutique vitrine's prompt open the MOON panel at SHOP;
   - the boutique's anchors fill;
   - pathfinding reaches the `lobby vitrine` target (73, 147) at width 6;
   - the EVENTS tab is in the MOON panel and the edge column has no EVENTS disc;
   - F9 shows no script errors (none from EventsHud or ProfileParts).

   Stop Play when the run ends.
2. **Save (the director).** Tell the user to save the place.
3. **Record (builder5).**
   - Commit `building.sums`, STATE.md, DECISIONS and these notes.
   - After the phase gate passes, delete the backups `Building_MainLobby_Pre6c1` and `DalbitDistrict_Market_1_Pre6c1`.
