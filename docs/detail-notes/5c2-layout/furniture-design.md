# 5c2 furniture and extras: build design (HWA lower and UMBRA)

A read-only design for b1's 5c2 build, written by b1's design subagent. Sources: brief 08
(`docs/prompts/08-detail-refinement.md`, origin/main e0301aa: the 5c2 bullet, §2 items 1, 3–5, 7–10 and 18),
the catalogue `docs/prompts/08b-detail-catalogue.md`, the answered layout (`docs/detail-notes/5c2-layout/layout.md`,
`plans/render_plan.py` on `5c2-layout`), the build modules on origin/main (`studio/build/Build.luau`,
`Build/Furniture.luau`, `Build/Fitout.luau`, `Build/Props.luau`, `Build/Club.luau`, `Kit.luau`), the 5c1 reports
(`docs/detail-notes/5c1.md`, `docs/detail-notes/5c1-w2-report.md`) and README §6–9, §11, §12, §18 and §19.

**Status:** the executable plan is `build-design.md` (this folder); where they differ, it governs. Every piece
marked (plan pending) below is now placed in `render_plan.py` (layout.md "Extras"), and Q2 is answered (brief 08
§2 item 20). Q7 and Q8 are still open.

Nothing here has been built or measured. Part counts are estimates from the existing constructors' measured
counts (the W2 report) plus a block-by-block outline. b1 should confirm each family with an unparented build
before it builds a zone.

## 0. Summary

- **Parts:** 5c2 adds about **+15,500 net** (about 16,800 new, about 1,300 replaced): HWA lower about +11,150,
  UMBRA about +4,350. Dalbit goes from about 13,040 to about **28,500**. With the context's 8,930 that is
  about 37,500 of the **80,000** cap, which leaves about 42,500 for 5c3. The very rich tier is not limited by
  the budget.
- **Seating built:** 60 Korean modern chairs, 42 communal stools, 14 bar stools, 63 lounge armchairs and 1 sofa,
  15 grill tables, 24 low, round and side tables, 3 booths and 2 banquette runs.
- **Rule for every shared constructor:** add kinds and opts, and keep the default output byte-identical. The
  slice (`Build.slice`), the main floor, the terrace and the east wing use the same `Furniture.chair`,
  `grillTable`, hood and `Props.tableSetting`. 5c3 switches the new options on for its zones.
- **New Palette entry:** `CharcoalWool` (approved in principle; b1 picks the value). The user is needed for:
  the nook's leather, a green for exit signs, UMBRA's ceiling finish, and any material-and-colour Finish
  compositions (onggi glaze).
- **Plan positions are missing** for most extras: the aging cabinet, the fridges, the screens and planters,
  the shelving, the sideboards, and UMBRA's piano, library, fireplace, humidor and gramophone. They need
  render_plan.py constants and both checks. Some of UMBRA's need the user, because UMBRA has no free floor.

## 1. Baseline and the cap

| | Parts | Source |
|---|---|---|
| 5c1 W3 live Building | 13,806 | `docs/detail-notes/5c1.md` (14143 / 649372306) |
| Item 14: the wave lines removed | −891 | brief 08 §2 item 14 (b2's prediction) |
| Item 14: the corona | +123 | brief 08 §2 item 14 |
| Items 14 (laser retune), 15 (table lights), 17 (wash) | about +0 to +100 | pending; small |
| **Dalbit now (estimate)** | **about 13,040** | confirm against b2's 5c1 commit record |
| Context | 8,930 | README §20 |
| Cap | 80,000 | brief 08 §3 |
| Dalbit headroom | about 58,000 | 71,070 − 13,040 |

Lights: item 14 put the shadowed total at 187. Items 15 and 17 may add some. 5c2 adds about 55 lights
(§6), up to about 45 of them shadowed, depending on the downlight answer (Q6).

## 2. Reuse map

5c1 built the families parametric, with every option off unless given (W2 report, "Constructors and their
opts"). 5c2 extends them. It adds **parameters, not copies**.

| 5c1 family (owner) | 5c2 use | What 5c2 adds as a parameter |
|---|---|---|
| `Furniture.cushion`, `footring`, `turnedPost`, `discBase` | every new seat | none; reuse as is |
| `Furniture.stool` kind `counter` | communal stools (low, with backs, E2); glass bar and UMBRA bar stools (C8: backs) | `opts.stretchers` (`false`, or a height): W2 found the stretchers fall to the floor at SEAT_Z. `opts.wear` (A6 sit-zone panel) |
| `Furniture.stool` kind `bar` | none: it's round (README §8; round forms are ECLIPSE's, item 16, and UMBRA's tables, U1) | — |
| `Furniture.chair` (3-part, every grill table) | 60 HWA grill-table chairs | a `kind` argument: `"korean"` (A1) and `"korean_arm"` (A2). The 3-part chair stays the default. 5c3 switches the main floor on |
| `Furniture.grillTable` + `tableGeometry` + local `hood()` | 15 HWA grill tables | `opts.detail` {finishes} for A7/A8/A9/A10/B5/L2; `opts.chairKind`; `opts.hood = "detailed"`. Keep the `Rod` and `Post_*` names and the `HoodAssembly` model: SeatResponse stretches those and moves every other part in the assembly |
| `Props.tableSetting` | 15 HWA tables | `opts.spread` (B1 full banchan, B4, B6, B7, B8). The main floor's 3-banchan setting stays the default until 5c3 |
| `Fitout.seatBlock` (UMBRA club chairs; the HWA lounge seat blocks) | replaced by a new `Fitout.loungeChair` for A13 | one constructor, three finish sets: HWA charcoal, the nook's leather, UMBRA teal. seatBlock stays for anything not upgraded |
| `Fitout.booth` A11 options (`pad`, `tuft`, `rail`, `plinth`, `welt`, `top`, `trim`) | UMBRA's 3 booths | none: switch them on in `UMBRA_BOOTH` (Gold trim, TealVelvet pads; a plinth with no LED line) |
| `Fitout.roundTable` opts (`top`, `collar`, `spider`, `base`, `footring`) | UMBRA's 18 round tables (U1) | none |
| `Fitout.loungeBanquette` (`tuft`, `shelf`, `throws`, `backH`, `lo`/`hi`) | UMBRA's 2 banquette runs (A12); the nook's waiting bench | `opts.spans`: seat cushions only at the table spans, as `Fitout.banquette` does now. `opts.liftSeat` (A10) for the bench |
| `Fitout.loungeTable` opts (`top`, `trim`, `glow`) | 7 bar-lounge low tables | `opts.legs` (4 tapered legs with stretchers and A3 joinery, instead of the block base), to reach the 40–80 table tier |
| `Fitout.counterTable` | the nook's side table (low), the UMBRA card table (F4) | none, or `opts.low` |
| `Fitout.barCounter` + `underBar` + `underBarLayout` (C2/C3) | the glass bar and the UMBRA bar | none: give `lowerBars().Bar` and `.Umbra` a `detail` block, as Service has |
| `Fitout.backBar` `opts.underGlow` | both bars | `opts.mirrors` (C5: mirror panels in bevelled brass frames between the uprights) |
| `Club.beerTower` (C4) | both bars | none. It lives in Club.luau, and brief §3 says families live in Furniture/Fitout/Props. Either call it from Club as is, or move it to Fitout in 5c2 (a move keeps ECLIPSE's lines identical). b1 decides |
| `Club.lectern` (with `opts.lamp`) | none in 5c2 | — |
| `Club.decorDoor` | HWA staff-only doors (L4, I4) if any are drawn | none |
| `Fitout.tufts`, `cushionRow`, `tableTop`, `pedestal` | inside the new constructors | none |
| `Fitout.rug` (U3) | the nook rug and the piano rug | none: it takes finishes `f` {field, band, line} |
| `Fitout.lamp` | HWA lounge lamps (detailed) and UMBRA fringe lamps (F6) | `opts.kind` = `"fringe"` or `"brass"`. The 2-part lamp stays the default (main lounge) |
| `Fitout.screen` / `screenFront` (F20) | north room 4's second gap; E3 hanji door detail | `screenFront` takes **one** gap (g0, g1) today. It must take a list of gaps, for `NORTH_EXTRA_SCREEN_DOORS`. `Fitout.screen` gets `opts.kumiko` (a muntin grid on the panels) |
| `Props.teaLight`, `cordlessLamp`, `bottle`, `tumbler`, `flute`, `spirit`, `jigger`, `shaker`, `menus`, `book` | candles (B9), drinks (B4), bar tools | none |
| `Fitout.displayCase` + `caseLayout` | not reused: it's the stainless butcher case, open at the back | the new `Fitout.vitrine` (below) |
| `Fitout.tree` + UMBRA's pot pattern | nook plant group, HWA planters | none |

**New constructors** (owner module in brackets):

| Constructor | Signature (proposed) | For |
|---|---|---|
| Korean modern chair | `Furniture.chair(parent, name, cx, cy, yaw, zFloor, zSeat, zBackTop, finish, kind, f)`: kind `"korean"`/`"korean_arm"`, f {frame, seat, piping, trim, joinery, wear} | A1, A2 |
| `Fitout.loungeChair` | `(m, r, back, zFloor, zSeat, zBack, f, opts)`: f {frame, seat, piping, trim, throw, wear}; opts {shape = "club"/"wing", arms = {w, z}, seatD, tuft, throw, n (1 chair, 2 sofa)}. Built about the origin and placed with `Fitout.place`, like `clubSeat` | A13, A14 |
| `Fitout.sideboard` | `(m, r, back, zFloor, zTop, f, opts)`: f {body, top, trim, pull}; opts {drawers, doors, legs} | E3 credenza, the nook, the service area |
| `Fitout.vitrine` | `(m, r, back, zFloor, zTop, f, light, opts)`: a lit glass cabinet with a frame, a glass front and sides, shelves and a glow carrier; opts {rails (hanging cuts), shelves} | aging cabinet, soju fridge, kimchi fridge, nook glass case, humidor |
| `Fitout.wallShelves` | `(m, axis, a0, a1, c, out, z0, z1, f, opts)`: uprights, boards, brackets | HWA wall shelving, the UMBRA library wall |
| `Fitout.slatScreen` | `(m, axis, a0, a1, c, z0, z1, f)`: a frame, slats about SLAT_PITCH apart, a plinth | HWA dividers |
| `Fitout.planter` | `(m, r, zFloor, f, tree)`: a walnut or stone box with a lip, soil, and a `Fitout.tree` | HWA planters |
| `Fitout.floorLamp` | `(m, cx, cy, zFloor, f, kind)`: base, stem, arm, shade, its `Lamp` light | nook, piano |
| `Fitout.pictureLight` | `(m, axis, a, c, out, z, f)`: a brass bar light on an arm, with its light | the bookcase hint (item 9) |
| `Fitout.fireplace` | `(m, axis, a0, a1, c, out, zFloor, f)`: surround, hearth, firebox, ember bed, logs, mantel | F3 |
| `Fitout.piano` | `(m, cx, cy, yaw, zFloor, f)`: a stepped baby-grand case, lid and stick, keyboard, legs, lyre, bench | UMBRA piano |
| `Fitout.ceilingFan` | `(m, cx, cy, zCeil, f)`: a canopy, a rod, a motor and wicker blades in a `Blades` model with a Pivot attribute | F7, K5 |
| `Fitout.duct` | `(m, x0, y0, x1, y1, z, f)`: duct segments, joint collars, brass hangers | E5 |
| `Fitout.louvre` | `(m, axis, a0, a1, c, out, z0, z1, f)` | E7 |
| `Fitout.downlight` | `(m, cx, cy, zCeil, f)`: a trim ring and a diffuser, with its `HwaDown` light | item 5 |
| Props additions | `Props.spoon`, `chopstickRest`, `riceBowl`, `waterCup`, `ssam`, `sauceTrio`, `meatPlatter`, `scissors`, `callButton`, `napkinBox`, `utensilBox`, `menuCard`, `tableNumber`, `onggi`, `decanter`, `cigarBox`, `cards`, `chips`, `gramophone`, `frame` (F5) | B1, B4–B8, L2, F2, F4, F5 |

## 3. Design table

Counts are per piece × instances. "Est." means the estimate per piece. Positions are Plan constants; **(plan
pending)** means there is no constant yet (§7).

### 3.1 HWA lower: grill tables and chairs (Lower/Rooms and the new Lower/HwaOpen)

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Korean modern side chair | every HWA grill table: north rooms 20, west rooms 32, open floor 8 | `Furniture.chair` kind `"korean"`, f = HWA_CHAIR | 46 | 60 | 2,760 |
| 4-seat grill table, A7/A8/A9/A10/B5/L2 | `Tables.northRooms()` + `NORTH_ROOM_EXTRA_TABLES` (5), `WEST_ROOM_TABLES` (8), `HWA_OPEN_TABLES` (2) | `Furniture.grillTable` `opts.detail` | 54 | 15 | 810 |
| Detailed hood (item 7) | over each | `hood()` with `opts.hood = "detailed"` | 19 | 15 | 285 |
| Table setting, full spread | on each | `Props.tableSetting(m, g, { spread = true })` | 85 | 15 | 1,275 |

Item 21 turns west room 2's second table into the floor-seating platform (§3.6 A16). This leaves 14 grill
tables, 56 chairs and 14 hoods, about 257 parts fewer than these rows (§9 not recomputed). The soban takes the
setting.

**Korean modern chair** (A1, A2 hooks, A3, A4, A5, A6), inside CHAIR_W × CHAIR_DEPTH (2.4 × 2.0). Its Seat
stays a box with its top at SEAT_Z, so the plan checks don't move:
- 4 tapered legs, 3 sections each (`Kit.segment`, as the counter stool does): 12. The back legs carry on up as
  the back stiles, 2 sections each: 4.
- Brass sabots (A4): 4.
- Seat rails (apron) round under the seat: 4. Corner blocks: 0 (hidden).
- Stretchers: an H (two side and one cross) plus a front stretcher low: 4.
- A3 through-tenons and wedges in `joinery` (Oak on walnut) where the side stretchers pierce the legs: 8.
- Seat cushion (A5): body, top panel as the Seat, 2 welts: 4. A6 sit-zone panel: 1.
- Curved back rail (crest) as 3–5 short mitred segments, about a 1/8 turn of arc. It stays inside the
  chair's depth: 4.
- Back cushion: body and welt: 2. A mid-rail under it: 1.
- Total about 46 (about 52 for `korean_arm`: arms, arm posts, arm caps, +6).
- Back top: the table top (README §11, "chair backs stop level with the table top").

**Grill table, full** (A7, A8, A9, A10, B5, L2): 4-seat 8 × 5 top, TABLE_TOP_Z/T as now.
- Top (A7: edge band, border, inlay, field). Each layer needs the grill opening. Either 3–4 `Kit.subtract`
  unions, or (preferred, no CSG) each layer in 4 boxes round a square well opening: about 14.
- Grill well (A8): a square stainless well plate with the round hole (1 union), the brass bezel (the existing
  GrillRim), the grate ring, 5 grate bars, the drip tray, the pan and the Ember (with its EmberLight): about 12.
- Side burner knobs on the apron, 2 with bezels: 4.
- Gas cabinet base, replacing the pedestal: body, door, handle, vent slots, kick recess, brass kick plate: 7.
- A9 cutlery drawers at the two unseated ends: front and pull × 2: 4.
- A10 bag hooks under the top's long edges, 1 per seat: 8.
- B5 call button: 2. L2 table number on a brass stand: 3.
- Total about 54, inside the 40–80 table tier.

**Detailed hood** (item 7: same size and lights): the Hood shell (union, with its HoodLight), a brass rim
(union), an inner baffle ring (union), the GlowDiffuser, a filter grille underneath (about 7 bars), 3
telescoping duct sections with 2 collars up the rod's line, the `Rod` (name kept) and a ceiling canopy:
about 19. The duct sections must move with the hood when SeatResponse lowers it, so they go inside
`HoodAssembly`, and only `Rod` stretches.

**Full banchan setting** (B1, B4, B6, B7, B8; 4 seats):
- Per seat: plate, rice bowl and foot, spoon (2), chopsticks on a rest (2), water cup: 8 × 4 = 32.
- Centre: 8 banchan (dish and food: 16), ssam lettuce (a basket and 3 leaves: 4), a sauce trio (6), a meat
  platter beside the grill (a platter and 4 slices: 5), tongs and scissors (4).
- B7 napkin box and tissue box: 3. B8 utensil box: 3. B6 menu card: 2. B4 soju bottle and 2 shot glasses: 4.
- Total about 85, in the Props zone.
- Keep everything under the hood's lowest point, and keep the banchan clear of the grill (BANCHAN_CLEAR).

**Finishes:** HWA_CHAIR = {frame = LowerSeat (Walnut), seat = HwaSeat (CharcoalWool, new), piping = HwaPiping
(Hood), trim = Brass, joinery = Oak, wear = a darker tone of the seat via `Kit.tone`}. If `Kit.tone` on a
fabric is not acceptable as a non-Palette colour, use Hood for the sit zone (b1's call; ask the director if
unsure). Table: BlackStone field and border, Brass inlay and bezel, Stainless well, Hood cabinet.
**Lights:** HoodLight and EmberLight per table, as now (item 4: they move with the tables). 15 tables against
8 now: +7 HoodLight and +7 EmberLight.

**Build changes:**
- `Tables.westRooms` reads `WEST_ROOM_TABLES` (two per room).
- `Tables.northRooms` appends `NORTH_ROOM_EXTRA_TABLES`.
- The N4 front gets its second gap (`screenFront` with a gap list).
- A new zone `Lower/HwaOpen` for `HWA_OPEN_TABLES` with rod hoods (zRaft = Z_LOWER_CEIL) and the seating
  response.

### 3.2 HWA lower: communal grill (Lower/Communal)

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Low stool with back (E2, A15, A6) | `COMMUNAL_STOOLS` (pitch 4, x 44–128), both sides | `Furniture.stool` kind `counter`, zSeat = SEAT_Z, `{ back = true, stretchers = false, joinery = Oak }` | 34 | 42 | 1,428 |
| Counter detail | `COMMUNAL` | `Fitout.block` as now, plus a brass line and the A7 edge band along both long edges | — | 1 | 12 |
| Trench detail (E2) | the trench | `Fitout.emberTrench` + `opts` {liner (a stainless trough), hooks (cooks' tongs on a rail at each end), ledge} | — | 1 | 40 |
| Extraction louvres (E7) | `HWA_LOUVRES`: 6 panels in the duct's underside (Q10 answered) | `Fitout.louvre` | 8 | 6 | 48 |
| Ceiling ducts with brass hangers (E5) | over `COMMUNAL`'s centreline, under Z_LOWER_CEIL | `Fitout.duct` | — | 1 run | 55 |
| Settings per stool | both rows | Props: plate, rice bowl, spoon, chopsticks on a rest, water cup | 8 | 42 | 336 |
| Shared spread | along the counter, one per 2 stools a side | Props: 2 banchan, sauce trio, ssam, tongs | 10 | 21 | 210 |

Notes:
- E2's "raised ledge for plates" can't sit on the centreline (the trench is there). Make it a short raised
  shelf at each end of the trench (TRENCH_INSET leaves 2), or leave it out. b1 decides.
- Stools with backs at pitch 4 stand 1.8 apart: the back posts stay inside the 2.2 square.
- The communal trench keeps its TrenchEmber light.

### 3.3 HWA lower: glass bar (Lower/Bar)

| Piece | Constructor | Est. | × | Parts |
|---|---|---|---|---|
| Counter, C2 front + C3 under-bar | `Fitout.barCounter` + `underBar` via `lowerBars().Bar.detail`, f = {body Walnut, top BlackStone, bumper HwaSeat or Walnut, kick Brass, led = none: use `brass` (the LED line is ECLIPSE's)} | 110 | 1 | 110 |
| C4 beer tower | `Club.beerTower` (or moved, §2) | 12 | 1 | 12 |
| Stools with backs (C8) | stool kind `counter`, BAR_SEAT_Z, `{ back, joinery = Oak, swivel }` | 54 | 7 | 378 |
| Back-bar C5 mirrors in brass frames | `Fitout.backBar` `opts.mirrors` | 5 | 6 bays | 30 |
| E4 tasting flight board | Props: a board and 4–5 glasses | 10 | 2 | 20 |
| Bar tools, bitters and under-bar props | Props, as ECLIPSE's `underBarProps` | — | — | 80 |

Glass drawing order: the bar is Glass on three sides. So the mirrors use an opaque reflective finish (the
`ClubMirror = Water` precedent; new Finish `HwaMirror = Water`), and every bottle stays BarSoju/BarBrown.
`barCounter`'s `f.led` is required today: give it an opts switch (`opts.edge = "brass"`) rather than an HWA LED
line.

### 3.4 HWA lower: bar lounge (Lower/BarLounge)

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Club lounge chair (A13, A14, A5, A6), charcoal wool | `loungeSeats(g)` for the 7 `LOUNGE_GROUPS`; LOUNGE_SEAT_HALF square (2.6) | `Fitout.loungeChair` shape `club` | 40 | 28 | 1,120 |
| Low table, A7 top on legs | `LOUNGE_GROUPS`, LOUNGE_LOW_HALF | `Fitout.loungeTable` `{ top, trim, legs }` | 40 | 7 | 280 |
| Brass table lamp, detailed | LAMP_INSET corner | `Fitout.lamp` `kind = "brass"` (base, stem, collar, shade, cap, finial) | 8 | 7 | 56 |
| Drinks (B4), candles (B9), menus (B6) | on each table | Props | 15 | 7 | 105 |

**Lounge chair**, 2.6 square: a plinth on a toe recess with 4 brass sabots (5); a frame body (1); rolled arms
(arm body, roll, front panel, welt × 2: 8); a back body and a back cushion (body, panel, welt) with 4–6 tufts
(9); a loose seat cushion as A5 (the Seat in it: 4); a throw cushion (A14: 1); an A6 panel (1). About 40.

The arms stay 0.5 or less at this size (UMBRA's 0.8 arms were the user's choice for 4 × 4 chairs; G4-3).
**Lights:** Lamp × 7 (5 now: +2). Systems.Sound reads `LOUNGE_GROUPS`, so the HWA emitters go from 5 to 7:
trace their audio lines.

### 3.5 HWA lower: UMBRA-door nook and the bookcase hint (new Lower/Nook; the leaf's parts in Lower/Umbra)

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Reading armchairs, leather (Q1) | `NOOK_READING`, one each side, facing the side table | `Fitout.loungeChair` shape `wing`, CLUB_CHAIR_HALF | 42 | 2 | 84 |
| Side table | `NOOK_READING` | `Fitout.counterTable` low, or `loungeTable` `{ legs }` | 30 | 1 | 30 |
| Floor lamp | by the table, wall side | `Fitout.floorLamp` | 12 | 1 | 12 |
| Rug | `NOOK_RUG` (walkable, not registered) | `Fitout.rug`, f {field = HwaSeat, band = Upholstery, line = Brass} | 24 | 1 | 24 |
| Glass case (ceramics or whisky) | `NOOK_DISPLAYS[1]` (north of the door) | `Fitout.vitrine` + props | 50 | 1 | 50 |
| Plant group | `NOOK_DISPLAYS[2]` (south) | 3 pots with `Fitout.tree` (UMBRA pot pattern) | 25 | 3 | 75 |
| Waiting bench, 3 seats (A10 lift seats) | `NOOK_BENCH` | `Fitout.loungeBanquette` `{ backH, lo = "arm", hi = "arm", liftSeat }` | 55 | 1 | 55 |
| Picture light over the bookcase (item 9) | the wall over `UMBRA_DOOR`, HWA face | `Fitout.pictureLight` | 8 | 1 | 8 |
| Warm glow from one shelf (item 9) | **on the leaf**, inside the `Bookcase_Hwa` chunk (Lower/Umbra) | a Glow strip under one shelf, with its light | 2 | 1 | 2 |
| Light leak along the door's edge (item 9) | the jamb on the HWA face, fixed (not on the leaf) | a thin Glow line, no light | 2 | 1 | 2 |
| F8 tilting book (the click is phase 6) | one book on a bookcase, named `Lever`, with an attribute | Props.book | 1 | 1 | 1 |

- The shelf glow is on the leaf, so `Walls.park` and `swing` must carry it. Build it into the leaf's chunk, or
  hang it under the Books' `Carry` ObjectValue (the existing precedent).
- The leak is warm Glow at low value, not violet: violet is ECLIPSE's (F14, item 6).
- Keep the door's width-12 target (layout.md, item 2).

### 3.6 HWA lower: extras (new Lower/HwaExtras) — all (plan pending) unless noted

| Piece | Proposed spot (to check in render_plan.py) | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Lit dry-aging cabinet with hanging cuts and a salt-brick back wall | the west pocket between west rooms 2 and 3 (x 5–36, y 104–136, round column A2), on the perimeter wall | `Fitout.vitrine { rails }` + salt bricks (a 0.5 grid, toned) + Props cuts (Beef, Pork fat caps) | 110 | 1 | 110 |
| Lit soju/makgeolli fridge | the same pocket, or the SW pocket by the glass bar (x 5–42, y 5–40, round A1) | `Fitout.vitrine { shelves }` + bottles (BarSoju, Ceramic makgeolli) | 65 | 1 | 65 |
| Kimchi fridge (E8), lit, with jars | "by the service area": the core's west face by the service lift door, off the staff lane | `Fitout.vitrine` + jars | 40 | 1 | 40 |
| Slatted walnut screens | `HWA_SCREENS`: the A2 pocket's two wings, west of the reading nook, between the glass bar and open table 1 | `Fitout.slatScreen` | 16 | 4 | 64 |
| Planters | `HWA_PLANTERS`: two at the light shaft's base, the A1 pocket's two south corners, the nook screen's foot | `Fitout.planter` | 20 | 5 | 100 |
| Wall shelving with onggi jars, ceramics, books | the south wall east of the glass bar (cove run), the west pockets | `Fitout.wallShelves` + Props | 45 | 3 | 135 |
| Korean tile floor inlay with the HWA logo in brass (E6) | the stair foot (`ARRIVAL_LOWER`), flush on the floor | a structural inlay (rings, tiles, a brass "화 HWA" SurfaceGui plate) | 40 | 1 | 40 |
| Byeongpung screens (A17) | behind the west-room seats along the back walls (9.7 clear) where they fit | a folding screen of 6 panels (frames, painted fabric panels); `BYEONGPUNG` fits 8, built in Lower/Rooms (build-design.md) | 15 | 8 | 120 |
| Floor seating (A16) | item 21: a raised platform in place of west room 2's second table (`WEST_PLATFORM`, layout.md "Item 21") | `Fitout.platform`, `soban`, `floorCushion`, built in Lower/Rooms (build-design.md step 3, about 62 parts) | — | — | — |

### 3.7 HWA lower: private rooms detail (E3; Lower/Rooms)

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Credenza / sideboard (A9 drawers, brass pulls) | each room's back wall (layout.md: 4.7 clear for 2 deep); (plan pending) | `Fitout.sideboard` | 30 | 8 | 240 |
| Coat rack | by each screen gap, inside | Props or `Fitout.coatRack` (a post, a base, hooks, 1–2 coats) | 10 | 8 | 80 |
| Wall art piece per room | a side wall | Props.frame (F5's) in walnut and Screen fabric | 5 | 8 | 40 |
| Hanji sliding-door detail (kumiko) | every screen and leaf | `Fitout.screen` `opts.kumiko` | +20 a room | 8 | 160 |
| Call button on each table (B5) | counted in §3.1 | — | — | — | — |

### 3.8 HWA lower: all-zone items and the downlights

| Item | Est. | Notes |
|---|---|---|
| I2 wall panelling (walnut slats with brass reveals) on the private rooms' back walls and the bar-lounge wall | 600 | the biggest single item; scale it to taste |
| I3 skirting and crown mouldings | 60 | |
| I5 column cladding: brass bands and stone bases on A1, A2, A3, B1, B3 (B2 is cruciform: bases only) | 40 | structural (Q11) |
| I6 ceiling services: sprinklers, detectors, speakers, diffusers on a ~16 grid | 240 | plain blocks; clear of the downlights and hood rods |
| I7 exit signs (green; Q4) | 15 | |
| I9 threshold strips (glass bar door, room gaps, the flush door) | 10 | |
| I4 door hardware (the glass bar door, the service door) | 15 | |
| L4 staff-only signs | 6 | |
| K3 plants swaying (the nook group, the planters) | 0 | client-side tween; script ownership in Q3 |
| K4 stone-pot steam | 0 | a dolsot (stone pot) in each spread with a faint ParticleEmitter (default texture); script and values per Q3 |
| K2 water ripple | — | n/a: no water feature downstairs |
| Hidden downlights (item 5), `HWA_DOWN_SEATING` (16) + `HWA_DOWN_WALK` (10) | 2 × 26 = 52 | `Fitout.downlight`; a new Kit.Light `HwaDown` (§6) |

## 4. UMBRA (Lower/Umbra)

UMBRA keeps its own fabrics (item 7): TealVelvet, Lacquer, Gold, Walnut. Its tables are round (U1). Make its
stools square (`counter` kind), because §8's round exception covers its tables only.

| Piece | Where | Constructor | Est. | × | Parts |
|---|---|---|---|---|---|
| Club armchair (A13, A5, A6, A14) | the `UMBRA_CLUSTERS` seats (27) + one per banquette table (6) | `Fitout.loungeChair` shape `club`, CLUB_CHAIR_HALF, arms 0.8 (G4-3), seatD CLUB_SEAT_D, the UMBRA finishes (UmbraSeat, UmbraFrame, UmbraGold) | 45 | 33 | 1,485 |
| Two-seat sofa | `UMBRA_CLUSTERS[6]` (the item 18.7 fix: armchairs at its ends) | `Fitout.loungeChair { n = 2 }` | 70 | 1 | 70 |
| Round table, A7 | 8 clusters (cluster 1 becomes the card table) + 6 banquette tables | `Fitout.roundTable` opts {top, collar, spider, base} | 30 | 14 | 420 |
| Card table (F4), square, TealVelvet baize (§5) | replaces cluster 1's round table (164.5, 28.5): 4 seats kept, same footprint (2 × CLUB_TABLE_HALF) | `Fitout.counterTable` low + props (cards, chips, a lamp) | 55 | 1 | 55 |
| Booth, A11 | `UMBRA_BOOTH_X` | `Fitout.booth` with pad, tuft, rail {Lacquer, Gold}, welt, top (round, A7), trim Gold; plinth with no light | 170 | 3 | 510 |
| Banquette runs, A12 | `UMBRA_BANQUETTES` | `Fitout.loungeBanquette` `{ spans, shelf, tuft, throws }` (glass run: low back, Gold cap) | 100 | 2 | 200 |
| Bar, C2/C3/C4/C5 + bar detail | `UMBRA_BAR`, `UMBRA_BACK` | `lowerBars().Umbra.detail` (body BlackStone, top BlackStone, bumper TealVelvet, kick Gold), `backBar { mirrors }`, beerTower | 160 | 1 | 160 |
| Bar stools with backs (C8) | `UMBRA_STOOLS` | stool kind `counter`, `{ back, swivel }`, Lacquer frame, Gold trim | 54 | 7 | 378 |
| Bar props: tools, cocktail station, bitters, brass foot rail (exists), a bell | the counter and under-bar | Props | — | — | 80 |
| Fringe lamp on every table (F6) | `umbraTables()` (18) | `Fitout.lamp kind = "fringe"`: Gold base, stem, a Screen-fabric shade, 8–10 fringe strips | 12 | 18 | 216 |
| Candles in glass (B9) | each table | `Props.teaLight` | 3 | 18 | 54 |
| Drinks (B4), menus (B6) | each table | Props | 8 | 18 | 144 |
| Baby grand piano corner on a rug with a lamp | (plan pending, Q2) | `Fitout.piano` + `Fitout.rug` + `Fitout.floorLamp` | 90 | 1 | 90 |
| Library wall with a rolling ladder | (plan pending, Q2) | `Fitout.wallShelves` + books + a ladder (rail, stiles, rungs, wheels) | 200 a run | 2 | 400 |
| Glass humidor and whisky display with decanters | proposed: the free partition face x 162–168, between the parked speak-door leaf and the back-bar; check the route from the speak door | `Fitout.vitrine` + decanters (opaque BarBrown: no transparent behind Glass) + cigar boxes | 65 | 1 | 65 |
| Fireplace (F3, rec) | (plan pending, Q2) | `Fitout.fireplace` | 30 | 1 | 30 |
| Gramophone or record console (F2) | (plan pending): a small footprint, e.g. by a glazed corner's potted tree | Props.gramophone + a console | 40 | 1 | 40 |
| Salon-hung art in gold frames (F5) | the partition face above the banquette and over the back-bar's ends; the west wall above the spine (wall-hung, so no floor) | Props.frame (Gold frame, Lacquer or Screen canvas) | 3 | 20 | 60 |
| Wicker ceiling fans, turning (F7, K5) | in coffer bays clear of the chandeliers (UMBRA_CHANDELIER_CLEAR) | `Fitout.ceilingFan`; turning needs a client script (Q3) | 14 | 4 | 56 |
| Ceiling finish (deferred nit) | between `UMBRA_COFFERS` | panels in the coffer bays (Q5) | 2 | 20 | 40 |
| I10 mullion detail on the tinted runs (sill, shade pocket, rolled blinds) | UMBRA's south and east glass bays | Fitout / Club pattern | 4 | 30 | 120 |
| I3, I5 (C1), I6, I7 | | | | | 80 |
| K3 potted trees swaying, K4 stone-pot steam | | client-side (Q3) | 0 | — | 0 |

The existing chandeliers (160), rugs (168), bulkhead, coffers, pilasters, sconces, trees and bookcase doors stay.
About 440 of UMBRA's current 1,039 parts are replaced: the club seats, tables, booths, banquettes, bar, stools,
lamps and tumblers.

## 5. Palette and Finish

**New Palette entry (approved in principle; b1 picks the value, the user sees it at the end review):**
- `CharcoalWool = { Fabric, rgb(62, 60, 58) }`: darker than the Charcoal walls (86, 82, 78), so the seats read
  against them; warmer than Hood (26, 25, 24). Proposal only: b1 should test it under the HWA downlights.

**New Finish entries that point at existing Palette entries** (role names, as 5c1's ClubSeat…ClubThrow; report
them to the director):

| Finish | Palette | Use |
|---|---|---|
| HwaSeat | CharcoalWool | HWA upholstery: chairs, stools, lounge chairs, the bench, the bar bumper |
| HwaPiping | Hood | welts, piping and tufts on charcoal |
| HwaTrim | Brass | sabots, collars, footrings, pulls, inlays, bezels |
| HwaJoinery | Oak | A3 tenon ends on walnut |
| HwaTop | BlackStone | tables and the bar top |
| HwaThrow | Upholstery (opaque cream) | A14 throws in HWA (colour only from fire, food and plants, §7) |
| HwaMirror | Water | C5 mirrors (opaque: the glass bar) |
| SaltBrick | Pork (Marble 222, 176, 164) | the aging cabinet's salt-brick wall: a food tone, no new colour |
| UmbraPiping | Gold or Lacquer | UMBRA welts and tufts |
| UmbraThrow | Upholstery | A14 in UMBRA |
| UmbraMirror | Water | the UMBRA back-bar's C5 mirrors |

**Need the user (via the director):**
1. **Nook leather (Q1).** `ClubLeather`'s comment says "ECLIPSE seating only". Options: (a) widen it to the
   nook; (b) a new brown leather (e.g. `{ Leather, rgb(92, 58, 38) }`); (c) charcoal wool (no change).
2. **Exit-sign green (I7, Q4).** No green self-lit entry exists, and §7 allows no painted accents. A small
   `ExitGreen = { Neon, rgb(40, 160, 90) }` would be the one life-safety exception. 5c3 needs it too.
3. **UMBRA ceiling finish (Q5).** It's `Finish.UmbraCeiling` (Charcoal) today: a Finish change.
4. **Compositions** (a Palette colour in another material, like `ShaftCore`): onggi glaze (Walnut's colour in
   SmoothPlastic or Slate), a whisky colour in opaque glass (`BarBrown` exists: reuse it). Only onggi is new.
5. **Card-table baize.** A green baize is a painted accent (§7). Rec: TealVelvet as the baize, so no new
   entry (b1 can decide; ask only if green is wanted).

## 6. Lights

| Light | Kit.Light | Count | Shadows | Notes |
|---|---|---|---|---|
| Hidden HWA downlights (item 5) | new `HwaDown` (16) and `HwaWalkDown` (10): the starting values are layout.md's (SurfaceLight Bottom, Range 20, Angle 60, Brightness 1 and 0.5), measured against README §9 ("dark and intimate, but readable") | 26 | b1's, measured in Studio (proposal: on over the seating, off over the walkways) | positions are in render_plan.py (`HWA_DOWN_SEATING`, `HWA_DOWN_WALK`) |
| Grill tables | HoodLight, EmberLight (unchanged) | +7, +7 | as now (on) | item 4: they move with the tables |
| Bar-lounge lamps | Lamp | +2 | as now | |
| Nook floor lamp, piano lamp, card-table lamp | Lamp | +3 | on (as Lamp) | |
| Picture light (item 9) | new `PictureLight`: SpotLight down, Range ~4, Angle ~60 | 1 | off (small accent) | |
| Bookcase shelf glow (item 9) | reuse `BackBar` | 1 | off | on the leaf |
| Aging cabinet, soju fridge, kimchi fridge, humidor, nook case | reuse `CaseGlow` | 5 | off | |
| Fireplace | reuse `EmberLight`, or a new `Fireplace` PointLight (Range ~10) | 1 | on | flicker: Q3 |
| UMBRA fringe lamps | Lamp (they replace today's 18 lamp lights) | 0 | as now | |
| Candles (B9) | none: `Props.teaLight` has no light | 0 | — | dozens of tiny lights aren't worth it |

About +55 lights. Shadowed: about +20, or about +45 with the downlights on. The shadow choice goes to the user,
as in item 15.

## 7. Plan work still needed (render_plan.py first, both checks, re-render, export)

Every item here needs constants and walkability targets where it has seats, or a keep-clear note where it
stands by a route. Do these after the downlight constants (`HWA_DOWN_*`) are committed.
- HWA: `AGING_CABINET`, `SOJU_FRIDGE`, `KIMCHI_FRIDGE`, `HWA_SCREENS`, `HWA_PLANTERS`, `HWA_SHELVES`,
  `ROOM_SIDEBOARDS` (one per room, back wall), `BYEONGPUNG`, `HWA_INLAY`, `HWA_LOUVRES`, `HWA_DUCT`.
  Candidates: the west pocket (x 5–36, y 104–136, column A2) and the SW pocket (x 5–42, y 5–40, column A1),
  which no route crosses; the south wall east of the glass bar; the core's west face by the service door, off
  the staff lane (6).
- UMBRA: `UMBRA_PIANO`, `UMBRA_LIBRARY`, `UMBRA_HUMIDOR`, `UMBRA_FIREPLACE`, `UMBRA_GRAMOPHONE`,
  `UMBRA_CARD_TABLE` (a flag on cluster 1), `UMBRA_FANS`, `UMBRA_ART`.
  - UMBRA's floor is full: clusters about 3 apart (U10) and the 12-wide spine on the west wall.
  - The library wall and the fireplace both want the west wall, which the spine runs along. See Q2.

## 8. Build order (chunks matching Build.ZONES and Build.PROPS)

Under 5s, each zone and each Props folder is one checksum row. So the zone is the unit of the diff: keep the
untouched zones' rows identical. ECLIPSE is untouched.

0. **Kit and families, unparented.** `CharcoalWool`, the Finish entries, Kit.Detail (chair, lounge chair,
   grill A8, hood, setting, vitrine, piano and the rest, each with its reason), Kit.Light (`HwaDown`,
   `PictureLight`). Then the new constructors, with an unparented part count per family against §3. Check that
   the slice and the main floor stay byte-identical (no option given = old output).
1. **Lower/Rooms + Props** (the biggest): `Tables.westRooms` from `WEST_ROOM_TABLES`; the N4 extra table;
   `screenFront` with a gap list and kumiko; Korean chairs; grill A8; detailed hoods; sideboards, coat racks,
   art; the full settings.
2. **Lower/HwaOpen + Props** (new zone): the 2 open-floor tables with rod hoods and their settings.
3. **Lower/Communal + Props:** stools, counter and trench detail, ducts, louvres, settings.
4. **Lower/Bar + Props:** C2/C3/C4/C5, stools, the tasting boards, bar props.
5. **Lower/BarLounge + Props:** 7 groups (LOUNGE_SEAT_OFF 4.6), lounge chairs, tables, lamps, drinks. Trace
   the Sound zone's lines (7 emitters).
6. **Lower/Nook + Props** (new zone): armchairs, side table, lamp, rug, case, plants, bench, the picture light,
   the leak. The shelf glow goes in step 9 (the leaf is in Lower/Umbra).
7. **Lower/HwaExtras + Props** (new zone): the aging cabinet, fridges, screens, planters, shelving, inlay,
   byeongpung.
8. **Lower/HwaCeiling** (new zone, so the locked HwaCoves row stays put): the downlights and the I6 services.
   Plus the I-items on HWA walls and columns, in the zones whose walls they're on, or in a Lower/HwaDetail zone.
9. **Lower/Umbra + Props:** the overlap fix (item 18.7), lounge chairs, sofa, tables, the card table, booths,
   banquettes, bar and stools, lamps, candles, the extras once placed, fans, the ceiling finish, the mullion
   detail, the bookcase shelf glow and the F8 lever.

New Build.ZONES order: `..., { "Lower", "Bar" }, { "Lower", "Communal" }, { "Lower", "BarLounge" },
{ "Lower", "Rooms" }, { "Lower", "HwaOpen" }, { "Lower", "Nook" }, { "Lower", "HwaExtras" },
{ "Lower", "HwaCoves" }, { "Lower", "HwaCeiling" }, { "Lower", "Eclipse" }, { "Lower", "Umbra" }`.
Build.PROPS gets HwaOpen, Nook and HwaExtras.

**Structural lock (5s):** new architectural pieces use `Kit.structural`: the E6 floor inlay, the I5 column
cladding, the I2 panelling and I3 mouldings, the UMBRA ceiling finish, and the I10 mullion detail.
Borderline cases for the director: the E5 ducts (like coves: lock), the fireplace surround (built-in:
lock?), the library wall (like the bookcases and back-bars: unlocked).

## 9. Part totals

| Area | New parts (est.) |
|---|---|
| HWA grill tables (15), chairs (60), hoods, settings | 5,130 |
| Private-room detail (E3, kumiko) | 520 |
| Communal | 2,111 |
| Glass bar | 630 |
| Bar lounge | 1,561 |
| Nook and bookcase hint | 343 |
| HWA extras | 666 |
| HWA all-zone items and downlights | 1,042 |
| **HWA lower gross** | **about 12,000** |
| Replaced in HWA (Bar 107, Communal 170, BarLounge 110, Rooms 473) | −860 |
| **HWA lower net** | **about +11,150** |
| UMBRA new (§4 table) | about 4,750 |
| Replaced in UMBRA | about −440 |
| **UMBRA net** | **about +4,350** |
| **5c2 net** | **about +15,500** (range 13,500–19,000) |
| Dalbit after 5c2 | about 28,500 |
| With the context (8,930) | about 37,500 of 80,000 |

The swing items: I2 panelling (600), the library books (about 350), the settings (about 1,800 in all), the
lounge chairs (about 2,700 in all). Each can be scaled without changing the families.

## 10. Questions

**Answered (the user, 2026-10-29, all as recommended; brief 08 §2 item 19):** Q5 UMBRA ceiling Lacquer with a Gold reveal; Q1 the nook's armchairs in a new cognac leather (b1 picks the value, shown at the end review); Q4 a new small, dim ExitGreen; Q3 one shared client motion script written in 5c2, which 5c3 extends (ClubRig stays separate). The director agreed b1's items: Finish role names are reported, not asked; E7's louvres go in the duct over the trench; Club.beerTower stays in Club; the lock cases for the new pieces are settled at the 5c2 build by the 5s rule. Q2 (UMBRA placement) went to the user as round 4 with the crops in layout.md "Extras". Decided by b1: the 7 trench downlights sit in the duct's underside between its louvres (layout.md "Extras").

### For the user (via the director): the briefs leave these open

- **Q1. The nook's leather armchairs.** (a) widen ClubLeather to the nook; (b) a new brown leather Palette
  entry; (c) charcoal wool like the rest of HWA (no change). Rec: (b), a warm cognac against charcoal, if the
  user wants leather to read as leather. Otherwise (c).
- **Q2. Where UMBRA's piano corner, library wall and fireplace go.** UMBRA has no free floor (3-stud aisles,
  U10), and the west wall carries the 12-wide spine. Options:
  - (a) Trade one or two small clusters for the piano corner: cluster 4 (201, 28.5, 2 seats) and/or cluster
    3. That's −2 to −4 seats.
  - (b) A shallow library wall (about 1.2 deep) on the west wall either side of the bookcase door. This needs
    either an exception that narrows the spine to about 10.8, or the west clusters moved east by the shelf
    depth (a plan change; the 3-stud aisles may not survive).
  - (c) The fireplace on the west wall, between the door's parked leaf and the partition. It has the same
    spine conflict as (b), so it may take a cluster's place instead.
  - (d) Drop any of the three that don't fit.
  - b1 should survey with render_plan.py first and bring crops. This is the one item that may cost seats.
- **Q3. Client-side motion in 5c2.** Brief 08 puts the flicker script (K1) with 5c3's effects. But 5c2's
  zones need motion too: the fireplace's flicker (F3), the fans turning (F7, K5), the plants swaying (K3) and
  the stone-pot steam (K4), which are "all zones" items. Does 5c2 write the shared client script (values in
  Kit) for 5c3 to extend? Or do these stay static until 5c3? Rec: 5c2 writes it, small and shared.
- **Q4. The exit-sign green** (I7): a new `ExitGreen` Neon entry, the one exception to §7's no-painted-accent
  rule. Rec: yes, small and dim.
- **Q5. UMBRA's ceiling finish** between the coffers (the deferred nit): (a) Lacquer (one dark lacquered
  ceiling with the coffers); (b) Gold-leaf panels in each coffer bay; (c) TealVelvet fabric panels; (d) keep
  Charcoal. Rec: (a), with a Gold reveal line, as the bulkhead.
- **Q7. Onggi glaze:** a Walnut-colour SmoothPlastic composition (a Finish change), or reuse an existing
  entry as is (BlackStone or Bark). Rec: the composition. **Answered (item 21): the composition (rec),
  Finish `Onggi` (build-design.md step 2).**
- **Q8. A16 floor seating** (bangseok and soban, "where they fit"): layout.md's grid search found no room for
  more tables. Options: (a) convert one west room's second table into a floor-seating platform (seats stay
  about 4); (b) drop A16 in HWA. Rec: (b) unless the user wants it. **Answered (item 21): (a), against rec;
  west room 2 (layout.md "Item 21").**

### For the director (process, not design)

- **Q9. Finish entries that only name existing Palette entries** (§5 table): report them as 5c1 did, or ask
  each one?
- **Q10. E7 "wall-mounted extraction louvres at the trench grill":** there's no wall at the trench. Options:
  on the core's north face, facing the counter across the 13.4 lane; or louvred panels in the E5 duct over the
  trench. Rec: in the duct (b1 can decide if the director agrees).
- **Q11. Structural lock borderline cases:** the ducts, the fireplace surround, the column cladding (§8).
- **Q12. `Club.beerTower`'s home:** call it from Club, or move it to Fitout.

### b1 can decide inside the briefs' answers

- **Opt-in, everywhere:** the Korean chair, the detailed grill table and hood, and the full setting are on only
  in HWA. 5c3 switches the main floor, terrace and wing on. The slice's checksum stays exact.
- **Shapes:** no round stools or tables in HWA lower (§8; item 16 is ECLIPSE only). UMBRA's tables stay round
  (U1); UMBRA's stools are square.
- **§8's "no thin spindly legs":** the user chose slim tapered legs (item 7). Record it as an amendment to §8
  in the README and DECISIONS, not as a question.
- **Chair sizes and heights:** chair backs at the table top (README §11). Seat heights: SEAT_Z for chairs,
  lounge chairs and communal stools; BAR_SEAT_Z for the bar stools.
- **The card table:** convert cluster 1's table, keeping its 4 seats.
- **The humidor:** in the partition slot x 162–168, after a walkability check.
- **The trench ledge's form, the throw fabric and the sit-zone tone**: b1's choices.
- **Glass drawing order:** opaque bottles, mirrors and decanters inside or behind any Glass (the glass bar,
  vitrines). The vitrines' own glass faces show only opaque contents.
- **Downlight positions** come from render_plan.py (26 in b3c502a: 16 over the seating, 10 over the walkways). Their Kit.Light values, and which of them cast shadows, are b1's, measured in Studio against §9 (the director, 2026-10-29). The F19 reading is confirmed: the 7 flush downlights over the trench stay.
- **The F8 lever:** one book on the HWA bookcase door's outside shelf, named `Lever`, with an attribute.
