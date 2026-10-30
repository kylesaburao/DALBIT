# 5c2 layout proposals: HWA lower and UMBRA

Layout for phase 5c2 (brief 08 §2 items 3, 5, 7, 8, 9; brief 09 §1 amendment), made in the worktree
`k-bbq-roblox-5c2` on branch `5c2-layout`. `plans/render_plan.py` holds the answered set. Each
alternative was run on a scratch copy of that file with only the named constants or lines changed.

**All check numbers here are worktree checks.** The branch is rebased onto b2's 5c1 commit later, and the director
re-runs them after the rebase. Nothing in the ECLIPSE block was changed.

- `checks-recommended.txt`: the full output for the recommended set.
- `checks-options.txt`: the summary lines for each alternative. These were run before Q5 was answered, so they also print the keep-clear lane lines, which are no longer in the plan.
- Crops are rendered from each variant's SVG at 6–14 px per stud. Magenta lines are measured clearances, in studs.

## The user's answers (2026-10-29, brief 08 §2 item 18)

| Q | Answer |
|---|---|
| 1. Communal counter | c, pitch 4 to x 128, 42 seats (rec). ECLIPSE's flush door unchanged |
| 2. Bar lounge | b, 7 compact groups, 28 seats, with the full nook (rec) |
| 3. North room 4 | b, a second 4-top with its own screen gap, 8 seats (rec) |
| 4. West rooms | b, two 4-tops per room, 32 seats (rec) |
| 5. Lanes | **point targets only (against the rec** of a keep-clear check per lane) |
| 6. Open floor | a, the two 4-tops with rod hoods, 8 seats (rec) |
| 7. UMBRA sofa cluster | the armchairs at the sofa's ends, seats unchanged (rec) |

The plan holds exactly these answers. HWA lower goes from 84 to 130 dining seats.

## Checks for the recommended set (worktree)

| | Before (HEAD df8ef69) | Recommended set |
|---|---|---|
| Column clearance | 1611 pairs, 0 below 6 | 1728 pairs, 0 below 6 (tightest 6.0: N4 tables ↔ B3, open-floor table ↔ B1) |
| Drink rings | 218 pairs, 0 below 6 | 244 pairs, 0 below 6 |
| Walkability, main | 102 targets, 0 unreachable | 102 targets, 0 unreachable |
| Walkability, lower | 111 targets, 0 unreachable | 152 targets, 0 unreachable |

The lower target count rises for three reasons:
- The bar lounge now registers one target per seat rather than one any-side target per group.
- Every new table side, the nook and the bench has its own target.
- The walk-under lane and the staff route have one point target each.

## HWA lower seats

| Area | Before | Recommended |
|---|---|---|
| Communal counter | 32 | 42 |
| Bar lounge | 20 (5 groups) | 28 (7 groups) |
| Private rooms | 32 (8 tables) | 52 (13 tables: north 20, west 32) |
| Open-floor grill tables | 0 | 8 (2 tables) |
| **Dining seats** | **84** | **130** |

Not counted above:
- The glass bar's 7 stools, unchanged.
- The nook's 2 armchairs and 3-seat bench (waiting, not dining).

After item 21 (below), the private rooms seat 48 at 12 tables plus 4 on floor cushions: still 130 dining seats.

## Item 21: the user's answers (2026-10-29, brief 08 §2 item 21)

| Q | Answer |
|---|---|
| 1. Communal duct | Keep the shallow duct over the trench, with the louvres and all 7 trench downlights in its underside, as prototyped. Make it as shallow as possible (**against rec**). F19 is amended; b1 files that in DECISIONS |
| 2. Onggi glaze | Finish `Onggi`: a dark brown glaze composed of existing Palette colours (rec) |
| 3. Floor seating (A16) | One west room's second table becomes a raised platform (bangseok, ondol style) with a low soban and about 4 floor cushions (**against rec**, which was to drop A16) |

### The room: west room 2 (y 72–104)

The platform takes the room's second table place, the north half. Measured in `render_plan.py`:

| Room | Depth | Platform length; soban end margins | Door to stair foot | Door to bar door | Staff route (x 40) | Platform half backs onto | Front faces |
|---|---|---|---|---|---|---|---|
| 1 (y 40–72) | 32 | 11.2; 1.6 | 63.7 | 24.1 | along its whole front | room 2 | the glass bar enclosure (6 away) and the walk-under lane's start at the bar door |
| **2 (y 72–104)** | **32** | **11.2; 1.6** | **47.5** | **51.3** | along its whole front | **the A2 pocket's dead end (the aging cabinet's wall)** | the stair hall: the walk-under lane is 18 east of the screen |
| 3 (y 136–166) | 30 | 10.2; 1.1 | 68.7 | 112.4 | along its whole front, 35 from the lift door | room 4, and the staff route's corner 4.7 off its north-east corner | the core's blank west face, across the 8-wide staff lane |
| 4 (y 166–196) | 30 | 10.2; 1.1 | 93.2 | 142.1 | 4.7 of its front | the gap to the north rooms | the communal counter's west end, 8 away (first stool at x 46) |

**Why room 2.**
- Its platform half is the quietest second half. It backs onto the A2 pocket, a dead end with no seats.
  - Room 3's backs onto room 4 and the corner where every plate from the service lift turns.
  - Room 4 sits beside the 42-stool counter and its ember trench.
  - Room 1 sits at the bar door, where the walk-under lane starts.
- Room 2 is one of the two deeper rooms. That leaves 1.6 at each end of the soban, against 1.1 in rooms 3 and 4. The difference is small and isn't the deciding reason.
- **The cost:** room 2's screen faces the stair hall. It is the room nearest the stair foot (47.5), and the walk-under lane passes 18 east of its front. The glowing screen and the floor strip inside it stand between the hall and the platform. Room 3's front faces only the staff lane, which is the quieter frontage, but every staff trip to rooms 1–2 and the bar passes it. Room 3 would have been my second choice.
- The sideboard and the byeongpung fit in every room. In room 2:
  - the sideboard stays at y 85–91, 1.0 off the platform's step edge;
  - the byeongpung behind the soban stands on the platform, 8.3 from the west cushions.

### What changed in `render_plan.py`

- `WEST_PLATFORM_ROOM = 1` (0-based: west room 2; Luau room `i + 1`). `WEST_ROOM_TABLES` now lists each room's grill tables, `(80,)` for room 2, whose first table stays. The table places are the private `_west_slots`, which is not exported.
- `WEST_PLATFORM_RISE = STAIR_RISER` (1): one 1-stud riser, as the VIP ledge.
- `WEST_PLATFORM = (5, 92, 29.2, 103.2)`, 24.2 × 11.2:
  - It runs from the back wall, and from where the replaced table ended (so the 8 aisle to the first table stays, on the screen door at y 84–92), to the room's far wall.
  - A 6-wide floor strip is left inside the screen, where shoes come off.
- `WEST_SOBAN = (17.5, 93.6, 22.5, 101.6)`: a 4-seat grill table's top, long axis y, on `WEST_ROOM_TABLE_X`, centred on the platform.
- `SOBAN_Z = FLOOR_CUSHION_H + TABLE_TOP_Z − SEAT_Z` = 1.4: the top's underside above the platform. The top sits as far above the cushion as a table top above a chair seat.
- `FLOOR_CUSHION = CHAIR_W` (2.4, square). `FLOOR_CUSHION_H = 0.5` is the floor seat's one literal; the soban's height follows from it.
- `WEST_PLATFORM_CUSHIONS`: (15.5, 95.6), (15.5, 99.6), (24.5, 95.6), (24.5, 99.6). There are two on each long side, `CHAIR_GAP` off the soban and a `SEAT_PITCH` apart.
- `BYEONGPUNG`: room 2's second screen follows the soban (y 93.6–101.6). There are still 8.
- **Registration.** The platform is registered with a new kind, `"raised"`:
  - the column rule applies to it;
  - `walk_obstacles` skips it as it skips rooms, because one riser is walked onto.
  - The soban and its cushions are one `item`.
  - Each cushion has its own width-6 target, 3 off its outer face (`CLEAR_AISLE / 2`), as `table()` gives each seated side.
- Drawn on the lower plan.

Measured (crop `a1-west-room-2-platform.png`, magenta):
- platform ↔ first table: 8.0;
- platform ↔ screen: 6.0;
- sideboard ↔ platform: 1.0;
- soban ↔ step edge and soban ↔ far wall: 1.6 each;
- west cushions ↔ byeongpung: 8.3;
- east cushions ↔ the platform's edge: 3.5.

The platform is flush on the back and far walls. The dots in the crop are the cushion targets.

**Checks (worktree; full output in `checks-item21.txt`):**

| | Before (extras, 5c2-layout bddbcb8) | With the platform |
|---|---|---|
| Column clearance | 2070 pairs, 0 below 6 | 2079, 0 (the platform is a new footprint; the soban's replaces the table's). Tightest still 6.0 |
| Drink rings | 320 pairs, 0 below 6 | 320, 0 |
| UMBRA spine | 12.05 | 12.05 |
| Walkability, main | 102, 0 unreachable | 102, 0 |
| Walkability, lower | 172, 0 unreachable | 174, 0 (−2 for the table's sides, +4 for the cushions) |

**Seats.** HWA lower stays at 130. West rooms: 32 at tables becomes 28 at tables plus 4 on floor cushions. HWA lower: 126 at grill tables plus 4 on the floor.

**Answered (the user, 2026-10-29, item 21, rec):** the soban gets a grill, with a hood on a rod from the ceiling, its hood and ember lights, and the seating response, like every other HWA table. So no downlight is needed over the platform (`HWA_DOWN_SEATING` leaves the private rooms to their hoods). The sheet still draws the soban without a grill. The grill changes no footprint or check, so the sheet's drawing is updated at the 5c2 build.

## Proposals

### 1. Communal counter: stool pitch and east end (amendment; DECISIONS 2a)

**What changes.** A new `COMMUNAL_STOOL_PITCH = SEAT_PITCH` (4). The shared `STOOL_PITCH` (5) is unchanged for the glass and UMBRA bars. `COMMUNAL`'s east end moves from 124 to 128. The trench follows the counter.

**The parked flush-door leaf.** The survey's missing leaf is now in the plan: `CLUB_DOOR_LEAF`, registered solid by 5c1. It parks north of the door at x 143.6–144, y 174–182, inside the stool band. That leaf is what caps the east end:
- At 128, the counter's end is 15.6 from the leaf.
- At 132, "north private rooms (front)" (74, 198) is unreachable at 12.

Both lanes stay 13.4, as G4-1/G4-2 require.

| Option | Seats | Worktree checks | Crop |
|---|---|---|---|
| a. As built: x 44–124, pitch 5 | 32 | 1728/0; lower 152/0 | `q1a-communal-as-built-32.png` |
| b. Pitch 4 on x 44–124 | 40 | 1728/0; lower 152/0 | `q1b-communal-pitch4-40.png` |
| **c. Pitch 4, to x 128 (rec)** | **42** | 1728/0; lower 152/0 | `q1c-communal-pitch4-x128-42.png` |
| d. To x 132 with the leaf re-hinged to park south (ECLIPSE change, not made) | 44 | passes on a scratch copy: 1728/0; 152/0. The leaf would then cover b2's plaque (`CLUB_DOOR_PLAQUE`) | `q1d-communal-x132-leaf-south-44-NOT-PROPOSED.png` |

At pitch 4 the stools (2.2 square) stand 1.8 apart.

### 2. Bar lounge: 7 groups, laid out with the UMBRA-door nook (amendment; item 9)

**What changes.**
- `LOUNGE_GROUPS` becomes a 2 × 3 field, at columns (106, 124) × rows (48, 66, 84), plus the north group (118, 156).
- `LOUNGE_SEAT_OFF` = `LOUNGE_LOW_HALF + CLUB_CHAIR_GAP + LOUNGE_SEAT_HALF` (4.6). It was 5.5. Each seat now sits 0.3 off its low table, and a group is 11.8 square instead of 13.6.
- The nook goes in as item 9 describes it:
  - `NOOK_DISPLAYS`: a glass case north of the door and a plant group south of it, 2 deep, 2 from each jamb.
  - `NOOK_RUG`: in front of the door. It is walkable and not registered.
  - `NOOK_READING`: two armchairs facing a side table, in the corner south of the plants.
  - `NOOK_BENCH`: a 3-seat waiting bench, 2 deep, on the wall north of the case.

**Why the columns are at 106/124, not the survey's 106/126.** The glass case on the wall north of the door takes 2 of the old 12.1 east lane. The UMBRA door's width-12 route now runs between the field (east edge 129.9) and the case and bench (x 142): 12.1. With the columns at 126 that lane is 10.1, and the door's outside target fails (`q2x-…-FAILS.png`).

A full-size 2 × 3 field doesn't fit with the nook either way:
- In the east lane, the field's east edge would be 133.8.
- In the south band, the field's south-west corner pinches the turn at the glass bar's north-east corner to 7.5.

The aisles are 6.2, between the columns and between the rows. The west lane to the east flight is 12.1.

| Option | Lounge seats | Worktree checks | Crop |
|---|---|---|---|
| a. 5 full-size groups as built, nook added (bench moved to y 64–76, between the east groups' seats) | 20 | 1710/0; lower 144/0 | `q2a-bar-lounge-5-groups-20.png` |
| **b. 7 compressed groups + nook (rec)** | **28** | 1728/0; lower 152/0 | `q2b-bar-lounge-7-compressed-28.png` |

Measured in (a): west lane 13.2, aisles 8.4, east groups to the wall 7.2.

### 3. North room 4: a second table (amendment; correction 10)

**What changes.**
- `NORTH_ROOM_EXTRA_TABLES`: a second 4-seat table at x 138 in the room holding B3, its west end 6.0 from B3 (`RING[1] + COL_R + CLEAR_COLUMN + SEAT_PITCH`). Its east end is 1.2 from the wall, an unseated end like 2c's 3.2.
- `NORTH_EXTRA_SCREEN_DOORS`: a second 8-wide walk-in gap (132–140), centred on that table, as 2g centres the first.

Its seats are reached inside the room, round B3.

| Option | N4 seats | Worktree checks | Crop |
|---|---|---|---|
| a. One table (as built) | 4 | 1719/0; lower 150/0 | `q3a-north-room-4-one-table.png` |
| **b. Two tables (rec)** | **8** | 1728/0; lower 152/0 | `q3b-north-room-4-two-tables.png` |

N1 (with A3), N2 and N3 have no room for a second table (survey §2.5 C).

### 4. West rooms: rotated 4-tops (amendment; correction 10, README section 11)

**What changes.** `WEST_ROOM_TABLES` gives two 4-seat tables per west room, long axis y, either side of the room's centred screen door, at `WEST_ROOM_TABLE_X`. Their unseated ends are `WEST_ROOM_TABLE_GAP` 8 apart: an aisle rounded up to the 4-grid.

Measured in each room:
- Seat sides to the back wall: 9.7.
- Seat sides to the screen: 9.9.
- Table ends to the side walls: 2.2–3.2.

| Option | West seats | Worktree checks | Crop |
|---|---|---|---|
| a. One 4-top per room (as built) | 16 | 1692/0; lower 144/0 | `q4a-west-rooms-one-4top.png` |
| **b. Two 4-tops per room (rec)** | **32** | 1728/0; lower 152/0 | `q4b-west-rooms-two-4tops.png` |
| c. One rotated 6-top per room | 24 | 1692/0; lower 144/0 | `q4c-west-rooms-one-6top.png` |

Item 21 later turned room 2's second table into the floor-seating platform (above).

### 5. Lanes the checks didn't guard (amendment; survey §6)

**What changes.** Two point targets, each also in `Plan.TARGETS` for the Play-mode gate:
- "walk-under lane (west flight)", at 12, at the middle vertex of `WALK_UNDER_LANE`: the glass bar door north under the west flight, then east to the stair foot.
- "staff route (west lane)", at 6, at the middle vertex of `STAFF_ROUTE`: service lift → x 40 lane → bar door. The drawn staff route comes from this constant.

**Answer: against the rec.** The user chose point targets only. I had recommended a keep-clear check along each lane (walk-under 12, the stair walkway round the stair 12, staff route 6). In my test, a 4-top placed at (54, 75) under the flight, or at (40, 120) on the staff lane, left every target reachable while the lane check flagged it. With point targets only, furniture placed in a lane between the target points is left to judgment.

### 6. Item 7's open-floor grill tables, and where they fit

**What changes.** `HWA_OPEN_TABLES`: two 4-seat grill tables, each with a hood on a ceiling rod (7b).
- **(102, 26), west of B1.** 6.0 to B1, 4.0 from its west end to the glass bar, 10.8 from its north seats to the lounge field. Crop: `q6a-open-table-west-of-B1.png`.
- **(137, 150), in the north pocket.** 9.1 to the north lounge group, 3.0 from its east end to the wall, 22.1 to the communal stools. Crop: `q6b-open-table-north-pocket.png`.

**Nothing else fits.** I ran a grid search (step 2) for 4- and 6-seat tables, both orientations, over all of HWA lower, on top of the recommended set with the lanes guarded:
- 6-seat tables: no valid position.
- Unrotated 4-tops: no valid position.
- Rotated 4-tops: only (66, 56), under the stair landing at the light-shaft base, where no hood can hang. Rejected.
- Booths (16 square U) have no room.

The communal band (y 164–204) is exactly lane, counter, lane, so item 7's "around the communal grill" comes down to these two pockets.

Without the two tables: 1710/0; lower 148/0. With them (rec): 1728/0; 152/0.

### 7. UMBRA's overlapping seats (brief 08, 5c2; HANDOFF open item; fix decided)

**Measured in plan.**
- Only the sofa cluster (`UMBRA_CLUSTERS[5]`, `club_seats(0)`) overlaps: the sofa and each armchair by 2.18.
- The 4-chair clusters touch at 0.10 corner gaps by construction (`CLUB_CHAIR_OFF − 2·CLUB_CHAIR_HALF` round a 90° step). The twisted ones are 0.13–0.43 apart.

**The fix.** `club_seats(0)` now puts the armchairs at the sofa's ends, east and west, facing the table: 0.10 from the sofa, like the 4-chair clusters. The seats stay 4. The checks are unchanged (1728/0; lower 152/0; the cluster targets still reach at width 3); the checks don't see seat-on-seat overlap.

| | Crop |
|---|---|
| Before | `q7a-umbra-sofa-cluster-before.png` |
| After (rec) | `q7b-umbra-sofa-cluster-fixed.png` |

## Whole floor

| | Crop |
|---|---|
| Before | `00-hwa-lower-before.png` |
| Recommended set | `00-hwa-lower-recommended.png` |

## For the 5c2 build (not done here)

- **Export.** `export_luau.py` was not run, so Plan.luau doesn't have the new constants yet.
- **Build changes needed:**
  - West rooms: read `WEST_ROOM_TABLES`. Build.luau derives the tables from `WEST_ROOM_TABLE_X` and the room centres today. Build room 2's floor-seating platform from `WEST_PLATFORM*`, `WEST_SOBAN`, `SOBAN_Z` and `FLOOR_CUSHION*` (item 21).
  - North rooms: build `NORTH_ROOM_EXTRA_TABLES` with their screen gaps (`NORTH_EXTRA_SCREEN_DOORS`).
  - Build `HWA_OPEN_TABLES` with rod hoods.
  - Build the nook pieces.
  - The bar lounge's sound points come from `LOUNGE_GROUPS` (5b), so there will be 7 of them.
- **Not placed yet.** Room for sideboards is left along each private room's back wall: 4.7 from the seat targets for a 2-deep sideboard. Item 5's hidden downlights also follow the answered layout.
- **The sheet.** `plans/sky-junction-c3.svg/png` are re-rendered here but will conflict with b2's on the rebase. Regenerate them after it.

## Hidden ceiling downlights in HWA lower (brief 08 §2 item 5)

**Positions** (`render_plan.py`, derived from the answered layout and drawn on the sheet's lower plan). Crop: `d1-hwa-lower-downlights.png`.

`HWA_DOWN_SEATING`, 16 lights:
- 7 along the communal counter's centreline, `HWA_DOWN_PITCH` 12 apart (one per three stools a side).
- 7 over the bar-lounge groups' tables (`LOUNGE_GROUPS`).
- 2 over the open-floor tables' east ends, `SEAT_PITCH` off each table's hood.

`HWA_DOWN_WALK`, 10 lights, on the walkways' centrelines:
- the stair foot;
- 2 east of the stair and 2 along the glass bar, a slate tile (`LOWER_TILE`) apart;
- the lane between the core and the centre column, and north of it;
- before the flush door;
- over the UMBRA-door rug;
- by the nook's bench.

No downlights go over the private rooms, which have their hoods and coves, or under the stair.

**Proposed Kit.Light entries.** I have not added them, because b2 is editing Kit.luau.

```lua
-- HWA lower's hidden downlights: a lit disc recessed up into a black ring flush with the ceiling, so no fixture
-- shows. From Z_LOWER_CEIL (16) a Range of 20 reaches the floor with margin, and the 60 deg cone pools about 9
-- in radius on the floor (16 x tan 30): one lounge group, or 12 of the counter. A third of a hood's brightness,
-- so the hoods, the trench and the lamps stay the brightest points: pools in the dark, readable between them.
-- Shadows on, so the pools cut round guests and furniture.
HwaDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 1, Range = 20, Angle = 60 },
-- the walkways' downlights: half as bright, and no shadows (no furniture under them)
HwaWalkDown = { class = "SurfaceLight", Face = Enum.NormalId.Bottom, Brightness = 0.5, Range = 20, Angle = 60,
	Shadows = false },
```

**Count.**
- 26 lights: 16 shadowed (`HwaDown`) and 10 not (`HwaWalkDown`).
- Against README section 9's 201 lights / 180 shadowed: 227 / 196, before whatever 5c1 adds.
- With b2's corona at 187 shadowed, the total is 203.
- If the F9 check finds that heavy, set `HwaDown`'s shadows off: the walkway class already has none.

**To confirm.** The 7 communal lights sit over the counter's centreline, so over the trench. F19's "nothing overhead" ruled out a hood or canopy; a light recessed into the ceiling is not a fixture there. If that reading is wrong, the row moves over the two stool lines: 14 lights, at the same pitch.

## Extras (furniture-design.md §3.6, §3.7 sideboards, §4, §7)

The extras are placed in `plans/render_plan.py`. Each floor-standing piece is registered with `reg`. Each display piece, shelf run and sideboard, and every new UMBRA piece, has an approach target. `export_luau.py` was not run. The sheet is re-rendered.

**Checks for the committed set (worktree)** (`checks-extras.txt`):

| | Before (5c2-layout e879daa) | With the extras |
|---|---|---|
| Column clearance | 1728 pairs, 0 below 6 | 2070 pairs, 0 below 6 (tightest 6.0: the nook screen ↔ B1, with the four 6.0 pairs from before) |
| Drink rings | 244 pairs, 0 below 6 | 320 pairs, 0 below 6 |
| UMBRA spine (new) | 13.55 (wall ↔ cluster 5) | 12.05 (library ↔ cluster 5) |
| Walkability, main | 102 targets, 0 unreachable | 102, 0 |
| Walkability, lower | 152 targets, 0 unreachable | 172, 0 |

The lower floor has 20 new targets: 3 cases, 3 shelf runs, 8 sideboards, the library, the fireplace, the humidor, the piano bench (width 3), the gramophone (width 3), and the speak door's UMBRA side.

**Two checks were added, because the old checks didn't cover these:**
- `umbra_spine_report()` prints the least clear width along UMBRA's spine. It measures from the west wall, or the pieces against it, to the nearest piece east of them. It runs from the parked bar-lounge leaf (y 39) to a door's width short of the partition (y 74). A target can't do this job: the flood fill at width 12 can't pass a 6-wide bookcase door. A test with `UMBRA_LIBRARY_D` 2.0 prints `LOW 11.55`.
- "UMBRA hidden door (speak door, inside)" is a width-6 target, an aisle in from the partition. Only the ECLIPSE side of that door had a target.

Neither check covers the swing sweeps. Each is a 6-radius half-disc from its hinge: the bar-lounge door's at (146, 33), the speak door's at (156, 80). No new footprint enters either. Both arcs are drawn in the crops.

### HWA lower: what was placed (b1's call)

| Constant | Where (x0, y0, x1, y1) | Binding clearance |
|---|---|---|
| `AGING_CABINET` (3 deep, 8 long) | 5–13, 104–107: west room 2's north wall, in the corner of the A2 pocket | 6.8 to A2; its target is reached through the 8 between the room wall and A2 |
| `SOJU_FRIDGE` (2 × 6) | 5–11, 134–136: facing it on west room 3's south wall | 8.6 to A2 |
| `KIMCHI_FRIDGE` (2 × 4) | 42–44, 118–122: the core's west face on A2's line, across the staff lane from the pocket's opening | 14.0 to A2's face. The staff lane stays 8 where it runs between walls |
| `HWA_SCREENS` | two wings in line with the west room fronts (35.2–36, 104–112 and 128–136), so the pocket's opening frames A2; one west of the reading nook (133.2–134, 5–15.2); one in the 4.0 gap between the glass bar and open table 1's unseated end (95.6–96.4, 20.7–31.3) | the nook screen: 6.0 to B1, and a 6.0 aisle to the armchairs; it stops at the north armchair's centre to keep B1's 6 |
| `HWA_PLANTERS` (2 square) | two at the light shaft's base under the landing (62–64 and 72–74, y 62–64); the A1 pocket's two south corners; the nook screen's foot | 10 left under the landing (y 52–62); the walk-under lane stays 12 |
| `HWA_SHELVES` (1.5 deep) | the south wall from the glass bar to B1's west face (94–112, under the cove); in the A1 pocket, west room 1's south wall (5–36) and the west wall north of A1 (y 28–38.5) | 14.2 to open table 1's south seats; 7.7 to B1 and to A1; the 6.0 aisle into the A1 pocket is kept |
| `ROOM_SIDEBOARDS` (2 × 6) | 8: north rooms on the back wall behind the screen door's table (x 36, 58, 80, 99 to +6, y 233–235); west rooms on the back wall between the two tables, in room 2 between its table and the platform (x 5–7) | 4.7 to the seat targets (layout above) |
| `BYEONGPUNG` (1 deep, 8 long) | 8: behind every west-room table and the soban (x 5–6), `HWA_PIECE_GAP` 1 from each sideboard (room 2's, behind the soban: on the platform, 2.6 from the sideboard, item 21) | 5.7 to the seat targets. They fit behind all 8 places, so there are 8, not the design's 4 |
| `HWA_INLAY` (8 square) | 78–86, 96–104 at the stair foot | flush in the floor, so walkable |
| `HWA_DUCT`, `HWA_LOUVRES` | the duct over the trench, as long and wide as it (46–126, 183–185); 6 louvre panels, each 6 long, midway between the trench downlights | overhead, not registered |

**Left to judgment (layout Q5, point targets only):** the drawn staff route's centreline (x 40) passes 2 from the kimchi fridge's face. A 6 band on that line would take 1 of the fridge, but the walkable lane there is 14 wide, into the pocket.

**Not a user question, but b1 must decide:** 7 of the `HWA_DOWN_SEATING` downlights sit on the trench centreline (b3c502a, confirmed by the director). The duct runs over that same line. The plan has the downlights in the duct's underside, between the louvre panels. The alternative is the 14-light row over the stool lines from the downlights section above. E7's louvres are in the duct (Q10's rec). Item 21 settled this: the duct stays, with the louvres and the 7 downlights in its underside, as shallow as possible.

Crops: `x0-hwa-lower-extras.png` (the whole floor), `x1-hwa-west-pockets.png`, `x2-hwa-south-east.png`, `x4-hwa-stair-foot.png`.

### UMBRA: the measured room

The design's premise (§10 Q2) was that a library on the west wall would narrow the spine to about 10.8. That premise is wrong. North of the parked leaf, the only seating near the wall is cluster 5, whose box starts at x 159.55: 13.55 from the wall face (146). A wall piece up to 1.55 deep keeps the spine at 12. North of cluster 5 (y > 51), the floor is about 24 wide to the bar stools. The other wall faces are short:
- the foyer south of the bar-lounge door: x 146–152 between the wall and booth 1, y 12.2–27;
- the partition between the parked speak leaf and the back-bar: x 162–168, 6 long;
- the partition between the back-bar and the north banquette: x 208–211, 3 long.

The east and south sides are glass.

The committed set costs no seats: the library (with its fireplace) on the west wall, the humidor on the partition, the piano in the foyer.

**UMBRA seats:** 72 before (29 in clusters, 18 at the banquettes, 18 in the booths, 7 stools; DECISIONS U17).

| Option | UMBRA seats | Checks (columns; rings; spine; lower walk) | Crop |
|---|---|---|---|
| **Q1a. Piano in the foyer** inside the bar-lounge door: case 146.75–151.25 × 12.2–17.7, its tail at the south-west tree, keyboard north, bench and lamp at the keyboard, on a rug (rec) | **72** | 2070/0; 320/0; 12.05; 172/0 | `u1a-piano-foyer-72-seats.png` |
| Q1b. Piano in place of cluster 4 (the north-south two-top at x 201): case 199.75–204.25 × 22.5–28 | 70 (−2) | 2043/0; 314/0; 12.05; 170/0 | `u1b-piano-cluster4-70-seats.png` |
| **Q2a. Library on the west wall** from the parked leaf to the partition (y 39–80), 1.5 deep with the rolling ladder parked flat (rec) | **72** | as Q1a | `u2a-library-west-wall-72-seats.png` |
| Q2b. Library on both sides of the door: adds the foyer run (y 12.2–27), so the piano moves to cluster 4 | 70 (−2) | 2052/0; 316/0; 12.05; 171/0 | `u2b-library-both-sides-70-seats.png` |
| **Q3a. Fireplace set into the library** at the run's middle (y 56.5–62.5) with a 1.5 raised hearth; humidor on the partition (162–168, 2 deep) (rec) | **72** | as Q1a | `u3a-fireplace-in-library-humidor-partition.png` |
| Q3b. Fireplace on the partition (162–168, 3 deep with its hearth); the humidor as a glass bay in the library's middle | 72 | 2070/0; 320/0; 12.05; 172/0 | `u3b-fireplace-partition-humidor-in-library.png` |

Measured, with magenta lines in the crops:
- **Q1a:** the bench is 7.3 from the door's jamb, outside its swing. The foyer is 7.2 from the rug to cluster 1. The case is 0.75 from booth 1's arm. Booth 1's and the door's targets are still reached.
- **Q1b:** 3.8 to cluster 3 (UMBRA_AISLE 3), 7.8 from the bench to cluster 7, 6.4 to cluster 8, 8.0 to C1, 3.5 to booth 3.
- **Q2b:** the foyer slot left between the south run and booth 1 is 4.5; the south run's target is north of the booth.
- **Q3a:** the hearth is 21.0 from the bar stools. The humidor is 11 from the bar's line, outside the speak door's swing (whose sweep ends at x 162). The staff aisle's way in at x 162–170 is unchanged.
- **Q3b:** the hearth is 10.0 from the bar's line.

**Small pieces (b1's call, no question):**
- `UMBRA_GRAMOPHONE` (2 square) stands north of the south-east tree on the east glass, at 235–237, 12.2–14.2: ≥ 8 to C1. Its target is a decor target at UMBRA's seat width (3). At 6 it would fail, 1.5 from the tree's pot.
- `UMBRA_CARD_TABLE` = cluster 1's centre (164.5, 28.5): the square card table on the round table's footprint, drawn over it, with its 4 seats kept.
- `UMBRA_FANS`: the 4 whole coffer bays farthest from any chandelier, among those with no chandelier that clear every column (`umbra_fans()`): (188, 37), (188, 49), (200, 25), (212, 49). The bay at 206–218 × 19–31 is excluded by C1.
- `UMBRA_ART`: wall lines for the salon hang: the west wall over the piano, the partition west of the speak door, over the back-bar's two ends, and over the north banquette. The design's "west wall above the spine" is now the library.
- `UMBRA_COFFER_FIELD`: the coffers' seating field, factored out of `umbra_coffers()` so the fans share it. `UMBRA_COFFERS` is unchanged, and so is every existing constant (compared value by value against HEAD).

Overview crop: `x3-umbra-recommended.png`.

**To reproduce an option**, edit a copy of `render_plan.py`. The scratch script that did this printed `checks-extras-options.txt`.
- **Q1b:** delete the line `(201.0, 28.5, FACE_W, club_seats(2)),` from `UMBRA_CLUSTERS`, and set `UMBRA_PIANO = (202.0, 25.25, FACE_N)`.
- **Q2b:** Q1b, plus a second run in `lower_plan` after `reg("lower", "UMBRA library", *lb)`:
  - `ls = (lb[0], UMBRA_PLANTS[0][1] + UMBRA_POT / 2, lb[2], UMBRA_DOOR[0])`, drawn and registered as "UMBRA library (south run)";
  - its target is `front_point((ls[0], UMBRA_BOOTH_Y + BOOTH, ls[2], ls[3]), "E")`.
- **Q3b:**
  - `UMBRA_FIREPLACE = (SPEAK_DOOR_LEAF[2], PARTITION_Y - UMBRA_LIBRARY_D - UMBRA_HEARTH_D, UMBRA_BACK[0], PARTITION_Y)`;
  - `UMBRA_HUMIDOR` = the library run's middle `UMBRA_FIREPLACE_W`, `UMBRA_LIBRARY_D` deep (defined after `UMBRA_FIREPLACE_W`);
  - the drawing picks each piece's face from where it stands.
