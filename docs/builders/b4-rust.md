# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. Earlier sections, the landed list and
the measurements are in `b4-rust-history.md`; the earlier b4's club record is `b4.md`.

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

## Live state (2026-11-11 late night, the third b4)

- **Brief:** `docs/prompts/62-rust-tooling.md` and `63-status-dashboard.md`. Rules: `docs/ops/rules.md` "Tooling is
  Rust", "Computed-result cache", "Construction architecture", "Hooks", "No invented checks", "No working around the
  gate"; `docs/BUILDER.md` "Tests stay cheap" (deterministic tests, a flaky one fixed at its cause, a timed-out suite is
  "not run").
- **The refocus** (the user, 2026-11-11: "I don't want to further degenerate into building shitty python code"; the
  project "has severely degenerated into just running tooling code"): no new tooling items unless the director asks.
  Towers come first: b4 serves b6's tower delivery (the Studio deploy driver). Items paused "until b6's MOONLIGHT turn"
  resume only on the director's word.
- **Owns:** common, cache, mjob (mwait), mstatus, msizes, mcheck, whichsuites, gate, suites, checkset, tools/dash, the
  new `clash` crate, the tool sides of land.sh and places.sh (the director's files: send diffs), and for brief 64
  `studio/context/SeoulDeploy.luau`, `SeoulDeployPlan.luau`, their test and the README's deploy passage (b6's contract).
  b5 owns the kernel and generator crates; b6 owns seoul-facades and SeoulBuild, SeoulGraft, SeoulRows, SeoulPatch,
  SeoulParts (ask before touching).
- **User diffs:** the gate's files (`tools/rs/gate/**`, `tools/rs/bin/code_quality`) and `.claude/hooks` change only by a
  user-applied diff built from a copy outside every checkout. The hook also denies writes to a copy whose path holds
  `tools/rs/gate`, so a copy lives under a path without it (as `scratchpad/gatekey/src/ws/gate` did).
- **Builds:** each worktree uses its own cargo target; check.sh and the wrappers refuse `CARGO_TARGET_DIR` at the shared
  folder itself (4663eafae; the gate wrapper by the user's e935e1bc8).
- **Landing:** `tools/land.sh` from the branch's worktree, as a background job with mwait; one b4 landing at a time.
- **Python:** the machine runs Python 3.15; datum and pyrandom compare against committed snapshots (b5, 4d4da8277). The
  Python Seoul suites are retired (b9b99b6c6); a which_suites guard test fails if a `studio/context/tests/seoul_*`
  Python test returns. The Luau seoul_* suites and prepared_freshness stay.
- `scratchpad` below is
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad`.

## In flight (branch, head, worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b4-<name>`)

1. **clash** (`b4-62-clash`, worktree `-b4-clash`): the shared check crate the user asked for ("apply the
   recommendations on the test improvements"; rules.md "Construction architecture" 3 and 4): element bounds in
   `spatial`'s grid with exact tests only in overlapping pairs; a declared-contacts registry (takes the tier table's
   `except` pairs); visibility (counts a coplanar pair only when finishes differ; textured same-finish off by the
   director's TestPlace2 trial: no shimmer for Metal, Wood, Concrete, LeafyGrass, Slate; buried overlaps don't count);
   per-element-fingerprint result cache. Survey: `scratchpad/b4r/checks-survey.md`; report `scratchpad/b4r/clash.md`.
   Lands after b6's MOONLIGHT turn; b6 and b5 adopt it in their next pass. Doesn't touch b6-64-turn or the towers.* checks.

Paused until b6's MOONLIGHT turn (the director; state committed, nothing running):

2. **Deploy driver** (`b4-64-deploy` at 346ae3d7c, b6's D1a; no files yet): design `scratchpad/b4r/deploy-design.md`
   (sections 7 and 8 hold the director's and b6's answers). Contract (b6): call plan `{label, sections = {{section,
   route = graft|patch|swap, changed, added, removed, patch?}}}`; ids are seoul-core's lower-case
   `seoul.<section>.<node_kind>.<id>` matched to each element Model's `ElementId` attribute; verdict `{ok, section,
   stage, blocking, line}`. The whole-place part cap blocks (find where its value lives before adding a constant);
   errors block, warnings report; trial in TestPlace2 (port 34873, checkout k-bbq-roblox-testplace2). Not on b6's first
   turn path. Rebase on D1a's final head.
3. **sdef** (`b4-62-sdef` d2d5a8233): run_suites caches by default (`--no-cache` opts out) and prints the suite count
   with the summed last-measured seconds first; `--plan` prints that line alone. Ready to land. land.sh printing it is a
   diff for the director.
4. **caps** (`b4-62-caps` 4b7e62971): the `mhold` crate (cargo and check.sh take pool slots), the machine-wide landing
   queue with a printed position, hit/run counts in run_suites' DONE line. Before landing: drop the land.sh commit
   (it goes to the director as `scratchpad/b4r/caps-land.diff`), run check.sh end to end. Overlaps sdef in suites.
5. **Gate slot** (`b4-62-gateslot` 96943b896): `mgate`, a reserved gate pool of 2 outside the 32, `Pool::try_take_many`,
   `MOONLIGHT_GATE_RESERVED`. Owed: the gate-only user diff (the gate takes its reserved slot plus at most as many free
   slots as it has cache-missed analyze batches, without waiting), from a copy outside `tools/rs/gate` paths; land.sh's
   side as a diff (`scratchpad/b4r/gateslot-land.diff`). mgate must be installed on PATH after landing.
6. **client** (`b4-62-client`, no code yet): cause found: `studio/gates/tests/build_mock_test.py`'s `os.path.join`
   over DalbitFood names reads as a whole-folder read, so DalbitFood changes pick context and show suites. Fix: a join
   over a literal tuple of names reads those files. Notes `scratchpad/b4r/client.md`.
7. **Python freeze hook** (user diff `scratchpad/b4r/pyfreeze/pyfreeze.diff`, 258 guard tests pass): denies writes to
   `studio/context/**/*.py` and `plans/*.py` outside b2-sp5, b3-nr3 and b3-djlock. Two gaps to close: an unmatched glob
   in a copy target, and f-string path pieces in inline Python.

Shelved: `b4-62-cols` fed2a8566 (the Columns parent-chain rule; retire removed the picks it was for).
Cancelled by the director: the prepared Seoul plan, disp2, closures, kred, numerics, the wire diffs.
