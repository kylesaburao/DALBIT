# 5c3 survey: main-floor dining

This is the survey by "dining", a subagent of b2 (the 5c3 builder), made offline on 2026-10-30 in the worktree `k-bbq-roblox-5c3` (branch `5c3-layout`). I made no Studio calls and committed nothing. `plans/render_plan.py` is unchanged: every option was run on a scratch copy.

Scope:
- brief 08 §2 item 7c, the user's answer (rec): "mixed 2-, 4- and 6-seat tables, staggered rows, booths and banquettes along the glass and partitions, keeping every route width";
- item 9, window bar ledges;
- item 8, walnut service stations;
- G4 with A16/A17, the raised floor-seating platform.

I left the terrace grills alone: I found no strong reason to move them.

**Files**
- Checks: `checks-dining.txt`. It holds the baseline, a summary for every variant and combination, and the plan's full output for the recommended set.
- Crops: `crops/dining-*.png`. Magenta lines are measured clearances in studs. They are drawn automatically for every gap under about 7 between a dining piece and its neighbours (furniture, glass, columns), plus a few route widths drawn by hand.
- Diffs: `variants/dining-*.diff`. See "Assembling a set" at the end.

**The main floor is unchanged since the 5c survey.** `git diff efffa4c HEAD -- plans/render_plan.py` touches no main-floor line. The main floor still has 102 targets, all reached, and its tightest values are still 6.0 (butcher display ↔ A2) and 6.2.

## How the checks were run

- The diagnostics are reproducible with `tools/dining-diag.py RP.py [OUT.svg]`. The crops' magenta lines come from `tools/dining-annot.py RP.py SRC.svg OUT.svg x0 y0 x1 y1 [maxgap] [x0,y0,x1,y1 …]`, then `tools/crop.py`. Both read a render_plan copy given by path.

- Each variant is `dining-base.diff` plus its own diff, run as `PYTHONDONTWRITEBYTECODE=1 python3 rp.py out.svg`.
- On top of the plan's own checks, I ran two diagnostics. The plan has no check for either, and neither is proposed for the plan:
  - **Hoods under rafts.** Every hood circle (`HOOD_R` or `HOOD_R_SMALL`) must lie inside one raft rect and clear of its cut-outs. The report gives the tightest margin to a raft edge.
  - **Furniture-to-furniture gaps under 6** involving a dining piece. The plan checks walkability only by point targets (the user's 5c2 answer), so a 4.0 gap between two groups can pass unseen.
- `WALK_STEP` 0.5: a 6.0 aisle passes only when its centre line falls on a half-stud line. Every position here keeps that.

| | Baseline | Recommended set |
|---|---|---|
| Column clearance | 2079 pairs, 0 below 6 | 2277 pairs, 0 below 6 (tightest main: butcher ↔ A2 6.0, wing banquette table ↔ C1 6.2) |
| Drink rings | 320 / 0 | 320 / 0 |
| Corona | 16 / 0 | 16 / 0 |
| UMBRA spine | 12.05 | 12.05 |
| Walkability main | 102 / 102 | 124 / 124 |
| Walkability lower | 174 / 174 | 174 / 174 |
| Hoods under rafts | 34, 0 failing | 45, 0 failing (tightest margin 0.5: a north 2-top beside the raft joint) |
| Dining gaps under 6 | none | five, all by design. The west booths' backs sit flush on the kitchen pass and upstand (0.0). The hall ledges stop 1.0 short of the DJ's speaker slabs (`HWA_PIECE_GAP`) |

Every option and combination listed below passes every check. **Cross-check with the peers:** I patched the recommended dining set, then `extras-recommended.diff` and `restrooms-a.diff`. All three apply cleanly.
- Run through `dining-diag.py` (the plan's check functions, called directly), the result passes: columns 2628/0, rings 338/0, corona 16/0, spine 12.05, main 141/141, lower 181/181, hoods 45/0. The only gaps under 6 are the five by design listed below.
- Run through the plan's own `__main__`, extras' `extras_report` crashed on the core-side platform. Extras has since fixed it and re-run the stack without ledge-wing (see below).
- Extras' head planters (x 100.6–103.4, y 92–94) are clear of south dining. The numbers are in `checks-dining.txt`.

## The 2-top

The plan and the build already make it, so it needs **no new constant**:
- `table_bbox` and `grill_table` (Python) and `Furniture.tableGeometry` (Luau) all take `seats=2`.
- That gives a top `SEAT_PITCH` × `TABLE_DEPTH_SMALL` (4 × 5), with one chair on each long side. Its footprint is 4 × 10.6.
- It **keeps a grill and a hood**: `HOOD_R_SMALL` 2.0, a 4.0 hood exactly as long as the top, and the 4-top's grill (`GRILL_R`). It has the same seating response.

**Rec: grill and hood on every 2-top.** Every main-floor dining table is a grill table (README §11's hero object). The alternative was a 2-top without a grill (banchan only, with the B10 bud vase), which would read as a café table and need its own table constructor.

## Booths and banquettes

- **Booth:** a grill table with a built-in oak bench along each long side. The benches are `BANQUETTE_GAP` off the top and `BANQUETTE_DEPTH` deep, the north banquette's bench, so a booth is 15 across with a 4-top and 16 with a 6-top. Its end stands on the glass, and its open end (the "mouth", 7 or 8 wide between the bench fronts) faces the room. Booths stand back to back.
  - Each bench has a width-6 target 3 past the mouth, because both benches are reached through it.
  - The seats are bench Seats, as in the north banquette (`Fitout.banquetteSeat`).
- **Banquette:** the north banquette's pattern. The tables have chairs on the room side (`SIDES_HIGH` or `SIDES_LOW`) and a bench, `BANQUETTE_GAP` away, on the other side.

---

## Q1. South dining (the hall, east of the water)

| Option | What | Seats | Pieces | Crop |
|---|---|---|---|---|
| a, as now | 2 × 3 grid of 6-tops | 36 | 6 × 6-top | `dining-south-a.png` |
| **b (rec)** | The east column becomes three 6-seat booths on the portal glass (x 131.5–143.5, y 34–82, back to back). The west column of 6-tops stays | 36 (18 chairs, 18 bench) | 3 × 6-top, 3 × 6-seat booth | `dining-south-b.png` |
| c | The west column turned (long axis north–south, chairs facing the glass), at x 120; four 4-seat booths on the portal glass (x 135.5–143.5, y 28.5–88.5) | 34 | 3 × 6-top, 4 × 4-seat booth | `dining-south-c.png` |

Measured:
- **b:**
  - booth mouths ↔ west table ends 7.5;
  - rows 6.4 apart;
  - the last booth ↔ the cross 22.0, so the portal lane keeps far more than 12;
  - booth hood margin to the raft edge 3.1.
- **c:**
  - turned tables ↔ B1 6.0;
  - aisle to the booth mouths 9.7;
  - the southern booth's hood sits exactly on the raft's south edge (margin 0.0).

Checks:
- a: 2079/0, 102/102.
- b: 2079/0, 102/102.
- c: 2088/0, 104/104.

**Rec b.** It is "booths along the glass" with no seat loss. It keeps the rows and the raft, and the portal glass gets the booths' backs instead of bare table ends 1.5 off it.

c loses 2 seats. Its booth hood sits at the raft edge, and its west chairs face the channel kerb.

The survey's finding stands: no seventh 6-top fits here. Mixing sizes cannot add seats here; only the booths change the zone.

**Slice:** `Build.slice` builds (118, 44) and (136, 44).
- b turns (136, 44) into a booth.
- c moves both.
- Either way `vertical-slice.txt` needs a traced re-baseline, or the slice keeps reading `SOUTH_TABLE_X × SOUTH_TABLE_Y[1]`, which stay in the plan.

## Q2. Core-side dining

Extras' recommended G7 wine wall stands on the core's east face (x 92–94, y 136–162). Every option therefore keeps x ≥ 106 there, the core route's 12 off the wall.

| Option | What | Seats | Pieces | Crop |
|---|---|---|---|---|
| a, as now | two 6-tops at y 155 | 12 | 2 × 6-top | `dining-core-a.png` |
| b | One mixed row: a 2-top at x 108, a 6-top at 122, a 4-top at 138 | 12 | 1 each of 2, 6 and 4 | `dining-core-b.png` |
| c | 2 × 2 turned 4-tops at x 111.5 and 128.5, y 148 and 162 | 16 | 4 × 4-top | `dining-core-c.png` |
| **platform (rec, see Q5)** | The zone becomes the floor-seating platform | 12 cushions | 2 × 6-seat soban | `dining-platform-core.png` |

Measured:
- **b:** aisles 6.0 and 6.0; the 4-top's hood margin to the raft 1.0.
- **c:**
  - aisles 6.4 (x) and 6.0 (y);
  - north row ↔ north dining's portal-glass booths (north c) 6.0;
  - west chairs at x 106.2.

Checks:
- b: 2088/0, 104/104.
- c: 2097/0, 106/106. With north c: 2160/0, 116/116.

**Rec: the platform (Q5).** If it goes to the north glass instead, take **c**: four more seats, and a two-by-two group that reads as a room of its own. b only mixes sizes for the same 12 seats.

## Q3. North dining

| Option | What | Seats | Pieces | Crop |
|---|---|---|---|---|
| a, as now | two rows of seven 6-tops; four banquette 6-tops on the north glass | 108 | 18 × 6-top | `dining-north-a.png` |
| b | Glass booths at both ends: two 6-seat booths on the west glass (x 3–15, y 168–200, the first flush on the kitchen pass) and two on the portal glass (x 131.5–143.5, y 172–204). These replace the x 16 and x 136 columns. Each row is a 2-top at x 23.5 and five 6-tops (x 37.5–117.5). Not staggered | 112 | 10 × 6-top, 2 × 2-top, 4 × 6-seat booth, 4 banquette 6-tops | `dining-north-b.png` |
| **c (rec)** | The same booths and row 1. Row 2 is staggered half a pitch: 6-tops at x 27.5, 47.5, 67.5 and 107.5, 2-tops at 81.5 and 91.5 either side of the raft joint, and a 2-top at 121.5 | 110 | 9 × 6-top, 4 × 2-top, 4 × 6-seat booth, 4 banquette 6-tops | `dining-north-c.png` |

Measured in c:
- west booth mouths ↔ row ends 6.5;
- east booth mouths ↔ row ends 8.0 (row 2) and 8.0 (row 1);
- row 2's 2-tops either side of the joint stand exactly 6.0 apart;
- row 1 ↔ row 2 6.4 (chair line to chair line);
- row 2 ↔ A3 6.3 and ↔ B3 6.7;
- the 2-top at 81.5 has a hood margin of 0.5 to the joint.
- The kitchen pass target (21, 171) is still reached. The booth's back on the pass is a deliberate 0, so no sliver is left.

Checks:
- b: 2097/0, 106/106.
- c: 2106/0, 108/108.

**Rec c.** It is the only option that is mixed, staggered and has booths on the glass, and it adds 2 seats. It also turns the x 136 dead-end pocket (README §19, which passed only at navmesh radius 2.5) into booths with a proper aisle.

**Why the stagger uses 2-tops:** a half-pitch stagger of 6-tops lands one table's hood on the raft joint (x 84–88), so row 2 uses a pair of 2-tops there instead. Moving the joint would be a raft change to F-section geometry; I didn't propose one.

b gives 2 more seats but leaves the grid, and the user's answer asked for staggered rows.

## Q4. East wing

**Both b and c go against F9** ("Tables along the axis under one long raft", rec). Both keep the one continuous raft round C1–C3 unchanged; only the "along the axis" part changes.

| Option | What | Seats | Pieces | Crop |
|---|---|---|---|---|
| a, as now | eight 6-tops on x 220 | 48 | 8 × 6-top | `dining-wing-a.png` |
| b | A banquette on the wing's west (portal) glass: a bench at x 200.5–204.5, eight turned 6-tops at x 208.5 with chairs on the room side, broken at the sliding opening and C2. Ten 4-seat booths on the east (city) glass, x 229–237, back to back. A spine 14.7 wide on the column line | 88 (24 chairs, 64 bench) | 8 banquette 6-tops, 10 × 4-seat booth | `dining-wing-b.png` |
| **c (rec)** | The same west banquette, plus eight 2-tops down the column line (x 223.5). The east glass gets the window ledge (Q6) | 64, plus 34 ledge stools | 8 banquette 6-tops, 8 × 2-top | `dining-wing-c-ledge.png` |

Measured:
- **b:**
  - spine 14.7 between the banquette chairs and the booth mouths;
  - wing banquette table ↔ C1 6.2;
  - booth hood margin 1.0 to the raft's east edge (236).
- **c:**
  - banquette chairs ↔ 2-tops 7.2;
  - 2-tops ↔ ledge stools 6.9;
  - 2-tops 6.4 apart;
  - the way north past C2, between C2 and the first table of the north run, is 7.1. The north run starts at y 134 for that reason; from y 133 the pinch was 6.2 and the north half went unreachable once the ledge closed the east side.
- The 12-wide wing door target is reached in both.

Checks:
- b: 2187/0, 114/114.
- c: 2169/0, 110/110.
- c with the ledge: 2169/0, 112/112.

**Rec c.** It delivers item 7c (a banquette on the glass, mixed 2- and 6-tops) and item 9 together. The east glass is the main floor's longest unbroken city view, and the only run that can take a real window bar: 34 stools on two runs of 86.

b is the densest option (+40 seats) and the one to pick if the user values grill seats over the window bar. Its booths then take the east glass, and the ledges shrink to the hall's 6 stools, or 12 with the south and lounge pieces.

a keeps F9 and can still take the east-glass ledge: its table ends ↔ the stool backs measure 6.4.

## Q5. The raised floor-seating platform (G4, A16/A17)

Both options reuse 5c2's pieces and registration:
- `kind="raised"`, one riser (`WEST_PLATFORM_RISE`); the column rule applies, and walkability steps onto it;
- sobans sized as grill-table tops, with a grill and a hood hung from the raft (item 21);
- `FLOOR_CUSHION` cushions `CHAIR_GAP` off the soban;
- each soban and its cushions registered as one item, with one width-6 target per cushion side.

| Option | Where | Seats | Crop |
|---|---|---|---|
| **core (rec)** | Core-side: a platform at x 106–143.5, y 146–166 (37.5 × 20) under `CORE_RAFT`. Two 6-seat sobans at (113, 156) and (131, 156), where the tables stood | 12 (same as now) | `dining-platform-core.png` |
| north glass | North dining: a platform at x 34–106, y 212–237 in place of the banquette (**against F7**, the built-in banquette). Four 6-seat sobans at x 43–97, y 222, facing the view, with a 5.8 walk on the platform along the glass | 24 (same as the banquette) | `dining-platform-north.png` |

Measured:
- **core:**
  - x0 = the wine wall + 12 (106). If the wine wall isn't chosen, use `CORE[2] + CLEAR_PRIMARY` (104);
  - south edge ↔ the cross 10;
  - the core-side station sits 6 south of it, and north dining's portal booths 6 north of it.
- **north:** platform ↔ A3 and B3 6.0 each.

Checks:
- core: 2088/0, 102/102.
- north: 2079/0, 106/106. With north c: 2142/0, 116/116.

**Rec: core-side.** It gives the sparsest zone a reason to exist: a maru-like pavilion between the core and the portal garden, seen from the route north. It undoes no recorded decision.

The north-glass dais is the more striking view. It replaces F7's banquette, though, and its floor seats sit next to the busiest dining room.

## Q6. Window bar ledges (item 9)

**The design:**
- A walnut counter on the glass, `LEDGE_D` (1) deep: a drink and a forearm, as the leaning ledges.
- Bar stools at `STOOL_PITCH` (5), `COMMUNAL_STOOL_SET` off its front, facing the view. No grill.
- New constants: `WINDOW_LEDGE_D`, `WINDOW_LEDGE_REACH` (4.6, from the glass to the stools' backs) and `WINDOW_LEDGE_MIN` (3 stools: the shortest run kept; the one literal, with its reason).
- `ledge_runs()` cuts every run where the ledge or its stools would come within 6 of a ring column, so every run passes the column rule by construction.
- One width-6 target behind each run.

| Run | Stools | Notes | Crop |
|---|---|---|---|
| **East wing, east glass (rec)** | 34 (2 runs of 86, y 27–113 and 127–213) | With wing a or c only (b's booths take this glass). The stools' backs at x 232.4 | `dining-ledge-wing.png`, `dining-wing-c-ledge.png` |
| **Hall south glass beside the DJ (rec)** | 6 (x 36–52 and 84–100) | The stools are 12.4 from the standing tables' reach. Each run stops 1 short of a speaker slab, and 0.8 from the first channel cube. Extras agrees: it uses neither, and its stone lanterns at y 14 are clear | `dining-ledge-hall.png` |
| South dining, south glass | 3 (x 127–143) | B1 cuts the rest | `dining-ledge-south.png` |
| Lounge, west glass | 3 (y 94–113) | Between the north sofa group (6 off) and A2. Extras' zone, but my glass run | `dining-ledge-lounge.png` |

Checks:
- wing: 2097/0, 104/104.
- hall: 2097/0, 104/104.
- south: 2088/0, 103/103.
- lounge: 2088/0, 103/103.
- All four with wing a: 2169/0, 112/112.

**Rec: the east wing's east glass and the hall beside the DJ, 40 stools.** These are the two city views with room for a real counter. The south and lounge pieces are 3 stools each; they read as leftovers, so I don't recommend them.

**No curtains anywhere.**

**Not possible:**
- North dining's west glass: the rows would have to move 4.1 east, and they have 1.5 spare at the portal glass. The test failed walkability, and it left a 2.4 gap to the tables.
- North glass outside the banquette: A3 and B3 leave no run of 3 stools.

## Q7. Walnut service stations (item 8), one per dining area

Each station is `STATION_D` (`ROOM_SIDEBOARD_D` 2) deep and `STATION_L` (2 `SEAT_PITCH`, 8) long, with a width-6 target in front of it.

| Area | Position | Faces | Notes |
|---|---|---|---|
| North | x 60–68 on the core's blank north face (y 164–166) | N | 10.2 to row 1's chairs, beside the kitchen pass |
| Core-side | x 141.5–143.5, y 132–140, on the portal glass | W | 6.8 to the cross; 6 to the platform, 9.2 to today's tables |
| South | x 141.5–143.5, y 18–26, on the portal glass east of B1 | W | 8 to the first booth (b) or table (a) |
| East wing | x 200.5–202.5, y 213–221, on the portal glass at the north end | E | 8 past the banquette, 9.5 to C3 |

Checks: 2115/0, 106/106. Crop: `dining-stations.png`.

- Stations at the sliding opening by C2 fail. A station there closes the only way north past C2 once the east ledge is in (12 targets went unreachable).
- With south c, the south station must move to y 14–22, 6.5 off the booth.
- The terrace gets none, since it's outdoors. Tell me if the user counts it as a dining area.
- None is near the host desk. Extras keeps the coffee and taps (its option c would put taps at a station; that's not its rec).

---

## Seats, recommended set

| Zone | Now | Rec | Pieces (rec) |
|---|---|---|---|
| South | 36 | 36 | 3 × 6-top, 3 × 6-seat booth |
| Core-side | 12 | 12 | platform, 2 × 6-seat soban |
| North | 108 | 110 | 9 × 6-top, 4 × 2-top, 4 × 6-seat booth, 4 banquette 6-tops |
| East wing | 48 | 64 | 8 banquette 6-tops, 8 × 2-top |
| **Indoor grill seats** | **204** | **222** | 45 grill places (now 34): +22 hood and ember lights |
| Window-ledge stools | 0 | 40 | east wing 34, hall 6 |
| Terrace | 36 | 36 | unchanged |

**Budget's re-total** (`budget.md` §8): the grill seating comes to about 17,800 parts, about 555 fewer than the current layout plus a platform, because benches cost less than chairs. The 40 stools add about 1,900 parts. 5c3 at very rich comes to about 24,650 of its 42,500 headroom.

Recommended set: `north-c + south-b + platform-core + wing-c + ledge-wing + ledge-hall + stations`. The full plan output is in `checks-dining.txt`, and the overview is `crops/dining-rec-main.png` (before: `crops/dining-before-main.png`).

## Anything that doesn't work, or needs b2's hand

- **Empty tuples drop out of `Plan.luau`.** `export_luau.py`'s `numeric()` needs `len(v) > 0`, so any group left empty is missing from the export: `()` booths, benches, ledges or stations, `DINING_PLATFORM` when there's no platform. In the platform-north set, 18 dining names are absent. A Luau loop `for _, b in Plan.BOOTHS_SOUTH` would then fail on nil. Either the build nil-guards every dining loop (`Plan.X or {}`), or the exporter writes `{}` for empty tuples. The second is a one-line exporter change and the cleaner fix.
- **Extras' `extras_report` and the core-side platform: fixed by extras.** The report used to crash with `platform-core`, because its wine-wall pair found no core-side tables. Extras now measures the wine wall to any piece east of it in its band, raised floors included, and regenerated its diffs. Extras re-ran base + platform-core + north-c + south-b + wing-c + stations + ledge-hall, then extras-recommended and restrooms-a. Its results: columns 2610/0, rings 338/0, main 139/139, lower 181/181. The wine wall keeps 12.0 to the platform.

- **The build reads the old constants.** `Build.luau`'s `Tables.slice/dining/banquette/wing` read `SOUTH_TABLE_X`, `NORTH_TABLE_X`, `BANQUETTE_TABLE_X`, `WING_TABLE_Y` and friends, which is one size, one orientation, chairs both sides. The new tuples are `(cx, cy, seats, rot, sides)` with `SIDES_*` codes; the export skips booleans, so they are numbers. The build needs:
  - a loop over `DINING_*` with `sides` mapped to `{high, low}`;
  - booths and benches through the north banquette's `Fitout.banquetteSeat` and `Fitout.banquette`;
  - ledges as a counter plus bar stools (the ECLIPSE stool family) at `BAR_SEAT_Z` under a `COUNTER_Z` top;
  - the platform and sobans through 5c2's soban and cushion pieces;
  - a new walnut station piece.
- **The old constants stay in the plan.** `dining-base.diff` doesn't delete them, so the slice and the section drawing keep working. But section A–A still draws the south tables at `SOUTH_TABLE_X` and the wing at `WING_TABLE_X`, so it goes stale under any b or c option.
- **Slice:** see Q1. Any south b or c needs a traced `vertical-slice.txt` re-baseline, or the slice keeps its own old constants.
- **Seat heights:**
  - booth benches use `SEAT_Z`, like the north banquette;
  - ledge stools use `BAR_SEAT_Z` with the ledge top at `COUNTER_Z` (as the bars);
  - floor cushions use `FLOOR_CUSHION_H` on a riser, with the soban at `SOBAN_Z` (5c2).
  - Open for b2: on the main-floor platform, `HOOD_Z` is measured from the floor, so a soban's hood either keeps its height above the platform top (1 higher) or keeps the hood-to-top distance. Check what b1 did over west room 2's soban.
- **Hood margins:**
  - the north c 2-top at x 81.5 sits 0.5 from the raft joint;
  - south c's southern booth sits exactly on the raft edge (0.0);
  - every other hood has 1.0 or more.
  - I proposed no raft change. Extending `SOUTH_RAFT` south to wrap B1 would need cut-outs in the slice's south raft (`Build.slice` builds it without them), so I left it.
- **Gaps by design that the gap report lists:**
  - north b and c's west booths sit flush on the kitchen pass and upstand (0);
  - the hall ledges stop 1 from the DJ's speaker slabs.
- **A literal:** the platform's x0 106 is tied to extras' wine wall (see Q5).
- **The 2-tops** are 4 × 5. Restrooms' L2 table-number stands should be small on them.

## Peers

- **Extras** dropped its kerb planter (x 104–108) and its north-joint planter, because both broke a 6 aisle. In north c the joint is exactly a 6 aisle between two 2-tops, so nothing can stand there. My edges and the wine-wall constraint (x ≥ 106) are settled with extras.
- **Budget** has every option's counts.
- **Restrooms:** no overlap. I gave it the table counts for its numbering.

## Assembling a set

1. Apply `variants/dining-base.diff` to `plans/render_plan.py`. It adds the marked `# --- 5c3: dining ---` block before `main_plan` and replaces main_plan's dining loops and the wing loop with two marked calls. On its own it changes nothing: the SVG and checks are identical to today's.
2. Apply one diff per question. Each diff only rewrites its own constants inside the block, so they compose with plain `patch` or `git apply`. Every dining diff passes `git apply` on top of `dining-base.diff` from the worktree. I applied the recommended set and the wing-b set this way and got files byte-identical to the scratch builds, and also tested north c + platform north and north b + platform north.
3. Pick one per group:
   - south: b or c;
   - core-side: b, c or `platform-core`;
   - north: b or c;
   - platform: `platform-core` or `platform-north`, which are exclusive and both rewrite `DINING_PLATFORM`;
   - wing: b or c;
   - ledges: any of wing (not with wing b), hall, south and lounge;
   - stations.
