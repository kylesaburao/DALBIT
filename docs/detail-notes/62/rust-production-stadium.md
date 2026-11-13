# The Rust Production and Stadium: element design (brief 62 order item 3)

b5's design for `seoul-production` and `seoul-stadium` (with the shared pieces they need in `seoul-core`,
`seoul-towerkit`, `poly` and a Roof follow-up), the brief implementers work from. It is a planning document: it
authorizes no change by itself; each package below is started by b5's brief. Handoff workflow: not offered; assessed
unnecessary (each package is briefed fresh by b5 from this file, and `docs/builders/b5-rust-seoul.md` is the project's
continuation record).

**Sources** (`S` = `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad`;
scratchpad files are ephemeral, so the figures this design needs are copied here):
- The Python, pinned read-only at `S/b5n/ref-ps` (main ac3f6854b), paths `studio/context/`; `file:line` refs below are
  there. The Python is frozen (`docs/ops/rules.md`, db306349e): it is read, never run or extended.
- Surveys: `S/b5n/survey-PR.md` (Production), `survey-SA.md` (Stadium core), `survey-SB.md` (wall), `survey-SC.md`
  (forks), cited "PR n", "SA n", "SB n", "SC n" by section.
- `docs/detail-notes/62/rust-roof.md` (the model and the Roof facts read here), `docs/detail-notes/64/rust-facades.md`
  section 9 (b6's view of the stadium keep-outs), `docs/builders/b5-rust-seoul.md` intents 5, 7, 8, 9 and 11, the tier
  table `tools/rs/checks/tables/seoul.tiers`, `docs/detail-notes/45-precomputed-shows/README.md` "Stage and fixture
  changes".

## 1. Purpose and acceptance

- Rewrite Production (24 modules, 8,207 lines) and Stadium (46 modules with the fork rules, 16,375 lines) as
  fingerprinted graph elements: keep-outs first, fills placed by construction, no fix-up loops, checks local and cached
  (`docs/ops/rules.md` "Construction architecture").
- Acceptance (brief 62 item 3), per section: zero blocking FAILs; the per-element diff report against the Python pages
  (added, removed, moved over 0.1 stud), reviewed by the director; a Play look in a test place built from the Rust pages.
  Python `sourceId`s are kept so the diff lines up.
- **Plus the show bytes** (section 2, S1): the blocking check `core.show-data-identical` compares every show output byte
  for byte with the committed pages at the baseline sha named in each package brief (section 11, first item).
- Named cases, each shown in the diff report: the 28 door leaves and their gate points (intent 11); the tie's end
  landings (intent 5, Q4); the lowered portal (intent 9); the black-glass panes once the trial gives the finish
  (intent 7); the stadium-envelope keep-outs that b6's `towers.clear-stadium-envelope` reads (intent 8).
- **Oracles** (the Python is frozen and its Seoul suites are deleted after towerfix2's turn, so no oracle runs Python):
  the committed SeoulPlan and SeoulShowPlan pages at the baseline sha, read through
  `luaupage` or `seoul-core`'s page reader; an existing committed fixture, named by path; or an invariant. Pages hold
  `round(v, 3)` (`seoul_plan_luau.py:98-109`), so page parity means equal after `seoul_core::pyround` to 3 places;
  values on no page (pier kinds, Arch radii, lattice pairs, socket starts) are tested by invariants and by the page rows
  they produce.

## 2. Decisions

| # | Decision (decided) | Where it lands |
|---|---|---|
| S1 | **Show data is byte-identical** (the director, 2026-11-11): SeoulShowPlan.Production with ArchDomains, Show.Runs, RingGaps, the built-rig contract attributes, Stadium `interfaces`, `entrances`, StageRecord and DrumRecord model order, TaskLight, the DjFront parents, the strips' ShowDomain/ShowSample and sample counts. The Rust keeps the Python's model and row order wherever it feeds those bytes; a blocking check compares them byte for byte; any deliberate move goes through the movement-data procedure and to the director first. Where a by-construction rule would move one of them, the design keeps the bytes (DoorLeaf models numbered after every existing model) and lists the risk in section 11 | show-bound routines (6.1), page assembly, `core.show-data-identical` |
| S2 | **Doors are Rust only** (intent 11; the director, 2026-11-11): b5 confirms the contract with b3 at ST4's brief. Kit.StadiumDoors and SeoulNames.StadiumDoors are on `b3-65-doors` (a55ddbc3e), not main; ST4's leaves read them once that lands. The doors runtime (Luau) stays b3's: ST4 emits only the 28 DoorLeaf models in b3's contract, and b3's runtime lands against them unchanged | ST4, W0 schema, LU |
| S3 | **The skeleton** lands right behind the Roof train; packages start on its branch before it lands, then rebase (the director, 2026-11-11) | 9 |
| S4 | **Black-glass transparency** comes from a test-place trial, asked for when the panes exist (the director, 2026-11-11) | ST8, ST14 |
| S5 | **The lowered rig columns** (intent 9) are on b3's `b3-needle-roof` branches (b1537fc32: `portal_top`, `_lowered_column`, `_lowered_beam`, `_floor`; d33ad47a9: column 003's `Cap`), not main: PR2 holds on that landing and takes its oracle from it (the director, 2026-11-11) | PR2 |
| S6 | `production.spines-outside-towers` belongs with b6's Towers checks (seoul-facades); the Towers' `bearer` is built on uncut stone so forks and tower cuts form no cycle (the director, 2026-11-11; b6 told) | 7, 5 |
| I5 | The bronze tie's end landings as the Python builds them today: all six runs straight, no re-aims (intent 5; Q4, main e8985333d) | ST12 |
| I7 | Black glass in every fork cell (z 67 to 110) and behind the louvres (z 30 to 55); a new Palette entry; the doors take the same glass (intent 7) | ST8, ST14, ST4 |
| I8 | No tower element enters the stadium: the drum wall and the rig clearance are keep-outs reserved by Stadium and Production primaries before any tower element; the roof-seat bearer and shoe and the terrace-band collar eaves are exempt (intent 8) | 4 |
| R1 | No fin holes; each tower keeps its own visual language (`rust-roof.md` decisions 1 and the standing rule) | wall cap, glass |

## 3. Crates and fact types

Section crates never depend on each other (`rust-roof.md` section 3); they read each other's facts as graph inputs.

| Crate | Holds (new) | Depends on |
|---|---|---|
| `seoul-core` | the fact types of 3.1; the moved constants and line functions of 3.2; the cross-section keep-out classes (section 4); the Models-row CFrame attribute and pivot (W0) | shared crates, `datum` |
| `seoul-towerkit` | `towerface`: `TowerFace` over `TowerStoneSpec` and `PlacedForm` (`outlines_at(z)` with cuts=False, `shaft_at(z)`, the upright and level facets per z-band), the one seam SB and SC share (`seoul_stadium_wall_forks_faces.py:70-140`) | seoul-core, geom, poly |
| `poly` | `ring` (`ring_trapezoids`, `chord_ring`, `chord_segment_box`, `seoul_stadium_geom.py:487-536`); `plate` (exact strip decomposition for `seoul_towers_layout.plate`) | geom |
| `seoul-production` | `names`, `compounds`, `risers`, `portal`/`envelope` (lowered), `rig` (rings, cross, PA, rams, hangers), `show` (spots, monitors, emitters, lasers, laserrows, fixturelist), `fixtures`, `lines` (ring lines, strips, posts), `client`, `checks` | core, keepout |
| `seoul-stadium` | `names`, `parts`, `plan` (spans, arch, openings, grid, joints geometry, screens, drum plan, omitted, keep-outs), `drum`, `floor`, `entrances` (with `leaves`), `lobby`, `stage`, `djgear`, `djsets`, `interfaces`, `wall`, `joint`, `innerwall`, `forks`, `show`, `section`, `checks` | core, towerkit, keepout |

### 3.1 Fact types in `seoul-core::facts` (wave 0)

| Type | Fields (short) | Producer -> readers |
|---|---|---|
| `MouthPlan` ext | per end: `role` (Plate, Meet), `face: Vec3` (end plate's outer face, or the level wedge's leg midpoint at a Meet end, `geom.py:184`), `spring_from`/`spring_to` (wedges' `f`), wedges' `u`/`f` | roof.mouth (RF) -> fork_beam, fork_bearings |
| `MouthTrim` | per mouth: rows by component (line, line fill, housings, beam, Soffit-lit strips) | roof.mouth (RF) -> fork shoes, knuckles, glass |
| `CompoundIndex`, `CompoundRow`, `RiserBox` | object -> compound with the shift; Compounds rows; `{Index, Id, SourceObjectId, C, S, Yaw}` | production -> Stadium openings, Below |
| `PortalTop` | `rig_top`, `return_top` | production.portal |
| `RigRing` (exists in peers) | id, inner_r, outer_r, z_min, z_max, centre, segments | production.ring -> anchors, Roof checks |
| `Hanger`, `PaHang`, `Spots`, `Detail`, `MonitorRow`, `SoundPoint`, `LaserSets`, `FixtureRow`, `LedRun`, `ArchDomain`, `ShowRun`, `Anchors` | the Python tables' fields, in Python order | production show nodes -> client page |
| `Span`, `Arch`, `Region`, `Screen`, `PierTable{Pier{bearing, kind, exit, gallery, tower, foot}}`, `DrumPlan`, `Openings` | `seoul_stadium_drum.py:336-449`, `wall_grid.py:94-123`, `seoul_stadium.py:475` | stadium plan -> drum, wall, floor, entrances, forks |
| `Spec`, `Stack`, `EntranceRecord`, `HeadSpec`, `DoorLeaf{entrance, side, track, open_pivot, closed_pivot}` | `entrances.py:301,409,709` | entrances -> inner wall, floor, Production spots |
| `Interfaces`, `StageFacts`, `DjSets` | every `interfaces` key (`SeoulPlanStadium.luau:9806`); open run, stepOffYaw; stands, bearings, approach | stage, djsets -> Production |
| `JointQuad`, `FaceCut`, `ForkBearings`, `ForkClearances` (exists) | `joint_block.py:230`; `forks.py:281`; `forks.py:232` | stadium -> Towers (b6), SB, Roof checks |
| `StripFact` | (role, run, key (place, z, sub), box) | wall and fork nodes -> show runs |

### 3.2 Constants that move to `seoul-core::consts` (wave 0; one owner each, readers re-export)

- From `seoul-towers`: `joint_line`, `joint_line_apothem`, `pier_r`, and the `drum_line` helpers (`ray_hits`, `clearance`,
  `offset`, `angle_of`, `archive_dir`, `outer_line`) as frame-taking functions (`consts::wall`, `consts::drum`).
- From `seoul-roof` (branch p10): `JOINT_REVEAL`, `CORE_INSET`, `LIGHT_PITCH`, `LINE_LIGHT_KIND/FACE`, `NO_COLOUR`
  (`seoul_roof_edges.py:92-125`); `PIECE_MAX_OF_PITCH`, `RAISED_LIP` (`seoul_roof_skin.py:110,120`).
- `wall_dims` rest (`seoul_stadium_wall_dims.py:52-164`: PIER_W/D, PIER_SHOE_MARGIN, PIER_MIN_RISE, LOUVRE_*, beam
  sizes, BRANCH_*, SHOE_HALF_ALONG, BASE_HALF_ALONG, `base_r`, `louvre_r`, `ring_beam_r/z`, `joint_beam_r`).
- The show-run names (`seoul_show_runs.py:104-150,193`: roles, WALL_LINE_RUNS, STADIUM_RUN_ID, `stadium_domain`), the
  line contract (`wall_lines.py:73-88`), TowerWhite, LIT and STRIP (`seoul_towers_frame_values.py:23-66`).
- `plate`'s callers' writer helpers: Sink's chunk name `"%s_%d"` and the per-sink HouseIds serial
  (`seoul_towerkit_sink.py:42,90`) as a `seoul-core::rows` helper.
- Production's names (`seoul_production.py:44-240`), Stadium dims rest, and the floor, entrances, stage, djgear, lobby,
  innerwall and forks constants (SA 2, SB 2, SC 2), each read from its Python line. ECLIPSE_WORK_GAP and
  ECLIPSE_COUNTER_Z (`djgear.py:106-107`) are read through `kit` (`Kit.ClubLife.Gear.WorkGap`, `Plan.COUNTER_Z`) and
  asserted equal to the Python's copies.
- Dead, not ported: Production's `seats`, `trim`, `level_spine`, `truss_envelope`, `gusset_parts`; Stadium's
  provisional joint and `HeadsMissing` (`seoul_stadium.py:214-227,252,374,462,584-632`), `faces.today`,
  `facade_trim`, `line_runs.tower_roles/add/checks`, `joints._check_tower`.

## 4. Keep-out classes

One clearance each; a consumer's own setback is a named constant of the consumer, applied in its rule. Classes read
across sections live in `seoul-core`'s table; the rest in each crate's `names`.

| Class | Reserved by | Solid | Clearance (value, source) | Must clear it |
|---|---|---|---|---|
| `stadium-drum-wall` (core) | `stadium.drum_wall.main` | convex prisms on the drum line, street to the roof's top skin (form: Q2; line: Q9) | COPLANAR_SET 0.02 (Kit.Detail) | every Towers element but the roof-seat classes |
| `stadium-rig-clearance` (core) | `production.rig_envelope.<id>` (lowered), `production.fixture.<key>`, `production.sensor.<id>` | envelope boxes; fixture part boxes | FIXTURE_CLEAR 10 (`seoul_roof_dims.py:109`) | every Towers element; a housed column over its housed height exempt |
| `stadium-rig-ring` (core; Q1) | `production.ring.<id>` | ring band pieces, Segments per ring | RING_CLEAR 20 (`seoul_roof_dims.py:108`) | every Towers element |
| `joint-block` (core) | `stadium.joint.<T>` | block pieces and the opening quad prism (0 to DRUM_TOP) | COPLANAR_SET | every Stadium element; Towers' collar subtracts the quad |
| `ring-band` (core) | `stadium.joint_band.<T>` | collar band strips, z 27 to 30 | COPLANAR_SET | Towers stone (Q11) |
| `fork` (core) | fork foot, shoe, branches, node, tie, glass | as built | JOINT_TOL contact | Towers elements (`stadium.forks_vs_towers`), later glass cells |
| `mouth-trim` (core) | `roof.mouth.<AB>` (RF) | line, line fills, housings (additive: the same solids stay `structure` for the Roof's fills) | LINE_REVEAL 0.02 (`forks.py:170`) | fork shoes, top knuckles, glass |
| `line-front` (core) | `roof.mouth.<AB>` (RF) | each Soffit-lit strip's bottom face | FRONT_DEPTH 20 (`forks.py:176`), swept down | fork top rows, glass (Q5 d) |
| `bearer` (core, b6's) | Towers' SKY GATE tip bearer and knee brace, on uncut stone (S6) | as built | COPLANAR_SET | fork branches (give gaps), glass |
| `compound-floor` | `production.compound_floor.<n>` | cabinets with CAB_BASE's reveal, base plates, tray foot, fence feet (each keep-out's kind in the layout) | contact | risers (clear of cabinets and base plates; a riser well reaches 0.13 to 0.33 into one or two fence-post feet, as the Python builds it: the riser stands against the fence's inner face and the 1.0 foot is wider than the rail; PR1's test pins each), well guards |
| `ring-mount` | `production.fixture.<key>` (ring-hung) | part boxes | LIT_CLEAR 0.2 (`rig.py:193`) | `ring_lines.<ring>` |
| `pa-carrier` | `production.pa.<n>` | carrier box | STRIP_BREAK_CLEAR 0.2 (`strips.py:59`) | `strips.<run>` |
| `opening` | `stadium.openings.main` | risers, wells, arrival, deck pieces, lobby and seam cuts | contact | floor, drum, inner wall |
| `opening-span` | `stadium.spans.main` | strip or joint wedge to the span head | contact | every wall, drum and entrance element (`stadium.opening_span_head`) |
| `well-head`, `well-lane` | `stadium.well_head.<n>` | well rect grown; lane | head_reach (`floor.py:654`); LANE_W 3.6 (`floor.py:107`) | inlays, inner wall, inner piers |
| `deck-opening`, `stair-guard` | `stadium.stage.main` | stair pieces grown | TRIM_W (`stage.py:119`); TRIM_W + SHOE_D | deck, dj walk |
| `lobby-panel` | `stadium.entrance.Arrival` | the panel | REVEAL (Kit.LiftHall) | lobby ceiling slats and backing |
| `joint-lane` | `stadium.screens.main` | joint arc pieces, walk band | contact | everything in a joint arc (`stadium.joint_arc_clear`) |
| `wall-pier` | `stadium.wall_grid.main` (strips), `stadium.wall_pier.<n>` (solids) | as built | contact | drum base, foot band, screens, band, louvres, panes, fork knuckles |
| `wall-ring-cap` | `stadium.wall_ring.k<k>` | ring beam with its cap (to cap top + CAP_TOP 0.8) | contact | fork knuckles and plates (plates bear on it) |
| `wall-structure` | joint beams, arch beam, fork saddles | as built | contact | louvres, panes, band |
| `louvre` | `stadium.wall_louvre.k<k>` | blades and edge strips | COPLANAR_SET | panes |
| `fork-light` | `fork_foot` (housing), `fork_lines` (strips) | as built | LINE_REVEAL | tie, glass |

Keep-outs are convex (`geom::Solid`); where a clearance is applied by building the solid already offset, the keep-out
carries that named clearance (P8's precedent).

## 5. The element graph, in layer order

Node ids `seoul.<section>.<kind>.<key>`; `<T>` a TowerKey, `<AB>` a mouth, `k<k:03>` a drum facet (120), singletons
`.main`, lists `.all`. Outputs are `ElementOut<F>` (rows, keep-outs, facts). Within a layer, nodes depend on each other
in the order listed.

| Layer | Node ids | Inputs | Outputs (keep-outs; facts) | n |
|---|---|---|---|---|
| 1 | `roof.trusses.main`, `roof.band.main` (moved up from Roof layer 2; they read only the archive and DRUM_TOP) | archive chords | Truss, RoofBand, RoofHeights | 2 |
| 1 | `production.compound_index.main`, `.compound_floor.<n>`, `.riser.<n>`, `.risers.all` | archive, COMPOUND_SHIFT_Y | CompoundIndex; `compound-floor`; RiserBox | 1+8+8+1 |
| 1 | `production.rig_envelope.<id>`, `.rig_envelopes.all`, `.portal.<id>` | archive portal, trusses, DRUM_TOP | lowered envelopes (`stadium-rig-clearance`); Footings/Columns/Beams rows | 13+1+13 |
| 1 | `production.ring.<id>`, `.cross.main`, `.pa.<n>` | archive rings and PA, Kit Ripple.Travel | rows; `stadium-rig-ring`, `pa-carrier`; RigRing, PaHang | 5+1+10 |
| 1 | `stadium.joints.all` (exists), `.spans.main`, `.screens.main`, `.wall_grid.main`, `.omitted.main`, `.drum_plan.main`, `.openings.main`, `.entrance_specs.main` | dims, joints, risers.all, Below `Heads` and Towers `Lobby` (peers), archive | Span, Arch, Region; Screen (`joint-lane`); PierTable (`wall-pier` strips); DrumPlan; Openings (`opening`, `opening-span`); omitted; Specs, stacks, the `entrances` table | 8 |
| Roof 2 | (`rust-roof.md` section 5) `roof.shell.main`, `roof.spine_curve.<T>`, `roof.mouth.<AB>` with RF's ends and trim | | MouthPlan ext, MouthTrim (`mouth-trim`, `line-front`) | |
| 2 | `stadium.drum_wall.main` | drum line, shell | `stadium-drum-wall` | 1 |
| 2 | `stadium.fork_beam.<AB>`, `.fork_bearings.all` | MouthPlan ext, pier bearings | Beam; ForkBearings | 3+1 |
| 2 | `stadium.joint.<T>`, `.joint_band.<T>` | stone_spec, form (towerface), joints, grid fronts, arch face | rows `JointBlock<key>_<n>`, BandStrip facts; `joint-block`, `ring-band`; JointQuad -> Towers | 3+3 |
| 2 | `stadium.wall_ring.k<k>`, `.wall_pier.<n:03>`, `.wall_joint_beam.<n>`, `.wall_arch.k<k>`, `.wall_fork_saddle.<n:03>` | grid, bearings, arch, towerface, rig envelopes | rows; `wall-ring-cap`, `wall-pier`, `wall-structure`; RING_LINE, ARCH_LINE, BAND wrap strip facts | 120+55+3+~30+2 |
| 2 | `stadium.well_head.<n>`, `.riser_trim.<n>`, `.stage.main`, `.dj_sets.main`, `.interfaces.main` | openings, archive, Kit | rows; `well-head`, `well-lane`, `deck-opening`, `stair-guard`; DjSets, StageFacts, Interfaces | 4+8+1+1+1 |
| 2 | `production.hangers.main` | spine curves, rings | Rig.Hangers with Saddles rows | 1 |
| 3 | `production.spots.main`, `.detail.main`, `.monitors.main`, `.sound.main`, `.laser_sets.main`, `.fixture_rows.main` | interfaces, entrances, openings (wells), compounds, rings, PA | Spots, Detail, Monitors, SoundPoints, LaserSets, Fixtures (BindingKeys), LedRuns, Production ArchDomains | 6 |
| 3 | `production.fixture.<BindingKey>`, `.sensor.<id>` | fixture row, mount surface | `Rig/<group>/<BindingKey>` rows; `ring-mount`, `stadium-rig-clearance` | 344+36 |
| 3 | `stadium.fork_lattice.<AB>`, `.fork_foot.<n:03>`, `.fork_shoe.<k:03>`, `.fork_tie_land.<AB>`, `.fork_face_cuts.all`, `.fork_branches.<AB>`, `.fork_node.<k:03>`, `.fork_tie.<AB>`, `.fork_lines.<AB>.<Ccw\|Cw>` | beam, wall dims, ring cap and pier keep-outs, mouth trim, towerface, `bearer` | rows; `fork`, `fork-light`; numbering facts, Landing, FaceCut -> Towers, strip facts | 3+45+45+3+1+3+42+3+6 |
| 4 fill | `stadium.drum_bay.k<k>`, `.end_screen.<n>`, `.column.<id>`, `.wall_base.k<k>`, `.wall_base_core.<j>` | drum plan, keep-outs | rows (Drum/Concourse01-06), BASE_GROOVE strip facts | 120+3+2+120+~60 |
| 4 | `stadium.floor_audience.s<k>`, `.floor_ring.k<k>`, `.floor_runner.main`, `.floor_inlay.<bands\|joints\|lines\|slot>` | openings, well heads, trims, runner | rows (Floor01-06) | 6+120+1+4 |
| 4 | `stadium.entrance.<Key>`, `.lobby_ceiling.main`, `.dj_set.<n>` | specs, stage, Kit | rows; DoorLeaf models in 7 entrances; `lobby-panel` | 16+1+2 |
| 4 | `stadium.wall_louvre.k<k>`, `.wall_band.k<k>`, `.wall_pane.k<k>` | grid, beams, screens, keep-outs | rows; `louvre`; LOUVRE_EDGE, BAND strip facts | 120+120+~84 or 120 |
| 4 | `stadium.innerwall_piers.main`, `.innerwall.s<n>`, `.inner_pier.<n:03>` | specs, openings, well heads | standing set; rows; INNER_PIER strip facts | 1+6+30 |
| 4 | `stadium.fork_glass.<AB>.<cell>` | lattice, tie, every fork and Roof mouth keep-out, `bearer` | panes and beads; `fork` | 162 |
| 4 | `production.compound.<n>`, `.laser_post.<n>`, `.ring_lines.<ring>`, `.strips.<run>` | compound data, riser, floor; sets; ring, `ring-mount`, `pa-carrier` tiles | rows | 8+20+5+30 |
| 5 show | `stadium.wall_line.<role>.<n>`, `.fork_runs.main`, `production.anchors.main` | strip facts; rings, cross, hangers, spots | run models with ShowDomain/ShowSample, ArchDomains rows, Show.Runs; Anchors (RingGaps) | 37+1+1 |
| 6 check | `stadium.check.<id>.<element>`, `production.check.<id>.<element>`, `.check.<id>.main` | outputs, peers | outcomes | per element |
| P | pages `Stadium`, `Production`, `SeoulShowPlan.Production` | all; Towers' ArchDomains (peer) | pages in the Python's model and row order | - |

About 1,900 nodes plus tiles and checks. Every `stadium-*` producer (layers 1 to 3) runs before any Towers element.

**Disagreements resolved:**
- **One drum-wall owner:** `stadium.drum_wall.main` (SA's id; SB's `wall_envelope.main` is the same node).
- **One fork-bearing owner:** `stadium.fork_bearings.all`, in `forks::bearings` (SC's kernel `covers`/`under`,
  `geom.py:206-222`), reading only the mouth ends' faces and axis: the light fact that breaks SB's and SC's cycle (the
  Python runs the whole fork layout for it, `wall_beams.py:76-79`).
- **One screens owner:** `stadium.screens.main` (SB's `joints.screens`), read by the drum plan and the louvres.
- **The faces seam:** `seoul-towerkit::towerface`, read by the ring cap, the joint blocks and the tie land.
- **SA before SB before SA:** spans and Arch, then the grid, then the drum plan (it reads the grid,
  `seoul_stadium_drum.py:454`), then SB's base and inner wall; all inside layer 1 to 4 as listed.
- **Risers before openings, interfaces before spots:** Production's risers read the archive only
  (`seoul_production_risers.py:118`), so there is no cycle.
- **The wall's members are `wall-structure`,** not Roof's `structure`. The mouth's rows all stay `structure` (the
  Roof's ribs, skin and deck clear them as today); RF also reserves the trim as `mouth-trim` and names in `MouthTrim`
  which `structure` entries are the beam, so the forks apply BEAM_KEEP 0.011 to the beam and LINE_REVEAL to the trim.
- **The fork feet clear SB's real keep-outs** (`wall-ring-cap`, `wall-pier`), not the Python's own stand-in boxes
  (`knuckle.py:409`); socket starts may move against the Python (not show data; shown in the diff).
- **No cycle between the Roof's heights and the envelopes:** the portal's tops come from the trusses and the drum's
  top alone (`seoul_core::consts::roof_line`, the shell-free deck line the Roof's `band.rs` reads too), so PR2 reads
  `roof.trusses.main` only.
- **Page model order:** assembly emits the Python's order (floor, drum with SB's base, entrances with SB's inner wall,
  lobby, stage, wall, forks and fork runs; Production compounds, frame, rams, posts, fixtures, ring lines, strips),
  chunked as the Python chunks, with the DoorLeaf models numbered after every existing model (S1).

## 6. Fix-up loops, iterative routines and give-ups -> rules

### 6.1 Show-bound: kept operation for operation (S1)

Their outputs reach show bytes, so they keep the Python's method; none places and then moves a piece.

| Routine | Feeds | Rule kept |
|---|---|---|
| `_segments` (`rigtable.py:61`) | ring Segments -> LED sample counts | least n from 3 with sag <= RingSag |
| `_over_band` (`spines.py:208`), 60 bisections | Rig.Hangers -> RingGaps | the bisection |
| `_hang` (`seoul_production.py:631`) | ring unit z | floor to 1e-3 |
| `lowest_on_grid` (`emitters.py:135`) | Centre Low, Edge Tilt | the grid walk |
| monitors `_first_clear`, `place` (`monitors.py:92,128`) | Spots.Floor.Exclusions, Edge posts | half-side steps then bisection to 1e-3 |
| `wall_offset` (`lasers.py:136`), rams `SIDES` (`rams.py:152`) | laser yaw; ram side | free-sector and candidate rules |
| inner wall `_cut_end` CUT_HALVINGS 40, `_off_vertex` (`innerwall.py:156-180`) | the standing inner-pier set -> inner_pier_line counts | the bisection |
| fork give `_reach` 60 halvings (`give.py:76`); MIN_LEG drops; `runs.samples` mirroring (`fork_runs.py:87`) | fork strip pieces -> fork_line sample counts | as the Python, with the sample index emitted with each strip |

### 6.2 By construction

| # | Python | Rust rule |
|---|---|---|
| P1 | portal tops (b1537fc32, d33ad47a9) | rig_top is a datum ceiling (roof dims, shell-free): every portal element placed under it; column 003 under return_top with no cap plate |
| P2 | `underside_rows` reads every fixture part written before it (`rig.py:845`, `rows.py:98`) | fixtures reserve `ring-mount`; ring lines cut free runs against its tiles |
| P3 | `strip_runs` breaks at PA carriers (`strips.py:158`) | `pa-carrier` keep-out |
| P4 | `_riser_across`, `_plate_floor` reach into the compounds module (`risers.py:33-65`) | the candidate rule against `compound-floor` |
| P5 | rig beam 002's open span stands 1.267 to 1.997 off SKY GATE's skin in plan against BEAM_GAP 2, accepted in Python (the director, 2026-11-11) | an accepted entry, as in the Python (Q4, main e8985333d): the beam and the roof stay where the Python puts them, the 1.267 carried as accepted |
| W3 | `seoul_towers_layout.plate` band halving (joint block) | `poly::plate` exact strips (box plus at most 2 right wedges, as Roof C2) |
| G6 | ring cap `cut_spans`/`kept` against tower stone (`beams.py:363-410`) | a fill against keep-outs; which classes it cuts at is Q9 |
| L1, L3 | `land.contact` march and 20 bisections; `tie.meet` z fixed point (`land.py:84`, `tie.py:349`) | exact facet-plane hit on `TowerFace`'s z-bands; the facet kind is known |
| L2 | `land.aim` z settle (`land.py:141`) | a bracketed 1-D solve on the drum prism; assert upright and the bottom at SHOE_BAND_Z |
| L4, L4a | `face_shoe` push loop (`tie.py:434-444`); the straight-or-aim choice (`land.py:111`) | closed form square to the hit facet; the Python's straight-or-aim choice kept, all six runs straight today (Q4) |
| L5, L6 | `fit_end`/`_most`, `knuckle._fit` bisections through the whole-table `ends.apart` (`ends.py:69`) | exact first contact of a linear sweep against prepared solids (`keepout`); socket start = least s beyond every blocked interval |
| L7, L8, L9 | top knuckle candidates; `_slide` secant; `_axis_of` bisection | the literal candidate list (t, foot) as a fact; closed forms |
| L11 | shoe pieces' reveal at a bend (`ends.py:223`) | kept (one deterministic pass) |
| L12 | NEEDLE's tie plates rise to 81.54, over the fin stub's top at 81.058: a 0.48 bronze lip the Python accepted, because `seoul_stadium_wall_forks_land` caps the height at the face, not at the plate top (the director, 2026-11-11) | an accepted entry, as in the Python (Q4, main e8985333d): the plates land where the Python lands them, the 0.48 lip carried as accepted |

### 6.3 Give-ups and accepted figures

- Kept as named rules in the producing node, not emitted and counted: MIN_PIECE 0.002 m slivers (`drum.py:154`, wall
  `ray_box`, cap, band), STRIP_MIN strips (`floor.py:121`), inlay runs <= STEP (`floor.py:371`), slat runs under a slat
  width (`lobby.py:250`), louvre pieces under PIER_MIN_RISE and KIND_NONE piers (the user's item 43), the band's short
  piece NOTE, the tie's NOTE under 2 crossings (`forks.py:454`).
- Raises become blocking C assertions at source: `_cut`'s two lines (`drum.py:321`), a screen with no glass
  (`drum.py:749`), the joint block's and band's errors (`joint_block.py:149-238`, `joint_band.py:266`), every fork
  raise (SC 3 G1), the compounds' ladder and model-cap raises.
- **PA_ACCEPTED_CLEAR 2.6** (`seoul_production_checks.py:40`; the user, 2026-11-04, "Grow down, accept 2.6"): a named
  exemption on `production.ring-vs-pa-compounds`, not a keep-out (Q10).
- **COMPOUND_FIN_SHIFT 5.6** (`seoul_production.py:203`): a datum (Q10).
- No ACCEPT_* constant exists in either section (grep, all four surveys). Two accepted figures stay accepted entries,
  as in the Python (Q4, main e8985333d): beam 002's 1.267 against BEAM_GAP (P5) and NEEDLE's 0.48 tie-plate lip (L12).

## 7. Checks -> Rust form

Forms as in `rust-roof.md` section 7: **C** in the producing node; **L** element against neighbours or keep-outs;
**W** whole section; **P** page assembly. Tiers are the table's; PR's id-to-function matches are the survey's inference
(PR 4). Production: 88 ids (25 blocking, 38 warning, 25 retired); Stadium: 164 rows.

| Family (ids) | Tier | Form |
|---|---|---|
| production: spine-over-drum, megacolumn-vs-fins, ring-fixture-vs-avatar, riser-*, fixture-sector/-mount-*, added-laser-speaker, spot-*, centre-*, edge-*, monitor-*, ring-window-*, hanger-on-spine, ring-hung-from-every-spine, tower-white-*, ring-sag, gate-fit, ladder-pitch, ring-heights, laser-lens-min-z, fixture-mount-gap, led-strip-on-ring | as table | C in the producing node |
| production.ring-vs-pa-compounds (with the 2.6 exemption), pa-rams-travel (sampled every 0.25, as its row says), led-vs-carrier, strips-vs-fixtures | warning | L |
| production.built-id-once, archive-ids-in-meta, fixture-model-names, finish-known, model-part-cap, lights-dark, one-for-one, fixture-ids-*, led-domain-ids, show-run-* | as table | P (and C per strip run) |
| production.spines-outside-towers | blocking | b6's (S6): not emitted by Production |
| stadium: global_coplanar, global_interpenetrate, drum_coplanar, floor_*, entrances_*, stage_coplanar, stage_volume_overlap, lobby_ceiling_coplanar, wall_drum_* | blocking | L over `contacts(a, b)` through `spatial` (no module rebuild) |
| stadium.rig_megacolumn_clear | blocking | L: each Stadium element against `production.rig_envelopes.all` + MEGACOLUMN_MARGIN |
| stadium.opening_span_head, glazing_span_clear_height, floor_no_row_over_opening, floor_well_lanes, inner_wall_well_*, arrival_stair_lanes, wall_exit_clear_width, wall_exit_lane, joint_arc_clear, joint_*_lane, joint_block_clips, joint_block_offset, inner_pier_lanes | blocking | L against the reserving keep-outs (a clash is an assertion) |
| stadium.wall_piers_built, wall_fork_plate_bearing, end_screens_built, roof_fascia_whole, stage_set_models, stage_reveal_models, deck_openings_apart, dj_walk_*, portal_jamb_built, forks_branch_foot_shoe, tie_shoe_on_tower_face, head_opening_matches | blocking | C |
| stadium.line_runs_*, fork_runs_* (sample counts, strips, ids, domain rows, agreed set, venue, model names, no stray domain) | blocking | C in each run node; P for venue-wide uniqueness |
| stadium.forks_vs_towers, tie_vs_towers, tie_vs_roof, tie_row_penetration, tie_row_coplanar, tie_shoe_plate_off_stone | blocking | L (the last against the built Towers rows: Rust towerkit has cuts=False only) |
| stadium.well_walkable, below_stair_treads, lobby_floor_overlap | blocking | L against page peers (every section's rows; Below treads; Towers lobby) |
| stadium warnings (structural_lock, budgets, model caps, exit_angles, arch, lobby kit and spacing, stage equipment, forks_* fits, tie_* info) | warning | C, W or P as SA 4, SB 4, SC 4 |
| roof.wall-forks-beams, wall-shoes-beams, wall-shoes-lines | warning | L (Roof's P18 owns them) |
| roof.wall-forks-towers, roof.wall-forks-roof | warning | Q6 |

**New tier rows (wave 0; unlisted = blocking; Q12 confirms):** `stadium.door_gate_point` blocking (intent 11 (3): each
doored entrance's `entrances` gate point within `Kit.StadiumDoors.Radius` of its leaves' ClosedPivot centre, measured
in 3-D as the runtime does; today 6 to 7 studs against 40); `stadium.door_leaves` blocking (intent 11 (1), (2): 28
leaves, 4 per doored entrance, tag, attributes, Atomic, built pivot = OpenPivot); `core.show-data-identical` blocking
(S1); `production.portal-under-rig-top` blocking (intent 9: every column but 003 and beam 002 at or under rig_top;
column 003 at or under return_top and at or over deck + SHOE_MARGIN, as b1537fc32's
`tests/seoul_production_portal_test.py`). The glass rows wait for Q5 and Q6 ("No invented checks").

## 8. Peers and the inputs on no page

**Read through `seoul-core`'s page reader** (committed pages at the run's main sha, one peers node per section):

| Page | Keys read | Reader |
|---|---|---|
| Below | `Heads` (wells, arrival well, deck pieces, step-offs: `seoul_below.stadium_heads`, `seoul_below.py:155`); tread volumes | `stadium.openings.main`; `stadium.below_stair_treads` |
| Towers | `Lobby` per tower (s4's `design_lobby` outlines); ArchDomains (wall domains); Parts and Meta (classed by `peers::towers`) | openings (lobby cuts), `stadium.lobby_floor_overlap`; Production client; walk, fork and tie L checks |
| every section | Parts | `stadium.well_walkable` |

**On no page** (Rust nodes): `riser_boxes` -> `production.risers.all` (Stadium openings, Below); `rig_envelopes` ->
`production.rig_envelopes.all` (Roof, Towers); `spine_lines`, `dropped_ring_heads`, `fascia` -> Production facts;
`peer_openings`, `head_reach`, `head_specs`, `LANE_W` -> `stadium.openings.main` and consts; `fork_bearings` ->
`stadium.fork_bearings.all`; `face_cuts` -> `stadium.fork_face_cuts.all` (b6's stone); `opening` quad ->
`stadium.joint.<T>`'s JointQuad (b6's collar and lobby hall); `fork_clearances` -> `roof.forks.main` (exists in the
Roof design). `roof.peers.Production` can switch from page peers to the Production facts once PR3 and PR5 land.

## 9. Work packages

Every package: disjoint files, `S/crate-conventions.md`'s bar, typed APIs, names from the crate's `names`, its oracle and
invariants as tests, no section build and no gate. Fixtures from the committed pages make each package testable alone,
so packages in a wave run in parallel; the wave is the order a node joins the end-to-end run.

### Wave 0 (b5 lands it: the skeleton, right behind the Roof train, S3)

- Module stubs in both crates; every node kind's signature `fn build(inputs: &BuildInputs) -> Result<ElementOut<F>,
  BuildError>` returning `BuildError::Unported`, registered with section 5's id patterns.
- `seoul-core::facts` (3.1, with serde) including the Roof facts the forks need (MouthPlan ext, MouthTrim); the moved
  constants and functions of 3.2 (with re-exports at the old paths); the cross-section keep-out class table (section 4).
- The Models-row schema change (SA 8.1): a CFrame attribute value type, so a row carries OpenPivot and ClosedPivot, and
  a `pivot` field the builder sets as WorldPivot, so a leaf's built pivot equals OpenPivot; `seoul-core::rows`, the
  page writer and decoder, and `docs/detail-notes/seoul/rows.md`.
- The tier rows of section 7 and the move of `production.spines-outside-towers` to b6's list.

### Packages

Oracles: **page** = the committed SeoulPlan*/SeoulShowPlan pages at the baseline sha, at page precision; **fixture** = a
committed file by path; **record** = the committed check review (`docs/detail-notes/62/check-review.md` with
`check-review-corrections.md`: each id's state and figure on the Python build); **inv** = an invariant. No oracle runs
Python (the Python Seoul suites are deleted after towerfix2's turn). **W** is the wave a package's nodes join the run
(W1 interfaces and plan, W2 primaries and keep-out producers, W3 fills, W4 show data, pages and checks). "Waits" marks a
hold; every other package starts from the skeleton at once.

| Pkg | W | Files | Interface | Depends | Oracle | Waits |
|---|---|---|---|---|---|---|
| RF Roof mouth ends | 1 | `seoul-roof/src/edges/{mouth,ends,trim}.rs` (on p10) | `roof.mouth.<AB>` fills MouthPlan ext and MouthTrim (which `structure` entries are the beam); keep-outs `mouth-trim`, `line-front` (additive) | W0, P10 | page: Roof mouth rows by component; inv: each end face on its end plate's outer face or the Meet wedge's leg midpoint | - |
| PR1 compounds | 1 | `seoul-production/src/{compound_index,compounds/*,risers}.rs` | `compound_index(&Archive) -> CompoundIndex`; `compound_floor(n, ..) -> ElementOut<()>`; `riser(n, .., floor: &[KeepOut]) -> Result<RiserBox>`; `compound_rows(n, .., house_base: u32) -> Result<ElementOut<()>>` | W0 | page: Production `Compounds`, `Compound%02d` rows and ids (the house-id serial as a per-compound prefix sum); inv: riser clear of `compound-floor` | - |
| PR2 portal | 1 | `seoul-production/src/{portal,envelope,nodes}.rs`, `src/frame/{footing,column,beam}.rs` | `portal_top(trusses: &[Truss], drum_top, return_bearing) -> Result<PortalTop>` (b5, at PR2: the return's truss the least angular gap to column 003's plan bearing about the root, as the Python test's rule; the band isn't in the formula, so no input); `portal_rows(owner, &PortalRow) -> ElementOut<()>` (the row carries `Top` and `Cap`, from its envelope node's layout); envelopes take the top and `Cap` | W0, roof trusses | page after b3's landing: Rig.Columns (Top, Cap), Beams, Frame rows; fixture `tools/rs/seoul-production/tests/fixtures/rig_envelopes.json` for the un-lowered members; inv: `production.portal-under-rig-top`; beam 002's 1.267 against BEAM_GAP an accepted entry (6.2 P5) | S5 |
| PR3 rig members | 1 | `src/rig/{rings,cross,pa,rams,hangers}.rs`, `src/frame/{ring,hanger,cross,pa}.rs` | `ring(id, ..) -> ElementOut<RigRing>`; `cross(&[RigRing]) -> ElementOut<()>`; `pa(n, ..) -> ElementOut<PaHang>`; `hangers(&[SpineCurve], &[RigRing]) -> ElementOut<Vec<Hanger>>` | W0; Roof P9 curves | page: Rig.Rings (Segments exact), CrossMembers, Pa, Hangers and Saddles (a difference goes to the director first: section 11), PaSteel rows and `PaRamSpan`/`PaRamRing` | - |
| PR4 show tables | 2 | `src/show/{spots,monitors,emitters,lasers,laserrows,fixturelist}.rs` | `spots(&Interfaces, &[EntranceRecord], &Openings, ..) -> Spots`; `monitors(..) -> Vec<MonitorRow>`; `laser_sets(..) -> LaserSets`; `fixture_rows(..) -> FixtureRows` | PR1, PR3; Stadium tables (page until ST2, ST4, ST6 land) | page, **bytes**: SeoulShowPlan.Production Fixtures (376), Spots, Zones, HeadLimits, SoundPoints, Production ArchDomains; Detail | - |
| PR5 fixture models, lines | 3 | `src/fixtures/{model,heads,laser,geom}.rs`, `src/lines/{ring_lines,strips,posts}.rs` | `fixture_model(&FixtureRow, &MountSurface) -> ElementOut<()>`; `ring_lines(ring, tiles)`; `strips(run, tiles) -> ElementOut<StripRun>`; `laser_post(n, ..)` | PR3, PR4 | page, **bytes**: `Rig/<group>/<BindingKey>` models, Pivot, Origin/End/Target<n>, Fixture* attrs, `led/<BindingKey>` ShowDomain/ShowSample; RingLines, LaserPosts rows | - |
| PR6 client | 4 | `src/{anchors,client,section}.rs` | `anchors(..) -> Anchors`; `client(..) -> ShowPlanProduction`; the Production page and `Production.Show` | PR1-PR5, ST15 ArchDomains, Towers ArchDomains peer | page, **bytes**: the whole SeoulShowPlan.Production block (RingGaps included); `core.show-data-identical` | - |
| PR7 checks | 4 | `src/checks/{rig,fixtures,strips,compounds,section}.rs` | one `check_<id>` family each (L, W, P of section 7) | PR1-PR6 | record (each id passes where the review shows a PASS; PA_ACCEPTED_CLEAR's exemption); inv: negative cases built in the test | - |
| ST1 kernels | 1 | `poly/src/{ring,plate}.rs`, `seoul-stadium/src/parts.rs`, `seoul-towerkit/src/towerface.rs` | `ring_trapezoids(..) -> Vec<RingSegment>`; `chord_ring`; `plate(band, sides) -> Vec<Piece>`; `slab/ring/prism(w, ..)`; `TowerFace::{outlines_at, shaft_at, facets}` | W0 | fixture `tools/rs/seoul-towerkit/tests/fixtures/face_query.json` (towerface); inv: exact cover (`plate`), shared vertex corners (`ring`); page: drum, floor and joint rows that use them | - |
| ST2 plan | 1 | `seoul-stadium/src/plan/{spans,arch,openings,grid,joints_geom,screens,drum_plan,omitted}.rs`, `src/keepouts.rs` | `spans(..) -> Vec<Span>`; `Arch::{z, underside, at}`; `pier_table(..) -> ElementOut<PierTable>`; `screens`; `drum_plan(..)`; `openings(..) -> ElementOut<Openings>`; `drum_wall(..) -> ElementOut<()>` | ST1, joints.all; Below and Towers peers | page: `omitted`, the pier and fascia ids built, arch beam and screen rows; inv: pier kinds from the rule, 55 built, regions and seam cuts as half-plane triples | - |
| ST3 drum | 3 | `src/drum/{foot,roof,screen,column,elevation,base}.rs` | `drum_bay(k, &DrumPlan) -> ElementOut<DrumFacts>`; `end_screen(..)`; `base_facet(k, ..) -> ElementOut<Strips>` | ST2 | page: Drum and Concourse rows by sourceId, the 40 soffit lights, BASE_GROOVE strips; `DrumRecord.models` | - |
| ST4 entrances, doors | 2 | `src/entrances/{specs,frame,doors,leaves,canopy,lobby_panel,totems,records}.rs`, `src/lobby.rs` | `specs(..) -> Vec<Spec>`; `entrance(&Spec, ..) -> ElementOut<EntranceFacts>`; `leaves(&Spec, &[Stack]) -> [DoorLeaf; 4]`; `lobby_ceiling(..)` | ST2, W0 schema; b3's contract at this brief (S2) | page, **bytes**: `entrances`; rows by sourceId (89 lobby rows); inv: `stadium.door_leaves`, `stadium.door_gate_point` | `leaves.rs`: `b3-65-doors` |
| ST5 floor | 3 | `src/floor/{slab,ring,runner,inlays,heads,trims}.rs` | `audience(k, &Openings)`; `ring_facet(k, ..)`; `well_head(&HeadSpec) -> ElementOut<HeadFacts>` | ST1, ST2 | page: Floor rows by sourceId; inv: slab area closure (`stadium.floor_slab_area`) | - |
| ST6 stage, sets, interfaces | 2 | `src/stage/{wall,deck,guard}.rs`, `src/djgear/{counter,gear,layout}.rs`, `src/{djsets,interfaces}.rs` | `stage(&Openings) -> ElementOut<StageFacts>`; `dj_set(n, ..)`; `dj_sets(..) -> DjSets`; `interfaces(..) -> Interfaces` | ST1, ST2 | page, **bytes**: `interfaces`, StageRecord sets and openings, Set/Reveal attrs, `TaskLight%02d`, DjFront parents | - |
| ST7 wall structure, joints | 2 | `src/wall/{plan,ring,cap,joint_beam,arch_beam,pier,saddle}.rs`, `src/joint/{block,band}.rs` | `ring_facet(k, &WallPlan, &ForkBearings, ..) -> ElementOut<Strips>`; `pier(&Pier, ..)`; `joint(t, &TowerFace, &Joint) -> ElementOut<JointQuad>`; `joint_band(..)` | ST1, ST2, ST10 bearings, rig envelopes | page: ring_beam, joint_beam, arch_beam, outer_pier, fork_saddle and joint_block rows (one shared sourceId kept, Q9); inv: `wall_piers_built`, `wall_fork_plate_bearing` | - |
| ST8 wall infill | 3 | `src/wall/{louvre,band,pane}.rs` | `louvres(k, ..) -> ElementOut<Strips>`; `band_facet(k, ..)`; `pane(k, &impl KeepOutSource, ..)` | ST2, ST3, ST7 | page: 425 louvre ids, the LOUVRE_EDGE and BAND strip boxes; panes: inv (clear every keep-out by its clearance) | `pane.rs`: S4 (transparency) |
| ST9 inner wall | 3 | `src/innerwall/{wall,piers}.rs` | `standing(..) -> Vec<InnerPier>`; `chord(k, ..)` | ST2, ST4, ST5 | page: inner_glazing and inner_pier rows; 30 standing; inner_pier_line counts 18/9/24/9/24/6 | - |
| ST10 fork lattice | 1 | `src/forks/{frame,beam,bearings,lattice,specs,ids}.rs` | `beam_of(&MouthPlan, key) -> Beam`; `fork_bearings(..) -> ForkBearings`; `branches(..)`; `pairs`; `crossing(..)` | RF (the Roof page's mouth rows until) | page: fork, fork_node ids and counts (45 forks, 84 branches, 6 skipped, 42 crossings); inv: SURVEY_GAP 0.041, pairs' n | - |
| ST11 fork ends | 2 | `src/forks/{shoe,knuckle}.rs` | `shoe(&Beam, .., &MouthTrim) -> Shoe`; `foot(..) -> Foot`; `top(.., &KeepOutView) -> Knuckle` | ST10, ST7 keep-outs (`wall-ring-cap`, `wall-pier`) | page: fork_shoe rows within FIT_TOL 1e-3, foot rows but the socket starts; inv: socket start the least s clear of every keep-out; (t, foot) from the candidate list | - |
| ST12 fork tie | 2 | `src/forks/{land,tie,face_cuts}.rs` | `land(&TowerFace, ..) -> Landing`; `face_shoe`; `split_packs`, `fit_end`, `tabs`; `face_cuts(..) -> Vec<FaceCut>` | ST10, ST1 | page: fork_tie rows of straight runs; inv: all six runs straight as the Python builds them (Q4), the 0.48 lip an accepted entry (6.2 L12), `stadium.tie_run_axes_apart` | - |
| ST13 fork members | 3 | `src/forks/{give,branches,nodes,strips,emit}.rs` | `gaps(..)`; `branches(..) -> ElementOut<_>`; `node(k, ..)`; `strips(..)`; emission order and numbering | ST10-ST12, Towers `bearer` (page peer until b6's node) | page: WallForks* rows within FIT_TOL; ids, models, components exact; strip pieces per run exact | - |
| ST14 fork glass | 3 | `src/forks/glass.rs` | `cells(&Lattice, &Tie) -> Vec<Cell>`; `pane(&Cell, &KeepOutView) -> PaneRows` | ST13, black-glass datum | inv: 162 cells, pane edges on their bounding faces' offset planes, every keep-out cleared | S4 (transparency) |
| ST15 show runs, assembly | 4 | `src/show/{strips,lines,runs,fork_runs}.rs`, `src/section.rs` | `run(role, n, &[StripFact]) -> ElementOut<RunFacts>`; `fork_runs(..)`; the Stadium page (`built`, DrumRecord, StageRecord, WallRecord, `omitted`, `interfaces`, `entrances`) | ST3-ST13 | page, **bytes**: 34 Stadium ArchDomains rows and sample counts (base_groove 20/24/24/24/24/20, band 12/36/39/36/39/12, louvre_edge 60/49/49/49/49/59, ring_beam_line 25/20/20/20/20/25, arch_line 30, inner_pier_line 18/9/24/9/24/6, tower_ring_band 230/147/148, fork_line 001-006), Show.Runs, PartAttrs, StageRecord.models | - |
| ST16 checks | 4 | `src/checks/{drum,floor,entrances,lobby,stage,walk,heads,wall,joints,forks,tie,section}.rs` (with `walk_round`, `intrusions`) | one `check_<id>` family each | all ST | record (each id passes where the review shows a PASS); inv: negative cases built in the test | - |
| LU SeoulRows pivot | 4 | `studio/context/SeoulRows.luau` (with `SeoulRowsRead.luau` where it decodes attributes) and an offline test | reads the CFrame attribute values; sets WorldPivot from the row's pivot | W0 schema | Luau offline test; a test place before any MOONLIGHT use | merges at its MOONLIGHT turn |

**Order.** First, in parallel from the skeleton: RF, PR1, PR3, ST1, ST2 (but `keepouts.rs`), ST10 and LU. As soon as
ST1 and ST2 exist: ST3, ST4 (leaves when `b3-65-doors` lands and Q3 is answered), ST5, ST6, ST7 and PR4; then ST11,
ST12, ST13, PR5, ST8 (louvres and band; panes after Q7 and Q8), ST9; last ST14, ST15, PR6, PR7 and ST16. PR2 starts
when b3's lowered portal lands (S5). Page fixtures let any of these begin before its inputs' packages land.

## 10. Questions

**Answered** (the director, brief 62 "Rust Production and Stadium decisions", main cbf1255c0, with Q3 and Q4 kept to
today's build at main e8985333d): every question as recommended below, except Q3, Q4 and Q13. **Q3** is B without the
head track across the openings (next pass). **Q4** keeps today's build: the tie ends as the Python builds them, all six
runs straight with no re-aims, the 0.48 tie-plate lip (6.2 L12) and beam 002's 1.267 against BEAM_GAP (6.2 P5) carried
as accepted entries. **Q13** (the Roof's crest seams, raised after this list) is **B**, a joint strip in each tower's own
`TowerAccentMetal<T>` with a per-tower switch, all three on, no new Finish. Q7 is B and the end screens stay clear; Q8:
the budgets reset to the built counts (the place cap holds, about 397,000 of 500,000 with the glass); Q5: b5 names the
bead and pane sizes in Kit, the transparency from brief 65's trial.

**Standing rule** (the user, main e8985333d): where a question has an option that keeps today's build, that option is
taken; additions go to the next pass.

Terms: a keep-out class is a reserved volume type with one named clearance, placed before the elements that must stay
out of it; b6's `towers.clear-stadium-envelope` (blocking) fails any tower row more than COPLANAR_SET (0.02) inside the
stadium envelope (the drum wall, the roof, the rig clearance); "S + skin_up" is the roof's top skin.

1. **The rig clearance carries two clearances; a class carries one.** Intent 8 keeps every tower row RING_CLEAR 20 from
   Rig.Rings (faceted) and FIXTURE_CLEAR 10 from the rig envelopes and fixtures (`seoul_roof_dims.py:108-109`). Options:
   (A) two classes: `stadium-rig-ring` (rings, RING_CLEAR) and `stadium-rig-clearance` (envelopes and fixtures,
   FIXTURE_CLEAR); (B) one class, each solid grown by its own value before reserving, the keep-out naming no single
   clearance; (C) one class at 20 for all. **Recommend A:** one named clearance per class, as every other class; a
   violation names the value it broke; b6's `towers.clear-stadium-envelope` reads both classes with no change in rule;
   C would push towers 10 studs farther from envelopes and fixtures than intent 8 asks.
2. **The drum-wall keep-out's form.** Intent 8 fixes its extent: the drum's outer line from the street to the roof's
   top skin. A prism can't hold a varying top. Options for the top: (A) one prism to the highest skin, which
   over-reserves above the drum where the roof's plan doesn't reach; (B) a prism to DRUM_TOP plus the Roof's
   `stadium-roof-skin` above; (C) one convex prism per drum facet (120, centre to chord), each topped at the highest
   S + skin_up over that facet where the roof's plan covers it, else DRUM_TOP (b3's rule in `b3-needle-roof`
   613299404). For the joints: the Towers' joint-arc rows (the passage, z 0 to 27.67) start at the seam (FIN_R0),
   inside the line, and b3's check has no joint exemption; options: (i) the prism from the street with the "more than
   COPLANAR_SET" depth rule, so those rows FAIL unless they stand outside; (ii) leave the three joint wedges
   (`joints.outside_region`) out of the keep-out, the joint block (`joint-block`) reserving that place instead.
   **Recommend C with (ii):** C is b3's rule exactly, convex, one class; it needs `roof.shell.main` before it, which the
   graph already has; the prisms stand on the line Q9 (a) picks (120 facets on the outer line, 60 on the joint line).
   (ii) because the joints are where the towers meet the stadium by design, and the joint block
   already reserves them with COPLANAR_SET.
3. **The Arrival leaves' closed pose.** ClosedPivot isn't in the Python (leaves are only parked, on a stack axis turned
   `mid` from square). Arrival: mid 7.14 degrees, rc 74.34 m. (A) Closed straight across at the parked track radius
   (74.28 and 74.18 m): the leaf's outer corner reaches 74.67 and 74.57 m against the frame posts' inner face at 74.36,
   so it cuts 0.21 to 0.31 m into the posts. (B) At the radius projected onto the axis, r cos(mid) (73.70 and 73.61 m):
   the corner reaches 74.10 and 74.00 m, 0.27 to 0.37 m clear of the posts. Exits (mid 2.49 degrees, rc 72.73) fit
   either way. **Recommend B for all seven:** it fits, it keeps each leaf on its own track plane as intent 11 says, and
   one rule serves every doored entrance. Also: (a) the head track covers only the stacks, so closed leaves hang under
   nothing; **recommend** running each stack's head track across the opening (a visible addition, a few parts per
   entrance); (b) OpenPivot has no Python pivot point; **recommend** the leaf's box centre in its stack-axis frame (r as
   parked, z mid of LEAF_SWEEP to the door head, yaw theta + 90), confirmed with b3 (who owns the doors runtime) at
   the doors package's brief.
4. **The tie's end landings (intent 5).** No single rule reproduces the land test's AIMED set (NeedleGust@Gust,
   GustSkyGate@Gust, GustSkyGate@SkyGate: brief 60's Corrections), which was measured on stand-ins that no longer match
   the towers moved to the joint line. On the built kit towers (b3's `gf-landreal.log`, b3-green-forks 8a3890e5d) the
   Python keeps all six runs straight, but NeedleGust@Gust's plate straddles a facet (gaps 0.020 to 0.141),
   SkyGateNeedle@SkyGate's too (to 0.158), and GustSkyGate@SkyGate lands at plate z 67.5 to 73.3, under SHOE_BAND_Z 74.
   The proposed rule, per end run: keep the straight line iff its first stone contact is upright, the contact z <=
   SHOE_BAND_Z + plate height (`land.py:116`), and the closed-form plate is whole on that facet (all nine back points
   have it as their nearest stone, standing SET - FIT_TOL or more off); else re-aim to the shaft's drum face. Options:
   (A) whole-facet alone: re-aims NeedleGust@Gust and SkyGateNeedle@SkyGate; (B) A plus "plate bottom >= SHOE_BAND_Z":
   also re-aims GustSkyGate@SkyGate; (C) the named AIMED list as a datum, each plate asserted whole. **Recommend B:** it
   is intent 5's stated rule (whole on one face) placed by construction, it catches the low GustSkyGate@SkyGate plate,
   and it doesn't depend on stand-in figures. It differs from the AIMED list (SkyGateNeedle@SkyGate re-aims,
   GustSkyGate@Gust stays straight). Each re-aim turns 6.2 to 6.7 degrees, visibly, and moves the Towers' face cuts.
   b3 owns the intent: the director asks b3, and the result is checked on b6's Rust towers.
5. **The fork glass (intent 7).** 162 planar cells per the lattice: 42 bottom and 42 top triangles (normal `Pair.n`)
   and 39 + 39 diamond halves (the plane of the two axes meeting there), each pane clipped by its members' side faces.
   (a) **The 6 mouth-end cells** have no member on their outer side. Options: the tower face; the beam's end-face plane
   (the Roof mouth's end-frame plane); leave them open. **Recommend the end-face plane:** exact, convex, a Roof fact, and it keeps glass
   off tower stone that moves with the face cuts. (b) **Depth.** "On the inner faces" meets node plates, strips, caps,
   tenons and sockets, so every pane needs holes and notches; inside the branch section (within the pairs' depth
   overlap, at least 0.59) it clears all of them. **Recommend inside the section:** no notch at every crossing and
   socket, fewer parts, and the strips stay in front of the glass. (c) **Models and the Roof rule.** Panes in new
   `WallForkGlass<AB>NN` models (family prefix `WallFork`, components `fork_glass`, `fork_glass_bead`), so today's
   `WallForks*` chunks keep their boundaries, with a new peer class in the Roof's fork rules; without it they fail
   OPEN_BAND_MIN 20. **Recommend** the shoes' rule for the class: contact within JOINT_TOL with the beam, LINE_REVEAL off
   the trim. (d) **The top:** the top triangles end at the edge beam under the Soffit line light; stopping clear of
   FRONT_DEPTH 20 leaves an open strip, meeting the beam puts glass in front of the line. **Recommend** meeting the beam,
   the glass exempt from the light's swept front volume, since an open strip under every beam breaks "every cell". (e) **The feet:** each
   lower diamond half sits in front of its fork's GardenUplight housing; **recommend** the pane stopping LINE_REVEAL off the
   housing's keep-out, so the light still runs up the branch. (f) **Fork 053:** SKY GATE's knee brace passes through a cell;
   **recommend** cutting the pane round the brace's keep-out by COPLANAR_SET (a hole shaped to the brace). Bead section and pane
   thickness are new values for b3 or the director to name.
6. **`roof.wall-forks-roof` and `roof.wall-forks-towers` can't fail.** They test against the forks' own measured
   clearance (`ForkClearances`, 1.553 and 4.008, `forks.py:695`); `rust-roof.md` ruling 6 kept those semantics until
   Stadium is ported, and this port ends that. Options: (A) no-touch, more than JOINT_TOL, the rule `wall-forks-beams`
   and the forks' own mouth rule (`seoul_roof_fork_rules.py:102`) already use; (B) a named distance (none was given);
   (C) retire them as always-pass. **Recommend A:** it keeps their protection ("roof touching a fork") with a rule the
   section already answered, and invents no number.
7. **Louvre panes (z 30 to 55).** Radial stack (studs): blades 246.37 to 249.0 (LOUVRE_EDGE strip 246.17 to 246.37 on
   the inner face), glazing line 247.97 to 249.37, ring beam apothem 248 to 252 (z 55 to 67), concourse roof top z 30
   out to 247.97; about 84 facets outside the 36 end-screen facets. (A) One pane per facet inside the blades (outer face
   at about 246.06), from z 30 to 55 between pier sides: about 84 parts, a 2-stud light slot under the ring beam unless
   a head piece closes it, returns at the screen bays, and the LOUVRE_EDGE show line hidden from the crowd (the data
   unchanged). (B) In the glazing line between blades, cut COPLANAR_SET off each blade: about 300 parts, no slot, no
   returns, stopping at the arch as the blades do, the LOUVRE_EDGE line still seen. **Recommend B:** it keeps a show
   line visible and leaves no slot, and it sits behind the blades as intent 7 words it; it departs from "one pane per
   facet" and 60 to 120 parts, so it is the user's call. Also: do the end screens' clear glass panes turn black?
   **Recommend no** (intent 7 names only the fork band and the louvres).
8. **Part budgets.** The fork glass adds about 330 to 810 parts (324 wedges plus 0 to 486 beads) to FORKS_BUDGET 4089,
   and the louvre panes 84 to 300 to WALL_BUDGET 3992 (`seoul_stadium.py:239-240`, each set "at the count it builds",
   brief 56 item 30). `stadium.wall_total_budget` warns at once; `group_budget_*` warn above 1.5 times. The place cap
   (about 500,000, `core.place_part_cap`, blocking) is the user's. **Recommend** resetting both budgets to the built
   counts once the panes exist, as their own definition says, and the director confirming the place cap's headroom with
   the user.
9. **The wall's flags (SB 8).** (a) **Pier shoes outside the outer line:** the pier faces stand on the outer line (vertex
   252.987), their shoes 0.5 beyond it and the faces' corners about 0.05; only the joint line (apothem 253.507, the line
   the collars sit on) clears them, so a keep-out on the outer line lets tower rows touch pier shoes. Options: the outer
   line (intent 8 as written) or the joint-line 60-gon. **Recommend the joint line:** it already clears every shoe and
   is the line the Towers place collars on. (b) **The ring cap yields to tower stone** (shingles cut COPLANAR_SET off
   `face_section` outlines), against intent 8's direction. **Recommend** the cap cuts only against the exempt classes'
   keep-outs (bearer, shoe, collar eaves); shingles cut today against other stone come back whole (visible). (c) **One
   sourceId for three joint blocks** (`house.skyscrapers.joint_block.001`, group `skyscrapers` in the Stadium page).
   **Recommend keeping it:** element ids tell the blocks apart, and the diff lines up.
10. **Production's two figures.** COMPOUND_FIN_SHIFT 5.6 moves compounds 3 and 4 off NEEDLE's drum-side fin
    (`seoul_production.py:203`): Production yielding to a tower, against keep-outs first. Under intent 8 the fin stops
    at the drum wall, so the shift's reason may be gone, but dropping it moves pylon heads, lasers and speakers (a show
    change). **Recommend** keeping it as a datum. PA_ACCEPTED_CLEAR 2.6 (the user, "Grow down, accept 2.6") stays a named
    exemption on `production.ring-vs-pa-compounds`; no placement rule removes it without moving a ring or the PA.
    **Recommend** confirming it as is.
11. **The collar band against tower stone.** Each tower's RING_BAND strips follow the collar's z = 0 outline but stand at
    z 27 to 30 (`joint_band.py:215`); stone proud beyond that outline there would clip them, and no Python check names
    it. **Recommend** the band reserves `ring-band` (COPLANAR_SET) and Towers stone clears it like the other stadium
    keep-outs; the sample counts (230, 147, 148) then hold.
12. **The new tier rows:** `stadium.door_gate_point` (each doored entrance's gate point within Kit.StadiumDoors.Radius
    of its leaves' closed centre), `stadium.door_leaves` (the 28 leaves' contract), `core.show-data-identical` (show data byte-identical),
    `production.portal-under-rig-top` (the lowered columns under the roof less FIXTURE_CLEAR), all blocking; each
    enforces a rule the user or the director answered.
    **Recommend** confirming them as listed.

## 11. Open items

- **The byte baseline:** the pin predates towerfix2 (intent 1's chamfer sampling changes the Towers' ArchDomains sample
  counts) and b3's lowered portal; both regenerate pages. `core.show-data-identical` compares against the committed
  pages at the sha each package brief names, after those land.
- **RingGaps follow the Rust spine curves** (PR 8.1): the hangers hang from `roof.spine_curve.<T>`, which has no byte
  parity with the Python; a hanger move of 0.0005 changes a RingGap. No construction rule holds these bytes: PR3's
  test compares its hangers with the page's `Hangers` and stops on a difference, which goes to the director first (then
  the movement-data procedure), before PR3 lands.
  Lowering beam 002 may move SKY GATE's spine end (cut within FIXTURE_CLEAR of it, `seoul_roof.py:828-833`) the same way.
- **Page-read inputs are rounded:** Below `Heads` and Towers `Lobby` come from pages at 3 places where the Python read
  exact values; Heads feed djApproach and the mast moves, so a last digit may flip. The byte check detects it.
- **Exact fits in the forks** move tie ends, wedge lengths and socket starts by up to FIT_TOL (invisible, page bytes
  differ); a give gap or a MIN_LEG crossing would change a sample count, which the byte check catches.
- **DoorLeaf numbering:** the 28 DoorLeaf models are numbered after every existing model, so `StageRecord.models` holds.
- **Edits to `rust-roof.md`:** `roof.trusses.main` and `roof.band.main` move to layer 1 (PR2 reads them); RF's MouthPlan
  extension and the additive `mouth-trim` and `line-front` classes; the cross-section classes move to `seoul-core`.
- **Below and Towers producers:** openings read Below's `Heads` and Towers' `Lobby` as page peers until those sections
  are ported; b6's lobby redesign changes the concourse slab's cut (SA 8.5); `bearer` is a Towers page peer until b6's
  node exists.
- **b5's rulings at the package briefs:** Meta rows only for written parts (the page today holds about 110 louvre ids
  and fully cut cap courses with no part; not show data, shown in the diff); the monitors keep the step-and-bisect
  search (6.1).
- **Hanmadang:** the fork glass sits in the 67 to 110 band where rig beams may reach: the procedure's "Cosmetic
  geometry" row (freshness plus the obstruction and beam-clearance check) runs when ST14 lands.
- **The Palette entry** "stadium black glass" lands in Kit before any pane row; its transparency comes from the trial (S4).
