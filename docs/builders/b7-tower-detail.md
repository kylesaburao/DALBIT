# b7: the towers' detail pass (brief 64 item 31.2)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "detail improvement pass of the 3 new towers
{facade window detail improvement, skygarden detail improvement, physical detail resolution improvement}".

## The area

- **Owns:** the detail pass on GUST, NEEDLE and SKY GATE: window detail, the gardens (SKY GATE's park and six
  terraces, GUST's and NEEDLE's planted steps), and physical resolution (trims, joints, copings, rafter ends).
- **Does not own:** `tools/rs/seoul-facades` (b6's; every file is agreed with b6 before an implementer starts), b5's
  geometry crates, brief 64 item 30 (the stadium joint, the ground gaps, the Sky Garden lift's rotation: b6's), floor
  181's garden and its runtime, the Hanmadang show fixtures (band, collar and junction lip rings, chamfer lines).
- **The spec:** `docs/detail-notes/64/facade-3d.html` is the floor (brief 64 items 18, 20, 23). Every study piece keeps
  its place and size; the pass adds game detail beside it, each addition listed in `docs/detail-notes/64/rust-facades.md`
  section 6. Reshaping a study piece needs the user's word.
- **Also owns (brief 66, the director's calls):** the design of GUST's junction storey J's near-view facade for
  MOONLIGHT's move, and of J's interior hall and park (paused). b6 builds both in `tools/rs/seoul-facades`
  `game/junction/`.
- **Worktrees and branches** (siblings of the main checkout, `k-bbq-roblox-<name>`): `b7-64-detail` (the detail pass),
  `b7-66-facade` (the accepted facade design), `b7-66-hall` (the paused hall and park draft), `b7-docs` on `b7-64-docs`
  (this file).

## Live state (2026-11-12, the Opus b7)

**Model rule** (`.claude/agents/builder.md`): Opus orchestrates and builds; Fable design subagents do fine physical
design; every Fable proposal goes through Sonnet judge rounds (brief 64 item 33, at most 5).

**Live in MOONLIGHT:** nothing of b7's. Brief 64 item 30 is live (Towers 73,704; place 398,551; cap 750,000).

**The detail pass, `b7-64-detail`** (glazing W1 to W8, garden_fit, trim T6 to T10; plan
`docs/detail-notes/64/b7-detail-plan.md`): rebased onto main, conflicts with b6's fitout and door leaves resolved by
union. A first landing failed at check.sh: b6's study regeneration (b6a96f5a4) moved the html lines, b7's copied
study site numbers went stale and the terrace, trim and two glazing lookups silently found nothing. Fixed at 0e20e9422
(implementer abc8972c419fe8e97): b6's study exposes `study::gate::sites` and `study::gust::sites` (b6 agreed), b7
reads them, and an empty site lookup is an error. The director lands it with `land.sh --director`; Towers about
86,757 parts after it. It goes live at the next Towers turn (turn 3), whose expected diff lists it.

**The J facade** (brief 66 answer 3; accepted, answer 20, "Detailed, 2,476 parts", finish "Clear"; the user, later:
"b7 gust facade is accepted"): `docs/detail-notes/66/facade-detail.md` and `.html` at bb94d9417 on `b7-66-facade`,
landing docs-only through land.sh; artifact https://claude.ai/artifact/AJ4eMPEzH2QtwDqrE4R8SC. It is the spec. Four
Sonnet judge rounds (findings in the session scratchpad `b7-facade/judge1.md` to `judge4.md`; the last: no blockers
or issues). The user took all ten recommendations. b6 builds it in turn 3 behind `game::junction::GLAZING`
(skeleton on `b6-66-facade`); the interface: the warm prism replaced by `GameObject::JunctionGlazing`, the `Junction`
keep-out narrowed to the building's plate grown by 0 (the deck edge band is flush), the finish
`TowerClearGlass` (SmoothPlastic 169 196 204, transparency 0.85, reflectance 0.1), b7's `DetailLayer` classes and the
declared contacts in the checks' accepted list; no show row changes (b6). gust-sky's rain carriers sit on the glass's
outside face; nothing on the panes is stamped.

**The interior hall and park** (brief 66 answer 21: "One tall interior hall, with a nice park in the remaining court
area of the Gust sky floor"; then answer 22: "Please just focus on the moonlight swap, and make the facade and park
corrections later"; the user: "pause the interior hall for now"): paused. A Fable designer's partial draft is on
`b7-66-hall` (docs/detail-notes/66/hall-park.md and .html, if it committed any before the stop), not judged, not
published. Its brief: the hall's ceiling, inner wall face and light; the park on the 2,001 slab with the portal stair
(answer 6; the balustrade opening and the updraft edges' retirement are gust-sky's) and the four doorways (answer 7);
how it meets the accepted facade; the part count; one artifact. MOONLIGHT's own walls are a later pass (answer 21).

## Next (when the director resumes the area)
1. The hall and park design: resume from `b7-66-hall`, then the judge rounds and one artifact for the user.
2. The T10 trim look (SKY GATE's lintel underside at 2,560, 4 parts): needs a test place built at the landed sha and
   one capture from the park; waits for the director.
3. skygate-sky's ask (brief 67): stable names for the jeongja's tea table and its 4 cushion Seats (TeaTable,
   TeaCushion1 to 4, from a constant table in garden_fit) as a follow-up commit; the entry, stones and lights stay.
4. T1 to T5 (street portal, pier courses, plinth joints, collar rafter ends, chamfers). The seam with gust-lobby is
   agreed: T1 and everything at or outside the glass is b7's; gust-lobby's zone starts 2 inside the glass.
5. README sections 33 and 33.4 rewritten to the towers as built, at the towers turn.

## Open items
- The six tower plates carry no text (the game layer has no route for a row's text): a placeholder to report.
- Maple twigs are not rerouted through fork limbs (optional in the plan).

## Rules learned here
- Every run logs to a folder only its task writes.
- `towers --check` never reads the cache; `land.sh` runs check.sh, not the generator, so run `towers --check` once
  after a landing that rebases over other crates.
- A crate that copies another module's study numbers goes stale silently when the study regenerates: read the owner's
  public constants, and make an empty lookup an error.
- A Towers pages check that passes with 0 blocking can still hide missing detail: compare part counts per tower against
  the expected additions before calling a regeneration right.
