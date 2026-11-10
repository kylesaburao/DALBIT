# Brief 56: the stadium walls' build contract (w1)

The spec is `docs/prompts/56-stadium-walls.md`, items 1 to 46. Item 33's survey, with its numbers and reasoning, is on
branch `w1-56-survey`: `docs/detail-notes/56-stadium-walls/survey/` (`survey-report.md`, `wall_survey.py`). This
file fixes the module split, the shared names and the values every wall module reads, so the modules can be built in
parallel. Units: archive metres and degrees in the dims modules, as `seoul_stadium_dims`. Plan studs come only
through `ctx`. Bearings are archive degrees, counter-clockwise from archive +x.

## Modules (all in `studio/context/`, `seoul_stadium_wall*`; new files start at 0 diagnostics)

| module | owner | what |
|---|---|---|
| `seoul_stadium_wall_dims.py` | I-0 | Every shared wall value (below), each with its brief item. Pure, with no imports but `seoul_stadium_dims`, `seoul_roof_dims` and `math`. |
| `seoul_stadium_wall_grid.py` | I-0 | The pure pier table: `piers(spans, arch, studs_per_m, joints) -> list[Pier]` (and `table(ctx)`) and `pier_bearings()`, plus its test. |
| `seoul_stadium_wall.py` and helpers | I-A | The outer wall's rows and the drum's removals. Covers the piers, oak base, louvres, ring beam, joint beams, arch beam, the arrival piers and oak-framed glass at the exits and arrival, the wall's checks (item 26) and its budget line. |
| `seoul_stadium_wall_forks.py` and helpers | I-B | Branches, nodes and packed plates, top shoes, bases, the fork uplights, the white show strips' rows and the bronze tie through the crossings (brief 59 item 5, `_forks_tie` and `_forks_tie_checks`). |
| `seoul_stadium_innerwall.py` (existing) | I-D | The inner piers and the oak frames (items 7 and 38). |
| towers' lobby design modules | I-C | The base rings (item 8). |
| `seoul_show_runs.py`, `SeoulShow.luau`, `seoul_production_client.py` | I-F (later) | The fork runs as show runs (items 17 and 31). This work is not merged until f5 gives a slot. |
| `seoul_roof_checks.py`, `seoul_roof_edges.py` (d1's) | I-E (later) | The fork exception and the uplight slides (items 21, 40 and 41, option A), approved by b2. |

## Shared values (`seoul_stadium_wall_dims`)

- `PIER_PITCH_DEG = 2 * dims.BAY_DEG` and `PIER_PHASE_DEG = dims.RING_PHASE` (item 13): 60 bearings, every 6 degrees
  from 0.
- Outer pier (items 4 and 19c, survey 3): `PIER_W` 4 studs across and `PIER_D` 10 deep. Its outer face is on the
  plinth's outer face (`dims.outer_apothem()`), so the pier runs about r 243.0 to 253.0 studs. A bronze core shows as a
  reveal. The foot sits in a bronze shoe with brass bolt caps on the BlackStone plinth; `PIER_SHOE_MARGIN` is under
  0.86 studs so the shoe stays off the Site's brass line (survey 3).
- Oak base (item 36): between the outer piers, from 0 to the concourse roof's top (30 studs), in the glazing line. Its
  outer and inner faces are the glazing line's (`base_r(ctx)`), so the pier stands `base_proud(ctx)` (3.62 studs) proud of it
  (item 36, d2's ruling: the glazing line can't hold 5).
- Louvres (items 5, 15 and 35): above the concourse roof, at the fins' pitch (`drum.FINS_PER_BAY` a bay) and `FIN_T`
  thick. The band is `dims.FIN_R0` to `dims.FIN_R1` moved inward by `LOUVRE_SETBACK` (3 studs), so the pier stands
  about 4 studs proud of them. They run from the concourse roof's top (or the joint beam's top, or the arch beam's
  top) to the ring beam's underside.
- Ring beam (items 6 and 16): the roof's `EDGE_W` by `EDGE_H` (4 by 12 studs). Its outer face is on `dims.FIN_R1` and
  its top at `dims.DRUM_TOP` (z 55 to 67 studs). It runs full round. It is capped in the roof's Stainless shingles,
  with a steady warm Glow light line along its underside.
- Joint beam (item 34): an oak beam across each joint opening, its top at the tower ring's top (40 studs, the joint
  record's `ring.topZ`), the roof's `TOWER_EDGE_H` deep (`JOINT_BEAM_H`). Across it runs `joint_beam_r(ctx)`, from the
  pier's inner face to the seam (`dims.FIN_R0`): s2's joint check keeps the towers' crescent clear below the ring top,
  so the piers' outer part stands on the terrace there. It meets the tower ring's beam (I-C) end to end.
- Arch beam (items 9, 43 and 67): the roof's mouth-edge section (4 by 12 studs), following the arch underside
  (`seoul_stadium_drum.Arch`, springing from GalleryC's and GalleryB's joint edges that face the arrival, so its span
  is symmetric about 270), with a warm light line under it. Where its top would pass the ring beam's underside it
  merges into the ring beam. The louvres stop on it.
- Branch (items 14 and 45): `BRANCH_SECTION = (RIB_W, RIB_H) * 1.5` = 2.4 by 4.8 studs, rolled per crossing pair (the 4.8 depth along the pair's common normal). Where a crossing's
  two branches are skew, a packed bronze plate fills the gap.
- Fork geometry (item 14, survey 2): the foot is on the ring beam's centre line at its top, on the pier's bearing.
  The landing is on the mouth edge beam's underside, where the radial at the neighbouring pier's bearing meets the
  beam's axis (`seoul_roof_edges.plan(...).mouths[k]`, bridged across the stations). Forks stand only under a mouth
  edge beam. A branch whose landing would fall past an edge spring is not built.
- Tie (brief 59 item 5, `seoul_stadium_wall_forks_tie`): a bronze tie through every crossing of each mouth, half the
  branch section (`BRANCH_SECTION` / 2, 1.2 across the lattice by 2.4 deep), in straight pieces from crossing centre
  to crossing centre in the forks layout's order, each piece's depth axis its crossings' normals summed and squared to
  it. Each piece stops on its node's branches (each half where its first corner touches, a half block and a bronze
  wedge each side closing the notch, fitted by bisection; the sliver left at one depth corner is reported). The node
  plates grow a tab past any side a piece's end stands beyond; a side pack under the tie splits COPLANAR_SET over it.
  Past each mouth's end crossings an end run follows the end chord to the tower's face (the roof's `inputs(ctx)`
  towers' outlines, read-only) onto a bronze shoe: a plate on the face, a wedge seat square to the tie, four brass caps.
  No light: the show runs are unchanged. Its rows are in the `WallForks` models (components `fork_tie`,
  `fork_tie_fill`, `fork_tie_shoe`, `fork_tie_seat`; ids `house.stadium.fork_tie.NNN`), so the roof's fork rules
  apply to them unchanged.
- Top shoes (item 41, option A): each shoe is slotted, so the edge beam's light line runs unbroken through it.
  `SHOE_REACH_ALONG` and `SHOE_END_REACH_ALONG` (a beam's first and last shoe) are the shoes' reach along the beam. The
  roof's edge module reads them with `pier_bearings()` to slide any uplight housing clear, from these values and its
  own beam, never by importing the forks module (no cycle).

## Pier kinds (`seoul_stadium_wall_grid`, items 19a, 37 and 43)

`KIND_GRADE`, `KIND_EXIT` (at grade beside an open-wall exit; names the exit), `KIND_ARRIVAL` (264 and 276: they
replace the archive's portal jambs at the jambs' radius), `KIND_ARCH` (a bearing inside the arch's span, other than the
arrival's two; the pier stands on the arch beam), `KIND_JOINT` (inside a joint's opening; stands on the joint beam;
names the gallery and tower). A pier on the arch whose foot (the arch beam's top) would stand less than `PIER_MIN_RISE`
(`PIER_W`) under the ring beam's underside, where the arch reads as merged into the ring beam, is `KIND_NONE` and is
not built (item 43, d2's ruling). Counts from `table(ctx)` are in its test.

## Rules every module keeps

- `docs/ops/rules.md` "Code quality": `--!strict` in Luau; typed Python as the roof's modules are; no magic strings
  (names come from a constant table); small modules; new files start at 0 diagnostics; the gate only goes down.
- Detail level: the roof's own (item 44). Parts go in models of at most `seoul_plan.CHUNK` (1,000) parts each.
- Materials and finishes come from Palette and Finish names the roof already uses (Oak, Fin bronze, Brass, Stainless,
  Glow). Palette, Finish and Lighting are frozen.
- Players may climb everything. No anti-climb colliders.
- Linear members meet flush (the joints gate). No coplanar overlaps.
- Generated `SeoulPlan*`, `SeoulShowPlan` and `SeoulNames` are regenerated, never hand-merged.
