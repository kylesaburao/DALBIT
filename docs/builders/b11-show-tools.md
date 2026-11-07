# b13 (after b11): show tool speed (brief 48)

Spec: `docs/prompts/48-tool-optimization.md`, "Show tools and tests" and "The review loop". b10 owns the Seoul plan side (`docs/builders/b10-tools.md`).

## Rules that bind this area

- Nothing new persisted to disk as a speedup; memoizing inside one process is fine. No memo in `client/Show` for now (the director, 2026-11-06: rave_show's gain is test-only and isn't worth runtime state); a test-side route if it's cheap.
- Output identical: `generate_numerics.py --plain` then `--check --plain` with no diff; `eclipse_proofs.sh --plain <ref>` SAME and `rave_golden.sh <ref>` GOLDEN SAME where their code is touched. `eclipse_proofs.sh` runs the working tree's dump files on both sides, so a change to a dump file is proved by running the old and new dump on one tree.
- No check removed or weakened. Python stays on Apple's 3.9.6. One heavy job at a time through b13's own `one_at_a_time.py` copy.
- Talk to b5 before changing `flash_cap` or `FlashGate`.
- A script that pushes tests every step's exit status, with no pipeline hiding one.

## Measuring

Compare base and new back to back without the profiler; the machine's load moves a single figure by up to half. `--profile` is for where the time goes, not how much: on native it adds about 70% user and 6x sys (`prepared_runtime_data`, 1 kHz) and skews samples towards calls from C, and on plain it inflates too. Plain profiles give the fairer split.

True native CPU-s at main 8f69fed7 and 4ce1c390, user + sys, no profiler, one run each at load 7 to 12:

| Suite | CPU-s |
|---|---|
| `rave_bus` | 37.5 |
| `prepared_parity_repertoire` | 23.5 |
| `rave_hook` | 20.6 |
| `rave_show` | 20.3 |
| numerics child and parent, no StyLua or write | 17.7 |
| `rave_room` | 15.3 |
| `prepared_parity` | 15.2 |
| `flash_cap` | 14.6 |
| `flash_probe` | 7.6 |
| `eclipse_show` | 5.6 |
| `eclipse_dump` | 3.8 |

## Landed

b11's CPU-s below are one run each on a loaded machine and quote as rough. A base run re-measured under contention gave 37.07, 69.04 and 31.85 for `rave_hook`, `rave_bus` and `rave_room`, against the 25.0, 44.1 and 21.3 below.

- 32108324: rave log filters keep each line's target. `rave_hook` 92.4 to 25.0, `rave_bus` 65.7 to 44.1, `rave_room` 37.1 to 21.3.
- f3332234: `flash_cap` compiles each track once, 90.1 to 49.9, peak RSS 61.5 to 366.9 MB, before native flags.
- 1b8f8b31, the combined candidate: rate shares (one compile of all 43 tracks 19.25 to 7.63 under `-O2 --codegen`); native flags (`rave_show` 105.4 to 49.3, `prepared_parity_repertoire` 81.2 to 43.0, `eclipse_show` 23.4 to 11.2, before the rate shares); numerics generation 91.0 to 55.6 with the StyLua batch, before the rate shares; the mirror clone (b10: 77.2 to 3.4 over 117 suites); `VenueHeadLimits`; the plain route; the streaming `rave_golden` (saves no measured CPU: 86.1 and 113.2 against 106.6; about 2.5 GB less temporary disk, by reading the code). b9's 45013591 and b8's a31768cf are in it. Full suite 463 of 463 on 91c5966d; gate and `--check --plain` on the landed tree. ECLIPSE PROOFS SAME on plain, GOLDEN SAME.
- 9ad6619a: rave log keep filters: `rave_hook` 25.0 to 14.34, `rave_bus` 44.1 to 28.93, `rave_room` 21.3 to 10.61. RSS 909 to 889, 1,372 to 1,410, 776 to 692 MB. GOLDEN SAME, 12 of 12 focused suites, gate included.
- 2a42f80f (b13), numerics on plain, `--check --plain`, `prepared_freshness` and the gate at exit 0, PROOFS SAME on plain and 56 of 56 focused suites on 955017c6 just before main's last merge; `rave_golden` and the full suite not run:
  - `eclipse_dump` computes each key's `tostring` once: 3.77 to 3.10 native, two pairs at load 10, output identical on native and plain.
  - `prepared_parity_fixture.same` builds its path only on failure: `prepared_parity_events` 2.60 to 1.14, two pairs at load 10, the only one of the three parity suites measured.
  - `run_compiler` reports a failed child's own error text over any unparsable record, confirmed with a fake runner; a real bad `HeadRange` generation wasn't run.
  - `instantRates`, `worldRates` and `RingPath.share` moved to `tests/show/rate_reference.luau`, an independent reference with its own copy of the rate math; assertions unchanged (63 and 42).

- 8024fdcf (b13), `PathRate`'s per-sample path: one call per sample, written out in `worstShare` with its operand order, and the cone asked only of a share above worst. `flash_probe` back to back: native 8.12 to 6.21 (load 11 to 14) and 11.21 to 8.21 (load 23 to 28); plain 30.57 to 23.17 (load 31 to 33) and 30.10 to 21.75 (load 23 to 26); output identical. Numerics changed only the manifest and Index's digest lines. PROOFS SAME on plain, GOLDEN SAME, 56 of 56 focused suites, gate included. The other compile suites and a whole plain generation weren't timed. Aim stays the only owner of its footprint formula (the director).

- a27d1952: the rave mock's log makes a line's text only when read. `rave_bus` about 25%, `rave_room` flat. GOLDEN SAME.
- 2bf8b01e: `which_suites`' numerics reminder prints the README's `--plain` commands.
- 00359ce7: `eclipse_dump` keeps each table's sorted keys (plain 6.14 to 3.70, 5.81 to 3.69); `prepared_parity` and `rave_show` share each scene context's first `prepareData`, test-only (7.97 to 4.60, 18.53 to 13.47). Old and new dump byte-identical on plain.
- d421565b (b2, brief 50 item 6): b13-r1b's per-sample show loops (items 1, 3 to 7), rebased on main as `b2-r1b-rebase`, numerics regenerated on plain (only the manifest and Index's digest lines changed). `--check --plain` exit 0, PROOFS SAME on plain and GOLDEN SAME against main fc83bc81, 59 of 59 focused suites with the gate. `flash_probe` back to back, base to new: native 5.07 to 3.90 (load 10.6 to 10.2), 4.97 to 4.05 (9.8 to 10.0); plain 12.97 to 10.60 (9.7 to 10.6), 13.82 to 13.56 (9.8 to 11.6). Numerics compile not measured (the timed `--check` counted only its parent process).


## Latest profile

Plain, main 8024fdcf, one run each, percentages only. Numerics: `levelShares` 65% inclusive, `PathRate.worstShare` 34% self, `Orbit.shareAt` 8%, `footprintXZ` 7%, `ShowCompile.forced` 44% inclusive. `prepared_parity_repertoire`: `levelShares` 54%, compare 39%, both inclusive.


## Ruled out

- Lazy rate shares: 88 to 100% of computed share tables are read.
- A share memo in `client/Show`: identical input keys are 8.7% in numerics and 9.6% in `flash_cap`; `rave_show`'s 49% is test-only.

## The user's decision on native flags

Everyday suites run `-O2 --codegen`; each delivery's final numerics generation and `eclipse_proofs.sh` run on the plain interpreter. Native `%` differs from the VM's past 2^53, which is what `eclipse_dump`'s hash hit. Brief 48 records it.

## Not measured yet

`eclipse_proofs` as a whole on plain, `rave_golden` on the streaming form, numerics generation with its StyLua step on current main.

## Left, not landed

The review loop ended after round 1 without a clean round, by the user's decision (`docs/reviews/2026-11-07-show-tool-speed.md`, which holds every figure and what wasn't measured). Nothing of b13's is running. b13-r1b landed as d421565b; `origin/b13-r1c`, `origin/b13-r1d` (only 62fb675a) and `origin/b13-r1e` hold dropped items. Item 9, a rave log row's frame and writer read without its text, wasn't tried.

## Open

Each regeneration can rename hash-named numerics modules; when it does, the gate's baseline needs a downward `--rebaseline` with it (2a42f80f's regeneration changed only the manifest and Index). `rave.sh` keeps its own `-O2 --codegen`, outside the plain route, as the user's decision covers numerics and `eclipse_proofs` only. `profile_prepare.py` line 168 also merges stderr into stdout; unassessed.
