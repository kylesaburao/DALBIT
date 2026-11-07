# b11: show tool speed (brief 48)

Spec: `docs/prompts/48-tool-optimization.md`, "Show tools and tests" and "The review loop". b10 owns the Seoul plan side (`docs/builders/b10-tools.md`).

## Rules that bind this area

- Nothing new persisted to disk as a speedup; memoizing inside one process is fine.
- Output identical: `generate_numerics.py` then `--check` with no diff; `eclipse_proofs.sh <ref>` SAME and `rave_golden.sh <ref>` GOLDEN SAME where their code is touched.
- No check removed or weakened. Python stays on Apple's 3.9.6. One heavy job at a time through my own `one_at_a_time.py` copy.
- Talk to b5 before changing `flash_cap` or `FlashGate`.

## Landed

- 32108324 (commit 4e83fc87): rave log filters keep each line's target. `rave_hook` 92.4 to 25.0 CPU-s, `rave_bus` 65.7 to 44.1, `rave_room` 37.1 to 21.3 (one run each, loaded machine). GOLDEN SAME.
- f3332234: `flash_cap` compiles each track once, 90.1 to 49.9 CPU-s, peak RSS 61.5 to 366.9 MB. Both routes compared exactly on all 43 tracks. Also the gate baseline for 19 numerics modules main had renamed, by `--rebaseline`, at zero.

## Measured, not yet landed

- `b11-rates`, the rate shares: one compile of all 43 tracks 19.25 to 7.63 CPU-s under `-O2 --codegen`.
- `b11-tools`, native flags: `flash_cap` 116.2 to 56.3 CPU-s, `rave_show` 105.4 to 49.3, `prepared_parity_repertoire` 81.2 to 43.0, `eclipse_show` 23.4 to 11.2; numerics generation with the StyLua batch 91.0 to 55.6. Before `flash_cap`'s own fix.
- `luau --profile` shares, interpreter: `rave_show` 90% in `PathRate.levelShares`; `rave_hook` after the filter fix `fmt` 23.7% and `logWrite` 20.8% inclusive, `ClubRigHaze.step` 39%.

## The user's decision on native flags

Everyday suites run `-O2 --codegen`; each delivery's final numerics generation and `eclipse_proofs.sh` run on the plain interpreter. Native `%` differs from the VM's past 2^53, which is what `eclipse_dump`'s hash hit. Brief 48 records it.

## Not measured yet

`eclipse_proofs` as a whole, `prepared_*` other than `prepared_parity_repertoire`, the numerics child, `rave_golden` on the streaming form.

## In flight

All held on the director's word until the user has saved, one regeneration covering them:
- `b11-tools` (worktree `wt`): mirror clone, flags, StyLua batch on one thread, the dump's fold below 2^53, the plain route.
- `b11-headlimits`: `VenueHeadLimits`, approved on three conditions; condition 1 needs a recheck against b10's narrowed `which_suites.py`.
- `b11-rates`: proofs running.

Not held: `b11-golden`, b10's streaming comparison, under an implementer.

## Next

Re-profile after the group lands; the log-side costs in the rave suites; a share memo for a repeat compile of one track if the profile still justifies it; then the review loop.

## Open

`PathRate.instantRates`, `worldRates` and `RingPath.share` have only test callers once `b11-rates` lands. Decide at the review loop. Each regeneration renames hash-named numerics modules, so the gate's baseline needs a `--rebaseline` with it.
