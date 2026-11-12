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
- **The drum side:** the junction bay's glass is set back 18, one pane at z 179.5 (the study's 18 off the 197.5 face). No opening and no floor beyond it
  today (brief 64 item 30.1).
- **In the hall today:** 114 rows: 61 floor pieces; the Below stair's opening at x -49 to -31, z 142 to 171 with its
  guard; the service-lift shaft, 20 by 15 on plan axes (29 degrees off this frame), inside x -75 to -50, z 113 to 136
  (the box the walks use), concrete to 88; the LiftLobby, 39 parts
  (footprint 23.5 by 30, 15 high, centre (-20.0, 47.6), on plan axes so 29 degrees off the tower, a 26-wide mouth, two
  doors 5 by 8.5). 2 SpotLights, 4 Neon slots. No reception, seating, sign or planter.
- **Finding, sent to b6:** the entrance face's glass (`SkyGate.collar-0-3-0`) stands uncut across the street portal
  (read from the committed rows; b6 confirmed it in MOONLIGHT on all three towers and its 30.3 implementer is cutting
  it). This plan takes the portal as open, 14 by 12.

### What b6's item 30 changes here (b6's seam message; numbers to follow from its implementer)

- 30.3: the LiftLobby turns to the tower's frame about its own centre (it stays near (-20, 48)), its mouth along the
  turned local x; a core of house core walls goes behind and round it from the floor to the 88 slab. Clear sizes, the
  mouth's side and the wall faces are to come.
- 30.1 (waiting on the user's acceptance of the design): a stone infill on the drum side, a passage floor at 0 from
  the drum seam into the hall, and a framed glass door at least 12 wide in the junction-bay glass. The neck's centre is
  at (11.8, 210.6), so the door is near (11.8, 179.5): provisional. b6 (2026-11-12): the door is being drawn for the user; b5's
  stadium closure has three doored openings per joint span, each 16.667 clear, and the tower's door lines up with
  the axis opening or with all three.
- 30.2: the ground gaps outside the hall are b5's Site, not the fit-out's.
- The seam: b6 lands one `Fitout` element kind, `src/game/fitout.rs` and a stub per package; this package owns only
  `src/game/fitout/skygate_lobby.rs`, its folder and its tests. Rows carry parts (collide, seat, shadow flags) and
  lights (`GameLight`). Rows cannot carry text today. b6 owns the shared furniture module
  `src/game/fitout/pieces` and merges the six packages' piece lists into it.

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
| Arrival hall | -12, -172 to 62, -28, and the spine's edges | Entry mat and wind screens at the portal; the reception desk (40 long, facing the portal, east of the spine) under its raft with a slat screen behind; two lounge groups and four armchair groups for waiting |
| Crossing | above x -61 to -13, z -36 to 12 | The hall's centrepiece over the meeting of the spine and the cross route: a field of 48 hanji lanterns hung between 36 and 76 (the main hall's lantern, `Hall.lantern`, many times over), and four floor lamps at the crossing's corners |
| Lift forecourt | the 4-deep band round b6's core, -54, 16 to 14, 84 | Benches, planters, two consoles with jars, two vitrines, a directory totem, cladding on the core's faces if b6 leaves them bare, and the hall's feature wall: a tteulsal screen 40 wide and 40 high with a hanji glow behind it, on a core face that is not the mouth's (SKY GATE's own motif from the study's lift stops); it takes the widest free face less 4 at each end, so it is narrower than 40 if b6's core is. The band leaves the mouth's face clear for the mouth's width (26) and 6 either side; the render draws the mouth on the street face, a provisional side until b6 gives it, with the band's pieces on the other three faces and at that face's two ends; its pieces stand a hair off b6's faces, never joined into them |
| Passage hall | x 26 to 48, z 96 to 172, and the shaft's faces | The walk to the stadium door: benches and planters east of it, the service shaft clad as a lift-hall wall, clear of its door |
| Bar lounge | -246, -158 to -62, -28 | An open-fronted bar pavilion 30 by 48, open to the east (a 16-high panelled back wall and returns; from the wall out: the back bar 4 deep, a staff aisle 8, the counter 4, the stools, and the slat canopy's edge 9 beyond them; a staff door in the south return; a 44-long counter, 11 stools with backs, a back bar of shelves, bottles and glass racks, pendants); eight lounge groups under rafts, eight cafe sets, four armchair groups, five standing tables, slat screens |
| Garden court | -246, 4 to -100, 158 | Nine planting beds (maples, bamboo, azalea, moss, rocks, uplights), a pond with stepping stones and a slab bridge, a tea pavilion (a deck 1 above the floor, reached by its 1-stud riser on the two long sides, posts, a slat roof, lanterns, floor tables and cushions), garden floor lamps, benches, two armchair groups |
| Gallery | 72, -158 to 156, -28 | Ten free-standing display walls with picture lights, twelve vitrines, eight plinths with stacked forms, four benches |
| Library | 164, -158 to 246, -28 | Six double-sided bookcases with books, four reading tables of six chairs with lamps under rafts, two lounge groups |
| Stadium concourse | 52, 4 to 246, 158 | Beside the stadium door: a ticket and information pavilion with a queue, a cloakroom pavilion with a 20-wide counter opening and a staff door, two kiosks, twelve standing tables, eight lounge groups under rafts, six armchair groups, benches |
| Envelope | the whole hall | The stone tile floor with brass inlays (its top at 0), a kerb skirting inside the glass, beams, ribs and glowing coffers under the 88 slab |

The hall's own doors are not this package's: the street portal's frame and threshold are b7's T1, and the stadium
door and the lift doors are b6's. The doors built here are the pavilions' three (each a casing of two jambs and a head,
a leaf, a threshold and a pull: 6 parts).

It is an adults' place: a bar with a real back bar, a library, a gallery. Nothing is gameplay: no ordering, NPCs or
runtime in this pass (a later brief if the user wants them).

### Walks kept clear (reserved first, as keep-outs)

| Walk | Rectangle | Width |
|---|---|---|
| Spine, portal to the core | x -49 to -25, z -197.5 to 4 | 24 |
| Cross route | x -270 to 270, z -24 to 0 | 24 |
| Core ring | between the dress band and x -66 to 26, z 4 to 96 | 12 all round, so the mouth is clear whichever side 30.3 puts it |
| North leg, core to the stadium door | x 0 to 24, z 96 to 179.5 | 24 |
| Below stair landing | x -61 to -19, z 130 to 171 | 12 on the south (the stair's arrival side) and 12 either side |
| Service shaft landing | x -87 to -38, z 101 to 148 | 12 round the shaft |
| Promenade | 12 inside the glass, all round; 12 inside the junction-bay glass too, except where b6's Below stair opening itself stands 8.5 from that glass (about 7.5 with its rail) (a fact of the hall, raised with b6; it is a dead end beside the stair, not a route) | 12 |

The core's keep-out is x -50 to 10, z 20 to 80 (60 by 60, a guess that bounds a turned 23.5 by 30 lobby and its core
walls; it is replaced by b6's numbers before any implementer starts, and the ring and band move with it). Inside every
zone, aisles between groups are at least 6 (the sketch uses 8 between seating groups) and each zone opens onto the cross route or the
core ring on one side and onto the promenade on its outer sides. The sketch behind the render places every piece and checks that no piece is inside a walk, the
core, the 12 promenade or 12 of the junction-bay glass, that no two pieces overlap, and that every two pieces stand
at least 6 apart; it reports none. The exceptions, each one piece of furniture in use: the bar's counter and stools
under its canopy, the dress band's pieces along the core, and a raft over its group (rafts are overhead, at 24). A zone's rectangle is a
planning line, not a piece (the four outer zone corners, the bar lounge's, the library's, the garden's and the concourse's, are each 11.8 from a
chamfer; no piece is within 12 of any glass; the
nearest is 12.5, a planter by the junction-bay glass). The study's jamb piers at the bay's two ends (20 wide, 20.5 deep, their inner faces at z 178.5,
`facade-3d.html:497-499`) are kept 12 clear as well; the bay's ends come from the crate's bay (`r0`, `r1`) at the build,
and the render's bay line is provisional.

## 4. What gets built, by kind

| Kind | The restaurant's counterpart | Parts each | Notes |
|---|---|---|---|
| Lounge group L4 (2 sofas, 2 armchairs, low table, rug, 2 side tables, floor lamp, table lamp, planter, table-top pieces) | The waiting lounge (`Hall.waitingLounge`, `Fitout.loungeChair`, `loungeTable`, `rug`, `floorLamp`, `lamp`, `planter`) and the tables' top props | 248 (70 + 44 + 36 + 24 + 20 + 6 + 6 + 30 + 12) | 6 Seats, 3 lights |
| Armchair group L2 (4 armchairs, low table, rug, side table with lamp, table-top pieces) | the same | 172 (88 + 36 + 24 + 16 + 8) | 4 Seats, 1 light |
| Cafe set (table, 4 chairs, table lamp, table-top pieces) | A dining table's chairs (`Furniture.koreanChair`, 48) and `lamp` | 228 (20 + 192 + 6 + 10) | 4 Seats, 1 light |
| Reading table set (long table, 6 chairs, 2 lamps, books) | the same | 360 (40 + 288 + 12 + 20) | 6 Seats, 2 lights |
| Oak raft at 24, 28 by 26, hung from the slab | `Raft.raft` (`Raft.luau:72-137`): 4 fascia, 13 slats, 2 brass caps per slat, a diffuser and a top panel, 4 hangers of 4 (rod, turnbuckle, 2 nuts); `Fitout.downlight` | 71 (4 + 13 + 26 + 2 + 16 + 2 downlights of 5) | 2 lights; one over each L4. Slats are counted across the long side at 2 (`Raft.luau:85-86`). Over each reading table a raft 20 by 14 is 59 (9 slats, 18 caps). The reception's raft, 56 by 26 with 6 downlights, is 133 (27 slats). Rafts are overhead: they are not floor obstacles and may stand closer than 6 to each other |
| Hanji lantern field | `Hall.lantern` | 1,056 (48 lanterns of 22: `Hall.luau:358` builds 4 posts and 12 rails, plus 4 paper faces, a glow core and a hanger rod) | 12 lights (the house's Lantern kind): they make the field glow and do not reach the floor, which the lamps at the crossing's corners light. A 6 by 8 grid at 6 over x -61 to -13, z -36 to 12, each on a rod from the slab, staggered between 36 and 76 |
| Counter stool with back and swivel | `Furniture.counterStool` (`Furniture.luau:331-405`: 33, and 38 with its back and swivel) | 38 | 1 Seat; 11 along the 44-long counter at the house's pitch of 4 |
| Standing table | `Fitout.standingTable` | 3 | |
| Bench | `Circulation.hallBench` (4.5 by 1.6, `Plan.LOBBY_BENCH_D`) | 9 | 1 Seat |
| Planter with bamboo | `Fitout.planter`, `Circulation.bamboo` | 30 | 1 light at the rim (the house lights its planters with 2 ceiling spots; this hall has no ceiling near them) |
| Console with jar, vitrine | `hallConsole`, `moonJar`, `hallVitrine` | 20, 18 | 1 light each |
| Slat screen | `Fitout.slatScreen` (a plinth, 4 frame pieces, 9 slats per 8 of run) | 24 for 16 long, 54 for the reception's 40 (49 slats and 5) | |
| Totem (a standing sign post: base, body, cap, brass line, plate, 3 trims) | The directory plate and `Circulation.sign` | 8 | its lettered plate waits for sign rows (section 7 item 4) |
| Tteulsal feature screen 40 by 40 | The lift lobbies' moon discs (the house's feature wall, about 437 parts each) | 300 (21 stiles, 21 rails, about 250 lattice bars, hanji backing and glow) | 2 lights |
| Panelled pavilion wall, both faces | `Architecture.panelled` inside, `Core.cladWall` outside, skirting and crown | 3.4 per stud of run | bar 72, tickets 60, cloakroom 96 of run |
| Slat canopy or ceiling with slots | `slatCeiling` | one slat per 0.8, plus 4 slots, a lid and fascia | |
| Pavilion door | `Architecture.casing` (3), a leaf, a brass threshold, a pull | 6 | three: the bar's and the tickets' staff doors, the cloakroom's |
| Counter (bar, reception, tickets, cloakroom) | The host desk and the glass bar's counter (body, kick, brass line, top, foot rail, ends) | 20 to 30 | |
| Back bar | The glass bar's shelves and bottles | 326 (carcass 12, shelves 12, 120 bottles of 2, racks 40, coolers and taps 22) | |
| Coat rail (a rail, 2 posts, 12 hanger and coat blocks) | `Fitout.coatRack` (`Fitout.luau:3074`) | 15 | six in the cloakroom |
| Display wall (body, skirting, cap, ends, 4 framed works, 2 picture lights) | `Fitout.pictureLight`, the house's framed pieces | 34 | 2 lights |
| Plinth with stacked forms | The moon jar on its console | 20 | |
| Bookcase, double-sided 16 long | UMBRA's bookcases | 68 (carcass 8, shelves 10, 50 book blocks) | UMBRA's own count was not read: to be measured before the build |
| Planting bed 28 by 24 (kerb 8, soil 1, 2 maples of about 45, 4 bamboo clumps of 20, 6 azaleas of 3, ferns and shrubs 60, 6 moss mounds, 6 rocks of 2, 3 uplights of 2: 8 + 1 + 90 + 80 + 18 + 60 + 6 + 12 + 6) | README section 10 and the crate's `game/planting` shapes | 281 | 3 lights; the maple's count is an estimate, to be taken from `planting` |
| Tea pavilion | The portal's timber pieces and the hanji lantern | 316 | 16 Seats (floor cushions), 4 lights |
| Garden floor lamp | `Fitout.floorLamp` | 6 | 1 light |
| Sconce | `Fitout.sconce` (`Fitout.luau:1632`) | 2 | 1 light; 16: six on the bar's back wall, four each on the tickets' and the cloakroom's, two on the shaft's cladding |
| Core and shaft cladding | `Core.cladWall`: a stone wainscot to 2, slats at 0.8 to 16, a cap | shaft 86 (62 of run clear of its door); core 240 (three faces of 60) | the core's only if b6's 30.3 core is bare (section 7 item 7); it follows the core's real faces, so it falls if the core is smaller than the 60 by 60 guess |
| Floor tiles 16 by 16 with a 0.1 shadow joint | `Surfaces.tileField` (HWA's size) | 900 | 216,154 / 256 is 844 cells of area; the rest is cut pieces at the chamfers, the stair, the shaft and the core |
| Inlays | The brass threshold strips | 100 | |
| Kerb skirting inside the glass | The skirting | 40 | 1 high, standing off the glass |
| Beams, ribs and glowing coffers under the slab | The soffit and the lift hall's slots | 359 | 20 beams on the pier bays, 51 ribs, 24 coffers of 4 slots (a slot and 2 lips); the slots are the house's `P:Glow` (its low value, so they never read as neon), with no Light instances at 88 |
| Ceiling services (sprinkler, detector, speaker, diffuser) | `Fitout.ceilingService` | 180 | 6 per coffer on the slab (144), 12 on each pavilion ceiling (36) |
| Sign plates | `Circulation.sign` | 1 each | 13 plates, section 7 item 4: built when rows can carry text; not in the estimate's total |

**Finishes** are existing entries only, each a look choice listed here. b6 (2026-11-12): a row's finish resolves as
`P:<entry>` (Kit.Palette), `K:<table>.<entry>` (that Kit table's Finish) or `F:<entry>` (Context.Finish).
- `K:SeoulTowers`: TowerOak (rafts, timber, the tea pavilion), TowerStone and TowerPlinth (tiles, kerbs, counters,
  plinths), TowerConcrete and TowerSoffit (beams, ribs), TowerSteel (frames), TowerBronze and
  TowerAccentMetalSkyGate (brass lines, sabots, pulls), TowerGlow (the screen's backing: the house Glow, the entry
  made for the lit lattice screens), TowerCanopy (lantern paper),
  TowerRock, TowerWater and the planting set.
- `P:` (the house palette, as the LiftLobby already uses): BlackStone (skirting, wainscot, the bar's counter), Walnut
  (panelling, bookcases), Glow, Stainless, and for upholstery OatmealLinen (the house's main seat finish), Oxblood and
  Charcoal (two accents, a zone each), so the seating is not one cream.
- The Luau constructors named above are cited for their make-up only (several are file-local); the Rust pieces are
  written fresh in b6's `pieces` module and in this package.
- **Lights** name existing `Kit.Light` kinds only: Lamp (table and floor lamps, planters), RaftDown (rafts), CaseGlow
  (vitrines), PictureLight, BackBar, Cove, Chandelier (pendants), BackBar (the back bar's four shelf strips), WordmarkWash (the reception's wash), Lantern (the lantern field and the tea pavilion's lanterns), GardenUplight
  (the beds' uplights), Sconce.
  A planter's light is a Lamp on a carrier hidden under its rim, among the culms, not a ceiling spot: nothing hangs
  over the walks' planters. No new Kit
  value is asked for.

## 5. The part estimate

Counts come from the sketch that draws the render (each piece placed, then counted), times the per-unit figures
above. Fixed pieces are summed from their own make-up.

| Zone | Piece | Count | Parts | Lights | Seats |
|---|---|---|---|---|---|
| **arrival** | | | **1953** | **45** | **30** |
| | vestibule: mat well (frame 4, mat, 14 ribs) | 1 | 19 | 0 | 0 |
| | reception: desk 40 long (24), 3 lamps (18), 3 terminals (9), back slat screen 40 long (54), rug (24); 3 lamp and 2 wash lights | 1 | 129 | 5 | 0 |
| | reception raft 56 x 26 with 6 downlights | 1 | 133 | 6 | 0 |
| | totem | 2 | 16 | 0 | 0 |
| | slat screen 16 long | 2 | 48 | 0 | 0 |
| | lounge group L4 | 2 | 496 | 6 | 12 |
| | armchair group L2 | 4 | 688 | 4 | 16 |
| | floor lamp at the walk's edge | 14 | 84 | 14 | 0 |
| | planter with bamboo | 6 | 180 | 6 | 0 |
| | bench | 2 | 18 | 0 | 2 |
| | oak raft 28 by 26 | 2 | 142 | 4 | 0 |
| **crossing** | | | **1080** | **16** | **0** |
| | hanji lantern field: 48 lanterns of 22 (16 frame, 4 paper, glow core, hanger rod), a 6 by 8 grid at 6 over x -61 to -13, z -36 to 12, hung between 36 and 76; 12 lit | 1 | 1056 | 12 | 0 |
| | floor lamp at the walk's edge | 4 | 24 | 4 | 0 |
| **core** | | | **780** | **10** | **4** |
| | tteulsal screen 40 x 40 with hanji glow | 1 | 300 | 2 | 0 |
| | core cladding on the three faces without the mouth, if b6's core is bare: wainscot 12, 225 slats to 16, caps 3 | 1 | 240 | 0 | 0 |
| | planter with bamboo | 4 | 120 | 4 | 0 |
| | console with jar | 2 | 40 | 2 | 0 |
| | vitrine | 2 | 36 | 2 | 0 |
| | totem | 1 | 8 | 0 | 0 |
| | bench | 4 | 36 | 0 | 4 |
| **passage** | | | **262** | **6** | **4** |
| | service shaft cladding clear of its door: wainscot 4, 78 slats to 16, caps 4, 2 sconces (4) | 1 | 90 | 2 | 0 |
| | bench | 4 | 36 | 0 | 4 |
| | planter with bamboo | 4 | 120 | 4 | 0 |
| | totem | 2 | 16 | 0 | 0 |
| **routes** | | | **480** | **10** | **20** |
| | bench | 20 | 180 | 0 | 20 |
| | planter with bamboo | 10 | 300 | 10 | 0 |
| **bar** | | | **6429** | **75** | **107** |
| | bar pavilion 30 x 48: back wall and returns 72 run (245), slat canopy (69), 2 coves (6), staff door (6), 6 sconces (12) | 1 | 338 | 8 | 0 |
| | bar counter 44 long (30), back bar (326) with 4 lit shelf strips (4), 8 pendants (48) | 1 | 408 | 12 | 0 |
| | 11 counter stools of 38 at a pitch of 4 | 1 | 418 | 0 | 11 |
| | standing table | 5 | 15 | 0 | 0 |
| | lounge group L4 | 8 | 1984 | 24 | 48 |
| | cafe set | 8 | 1824 | 8 | 32 |
| | armchair group L2 | 4 | 688 | 4 | 16 |
| | planter with bamboo | 3 | 90 | 3 | 0 |
| | slat screen 16 long | 4 | 96 | 0 | 0 |
| | oak raft 28 by 26 | 8 | 568 | 16 | 0 |
| **garden** | | | **3396** | **39** | **32** |
| | tea pavilion: deck 36 x 24, 6 posts, slat roof, 4 lanterns, 4 floor tables, 16 cushions, tea sets, 2 low screens | 1 | 316 | 4 | 16 |
| | pond: kerb, water, 9 stepping stones, slab bridge, rocks; 60 path slabs | 1 | 99 | 0 | 0 |
| | planting bed | 9 | 2529 | 27 | 0 |
| | armchair group L2 | 2 | 344 | 2 | 8 |
| | bench | 8 | 72 | 0 | 8 |
| | garden floor lamp | 6 | 36 | 6 | 0 |
| **gallery** | | | **752** | **32** | **4** |
| | display wall | 10 | 340 | 20 | 0 |
| | vitrine | 12 | 216 | 12 | 0 |
| | plinth with stacked forms | 8 | 160 | 0 | 0 |
| | bench | 4 | 36 | 0 | 4 |
| **library** | | | **2812** | **29** | **36** |
| | bookcase | 6 | 408 | 0 | 0 |
| | reading table set | 4 | 1440 | 8 | 24 |
| | lounge group L4 | 2 | 496 | 6 | 12 |
| | planter with bamboo | 3 | 90 | 3 | 0 |
| | oak raft 28 by 26 | 2 | 142 | 4 | 0 |
| | oak raft 20 by 14 | 4 | 236 | 8 | 0 |
| **concourse** | | | **5042** | **77** | **84** |
| | ticket and information pavilion: wall 60 run, canopy, counter 36, 4 terminals, 4 lamps, 2 coves, staff door (6), 4 sconces (8) | 1 | 343 | 10 | 0 |
| | queue rails: 24 posts, 22 belts | 1 | 94 | 0 | 0 |
| | cloakroom pavilion 32 x 16: walls 76 run and a 20-wide counter opening (258), ceiling (49), counter (20), 6 coat rails (90), door: casing, leaf, threshold, pull (6), 4 sconces (8) | 1 | 431 | 8 | 0 |
| | kiosk (counter, canopy, shelves, goods) | 2 | 160 | 4 | 0 |
| | lounge group L4 | 8 | 1984 | 24 | 48 |
| | armchair group L2 | 6 | 1032 | 6 | 24 |
| | standing table | 12 | 36 | 0 | 0 |
| | bench | 12 | 108 | 0 | 12 |
| | planter with bamboo | 9 | 270 | 9 | 0 |
| | totem | 2 | 16 | 0 | 0 |
| | oak raft 28 by 26 | 8 | 568 | 16 | 0 |
| **envelope** | | | **1579** | **0** | **0** |
| | ceiling services (sprinkler, detector, speaker, diffuser): 6 per coffer on the slab, 12 per pavilion ceiling | 1 | 180 | 0 | 0 |
| | floor: 16 x 16 stone tiles (216,154 / 256 = 844 cells of area, plus cut pieces at the chamfers, the stair, the shaft and the core) | 1 | 900 | 0 | 0 |
| | floor: brass and dark stone inlay strips at the spine, the cross route and each zone | 1 | 100 | 0 | 0 |
| | perimeter: stone kerb skirting, 40 runs | 1 | 40 | 0 | 0 |
| | ceiling: 20 primary beams, 51 ribs, 24 coffers of 4 glow slots (slot and 2 lips) | 1 | 359 | 0 | 0 |
| **Total** | | | **24565** | **339** | **321** |

- **Estimate: 24,565 parts, 339 lights, 321 Seats.** With 10% for cuts, joints and the pieces whose counts are still
  estimates (the maple, the bookcase, the pendants), **the share asked for is 27,100 parts** (27,022 rounded up): 7.7% of
  the 352,509 between the place (397,491) and the 750,000 cap.
- **Against the restaurant:** every piece is built as finely as its counterpart (the same sub-parts, the tables'
  top pieces included). Per 100 square studs the zones come to: bar lounge 27 (6,429 over 23,920), library 26 (2,812
  over 10,660), arrival hall 18 (1,953 over 10,656; 16 without the lamps, planters, totems and mat along the spine), concourse 17 (5,042 over 29,876), garden 15 (3,396 over 22,484),
  gallery 7 (752 over 10,920, a gallery being mostly floor); the whole hall 11 (24,565 over 216,154). The restaurant
  runs 41 to 77 in its zones and 49 overall. The difference is space, not fineness: the restaurant's figures include
  its walls, ceilings and structure in rooms 16 to 48 high, while this hall is one glass volume 88 high and four
  times the plate. The space is a choice of this plan, not a limit: the spine and the cross route are 24 wide where
  the standard asks 12; the wings stop 24.5 to 27.5 inside the promenade on the street side and the ends (the arrival hall 13.5), and 9.5
  short of it on the drum side; and 34 and 28 lie open between the garden and the concourse and the core's ring and
  north leg. Section 7 item 5 puts the choice to the user with the fuller option's figure.
- **Lights:** 339 Light instances (the restaurant has 459 on a quarter of the area), all on lamps, rafts, planters,
  cases, pavilions, sconces and the lantern field; the coffers glow without Light instances. The walks are lit by
  the 14 spine lamps (a pair every 20), the four lamps at the crossing's corners, the planters' lamps along the cross
  route and promenade, and the spill of the rafts (RaftDown reaches 25) and pavilions beside them. Whether that lifts
  the hall out of the dark the user saw (item 30) is a look for the turn's Play, not something this plan can show.

## 6. Elements, keep-outs and files

- **Elements** (one per zone, so a change rebuilds one zone): `seoul.towers.facade.towers.SkyGate.fitout.Lobby.<zone>.0`
  for `floor`, `perimeter`, `ceiling`, `arrival`, `crossing`, `core`, `passage`, `routes`, `bar`, `garden`, `gallery`, `library`,
  `concourse`; models at `SkyGate.Lobby.Fitout.<zone>`. No fit-out row joins an existing element; the one existing
  element that changes is b6's hall floor, by b6's own hand, under section 7 item 6.
- **Construction architecture:** the walks in section 3, the core, the stair and shaft, the portal's inner threshold
  (b7's T1) and the stadium door are reserved as keep-outs first; every piece is placed against them from one layout
  table, so the clearance holds by construction. Checks are local and of two tiers: blocking (a piece in a walk, two
  pieces overlapping, a piece through the glass or the core, a Seat that cannot be reached at 6) and warning.
  Intended contacts (hangers on the slab, the kerb on the floor, pieces on the floor) are declared. No fix-up loops.
- **Files this package adds** (all under `src/game/fitout/`): `skygate_lobby.rs` (the entry, replacing b6's stub) and
  `skygate_lobby/`: `layout.rs` (zones, walks, the placement table), `envelope.rs` (floor, perimeter, ceiling),
  `pavilions.rs` (walls, canopies, counters, the back bar, doors, cladding), `garden.rs`, `gallery.rs`, `feature.rs`
  (the lantern field, the tteulsal screen), `zones.rs` (one function per zone), `check.rs`; tests in
  `tests/fitout_skygate_lobby.rs`. Docs: this folder and `docs/builders/skygate-lobby.md`. README section 33.4 gains
  the hall's fit-out at the turn.
- **Shared furniture:** the sofa, armchair, tables, lamps, planter, bench, raft, screen, vitrine, console and totem
  are wanted by all six packages. b6 owns `src/game/fitout/pieces` in its skeleton and merges the six piece lists;
  this package's list is section 4's rows down to the totem, and it writes none of those itself.

## 7. Departures from the accepted study and open questions

The study (`facade-3d.html`, items 18, 20, 23) draws the hall as a glass volume behind the plinth and piers with
nothing inside; item 27 left its fit-out to this pass. Every study piece keeps its place and size. Each item below
adds something that can be seen from outside or meets another owner, so each needs the user's word (1 to 5) or an
owner's agreement (6 to 10). One proposed answer each.

1. **A lit, furnished hall seen through the collar glass.** b6's record says the collar glass gets no lit rooms; with
   the fit-out the lamps, rafts, pavilions and the lantern field show through it from the street at night. Proposed:
   yes, the hall reads as a warm, low-lit lobby through the dark glass (the house colour).
2. **Beams, ribs and softly glowing coffers under the 88 slab.** The study draws a flat slab. Proposed: yes, in
   soffit concrete with the house's low Glow, seen only from inside and faintly through the glass. No mullions or
   transoms are added to the hall's glass: the user's answer on windows was "Depth, not a grid" (item 31.3.3), and
   b7's plan builds no hall grid either.
3. **Rooms and tall pieces inside the hall:** the bar, ticket and cloakroom pavilions (16 high, free-standing, none
   against the glass), the lantern field (36 to 76) and the 40-high tteulsal screen on the core. Proposed: yes; they
   are furniture-scale buildings and two focal pieces under the tall volume, as MOONLIGHT's rafts, lanterns and moon
   discs are.
   **Korean pieces and README section 1** ("no neon", "no literal motifs"): the lantern field repeats the house's
   own hanji lantern; the tteulsal screen repeats the study's own lift-stop screens; the lanterns carry plain paper, no lettering; the tea pavilion is a
   second timber pavilion on this tower beside b7's jeongja in the park, built plain (a deck, posts, a slat roof,
   no tiled roof or carving); the garden's pond has stepping stones and a slab bridge, as floor 181's garden does; the garden's lamps are the house floor lamp, not seokdeung; nothing is Neon but the house's low
   Glow (the coffers' slots and the screen's backing, `TowerGlow`). Proposed: accept these five; drop the tea pavilion and the bridge for two more
   planting beds if the user finds them literal.
4. **Signs.** Thirteen lettered plates are planned, one row each, Korean then English, no middle dot, spaced by
   `Kit.Display`'s unit: 하늘문 SKY GATE (the reception's screen), 안내 RECEPTION, 중앙 승강기 CENTRAL LIFTS (the
   directory totem, the name from `Kit.Lifts.TowerBanks`), 한마당 HANMADANG (two totems on the way to the stadium
   door), 바 BAR, 정원 GARDEN, 전시 GALLERY, 서재 LIBRARY, 매표 TICKETS, 보관소 CLOAKROOM, 지하 BELOW (at the
   stair), 출구 EXIT (on a vestibule totem inside the hall, beside the portal). Rows cannot carry text today: it needs a rows change in b5's `seoul-core`
   (`ElementWriter::sign` exists without a caller in this crate) and the Luau reader. Proposed: the director asks b5
   and b6 for sign rows for all six packages; the plates are built in the same turn if the rows land first, otherwise
   in a follow-up; the wording above is the proposal for the user; nothing lettered is faked from parts.
5. **How full the hall is.** The plan furnishes the zones to the house's fineness and keeps the hall airy: 11 parts
   per 100 square studs over the hall against the restaurant's 49, by wide walks (24) and open margins (section 5).
   Stated plainly: as drawn the hall holds under half the restaurant's parts (24,565 against 54,924) on 3.75 times
   its floor. Proposed: accept as drawn (27,100 parts), a megatall's public hall being wider than a restaurant. The fuller
   option, not drawn: walks at the standard 12 and the zones run out to the promenade and in to the ring, which
   makes room for one more row of groups in each wing (about 14 lounge groups with rafts, 4,466, and 10 armchair
   groups, 1,720) and three more planting beds (843): 7,029 more, 31,594 in all, 34,800 with the 10% allowance.
6. **The floor (b6 and the director).** The hall floor's top stays at 0 (b6: a raise puts a lip at three doors on
   primary routes and breaks the deferred Play's "the hall floor at 0 is continuous"). The tiles are 0.2 thick, as
   the house's, and a solid slab stays under them in either route, so no joint is see-through over the Below heads:
   (a) b6 lowers its slab's top inside the glass by 0.2 and the tiles sit on it; (b) the tiles take the place of the
   slab's top 0.2 through b6's substitution route (b6's words in its message of 2026-11-12; the route is b6's to
   write, it is not in its area file yet). Either way b6's hall-floor element changes and b6 makes that change.
   Proposed: (b), which b6 calls the cleaner one, and the same route for all six packages; which finish the hall
   floor takes (stone tiles in TowerStone with a shadow joint, in place of the plain TowerPave slab) is a look for
   the director to put to the user.
7. **The core (b6).** If b6's core walls are bare concrete, this package clads the three faces without the mouth
   (a wainscot and slats to 16, as the house's lift halls; 240 parts, in the estimate); if b6 finishes them, it does
   not. The dress band stands against the outer faces of b6's 30.3 core, off them by b6's coplanar
   set, never joined in; nothing of the fit-out goes inside the LiftLobby model (its mouth is 26 by 9.5 and the
   runtime adds the call panel and plate). The core bank moves a little with 30.3 (b6); the keep-out, band and ring
   move with it. Needs b6's faces and the mouth's side.
8. **The portal and the glass (b7).** The fit-out starts at the glass's inner face: the kerb and the mat
   well stop clear of b7's T1 frame, threshold and reveals, and this package builds nothing in the portal's depth.
   To be agreed with b7 once item 30 fixes the portal.
9. **The envelope's other meetings (b6).** The kerb stands off the glass's inner face; the beams, ribs, coffers and
   the rafts' and lanterns' hanger rods meet the underside of b6's 88 slab; the shaft's cladding meets b6's Heads
   walls and stays clear of the shaft's door; nothing stands in the stair's guard or landing. Each is a declared
   contact, off b6's faces by its coplanar set, and none changes a b6 element's rows (the floor, item 6, is the
   one exception). Needs b6's agreement before an
   implementer starts.
10. **The stadium door (b6, 30.1).** The north leg and the concourse are drawn for a door near (11.8, 179.5); they
   shift with b6's final position, and widen if all three of b5's openings get a door.

## 8. What was not checked

- Nothing was walked in Play; MOONLIGHT was read in Edit mode only.
- The lift core's size, the mouth's side and the stadium door's place are b6's, to come; the render marks them.
- Per-unit counts for the maple, UMBRA's bookcase, the house lantern and the pendants are estimates (section 4).
- The render draws the lantern field as its outline, the stools as their row, and not the core's and shaft's
  cladding (they lie on b6's faces) or the pieces inside a pavilion.

## 9. The judge loop (brief 64 item 33)

- Round 1: 0 blockers, 5 visible, 11 minor. Fixed: the raft's count (71, the reception's 130), the pieces inside 12
  of the junction-bay glass, every pair of pieces under 6 apart (the sketch now checks it), the focal pieces (the
  lantern field, the 40-high screen), the sign schedule, the tables' top pieces and richer beds and plinths, the
  portal reveals (left to b7), the mouth's gap in the dress band, the tea deck's height, the floor at 0, the finish
  keys and upholstery, the pavilions' doors, the tile and transom counts, the bench's depth, the shaft's box, the
  bar's canopy over its counter, the bay glass at 179.5. Recorded as not applicable: the bar lounge rectangle's
  corner at 11.8 from the chamfer (a planning line; no piece is within 12 of any glass).
- Round 2: 0 blockers, 6 visible, 14 minor. Fixed: the mullion fins and transoms are dropped ("Depth, not a grid");
  the coffers take the house's low Glow, the stone lanterns become the house floor lamp, and the Korean pieces are
  listed for the user (section 7 item 3); the stools are the house's counter stool (33); the core's faces are clad
  if b6 leaves them bare; b6's agreement is asked for every meeting with its envelope (item 9); the lantern is 22
  with its layout; the forecourt's consoles, vitrines, totem and screen are drawn and checked; the slat screen, door
  and reading raft counts; the bench depths in the render; the lantern field has its own row; how the walks are lit;
  the zones' walks and the nearest-piece figure reworded; the reception's queue posts and the stair's planter rails
  are dropped. Recorded as not applicable: the stair's and the shaft's landing rectangles overlapping each other and
  each other's openings (both are clear walks round two adjacent pieces of b6's; their union is what is kept clear);
  rafts closer than 6 to each other (overhead at 24, not floor obstacles; now stated in section 4).
- Round 3: 0 blockers, 2 visible, 11 minor. Fixed: the reason for the hall's openness is stated as this plan's
  choice with its real levers and a costed fuller option (sections 5 and 7 item 5); the planters' light is a Lamp at
  the rim and the wash, lantern and pendant kinds are named correctly; the screen's backing is `TowerGlow`, not Neon
  hanji; ceiling services are added; the stools are 38 at the house's pitch (11 of them); the reception screen is
  54; the bed's make-up sums to 281; the arrival figure says what it includes; the two planters near the bay's jamb
  piers are removed and the piers kept clear; the stair's rail gap; all four zone corners named; the door is 6.
- Round 4: 0 blockers, 3 visible, 10 minor. Fixed: the mouth's gap is drawn (the street face, provisional) and the
  band's pieces moved off it; the floor's two routes are stated as b6's change to its own element, the only
  existing element that changes; the lantern field is said to glow, not to light the floor, and four lamps stand at
  the crossing's corners; sconces and the house coat rack are added; GardenUplight and Sconce are named; the screen
  and the core's cladding follow the core's real faces; the reading and reception rafts' slat counts; the fuller
  option's sum; the `crossing` element; the jamb piers' depth and the bay's ends from the crate; the EXIT plate's
  place; the round-1 note's figure.
- Round 5 (the last): 0 blockers, 2 visible, 6 minor. Fixed, not judged again: the floor's routes both keep a solid
  slab under 0.2 tiles; item 5 states the hall's parts against the restaurant's outright; the pond and the plain
  lanterns join the Korean pieces; the cloakroom has its counter opening (walls 76 of run); the back bar's lights are
  counted; the bar pavilion's depth is laid out (30 deep); the margins' wording; the north leg drawn to 179.5.
  What remains is the user's: item 5's choice (as drawn, or the fuller option).
