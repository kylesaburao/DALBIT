# gust-lobby fine design: the block's margin, the threshold, the arrival axis

Fable design pass for gust-lobby, 2026-11-12, against `docs/detail-notes/64/fitout/gust-lobby/plan.md` at main
5392b587d. Design only: nothing here is built. Sources read: the plan's sections 2 to 9, the fit-out brief,
`pieces.rs`, `Hall.luau`, `Circulation.luau`, `Core.luau`, `Fitout.luau`, `Raft.luau`, `Surfaces.luau`, the Kit values
they name, README opening and sections 1, 4, 5 (start), 7 and 12. The advisor tool was rate-limited for this pass, so
no second review was taken.

## 0. Conventions every table uses

**Frame.** Tower-local x, z as the plan's section 2 (+z toward the stadium), heights above b6's floor top (the slab, 0).
The local-to-plan map is a mirror (its determinant is -1), so an implementer turns a "faces" direction into a
`Frame.yaw` by mapping the facing vector through `layout.rs`, never by adding angles.

**Anchors (read from b6's and the move's rows at build time; the numbers are today's design values).**

| Symbol | Meaning | Design value |
|---|---|---|
| `S.x0, S.x1, S.z0, S.z1` | the core shell's outer rect | -20.02, 20.02, -26.02, 26.02 |
| `Sc` | the shell's centre | (0, 0) |
| `W.x0, W.x1` | the landing walk's west and east edges | -42, -30 |
| `L.z0, L.z1`, `Lc` | the landing's z edges and its centre z (the core door's axis) | -6, 6, 0 |
| `B.z0, B.z1` | the block's south and north edges (2 inside the cross aisles) | -50, 34 |
| `B.x0`, `B.x1` | the block's west edge (`W.x0 - 18`) and east edge (2 inside the east link) | -60, 48 |
| `R.x0, R.x1` | the portal route's edges (the same walk, south of the cross aisle) | -42, -30 |
| `A.z0, A.z1` | the arrival axis's z ends | -200, -66 |
| `G` | the street-face glass line | z -215 |

Every position below is given as an offset from one of these, with the design value in brackets.

**Floor datums.** `T` = `Kit.Detail.FINISH_T` (0.2): the top of a tile field. Two classes of piece:
- **Built-ins** stand on the slab (0) in a hole of the tile field, the tiles stopping a half `JOINT` short: walls,
  the shell lining, the desk, troughs, tall screens, channel basins, the mat.
- **Furniture** stands on the tile top (`Frame.origin.z = T`): benches, consoles, planters, stools, lamps, rugs, the
  low table, the standing lanterns' plinths excepted (they stand in a basin).
Heights in a built-in's row are above the slab; in a furniture row above `T`.

**Finish roles (the plan's section 9 rule; no new Kit value).**

| House finish | Here | Key |
|---|---|---|
| LiftHallStone, BlackStone | dark stone: wainscots, plinths, kicks, desk tops, kerbs, cubes, plates | `P:BlackStone` |
| LiftHallWalnut on linings, screens, rafts, frames | oak | `K:SeoulTowers.TowerOak` |
| LiftHallWalnut on the margin's benches and consoles | walnut (section 9: beside the lift hall only) | `P:Walnut` |
| LiftHallBacking (matte black) | the same dark stone as a 0.05 sheet | `P:BlackStone` |
| LiftHallFloor (pale polished top), planter lips | pale marble | `K:SeoulTowers.TowerPlinth` |
| Brass lines, collars, caps, pulls | titanium, the hall's one accent | `K:SeoulTowers.TowerAccentMetalGust` |
| Hanji, LanternPaper | lit paper, always inside a frame | `K:SeoulTowers.TowerHanji` |
| Glow (hidden light strips) | | `P:Glow` |
| Concrete (wall cores, seokdeung) | | `K:SeoulTowers.TowerConcrete` |
| Water | | `K:SeoulTowers.TowerWater` |
| Soil | gravel mulch (conflict 5) | `K:SeoulTowers.TowerRock` |
| Foliage, culms and tufts, bark | | `TowerLeaf`, `TowerBamboo`, `TowerTrunk`, `TowerAzalea` |
| Ceramic (moon jar), jar mouth | pale marble, dark steel (conflict 5) | `TowerPlinth`, `K:SeoulTowers.TowerSteel` |
| Grate (raft hangers) | | `K:SeoulTowers.TowerSteel` |
| Mat pile | | `P:CharcoalWool` |

**Kit values named by symbol** (read them from Kit, never copy): `WAINSCOT_H` 2, `SLAT_W` 0.3, `SLAT_D` 0.4,
`SLAT_PITCH` 0.8, `BACK_T` 0.05, `CLAD_D` 0.45, `FRAME_W` 0.6 (all `Kit.LiftHall`); `KICK_H` 0.4, `KICK_D` 0.3,
`RECESS` 0.15, `LEDGE_T` 0.25, `BRASS_LINE` 0.3, `BRASS_LINE_D` 0.1, `WORDMARK_T` 0.1, `WORDMARK_WASH_D` 0.6,
`KERB` 0.4, `CUBE_LOW` 1.4, `CUBE_HIGH` 2.8, `JOINT` 0.1, `SEAM_W` 0.1 (`Kit.Detail`); `COUNTER_Z` 3.6, `SEAT_Z` 1.2,
`LOBBY_BENCH_D` 1.6, `LOBBY_CONSOLE_D` 1.5, `HWA_SCREEN_T` 0.8, `PAVING` 8, `CHANNEL_CUBE` 3.2, `RAFT_T` 1 (`Plan`).

**Shared pieces used, at these sizes** (`pieces.rs` table names; counts follow the house constructor's rule):

| Piece | Size here | Parts | Makeup |
|---|---|---|---|
| bench | 8 long x 1.6 deep | 10 | 2 plinths (block, kick, batten each), 2 slats, 2 Seats |
| console with jar | 8 x 1.5, top at `COUNTER_Z` | 19 | kick, 2 ends, body, 9 slats, top, jar 5 |
| planter with tree | 4 x 4 x 2 high, tree 16 | 25 | kick, 4 walls, 4 lips, soil, tree 15 |
| bamboo planter | 2.4 x 2.4 x 2 | 32 | planter 10, clump 20, 2 titanium collars |
| slat screen | 9.8 long x 10 high x 0.8 | 16 | plinth, frame 4, 11 slats |
| low table (A7) | 3 x 6 | 36 | as ported |
| rug | as given | 24 | as ported |
| counter stool, backless | house size | 33 | as ported |
| table lamp | house size | 6 | as ported, `kit:Lamp` |
| seokdeung | base 1.6 | 11 | as ported, `kit:Seokdeung` |
| hanji lantern, standing | 2.4 square x 6 high on a 2 x 2 plinth | 21 | 4 posts, 12 rails, paper, lid, foot, plinth, plinth kick |
| raft with hangers | as given | see row | fascia 4, slats x 3, diffuser, top panel, hangers x 4 |
| downlight | house size | 5 | ring 4, glow |
| tile field | 8 x 8 on the hall's one grid (origin local 0, 0) | 1 a tile | |

Package-local part lists are spelled out where they occur.

## 1. The reserved block's margin

Suggested elements (one fingerprint each): `margin.concierge`, `margin.west`, `margin.flanks`, `margin.south`,
`margin.east`, `margin.lining_s`, `margin.lining_e`, `margin.lining_n`, `margin.floor`. Keep-outs reserved first: the
shell rect, the landing, the walk, the two 6-wide cut-throughs at `Lc - 24..Lc - 18` and `Lc + 18..Lc + 24` west of
the walk, the post lantern spots (section 1.9).

### 1.1 Concierge (x `W.x0 - 18..W.x0`, z `Lc - 18..Lc + 18`)

**Back wall** (package-local `concierge_wall`; built-in). Footprint x `W.x0 - 18..W.x0 - 16` (-60..-58), z `Lc +- 18`,
0 to 14. Its east face looks at the core door, 62 from the spawn.

| Part group | Position and size | Finish | House counterpart | Parts |
|---|---|---|---|---|
| Core | x -59.55..-58.45, z -18..18, 0..13.8 | TowerConcrete | the core's wall | 1 |
| Cap | x -60.15..-57.85, z -18.15..18.15, 13.8..14 | TowerOak | panelling crown | 1 |
| End caps (z -18 and 18) | wainscot return 2 wide, `CLAD_D` thick, 0..2; oak end panel over it 2..13.8 | BlackStone; TowerOak | `ConsoleEnd` | 4 |
| East wainscot | 6 panels 6 long (0.1 seams), `CLAD_D` deep, 0..`WAINSCOT_H` | BlackStone | `cladWall` Wainscot | 6 |
| East ledge | z -18..18, 0.6 deep, 2..2.25 | TowerOak | console top line | 1 |
| East backing | two 0.05 sheets on the core: 2.25..8.2 and 8.2..13.8 | BlackStone | `SlatBacking` | 2 |
| Hanji bays, 6 at 6 centres (z -15, -9, -3, 3, 9, 15) | each: frame outer 5.7 wide, 2.4..8.2, members `FRAME_W` x `CLAD_D` (4); paper 4.5 x 4.6 x 0.1 at mid-depth, 3.0..7.6 (1); lattice 0.15 x 0.15 in front of the paper, 3 upright and 2 level (5) | TowerOak; TowerHanji | `Core.hanjiPanel` | 60 |
| Upper slats | 45 at `SLAT_PITCH`, 8.2..13.8, `BACK_T` off the core; the 25 that cross the plate's hole (z +-10.15, 8.85..13.15) are two stubs each | TowerOak | `cladWall` Slat | 70 |
| Wordmark plate | 20 x 4, z -10..10, 9..13, from the core's face to `WORDMARK_T` proud of the slats (0.55 thick) | BlackStone | `Fitout.wordmark` | 1 |
| Plate border | 0.15 wide, 0.05 proud of the plate, round its edge | TowerAccentMetalGust | brass line | 4 |
| Light rails, above and below the plate | each: a 0.2 x 0.2 rail 20 long, `WORDMARK_WASH_D` out from the plate face, at 13.25 and 8.75 (1); 5 arms 0.1 square back to the wall at z -8, -4, 0, 4, 8 (5); 5 glow strips 3 long x 0.1 on the rail's plate side (5) | TowerAccentMetalGust; Glow | `Fitout.pictureLight` | 22 |
| West wainscot | as the east | BlackStone | | 6 |
| West backing | one sheet 2..13.8 | BlackStone | | 1 |
| West slats | 45, 2..13.8; the 11 crossing the zone sign's hole (z +-4.15, 5.35..7.65) are two pieces each | TowerOak | | 56 |
| **Wall** | | | | **235** |

Signs on it: `달빛 MOONLIGHT` on the plate's east face (style `plate`, font `LabelFont`, one row; at 4 high the
reader's line is 2.64 and `Kit.fitLine` keeps a 0.68 margin all round and shrinks the row to the width, so nothing
touches an edge). The west hole takes the signs file's `안내 CONCIERGE` plate (8 x 2, centre 6.5).

**Desk** (package-local `concierge_desk`; built-in; the house host desk drawn out to 24 and given a staff side).
Rect x `W.x0 - 10..W.x0 - 6` (-52..-48), z `Lc +- 12`, top at `COUNTER_Z`; guests stand east of it in the 6 clear to
the walk.

| Part group | Position and size | Finish | Parts |
|---|---|---|---|
| Kick | x -52..-48.3, z -11.7..11.7, 0..0.4 (set back `KICK_D` on the east and ends) | BlackStone | 1 |
| End blocks | x -51.85..-48.15, z -11.85..-8 and 8..11.85, 0.4..3.35 | BlackStone | 2 |
| Centre body | x -50.9..-48.6, z -8..8, 0.4..3.35 | BlackStone | 1 |
| Front slats | 20 at `SLAT_PITCH` over z -8..8, `SLAT_W` x `SLAT_D`, x -48.55..-48.15, 0.4..3.35 | TowerOak | 20 |
| Titanium line | on the front, z -11.85..11.85, 3.05..3.35, `BRASS_LINE_D` proud | TowerAccentMetalGust | 1 |
| Top | three slabs 8 long (0.1 seams), x -52..-48, 3.35..3.6, `RECESS` over the front and ends | BlackStone | 3 |
| Staff shelf | x -51.85..-50.9, z -8..8, 2.5..2.75; 2 gables 0.3 thick at z -2.7 and 2.7, 0.4..2.5 | TowerOak | 3 |
| Drawer pedestals, 2 | under the shelf at z -8..-5.4 and 5.4..8: carcass, 3 fronts, 3 pulls | TowerOak; pulls titanium | 14 |
| Props on the top (the house's `deskProps`, three stations at z -8, 0, 8) | 3 tablets on stands (foot, stem, tablet tipped toward the guest: 9); a call bell (3); 2 pen pots with 4 pens (10); a stone bowl with 5 mints (6); 2 card holders with 4 cards (10); a moon jar at z -10.5 (5) | titanium, BlackStone, TowerWater (tablet glass), TowerPlinth, TowerOak | 43 |
| **Desk** | | | **88** |

Counterpart: `Hall` host desk (`Fitout.block` with kick and brass line), `hallConsole`'s slats, `deskProps`.

**Other concierge pieces.**

| Piece | Position | Faces | Finish | Counterpart | Parts |
|---|---|---|---|---|---|
| 2 counter stools, backless (shared) | centres (-53.8, -10) and (-53.8, 10), behind the end blocks | +x | CharcoalWool seat, TowerSteel frame, titanium sabots | `Furniture.counterStool` | 66 |
| 2 table lamps (shared) | on the top at (-50, -11) and (-50, 11) | | titanium frame, TowerHanji shade | `Fitout.lamp` | 12 |
| 2 bamboo planters (shared) | x -57.9..-55.5, z -17.9..-15.5 and 15.5..17.9, against the wall's east face at its ends | | TowerOak box, TowerPlinth lip | `Circulation` lobby planter and `bamboo` | 64 |
| Raft (shared), 14 x 28 | x `W.x0 - 16..W.x0 - 2` (-58..-44), z -14..14, underside +24, hangers to the slab at 88: 14 slats along x at 2 centres (odd z), each with 2 titanium caps (42); fascia 4; diffuser 1; top panel 1; 6 hangers with turnbuckle and 2 nuts (24) | | TowerOak, titanium caps, Glow diffuser, TowerSteel hangers | `Raft.raft` | 72 |
| 6 downlights (shared) in the raft | (x -55 and -47) by (z -10, 0, 10), between slats, flush with the slats' underside | down | titanium ring, Glow | `Fitout.downlight` | 30 |
| **Concierge in all** | wall 235, desk 88, the rest 244 | | | | **567** |

Staff reach the desk's back from both ends: 7.5 clear between a bamboo planter (x -55.5) and the desk end's line
(x -48), then the 6-wide staff aisle x -58..-52.

### 1.2 West strip (x `W.x0 - 18..W.x0`; south z `B.z0..Lc - 24`, north z `Lc + 24..B.z1`)

The cut-throughs z -24..-18 and 18..24 stay clear: they join the walk to the west link past the wall's ends.

| Piece | South (z -50..-24) | North (z 24..34) | Faces | Finish | Counterpart | Parts |
|---|---|---|---|---|---|---|
| 2 slat screens a side (shared, 9.8 x 10 high), centre x `B.x0 + 0.4` (-59.6) | z -46..-36.2 and -35.8..-26 | one only: z 24.1..33.9 | | plinth BlackStone, frame and slats TowerOak | `Fitout.slatScreen` | 32 + 16 |
| Console with jar (shared), back to the screen | x -59.2..-57.7, z -40..-32 | x -59.2..-57.7, z 25..33 | +x | section 0 | `hallConsole`, `moonJar` | 19 + 19 |
| Table lamp (shared) on the console's end nearest the concierge | (-58.45, -33) | (-58.45, 26) | | titanium, TowerHanji | `Fitout.lamp` | 6 + 6 |
| Bench (shared), front at `W.x0 - 6` | x -49.6..-48, z -40..-32 | x -49.6..-48, z 25..33 | +x | plinth BlackStone, timber Walnut | `hallBench` | 10 + 10 |
| Planter with tree (shared) | x -52..-48, z -45..-41 (the bench's south end) | x -55..-51, z 27..31 (behind the bench; conflict 8) | | TowerOak box, TowerPlinth lip, TowerRock soil | `Fitout.planter` | 25 + 25 |
| **West strip in all** | | | | | | **168** |

Aisles: console front to bench back 8.1; bench front to the walk 6.

### 1.3 Landing flanks (x `W.x1..S.x0`)

Four bamboo troughs (package-local `trough`: the shared planter drawn long, plus clumps), x `W.x1 + 2..W.x1 + 6`
(-28..-24), 2 high, freestanding: 2 off the walk, 3.98 off the shell's door face, 6 off the landing.

| Trough | z | Length | Clumps (centres along z) | Parts |
|---|---|---|---|---|
| South outer | `B.z0 + 2..L.z0 - 24` (-48..-30) | 18 | 4 at -45.75, -41.25, -36.75, -32.25 | 94 + 11 |
| South inner | `L.z0 - 22..L.z0 - 6` (-28..-12) | 16 | 4 at -26, -22, -18, -14 | 94 + 11 |
| North inner | `L.z1 + 6..L.z1 + 16` (12..22) | 10 | 2 at 14.5, 19.5 | 54 + 11 |
| North outer | `L.z1 + 18..B.z1 - 2` (24..32) | 8 | 2 at 26, 30 | 54 + 11 |
| **Flanks in all** | | | 12 clumps | **340** |

Each trough: kick `KICK_D` in, 0..0.4 (BlackStone, 1); 4 walls 0.5 thick, 0.4..1.75 (TowerOak, 4); a titanium line
0.3 high and 0.1 proud under the lip, 4 sides (4); lip 0.65 wide, `LEDGE_T` high, `RECESS` proud (TowerPlinth, 4);
gravel to 1.6 (TowerRock, 1): 14. Each clump is `Circulation.bamboo`: 5 culms on a ring 0.9 of the soil's half
width, 10 tall less up to 0.3 (seeded), each with 3 tufts 0.7 cube (TowerBamboo, 20); clumps sit alternately 0.5
west and east of the trough's centre line. One seokdeung (shared, 11, TowerConcrete with a Glow core) stands in the
gravel at each trough's end nearest the landing (the outer troughs: the end nearest the inner trough), its base on
the trough's floor.

### 1.4 South strip (x `S.x0..B.x1`, z `B.z0..S.z0`)

A row centred on `Sc.x`, under the 바람 GUST wordmark; 17.2 of open floor between the benches' backs and the lining.

| Piece | x (offset from `Sc.x`) | z | Faces | Parts |
|---|---|---|---|---|
| 3 benches (shared) | -18..-10, -4..4, 10..18 | `B.z0 + 4..B.z0 + 5.6` (-46..-44.4), front 6 off the cross aisle | -z | 30 |
| 2 planters with tree (shared) | -9..-5, 5..9 | `B.z0 + 2..B.z0 + 6` (-48..-44) | | 50 |
| **South strip in all** | | | | **80** |

Finishes as 1.2's bench and planter. The west bench's end is 6 from the south outer trough.

### 1.5 East waiting group (x `S.x1..B.x1`, z `S.z0..S.z1`), offsets `e = x - S.x1`

| Piece | e (x) | z (from `Sc.z`) | Faces | Finish | Counterpart | Parts |
|---|---|---|---|---|---|---|
| 2 consoles with jar (shared), backs on the lining | 0.45..1.95 | -14..-6, 6..14 | +x | section 0 | `hallConsole` under the hanji panel | 38 |
| Bench A (shared) | 9..10.6 | -4..4 | +x | Walnut, BlackStone | `hallBench` | 10 |
| Low table A7 (shared) | 12.1..15.1 | -3..3 | | TowerOak, BlackStone top | `Hall.waitingLounge` table | 36 |
| Bench B (shared) | 16.6..18.2 | -4..4 | -x | | | 10 |
| Rug (shared) | 7.5..19.7 | -6..6 | | OatmealLinen field, CharcoalWool line | `Fitout.rug` | 24 |
| 2 planters with tree (shared) | 11.6..15.6 | -14..-10, 10..14 | | | `Fitout.planter` | 50 |
| 2 slat screens (shared, 9.8 x 10), centre x `B.x1 - 0.8` (47.2) | | -14..-4.2, 4.2..14 | | | `Fitout.slatScreen` | 32 |
| Raft (shared), 16 x 24, underside +24 | 5.5..21.5 | -12..12 | | as 1.1's | `Raft.raft`: 12 slats (36), fascia 4, diffuser, top, 6 hangers (24) | 66 |
| 6 downlights (shared) | e 9.5 and 17.5 by z -8, 0, 8 | | down | | `Fitout.downlight` | 30 |
| **East group in all** | | | | | | **296** |

Aisles: console front to bench A 7.05; bench B to the screens 8.6; bench ends to the planters 6. Entry from the east
link through the 8.4 gap between the screens, and round both ends.

### 1.6 North strip (x `S.x0..B.x1`, z `S.z1..B.z1`)

Open floor 7.5 deep in front of the north lining; no piece. Its content is the lining and its two way-finding plates.

### 1.7 The shell's lining (package-local `shell_lining`; built-in; the house's `Core.cladWall` and `hanjiPanel`)

It stands `CLAD_D` proud of the shell's north, east and south faces, 0 to 14, with a crown at 14..14.3; the shell
above it stays b6's plain face. Nothing passes the plane x = `S.x0` (the door face).

| Face | Run | Makeup | Parts |
|---|---|---|---|
| South (looks -z), x `S.x0..S.x1` | 40.04 | wainscot 0..2 in 8 panels (8); backing 2..14 (1); 50 slats at `SLAT_PITCH`, 2..14, split at three holes: the wordmark's (x `Sc.x +- 6.15`, 8.35..11.65: 16 split) and two way-finding plates' (x `S.x0 + 1..+9` and `S.x1 - 9..-1`, each 8.3 x 2.3 round a centre 6.5: 21 split) (87); the wordmark plate 12 x 3 at 8.5..11.5, 0.55 thick (1), its titanium border (4), two light rails as 1.1's with 3 arms and 3 glow strips each (14); crown 0.6 deep (TowerOak, 1) over a titanium line (1) | 117 |
| East (looks +x), z `S.z0..S.z1` | 52.04 | wainscot in 10 panels (10); ledge 2..2.25 (1); backings 2.25..10.4 and 10.4..14 (2); 8 hanji bays at 6.505 centres, frame outer 6.205 wide, 2.4..10.4, paper 3.0..9.8, lattice 3 upright and 2 level (10 each: 80); 65 slats 10.4..14 (65); crown and line (2) | 160 |
| North (looks +z), x `S.x0..S.x1` | 40.04 | wainscot (8); backing (1); 50 slats split at two way-finding holes as the south's (71); crown and line (2) | 82 |
| Corners | | SE and NE: a 0.45 square oak post 0..14 where two faces meet; SW and NW: a 0.3 oak end panel closing the lining flush with x = `S.x0` | 4 |
| **Lining in all** | 132.1 | | **363** |

Signs: `바람 GUST` on the south plate's face (one row; the reader's line at 3 high is 1.93, margin 0.54). The four
holes take the signs file's plates: south `승강기 LIFTS` (west) and `출구 STREET EXIT` (east); north `승강기 LIFTS`
(west) and `한마당 HANMADANG` (east).

### 1.8 Margin floor (`margin.floor`)

One tile field over the block (x `B.x0..B.x1`, z `B.z0..B.z1`) on the hall's 8 grid, `K:SeoulTowers.TowerStone`
(pale granite; the routes' own field and border strips are the floor file's), with holes: the walk, the landing, the
shell with its lining (x `S.x0..S.x1 + 0.45`, z `S.z0 - 0.45..S.z1 + 0.45`), the back wall, the desk, the four
troughs. About 140 tiles (156 cells less 24 under the shell, plus cut pieces).

### 1.9 Margin lights

| Source | Kit kind | Count | Shadows |
|---|---|---|---|
| Concierge raft downlights; east raft downlights | `RaftDown` | 12 | on (the plan's 12 shadowed) |
| Raft fill, on each raft's diffuser | `Soffit` | 2 | off |
| Hanji bays: back wall 6, east lining 8, on the paper, facing out | `Panel` | 14 | off |
| Wordmark rails: 10 at the concierge, 6 at GUST's plate, one a glow strip | `WordmarkWash` | 16 | off |
| Table lamps: desk 2, west consoles 2 | `Lamp` | 4 | off |
| Seokdeung in the troughs | `Seokdeung` | 4 | off |
| **Margin** | | **52** | 12 |

The plan's section 7 counts 14 of these (the two rafts); the other 38 are small accents it does not list (conflict 7).
The landing walk's 4 post lanterns are the route file's; recommended spots, clear of every piece above:
(`W.x0 - 2`, z) at z -44, -15, 15 and 34.

### 1.10 Margin totals

| Sub-zone | Parts |
|---|---|
| Concierge | 567 |
| West strip | 168 |
| Landing flanks | 340 |
| South strip | 80 |
| East waiting group | 296 |
| Shell lining | 363 |
| Floor | 140 |
| **Margin** | **1,954** (plan 1,910) |

Seats: 7 benches at 2 and 2 stools: 16, as the plan.

## 2. The threshold (x -76..6, z `G + 2..A.z0` = -213..-200)

b7 owns the portal frame, sill and head and everything at or outside z -215; nothing here is nearer the glass than
z -213. Offsets are from the route (`R.x0`, `R.x1`), mirrored about its centre x -36.

| Piece | Position and size | Faces | Finish | Counterpart | Parts |
|---|---|---|---|---|---|
| West tall screen (package-local `tall_screen`; built-in) | x `R.x0 - 22..R.x0 - 4` (-64..-46), z centre -204, `HWA_SCREEN_T` thick, 0..12: plinth (1), frame 0.3 members (4), 2 posts at the thirds (2), 18 slats in 3 bays (18), 2 titanium tie bars 0.1 square on the slats' north face at 4 and 8 up (2) | | plinth BlackStone, TowerOak, titanium | `Fitout.slatScreen` | 27 |
| East tall screen with the wordmark | x `R.x1 + 4..R.x1 + 22` (-26..-8), as the west; a plate 12 x 3 x 0.9 through it at x -23..-11, 6.5..9.5 (1), its titanium border on the south face (4); the 13 slats and 2 posts it crosses are two pieces each (+15) | plate -z | plate BlackStone | `Fitout.wordmark` | 47 |
| Wordmark light rails | as 1.1's, above and below the plate on its south face, 3 arms and 3 glow strips each | | titanium, Glow | `Fitout.pictureLight` | 14 |
| 2 planters with tree (shared), route side, south of the screens | x -48..-44 and -28..-24, z -211..-207 | | section 0 | `Fitout.planter` | 50 |
| 2 planters with tree (shared), outer ends | x -68..-64 and -8..-4, z -206..-202 | | | | 50 |
| Mat inlay (package-local `mat`; built-in, top flush with the tiles) | x `R.x0..R.x1`, z -213..-203: pile sheet 0..0.15 (1), 12 ribs 0.4 wide across the walk at 0.8 centres, 0..0.2 (12), a titanium frame 0.3 wide (4) | | CharcoalWool, TowerSteel, titanium | the hall's inlays (`Architecture.inlays`) | 17 |
| 4 glass-line troughs (package-local `trough`, low planting) | z -213..-211; x -76..-61.05 and -60.95..-46; x -26..-10.05 and -9.95..6: trough 14 as 1.3's, 5 azalea mounds each of 3 boxes (15), a glow strip on the glass-side lip (1) | glow up | TowerOak, TowerPlinth, TowerRock, TowerAzalea, TowerLeaf, Glow | `Fitout.planter`, `Fitout.cove` | 120 |
| Tile field | the zone less the route strip, holes for the screens and troughs | | TowerStone | `Surfaces.tileField` | 28 |
| **Threshold** | | | | | **353** |

Sign: `바람 GUST` on the east screen's plate, south face, one row. The signs file's two exit signs hang on the
screens' route-end posts, north face, heads at 11.

Lights: 6 `WordmarkWash` on the rails; 4 `Cove` (face up) on the troughs' glow strips, washing the glass. Entering
players pass between the two route-side planters (16 apart, 2 off each route edge); the screens stop 4 short of the
route, so the 12-wide walk is untouched. Passages 8 and 10 wide stay open at the zone's west and east ends.

Like for like with the plan's row (screens, planters, plate, mat: 250): 233. The other 120 are the glass-line troughs
and cove, which the plan budgets in its Routes row.

## 3. The arrival axis (x -78..-18, z `A.z0..A.z1`)

Cross-section, west to east: planter row B x -78..-74; a 6.35 aisle; the double bench line x -67.65..-64.35; a 6.35
aisle; planter row A x -58..-54 on the water's edge; the west channel x `R.x0 - 12..R.x0 - 2` (-54..-44); 2 of
floor; the route; 2 of floor; the east channel x `R.x1 + 2..R.x1 + 12` (-28..-18); then the arrival lounge's 6 clear.

Along z each channel is three basins 32 long with two 13-wide crossings and a 6-wide crossing at each end:

| Basin | z | Crossing after it |
|---|---|---|
| 1 | `A.z0 + 6..A.z0 + 38` (-194..-162) | -162..-149 |
| 2 | -149..-117 | -117..-104 |
| 3 | `A.z1 - 38..A.z1 - 6` (-104..-72) | |

| Piece | Position (z0 = its basin's south end) | Finish | Counterpart | Parts |
|---|---|---|---|---|
| 6 basins (package-local `basin`; built-in, flush) | kerb `KERB` wide round the rect, 0..`T` (4); bed inside the kerb 0..0.05 (1); water 0.05..0.15 (1) | BlackStone; TowerWater | `Fitout.channel` | 36 |
| Stepping cubes, 4 a basin | `CHANNEL_CUBE` square on the channel's centre line at z0 + 4, 12, 20, 28, from the bed, tops alternately `CUBE_LOW` and `CUBE_HIGH` over `T` | BlackStone | the channel's cubes | 24 |
| Lotus, a basin | 4 pads (discs 1.2 to 1.6 across, 0.05 thick, on the water) and one flower of 3 boxes, at fixed seeded spots on the half away from the route | TowerLeaf, TowerAzalea, TowerPlinth | `Hall.lotus` | 42 |
| 12 standing hanji lanterns (shared), 2 a basin | plinth 2 x 2 from the bed to 1 over `T`, inside the route-side kerb (centre x `R.x0 - 3.4` and `R.x1 + 3.4`), at z0 + 8 and z0 + 24; the lantern 2.4 square, 1 to 7 over `T` | plinth BlackStone, TowerOak, TowerHanji | `Hall.lantern` | 252 |
| 24 planters with tree (shared), 4 a basin a row | row A x -58..-54, row B x -78..-74; centres z0 + 2, 11.5, 20.5, 30 | section 0 | `Fitout.planter` | 600 |
| 12 benches (shared) in 6 back-to-back pairs, 2 pairs a basin | x -67.65..-66.05 (faces -x) and -65.95..-64.35 (faces +x), `SEAM_W` between the backs; z0 + 4..12 and z0 + 20..28 | plinth BlackStone, timber TowerOak | `hallBench` | 120 |
| Inlay strips | a titanium line 0.2 wide, flush, along both sides of the two 13-wide crossings from row B to the route's edge, west side only (4), and across the two channels' ends at each crossing's east side (4) | titanium | `Architecture.inlays` | 8 |
| Tile field | the zone less the route and the basins | TowerStone | `Surfaces.tileField` | 95 |
| **Arrival axis** | | | | **1,177** (plan 1,200) |

Lights: 12 `Lantern` (PointLight, Range 17, no shadow), one in each lantern's paper, 3.4 from the route's edge on
both sides, so the route is lit from the water as the plan's section 7 asks. Seats: 24 (12 benches at 2).

Clearances: the route 12 clear with nothing nearer than the kerbs at 2; aisles 6.35 either side of the bench line;
8 between bench pairs along z; the columns at x -96 stand 10 west of the zone. The wind mobile overhead is the
ceiling file's.

## 4. Joints and how pieces meet

- **Lining to shell.** The backing sheet and wainscot touch the shell's face (shared plane hidden, no overlap) and
  the whole lining is laid from the shell's rect read at build time. The south and north runs stop at x = `S.x0`
  with an end panel; nothing turns the corner onto the door face. The east run laps the corners behind the two
  corner posts. The crown's top (14.3) is the lining's highest point.
- **Slats and holes.** A slat stops `RECESS` short of a plate's edge, and a stub shorter than `SLAT_W` is left out
  (`cladWall`'s rule). A plate stands `WORDMARK_T` proud of the slat faces, so its border never shares a plane with
  them.
- **Hanji bays.** Paper at the frame's mid-depth; lattice between the paper and the frame's face, 0.05 off the
  paper; the dark backing behind. The paper is always inside a frame (item 36).
- **Built-ins to floor.** Each stands on the slab in its own tile-field hole; tiles end a half `JOINT` from it. No
  part of mine cuts or joins b6's floor.
- **Furniture to floor.** Kicks stand on the tile top `T`; no face is coplanar with a tile's top except the kick's
  foot, which is hidden.
- **Troughs.** Kick on the slab, walls from the kick's top, lip `RECESS` proud; gravel 0.4 under the lip's top;
  culms and the seokdeung's base start at the gravel's top.
- **Channel kerbs to tile fields.** The kerb's top is at `T`, flush with the tiles; the tile field's hole is the
  basin's rect, so a half joint shows along the kerb. The water's top is 0.05 under the kerb's, so the two never
  share a plane. Cubes and lantern plinths rise from the bed through the water.
- **Double benches.** `SEAM_W` between the two backs, a dark line, no shared face.
- **Rafts.** Hangers run from the raft's top (+25) to the slab's foot (88); downlight rings sit between slats.
- **Mat.** Ribs' tops at `T`; the pile 0.05 lower.

## 5. Conflicts and unbuildable items, each with one answer

1. **The channels can't be sunk.** The house channel's water is 0.3 under the floor in a basin; b6's floor is 0.5
   thick and uncut (plan section 9). Answer: flush basins on the slab, kerb top at the tiles' height, water 0.05
   under it (section 3). A raised pool would be a new departure.
2. **Where the axis lanterns stand.** The plan's zone row puts them on the west side; its section 7 has them light
   the route, and `Lantern`'s range is 17. Answer: they stand in the channels on stone plinths at both route-side
   kerbs, 6 a side.
3. **16 benches on the axis.** With 6 clear both sides, the west side takes 6 back-to-back pairs between the
   crossings. Answer: 12 two-seat benches (24 seats against the plan's 16).
4. **Channels as three basins.** A 122-long channel would cut the lounge off from the route. Answer: two 13-wide
   crossings a channel (section 3).
5. **Finishes the plan's section 9 list does not name.** The moon jar (house Ceramic), soil, the slat backing
   (house PanelBack) and pale stone tops. Answer: `TowerPlinth` jar with a `TowerSteel` mouth, `TowerRock` gravel,
   `P:BlackStone` backing, `TowerPlinth` tops; zone tile fields `TowerStone`. The wordmarks' text colour is not
   named either: titanium for both is within the rule; the house's brass for 달빛 MOONLIGHT needs the director.
6. **No Kit kind for a desk wash.** No existing spot reaches the desk from the raft at +24. Answer: two `Lamp`
   table lamps on the desk and the raft's own lights.
7. **Lights beyond section 7.** The margin has 38 small accents the plan does not count (14 `Panel`, 16
   `WordmarkWash`, 4 `Lamp`, 4 `Seokdeung`), the threshold 10. Answer: add them to the plan's table (none shadowed).
8. **The north-west strip is 10 long.** A console, a bench and a 4 x 4 planter don't fit in a line. Answer: the
   planter stands behind the bench (2.7 to the console); one screen there, two on the south side.
9. **Staff stools in a 6-wide staff aisle.** Answer: the two stools stand behind the desk's end blocks; the aisle's
   middle is 6 clear and is not a walk-flood target.
10. **Round parts.** `Layer::add` lays cuboids only; the jar (ball, discs), lotus pads and turnbuckles are round in
    the house. Answer: ask b6 for a cylinder and a ball in `Layer` (the row format has `Cyl` and `Ball`); square
    until then.
11. **Part counts against the plan's rows.** The flanks' troughs are 340 against about 100 (12 bamboo clumps at the
    house's 20); the threshold is 353 with the glass-line troughs the plan counts under Routes. The margin still
    lands at 1,954 against 1,910 because the concierge is 567 against 900.
