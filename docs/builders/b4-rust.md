# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. The earlier b4's club record is `b4.md`.

## Live state (2026-11-11 late night, at the second b4's replacement)

- **Brief:** `docs/prompts/62-rust-tooling.md` (items 1, 2, 4, 6 and the gate's runner) and `63-status-dashboard.md`.
  Rules: `docs/ops/rules.md` "Tooling is Rust", "Computed-result cache", "Hooks", "No invented checks" (don't overdo
  accuracy); `docs/ops/gates.md` "The fast gate" (the gate's own code, its wrapper and the hook change only by a
  user-applied diff written outside every checkout); `docs/BUILDER.md` "Tests stay cheap" (deterministic: no wall-clock
  asserts, no fixed deadlines on other processes, a flaky test fixed at its cause, never rerun). b5 owns the kernel and
  generator crates; b4 owns common, cache, mjob (mwait), mstatus, msizes, mcheck, whichsuites, gate, suites, checkset,
  tools/dash and the tool sides of land.sh and places.sh (the director's files: send diffs).
- **Builds:** every `tools/rs/bin` wrapper builds the checkout it runs in into its own target,
  `/private/tmp/moonlight-rs-target/<tool>-trees/<path, + for each />/target`, under that checkout's lock; the shared
  `<tool>.lock` covers only removing vanished checkouts' folders. Each worktree has its own target (BUILDER.md); never
  point CARGO_TARGET_DIR at the shared folder. Build scripts read CARGO_MANIFEST_DIR at run time (b5's guard test).
- **Landing:** `tools/land.sh` runs the gate as `code_quality --rebaseline` and commits the branch's baseline, then
  which_suites' suites with --cache --known-red, then check.sh (checkset). Show data and regenerated pages stop at
  "needs the director"; after the director clears, `land.sh --director`. One landing or check.sh of b4's at a time
  while the machine is loaded (the director's call).
- Dashboard http://127.0.0.1:34900/ (the director restarts it after a tools/dash landing). Check in with `mcheck`.
- `scratchpad` below is `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad`.

## In flight (branch, head, worktree under /Users/kyle/Documents/MOONLIGHT/, next step)

1. **Dash cold start** (/state answers at once while the first scan runs; `scanning` in the top status line): landed,
   main 499549649 (land:b4-63-dashcold closed). Ask the director to restart the dash if he hasn't.
2. **Process-script narrowing and tools/dash suites**: `b4-62-procnarrow` 0c794c94d (rebased on d80418b7c),
   k-bbq-roblox-b4-procnarrow. Ready: land with land.sh (check.sh not yet run on this head). Process scripts map to their
   own tests plus a smoke run (one suite per runner kind); discovery admits tools/dash (641 suites); procview's
   SEOUL_PLAN no longer pulls the dash suites into Kit changes; the EVERY_KIT_FIELD comments are fixed.
3. **Display over-pick** (gameplay's g2-rail: 271 of 639): `b4-62-disp` 00493e96b over a09ce0330, k-bbq-roblox-b4-disp,
   implementer a1fbc077f5a2462b7 still running: (c) first, an under-selection on main (a top-level
   `Kit.displaySpacing(Kit.ClubLife.Client)` derives nothing), then (a) a Kit function call touches only what it
   writes and (b) inline loop lists work like Kit lists; report `scratchpad/b4n/disp.md`. Then land with land.sh and send
   the director the sha and g2-rail's count (it was 117 without the TargetSpacing list entry).
4. **Gate key diff** (each file's analyze key holds its view of the sourcemap, configs per closure; ends cross-worktree
   eviction; a file add re-analyzed 11 and 53 files instead of all): `scratchpad/gatekey/gate-key.diff` and
   `EVIDENCE.txt` (applies on 94ad4afeb), sound after three independent reviews (`scratchpad/gatekey/REVIEW.md`:
   duplicate paths, .robloxrc, outside aliases, and finding A, slash names, all fixed with fixture tests). Its five-sha
   --full vs incremental parity is deferred until after b6's wave 1: run it once then (one heavy run at a time; the
   pool lock lines are the one accepted difference), regenerate on main, send the paths to the director for the user.
   After it lands, the tools/rs README "gate" line "a sourcemap change re-analyzes every target" goes.
5. **Brief 63 wiring**: `b4-63-wire` 58a1c75f6, k-bbq-roblox-b4-wire, based on an old flush-test commit: rebase on main
   (mcheck's flush.rs conflicts with main's deterministic version: keep main's), check.sh, land. Then regenerate
   `scratchpad/b4n/wire-land.diff` (land.sh check-ins; main's land.sh now has the in-branch rebaseline) and
   `wire-places.diff` (places.sh writer `director-5c`) on that main and send both to the director.
6. **Known-red store**: `b4-62-kred` 7c0ad8fc0, k-bbq-roblox-b4-kred: `cache/run_suites_fails/` keyed per suite and key,
   so a branch run never evicts main's FAIL; growth: off-main FAILs over 14 days dropped, newest 8 on main kept. Rebase
   (b5 changed the cache crate: code_closure_of), check.sh, land (it moves every crate's code hash: land when the machine
   is quiet). Follow-up agreed: the dash drops a red suite once a newer PASS is on main.
7. **Queued:** the numerics generator in Rust (byte parity, per-track cache; Python tool inputs hashed by tokens without
   comments or docstrings, the director's yes); checkset's external-inputs map (kit, datum, common, msizes, whichsuites
   tests read files outside tools/rs); Cargo `members` as a glob; cache the Kit narrowing's build-file scan by content
   hash; test_knownred's RealCacheTest reads the live cache (make it hermetic); run_suites `--only` matching no suite
   runs nothing silently (make it an error); latencies stay unmeasured (the director). Old worktrees from the first b4,
   k-bbq-roblox-b4-diff, -b4-gate, -b4-score: check for unlanded work, then remove.

Running implementers at the replacement: a1fbc077f5a2462b7 (the Display over-pick, b4-62-disp), report
`scratchpad/b4n/disp.md`. All others have handed back; their reports are in `scratchpad/b4n/*.md`.

**Answers for the next b4 (the director's questions, 2026-11-11 late night):**
1. b4-62-disp: only `cargo test -p whichsuites` has run (lib, kit_sections_test, kit_derive_test all pass). Still owed:
   the which_suites parity corpus replay (every case unchanged except Kit-narrowing cases, each explained), the g2-rail
   replay count after (a) to (c), a review of buildread/pyquoted.rs, rowkeyed.rs, prose.rs and kitmap/paths.rs,
   check.sh, then land.sh.
2. Gate-key parity: the five main shas 64681072c, 5c243c371, dfad53682, 366b1b7e0, 8d28ee510, oldest first, by
   `scratchpad/gatekey/parity.sh <out-dir> <shas...>`: per sha, a worktree of the scratch clone `scratchpad/gatekey/repo`
   (its own cache/gate/), the patched gate built in `scratchpad/gatekey/target` run `--full` then incremental, stdout
   and exit compared byte for byte; the machine pool's `waiting for lock`/`lock taken` lines are the one accepted
   difference; CPU time and analyze entries written are recorded; it stops if a hold is set. Plus the cross-worktree
   check at 8d28ee510 (two trees differing by one unrelated file write 0 entries). Earlier passes' figures are in
   EVIDENCE.txt "Earlier parity".
3. flushtest: landed (the test alone a5f1eb658; the full sweep b57e7292e). bfix: landed (bug 1 afacb3034, bug 2
   1097089ff). wire 58a1c75f6: still to land. Order from here: process narrowing (2), wire (5), the Display fix (3)
   when it reports, known red (6) when the machine is quiet.
4. Running: a1fbc077f5a2462b7 only (report `scratchpad/b4n/disp.md`).
5. The director's hand route for process-script landings: rebase (`git rebase origin/main || exit`), check.sh, every
   suite which_suites names (BUILDER.md "Heavy runs" item 2, 3bb671acc: a hand landing that skips the full suite still
   runs those, prepared_freshness included), the gate through the wrapper, fast-forward push, the commit naming the
   skipped full suite. It ends when b4-62-procnarrow lands: process scripts then map to their own tests plus a smoke run,
   and land.sh lands them like anything else. Docs-only branches push straight to main after a rebase (BUILDER.md
   "Heavy runs" item 2, b8fa953ee).

## On main (b4's, 2026-11-11)

Items 1 and 2 (workspace, common, mjob, mstatus); mwait (9724043ff); the whole-tree stop (e3b3ceae2); the hold file
(ec89c8c1f); msizes and mstatus on PATH (7b074c578); pyrandom string seeds (7f7f18d09); which_suites in Rust with the
switch, narrowing 1 (sys.path) and 2 (tools/dash) and the shared build folder (d237c3256); brief 63's mcheck, flush
(`origin/progress`, worktree `k-bbq-roblox-progress`) and the dashboard (7c0aca4d1); places.sh dash (4aee2429d); the
fast gate, its switch, the gate first in land.sh, merge-baseline-lower and the parity record (2fa7d8e17); checkset
(335e9ce55). The guard for the gate is on main (the director's, 9f4194a33). Then (the second b4, 2026-11-11 night): the dash sections fix (be620d8d4); the gate switch part 2, the Python gate deleted (dfad53682; its hook diff applied by the user, 898a32e84); run_suites in Rust with the switch (eeef6b958; hook diff 5b3d84b53); land.sh runs suites with --cache --known-red (c95bd69f0, the director's); the Kit-section narrowing (5ed8bb0ae); a numerics regeneration after the switch's luau_bundle docstring edit (3f67870ee); the dash reads runs' .status files and main's red (844029d70); suites build.rs reads CARGO_MANIFEST_DIR at run time (afacb3034). Later the same night: the flush test made deterministic (a5f1eb658); which_suites counts an untracked new test as a suite (1097089ff); run_suites and which_suites build each checkout into its own target and clean up vanished checkouts (e9a54e8d0), with a per-checkout build lock (d80418b7c); the timing sweep, no wall-clock asserts in b4's tests (b57e7292e); checkset narrows a Cargo change that only adds crates (f1c04780e). Applied by the user from b4's diffs: the gate's build.rs and guard_test's CPU target (0c548a5d6), the gate wrapper per checkout (6f901ca7d) and its lock (c66e64d1f), the hook's gate-path match by whole names and the working directory (1d5368bed), land.sh's in-branch downward rebaseline (ca5032ef5).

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
- Kit narrowing: haze commit 1032e2843 259 -> 100 suites; 6 of 28 real Kit commits narrow, 22 byte-identical; the slowest which_suites corpus case 2.97 s -> 5.56 s (the build-file scan; cache it by content hash later).

