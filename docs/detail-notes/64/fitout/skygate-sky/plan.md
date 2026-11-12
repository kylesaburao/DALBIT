# skygate-sky: fit-out plan for SKY GATE's sky floors (brief 64 item 32, step 1)

Builder: skygate-sky. Brief: `docs/detail-notes/64/fitout-brief.md`. No code is written; nothing here is built until
the director releases it. Coordinates are tower-local studs (x, y up, z; LegA is the -x leg, LegB the +x leg, +z faces
the stadium; `tools/rs/seoul-facades/src/run/place.rs`). On a terrace, `s` runs along the leg face from its centre and
`d` runs out from the face.

## 1. The floors and what is there today

Nine lift stops (`Kit.Lifts.TowerFloors`, `studio/lifts/LiftTowerRows.luau`): the park SkyFloor (core bank, floor
1,701), LegPark1 and LegPark2 (the leg banks' stops on the park, 1,701), LegTerrace1 to 6 (deck tops 1,852.6, 1,957.6,
2,067.6, 2,172.6, 2,282.6, 2,387.6; odd numbers on LegA, even on LegB).

Sources of the survey: the crate at main (`src/study/gate/{terrace,furniture,lift_stop}.rs`, `src/study/park/*.rs`,
`data/park.json`, `src/game/park/*`, `src/game/ground/legs.rs`), the committed page's `Elements` table
(`studio/context/SeoulPlanTowers.luau`), and one read-only `studio-reader` pass over MOONLIGHT (no Play, no write).

| Floor | Size | Parts today | Lights | Seats | What it holds |
|---|---|---|---|---|---|
| Park (SkyFloor) | 325 x 216.4 | about 4,105 | 21 (15 bollards, 4 uplights, 2 lift door spots) | 12 | the garden (paths, pool, jeongja, stone terraces, planting, oak deck, 6 telescopes, 6 benches), two paved forecourts 54 x 216 that are empty but for 10 bollards, the core lobby shell (39.2 square inside) with a bare LiftLobby |
| LegPark1, LegPark2 | a lift hall 26 wide, 9.5 deep, 14 high (the LiftLobby model is 30 wide and 23.5 deep with its shafts), inside a leg shell about 46 wide | 41 each | 2 each | 0 | a LiftLobby and nothing else |
| LegTerrace1 to 6 | deck 261 x 96 (slab 265 x 100) | about 120 on the deck, 49 in the stop | 2 each (lift door spots); none on the deck | 0 | 5 tables with 20 stools, 3 benches, 2 planters, a hedge bed, 4 trees, a pergola (1, 2, 5, 6) or 3 umbrellas (3, 4), glass balustrade, the lift stop's portal, screens and canopy |

The terraces carry about 0.005 parts per square stud. The restaurant's own terrace (the Portal zone) carries 0.35, its
lounge and dining zones 0.43 to 0.77, and floor 181's Sky Garden 0.15 (offline mock build tallies over
`studio/snapshots/building.sums`, README sections 18 and 24).

Clear height: the ceiling painting is at 2,556.6, about 855 over the park. The terraces are under the lintel, not
open to sky; the next slab on the same leg is 215 up.

## 2. Boundaries, as agreed (facts for this plan)

**b6** (crate owner; its answers to the fit-out builders, 2026-11-12):
- b6 lands a skeleton: one ElementKind `Fitout`, `src/game/fitout.rs` with a submodule stub per package, one merge
  point in `run/tower.rs`. This package owns only `src/game/fitout/skygate_sky.rs`, its folder and its tests.
- Element ids are one per stop and zone: `seoul.towers.facade.towers.SkyGate.fitout.<stop>.<zone>.<n>`. Models sit
  flat in the tower's container, named `Fitout-<Stop>-<zone>` by one function in b6's skeleton (use it, never a
  literal): a model inside the stop's model would be left unparented, since pages write elements in id order and
  `fitout` sorts before `lobby`. New rows never join an existing element.
- Rows carry parts with collide, seat and shadow flags and lights through `game::GameLight` (class
  `kit:<Kit.Light entry>`). **Signs are not possible today** (`GameOut` has no sign field; the page writes no `Signs`
  table): b6 looks at it with the skeleton. Section 8 lists the signs as an open item.
- Shared furniture pieces live in one module, `src/game/fitout/pieces.rs`, owned by b6; each piece takes its finishes
  as inputs. Section 7 is this package's piece list for b6 to merge.
- Finishes: `Kit.SeoulTowers` entries for anything architectural; existing house `P:<Palette>` entries resolve and
  suit loose furniture and upholstery, listed for the director and the user (section 6).
- b6 keeps: every LiftLobby model (walls, floor slab, ceiling, doors and frames, door spots, seams), each stop's shell
  or core, the study pieces (glass, portals, sills, canopies). b6 does not dress the lobbies in item 30.3.
- **The lobby's dressing is the fit-out's**, in its own Fitout elements standing proud of b6's faces (`COPLANAR_SET`
  or more), never in b6's element: slat cladding, a ceiling raft and floor joints. It is the same on all 14 tower
  stops, so it is one shared "lift lobby dressing" piece in `pieces.rs` that each package calls. The floor work must
  raise no lip at the lift doors or the mouth.
- Runtime fittings (`studio/lifts`, from the Lifts rows; not modelled here): the call panel, door displays and held
  strips are on the lift wall, and the directory plate is in the bay beside the last door on the lift wall's line.
  The side walls carry none. The whole lift wall's face and the directory bay are a keep-out for the dressing and the
  furniture.
- Item 30.3 turns every SKY GATE LiftLobby square to the tower (today they stand 29 degrees off). The hall in front
  of the lift doors is certain; the shell space beside the LiftLobby box in the legs is to be confirmed and this plan
  does not count on it. **Every position inside a shell in this plan is "to be checked"** against b6's frames.
- The leg stops' doorways are open today: b6 checked all 8 in MOONLIGHT (rays at floor + 3, 7 and 11 run clear from
  each lobby to the park or the deck). Item 30.3 keeps the doorways.
- Keep-outs: README section 4 (12 primary routes, 6 aisles), each lobby mouth clear, the park's paths and the
  terraces' decks are walk prisms, every reachable edge over a drop keeps its guard.

**b7** (`docs/detail-notes/64/b7-detail-plan.md` sections 3 and 6; `fitout-brief.md` Boundaries):
- b7 keeps, on the park: stone coursing, the garden's paving and deck joints, bed kerbs, stair nosings and 6 step
  lights, all planting, rocks and moss, the stepping stones, the jeongja with its lanterns, tea table and cushions,
  pool coping, guard posts, one seating wall along the garden walk, the 6 tower plates and the telescopes' detail,
  the 6 benches. The 15 bollards and 4 uplights stay as b6 built them.
- b7 keeps, on each terrace: the 3 benches (legs, backs, Seats, at the study's places: the user, item 31.3.5), the 5
  tables' bodies and the 20 stools with Seats, soil, kerb and shrubs in the 2 planters and the hedge bed, the 4
  trees (made richer, with limbs and lobes), deck joints and a border band, balustrade posts, soffit ribs.
- Mine: terrace lighting, bar and lounge furniture, signage, bins, drink ledges (the lean rails below), the lift
  lobbies' furnishing, table-top objects (a lantern with its light and a tray on each study table), the joints and
  border band of the park's two forecourt paving slabs (the director's call; b7's joints cover the garden's paving
  and the deck), and everything else those floors need.
- A 6-wide reach to every b7 Seat stays clear of my pieces. b7 adds nothing on open paving but the seating wall and
  the plates (beside the telescopes at the guard), so the forecourts and the free deck are mine. Planter boxes I add
  stand on paving and carry their own plants; they are furniture, not garden beds.
- b7's shared `src/game/strips.rs` is used for every inset joint, not copied.

**skygate-lobby** (the sibling) holds the ground hall and the street-level stops; no piece or floor is shared.

## 3. Programme

The park stays a Korean garden (brief 64 items 13 and 14): nothing is added inside the garden, on its beds, on its
paths, in the pool or on the stone terraces. The fit-out furnishes the two empty forecourts, the free strip of the
oak deck and the three lobbies. The terraces, which the user asked to have "their own patio and seating areas",
become three pairs of outdoor rooms for adults, one pair per height band, sharing one base kit.

| Floor | Programme |
|---|---|
| Park, north half of each forecourt (toward the stadium) | **Moon-viewing courts:** three pyeongsang (low oak platforms with a tea table, four cushions and a lantern) per side, slat screens and planters behind them, a lean rail at the glass guard |
| Park, south half of the LegB forecourt | **Tea court:** a tea kiosk (the restaurant's drinks cart, as a tea counter) and four low tea tables with cushions |
| Park, south half of the LegA forecourt | **Baduk court:** three game tables (baduk and janggi) with a service station |
| Park, oak deck | Four loungers and a side table at each end, between the telescopes and the perimeter path; 4 seokdeung |
| Park, core lobby and LegPark1, 2 | Dressed and furnished lift lobbies |
| LegTerrace1, 2 | **Terrace bar:** an island bar with 8 stools under an oak canopy, five lounge groups, four high-top sets, a fire court |
| LegTerrace3, 4 | **Tea and game terrace:** two cabanas, three game tables, four pyeongsang, four lounge groups |
| LegTerrace5, 6 | **Observation lounge:** two cabanas, eight loungers facing out, four high-top sets, three lounge groups |
| Every terrace | The base kit: lean rails with stools at the front balustrade, lanterns and bollards, planters, heaters, a service station, bins, the dressed lobby, a lantern and tray on each study table |

Renders (top-down; study and b7 pieces in grey, routes in blue, mine in oak):
- `park-skyfloor-legpark.svg`: the park SkyFloor with LegPark1 and LegPark2's doorways.
- `terrace-1-2-bar.svg`, `terrace-3-4-tea.svg`, `terrace-5-6-observation.svg`: the six terraces. The two terraces of
  a pair share one layout in `s`, `d` and the leg mirrors it, so each sheet is both floors' plan.
- `lobbies.svg`: the leg stops' lift hall (all eight are the same) and the park's core lobby.

## 4. Layout and clearance

### Terraces (all six; `s`, `d`)

Kept as drawn (study, b7): benches at s 0 and +/-79.5, d 3 to 7; tables at (0, 30), (+/-82.2, 30), (+/-41.1, 62) with
stools at +/-6; planters s +/-108.5 to 128.5, d 80 to 96; hedge bed s +/-39.75, d 91 to 97; back trees at
(+/-124.5, 14), crown radius 4 to 6 in the study and richer in b7's pass; pergola posts (+/-52, 22) and (+/-52, 72);
umbrella poles at the three d 30 tables' centres (terraces 3, 4); the stop's sill s +/-23, d 0 to 16, its side
screens at s +/-24 to d 16.2.

Keep-outs reserved before any piece: the routes below; every b7 Seat's 6-wide reach (benches to d 13; table groups
to 13.2 from the table's centre); each back tree's crown, read from b7's landed trees (the study's radius is 4 to 6;
my nearest piece is 9.2 from a trunk); the lobby mouth.

Primary routes, each 12 wide and empty:
- Two door legs, s 9 to 21 on each side of the doorway bench, d 8 to 40, from the sill to the cross band. Between the
  mouth and d 8 the way is the study's: the mouth is 26 wide (s +/-13) and the middle bench, 18 wide at d 3 to 7,
  stands before it, leaving 4 each side at the mouth and 15 between the bench's end and the side screen from the
  sill outward. The user kept that bench where the study draws it (item 31.3.5); section 9 lists it. None of my
  pieces stands on the sill but the two bamboo planters at its outer edges.
- The cross band, d 40 to 52, s -126 to 126 (the study leaves 38 to 54 between the two table rows).
- Two spines, s 60 to 72 on each side, d 8 to 88, reaching the outer benches' fronts.
- The front walk, d 76 to 88, s -104 to 104.

One 6-wide aisle each side along the face, d 4 to 10, s 29 to 60, from the spine to the face zone's seats.

My pieces (base kit; +s given, -s mirrored unless said):
- Lounge groups (14 x 16: two sofas, two armchairs, a low table with a lantern, two side tables, on a deck mat),
  floated off every edge: at s 78 to 92 and s 98 to 112, d 56 to 72 (both sides), 6 apart; one more at s 100 to 114,
  d 15 to 31 (+s only), 10.5 from the back tree's trunk.
- Lean rails (the drink ledges) at the front balustrade, s 44 to 104, d 96.4 to 97.8, with five backless stools each
  at d 94; the front walk is their aisle.
- Planters: four troughs along the face at s 34, 43, 52, 61 (d 1 to 3), one at (122, 64), and a bamboo planter each
  side of the doorway inside the screens (s +/-21 to 23, d 9.5 to 13.5).
- Seokdeung at (26.5, 3), (129, 46), (106, 93); bollards at (12, 90), (30, 90), (58, 30), (58, 62); patio heaters at
  (24, 54) and (95, 74.5), each outside every aisle between groups.
- Slat screens: two 8-long panels end to end at s 118, d 56 to 72, on each side (4).
- A service station at s 118 to 126, d 36 to 38.2 (+s), 6.4 from the corner lounge group; bins at (+/-97, 4); a sign totem each side of the doorway at
  (+/-26, 18.5), clear of the screen posts.
- A lantern and a tray on each of the five study tables, set beside the centre (2 off it), so they clear the
  umbrella poles on terraces 3 and 4.
- Overhead on terraces 1, 2, 5, 6, hung from the study's pergola slats (underside about 15.8 over the deck): six
  string-light runs, two end to end along s -50 to 50 (the slats' span) at each of d 27, 47 and 67, tied to the
  slats they cross, and six hanging hanji lanterns, each under a slat (the slats run along d at every 10 of s) and
  clear of the beams, at (+/-30, 37), (+/-10, 57), (+/-30, 62). The lantern is the house's hanji lantern at half its
  height (4 wide, 5 tall, the same parts), so it hangs from the slat to about 10 over the deck, a door's height. On terraces 3 and 4: a lantern
  hung under each study umbrella's rim, about 10 over the deck, and six lantern posts at (+/-30, 38.5), (+/-56, 38.5),
  (0, 54), (0, 74.5), each outside every route and Seat reach.

The face zone (s 32 to 58, d 10 to 21), the -s corner zone and the centre carry the pair's own programme:
- Terraces 1, 2: four high-top sets (8 square with four stools) at (+/-36, 15) and (+/-50, 15), 6 apart; the island
  bar (counter ring 14 x 8 with a centre gantry, 8 stools, oak canopy on four posts) at s -120 to -100, d 22 to 36,
  9.2 from the back tree's trunk and 10.6 from the nearest study stool; the fire court at the centre (a fire bowl at
  (0, 64), four armchairs at 6.2 round it, side tables at (-6.2, 57.8) and (6.2, 70.2)).
- Terraces 3, 4: four pyeongsang (10 square) at (+/-37, 16) and (+/-53, 16), 6 apart; two cabanas (12 square) at
  s -125.5 to -113.5 and s -107.5 to -95.5, d 24 to 36, 6 apart, 6.4 off the side guard, 10 from the tree's trunk;
  two game tables at (+/-10, 64) with a byeongpung at s +/-21.5, 6.25 behind each table's outer seat; a third game table at (107, 23) in place of the +s
  corner lounge group.
- Terraces 5, 6: the high-tops and the cabanas as above; in place of the outer lounge group on each side, three
  loungers at s 100, 105, 110 (s 98.3 to 111.7, d 60 to 68.2; 6.3 from the inner group and from the screen) with a
  side table at their head and an umbrella at (102.5, 64); two loungers at the centre (s +/-2.5) under an umbrella at
  (0, 64); a rolled throw on each lounger; four telescopes at the side balustrades, (+/-129, 54) and (+/-129, 74). All
  loungers face out.

The pergola's posts are the study's furniture, not structural columns (README section 3 lists those), so section 4's
6 to a column is not applied to them; the nearest of my pieces, a high-top set, is 2.1 from a post.

### Park (x, z)

Kept as drawn: everything inside x +/-107.1 except the free deck strip; the forecourt bollards at x +/-112; the leg
doors' frames and canopies (x +/-146 to 162, z +/-23).

Routes, 12 wide and empty: a forecourt spine x +/-113 to 125, z -106 to 106; the door approach x +/-108 to 160,
z +/-12; the deck walk z 74 to 86 across the deck. The garden's own paths (9 to 10.8 wide, as the study draws them)
take no pieces, and no piece stands on a bed.

My pieces:
- Moon-viewing courts (both sides): pyeongsang 10 square at (+/-143, 42), (+/-143, 66), (+/-143, 90), 14 apart; slat
  screens at x +/-155 behind them; a lean rail at z 106, x +/-128 to 156.
- Tea court (LegB side): the kiosk at x 140 to 153, z -52 to -41; tea tables (9 square with cushions) at (135, -68),
  (151, -68), (135, -88), (151, -88), 7 apart; a lean rail at z -106.
- Baduk court (LegA side): game tables at (-143, -42), (-143, -66), (-143, -90); a service station at x -158; two
  byeongpung between the tables; a lean rail at z -106.
- Planters: six per court (24), along the leg glass at x +/-158 and at the court corners; a bamboo planter each side
  of each leg door (4) at (+/-157, +/-16), under the canopy, outside the door approach and 2 clear of the study's
  door leaves.
- Seokdeung (16): two per court (8), one each side of each leg door (4), four on the deck at (+/-12, 90) and
  (+/-105, 92).
- Deck: loungers at x +/-80, 86, 95, 101, z 88 to 96.2, facing the stadium, with one side table at each end between
  its two pairs (2), an umbrella between the loungers of each pair (4) and a rolled throw on each lounger. They stand
  between the deck walk and the guard; the nearest telescope is 13.6 away.
- Bins at (+/-127, +/-22) and (+/-72, 90); a sign totem at each leg door (+/-150, 15); a sign plate on the core
  shell's outer wall beside its doorway.
- Forecourt floor: inset joints on an 18 module and a border band on both slabs, a border round each court and a
  threshold inlay at each leg door.

Outdoors no seat backs onto a wall: the pyeongsang, tables and loungers stand at least 6 off the leg glass and the
guards.

### Lobbies (`lobbies.svg`; positions to be checked against b6's item 30.3 frames)

Each leg stop (8), in the lift hall only (26 wide, v -13 to 13; 9.5 deep; doors at v -10.5 to -5.5 and 0 to 5, the
call panel at v -2.75, the directory bay at v 5 to 13, the staff teleport's landing at v 9, 4.75 from the lift wall:
`src/game/park/lobby/layout.rs`). The keep-out is the lift wall's whole face and the bay, to 4 from the lift wall,
and the landing. Outside it:
- the shared lobby dressing: walnut slat cladding with skirting and crown on the two side walls, standing
  `COPLANAR_SET` proud of b6's flat walnut panelling there, from 4 off the lift wall to the mouth and clear of the
  bay's return; a ceiling slat raft under b6's ceiling between its glowing slots; flush floor joints;
- one bench (5 long) on the -v side wall, the side away from the bay and the landing. It is a wall bench, as the
  house hall's own (`Circulation.luau:916`), which the seating rule exempts as built-in.
The +v side wall takes only its slats. The house hall's console, vitrine and hanji panel stand on its end wall; a leg
hall has none (its mouth is open), so those are in the core lobby only. The plant is the pair of bamboo planters at
the doorway. The stop's names are on the runtime directory. b6's LiftLobby already carries the stone wainscot, flat
walnut panelling, the ceiling with its four glowing slots and the door spots (`LiftHallWainscot`, `LiftHallPanel`,
`LiftHallCeiling`, `LiftHallSlot`, `LiftDoorSpot`).

The core lobby: the same dressing in its hall. The LiftLobby model (30 wide, 23.5 deep) leaves, in the 39.2-square
room, a space 15.7 deep and 39.2 wide between its mouth and the doorway wall, and 4.6 beside it on each side, which
takes nothing. In that space: slat panelling on the two side walls and on the doorway wall each side of the doorway,
a wall bench on each side wall (the room's width in front of it), a console with a jar under a walnut-framed backlit
hanji panel and a vitrine on the doorway wall (each lit), two bamboo planters beside the doorway, a ceiling raft with
four downlights, flush floor joints. The 12-wide line from the lobby's mouth to the 12.6 doorway is empty. The house
hall's moon is not built: it is MOONLIGHT's own mark on its own floors.

## 5. What gets built, with the restaurant's counterpart, and the estimate

Parts per piece are the restaurant's own counts for the same kind, from an offline mock build of main tallied per
model (constructors in `studio/build/Build/`, `studio/context/SkyGarden.luau`, `studio/context/StreetKit.luau`). The
estimate is pieces times parts per piece; density is only the cross-check at the end.

| Kind | Restaurant counterpart (constructor) | Parts each | Light (`Kit.Light`) | Seats |
|---|---|---|---|---|
| Lounge group: 2 sofas, 2 armchairs, low table, 2 side tables, lantern, deck mat | waiting lounge sofa 35 and armchair 22 (`Hall.luau:501`), lounger table 33 (`Service.luau`), table lamp 6 (`Fitout.luau:469`), rug 24 (`Fitout.luau:1548`) | 243 | 1 `Lamp` | 6 |
| High-top set: table and 4 stools | high-top with stools (`Furniture.luau:516`, `Fitout.luau:1720`) | 173 | 1 `Lantern` (warm; the club's `TablePuck` is not used) | 4 |
| Lean rail | terrace lean rail (`Service.luau:1178`) | 10 | none | 0 |
| Backless stool | counter stool (`Furniture.luau:331`) | 33 | none | 1 |
| Planter with tree (a board-formed trough with a brass lip) | planter with tree 25 (`Fitout.luau:2602`) | 25 | none | 0 |
| Bamboo planter | lobby bamboo planter 32 with its spot (`Circulation.luau:1173`) | 32 | 1 `LiftPlanterSpot` inside the core lobby; outdoors 1 `GardenUplight` in the planter | 0 |
| Umbrella; rolled throw; telescope | terrace umbrella 11 (`Service.luau:1000`), lounger throw 1, telescope 6 (`Service.luau:1143`) | 11; 1; 6 | none | 0 |
| Slat screen | slat screen (`Fitout.luau:2583`) | 16 | none | 0 |
| Byeongpung | folding screen (`Fitout.luau:3014`) | 30 | none | 0 |
| Seokdeung | stone lantern (`Hall.luau:871`) | 11 | 1 `Seokdeung` | 0 |
| Bollard light | Sky Garden bollard (`SkyGarden.luau:520`) | 3 | 1 `GardenBollard` | 0 |
| Lantern post | street lantern (`StreetKit.luau:139`) | 15 | 1 `Seokdeung` | 0 |
| Patio heater | terrace heater (`Service.luau:820`) | 17 | 1 `PatioHeater` | 0 |
| String-light run | terrace light string (`Service.luau:872`) | 26 | 1 `StringLight` | 0 |
| Hanging hanji lantern | hall hanji lantern (`Hall.luau:965`), half its height | 21 | 1 `Lantern` | 0 |
| Umbrella lantern | table lamp (`Fitout.luau:469`) | 6 | 1 `CabanaLantern` | 0 |
| Table setting: lantern and tray | cabana lantern and table props (`Service.luau:1256`) | 12 | 1 `CabanaLantern` | 0 |
| Service station with ware | sideboard 27 and ware 45 (`Fitout.luau:2361`, `Dining.luau:484`) | 72 | none | 0 |
| Bin | street bin (`StreetKit.luau:196`); the restaurant has none | 4 | none | 0 |
| Sign totem; wall sign plate | lobby sign plates (`Circulation.luau:455`); text is section 8's open item | 8; 3 | none | 0 |
| Recessed downlight | recessed downlight (`Fitout.luau:2962`) | 5 | 1 `ShopDown` | 0 |
| Island bar: counter ring 129, gantry 41, bottles 40, under-bar 82, 8 stools with backs 440, oak canopy on four posts 70, plinth and foot rail 28 | bar counter, back bar, bottles, under-bar (`Fitout.luau:2135`, `:1094`), stools 55 (`Furniture.luau:331`), slat raft (`Raft.luau:72`) | 830 | 3 `BackBar`, 1 `Lantern` | 8 |
| Fire court: fire bowl, 4 armchairs, 2 side tables | heater's burner 24, armchair 22, lounger table 33 | 178 | 1 `PatioHeater` | 4 |
| Cabana with dressing | cabana 9 and dressing 119 (`Furniture.luau:891`, `Service.luau:1256`) | 128 | 1 `CabanaLantern` | 4 |
| Game table | game table (`Service.luau:1199`) | 84 | none | 4 |
| Lounger | lounger (`Service.luau:940`) | 25 | none | 1 |
| Side table | lounger side table (`Service.luau`) | 33 | none | 0 |
| Pyeongsang: platform, tea table, 4 cushions, lantern | cabana platform and dressing without its roof and fan | 70 | 1 `CabanaLantern` | 4 |
| Tea table with 4 cushions | lounger table 33 and jeongja cushions 6 each (`SkyGarden.luau:242`) | 57 | none | 4 |
| Tea kiosk with props and 2 stools | drinks cart 156 and props 58 (`Service.luau:1464`) | 214 | 2 `CaseGlow`, 1 `CartCanopy` | 2 |
| Lift lobby dressing (shared piece): side-wall slats 40 with skirting 4 and crown 2, ceiling raft 27, floor joints 8 | the house lift hall's slats, wainscot and ceiling slats (`Core.luau:261`), reduced to the two side walls | 81 | none | 0 |
| Lobby bench; console with jar; framed hanji panel | `Circulation.luau:916`; `:967`; the hall's panel (`Core.luau:507`) | 9; 20; 6 | console 1 `LiftVaseSpot` | bench 1 |
| Vitrine | `Circulation.luau:1054` | 18 | 1 `LiftVitrineGlow` | 0 |
| Core room: panelling on about 57 of wall 220 with skirting 10 and crown 4, ceiling raft 40, floor joints 16 | panelling (`Architecture.luau:363`), raft (`Raft.luau:72`) | 290 | none | 0 |
| Forecourt floor: joints and border bands on both slabs, court borders, door inlays | tile joints and thresholds (`Surfaces.luau:44`, `Architecture.luau:683`) | 62 in all | none | 0 |

Every `Kit.Light` entry named exists in `studio/build/Kit.luau` today; none is added or changed.

### Per floor

| Floor | Pieces | Parts | Lights | Seats |
|---|---|---|---|---|
| Terrace base kit (each of six) | 2 lean rails 20, 10 stools 330, 10 planters 250, 2 bamboo planters 64, 4 slat screens 64, 6 seokdeung 66, 8 bollards 24, 4 heaters 68, 5 table settings 60, service station 72, 2 bins 8, 2 totems 16, 2 canopy downlights 10 | 1,052 | 27 | 10 |
| Leg lobby (each terrace) | dressing 81, bench 9 | 90 | 0 | 1 |
| LegTerrace1, 2 each | base 1,052; 6 string runs 156 and 6 hanji lanterns 126; 5 lounge groups 1,215; island bar 830; fire court 178; 4 high-tops 692; lobby 90 | 4,339 | 53 | 69 |
| LegTerrace3, 4 each | base 1,052; 3 umbrella lanterns 18 and 6 lantern posts 90; 4 lounge groups 972; 2 cabanas 256; 3 game tables 252; 2 byeongpung 60; 4 pyeongsang 280; lobby 90 | 3,070 | 46 | 71 |
| LegTerrace5, 6 each | base 1,052; 6 string runs 156 and 6 hanji lanterns 126; 3 lounge groups 729; 2 cabanas 256; 8 loungers 200 with 8 throws 8; 2 side tables 66; 3 umbrellas 33; 4 telescopes 24; 4 high-tops 692; lobby 90 | 3,432 | 48 | 61 |
| Six terraces | | **21,682** | 294 | 402 |
| Park forecourts and deck | 6 pyeongsang 420; kiosk 214; 4 tea tables 228; 3 game tables 252; service station 72; 2 byeongpung 60; 24 planters 600; 6 slat screens 96; 4 lean rails 40; 16 seokdeung 176; 6 bins 24; 2 totems 16 and a wall plate 3; 8 loungers 200 with 8 throws 8; 4 umbrellas 44; 2 side tables 66; 4 door canopy downlights 20; forecourt floor 62 | 2,601 | 29 | 62 |
| Park core lobby | dressing 81; core room 290; 2 benches 18; console 20; hanji panel 6; vitrine 18; 2 bamboo planters 64; 4 downlights 20 | 517 | 8 | 2 |
| LegPark1, 2 | each: lobby 90 and 2 bamboo planters 64 at the door (each with a `GardenUplight`) | 308 | 4 | 2 |
| Park floor | | **3,426** | 41 | 66 |
| **All nine stops** | | **about 25,110** | **335** | **468** |

Lights by class: PointLight 287, SurfaceLight 29, SpotLight 19. For scale: the restaurant has 415 lights and 650
seats on 55,965 parts.

**Share of the cap:** about 25,100 of 750,000 (the place is at 397,491; b7's pass is about 17,900).

**Cross-check against the restaurant:** a bar terrace's deck ends at about 4,520 parts (mine 4,249, the study's 120,
b7's about 150) on 25,056 square studs, 0.18 per square stud; floor 181's Sky Garden is 0.15 and the restaurant's
Portal terrace 0.35. The kinds of the restaurant's terrace and lounges are on these decks at the restaurant's own
per-piece detail (lounge groups, bar, high-tops, cabanas, loungers with umbrellas and throws, telescopes, game
tables, heaters, string lights, lanterns, trough planters, screens, a service station); its grill tables are not,
since these floors have no food service. The remaining gap to 0.35 is spacing the study fixes: its five tables stand
40 to 80 apart where the Portal packs 352-part grill tables at 6-wide aisles, and b7's reach to each of its 23 Seats
stays clear. The count is a result, not a target.

## 6. Finishes (all existing entries; no new value)

| Use | Entry |
|---|---|
| Timber: frames, slats, platforms, rails, canopy, pergola hangers | `K:SeoulTowers.TowerOak` |
| Stone: planter troughs, seokdeung, fire bowl, kiosk and bar plinths | `K:SeoulTowers.TowerConcrete` |
| Dark metal: legs, posts, heater bodies, bins | `K:SeoulTowers.TowerSteel` |
| Brass: sabots, lean-rail caps, bar foot rail, totem plates | `K:SeoulTowers.TowerAccentMetalSkyGate` |
| Outdoor fabric: lantern paper (opaque, as the house lantern's; the light inside does the glowing), cabana drapes, cushions, throws, umbrellas, deck mats | `K:SeoulTowers.TowerCanopy` |
| Plants in my planters | `K:SeoulTowers.TowerBamboo`, `TowerPine`, `TowerLeaf`, `TowerTrunk` |
| Forecourt joints | `K:SeoulTowers.TowerJoint` |
| Upholstery on sofas, armchairs and stools (house look, for the user to see listed) | `P:OatmealLinen`, `P:CharcoalWool` |
| Lobby interiors, matching the house LiftLobby beside them | `P:Walnut`, `P:BlackStone`, `P:Hood`, `P:Glow`, `P:Stainless` |

Palette, Finish and Lighting are untouched. The two upholstery entries are the only house finishes outside the
lobbies; if the user prefers tower entries only, `TowerCanopy` takes their place.

## 7. Files, elements and checks

Files (this package's own, after b6's skeleton lands):
- `tools/rs/seoul-facades/src/game/fitout/skygate_sky.rs` and `skygate_sky/{layout,park,terrace,lobby}.rs`: the
  placement tables (one named constant per position, in `s`, `d` or x, z) and the per-zone builders.
- `tools/rs/seoul-facades/tests/fitout_skygate_sky.rs`: the keep-out and reach tests below.

Pieces asked of b6's shared `src/game/fitout/pieces.rs` (each taking its finishes as inputs): lift lobby dressing,
sofa, armchair, low table, side table, table lantern, deck mat, high-top, lean rail, backless stool, stool with back,
planter with plant, bamboo planter, slat screen, byeongpung, seokdeung, bollard light, lantern post, patio heater,
fire bowl, string-light run, hanging lantern, umbrella, throw, telescope, tray, service station, bin, sign totem, sign plate, recessed downlight,
bar counter run, bar gantry, cabana, game table, lounger, pyeongsang, tea table with cushions, kiosk, lobby bench,
console with jar, framed hanji panel, vitrine, slat panelling run, ceiling raft.

Elements (Atomic, kind `Fitout`, one per stop and zone, so a change rebuilds one zone):
- SkyFloor: `forecourt-a-north` and `forecourt-b-north` (the moon-viewing courts), `forecourt-a-south` (the baduk
  court), `forecourt-b-south` (the tea court), `forecourt-floor` (joints, borders, the leg doors' totems, planters,
  seokdeung, downlights and bins), `deck` (loungers, umbrellas, side tables, seokdeung, bins), `core-lobby`;
- LegPark1, LegPark2: `lobby` (dressing, bench, the two door planters);
- each LegTerrace: `lobby`; `doorway` (bamboo planters, totems, canopy downlights); `face` (troughs, the face zone's
  high-tops or pyeongsang, the doorway seokdeung, bins); `lounge-a` and `lounge-b` (each side's lounge groups or
  loungers, screens, planter, service station); `corner` (the bar or cabanas); `centre` (the fire court, game tables
  or loungers; the telescopes on terraces 5 and 6); `front` (lean rails and stools); `lights` (seokdeung, bollards, heaters, table settings, and the
  overhead strings, lanterns and posts).

Construction architecture (`docs/ops/rules.md`): the package first reserves its keep-outs from the study's and b7's
own sources (section 4's list), then places from the tables; a clash is an assertion in the test, never a search.
Tests: no piece's footprint enters a route, a mouth, a reach, a tree's crown or the lift wall's keep-out; every Seat of mine has a clear side; no part crosses a guard or leaves its deck;
`towers.coplanar` stays clean; the other elements' output hashes are unchanged (the expected diff is the new `Fitout`
elements only). No Play is needed for the plan; the build's one Play (seats sit, lobbies walk) is the director's to
release.

## 8. Open items for the director

1. **Signs** (b6: rows cannot carry text today). Proposed: b6 adds a sign field to `GameOut` and the page with the
   skeleton; the totems and the plate are built with their text or wait for it, never as blank plates. The texts are
   the names Kit already holds (`Kit.Lifts.TowerFloors`, `Kit.Lifts.TowerBanks`), one Hangul line over one English
   line, house sign plate sizes (`Kit.Display`), no middle dot:
   - each terrace doorway, two totems: the floor's own name ("테라스 1 TERRACE 1" to "테라스 6 TERRACE 6") and its
     leg's bank ("1번 기둥 승강기 PILLAR 1 LIFTS" or "2번 기둥 승강기 PILLAR 2 LIFTS");
   - each park leg door, one totem: its bank's name;
   - the core shell's doorway, one wall plate: "중앙 승강기 CENTRAL LIFTS".
   No sign repeats the runtime directory inside a lobby, and the programme names in section 3 are not shown.
2. **Lobby interiors** wait on b6's item 30.3 frames; the counts hold, the positions are set then. The shell space
   beside each leg hall is to be confirmed and is not counted.
3. **Runtime** is out of scope here and is a later brief: the bar, kiosk and game tables are furniture with Seats, with
   no service, ordering or game.

## 9. Departures from the accepted study

None. No study piece moves, changes size or is removed, and none is blocked: every route above passes round the
study's pieces as drawn. Everything in section 5 is an addition (rules.md "Building in the place": the study is the
floor).

One condition of the study itself is recorded, since it meets README section 4: on the terraces the middle bench
stands 7 before the lift doorway, leaving 4 each side at the 26-wide mouth where a primary route asks 12. The user
has answered it (item 31.3.5, "Keep as drawn"). Proposed: nothing changes; this plan adds no piece there.

Three choices are the builder's and are listed for the user's word, with one proposed answer each:
1. **The six terraces differ in programme** (three pairs) where the study gives all six one furniture set. Proposed:
   accept the three pairs; the study's own pieces are identical on all six as drawn.
2. **Pieces hang from the study's pergola** (string lights and lanterns) and under its umbrellas (a lantern each).
   Proposed: accept; the pergola and umbrellas are unchanged.
3. **House upholstery in a tower** (`P:OatmealLinen`, `P:CharcoalWool` on loose seating). Proposed: accept, as the
   lobbies already use house finishes.

## 10. Judge loop record

Round 1 (1 blocker, 8 visible, 8 minor): all fixed, except:
- M7 (b7's seating wall and tower plates have no coordinates in either plan): not applicable to this plan. b7 places
  the plates beside the telescopes at the guard and the wall along the garden walk. None of my pieces is on a bed, a
  garden path, the pool or the stone terraces; my deck pieces are 13.6 or more from a telescope; and the build's
  keep-out test reads b7's landed positions.

Round 2 (0 blockers, 4 visible, 9 minor): all fixed, except:
- Minor 1 (one render per floor): not applicable. The two terraces of a pair have one layout in `s`, `d` and each
  sheet is labelled with both floors; LegPark1 and 2 are on the park sheet and all eight leg halls are one drawing on
  `lobbies.svg`, now to scale.
- Minor 4 (high-tops 2.1 from the pergola's posts): not applicable, as section 4 records: the posts are furniture.

Round 3 (0 blockers, 2 visible, 3 minor): all fixed.

Round 4 (0 blockers, 2 visible, 5 minor): all fixed.

Round 5, the last (0 blockers, 1 visible, 5 minor): all fixed in this version, which no judge has read: b6's
`LiftHallPanel` is named as the flat walnut panelling it is and the core lobby gains the framed hanji panel; the
lobby benches are recorded as wall benches; the cladding stands on b6's panelling; the centre loungers moved under
their umbrella; the service station moved 6.4 from the corner group; the leg halls' console went, so the staff
landing and the directory bay stay clear.
