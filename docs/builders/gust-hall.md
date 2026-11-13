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
- `k-bbq-roblox-gust-hall-plants` on `gust-hall-plants-2` (e22c4db58, pushed): the hall's last source branch. Its tree
  holds b6's shared files and the azalea follow-up applied uncommitted (below); nothing there is to be committed as is.
- `k-bbq-roblox-gust-hall-turn` on `gust-hall-turn` (e7c9e9a7b, pushed): the turn's branch, landed as 26811ad29 and
  14040f9a4. Removable.
- `k-bbq-roblox-gust-hall-test` on `gust-hall-TEST-not-for-landing` (bbc274f05, pushed): TestPlace only, never landed.
  Removable.
- `k-bbq-roblox-gust-hall` on `gust-hall-66-design`: the design note and page; the generator is a scratch script in the
  session scratchpad (`gust-hall-design/gen.js`, `build.js`, `script.js`), lost with the session; a table change
  regenerates it from the committed page.
- `k-bbq-roblox-gust-hall-build`, `-detail`: superseded, removable.
- `k-bbq-roblox-gust-hall-docs` on `gust-hall-docs`: this file.

## Contacts

- Director: dir1 (`main`). b6 (the crate's owner), places, Rojo and MOONLIGHT turns are dir-1's, reached through dir1.
- gust-sky owns the park lift's runtime and the updraft (F6e: no catch inside J, 21.37). sky-rain owns the rain map.

## Live state (2026-11-13, after the hall's turn)

**Live in MOONLIGHT** (the user's release, brief 66 21.39; the user's look at TestPlace, 21.38: "TestPlace is GOOD"):
main 50b9f54de, the Towers section grafted by a moonlight-writer (label `hall_Towers`, SwapStamp
0874aa42-a5fb-49e3-a8c0-5dd09798afe8): 32 units, all GUST detail (3 changed: 10.2.0, 10.6.0, 13.0.0, the balcony cuts
and the 3 Soffit lights out; 29 added: b 15 to 22, floor, park, columns, beams, bridge, balcony, tower, lights). GUST
39,425 to 44,465 parts, Towers 89,338 to 94,378 (all locked), 256 lights; place 405,792 parts. context.sums unchanged
(22,338 lines, 130148377). Not saved at the time of writing: dir-1 asks the user.

**On main:** 26811ad29 (b6's shared.patch, splits 1 to 10 OK'd by b6, with the hall, HALL off; its HALL-off proof:
towers --check 0 of 16 differ, 0 blocking) and 14040f9a4 (HALL on and the Towers pages). check.sh with HALL on PASS.

**The spec:** the accepted page v3.2 (https://claude.ai/artifact/CANDUs7E5Z9PX8DyqSHAxo, on main); build fixes that match
it: the four drawn trees and the zelkova ported from the page's drawing (97c4ad14f), the azalea lens on its foot and the
guard test `every_body_of_a_placement_stands_on_its_foot` (e22c4db58), the rock fit (d8f138aa9), the park lift's names
(gust-sky's flat names and five markers, `docs/detail-notes/66/hall-park-lift.md`).

**Plays:** TestPlace (two Plays and a re-graft) and MOONLIGHT's turn Play passed: bridges and balconies, the stair
walkable end to end, park paths and a bench, every tree on its trunk or bed. Not yet walked: the pond lap. The old
updraft catch still carries walkers on the stair's upper flights (landing 20 up) until gust-sky's F6e lands.

## Open items

1. **The floating azalea** (known at release): one azalea's top disc floats 0.42 at world (1355.3, -445.7). Cause:
   `game/layers.rs` `place_ranked` reads a hedge disc as a box, a phantom near-coplanar contact steps the azalea's middle
   disc down 0.42 and leaves its cap. Fix drafted, not committed: `layers-stands-on.patch` (b6's file: an optional
   "stands on" input, a stacked part rides its bearer's step) for b6's review through dir1, then `hall-joints.patch`
   (the hall's 1,322 declared joints and the placed-rows test `every_body_of_a_placed_placement_stands_on_its_foot`).
   Both in the session scratchpad `gust-hall-impl/` and applied uncommitted in the plants worktree; still to run with
   them: towers --check HALL on and off, and the gate.
   **b6's review:** OK with one change: `place_joined` returns a `LowerError` naming the part when `stands_on[a]` is
   `Some(b)` with `b >= parts.len()` or `b == a`, instead of panicking. Optional: a test of a foot stepping up when its
   bearer grows. The user, brief 66 21.40 (5521b3d83): "Patch now, cause later": the patch ships in the hall's next pass
   (one implementer: b6's change, the checks above, a package and a MOONLIGHT turn with a release question to the user),
   and b6 later fixes the cause (round parts read as boxes) in its own pass, which restores azalea 402's design heights.
2. After it: the CORNER_BED constant (gen.js K `CORNER_BED_T` 0.4 and `CORNER_BED_Y1`, COURSE_Y1 plus it at the table's
   rounding, 2,001.6; the cornerbed box and the 32 hedge and azalea placements read it; dir1's word; no position moves),
   and b6's two notes: seats merged per element in `run/checks.rs`; `detail::FACADE` read from `HallInputs.switch`.
3. Seen in MOONLIGHT's Play, not the hall's: `garden_fit-2-3-5` at (1448.1, -457.4) floats about 0.28 (GUST's fit-out,
   routed by dir1). `seoul_plan_diff.py` crashes on the new Models rows (17 numbers), a tooling item for its owner.
4. The pond lap and the second column walk were not run in a Play.
