# Phase 5c furniture catalogue (survey for BA2)

Survey of /Users/kyle/Desktop/k-bbq-roblox, read-only. Base: `studio/build/**` and
`studio/snapshots/building.txt` are identical to HEAD `b94251c` ("Light and sound the building
(phase 5b)"); `git diff --stat HEAD -- studio/build studio/snapshots` shows only
`studio/snapshots/context.txt` changed (BA1's context work). So the code and the building snapshot
read here are the committed 5b state, and they agree with each other (every cross-check below matches).

**Important correction to the brief:** `building.txt` has **no names or paths**. `Snapshot.luau`
writes one line per BasePart / Light / audio instance "without names, sorted by the full line text"
(class, material, rgb, transparency, reflectance, anchored, collide, touch, shadow, pos, size, ori). So
every cross-check below matches a **signature** (class + material + colour + size, sometimes world
position), and the zone attribution comes from the code (Build.luau call sites) plus world positions.
Where a signature could also match a non-furniture part I say so.

Snapshot conventions used in the greps: world = (plan x, plan z, -plan y); main floor z 20, lower 0;
sizes are local (sx, height, sy) before yaw; numbers `%.3f`.

---

## 0. Totals (section 3 of the brief)

| | count |
|---|---|
| Snapshot count line | `count 7931 checksum 259199450` (7,931 lines) |
| BaseParts in Building (`grep -c '^part ' building.txt`) | **7,627** (5,482 Part/Block, 1,471 Part/Cylinder, 477 Seat/Block, 196 UnionOperation, 1 SpawnLocation) |
| Lights (`grep -c '^light '`) | 201 (85 PointLight, 42 SpotLight, 74 SurfaceLight) |
| Audio lines | 103 |
| **Core furniture parts** (seating, tables, grill tables with chairs/hoods/vents, cabanas, banquettes, booths, bars, lounge tables, fit-out lamps) | **2,349** (30.8 % of 7,627) |
| Furniture-like furnishings, listed separately (trees and planters 290, UMBRA rugs 168, UMBRA chandeliers 160, UMBRA prop lamps 36) | 654 |
| Core + furnishings | 3,003 (39.4 %) |
| Seat parts (`grep -c '^part Seat/Block'`) | **477**, reconciled exactly in section 2 |

Core total breakdown: grill tables 1,464 + cabanas 87 + main banquette 6 + standing tables 12 + main
lounge 40 + loungers 40 + benches 18 + lower bars 114 + communal 82 + bar lounge 80 + VIP booths 34 +
UMBRA clusters (tables + club seats) 205 + UMBRA banquette runs 101 + UMBRA booths 66 = 2,349.
(18 of the 101 UMBRA banquette-run parts are the backlit wall panels built in that chunk; 33 of the 114
bar parts are the back-bars.)

---

## 1. Constructors

Notation: D = Kit.Detail, P = Kit.Palette, F = Kit.Finish, Plan = Kit.Plan. "decor" = CanCollide and
CanTouch off. Parts are anchored Parts unless noted; `Kit.box` is axis-aligned (no yaw),
`Kit.boxAt` takes a yaw, `Kit.cylinder` is a vertical cylinder (Part/Cylinder), `Kit.subtract` is a
UnionOperation (CSG).

### 1.1 Furniture.chair — `studio/build/Build/Furniture.luau:19`
`Furniture.chair(parent, name, cx, cy, yaw, zFloor, zSeat, zBackTop, finish)` — finish default `P.Oak`.
Builds a Model `name` in parent. Facing vector (fx, fy) = (-sin yaw, cos yaw); depth = `Plan.CHAIR_DEPTH`
(2.0), w = `Plan.CHAIR_W` (2.4).

| part | shape / class | finish | size (Kit names) | placement |
|---|---|---|---|---|
| Seat | boxAt, **Seat** class | finish | w x seatD x `D.SEAT_T`, seatD = CHAIR_DEPTH - `D.BACK_T` (2.4 x 1.5 x 0.4) | top at zSeat, (depth - seatD)/2 forward |
| Back | boxAt | finish | w x `D.BACK_T` x (zBackTop - zFloor) (2.4 x 0.5 x 2.6 at a grill table) | -(depth - BACK_T)/2 |
| Base | boxAt | finish | (w - 2 `D.BASE_INSET`) x (seatD - BASE_INSET) x (zSeat - SEAT_T - zFloor) (2.0 x 1.3 x 0.8) | -depth/2 + BACK_T + baseD/2 |

**3 parts per chair**, no variants. Seat top = zSeat; every call passes `zFloor + Plan.SEAT_Z` (1.2) and
zBackTop = the table top (`TABLE_TOP_Z + TABLE_TOP_T` = 2.6). Only caller: `Furniture.grillTable`.

### 1.2 Furniture.stool — `Furniture.luau:44`
`Furniture.stool(parent, name, cx, cy, yaw, zFloor, zSeat, kind, finishes)`; finishes = {seat, post}.

| part | shape | finish | size | variant |
|---|---|---|---|---|
| Seat | boxAt, **Seat** | finishes.seat | 2 `Plan.STOOL_HALF` square (2.2) x `D.SEAT_T` | both; top at zSeat, turned by yaw |
| Base | box | finishes.post | `D.STOOL_BASE` square (2(STOOL_HALF - BASE_INSET) = 1.8) x `D.STOOL_BASE_T` (= STAND_BASE_T 0.3) | "post" |
| Post | box | finishes.post | `D.STOOL_POST` square (PEDESTAL_W/2 = 0.8), zBase..zSeat - SEAT_T (1.5 tall at bar height) | "post" |
| Base | box | finishes.seat | (STOOL_HALF - BASE_INSET) x 2 = 1.8 square, floor..zSeat - SEAT_T (0.8) | "block" |

**"post" = 3 parts; "block" = 2 parts.** Base/Post are axis-aligned (only the Seat takes the yaw).
Seat heights: post stools `zL + Plan.BAR_SEAT_Z` (2.2); block stools `zL + Plan.SEAT_Z` (1.2).

### 1.3 Furniture.tableGeometry — `Furniture.luau:114`
`Furniture.tableGeometry(cx, cy, zFloor, opts)` (opts.rot, opts.seats). **No parts.** Returns cx, cy,
per (= seats // 2), length = `SEAT_PITCH` x per, depth (`TABLE_DEPTH` 6 or `TABLE_DEPTH_SMALL` 5), hoodR
(`HOOD_R` 2.4 or `HOOD_R_SMALL` 2.0), grillR = hoodR x `Plan.GRILL_R`, rIn = grillR - `D.RIM_T`,
along, size(), zU, zTop, ventLen, postAt, and `places` (label N1..S3 / E1..W2, chair centre at reach =
depth/2 + `CHAIR_GAP` + CHAIR_DEPTH/2, yaw). Shared by grillTable and `Props.tableSetting`.

### 1.4 Furniture.grillTable — `Furniture.luau:165`
`Furniture.grillTable(folder, name, cx, cy, zFloor, opts)`; opts: rot, seats (6 default / 4), sides
{high, low} (true = chairs, false = none, function = caller's seat builder into the table model), cover
("hood" | "vent"), zRaft (hood rod top), seatResponse (clone SeatResponse script), chairFinish. Built as a
`Kit.chunk(name)` Model (PrimaryPart = Top), flushed into folder.

Table body (always 10 parts):

| part | shape | finish | size (Kit names) |
|---|---|---|---|
| Top | **Union**: box length x depth x `Plan.TABLE_TOP_T` minus cylinder grillR (cutter runs `D.CSG_OVERRUN`) | P.BlackStone | 12 x 6 x 0.5 (6-seat), 8 x 5 x 0.5 (4-seat); underside `TABLE_TOP_Z` |
| Pedestal | boxAt | P.BlackStone | `Plan.PEDESTAL_W` along x `D.PEDESTAL_D` across x TABLE_TOP_Z (1.6 x 3 x 2.1) |
| GrillRim | **Union** ring, grillR outer, rIn inner, TABLE_TOP_T tall, decor | F.GrillRim (Brass) | grillR 1.392 / 1.16; `D.RIM_T` |
| GrillPan | cylinder rIn, `D.PAN_T` thick, decor | P.Grate | under the embers |
| Ember | cylinder rIn, `D.EMBER_T` thick, top `D.EMBER_PIT` below table top, decor, CastShadow off | P.Ember (Neon) | carries **EmberLight** |
| GrateBar x 5 | boxAt, `D.GRATE_BAR` section, chord length, `D.GRATE_PITCH` apart across the axis, top `D.GRATE_DROP` below top, decor | P.Grate | k = floor((rIn - bar/2)/pitch) = 2 for both sizes, so 2k+1 = 5 |

Hood (local `hood()`, `Furniture.luau:63`) — Model **HoodAssembly**, PrimaryPart Hood, 4 parts:

| part | shape | finish | size |
|---|---|---|---|
| Hood | **Union**: cylinder r from z0 + `Plan.HOOD_RING_T` to z1 minus cavity cylinder r - `D.HOOD_WALL` up to z0 + `D.HOOD_CAVITY` | P.Hood | z0, z1 = zFloor + `Plan.HOOD_Z` (8.2, 12.2); r = hoodR; carries **HoodLight** |
| HoodRing | **Union** ring r + `D.RECESS` / rIn, HOOD_RING_T tall, decor | P.Brass | |
| GlowDiffuser | cylinder rIn, `D.DIFFUSER_T`, top at the cavity top, decor, CastShadow off | P.Glow (Neon) | |
| Rod | box `D.ROD` square z1..zRaft, decor | P.Hood | 11.8 long main floor (zRaft = Z_RAFT 44), 3.8 lower (Z_LOWER_CEIL 16) |

Vent (local `vent()`, `Furniture.luau:84`) — Model **VentAssembly**, PrimaryPart Vent, 4 parts:
Vent (boxAt P.Hood, ventLen x `Plan.VENT_W` x (`VENT_T` - `D.VENT_BRASS`); ventLen = length - 2
`VENT_INSET` = 10.8), VentBrass (boxAt Brass, ventLen - 2 RECESS x VENT_W - 2 RECESS x VENT_BRASS,
decor), Post_S and Post_N (boxAt P.Hood, VENT_W square, table top..zFloor + `VENT_Z`; Post_W/Post_E when
not rot). Note SeatResponse stretches parts named `Rod` or `Post_*` and moves every other BasePart in the
assembly.

Chairs: one `Furniture.chair` per place on a side whose `sides[]` entry is true, named `Chair_<label>`,
at zSeat = zFloor + `Plan.SEAT_Z`, back top = zTop, finish opts.chairFinish.

**Parts per table, exactly:**

| variant | body | seats | cover | total | lights |
|---|---|---|---|---|---|
| 6-seat, chairs both sides, hood (main / wing / slice) | 10 | 6 chairs = 18 | hood 4 | **32** | EmberLight + HoodLight |
| 6-seat banquette table: N side = 3 Fitout.banquetteSeat (1 part each, in the table model), S side 3 chairs | 10 | 3 + 9 = 12 | hood 4 | **26** | EmberLight + HoodLight |
| 6-seat terrace, rot, vent | 10 | 18 | vent 4 | **32** | EmberLight only |
| 4-seat private room, rot or not, hood (zRaft = Z_LOWER_CEIL), walnut chairs | 10 | 4 chairs = 12 | hood 4 | **26** | EmberLight + HoodLight |

Plus the SeatResponse Script when opts.seatResponse (not in the snapshot).

### 1.5 Furniture.cabana — `Furniture.luau:224`
`Furniture.cabana(folder, name, cx, cy, zSlab, zFloor, zGround, drapes)`. Chunk model.
Post x 4 (box Oak, `D.POST` square, zSlab..zBand), BandS/BandN/BandW/BandE (box Oak, POST thick,
`Plan.CABANA_BAND` high, top at zFloor + `Plan.CABANA`), Canopy (box P.Fabric, `D.FABRIC_T`, decor with
CastShadow on), Drape<side> pleats (boxAt P.Fabric, FABRIC_T x `D.PLEAT_W`, alternate pleats stepped in
`D.PLEAT_STEP`, hem `D.DRAPE_HEM` above zGround, decor with shadow): (CABANA - 2 POST)/PLEAT_W = 10 per
side. With drapes {"W","E"} (every call): **4 + 4 + 1 + 20 = 29 parts**. No Seat.

### 1.6 Fitout.standingTable — `studio/build/Build/Fitout.luau:180`
`Fitout.standingTable(m, cx, cy, zFloor)`: Base (box BlackStone `D.STAND_BASE` square x
`D.STAND_BASE_T`), Pedestal (box, `Plan.PEDESTAL_W` square), Top (box `Plan.STAND_TOP` square x
`TABLE_TOP_T`, top at `Plan.COUNTER_Z`). **3 parts.** No Seat.

### 1.7 Fitout.sofa — `Fitout.luau:213`
`Fitout.sofa(m, r, back, zFloor, zSeat, zBack)` (back "W"/"E", long axis north-south). Plinth (box Oak,
r less `D.BASE_INSET`, up to zSeat - `D.CUSHION_T`), Back (box F.Upholstery, `D.SOFA_BACK_T` deep up to
zBack), ArmS, ArmN (box Upholstery, `D.SOFA_ARM_W` long, up to zFloor + `D.SOFA_ARM_H`), then
floor(len / `Plan.SEAT_PITCH`) Seats via local `seatRow` (boxAt **Seat**, Upholstery, CUSHION_T thick, top
at zSeat). Main lounge sofas are 16 long, so **4 + 4 Seats = 8 parts**. Seat top `Plan.SEAT_Z`.

### 1.8 Fitout.loungeTable — `Fitout.luau:354`
`Fitout.loungeTable(m, r, zFloor, zTop, finish)` (default Oak): TableBase (box, inset `D.TABLE_BASE_INSET`),
TableTop (box `D.LOUNGE_TOP_T`). **2 parts.** Top at `Plan.LOUNGE_TABLE_H`.

### 1.9 Fitout.lamp — `Fitout.luau:365`
`Fitout.lamp(m, cx, cy, z, finish)` (default Brass): LampBase (box `D.LAMP_BASE` square x `D.LAMP_BASE_H`,
decor), LampShade (box `D.LAMP_SHADE` square x `D.LAMP_SHADE_H`, F.Upholstery, decor, CastShadow off,
carries **Lamp** PointLight). **2 parts + 1 light.**

### 1.10 Fitout.banquette — `Fitout.luau:245`
`Fitout.banquette(m, r, back, zFloor, zSeat, zBack, spans, f)`; f = {rail, body, cushion, cap?}
(default Oak / Oak / Upholstery). Rail (box, `D.BACK_T` deep floor..zBack), RailCap (only with f.cap;
`D.BRASS_LINE_D` thick on the rail, decor), Body (box, `D.SEAT_T` board under the cushion), Base (box set
back `D.BASE_INSET` at front and ends), Cushion pieces = `Surfaces.minus(cushion, spans)` (CUSHION_T,
top at zSeat). The Seats themselves come from Fitout.banquetteSeat. **Parts = 3 (+1 cap) + cushion
pieces**: main 3 + 3 = 6; UMBRA run 1 (glass, cap) 4 + 2 = 6; UMBRA run 2 3 + 2 = 5.

### 1.11 Fitout.banquetteSeat — `Fitout.luau:275`
`Fitout.banquetteSeat(m, name, r, back, a, zSeat, yaw, len, finish)` (len default SEAT_PITCH, finish
default Upholstery): one boxAt **Seat**, len x cushion depth x CUSHION_T, top at zSeat. **1 part.**
Returns its span for the banquette's cushion gap.

### 1.12 Fitout.lounger — `Fitout.luau:298`
`Fitout.lounger(m, r, back, zFloor, zSeat, zBack, yaw)`: Base (box Oak, inset BASE_INSET), Frame (box Oak,
SEAT_T), Seat (boxAt **Seat** Upholstery, whole of r, CUSHION_T), Back (box Upholstery,
`D.LOUNGER_BACK_D` long up to zBack). **4 parts.** Seat top = zM + `D.LOUNGER_Z` + `D.CUSHION_T` (1.5);
back top `D.LOUNGER_BACK_H`.

### 1.13 Fitout.bench — `Fitout.luau:314`
`Fitout.bench(m, r, zFloor, zSeat, yaw, finish)`: Fitout.block "Bench" (1 body + BenchKick, kick all
sides, `D.KICK_H`/`D.KICK_D`) up to zSeat - SEAT_T, then floor(len / SEAT_PITCH) Seats (seatRow, SEAT_T,
finish). Garden benches are 28 long: **2 + 7 = 9 parts**. Seat top `Plan.SEAT_Z`.

### 1.14 Fitout.seatBlock — `Fitout.luau:576`
`Fitout.seatBlock(m, r, back, zFloor, zSeat, zBack, opts)`; opts: frame, back, seat, arm (finishes),
seatT (default SEAT_T), backT (default BACK_T), arms {w, z}, seats (n), seatD.
Back (box backT, floor..zBack), Arm x 2 (only with arms; zc..arms.z), Base (box inset BASE_INSET on open
sides, floor..zc), Cushion (only with seatD: plain front cushion), Seat(s) (one boxAt **Seat**, or
seatRow of n). Seat top zSeat: both callers pass `zL + Plan.SEAT_Z` (1.2); bar-lounge blocks use the
default seatT = `D.SEAT_T` (0.4), clubSeat passes seatT = `D.CUSHION_T` (0.5). Bar-lounge back top
`zL + Plan.LOUNGE_SOFA_H`; club back top `zL + D.CLUB_BACK_H`.

| variant | parts |
|---|---|
| Bar-lounge seat block (no arms, 1 Seat, no seatD) | Back, Base, Seat = **3** |
| UMBRA club armchair via `clubSeat` n = 1 (arms, seatD, seatT = CUSHION_T, backT = SOFA_BACK_T) | Back, 2 Arm, Base, Cushion, Seat = **6** |
| UMBRA two-seat sofa via `clubSeat` n = 2 | Back, 2 Arm, Base, Cushion, 2 Seats = **7** |

`clubSeat` (Build.luau:1357) builds about the origin and turns/places it with `Fitout.place`
(Fitout.luau:939, no parts). Club sizes: `Plan.CLUB_CHAIR_HALF` (2), back `D.CLUB_BACK_H`, Seat depth
`D.CLUB_SEAT_D`, arms `D.SOFA_ARM_W` / `D.SOFA_ARM_H`.

### 1.15 Fitout.booth (+ Fitout.boothTable) — `Fitout.luau:632, 617`
`Fitout.booth(m, r, back, zFloor, f)`; f = {frame, back, cushion, table, rim?, cap?}. boothTable(r, back)
returns the table centre only (no parts). Back x 3 (box BACK_T thick up to `D.BOOTH_BACK_H`), BackCap x 3
(with f.cap, decor), Frame x 3 (one per arm zone, inset BASE_INSET), Seats per arm zone =
floor(len / SEAT_PITCH) = 3 (back arm 15 long, side arms 13 / 12.7 long) so 9 Seats (CUSHION_T, top
zFloor + `Plan.SEAT_Z`; zFloor is `zL` for UMBRA booths but `zVip = Plan.Z_LOWER + Plan.VIP_RISE` for the
VIP booths, so VIP seat tops are at 2.2, one riser above UMBRA's 1.2; back tops and table tops shift the
same way), table: without rim Pedestal + TableTop (box, 2 `Plan.BOOTH_TABLE_HALF` square),
with rim `Fitout.roundTable` (4 parts).

| variant | parts |
|---|---|
| ECLIPSE VIP booth (CLUB_BOOTH, no cap, square table) | 3 + 3 + 9 + 2 = **17** |
| UMBRA booth (UMBRA_BOOTH, cap, round gold-rimmed table) | 3 + 3 + 3 + 9 + 4 = **22** |

### 1.16 Fitout.roundTable — `Fitout.luau:953`
`Fitout.roundTable(m, cx, cy, r, zFloor, zTop, topT, finish, rim)`: TableBase (cylinder `D.STAND_BASE`
dia x `D.STAND_BASE_T`), Pedestal (cylinder PEDESTAL_W dia), TableTop (cylinder r, topT), TableRim
(only with rim: cylinder r + BRASS_LINE_D, decor). **3 or 4 parts.** Used via `clubTable`
(Build.luau:1373: r = `Plan.CLUB_TABLE_HALF`, top `LOUNGE_TABLE_H`, `D.LOUNGE_TOP_T`, BlackStone, gold rim
= 4 parts) and via booth with a rim (BOOTH_TABLE_HALF, TABLE_TOP_T, 4 parts).

### 1.17 Bars (Build.luau `lowerBar`, :1148) — counters built by constructors
Per bar (Bar, ServiceBar, UmbraBar):
- Counter chunk: `Fitout.block` (Fitout.luau:96) Counter + CounterKick + CounterBrassLine (Bar, Umbra;
  Umbra's line in F.UmbraGold) or CounterLed (Service, carries **Led** SurfaceLight) = 3, plus
  `Fitout.footRail` (Fitout.luau:733) FootRail + 2 FootRailBracket = 3 → **6**.
- Stools chunk: 7 `Furniture.stool` "post" = **21**.
- BackBar chunk: `Fitout.backBar` (Fitout.luau:710): Cabinet + CabinetKick, Panel, 2 Upright, 3 x
  (Shelf + Glow) with shelves at COUNTER_Z + n `D.WALL_SHELF_STEP` up to DOOR_H = **11**, 3 lights
  (BackBar, or BackBarLed for Service).
- **38 parts per bar.**

### 1.18 Communal grill (Build.luau Zones.Lower.Communal, :1387)
CommunalCounter chunk: `Fitout.block` with holes = {Fitout.trenchHole} → 4 Counter pieces + CounterKick =
5; `Fitout.emberTrench` (Fitout.luau:769): TrenchBed 1, TrenchRim 4 (decor, Brass), DowndraftSlot 2,
Ember 1 (decor, **TrenchEmber** SurfaceLight), GrateBar 5 = 13 → **18**. Stools_S / Stools_N: 16 block
stools each = 32 x 2 = **64**. Zone total **82**.

### 1.19 Furniture-like furnishings (listed, totalled separately)
- `Fitout.tree` (Fitout.luau:387), `Kit.segment` square segments: per stem `levels` Stems + (levels - 1)
  Branches, foliage cubes on every tip when spec.foliage. Lounge tree (3 stems x 3 levels, no foliage)
  **15**; planter tree (3 x 2, foliage `D.FOLIAGE`) **15**; UMBRA potted tree (3 x 2, foliage
  `D.UMBRA_FOLIAGE`) **15**. Segments below `collideBelow` collide, the rest decor.
- `Fitout.trough` (Fitout.luau:329) planter: 2 bands (BAND 2 over PLANTER_H 3): 1 solid + 4 walls, Grass,
  BrassLine union → **7**.
- Inline in Build.luau: lounge tree Plinth (1 box), UMBRA Pot (1 box).
- `Fitout.rug` (Fitout.luau:1008): RugField 1, 3 rings x 4 = 12, 3 RugLozenge, 8 RugTip → **24**, all decor.
- `Fitout.chandelier` (Fitout.luau:971): Canopy, Rod, Frame, Core (decor, no shadow, **Chandelier**
  PointLight), 4 inner + 8 outer Drop → **16**.
- `Fitout.backlitPanel` (Fitout.luau:1093): PanelGlow (**Panel** SurfaceLight), 4 PanelFrame,
  PanelFabric → **6** (wall fixture, but built in the UMBRA banquette chunk and placed per table).

Not furniture, not counted: Fitout.block uses for host desk, DJ consoles, coat check, podium; kitchen
counters/appliances/display case/trough hood; Fitout.screen(Front), bookcase, cove, soffit, pilaster,
sconce, wordmark, channel.

---

## 2. Usage per zone, cross-checked against building.txt

### 2.1 Call sites (Build.luau) and instance counts

| constructor (wrapper) | zone / folder | instances | parts each | parts |
|---|---|---|---|---|
| grillTable via `sliceTables` (:237) | Main/Furniture (Systems.Main) | 2 (SOUTH_TABLE_X x SOUTH_TABLE_Y[1]) | 32 | 64 |
| grillTable via `diningTable` (:836) | Main/Dining, Tables.dining() | 20 (4 south + 2 core-side + 14 north) | 32 | 640 |
| grillTable via `diningTable` with sides {benchSeat, true} | Main/Dining, Tables.banquette() | 4 | 26 | 104 |
| grillTable via `diningTable` | EastWing/Dining | 8 | 32 | 256 |
| grillTable via `terraceGrill` (:383) | Portal (Systems.Portal) | 1 | 32 | 32 |
| grillTable via `terraceGrill` | Portal/Terrace | 5 | 32 | 160 |
| grillTable (direct, :1430, ROOM_SEATS 4, chairFinish F.LowerSeat) | Lower/Rooms | 8 (4 north, 4 west rot) | 26 | 208 |
| **grill tables total** | | **48** | | **1,464** |
| cabana via `cabana` (:390) | Portal (Systems.Portal) 1, Portal/Lawn 2 | 3 | 29 | 87 |
| banquette (main) | Main/Dining "Banquette" chunk | 1 | 6 | 6 |
| banquetteSeat (main) | inside the 4 banquette table models | 12 | 1 | (in the 104 above) |
| standingTable | Main/Hall | 4 | 3 | 12 |
| sofa | Main/Lounge, LoungeGroup_52/80 | 4 | 8 | 32 |
| loungeTable (Oak) | Main/Lounge | 2 | 2 | 4 |
| lamp (Brass) | Main/Lounge | 2 | 2 | 4 |
| tree + Plinth | Main/Lounge "LoungeTree" | 1 | 16 | 16 (furnishing) |
| trough + tree | Portal/Garden, Planter_* | 11 | 22 | 242 (furnishing) |
| lounger | Portal/Garden | 10 | 4 | 40 |
| bench | Portal/Garden | 2 | 9 | 18 |
| lowerBar (block + footRail + 7 post stools + backBar) | Lower/Bar, Lower/Eclipse (ServiceBar), Lower/Umbra (UmbraBar) | 3 | 38 | 114 |
| stool "post" (inside lowerBar) | as above | 21 | 3 | (63 of the 114) |
| communal counter + emberTrench | Lower/Communal | 1 | 18 | 18 |
| stool "block" | Lower/Communal Stools_S, Stools_N | 32 | 2 | 64 |
| loungeTable (BlackStone) + lamp + 4 seatBlock | Lower/BarLounge, LoungeGroup_* | 5 groups | 2 + 2 + 12 = 16 | 80 |
| booth (CLUB_BOOTH) | Lower/Eclipse VipBooth_174/190 | 2 | 17 | 34 |
| clubTable (roundTable + rim) | Lower/Umbra Cluster_1..9 | 9 | 4 | 36 |
| clubSeat (seatBlock, n = 1 / n = 2) | Lower/Umbra clusters | 27 / 1 | 6 / 7 | 169 |
| rug | Lower/Umbra clusters under a chandelier (1, 2, 5, 6, 7, 8, 9) | 7 | 24 | 168 (furnishing) |
| banquette + 6 banquetteSeat + 3 clubTable + 3 clubSeat (+ 3 backlitPanel on run 2) | Lower/Umbra Banquette_1, Banquette_2 | 2 runs | 42 / 59 | 101 |
| booth (UMBRA_BOOTH) | Lower/Umbra Booth_152/168/184 | 3 | 22 | 66 |
| Pot + tree | Lower/Umbra PottedTree_1, _2 | 2 | 16 | 32 (furnishing) |
| chandelier | Lower/Umbra Chandelier_1..10 | 10 | 16 | 160 (furnishing) |
| lamp (F.UmbraGold), **in Props** | Lower/Umbra/Props TableTop_1..18 (umbraTables: 9 clusters + 6 banquette + 3 booths) | 18 | 2 | 36 (furnishing; the chunk also has 2 tumblers) |

Total parts per type (instances x parts): chair 260 x 3 = 780 (Oak 228 = 684, Walnut 32 = 96); grill
table body 48 x 10 = 480; hood 42 x 4 = 168; vent 6 x 4 = 24; post stool 21 x 3 = 63; block stool 32 x 2
= 64; cabana 3 x 29 = 87; standing table 4 x 3 = 12; sofa 4 x 8 = 32; loungeTable 7 x 2 = 14; lamp 25 x
2 = 50 (7 fit-out + 18 props); banquette 3 = 17 (6 + 6 + 5); banquetteSeat 24 x 1 = 24; lounger 10 x 4 =
40; bench 2 x 9 = 18; seatBlock 54 = 265 (20 x 3 + 33 x 6 + 1 x 7); booth 5 = 100 (2 x 17 + 3 x 22);
roundTable 18 = 72 (15 clubTable + 3 in UMBRA booths, all with rim); bar counter block 3 x 3 = 9; footRail
3 x 3 = 9; backBar 3 x 11 = 33; communal block 5 + trench 13; tree 14 x 15 = 210 (+ 3 inline plinth/pots);
trough 11 x 7 = 77; rug 7 x 24 = 168; chandelier 10 x 16 = 160; backlitPanel 3 x 6 = 18.

The README section 18 zone part counts agree: Lounge 56 (= 40 + 16), Terrace 160, Lawn 58, Garden 300
(= 242 + 40 + 18), Bar 38, Communal 82, BarLounge 80, Eclipse 95 (34 booths + 38 service bar + 23 other),
Hall 59 (12 standing tables + 47 desk, DJ, channels).

### 2.2 Snapshot cross-checks (all run in `studio/snapshots/`, `S=building.txt`)

Seat reconciliation: `grep -c '^part Seat/Block' $S` → **477** =
chairs 260 + main banquette 12 + stools 53 + sofas 16 + bar-lounge seat blocks 20 + loungers 10 +
benches 14 + booths 45 (VIP 18 + UMBRA 27) + UMBRA banquette 12 + club seats 35 (33 + 2). Exact.

| check | grep | result | expected |
|---|---|---|---|
| chair Seats Oak / Walnut | `grep -c '^part Seat/Block Wood rgb 212,188,152 .* size 2.400,0.400,1.500 ' $S` (and `rgb 104,74,52`) | 228 / 32 | 228 / 32 |
| chair Backs | `grep -c '^part Part/Block Wood rgb 212,188,152 .* size 2.400,2.600,0.500 ' $S` (and walnut) | 228 / 32 | 228 / 32 |
| chair Bases | `... size 2.000,0.800,1.300 '` | 228 / 32 | 228 / 32 |
| grill Top unions by size/level | `grep '^part UnionOperation Slate rgb 52,49,46 ' $S` (awk size, pos) | 34 x 12x6 main, 6 x 6x12 main (terrace, rot), 4 x 8x5 + 4 x 5x8 lower | 34 + 6 + 8 |
| main tops by world X | same, pos y 22.350 | 16:2, 36:2, 40:1, 56:2, 60:1, 76:2, 80:1, 96:2, 100:1, 113:1, 116:2, 118:3, 131:1, 136:5, 162:6, 220:8 | north 14, banquette 4 (x 40/60/80/100 at -229), south 6, core-side 2, terrace 6, wing 8 |
| GrillRim unions | `grep '^part UnionOperation Metal rgb 181,146,88 ' $S` size 0.500,… | 48 | 48 (the 11 size 7.200,0.300,… are the planter BrassLines) |
| Hood unions | `grep -c '^part UnionOperation SmoothPlastic rgb 26,25,24 ' $S` | 42 (34 at y 30.4, 8 at 10.4) | 42 |
| HoodRing unions | Brass union `size 0.400,` | 42 | 42 |
| hood GlowDiffusers | `grep '^part Part/Cylinder Neon rgb 128,106,82' $S` | 34 x 4.2 dia, 8 x 3.4 dia | 42 (the 10 x 1.0 dia are chandelier cores) |
| hood Rods | Hood decor `size 0.300,` | 34 x 11.8, 8 x 3.8 | 42 |
| Embers / EmberLight | `grep -c '^part Part/Cylinder Neon rgb 110,52,28 '`, `grep -c '^light PointLight rgb 255,156,84 brightness 1.200 range 8.000'` | 48 / 48 | 48 |
| GrillPan | `grep -c '^part Part/Cylinder Metal rgb 40,38,36 .* size 0.100,'` | 48 | 48 |
| GrateBars | Grate blocks with a 0.150,0.150 section | 245 | 48 x 5 + communal trench 5 |
| Pedestals | Slate `size 1.600,…,3.000` or `3.000,…,1.600` | 48 | 48 |
| Vent / posts / brass | Hood `size 0.900,0.400,10.800` / `0.900,0.400,0.900` / Brass `0.600,0.100,` | 6 / 12 / 6 | 6 / 12 / 6 |
| stool Seats by finish | `grep '^part Seat/Block .* size 2.200,0.400,2.200 '` | walnut 39, black 7, teal 7 | 7 bar + 32 communal, 7 service, 7 UMBRA |
| stool Posts / plates | `size 0.800,1.500,0.800` / `size 1.800,0.300,1.800` | Hood 14 + Lacquer 7, each | 21 |
| block stool bases | `size 1.800,0.800,1.800` | 32 walnut | 32 |
| cabana posts / bands / drapes / canopies | Oak `1.000,11.200,1.000`; Oak at y 31.5; Fabric `0.100,10.000,1.000`; `10.000,0.100,10.000` | 12 / 12 / 60 / 3 | 12 / 12 / 60 / 3 |
| standing tables | Slate `4.000,0.500,4.000`, `1.600,2.800,1.600`, `2.400,0.300,2.400` | 4 / 4 / 4 | 4 |
| sofa Seats / plinths / backs / arms | Seat Fabric `3.600,0.500,2.200`; Oak `2.600,0.700,15.600`; Fabric `0.800,1.700,16.000`; `2.200,1.100,0.800` | 16 / 4 / 4 / 8 | 16 / 4 / 4 / 8 |
| main lounge tables | Oak `5.000,0.300,10.000`, `3.800,1.100,8.800` | 2 / 2 | 2 |
| bar-lounge tables | Slate `6.000,0.300,6.000`, `4.800,1.100,4.800` | 5 / 5 | 5 |
| lamp bases / Lamp lights | `size 0.500,0.700,0.500` / `^light PointLight rgb 255,196,140 brightness 1.200 range 8.000` | Brass 7 + Foil 18 / 25 | 25 |
| lamp shades | Fabric `0.900,0.500,0.900` | 25 | 25 |
| seat-block Seats | Seat walnut `2.600,0.400,2.100` | 20 | 20 |
| lounger Seats / backs | Seat Fabric `3.200,0.500,8.000`; Fabric `3.200,0.900,2.000` | 10 / 10 | 10 |
| bench Seats | `grep '^part Seat/Block Slate '` | 14 x 4.000,0.400,4.000 | 14 |
| main banquette Seats / cushions | Seat Fabric `4.000,0.500,3.200`; Fabric `8.000,0.500,3.200` | 12 / 3 | 12 / 3 |
| club seats (teal / lacquer) | Backs `4.000,3.600,0.800` 33 + `8.000,…` 1; Arms `0.800,1.100,3.200` 68; Cushions `2.400,0.500,1.200` 33 + `6.400,…` 1; Bases Lacquer `3.600,0.700,3.000` 33 + `7.600,…` 1; Seats `2.400,0.500,2.000` 33 + `3.200,…` 2 | as listed | 33 chairs + 1 sofa |
| UMBRA booth Seats | teal Seat `5.000,0.500,2.500` 9, `4.233,0.500,2.500` 18 | 27 | 3 x 9 |
| VIP booth Seats | black Seat `5.000,0.500,2.500` 6, `4.333,0.500,2.500` 12 | 18 | 2 x 9 |
| gold TableRims | Foil cylinder `0.100,3.800,3.800` / `0.300,6.200,6.200` | 15 / 3 | 15 club tables / 3 booth tables |
| trees | Bark (rgb 70,60,52) not book-sized: `grep ' Wood rgb 70,60,52 ' $S \| grep -v 'size 0.300,1\.[0-9]*,0.800 ' \| wc -l` | 132 (42 collide, 90 decor) | 15 + 11 x 9 + 2 x 9 |
| foliage | LeafyGrass `3.000` cubes / `1.200` cubes | 66 / 12 | 11 x 6 / 2 x 6 |
| planters | Grass rgb 98,124,72 small pieces; Concrete at x 191-198, y 20-23; trough BrassLine unions | 11 / 55 / 11 | 11 / 11 x 5 / 11 |
| rugs | upholstery band pieces (12.6 / 14.2 / 13.2 / 14.8 x 0.03) | 28 | 7 x 4 |
| union total | `grep -c '^part UnionOperation'` | 196 | grill 180 (48 Top + 48 rim + 42 hood + 42 ring) + 11 planter lines + 5 kitchen |

Uncertain: none of the counts above; the only interpretive step is that a signature identifies the
constructor (no names in the snapshot). Each signature was checked to be unique to that piece except
where noted in the table (the extra GlowDiffuser, union and fabric sizes are explained).

---

## 4. Lights and Glow parts on tables and furniture

No 5b table lights beyond these; Kit.Light (Kit.luau:147) has no table-specific entry other than
HoodLight, EmberLight and Lamp. Every light is a child of a part in the same model as the furniture it
lights, built by `Kit.light(part, kind[, face])`.

| light (Kit.Light) | class / values | constructor | parent part | position relative to the table | count |
|---|---|---|---|---|---|
| EmberLight | PointLight, LightColorEmber, 1.2 / 8, shadows | Furniture.grillTable | Ember cylinder | table centre (cx, cy); Ember from zTop - EMBER_PIT - EMBER_T to zTop - EMBER_PIT | 48 |
| HoodLight | SpotLight, Face Left (cylinder local X looks down), 3 / 16 / 60 deg | grillTable → hood() | Hood union in HoodAssembly | (cx, cy), hood zFloor + HOOD_Z (union centre +10.4 above its floor, both sizes); SeatResponse tweens it down HOOD_DROP and warms it to LightColorSeated | 42 (not on terrace vents) |
| (Glow part) GlowDiffuser | P.Glow Neon cylinder, no light | hood() | HoodAssembly | (cx, cy), under the hood cavity top | 42 |
| (Neon part) Ember | P.Ember | grillTable | table model | as EmberLight | 48 |
| Lamp | PointLight 1.2 / 8, shadows | Fitout.lamp | LampShade | main lounge: ((tx1 + tx2)/2, ty + LOUNGE_TABLE_HALF - D.LAMP_INSET) on the table top; bar lounge: (gx, gy) + (LOUNGE_LOW_HALF - LAMP_INSET) both axes (north-east corner); UMBRA: each umbraTables() centre, on its top | 2 + 5 + 18 = 25 |
| TrenchEmber | SurfaceLight Top, ember colour, 2 / 10 | Fitout.emberTrench | trench Ember | communal trench | 1 |
| Led | SurfaceLight 0.5 / 4, no shadows, face Right | Fitout.block opts.led | ServiceBar CounterLed | counter's E face top | 1 (the other Led is the club DJ console) |
| BackBar / BackBarLed | SurfaceLight Bottom 2 / 6 or LED 1 / 6, no shadows | Fitout.backBar | each shelf's Glow strip | back-bar | 6 / 3 |
| Chandelier | PointLight 1 / 16 | Fitout.chandelier | Core | over UMBRA clusters/booths at Plan.UMBRA_CHANDELIERS (own Plan list; the cluster rug test matches by exact equality) | 10 |
| Panel | SurfaceLight 0.6 / 8, no shadows | Fitout.backlitPanel | PanelGlow | wall behind UMBRA banquette run 2, one per table bay at t.a ± (SEAT_PITCH - BACKLIT_GAP) | 3 |

Moving a table: all parts are Anchored with no welds. Everything in a grill table (body, chairs,
banquette Seats, HoodAssembly or VentAssembly, both lights) is in one Model, so `PivotTo` moves it
whole, and a rebuild from new Plan coordinates moves it too because every piece derives from (cx, cy).
SeatResponse records every assembly part's CFrame **when the script starts**, finds Seats by
`tableModel:GetDescendants()` and names `HoodAssembly`/`VentAssembly`/`Hood`/`HoodLight`, and stretches
parts named `Rod` or `Post_*`: any 5c Seat must stay in the table model, any detail added to an assembly
moves with it, and those names must not change. **Not** in the table model: the table settings
(`Props.tableSetting`, separate `TableSetting_<x>_<y>` chunks in each zone's Props folder, placed from
`Furniture.tableGeometry` with the same `Tables.*` centres), the main banquette's Rail/Body/Base/
Cushions (`Banquette` chunk), and the UMBRA prop lamps (`TableTop_i`, from `umbraTables()`). These
follow a Plan change on rebuild but not a `PivotTo` of the table. The bar-lounge and main-lounge lamps
are in the same chunk as their table.

---

## 5. Shared constructors vs per-zone copies

Shared across zones:
- `Furniture.grillTable` (+ chair, hood, vent, tableGeometry): main slice, main dining, banquette, east
  wing, terrace, private rooms, and Build.slice. Build.luau only wraps it (`sliceTables`, `diningTable`,
  `terraceGrill`, direct call in Rooms); variants come from opts.
- `Furniture.stool`: three bars (post, via `lowerBar`) and the communal counter (block).
- `lowerBar` (Build.luau helper) + `lowerBars()` data: Bar, ServiceBar, UmbraBar all built by one path.
- `Fitout.seatBlock`: bar-lounge seat blocks and UMBRA club chairs / sofa (`clubSeat`).
- `Fitout.booth`: ECLIPSE VIP and UMBRA booths (finish table and optional rim/cap).
- `Fitout.banquette` + `banquetteSeat`: main banquette and both UMBRA runs.
- `Fitout.loungeTable` (main Oak, bar lounge BlackStone); `Fitout.lamp` (main, bar lounge, UMBRA props);
  `Fitout.roundTable` (clubTable and rimmed booth table); `Fitout.tree` (lounge, planters, UMBRA pots).
- Local `seatRow` (Fitout.luau:193) shared by sofa, bench, seatBlock (n > 1) and booth.
- `Tables.*` (Build.luau:158) shared by furniture and table settings.

Parallel copies / overlaps (candidates if 5c wants one owner per concept):
- Sofas: `Fitout.sofa` (main lounge) and `Fitout.seatBlock` with seats = n and arms (UMBRA) are two
  sofa constructors.
- Tables: `Fitout.standingTable` (square boxes on a base plate), the square table inlined in
  `Fitout.booth` (Pedestal + TableTop), `Fitout.roundTable`, `Fitout.loungeTable`, and the grill table's
  own Top/Pedestal: five table builds.
- Chairs: `Furniture.chair` serves only grill tables; UMBRA's chairs are seatBlocks.
- Backs: booth builds its own backs/frames (`backOn`) rather than reusing banquette.
- Grate/embers: grillTable's round grate loop and `Fitout.emberTrench`'s straight grate loop are
  separate implementations of the same GRATE_BAR / GRATE_PITCH / GRATE_DROP / EMBER_PIT rules.
- UMBRA table positions are derived twice: in Zones.Lower.Umbra (cluster loop, `banquettes()`,
  `booth`) and again in `umbraTables()` for the prop lamps.
- Plinth (lounge tree) and Pot (UMBRA) are inline `Kit.box` calls in Build.luau, not constructors.

---

## 6. Build.slice usage (Build.luau:42)

- `Build.Furniture.grillTable` x 2: "GrillTable_118_44" and "GrillTable_136_44" (SOUTH_TABLE_X at
  SOUTH_TABLE_Y[1]), cover hood, zRaft Z_RAFT, seatResponse only on the first (i == 1).
- `Build.Furniture.grillTable` x 1: "TerraceGrill_162_64", rot, vent, no seatResponse.
- `Build.Furniture.cabana` x 1: "Cabana_181_66", drapes W and E.
- No Fitout or Props constructors.
- Slice snapshot (`studio/snapshots/vertical-slice.txt`, count 487): 18 Seats, 3 Slate unions, 20
  drapes, 3 EmberLights, 2 HoodLights (greps: `grep -c '^part Seat/Block'`,
  `grep -c '^part UnionOperation Slate'`, `grep -c ' Fabric rgb 232,224,208 .* size 0.100,10.000,1.000 '`,
  `grep '^light'`). So any change to these constructors changes the slice gate's snapshot too.
- In Build.building the same pieces are rebuilt by `sliceTables` (Systems.Main, both tables with
  seatResponse) and Systems.Portal (`cabana`, `terraceGrill` with seatResponse); scripts are outside the
  snapshot, so the lines match the slice's.

---

## Constraints for 5c from README §17.4 (code rules) and the furniture sections

- Build code holds no plan coordinates or finish values: layout goes into `plans/render_plan.py` (then
  re-export Plan), dimensions into Kit.Detail (one entry per value, derived entries computed from
  others), finishes into Kit.Palette / Kit.Finish. Build code's only literals: 0, ±1, halving and
  doubling, right-angle yaws, seat counts, TURN, `UDim2.fromScale(1, 1)`; non-right-angle yaws only in
  Plan data.
- Every fixture builds its light via `Kit.light` from Kit.Light; a part with a light inside casts no
  shadow. Palette and Lighting are frozen (ask the user).
- §8 Form: furniture chunky and rectilinear, no thin spindly legs; curves only for columns and grill
  hoods (UMBRA exception: round tables and turned clusters).
- §11: grill table heights fitted to a seated R15 (seat +1.2, top +2.6, hood +8.2..+12.2, chair backs
  level with the top); the SeatResponse behaviour in §4 above.
- §17.6: no anti-climb measures; players may stand on tables.
- Props are decor, no shadow, plain blocks/cylinders (Props.luau header).
