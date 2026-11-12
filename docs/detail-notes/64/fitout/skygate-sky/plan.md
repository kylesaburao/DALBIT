# skygate-sky: fit-out plan for SKY GATE's sky floors (brief 64 item 32, step 1)

Builder: skygate-sky. Brief: `docs/detail-notes/64/fitout-brief.md` (main a58783849). No code is written; nothing here
is built until the director releases it. Coordinates are tower-local studs (x, y up, z; LegA is the -x leg, LegB the
+x leg, +z faces the stadium; `tools/rs/seoul-facades/src/run/place.rs`). On a terrace, `s` runs along the leg face
from its centre and `d` runs out from the face.

## 1. The floors and what is there today

Nine lift stops (`Kit.Lifts.TowerFloors`, `studio/lifts/LiftTowerRows.luau`): the park SkyFloor (core bank, floor
1,701), LegPark1 and LegPark2 (the leg banks' stops on the park, 1,701), LegTerrace1 to 6 (deck tops 1,852.6, 1,957.6,
2,067.6, 2,172.6, 2,282.6, 2,387.6; odd numbers on LegA, even on LegB).

Sources of the survey: the crate at main (`src/study/gate/{terrace,furniture,lift_stop}.rs`, `src/study/park/*.rs`,
`data/park.json`, `src/game/park/*`, `src/game/ground/legs.rs`), the committed page's `Elements` table
(`studio/context/SeoulPlanTowers.luau`), and one read-only `studio-reader` pass over MOONLIGHT (no Play, no write).

| Floor | Size | Parts today | Lights | Seats | What it holds |
|---|---|---|---|---|---|
| Park (SkyFloor) | 325 x 216.4 | about 4,105 | 21 (15 bollards, 4 uplights, 2 lift door spots) | 12 | the garden (paths, pool, jeongja, stone terraces, planting, oak deck, 6 telescopes, 6 benches), two paved forecourts 54 x 216 that are empty but for 10 bollards, the core lobby shell 43.2 square with a bare LiftLobby |
| LegPark1, LegPark2 | shell about 46 x 35 x 21 inside the leg | 41 each | 2 each | 0 | a LiftLobby and nothing else |
| LegTerrace1 to 6 | deck 261 x 96 (slab 265 x 100) | about 120 on the deck, 49 in the stop | 2 each (lift door spots); none on the deck | 0 | 5 tables with 20 stools, 3 benches, 2 planters, a hedge bed, 4 trees, a pergola (1, 2, 5, 6) or 3 umbrellas (3, 4), glass balustrade, the lift stop's portal, screens and canopy |

The terraces carry about 0.005 parts per square stud. The restaurant's own terrace (the Portal zone) carries 0.35, its
lounge and dining zones 0.43 to 0.77, and floor 181's Sky Garden 0.15 (offline mock build tallies over
`studio/snapshots/building.sums`, README sections 18 and 24).

Clear height: the ceiling painting is at 2,556.6, about 855 over the park. The terraces are under the lintel, not
open to sky; the next slab on the same leg is 215 up.

## 2. Boundaries, as agreed (facts for this plan)

**b6** (crate owner; its answer to the six fit-out builders, 2026-11-12):
- b6 lands a skeleton: one ElementKind `Fitout`, `src/game/fitout.rs` with a submodule stub per package, one merge
  point in `run/tower.rs`. This package owns only `src/game/fitout/skygate_sky.rs`, its folder and its tests.
- Element ids are one per stop and zone: `seoul.towers.facade.towers.SkyGate.fitout.<stop>.<zone>.0`; Models at
  `SkyGate.<Stop>.Fitout.<zone>`. New rows never join an existing element.
- Rows carry parts with collide, seat and shadow flags and lights through `game::GameLight` (class
  `kit:<Kit.Light entry>`). **Signs are not possible today** (`GameOut` has no sign field; the page writes no `Signs`
  table): b6 looks at it with the skeleton. Section 8 lists the signs as an open item.
- Shared furniture pieces live in one module, `src/game/fitout/pieces.rs`, owned by b6; each piece takes its finishes
  as inputs. Section 7 is this package's piece list for b6 to merge.
- Finishes: `Kit.SeoulTowers` entries for anything architectural; existing house `P:<Palette>` entries resolve and
  suit loose furniture and upholstery, listed for the director and the user (section 6).
- b6 keeps: every LiftLobby model, each stop's shell or core, the study pieces (glass, portals, sills, canopies). Call
  panels, directory plates and car doors are built at runtime by `studio/lifts` and are not modelled here.
- Item 30.3 turns every SKY GATE LiftLobby square to the tower (today they stand 29 degrees off). The park's core
  shell stays a house core shell open at its mouth; LegPark and LegTerrace stops stay lobbies inside the legs behind
  the doorway. Exact interior clear sizes come from b6 after 30.3. **Every position inside a shell in this plan is
  "to be checked"** against those frames.
- b6 took one finding from this survey: the study's dark door frame and hanji leaves seem to stand across the LegPark
  and terrace doorways (only glass is cut, `src/lower/opening.rs`). b6 fixes it inside item 30: plan on a clear
  doorway the lobby mouth's width (26).
- Keep-outs: README section 4 (12 primary routes, 6 aisles), each lobby mouth clear, the park's paths and the
  terraces' decks are walk prisms, every reachable edge over a drop keeps its guard.

**b7** (`docs/detail-notes/64/b7-detail-plan.md` sections 3 and 6; `fitout-brief.md` Boundaries):
- b7 keeps, on the park: stone coursing, paving and deck joints, bed kerbs, stair nosings and 6 step lights, all
  planting, rocks and moss, the stepping stones, the jeongja with its lanterns, tea table and cushions, pool coping,
  guard posts, one seating wall, the 6 tower plates and the telescopes' detail, the 6 benches. The 15 bollards and 4
  uplights stay as b6 built them.
- b7 keeps, on each terrace: the 3 benches (legs, backs, Seats, at the study's places: the user, item 31.3.5), the 5
  tables' bodies and the 20 stools with Seats, soil, kerb and shrubs in the 2 planters and the hedge bed, the 4
  trees, deck joints and a border band, balustrade posts, soffit ribs.
- Mine: terrace lighting, bar and lounge furniture, signage, bins, drink ledges, the lift lobbies' furnishing,
  table-top objects (a lantern with its light and a tray on each study table), and everything else those floors need.
- A 6-wide reach to every b7 Seat stays clear of my pieces. b7 adds nothing on open paving but the seating wall and
  the plates, so the forecourts and the free deck are mine. Planter boxes I add stand on paving and carry their own
  plants; they are furniture, not garden beds.
- b7's shared `src/game/strips.rs` is used for any inset joint, not copied.

## 3. Programme

The park stays a Korean garden (brief 64 items 13 and 14): nothing is added inside the garden, on its paths, in the
pool or on the stone terraces. The fit-out furnishes the two empty forecourts, the free strip of the oak deck and the
three lobbies. The terraces, which the user asked to have "their own patio and seating areas", become three pairs of
outdoor rooms for adults, one pair per height band, sharing one base kit.

| Floor | Programme |
|---|---|
| Park, north half of each forecourt (toward the stadium) | **Moon-viewing courts:** three pyeongsang (low oak platforms with a tea table, four cushions and a lantern) per side, slat screens and planters behind them, a lean rail at the glass guard |
| Park, south half of the LegB forecourt | **Tea court:** a tea kiosk (the restaurant's drinks cart, as a tea counter) and four low tea tables with cushions |
| Park, south half of the LegA forecourt | **Baduk court:** three game tables (baduk and janggi) with a service station |
| Park, oak deck | Four loungers and a side table at each end, between the telescopes and the perimeter path; 4 seokdeung |
| Park, core lobby and LegPark1, 2 | Furnished lift lobbies: bench, console with a jar, vitrine, bamboo planters, wall slats, downlights |
| LegTerrace1, 2 | **Terrace bar:** an island bar with 8 stools under an oak canopy, five lounge groups, a fire court |
| LegTerrace3, 4 | **Tea and game terrace:** two cabanas, three game tables, four lounge groups |
| LegTerrace5, 6 | **Observation lounge:** two cabanas, eight loungers facing out, three lounge groups |
| Every terrace | The base kit: lean rails with stools at the front balustrade, lanterns and bollards, planters, heaters, a service station, bins, the furnished lobby, table lanterns on the study's tables |

Renders (top-down, one sheet per floor or mirrored pair; study and b7 pieces in grey, routes in blue, mine in oak):
- `park-skyfloor-legpark.svg`: the park with the core lobby, LegPark1 and LegPark2.
- `terrace-1-2-bar.svg`: LegTerrace1 and 2.
- `terrace-3-4-tea.svg`: LegTerrace3 and 4.
- `terrace-5-6-observation.svg`: LegTerrace5 and 6.

The two terraces of a pair share one layout in `s`, `d`; the leg mirrors it.

## 4. Layout and clearance

### Terraces (all six; `s`, `d`)

Kept as drawn (study, b7): benches at s 0 and +/-79.5, d 3 to 7; tables at (0, 30), (+/-82.2, 30), (+/-41.1, 62) with
stools at +/-6; planters s +/-108.5 to 128.5, d 80 to 96; hedge bed s +/-39.75, d 91 to 97; back trees (+/-124.5, 14);
pergola posts (+/-52, 22) and (+/-52, 72); the stop's sill s +/-23, d 0 to 16, its side screens at s +/-24 to d 16.2.

Routes, each 12 wide and empty of my pieces:
- Two door legs, s 9 to 21 on each side of the doorway bench, d 0 to 40: from the lobby mouth round the bench (15
  clear between the bench end at s 9 and the screen at s 24) to the cross band.
- The cross band, d 40 to 52, s -126 to 126 (the study leaves 38 to 54 between the two table rows).
- Two spines, s 60 to 72 on each side, d 8 to 88.
- The front walk, d 76 to 88, s -104 to 104.
- Two face walks, d 8 to 20, s 26 to 94 on each side, to the outer benches.

Every b7 Seat's 6-wide reach (benches to d 13; table groups to 13.2 from the table's centre) holds none of my pieces.

My pieces (base kit; +s shown, -s mirrored unless said):
- Lounge groups (14 x 16: two sofas, two armchairs, a low table with a lantern, on a deck mat), floated off every
  edge: at s 78 to 92 and s 98 to 112, d 56 to 72 (both sides); one more at s 100 to 114, d 15 to 31 (+s only).
- Lean rails at the front balustrade, s 44 to 104, d 96.4 to 97.8, with five backless stools each at d 94; the front
  walk is their aisle.
- Planters: four troughs along the face at s 34, 43, 52, 61 (d 2 to 4), one at (122, 64), and a bamboo planter each
  side of the doorway inside the screens (s +/-21, d 10 to 13).
- Seokdeung at (27, 4), (129, 46), (106, 93); bollards at (12, 90), (30, 90), (58, 30), (58, 62); patio heaters at
  (22, 64) and (95, 64).
- Slat screens at s 118, d 56 to 72, and behind the corner zones.
- A service station at s 116 to 124, d 35 to 37.2 (+s); bins at (+/-97, 4); a sign totem each side of the doorway at
  (+/-23.5, 17.5).
- Overhead: under the pergola (terraces 1, 2, 5, 6), six string-light runs and six hanging hanji lanterns from the
  study's beams; on terraces 3 and 4, a lantern under each study umbrella and four string-light runs on eight slim
  posts round the centre.
- A lantern and a tray on each of the five study tables.

The corner zone on the -s side (s -128 to -97, d 9 to 38) and the centre (s +/-21, d 56 to 74) carry the pair's own
programme:
- Terraces 1, 2: the island bar (counter ring 14 x 8 with a centre gantry, 8 stools, oak canopy on four posts) at
  s -121 to -101, d 17 to 31; the fire court (a fire bowl and four armchairs) at the centre.
- Terraces 3, 4: two cabanas (12 square) at s -127 to -98, d 14 to 26; two game tables at the centre with a
  byeongpung each; a third game table replaces the +s corner lounge group.
- Terraces 5, 6: two cabanas as above; loungers replace the outer lounge group on each side (three and a side table)
  and two stand at the centre, all facing out.

### Park (x, z)

Kept as drawn: everything inside x +/-107.1 except the free deck strip; the forecourt bollards at x +/-112; the leg
doors' frames and canopies (x +/-146 to 162, z +/-23).

Routes, 12 wide and empty: a forecourt spine x +/-113 to 125, z -106 to 106; the door approach x +/-108 to 160,
z +/-12; the deck walk z 74 to 86 across the deck. The garden's own paths (9 to 10.8 wide, as the study draws them)
take no pieces.

My pieces:
- Moon-viewing courts (both sides): pyeongsang 10 square at (+/-143, 42), (+/-143, 66), (+/-143, 90), 14 apart; slat
  screens at x +/-155 behind them; a lean rail at z 106, x +/-128 to 156.
- Tea court (LegB side): the kiosk at x 140 to 153, z -52 to -41; tea tables (9 square with cushions) at (135, -68),
  (151, -68), (135, -88), (151, -88), 7 apart; a lean rail at z -106.
- Baduk court (LegA side): game tables at (-143, -42), (-143, -66), (-143, -90); a service station at x -158; two
  byeongpung between the tables; a lean rail at z -106.
- Planters: six per court (24), along the leg glass at x +/-158 and at the court corners.
- Seokdeung: two per court (8), one each side of each leg door (4), two flanking the core lobby's doorway outside
  the lobby forecourt path (5.5, 37.5) and (5.5, 56), and four on the deck (+/-12, 99), (+/-105, 92).
- Deck: loungers at x +/-80, 86, 95, 101, z 88 to 96.2, with a side table between each pair, facing the stadium.
- Bins at (+/-127, +/-22) and (+/-72, 90); sign totems at each leg door (+/-150, 15), the core lobby's forecourt
  (22, 56) and the deck's foot (0, 88).

No seat backs onto a wall: the pyeongsang, tables and loungers stand at least 6 off the leg glass and the guards.

### Lobbies (positions to be checked against b6's item 30.3 frames)

Each leg stop (8): beside the LiftLobby's mouth and clear of it, a bench on one side wall and a console with a jar on
the other, a vitrine, two bamboo planters at the doorway, walnut slat panelling with skirting and crown on the two
side walls, two recessed downlights. The core lobby (39.2 square inside): two benches, console, vitrine, two bamboo
planters, slat panelling on two walls, four downlights. Nothing stands in a mouth or in the 12-wide line from a mouth
to its doorway.

## 5. What gets built, with the restaurant's counterpart, and the estimate

Parts per piece are the restaurant's own counts for the same kind, from an offline mock build of main tallied per
model (constructors in `studio/build/Build/`, `studio/context/SkyGarden.luau`, `studio/context/StreetKit.luau`). The
estimate is pieces times parts per piece; density is only the cross-check at the end.

| Kind | Restaurant counterpart (constructor) | Parts each | Light (`Kit.Light`) | Seats |
|---|---|---|---|---|
| Lounge group: 2 sofas, 2 armchairs, low table, lantern, deck mat | waiting lounge sofa 35 and armchair 22 (`Hall.luau:501`), lounger table 33 (`Service.luau`), table lamp 6 (`Fitout.luau:469`), rug 24 (`Fitout.luau:1548`) | 177 | 1 `Lantern` | 6 |
| Lean rail | terrace lean rail (`Service.luau:1178`) | 10 | none | 0 |
| Backless stool | counter stool (`Furniture.luau:331`) | 33 | none | 1 |
| Planter with tree or bamboo | planter with tree 25 (`Fitout.luau:2602`), lobby bamboo planter 32 (`Circulation.luau:1173`) | 25 or 32 | none | 0 |
| Slat screen | slat screen (`Fitout.luau:2583`) | 16 | none | 0 |
| Byeongpung | folding screen (`Fitout.luau:3014`) | 30 | none | 0 |
| Seokdeung | stone lantern (`Hall.luau:871`) | 11 | 1 `Seokdeung` | 0 |
| Bollard light | Sky Garden bollard (`SkyGarden.luau:520`) | 3 | 1 `GardenBollard` | 0 |
| Patio heater | terrace heater (`Service.luau:820`) | 17 | 1 `PatioHeater` | 0 |
| String-light run | terrace light string (`Service.luau:872`) | 26 | 1 `StringLight` | 0 |
| Hanging hanji lantern | hall hanji lantern (`Hall.luau:965`) | 21 | 1 `GardenLantern` | 0 |
| Table setting: lantern and tray | cabana lantern and table props (`Service.luau:1256`) | 12 | 1 `CabanaLantern` | 0 |
| Service station with ware | sideboard 27 and ware 45 (`Fitout.luau:2361`, `Dining.luau:484`) | 72 | none | 0 |
| Bin | street bin (`StreetKit.luau:196`); the restaurant has none | 4 | none | 0 |
| Sign totem | lobby sign plates (`Circulation.luau:455`); text is section 8's open item | 8 | none | 0 |
| Recessed downlight | recessed downlight (`Fitout.luau:2962`) | 5 | 1 `ShopDown` | 0 |
| Island bar: counter ring, gantry and bottles, under-bar, canopy, 8 stools with backs | bar counter 129, back bar 41, bottles 40, under-bar 82 (`Fitout.luau:2135`, `:1094`), stools 55 (`Furniture.luau:331`) | 830 | 3 `BackBar`, 1 `Lantern` | 8 |
| Fire court: fire bowl, 4 armchairs, 2 side tables | heater's burner, armchair 22, lounger table 33 | 178 | 1 `PatioHeater` | 4 |
| Cabana with dressing | cabana 9 and dressing 119 (`Furniture.luau:891`, `Service.luau:1256`) | 128 | 1 `CabanaLantern` | 4 |
| Game table | game table (`Service.luau:1199`) | 84 | none | 4 |
| Lounger | lounger (`Service.luau:940`) | 25 | none | 1 |
| Side table | lounger side table (`Service.luau`) | 33 | none | 0 |
| Pyeongsang: platform, tea table, 4 cushions, lantern | cabana platform and dressing without its roof and fan | 70 | 1 `CabanaLantern` | 4 |
| Tea table with 4 cushions | lounger table 33 and jeongja cushions 6 each (`SkyGarden.luau:242`) | 57 | none | 4 |
| Tea kiosk with props and 2 stools | drinks cart 156 and props 58 (`Service.luau:1464`) | 214 | 2 `BackBar`, 1 `Lantern` | 2 |
| Lobby furnishing, leg stop | lobby bench 9, console 20, vitrine 18, bamboo planters 64 (`Circulation.luau:916`, `:967`, `:1054`), slat panelling about 180 with skirting 6 and crown 4 (`Architecture.luau:363`), 2 downlights 10, inlay 8, sign plates 6 | 325 | 3 `LiftVaseSpot`, 1 `LiftVitrineGlow`, 2 `ShopDown`, 2 `LiftSignSpot` | 1 |
| Lobby furnishing, core lobby | the same kinds: 2 benches, panelling about 300, 4 downlights | 472 | 3 `LiftVaseSpot`, 1 `LiftVitrineGlow`, 4 `ShopDown`, 2 `LiftSignSpot` | 2 |

Every `Kit.Light` entry named exists in `studio/build/Kit.luau` today; none is added or changed. The two
`LiftSignSpot` per lobby are built only if section 8's signs are.

### Per floor

| Floor | Pieces | Parts | Lights | Seats |
|---|---|---|---|---|
| Terrace base kit (each of six) | 2 lean rails 20, 10 stools 330, 10 planters 250, 2 bamboo planters 64, 4 slat screens 64, 6 seokdeung 66, 8 bollards 24, 4 heaters 68, 5 table settings 60, service station 72, 2 bins 8, 2 totems 16, 2 canopy downlights 10 | 1,052 | 25 | 10 |
| LegTerrace1, 2 each | base 1,052; 6 string runs 156 and 6 hanji lanterns 126; 5 lounge groups 885; island bar 830; fire court 178; lobby 325 | 3,552 | 55 | 53 |
| LegTerrace3, 4 each | base 1,052; 3 umbrella lanterns 18, 4 string runs 104 on 8 posts 24; 4 lounge groups 708; 2 cabanas 256; 3 game tables 252; 2 byeongpung 60; lobby 325 | 2,799 | 46 | 55 |
| LegTerrace5, 6 each | base 1,052; 6 string runs 156 and 6 hanji lanterns 126; 3 lounge groups 531; 2 cabanas 256; 8 loungers 200; 2 side tables 66; lobby 325 | 2,712 | 50 | 45 |
| Six terraces | | **18,126** | 302 | 306 |
| Park forecourts and deck | 6 pyeongsang 420; kiosk 214; 4 tea tables 228; 3 game tables 252; service station 72; 2 byeongpung 60; 24 planters 600; 6 slat screens 96; 4 lean rails 40; 18 seokdeung 198; 6 bins 24; 4 totems 32; 8 loungers 200; 2 side tables 66; 4 door canopy downlights 20 | 2,522 | 31 | 62 |
| Park core lobby | | 472 | 10 | 2 |
| LegPark1, 2 | 325 each | 650 | 16 | 2 |
| Park floor | | **3,644** | 57 | 66 |
| **All nine stops** | | **about 21,770** | **359** | **372** |

Lights by class: PointLight 247, SurfaceLight 70, SpotLight 42 (the 18 `LiftSignSpot` among them wait on the signs).
For scale: the restaurant has 415 lights and 650 seats on 55,965 parts.

**Share of the cap:** about 21,800 of 750,000. With the place at 397,491 and b7's about 17,900, the two SKY GATE
sky-floor consumers bring those floors' own total to: park about 4,105 + b7 2,770 + 3,644 = about 10,500; each
terrace about 170 + b7 150 + mine 2,700 to 3,550.

**Cross-check against the restaurant:** a bar terrace's deck ends at about 3,500 parts on 25,056 square studs, 0.14 per
square stud; floor 181's Sky Garden is 0.15 and the restaurant's Portal terrace 0.35. The Portal's figure is driven by
its grill tables (352 each) packed at 6-wide aisles; these decks keep the study's five tables at their drawn spacing
and five 12-wide routes, so the kinds and the per-piece detail match the restaurant while the spacing is the study's.
The count is a result, not a target.

## 6. Finishes (all existing entries; no new value)

| Use | Entry |
|---|---|
| Timber: frames, slats, platforms, rails, canopy, pergola hangers | `K:SeoulTowers.TowerOak` |
| Stone: planter troughs, seokdeung, fire bowl, kiosk and bar plinths | `K:SeoulTowers.TowerConcrete` |
| Dark metal: legs, posts, heater bodies, bins | `K:SeoulTowers.TowerSteel` |
| Brass: sabots, lean-rail caps, bar foot rail, totem plates | `K:SeoulTowers.TowerAccentMetalSkyGate` |
| Lantern paper and lit faces | `K:SeoulTowers.TowerHanji`, `K:SeoulTowers.TowerWarm` |
| Outdoor fabric: cabana drapes, cushions, deck mats | `K:SeoulTowers.TowerCanopy` |
| Plants in my planters | `K:SeoulTowers.TowerBamboo`, `TowerPine`, `TowerLeaf`, `TowerTrunk` |
| Upholstery on sofas, armchairs and stools (house look, for the user to see listed) | `P:OatmealLinen`, `P:CharcoalWool` |
| Lobby interiors, matching the house LiftLobby beside them | `P:Walnut`, `P:BlackStone`, `P:Hood`, `P:Glow`, `P:Stainless` |

Palette, Finish and Lighting are untouched. The two upholstery entries are the only house finishes outside the
lobbies; if the user prefers tower entries only, `TowerCanopy` takes their place.

## 7. Files, elements and checks

Files (this package's own, after b6's skeleton lands):
- `tools/rs/seoul-facades/src/game/fitout/skygate_sky.rs` and `skygate_sky/{layout,park,terrace,lobby}.rs`: the
  placement tables (one named constant per position, in `s`, `d` or x, z) and the per-zone builders.
- `tools/rs/seoul-facades/tests/fitout_skygate_sky.rs`: the keep-out and reach tests below.

Pieces asked of b6's shared `src/game/fitout/pieces.rs` (each taking its finishes as inputs): sofa, armchair, low
table, side table, table lantern, deck mat, lean rail, backless stool, stool with back, planter with plant, bamboo
planter, slat screen, byeongpung, seokdeung, bollard light, patio heater, fire bowl, string-light run, hanging
lantern, tray, service station, bin, sign totem, recessed downlight, bar counter run, bar gantry, cabana, game table,
lounger, pyeongsang, tea table with cushions, kiosk, lobby bench, console with jar, vitrine, slat panelling run.

Elements (Atomic, kind `Fitout`, one per stop and zone, so a change rebuilds one zone):
- park: `forecourt-a-north`, `forecourt-a-south`, `forecourt-b-north`, `forecourt-b-south`, `deck`, `core-lobby`;
- LegPark1, LegPark2: `lobby`;
- each LegTerrace: `lobby`, `stop`, `lounge-a`, `lounge-b`, `centre`, `corner`, `front`, `overhead`, `lights`.

Construction architecture (`docs/ops/rules.md`): the package first reserves its keep-outs from the study's and b7's
own sources (the routes of section 4, the lobby mouths, every b7 Seat's 6-wide reach, the walk prisms, the guards),
then places from the tables; a clash is an assertion in the test, never a search. Tests: no piece's footprint enters
a route, a mouth or a reach; every Seat of mine has a clear side; no part crosses a guard or leaves its deck;
`towers.coplanar` stays clean; the other elements' output hashes are unchanged (the expected diff is the new `Fitout`
elements only). No Play is needed for the plan; the build's one Play (seats sit, lobbies walk) is the director's to
release.

## 8. Open items for the director

1. **Signs** (b6: rows cannot carry text today). Proposed: b6 adds a sign field to `GameOut` and the page with the
   skeleton; until then the totems are built as plates without text only if the user accepts that, otherwise they wait.
   The signs wanted, each one Hangul line over one English line, house sign plate sizes (`Kit.Display`), no middle
   dot:
   - each terrace doorway, two totems: the floor's name and storey, and "기둥 승강기 PILLAR LIFTS";
   - park leg doors, one each: "1번 기둥 승강기 PILLAR 1 LIFTS", "2번 기둥 승강기 PILLAR 2 LIFTS" (`Kit.Lifts.TowerBanks`);
   - core lobby forecourt: "중앙 승강기 CENTRAL LIFTS";
   - deck foot: "전망대 OBSERVATION DECK";
   - one plate inside each lobby beside the mouth: the stop's name.
   The terraces need display names for those plates. Proposed: 1, 2 "달빛 바 TERRACE BAR"; 3, 4 "다실 TEA TERRACE";
   5, 6 "전망 라운지 SKY LOUNGE".
2. **Lobby interiors** wait on b6's item 30.3 frames; the counts hold, the positions are set then.
3. **The doorways** (b6's, inside item 30): the frame and leaves across the LegPark and terrace doorways.
4. **Runtime** is out of scope here and is a later brief: the bar, kiosk and game tables are furniture with Seats, with
   no service, ordering or game.

## 9. Departures from the accepted study

None. No study piece moves, changes size or is removed, and none is blocked: every route above passes round the
study's pieces as drawn. Everything in section 5 is an addition (rules.md "Building in the place": the study is the
floor).

Three choices are the builder's and are listed for the user's word, with one proposed answer each:
1. **The six terraces differ in programme** (three pairs) where the study gives all six one furniture set. Proposed:
   accept the three pairs; the study's own pieces are identical on all six as drawn.
2. **Pieces hang from the study's pergola** (string lights and lanterns) and stand under its umbrellas. Proposed:
   accept; the pergola and umbrellas are unchanged.
3. **House upholstery in a tower** (`P:OatmealLinen`, `P:CharcoalWool` on loose seating). Proposed: accept, as the
   lobbies already use house finishes.
