# rust: brief 62's Rust rewrites

The durable state of builder **rust** (`docs/builders/README.md`). The director (session dir4) started it on 2026-11-16 for
brief 70 item 5 (the user: Rust rewrites as part of the cleanup, "Yes, include them"). It has no test place and works
offline only. It takes over from `b4-rust.md`, whose held items stay held unless the director says otherwise: the gate
slot, the client fix, the Python freeze hook and the deploy driver.

## Status (2026-11-17 night, director d2)
- **Phase / step:** brief 70 item 5 (the brief 62 Rust rewrites). Director: session d2. dir5 owns the Rojo serves, the
  MOONLIGHT turns and the Plays; d2 routes every cross-session need to it.
- **Landed today:**
  - `rust-62-boutique` (998913196): `tools/rs/bin/mockrun boutique` (luaubundle `mock` and `boutique`), the suite
    `studio/context/tests/boutique.sh`, and sky-car's sibling list `luaubundle::boutique::SHOPS_MODULES`.
  - `rust-62-prodguard` (f3e634274): the kit crate fix (an entry of a table is never the table; an unknown-key write
    marks the table's keys only; a value stored in a known table's field is kept), its tests `kit/tests/entries.rs`,
    and the Production guard: `seoul-production/tests/kit_inputs.rs`, its 111-value snapshot, and the suite
    `studio/context/tests/production_kit_inputs.sh` (which_suites selects it for Kit.luau and KitPalette.luau). Static
    paths: 16349 of 16957, every one equal to a luau run of Kit. The pinned values equal the frozen Python readers'.
    The gap, stated: nothing proves the committed SeoulPlanProduction pages current with Kit (no input stamp, no
    regeneration check); no new check unless the user asks (d2).
- **In flight:**
  - `rust-62-boutique-switch` (worktree `-rust-boutique-switch`): boutique.py and its parity test deleted, references
    moved to the Rust suite; landing.
  - `rust-dash-reconcile-flake` (worktree `-rust-dash`, ac8059209): `test_reconcile.py`'s `ready()` waits for the
    skipped list (the user allowed this one Python fix, DECISIONS.md cfcca67fe); its run and land are next.
  - `rust-places-symlink-probe` (worktree `-rust-places`, a02af5344): `places.sh move` and the auto-pull probe the
    folders of changed symlink targets. Open: the probe name, its instance side effects and the fixed 3 s settle need
    dir5's word; it lands only when d2 clears it (dir5's live tool).
  - Plan stage 3 (`rust-62-plan-checks`, 41691f76a and d166420e7): every report written, never compiled.
  - Plan stage 4 (`rust-62-plan-approaches`, worktree `-rust-plan-approaches`, ed7a54844): `plan approaches` written,
    never compiled; its oracle `tests/fixtures/approaches.out` is an empty placeholder until captured. The Python's
    header prints the absolute path of `render_plan.py`: print the same, from the checkout's root.
- **Place:** none (offline work only). **Transient changes left in the place:** none.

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
  5. **Stage 4, npc_approaches:** written, not yet compiled (Status above). `--plan` is dropped (the director). The 164-line oracle needs
     regenerating, because the earlier capture included the `time` output.
  6. **FAIL-line parity on mutated plans:** not started (the sealed portal and the old bar-lounge row). `Num`'s `/` by
     zero gives inf where Python raises.
  7. **The switch:** the CLAUDE.md and `.claude/agents` diff goes to the director. render_plan.py stays on disk until
     build_anims switches.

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
