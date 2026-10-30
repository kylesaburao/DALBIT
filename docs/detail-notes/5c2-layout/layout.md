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
  - West rooms: read `WEST_ROOM_TABLES`. Build.luau derives the tables from `WEST_ROOM_TABLE_X` and the room centres today.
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
