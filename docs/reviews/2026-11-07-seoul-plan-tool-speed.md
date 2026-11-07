# Seoul plan tool speed: brief 48 close-out (b10)

The Seoul plan section of [brief 48](../prompts/48-tool-optimization.md). The user stopped the review loop after this round (2026-11-07, "Stop after this round"), so no review round ran and the Towers work below wasn't done.

## What was measured

Each row is one pair: a plain unprofiled `python3 studio/context/seoul_plan.py` write on Python 3.9.6, base and candidate back to back on the same merged main. CPU is user + sys, with waited-for children included. The load is `uptime`'s one-minute figure around the pair.

| Fixes in the pair | CPU s | Wall s | Load around the pair |
|---|---:|---:|---|
| `_depth`, `_pair_overlap`, `_rounds`, `_row_gap` | 377.2 to 331.3 | 254.4 to 213.7 | 8.8 to 7.3 |
| Site checks, `rule_hits`, `_clearances`, `corners` | 283.3 to 239.0 | 173.1 to 169.1 | 4.0 to 3.8 |
| Below `layout` builds, deck `_fit`, `_pairs`, `exits_under` | 267.4 to 233.4 | 193.8 to 178.1 | 17.3, 9.7, then 8.4 |
| Roof's checks forked, `face_band`, `Shell.height` | 327.1 to 273.4 | 299.1 to 152.7 | 14.9, 17.3, then 12.3 |

How far to trust them:

- **The second row is the only pair at low, steady load**, so it's the most reliable: 16% less CPU and almost no wall change.
- **The third and fourth rows are flattered by load**, which fell during the third pair and stayed high through the fourth. The fourth row's wall figure isn't a clean measure of the fork. Measured alone, the Roof fork was 187.8 to 145.5 s real, also on falling load (16.9 to 10.6).
- **The rows don't add up.** Main moved between pairs and load differed, so each pair stands alone.

Counts on real rows, from the implementers' runs with one counted run each:

| Function | Before | After |
|---|---:|---:|
| `_dot`, all six sections | 197,346,860 | 85,830,787 |
| `_overlap`, all six sections | 58,348,712 | 4,060,446 |
| `plan_gap` | 69,909 | 9,685 |
| `boundary_distance` | 2,604,178 | 426,878 |
| Below `layout` builds | 3 | 2 |
| Deck `_fit` | 8,276 | 4,138 |

Call counts fell far more than CPU did. These functions weren't where most of the time went, and wall time was set by the parent's serial work plus the longest forked child. Only forking Roof's checks moved wall by itself, and that pair is the load-flattered one.

## Proof that output and checks stayed the same

- Every landed group: a real write left `git status` clean, the numerics check passed, `which_suites.py`'s list passed (93, 106, 74 and 98 suites), and the code-quality gate passed. The third group's numerics check was the delivery form, `--check --plain`.
- Check results were compared old beside new on real rows: 0 offender mismatches across all six sections for the first group. `_pairs` and `exits_under` also had 0.
- A failing check through the new Roof fork: two forced failures, one in Roof's first check and one in its last, gave the same FAIL lines in the same order, exit 1, and identical PASS and FAIL lines (3,297 each) on the old and new paths.

## Landed

| Commit | What |
|---|---|
| d324e641 | `seoul_plan_check` generates once |
| 3c7dead7 | `_depth`, `_pair_overlap`, `_rounds`, `_row_gap`; `PairSweep` compares rows, a negative sliver raises |
| 7d768550 | Site checks, `rule_hits`, `_clearances`, `corners` |
| ce2581fa | Below `layout` builds, deck `_fit`, `_pairs`, `exits_under` |
| b5a86b18 | Roof's seven checks as forked jobs, `face_band`, `Shell.height` |

7a807fe0, which raised `SOLID_MEMO`, was reverted on the director's ruling: its premise that the memo was thrashing was mostly wrong, and it cost about 570 MB across the run's processes for about 77k fewer builds.

## A bug found on the way

Below `layout`'s context cache was keyed only on Production, and `raft_slots` caches a layout built with no Towers table. Committed `SeoulPlanBelow` has empty signs on the 3 ways to the service lifts. The fix is on `b10-seoul3-item1`. It changes a generated plan, so it needs a MOONLIGHT write turn.

## Not done

- **Plan-only mode (item 9).** No existing suite gains: `generate()` has two callers, `seoul_plan.py` and `seoul_plan_check.py`, and both need the checks. Tests wanting rows already call `section()` directly. The survey read call sites and headers, not every test body. A flag for a builder's mid-work write was never added, and what it would save wasn't measured.
- **Compiled batching (item 10).** Not tried or re-measured since the algorithmic fixes.
- **Towers checks.** At 107.9 s of profiler own time they're now the longest forked child, and they're untouched beyond `rule_hits` and `_clearances`, by the user's decision to stop.
- **The rest of the profile's ranking.** Parent serial work (272.6 s own, profiler time) wasn't worked through past the fixes above; `View.aabb` and `roof_envelopes` weren't touched.

## Not measured

- One uncontended before and after across the whole brief. The brief asked for one; the machine stayed shared, and no pair spans the first and last commits. The plan's content also changed over the same period.
- CPU or memory per fix on its own, apart from the Roof fork's wall figure.
- Peak memory after the `SOLID_MEMO` revert.
- Any full suite time: those runs were dropped by the director as only adding load.
