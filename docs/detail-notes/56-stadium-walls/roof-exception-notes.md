# I-E: the roof exception and the edge beam's light-line break (brief 56 items 21, 40, 41), after b2's review

Branch: w1-56-roofx (pushed), on origin/w1-56-outer 33587de6.

Commits:
- 074e400d: step 0, the split (a pure move).
- 8ff3f071: items 21, 40 and 41 with b2's changes.

## Hunks

### Commit 1 (074e400d), step 0
- What moved: the checks block of `seoul_roof_edges.py` (from `_field` to `checks`, about 210 lines) moved whole, with its
  docstring, to a new `seoul_roof_edges_checks.py`.
- What stays in edges: `edges.checks` is now a one-line lazy delegate, so `seoul_roof.MODULES` is unchanged.
- How the moved code reads edges: by name, through `from seoul_roof_edges import (...)`.
- Test change: the edges test reads `_line_gap` from the new module.
- Evidence: the edges' emit tables and checks lines are byte-identical before and after (dumped on the real archive), and
  `run_suites --only seoul_roof` passes 8 of 8.
- Size: `seoul_roof_edges.py` went from 1,097 lines to 877.

### New `seoul_roof_edge_breaks.py` (item 41, pure, with its own test)
- Each shoe sits where a pier bearing's radial crosses the beam's axis. That axis runs end face, oak start, each station,
  oak end, end face: the same line the forks land on.
- The breaks are each shoe's centre plus or minus the shoe's half-length and the line's reveal, merged where they overlap.
- Strips are cut by the breaks. A remnant shorter than the line's width is dropped.
- A station's glow fills are kept only while both strips' ends there stay.
- Housings are placed at their own length's middle, else at the nearest clear place on a non-springing length, the
  line's reveal off every shoe and every earlier housing.

### `seoul_roof_edges.py` (item 41)
- It reads `seoul_stadium_wall_dims`: `pier_bearings()` turned to plan by `seoul_plan.PLAN_FROM_ARCHIVE`, and
  `SHOE_HALF_ALONG` (5.3). It never reads the forks.
- The line stops `SHOE_HALF_ALONG + LINE_REVEAL` either side of each shoe. `LINE_REVEAL` is a new name for COPLANAR_SET,
  the line's existing end reveal.
- The Soffit lights are re-picked over the pieces, and housings slide. Both counts are unchanged.
- API:
  - `plan` and `emit` take an optional `shoes`. `NO_SHOES` gives the unbroken line.
  - New `wall_shoes()`.
  - `Mouth` gains `strip_at` and `shoes`.
- Without the dims, the output is byte-identical to today's and `build` prints a PENDING line.
- With the dims: 45 shoes; each line goes from 48 strips to 42 pieces; every corner bend's fills drop, because each lies
  under a break; 20 of 53 housings move.

### `seoul_roof_edges_checks.py` (b2's point 4)
- A mouth with no shoes keeps the old Soffit spacing check, the same step and the same message.
- A gap between two lights that spans a shoe's break may use the pieces' widest step. The line says how many gaps do.

### New `seoul_roof_fork_rules.py` and `seoul_roof_checks.py` (items 21 and 40, b2's points 1 to 3)
- Which rows the forks module covers: it is read in the checks only. The family is every row in a `FAMILY.MODEL_PREFIX`
  model or one under it (I-B's real shape), so packed plates are included. A shoe is a row whose component is
  `FAMILY.TOP_SHOE`.
- How mouth rows are classed: by house role and Meta component.
  - Beam rows: `C_BEAM`, `C_CORE`, `C_END` and `C_SPRINGER`.
  - Trim rows: `C_LINE`, `C_LINE_FILL` and `C_UPLIGHT`.
- The rules:
  - shoes may touch beam rows, overlapping at most JOINT_TOL;
  - shoes keep LINE_REVEAL off trim rows, within JOINT_TOL, so the gap is always at least JOINT_TOL;
  - every other family row's least gap to any mouth row must exceed JOINT_TOL;
  - family rows keep the measured `tower_edge` clearance from tower-edge rows, and the measured `rib` clearance from all
    other Roof rows;
  - every other Stadium row keeps OPEN_BAND_MIN.
- Column indexes come from `sr.FIELDS`.
- The fork lines print only when a fork row is near, so the output is unchanged without the forks.

### Tests
- `seoul_roof_edge_breaks_test.py` covers crossings, breaks, cuts, slides, the whole line and placement.
- The edges test checks the line unbroken between breaks, `wall_shoes()`, and `test_breaks`: shoes on the radials, strips
  clear of every shoe, the counts kept, housings clear.
- The checks test covers the classes (beam and trim, packed plate), `peer_solids` and `roof_tags`, `family()` on I-B's
  shape, and pass and fail cases for each rule.

## Results
run_suites --only seoul_roof (step 1 applied, 33587de6): DONE 9 passed, 0 failed (log scratchpad/w1/ie/after2.log). seoul_plan.py --check: see scratchpad/w1/ie/plancheck.log ALL PASS, exit 0.

## Open
- The rules are not yet run on real shoe rows. I-B's forks module is still uncommitted in its worktree.
- I counted the end plate, springer and core as "beam", not only the oak. The survey has shoes 192 and 228 over the
  springers, so with oak only those two would fail. Narrowing it is a one-tuple change (`MOUTH_BEAM`) if b2 wants oak only.
- I-B's FAMILY has no end-branch component, so `tower_edge` applies to all family rows against the tower edges. That
  matches how I-B measures it.
