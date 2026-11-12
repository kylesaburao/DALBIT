# gust-sky: GUST's SkyFloor fit-out plan (brief 64 items 32 and 33, step 1)

**Withdrawn** (brief 64 item 35, the user, 2026-11-12): GUST's junction storey is MOONLIGHT's new home; see
`docs/detail-notes/66/move-plan.md`. Kept as a record only.

Plan only; no code. Render: [`skyfloor-plan.svg`](skyfloor-plan.svg) (one floor, so one render). Sources: the crate at
main cef14d3b7, the accepted study `docs/detail-notes/64/facade-3d.html` (html line numbers as at main b6a96f5a4), MOONLIGHT read-only (a `studio-reader`
helper), an offline count of `Build.building` on the repo's mock (a helper; 54,914 parts, 459 Lights), and b6's seam
message for the six fit-out builders.

## 1. The floor as built

- **GUST has one lift stop above the street:** `SkyFloor`, on the core bank, at z 2,001 (storey 150;
  `studio/context/SeoulPlanTowers.luau` lift rows). The lift's label for it is Kit's 전망대 SKY DECK.
- **The room:** the junction storey J, block 2's outline inset 30 (html 760): an octagon 435 x 325 with chamfer legs of
  40.2, about 138,100 square studs, about 137,400 of it reachable. Floor: block 2's soffit slab, top at 2,001 (html
  826). Head: the junction roof slab's underside at 2,092 (html 839). Clear height 91.
- **The walls:** the study's warm prism (html 836), lowered hollow as one 0.5 Neon `TowerWarm` panel per face, colliding,
  with no opening and no glass. The room is sealed and opaque.
- **Inside it today:** the `LiftLobby` only (37 parts, 23.5 x 30 x 14.5, 2 SpotLights) at the tower axis. No columns, no
  core, no other interior part (measured in MOONLIGHT: 1,368 parts in the storey's height band, all exterior or terrace
  shell but the lobby).
- **Outside it:** the planted ring on block 2's top at 2,001, 30 wide, under the junction roof (the study: "no part of
  the terrace is open to the sky", html 837): 46 trees with their trunks in the strip 12 to 20 from J and crowns of radius 6 to 12 (html 738 to 747, 285; b6 builds them as real trees, b7 adds soil rings and shrubs), titanium posts 5 inside the edge (html 842 to 844), and a
  hedge on each main face 8 outside the outline, on the band (html 831; fbox's depth runs outward). No player can reach
  it today. b6 found a 5-high metal edge guard on the band's outer edge in MOONLIGHT (140 long on band-2-3-5, shorter
  strips on other faces); whether it runs the whole perimeter is to be checked.
- **On J's faces, outside:** bronze posts at about 32 on every face, one at each short main face's middle and each
  chamfer face's middle (html 850), and on each main face two X braces whose feet stand 5 either side of the face's
  middle (html 851 to 858).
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
| D1 | **Doorways to the planted ring** (the user's item 32 names "the sky terrace sections"; on GUST the roofed ring is the terrace the study draws). The stop is the SKY DECK, but the room has no view and the ring can't be reached. Cutting the warm prism reshapes a study piece, and a walkable ring makes a new fall edge about 1,600 studs round. | Open it, as one package with four owners: (a) b6 cuts four doorways, 14 wide by 12 high (the accepted portal's size, not the restaurant's 10-high doors), one on each chamfer face of J, centred at a quarter point of the face, so the cut takes only the warm panel and clears the face's posts by about 6 (html 850; the main faces' middles carry brace feet, and the short ones a post), each in the portal design the user accepted for SKY GATE's terrace stops (item 23); (b) b6 completes the band's 5-high edge guard round the whole perimeter (b6 agreed by message: "If the user says yes, the cut and the guards are mine"; their parts are b6's to estimate and are not in my figure); (c) the ring gets updraft edges, the house's one jump-prevention measure (README section 32), from the updraft's owner, whom the director names; (d) I furnish the ring (section 5), placing against b6's tree rows and b7's garden detail. The ring's walk is a garden path, not a primary route: 9.7 clear between J's posts (which stand 2.3 out from the face) and the trunks' line at 12, above the 6 an aisle needs and under a primary route's 12, since the study fixes both lines. **Before the director asks the user**, b6 confirms its built trees leave the doorways' 12 of headroom over that walk (the study's own stand-in crowns, radius 6 to 12 on trunks from 12 out, would cover it). **If they don't**, the fallback is landings only: each doorway opens onto a 14 x 12 landing, which the study's 12-clear trunk line keeps free, with one bench and two seokdeung at its sides and no walk round the ring (about 300 parts in place of 956). If the answer is no, the room stays sealed and section 5 drops (956 parts, 12 Lights). |
| D2 | **One level.** The study's bronze ring at mid-height is commented "the floor between the storey's two levels" (html 846). It draws no interior. | One floor at 2,001 under the full 91, as the restaurant's main floor is one volume with rafts. No mezzanine. |
| D3 | **Signs.** The floor needs a directory at the lift and a name at each zone (the restaurant has its wordmark, directory board and table numbers). Rows carry no SurfaceGui today; b6's word to the six builders is to put signs to the director as an open item, "not a workaround", so this plan builds no letters from parts. | The director assigns the sign rows (`seoul-core`, b5's, plus the Luau reader) as their own item. When rows can carry text I add the carriers (a directory board in the court, a brass plate on a post at each zone: 9 parts for the board and 5 for each of the 8 plates, 49 in all, inside my asked share but in no total below) in screen spacing (`Kit.Display`). Until then the floor has no signs, which I report as a placeholder. |
| D4 | **Visible light fixtures** (a house rule, not the study). README section 9 allows hoods and pendants, "a few small brass lamps" and the main floor's one hanji lantern as visible fixtures, and keeps chandeliers to UMBRA. A 91-high hall has no low ceiling to hide light in. | No chandeliers. Hidden light on the rafts (spots and a cove each), in the lining, under counters and screens. Visible: hooded pendants over the bar, card tables and pool tables; one small brass lamp per lounge group, as the bar lounge has one per booth (45: 12 clusters, 10 sofa groups, 13 wing-chair pairs, 6 booths, 4 banquette sides); a lantern in each of the 4 cabanas; and the court's cloud of 60 hanji lanterns (12 Lights among them). If the answer is no, the lamps and the cloud go, and the rafts' spots carry the zones. |

Additions the study doesn't draw (item 20, "added for the game"): everything in sections 4 and 5. None moves, resizes
or hides a study piece from outside: the lining stands inside the warm panels, which stay as lowered.

## 3. Programme

**GUST SKY DECK, a sky lounge for adults**: one hall under the 91-stud roof, zoned the way the restaurant's main floor
is (README section 3: "Dining zones are defined by floating oak-slat rafts"), with oak rafts at +24 over each zone.
Quiet future, one warm light colour (fire, the house's one exception, in the seokdeung and cabana lanterns), hidden
architectural light (README sections 1 and 9). GUST's signature metal is
titanium (item 19); brass stays the thin-line trim.

The layout is drawn in J's own frame: u along its long axis, v across, the tower axis at (0, 0). The zone
rectangles below are nominal: at the four chamfers each is clipped by the line 16 inside J's face (lining 4,
promenade 12), and nothing is placed past it.

| Place | Where (u, v) | What it is |
|---|---|---|
| Arrival court | a circle of radius 50 round the axis | The lift shell (b6's), a 12-wide ring round it (to radius 34.7 for the provisional 30 x 34 shell), the concierge desk (20 x 5, set tangent beyond the ring, 15.7 from the provisional shell, 75 degrees round from the mouth and clear of its 12-wide walk), three maples in planters, a cloud of 60 hanji lanterns hung from the ceiling beams over it, the lowest at +30 (above the rafts' line and any walker), none over the lift shell's footprint or within 2 of it |
| Long avenue, cross avenue | v -7 to 7; u -7 to 7 | Two 14-wide primary routes from the court to the promenade at the four main faces |
| Promenade | 4 to 16 inside every face | A 12-wide primary route round the whole room, along the lining's bench niches, passing the four doorways of D1 |
| Bar | u 10 to 104, v 10 to 146 | An island bar (60 x 24 with a staff well, 28 stools), high-tops, cocktail groups, sofas |
| Listening lounge | u 110 to 201, v 10 to 146 | A low stage with a grand piano, U booths, banquettes, cocktail groups |
| Lounge | u -104 to -10, v 10 to 146 | Lounge clusters and sofa groups on rugs, wing chairs |
| Library | u -201 to -110, v 10 to 146 | Freestanding shelving, reading tables, wing chairs |
| Garden court | u -104 to -10, v -146 to -10 | A reflecting pool, maples, stone benches, cabanas, loungers |
| Tea house | u -201 to -110, v -146 to -10 | A raised oak platform, 80 x 100, one 1-stud riser up, with 20 sobans and floor cushions; byeongpung, slat screens and sideboards along its two outer rims (away from the avenue and from the garden court); entered by a 12-wide step on its avenue side and a 6-wide step on its garden-court side; a tea counter beyond its far side, toward the promenade |
| Games | u 10 to 104, v -146 to -10 | Card tables, pool tables, baduk tables, a service bar |
| Private rooms | u 110 to 201, v -146 to -10 | Four screened rooms (26 x 22, ceilings at 14, no raft over them, each with an 8-wide, 10-high doorway onto the 14-wide corridor between them), a restroom block (two 6-wide, 10-high doorways onto a 12-wide corridor), a waiting group |
| The ring (D1 only) | 30 wide round J | 12 oak benches in the strip 20 to 23 from J, at the edge posts' mid-spans; 8 telescopes at the post line; 12 seokdeung, three by each doorway, also in the 20 to 23 strip; the walk is the 9.7 between J's posts and the trunks' line, where the study puts no trunk |

**Clearances (README section 4), held by construction:** the avenues, the court ring, the promenade and the mouth's
12-wide walk are reserved first; every group is placed against them. The render shows every group, the rafts, the room doors and the bench niches. On the drawn layout (175 groups): least gap
between groups 6.00, every group at least 16.5 from J's face (lining 4, promenade 12), nothing within 50 of the axis
but the court's pieces, nothing in an avenue. README section 4's flood over a 0.5 grid from the court reaches every
group at aisle width 6, and at primary width 12 every zone and the corridors outside each private room's and the
restroom block's doors. The doors themselves are 8 wide (private rooms, the house's inner-door width) and 6 wide
(restrooms), README section 2's widths. Groups are spaced evenly between the reserved routes, not on the plate's
4-stud planning grid (README section 2): J has no columns or grid lines and stands turned against the plan, so its
module is the study's 32-stud post pitch, which the lining's bays, the niches and the ceiling beams follow (recorded
as not applicable to the furniture, as UMBRA's clusters are off grid). No columns stand in J. Seating groups float off the walls; the only
wall-backed seats are the lining's built-in bench niches, the restaurant's built-in kind.

**Not in the programme:** no kitchen, no ordering, no NPCs, no music zone, no new runtime. Seats are the rows' seat
flag. A sound zone or ambience for this floor has no owner; it is reported to the director as an open item, not built.

## 4. What gets built in the room

Parts per piece are the restaurant's own, counted offline per constructor; "new kind" marks a piece the restaurant
has no counterpart for, estimated from its nearest kin.

**Construction (the room's own architecture)**

| Kind | Count | Parts | Restaurant counterpart |
|---|---|---|---|
| Wall lining, one bay per post bay of the study (11 on each long face, 8 on each short face, 2 on each chamfer face: 46, at 28.4 to 32.2), with a hidden cove SurfaceLight at the head of the slat screen in every second bay (23): concrete skirting, an oak slat screen to +24 at the restaurant's 0.8 pitch (40 slats) on a backing, two brass rail lines, a crown, 8 oak fins from +24 to the roof with the warm panels glowing between them, a concrete pilaster with two titanium rings | 46 bays x 56 | 2,576 | `Architecture` panelling (slats, reveals, caps), `panelField` 66 to 127 per field |
| Built-in oak bench niche in the lining (3 seats): 4 on each main face, 1 on each chamfer face beside its doorway | 20 x 41 | 820 | `Dining` built-in oak bench, 3-seat, 41 |
| Hanging scrolls on the lining | 8 x 58 | 464 | `Props.frame` scroll 58 |
| Service stations built into lining bays (sideboard, ware) | 8 x 64 | 512 | service station 19 plus 45 ware |
| Floor finish 0.2 over the slab: 16 x 16 warm-stone tiles on the routes and court (about 134), oak-board and black-stone fields in the zones (about 395), brass inlay lines at the avenues' edges and the court's ring (about 60), thresholds | | 650 | `Surfaces.tileField` (HWA's 16 x 16 tiles), `boards` |
| Ceiling under the roof slab: oak beams at 32 both ways, their tops against the slab's underside at +91 (a declared contact, the face buried) (23); a coffer panel set 2 below the slab and four reveal lines in each of the 140 cells, so no face lies in the slab's plane (700); hidden cove lines (37) | | 760 | UMBRA's coffers: 136 parts for 16 coffers (`cofferReveals`), `Fitout.cove` |
| Lantern cloud over the court: 60 hanji lanterns on rods | 60 x 4 | 240 | the main floor's hanji lantern (light inside paper) |
| Court: concierge desk 20 long (counter 72, back shelf 22, props 30), 3 planters (108), floor inlay (40) | | 272 | `Fitout.barCounter` 3.6 per stud; `Hall.planter` 36 |
| **Construction total** | | **6,294** | |

Doors and frames are in the private rooms and the restroom block (below) and, with D1, b6's four portals. At each
doorway the lining's bay is a door bay: b6's portal stands in the warm panel, and the jambs, head and threshold
through the lining's 4 of depth are mine, in place of that bay's slat screen and within its 56 parts. The 20 niche bays are also counted at the full 56 although
a niche replaces part of the bay's screen, so the lining's figure is high by up to about 800. Each private-room and
restroom doorway has its frame and a screen leaf built parked open; they don't move, because the house's `DoorSwing`
works on `Dalbit.Building` only (open item 4). Rails: the
brass foot rails of the bar, ledges and counters; the ring's guard is b6's. Screens: the lining's slat screens, the
tea house's byeongpung and slat screens, the rooms' kumiko fronts.

**Furniture, by zone** (counts are the drawn groups)

**Bar**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Island bar 60 x 24: 168 studs of counter 3 deep, a 48 x 4 double-sided back-bar down the middle of the well (staff aisles 7 each side, a flap at one end), 28 round bar stools, 14 pendants (10 Lights) | 1 | 2161 | 2161 | 10 | Fitout.barCounter 3.6 per stud, Fitout.backBar 41 + 60 bottles + 82 under-bar, Furniture barStool 40, Fitout.downlight 5 |
| High-top with 2 stools | 10 | 111 | 1110 | 0 | Furniture.highTop 111 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | 0 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Leaning ledge with brass foot rail | 2 | 60 | 120 | 0 | Fitout.ledge 26 to 78 |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 2 | 196 | 392 | 2 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 4535 parts, 22 Lights, 76 Seats.

**Listening lounge**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Low stage (one riser): platform, grand piano and bench, monitors, mic stands, slat backdrop, 4 hidden spots in the raft over it | 1 | 230 | 230 | 4 | new kind (piano); Fitout.slatScreen 15 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 10 | 118 | 1180 | 0 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| U booth, tufted, 9 seats, table, props, one table lamp | 6 | 200 | 1200 | 6 | Fitout.booth 181 to 184, props 18 |
| Back-to-back banquette runs, 9 seats and 3 tables each side, one lamp each side | 2 | 636 | 1272 | 4 | Fitout.banquette 248 to 280, props |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 4162 parts, 24 Lights, 121 Seats.

**Lounge**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 8 | 174 | 1392 | 8 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 5 | 196 | 980 | 5 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Wing-chair pair with side table and lamp | 4 | 80 | 320 | 4 | nook wing chair 31, lamp 6 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | 0 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 3444 parts, 27 Lights, 92 Seats.

**Library**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Freestanding double-sided shelving with books and objects | 12 | 290 | 3480 | 0 | Fitout.wallShelves 22 to 57 plus about 105 props, per side |
| Reading table: 4 Korean modern chairs (lit from the shelving and the raft) | 9 | 222 | 1998 | 0 | Furniture.koreanChair 48, table 30 (inferred) |
| Wing-chair pair with side table and lamp | 5 | 80 | 400 | 5 | nook wing chair 31, lamp 6 |
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 2 | 174 | 348 | 2 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 6506 parts, 17 Lights, 54 Seats.

**Garden court**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Reflecting pool: stone curb, water, stepping stones, rock and moss groups, 4 hidden lights under the curb | 1 | 100 | 100 | 4 | Portal garden; TowerWater |
| Dark-stone bench | 4 | 12 | 48 | 0 | Portal long dark-stone benches |
| Cabana: oak frame, cream fabric, floor cushions, low table, one fire-coloured lantern | 4 | 120 | 480 | 4 | Portal cabanas (count estimated) |
| Planter with a Korean maple | 14 | 36 | 504 | 0 | Hall.planter 36 |
| Two oak loungers, umbrella, side table | 4 | 82 | 328 | 0 | Portal ends: oak loungers, umbrellas |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 2 | 196 | 392 | 2 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 2132 parts, 20 Lights, 52 Seats.

**Tea house**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Raised oak platform, one 1-stud riser: deck; along its outer rims (the two away from the avenue and the garden court) 6 byeongpung, 10 slat screens (6 hidden lights at their feet) and 3 sideboards; a 12-wide step and shoe shelves on its avenue side, a 6-wide step on its garden-court side | 1 | 636 | 636 | 6 | core-side floor-seating platform; byeongpung 30; slatScreen 15; sideboard 27 + 45 ware |
| Soban with 4 floor cushions and a tea set | 20 | 64 | 1280 | 0 | main-floor sobans and floor cushions |
| Tea counter: 36 studs, back-bar, 6 square counter stools, 3 hidden lights under the counter and shelves | 1 | 510 | 510 | 3 | Fitout.barCounter 129, backBar 183, communal counterStool 33 |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 2706 parts, 19 Lights, 86 Seats.

**Games**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Card table: 4 armchairs, props, a hooded pendant over | 8 | 269 | 2152 | 8 | UMBRA card table; armchair 54; Fitout.downlight 5 |
| Pool table with rack and cues, 3 pendants | 3 | 85 | 255 | 9 | new kind |
| Baduk table: 2 chairs, board, bowls and stones | 6 | 150 | 900 | 0 | new kind; koreanChair 48 |
| Counter ledge with 3 counter stools | 3 | 186 | 558 | 0 | Dining.windowLedge 186 |
| Service bar: 36 studs, back-bar, 6 round bar stools, 3 hidden lights under the counter and shelves | 1 | 552 | 552 | 3 | Fitout.barCounter 129, backBar 183, barStool 40 |
| Cocktail group: 3 club lounge chairs, legged low table, table props | 4 | 118 | 472 | 0 | Fitout.loungeChair 26, Fitout.loungeTable 22, props 18 |
| Oak-slat raft at +24 with hangers, 4 spots and 1 hidden cove SurfaceLight under it | 2 | 140 | 280 | 10 | Raft.raft 64 to 220 |

Zone total: 5169 parts, 30 Lights, 71 Seats.

**Private rooms**

| Kind | Count | Parts each | Parts | Lights | Restaurant counterpart |
|---|---|---|---|---|---|
| Private room: walls with slats, rails, skirting, crown; kumiko front; door and frame; coffered ceiling; U booth; sideboard; byeongpung; coat rack; 4 recessed downlights; scroll | 4 | 684 | 2736 | 16 | HWA private rooms: panelField 66 to 127, Fitout.screen 56 to 119, booth 182, cofferReveals |
| Restroom block: 2 rooms, doors and frames, vanities, mirrors, stalls, 4 recessed downlights | 1 | 500 | 500 | 4 | restaurant restrooms (4 doors, 6 wide) |
| Sofa group: 2 sofas, 2 chairs, low table, rug, props, floor lamp | 1 | 196 | 196 | 1 | Fitout.sofa 35, loungeChair 26, loungeTable 22, Fitout.rug 24, props 18, lamp |
| Wing-chair pair with side table and lamp | 1 | 80 | 80 | 1 | nook wing chair 31, lamp 6 |
| Lounge cluster: 4 chairs, rug, low table, props, table lamp | 2 | 174 | 348 | 2 | clusterSeats 150, props 18, Fitout.lamp 6 |
| Wing-chair pair with side table and lamp | 3 | 80 | 240 | 3 | nook wing chair 31, lamp 6 |

Zone total: 4100 parts, 27 Lights, 60 Seats.

Zones total: 32754 parts, 186 Lights, 612 Seats. Items placed: 175.
Checks on the drawn layout: least gap between groups 6.00, least distance to J's face 16.5, least distance to the tower axis 50.1; failures: none.
Reachability (README section 4's flood over a 0.5 grid from the court, on this layout): at aisle width 6, every group is reached; at primary width 12, every zone and the corridor outside each private room and the restroom block is reached, and the groups deeper inside a zone are reached by its 6-wide aisles.

A raft's uplight is counted in section 6, not in the zone totals. The island bar's 14 pendants are Glow shades over 10 Lights. The private rooms have their own ceilings at 14 and no raft.

## 5. The ring (only if D1 is accepted)

| Kind | Count | Parts | Restaurant counterpart |
|---|---|---|---|
| Oak bench, 3-seat, in the strip 20 to 23 from J, at the edge posts' mid-spans | 12 x 41 | 492 | `Dining` built-in oak bench 41 |
| Telescope at the post line | 8 x 20 | 160 | Portal ends: telescopes |
| Seokdeung (stone lantern, one fire-coloured light each), three by each doorway | 12 x 12 | 144 | `StreetKit` seokdeung |
| Inside each doorway: two slat screens and a mat | 4 x 40 | 160 | `Fitout.slatScreen` 15 |
| **Ring total** | | **956** | |

The edge posts stand 23.5 to 26.5 from J (html 842 to 844) and the benches and seokdeung stop at 23, each at a mid-span between
two posts (about 30 from either). The trees' trunks stand 12 to 20 from J, but their crowns (radius 6 to 12) reach over
the route and the bench strip, and b7 adds soil rings and shrubs. So the ring's pieces are placed keep-out first: each
of b6's tree rows and b7's rows reserves its trunk, soil ring, shrubs and any crown lower than the doorways' 12; the walk
(from J's posts to the trunks' line) and each piece are placed against those volumes, and a bench whose mid-span is taken moves to the
next free one. The counts above are therefore the most the ring takes. To be checked with b6 before the build: that
its trees leave 12 of headroom over the walk; if they don't, the walk can't hold and D1 goes back to the
director before anything is cut.

## 6. Part estimate, Lights and share

| | Parts | Lights |
|---|---|---|
| Construction (section 4) | 6,294 | 45 (23 hidden cove SurfaceLights in the lining, 8 at the ceiling, 12 in the lantern cloud, 2 at the concierge) |
| Furniture, eight zones | 32,754 | 186 |
| Raft uplights (one hidden SurfaceLight on each of the 14 rafts' tops, washing the roof) | 0 | 14 |
| **The room** | **39,048** | **245** |
| The ring (D1) | 956 | 12 |
| **With the ring** | **40,004** | **257** |

- **How it was got:** bottom-up. The layout is drawn group by group (the render), each group's parts are the sum of
  its pieces at the restaurant's measured part count per piece, and the zone tables above are those sums. No density
  figure set a count.
- **Cross-check against the restaurant's density:** the room comes to 28.4 parts per 100 square studs over its
  137,400; the eight furnished zones (about 101,000 square studs without the routes and the court) to 32. The
  restaurant measures 46 overall, 35 in the Portal, 29 to 39 in ECLIPSE, 41 in the glass bar, 45 to 60 in UMBRA. The
  difference from 46 is the kind of furniture, not its fineness: a 6-top grill table with chairs and settings is 427
  parts on about 280 square studs, and a lounge group is 118 to 196 on about the same. Every piece here is built to its
  restaurant counterpart's part count.
- **Share:** I ask for **43,000 parts** (40,004, the 49 sign carriers of D3, and about 7% for the joints with b6's shell, thresholds and
  the new kinds' estimates; b6's portals and guard for D1 are not in it). The headroom is 750,000 less 397,491 less b7's 17,900, about 334,600: this floor is 12.9% of it.
  An even sixth would be about 55,800.
- **Lights:** 257 with the ring, against the restaurant's 459. No rule caps Lights; the count is reported for the
  director. All are the house colour 255,196,140, hidden except D4's pendants, lamps and lanterns; the seokdeung and the 4 cabana lanterns are the fire colour 255,156,84, as the restaurant's are, and cast no shadows except the rafts' spots.
- **Seats:** 672 in the room (612 in the zones, 60 in the bench niches), 36 on the ring.

## 7. Boundaries

- **b6** (agreed by message): one `Fitout` element kind and the registration are b6's skeleton; my package owns only
  `src/game/fitout/gust_sky.rs`, its folder and its tests. One element per zone, its id in the crate's form (`ElementId::new(tower, kind, b, f, t)`, numbers only: b the stop, f the zone, as b6's
  skeleton fixes them), its model `Gust.SkyFloor.Fitout.<zone>`; no row joins an
  existing element. Rows carry parts (box, wedge, cylinder, ball, full angles), the collide, seat and shadow flags, and
  Lights through `GameLight`. Finishes are existing entries only (the house's `P:` keys the lift lobby uses and
  `Kit.SeoulTowers`); the key list is checked with b6 before the build, and a missing one is a question to the
  director, never a new value. b6 keeps the slab, the warm panels, the lobby, its shell, the roof, and (D1, agreed by
  message) the cut, portals and guard. Call panels and directory plates are the lifts runtime's. Still to agree with b6: the 0.2 floor
  finish meeting the lobby's floor at the mouth, and the shell's faces (I build nothing on them).
- **b7:** its T6 rafter ends are under the roof's eave, outside J. On the ring, its garden detail and b6's trees and
  hedges stay as they are; my pieces keep out of them.
- **Show fixtures:** the roof's lip ring (html 841) and every show-hashed file are untouched; nothing of mine is
  outside J but the ring's furniture, at floor level.
- **gust-lobby:** no shared stop. We share GUST's titanium accent and the furniture kinds.
- **A shared furniture kit:** the six packages will each need the same chairs, sofas, tables, counters and planters.
  Six copies would be six owners of one idea. Proposed to the director: one `src/game/fitout/kit` module of piece
  constructors (Rust counterparts of `Furniture`, `Fitout`, `Props`), with one owner named by the director, built
  before the zone packages.

## 8. Files I'd add

- `tools/rs/seoul-facades/src/game/fitout/gust_sky.rs` and `gust_sky/`: `frame.rs` (J's frame and the reserved
  volumes: lobby and shell up to the ceiling, the mouth's walk, avenues, court, promenade, doorways, 10 of headroom
  under every raft, and 30 under the lantern cloud), `layout.rs` (the
  placement table of section 4, the render's), `lining.rs`, `ceiling.rs`, `floor.rs`, `court.rs`, one file per zone
  (`bar.rs`, `listening.rs`, `lounge.rs`, `library.rs`, `garden.rs`, `tea.rs`, `games.rs`, `rooms.rs`), `ring.rs`,
  `lights.rs`, and `check.rs` (local, blocking: inside J, the reserved volumes clear, 6 between groups, and README section 4's
  flood: every seat group reached at 6, every zone and door corridor at 12; "at least 6" is tested with the crate's
  length tolerance, since the layout's least gap is 6.00 by design).
- `tools/rs/seoul-facades/tests/fitout_gust_sky.rs`.
- Piece constructors new to the game (piano, pool table, baduk table, telescope), in the shared kit if there is one.
- `docs/builders/gust-sky.md` (my area file), and at the turn a README section 33.4 paragraph for the floor.

Construction architecture (`docs/ops/rules.md`): the reserved volumes come first and groups are placed against them;
one fingerprinted element per zone; local checks as assertions; only a visible failure blocks; no fix-up loops.

## 9. Open items for the director

1. D0 to D4 above; within D1, the updraft edges' owner.
2. The shared furniture kit and its owner.
3. A sound zone or ambience for the floor (no owner).
4. Working door leaves for the private rooms and restrooms: built parked open; moving ones need `DoorSwing` to serve
   `DalbitSeoul`, which has no owner in this plan. Proposed: leave them parked open.
5. From b6, pending: the lobby mouth's side, the shell's size and its top (b6's seam message says floor to the storey's
   ceiling; nothing of mine closes a gap over it) (the court's ring, desk and planters move with them); whether the ring's edge guard runs the whole perimeter.
