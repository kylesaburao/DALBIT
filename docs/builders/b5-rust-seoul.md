# b5: the Rust seoul rewrite and the other building generators

b5's durable state (docs/builders/README.md). Created 2026-11-11 by the director for brief 62 order items 3 and 5 (the
user: "Expedite on b4 rust tooling work. I want ALL future work to be based on the rust tooling"; "Start it now" for the
Rust seoul rewrite; "expedite and parallelize for thoroughness and clear improvements"). No test place. b5 updates this
file at each step end and before the director stops or compacts. The lifts, sky and streets record of an older b5 is
`b5.md`; the brief 46 lasers record is `b5-lasers.md`.

## The area

The split with b6 (the user: "Towers to Rust first"): b5 owns the Roof, the generators (order item 5) and brief 65's
black glass and doors. b6 (`docs/builders/b6-rust-facades.md`) owns brief 64's Rust tower facades (crate
`seoul-facades`), the Folders and Models package and the deploy tooling.

- **The `seoul` crates** (`tools/rs/seoul-*` and the `seoul` binary): the plan, its sections (Roof, Production,
  Stadium, Below, Site; the Towers' built parts are b6's), the checks and the page writer, rewritten whole per brief 62
  order item 3 and `docs/ops/rules.md` "Construction architecture": keep-outs first, fingerprinted elements on the
  `graph` crate with the cache, local checks through `spatial`, the two tiers, the expected diff from the graph, no
  fix-up loops. Better algorithms are expected, not a port ("Tooling is Rust": parity is on outputs).
- **Also b5's:** `seoul-towers` (P3 `stone_spec`, P11 shoes and housed ranges), which b6 reads; brief 65's Stadium
  black glass and door leaves (intents 7 and 11).
- **After seoul, order item 5:** district_plan, skygarden_plan, skyceiling_plan, render_plan and the remaining
  `*_plan.py`, one at a time, each a Rust crate on the shared kernel and graph with item 3's acceptance.
- **Crates (agreed with b4, 2026-11-11):** b5 owns `geom`, `poly`, `planar`, `spatial`, `graph`, `checks`, `luaupage`,
  `kit`, `pyrandom`, `keepout`, `datum`, `plandiff`, `pysource` and the `seoul-*` crates except `seoul-facades`. b4
  keeps `common`, `cache`, `mjob`, `mstatus`, `whichsuites`, the gate and the suites. A change in the other's crate is
  messaged first (SendMessage "b4"); b6 messages b5 before changing b5's crates.
- **The Luau side of the switch** (the director, 2026-11-11): `SeoulRows.build`'s element filter and stamps,
  `SeoulGraft` pairing by element id, and the deploy reading the Elements table. Implementers write it; it merges at its
  MOONLIGHT turn (`docs/ops/rules.md` "When studio/build merges"), new files enter the code-quality gate at 0, and it
  runs in a test place before any MOONLIGHT use (ask the director for one then). The Folders and Models package and
  the deploy tooling (the Studio deploy driver, the generated expected diff) are b6's; their full spec text is this
  file at 5613b881c, lines 27 to 37. The reader audit (may be gone):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5/luau-folder-audit.md`.
- **Not mine:** the Python seoul generators keep their owners until the switch (b2: towers, site, roof by area; b3:
  the roof's brief 60 second pass). Their fixes land in Python; b5 carries each intent into the Rust design (below).

## Start point

- The approved plan: `docs/builders/b4-rust.md`, "Plan: the construction crates and seoul" (with the director's answers
  and arch-fable's adopted proposals) and "Rust seoul hand-over".
- The Roof design and its package table (P1 to P19): `docs/detail-notes/62/rust-roof.md`.
- The tier source: `docs/detail-notes/62/check-review.md` and `check-review-corrections.md`, plus a whole-place part-cap
  check, blocking.
- Scratchpad paths in this file are session-local and may be gone in a later session; everything durable is in the
  repo. b4's crate conventions (the quality bar, the machine, git):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/crate-conventions.md`.
  The Roof interface port spec (the tower face query, `joints_at`, `rig_envelopes`, the seat constants, roof `inputs`):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/roof-interfaces-spec.md`.

## Acceptance (brief 62 order item 3; no byte parity)

At one main sha, for every section: zero blocking FAILs; a per-element diff report against the Python output (added,
removed, moved over 0.1 stud), with "former ACCEPT regions" as one block, reviewed by the director; a Play look in a
test place built from the Rust pages (the director arranges it). The named Roof case: SKY GATE's skin hole and 0.608
joint at its 10-stud kit-outline step at the seat-line corner (plan (1530.8, -410); the joint at (1528.05, -418.09),
course 85), closed by construction and shown as its own case. The tool switches whole, in one commit, once its sections
are done; the Towers' built pages go first, from b6 (b6's fixed call 1).

## Python Seoul intents to carry over

Kept from b4's list (none with design intent since e25a6f24c) and added to as fixes land.
1. **towerfix2** (b2, `b2-sp-towerfix2` 49224d1ec; `seoul_towerkit_{values,sink,band,collar,bracket,cap,skin,prism,
   show}.py`): band, collar, bracket and cap parts carry FLAG_STRUCTURAL `s` (as fin, crown and roofstone); the skin's
   TRIM (lattice, slot screen frames, dark backs) is `ds`; lights and planting stay editable. `PIECE_FLAGS` lists every
   kit piece with the flags its kind requires (`required_flags(piece, finish)`), and the sink refuses any part missing
   them: in Rust a blocking per-element assertion at row emission. Chamfer lines are sampled by length: each span cut
   into ceil(length / CHAMFER_SAMPLE) equal strips, CHAMFER_SAMPLE = BAND_LIFT_RUN / EAVE_SEGS (24 studs); runs, ids,
   order and topology unchanged (127 runs); about +1,272 strip parts (exact counts from b2, intent 12).
2. **Roof ribfill** (b3, `b3-60-ribfill`): a deck board's lift is the met part's exact highest point inside the board's
   plumb footprint, over the board's underside along its normal (`seoul_roof_deck_lay.rise`), in one placement. The
   skin's inner face is a keep-out the deck rows stop at (the director's call). Corners and crossings on lines of
   constant s or w take the line's exact value (`_clip_sw`, `_at_s`) with no tolerance; a one-ulp mismatch splits a
   board into a 0.03-wide staircase.
3. **Roof accepted list** (b3, main 4e6daaddb, `studio/context/tests/roof_accepted.py`): the Roof FAILs the user
   accepted until the Rust roof ("Ship now, all warn", "Wait for Rust roof"), closed by construction: SKY GATE's skin
   hole and 0.608 joint (Acceptance); lattice 0.123 inside a spine; skin-in-skin 67/65; edges into plate 0.200;
   interpenetration 74 past brief 46; E 1.957 against 2.0 by GUST and SKY GATE; landing seats 0.0738.
4. **Roof module split** (b3): `seoul_roof_deck` into base/cover/board/run/lay/write/checks and `seoul_roof_checks`
   into names/solids/clearance/outlines/lines/peers; pure moves, identical output (a module map for the port).
5. **The bronze tie's end landings** (b3, the director's call; no Python fix): landing targets in the Rust keep-out
   design. The rule: each plate seats whole on one face within COPLANAR_SET. Brief 60's Corrections re-aim GUST's two
   runs and GustSkyGate's last leg to the shaft's drum face (turns of 6.2 to 6.7 degrees, plates whole on stone at z 74
   to 79). The built towers' landings (none re-aimed) are the AIMED set in
   `studio/context/tests/seoul_stadium_wall_forks_land_test.py`.
6. **Pending:** b3's second-pass notes for E, the near-foot slot at GUST and SKY GATE (may be gone):
   `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/impl-E.md`.
7. **Brief 65, black glass** (b3's spec; Stadium): fixed black-glass panes in every cell of the wall forks' X-lattice
   band (z 67 to 110, about 45 bays; per bay a triangle at the ring beam and at the edge beam, 2 wedges each, and
   diamonds between, 4 wedges each; about 350 to 700 parts with thin bronze beads), fitted per cell from the fork
   geometry (the band twists with the lean) on the forks' inner faces. The forks stay climbable outside and on their
   inner face; climbing through the cells ends ("Accept, close it"). Louvre band (z 30 to 55): one dark pane per facet
   behind the blades (about 60 to 120 parts). A new Palette entry, stadium black glass (near-opaque black, the user's
   yes; transparency from a test-place trial; Eclipse glass 12,12,14 T0.5 is too clear). Nothing moves. Today's owners:
   `seoul_stadium_wall_forks*.py`, `seoul_stadium_wall_louvres.py`. Roof's open-band check (OPEN_BAND_MIN) needs a
   rule for the panes (`seoul_roof_fork_rules`). The doors take the same glass.
8. **The stadium envelope** (brief 60 "NEEDLE through the stadium roof"; b3's spec, may be gone:
   `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/needle-roof.md`):
   no tower element enters the stadium. The roof's outer skin, the drum wall and the rig clearance are keep-outs
   (`rust-roof.md` section 4) reserved by the Roof, Stadium and Production primaries before any tower element. The
   blocking check `towers.clear-stadium-envelope`: no tower row reaches more than COPLANAR_SET into (a) the drum's
   outer line (`seoul_towers_drum_line.outer_line`), from the street to the roof's top skin, or (b) the roof plan
   (`shell.inside`), from the underside to S + skin_up(); every tower row keeps RING_CLEAR from Rig.Rings (faceted)
   and FIXTURE_CLEAR from the rig envelopes and fixtures. On the Python build it catches NEEDLE fin.001 and fin.002,
   GUST fin.057 and 058, and SKY GATE fin.059. Exempt (the director): the roof seat's bearer and shoe and the
   terrace-band collar eaves, as named roof-seat classes. GUST's and SKY GATE's pilasters stop at the same envelope.
   b3 fixes it in Python inside towerfix2.
9. **Lowered rig columns** (the user, "Lower the rig columns", brief 60 at 191f3c64f): portal columns 001, 002, 004,
   005 and 006 and collecting beam 002 stop under the roof's underside less FIXTURE_CLEAR; the roof doesn't move in.
   b3 builds it in Python inside towerfix2; in Rust the rig is a keep-out below the envelope.
10. **The study is the spec** (the user, `docs/ops/rules.md` "Building in the place", 7cad0c703: "the game build MUST
    match" an accepted design artifact): the Rust Towers take their geometry, proportions, counts, materials and
    colours from `docs/detail-notes/64/facade-3d.html` (brief 64 items 11, 12 and 18), compared from the same named
    views. Anything that can't be built as drawn (part cap, clearance, engine) goes to the director; b5 doesn't
    approximate it in the crates b6 reads.
11. **Stadium door leaves** (b3, brief 65, the director's call): the Rust Stadium emits 28 leaves, 4 per entrance at
    the Arrival and Exits 01, 02, 05, 06, 09 and 10. Each is a child Model "DoorLeaf" of its entrance model, tagged
    "SeoulStadiumDoorLeaf", built in its parked (open) pose, with attributes Entrance (string), Side (-1 or 1), Track
    (1 outer, 2 inner), OpenPivot (the world CFrame, equal to the built pivot) and ClosedPivot (straight across the
    opening on the leaf's own track plane, with LEAF_LAP each side). Names come from
    `SeoulNames.StadiumDoors { Leaf, Tag, Attr = { Entrance, Side, Track, OpenPivot, ClosedPivot } }`. Today's source
    is `seoul_stadium_entrances.py`. The doors runtime (b3, `b3-65-doors` a55ddbc3e) requires (1) ModelStreamingMode
    Atomic on each DoorLeaf, (2) the built GetPivot() equal to OpenPivot, and (3) each doored entrance's gate point in
    `Stadium.entrances` within `Kit.StadiumDoors.Radius` of its leaves' ClosedPivot centre. (3) is a blocking Stadium
    check in Rust, since the crowd door hold fails silently otherwise.
12. **The oracle redump after towerfix2:** b5 runs the six oracle dumps and their record step once b2 sends the
    towerfix2 landing sha and its counts (towerfix2 waits on b3's NEEDLE batch, then the hold). The dumps are a Python
    seoul module run, so b5 announces it to the director first. The face_query fixture (the director): commit a
    deterministic sampled subset with the rule named in the test, run the full file once locally, keep the full file
    in the scratchpad, never in git. P3's oracle reads the face_query and rig_envelopes fixtures and fails, rather than
    going STALE, when those dumps are redone.

## Design additions to the approved plan (adopted by the director, 2026-11-11)

From the analysts' reports (`fable-seoul-efficiency.md`, `fable-generators-efficiency.md`), on top of b4-rust.md's plan:
1. **Every check is a cached graph node** keyed by its check id and its element's and neighbours' output hashes
   (`seoul --check-id <id>`). A suite is one `seoul --check`; the suite rewrites are part of the switch commit.
2. **Fills test a candidate against the keep-out registry**, never the set checker. `geom::sat`'s prepared solids
   (box against box on its fixed 15 axes) live in the registry. Roof's rib mitres and pads are keep-out queries first
   (the Python spends 72% of the lattice build's first 21 s in `mitre.clear`).
3. **Checks split per element and check id**, each pair of neighbours filtered through one `contacts(a, b)` node. The
   run summary prints the ten slowest nodes and the critical path.
4. **Pages and outputs:** luaupage's pack writes the pages, `Root.version` comes from the element hashes, unchanged
   pages aren't rewritten. Node outputs are immutable and shared; a fill node exports the layout facts its checks read.
5. **`datum`** (context_plan's values, read through `kit` for Plan) is layer 0. Shared crates take these changes on
   b5's branches, tests kept green, b4 gets each sha. The graph cache is the shared one (`cache::shared_root`).
6. **No fin holes** (the user, brief 60/62 at 3c9977006: "the stadium roof intentionally stops before the concrete
   mass"): the roof closes over the bowl and the towers stop at the stadium's outer envelope (intent 8). There is no
   curb (`house.roof.fin_curb.*`), since it covered only fin-hole rims.
7. **Crest seams** (the user, "Every tower's steps"): seams only on the beak-bridge rays, at every inward step of every
   tower's outline; never at every inner chain vertex, never a bend threshold. If the course-85 split doesn't close
   0.608, the measured figure goes to the director. The P15 brief says so.
8. **Each tower keeps its own visual language** (the user, brief 62: "I still want each tower to maintain a distinct
   visual language"): anything a tower shows is a value of its own `Kit.SeoulTowers`/`SeoulTowerKit` entry; shared
   rules cover clearances, keep-outs and cuts only. Crest seams take each tower's own steps and joint finish, with a
   per-tower on/off switch (all three on).

## Item 5 order (the director, 2026-11-11, from the generators analyst)

1. `datum`, inside the seoul work; 2. district's street network and Site interface as nodes during seoul's Site
section, then the rest of district (keep-out placement for its six fix-up loops; `check_traffic` tests loop pairs only
where their paths come near); 3. one walk-clearance module (a clearance field plus a widest-path pass), then
npc_approaches and render_plan (`Plan.luau` stays byte-identical); 4. skygarden and skyceiling; 5. render_elevations,
if still used. The graph's expected diff covers "committed pages equal generator output". The numerics driver is b4's.

## Live state

- **Landed on main:** this file (2be6f748d), the tier table (a96b4c44f), graph timing (ad6e20b0b), `keepout`
  (f93865b2f), `seoul-core` (96e94ad0e), `plandiff` (00a901f6a), `datum` and `rust-roof.md` (6147e8f3f), prepared
  solids (3d856834f), kernel fixes (3d095ab2f); the Seoul integration (5a301ad80: w0 and P1 to P7, the code-hash
  closure `cache::code_closure_of`, the six hermetic oracle fixtures, the build-script guard); the seoul-core element
  move (693d16f0d); the finish keys (5613b881c).
- **The Roof train:** these branches are done and land as one train behind b6's wave 1 (the director's order): retire
  and P8, P10, P11, P12, P9, P13, P14, P3, then the follow-ups below, one `check.sh` after rebasing onto main (it covers
  P11's deferred check), one land.

  | Branch | Sha | What |
  |---|---|---|
  | `b5r-62-retire` | 0c6365c9f | the curb and the fin keep-out class removed; their checks retired in the tier table |
  | `b5r-62-p8` | 7b6e527bb (on retire) | the primaries: trusses, band, towers, slot and member keep-outs, seats, shell |
  | `b5r-62-p9` | dd16920ff | the spines (curve, rows, crown) |
  | `b5r-62-p10` | ebfd0a9b7 | the edges: end frames, mouths, arrival and return, tower edges, spine lights |
  | `b5r-62-p11` | 37e5355ca | the Roof's facts and envelopes, Towers' shoes and housed ranges |
  | `b5r-62-p12` | b91b1ba25 | the lattice's lines and kept crossings (210 ribs, 1427 kept, 57 skipped) |
  | `b5r-62-p3` | 8e16328cd | `seoul.towers.stone_spec.<Tower>`, bit-equal to the Python base_spec (270 floats); also fixes five oracle dump scripts that didn't parse |
  | `b5r-62-p13` | a67fa066b (on P12) | rib frames, stations, crossings node: 1599 runs, 1427 kept crossings, inner stations [2177, 340] as the Python |
  | `b5r-62-p14` | (running) | rib parts, nodes, cross: the rest of the lattice (on P13) |

  Every package's report is in the session scratchpad (may be gone):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5/<pkg>.md`
  (`retire`, `p3`, `p8` to `p14`), with the briefs `wave-common.md` and `wave-packages.md` beside them.
- **The deferred P11 check:** P11's workspace check.sh was stopped on the director's order. The train's one check.sh,
  on main with b4's checkset narrowing (f1c04780e), covers it.
- **Running implementers** (each reports through SubagentHandback; their reports may reach the director):
  - P14, agent a835ffbf2af76e0e5: rib parts, nodes and cross on `b5r-62-p14`; report `S/b5/p14.md`.
  - Models rows, agent a4d8264a6bb705ac8: the `nonatomic` stream and a LevelOfDetail column (optional on read, no
    Python change) for b6, on `b5r-62-models` from main; report `S/b5/models-cols.md`. It lands for b6 (not in the train).
  - Peers move, agent a1c94c673bd1b85b1: the peer-page reader into seoul-core (re-exports left in seoul-roof),
    `RigRing` gains centre, z_min and segments, `RING_PHASE` in consts::production, for b6, on `b5r-62-peers2`;
    report `S/b5/peers-move.md`. It lands for b6 (not in the train).
- **Lattice timing** (release build, CPU user+sys, load average 66 to 84): lines 0.25 ms; all 210 rib frames plus
  the crossings 0.19 s. The recorded Python figure is the whole `_lattice` build at 21 s, 72% of its first 21 s in
  `mitre.clear`, which P14 replaces with keep-out queries; P14's report gives the whole lattice family's figure.
- **The Rust Stadium target** (b3, brief 60 Corrections "The bronze tie's end runs on the new towers"): the AIMED
  re-aims, GUST's two runs and GustSkyGate's last leg onto the drum face, plates whole on stone at z 74 to 79 (intent 5
  above). The Python forks_land test now checks only the straight runs Python builds; the re-aims are the Rust Stadium's.
- **Next, in parallel (the user wants it expedited):**
  1. Land the two b6 packages (models, peers2) as each finishes; send b6 the shas.
  2. The Roof train behind b6's wave 1, then the Roof's finish: P15 skin with the beak-ray crest seams (decision 4),
     P16 deck, P18 the check nodes, P19 the binary and the diff report (`rust-roof.md` waves 3 and 4).
  3. **Production and Stadium start now, beside the Roof's finish, not after it:** each section's survey and element
     design (the Roof's pattern: keep-out classes, node table, fix-up loops to rules, check tiers, packages), then
     packages. Stadium carries brief 65's black glass and the door leaves (intents 7 and the door contract), the
     towers.clear-stadium-envelope keep-outs it reserves (intent 8), and the AIMED tie re-aims. Production carries the
     lowered rig columns (portal columns 001, 002, 004, 005, 006 and collecting beam 002 under the roof's underside
     less FIXTURE_CLEAR).
  4. After towerfix2 lands (b2 sends its sha and counts), b5 reruns the oracle dumps and their record step,
     announced to the director first.

## Roof train follow-ups

- P8's fixture keep-outs cover all of a tower's exposed members, not only the band members (SKY GATE's beam 002, z 115.9
  to 125.7, cuts the spine); the keep-off output type is `ElementOut<()>`, for P9's reader.
- One home each: FIT_TOL (P8's `primaries::offset` and P9) in `seoul-core` `consts::roof_dims`; MEMBER_DEPTH (P9,
  P10); `structure_keep_outs` (P9, P10); `swept_overlap` in `keepout`; the Stadium prism or `trapezoid_pieces` port;
  P10's `vecs::angles`, `emit::wedge_row` and `pieces::piece_rows`, shared with P9.
- The LineBand fact gains `top` (or `depth`), which the brace reads as under + depth. Check the ROLE_MEET mapping to
  `EndSide::Right`. The warning-tier form-C checks (P9's spines, P10's edges) wait for P18's check nodes.
- `ElementWriter::new` (form check only) goes once P8 to P13 use `ElementWriter::with_finishes`.
- `segments_cross` stays in P12's `crossings.rs` until a second reader (Towers) appears, then moves to `poly`.
- At the landing, tell b6 that `roof.envelopes.main` outputs `RoofEnvelopes { members, shell: Vec<ShellTile> }`
  (`seoul-core` `facts/envelope.rs`); b6's Towers envelope checks read it.

## Accepted rulings

- **Integration pass 1:** Frames has no fingerprint fields (the datum items carry them) and has `from_values`;
  production's `sources()` takes a Datum; `joints_all_node` has no frame parameter; towers' inputs end with the frames.
- **P8:** springs within FIT_TOL (ruling 10); the SkyGate chain within 0.506 of the Python sampled chord (decision 2);
  slot keep-outs over the seat band; keep-outs built already offset, with a named Clearance of 0; inputs as built;
  RoofHeights from the lowest spring; `stone_spec` read raw.
- **P9:** A2's spring-end samples stay fixed and out of the measure, and the drop runs to convergence (0.0151 to 0.0179
  at GUST and SKY GATE); A3's cut within FIT_TOL; the hub keep-out is a plumb cylinder of HUB_CLEAR, built offset.
- **P10:** decision 1 sets the tower edges' rows (NEEDLE 10, GUST 12, SKY GATE 16); decision 14's checks are asserted
  in the nodes; the roof's edges keep the shared RoofDims finishes (roof elements, not a tower's visual language).
- **P11:** shoe keep-outs built in Roof from ShoePairs, owned by the shoes node; `shoes_node` takes springs as a source
  plus a reader (`seoul_roof::facts::read_springs`); P19 registers `housed_node` in layer 1 and `shoes_node` plus
  `add_shoe_depth` in the Shoes layer; shell tiles are 739 convex prisms with exact coverage.
- **P12:** `lobe_lines(shell, k)` and `kept_crossings(lines, spans)`; the lattice timing comes at P13 and P14.
- **P3:** one values source per tower (the LOBBY_TOP precedent); the helpers stay in `seoul-towers`; `nodes()` needs
  Production's rig node; b6's G2 reads it.
- **Finish keys:** section nodes use `ElementWriter::with_finishes`; Opaque is false outside its rows; SIGNATURE F:
  entries don't resolve, as in the Python.

## Open

- TODO geom hypot: Python-ported code uses `geom::pymath::hypot` (CPython 3.9; `f64::hypot` differs on about 38% of
  pairs). `f64::hypot` remains in towerkit `fins.rs`, `stone.rs`; roofshell `plane.rs`, `surface.rs`, `lines.rs`;
  production `envelope.rs`, `portal.rs`; seoul-core `facts/rig.rs`; geom `frame.rs`. Move each that ports Python.
- P19 (the binary): kit and archive sources that two crates add are registered centrally, or they hit DuplicateSource.
- The look-alike value-and-fingerprint types (`KitNumber`, `Derived`, `Sourced<T>`) need one home, at wave 2.
- `pysource/src/lib.rs` is 323 lines; split it.
- TODO kit: list a table's keys and read a partly static table (`Kit.Plan.BAR_COUNTER` is NotStatic at
  `Kit.luau:12054`) so datum lists `P`.
- datum ints: if a Rust district or skygarden must match byte for byte and a CPython int reaches the output unchanged,
  keep int-ness for that field.
