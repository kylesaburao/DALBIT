# b7: the towers' detail pass, the plan (brief 64 items 31.2, 31.3 and 33)

The user: "detail improvement pass of the 3 new towers {facade window detail improvement, skygarden detail
improvement, physical detail resolution improvement}". This file is the plan the judges read (item 33). The user's
answers in brief 64 item 31.3 are settled and bind it.

## 0. Authority and scope

- **The spec:** `docs/detail-notes/64/facade-3d.html` is the floor (brief 64 items 18, 20, 23; `docs/ops/rules.md`
  "Building in the place"). Every study piece keeps its place and size. The pass adds game detail beside it. The only
  reshaped study pieces are the ones the user named in item 31.3 (section 5 below).
- **Owner of the code:** b6 owns `tools/rs/seoul-facades`. b6 agreed the files in section 1 (2026-11-12).
- **Out of scope:** brief 64 item 30 (the stadium joint, the ground gaps, the lift lobbies' rotation: b6); the lift
  floors' fit-out (item 32: six builders; the seam is section 6); floor 181's garden and runtime; the Hanmadang show
  fixtures (the lip rings of every band, the collar and GUST's junction roof, and the chamfer lines, in
  `towers.<Tower>.show.*` elements): nothing joins those elements, covers a lit lip or changes ring sampling.
- **Materials:** Parts, wedges, balls and cylinders; built-in materials; existing Kit entries only
  (`Kit.SeoulTowers.TowerJoint`, `TowerCanopy`, `TowerSteel`, the tower finishes, and the light kinds `GardenStep` and
  `GardenLantern`). No palette or Lighting change.
- **Today** (measured in MOONLIGHT, 2026-11-12): Towers 73,214 parts (GUST 32,499, NEEDLE 18,941, SKY GATE 21,774);
  the place 397,491 of the 750,000 cap (item 33).

## 1. How it is built

- **Three additive packages** in `tools/rs/seoul-facades/src/game/`: `glazing` (windows), `garden_fit` (gardens),
  `trim` (physical trims), each emitting its own elements of a new kind (`Glazing`, `GardenFit`, `Trim`), Atomic and
  decor (no collision), except Seats and the pieces a player stands on or against (the seating wall, kerbs, nosings),
  which collide.
- **Registration edits** (b6 agreed): `src/names/element.rs`, `src/game/elements/kind.rs`, `src/game/mod.rs`, the merge
  lines of `src/run/tower.rs`, the kind lists in `tests/game_elements*.rs`. b5's Towers component classifier learns
  the three kind names (b5's file; asked of b5).
- **One owner for inset strips:** `src/game/strips.rs` lays joint strips on a host face, standing proud by the crate's
  coplanar offset (`COPLANAR_SET`, read from its constant). Stone coursing, paving and deck joints, pier joints and
  mass bands all use it. No strip shares a face plane with a different finish (item 28).
- **Existing files changed:** `src/game/planting/shapes.rs` and `src/game/park/` (not `park/lobby*`) for the plants,
  stones and jeongja; `src/game/rooms.rs` for the room depth (the constant `ROOM_SET`).
- **Construction architecture** (`docs/ops/rules.md`): each package reads the keep-outs first (lift doorways and stop
  volumes, walk lanes, the show elements' bounds), builds per element with the cache, and is checked locally (coplanar,
  the park walk tests, the planting margin test). Only visible FAILs block. No fix-up loops.
- **The expected diff** compares each element's output hash (b6). It will hold: the new elements; every `rooms`
  element (the depth move); the park, terrace and tier elements whose plants, stones or jeongja change. Every other
  element keeps its hash, and a test asserts it.
- **Streaming:** the towers stand about 850 to 900 studs apart and the streaming radii are Roblox defaults
  (`docs/ops/release-check.md` "Settings"). All additions are Atomic, like the `detail` and `rooms` elements they sit
  with, so they load where a player is near and cost only the part cap elsewhere. `Model.LevelOfDetail` stays unused
  (b6's decision on record).

## 2. Facade window detail ("Depth, not a grid", item 31.3.3; every face, item 31.3.4)

What exists: one glass pane 0.5 thick per face per slice (`TowerGlass`, Transparency 0.75); a lit room is one flat
Neon panel 1.0 behind the glass; a dark backing at 4.65; a blind is an unlit strip with no part; a loggia floor is a
slab, one rail bar and two posts; louvres are slats with no stiles. Roblox does not draw a transparent part behind
Glass, so every added piece behind or in front of tower glass is opaque.

| Item | What | GUST | NEEDLE | SKY GATE |
|---|---|---|---|---|
| W1 | Deeper rooms: the lit panel moves from 1.0 to about 3.0 behind the glass (`ROOM_SET`); the backing stays | 0 | 0 | 0 |
| W2 | A real blind (`TowerCanopy`) in each blind strip, in front of the room plane (35% of rooms) | 1,040 | 1,150 | 1,000 |
| W3 | A partition or furniture silhouette (dark, opaque) between glass and panel in about a third of rooms, varied per room by the tower's seeded draws taken after the study's sequence ends | 1,000 | 1,100 | 950 |
| W4 | Loggias: opaque balustrade infill under the drawn rail, a door frame at the back where there is no hanji, a slab-edge fascia (about 6 per balcony; about 230, 170 and 120 balconies) | 1,380 | 1,020 | 720 |
| W5 | Louvre stiles, 5 per louvre face (40, 64 and 48 faces) | 200 | 320 | 240 |
| W6 | GUST: a sill at each tier's foot in each blade range, in the recess (2 x 76) | 152 | | |
| W7 | NEEDLE: a closer over the 3-stud step at each course joint where the glass ring is uncapped (8 faces x 19 joints at most; only where no concrete covers it) | | 152 | |
| W8 | SKY GATE: transoms in its open frames on the tteulsal module and at the 7 slice joints of the opening's inner faces | | | 164 |
| | **Sum (estimates)** | **3,772** | **3,742** | **3,074** |

- **Not built** (items 4, 6, 15 and 31.3.3): per-floor slab lines or transoms, room-spacing mullions, any added grid
  on GUST or NEEDLE, more fine verticals on NEEDLE, split or thicker glass.
- **Unchanged:** every pane, pier, blade, frame, screen, hanji panel, loggia slab, rail and louvre slat; the study's
  random sequence (W3 draws only after it ends, so no study draw shifts).
- **No rooms where there are none today:** collar glass, NEEDLE's fin glass and first crown tier, the lintel glass.

## 3. Sky garden detail

What exists: SKY GATE's park has floor 181's layout but not its construction: 48 plain stone boxes (floor 181 has 729
coursed blocks), 18 paving slabs (about 815 tiles), a 13-piece jeongja, 2-box telescopes, no tower plates, no moss, no
step lights. The six terraces have furniture but legless benches, bare planters and no Seats. GUST's and NEEDLE's
planted steps are 8-part trees, seen from afar only.

**SKY GATE park (about 2,770 parts, estimate):**

| Item | What | Parts |
|---|---|---|
| G1 | Stone coursing on the 48 terrace bodies (strips, as floor 181's 729 courses) | 729 |
| G2 | Bamboo: leaning culms with node rings (item 31.3.1) | 1,100 |
| G3 | Paving joints, deck board joints, bed kerbs | 440 |
| G4 | The jeongja with round posts and a tiled roof at the study's footprint and height (item 31.3.1), plus railing, 4 lanterns (`GardenLantern` Lights), tea table, 4 cushion Seats, brackets | 200 |
| G5 | Rocks to 4 pieces each; moss pads at rocks and pine feet | 208 |
| G6 | Posts on the two glass guards, pool coping, one seating wall with Seats along the garden walk, standing clear of the walls | 60 |
| G7 | 6 tower plates beside the telescopes; telescope detail | 36 |
| G8 | Stair nosings and 6 step lights (`GardenStep` Lights) | 24 |
| G9 | Pines with leaning, segmented trunks; shaped, toned stepping stones (item 31.3.1) | about 0 net |

**The six terraces (about 760 parts) and their 24 trees (96):** legs, backs and Seats on the 18 benches at the
study's places ("Keep as drawn", item 31.3.5); Seats and detail on each terrace's 20 stools (5 tables of 4); soil, kerb
and shrubs in each planter; deck joints and a border band; balustrade posts.

**GUST (about 1,090) and NEEDLE (about 240):** four more limbs and lobes per tree inside the study's blob, a soil
ring per tree, understorey shrubs on GUST's three planted steps.

- **Lights added:** about 10 (6 step, 4 jeongja lanterns). Terrace lighting is skygate-sky's (section 6).
- **Unchanged:** every bed, path slab, pool, deck, table, stool, pergola, umbrella, planter, hedge, balustrade pane,
  bollard and uplight; moss is added as pads, joints are overlaid.
- **Walks:** additions keep the binding clearances (README section 4: 12 on primary routes, 6 elsewhere), the
  jeongja's entry, the stepping-stone route and each Seat's reach; nothing stands in a lift doorway's lane beyond what
  the study draws there.

## 4. Physical detail resolution (trim)

What exists: no joint line, coping, rafter end or tile row anywhere; `TowerJoint` defined and unused; faces are single
boxes up to 870 long; the street entrance is an unframed 14 x 12 cut.

| Item | What | Where | Parts |
|---|---|---|---|
| T1 | Entrance portal frame, threshold and lit head | each street entrance | 24 |
| T2 | Pier base course, impost and 2 face joints | the 82 collar piers | 328 |
| T3 | Plinth coping and joints at a 25 pitch | the plinth band, 0 to 12 | 230 |
| T4 | Rafter ends under each collar eave | all three collars | 720 |
| T5 | Chamfered edges on the collar's 82 piers and the plinth (item 31.3.2, "Chamfer them") | collar | 330 |
| T6 | Rafter ends under GUST's junction roof eave | GUST 2,092 | 190 |
| T7 | Tile ridge rolls on the band's giwa top | GUST 1,970; SKY GATE 1,700 | 400 |
| T8 | Joint bands on the corner masses and leg ends facing the park and terraces, 1,690 to 2,400 | SKY GATE | 100 |
| T9 | Terrace soffit ribs | SKY GATE's six terraces | 30 |
| T10 | Lintel underside edge trim | SKY GATE 2,560 | 16 |
| | **Sum (estimates)** | | **2,368** |

- Per tower: GUST about 1,010, NEEDLE about 420, SKY GATE about 940.
- **Sequencing:** T1 to T5 touch the collar and the ground band, which b6's item 30 may change; they start after b6
  sends its item 30 file list. T6 to T10 start now.
- **Not built:** hall glass mullions (a grid, item 31.3.3); hall ceiling beams and all hall interiors (item 32);
  NEEDLE fin and crown trim (beyond the streaming radius of every reachable place but its own sky floor); split boxes,
  finer eave upturns, a changed finial.
- T4, T6 and T7 sit under or on the eaves beside lit lips: they stay out of the show elements and leave each lip's
  lit faces uncovered.

## 5. Differences from the study (each with the user's word)

1. The park's pines, bamboo, stepping stones and jeongja are built properly at the study's positions and sizes
   (item 31.3.1: "Build them properly").
2. The collar's 82 piers and plinth get chamfered edges (item 31.3.2: "Chamfer them"), after item 30.
3. The lit rooms sit deeper behind the glass (item 31.3.3: "deeper lit rooms").

Nothing else is moved, resized, reshaped or removed. Every addition is listed in `docs/detail-notes/64/rust-facades.md`
section 6 at delivery.

## 6. Seams with other builders

- **b6:** item 30 and everything in `src/ground/`, `src/keep/`, `src/lower/opening.rs`, `src/run/band.rs`,
  `src/run/lifts.rs`, `src/game/ground*`, `src/game/park/lobby*`, `data/interface_rows.json`, `studio/lifts`.
- **skygate-sky** (item 32): terrace lighting, bar and lounge furniture, signage, bins, drink ledges, lift lobby
  furnishing, observation-deck fittings other than the plates and telescopes.
- **The lobby and sky builders** (item 32): everything inside the halls and sky floors. b7 keeps the envelope:
  windows, rooms, trim, the pier chamfers.

## 7. Part estimate

| | GUST | NEEDLE | SKY GATE | Sum |
|---|---|---|---|---|
| Windows | 3,772 | 3,742 | 3,074 | 10,588 |
| Gardens | 1,090 | 240 | 3,626 | 4,956 |
| Trim | 1,010 | 420 | 940 | 2,370 |
| **Sum** | **5,872** | **4,402** | **7,640** | **17,914** |

All rows are estimates (a unit cost times a count read from the crate, the committed pages or the place). The
generator's measured counts replace them before the MOONLIGHT turn; a measured total more than a tenth over 17,900
goes to the director first. The place goes to about 415,400 of 750,000.

## 8. Order and checks

1. The skeleton (kinds, empty packages, `strips.rs`), with existing output unchanged.
2. In parallel: `glazing` (W1 to W8), `garden_fit` (G1 to G9, the terraces, the trees), `trim` T6 to T10.
3. After b6's item 30 list: `trim` T1 to T5.
4. Per package: the crate's tests; `towers --check` equal to the committed pages for every element not listed in
   section 1's expected diff; coplanar, park walk and planting margin tests; measured part counts.
5. One look in a test place (NEEDLE's course joints are confirmed there before W7 ships), then one MOONLIGHT turn by a
   moonlight-writer after b6's item 30 turn, with `Workspace.README` sections 33 and 33.4 rewritten to the towers as
   built.

Handoff workflow: not offered here; the builder's area file `docs/builders/b7-tower-detail.md` carries the state.
