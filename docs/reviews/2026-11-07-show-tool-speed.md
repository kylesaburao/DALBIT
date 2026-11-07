# Show tool speed: brief 48 close-out (b11, b13)

The show tools and tests section of [brief 48](../prompts/48-tool-optimization.md). b11 did the first part and b13 took it over. The Seoul plan half is [its own report](2026-11-07-seoul-plan-tool-speed.md).

**The review loop did not end with a clean round.** The user stopped it after round 1 (2026-11-07, "Stop after this round", then "just start focusing on closing up, further optimization pass can be done later if any exist"). Round 1 found 0 major, 1 minor and 20 optimizations; no later round ran, so more savings may exist.

## How far to trust the figures

- CPU-s are user + sys on a machine other builders were loading. A single figure can be off by half, so each saving below is a back-to-back pair, base and new alternating, with the load where it was recorded.
- Rows don't add up: main moved between them, and each stands alone.
- `--profile` was used only to find where time goes. On native it added about 70% user and 6x sys on `prepared_runtime_data` and skewed samples, so no saving here comes from a profiled run.
- There's no single before and after for the whole area. The brief's audit figures (`rave_hook` 169, `flash_cap` 168, `rave_show` 126, `eclipse_proofs` 84) predate the native flags and were measured under different load, so comparing them with the table of native costs is off by an unknown amount.

## Landed

b11's figures are one run each, so rough. A base re-measured under contention gave 37.07, 69.04 and 31.85 for `rave_hook`, `rave_bus` and `rave_room`, against the first row's 25.0, 44.1 and 21.3.

| Commit | Change | CPU-s |
|---|---|---|
| 32108324 | Rave log filters keep each line's target | `rave_hook` 92.4 to 25.0, `rave_bus` 65.7 to 44.1, `rave_room` 37.1 to 21.3 |
| f3332234 | `flash_cap` compiles each track once | 90.1 to 49.9; peak RSS rose 61.5 to 366.9 MB |
| 1b8f8b31 | Native flags for everyday suites | `rave_show` 105.4 to 49.3, `prepared_parity_repertoire` 81.2 to 43.0, `eclipse_show` 23.4 to 11.2, before the rate shares |
| 1b8f8b31 | Rate shares | One compile of all 43 tracks 19.25 to 7.63 |
| 1b8f8b31 | StyLua batch | Numerics generation 91.0 to 55.6, before the rate shares |
| 1b8f8b31 | Mirror clone (b10) | 77.2 to 3.4 over 117 suites |
| 1b8f8b31 | Streaming `rave_golden` | No measured CPU saving: 86.1 and 113.2 against 106.6. About 2.5 GB less temporary disk, by reading the code |
| 9ad6619a | Rave log keep filters | `rave_hook` 25.0 to 14.34, `rave_bus` 44.1 to 28.93, `rave_room` 21.3 to 10.61 |

b13's are back-to-back pairs:

| Commit | Change | CPU-s, base to new (load) |
|---|---|---|
| 2a42f80f | `eclipse_dump` computes each key's `tostring` once | 3.77 to 3.10, repeated (10) |
| 2a42f80f | `prepared_parity_fixture.same` builds its path only on failure | `prepared_parity_events` 2.65 to 1.16, 2.55 to 1.12 (10) |
| 8024fdcf | `PathRate`'s per-sample path written out in one function | `flash_probe` native 8.12 to 6.21 (11 to 14), 11.21 to 8.21 (23 to 28); plain 30.57 to 23.17 (31 to 33), 30.10 to 21.75 (23 to 26) |
| a27d1952 | The rave mock's log makes a line's text only when read | `rave_bus` 33.21 to 22.68 (15 to 12), 28.22 to 22.97 (10 to 9); `rave_room` flat |
| 00359ce7 | `eclipse_dump` keeps each table's sorted keys | Native 3.57 to 1.72, 3.97 to 1.89 (19); plain 6.14 to 3.70, 5.81 to 3.69 (9) |
| 00359ce7 | `prepared_parity`'s oracles share each scene context's first `prepareData` | 7.97 to 4.60, 7.92 to 4.81 (12); 186 of 202 calls hit, 16 ran the real compile |
| 00359ce7 | `rave_show`'s sessions and adapters do the same | 18.53 to 13.47 (38 to 34), 17.84 to 13.74 (35 to 33); 1,650 of 2,291 calls hit |

`PathRate`'s pairs differ in load between base and new, so quote it as about a quarter. The `rave_bus`, `prepared_parity` and `rave_show` pairs are from implementers' logs that b13 read but didn't rerun.

Fixes with no speed claim, also in 2a42f80f and later:

- `run_compiler` reports a failed child's own error over an unparsable record, instead of a JSON parse error. The cause was confirmed with a fake runner; a real bad `HeadRange` generation wasn't run.
- `PathRate.instantRates`, `worldRates` and `RingPath.share` moved to `tests/show/rate_reference.luau`, since only tests called them. It holds its own copy of the rate math, so it's an independent reference. Assertion counts are unchanged (63 and 42).
- 2bf8b01e, round 1's minor: `which_suites`' numerics reminder had lost its commands when the README moved to `--plain`. Now pinned against the real README.

## Output and checks at landing

| Commit | Checks |
|---|---|
| 2a42f80f | Plain numerics changed only the manifest and Index's digest lines. `--check --plain`, `prepared_freshness` and the gate at exit 0. PROOFS SAME on plain and 56 of 56 focused suites just before main's last merge. `rave_golden` not run; this commit only moved unused functions |
| 8024fdcf | Plain numerics changed only those two files. PROOFS SAME on plain, GOLDEN SAME, 56 of 56 focused suites with the gate |
| a27d1952 | GOLDEN SAME, 12 of 12 focused suites with the gate |
| 2bf8b01e | 75 of 75 focused suites with the gate |
| 00359ce7 | Old and new `eclipse_dump` byte-identical on plain and native on one tree, since `eclipse_proofs.sh` runs the working tree's dump on both sides and can't see a dump change. 9 of 9 focused suites with the gate |

The full suite wasn't run on any b13 landing. Item 11 and 12's memo is test-only. It hits only on an exact deep match of the whole scene context, so each distinct context's first result comes from the real compile, and every comparison stays. Its purity rests on reading the Orbit and Tidal `prepareData` bodies and a grep of all 10 families and their `Show/` requires for random, clock and global use, not on reading every family. No test checks each mutating test in `rave_show` on its own against the memo.

The first version of b13's landing script pushed without testing the gate's exit status. The director stopped it before it pushed, the script was fixed to test each status, and no landing went through the flawed form.

## Tried and dropped

| Item | What | Why |
|---|---|---|
| 15 | `extract_numerics`' `json` builds its failure path only on failure | Numerics compile 24.83 and 22.48 against 24.46 and 23.15 (17): no gain |
| 14 | Parity compares frames live instead of copying first | `prepared_parity` about 5% (3.98 to 3.74, 3.89 to 3.70, load 9), repertoire within noise |
| 16 | The rave mock compiles each source once per process | About 1.4% of `rave_bus` instructions retired over 8 runs; CPU within noise |
| 8 | Finished fake worlds can be collected | About 1.1% of `rave_bus` instructions, by subtraction; CPU within noise. RSS too noisy to credit; a world's release wasn't confirmed in a real run |
| 17 | `KeyedRandom`'s exact constants | Flat, output identical |
| Lazy rate shares | Compute a table only on first read | 88 to 100% of computed tables are read |
| Memo in `client/Show` | A share memo in the runtime modules | Identical input keys are 8.7% in numerics and 9.6% in `flash_cap`; the director ruled out runtime state for it |
| `rave_show` adapter share | The calm test sharing the every-head test's adapter | About 9% of its `levelShares` at best, unmeasured; closed by the director. The memo above covers the same repeats |
| Route through `deps.numerics` | `rave_show` on published numerics | It would stop those tests exercising the real compile |

## Refused or closed by decision

- **Items 19 and 20, refused by the user** ("Allow neither"). Numerics generation keeps its room and cue planning (up to 25.9% of the child by profile, unmeasured), and `flash_cap` keeps its independent compile.
- **Item 2, closed by the director.** `Aim.footprintXZ` stays a call, with Aim the only owner of its formula. For the same reason 413bc694 was left out of 8024fdcf.
- **Item 18, closed by the director.** A memo for three Hanmadang track pairs with identical scene data would need a new production parameter (about 5% of the numerics child by profile, unmeasured).

## Left for a later pass: pushed, not landed

Nothing on these branches is on main, none of it has run through numerics, proofs or golden, and these branches sit on older mains. Every figure is partial.

**`origin/b13-r1b`** (5219a54e, base bb8fc74c): the per-sample show loops, seven commits.

| Commit | Item | Partial `flash_probe` native pairs against its parent, load 9 to 14 |
|---|---|---|
| ce9fc43e | 1, `worstSumShare` written out | 5.24 to 4.76, 5.62 to 4.73 |
| 37e02986 | 6, loop-invariant reads | 7.90 to 6.42, 5.55 to 4.98 |
| 2ea3987f | 3, `Orbit.prepare`'s sines and cosines | 4.53 to 4.43, 5.10 to 5.19: flat |
| 95c3620d | 4, the crown's direction and trig | 6.28 to 5.76, 6.06 to 5.23 |
| 4d196af6 | 7, a crown fixture's floor | Stopped before a pair finished |
| 6ee08482, 5219a54e | 5, the spiral | Not reached per commit |

The per-commit run was stopped part way, so these attribute only part of the branch. An earlier cumulative run gave 10.29 to 8.08 and 7.96 to 5.83 (1 and 6, load 30 to 34), 6.42 to 5.51 and 6.80 to 5.47 (3), 6.07 to 4.81 and 6.26 to 5.99 (4 and 7), 6.40 to 4.72 and 5.72 to 4.60 (5, load 22). It adds `RingPath.direction`, `worstShareAt`, `worstPairShare` and `PathRate.worstPairShare`. Output was identical on `flash_probe` only. Its four focused suites passed with item 17 still on the tree and weren't rerun at 5219a54e. Not measured: plain, a numerics compile, the `rave_*` suites. Item 3 looks droppable. The branch needs plain numerics, `--check --plain`, proofs and golden.

**`origin/b13-r1c`** (530883ee): items 16 and 8, dropped above, kept for anyone reading the numbers again. `rave_hook`, `rave_runner`, `rave_pure` and `djgear` weren't run on it.

**`origin/b13-r1d`** (62fb675a): item 14, dropped above. Its three commits below that landed as 00359ce7's range under new shas, so take only 62fb675a.

**`origin/b13-r1e`** (84528148): item 15, dropped above.

## Not tried from round 1

- **Item 9:** reading frame and writer from a rave log row's start instead of building its text to parse it back. No commit, no measurement. Reading says it mostly affects `rave_hook` and `rave_room`.
- **The reviewer's unproved suspicions**, outside its count: rig sources through `loadstring` may not native-compile, which would limit native's gain on the rave suites; every rig global read falls through `GLOBALS`; `specCue` may plan Hammer's poses twice; `Transitions.compile` and `HeadOnsets` are unread.

## Not measured

- `eclipse_proofs` as one run on plain, and `rave_golden` on the current form.
- A whole numerics generation with StyLua on current main, back to back. The compile alone was 22 to 25 CPU-s at load 17 before r1b, and 17.7 at load about 7 earlier.
- Any suite's final cost after all landings. The last native table, before 8024fdcf, a27d1952 and 00359ce7: `rave_bus` 37.5, `prepared_parity_repertoire` 23.5, `rave_hook` 20.6, `rave_show` 20.3, numerics child and parent 17.7, `rave_room` 15.3, `prepared_parity` 15.2, `flash_cap` 14.6, `flash_probe` 7.6, `eclipse_show` 5.6, `eclipse_dump` 3.8.
- `prepared_parity_repertoire` on the final tree. It has no `SceneMemo` of its own, so the memo doesn't reach it.
- `rave_hook` after a27d1952, and `flash_cap` after 8024fdcf.
