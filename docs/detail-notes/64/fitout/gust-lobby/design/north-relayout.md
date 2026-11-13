# gust-lobby fine design: the north side re-laid round the real fixed elements

Fable design pass for gust-lobby, 2026-11-12, against `docs/detail-notes/64/fitout/gust-lobby/plan.md` on main
(sections 2, 4, 5, 6, 7 and 8's sign schedule) and README section 4. Design only: nothing here is built. Scope: the
band north of the north cross aisle, x -88 to 110. The garden court (west of x -88) and the wind bar (east of x 110)
are not trimmed. The rects were checked by script
(`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/gust-lobby/north_check.py`:
route widths, routes and pieces against keep-outs, zones against routes and each other, pieces 14 from the column
centres, seating at z 188.5 or less, aisles of 6 between the pieces it lists); it reports no failure. It lists the
pieces with rects in section 2 and the desk's queue rails; it does not model the planters, the other rails, the
column bay's pieces, the post lanterns or any neighbour's pieces (the garden court's, the wind bar's). Piece sizes I
could not read are assumptions and are marked; the package takes each piece's true footprint and keeps the stated gaps.

## 0. Anchors (read from b6's, b3's and Below's rows at build time; the numbers are today's values)

| Symbol | Meaning | Value |
|---|---|---|
| `D1.c`, `D2.c`, `D3.c` | the three stadium doorways' centre x | 60.46, -4.03, -68.25 |
| `Dn.t0`, `Dn.t1` | each door's slide-track keep-out in x | D1 51.42, 69.49; D2 -13.06, 5.00; D3 -77.28, -59.21 |
| `TRK` | the track line (the keep-outs' south edge) | z 188.35 |
| `GL` | the junction-bay glass, inner face | z 196.5 |
| `A.z0`, `A.z1` | the north cross aisle | z 36, 48 |
| `ST` | the Below stair's guard, overall | x -44.61 to -24.15, z 137.55 to 168.84 |
| `ST.e0`, `ST.e1` | the stair's arrival edge (south side) | x -43.61 to -35.61 (centre -39.61) |
| `SH` | the service lift's shaft bounds | x -80.25 to -55.48, z 139.71 to 162.54 |
| `LD` | the service lift's landing | x -88 to -77, z 141 to 152 |
| `GC.x1` | the garden court's east edge | x -88 |
| `OF.x0`, `WB.x0` | the column bay's west edge, the wind bar's west edge | x 84, 110 |
| `W` | walk width (README section 4) | 12 |
| `M` | a zone's margin off a route's edge (the plan's 2, where post lanterns and totems stand) | 2 |

## 1. Routes

Each is 12 clear on a tile field. Five replace the plan's three (the stadium walk, the Below walk, the service walk).

| Route | Rect (x, z) | Derivation |
|---|---|---|
| Door 1 walk | x 54.46 to 66.46, z 48 to 188.35 | `D1.c - W/2` to `D1.c + W/2`, `A.z1` to `TRK`. Straight. It overlaps the east link's head (x 50 to 62) by 7.54, so the east link runs on to door 1 |
| Door 2 walk | x -10.03 to 1.97, z 48 to 188.35 | `D2.c - W/2` to `D2.c + W/2`, `A.z1` to `TRK`. Straight; it takes the place of the plan's stadium walk (x 0 to 12) |
| Door 3 walk | x -74.25 to -10.03, z 176.35 to 188.35 | An east-west walk along the track line: `D3.c - W/2` to the door 2 walk's west edge, `TRK - W` to `TRK`. Its west 12 (x -74.25 to -62.25) is the door's own approach, centred on it; it joins the door 2 walk and shares it to the cross aisle. It clears the stair's guard by 7.51 (168.84 to 176.35) and the shaft bounds by 13.81 (section 5, conflict 1) |
| Below walk | x -45.61 to -33.61, z 48 to 137.55 | Centred on the arrival edge: `(ST.e0 + ST.e1)/2 - W/2` to `+ W/2`, `A.z1` to the guard's south line. It overlaps the landing walk's head (x -42 to -30) by 8.39 |
| Service walk | x -88 to -76, z 48 to 139.71 | `LD.x0` to `LD.x0 + W`, `A.z1` to `SH.z0`. Its west edge is the garden court's edge; it meets the landing (z 141) across a 1.29 strip of open floor (section 5, conflict 2). Its centre line is 14 from the column at (-96, 118), which is 6 clear of the column's face |

The north cross aisle (x -280 to 280, z 36 to 48) and the landing walk are unchanged.

## 2. Zones (replacement rows for section 4's table)

| Zone | Rect | What it is |
|---|---|---|
| Cloakroom | x -74 to -47.61, z 52 to 133.71 | Between the service walk and the Below walk (`M` off each), stopping 6 south of the shaft bounds: a counter fronting the north cross aisle, and behind it a walled room with a door, coat racks and shelves |
| Transit | x -31.61 to -12.03, z 52 to 131.55 | Between the Below walk and the door 2 walk (`M` off each), stopping 6 south of the stair's guard: one spine of ticket kiosks and benches on the zone's centre line, totems at its ends, planters |
| Stadium concourse | x 3.97 to 52.46, z 50 to 188.35, and its glass strip x 7 to 49.42, z 188.35 to 195; x 68.46 to 84, z 50 to 188.35 | Two bays either side of the door 1 walk. The centre bay (between the door 2 and door 1 walks): benches, ticket kiosks, the event desk, the merchandise counter with its shelving, standing tables on the glass strip between the two doors' tracks. The east bay: three locker walls on a spine, two benches |
| Open floor | x 84 to 110, z 50 to 197, with the glass strip x 71.49 to 84, z 188.35 to 195; x -88 to -10.03, z 139.71 to 176.35; x -57.21 to -15.06, z 188.35 to 195 | The column bay between the concourse and the bar (bamboo planters and benches round the column; standing tables on the glass line). The heads' space round the Below stair, the service lift's shaft and its landing (paving, kept open, one bench run east of the stair's guard). The glass strip between door 3's and door 2's tracks (standing tables) |

The garden court, the wind bar and the structure row are unchanged.

**Routes** (replacement for the north half of section 4's Routes paragraph): ... the three stadium doors each have a
12-wide walk centred on the door from its track line (z 188.35), with nothing standing in it: door 1's (x 54.46 to
66.46) and door 2's (x -10.03 to 1.97) run straight south to the north cross aisle; door 3's turns east along the
track line (x -74.25 to -10.03, z 176.35 to 188.35) to join door 2's, because the service lift's shaft and the Below
stair stand south of door 3 with 10.87 between them. The Below walk (x -45.61 to -33.61, z 48 to 137.55) runs to the
stair's arrival edge, centred on it; the service walk (x -88 to -76, z 48 to 139.71) runs up the garden court's edge
to the service lift's landing; the landing walk (x -42 to -30, z -52 to 36) is as before. So the spawn has 12-wide
routes straight south to the portal, north to the Below walk (which overlaps the landing walk 8.39), and along the
north cross aisle to door 2's walk (its near edge 19.97 east of the landing walk) and door 1's, as gust-sky's seam asks.

**Kept clear** (replacement for that sentence's north items): the Below stair's guard and arrival edge, the service
lift's shaft bounds and landing, and each stadium door's slide tracks (x as the anchors, z 188.35 to 197.6); pieces
on the glass line stand 2 clear of a track keep-out in x.

### What stands where (design values; x, z)

**Cloakroom.**

| Piece | Rect | Notes |
|---|---|---|
| Counter | x -70.81 to -50.81, z 58 to 62 | 20 x 4, centred on the zone, facing south; its guests' 6 at z 52 to 58, off the cross aisle; 물품 보관소 CLOAKROOM on its front; its raft over it |
| Staff aisle | z 62 to 68 | Behind the counter; the room's door (static, STAFF ONLY) on the room's south wall |
| Walled room | x -72 to -49.61, z 68 to 131.71 | 22.39 x 63.71 (the plan's was 20 x 80); 16 coat racks and the shelves inside; 2 inside the zone on three sides, so the aisle to the shaft bounds is 8 and to each walk 4 plus the walk |

**Transit** (centre line x -21.82; aisles of 7.39 each side to the zone's edges).

| Piece | Rect | Notes |
|---|---|---|
| South totem | x -22.82 to -20.82, z 54 to 56 | 매표 TICKETS; stands against the kiosk block |
| Kiosk block | x -23.82 to -19.82, z 56 to 74 | 8 kiosks in 4 back-to-back pairs (assumed 3 long, 2 deep each), facing the two walks, 3 planters between and at the ends; the raft over it |
| Bench run A | x -24.22 to -19.42, z 80 to 100 | 4 benches back to back in 2 pairs (8 x 2.4 each), a planter capping each end |
| Bench run B | x -24.22 to -19.42, z 106 to 126 | as run A |
| North totem | x -22.82 to -20.82, z 126 to 128 | 계단 STAIRS, facing the Below walk; a planter beside it |

Transit holds 8 kiosks, 8 benches, 2 totems, 8 planters and its raft: 6 benches and 4 planters fewer than the plan,
because the zone is 19.58 wide, not 30. They move to the open floor and the concourse's east bay (below), so the
hall's counts hold.

**Stadium concourse, centre bay.**

| Piece | Rect | Notes |
|---|---|---|
| 24 benches | columns x 8.2 to 16.2, 22.2 to 30.2, 36.2 to 44.2; rows centred z 60 to 137 at 11 | 8 x 2.4 each; 6 between columns, 8.6 between rows, 6.23 off the door 2 walk's edge |
| 8 kiosks | x 50.46 to 52.46, centred z 61 to 138 at 11 | On the bay's east edge, facing west into the 6.26 aisle (assumed 3 long, 2 deep) |
| Event desk | x 8.2 to 48.2, z 152 to 158 | 40 x 6, facing south; 12 rails as two queue lanes inside its guests' 6 (z 146 to 152), 7.8 north of the last bench row; its raft over it |
| Desk back wall | x 8.2 to 48.2, z 164 to 166 | Lined; 한마당 안내 HANMADANG DESK on its south face; the staff strip z 158 to 164 |
| 6 shelving bays | x 10.2 to 46.2, z 166 to 168 | On the back wall's north face, 6 wide each |
| Merchandise counter | x 12.2 to 44.2, z 174 to 178 | 32 x 4, facing north toward the doors; staff aisle z 168 to 174; customers' floor z 178 to 188.35; 8 rails; its raft over it |
| 5 standing tables | centred x 12 to 44 at 8, z 192 | On the glass strip between door 2's and door 1's tracks; 10 rails on the glass line |
| 4 totems | x 3.97 to 5.97 and x 50.46 to 52.46, at z 50 to 52 and z 185.35 to 187.35 | The feet and the heads of the two walks, in the bay's corners (`M` off the walk, south of the track line) |
| Bamboo planters | 12 | Each stands flush against a piece (the desk's, the back wall's and the counter's ends, a kiosk's side), never free in an aisle or in a walk; not in the check script |

**Stadium concourse, east bay.**

| Piece | Rect | Notes |
|---|---|---|
| 3 locker walls | x 74 to 78; z 56 to 84, 92 to 120, 128 to 156 | Double-sided on a 4-thick spine, 28 long each (84 against the plan's rendered 94 single-sided); 8 between them; 7.54 to the door 1 walk's edge, 6 to the column bay's edge (its pieces keep 6 off x 84 here); 18 from the column's centre at (96, 118) |
| 2 benches | x 70.23 to 80.23 at z 166 and z 178 | Each 8 x 2.4 with a bamboo planter capping its west end (from Transit) |

**Open floor.**

| Piece | Rect | Notes |
|---|---|---|
| Column bay | x 84 to 110, z 50 to 188.35 | 12 bamboo planters and 8 benches round the column (6 in the plan; 2 from Transit), 6 clear of the column and of x 84 beside the lockers |
| 5 standing tables | centred x 72.5 to 104.5 at 8, z 192 | The east glass strip, 2 clear of door 1's tracks; the last is 4.5 from the wind bar's edge (conflict 9) |
| Stair pocket run | x -17.95 to -15.55, z 141.2 to 161.2 | East of the stair's guard: bench, 2 planters, bench in one line (from Transit); 6.2 off the guard, 5.52 plus the walk on its east |
| 6 standing tables | centred x -56.1 to -16.1 at 8, z 192 | The glass strip between door 3's and door 2's tracks, north of the door 3 walk |
| Door 3 totem (new) | x -60.25 to -58.25, z 172.35 to 174.35 | South of the door 3 walk at the door's approach, `M` off the walk |
| Junction totem (new) | x -14.03 to -12.03, z 172.35 to 174.35 | Where the door 3 walk leaves the door 2 walk |
| Everything else | | Paving, kept open: the landing and the 1.29 strip south of it, the 10.87 gap between the shaft and the guard, the floor north of both to the door 3 walk, the corner west of door 3 |

## 3. Changed rows of sections 5, 6, 7 and the sign schedule

**Section 5.**

| Zone | Contents (changes only) | Parts |
|---|---|---|
| Stadium concourse | 26 benches (24) and 14 bamboo planters (12); the rest as the plan: event desk, 3 locker walls, merchandise counter and 6 shelving bays, 8 kiosks, 16 standing tables, 30 rails, 4 totems, 2 rafts, tile field, linings | 3,294 (3,212) |
| Transit and cloakroom | Transit: 8 kiosks, 8 benches (14), 2 totems, 8 bamboo planters (12), raft, tile field (about 818 in all). Cloakroom unchanged in count (about 900) | 1,718 (1,900) |
| Open floor | 14 bamboo planters (12) and 10 benches (6): 8 round the column bay, 2 in the stair pocket; 2 new totems (6) | 550 (438) |
| Routes | 73 post lanterns (66); route tile fields 24,638 square studs (22,896): 385 tiles and 72 border strips; bins and coves as the plan | 1,337 (1,246) |
| Signs | 54 plates (45), 2 parts each | 108 (90) |
| **Total** | | **84,135** (84,014) |

The bracketed figures are the plan's, for the reviewer's comparison; the plan's rows carry only the new ones. The
16 standing tables are 5 on the centre glass strip, 5 on the east and 6 on the west (they sit in the concourse's row
whichever strip they stand on). Tile area: the plan's three north walks were 4,572 (stadium 12 x 149 taken to the
glass, Below 12 x 90, service 12 x 142); the five are 6,314 (1,684.2 + 1,684.2 + 770.6 + 1,074.6 + 1,100.5).

**Seats:** about 1,060, unchanged: concourse 52 (48), transit 16 (28), open floor 20 (12); the three together 88 as
before.

**Section 6.** 84,135 parts (121 more: routes 91, signs 18, totems 12; the benches and planters only move). The
accepted ask of 92,400 stands; the allowance over the table's sum is 8,265 (9.8 percent). Density 370.1 per 1,000 over 227,307 square studs, 0.5 more than the plan's sum gives (84,014 is 369.6; the plan prints 368, conflict 6).

**Section 7.** About **782 Light instances, 60 shadowed**. The one changed row:

| Source | Count | Class |
|---|---|---|
| Route post lanterns (cross aisles 38, links 8, door 1 walk 6, door 2 walk 6, door 3 walk 3 on its south edge, Below walk 4, service walk 4 on its east edge, landing walk 4 on its west edge; `Lantern`) | 73 | PointLight |

Rafts stay 40 (concourse 2: the event desk and the merchandise counter; transit 1 over the kiosk block; cloakroom 1
over the counter). Placement, added to the plan's rule: the service walk's lanterns stand on its east edge only (the
west is the garden court's edge and the column); the door 3 walk's stand on its south edge at x -66, -42 and -18,
z 174.35, clear of the two new totems; no lantern stands within a door's track keep-out or north of z 186.35 beside
a door walk.

**Sign schedule (section 8), changed rows.**

| Sign | Count | Plate (w x h) | Where | Text |
|---|---|---|---|---|
| Stadium doors (new) | 3 | 8 x 2 | one per door on a totem beside its approach, south of the track line and outside the walk: door 1 and door 2 on the concourse's head totems, door 3 on its own totem | 한마당 1 HANMADANG 1, 한마당 2 HANMADANG 2, 한마당 3 HANMADANG 3 (door 1 is the east one, as b6 numbers them) |
| Exit signs | 8 | the house's exit sign | inside the portal (2), inside each stadium door (2 each, 6), clear of b6's and b7's frames and b3's tracks | 비상구 EXIT |
| Heads | 2 | 6 x 2 | the cloakroom room's west wall at its north end, facing the service walk; the Transit zone's north totem, facing the Below walk's head | 화물 승강기 SERVICE LIFT, 계단 STAIRS |
| Way-finding, route crossings | 7 | 8 x 2 | as the plan, with the stadium walk's foot now the door 2 walk's foot, plus the door 1 walk's foot and the junction totem where the door 3 walk leaves door 2's | as the plan; the junction totem reads 한마당 3 HANMADANG 3 with an arrow west |

Total 54 plates (45): exit signs 4 more, door plates 3, crossings 2. The other rows are unchanged, the Way-finding row included: its three 한마당 HANMADANG plates stay on the shell's lining and Transit's totems, and none of them is a foot totem's crossing plate; the cloakroom's
STAFF ONLY plate moves with its door to the room's south wall.

## 4. Rects for the render

| Name | x0 | x1 | z0 | z1 | Kind |
|---|---|---|---|---|---|
| Door 1 tracks | 51.42 | 69.49 | 188.35 | 197.60 | keepout |
| Door 2 tracks | -13.06 | 5.00 | 188.35 | 197.60 | keepout |
| Door 3 tracks | -77.28 | -59.21 | 188.35 | 197.60 | keepout |
| Below stair guard | -44.61 | -24.15 | 137.55 | 168.84 | keepout |
| Service shaft bounds | -80.25 | -55.48 | 139.71 | 162.54 | keepout |
| Service landing | -88.00 | -77.00 | 141.00 | 152.00 | keepout |
| North cross aisle | -280.00 | 280.00 | 36.00 | 48.00 | route |
| Door 1 walk | 54.46 | 66.46 | 48.00 | 188.35 | route |
| Door 2 walk | -10.03 | 1.97 | 48.00 | 188.35 | route |
| Door 3 walk | -74.25 | -10.03 | 176.35 | 188.35 | route |
| Below walk | -45.61 | -33.61 | 48.00 | 137.55 | route |
| Service walk | -88.00 | -76.00 | 48.00 | 139.71 | route |
| Cloakroom | -74.00 | -47.61 | 52.00 | 133.71 | zone |
| Transit | -31.61 | -12.03 | 52.00 | 131.55 | zone |
| Concourse, centre bay | 3.97 | 52.46 | 50.00 | 188.35 | zone |
| Concourse, glass strip | 7.00 | 49.42 | 188.35 | 195.00 | zone |
| Concourse, east bay | 68.46 | 84.00 | 50.00 | 188.35 | zone |
| Open floor, column bay | 84.00 | 110.00 | 50.00 | 197.00 | zone |
| Open floor, east glass strip | 71.49 | 84.00 | 188.35 | 195.00 | zone |
| Open floor, heads | -88.00 | -10.03 | 139.71 | 176.35 | zone |
| Open floor, west glass strip | -57.21 | -15.06 | 188.35 | 195.00 | zone |

The heads' open floor is drawn under its three keep-outs (the guard, the shaft bounds, the landing). The service
landing and the shaft bounds overlap each other by 3.25 in x as given (conflict 2). The round columns at (-96, 118)
and (96, 118), 16 across, are as the plan's structure row. The principal pieces' rects are in section 2's tables and
in the check script's piece list.

## 5. Conflicts not resolved, each with one proposed answer

1. **Door 3 has no straight walk to the cross aisle.** Its centred walk (x -74.25 to -62.25) meets the shaft bounds
   at z 162.54. East of the shaft the gap to the stair's guard is 10.87; west of it the gap to the garden court's
   edge is 7.75, and the column at (-96, 118) stands in a trimmed walk. Proposed: door 3's walk turns east along the
   track line and joins door 2's (section 1); the garden court is not trimmed. Door 3 then has no route of its own
   to the service walk or the Below walk except over open floor.
2. **The shaft bounds are a loose box, not the shaft.** The given landing (from x -77) overlaps the bounds (to
   x -80.25) by 3.25, and the service walk stops at the bounds' south edge, 1.29 short of the landing, where only
   x -88 to -80.25 (7.75) is outside the bounds. From the bounds and the door's rect I reckon the shaft a box of about
   20.07 x 14.78 turned 30 degrees, its door face running from about (-72.86, 139.71) to (-80.25, 152.51), which
   leaves the walk's whole 12 clear to the landing; that is an inference, and nothing is placed on it. Proposed: b6
   gives the shaft's four corners; if they confirm it, the service walk runs to z 141 and the cloakroom may run
   north to 6 short of the true face.
3. **Seats and standing tables within 40 of a door hold its leaves open** (b3's runtime): the east bay's two benches
   (20 and 31 from door 1), the stair pocket's run (37 from door 2) and all 16 standing tables. Proposed: accept it
   (a concourse's doors stand open while it is in use); if refused, the two east-bay benches move south of z 156
   beside the lockers and the tables go to the column bay.
4. **Transit is 19.58 wide, not 30**, so it keeps its 8 kiosks but 8 of its 14 benches and 8 of its 12 planters;
   the rest move to the open floor and the east bay. Proposed: accept the move (the hall's counts and seats hold).
5. **The event desk is 40 long, not the render's 60**, and the lockers stand on a spine in the east bay, because the
   door 1 walk cuts the plan's 70-wide concourse into bays of 48.49 and 15.54. Proposed: accept; the locker faces
   rise (84 double-sided against 94 single).
6. **The plan disagrees with itself on post lanterns:** section 7 and section 5 say 66, section 8 item 5 says 62.
   Section 6 prints a density of 368 where its own sum gives 369.6. Not mine to settle silently. Proposed: section
   8 item 5 takes this pass's 73 and section 6 takes 370.
7. **Assumed sizes:** kiosk 3 x 2, standing table 2 across, totem 2 x 2, bamboo planter 2 wide where it caps a
   bench; and the plan's old stadium walk tile area (taken to the glass). Proposed: the package reads the pieces'
   footprints and keeps the gaps of section 2; the tile count is recomputed by the generator.
8. **The service walk's west edge is the garden court's edge** and touches the column's face line at z 118 (the walk
   itself is 12 clear). The garden's pieces along x -88 between z 48 and 139.71 must not overhang it. Proposed: the
   garden's own 6-from-column and bed margins already hold them back; the render's check confirms it.
9. **The east glass strip's last standing table** (x 103.5 to 105.5, z 191 to 193) is 4.5 from the wind bar's edge
   at x 110; I did not check it against the bar's pieces. Proposed: the bar keeps its seating 8 inside the glass
   (z 188.5 or less) and 6 off x 110 in that corner; if it can't, the table moves to the column bay.
10. **Plan text outside the replaced rows that still describes one stadium door or the old lift position**, for
   gust-lobby's merge: section 2's "In the hall today" bullet (the shaft at x -62 to -37, z 179 to 196.5 and its
   landing), its 30.1 bullet (one door, x -6 to 18) and its closing paragraph ("the stadium door's x"); the block
   layout's North strip row ("facing the stadium door's walk": now door 2's, x -10.03 to 1.97); section 8 item 5's
   lantern count; section 11 and the render's labels where they name one door.
