# 5c3 part budget (survey for b2)

Written by "budget", a read-only survey subagent, for b2 (the 5c3 builder). Offline, with no Studio calls.
Sources: brief 08 §2 items 1, 2, 7–10, §3 and §5 (origin/main), the catalogue 08b, README §5, §11, §12 and §18
(origin/main), the mirrors in `studio/build/` on `5c3-layout` (Build.luau, Furniture, Fitout, Props, Raft),
`docs/detail-notes/surveys/furniture-catalogue.md` (5b-era per-piece counts, matched to the snapshot),
`5c1.md`, `5c1-w2-report.md`, and 5c2's `furniture-design.md` and `build-design.md`.

**Status of the numbers.** Every "proposed" figure is an estimate. Each is built from 5c1's measured
families or 5c2's block-by-block outlines, plus my own outlines for pieces neither phase designed. Before b2
builds a zone, it should confirm each family with an unparented build. Peer counts: **restrooms' estimates (restrooms, lobbies, stair, signs) and extras' (hall, kitchen, portal and
effects, its recommended set) are used in §3, §5 and §7**, marked where they replace mine; nothing had arrived
from "dining", so the tables and seats use the current layout (README §5/§18). Use §6 to re-total when their counts arrive.

## 1. Baseline and headroom

| | Parts | Source / arithmetic |
|---|---|---|
| 5c1 final Building | 13,178 | README §18, 5c1.md (13551 / 766342801) |
| 5c2 projected delta, as the doc states it | about +15,500 (range 13,500–19,000) | furniture-design §0 and §9; build-design §6.4 |
| 5c2 delta, recomputed | **about +15,350** | see below |
| **Dalbit after 5c2** | **about 28,530** | 13,178 + 15,350 |
| Context | 8,930 | brief §3 |
| **Total after 5c2** | **about 37,460** | 28,530 + 8,930 |
| Cap | 80,000 | brief §3 (Dalbit's own cap is 71,070) |
| **5c3 headroom** | **about 42,500** | 80,000 − 37,460 = 42,540 |
| 5c3 headroom if 5c2 lands at its high end | about 38,900 | 80,000 − (13,178 + 19,000 + 8,930) |

**Was +15,500 revised after rounds 4 and 5?** The doc's figure wasn't, but rounds 4 and 5 barely move it:
- Round 4's pieces were already in the estimate. Furniture-design §4 holds the piano (90), the library wall
  (400), the fireplace (30) and the gramophone (40) as estimated before they were placed, and §3.2 holds the
  duct (55). Placing them added no new pieces.
- Item 21 is the only change after the doc:
  - the floor-seating platform replaces one 4-top: −257 (furniture-design §3.1: a table, 4 chairs and a hood);
  - the platform, soban and 4 cushions: +62 (build-design step 3);
  - the soban's grill and its hood on a rod: about +35 (a grill well of about 12, a hood of 19, a rod), and
    +2 lights.
  - Net: 15,500 − 257 + 62 + 35 ≈ 15,340.
- Cross-check: build-design's step deltas add to 15,280 (steps 3–13: 4,300 + 690 + 1,950 + 520 + 1,450 +
  340 + 690 + 750 + 4,300 + 290), plus about 50 for step 1. That is about 15,330.
- Taken as **+15,350**. The doc's own range (13,500–19,000) still holds; most of the swing is I2 panelling,
  books, settings and lounge chairs.

## 2. Current state of 5c3's zones (README §18, cross-checked against the code)

| Zone (README §18) | Parts | What is in it now |
|---|---|---|
| Main/Furniture (Systems.Main) | 64 | the 2 slice grill tables (32 each) |
| Main/Hall + Props | 59 + 8 | host desk and wordmarks, DJ, channels and cubes, 4 standing tables (3 each); DJ gear, menus |
| Main/Lounge | 56 | 4 sofas (8 each), 2 tables (2 each), 2 lamps (2 each), tree on plinth (16) |
| Main/Dining + Props | 930 + 390 | core-side and north rafts (about 180), 20 chair tables (32 each), 4 banquette tables (26 each), the banquette (6); 26 settings (15 each) |
| Main/Kitchen + Props | 89 + 170 | raft, counters, cooking line, trough hood, island, pass, butcher case, counter wall, upstand, shelves; pans, meat, boards, plates, bottles |
| Portal (system: slice cabana and grill) | 29 + 32 | 1 cabana, 1 terrace grill |
| Portal/Terrace + Props | 160 + 90 | 5 terrace grills (32 each); 6 settings (15 each) |
| Portal/Lawn | 58 | 2 cabanas (29 each) |
| Portal/Garden | 300 | 11 planters (trough 7 + tree 15), 10 loungers (4 each), 2 benches (9 each) |
| EastWing/Dining + Props | 378 + 120 | the wing raft (about 122), 8 grill tables (32 each); 8 settings (15 each) |
| **5c3's zones now** | **about 2,930** | the lobbies, stair and lifts are in Core/Stair (structural, unchanged) |

The current per-piece counts come from the constructors' default paths, which are still 5b's (5c2's new
options are off by default and keep the old output byte-identical):
- `Furniture.chair`: 3 parts.
- grill table: 32 (10 body, 18 for 6 chairs, 4 hood or vent); 26 with the banquette's 3 Seats.
- `Props.tableSetting`: 15 (6 plates, 6 chopsticks, 3 banchan; 390 / 26 = 15 confirms it).

**Current layout counts (used for every total below):**
- 40 grill tables, all 12 × 6 six-seaters:
  - main floor indoors: 26 (2 slice, 4 south, 2 core-side, 14 north, 4 at the banquette);
  - east wing: 8;
  - terrace: 6.
- 228 chairs (144 main, 48 wing, 36 terrace) and 12 banquette Seats: 240 grill seats.
- No 4-seat or 2-seat tables on the main floor.

## 3. The 5c3 furniture catalogue (brief §5 item 1)

The tiers are defined in §4. "VR" is the user's very rich tier, built from 5c2's shared families switched on
with the oatmeal Finish. Parts are per piece.

| Type | Where | Count now | Parts now | Proposed detail | VR parts | Source of the estimate |
|---|---|---|---|---|---|---|
| Korean modern side chair (A1, A3–A6) | every grill table: main 144, wing 48, terrace 36 | 228 | 3 | 5c2's `chair` kind `korean`: 3-section tapered legs, stiles, brass sabots, apron, H stretchers, through-tenons, A5 seat cushion with welts, A6 sit-zone, curved crest in segments, back cushion. Oatmeal seat, walnut or oak frame | 46 | furniture-design §3.1 |
| Korean armchair (A2) | optional: table ends, or 2 a table in VR+ | 0 | — | kind `korean_arm` | 52 | furniture-design §3.1 |
| 6-seat grill table 12 × 6 (A7, A8, A9, A10, B5, L2) | 26 main, 8 wing, 6 terrace | 40 | 10 (body) | 5c2's `opts.detail`: A7 top in 4 boxes round the well, stainless well with bezel, grate, drip tray, pan and ember, 2 knobs, a gas cabinet with door and kick plate, 2 drawers, 6 bag hooks, a call button and a table number | 58 | 5c2's 4-seat is 54; +2 hooks (4 parts) for the extra seats |
| 4-seat grill table 8 × 5 | none on the main floor now; any dining adds | 0 | 10 | as above | 54 | furniture-design §3.1 |
| 2-seat grill table (if added) | dining's option | 0 | — | as above with 2 hooks. **Geometry flag:** `tableGeometry` gives length SEAT_PITCH × 1 = 4 at depth 5, and a 4-diameter hood fills that top. A 2-top likely needs its own Kit.Detail size (a smaller grill radius, or a 5 × 4 top) | about 44 | outline |
| Detailed hood (item 7) | 34 indoor tables (main 26, wing 8) | 34 | 4 | 5c2's `hood = "detailed"` (shell, brass rim, baffle ring, diffuser, 7-bar filter grille, duct sections and collars, Rod, canopy). **Assumption:** the main floor's rod is 11.8 long against 3.8 below, so the duct runs 5 sections with 4 collars rather than 3 with 2: 19 + 4 | 23 | furniture-design §3.1 (19) + 4 |
| Detailed terrace vent | 6 terrace grills | 6 | 4 | vent body, brass band, a slot grille of about 6 bars, 2 posts with collars and foot plates; names `Post_*` kept | 16 | outline |
| Full banchan setting (B1, B4, B6, B7, B8) | every grill table | 40 | 15 | 5c2's `spread`: per seat a plate, rice bowl, spoon, chopsticks on a rest, a water cup (8 a seat); centre 8 banchan, ssam, sauce trio, meat platter, tongs and scissors, napkin and tissue box, utensil box, menu card, soju and 2 glasses | 101 (6 seats) | 85 for 4 seats + 2 seats × 8 |
| Banquette, north glass (A10, A11/A12, A17 behind) | the 4 banquette tables, 12 Seats | 1 run | 6 + 12 Seats | `loungeBanquette { spans, liftSeat, shelf, tuft }`: about 14 a seat, +3 a seat for the lift seats, plus a plinth and shelf | 224 | W2 (14 a seat) + 5c2 |
| Booth (A11), grill table with two benches | dining's option "booths along the glass" | 0 | — | grill table 58 + hood 23 + setting 101 + 2 benches of 3 (about 125) | about 307 a 6-seat booth | W2 + outline |
| Lounge sofa, 16 long (A13, A14, A5) | main lounge, 2 groups | 4 | 8 | `Fitout.loungeChair { n = 4 }`: plinth on sabots, rolled arms, 4 seat cushions with welts, 4 tufted back cushions, 2 throws | 110 | 5c2's sofa n = 2 at 70 |
| Lounge table | main lounge | 2 | 2 | `loungeTable { top, trim, legs }` | 40 | furniture-design §3.4 |
| Lounge lamp | main lounge | 2 | 2 | `lamp { kind = "brass" }` | 8 | furniture-design §3.4 |
| Lounge tree and plinth | main lounge | 1 | 16 | plinth edge band and brass line | 22 | outline |
| Standing table (hall) | the 2 × 2 between the channels | 4 | 3 | square A7 top, turned pedestal with collars, base plate on sabots, a brass footring | 41 | W2 (highTop, 41). `Furniture.highTop` builds round (ECLIPSE's exception, item 16), so a square kind is a constructor extension, not a switch |
| Host desk (G8) | east of the core door | 1 | about 6 | reeded front, brass kick, A7 top band, wordmark kept; G8 props (tablet, pen pot, mints, bell, menu holder) | 55 | outline |
| DJ booth | south facade | 1 | about 10 + 8 props | console fronts, 2 decks with platters, mixer with faders, laptop stand, headphones, cable run, speaker grilles and cones | 90 | outline (ECLIPSE's D2 pattern) |
| Cabana (J6) | portal lawn | 3 | 29 | extras: tied-back drapes (about 16, in place of today's 20 pleats), cushions 15, a lantern 5, a low table with drinks 12 | 74 | extras (+45 net a cabana) |
| Lounger | portal ends | 10 | 4 | slatted oak frame, 4 legs on sabots, A5 cushion, back cushion, pillow; a blanket in VR+ | 30 | outline |
| Garden bench | portal ends | 2 | 9 | stone slab on legs, 7 seat cushions with welts, end caps | 45 | outline |
| Garden planter | portal east | 11 | 22 | kept, plus underplanting (ferns, grass tufts): +10 | 32 | outline |
| Kitchen equipment (full kitchen, H2–H6) | open kitchen | — | 259 | see §5; added to what stands | +650 | outline |

Not in the furniture table, because they are extras (§5): window-ledge stools, service stations, the waiting
lounge, the lobby benches, the floor-seating platform.

## 4. Detail tiers (brief §5 item 2), on the current layout

### 4.1 Tier definitions (parts per piece)

| Piece | Rich | Very rich (user's tier) | Very rich plus |
|---|---|---|---|
| Chair | 30 (2-section legs, no joinery or wear) | 46 | 46, with 2 `korean_arm` (52) per chair table |
| 6-seat table | 40 (A7, A8 only) | 58 | 66 (+A3 apron joinery) |
| Hood / vent | 10 / 8 | 23 / 16 | 23 / 16 |
| Setting (6-seat) | 45 (plate, bowl, chopsticks, cup a seat; 6 banchan) | 101 | 117 (+B4 extended drinks, B10, a dolsot for K4) |
| Banquette run | 106 | 224 | 240 |
| Sofa / lounge table / lamp | 40 / 15 / 5 | 110 / 40 / 8 | 120 / 45 / 8 |
| Standing table / host desk / DJ | 20 / 20 / 40 | 41 / 55 / 90 | 45 / 65 / 110 |
| Cabana / lounger / bench | 60 / 15 / 25 | 74 / 30 / 45 | 140 / 34 / 50 |
| Planter add / tree plinth add | +4 / 0 | +10 / +6 | +14 / +6 |
| Extras (§5) at | lean | base | full |

### 4.2 Totals

| | Rich | Very rich | Very rich plus |
|---|---|---|---|
| Grill tables: bodies | 1,600 | 2,320 | 2,640 |
| Hoods (34) and vents (6) | 388 | 878 | 878 |
| Chairs (228) | 6,840 | 10,488 | 10,920 |
| Settings (40) | 1,800 | 4,040 | 4,680 |
| Banquette | 106 | 224 | 240 |
| Lounge, hall, host desk, DJ, portal furniture (one lounge group fewer: 2 sofas, a table and a lamp) | 664 | 1,305 | 1,668 |
| **Furniture gross** | **11,398** | **19,255** | **21,026** |
| Replaced: 40 tables with chairs and covers (1,256), 40 settings (600), banquette (6), one lounge group's sofas, table and lamp (20), standing tables (12), host desk (about 6), DJ (about 18), cabanas (87), loungers (40), benches (18) | −2,063 | −2,063 | −2,063 |
| **Furniture net** | **9,335** | **17,192** | **18,963** |
| Extras and all-zone items (§5) | 3,394 | 6,003 | 10,465 |
| **5c3 net** | **about 12,700** | **about 23,200** | **about 29,400** |
| Headroom (42,500) left | about 29,800 | about 19,300 | about 13,100 |
| Left if 5c2 lands at 19,000 (headroom 38,900) | about 26,200 | about 15,700 | about 9,500 |
| Dalbit + context after 5c3 | about 50,200 | about 60,700 | about 66,900 |

The chairs are the biggest single line: 228 at 46 is 10,500, about 40 % of the VR tier.

## 5. Extras and all-zone items (brief §2 items 8, 9, 10), lean / base / full

| Item | Lean | Base | Full | Assumption (base) |
|---|---|---|---|---|
| **Item 8, main floor and outside** | | | | |
| Walnut service stations | 225 | 350 | 450 | 5 (south, core-side, north ×2, wing), about 70 each: sideboard, drawer fronts and pulls, plate stack, 2 pitchers, POS screen |
| Stone planters with small trees and ferns (hall, between rafts) | 60 | 60 | 560 | extras' rec: 2 at 30 (box, tree 15, ferns 8). Full keeps my 14 along the hall and between the rafts |
| Art: moon disc relief, hanji panels, celadon vases on plinths | 80 | 142 | 200 | extras: moon disc on the core's south face 25, hanji panels on its upper field 90, 3 vases × 9 |
| Waiting lounge by the host desk | 150 | 185 | 300 | extras: sofa about 65, 2 club armchairs × 40, A7 coffee table 15, rug 24 |
| Lobby benches (both floors) | — | — | — | in the J2 row (restrooms: 2 benches a lobby at about 10) |
| Directory sign (Dalbit, HWA, ECLIPSE) | — | — | — | in the J2 row |
| Lobby planters | — | — | — | in the J2 row |
| Terrace patio heaters | 42 | 42 | 90 | extras: 6 × 7 |
| Blankets on chairs | 36 | 36 | 72 | one per 2 terrace chairs, 2 parts |
| Portal telescopes | 36 | 36 | 60 | extras: 4 × 9 |
| Lean rails at the portal ends | 30 | 30 | 80 | extras: 2 × 15 |
| Lawn floor cushions | — | — | — | in the game-table row |
| Low game table with 4 floor cushions | 30 | 30 | 60 | extras: 30 |
| **Full kitchen with H2–H6** | 350 | 550 | 900 | extras, inside today's footprints: ranges and griddles 70, prep island 30, ingredient shelving 80, sinks 16, walk-in door 12 and strip curtain and labels 15, plate racks 40, pass gantry with 6 heat lamps 25, H2 ticket rail and printer 20, H3 pot rack, jars and rice sacks 55, H4 dish pit 50, H5 butcher block and meat rail 35, H6 stockpots 12 |
| **Item 9** | | | | |
| Restrooms (the user rejected every lift-shaft option) | −432 | −432 | −432 | restrooms' new rec: on the main floor a block in the south-west lounge (lounge-north), +178 and 4 lights, which drops one lounge sofa group (its furniture comes off §4.2's lounge line); on the lower floor the pair replaces 5c2's west room 1, +175 and 4 lights, removing about 785 parts and 4 lights from 5c2's build (2 four-tops, 8 chairs, 2 hoods, 2 settings, a sideboard, 2 byeongpung, the screen front, the art). Net −432 here and +4 lights. Alternatives: lounge-shift on the main floor (+156, −25 for the tree), or room 3 or 4 below (the same as room 1) |
| Signage, bilingual, subtle | 30 | 36 | 60 | restrooms' list: 12 signs × 3 (restroom doors and wayfinding, stair top and foot, fire-stair plate, exit sign over the main fire door, 2 staff-only signs). L2 table numbers are inside the grill table (3 parts in §3; restrooms has them at about 5, so +2 a table if their stand is used; do not count their 220 a second time) |
| Window bar ledges with stools | 456 | 810 | 1,416 | 3 runs, about 72 studs: ledge about 90 (W2's 20 per 16), 18 counter stools × 40. These are seats: dining's count governs |
| Rugs, entrance inlays, mats | 90 | 140 | 180 | 2 lounge rugs × 24, 4 inlays × 20, mats |
| Stair (J3), lift lobbies (J2, both floors), lift cabs | 250 | 370 | 520 | restrooms' figures: J3 135 (9 brass cap-rail runs with about 60 clamps 70, lit nosings 24, feature pendant 40); J2 about 85 a lobby, 175 for both (call panels, indicators, brass door frames, console with flowers, 2 benches, directory, floor number, planters, the main floor's L3 menu box); lift cabs 2 × 30 (mine) |
| **Item 10, 5c3 picks** | | | | |
| A8, A9, A10, B5 | — | — | — | inside the grill table (§3) |
| G4 raised floor-seating platform, A16 | 250 | 384 | 500 | deck 20, 2 sobans with grill and hood (64 each), 12 cushions × 8, 2 settings × 70. It may replace tables: net it against them |
| A17 byeongpung | 60 | 90 | 120 | 6 at 15 |
| C4/C5 taps and mirrors | — | — | — | folded into the C9 drinks bar (extras' rec) |
| C9 coffee and tea bar with the C2–C5 drinks kit | 60 | 100 | 140 | extras' rec: reeded front, kick, bumper, speed rail with bottles, ice well, glass washer, 2-tap tower, a brass-framed mirror (60 without the kit) |
| G2 raft detail | 210 | 340 | 400 | about 135 slats (raft widths 35 + 40 + 80 + 53 + 32 + 30 at SLAT_PITCH 2), a brass cap on both ends (270), and turnbuckles on 24 hangers (72) |
| G3 meat display fridge | 70 | 70 | 120 | extras: vitrine + 12 trays of cuts |
| G7 wine wall | 200 | 370 | 370 | extras: on the core's east face, 26 long: frame and glass 40, oak racks 60, about 260 bottles 1 part each; 3 CaseGlow. The lighter version (bottle-end blocks) is about 200 |
| G6 living wall | 80 | 120 | 200 | frame and a grid of plant blocks |
| G5 water channel detail | 44 | 44 | 260 | extras: 4 seokdeung × 7, lotus pads and flowers 16. Full adds my pebble beds (2 × 40) and more lanterns |
| H2–H6 | — | — | — | inside the full kitchen |
| J4 terrace | 180 | 258 | 450 | extras: 4 umbrellas × 12, pine in 2 trough bays +10 each, a herb box +25, string lights about 165 (5 strings of about 28 bulbs plus wire) |
| J6 cabanas, G8 host desk, J2/J3 | — | — | — | in §3 and above |
| **All zones, applied to 5c3's zones** | | | | |
| A2 variants (boosters) | 32 | 64 | 64 | 4 boosters × 16; armchairs are in VR+ |
| A3–A6, A13–A15, A11/A12, B4, B6–B8 | — | — | — | inside the pieces in §3 |
| B9 candles (dim corners), B10 bud vases | 10 | 10 | 20 | B10 is 3 a 2-top: add it in §6 if 2-tops come in |
| **I2 wall panelling** | 300 | 600 | 1,200 | The main floor is mostly glass, so panelling goes only on the core's public faces, the kitchen's east wall and counter wall, and the new restroom and lobby walls: walnut slats at about 1.5 pitch with brass reveals. Base: about 400 studs of wall-run at lobby height. Full: every core face on both floors' public sides, to the raft |
| I3 skirting and crown | 50 | 80 | 150 | interior walls only |
| I4 door hardware | 40 | 60 | 80 | about 10 doors × 6 (core door, kitchen, 3 sliders, restrooms, fire stair) |
| I5 column cladding | 36 | 54 | 72 | 9 main-floor columns × 6, decor inside COL_R + RECESS (5c2's R8 precedent) |
| **I6 ceiling services** | 120 | 445 | 800 | A 16 grid over the indoor main floor (about 240 × 144 west of the portal, plus the wing's 40 × 240, less the stair void): about 170 points. Base: 2.5 plain blocks a point (sprinkler, detector or speaker, diffuser) on raft undersides and soffit, plus about 20 in the lobbies. Lean: 1 a point on the rafts only. Full: 4 a point, plus the portal soffit (about 50 points × 2) |
| I7 exit signs | 30 | 36 | 45 | 12 × 3 |
| I9 thresholds | 10 | 15 | 20 | 10 openings |
| **I10 mullion detail** | 140 | 420 | 800 | The main-floor facade runs about 848 studs (960 less the portal's two open ends) at 6 a bay: about 140 bays. The portal glass lines at x 144 and 200 add about 60 bays. Base: 3 parts a bay (sill, shade pocket, rolled blind) on the facade. Lean: a sill only. Full: 4 parts on all 200 bays |
| K2 ripple, K3 sway, K4 steam, K5 fans | 4 | 23 | 60 | extras: 2 ripple sheets, 3 cabana fans × 7; K3/K4 are tags and emitters on existing parts |
| L2–L5 | 35 | 35 | 78 | L2 in the table; L3 in the J2 row; L4 5 signs × 3; L5 hanji lantern wordmark 20 (extras) |
| **Total extras** | **3,394** | **6,003** | **10,465** | |

**The swing items** (each scales without changing a family): the window-ledge stools (456–1,416), I2
(300–1,200), I6 (120–800), I10 (140–800), the full kitchen (350–900), the hall planters (60–560), the G7 wine wall's bottles (200–370), J4's string lights (about 165), and G2 (210–400).

## 6. Marginal costs for re-totalling (VR tier)

| Unit | Parts | Lights | Breakdown |
|---|---|---|---|
| **Per grill seat** | **56** | 0 | Korean chair 46, its setting 8, its bag hook 2 |
| Per banquette or booth seat instead of a chair | about 27 | 0 | 17 seat + 8 setting + 2 hook (the run's ends and plinth are extra) |
| **Fixed per grill table** | **about 122** | 2 (hood, ember) | table body without hooks about 46, hood 23, centre spread about 53 (101 − 6 × 8) |
| 6-top 12 × 6 | 458 | 2 | 122 + 6 × 56 |
| 4-top 8 × 5 | 346 | 2 | 122 + 4 × 56 |
| 2-top (geometry to be settled) | about 205 | 2 | table 44, hood 19, 2 chairs 92, setting about 50 with a B10 vase |
| 6-seat booth | about 307 | 2 | table 58, hood 23, setting 101, 2 benches about 125 |
| Terrace 6-top (vent) | 451 | 1 | the vent is 16 in place of the hood's 23 |
| Window-ledge stool with its run | about 45 | 0 | counter stool 40, 5 for ledge length |
| Per seat at the other tiers | Rich 34, VR+ about 58 | | |

**Layout sensitivity.** The layout moves the total more than the tier does:
- The same 240 grill seats as 40 six-tops cost about 18,300 at VR.
- As 60 four-tops: about 20,800.
- As 120 two-tops: about 24,600.
- Each table added at the same seat count costs about 122. Each seat added costs about 56.
- A change from chairs to banquettes or booths saves about 29 a seat.

## 7. Lights 5c3 adds (counts only)

| Source | Lights |
|---|---|
| Grill tables at the current layout | 0 (they keep theirs) |
| Each added indoor grill table / terrace grill | +2 / +1 |
| G4 platform sobans with grills | +4 (2 × hood and ember) |
| Kitchen pass heat lamps (extras: none by default, or 6 small unshadowed) | 0–6 |
| G3 meat fridge, G7 wine wall (extras: 3 CaseGlow on the wine wall) | 4 |
| Restrooms: 4 rooms × 2 (mirror, ceiling) less west room 1's hood and ember lights (4) | +4 |
| Stair feature pendant (restrooms: 2); lit nosings are Glow only | 2 |
| L3 menu light box (restrooms: the lobby's one light), L5 hanji lantern | 2 |
| Directory signs: Neon only (restrooms) | 0 |
| Moon disc grazing light (the only shadowed candidate), hanji panel coves | 3–5 |
| Patio heaters | 6 |
| J4 string lights: unshadowed, never one per bulb | 0–6 |
| Cabana lanterns | 3 |
| Seokdeung lanterns, if lit | 0–6 |
| **Total at the current layout** | **about 33–55, base about 36** (extras about 20–25, restrooms net 4, lobby 1, stair 2, platform sobans 4), plus 2 per added grill table |

## 8. Dining's recommended layout, re-totalled at VR

Dining's counts (its message to budget; all its checks pass):
- South (b): 3 six-tops and 3 six-seat booths.
- Core-side: the floor-seating platform, 37.5 × 20, with 2 six-seat sobans with grills and hoods, and 12 cushions.
- North (c): 9 six-tops, 4 two-tops, 4 booths, and the 4 banquette six-tops.
- Wing (c): 8 banquette six-tops and 8 two-tops.
- Window ledges: 40 bar-height stools on 4 runs, 239 studs in all. Service stations: 4.
- Terrace: unchanged.

That gives 132 chairs, 78 bench Seats (36 banquette, 42 booth) and 12 cushions: 222 indoor grill seats (204 now).

| Piece | × | Each | Parts |
|---|---|---|---|
| 6-seat table bodies (24 tables, 7 booths) | 31 | 58 | 1,798 |
| 2-top bodies | 12 | 44 | 528 |
| Hoods: 6-seat / 2-top | 31 / 12 | 23 / 19 | 713 / 228 |
| Korean chairs | 132 | 46 | 6,072 |
| Settings: 6-seat / 2-top | 31 / 12 | 101 / 50 | 3,131 / 600 |
| Booth benches (2 a booth) | 7 | 125 | 875 |
| Banquette runs: 3 of 72 (north, 2 in the wing), 36 Seats | 3 | 17 a seat + 20 a run | 672 |
| Platform: deck 30, 2 sobans with grills and hoods 128, 12 cushions 96, 2 settings 202 | 1 | | 456 |
| Terrace, 6 grills, unchanged layout | 6 | 451 | 2,706 |
| **Grill seating at the rec layout** | | | **17,779** |
| The current layout's equivalent: §4.2's VR grill lines (17,950) + the G4 platform's base row (384) | | | 18,334 |
| **Change** | | | **−555** (the benches cost less than chairs) |
| Window ledges: 40 stools × 40 + about 300 for 239 studs of ledge, in place of §5's 810 | | | +1,090 |
| Service stations: 4 × 70, in place of 350 | | | −70 |
| **Net change against §4.2's VR** | | | **about +470** |

- **VR at dining's rec layout: about 23,650 for 5c3** (24,650 before the restroom change: −310 option a, −432 the new rec, −248 the lounge group at VR net). That leaves about 18,900 of the 42,500 headroom, or
  about 15,200 if 5c2 lands at its high end. Dalbit plus context after 5c3: about 61,100.
- Lights: dining's 45 grill tables with hood and ember lights (34 now) add +22. That includes the sobans, which
  §7 counts as 4, so §7's base about 36 becomes **about 54**.
- The window-ledge stools are now the largest extra at about 1,900. Backless stools (33) would save about 280.
