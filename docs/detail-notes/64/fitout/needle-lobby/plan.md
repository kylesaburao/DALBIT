# needle-lobby: NEEDLE's ground hall fit-out (brief 64 item 32, step 1 plan)

Builder: needle-lobby. Brief: `docs/detail-notes/64/fitout-brief.md`. Render: `lobby-plan.png` (source `lobby-plan.svg`)
in this folder. No code exists yet; nothing is built until the director releases it.

## 1. The floors

NEEDLE has one lift stop at street level: `Lobby` (z 0), bank `Core`, 2 cars (`studio/context/SeoulPlanTowers.luau`
`Lifts.Needle.Lobby`). Its other stop, `SkyFloor` (z 3,010), is needle-sky's. Below's service lift also lands in the
hall (`ServiceLiftA_LOBBY`, z 0, at the `Lobby.Heads` path, `studio/context/SeoulPlanBelow.luau`); its landing strip is
inside my floor and is kept clear (the heads walk, section 2).

Every number is in the plan frame (plan x east, plan y north, z above the street; world = (x, z - 2000, -y)). Sources:
the crate `tools/rs/seoul-facades` and the committed pages at main ec34c6f22, and a read-only look at MOONLIGHT.

| Thing | Plan x | Plan y | z | Owner |
|---|---|---|---|---|
| Hall: block 0, a 550 octagon with 82.5 chamfers, centre (2252.067, -200) | 1977.067 to 2527.067 | -475 to 75 | floor 0, slab foot 88 | b6 |
| Hall glass, one pane per face | on the outline | | 0 to 110 | b6, b7 |
| Street portal, 14 wide, 12 high, east face; the band and the hall glass are both cut there (`ground/band.rs` `GLASS_OPENING`) | 2527.067 | -130 to -116 | 0 to 12 | b6; frame, threshold and lit head b7 (T1) |
| LiftLobby box (mouth open to the east, 26 wide) | 2240.317 to 2263.817 | -215 to -185 | to 14.5 | b6 |
| Lift mouth | 2263.817 | -213 to -187 | 0 to 14 | b6 |
| Junction bay glass (drum side) | 1995.067 | -315.5 to -84.5 | 0 to 110 | b6 |
| Below stair opening; arrival edge on its east side | 1995.507 to 2024.507 | -186 to -168 | 0 | b6 |
| Service lift shaft and landing strip | 1993.507 to 2025.507 | -153.5 to -138.5 | 0 | b6, Below |

**As built today** (MOONLIGHT, read-only): the `Lobby` element holds 73 parts (23 floor slabs, the 39-part LiftLobby,
11 Heads parts), 2 Lights and no Seat. There is no reception, seating, sign or planting, and no ceiling finish: the
hall is one 88-high room with the lift box standing free in the middle.

**What b6's item 30 changes here** (b6's message to the six builders, 2026-11-12; nothing committed yet):
- 30.3: a core of house core walls goes behind and round the LiftLobby from the floor to the 88 slab. NEEDLE's lobby
  keeps its frame (270) and its mouth. The core's outer size is to come from b6.
- 30.1 (waiting on the user): a stone infill, a passage floor from the drum seam and a framed glass door at least
  12 wide in the junction bay glass, in the joint around plan (1938..1979, -286..-114). The door's plan y is to be
  checked; the render assumes y -200, on the tower's axis.
- 30.2 (ground gaps) is outside the hall and is b5's Site.

## 2. Programme

A megatall's ground hall in 2100 Seoul: a quiet, dark, warm room in the house's language (README sections 1, 7, 8, 9),
read as low oak pavilions (roofs at 24) standing free in a tall stone hall, the way the restaurant's main floor is
rafts at +24 under a 48 soffit (README section 3).

Local frame used in the render: u = plan x - 2252.067, v = plan y + 200. The tables give plan coordinates.

**Clear walks** (README section 4: primary routes at least 12). They are reserved first as keep-outs; no zone, post
or piece stands in one.

| Walk | Plan x | Plan y | Width |
|---|---|---|---|
| Avenue | 2276.1 to 2527.1 | -135.0 to -111.0 | 24 |
| Spine | 2276.1 to 2300.1 | -440.0 to 40.0 | 24 |
| Core ring N | 2212.1 to 2300.1 | -181.0 to -160.0 | 21 |
| Core ring S | 2212.1 to 2300.1 | -240.0 to -219.0 | 21 |
| Core ring W | 2212.1 to 2236.1 | -240.0 to -160.0 | 24 |
| Stadium walk | 1995.1 to 2212.1 | -208.0 to -192.0 | 16 |
| East axis | 2300.1 to 2527.1 | -208.0 to -192.0 | 16 |
| Heads walk | 2025.5 to 2062.1 | -192.0 to -138.0 | 37 |

- The core ring's three rows assume b6's core is no larger than plan x 2236.1 to 2263.8, y -219 to -181 (the
  LiftLobby box plus 4); the ring's outer edge is fixed and its width is what the core leaves (21 or more at that
  size). If 30.3's core is larger, the ring's outer edge moves out by the difference; no zone is within 24 of it.
- Lift forecourt: the ring's east side, plan x 2263.8 to 2300.1. Its pieces (consoles, bamboo, benches) stand within
  6 of the core's east face, north and south of the 26-wide mouth, never in front of it; the walk in front of them
  is 30 wide.
- Heads walk: 36 of clear floor east of the Below stair's arrival edge (plan x 2024.5, y -176 to -168) and of the
  service lift's landing strip, joined to the stadium walk. Nothing of mine stands on the landings.

**Zones** (keys as in the render; every seating group stands free of the walls; aisles between zones are 6 or more,
checked for every pair; every zone is 12 or more from the core, the Below heads and the glass):

- Z1a Threshold N: 1 planter with tree, 1 stone lantern
- Z1b Threshold S: 1 planter with tree, 1 stone lantern
- Z2 Reception: 2 pavilion, 3 desk module with props, 3 slat screen, 1 backlit hanji field, 1 name plate, 2 console with moon jar, 2 bench, 2 vase plinth
- L1 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L2 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L3 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L4 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L5 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L6 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L7 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L8 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L9 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L10 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- L11 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- Z4 Lobby bar: 2 pavilion, 1 bar or info counter, 14 bar stool, 1 bottle wall, 4 standing table, 4 nook bench, 6 pendant, 2 foot or lean rail
- T1 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- T2 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- T3 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- Z5 Library: 2 pavilion, 6 sideboard or shelf unit, 6 wing chair, 3 inlaid low table, 4 floor lamp, 2 rug, 2 table props set
- Z6 Winter bed: 120 coursed stone kerb block, 3 maple, 40 moss mound or rock, 2 stone lantern, 3 garden step light
- Z7 Garden court: 1400 coursed stone kerb block, 800 garden paving tile, 120 stepping stone, 9 maple, 6 bamboo planter, 210 moss mound or rock, 1 pool (basin and water), 6 stone lantern, 8 bench, 4 garden step light
- Z8 Work lounge: 2 pavilion, 8 club seat, 4 round side table, 2 rug, 2 floor lamp, 2 slat screen, 2 table props set
- Z9 Stadium info: 1 pavilion, 1 bar or info counter, 4 foot or lean rail, 6 standing table, 4 bench, 1 name plate
- Z10 Coat and luggage: 1 pavilion, 1 desk module with props, 4 coat rack, 2 sideboard or shelf unit, 2 bench
- Z11 Gallery: 2 pavilion, 6 vitrine, 10 ink scroll with picture light, 3 folding screen, 8 vase plinth, 8 bench, 2 rug
- Z12 Gallery annex: 1 pavilion, 2 folding screen, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 2 vitrine, 1 table props set
- Z13 Stadium benches: 6 bench, 2 stone lantern

Hall-wide:
- Ceiling: a hung ceiling in the 3 under b6's slab (85 to 88; the slab is not cut): downstand ribs on the pier lines
  (6 each way, 77 apart, the outer bays 82.5), 45 square coffers and the 4 corner bays halved by the chamfers, each
  with 4 reveals, a slat field and 4 recessed downlight rings round one hidden fill light.
- Floor: joint lines at 16 pitch over b6's slab and brass inlay fields where the walks cross.
- Core cladding on b6's core: stone wainscot, walnut slats to 24, stone panels with reveals from 24 to 85.
- Hero moon on the core's east face over the lift mouth, seen from the portal down the avenue.
- Lift forecourt: 2 consoles with moon jars, 2 bamboo planters, 2 benches.
- Avenue: 12 low stone kerb blocks with a hidden wash strip (no visible lamp).
- Portal vestibule, inside the portal: an oak canopy at 12 over the first 18 of the avenue and two slat screens
  flanking it as a wind break. The portal stays an open cut with no door leaves (as b6 built it; README section 2's
  14-wide sliding openings are the nearest house door, and b6 owns the cut). b7's T1 builds the frame, threshold
  and lit head (section 7 item 5).
- Perimeter: 19 modules (2 benches, a stone lantern, a vase plinth), 16 in from the glass at the pier-bay centres;
  none in the portal's bay, the east axis' bay or the junction bay.

**Stretches that stay open floor** (joint lines, the coffered ceiling and the perimeter only): the north-west corner
beyond the gallery, the strip between the stadium walk and the garden court west of L10, the south-east corner
beyond the winter bed, and the 16 to 40 wide margins between zones and the glass. Section 6 item 1 prices filling
them.

## 3. What gets built, by kind

Parts per piece are the restaurant's, counted from an offline build of `studio/build/Build` at main (a helper's
harness over the gates' mock build; 54,914 parts in all). Composed pieces (the pavilion, the coffer, the garden's
stone) are estimates built from the named restaurant pieces. This table and section 4's are two views of one list.

| Kind | Restaurant counterpart | Parts each | Count | Parts | Lights |
|---|---|---|---|---|---|
| pavilion | `Raft.luau raft` (70 to 190) on posts; `Fitout.luau downlight` (5) x4 | 90 | 27 | 2430 | 108 |
| sofa | `Fitout.luau loungeChair` 2-seat sofa | 35 | 6 | 210 | 0 |
| armchair | `Fitout.luau loungeChair` armchair | 22 | 12 | 264 | 0 |
| club seat | `Fitout.luau loungeChair` club seat | 26 | 32 | 832 | 0 |
| wing chair | `Fitout.luau loungeChair` wing chair | 31 | 6 | 186 | 0 |
| rug | `Fitout.luau rug` | 24 | 18 | 432 | 0 |
| inlaid low table | `Fitout.luau loungeTable` | 36 | 12 | 432 | 0 |
| round side table | `Fitout.luau roundTable` | 12 | 22 | 264 | 0 |
| floor lamp | `Fitout.luau floorLamp` | 6 | 18 | 108 | 18 |
| table props set | `Hall.luau deskProps`, `Props.luau` (books, vase, tea lights, menus) | 30 | 16 | 480 | 0 |
| slat screen | `Fitout.luau slatScreen` | 17 | 18 | 306 | 0 |
| kumiko screen | `Fitout.luau screen` | 75 | 6 | 450 | 0 |
| folding screen | `Fitout.luau byeongpung` | 30 | 5 | 150 | 0 |
| vase plinth | `Hall.luau vasePlinths` (plinth 3, vase 6) | 9 | 43 | 387 | 0 |
| desk module with props | `Hall.luau Hall.desk` (5) and `deskProps` (20) | 25 | 4 | 100 | 4 |
| name plate | `Fitout.luau wordmark` | 2 | 2 | 4 | 2 |
| backlit hanji field | `Hall.luau moonField` | 22 | 1 | 22 | 1 |
| bar or info counter | `Hall.luau` coffee bar (45), `Hall.desk` | 60 | 2 | 120 | 4 |
| bar stool | `Furniture.luau barStool` | 38 | 14 | 532 | 0 |
| bottle wall | `Hall.luau wineWall` (53 and 252 bottles) | 305 | 1 | 305 | 3 |
| standing table | `Fitout.luau standingTable` | 3 | 10 | 30 | 0 |
| nook bench | `Fitout.luau banquette` nook bench | 37 | 4 | 148 | 0 |
| pendant | `Circulation.luau stair` pendant | 11 | 6 | 66 | 6 |
| foot or lean rail | `Fitout.luau footRail`, `ledge` | 9 | 6 | 54 | 0 |
| floor seat | `Fitout.luau bench` scaled to one seat | 8 | 12 | 96 | 0 |
| brass table lamp | `Fitout.luau detailedLamp` | 6 | 3 | 18 | 3 |
| bench | `Circulation.luau hallBench` | 9 | 70 | 630 | 0 |
| vitrine | `Circulation.luau hallVitrine` | 18 | 8 | 144 | 8 |
| ink scroll with picture light | the ink scroll (52 to 65, `Ink.luau`) | 60 | 10 | 600 | 10 |
| sideboard or shelf unit | `Fitout.luau sideboard` | 27 | 8 | 216 | 0 |
| coat rack | `Fitout.luau coatRack` | 9 | 4 | 36 | 0 |
| console with moon jar | `Circulation.luau hallConsole`, `moonJar` | 20 | 4 | 80 | 4 |
| bamboo planter | `Circulation.luau bamboo` | 32 | 8 | 256 | 8 |
| planter with tree | `Fitout.luau planter`, `tree` | 25 | 2 | 50 | 0 |
| stone lantern | `Hall.luau seokdeung` | 11 | 31 | 341 | 0 |
| floor inlay field | `Architecture.luau inlays` | 37 | 9 | 333 | 0 |
| oak canopy | `Raft.luau raft` (small) | 40 | 1 | 40 | 2 |
| kerb wash block | `Hall.luau` kerb strips, `Fitout.luau cove` (3) | 3 | 12 | 36 | 12 |
| coursed stone kerb block | floor 181's garden stone (729 coursed blocks) | 1 | 1520 | 1520 | 0 |
| garden paving tile | floor 181's garden paving (about 815 tiles) | 1 | 800 | 800 | 0 |
| stepping stone | the Sky Garden's stepping stones | 1 | 120 | 120 | 0 |
| maple | `Fitout.luau tree` | 16 | 12 | 192 | 0 |
| moss mound or rock | `Hall.luau planters` ferns, garden rocks | 1 | 250 | 250 | 0 |
| pool (basin and water) | `Main.Water`, the hall's water channel | 14 | 1 | 14 | 2 |
| garden step light | `Fitout.luau sconce` (2) | 2 | 7 | 14 | 7 |
| hero moon | `Moon.luau Moon.build`, 96-cell plan | 1060 | 1 | 1060 | 1 |
| ceiling rib | `Fitout.luau soffit` reveals | 1 | 12 | 12 | 0 |
| coffer (4 reveals, 38 slats, 4 downlight rings of 5, 1 fill) | `Core.luau slatCeiling`, `Fitout.luau soffit`, `downlight` | 62 | 45 | 2790 | 45 |
| corner half coffer | the same, clipped on the chamfer | 45 | 4 | 180 | 4 |
| floor joint line | `Surfaces.luau tileField` joints | 1 | 78 | 78 | 0 |
| core wainscot run | `Core.luau cladWall` Wainscot | 1 | 12 | 12 | 0 |
| core slat (to 24) | `Core.luau cladWall` Slat | 1 | 170 | 170 | 0 |
| core slat backing | `Core.luau cladWall` SlatBacking | 1 | 3 | 3 | 0 |
| core stone panel (24 to 85) | `Architecture.luau panelled` | 1 | 110 | 110 | 0 |
| sign plate | `Circulation.luau sign`, `directory` | 1 | 14 | 14 | 0 |
| **Total** | | | | **18527** | **252** |

Restaurant kinds and where they are here: walls with skirting and trims (the core cladding; the glass walls' foot
trim is b7's hall trim, not mine); ceilings (ribs and coffers; pavilion roofs); floor finishes and joints (lines,
inlays, rugs, garden paving); doors and frames (none are mine: the portal's frame is b7's T1, the stadium door b6's,
lift doors b6's); counters (reception, bar, info, coat desk); seating; tables; planters; lights and fittings;
signage (plates, text pending); rails (foot and lean rails; the stair guard is b6's); screens (slat, kumiko, folding).

Not built by me: call panels, directory plates on the lift wall, car doors and staff teleports (studio/lifts builds
them at run time); the LiftLobby, the core, the passage and its door, the floor slab, the portal cut (b6); glazing,
trim, the portal's frame and pier chamfers (b7).

## 4. Part estimate

| Zone | Plan x | Plan y | Area | Parts | Lights | Seats | Parts per 100 sq |
|---|---|---|---|---|---|---|---|
| Z1a Threshold N | 2495.1 to 2519.1 | -111.0 to -103.0 | 192 | 36 | 0 | 0 | 19 |
| Z1b Threshold S | 2495.1 to 2519.1 | -143.0 to -135.0 | 192 | 36 | 0 | 0 | 19 |
| Z2 Reception | 2372.1 to 2420.1 | -184.0 to -148.0 | 1728 | 406 | 15 | 2 | 23 |
| L1 Lounge A | 2316.1 to 2348.1 | -180.0 to -148.0 | 1024 | 303 | 5 | 4 | 30 |
| L2 Lounge B | 2444.1 to 2476.1 | -180.0 to -148.0 | 1024 | 304 | 5 | 4 | 30 |
| L3 Lounge A | 2316.1 to 2348.1 | -256.0 to -224.0 | 1024 | 303 | 5 | 4 | 30 |
| L4 Lounge B | 2380.1 to 2412.1 | -256.0 to -224.0 | 1024 | 304 | 5 | 4 | 30 |
| L5 Lounge A | 2444.1 to 2476.1 | -256.0 to -224.0 | 1024 | 303 | 5 | 4 | 30 |
| L6 Lounge B | 2316.1 to 2348.1 | -320.0 to -288.0 | 1024 | 304 | 5 | 4 | 30 |
| L7 Lounge A | 2380.1 to 2412.1 | -320.0 to -288.0 | 1024 | 303 | 5 | 4 | 30 |
| L8 Lounge B | 2444.1 to 2476.1 | -320.0 to -288.0 | 1024 | 304 | 5 | 4 | 30 |
| L9 Lounge A | 2448.1 to 2480.1 | -84.0 to -52.0 | 1024 | 303 | 5 | 4 | 30 |
| L10 Lounge B | 2100.1 to 2132.1 | -264.0 to -232.0 | 1024 | 304 | 5 | 4 | 30 |
| L11 Lounge A | 2148.1 to 2180.1 | -264.0 to -232.0 | 1024 | 303 | 5 | 4 | 30 |
| Z4 Lobby bar | 2348.1 to 2428.1 | -88.0 to -32.0 | 4480 | 1321 | 19 | 26 | 29 |
| T1 Tea room | 2316.1 to 2348.1 | -12.0 to 20.0 | 1024 | 323 | 5 | 4 | 32 |
| T2 Tea room | 2364.1 to 2396.1 | -12.0 to 20.0 | 1024 | 323 | 5 | 4 | 32 |
| T3 Tea room | 2412.1 to 2444.1 | -12.0 to 20.0 | 1024 | 323 | 5 | 4 | 32 |
| Z5 Library | 2316.1 to 2412.1 | -400.0 to -352.0 | 4608 | 768 | 12 | 6 | 17 |
| Z6 Winter bed | 2436.1 to 2484.1 | -384.0 to -352.0 | 1536 | 236 | 3 | 0 | 15 |
| Z7 Garden court | 2052.1 to 2180.1 | -416.0 to -288.0 | 16384 | 3026 | 12 | 8 | 18 |
| Z8 Work lounge | 2196.1 to 2260.1 | -400.0 to -336.0 | 4096 | 590 | 10 | 8 | 14 |
| Z9 Stadium info | 2036.1 to 2076.1 | -248.0 to -224.0 | 960 | 242 | 7 | 4 | 25 |
| Z10 Coat and luggage | 2076.1 to 2124.1 | -176.0 to -144.0 | 1536 | 223 | 5 | 2 | 15 |
| Z11 Gallery | 2052.1 to 2180.1 | -96.0 to 0.0 | 12288 | 1170 | 24 | 8 | 10 |
| Z12 Gallery annex | 2196.1 to 2260.1 | -80.0 to 0.0 | 5120 | 374 | 7 | 4 | 7 |
| Z13 Stadium benches | 2140.1 to 2196.1 | -184.0 to -160.0 | 1344 | 76 | 0 | 6 | 6 |
| Ceiling at 85 to 88 (hung under b6's slab) | hall-wide | | | 2982 | 49 | 0 | |
| Floor lines and inlays | hall-wide | | | 337 | 0 | 0 | |
| Core cladding | hall-wide | | | 295 | 0 | 0 | |
| Hero moon | hall-wide | | | 1060 | 1 | 0 | |
| Lift forecourt | hall-wide | | | 159 | 4 | 2 | |
| Avenue kerb wash, 12 blocks | hall-wide | | | 36 | 12 | 0 | |
| Portal vestibule (inside the portal) | hall-wide | | | 111 | 2 | 0 | |
| Perimeter modules x19 (2 benches, stone lantern, vase plinth) | hall-wide | | | 722 | 0 | 38 | |
| Sign plates | hall-wide | | | 14 | 0 | 0 | |
| **Total** | | | zones 68800 | **18527** | **252** | **170** | |

**How it was got.** Each zone is a list of pieces (section 2) at the parts per piece in section 3.
The restaurant's measured densities, for comparison: the main lift lobby 52 parts per 100 square studs without its
moon (331 parts on 640), the waiting lounge 81 (147 on 180.5), the main floor west of the portal 45 (15,720 on
34,560), the east wing's dining 69. The zones here run lower per rectangle because each rectangle is a whole
pavilion with its own aisles, not the furniture's footprint.

**The share.** The place is at 397,491 of 750,000; b7's pass is about 17,900, which leaves about 334,600 for the six
fit-out builders. As drawn this plan is **18,527 parts** (5.5% of that), 252 Lights and 170 Seats.

## 5. Lights

252 Light instances, none casting shadows (README section 9: accent lights cast none): 49 coffer fills, 4 hidden
downlights per pavilion (25 pavilions, 100), 12 kerb washes, and the fixtures' own (lamps, picture lights, cases,
counters, pendants, the moon). Everything else that glows is Neon at low value in a recess, as in the restaurant.
Visible fixtures are only kinds README section 9 already allows in the house: pendants (over the bar), small brass
table lamps, floor lamps and picture lights. There are no free-standing lanterns with light; the stone lanterns
are unlit. For scale: the restaurant holds 459 Lights, 111 of them on its main floor. No rule gives a cap on
Lights; the count goes to the user with the budget.

## 6. Departures from the accepted study, and questions for the user

The study (`docs/detail-notes/64/facade-3d.html`, `collar()`) draws the hall's glass, plinth, slab, piers and eave and
nothing inside the hall, so every piece here is an addition beside the study's pieces; none is moved or resized.
What needs the user's word:

1. **How full the hall is** (rules.md "Detail over low poly": the detailed option first, its part cost the user's
   trade-off). The hall is about 288,900 square studs, five times the restaurant's main floor.
   - Full: the restaurant's whole-floor density (45 per 100) everywhere: about 130,000 parts, 39% of the six
     builders' headroom; three ground halls at that rate pass the cap alone.
   - Filled: this plan plus the same pavilion groups repeated over the open stretches named in section 2 (about
     60,000 square studs more of zones at 27 per 100): about 35,000 parts.
   - As drawn: 18,527 parts; the zones cover 68,800 square studs and the stretches named in section 2 stay open.
   Proposed answer: Filled, about 35,000, if the combined budget allows; otherwise as drawn.
2. **Light behind the collar glass.** The study's collar glass is dark and b6's record says the collar glass gets
   no lit rooms. A furnished hall with warm Lights will glow dimly through the dark glass at night. Proposed
   answer: accept it; the glass stays as drawn and no lit-room panel is added.
3. **The hero moon's size.** The restaurant's lift-hall moon is small (`Kit.luau` Cells 64, Scale 0.45, 437 parts)
   and its hall moon sits in a 16-square bay. Here the wall is 73 high and seen from 260 away, so the plan uses the
   96-cell plan (1,060 parts) at about 12 radius, centred about z 48. Proposed answer: yes, at that size.
4. **Greenery** (README section 10: "Indoors, one quiet gesture per space at most"). The hall has one garden court
   and one winter bed, two maples at the threshold and bamboo at the lift forecourt (as each house lift lobby
   has); no plants in the lounges, the bar, the gallery or the perimeter. That is more than one gesture for one
   room, though the room is five restaurant floors in area. Proposed answer: accept these four.
5. **A lobby bar** in the hall (an 18+ game). Proposed answer: yes.
6. **Visible lamps** (README section 9 allows floor lamps and picture lights only in HWA lower). The lounges and
   library use floor lamps and the gallery picture lights. Proposed answer: allow both kinds in this hall.

## 7. Boundaries and open items

1. **b6, registration:** b6 lands one `Fitout` element kind and a stub per package; mine is
   `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` with its folder and tests. Element ids
   `seoul.towers.facade.towers.Needle.fitout.Lobby.<zone>.0`, Models at `Needle.Lobby.Fitout.<zone>`. No new row
   joins an existing element.
2. **b6, the core and the door:** the cladding and the moon stand on the core's outer faces and need its size from
   30.3. The stadium door's plan y and the passage's width come from 30.1; the stadium walk, Z9 and the lounges
   L10 and L11 move with it.
3. **b6, the slab:** the floor slab and the 88 slab stay b6's and are not cut. The joint lines and inlays are my
   rows over the floor; the ceiling hangs under the slab's foot. Different-finish faces are never coplanar (item
   28's rule).
4. **Below's heads:** the stair, its guard, the service lift and its landing strip are kept as built and clear.
5. **b7:** b7 keeps the glass and the hall's trim at the glass foot (I build none there), the street-level pier
   chamfers, and T1 (`docs/detail-notes/64/b7-detail-plan.md`: the portal's frame, threshold and lit head, "built
   only once b6 and the tower's lobby builder agree the seam"). The seam I propose: T1 owns everything within 1 of
   the cut's faces; my canopy and screens start 2 inside the glass line. To be agreed in writing with b7 and b6
   before any implementer starts.
6. **Signs:** rows can't carry a SurfaceGui or text today (b6). The 14 plates are counted, but their text needs a
   rows change in b5's `seoul-core` and the Luau reader, once for all six builders. Open item for the director;
   the plates are not built blank.
7. **Finishes:** only existing entries: `Kit.SeoulTowers` finishes and the house palette keys the lift lobby already
   uses (BlackStone, Walnut, Concrete, Stainless, Glow, Hood). Oak, hanji, upholstery, leaf and brass need the house's
   entries to be readable from tower rows; any entry not yet readable is listed to b6 and the director, and no value
   changes.
8. **To be checked before building:** which street the east face fronts (for the wayfinding plates).
9. **needle-sky:** no shared floor; the pieces both packages use (pavilion, seats, tables, screens) are one shared
   module agreed between us and with b6, so the same chair is one function.
10. **The bar:** a 6-wide staff aisle between the counter and the bottle wall, inside Z4's rectangle.

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` and `needle_lobby/`: `layout.rs` (the zones, walks and
  keep-outs as data), `shell.rs` (ceiling, floor lines, core cladding), `pavilion.rs`, `seating.rs`,
  `counters.rs` (reception, bar, info), `garden.rs`, `gallery.rs`, `moon.rs`, `lights.rs`, and tests beside each.
- Keep-outs reserved first (rules.md "Construction architecture"): the walks, the lift mouth, the Below heads'
  landings, the stadium door and the portal; every zone is placed against them, and one element per zone carries its
  fingerprint.
- `docs/builders/needle-lobby.md` (the area file) and this folder.

## 9. Judge rounds

- Round 1: 13 issues (1 blocker, 6 visible, 6 minor), all fixed in this version: Z10 moved off the Below heads and
  a heads walk added; the density options priced; greenery, the moon's size and visible lamps listed in section 6;
  b7's T1 and the vestibule added; both part tables generated from one list; the ceiling hung under the slab with
  the corner bays; perimeter modules recounted (19) and set 16 in; the sill dropped (b7's); walks tabled; the bar's
  staff aisle stated; render labels fixed. Recorded as not applicable: "signs are 1 part each with no text" (it is
  the open item in section 7 item 6, not something this plan can settle).
