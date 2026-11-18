# rust: brief 62's Rust rewrites

The durable state of builder **rust** (`docs/builders/README.md`). The director (session dir4) started it on 2026-11-16 for
brief 70 item 5 (the user: Rust rewrites as part of the cleanup, "Yes, include them"). It has no test place and works
offline only. It takes over from `b4-rust.md`, whose held items stay held unless the director says otherwise: the gate
slot, the client fix, the Python freeze hook and the deploy driver.

## Pause record (2026-11-17 evening, form: handover to director session d2)
- **Phase / step:** brief 70 item 5 (the brief 62 Rust rewrites). The area moves from session dir5 to d2 (the user:
  halve this session's overhead). The msizes wrapper is on main; everything else is on branches.
- **HEAD:** every branch is pushed, every worktree clean, no helper, run or wait of rust's is alive.
  - **Landed:** `rust-msizes-bin` as fefa164ad (wrapper) and 24fb11f7e (land.sh's sizes line runs
    `$top/tools/rs/bin/msizes`); suites 4 passed, check.sh passed, gate ALL PASS. The director skill's `msizes disk`
    line points at it (691ddb126). The worktree `-rust-msizes` can be removed.
  - `rust-62-prodguard` (8430626c4, worktree `-rust-prodguard`, rebased today on origin/main): the kit fix
    (traced calls escape only what the body can't follow; `Kit::keys`), its `loop_calls` test, the guard draft
    (WIP), and `tools/rs/kit/examples/static_probe.rs` (WIP probe: prints the four ClubLife paths and a static/total
    count, dumps every path to a TSV; run it as `<repo> <dump.tsv>`; 12317 static of 12654 on this tree, a different
    count from the 14175 of 21488 below, so compare probe runs only). **check.sh today: FAIL at fmt**, on the WIP
    guard draft `seoul-production/tests/kit_inputs.rs` (not rustfmt-clean), so no cargo test ran; the kit fix's
    reverse-dependent tests still need a full run once the guard is finished.
  - `rust-62-plan` (c0952030a), `rust-62-plan-sheet` (b44ba9154, stage 2b), `rust-62-plan-checks` (0b9d0215c,
    stage 3): unchanged today; stage 3 has only the walk report ported.
  - `rust-62-boutique` (worktree `-rust-boutique`, at origin/main bf6c19d9f): new, no commits yet.
- **The order now (the director, dir5):** sky-car's two blockers come before the plan crate.
  1. **The kit fix for the Production guard (sky-car's C7).** An opus implementer found the recorded cause incomplete:
     23 traces mark the whole `Kit.ClubLife` table (the probe's heap table) as changed, and the ClubStands loop
     (Kit.luau 17236) is only the latest. The first is Kit.luau 9751, a plain statement
     `Kit.ClubLife.GuestSet.RailKey = Kit.ClubLife.Venue .. ":Rail:"`, traced because `Venue` (assigned at 9560) is
     already unknown there. `Show` (frozen at 7963) and `Rave` (7418) were assigned before and lose their keys to each
     later whole-table mark. The others: 540 (the loop in `Kit.displaySpacing`, reached through a call), 10735, 11168,
     11180, 11193, 11196, 11222, 11228, 12755, 12862, 12879, 13608, 13860, 13897, 17177, 17209, 17219, 17226, 17232,
     17233, 17234, 17236. Next: a `KITDBG`-gated `eprintln!` with a backtrace in `taint_deep`
     (`tools/rs/kit/src/taint.rs`), firing when the marked table has a `Venue` key, to find the call or replay that
     first reaches ClubLife; then judge each trace sound or over-reaching, fix, and test (positive and negative), and
     list static-to-NotStatic regressions against a probe dump taken before the fix. Opus work.
  2. **The guard finish** (sonnet): the snapshot `kit_inputs.txt`, rustfmt, the checkset line, check.sh, land; tell
     sky-car C7 may go. **Palette, decided (rust):** pinning `KitPalette`'s own table through
     `Kit::load_module(KIT_MODULES[1], ...)` is sound: `seoul_production_checks.py` reads Palette names from
     KitPalette.luau's text (`^\t([A-Za-z]+) = \{`), and Kit.luau never assigns into `Kit.Palette`. The guard should
     pin the set that regex sees; if the evaluated key set differs, pin the regex's.
  3. **The boutique.py port (sky-car's Shops split).** sky-car's ask: the sibling list is one named place its split
     commit edits, starting as `["Shops"]`. A sonnet implementer's orientation (no code written):
     - Home: a new `mock.rs` in `tools/rs/luaubundle` porting `build_mock_test.py`'s `entries()` and `bundle()`
       (luaubundle already has `long_string`, Kit's chunk, the wrap and luau's flags); the driver runs `-O2` on a temp
       `build_mock_bundle.luau`, exit status passed through.
     - The chunk: `return (function(...)\n<build_mock_test.luau>\nend)(\n{<entries>}, { harness = <long_string>,
       gate = <long_string> })\n`; entries `[ <long_string(key)> ] = <long_string(text)>,`, keys sorted
       `studio/build/*.luau` plus `studio/build/Build/*.luau` as one list, then studio/npc ClubSpots, SeatGroups,
       SeatBench, SeatOrder, Claims, HostRules, then the FOOD_MODELS files, BarRules and BarModels, then sorted
       `studio/context/*.luau` and `studio/context/tests/skygatepark_fixture.luau`. Kit is one entry (Kit's chunk).
       Python's glob skips dotfiles. CR line endings not yet checked.
     - Siblings: `boutique.luau` loads Shops with `loadstring`/`setfenv` and a `script.Parent` of three stand-ins, so a
       sibling's `require(script.Parent.X)` isn't found; the harness needs a lazy loader per sibling and the driver
       adds a `Siblings = { Name = source }` table only when siblings exist, so with none the chunk stays identical.
     - Wiring: a `.sh` suite with a `CRATE=` line and a `tools/rs/bin/<tool>` line (as `studio/player/tests/hud_icons.sh`),
       a wrapper copied from `tools/rs/bin/numerics` with a `wrapper_test.rs`; one wrapper with a subcommand per
       mock-based driver. Until the switch, `boutique.py` (whose header and `boutique.luau`'s both name the Python
       command) would run beside the new suite. `which_suites` walks `build_mock_test.py` for reads
       (`BUILD_MOCK_*` in `whichsuites/src/consts.rs`, `long_string_only` in `patterns.rs`); the `.sh` suite must keep
       boutique selected for the files the mock reads (check with `which_suites --reach`).
  4. Then the plan crate: stage 3 (`clearance_report` with its 5c3 restroom wrapper at render_plan.py:4230 and
     `_vitrine_report`, `extras_report` (render_plan.py never defines `PANTRY_RACK`, so that pair is skipped),
     `corona_report`, `umbra_spine_report`, `overhead_report`, `wraps_report`, `door_plates_report`, `checks::run`
     as `run(reg, kit, out)`, and the 128-line test; `clearance_report`'s gap can be an int, sorted by value then
     level, name and column strings; the helpers already in `checks/gap.rs`, `checks/kit.rs`, `consts/ceiling.rs`,
     `consts/door_plates.rs`, `draw/eclipse.rs`, `draw/restrooms.rs`, `sector.rs`, `pyfmt`, `py::order`,
     `py::max_from`), the 2b+3 merge into `rust-62-plan` with origin/main, the gate, stage 4, FAIL parity, the switch.
- **land.sh's LANDED label:** checked today; with lasers-77 queued beside it, the label named the right branch.
- **Place:** none (offline work only).
- **Transient changes left in the place:** none.
- **Done in the first 2026-11-17 session:**
  - **Plan stage 1:** `Num` (Python's int and float), `py`, `pyfmt` (a 4,138-case corpus from CPython 3.15 matches),
    every render_plan.py constant, and `plan export`. Plan.luau is byte-identical as a whole file once stage 2a's
    TARGETS are in.
  - **Plan stage 2a:** the registries (OBST 469 rows, SECTORS 25, 334 targets with their npc_approaches group keys,
    held by the fixtures), the SVG helpers, and the main and lower floors' drawing with SVG parity.
  - **Plan stage 2b:** `section`, `legend`, `notes`, `north_scale` and the page. `plan render OUT.svg` is byte-identical
    to `plans/sky-junction-c3.svg` (cmp), taking 0.86 s cold against Python's 6.5 s. It prints `2520x1860` first, as
    the Python does, then calls `checks::run`, a stub on that branch.
  - **The msizes wrapper:** `tools/rs/bin/msizes` (the hudicons pattern), its wrapper test, the README, and places.sh's
    SIZES. land.sh's sizes_disk now runs `$top/tools/rs/bin/msizes`. The wrapper's check.sh passed; the land.sh line
    hasn't been through land.sh.
  - **The kit crate fix:** a traced call escapes only the arguments its body can't follow, which made 56 paths static
    (14119 to 14175 of 21488). `Kit::keys(path)` lists a table's keys, and the empty path gives Kit's own 118. Its
    `loop_calls` tests pass 8 of 8; the reverse dependents' tests (`nodraft.log`) were stopped by the pause, unfinished.
- **Half done (the plan crate detail; the order above governs):**
  1. **Plan stage 3** (`rust-62-plan-checks`): the walk report is ported and matches. The fixture
     `tests/fixtures/checks.out` holds the Python's 128 check lines; the earlier "131" counted the `time` output.
     - Left: `clearance_report` (with its 5c3 restroom wrapper and `_vitrine_report`), `extras_report`,
       `corona_report`, `umbra_spine_report`, `overhead_report`, `wraps_report`, `door_plates_report`, and `run`
       calling them in `__main__` order.
     - The Python always exits 0.
     - `run` must not print the size line.
     - The walk API for stage 4: `checks::walk::flood(reg, level, width, arrival) -> Reached`, plus `Field` and
       `walk_obstacles`. It has no obstacle names, which npc_approaches needs.
  2. **The merge:** merge 2b and 3 into `rust-62-plan`. `src/checks/mod.rs` is an add/add conflict: take stage 3's
     body. `lib.rs` differs by one `mod` line.
  3. **The gate:** run check.sh and `code_quality --check-new` on the merged tree; neither has passed for 2b or 3.
  4. **Docs:** fix README line 96 and the plan crate's Cargo.toml description, both stale for `render`.
  5. **Stage 4, npc_approaches:** not started. `--plan` is dropped (the director). The 164-line oracle needs
     regenerating, because the earlier capture included the `time` output.
  6. **FAIL-line parity on mutated plans:** not started (the sealed portal and the old bar-lounge row). `Num`'s `/` by
     zero gives inf where Python raises.
  7. **The switch:** the CLAUDE.md and `.claude/agents` diff goes to the director. render_plan.py stays on disk until
     build_anims switches.
  8. **The Production guard** (option B, accepted). Five paths are still NotStatic through the kit crate:
     - the four `Kit.ClubLife.Show` and `Rave.Cones` values, because of the ClubStands loop near Kit.luau 17234
       (`local p = { x, y }` keeps a marked loop entry);
     - Kit.Palette through Kit, though `Kit::load_module(KIT_MODULES[1], "Palette")` reads it whole as static.

     Decide whether pinning the module's own Palette is sound, then fix the 17234 case in the kit crate (opus), finish
     the guard (snapshot, checkset line, check.sh), land it, and tell sky-car that C7 may go.
- **Waiting on:** nothing from the director or the user. sky-car's C7 waits for the guard; its Shops split waits for
  the `boutique.py` port.
- **Resume:** the order above, items 1 to 4 (items 1 and 3 can run in parallel).

**Python semantics** (from the stage 1, 2a and 3 implementers):
- `hypot` and `dist` are 3.12 and later's (`geom::pymath::hypot_312`), and `sum` is 3.12's (ints, then a Neumaier
  compensated sum). The oracle is this machine's Python 3.15.
- `LOUNGE_Y` is set twice: `layout::LOUNGE_Y_TWO_GROUPS`, then `restrooms::LOUNGE_Y`. Functions see a name's last value.
- `main_plan`, `lower_plan` and `clearance_report` are redefined from render_plan.py:4218 as 5c3 wrappers. Registration
  follows the wrappers' order. The originals keep their `co_name`, so a target's group function is `main_plan` or
  `lower_plan`.
- `table` records `cx`, `cy` and `seats` (6 by default). `ty`, `ch`, `th` and `cy` are rebound inside the floors.
- `attrs` keeps the kwargs in call order, with each key as `k.rstrip("_").replace("_", "-")` and each value through
  `str`. A value keeps its Python int or float type through to its text: `{need:2}` prints ` 6`, `6.0` or `12.6`.
- `sorted` and `min` over tuples compare the value first and then the strings, and `min` over nothing panics.
  `extras_report`'s target dict keeps the last target of each name.
- Where Python raises, Rust panics with a clear message (the director). Inline literals that mirror the Python are fine.
- The oracle script for the registry and key fixtures is outside the repo, in this session's scratchpad
  (`plan-oracle/keys_registry.py`), and its source is in stage 2a's report. Regenerate it from `tests/registry.rs`'s
  header if the scratchpad is gone.

## Rules
- `docs/ops/rules.md` "Tooling is Rust" and `docs/prompts/62-rust-tooling.md` rules 2 to 4.
- Each tool is rewritten whole, one at a time, to byte-identical parity on every output, and switched only once that
  parity is proven.
- If any output would change, stop and report; no MOONLIGHT turn is needed.
- Heavy runs go through the machine pool, and no workspace-wide suites run while other builders build.
- The switch commit's edits to CLAUDE.md and `.claude/agents` go to the director as a diff.

## The director's answers (2026-11-16)
- **The plan tool:** the plan crate switches once parity is proven. `render_plan.py` stays on disk, read-only, until
  build_anims switches, because build_anims reads it as text through `anims/sources.py` `plan_value`. Its port reads
  `Plan.luau`, and the two Python tools retire together.
- **Parity and ownership:** byte parity applies to every output. b5's crates (`geom`, `poly`, `luaupage`, `checks`,
  `datum`) are rust's to extend.
- **npc_approaches:** `--plan PATH` is dropped.
- **Out of scope and retired:** `tools/meshes` stays a Blender script, out of the rewrites (the user). `seoul_plan_diff`
  is retired, since `plandiff` covers its job.
- **mock_snapshot** is ported with the gate scripts.
- **hypot cleanup:** approved (`docs/builders/b5-rust-seoul.md`, the hypot TODO).
- **The Seoul roof port** (removing the `structural_all` fix-up loop) is rust's and comes last. Its output stays byte
  for byte the same.
- **sky-car:** rust owns every generator file. sky-car sends its needs, such as the row types for the generated plans,
  as specs to build after each port's parity lands, and it messages rust before moving a Kit path that rust's crates
  read.

## Order
1. **The plan crate** (`tools/rs/plan`, binary `plan`) replaces render_plan, export_luau and npc_approaches.
2. **Kit cleanup blockers** for sky-car (the director's priority):
   - `studio/gates/kit_source.py`, with one home for KIT_MODULES. Today it is also listed in `kit/src/source.rs` and
     whichsuites' `consts.rs`. The gate scripts that read it move with it.
   - `circulation_build_test.py` and `build_mock_test.py`: parity first. Then the duplicate Kit name check must fail,
     not go quiet, once Kit.Detail moves to a sibling.
   - The `seoul_production*` generators' Kit line-regex reads: option B (the director): a Rust guard pins the Kit values
     Production reads (branch `rust-62-prodguard`, waiting on the kit crate's loop-call fix). The full Production port
     stays in the queue.
   - `studio/context/tests/boutique.py` (sky-car): load Shops' sibling modules from a list or glob, not Shops.luau
     alone. Shops' split waits for it.
3. **build_anims**, then retire `render_plan.py`.
4. **The rest:**
   - the context `*_plan.py` generators. context_plan: port at parity, then, after the switch and as a separate
     commit, raise `OWN_TOWER_REPEATS` from 2 to 3 (gust's brief 81 third junction storey; the director);
   - the other `studio/gates` scripts (hold, luau_bundle, machine_lock, machine_slot, mock_snapshot);
   - `tools/dash`;
   - the hypot cleanup;
   - **which_suites by Kit section** (dir5, after the guard lands): a key added under `Kit.Food.Detail.Simple` selects
     the wide Seoul suite set; narrow the selection to the suites that read the changed Kit section;
   - fold `seoul-facades` `garden_fit/stone.rs`'s own `face_toward` into gust's `game/light_face.rs` (no output change);
   - last, the Seoul roof port.

## In flight
- **The plan crate:** worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-rust-plan`, branch `rust-62-plan`.
  - **Baseline** (main 043af47d5): the committed SVG and `Plan.luau` reproduce byte for byte.
  - **Python outputs:** 131 check lines and 164 npc_approaches lines.
  - **Python times:** render 6.5 s, export 0.4 s, approaches 21.6 s.
  - **Stage 1, done** (b4c7fafbc to 97bafe4ea, pushed):
    - The foundation: `Num` (Python int and float with Python's operators), `py` (builtins and `math`), `pyfmt` and
      `value`.
    - Every constant, in `consts/*`.
    - `plan export`: its constants block is byte-identical to Plan.luau (578 names).
    - DEFS is equal to the Python's.
    - A 4,138-case CPython 3.15 formatting corpus all matches.
    - The drift test, check.sh and `--check-new` all pass.
    - TARGETS stays empty until stage 2a, so `plan export` must not overwrite Plan.luau before then.
  - **Stage 2a, done** (52dfc6b93 and 3954a73fa, pushed; check.sh and `--check-new` pass):
    - Plan.luau is byte-identical as a whole file, TARGETS included.
    - The main and lower floors' SVG elements equal the committed sheet's.
    - OBST (469 rows), SECTORS (25) and the 334 targets' grouping keys equal the Python's, held by the fixtures
      `registry.txt` and `target_keys.txt`. Their oracle script stays outside the repo, in the session scratchpad
      (`plan-oracle/keys_registry.py`).
    - Left for 2b: `avatar`, `section`, `legend`, `notes`, `north_scale` and `build`'s page assembly (render_plan.py
      3499 to 3776).
    - Left for 3: `rect_gap`, `walk_obstacles`, `walk_report`, `clearance_report`, `extras_report` and the other
      reports.
    - Num's `/` by zero gives inf where Python raises; the mutated-plan stage must handle that.
  - **Python semantics for the later stages:**
    - `hypot` and `dist` are 3.12 and later's (`geom::pymath::hypot_312`); `sum` is 3.12's (ints, then a Neumaier
      compensated sum).
    - `LOUNGE_Y` is set twice: `layout::LOUNGE_Y_TWO_GROUPS`, then `restrooms::LOUNGE_Y`. Functions see a name's last
      value.
    - `main_plan`, `lower_plan` and `clearance_report` are redefined from render_plan.py:4218 as 5c3 wrappers, and
      registration order follows the wrappers.
    - `attrs` keeps the kwargs in call order (`k.rstrip("_").replace("_", "-")`, value through `str`).
    - Int or float text: a value keeps its Python type through to its text.
    - Where Python raises, Rust panics with a clear message, never a quiet default (the director).
    - Inline literals that mirror the Python are fine (the director).
  - **Next stages:** the registries and drawing (SVG, TARGETS), the checks, npc_approaches, then FAIL-line parity on
    mutated plans (the sealed portal and the old bar-lounge row), and the switch.
