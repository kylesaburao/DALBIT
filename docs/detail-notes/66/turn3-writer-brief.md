# Brief 66 turn 3: the moonlight-writer's brief (the MOONLIGHT building swap)

For one `moonlight-writer` on MOONLIGHT (placeId `104997607967276`), started by b5. Read
`.claude/agents/moonlight-writer.md` first and follow it. This brief adds the turn's scope, its expected diff and its
checks.

**Release:** TO BE FILLED BY b5: the director's release line (who, when). Without it, stop.

## 1. Scope

Turn 3 changes four things in MOONLIGHT and nothing else:
1. **The Building**, rebuilt as a sibling on the move's frame (`Kit.Building`: plate (68, 134), site (1460.116,
   231.491), yaw -30.928, y0 12), with `Build.onFrame` as the last step. The old Building is kept as the backup.
2. **GroundHall**, new: `require(DalbitBuild.Build.GroundHall).build(workspace.Dalbit)`, taken from the same fresh clone.
   It builds Model "GroundHall" with CoreG, and its rows are `Snapshot.rows(model, true, Kit.GroundHall)`.
3. **The Towers graft** (`Workspace.DalbitSeoul.Towers`, the chunk route).
4. **Below**, planned only: no change is expected.

Stadium, Roof, Site, Production, the context root, the district and the Sky Garden are not rebuilt.

On anything unexpected you stop, keep everything already applied and its backups, report, and wait for b5. This is
"Keep, resolve, resume" in the agent file: no revert and no backup swapped back.

## 2. The expected diff

Rojo syncs the landed main before you start. Rerun both lists against the landed head and compare them with the lists
below. The shas will differ after the landing; the subjects must match.

- `git log --oneline --no-merges <live-sha>..origin/main -- studio/build studio/context`
- The commits listed here plus gust-sky's lift-exit commit (to be checked: its sha and paths come from b5). Anything
  else is unexpected.

**Live shas** (`docs/builders/gust-sky.md` "Turn 1 done"; `docs/builders/b6-rust-facades.md` "Item 30 live"; b5's
studio-reader, 2026-11-12):

| Root | Live from | Source |
|---|---|---|
| Building | 11503b4aa (turn 1's building.sums) | gust-sky.md |
| Towers, Below, Stadium | a8927c925 (item 30). Their stamps read plan version 4ba9a42047eb | b6-rust-facades.md; build.md step 2 |
| Site, Roof, Production | byte-identical at item 30's turn, which makes them a8927c925. Stamps 4ba9a42047eb. Not rebuilt | b6-rust-facades.md |
| Context root, district, Sky Garden | to be checked: no live record was read. Not rebuilt | |

### 2a. On main, not yet live (before the stack)

Since 11503b4aa (the Building): 4 commits. Since a8927c925 (Towers, Below): these 4 plus 6 more, 10 in all.

| Commit | Change | Built output |
|---|---|---|
| 39f551346 | Towers pages: the detail pass's sites read from the study (GUST 37,047, NEEDLE 22,547, SKY GATE 27,163) | Towers. The commit before it landed b7's trim, whose tip f9b97bcd9 is a code-quality baseline only |
| 0ee6dd407 | Towers pages for b7's detail pass (brief 64 item 31.3) | Towers |
| 56a8f0ad7 | `BuildingFrame.setModel` | None in the Building; GroundHall uses it |
| fc283477b | Kit's runtime-only world values in plate terms (Kit.Site, crowd zones, FloorLevels, WalkFailSite) | None (runtime readers) |
| 1caccbd2c, 58843047d, a663572e3, 1a60995a7, c5baf2a4a, 2df288ffa | Step 1: the building frame, `Build.onFrame`, Snapshot in the frame, PlaceNames, tests | Live in the Building since turn 1. No change to Towers or Below |

### 2b. The stack (`git log --oneline --no-merges 063b463f4..f72f7987c -- studio/build studio/context`, 21 commits)

| Root | Commits | Built output |
|---|---|---|
| Building | 98084a39a (the switch: Kit.Building on the move's frame, Kit.Arrival Gust, Kit.Lifts.Closed { GARDEN }) | Every line is written in the new frame (the classes in section 3). The Spawn row is gone |
| Building | ff63c1913 (the spawn by Kit.Arrival) | The Building's Spawn row is gone under Gust |
| Building | 21d702a56 (the Build's boxes as centre CFrame plus size: VipBox/VipSize, PitBox/PitSize, Room<i>/RoomSize<i>, carried by OnFrame) | Attributes only, H's 12 attribute lines (gust-sky.md). Not snapshot lines; TestPlace2 carried all 188 place-holding attributes exactly |
| Building | cb6bfd526 (`ClubRig.client`), 068db775e (`MusicRooms.client`) | New script Source in the built copies. Not snapshot lines |
| Building | 8f6b344ca (Core.floor's shape options), b38ffdc1c (types) | None in the Building's core |
| GroundHall | 8f6b344ca (Build/GroundHall), ba0d768fb (Kit.GroundHall, Kit.Site, Kit.ARRIVAL, FloorLanding) | The new GroundHall root |
| Towers | 480cf8b00 (b6 step 4 pages on b7's detail pass), cd562adbd (pages with GLAZING On on the move's frame: GUST 39,425, NEEDLE 22,547, SKY GATE 27,163) | Towers |
| Towers | ca297e9b8 (TowerClearGlass in Kit.SeoulTowers.Finish) | The J facade's glass finish |
| None | d807d8e44 (Kit.Lifts.Closed), 2a48d809c and 3b61f46bf (Kit.Npc, Kit.Streets), 13bc07b49 (Kit.Joint.rounding, gate only), b6be2d105 (a comment) | None (runtime or gate) |
| None | 4f334d2b2, ee81d6c48, 3f55c6584, 31d2ae6e1, 8aca3c3e5 (tests) | None |

Below: no studio/context commit since a8927c925 touches anything outside the Towers pages, so expect a plan with no
units.

Snapshots: the stack changes nothing in `studio/snapshots`. building.sums is still the identity build's, Spawn row
included, and GroundHall has no reference file. Write the new rows (Building, and GroundHall with `Kit.GroundHall`) as
files in b5's worktree for b5 to commit. Never commit them yourself.

## 3. The Building's snapshot classes

Read the turned Building in its frame and compare it with the identity reference. The live Building at turn 1 equals
building.sums.

`Snapshot.diff` takes one frame and reads both roots in it, so it cannot compare the identity live Building with the
turned kit. Use instead `S.lines(kit, Kit.Building)` against `S.lines(liveBuilding)` with no frame, counted in Luau,
then `S.rows(kit, false, Kit.Building)` against building.sums. This is how TestPlace2's helper took the 8,349: an
identity reference of the same clone (no frame) against the kit read in Kit.Building, lines paired by path; MOONLIGHT's
live Building is that identity reference (it equals building.sums apart from Spawn).

TestPlace2's figures (`docs/detail-notes/66/b5-step3-look-plan.md` section 6) are the bar:
- 8,349 lines differ, all in these classes:
  - 5,449 at orientation ±180;
  - 2,893 at 0.0005 position rounding;
  - 7 at orientation rounding.
- The Spawn row is removed. Under Kit.ARRIVAL.Gust the spawn is GroundHall's.
- The total count is 55,964, against building.sums' 55,965.
- Every live part equals F times its identity twin.

Stop on any line outside these classes, on any count beyond them, and on any change from a main commit not on the
expected list.

## 4. The Towers graft

The section is `Workspace.DalbitSeoul.Towers`. Follow `docs/ops/build.md` "Seoul: swap only the chunks that differ",
calls 1 to 3, with label `turn3_Towers`. Against MOONLIGHT's live Towers (item 30's), the graft holds:
1. Main's pending Towers pages, not yet live: 0ee6dd407 and 39f551346 from b7's detail pass, landed with the trim whose
   tip is f9b97bcd9 (`git log --oneline a8927c925..origin/main -- 'studio/context/SeoulPlanTowers*'`). These change
   all three towers.
2. b6's step 4: GUST `lobby.0.0.0` changed and `lobby.2.0.0` (SkyFloor) removed (b6-rust-facades.md).
3. The J facade: +32 / -1 / ~9 against step 4's pages (b5's figures). TowerClearGlass comes from ca297e9b8.

Counts:

| | Parts | Source |
|---|---|---|
| Live now | 73,704 (GUST 32,625, NEEDLE 19,123, SKY GATE 21,956) | b5's studio-reader |
| Expected after the graft | 89,135 in 2,692 elements (GUST 39,425, NEEDLE 22,547, SKY GATE 27,163) | cd562adbd |

`seoul_plan_diff.py` can't decode the Rust Towers pages' Models rows. The expected list therefore comes from the git
log above plus `SeoulGraft.plan`'s paths, as in TestPlace2, where 1,176 chunks matched on step 4 alone. If you can't
derive the exact chunk list, ask b5 for it before applying. Stop on any path outside it, on `plan.refused`, or on any
gap.

## 5. Order

One section per `execute_luau` call, each with a `task.wait()` per step. Labels are `turn3_<Section>`.
1. Rojo has synced the landed main.
2. The director's Source-size read (`docs/ops/rojo.md` "Rojo quirks") matches. Wait for it.
3. **Towers:** fresh tree (call 1), kit, plan and trial diff (call 2), apply with `turn3_Towers` (call 3).
   `result.equal` must be true. Then the section's gates (build.md step 6).
4. **Below:** plan only. Expect 0 units. With 0 units, `apply` writes the stamp alone (build.md step 7). Any unit means
   stop.
5. **The Building:** the sibling `Workspace.Dalbit.Building_Kit`, built by "Build the fit-out and swap" step 2 (per
   system, zone, sizzle, props, motion, then `Build.onFrame` last). Then the comparison in section 3. Then the swap:
   the old Building goes to ServerStorage as `Building_turn3`, and `Building_Kit` is renamed `Building`.
6. **GroundHall:** section 1's call. Stop on any keep-out warning.
7. **The gates** (section 6).
8. **The readbacks** (section 6).
9. **The Play** (section 7).

Backups (`SeoulGraft_turn3_Towers`, `Building_turn3`) stay in ServerStorage until their gates pass. Delete them only
on b5's word.

## 6. Checks

1. **Spawns.** Exactly one SpawnLocation in Workspace: GroundHall's LobbySpawn. Search the whole DataModel too. The
   only other one allowed is inside `ServerStorage.Building_turn3`, the old LobbySpawn, until that backup goes. Report
   any other SpawnLocation by path. Don't delete or move it without the director's word.
2. **The part cap:** 750,000. Workspace reads about 398,551 now and should read about 414,400 after the turn (+15,431
   Towers, +415 GroundHall, -1 Spawn; b5's studio-reader).
3. **Source sizes** after the landing match: the director's read, step 2 of section 5.
4. **Joints and coplanar** on the live Building, run where `docs/ops/gates.md` "Joints and coplanar faces" says (the
   Building, offline). Expect:
   - members 3962, families 213, corner 1169, tee 661, gaps filled 1600, accepted booster tenon pairs 16;
   - coplanar 0, offenders 0.

   These are the float32 reference with Kit.Joint.rounding (13bc07b49's message; gates.md for members, corner, filled
   and tenons).
5. **Locks** on Towers (`_G.gateRoots = { section }`), on the Building, and on GroundHall.
6. **Counts:** `Build5o.counts(section)` per section against the kit's counts (unanchored 0).
7. **The console** is clean.
8. **Readbacks.** These are TestPlace2's figures, so say where MOONLIGHT's differ:
   - the frame's origin (1332.914, 12, -151.493), turned 30.928° clockwise;
   - the lower floor at Y 12, the main floor at Y 32;
   - GroundHall 415 parts;
   - the Building 54,923 parts. It reads 54,924 now; the Spawn goes.

## 7. The Play

Start a new Sonnet `playtest` subagent on MOONLIGHT, after b5 clears it. It runs checks 1 to 11 of
`docs/detail-notes/66/b5-step3-look-plan.md` section 4, with these turn 3 readings:
- Check 9 runs live in the turned club. g4's playback is on main.
- Check 10 is MOONLIGHT's own, since TestPlace2 couldn't test it: a closed jeongja refuses an order with a visible
  message.
- Check 5 is judged at the replay's bar:
  - the pathfinding gate at the NPC radius shows 0 FAIL beyond identity's 21;
  - both negative controls are ok: the main core door, and UMBRA's two doors (92140d29e).
- Check 6 is judged at the replay's bar:
  - NPC parties are seated. #51 (the banquette, GrillTable_40_229) and the dining booth (GrillTable_137.5_58) are
    accepted on the gate's evidence (the director's call): at 3b1cf3d08 the gate, walking the runtime's own
    NpcPlan.way, read the booth ok at 0.00 and #51 ok (330 ok, 3 narrow, 1 leg, 0 FAIL), and #85 and #261 were seated
    live through the same leg path at 02ae89abd. NPC parties choose tables themselves (LifeSeek, Seating.choose), so
    no seating is forced: watch for any party seated at #51 or the booth and report it with its walk;
  - no "no lift took party" line;
  - watch list, recorded and not blocking (the director's call): any "Carry job failed 3 walks" (LifeStaff; none in
    about 417 s at 3b1cf3d08 in TestPlace2), "(Gather): NoPath" (5 at 3b1cf3d08, from near plan (175, 8) on 151), and a
    dancer's NoPath on 150 (Taemin, plan (200.8, 86) to (199, 178)); the last two are post-move items;
  - leaving street guests reach Kit.Streets.HallRelease.

No captures (brief 66 answer 19).

## 8. Rules

- Never change `HttpService.HttpEnabled`, and never load code over HTTP.
- Never require the loose `ServerStorage.Kit`. Use the fresh clone's Kit.
- No save gates: never save, and never ask the user to save.
- Backups stay until their gates pass.
- Never change Palette, Finish or Lighting.
- The hand-back is ten lines at most, with the log paths: the expected diff against the trial diff, each gate's
  numbers, the readbacks, the Play's verdicts, the backups, and the console.
