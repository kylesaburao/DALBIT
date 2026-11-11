# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. The earlier b4's club record is `b4.md`.

## Live state (2026-11-11 night, at the first b4's replacement)

- **Brief:** `docs/prompts/62-rust-tooling.md` (b4's tools: items 1, 2, 4, 6 and the gate's runner) and
  `docs/prompts/63-status-dashboard.md`. Rules: `docs/ops/rules.md` "Tooling is Rust" (all future work on the Rust
  tools; improvements in scope; parity on outputs; rule 2: no run-time reads of a Python tool's files), "Computed-result
  cache" ("One place, shared": the main checkout's `cache/`; an unwritable cache is a miss that warns once), "Code
  quality" "The fast gate", "Hooks". b5 owns seoul and the generator crates (geom, poly, planar, spatial, graph,
  checks, luaupage, kit, pyrandom, datum, keepout, seoul-core, plandiff); b4 owns common, cache, mjob (mwait), mstatus,
  msizes, mcheck, whichsuites, gate, suites, checkset, tools/dash, and the tool sides of land.sh and places.sh (both
  the director's files: send diffs).
- **Shared build folder:** every `tools/rs/bin/<tool>` wrapper builds into `/private/tmp/moonlight-rs-target`
  (SHARED_TARGET; lock and per-checkout hard link). Installed on PATH (`~/.cargo/bin`): mwait, mstatus, msizes, mcheck;
  reinstall from a worktree at main's sha after a change lands (tools/rs/README.md "Installed binaries").
- **Landing:** `tools/land.sh` runs which_suites (Rust) and the hold verdict, then the Rust gate first, then the suites
  and `tools/rs/check.sh` (now via `checkset`: changed crates plus reverse dependents; fmt and clippy whole). Process
  scripts (land.sh, run_suites.py, places.sh) still make which_suites ask for the full suite until the process-script
  narrowing; those land by the director's hand route: `git rebase origin/main || stop`, check.sh, the direct suites,
  the gate through `tools/rs/bin/code_quality`, fast-forward push, the commit naming the skipped full suite. The
  recurring tools/rs conflict (Cargo.toml `members`, README crate rows) is resolved by
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/resolve_rs.py` (members union; rows union; refuses anything else). Improvement queued: make `members` a glob
  with `exclude` so it never conflicts.
- **The gate-change route (the director and the user, 2026-11-11; docs/ops/gates.md fast gate):** the hook protects
  `tools/rs/gate/`, the baseline, the wrapper, `cache/gate/` and the gate's build in every checkout. A gate change is
  written as a diff OUTSIDE every checkout (work on a copy of the workspace whose path doesn't contain
  `tools/rs/gate/`), with parity evidence (full vs incremental byte-identical on five main shas, plus a test of the
  point); the director reviews; the user applies and commits. Nobody unprotects the gate.
- **Check in with `mcheck`** (BUILDER.md "Reporting"): open b4 tasks in the journal: `b4:gate-switch` (step 4/4,
  the delete), `b4:kit-narrowing`, `b4:run-suites-adapter`, `b4:dash-sections`. The dashboard: http://127.0.0.1:34900/.

## On main (b4's, 2026-11-11)

Items 1 and 2 (workspace, common, mjob, mstatus); mwait (9724043ff); the whole-tree stop (e3b3ceae2); the hold file
(ec89c8c1f); msizes and mstatus on PATH (7b074c578); pyrandom string seeds (7f7f18d09); which_suites in Rust with the
switch, narrowing 1 (sys.path) and 2 (tools/dash) and the shared build folder (d237c3256); brief 63's mcheck, flush
(`origin/progress`, worktree `k-bbq-roblox-progress`) and the dashboard (7c0aca4d1); places.sh dash (4aee2429d); the
fast gate, its switch, the gate first in land.sh, merge-baseline-lower and the parity record (2fa7d8e17); checkset
(335e9ce55). The guard for the gate is on main (the director's, 9f4194a33).

## In flight (each: branch, sha, worktree, helper, next step)

1. **Gate switch part 2, the delete** (`b4:gate-switch` 4/4). Branch `b4-62-gatedel` at main 2d407c078, worktree
   `../k-bbq-roblox-b4-gatedel`, clean. Script `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/gate-delete.sh` (deletes code_quality_test.py,
   code_quality_crash_test.py, tools/gate/merge_baseline_lower.py and its test; tools/gate/ vanishes, not served). It
   STOPPED on its safety check: `tools/dash/reconcile.py` HEAVY_SCRIPTS names code_quality_test.py; the dash fix (item
   3) replaces that. Next: after item 3 lands, rerun the script (a new implementer; brief in this file's history is not
   needed: the script's header lists the hand edits: land.sh drops GATE_SUITE), land by the director's hand route, and
   send the director the dead hook references as a diff (PYTHON_GATE in `_gate_run_args`, MERGE_SCRIPT and its
   exemption in `_gate_write`, the "merge script" case in guard_test.py) for the user.
2. **Gate key diff** (the sourcemap out of the analyze key; ends cross-worktree eviction). Helper `a91cb08be270fa756`
   (implementer), working on a copy at `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/gatekey/src/ws`, outputs `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/gatekey/gate-key.diff` and
   `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/gatekey/EVIDENCE.txt`. Next: review its evidence, send both paths to the director (the user applies).
3. **Dash sections fix** (`b4:dash-sections`; the user's "make no sense" and "spacing and alignment"): `untracked
   runs` (what, who, slots, elapsed, pid; walk past shell wrappers), the machine block (`load 1m 5m 15m`, `pool free`,
   `regen`, `hold`, `none` when empty) and `top cpu` (CPU% per owner, top 6, every 5 s); one aligned task table, no
   wrapping, ellipsis plus tooltip, HH:MM:SS and 12m04s times, no page scroll; heavy-run matching by named patterns
   covering the Rust tools. DONE by helper `a61c949ad5faf45be`: branch `b4-63-dashfix` at ea50f7e5a, worktree
   `../k-bbq-roblox-b4-dashfix`; every tools/dash test passes alone; live /state shows untracked runs and top cpu with
   real rows; headless Chrome at 1400 and 390 px: no page scroll, no row over one line. top cpu refresh median 115 ms
   (max 139; `ps` alone can reach 470 ms under load). Next: land it (land.sh: tools/dash maps to its own tests; run each
   test file alone first), tell the director (he restarts the dash), then rerun item 1's delete. Note: the brief's line
   37 still says "unclaimed" (the director's file).
4. **Rust run_suites** (`b4:run-suites-adapter`). Branch `b4-62-suites` at f65765b8e (detached worktree
   `../k-bbq-roblox-b4-suites` at cac9a9263; the helper commits on the branch), helper `ad1d359da936c1612`. Done:
   parity with the Python (all cases), the result cache (off by default; key = code hash, interpreters, env vars,
   closure, FULL_SUITE_FILES, Kit, git blobs, luau_bundle files, hold file), batching, per-suite times, KNOWN RED,
   discovery owned by whichsuites, the exact per-language scan, a truly cold replay (6 commits, 0 differ). Its brief's
   remaining items: one hold port, scan FULL_SUITE_FILES, pure tools (stylua, selene, luau-lsp) keyed not uncacheable,
   seoul_fork.py's grace wait without a clock (b4's own code; makes the Seoul suites cacheable), rule 2 file:line gaps,
   then the switch commit (wrapper `tools/rs/bin/run_suites`; every caller incl. which_suites' printed run line and
   mjob; port the Python tests; delete run_suites.py after checking its importers; folder check; the hook's
   run_suites.py references listed for the director). Next: its report; land by the hand route; the director signs off
   `--cache` and `--known-red` on by default in land.sh (his conditions met: key, replay, uncacheable rule).
5. **Kit-section narrowing** (BUILDER.md 3a, the user: "That's idiotic you don't need a heavy compute test to change
   lighting"; `b4:kit-narrowing`). Helper `a8e1d6df755c14e19`, branch `b4-62-kitnarrow`, worktree
   `../k-bbq-roblox-b4-kitnarrow` (uncommitted when handed over). Build-read sections from the Seoul generators, the
   constructors and the show data; a non-build-read Kit change runs its readers, prepared_freshness and the gate; replay
   proof over the corpus plus 10 or more real Kit commits incl. a haze case. Next: its report; land.sh (tools/rs only);
   report the replay table to the director.
6. **Queued (the director's order):** the process-script narrowing (land.sh, run_suites, machine_lock, hold.py,
   places.sh, which_suites map to their own tests plus one smoke run; luau_bundle, kit_source, build_mock_test stay
   full-suite); checkset's external-inputs map (kit reads Kit.luau, datum context_plan.py, common machine_lock.py, msizes
   the rojo project, whichsuites the studio tree: a change there runs that crate's tests, and land.sh runs check.sh for
   it); Cargo `members` as a glob; then the numerics generator in Rust (byte parity, per-track cache; its check stays a
   content hash). Brief 63 left: reading runs' `.status` files and main's known-red suites on the page; wiring mcheck
   into mjob, land.sh, run_suites, seoul_plan and places.sh (after the run_suites switch).

## Measured (2026-11-11; "before" from the recorded baselines, never Python A/B timing runs)

- which_suites: Python 7.49 s average (max 44.8 s) on the parity corpus, Rust 0.50 s; wrapper warm overhead 0.16 s;
  a baseline-only change lists 4 suites (was 117).
- The gate: recorded 38 to 402 s; Python 106.7 s and Rust 89.3 s (mostly cold) at load 37 to 48; Rust warm 9.4 s at
  2fa7d8e17; the first real landing on it (checkset, load 40 to 45) about 86 s (cold after a code-hash change).
- check.sh: 185 s at load 47 (everything); checkset: 2.8 s for a one-crate change, 63.8 s warm for everything.
- run_suites (10 fast suites, load 18 to 33): Python 1.67 s, Rust 1.5 s, Rust warm cache 0.73 s; `--list` 0.12 s vs
  1.9 s.
- mcheck: 11 to 13 ms a call; dashboard: notify to page 1 to 22 ms, tail-only 0.47 to 0.5 s, lost shown 4.0 to 4.1 s.
- plandiff self-diff of 192,074 parts: 0.17 to 0.46 s release; luaupage reads every SeoulPlan page in 0.6 s.

## Helpers at hand-over

a91cb08be270fa756 (gate key diff), a61c949ad5faf45be (dash sections), ad1d359da936c1612 (run_suites switch prep),
a8e1d6df755c14e19 (Kit narrowing). Their reports go to the director, who forwards them to the new b4.
