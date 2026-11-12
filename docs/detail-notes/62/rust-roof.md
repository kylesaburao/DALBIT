# The Rust Roof: element design (brief 62 order item 3, Roof first)

b5's design for `seoul-roof` and the interface nodes it reads, the brief implementers work from. It is a planning
document: it authorizes no change by itself; each work package below is started by b5's brief. Handoff workflow: not
offered; assessed unnecessary (each package is briefed fresh by b5 from this file, and b5's area file
`docs/builders/b5-rust-seoul.md` is the project's continuation record).

**Sources** (read before a package; the scratchpad files are ephemeral, so the facts this design needs are copied
here; `S` = `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad`):
- The Python, pinned read-only at `S/b5/ref-roof` (sha 897f13bc5; paths `studio/context/` there). Survey refs below are
  `file:line` there. b3's "exact s or w" rule is commit ca18934e2; the accepted list is
  `origin/main:studio/context/tests/roof_accepted.py` (4e6daaddb).
- Surveys: `S/b5/survey-A.md` (primaries), `survey-B.md` (ribs, lattice, curb), `survey-C.md` (deck, skin, checks);
  the interface port spec `S/roof-interfaces-spec.md` (cited "spec").
- `docs/builders/b4-rust.md` "Plan: the construction crates and seoul"; `docs/builders/b5-rust-seoul.md` (main) "Design
  additions"; `docs/prompts/62-rust-tooling.md` "Rust roof decisions"; the tier table
  `tools/rs/checks/tables/seoul.tiers` (main); `S/crate-conventions.md` (the quality bar for every crate brief).
- Shared crates: the `lib.rs` docs of `tools/rs/{geom,poly,planar,spatial,graph,checks,luaupage,kit,cache}`; `keepout`
  on branch `b5r-62-keepout` (4a6f1a252, worktree `../k-bbq-roblox-b5r-keepout`).

## 1. Purpose and acceptance

- Rewrite Roof (14.0k Python lines, about 48k Parts rows) as fingerprinted graph elements: keep-outs first, fills
  placed by construction, no fix-up loops, checks local and cached (`docs/ops/rules.md` "Construction architecture").
- Acceptance (brief 62 item 3): zero blocking FAILs for Roof; the per-element diff report against the Python pages
  (added, removed, moved over 0.1 stud), with "former ACCEPT regions" as one block, reviewed by the director.
- A Play look in a test place built from the Rust pages. No byte parity; Python `sourceId`s are kept so the diff lines up.
- The named case: SKY GATE's seat-line corner (plan (1530.8, -410); the 0.608 joint at (1528.05, -418.09), course 85)
  closed by construction (decision 4's crest seam) and shown as its own case.

## 2. Decisions (brief 62, "Rust roof decisions", 2026-11-11; b5's numbering)

| # | Decision (decided) | Where it lands |
|---|---|---|
| 1 | No fin holes (brief 60 "NEEDLE through the stadium roof"; brief 62 "Rust roof decisions"): the roof closes over the bowl, and every tower element stops at the stadium's outer envelope (the roof's outer skin, the drum wall and the rig clearance), reserved as keep-outs before any tower element. No fin keep-out cuts a roof part | stadium-envelope keep-outs (section 4), every fill |
| 2 | Exact `slot_edge`: offset union of the bridged band outlines (SLOT_W) and member keep-offs (BEAM_GAP), near chain by a sweep from the root, arcs as circumscribed chords | seat |
| 3 | The slot is a keep-out for the deck and the skin at GUST and SKY GATE | slot, skin domain, deck cover |
| 4 | The user's "Seam along the crest": seams only on the beak-bridge rays, at every inward step of every tower's outline, never at every inner chain vertex or by a bend threshold. Each tower's seams take that tower's own joint finish, and a per-tower switch in its `Kit.SeoulTowers`/`SeoulTowerKit` entry turns them on or off (all three on). If the course-85 plate split doesn't close 0.608, the measured figure goes to the director | Shell creases, skin domain |
| 5 | Skin in skin: neighbours in a course share an end plane; across courses the high plate's underside clears the low tops by `rise`; the skin lifts over tower-edge and beam tops at SKY GATE | skin |
| 6 | One tower-edge node, the shipped variant (spine gap from the curves); every reader reads its output | tower_edge |
| 7 | Rib ends cut against the real member solids, not plumb stand-ins | ribs |
| 8 | Resolve's loser order becomes a reservation order | ribs, nodes, cross |
| 9 | Rib stations keep the settle candidate rule; the 2,141 station joints stay | ribframes |
| 10 | (Withdrawn with the curb: it covered only fin-hole rims) | - |
| 11 | Per-element lattice models (not `Lattice%02d` chunked globally) | ribs, page assembly |
| 12 | Skin rim ends keep the Python decomposition on the exact cell (square stop, right wedge, taper, corner fan); corner fill owned by the cell holding the corner; the three kept boards `house.roof.deck.1.1.000.001` to `.003` stay | skin, deck |
| 13 | Boards lift exactly over pads; no pad cap | deck |
| 14 | Tiers: `roof.edges-light-line`, `roof.edges-uplights`, `roof.edges-uplight-window` block; `roof.height-probes` warns; INFO lines are notes, not checks | tier table |
| - | The `flag_lines` brass rule (no brass row structural) is enforced; the skin_checks docstring's "plates meeting unjoined" check does not exist and none is added | row emission |

**Standing rule: each tower keeps its own visual language** (the user, 2026-11-11: "I still want each tower to maintain a distinct visual language"). Anything a tower shows (seams, joints, trim, finishes, accents, light lines) is a value of that tower's own entry in `Kit.SeoulTowers` and `Kit.SeoulTowerKit`, never one shared value; a shared rule decides only geometry players don't read as style (clearances, keep-outs, cuts).

## 3. Crates and the dependency rule

Section crates never depend on each other; they depend on `seoul-core`, the shared-evaluator crates and the shared
crates, and read each other's facts only as graph inputs. The binary links all and registers their node kinds.

| Crate | Holds | Depends on |
|---|---|---|
| `seoul-core` | archive, frames, rows, `ElementId`/`ElementRows`, page assembly, compaction, tolerance table (b4-62-score); `pyround`; the datum constants (section 3.2); **every cross-section fact type** (3.1) | shared crates, `datum` |
| `seoul-towerkit` | the tower stone evaluator: `face_section(spec, z)` (cuts=False subset), the eaves, `stone_at`, `edge_stone_at`, `pushed`, `seat_at`, `standoff`, `housed`, `bearing_edge`, `KitFins` queries (`seoul_roof_kit_faces.py`, `seoul_roof_fin_holes.py:88-142`) | seoul-core, geom, poly |
| `seoul-roofshell` | the Shell evaluator over `ShellData`: height, normal, frame, sector, outline, edge_radius/height, spine, mouth, return_edge/face/cut, spine_foot, mouth_springs, inside; `seoul_roof_window.py`; `prism_distance`; `edge_slides` (pure 1-D) | seoul-core, geom, poly |
| `seoul-towers` (now: interfaces only) | `form.<T>`, `stone_spec.<T>`, `joint.<T>`, `shoes.all`, `housed.all` | core, towerkit, roofshell |
| `seoul-stadium` (now) | `joints.all` | core |
| `seoul-production` (now) | `rig_envelope.<id>`, `rig_envelopes.all` | core |
| `seoul-roof` | modules in section 9's packages: `names`, `primaries`, `spines`, `edges`, `facts`, `envelopes`, `joint`, `lattice`, `ribs`, `skin`, `deck`, `peers`, `checks` | core, towerkit, roofshell, keepout |
| `seoul` (bin) | `--check`, write, `--only`, `--element`, `--check-id`, `--diff <ref>`; the layered run (section 10, item 1) | all |

`seoul-roofshell` mirrors b5's towerkit decision: Towers (terrace underside, brace, seat), Stadium (forks) and
Production (rings, hangers) evaluate the Shell, and a node can't output a closure, so the data is a fact and the
evaluator a non-section crate. `ribs_corner` (the `Kit.Joint.audit` mirror) is read only by Roof modules (edges' light
line, ribs, deck joints) and lives in `seoul-roof::joint`.

### 3.1 Fact types in `seoul-core::facts` (Roof reads or exports)

Types use `geom::{Vec2, Vec3}`; `TowerKey` = {Needle, Gust, SkyGate} (`seoul_towers_values.TOWERS`).

| Type | Fields | Producer -> Roof reader |
|---|---|---|
| `RigEnvelope` | id, role (footing, column shaft/foot, beam), c, s, yaw, exposed: Option<TowerKey> | production -> towers, keepoff, shoes, checks |
| `PlacedForm` | centre, bearing_deg, blocks (bottom/top shapes, z0, z1), collar (z0, z1), collar_outline | towers.form -> joint, stone_spec |
| `TowerStoneSpec` | key, form, bands, collar, proud: Vec<Proud>, zones | towers.stone_spec -> roof tower |
| `Proud` / `ProudLaw` | kind (EDGE_FIN, ...), z0, z1, law; `ProudLaw::Fixed(Vec<Outline>)` or `NeedleFin{centre, bearing, k}` (spec section 1) | in TowerStoneSpec |
| `JointRecord`, `Joint` | full record (centre, face, opening{half, edges, width}, seam, crescent, gaps, ring, terrace, arch); Joint{gallery, deg, tower, record}. Roof reads name, deg, centre, opening.half | towers.joint, stadium.joints.all -> roof tower |
| `MemberFace` | a, b: Vec2, out: Vec2, z0, z1, source (envelope id) | roof tower (from `kit_members`) |
| `RoofTower` | key, name, bearing, half_deg, members: Vec<MemberFace> | roof.tower -> seat, keepoff |
| `Truss`, `RoofBand`, `RoofHeights` | Truss{angle, z, w, h}; RoofBand{z0, z1}; RoofHeights{centre_z, crown_z, spring_z, deck_z} | roof -> Towers, Stadium |
| `ChainVertex` | p: Vec2, source: `ChainSource` (Outline{loop, edge}, MemberArc{member}, Bridge) | seat (decision 2's tags; `landing` reads them) |
| `Seat` | key, truss, spine_section (w, h), spring: Vec2, spring_z, deck_z, face: Vec<Vec2>, edge: Vec<ChainVertex>, members | roof.seat -> shell |
| `ShellData` | root, seats (by spine angle), params (FIN_R1, ARRIVAL, SHOE_DEPTH, SHOE_MARGIN, BEAM_GAP, EDGE_W, fan params), edges (after the return cut), returns, eases, bridges, r_in, K tables (SMOOTH_GRID 3600), creases: Vec<CreaseLine> | roof.shell -> every Roof node, Towers, Stadium, Production |
| `CreaseLine` | lobe, polyline (plan), the bend across it | decision 4; the beak-bridge rays (section 10 ruling 2) |
| `RoofSpring` | tower, role (Spine, EdgeL, EdgeR), point (face point), dir, section (w, h) | roof.facts -> towers.shoes, Production |
| `SpineCurve` | tower, spring (the cut point when cut, `seoul_roof.py:846`), points (SPINE_SAMPLES 32), section | roof.spine_curve -> Production, Towers brace, Roof fills |
| `EndFrame`, `MouthPlan` | EndFrame{tower, side, point, dir, plane}; MouthPlan{k, axis, stations, ends, lengths, joints} | roof.end_frames, roof.mouth -> Stadium forks |
| `RoofEdge`, `RoofReturn`, `LineBand` | RoofEdge{tower, chain at deck_z}; RoofReturn{tower, points [E, J], section (EDGE_W, EDGE_H)}; LineBand{polygon, z} | roof.facts, roof.arrival -> Towers |
| `ShoePair` | envelope: RoofEnvelope (role SHOE_ROLE), spring: RoofSpring | towers.shoes -> roof.envelopes, checks |
| `RoofEnvelope` | id (`house.roof.<role>.<n:03d>`), role (spine, mouth_edge, tower_edge, shell), c, s, yaw | roof.envelopes -> Towers checks |
| `DryZone` | polygons, z_min (STREET_Z), z_max, z_top | roof.facts -> client page `SeoulShowPlan.Roof` |
| `HousedRange` | column id, merged (z0, z1) ranges | towers.housed -> roof fit checks |
| `ForkClearances` | rib_clear, tower_edge_clear (REACH when a side is absent) | roof.forks (check layer) -> fork rules |
| Page peers | `PeerRow{section, solid, source_id, component, model, class}`, `Terrace{key, outline, ends, z}`, `RigRing{id, inner_r, outer_r, z_max}`, `Hanger{.., saddle}`, `RigTruss{chords, verticals, diagonals}`, `Fixture{id, position, size}` | roof.peers.<Section> -> checks |

### 3.2 Datum constants (source items, no nodes; one owner each)

`seoul-core::consts`, each value read from its Python line (the fingerprint is that line's text), named as in Python:
- Roof dims (`seoul_roof_dims.py`, all of survey A section 2 and B/C's module constants) as `RoofDims`, with `skin_up()`.
- Seat: SLOT_W 2.0 (`seoul_towers_roof_seat.py:180`), SHOE_DEPTH = TIER.glass_in + Kit.Detail.GLASS_T (3.3, derived),
  STONE_SHOE_DEPTH 0.0, SHOE_MARGIN 1.0 (one owner for the two Python copies: the seat's line; the roof dims' copy reads
  it), SHOE_ROLE; SET = 2 SEAM_W/10 (`seoul_towers_values.py:44`).
- Stadium: DRUM_TOP, FIN_R0, FIN_R1, ARRIVAL; wall: pier_bearings, SHOE_REACH_ALONG, SHOE_END_REACH_ALONG; forks: FAMILY
  (MODEL_PREFIX, TOP_SHOE), RIB_CLEAR, TOWER_EDGE_CLEAR, REACH.
- Towers row classes: BEARER_BEAM_ROLE, `seoul_towerkit_fin.COMPONENT`/`COMPONENT_PILASTER`, `seoul_towerkit_cap.COMPONENT_CAP`,
  SLOT_H; towerkit BAND_H 30, BAND ("TowerBand"); Production FLANGE_OUT, FLANGE_T, ENVELOPE_TRUSS; DROPPED_RIG.
- Kit.Detail (SEAM_W, JOINT_TOL, COPLANAR_TOL, COPLANAR_SET, JOINT_SECTION, JOINT_ASPECT), Kit.Palette names, Kit.Light
  (Soffit, GardenUplight); PLAN_FROM_ARCHIVE -90, CHUNK 1000, DIGITS 3.
- Tolerances go to the one tolerance table as named rows (survey A section 2, B section 2, C section 2), including the two
  FIT_TOLs and the separate deck and skin JOINT_TOLs.
- Dead and dropped: `_steps`, `bridged`, `_on_loft`, `face_band` (spec 0.1: all three towers are kit towers);
  `seat_beam` (spec 0.3: no reader).

## 4. Keep-out classes (`seoul-roof::names::KEEP_OUT`, one table)

A keep-out carries one clearance; a consumer's own setback (a named constant of the consumer) is applied in its rule.

| Class | Reserved by (node) | Solid | Clearance (value, Python source) | Must clear it |
|---|---|---|---|---|
| `stadium-roof-skin` | `roof.skin_*`, `roof.skin_cap.<T>`, `roof.skin_crown.main` (Roof primaries and fills) | the roof's outer skin, as emitted | COPLANAR_SET 0.02 (Kit.Detail) | every Towers element (towers stop at it) |
| `stadium-drum-wall` | Stadium primaries | the drum wall solids | named in the Towers brief | every Towers element |
| `stadium-rig-clearance` | Production primaries (`production.rig_envelope.*`, rings, hangers) | the rig's clearance volume | the rig clearance of brief 60, named in the Towers brief | every Towers element |
| `slot` | `roof.slot.<T>` | bridged band outlines offset SLOT_W over the band, convex prisms per slab | SLOT_W 2.0 (`seoul_towers_roof_seat.py:180`) | the edge chain (it is the chain), skin (+ `tower_set` 0.14, `seoul_roof_skin.py:226`, normal to the edge), deck (+ TOWER_DEPTH 0.08, `seoul_roof_deck_base.py:84`), envelope tiles |
| `beam-gap` | `roof.keepoff.<T>` | exposed member faces in the band | BEAM_GAP 2.0 (`seoul_roof_dims.py:101`) | the edge chain, the return's landing |
| `fixture` | `roof.keepoff.<T>` | exposed member faces | FIXTURE_CLEAR 10 (`dims.py:109`) | the spine curve's end |
| `structure` | `roof.spine.<T>`, `roof.mouth.<AB>`, `roof.arrival.<AB>`, `roof.tower_edge.<T>` | the members' real solids as emitted | MEMBER_DEPTH 0 (`seoul_roof_deck_base.py:83`); contact within JOINT_TOL | ribs, nodes, cross (decision 7), skin (lifts by `rise`, decision 5), deck (lift) |
| `hub` | `roof.spine_crown.main` (the one owner) | cylinder about the root | HUB_CLEAR 6.0 (`dims.py:67`) | ribs (`hub_cut`), deck cover (`_hub` chords), skin |
| `node` | `roof.nodes.l<k>.<i>` | plate, bolt caps, tenons | 0 (contact within JOINT_TOL) | rib parts, pads (`first_clear`), cross |
| `lattice` | `roof.rib.*`, `roof.cross.l<k>` | pieces, caps, fills, mitres, pads | 0 | later ribs in the reservation order, deck (`rise`), skin (`rise` + deck floor, section 5 row S5) |
| `skin-inner` | `roof.skin_low/high.*` | each plate's underside slab | COPLANAR_SET 0.02 (Kit.Detail) | deck tops (b3's intent) |
| `shoe` | `towers.shoes.all` | shoe boxes | JOINT_TOL 0.01 | envelopes (`_clear_boxes`), spring end plates (contact) |

Peers on committed pages (drum, Towers rows, forks, rings, hangers, fixtures) are check inputs, not keep-outs, until
their sections are ported. Keep-outs are convex (`geom::Solid`), and `Solid::inflate` is a superset for polyhedra, so
`slot` is built already offset (`poly` offsets) and inflated by 0; `clear_linear` takes a `Block`, so wedges
and fills use `first_clear` or exact plane hits.

## 5. The element graph, in layer order

Node ids `seoul.<section>.<kind>.<key>`; `<T>` a TowerKey, `<AB>` a mouth's towers, `l<k>` the Python lobe index,
singletons `.main`. Each node outputs `ElementOut<F> { rows: ElementRows, keep_outs: Vec<KeepOut>, facts: F }`
(immutable, shared). Keep-outs reach fills through `keepout_tile` nodes (`keepout::tile_node_id`).

| Layer | Node id pattern | Crate::module | Inputs | Outputs (rows sourceId pattern; keep-outs; facts) | Count |
|---|---|---|---|---|---|
| 0 datum | (source items) | core::consts | Python lines, Kit fields, archive lines | constants | - |
| 1 interface | `production.rig_envelope.<id>`, `.rig_envelopes.all` | production::rig | archive portal objects | RigEnvelope(s), Python order | 14 + 1 |
| 1 | `towers.form.<T>`, `towers.joint.<T>`, `stadium.joints.all` | towers::form, joint; stadium | archive masses, drum dims | PlacedForm; JointRecord; Vec<Joint> (GALLERIES order) | 7 |
| 1 | `towers.stone_spec.<T>` | towers::spec | form, rig_envelopes.all, Kit | TowerStoneSpec | 3 |
| 1 | `towers.housed.all` | towers::housed | rig_envelopes.all, ring 0 outlines (form), RIG_RULES | Vec<HousedRange> | 1 |
| 1 | `roof.peers.<Stadium\|Towers\|Production>` | roof::peers | committed page files (source items) | page peers (3.1) | 3 |
| 2 primary | `roof.trusses.main`, `roof.band.main` | roof::primaries | archive chords; DRUM_TOP, dims | Vec<Truss>; RoofBand, RoofHeights | 2 |
| 2 | `roof.tower.<T>` | primaries | joints.all, stone_spec, rig_envelopes.all, band | RoofTower (members in band, not housed) | 3 |
| 2 keep-out | `roof.slot.<T>`, `roof.keepoff.<T>` | primaries | stone_spec, band, RoofTower | keep-outs `slot`; `beam-gap`, `fixture` | 6 |
| 2 | `roof.seat.<T>` | primaries | tower, trusses, band, slot, keepoff, seat consts | Seat (spring by exact slide, tagged edge chain, `unfolded`) | 3 |
| 2 | `roof.shell.main` | primaries (data) + roofshell | 3 seats, params | ShellData (incl. creases) | 1 |
| 2 | `roof.spine_curve.<T>` | spines | shell, seat, fixture keep-outs | SpineCurve | 3 |
| 2 | `roof.end_frames.main` | edges | shell | per tower [left, right] EndFrame (no shoes, no curves) | 1 |
| 2 keep-out | `roof.mouth.<AB>` (2), `roof.arrival.<AB>` (1) | edges | shell, end_frames, wall shoes, Kit | rows `house.roof.mouth_edge.<k+1:03d>`, `house.roof.return_edge.<k+1:03d>` (models `RoofMouth<A><B>`, `RoofReturn<B>`); keep-outs `structure`; MouthPlan, LineBand | 3 |
| 2 keep-out | `roof.tower_edge.<T>` | edges | shell, end_frames, spine_curve (gap = w/2 + JOINT_REVEAL) | rows `house.roof.tower_edge.<i+1:03d>` (`RoofTowerEdge<T>`); keep-outs `structure` | 3 |
| 2 | `roof.spine_lights.<T>` | edges | spine_curve | rows `house.roof.spine_light.<i+1:03d>` (`RoofSpineLights<T>`) | 3 |
| 2 keep-out | `roof.spine.<T>`, `roof.spine_crown.main` | spines | spine_curve(s), shell | rows `house.roof.spine.<T>.<bay:03d>` (`RoofSpine<T><NN>`), `house.roof.spine_crown.001` (`RoofCrown`); `structure`; `hub` | 4 |
| 2 facts | `roof.facts.main` | facts | shell, seats, end_frames, spine curves | 9 RoofSpring (face points), RoofEdge x3, RoofReturn, DryZone | 1 |
| shoes | `towers.shoes.all` | towers::shoes | roof_springs, rig_envelopes.all, seat consts | Vec<ShoePair>; keep-outs `shoe` | 1 |
| envelopes | `roof.envelopes.main` | envelopes | shell, curves, slot, shoes | Vec<RoofEnvelope> | 1 |
| 3 fill | `roof.lines.l<k>` | lattice | shell, dims | LobeLines: bounds, focus, FIRST/SECOND pencils, courses (rib step / COURSE_DIV), crossings | 3 |
| 3 | `roof.ribframes.l<k>.f<fam>.<idx:03>` | ribs::frames | lines, tiles (structure, hub), spine sections; SECOND: the lobe's FIRST ribframes | runs, stations (settle), frames, end stops, extent, side-face planes; no rows | 210 |
| 3 | `roof.crossings.l<k>` | ribs::frames | the lobe's ribframes | kept crossings in Python order with NODE numbers (`N_SKIPPED`) | 3 |
| 3 keep-out | `roof.nodes.l<k>.<first idx>` | ribs::nodes | crossings, FIRST frame, SECOND frames ending there, tiles | rows `house.roof.node.<k>.<NNNN>`; keep-outs `node` | ~105 |
| 3 keep-out | `roof.rib.l<k>.f<fam>.<idx:03>` | ribs::parts | ribframes, tiles (structure, hub, node), lower-index same-family ribs it touches; SECOND: FIRST ribs it lands on | rows `house.roof.rib.<k>.<fam>.<idx:03d>`; keep-outs `lattice`; tops (C_RIB, C_CAP), over-S envelope | 210 |
| 3 keep-out | `roof.cross.l<k>` | ribs::cross | the lobe's rib and node outputs, tiles | rows `house.roof.rib.<k>.2.<idx:03d>` (index counts left-out pieces, `ribs_cross.py:176`); `lattice` | 3 |
| 3 | `roof.skin_domain.l<k>` | skin::domain | lines (all lobes for numbering), shell (creases), slot, hub | domain (lobe bounds less slot + tower_set, spine_setback), course and head pencils, ray cells split at creases, first course number | 3 |
| 3 keep-out | `roof.skin_low.l<k>.b<bay>`, `roof.skin_high.l<k>.b<bay>` | skin::lay | domain, shell, tiles (structure, lattice); high: low of its own and neighbour bays | rows `house.roof.skin_course.<NNNN>` (models `Skin`/`Skin<NN>`); `skin-inner`; joints, cells | ~107 + ~107 |
| 3 | `roof.skin_cap.<T>`, `roof.skin_crown.main` | skin::caps | shell, crown geometry, slot | rows `house.roof.spine_cap.<i+1:03d>`, `house.roof.crown_cap.001`; `skin-inner` | 4 |
| 3 | `roof.deck_cover.l<k>` | deck::cover | lines, shell, hub, slot (+TOWER_DEPTH) | cover polygon, bays (fan, strips) | 3 |
| 3 | `roof.deck_run.l<k>.p<pass>.b<bay:03>` | deck::run | cover bay, shell, lines, tiles (structure, lattice, node, skin-inner) | rows `house.roof.deck.<k>.<pass>.<bay:03d>.<board:03d>` (`Deck<NN>` per element); misfits | ~108 |
| 4 check | `roof.contacts.<n>`, `roof.check.<id>.<element>`, `roof.check.<id>.main`, `roof.forks.main` | checks | element outputs, peers, facts | outcomes; ForkClearances | per element |
| 4 check | `towers.check.clear-stadium-envelope.<T>` | towers::checks | each tower element's output, the `stadium-*` keep-outs | outcomes (blocking) | 3 |

About 900 Roof nodes plus tiles and checks (the plan's ceiling is about 2,000).

**Disagreements resolved:**
- **Skin before deck.** Survey A's layer table puts the deck first; b3's intent (the skin's inner face is a keep-out
  the deck stops at) and survey C put the skin first. The skin's layout reads only S, dims and keep-outs, never the
  deck, so the skin goes first; the deck reads `skin-inner`.
- **The skin must still fit over the lattice.** No pad cap (decision 13) means a pad can stand 0.8 over a rib top
  (`PAD_REACH` x 1.6), twice DECK_T. A board lifted over it would run into a skin laid on S + DECK_T. So the skin reads
  the `lattice` tiles and lifts each plate by `rise` over them plus the deck's floor (section 6 row S5).
- **Edges before ribs.** The ribs fit against edge rows today (`seoul_roof_ribs_resolve.py:86`); the edges are
  `structure` keep-out producers in layer 2.
- **Acyclic lattice.** ribframes, then crossings, then nodes, then ribs. A SECOND or CROSS end that runs past its
  station onto a rib face (`past_end`, `ribs_stations.py:147`) stops on the face's **planes from FIRST's ribframes**,
  never on FIRST's built solids. The parts stage still lands SECOND ends on FIRST's solids.
- **Naming.** The spec's `seoul.roof.seat.<T>` (spring plus edge chain) is kept, with the slot and keep-offs as their own
  keep-out nodes before it (survey A). Singletons are `.main`, as in the spec; `.all` stays for Production's and
  Stadium's lists.
- **Two spine springs.** `RoofSpring.point` is the face point (`roof_springs`); `SpineCurve.spring` is the cut point
  when cut. They are separate named fields.
- **One hub owner.** `roof.spine_crown.main` reserves `hub`; the ribs, deck and skin read it.
- **Numbering as facts.** NODE numbers come from `roof.crossings.l<k>`; skin course numbers (a running counter across
  lobes) from the domain nodes' first course number, computed from the pencils; CROSS indices inside `roof.cross.l<k>`.
  None comes from build order.
- **Envelope ids.** `house.roof.mouth_edge.001` is both an envelope Id and a mouth's sourceId (survey A 9). Envelopes
  aren't rows, so the two never meet on a page; the Ids stay as Towers' checks key them.

## 6. Fix-up loops and accepted figures -> rules

"keep" = a deterministic solve or candidate rule inside one element, not a fix-up loop.

| # | Python loop or figure (survey ref) | Rust rule |
|---|---|---|
| A1 | `seat_on_face` bisection, `plate_gap` (`seoul_roof.py:575`) | exact slide: the end plate segment swept along u against the band outlines' convex parts; assert `plate_gap >= 0` |
| A2 | `_under_s` 3 passes (`:750`) | keep: the same drop operator iterated to convergence (it only lowers); assert top <= S + SPINE_OVER_S at SPINE_UNDER_AT |
| A3 | `_cut_end` bisection (`:798`) | exact last exit of the end plate from `fixture` keep-outs along the centre polyline; keep the skip-past-middle rule |
| A4 | `slot_edge` 40 x 24 passes, raise (`seoul_roof_slot.py:153`) | decision 2; assert chord clearance >= SLOT_W - lattice step |
| A5 | `unfolded` (`seoul_roof.py:499`), tower `chords` raise (`edges:581`) | keep (deterministic rules) |
| A6 | `landing` search (`geom:331`) | read J0 from the chain's `ChainSource::MemberArc` tags |
| A7 | `_seated` SEAT_STEPS 8 (`geom:482`) | closed form (a quadratic in s); assert the shoe lip on the face within FIT_TOL |
| A8 | `_end` SOLVE_STEPS 12 (`edges:314`) | closed form: tangent from the station to the circle of radius h/2 about the plate's top inner edge |
| A9 | `_heights` CENTRE_STEPS 4, spine `work_points` FIT_STEPS 40 | keep (element-local formulas); assert convergence |
| A10 | envelopes `_clear_boxes` halving, `_tile` quartering (`envelopes:152, :218`) | member runs `cut_linear` against `shoe`; shell tiles = outline pieces less `slot` less shoe footprints (`poly`), boxed per piece |
| A11 | `fin_holes.cut` drops (`fin_holes:260`) | gone (decision 1): no fin holes, nothing is cut at a fin |
| A12 | ribs `_fit_built_edges` (`ribs_resolve.py:86`) | gone: edges are `structure` keep-outs placed first |
| B1 | resolve `_rounds` <= 4, `_fit_or_drop`, `_split` (`ribs_resolve.py:157`) | decision 8: reservation order structure, hub, node, FIRST by index, SECOND by index, CROSS; pieces and caps `clear_linear` (kept interval holding the run), fills by exact first contact on the leg; under COPLANAR_SET not emitted (counted) |
| B2 | `_close_ends` (`:120`) | gone: nothing an end lands on is trimmed after it lands |
| B3 | `holed` (`:64`) | A11 (gone) |
| B4 | caps `CAP_ROUNDS` 3 (`layout.py:726`) | snap piece ends on the Milli lattice, caps once per station; if rounding a centre moves the far end, a fixed 2 steps (cap, re-measure) |
| B5 | mitre pads `clear()` (`wedge.py:145`) | `first_clear` over `PAD_WAYS` against the registry (`node`, `lattice`, `structure`) with prepared solids (Design addition 2) |
| B6 | `past_end` re-run (`layout.py:701`) | fixed two-step: the stop on the end frame, then stations laid to it; rib faces read FIRST's planes (section 5) |
| B7 | `_settle` 64 x MOVE_STEPS 8 (`stations.py:112`) | decision 9: the literal candidate rule |
| B8 | `SPINE_PASSES`, `PITCH_PASSES`, `rise_split`, `_sag_split`, `stands_over` | keep as named-tolerance solvers |
| B9 | curb raise CURB_ROUNDS 8 (`curb.py:253`) | gone with the curb (decision 1) |
| B10 | curb `_resolve` (`:322`) | gone with the curb |
| B11 | curb `_narrowed` (`:391`), `_between_fins` | gone with the curb |
| B12 | curb `_trimmed`, `_span`, `_flip` (SPAN_TOL) | gone with the curb |
| B13 | curb width = max `Dropped.extent` (`curb.py:342`) | gone with the curb |
| C1 | cover `_outline` face drop (`deck_cover.py:110`) | `poly` inward offset with step joins, one pass |
| C2 | `_trapezoid` halving SPLIT_ROUNDS 8 (`deck_board.py:209`) | exact: diagonal split, at most 4 right wedges; ca18934e2's exact s or w values |
| C3 | WINDOW_ROUNDS 3 (`deck_board.py:146`) | closed form: the window's linear constraints in (s, w) at h0, h1 |
| C4 | `_cut_run` SPLIT_ROUNDS 8 (`deck_run.py:194`) | keep (deterministic halving on a pure predicate, floor BOARD_MIN) |
| C5 | FIT_ROUNDS 4 (`deck_run.py:142`) | narrowness from the run's plan region at h = 0 |
| C6 | CHAIN_ROUNDS 8 (`deck_run.py:112`) | needed rise once (S over the chord plane at FIT_GRID), split to ends, shared ends take the max, one re-lay; assert under >= 0 |
| C7 | LIFT_ROUNDS 4 + `even` (`deck_lay.py:54`) | decision 13: one placement, lift = max `rise` over `structure`, `lattice`, `node` inside the footprint at the top plane; `even` as two sweeps; top COPLANAR_SET under `skin-inner`, thickness floored at LIFT_THIN_MIN t; a board that can't fit is a FAIL at source (`roof.deck-board-lost`) |
| C8 | deck `_holed` | decision 3: `slot` subtracted from the cover domain |
| S1 | skin `_off_towers` radial set-back and near-foot exemption (`skin.py:878`) | decision 3: domain = bounds less `slot` offset `tower_set` normal to the edge; no exemption |
| S2 | `corner.fill` first strip wins (`skin_corner.py:114`) | decision 12: the cell holding the corner fills it |
| S3 | `_refine`, `halves` SPLIT_DEPTH 4, `_cuts` drops | keep (subdivision and candidate rules) |
| S4 | plates at separate frames meeting at cliffs | decision 5: shared end planes in a course; high underside clears low tops by `rise` |
| S5 | ribs x skin at SKY GATE's step | skin lift = `rise` over `structure` tops (decision 5) and over `lattice` + LIFT_THIN_MIN t + COPLANAR_SET (the deck's floor) |
| F1 | ACCEPT_SKIN_OFF_S 29 / 66.5 | S4, S5 and the crest seam; any rest reports under `roof.skin-on-s` |
| F2 | ACCEPT_SKIN_OVERLAPS 65 / 62.6; accepted "skin in skin 67" | decision 5 (S4) |
| F3 | ACCEPT_DECK_SKIN 285 / 79; ACCEPT_DECK_SKIN_COPLANAR 3 / 8.3 | C7 (`skin-inner`, COPLANAR_SET) |
| F4 | ACCEPT_MISFIT_BOARDS 119 / 160.3 | no rule (S's creases are the shell's): named element exceptions by board id in the tier table (proposal 7) |
| F5 | ACCEPT_EDGES_SKIN 2 / 51.5; accepted "edges into plate" | decision 5 (skin lifts over `structure` tops) |
| F6 | ACCEPT_RIBS_SKIN 1 / 50 | S5 |
| F7 | ACCEPT_JOINT_MAX 0.508, _REACH 58; accepted "0.608 head joint" | decision 4 |
| F8 | accepted "skin closes the outline" 4 samples | the partition (proposal 2) plus decision 4 |
| F9 | accepted "lattice 0.123 in member" 17 (tower-edge stand-ins 333-337) | decision 7 and B1 |
| F10 | accepted "outside GUST", "outside SKY GATE" 1.957 | decision 3 |
| F11 | accepted "interpenetration 74 past" | sum of F2, F5, F6 |
| F12 | "landing seats 0.0738" (Towers row 85725 vs skin at the return's landing (1518, -400.7); `roof.clear-towers-seats`, seoul_plan output only) | expected closed by decision 3 and S5; shown in the diff report's former ACCEPT block |

## 7. Checks: Roof ids -> Rust form

Forms: **C** an assertion in the producing node (its build is the check); **L** a check node over `contacts(a, b)`
or one element against keep-outs/peers (`keepout::violations`); **W** a whole-section node; **P** a page-assembly
assertion. Tiers are the table's (main), except where marked "edit".

| Check ids | Tier | Form | Reads |
|---|---|---|---|
| spring-spine-plate, spring-edge-plate, tower-outline-gap | warning | C (A1, slot) + L vs `slot` | seat, end_frames, every element |
| open-band, dry-over-drum | warning | W `roof.check.fit` | shell, Stadium dims |
| ring-clear, rig-over, rig-under-housed, fixture-clear, seats-clear-rig | warning | W | shell, facts, rig_envelopes, housed, Production peers |
| terrace-headroom | warning | W | Towers.Terraces peer, Roof lowest rows |
| height-probes | blocking -> **warning (edit, decision 14)** | W | shell, built tops |
| lowest, parts | warning | W/P | page assembly, manifest |
| spine-plate-face, spine-flush, spine-hub-face, spine-web-short | warning | C | spine, spine_crown |
| spine-hub-clear | warning | C + L vs `hub` | ribs |
| spine-coplanar | blocking | L | contacts(spine, *) |
| spine-interpen | warning | L | contacts(spine, *) |
| spine-ring-clear, spine-rig-clear | warning | L | spine vs rig, rings |
| edges-lengths, edges-end-face, edges-spine-reveal, edges-uplight-under, edges-tags | warning | C | mouth, arrival, tower_edge, spine_lights |
| edges-light-line, edges-uplights, edges-uplight-window | blocking | C | same |
| edges-tile-band, edges-clear-towers | warning | C (band partition; slot) | tower_edge |
| edges-coplanar | blocking | L | contacts(edges, *) |
| edges-interpen | warning | L | contacts(edges, skin) |
| edges-section, skin-tables | blocking | P (decode the assembled page, compare with node outputs) | pages |
| rib-station-centre, node-plate-square | warning | C | ribframes, nodes |
| rib-end-touch | blocking | L (ends vs `structure`, `lattice`; hub exemption) | rib, cross |
| lattice-coplanar | blocking | L | contacts within the lattice |
| lattice-interpen, lattice-in-member | warning | C (B1) + L | rib, cross vs `structure` |
| rib-fill-edge | warning | C; cannot fire under A12 (retire candidate) | - |
| rib-cross-bearing | warning | C | cross |
| deck-layer, deck-layer-misfit, deck-misfit-count, deck-run-ends, deck-board-lost | warning | C (misfits as named exceptions) | deck_run |
| deck-cover | blocking | C: closure over the cover partition plus rib, cap and spine top footprints | deck_run, rib tops |
| deck-cover-misfit | warning | C | deck_run |
| deck-coplanar | blocking | L | contacts(deck, *) |
| deck-interpen, deck-volumes | warning | L | contacts(deck, *) |
| skin-on-s, skin-head-joints | warning | C | skin nodes |
| skin-closes-outline, skin-strips | blocking | C: every interior cell edge shared by two cells or a cell and a keep-out; caps and crown over spine seams | skin nodes |
| skin-coplanar | blocking | L | contacts(skin, skin) |
| skin-interpen | warning | L | contacts(skin, skin) |
| skin-tile-spread | warning | W | skin nodes |
| spine-model-size, lattice-model-size, deck-model-size, skin-model-size | warning | P (per element under decision 11) | page assembly |
| clear-drum, clear-towers, clear-towers-seats, clear-tip-beam, clear-kit-stone, clear-hangers, clear-rig-seats, clear-rig-exposed, clear-rings, clear-rig-fixtures | warning | L per element and peer class (Design addition 3) | element vs page peers |
| wall-shoes-lines, wall-shoes-beams, wall-forks-beams, wall-forks-towers, wall-forks-roof | warning | L | mouth, tower_edge vs Stadium peers; ForkClearances |
| outside-tower | warning | C (`slot`) + L | every element |
| coplanar-global | blocking | L (union of all contacts results) | contacts |
| interpen-global | warning | L | contacts |

**Retired with the holes** (no fin hole and no curb exist, so these cannot fire; Open items): `fin-holes`, `curb-rows`,
`curb-rising`, `curb-overlap`, `curb-box-left-out`, `curb-over-roof`, `out-of-fins`. The Towers side asserts the new
rule as `towers.clear-stadium-envelope` (blocking, L: tower elements against the `stadium-*` keep-outs; pending b3's
word on which Python check was missing).

Towers' ids that read Roof outputs (`towers.roof_envelope_clear`, `roof_seat_shoe_clear`, `roof_seat_shoe_front`,
`roof_seat_shoes_built`, `roof_seat_shoes_seat`, `roof_seat_slot_glass`, `roof_seat_slot_reach`,
`warn_roof_fins_left_out`) belong to Towers; see Open items.

**Ids the Roof emits that the table lacks** (unlisted = blocking): `roof.flags-brass` (the brass rule; `flags-structural`
and `flags-decor` are retired, and retired ids are refused at report time). Table edits in wave 0: that row, the
`height-probes` tier, closure wording for `deck-cover` and `skin-closes-outline`, and the misfit boards as named
exception pairs. INFO lines ("roof rows by module", "roof clearance leaves out", "roof fit leaves out", "rows can't be
told apart", PENDING) are `Report` notes, not checks.

## 8. Peers and the inputs on no page

**Through `luaupage::read_tree`** (committed SeoulPlan pages at the run's main sha; one `roof.peers.<Section>` node each,
its source item the page files' text):

| Section | Keys read | Used by |
|---|---|---|
| Stadium | Parts, Meta (sourceId, component), Models (name, parent: the fork family by model prefix) | peer solids, fork family, drum rows |
| Towers | Parts, Meta (classed by `tower_rules.tower_tag`), Terraces | clearance rules, terrace-headroom |
| Production | Parts, Meta, Rig.Rings, Rig.Hangers (+ Saddle id), Rig.Trusses (Chords, Verticals, Diagonals), Fixtures | ring, hanger, fixture rules |

`Stadium.interfaces` is not read by Roof (survey C, grep).

**On no page:**

| Input | Python | Rust node |
|---|---|---|
| `fork_clearances` | `seoul_stadium_wall_forks_checks.py:154`: least distance (to REACH) from the Stadium fork-family solids to Roof's non-mouth, non-tower-edge rows (RIB_CLEAR) and to its tower-edge rows (TOWER_EDGE_CLEAR); REACH each when a section's rows are absent | `seoul.roof.forks.main` in the check layer: Stadium peers plus Roof element outputs -> ForkClearances |
| `housed_ranges` | `seoul_roof_fit.py:393`: rig columns their towers house (RIG_RULES, `rules_for`, HOUSED), z ranges clipped and merged; `tower_of` needs each tower's ring 0 outline (`seoul_towers_venue_checks.py:172`) | `seoul.towers.housed.all` (seoul-towers) |
| `shoe_pairs` | `seoul_towers_roof_seat.py:541`: per roof spring, its shoe box when it seats on an exposed member side; unseated springs on kit towers are skipped (all three are kit towers), so the recess path is dead | `seoul.towers.shoes.all` (seoul-towers); asserts every tower is a kit tower |
| Towers module constants | SHOE_ROLE, BEARER_BEAM_ROLE, fin/pilaster/cap component names, SLOT_H | datum (3.2) |

## 9. Work packages

Every package: one crate module (disjoint files), `S/crate-conventions.md`'s bar, typed APIs, no
magic strings (names from `seoul-roof::names`), its oracle and invariants as tests, no section build and no gate.
**Oracles:** a `python3 -I` dump script per package under `tools/rs/seoul-roof/oracle/` (or the owning crate's), run
once on the machine pool (`mjob`), its JSON committed as a test fixture. **Parity** = values within 1e-9 (bisection
outputs within their tolerance, discrete structure exact) given the same inputs. **Invariant** = where a decision
changes the rule, the test asserts the rule's guarantees, and the difference shows in the diff report. Fixtures make
each package testable on Python inputs, so packages inside a wave, and fixture work across waves, run in parallel; the
wave is the order a node joins the end-to-end run.

**Prerequisites seen (2026-11-11):** `seoul-core` is uncommitted in `../k-bbq-roblox-b4-score` (archive, rows, element,
assemble, compact, decode) and its `tolerance` module isn't there yet; `keepout` is on `b5r-62-keepout` only; `datum` on
`b5r-62-datum` has no `lib.rs`. Wave 0 starts once these are on main or rebased under it.

### Wave 0 (b5 lands it: the skeleton commit)

- Crate stubs: `seoul-towerkit`, `seoul-roofshell`, `seoul-towers`, `seoul-stadium`, `seoul-production`, `seoul-roof`,
  `seoul` bin, each with `build.rs` code hash.
- `seoul-core::facts` (3.1, all types with serde), `seoul-core::consts` (3.2), the tolerance rows.
- `seoul-roof::names`: the keep-out class table (section 4), component and sourceId patterns, model names.
- Every node kind's signature as `fn build(inputs: &BuildInputs) -> Result<ElementOut<F>, BuildError>` returning
  `todo!`-free typed errors (`BuildError::Unported`), and the node registration with the id patterns of section 5.
- The tier table edits (section 7) and `ElementOut<F>`.

### Wave 1 (interfaces and kernels; parallel)

| Pkg | Files | Interface | Depends | Oracle |
|---|---|---|---|---|
| P1 rig | `seoul-production/src/rig.rs` | `fn rig_envelopes(archive: &Archive) -> Result<Vec<RigEnvelope>>` | W0 | parity: `seoul_production.rig_envelopes(ctx)` (light; spec 3c) |
| P2 form, joints | `seoul-towers/src/{form,joint}.rs`, `seoul-stadium/src/joints.rs` | `fn placed(t: TowerKey, a: &Archive) -> Result<PlacedForm>`; `fn joint(f: &PlacedForm, d: &StadiumDims) -> Result<JointRecord>`; `fn joints_all(..) -> Vec<Joint>` | W0 | parity: placements within PLACE_TOL, `joints_at` (spec 3b) |
| P3 stone spec | `seoul-towers/src/spec/{needle,gust,skygate}.rs` | `fn stone_spec(t, &PlacedForm, &[RigEnvelope], &Kit) -> Result<TowerStoneSpec>` | W0 (fixture: forms) | parity: `base_spec` dump, outlines on the z grid incl. course and eave cutoffs (spec 3a) |
| P4 towerkit | `seoul-towerkit/src/{face,eave,kit_faces,fins}.rs` | `fn face_section(s: &TowerStoneSpec, z: f64) -> FaceSection`; `fn stone_at(s, root: Vec2, z) -> Outline`; `struct KitFins` with `places, footprints, exposed, faces, shadows` | W0 (fixture: specs) | parity, incl. which loop `stone_at` picks in 80.9..92 (spec 0.7) |
| P5 roofshell | `seoul-roofshell/src/{shell,window,table,slides}.rs` | `impl ShellEval for ShellData { fn height(&self, p: Vec2) -> f64; fn normal; fn frame; fn sector; fn outline(n); fn spine(i, n); fn mouth(k, n); fn return_edge(k); .. }`; `fn build_shell(seats: Vec<Seat>, p: ShellParams) -> Result<ShellData>` | W0 (fixture: Python seats and chains) | parity given Python chains: `height` on 64x64, `edge_radius` at 720 bearings, `spine(i,32)`, `mouth(k,48)`, return (spec 3e) |
| P6 joint | `seoul-roof/src/joint/{corner,wedge}.rs` | `fn corner(a: &Bar, b: &Bar, tol) -> Corner`; `fn backs`, `snaps`, `caps`, `pad_ways` | W0 | parity: `seoul_roof_ribs_corner`, `_wedge` on sampled bars (pure) |
| P7 peers | `seoul-roof/src/peers.rs` | `fn peers(tree: &PageTree, section: Section) -> Result<PagePeers>` | W0 | the committed pages at a main sha: counts and spot rows |

### Wave 2 (Roof primaries and the shoes tier)

| Pkg | Files | Interface | Depends | Oracle |
|---|---|---|---|---|
| P8 primaries | `seoul-roof/src/primaries/{trusses,band,tower,slot,keepoff,seat}.rs` | `fn seat(t: &RoofTower, truss: &Truss, band: RoofBand, slot: &[KeepOut], keepoff: &[KeepOut], c: &SeatConsts) -> Result<Seat>` | P2-P4 | parity: trusses, band, towers, members, spring (sub-FIT_TOL); invariant: chain clearance (decision 2), plate_gap >= 0 |
| P9 spines | `seoul-roof/src/spines/{curve,layout,crown}.rs` | `fn spine_curve(shell: &ShellData, seat: &Seat, keep: &impl KeepOutSource) -> Result<SpineCurve>`; `fn spine(curve, shell) -> Result<ElementOut<SpineFacts>>` | P5, P8 | parity: `spine_curves_of`, spine rows given Python curves; invariant: A2, A3 |
| P10 edges | `seoul-roof/src/edges/{frames,mouth,arrival,tower,lights}.rs` | `fn end_frames(shell) -> EndFrames`; `fn mouth(k, shell, frames, shoes: &WallShoes) -> Result<ElementOut<MouthPlan>>`; `fn tower_edge(i, shell, frames, curve, keep) -> Result<ElementOut<()>>` | P5, P6, P9 | parity: `edges.plan`/`emit` rows given Python inputs; invariant: A8 |
| P11 facts, envelopes, Towers tier | `seoul-roof/src/{facts,envelopes}.rs`, `seoul-towers/src/{shoes,housed}.rs` | `fn roof_facts(..) -> RoofFacts`; `fn shoes(springs: &[RoofSpring], env: &[RigEnvelope], c: &SeatConsts) -> Result<Vec<ShoePair>>`; `fn envelopes(shell, curves, slot, shoes) -> Result<Vec<RoofEnvelope>>`; `fn housed(env, rings, rules) -> Vec<HousedRange>` | P5, P8, P10 | parity: `springs_of`, `roof_edge`, `roof_return_of`, `dry_zone_of`, `shoe_pairs`, `housed_ranges`; invariant: envelopes clear shoes (A10) |

### Wave 3 (fills; P12 to P14 in order of the lattice, P15 and P16 after; P17, the curb, is gone)

| Pkg | Files | Interface | Depends | Oracle |
|---|---|---|---|---|
| P12 lines | `seoul-roof/src/lattice/{lines,crossings}.rs` | `fn lobe_lines(k, shell, dims) -> LobeLines`; `fn kept_crossings(k, frames: &[RibFrames]) -> KeptCrossings` | P5 | parity: `seoul_roof_lattice` lines, crossings, `raised` |
| P13 ribframes | `seoul-roof/src/ribs/{frames,stations,follow}.rs` | `fn rib_frames(line: &Line, shell, keep, first: &[RibFrames]) -> Result<RibFrames>` | P12, P6 | parity: stations (settle literal, 2,141 joints), frames; invariant: past_end on FIRST planes |
| P14 rib parts, nodes, cross | `seoul-roof/src/ribs/{parts,nodes,cross}.rs` | `fn rib(f: &RibFrames, keep: &impl KeepOutSource, landed: &[&RibOut]) -> Result<ElementOut<RibOut>>`; `fn nodes(..)`; `fn cross(..)` | P13, P6, P9, P10 | invariant: decisions 7, 8 (no part in `structure`, `node`; ends touch); counts vs Python in the diff |
| P15 skin | `seoul-roof/src/skin/{domain,lay,lap,corner,caps}.rs` | `fn skin_domain(k, lines: &[LobeLines], shell, keep) -> SkinDomain`; `fn skin_bay(d: &SkinDomain, bay, level: Level, keep, low: &[&SkinOut]) -> Result<ElementOut<SkinOut>>` | P12, P14 (lattice tiles) | parity: lap rules, decomposition, raised-tile cells (pencil numbering exact); invariant: closure, decisions 3 to 5, 12 |
| P16 deck | `seoul-roof/src/deck/{cover,board,run,joints}.rs` | `fn deck_cover(k, lines, shell, keep) -> DeckCover`; `fn deck_run(bay: &Bay, shell, keep) -> Result<ElementOut<RunFacts>>` | P12, P14, P15 | parity: boards given Python lifts; invariant: C2 to C7, cover closure, the three kept boards |

### Wave 4 (checks and the run)

| Pkg | Files | Interface | Depends | Oracle |
|---|---|---|---|---|
| P18 checks | `seoul-roof/src/checks/{contacts,element,section,peers,forks}.rs` | `fn contacts(a: &ElementOut<_>, b: &ElementOut<_>) -> Contacts`; one `fn check_<id>(..) -> Vec<Outcome>` per id family | all fills, P7 | Python's check lines on the committed pages (counts, deepest figures) |
| P19 run | `seoul/src/{main,layers,assemble}.rs` | the layered run, page assembly (`seoul-core::assemble`), Roof pages, `--diff` | all | cold and warm byte-identical; the diff report |

## 10. b5's rulings on the design's open items (2026-11-11)

1. **Layered graph:** one graph per layer; the binary enumerates each layer's nodes (ribs, skin bays, deck runs, tiles,
   contact pairs) from the outputs of the layers before it, cached or built. `graph` needs no change for it.
2. **Crease lines (decision 4):** the crease set is the beak-bridge rays only, at every inward step of every tower's outline, found exactly from `ShellData` (the window's beak bridges), never at every inner chain vertex, never by a curvature or bend threshold; the return's J bridge, the K-table sectors and the edge eases add none. P15 derives them. Each tower's seams take that tower's own joint finish and its per-tower switch (all three on). If the course-85 plate split doesn't close 0.608, P15 stops and the measured figure goes to the director.
3. **`seoul-roofshell`** is its own crate, as proposed; the roof dims Stadium and Towers read live in `seoul-core::consts`.
4. **The skin's lattice clearance (row S5)** stands as derived from decisions 5 and 13; reported to the director as a
   consequence, not a new decision.
5. **The brass rule:** emission gives brass rows no `s` flag; plandiff shows them as reflagged.
6. **Fork rules** keep the Python's semantics until Stadium is ported.
7. **Towers' roof checks during Roof-first:** the shoe and envelope checks run on the Rust `towers.shoes.all` and
   `roof.envelopes.all`; the rest read the committed Towers page. They move to seoul-towers when Towers is ported.
8. **Tier table:** `roof.flags-brass` blocking (the runtime reads lock flags); `rib-fill-edge` retired
   (they can't fire).
9. (Withdrawn with the curb.)
10. **Sub-FIT_TOL moves** from `seat_on_face` and the closed forms: accepted; the diff report notes them as such.
11. **The Rust Shell's crease finding:** the course-85 joint lies 2.6 studs from beak vertex 83's ray cluster at SKY GATE's step, inside one piece of S;
    the crest point lies on the step's nose arc under the beak-83 bridge.

## 11. Open items

- **Tier table (retired with the holes):** `fin-holes`, `curb-rows`, `roof.curb-rising`, `roof.curb-overlap`, `roof.curb-box-left-out`, `roof.curb-over-roof`, `roof.out-of-fins` and Towers' `warn_roof_fins_left_out` are retired with the fin holes and the curb; the table edit goes in wave 0.
- **`towers.clear-stadium-envelope`** (blocking, the Towers side's assertion that no tower element enters the roof's outer skin, the drum wall or the rig clearance): pending b3's word on which Python check was missing; the table row and its clearance values (drum wall, rig clearance) are set in the Towers brief.
- **Per-tower seam switch:** the `Kit.SeoulTowers`/`SeoulTowerKit` field name and each tower's joint finish are named in P15's brief (all three on).
- **Fin queries:** `KitFins` in `seoul-towerkit` has no Roof reader once the holes are gone; Towers' brief decides whether Towers still needs it.
