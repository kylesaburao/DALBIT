# Survey SC: the Stadium wall forks (b5, Rust seoul rewrite)

Pinned ref `ref-ps` (main ac3f6854b), `studio/context/`. Paths below are relative to it unless they start `tools/rs` or
`docs/`. "forks" = `seoul_stadium_wall_forks.py`; `geom`, `ends`, `knuckle`, `give`, `land`, `tie`, `tie_checks`,
`checks`, `faces` = `seoul_stadium_wall_forks_<x>.py`; `runs` = `seoul_stadium_wall_fork_runs.py`.

## Summary (10 lines)

1. The forks are 45 forks, 84 oak branches (6 skipped past end faces), 42 X crossings, 45 top shoes, 3 bronze ties (45 tie pieces, 6 end runs with tower-face shoes) and 6 white-strip show-run models, in 3 mouths (`geom_test:40-42`, `forks_test:93`); all from MouthPlan, wall dims and the tower stone spec.
2. **Roof gap (blocking for P1):** the forks need each mouth end's role (plate or meeting end) and the springer wedges' `u`/`f` points (`geom.end_face:184`, `beam_of:194`). Rust `MouthPlan`/`EndFrame` on `b5r-62-p10` (`seoul-core/src/facts/mouth.rs`) carry neither. They also need the mouth rows split by component (line, line fill, housings, beam, Soffit-lit strips) for the shoe slots and keeps (`forks.keep_of:335`).
3. **Fix-up loops (10):** contact march plus bisection, aim z-settle, `meet` z-fixpoint, `face_shoe` push, tie `fit_end`/wedge bisection, socket `_fit` bisection, `give` 60 halvings, `_axis_of` bisection, the `_slide` secant and the top knuckle's thickness/foot candidates. Every fit runs a row-rounded whole-table solids test (`ends.apart:69`). Each maps to an exact sweep (`keepout` first-clear/cut-linear), a facet-plane hit or a named candidate rule (section 3).
4. **Intent 5 (AIMED), as a construction rule:** per end run, two candidates in order. Candidate 1 is the chord's line, kept iff its exact first stone contact is an upright facet, the contact z ≤ SHOE_BAND_Z + plate height (`land.py:116`), and the closed-form plate is whole on that one facet: all nine back points have that facet as their nearest stone and stand at least SET off it, which allows for a lean. Candidate 2 is the drum-face re-aim. On the pinned built towers the Python keeps all six runs straight (b3's `gf-landreal.log`), but two plates straddle a facet (gaps to 0.141 and 0.158) and one sits at z 67.5 to 73.3. No single rule gives the test's AIMED set there: director/b3 call (section 8.1).
5. **Intent 7 (black glass), the cells from lattice facts:**
   - per crossing C_i: a bottom triangle (`foot_i`, `foot_i+1`, `C_i`) and a top triangle (`land_i`, `land_i+1`, `C_i`);
   - per interior fork, a diamond that the tie chord C_i to C_{i+1} splits into a lower half at the foot and an upper half at the landing;
   - so 42 + 42 + 2x39 = 162 planar triangles and 324 glass wedges, plus beads (section 1a);
   - the 6 mouth-end cells have no member on their outer side, and that boundary needs the director's word.
6. Glass planes:
   - bay triangles lie in a plane normal to the pair's `Pair.n`;
   - diamond halves lie in the plane of the two branch axes meeting at that foot or landing (`knuckle_plane`'s n).
   - Each pane is clipped by its bounding members' side-face half-spaces (poly half-plane clip), then against the fork, tie, Roof-mouth and bearer keep-outs.
   - "On the inner faces" puts the panes against node plates, strips, caps and uplights. A depth inside the branches' section is a difference that needs the director's word.
7. **Roof's fork rules:** the panes must sit in `WallFork*` models (or they fall under OPEN_BAND_MIN 20 against the roof) and need a new peer class and rule. `roof.wall-forks-roof` (1.553) and `-towers` (4.008) test against the forks' own measured clearance (`ForkClearances`, `roof.forks.main`), so they can never fail. rust-roof §10 ruling 6 keeps the Python's semantics "until Stadium is ported", and this port ends that, so the director rules now.
8. Show data (binding): fork runs `house.stadium.fork_line.001-006` → `ArchDomains` (→ `SeoulShowPlan.Production.ArchDomains`), `Show.Runs`, and the part attrs ShowDomain/ShowSample, which StadiumStrips reads. Sample counts depend on the strip pieces (give gaps, MIN_LEG drops), so they must stay exact.
9. Elements: about 200 nodes in `seoul-stadium::forks`: lattice, then foot/shoe, then branches, then tie land (face_cuts to Towers early), then nodes, then tie, then strips/runs, then glass. The keep-outs are new classes `fork` (the glass too) and `fork-light`, and the forks read the Roof `structure`/new `mouth-trim` and Towers `bearer`.
10. Seven packages, P1, P2a, P2b and P3 to P6 (P6 the glass, after the director's answers). Oracles: pure geometry to 1e-9; bisection-fitted values only to FIT_TOL 1e-3, because Python fits against row-rounded parts. Fork part budget FORKS_BUDGET 4089 (`seoul_stadium.py:240`); the glass adds about 330 to 810 parts.

---

## 1. Per module

**`seoul_stadium_wall_forks.py` (698): orchestration, layout, rows.**
- What it does: `layout(ctx):255` memoises `_layout:364` on the roof shell. `_layout` re-emits the roof's edges into a scratch writer (`redges.emit`, wall shoes on, no spine curves) to get each mouth's line rows (`line_rows:330`) and keep set (`keep_of:335`). It then runs geom's beams, branches, pairs, ups and crossings. Per fork (pier order) it fits the foot knuckle (`knuckle.foot`). Per landing, sorted by (mouth key string, along beam) at `:390`, it builds the shoe and top knuckle. It then computes give gaps (`:402`) and the tie (`_tied:447`, `_tie:461`, `_fit_nodes:497`).
- Its outputs and readers:
  - `fork_bearings:232`: SB's `seoul_stadium_wall_beams.py:79` (cap stops) and `seoul_stadium_wall_checks.py:70`.
  - `face_cuts:281`: plate rects per tower, read by `seoul_tower_gust.py:369`, `seoul_tower_needle.py:241` and `seoul_tower_gust_interior.py:372`.
  - `fork_clearances:695`: the Roof checks.
  - `checks:689`.
- Inputs:
  - Roof: `roof.inputs(ctx).shell`, `redges.emit`/`Mouth`/`EndFrame`/`Record`; `rdims` OAK, BRONZE, BRASS, EDGE_LIGHT_T, OPEN_BAND_MIN, UPLIGHT_KIND.
  - Wall dims: `ring_beam_centre_r`, `ring_beam_z`, `ring_beam_r`, `pier_r`, HALF_FACET, PIER_W, pier_bearings, PIER_PITCH_DEG, SHOE_REACH_ALONG, SHOE_END_REACH_ALONG.
  - `seoul_towers_frame_values` STRIP, WHITE, LIT; `seoul_plan.CHUNK`; `ctx.root`; `ctx.xy` (frame turn, `frame_of:249`).
- Rows. Models `WallForks%s%02d` (Atomic, CHUNK chunks, `Out:556`) and `WallForkLine%s%s` (Persistent). Group `stadium`. Emit order per mouth in `edge_plan.mouths` order (`emit:579`):
  - forks: base, caps, uplight housing with `GardenUplight` light face Top, knuckle, sockets, then that fork's branch pieces and fills (`_emit_fork:596`);
  - nodes (`_emit_node:621`), shoes (`:632`) and ties (`:641`);
  - line strips (`_emit_lines:658`): Ccw then Cw, bearing order from the first end face, each branch foot to top, outer face first.
- Meta sourceIds:
  - `house.stadium.fork.%03d`: the pier number in pier_bearings, 1-based.
  - `house.stadium.fork_node.%03d`: the global crossing index in `lay.pairs` order (pier-bearing order across mouths, not per mouth).
  - `house.stadium.fork_shoe.%03d`: the global index in `lay.shoes` sorted order.
  - `house.stadium.fork_tie.%03d`: running across mouths. An end run's shoe takes its run's id.
- Components (`FAMILY:134`): fork_branch, fork_fill, fork_node_plate, fork_packed_plate, fork_bolt, fork_tenon, fork_socket, fork_socket_cheek, fork_knuckle, fork_base, fork_uplight, fork_top_shoe, fork_line, fork_tie, fork_tie_fill, fork_tie_shoe, fork_tie_seat.
- Finishes and flags: Oak, Fin (bronze) and Brass from Palette; strips are `SeoulTowers/TowerWhite`, decor and no-shadow (LIT). Structural parts are `s`; caps, tenons and the housing are decor.

**`_geom.py` (398): the pure lattice.**
- Frame:
  - `plan_dir`, `bearing_of`; `beam_of:194` builds the axis polyline: the end face, `lengths[0][0]`, every `joints[].at`, `lengths[-1][1]` and the far end face.
  - `end_face:184` is `e.face`, or for ROLE_MEET the middle of `wedges[0].u` to `wedges[0].f`. `spring_from`/`spring_to` are `wedges[0].f` and `wedges[1].f` of each end.
- `branches:247`: per pier bearing under a beam (`covers:206`), the foot at (foot_r, foot_z) and two branches to ±PIER_PITCH_DEG. `under:211` lands each where the radial meets the axis (ray_hit), EDGE_H/2 down along `level_up` (UP on the springing segments); otherwise the branch is Skipped.
- `pairs:295`: matches (key, pier, to) against (key, to, pier) at round 6. The through branch is the ccw riser. n = unit(a×c), turned outward along the radial at the closest-points midpoint (`closest:285`).
- `up_of:318` and `crossing:359`:
  - `_cut:343`: the stopped branch ends on the through branch's side face, with an oak wedge.
  - Two node plates per side, COPLANAR_SET off the proudest face; `_packs:387`; 4 caps and 2 tenons per side.
- `write:145` turns a spec (Bar/Tri/Box/Cap) into a row (seoul_towers_rows member, right_triangle, box, cyl).

**`_ends.py` (432): the top shoe.**
- `features:141`: the underside stretches (end plate, springer, each oak length's bottom face).
- `envelope:164`: the lowest feature per stretch, splitting at crossings of features.
- `pieces:223`: one piece per stretch. Adjacent pieces are pulled apart at a plan bend by 2,reach,tan(φ/2)+SHOE_REVEAL.
- `shoe:317`: ±SHOE_HALF_ALONG in the roof's 3-D axis measure (`along_3d:105`, `under_along:117`, `_axis_of:399`), EDGE_W/2−SHOE_SET across. Bottom is SHOE_T under the lowest top. Each piece is slotted round the line rows (`slot:293` via `_reach_across:278`, SLOT_REVEAL) or raises. Caps at `caps:415`; anchor mid-cheek on the branches' side.
- `apart:69` is the shared solids test. It writes specs to a RowWriter and runs `seoul_stadium_checks.solids`.

**`_knuckle.py` (579): feet and top knuckles.**
- `foot:460`:
  - Plate (`_plate:434`, BASE_T, bounded by `forks.plate_of:310`) with 4 caps.
  - Knuckle plane (`knuckle_plane:140`: n = dirs[0]×dirs[-1], turned up). Body (`_body:255`: rectangle, side wedges, under-wedge) and arms (`_arm:197`). Housing (`_housing:276`).
  - Asserts the body is inside the plate and apart from the caps and housing, and every arm is seated (`_seated:296`).
  - `_fit:358`: the socket start s, the same for all branches. It bisects FIT_STEPS between lo and FIT_MAX against fixed specs plus `_keep_out:409`: boxes for the ring-beam top with cap (CAP_TOP) and the pier head, from `ground_of:320`.
- `top:513`: the same knuckle mirrored through z=0 (`flip_spec:489`), hung from the shoe's bottom. `_slide:542` is a secant along the cheek run. Candidates are t in (KNUCKLE_T, W/3, W/4) × foot in (FOOT_W, ARM_W), first fit wins (`_top_at:562`). Each socket keeps its keep distance from the roof rows (`clear_of:332`, `rc.convex_distance`).
- `socket:122`: a base plus 4 cheeks.

**`_give.py` (116): where a branch gives way to a tower member.**
- `member_solids:41`: SKY GATE's tip bearer and knee brace (`seoul_towers_roof_brace.bearer_of`, built under `seoul_face_cuts.placing`) as roof-check Solids.
- `gaps:88`/`_reach:76`: 60 halvings of `convex_distance` find where the bar (W × GIVE_DEPTH) comes within SET. A cut that reaches a piece end raises. `split:103` applies the cuts.
- Docstring: fork 053 at the knee brace.

**`_tie.py` (460): the bronze tie.**
- Line: chords from crossing centre to centre. `chord_up:96` sums the normals and squares the sum to the chord.
- `split_packs:167`: a side pack under the tie splits COPLANAR_SET over the tie's top (`top_of:160`, `_edge_values:146` slab clip).
- `fit_end:233`: per half, bisect the least s where the half bar is clear (`ends.apart`); a half block, and wedges by `_most:223` bisection. `open_corner:265` gives the INFO sliver. `tabs:297` grows the plates past the end points.
- Tower end:
  - `meet:349`: a plan ray to the facet, with a z fixed point over FIT_STEPS.
  - `face_shoe:412`: the plate is square to the facet's level normal, the seat wedge square to the tie, 4 caps. The push loop at `:434-444` moves the plate until its back corners stand SET off the outlines and trim.
  - `back_corners:455`.

**`_land.py` (172): the end-run landing rule (intent 5).**
- `contact:84`: march MARCH=TIE_W, then bisect FIT_STEPS to FIT_TOL; level iff stone SET under and none SET over.
- `land:111`: keep the straight line iff the contact is upright and its z ≤ SHOE_BAND_Z + plate.sy, else `aim:141`.
- `aim:141`: `_drum_point:126` is the shaft's drum facet hit from the shaft centre toward the root, ±AIM_OFF along the facet on the run's side. It settles z over FIT_STEPS until the plate bottom is at SHOE_BAND_Z, then re-asserts an upright contact.
- `segment_gap:162`.

**`_faces.py` (140): the tower-face seam.**
- `towers:70` returns `from_kit` (FACES_FROM_KIT True `:59`).
- `kit_face:105`:
  - `outlines_at = face_section(spec, z, cuts=False).outlines`; trim = none;
  - `distance = section_distance(face_section(cuts=True))`, for checks only;
  - `shaft_at = spec.form.outlines_at`.
- `today`/`facade_trim`/the trim path are dead (`:80-97`, `:124`).
- Shared: SB's `seoul_stadium_wall_joints.py:85` and `wall_beams.tower_stones` read `outlines_at`.

**`_checks.py` (536), `_tie_checks.py` (349): on built rows (section 4).**
- `fork_clearances:154`: the least distance from family rows to Roof rows outside RoofMouth*/RoofTowerEdge*, and to RoofTowerEdge*. REACH when a section is absent.

**`_fork_runs.py` (199): the show runs.**
- Per mouth (beams order) × FAMILIES (Ccw, Cw): run id `house.stadium.fork_line.%03d` (`run_id:77`), model = the line model.
- `samples:87`: a strip mirroring the previous one (same size, centres FACE_GAP apart, `math.isclose` on rows) shares its sample.
- Writes PartAttrs ShowDomain/ShowSample. Returns `{ArchDomains: stadium_domain(id, max sample) + wall line domains, Show: {Venue, Runs: [{Model, Run}] + wall line runs}}` (`build:115`); SB's `line_runs.publish` is appended here.
- Readers: `seoul_production_client` exports ArchDomains to `SeoulShowPlan.Production.ArchDomains`; `SeoulStadium.luau` markRuns; StadiumStrips.

**`seoul_roof_fork_rules.py` (112).**
- Classes: PEER_FORK/PEER_FORK_SHOE (`in_family:94`, model prefix `WallFork`, component `fork_top_shoe`); ROOF_MOUTH_BEAM/TRIM/TOWER_EDGE (`roof_class:85`).
- `rule:102`:
  - shoe to beam: contact ≤ JOINT_TOL;
  - shoe to trim: LINE_REVEAL (slack FIT_TOL);
  - other family rows to the mouth: strictly > JOINT_TOL;
  - to the tower edge: the measured `tower_edge`; to other Roof rows: the measured `rib`.
- Applied in `seoul_roof_checks_clearance.rule_of:54-60`. Non-family Stadium rows get LBL_DRUM at OPEN_BAND_MIN (`:61-63`).

## 1a. Brief 65's black glass: the cells from the fork geometry (intent 7)

### Facts the cells read

Every cell is derived from Layout facts already computed. Nothing is sampled.
- `Branch.foot`/`Branch.land` and `geom.direction`; `foot_end`/`top_end`, the socket faces.
- `Pair{through, stopped, n, ct, cs, gap}`; `Crossing.centre` = (ct+cs)/2.
- The tie chords `C_i` to `C_{i+1}` (`forks._tie:474`), and `Fork`/`Landed` with their knuckle planes.
- `land` depends only on the landing bearing (`geom.under:211`), so the two branches landing at one bearing meet at one point. The two branches leaving one foot meet at the junction.

### Cells, per mouth with forks F_1..F_m, crossings C_1..C_{m-1} (pair i joins F_i and F_{i+1})

| Cell | Vertices (axis level) | Bounded by | Plane | Count |
|---|---|---|---|---|
| Bottom triangle B_i | foot(F_i), foot(F_{i+1}), C_i | through(i) foot→C_i; stopped(i) low piece and its oak fill (`Crossing.low`); ring beam top and cap between the feet; the two foot assemblies (sockets, arms, body, housing) | normal `Pair_i.n`. Both branches are ⟂ n, their depths overlap by H − gap ≥ 0.59 (gap ≤ 4.211, b3 `green-forks.md:2`); the pane depth is a director's value inside that overlap | 42 |
| Top triangle U_i | land(F_i), land(F_{i+1}), C_i | through(i) C_i→land(F_{i+1}); stopped(i) high piece and fill; edge beam underside between the landings, i.e. the top shoes (±SHOE_HALF_ALONG), top knuckles and sockets | normal `Pair_i.n` | 42 |
| Diamond lower half Dl_i (i=1..m−2) | foot(F_{i+1}), C_i, C_{i+1} | stopped(i) low piece; through(i+1) foot→C_{i+1}; the tie chord i (TIE_W across) | the plane of the two axes leaving F_{i+1}: normal = `knuckle_plane(dirs, ups).n` of that fork (`knuckle:140`); both axes lie in it exactly. C_i and C_{i+1} lie gap/2 off it | 39 |
| Diamond upper half Du_i | land(F_{i+1}), C_i, C_{i+1} | through(i) C_i→land; stopped(i+1) high piece; the tie chord | the plane of the two axes arriving at land(F_{i+1}): the top knuckle's plane n | 39 |
| End cell E (two per mouth) | foot(F_1), C_1, land(F_1) and the beam's end face / tower | one branch from each of pair 1, the tie's end run; outer side open | open item | 6 |

### Pane outline (exact, no search)

Intersect the cell's plane with each bounding member's side-face half-space. A side face is the plane through the axis spanned by the direction and its up, offset ±W/2 along `across = unit(up × dir)` (TIE_W/2 for the tie), moved out by the bead's seat. This is a convex polygon from a `poly` half-plane clip; the cell is a triangle, and the clip gives a triangle with its apices truncated. The apex hardware is then removed by keep-out queries, not by search:
- node oak fills and packs at C_i;
- the knuckle body, arms, sockets and uplight housing at the foot, and the knuckle and sockets at the landing;
- the shoe pieces;
- the Roof mouth `structure`/`mouth-trim`/`line-front`, and the Towers `bearer` near fork 053.

The clearances are the named ones: JOINT_TOL contact or COPLANAR_SET no-touch against members, LINE_REVEAL against `fork-light` and `mouth-trim`.

### Parts

- Each planar polygon is cut into right-triangle wedges (`geom.Tri` → `seoul_towers_rows.right_triangle`): a triangle splits along the altitude from the vertex opposite its longest edge, giving 2 wedges. A truncated apex adds a wedge or box.
- Beads: one thin bronze bar along each pane edge on the bounding face, 3 per triangle if every edge gets one (486). The bead section and the pane thickness are new values the director or b3 names, as is the glass finish (the new Palette entry).
- Panes go in `WallForkGlass<AB>NN` (family prefix `WallFork`), with a new component `fork_glass`/`fork_glass_bead` and a new peer class and rule in the Roof's fork rules.
- The louvre band's panes are SB's (`seoul_stadium_wall_louvres.py`); the door leaves take the same glass (SA, intent 11).

## 2. Named constants

| Name | Value | file:line |
|---|---|---|
| W, H (BRANCH_SECTION = RIB_W,RIB_H × BRANCH_SCALE) | 2.4, 4.8 | geom:61, wall_dims:80-82 |
| SCALE (BRANCH_SCALE) | 1.5 | geom:62 |
| NODE_SIDE, NODE_T | 3.9, 0.75 | geom:63-64 |
| BOLT_D, BOLT_H (node) | 0.6, 0.3 | geom:65 |
| BOLT_AT | 1.35 | geom:66 |
| TENON_W, TENON_AT, TENON_PROUD | 0.6, 0.975, 0.9 | geom:67-69 |
| PACK_MIN | NODE_T 0.75 | geom:70 |
| COPLANAR_SET (Kit.Detail) | 0.02 | geom:71 |
| FULL_TURN | 360 | geom:74 |
| FAMILY, GROUP "stadium", FORK/NODE/SHOE/TIE_ID | above | forks:134-143 |
| STRIP_W (towers STRIP) | 1.0 | forks:160 |
| STRIP_T (EDGE_LIGHT_T) | 0.2 | forks:161 |
| STRIP_END | 1.2 | forks:162 |
| GIVE_DEPTH | 5.2 | forks:163 |
| STRIP_CLEAR | NODE_SIDE/√2 + 1 ≈ 3.758 | forks:164 |
| BRIEF_PARTS | (10000, 14000) (retired INFO) | forks:165 |
| REACH = FRONT_DEPTH = OPEN_BAND_MIN | 20 | forks:166, 176; roof_dims:106 |
| SHOE_REACH, SHOE_END_REACH | 9.5, 14.0 | forks:168-169; wall_dims:91-92 |
| SHOE_HALF_ALONG | 9.0 | wall_dims:86 |
| LINE_REVEAL (= COPLANAR_SET) | 0.02 | forks:170 |
| PLATE_SET | 0.02 | forks:171 |
| END_CLEAR | 3.6 | forks:172 |
| KEEP_NEAR | 33.6 | forks:173 |
| BEAM_KEEP (JOINT_TOL + FIT_TOL) | 0.011 | forks:174 |
| ends SHOE_T | 1.2 | ends:54 |
| SHOE_SET | 0.02 | ends:55 |
| SHOE_BOLT_D/H | 0.4, 0.2 | ends:56 |
| CAP_ROOM | 0.8 | ends:57 |
| SHOE_REVEAL (JOINT_REVEAL) | 0.6 | ends:58 |
| SLOT_REVEAL | 0.02 | ends:59 |
| STUB | 19.2 | ends:60 |
| FIT_MAX | 28.8 | ends:62 |
| BASE_T | 0.75 | knuckle:73 |
| KNUCKLE_T | 1.2 | knuckle:74 |
| TOP_THINNER | (0.8, 0.6) | knuckle:75 |
| ARM_W | 1.2 | knuckle:77 |
| SOCKET_WALL (PIER_SHOE_MARGIN) | 0.5 | knuckle:78 |
| SOCKET_BASE | 0.75 | knuckle:79 |
| SOCKET_DEPTH | 2.4 | knuckle:80 |
| FOOT_W | 2.0 | knuckle:81 |
| TOP_FEET | (2.0, 1.2) | knuckle:82 |
| CAP_TOP | 0.8 | knuckle:85 |
| KEEP_DEPTH (EDGE_H) | 12 | knuckle:86 |
| KEEP_REACH (PIER_D) | 10 | knuckle:87 |
| TIE_W, TIE_H | 1.2, 2.4 | tie:76 |
| SEAT_WALL | 0.5 | tie:78 |
| tie SHOE_T | 0.75 | tie:79 |
| SHOE_LIP | 1.0 | tie:80 |
| tie BOLT_D/H | 0.4, 0.2 | tie:81 |
| SHOE_BAND_Z | 74.0 | land:51 |
| AIM_OFF | 1.21 | land:52 |
| MARCH | 1.2 | land:53 |
| FAMILIES, FACE_GAP, FACES | (Ccw, Cw), 5.0, 2 | runs:55-57 |
| FORKS_BUDGET, BUDGET_LIMIT | 4089, 1.5 | seoul_stadium.py:240, 245 |
| UPLIGHT_W/D/H | 1.2, 0.8, 1.0 | roof_edges:119 |
| EDGE_W, EDGE_H | 4, 12 | roof_dims:52 |

**Tolerances (the tolerance table):**

| Name | Value | Where |
|---|---|---|
| geom PARALLEL | 1e-9 | geom:75 |
| JOINT_TOL | 0.01 | forks:167 |
| FIT_TOL (redges) | 1e-3 | tie:83, checks |
| tie MIN_LEG (MIN_LEG + FIT_TOL) | 0.011 | tie:84 |
| tr.MIN_LEG | 0.01 | ends:63 |
| FIT_STEPS | 20 | ends:61 |
| knuckle TOUCH | 1e-6 | knuckle:88 |
| give HALVINGS | 60 | give:38 |
| checks PARALLEL (= FIT_TOL) | 1e-3 | checks:58 |
| RIGHT_TOL, UNIT_EPS | 1e-6, 1e-3 | towers_rows:41, 38 |
| PENETRATION_TOL (COPLANAR_TOL) | 0.01 | stadium_checks:208 |

## 3. Fix-up loops and give-ups → rules

| # | Python | Fixes | Rust rule (by construction) |
|---|---|---|---|
| L1 | `land.contact:84`: march by TIE_W, then 20 bisections | the run's first stone contact | Exact line/stone hit. The kit face is a set of planar facets per z-band: prism facets of `form` blocks, proud pieces' vertical facets and their level tops and bottoms, NEEDLE's fin law plane. Take the least t over the facet-plane hits inside their facets. The facet kind (upright or level) is known directly, so the SET probe is gone. Uses `seoul-towerkit` face data and `geom`. |
| L2 | `land.aim:141`: z settle over 20 steps | plate bottom at SHOE_BAND_Z | Keep a named 1-D solve (bracketed secant on the plate bottom against z; the drum face is a prism, so it is near-linear). Assert convergence and an upright contact (C). |
| L3 | `tie.meet:349`: s fixed point | hit height where the outline varies with z | Same exact facet hit as L1 (one function). |
| L4 | `tie.face_shoe:434-444`: push loop | plate back SET off the outline and trim | Closed form. The plate stays upright and square to the facet's level normal. Push = the least SET-offset over its back corners against the hit facet's plane. On a leaning facet the far corners stand off by the lean (`tie_plate_gap_info` reports it). Intent 5's whole-on-one-facet test: every one of the nine back points has the hit facet as its nearest stone, and the nearest point stands exactly SET off (gaps ≥ SET − FIT_TOL), as `land_test:196`. Trim is empty with kit faces, so drop `_proud`. |
| L4a | `land.land:111` straight/aim choice | which end runs re-aim | Candidate rule (summary 4): the straight line only if upright, contact z ≤ SHOE_BAND_Z + plate.sy, and whole on one facet; else the aim, then assert its own test (upright, bottom at SHOE_BAND_Z, whole). The whole-facet condition is new (Python asserts it only in `land_test`), so this changes outcomes (section 8.1). |
| L5 | `tie.fit_end:233` `_least`/`_most` bisections through `ends.apart` (rows, whole solids check) | each half's stop on the node parts; wedge length | Exact first contact of the half bar swept along `out` against the node's convex solids (`keepout` first-clear along a direction with prepared `geom::sat` solids). Wedge: the exact largest length clear, from the Tri's linear growth along -out, as a sweep. |
| L6 | `knuckle._fit:358` bisection on the socket start | sockets, arms and stubs clear of the fixed parts, each other and the roof keep | Every group moves linearly in s, so each (group, fixed) and (group, group) pair is blocked on an exact s-interval (SAT on a linear motion). The answer is the least s ≥ lo beyond every blocked interval, plus a monotonicity assert. Fixed set: the forks' own parts and the ring/pier boxes, then Roof `structure`/`mouth-trim` keep-outs with BEAM_KEEP/LINE_REVEAL as the consumer setback. |
| L7 | `knuckle.top:528` thickness × foot candidates | first knuckle that fits under the cheek | Keep as a literal candidate rule (like rust-roof B7). Record the chosen (t, foot) per shoe as a fact; the oracle compares it exactly. |
| L8 | `knuckle._slide:542` secant | foot centre under the arms | Closed form (exactly linear in the slide). Assert the miss ≤ TOUCH. |
| L9 | `ends._axis_of:399` bisection | inverse of `under_along` | Exact: `under_along` is piecewise linear per axis segment, so invert per segment. |
| L10 | `give._reach:76`, 60 halvings of `convex_distance` | branch stops SET short of the bearer | The Towers bearer element reserves a `bearer` keep-out inflated by COPLANAR_SET. The branch piece (W × GIVE_DEPTH bar) is cut with `cut_linear` against it: an exact interval. "Reaches the piece end" becomes a blocking assert at source. |
| L11 | `ends.pieces:223` reveal widening | pieces at a bend | Keep (one deterministic pass). |
| G1 | raises: `slot` no cheek, `caps` no room, `foot` past plate, `_body` no body, `top` none fits, `aim` doesn't settle, `face_shoe` None, `give` cuts off, `fit_end` meets at reach | all give-ups | C assertions at source (blocking element errors). |
| G2 | `_tied:454` NOTE when fewer than 2 crossings | no tie | Keep as a NOTE; no current mouth hits it. |

ACCEPT_* or accepted counts: none in these modules (grep). The only "accepted" values are the two measured clearances (section 4, roof.wall-forks-*).

## 4. Checks

Tiers are from `tools/rs/checks/tables/seoul.tiers`.

| Log line (prefix "wall forks: ") | id (tier) | Rust form |
|---|---|---|
| every branch has a foot and a shoe | stadium.forks_branch_foot_shoe (block) | C in the lattice and branches |
| every foot socket on its branch's axis | forks_foot_socket_axis (warn) | C fork_foot |
| every bearing plate on the ring beam's top… | forks_plate_on_beam (warn) | C fork_foot |
| every plate's N bolt caps square… | forks_plate_bolt_caps (warn) | C |
| every top socket on its branch's axis | forks_top_socket_axis (warn) | C fork_shoe |
| every top knuckle hangs from its shoe | forks_knuckle_hang (warn) | C |
| every shoe within SHOE_REACH_ALONG… | forks_shoe_reach (warn) | C (the contract with Roof's housing slides) |
| every top shoe's 4 bolt caps… | forks_shoe_bolt_caps (warn) | C |
| every shoe touches its mouth's edge beam | forks_shoe_touches_beam (warn) | L contacts vs Roof `structure` |
| no shoe reaches into the edge beam past | forks_shoe_penetration (warn) | L |
| every top shoe row inside the edge beam | forks_shoe_row_inside_beam (warn) | C (inside EDGE_W − SHOE_SET by construction) |
| only the shoes touch the edge beams | forks_only_shoes_touch (warn) | L keep-out query |
| every top row … LINE_REVEAL off line | forks_top_row_line_reveal (warn) | L vs `mouth-trim` |
| no top row in front of a line light | forks_top_row_front_light (warn) | L vs `line-front` |
| against the towers' rows | forks_vs_towers (block) | L, or a `fork` keep-out asserted by Towers elements |
| N models, every one at most CHUNK | forks_model_cap (warn) | P |
| group budget | group_budget_forks (warn) | W |
| tie: on its axis through every crossing | tie_crossing_axes (warn) | C |
| tie: node plates enclose | tie_node_plates_enclose (warn) | C fork_node (tabs by construction) |
| tie: end run's shoe on its tower's face | tie_shoe_on_tower_face (block) | C tie land (intent 5 rule) |
| tie: shoe plate off the tower's stone | tie_shoe_plate_off_stone (block) | L after Towers stone (needs `cuts=True` sections; Rust towerkit has only `cuts=False`, so redefine it as L vs the built Towers rows) |
| tie: caps square / end square on seat | tie_plate_bolt_caps, tie_end_square (warn) | C |
| tie: end runs' axes apart | tie_run_axes_apart (warn) | C in `fork_face_cuts.all` (sees all 6 runs; two runs at one tower come from two mouths) |
| tie: no row reaches into / shares a face plane | tie_row_penetration, tie_row_coplanar (block) | L over the tie's neighbours (spatial), not the whole-table `sc.solids`/`sc.coplanar` |
| tie: clear of strips / uplights | tie_vs_fork_strips, tie_vs_uplights (warn) | L vs `fork-light` |
| tie: off every Roof row / light lines | tie_vs_roof (block), tie_vs_light_lines (warn) | L |
| tie: against the towers' rows | tie_vs_towers (block) | L |
| tie: widest sliver; widest gap behind plate | tie_sliver_info, tie_plate_gap_info (warn) | C (computed in the node) |
| fork runs: ids, unique, 1:1, domain rows, sample count, agreed set, venue, model names, no stray, strips | fork_runs_* (block, 10 rows) | C in `fork_runs.main`, P at assembly |
| Roof: forks off mouth beams (no touch) | roof.wall-forks-beams (warn) | L |
| Roof: tower edges, roof (measured) | roof.wall-forks-towers, -roof (warn) | rust-roof §7 already maps these to L with ForkClearances (`roof.forks.main`). The threshold is the measured value itself, so the rule can never fail (check-review rows: 4.008 and 1.553 "at limit"). Ruling 6 (§10) keeps the semantics until Stadium is ported; at this port the director rules on a no-touch (> JOINT_TOL) or a named number. |
| Roof: shoes at beams / off lines | roof.wall-shoes-beams, roof.wall-shoes-lines (warn) | L |
| Retired | forks_parts_by_family, forks_counts, forks_rows_under_light, tie_end_reach_info, forks_part_count_item18 | - |

SB's `stadium.wall_fork_plate_bearing` (block) reads `fork_bearings`.

## 5. Proposed Rust elements (`seoul-stadium::forks`; node ids `seoul.stadium.<kind>.<key>`)

Order constraints:
- Roof `roof.mouth.<AB>` ×2 and `roof.arrival.<AB>` come first (MouthPlan plus the extension below).
- `towers.stone_spec.<T>` and `towers.form.<T>` (layer 1) come before the tie land.
- The Towers bearer (SKY GATE, b6) comes before the branches.
- SB needs `fork_bearings.all` before its ring-beam cap and reads the faces seam.
- SA's dims: ring beam r/z come from FIN_R1 and DRUM_TOP.
- `fork_face_cuts.all` comes before the Towers stone emission (b6).
- The Towers bearer must be built on uncut stone, independent of `fork_face_cuts.all`; the Python reads it under `seoul_face_cuts.placing`, `give.py:50`. Otherwise the graph has a cycle: bearer → branches → nodes → tie → face_cuts → tower stone → bearer.
- The tie land reads the stone spec without cuts (`faces.kit_face`, `cuts=False`) for the same reason.
- Required Roof change (b5r-62-p10): extend `MouthPlan` with per-end `{meet: bool, rows_stop: Vec3 (end_face), spring_from: Vec3, spring_to: Vec3}`. Add the mouth's trim as keep-out classes or a fact: `mouth-trim` (line, fills, housings, LINE_REVEAL) and `line-front` (each Soffit-lit strip's bottom face swept FRONT_DEPTH down), with `structure` restricted to beam components for BEAM_KEEP.

| Node | Inputs | Outputs | Count |
|---|---|---|---|
| `fork_beam.<AB>` | MouthPlan+ext, frame | Beam (axis, faces, stations, lengths, spring_from/to), end bearings | 3 |
| `fork_bearings.all` | fork beams, pier_bearings | Vec<f64> (SB reads) | 1 |
| `fork_lattice.<AB>` | beam, wall dims, frame | branches, skipped, pairs (n, gap), ups, crossing geometry (cuts, plates, packs, caps, tenons); global numbering facts (fork n, crossing k, shoe k) | 3 |
| keep-out `fork_foot.<n:03>` | lattice, plate_of/ground_of (wall dims) | rows (base, caps, housing + light, knuckle, sockets); foot ends; keep-outs `fork` (JOINT_TOL contact), `fork-light` (housing, LINE_REVEAL) | 45 |
| keep-out `fork_shoe.<k:03>` | lattice, beam, Roof `structure`/`mouth-trim`/`line-front` | rows (pieces, caps, top knuckle, sockets); top ends; (t, foot_w); keep-outs `fork` | 45 |
| `fork_tie_land.<AB>` | lattice, stone_spec/form ×2 towers, root | per end: Landing (d, up, FaceShoe, aimed) | 3 |
| `fork_face_cuts.all` | the 3 tie lands | per tower rects (a, b, z0, z1) → Towers; C tie_run_axes_apart | 1 |
| keep-out `fork_branches.<AB>` | lattice, feet, shoes, `bearer` keep-out | oak pieces and fills (rows under each fork's FORK_ID), give gaps; `fork` | 3 |
| keep-out `fork_node.<k:03>` | lattice, branches, tie lines (chords + land) | rows (plates + tabs, split packs, caps, tenons); End fits per line; `fork` | 42 |
| keep-out `fork_tie.<AB>` | nodes' End fits, land | rows (pieces, fills, end shoes); `fork` | 3 |
| `fork_lines.<AB>.<Ccw\|Cw>` | branches (pieces, centre) | strips in Persistent line models; samples (fact); `fork-light` | 6 |
| `fork_runs.main` | the 6 line nodes, SB's line runs | PartAttrs ShowDomain/ShowSample, ArchDomains rows, Show {Venue, Runs} | 1 |
| fill `fork_glass.<AB>.<cell>` | lattice, tie, all `fork`/`fork-light` keep-outs, Roof mouth keep-outs, `bearer` | panes + beads (models `WallForkGlass<AB>NN`); keep-out `fork` (so a later neighbour cell's bead and any Towers element clear it) | 162 (or 3, one per mouth) |
| check `stadium.check.<id>.<element>` | element outputs, neighbours | outcomes | per element |

About 200 to 360 nodes plus checks. Page assembly does the CHUNK model chunking per mouth in the Python emit order. A per-mouth row sequence is forks (each with its branches), then nodes, shoes and tie. Chunk names follow the running count, so the assembly must interleave the branch rows with their fork's rows exactly as `_emit_fork` does.

## 6. Proposed packages (disjoint files; each with an oracle `python3 -I` dump unless noted)

| P | Files (crate `seoul-stadium/src/forks/`) | Interface | Deps | Oracle / invariant |
|---|---|---|---|---|
| P1 lattice | `frame.rs`, `beam.rs`, `lattice.rs`, `specs.rs` (Bar/Tri/Box/Cap → rows), `ids.rs` | `beam_of(&MouthPlan, key) -> Beam`; `branches(&Frame, &[Beam], bearings, foot_r, foot_z, pitch) -> (Vec<Branch>, Vec<Skipped>)`; `pairs`, `up_of`, `crossing(&Pair, &[Branch]) -> Crossing`; `fork_bearings` | Roof MouthPlan ext | dump of geom's outputs on the real plan: 1e-9; counts 84/42/6, SURVEY_GAP 0.041 exact discrete |
| P2a top shoe | `shoe.rs` (features, envelope, pieces, slot, caps, cheek_past, along_3d, under_along, axis_of exact) | `shoe(&Beam, land, on_axis, dirs, &MouthTrim) -> Shoe` | P1 | dump of the 45 shoes: 1e-9 (no fits) |
| P2b knuckles | `knuckle.rs` (plane, body, arms, socket, foot, top, exact socket sweep) | `foot(junction, radial, dirs, ups, Plate, Ground) -> Foot`; `top(..., fixed, &KeepOutView) -> Knuckle` | P1, keepout | specs 1e-9; socket start s within FIT_TOL (Python fits against row-rounded parts); (t, foot_w) exact |
| P3 branches, strips, runs | `give.rs`, `branches.rs`, `strips.rs`, `runs.rs` | `gaps(pieces, up, depth, &[Solid]) -> Vec<(Vec3,Vec3)>`; `strips(...)`; `samples` by construction | P1, P2b ends, Towers bearer | strip rows to FIT_TOL; **sample counts, run ids, ArchDomains, Show.Runs exact** (show data) |
| P4 tie and landing | `faces.rs` (TowerFace over TowerStoneSpec; shared with SB), `land.rs`, `tie.rs` | `contact`, `land(&TowerFace, root, at, chord, normal) -> Landing`; `face_shoe`; `split_packs`, `fit_end`, `tabs`; `face_cuts` | P1, towerkit | land on the land test's stand-ins: AIMED set exact, plates whole on one facet (9 points within FIT_TOL of SET); real-plan shoe plates 1e-6 where not fitted, end fits within FIT_TOL |
| P5 nodes, emission, checks | `nodes.rs` (graph nodes), `emit.rs` (order and numbering), `checks.rs`; Roof side: `seoul-roof` fork rules (classes and rules) | node fns per section 5 | P1 to P4 | Stadium page rows for `WallFork*` within the plandiff tolerance; ids, models, components exact |
| P6 black glass | `glass.rs` (cells, plane, clip, wedges, beads) | `cells(&Lattice, &Tie) -> Vec<Cell>`; `pane(&Cell, &KeepOutView) -> PaneRows` | P5, the director's answers, the Palette entry | invariants: 162 cells (6 end cells per the ruling); each pane's edges lie on its bounding faces' offset planes (by construction); clears every keep-out by its named clearance. Any coverage figure is the director's to name, not ours (No invented checks) |

The faces seam (`faces.rs`) is shared with SB (wall_joints, wall_beams). Land it in P4 first, or put it in `seoul-towerkit` as a pure adapter.

## 7. Algorithmic improvements

- `ends.apart:69`, used by every fit, writes rows into a fresh RowWriter and runs the section's O(n²) `sc.solids` per bisection step (20 steps × each half, socket group and wedge). Replace it with `geom::sat` prepared solids and exact linear sweeps in `keepout`: one pass per fit.
- `_layout:367` re-emits all Roof edges into a scratch writer to read 3 mouths' trim rows. Read the `roof.mouth.<AB>` outputs instead.
- `knuckle.clear_of:332` and `give._gap:64` convert specs to rows and then compute `convex_distance` pairs on each of 20 to 60 steps. Use registry queries with an inflated keep-out (spatial index) and exact intervals.
- `land.contact` and `tie.meet` sample the stone at many z (each `face_section` call computes a whole section). Use exact facet-plane hits on the spec's piecewise z-bands; `face_section` runs once per band.
- The checks' `socket_gaps:239` (every socket × every branch row), `_clash_lines:291` (the whole Stadium table, solids + coplanar) and `tower_gap:498` (every Towers row) become C at source or L over neighbours via `spatial`.
- `runs.samples:87` re-derives the mirror pairs from rounded rows (`math.isclose`). Emit the sample index with each strip; the output is equal by construction.

## 8. Visible-joint and visible-change risks (for the director)

1. **AIMED re-aims (intent 5):** these figures are from b3's logs at b3-green-forks 8a3890e5d, not a run of mine.
   - `gf-landreal.log`: on the built kit towers all six runs are straight.
     - NeedleGust@Gust's plate straddles a 14.8 facet (gaps 0.020 to 0.141), as does SkyGateNeedle@SkyGate's (to 0.158).
     - GustSkyGate@SkyGate lands at plate z 67.5 to 73.3, under SHOE_BAND_Z 74.
   - `gf-land.log`: the land test FAILs five lines there. The test's AIMED set is NeedleGust@Gust, GustSkyGate@Gust and GustSkyGate@SkyGate, but the stand-ins no longer match the towers moved to the joint line (`green-forks.md:3`).
   - Outcomes under the Rust rules:
     - whole-facet alone re-aims NeedleGust@Gust and SkyGateNeedle@SkyGate;
     - adding "plate bottom ≥ SHOE_BAND_Z" also re-aims GustSkyGate@SkyGate;
     - neither reproduces AIMED, which keeps SkyGateNeedle@SkyGate and re-aims GustSkyGate@Gust (whole, at 75.3 to 81.4).
   - The director or b3 picks the rule (band and whole-facet) and checks it on b6's Rust towers. Every re-aim turns 6.2 to 6.7° visibly, and the face cuts in the Towers' stone move with it.
2. **Exact fits against row-rounded fits:** tie ends, wedge lengths, socket starts and give cuts shift by up to about FIT_TOL. Strip ends follow. This is invisible, but page bytes differ. Show sample counts must not change. A give gap appearing or disappearing, or a span crossing MIN_LEG, would change `sampleCount` (show data).
3. **Glass, the six mouth-end cells:** intent 7 says every cell, but these have no member on their outer side. Between the end fork's single branch and the tower face or beam end face, the tie's end run crosses. Which boundary closes them (the tower face, the beam's end-face plane), and what bounds the pane's edge there?
4. **Glass depth:** intent 7 puts the panes on the forks' inner faces.
   - There they meet the node plates (NODE_T plus SET proud of the proudest face, NODE_SIDE 3.9 square plus tabs), caps, tenons, the inner white strips (show lights, STRIP_T proud, centred on the face) and the sockets' SOCKET_WALL. Each pane must stop round them (holes and notches at every crossing and socket).
   - Inside the branches' section (within the B/U pairs' depth overlap) it clears all face hardware. That is a difference from the spec and needs the director's word.
   - Diamond halves are bounded by branches of two pairs with different normals (the band twists), so no pane is flush with every bounding inner face. The plane of the two axes leaves up to gap/2 (at most 2.1) at the crossings; beads cover the joint.
5. **Glass at the top:** the top triangles end at the edge beam, directly under the Soffit light line. Stopping LINE_REVEAL clear of the FRONT_DEPTH sweep leaves an open strip under the beam; meeting the beam puts glass in front of the line. This needs a rule.
6. **Glass at the feet:** each diamond's lower half sits in front of the fork's GardenUplight housing, which faces up the fork. The pane takes the light or blocks it.
7. **Glass at fork 053 (SKY GATE's knee brace through a gap):** the cell holding the bearer needs the pane cut round the `bearer` keep-out (a hole and a light leak) or a rule.
8. **Roof rules:** the panes must be family rows (`WallFork*` models) with a new peer class and rule (contact with the beam? LINE_REVEAL off the trim?). Otherwise OPEN_BAND_MIN 20 fails them. The measured-clearance rules (roof.wall-forks-roof/-towers) are tautological today.
9. **Models and budget:** putting the glass into the `WallForks<AB>NN` chunks shifts every chunk boundary. Separate `WallForkGlass<AB>NN` models keep today's chunks. The fork group grows from about 4,089 to about 4,420 to 4,900 parts (324 wedges plus 0 to 486 beads); FORKS_BUDGET needs the director's figure.
10. **Hanmadang:** the panes are new obstructions in the 67 to 110 band, where rig beams may reach. The movement-data procedure's obstruction and beam-clearance check applies (`docs/detail-notes/45-precomputed-shows/README.md`, "Cosmetic geometry" row).
11. **Glass finish:** the new Palette entry "stadium black glass" (the user's yes; its transparency comes from a test-place trial) must land in Kit before any pane row (Palette is frozen otherwise).
12. **Ground boxes:** the foot fit keeps off its own ring-beam, cap and pier boxes (`knuckle._keep_out:409`), which stand in for SB's rows. Keeping them gives parity; switching to SB's real keep-outs could move socket starts.
