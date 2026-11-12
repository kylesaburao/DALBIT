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
  floor to the storey's ceiling (the 3,066 soffit, to be confirmed). NEEDLE's turn is 270, so the lobby doesn't
  turn. The shell's outer size isn't settled; this plan reserves plan x 2236 to 2264, y -219 to -181 for the lobby
  and shell and a 12-wide clear mouth east of x 2263.817 (b6: "keep your reservation as provisional"). 30.1 and 30.2
  don't reach this floor.
- **b7:** its accepted items (windows, trim, planted steps) name nothing on this tier's inside. Its detail rows
  treat every stop volume as a keep-out, so it adds nothing inside this floor.

## 2. The programme

The whole plate is fitted out as the 전망대 SKY DECK: an adults' observation floor in the quiet-future house style
(README sections 1 and 7: concrete, pale oak, walnut, brass, stone, hidden warm light; no neon signs, no holograms).
Four avenues 16 wide run from an arrival court round the lifts to a promenade along the glass; the four quadrants
between them are venues. West looks down to the stadium (its drum centre is 552 studs west), north-west to GUST,
south-west to SKY GATE.

| Zone | Where (plan x, y) | What it is |
|---|---|---|
| Arrival court | 2192 to 2312, -260 to -140 (120 x 120 round the lifts) | The lift shell, a 12-wide clear ring round it, and four corner features: the concierge desk with a console and moon jar (south-east, first seen from the mouth), a city model of the stadium and three towers on a plinth (north-east, the floor's hero object, as the lobby's moon disc is the restaurant's), vitrines with benches (south-west), a bamboo grove with benches (north-west). Four chandeliers and four oak rafts over the corners. |
| Avenues (E, N, W, S) | 16 wide on the two axes, from the court to the promenade | Clear primary routes, each lined by eight low floor lanterns at its edges. The west avenue ends at the stadium view. |
| Bar lounge (north-west) | x 2059 to 2234, y -182 to -7 | An island bar (four counters round two back-bars, 40 stools), 10 lounge clusters, 4 horseshoe booths, 4 standing-table groups. Faces GUST and the stadium. |
| Tea house (south-west) | x 2059 to 2234, y -393 to -218 | A tea counter with 8 stools, 10 kumiko-screened tea rooms on the outer rows, 6 tables for four, 4 bench booths. Faces SKY GATE and the stadium. |
| Gallery (north-east) | x 2270 to 2445, y -182 to -7 | An art screen (hero), 6 free-standing display walls with scrolls and benches, 9 groups of four vitrine plinths, 2 library alcoves, 4 lounge clusters. |
| Winter garden (south-east) | x 2270 to 2445, y -393 to -218 | A reflecting pool with stepping stones, 10 planted beds (trees, bamboo, stone, a lantern, a bench), 2 oak tea decks, 6 lounge clusters. |
| Promenade | the band 26 deep inside the glass, all eight faces | A 12-wide clear circuit (apothem 197 to 211, 14 wide), and between it and the glass, 9 off the glass: at each hanji bay (the face's middle third) a long bench between two bamboo planters, lit by the screen's glow; at each clear third two viewing benches and a telescope; on the west face two oak viewing steps (two 1-stud risers) instead of benches. A brass lean rail along the glass between piers. |

Every seating group floats in the room; nothing is backed against the glass or the shell. Players may stand on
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
| Least gap between two groups | 6.00 (needs 6) |
| Least distance from a piece to the glass | 6.00 (needs 6: the piers stand 0.5 inside the glass and only at it, so a piece 6 from the glass is at least 5.5 from a pier face; the promenade pieces are set between piers, the nearest 10 along the face from a pier) |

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
| Ceiling: oak-slat rafts hung at 3,034 (24 over the floor, as the main floor's) from the soffit, each with a glow diffuser | `Raft.raft` | 70 | 20 (6 bar, 6 tea, 4 gallery, 4 court) | 1,400 |
| Glass line: skirting shoe and a head cove per bay between piers; brass base and head lines on each pier's inside face; brass lean rail on posts | `Fitout.cove`, skirting, `Facade.balustradeRun` | 5 + 8 per bay, 4 per pier | 24 bays, 32 piers | 440 |
| Shell cladding on the three blind faces of b6's shell: walnut slats to the door-head datum, skirting, crown (to agree with b6; its walls stay b6's) | the lift hall's wall slats, `Architecture` trims | 260 | 1 | 260 |
| Island bar: counters, under-bars, back-bars with bottles | `Fitout.barCounter` 129, `underBar` 82, `backBar` 41 + 60 | 1,046 | 1 | 1,046 |
| Tea counter | the same three | 312 | 1 | 312 |
| Stool | `Furniture.stool` | 44 | 48 | 2,112 |
| Lounge cluster: 2 sofas, 2 armchairs, low table, rug, side table with lamp, table props | `Fitout.sofa` 35, `loungeChair` 26, `loungeTable`, `rug` 20 | 224 | 20 | 4,480 |
| Horseshoe booth with table and props | `Fitout.horseshoe` 398 | 428 | 4 | 1,712 |
| Standing-table group: 4 tables, 8 stools | `Fitout.standingTable`, stool | 400 | 4 | 1,600 |
| Kumiko tea room: low table, 4 seats, kumiko screens, byeongpung, tea setting, pendant | `Fitout.screen` 119, `byeongpung` 30, chair 48, `Props.tableSetting` 60 | 447 | 10 | 4,470 |
| Tea table for four with chairs and setting | chair 48, setting 60 | 292 | 6 | 1,752 |
| Bench booth: 2 benches, table, setting | `Fitout.booth` 41 | 172 | 4 | 688 |
| Display wall (20 long, 14 high, banded, skirting, crown, 2 scrolls, picture lights) with 2 benches | `Walls.wall`, trims, scroll 52 to 65, lobby bench 9 | 156 | 6 | 936 |
| Vitrine plinth with its object (opaque shelves and object; glass case) | the lobby vitrine 18 | 58 | 36 | 2,088 |
| Library alcove: 2 shelf units with books, 2 wing chairs, table, rug, lamp | `Fitout.wallShelves` 52 + 196 books, wing chair 31 | 598 | 2 | 1,196 |
| Art screen (hero) | UMBRA's ArtScreen | 243 | 1 | 243 |
| City model on its plinth (hero) | the lift hall's MoonDisc (437) | 340 | 1 | 340 |
| Concierge desk, console, moon jar | `Hall.desk` 5 + 20, the lobby console 19 | 60 | 1 | 60 |
| Planted bed: coursed stone edge, 3 trees built properly (leaning trunk, branches, canopy clumps), bamboo, shrubs, stone lantern, bench | `Fitout.planter` 25, `Fitout.tree`, bamboo 32, Seokdeung | 312 | 10 | 3,120 |
| Reflecting pool: coping, dark water, stepping stones, 4 lanterns, edge planting | none in the restaurant; the Sky Garden's pool | 173 | 1 | 173 |
| Oak tea deck: platform, low tables, cushions | `Fitout.loungeTable`, rug | 220 | 2 | 440 |
| Planter with tree or bamboo (venues, court, promenade) | `Fitout.planter` 25 + `tree` 16, bamboo 32 | 41 or 32 | 32 + 20 | 1,952 |
| Benches: viewing 28, hanji-bay long 8, court 4 | the lobby bench 9, with legs and a back rail | 14 | 40 | 560 |
| Telescope | none; a brass and steel prop | 24 | 14 | 336 |
| Viewing steps | `Stair` treads | 30 | 2 | 60 |
| Slat screens between groups | `Fitout.slatScreen` | 16 | 24 | 384 |
| Sideboards and service stations | `Fitout.sideboard` 27, station 64 | 91 | 4 | 364 |
| Chandeliers, pendants, downlights, floor lanterns, garden uplights | `Fitout.chandelier` 16, pendant 11, `downlight` 5, lantern 10, uplight 3 | | 4, 12, 184, 32, 136 | 1,844 |
| Rugs and vitrines in the court, moss in the garden | `Fitout.rug`, vitrine | | | 216 |
| **Total** | | | | **36,784** |

Per zone: bar lounge about 10,000, tea house 9,100, gallery 6,200, winter garden 5,300, court 1,400, promenade
2,100, avenues 350 (signs excluded), floor 2,200. **Seats:** about 476 (bar 172, tea 88, gallery 48, garden 74,
court 6, promenade 88), each a Seat row in its piece, one per 4 studs on a bench.

**Signs** (the directory at the mouth, a name at each venue, wayfinding to the view and the lifts, about 24 plates):
the rows can't carry a SurfaceGui today (b6: a seoul-core rows change plus the Luau reader). This is an open item
for the director, not built round: no blank plates go in until it is answered. The lifts' own call panels and
directory plates are built at runtime by `studio/lifts` and stay.

## 5. The part estimate and my share

- **Estimate: 36,800 parts; I ask for a budget of 40,000** (the estimate plus about 9% for cut tiles and pieces
  priced from a neighbour, for example `Fitout.loungeTable`, which the survey couldn't isolate).
- **How:** bottom-up, units from the footprint table times the restaurant's measured parts per piece (section 4).
- **Against the restaurant's density** (fit-out parts per 100 studs^2: UMBRA 65, bar lounge 65, east wing dining 78,
  kitchen 47): the venues' furnished cells (22 x 900 studs^2 a quadrant) come to 50 in the bar lounge, 46 in the tea
  house, 31 in the gallery and 27 in the garden; the whole plate to 22, because a third of it is avenue, court and
  promenade, which are routes. Piece for piece the detail is the restaurant's; the lower figures come from wider
  spacing (a 30 pitch against UMBRA's 3-stud aisles) and from this floor having no grill hoods or 60-part place
  settings at every seat.
- **Share:** 40,000 is 12% of the 334,600 headroom (750,000 less 397,491 live and b7's 17,900), and takes NEEDLE
  from 18,941 parts to about 59,000.
- **One alternative for the user (not the default):** fit out the court, the promenade, the west avenue and the two
  west venues only (bar lounge and tea house), leaving the east half as finished floor with planters and benches:
  about 24,000 parts. The floor then reads half empty from the mouth, which opens east.

## 6. Lights

About 200, each on a hidden carrier as README section 9 has it (no bare source; Neon only recessed, as the rafts'
diffusers and the coves' strips): 20 raft SurfaceLights, 24 head-cove SurfaceLights along the glass, 8 hanji-bay
fills, 12 bar pendants, 10 tea-room pendants, 4 chandeliers, 3 back-bar strips, 23 picture and vitrine spots, 2
library lamps, 3 at the court's features, 24 garden uplights and lanterns, 32 avenue lanterns (small, unshadowed),
and about 35 of the 184 downlights (one in five; the rest are Neon discs only). Shadows only on the raft and cove
lights. Every light takes an existing `Kit.Light` kind through the row's `kit:<kind>` form; no new Kit entry.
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
   none and b6 recorded "no lit rooms" for this tier. Proposed answer: accept it. The stop is the SKY DECK, the light
   is the house's one warm colour from hidden carriers, and no Neon faces the glass except the recessed cove strip
   at its head.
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
  re-checked at 12 wide. The shell cladding (section 4) needs b6's yes or goes.
- **Registration (b6's seam):** b6 lands the skeleton (one ElementKind `Fitout`, `src/game/fitout.rs`, one merge
  point in `run/tower.rs`). I own only my package. Element ids `seoul.towers.facade.towers.Needle.fitout.SkyFloor.<zone>.0`,
  models `Needle.SkyFloor.Fitout.<zone>`, zones: `floor`, `court`, `avenues`, `bar`, `tea`, `gallery`, `garden` and
  `promenade-<face>` (eight). No row joins an existing element, so every existing element keeps its hash.
- **Shared pieces:** b6 owns `src/game/fitout/pieces` (pure functions returning rows in a local frame, finishes
  passed in) and merges the six builders' lists. My list: stool, chair, floor seat, sofa, armchair, wing chair, low
  table, table for four, standing table, bench (with back rail), long bench, dining bench, horseshoe booth, bar
  counter, under-bar, back-bar with bottles, rug, planter, bamboo, tree, raft, chandelier, pendant, downlight, floor
  lantern, uplight, slat screen, kumiko screen, byeongpung, sideboard, service station, wall shelves with books,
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
  data, with the keep-outs reserved first: b6's shell, the mouth, the routes, the piers' 6), `floor.rs`, `court.rs`,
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

1. The user's word on section 8's departures 1 to 3, and on the budget (40,000, or the 24,000 alternative).
2. Signs: whether the rows gain SurfaceGui text (b5's seoul-core and the Luau reader) so the floor can have its
   directory and venue names.
3. The house finishes in section 7 showing in a tower (a look choice).
4. b6's shell size, and its yes on the cladding.
