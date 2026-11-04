# TestPlace5 build 5: runbook

TestPlace5 only (placeId 87187194299516): `list_roblox_studios`, pick it by placeId, `get_studio_state` reads Edit.
Rojo has synced the checkout the director set. Paste each file whole as one `execute_luau` call, in this order. Every
call returns in a few seconds: builds, swaps, checks and deletes run in their own threads and report on
`ServerStorage.TP5Build5` (the marker) and in `_G.Build5oJobs`. Nothing is saved; never touch HttpService.
Don't re-run 01 mid-run: it replaces `_G.TP5` (the build folders and the recorded backups), and refuses while 05 has
recorded a backup. 05 records a backup only once its swap has moved the old root to ServerStorage.

| Step | File | Prints | Stop if |
|---|---|---|---|
| 1 | `01_fresh_tree.luau` | kit line, SeoulPlan version and chunk, each section module (class or ABSENT) and plan (empty or not), VenueNames, the live roots' counts, backups left, FallenPartsDestroyHeight | kit isn't `fresh clone ...`; VenueNames ABSENT; a module is ABSENT while its plan is non-empty (Below: both absent/empty is expected); a root x2; any backup left |
| (opt) | `06_checks.luau`, then `04` | a baseline of the current place | |
| 2 | `02_spawn_district.luau` | `district: running 0 s, N parts so far` (N can be above 0: the spawned build runs to its first yield before 02 returns) | an error |
| 3 | `04_status.luau`, repeat | `Build_district = district: running N s, M parts so far`, then `district: done in N s: <counts>` | `failed` (its text is the pcall'd error); seconds and parts stop moving across polls (the thread died: report, don't fall back to a one-call build) |
| 4 | `05_swap.luau` with `KIND = "district"` | `Swap_district: started` | an assert |
| 5 | `04`, repeat | `Swap_district_State = done`, `_Result` = the new root's Build5o.counts line and `backup ServerStorage.DalbitDistrict_Pre5o` | `failed` (`_Error`) |
| 6 | `03_spawn_seoul.luau` | `seoul: running 0 s, 0 parts so far` | an error |
| 7 | `04`, repeat | `Build_seoul` reads `0 parts so far` for the whole build (it parents the model only when whole), then `seoul: done in N s: Folder.DalbitSeoul parts ...` | `failed`; the seconds stop moving |
| 8 | `05_swap.luau` with `KIND = "seoul"` | `Swap_seoul: started` | an assert |
| 9 | `04`, repeat | `Swap_seoul_State = done`, `_Result` = DalbitSeoul's counts and `backup ServerStorage.DalbitSeoul_PreSeoul` | `failed` |
| 10 | `05b_settings.luau` | `FallenPartsDestroyHeight <y> (ContextPlan.FALL_Z <z>)` | "not written": report the value for the user |
| 11 | `06_checks.luau`, then `04` until `Checks_State = done` | `Checks_Result` (below) | see "Checks" |
| 12 | `07_delete_backups.luau`, then `04` until `Delete_State = done` | `Delete_Progress` `<backup> n/total`, then `deleted ...` | `failed`; only after the checks pass (it refuses when 06's last `Checks_Result` doesn't list a backup: run 06 after the swaps) |
| 13 | `08_cleanup.luau` | the marker's final attributes, then destroys the marker and clears `_G` | |

After step 9 (and again at the end) tell the director the user should save TestPlace5 if it is to keep the build.

## Checks (`Checks_Result`)
- Build5o.counts lines for `Workspace.DalbitDistrict` and `Workspace.DalbitSeoul`.
- Per root and per DalbitSeoul child: `parts, unanchored, structural, locks a/b`: a = structural parts not Locked or
  not Anchored, b = Locked parts that aren't structural (locks.luau's rule, chunked); the two roots end PASS or FAIL.
- `Workspace: BaseParts N, unanchored M` (Terrain counts as one BasePart).
- `LiftLobby paths (SeoulPlan.Towers.Lifts): 6`, each `found Model` or `MISSING`.
- `backups held: ...` (the two backups until 07).

Stop (keep the backups, report) on: any `locks` not `0/0` or a root FAIL; unanchored > 0 under either root; a
LiftLobby MISSING or not 6 paths; a section with 0 parts whose plan was non-empty in 01; Workspace parts out of line
with the district plus DalbitSeoul plus the rest (build 4: district 107,543, DalbitSeoul 81,297, Workspace 245,583).

## Expected warnings (console, not a stop)
- `SeoulBuild: no module SeoulBelow, so Below is left empty` and/or `SeoulPlan.Below is empty, so SeoulBelow isn't run`.
- None from District (it warns when Shophouse, Traffic or DistrictSound fails to load: that is a stop).

## Undo before step 12
A swap's backup is the old root in ServerStorage. To go back: move the new root out of Workspace and the backup back
under its live name in Workspace, in a spawned thread a chunk at a time (ask before doing it).
