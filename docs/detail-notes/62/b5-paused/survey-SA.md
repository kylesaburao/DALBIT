# Survey SA: the Stadium core (b5, Rust seoul; brief 62 Production and Stadium)

**Summary (10 lines)**
1. SA writes about 8,850 of the Stadium's rows (page `built`: floor 2,215, drum 2,632 incl. SB's wall_base, entrances 2,687 incl. SB's innerwall, lobby 89, stage 1,223); **no fix-up loops**, only four give-up thresholds (MIN_PIECE slivers, STRIP_MIN strips, inlay runs under STEP, slat runs under a slat width).
2. `seoul_stadium_geom`'s strip fill, pieces, clip and triangulate are already in `poly`, and `seoul_stadium_checks.solids` and `coplanar` are in `geom::sat` and `planar`. Still to port: `ring_trapezoids`, `chord_ring`, the wedge composition in `seoul_stadium_parts`, `walk_round` and `intrusions`.
3. `stadium-drum-wall` (decided, intent 8 and rust-facades.md §9): a convex `geom::Prism` on the 120-gon at the plinth face (`outer_apothem` 75.87 m, which `seoul-towers::drum_line::outer_line` already computes), clearance Kit.Detail.COPLANAR_SET. Its top (roof top skin, else drum top: a Roof fact) and its floor (street, rows at grade exempt) are open for b5/director (§5.1).
4. Doors (intent 11): today each of the 28 leaves (Arrival and Exits 01, 02, 05, 06, 09, 10) is 5 loose FLAG_STRUCTURAL boxes in its entrance model, parked on a tilted stack axis (`entrances.py:409,510,521`); there is no child model, tag or attribute.
5. Door blockers: a Models row carries one `pivotAttr` and attrs are scalars only (`seoul_rows.py:395`), so two CFrame attributes need a schema change; SeoulRows.luau never sets WorldPivot, so "GetPivot() == OpenPivot" needs a builder rule; Kit.StadiumDoors and SeoulNames.StadiumDoors are only on `b3-65-doors`, not main.
6. ClosedPivot and OpenPivot can't be derived from the Python, so each needs a named rule. My stdlib calculation: an Arrival leaf closed straight across at its parked track radius pokes 0.21 to 0.31 m past the glazing's inner face into the frame posts. At its radius projected onto the axis it fits, with 0.27 to 0.37 m to the posts at its corner. Exits fit either way (2.49 degree tilt against the Arrival's 7.14). This is a director call (§8).
7. Gate check (blocking, intent 11 (3)): a C assertion in each doored entrance's node. The record (x, y) is 1 to 3 studs in plan and 6 to 7 studs in 3D from the mean of its 4 ClosedPivots, against Kit Radius 40 studs, under either candidate closed plane. It needs a tier row (proposed `stadium.door_gate_point`).
8. Show data (byte-identical): `interfaces` (every key), `entrances`, `StageRecord` (models, sets with console, openings), Set and Reveal attributes, `TaskLight%02d`, the DjFront lights' parent facets, and the stage and deck geometry. Readers are seoul_production* (giving SeoulShowPlan.luau, the numerics manifest's input), StadiumDjLights, StadiumRigNames and StadiumClearance. `seoul_stadium_heads` is a check of s5's stair heads and emits no show data.
9. Byte-identity risk: `StageRecord.models`, `DrumRecord.models` (Models indices) and `built` (Python module stems) change unless the Rust keeps the Python's model and row order or b5 rules otherwise. The 28 DoorLeaf models, created in the entrances' turn, shift `StageRecord.models` by themselves unless they are numbered last: intent 11 meeting the byte-identity rule.
10. Order: SB facts (wall grid, joints, wall dims, innerwall consts) come before SA's drum plan and entrance specs; SA's plan and specs come before SB's wall_base and innerwall rows; PR risers (archive-only, no cycle), s5 heads and Towers lobbies come before SA openings; SA interfaces come before PR; `roof.band` comes before `stadium.drum_wall` (if the top is the skin), which comes before Towers. Eleven packages (§6).

Pinned Python: `S/b5n/ref-ps` (main ac3f6854b), `studio/context/`; `file:line` refs are there. `S` = the session scratchpad.
Rust seen on main: `seoul-core::consts::{stadium,drum,wall}` (part of dims), `seoul-stadium` (`joints.all` only),
`seoul-towers::drum_line` (outer_line, seam_line), `poly::{strip,pieces,convex,triangulate}`, `geom::sat`,
`planar::coplanar`, `kit` (evaluates Kit and Plan, e.g. `Kit.ClubLife.Gear.WorkGap`).

## 0. Scope, dead paths, hidden couplings

- **Dead in the Python, drop in Rust:** `sibling()`/PENDING skips, `HeadsMissing`/`MISSING_KEY`/`_missing_section`
  (`seoul_stadium.py:252,374,462`), the provisional joint (`_provisional_joint`, `JOINT_CENTRE/FACE/ENDS`, `JOINT_TOP`,
  `RING_ARC_STEP`, `_stand_in_ring`: `:214-227,584-632`; s4's `seoul_towers_joint.joint` exists and is Rust
  `towers.joint.<T>`), `LOBBY_PROVISIONAL` (`:195`, `design_lobby` exists at `seoul_towers_lobby_design_plan.py:416`).
  `dims.COLUMN_R` (`dims.py:33`) has no reader.
- **Couplings that become facts or keep-outs:** the lobby ceiling reads the entrances' lobby-panel rows back from the
  writer (`lobby.py:195-209`); the drum calls SB's `wall_base.build` into its own Record and models (`drum.py:840-844`);
  the entrances call SB's `innerwall.build(o, specs, openings)` (`entrances.py:745-747`); `Plan` (`drum.py:449`) reads SB's
  wall grid; every module's checks rebuild the module on a fresh writer (`drum_checks.py:209`, `floor.py:826`,
  `entrances_checks.py:201`, `stage.py:628`); the walk check decodes every other section's table from `ctx.tables`
  (`walk.py:112`).
- `seoul_stadium.section` (`:383`): build order floor, drum, entrances, lobby, stage, then SB/SC (wall, forks,
  fork_runs); `structural_all` appends `s` to every flag string but Set/Reveal models' (`seoul_rows.py:599`, flags order
  matters for byte identity: `"dn"` becomes `"dns"`); tables `entrances` (records), `interfaces`, `omitted` (facade's then
  the stage's appended, `:262,390`), `built` ({module stem, parts}), `DrumRecord {models}`, `StageRecord`.

## 1. Per module

**seoul_stadium.py (facade, 833).** Assembly (above); `peer_openings` (`:475`): risers from PR's
`seoul_production.riser_boxes` (C, S, Yaw -> `geom.rect`), wells/arrival/deck pieces and step-offs from s5's
`seoul_below.stadium_heads` (`heads_openings :449`, wells sorted by name, CCW validated), lobbies =
`joints.lobby_cuts(design_lobby outlines)` (SB). `joints_at` (Rust: `stadium.joints.all`, done). `interfaces` (`:340`, show
data, §1 end). `omitted` (`:274`): column .017, fascias 059-062, 12 exit-axis columns (`EXIT_COLUMNS :157`), joint fascias
(arc test `:305`), grade-pier columns (SB wall_grid, `AXIS_TOL_DEG`), arrival jamb house ids. `step_edge` (`:642`):
nearest edge within `STEP_OFF_TOL`. Checks `_section_checks :816` (§4).
Inputs: PR risers, s5 heads (no Rust Below: a source item or a Python-dumped fact), Towers lobbies and joints, SB
joints/grid, archive (`perimeter_column`, `perimeter_fascia.start_deg`), Plan `CLEAR_AISLE`.

**seoul_stadium_dims.py (102).** Shared dims, archive metres/degrees; GALLERIES/ARRIVAL/EXITS, `exit_deg`,
`outer_apothem`, JOINT_HALF_DEG, the podium (PODIUM_SHIFT -1.5), DJ_SETS. Partly in `seoul-core::consts::stadium` already.

**seoul_stadium_geom.py (536) / seoul_stadium_parts.py (140).** Pure 2D: `strip_fill(_parts)`, `trapezoid_pieces`,
`clip_convex`, `inside_convex`, `triangulate` (ported to `poly`); **not ported**: `ring_trapezoids` (`geom.py:487`, n-gon
band segments with shared vertex corners, mid-angle sweep filter with `ANGLE_EPS_DEG`), `chord_ring`/`chord_segment_box`
(`:505,527`; read by SB), `regular_polygon`/`rect` (poly has equivalents). `parts.py`: `slab`/`ring`/`prism` turn
pieces into box and wedge rows; the wedge composition (`_wedge :57`: pitch 90, legs swapped to keep CCW, `Size =
(sx=z1-z0, sy, sz)`), `prism` picks the first parallel pair (`:135`, `PARALLEL_EPS`). Byte-identity depends on these
exact formulas.

**seoul_stadium_drum.py (864).** Per facet k of the 120-gon: foot band (`_foot_facet :771`: BlackStone plinth prism FIN_R0 to
PLINTH_APOTHEM 0..0.6 cut by `outside_keep + shoe_keep` via `_cut` (one crossing line per region, else ValueError);
Glow strip and stone lip `_chord_strip` with `_allowed` intervals); concourse roof (`_roof_facet :791`: slab, two soffit
rings, cove Glow strip with a `Kit.Light.Soffit` light (face Bottom) every 5th facet, brass line). End screens
(`_screen :735`, per joint: sill/glass/head per bay, parallelograms on the arch beam, `_screen_floor` cut at the arch,
mullions per bay line skipped inside `pier_keep`). Two surviving perimeter columns (inferred from page strings: 21 ids less 19 omitted) (`_column :820`: brass rings, 3 lifts,
2 reveals). `opening_spans :336` (exits outside joints, 3 joints, arrival; sorted by deg), `span_region`, `Arch`
(`:363`: unrolled inner chord, two circular arcs spring 6.2 to crown 13.5 m; `radii` closed form), `Plan :449`
(spans, keeps, arcs ids, screens from SB joints, ring beam z and pier strips from SB wall_dims/grid, stations),
`pier_shoe_top`. Exports plane emitters to SB. Models Drum01-06/Concourse01-06 (Atomic, sector by mid-angle).
Meta `(sid, "stadium", component, model name)`: `house.stadium.foot_band.%03d` (k+1: plinth, foot_glow, foot_lip),
`house.stadium.concourse_roof.%03d` (roof_slab, soffit, cove, brass_line), `house.stadium.end_screen.%03d` (end_screen),
`stadium.perimeter_column.NNN` (perimeter_column); SB's base rows carry the fascia ids or `house.stadium.base.%03d`.
Finishes Palette Glass/Stainless/BlackStone/Glow/Charcoal/Concrete/Brass; flags `s`, `dn` (glow), `d` (brass), `n` (glass).
Inputs: dims, Roof `NODE_T`, `JOINT_REVEAL`, `CORE_INSET` (`drum.py:446,477-478`), SB joints/grid/wall_dims, archive.

**seoul_stadium_drum_checks.py (213).** Rebuilds the drum; plan hulls; checks ids, spans (head and glazing line),
fascia face, megacolumns (archive `portal_column` rect + `MEGACOLUMN_MARGIN` 1.0), arch, screens, caps, coplanar.
`hull` is shared (monotone chain).

**seoul_stadium_floor.py (834).** Slab `SLAB_BOTTOM..SLAB_TOP` (`s`): audience floor per 60-degree sector (strip fill in the
sector frame, pit 60-gon and the openings as holes, `:382`); outer ring per facet (`:428`): untouched facets a column of
zone boxes (grate, brass edge, concourse) + two Stone side triangles; touched or in a joint arc, per-zone strip fills,
the concourse stopping at the seam with `joints.concourse_span(k).keep` pieces; arrival runner (`:462`, brass edges +
BlackStone field round the arrival well). Inlays (Kit INLAY_STEP layers): 7 warm bands (`F_BAND` Kit finish
`SeoulStadium.FloorBand`), 60 radial joints, 24 concourse brass lines (from `iw.wall_radius() + WALL_D/2`, SB), the drain
slot, each cut square at the keep-outs (`_cut :356`, runs <= STEP dropped). Well heads (`_well_head :661`): nosing, glass
balustrade (Kit SHOE_H/SHOE_D/GLASS_T) on three sides, "계단 STAIRS" sign plate; keep-out = well rect grown by
`head_reach` (STEP + BRASS_W + SHOE_D, `:654`), lanes LANE_W 3.6. Riser trims (8). Models Floor01-06 by part centre
(`model_at :275`). Meta `(sid, "site", role, placement)`: archive `site.grade_slab.001` (grade_slab, audience),
`site.concourse_slab.001`, `site.drainage_channel.001`; house `house.site.<role>.%03d` for edge_line, floor_band (1-7),
floor_joint (1-60), brass_line (1-24), drain_slot, runner, runner_edge (1-2), well_nosing/well_guard/stair_sign (1-4,
placement well), riser_trim (1-8, riser). Exports `head_reach`, `head_specs`, `step_side`, `LANE_W`, `INLAY_RISE`.

**seoul_stadium_entrances.py (767).** 16 Specs (`specs :301`: joints, arrival with `arrival_path` widened to the arrival
well's grown head + ROUTE_MIN_STUDS lanes, exits; hosted exits take the joint's top). Per kind: exits outside joints and
the arrival `_opening` = `_frame` (Oak posts/transom/head per facet via `_run`/`_cuts`/`_meet`, Glass transom with Fin
mullions on bay lines, exit sign panel "출구 EXIT n" both faces) + `_doors` (`:521`); joints `_joint_frame` (posts square to
the exits' axes, head bar, brass threshold) + archive jambs (`_jamb`, brass rings); hosted exits only `_joint_sign`; the
arrival adds the canopy (Stainless slab with per-facet back pieces to `canopy_back`, Fin fascia "한마당 CONVERGENCE",
Glow), the lobby panel (Fin tray, Glow with `Kit.Light.LobbyCeiling`, 4 hangers) and two totems ("무대 STAGE", "출구
EXITS"). `stacks :409` (closed form: outer corners on the circle `min(INNER_APOTHEM, park) - LEAF_STANDOFF`, park = SB
pier shoes' inner face for exits). Records (`_record :709`: threshold at GLAZING_R on the axis, inX/inY/yaw facing in,
width = clear). Models: GalleryA-C, Arrival, Exit01-12 (attr RouteId = archive exit_route id), then SB's InnerWall01-06.
Meta `(sid, group, role, model key)` from the sid (`_group_role :270`): `house.stadium.joint_portal.%03d` (1-3),
`stadium.portal_jamb.00n`, `operations.exit_threshold.%03d`, `house.stadium.arrival_portal.001`,
`house.stadium.arrival_canopy.001`, `house.stadium.lobby_ceiling.001`, `house.stadium.wayfinding_totem.%03d` (1-2).
**Doors today** (`_doors :521`, `_leaf :510`): per doored opening (`host == ""` and kind exit, plus the arrival: Exits 01, 02,
05, 06, 09, 10 and Arrival = 7), 2 stacks x 2 leaves; a leaf = 2 stiles + 2 rails (Fin `s`) + glass (Palette Glass `sn`)
on stack axis `st.theta` at r = `st.outer - n (LEAF_T + LEAF_GAP) - LEAF_T/2` (n 0 outer = Track 1), z SLAB_TOP +
LEAF_SWEEP to door_head; a head track per stack (only over the stack) and the brass threshold. 140 leaf rows, no
child model.
**What the Rust must emit for the leaves (intent 11):** for each doored Spec (exit with `host == ""`, and the arrival),
for each stack in `stacks(s)` order (side -1, then +1) and n in 0..1: a Model `DoorLeaf` (SeoulNames.StadiumDoors.Leaf)
whose parent is the entrance model, stream Atomic, tag `SeoulStadiumDoorLeaf`, attrs Entrance = `Spec.key`, Side = the
stack's sign, Track = n + 1, OpenPivot, ClosedPivot. Its rows are `_leaf`'s five boxes unchanged, Meta included (the
placement stays the entrance key). The two head tracks, the threshold and the frame stay in the parent. OpenPivot: the
Python has no pivot point for a leaf, so its origin and axes need a named rule as ClosedPivot does; a candidate is the
leaf's box centre in its stack-axis frame (r as above, t 0, z mid of LEAF_SWEEP..door_head, yaw `theta + 90`). The
built pivot (WorldPivot) must equal it (§8.1).

**seoul_stadium_entrances_checks.py (205).** Rebuild; ids, records, paths (door clear, walkable band, inner-wall cut),
wells, arrival lanes, well lanes, counts/coplanar/solids/signs, then SB's `iw.checks`.

**seoul_stadium_lobby.py (382).** Arrival ceiling: backing (Palette Hood, Kit.LiftHall.BACK_T) strip-filled over
`_outline` (inner wall face + COPLANAR_SET to the glazing ring, `_ring`/`_face`) less the cove band and panel holes
(REVEAL); 61 walnut slats (`slat_count`: G hall rule `max(2, floor(width/SLAT_PITCH))`) in runs less holes, short runs
dropped. All `dn`. Meta `house.stadium.lobby_ceiling_backing.001`, `house.stadium.lobby_ceiling_slat.001` in the Arrival
model. Inputs: Kit.LiftHall (SLAT_W, CEIL_D, SLAT_PITCH, BACK_T, REVEAL), COPLANAR_SET, drum COVE_R/COVE_W, SB iw radius.

**seoul_stadium_stage.py (737).** Model Stage: two-leaf wall on the 60-gon (`_base_and_parapet :227`: inner leaf,
outer leaf below/above the reveal, brass cap line, 60 vertex joints), archive section moved by PODIUM_SHIFT; deck
(`_deck :273`: strip fill of the PARAPET_INNER_R 60-gon less the stair pieces grown TRIM_W, brass trim bands); guard
(`_guard_runs :427`: union outline loops of the rectangular pieces, the open run = edge nearest the step-off, square
corners only, courses shoe/glass/rail). Calls djgear for Sets/Reveals. Record `StageRecord {models, sets, openings
{stair, stepOff, stepOffYaw}}` (`:566`); `UNLOCKED_MODELS` Set/Reveal. Meta `(sid, "stage", component, model)`:
`stage.stage_base.001` (outer_leaf, deck, joint), `stage.parapet.001` (inner_leaf, outer_leaf_upper, cap_line),
`house.stage.deck_trim.002` (trim), `house.stage.stair_guard.001` (guard_shoe/glass/rail).

**seoul_stadium_djgear.py (606).** Per set (main 270, second 90): Reveal0n (Glow ring band, attr Station), Set0n (attrs
Station, FacingYaw = plan yaw): counter top/edge/cabinet/kick (60-gon bands over 8 facets), task strip parts named
`TaskLight%02d`, vertex joint, one `Kit.Light.DjFront` (face Back) per DJ on the cabinet facet holding its player's
bearing (`_facet_at`); desk run (`run_layout :401`) of mixer, 4 players, 2 laptops, 2 headphones in Kit.Detail sizes along
the DJ-side line `face_r`, each unit at its arc length (`_unit_deg`), cyl/box rows `d`. Record per set {set, id, model,
reveal, facingYaw, console (mixer centre, top)}. `dj_stand_r :325`, `player_degs :423`, omitted counters/consoles.
Meta `(house.stage.dj_set.00n, "stage", component, Set0n)`, reveal `(stage.lighting_reveal.001, ..., Reveal0n)`.
`ECLIPSE_WORK_GAP` 0.9 and `ECLIPSE_COUNTER_Z` 3.6 (`:106-107`) are literal copies of `Kit.ClubLife.Gear.WorkGap` (Kit
6472, computed) and `Plan.COUNTER_Z` (Plan 322): the Rust reads them through `kit` and asserts the Python values.

**seoul_stadium_djsets.py (202).** Pure: `dj_walk_r` (stand ring + PODIUM_SHIFT), `dj_sets` (records, show data),
`approach` (step-off, LANE_W out along the open side's yaw, radial to the ring, arc via `_sweep` avoiding the bearing
opposite DJ_WALK_VIA_DEG, vertices at every 60-gon facet), `between`, lane checks vs the guard.

**seoul_stadium_walk.py (167) / seoul_stadium_heads.py (270).** Checks only. walk: `sc.walk_round` per floor well head
(grown head_reach, walkway LANE_W, step-off lane, flush INLAY_RISE, height Plan.DOOR_H) and the deck spiral (grown
TRIM_W + SHOE_D, walkway CLEAR_AISLE, `peer_inside`), blockers = every section's rows from `ctx.tables`. heads: each s5
opening equals its Heads points within Kit JOINT_TOL by sampling (`_samples :141`, RING_STEP 0.25) and island area;
Below's tread volumes (`tread_volumes :187`) clear of stadium rows by `sc.intrusions`.

**Show data and readers (byte-identical; `45-precomputed-shows` "Stage and fixture changes": Hanmadang inputs are the
seoul_stadium* generators, and the numerics manifest records `SeoulShowPlan.luau`):**

| Output | Reader |
|---|---|
| `interfaces`: washR, washZ0, washZ1, drumTop, finR, glazingR, slabBottom, deckTop, deckBottom, deckOpeningR, djStandR, stageR, parapetR, parapetCentreR, parapetTop, djSets, djWalkR0/R1, djWalkVia, djApproach (page `SeoulPlanStadium.luau:9806`) | `seoul_production.py:207-293` (`_stadium_value`, PODIUM_KEYS), `_fixturelist :159`, `_spots :80-103`, `_client :52,164-225`, `_laserrows :80-82`, `_rigchecks :101`, giving SeoulShowPlan; `club/tests/show/StadiumClearance.luau:15,198` |
| `entrances` records (keys, kinds, x, y, in, yaw, width) | `seoul_production._entrance_keys` (Spots.Entrances/Exits); crowd gate points; the doors' gate check |
| `StageRecord` {models (Models indices), sets (console), openings} | `StadiumClearance.luau:178` (the platform's parts by model); `interfaces.djApproach`; the section lock |
| Set0n/Reveal0n models, attrs Station/FacingYaw, parts `TaskLight%02d`, DjFront lights on cabinet facets | `club/client/StadiumDjLights.luau` (binds by the parent part's centre), `StadiumRigNames.StadiumSection`, SeoulNames.Stadium |
| Stage/deck/parapet/floor geometry | the show compile's obstruction inputs (laser clearance) |

`seoul_stadium_heads` emits nothing. The heads' path to show data is s5's heads, then the deck step-off, then
`StageRecord.openings`, then `djApproach`, then Production's Spots.Walk.

## 2. Named constants (archive metres unless studs; `file:line`)

| Name | Value | Where |
|---|---|---|
| SLAB_TOP, SLAB_BOTTOM, PIT_EDGE_R, AUDIENCE_R | 0, -0.5, 8.25, 66.6 | dims:12-15 |
| DRAIN_R0/R1, CONCOURSE_R0, SLAB_R | 66.6/66.9, 67.0, 75.0 | dims:16-18 |
| RING_FACETS, RING_PHASE, BAY_DEG | 120, 0, 3 | dims:19,20,23 |
| GLAZING_R, GLAZING_T, FIN_R0/R1, FOOT_GLOW_W, FOOT_LIP_W | 74.6, 0.42, 74.81/75.6, 0.12, 0.15 | dims:24-28 |
| DRUM_TOP, CONCOURSE_CLEAR, CONCOURSE_ROOF_TOP, INNER_FASCIA_R | 20.1, 8.0, 9.0, 67.0 | dims:29-32 |
| ARCH_CROWN_Z, ARCH_SPRING_Z | 13.5, 6.2 | dims:34-35 |
| EXIT_CLEAR, EXIT_HEAD, GRAND_CLEAR, ARRIVAL_CANOPY_UNDER/TOP | 5.0, 3.6, 14.7, 5.6/6.2 | dims:42-46 |
| ARRIVAL_HEAD, JOINT_HEAD, OPENING_FRAME, ENTRY_PATH_W | 8.0, 8.0, 0.3, 8.0 | dims:47-50 |
| GALLERIES, ARRIVAL, EXITS (15+30(n-1)), JOINT_EXIT_OFFSET, JOINT_HALF_DEG | 90/330/210, 270, -, 15, 15+deg(2.8/74.6) | dims:66-75 |
| ARCHIVE_STAGE_R, PODIUM_R, PODIUM_SHIFT, STAGE_TOP, DECK_BOTTOM, STAGE_FACETS | 12, 10.5, -1.5, 2.5, 2.2, 60 | dims:81-87 |
| PARAPET_DEPTH, PARAPET_INNER_R, PARAPET_CENTRE_R, OPENINGS_INSIDE_R | 0.44, 10.06, 10.28, 7.0 | dims:88-91 |
| DJ_SET_FACETS, DJ_SET_HALF_DEG, DJ_SET_DJS, DJ_SETS, DJ_WALK_VIA_DEG | 8, 24, 4, (001 270, 002 90), 180 | dims:95-102 |
| EXIT_COLUMNS, ARRIVAL_FASCIAS, ARRIVAL_COLUMN | 12 ids, 59..62, .017 | stadium:150-157 |
| WALL_BUDGET, FORKS_BUDGET, BUDGETS, BUDGET_LIMIT | 3992, 4089, 6500/3000, 1.5 | stadium:239-245 |
| SECTORS, MULLION_W, SILL_H, HEAD_H, GLASS_T | 6, 0.1, 0.3, 0.3, 0.06 | drum:113,147,151-153 |
| FINS_PER_BAY, FIN_T, PLINTH_H, FOOT_GLOW_H, FOOT_LIP_H | 4, 0.12, 0.6, 0.05, 0.15 | drum:157-164 |
| COVE_R, COVE_W, COVE_DEPTH, COVE_GLOW_T, ROOF_LIGHT_EVERY | 70.7, 0.4, 0.25, 0.05, 5 | drum:168-172 |
| BRASS_W/H, COLUMN_RING_H, _PROUD, COLUMN_LIFTS, REVEAL_H, _INSET | 0.08/0.05, 0.1, 0.02, 3, 0.03, 0.02 | drum:173-179 |
| MEGACOLUMN_MARGIN, DRUM_BUDGET | 1.0, 5000 | drum_checks:31,32 |
| RING_PITCH, BAND_W, FIRST_BAND_R, JOINT_W, SLOT_W | 7.0, 0.6, 19, 0.07, 0.1 | floor:82-89 |
| BRASS_LINE_EVERY, LINE_PHASE, RUNNER_W, TRIM_W | 5, 7.5 deg, 8.0, 0.05 | floor:93-100 |
| GUARD_H, CAP_W/H, PLATE_W/H/T, LANE_W | 1.05, 0.12/0.05, 1.2/0.45/0.12, 3.6 | floor:101-107 |
| BAND_LAYER, LINE_LAYER, SECTOR_DEG, SECTOR_START, MAX_PARTS, FLOOR_AIM | 2, 1, 60, 30, 1000, 2000 | floor:117-154 |
| TRANSOM_H, MULLION_W, PANE_T | 0.15, 0.08, 0.03 | entrances:127-129 |
| LEAF_T, LEAF_STILE, LEAF_RAIL, LEAF_LAP, LEAVES_PER_SIDE | 0.08, 0.08, 0.12, 0.05, 2 | entrances:130-134 |
| LEAF_STANDOFF, LEAF_GAP, LEAF_SWEEP, TRACK_H, THRESHOLD_PROUD | 0.02, 0.02, 0.01, 0.12, 0.01 | entrances:135-139 |
| SIGN_W/H/T, SIGN_STANDOFF, ARCH_CLEAR, SIGN_FIT | 1.6/0.35/0.04, 0.03, 0.01, 0.005 | entrances:150-153 |
| BRASS_LINE_H, KICK_H, BRASS_PROUD | 0.06, 0.3, 0.015 | entrances:157-159 |
| CANOPY_SLAB_T, _FASCIA_D, _OVERHANG, _RIM, GLOW_T | 0.25, 0.2, 0.9, 0.3, 0.05 | entrances:162-167 |
| PANEL_DROP, PANEL_T, PANEL_MARGIN, PANEL_RIM, HANGER_W | 0.3, 0.1, 0.8, 0.2, 0.05 | entrances:168-172 |
| TOTEM_W/D/H, TOTEM_LANE_GAP, TOTEM_SIGN_MARGIN | 1.2/0.4/2.4, 0.3, 0.1 | entrances:173-175 |
| ROUTE_MIN_STUDS (studs), WELL_HEAD_GAP, MAX_PARTS | 12, 0.05, 1000 | entrances:176-177, entrances_checks:34 |
| MIN_SLATS | 2 | lobby:79 |
| STAGE_PHASE_DEG, KICK_H, JOINT_W, JOINT_PROUD, CAP_W, CAP_T | 0, 0.15, 0.02, 0.01, 0.04, 0.01 | stage:106-118 |
| TRIM_W, SHOE_H, SHOE_D, GLASS_T, RAIL_W, RAIL_H, MODEL_PART_CAP | 0.05, 0.15, 0.18, 0.09, 0.18, 0.09, 1000 | stage:119-125 |
| REVEAL_RECESS, EDGE_W, TOP_OVERHANG, CAB_KICK_H, _RECESS, TASK_H, TASK_SETBACK | 0.02, 0.03, 0.08, 0.1, 0.05, 0.02, 0.03 | djgear:91-97 |
| GROMMET_R/T/GAP, DESK_EDGE_CLEAR | 0.03/0.005/0.04, 0.05 | djgear:98-103 |
| ECLIPSE_WORK_GAP, ECLIPSE_COUNTER_Z (studs; copies of Kit/Plan) | 0.9, 3.6 | djgear:106-107 |
| PAD_W_SHARE, CUSHION_SHARE, RING_SHARE, RING_T_SHARE, CUP_R_STEP_SHARE, BAND_SEGMENTS, PHONES_B_SHARE | 1/3, 1/3, 0.6, 1/6, 0.9, 5, 1/4 | djgear:108-114 |

Kit read (studs): Detail INLAY_STEP, SHOE_H, SHOE_D, GLASS_T, COPLANAR_SET, COPLANAR_TOL, JOINT_TOL, SEAM_W and the
DJ gear sizes (MIXER_W/H, DECK_GAP, DECK_D, CDJ_W/H, LAPTOP_*, PHONES_*, EQUIP_INSET, FADER_*, KNOB_*, BUTTON_R,
CHANNEL_FADER, MIXER_KNOBS/CHANNELS, CLUB_LINE, JOG_R/T, CDJ_SCREEN_W/D, HANDLE_H); LiftHall SLAT_W, CEIL_D,
SLAT_PITCH, BACK_T, REVEAL; Plan DOOR_H, CLEAR_AISLE, COUNTER_Z; ClubLife.Gear.WorkGap. Archive: perimeter_fascia
(start_deg), perimeter_column, portal_jamb (+ `stadium.portal_jamb.001` offsets), portal_column, exit_threshold
(position_m), exit_route ids, stage.stage_base/parapet/lighting_reveal, dj_counter (station_number, radii, z), dj_console.

**Tolerances** (to the one tolerance table): geom LENGTH_EPS 1e-7, AREA_EPS 1e-6, ANGLE_EPS_DEG 1e-9 (geom:82-84, in
`poly::eps`); parts PARALLEL_EPS 1e-9 (:38); drum LENGTH_EPS 1e-6, AREA_EPS 1e-6 (:182-183), MIN_PIECE 0.002 (:154,
give-up); drum_checks PREFILTER_DEG 6 (:33, a prefilter); floor RIGHT_ANGLE_EPS 1e-6, AREA_TOL 1e-6 rel (:158-159),
STRIP_MIN = COPLANAR_SET (:121), INLAY_RISE = 2 STEP + COPLANAR_TOL (:119); entrances ANGLE_TOL 1e-3 deg (:124),
LENGTH_EPS 1e-6 (:179), CHECK_EPS 1e-6 (checks:33); stage Z_EPS, ANGLE_TOL_DEG, LENGTH_TOL 1e-6, SHARED_PROBE 1e-4
(:128-131); lobby LENGTH_EPS 1e-6 (:87); facade STEP_OFF_TOL 0.01 m (:134), AXIS_TOL_DEG 0.5 (:147); djsets ANGLE_EPS 1e-9
(:53); heads JOINT_TOL (Kit), SAMPLE_STEP = RING_STEP; `seoul_stadium_checks` COPLANAR_TOL (Kit, :206), SLIVER_AREA
(:207), PENETRATION_TOL (:208), AXIS_EPS (:209), PLANE_EPS (:90), NORMAL_DOT (:92), CELL 16 studs (:91), RING_STEP 0.25
(:694), OWN_TOL (:695).

## 3. Fix-up loops and give-ups

**No fix-up loop exists in SA.** The only `while` loops are `_straightened`/ear clipping (`geom.py:191,213`, deterministic),
the stage outline's loop assembly (`stage.py:401,471`) and the hull. None nudges, settles or retries. No ACCEPT_* and no
accepted count; every SA check passes (check-review: PASS for every id in §4). Give-ups, kept as named rules in the
producing node:

| Give-up | Where | Rust rule |
|---|---|---|
| pieces under MIN_PIECE 0.002 m dropped, counted (`rec.dropped`) | `drum.py:587,594,603,625` | keep as the piece rule in the drum and screen nodes; the count is a node fact (INFO) |
| strips lower than STRIP_MIN left open, area counted (`dropped`) | `floor.py:329-332` via `strip_fill_parts` | keep (poly has `StripFill.dropped`); the area check counts them (today 0) |
| inlay runs no longer than STEP dropped at keep-outs | `floor.py:371` | keep, in the inlay nodes against the well-head, trim and runner keep-outs |
| slat runs shorter than a slat's width left out | `lobby.py:250` | keep, against the lobby-panel keep-out |
| `_cut` raises if a region crosses a facet on more than one line | `drum.py:321` | C assertion |
| an end screen with no glass under its head raises | `drum.py:749` | C assertion |

## 4. Checks (log text, tier-table id and tier, Rust form)

Forms: C in the producing node, L local (contacts or keep-outs), W whole section, P page assembly. Tiers are
`seoul.tiers` (main). Where `check-review.md`'s last column differs (model caps say block; `stage_set_models` and
`stage_reveal_models` say warn), the table governs.

| Python (file:line of the message) | Id | Tier | Form |
|---|---|---|---|
| metas (stadium:682) | stadium.meta_row_every_part | retired | - |
| lock (:695) | stadium.structural_lock | warning | C per element (flag rule) |
| coverage (:707) | stadium.no_other_builder_ids / stadium.archive_s2_built | retired / warning | W |
| models (:736) | stadium.global_model_cap; model_holds_parts | warning; retired | P |
| budgets (:755) | stadium.group_budget_drum/_wall/_forks/_floor; total_parts | warning; retired | W |
| signs (:766) | stadium.sign_text_middle_dot | retired | - |
| coplanar, solids (:785,793) | stadium.global_coplanar, stadium.global_interpenetrate | blocking | L (union of contacts) |
| deck openings (:801) | stadium.deck_openings_apart | blocking | C in `stadium.openings.main` |
| exit columns (:317) | stadium.answer64_exit_columns | warning | C in `stadium.omitted.main` |
| drum ids, omitted (drum_checks:91) | stadium.perimeter_fascia_meta/_omitted, perimeter_column_meta/_omitted | retired | - |
| arc not cut (:101) | stadium.archive_arc_no_cut | warning | C (drum plan) |
| span head, glazing line (:125) | stadium.opening_span_head, stadium.glazing_span_clear_height | blocking | L vs `opening-span` keep-outs |
| fascia face, roof whole (:149) | stadium.inner_fascia_face_clear; stadium.roof_fascia_whole | warning; blocking | L; C |
| megacolumns (:159) | stadium.rig_megacolumn_clear | blocking | L vs PR rig envelopes + MEGACOLUMN_MARGIN |
| arch, screens (:171) | stadium.arch_springs_crowns; stadium.end_screens_built | warning; blocking | C |
| drum caps, budget (:186) | stadium.drum_model_cap; stadium.drum_total_budget | warning | P; W |
| drum coplanar (:200) | stadium.drum_coplanar | blocking | L |
| floor apart, area (floor:755) | stadium.floor_openings_apart; stadium.floor_slab_area | retired; blocking | C (area closure per fill) |
| floor over opening (:766) | stadium.floor_no_row_over_opening | blocking | L vs opening keep-outs |
| slab ids (:778) | stadium.floor_slab_archive_ids | retired | - |
| floor coplanar, solids (:788) | stadium.floor_coplanar, stadium.floor_interpenetrate | blocking | L |
| lanes (:798) | stadium.floor_well_lanes | blocking | L vs `well-lane` keep-outs |
| caps, signs, aim, rebuild (:818-833) | stadium.floor_model_cap; floor_stair_signs; floor_total_aim; floor_rows_rebuild | warning; warning; retired; retired | P; C |
| jambs, thresholds, exit angles (ent_checks:66) | stadium.portal_jamb_built, exit_threshold_built; stadium.exit_angles | blocking; warning | C |
| records (:84) | stadium.entrance_records/_kinds/entrances_table_match | retired | - |
| paths (:95) | stadium.entrance_door_path, stadium.exit_door_path | blocking | C (door band from stacks) + L |
| wells (:133) | stadium.inner_wall_well_heads | blocking | L (SB innerwall vs well-head keep-outs) |
| arrival lanes (:146) | stadium.arrival_stair_lanes | blocking | L |
| well lanes (:163) | stadium.inner_wall_well_opening | blocking | L |
| counts/coplanar/solids/dots (:178) | stadium.entrances_model_cap; entrances_coplanar, entrances_interpenetrate; sign_middle_dot | warning; blocking; retired | P; L |
| lobby (lobby:301-372) | lobby_ceiling_parts; lobby_ceiling_kit, lobby_slat_spacing; lobby_light_clear; lobby_ceiling_height; lobby_ceiling_radius; lobby_ceiling_coplanar, _interpenetrate | retired; warning; warning; blocking; warning; blocking | C; C; L; C; C; L |
| stage ids (stage:651) | stadium.stage_archive_ids/_unbuilt_ids/_source_ids | retired | - |
| reveals, sets (djgear:477,492) | stadium.stage_reveal_models, stadium.stage_set_models | blocking | C |
| units, desk, lights (djgear:541-601) | stadium.stage_equipment_arc, stage_laptops, stage_djfront_lights | warning | C |
| deck openings (stage:679) | stadium.stage_deck_openings_inside; stadium.stage_openings_clear | blocking | C; L |
| caps, coplanar, solids (stage:692-715) | stadium.stage_model_cap; stage_coplanar, stage_volume_overlap | warning; blocking | P; L |
| dj walk (djsets:183) | stadium.dj_walk_set_approaches, stadium.dj_walk_between_sets | blocking | C in `stadium.dj_sets.main` vs `stair-guard` keep-outs |
| walk (walk:148) | stadium.well_walkable | blocking | L (needs other sections' rows: peers) |
| heads (heads:229,249) | stadium.head_opening_matches; stadium.below_stair_treads | blocking | C (exact, §7); L vs Below tread volumes |
| joints (SB's module, run by the facade) | joint_geometry, joint_arc_clear, joint_middle_lane, joint_exit_lane, lobby_floor_overlap | (SB) | (SB) |
| **new, intent 11 (3)** | `stadium.door_gate_point` (proposed) | blocking (needs a tier row) | C per doored entrance |
| **new, intent 11 (1)/(2)** | `stadium.door_leaves` (proposed: 28 leaves, 4 per doored entrance, tag, attrs, Atomic, pivot = OpenPivot) | blocking (row) | C + P |

## 5. Proposed Rust elements (`seoul.stadium.<kind>.<key>`; keep-out producers first)

### 5.1 `stadium-drum-wall` (Towers reads it; b6's `towers.clear-stadium-envelope`)

- **Decided:** solid = `geom::Prism` on the drum's outer line: the 120-gon at vertex radius `outer_apothem() /
  cos(half facet)` (`seoul-towers::drum_line::outer_line`, `consts::drum::plinth_apothem`), convex, one piece;
  clearance Kit.Detail.COPLANAR_SET; node `seoul.stadium.drum_wall.main` (consts only, no rows).
- **Open (b5/director):** (a) **Top.** b3's Python (`b3-needle-roof` 613299404, `seoul_towers_stadium.py`) uses the roof's top skin
  where the roof's plan reaches, else drum_top. A prism can't hold a varying top, so the choices are: one prism to the
  highest skin (`ztop`), which over-reserves outside the roof's plan; a prism to DRUM_TOP plus a Roof-owned volume above
  it; or per-cell prisms. Any top read from the skin makes `roof.band.main`/`roof.shell.main` come before
  `stadium.drum_wall.main`. (b) **Floor and joints.** Towers' joint-arc rows start at the seam (FIN_R0), inside this
  line. b3's check (613299404, `seoul_towers_stadium_checks.py:5-30,148-157`) has no joint, passage or lobby exemption.
  Its exemptions are the roof-seat classes in their seat band, the raft hosts and the housed members. A point's depth
  (`seoul_towers_stadium.depth_in`) is the least of its plan depth and its heights over the street and under the top,
  so rows at the street count zero. Whether the joint's above-street Towers rows (rust-facades §8: the passage 0 to
  27.67) stand outside the line is not verified. So the prism's z0 must be STREET_Z with the "more than COPLANAR_SET"
  rule, or the joint wedges must come out (`joints.outside_region`, as per-facet convex pieces). b6 exempts only the
  interface band's named classes. (c) **Owner.** SB's piers run from their inner face at 72.9 m (`pier_r = (outer -
  PIER_D, outer)`, `wall_dims.py:107`) to the outer line's vertex radius, with their shoes PIER_SHOE_MARGIN beyond it.
  What of the wall stands outside the line is SB's to survey. This node belongs to SA because it is derived from dims.

### 5.2 Facts and keep-outs inside the Stadium (layer 1 and 2)

| Node | Inputs | Outputs | n |
|---|---|---|---|
| `stadium.openings.main` | PR `production.risers.all`, s5 heads (source item or Python-dumped fact: no Rust Below), Towers lobbies (`towers.lobby.<T>`, a new fact), SB `joints` concourse regions | Openings fact (polys + step-offs); keep-outs `opening` (risers, wells, arrival, deck pieces, lobby cuts, seam cuts) | 1 |
| `stadium.spans.main` | dims, SB joints | spans, regions, `Arch`; keep-outs `opening-span` (strip or joint wedge, to the span head) | 1 |
| `stadium.drum_plan.main` | spans, SB `wall_grid`, `wall_dims`, `joints.screens` (towers joint ring tops), Roof consts | DrumPlan fact (bay ids, keeps, stations, arch_top, ring_under, shoe_top) | 1 |
| `stadium.entrance_specs.main` | spans, arch, openings (arrival well), SB pier_r, floor head_reach | 16 Specs, stacks, door bands; the `entrances` table | 1 |
| `stadium.well_head.<n>` (n 1-4), `stadium.riser_trim.<n>` (1-8) | openings | rows; keep-outs `well-head` (grown `head_reach`), `well-lane` (LANE_W), `riser-trim` | 12 |
| `stadium.dj_sets.main` | Kit, archive counter, dims, Plan CLEAR_AISLE, stage facts | DjSets (stand ring, stands, player bearings), approach, between | 1 |
| `stadium.stage.main` | archive stage objects, openings (deck pieces, deck step) | Stage rows; facts (open run, stepOffYaw); keep-outs `deck-opening` (+TRIM_W), `stair-guard` (+TRIM_W+SHOE_D) | 1 |
| `stadium.interfaces.main`, `stadium.omitted.main` | dims, dj_sets, stage facts, archive, SB grid | tables (show data) | 2 |

### 5.3 Fills (rows)

| Node | Rows (models) | n |
|---|---|---|
| `stadium.floor_audience.s<k>` | sector strip fill (Floor0k) | 6 |
| `stadium.floor_ring.f<k:03>` | channel, edge, concourse per facet (by part centre into Floor models) | 120 |
| `stadium.floor_runner.main`; `stadium.floor_inlay.{bands,joints,lines,slot}` | runner; inlays cut at well-head/trim/runner/lobby keep-outs | 5 |
| `stadium.drum_bay.f<k:03>` | foot band + concourse roof facet (Drum/Concourse0n by sector) | 120 |
| `stadium.end_screen.<n>`, `stadium.column.<id>` | screens (3), columns (2) | 5 |
| `stadium.entrance.<Key>` | 16 (GalleryA-C, Arrival, Exit01-12): frame, doors, jambs, canopy, panel (keep-out `lobby-panel`), totems; **DoorLeaf child models** in the 7 doored ones | 16 |
| `stadium.lobby_ceiling.main` | backing + slats in Arrival, vs `lobby-panel` | 1 |
| `stadium.dj_set.<n>` | Reveal0n + Set0n (counter, gear, lights) | 2 |

About 300 nodes plus checks. Shared models: Drum/Concourse01-06 get SA rows and SB's wall_base rows, and InnerWall01-06
are SB's under SA's entrances Out. The model rows (order and Atomic) need one owner in the assembly, kept in the
Python's order (§8).

**Order against the other surveys:** SB's `wall_grid`, `joints` (regions, screens, concourse_span, seam_cut,
lobby_cuts), `wall_dims` and innerwall consts come before `spans`, `drum_plan`, `openings` and `entrance_specs`. Those SA
facts come before SB's wall_base (reads DrumPlan, bay_id, arch, emitters), louvres (arch_top, FIN_STEP) and innerwall
(Specs, head_reach). PR's risers and rig envelopes come before SA's openings and the megacolumn check. SA's interfaces
come before PR's fixtures, spots, client, laserrows and rigchecks. PR's risers read the archive only (`seoul_production.py:506`, `seoul_production_risers.py:118`: "no Stadium table"), so there is no cycle. Towers'
`joint.<T>` and lobby come before SA, and SA's `drum_wall` comes before Towers' checks. `roof.band` comes before
`drum_wall` (option a). SC has no SA input. Build-order identity: floor, drum, entrances, lobby, stage.

## 6. Proposed packages (disjoint files; crate `seoul-stadium` unless named)

| Pkg | Files | Interface | Depends | Oracle |
|---|---|---|---|---|
| SA1 ring kernel | `poly/src/ring.rs`; `seoul-stadium/src/parts.rs` | `fn ring_trapezoids(c, r_in, r_out, n, phase, sweep: Option<(f64,f64)>) -> Vec<RingSegment>`; `chord_ring`, `chord_segment_box`; `fn slab/ring/prism(w: &mut ElementRows, ..) -> Vec<RowRef>` | poly, seoul-core rows | `python3 -I` dump of `seoul_stadium_geom`/`_parts` (pure, a writer stub) on sampled inputs; rows within 1e-9 |
| SA2 consts, names | `seoul-core/src/consts/{stadium,floor,entrances,stage,djgear,lobby}.rs`; `seoul-stadium/src/names.rs` | datum consts with fingerprints; Meta/model/finish/sign/attr tables; `StadiumDoors` names (parity test against SeoulNames.luau) | W0 | values exact; Kit reads asserted equal to the djgear copies |
| SA3 plan | `drum/{spans,arch,plan}.rs`, `openings.rs` | `fn spans(d) -> Vec<Span>`; `Arch::{z, underside, line, at}`; `fn drum_plan(..) -> DrumPlan`; `fn openings(..) -> Openings` | SA1-2, SB grid/joints fixtures | dump `opening_spans`, `Arch` (u0, u1, radii, z on samples), `Plan` keeps, `peer_openings` |
| SA4 drum rows | `drum/{foot,roof,screen,column}.rs`, `drum/elevation.rs` (plane emitters for SB) | `fn drum_bay(k, plan) -> ElementOut<()>`; `fn end_screen(s, plan)` | SA3 | rows given Python inputs (1e-9; rows exact count); dropped count |
| SA5 floor | `floor/{slab,ring,inlays,heads}.rs` | `fn audience(k, openings)`, `fn ring_facet(k, ..)`, `fn well_head(spec) -> ElementOut<HeadFacts>` | SA1-3 | rows per element; area closure |
| SA6 entrances | `entrances/{specs,frame,doors,leaves,canopy,lobby_panel,totems,records}.rs` | `fn specs(..) -> Vec<Spec>`; `fn entrance(spec, ..) -> ElementOut<EntranceFacts>`; `fn leaves(spec) -> [Leaf; 4]` | SA3, schema change (§8) | rows and records exact; leaf contract invariants (28, pivots, gate point) |
| SA7 lobby ceiling | `lobby.rs` | `fn lobby_ceiling(panel: &[KeepOut], kit) -> ElementOut<()>` | SA6 | rows (89) |
| SA8 stage, sets | `stage/{wall,deck,guard}.rs`, `djgear/{counter,gear,layout}.rs`, `djsets.rs` | `fn stage(openings) -> ElementOut<StageFacts>`; `fn dj_set(n, ..)`; `fn dj_sets(..) -> DjSets` | SA1-3 | rows; **byte-identical** dj_sets/approach/between (page precision) |
| SA9 tables | `interfaces.rs`, `omitted.rs`, `section.rs` | `fn interfaces(..) -> Table`; `fn omitted(..)`; `built`, DrumRecord, StageRecord | SA3-8 | **byte diff** of the emitted `interfaces`, `entrances`, `omitted`, `StageRecord` blocks against the committed page |
| SA10 checks | `checks/{drum,floor,entrances,lobby,stage,walk,heads,section}.rs`; port `walk_round`, `intrusions` | one `fn check_<id>` family each | all; PR/Towers/Below peers | Python's check lines on the committed page (PASS counts and figures in §4) |
| (SA3b) drum wall | `keepouts.rs` | `fn drum_wall(..) -> KeepOut` | consts (+ roof fact if option a) | invariant: the outer_line polygon equals `drum_line::outer_line` |

## 7. Algorithmic improvements

- Checks rebuild their modules (drum, floor, entrances, stage), which doubles SA's build. In Rust they read cached node
  outputs.
- `drum_checks._check_openings` scans every span against every solid with an angular prefilter, and
  `floor._check_openings`/`_check_lanes` scan every row against every opening or lane (2,215 x 48). Both become
  `keepout::Registry` queries (`spatial::Grid3`) against the `opening-span`, `opening` and `well-lane` keep-outs.
- `heads.match` samples the outline every 0.25 studs. An exact form exists: `poly::difference` of each piece from the
  material union for an island area, and the outline band less the material, other openings and pieces for coverage.
  That gives exact closure, no sampling, and the same JOINT_TOL.
- `walk_round` samples a ring every 0.25 studs. The clearance half is already exact (convex distance). The ring half
  is a distance test against each blocker within the walkway, an exact `poly` convex distance and not a new threshold.
  b5 may keep the sampling for parity.
- `lobby._panel_holes` decodes the whole writer to find the panel. In Rust the entrance node emits the
  `lobby-panel` keep-out.
- `geom._crossing_ys` is O(holes x edges^2) behind a bbox prefilter; `stage._loops` is O(n^2) on 1-2 pieces. Both are
  small, so leave them.

## 8. Visible-change and contract risks (for the director; not decided here)

1. **Door leaves as models.** The schema has one `pivotAttr` per Models row and scalar attrs (`seoul_rows.py:395-416`,
   `SeoulRows.luau:124-126`). OpenPivot and ClosedPivot need a second CFrame attribute: a schema, rows.md,
   `seoul-core::rows` and SeoulRows.luau change. Nothing sets `WorldPivot`, so "GetPivot() == OpenPivot" needs a builder
   rule (set WorldPivot from the pivot) or a PrimaryPart. Kit.StadiumDoors and SeoulNames.StadiumDoors are on
   `b3-65-doors` (a55ddbc3e), not main.
2. **ClosedPivot isn't in the Python** (leaves are only ever parked, on a stack axis turned `mid` from square). The
   figures are from my own stdlib calculation of `stacks()`. Arrival: mid 7.14 degrees, rc 74.34 m. Closed straight
   across at the parked track radius (74.28 and 74.18 m), the leaf's outer corner at t 7.40 m reaches 74.67 and 74.57 m
   against the inner face's 74.36, so it cuts into the frame posts (t 7.35 to 7.65, R_IN to R_OUT). At r,cos(mid)
   (73.70 and 73.61 m) it fits: the corner reaches 74.10 and 74.00 m, 0.27 to 0.37 m clear of the posts (about 0.6 m on
   the axis). Exits: mid 2.49 degrees, rc 72.73 (pier
   shoes), and both fit. Open choices: the closed plane (radius per track), which track takes the middle, LEAF_LAP
   placement, and the open-to-closed motion (a slide plus a 2.5 to 7.1 degree turn). Also: the head track covers only
   the stacks, so closed leaves hang under nothing; leaf glass is Palette Glass but intent 7 says the doors take the
   black glass; leaves carry `s` (Locked/Anchored, harmless for a client CFrame); and they need Atomic streaming
   (`rows.STREAM_ATOMIC`, the default).
3. **Gate check form.** Records are plan (x, y) at GLAZING_R; the runtime Centre is the 3D mean of ClosedPivots. The Rust
   check should measure as the runtime does: 3D, with the gate at the slab top's z. Today's distance is 6 to 7 studs
   against 40.
4. **Show-table identity.** `StageRecord.models` and `DrumRecord.models` are Models indices; StadiumClearance reads the
   former. `built` lists Python module stems with SA+SB counts. Byte identity needs the Python's model and row order
   (floor, drum + SB base, entrances + SB innerwall, lobby, stage) or b5's ruling. Adding 28 DoorLeaf models shifts every
   later Models index, so StageRecord.models changes whatever the order. Under the numerics procedure that is a "fixture
   placement" change only if the platform's parts move. They don't, but the compile's freshness check should still be
   run.
5. **Tower lobbies drive the concourse slab cut** (OPEN_LOBBIES). b6's facade redesign of the lobby halls changes the
   floor's visible cut. SA's floor then depends on `towers.lobby.<T>`, a fact no Rust crate exports yet.
6. **s5 heads have no Rust producer.** Wells, the arrival well, the deck pieces and the step-offs (show-data path)
   come from Python `seoul_below.stadium_heads`; they need a dumped source item until Below is ported.
7. **Drum-wall keep-out top and joint floor** (§5.1): either choice changes which Towers rows fail
   `towers.clear-stadium-envelope`.
8. **Give-up thresholds** (§3) must stay exactly as they are, or slivers and hairline cracks appear or vanish.
