# gust-lobby: GUST's ground hall fit-out, the plan (brief 64 items 32, 33 and 36)

Builder gust-lobby, 2026-11-12. Step 1 (survey and plan) and its step 2 revision to the denser layout the user asked
for (item 36); no code yet. The render: `ground-hall-plan.svg` (and its
`ground-hall-plan.png` copy) in this folder. A draft until the user answers "Departures and additions" below and the
director releases the build.

## 1. My floors

One floor: GUST's ground hall (`Workspace.DalbitSeoul.Towers.Gust.Lobby`), with its street portal and the two
street-level lift stops in it. Sources: `tools/rs/seoul-facades/src/game/ground/{hall,band,stops,places}.rs`, the committed
page `studio/context/SeoulPlanTowers.luau`, `studio/context/SeoulPlanBelow.luau`, and a read-only read of MOONLIGHT.

| Street-level stop | Bank | Model path | Owner of its shell |
|---|---|---|---|
| Lobby (z 0) | Core, 2 cars | `Gust.Lobby.LiftLobby` | b6 |
| LOBBY (z 0) | ServiceLiftC, 1 car (Below's) | `Gust.Lobby.Heads` | b6 and Below |

**Brief 66 changes the first row** (the user, 2026-11-12: "I want the 6 lift, player spawn, and existing elevator hall
moved into gust"): MOONLIGHT's elevator hall with its six lifts and the player spawn moves into this hall, and GUST's
own two-car bank retires. The move builds it later (gust-sky's plan); section 4 reserves its block, and what section 2
says of b6's 30.3 lobby and core describes today's hall, not the end state.

Below's stair also arrives in the hall. There is no other street-level stop; the stadium passage is a door, not a stop
(b6, item 30.1). gust-sky has the SkyFloor (the junction at 2,000; its lift row's floor z is 2,001).

The lifts are teleport rides between stops (README section 22): cars are built at server start by `studio/lifts`, and
call panels, displays and directory plates are the runtime's, so the fit-out models none of them.

## 2. The hall as built (survey)

Frame: tower-local x, z (the study's frame); +z points at the stadium; heights above the street. Local to plan:
`plan = (1460.116, 231.491) + (x cos t + z sin t, x sin t - z cos t)`, t = 29.072 degrees; world X = plan x,
Y = height - 2000, Z = -plan y.

- **Footprint:** block 0, 560 x 430 with 64.5 chamfers: (215.5,-215), (280,-150.5), (280,150.5), (215.5,215),
  (-215.5,215), (-280,150.5), (-280,-150.5), (-215.5,-215). On the +z face the glass sets back 18 between x -143.67 and
  143.67 (the junction bay, glass at z 197). 227,307 square studs inside the glass: 3.9 times one restaurant floor
  (240 x 240).
- **Height:** floor top at 0 (`TowerPave`, 0.5 thick, 68 parts); the collar slab's foot at 88 is the ceiling. Clear 88.
- **Walls:** `TowerGlass` 0 to 110 on every face, one pane per face, colliding. Outside it the plinth band, 25 deep,
  with piers 20 wide at about 72 to 75 centres; its bays are closed alcoves.
- **Street portal:** on the -z face, local x -42.92 to -28.92, 14 wide, 12 high, 25 deep through the band. The page's
  street-face glass is not cut there (my helper read the page; b6 has taken it into item 30 and says to plan on it open).
- **In the hall today, 123 parts, 2 lights:** the floor (68), `LiftLobby` (39; a 23.5 x 30 x 15 box at the tower's
  centre, standing on plan axes, 29 degrees off the tower's frame; 2 `LiftDoorSpot` lights), `Heads` (16: the Below
  stair's guard round its opening at x -43.6 to -25.2, z 138.6 to 167.8; the service lift's shaft walls to the slab at
  about x -62 to -37, z 179 to 196.5, cut at the back of the junction-bay glass; its landing in front toward -x, at
  about x -72.5 to -55, z 173 to 192). No core mass, no reception, seating, sign or
  fitting. No forecourt or bench is in the page.
- **Stadium side:** outside the junction-bay glass, the copied neck roof at 26.7 to 27.7 and the stadium's joint block.
  No passage floor, jamb or door today.

**What b6's item 30 changes here** (b6's messages, 2026-11-12; planning values, numbers to follow from its implementer):
- The ground core shell (b6, 2026-11-12, confirmed from its code): 2 thick, outer x -20.02 to 20.02, z -26.02 to
  26.02, from the floor to the 88 slab and closed on top (roof 86 to 88), open on its -x face at z -6 to 6 from 0 to 10
  with the head above. It encloses MOONLIGHT's elevator hall (section 4's reserved block); GUST's own two-car lobby
  retires with the move.
- 30.1: a stone infill between the joint block and the junction-bay glass, a passage floor at 0, and a framed glass
  door at least 12 wide in the junction-bay glass (I draw x -6 to 18; b6: "a reasonable provisional"; the design is
  with the user). The portal's glass is cut.
- 30.2 (ground gaps outside the hall) is Site's (b5), not the hall's.

Brief 66 then replaces the 30.3 lobby here: b6's two-door ground lobby and GUST's tower-bank rows retire at the
move's turn, and b6's core shell is sized to the house's elevator hall (section 4's reserved block). What I place
keys to values read from b6's and the move's rows at build time (the core shell's box, the core door's side and
landing, the stadium door's x, the portal), never copied as numbers.

## 3. The restaurant's level (what "as detailed as the BBQ floor" measures to)

Measured by a helper from an offline build of `Build.building` at main 9b74fde3e (54,914 parts, 459 lights, 267
shadowed; it reproduces `building.sums` for Main/Hall and Main/Lobby).

| Restaurant zone | Size | Parts | Per 1,000 sq |
|---|---|---|---|
| Whole Building, both floors | 115,200 | 54,914 | 477 |
| Main lift lobby without its moon | 640 | 325 | 508 |
| Waiting lounge | 180 | 147 | 817 |
| UMBRA | 7,007 | 4,638 | 662 |

Parts per piece, counted from the built models (the constructor in brackets): waiting-lounge sofa 35, armchair 22, A7
low table 36 (`Hall.waitingLounge`); rug 24 (`Fitout.rug`); dining chair 48 (`Furniture.chair`); counter stool with
back 33 (`Furniture.stool`); club lounge chair 26 (`Fitout.loungeChair`); horseshoe booth 398 (`Fitout.horseshoe`); bar
counter 129 and back bar 41 (`Fitout.barCounter`, `backBar`); oak raft 70 to 220 (`Raft.raft`); slat screen 17
(`Fitout.slatScreen`); planter with tree 25 (`Fitout.planter`); bamboo planter 32, hall bench 9, console 20, vitrine 18
(`Circulation`); hanji lantern 21 and seokdeung 11 (`Hall`); hanging scroll 60; table lamp 8; chandelier 16; cove 3;
downlight 5; ceiling services 7 to 24 a group; wall lining about 1.4 parts per stud of wall (`Core` cladWall); tile
field 1 part per 8 x 8 tile (`Surfaces.tileField`); a sign 1 to 3 parts with a SurfaceGui.

## 4. Programme (the denser layout)

The user, 2026-11-12 (brief 64 item 36): density "Denser" (the lobbies fill out toward the restaurant's density,
narrower walks, zones running to the glass); additions "Accept all"; finishes "Allow them" (the house's finishes for
interiors and furniture, the towers' entries for the building, the tower hanji glow only as framed paper).

A megatall's public ground hall for adults in 2100 Seoul: arrive from the street or from MOONLIGHT's lifts, be met,
wait, drink, read, look, walk on to Hanmadang. Quiet future (README section 1). GUST's signature metal (titanium,
item 19) is the hall's one accent. The 88-high volume is kept as the tower's scale; oak rafts hung at +24 and
coffered ceilings over each zone give the rooms their human height, as the restaurant's rafts do under its 48-high
soffit.

Every zone runs from its routes to the glass, and each route is a single 12-wide walk (README section 4's minimum).
Zones (local x, z; the chamfers clip the corner zones):

| Zone | Rect | What it is |
|---|---|---|
| Threshold | x -76 to 6, z -213 to -200 | Inside the portal: two slat screens, planters, the 바람 GUST wordmark, a floor mat inlay |
| Arrival axis | x -78 to -18, z -200 to -66 | The portal's route (x -42 to -30) between two reflecting channels; hanji lanterns, tree planters and benches along its west side; the titanium wind mobile overhead |
| Arrival lounge | x -12 to 56, z -200 to -66 | 10 seating groups under rafts, for people being met; 6 clear of the east channel |
| Wind lounge | x -276 to -80, z -211 to -66 | 23 seating groups (4 raised oak platforms among them), 12 pairs of wing chairs, 8 baduk tables, planters and slat screens between; 3 ledge counters on the side glass |
| Tea house | x 60 to 276, z -211 to -66 | 64 tables with 256 chairs, two reeded counters with back bars and stools, service stations, a pantry; 3 ledge counters on the side glass; the restrooms block (x 70 to 126, z -207 to -191) in its south-west corner with 6 clear round it |
| Reserved block | x -60 to 48, z -50 to 34 | The space between the four walks round the tower's axis. MOONLIGHT's elevator hall moves here (brief 66 answer 5), and the block is laid out round it as the keep-outs below. The move's (gust-sky's planner, 2026-11-12, design values the Opus gust-sky confirms at the build's release): the hall box x -18 to 18, z -24 to 24 (the 48 across the door's face, 2-thick walls, 14 high inside: the 32 x 20 lobby x -16 to 16, z -10 to 10, and a bank of three shafts each side), the core door on the x = -18 face at z -6 to 6 (12 wide, 10 high), the 12 x 12 landing x -30 to -18, z -6 to 6, the player spawn inside at (4, 0) facing -x. b6's: the ground core shell, 2 thick, 0.02 outside the box, to the 88 slab: outer x -20.02 to 20.02, z -26.02 to 26.02, open at the core door, closed on top (b6, 2026-11-12, confirmed from its code). The door is on the -x face (b6, confirmed). b6's Lobby `StopVolume` is the shell's rect plus the landing, both 0 to 88. Mine, laid out in section 4's "The block's layout" below: the landing walk, the concierge, the wordmarks, the landing benches and the shell's lining (1,600 parts) |
| Reading room | x -276 to -76, z -50 to 34 | 10 bookcase walls, 9 long tables with 8 chairs each, 12 carrels, wing chairs with lamps, a coffered ceiling; 1 ledge counter |
| Gallery | x 62 to 276, z -50 to 34 | Three scale models on stone plinths (the three towers and the stadium; the stadium; GUST's junction), 66 vitrines, 30 hanging scrolls on freestanding walls, benches; 2 ledge counters |
| Garden court | x -276 to -88, z 50 to 211 | Indoor garden: 16 coursed-stone beds with maples, bamboo and pines, paving, pools, stepping stones, three plain oak tea shelters with low tables and cushions, benches, seokdeung |
| Cloakroom | x -72 to -48, z 52 to 150 | Between the service walk and the Below walk: a counter fronting the north cross aisle, and behind it a walled room with a door, coat racks and shelves |
| Transit | x -32 to -2, z 52 to 132 | Between the Below walk and the stadium walk: ticket kiosks, benches, totems, planters |
| Stadium concourse | x 14 to 84, z 50 to 195 | East of the stadium walk: an event desk, three locker walls, a merchandise counter with shelving, benches, standing tables |
| Wind bar (18+) | x 110 to 276, z 50 to 211 | Two bar counters with back bars and stools, 7 horseshoe booths along its south side, 30 groups of four lounge chairs round low tables, 10 round high-tops with stools, a coffered ceiling, a pantry; 2 ledge counters |
| Open floor | x 84 to 110, z 50 to 197; x -34 to 0, z 132 to 197 | The column bay between the concourse and the bar (bamboo planters and benches round the column), and the heads' landing space round the Below stair and the service lift (paving, kept open) |
| Structure and ceiling | whole hall | 12 round concrete columns (x -192, -96, 96, 192 by z -125, 0, 118), each with a ring of four downlights at +48; a beam grid on the slab; rafts; 80 hanging lanterns |

**Routes** (README section 4; each 12 clear on a tile field): the street portal north along x -42 to -30 to the south
cross aisle; the south cross aisle (z -64 to -52) and the north cross aisle (z 36 to 48), both glass to glass; the
west link (x -74 to -62) and the east link (x 50 to 62) between the two cross aisles, either side of the reserved
block; the stadium door south along x 0 to 12 to the north cross aisle; the Below walk (x -46 to -34, z 48 to 138) to
the stair's arrival edge; the service walk (x -86 to -74, z 48 to 190) to the service lift's landing, the open floor
at the landing's west corner in its keep-out; and the landing walk (x -42 to -30, z -52 to 36) through the reserved
block from the south cross aisle to the north one, in line with the portal's route, with the elevator hall's landing
opening off its east edge. So the spawn has 12-wide routes straight south to the portal, north to the Below walk
(x -46 to -34, which overlaps it 8) and along the north cross aisle to the stadium door, as gust-sky's seam asks.

The user, 2026-11-12 (brief 66 answers 15 and 16): "Straight walk" (the 12-wide walk from the portal to the core door and on
to the Below stair) and "Concierge + sign" (the concierge faces the core door, 달빛 MOONLIGHT 20 x 4 on its back wall);
the ask of 92,400 accepted. The zones' fine design: `design/margin-threshold-axis.md`.

**The block's layout** (my margin round the move's box; keep-outs first, then the pieces). The rects are zones. Seating
stands 6 clear of the landing walk's edges and of the landing's open sides (the west strip's benches at x -48 or
less); planters and post lanterns may stand 2 outside the walk's edge, as along every route, and 6 clear of the
landing (|z| 12 or more). The landing's one exit is the walk, which its door faces:

| Keep-out or piece | Rect (local x, z) | What |
|---|---|---|
| The box and the shell (the move's and b6's) | x -20.02 to 20.02, z -26.02 to 26.02 | Nothing of mine inside or on the door face |
| The landing (the move's) | x -30 to -18, z -6 to 6 | Kept clear, 14 high to the shell's head |
| The landing walk (route, mine) | x -42 to -30, z -50 to 34 inside the block | Tile field, kept clear; post lanterns on its edges as the other walks |
| Concierge | x -60 to -42, z -18 to 18 | A desk 4 deep facing east at x -52 to -48, z -12 to 12, its guests' 6 at x -48 to -42 off the walk; staff behind; a lined back wall at x -60 to -58, 14 high, whose east face carries the 달빛 MOONLIGHT wordmark (20 x 4, from 9 to 13 up, over the desk and its staff) above hanji panels, so it is the first thing a spawned player reads through the core door, 62 away; its raft over the desk |
| West strip, either side of the concierge | x -60 to -42, z -50 to -24 and z 24 to 34 | A console with a jar, a bench (front at x -48) and a planter each side |
| Landing flanks | x -30 to -20.02, z -50 to -6 and z 6 to 34 | Four bamboo troughs, x -28 to -24, at z -48 to -30, -28 to -12, 12 to 22 and 24 to 32, freestanding clear of the shell's door face; no seating |
| South strip | x -20.02 to 48, z -50 to -26.02 | The shell's south face lined, with the 바람 GUST wordmark toward the south cross aisle and the arrival lounge; three benches with planters between at z -48 to -44, open floor between |
| East strip | x 20.02 to 48, z -26.02 to 26.02 | The east face lined with hanji panels; a quiet waiting group (two benches, two consoles, planters) under its own raft, out of the walk's traffic |
| North strip | x -20.02 to 48, z 26.02 to 34 | The north face lined, facing the stadium door's walk; otherwise open |

Inside a zone, aisles between pieces are at least 6 (the render's pitches: seating groups 28 by 24, tea tables 14 by
19, long tables 28 by 20, booths 21, chair groups 20), every piece stands at least 6 from a column, and seating stands
at least 8 inside the glass and 6 clear of the ledge counters' stools. Kept clear: the elevator hall's box, shell and
landing (the block's layout above), the Below stair's opening and arrival edge, the service lift's landing, the stadium door's
leaves. The pantries' and the cloakroom room's doors are closed staff doors with static leaves (no Gates row, not a
target); the restrooms' doors stand open, so the rooms are reached at 6. Seating groups float; only the ledge
counters, the back bars, the bookcases, the lockers and the linings stand on a wall or are walls. Level changes use
1-stud risers: each lounge platform is 1 high with one riser and a step 12 wide on two sides.

## 5. What gets built, by kind

Counts of the principal pieces are the render's (drawn at aisles of 6 or more, clear of the columns, routes, glass
and reserved block). A figure in brackets is parts per piece unless it says "in all".

| Zone | Contents | Restaurant counterparts | Parts |
|---|---|---|---|
| Tea house | 64 tables each with 4 chairs and a tea setting (222); 2 counters with back bar and kit (530 in all); 24 stools (33); 8 rafts (180); 24 planters (25); 24 slat screens (17); 6 service stations (60); pantry (97); restrooms block (420); 3 ledge counters each with 6 stools (210); zone tile field (262); glass-line cove and troughs (100) | `Furniture.chair`, `Props` tableware, `Hall.coffeeBar`, `Fitout.backBar`, `Furniture.stool`, `Raft.raft`, Main's Restrooms, `Walls.door` | 19,847 |
| Wind bar | 2 bar counters with back bars and kit (530 in all); 28 round stools (40); 7 horseshoe booths with ware (410); 30 groups of 4 lounge chairs (26) and a low table (36): 140; 10 round high-tops each with 3 round stools (150); 20 rugs (24); 6 rafts (180); coffers (about 49 per 1,000 square studs: 1,210); 12 pendants (16); 16 planters; 16 screens; pantry (97); 2 ledge counters (210); tile field (240); ware on the low tables (180 in all) | `Fitout.barCounter`, `backBar`, `horseshoe`, `loungeChair`, ECLIPSE's high-tops, `chandelier`, UMBRA's `cofferReveals` | 14,791 |
| Wind lounge | 23 seating groups (sofa, 2 armchairs, A7 table, rug, lamp, side table: 161); 4 platforms with nosings and steps (35); 40 planters (25); 30 slat screens (17); 8 rafts (150); 12 pairs of wing chairs with a side table (82); 8 baduk tables with 2 chairs (126); 3 ledge counters (210); tile field (250); a floor channel (60) | `Hall.waitingLounge`, the floor-seating platform, `Fitout.planter`, `slatScreen`, `Raft.raft` | 9,485 |
| Reading room | 10 bookcase walls with books (about 120); 9 long tables with 8 chairs (414); 24 wing chairs (31); 32 lamps (8); 12 rugs (24); 4 rafts (150); coffers (735 in all); 12 carrels (desk, chair, lamp: 76); 1 ledge counter (210); board floor (60); books on the tables (200 in all) | UMBRA's bookcases, `Furniture.chair`, the nook's wing chairs, `Fitout.lamp`, `Surfaces.boards` | 8,931 |
| Gallery | 3 models (about 450, 300, 300); 66 vitrines with exhibits (30); 30 scroll walls (66); 24 benches (9); 20 plinth pieces (30); 5 rafts (150); 2 ledge counters (210); tile field (180); lined partitions (300 studs at 1.4) | `Circulation` hallVitrine, `hangingScroll`, vase plinths, `Core` cladWall | 7,596 |
| Garden court | about 900 coursed stone blocks and 800 paving tiles (floor 181's garden has 729 and 815); 30 maples (about 60); 30 bamboo groups (32); 10 pines (about 80); 60 azaleas (8); rocks, pools, stepping stones, moss (730 in all); decks (120 in all); 20 benches (9); 20 seokdeung (11); 3 oak tea shelters (80) with low tables and cushions (60) | floor 181's garden, `Hall` seokdeung, the portal's cabana frame, the crate's planting | 7,410 |
| Stadium concourse | event desk with props (90); 3 locker walls (about 200); merchandise counter and 6 shelving bays (420 in all); 8 kiosks (25); 24 benches (9); 16 standing tables (3); 30 rails (4); 4 totems (6); 12 bamboo planters (32); 2 rafts (150); tile field (160); linings and props (about 650 in all) | `hostDesk`, `Fitout.standingTable`, `hallBench`, the wine wall's shelving | 3,212 |
| Arrival lounge | 10 seating groups (161); 3 rafts (150); 12 planters (25); 8 screens (17); tile field (100) | `Hall.waitingLounge`, `Raft.raft` | 2,596 |
| Transit and cloakroom | Transit: 8 kiosks, 14 benches, 2 totems, 12 bamboo planters, raft, tile field (about 1,000 in all). Cloakroom: counter, a lined room with a door, 16 coat racks, shelves, raft (about 900 in all) | `hallBench`, `Circulation` bamboo, `hostDesk`, `Architecture` panelled, `Walls.door` | 1,900 |
| Reserved block's margin (section 4's layout) | Concierge: desk, props, the lined back wall with hanji panels and its raft (150) (900 in all). The strips: 7 benches (9), 3 consoles with jars (20), 4 bamboo troughs and 4 planters (25) and the east group's raft (150) (about 500 in all). Lining on the shell's north, east and south faces (about 350). That is 1,750; plus about 160 for the wordmark backing and the strips' tile edges | `hostDesk`, `Core` cladWall and hanjiPanel, `Circulation` | 1,910 |
| Arrival axis | 2 channels with kerbs and cubes (28 in all); 12 hanji lanterns (21); 24 tree planters (25); 16 benches (9); kerbs and inlays (about 176) | Hall's channels, `Hall.lantern`, `Fitout.planter`, `hallBench` | 1,200 |
| Open floor | 12 bamboo planters (32) and 6 benches (9) round the column bay | `Circulation` bamboo, `hallBench` | 438 |
| Threshold | 2 slat screens, 4 planters, wordmark plate, mat inlay (inside the glass; the portal's frame, sill and lit head are b7's T1) | `Fitout.slatScreen`, `Fitout.wordmark` | 250 |
| Ceiling | beam grid (40 in all); 80 hanging hanji lanterns (21); the wind mobile (240 in all); 24 ceiling service groups (15); 48 column downlight fittings (5) | the soffit and services, `Hall.lantern`, `Fitout.ceilingService`, `Fitout.downlight` | 2,560 |
| Columns | 12 round, 16 across, 0 to 88, in 2-stud bands with a titanium ring at base and capital (46) | the mega-columns | 552 |
| Routes | 66 post lanterns (about 8); route tile fields (22,896 square studs, the landing walk's 1,008 included: 358 tiles and 64 border strips); 24 bins (4); the glass-line cove and troughs outside the zones' own (200 in all) | `Hall.lantern`, `Surfaces.tileField`, `Fitout.cove` | 1,246 |
| Signs | 45 plates (the schedule in section 8), 2 parts each | `Fitout.wordmark`, `Circulation` sign, directory, exitSign | 90 |
| **Total** | | | **84,014** |

Construction detail in every zone, as in the restaurant: each platform has a nosing, kick and step; each counter a
kick, top, foot rail and reeded front; each wall piece a wainscot, slats and a backing; each raft slat caps, fascias,
hangers and turnbuckles, built in bays that stop 6 short of the columns standing in it; each planter walls, lip, kick
and soil; each column bands and rings; each freestanding wall, bookcase and room a skirting or wainscot; each of the
rooms (pantries, cloakroom, restrooms) doors with frames, pulls and plates; floors in 8 x 8 tiles 0.2 thick with 0.1
joints, or boards. The slab's beam grid runs over the column heads.

**Seats:** about 1,060, inside the per-piece figures (tea house 298, wind bar 225, wind lounge 150, reading room 114,
gallery 60, garden 52, concourse 48, arrival lounge 40, transit 28, axis 16, open floor 12, the block's margin 16: 7 benches, 2 seats each, and the concierge's 2 stools).

## 6. Part estimate and my share

- **84,000 parts** (the table's sum, 84,014), plus a 10 percent allowance for joints and trims found in building:
  **ask 92,400**.
- How: each row is a count of pieces times the restaurant's measured parts per piece (section 3). Pieces with no
  restaurant twin are estimated and marked "about": the bookcase wall, the models, the lockers and shelving, the
  garden's planting (the crate's planting constructors set the real figure), the wind mobile, the post lantern.
- Density: 368 parts per 1,000 square studs over the whole hall, routes and the reserved block included, against the
  restaurant's 477; the large zones run from 258 (garden court), 354 (wind lounge) and 423 (gallery) to 532 (reading
  room), 589 (wind bar) and 668 (tea house).
- **Share:** 92,400 is 26.3 percent of the 351,449 between the place's 398,551 (after brief 66's turn 1) and the 750,000 cap. Item 36 gives the
  five fit-out floors about 290,000 together.

## 7. Lights

About **775 Light instances, 60 shadowed**. The rafts', coves', vitrines' and planters' light is hidden, as README
section 9 asks; the lanterns, post lanterns, lamps and pendants are visible fittings (accepted, item 36). All take
their values from existing Kit.Light entries through `GameLight`'s `kit:<kind>`. The hall's glass is dark `TowerGlass`
and the user's capture showed "a dark ground hall" (item 30), so the hall carries its own light on every route and in
every zone.

| Source | Count | Class |
|---|---|---|
| Raft downlights (40 rafts, 6 each; `RaftDown`) | 240 | SurfaceLight |
| Raft fill (1 under each raft; `Soffit`, the restaurant's fill kind) | 40 | SurfaceLight |
| Route post lanterns (cross aisles 38, links 8, stadium walk 6, Below walk 4, service walk 6, landing walk 4 on its west edge; `Lantern`; the portal's route is lit by the axis's hanji lanterns) | 66 | PointLight |
| Hanji lanterns (12 on the axis, 80 hanging; `Lantern`) | 92 | PointLight |
| Column ring downlights at +48 (4 a column; `Soffit`, facing down) | 48 | SurfaceLight |
| Coves (glass line 24, bars 6) | 30 | SurfaceLight |
| Vitrines 66, scroll picture lights 30, models 6 | 102 | SurfaceLight, SpotLight |
| Lamps (33 seating groups, 12 wing-chair pairs, 32 in the reading room) | 77 | PointLight |
| Booth lamps 7, bar pendants 12 | 19 | PointLight |
| Garden: seokdeung 20, planter and bamboo spots 30 | 50 | PointLight, SpotLight |
| Desk washes 6, restroom downlights 4 | 10 | SpotLight, SurfaceLight |

The 40 rafts: tea house 8, wind lounge 8, wind bar 6, gallery 5, reading room 4, arrival lounge 3, concourse 2,
transit 1, cloakroom 1, and 2 in the reserved block's margin (the concierge, the east waiting group). The 60 shadowed lights are
raft downlights: the margin's two rafts (12), the four counter rafts of the tea house and the wind bar (24) and four
of the gallery's (24); the rest cast none (the restaurant's rule for small accents; the lanterns as
`Kit.Light.Lantern` has it). No light hangs from the 88 slab to light the floor: a Roblox light's range tops out at
60; the column rings at +48 (`Soffit`, Range 52) reach it. This is 3.4 lights per 1,000 square studs against the
restaurant's 4.0.

Placement: a post lantern stands 2 outside its route's edge at 24 centres, shifted along the route wherever that spot
is within 6 of a column, inside another route, a keep-out (the landing, the shell) or a piece's clear space (the
concierge's guests' 6); the landing walk's stand on its west edge only, at x -44 in the west strip, clear of the
concierge's 24-long guest space. The other fittings take the kind of their restaurant counterpart.
Coverage is not proven on paper: `RaftDown` (Range 25) only just reaches the floor from +24, as in the restaurant,
where the `Soffit` fill does the rest; here the raft fills, the column rings and the lanterns stand in for it. If the
built hall still reads dark, a brighter tower-hall fill is a new light value, which is the user's to allow (section 11
question 5).

## 8. Departures and additions against the accepted study

**The user's answer (item 36): "Accept all"** for items 1 to 6 below, and "Allow them" for the finishes with the
tower hanji glow only as framed paper (item 7's proposal). They are recorded here as accepted.

The study draws the hall as an empty glass prism under the collar slab: nothing I plan moves, reshapes or removes a
study piece. Everything is an addition (item 20: "whatever necessary detail improvements are required for the game").
Those a player sees from outside through the collar glass, each with one proposed answer:

1. **Twelve columns inside the hall** (structure the study doesn't draw). Proposed: build them; a 560 x 430 hall under
   a megatall reads unbuilt without them, and the restaurant's own floors are ordered by its mega-columns.
2. **Rafts, lanterns and the wind mobile in the 88-high volume**, visible from the street. Proposed: build them.
3. **A bar in a public lobby** (the Wind bar). Proposed: build it; MOONLIGHT is 18+ and it is furniture only (no
   serving runtime in this brief).
4. **Raised oak platforms and 0.2 tile fields on b6's floor** (the study's floor is flat paving). Proposed: build them
   as separate elements standing on the floor; the floor itself is unchanged.

5. **Visible light fittings** (README section 9: all architectural light is hidden, and the visible fixtures are a
   short named list). The hall adds 62 post lanterns on the routes, 12 standing and 80 hanging hanji lanterns, lamps
   and pendants. Proposed: accept them as the towers' named fittings; the hanji lantern, the seokdeung, the brass lamps
   and the pendants have the restaurant's precedent, and the post lantern is the one new fitting. If refused, the
   route light moves into floor coves along each route's edges.

6. **Round pieces** (README section 8: orthogonal on one grid, curves only for signature elements). Everything is
   square and on the 4-stud grid, the garden's beds and pool included, except the wind bar's 7 horseshoe booths, its round
   high-tops and stools, and the columns. Proposed: accept them as the bar's signature, as the restaurant's own bar lounge has
   the horseshoe booth; if refused, square U booths and square stools.

7. **Lit paper** (README section 1: no neon, and Glow is recessed only). The hanji panels and the lanterns' paper
   use `TowerHanji`, the towers' own lit-paper entry (Neon, as the towers' lit rooms and screens already are), always
   as a sheet inside a frame; the house's `Hanji` and `LanternPaper` are `Kit.Finish` entries a row can't name.
   Proposed: accept `TowerHanji` for them; if refused, the paper is OatmealLinen with the light inside.

Not a departure, but needing the director: **signs**. `seoul-core` already writes signs (`rows/writer.rs` `sign`)
and `SeoulRows.luau` reads them into SurfaceGuis; the gap is that `seoul-facades`' `GameOut` carries only rows and
lights. b6 has agreed to add a signs list to `GameOut` and its page wiring in the fit-out skeleton; every sign below
"needs the skeleton's sign support". Each plate is one row of text with margin and padding from `Kit.Display`, nothing
touching an edge, and no middle dot.

| Sign | Count | Plate (w x h) | Where | Text |
|---|---|---|---|---|
| Wordmark | 3 | 12 x 3; 20 x 4 at the concierge | the threshold screen facing the portal; the core shell's south lining toward the south cross aisle; the concierge's back wall facing the core door, the first thing a spawning player reads | 바람 GUST (the tower's name in `SeoulPlanTowers.luau`) at the threshold and on the shell, 달빛 MOONLIGHT at the concierge |
| Zone names | 10 | 8 x 2 | at each zone's edge on its route side, on a screen, wall or counter front, 6.5 up | 안내 CONCIERGE, 라운지 LOUNGE, 서재 READING ROOM, 정원 GARDEN, 다실 TEA HOUSE, 갤러리 GALLERY, 바 BAR, 물품 보관소 CLOAKROOM, 매표 TICKETS, 한마당 안내 HANMADANG DESK |
| Way-finding | 10 | 8 x 2 | the core shell's lining, the 6 totems | 승강기 LIFTS (3), 한마당 HANMADANG (3), 출구 STREET EXIT (2), 지하 BELOW (2) |
| Exit signs | 4 | the house's exit sign | inside the portal (2), inside the stadium door (2), clear of b6's and b7's frames | 비상구 EXIT |
| Heads | 2 | 6 x 2 | the cloakroom room's north wall, facing the service lift's landing; the Transit zone's north totem, facing the Below stair's arrival edge | 화물 승강기 SERVICE LIFT, 계단 STAIRS |
| Restrooms | 2 | 6 x 2 | beside each restroom door | 화장실 RESTROOMS |
| Zone names, second entrances | 6 | 8 x 2 | the wind lounge, tea house, reading room, gallery, garden court and wind bar each have a second plate where the other cross aisle or link meets them | as the zone's name |
| Way-finding, route crossings | 5 | 8 x 2 | on a totem at the portal route's meeting with the south cross aisle, each link's two ends counted once, and the stadium walk's foot | 승강기 LIFTS, 한마당 HANMADANG, 출구 STREET EXIT (one row each, stacked plates) |
| Staff doors | 3 | 4 x 1.5 | the two pantry doors, the cloakroom room's door | 직원 전용 STAFF ONLY |

## 9. Boundaries

- **b6:** I build nothing in `Gust.Lobby`, `LiftLobby` or `Heads`, cut nothing of its glass, floor, core or portal, and
  add no row to an existing element. My rows go in new `fitout` elements
  (b6's seam: `seoul.towers.facade.towers.Gust.fitout.<stop>.<zone>.0`; model paths below). b6 owns `src/game/fitout/pieces` (the shared
  parametric constructors); my piece list for it is section 10.
- **b7:** its accepted items don't enter the hall (windows, rooms behind glass, pier chamfers, the park). Its plan's
  T1 (`b7-detail-plan.md`: the entrance portal's frame, threshold and lit head, 24 parts a street entrance) is b7's;
  my threshold zone starts 2 inside the glass and holds no frame, sill or head. I take the hall's inside (the floor
  cove and trough planters along the glass) and leave the glass, its frames and everything outside it to b7. The
  written seam with b7 comes before any implementer starts.
- **Planting:** the garden court uses the crate's planting constructors (`src/game/planting/`), which b7 is changing
  in the same period (pines, bamboo culms in `shapes.rs`); I build the garden after b7's planting lands and take its
  shapes, adding none of my own.
- **gust-sky:** owns the move plan (brief 66) that brings MOONLIGHT's elevator hall, six lifts and spawn into this
  hall; its seam (the box, the landing, the 12-wide routes from it, the wordmark and concierge mine) is section 4's
  reserved block.
- **Below (the heads):** the stair, its guard, the service shaft and its landing stay clear and untouched.
- **The reserved block (b6 and the move):** the elevator hall's box, its landing and the spawn are the move's; the
  core shell round the box, to the 88 slab, is b6's. I build nothing inside the box, the shell or the landing, nor on
  the shell's door face. The margin round them is mine (section 4's "The block's layout"), as my own elements
  standing proud of the shell's north, east and south faces (b6 agreed the lining, 2026-11-12). The rects are the
  move's and b6's design values; my package reads the shell's and the landing's boxes from b6's rows at build time and
  places the margin relative to them, so a confirmed value moves the margin with it.
- **Model paths (b6, 2026-11-12):** Fitout models go flat in the tower's container, named `Fitout-<Stop>-<zone>`
  (for example `Gust.Fitout-Lobby-3`), from the skeleton's one naming function; ids stay
  `fitout.<stop>.<zone>.<n>`.
- **Kit:** no new value. The rule: a tower entry wherever one exists, so the hall is one concrete, one oak and one
  metal family: Kit.SeoulTowers (TowerConcrete for columns, kerbs and stone walls; TowerOak for every slat, raft,
  platform, counter and frame; TowerSteel and TowerAccentMetalGust for metal; TowerHanji, TowerWarm, TowerPave,
  TowerRail, TowerGuardGlass, TowerWater, the planting entries). House Palette entries only where the towers have none:
  BlackStone (desk and counter tops, wainscots, plinths), Glow (hidden light panels) and the fabrics; Walnut only in
  the lift forecourt's benches and consoles, matching b6's LiftLobby beside them. A row names these as `P:` keys (the fabrics are OatmealLinen, CharcoalWool and
  CognacLeather); `Kit.Finish` entries are not reachable from a row, so none is used. Tower-only entries for any of
  them would be a Kit change for the director (section 11 question 3).

## 10. Files I'd add, and the piece list for b6

Mine (after b6's skeleton lands the `Fitout` kind and the stub):
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs`: the entry; reserves the keep-outs first (routes, the reserved block,
  heads, landing, door swings, columns' 6), then lays each zone as its own element.
  Its `hall_via` (b6's skeleton: waypoints between the street entrance and the lift hall's mouth) is one waypoint,
  (-36, 0) on the landing walk; b6 moves the walk's end from its retired lobby mouth to the core door's landing (b6,
  2026-11-12: "Your `hall_via` walk ends at the core door's landing instead of today's lobby mouth").
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby/`: `layout.rs` (zones, routes and keep-outs as data read from
  b6's rows), one file per zone (`threshold`, `axis`, `arrival`, `concierge`, `forecourt`, `lounge`, `reading`,
  `garden`, `tea_house`, `gallery`, `bar`, `concourse`, `ledges`, `open_floor`, `margin`, `structure`, `ceiling`, `floor`, `signs`, `transit`, `cloakroom`, `restrooms`, `route_lights`), `model.rs`
  (the towers model).
- `tools/rs/seoul-facades/tests/fitout_gust_lobby.rs`: every route reached at 12 and every seat, counter and zone at 6
  by the crate's walk flood (`game::ground::check::walk`), and nothing inside a keep-out: README section 4's standard,
  no other threshold.
- Docs at the turn: README section 33.4 (the hall's fit-out), `docs/builders/gust-lobby.md`.

Asked of b6's shared `pieces` (parametric, finishes passed in, each ported from the house constructor named in
section 3): sofa, armchair, wing chair, club lounge chair, dining chair, counter stool, round bar stool, A7 low table,
side table, cafe table, long table, standing table, hall bench, horseshoe booth, bar counter, back bar, desk, console
with jar, rug, raised platform, slat screen, bookcase wall, freestanding wall, vitrine, hanging scroll, plinth, planter
with tree, bamboo planter, trough planter, seokdeung, hanji lantern (standing and hanging), table and floor lamp,
pendant, post lantern, raft with hangers, cove, downlight, ceiling service group, round column, tile field, sign plate,
lined wall with skirting, door with frame and hardware, coat rack, kiosk, bin, restroom fittings (basin, stall, mirror).

## 11. Open questions for the director

1. Section 8's seven items: answered (item 36).
2. The reserved block: laid out from gust-sky's and b6's design values (section 4); the core door's side (-x) and
   the shell's outer rect are confirmed by b6 (2026-11-12); the box's values by the Opus gust-sky's design pass. The stadium door's
   x is b6's 30.1 value.
3. House Palette entries in a tower hall: answered, "Allow them" (item 36).
4. Korean identity (README section 1: abstracted, no literal motifs): the hall follows the restaurant's own precedent
   (its Hall has hanji lanterns and seokdeung); the garden is stone, maple, bamboo and water, and its tea shelter is a
   plain oak frame with a flat slat roof, no tiled roof or ornament.
5. A brighter fill light for the tower halls, if the built hall reads dark: a new light value through b6's tower
   tables, with the user's yes (Lighting is frozen). Not asked for now.

## Judge log

- Round 1 (Sonnet judge, on ba8c8c7d7): 0 blockers, 4 visible, 12 minor. All fixed in the next commit: the core
  redrawn flush with the mouth (V1); the Below and service walks, the Transit and Cloakroom zones (V2); tiles 0.2
  thick (V3); route post lanterns, 6 downlights a raft, 60 shadowed (V4); the render redrawn to the stated counts, tea
  house 19 tables, for the principal pieces (M1); rafts 19 and lamps 24 reconciled (M2); "side faces" (M3); density 180 (M4); b7's T1 named (M5);
  planting dependency and the SkyFloor's z (M6); threshold 2 inside the glass (M7); `P:` fabric keys (M8); doors,
  skirting and zone floor fields added (M9); "counts per zone" dropped (M10); platform rise 1 (M11); the identity
  stance stated (M12).
- Round 2 (Sonnet judge, on 08c7e736a): 0 blockers, 4 visible, 8 minor. All fixed in the next commit: signs
  re-addressed to b6's `GameOut` (V1); visible fittings listed as section 8 item 5 (V2); the core lining added (V3);
  the finish rule, one concrete, one oak, one metal family, and question 3 widened (V4); 54 shadowed (M1); the 24-wide
  fields stated (M2); route tiles recomputed, 498 (M3); 817 (M4); 373 Seats (M5); ledges against the glass with the
  cove and troughs between them (M6); render labels (M7); the cloakroom counter's side (M8).
- Round 3 (Sonnet judge, on c15f937cc): 0 blockers, 1 visible, 6 minor. All fixed in the next commit: post lanterns
  on the Below and service walks, 78 and 398 (V1); the lift spur named as a route and keep-out (M1); ledge gaps (M2);
  south and north cross aisles named (M3); the shaft cut at the glass (M4); the landing's corner in the keep-out (M5);
  beds and pool squared, the bar's round pieces listed as section 8 item 6 (M6). Also added from b6's answers: the
  sign schedule, and b6's agreement on the signs list and on the core lining (north, east and south faces mine).
- Round 4 (Sonnet judge, on dfa13428a): 0 blockers, 2 visible, 5 minor. All fixed in the next commit: the wordmark
  is 바람 GUST (V1); the gallery's scroll walls and a bar group redrawn 6 clear of the columns (V2); the density range
  by zone (M1); the shadowed 54 are raft lights only (M2); the garden drawn with its 12 maples, 8 benches and 8
  seokdeung (M3); staff doors closed and static, restroom doors open (M4); restrooms and bins added (M5).
- Round 5 (Sonnet judge, on 82f7f6c42; the last round allowed): 0 blockers, 2 visible, 4 minor. Fixed in the next
  commit, not judged again: a props row, 304 (V1); each light row's Kit kind named, 19 raft fills added, the coverage
  limit stated and a brighter fill left as question 5 (V2); rafts in bays clear of the columns (M3); `TowerHanji`'s
  Neon listed as section 8 item 7 (M4); the post lanterns' placement rule (M5); the render marked a schematic (M6:
  it draws zones, routes and principal pieces, not every counted piece).

### Step 2 (the denser layout, item 36)

- The revision: zones run to the glass, each route is one 12-wide walk, the block round the tower's axis is reserved
  for MOONLIGHT's elevator hall (brief 66). The render is redrawn.
- One judge round (Sonnet, on 8c410898d): 0 blockers, 4 visible, 12 minor. All fixed in the next commit, not judged
  again: 6 clear round the restrooms (V1); section 8's counts brought to step 2 (V2); sections 2 and 9 rewritten for
  brief 66 and the block's ownership stated from gust-sky's seam (V3); the sign schedule completed to 45 (V4); history
  phrases removed (M1); the bar's chair group at 140 (M2); the Routes row's sum (M3); an east link beside the block
  (M4); seating 8 inside the glass and clear of the ledge stools, the ledge counters drawn (M5); the arrival lounge 6
  from the channel (M6); the bar's counters inside the glass, both drawn (M7); the shaft drawn cut at the glass (M8);
  the garden drawn with its tree kinds and shelters, the box labelled (M9); column lights as `Soffit` ring downlights
  (M10); the open floor named (M11); the box on the axis, the block the space between the walks (M12). The counts
  changed with the margins: 83,652 parts (ask 92,000), about 770 lights, about 1,050 Seats, 45 signs.

### Step 3 (the elevator hall's keep-outs, brief 66 answer 14 call 3)

- The revision: the reserved block laid out round MOONLIGHT's G elevator hall from gust-sky's and b6's values (the box,
  b6's shell, the landing, the spawn), the landing walk through the block in line with the portal's route, and the
  margin's pieces placed.
- One judge round (Sonnet, on 1da4bf189): 0 blockers, 5 visible, 5 minor. All fixed in the next commit: pieces 6 clear
  of the walk and the landing's open sides (V1); the east waiting group under its own raft (V2); `hall_via` one
  waypoint, b6 moving the walk's end to the landing (V3); the margin recounted, 1,910 (V4); the landing walk's 4 post
  lanterns and 1,008 square studs of tiles counted (V5); the wordmark rows matched to the layout (M6); the door side and
  shell confirmed by b6 in both places (M7); section 2's superseded core replaced by the shell's values (M8); the post
  lanterns' shift rule covers keep-outs and the concierge (M9); the 달빛 MOONLIGHT wordmark 20 x 4 at 9 to 13 up (M10).
  Totals: 84,014 parts (ask 92,400, 26.3 percent of the headroom), about 775 lights, about 1,060 Seats, 45 signs.
  Then, from the render's check: the landing flanks are 4 bamboo troughs and no seating (the flank strip is 4 deep once
  seating stands 6 off the walk), 7 benches in the margin.
