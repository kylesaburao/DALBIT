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
- 30.1, accepted by the user (brief 64 item 34): a stone seat, a passage and three framed glass doors per tower
  in the junction bay glass, at the Stadium's `entrances` centres, the outer two framed by the housed columns'
  casings (each about 7.5 to 13 clear). b6 (2026-11-12): NEEDLE's centres project from the Stadium records to plan
  y -264.36, -200 and -135.64 at x 1995.07. The north door there overlaps today's Below service shaft (plan y -153.5 to
  -138.5); the user chose "Move the shaft instead" (brief 64 item 34.5), so the door stays at its record centre
  and b5 moves Below's shaft. The render shows the door at its centre and the shaft and landing where they are
  today; the heads walk and the north door walk are re-fitted to the shaft's new place when b5 reports it.
- 30.2 (ground gaps) is outside the hall and is b5's Site.

## 2. Programme

A megatall's ground hall in 2100 Seoul: a quiet, dark, warm room in the house's language (README sections 1, 7, 8, 9),
read as low oak pavilions (roofs at 24) standing free in a tall stone hall, the way the restaurant's main floor is
rafts at +24 under a 48 soffit (README section 3). Named zones stand along the walks and 44 pavilion bays, 32
square, stand over the rest, 8 or more apart.

Local frame used in the render: u = plan x - 2252.067, v = plan y + 200. The tables give plan coordinates.

**Clear walks** (README section 4: primary routes at least 12). They are reserved first as keep-outs; no zone, post
or piece stands in one, and every zone is 8 or more from every walk. The one exception is the portal vestibule's
canopy and two screens, which stand inside the avenue's first 18 and leave 19 clear between the screens.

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
| West concourse | 1995.1 to 2019.1 | -280.0 to -192.0 | 24 |
| North door walk | 1995.1 to 2062.1 | -144.0 to -124.0 | 20 |
- **b6's registered walks.** `src/game/ground/hall.rs` registers `WALK_CORE` today as one straight 12-wide line
  from the street entrance to the mouth stand, diagonal across the hall. b6 agreed (2026-11-12) to register each
  hall's route as waypoints, with the `Fitout` skeleton, and a second route from the stadium door the same way.
  NEEDLE's waypoints (plan x, y), every leg inside a walk above and 12 or more clear:
  - street to lift: (2558, -123), (2288.1, -123), (2288.1, -200), the mouth stand (about 2270, -200);
  - stadium's centre door to lift: (1995.1, -200), (2224.1, -200), (2224.1, -170.5), (2282.1, -170.5), (2282.1,
    -200), the mouth stand;
  - south door: (1995.1, -264.4), (2007.1, -264.4), (2007.1, -200), then the centre door's route;
  - north door: (1995.1, -135.6), (2044.1, -135.6), (2044.1, -200), then the centre door's route.
  The centre door carries the 12-wide primary route. The outer doors are 7.5 to 13 clear (item 34.4), so the legs
  through them are registered at the aisle width, 6; the walks beyond them are 20 and 24 wide. The doors' points
  move with their confirmed centres (30.1).
- The core ring's three rows assume b6's core is no larger than plan x 2236.1 to 2263.8, y -219 to -181 (the
  LiftLobby box plus 4); the ring's outer edge is fixed and its width is what the core leaves (21 or more at that
  size). If 30.3's core is larger, the ring's outer edge moves out by the difference; no zone is within 8 of it.
- Lift forecourt: the ring's east side, plan x 2263.8 to 2300.1. Its pieces (a console with a moon jar and a
  bamboo planter each side) stand in the two 6 by 6 pockets against the core's east face beside the mouth (plan x
  2263.8 to 2269.8, y -187 to -181 and -219 to -213), never in front of the 26-wide mouth and outside ring N and
  ring S; the walk in front of them is 30 wide.
- Stadium doors: the centre door opens onto the stadium walk; the south door onto the west concourse, which runs
  along the bay glass to the stadium walk; the north door onto the north door walk, which runs east past the
  service lift's landing to the heads walk. The stadium walk runs beside the Below stair's guard wall (4 from it);
  a wall beside a walk is no obstruction, and the walk's own 16 is clear floor.
- Heads walk: 36 of clear floor east of the Below stair's arrival edge (plan x 2024.5, y -176 to -168) and of the
  service lift's landing strip, joined to the stadium walk. Nothing of mine stands on the landings.

**Zones** (keys as in the render; every seating group stands free of the walls; aisles between zones are 8 or more,
checked for every pair; every zone is 12 or more from the core and the Below heads and 24 or more from the glass,
the junction bay's set-back glass at plan x 1995.067 included):

- Z2 Reception: 2 pavilion, 3 desk module with props, 3 slat screen, 1 backlit hanji field, 2 console with moon jar, 2 bench, 2 vase plinth
- Z4 Lobby bar: 2 pavilion, 1 bar or info counter, 14 bar stool, 1 bottle wall, 4 standing table, 4 nook bench, 6 pendant, 2 foot or lean rail
- Z5 Library: 2 pavilion, 6 sideboard or shelf unit, 6 wing chair, 3 inlaid low table, 4 floor lamp, 2 rug, 2 table props set
- Z6 Winter bed: 120 coursed stone kerb block, 3 maple, 40 moss mound or rock, 2 stone lantern, 3 garden step light
- Z7 Garden court: 1400 coursed stone kerb block, 800 garden paving tile, 120 stepping stone, 9 maple, 6 bamboo planter, 210 moss mound or rock, 1 pool (basin and water), 6 stone lantern, 8 bench, 4 garden step light
- Z8 Work lounge: 2 pavilion, 8 club seat, 4 round side table, 2 rug, 2 floor lamp, 2 slat screen, 2 table props set
- Z9 Stadium info: 1 pavilion, 1 bar or info counter, 4 foot or lean rail, 6 standing table, 4 bench
- Z10 Coat and luggage: 1 pavilion, 1 desk module with props, 4 coat rack, 2 sideboard or shelf unit, 2 bench
- Z11 Gallery: 2 pavilion, 6 vitrine, 10 ink scroll with picture light, 5 display wall (panel, base, cap, 2 returns), 3 folding screen, 8 vase plinth, 8 bench, 2 rug
- Z12 Gallery annex: 1 pavilion, 2 folding screen, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 2 vitrine, 1 table props set
- Z13 Stadium benches: 6 bench, 2 stone lantern
- B01 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B02 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B03 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B04 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B05 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 2 ink scroll with picture light, 2 vitrine, 2 bench, 2 vase plinth
- B06 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B07 Reading bay: 1 pavilion, 2 sideboard or shelf unit, 2 wing chair, 1 round side table, 1 floor lamp, 1 rug, 1 table props set
- B08 Game bay: 1 pavilion, 2 game table, 4 club seat, 1 rug, 2 brass table lamp, 1 slat screen
- B09 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B10 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B11 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B12 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B13 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 2 ink scroll with picture light, 2 vitrine, 2 bench, 2 vase plinth
- B14 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B15 Reading bay: 1 pavilion, 2 sideboard or shelf unit, 2 wing chair, 1 round side table, 1 floor lamp, 1 rug, 1 table props set
- B16 Game bay: 1 pavilion, 2 game table, 4 club seat, 1 rug, 2 brass table lamp, 1 slat screen
- B17 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B18 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B19 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B20 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B21 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 2 ink scroll with picture light, 2 vitrine, 2 bench, 2 vase plinth
- B22 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B23 Reading bay: 1 pavilion, 2 sideboard or shelf unit, 2 wing chair, 1 round side table, 1 floor lamp, 1 rug, 1 table props set
- B24 Game bay: 1 pavilion, 2 game table, 4 club seat, 1 rug, 2 brass table lamp, 1 slat screen
- B25 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B26 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B27 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B28 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B29 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 2 ink scroll with picture light, 2 vitrine, 2 bench, 2 vase plinth
- B30 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B31 Reading bay: 1 pavilion, 2 sideboard or shelf unit, 2 wing chair, 1 round side table, 1 floor lamp, 1 rug, 1 table props set
- B32 Game bay: 1 pavilion, 2 game table, 4 club seat, 1 rug, 2 brass table lamp, 1 slat screen
- B33 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B34 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B35 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B36 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B37 Gallery bay: 1 pavilion, 2 display wall (panel, base, cap, 2 returns), 2 ink scroll with picture light, 2 vitrine, 2 bench, 2 vase plinth
- B38 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B39 Reading bay: 1 pavilion, 2 sideboard or shelf unit, 2 wing chair, 1 round side table, 1 floor lamp, 1 rug, 1 table props set
- B40 Game bay: 1 pavilion, 2 game table, 4 club seat, 1 rug, 2 brass table lamp, 1 slat screen
- B41 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B42 Lounge B: 1 pavilion, 4 club seat, 1 rug, 2 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
- B43 Tea room: 1 pavilion, 2 kumiko screen, 1 inlaid low table, 4 floor seat, 1 brass table lamp, 1 vase plinth
- B44 Lounge A: 1 pavilion, 1 sofa, 2 armchair, 1 rug, 1 inlaid low table, 1 round side table, 1 floor lamp, 1 table props set, 1 slat screen, 1 vase plinth
Bay types: Lounge A (a sofa group), Lounge B (club seats), Tea room (kumiko screens, a low table, floor seats),
Gallery bay (two display walls carrying scrolls, vitrines, benches), Reading bay (shelves, wing chairs), Game bay
(two inlaid game tables, club seats). In Z11 the ten scrolls hang on the five display walls, two each.

Hall-wide:
- Ceiling: a hung ceiling in the 3 under b6's slab (85 to 88; the slab is not cut): downstand ribs on the pier lines
  (6 each way, 77 apart, the outer bays 82.5), 45 square coffers and the 4 corner bays halved by the chamfers, each
  with 4 reveals, a slat field, 4 recessed downlight rings round one hidden fill light, and 4 ceiling services
  (sprinkler, detector, speaker, diffuser). The centre bay's coffer is cut round the core, and the three west bays
  in the junction bay stop at its set-back glass (plan x 1995.067) and round the service shaft; they are priced
  as whole coffers, a few parts high.
- Floor: joint lines at the house's 8 pitch over b6's slab (69 each way, clipped at the slab's holes: the Below
  stair opening, the service shaft and the LiftLobby, 24 more segments), and brass inlay fields where the walks
  cross; set flush
  with the floor, with no lip at any door (b6's condition; the six packages treat the hall floors one way, which
  skygate-lobby is putting to the director).
- Core cladding on b6's core: stone wainscot, walnut slats to 24, stone panels with reveals from 24 to 85.
- Hero moon on the core's east face over the lift mouth, on the east axis: seen square from the east axis and the
  spine, and at an angle from the portal.
- Lift forecourt: 2 consoles with moon jars, 2 bamboo planters (benches are in the perimeter and the bays).
- Avenue: 12 low stone kerb blocks with a hidden wash strip, just outside its edges (plan y -136.5 and -109.5).
- Portal vestibule, inside the portal: an oak canopy at 12 (plan x 2507.1 to 2525.1, y -130 to -116), two slat
  screens flanking it (at plan y -133 and -113; 19 clear between them), two sliding glass leaves parked open
  against the inside of the glass beside the cut, and outside the avenue's edges a maple in a planter and a stone
  lantern each side (plan x 2496.1 to 2502.1). b7's T1 builds the frame, threshold and lit head (section 7 item 5).
- Perimeter: 19 modules (2 benches, a stone lantern, a vase plinth), 16 in from the glass at the pier-bay centres;
  none in the portal's bay, the east axis' bay or the junction bay.
- Glass foot: a stone skirting run with a brass line on the inside of each glass face (16 runs: the east face in
  two at the portal, north, south, four chamfers, the west face's two returns, the junction bay's two jambs and its
  set-back glass in four between the three doors), and
  six window ledges, each 12 long with a foot rail and three counter stools, between perimeter modules: on the
  north and south faces centred on plan x 2213.6 and 2290.6, on the east face centred on plan y -315.5 and -84.5.
- Pavilion sizes: a bay's pavilion is 32 square. In the named zones: Z2 two of 24 by 32 side by side (desk under
  one, screen and field under the other); Z4, Z5, Z8 and Z11 two of 32 square each; Z12 one of 32 square; Z10 one
  of 32 by 24; Z9 one of 24 square over the counter, its standing tables, rails and benches outside it. The smaller
  ones are priced at the 32-square pavilion's 90 parts, a few parts high.

## 3. What gets built, by kind

Parts per piece are the restaurant's, counted from an offline build of `studio/build/Build` at main (a helper's
harness over the gates' mock build; 54,914 parts in all). Composed pieces (the pavilion, the coffer, the garden's
stone, the display wall) are estimates built from the named restaurant pieces; the pavilion stands on its own four
posts and hangs from nothing. This table and section 4's are two
views of one list.

| Kind | Restaurant counterpart | Parts each | Count | Parts | Lights | Seats |
|---|---|---|---|---|---|---|
| pavilion | composed: 4 posts each with shoe and cap (12), 4 beams, 4 fascia, 16 roof slats each with 2 end caps as `Raft.luau raft` (48), a roof backing, 4 `Fitout.luau downlight` rings (20), 1 hidden fill carrier | 90 | 57 | 5130 | 57 | 0 |
| sofa | `Fitout.luau loungeChair` 2-seat sofa | 35 | 12 | 420 | 0 | 24 |
| armchair | `Fitout.luau loungeChair` armchair | 22 | 24 | 528 | 0 | 24 |
| club seat | `Fitout.luau loungeChair` club seat | 26 | 76 | 1976 | 0 | 76 |
| wing chair | `Fitout.luau loungeChair` wing chair | 31 | 16 | 496 | 0 | 16 |
| rug | `Fitout.luau rug` | 24 | 40 | 960 | 0 | 0 |
| inlaid low table | `Fitout.luau loungeTable` | 36 | 21 | 756 | 0 | 0 |
| round side table | `Fitout.luau roundTable` | 12 | 45 | 540 | 0 | 0 |
| floor lamp | `Fitout.luau floorLamp` | 6 | 35 | 210 | 35 | 0 |
| table props set | `Hall.luau deskProps`, `Props.luau` (books, vase, tea lights, menus) | 30 | 33 | 990 | 0 | 0 |
| slat screen | `Fitout.luau slatScreen` | 17 | 35 | 595 | 0 | 0 |
| kumiko screen | `Fitout.luau screen` | 75 | 12 | 900 | 0 | 0 |
| folding screen | `Fitout.luau byeongpung` | 30 | 5 | 150 | 0 | 0 |
| vase plinth | `Hall.luau vasePlinths` (plinth 3, vase 6) | 9 | 68 | 612 | 0 | 0 |
| desk module with props | `Hall.luau Hall.desk` (5) and `deskProps` (20) | 25 | 4 | 100 | 4 | 0 |
| backlit hanji field | `Hall.luau moonField` | 22 | 1 | 22 | 1 | 0 |
| bar or info counter | `Hall.luau` coffee bar (45), `Hall.desk` | 60 | 2 | 120 | 4 | 0 |
| bar stool | `Furniture.luau barStool` | 38 | 14 | 532 | 0 | 14 |
| bottle wall | `Hall.luau wineWall` (53 and 252 bottles) | 305 | 1 | 305 | 3 | 0 |
| standing table | `Fitout.luau standingTable` | 3 | 10 | 30 | 0 | 0 |
| nook bench | `Fitout.luau banquette` nook bench | 37 | 4 | 148 | 0 | 12 |
| pendant | `Circulation.luau stair` pendant | 11 | 6 | 66 | 6 | 0 |
| foot or lean rail | `Fitout.luau footRail`, `ledge` | 9 | 6 | 54 | 0 | 0 |
| floor seat | `Fitout.luau bench` scaled to one seat | 8 | 24 | 192 | 0 | 24 |
| brass table lamp | `Fitout.luau detailedLamp` | 6 | 16 | 96 | 16 | 0 |
| bench | `Circulation.luau hallBench` | 9 | 78 | 702 | 0 | 78 |
| vitrine | `Circulation.luau hallVitrine` | 18 | 18 | 324 | 18 | 0 |
| ink scroll with picture light | the ink scroll (52 to 65, `Ink.luau`) | 60 | 20 | 1200 | 20 | 0 |
| sideboard or shelf unit | `Fitout.luau sideboard` | 27 | 18 | 486 | 0 | 0 |
| coat rack | `Fitout.luau coatRack` | 9 | 4 | 36 | 0 | 0 |
| console with moon jar | `Circulation.luau hallConsole`, `moonJar` | 20 | 4 | 80 | 4 | 0 |
| bamboo planter | `Circulation.luau bamboo` | 32 | 8 | 256 | 8 | 0 |
| planter with tree | `Fitout.luau planter`, `tree` | 25 | 2 | 50 | 0 | 0 |
| stone lantern | `Hall.luau seokdeung` (its `Kit.Light.Seokdeung` light) | 11 | 31 | 341 | 31 | 0 |
| display wall (panel, base, cap, 2 returns) | `Architecture.luau panelled`, the wine wall's frame | 5 | 15 | 75 | 0 | 0 |
| window ledge with 3 counter stools and foot rail | the window ledge (`Fitout.luau ledge` 9, `footRail` 9, `Furniture.luau counterStool` 55 x3) | 183 | 6 | 1098 | 0 | 18 |
| glass-foot skirting run and brass line | `Architecture.luau walls` skirting | 2 | 16 | 32 | 0 | 0 |
| sliding glass leaf with track | `Walls.luau door` (the 14-wide sliding openings) | 2 | 2 | 4 | 0 | 0 |
| game table | `Fitout.luau loungeTable` with an inlaid board | 36 | 10 | 360 | 0 | 0 |
| floor inlay field | `Architecture.luau inlays` | 37 | 9 | 333 | 0 | 0 |
| oak canopy | `Raft.luau raft` (small) | 40 | 1 | 40 | 2 | 0 |
| kerb wash block | `Hall.luau` kerb strips, `Fitout.luau cove` (3) | 3 | 12 | 36 | 12 | 0 |
| coursed stone kerb block | floor 181's garden stone (729 coursed blocks) | 1 | 1520 | 1520 | 0 | 0 |
| garden paving tile | floor 181's garden paving (about 815 tiles) | 1 | 800 | 800 | 0 | 0 |
| stepping stone | the Sky Garden's stepping stones | 1 | 120 | 120 | 0 | 0 |
| maple | `Fitout.luau tree` | 16 | 12 | 192 | 0 | 0 |
| moss mound or rock | `Hall.luau planters` ferns, garden rocks | 1 | 250 | 250 | 0 | 0 |
| pool (basin and water) | `Main.Water`, the hall's water channel | 14 | 1 | 14 | 2 | 0 |
| garden step light | `Fitout.luau sconce` (2) | 2 | 7 | 14 | 7 | 0 |
| hero moon | `Moon.luau Moon.build`, 96-cell plan | 1060 | 1 | 1060 | 1 | 0 |
| ceiling rib | `Fitout.luau soffit` reveals | 1 | 12 | 12 | 0 | 0 |
| ceiling service (sprinkler, detector, speaker or diffuser) | `Fitout.luau ceilingService` | 2 | 196 | 392 | 0 | 0 |
| coffer (4 reveals, 38 slats, 4 downlight rings of 5, 1 fill) | `Core.luau slatCeiling`, `Fitout.luau soffit`, `downlight` | 63 | 45 | 2835 | 45 | 0 |
| corner half coffer | the same, clipped on the chamfer | 45 | 4 | 180 | 4 | 0 |
| floor joint line | `Surfaces.luau tileField` joints | 1 | 162 | 162 | 0 | 0 |
| core wainscot run | `Core.luau cladWall` Wainscot | 1 | 12 | 12 | 0 | 0 |
| core slat (to 24) | `Core.luau cladWall` Slat | 1 | 170 | 170 | 0 | 0 |
| core slat backing | `Core.luau cladWall` SlatBacking | 1 | 3 | 3 | 0 | 0 |
| core stone panel (24 to 85) | `Architecture.luau panelled` | 1 | 110 | 110 | 0 | 0 |
| **Total** | | | | **29227** | **280** | **286** |
Restaurant kinds and where they are here: walls with skirting and trims (the core cladding; the glass-foot
skirting); ceilings (ribs and coffers; pavilion roofs); floor finishes and joints (lines, inlays, rugs, garden
paving); doors and frames (the portal's sliding leaves; its frame is b7's T1; the stadium door and lift doors are
b6's); counters (reception, bar, info, coat desk, window ledges); seating; tables; planters; lights and fittings;
signage (pending, below); rails (foot and lean rails; the stair guard is b6's); screens (slat, kumiko, folding).

**Pending, not in the totals:** the 2 name plates at the reception and the stadium info counter (`Fitout.luau
wordmark`, 2 parts each, a plate with text), 14 sign plates (directory, floor number, stair and lift plates, wayfinding to the
stadium and the street; `Circulation.luau sign`, `directory`, 1 part each) and 4 exit signs (`Circulation.luau
exitSign`, 3 parts each) at the portal, the stadium doors, the Below stair and the service lift: 30 parts. The bar
counter is built without the coffee bar's lettered tap handles. Rows
can't carry text today (section 7 item 6), so none is built until that lands.

Not built by me: call panels, directory plates on the lift wall, car doors and staff teleports (studio/lifts builds
them at run time); the LiftLobby, the core, the passage and its door, the floor slab, the portal cut (b6); glazing,
the portal's frame and pier chamfers (b7).

## 4. Part estimate

| Zone | Plan x | Plan y | Area | Parts | Lights | Seats | Parts per 100 sq |
|---|---|---|---|---|---|---|---|
| Z2 Reception | 2372.1 to 2420.1 | -184.0 to -148.0 | 1728 | 404 | 8 | 2 | 23 |
| Z4 Lobby bar | 2348.1 to 2428.1 | -88.0 to -32.0 | 4480 | 1321 | 13 | 26 | 29 |
| Z5 Library | 2316.1 to 2412.1 | -400.0 to -352.0 | 4608 | 768 | 6 | 6 | 17 |
| Z6 Winter bed | 2436.1 to 2484.1 | -384.0 to -352.0 | 1536 | 236 | 5 | 0 | 15 |
| Z7 Garden court | 2052.1 to 2180.1 | -416.0 to -288.0 | 16384 | 3026 | 18 | 8 | 18 |
| Z8 Work lounge | 2196.1 to 2260.1 | -400.0 to -336.0 | 4096 | 590 | 4 | 8 | 14 |
| Z9 Stadium info | 2036.1 to 2076.1 | -248.0 to -224.0 | 960 | 240 | 3 | 4 | 25 |
| Z10 Coat and luggage | 2076.1 to 2124.1 | -176.0 to -144.0 | 1536 | 223 | 2 | 2 | 15 |
| Z11 Gallery | 2052.1 to 2180.1 | -96.0 to 0.0 | 12288 | 1195 | 18 | 8 | 10 |
| Z12 Gallery annex | 2196.1 to 2260.1 | -80.0 to 0.0 | 5120 | 374 | 4 | 4 | 7 |
| Z13 Stadium benches | 2140.1 to 2196.1 | -184.0 to -160.0 | 1344 | 76 | 2 | 6 | 6 |
| B01 Lounge A | 2060.1 to 2092.1 | 8.0 to 40.0 | 1024 | 303 | 2 | 4 | 30 |
| B02 Lounge B | 2100.1 to 2132.1 | 8.0 to 40.0 | 1024 | 304 | 2 | 4 | 30 |
| B03 Tea room | 2140.1 to 2172.1 | 8.0 to 40.0 | 1024 | 323 | 2 | 4 | 32 |
| B04 Lounge A | 2180.1 to 2212.1 | 8.0 to 40.0 | 1024 | 303 | 2 | 4 | 30 |
| B05 Gallery bay | 2220.1 to 2252.1 | 8.0 to 40.0 | 1024 | 292 | 5 | 2 | 29 |
| B06 Lounge B | 2308.1 to 2340.1 | 8.0 to 40.0 | 1024 | 304 | 2 | 4 | 30 |
| B07 Reading bay | 2348.1 to 2380.1 | 8.0 to 40.0 | 1024 | 278 | 2 | 2 | 27 |
| B08 Game bay | 2388.1 to 2420.1 | 8.0 to 40.0 | 1024 | 319 | 3 | 4 | 31 |
| B09 Lounge A | 2428.1 to 2460.1 | -8.0 to 24.0 | 1024 | 303 | 2 | 4 | 30 |
| B10 Lounge B | 2308.1 to 2340.1 | -32.0 to 0.0 | 1024 | 304 | 2 | 4 | 30 |
| B11 Tea room | 2012.1 to 2044.1 | -40.0 to -8.0 | 1024 | 323 | 2 | 4 | 32 |
| B12 Lounge A | 2436.1 to 2468.1 | -48.0 to -16.0 | 1024 | 303 | 2 | 4 | 30 |
| B13 Gallery bay | 2308.1 to 2340.1 | -72.0 to -40.0 | 1024 | 292 | 5 | 2 | 29 |
| B14 Lounge B | 2436.1 to 2468.1 | -88.0 to -56.0 | 1024 | 304 | 2 | 4 | 30 |
| B15 Reading bay | 2188.1 to 2220.1 | -120.0 to -88.0 | 1024 | 278 | 2 | 2 | 27 |
| B16 Game bay | 2228.1 to 2260.1 | -120.0 to -88.0 | 1024 | 319 | 3 | 4 | 31 |
| B17 Lounge A | 2072.1 to 2104.1 | -136.0 to -104.0 | 1024 | 303 | 2 | 4 | 30 |
| B18 Lounge B | 2112.1 to 2144.1 | -136.0 to -104.0 | 1024 | 304 | 2 | 4 | 30 |
| B19 Tea room | 2308.1 to 2340.1 | -176.0 to -144.0 | 1024 | 323 | 2 | 4 | 32 |
| B20 Lounge A | 2428.1 to 2460.1 | -176.0 to -144.0 | 1024 | 303 | 2 | 4 | 30 |
| B21 Gallery bay | 2084.1 to 2116.1 | -248.0 to -216.0 | 1024 | 292 | 5 | 2 | 29 |
| B22 Lounge B | 2124.1 to 2156.1 | -248.0 to -216.0 | 1024 | 304 | 2 | 4 | 30 |
| B23 Reading bay | 2164.1 to 2196.1 | -248.0 to -216.0 | 1024 | 278 | 2 | 2 | 27 |
| B24 Game bay | 2308.1 to 2340.1 | -248.0 to -216.0 | 1024 | 319 | 3 | 4 | 31 |
| B25 Lounge A | 2348.1 to 2380.1 | -248.0 to -216.0 | 1024 | 303 | 2 | 4 | 30 |
| B26 Lounge B | 2388.1 to 2420.1 | -248.0 to -216.0 | 1024 | 304 | 2 | 4 | 30 |
| B27 Tea room | 2428.1 to 2460.1 | -248.0 to -216.0 | 1024 | 323 | 2 | 4 | 32 |
| B28 Lounge A | 2204.1 to 2236.1 | -280.0 to -248.0 | 1024 | 303 | 2 | 4 | 30 |
| B29 Gallery bay | 2308.1 to 2340.1 | -288.0 to -256.0 | 1024 | 292 | 5 | 2 | 29 |
| B30 Lounge B | 2348.1 to 2380.1 | -288.0 to -256.0 | 1024 | 304 | 2 | 4 | 30 |
| B31 Reading bay | 2388.1 to 2420.1 | -288.0 to -256.0 | 1024 | 278 | 2 | 2 | 27 |
| B32 Game bay | 2428.1 to 2460.1 | -288.0 to -256.0 | 1024 | 319 | 3 | 4 | 31 |
| B33 Lounge A | 2188.1 to 2220.1 | -320.0 to -288.0 | 1024 | 303 | 2 | 4 | 30 |
| B34 Lounge B | 2228.1 to 2260.1 | -320.0 to -288.0 | 1024 | 304 | 2 | 4 | 30 |
| B35 Tea room | 2308.1 to 2340.1 | -328.0 to -296.0 | 1024 | 323 | 2 | 4 | 32 |
| B36 Lounge A | 2348.1 to 2380.1 | -328.0 to -296.0 | 1024 | 303 | 2 | 4 | 30 |
| B37 Gallery bay | 2388.1 to 2420.1 | -328.0 to -296.0 | 1024 | 292 | 5 | 2 | 29 |
| B38 Lounge B | 2428.1 to 2460.1 | -328.0 to -296.0 | 1024 | 304 | 2 | 4 | 30 |
| B39 Reading bay | 2012.1 to 2044.1 | -372.0 to -340.0 | 1024 | 278 | 2 | 2 | 27 |
| B40 Game bay | 2420.1 to 2452.1 | -424.0 to -392.0 | 1024 | 319 | 3 | 4 | 31 |
| B41 Lounge A | 2188.1 to 2220.1 | -440.0 to -408.0 | 1024 | 303 | 2 | 4 | 30 |
| B42 Lounge B | 2228.1 to 2260.1 | -440.0 to -408.0 | 1024 | 304 | 2 | 4 | 30 |
| B43 Tea room | 2308.1 to 2340.1 | -440.0 to -408.0 | 1024 | 323 | 2 | 4 | 32 |
| B44 Lounge A | 2348.1 to 2380.1 | -440.0 to -408.0 | 1024 | 303 | 2 | 4 | 30 |
| Ceiling at 85 to 88 (hung under b6's slab) | hall-wide | | | 3419 | 49 | 0 | |
| Floor lines and inlays | hall-wide | | | 421 | 0 | 0 | |
| Core cladding | hall-wide | | | 295 | 0 | 0 | |
| Hero moon | hall-wide | | | 1060 | 1 | 0 | |
| Lift forecourt | hall-wide | | | 141 | 4 | 0 | |
| Avenue kerb wash, 12 blocks | hall-wide | | | 36 | 12 | 0 | |
| Portal vestibule (inside the portal) | hall-wide | | | 187 | 4 | 0 | |
| Perimeter modules x19 (2 benches, stone lantern, vase plinth) | hall-wide | | | 722 | 19 | 38 | |
| Glass foot: skirting on 16 runs, 6 window ledges | hall-wide | | | 1130 | 0 | 18 | |
| **Total** | | | zones 99136 | **29227** | **280** | **286** | |
**How it was got.** Each zone is a list of pieces (section 2) at the parts per piece in section 3.

**Against the restaurant** (parts per 100 square studs). Measured in MOONLIGHT, every part inside a floor box: the
host area of the main floor's hall 13.0 (504 parts on 3,888), the whole arrival hall 25.5 (2,863 on 11,232), a
dining box 71. From the offline build: the main lift lobby 52 without its moon, the waiting lounge 81 on its own
footprint, the main floor west of the portal 45. This plan: 29,227 parts on 288,900 square studs, 10.1 over the
whole hall; 21,816 of them on the zones' 99,136 square studs, 22.0; each pavilion bay 27 to 32.

**The share.** The place is at 397,491 of 750,000; b7's pass is about 17,900, which leaves about 334,600 for the six
fit-out builders. As drawn this plan is **29,227 parts** (8.7% of that), 280 Lights and 286 Seats.

## 5. Lights

280 Light instances (section 3's Lights column), each built with Shadows off (README section 9: accent lights
cast none; `Kit.light` defaults Shadows on, so the rows set it):
49 coffer fills, one hidden fill per pavilion (57), 12 kerb washes, the stone lanterns' own (as the restaurant's
`seokdeung`), and the fixtures' own (lamps, picture lights, cases, counters, pendants, the moon). The pavilions'
and coffers' downlight rings are Neon only, lit by the one hidden fill beside them; the restaurant's `downlight`
puts a Light in every ring (section 6 item 8).
Visible fixtures are only kinds the house already has: pendants (over the bar), small brass table lamps, stone
lanterns, floor lamps and picture lights (section 6 item 6). For scale: the restaurant holds 459 Lights, 111 of them
on its main floor. No rule gives a cap on Lights; the count goes to the user with the budget.

## 6. Departures from the accepted study, and questions for the user

The study (`docs/detail-notes/64/facade-3d.html`, `collar()`) draws the hall's glass, plinth, slab, piers and eave and
nothing inside the hall, so every piece here is an addition beside the study's pieces; none is moved or resized.
What needs the user's word:

1. **How dense the hall is** (the user: "fully detailed at the level of furniture and construction detail as the
   moonlight bbq floor"; rules.md "Detail over low poly": the detailed option first, its part cost the user's
   trade-off). The hall is about 288,900 square studs, five times the restaurant's main floor. Every option
   uses the restaurant's pieces at the restaurant's fineness; they differ in how close the groups stand. As drawn,
   the zones' rectangles cover 99,136 square studs (34%) and the walks, aisles and margins between them carry the
   joint lines, inlays, ceiling and perimeter only.
   - At the main floor's whole-floor rate (45 per 100): about 130,000 parts, 39% of the six builders' headroom;
     three ground halls at that rate pass the cap alone.
   - At the arrival hall's rate (25.5): about 74,000 parts, 22%.
   - As drawn (10.1, near the host area's 13.0): 29,227 parts, 8.7%.
   Proposed answer: as drawn; it is the user's trade-off against the other five floors' budgets.
2. **Light behind the collar glass.** The study's collar glass is dark and b6's record says the collar glass gets
   no lit rooms. A furnished hall with warm Lights will glow dimly through the dark glass at night. Proposed
   answer: accept it; the glass stays as drawn and no lit-room panel is added.
3. **The hero moon's size.** The restaurant's lift-hall moon is small (`Kit.luau` Cells 64, Scale 0.45, 437 parts)
   and its hall moon sits in a 16-square bay. Here the wall is 73 high and seen from 260 away, so the plan uses the
   96-cell plan (1,060 parts) at about 12 radius, centred about z 48. Proposed answer: yes, at that size.
4. **Greenery** (README section 10: "Indoors, one quiet gesture per space at most"). The hall has one garden court
   and one winter bed, two maples at the portal and bamboo at the lift forecourt (as each house lift lobby has);
   no plants in the bays, the bar, the gallery or the perimeter. That is more than one gesture for one room,
   though the room is five restaurant floors in area. Proposed answer: accept these four.
5. **A lobby bar** in the hall (an 18+ game). Proposed answer: yes.
6. **Visible lamps** (README section 9 allows floor lamps and picture lights only in HWA lower). The lounges and
   reading bays use floor lamps and the gallery picture lights. Proposed answer: allow both kinds in this hall.
7. **The portal's doors.** The portal is an open 14 by 12 cut today. The plan adds two sliding glass leaves parked
   open (the house's 14-wide sliding openings, README section 2), never closing, so the walk stays open. Proposed
   answer: yes, parked open.

8. **Downlights without their own Light.** The restaurant's `Fitout.luau downlight` puts a Light in each ring.
   Here each pavilion and coffer has four Neon rings round one hidden fill Light, 106 Lights where the
   restaurant's way would be 424 more (704 in all, against the whole restaurant's 459). Proposed answer: one fill
   each, as planned.

## 7. Boundaries and open items

1. **b6, registration:** b6 lands one `Fitout` element kind and a stub per package; mine is
   `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` with its folder and tests. Element ids
   `seoul.towers.facade.towers.Needle.fitout.Lobby.<zone>.0`, Models at `Needle.Lobby.Fitout.<zone>`. No new row
   joins an existing element.
2. **b6, the core, the door and the walk:** the cladding and the moon stand on the core's outer faces and need its
   size from 30.3. The three stadium doors' centres and the passage's width come from 30.1; the west concourse,
   the north door walk, Z9 and the bays beside them move with them, and the north door's meeting with the Below
   service shaft is b6's to settle. b6 (2026-11-12): the drawn core size and the centre door on plan y -200 are fair
   provisionals, confirmed when 30.3 and 30.1 report; the cladding and moon stand proud of the core's faces in my
   own elements; the walks are registered as section 2's waypoints.
3. **b6, the slab:** the floor slab and the 88 slab stay b6's and are not cut. The joint lines and inlays are my
   rows over the floor; the ceiling hangs under the slab's foot. Different-finish faces are never coplanar (item
   28's rule).
4. **Below's heads:** the stair, its guard, the service lift and its landing strip are kept as built and clear.
5. **b7:** b7 keeps the glass, the street-level pier chamfers and T1 (`docs/detail-notes/64/b7-detail-plan.md`: the
   portal's frame, threshold and lit head, "built only once b6 and the tower's lobby builder agree the seam"). b7's
   plan builds no hall interior, so the glass-foot skirting, the ledges and the stools are mine. The seam, agreed
   by b7 (2026-11-12): T1 owns everything within 1 of the cut's faces and outside the glass line; my canopy, screens
   and leaves start 2 inside the glass line. T1 waits for b6's item 30, so the cut's position is taken from b6's
   code after item 30. b6 agrees the ceiling, floor lines and skirting; the leaves are an addition for the director
   (section 6 item 7) and, if built, stay parked open and clear of the 14-wide opening.
6. **Signs (for the director):** rows can't carry a SurfaceGui or text today (b6). The 2 name plates, 14 plates and
   4 exit signs
   need a rows change in b5's `seoul-core` and the Luau reader, once for all six builders. Until then the hall has
   no signage; this needs the director's call on who makes that change.
7. **Finishes:** only existing entries: `Kit.SeoulTowers` finishes and the house palette keys the lift lobby already
   uses (BlackStone, Walnut, Concrete, Stainless, Glow, Hood). Oak, hanji, upholstery, leaf and brass need the house's
   entries to be readable from tower rows; any entry not yet readable is listed to b6 and the director, and no value
   changes.
8. **To be checked before building:** which street the east face fronts (for the wayfinding plates).
9. **needle-sky and the shared kit:** no shared floor. The furniture pieces all six packages use come from b6's
   `src/game/fitout/pieces` (the brief); my package calls them and adds only what is NEEDLE's own.
10. **The bar:** a 6-wide staff aisle between the counter and the bottle wall, inside Z4's rectangle.

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs` and `needle_lobby/`: `layout.rs` (the zones, walks and
  keep-outs as data), `shell.rs` (ceiling, floor lines, core cladding, glass foot), `pavilion.rs`, `seating.rs`,
  `counters.rs` (reception, bar, info), `garden.rs`, `gallery.rs`, `moon.rs`, `lights.rs`, and tests beside each.
- Keep-outs reserved first (rules.md "Construction architecture"): the walks, the lift mouth, the Below heads'
  landings, the three stadium doors and the portal; every zone is placed against them, and one element per zone carries its
  fingerprint.
- `docs/builders/needle-lobby.md` (the area file) and this folder.

## 9. Judge rounds

- Round 1: 13 issues (1 blocker, 6 visible, 6 minor), all fixed: Z10 moved off the Below heads and a heads walk
  added; the density options priced; greenery, the moon's size and visible lamps listed in section 6; b7's T1 and
  the vestibule added; both part tables generated from one list; the ceiling hung under the slab with the corner
  bays; perimeter modules recounted (19) and set 16 in; walks tabled; the bar's staff aisle stated; render labels
  fixed.
- Round 2: 9 issues (4 visible, 5 minor) and one note, all fixed: the open stretches filled with 48 pavilion bays
  and the density question restated with the restaurant's measured rates first; `WALK_CORE` raised with b6; the
  glass-foot skirting and window ledges taken as mine; sliding leaves at the portal put to the user; the threshold
  pieces placed and the 12-from-glass claim corrected; the moon's sight line corrected; stone lanterns carry their
  Light; scrolls hang on display walls; exit signs added; signs moved out of the totals as pending, for the
  director.
- Round 3: 8 issues (2 visible, 6 minor), all fixed: the bays kept 24 from the junction bay's set-back glass (44
  bays); joint lines clipped at the slab's holes; the vestibule named as the walks' one exception; the skirting runs
  recounted (13); the density figures recomputed; the pavilion's make-up and posts stated; a Seats column added;
  the as-drawn coverage stated in section 6 item 1.
- Round 4: 5 issues (1 blocker, 4 minor): fixed: the three stadium doors of brief 64 item 34 (landed on main during
  the loop) with a west concourse, a north door walk and their routes, the skirting recounted (16 runs); the coffer
  counted at 63; pavilion sizes stated per zone; the ledges, vestibule screens and forecourt pieces drawn and given
  coordinates (the two forecourt benches dropped: they had no place outside the ring). Recorded as not applicable:
  "the stadium walk passes 4 from the stair's guard wall" (README section 4 sets route widths and distances to
  columns; a wall edging a 16-wide walk narrows nothing).
- Round 5 (the last): 7 issues (2 visible, 5 minor), fixed after it and not judged again: the downlight rings'
  Lights put to the user (section 6 item 8) and Shadows stated; name plates moved to pending; the coffers' cuts at
  the core, the shaft and the bay glass stated; a bay moved to keep 24 from the bay glass's corner; the west
  concourse and north door walk tabled; ceiling services added (392 parts); the door centres taken from b6's
  answer and the outer doors' legs set at the aisle width. The round 4 "not applicable" item was upheld.
- After the loop (the director, 2026-11-12): the north stadium door drawn at its record centre (item 34.5, the
  shaft moves instead) and the north door walk set to it; the shared furniture kit named as b6's.
