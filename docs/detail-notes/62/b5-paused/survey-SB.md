# Survey SB: the Stadium wall (b5, Rust seoul rewrite)

Read-only survey of the pinned ref (`ref-ps`, main ac3f6854b) `studio/context/`: `seoul_stadium_wall.py` and its
`_wall_{band,base,beams,piers,grid,lines,line_runs,strips,joints,dims,checks,louvres}`, `_innerwall`,
`_innerwall_piers`, `_joints`, `_joint_band`, `_joint_block`, and the generic checks in `seoul_stadium_checks.py`.
Paths below are relative to `studio/context/` unless named. Plan studs unless "m" (archive metres).

## Summary (10 lines)

1. Scope: about 4,000 wall parts plus 34 show runs. Their ArchDomains rows, sampleCounts and strip order reach SeoulShowPlan, StadiumStrips and SeoulRoom, so they are binding and are the exact oracle.
2. Loops: one, the inner wall's CUT_HALVINGS 40 bisection (exact replacement), plus Towers' `plate` halving; no ACCEPT_*; the rest are give-up rules (MIN_PIECE, PIER_MIN_RISE, KIND_NONE, NOTE, WARN).
3. Rust coverage: JointRecord, stone spec with towerkit face/form, RoofDims and MouthPlan (branch) cover the reads; joint_line, drum_line, roof edge/skin consts, wall_dims rest, show-run names and plate/Sink must move to core.
4. Cycle with SC: ring cap, fork saddles and the fork-support check run SC's whole fork layout for `fork_bearings`; a light fact after `roof.mouth` (needing each mouth end's face) breaks it.
5. Keep-outs SB reserves: `wall-pier`, `wall-ring-cap` (SC's knuckles clear it), `stadium-drum-wall` (intent 8's outer-line prism) and `joint-block` with the JointQuad fact the Towers collar and lobby hall read.
6. Flags: pier shoes stand 0.5 outside intent 8's outer line (only the joint line clears them); the ring cap yields to tower stone against intent 8; three blocks share one sourceId.
7. Page parity: about 110 Meta rows have no parts (425 louvre ids, 315 pieces); joint blocks use group `skyscrapers` inside Stadium.
8. Louvre panes (brief 65), radial stack: blades 246.37-249.0 (edge strip from 246.17), glazing 247.97-249.37, ring 248-252, piers 243-253, band z 30-55.
9. Pane choice for the director: (A) one per facet inside the blades (~84 parts, head slot, hides LOUVRE_EDGE) or (B) in the glazing line between blades (~300, no slot, LOUVRE_EDGE stays); both hide RING_LINE, overrun WALL_BUDGET 3992 and need the black-glass datum.
10. Proposal: about 830 nodes in SB0-SB9, after SA's dims, spans, Arch, emitters and entrances, Production's rig envelopes and SC's fork bearings; algorithmic gains are small.

---

## 1. Per module

### seoul_stadium_wall.py (340): the wall's plan, record and emit
- `Plan` (`:165-228`) derives every shared value in metres. It covers:
  - the pier table (`grid.table`), spans (`drum.opening_spans`), the arch (`drum.arch`) and the screens (`joints.screens`);
  - the radii from `wdims`: pier, ring apothems, louvre, joint beam; ring z;
  - `arrival_r` from `ent.jamb_offsets` (`:179-181`);
  - reveal and inset from `seoul_roof_edges`;
  - `shoe_h` (`drum.pier_shoe_top - SLAB_TOP`) and `lift_h`;
  - the joint beams from `stadium.joints_at` (`_joints :211-228`): ends on the flanking grade pier's face or the joint edge, and `z0 = min(top - JOINT_BEAM_H, CONCOURSE_ROOF_TOP)`;
  - `band_z`, `line_t` and `line_w`.
- `Record` (`:232-267`): the models are `Wall%02d`, SECTORS=6 sectors from RING_PHASE, Atomic stream, parent 0. `style()` registers a Meta row (sourceId, "stadium", component, model name) at call time, before any part.
- Emitters:
  - `ray_box` (`:283-292`): a box in a bearing's frame. A side under `drum.MIN_PIECE` is dropped and counted in `rec.dropped`.
  - `facet_quad` (`:295-302`): `parts.prism`.
- `emit` order (`:312-325`): beams, piers, louvres, band, then strips.write. `build` then calls `wall_joints.build` (`:328-333`).
- Outputs:
  - rows;
  - `{WallRecord: {models}}`;
  - `rec.piers`, `rec.saddles`, `rec.louvres` and `rec.strips`, which the checks read.

### seoul_stadium_wall_dims.py (164): shared values (pure)
- Constants: section 2.
- Functions:
  - `pier_bearings` (60 bearings, 6 degrees apart from 0);
  - `pier_r` (outer = studs(outer_apothem)/cos(1.5°) = 252.987; inner = outer - PIER_D);
  - `base_r`, `base_proud`, `louvre_r` (FIN_R0/R1 less 3: 246.367 to 249.0);
  - `ring_beam_r` (apothems 248 to 252), `ring_beam_centre_r`, `ring_beam_z` (55 to 67);
  - `joint_beam_r` (242.987 to 249.367);
  - `joint_line_apothem` (pier_r1 + 0.5 + COPLANAR_SET = 253.507) and `joint_line` (a 60-gon with a facet centred on each pier).
- Readers:
  - the roof's edges (SHOE_REACH_ALONG, pier_bearings);
  - SC's forks (ring, pier, BRANCH_SECTION, SHOE_*);
  - Towers (the joint line);
  - towerkit values (LOUVRE_T, through towerkit).
- Rust coverage:
  - `seoul-core::consts::wall` has the pier grid, SHOE_REACH_ALONG and SHOE_END_REACH_ALONG.
  - `pier_r`, `joint_line_apothem` and `joint_line` are in `seoul-towers/src/joint_line.rs`, which seoul-stadium can't use.
  - The rest (PIER_W, PIER_D, PIER_MIN_RISE, LOUVRE_*, RING/ARCH/JOINT beam sizes, BRANCH_*, SHOE_HALF_ALONG, BASE_HALF_ALONG, base_r, louvre_r, ring_*, joint_beam_r) is missing.

### seoul_stadium_wall_grid.py (123): the pier table
- `_pier` (`:94-109`) gives one row per bearing. Kinds are decided in this order:
  1. KIND_JOINT: inside a joint span. The foot is the joint's ring top, and the row carries the gallery and tower.
  2. KIND_ARRIVAL: one pitch from the arrival axis (264°, 276°).
  3. KIND_ARCH or KIND_NONE: under the arch. The foot is the arch underside + ARCH_BEAM_H. It is NONE when the ring underside minus that is under PIER_MIN_RISE.
  4. KIND_EXIT or KIND_GRADE: an exit within half a pitch gives EXIT.
- The exit name is kept whatever the kind.
- Inputs:
  - `drum.opening_spans`;
  - `drum.arch(ctx).underside`;
  - `stadium.joints_at` → `JointTop(name, record[J_RING][R_TOP])` (`:118-123`).
- Output: `list[Pier(bearing, kind, exit, gallery, tower, foot)]`, 55 built.
- Readers:
  - the wall;
  - the drum Plan's `pier_keep`, `grade_keep`, `shoe_keep` and `stations` (`seoul_stadium_drum.py:470-480`), which is a keep-out use;
  - `seoul_stadium.py:292` (the perimeter columns);
  - `joint_band.band_fronts`;
  - `seoul_towers_ring_plan.py:579` (non-kit, dead).

### seoul_stadium_wall_beams.py (545): the ring beam with its cap, light and ring line; the joint beams; the arch beam
- **Ring** (`_ring :273-291`): per facet k of 120:
  - Oak lengths (`facet_quad` between reveal-offset end lines, parallel to the bay rays), plus a bronze core in each bay-line reveal (`_core :124-131`).
  - A `Kit.Light.Soffit` on the first box every `light_every` facets (`:70-73`). That works out to 3 (chord 13.2, LIGHT_PITCH 36), so 40 lights; this is computed, not read from the page.
  - The cap (`_cap :147-174`): SHINGLE_COURSES=2 courses, each `SHINGLE_T*(c+1)` thick. Pieces are cut every ≤ SHINGLE_MAX=12 along the chord. The ends stop BASE_HALF_ALONG off a fork bearing (parallel to it) or are mitred on the bay ray (`_cap_ends :135-144`).
  - Each course's pieces are kept clear of tower stone by `cut_spans`/`kept` (`:363-410`). Exact r-capsule spans along the chord, with any piece under MIN_PIECE dropped.
  - A raised tile when `(counter*TILE_A + c*TILE_B) % TILE_MOD == 0` on the longest kept piece (`_raised :189-197`). The counter runs over every shingle, cut or not.
  - The RING_LINE strip under the beam centre (`_ring_line :246-262`) runs pier face to pier face (`_line_ends`; a fork saddle's corners via `saddle_corners :93-100`) and is split where the arch passes within the line's depth (`_arch_reach :200-215`).
- **Tower stone** (`tower_stones :295-298`): `seoul_stadium_wall_forks_faces.towers(ctx)[*].outlines_at`. With FACES_FROM_KIT=True this is `seoul_towerkit_face.face_section(spec, z, cuts=False).outlines`. It is read at 6 heights (2 courses × mid, top and tile top) and taken to archive coordinates (`_course_stone :301-303`).
- **Fork bearings** (`:76-79`): `seoul_stadium_wall_forks.fork_bearings`, which runs the full `layout(ctx)`. That emits the roof edges and builds the branches.
- **fork_saddles** (`:82-90`): KIND_NONE rows on a fork bearing with the ring underside minus the foot > MIN_PIECE.
- **Joint beams** (`_joint :414-429`): facets k0..k1 of the joint, apothems = joint_r,cos(1.5°), z (z0, ring top), joint ends at n=0 and n=last. There is a core in each inner reveal.
- **Arch** (`_arch :507-525`): facets arch.k0..k1.
  - `_arch_piece` (`:444-465`): a parallelogram, or, where it meets the ring underside, a clipped polygon through `geom.strip_fill`/`trapezoid_pieces` → `drum.plane_pieces`.
  - `_spring_cut` keeps the end facets inside the spring rays.
  - The ARCH_LINE strip goes under the underside (`_arch_line :489-504`).
  - `_arch_core` between facets.
- Meta ids:
  - `house.stadium.ring_beam.%03d` (k+1), with components beam_oak, beam_core, shingle and raised_tile;
  - `house.stadium.joint_beam.%03d` (joint number 1..3 in joints_at order);
  - `house.stadium.arch_beam.%03d` (k+1).
- Finishes: OAK, BRONZE and SKIN (Stainless) are the roof's swatches through `rows.FINISH_PALETTE`. Flags are LOCKED `s` (TRIM for the raised tile).

### seoul_stadium_wall_piers.py (249): outer piers and fork saddles
- `_pier` (`:223-240`), in the bearing's frame:
  - The bronze shoe (`_shoe :153-169`): PIER_SHOE_MARGIN past the faces (arrival piers: inner and outer only), `shoe_h` tall, with 4 brass bolt-cap cylinders (`w.member`, SHAPE_CYL).
  - On the arch: a bronze saddle first (`_saddle :192-210`) from the sloping arch top to a level top, the foot = that top.
  - The shaft (`_shaft :96-120`): Charcoal below CONCOURSE_ROOF_TOP (`_base_shaft`). Above it, oak halves in `max(1, round(h/lift_h))` lifts with bronze bands in the reveals and a full-height bronze core. Every box goes through `_box` (`:71-82`), which splits round the concourse roof's depth inside R_IN, so the roof runs through.
  - The head (`_head :131-137`): halves and core inside and outside the ring beam faces (`beam_faces :123-128`) up to the ring top.
  - Arrival piers: the shaft reaches the ring top, with a tie (`_tie :140-150`) from the ring beam's outer face to the pier.
- Fork saddle (`_fork_saddle :213-220`): BASE_HALF_ALONG either side over the ring depth, from the arch top to the ring underside.
- Meta ids:
  - `house.stadium.outer_pier.%03d` (n = table index 1..60, so the numbers have gaps), with components pier_oak, pier_core, pier_band, pier_shoe, bolt_cap, pier_saddle, pier_tie, pier_base and pier_base_core;
  - `house.stadium.fork_saddle.%03d` (pier number), component fork_saddle.
- Page: 55 outer_pier ids and 2 fork_saddle ids.

### seoul_stadium_wall_louvres.py (79)
- One blade per FIN_STEP bearing (480 bearings), skipping a bearing with a built pier.
- `spans` (`:43-59`):
  - from CONCOURSE_ROOF_TOP (or a joint beam top over its sweep) to the ring underside;
  - split round the arch (LINE_T under the underside, standing again on `arch_top`);
  - clipped to a screen's floor over the screen facets, which empties them;
  - a piece under PIER_MIN_RISE is skipped.
- `ray_box` LOUVRE_T × louvre_r, plus a LOUVRE_EDGE strip `edge_w` wide on the inner face (`:79`).
- Meta: `house.stadium.louvre.%03d` (i+1), component louvre.
- Page: 425 ids (every non-pier bearing; `style()` runs before `spans`) against 315 LOUVRE_EDGE samples (one per piece). So about 110 or more ids are Meta rows with no part (section 8).

### seoul_stadium_wall_band.py (118): BAND and BASE_GROOVE strips (no own parts)
- `_facet` (`:76-90`): one strip per allowed piece of each facet over `band_z` (27 to 30), LINE_T proud of the base's outer face.
  - It stops at the grade-pier strips (`drum.strip(bearing, w/2 + line_t)`) and the joints' `outside_region`.
  - It stops at the arch (`arch_gap :48-64`, which reads `beams.arch_beam_span`).
  - A piece shorter than LINE_T prints a NOTE and is left out (`:84-86`).
- `_wrap` (`:93-103`): 3 strips round each grade pier (sub keys SIDE_CCW, FRONT, SIDE_CW).
- BASE_GROOVE: one strip per `base.lit_grooves` (`:114-118`).

### seoul_stadium_wall_base.py (207): the drum's fluted Charcoal base (rows on the drum's Record)
- Built by `seoul_stadium_drum.emit` (`drum.py:840`), not by the wall. Per facet, 3 courses (`_courses :87-92`):
  - the kick (SLAB_TOP to `shoe_top`);
  - the fluted panel (to CONCOURSE_CLEAR), as a back slab plus ribs with grooves FLUTE_W wide;
  - the lintel (to CONCOURSE_ROOF_TOP).
- Each course stops at the drum Plan's keep regions (glazing_keep spans, shoe_keep, grade_keep, station_keep) and under the arch hole.
- Station cores (`_core :159-176`). `lit_grooves` (`:186-206`): the 2 middle grooves of 4 per facet.
- Meta: `plan.bay_id(k)`, the archive fascia arc id or `house.stadium.base.%03d`, component `base` (`C_BASE`, `seoul_stadium_drum.py:105`). Cores are `house.stadium.base_core.%03d`, component `base_core`. Models are `Drum%02d`.
- Its inputs are all SA's (drum Plan, Frame, allowed, layer, radial_box).

### seoul_stadium_wall_lines.py (144): the white-line naming contract (pure)
- Roles: from `seoul_show_runs`.
- Runs: WALL_LINE_RUNS. Each drum role has 6 runs (one per sector), the arch 1, the tower ring band 3.
- Sectors: 60° wide, clockwise from 270° (`sector_of :120-123`, boundary to the clockwise side).
- `run_id` = `house.stadium.<role>.%03d`.
- Models: `WallLine<RolePascal><NN>`, stream persistent.
- Strips: Meta (`run_id`, "stadium", "wall_line", model), finish TowerWhite, flags LIT (decor + no shadow), section LINE_W=1.0 / LINE_T=0.2, BAND_H=3.0.
- Readers:
  - `seoul_towerkit_values.py:61`;
  - the towers' ring and ring plan (non-kit).
- Rust: none.

### seoul_stadium_wall_strips.py (114)
- `Strips` gathers `(role, run n) -> [Strip(key=(clockwise place, z, sub), box)]` (`:79-93`).
- `write` (`:95-113`): per role in ROLES (the drum roles but INNER_PIER, then ARCH_LINE) and each run 1..count, one model and Meta, with strips sorted by key. An empty run prints a WARN.
- `band_z`, `line_t`, `line_w`, `band_h`; `edge_w` = LOUVRE_T − 2,COPLANAR_SET (1.16).

### seoul_stadium_wall_line_runs.py (215): publishing the lines (no parts)
- `publish` (`:87-102`): for each run model present (roles order, n from 1), every part gets PartAttrs `ShowDomain = run id` and `ShowSample = row place`. It also produces a domain row (`show_runs.stadium_domain(id, n)`) and `Show.Runs {Model, Run}`.
- Called by `seoul_stadium_wall_fork_runs.build` (SC) after the forks' runs, on `stadium_roles()`: STADIUM_ROLES + RING_BAND, since FACES_FROM_KIT is on.
- `line_checks` (`:170-209`).
- Dead with the kit faces: `tower_roles()`, `add`, `checks` (towers module).

### seoul_stadium_wall_joints.py (132): per kit tower, the joint block and collar band
- `towers` (`:75-92`):
  - the collar: the z=0 stone outline the joint bearing ray hits first (`_collar :60-72`, via `outlines_at(0)`);
  - the shaft: `TK.grade_outline` (form outlines at GRADE_Z);
  - the centre: `TK.centre` (the shaft vertex mean);
  - the bearing: `DL.archive_dir(j.deg)`;
  - the neck: `record[J_CRESCENT]`;
  - the ring: `lines.ring_number(gallery)`.
- Order: `faces.towers(ctx)`, the roof shell's seat order (`seoul_roof.inputs(ctx).towers`).
- `build_towers` (`:100-107`): a fresh `SK.Sink(w, TR.HouseIds(), 0, "JointBlock<key>", persistent)` per tower, then `JB.build` and `JBD.build`.
- `checks` (`:120-132`) runs JB.checks against every section solid but the blocks and bands (`_own :114-117`).

### seoul_stadium_joint_block.py (326): the joint block and the collar opening
- Geometry is pure plan studs about `ctx.root`:
  - The end rays are at bearing ± JOINT_HALF_DEG.
  - `block_pieces` (`:202-218`): convex pieces from the joint line's far exit (`DL.ray_hits(line, 1)`) to the shaft's entry, split on rays through every vertex of the joint line or shaft inside the span.
  - `cheeks` (`:221-226`).
  - `opening` (`:230-241`): `Quad(face_a, face_b, shaft_a, shaft_b, 0, DRUM_TOP)` where the end rays cross the collar (one edge required).
  - `block_z`: JOINT_HEAD + OPENING_FRAME to DRUM_TOP (plan studs).
- `build` (`:256-266`): `seoul_towers_layout.plate` per piece (bands into box plus edge wedges, which halve a band until a box fits), finish towerkit STONE, flags `s`, piece PIECE_COLLAR, part name `JointBlock`.
- Meta: `sink.meta(ROLE, ROLE)` → `rows.meta(ids.next("joint_block"), TR.GROUP "skyscrapers", "joint_block", prefix "JointBlock<key>")` (`seoul_towerkit_sink.py:90-91`). It gives `house.skyscrapers.joint_block.001` for every tower, because HouseIds is fresh per tower. The page holds one such string.
- Chunk models: `"%s_%d"` (`seoul_towerkit_sink.py:42`), so `JointBlock<key>_1`.
- Errors raise ValueError: the shaft inside the joint line, a missed ray, the end rays on two edges.
- Readers of `opening`:
  - `seoul_tower_needle.py:174`, `seoul_tower_gust.py:664`, `seoul_tower_skygate.py:81`;
  - `seoul_towers_lobby_hall.py:58`;
  - `seoul_towerkit_collar.py:69` (the collar removes its stone inside the quad).
- That makes the quad a Stadium → Towers interface.

### seoul_stadium_joint_band.py (329): the RING_BAND round each collar
- Strips LINE_T proud of the collar's z=0 outline (`_face_pieces :215-234`, `DL.offset`, cut LINE_T off the end rays), over `band_z` (27 to 30).
- The cheeks (`_cheek :251-274`) turn along each end ray toward the drum. Each lands on the nearest grade pier's front band plane (`band_fronts :113-122`, `front_of`) whose plane it crosses, else on the arch beam's outer face (`arch_face :140-148`). Over the neck roof the underside lifts to block soffit + SET.
- Returns (`return_strip :151-156`) on the pier's front plane.
- `split` (`:184-192`): pieces into equal strips ≤ one drum bay at GLAZING_R (13.0 studs).
- `clockwise` (`:195-204`): the sample order about the tower centre, from the drum direction.
- `Lines.strip` (`:312-321`): model `WallLineTowerRingBand<NN>` under section model 0, run `house.stadium.tower_ring_band.%03d`, part name `BandStrip`.
- Page sampleCounts: 230, 147 and 148.

### seoul_stadium_joints.py (472): joint geometry and the joints' checks (no rows)
- Regions:
  - `region`, `clear_region`, `outside_region` (`:128-139`): half-plane triples;
  - `exits_of` and `host`;
  - `seam_cut`, `seam_keep`, `concourse_span`, `concourse_regions` (`:190-219`);
  - `lobby_cuts` (`:227-243`), which triangulates and clips the lobby outlines;
  - `arch_springs`;
  - `screen_over` and `screens` (`:256-267`): the joint arc grown to the bay lines, floor = ring top in metres. That is 12 facets per joint, 36 in all.
- `solids` and `hits` (`:279-306`): every section part's plan hull, with a bbox prefilter and `clip_convex` area.
- `checks` (`:451-472`):
  - the record vs dims;
  - the arc clear;
  - the middle lane;
  - the exit lanes;
  - `_check_tower` (`:390-399`), which is skipped for kit towers (`_block_keys`, a KIT_NOTE line);
  - `_lobby_checks` on `seoul_stadium.tower_lobbies` (s4's `design_lobby`).
- Readers: SA's drum, floor, entrances, walk and lobby.
- `stadium.joints_at` itself is `seoul.stadium.joints.all` in Rust (main).

### seoul_stadium_innerwall.py (544) and seoul_stadium_innerwall_piers.py (245)
- Built inside `seoul_stadium_entrances._build` (`entrances.py:745`) through the entrances' `Out`. Models `InnerWall%02d` (6 sectors from 30°), ids `house.stadium.inner_glazing.%03d`.
- `Out.use` takes the Meta's group and component from the id (`_group_role`, `entrances.py:220-224,270-272`): `stadium` / `inner_glazing` or `inner_pier`, placement the model. The INNER_PIER strips set the line contract's Meta directly.
- Per chord of 120 (`build :436-454`):
  - the cuts (`_chord_cuts :309-326`) from the entrance specs' paths, well heads and well cuts;
  - the vertices (`_vertices :332-346`: pier, mullion or open);
  - `_chord` (`:362-383`): infill, kick, posts and heads;
  - `_bay` (`:400-417`): kick, fluted Charcoal base, brass sill, glass, bronze transom and head rail;
  - `_vertex_member`.
- Well cuts (`well_cuts :191-203`):
  - `_cut_end` (`:156-169`) is the **CUT_HALVINGS=40 bisection**: the angle where the wall band stands ROUTE_MIN_STUDS clear of the head;
  - `_off_vertex` then moves the end past a vertex.
- Inner piers (`seoul_stadium_innerwall_piers.py`):
  - one per pier bearing that passes `reasons` (`:203-215`): well-head lane, joint lane, joint clear wedge, wall cut, arrival lobby, against `_site` (`innerwall.py:216-229`);
  - recipe `parts` (shoe plus caps, 3 oak lifts, bronze reveals, head plate);
  - `line_parts`: one INNER_PIER strip per lift.
  - Ids `house.stadium.inner_pier.%03d` (bearing index). The page has 30 standing.
- INNER_PIER runs (`_build_lines :276-283`): per sector, piers clockwise and strips bottom-up. Page sampleCounts 18/9/24/9/24/6 (= 30 × 3).
- Inputs (all SA's):
  - `ent.Spec`s, the `openings` (wells and arrival: other sections' stair wells via `peer_openings`);
  - `ent.well_heads`, `_grown`, `local`, `_frame_poly`, `_archive`;
  - ROUTE_MIN_STUDS, KICK_H, TRANSOM_H, MULLION_W, PANE_T, finishes and flags;
  - `floor.GUARD_H`, `floor.LANE_W`, `facade.radial_rect`.
- Readers of `wall_radius`, WALL_D, SILL_PROUD and CUT_REACH: the floor, lobby, joints and entrances.

### seoul_stadium_checks.py (883; the parts SB uses)
- `kit_detail` (COPLANAR_SET, JOINT_TOL, COPLANAR_TOL; SLIVER_AREA = COPLANAR_TOL²).
- `coplanar` and `solids` (SAT) over a CELL=16 plan hash, used by the wall checks' overlaps.
- `polygon_distance` (inner-pier lanes, well cuts).
- Not used by SB: `intrusions`, `walk_round`, PairSweep.
- Rust has `planar::coplanar`, `geom::sat`, `spatial::Grid3` and `keepout::violations`.

### What SB reads from Towers and Roof, and Rust coverage

| Read | Python | Rust today | Usable from seoul-stadium? |
|---|---|---|---|
| Roof dims (EDGE_W/H, TOWER_EDGE_H, RIB_W/H/PITCH, SHINGLE_T, RAISED_PROUD, TILE_*, NODE_T, BOLT_CAP_*, SHOE_MARGIN, EDGE_LIGHT_T, swatches) | `seoul_roof_dims` | `seoul-core::consts::RoofDims`, `seat::SHOE_MARGIN` | yes |
| JOINT_REVEAL 0.6, CORE_INSET 0.6, LIGHT_PITCH 36, LINE_LIGHT_KIND/FACE, NO_COLOUR, COPLANAR_SET | `seoul_roof_edges.py:92-125` | `seoul-roof/src/edges/consts.rs` (branch b5r-62-p10) | **no**: move to `seoul-core::consts` (one owner, seoul-roof re-exports) |
| PIECE_MAX_OF_PITCH 1.5, RAISED_LIP 0.15 | `seoul_roof_skin.py:114,124` | absent | **no**: add to core |
| Fork bearings | `forks.layout` → `redges.emit` → `geom.branches` (`seoul_stadium_wall_forks_geom.py:247-263`). The rule: a pier bearing is a fork bearing when some mouth beam `covers` it (strictly between its two end faces' bearings, `:206-208`) and at least one of bearing ± PIER_PITCH_DEG is covered too, its radial meeting the beam's axis (`under :211-222`). The end faces come from `end_face` (`:184-191`): the end plate's outer face, or at a ROLE_MEET end the midpoint of the level wedge's leg (`wedges[0].u`, `.f`). | `MouthPlan{axis, stations, ends: [EndFrame{point, dir, plane}], lengths, joints}` (branch) | through SC's fact (section 5). MouthPlan has no explicit end-face point or meet-wedge leg, so either it gains an `end_face: Vec3` per end, or SC confirms `EndFrame.point` equals it. The bearing set itself needs only the end faces and the axis. |
| Tower order (seat order) | `seoul_roof.inputs(ctx).towers` | `ShellData.seats` | only for Python row order; Rust is per element |
| Tower stone at z (cap, collar) | `forks_faces.from_kit` → `towerkit_face.face_section(spec, z, cuts=False).outlines` | `seoul-towerkit::face` over `towers.stone_spec.<T>` | yes |
| Shaft at grade, centre | `towers_kit.grade_outline`, `centre` (`seoul_towers_kit.py:112-122`) | `seoul-towerkit::form` (`outlines_at`) over PlacedForm | yes (centre = vertex mean, trivial) |
| Joint records (ring top, crescent, face, arch spring, opening) | `stadium.joints_at` | `seoul.stadium.joints.all` → `Joint{record: JointRecord}` | yes |
| drum_line: `ray_hits`, `clearance`, `offset`, `angle_of`, `archive_dir`, `wrap` | `seoul_towers_drum_line` | `seoul-towers/src/drum_line.rs` | **no**: move to towerkit or core |
| joint line, pier_r | `wall_dims` | `seoul-towers/src/joint_line.rs` | **no**: move to `seoul-core::consts::wall` (frames-taking functions) |
| `plate`, ccw/clip/hull/area/vec ops | `seoul_towers_layout` | absent | needs a shared home (`poly` covers the ops; plate = an exact strip decomposition) |
| Sink (chunk models, PIECE flags), HouseIds, TR.GROUP | `seoul_towerkit_sink`, `seoul_towers_rows` | absent (the Towers port) | joint block needs a minimal shared writer helper or core rows |
| TowerWhite, LIT, STRIP 1.0 | `seoul_towers_frame_values.py:23-66` | absent | add to core (show-line consts) |
| Show-run names (`*_ROLE`, WALL_LINE_RUNS, STADIUM_RUN_ID, `stadium_domain`) | `seoul_show_runs.py:104-150,193` | absent | add to core (shared by Production, Towers and Stadium) |
| Tower lobbies (s4's design_lobby) | `seoul_stadium.tower_lobbies` | absent | a Towers peer (page) until the Towers port |

Dead under `FACES_FROM_KIT = True` (don't port): `forks_faces.today` and `facade_trim`; `line_runs.tower_roles`, `add` and `checks`; `joints._check_tower` (kit note); `seoul_towers_ring*`'s readers of grid and band fronts.

## 2. Named constants

| Name | Value | file:line |
|---|---|---|
| PIER_PITCH_DEG, PIER_PHASE_DEG, PIER_COUNT | 6.0, 0.0, 60 | `seoul_stadium_wall_dims.py:52-54` (in core) |
| PIER_W, PIER_D | 4.0, 10.0 | `:57-58` |
| PIER_SHOE_MARGIN | SHOE_MARGIN/2 = 0.5 | `:61` |
| PIER_MIN_RISE | PIER_W = 4.0 | `:65` |
| LOUVRE_SETBACK, LOUVRE_T | 3.0, 1.2 | `:68-69` |
| RING_BEAM_W/H, ARCH_BEAM_W/H | EDGE_W/H = 4, 12 | `:73-74` |
| JOINT_BEAM_H | TOWER_EDGE_H = 8 | `:77` |
| BRANCH_SCALE, BRANCH_SECTION | 1.5, (2.4, 4.8) | `:80-82` (SC reads) |
| SHOE_HALF_ALONG, SHOE_REACH_ALONG, SHOE_END_REACH_ALONG | 9.0, 9.5, 14.0 | `:86,91,92` |
| BASE_HALF_ALONG | PIER_W/2 = 2.0 | `:96` |
| COPLANAR_SET | Kit 2,COPLANAR_TOL = 0.02 | `:99`; Kit.luau:2865 |
| PIER_LIFTS | 3 | `seoul_stadium_wall.py:100` |
| SHINGLE_MAX | RIB_PITCH,PIECE_MAX_OF_PITCH = 12 | `:102` |
| SHINGLE_COURSES | 2 | `:104` (SC's knuckle reads it: `knuckle.py:85`) |
| QUARTER_TURN, FULL_TURN | 90, 360 | `:105-106` |
| H_*, C_*, MODEL_WALL "Wall%02d", RECORD_KEY | names | `:75-85` |
| KIND_* , BUILT_KINDS, GRADE_KINDS | names | `seoul_stadium_wall_grid.py:39-47` |
| CAP_SIDES, CAP_QUARTER | (-1, 1), 4 | `seoul_stadium_wall_piers.py:52-53` |
| LEVEL, SIDE_CCW/FRONT/SIDE_CW | (1,0), 0/1/2 | `seoul_stadium_wall_band.py:40-41` |
| FLUTES_PER_BAY, LIT_GROOVES, FLUTE_DEPTH_SHARE | 4, (1,2), 0.5 | `seoul_stadium_wall_base.py:49-52` |
| SECTOR_COUNT, SECTOR_DEG, SECTOR_START | 6, 60, 270 | `seoul_stadium_wall_lines.py:73-75` |
| STRIP_COMPONENT, MODEL, STREAM | "wall_line", "WallLine%s%02d", persistent | `:81-83` |
| LINE_W, LINE_T, BROAD, BAND_H | 1.0, 0.2, 3, 3.0 | `:85-88` |
| WALL_SECTORS, WALL_ARCHES, WALL_TOWERS | 6, 1, 3 | `seoul_show_runs.py:118-120` |
| ROLE / NAME_BLOCK / STREET | "joint_block" / "JointBlock" / 0.0 | `seoul_stadium_joint_block.py:84-88` |
| BLOCK_MODEL, SECTION_MODEL | "JointBlock%s", 0 | `seoul_stadium_wall_joints.py:48-50` |
| NAME_STRIP | "BandStrip" | `seoul_stadium_joint_band.py:83` |
| INNER_WALL_ID, MODEL_INNER_WALL | "house.stadium.inner_glazing.%03d", "InnerWall%02d" | `seoul_stadium_innerwall.py:88-89` |
| WALL_SETBACK, WALL_D, SILL_H, SILL_PROUD, END_POST_W, JOINT_GAP (m) | 0.05, 0.12, 0.05, 0.02, 0.12, 0.005 | `:95-100` |
| MIN_PANEL, CUT_REACH (m), CUT_HALVINGS | 1.0, 1.0, 40 | `:102-104` |
| INNER_WALL_SECTORS, SECTOR_START | 6, 30.0 | `:105-106` |
| FLUTE_PITCH, FLUTE_RIB, FLUTE_D (m) | 0.3, 0.5, WALL_D/3 | `:109-111` |
| INNER_PIER_ID | "house.stadium.inner_pier.%03d" | `seoul_stadium_innerwall_piers.py:74` |
| PIER_W, PIER_D, PIER_LIFTS, REVEAL_H, REVEAL_INSET (inner) | 3.0, 6.0, 3, 0.3, 0.2 | `:85-89` |
| CAP_DEPTHS, CAP_ACROSS | (0.5, 0.85), 0.25 | `:90-91` |
| WALL_BUDGET | 3992 (exact fit: "at the count it builds") | `seoul_stadium.py:239` |
| ITEM_18 | (10000, 14000), reported only | `seoul_stadium_wall_checks.py:47` |

Derived radial stack (studs; computed from the above): pier 242.987 to 252.987; louvre band 246.367 to 249.0 (edge strip 246.167 to 246.367); glazing 247.967 to 249.367 (vertex); ring beam apothem 248 to 252; outer line (plinth) apothem 252.9 (vertex 252.987); joint line apothem 253.507. Heights: concourse clear 26.67, roof top 30, band 27 to 30, ring 55 to 67, cap top 67.8 (CAP_TOP 0.8).

**Tolerances** (to the tolerance table, named):

| Name | Value | file:line |
|---|---|---|
| EPS (= drum.LENGTH_EPS) | 1e-6 m | `seoul_stadium_wall.py:107` |
| drum.MIN_PIECE (drop rule) | 0.002 m | `seoul_stadium_drum.py:154` |
| grid.ANGLE_EPS | 1e-6 deg | `seoul_stadium_wall_grid.py:50` |
| lines.ANGLE_TOL | 1e-6 deg | `seoul_stadium_wall_lines.py:76` |
| BAND_TOL | 1e-3 m | `seoul_stadium_wall_checks.py:48` |
| joints HALF_ANGLE_TOL, ANGLE_EPS, AREA_EPS | 1e-4 deg, 1e-9 deg, 1e-6 m² | `seoul_stadium_joints.py:93-95` |
| joint_block PARALLEL | 1e-12 | `seoul_stadium_joint_block.py:86` |
| JOINT_TOL, COPLANAR_TOL, SLIVER_AREA | 0.01, 0.01, 1e-4 | Kit; `seoul_stadium_checks.py:206-207` |
| innerwall_piers AREA_EPS, CLEAR_EPS | 1e-6 sq studs, 1e-6 studs | `seoul_stadium_innerwall_piers.py:93-94` |
| towers_layout EPS / TR.MIN_LEG | (towers') | `seoul_towers_layout`, `seoul_towers_rows.py:37` |

## 3. Fix-up loops and give-ups

No ACCEPT_* or accepted count exists in these modules (grep). One iterative loop; the rest are rules.

| # | Python | What it does | Rust rule |
|---|---|---|---|
| W1 | `_cut_end` CUT_HALVINGS 40 (`seoul_stadium_innerwall.py:156-169`) | bisects the angle past a well head's extreme where the wall band (radial segment, apothem ± (WALL_D/2+SILL_PROUD)) stands ROUTE_MIN_STUDS off the head | exact: the band's radial segment at angle a first clears `head ⊕ disc(ROUTE_MIN_STUDS)`. Solve per head edge (offset line) and vertex (circle) for the angle where the segment touches, then take the extreme (`poly::offset`, closed form). Keep as a named solver only if parity at 2⁻⁴⁰ is wanted. The standing pier set and the well cuts are discrete outputs (show data, below) |
| W2 | `_off_vertex` (`:172-180`) | moves a cut end past a vertex its post would reach | keep (a deterministic rule) |
| W3 | `seoul_towers_layout.plate` halving (towers' code, used by `joint_block.build`) | halves a band until a box fits between leaning sides | exact strip decomposition (`poly::strip`, box + ≤2 right wedges, as the Roof's C2) |
| G1 | `ray_box` / `kept` / `_less` / `_ring_line` drop pieces < MIN_PIECE 0.002 m (`seoul_stadium_wall.py:286`, `beams.py:404,408,258`, `band.py:73`) | slivers from coincident lines | keep the rule: not emitted, counted (`wall_total_budget`'s "slivers left out") |
| G2 | band NOTE (`band.py:84-86`) | a facet piece shorter than LINE_T isn't built | keep; it's a report note, not a check |
| G3 | louvre piece < PIER_MIN_RISE skipped (`louvres.py:74`); KIND_NONE pier (`grid.py:108`) | item 43's "arch merged into the ring beam" | keep (the user's rule) |
| G4 | Strips.write WARN on an empty run (`strips.py:107-108`) | reporting only | C in the run node (`wall_line_runs_strips`) |
| G5 | joint_block and band ValueErrors (`joint_block.py:149-154,213-215,236-238`; `joint_band.py:266-268`) | the shaft inside the joint line; a missed ray; end rays on two edges; a cheek landing nowhere | blocking C assertions in `stadium.joint.<T>` / `stadium.joint_band.<T>` |
| G6 | ring cap `cut_spans` / `kept` (`beams.py:363-410`) | shingles kept COPLANAR_SET off tower stone (exact capsules, one pass) | a fill against a tower-stone keep-out (already by construction). The direction is open (section 8, flag F2) |
| G7 | joint beam `z0 = min(top − JOINT_BEAM_H, CONCOURSE_ROOF_TOP)`, arch top clipped at the ring underside, lifts `max(1, round(...))` | placement rules | keep |

## 4. Checks

| Log message (prefix) | Tier id, tier | Rust form |
|---|---|---|
| "every pier the grid builds is built" | stadium.wall_piers_built, blocking | C: one pier node per built row (`wall_grid` asserts), P counts |
| "every fork's plate on the ring beam bears on…" | stadium.wall_fork_plate_bearing, blocking | C in `wall_grid` given `fork_bearings` (every fork bearing maps to pier/tie/saddle/arch contact); L contact plate (SC) × support (SB) |
| "no pier, louvre or beam inside an exit's, the arrival's or a joint's clear width below its head" | stadium.wall_exit_clear_width, blocking | span clears reserved as keep-outs first (SA's spans node); C at each wall element's emission + L `keepout::violations` |
| "<span>: a … m lane on its axis … clear of the wall below its head" | stadium.wall_exit_lane, blocking | L vs lane keep-outs (SA/floor) |
| "N louvres, every corner inside the set-back band" | stadium.wall_louvre_band, warning | C in the louvre node |
| "every wall model at most CHUNK parts" | stadium.wall_model_cap, warning | P |
| "the wall's N parts against its budget 3992…" | stadium.wall_total_budget, warning (and group_budget_wall) | P |
| "every white show line run has its strips" | stadium.wall_line_runs_strips, warning | C in each run node |
| "no coplanar overlap among the wall's and the drum's parts" / "no two … interpenetrate" | stadium.wall_drum_coplanar / wall_drum_interpenetrate, blocking | L over contacts(wall element, wall/drum element) via `spatial` (no rebuild; `wall_checks.checks` re-emits drum+wall today) |
| "wall line runs: …" (validate, venue, model names, strips white/LIT/ShowDomain/ShowSample/sampleCount/CHUNK, no stray domain) | stadium.line_runs_{id_format,unique_ids,one_to_one,domain_rows,sample_count,agreed_set,venue,model_names,no_stray_domain,strips}, blocking | C in each run node (its own strips and domain row) + P (venue-wide id uniqueness, agreed set, stray domains) |
| "joint block: X's block clips no stadium part" | stadium.joint_block_clips, blocking | `joint-block` keep-out reserved first; C in every stadium element + L |
| "joint block: … at least COPLANAR_SET … off every stadium part…" | stadium.joint_block_offset, blocking | as above (clearance COPLANAR_SET within JOINT_TOL; bolt caps as discs) |
| "joint K (name) … half-angle …" | stadium.joint_geometry, warning | C in `stadium.joints.all` |
| "K: its arc clear from the concourse to the seam…" | stadium.joint_arc_clear, blocking | `joint-lane` keep-outs (arc pieces, z walk band) reserved by a joints node; L |
| "K's middle: a lane …" / "ExitNN (in K): a lane…" | stadium.joint_middle_lane / joint_exit_lane, blocking | same, L |
| "<tower> (at K): no stadium part at its lobby floor's z…" | stadium.lobby_floor_overlap, blocking | L vs the Towers lobby peer |
| KIT_NOTE, `_check_tower` | (none; skipped for kit towers) | not ported |
| "inner piers: no part below the door head…" | stadium.inner_pier_lanes, blocking | C (`reasons` decide standing) + L |
| "inner piers: N built of 60…" | stadium.inner_pier_count, retired | — |
| "inner piers: every part outside the inner fascia's plane…" | stadium.inner_pier_clear, blocking | C in the pier node |
| "inner pier lines: …runs…" / "…no strip below the door head…" | stadium.inner_pier_lines (warning) / inner_pier_lines_lanes (warning) | C in the run nodes |
| "inner wall: N parts in N models…" | stadium.inner_wall_models, warning | P |
| "every stadium part … off the rig's megacolumns" (SA's section check, applies to every wall element) | stadium.rig_megacolumn_clear, blocking | L: each wall element vs `production.rig_envelopes.all` |
| inner wall well opening and well heads (entrances_checks, SA) | stadium.inner_wall_well_opening / inner_wall_well_heads, blocking | L (SA's survey) |

No check is invented here. The pane rules in section 5 need the director's word before any check reads them ("No invented checks").

## 5. Proposed Rust elements

Keep-out producers come first, fills after. Ids are `seoul.stadium.<kind>.<key>`.

**Keep-out classes SB reserves**

| Class | Reserved by | Solid | Clearance | Must clear it |
|---|---|---|---|---|
| `wall-pier` | `wall_grid.main` (plan strips per built pier: half PIER_W/2 grade, +PIER_SHOE_MARGIN shoe) and `wall_pier.<n>` (shoe, shaft, head, tie solids) | as built | contact (JOINT_TOL); screens stop at the shoe width | SA's drum base, plinth/foot band, end screens; SB band, louvres (skip), panes; SC knuckle (pier head: `knuckle.ground_of`) |
| `wall-ring-cap` | `wall_ring.k<k>` | ring beam ∪ cap envelope (ring apothems, z ring top … +CAP_TOP 0.8) | contact for plates; the knuckle's KEEP_DEPTH is SC's | SC knuckles and plates (plates bear on it); Towers (see flag F2) |
| `structure` (wall) | `wall_joint_beam.<n>`, `wall_arch.k<k>`, `wall_fork_saddle.<n>` | as built | contact | louvres, panes, band, Towers' lobby and ring |
| `stadium-drum-wall` (intent 8, carried as decided) | `wall_envelope.main` (a Stadium primary) | the drum's outer line (`seoul_towers_drum_line.outer_line`: the plinth's 120-gon, apothem 252.9) as a prism from the street to the roof's top skin (S + skin_up) | COPLANAR_SET | every Towers element; exempt are the roof seat's bearer and shoe and the terrace-band collar eaves (the director's classes). The pier shoes reach past this line: flag F3 |
| `joint-block` | `joint.<T>` | block pieces (z block_z) ∪ opening quad prism (0 … DRUM_TOP) | COPLANAR_SET (block_offset rule) | every stadium element (block_clips/offset); Towers' collar subtracts the quad, lobby hall reads it |
| `ring-band` | `joint_band.<T>` | strips LINE_T over the collar face, z 27-30 | COPLANAR_SET | Towers stone between z 27 and 30 must lie inside the z=0 collar outline the band follows (flag F6) |
| `louvre` | `wall_louvre.k<k>` | blades + edge strips | COPLANAR_SET | panes |

**Graph**

| Layer | Node | Inputs | Outputs | Count |
|---|---|---|---|---|
| 0 | consts (core) | Python lines | wall dims rest, roof edge/skin consts, line contract, show-run names | - |
| 1 | `stadium.wall_grid.main` | SA `spans.main`, SA `arch.main`, `joints.all` | `PierTable`; `wall-pier` strips | 1 |
| 1 | `stadium.screens.main` (or in SA's drum plan) | `joints.all` | `Vec<Screen>` | 1 |
| 2 (after Roof layer 2's `roof.mouth.<AB>`) | `stadium.fork_bearings.main` (SC kernel `covers`/`under`) | the mouth plans (end faces, axis), pier bearings, foot_r/z | `Vec<f64>` | 1 |
| 1 (needs the roof's S + skin_up for its top: after `roof.shell.main`) | `stadium.wall_envelope.main` | outer line, shell | `stadium-drum-wall` | 1 |
| 1 | `stadium.joint.<T>` | `towers.stone_spec.<T>` (face z=0), `towers.form.<T>` (grade), `joints.all`, joint line | rows: Meta (`house.skyscrapers.joint_block.001`, group `skyscrapers`, component `joint_block`, placement `JointBlock<key>`) in chunk models `JointBlock<key>_<n>` (Sink `CHUNK_NAME "%s_%d"`, parent 0); `joint-block`; `JointQuad`, cheeks | 3 |
| 2 | `stadium.wall_ring.k<k:03>` | grid, fork_bearings, saddles, arch, stone_spec ×3 (+ Towers exempt keep-outs if F2 says so) | oak, cores, light, cap, raised tiles; RING_LINE strip facts; `wall-ring-cap` | 120 |
| 2 | `stadium.wall_joint_beam.<n>` | grid, joints | rows; `structure` | 3 |
| 2 | `stadium.wall_arch.k<k:03>` | arch, ring dims | rows; ARCH_LINE strip facts; `structure` | ~30 |
| 2 | `stadium.wall_pier.<n:03>` | grid row, arch, ring dims | rows; BAND wrap strip facts (grade); `wall-pier` solids | 55 |
| 2 | `stadium.wall_fork_saddle.<n:03>` | grid row, fork_bearings, arch | rows; `structure` | 2 |
| 3 | `stadium.wall_louvre.k<k:03>` (4 bearings each, ids per bearing) | grid, joint beams, arch, screens | blades; LOUVRE_EDGE strip facts; `louvre` | 120 |
| 3 | `stadium.wall_pane.k<k:03>` (new, brief 65) | louvre, wall-pier, ring, joint beams, screens, SA concourse roof top | black-glass panes | ~84 |
| 3 | `stadium.wall_band.k<k:03>` | grid strips, joints outside regions, arch | BAND strip facts | 120 |
| 3 | `stadium.wall_base.k<k:03>`, `stadium.wall_base_core.<j>` | SA drum plan (keeps from grid), arch | rows in `Drum%02d`; BASE_GROOVE strip facts | 120 + ~60 |
| 3 | `stadium.joint_band.<T>` | `joint.<T>`, grid (fronts), arch face, crescent | the run's strips + its domain row (run = node) | 3 |
| 4 | `stadium.wall_line.<role>.<n>` | strip facts of its run (from the nodes above) | run model rows, PartAttrs ShowDomain/Sample, domain row, Show.Runs row | 31 |
| 3 | `stadium.innerwall_piers.main` | SA entrance specs, openings, well heads, joints regions | standing set + reasons (discrete) | 1 |
| 3 | `stadium.innerwall.s<n>` | SA specs/openings, standing set | bays, mullions, cuts | 6 |
| 3 | `stadium.inner_pier.<n:03>` | standing set | pier rows | 30 |
| 4 | `stadium.wall_line.inner_pier_line.<n>` | inner piers | run rows | 6 |
| 5 | checks (section 4) | element outputs, keep-outs, peers | outcomes | per element |

Total about 830 nodes plus tiles and checks.

**Order against the other surveys**
- **SA before SB:**
  - dims rest: SLAB_TOP, CONCOURSE_*, INNER_FASCIA_R, ARCH_*, JOINT_HEAD, JOINT_HALF_DEG, GRAND_CLEAR, EXIT_HEAD, SLAB_R;
  - drum consts: R_IN, T_EFF, FIN_STEP, FINS_PER_BAY, MIN_PIECE, SECTORS, CHARCOAL, HOUSE_ID;
  - `opening_spans`, `Arch`, `pier_shoe_top`, `Frame`, the emitters (`plane_box`, `plane_pieces`, `parallelogram`, `radial_box`, `layer`, `allowed`, `strip`, `outside_region`);
  - geom (`strip_fill`, `trapezoid_pieces`, `rect`, `clip_convex`), `parts.prism`;
  - entrances (Spec, Out, well heads) for the inner wall.
- **SB's `wall_grid` before SA's drum base, foot band and end screens** (the drum Plan reads the grid: `seoul_stadium_drum.py:454`).
- **Production before SB's wall and joint elements:** `stadium.rig_megacolumn_clear` (blocking, every stadium part the clearance off the rig's megacolumns) means `production.rig_envelopes.all` is reserved before the outer piers, louvres, panes and joint blocks (L against them).
- **SC:** `fork_bearings` comes before SB's ring and saddles. SB's ring and piers (cap and pier-head keep-outs) come before SC's knuckles. SC's fork runs publish order puts the forks' runs first, then the wall lines (page order, P).
- **Roof:** `roof.mouth.<AB>` (branch) before `fork_bearings`.
- **Towers:** `towers.stone_spec` and `form` before `stadium.joint.<T>`. `stadium.joint.<T>` (quad) comes before Towers' collar and lobby hall. `stadium-drum-wall` comes before every Towers element.

## 6. Proposed packages

Oracles are `python3 -I` dumps on the machine pool (`mjob`). Parity means values within 1e-9 with discrete structure exact; show data is exact.

| Pkg | Files (seoul-stadium unless named) | Interface | Depends | Oracle / invariant |
|---|---|---|---|---|
| SB0 consts (wave 0, b5) | `seoul-core/src/consts/{wall,roof_edges,roof_skin,wall_lines,show_runs}.rs`; move `joint_line`, `pier_r` from seoul-towers, `drum_line` helpers to towerkit or core; `src/names/wall.rs` (H_*, C_*, models, keep-out table) | constants + `pier_r(ctx)`, `louvre_r`, `ring_beam_r/z`, `joint_beam_r`, `joint_line(ctx, set)` | W0 | drift tests vs Python lines; joint_line parity (exists in seoul-towers tests) |
| SB1 grid, joints geometry | `src/wall/grid.rs`, `src/joints_geom.rs` | `fn pier_table(spans, &Arch, per_m, &[Joint]) -> Vec<Pier>`; `fn screens(&[Joint], &Frames) -> Vec<Screen>`; `region/clear_region/outside_region`, `seam_cut/keep`, `concourse_regions`, `lobby_cuts` | SA spans/arch, joints.all | `grid.table(ctx)` exact kinds/feet; `screens`, `seam_cut(k)` ×120, `concourse_regions(k)` |
| SB2 beams | `src/wall/{ring,cap,joint_beam,arch_beam}.rs` | `fn ring_facet(k, &WallPlan, &[f64] forks, &[f64] saddles, stones: &[Vec<Outline>; 2]) -> ElementOut<Strips>` etc. | SB0, SB1, SA emitters, towerkit face, fork_bearings | rows by sourceId ring_beam.NNN / joint_beam / arch_beam; `cut_spans` per facet and course; 40 lights |
| SB3 piers, saddles | `src/wall/{pier,saddle}.rs` | `fn pier(row: &Pier, &WallPlan) -> ElementOut<Strips>`; `fn fork_saddle(..)` | SB1, SA | rows by outer_pier.NNN, fork_saddle.NNN |
| SB4 louvres, panes | `src/wall/{louvre,pane}.rs` | `fn louvres(k, ..) -> ElementOut<Strips>`; `fn pane(k, keep: &impl KeepOutSource, ..)` | SB1-SB3, production rig envelopes | louvre: `spans(plan, deg)` ×480 + rows. Panes: invariants once the director picks a placement: no keep-out clash, and panes ∪ screens ∪ piers ∪ joint beams cover the band's opening between z 30 and 55. Any closure rule is the director's to give ("No invented checks") |
| SB5 band, base | `src/wall/{band,base}.rs` | `fn band_facet(k, ..) -> Strips`; `fn base_facet(k, &DrumPlan) -> ElementOut<Strips>`; `lit_grooves` | SB1, SA drum plan | BAND strip boxes and keys; lit_grooves; base rows by bay id |
| SB6 lines, runs | `src/wall/{strips,lines,runs}.rs` | `fn run(role, n, strips: &[StripFact]) -> ElementOut<RunFacts>`; `stadium_domain` | SB2-SB5, SB7, SB8 | **show data exact:** 34 domain rows (ids, sampleCounts below), strip order and boxes per run, PartAttrs |
| SB7 joint block, band | `src/joint/{block,band}.rs` | `fn joint(t, &FaceSection z0, grade: &Outline, &Joint, &Frames) -> ElementOut<JointQuad>`; `fn joint_band(..)` | SB0 (drum_line moved), towerkit, SB1 | `block_pieces`, `cheeks`, `opening`, `samples` per tower; rows |
| SB8 inner wall | `src/innerwall/{wall,piers}.rs` | `fn standing(specs, openings, heads) -> Vec<InnerPier>`; `fn chord(k, ..)` | SA entrances | `piers(ctx, specs, openings)` reasons (exact), `_chord_cuts`, rows by inner_glazing/inner_pier |
| SB9 checks | `src/checks/wall.rs`, `src/checks/joints.rs` | per section 4 | all | Python check lines on the committed page |

Show data at the pinned ref (`SeoulShowPlan.luau`), the discrete oracle:
- base_groove: 20, 24, 24, 24, 24, 20;
- band: 12, 36, 39, 36, 39, 12;
- louvre_edge: 60, 49, 49, 49, 49, 59;
- ring_beam_line: 25, 20, 20, 20, 20, 25;
- arch_line: 30;
- inner_pier_line: 18, 9, 24, 9, 24, 6;
- tower_ring_band: 230, 147, 148.

Readers:
- `seoul_production_client.py:223` → `SeoulShowPlan.Production.ArchDomains` → SeoulRoom (LED walls) and the Hanmadang numerics compile;
- `studio/club/client/StadiumStrips.luau` (ShowDomain/ShowSample);
- `SeoulStadium.luau` (`Show.Runs` → markRuns).

## 7. Algorithmic improvements

- **W1:** replace the 40-step bisection with the exact touch angle (`poly::offset` and closed forms).
- **W3:** the towers' `plate` halving becomes `poly::strip` exact pieces.
- **Wall checks:**
  - `wall_checks.checks` re-emits the drum and the wall on a fresh writer, then runs coplanar and SAT over all of them (`seoul_stadium_wall_checks.py:201-209`).
  - In Rust, run L checks over `spatial::Grid3` contacts per changed element, with `planar::coplanar` and `geom::sat`. Nothing is rebuilt.
- **Joint block checks:** `joints.hits` and `JB.checks` scan every section part per piece with `DL.clearance` (`joint_block.py:293-318`). Index the section's solids once instead and query near the block.
- **Cap stone:** `cut_spans` loops every stone polygon per facet and course; a bbox or `spatial` prefilter per facet helps. `face_section` should be evaluated once per height (6 heights × 3 towers), as the Python memoises.
- **Lookups:** `Plan.pier_at` is a linear scan (`seoul_stadium_wall.py:200-204`); index it by `round(bearing / PIER_PITCH_DEG)`.
- **Already exact:** `cut_spans` (capsules), `kept`, `_half_planes`, and the joint block ray hits.

## 8. Visible-joint and visible-change risks (for the director)

**F1. Brief 65 louvre panes (intent 7).** "One dark pane per facet behind the blades." The radial stack along the ray, in studs:

| Element | Radius |
|---|---|
| Blades | 246.37 to 249.0 |
| LOUVRE_EDGE strip | 246.17 to 246.37, inner face |
| Glazing line | 247.97 to 249.37 |
| Ring beam | apothem 248 to 252, z 55 to 67 |
| Pier heads | from 242.99 inward of the beam |
| Concourse roof top | z 30, out to 247.97 |

Where the panes go:
- **Facets:** 120 less the 36 end-screen facets (12 per joint) is about 84 facets.
- **End screens:** whether the screens' clear glass also turns black is the director's call. Brief 65 names only the fork band and "behind the louvres".
- **RING_LINE:** it sits at apothem 249.5 to 250.5 under the ring beam, outside both placements, so the crowd can't see it under either option.

Option A, inside the blades:
- **Placement:** outer face at apothem ≤ (246.167 − COPLANAR_SET),cos 1.5° ≈ 246.06. One pane per facet from the concourse roof top (z 30) to z 55, ending COPLANAR_SET off the pier side faces (±2.02) and meeting the next facet's pane at the odd bay line.
- **Arch:** the arch beam and ARCH_LINE lie in the ring band (248 to 252), so the panes pass behind them unbroken.
- **Head slot:** the pane's head sits 2 studs inside the ring beam's inner face, leaving a light slot over the cavity. Closing it needs a head piece or the pane carried up in front of the beam's inner face.
- **End returns:** the pane ends at the screen bays need returns out to the screens.
- **Hidden show strips:** the LOUVRE_EDGE strips (inner face) would face the black glass, so the crowd loses that show line. The runs stay in the data, so the show data is unchanged.
- **Parts:** about 84, plus any heads and returns.

Option B, in the glazing line (247.97 to 249.37) between blades:
- **Pieces:** cut COPLANAR_SET off each blade face (blades every 0.75°, about 3.3 studs apart, 1.2 thick), about 3 to 4 per facet, about 300 parts.
- **Head and foot:** the head lands under the ring beam, and the foot stands on the base lintel's top (z 30), so there is no head slot.
- **End screens:** the panes are in plane with the screens, so no returns are needed.
- **Arch:** the panes share the arch beam's radial band. They stop LINE_T under its underside and stand again on its top, as the blades do.
- **LOUVRE_EDGE:** the strips stand about 1.6 in front of the panes, still visible to the crowd.

Both options:
- Option A's foot stands on the concourse roof slab top (SA). Confirm in SA's survey that nothing stands on the slab at 73.7 to 74.4 m.
- Both stop at the pier sides and the joint beams, and are checked against the rig envelopes.
- Add about 85 to 300 parts against WALL_BUDGET 3992, which is set at the exact count; it warns, and a new value needs the director.
- New Palette entry "stadium black glass": the user's yes is given, the transparency comes from the trial; it is a pending datum.
- The louvre count and strip counts must not change, or the show data changes.

**F2. Tower stone and the drum envelope.**
- Today the ring cap yields to tower stone: it cuts shingles COPLANAR_SET off `face_section` outlines.
- Intent 8 has every tower row yield to the drum's outer line, except the roof seat's bearer and shoe and the terrace-band collar eaves.
- Under intent 8 the cap's cut still has to read those exempt classes. Today it reads only stone outlines, never the bearer or shoe, so the shingles cut today may change.
- Which way each class goes is the director's call.

**F3. Outer line vs joint line.**
- The outer pier faces stand on the outer line: pier_r[1] = 252.987 = the outer line's vertex radius.
- Their shoes reach 0.5 beyond it, and the pier faces' corners about 0.05 beyond it.
- Only the joint line (253.507) clears them. A Towers check against the outer line with COPLANAR_SET would let tower rows touch pier shoes.
- The `stadium-drum-wall` row in section 5 carries intent 8's outer line as decided. Whether the keep-out should instead be the joint-line 60-gon, which contains the outer line and is the line the collars are placed on, is the director's call.
- The arrival piers and ties stand outside both lines, though no tower is near them.

**F4. One sourceId for three joint blocks.** `house.skyscrapers.joint_block.001` belongs to all three towers' blocks: a fresh HouseIds per tower (`seoul_stadium_wall_joints.py:104`), with group `skyscrapers` inside the Stadium section. Parity keeps this; distinct ids would be a visible-in-data change.

**F5. Meta rows with no parts.**
- `Record.style` registers Meta before any part, so the page holds Meta rows with no part.
- Known instances: 425 louvre ids against 315 pieces (≥110 bearings with no blade: screen bays, PIER_MIN_RISE), plus every fully cut cap course.
- If the Rust writer emits Meta only for written parts, the Meta table shrinks: a page-parity item for P (decide keep or drop).

**F6. The collar band follows the z=0 outline but stands at z 27 to 30.**
- Any tower stone proud at that height beyond the z=0 outline would clip the band.
- No Python check names this. It needs a Towers-side rule or a keep-out, the director's word.

**F7. Show counts follow geometry the Rust ports may move.** These changes alter show data:
- tower_ring_band (230/147/148): the collar outline from the stone spec, so intent 10's "study is the spec" for Towers.
- inner_pier_line: the standing set from SA's lanes and wells (W1's exact solve must keep it).
- band: grade piers and joint regions.
- louvre_edge: the louvre pieces.

Any such change means a Hanmadang regeneration under the update procedure (`docs/detail-notes/45-precomputed-shows/README.md`).

**F8. Order of the joint ring top.** Joint beam tops, screen floors and the louvres' starts over joints all come from the joint record's ring top (`R_TOP`). Ring-top parity in `seoul.stadium.joints.all` is a prerequisite.
