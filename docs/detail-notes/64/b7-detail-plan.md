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
  (`Kit.SeoulTowers.TowerJoint`, `TowerCanopy`, `TowerSteel`, `TowerLine`, the backing's `P:Hood`, the tower finishes, and the light kinds `GardenStep` and
  `GardenLantern`). No palette or Lighting change.
- **Today** (measured in MOONLIGHT, 2026-11-12): Towers 73,214 parts (GUST 32,499, NEEDLE 18,941, SKY GATE 21,774);
  the place 397,491 of the 750,000 cap (item 33).

## 1. How it is built

- **Three additive packages** in `tools/rs/seoul-facades/src/game/`: `glazing` (windows), `garden_fit` (gardens),
  `trim` (physical trims), each emitting its own elements of a new kind (`Glazing`, `GardenFit`, `Trim`), Atomic and
  decor (no collision), except Seats and the pieces a player stands on or against (the seating wall, kerbs, nosings),
  which collide.
- **Registration edits** (b6 agreed): `src/names/element.rs`, `src/game/elements/kind.rs`, `src/game/mod.rs`, the merge
  lines of `src/run/tower.rs`, the kind lists in `tests/game_elements*.rs`. The skeleton is on branch `b7-64-detail` at f1ceec676: `DetailInputs`, `DetailPart` and
  `detail_rows` in `src/game/mod.rs` are the one way a package's parts become rows, each in its own kind's elements,
  set back against every earlier row.
- **One owner for joint strips:** `src/game/strips.rs` lays thin surface strips of `TowerJoint` on a host face, standing proud by the crate's
  coplanar offset (`COPLANAR_SET`, read from its constant). Stone coursing, paving and deck joints, pier joints and
  mass bands all use it. No strip shares a face plane with a different finish (item 28).
- **Substituting a study piece** (only the ones in section 5) uses the crate's own mechanism (b6, 2026-11-12): the
  lowering reports a replaced piece as `MapOutcome::Replaced(GameObject::<what>)` with no rows (`src/lower/mod.rs`),
  and the replacing module writes its rows into the element `element_of(&PieceTag)` gives for that piece, as
  `game::planting::planting` does for the blobs. b7 adds a `GameObject` variant per class (pine trunk, culm, stepping
  stone, jeongja; later collar pier), passes the replaced tags the way `ParkOut::replaced` does
  (`src/game/park.rs`), and makes the rows in `game/park` and `game/planting`. The element keeps its id, kind,
  streaming mode and collision, and the study-map check sees "replaced".
  The skeleton's package headers ("never collides, never replaces") are updated when these land.
- **b6's agreement** (its messages to b7, 2026-11-12): the registration files, the substitution's lines in
  `src/lower/mod.rs`, `src/lower/report.rs` and `src/names/checks.rs` (on `b7-64-garden` at 9ca2abe6c), one
  `FacadeError::Strip` arm in `src/error.rs` (aae460be0), `planting/shapes.rs`, `game/park/`
  except `park/lobby*`, `rooms.rs` (`ROOM_SET` is read nowhere else), and substitutions living in `game/`, never in
  `study/`. b7's skeleton lands first; b6's own `Fitout` kind rebases onto it (b6: whoever lands second rebases).
  b5's classifier needs no change: `seoul_core::peers::towers::tower_tag` classifies by source role and component,
  not by element kind (read by the skeleton's implementer).
- **Existing files changed:** `src/game/planting/shapes.rs` and `src/game/park/` (not `park/lobby*`) for the plants,
  stones and jeongja; `src/game/rooms.rs` for the room depth (the constant `ROOM_SET`).
- **Construction architecture** (`docs/ops/rules.md`): each package reads the keep-outs first (lift doorways and stop
  volumes, walk lanes, the show elements' bounds), builds per element with the cache, and is checked locally (coplanar,
  the park walk tests, the planting margin test). Only visible FAILs block. No fix-up loops.
- **The expected diff** compares each element's output hash (b6). It will hold: the new elements; every `rooms`
  element (the depth move); the park, terrace and tier elements whose plants, stones or jeongja change; the collar
  elements holding the 82 piers and the plinth's element (T5). Every other
  element keeps its hash, and a test asserts it.
- **Element size:** a `Glazing` element is keyed like the `rooms` element it sits with (block, face, tier); a
  `GardenFit` element is one park zone, one terrace or one planted step; a `Trim` element is one band, face or
  terrace. None spans a tower.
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
| W1 | Deeper rooms: `ROOM_SET` goes from 1.0 to 3.0, so the 0.5-deep lit panel sits 3.0 to 3.5 behind the glass, clear of the backing at 4.65, which stays | 0 | 0 | 0 |
| W2 | A real blind (`TowerCanopy`, 0.3 thick) filling each blind's unlit strip at the top of its cell, its front at the lit panel's front plane (35% of each tower's about 2,960, 3,290 and 2,843 rooms: `rust-facades.md` section 11's rooms and backings less one backing per glass face) | 1,040 | 1,150 | 1,000 |
| W3 | A partition or furniture silhouette (dark, opaque) in about a third of rooms, standing in the free depth between the glass and the lit panel. Measured from the glass plane (the study face): the glass is 0.5 thick, so its back face is at 0.5, and the lit panel's front is at `ROOM_SET` (3.0). The piece's front is at 0.75 or deeper and its rear stops `COPLANAR_SET` short of the panel's front. It sits under the same set-back and stop-volume keep-outs as the rooms, varied per room by the tower's seeded draws taken after the study's sequence ends | 1,000 | 1,100 | 950 |
| W4 | Loggias: opaque balustrade infill under the drawn rail, a door frame at the back where there is no hanji, a slab-edge fascia (about 6 per balcony; about 230, 170 and 120 balconies) | 1,380 | 1,020 | 720 |
| W5 | Louvre stiles, 5 per louvre face (40, 64 and 48 faces) | 200 | 320 | 240 |
| W6 | GUST: a sill at each tier's foot in each blade range, in the recess (2 x 76) | 152 | | |
| W7 | NEEDLE: a closer over the 3-stud step at each course joint where the glass ring is uncapped. 152 is the most (8 faces x 19 joints; the review's sample saw the 16 of the east face's 19 where the glass steps); the package computes, per joint and face, whether the lowered rows leave the step uncovered, and builds a closer only there (the review's sample of the east face in the committed pages found 8 of 16 joints open). 152 is an upper bound in the sums; the generator's count replaces it | | 152 | |
| W8 | SKY GATE: transoms in its own open frames, on the tteulsal module (about 55 open frames, 2 to 3 each). None on the opening's inner faces, which are glass and verticals, not frames | | | 150 |
| | **Sum (estimates)** | **3,772** | **3,742** | **3,060** |

- **Sources of the counts:** W6's 152 is GUST's 19 tiers times 4 main faces (76), with two blade ranges on each
  (`src/study/gust/tier.rs`); the loggia and louvre counts are derived from `src/study/pieces/recess.rs` and the
  towers' draws; rooms per tower from `docs/detail-notes/64/rust-facades.md` section 11. Section 4's 82 piers (27, 28
  and 27) were counted in the committed pages `studio/context/SeoulPlanTowers*.luau`.
- **Finishes:** W3 the backing's `P:Hood`; W4, W5, W7 and W8 `TowerSteel`; W6 the oak of the tier's own eave.
- **Not built** (items 4, 6, 15 and 31.3.3): per-floor slab lines or transoms, room-spacing mullions, any added grid
  on GUST or NEEDLE, more fine verticals on NEEDLE, split or thicker glass.
- **Unchanged:** every pane, pier, blade, frame, screen, hanji panel, loggia slab, rail and louvre slat; the study's
  random sequence (W3 draws only after it ends, so no study draw shifts).
- **No rooms where there are none today:** collar glass, NEEDLE's fin glass and first crown tier, the lintel glass.

## 3. Sky garden detail

What exists: SKY GATE's park has floor 181's layout but not its construction: 48 plain stone boxes (floor 181 has 729
coursed blocks), 18 paving slabs (about 815 tiles), a 13-piece jeongja, 2-box telescopes, no tower plates, no moss, no
step lights. The six terraces have furniture, but each bench is one oak board floating above the deck (0.9 clear, from the study's deck top and board base), the planters are bare and nothing carries a Seat. GUST's and NEEDLE's
planted steps are 8-part trees, seen from afar only.

**SKY GATE park (2,815 parts, estimate):**

| Item | What | Parts |
|---|---|---|
| G1 | Stone coursing on the 48 terrace bodies: one joint strip per course line per exposed face. 729 is a placeholder (floor 181's block count for the same bodies, not a strip count); the generator's count replaces it and goes to the director first if it passes 1,500 | 729 |
| G2 | Bamboo: the 414 culms lean (still one part each, net 0) and gain node rings, one per 10 studs of culm; each crown follows its culm's lean at the same size, where floor 181 has 2,232 at a finer pitch | 1,100 |
| G3 | Paving joints, deck board joints, bed kerbs | 440 |
| G4 | The jeongja with round posts and a tiled roof at the study's footprint and height (item 31.3.1), with the study's centre block kept as drawn as the tea table (a tea set of 2 or 3 parts on it), plus railing, 4 lanterns (`GardenLantern` Lights), 4 cushion Seats round it, brackets | 200 |
| G5 | Rocks from 2 pieces to 4 each (64 rocks, 128 more); about 80 moss pads, one at each rock that stands in a bed and at each pine's foot | 208 |
| G6 | Posts on the two glass guards (about 26), pool coping, and one free-standing low seating wall with Seats on the bed side of the garden walk, at least 6 from the legs' faces, the core, the guards and every other wall, leaving the walk its full width. It is at most 40 long and at the benches' seat height; the implementer fixes its place on one lawn bed's edge from `data/park.json` and reports the coordinates. The jeongja's railing leaves its entry open at the width floor 181's has (README section 24) | 60 |
| G7 | 6 tower plates beside the telescopes; telescope detail | 36 |
| G8 | Stair nosings and 6 step lights (`GardenStep` Lights) | 24 |
| G9 | Pines with leaning trunks in 3 segments (9 pines, 18 more); shaped stepping stones in the study's finish (11, net 0) (item 31.3.1) | 18 |

**The six terraces (768 parts: 128 each) and their 24 trees (4 more parts each, 96):** the 18 benches at the
study's places ("Keep as drawn", item 31.3.5), each keeping its drawn board and gaining two legs filling the gap under it, a back rest along its leg-face edge within the board's own footprint (so each doorway lane is as the study leaves it) and Seats; Seats and detail on each terrace's 20 stools (5 tables of 4); soil, kerb
and shrubs in each planter; deck joints and a border band; balustrade posts. Per terrace: benches 18 (3 x two legs, a back, 3 Seats); stools
and tables 30 (20 Seats, a pedestal and edge band per table); planters 28; deck 40; posts 12.

**GUST (about 1,090) and NEEDLE (about 240):** four more limbs and lobes per tree inside the study's blob, a soil
ring per tree, understorey shrubs on GUST's three planted steps (138 trees x 5 = 690, plus about 400 for 133 shrubs of 3; NEEDLE 48 x 5).

- **Sources of the counts:** floor 181's 729 course blocks, about 815 tiles and 2,232 bamboo node rings were counted
  from `studio/context/SkyGardenPlan.luau` (built by `studio/context/SkyGarden.luau`) by b7's survey helper; the 414
  culms, 48 bodies and 18 benches are in `tools/rs/seoul-facades/data/park.json` and `src/study/gate/`.
- **The terrace items beyond the benches** (stools' Seats, planter soil and shrubs, deck joints, balustrade posts),
  G6's seating wall and G7 are b7's by the director's record in `fitout-brief.md` (main a58783849).
- **Finishes:** each piece takes the finish of the study piece it details or replaces (stone on stone, oak on oak,
  giwa on the jeongja's roof, the lawn's finish for moss pads and shrubs' own for shrubs); joints are `TowerJoint`. No
  new Kit entry and no colour change (item 19).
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
| T1 | Entrance portal frame, threshold and a head with a `TowerLine` strip (8 per entrance, 24 in all), as `trim` rows round the cut that `src/game/ground/band.rs` makes (b6's file, read only; b6 owns the cut). Built only once b6 and the tower's lobby builder agree the seam in writing | each street entrance | 24 |
| T2 | Per pier, 6 parts: a base course of 3 blocks on the plinth's top (front and two sides of the pier, the chamfered corners left open), an impost and 2 face joints on the front box | the 82 collar piers | 492 |
| T3 | Vertical joints on the plinth's face at a 25 pitch, between the pier feet (4,313 studs of plinth), on the plinth segments' lower boxes. No coping: T5's chamfer is the plinth's top edge | the plinth band, 0 to 12 | 173 |
| T4 | Rafter ends under each collar eave, one per 6 studs of the eave's flat runs (about 1,440 studs of flat run per tower, so 240 each: one placeholder figure for all three until the generator counts them) | all three collars | 720 |
| T5 | Chamfered edges on the collar's 82 piers and the plinth (item 31.3.2, "Chamfer them"), as a game substitution in `trim`: each pier's box becomes a back box, a narrower front box and two wedges on its two outer vertical edges (4 parts, 3 more than today); the plinth's strips and corner kites, which `src/game/ground/band.rs` builds in the plinth's own element, each become a lower piece and a wedge run along the top outer edge (about 2 more per piece, about 30 pieces per tower; the count and who changes those rows are settled with b6 after item 30). The plinth's chamfer runs only between pier feet and stops square at each pier, whose own chamfer and T2 base course start on the plinth's top. The piers' replacement rows go into the piers' own collar elements and the plinth's into the plinth's element, Persistent and colliding as today, not into a `trim` element. The chamfer is 2 studs, b7's value | collar | 426 |
| T6 | Rafter ends under GUST's junction roof eave | GUST 2,092 | 190 |
| T7 | Tile ridge rolls on the giwa top of the band nearest a reachable floor on GUST and SKY GATE (none on NEEDLE, item 15), one per 8 studs of its outline (about 1,600 studs round each, a placeholder: 200 each). The other bands are beyond the streaming radius of every reachable place | GUST's band at 1,970, under MOONLIGHT's junction; SKY GATE's band under the park (its segment 1 band, 30 below 1,700) | 400 |
| T8 | Joint bands on the corner masses and leg ends facing the park and terraces, 1,690 to 2,400 | SKY GATE | 100 |
| T9 | Five new cross ribs under each terrace soffit, running along the terrace's length between the four brackets the study draws | SKY GATE's six terraces | 30 |
| T10 | Lintel underside edge trim | SKY GATE 2,560 | 16 |
| | **Sum (estimates)** | | **2,571** |

- Per tower: the collar items T1 to T5 come to 606, 625 and 604 (T1 8 each; T2 162, 168, 162; T3 55, 65, 53; T4 240
  each; T5 141, 144, 141). With T6 to T10: GUST 996, NEEDLE 625, SKY GATE 950.
- **Finishes:** joints are `TowerJoint`; every other trim piece takes the finish of the piece it sits on (oak
  rafter ends under oak eaves, giwa rolls on giwa, concrete on concrete).
- **The plinth is b6's code:** `src/game/ground/band.rs` builds it as strips and corner kites, not as lowered study
  pieces, so T3 and the plinth half of T5 need b6's agreement on who changes those rows and how, after item 30. The
  piers are study pieces (`src/study/pieces/collar.rs`) and use section 1's substitution route.
- **Sequencing:** T1 to T5 touch the collar and the ground band, which b6's item 30 may change; they start after b6
  sends its item 30 file list. T6 to T10 start now.
- **Not built:** hall glass mullions (a grid, item 31.3.3); hall ceiling beams and all hall interiors (item 32);
  any trim on NEEDLE above its collar (item 15 keeps NEEDLE
  calm, with fewer elements, so its fins, pagoda bands and crown stay as drawn); split boxes,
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
- **skygate-sky** (item 32): `fitout-brief.md` records the split. skygate-sky's: terrace lighting, bar and lounge furniture, signage, bins, drink ledges, lift lobby
  furnishing, observation-deck fittings other than the plates and telescopes.
- **The lobby and sky builders** (item 32): everything inside the halls and sky floors. b7 keeps the envelope:
  windows, rooms, trim, the pier chamfers.

## 7. Part estimate

| | GUST | NEEDLE | SKY GATE | Sum |
|---|---|---|---|---|
| Windows | 3,772 | 3,742 | 3,060 | 10,574 |
| Gardens | 1,090 | 240 | 3,679 | 5,009 |
| Trim | 996 | 625 | 950 | 2,571 |
| **Sum** | **5,858** | **4,607** | **7,689** | **18,154** |

All rows are estimates (a unit cost times a count read from the crate, the committed pages or the place). The
generator's measured counts replace them before the MOONLIGHT turn; a measured total more than a tenth over the user's
about 17,900 goes to the director first. The place goes to about 415,600 of 750,000.

## 8. Order and checks

1. The skeleton (kinds, empty packages, `strips.rs`), with existing output unchanged.
2. In parallel: `glazing` (W1 to W8), `garden_fit` (G1 to G9, the terraces, the trees), `trim` T6 to T10.
3. After b6's item 30 list: `trim` T1 to T5.
4. Per package: the crate's tests; `towers --check` equal to the committed pages for every element not listed in
   section 1's expected diff; coplanar, park walk and planting margin tests; measured part counts.
5. One look in a test place when the director has one free (the director's brief to b7; item 26's "no look" was
   for b6's delivery), then one MOONLIGHT turn by a
   moonlight-writer after b6's item 30 turn, with `Workspace.README` sections 33 and 33.4 rewritten to the towers as
   built.

Handoff workflow: not offered here; the builder's area file `docs/builders/b7-tower-detail.md` carries the state.

## 9. The judge loop (item 33)

Five rounds, each a new Sonnet judge reading the plan, the brief, the study and the sources: round 1 found 4 visible
and 6 minor issues; round 2, 3 and 5; round 3, 4 and 10; round 4, 4 and 9; round 5, 3 and 5. No round found a
blocker. Every issue was fixed in this file. Round 5 was the last allowed, so its fixes were not judged again.
