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

All worktrees are under `<scratchpad>/b11/`, proofs through `b11/one_at_a_time.py`, logs in `b11/<name>-scratch/`. An implementer's Monitor ending doesn't always wake it, so a builder resumes it with SendMessage when its `finished` notice comes.

Held on the director's word until the user has saved, then one combined regeneration (plain, `generate_numerics.py --plain`, then `--check --plain`), `--rebaseline` for renamed numerics modules, and `code_quality_test` on the candidate:
- `b11-rates` (`rates`), done at 6ed0475a. Leave its regenerated commits out when folding. One compile of all 43 tracks 19.25 to 7.63 CPU-s. Numerics SAME, ECLIPSE PROOFS SAME.
- `b11-tools` (`wt`), at 1ed0f907: mirror clone, flags, StyLua batch on one thread, the fold below 2^53, `--plain`, `luauMode` in the manifest, delivery docs. Proofs across the flag change SAME on native and plain, mutation DIFF. Bundle suites pending. Leave regenerated commits (c963cedd, d2f011ea, 1ed0f907) out when folding.
- `b11-headlimits` (`headlimits`), at db37260f: mutations 2a to 2d and suites pending, `headlimits-scratch/mutations.log`. Leave 3db4bb19 and db37260f out when folding. Numerics SAME apart from the digest line; condition 1 confirmed on the narrowed `which_suites.py` (21 suites, `venue_beams` among them).
- b9's `b9-46-fan`: the director passes its sha; it goes in the same regeneration.

Not held:
- `b11-golden` (`golden`), at 41502062: lands when `eclipse_proofs` and `which_suites` end; the builder runs `code_quality_test`. GOLDEN SAME and the mutation DIFF are done. It saves no measured CPU (two runs of the same dumps took 86.1 and 113.2 CPU-s against 106.6 on the old form); it saves about 2.5 GB of temporary disk, by reading the code.
- `b11-ravelog` (`ravelog`), uncommitted: keep filters and shared runs in the rave parts. So far `rave_room` 21.3 to 12.6, `rave_hook` 25.0 to 21.9, `rave_bus` 44.1 to 41.5 CPU-s. Still to do: ideas 3 to 5, equivalence check, mutation, `rave_golden.sh`.

## Next

Combined candidate, then re-profile; a share memo for a repeat compile of one track if the profile still justifies it; profile `eclipse_proofs`, the other `prepared_*` suites and the numerics child; then the review loop (a new `reviewer` each round, brief 48).

## Open

`PathRate.instantRates`, `worldRates` and `RingPath.share` have only test callers once `b11-rates` lands. Decide at the review loop. Each regeneration renames hash-named numerics modules, so the gate's baseline needs a `--rebaseline` with it. `rave.sh` keeps its own `-O2 --codegen`, outside the plain route, as the user's decision covers numerics and `eclipse_proofs` only.
