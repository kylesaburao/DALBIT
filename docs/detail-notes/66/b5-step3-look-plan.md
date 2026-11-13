# Brief 66 step 3: the test-place look in TestPlace2 (b5's plan; gust-sky directs the content)
TestPlace2 (placeId 72231162201649, port 34873, checkout k-bbq-roblox-testplace2 at b5r-64-tp2 aa7d8caa1; its Towers,
Below and Stadium are item 30's, grafted by b5's build 2; its Building is the old frame).

## 1. The combined branch `b5r-66-look` (never landed; a test branch)
Built in b5's worktree k-bbq-roblox-b5r-doors, off origin/main (which holds step 1's frame and, by then, gust-sky-1b-e):
1. `git merge` each final sha gust-sky sends, in order: gust-sky-1b-h (cb92bfd6b); gust-sky-g; gust-sky-1b-j; b6-66-step4 (sha from b6);
   g4's ECLIPSE frame-playback branch (head from g4); b7's facade branch only if b6 has built it (else the look runs without it).
2. Exclude gust-sky-g's held commit "the house lifts lose 181 and the service lift its GARDEN stop" (it lands with brief
   67): `git revert --no-edit <that sha>` on the test branch right after merging gust-sky-g.
3. One test-only commit, data only, on top: Kit.Building = the move's frame (plateX 68, plateY 134, siteX 1460.116,
   siteY 231.491, yaw -30.928 (BuildingFrame's counter-clockwise convention, so 30.928 clockwise), y0 12 (lower floor at world
   2,012)); Kit.Y0 stays 0; Kit.Arrival = Gust (exact name from gust-sky-g's Kit); Kit.Lifts.Closed = {181, GARDEN}.
   No gust-sky branch carries these values (all keep today's place). Labelled "TEST ONLY, not for
   main".
4. Conflicts: generated files (pages, numerics) are never hand-merged: take either side and regenerate once with the
   owning tool on the merged tree; source conflict hunks (expected: Kit.Lifts, where gust-sky-g edits the house Floors and adds Closed and GroundHall
   while b6 removes GUST's tower bank rows; and GUST's ground lobby) go to gust-sky (and b6) as hunks, never resolved by taste.
5. Offline checks on the merged tree: cargo check of the touched crates, the suites `which_suites origin/main` lists
   (run_suites --cache --only), and the snapshot recipe's offline parts if gust-sky names them. No land.sh, no gate commit.

## 2. Moving TestPlace2's checkout (the director's step, after clearance)
- Folder check from TestPlace2's HEAD aa7d8caa1 to `b5r-66-look`'s head (docs/ops/rojo.md "Rojo quirks" one-liner); also
  `git diff --diff-filter=D aa7d8caa1..<sha> -- default.project.json` empty. Anything printed: stop, bring it to the
  director, reshape the range (no folder may vanish). Rojo stays connected; no serve restart.
- After the move: the director's Source-size read (DalbitBuild, DalbitContext and the runtime buckets match the sha).

## 3. The build (one Opus build helper, TestPlace2 only, after the director's clearance)
Order, each with its trial diff, backups kept, labels look66_<Section>, the loose ServerStorage.Kit never used:
1. **Towers** from b6-66-step4's pages: expect GUST's sky lobby, shell and rows out and the ground core shell resized to
   the house hall; nothing else (stop on anything outside).
2. **Below**: expect no change from item 30 (stop if the plan shows units).
3. **The Building** as a sibling per docs/ops/build.md's swap recipe (per system, not Build.building), with Build.onFrame
   last on the move's frame; then **GroundHall** (`Build.GroundHall` on Kit.GroundHall; the exact call and root from implementer I's hand-back, via gust-sky): the G elevator hall,
   the spawn, the six lifts' G landing. Swap the sibling in; old Building kept as backup.
4. Gates on the turned Building: joints (studio/gates/joints.luau), locks; `Snapshot.rows(Building, false, Kit.Building)` compared with
   studio/snapshots/building.sums, listing the rows that differ (expected about 1,583, only by orientation writing:
   +-180, 0.0005 rounding, gimbal); console clean.
5. Readbacks: the Building's pivot, lower floor at world 2,012 and main at 2,032, yaw 30.928 off the world axes inside
   GUST's J storey; part counts per section; GUST's hall shows only the arrival (no gust-lobby fit-out).

## 4. The Play (one new Sonnet playtest subagent, cleared with the director first)
gust-sky's must-sees, plus the director's: (1) spawn in the G elevator hall in GUST's ground hall facing the core door;
(2) ride G to 151 and back and G to 150, the rider turning 30 degrees on G rides, doors and cars right on all three
floors, floors 181 and GARDEN never offered (the Sky Garden stop closed); (3) the storey streams in for a G spawn;
(4) walk both floors (2,012 and 2,032; fins still present); (5) the pathfinding gate on the turned building plus
spawn-to-stair from the 151 lobby; (6) one NPC party from G: seated, served, eats, leaves; (7) the stamped attributes on
the turned frame: fans and motion pivots, door swings, sizzle, sounds and music rooms, the club's pit and VIP boxes;
(8) a grill-table order landing on the table; (9) ECLIPSE's show plays (recorded only: playback through the building
frame is g4's: g4 sends its branch head for the combined branch; if merged, the Play checks the show runs in the turned
club, else it records the old-site playback); (10) a closed garden (jeongja)
refuses an order with a visible message; (11) the console error gate. No captures (the user, brief 66 answer 19: the build and the Play only, no screenshots).

## 5. Waits
The final shas of gust-sky-1b-h, gust-sky-g (implementer I), gust-sky-1b-j and b6-66-step4 (and b7's facade if built);
the director's clearance for the checkout move, the build and the Play. Helpers: at most one at a time (the build helper,
then the playtest).

## 6. Results that carry into turn 3 (the TestPlace2 build at b5r-66-look cb38cbf17, 2026-11-12)
- **The Building's expected snapshot diff** (`Snapshot.rows(Building, false, Kit.Building)` against
  studio/snapshots/building.sums, the director's call): 8,349 lines differ, all explained, in three classes: 5,449 at
  orientation +-180, 2,893 at 0.0005 position rounding and 7 at orientation rounding; plus the Spawn row removed (under
  Kit.ARRIVAL.Gust the spawn is GroundHall's). Row counts match apart from Spawn (55,964 against 55,965). The writer
  reads its diff against these classes, not against the plan's earlier estimate. Every live part equalled the frame
  applied to its identity-built twin (0 error); the 188 place-holding attributes (Pit, Vip and Room boxes included)
  carried exactly.
- **Exactly one SpawnLocation** (the director's call): TestPlace2 held a stray enabled, invisible Workspace.SpawnLocation
  at (68, -1999.75, -134.5) that no constructor makes (parked in ServerStorage as SpawnLocation_stray_look66). MOONLIGHT's
  turn checks for any stray SpawnLocation; after the build exactly one remains, GroundHall's LobbySpawn.
- **The coplanar gate on the turned frame:** the joints gate's coplanar check FAILs on 6 Glass|Mullion pairs in
  Envelope.GlassWingSouth (Mullion_201 to 231 by 6, area 0.09 each) on the turned Building and on none at the identity
  frame (offline joints_mock_test: PASS at 1eec373f7, 65 pairs at cb38cbf17). gust-sky's implementer N finds the cause
  on gust-sky-joints; no tolerance change without the user. Turn 3 needs that fix.
- **Counts:** Towers 86,668 (GUST 36,958, NEEDLE 22,547, SKY GATE 27,163; 1,176 changed chunks equal to
  SeoulGraft.plan's paths), Below unchanged (23,757), Building 54,923, GroundHall 415 (CoreG, LobbySpawn, 12 LiftDoor
  leaves; no keep-out warning), the place 373,392 parts. seoul_plan_diff.py can't decode the Rust Towers pages' Models
  rows (b6's known gap): the expected list came from git log plus SeoulGraft.plan.
- **The Play at cb38cbf17** (a Sonnet playtest, no captures): checks 1 to 4, 7, 8, 9 and 11 pass (spawn facing the
  core doors; G-151 and G-150 rides turning the rider 30 degrees, 181 and GARDEN never offered; ECLIPSE's 11 heads on
  the turned pit and the lasers on the turned rig). Check 5 FAILs (100 NoPath of 334 against gates.md's 13 of 271; the
  151 lobby to the 150 arrival and to the stair foot NoPath at radius 5) and check 6 FAILs (3 parties "no lift took
  party N", street guests walking to the old site G: Kit.Npc's lobby zones and FloorLevels). Both go to gust-sky's
  fixes, then a rebuild and a replay of 5 and 6 only (the director's bar for 5: 13 of 271 or better, every 151 lobby
  to 150 arrival and to stair foot pathable) before turn 3.
- **Check 10 is for turn 3's writer:** a closed jeongja refusing an order with a visible message can't be tested in
  TestPlace2 (its SkyGarden.JeongjaFurniture has no tablet place); MOONLIGHT's turn tests it.
