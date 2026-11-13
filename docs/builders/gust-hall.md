# gust-hall: GUST's junction storey J, the interior hall and park (brief 66 answer 21)

Started 2026-11-13 by dir1 (a second director under the main director dir-1). Takes over b7's paused item (b7 is not
running; this area owns it outright).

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
- **The build** goes in b6's `tools/rs/seoul-facades` `game/junction/`, after the user accepts the design.

## Worktrees and branches

Siblings of the main checkout:
- `k-bbq-roblox-gust-hall` on `gust-hall-66-design`: the design note and page (`docs/detail-notes/66/hall-park.md`
  and `.html`); the generator is a scratch script in the session scratchpad (`gust-hall-design/gen.js`, `build.js`).
- `k-bbq-roblox-gust-hall-build` on `gust-hall-build`: the hall package in `tools/rs/seoul-facades`.
- `k-bbq-roblox-gust-hall-plants` on `gust-hall-plants` and `k-bbq-roblox-gust-hall-detail` on `gust-hall-detail`: two
  implementers off `gust-hall-build`.
- `k-bbq-roblox-gust-hall-docs` on `gust-hall-docs`: this file.

## Contacts

- Director: dir1 (`main`). Places, Rojo and MOONLIGHT turns are dir-1's; b6 is reached through dir1.
- gust-room: `afcb409041d2800f6`. sky-rain (answer 21.5): `a71027aefb9ee7ec4`.

## Live state (2026-11-13)

**The design (accepted, brief 66 answer 21.29):** https://claude.ai/artifact/CANDUs7E5Z9PX8DyqSHAxo. v3 accepted at 21.29,
then the director's join corrections: v3.1 (117cd1a73), two rocks into their beds (ac9dc1f03), v3.2 (a5971150b: 16
course ends set back `Kit.Detail.COPLANAR_SET` at MOONLIGHT's kerb, every upright piece from rounded shared edges).
4,069 parts, 130 lights, 42 Seats. 8 columns 16 across in megaColumn's dress, two new finishes TowerBoardConcreteLight
and Dark (`Kit.tone(Kit.Palette.Concrete, ±Kit.Detail.TONE)`), rings in TowerAccentMetalSkyGate; the three east Soffit
lights removed; balcony openings 14.5 by 12.4; bridges 12 clear on gust-room's `Kit.Room.GateClear`. Any change to the
accepted table waits for dir1's word; build fixes that match the table don't.

**The build:** `gust-hall-build` 4ba20a23f (pushed): `src/game/hall/`, `data/hall_pieces.json` (extracted by
`src/bin/hall_table.rs`), every table class at its count, 16 hall tests green with the patch; junction rows
byte-identical; `towers --check` hall off 0 of 16 differing. Shared-file edits are b6's, sent through dir1 as
`scratchpad/gust-hall-impl/shared.patch` with `split/1` to `6` (wiring; layers seats and ranking, b6's shape;
`PartRow::of_min` at COPLANAR_SET, b6's shape; garden_fit helpers; junction balcony cut and 3 Soffit lights; Kit board
concretes). In flight: implementer A (pine, maple, lowmaple, bamboo ported from the page's drawing; the towers-run
wiring, `split/7`), implementer B (the high-detail classes, the user's rule "the plan/design is the high level, the actual
roblox build should have high detail", new Kit sizes in `split/8`).

## Open items

- Element ids `HALL_B0`/`sub_f` are provisional for b6.
- 32 placements stand at 2,001.6, a ground height the table names no K constant for.
- The building's bronze fins are gust-room's 21.4 pass.
- After A and B: land `gust-hall-build` (with b6's reviewed patch), a test-place build (folder check to dir1), then the
  hall rides a MOONLIGHT turn with the walls and the rain map.
