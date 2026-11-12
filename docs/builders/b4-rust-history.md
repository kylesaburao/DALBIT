# b4: Rust tooling, history

Earlier sections of `b4-rust.md`, moved here when the third b4 rewrote its live state (2026-11-11 late night). Dated record; not current state.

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


## Landed by the third b4 (2026-11-11 late night)

procnarrow b93804696; wire 078e324df; Towers tier rows 1845f9d06 (b6's eight); the Display over-pick 26eea6032 (the
ClubLife.Client under-selection fixed); the suites temp-folder race 494365f9c; the shared-target refusal 4663eafae;
the Python Seoul suites retired b9b99b6c6. Applied by the user from b4's diffs: the gate key (each file's analyze key
holds its view of the sourcemap; f0667ad14, five-sha parity byte-identical but for the pool lock line) and the gate
wrapper's shared-target refusal (e935e1bc8). Landing wall times: procnarrow about 16 min at load 60 to 100; tiers 467 s
(gate cold after the gate-key change, about 420 s); Display 759 s; tmpdir 87 s; tgt 417 s; retire about 126 s.

## Pause record (2026-11-12, form: pause; the user: "start closing up")
- Phase / step: brief 62 tooling and brief 64's deploy driver, all held until b6's MOONLIGHT turn (the director). No
  subagent or run of b4's is going.
- HEAD: this commit on main (pushed); uncommitted on purpose: none. Every held branch is pushed to origin and its
  worktree is clean.
- Place: n/a (b4 has no test place and wrote nothing to any place).
- Transient changes left in the place: none.
- Done this session (on main): procnarrow, wire, the Towers tier rows, the Display over-pick, the temp-folder race, the
  shared-target refusal, the Python Seoul suites retired, the cargo target cap (mtargets, installed), the `--only`
  guard; user-applied: the gate key, the gate wrapper's target refusal, the Fusion exclusion, land.sh's target delete.
  List and shas: `b4-rust-history.md`.
- Held (branch, head; notes and diffs copied to `docs/detail-notes/62/b4-pause/`):
  - clash `b4-62-clash` e837006d3: ready; lands right after b6's turn (Cargo.lock change, every cargo build cold once).
  - sdef `b4-62-sdef` d2d5a8233: ready (cache on by default, the count line, `--plan`).
  - caps `b4-62-caps` 4b7e62971: drop its land.sh commit (that change is `caps-land.diff`), run check.sh end to end.
  - gate slot `b4-62-gateslot` 96943b896: Rust side done; the gate-only user diff is still to make (`gateslot.md`);
    land.sh side is `gateslot-land.diff`.
  - client `b4-62-client` (no code): cause in `client.md`.
  - pyfreeze: user diff `pyfreeze.diff`, two small gaps (`pyfreeze.md`).
  - deploy driver `b4-64-deploy` at 346ae3d7c (b6's D1a, no b4 files yet): design `deploy-design.md`.
  - `--check-new` gate user diff `check-new.diff` (tested, applies to ceece3d8f), not yet sent to the user: it prints
    `NEW <p>: strict, every count 0` and passes for a clean new file, a line the director's brief didn't set.
  - Shelved: cols `b4-62-cols` fed2a8566. Leftover worktrees of cancelled work: `-b4-kred`, `-b4-prepared` (no
    unlanded work of value; remove on resume).
- Half done: none beyond the list above.
- Waiting on: the director's word that b6's turn is done; the director's review of `check-new.diff`.
- Resume: send the director `docs/detail-notes/62/b4-pause/check-new.diff` for the user; then land clash, sdef and
  caps in that order with land.sh after b6's turn; then the gate-slot user diff and the deploy driver.
