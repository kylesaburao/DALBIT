# gust-hall: GUST's junction storey J, the interior hall and park (brief 66 answer 21)

Started 2026-11-13 by dir1 (a second director under the main director dir-1). Takes over b7's paused item (b7 is not
running; this area owns it outright). Taken over the same day by the replacement gust-hall (overlapped replacement).

## The area

- **Owns:** the design, then the build's spec, of J's interior: one tall interior hall (J's inner volume between
  MOONLIGHT's building and J's glass, 2,001 to the accepted ceiling) and the park on the court's slab at 2,001, with the
  portal stair (answer 6) and the four chamfer doorways (answer 7, already designed in `docs/detail-notes/66/facade-detail.md`
  section 9).
- **The user's words:** brief 66 (`docs/prompts/66-moonlight-move.md`) answers 20 ("it should be an integrated
  building"), 21 ("One tall interior hall, with a nice park in the remaining court area of the Gust sky floor") and 23
  (nothing opaque between MOONLIGHT and the outside on J's faces); 6 and 7.
- **The spec it meets:** the accepted J facade, `docs/detail-notes/66/facade-detail.md` and `.html` (on main, live since
  turn 3), including the court's ceiling (412 parts) and its 64 Soffit lights. No accepted piece moves or changes size
  without the user's word.
- **Also owns (brief 66 answers 21.1 to 21.3):** the bridges from the wind portal's two ends (plate y 0 and 240, x 144 to
  200, main floor 2,032) across the court, from the 2.0 gap outward, to small open-air balconies cut through J's glass;
  the two-stop glass park lift (151 to 2,001, a teleport ride) and the stair beside it at one corridor end. Open-to-sky
  areas go to sky-rain (answer 21.5's owner).
- **Does not own:** the portal ends and their balustrade openings (gust-room's, dir1's call), the portal's updraft
  edges' retirement and the Building on the move's frame (gust-sky's); MOONLIGHT's own outer walls (gust-room's, answer
  21.4);
  `tools/rs/seoul-facades` (b6's; any change to b6's files is agreed through the director first, b6 sits in dir-1's
  session); SKY GATE's park and the Sky Garden's move (brief 67, skygate-sky's).
- **The build** is the hall package in b6's crate, `tools/rs/seoul-facades/src/game/hall/` (the hall's own files are this
  area's; the crate's shared files stay b6's), behind its switch `game::hall::HALL`, now On.

## Worktrees and branches

Siblings of the main checkout:
- `k-bbq-roblox-gust-hall-cornerbed` on `gust-hall-cornerbed` (7f7a565c8, not pushed): the CORNER_BED item, parked (open
  item 1). 7f7a565c8 commits the page's HALL line with K's two new keys; the re-extracted `data/hall_pieces.json` lies
  uncommitted in its tree.
- `k-bbq-roblox-gust-hall-plants` on `gust-hall-plants-2` (e22c4db58, pushed): the hall's last source branch before the
  plant fix. Its tree holds b6's shared files and the drafted patches applied uncommitted, all landed since through
  `gust-hall-pass`; nothing there is to be committed. Removable after a look at its status.
- `k-bbq-roblox-gust-hall` on `gust-hall-66-design`: the design note and page.
- `k-bbq-roblox-gust-hall-docs` on `gust-hall-docs`: this file.
- The design generator is a scratch script in the session scratchpad, `gust-hall-design/gen.js` (writes `hall-data.json`,
  the page's embedded `HALL`) with `build.js`, `script.js`, `lib.js` and `facade-data.json`; the CORNER_BED copy is
  `gh2/design/`, whose gen.js also carries the page's accepted maple and bamboo `as` texts, so it reproduces the committed
  HALL. Lost with the session; a table change then regenerates it from the committed page. A table change replaces only
  the page's `var HALL = ...;` line, then `src/bin/hall_table.rs` re-cuts the data file at that commit.

## Contacts

- Director: dir1 (`main`). b6 (the crate's owner), places, Rojo and MOONLIGHT turns are dir-1's, reached through dir1.
- gust-sky owns the park lift's runtime and the updraft (F6e: no catch inside J, 21.37). sky-rain owns the rain map.
- sky-car's implementer owns the bays package (brief 68 items 9 and 77 to 80), switch `BAYS`: it removes the hall's
  south balcony (`hall.balcony.S`); its hall diff comes to this area for one read.

## Live state (2026-11-13, after the plant turn)

**Live in MOONLIGHT:**
- The hall and park (brief 66 21.39, "Release it"), grafted as label `hall_Towers` from main 50b9f54de: GUST 39,425 to
  44,465 parts, Towers 94,378.
- The plant fix (brief 66 21.40 "Patch now, cause later", 21.41 "Seat plants on the floor", released 21.44), on main as
  561aea3e7 (the declared joints, `place_joined`, and the hall's planting joints), 4d5b3f353 (b6's change:
  `LowerError::Joint` for a joint naming no other part; tests), 54dbfc471 (garden_fit's shrubs stand on their planted
  steps' tops as declared floors, `detail_rows_seated` and `garden_fit::seats`, read by `towers.coplanar`) and 0ce5505b0
  (the Towers pages). Grafted by dir-1's writer: 80 rows re-sized, 0 moved, part count unchanged, in 22 GUST elements
  (azalea 402's cap in `detail.16.4.0`, 79 shrub feet in 21 `garden_fit` elements); gates PASS. Its Play passed: azalea
  402's cap on its disc, row 19101's foot on the floor, 138 of 140 sampled stacks within 0.0006 (the 2 flagged are
  mid-stack discs on their own lower discs).
- Proofs on the branch before landing: towers --check HALL on, no file differs, 0 blocking; HALL off against 26811ad29's
  pages, only the 79 shrub rows differ.

**The spec:** the accepted page v3.2 (https://claude.ai/artifact/CANDUs7E5Z9PX8DyqSHAxo, on main); build fixes that match
it: the four drawn trees and the zelkova (97c4ad14f), the azalea lens on its foot (e22c4db58), the rock fit (d8f138aa9),
the park lift's names (`docs/detail-notes/66/hall-park-lift.md`). Azalea 402's middle disc stands 0.42 shorter and its cap
0.42 taller than the table until b6's cause fix (open item 2).

**Plays:** the hall's TestPlace and MOONLIGHT Plays and the plant turn's Play passed. Not yet walked: the pond lap and the
second column walk.

## Open items

1. **Next pass (not started; the user's rule "A patch stays a patch", DIRECTOR.md):**
   - CORNER_BED: gen.js K `CORNER_BED_T` 0.4 and `CORNER_BED_Y1` (`r4(COURSE_Y1 + CORNER_BED_T)`, 2,001.6); the cornerbed
     box and the 32 corner-bed plants read it; dir1's word. Parked on `gust-hall-cornerbed` (above). The re-extract also
     writes the 32 plants' y as 2001.6 for 2001.6000000000001 (a float-noise change, no position moves).
   - b6's two notes: seats merged per element in `run/checks.rs` (b6 wants no assert: GardenFit and Detail ids can't
     collide by construction); `hall::detail::FACADE` read from `HallInputs.switch`.
2. **b6's cause fix** (21.40): `place_ranked` reads round parts as boxes; b6's pass tests them as discs and balls and
   restores azalea 402's design heights. It edits `game/layers.rs`; whichever lands second rebases. b6's note on 21.41:
   the build declares floors for every garden_fit part, the checks only for the tree elements; 0 blocking says none
   differs today.
3. **BAYS** (sky-car's package): the hall rules this area gave it: acts only with HALL on; the 12 `hall.balcony.S` table
   rows and any hall detail hosted on them go, filtered after `place_joined`, keyed in code (the data file's counts are
   checked); bridge.S keeps its 2 guardposts; tests name the BAYS state they expect. Its diff comes here for one read.
4. `seoul_plan_diff.py` crashes on the new Models rows (17 numbers), a tooling item for its owner.
5. The pond lap and the second column walk were not run in a Play.
