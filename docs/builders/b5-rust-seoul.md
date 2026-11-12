# b5: the Rust seoul rewrite and the other building generators

b5's durable state (docs/builders/README.md). Created 2026-11-11 by the director for brief 62 order items 3 and 5 (the
user: "Expedite on b4 rust tooling work. I want ALL future work to be based on the rust tooling"; "Start it now" for the
Rust seoul rewrite; "expedite and parallelize for thoroughness and clear improvements"). No test place. b5 updates this
file at each step end and before the director stops or compacts. The lifts, sky and streets record of an older b5 is
`b5.md`; the brief 46 lasers record is `b5-lasers.md`.

## Pause record (2026-11-12, form: pause; the user: "start closing up")
- Phase / step: brief 62 order item 3, the Rust Seoul: the Roof train is landed (P8 to P14, P3); the Production and
  Stadium design is done and answered; the packages after it are held (the director's hold until b6's MOONLIGHT turn).
- HEAD: main 61d3d1e92 is b5's last landing (SEAT_BEAM and the fin_holes drift fix); this record is its own commit.
  Uncommitted on purpose: none. The briefs, plans, surveys and the lowered-rig dump are in
  `docs/detail-notes/62/b5-paused/` (copied from the session scratchpad).
- Place: n/a (b5 has no test place and no MOONLIGHT turn; nothing of b5's is in a place).
- Transient changes left in the place: none.
- Done this phase: models, peers2 and the shared Towers classifier, the Color3 and CFrame row attributes (for b6), main
  green twice (datum and pyrandom snapshots, no live Python; SEAT_BEAM and the fin_holes drift after towerfix2), the
  Roof train, `docs/detail-notes/62/rust-production-stadium.md` (on `b5r-62-psskel`).
- Half done (held branches, each pushed; each restarts on main, its brief and plan in `docs/detail-notes/62/b5-paused/`,
  rules for every package in `pkg-common.md`):
  - `b5r-62-psskel` (`../k-bbq-roblox-b5r-psskel`): the design doc (72178c352 and earlier) and the landed attribute
    kinds; wave 0 items 1 to 4, 6 and 7 not started (`brief-psskel.md`, `psskel.md`, which also holds the notes below).
  - `b5r-62-p15` (skin), `b5r-62-p16` (deck), `b5r-62-p14b` (the 22 loose rib ends and the dedupes): no code; plans in
    `p15.md`, `p16.md`, `p14b.md` (P14b's diagnostics in `p14b-diag.patch`).
  - `b5r-62-lu` (68087fd82): the Luau Color3 and CFrame decode, folded into b6's `b6-64-turn`; it reaches main with
    b6's turn, not on its own.
- Open items for the resume:
  - **Oracle redump:** Python is frozen and the Python Seoul suites go after towerfix2's turn, so there is no Python
    redump. Oracles are the committed pages at towerfix2's sha, the committed fixtures and invariants; each package
    brief names the page sha it reads.
  - **PR2, the rig portal:** towerfix2 lowered it on the committed Production page (columns 001, 002, 004 to 006 top at
    79.057, 003 at 106.7235, beam 002 lowered); `seoul-production`'s `rig_envelopes.json` fixture and the Rust portal
    still hold the old one (the oracle test is ignored, so main is green). b6's dump of the lowered rig is
    `docs/detail-notes/62/b5-paused/rig_envelopes-lowered.json`: PR2 updates the Rust portal and the fixture from it and
    the page.
  - **The Towers component names:** b6's turn changes `seoul-roof` `peers::each_section_has_its_classes` (test-only)
    to `{tower}`, since the Rust pages' landing rows (shoe, bearer, bearer_beam, roof seat) may not carry the Python
    component names `seoul_core::peers::towers::{tower_tag, role_of}` read. Once b6's pages are on main and b6 sends
    the names the rows carry: pick the rule (match the Rust names, or b6's rows carry the Python ones) and restore the
    test's class set.
  - b6's turn also lets `seoul-roof` `tests/peers.rs` accept an empty Towers Terraces table (no terrace ledge, brief 64
    item 22); P18's `terrace-headroom` treats it as no terraces.
- Waiting on: b6's MOONLIGHT turn (lifts the hold); b3's `b3-65-doors` and its door contract (ST4's leaves); brief 65's
  black-glass transparency trial (ST8 and ST14 panes, asked for when they exist).
- Resume: (1) land the skeleton (finish wave 0 on `b5r-62-psskel` from `brief-psskel.md` on main, then one land.sh with
  the design doc); (2) start P15, P16 and P14b from their plans in parallel with RF, PR1, PR2, PR3, ST1, ST2 and ST10 per
  the design doc's order; (3) the component-name rule once b6's pages and names are in.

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
5. **The bronze tie's end landings** (the director, brief 62 main e8985333d, cutting scope): the tie ends stay as the
   Python builds them, all six runs straight, no re-aims; NEEDLE's 0.48 tie-plate lip and beam 002's 1.267 against
   BEAM_GAP stay accepted entries. Re-aims go to the next pass.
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
12. **Oracles after towerfix2** (Python is frozen, `docs/ops/rules.md` db306349e; the Python Seoul suites go after
    towerfix2's turn): no oracle runs Python. Oracles are the committed pages at a named sha, the committed fixtures
    (`face_query.json`, `rig_envelopes.json`) and invariants; a package whose oracle needs towerfix2's pages names that
    sha in its brief.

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

## Live state (2026-11-11 night, main c3c1dfc94)

Older live state, the Roof train's follow-up list and the accepted rulings of P3 and P8 to P12: `b5-rust-seoul-history.md`.

- **On main:** the shared crates and `seoul-core` (earlier shas in the history file); the Seoul integration (5a301ad80,
  w0 and P1 to P7); models rows for b6 (dcda40c35); the peer-page reader and the one Towers classifier in
  `seoul_core::peers` (ef2bf1d49); the Color3 (kind 5) and CFrame (kind 4) row attributes and a Models row's world pivot
  in seoul-core (c22bad6b2); datum's and pyrandom's parity against committed snapshots, no live Python (4d4da8277); the
  Roof train (c3c1dfc94: retire, P8 to P14, P3, the seat's own member keep-offs, LineBand `top`).
- **For b6's MOONLIGHT turn:** LU on `b5r-62-lu` (68087fd82, on b6-64-rows): SeoulRowsRead and SeoulRows decode and
  set Color3 and CFrame attributes, `SeoulRowsRead.read(tables, kit, plan)`, `SeoulRowsRead.frame` the one transform;
  b6 folds it into its turn (game-side Luau, merges at that turn). The Models row's world pivot isn't read by Luau yet.
- **The Production and Stadium design:** `docs/detail-notes/62/rust-production-stadium.md` (on `b5r-62-psskel`,
  lands with the skeleton): 25 packages (RF, PR1 to PR7, ST1 to ST16, LU) plus wave 0; show data byte-identical to the
  committed pages; the director's answers in its section 10 (Q13 B: crest seams as joint strips in each tower's
  `TowerAccentMetal<T>`, switch `Kit.SeoulTowerKit.CREST_SEAM`; Q3 and Q4 keep today's build). Standing rule (the
  director): an option that keeps today's build is taken without asking; additions go to the next pass. The surveys
  behind it (session-local): `docs/detail-notes/62/b5-paused/survey-{PR,SA,SB,SC}.md`.
- **Held until b6's MOONLIGHT turn** (the director: the pool is full and the towers come first). Each branch is pushed;
  its brief and resume plan are in `docs/detail-notes/62/b5-paused/`; restart each on main c3c1dfc94:

  | Branch | Worktree | State | Brief, plan |
  |---|---|---|---|
  | `b5r-62-psskel` | `../k-bbq-roblox-b5r-psskel` | doc commits and the attribute kinds (landed); wave 0 items 1 to 4, 6, 7 not started | `brief-psskel.md`, `psskel.md` |
  | `b5r-62-p15` | `../k-bbq-roblox-b5r-p15` | no code; plan with the named-case stop first | `brief-p15.md`, `p15.md` |
  | `b5r-62-p16` | `../k-bbq-roblox-b5r-p16` | no code; plan written | `brief-p16.md`, `p16.md` |
  | `b5r-62-p14b` | `../k-bbq-roblox-b5r-p14b` | no code; diagnostics patch `p14b-diag.patch` | `brief-p14b.md`, `p14b.md` |

  Every package reads `docs/detail-notes/62/b5-paused/pkg-common.md` (the rules for a b5 Rust package: no Python, oracles from pages,
  fixtures and invariants, check once).
- **After the hold:** the skeleton (wave 0) lands first; then RF, PR1, PR3, ST1, ST2, ST10 in parallel with P15, P16
  and P14b; then the rest in the design doc's order. P18 (the Roof's check nodes) and P19 (the binary and the diff
  report) follow P15 and P16.
- **Waiting on others:** PR2 (the rig portal) on b3's lowered portal landing (`b3-needle-roof`, b1537fc32 and
  d33ad47a9); ST4's door leaves on `b3-65-doors` and b3's contract at ST4's brief (the doors runtime is b3's); the
  black-glass panes (ST8, ST14) on brief 65's transparency trial (ask the director when they exist).
- **P14's open items, settled** (fix only what a player sees): the 22 loose piece ends (`rib-end-touch`, blocking) are
  P14b; the 26 SECOND ends moved up to 57 studs in the near-parallel band and the cross-try divergence (219 against 211)
  show in the diff report; `Both` into keepout and the parts.rs split are in P14b's dedupes; the tile encoding, model
  names (P19), the stretch rule, intra-rib placement, RibOut's exports (P15 and P16 read the `lattice` tiles), build_cross
  through BuildInputs (P19) and the conservative fill cuts are accepted.
- **Lattice timing** (release, CPU user+sys, load 116 to 138): the whole lattice family on 3 lobes about 2.6 s against
  the Python's 21 s `_lattice`.

## Open

- TODO geom hypot: Python-ported code uses `geom::pymath::hypot` (CPython 3.9; the repo's Python is now 3.15, whose
  `hypot` differs by an ulp; datum's snapshot holds the 3.9 values). `f64::hypot` remains in towerkit `fins.rs`,
  `stone.rs`; roofshell `plane.rs`, `surface.rs`, `lines.rs`; production `envelope.rs`, `portal.rs`; seoul-core
  `facts/rig.rs`; geom `frame.rs`. Move each that ports Python.
- datum's snapshot holds nine lines derived from P (`PLATE`, `CENTRE`, `Z_MAIN`, `Z_LOWER`, `OWN_TOWER_FLOOR`,
  `FALL_MARGIN`, `FALL_Z`): a change to `PLATE`, `Z_MAIN` or `Z_LOWER` in Plan.luau needs a re-bless
  (`cargo test -p datum --test parity -- --ignored bless_snapshot`).
- The skeleton's findings (`docs/detail-notes/62/b5-paused/psskel.md`): 3.2 at face value is about 600 Python constants (port per package
  instead); moving `joint_line` and `drum_line` needs re-exports in `seoul-towers`; move only the `structure` and `shoe`
  keep-out names to seoul-core.
- P19 (the binary): kit and archive sources that two crates add are registered centrally, or they hit DuplicateSource.
- The look-alike value-and-fingerprint types (`KitNumber`, `Derived`, `Sourced<T>`) need one home.
- `pysource/src/lib.rs` is 323 lines; split it.
- TODO kit: list a table's keys and read a partly static table (`Kit.Plan.BAR_COUNTER` is NotStatic at
  `Kit.luau:12054`) so datum lists `P`.
- `segments_cross` stays in P12's `crossings.rs` until a second reader appears, then moves to `poly`.
- Worktrees of landed branches (keepout, datum, prepared, kfix, graphtime, w0, prod, towers, towerkit, shell, joint,
  peers, peers2, seoul, finishes, docs, roofdesign, models, train, datumulp, attrkinds, area) can be removed with plain
  `git worktree remove`; the older b5's `b5-34-streets`, `b5-s7-sky`, `b5-s8-lifts` are not this area's.
