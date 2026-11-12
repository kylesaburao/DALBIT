# b4: Rust tooling

b4's durable state (docs/builders/README.md). Created by the director on 2026-11-11 for brief 62 (the user: "Immediately
begin Rust tooling adoption, and new tooling is Rust"; "Full rewrite per tool"; "New builder b4"). No test place. b4
updates this file at each step end and before the director stops or compacts. Earlier sections, the landed list and
the measurements are in `b4-rust-history.md`; the earlier b4's club record is `b4.md`.

## Session record (2026-11-12, the fourth b4; the director's session k-bbq-roblox)
- Landed this session (land.sh, each check.sh and gate passing): clash d48016df5 (Cargo.lock gains clash), sdef
  17d512c80 (run_suites caches by default, `--no-cache`, `--plan`), land.sh's docs-only path 219c6715d (a range of only
  docs/ .md, .svg, .png files rebases and pushes with no hold read, gate or suites; step 2 stays; BUILDER.md "Heavy runs" item 2 is
  a pointer), caps d4a55fd85 (mhold: pool slots for check.sh and the wrapper builds, the landing queue, the DONE line's
  `, H cached, R run`), and those below. The `--check-new` gate diff is on main (b9824b34e). The director lets b4 land
  land.sh changes itself with land.sh, one at a time, with a two-line summary after each.
- capsland 0da6bfeec: land.sh takes the machine's landing lock (`mhold land` coprocess) between the plan and the
  gate (a docs-only range takes none) and runs run_suites with `--known-red --log`.
- mholdguard 1fd37687d: bin/mhold refuses CARGO_TARGET_DIR at the shared folder and runs the mtargets cap from its own
  checkout (tests in `mhold/tests/wrapper_test.rs`). docsimg 4a5f244cf: the docs-only path also takes docs/ .svg and
  .png (case-sensitive); other docs/ files stay on the full path.
- **Gate slot, held for the user:** Part A `b4-62-gateslot` (worktree `-b4-gateslot`, ends 57c39c275, the stopped
  landing's baseline commit on db232f650): reserved gate pool, mgate, try_take_many, HeldSlots, land.sh running the
  gate through mgate after the landing lock. Measured: with mgate and no Part B the gate's result and time are
  unchanged. It lands only after the user applies the hook diff `scratchpad/gatekey/hooks-wrappers.diff` (shell_parse
  WRAPPERS gains mgate, and `mhold slots ... --` unwraps; guard_test 203 pass, its 6 new deny cases fail without it;
  the user: "Not now").
  Part B, the gate user diff `scratchpad/gatekey/gateslot-gate.diff` (9 gate files: under mgate the gate takes its
  reserved slot plus at most its cache-missed batches' worth of free slots, 4 batches per slot, never waiting), is
  refreshed and re-checked against Part A's landed sha before it goes to the user. mgate is installed on PATH only
  after both, on the director's word. `scratchpad` here is
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad`.
- Deploy driver: not needed for b6's item 30 (b6); held until D1a resumes or a turn spans several sections.
- hudpool 9398a1077: bin/hudicons builds under `mhold slots build --quiet` and runs the mtargets cap, as the other
  wrappers do (`hudicons/tests/wrapper_test.rs`). replayword e57b1b1c5: the parity replay's first run is the default
  (cached) run and passes no `--cache`.
- The user, 2026-11-12, on the hook diff: "Not now". Gate-slot Part A stays held (brief 62); the branch and both diffs
  stay as they are, and mgate is not on PATH.
- Next pass: none. The shared wrapper refusal helper stays an idea (the director). Held on the director's word:
  client, pyfreeze, the deploy driver. b4 idles until the director brings more.
- Worktrees: `-b4-docland` (docs branches) and the held ones below; the landed ones are removed.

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
  `clash` and `mhold` crates, the tool sides of land.sh (the director's file; b4 lands its changes with land.sh on the director's word) and places.sh (send diffs), and for brief 64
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

Held for the director's word (state committed, nothing running; notes and diffs in `docs/detail-notes/62/b4-pause/`):

2. **Deploy driver** (`b4-64-deploy` at 346ae3d7c, b6's D1a; no files yet): design `scratchpad/b4r/deploy-design.md`
   (sections 7 and 8 hold the director's and b6's answers). Contract (b6): call plan `{label, sections = {{section,
   route = graft|patch|swap, changed, added, removed, patch?}}}`; ids are seoul-core's lower-case
   `seoul.<section>.<node_kind>.<id>` matched to each element Model's `ElementId` attribute; verdict `{ok, section,
   stage, blocking, line}`. The whole-place part cap blocks (find where its value lives before adding a constant);
   errors block, warnings report; trial in TestPlace2 (port 34873, checkout k-bbq-roblox-testplace2). Not on b6's first
   turn path. Rebase on D1a's final head.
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
