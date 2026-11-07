# b11: show tool speed (brief 48)

Spec: `docs/prompts/48-tool-optimization.md`, "Show tools and tests" and "The review loop". b10 owns the Seoul plan side (`docs/builders/b10-tools.md`).

## Rules that bind this area

- Nothing new persisted to disk as a speedup; memoizing inside one process is fine.
- Output identical: `generate_numerics.py` then `--check` with no diff; `eclipse_proofs.sh <ref>` SAME and `rave_golden.sh <ref>` GOLDEN SAME where their code is touched.
- No check removed or weakened. Python stays on Apple's 3.9.6. One heavy job at a time through my own `one_at_a_time.py` copy.
- Talk to b5 before changing `flash_cap` or `FlashGate`.

## Landed

CPU-s are user + sys, one run each on a loaded machine; quote them as rough. A base run re-measured under contention gave 37.07, 69.04 and 31.85 for `rave_hook`, `rave_bus` and `rave_room`, against the 25.0, 44.1 and 21.3 below.

- 32108324: rave log filters keep each line's target. `rave_hook` 92.4 to 25.0, `rave_bus` 65.7 to 44.1, `rave_room` 37.1 to 21.3.
- f3332234: `flash_cap` compiles each track once, 90.1 to 49.9, peak RSS 61.5 to 366.9 MB, before native flags.
- 1b8f8b31, the combined candidate: rate shares (one compile of all 43 tracks 19.25 to 7.63 under `-O2 --codegen`); native flags (`rave_show` 105.4 to 49.3, `prepared_parity_repertoire` 81.2 to 43.0, `eclipse_show` 23.4 to 11.2, before the rate shares); numerics generation 91.0 to 55.6 with the StyLua batch, before the rate shares; the mirror clone (b10: 77.2 to 3.4 over 117 suites); `VenueHeadLimits`; the plain route; the streaming `rave_golden` (saves no measured CPU: 86.1 and 113.2 against 106.6; about 2.5 GB less temporary disk, by reading the code). b9's 45013591 and b8's a31768cf are in it. Full suite 463 of 463 on 91c5966d; gate and `--check --plain` on the landed tree. ECLIPSE PROOFS SAME on plain, GOLDEN SAME.
- 9ad6619a: rave log keep filters: `rave_hook` 25.0 to 14.34, `rave_bus` 44.1 to 28.93, `rave_room` 21.3 to 10.61. RSS 909 to 889, 1,372 to 1,410, 776 to 692 MB. GOLDEN SAME, 12 of 12 focused suites, gate included.

## The user's decision on native flags

Everyday suites run `-O2 --codegen`; each delivery's final numerics generation and `eclipse_proofs.sh` run on the plain interpreter. Native `%` differs from the VM's past 2^53, which is what `eclipse_dump`'s hash hit. Brief 48 records it.

## Not measured yet

`eclipse_proofs` as a whole, `prepared_*` other than `prepared_parity_repertoire`, the numerics child, `rave_golden` on the streaming form.

## In flight

Nothing of b11's is unlanded. Stale worktrees under `<scratchpad>/b11/` can go.

## Next

Re-profile; a share memo for a repeat compile of one track if the profile still justifies it; profile `eclipse_proofs`, the other `prepared_*` suites and the numerics child; then the review loop (a new `reviewer` each round, brief 48).

## Open

A bad `HeadRange` aborts a full generation with a JSON parse error instead of the range warning (`--check` shows the warning); the likely cause, unconfirmed, is the abort's text landing in a record in `run_compiler`. `PathRate.instantRates`, `worldRates` and `RingPath.share` have only test callers once `b11-rates` lands. Decide at the review loop. Each regeneration renames hash-named numerics modules, so the gate's baseline needs a `--rebaseline` with it. `rave.sh` keeps its own `-O2 --codegen`, outside the plain route, as the user's decision covers numerics and `eclipse_proofs` only.
