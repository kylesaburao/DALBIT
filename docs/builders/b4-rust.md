# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. The earlier b4's club record is `b4.md`.

## Live state (2026-11-11 night, the second b4)

- **Brief:** `docs/prompts/62-rust-tooling.md` (items 1, 2, 4, 6 and the gate's runner) and `63-status-dashboard.md`.
  Rules: `docs/ops/rules.md` "Tooling is Rust", "Computed-result cache", "Hooks"; `docs/ops/gates.md` "The fast gate"
  (the gate's own code changes only by a user-applied diff written outside every checkout); `docs/BUILDER.md` "Tests stay
  cheap" (tests are deterministic: no wall-clock asserts, no fixed deadlines on other processes; the user, 2026-11-11).
  b5 owns the kernel and generator crates; b4 owns common, cache, mjob (mwait), mstatus, msizes, mcheck, whichsuites,
  gate, suites, checkset, tools/dash, and the tool sides of land.sh and places.sh (the director's files: send diffs).
- **Shared build folder** `/private/tmp/moonlight-rs-target`. A build script that bakes `env!("CARGO_MANIFEST_DIR")`
  hashes whichever checkout compiled it and breaks when that worktree is removed: suites fixed (afacb3034), gate by the
  user's diff (`scratchpad/b4n/gate-buildrs.diff`), b5's crates on b5r-62-seoul. Recovery: `cargo clean --release -p
  <crate>` with CARGO_TARGET_DIR set, then rebuild from the main checkout.
- **Landing:** `tools/land.sh` (gate, then which_suites' suites with --cache --known-red, check.sh when tools/rs moves).
  Show data and regenerated pages stop at "needs the director"; the director clears, then `land.sh --director`.
  Process-script landings go by the director's hand route until the process-script narrowing lands; a hand landing that
  skips the full suite still runs every suite which_suites names (prepared_freshness included).
- **Machine (2026-11-11 night):** load ~55; until towerfix2's regeneration ends, one landing or check.sh of b4's at a
  time and no cold full-workspace builds (the director).
- Dashboard http://127.0.0.1:34900/ (the director restarts it after a tools/dash landing). Check in with `mcheck`.

## In flight (branch, head, worktree under /Users/kyle/Documents/MOONLIGHT/, next step)

Landing queue, one at a time: (1) no-timing tests, then (2) bfix bug 2, (3) wire, (4) kred, (5) procnarrow,
(6) dashcold. Gate key: its diff to the director when ready.
1. **Deterministic tests** (the user's rule; b5's Seoul landing waits on it): `b4-63-flushtest`, k-bbq-roblox-b4-flushtest,
   implementer a1755322cf511b704: flush.rs first, then every time assertion in b4's crates and tools/dash tests; gate
   ones as a user diff (`scratchpad/b4n/gate-notiming.diff`). Land, send the sha to the director and b5.
2. **which_suites misses a new test** (bug 2): `b4-62-bfix` 8e3376202, k-bbq-roblox-b4-bfix. Cause: discovery listed
   `git ls-files` (tracked only); now the tree listing. Rebase (drops 339bf1e02 and keeps 28def9240), land. Open: run_suites'
   own discovery (`suites/src/repo.rs studio_files`) is still tracked-only, and an `--only` matching no suite runs nothing
   silently.
3. **Brief 63 wiring**: `b4-63-wire` 58a1c75f6 (on the flush fix), k-bbq-roblox-b4-wire. run_suites (with --log) and
   mjob check in through `mcheck::checkin`; MCHECK_TASK makes children step the parent's task. After it lands, send the
   director `scratchpad/b4n/wire-land.diff` and `wire-places.diff` (writer `director-5c`), rebased on that main.
4. **Known red store**: `b4-62-kred` 7c0ad8fc0, k-bbq-roblox-b4-kred. `cache/run_suites_fails/`, item suite#cmd#key; growth:
   off-main FAILs over 14 days dropped, newest 8 on main kept. It changes cache/src, so every crate's code hash moves (a
   cold gate): land after the regeneration. Follow-up agreed: the dash drops a red suite once a newer PASS is on main.
5. **Process-script narrowing and tools/dash suites**: `b4-62-procnarrow`, k-bbq-roblox-b4-procnarrow, implementer
   abf8d6776f5eee1cd (also the EVERY_KIT_FIELD comment fix). Report `scratchpad/b4n/procnarrow.md`.
6. **Dash cold start** (/state blocks on the first scan past places.sh's 10 s): `b4-63-dashcold`, implementer
   a8e99ad561eb915f1. Report `scratchpad/b4n/dashcold.md`.
7. **Gate key diff** (the sourcemap out of the analyze key): implementer acacc72b8036bff53 on the copy
   `scratchpad/gatekey/src/ws`; outputs `scratchpad/gatekey/gate-key.diff` and `EVIDENCE.txt`; paused for heavy runs.
   Send the paths to the director.

Queued: checkset's external-inputs map; Cargo `members` as a glob; cache the Kit narrowing's build-file scan by content
hash; the numerics generator in Rust (byte parity, per-track cache; Python tool inputs hashed by tokens without comments
or docstrings, the director's yes); mjob/places wiring follow-ups. `scratchpad` above is
`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad`.

## On main (b4's, 2026-11-11)

Items 1 and 2 (workspace, common, mjob, mstatus); mwait (9724043ff); the whole-tree stop (e3b3ceae2); the hold file
(ec89c8c1f); msizes and mstatus on PATH (7b074c578); pyrandom string seeds (7f7f18d09); which_suites in Rust with the
switch, narrowing 1 (sys.path) and 2 (tools/dash) and the shared build folder (d237c3256); brief 63's mcheck, flush
(`origin/progress`, worktree `k-bbq-roblox-progress`) and the dashboard (7c0aca4d1); places.sh dash (4aee2429d); the
fast gate, its switch, the gate first in land.sh, merge-baseline-lower and the parity record (2fa7d8e17); checkset
(335e9ce55). The guard for the gate is on main (the director's, 9f4194a33). Then (the second b4, 2026-11-11 night): the dash sections fix (be620d8d4); the gate switch part 2, the Python gate deleted (dfad53682; its hook diff applied by the user, 898a32e84); run_suites in Rust with the switch (eeef6b958; hook diff 5b3d84b53); land.sh runs suites with --cache --known-red (c95bd69f0, the director's); the Kit-section narrowing (5ed8bb0ae); a numerics regeneration after the switch's luau_bundle docstring edit (3f67870ee); the dash reads runs' .status files and main's red (844029d70); suites build.rs reads CARGO_MANIFEST_DIR at run time (afacb3034).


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

