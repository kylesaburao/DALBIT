# rust: brief 62's Rust rewrites

The durable state of builder **rust** (`docs/builders/README.md`). The director (session dir4) started it on 2026-11-16 for
brief 70 item 5 (the user: Rust rewrites as part of the cleanup, "Yes, include them"). It has no test place and works
offline only. It takes over from `b4-rust.md`, whose held items stay held unless the director says otherwise: the gate
slot, the client fix, the Python freeze hook and the deploy driver.

## Pause record (2026-11-18 00:35, closeout for director d2)
- **Phase / step:** brief 70 item 5 (the brief 62 Rust rewrites), plus three tooling items from the director:
  - the simplified landing (the user, DECISIONS f2941b030);
  - the test-time cuts (the 5 s budget);
  - the gate without a committed baseline.

  Director: session d2. No helper, run or wait of rust's is alive, and every branch below is pushed.
- **Landed on main in the d2 session:**
  - the boutique port (998913196) and its switch (a11490c73: boutique.py deleted);
  - the Production Kit guard with the kit crate fix (f3e634274);
  - the test_reconcile flake fix (4baea4b36);
  - the plan crate stages 1 to 4, not switched in (05a70614e);
  - the simpler step 4 (6b5675c4a):
    - a clean rebase pushes with no reruns;
    - a baseline-only conflict takes main's version and reruns the gate once;
    - show data and deletes-and-adds only print a note;
  - kit-sources, pushed by d2 as d2b37f142:
    - `studio/gates/kit_modules.txt` is Kit's one module list, read by kit_source.py and the kit crate's build.rs;
    - the show-package freshness check judges only show inputs, listed in
      `docs/detail-notes/45-precomputed-shows/tools/show_inputs.txt`;
    - `numerics stamp` is gone;
  - the optimised dev profile, pushed by d2 as 0cecdb160.
- **Ready, waiting to land:**
  - **Check scoping** (`rust-check-scope` 4694e4ca0, worktree `-rust-check-scope`).
    - check.sh runs fmt and clippy only for the selected crates (`-p` each) and nothing when no crate changed. It
      runs the whole workspace only for `--all` or a file in checkset's `EVERYTHING_FILES`.
    - which_suites never falls back to the full suite for a file no suite reads. The full suite runs only for
      `luau_bundle.py` and `kit_source.py`.
    - Tests that the default base is the branch's merge-base, in checkset and whichsuites.
    - State: crate tests, fmt and clippy pass. Its full check.sh run was stopped at closeout, unfinished.
    - Next: land it through land.sh, which runs check.sh itself because check.sh changed. Then send d2
      "ready <sha>".
  - **The plan switch** (`rust-62-plan-switch` 2d0b46bad, worktree `-rust-plan-switch`).
    - `tools/rs/bin/plan`, with CLAUDE.md and the agent files repointed (the director's approved patch).
    - `plans/export_luau.py` and `plans/npc_approaches.py` deleted; `plans/README.md` added.
    - The frozen-readers guard runs Python on render_plan.py, accepted as a stopgap until the animation builder is
      ported.
    - The check and survey goldens are refreshed from Rust, and were proven equal to the Python's at the switch.
    - 14 FAIL-line mutation tests.
    - State: its 8 reached suites pass and the gate is ALL PASS.
    - It lands after check scoping, so that the deleted Python files select nothing instead of the full suite.
    - Open: Plan.luau's header still names the Python exporter. It goes with the studio/build owner's next update.
- **The gate patch for the user.** The user makes it ("I make it myself"); the director approved the hook changes.
  - Both patches are in
    `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/b0da2e4f-7ba5-4a3e-9ef2-29c30de0361a/scratchpad/rust-land-simple/`.
  - gate.diff, 26 files:
    - the gate ratchets against the merge-base;
    - the baseline file, --rebaseline, --allow-raise and the baseline merge are retired;
    - raises go in the protected `studio/gates/code_quality_exceptions.txt`;
    - the hook's lists are updated;
    - the old parity harness is deleted.
  - gate.diff was tested in the excepted scratch clone: the gate crate tests, the self-test (102 of 102) and the
    hook test (201 of 201).
  - claude.diff, beside it: CLAUDE.md drops the studio/build landing turns.
  - The worktree `-rust-land-simple` is clean at b807da793, so the user's command can run. Tell d2 "worktree clean".
  - The user's command: in that worktree, apply gate.diff, delete the baseline file with git, run the gate crate's
    tests under mhold, the gate's self-test and the hook test, then commit. The exact line is in the gate.diff
    report sent to d2 on 2026-11-18.
  - The branch sits on 7fb395e8a; the diff was checked against d9a2bed38.
  - The user's temporary hook exception in the main checkout must be undone before this lands.
- **The new land.sh and watcher** (`rust-land-simple` b807da793, WIP).
  - land.sh:
    - checks once, against the merge-base: which_suites, check.sh when tools/rs changed, and `code_quality --base`;
    - rebases, pushes, and retries a rejected push 3 times;
    - records `land:` in mcheck;
    - has no lock, queue, catch-up, holds, baseline commit or stamps;
    - `land_flow_test.rs` passes 7 of 7.
  - `tools/rs/mwatch` polls main every 60 s, runs the reached suites under mhold, and posts
    `mcheck block watch:<sha>` naming the owner.
  - mhold's `land` subcommand is retired.
  - Left:
    - the places.sh hook-up, as its own commit, since places.sh is dir5's live tool;
    - the docs: BUILDER.md (landing and heavy runs), gates.md, rules.md (the gate, the hooks, "When studio/build
      merges"), tools/rs/README.md, implementer.md, tools/dash/procview.py;
    - the gate check and the Rojo check on the range;
    - a rebase.
  - It lands only after the user's gate commit.
- **Not started, in order after the above:**
  - **The regenerated-page stop** (d2).
    - land.sh runs the page's own generator check (towers --check and the like) on the rebased tip, and lands when
      0 pages differ.
    - It stops only if a page differs.
    - The default.project.json and vanishing-folder stops stay.
  - **The prompt-text check in Rust** (dir5). Replace `studio/gates/tests/prompt_text_test.py`, which takes 9.6 s
    and guards the user's "screen text is UPPER CASE" rule, with a Rust scan well under a second. Delete the Python
    test in the same change.
  - **My 5 s budget cuts.** The user: "Budget + delete the heavy kinds", and "Cut to small checks" for the suites
    that guard a rule.
    - Time each suite alone before cutting it, and cut only those really over 5 s.
    - Mine:
      - gates: `build_mock_test.py`, `joints_mock_test.py`, `luau_bundle_mirror_test.py`;
      - tools/dash: `test_reconcile.py`, `test_server.py`, `test_flush.py`;
      - seoul-facades: `game_rooms`, `game_ground`, `game_trim`, `run_pages`, `game_garden_fit`, unit tests;
      - gate: `incremental`, `unusable_cache`;
      - seoul-roof: `skin_oracle`, `ribparts_lattice`;
      - seoul-site: `footprint_facades`, `page`, `section`, `courts`, `fills_s4`;
      - seoul-core: `roundtrip`;
      - suites: `land_docs_test`, `build_script_test`;
      - whichsuites: `built_crates_test`, `kit_sections_test`.
    - The plan checks test stays.
    - The full audit is in the session scratch folder (`audit.md`); regenerate it from the timing cache if it's
      gone.
    - Then run_suites enforces the 5 s budget, landed only after the cuts.
    - Fix 3 follows: the bundler copies the studio tree once per worktree instead of once per suite, saving about
      590 s of slot time.
  - Stale doc lines: BUILDER.md lines 61 and 73 (prepared_freshness and Kit text).
- **Superseded branches** (keep, don't land):
  - `rust-land-step4-overlap` 922019a81, folded into the simpler step 4 and check scoping;
  - `rust-places-symlink-probe` 92615c69d, the places.sh symlink probe (`ZzProbe.luau`, then the Source-size
    compare); ready, held for d2's word along with the landing rewrite;
  - `rust-62-plan-fail`, included in the switch.
- **Place:** none (offline work only). **Transient changes left in the place:** none.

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
