# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. The earlier b4's club record is `b4.md`.

## Live state

- **Brief:** `docs/prompts/62-rust-tooling.md`. Rules: `docs/ops/rules.md` "Tooling is Rust" (all future work on the
  Rust tooling; improvements in scope; parity on outputs), "Computed-result cache", "Construction architecture", "Code
  quality" "The fast gate".
- **Split (the director, 2026-11-11):** b4 keeps the tools (the fast gate, the Rust which_suites with its switch and Kit
  narrowing, the hold file, mjob, mstatus, mwait, the gate-runner switch); **b5 takes the Rust seoul rewrite** (item 3)
  and then item 5 (the other generators), from "Rust seoul hand-over" below.
- **On main:** items 1 and 2 (workspace, `common`, `mjob`, `mstatus`), `mwait` (installed at `~/.cargo/bin/mwait`),
  the whole-tree stop (e3b3ceae2), and the crates `cache`, `checks`, `geom`, `graph`, `kit`, `luaupage`, `planar`,
  `poly`, `pyrandom`, `spatial`.
- **In progress (b4's tools):** `b4-62-which` (Rust which_suites, byte-parity run over 179 cases), `b4-62-gate` (the fast
  gate: incremental, cached, one pass; parity batches over five main commits then the switch, whose guard.py diff goes
  to the director), `b4-62-hold` (the hold file: `places.sh hold`, honoured by run_suites, which_suites, land.sh and
  seoul_plan; built on the trap commit).
- **Toolchain:** `1.99.1-aarch64-apple-darwin` (rustfmt, clippy).

## Rust seoul hand-over (to b5, 2026-11-11)

- **Done:** the approved plan (below, "Plan: the construction crates and seoul", with the director's answers and
  arch-fable's proposals adopted, deferred or rejected); the shared crates on main (interfaces next); no seoul code on
  main yet.
- **In flight when handed over** (b4's helpers, each one commit on its own branch from main 1f942d9d6, finishing at a
  clean point and pushed for b5): `b4-62-score` (seoul-core: archive, frames, rows, elements, page assembly with the
  Elements table, per-element compaction, the tolerance table, a decode and re-assemble round trip of the committed
  pages); `b4-62-tiers` (the Seoul tier table, below); `b4-62-diff` (`plandiff`, the per-element diff report: added,
  removed, moved over 0.1 stud, joined counts, regions such as "former ACCEPT regions", named cases such as SKY GATE's
  corner); a read-only port spec for Roof's interface nodes at `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/roof-interfaces-spec.md` (the tower face query over
  the roof band, `joints_at`, `rig_envelopes`, the seat constants, roof `inputs`). Their shas go to the director as
  they land on the branches.
- **Interfaces to build on** (each crate's `lib.rs` docs are the contract; `tools/rs/README.md` lists them):
  - `geom`: `Vec2`, `Vec3`, the lattice (`Milli`, integer thousandths; `snap`), `Frame` (rows.md's exact transform),
    `Aabb3`, `Solid` (Block, Wedge, Cylinder, Ball, ConvexHull, Prism, Capsule; `support`, `inflate`), `sat::overlap`
    (the Python's SAT), `gjk::distance` and `proximity`, `cut::cut_linear`.
  - `poly` (2D on `geom::Vec2`: clip, subtract convex, offsets, triangulate, convex parts, strip fill, rect fits,
    boxes, spans) and `planar` (`cut_panel`, `coplanar`).
  - `spatial`: `Grid3` (insert, remove, query, pairs).
  - `graph`: `NodeId` (`<tool>.<section>.<kind>.<key>`), `Node::new(id, kind, code, params, inputs, build)`,
    `Graph`, `select_only`, `select_element`, `Executor::new(&pool, Option<&Cache>, workers).run`, early cutoff,
    `Manifest`, `tile_inputs` (keep-out tiles); `encode`/`decode` (postcard).
  - `cache`: `Fingerprint`, `FingerprintBuilder`, `Cache` under `<worktree>/cache/<tool>/`, `code_hash_with_files`
    (include the workspace `Cargo.lock`).
  - `checks`: `CheckId`, `Tier`, `TierTable` (blocking by default for unlisted ids), `Outcome`, `Report` (PASS, FAIL,
    WARN, EXCEPTED lines; the tally; `exit_code`); caller text may not contain FAIL or WARN.
  - `kit`: `Kit::load`, typed lookups by path, `fingerprint(path)` per entry (static evaluation of Kit.luau, KitPalette
    and Plan; 30 ms).
  - `luaupage`: the value model, `Page`, `PageSet::split` at element boundaries (StyLua-formatted output, no
    subprocess), `read_tree` (reads all SeoulPlan pages in 0.6 s).
  - `pyrandom`: CPython 3.9's `random.Random` exactly (int seeds; string seeds not yet: district, maple, skyceiling).
  - `common`: the machine pool (`Pool`, `take_many` for several slots), `runlog`, `status`; `mjob` and `mwait`.
- **Tier table source:** `docs/detail-notes/62/check-review.md` (the user's "Accept, two tweaks") plus
  `docs/detail-notes/62/check-review-corrections.md` (the director's rulings), and a new whole-place part-cap check,
  blocking (`b4-62-tiers` builds it).
- **Acceptance (brief 62 item 3):** zero blocking FAILs per section; the diff report reviewed by the director (with
  "former ACCEPT regions" as one block); a Play look in a test place built from the Rust pages; the named case SKY
  GATE's seat-line corner (b3's `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/impl-gaps.md`; corner at plan (1530.8, -410), the 0.608 joint at (1528.05,
  -418.09), course 85) closed by construction. The Luau side (`SeoulRows.build` element filter and stamps,
  `SeoulGraft` pairing by element id, the deploy reading the Elements table) is the seoul owner's, landing with the
  switch.
- **Seoul commits to carry over:** none with design intent since the plan's start sha e25a6f24c (only the Roof9 page
  drop and its revert, and b4's `seoul_fork.py` process-group stop, which the Rust executor does natively). Pending
  from others: b2's towerfix2 regeneration and b3's second-pass notes for E, the near-foot slot at GUST and SKY GATE
  (`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/impl-E.md`). b5 keeps this list from here.

## Plan: the construction crates and seoul (brief 62 item 3, item 5; rules.md "Construction architecture")

Status: approved by the director (2026-11-11). Facts below were read from origin/main e25a6f24c (a survey; nothing run).

### What the Python tool is today (the facts the design answers)

- 241 files, about 91,000 lines: core 4.3k, Site 3.4k, Stadium 16.4k, Production 8.2k, Towers 30.9k, Below 14.8k,
  Roof 14.0k. 192,074 Parts rows in 19.6 MB of pages (Towers 85k, Roof 48k, Below 24k, Stadium 17k, Production 12k,
  Site 6k). Runs 3.2 min alone; no per-section timing exists.
- Sections run in a fixed order, but the real dependencies run both ways through function calls: Towers and Production
  call Roof (`roof_springs`, `roof_edge`, `roof_envelopes`), Roof calls Towers (`face_section`, `face_band`,
  `kit_members`) and Stadium (`joints_at`); the cycle is held off by "no cuts while a placement runs"
  (`seoul_face_cuts.py`). Every section imports 3 or 4 others.
- Clearances are found after the fact: about 20 fix-up loops (Roof alone: `ribs_resolve` 4 rounds, deck lift 4, clear 2,
  chain 8, stations settle 64, curb 8, fin holes dropping parts) and accepted give-up counts in `seoul_roof_dims.py`
  (`ACCEPT_DECK_SKIN` 285, `ACCEPT_MISFIT_BOARDS` 119, ...). Checks use about 6 ad-hoc hash grids and `PairSweep`; no
  shared index. A part row has no id: only its position, plus Meta `sourceId` per group (Site 31 ... Roof 4,539).
- Determinism: numbers `round(v, 3)`; two seeded `random.Random` users (landscape groves, tower-kit night slots).

### Crates (`tools/rs/`), shared by every generator

Generator-agnostic (district_plan, skygarden, skyceiling, render_plan and later ones use the same ones):
1. `geom`, the kernel: f64 vectors and frames (Roblox yaw/pitch/roll as Python writes them), the solid kinds the rows
   build (block, wedge, cylinder as its row), convex polyhedra, prisms (a plan polygon times a z range), capsules for
   members; 2D polygon clip, offset, convex split and triangulation (the `landscape_geom`, `stadium_geom`, `roof_geom`
   operations); SAT overlap and exact convex distance (GJK) for clearances; and the two cut operations every
   generator needs: `cut_linear` (a member or board minus keep-outs along its axis, as kept intervals) and
   `cut_panel` (a planar piece minus keep-outs, in its own plane). Pure, no I/O.
2. `spatial`: one index (a uniform 3D grid over AABBs, cell size per use) with `query(aabb)` and `neighbours(element)`;
   the keep-out registry and the local checks both use it.
3. `graph`: the build engine (with `datum`, a small crate of the values generators share, as its layer 0). A node is an element: a stable id (`<tool>.<section>.<kind>.<key>`, e.g.
   `seoul.roof.deck.lobe2.run031`), named inputs (other nodes, source items, parameters), and a pure build function
   returning its output (rows, keep-outs it reserves, exported facts other nodes read). It evaluates in dependency
   order on worker threads, each holding a slot of the machine pool (`common::machine_lock`), so it shares the machine
   with the Python runs. `--only <section>` and `--element <id>` select nodes; their inputs come from `cache/` or are
   built.
4. `cache` (brief item 4): `cache/<tool>/<node id>.<fingerprint>.bin`, written to a temp name and renamed, the same write
   deleting every older entry for that node; a miss rebuilds; deleting `cache/` is always safe.
5. `checks`: the tier model (below), the PASS / FAIL / WARN line writer and the grouped tally.
6. `kit`: reads `studio/build/Kit.luau` text into typed values with a fingerprint per top-level field, so a node that
   reads `Kit.Seoul.Roof` rebuilds on that field only (the port of `studio/gates/kit_source.py`'s reading).
7. `luaupage`: writes generated pages in their current shape (flat numeric rows, a `Strings` list, paging at
   `MODULE_CAP`, `Generated by` header) already in StyLua's format (tested with `stylua --check`, no subprocess per
   run), and reads them back (the diff report and the Roof-first inputs use the reader).
8. `plandiff`: the per-element diff report (below).

Seoul-specific: `seoul-core` (archive load, frames, `Ctx`'s constants, the row encoding of `seoul_rows`, and the
types of every fact one section exports to another: tower face sections, rig envelopes, roof springs and edges, stadium
joints), one crate per section (`seoul-roof`, `seoul-towers`, `seoul-production`, `seoul-stadium`, `seoul-below`,
`seoul-site`) so a section's code hash only invalidates its own nodes, and the `seoul` binary (`--check`, write,
`--only`, `--element`, `--diff <python pages ref>`). **Section crates never depend on each other** (Cargo forbids the
cycle the Python has): they depend on `seoul-core` and the shared crates only, and read each other's facts only as
graph inputs, typed by `seoul-core`. The binary links them all and registers their node kinds.

### The graph and node granularity (seoul)

- **Source items:** one per archive object (its ndjson line hashed), one per Kit field read, one per
  `context_plan.py` constant read (GROUND_Z, M_PER_STUD, FALL_Z), the section's fixed parameters.
- **Keep-out producers first,** as their own nodes, built before anything that must clear them: per tower (Needle,
  Gust, SkyGate) the structure and the face sections (`face_section`, `face_band`, `kit_members`, the shoe slots); per
  rig member (6 footings, 6 columns, 1 beam, 30 hangers, 5 rings, 36 cross members) its envelope; per compound (8) its
  fixtures' envelopes (376); the stadium joints and interfaces; the roof's primaries (3 spines, the edges and return,
  the springs and envelopes the towers read); NEEDLE's fin as a keep-out (replacing `roof_fin_holes`).
- **Fill nodes** read those: Roof per lobe and module (ribs per family, deck runs about 116, skin courses grouped per
  lobe and band, the curb), Towers per tower, band and face, Production's rig dressing and monitors, Stadium per bowl
  sector, Below per room (33), corridor (51), stair (12), lift (4), Site per district block and landscape zone.
  Order of a few hundred to about 2,000 nodes; the split is set per section when it is built, measured, not guessed.
- **The DAG, checked** (a read-only trace on origin/main): no primary's *value* depends on a fill; the cycle is only in
  the calls, broken today by the placing depth. The Rust graph splits it in four places:
  - the tower kit's spec becomes `base_spec` (uncut) for every primary that reads it (`joint`, `tower_records`,
    `footprints`, `face_band`, `kit_members`, and the roof's, forks' and wall joints' reads); the exported face cuts
    (fork tie plates, roof shoes) apply only in the skin fill stage and in checks;
  - the roof shoes (`shoe_pairs`) are their own tier: `roof_springs` -> shoes -> `roof_envelopes`;
  - `Stadium.interfaces` becomes fill-free, and `djApproach` is published by the stage fill (it comes from Below's
    heads today);
  - Below's layout, built three times today from different table sets, is one node with declared inputs.
  The layers in order: datum; primaries (archive geometry, `rig_envelopes`, `joints_at`, the uncut tower spec, roof
  `inputs`, springs, edge, return, spine curves); the shoes; `roof_envelopes`; then the fills; then the cross-element
  assertions.
- **Compaction** (joining touching boxes, dropping hidden rows) runs inside each element's node, never across elements,
  so an element's rows are final when it is cached.

### The keep-out model

- `KeepOut { owner: ElementId, class, solid, clearance }`: the solid is a convex polyhedron, a prism or a capsule,
  already inflated by its clearance (the clearance values are the Python's named constants, carried by name). `class`
  names what it protects (structure, headroom, fixture, fin, walkway) and each placement rule says which classes it
  must clear.
- A **registry** per run, filled in graph order, indexed by `spatial`. Keep-outs reach fills through **keep-out tiles**:
  one graph node per tile of a coarse grid, whose input is every producer whose keep-out bounds touch the tile, so its
  fingerprint changes when any keep-out entering that tile changes. A fill node's region (its AABB from its own
  placement inputs, never from keep-outs) names the tiles it reads, and those tiles are its inputs, so a new keep-out in
  its region rebuilds it and nothing else can. It queries them by its AABB and places with `cut_linear`, `cut_panel` or a
  candidate rule that picks the first clear candidate from a fixed list. Never place, test and nudge in rounds.
- The Python's fix-up loops and accepted counts are each mapped to the keep-out or rule that replaces it, section by
  section, when that section is built (Roof's list above first). A conflict found then is fixed at its source.

### Page assembly

Nodes return rows in element-local form. Page-global numbering (the `Strings` list, Meta by first use, `ModuleRows`
ranges, paging) is assigned when the pages are assembled, in a fixed element order (the graph's id order, not
completion order), so a parallel run and a cold or warm run give byte-identical pages.

### The expected diff, from the graph

Each write also emits an element manifest: element id, output hash, page and row range. A deploy's expected diff is
the elements whose output hash differs between the live build's manifest and the new one, as chunks. Using it on the
place needs the Luau side to read the manifest (`SeoulGraft`, `SeoulFingerprint`, `SeoulPatch`, owned by others).

### Cache keys

`fingerprint(node) = sha256(tool, node kind, the code hash of the node's section crate and of the shared crates it
links (build.rs hashes their sources), the node's parameters, each input's fingerprint in input order)`. A source
item's fingerprint is the hash of its own text (the archive line, the Kit field's text, the constant's line).
A built node's **output** also gets a hash; readers key on the output hash, so a rebuild that produces the same output
stops the rebuild there. The cold and warm comparison the rule asks for before deliveries is a test of the binary:
the same sha cold and warm gives byte-identical pages.

### The tiers

- Every check has a stable id (`seoul.roof.deck.clear_of_fills`), a tier (`Blocking` or `Warning`) and a scope (the
  element it checks and the neighbours `spatial` gives it). The tiers live in one checked-in table (`tiers.toml` in the
  crate) that the user's check review fills; the binary refuses to run with a check missing from it.
- Lines: `PASS`, `FAIL` (blocking), `WARN` (a warning-tier failure), each with its check id, element and numbers;
  `GATED` and `INFO` as today. The exit status is 1 only on a blocking FAIL. A grouped tally ends the run (one line per
  distinct check, as BUILDER.md's grep).
- Since clearances hold by construction, the clearance checks become assertions over each changed element and its
  neighbours.

### The diff report (the acceptance the director reviews)

`seoul --diff <ref>` reads the Python pages at a main sha (through `luaupage`'s reader) and the Rust output, groups
both by element (Meta `sourceId` and group; the Rust rows keep the Python's `sourceId` so the two line up), matches
parts inside each element by shape, finish and size, then nearest centre, and lists per element: parts added, removed,
and moved more than 0.1 stud (`MOVE_TOL`, from the brief), with counts first and the worst moves. Output: one text
report plus a CSV, in the job's log folder.

### Development order

1. `geom`, `spatial`, `graph`, `cache`, `checks`, `kit`, `luaupage` with their own tests (helpers in parallel).
2. `seoul-core`, then the interface nodes Roof reads that no committed page carries: each tower's outline over the roof
   band (`seoul_roof.towers`, `seoul_roof.py:282`: `outline_at`, edges, members, stone and fins from the tower kit's
   face query), the stadium joints, `rig_envelopes` and the seat constants. These are ported as early Rust interface
   nodes (not a one-off dump of the Python values, which would freeze them while brief 60's Towers fixes keep landing),
   so "Roof first" builds those nodes first; Roof's peers in its checks (their Parts rows, `Towers.Terraces`, `Production.Rig.Rings`,
   `Stadium.interfaces`) come from the committed pages through `luaupage`.
3. Roof, then Towers, Production, Stadium, Below, Site; each section's diff report to the director as it reaches zero
   blocking FAILs. The switch is one commit once all six are done.
- Seoul commits on main since the plan's start sha are listed below and carried into the design as they land.

### arch-fable's proposals (static reading at main bda149003): adopt, defer, reject

1. **Checks see what ships** (lattice of integer thousandths in the kernel; join and hidden removal inside the element
   before its checks; one tolerance table). **Adopt**, in `geom` and `graph` from the start: it is why compaction runs
   inside each node above, and it removes the half-tolerance fitting. The tolerance values keep their Python names, each
   a named row of one table (the director: Below's 1e-3 and the 0.01 stay separate rows).
2. **Closure by construction** (a covering surface is a partition of its domain minus keep-out footprints; shared
   edges; a topological closure assertion replacing sampled cover checks). **Adopt** for Roof's deck and skin and later
   the ground plates; the skin's lap rules come from b3. Anything that changes a visible joint goes to the director.
3. **Interfaces are nodes; four layers** (datum; interfaces, which publish keep-outs; element geometry; cross-element
   assertions), with a small datum crate shared by district and Seoul. **Adopt**: this is the primaries and fills split
   above, named better; the `datum` crate joins the shared list and ends the runpy loop when district_plan moves.
4. **The element is the unit downstream** (chunk model = element id; pages cut at element boundaries with an Elements
   table; `SeoulRows.build` with an element filter and stamps). **Adopt on the generator side** (the manifest above
   becomes the Elements table on the pages). The Luau side (`SeoulRows`, `SeoulGraft`, placement Meta) is other
   owners' code and changes how deploys run: **for the director to assign**.
5. **One checker for every pipeline** (Luau constructors dump element-tagged parts in the row schema; the kernel checks
   them). **Defer** to after seoul's switch; the row schema stays the interchange so it remains possible.
6. **Templates** (Protos plus Instances rows for Towers and Production). **Defer**: it changes the page format and the
   Luau reader, and saves bytes, not rounds. Revisit when Towers is built. Fewer or larger parts for repeated detail
   (bolts, tenons, shingles) is left out: it changes the look (the director).
7. **Accepted exceptions as named element pairs, not count budgets.** **Adopt** (the director, 2026-11-11: accepted for
   the Rust design; no accepted number changes): the tier table carries the named pairs.
8. **Index and runner specifics** (3-D index; one decoded part store for all checks; no re-emission to check; "pages
   are current" as a fingerprint compare). **Adopt**: `spatial` is 3-D, checks read node outputs, and the freshness
   check compares the manifest's hashes instead of generating twice.
9. **A small runtime module beside the geometry pages** (banks and landmarks, so `SeoulBanks` stops requiring all of
   SeoulPlan). **Defer** to the switch: a game-code change for the lifts' owner, noted for the director.
10. **Parts per element and per root against the cap on every run.** **Adopt**: one summary block from the manifest.
11. **District and render_plan notes:** read when order item 5 starts.

### The director's answers (2026-11-11; the plan approved as written)

1. Checks without a tier from the user's review are **blocking** until the review assigns them (the director brings the
   review to the user after brief 60's Play; the table takes its answers).
2. Port Python's **MT19937**, `uniform`, `randrange` and `sample` exactly, so seeded parts don't show as moved (a small
   `pyrandom` crate).
3. The diff report **may join touching parts** within an element on both sides before matching, printing raw and joined
   counts.
4. The `ACCEPT_*` give-ups disappearing is expected; the diff report groups those regions as their own section,
   **"former ACCEPT regions"**, reviewed as one block. A look question for the user only if a region changes shape a
   player would notice beyond removing the defect; the Play look covers that.
5. **b4 owns the Luau side too:** `SeoulRows.build`'s element filter and stamps, `SeoulGraft` pairing by element id,
   the deploy reading the Elements table (Edit-time build code, stays Luau); it lands with the switch and the acceptance
   Play exercises it. Ask the director for a test place then.
6. Roof first, its interface nodes ported as Rust nodes, not a dump.

