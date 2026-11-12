# gust-sky: MOONLIGHT's move into GUST's junction storey (brief 66)

Started 2026-11-12 by the director (session k-bbq-roblox) on GUST's sky floor fit-out (brief 64 item 32); the user
withdrew that the same day (brief 64 item 35: "gust sky section takes moonlight move, not a new area that would be
replaced later on by the move"; "Plan the move now").

## The area

- **Owns:** the plan for moving MOONLIGHT (the restaurant's two floors with HWA, UMBRA and ECLIPSE) into GUST's
  junction storey J (2,000 to 2,092) and its planted ring. Planning only until the user accepts a plan. gust-sky is on
  Fable for design; any implementer or build helper it starts passes model "opus" (the user, 2026-11-12); judges are
  Sonnet.
- **Does not own:** `tools/rs/seoul-facades` (b6's), GUST's ground hall (gust-lobby's and b6's), b5's crates, the show
  fixtures, and any runtime system until the director names its owner for the move.
- **Brief:** `docs/prompts/66-moonlight-move.md`. The user's direction: the interior keeps its structure; the outside
  takes GUST's sky-section design at finer detail.
- **Plan:** `docs/detail-notes/66/move-plan.md` (main 4dee55436), render `move-fit.svg` beside it.
- **Withdrawn:** the sky-lounge plan `docs/detail-notes/64/fitout/gust-sky/plan.md` (kept as a record).
- **Worktree:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky`; branches `gust-sky-66-move` and
  `gust-sky-66-area`, both landed.

## State (2026-11-12: the move plan landed, no code)

- **Live:** nothing of mine. MOONLIGHT 397,491 parts.
- **The proposal:** the building turned with the storey (yaw -30.928 degrees, J's long axis), plate point (68, 134),
  the lift lobby's middle, on GUST's axis at plan (1460.116, 231.491), Y0 12 so its 92-stud section fills 2,000 to
  2,092; its fins go and J's faces are glazed in GUST's design; the house's six lifts become GUST's core lifts; a
  court at 2,001 and the ring in a later phase.
- **Judge loop:** five rounds, 6, 8, 7, 6 and 5 issues; blockers in round 1 (J's bearing, which I had as 89.07) and
  round 2 (the Build's stamped attributes); round 5's fixes are unjudged.
- **Waiting on:** the director and the user's answers to the plan's nine questions (section 10).
- **Agreed with b6 by message:** item 30.3 builds GUST's sky lobby and shell now and they retire at the move's turn
  as a clean removal with GUST's lift rows; a tower with no bank is simple; J's glazing needs a new non-Glass
  transparent `Kit.SeoulTowers.Finish` entry (the user's yes); if the ring opens, the cut, portals and guard are b6's.
- **Told, pending the user's answer:** gust-lobby (the house's G lobby in GUST's ground hall; it was first told the
  east bank on the axis, and the plan now has the lobby's middle on the axis and the G lobby in the hall's own frame).
- **Waits for Rust rewrites (Python is frozen):** the court's stair (`render_plan.py`), the street exit route if it
  comes from `district_plan.py` (to be checked), the old site's finer tidy-up (context and district generators).
- **Facts kept for the ring** (b6's reads in MOONLIGHT): the ring's slab is flat at J's floor level on the chamfer
  faces and about 94% of the main faces; planted beds up to 22.6 tall and the posts stand in the strip next to J; a
  player can walk from the slab onto the sloping eave band; the band's guard is continuous, 5 high.

## Open items

- Owners for the systems the move touches (the plan's section 8), the show's owner among them.
- The Sky Garden's move to SKY GATE's park needs its own brief, or floor 181 stays at the old megatall on its own
  landing frame.
- The test-place look also checks J's panes seen from inside the restaurant, through the building's own glass.
