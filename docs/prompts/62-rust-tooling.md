# Brief 62: Rust tooling

The user, 2026-11-11: "Immediately begin Rust tooling adoption, and new tooling is Rust". Answers the same day: existing
tools move by "Full rewrite per tool"; the owner is "New builder b4" (no test place). Rule text: `docs/ops/rules.md`
"Tooling is Rust". Owner b4, area file `docs/builders/b4-rust.md`.

## The rules

1. **New tooling is Rust.** Every new tool, checker, generator or runner is a crate in the Cargo workspace `tools/rs/`
   (one crate per tool, binaries built to `tools/rs/target/`, which is gitignored). Not Rust: the game's Luau code;
   one-line shell glue in a doc; fixes to an existing Python or zsh tool until its Rust rewrite replaces it.
2. **Existing tools are rewritten whole, one tool at a time** (no Python and Rust mixed in one tool, no PyO3). The Python
   tool stays the one everyone runs until the Rust tool reaches parity; then one switch commit moves every call site
   (docs, land.sh, hooks, which_suites, briefs' commands) to the Rust binary and deletes the Python tool and its tests.
3. **Parity** means the same inputs give byte-identical outputs at the same sha: every generated page, and every
   PASS, FAIL and WARN line with its numbers. A parity run compares both on main's head; the tool's tests are ported.
4. **Quality:** `rust-toolchain.toml` pins the installed toolchain (1.99.1); `cargo fmt --check`, `cargo clippy
   --all-targets -- -D warnings` and `cargo test` pass on every commit; no `unsafe`; no `unwrap` or `expect` outside
   tests; named constants carrying the Python names (no magic values); small modules. `tools/rs/README.md` lists each
   crate, its binary and what it replaces.
5. **The machine:** while the director has announced a delivery regeneration (`docs/BUILDER.md` "Heavy runs" item 3),
   b4 builds with `CARGO_BUILD_JOBS=2` and starts no Python seoul_plan run. A Python seoul_plan parity run is a heavy
   run: one at a time, on a sha, never beside a delivery regeneration, and the director is told before it starts.
6. **The cache** follows `docs/ops/rules.md` "Computed-result cache"; the Rust tools implement it in `cache/`.

## The order (the director's calls, for the user to overrule)

1. **The workspace:** `tools/rs/` with the toolchain pin, a shared `common` crate (logs that end on a DONE line, the
   `<log>.status` file, the machine-lock slots that `studio/gates/machine_lock.py` uses, so Python and Rust runs share
   one pool), the README and `tools/rs/check.sh` (fmt, clippy, test).
2. **The job runner and status** (new tools, queued in `DIRECTOR-HANDOFF.md`): `mjob` queues a check against a sha, takes
   a worktree at that sha, runs on the machine pool, writes the full log plus a grouped report (one line per distinct
   failing check) and its `<log>.status`; `mstatus` lists git branches, running jobs and places (`places.sh` table) in one
   screen. Every long run reachable through `mjob` writes `<log>.status` (pid, stage, step n of N, elapsed, sources
   loaded).
3. **seoul_plan, rewritten whole** (the compute hog: 3.2 min alone, 4 to 24 min under contention). A `seoul` crate holding
   the plan, its six sections (Site, Below, Stadium, Production, Towers, Roof, in pipeline order), the checks and the
   page writer, with `--only <section>` and the cache from the start. It replaces `seoul_plan.py` and the modules it
   imports only when all six sections reach parity at one main sha. Python Seoul changes keep landing meanwhile (brief
   60's second pass); b4 keeps a list of every Seoul commit on main since its parity sha and ports each one.
4. **Beside 3, by helpers:** `which_suites` rewritten whole with narrower selection (it reads which Kit section and
   which plan page a change touches, so a Kit.Sound edit runs the sound and club suites, not seoul_plan_check), parity
   first on the current cases, then the narrowing; the cache crate.
5. Later tools, one at a time, by measured run time: district_plan, render_plan, the gate's runner.

## Report

b4 reports to the director at each step's end: crate, sha, parity result (byte-identical or the first difference),
measured run time against the Python tool, and what it unblocks.
