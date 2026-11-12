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

## State (2026-11-12, step 2 in flight: the packages are building)

- **Live:** nothing of b7's. MOONLIGHT 397,491 parts; Towers 73,214.
- **The plan:** `docs/detail-notes/64/b7-detail-plan.md` (main d05a1bdae), bound by the user's answers in brief 64
  item 31.3 and judged five rounds (item 33; no blocker; round 5's fixes not judged again). Estimate about 18,150
  parts (GUST 5,858, NEEDLE 4,607, SKY GATE 7,689); the generator's measured counts replace it.
- **Worktrees and branches** (all from the skeleton f1ceec676, none on main):
  - `k-bbq-roblox-b7-64-detail`, `b7-64-detail` (pushed): the skeleton (kinds Glazing, GardenFit, Trim; `strips.rs`).
  - `k-bbq-roblox-b7-64-glazing`, `b7-64-glazing`: W1 to W8, an implementer running.
  - `k-bbq-roblox-b7-64-trim`, `b7-64-trim`: T6 to T10, an implementer running (FacadeError::Strip 9f395e7dd; asked
    to carry rolls and rafter ends through the lifted eave sweeps).
  - `k-bbq-roblox-b7-64-garden`, `b7-64-garden`: the gardens, an implementer running (substitution plumbing
    9ca2abe6c, FacadeError::Strip aae460be0).
  - `k-bbq-roblox-b7-docs`, `b7-64-docs`: docs-only pushes.
- **Next:** when each implementer reports its local checks, merge the three branches onto `b7-64-detail` (the two
  identical `FacadeError::Strip` commits collapse), run `check.sh` and `towers --check` once on the result, replace the
  plan's estimates with measured counts, report to the director. Then T1 to T5 after b6's item 30 file list (the
  plinth is b6's `src/game/ground/band.rs`: agree who changes its rows), a look when a test place is free, the
  MOONLIGHT turn after b6's, with README sections 33 and 33.4 rewritten.
- **Seams agreed:** b6 (crate files, the lowering's Replaced route, rebase order); skygate-sky (terrace lighting,
  table-top objects, forecourt slab joints, lobby furnishing are its); needle-lobby (T1 within 1 of the portal cut,
  outside the glass; everything inside the hall glass is its).

## Open items

- README section 33.4 still describes the towers before brief 64; it is rewritten at this pass's turn (or b6's).
