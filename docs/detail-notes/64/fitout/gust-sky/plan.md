# gust-sky: GUST's SkyFloor fit-out plan (brief 64 items 32 and 33, step 1)

Plan only; no code. Render: [`skyfloor-plan.svg`](skyfloor-plan.svg) (one floor, so one render). Sources: the crate at
main cef14d3b7, the accepted study `docs/detail-notes/64/facade-3d.html`, MOONLIGHT read-only (a `studio-reader`
helper), an offline count of `Build.building` on the repo's mock (a helper; 54,914 parts, 459 Lights), and b6's seam
message for the six fit-out builders.

## 1. The floor as built

- **GUST has one lift stop above the street:** `SkyFloor`, on the core bank, at z 2,001 (storey 150;
  `studio/context/SeoulPlanTowers.luau` lift rows). The lift's label for it is Kit's 전망대 SKY DECK.
- **The room:** the junction storey J, block 2's outline inset 30 (html 533): an octagon 435 x 325 with chamfer legs of
  40.2, about 138,100 square studs, about 137,400 of it reachable. Floor: block 2's soffit slab, top at 2,001 (html
  599). Head: the junction roof slab's underside at 2,092 (html 612). Clear height 91.
- **The walls:** the study's warm prism (html 609), lowered hollow as one 0.5 Neon `TowerWarm` panel per face, colliding,
  with no opening and no glass. The room is sealed and opaque.
- **Inside it today:** the `LiftLobby` only (37 parts, 23.5 x 30 x 14.5, 2 SpotLights) at the tower axis. No columns, no
  core, no other interior part (measured in MOONLIGHT: 1,368 parts in the storey's height band, all exterior or terrace
  shell but the lobby).
- **Outside it:** the planted ring on block 2's top at 2,001, 30 wide, under the junction roof (the study: "no part of
  the terrace is open to the sky", html 610): 46 trees in the strip 12 to 20 from J (html 511 to 520), titanium posts 5 inside the edge (html 615 to 617), and a
  hedge on each main face 8 outside the outline, on the band (html 604; fbox's depth runs outward). No player can reach
  it today. b6 found a 5-high metal edge guard on the band's outer edge in MOONLIGHT (140 long on band-2-3-5, shorter
  strips on other faces); whether it runs the whole perimeter is to be checked.
- **On J's faces, outside:** bronze posts at about 32 on every face, one at each short main face's middle and each
  chamfer face's middle (html 625), and on each main face two X braces whose feet stand 5 either side of the face's
  middle (html 626 to 631).
- **MOONLIGHT's restaurant is not in this storey.** `Workspace.Dalbit.Building` stands about 860 studs west of GUST
  (measured). Brief 64 item 12 calls the storey "MOONLIGHT's future transfer point".
- **What b6's item 30.3 changes:** the lobby turns to the tower's frame (29.072 about the tower axis, its centre
  unchanged), and a shell of house core walls, open at the mouth, goes round it from the floor to the storey's ceiling.
  The mouth's side and the shell's outer size come from b6 when its implementer reports; the render draws them
  provisional (30 x 34, turned 60 against J's long axis).

## 2. Conflicts and departures (each needs the user's word; one proposed answer each)

| # | What | Proposed answer |
|---|---|---|
| D0 | **The junction keep-out.** `docs/detail-notes/64/rust-facades.md` line 345 reserves J: "nothing enters it but its own glazing, posts and floor (item 12)", and the study's comment calls it MOONLIGHT's two floors. Item 32 asks for this floor to be fitted out. | Fit it out now. Every row is in its own `Fitout` elements under `Gust.SkyFloor.Fitout.<zone>`, so the whole fit-out comes out as a list of elements when MOONLIGHT's runtime moves in. b6 agrees as crate owner and will make the keep-out name the kinds it admits. |
| D1 | **Doorways to the planted ring.** The stop is the SKY DECK, but the room has no view and the roofed terrace the study draws round it can't be reached. Cutting the warm prism reshapes a study piece, and a walkable ring needs a guard round its whole edge. | Four doorways, 14 wide by 12 high, one on each chamfer face of J, centred at a quarter point of the face (7.1 from the corner post and from the middle post, html 625), so the cut takes only the warm panel: no post and no brace is touched (the main faces' middles carry brace feet, and the short ones a post). Each in the portal design the user accepted for SKY GATE's terrace stops (item 23: portal, two lit leaves, tteulsal side screens, oak canopy). The band's existing 5-high edge guard is completed wherever it stops. b6 builds the cut, the portals and any guard; I furnish the ring. If the answer is no, the room stays sealed and section 5's ring rows drop (956 parts, 12 Lights). |
| D2 | **One level.** The study's bronze ring at mid-height is commented "the floor between the storey's two levels" (html 619). It draws no interior. | One floor at 2,001 under the full 91, as the restaurant's main floor is one volume with rafts. No mezzanine. |
| D3 | **Signs.** The floor needs a directory at the lift and a name at each zone (the restaurant has its wordmark, directory board and table numbers). Rows carry no SurfaceGui today (b6); it is a rows change in `seoul-core` (b5's) plus the Luau reader. | The director assigns the sign rows as their own item. This plan builds the carriers (a directory board in the court, a brass plate on a post at each zone, 49 parts) only once rows can carry their text, in screen spacing (`Kit.Display`); it builds no blank plate. Until then the floor has no signs, which I report as a placeholder. |
| D4 | **Lamps in the lounge zones** (a house rule, not the study). README section 9 allows "a few small brass lamps" as visible fixtures and keeps chandeliers to UMBRA. A 91-high hall has no low ceiling to hide light in. | No chandeliers anywhere. Hidden light on the rafts (spots and a cove each) and in the lining; hooded pendants over the bar, card tables and pool tables (the restaurant's pendant kind); and one small brass lamp per lounge group, as the bar lounge has one per booth: 45 lamps in all, and a lantern in each of the 4 cabanas. If the answer is no, the lamps go and the rafts' spots carry the zones. |

Additions the study doesn't draw (item 20, "added for the game"): everything in sections 4 and 5. None moves, resizes
or hides a study piece from outside: the lining stands inside the warm panels, which stay as lowered.

## 3. Programme

**GUST SKY DECK, a sky lounge for adults**: one hall under the 91-stud roof, zoned the way the restaurant's main floor
is (README section 3: "Dining zones are defined by floating oak-slat rafts"), with oak rafts at +24 over each zone.
Quiet future, one warm light colour, hidden architectural light (README sections 1 and 9). GUST's signature metal is
titanium (item 19); brass stays the thin-line trim.

The layout is drawn in J's own frame: u along its long axis, v across, the tower axis at (0, 0).

| Place | Where (u, v) | What it is |
|---|---|---|
| Arrival court | a circle of radius 50 round the axis | The lift shell (b6's), a 12-wide ring round it (to radius 34.7 for the provisional 30 x 34 shell), the concierge desk (20 x 5, set tangent beyond the ring, 13.3 from the shell, on the side away from the mouth), three maples in planters, a cloud of 60 hanji lanterns hung through the height over it |
| Long avenue, cross avenue | v -7 to 7; u -7 to 7 | Two 14-wide primary routes from the court to the promenade at the four main faces |
| Promenade | 4 to 16 inside every face | A 12-wide primary route round the whole room, along the lining's bench niches, passing the four doorways of D1 |
| Bar | u 10 to 104, v 10 to 146 | An island bar (60 x 24 with a staff well, 28 stools), high-tops, cocktail groups, sofas |
| Listening lounge | u 110 to 201, v 10 to 146 | A low stage with a grand piano, U booths, banquettes, cocktail groups |
| Lounge | u -104 to -10, v 10 to 146 | Lounge clusters and sofa groups on rugs, wing chairs |
| Library | u -201 to -110, v 10 to 146 | Freestanding shelving, reading tables, wing chairs |
| Garden court | u -104 to -10, v -146 to -10 | A reflecting pool, maples, stone benches, cabanas, loungers |
| Tea house | u -201 to -110, v -146 to -10 | A raised oak platform (one riser) with 20 sobans and floor cushions, byeongpung, a tea counter |
| Games | u 10 to 104, v -146 to -10 | Card tables, pool tables, baduk tables, a service bar |
| Private rooms | u 110 to 201, v -146 to -10 | Four screened rooms (26 x 22, ceilings at 14, each with an 8-wide door onto the 14-wide corridor between them), a restroom block (two 6-wide doors onto a 12-wide corridor), a waiting group |
| The ring (D1 only) | 30 wide round J | 12 oak benches in the strip 21 to 24 from J (between the trees and the posts), 8 telescopes at the post line, 12 seokdeung; the 12 next to J stays a clear route (the study keeps trees out of it) |

**Clearances (README section 4), held by construction:** the avenues, the court ring, the promenade and the mouth's
12-wide walk are reserved first; every group is placed against them. The render shows every group, the rafts, the room doors and the bench niches. On the drawn layout (175 groups): least gap
between groups 6.00, every group at least 16.5 from J's face (lining 4, promenade 12), nothing within 50 of the axis
but the court's pieces, nothing in an avenue. No columns stand in J. Seating groups float off the walls; the only
wall-backed seats are the lining's built-in bench niches, the restaurant's built-in kind.

**Not in the programme:** no kitchen, no ordering, no NPCs, no music zone, no new runtime. Seats are the rows' seat
flag. A sound zone or ambience for this floor has no owner; it is reported to the director as an open item, not built.

## 4. What gets built in the room

Parts per piece are the restaurant's own, counted offline per constructor; "new kind" marks a piece the restaurant
has no counterpart for, estimated from its nearest kin.

**Construction (the room's own architecture)**

| Kind | Count | Parts | Restaurant counterpart |
|---|---|---|---|
| Wall lining, per 32-stud bay (the exterior posts' pitch): concrete skirting, an oak slat screen to +24 at the restaurant's 0.8 pitch (40 slats) on a backing, two brass rail lines, a crown, 8 oak fins from +24 to the roof with the warm panels glowing between them, a concrete pilaster with two titanium rings | 45 bays x 56 | 2,520 | `Architecture` panelling (slats, reveals, caps), `panelField` 66 to 127 per field |
| Built-in oak bench niche in the lining (3 seats) | 20 x 41 | 820 | `Dining` built-in oak bench, 3-seat, 41 |
| Hanging scrolls on the lining | 8 x 58 | 464 | `Props.frame` scroll 58 |
| Service stations built into lining bays (sideboard, ware) | 8 x 64 | 512 | service station 19 plus 45 ware |
| Floor finish 0.2 over the slab: 16 x 16 warm-stone tiles on the routes and court (about 134), oak-board and black-stone fields in the zones (about 395), brass inlay lines at the avenues' edges and the court's ring (about 60), thresholds | | 650 | `Surfaces.tileField` (HWA's 16 x 16 tiles), `boards` |
| Ceiling at +91: oak beams at 32 both ways (23), a coffer panel and four reveal lines in each of the 140 cells (700), hidden cove lines (37) | | 760 | UMBRA's coffers: 136 parts for 16 coffers (`cofferReveals`), `Fitout.cove` |
| Lantern cloud over the court: 60 hanji lanterns on rods | 60 x 4 | 240 | the main floor's hanji lantern (light inside paper) |
| Court: concierge desk 20 long (counter 72, back shelf 22, props 30), 3 planters (108), floor inlay (40) | | 272 | `Fitout.barCounter` 3.6 per stud; `Hall.planter` 36 |
| Sign carriers (only with D3's rows): a directory board (9) and 8 zone plates on posts (5 each) | | 49 | `Circulation.signs` 2 to 9 per set |
| **Construction total** | | **6,287** | |

Doors and frames are in the private rooms and the restroom block (below) and, with D1, b6's four portals. Rails: the
brass foot rails of the bar, ledges and counters; the ring's guard is b6's. Screens: the lining's slat screens, the
tea house's byeongpung and slat screens, the rooms' kumiko fronts.

**Furniture, by zone** (counts are the drawn groups)

**Bar**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Island bar 60 x 24: 168 studs of counter 3 deep, a 48 x 4 double-sided back-bar down the middle of the well (staff aisles 7 each side, a flap at one end), 28 round bar stools, 14 pendants (10 Lights) | 1 | 2161 | 2161 | Fitout.barCounter 3.6 per stud, Fitout.backBar 41 + 60 bottles + 82 under-bar, Furniture barStool 40, Fitout.downlight 5 |
| High-top with 2 stools | 10 | 111 | 1110 | Furniture.highTop 111 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Leaning ledge with brass foot rail | 2 | 60 | 120 | Fitout.ledge 26 to 78 |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 2 | 196 | 392 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 4535 parts, 22 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 76 Seats.

**Listening lounge**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Low stage: platform, grand piano and bench, monitors, mic stands, slat backdrop | 1 | 230 | 230 | new kind (piano); Fitout.slatScreen 15 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 10 | 118 | 1180 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| U booth, tufted, 9 seats, table, props | 6 | 200 | 1200 | Fitout.booth 181 to 184, props 18 |
| Back-to-back banquette runs, 9 seats and 3 tables each side | 2 | 636 | 1272 | Fitout.banquette 248 to 280, props |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 4162 parts, 24 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 121 Seats.

**Lounge**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 8 | 174 | 1392 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 5 | 196 | 980 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Wing-chair pair with side table and lamp | 4 | 80 | 320 | nook wing chair 31, lamp 6 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 3444 parts, 27 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 92 Seats.

**Library**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Freestanding double-sided shelving with books and objects | 12 | 290 | 3480 | Fitout.wallShelves 22 to 57 plus about 105 props, per side |
| Reading table: 4 Korean modern chairs (lit from the shelving and the raft) | 9 | 222 | 1998 | Furniture.koreanChair 48, table 30 (inferred) |
| Wing-chair pair with side table and lamp | 5 | 80 | 400 | nook wing chair 31, lamp 6 |
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 2 | 174 | 348 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 6506 parts, 17 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 54 Seats.

**Garden court**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Reflecting pool: stone curb, water, stepping stones, rock and moss groups | 1 | 100 | 100 | Portal garden; TowerWater |
| Dark-stone bench | 4 | 12 | 48 | Portal long dark-stone benches |
| Cabana: oak frame, cream fabric, floor cushions, low table, lantern | 4 | 120 | 480 | Portal cabanas (count estimated) |
| Planter with a Korean maple | 14 | 36 | 504 | Hall.planter 36 |
| Two oak loungers, umbrella, side table | 4 | 82 | 328 | Portal ends: oak loungers, umbrellas |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 2 | 196 | 392 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 2132 parts, 20 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 52 Seats.

**Tea house**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Raised oak platform (one riser): deck, 6 byeongpung, 10 slat screens, shoe shelves, 3 sideboards | 1 | 636 | 636 | core-side floor-seating platform; byeongpung 30; slatScreen 15; sideboard 27 + 45 ware |
| Soban with 4 floor cushions and a tea set | 20 | 64 | 1280 | main-floor sobans and floor cushions |
| Tea counter: 36 studs, back-bar, 6 square counter stools | 1 | 510 | 510 | Fitout.barCounter 129, backBar 183, communal counterStool 33 |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 2706 parts, 19 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 86 Seats.

**Games**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Card table: 4 armchairs, props, a hooded pendant over | 8 | 269 | 2152 | UMBRA card table; armchair 54; Fitout.downlight 5 |
| Pool table with rack and cues, 3 pendants | 3 | 85 | 255 | new kind |
| Baduk table: 2 chairs, board, bowls and stones | 6 | 150 | 900 | new kind; koreanChair 48 |
| Counter ledge with 3 counter stools | 3 | 186 | 558 | Dining.windowLedge 186 |
| Service bar: 36 studs, back-bar, 6 round bar stools | 1 | 552 | 552 | Fitout.barCounter 129, backBar 183, barStool 40 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 5169 parts, 30 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 71 Seats.

**Private rooms**

| Kind | Count | Parts each | Parts | Restaurant counterpart |
|---|---|---|---|---|
| Private room: walls with slats, rails, skirting, crown; kumiko front; door and frame; coffered ceiling; U booth; sideboard; byeongpung; coat rack; 4 recessed downlights; scroll | 4 | 684 | 2736 | HWA private rooms: panelField 66 to 127, Fitout.screen 56 to 119, booth 182, cofferReveals |
| Restroom block: 2 rooms, doors and frames, vanities, mirrors, stalls | 1 | 500 | 500 | restaurant restrooms (4 doors, 6 wide) |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 1 | 196 | 196 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Wing-chair pair with side table and lamp | 1 | 80 | 80 | nook wing chair 31, lamp 6 |
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 2 | 174 | 348 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Wing-chair pair with side table and lamp | 3 | 80 | 240 | nook wing chair 31, lamp 6 |
| Two oak-slat rafts at +24 with hangers | 2 | 140 | 280 | Raft.raft 64 to 220 |

Zone total: 4380 parts, 37 Lights (with 5 per raft: 4 spots and 1 hidden cove SurfaceLight under it), 60 Seats.

Zones total: 33034 parts, 196 Lights, 612 Seats. Items placed: 175.
Checks on the drawn layout: least gap between groups 6.00, least distance to J's face 16.5, least distance to the tower axis 50.1; failures: none.

A raft's uplight is counted in section 6, not in the zone totals. The island bar's 14 pendants are Glow shades over 10 Lights.

## 5. The ring (only if D1 is accepted)

| Kind | Count | Parts | Restaurant counterpart |
|---|---|---|---|
| Oak bench, 3-seat, in the strip 21 to 24 from J | 12 x 41 | 492 | `Dining` built-in oak bench 41 |
| Telescope at the post line | 8 x 20 | 160 | Portal ends: telescopes |
| Seokdeung (stone lantern, one fire-coloured light each) | 12 x 12 | 144 | `StreetKit` seokdeung |
| Inside each doorway: two slat screens and a mat | 4 x 40 | 160 | `Fitout.slatScreen` 15 |
| **Ring total** | | **956** | |

The trees stand 12 to 20 from J and the posts 25 from it (5 inside the edge), so the benches' strip is clear of both
by the study's own numbers; the hedges are outside the outline. Exact places are fixed against b6's tree rows and
b7's garden detail at the build, agreed with b7.

## 6. Part estimate, Lights and share

| | Parts | Lights |
|---|---|---|
| Construction (section 4) | 6,287 | 44 (22 hidden cove SurfaceLights in the lining, 8 at the ceiling, 12 in the lantern cloud, 2 at the concierge) |
| Furniture, eight zones | 33,034 | 196 |
| Raft uplights (one hidden SurfaceLight on each raft's top, washing the roof) | 0 | 16 |
| **The room** | **39,321** | **256** |
| The ring (D1) | 956 | 12 |
| **With the ring** | **40,277** | **268** |

- **How it was got:** bottom-up. The layout is drawn group by group (the render), each group's parts are the sum of
  its pieces at the restaurant's measured part count per piece, and the zone tables above are those sums. No density
  figure set a count.
- **Cross-check against the restaurant's density:** the room comes to 28.6 parts per 100 square studs over its
  137,400; the eight furnished zones (about 101,000 square studs without the routes and the court) to 33. The
  restaurant measures 46 overall, 35 in the Portal, 29 to 39 in ECLIPSE, 41 in the glass bar, 45 to 60 in UMBRA. The
  difference from 46 is the kind of furniture, not its fineness: a 6-top grill table with chairs and settings is 427
  parts on about 280 square studs, and a lounge group is 118 to 196 on about the same. Every piece here is built to its
  restaurant counterpart's part count.
- **Share:** I ask for **43,000 parts** (40,277 plus about 7% for the joints with b6's shell, thresholds and the new
  kinds' estimates). The headroom is 750,000 less 397,491 less b7's 17,900, about 334,600: this floor is 12.9% of it.
  An even sixth would be about 55,800.
- **Lights:** 268 with the ring, against the restaurant's 459. No rule caps Lights; the count is reported for the
  director. All are the house colour 255,196,140 (the seokdeung's fire 255,156,84), hidden except the pendants, the small brass lamps of D4
  and the hanji lanterns (README section 9), and cast no shadows except the rafts' spots.
- **Seats:** 672 in the room (612 in the zones, 60 in the bench niches), 36 on the ring.

## 7. Boundaries

- **b6** (agreed by message): one `Fitout` element kind and the registration are b6's skeleton; my package owns only
  `src/game/fitout/gust_sky.rs`, its folder and its tests. One element per zone:
  `seoul.towers.facade.towers.Gust.fitout.SkyFloor.<zone>.0`, model `Gust.SkyFloor.Fitout.<zone>`; no row joins an
  existing element. Rows carry parts (box, wedge, cylinder, ball, full angles), the collide, seat and shadow flags, and
  Lights through `GameLight`. Finishes are existing entries only (the house's `P:` keys the lift lobby uses and
  `Kit.SeoulTowers`); the key list is checked with b6 before the build, and a missing one is a question to the
  director, never a new value. b6 keeps the slab, the warm panels, the lobby, its shell, the roof, and (D1) the cut,
  portals and guard. Call panels and directory plates are the lifts runtime's. Still to agree with b6: the 0.2 floor
  finish meeting the lobby's floor at the mouth, and the shell's faces (I build nothing on them).
- **b7:** its T6 rafter ends are under the roof's eave, outside J. On the ring, its garden detail and b6's trees and
  hedges stay as they are; my pieces keep out of them.
- **Show fixtures:** the roof's lip ring (html 614) and every show-hashed file are untouched; nothing of mine is
  outside J but the ring's furniture, at floor level.
- **gust-lobby:** no shared stop. We share GUST's titanium accent and the furniture kinds.
- **A shared furniture kit:** the six packages will each need the same chairs, sofas, tables, counters and planters.
  Six copies would be six owners of one idea. Proposed to the director: one `src/game/fitout/kit` module of piece
  constructors (Rust counterparts of `Furniture`, `Fitout`, `Props`), with one owner named by the director, built
  before the zone packages.

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/gust_sky.rs` and `gust_sky/`: `frame.rs` (J's frame and the reserved
  volumes: lobby and shell, the mouth's walk, avenues, court, promenade, doorways, raft headroom), `layout.rs` (the
  placement table of section 4, the render's), `lining.rs`, `ceiling.rs`, `floor.rs`, `court.rs`, one file per zone
  (`bar.rs`, `listening.rs`, `lounge.rs`, `library.rs`, `garden.rs`, `tea.rs`, `games.rs`, `rooms.rs`), `ring.rs`,
  `lights.rs`, and `check.rs` (the local assertions: inside J, the reserved volumes clear, 6 between groups).
- `tools/rs/seoul-facades/tests/fitout_gust_sky.rs`.
- Piece constructors new to the game (piano, pool table, baduk table, telescope), in the shared kit if there is one.
- `docs/builders/gust-sky.md` (my area file), and at the turn a README section 33.4 paragraph for the floor.

Construction architecture (`docs/ops/rules.md`): the reserved volumes come first and groups are placed against them;
one fingerprinted element per zone; local checks as assertions; only a visible failure blocks; no fix-up loops.

## 9. Open items for the director

1. D0 to D4 above.
2. The shared furniture kit and its owner.
3. A sound zone or ambience for the floor (no owner).
4. From b6, pending: the lobby mouth's side and the shell's size (the court's ring, desk and planters move with them); whether the ring's edge guard runs the whole perimeter.
