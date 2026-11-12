# gust-lobby: GUST's ground hall fit-out, step 1 plan (brief 64 items 32 and 33)

Builder gust-lobby, 2026-11-12. Survey and plan only; no code. The render: `ground-hall-plan.svg` (and its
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
- 30.3: the LiftLobby turns to the tower's frame about its own centre (stays at local 0, 0), mouth along local x "on
  the side it opens today" (I draw local -x; sign to be confirmed). Its box is 23.5 along x, so the mouth is at
  x -11.75. A core stands behind and round it from the floor to the 88 slab; I draw it provisionally at x -11.75 to 40,
  z -24 to 24, flush with the mouth's face and never in front of it, so the mouth, its `LiftHallZone` and b6's stand
  point (6 in front of the mouth) are open floor.
- 30.1: a stone infill between the joint block and the junction-bay glass, a passage floor at 0, and a framed glass
  door at least 12 wide in the junction-bay glass (I draw x -6 to 18; b6: "a reasonable provisional"; the design is
  with the user). The portal's glass is cut.
- 30.2 (ground gaps outside the hall) is Site's (b5), not the hall's.

Everything I place keys to four b6 values (the mouth's side, the core's box, the stadium door's x, the portal), read
from b6's rows at build time, never copied as numbers.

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

## 4. Programme

A megatall's public ground hall for adults in 2100 Seoul: arrive from the street, be met, wait, drink, read, look,
walk on to the lifts or to Hanmadang. Quiet future (README section 1): no neon, hidden light, Korean identity by
proportion and material. GUST's signature metal (titanium, item 19) is the hall's one accent. The 88-high volume is
kept as the tower's scale; oak rafts hung at +24 over each zone give the rooms their human height, as the restaurant's
rafts do under its 48-high soffit.

Zones (local x, z; the render shows them):

| Zone | Rect | What it is |
|---|---|---|
| Threshold | x -76 to 6, z -213 to -200 (2 clear of the glass panel) | Inside the portal: two slat screens, planters, the GUST wordmark, a floor mat inlay |
| Arrival axis | x -70 to -2, z -200 to -64 | On the portal's axis; a 24-wide tile field (x -48 to -24) runs from the portal past both cross aisles to z 48 with the 12-wide primary route down its middle (x -42 to -30); a reflecting channel each side, hanji lanterns, tree planters and benches outside the channels, the titanium wind mobile overhead |
| Arrival lounge | x 4 to 54, z -176 to -80 | 4 seating groups under a raft, for people being met |
| Concierge | x -12 to 46, z -52 to -24 | A 48-long dark stone desk (x -8 to 40, z -40 to -34) facing the street, 8 clear behind it to an oak-slat and backlit hanji wall standing 2 deep on the core's south face |
| Lift forecourt | x -64 to -12, z -24 to 24 | In front of the lift mouth: benches, consoles with jars, bamboo planters, a raft |
| Wind lounge | x -236 to -76, z -180 to -70 | 12 seating groups, 9 of them on 2 raised oak platforms, planters and slat screens between |
| Reading room | x -236 to -76, z -40 to 30 | Bookcase walls, 3 long tables with chairs, wing chairs with lamps |
| Garden court | x -236 to -112, z 55 to 180 | Indoor Korean garden: coursed stone beds, maples, bamboo, pines, a pool, stepping stones, an oak deck with benches, seokdeung |
| Tea house | x 60 to 236, z -180 to -70 | A reeded counter with back bar, 19 tables with 76 chairs, service stations, a walled pantry with a door |
| Gallery | x 60 to 236, z -40 to 30 | A scale model of the three towers and the stadium on a stone plinth, vitrines, hanging scrolls on freestanding walls |
| Wind bar (18+) | x 112 to 236, z 55 to 180 | A cocktail bar with back bar and stools, 4 horseshoe booths, 6 lounge-chair groups, a walled pantry with a door |
| Stadium concourse | x 24 to 82, z 55 to 176 | Beside the walk to the stadium door: an event desk, lockers, benches, standing tables |
| Transit | x -28 to -10, z 62 to 130 | Between the Below walk and the stadium walk: ticket kiosks, benches, directory totems, planters, a raft |
| Cloakroom | x -68 to -52, z 62 to 150 | Between the service-lift walk and the Below walk: a counter across its south end fronting the north cross aisle (its queue stands on the 14 between the aisle and the counter), and behind it a walled room with a door, coat racks and shelves |
| Restrooms | x 70 to 126, z -204 to -188 | South of the tea house, 8 from it and 11 inside the street glass: a lined block of two rooms, their doors on its west and east ends, basins, stalls and mirrors inside |
| Window ledges | x 275 to 279 and -279 to -275 | 4 oak counters, each 58 long, standing against each side glass face (x = 280 and -280, 301 long; the glass panel's inner face at 279.5), stools on the hall side; the floor cove and the trough planters stand on the same line in the three 16-long gaps between the counters and the 10 at each end toward the chamfers |
| Core lining | the core's north and east faces | A stone wainscot with oak slats over it to +24 under a cap, hanji panels and way-finding plates, standing 2 proud of b6's core (the south face is the concierge wall, the west face the mouth) |
| Structure and ceiling | whole hall | 12 round concrete columns; a beam grid on the slab; rafts; hanging lanterns |

**Routes** (README section 4; every one 12 clear, on a tile field): the street portal north along x -42 to -30 to the
lift forecourt and on to the north cross aisle; the lift spur (x -30 to -12, z -6 to 6) from that route across the
forecourt to the lift mouth and b6's stand point, the forecourt's benches, consoles and planters standing north and
south of it; the stadium door south along x 0 to 12 (the middle of a 24-wide tile field, x -6 to 18) to the north cross aisle; the south
cross aisle (z -64 to -52) and the north cross aisle (z 36 to 48), both east-west; a north-south aisle inside each side glass face (x 250 to 262
and -262 to -250); the Below walk (x -46 to -34, z 48 to 138) from the north cross aisle to the stair's arrival edge;
the service walk (x -86 to -74, z 48 to 190) from the north cross aisle to the service lift's landing, with the
open floor between the walk and the landing's west corner part of the keep-out. Aisles between furniture groups are at least 6, and every piece stands at least 6 from a column.
Kept clear: the lift mouth and its `LiftHallZone`, the Below stair's opening and its unguarded arrival edge, the
service lift's landing, b6's walks (`hall.rs` WALK_CORE, WALK_LIFT), the stadium door's leaves. The pantries' and
the cloakroom room's doors are closed staff doors with static leaves (no Gates row, no swing, not a target); the
restrooms' two doors stand open against their jambs, so the rooms are reached at 6. Seating groups float;
only the ledges, the bars' back bars, the bookcases and the concierge wall stand on a wall or are walls. Level changes
use 1-stud risers (README section 2): each lounge platform is 1 high with one riser, a step 12 wide on two sides, and
its groups stand 6 apart on it. The floor between the stair, the shaft and the garden (x -112 to -86, z 48 to 197, and
the strip north of z 150) stays open paving with planters: it is the heads' landing space and the garden's edge.

## 5. What gets built, by kind

| Kind | Restaurant counterpart | Where | Parts |
|---|---|---|---|
| Threshold: 2 slat screens, 4 planters, wordmark plate, mat inlay (inside the glass; the portal's frame, sill and lit head are b7's T1) | `Fitout.slatScreen`, `Fitout.planter`, `Fitout.wordmark`, Architecture's mat | Threshold | 250 |
| Arrival axis: 2 channels with kerbs and cubes, 12 hanji lanterns, 12 tree planters, 8 benches | Hall's channels, `Hall.lantern`, `Fitout.planter`, `hallBench` | Axis | 710 |
| Arrival lounge: 4 groups (sofa, 2 armchairs, A7 table, rug, lamp, side table: 161 each), raft | `Hall.waitingLounge`, `Fitout.rug`, `Raft.raft` | Arrival lounge | 794 |
| Concierge: desk with kick, brass-line counterpart in titanium, 3 stations of desk props, slat and wainscot wall, 3 hanji panels, 3 stools, 2 planters, raft | `hostDesk` and HostDeskTop, `Core` cladWall and hanjiPanel | Concierge | 900 |
| Lift forecourt: 4 benches, 2 consoles with jars, 4 bamboo planters, 2 hanji panels, raft | `Circulation` hallBench, hallConsole, bamboo | Forecourt | 350 |
| Wind lounge: 12 groups (161), 2 platforms with nosings and steps, 16 planters, 10 slat screens, 4 rafts | `Hall.waitingLounge`, the floor-seating platform, `Fitout.planter`, `slatScreen` | Wind lounge | 3,172 |
| Reading room: 6 bookcase walls with books (about 120 each), 3 long tables (30) with 8 chairs each, 8 wing chairs (31), 8 lamps, 4 rugs, 2 rafts | UMBRA's bookcases, `Furniture.chair`, the nook's wing chairs, `Fitout.lamp` | Reading room | 2,670 |
| Garden court: coursed stone bed walls, paving tiles, 12 maples, 10 bamboo groups, 4 pines, rocks, pool, stepping stones, moss, deck, 8 benches, 8 seokdeung, an oak-frame tea shelter | floor 181's garden construction, `Hall` seokdeung and planters, the portal's cabana frame | Garden court | 2,620 |
| Tea house: counter, back bar and kit (265), 8 stools, 19 tables each with 4 chairs (212 a table), 2 rafts (180), 8 planters, 8 screens, 2 service stations (60), a pantry (lined walls with skirting and crown, a door with frame and hardware: 97) | `Hall.coffeeBar`, `Fitout.backBar`, `Furniture.chair`, the service stations, `Architecture` panelled and hardware, `Walls.door` | Tea house | 5,470 |
| Gallery: the towers model (about 450), 16 vitrines with exhibits, 10 scroll walls, 10 benches, 6 plinth pieces, 3 rafts | `Circulation` hallVitrine, `hangingScroll`, vase plinths | Gallery | 2,310 |
| Wind bar: bar counter, 2 back bars, kit, 14 round stools (40), 4 horseshoe booths (398), 6 groups of 4 lounge chairs round a low table (124), 6 rugs, 4 pendants, 2 rafts (180), a pantry as the tea house's (97) | `Fitout.barCounter`, `backBar`, `horseshoe`, `loungeChair`, `chandelier`, `Walls.door` | Wind bar | 3,826 |
| Stadium concourse: event desk with props, locker wall, kiosk, 8 benches, 6 standing tables, 10 rails, 4 directory totems, 6 planters, raft | `hostDesk`, `Fitout.standingTable`, `hallBench` | Concourse | 1,100 |
| Transit: 4 ticket kiosks (25), 4 benches, 2 totems, 6 bamboo planters, raft | `hallBench`, `Circulation` bamboo, the POS screens | Transit | 490 |
| Cloakroom: counter with kick and top, a room of lined walls with skirting, a door with frame and hardware, 6 coat racks, shelves, raft | `hostDesk`, the rooms' coat racks, `Architecture` panelled, `Walls.door` | Cloakroom | 380 |
| Route lights: 78 slim titanium post lanterns (about 8 parts each) at 24 centres along the cross aisles, side aisles, stadium walk, Below walk and service walk | `Hall.lantern`, seokdeung | Routes | 624 |
| Core lining: about 100 studs of wainscot and slats at 1.4 a stud, a cap, 4 hanji panels, plates (to be agreed with b6, whose core it stands on) | `Core` cladWall, hanjiPanel | Core north and east | 170 |
| Restrooms: the block's lined outer walls with skirting (about 144 studs at 1.4), two rooms' fittings (the restaurant's block is 159), 2 doors with frames and hardware | Main's Restrooms, `Architecture` panelled, `Walls.door` | Restrooms | 420 |
| Props: a tea setting on each of the 19 tea tables (pot, 4 cups, tray: about 10), ware on the bar's 6 low tables (6) and 4 booth tables (12), books on the 3 reading tables (10) | `Props.luau` (tableware, bar ware, books) | Tea house, wind bar, reading room | 304 |
| Bins: 16 along the routes (about 4 parts each) | `Kit.Detail`'s bin | Routes | 64 |
| Window ledges: 8 oak counters with foot rails, 48 stools; a floor cove along the glass; 30 trough planters | the hall's window ledges and `Furniture.stool`, `Fitout.cove` | Both side faces | 2,490 |
| Columns: 12 round, 16 across, 0 to 88, in 2-stud board-formed bands with a titanium ring at base and capital | the mega-columns (README section 3) | x -192, -96, 96, 192 by z -125, 0, 118 | 552 |
| Ceiling: a downstand beam grid on the slab, 40 hanging hanji lanterns, the wind mobile (120 titanium plates on rods over the axis), ceiling services, 48 column uplight fittings | main-floor soffit and services, `Hall.lantern`, `Fitout.ceilingService` | Whole hall | 1,540 |
| Floor finish and joints: 8 x 8 stone tiles 0.2 thick (over the crate's 0.135 minimum) with 0.1 joints over the route fields (31,872 square studs: 498 tiles, and about 60 border strips) and over each furnished zone's floor off its platforms, rugs and beds (1,235) | `Surfaces.tileField`, `Surfaces.boards` on the platforms | Routes and zones | 1,793 |
| Signs: 32 plates (the schedule in section 8) | `Fitout.wordmark`, `Circulation` sign, directory, exitSign | Throughout | 64 |
| **Total** | | | **33,063** |

Construction detail in every zone, as in the restaurant: each platform has a nosing, kick and step; each counter a
kick, top, foot rail and reeded front; each wall piece a wainscot, slats and a backing; each raft slat caps, fascias,
hangers and turnbuckles; each planter walls, lip, kick and soil; each column bands and rings; each raft area built in bays that stop 6 short
of the columns standing in it (hangers included), the slab's beam grid running over the column heads; each freestanding wall, bookcase and room a
skirting or wainscot; each of the three rooms (two pantries, the cloakroom) a door with frame, pulls and plates.

**Seats:** every sofa, armchair, chair, stool, booth and bench carries Seats (the row's `seat` flag), inside the
per-piece figures: 373 in all (16 seating groups 64, reading room 32, tea house 84, wind bar 58, ledge stools 48,
42 benches 84, the concierge's stools 3).

## 6. Part estimate and my share

- **33,100 parts** (the table's sum, 33,063), plus a 10 percent allowance for joints and trims found in building: **ask 36,400**.
- How: each row is a count of pieces times the restaurant's measured parts per piece (section 3). Pieces with no
  restaurant twin are estimated and marked "about": the bookcase wall, the towers model, the garden's planting (b6's
  planting constructors set the real figure), the wind mobile.
- Density: 145 parts per 1,000 square studs over the whole hall. By zone it runs from 140 (the lift forecourt) to
  about 550 (the concierge); the large zones are 169 (garden court), 180 (wind lounge) and 283 (tea house). The whole hall is lower than the restaurant's 477 because 12-wide routes and an 88-high open volume are
  what a megatall's public hall is; each zone is furnished at the restaurant's piece detail. Furnishing all 227,307
  square studs at 477 would be about 108,000 parts; I do not propose it, since it would fill the routes with furniture.
- **Share:** 36,400 is 10.3 percent of the 352,509 between the place's 397,491 and the 750,000 cap.

## 7. Lights

About **421 Light instances, 54 shadowed**. The rafts', coves', vitrines' and planters' light is hidden, as README
section 9 asks; the lanterns, post lanterns, lamps and pendants are visible fittings (section 8 item 5). All take their values from
existing Kit.Light entries through `GameLight`'s `kit:<kind>`. The hall's glass is dark `TowerGlass` and the user's capture
showed "a dark ground hall" (item 30), so the hall carries its own light on every route and in every zone.

| Source | Count | Class |
|---|---|---|
| Raft downlights (19 rafts, 6 each; `RaftDown`) | 114 | SurfaceLight |
| Raft fill (1 under each raft; `Soffit`, Range 52, the restaurant's fill kind) | 19 | SurfaceLight |
| Route post lanterns (cross aisles 38, side aisles 24, stadium walk 6, Below walk 4, service walk 6; `Lantern`) | 78 | PointLight |
| Hanji lanterns (12 on the axis, 40 hanging; `Lantern`) | 52 | PointLight |
| Column uplights washing the slab (4 a column; `Soffit`) | 48 | SpotLight |
| Coves (glass line 16, bars 6) | 22 | SurfaceLight |
| Vitrines 16, scroll picture lights 10, towers model 2 | 28 | SurfaceLight, SpotLight |
| Lamps (16 seating groups, 8 wing chairs), booth lamps 4, bar pendants 4 | 32 | PointLight |
| Planter and bamboo spots 12, seokdeung 8, desk washes 4 | 24 | SpotLight, PointLight |
| Restroom downlights (2 a room) | 4 | SurfaceLight |

The 19 rafts: arrival lounge 1, concierge 1, forecourt 1, wind lounge 4, reading room 2, tea house 2, gallery 3, wind
bar 2, concourse 1, transit 1, cloakroom 1. The 54 shadowed lights are the raft downlights over the concierge (6), the
forecourt (6), the arrival lounge (6), the concourse (6), the tea house's counter raft (6), the wind bar's counter
raft (6) and the gallery (18); the lanterns cast none, as `Kit.Light.Lantern` has it; the rest cast none (the restaurant's rule for
small accents and for everything behind fabric). No light hangs from the 88 slab to light the floor: a Roblox light's
range tops out at 60, so the fill comes from the rafts at +24 and the fittings at furniture height, and the column
uplights wash the slab so the volume reads. Over the whole hall this is 1.9 lights per 1,000 square studs against the
restaurant's 4.0; over the furnished zones and routes (about 120,000) it is 3.5.

Placement: a post lantern stands 2 outside its route's edge at 24 centres, and is shifted along the route wherever
that spot is within 6 of a column or inside another route's field. The other fittings take the kind of their
restaurant counterpart (cove, vitrine, scroll light, seokdeung, lamp, pendant, planter spot). Coverage is not proven
on paper: `RaftDown` (Range 25) only just reaches the floor from +24, as in the restaurant, where the `Soffit` fill
does the rest; here the raft fills and the lanterns (Range about 17, pools overlapping at 24 centres) stand in for it.
If the built hall still reads dark, a brighter tower-hall fill is a new light value, which is the user's to allow
(section 11 question 5).

## 8. Departures and additions against the accepted study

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
   short named list). The hall adds post lanterns on the routes, 12 standing and 40 hanging hanji lanterns, lamps
   and pendants (78 post lanterns with the two walks). Proposed: accept them as the towers' named fittings; the hanji lantern, the seokdeung, the brass lamps
   and the pendants have the restaurant's precedent, and the post lantern is the one new fitting. If refused, the
   route light moves into floor coves along each route's edges.

6. **Round pieces** (README section 8: orthogonal on one grid, curves only for signature elements). Everything is
   square and on the 4-stud grid, the garden's beds and pool included, except the wind bar's four horseshoe booths and
   round stools and the columns. Proposed: accept them as the bar's signature, as the restaurant's own bar lounge has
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
| Wordmark | 2 | 12 x 3 | the threshold screen facing the portal; the concierge wall over the desk | 바람 GUST (the tower's name in `SeoulPlanTowers.luau`) |
| Zone names | 9 | 8 x 2 | at each zone's edge on its route side, on a screen, wall or counter front, 6.5 up | 안내 CONCIERGE, 라운지 LOUNGE, 서재 READING ROOM, 정원 GARDEN, 다실 TEA HOUSE, 갤러리 GALLERY, 바 BAR, 물품 보관소 CLOAKROOM, 매표 TICKETS |
| Way-finding | 10 | 8 x 2 | the core lining's north and east faces, the 6 totems | 승강기 LIFTS (3), 한마당 HANMADANG (3), 출구 STREET EXIT (2), 지하 BELOW (2) |
| Exit signs | 4 | the house's exit sign | inside the portal (2), inside the stadium door (2), clear of b6's and b7's frames | 비상구 EXIT |
| Heads | 2 | 6 x 2 | the cloakroom room's north wall, facing the service lift's landing; the Transit zone's north totem, facing the Below stair's arrival edge | 화물 승강기 SERVICE LIFT, 계단 STAIRS |
| Restrooms | 2 | 6 x 2 | beside each restroom door | 화장실 RESTROOMS |
| Staff doors | 3 | 4 x 1.5 | the two pantry doors, the cloakroom room's door | 직원 전용 STAFF ONLY |

## 9. Boundaries

- **b6:** I build nothing in `Gust.Lobby`, `LiftLobby` or `Heads`, cut nothing of its glass, floor, core or portal, and
  add no row to an existing element. My rows go in new `fitout` elements, models at `Gust.Lobby.Fitout.<zone>`
  (b6's seam: `seoul.towers.facade.towers.Gust.fitout.<stop>.<zone>.0`). b6 owns `src/game/fitout/pieces` (the shared
  parametric constructors); my piece list for it is section 10.
- **b7:** its accepted items don't enter the hall (windows, rooms behind glass, pier chamfers, the park). Its plan's
  T1 (`b7-detail-plan.md`: the entrance portal's frame, threshold and lit head, 24 parts a street entrance) is b7's;
  my threshold zone starts 2 inside the glass and holds no frame, sill or head. I take the hall's inside (the floor
  cove and trough planters along the glass) and leave the glass, its frames and everything outside it to b7. The
  written seam with b7 comes before any implementer starts.
- **Planting:** the garden court uses the crate's planting constructors (`src/game/planting/`), which b7 is changing
  in the same period (pines, bamboo culms in `shapes.rs`); I build the garden after b7's planting lands and take its
  shapes, adding none of my own.
- **gust-sky:** no shared stop; we share the lift's two ends only.
- **Below (the heads):** the stair, its guard, the service shaft and its landing stay clear and untouched.
- **b6's core:** b6 builds the core as plain house core walls and has agreed that the lining on its north, east and
  south faces is mine, as my own elements standing proud of it; the lift wall and its directory bay inside the mouth
  stay clear. The mouth's side is provisional until b6's 30.3 implementer reports.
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
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs`: the entry; reserves the keep-outs first (routes, lift mouth,
  heads, landing, door swings, columns' 6), then lays each zone as its own element.
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby/`: `layout.rs` (zones, routes and keep-outs as data read from
  b6's rows), one file per zone (`threshold`, `axis`, `arrival`, `concierge`, `forecourt`, `lounge`, `reading`,
  `garden`, `tea_house`, `gallery`, `bar`, `concourse`, `ledges`, `structure`, `ceiling`, `floor`, `signs`, `transit`, `cloakroom`, `restrooms`, `route_lights`), `model.rs`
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

1. The seven answers in section 8.
2. b6's three numbers (mouth side, core box, stadium door x): the layout is drawn on provisional values and re-keys
   when they land; the render is redrawn then.
3. House Palette entries in a tower hall (BlackStone, Glow, the fabrics, Walnut at the lift forecourt), or tower-only
   entries at palette 01 for them (a Kit change, item 19's rule for shared entries).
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
