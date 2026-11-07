# b10: Seoul plan tool speed (brief 48)

Spec: `docs/prompts/48-tool-optimization.md`. b11 owns the show tools.

## Rules that bind this area

- Nothing new persisted to disk as a speedup; memoising inside one process is fine.
- Seoul plan output byte-identical: a real `seoul_plan.py` write run on Python 3.9.6 against the committed files. `--check` doesn't compare them.
- No check removed or weakened. Savings are measured call counts.
- One heavy job at a time, through `<scratchpad>/b10/one_at_a_time.py <command>`. No full-suite timing.
- After the listed work lands: review loop per the brief, a new `reviewer` each round, until a whole round finds no major issue, minor issue or optimization.

## Landed on main

- d324e641: `seoul_plan_check` generates once; `eclipse_proofs.sh` no-ref form out of the suite.
- f01478de, d0d26f5a: `studio/gates/which_suites.py`, narrowed to the changed Kit key.
- c567c06c: the numerics fingerprint covers the Kit values the compiler reads, with the path list in `numerics_manifest.json`. `--verify-reads` is the hand-run check of that read set.
- 7927fe6e: the user-approved test deletions, cases moved to `laser_aims.luau`.
- 3c7dead7: brief 48 items 1 to 4 (`_depth`, `_pair_overlap`, `_rounds`, `_row_gap`). `seoul_plan.py` write, user + sys: 377.2 to 331.3 s, loaded, one run each.

## In flight

Worktree `stadium` under the session scratchpad's `b10/`, branch `b10-stadiumchecks`: the next group by re-profile (`scratchpad/p3.py`), then brief 48 items 9 and 10 by measured cost, then the review loop. Landing needs a merged-main candidate: real write clean on Python 3.9.6, numerics `--check`, `which_suites.py`'s list, the gate. A plan page or Kit change waits while a MOONLIGHT writer runs.

## Handed to b11

- `b10-golden` at cdfe240d: streaming comparison of `rave_golden.sh` and a machine slot. Its parent d4b73923 holds the ruled-out cache code, so squash or cherry-pick the net change. No real run of the final form yet.
- `b10-stylua`: batching StyLua in numerics, uncommitted in its worktree; only the before number was measured (167 processes, 23.2 CPU-s).
- `b10-bundle` at cc3579be: `mirror()` as an APFS clone, 77.2 to 3.4 CPU-s over 117 suites. `luau_bundle.py` is a numerics input, so landing it needs one regeneration on the merged base. Its suites passed except `seoul_room`, which also fails on its base with the old mirror and passes on later main.

## Open

- `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau`: approved for deletion, but it is its folder's last file, so a Rojo serve would crash. It needs the director's plan.
- Audit row 8 (one shared plan build) is dropped: it needs disk or a long-lived process. Repeats inside one process are measured in item 4's report (`seoul_site_test` `plate_openings` 13 times) and fit brief 48 item 6.
