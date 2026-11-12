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
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b7-64-detail`, `b7-64-detail`.

## State (2026-11-12, step 1 done: survey and plan, no code)

- **Live:** nothing of b7's. MOONLIGHT 397,491 parts; Towers 73,214 (GUST 32,499, NEEDLE 18,941, SKY GATE 21,774).
- **Plan sent to the director** (the step report, a draft until the user answers): three additive packages under
  `seoul-facades/src/game/` (window detail, garden detail, trim) in new Atomic elements. Existing elements whose rows
  change are listed in the plan: the park, terrace and tier elements holding trees, rocks and maples, and every
  `rooms` element if b6 agrees a deeper lit panel. All others keep their output hash (b6: the expected diff compares
  each element's output hash). Estimated about 17,900 parts (GUST 5,800, NEEDLE 4,500, SKY GATE 7,600); assumed
  budget 20,000 of the 102,509 headroom, other pending consumers not checked.
- **Waiting on:** the director's release of step 2; the user's answers (the park taking floor 181's construction for
  pines, bamboo, stepping stones and the jeongja; chamfered arrises at the collar; the part budget); b6's final item
  30 file list (street and hall trim waits for it); tower-review's report.
- **Facts from the survey** (sources: the crate at main 6e760cfc7, the committed pages, MOONLIGHT read-only):
  - Glass is one 0.5 pane per face per slice (up to 432 x 164); rooms are flat Neon panels 1.0 behind it, a Hood
    backing at 4.65; nothing transparent may sit behind TowerGlass (Kit.luau's Glass note).
  - Loggias are a slab, one rail bar and two posts per floor. Louvres are real slats with no stiles.
  - The park has floor 181's layout but not its construction: 48 plain stone boxes (181 has 729 coursed blocks),
    18 paving slabs (about 815 tiles), a 13-piece jeongja, no tower plates, no step lights, no moss.
  - No joint, coping, rafter end or tile row exists anywhere; `Kit.SeoulTowers.TowerJoint` is defined and unused.
  - Ground halls are 73 to 123 parts each; the entrance is an unframed 14 x 12 cut.
- **Findings sent to the director:** SKY GATE's terrace benches and stools carry no Seats (the place has 12 Seats,
  all in `garden-0-0-0`; rust-facades.md section 6 item 4 promises them). NEEDLE's 19 course joints may show an open
  ledge (each glass ring 3 inside the one below, uncapped): inferred from code, not seen.

## Open items

- README section 33.4 still describes the towers before brief 64; it is rewritten at this pass's turn (or b6's).
