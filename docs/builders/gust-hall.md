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
- `k-bbq-roblox-gust-hall` on `gust-hall-66-design`: the design note and artifact
  (`docs/detail-notes/66/hall-park.md` and `.html`).
- `k-bbq-roblox-gust-hall-docs` on `gust-hall-docs`: this file.

## Contacts

- Director: dir1 (`main`). Places, Rojo and MOONLIGHT turns are dir-1's; ask dir1 for a slot with the folder check result.
- gust-room (MOONLIGHT's walls as a room): `afcb409041d2800f6`. The seam: the hall's floor, ceiling and light against the
  building's outer walls, and the clearances. Working gap: nothing of the hall inside the plate or within 2.0 of its edge,
  as the ceiling's trimmers.
- gust-room's Fable designer: `a309ed825c23fe0b3` (seam numbers designer to designer).
- sky-rain (answer 21.5, rain decided at build time): `a71027aefb9ee7ec4`.
- b6: through dir1.

## Live state (2026-11-13)

**Live in MOONLIGHT:** nothing of gust-hall's. The J facade (b7's, accepted) is live from turn 3.

**In flight:** the hall and park design: a Fable design subagent on `gust-hall-66-design`; then Sonnet judge rounds (at
most 5, brief 64 item 33); then one artifact for the user through the director.

## Next

1. The design, judge rounds and the artifact; the open questions go to dir1 with recommended answers.
2. On the user's acceptance: agree the package with b6 through dir1, then the build in `game/junction/`.

## Open items

- None yet.
