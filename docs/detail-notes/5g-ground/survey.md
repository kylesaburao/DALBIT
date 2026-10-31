# 5g survey: the ground level against HWA

Read-only survey for b1 (phase 5g, ground level polish). No Studio calls. Sources: the main checkout at
`/Users/kyle/Desktop/k-bbq-roblox-5o-merge` (a61736c), README sections 1 to 13 and 21 to 26, the 08b detail
catalogue, `studio/snapshots/building.sums`, `district_plan.py` (run: checks PASS), the district constructors, and
the captures in `docs/context-captures/5o/`, `scratchpad/dalbitcaps/` and `scratchpad/tp2caps/`.

## Where the numbers come from

- **District parts by family and by part name: measured offline.** I built the district on b1's Roblox mock
  (`b5o/mock.luau` with the merge checkout's modules; `District.build` with Shophouse, Shops and Traffic):
  **70,327 parts, 0 errors**. DALBIT holds 69,914; the mock adds 725 sound-carrier parts and builds no walkers, so
  read the split as measured proportions within about 1 percent. Harness and outputs:
  `/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3d80ea50-b050-4dc0-9a2b-c0415608037d/scratchpad/5g/work/`
  (`all2.luau` gives `names.txt`, counts by area and part name; `all3.luau` the unit costs below).
- **HWA zone counts: measured**, `studio/snapshots/building.sums` (main 5820ad6). The sums count instances (51,566
  rows against 50,588 parts live), so they run about 2 percent high.
- **Areas: from plan rects** (README sections 3 to 6 for HWA; `district_plan.py` constants for the district).
- **Unit costs: measured on the mock** by calling the house constructors once each (table below).
- **Gap costs: estimates**, unit cost times a count from the plan where a constructor exists, else my estimate
  (marked "est").

### Unit costs measured on the mock

| Constructor (args as the house calls it) | Parts |
|---|---|
| Fitout.tree, bare (the G hall's D.TREE spec) | 15 |
| Fitout.tree with foliage (the main hall's head-planter spec) | 16 |
| Fitout.planter 6 x 6 with that tree | 26 (10 without the tree) |
| Sky Garden maple (18 maples, 482 parts) | 27 per tree |
| Sky Garden pine (9 pines, 370 parts) | 41 per tree |
| Fitout.downlight (ring and lit square) | 5 |
| Fitout.bench 12 x 3 | 5 |
| Fitout.block with kick and brass line (a desk) | 3 |
| Fitout.cove, 40 run | 3 |
| Fitout.pilaster with capital | 2 |
| Kit.trimRun skirting, one straight 40 run | 1 |
| A G-style lift lobby's dressing (Circulation.lobby: architraves, panels, benches, console, planter, directory, floor number) | 82 (Lower/Lobby, building.sums) |
| An HWA lounge group with props (table, four club chairs, lamp, candles, menus, bottle) | 150 (BarLounge 1,050 / 7) |
| An HWA grill table with chairs, hood on its rod and the setting | 345 (HwaOpen 690 / 2) |
| An HWA private room, furnished | 590 (Rooms 4,725 / 8) |

## 1. HWA's detail vocabulary

Densities: building.sums parts over the plan area. Lower HWA is the plate less UMBRA (x 146 to 237, y 3 to 80),
ECLIPSE (x 144 to 240, y 80 to 240) and the core: about 32,900 sq studs against 12,237 parts (Lower, Bar, BarLounge,
Communal, GlassBar, HwaCeiling, HwaCoves, HwaDetail, HwaExtras, HwaOpen, Lobby, Nook, Restrooms, Rooms with Props).

| Zone | Parts | Area (sq studs) | Parts per 100 sq studs |
|---|---|---|---|
| HWA lower | 12,237 | ~32,900 | **37** |
| Main floor, west of the portal (Main/*) | 15,023 | ~32,000 | **47** |
| East wing | 7,082 | 9,600 | **74** |
| UMBRA | 4,677 | ~7,000 | **67** |
| Portal (the house's outdoor benchmark) | 4,467 | 13,440 | **33** |
| Sky Garden (outdoor, 5o) | 7,073 | ~57,600 | 12 |

| Element kind | How HWA does it | Density or unit |
|---|---|---|
| Furniture density | Every zone furnished edge to edge in groups: grill tables with hoods, lounge groups, booths, banquettes, ledges with stools; one hero object (the grill table) repeated with variants (2-, 4-, 6-tops, sobans) | grill table 345, lounge group 150, room 590; Communal 52 per seat |
| Construction of each piece | Furniture is built, not boxed: tapered legs, stretchers, piping, tenon ends, brass sabots, sit-zones, kick plates, A7 edge bands (catalogue A1 to A17) | a chair or stool tens of parts; a desk 3 even at its plainest (block, kick, brass) |
| Trims and reveals | Skirting proud of panelling, crown, brass cap lines, column cladding with bases and two brass bands, thresholds at every doorway, door casings, pulls, kick plates, sills and shade pockets at the glass (I2 to I5, I9, I10) | HwaDetail 706 (lower), Main/Architecture 948 |
| Lighting layers | Three to four per zone, all hidden but the hoods and lamps: recessed downlights over seating and walks, coves washing the ceiling, glow strips in casework (back-bars, vitrines, wine wall), the hood pendants; one warm colour (README section 9) | lower: 26 downlights plus services grid (HwaCeiling 326), coves (20) |
| Ceiling services | Sprinklers, detectors, speaker grilles, diffusers on a grid (I6) | in HwaCeiling 326 |
| Materials and finish mixing | Two or three finishes per piece: dark stone tops on walnut, charcoal wool on walnut with Hood piping, brass lines; floors in 8 x 8 or 16 x 16 tiles with joints; board-formed concrete in alternating bands (section 7) | every built piece |
| Props per area | Every surface set: banchan, settings, bottles, menus, candles, books, onggi, ceramics, coats; life hints (K6) | Props folders: Rooms 981, Communal 584, HwaExtras 409, Main/Dining 3,109 |
| Greenery | One quiet gesture per space indoors (planters, a shrub per lift lobby); lush only in the portal: board-formed troughs with a brass top line, multi-stem angular trees, pines, herbs (section 10) | Portal/Garden 600 for 11 troughs, 10 loungers, 4 umbrellas, 2 benches, 2 rails, 4 telescopes |
| Signage | Small, brass on dark stone, bilingual, unlit (exit signs dim green), one inlay wordmark per floor (HWA_INLAY), plates at doors and lobbies (L1 to L5) | a few dozen parts per floor |
| Outdoor vocabulary (portal) | Paving in tiles, troughs with trees, loungers, umbrellas, long dark-stone benches, lean rails, telescopes, string lights and heaters as the one exposed light | 33 per 100 sq studs |

## 2. The district now, per area

All part counts measured on the mock (section above) unless marked.

| Area | Parts now | Area (sq studs) | Per 100 sq | HWA benchmark |
|---|---|---|---|---|
| Street furniture and sidewalks | ~2,950 furniture (+ ~500 bands and aprons) | 217,684 (sidewalks 176,508, edge strips 41,176) | 1.4 | Portal 33 |
| Shopfronts (ground storey of 439 frontages) | ~13,400 (~31 per frontage, derived from name counts: the mullion and sign shares are apportioned from totals that include the upper storeys) | ~434 x 8-deep front rooms | n/a | a lit interior read |
| Shop interiors (6 enterable) | 281 to 414 each, 1,980 total | 720 to 1,179 each | 25 to 43 | HWA lower 37, main 47, UMBRA 67 |
| Tower street-lobby pavilions (6) | 31 each (Lobby_SW 35) | 384 each | 8 | Main/Lobby 79 for a smaller room |
| G lobby hall (Hall 195 + CoreG 139) | 334 | 9,944, 40 tall | 3.4 | HWA lower 37 |
| Dalbit plaza | 85 plaza-only (Plaza 54, PlazaProps 31); up to ~515 with the Dalbit block's trees, benches, lamps and bollards, part of them on the boulevard walk | 27,842 (+ pool 2,720) | 0.3 to 1.9 | Portal 33 |
| Sunken market (less the tea shop) | ~178 (Market_ 107, stalls 28, walls and guards ~43) | 12,408 | 1.4 | Portal 33 |
| Deck and bridges (16 spans) | 550 (+1,102 stairs and escalators) | 54,617 | 1.0 (3.0 with the stairs) | Portal 33 |

For scale: the upper storeys, roofs and back buildings hold most of the district (Block 52,380, Edge 4,058, the
ground storeys about 13,400 of the Block's share); the street at eye height holds well under a quarter of it.

### What reads plain or blocky at eye height

- **Street furniture.** Trees are four parts: a grate, a box trunk and two LeafyGrass boxes 14 to 20 across whose
  underside is 9 above the walk (D.tree clear 9), so at eye height each is a flat green slab just over the head; in
  the boulevard capture a median canopy fills a third of the frame as a green wall. Lamps are four parts (pole, arm,
  box head, lens). Benches four slabs (seat, back, two legs), bins two boxes, bollards one cylinder, planters a box
  and a shrub box. Sidewalks are large slabs with 1-wide dark sett bands every 40 across the walk, which read as
  loose black sticks in both E pavilion captures. One lighting layer (382 lamps).
- **Shopfronts.** One kit repeated 439 times: piers, stall riser, glass in 8 bays, a door with head and transom, a
  fascia sign, an awning on 70 percent, a canopy on 35 percent. Behind the glass an 8-deep front room with three
  interior kinds only (shelves, a counter, tables) and **a full-ceiling P.Glow slab** (`interiorRead`'s ShopGlow,
  no Light). README section 7 keeps Glow "recessed only"; in every street capture these read as big orange panels
  through the transoms and over the awnings. No door hardware, thresholds, sills or reveals; no props outside.
- **Shop interiors.** Already at HWA lower's raw density (25 to 43 against 37), so the gap is finish and light, not
  count: flat linings with a skirting, one row of downlights plus one case, lantern or task light (3 lights each), no
  coves, no ceiling services, no panelling or tiling behind counters, goods in large single-colour blocks.
- **Tower bases and pavilions.** A pavilion is a floor, roof, three fascias, glass, a rear wall, a Glow ceiling, a
  desk block and two box planters: 31 parts in a bare forecourt (towerbase_E_street, lobby_E_pavilion). The towers'
  curtain walls run straight into the paving with no base course or plinth.
- **G lobby hall.** Stone floor with a dark border and a black runner (which reads as a void in the capture), stone
  side walls with pilasters and one brass line, a coffered ceiling of glow panels (6 of 20 lit), the desk with the
  wordmark, two stone benches, two bare trees in black planters. No lounge, no panelling, skirting or crown, no
  coves, no ceiling services, no floor joints. **The G lift lobby gets Core.floor only**: CoreG's names have no
  architraves, benches, console, planter, directory or floor plate that 150 and 151 get from Circulation.lobby (82
  parts on 150).
- **Plaza.** Open stone paving, trees on the same four-part recipe (the canopies read as tables on posts through the
  hall glass), a few plank benches and box planters, the pool as coping and a water slab, the canopy with two glow
  strips.
- **Market.** Four stalls of posts, counter, canopy and lamp; five glazed unit fronts; plain retaining walls with a cap.
- **Deck and bridges.** Each span one slab, one glass run with shoe and rail per side, edge and cross beams; columns
  are a cylinder and a cap; the soffit is bare (no light over the sidewalks it shades); the 3-stud sign band is empty.

## 3. The gap list by area (HWA-level items, README section 1 language)

Built-in materials only, no brands, no neon, signs mostly unlit. Costs: measured unit times plan count, else est.

### A. Street furniture and sidewalks: +10,200 to +12,400

| Item | Cost |
|---|---|
| Street trees to a branching tree: Fitout.tree with foliage (16) or the Sky Garden maple recipe (27), keeping the grate; 203 trees | +2,640 (Fitout.tree) to +4,870 (maple) |
| Lamps: a plinth base, a collar, a tapered upper pole, an arm bracket, a head with a bezel and diffuser lip; 382 lamps x +5 (est) | +1,910 |
| Benches as slatted seats and backs on cast end frames with an armrest; 49 x +6 (est) | +294 |
| Bollards with a cap and a brass band (230 x +2); bins with a ring and slot (38 x +3) | +574 |
| Planters to Fitout.planter (kick, walls, brass lip, soil): 12 x +8 | +96 |
| Tree grate frames (178 x +1) | +178 |
| Sidewalk paving: 8-stud joints along and across the walks instead of the black sett sticks, the curb's furniture band kept (est) | +2,000 |
| Street life (catalogue K6 for the street): A-frame boards, potted plants at doors, café spill tables and chairs, a kiosk, vending and parcel lockers, cycle-share docks with bikes, hydrants, utility cabinets, manhole covers (est, about 200 items) | +2,500 |

### B. Shopfronts (439 frontages): +4,400 (main routes) to +8,800 (all), plus +1,000 vista faces

| Item (per frontage) | Cost |
|---|---|
| Dark ceiling with a recessed glow strip in place of the full Glow slab (no Light each, so the 422 district lights stay; a PointLight each would roughly double them) | +2 |
| Four to six more interior kinds (bakery, pharmacy, café, salon, laundry, fruit, tailor) with a window display table | +8 avg |
| Door pulls and a brass threshold; a sill cap on the stall riser; a reveal under the fascia | +6 |
| Awning arms and end cheeks (70 percent of fronts) | +2 |
| Outside props on half the fronts (a board, a pot, crates) | +2 avg |
| Subtotal | ~+20 per frontage |
| Vista ends: blank back-building faces closing street axes (E pavilion capture) get the shophouse facade (est, about 10 faces) | +1,000 |

### C. Shop interiors (6): +1,000 to +1,500

Per shop about +170 (to UMBRA-like density about +250): coves on two walls with hidden washers (Fitout.cove 3 per
40), ceiling services on a grid (about 12), tiling or slat panelling behind the counter (about 40), threshold, mat
and pulls (8), till, POS and menu board (15), finer goods splits (60), a plant, a stool or seat (30).

### D. Tower bases and street-lobby pavilions: +2,940

| Item | Cost |
|---|---|
| Pavilions (6 x +90): a canopy drip and brass edge, two downlights (5 each), a cove, the host-desk set on the desk (wordmark plate, tablet, bell), a mat in a brass ring, thresholds and pulls, two benches (5), planters with trees (26) | +540 |
| Tower bases (6 near towers x +400, est): a stone base course with a recessed brass line round the street storeys, forecourt troughs and benches | +2,400 |

### E. The G lobby hall: +1,000 (to about +2,000 for HWA lower's density)

| Item | Cost |
|---|---|
| G lift lobby parity: Circulation.lobby's architraves, benches, console, planter, directory and floor plate as on 150 and 151 (82 on 150, less the call panels LiftBuild already puts at G at server start) | about +70 |
| Two waiting lounges as the main floor's (sofa, armchairs, A7 table, rug, lamp; Main/Lounge 61 each) | +122 |
| Walnut slat panelling with skirting and a brass cap on both side walls between the pilasters, an oak crown (est) | +250 |
| A hanji field on the core face echoing the main floor's, with the moon or the wordmark (est) | +80 |
| Ceiling services in the 20 coffers (4 each) and coves along both walls | +98 |
| Water channels with stepping cubes and seokdeung, as the main hall (est) | +150 |
| The two bare trees into Fitout.planter troughs with foliage, plus four more | +125 |
| Floor joints on an 8 grid (about 25 strips), the desk's props, a mat in a brass ring at the doors, pulls | +50 |

### F. Dalbit plaza: +800

Paving joints and bands on an 8 or 16 grid (about 100 strips, +100); a brass axis inlay and a flush "달빛 DALBIT"
inlay like HWA_INLAY (+10); 12 board-formed troughs with brass lines and trees (Fitout.planter with tree, 26 each,
+312); 12 long dark-stone benches (Fitout.bench, +60); the pool's coping with a brass line, stepping stones, two
seokdeung, lotus (+80, est); downlights in the canopy soffit (6 x 5, +30); café spill from the market (6 sets, +120,
est); a wayfinding totem (+20); tree uplights (+40, est; lights on at blue hour).

### G. Sunken market: +1,135

Stall dressing (crates, scales, hanging bulbs, fabric tops, stools; 4 x 60, +240); four more stalls or carts
(+360); tables and stools in the pit (+200); string lights over the pit in the terrace's manner (+120); the five
unit fronts on the shopfront package (+155); a brass line on the coping and planting at the rim (+60). All est.

### H. Decks and bridges: +1,800

Deck paving bands every 16 (about 170, +170); a recessed brass line in the edge beams as the mega-decks' (+50);
guard posts every 16 (+340, est); downlights in the soffit over the sidewalks (about 120 x 5, +600, and as many
lights: ask); brass rings at column base and capital as the mega-columns' (114 x 2, +228); planters and benches on
the deck (20 each, +300); wayfinding signs in the sign band at stairs and bridge ends (+64); landing mats (+50 est). Sum about +1,800.

### Totals and the envelope

| Area | Low | High |
|---|---|---|
| A. Street furniture and sidewalks | 10,200 | 12,400 |
| B. Shopfronts (+ vista faces) | 5,400 | 9,800 |
| C. Shop interiors | 1,000 | 1,500 |
| D. Tower bases and pavilions | 2,940 | 2,940 |
| E. G lobby | 1,000 | 2,000 |
| F. Plaza | 800 | 800 |
| G. Market | 1,135 | 1,135 |
| H. Decks and bridges | 1,800 | 1,800 |
| **5g total** | **~24,300** | **~32,400** |

### Headroom

- Cap 250,000 less live 147,590 (STATE.md, DALBIT) = **102,410**.
- Sky Garden ceiling art (brief 16): the brief gives **no part figure** ("keep it modest; merge same-colour runs").
  Assumption: the soffit is about 57,600 sq studs, 3,600 tiles at 4 studs or 14,400 at 2 before merging; **reserve
  5,000 to 10,000**, the user's pick with the tile size.
- That leaves **92,400 to 97,400**. Keeping about 20,000 for later phases (6x NPC work, publish fixes) as a margin
  (my recommendation, not a rule), about **72,000 to 77,000** is free for 5g; the full high list (~32,400) uses under
  half of it.

### Biggest visual wins per part

1. **The interior reads' ceilings** (B, +2 x 439, under 1,000 parts): the full Glow slabs are the brightest thing in
   every street capture and break section 7's "recessed only". Strip-only by default, no new Lights.
2. **Street trees** (A, +2,640 to +4,870): the box canopies are the blockiest read in five of the nine ground
   captures, at and just over eye height.
3. **The G lobby hall** (E, +1,000): Dalbit's front door at 3.4 parts per 100 sq studs against HWA lower's 37; most
   of its gap is existing constructors (Circulation.lobby, the main floor's lounge, panelling, coves, planters).
4. **Sidewalk paving and the sett sticks** (A, +2,000): the largest surface in every street view, and the black
   bands read as debris.
5. **Shopfront depth** (B, +20 per front on the main routes first): more interior kinds, door hardware and sills
   break the 439-fold repetition.

Close behind: the pavilions (+540, each a front door to a tower) and benches (+294).

## 4. Defects rather than polish

- **The noodle bar's stainless hood reads as an opening to blue sky** (tp2caps `noodlebar_steam_interior.jpg`,
  `noodlebar_shopglass.jpg`, TestPlace2, day sky). The blue sits exactly where the hood stands (z 8 to the ceiling
  across the back wall) and shows a horizon line. Kit.Palette.Stainless is plain Metal (no Reflectance), so this is
  most likely the skybox reflecting on a large flat Metal face indoors. Inferred, not verified: needs one Studio look
  in DALBIT at golden hour. Same risk on any large flat Stainless face in the district.
- **No coplanar or joints gate on the final district** (5o-29 dropped it; the gate ran during 5o development, with
  offenders fixed in 1200f69 and 22695e5). Z-fighting on the merged build is unassessed; none is visible in the nine
  captures. Recommend b2's gate_mock offline on the district as a 5g step before and after the polish.
- Read as defects but by design (polish items above): the sett joint bands as black sticks (lobby_E_pavilion,
  5o-street-E-pavilion); the median canopy as a green wall (5o-street-boulevard); the bike rack reading as a stray
  stool at golden hour (5o-street-E-pavilion).
- Unconfirmed, likely nothing: a round concrete column in front of the noodle bar's glass in the TestPlace2 capture;
  the plan has no deck column within 14 of any enterable shop's door.

## Questions this raises for the user (for b1 to shape)

1. The interior reads: glow strip only (rec, no new lights), or a light per shop (about 430 more lights)?
2. Street trees: the house's angular tree with foliage (cheaper) or the Sky Garden's maples and a zelkova-like
   street tree (fuller)?
3. Shopfronts: all 439, or the routes players walk first (the boulevard, the deck streets, the plaza's edges)?
4. The G hall: lounge and panelling to the main floor's level, or a water feature too (the main hall's channels)?
5. Deck soffit lights over the sidewalks: about 120 new lights, or glow strips only?
6. Street life props (cafés spilling out, bikes, kiosks): how busy, within "quiet future"?
7. The ceiling art's reserve: 5k or 10k, so 5g's envelope is fixed before building?
