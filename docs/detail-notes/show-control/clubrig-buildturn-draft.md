# ClubRig MOONLIGHT build turn (brief 41): the ready-to-run request

b2's request for the `moonlight-writer` turn that puts brief 41's ClubRig build changes live. It runs only when the
director releases the turn, after the user's look-round yes. Written offline by b2, 2026-11-03; nothing here has touched
Studio.

## The shas it assumes (refresh only these when the final sha lands)

| Ref | Sha | Role |
|---|---|---|
| main | `cabe4e5c` | main's head when this was derived |
| last live Building and context build | `b6f4d2de` | the last `.sums` commit (b6's turn); no `studio/snapshots` change since |
| candidate | `b1-41-full` `73b72103` | b1's integration branch, the one that merges to main at the turn (29334f3b plus a downward gate rebaseline, the baseline JSON only; full suite running at writing) |
| inside it | `b1-41-cand` `feccacc6` | folded by 6951eb66; `git rev-list --count b1-41-full..b1-41-cand` = 0 |

`b1-41-full` 73b72103 already holds main cabe4e5c (`git rev-list --count b1-41-full..main` = 0), so the merge is a
fast-forward today.

**Refresh at the turn** (all from the repo root, read-only). If every result matches this file, no other change is needed:
1. `git log --no-merges --oneline b6f4d2de..main -- studio/build studio/context`: 121 commits at `cabe4e5c`, the
   newest e5bbe034. Any new commit gets read for a constructor read (section 1).
2. `git diff --stat main...<final> -- studio/build studio/context`: the six files in section 2 (b1 plans no more; only a fix the TestPlace Play or the look round forces, or a later cand commit, would add one, and b1 tells b2).
3. `git diff --name-status --diff-filter=DR main <final>`, unfiltered, empty at 73b72103 (section 4).
4. `git diff --stat b6f4d2de main -- studio/snapshots`: empty.

## 1. Expected diff: main since the last live build (every builder's)

`git log b6f4d2de..main -- studio/build studio/context` lists 224 commits (121 non-merge). They are unchanged since the
draft (no studio/build or studio/context commit after e5bbe034). Files:
- `studio/build/Kit.luau` (120 commits): HUD, panel, emote, settings, photo, loading, MOON, food, tools, tipsy, NPC
  wait, celeb, rate-limit values, and b1's already-merged show values (Kit.ShowCrowd, the song registration, the
  heads' cues, LimitSpread, the manifest). None of the changed or removed lines is in `Kit.Light`, `Kit.Finish`,
  `Kit.Detail` or `Kit.Palette` (only `Palette.PlateBlack` added). No Build constructor reads a changed value.
- `studio/context/SkyCeiling.luau`, `SkyCeilingGlow.client.luau`, new `SkyCeilingQueue.luau` and its test (9da28a9c,
  bc70da96, F13-04). These are context, not Building: the next context rebuild clones `SkyCeilingQueue` beside the
  glow. They add no part, light or audio line. This turn does not rebuild the context (section 3).
- No `studio/build/Build/*`, `BuildNames.luau` or `Snapshot.luau` change on main since b6f4d2de.
The full commit list with area tags is in git (the command above). The draft's tagged list stays valid at
`cabe4e5c`.

## 2. The candidate's own build changes (`git diff main...b1-41-full` at 73b72103; b1 confirmed the list)

| File | Change | Built output |
|---|---|---|
| `studio/build/Build/ClubRig.client.luau` | the rig's facade over the `ClubRig*` parts in `studio/club/client` (ReplicatedStorage.DalbitClub) | the Rig's one cloned script's Source only; no new children |
| `studio/build/Build/init.luau` `clubRig` | `rig:SetAttribute(RN.Cue, RN.CueDefault)` replaces the literal; `rig:SetAttribute(RN.Venue, Kit.ShowVenues.eclipse.Id)`; `rig:AddTag(RN.Tag)` (`RN = BuildNames.Rig`, from 80ef1e10) | the Rig gains attribute `ShowVenue` and tag `ShowRig` |
| `studio/build/BuildNames.luau` | `Rig.Venue = "ShowVenue"`, `Rig.Tag = "ShowRig"` (type and value) | none |
| `studio/build/Kit.luau` | `Kit.ClubLife.Show` (scenes, Fits, Specs, Rooms, Families, transitions), `ClubLife.ShowBeat`, `ClubLife.Client.ShowBeat*`, `Kit.ShowVenues`/`ShowVenueRotation` (eclipse, the dormant hanmadang), `Kit.Sound` Placed* and the stadium's Assets, Playlists, Party and PartyShare rows, small ClubLife, Npc and Celeb rows | none: the only one a constructor reads is `Kit.ShowVenues.eclipse.Id` (the new line above). Build reads `Kit.Sound` only through Zones, Muffle, Rooms, Sizzle and Doors, which are unchanged |
| `studio/context/context_plan.py`, `ContextPlan.luau` | `FALL_MARGIN` 40 to 85, `FALL_Z` -2040 to -2085 (b3's 49d853f6, brief 42 answers 11 and 39) | no part, light or audio line. Only `Build5o.settings()` reads it (`Workspace.FallenPartsDestroyHeight`); it rides this turn (the director, 2026-11-03), and step 8 runs it |

The check: a grep of `studio/build/Build` and `studio/context` on b1-41-full for every changed Kit table. The only
new reader is `Kit.ShowVenues.eclipse` in `init.luau`. Kit's module-load asserts run at every require, so the
sibling build (step 2) fails at once if one breaks.

**FALL_Z rides this turn (the director, 2026-11-03).** b3's 49d853f6 reaches b1-41-full with the planned fold of
`origin/b3-42-reg` (merge 1259478f; it reached b3-42-reg through b3-42's 600fb10f). So it is part of this turn's
expected diff, and the turn sets the place setting (step 8).

## 3. Snapshot expectations

`Snapshot.lineOf` records only BasePart, Light and audio lines (no names, hierarchy, scripts, attributes or tags), so:
- **building.sums: unchanged**, total 55740 parts, checksum 198340303 as committed at b6f4d2de; every row equal,
  including `Lower/Eclipse` (5247 / 76021511) and `Lower/Eclipse/Props` (686 / 888871161). No sums retake.
- **context.sums: unchanged** (38757 / 841514173). The context is not rebuilt in this turn.
- The `S.diff` trial is expected **empty**. Any line is a stop: it means a Build change this file didn't see.
- Confidence: high for b1's items (each read in the diff); medium for main's 121 Kit commits (changed lines read, not
  every commit). The empty trial diff is the check.

## 4. Deletes and renames

`git diff --name-status --diff-filter=DR main b1-41-full` at 73b72103 is **empty** (two-dot and three-dot). There's
nothing for the serves. If it isn't empty at the final sha, send the director the unfiltered list before the merge. The
draft's old runner "D" lines (venuenames.luau, VenueCrowdRules.luau) were artefacts of the runner's old base; both
files are on main and on b1-41-full.

## 5. The turn (the `moonlight-writer` brief)

Studio rules for the writer: never change `HttpService.HttpEnabled`; never load code over HTTP or from a local server;
paste code into `execute_luau`; chunk long work with `task.wait()`; no long `task.wait` inside one call; no captures.
MOONLIGHT is placeId 104997607967276 (pick it by placeId in `list_roblox_studios`). Rojo 34872 serves main with
auto-pull: never start, stop or repoint it.

1. **Merge.** b1 (or b2 at the director's word) fast-forwards main to the final b1-41-full sha and pushes. Then wait for
   the MOONLIGHT Rojo serve to sync it: `ServerStorage.DalbitBuild.BuildNames` has `Rig.Venue` and `Rig.Tag`, and
   `ServerStorage.DalbitBuild.Build.ClubRig`'s Source starts with the facade header. Stop if either is missing after
   the sync.
2. **Pre-check (read-only).** Read `Workspace.Dalbit.Building`'s current rows with `S.rows(workspace.Dalbit.Building,
   false)` from a fresh clone. They must equal `studio/snapshots/building.sums`. If not, stop: live drifted.
3. **Sibling build.** From a fresh `ServerStorage.DalbitBuild:Clone()` (a new clone each call, since require caches per
   instance), build `Workspace.Dalbit.Building_Kit` in `Build.building`'s order: `Build.system` for each
   `Build.SYSTEMS` entry, `Build.zone` for each `Build.ZONES` entry, `Build.sizzle(root)` once, `Build.props` for each
   `Build.PROPS` entry, then `Build.motion(root)` once. One group per call, a `task.wait()` per step
   (`docs/ops/build.md` "Build the fit-out and swap").
4. **Trial diff.** `S.diff(workspace.Dalbit.Building, workspace.Dalbit.Building_Kit, false)` must be empty. Stop on any
   line, on any unanchored part, or on any change outside `Workspace.Dalbit`.
5. **Swap.** Move the old `Workspace.Dalbit.Building` to ServerStorage as `Building_b2clubrig`, then rename
   `Building_Kit` to `Building`.
6. **Rows.** `S.rows(workspace.Dalbit.Building, false)` equals `studio/snapshots/building.sums` row for row (section
   3). No context rows: the context isn't rebuilt.
7. **Hand check of the Rig** (the sums can't see it). Find the rig in the live Building: the model named
   `BuildNames.Rig.Model` ("Rig") under the club's fit-out. Then check:
   - `rig:GetAttribute("ShowVenue") == "eclipse"` (`Kit.ShowVenues.eclipse.Id`; read the value from Kit in the call,
     don't type it);
   - `CollectionService:HasTag(rig, "ShowRig")` is true, and `CollectionService:GetTagged("ShowRig")` returns
     exactly this one rig (none in the ServerStorage backup or elsewhere);
   - `rig:GetAttribute("Cue") == "Music"` (`BuildNames.Rig.CueDefault`);
   - the rig holds one `ClubRig` LocalScript (RunContext Client), its Source equal to
     `ServerStorage.DalbitBuild.Build.ClubRig.Source`, and its ObjectValues (`Music`, `Door`, `VipDance`, the DJ
     light) are set and point inside the new Building, not at the backup;
   - `rig.ModelStreamingMode` is Atomic.
   Stop on any miss.
8. **Place setting (FALL_Z).** From a fresh tree (`docs/ops/build.md` "Build the context in place": clones of
   `DalbitBuild` and `DalbitContext` in one Folder, held in `_G`, made after the sync), call
   `require(tree.DalbitContext.Build5o).settings()`. Then read back
   `workspace.FallenPartsDestroyHeight == Kit.world(0, 0, ContextPlan.FALL_Z).Y`, with both values from the tree's
   modules, not typed (`Kit.Y0` is 0, so it equals `ContextPlan.FALL_Z`, -2085 at 73b72103). If `settings()` returns
   "not written", stop and report its line: the director asks the user to set it in Workspace's Properties. Destroy
   the tree after.
9. **Locks gate.** `studio/gates/locks.luau` in Edit mode on the live Building (`_G.gateRoots` unset, or the
   Building, Context and District per gates.md). Pass: every structural part Locked and Anchored, 0 non-structural
   Locked.
10. **Joints gate, offline.** `python3 studio/gates/tests/joints_mock_test.py` from the repo root on the merged main
   (never in Studio), run in the background with a log.
11. **Backup.** Once 6 to 10 pass, delete `ServerStorage.Building_b2clubrig` (that literal path only, the standing yes
    in the turn). If any gate fails, keep it and report: the swap back is renaming it into place.
12. **No sums commit** (nothing changes). If a row differs at 6 that the director accepts, the retake commit names its
    reason the way b6f4d2de does.
13. **Report:** the merged sha, the trial diff (empty), rows equal, the Rig's hand check line by line, the
    FallenPartsDestroyHeight readback, locks and
    joints results, and the backup's deletion.

Not in this turn: the context rebuild (main's SkyCeiling F13-04 waits for the next context turn, whose expected diff
starts at b6f4d2de's context.sums and lists 49d853f6 too, already applied as a setting here), the Sound-only rebuild caveat (a full Building rebuild
rebuilds Sound with Lower/Eclipse together), Workspace.ShowNoData (a look-round step, not a build one).
