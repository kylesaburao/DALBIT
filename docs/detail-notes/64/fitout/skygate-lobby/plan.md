# SKY GATE's ground hall: the fit-out plan (skygate-lobby, brief 64 items 32 and 33)

Step 1: survey and plan, no code. Builder: skygate-lobby. Sibling on the tower: skygate-sky. Render:
`ground-hall.png` (and `ground-hall.svg`) beside this file. All coordinates are in the study's frame for SKY GATE
(x along the slab, z across it, +z toward the Hanmadang drum, -z toward the street; `src/lower/place.rs` maps them to
the plan with the site in `data/site.json` key `gate`: centre plan (1468.864, -616.338), turn -209.037). Heights are
plan z above the street (0 = the hall floor's top). Paths are under `tools/rs/seoul-facades/` unless given.

## 1. What is there today (the survey)

Sources: the crate at main 8c2a6a813, the committed Towers pages, MOONLIGHT read-only (a `studio-reader`), b6's
seam message of 2026-11-12. In MOONLIGHT the street is world Y -2000.

- **One hall, one street-level lift stop.** SKY GATE's legs start at 1,700, so LegA and LegB have no street stop
  (`Kit.Lifts.TowerFloors`: their lowest stops are LegPark1 and LegPark2, skygate-sky's). The only street-level stop
  is the Core bank's `Lobby` (`Lifts.SkyGate.Lobby`, CENTRAL LIFTS).
- **The hall** (`src/game/ground/hall.rs`, `band.rs`): the outline is `chamferRect(565, 395, 0.15)`: x -282.5 to
  282.5, z -197.5 to 197.5, the four corners cut by 59.25. Area 216,154 square studs (MOONLIGHT's plate is 57,600).
  Floor: a TowerPave slab, top at 0. Ceiling: the collar slab's foot at 88 (TowerConcrete), so 88 clear. Walls: one
  TowerGlass pane per face, 0 to 110, nothing behind it. No columns inside. Outside the glass: the plinth band (0 to
  12) and the piers (12 to 88, 25 deep).
- **The street portal:** face 2 (-z), middle at (-37.2, -197.5), 14 wide, 12 high, 25 deep through the plinth. It has
  no frame, canopy or threshold today (b7's T1 adds the frame, threshold and lit head).
- **The drum side:** the junction bay's glass is set back 18, one pane at z 179.3. No opening and no floor beyond it
  today (brief 64 item 30.1).
- **In the hall today:** 114 rows: 61 floor pieces; the Below stair's opening at x -49 to -31, z 142 to 171 with its
  guard; the service-lift shaft 20 by 15 at x -75 to -50, z 113 to 136, concrete to 88; the LiftLobby, 39 parts
  (footprint 23.5 by 30, 15 high, centre (-20.0, 47.6), on plan axes so 29 degrees off the tower, a 26-wide mouth, two
  doors 5 by 8.5). 2 SpotLights, 4 Neon slots. No reception, seating, sign or planter.
- **Finding for b6 and the director (not mine to fix):** in the committed rows the entrance face's glass
  (`SkyGate.collar-0-3-0`) is one uncut colliding pane 446.5 by 110; the lowering cuts only `ground.doors` (the park
  stops'). The street portal may be closed by glass. Read from the rows, not walked in Play.

### What b6's item 30 changes here (b6's seam message; numbers to follow from its implementer)

- 30.3: the LiftLobby turns to the tower's frame about its own centre (it stays near (-20, 48)), its mouth along the
  turned local x; a core of house core walls goes behind and round it from the floor to the 88 slab. Clear sizes, the
  mouth's side and the wall faces are to come.
- 30.1 (waiting on the user's acceptance of the design): a stone infill on the drum side, a passage floor at 0 from
  the drum seam into the hall, and a framed glass door at least 12 wide in the junction-bay glass. The neck's centre is
  at (11.8, 210.6), so the door is near (11.8, 179.3): to be confirmed by b6.
- 30.2: the ground gaps outside the hall are b5's Site, not the fit-out's.
- The seam: b6 lands one `Fitout` element kind, `src/game/fitout.rs` and a stub per package; this package owns only
  `src/game/fitout/skygate_lobby.rs`, its folder and its tests. Rows carry parts (collide, seat, shadow flags) and
  lights (`GameLight`). Rows cannot carry text today.

## 2. The restaurant's level (what was measured)

From `studio/build/Build/*.luau`, `studio/snapshots/building.sums` and MOONLIGHT (54,924 parts; 160 PointLights, 139
SpotLights, 160 SurfaceLights in `Dalbit.Building`).

- **Kinds and their make-up** (parts per unit, counted from the constructors): two-seat sofa 35 and armchair 22
  (`Fitout.loungeChair`: toe, sabots, body, back, arms with rolls and welts, cushions with welts and tufts, the Seat
  as the cushion's top panel); low table 36 (`loungeTable`); rug 24; dining chair 48 (`Furniture.koreanChair`);
  lift-hall bench 9; console with moon jar 20; vitrine 18; planter with bamboo 30; host desk 5; standing table 3;
  table lamp 6, floor lamp 6, downlight 5, cove 3 per run; slat screen 16 per 8 of run; oak raft (frame, slats at 2,
  brass caps, 4 hangers); sign plate 1 with a SurfaceGui.
- **Construction:** black stone skirting 0.5 by 0.25 and a crown; walnut slat panelling at 1.5 pitch with brass
  reveals; lift-hall cladding of a stone wainscot to 2 and slats at 0.8; door casings of two jambs and a head with a
  brass threshold; slat ceilings with glowing slots; floor tiles 8 by 8 (HWA 16 by 16), 0.2 thick, each 0.1 short of
  its cell so the joint is a shadow gap; all light hidden (carriers, diffusers, shades), one warm colour.
- **Density** (Snapshot lines per 100 square studs): waiting lounge 77, UMBRA 67, east wing dining 70, glass bar 41,
  the lift lobbies about 70 without their moon discs, the whole building 49.
- **Clearance** (README section 4): primary routes 12, aisles 6, 6 to any column, everything reachable. Seating
  groups float off the walls (`docs/ops/rules.md` "Layout and clearance").

## 3. The programme

The hall is a megatall's public ground floor between the street and the stadium: 565 by 395 and 88 high, close to
four times MOONLIGHT's plate. It is planned the way MOONLIGHT's main floor is (one tall volume, zones made by floating
oak rafts at 24 and by free-standing pieces), as six furnished zones round a cross of clear walks. Nothing touches
the glass: a 12-wide promenade runs inside it all round.

| Zone | Rectangle (x0, z0 to x1, z1) | What it is |
|---|---|---|
| Arrival hall | -12, -172 to 62, -28 | Entry mat and wind screens at the portal; the reception desk (40 long, facing the portal, east of the spine) under its raft with a slat screen behind; two lounge groups and four armchair groups for waiting |
| Lift forecourt | the 4-deep band round b6's core, -54, 16 to 14, 84 | Benches, planters, two consoles with jars, two vitrines, a directory totem, and one tteulsal screen with a hanji glow on the core's street face (SKY GATE's own motif from the study's lift stops) |
| Passage hall | x 26 to 48, z 96 to 172, and the shaft's faces | The walk to the stadium door: benches and planters east of it, the service shaft clad as a lift-hall wall, planter rails beside the Below stair's guard |
| Bar lounge | -246, -158 to -62, -28 | An open-fronted bar pavilion (a 16-high panelled back wall and returns, a slat canopy, a 44-long counter, 14 stools, a back bar of shelves, bottles and glass racks, pendants); eight lounge groups under rafts, eight cafe sets, four armchair groups, standing tables, slat screens |
| Garden court | -246, 4 to -100, 158 | Nine planting beds (maples, bamboo, azalea, moss, rocks, uplights), a pond with stepping stones and a slab bridge, a tea pavilion (a raised deck, posts, a slat roof, lanterns, floor tables and cushions), stone lanterns, benches, two armchair groups |
| Gallery | 72, -158 to 156, -28 | Ten free-standing display walls with picture lights, twelve vitrines, eight plinths with stacked forms, benches |
| Library | 164, -158 to 246, -28 | Six double-sided bookcases with books, four reading tables of six chairs with lamps under rafts, two lounge groups |
| Stadium concourse | 52, 4 to 246, 158 | Beside the stadium door: a ticket and information pavilion with a queue, a cloakroom pavilion, two kiosks, twelve standing tables, eight lounge groups under rafts, six armchair groups, benches |
| Envelope | the whole hall | The stone tile floor with brass inlays, a kerb skirting and steel mullion fins inside the glass, beams, ribs and glowing coffers under the 88 slab |

It is an adults' place: a bar with a real back bar, a library, a gallery. Nothing is gameplay: no ordering, NPCs or
runtime in this pass (a later brief if the user wants them).

### Walks kept clear (reserved first, as keep-outs)

| Walk | Rectangle | Width |
|---|---|---|
| Spine, portal to the core | x -49 to -25, z -197.5 to 4 | 24 |
| Cross route | x -270 to 270, z -24 to 0 | 24 |
| Core ring | between the dress band and x -66 to 26, z 4 to 96 | 12 all round, so the mouth is clear whichever side 30.3 puts it |
| North leg, core to the stadium door | x 0 to 24, z 96 to 179.3 | 24 |
| Below stair landing | x -61 to -19, z 130 to 183 | 12 round the opening |
| Service shaft landing | x -87 to -38, z 101 to 148 | 12 round the shaft |
| Promenade | 12 inside the glass, all round (and inside the junction-bay glass) | 12 |

The core's keep-out is x -50 to 10, z 20 to 80 (60 by 60, a guess that bounds a turned 23.5 by 30 lobby and its core
walls; it is replaced by b6's numbers before any implementer starts, and the ring and band move with it). Inside every
zone, aisles between groups are at least 6 (the sketch uses 8) and each zone meets a walk on at least two sides. The
sketch behind the render places every piece and reports no piece inside a walk, the core or the 12 promenade, and no
two pieces overlapping.

## 4. What gets built, by kind

| Kind | The restaurant's counterpart | Parts each | Notes |
|---|---|---|---|
| Lounge group L4 (2 sofas, 2 armchairs, low table, rug, 2 side tables, floor lamp, table lamp, planter) | The waiting lounge (`Hall.waitingLounge`, `Fitout.loungeChair`, `loungeTable`, `rug`, `floorLamp`, `lamp`, `planter`) | 236 (70 + 44 + 36 + 24 + 20 + 6 + 6 + 30) | 6 Seats, 3 lights |
| Armchair group L2 (4 armchairs, low table, rug, side table with lamp) | the same | 164 (88 + 36 + 24 + 16) | 4 Seats, 1 light |
| Cafe set (table, 4 chairs, table lamp) | A dining table's chairs (`Furniture.koreanChair`, 48) and `lamp` | 218 (20 + 192 + 6) | 4 Seats, 1 light |
| Reading table set (long table, 6 chairs, 2 lamps) | the same | 340 (40 + 288 + 12) | 6 Seats, 2 lights |
| Oak raft at 24, hung from the slab (frame 4, 13 slats, 4 caps, 4 hangers, 2 downlights of 5) | `Raft.raft`, `Fitout.downlight` | 35 | 2 lights; the reception's raft is 56 with 6 downlights |
| Bar stool | The glass bar's stools | 8 | 1 Seat |
| Standing table | `Fitout.standingTable` | 3 | |
| Bench | `Circulation.hallBench` | 9 | 1 Seat |
| Planter with bamboo | `Fitout.planter`, `Circulation.bamboo` | 30 | 1 spot (the house uses 2) |
| Console with jar, vitrine | `hallConsole`, `moonJar`, `hallVitrine` | 20, 18 | 1 light each |
| Slat screen | `Fitout.slatScreen` | 16 per 8 of run | |
| Panelled pavilion wall, both faces | `Architecture.panelled` inside, `Core.cladWall` outside, skirting and crown | 3.4 per stud of run | bar 72, tickets 60, cloakroom 96 of run |
| Slat canopy or ceiling with slots | `slatCeiling` | one slat per 0.8, plus 4 slots, a lid and fascia | |
| Counter (bar, reception, tickets, cloakroom) | The host desk and the glass bar's counter (body, kick, brass line, top, foot rail, ends) | 20 to 30 | |
| Back bar | The glass bar's shelves and bottles | 326 (carcass 12, shelves 12, 120 bottles of 2, racks 40, coolers and taps 22) | |
| Display wall (body, skirting, cap, ends, 4 framed works, 2 picture lights) | `Fitout.pictureLight`, the house's framed pieces | 34 | 2 lights |
| Bookcase, double-sided 16 long | UMBRA's bookcases | 68 (carcass 8, shelves 10, 50 book blocks) | UMBRA's own count was not read: to be measured before the build |
| Planting bed 28 by 24 (kerb 8, soil, 2 maples of about 45, 4 bamboo clumps of 20, azaleas, moss, 6 rocks, 3 uplights) | README section 10 and the crate's `game/planting` shapes | 221 | 3 lights; the maple's count is an estimate, to be taken from `planting` |
| Tea pavilion | The portal's timber pieces and the hanji lantern (`Hall.lantern`) | 316 | 16 Seats (floor cushions), 4 lights |
| Stone lantern | `StreetKit`'s seokdeung | 8 | 1 light |
| Floor tiles 16 by 16, 0.2 thick, 0.1 shadow joint | `Surfaces.tileField` (HWA's size) | 900 | 844 whole, 56 cut |
| Inlays | The brass threshold strips | 100 | |
| Kerb skirting inside the glass | The skirting | 40 | 1 high, clear of b7's trim outside |
| Mullion fins and transoms inside the glass | The facade's mullions (`Facade`) | 534 | 144 fins at about 12.4 (six per pier bay), each with a shoe and head; transoms at 12 and 44; opaque TowerSteel (nothing transparent behind TowerGlass) |
| Beams, ribs and glowing coffers under the slab | The soffit and the lift hall's slots | 359 | 20 beams on the pier bays, 51 ribs, 24 coffers of 4 slots; Neon slots, no Light instances at 88 |
| Sign plates | `Circulation.sign` | 1 each | blocked: see section 7 |

Finishes are existing Kit entries only: `Kit.SeoulTowers` (TowerOak, TowerStone, TowerPlinth, TowerConcrete,
TowerSoffit, TowerSteel, TowerBronze, TowerAccentMetalSkyGate, TowerHanji, TowerWarm, TowerCanopy, TowerRock,
TowerWater, the planting set) and the house palette keys the LiftLobby already uses (BlackStone, Walnut, Glow,
Stainless, Hood). Upholstery uses the house's seat finishes if b6 confirms a house Finish key can be named from a row;
otherwise TowerCanopy. Lights use existing `Kit.Light` kinds only. No new Kit value is asked for.

## 5. The part estimate

Counts come from the sketch that draws the render (each piece placed, then counted), times the per-unit figures
above. Fixed pieces are summed from their own make-up.

| Zone | Piece | Count | Parts | Lights | Seats |
|---|---|---|---|---|---|
| **arrival** | | | **1898** | **42** | **30** |
| | vestibule: mat well (frame 4, mat, 14 ribs) and 2 totems of 8 | 1 | 35 | 2 | 0 |
| | reception: desk 40 long (24), 3 lamps (18), 3 terminals (9), back slat screen (110), rug (24), 6 queue posts (18); 3 lamp and 2 wash lights | 1 | 203 | 5 | 0 |
| | reception raft 56 x 26 with 6 downlights | 1 | 56 | 6 | 0 |
| | slat screen 16 long | 2 | 64 | 0 | 0 |
| | lounge group L4 | 2 | 472 | 6 | 12 |
| | armchair group L2 | 4 | 656 | 4 | 16 |
| | spine floor lamp (6 parts; every second one lit) | 14 | 84 | 7 | 0 |
| | planter with bamboo | 8 | 240 | 8 | 0 |
| | bench | 2 | 18 | 0 | 2 |
| | oak raft | 2 | 70 | 4 | 0 |
| **core** | | | **360** | **10** | **4** |
| | lift forecourt on the core's faces: tteulsal screen with hanji glow, 2 consoles with jars, 2 vitrines, directory totem | 1 | 204 | 6 | 0 |
| | bench | 4 | 36 | 0 | 4 |
| | planter with bamboo | 4 | 120 | 4 | 0 |
| **passage** | | | **332** | **6** | **4** |
| | service shaft cladding (wainscot, 88 slats, caps) and stair head planter rails | 1 | 160 | 2 | 0 |
| | bench | 4 | 36 | 0 | 4 |
| | planter with bamboo | 4 | 120 | 4 | 0 |
| | totem | 2 | 16 | 0 | 0 |
| **routes** | | | **600** | **14** | **20** |
| | bench | 20 | 180 | 0 | 20 |
| | planter with bamboo | 14 | 420 | 14 | 0 |
| **bar** | | | **5850** | **72** | **110** |
| | bar pavilion: back wall and returns 72 run, slat canopy, 2 coves | 1 | 320 | 2 | 0 |
| | bar counter 44 long, back bar (shelves, bottles, glass racks), 8 pendants | 1 | 404 | 8 | 0 |
| | 14 bar stools | 1 | 112 | 0 | 14 |
| | standing table | 6 | 18 | 0 | 0 |
| | lounge group L4 | 8 | 1888 | 24 | 48 |
| | cafe set | 8 | 1744 | 8 | 32 |
| | armchair group L2 | 4 | 656 | 4 | 16 |
| | planter with bamboo | 10 | 300 | 10 | 0 |
| | slat screen 16 long | 4 | 128 | 0 | 0 |
| | oak raft | 8 | 280 | 16 | 0 |
| **garden** | | | **2852** | **39** | **32** |
| | tea pavilion: deck 36 x 24, 6 posts, slat roof, 4 lanterns, 4 floor tables, 16 cushions, tea sets, 2 low screens | 1 | 316 | 4 | 16 |
| | pond: kerb, water, 9 stepping stones, slab bridge, rocks; 60 path slabs | 1 | 99 | 0 | 0 |
| | planting bed | 9 | 1989 | 27 | 0 |
| | armchair group L2 | 2 | 328 | 2 | 8 |
| | bench | 8 | 72 | 0 | 8 |
| | stone lantern | 6 | 48 | 6 | 0 |
| **gallery** | | | **676** | **32** | **8** |
| | display wall | 10 | 340 | 20 | 0 |
| | vitrine | 12 | 216 | 12 | 0 |
| | plinth with stacked forms | 8 | 48 | 0 | 0 |
| | bench | 8 | 72 | 0 | 8 |
| **library** | | | **2540** | **29** | **36** |
| | bookcase | 6 | 408 | 0 | 0 |
| | reading table set | 4 | 1360 | 8 | 24 |
| | lounge group L4 | 2 | 472 | 6 | 12 |
| | planter with bamboo | 3 | 90 | 3 | 0 |
| | oak raft | 6 | 210 | 12 | 0 |
| **concourse** | | | **4684** | **70** | **84** |
| | ticket and information pavilion: wall 60 run, canopy, counter 36, 4 terminals, 4 lamps, 2 coves | 1 | 329 | 6 | 0 |
| | queue rails: 24 posts, 22 belts | 1 | 94 | 0 | 0 |
| | cloakroom pavilion 32 x 16: walls 96 run, ceiling, counter, 6 coat rails, door frame | 1 | 489 | 4 | 0 |
| | kiosk | 2 | 160 | 4 | 0 |
| | lounge group L4 | 8 | 1888 | 24 | 48 |
| | armchair group L2 | 6 | 984 | 6 | 24 |
| | standing table | 12 | 36 | 0 | 0 |
| | bench | 12 | 108 | 0 | 12 |
| | planter with bamboo | 10 | 300 | 10 | 0 |
| | totem | 2 | 16 | 0 | 0 |
| | oak raft | 8 | 280 | 16 | 0 |
| **envelope** | | | **1933** | **0** | **0** |
| | floor: 16 x 16 stone tiles 0.2 thick (844 whole, 56 cut at the chamfers and holes) | 1 | 900 | 0 | 0 |
| | floor: brass and dark stone inlay strips at the spine, the cross route and each zone | 1 | 100 | 0 | 0 |
| | perimeter: stone kerb skirting, 40 runs | 1 | 40 | 0 | 0 |
| | perimeter: 144 steel mullion fins with shoe and head; 96 transom pieces; 2 inner portal reveals of 3 | 1 | 534 | 0 | 0 |
| | ceiling: 20 primary beams, 51 ribs, 24 coffers of 4 glow slots (slot and 2 lips) | 1 | 359 | 0 | 0 |
| **Total** | | | **21725** | **314** | **328** |

- **Estimate: 21,725 parts, 314 lights, 328 Seats.** With 10% for cuts, joints and the pieces whose counts are still
  estimates (the maple, the bookcase, the pendants), **the share asked for is 24,000 parts**: 6.8% of
  the 352,509 between the place (397,491) and the 750,000 cap.
- **Against the restaurant:** every piece is built as finely as its counterpart (the same sub-parts). The furnished
  zones run from 6 to 24 lines per 100 square studs (bar lounge 5,850 over 23,920 is 24; library 2,540 over 10,660 is 24; concourse 4,684 over 29,876 is 16; garden 2,852 over 22,484 is 13; gallery 676 over 10,920 is 6, a gallery being mostly floor)
  against the restaurant's 41 to 77, because groups stand 8 apart under an 88 ceiling instead of 3 to 6 under 16 to
  48, and the whole hall is 10 per 100 against the building's 49 because half of it is walk. If the user wants the
  restaurant's spacing as well as its detail, the wings take about twice the groups (20 more L4 with rafts, 16 more L2, 8 more cafe sets: 9,788), about 10,800 more with the allowance (see
  section 7, question 5).
- **Lights:** 314 Light instances (the restaurant has 459 on a quarter of the area), all on lamps, rafts, planters,
  cases and pavilions below 24; the 88 ceiling is lit by Neon slots only.

## 6. Elements, keep-outs and files

- **Elements** (one per zone, so a change rebuilds one zone): `seoul.towers.facade.towers.SkyGate.fitout.Lobby.<zone>.0`
  for `floor`, `perimeter`, `ceiling`, `arrival`, `core`, `passage`, `routes`, `bar`, `garden`, `gallery`, `library`,
  `concourse`; models at `SkyGate.Lobby.Fitout.<zone>`. No row joins an existing element.
- **Construction architecture:** the walks in section 3, the core, the stair and shaft, the portal's inner threshold
  (b7's T1) and the stadium door are reserved as keep-outs first; every piece is placed against them from one layout
  table, so the clearance holds by construction. Checks are local and of two tiers: blocking (a piece in a walk, two
  pieces overlapping, a piece through the glass or the core, a Seat that cannot be reached at 6) and warning.
  Intended contacts (hangers on the slab, fins on the kerb, pieces on the tiles) are declared. No fix-up loops.
- **Files this package adds** (all under `src/game/fitout/`): `skygate_lobby.rs` (the entry, replacing b6's stub) and
  `skygate_lobby/`: `layout.rs` (zones, walks, the placement table), `envelope.rs` (floor, perimeter, ceiling),
  `rafts.rs`, `pavilions.rs` (walls, canopies, counters, the back bar), `garden.rs`, `gallery.rs`, `zones.rs` (one
  function per zone), `check.rs`; tests in `tests/fitout_skygate_lobby.rs`. Docs: this folder and
  `docs/builders/skygate-lobby.md`. README section 33.4 gains the hall's fit-out at the turn.
- **Shared furniture (a proposal for the director):** the six packages all need the same sofa, armchair, tables,
  lamps, planter, bench, raft and screen. They should be one module (`src/game/fitout/pieces/`, values in one table)
  with one owner, not six copies. Proposed: b6 owns it with the skeleton, or the director names one fit-out builder;
  skygate-lobby can write it. Until that is settled the piece files above are not in this package's list.

## 7. Departures from the accepted study and open questions

The study (`facade-3d.html`, items 18, 20, 23) draws the hall as a glass volume behind the plinth and piers with
nothing inside; item 27 left its fit-out to this pass. Every study piece keeps its place and size. Each item below
adds something that can be seen from outside or meets another owner, so each needs the user's word (1 to 5) or an
owner's agreement (6 to 9). One proposed answer each.

1. **A lit, furnished hall seen through the collar glass.** b6's record says the collar glass gets no lit rooms; with
   the fit-out the lamps, rafts and pavilions show through it from the street at night. Proposed: yes, the hall reads
   as a warm, low-lit lobby through the dark glass (the house colour, nothing above 24 but the coffers' glow).
2. **Mullion fins and transoms inside the hall's glass**, and **beams and coffers under the 88 slab.** The study
   draws one pane per face and a flat slab. Proposed: yes to both, inside only, in dark steel and soffit concrete,
   so the outside keeps the study's pane and piers.
3. **Rooms inside the hall** (the bar, ticket and cloakroom pavilions, 16 high, free-standing, none against the
   glass). Proposed: yes; they are furniture-scale buildings under the tall volume, as MOONLIGHT's rafts and screens
   are.
4. **Signs.** Reception, lifts, bar, gallery, library, tickets, cloakroom and the way to Hanmadang need lettered
   plates and a directory; rows cannot carry text today (it needs a rows change in b5's `seoul-core`, where
   `ElementWriter::sign` exists without a caller here, and the Luau reader). Proposed: the director asks b5 and b6
   for sign rows; the plates and their texts (Korean over English, one row, no middle dot) come as a follow-up list for
   the user, and nothing lettered is faked from parts meanwhile.
5. **Spacing.** Proposed: the plan as drawn (24,000 parts); the denser option (about 34,800) only if the user asks.
6. **The floor (b6).** The tiles sit on b6's slab, top at 0.2, with a brass ramp strip at the portal, the lift mouth
   and the stadium door. Alternative: b6 lowers the slab's top to -0.2 inside the glass so the tiles finish at 0.
   Proposed: the first (no change to b6's element), unless b6 prefers the second.
7. **The core (b6).** The dress band (benches, consoles, vitrines, the tteulsal screen) stands against the outer
   faces of b6's 30.3 core, and nothing of the fit-out goes inside the LiftLobby model (its mouth is 26 by 9.5 and
   the runtime adds the call panel and plate). Needs b6's faces and mouth side.
8. **The portal and the glass (b7).** The fit-out starts at the glass's inner face: the kerb, fins and the mat well
   stop clear of b7's T1 frame and threshold. To be agreed with b7 once item 30 fixes the portal.
9. **The stadium door (b6, 30.1).** The north leg and the concourse are drawn for a door near (11.8, 179.3); they
   shift with b6's final position.

## 8. What was not checked

- Nothing was walked in Play; MOONLIGHT was read in Edit mode only.
- The lift core's size, the mouth's side and the stadium door's place are b6's, to come; the render marks them.
- Per-unit counts for the maple, UMBRA's bookcase and the pendants are estimates (section 4).
- `Kit.Light` kinds for each lamp are to be picked from the existing entries at the build.
