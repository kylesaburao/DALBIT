# b5: the Rust seoul rewrite and the other building generators

b5's durable state (docs/builders/README.md). Created 2026-11-11 by the director for brief 62 order items 3 and 5 (the
user: "Expedite on b4 rust tooling work. I want ALL future work to be based on the rust tooling"; "Start it now" for the
Rust seoul rewrite; "expedite and parallelize for thoroughness and clear improvements"). No test place. b5 updates this
file at each step end and before the director stops or compacts. The earlier b5's lifts, sky and streets record is
`b5.md`; the brief 46 lasers record is `b5-lasers.md`.

## The area

- **The `seoul` crates** (`tools/rs/seoul-*` and the `seoul` binary): the plan, its six sections (Roof, Towers,
  Production, Stadium, Below, Site), the checks and the page writer, rewritten whole and re-architected per brief 62
  order item 3 and `docs/ops/rules.md` "Construction architecture": keep-outs first, fingerprinted elements on the
  `graph` crate with the cache, local checks through `spatial`, the two tiers, the expected diff from the graph, no
  fix-up loops. Better algorithms are expected, not a port ("Tooling is Rust": parity is on outputs, and seoul has its
  own acceptance).
- **After seoul, order item 5:** district_plan, skygarden_plan, skyceiling_plan, render_plan and the remaining
  `*_plan.py`, one at a time, each a Rust crate on the shared kernel and graph with item 3's acceptance.
- **Crates (agreed with b4, 2026-11-11):** b5 owns the kernel and graph crates the generators use (`geom`, `poly`,
  `planar`, `spatial`, `graph`, `checks`, `luaupage`, `kit`, `pyrandom`, and the new `keepout` and `datum`); b4 keeps
  `common`, `cache`, `mjob`, `mstatus`, `whichsuites`, the gate and the suites. A change in the other's crate is messaged
  first (SendMessage "b4").
- **The Luau side of the switch** (the director, 2026-11-11): `SeoulRows.build`'s element filter and stamps,
  `SeoulGraft` pairing by element id, and the deploy reading the Elements table. Game-side Edit-time Luau, written by
  implementers: it merges at its MOONLIGHT turn (`docs/ops/rules.md` "When studio/build merges"), new files enter the
  code-quality gate at 0, and it runs in a test place before any MOONLIGHT use (ask the director for one then).
  - **Folders and Models** (the director; a user-reported bug: hovering towers outlines all of `Workspace.DalbitSeoul`, a Model, and lags): the Rust output builds `DalbitSeoul` and its sections as Folders and each element as its own Model, so hover and click outline one element. The package audits every reader that treats `DalbitSeoul` or a section as a Model (SeoulGraft, gates, Snapshot, `GetBoundingBox`, `PrimaryPart` callers) and changes it; every built part is locked except the editable finishes (towerfix2 does this in Python now). The audit so far (session-local, may be gone): `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5/luau-folder-audit.md`.
- **Moved to b6 (brief 64 item 17):** the Folders and Models package and the deploy tooling below, since the
  Towers facades are the first Rust deploy; b6 reads this section as its spec.
- **The deploy tooling on the Rust output** (the director, 2026-11-11; user-approved, the process analyst's items 1 and
  2, "Construction architecture" point 5), built once the Roof is under way and before the first Rust deploy:
  - the **Studio deploy driver**: one Luau module that runs, per section from a generated call plan, the fresh tree,
    the sibling build, `SeoulGraft.plan`, apply (or the `SeoulPatch` route), locks, counts, console and the stray
    check, yielding per chunk; it stops at the first blocking result keeping what is applied ("keep, resolve,
    resume"), returns one verdict (with the turn-log line) read by one short call, and resumes from that section;
  - the **generated expected diff**: one command printing the changed elements per section from the live stamps and
    the graph's manifest fingerprints, which the driver compares with `plan.paths` itself.
- **Not mine:** the Python seoul generators keep their owners until the switch (b2: towers, site, roof by area; b3:
  the roof's brief 60 second pass). Their fixes land in Python and b5 carries each one's intent into the Rust design
  (the list below).

## Start point

- The approved plan: `docs/builders/b4-rust.md`, "Plan: the construction crates and seoul" (with the director's answers
  and arch-fable's adopted proposals) and "Rust seoul hand-over".
- The tier source: `docs/detail-notes/62/check-review.md` and `check-review-corrections.md`, plus a whole-place part-cap
  check, blocking.
- Helper conventions for every crate brief: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/crate-conventions.md` (b4's; the quality bar, the machine, git).
- Scratchpad paths in this file are session-local (this session's scratchpad above) and may be gone in a later session;
  everything durable is in the repo.

## Branches taken over from b4 (each one commit from main 1f942d9d6; b4 sends the shas)

| Branch | Worktree | What |
|---|---|---|
| `b4-62-score` | `../k-bbq-roblox-b4-score` | `seoul-core`: archive load and frames, the row model, `ElementId` and `ElementRows`, page assembly at element boundaries with an Elements table, per-element compaction, the tolerance table, a decode and re-assemble round trip of the committed pages |
| `b4-62-tiers` | `../k-bbq-roblox-b4-tiers` | the Seoul tier table (CheckId allows `-`; a `retired` tier refused at report time; the whole-place part-cap check, blocking) |
| `b4-62-diff` | `../k-bbq-roblox-b4-diff` | `plandiff`: per element, parts added, removed and moved over 0.1 stud, joined counts, regions ("former ACCEPT regions"), named cases (SKY GATE's seat-line corner), text and CSV |
| (spec) | `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/roof-interfaces-spec.md` | a read-only port spec for Roof's interface nodes: the tower face query over the roof band, `joints_at`, `rig_envelopes`, the seat constants, roof `inputs` |

## Acceptance (brief 62 order item 3; no byte parity)

At one main sha, for every section: zero blocking FAILs; a per-element diff report against the Python output (added,
removed, moved over 0.1 stud), with "former ACCEPT regions" as one block, reviewed by the director; a Play look in a
test place built from the Rust pages (the director arranges it). The named Roof case: SKY GATE's skin hole and 0.608
joint at its 10-stud kit-outline step at the seat-line corner (plan (1530.8, -410); the joint at (1528.05, -418.09),
course 85), closed by construction and shown as its own case. The tool switches whole, in one commit, once all six
sections are done.

## Python Seoul intents to carry over

Kept from b4's list (none with design intent since e25a6f24c) and added to as fixes land.
1. **towerfix2** (b2, branch `b2-sp-towerfix2` 49224d1ec; `seoul_towerkit_{values,sink,band,collar,bracket,cap,skin,
   prism,show}.py`):
   - lock flags: band, collar, bracket and cap parts carry FLAG_STRUCTURAL `s` (as fin, crown and roofstone); the
     skin's TRIM (lattice, slot screen frames, dark backs) is `ds`; lights (band warm line, glow panels) and planting
     stay editable;
   - `PIECE_FLAGS` lists every kit piece with the flags its kind requires (`EDITABLE_FINISHES` light and planting need
     none; `required_flags(piece, finish)`), and the sink refuses any part missing them: in Rust a per-element
     assertion at row emission, blocking;
   - chamfer lines sampled by length: each `chamfer_line` span through `chamfer_nodes` cut into
     ceil(length / CHAMFER_SAMPLE) equal strips, CHAMFER_SAMPLE = BAND_LIFT_RUN / EAVE_SEGS (24 studs); runs, ids,
     order and topology unchanged (127 runs); eave lines unchanged; about +1,272 strip parts (NEEDLE 492, GUST 476,
     SKY GATE 416); b2 sends the regeneration's exact counts.
2. **Roof ribfill** (b3, `b3-60-ribfill`): a deck board's lift is the met part's exact highest point inside the board's
   plumb footprint, over the board's underside along its normal (`seoul_roof_deck_lay.rise`), in one placement (no
   CLEAR_ROUNDS). The skin's inner face is a keep-out the deck rows stop at (the director's call). Corners and
   crossings on lines of constant s or w take the line's exact value (`_clip_sw`, `_at_s`) with no tolerance (a
   one-ulp mismatch had split a board into a 0.03-wide staircase).
3. **Roof accepted list** (b3, main 4e6daaddb, `studio/context/tests/roof_accepted.py`): the Roof FAILs the user
   accepted until the Rust roof ("Ship now, all warn", "Wait for Rust roof"), which the Rust roof closes by
   construction: SKY GATE's 4-sample skin hole and 0.608 head joint at the 10-stud kit-outline step (1530.8, -410);
   lattice 0.123 inside a spine; skin-in-skin 67/65; edges into plate 0.200; interpenetration 74 past brief 46; E 1.957
   against 2.0 by GUST and SKY GATE; landing seats 0.0738.
4. **Roof module split** (b3): `seoul_roof_deck` into base/cover/board/run/lay/write/checks and `seoul_roof_checks`
   into names/solids/clearance/outlines/lines/peers; pure moves, identical output (a module map for the port).
5. **The bronze tie's end landings** (b3, the director's call; no Python fix): landing targets in the Rust Towers'
   keep-out design. Brief 60's Corrections re-aim GUST's two runs and GustSkyGate's last leg from their last crossing to
   the shaft's drum face (turns of 6.2 to 6.7 degrees, plates whole on stone at z 74 to 79). On the built towers none are
   re-aimed (`studio/context/tests/seoul_stadium_wall_forks_land_test.py` holds the AIMED set): NeedleGust at Gust meets
   the column 005/006 pilaster face at (1618.07, 60.47, 78.32); GustSkyGate at Gust (1514.44, 2.21, 78.17) on a 16.62
   facet; GustSkyGate at SkyGate lands on the shaft at (1537.07, -428.31, 69.58), plate z 67.51 to 73.34, below the band;
   SkyGateNeedle at SkyGate meets the column 004 pilaster at (1618.08, -460.45, 78.32); the NEEDLE ends sit at z 78.33 on
   the fin-side facets. The rule: each plate seats whole on one face within COPLANAR_SET, re-aimed per the brief's list.
6. **Pending:** b3's second-pass notes for E, the near-foot slot at GUST and SKY GATE (`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/impl-E.md`).

7. **Brief 65, black glass** (b3 sends the spec; Stadium section): fixed black-glass panes in every cell of the wall forks' X-lattice band (z 67 to 110, about 45 bays: per bay a triangle at the ring beam and at the edge beam, 2 wedges each, and diamonds between, 4 wedges each; about 350 to 700 parts with thin bronze beads), fitted per cell from the fork geometry (the band twists with the lean) on the forks' inner faces (forks stay climbable outside and on their inner face; climbing through the cells ends). Louvre band (z 30 to 55): one dark pane per facet behind the blades (about 60 to 120 parts), blades outside. A new Palette entry, stadium black glass (near-opaque black, the user's yes; transparency from a test-place trial; Eclipse glass 12,12,14 T0.5 is too clear). Fixed, nothing moves. Today's owners: `seoul_stadium_wall_forks*.py`, `seoul_stadium_wall_louvres.py`. Roof's open-band check (`seoul_roof_fork_rules` OPEN_BAND_MIN) needs a rule for the panes; doors (b3, game code) take the same glass.
8. **NEEDLE through the stadium roof** (brief 60 "NEEDLE through the stadium roof"; b3 fixes it in Python inside towerfix2): in Rust no tower element enters the stadium. The roof's outer skin, the drum wall and the rig clearance are keep-outs (`stadium-roof-skin`, `stadium-drum-wall`, `stadium-rig-clearance`, `docs/detail-notes/62/rust-roof.md` section 4) reserved by the Roof, Stadium and Production primaries before any tower element; the blocking check `towers.clear-stadium-envelope` covers it (b3 sends the Python check that was missing). GUST's and SKY GATE's pilasters stop at the same envelope.

## Design additions to the approved plan (adopted by the director, 2026-11-11)

From the Seoul analyst's report (`fable-seoul-efficiency.md`, measured shares marked there) and the generators analyst's
(`fable-generators-efficiency.md`), on top of b4-rust.md's plan:
1. **Every check is a cached graph node** keyed by its check id, the element's output hash and its neighbours' output
   hashes, selectable with `seoul --check-id <id>`. A suite is one `seoul --check` over cached outputs and no suite
   builds a section once the tool switches; the suite rewrites are part of the switch commit.
2. **Fills never call the set checker per candidate:** a candidate is tested against the keep-out registry (one solid
   against the registry). `geom::sat` gets prepared solids (polyhedron, face axes and edge directions built once; box
   against box on its fixed 15 axes), which the registry stores. Roof's rib mitres and pads are ported as keep-out
   queries first (the Python spent 72% of the lattice build's first 21 s in `mitre.clear`'s per-candidate checks).
3. **Checks split per element and check id** (Towers per tower, band and check). The run summary prints the ten slowest
   nodes and the critical path (graph's `RunReport`).
4. **Pages:** luaupage's pack writes them; `Root.version` comes from the element hashes; a page whose bytes are unchanged
   isn't rewritten.
5. **Node outputs are immutable and shared** (no deep copies); a fill node exports the layout facts its checks read
   (joints, cuts, dropped pieces), so no check rebuilds a layout or re-emits rows.
6. **One `contacts(a, b)` node** per neighbouring element pair, which every overlap, coplanar and clearance check
   filters (the per-solid preparation, not the broad phase, was over 60% of a Python sweep).
7. **`datum`** (context_plan's values, read through `kit` for Plan) is layer 0 now, inside the seoul work; district's
   street network and Site interface are designed as nodes during seoul's Site section.
8. Shared crates (`geom`, `graph`, `planar`, `spatial`) take these changes on b5's branches, existing tests kept green;
   b4 gets each sha. The graph cache is the shared one (the main checkout's `cache/`, `cache::shared_root`).
9. **No fin holes** (the user, brief 60/62 at 3c9977006: "the stadium roof intentionally stops before the concrete mass"; the director's earlier cut-the-holes call is withdrawn): the roof closes over the bowl and the towers stop at the stadium's outer envelope; the curb (`house.roof.fin_curb.*`, `seoul_roof_curb.py`) covered only fin-hole rims and is dropped.
10. **Crest seams** (the user, "Every tower's steps"): seams only on the beak-bridge rays, at every inward step of every tower's outline; never at every inner chain vertex, never a bend threshold. If the course-85 split doesn't close 0.608, the measured figure goes to the director. The P15 brief says so.
11. **Each tower keeps its own visual language** (the user, brief 62: "I still want each tower to maintain a distinct visual language"): anything a tower shows is a value of that tower's own `Kit.SeoulTowers`/`SeoulTowerKit` entry, never one shared value; shared rules cover clearances, keep-outs and cuts only. Crest seams take each tower's own steps and joint finish, with a per-tower on/off switch (all three on).

## Item 5 order (the director, 2026-11-11, from the generators analyst)

1. `datum` now, inside the seoul work; 2. district's street network and Site interface as nodes during seoul's Site
section, then the rest of district (its six fix-up loops replaced by keep-out placement; `check_traffic` tests loop
pairs only where their paths come near); 3. one walk-clearance module (a clearance field plus a widest-path pass), then
npc_approaches and render_plan (`Plan.luau` stays byte-identical through render_plan's rewrite); 4. skygarden and
skyceiling; 5. render_elevations, if still used. No new "committed pages equal generator output" suite: the graph's
generated expected diff covers it. The numerics driver is b4's.

## Live state

- **Landed on main:** this file (2be6f748d), the tier table (a96b4c44f), graph timing (ad6e20b0b), `keepout` (f93865b2f), `seoul-core` (96e94ad0e), `plandiff` (00a901f6a), `datum` and `docs/detail-notes/62/rust-roof.md` (6147e8f3f), prepared solids (3d856834f), kernel fixes (3d095ab2f).
- **In flight:** integration pass 1 on `b5r-62-seoul` (w0, prod, towers, towerkit, shell; then joint, peers). Oracle dumps ran at main 7c0aca4d1 (six JSON fixtures in the session scratchpad `$S/b5/oracle`, Python CPU 99 s); the Rust comparisons are pending. `rust-roof.md` follows the latest Roof decisions on `b5r-62-roofdesign`.
- **Next:** wave 2 (primaries, spines, edges, facts, envelopes, shoes), then the fills.

## Open

- TODO geom: move datum's pymath (CPython 3.9 `hypot`, `radians`, `degrees`) to `geom`; `geom/src/vec.rs:52` and `poly/src/rect.rs:66` use `f64::hypot` in Python-ported code (it differs from `math.hypot` on about 38% of pairs). After `b5r-62-prepared` lands.
- TODO seoul-core: `pyconst` duplicates datum's GROUND_Z, M_PER_STUD and FALL_Z; make it read datum.
- TODO kit: list a table's keys and read a partly static table (`Kit.Plan.BAR_COUNTER` is NotStatic at `Kit.luau:12054`) so datum lists `P`.
- datum ints: if a Rust district or skygarden must match byte for byte and a CPython int reaches the output unchanged, keep int-ness for that field.
