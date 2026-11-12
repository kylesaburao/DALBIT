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
(b6, item 30.1). gust-sky has the SkyFloor at 2,000.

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
  about x -62 to -37, z 179 to 202, its landing in front toward -x). No core mass, no reception, seating, sign or
  fitting. No forecourt or bench is in the page.
- **Stadium side:** outside the junction-bay glass, the copied neck roof at 26.7 to 27.7 and the stadium's joint block.
  No passage floor, jamb or door today.

**What b6's item 30 changes here** (b6's messages, 2026-11-12; planning values, numbers to follow from its implementer):
- 30.3: the LiftLobby turns to the tower's frame about its own centre (stays at local 0, 0), mouth along local x "on
  the side it opens today" (I draw local -x; sign to be confirmed). A core stands behind and round it from the floor to
  the 88 slab (I draw a provisional x -20 to 36, z -24 to 24; b6 calls it fair).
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
| Waiting lounge | 180 | 147 | 814 |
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
| Threshold | x -76 to 6, z -215 to -200 | Inside the portal: two slat screens, planters, the GUST wordmark, a floor mat inlay |
| Arrival axis | x -62 to -10, z -200 to -64 | A 24-wide tile field on the portal's axis, a reflecting channel each side, hanji lanterns, the titanium wind mobile overhead |
| Arrival lounge | x -4 to 50, z -176 to -80 | 4 seating groups under a raft, for people being met |
| Concierge | x -14 to 46, z -52 to -24 | A 48-long dark stone desk facing the street, 10 clear behind it to a walnut-slat and backlit hanji wall on the core |
| Lift forecourt | x -64 to -20, z -24 to 24 | In front of the lift mouth: benches, consoles with jars, bamboo planters, a raft |
| Wind lounge | x -236 to -76, z -180 to -70 | 12 seating groups, 9 of them on 2 raised oak platforms, planters and slat screens between |
| Reading room | x -236 to -76, z -40 to 30 | Bookcase walls, 3 long tables with chairs, wing chairs with lamps |
| Garden court | x -236 to -112, z 55 to 180 | Indoor Korean garden: coursed stone beds, maples, bamboo, pines, a pool, stepping stones, an oak deck with benches, seokdeung |
| Tea house | x 60 to 236, z -180 to -70 | A reeded counter with back bar, 20 tables with 80 chairs, a service station |
| Gallery | x 60 to 236, z -40 to 30 | A scale model of the three towers and the stadium on a stone plinth, vitrines, hanging scrolls on freestanding walls |
| Wind bar (18+) | x 112 to 236, z 55 to 180 | A cocktail bar with back bar and stools, 4 horseshoe booths, 6 lounge-chair groups |
| Stadium concourse | x 24 to 82, z 55 to 176 | Beside the walk to the stadium door: an event desk, lockers, benches, standing tables |
| Window ledges | x 272 to 276 and -276 to -272 | 4 walnut counters with stools along each long glass face, looking out |
| Structure and ceiling | whole hall | 12 round concrete columns; a beam grid on the slab; rafts; hanging lanterns |

**Routes** (README section 4; every one 12 clear, on a tile field): the street portal north along x -42 to -30 to the
lift forecourt and on to the north cross aisle; the stadium door south along x 0 to 12 to the north cross aisle; two
east-west cross aisles (z -64 to -52 and z 36 to 48); a north-south aisle inside each long glass face (x 250 to 262
and -262 to -250). Aisles between furniture groups are at least 6, and every piece stands at least 6 from a column.
Kept clear: the lift mouth and its `LiftHallZone`, the Below stair's opening and its unguarded arrival edge, the
service lift's landing, b6's walks (`hall.rs` WALK_CORE, WALK_LIFT), the stadium door's swing. Seating groups float;
only the ledges, the bars' back bars, the bookcases and the concierge wall stand on a wall or are walls.

## 5. What gets built, by kind

| Kind | Restaurant counterpart | Where | Parts |
|---|---|---|---|
| Threshold: 2 slat screens, 4 planters, wordmark plate, mat inlay, door-side trims | `Fitout.slatScreen`, `Fitout.planter`, `Fitout.wordmark`, Architecture's mat | Threshold | 250 |
| Arrival axis: 2 channels with kerbs and cubes, 12 hanji lanterns, 12 tree planters, 8 benches | Hall's channels, `Hall.lantern`, `Fitout.planter`, `hallBench` | Axis | 710 |
| Arrival lounge: 4 groups (sofa, 2 armchairs, A7 table, rug, lamp, side table: 161 each), raft | `Hall.waitingLounge`, `Fitout.rug`, `Raft.raft` | Arrival lounge | 794 |
| Concierge: desk with kick, brass-line counterpart in titanium, 3 stations of desk props, slat and wainscot wall, 3 hanji panels, 3 stools, 2 planters, raft | `hostDesk` and HostDeskTop, `Core` cladWall and hanjiPanel | Concierge | 900 |
| Lift forecourt: 4 benches, 2 consoles with jars, 4 bamboo planters, 2 hanji panels, raft | `Circulation` hallBench, hallConsole, bamboo | Forecourt | 350 |
| Wind lounge: 12 groups (161), 2 platforms with nosings and steps, 16 planters, 10 slat screens, 4 rafts | `Hall.waitingLounge`, the floor-seating platform, `Fitout.planter`, `slatScreen` | Wind lounge | 3,172 |
| Reading room: 6 bookcase walls with books (about 120 each), 3 long tables with 8 chairs each, 8 wing chairs, 8 lamps, 4 rugs, 2 rafts | UMBRA's bookcases, `Furniture.chair`, the nook's wing chairs, `Fitout.lamp` | Reading room | 2,700 |
| Garden court: coursed stone bed walls, paving tiles, 12 maples, 10 bamboo groups, 4 pines, rocks, pool, stepping stones, moss, deck, 8 benches, 8 seokdeung, an oak-frame tea shelter | floor 181's garden construction, `Hall` seokdeung and planters, the portal's cabana frame | Garden court | 2,620 |
| Tea house: counter, back bar, kit, 8 stools, 20 tables each with 4 chairs (212 a table), 2 rafts, 8 planters, 8 screens, 2 service stations | `Hall.coffeeBar`, `Fitout.backBar`, `Furniture.chair`, the service stations | Tea house | 5,585 |
| Gallery: the towers model (about 450), 16 vitrines with exhibits, 10 scroll walls, 10 benches, 6 plinth pieces, 3 rafts | `Circulation` hallVitrine, `hangingScroll`, vase plinths | Gallery | 2,310 |
| Wind bar: bar counter, 2 back bars, kit, 14 round stools (40), 4 horseshoe booths (398), 6 groups of 4 lounge chairs round a low table, 6 rugs, 4 pendants, 2 rafts | `Fitout.barCounter`, `backBar`, `horseshoe`, `loungeChair`, `chandelier` | Wind bar | 3,735 |
| Stadium concourse: event desk with props, locker wall, kiosk, 8 benches, 6 standing tables, 10 rails, 4 directory totems, 6 planters, raft | `hostDesk`, `Fitout.standingTable`, `hallBench` | Concourse | 1,100 |
| Window ledges: 8 counters with foot rails, 48 stools; a floor cove along the glass; 30 trough planters | the hall's window ledges and `Furniture.stool`, `Fitout.cove` | Both long faces | 2,490 |
| Columns: 12 round, 16 across, 0 to 88, in 2-stud board-formed bands with a titanium ring at base and capital | the mega-columns (README section 3) | x -192, -96, 96, 192 by z -125, 0, 118 | 552 |
| Ceiling: a downstand beam grid on the slab, 40 hanging hanji lanterns, the wind mobile (120 titanium plates on rods over the axis), ceiling services, 48 column uplight fittings | main-floor soffit and services, `Hall.lantern`, `Fitout.ceilingService` | Whole hall | 1,540 |
| Floor finish: 8 x 8 stone tiles 0.1 thick over the route fields, border strips | `Surfaces.tileField` | Routes | 551 |
| Signs: about 30 plates (wordmark, zone names, directory totems, lift and stadium way-finding, exit signs) | `Fitout.wordmark`, `Circulation` sign, directory, exitSign | Throughout | 60 |
| **Total** | | | **29,419** |

Construction detail in every zone, as in the restaurant: each platform has a nosing, kick and step; each counter a
kick, top, foot rail and reeded front; each wall piece a wainscot, slats and a backing; each raft slat caps, fascias,
hangers and turnbuckles; each planter walls, lip, kick and soil; each column bands and rings.

## 6. Part estimate and my share

- **29,400 parts** (the table's sum), plus a 10 percent allowance for joints and trims found in building: **ask 32,400**.
- How: each row is a count of pieces times the restaurant's measured parts per piece (section 3). Pieces with no
  restaurant twin are estimated and marked "about": the bookcase wall, the towers model, the garden's planting (b6's
  planting constructors set the real figure), the wind mobile.
- Density: 129 parts per 1,000 square studs over the whole hall; inside the furnished zones 190 (wind lounge) to 290
  (tea house). The whole hall is lower than the restaurant's 477 because 12-wide routes and an 88-high open volume are
  what a megatall's public hall is; each zone is furnished at the restaurant's piece detail. Furnishing all 227,307
  square studs at 477 would be about 108,000 parts; I do not propose it, since it would fill the routes with furniture.
- **Share:** 32,400 is 9.2 percent of the 352,509 between the place's 397,491 and the 750,000 cap.

## 7. Lights

About **266 Light instances, 16 shadowed**, all hidden or in a named fitting (README section 9), values from existing
Kit.Light entries through `GameLight`'s `kit:<kind>`:

| Source | Count | Class |
|---|---|---|
| Raft downlights (16 rafts, 4 each) | 64 | SurfaceLight |
| Hanji lanterns (12 on the axis, 40 hanging) | 52 | PointLight |
| Column uplights washing the slab (4 a column) | 48 | SpotLight |
| Coves (glass line 16, bars 6) | 22 | SurfaceLight |
| Vitrines 16, scroll picture lights 10, towers model 2 | 28 | SurfaceLight, SpotLight |
| Lamps (wing chairs 8, lounges 12), booth lamps 4, bar pendants 4 | 28 | PointLight |
| Planter and bamboo spots 12, seokdeung 8, desk washes 4 | 24 | SpotLight, PointLight |

The 16 shadowed lights are the concierge's, the forecourt's and the axis's key spots; every other light casts none
(the restaurant's rule for small accents). No light hangs from the 88 slab to light the floor: a Roblox light's range
tops out at 60, so the fill comes from the rafts at +24 and the fittings at furniture height. The restaurant has 4.0
lights per 1,000 square studs; this is 1.2.

## 8. Departures and additions against the accepted study

The study draws the hall as an empty glass prism under the collar slab: nothing I plan moves, reshapes or removes a
study piece. Everything is an addition (item 20: "whatever necessary detail improvements are required for the game").
Those a player sees from outside through the collar glass, each with one proposed answer:

1. **Twelve columns inside the hall** (structure the study doesn't draw). Proposed: build them; a 560 x 430 hall under
   a megatall reads unbuilt without them, and the restaurant's own floors are ordered by its mega-columns.
2. **Rafts, lanterns and the wind mobile in the 88-high volume**, visible from the street. Proposed: build them.
3. **A bar in a public lobby** (the Wind bar). Proposed: build it; MOONLIGHT is 18+ and it is furniture only (no
   serving runtime in this brief).
4. **Raised oak platforms and 0.1 tile fields on b6's floor** (the study's floor is flat paving). Proposed: build them
   as separate elements standing on the floor; the floor itself is unchanged.

Not a departure, but needing the director: **signs**. Rows can't carry a SurfaceGui today (b6: a rows change in b5's
`seoul-core` plus the Luau reader). Proposed: b5 adds a sign row and its reader; until then the sign plates are built
blank at their places, and the 60 parts stay in the count.

## 9. Boundaries

- **b6:** I build nothing in `Gust.Lobby`, `LiftLobby` or `Heads`, cut nothing of its glass, floor, core or portal, and
  add no row to an existing element. My rows go in new `fitout` elements, models at `Gust.Lobby.Fitout.<zone>`
  (b6's seam: `seoul.towers.facade.towers.Gust.fitout.<stop>.<zone>.0`). b6 owns `src/game/fitout/pieces` (the shared
  parametric constructors); my piece list for it is section 10.
- **b7:** its accepted items don't enter the hall (windows, rooms behind glass, pier chamfers, the park). Its plan
  mentions "street and hall trim": I take the hall's inside (the floor cove and trough planters along the glass, the
  threshold's trims) and leave the glass, its frames and everything outside it to b7. To be agreed with b7 before any
  implementer starts.
- **gust-sky:** no shared stop; we share the lift's two ends only.
- **Below (the heads):** the stair, its guard, the service shaft and its landing stay clear and untouched.
- **Kit:** no new value. Finishes are existing entries only: Kit.SeoulTowers (TowerConcrete, TowerOak, TowerSteel,
  TowerHanji, TowerWarm, TowerPave, TowerRail, TowerGuardGlass, TowerWater, the planting entries,
  TowerAccentMetalGust) and the house entries the house lobby port already uses (BlackStone, Walnut, Glow, Stainless,
  Concrete) plus the house fabrics (the waiting lounge's Upholstery and MainSeat). If the user wants the towers' lobbies
  in tower-only fabrics, that is a Kit change for the director.

## 10. Files I'd add, and the piece list for b6

Mine (after b6's skeleton lands the `Fitout` kind and the stub):
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs`: the entry; reserves the keep-outs first (routes, lift mouth,
  heads, landing, door swings, columns' 6), then lays each zone as its own element.
- `tools/rs/seoul-facades/src/game/fitout/gust_lobby/`: `layout.rs` (zones, routes and keep-outs as data read from
  b6's rows), one file per zone (`threshold`, `axis`, `arrival`, `concierge`, `forecourt`, `lounge`, `reading`,
  `garden`, `tea_house`, `gallery`, `bar`, `concourse`, `ledges`, `structure`, `ceiling`, `floor`, `signs`), `model.rs`
  (the towers model).
- `tools/rs/seoul-facades/tests/fitout_gust_lobby.rs`: every route reached at 12 and every seat, counter and zone at 6
  by the crate's walk flood (`game::ground::check::walk`); nothing inside a keep-out; counts per zone.
- Docs at the turn: README section 33.4 (the hall's fit-out), `docs/builders/gust-lobby.md`.

Asked of b6's shared `pieces` (parametric, finishes passed in, each ported from the house constructor named in
section 3): sofa, armchair, wing chair, club lounge chair, dining chair, counter stool, round bar stool, A7 low table,
side table, cafe table, long table, standing table, hall bench, horseshoe booth, bar counter, back bar, desk, console
with jar, rug, raised platform, slat screen, bookcase wall, freestanding wall, vitrine, hanging scroll, plinth, planter
with tree, bamboo planter, trough planter, seokdeung, hanji lantern (standing and hanging), table and floor lamp,
pendant, raft with hangers, cove, downlight, ceiling service group, round column, tile field, sign plate.

## 11. Open questions for the director

1. The four answers in section 8, and the signs route.
2. b6's three numbers (mouth side, core box, stadium door x): the layout is drawn on provisional values and re-keys
   when they land; the render is redrawn then.
3. House fabrics in a tower hall, or tower-only fabric entries (a Kit change).

## Judge log

(Filled per round.)
