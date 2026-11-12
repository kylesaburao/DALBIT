# NEEDLE's sky floor (3,010): fit-out plan (brief 64 item 32, needle-sky)

Step 1: survey and plan, no code. The render is `plan.png`, drawn from `footprints.md` (both beside this file).
Nothing here is built until the director releases it.

## 1. The floor as built (survey)

Sources: the crate `tools/rs/seoul-facades` and the committed pages at main 9b74fde3e, a read-only look at
MOONLIGHT (2026-11-12), the study `docs/detail-notes/64/facade-3d.html`.

- **NEEDLE's lift stops:** two, `Lobby` (z 0, needle-lobby's) and `SkyFloor` (z 3,010, storey 226). There is no other
  stop above the street (`SeoulPlanTowers.luau` Lifts rows). `Kit.Lifts.TowerFloors.SkyFloor` names it
  "전망대 / SKY DECK".
- **Frame:** tower axis at plan (2252.067, -200), turn 270. DalbitSeoul's world frame is (plan x, plan z - 2000,
  -plan y), so the floor is at world Y 1,010.
- **The tier:** the crown's first tier, a regular octagon 470 across the flats. The stone course `crown.19.0.0`
  (z 3,000 to 3,010) is solid over the whole octagon and collides: its top is today's floor. The glass
  (`crown.20.0.0`, 8 TowerGlass panes, colliding) has its inner face at apothem 226.5. The head stone starts at
  3,066, so the clear height is 56. 32 concrete piers (12 x 9 x 56) stand at each face's ends and thirds, 0.5 proud
  of the inner glass face. Outside the glass on each face's middle third hangs a lit hanji screen (50.9 wide, z 3,012
  to 3,064) behind a steel lattice. The study draws nothing inside the glass, and the tier has no lit rooms.
- **The stop:** the 37-part house `LiftLobby` alone (model `Needle.SkyFloor.LiftLobby`, element
  `towers.Needle.lobby.2.0.0`): plan x 2240.317 to 2263.817, y -215 to -185, z 3,010 to 3,024.5. Two lift doors on
  the wall at x 2254.317; the hall (9.5 deep, 26 wide, 13.5 clear) opens east at x 2263.817. Two SpotLights.
- **So today** a player leaves the lift into an empty stone plate of about 170,300 studs^2 (three restaurant floor
  plates) under a bare soffit 56 up, with no floor finish, ceiling, furniture or light beyond the lobby's.
- **What b6's item 30 changes here:** 30.3 puts a shell of house core walls round this lobby, open at the mouth,
  floor to the storey's ceiling (b6's message, 2026-11-12: "the 3066 soffit is the intent, to be confirmed"; b6's area file line 147 says "sky-stop shells and ground cores to 88", which reads as the ground cores' height; the cladding in section 4 stops at the door-head datum, so either height fits it). NEEDLE's turn is 270, so the lobby doesn't
  turn. The shell's outer size isn't settled; this plan reserves plan x 2236 to 2264, y -219 to -181 for the lobby
  and shell and a 12-wide clear mouth east of x 2263.817 (b6: "keep your reservation as provisional"). 30.1 and 30.2
  don't reach this floor.
- **b7:** its accepted items (windows, trim, planted steps) name nothing on this tier's inside, and its plan records "No rooms where there are none today: ... NEEDLE's fin glass and first crown tier" (`docs/detail-notes/64/b7-detail-plan.md` line 96), so it puts no lit room behind this glass. Its detail rows
  treat every stop volume as a keep-out, so it adds nothing inside this floor.

## 2. The programme

The whole plate is fitted out as the 전망대 SKY DECK: an adults' observation floor in the quiet-future house style
(README sections 1 and 7: concrete, pale oak, walnut, brass, stone, hidden warm light; no neon signs, no holograms).
Four avenues 16 wide run from an arrival court round the lifts to a promenade along the glass, each ending at a face's hanji bay (the lit screen fills that face's middle third, so the bay is a lantern room, not a view; the views are through the clear thirds either side); the four quadrants
between them are venues. West looks down to the stadium (its drum centre is 552 studs west), north-west to GUST,
south-west to SKY GATE.

| Zone | Where (plan x, y) | What it is |
|---|---|---|
| Arrival court | 2192 to 2312, -260 to -140 (120 x 120 round the lifts) | The lift shell, a 12-wide clear ring round it, and four corner features: the concierge desk with a console and moon jar (south-east, first seen from the mouth), a city model of the stadium and three towers on a plinth (north-east, the floor's hero object, as the lobby's moon disc is the restaurant's), vitrines with benches (south-west), a bamboo grove with benches (north-west). Four oak rafts over the corners. |
| Avenues (E, N, W, S) | 16 wide on the two axes, from the court to the promenade | Clear primary routes, each under a line of four small oak rafts, with a recessed glow strip in the floor along each edge, and ending at a hanji bay. The west avenue leads to the west face, whose two clear thirds hold the viewing steps over the stadium. |
| Bar lounge (north-west) | x 2059 to 2234, y -182 to -7 | An island bar (54 x 54 with its stools: a ring of four counters, an 8-wide staff aisle inside it entered by a 6-wide gap at the south-east corner, back-bars on a central block; 40 stools outside), 10 lounge clusters, 4 horseshoe booths, 4 standing-table groups. Faces GUST and the stadium. |
| Tea house (south-west) | x 2059 to 2234, y -393 to -218 | A tea counter with 8 stools, 10 kumiko-screened tea rooms on the outer rows (screens on three sides, the fourth open its full 24 to the aisle: no door), 6 tables for four, 4 bench booths. Faces SKY GATE and the stadium. |
| Gallery (north-east) | x 2270 to 2445, y -182 to -7 | An art screen (hero), 6 display-wall groups (two free-standing walls in an L each, 12 walls, with scrolls and benches), 9 groups of six vitrine plinths with a bench, 2 library alcoves, 4 lounge clusters. |
| Winter garden (south-east) | x 2270 to 2445, y -393 to -218 | A reflecting pool with stepping stones, 10 planted beds (trees, bamboo, stone, a lantern, a bench), 2 oak tea decks, 6 lounge clusters. |
| Promenade | everything outside apothem 197 (29.5 deep inside the glass), all eight faces | A 12-wide clear circuit (apothem 197 to 211, 14 wide), and between it and the glass, 6 to 8 off the glass: at each hanji bay (the face's middle third) a long bench between two bamboo planters, lit by the screen's glow; at each clear third two viewing benches and a telescope; on the west face two oak viewing steps (two 1-stud risers) instead of benches. A brass lean rail along the glass between piers. |

**Overhead** (the tier is 56 clear, the main floor 48): the soffit carries a grid of oak beams on the venues' 30
pitch with a perimeter beam, so no bare soffit shows; under it, oak-slat rafts at 24 over the bar, tea house,
gallery and court; oak pergolas at 24 over the garden's decks and lounge clusters, the trees rising between them; a
slat canopy at 30 along the promenade (apothem 200.5 to 220.5, 6 short of the glass), three per face: 58 long over
the hanji bay and 46 long over each view bay, the end ones stopping 82 from the face's middle so two faces' canopies
never meet at a corner; a line of four
small rafts (12 x 24) at 24 down each avenue. All the light is hidden in these pieces (README section 9: no
chandeliers outside UMBRA); the only visible fixtures are the bar's and tea rooms' pendants, ten small brass lamps,
and in the garden the stone lanterns and uplights the Sky Garden has.

Every seating group floats in the room; nothing is backed against the glass or the shell. The gallery's benches
face their display walls from 6 away, as a museum's do. Players may stand on
anything; no anti-climb pieces. The telescopes are props in this brief (a zoom view would be a runtime brief).

## 3. Layout and checks

`footprints.md` lists all 153 footprints (key, zone, kind, plan x and y, size, yaw). A venue is laid on a 30-stud
pitch of 24 x 24 groups (6 aisles between), 22 cells per quadrant; the bar island, the tea counter and the pool each
span several cells. The step-1 drawing script ran the README section 4 standard over a 0.5-stud grid, flooding from
the lobby mouth:

| Check | Result |
|---|---|
| 12-wide primary routes: the mouth, the court ring, each avenue at three points, the promenade at three points per face (40 targets) | 40 of 40 reached |
| Every piece reached by a 6-wide aisle | 153 of 153 |
| Least gap between two groups (a venue cell, a court feature, or one promenade bay's set: its benches with their telescope, or its long bench with its two planters, which stand 4 to 6 apart as one group) | 6.00 (needs 6) |
| Least distance from a piece to the glass | 6.00 (needs 6: the piers stand 0.5 inside the glass and only at it, so a piece 6 from the glass is at least 5.5 from a pier face; the promenade pieces are set between piers, the nearest 6 along the face from a pier's edge and 8.2 clear of any pier) |

**What a footprint holds.** A venue cell's 24 x 24 is the whole group: its seats, tables, rug, and the planters
(one or two at its corners), the slat screen (along one edge, inside the footprint) and, in four cells, the
sideboard or service station that the tables in section 4 price separately. Nothing priced in section 4 stands in
an aisle or a route. The 52
planters: 32 in venue cells (bar 12, tea 12, gallery 8), 16 on the promenade, 4 in the court's bamboo corner.

The drawing script is a throwaway (not committed). At step 2 the footprint table becomes the package's layout data
and the same four checks become its Rust test.

## 4. What gets built, by kind

Each kind follows its restaurant counterpart's construction (constructor named; parts per unit measured by building
`Build.building` on the offline mock, 54,914 parts). Two crate rules change the fine detail: no part is thinner
than 0.135 (`lower/limits.rs` MIN_THICKNESS, b6: it binds game rows), and faces of different finishes are set
apart by `Kit.Detail.COPLANAR_SET`, never coplanar. So the restaurant's 0.03 to 0.12 reveals, joints and
stretchers are drawn at 0.135 here.

| Kind | Restaurant counterpart | Parts per unit | Units | Parts |
|---|---|---|---|---|
| Floor: stone tiles 16 x 16 (court, avenues, promenade), 8 x 8 (venues), joints between, wedge half-tiles at the diagonal faces, brass border strips between fields, a 1-deep bevelled threshold at the mouth (floor top 3,010.2 ramps to the lobby's 3,010: no lip) | `Surfaces.tileField` (main 8 x 8, HWA 16 x 16), thresholds | 1 per tile | about 234 + 1,641 tiles, 200 cuts, 120 strips | 2,200 |
| Ceiling: oak-slat rafts hung at 3,034 (24 over the floor, as the main floor's) from the soffit, each 30 wide by 54 long over two cells (the court's four 22 x 22), slats along the length at `Plan.SLAT_PITCH` 2 (15 slats, 30 brass caps, fascia, top panel, diffuser, hangers: 67), each with a glow diffuser | `Raft.raft` (70 at 35 x 59) | 70 | 24 (6 bar, 6 tea, 8 gallery, 4 court) | 1,680 |
| Soffit beams: oak, 2 wide by 3 deep, on the 30 pitch both ways, and a perimeter beam inside the glass head | the lower floor's bulkheads (UMBRA `Ceiling`) | 1 per run; the three lines that cross b6's shell stop at its keep-out | 30 + 8 + 8 end cuts | 46 |
| Promenade slat canopy at 3,040, one per bay (58 x 20 over a hanji bay, 46 x 20 over a view bay, clear of each other at the corners), with a glow diffuser | `Raft.raft`, `slatCeiling` | 70 | 24 | 1,680 |
| Garden pergolas: oak posts, beams and slats over the decks and lounge clusters | `Raft.raft` on posts | 40 | 8 | 320 |
| Glass line: skirting shoe and a head trim (no light) per bay between piers; brass base and head lines on each pier's inside face; brass lean rail on posts | `Fitout.cove`, skirting, `Facade.balustradeRun` | 5 + 8 per bay, 4 per pier | 24 bays, 32 piers | 440 |
| Shell cladding on the three blind outer faces of b6's shell: walnut slats to the door-head datum, skirting, crown, `COPLANAR_SET` off its walls, the mouth face and the lift wall's bay left clear (b6 agreed, 2026-11-12; its walls stay b6's) | the lift hall's wall slats, `Architecture` trims | 260 | 1 | 260 |
| Island bar: counters, under-bars, back-bars with bottles | `Fitout.barCounter` 129, `underBar` 82, `backBar` 41 + 60 | 1,046 | 1 | 1,046 |
| Tea counter | the same three | 312 | 1 | 312 |
| Stool | `Furniture.stool` | 44 | 48 | 2,112 |
| Lounge cluster: 2 sofas, 2 armchairs, low table, rug, side table (a small brass lamp on eight of the bar lounge's), table props | `Fitout.sofa` 35, `loungeChair` 26, `loungeTable`, `rug` 20 | 224 | 20 | 4,480 |
| Horseshoe booth with table and props | `Fitout.horseshoe` 398 | 428 | 4 | 1,712 |
| Standing-table group: 4 tables, 8 stools | `Fitout.standingTable`, stool | 400 | 4 | 1,600 |
| Kumiko tea room: low table, 4 seats, kumiko screens, byeongpung, tea setting, pendant | `Fitout.screen` 119, `byeongpung` 30, chair 48, `Props.tableSetting` 60 | 447 | 10 | 4,470 |
| Tea table for four with chairs and setting | chair 48, setting 60 | 292 | 6 | 1,752 |
| Bench booth: 2 benches, table, setting | `Fitout.booth` 41 | 172 | 4 | 688 |
| Display walls: two per cell in an L (each 20 long, 14 high, banded, skirting, crown, 2 scrolls, picture lights) with 2 benches | `Walls.wall`, trims, scroll 52 to 65, lobby bench 9 | 300 | 6 | 1,800 |
| Vitrine group: six plinths with their objects (opaque shelves and object; glass case), a bench, a rug | the lobby vitrine 18, bench, `Fitout.rug` | 382 | 9 | 3,438 |
| Library alcove: 2 shelf units with books, 2 wing chairs, table, rug, lamp | `Fitout.wallShelves` 52 + 196 books, wing chair 31 | 598 | 2 | 1,196 |
| Art screen (hero) | UMBRA's ArtScreen | 243 | 1 | 243 |
| City model on its plinth (hero) | the lift hall's MoonDisc (437) | 340 | 1 | 340 |
| Concierge desk, console, moon jar | `Hall.desk` 5 + 20, the lobby console 19 | 60 | 1 | 60 |
| Planted bed: coursed stone edge, 5 trees built properly (leaning trunk, branches, canopy clumps, 60 each), bamboo, azaleas, rocks, ground-cover clumps, a stepping path, 2 stone lanterns, bench | `Fitout.planter` 25, `Fitout.tree`, bamboo 32, Seokdeung; floor 181's garden for the planting | 600 | 10 | 6,000 |
| Reflecting pool: coursed coping, dark water, stepping stones, rocks, 4 lanterns, edge planting | none in the restaurant; the Sky Garden's pool | 400 | 1 | 400 |
| Oak tea deck: platform, low tables, cushions | `Fitout.loungeTable`, rug | 220 | 2 | 440 |
| Planter with a small potted tree (bar, tea house, gallery: the restaurant's 16-part indoor tree, none in the garden, whose trees are the planted beds' 60-part ones) or bamboo (promenade, court) | `Fitout.planter` 25 + `tree` 16, bamboo 32 | 41 or 32 | 32 + 20 | 1,952 |
| Benches: viewing 28, hanji-bay long 8, court 4 | the lobby bench 9, with legs and a back rail | 14 | 40 | 560 |
| Telescope | none; a brass and steel prop | 24 | 14 | 336 |
| Viewing steps | `Stair` treads | 30 | 2 | 60 |
| Slat screens between groups | `Fitout.slatScreen` | 16 | 24 | 384 |
| Sideboards and service stations | `Fitout.sideboard` 27, station 64 | 91 | 4 | 364 |
| Avenue rafts (12 x 24, at 24, glow diffuser) | `Raft.raft` at a third of its size | 40 | 16 | 640 |
| Bar pendants, downlights, garden uplights, recessed floor glow strips along the avenues' and garden paths' edges (Neon only, no light, as the lift hall's slots) | the stair pendant 11, `Fitout.downlight` 5; uplight and strip have no restaurant constructor and are priced by me at 3 (housing, lens, trim) | | 12, 184, 24, 112 | 1,460 |
| Rugs and vitrines in the court, moss in the garden | `Fitout.rug`, vitrine | | | 216 |
| Signs: black plate in a brass frame with a washer light, the text a sign row (b6, 2026-11-12: the skeleton carries a signs list; seoul-core writes sign rows and the Luau reads them) | the lobby's `LobbySigns` | 6 | 24 | 144 |
| **Total** | | | | **44,831** |

Per zone: bar lounge about 10,000, tea house 9,100, gallery 8,700, winter garden 8,700, court 1,300, promenade
3,800, avenues 1,000, floor and soffit beams 2,250. **Seats:** about 476 (bar 172, tea 88, gallery 48, garden 74,
court 6, promenade 88), each a Seat row in its piece, one per 4 studs on a bench.

**Signs** (the directory at the mouth, a name at each venue, wayfinding to the views and the lifts, 24 plates):
built as the restaurant's lobby signs, their text carried by sign rows through b6's skeleton. They follow the
world-display spacing (one row, margin and padding from `Kit.Display`, nothing touching an edge, no middle dot).
The lifts' own call panels and
directory plates are built at runtime by `studio/lifts` and stay.

## 5. The part estimate and my share

- **Estimate: 44,800 parts; I ask for a budget of 49,000** (the estimate plus about 9% for cut tiles
  and pieces priced from a neighbour, for example `Fitout.loungeTable`, which the survey couldn't isolate).
- **How:** bottom-up, units from the footprint table times the restaurant's measured parts per piece (section 4).
- **Against the restaurant's density** (fit-out parts per 100 studs^2: UMBRA 65, bar lounge 65, east wing dining 78,
  kitchen 47): the venues' furnished cells (22 x 900 studs^2 a quadrant) come to 50 in the bar lounge, 46 in the tea
  house, 44 in the gallery and 44 in the garden (the kitchen's level and just under; a gallery and a garden hold
  fewer small pieces than a dining room); the whole plate to 26, because about 38% of it is court, avenue and
  promenade (14,400 + 8,800 + 41,400 of 170,300 studs^2), which are routes with pieces along them. Piece for piece the detail is the restaurant's; the lower figures come from wider
  spacing (a 30 pitch against UMBRA's 3-stud aisles) and from this floor having no grill hoods or 60-part place
  settings at every seat.
- **Share:** 49,000 is 15% of the 334,600 headroom (750,000 less 397,491 live and b7's 17,900). That headroom is
  shared by six fit-out builders, an equal sixth being 55,800; the siblings' figures are theirs to report, and the
  director sums them. NEEDLE goes from 18,941 parts to about 68,000.
- **One alternative for the user (not the default):** fit out the court, the promenade, the west avenue and the two
  west venues only (bar lounge and tea house), leaving the east half as finished floor with planters and benches:
  about 29,000 parts. The floor then reads half empty from the mouth, which opens east.

## 6. Lights

About 240, hidden as README section 9 has it: the light comes from carriers inside rafts, canopies, pergolas,
cases and recessed downlights; Neon only recessed (the diffusers and floor strips). The visible fixtures are the
kinds section 9 allows (pendants, a few small brass lamps) and the Sky Garden's garden kinds. Every light takes an
existing `Kit.Light` kind through the row's `kit:<kind>` form, with that kind's own shadow setting; no new Kit
entry:

| Lights | Count | `Kit.Light` kind |
|---|---|---|
| Rafts (24), avenue rafts (16), promenade canopies (24), pergolas (8) | 72 | `RaftDown` |
| Hanji-bay fills (carried by the canopy over each hanji bay) | 8 | `Panel` |
| Bar and tea-room pendants | 12 + 10 | `Lantern` |
| Back-bar strips | 3 | `BackBar` |
| Scrolls (24) and the art screen | 25 | `PictureLight` |
| Vitrine groups (9) and the court's vitrines | 10 | `CaseGlow` |
| Small brass lamps (library 2, bar lounge side tables 8) | 10 | `Lamp` |
| Court features (model, jar, bamboo) | 3 | `LiftVaseSpot`, `LiftPlanterSpot` |
| Garden uplights, stone lanterns | 24 + 24 | `GardenUplight`, `Seokdeung` |
| Downlights that carry a light (one in five of 184; the rest are Neon discs only) | 37 | `HwaWalkDown` |

The restaurant has 459 lights on its two floors (115,200 studs^2).

## 7. Finishes

Existing entries only, no new value (Palette and Finish are frozen). The resolver takes `P:<entry>`
(Kit.Palette) and `K:SeoulTowers.<entry>`. Which house materials show in a tower is a look choice, so the list is
for the director:

| Where | Keys |
|---|---|
| Floor tiles, pool coping, plinths | `P:Stone`; borders and bar fronts `P:BlackStone`; brass lines `P:Brass` |
| Rafts, benches, decks, steps, tables, slats | `P:Oak`; shell cladding, shelves, back-bars `P:Walnut` |
| Display walls, planters' stone, lanterns | `P:Concrete`, `P:Charcoal` |
| Metal: rails, telescope, stool frames, stations | `P:Brass`, `P:Stainless`; fixtures `P:Hood` |
| Upholstery | `P:Fabric`, `P:OatmealLinen`, `P:CharcoalWool`, `P:CognacLeather`, `P:TealVelvet` |
| Planting | `P:Foliage`, `P:Greens`, `P:Lawn`, `P:Bark`, `K:SeoulTowers.TowerBamboo`, `TowerPine`, `TowerMaple`, `TowerRock` |
| Water | `P:Water` (opaque, reflective) |
| Hidden light | `P:Glow` on diffusers and strips |
| Glass | `P:Glass` only on the vitrine cases, all 30 or more from the facade |

Roblox draws no transparent part behind Glass. Seen from outside through the tower's glass, a vitrine's case
vanishes and its opaque object and shelves remain; bottles and the pool's water are opaque entries for the same
reason. No glass guard or partition is planned.

## 8. Departures from the accepted study (each needs the user's word)

The study draws this tier as an empty lit lantern: glass, piers, hanji screens, nothing inside. Every study piece
keeps its place and size; these are the additions that could be seen against it.

1. **A furnished, warmly lit interior shows through the tier's glass**, by day and at night, where the study shows
   none and b6 and b7 both recorded no lit rooms for this tier. Proposed answer: accept it. The stop is the SKY DECK, the light
   is the house's one warm colour from hidden carriers, and no Neon faces outward: the nearest is the promenade canopies' downward diffusers, 6 inside the glass.
2. **A stone tile floor 0.2 thick covers the stone course's top** inside the glass (floor at 3,010.2, bevelled down
   to the lobby's 3,010 at the mouth). Proposed answer: accept it; it can't be seen from outside below the glass
   line's shoe.
3. **Rafts hang 32 below the head stone's soffit** on brass hangers, and trees in the garden reach about 20 high;
   both are visible through the glass. Proposed answer: accept them as part of 1.
4. **Not mine, noted:** b6's shell round the lobby (item 30.3) rises to the soffit in the middle of the tier and
   will be visible from outside at night. It goes to the user with b6's item 30.

## 9. Boundaries and agreements

- **b6:** I build inside its frame. Mine starts at the mouth line; the lobby, its floor, the shell and its walls are
  b6's. The shell's size and top are provisional (section 1); when b6's implementer reports, the court ring is
  re-checked at 12 wide. The shell cladding (section 4) has b6's yes.
- **Registration (b6's seam):** b6 lands the skeleton (one ElementKind `Fitout`, `src/game/fitout.rs`, one merge
  point in `run/tower.rs`). I own only my package. Element ids `seoul.towers.facade.towers.Needle.fitout.1.<zone>.<n>` (b6's scheme for all six packages, 2026-11-12: stop index 1 is SkyFloor; the zone's index 0 to 7 in the order listed below; n = 0, or the face 0 to 7 (E, NE, N, NW, W, SW, S, SE) for the promenade),
  one Model per element named by the skeleton's function, `Fitout-SkyFloor-<zone>-<n>` flat in the tower's container (b6, 2026-11-12), zones: `floor`, `court`, `avenues`, `bar`, `tea`, `gallery`, `garden` and
  `promenade-<face>` (eight). No row joins an existing element, so every existing element keeps its hash.
- **Shared pieces** (b6's message to me, 2026-11-12; not yet in its area file): b6 owns `src/game/fitout/pieces` (pure functions returning rows in a local frame, finishes
  passed in) and merges the six builders' lists. My list: stool, chair, floor seat, sofa, armchair, wing chair, low
  table, table for four, standing table, bench (with back rail), long bench, dining bench, horseshoe booth, bar
  counter, under-bar, back-bar with bottles, rug, planter, bamboo, tree, raft, pendant, downlight, stone
  lantern, uplight, floor glow strip, slat screen, kumiko screen, byeongpung, sideboard, service station, wall shelves with books,
  scroll, vitrine plinth, console with moon jar, desk, tile field (with wedge cuts and joints), cove, skirting, lean
  rail, table props (tea setting, glasses). Mine alone: the city model, the art screen, the display wall, the pool,
  the planted bed, the tea deck, the viewing steps, the telescope.
- **b7:** nothing of b7's is inside this floor (section 1). The piers and glass stay untouched; my skirting and cove
  stop `COPLANAR_SET` short of them.
- **needle-lobby:** no shared geometry; the same piece library and house finishes, so the two floors read as one
  tower.
- **Off-limits kept:** no show fixture or show-hashed file, no Palette, Finish or Lighting change, no mesh or
  upload, no new Kit value.

## 10. Files I'd add (step 2, after release)

- `tools/rs/seoul-facades/src/game/fitout/needle_sky.rs` and `needle_sky/`: `layout.rs` (the footprint table as
  data, with the keep-outs reserved first: b6's shell from floor to soffit (the soffit beams stop at it), the mouth, the routes, the piers' 6), `floor.rs`, `court.rs`,
  `bar.rs`, `tea.rs`, `gallery.rs`, `garden.rs`, `promenade.rs`, `own.rs` (my own pieces).
- `tools/rs/seoul-facades/tests/fitout_needle_sky.rs`: the four layout checks of section 3, every row at or above
  MIN_THICKNESS, every finish key resolving, the Seat count, the part count within the released budget.
- The crate's existing checks run on the rows (`towers.coplanar`, the part cap, locks); no new check beyond
  README section 4's.
- `studio/Workspace.README.lua` section 33.4: this floor's paragraph, at the turn.
- `docs/builders/needle-sky.md`: my area file.
- Construction architecture: keep-outs first, one fingerprinted element per zone, local checks, no fix-up loop.
  Deploy by one `moonlight-writer` turn through b6's expected diff; one Play (lift up, walk the mouth to the west
  view and round the promenade, sit, F9 clean) by a `playtest` subagent, cleared with the director.

## 11. Open items for the director

1. The user's word on section 8's departures 1 to 3, and on the budget (49,000, or the 29,000 alternative).
2. Signs: answered by b6 (the skeleton carries them); the sign texts come to the director before the build.
3. The house finishes in section 7 showing in a tower (a look choice; brief 64 item 19 gives the towers palette 01).
   Proposed answer: the interior takes the house's finishes, as b6's lift lobby on this floor already does
   (`P:BlackStone`, `P:Walnut`, `P:Concrete`), since the user's measure is the restaurant floor; the tower table is
   used for the planting. The other answer would be `K:SeoulTowers.TowerOak`, `TowerConcrete` and `TowerSteel` in
   place of `P:Oak`, `P:Concrete` and `P:Stainless`.
4. b6's shell size at this stop (the cladding and the element ids are agreed).
5. The garden's 24 in-ground uplights: README section 9 names pendants, a few brass lamps and the seokdeung as
   visible fixtures, not uplights; the Sky Garden has them (`Kit.SkyArt.GardenLights`). Proposed answer: keep them,
   recessed flush in the beds, as the Sky Garden's; if not, the trees are lit from the pergolas alone (72 parts
   fewer). At step 2 I check whether the Sky Garden's dusk switch reaches lights of that kind here.
6. Answered: b7 confirmed (2026-11-12) that none of its rows come inside this tier's glass or assume it stays
   empty.

## 12. Judge loop record (brief 64 item 33)

- **Round 1** (12 points: 0 blockers, 5 visible, 7 minor). Fixed: the ceiling (soffit beams, promenade canopies,
  garden pergolas, avenue chandeliers, 8 gallery rafts); a concrete proposal for signs; where the screens, planters
  and stations stand (inside their cells' footprints); the gallery and garden enriched to 44 per 100; the share
  stated against the six builders; the element id form and the pieces library cited to b6's message; the light
  kinds mapped; the shell height's two sources; the island bar's staff aisle; "about 27%" for the routes' share.
  Not applicable: point 11 (the judge's own confirmation that the hanji, glass and pier facts match the study).
- **Round 2** (7 points: 0 blockers, 2 visible, 5 minor). Fixed: the avenues end at hanji bays and the west view is
  from the clear thirds' steps; the promenade canopies sized to clear each other at the corners; one definition of
  the promenade; the routes' share recomputed (38%); the gallery benches stand 6 off their walls; the render gains
  the overhead pieces, chandeliers, lanterns, lean rail and the island bar's inside; which tree goes where.
- **Round 3** (6 points, all minor). Fixed: six plinths per vitrine group and two walls per display-wall group
  said the same in the programme, the table and the render; the promenade pieces' distances to the glass and piers
  stated as measured; the soffit beams stop at b6's shell; the 136 small fixtures split into 24 uplights and 112
  Neon-only floor strips; the tea rooms are open on one side.
- **Round 4** (5 points: 1 visible, 4 minor). Fixed: no chandeliers or avenue floor lanterns (README section 9);
  the avenues are lit from small rafts and the lamps cut to ten; the Neon floor strips moved off the piers and the
  glass head carries no light; the light fixtures' part figures sourced; a proposed answer for the house finishes
  against palette 01. Not applicable: the canopy price (the judge took a raft as 24 x 24; `Raft.raft`'s 70 parts
  are for 35 x 59, larger than either canopy, so 70 each is not low).
- **Round 5** (6 points: 1 visible, 5 minor; the last round allowed). Fixed: the rafts' size and slat direction
  stated (30 x 54, 67 parts by `Raft.raft`'s rule, so 70 holds); numeric element ids; what counts as a group in the
  gap check; b7's "no rooms" record cited and b7 asked; the uplights raised as open item 5; the light counts
  corrected (238). No judge returned "no issues" within the five rounds; nothing from round 5 is left unfixed, but
  its fixes have not been judged.
- **After the loop** (unjudged): b6's answers folded in (element ids `fitout.1.<zone>.<n>`, the cladding agreed,
  signs carried by the skeleton: 144 parts added to the table) and b7's confirmation recorded.

## 13. The user's answers (brief 64 item 36, 2026-11-12) and the sign texts

- **Built as planned:** the sky deck at 49,000 parts (the "Denser" answer applies to the lobbies).
- **Section 8's departures 1 to 3 accepted** ("Accept all"): the lit interior through the glass, the tile floor,
  the rafts and trees seen from outside. The in-ground uplights stay, recessed.
- **Finishes** ("Allow them"): the house's finishes for the interior and furniture, the towers' own entries for the
  building, the tower hanji glow only as framed paper (none is used inside this floor).
- **Signs:** b6 and b5 add a text field to rows; the plates are built when it lands.
- **Build:** through implementers on Opus in my package, once b6's `Fitout` skeleton lands.

The 24 sign plates, each one row (Korean then English, no middle dot; the world-display spacing):

| Plates | Where | Text |
|---|---|---|
| 1 | The court, facing the lift mouth | 전망대 SKY DECK (`Kit.Lifts.TowerFloors.SkyFloor`) |
| 1 | The concierge desk | 안내 CONCIERGE |
| 2 | The bar lounge, at its north and west avenue entries | 라운지 바 BAR LOUNGE |
| 2 | The tea house, at its south and west avenue entries | 다실 TEA HOUSE |
| 2 | The gallery, at its north and east avenue entries | 갤러리 GALLERY |
| 2 | The winter garden, at its south and east avenue entries | 겨울 정원 WINTER GARDEN |
| 4 | The court, one at each avenue's mouth | 동쪽 전망 EAST VIEW, 북쪽 전망 NORTH VIEW, 서쪽 전망 WEST VIEW, 남쪽 전망 SOUTH VIEW |
| 4 | Each avenue's promenade end, read from the promenade | 승강기 LIFTS |
| 2 | The west face's viewing steps | 한마당 CONVERGENCE (the stadium's name, Kit.luau line 9023) |
| 1 | The city model's plinth | 서울 2100 SEOUL 2100 |
| 1 | The island bar | 바 BAR |
| 1 | The tea counter | 차 TEA |
| 1 | The east avenue's promenade end, read from the avenue | 산책로 PROMENADE |
