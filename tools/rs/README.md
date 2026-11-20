# tools/rs: the Rust tooling workspace

New tooling is Rust (the user, 2026-11-11; `docs/ops/rules.md` "Tooling is Rust"). Every new tool, checker, generator
or runner is a crate in this Cargo workspace, one crate per tool. Existing Python and zsh tools are rewritten whole, one
at a time, and keep running until their Rust rewrite reaches byte-identical parity. The procedure, quality bar and order
are in brief 62 (`docs/prompts/62-rust-tooling.md`); the owner is b4 (`docs/builders/b4-rust.md`).

## Build and check

From this folder (`rust-toolchain.toml` pins the toolchain, 1.99.1 with rustfmt and clippy):

- `cargo build` builds every crate to `target/` (gitignored); binaries land in `target/debug/`, or `target/release/`
  with `--release`.
- Each worktree builds and tests with its own cargo target, never another checkout's (`CARGO_TARGET_DIR` unset for the
  in-tree `target/`, or a folder of its own): cargo builds a workspace crate as one unit in every checkout that shares a
  target and treats it as fresh by file times, so a shared target can test another tree's code (`docs/BUILDER.md`).
  `check.sh`, `bin/run_suites`, `bin/which_suites`, `bin/mhold`, `bin/hudicons`, `bin/numerics`, `bin/mockrun`, `bin/msizes` and `bin/idfill` refuse a `CARGO_TARGET_DIR` that is
  the machine's shared build folder itself (the wrappers' `SHARED_TARGET`, which check.sh reads from `bin/run_suites`; a
  trailing `/` dropped, `/tmp` read as `/private/tmp`) with one line naming this rule and the allowed route, and exit
  with their `REFUSED_EXIT`: check.sh's is `check.sh: FAIL at target: ...` on stdout, a wrapper's is on stderr. The
  wrappers take a folder inside it. `suites/tests/wrapper_tree_test.rs`, `suites/tests/check_target_test.rs` and
  `mhold/tests/wrapper_test.rs`, `numerics/tests/wrapper_test.rs`, `luaubundle/tests/wrapper_test.rs`, `msizes/tests/wrapper_test.rs` and `idfill/tests/wrapper_test.rs` check it.
- `./check.sh [--all]` runs `cargo fmt --check -p <crate>` and `cargo clippy -p <crate> --all-targets -- --no-deps
  -D warnings`, then `cargo test`, for only the crates the change touches and their reverse dependents (the steps
  checkset's selection names, `Selection::steps`: no clippy for tests only, below), stopping at the first failure, and ends on one line: `check.sh: PASS`, or `check.sh: FAIL at <step>` (`target`, `hold`, `select`,
  `fmt`, `clippy` or `test`) with the failing step's exit code. Every cargo step runs under 8 machine-pool slots
  (`mhold slots check`, below), with cargo's jobs and test threads capped at them; a lower `CARGO_BUILD_JOBS` or
  `RUST_TEST_THREADS` from the environment stands: set `CARGO_BUILD_JOBS=2` while the director has announced a delivery
  regeneration (brief 62 rule 5). When the holder can't be built or hold the slots, the line is
  `check.sh: FAIL at hold`.
- The `checkset` crate picks the crates and the steps (`cargo run -q -p checkset`, its output's one home
  `Selection::output`: the line, the steps on one line, then cargo test's arguments), and check.sh prints its line
  first:
  - **The change** is the workspace's paths in `git diff --name-only --no-renames <base>...HEAD`, its uncommitted
    changes and its untracked files. The base is `CHECK_BASE` when set, else the merge-base with `origin/main`
    (`tools/land.sh` runs check.sh after rebasing onto `origin/main`, so there the base is `origin/main`).
  - **A crate changes** when a changed path lies in its folder (by `cargo metadata --no-deps`), or when a changed
    wrapper in `bin/` names it on its `CRATE=` line (`bin/which_suites` → `whichsuites`). Its **reverse dependents**
    are the workspace crates that depend on it by path, of any kind (normal, dev, build), transitively.
  - `check.sh: testing <crates> (changed: <crates>; reverse dependents: <crates>)` runs
    `cargo test -p <crate> ...` once for the set.
  - `check.sh: testing everything (<reason>)` runs `cargo test --workspace`: with `--all`, when there is no
    merge-base, or when a workspace-wide file changed (`Cargo.lock`, `rust-toolchain.toml`, the workspace's
    `Cargo.toml`, `rustfmt.toml`, `clippy.toml` or `check.sh`).
  - **Added crates** are the exception: when the workspace's `Cargo.toml` and `Cargo.lock` change only by added
    `members` entries and added `[[package]]` tables (read structurally, base at the merge-base against the working
    tree), the added crates count as changed. Any other change to them (a version, source, checksum or dependency
    list of an existing package, a removed member, a profile, a workspace dependency, lints) or a file the strict
    reader can't parse tests everything, with the reason after the file names.
  - **Data only:** when every changed path is a file in checkset's data map (`checkset/src/data.rs`: each file in a
    crate's `data/` or `oracle/`, and the page sources outside the workspace a data file is made from, below) that
    names its test programs, all in one crate, `check.sh: testing <crate> --test <programs> (data only: <files>)` runs
    `cargo test -p <crate> --test <program> ...` (the towers pages a data file reaches through the full run have no suite: the Rust crate's own tests check them).
    Any Rust source, a
    manifest or lock, `check.sh`, a file the map tests whole or doesn't hold, or two crates' files take the rules above;
    `checkset/tests/data.rs` holds the map to every data and oracle file and to existing programs.
  - **Tests only:** when every changed path is a file in a crate's `tests/` folder (right under the crate's own; a
    `src/tests/`, a README, a data or source file beside it takes the rules above),
    `check.sh: testing <crates> (tests only, no clippy: <files>; reverse dependents: <crates>; tests reaching them:
    <crates>)` runs `cargo fmt --check -p` and `cargo test -p` for the changed crates, their reverse dependents and
    every other crate whose test sources name `../<changed crate's folder>/tests/` (a `#[path]` or a fixture path:
    whichsuites' `tests/wrapper_tree_test.rs` takes suites'), found by a scan of the test sources (`checkset::sources`),
    with no clippy and no workspace build. `checkset/tests/tests_only.rs` holds the selection and
    `checkset/tests/check_steps.rs` check.sh's steps.
  - The page sources outside the workspace are the lines of `checkset/outside.txt` (paths from the repository's top),
    their one home: checkset counts a changed one as `:/<path>`, and `tools/land.sh` runs check.sh for a range that
    changes `tools/rs/` or one of them (`checkset/tests/data.rs` holds land.sh to reading the file).
  - A change to a file the wrappers source (`bin/prebuilt`, checkset's `WRAPPER_HELPERS`) changes the crate of each
    wrapper in `bin/` that names it on a `KEY=` line (`PREBUILT=prebuilt`).
  - `check.sh: testing nothing (no crate changed)` runs no check: a change only to this README, a wrapper naming no
    crate or files outside the workspace. A range with no `tools/rs/` path and no page source never runs check.sh
    from `tools/land.sh` (`suites/tests/land_rebaseline_test.rs`'s `a_range_without_tools_rs_runs_no_rust_check`).
  - **The workspace-wide files** (`checkset::select::EVERYTHING_FILES`, the one home of the list): `Cargo.toml`,
    `Cargo.lock`, `rust-toolchain.toml`, `.cargo/config.toml`, `.cargo/config`, `rustfmt.toml`, `clippy.toml` and
    `check.sh`. Only a change to one of them (other than crates added to the manifest and lock) runs the whole
    workspace's fmt, clippy and tests, as does `--all`; every other change checks only the crates it reaches.

## Quality bar (brief 62 rule 4)

- `check.sh` passes on every commit.
- No `unsafe` (`unsafe_code = "forbid"` for the workspace); no `unwrap` or `expect` outside tests (clippy denies both;
  `clippy.toml` allows them in tests, and each integration-test file allows them at its top for its helpers).
- Named constants for every literal, carrying the Python names of a ported tool; doc comments on each public item;
  small modules.
- Dependencies stay minimal, and `Cargo.lock` is committed.
- A tool's tests are ported with it, run offline under `cargo test`, and never touch the machine's real lock files:
  each uses its own lock path under the target's temp dir with a small explicit pool size.

## Crates

| Crate | Binary | Replaces |
|---|---|---|
| `cache` | none (library) | nothing; the computed-result cache (`docs/ops/rules.md` "Computed-result cache"): sha256 fingerprints, crate code hashes for `build.rs` (the sources of a crate and of every path dependency in its `[dependencies]` closure, read from the manifests, and the workspace's `Cargo.lock`), and atomic entries at `<main checkout>/cache/<tool>/<item>.<fingerprint>.bin`, the one cache every worktree shares (`shared_root`, `Cache::open_shared`) |
| `checks` | none (library) | nothing; the plan generators' check tiers (a checked-in tier table of blocking, warning and retired checks with named exception pairs; a retired check can't be reported), their PASS, FAIL, WARN and EXCEPTED lines (only a failure's line holds FAIL, only a warning's WARN), the tally, the summary and the exit code. `tables/seoul.tiers` is the Seoul plan's table from the user's check review (brief 62), hand-curated, until a seoul crate takes it |
| `checkset` | `checkset` (run by `check.sh`) | nothing (a new tool): the crates `check.sh` tests for a change, the changed crates and their reverse dependents ("Build and check" above) |
| `clash` | none (library) | nothing: the plan generators' local clash and contact checks (`docs/ops/rules.md` "Construction architecture" points 3 and 4), generic over the caller's element ids and finishes: element bounds (the union of their parts' boxes) in `spatial`'s grid, exact part tests only inside overlapping element pairs (`keepout::clash_prepared` for overlap, GJK for touch, `planar::coplanar_overlap`), declared contacts (`Contacts`: joints, seats, bearings, and the tier table's `except` pairs as excepted), the visibility classifier (same-finish coplanar pairs hidden, with the `TEXTURED_SAME_FINISH_COUNTS` switch, and overlaps buried in one opaque part), and each pair's raw findings cached through `cache` by both elements' fingerprints, the check and its code hash; pure, no I/O beyond the cache |
| `common` | none (library) | nothing; it shares `studio/gates/machine_lock.py`'s pool, so Python and Rust runs take slots from one pool |
| `datum` | none (library) | nothing; layer 0 of the construction graph: `studio/context/context_plan.py`'s values the plan generators read (its constants, `TOWERS`, `DESIGNS`, `TIER`, `OWN`, `DETAIL`, `CITY`, `TAXI_ROUTES`, `P` through `kit` and what derives from it, and the helpers `rect`, `extents`, `rect_dist`, `catmull`) as typed values with Python's bits (CPython's `math` through `geom::pymath`, re-exported), each a fingerprinted graph source item; a parity test against a committed snapshot of its values, with a check that every top-level name context_plan.py defines is ported or skipped |
| `gate` | `code_quality` (run as `tools/rs/bin/code_quality`) | `studio/gates/tests/code_quality_test.py`: the code-quality gate, incremental and cached, its output byte for byte the Python's |
| `geom` | none (library) | nothing: the shared construction kernel (vectors, the output lattice, row frames, solids, SAT, GJK, `cut_linear` whose kept pieces never overlap a keep-out deeper than `tol` under SAT, `cut_linear_prepared` on prepared keep-outs with the same results, `Prepared` solids built once for repeated SAT and GJK tests, and `pymath`, CPython 3.9's `hypot`, `dist`, `radians`, `degrees`, `isclose`, float `%`, `divmod` and `math.remainder`, and `round` (`pyround`, the output lattice's rounding) with the Python's bits for ported code), pure, no I/O; an optional `serde` feature (off by default) derives serde on the values a `Solid` holds |
| `graph` | none (library) | nothing; the shared build engine: element nodes keyed by fingerprints, early cutoff, a parallel deterministic executor on the machine pool, and the manifest |
| `hudicons` | `hudicons` | `tools/hud/icon_shapes.py`, whole, at byte parity: generates `studio/player/client/HudIconShapes.luau`, the HUD icons as GUI shapes, from the HUD spec's `ICONS` (`docs/ui-spec/moonlight-hud/source/generator/kit.py`, read from its text by a strict reader of that one expression, never run); run through its wrapper `bin/hudicons` (built from the checkout it is run in under `mhold slots build`, as `bin/which_suites` is; `hudicons/tests/wrapper_test.rs`); `--check` compares the committed file (the `player/tests/hud_icons.sh` suite runs it), `--stats` prints the segment counts |
| `idfill` | `idfill` (run as `tools/rs/bin/idfill`) | nothing (a new tool, brief 83 item 4): the upload id fill: a Creator export CSV fills an upload list's id column |
| `keepout` | none (library) | nothing: keep-outs for every plan generator (`docs/ops/rules.md` "Construction architecture"): `KeepOut` (owner, a named class, its solid grown by a named clearance), a `Registry` on `spatial`'s grid answering in key order with each solid prepared once, keep-out tiles for the graph (`TileGrid`, tile node ids and inputs through `graph::tile_inputs`, `TileKeepOuts`, merging), placement by construction (`clear_linear` on the prepared solids, `clear_panel`, `first_clear`) and the `violations` assertion, with one overlap predicate shared by placement and checks; serde values for the graph cache (it turns on geom's `serde` feature), pure, no I/O |
| `kit` | none (library) | nothing; Kit's values (`studio/build/Kit.luau`, its sibling modules as `studio/gates/kit_modules.txt` lists them, the list `kit_source.py` reads too, and `Plan.luau`) read statically as typed values by path, each with a fingerprint of the source text that decides it; a value Kit only knows when it runs is a typed error naming its line; `Kit::load_module` reads another module the same way (Context.luau's finish table), and a loop's write keyed by the keys of a known table marks only those fields |
| `luaubundle` | `mockrun` (run as `tools/rs/bin/mockrun`) | `studio/context/tests/boutique.sh` (`mockrun boutique`) and the library part of `studio/gates/luau_bundle.py` and `studio/gates/kit_source.py` the Rust tools that run Luau share (trackanalysis's key printers, numerics' compiler): Kit's files and chunk, a source's text, the wrap of a script as a function of its sources with further argument expressions before its closing call, the private tree (a temporary folder with a copy of the repo's top folder, symlinks replaced by copies) with the script at a virtual path in it, luau's flags (native, or plain when asked or `MOONLIGHT_LUAU_PLAIN` is set) and a streamed run whose stdout lines come as Python's text mode reads them and whose stderr goes to a file; the offline build mock's bundle (`build_mock_test.py`'s `entries` and `bundle`) and the boutique driver on it (`boutique::SHOPS_MODULES` lists the modules `Shops` is split into, whose sources the harness loads on require) |
| `luaupage` | none (library) | nothing; the generated Luau data pages every plan generator writes: a value model, a writer already in StyLua's format for the repo's `stylua.toml` (no StyLua per run), paging under a byte cap at element boundaries, and the reader (the diff report's and the Roof-first inputs') |
| `mhold` | `mhold` (run as `tools/rs/bin/mhold`) | nothing (a new tool): the machine's caps from the cost audit of 2026-11-11: pool slots held around cargo's builds and tests (`check.sh`, the builds of `bin/run_suites`, `bin/which_suites`, `bin/hudicons`, `bin/numerics`, `bin/mockrun` and `bin/msizes`), and the machine's landing lock for `tools/land.sh` |
| `mbridge` | `mbridge` (`serve`, `connect`) | nothing (a new tool, brief 84 item 4): carries a stdio program, the Roblox Studio MCP, over a loopback TCP port so Claude Code in the Linux container reaches it on the host ("mbridge" below) |
| `mcheck` | `mcheck` | nothing (a new tool): the check-in tool of brief 63; each call appends one status event to its writer's journal (`<main checkout>/status/journal/<writer>.jsonl`, flock, one write, fsync) and notifies the dashboard (`tools/dash/server.py`) within 200 ms, never blocking or failing on it; `mcheck flush` copies the journals to the append-only `progress` branch, commits and pushes |
| `mjob` | `mjob`, `mwait`, `mtargets` | nothing (a new tool): `mjob` runs a named check against a sha in its own worktree on the machine pool; `mwait` is the one wait on a run (DONE, the pid's exit or a deadline), in this crate because it reads mjob's job folders and groups FAIL lines as mjob's report does; `mtargets` is the cap on the machine's cargo targets ("mtargets" below), in this crate so `Cargo.lock`, which every code hash reads, gains no package |
| `msizes` | `msizes` (run as `tools/rs/bin/msizes`) | nothing (a new tool): the Source-size and duplicate check of `docs/ops/rojo.md` "Rojo quirks": every script Rojo maps from a checkout with its Source size, compared with the place's rows |
| `mstatus` | `mstatus` | status messages: one screen of unlanded branches, jobs, the pool and the places |
| `mturn` | `mturn` (run as `tools/rs/bin/mturn`) | nothing (a new tool; brief 83 "tools over agents"): what a MOONLIGHT write turn needs from git, today the expected diff of a root's rebuild (`expected`) |
| `numerics` | `numerics` (run as `tools/rs/bin/numerics`) | `docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py`, whole, at byte parity (`generate [--plain] [--first]`: the track compiles and the StyLua batches run side by side under the machine pool's slots), and the check of the scene-numerics package against the show inputs (`check [--plain] [--first]`); "numerics" below |
| `plan` | `plan` (`export OUT.luau`, `render OUT.svg`, `approaches [--label LABEL]`) | nothing yet (it replaces `plans/render_plan.py`, `plans/export_luau.py` and `plans/npc_approaches.py`, whole, at byte parity, once they switch): the plan sheet's generators in Rust: Python's int and float model (`Num`), the builtins and math with CPython's bits (`py`), Python's formatting (`pyfmt`), render_plan.py's constants under their Python names (`consts`, each held to the Python's line by a drift test), the floors' drawing into the `Registry` (`draw`, `build`), the section view, legend and notes (`draw::section`, `draw::legend`), and the SVG page; `plan export OUT.luau` (checked against the committed `studio/build/Plan.luau`), `plan render OUT.svg` (the sheet, checked against `plans/sky-junction-c3.svg`, then every check's report lines in `render_plan.py`'s order: clearance, extras, corona, UMBRA's spine, HWA overhead, column wraps, door plates and walkability, checked against `tests/fixtures/checks.out`) and `plan approaches` (the NPC approach survey, checked against `tests/fixtures/approaches.out`) |
| `planar` | none (library) | nothing: planar operations on solids, `cut_panel` (a convex panel less every keep-out's footprint on its slab, as kept and dropped convex pieces) and the coplanar-face overlap test (`seoul_stadium_checks.coplanar`), on `geom` and `poly`, pure, no I/O |
| `plandiff` | none (library) | nothing: the per-element diff report (brief 62 item 3): two plans' parts matched inside each element (shape, finish, size within a tolerance, then nearest solid), parts added, removed, moved more than `MOVE_TOL` (0.1 stud), turned or reflagged (lock flags differ), joined counts (touching blocks joined as `seoul_rows_compact.py` joins rows), region groups and named cases, as a text report and a CSV, deterministic, pure, no I/O |
| `poly` | none (library) | nothing: the plan generators' 2D polygon operations on `geom`'s `Vec2` (areas, convexity, point tests, clipping, convex differences, mitred offsets, ear clipping and convex parts, the strip fill, the rect cuts and box algebra), ported by name, pure, no I/O |
| `pyrandom` | none (library) | nothing; CPython 3.9's `random.Random` reproduced exactly (MT19937, int and str seeds and the methods the plan generators call), so seeded parts don't move between the Python and Rust plans |
| `pysource` | none (library) | nothing: test support only (a dev-dependency, never a runtime one): a Python module's top-level constants read from its text (multi-line statements, tuple targets, strings, tuples, `dict(...)`, `max`/`min`, arithmetic over bound names, annotated assignments, class attributes; a statement's line and text, a top-level `def`'s line, an expression's number and string literals), so a port's drift test fails when a ported constant or formula no longer matches its Python source |
| `registersongs` | `register_songs` (`cargo run -q --release --manifest-path tools/rs/Cargo.toml -p registersongs -- [--port N] [--dry-run]` from the repo root) | `register_songs.py`, whole (deleted): registers show venues' songs: prints the listed keys without data, runs `recv.py` into a scratch folder until the logger's summary, keeps each complete log in `docs/detail-notes/eclipse-cues/bands`, then runs `trackanalysis` in process on the venue and hall logs |
| `seoul` | `seoul` | nothing yet (it replaces `studio/context/seoul_plan.py` once every section is ported): the Seoul plan generator's binary, the layered element run; a stub until its package lands |
| `seoul-below` | `below_shaft` | nothing: the Seoul plan's Below section node by node on its committed pages (`SeoulPlanBelow*.luau`, still the frozen Python's): the node `seoul.below.service_lift.Needle` (brief 64 item 34.5) moves NEEDLE's service lift A east until its shaft and landing stand `Plan.CLEAR_PRIMARY` behind the inner face of the north tower door (the doors in b6's `facts/towers.json` shape, read from the accepted drawing's numbers behind one function until that fact carries them), translating the shaft, landing, door and leaves and rebuilding the shortened B1 lobby through a port of `seoul_below_kit.room_shell` and its helpers (its oracle the Python's lobby rows, `tests/fixtures/python_lobby.json`); it moves `Lifts`, `LiftFields`, `Heads`, `Rooms` and `Zones` with the rows, keeps the committed paging (seoul-core's encoder, the Parts rows spliced over the same pages), and writes `facts/below_heads.json`, the heads Below owns, for the Towers; `below_shaft --check` or `--write` from inside the repo, and a run on its own output is the identity |
| `seoul-core` | none (library) | nothing: what every Seoul section crate shares: the archive (typed objects with their source lines, scene constants, lookups), `Frames`: `context_plan.py`'s GROUND_Z, M_PER_STUD and FALL_Z from `datum` (a node reads them as datum's items) and `Ctx`'s frame helpers, the `seoul_rows` row model element-local on the lattice with its writer, element ids and rows, page assembly in element-id order with the Elements table and the part ledger, the page decoder and element split, per-element compaction and the tolerance table; element nodes (`node`: `ElementOut`, a section's layers as `SectionLayer`, `link`, `Inputs`, `element_node`) and a row's solid (`rows::geometry::solid_of`); the cross-section fact types (`facts`: rig envelopes and member faces, `TowerKey`, placed forms, stone specs with their `FaceKit`, joints, the Shell, the Roof's) and the datum constants (`consts`, one module per Python file: the roof dims, the seat, the stadium dims, drum, wall and forks, NEEDLE's shaft, the towers' and production's values; each a Rust constant under its Python name citing its file and line, keyed by the code hash and checked against the Python by a test only; Kit values by path at run time); Python's `round` (`pyround`, re-exported from `geom::pymath`); the graph source ids every section reads (`archive.<id>`, `kit.<path>`, `context.<path>`, `datum.<NAME>`); the finish keys (`finishes`: `P:`, `F:` and `K:` keys resolved through `kit` to `seoul_rows_finish`'s material and transparency, each a fingerprinted source item, a node's declared `FinishSet` that a writer made `with_finishes` enforces, and the compaction's `Opaque` predicate); the peer-page reader (`peers`: a section's committed pages as `PageTexts`, its Parts rows classed by the caller's classifier, Towers' terraces, Production's rig and fixtures) with the one Towers classifier its readers share (`peers::towers`: `tower_tag`, `role_of` and the Towers classes); the cross-section keep-out classes (`keepouts`: `KeepOutRow`, `ClearanceSource` and the stadium envelope, rig, joint, fork and mouth classes every section reads) and the house-id serial and chunk names (`rows::house`); a row's plandiff part for the per-element diff reports (`diff_parts`) |
| `seoul-facades` | none (library) | nothing: the Seoul towers' facades (GUST, NEEDLE, SKY GATE) from the accepted facade study (`docs/detail-notes/64/facade-3d.html` at eeda0bd9d, `docs/detail-notes/64/rust-facades.md`): its names (the study's material keys, towers and build order, builders and helpers, element ids, the Towers check ids and keep-out classes); stage 1, the study ported as written: the kernel (the LCG, JS math, the r128 `Matrix4`, the plan polygons), the `Tower` sink with tagged pieces and the primitive records (`Prim`) the lowering reads, the primitives and shared pieces, the sites and the stadium's envelope, the three builders (`build_gust`, `build_needle`, `build_gate` with the park), the ceiling painting and the lit rooms on the glass faces; stage 2's `MapOutcome`; its oracle: the node harness and reference scripts in `oracle/` that run the study verbatim, the sampled per-tower exports and reference fixtures in `tests/fixtures/`, and the `PARK`, `CEIL`, `SITES` and `STADIUM` data cut from the spec to `data/` |
| `seoul-production` | none (library) | nothing: Seoul's production section, ported node by node; today the rig's clearance boxes (`seoul_production.rig_envelopes`) as graph nodes, one per portal member and their list, with the Python oracle's dump script and a drift test holding its rig detail to the Python text; the rest of the section's skeleton (`docs/detail-notes/62/rust-production-stadium.md` wave 0: names, keep-out classes, one constructor per node kind returning `Unported`, one `register_*` per layer) |
| `seoul-roof` | none (library) | nothing: the Seoul plan's Roof as graph elements (`docs/detail-notes/62/rust-roof.md`): its names (node kinds and layers, ids, the keep-out class table, row names), `ElementOut`, one node constructor per kind with its id and inputs, and one `register_*` per layer; filled: the page peers (`peers`: the committed Stadium, Towers and Production pages as classed solids, terraces, rig and fixtures, read by seoul-core's reader, with Towers rows classed by seoul-core's `peers::towers` and the fork-family and Production classes its own), the primaries (`primaries`: trusses, band, towers and their exposed members, the slot, `beam-gap` and `fixture` keep-outs, the seats with the exact tower edge, the shell), the spines (`spines`: curve, rows, crown and hub), the edges (`edges`: end frames, mouths, the arrival and its return, tower edges, spine lights), the exported facts (`facts`: springs, edges, return, dry zone), the envelopes (`envelopes`, decision A10: member boxes cut against the shoes, the shell's domain less the slots and shoes as convex prisms), the lattice lines and kept crossings (`lattice`), and the ribs (`ribs`: rib frames, rib parts, node groups and the diamond cross pieces); the skin, the deck and the checks' kinds return `RoofError::Unported` until their packages fill them |
| `seoul-roofshell` | none (library) | nothing: the roof Shell (`seoul_roof_geom.Shell`, `seoul_roof_window.py`, `seoul_roof_edge_slides.py`) built as seoul-core's `ShellData` fact and evaluated over it (`ShellEval`: S, its normal and frame, sectors, R and Z, the outline, spines, mouths, the return), with the sectors and window bridges found through bearing indexes, S's crease lines found from its breakpoints, and the edge beams' 1-D slides; pure, no I/O |
| `seoul-site` | none (library) | nothing yet: the Seoul plan's Site as graph elements (`docs/detail-notes/64/rust-site.md`), the port of `seoul_site.py` and `seoul_landscape*.py` that writes `SeoulPlanSite.luau` in today's schema: its names (node kinds and layers, ids and key tables, the keep-out class table, the page's families, roles and keys), the Python's values per file, the fact types, one node constructor per kind and one `register_*` per layer, the check table (each `site.*` tier row's form), and the page oracle (the committed page decoded into rows keyed by Meta and model family, compared as multisets); every kind returns `SiteError::Unported` until its package fills it |
| `seoul-stadium` | none (library) | nothing: the Seoul stadium's interface node `seoul.stadium.joints.all` (the three towers' joint records assigned to `GALLERIES` by each record's centre, `seoul_stadium.joints_at`), with its oracle test; the rest of the section's skeleton (`docs/detail-notes/62/rust-production-stadium.md` wave 0: names, keep-out classes, the door-leaf names, one constructor per node kind returning `Unported`, one `register_*` per layer) |
| `seoul-towerkit` | none (library) | nothing: the kit towers' stone evaluator, pure functions over seoul-core's `TowerStoneSpec` that the Towers and Roof crates share: the face query (`seoul_towerkit_face.face_section` without cuts: the owned-piece union, the rhythm's slot edges, the bands' and collars' eaves), the eave law (`eave_ring`, `split`), the stone the roof reads (`stone_at`, `edge_stone_at`, `pushed`), `KitFins` and NEEDLE's fin law; its Python oracle is `oracle/dump_face_query.py` |
| `seoul-towers` | none (library) | nothing: the Seoul towers' interface nodes `seoul.towers.form.<Tower>` (each tower's form law placed on its slid pad against the drum's joint line, `seoul_towerkit_form.place_on_pad`), `seoul.towers.joint.<Tower>` (`seoul_towers_joint.joint`, read from the form), `seoul.towers.stone_spec.<Tower>` (each tower module's `base_spec`: bands, collar, proud solids and zones, from the form, Production's rig list and Kit), `seoul.towers.housed.all` (`seoul_roof_fit.housed_ranges`) and `seoul.towers.shoes.all` (`seoul_towers_roof_seat.shoe_pairs`), their sources, the oracle dump `oracle/dump_form_joints.py` with its ignored test, and a drift test of every ported Python constant; context_plan's values come through `datum`, Kit's through `kit` |
| `spatial` | none (library) | nothing: one deterministic 3D index (a uniform grid over AABBs) for keep-outs and local checks |
| `suites` | `run_suites` (run through `bin/run_suites`), `run_suites_parity` | `studio/gates/run_suites.py`, whole: runs every offline suite by its header's command on the machine pool, at byte parity when it switched, with light suites batched on one slot, a per-suite result cache (on unless `--no-cache`) and per-suite times; `run_suites_parity` is its cache harness (replay, uncacheable) |
| `tablemeshes` | `tablemeshes` | nothing (a new tool, brief 72): the table-mesh pipeline's tools: `dump` writes every table model's parts and consumption stages as one JSON (the constructors run offline in `luau` on the build mock, `tools/meshes/dump_table_specs.luau`), `gen` writes the runtime mesh table `FoodMeshes.luau` from the export manifests and uploaded ids, and `blender` runs Blender under machine-pool slots; `tools/meshes` itself stays a Blender script |
| `trackanalysis` | `trackanalysis` (`cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- <bands> [<hall bands>]` from the repo root) | `track_analysis.py`, whole (deleted): each show venue's and the hall's track analyses from their band logs (Kit read from its text, the venue and hall keys from Kit evaluated by `luau` on a bundle `luaubundle` builds as `luau_bundle.py` does), each output's hop and gap-fill span its entry in `src/config.rs`, each header naming the logs' folders the run read (`tests/hall_header.rs`); `--check` compares the committed files, `--gaps` prints each track's gap-bin counts |
| `whichsuites` | `which_suites` (run through `bin/which_suites`), `which_suites_parity` | `studio/gates/which_suites.py` with `which_suites_kit.py`, whole: the suites to run for a diff, and with `--reach` the closure `run_suites` refuses a run under a hold by. `which_suites_parity` replays the parity cases on a reference build and this one to prove a change to what it selects; also the library `suites` takes discovery and closures from |

### common

- `machine_lock`: a port of `studio/gates/machine_lock.py` with the same constants, messages, files and take order.
  A `Pool` takes and releases slots (`take`, `release`, and `slot()`, a guard that releases on drop); `pool_size`,
  `slot_path`, `held_by_ancestor`, `inherited_slots`, `held_env` and `hold_full_suite` match their Python namesakes.
  The interop tests run the Python module beside it. Beyond the port: `Pool::with_output` sends the pool's waiting
  and taken lines to a file (a run's log) instead of stdout, `probe_full_suite` says who holds the full-suite
  lock without keeping it, and `Pool::take_many` takes several slots under the multi-take lock (below).
- **The multi-slot rule: a process that takes more than one slot takes all of them in one `Pool::take_many(n)` call**,
  never through repeated `take` calls. A taker of several slots waits while holding some, so two of them could each
  hold part of the pool and wait on each other forever (hold and wait). `take_many` holds the multi-take lock
  (`machine_lock::multi_path`: the pool's path + `MULTI_SUFFIX`, `.multi`) exclusively while it takes its slots one by
  one, then releases it and keeps the slots: multi-slot takers go one at a time, so only one ever waits while holding
  slots, and every other holder takes one slot and never waits while holding it. The lock file holds its holder's
  details; a taker that has to wait for it prints `waiting for the multi-slot lock <path>: one multi-slot taker at a
  time; held by <holder>` once (`MULTI_WAITING`). `take_many(0)` takes nothing and `take_many(1)` is a plain `take`
  (a single taker can't hold and wait); more than the pool's size is an error. Python's users (`machine_lock.py`'s
  callers) take one slot per process, so they need no change and never touch the multi-take lock.
- `runlog`: a run's log (`RunLog`, open in append mode), whose final line is the run's DONE line, and the wait
  command a caller prints. `RunLog::writer` hands out another append handle (a child's stdout and stderr).
- `status`: the `<log>.status` file (`StatusFile` writes it; `parse` and `read` read it).
- `jobs`: the jobs root's layout (below), the job id and the meta file (`JobMeta`, `parse_meta`). It lives in `common`
  because both `mjob` and `mstatus` use it, and it is a few constants and one small type over `status`.
- `deadline`: a wait's `Deadline` (whole non-zero seconds), parsed from and printed as `90s`, `20m`, `2h` or bare
  seconds, so `runlog::wait_command` prints what `mwait` parses.
- `process`: `pid_alive`, `kill -0 <pid>` run as a child process (`mstatus` and `mwait` use it).
- `machine_lock::held_slots` and `LOCK_SLOTS_ENV` (`MOONLIGHT_LOCK_SLOTS`): a holder of several slots sets it beside
  `MOONLIGHT_LOCK_HELD` with its count, so a child under them takes no slot of its own and sizes its threads to them
  (1 when only `MOONLIGHT_LOCK_HELD` is set). `POOL_FILE_ENV` (`MOONLIGHT_POOL_FILE`) moves the pool for a test's runs
  (run_suites and mhold read it).
- `machine_lock::LandingQueue`: the machine's landing lock (`LANDING_LOCK`, `/private/tmp/moonlight-landing.lock`;
  `LANDING_LOCK_ENV` moves it for tests). A landing joins (`join`) under the queue's mutex with the next number and a
  ticket file of that number in `<lock>.queue/`, flocked for as long as it waits and holds, holding `<pid> <checkout>
  <branch>`. The live ticket with the lowest number holds the lock; `Ticket::wait_turn` blocks on every live ticket
  ahead at once and looks again when one ends, calling back with its `Position` (`landing queue: position N of M, held
  by <holder>`: N counts the live tickets ahead, the holder's included, M the waiting ones) whenever it changed. A
  ticket whose flock can be taken is dead and the next reader removes it; dropping a `Ticket` leaves the queue.
- `machine_lock::lock_line` reads a log line as a lock line (`LockLine::Waiting` or `Taken` of a `Lock`: `Machine`,
  `FullSuite` or `Multi`), matching `LOCK_WAITING`, `FULL_SUITE_WAITING` and `MULTI_WAITING` by their text before the
  first field, and `LOCK_TAKEN` and `FULL_SUITE_TAKEN` whole.

### gate

```
tools/rs/bin/code_quality [--rebaseline | --check-new] [--self-test] [--per-file] [--dump-analyze OUT_JSON] [--full]
```

The code-quality gate (`docs/ops/gates.md` "Code quality"): `studio/gates/tests/code_quality_test.py` ported whole, with
the two speed changes the user approved (`docs/ops/gates.md` "The fast gate"). Its checks, counts, file list, ratchet,
baseline file, messages, exit codes and modes are the Python's, and its output is byte for byte the Python's
(`--self-test` included; `gate/tests/selftest.expected` holds the Python's); the argument parser is argparse's,
abbreviations included (`--rebase` is `--rebaseline`), plus `--full`. The crate docs (`gate/src/lib.rs`) are its
contract. Run it from inside the repo: the repo is the working directory's git toplevel.

Every caller runs it through `tools/rs/bin/code_quality`, a zsh wrapper, as `bin/run_suites` and `bin/which_suites`
run theirs ("whichsuites" below): it builds the gate crate of the checkout it is run in (`cargo build --release -q -p
gate` from that checkout's `tools/rs`, so with the pinned toolchain) into that checkout's own cargo target,
`code_quality-trees/<checkout path, + for each />/target` in the machine's shared folder `/private/tmp/moonlight-rs-target`
(`CARGO_TARGET_DIR` replaces the shared folder when set). Under a lock in the shared folder (`code_quality.lock`) it
removes each checkout folder whose checkout path no longer exists, builds, hard-links the binary to
`code_quality-trees/<checkout>/code_quality` and runs that link with the arguments in the working directory, so another
worktree's build can't swap the binary between the build and the run. A failed build prints cargo's errors and exits
with cargo's code; it never runs an older binary. A warm build is a no-op check; a checkout's first build is cold.

- **An unusable cache is a miss.** A cache folder the gate can't create, list, read or write (a read-only folder, a
  sandbox that blocks writes) turns the cache off for the run with one `NOTE cache` line on stderr; every file is
  measured and stdout is what `--full` prints (`gate/tests/unusable_cache.rs`).
- **Incremental and cached.** Entries live in the shared cache, `cache/gate/` at the main checkout's root
  (`cache::Cache::open_shared`): one per analyze target (its count or too-complex) and one per scope file (selene's
  errors and warnings, StyLua's hunks), each keyed by everything that can move it; the crate docs (`gate/src/lib.rs`)
  list each key's parts and argue each is needed and enough. A run analyzes only the targets whose key misses (a
  changed file and, through its require closure, every reverse dependent) and lints only the files whose key misses.
  A change to the sourcemap (a file added, removed or renamed) re-analyzes every target. Failures, timeouts, parse
  errors and runs with tool errors are never cached. A cache problem is a `NOTE cache` line on stderr and a re-run,
  never a count.
- **One pass per landing.** The gate and a downward `--rebaseline` of the same tree share one analysis: the second
  run reads every record from the first's entries.
- **`--full`** reads and writes no entry: every file measured, as the Python does. `--per-file` analyzes every file
  (no analyze entries) and still uses the lint entries.
- **`merge-baseline-lower <ours> <theirs> <out>`** resolves a baseline merge conflict by taking the lower count per
  entry (`tools/gate/merge_baseline_lower.py` ported whole: the same rules, messages and exit codes, the output written
  by the gate's own baseline writer; `gate/src/merge.rs`). Its `--help` gives the git stage commands.
- **Parity.** `gate/parity/parity.sh` runs the Python gate, `--full` and the incremental run (warm from a run at the
  previous sha) at one sha, as the gate and as `--dump-analyze` (and `--rebaseline` with `--with-rebaseline`, each in
  a fresh worktree), and compares stdout, stderr, the exit code, the dump and the written baseline byte for byte;
  `gate/parity/fixture.sh <ref> <dir>` makes a small fixture repo to run it on, with the Python gate taken from
  `<ref>`. Both scripts' headers give their commands. They are the record of the user's acceptance and reproduce it
  against pre-switch shas: `parity.sh` runs each compared sha's own Python gate, and `fixture.sh` the one at `<ref>`
  (`671063080`, the acceptance's base, has it); neither reads the live tree's.

### mhold

```
tools/rs/bin/mhold slots <check|build> [--quiet] -- <command> [args...]
tools/rs/bin/mhold land <checkout> <branch>
```

The caps from the cost audit of 2026-11-11 (cause 1: cargo took no pool slot while the suites did, so the machine ran
at a load of 53 to 72 on 18 cores; cause 5: concurrent landings ran the same suites side by side). Run it through
`tools/rs/bin/mhold`, a wrapper like `bin/which_suites` (`mhold-trees/<checkout>` in the shared folder): its own build
takes no slot (it is the holder; a warm build is a no-op check), and its build output goes to stderr. Like it, it
refuses `CARGO_TARGET_DIR` at the shared folder itself, takes a hit from the prebuilt cache ("prebuilt") after its
sweep, and on a miss runs the cargo target cap ("mtargets") from its own checkout, with nothing on its stdout, which
`tools/land.sh`'s coprocess reads (`mhold/tests/wrapper_test.rs`).

- **`slots`** holds the profile's slots in one `Pool::take_many` call (the multi-slot rule): `check` 8
  (`caps::CHECK_SLOTS`, a sixth of this machine's 48-slot pool), `build` 4 (`caps::BUILD_SLOTS`), at most the
  pool's size. It runs the command with `CARGO_BUILD_JOBS` and `RUST_TEST_THREADS` capped at that count (a lower value
  from the environment stands), `MOONLIGHT_LOCK_HELD` (its pid) and `MOONLIGHT_LOCK_SLOTS` (the count), and exits with
  the command's code (128 plus the signal when one killed it; 125 when mhold itself failed, 2 for a bad command line).
  **Under an ancestor's slots** (`MOONLIGHT_LOCK_HELD` set) it takes none and caps the threads at the ancestor's count
  (`held_slots`): a nested holder that took more while its ancestor holds some would hold and wait. `--quiet` drops the
  pool's waiting and taken lines (stdout otherwise). The pool is `MOONLIGHT_POOL_FILE`'s, else the machine's.
  - `check.sh` runs itself again under `slots check`, so its select, fmt, clippy and test share one hold.
  - `bin/run_suites`, `bin/which_suites`, `bin/hudicons`, `bin/numerics`, `bin/mockrun`, `bin/msizes` and `bin/idfill` run their build phase (the tree lock, `cargo build`, the
    link) under `slots build --quiet`, by running themselves again with `MOONLIGHT_WRAPPER_BUILD` set; the binary then
    runs outside the hold (run_suites takes its own slots). The slots come before the tree lock, so nothing waits for
    that lock while holding slots that its holder waits for. `suites/tests/wrapper_tree_test.rs` gives its fixtures a
    stand-in holder; `hudicons/tests/wrapper_test.rs`, `numerics/tests/wrapper_test.rs`, `luaubundle/tests/wrapper_test.rs`, `msizes/tests/wrapper_test.rs` and `idfill/tests/wrapper_test.rs` give their copies one that records its arguments.
- **`land`** is `tools/land.sh`'s coprocess (step 4, after its checks and before its fetch, catch-up and push): it
  joins the landing queue (`common::machine_lock::LandingQueue`) as `<land.sh's pid> <checkout> <branch>`, prints
  `landing queue: position N of M, held by <pid> <checkout> <branch>` when it starts waiting and whenever that changes (another landing
  ahead ends; one that joins behind doesn't reprint it), then `landing lock taken` (`land::LANDING_TAKEN`), and holds the
  lock until its stdin ends. land.sh holds the other end of that pipe, so the lock lasts exactly as long as land.sh,
  however it ends; a waiter whose stdin ends leaves at once. So at most one landing on the machine catches up with
  main and pushes at a time; the checks run before it, and only what main's new commits touch reruns under it.

### mjob

A deterministic local job runner (no LLM involved), started by a builder as its own Bash `run_in_background` job:

```
tools/rs/target/debug/mjob run [--keep] <ref> <check> [args...]
tools/rs/target/debug/mjob checks
tools/rs/target/debug/mjob --help
```

`mjob run` blocks until the check ends and exits with the check's code. It prints at once the job id, the log, the
status file, its pid and the wait command (`runlog::wait_command`: `mwait <log> <pid> <deadline>`,
with `runner::WAIT_DEADLINE`), one labelled line each (`job`, `log`, `status`, `pid`, `wait`), and at the end the report's path and text. Its steps, each a stage of the status file (step n of 5):

1. `worktree`: resolves `<ref>` in the repo of the current folder (`git rev-parse --verify <ref>^{commit}`), makes the
   job folder and its meta, log and status, and adds a detached worktree at the sha (`wt/`). The status then says
   `sources loaded`: the job's sources are frozen at the sha, so the builder may edit its own tree.
2. `slots`: holds the check's slots from the machine pool (`machine_lock::FULL_RUN_LOCK`, the default size, the
   inherited slot from the environment) in one `Pool::take_many` call (the multi-slot rule above); the pool's waiting
   lines, the multi-take lock's included, go into the log. A count above the pool's size is held at the pool's size,
   with a log line.
3. `run`: runs the check in the worktree as the leader of a process group of its own, stdout and stderr into the
   log, stdin null, with `MOONLIGHT_LOCK_HELD` set when mjob holds slots.
4. `report`: writes the grouped report.
5. `cleanup`: `git worktree remove --force`, then `git worktree prune` (`--keep` keeps the worktree).

Then the log ends on `DONE exit <code>` and the status on `done exit <code>`, in that order, so a waiter on DONE finds
the report. A failed mjob step (a bad ref, a worktree that wasn't added, a slot count that wasn't read, a check that
didn't start) is one `mjob: error: <reason>` line in the log; the report and cleanup still run and the job ends on
`DONE exit 125` (`runner::STEP_FAILED_EXIT`), or on the check's own code when that is already non-zero. A check killed
by a signal exits 128 plus the signal. An unknown check or missing required arguments is a usage error (exit 2) before
any job folder is made. A setup failure once the log exists (the status or meta file not written, stdout closed)
also ends the log on `DONE exit 125`. If mjob is killed, the OS frees its slot locks and the multi-take lock.
Each stage of the status file is also a check-in (`mcheck::checkin` below; `runner::Config::checkin`): a start of the
task `mjob:<job id>` (its pid and log; writer and owner `MCHECK_WRITER`, else `runner::CHECKIN_WRITER`, `mjob`), a step
per stage (n of 5) and a done after the status's (`pass` on exit 0, else `fail`, with the job's sha when it resolved).
The check runs with `MCHECK_TASK` set to that task, so its run_suites (`--log` in the job's folder,
`checks::SUITES_LOG`) steps it; an mjob under a parent task writes only `mjob: <stage>` steps of it and passes the
parent on.
SIGTERM and SIGINT stop the job (`mjob::stop`, through signal-hook): mjob sends SIGTERM to the check's process group,
then SIGKILL when anything of it is still alive after `stop::STOP_GRACE`; a stop while the slots are awaited or before
the check starts means the check never starts. The report and cleanup still run, and the job ends on
`DONE exit <128 + the signal>`.

The checks (`mjob checks`; one constant each in `mjob/src/checks.rs`, in the table `CHECKS`):

| Check | Command (in the job's worktree) | Slots mjob holds |
|---|---|---|
| `suites <name>...` | `tools/rs/bin/run_suites --log <jobdir>/run_suites.log --only <n1> --only <n2> ...` (at least one name) | 0 (it takes its own) |
| `full-suite` | `tools/rs/bin/run_suites --log <jobdir>/run_suites.log` | 0 (it takes its own) |
| `gate` | `zsh tools/rs/bin/code_quality` | 0 (it takes its own) |
| `seoul-check` | `python3 studio/context/seoul_plan.py --check` | `WORKERS_MAX` of the job's `studio/context/seoul_fork.py` (an error if missing) |
| `numerics` | `tools/rs/bin/numerics check` | 1 |
| `numerics-plain` | the same with `--plain` | 1 |
| `district` | in `studio/context`: `python3 district_plan.py <jobdir>/District.svg <jobdir>/DistrictPlan.luau` | 1 |

Extra arguments are appended to the command (each after `--only`, for `suites`).

### mwait

The one wait on a run (docs/BUILDER.md "A run is its own background job" and "Every wait ends by itself"), started as
its own Bash `run_in_background` job:

```
mwait <log> <target> <deadline>
```

- `<target>` is the run's pid, or an mjob job: a job id under the jobs root, or a job folder (a target holding a `/`),
  whose `job.meta` gives the pid and whose `job.log` is the log when `<log>` is `-`.
- `<deadline>` is `90s`, `20m`, `2h` or a bare number of seconds (`common::deadline`); zero or anything else is a usage
  error.
- Every `POLL` it probes the pid (`kill -0` as a child process), reads only the log's bytes appended since the
  last check, and checks the clock, in that order, so DONE wins when several exits hold at once. A missing log is not
  an error while the pid lives (the run may not have made it yet). When the pid is first seen gone it reads the log once
  more after `ENDED_GRACE`, since a shell job's `echo "DONE exit $?" >> <log>` runs just after its command ends.
- It never stops the run, and ends on exactly one of three exits, each with one stdout line:

| Exit | Code | Line |
|---|---|---|
| The log has a line starting with `DONE exit ` (`runlog::DONE_PREFIX`, at the line's start) | `DONE_CODE` 0, whatever N is | `mwait: DONE exit N (<log>)`, then the log's FAIL lines grouped as in mjob's report (`total FAIL lines ...`, at most `FAIL_GROUPS_SHOWN` groups, then `mwait: and K more distinct FAIL lines in the log`) |
| The pid is gone and there is no DONE line | `ENDED_CODE` 3 | `mwait: ended without DONE: pid P is gone (<log>)` |
| The deadline passed | `DEADLINE_CODE` 4 | `mwait: deadline <d> passed; the run is <state> (<log>)` |

The deadline's state names the lock a queued run waits for, else says it is running. The status file is read once, at
the deadline.

- `queued for the machine lock`: the log's last machine waiting line (`LOCK_WAITING`) has no `LOCK_TAKEN` after it,
  or the log shows no wait and the status file's stage is mjob's `slots`.
- `queued for the full-suite lock`: a `FULL_SUITE_WAITING` line with no `FULL_SUITE_TAKEN` after it.
- `queued for the multi-slot lock`: a `MULTI_WAITING` line with no `LOCK_TAKEN` after it, while the status file (when
  there is one) is still at the `slots` stage. A multi-slot taker whose slots were free prints no taken line, so the
  next stage ends that wait.
- `running` otherwise, with the status file's stage and step when there is one (`running: stage run, step 3 of 5`).

- A bad command line (wrong argument count, a bad deadline, pid 0, `-` with a pid, a log whose folder doesn't exist, a
  job whose meta can't be read) exits `USAGE_CODE` 2, and a log or pid that can't be read exits `ERROR_CODE` 1, each
  with one `mwait: <reason>` line.

It is on PATH ("Installed binaries" below). `runlog::WAIT_PROGRAM` is the command name `runlog::wait_command` prints.

### mtargets

The cap on the machine's cargo targets (`mjob::targets`; `mtargets [--quiet] [--shared <folder>]`). Every worktree
builds with targets of its own, so idle worktrees' targets pile up. It finds each worktree's `tools/rs/target` (from
`git worktree list --porcelain` of the working folder's repo) and, with `--shared`, each checkout's
`<shared>/*-trees/<checkout>/target` (the wrappers' targets), and totals their disk use. When the total is over
`TARGETS_CAP_BYTES` (30 GB, the director's number) it deletes the targets of the oldest idle worktrees first, each by
its exact path with `remove_dir_all`, until it is not. Idle: no file in the target or in its worktree's tracked files
changed in `IDLE_SECS` (2 h), and no live process names the target, nor a cargo, rustc, rustdoc or clippy-driver
process names or works in its worktree (`ps` and `lsof -d cwd`; when they can't be read, nothing is deleted). It never
deletes the caller's own checkout's targets, a main checkout's (a `.git` folder) or `CARGO_TARGET_DIR`. A run within
`RECHECK_SECS` (10 min) of the last in the same shared folder does nothing (its stamp `mtargets.stamp` there). It
prints `mtargets: deleted <path> (<size>, <bytes> bytes)` per deletion and a summary of the totals before and after,
the bytes freed and the cap (`--quiet` prints only when it deleted one or the total stays over the cap), and exits 0
whatever it freed. `check.sh` runs it before its cargo runs (its lines on stdout); `bin/run_suites`,
`bin/which_suites`, `bin/hudicons`, `bin/numerics`, `bin/mockrun`, `bin/msizes` and `bin/mhold` (from its own checkout) run it before their builds, on a
prebuilt cache miss ("prebuilt"), with its lines appended to `<shared>/mtargets.log`, never on their own output, which
callers parse. Each runs it only when it is on
PATH ("Installed binaries"). `tools/land.sh` deletes the landing worktree's own `tools/rs/target` after a push. The workspace's dev profile keeps line tables only, and
dependencies no debuginfo. Tests: `cargo test -p mjob --test targets`.

### prebuilt

`tools/rs/bin/prebuilt`, a zsh file beside the wrappers: the content-keyed cache of built tool binaries, so a checkout
whose sources match a build any checkout already made runs that binary with no cargo call, no slots and no cap. Its
header is its contract.

- **Who uses it.** `bin/run_suites`, `bin/which_suites`, `bin/mhold`, `bin/hudicons`, `bin/numerics`, `bin/mockrun`
  and `bin/msizes` and `bin/idfill` source it: after their stale-folder sweep a hit links the cached binary to their usual
  `<tool>-trees/<checkout>/<binary>` and runs it; a miss builds as before (cap, slots, the checkout's lock, its own
  target) and stores what it built. A suite script runs it for a binary of its own:
  `tools/rs/bin/prebuilt <item> <cargo arguments...> -- <binary arguments...>` (`production_kit_inputs.sh` runs
  `seoul-production`'s `kit_inputs` test program through `test --no-run`, with `CARGO_MANIFEST_DIR` naming the
  crate's folder, as cargo test runs it). `bin/code_quality` doesn't use it yet: the hooks protect it, and
  its change waits on the user.
- **Where.** The shared computed-result cache (`docs/ops/rules.md` "Computed-result cache"): `cache/prebuilt/` at the
  main checkout's root, one folder per entry, `<item>.<fingerprint>`, holding the binary, its input list, its key's
  text and the binary's `cksum`. Each item (a tool's binary) has at most one entry, as the rule says: a store writes a
  temp folder, renames it into place and deletes the item's other entries, so a checkout at other sources (a branch
  that changed a tool) evicts main's entry, and the next checkout at main's sources builds once (a warm no-op in a
  checkout that built before, a cold build in a fresh worktree). Deleting the folder costs only rebuilds.
- **The key.** The cargo command, the machine type, `RUSTFLAGS`, and the git ids of the build's inputs as the checkout
  holds them: `git ls-tree HEAD` for each input path, and the content id of each input file the working tree changes,
  adds or deletes, so a dirty tree builds and is keyed by what it holds. The inputs are what cargo read for the build,
  taken from its JSON messages when the entry is stored: the folder of every workspace crate in the build, each path in
  their rustc dep-info files, each file their build scripts watch (`studio/gates/kit_modules.txt`, which `kit`'s build
  script reads, among them), the workspace's `Cargo.toml`, `Cargo.lock` and `rust-toolchain.toml`, and the helper
  itself. The input set can change only through a change to one of its own files, so the list stored with an entry
  keys it.
- **A hit** is an entry whose stored key equals its inputs' key now and whose binary, hard-linked first to the caller's
  path (so another store's eviction can't remove it before it runs), matches its digest: two git calls (`ls-tree`,
  `status`) and one `cksum`, tens of milliseconds. Anything else is a miss, and a corrupt entry is deleted.
- **A store is skipped**, silently, when the binary can't be shared or keyed: a crate's dep-info bakes in a path of the
  checkout (an `env!("CARGO_MANIFEST_DIR")` read in code the binary runs), a build script watches an environment
  variable, an input lies outside the checkout or is gitignored, an input changed after the build began, or the cache
  folder can't be written.
- **Measured** (2026-11-19, load average about 50 from other builders), the first call of `mhold`, `which_suites`,
  `run_suites`, `numerics`, `msizes`, `hudicons` and `mockrun` in a fresh `git worktree add`, in all: 354 s on main
  without the cache, 330 s in the first fresh worktree with it (each a miss, a cold build that stores), and 3.8 s in a
  second fresh worktree (each a hit, about 0.3 s with its binary's own run). `production_kit_inputs.sh`: 169 s,
  104 s and 0.6 s.
- **Tests.** `suites/tests/wrapper_tree_test.rs` (run for `bin/run_suites` and, through `whichsuites`, for
  `bin/which_suites`): a hit in a new worktree runs with a cargo that only fails, an uncommitted and a committed source
  change each miss, and an entry with a flipped byte or cut to half is never run. The other wrappers' tests copy the
  helper beside their wrapper. checkset tests a change to the helper as a change to the crate of every wrapper that
  names it (`checkset::select::WRAPPER_HELPERS`). The run_suites scanner never caches a suite whose shell code runs a
  `tools/rs/bin` tool (`suites::scan::RUST_TOOL_CALL`): the tool reads repo files at run time that the suite's key
  can't see (a cached FAIL of `prepared_freshness` replayed after its scene data was regenerated).

### mbridge

```
mbridge serve [--port P] -- <program> [args...]
mbridge connect <host:port>
```

Brief 84 item 4. The Studio MCP is a stdio server (`StudioMCP`, in the Studio install) that a client launches itself, so
Claude Code in the Linux container can't reach it, and neither macOS nor Windows has `socat`. std only (threads).

- **`serve`** listens on `127.0.0.1` only (never `0.0.0.0`), on `--port`, else `MOONLIGHT_MCP_PORT`, else 44890
  (`cli::DEFAULT_PORT`; port 0 picks a free one), prints one line (`mbridge: listening on <address>, serving <program>`),
  and runs the program once per connection with its stdin and stdout on the socket. Connections run concurrently, each
  with a program of its own. Docker Desktop forwards a container's connection to `host.docker.internal` onto the host's
  `127.0.0.1`, so loopback is enough.
- **`connect`** copies its stdin to the socket and the socket to its stdout. It is the container's MCP command:
  `mbridge connect host.docker.internal:44890`.
- **Closing.** The client's input ending closes the program's stdin (MCP's stdio shutdown); the program's output still
  reaches the client, and when the program's output ends the program is killed if alive and reaped and the socket
  closes. A client that dies without closing leaves no program behind (measured with `StudioMCP`: its stdin ends, it
  exits). `StudioMCP` runs alongside the host Claude Code's own instance.
- **Windows host.** `mbridge.exe` is cross-built in the container (`x86_64-pc-windows-gnu`, mingw linker) by
  `docker compose -f docker/compose.yaml run --rm moonlight mbridge-exe`, which writes `<repo>/out/mbridge.exe`; the host
  needs no Rust. Serve Studio's launcher: `mbridge.exe serve -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"`.
- `mbridge/tests/bridge.rs` runs it end to end with `cat` as the stand-in program on a system-picked port.

### mcheck

The check-in tool (brief 63, `docs/prompts/63-status-dashboard.md`), on PATH like `mwait`:

```
mcheck start <task> --owner <name> --title <text> [--pid N] [--log path] [--expect 40m]
mcheck step <task> <stage> <n>/<N>
mcheck block <task> <reason>
mcheck done <task> pass|fail [--sha X]
mcheck note <task> <text>
mcheck needs-user <text> [--id X]
mcheck needs-user --clear <id>
mcheck flush [--if-due | --when-due]
```

- **The journal:** each call appends one JSON line to `<root>/status/journal/<writer>.jsonl`. The root is the main
  checkout, the parent of the common git dir (`git rev-parse --git-common-dir`), so every worktree writes to one
  place; `MCHECK_ROOT` overrides it. `/status/` is gitignored. The root and a start's branch are read from the
  repository's files with no git process (`discover`: the nearest `.git` folder or `gitdir:` file, the git dir's
  `commondir`, `HEAD`'s `ref:` line, stopping at `GIT_CEILING_DIRECTORIES`); git answers instead only for a layout
  the walk doesn't read, no `.git` found, or one of `GIT_DIR`, `GIT_COMMON_DIR` and `GIT_WORK_TREE` set.
- **The writer:** `--writer <name>`, else `MCHECK_WRITER`, else a start's `--owner` (for the other kinds, the owner of
  the task's latest start found in the last `journal::OWNER_SCAN_BYTES` of each journal), else `anon`. Names are
  `[A-Za-z0-9._-]`, at most 64, not `.` or `..`; a task is `[A-Za-z0-9._:/-]`, at most 128. A text is one line: a line break is a
  usage error.
- **The line:** `{"id":"<writer>:<seq>","writer":...,"seq":...,"t":"<UTC ms>Z","task":...,"kind":...,<fields>}`, keys
  in that order (`event::render`); the kinds and their fields are the contract's (start, step, block, done, note,
  needs-user, needs-user-clear). `seq` is per writer and strictly increasing: under an exclusive flock on the
  journal, mcheck reads only the journal's end back to the last complete line's `seq`, appends the next line in one
  write (on a fresh line when the journal ends in a half-written one, which it leaves alone), fsyncs and unlocks.
- **The notify:** then one `POST /notify` to `127.0.0.1:34900` (`MCHECK_DASH_ADDR` overrides it, for tests and
  timings) with the journal line as the body, within `notify::NOTIFY_BUDGET` (200 ms) for connect, write and read.
  Every failure is ignored: the server also tails the journals. Two variables are for tests only and calls never set
  them: `MCHECK_NOTIFY_TIMEOUT_MS` overrides the budget (a positive number of milliseconds), and `MCHECK_TRACE_NOTIFY`
  prints the notify's own duration on stderr (`mcheck: notify_us=<microseconds>`).
- **Exit codes:** 0 written (whatever the notify did), 1 the journal couldn't be written (one `mcheck: ` line on
  stderr), 2 usage.
- **Cost:** one process start, a few small file reads to find the root, one flock, a tail read, one write with
  fsync and the notify attempt. Measured on the release build: about 11 to 13 ms a call from a linked worktree (a
  start, a step found by its start's owner, a step with `--writer`) and with `MCHECK_ROOT`, of which about 8 ms is
  starting a process; the same with the server down, with a listener up, and with a self-flush started.
- **Check-ins from another tool** (`mcheck::checkin`, brief 63 item 2): `run_suites` and `mjob` link the crate and
  check in from their own process, with no mcheck process: `CheckIn::begin` (a start, unless under a parent), `step`
  and `done`. Events are written and delivered (`checkin::deliver`: the notify, then the self-flush through `mcheck` on
  PATH, `checkin::SELF_FLUSH_PROGRAM`, when the notify failed) in order on a thread of their own, so the tool never
  waits on the server; only `done` waits for the queued events. A check-in prints nothing and never changes the tool's
  output or exit code; a value mcheck's command line would refuse is dropped. **The parent scheme:** a tool that
  checks in hands its task to its children in `MCHECK_TASK` (`checkin::PARENT_TASK_ENV`); a tool that finds it set
  opens no task of its own and records its stages as steps `<label>: <stage>` of the parent's task, and its end as the
  step `<label>: done pass|fail`, with no start and no done. `tools/land.sh` exports its `land:<branch>`.
- **The progress branch (brief 63 items 7 and 8):** `mcheck flush` copies journal lines not yet flushed into the
  worktree `<root's parent>/<root's name>-progress` of the branch `progress` (made when missing: from the local
  branch, else tracking `origin/progress`, else a new orphan branch), as `progress/<YYYY-MM-DD>/<writer>.jsonl` (the
  UTC date of each line's `t`, lines verbatim in seq order, so the same events give the same bytes). The flushed
  position is derived from those files (each writer's last `seq` there; a file ending in a partial line is cut back
  first), so a lost worktree, branch or interrupted flush loses and repeats nothing. It commits
  `progress: <n> events, <writers>` when anything changed, pushes when ahead of `origin/progress`, and on a rejected
  push fetches, rebases its own commits and retries (`flush::tree::PUSH_TRIES`); never a force push or a merge into
  main. Each git command runs with no terminal prompt and is killed after `flush::git::GIT_TIMEOUT`. It prints one
  `mcheck flush: ` line and exits 0 (nothing new included), or 1 with one `mcheck: flush failed: ` line.
  It refuses a root that isn't a main checkout (the parent of its own common git dir), so it never works on a
  repository that merely contains the root.
- **One flush at a time:** under the flush lock `<FULL_RUN_LOCK>.mcheck-flush` beside the machine pool's lock files
  (`MCHECK_FLUSH_LOCK` overrides it); every flush writes the stamp `<lock>.last` (unix ms). A flush is due when the
  stamp is the flush interval old or more: `flush::due::FLUSH_INTERVAL` (30 s), or `MCHECK_FLUSH_INTERVAL_MS`
  (`flush::due::FLUSH_INTERVAL_ENV`, which tests shorten). `--if-due` flushes only when the lock is free and a flush
  is due, else exits 0 silently.
- **The self-flush:** when a call's notify fails (the server is down), the call starts `mcheck flush --when-due` as a
  detached child (its own process group, no stdin, stdout or stderr) and returns at once; it starts none when no
  flush is due and a waiter already holds the pending lock `<lock>.pending`. `--when-due` flushes at once when a flush
  is due and the lock is free. Otherwise it takes the pending lock without waiting (a second waiter exits at once),
  sleeps until the stamp is an interval old, takes the flush lock, lets go of the pending lock (an event from then on
  starts a waiter of its own) and flushes, unless a flush started after it did and so already copied its events. So
  with the server down every event reaches the branch within about one interval, even with no later call. With the
  server up, the server runs the flushes.

### mockrun

`tools/rs/bin/mockrun boutique` builds the boutique on the offline build mock: the mock's bundle (`luaubundle`'s `mock` and
`boutique`) with the boutique harness, run with luau `-O2`, its output and exit code the child's. The wrapper
is `bin/hudicons`'s pattern (`luaubundle/tests/wrapper_test.rs`). The suite `studio/context/tests/boutique.sh` runs it; its `CRATE=luaubundle`
line and the paths it names select it. `boutique::SHOPS_MODULES` is the one list of the shop constructor's modules (files of
`studio/context`): the first is what the harness builds from, each later one a sibling it loads once, through the same environment, when
a module requires `script.Parent.<Name>`.

### numerics

`tools/rs/bin/numerics generate [--plain] [--first]` generates the scene-numerics package
(`studio/club/client/PreparedNumerics`) and its manifest (`numerics_manifest.json`, beside `show_inputs.txt`), at byte
parity with the Python generator it replaced. One compiler process lists the venues' tracks and the Kit reads their setup
made, then one process per track compiles it (the longest first, `jobs::Workers`), each holding one slot of the machine
pool (`MOONLIGHT_POOL_FILE`'s, else the machine's) while it runs, so no more run at once than the pool has slots; under an
ancestor's `mhold slots` it takes none and runs at most the ancestor's count. A process's lines are held and printed in
track order, each process's together, so the log reads the same on every run. Each process reports the Kit values its own
run read, and the package records their union, each evaluated on a plain Kit. The modules (`modules`, `literal`,
`sharing`) are built in Rust and StyLua-formatted in batches side by side (one slot each; `format`); a file in the
generated folder that no module names blocks the generation after the formatting, with `generated directory inventory
mismatch` and nothing removed. The manifest records the files the generator reads (`inputs`: the show families' closure
and the tools). `--from-saved`, `--verify-reads` and `--oracle-first` of the Python generator are not ported.

`tools/rs/bin/numerics check [--plain] [--first]` checks the scene-numerics package against its manifest
(`numerics_manifest.json`) and the show inputs
only (docs/DECISIONS.md "Regenerate only on show changes"): the show data files `show_inputs.txt` lists (its one home,
beside the manifest), each current when its saved digest in `dependencies` is its raw sha256 (`raw_digest`, what the
generator writes) or its comment-blind digest (`blind_digest`: for a `.luau` or `.lua` file that is UTF-8, sha256 over
the line `moonlight-numerics-luau-tokens-v1` then each code token, from `numerics::tokens::pieces`, and each `--!`
directive comment that starts a line, as its byte length, u64 little-endian, and its source bytes); and the Kit values
the compiler reads, path by path (`kitReads`, by the compiler's coverage run); then the coverage, tracks, scope and
generated files, with the Python generator's NOTE, PASS and FAIL lines, PHASE lines and exit codes. The manifest's other
dependencies and its `sourceDigest` (and `Index.SourceDigest`) are the generator's record and not compared, so a change
to code, Kit's text or the tools leaves it passing. It writes nothing. `tools/rs/bin/numerics state [--plain]` prints
what the check computes as one JSON object: `dependencies` (the show data files' blind digests) and the current
`kitReads`. The wrapper is `bin/hudicons`'s pattern (built from the checkout it is run in, under `mhold slots build`;
`numerics/tests/wrapper_test.rs`); the bundle and luau run are `luaubundle`'s.
The suite `studio/club/tests/prepared_freshness.sh` runs `check`. Its `CRATE=numerics` line selects it (`which_suites`,
"whichsuites" below) when `numerics` or a crate it builds from (`luaubundle`) changes, the show data files it names
select it, and so does a Kit change that reaches a block the manifest's `kitReads` names. `which_suites` prints the regeneration reminder for a change to a listed show
data file.
Tests: `cargo test -p numerics` (the JSON forms, Python's `repr` and `==`, the Kit tokenizer, the digests, the show
inputs' comparison on a fixture tree, closures and read digests against values from the Python it replaced, the generator's module sources, `%.17g` numbers, slot bound and format batches, `KitReads.luau`'s tracer, the wrapper).

### mstatus

```
mstatus [--hours H]
```

On PATH ("Installed binaries" below); run it inside any checkout of the repo.

One screen, read-only, of four blocks, each under a heading line (H defaults to 24):

1. **Branches:** local branches not on `origin/main` (less `branches::NEVER_LANDED`, the `progress` log branch) whose last commit is within H hours, newest first, at most 15
   rows then `and N more`: branch, short sha, ahead and behind `origin/main`, the last commit's age, and the worktree
   it is checked out in. One `git for-each-ref --no-merged=origin/main`, one `git worktree list --porcelain`, and one
   `git rev-list --left-right --count` per row shown; never a `git status` per worktree.
2. **Jobs:** every job folder under the jobs root: id, check, short sha, state (`running`: not done and its pid
   alive; `done exit N`; `dead`: not done and its pid gone; `unreadable`: no readable meta), stage, step n of N, and
   elapsed (live while running). Running first, then those finished within H hours, newest first, at most 15 rows. A
   job's pid is checked with `kill -0` as a child process. A value that couldn't be read shows `?`, with the reason as
   the row's last cell.
3. **Pool:** `N of M slots free` (`Pool::probe_held`), then the full-suite lock: `free` or `held by <holder>`
   (`machine_lock::probe_full_suite`, a shared lock tried and released at once).
4. **Places:** the output lines of `tools/director/places.sh status`, run from the main checkout (the first entry of
   `git worktree list --porcelain`); a failure adds its stderr lines and one `places.sh status failed: <exit status>`
   line.

A block whose source can't be read shows one `unavailable: <reason>` line; the rest of the screen still prints.

### msizes

The Source-size and duplicate check (`docs/ops/rojo.md` "Rojo quirks": a range that deletes and adds files in one
folder can leave changes behind, and a stale duplicate can hide beside a synced script). It is its own crate, not an
mstatus command: mstatus is a read-only screen whose only dependency is `common`, and msizes reads JSON (serde_json)
and runs rojo. Run it through its wrapper `tools/rs/bin/msizes` (built from the checkout it is run in under `mhold slots build`, as `bin/hudicons` is; `msizes/tests/wrapper_test.rs`), never `target/release/msizes` or the installed copy, which can be older.

```
msizes disk [--project <file>] --out <disk.tsv> [<checkout>]
msizes snippet <disk.tsv> --digest
msizes compare <disk.tsv> --digest <digest.txt>
msizes snippet <disk.tsv> --kit-opts
msizes snippet <disk.tsv> --folder <name>...
msizes compare <disk.tsv> --folders <place.tsv>...
msizes snippet <disk.tsv> [--page N] [--page-size S]
msizes compare <disk.tsv> <place.tsv>...
```

The default flow is the digest: `snippet --digest` prints a Luau snippet whose one `execute_luau` return value is one
line per folder (`<folder>`, script count, hash), about 100 lines, short enough to paste by hand into a file (a helper
can't save `execute_luau` output, so the paged rows below cost it about 1,500 retyped lines). `compare --digest` prints
the folders whose count or hash differ or that one side lacks, then a `rows:` line with the `snippet --folder` command
for them; its rows (a few folders) are pasted and checked with `compare --folders`. The paged flow stays for a full
row-level check.

**The kit route replaces pasting the snippet** (brief 70 item 2, tool 8): the PlayKit's `PlayKitSizes` module
(`studio/services/ServerStorage/DalbitPlayKit/`, synced to ServerStorage, Edit data model) returns the digest's and the
folder snippet's output byte for byte, so only the roots are passed. `snippet --kit-opts` prints that one argument from the
disk TSV (`{ roots = { "ServerStorage", ... } }`, the snippet's `ROOTS`; stand-alone, no `--digest`, `--folder` or
`--page`). The agent runs, with that line as `<opts>`:

```
return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSizes).digest(<opts>)
return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSizes).folder("<folder>", <opts>)
```

(`folder` also takes a list of names in one call, one call equal to one `snippet --folder a --folder b`). The output goes
to `compare --digest` and `compare --folders` unchanged. The snippet route stays for a place whose kit is missing or
stale; `tools/rs/msizes/tests/digest.rs` diffs the kit's output with the snippets' on one mock tree.

The hash is FNV-1a 32-bit over a folder's sorted `name<TAB>class<TAB>size` rows joined by LF, shown as
8 hex digits (defined in `snippet.rs` and, as the kit's copy, `PlayKitSizesScan.fnv1a`, held equal by the parity test; a folder is a script's parent, its name the full name without the last
segment).

- **`disk`** runs a one-shot `rojo sourcemap <file> -o <temp>` in the checkout (default the current folder; `<file>`
  defaults to `default.project.json`, a test place's is `testplace.project.json`), the temp file in the system's temp
  folder, never the checkout. It writes the disk TSV and prints six lines: the script count, `disk tsv: <path>`,
  `digest: msizes snippet <disk.tsv> --digest ...` (the default first step), `snippet: msizes snippet <disk.tsv> --page <1 to the place's page count> ...`, `place tsv: <path>`
  (`<disk>.tsv` becomes `<disk>.place.tsv`, where the pages' rows are saved) and `compare: msizes compare <disk.tsv> <place.tsv>`. A script whose served
  file isn't found in its mapped folder gets one `msizes: warning:` line on stderr, its file column the sourcemap's.
- **`snippet`** prints the place snippet for `execute_luau` in Edit: `ROOTS` from the disk TSV's `#root` lines, and page N
  (default 1) of the place's sorted rows, S rows a page (default 400). The result's first line is `# <total> rows`, its second
  `# page P of M (<total> place rows)`, both counted from the place itself, which holds rows the disk doesn't map: run pages
  1 to that M (a page past it returns no rows), each as one `execute_luau` return value, and save them one after another (a studio-reader has no Write tool, so use a
  Sonnet general-purpose helper). Never HttpService or any network call from the place (never change `HttpEnabled`).
- **`compare`** takes one or more place TSV files, joined as one set (the pages, in any order; exit 3 when the joined rows don't reach the `# <total> rows` the pages declare), and prints one line per full name that disagrees, sorted by kind then name, then one `probe folder <dir>`
  line per folder holding a differing or missing script's file (the folders the probe-file remedy adds a file to),
  then the verdict, `sizes: all N match` or `sizes: K differ of N (a differ, b missing, c duplicate, d unmapped)`:

  | Line | When (per full name: d disk rows, p place rows) |
  |---|---|
  | `differ <name>: disk <class> <size> (<file>); place <class> <size>` | p = d, but the (class, size) pairs differ |
  | `missing <name>: disk ...; place none` (or the copies it has) | p < d |
  | `duplicate <name>: disk ...; place <class> <size>, ...` | p > d > 0: a stale copy beside the synced one |
  | `unmapped <name>: disk none; place ...` | d = 0: a copy under a mapped root that Rojo doesn't map |

  Rows are matched by full name as multisets, since one folder may map two scripts of one name (`Foo.luau` beside
  `Foo.server.luau`). A place row under none of the disk TSV's roots is an error: the snippet ran with other roots.
- Exit codes: 0 all match (or the disk TSV written), 1 any differ, 2 a bad command line, 3 a file or rojo that couldn't
  be read or run, each error one `msizes: <reason>` line on stderr.
- `tools/director/places.sh move` runs `disk` as its last step for the moved checkout (TSV
  `/private/tmp/moonlight-director/sizes-<port>-<short sha>.tsv`), and `tools/land.sh` runs it after a push whose range
  deletes and adds in one folder (TSV in the landing's logs dir). Without msizes on PATH, or when it fails, each prints
  one `sizes: NOT RUN: <reason>` line and the move or landing keeps its result.

**The rules msizes applies** (Rojo 7.7.1):

- **Full name:** the sourcemap's names from the service down, joined by `.`, without the DataModel: what Studio's
  `GetFullName` gives (`ServerScriptService.DalbitFood.Menu`, `Workspace.README`; no `game.` prefix).
- **Class:** the sourcemap's `className`. Not the file name: the sourcemap's file paths are canonical, so a symlink shows
  its target's name (`Workspace.README` is served from `studio/readme/README.server.lua`, a link to
  `studio/Workspace.README.lua`), and with the project's `emitLegacyScripts: false` a `.client.luau` file is a `Script`
  (`RunContext` Client), as Studio's `ClassName` shows.
- **Source size**, measured with `rojo build` to `.rbxmx` and read back as bytes (the serve's sync path wasn't measured
  separately):
  - a `.lua` or `.luau` file (also `.server`, `.client`, `init`): its bytes with each CRLF pair turned into LF; a byte
    order mark and a lone CR are kept; a file that isn't UTF-8 is an error (Rojo refuses it too). No file in the repo has
    a CR or a byte order mark today.
  - a `.model.json` file (`ReplicatedFirst.Loading`): the UTF-8 length of its decoded `properties.Source` string, 0
    when it has none (Rojo then makes an empty Source). Whether Rojo turns CRLF into LF in it wasn't measured; no
    model's Source holds a CR.
  - any other kind (`.json`, `.toml`, `.txt`, a model file) or no file at all: an error naming the script, never a
    guessed size.
- **File column:** the file as the project serves it, relative to the checkout: the folder the script's parent maps
  to under its deepest `$path` root, then the entry there that is the sourcemap's file, so a symlinked script keeps the
  link's path (`studio/services/ReplicatedStorage/DalbitShared/Kit.luau`), whose folder is the one to probe. A folder
  script (`init.luau`) names its own folder's `init` file.
- **Roots:** every node of the project's tree with a `$path` (the sourcemap doesn't carry them, and leaves out services
  that hold no script); the disk TSV and the `roots:` line list the topmost ones. `Workspace` is not a root, only
  `Workspace.README`.

**The disk TSV**, sorted, LF line ends:

```
#root<TAB><full name>                          one per topmost mapped root
<full name><TAB><class><TAB><size><TAB><file>  one per script Rojo maps
```

**The place TSV:** `<full name><TAB><class><TAB><size>` per script, any order, no header; empty lines and lines
starting with `#` are skipped and a CR before LF is dropped, so pages concatenate. The size is `#Source` (bytes). Each
`# <total> rows` line (the snippet's first returned line per page) must equal the joined files' row count, so a page left
out, or a place that changed between pages, is an error (exit 3) rather than a list of missing scripts.

### idfill

The upload id fill (brief 83 item 4). The user bulk-imports an upload list's files (`upload_list.tsv` / `.md` from
`tools/meshes/lib/export.py`, id column blank), exports the Creator dashboard's asset list as CSV, and this fills the
id column from it. Run it through `tools/rs/bin/idfill` (built from the checkout it is run in under `mhold slots build`, as `bin/msizes` is; `idfill/tests/wrapper_test.rs`).

```
idfill <export.csv> <upload_list.tsv|.md> [--studio <file>] [--out <file>] [--force] [--snippet <file>]
```

- **The export.** Columns are found by header name: `Name`, `Asset ID`, `Asset Type` (the other columns, `Date
  Modified` and `Creator`, are never read). A bulk import of one FBX makes two rows of the same name, a `Mesh` and a
  `Model`, and one `Image` row per PNG; the list's type picks the row. A name the Roblox text filter dislikes is
  replaced by `#`, one for each character, in both rows. A quoted field is refused.
- **The matching** never guesses. (1) Exact: the row of the same name and type; two rows of one name, or one row wanted by
  two uploads, are ambiguous. (2) Studio: a Mesh upload whose `Mesh` row is missing but whose exact-name `Model` row
  exists (the filter hid the Mesh row's name) can't use the Model's id, which is not the Mesh id; its Model id goes in the
  snippet. (3) Filtered: a row whose name holds `#` matches an upload of the same type and length whose every other
  character is equal, and is taken only when it is the one candidate of that upload and that upload its one candidate
  among every upload still open, the ones waiting for Studio included (so a row two uploads could own fills neither);
  the rule runs again as each fill frees the others. When the export holds more such rows of a type than the list has
  open uploads of it, some are another list's (an export covers every upload of the account) and no upload of that type is
  filled by length: its matches are reported as `AMBIGUOUS`. An id the list already has is kept and never used twice.
- **The report.** One line per upload it can't fill: `UNMATCHED <name> (<type>)` (with the Model id when Studio can read
  it) or `AMBIGUOUS <name> (<type>): <ids>`; `IGNORED <name>` for a read-back name no upload waits for; then the
  snippet and list paths and the counts; the last line is `PASS <n> filled` (exit 0) or `FAIL <n> unmatched`
  (exit 1; a list with any unfilled upload is still written). Exit 2 is a bad command line, 3 a file that couldn't be
  read or written or isn't the table it should be.
- **The Studio read.** The snippet (default `upload_ids_studio.luau` beside the list) loads each waiting Model by its
  export id with `InsertService:LoadAsset` (asset data only, no place change) and returns one `name<TAB>mesh id` line
  for each Model with exactly one MeshPart. A helper runs it with `execute_luau`, saves the returned lines to a file
  and runs the tool again with `--studio <file>` (a printed `rbxassetid://<id>` reads too); the second run is the
  first run's inputs plus that file, so it needs no state between runs.
- **Output.** The list with its id column filled, in its own format (every other line unchanged), at `--out` (default
  `upload_ids.<tsv|md>` beside the list). An output file that exists (`--out`, or the default) is never overwritten: the
  run prints one `FAIL <file> exists (--force overwrites it)` line, exits 1 and writes nothing (not the snippet
  either); `--force` allows the overwrite.

`idfill/tests/fill.rs` holds the cases on small fixtures from that export (fake ids). `idfill/tests/wrapper_test.rs` holds the wrapper's. Run: `cargo test -p idfill`.

### mturn

The MOONLIGHT turn helper (brief 83): what a write turn needs from git, as a tool instead of an agent's reading. It has
no dependencies. Run it through its wrapper `tools/rs/bin/mturn`, which is `bin/msizes` with the names changed
(built from the checkout it is run in under `mhold slots build`, the prebuilt cache), never `target/release/mturn`.

```
mturn expected <root> [--base <sha>] [--candidates] [--head <ref>] [--served <sha>] [--repo <path>]
```

- `expected` prints `expected <root> <base>..<head> <n> commits` (`--head` defaults to `origin/main`), then one line per
  commit on `<base>..<head> -- studio/build studio/context`, both folders for every root (`docs/ops/rules.md` "Build
  code on main isn't live until its root is rebuilt"), oldest first, as
  `<short sha> <author date ISO> <author> <subject> | <files comma-separated>` (the files limited to those folders),
  then `rojo <served short>..<head> <n> vanishing folders` with one indented `VANISHES <dir>` line per folder, sorted,
  and last `PASS rojo` when `n` is 0, else `FAIL rojo` and exit 1. The rojo range is `<served>..<head>`, not
  `<base>..<head>`, because a serve crashes on what it passes through from the commit it serves now to the commit the
  turn needs. `<served>` is MOONLIGHT's served HEAD: the main checkout's HEAD (`git -C <main checkout> rev-parse HEAD`,
  the main checkout being the parent of `git rev-parse --path-format=absolute --git-common-dir`), or `--served <sha>`
  when given (for tests and a checkout elsewhere); if it can't be read the output is `FAIL rojo: MOONLIGHT's served
  HEAD can't be read (<reason>)` and exit 1. A folder vanishes when it holds a file `git diff --name-only --no-renames
  --diff-filter=D <served> <head>` lists and is no longer a tree at the head: a folder deleted, a folder's last file
  removed, or `Mod/init.luau` swapped for `Mod.luau`. Ignored paths count (Rojo watches them), so there is no `$path`
  or `tests` filter; a file delete or rename that leaves its folder passes (`docs/ops/rojo.md` "Rojo quirks"). The repo
  is `--repo` or the working directory's git toplevel.
- The library call is `mturn::expected::expected(root, base, head, served, repo) -> Result<Expected, String>`, with
  `Expected { commits, served, vanishing }` (`served` the abbreviated sha), `rojo::served_head(repo)` reading the default
  served sha and `rojo::between(top, served, head)` the folder check and `Commit { sha, date, author, subject, files }`;
  the command only prints it. The error is the text of a FAIL line.
- The roots, from the constant table in `src/roots.rs`: `Building` (`studio/snapshots/building.sums`), `Context` and
  `District` (`context.sums`), `VerticalSlice` (`vertical-slice.sums`), `SkyMask` (`skymask.sums`) and `GroundHall`
  (`groundhall.sums`).
- `--base` is required: without it the output is `FAIL no base for <root>: pass --base (or --candidates for hints)`.
  `--candidates` prints hints instead of a verdict: a heading line, the root's last 5 sums commits (the base is the last
  sums commit) as `<short sha> <date> <subject>`, then every line matching `live at <sha>` (case sensitive, a 7 to 40
  digit hex sha) in `docs/DIRECTOR-HANDOFF.md`, `docs/M1-HANDOFF.md` and `docs/builders/*.md` at the head (read with
  `git grep`, not the work tree) as `<file>:<line> <text>`.
- An unknown root, an unknown base or a base that isn't an ancestor of the head prints one `FAIL ...` line and exits 1;
  a bad command line exits 2.
- `mturn/tests/expected_test.rs` builds a throwaway repository and checks the listing, the files, the rojo verdicts,
  the hints and the FAIL lines.

### tablemeshes

```
tablemeshes dump --out <specs.json> [--repo <root>]
tablemeshes gen --out <export dir>... [--ids <file>] [--module <file>] [--repo <root>]
tablemeshes blender [--slots N] -- <blender args...>
```

Brief 72 (the table's food, drinks and tableware as Blender meshes); `tools/meshes/README.md` is the Blender side.

- **`dump`** bundles the offline Roblox mock (`studio/gates/tests/build_mock_test.luau` up to its build heading, which it
  must find exactly once, as `foodmodels.py` does), `tools/meshes/dump_table_specs.luau` and the sources the mock loads
  (`studio/build`, its `Build/`, the five NPC modules the mock names and every ReplicatedStorage.DalbitFood module) as
  one chunk (`dump::bundle`, on `luaubundle`'s long strings and Kit chunk), runs it with `luau` (`luaubundle`'s flags)
  and takes the one `TABLEMESHES_JSON` line the script prints. Every other stdout line is progress. The script builds
  each item through the real `FoodModels`, `SettingModels` and `Props` constructors and every consumption stage (counts
  and fills from Kit, `FoodActRules`, `Interact`); a constructor warning fails the run. The JSON is checked by
  `dump::validate` (stage names, counts falling to 0, a held item's last stage empty, a pot with no level repeating its
  parts, every item with a selector and no selector in two items) and written by `dump::canon`, the one home of the number format (compact, keys in byte order, numbers rounded
  to six places, whole numbers without a point), so equal models give equal bytes. It prints the item, stage and piece
  counts. Its frame is studs relative to each item's WorldPivot. Each item carries `select`, the selectors
  (`{recipe, attrs, absent}`, attribute names from `Kit.Food.Detail.Attr`) that name the entries it is; the script's
  `RECIPE`, `MESH_RECIPE` (grill slab, tray, tablet) and `PROP` tables hold the recipe and prop names.
- **`gen`** reads every `manifest.json` (schema 1, `docs/detail-notes/72/mesh-contract.md` section 2; each needs
  `select`, and a liquid's `full_h` must be its box's X) under each `--out` folder and the ids file
  (`tools/meshes/table_ids.json`: upload name to id, null until uploaded) and writes
  `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau` (`--!strict`, a `GENERATED by` header, StyLua's format,
  items, stages and keys in name order so a rerun with no change is a no-op and leaves the file untouched). The table
  is typed by `FoodMeshRules` (`Item`, `Stage`, `Mesh`, `Frame`, `Keep`, `Selector`, `Length`, `Finish`, `FinishMesh`)
  and has exactly their fields:
  `Items[item]` holds `select`, `order`, `stages[name].meshes` (one entry per stage instance with its placement, a
  rotation as nine numbers by row, the asset ids set so far and the map kinds it wants; `look` where the mesh's finish
  has no Kit name, `vessel` where it is a flair slot's vessel), `models`, `keep`, and `lengths` (a cut's three length
  items by share, on each of them); `complete(item)` hands an item out only when every mesh and wanted map id of every
  stage is set. A manifest with `unit_part` and no `schema` or `select` is a cosmetic finish: `Finishes[key]` holds its
  unit part, studs, axis and meshes (in item units), and `finishComplete(key)` hands it out when every id is set. Which item an entry is and which stage it selects are
  the food runtime's `FoodMeshRules`, not here. An item in two manifests is an error. `generate::render` is the Luau
  table writer (numbers by `dump::canon::number`).
- **`blender`** takes `--slots N` machine-pool slots (default `DEFAULT_BLENDER_SLOTS`, 4) in one `Pool::take_many` call
  (the multi-slot rule) and runs `/Applications/Blender.app/Contents/MacOS/Blender --threads N <args>`, forwarding its
  exit code (128 plus the signal when one killed it). The plan is `mhold::caps::plan` and `caps::child_env`, so under an
  ancestor's slots (`MOONLIGHT_LOCK_HELD`) it takes none and caps the threads at the ancestor's count. Every heavy Blender
  run of the pipeline goes through it.
- Tests: `cargo test -p tablemeshes` (the number format, key order and escapes; the validator on fixtures; the bundle's
  text; the command line; `tests/blender.rs` on its own pool file with a stand-in program; `tests/dump.rs` runs the real
  dump and checks its stage lists against Kit's values; `tests/generate.rs` generates a module from a fixture manifest (a glass with a liquid and a rider of its own per stage
  and a vessel body), loads it in `luau` beside the real `FoodMeshRules` and runs `complete`, `itemFor`, `stageFor`,
  `parts` and `placement` on it).

### whichsuites

```
tools/rs/bin/which_suites [<base-ref>]
tools/rs/bin/which_suites --files a b c
tools/rs/bin/which_suites --reach <suite>...
tools/rs/target/release/which_suites_parity --reference <which_suites build> [--commits N] [--scratch DIR]
```

`which_suites` lists the suites to run for a diff; its crate docs (`whichsuites/src/lib.rs`, with `kitmap`'s for Kit)
are the spec. Every caller (`tools/land.sh`, the docs' commands) runs it through the wrapper `bin/which_suites`, which
builds the crate of the checkout it is run in with `cargo build --release -q -p whichsuites`, then runs it with the
caller's arguments. The binary reads the repo of the current folder (`git rev-parse --show-toplevel`), so the tool
that reads a tree is the one built from that tree. Each checkout builds into a cargo target of its own,
`which_suites-trees/<checkout path, + for each />/target` in the machine's shared folder
`/private/tmp/moonlight-rs-target` (outside every checkout, so a sandbox that blocks writes into one can't stop it;
`CARGO_TARGET_DIR` replaces it when
set): cargo's unit for a workspace crate is the same in every checkout and is fresh by file times, so one target for
every checkout runs another checkout's build whenever this checkout's files are older than that build (the `+` because
rustc's strip fails under a path holding `%`). Under a lock in the shared folder (`which_suites.lock`) the wrapper
removes each checkout folder whose checkout path no longer exists; then, under the checkout folder's own `lock`, so one
checkout's cold build never holds up another's run, it builds, hard-links the binary to
`which_suites-trees/<checkout>/which_suites` and runs that link. Before building it looks in the prebuilt cache
("prebuilt" below): a binary any checkout built from the same inputs is linked there and runs with no cargo call. On a
miss, a warm build is a no-op check, about 1 s; a checkout's first build is cold and builds the crate and its
dependencies (about 35 s under load, about 50 MB). The build phase runs under 4 machine-pool slots (`mhold slots
build`, "mhold" above), silently, before it takes the checkout's lock.
`suites/tests/wrapper_tree_test.rs` checks the wrappers of `which_suites` and `run_suites` on two fixture checkouts.

A changed file that no suite reads selects no suite, whatever it is: the full suite runs only for `FULL_SUITE_FILES`,
the two shared runners (`studio/gates/luau_bundle.py`, `studio/gates/kit_source.py`) that no suite names as a read.
A shared module a suite requires or imports is picked through those suites' reads. `tests/default_base_test.rs` holds
the default base to the branch's own range (the merge-base with `origin/main`).

A Kit change is decided by Kit's evaluated values when it can be (`kitvalues`): `luau` evaluates Kit at the base and
in the working tree under the offline stubs (about a quarter of a second a side), each function compared by its own
code (read by its layout, `functext`), a table two blocks share compared under both, and only the blocks whose values
differ count; a field's reader is listed only where it names one of those blocks. A move between Kit's files with every
value the same, or a comment or layout edit, reaches no Kit reader; a value change in one sibling module reaches only
its sections' readers. A local that only function bodies read is compared through no value, so a change to it alone
reaches no reader. When a
side can't be evaluated, or Kit.Palette's values differ, Kit's changed lines decide, and a `Kit values:` line says
which. `prepared_freshness` is listed for a Kit change only when it reaches a block the numerics manifest's
`kitReads` names (the Kit values the show compiler reads); its show data files select it as reads.

A Kit change whose every change is a value in a named section (`Block.Key`) runs only its own suites, the sections'
kit-field readers and the gate (docs/BUILDER.md "Heavy runs" item 3a): the wide Kit
set and the Seoul suites join only when a touched section, or one Kit computes from it, is read by a Seoul generator,
a constructor or the show data (`kitrule`, `buildread`, `kitmap`'s `paths` and `sections`). A change that deletes a
key runs, under the same build-read check, the readers of its sections' blocks or a deleted key's name and every
reader Kit's names can't clear (indexes or iterates Kit, reads a whole tree, names no block), Seoul ones included.
Its `kit:` line says which part applied, and the run without the rule follows on the `wider` line.

It reads the hold file as `hold.py` does (`MOONLIGHT_HOLD_FILE` overrides the path) and, under a hold, leaves out the
held and reaching picks and prints the hold's line and the landing verdict (`hold`, `holdreport`; their one home).
`--reach <suite>...` prints, per named suite, its name and each suite its closure reaches, tab-separated: the reach
run_suites refuses a run by (walked in-process through the `closures` module). Paths under `tools/rs/` never ask for
the full suite: `check.sh` checks them, and a diff touching them prints a reminder. They list only the process tools'
smoke run (below) and the suites that build them: a suite whose own script sets `CRATE=<name>` (checkset's wrapper key,
`crates`) reads that crate, the crates it depends on by normal and build path dependencies (read from the tree's
manifests) and the workspace-wide files but `check.sh`, so a generator's `--check` suite (such as `studio/player/tests/hud_icons.sh`
for `hudicons`) runs when its code changes; under a hold that leaves such a suite out, a changed file it builds makes the
branch land after the clear (`held_builds`). A file-name glob in a read (`studio/context/SeoulPlanTowers*.luau`) reads
the files of its folder it matches, not the folder. An sh suite whose own code (not a comment) sets `READS=repo` reads the whole repo, so a change to any file selects
it (`studio/gates/tests/no_absolute_paths.sh`). `tools/dash/` is a
suite root beside `studio/`: its tests are suites named by their full paths, and a change there no suite is found to
read runs all of them. The process scripts (`PROCESS_SCRIPTS`, `PROCESS_CRATES`: `tools/land.sh`,
`tools/director/places.sh`, `studio/gates/machine_lock.py`, `studio/gates/hold.py`, run_suites and which_suites with
their wrappers and crates) never ask for the full suite: a change lists their own tests (the suites whose test file
reads one directly) and the smoke run (`process`): per runner kind (plain `luau`, `luau_bundle`, `python3`) the suite
with the fewest closure files, on the `smoke` tier, which the counts line shows only when it lists one. A process
script counts as read but isn't walked (its reads are the tools it drives). `analyze` is
the pure core, on a `Tree` whose texts, bytes and real
paths come from a `Source` (the disk, or a test's fixture). Its output was byte-identical to the Python tool it
replaced on the parity corpus, and the `py` module keeps the CPython 3.9 behaviour that output is defined by:
`posixpath`, text-mode reads (universal newlines, UTF-8 with replacement), `str.splitlines` and `isspace`, `shlex`,
argparse's parse and messages, `re`'s lookbehinds and wider `\s`, `json.loads` with its error messages, and the
exception texts the tool prints (`repr` of an OSError or a UnicodeDecodeError, `str` of an OSError). A stop (a test
file that can't be read, a manifest of the wrong shape, a hold file that isn't UTF-8) is one
`which_suites: error: <reason>` line on stderr, exit 1.

`which_suites_parity` proves a change to what the tool selects: in a scratch worktree at the current sha (removed
after) it runs a reference build (`--reference`, for example a copy of the binary built before the change) and the
`which_suites` beside it, both through links named `which_suites`, on the base-ref forms, hand cases (Kit, Kit.Palette,
tools/rs, docs and new-file edits made in the scratch tree and undone, and `--files` cases), argparse's forms, hold
cases (a temp hold file holding a picked, a reached and an unpicked suite or none, both verdicts, and corrupt holds;
`MOONLIGHT_HOLD_FILE` points at it for every case) and `--files` with each of the last 150 code commits on
`origin/main` (docs-only commits skipped). It prints `SAME` per identical case, and `DIFF` with the first difference
and the stdout lines only one build printed (`- ` the reference's, `+ ` the new build's), then the counts, the first
difference and both builds' average and maximum times, and exits 0 only when every case is byte-identical. Run it in
the background with a log.

### suites

`run_suites` runs every offline suite (docs/ops/gates.md "Every offline suite"). Run it through its wrapper,
`tools/rs/bin/run_suites [--only NAME ...] [--skip NAME ...] [--list] [--self-test-lock]`, which builds the crate of
the checkout it is run in into that checkout's own target in the shared folder and runs that build, under the locks
`bin/which_suites` takes (`run_suites.lock`, `run_suites-trees/<checkout>/lock`). It replaced
`studio/gates/run_suites.py`, rewritten whole at byte parity: the same options, discovery, `--only`/`--skip` matching,
hold refusal (hold.py's file and `MOONLIGHT_HOLD_FILE`), machine pool and full-suite lock (`common::machine_lock`,
`MOONLIGHT_LOCK_HELD` to each suite), one process group per suite, the stop on SIGTERM and SIGINT (`STOPPED by
signal ...`, exit 128 + n), timeouts, and the same lines in the same order; its usage and error lines name
`run_suites`, as argparse prints them for that name.
Its repo is the git top folder of the current folder.
An `--only` name that no discovered suite's name holds (a typo, or a test file git doesn't list yet) stops the run
before anything runs, `--list` included: one `no suite: <name>; is it committed?` line on stderr per such name and
exit 1 (`FAIL_EXIT`); `--skip` names are not checked.

Discovery and closures have one owner, the whichsuites crate: this crate uses its `discover` (the suites and the run
commands past the header), its `closures` module (the tree and suites as `--reach` reads them, each suite's reach,
owned closures with `takes_kit`), `FULL_SUITE_FILES`, `KIT_FILES` and its CPython `py` helpers. The closures a run
needs are walked in-process for the selected suites only: under a hold of suites for an `--only` run (the reach), and
when the cache, `--known-red` or `--log` needs keys; a `--no-cache` run without the other two walks nothing.
Discovery lists `studio/` and `tools/dash/` (`SUITE_ROOTS`), and never a command named for a script in `NOT_SUITES`
(`studio/gates/tests/build_mock_test.py`, a library that Python modules and `mockrun` import), whichever header names
it, so `--list` doesn't show it. The walk isn't cached: every suite's closures take about 0.6 s, and a key over the tree's contents would cost as much (reading the tracked tree is about
0.6 s).

What differed from the Python at the switch:
- `--help` adds a section for the options the Python lacks; those options are left out of the usage line and match
  only when written in full, so every command line the Python took parses and errs as it did, the usage and error
  lines naming `run_suites`.
- The hold's reach is the same walk `which_suites --reach` runs, in-process; when it can't list the repo, the run is
  refused with the Python's `REACH_FAILED` line as which_suites' own error would fill it (exit 1, its
  `which_suites: error: ` line). A failure of the which_suites wrapper itself (its build) has no in-process match.
- A suite runs in a process group of its own (`process_group(0)`), not a new session: safe Rust has no `setsid`.
- The hold is the whichsuites crate's port of hold.py (its CPython JSON errors included); a hold file that isn't
  UTF-8 stops the run with an error line, where the Python's `read_hold` raises.

Beyond the Python (none of it changes a line on stdout but the first line, `KNOWN RED` and the DONE line's additions):
- **The first line** (`summary`): before any suite runs, one line (`summary::PLAN_LINE`) with the count of suites
  selected, the sum of their last measured seconds (the times below, in whole seconds) and how many were never
  measured. It only informs: no count or time stops a run. `--list` and a hold's refusal print none. `--plan` prints
  it alone and exits 0, running nothing and reading no hold.
- **Batched slot takes** (`batch`): a suite whose last measured run took at most `LIGHT_MAX_SECONDS` is light, and
  consecutive light suites share one slot while their seconds add up to at most `BATCH_BUDGET_SECONDS`; a suite never
  measured counts as light (`UNMEASURED_LUAU_SECONDS`) when its command is a plain `luau <test>`, else heavy. Each
  suite's last seconds live in the shared cache (`cache/run_suites_times/`, keyed by its command), written by every run.
- **Per-suite result cache** (on unless `--no-cache`; `--cache` is accepted with no effect, for older callers): a suite
  whose key (`key`: the code hash, the `luau`, `python3` and `sh` binaries and `sys.version`, `SUITE_ENV`, its name and
  command, its closure's files and folders by content, `FULL_SUITE_FILES`, Kit's files when it takes Kit, each
  `git:<ref>:<path>` blob, the ignored files under studio/ for a luau_bundle suite, the hold file when its closure holds
  hold.py) has a stored result prints that result's lines without running; PASS and FAIL are stored alike, in the main
  checkout's `cache/run_suites/`. A suite the scan marks always runs (`scan`: the time, unseeded randomness, entropy
  or the network read by a language's own API in its own code, each file lexed in its language with comments and
  string literals apart, and a shell script's here-documents and `-c` strings scanned as the language they feed; git,
  cargo or rojo run from shell code or named at the start of a Python string; a whole-subtree read; and
  `FORCE_UNCACHEABLE`, the gate's two suites). Every closure file is scanned, the shared infrastructure included; the
  rule is static, with no exemption list. A pure formatter or linter (stylua, selene, luau-lsp) found the same way
  doesn't stop caching: the key holds its binary by content, its `--version` and its configuration files.
- **Cache counts** (unless `--no-cache`): the DONE line ends on `, <hits> cached, <ran> run` (after any known reds), so
  a caller that keeps only that line (`tools/land.sh`) reads how well the cache did; `parity::mask` drops it, so a
  cached run and a fresh one still compare alike.
- **Known reds** (`--known-red`): a FAIL whose key has a FAIL stored at a commit on `main` (its key files all as that
  commit has them) prints `KNOWN RED on main <sha>: <name>` in place of its FAIL line, counts as `, N known red on main`
  in the DONE line and doesn't fail the run.
- **`--log <path>`**: `<path>.status` (common's format; the stage names the last suite's seconds and slot wait, the
  step counts suites done) and `<path>.times` (one tab-separated line per suite: name, `run` or `hit`, seconds, slot
  wait, verdict, key, a hash of its lines). Each status change is also a check-in (`suites::checkin`, through
  `mcheck::checkin` below): a start of the task `suites:<pid>-<start's unix seconds>` (its pid and log; writer and owner
  `MCHECK_WRITER`, else `run_suites`), a step per stage with the status file's stage text (`lock` at step 0, then
  `suites, last ...`), and a done (`pass` on exit 0, else `fail`, with `git rev-parse HEAD`); under a parent task, only
  `run_suites: <stage>` steps of it. A plain run (no `--log`) checks in nothing; no check-in reaches stdout, stderr or
  the log.

`run_suites_parity` (never under `check.sh`; it runs real suites): `replay <run_suites binary> <scratch> <args file>
<sha>...` runs a cached and a fresh run at each commit in a worktree of its own and checks they print alike (after
masking the pool's waiting and taken lines, the first line's measured values, the self-test's pids, times and temp
folder, and luau_bundle's temp folder) and that a key met at an earlier commit gives the same lines, starting cold (run it from a fresh `git clone
--no-checkout`, whose `cache/` is its own; a hit at the first commit fails it); `uncacheable` lists the suites the
cache never reuses, with the walk's seconds on stderr. Its byte-parity cases against the Python went with the Python.

## Installed binaries

`mwait`, `mtargets`, `mstatus`, `msizes`, `mcheck` and `mbridge` are installed once for the machine, on PATH at `~/.cargo/bin/`, so every worktree and
agent runs the same build without one of its own (`target/` is per worktree and gitignored). After a change to any of
them lands, b4 reinstalls them from `tools/rs` in its own worktree at main's sha (never the main checkout):

```
CARGO_BUILD_JOBS=2 cargo install --locked --path mjob --bin mwait --bin mtargets && CARGO_BUILD_JOBS=2 cargo install --locked --path mstatus && CARGO_BUILD_JOBS=2 cargo install --locked --path msizes && CARGO_BUILD_JOBS=2 cargo install --locked --path mcheck && CARGO_BUILD_JOBS=2 cargo install --locked --path mbridge
```

## The jobs root

`/private/tmp/moonlight-jobs/` (`jobs::JOBS_ROOT`), beside the machine lock files, so every worktree's jobs are
visible to one reader. Logs are not computed results, so the cache rule doesn't apply. One folder per job, named by
its id, `<UTC yyyymmdd-HHMMSS>-<short sha>-<check>` (the sha piece is `unresolved` for a ref that didn't resolve;
`-2`, `-3` ... are appended when a job of the same second, sha and check exists):

| File | What it holds |
|---|---|
| `job.meta` | one `<key> <value>` line per key: `id`, `sha`, `ref`, `check`, `args` (space-joined), `repo`, `cwd`, `pid`, `started` (unix seconds) |
| `job.log` | mjob's own `mjob: ` lines and the check's stdout and stderr, then `DONE exit <code>` |
| `job.log.status` | the status line (below): stages `worktree`, `slots`, `run`, `report`, `cleanup`, 5 steps |
| `job.report` | the grouped report (below) |
| `wt/` | the detached worktree at the job's sha while the job runs (kept with `--keep`) |

### The report

```
job <id>
check <check> <args>
sha <sha>
exit <code>
elapsed <n>s
total FAIL lines <n>, distinct <m>
<count> <normalized line>
...
```

A FAIL line is a log line containing `FAIL` anywhere (as `grep FAIL` matches), not counting mjob's own `mjob: ` lines.
Each is normalized by replacing every run of the characters `0-9`, `.` and `-` with `#`; the distinct lines are
counted and sorted by count, highest first, then by text. This is the grouping of
`grep FAIL <log> | sed -E 's/[0-9.-]+/#/g' | sort | uniq -c | sort -rn` (docs/BUILDER.md "Seoul plan runs").

## Log and status formats

### The run log

A run's log holds its lines, then one final line with the run's exit code:

```
DONE exit <code>
```

This is the shell convention of `docs/BUILDER.md` ("A run is its own background job"), where a run's job ends with
`echo "DONE exit $?" >> <log>`. `runlog::DONE_PREFIX` is `DONE exit `. A wait on the run is `mwait` (above), which ends
on that line, when the run's process is gone, or at its deadline; `runlog::wait_command(log, pid, deadline)` gives it:

```
mwait <log> <pid> <deadline>
```

### The status file

`<log>.status` sits beside the log (the log's path plus `.status`) and holds one line, ended by a newline, with fields
joined by `; ` in this order:

```
pid 4242; stage build; step 2 of 6; started 1762900000; elapsed 41s; sources loaded; done exit 0
```

- `pid <n>`: the run's process id.
- `stage <name>`: the stage the run is in, `start` until it names one. A stage name is non-empty and holds no `; ` and
  no line break.
- `step <n> of <total>`: the step the run is on, 0 before the first.
- `started <unix seconds>`: when the run started.
- `elapsed <n>s`: seconds from the start to the line's last write. A status tool shows live elapsed as now minus
  `started` while the run is going, and this value once it is done.
- `sources loaded`: present once the run has loaded its sources, so editing them no longer affects it.
- `done exit <code>`: present once the run has ended, always last.

Each write is atomic: the line goes to `<log>.status.tmp` in the same folder, which is renamed over `<log>.status`, so a
reader sees the old line or the new one, never part of one. Read the file once to probe a run (`docs/BUILDER.md` "No
polling while you wait": a probe, not polling).
