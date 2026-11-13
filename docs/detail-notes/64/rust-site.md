# The Rust Site: element design (brief 64 item 30.2)

This is b5's design for `seoul-site`, the port of `seoul_site.py` and `seoul_landscape*.py` (432 + 3,031 lines), and
its status. The crate in `tools/rs/seoul-site` implements it, Stage A and Stage B integrated; its `names`, `facts`,
`consts`, `register` and `oracle` are this design in code, and the module headers are the contracts. The document
authorizes no change by itself; b5 starts each package with a brief.

**Sources.** The Python is frozen and read only, under `studio/context/`; the `file:line` refs below point there.
b5's survey of the Site (brief 64 item 30.2), `docs/detail-notes/62/rust-production-stadium.md` (the model),
`docs/detail-notes/64/rust-facades.md` section 8 items 8 and 9, and the tier table `tools/rs/checks/tables/seoul.tiers`.
**Rulings** (b5, 2026-11-12):
- R1: `clip_fit` stays a deterministic bisection of a rect against the keep-out.
- R2: the groves are kept draw for draw (pyrandom), and each candidate is tested against the keep-out registry.
- R3: SETBACK is a constant. The boulevard walks' ends are read from DistrictPlan's BLOCKS. `g_plate_east` is a
  Site rule.
- R4: the oracle key is Meta plus model family, compared as a multiset.
- The director's answer (a): the Site lays its own ground east of x 2612.63, and DistrictPlan is untouched.

## 1. Purpose, stages and acceptance

- `seoul-site` writes `studio/context/SeoulPlanSite.luau` in today's schema, with no Luau change. `SeoulSite.build`
  reads it as it does now; an Elements table is allowed.
- Construction architecture (`docs/ops/rules.md`): keep-outs are reserved first, fills are placed against them by
  construction, there are no fix-up loops, and checks are assertions, local to their elements.
- **Stage A, parity.** The footprints are the Python's, rebuilt in Rust (section 2; `FootprintSource::Towers`, which
  Stage A's pinned tests set). The oracle is the held Python page (section 7), the Python's output because the Python
  towers are frozen. Parity holds at page precision, per element, in the tests.
- **Stage B, the run's default** (`FootprintSource::Facades`). The footprints come from b6's Towers facts, with the
  same cut outside the drum's outer line. On them the Site lays the apron (`site.apron.<T>`), the 12-wide walks round
  each tower (`D_WALK`), an entrance court at each street door (`site.entrance_court.<T>`) and its own ground east to
  NEEDLE's fin (S10). The diff report (`diff::stage_b`) names each cause of a move, and anything it cannot name is
  UNEXPLAINED. The director reviews the report, and the Site section is swapped on a MOONLIGHT turn. The Site is not a
  show input, so only the freshness validation runs.
- **The written page** `studio/context/SeoulPlanSite.luau`: 7,338 parts, 0 blocking checks (220 passed), diff 0
  unexplained; `site_plan --check` exits 0 on branch `b5r-64-site-s7` (b5's record; `docs/builders/b5-rust-seoul.md`).
- **Not ported (dead today):**
  - the gallery branches: every tower takes the kit branch, so there are no galleries (`site.no_galleries_note` is
    retired);
  - the S5 fallbacks and the yard-stair stand-in: Below's page gives all four openings;
  - the District block's derivation (`district`, `service_road`, the yard's step search): the block is held (section 2).

## 2. Inputs and their sources

| Input (node) | Source | What |
|---|---|---|
| `site.district.main` | `DistrictPlan.luau` through luaupage | GROUND.D (`road_z`, `ground_t`, `reach`, `east_lawn`, `max_part`), GROUND.street (tree crown, grate, lamp, bench, bin, bollard), PLACES.D (`joint_w` JOINT, `joint_step` GRID, `band_w`, `band_every`), STREETS BV and EE (`half` = median / 2 + lanes x LANE), the walk ends `BV_WALK_ENDS` from the BVX_S and BVX_N BLOCKS rects (R3), `g_district_bounds` (GROUND.plates' bounds, the east run apart, less `reach`) |
| (code) | `consts::district::SETBACK` (`district_plan.py:69`) | the one district value on no page (R3), with a drift test |
| `site.district_block.main` | the held Python page's `District` (`oracle::stage_a_texts`) | Boulevard, ServiceRoad, Yard, PlateCuts, **held in both stages**: DistrictPlan is built from them (answer (a)). The run never reads the page it wrote |
| `site.openings.main` | committed Below pages, `PlateOpenings` | four openings by name (`names::ids::OPENINGS`); door face is Below's, else `OPENING_DOORS` (GoodsLiftPlaza `E`) |
| `site.archive.main` | archive (seoul-core `Archive`, `Frames`) | root, `stadium_outer_radius`, `portal_column` outlines, `portal_footing` boxes, `exit_threshold` with `exit_route`, ground objects' outlines, the Bamboo Prism's slot (`datum` TOWERS) |
| `site.footprint.<T>` | Stage A: `seoul.towers.form.<T>` (seoul-core `facts::form`), archive raft; Stage B: the Towers facts (`inputs::towers_facts`, b6's `tools/rs/seoul-facades/facts/towers.json`, `SCHEMA` 3, one source item `facts.towers`) | the footprint fact: one fact with two producers, so every reader is unchanged |
| `facts.towers` | `inputs::towers_facts` | per tower: the grade footprint (hull), `gradeParts`, doors (stadium, street), hall, lift core, casings; read by the footprints (`facades::footprint_of`) and the entrance courts |
| Kit | `Kit.Detail.COPLANAR_SET` (SET, `L(n)`), `JOINT_TOL`, `BRASS_LINE`; Plan `DOOR_H` | through `kit` |
| draws | `pyrandom`: the groves' `Random(D["seed"])`, the ring trees' running seed | kept draw for draw (R2) |

**Stage A footprint** (`seoul_towers.footprints`' kit branch, `seoul_towers.py:296`): `ccw(hull(raft_corners +
collar_outline))` cut outside `outer_line` (`seoul_towers_drum_line.cut_outside`, `:263`).
- `raft_corners` (`:280`) sits on `kit_foundation_box` (`seoul_towers_loft.py:661`), which needs `vertex_mean`
  (`:281`), `box_parts` (`:325`), `_extent` (`:339`), `_to_root` (`:347`), `record_base` (`:597`) and `_raft_margins`
  (`:626`): a port of about 120 lines.
- `collar_outline` is ported (`seoul-towers` `form.rs:51`); `outer_line` is in `seoul_towers::drum_line` and moves to
  `seoul_core::consts::drum` with the Production and Stadium wave 0.
- Free oracle: each footprint's bounding rect equals `District.PlateCuts[1..3]` on the held page.

**Stage B footprint** (`primaries::footprint::facades`): `points` is the facts' `footprint` and `parts` are the facts'
`gradeParts` then the hall's outline, each cut outside the drum's outer line (a part under the line dropped, a crossed
part split into convex parts, a clear part kept). `hull_parts` are the cut polygon's convex parts: the plaza, exits and
lawn stop there, and the apron lays the polygon less the parts.

## 3. Keep-out classes (`names::keepout`)

| Class | Reserved by | Solid | Clearance (home) | Use | Consumers |
|---|---|---|---|---|---|
| `drum` | `site.drum.main` | disc of `stadium_outer_radius` about the root | JOINT (DistrictPlan `PLACES.D.joint_w`) | clear | every placer |
| `foundation` | `site.footprint.<T>` | the footprint's grade parts (`parts`; Stage A: `convex_parts`, Python order) | JOINT | clear | every placer |
| `column` | `site.columns.main` | portal column outlines | JOINT | clear | every placer |
| `district` | `site.frame.main` | boulevard rects, service road rects (last leg's band ended short of a head), Bamboo Prism slot grown by SETBACK | JOINT | clear | every placer |
| `opening` | `site.opening.<opening>` | ramp trench, Below's shafts on the site | JOINT | clear | every placer; paving cut by `clip_fit` within D.frame (R1) |
| `head` | `site.head.<head>` | service head's box | JOINT | clear | every placer |
| `plate-cut` | `site.plate.main` | each plate cut, plate underside to its top | contact | **cover** | fills (`site.cut_closed_below` asserts it) |
| `paved` | every fill but the lawn | each walkable top (`Out.surfaces`) | contact | clear | path lamps (foot_r + JOINT), groves (tree_clear) |
| `lawn` | `site.lawn.main` | lawn tops | contact | **cover** | groves |

- **Plan regions.** The Python's owner tests are plan tests, so every keep-out is a plan region carried as a prism
  over the plate's band, `owner_band(d)` = (`road_z - ground_t`, `road_z`), whatever the owner's real height. Every
  consumer tests the plan footprint of what it places lifted into the same band (`plan_probe`, `disc_probe`; all three
  in `primaries::view::keep`). A 3-D clash is then exactly the Python's plan test.
- A piece's reach (crown, bench length + frame, bollard r + frame) is a constant of its node, applied in `put`'s rule.
- `paved` and `lawn` make the lamps and groves read the keep-out registry, never placed rows (R2).

## 4. The element graph, by layer

- Node ids are `seoul.site.<kind>.<key>`; singletons use `.main`.
- Key tables (`names::ids`):
  - `<T>` is `TowerKey::key`;
  - `<opening>`: `ne_stair`, `ramp`, `yard_stair`, `goods_lift`;
  - `<head>`: `ne_stair`, `yard_stair`;
  - `<nnn>` is the exit route's serial.
- Outputs are `ElementOut<F>` (rows, keep-outs, facts); the fact types are in `facts`.

| Layer | Nodes | Reads | Exports |
|---|---|---|---|
| 1 Interface | `district.main`, `district_block.main`, `openings.main`, `archive.main` | page sources `page.DistrictPlan`, `page.Site`, `page.Below`; archive | District, DistrictBlock, PlateOpenings, ArchiveFacts |
| 2 Primary | `footprint.<T>` (3) | `towers.form.<T>`, archive | Footprint; `foundation` |
| 2 | `drum.main`, `columns.main` | archive | `drum`, `column` |
| 2 | `opening.<opening>` (4), `head.<head>` (2) | openings, footprints, columns | PlateOpening, Head (box, walls); `opening`, `head` |
| 2 | `frame.main` (after the heads) | inputs, footprints, columns, heads | SiteFrame (bounds, east run, roads, boulevard, forecourt, slot, north line, exit lands, HeadFit); `district` |
| 2 | `plate.main` | district, block, openings | the cuts; `plate-cut` |
| 3 Fill | `plaza.<paving\|kerb\|bed\|foot\|collar>`, `apron.<T>`, `entry.<paving\|border\|axis\|inlay\|totem>`, `forecourt.<1\|2>`, `exit.<nnn>` (12), `walk.<T>`, `face_kerb.<T>`, `footpath.<south\|north\|link1\|link2\|yard>` (`yard` reads the walks), `entrance_court.<T>` (reads the walks), `yard.main`, `service_head.<head>` (reads `footpath.yard`'s `yard_link_x`), `frames.main`, `approach.goods_lift`, `lawn.main` | the primaries (`fills::primaries`) | rows, FillFacts (paths, pieces, give-ups); `paved` or `lawn` |
| 4 Pieces | `ring_furniture.main`, `path_lamps.main`, `groves.main` | primaries; path fills and `paved` tiles; `paved` and `lawn` tiles | pieces (each node is one seeded draw) |
| 5 Check | `check.<id>.<element>`, `check.<id>.main` | section 6 | outcomes |
| P | the page | every element | `SeoulPlanSite.luau` |

`names::kinds::KINDS` holds 29 kinds. Of `FILL_ORDER`'s 17 kinds, 14 are fills (`keepout::FILLS`), 17 place parts or
pieces (`PLACERS`) and 13 lay walkable tops (`PAVERS`, which reserve `paved`).

**Page assembly** (package S8):
- Elements are numbered in id order (seoul-core `Assembly`).
- Chunk models: each family (`Fam`, `names::rows::family`) is chunked into `CHUNK`-part models (`seoul_plan.py:200`),
  numbered in `FILL_ORDER`, which is `seoul_landscape.generate`'s call order (`seoul_landscape.py:1125`) with the apron
after the plaza and the entrance courts after the footpaths. A part
  therefore keeps the Python's family and chunk. A door leaf's gate model is `<head name>Door`.
- `Pieces` are laid in `FILL_ORDER`.
- `PieceKinds`, `Lowest` (the least part corner z) and the held `District` follow the rows.
- `Lights`, `Gates` and `Signs` come from the heads' rows.

## 5. Fix-up loops and give-ups, and the rules that replace them

| Python | What it does | Rule |
|---|---|---|
| `yard` step search (`seoul_site.py:180`) | moves the yard a stud at a time until it keeps SETBACK | not ported: the block is held; `site.yard_setback` asserts it (and may warn in Stage B) |
| `link_line` fixed point (`seoul_landscape.py:623`, `LINK_STEPS` 16) | re-runs the link's line until its run's end settles | placed by rule: the line is the nearest y to `far` whose run to the plaza edge clears the side's `foundation` parts grown by `primary / 2 + walk + 2 JOINT`, found in one pass over the candidate ys, each less the gap: `far`, each part vertex's y, each part edge's y at the run's start, and each part edge's y at the run's moving end (its line/circle solution, a quadratic); the first that clears from `far` is the line, `f(line) = line` asserted to `BAND_EPS` (it may differ from the Python's passes by under `BAND_EPS`; `fills::footpath::links`) |
| `clear_line` bisection (`seoul_landscape_base.py:177`, 48 halvings) | halves for the north promenade's least clear y | exact: the line meets the upper envelope of each north footprint grown by SETBACK over the run (vertices as arcs, edges offset); then the least float on the clear side (a finishing step of a few ulps), so its gap is at least SETBACK, as the Python's clear-side bound is |
| `clip_fit` (`seoul_landscape_geom.py:214`, ported in `poly::fit`) | halves a rect until each cut's gap is within D.frame | kept as a deterministic bisection against the keep-out, reading no placed part (R1) |
| `groves` rejection sampler (`:1090`, 20,000 tries) | draws centres and trees, keeps the clear ones | kept draw for draw against the registry (`paved`, `lawn`, owners) (R2); Stage B reshuffles every grove tree, listed as a visible change |
| `put`, `path_lamps` skips (`:317`, `:1064`) | drops a piece near an owner | placement rule: a candidate inside an owner keep-out grown by the piece's reach is not placed |
| `fit_head` (`seoul_landscape_base.py:327`) | door span, then centred, then the walled face nearest the yard | candidate order in the frame (`HeadFit`); "none clears" is a recorded give-up (`site.heads_door_face`) |
| `dead_end_bands` (`:646`) | cuts the last leg's band short of a head | by construction in the frame, after the heads (layer 2 order) |
| `lose_link`, `lost_heads`, `clear_path` cut back, sign not built | WARN and skip | a recorded give-up (`facts::Lost`), asserted by `site.links_built`, `site.heads_on_site`, `site.walk_reach` |
| `setback_end` bisection (`district_plan.py:486`) | ends the boulevard walks short of a footprint | not the Site's: read where the district's walks stop (R3) |

## 6. Checks (the 42 `site.*` rows; `checks::CHECKS`)

Forms:
- **C** runs on the producing node's output: one check node per check and producer, reading its fact.
- **L** runs on one element against its neighbours or keep-outs.
- **W** runs on the whole section.
- **P** runs at page assembly.

Tiers are the table's.

**Page-precision geometry** (b5's rulings). The Python checks its in-memory tables. The Rust checks the rows on the
output lattice, and inputs as their pages write them. So two checks widen the Python's tolerance by the rounding's own
bound, which comes from its source and adds no new number:
- `no_overlap_owners`: by each part's lattice bound (`checks::owners::lattice_slack`). That bound is half a step on the
  centre, half of half a step on each side of the size, and, for each angle off zero, the corner radius times half a
  milli-degree.
- `plate_cuts_roads`: by half the step of DistrictPlan's 2-place rects (`r1`, `district_plan.py:6865`).

Two rows assert their Python condition on the held block:
- `yard_no_place` holds the held yard to the setback.
- `ramp_fallback_warn` holds that the ramp is Below's.

| Form | Rows |
|---|---|
| C | frame: `road_t_room`, `north_promenade`, `heads_door_face`; district_block: `yard_clear_east_leg`, `yard_on_plate`, `boulevard_end`, `yard_no_place`, `daero_centre`; opening (ramp): `ramp_fallback_warn` (passes: Below gives the ramp), `ramp_orientation`, `ramp_carriageway`; plate: `plate_cuts_roads`; head: `heads_on_site`; exit: `exit_route_plaza`, `exit_route_tower`; frames: `kerbs`; path fills: `path_widths`; footpath: `links_built`; approach: `goods_lift_door_approach` |
| L | frame: `road_leg_setback`, `road_west_curb`; ramp: `ramp_setback`; yard: `yard_clear_footings`, `yard_setback`, `yard_outside_disc`, `yard_clear_development`, `yard_beside_ramp`; every placer: `no_overlap_owners` (blocking: each part's plan hull against the owners' outlines, as the Python), `within_bounds`, `piece_reach` |
| W | `over_footings`, `underside_height`, `no_holes` (blocking), `cut_closed_below` (blocking), `walk_reach` (blocking: the flood over paving) |
| P | `chunk_parts`, `part_count`, `tables_fresh` (blocking: the written page decodes to the elements' rows, seoul-core's round trip) |
| retired | `ramp_last_leg`, `ramp_axis_leg`, `extension_reach`, `no_galleries_note` |

## 7. The page oracle (`seoul_site::oracle`)

- **The held page.** `tests/fixtures/stage_a/seoul_plan_site.luau.txt` is the Python's last Site page at commit
  `5f404cdc9`, byte for byte (its README gives the command). Stage A's parity tests read it (`oracle::stage_a_section`,
  `PageOracle::load`) and the held inputs (`site.district_block.main`) read it (`oracle::stage_a_texts`), so a run never
  reads what it wrote. Decoding is `seoul_core::decode::read_section`.
- Each part is keyed by `OracleKey` (sourceId, component, placement, model family) with its `OracleRow` (shape,
  centre, size, angles, finish, flags) on the page's lattice. The held page holds 6,161 parts under 114
  keys, 14 families and 379 pieces, with `Lowest` -0.56.
- A package selects its keys (for example `select(|k| k.component == "plaza_kerb")`, or a path's placement) and
  calls `compare(page, built)`. That is a multiset diff (`missing`, `extra`), since neither page order nor chunk
  numbers carry over.
- `pieces()` gives the Pieces in page order; `after(key)` gives `District` and the rest.
- The diff report (`diff`, `diff::stage_b`; `site_plan` writes it under `tools/rs/seoul-site/out/`) compares the built
  page with the committed one per element and names each move's cause (the Stage B footprints, the promenade line, the
  grove reshuffle, the entrance courts, the ground's east edges).

## 8. Work packages

- Every package works in disjoint files and meets `tools/rs/README.md` "Quality bar".
- It uses names from `names`, adds its values to its own Python file's `consts` module, and fills the builds it owns.
- Each package's tests compare against the page oracle and invariants, with no section build and no gate.
- In the Waves column, A1 packages start from the skeleton at once. A2 packages start their code at once; their
  oracle tests join when A1's facts land.
- Stage B packages read b6's Towers facts (`inputs::towers_facts`).

| Pkg | Wave | Files | Interface | Oracle |
|---|---|---|---|---|
| S1 inputs | A1 | `inputs/{district,district_block,openings,archive}.rs` (+ submodules) | the four layer-1 facts | page: DistrictPlan values; PlateCuts and District as written; Below's four openings; inv: `bounds` + `reach` = the plates' east edge |
| S2 footprint (A) | A1 | `primaries/footprint.rs`, `primaries/footprint/{raft,hull,cut}.rs` | `footprint(&PlacedForm, &Archive, &Frames) -> Footprint` (with `convex_parts`) | page: bounding rects = PlateCuts[1..3]; inv: CCW, simple, outside the drum line |
| S3 primaries | A1 | `primaries/{drum,columns,opening,head,frame,plate}.rs` (+ `frame/{east,north,roads,doors}.rs`) | the layer-2 facts and keep-outs | page: GROUND.plates' east rows (the `g_plate_east` rule); Head boxes from the Service rows; inv: the north line's gap = SETBACK; S2's footprints when landed |
| S4 plaza, entry, lawn | A2 | `fills/{plaza,entry,lawn}.rs` (+ submodules) | `plaza(course, ..)`, `entry(part, ..)`, `lawn(..)` | page keys `plaza_*`, `drum_foot`, `column_collar`, `entry_*`, `lawn` |
| S5 walks and paths | A2 | `fills/{forecourt,exit,walk,face_kerb,footpath}.rs` | the fills; `PathLine`s | page keys `path` by placement (forecourt1/2, towerN_walk/corner, south, north, promenade*, link*, tower_link*, yard_needle), `path_pad`, `tower_kerb`, `exit_paving` |
| S6 yard, heads, pieces | A2 | `fills/{yard,service_head,frames,approach}.rs`, `pieces/*.rs` | the fills and the three piece nodes | page keys `yard*`, `service_head`, `kerb`, `approach`, the Door models, Lights, Gates, Signs; Pieces in order (379) |
| S8 assembly, checks, diff | A3 | `section.rs`, `checks/*.rs`, `diff.rs` | the page writer (FILL_ORDER chunks, extras), the 38 live checks, the per-element diff report | page: whole-page parity at page precision (every key `compare` equal); inv: the negative cases built in the tests |
| S7 Stage B footprints, apron | B1 | `primaries/footprint/facades.rs`, `fills/apron.rs` (+ `apron/sweep.rs`), `inputs/towers_facts.rs` | the facts' footprint with the same cut; `site.apron.<T>` | diff report: every moved element listed |
| S9 entrance courts, 12-wide walks | B2 | `fills/entrance_court.rs` (+ `entrance_court/{axis,edge,furnish}.rs`), `consts/court.rs` | rust-facades 8 item 8: a court `COURT_W` wide (30) and `COURT_D` deep with benches and planters on each tower's street door axis, joined to the tower's walk (`D_WALK`, 12) | `tests/courts.rs`: clear of every keep-out, joined to its walk |
| S10 ground east | B2 | `primaries/frame/east.rs`, `fills/lawn/ground.rs` | `g_plate_east`'s rule on the new footprints gives the run east (`frame.east`); `own_ground` is that run less DistrictPlan's (`District.plates_east`), laid by the Site in P:Charcoal Concrete (the lawn on it) from the plate's underside to its top | `tests/ground_east.rs`: the run follows NEEDLE's fin, the Site's ground and DistrictPlan's tile it with no gap, the plate clears every grade part |

**The apron** (`site.apron.<T>`, S7): the hull (`Footprint::hull_parts`) less the tower's grade parts and the hall, each
grown by a joint, cut in the tower's own axes (the bearing of its largest part's longest side) into exact rects and flat
right wedges under the slanted sides (`apron::sweep`), as plaza slabs (`F:P:Stone`). Every point inside the hull is the
tower's or the apron's. Stage A's footprints have no band, so the apron lays nothing there.

- **Order:** Stage B (S7, S9, S10) builds on Stage A (S1 to S6, S8), whose whole-page parity its tests keep.
- **Shared files:**
  - S1 to S6 each edit only their own modules and their Python file's `consts`. `consts/base.rs` (D) is complete and
    read-only.
  - A new Kit or page key goes to b5.
  - Dependencies are declared in the skeleton (poly, planar, pyrandom, kit, datum).

## 9. Open items

- Python Below's NE stair pin (rust-facades 8 item 9) is planned on the old footprints. b2 moves it when the Site
  regenerates; until then the Site reads Below's committed openings as they are. The committed Site page predates
  Below's move: its NE stair head stands on an opening 2 west and 1 south of Below's (1857, 11.583, 1888, 33.583
  against 1859, 12.583, 1890, 34.583; the door span 1 lower). Stage A builds on Below's, and every row that opening
  places or cuts moves by (+2, +1) against the page: S8's diff lists them as input-caused (b5).
- `inputs::towers_facts` refuses any `SCHEMA` but 3 and any field it does not name, so a b6 schema change fails loudly.
- In Stage B, `site.road_leg_setback`, `site.yard_setback` and `site.ramp_setback` may warn against the new footprints
  while the District block is held. They are warnings: b5 reports them; nothing moves.
