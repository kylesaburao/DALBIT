# rust: brief 62's Rust rewrites

The durable state of builder **rust** (`docs/builders/README.md`). The director (session dir4) started it on 2026-11-16 for
brief 70 item 5 (the user: Rust rewrites as part of the cleanup, "Yes, include them"). It has no test place and works
offline only. It takes over from `b4-rust.md`, whose held items stay held unless the director says otherwise: the gate
slot, the client fix, the Python freeze hook and the deploy driver.

## Live state (2026-11-19, director dir6: the test-load cut)
The user, 2026-11-18: "These tests are obscene ... cut this crap out". The budget rule is DECISIONS 2026-11-17 ("Budget +
delete the heavy kinds"; rule-guarding suites "Cut to small checks").
- **Measured:** a landing's wall time was nearly all checks. Before the cut, landings ran 4 to 280 suites (up to 2,439 s
  of suite time) and took 5 to 40 min per attempt. A fresh worktree's cold Rust tool builds cost 56 to 354 s. A gate run
  on a Kit-touching branch re-analyzed about 600 files twice, because its cache evicted itself.
- **On main (dir6):**
  - land.sh runs the plain gate once (the baseline is retired);
  - about 50 replay, mock-build and parity suites are deleted (eef1b289d, 461d67874), the Seoul tower check among them;
  - the sky suites (skymask*, rainplan) and the rave suites are cut to small checks;
  - (A): every tools/rs/bin wrapper except code_quality reuses a content-keyed binary from `cache/prebuilt/`. A suite
    that runs a tools/rs/bin tool is never result-cached;
  - the machine pool is 48 slots (3 per core);
  - the user's gate cache fix (each analysis key its own item, newest 8 per file; rules.md "Computed-result cache").
- **On main too (dir6):** the batch `rust-check-scope` (through 86ef9590b):
  - check.sh runs only the picked crates. A tests-only tools/rs change runs fmt and tests with no clippy, for the
    changed crates, their reverse dependents and the crates whose tests reach theirs;
  - a path no suite reads selects nothing;
  - (B): which_suites selects Kit readers by the sections whose evaluated values differ (`whichsuites/src/kitvalues/`).
    prepared_freshness runs only for show inputs, the numerics generator or a manifest kitReads block;
  - build_mock_test.py is a library only, out of discovery;
  - the club laser and show suites are cut to small checks (laser_engine is split into 4 suites).
  - Known gaps, in tools/rs/README.md: a Kit local used only inside function bodies can change unseen, and numerics'
    function digests read Kit.luau text only.
- **Dropped:** the prompt-text Rust check (dir6). prompt_text_test.py runs in 2.7 s alone, within the budget.
- **Ready, landing at the next close-up** (the user's choice, director handoff 41a565a07, because the range removes a
  folder and the serves stop then anyway):
  - `rust-land-trim` 58afa5585 (worktree `-rust-land-trim`). land.sh is cut to the 2026-11-17 simplified landing: no
    landing lock or queue (mhold `land` and common's LandingQueue removed), no `--prove` stamps, no Rust hold paths
    (land.sh, run_suites, which_suites), and step 4 only rebases, pushes and retries a rejected push. Its
    `land.sh --dry-run --director` passed on e7d7e6e48: 6 suites, check.sh, gate ALL PASS. The folder
    `tools/rs/common/src/machine_lock/landing` vanishes, so the director lands it with the serves stopped. The director
    applies the agents diff (scratchpad `land-trim/agents.diff`, one implementer.md hunk) with it.
  - `rust-watch` ccd9c57cd (worktree `-rust-watch`, on the trim). `tools/rs/mwatch` polls origin/main every 60 s, runs
    the reached suites in its own worktree `/private/tmp/moonlight-watch/tree` under `mhold slots check`, refuses a
    FULL run, and on a failure posts `mcheck block watch:<sha>` with the pushed commits' authors and subjects for the
    director to route. Its tests, fmt, clippy and the gate pass; it has had no dry run of its own and lands after the
    trim. places.sh's start and stop is a diff for the director (scratchpad `watch/places.diff`).
- **Follow-ups outside rust's scope** (frozen Python or the director's files): studio/gates/hold.py and its test,
  seoul_plan.py's hold_refusal, tools/dash/observe.py's hold view, places.sh's `hold` subcommand, DIRECTOR.md:36, and
  the hooks' `mhold land` mentions.
- **Brief 83, tools over agents** (`docs/prompts/83-tools-over-agents.md`; started 2026-11-20 by director dir6, then
  handed to a fresh rust builder). For every item: an offline test, `land.sh --dry-run`, then the sha to the director,
  who pushes.
  - **Item 1, write turn scripts:** no code yet. The director wants a short design first: the command, its inputs, the
    scripts it emits, and the existing check each script ends on. An Opus survey helper was started for it (read-only:
    moonlight-writer.md, build.md "Recipes", gates.md, how a root's last live build is recorded). Its design goes to the
    director before any code, with up to 5 questions for the user. If its hand-back is lost, rerun that survey.
  - **Item 2, expected diff:** waits for item 1's design, since it is item 1's input.
  - **Item 3, `land.sh --sha <sha|range>`:** a Sonnet implementer is on branch `rust-83-land-sha`, worktree
    `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-rust-83-land`. It is based on `rust-land-trim` 58afa5585, so it lands
    after the trim at the close-up. The DIRECTOR.md edit is a diff in the old rust session's scratchpad, `83/director.diff`.
  - **Item 4, upload id fill:** a Sonnet implementer is on branch `rust-83-idfill`, worktree
    `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-rust-83-idfill` (origin/main). The real export is
    `/Users/kyle/Documents/MOONLIGHT/uploads/food-72/UPLOAD_CSV.csv` (header `Name,Asset ID,Asset Type,Date
    Modified,Creator`), and its fixtures use a placeholder Creator.
  - The implementers report to the director by hand-back. Check each branch's log and worktree state before resuming.
- **Waiting:** the regenerated-page stop.
- **Superseded branches** (keep, don't land): `rust-land-step4-overlap` 922019a81, `rust-places-symlink-probe`
  92615c69d, `rust-62-plan-fail`, `rust-check-scope-prerebase`, `rust-land-simple` (its mwatch draft is folded into
  `rust-watch`).
- **Place:** none (offline work only).

**Python semantics** (the plan crate's implementers):
- `hypot` and `dist` are 3.12 and later's (`geom::pymath::hypot_312`), and `sum` is 3.12's (ints, then a Neumaier
  compensated sum). The oracle is this machine's Python 3.15.
- `LOUNGE_Y` is set twice: `layout::LOUNGE_Y_TWO_GROUPS`, then `restrooms::LOUNGE_Y`. Functions see a name's last value.
- Where Python raises, Rust panics with a clear message (the director). Inline literals that mirror the Python are fine.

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
