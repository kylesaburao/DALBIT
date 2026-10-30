# 6a: NPC approaches to every seat group (plan survey)

Brief 14 §2.3. This is the plan's geometry (`plans/render_plan.py`), not the navmesh. The navmesh truth
(PathfindingService in Play at the agent radii below) comes later, when b4 holds the place.

## Method

`plans/npc_approaches.py` loads a `render_plan.py`, runs its `build()` once with `target()` wrapped so each
registered target carries its caller's locals, and groups the per-side targets into seat groups: a table
(`table()`'s centre), a high-top, a cluster, a banquette run, a lounge group and so on (the name-to-locals map
is `GROUP_LOCALS` in the script). It then reuses render_plan's obstacles (`walk_obstacles`) and walk rule
unchanged: a 0.5-stud grid, flood-filled from the floor's arrival point (main: the lobby spawn (68, 138);
lower: the stair foot (82, 100)), keeping points whose exact distance to every obstacle is at least half the
agent width. A target counts as reached when one of the grid points round it (render_plan's floor/ceil corners)
is in the flood. It runs this at width 4 (AgentRadius 2) for every group, also at width 3 (radius 1.5) for UMBRA's
groups, and checks the stair route at widths 10 and 4. UMBRA targets sit 1.5 off their furniture, so at width 4 a
target's approach point moves out to 2 off (any grid point within 0.5 of the corners); every other target is
checked at its registered point. The script also runs a widest-path search over the same grid, which gives each
group's widest passable width ("widest path") and, for a blocked side, the narrowest point on its best route. A
self-check confirms the widest-path search matches render_plan's flood at every width used, and that every
target is reached at its own registered width (0 misses, as walk_report reports).

Rerun (from the repo root; about 2 s):

    python3 plans/npc_approaches.py
    python3 plans/npc_approaches.py --plan PATH/render_plan.py --label NAME   # another layout's plan

## Result (main, 6a worktree at 316a8d4)

| floor | seat groups fully reached at width 4 | UMBRA groups at width 3 | other targets at width 4 |
|---|---|---|---|
| main | 51/51 | (none on this floor) | 15/15 |
| lower | 50/59 (all 9 misses in UMBRA) | 15/15 | 38/38 |

Outside UMBRA everything is reached at width 4, and has to be: a width-4 flood contains the width-6 flood that
render_plan already requires. The useful number there is the widest path: most groups are reached only up to
width 6.0 to 6.4, so a radius-2 agent has 1 to 1.2 studs to spare per side in plan; the built navmesh (4-stud
voxels) may be tighter. Prior Play evidence: DECISIONS records the north-dining dead-end aisle at x 136 failing
at radius 3 and passing at 2.5.

"Seats" is the chairs or stools per group where the plan defines them (tables: chairs on the seated sides;
high-tops, clusters, bar lounge, cushions: one per seat target; banquettes: cocktail tables), "-" otherwise.
"Reached @4" counts seated sides (targets) reached / total for each group in the row. "Widest path" is the
widest agent that reaches the group's worst side at its registered point (capped at 12).

### Main floor (from the lobby spawn)

| seat group | zone | seats each | groups | reached @4 (sides) | widest path | centres |
|---|---|---|---|---|---|---|
| standing table | HWA main | - | 4 | 1/1 | 6.0 | 45,24; 45,36; 91,24; 91,36 |
| lounge group | HWA main | - | 2 | 1/1 | 7.0 | 23.5,52; 23.5,80 |
| south dining table | HWA main | 6 | 6 | 2/2 | 6.4 | 118,44; 118,62; 118,80; 136,44; 136,62; 136,80 |
| core-side table | HWA main | 6 | 2 | 2/2 | 6.4 | 113,155; 131,155 |
| north dining table | HWA main | 6 | 14 | 2/2 | 6.4 | x 16, 36, 56, 76, 96, 116, 136 at y 182 and 200 |
| banquette table | HWA main | 3 | 4 | 1/1 | 6.4 | 40, 60, 80, 100 at y 220.2 |
| cabana | portal | - | 3 | 1/1 | 6.0 | 181,66; 181,120; 181,174 |
| terrace grill | portal | 6 | 6 | 2/2 | 6.4 | x 162 at y 64, 84, 124, 144, 164, 184 |
| garden lounge (south) | portal | - | 1 | 1/1 | 8.0 | 165,22 |
| garden lounge (north) | portal | - | 1 | 1/1 | 8.0 | 165,218 |
| east wing table | east wing | 6 | 8 | 2/2 | 6.0 (y 40, 200), 6.4 (others) | x 220 at y 40, 58, 76, 94, 146, 164, 182, 200 |

### Lower floor (from the stair foot)

| seat group | zone | seats each | groups | reached @4 (sides) | UMBRA @3 | widest path | centres |
|---|---|---|---|---|---|---|---|
| service bar | ECLIPSE | - | 1 | 1/1 | | 6.8 | 165.1,209 |
| club VIP booth | ECLIPSE | - | 2 | 1/1 | | 6.0 | 182,101; 198,101 |
| club high-top | ECLIPSE | 2 | 5 | 2/2 | | 6.0 | 156,92; 156,106; 156,120; 218.5,89; 218.5,100 |
| club high-top | ECLIPSE | 4 | 1 | 4/4 | | 6.0 | 158,141 |
| club standing top | ECLIPSE | - | 3 | 1/1 | | 6.0 | 176,214.5; 185,214.5; 203.5,214.5 |
| club banquette | ECLIPSE | 3 / 2 / 2 / 1 | 4 | all sides | | 6.0 to 6.2 | 227.1,96; 227.1,140; 227.1,198; 155.9,187 |
| club lounge sofa group | ECLIPSE | - | 2 | 1/1 | | 6.0 | 176.5,232.5; 197.5,232.5 |
| VIP rail stools | ECLIPSE | - | 2 | 1/1 | | 6.0 | 176,116.9; 200.5,116.9 |
| speakeasy bar | UMBRA | - | 1 | 1/1 | 1/1 | 6.0 | 188,56 |
| speakeasy cluster | UMBRA | 4 | 1 | 3/4 | 4/4 | 3.2 | 164.5,28.6 |
| speakeasy cluster | UMBRA | 3 | 1 | **0/3** | 3/3 | 3.2 | 180,27.6 |
| speakeasy cluster | UMBRA | 2 | 1 | **0/2** | 2/2 | 3.0 | 192.7,28.5 |
| speakeasy cluster | UMBRA | 2 | 1 | 2/2 | 2/2 | 3.1 | 201,28.5 |
| speakeasy cluster | UMBRA | 3 | 1 | 3/3 | 3/3 | 3.3 | 165,44.5 |
| speakeasy cluster | UMBRA | 3 | 1 | 2/3 | 3/3 | 3.0 | 181,41.9 |
| speakeasy cluster | UMBRA | 4 | 1 | 3/4 | 4/4 | 3.2 | 197,44.2 |
| speakeasy cluster | UMBRA | 4 | 1 | 4/4 | 4/4 | 3.6 | 216,41 |
| speakeasy cluster | UMBRA | 3 | 1 | 3/3 | 3/3 | 3.3 | 216,58 |
| speakeasy banquette (east run) | UMBRA | 3 | 1 | 1/3 | 3/3 | 3.5 | 224.3,49.5 |
| speakeasy banquette (north run) | UMBRA | 3 | 1 | 2/3 | 3/3 | 3.6 | 224,67.3 |
| speakeasy booth | UMBRA | - | 1 | 1/1 | 1/1 | 3.0 | 160,20.5 |
| speakeasy booth | UMBRA | - | 2 | **0/1** | 1/1 | 3.0 | 176,20.5; 192,20.5 |
| private-room table | HWA lower | 4 | 10 | 2/2 | 6.0 to 6.4 | north row x 39, 61, 83, 102, 138 at y 220; west rows x 20 at y 80, 143, 159, 173, 189 |
| floor-seating cushions | HWA lower | 4 | 1 | 4/4 | | 6.4 | 20,97.6 |
| communal counter | HWA lower | - | 1 | 2/2 | | >=12 | 84,183.5 |
| glass bar stools | HWA lower | - | 1 | 1/1 | | >=12 | 54,34 |
| bar lounge group | HWA lower | 4 | 7 | 4/4 | | 6.2 | 106/124 at y 48, 66, 84; 118,156 |
| HWA open-floor table | HWA lower | 4 | 2 | 2/2 | | 6.0, 6.4 | 102,26; 137,150 |
| nook reading chairs | HWA lower | - | 1 | 1/1 | | 6.0 | 137,11.1 |
| nook bench | HWA lower | - | 1 | 1/1 | | 6.0 | 139,53 |

Every UMBRA group is reached at width 3 (15/15), through the 6-wide hidden door from HWA. The UMBRA non-seat
targets (piano bench, gramophone, library, fireplace, humidor, the speak door) are also reached at width 4.

## Blocked at width 4 (all in UMBRA; all pass at width 3)

13 seated sides in 9 groups. Each line: the side's target point, the widest agent that reaches it, and the
narrowest point on its best route with the two nearest footprints (render_plan's `speakeasy cluster` boxes,
`speakeasy booth`, `speakeasy banquette`). Gaps are about 3.4 to 4.3: the U10 aisles of 3 plus a little.

| group (centre) | side target | widest | narrowest point | between |
|---|---|---|---|---|
| cluster (164.5, 28.6) | (172.4, 28.5) | 3.2 | (162.5, 36.5) | cluster box 162.5..166.5 x 30.9..34.9 and cluster box 159.5..165.2 x 38.5..44.2, gap ~3.6 |
| cluster (180, 27.6) | (179.1, 35.5) | 3.2 | (189, 45.5) | cluster boxes 190.6..195.4 x 41.0..45.7 and 183.1..187.1 x 41.5..45.5, gap ~3.5 |
| cluster (180, 27.6) | (172.6, 20.5) | 3.2 | (172.5, 29) | cluster boxes 166.3..170.9 x 26.2..30.8 and 174.1..179.8 x 22.0..27.7, gap ~3.7 |
| cluster (180, 27.6) | (187.9, 26.3) | 3.2 | (189, 45.5) | as above, gap ~3.5 |
| cluster (192.7, 28.5) | (191.8, 36.4) | 3.2 | (189, 45.5) | as above, gap ~3.5 |
| cluster (192.7, 28.5) | (193.6, 20.6) | 3.0 | (173, 20.5) | booth 168..184 x 3..19 and cluster box 174.1..179.8 x 22.0..27.7, gap ~3.4 |
| cluster (181, 41.9) | (181.0, 35.9) | 3.2 | (189, 45.5) | cluster boxes 190.6..195.4 x 41.0..45.7 and 183.1..187.1 x 41.5..45.5, gap ~3.5 |
| cluster (197, 44.2) | (189.1, 43.3) | 3.6 | (192, 47.5) | cluster boxes 193.8..198.5 x 45.8..50.6 and 190.6..195.4 x 41.0..45.7, gap ~3.6 |
| banquette east run (224.3, 49.5) | (224.3, 41.5) | 3.6 | (224, 36.5) | banquette 225.8..237 x 34..65 and cluster box 217.9..222.1 x 38.1..42.2, gap ~4.3 |
| banquette east run (224.3, 49.5) | (224.3, 57.5) | 3.5 | (224, 55.5) | cluster box 217.9..222.3 x 55.5..59.8 and banquette 225.8..237 x 34..65, gap ~3.6 |
| banquette north run (224, 67.3) | (232.0, 67.3) | 3.6 | (224.5, 67) | banquette 211..237 x 68.8..80 and banquette 225.8..237 x 34..65, gap ~4.2 |
| booth (176, 20.5) | (176.0, 20.5) | 3.0 | (173, 20.5) | booth 168..184 x 3..19 and cluster box 174.1..179.8 x 22.0..27.7, gap ~3.4 |
| booth (192, 20.5) | (192.0, 20.5) | 3.0 | (173, 20.5) | as above, gap ~3.4 |

Two chokes gate 7 of the 13 sides: (189, 45.5) between two cluster boxes (four sides) and (173, 20.5) beside
the west booth (the two eastern booths and one cluster side); each is about 0.5 short of width 4. This is the
expected U10 outcome (README §4: UMBRA pathfinding uses radius <= 1.5), not a defect.

No seat group or side is blocked at width 4 outside UMBRA, and none is blocked at width 3 inside it.

## Stair route (main spawn to stair foot)

| leg | width 10 | width 4 | note |
|---|---|---|---|
| main: spawn (68, 138) to stair top (54, 100) | reached | reached | widest path >= 12 |
| west and east flights | fit | fit | each 12 wide |
| landing turn | fits (no margin at the flight heads) | fits | 40 wide; 10 deep at the flight heads, 12 deep between the flights (x 60..76) |
| lower: stair foot (82, 100) | fits | fits | clearance 6.00 (width 12); foot to lower lift lobby widest path >= 12 |

Neither walk grid models the flights or the landing (they span the two floors); the flight and landing figures
are the plan constants (`FLIGHT_W`, `VOID`, `LANDING_Y`, `LANDING_N`). In Play, G1 (DECISIONS) found the stair
turn fails at radius 6 and passes at radius <= 5, consistent with the plan's turn having no room above
width 10 at the flight heads.

## Other layouts

- **5c2.** Its latest commit (a18d981, local `5c2-r2`) is already on main, so the main run above is the 5c2
  layout. `origin/5c2-r2` (8579a60) is a stale push whose `render_plan.py` is 126 lines behind main; surveyed
  from a scratch copy, it differs only in HWA lower: two more west private-room tables (centres 20,48 and 20,64,
  both 2/2 at width 4) because it predates `WEST_RESTROOM_ROOM`, so 52/61 lower groups, and the same 9 UMBRA
  misses. Nothing it reports is current.
- **5c3** (b324db1, the newest layout branch, not on main; run as an extra, for b4 to take or leave). Main
  floor 69/69 groups at width 4 and 31/31 other targets. The three south dining tables at x 136, the two
  core-side tables and the lounge group at y 80 give way to dining booths (7), floor-cushion sobans (2), window
  ledges (4), a waiting lounge, a lawn game table and lobby benches (2); the north dining rows and the east wing
  gain 2-seat and 3-seat tables. All reached, widest paths 6.0 to 6.8. Lower floor 52/61 groups (the two
  extra are lobby benches) and 43/43 other targets; UMBRA and the blocked list are identical to main. The
  survey groups 5c3's new names through `GROUP_LOCALS`; recheck that map if the names change.
