# I-E: the roof exception and the edge beam's light-line break (brief 56 items 21, 40, 41)

This is a draft patch of d1's roof files, for b2's OK. Nothing is committed. The patch is
`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/4fbadce4-cb6e-4501-a934-045364608722/scratchpad/w1/roof-exception.patch`.
It is a diff against origin/w1-56-wall. It covers the roof files and their tests only, and it adds three new files in d1's
`seoul_roof_*` namespace. It was developed in `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-w1-roofx` (branch w1-56-roofx),
with origin/w1-56-outer (a321d97f, I-A's `seoul_stadium_wall_dims`) merged in.

## Hunks

### New `studio/context/seoul_roof_edge_breaks.py` (item 41, pure)
- What it does: holds the geometry for the break, with no rows and no ctx:
  - where each shoe sits: the radial at a bearing, crossing the beam's axis. The axis runs end face, oak start, every
    station, oak end, end face, as the survey's and the forks' landing does;
  - the breaks: the shoe's centre plus or minus the shoe's half-length and the line's own end reveal, overlapping breaks
    merged;
  - a strip cut by the breaks. A remnant shorter than the line's width is dropped;
  - the whole line broken. A station's glow fills are kept only while both strips' ends there stay;
  - the uplight housings placed: each at its own length's middle when that is clear, else the nearest place along the
    beam on any non-springing length. It keeps LINE_REVEAL off every shoe and off the housings already placed.
- Why: `seoul_roof_edges.py` was already over 1,000 lines, so the new logic sits in a small sibling that tests drive
  offline.

### `studio/context/seoul_roof_edges.py` (item 41)
- What changes:
  - It reads `seoul_stadium_wall_dims` (WALL_DIMS) through `seoul_stadium.sibling`. It takes `pier_bearings()` (archive
    degrees, turned to plan by `seoul_plan.PLAN_FROM_ARCHIVE` about the shell's root) and `SHOE_HALF_ALONG` (5.3 studs).
    It never imports the forks module.
  - The light line stops `SHOE_HALF_ALONG + LINE_REVEAL` either side of each shoe. `LINE_REVEAL` is a new name for
    COPLANAR_SET, the line's existing end reveal, and the two existing line ends now use it too.
  - The Soffit lights are re-picked over the pieces, so their count is unchanged.
  - A housing that would overlap a shoe slides clear along the beam, and the housing count is unchanged.
- API:
  - `plan(...)` and `emit(...)` take an optional `shoes`. None reads the wall; `seoul_roof_edge_breaks.NO_SHOES` gives the
    unbroken line.
  - New `wall_shoes()`.
  - `Mouth` gains `strip_at` (each strip's middle) and `shoes` (the shoe centres along the axis). `strips` now holds the
    pieces.
  - `_strips` returns its fills per station.
  - `_light_checks` reads `strip_at`.
- Without WALL_DIMS:
  - nothing breaks. `emit(..., shoes=NO_SHOES)` writes tables byte-identical to today's; I checked this with a dump taken
    before any edit;
  - `build` prints a PENDING line.
- With I-A's dims: each mouth has 15 shoes (45 in all, matching the survey). Each line goes from 48 strips to 42 pieces.
  All 6 corner bends' glow fills per mouth drop, because each lies within a break, mostly the springers' bends under the
  end shoes. 20 of 53 housings slide. Every line of the module's own checks passes.

### New `studio/context/seoul_roof_fork_rules.py` (items 21 and 40, pure)
- What it holds: the fork family's row classes and the rules:
  - a top shoe may touch the mouth edge beam's rows, overlapping at most JOINT_TOL;
  - any other family row may not overlap them at all;
  - an end branch keeps the forks' measured `tower_edge` clearance from the tower edges' rows;
  - every family row keeps the measured `rib` clearance from every other Roof row. That includes the tower edges for a
    branch that isn't an end branch.
- `family(forks, ctx)` is the one adapter that reads the forks module.

### `studio/context/seoul_roof_checks.py` (items 21 and 40)
- How it reads the forks: `fork_family(ctx)` reads `seoul_stadium_wall_forks` through `seoul_stadium.sibling`, in the
  checks only. The roof's section build never imports it.
- When the forks module is present:
  - the Stadium rows in the family are classed by their model chain's names and their Meta component, in `peer_solids`;
  - the Roof rows are classed as mouth or tower edge by their house id's role (`roof_tags`, the edges' H_MOUTH and
    H_TOWER);
  - `rule_of` hands family rows to `fork_rules.rule`;
  - every other Stadium row keeps OPEN_BAND_MIN.
- Supporting changes:
  - `Values` gains `rib` and `tower_edge`, both defaulting to 0;
  - `Rule` gains `allow`, a contact rule's deepest overlap;
  - the four fork lines print only when a fork row is in reach.
- Absent module: the output is identical to today's.

### Tests
- New `tests/seoul_roof_edge_breaks_test.py`: crossings (one radial missing the beam), merged breaks, cut cases, slide,
  broken_line (fills kept or dropped), place.
- `tests/seoul_roof_edges_test.py`:
  - checks the light line on the unbroken plan and between breaks on the broken one;
  - checks `wall_shoes()` reads the wall's dims;
  - new `test_breaks`: each shoe on a pier radial; every strip at least half plus LINE_REVEAL from every shoe; Soffit and
    housing counts kept; every housing LINE_REVEAL clear of every shoe. It uses the real wall dims, or test shoes without
    them.
- `tests/seoul_roof_checks_test.py`: the fork classes, `peer_solids` with a family (under a chunk model too), `roof_tags`,
  `family()` on a stand-in forks module, and pass and fail cases for each fork rule. A drum row still keeps
  OPEN_BAND_MIN, and no fork lines print without a fork row.

## Results
Run in the scratch worktree with the patch applied, `run_suites.py --only seoul_roof`: PASS checks, deck, edge_breaks, edges, geom, ribs, skin, spines; seoul_roof_test still running at hand-back (its line is in scratchpad/w1/ie/after.log).
Baseline before any edit (detached worktree at origin/w1-56-wall): 8 passed, 0 failed.

## Untested, and what I-B needs to export (w1 to relay)
- The forks module isn't written yet, so the exception is tested only on fake rows and a stand-in module, not on real fork
  rows. `fork_rules.family()` expects:
  - `FAMILY` with `.models` (model-name prefixes), `.components` (the family's Meta components), `.shoe` (the top shoes'
    component) and `.end` (the end branches' component);
  - `fork_clearances(ctx)`, keyed by the module's own constants `RIB_CLEAR` and `TOWER_EDGE_CLEAR`.
  If I-B's shape differs, only `family()` changes.
- My decisions, for b2 and f5 to confirm:
  1. "The mouth edge beam's rows" means the whole RoofMouth model: oak, cores, plates, springers, line and housings. So
     `rib` clearance applies to everything else, the tower edges included.
  2. Family rows other than shoes may not overlap the mouth rows at all (allow 0). Touching without overlap passes, since
     the brief gives no figure.
  3. The check is the exact convex distance to every Roof row, while the survey sampled S less RIB_H. If the real run
     fails by a margin, that is I-B's measured figure to fix, not a tolerance to add here.
- `seoul_roof_edges.py` stays over 1,000 lines (1,097 before, 1,154 after; the new logic went to the sibling). A split is
  b2's call.
- `SHOE_HALF_ALONG` is 5.3 studs, so each break is about 10.6 studs of a pitch of about 29.
