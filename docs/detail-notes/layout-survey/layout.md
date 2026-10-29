# Phase 5c layout survey: table placement and the HWA lower floor

Read-only survey for BA2 (phase 5c), 2026-10-28. Nothing in the repo or the place was changed.

**Sources.** I read the working tree as it is:

- `plans/render_plan.py`, read in full. `git status` shows it clean against HEAD `efffa4c`. The fresh SVG is byte-identical to `plans/sky-junction-c3.svg`, so `plans/sky-junction-c3.png` is current.
- `studio/Workspace.README.lua` §2–§6, §8, §11, §12, §18 and §19.
- `docs/DECISIONS.md`, read in full.
- `docs/ROADMAP.md`, the 5c row.
- `docs/prompts/08-detail-refinement.md`.
- `docs/DIRECTOR-HANDOFF.md`, the 5c notes.

**How I ran the checks.**

- `render_plan.py` writes only the path given in argv[1], so I ran it as `python3 plans/render_plan.py <layout>/current.svg`. Nothing was written into the repo.
- The candidate tests ran on a scratch copy, `work/rp.py`, with bytecode off, so no `__pycache__` appeared in `plans/`.
- The harness is `work/harness.py` and `work/cand.py`. It runs `build()`, edits `OBST`/`TARGETS` in place (derived tuples are never mutated), and then runs the script's own `clearance_report()` and `walk_report()`.
- Every "passes" below means both checks at 0 failures. For the rest of this report, "0/" and "/" counts always come from those two functions.
- Bar-lounge groups were tested with **one target per seat**. That is stricter than the plan's single any-side target per group (see §6, quirk 1).

**Plan → world.** Plan (x, y, z) maps to world (x, z, −y), with world Y = plan z, origin at the plate's south-west corner, and Y0 = 0 (S1).

**Crop pixel mapping.** This applies to the sheet SVG:

- Main plan: X = 150 + 4.5x, Y = 290 + 4.5(240 − y).
- Lower plan: X = 1450 + 2.75x, Y = 250 + 2.75(240 − y).

Crops were rendered from `current.svg` through a viewBox at 5–12 px per stud with headless Chrome. PIL is not installed.

---

## 0. Shared constants (all dining zones)

**Clearance and grid**

| Constant | Value | Meaning |
|---|---|---|
| `CLEAR_PRIMARY` | 12 | primary routes |
| `CLEAR_AISLE` | 6 | aisles between furniture groups; also the table seat-side target offset (`gap = CLEAR_AISLE/2` past the chair) |
| `CLEAR_COLUMN` | 6 | furniture and room walls to any column |
| `COL_R` | 8 | ring columns, Ø16 |
| `RING` | (20, 120, 220) | columns at A/B/C × 1/2/3 |
| `CROSS` | (120, 120) | cruciform B2 column |
| `CROSS_ARM` | 16 | arms x 112–128 × y 104–136 and x 104–136 × y 112–128 |
| `CROSS_SPAN` | 32 | |
| `WALK_STEP` | 0.5 | flood-fill grid. An aisle exactly 6.0 wide passes only if its centre line falls on a 0.5 line: keep positions on the 4-stud grid (README §2) |

**Grill tables** (`table()` / `table_bbox()` / `grill_table()`)

- `SEAT_PITCH` 4: chair spacing along the long side.
- `TABLE_DEPTH` 6: the 6-seat top is 12 × 6. `TABLE_DEPTH_SMALL` 5: the 4-seat top is 8 × 5.
- `CHAIR_GAP` 0.8, `CHAIR_DEPTH` 2.0, `CHAIR_W` 2.4. The reach past the top is 2.8 on each seated side.

| Table | Unrotated footprint (x × y) | `rot=True` footprint | Footprint per seat |
|---|---|---|---|
| 6-seat | 12 × 11.6 | 11.6 × 12 | 23.2 |
| 4-seat | 8 × 10.6 | 10.6 × 8 | 21.2 |

- Every seated side registers its own width-6 target, 3 past the chair line.
- The script does **not** check the distance between two furniture items. The ≥ 6 between groups is enforced only through those reach targets.
- Heights (K1): `TABLE_TOP_Z` 2.1 underside, `TABLE_TOP_T` 0.5, `SEAT_Z` 1.2. Hoods (K4): `HOOD_R` 2.4 / `HOOD_R_SMALL` 2.0, `HOOD_Z` (8.2, 12.2).

**Seat totals today**

- Main floor: 240 grill seats on 40 tables.
- HWA lower: 32 communal + 20 bar lounge + 32 rooms = 84 seats, plus 7 glass-bar stools.

---

## 1. Main floor dining zones

### 1.1 South dining (hall, east of the water)

**Bounds.** Raft `SOUTH_RAFT` = (108, 34, 143, 94). The usable envelope is:

- x: from the east channel, `CHANNELS[1]` (100, 6, 104, 92), whose cubes span x 100.6–103.4, to the portal glass at `INT_X` 144 (registered 143.5–144.5).
- y: from the south glass at 3 to the portal-opening lane (`PORTAL_DOOR` (90, 104)).
- Column B1 (120, 20) sits inside it.

**Placement.** `SOUTH_TABLE_X` = (118, 136) × `SOUTH_TABLE_Y` = (44, 62, 80), unrotated 6-seat tables:

- 2 columns at pitch 18 × 3 rows at pitch 18.
- Long axis east–west; chairs face north and south.

**Counts.** 6 tables, 36 seats.

**Gaps** (bbox to bbox):

- Between columns: 6.0 end to end (x 124 → 130).
- Between rows: 6.4 chair back to chair back.
- East table ends to the portal glass: 1.5 (unseated ends).
- West table ends to the channel cubes: 8.6.
- Row 1 (y 44) to B1: 10.2 (west table) and 12.8 (east table).
- Row 3 (y 80) to the cross: 18.2.

**Routes and targets through the zone**

- 12 seat-side targets at y 35.2 / 52.8 / 53.2 / 70.8 / 71.2 / 88.8 on x 118 and 136.
- "portal (through the sliding opening)" (152, 97), width 12. It is reached along the lane y 85.8 → 104 (18.2) between row 3's chairs and the cross.
- "east wing (through the sliding opening)" (206, 111), width 12, is reached the same way.
- The east-channel lane: "stair void ↔ east channel cubes" 12.6.

**Binding clearances.** B1 ≥ 6. The portal lane must keep 12 (`CLEAR_PRIMARY`).

**Free space**

- The band y 3 → 38.2 south of row 1 is 35 deep, but B1 fills its middle: B1 ± 6 blocks x 106–134, y 6–34.
- An unrotated 12-long table would need x0 ≥ 134, which runs past the glass at 143.5.
- The grid search (§2.5) found **no valid position** for a 7th 6-seat table, in either orientation.
- Three rotated columns would need 3 × 11.6 + 2 × 6 = 46.8 against a 39.5 envelope. A 4th row would collide with B1 or with the portal lane.
- So the zone is at capacity in count. Only rhythm and grouping can change.
- **Slice dependency:** `Build.slice` builds the tables at `SOUTH_TABLE_X` × `SOUTH_TABLE_Y[1]` (`Build.luau` l. 76–77, 160–164). Moving row 1 or changing `SOUTH_TABLE_X` changes `studio/snapshots/vertical-slice.txt`, so the regression gate needs a reviewed re-baseline (as phase 3 did for `VENT_Z`).

Crop: `02-south-dining.png`.

### 1.2 Core-side dining (between the core and the portal, north of the centre column)

**Bounds.** Raft `CORE_RAFT` = (101, 142, 141, 168). The envelope runs from x 92 (the core's east face) to 143.5 (the glass), and from y 136 (the cross top) to about 170 (6 short of north dining's row-1 chairs at 176.2).

**Placement.** `CORE_SIDE_TABLE_X` = (113, 131), with `CORE_SIDE_TABLE_Y` = 155. These are unrotated 6-seat tables, x pitch 18.

**Counts.** 2 tables, 12 seats.

**Gaps**

- Between the two tables: 6.0 end to end.
- West end to the core: 15.0 (the 12-wide route north from "core ↔ centre column" 12.0).
- East end to the glass: 6.5.
- South chairs (149.2) to the cross: 13.2.
- North chairs (160.8) to north dining's row-1 chairs (176.2): 15.4.

**Routes and targets**

- 4 seat-side targets at y 146.2 / 163.8.
- The hall → north dining primary route runs up x 92–104 (exactly 12.0 against the cross) and on north past the west end of the tables.

**Binding clearances.** "core ↔ centre column" 12 (the clearance walk list). The cross ≥ 6.

**Free space**

- No 3rd table fits: a third column needs 48 of x against 39.5 (104 → 143.5) once the 12 lane by the core is kept.
- A second row can't reach the cross clearance: y 136 + 6 + 11.6 = 153.6.
- The search found nothing here. This zone is the sparsest of the main-floor BBQ zones by envelope (146.8 per seat). Its only levers are rotating the pair, or moving them so the empty band south of the tables (149.2 → 136) and north of them (160.8 → 176.2) is shared differently.

Crop: `03-core-side.png`.

### 1.3 North dining (two rows plus the banquette)

**Bounds.** Rafts `NORTH_RAFTS` = ((4, 172, 84, 236), (88, 172, 141, 236)), joint x 84–88 (phase 3 Q1, against rec). Raft cut-outs `RAFT_CUTOUTS` surround A3 and B3. The envelope runs from x 3 (west glass) to 143.5 (glass), and from y 168 (the kitchen pass's north edge; the core's north face is 164) to 233 (the banquette front). Columns A3 (20, 220) and B3 (120, 220) sit in it.

**Placement**

- `NORTH_TABLE_X` = (16, 36, 56, 76, 96, 116, 136) × `NORTH_TABLE_Y` = (182, 200): unrotated 6-seat tables, 7 columns at x pitch 20 × 2 rows at y pitch 18.
- Banquette: `BANQUETTE` = (34, 233, 106, 237), `BANQUETTE_DEPTH` 4, against the glass. `BANQUETTE_TABLE_X` = (40, 60, 80, 100) at `BANQUETTE_TABLE_Y` = 229.0 (`BANQUETTE[1] − BANQUETTE_GAP 1 − TABLE_DEPTH/2`). Chairs are on the room side only (`sides=(False, True)`), plus 3 bench Seats per table (phase 3, made while building).

**Counts.** 14 + 4 = 18 tables. Seats: 84 + 4 × (3 chairs + 3 bench) = 108.

**Gaps**

- Between columns: 8.0 end to end.
- Between the rows: 6.4 chair to chair (187.8 → 194.2).
- Row 1 (y 176.2) to the kitchen pass (168): 8.2. Row 1 to the core (164): 12.2.
- Row 2 (205.8) to the banquette chairs (223.2): 17.4.
- Table ends at x 142 to the glass: 1.5.
- Row 2 at x 16 to A3, and at x 116 to B3: 6.2 each (the tightest main-floor values after the butcher case).
- Banquette tables at x 40 and x 100 to A3 and B3: 6.36.

**Routes and targets**

- 32 seat-side targets: y 173.2 / 190.8 / 191.2 / 208.8 on each x, plus the banquette at y 220.2.
- "kitchen pass" (21, 171), width 6, between the pass and row 1.
- The x 136 aisle (between the rows' chair backs, closed by the portal glass) is a 6.4 dead-end pocket. Its navmesh passes only at radius ≤ 2.5 (README §19, accepted).

**Binding clearances.** A3 and B3 ≥ 6 (at 6.2 now). Banquette fixed by F7 / phase 3 #8. Hood rods must land on a raft (phase 3 Q1: "every rod lands on raft").

**Free space**

- The 17.4 band between row 2 and the banquette holds A3 and B3. Away from them (x 34–106) there is room in depth, but not for another 11.6 table plus a 6 aisle on both sides: that needs 23.6.
- The search found no valid 7th-column or 3rd-row position.
- Three rows don't fit in y 168–223.2: 3 × 11.6 + 4 × 6 = 58.8 against 55.2.
- The zone is at capacity in count. The 8.0 end gaps could be redistributed (for example, pairs of tables end to end with wider aisles between pairs) to break the grid.

Crop: `04-north-dining.png`.

### 1.4 Terrace grills (wind portal)

**Bounds.** The portal spans x 144–200. The grill strip runs from x 144.5 (portal glass) to 174 (the lawn's west edge, `LAWN_RECT` (174, 46, 188, 194)), over y 46–194. Cabanas sit at `CABANA_X` 181, `CABANA_Y` (66, 120, 174), `CABANA` 12, registered solid.

**Placement**

- `TERRACE_X` = 162 ("12 clear of the portal glass").
- `TERRACE_Y` = (64, 84, 124, 144, 164, 184): rotated 6-seat tables (long axis north–south), with a vent instead of a hood (Q19, F1).
- y pitch 20, with a 40 break (84 → 124) on the line of the sliding openings, `PORTAL_DOOR` (90, 104) and `WING_DOOR` (104, 118).

**Counts.** 6 tables, 36 seats.

**Gaps**

- Between tables: 8.0 end to end.
- West chairs (156.2) to the glass: 11.7.
- East chairs (167.8) to the lawn: 6.2.
- To the cabanas: 7.2 (the cabana face at x 175).

**Routes and targets**

- 12 seat-side targets at x 153.2 / 170.8.
- Cabana targets at (181, cy ± 9).
- "garden lounge (south)" (165, 22) and "(north)" (165, 218).
- Both width-12 opening targets: (152, 97) and (206, 111).

**Binding clearances.** The break on the openings' line (README §5). Q10: the terrace is grill tables near the interior and garden lounge further out. `VENT_Z` 3.0 and `VENT_T` 0.5 (F1).

**Free space**

- The search found a valid 6-seat position south of the first grill: centres x 155–183, y 43–47.
- Verified with the harness:
  - Adding (162, 44) or (162, 46) passes: main 1251 pairs, 0/; 104/104.
  - Adding (162, 204) passes the checks (104/104), but its bbox (156.2, 198, 167.8, 210) **touches the north bench** (`BENCH_ROWS[1]` (210, 214), x 156–184) at a gap of 0.0. The script has no furniture-to-furniture check. Drop it: the north end has no room between the y 184 grill (bbox to 190) and the bench at 210. (162, 44) and (162, 46) are clean: 8 to the south bench, 7.2 to the cabana.
  - Re-pitching to 16 with 8 grills, (48, 64, 80) + (124, 140, 156, 172, 188), passes: 106/106. But it leaves only **4.0** between table ends. The script does not catch that (§0); it is below the 6 aisle if the ends count as separate groups.
- **Slice dependency:** `TERRACE_Y[1]` and `CABANA_Y[1]` are the slice's grill and cabana (`Build.luau` l. 82–83, 99, 417–418). Prepending 44 would move the slice's grill: append instead, or re-baseline.
- The lawn between the cabanas (centres x 181–187, y 85–95 and y 139–155) is also free for a table. That would change Q10's "grills near the interior, garden further out".

Crop: `05-terrace-portal.png`.

### 1.5 East wing (glass dining pavilion)

**Bounds.** x 200 (portal/wing glass, registered 199.5–200.5) to 237 (`PLATE − GLASS_IN`), with an inner face of about 236.5. The full length is y 3–237. Raft `WING_RAFT` = (204, 4, 236, 236), with C1–C3 cut-outs (F9). Columns C1 (220, 20), C2 (220, 120) and C3 (220, 220) stand on the table axis.

**Placement.** `WING_TABLE_X` = 220, `WING_TABLE_Y` = (40, 58, 76, 94, 146, 164, 182, 200). These are unrotated 6-seat tables, one column, y pitch 18, with a 52 break around C2 and the wing door.

**Counts.** 8 tables, 48 seats.

**Gaps**

- Between tables: 6.4 chair to chair.
- West ends (214) to the glass: 13.5.
- East ends (226) to the east glass: 10.5.
- Row y 40 to C1 and row y 200 to C3: 6.2.
- Rows y 94 and y 146 to C2: 12.2.

**Routes and targets**

- 16 seat-side targets.
- "east wing (through the sliding opening)" (206, 111), width 12.

**Binding clearances.** C1–C3 ≥ 6. **F9: "Tables along the axis under one long raft".** The wing raft is continuous.

**Free space**

- The search found nothing beside the single column; 13.5 and 10.5 of side strip are left.
- **Different arrangement, verified:** two columns at x 209/229 (also 208/228 and 210/229) on the same `WING_TABLE_Y` pass: main 1314 pairs, 0/; 118/118. That is 16 tables and 96 seats.
  - The two columns leave an 8 north–south lane between them, which reaches the door region (12.2 between the top rows and C2).
  - Hoods at x 209/229 stay under `WING_RAFT` (204–236).
  - This **contradicts F9's "along the axis"**, so it is a user question.
- In envelope terms this is the sparsest main zone (162.9 per seat).

Crop: `06-east-wing.png`.

### 1.6 Non-dining neighbours (for context only)

- **Hall standing tables:** `STAND_X` (52, 84) × `STAND_Y` (24, 36), with `STAND_TOP` 4 and `STAND_REACH` 2 (F12 / phase 3 #5).
- **Lounge:** `LOUNGE_Y` (52, 80), `LOUNGE_SOFA_X` ((6, 9), (17, 20)), `LOUNGE_SOFA_HALF` 8, with the tree plinth between the groups.
- **Kitchen:** `KITCHEN` (6, 134, 36, 168).
- **Main-floor free-space search** (`search.py main g6` / `g6r`, step 2 over the whole plate):
  - Unrotated 6-seat: 248 positions survived the gap prefilter, 90 passed. Clusters: x 155–183 / y 43–47 (portal south), x 181–187 / y 85–95, x 181–183 / y 139–155 and x 181–183 / y 193–197 (on the lawn), x 37–41 / y 99–109 (hall, in front of the core), and one at x 9 / y 101.
  - Rotated 6-seat: 284 survived the prefilter, 70 passed. Clusters: x 157–179 / y 43–49, x 31–43 / y 99–109, x 181–187 / y 87–95, and one at x 181 / y 107.
  - **Neither orientation found a position inside the south, core-side, north or east-wing envelopes.** The hall positions in front of the core, west of the "stair top" target, are the arrival hall, not a dining zone.

Crop: `01-main-floor.png`.

---

## 2. HWA lower floor: communal grill, bar lounge, private rooms

### 2.1 Communal grill counter

**Exact dimensions**

- `COMMUNAL` = (44, 181, 124, 187): 80 × 6, as deep as `TABLE_DEPTH` (G4-1).
- Trench: `TRENCH_W` 2 on the centreline (y 183–185), `TRENCH_INSET` 2, so it spans x 46–122 (F19: one trench, downdraft only, nothing overhead).
- Stools: `COMMUNAL_STOOL_SET` 2.5 (counter edge to stool centre), `STOOL_HALF` 1.1 (2.2 square), `STOOL_PITCH` 5.
- `COMMUNAL_STOOLS` = `pitch_row(44, 124, 5)` = (46.5, 51.5, …, 121.5): 16 per side, at y 178.5 and 189.5.
- Registered footprint: (44, 177.4, 124, 190.6).

**Furniture.** One counter and 32 stools (README §6). Seats: 32.

**Lanes**

- South: core north face 164 → stools 177.4 = **13.4**.
- North: stools 190.6 → room fronts 204 = **13.4**.
- West end: x 36 (west-room fronts) → 44 = **8.0**. This strip is the approach to west room 4's screen door, `WEST_SCREEN_DOORS[3]` = (177, 185).
- East end: x 124 → the bar-lounge wall at 144 = 20.
- To B3: 21.4.

**Targets**

- "communal counter (south side)" (84, 170), width 12.
- "communal counter (north side)" (84, 197), width 6.
- "north private rooms (front)" (74, 198), width 12.
- "club flush door (outside)" (138, 170), width 12, east of the counter.

### 2.2 Bar lounge

**Exact dimensions**

- `LOUNGE_GROUPS` = ((108, 60), (130, 60), (108, 82), (130, 82), (118, 156)).
- Each group is a square low table (`LOUNGE_LOW_HALF` 3, so 6 × 6) with 4 walnut seat blocks (`LOUNGE_SEAT_HALF` 1.3, so 2.6 square). Seat centres are at `LOUNGE_SEAT_OFF` 5.5, so each seat sits 1.2 off the table edge.
- Group footprint: 2 × (5.5 + 1.3) = **13.6 square**.
- South field: 2 × 2 at pitch 22, so the aisles between groups are **8.4**.
- North group (118, 156), moved there by Fable re-review m2.

**Seats.** 5 × 4 = 20 (correction 6: seats on all four sides). Each table has a brass lamp (5b).

**Gaps**

- West lane: east flight (x 88, solid y 62–92) → groups at 101.2 = **13.2**. This is the 12-wide walkway round the stair (README §6).
- East groups → the bar-lounge wall (`INT_X` 144): 7.2.
- South groups' bottom (53.2) → B1's top (28): 25.2. To the south wall (5): 48.
- North row top (88.8) → the cross (104): 15.2.
- North group:
  - to the core (92): 19.2;
  - to the wall (144): 19.2, the lane that holds the flush door's parked leaf (7c-2);
  - to the communal stools: 14.6;
  - to the cross: 13.2.

**Targets**

- One target per group with 4 alternatives at 9.8 from the centre (`e + CLEAR_AISLE/2`).
- "UMBRA hidden door (outside)" (138, 30), width 12 (B1). Its width-12 route runs from the stair foot down the west lane, then east through the field south of the groups, past B1.
- "lower lift lobby" (68, 134), width 12.
- Arrival `ARRIVAL_LOWER` = (82, 100.0).

### 2.3 Private rooms

**Exact dimensions**

- North rooms: front `NORTH_ROOM_Y` 204, back the perimeter at 235 (`LOWER_WALL` (3, 5)). `ROOM_WALL` 0.8.
- `NORTH_ROOMS` = ((5, 50, 39), (50, 72, 61), (72, 94, 83), (94, 144, 102)), as (x0, x1, table x).
- Tables at `NORTH_ROOM_TABLE_Y` 220: 4-seat, unrotated, footprint 8 × 10.6.
- West rooms: front `WEST_ROOM_X` 36. `WEST_ROOMS` = ((40, 72), (72, 104), (136, 166), (166, 196)).
- Tables at `WEST_ROOM_TABLE_X` 20, rotated (long axis north–south), footprint 10.6 × 8.
- Screens: `ROOM_OPEN_INSET` 4. `SCREEN_DOOR` 8 centred on each table (2g).
  - `NORTH_SCREEN_DOORS` = ((35, 43), (57, 65), (79, 87), (98, 106)).
  - `WEST_SCREEN_DOORS` = ((52, 60), (84, 92), (147, 155), (177, 185)).

| Room | Interior (x × y) | Interior area | Column inside | Table | Per seat |
|---|---|---|---|---|---|
| N1 x 5–50 | 43.4 × 30.2 | 1311 (A3 included) | A3 (20, 220) | (39, 220): 7.0 to A3, 6.2 to its east wall | 328 |
| N2 x 50–72 | 20.4 × 30.2 | 616 | none | (61, 220): 6.2 to each side wall | 154 |
| N3 x 72–94 | 20.4 × 30.2 | 616 | none | (83, 220) | 154 |
| N4 x 94–144 | 48.4 × 30.2 | 1462 (B3 included) | B3 (120, 220) | (102, 220): 6.0 to B3, 3.2 to its west wall (2c) | 365 |
| W1 y 40–72 | 30.2 × 30.4 | 918 | none | (20, 56) | 230 |
| W2 y 72–104 | 30.2 × 30.4 | 918 | none | (20, 88) | 230 |
| W3 y 136–166 | 30.2 × 28.4 | 858 | none | (20, 151) | 214 |
| W4 y 166–196 | 30.2 × 28.4 | 858 | none | (20, 181) | 214 |

**Counts.** 8 tables, 32 seats. Each table has a hood on a ceiling rod (7b), SeatResponse (10), and a setting.

**Targets.** 16 seat-side targets. Rooms are registered as kind "room": walkable inside, walls solid, screens solid except the `SCREEN_DOOR` gap.

**Neighbours**

- "glass bar ↔ west private rooms" is exactly **6.0** (x 36 → 42, the staff route's lane).
- West of the glass bar there is no room for a 9th room: A1 ± 6 blocks x 6–34, y 6–34. The y 104–136 gap holds A2, and any room round A2 has no table position left.

### 2.4 Floor area per seat: HWA lower against the main floor

I used the same method for every zone: envelope area (walls, glass and route edges as listed above) minus the column discs (π × 8² = 201 each), divided by seats.

| Zone | Envelope | Seats | Area per seat | Footprint per seat | Pitch cell per seat |
|---|---|---|---|---|---|
| Main north dining + banquette | (3, 168, 143.5, 233) − A3, B3 | 108 | **80.8** | 23.2 | 20 × 18 / 6 = 60 |
| Main south dining | (104, 3, 143.5, 90) − B1 | 36 | **89.9** | 23.2 | 18 × 18 / 6 = 54 |
| Terrace grills | (144.5, 46, 174, 194) | 36 | **121.3** | 23.2 | 29.5 × 20 / 6 = 98 |
| Core-side | (92, 136, 143.5, 170.2) | 12 | **146.8** | 23.2 | — |
| East wing | (200.5, 3, 236.5, 237) − C1–C3 | 48 | **162.9** | 23.2 | 36 × 18 / 6 = 108 |
| HWA communal | (36, 164, 124, 204) | 32 | **110.0** | 80 × 13.2 / 32 = 33.0 | stool pitch 5 per seat |
| HWA bar lounge, south field | (94, 5, 144, 104) − B1 | 16 | **296.8** | 13.6² / 4 = 46.2 | 22 × 22 / 4 = 121 |
| HWA bar lounge, north pocket | (92, 136, 144, 164) | 4 | **364.0** | 46.2 | — |
| HWA private rooms, all 8 | interiors 7557 total | 32 | **236** (154–365 per room) | 21.2 | — |

So the communal counter is already about as dense as the main floor's dining zones. The bar lounge (about 3.7× north dining) and the private rooms (about 2.9×) are what read sparse.

### 2.5 Where more seats fit: verified candidates

Each line below was run through the script's own checks on the scratch copy. The pass counts are the script's output. Lounge seats were checked per seat.

**A. Communal counter**

Only the stool pitch and the east end change. `STOOL_PITCH` is shared with the glass bar and UMBRA bars, so this needs its own constant. Decision 2a records "16 stools a side at `STOOL_PITCH` 5", so a change goes to the user.

| Variant | Seats | Result |
|---|---|---|
| x 44–124, pitch 5 (now) | 32 | passes (1242/0, 102/102, 92/92 with per-seat lounge targets) |
| x 44–124, pitch **4** (= `SEAT_PITCH`; 1.8 between 2.2 stools) | **40** | passes, same footprint |
| x 44–128, pitch 4 | 42 | passes |
| x 44–132, pitch 4 | 44 | passes the plan as it stands, but **not as built** (see below) |
| x 44–136, pitch 4 | 46 | **fails**: "north private rooms (front)" (74, 198) is unreachable at width 12 |

**The flush door's parked leaf is missing from the plan.**

- The leaf (7c-2: x 143.6–144, y 174–182) is built but is **not registered** in `render_plan.py`'s `OBST`. Only the two bookcase leaves are.
- It overlaps the stool band (y 177.4–190.6). Past the counter's east end, the route is then 143.6 − x1:
  - x1 132 → 11.6 built;
  - x1 128 → 15.6 built.
- With the leaf registered as `solid`, x 124 and x 128 pass (1242/0, lower 92/92), and **x 132 fails** at (74, 198), width 12.
- **The safe extension is x 128: 21 a side, 42 seats.** I suggest BA2 registers that leaf in the plan, the same way `UMBRA_DOOR_LEAF` and `SPEAK_DOOR_LEAF` are registered.

- The west end can't move: its 8.0 strip is west room 4's door approach.
- A second counter can't fit: y 164–204 is exactly 13.4 + 13.2 + 13.4.
- Both lanes stay 13.4, so G4-1/G4-2 (NPC radius ≤ 5 at (74, 198)) are unchanged.

**B. Bar lounge**

- **No 6th full-size group fits** anywhere on the open HWA floor. In the grid search (`search.py lower lounge`, step 2), 359 positions survived the gap prefilter; 52 then passed the checks, all with centres at x 49–59, y 59–103. That is **under the west flight**: the walk-under lane to the glass-bar door and the staff route (README §6). No target guards that lane, so the checks can't see it. Reject those positions.
- Full-size 2 × 3 fields fail, because they cut the width-12 route to the UMBRA door (138, 30):
  - cols (108, 130) or (107, 127), rows (46, 66, 86);
  - pitch 19.6 at rows (86, 66.4, 46.8). These also lose seats, because a 6.0 aisle whose centre is off the 0.5 walk grid fails.
- **Passes: compressed groups.** `LOUNGE_SEAT_OFF` 4.6 = `LOUNGE_LOW_HALF` 3 + 0.3 + `LOUNGE_SEAT_HALF` 1.3, so each seat sits 0.3 off the table and the footprint is 11.8 square.
  - Layout: a 2 × 3 field at cols **(106, 126)** × rows **(48, 66, 84)** or (50, 68, 86), plus the north group at (118, 156) or (118, 154).
  - Result: lower 1260 pairs, 0/; 100/100, every seat checked individually.
  - That is **7 groups, 28 seats** (+8). The west lane to the east flight is 12.1; the east lane to the wall, 12.1, now carries the UMBRA route; the aisles are 6.2 and 8.2.
  - This changes the group's look (seats nearly touching the table), so it is a user question. Correction 6 (seats on all sides) still holds.
  - `LOUNGE_SEAT_OFF` is one global, so the test compressed **all seven groups, the north one too**. The real plan change would do the same unless BA2 adds a second constant for the south field.
  - The 5c2 brief now also puts an **UMBRA-door nook** (reading nook, plant display, waiting bench) round the bookcase door at (144, 27–33). That sits in the same south field, so lay the field and the nook out together.

**C. Private rooms**

All of these **conflict with correction 10 ("private rooms stay at 4 seats")**. Whether a second table counts as "4 seats per room" or "4 per table" is a user question.

| Room | Variant | Result |
|---|---|---|
| N4 | + a 4-seat table at **(138, 220)**, east of B3 | passes (1251/0, lower 94/94). Exactly **6.0** to B3; 1.2 from its east end to the wall. Its seats are reached inside the room round B3 (7.2 south of B3, 7.0 north). (136, 220) fails at 4.0 to B3. **But** 2g centres `SCREEN_DOOR` on each table, and `screen_door()` takes one table x per room (`NORTH_ROOMS` (x0, x1, table x)). A second table needs a second door or a wider gap, which is a plan-code change. The check passed with the one door at (98, 106) |
| N1 | a second table | **doesn't fit**: A3 ± 6 leaves x 34–49.2. (44, 220) rotated fails both seat sides |
| N2, N3 | a second table | **doesn't fit**: 20.4 wide. Rotated tables lose their east/west reach; two unrotated tables side by side would be 4.4 apart |
| W1–W4 | two rotated 4-seat tables each, on x 20, at y (49, 63) / (81, 95) / (144, 158) / (174, 188) (6 apart) or (48, 64) / (80, 96) / (143, 159) / (173, 189) (8 apart) | passes (1278/0, lower 100/100). Each room's centred screen door then opens onto the gap between its two tables |
| W1–W4 | one rotated 6-seat table each, at y 56 / 88 / 151 / 181 | passes (1242/0, 92/92). Also against correction 10 / §11's "lower floor 4-seat" |

**D. Everything together**

The combined set contains:

- the compressed 7-group lounge (106/126 × 48/66/84 + (118, 156));
- the communal counter to **x 128** at pitch 4;
- N4 + 1 table;
- W1–W4 with 2 tables each at the 8-apart positions;
- the flush-door leaf registered as solid.

Result: 1305 pairs, 0 below 6; main 102/102; lower **110/110**. (I first ran it with the counter to x 132 and no leaf; that also passed at 1305/0, 110/110, but see A.)

HWA seats go from 84 to **122**: communal 42, lounge 28, rooms 52 (13 tables). By the §2.4 method:

- communal: 84 per seat;
- lounge south field: 198 per seat;
- rooms: 145 per seat.

Adding the two §2.6 open-floor 4-seat tables, (137, 150) and (102, 26), also passes: 1323/0, lower 114/114. That makes **130** seats.

**E. Open-floor 4-seat grill tables in HWA lower**

`search.py lower g4 / g4r` checked whether loose 4-seat grill tables fit on the open floor. They are a design change against Q31 ("open communal grill + private rooms"); each would also need a ceiling-rod hood (7b).

Two pockets pass:

- (102, 26), west of B1;
- (137, 150), east of the north lounge group.

They pass alone, together, and on top of the compressed lounge (1278/0, lower 104/104). See §2.6.

### 2.6 Open-floor 4-seat table search (HWA lower)

Search: step 2 over x 5–144, y 5–204. Each position was tested alone against the current plan.

- **g4** (unrotated 8 × 10.6): 594 positions survived the prefilter, 255 passed.
- **g4r** (rotated 10.6 × 8): 563 survived, 197 passed.

| Cluster of valid centres | Where | Verdict |
|---|---|---|
| g4 x 41–59 / y 57–109; g4r x 39–89 / y 45–111 (n ≈ 185–189) | under the stair: the walk-under lane under the west flight and landing (headroom 9), the light-shaft base, and the arrival band y 92–116 round `ARRIVAL_LOWER` | **reject**: README §6 routes, no target guards them |
| g4 x 39 / y 111–129 | the x 36–48 lane west of the core | **reject**: staff route (x 40) |
| g4r x 95–99 / y 99; g4r x 81–85 / y 111 | arrival band in front of the lift lobby | **reject** |
| g4 **x 99–105 / y 17–35**; g4r x 107–109 / y 37 | bar-lounge south field, west of B1, beside the glass bar's east glass (x 94) | **plausible** |
| g4 **x 135–139 / y 141–157** | east of the north lounge group, against the bar-lounge wall; narrows the 19.2 lane there to about 8 | **plausible** |
| g4 x 97–101 / y 149–159 | between the core and the north lounge group: narrows the core-side 19.2 lane | possible, but it sits on the natural line from the stair foot to the communal counter |

Verified combinations, each a 4-seat table, unrotated:

| Combination | Result |
|---|---|
| current plan + (102, 26) | passes: 1251/0, lower 94/94 |
| current plan + (137, 150) | passes: 1251/0, lower 94/94 |
| current plan + both | passes: 1260/0, lower 96/96 |
| §2.5 B compressed lounge + (137, 150) + (102, 26) | passes: 1278/0, lower 104/104 |

So the bar lounge could reach 28 + 8 = 36 seats.

These are loose grill tables on HWA's open floor. They are new against **Q31** ("open communal grill + private rooms") and the bar lounge's low-table form (correction 6, README §6). Each would need a ceiling-rod hood (7b) or none. A low lounge group of the same footprint is the in-character alternative: a 4-seat lounge group at the current size is 13.6 square and does not fit those pockets, while a compressed 11.8 one has not been tested there.

---

### 2.7 UMBRA and ECLIPSE (not surveyed in depth) and the new phase split

**UMBRA** (x 146–237, y 3–80):

- `UMBRA_CLUSTERS`: 9 authored clusters, 29 seats.
- `UMBRA_BANQUETTES` with `UMBRA_BANQUETTE_TABLES`: 3 + 3 tables, 18 seats.
- `UMBRA_BOOTH_X` (152, 168, 184): 3 booths, 18 seats.
- `UMBRA_STOOLS`: 7.
- About 72 seats in all. The layout was settled with the user (U10, U16, U17), with `UMBRA_AISLE` 3 as an UMBRA-only exception. Re-arranging it reopens those decisions.

**ECLIPSE:**

- `VIP_BOOTH_X` (174, 190) on `VIP_LEDGE`.
- `SERVICE_STOOLS`: 7 at `SERVICE_STOOL_PITCH` 4.
- The rest is the pit (`DANCE` (176, 134, 214, 206)) and the DJ platform.

**The phase split.** `docs/prompts/08-detail-refinement.md` changed in the working tree during this survey, and `docs/prompts/08b-detail-catalogue.md` appeared. 5c is now three phases:

| Phase | Builder | Scope |
|---|---|---|
| 5c1 | BA2 | ECLIPSE |
| 5c2 | BA1 | HWA lower and UMBRA: this survey's §2 |
| 5c3 | BA2 | the main floor: this survey's §1 |

New floor items that compete for the space measured here:

- **ECLIPSE (5c1, §2 item 11):** a standing high-top zone and a sunken sofa lounge on the north floor, between the service-bar stools (x about 162), the pit's north rim (y 206) and the north glass (237), with C3 (220, 220) inside that band. Also a west-wall banquette alcove between the vestibule (y 156–184) and the service bar (y 194–224), and drink-ledge rings on ECLIPSE's columns.
- **HWA lower (5c2):**
  - the UMBRA-door nook, display and bench (§2 item 9);
  - E1 "denser tables … dividers, shelving";
  - A16/A17 floor seating and byeongpung screens "where they fit".
- **Main floor (5c3):**
  - G1 "mixed staggered layout";
  - restrooms by the core on both floors (a plan change near the core);
  - window bar ledges along glass runs;
  - G4, a raised floor-seating platform.

I skimmed those two files only for layout terms; this survey does not lay out any of those items.

## 3. Crops (current render, `layout/`)

| File | Zone | Plan window (x0, y0)–(x1, y1) | px per stud |
|---|---|---|---|
| `01-main-floor.png` | whole main floor | (−16, −16)–(252, 252) | 5 |
| `02-south-dining.png` | south dining | (96, 0)–(150, 110) | 12 |
| `03-core-side.png` | core-side dining | (86, 100)–(150, 180) | 12 |
| `04-north-dining.png` | north dining + banquette | (0, 160)–(150, 240) | 10 |
| `05-terrace-portal.png` | terrace grills, lawn, cabanas | (140, 0)–(204, 240) | 6 |
| `06-east-wing.png` | east wing | (194, 0)–(242, 240) | 6 |
| `07-lower-floor.png` | whole lower floor | (−4, −4)–(244, 244) | 6 |
| `08-communal-grill.png` | communal counter + north room fronts | (30, 158)–(150, 240) | 10 |
| `09-bar-lounge.png` | bar lounge (south field + north group) | (84, 0)–(150, 170) | 8 |
| `10-private-rooms-north.png` | north private rooms | (0, 196)–(150, 240) | 10 |
| `11-private-rooms-west.png` | west private rooms | (0, 30)–(56, 202) | 8 |
| `12-glass-bar.png` | glass bar (HWA, for context) | (36, 0)–(100, 58) | 12 |

The full rendered SVG is `layout/current.svg`. The crop SVGs are in `layout/work/`.

---

## 4. Current output of both checks (verbatim)

Command: `python3 plans/render_plan.py <layout>/current.svg`, run from the repo root. Unchanged since HEAD.

```
2520x1860
column clearance (min 6): 1242 pairs checked, 0 below minimum
  tightest    6.0  lower  private-room table ↔ column B3
  tightest    6.0  main   butcher display ↔ column A2
  tightest    6.2  main   east wing table ↔ column C3
  tightest    6.2  main   north dining table ↔ column A3
  tightest    6.2  main   north dining table ↔ column B3
  tightest    6.2  main   east wing table ↔ column C1
  ok   12.0 (need 12)  core ↔ centre column
  ok   12.6 (need 12)  west channel cubes ↔ stair void
  ok   12.6 (need 12)  stair void ↔ east channel cubes
  ok   24.0 (need 12)  core door ↔ stair void (landing)
  ok    8.0 (need  6)  kitchen ↔ core (service lift)
  ok   12.6 (need 12)  west channel cubes ↔ standing tables
  ok   12.6 (need 12)  standing tables ↔ east channel cubes
  ok   24.0 (need 12)  standing tables (axis lane)
  ok   12.0 (need 12)  standing tables ↔ stair void
  ok    6.0 (need  6)  kitchen west aisle
  ok    7.2 (need  6)  kitchen east aisle
  ok    7.0 (need  6)  kitchen: butcher display ↔ island
  ok    7.0 (need  6)  kitchen: island ↔ pass
  ok    8.0 (need  6)  centre column ↔ portal glass
  ok    6.0 (need  6)  glass bar ↔ west private rooms
  ok   12.0 (need 12)  stair void ↔ bar glass (walkway)
  ok   12.9 (need 12)  bar door ↔ bar stools (inside)
  ok   12.0 (need 12)  club inner door ↔ dance pit
  ok    9.0 (need  6)  dance floor ↔ DJ booth
  ok    6.8 (need  6)  VIP rail ↔ dance pit
  ok   13.9 (need 12)  service bar stools ↔ dance pit
walkability main: 102 targets from (68.0, 138), 0 unreachable
walkability lower: 77 targets from (82.0, 100.0), 0 unreachable
```

Target counts:

- Main 102 = 76 grill-table seat sides (south 12, core-side 4, north 28, banquette 4, terrace 12, wing 16) + 26 others.
- Lower 77. Each bar-lounge group counts as one any-side target.

---

## 5. Decisions that constrain re-arranging

**Clearance and checks**

- **README §4 (binding):** primary routes ≥ 12, aisles ≥ 6, furniture and room walls ≥ 6 to any column. Every seat, room, door and zone must be reachable, and both checks must keep passing.
- **Phase 2, made while building:** "Table targets per seated side". Every seated side is its own target.
- **README §2:** the 4-stud planning grid.
- **U10:** `UMBRA_AISLE` 3 is UMBRA-only. HWA lower keeps 6, even though the 5c prompt says "as UMBRA was densified".
- **G1, phase 3 pathfinding, G4-1, G4-2** (README §19): the navmesh limits are accepted.
  - Cross-floor routes: NPC radius ≤ 5.
  - The x 136 north-dining pocket: radius ≤ 2.5.
  - The four hall width-12 targets: radius ≤ 5.
  - (74, 198): radius ≤ 5, on the 13.4 lane.
  - A narrower lane would also break the plan check at 12.

**Tables and seats**

- **Q16 / correction 5 / README §11:** main-floor grill tables seat 6 (12 × 6, one grill and hood). Lower private-room tables are 8 × 5 and seat 4.
- **Correction 6:** the lower bar lounge has seats on all sides of each table.
- **Correction 10:** lower private rooms "stay at 4 seats". A3 and B3 stay as features inside rooms with sufficient margin. The clearance standard 12/6/6 comes from here.
- **2c:** north room 4's table keeps 3.2 to its west wall (unseated end).
- **2e / README §8:** squares in the drawing and the build; the grill stays round. Round tables and off-grid turns (U1, U16) are UMBRA-only. README §8 says orthogonal, on one grid, so turning main-floor or HWA tables off-axis needs the user.
- **2g:** `SCREEN_DOOR` 8, centred on each table.
- **7b:** private-room hoods hang on ceiling rods.
- **10:** SeatResponse on every room table.

**Rafts**

- **Q38 / README §3:** rafts at +44 define the main-floor dining zones.
- **Phase 3 Q1:** every hood rod lands on a raft; the north rafts keep their joint at x 84–88 (against rec).
- **Phase 3 #7:** raft cut-outs round any column inside a raft (`RAFT_CUTOUTS`). Moving tables means the rafts follow.

**Zone by zone**

- **F7 / phase 3 #8 (banquette):** the built-in oak bench against the north glass (y 233–237), its tables at cy 229, chairs on the room side only.
- **F9 (east wing):** "Tables along the axis under one long raft". The two-column wing (§1.5) contradicts it.
- **Q10 (terrace):** grill tables near the interior, garden lounge further out.
- **Q19 / F1 (terrace):** a vent along the table axis, `VENT_Z` 3.0.
- **README §5 (terrace):** the grill row breaks on the line of the sliding openings.
- **2a / F19 / G4-1 (communal):** 16 stools a side at `STOOL_PITCH` 5, one trench, nothing overhead, `COMMUNAL` 6 deep, both lanes 13.4.
- **2d (glass bar):** `BAR_DEPTH` 3, `BACK_BAR_D` 3, `BAR_END` 8, 7 stools.
- **m2 and README §6 (bar lounge):** the groups sit "around the centre column so 12-wide routes stay open to the communal counter, the private rooms and the club"; the north group sits at y 156.
- **7c-2:** the flush door's leaf is parked on the HWA wall (x 143.6–144, y 174–182) and needs 6.9 to its outside target (138, 170).
- **B1:** UMBRA's own hidden entry at x 144, y 27–33, with a width-12 outside target (138, 30). This is what blocks a third row of full-size lounge groups.
- **Q31:** the lower floor is the open communal grill plus private rooms. Loose grill tables on the HWA floor would be new.
- **README §6:** the walk-under lane under the west flight and the staff route (service lift → x 40 lane → under the stair → bar door). Neither is guarded by a target.

**Process and regression**

- **Players may climb** (phase 3, binding; README §17.6): no barriers beyond rooms and back-of-house.
- **S2 / `Build.slice`:** the slice uses `SOUTH_TABLE_X` × `SOUTH_TABLE_Y[1]`, `TERRACE_X` / `TERRACE_Y[1]` and `CABANA_Y[1]`. Changing them changes `studio/snapshots/vertical-slice.txt`, which needs a reviewed re-baseline.
- **5c gate (ROADMAP, DIRECTOR-HANDOFF):** both plan checks pass, plus captures per zone against the phase 3 and 4 cameras. No walk test or frame budget. The total-part cap is 4 × the 5b commit count (66,152, provisional). Lights that move with tables follow. In 5b the sound points come from Plan (the dining raft centres, the lounge groups).
- **D1 / D2 / D3:** subagents for surveys, gates and captures; one writer at a time to `render_plan.py`, the README and Build.

---

## 6. Check quirks to keep in mind

1. Bar-lounge groups register one target with 4 alternatives, so a packed lounge can pass while a seat is unreachable. The harness here used per-seat targets; all 20 current seats pass that way.
2. A 6.0 aisle passes only if its centre lies on the 0.5 walk grid (`WALK_STEP`). Off-grid pitches such as 19.6 fail even at 6.0.
3. The script checks furniture against columns and against reach targets, but not furniture against furniture. Gaps under 6 between unseated table ends pass silently (the terrace pitch-16 test leaves 4.0).
4. The lower flood-fill starts at `ARRIVAL_LOWER` (82, 100). The band y 92–116 between the void and the core carries the lobby target, and the walk-under lane is unguarded.
5. Not every built obstacle is registered. The flush door's parked leaf (x 143.6–144, y 174–182) is built but missing from `OBST`.

**Recommendation.** Before re-arranging, BA2 makes the script able to reject what I rejected by judgment here:

- a width-12 target for the walk-under lane under the west flight, toward `BAR_DOOR` (48, 60);
- a target for the staff route's x 40 lane;
- the flush-door leaf registered as `solid`;
- optionally, a furniture-to-furniture ≥ `CLEAR_AISLE` check for unseated ends.
