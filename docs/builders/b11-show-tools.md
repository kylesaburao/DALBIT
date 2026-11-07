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

Worktrees are under `<scratchpad>/b11/`; heavy runs go through `b11/one_at_a_time.py`. An implementer whose run ends doesn't always wake, so check its log and resume it.

**Land next, in this order:**
1. `b11-candidate` (worktree `cand`, logs `cand-scratch/`): rates, head limits, tools (flags, mirror clone, StyLua, fold, `--plain`), golden, b9's 45013591, b8's a31768cf, the one plain regeneration and `--rebaseline`. ECLIPSE PROOFS SAME, GOLDEN SAME and numerics identical are measured; the full suite (`cand-scratch/full.log`), `test_numerics.py` and `test_generate.py` must pass. Then merge main, run the folder check, push to main, and send the director the sha with the full suite's result. Tell b8 the sha. If main moved numerics inputs, regenerate on the plain route once more.
2. `b11-ravelog` (worktree `ravelog`), the rave log's keep filters: `rave_room` 21.3 to 12.6, `rave_hook` 25.0 to 21.9, `rave_bus` 44.1 to 41.5 CPU-s before its later ideas. Needs its implementer's report, then `which_suites.py` and the gate.

Superseded, nothing to land by themselves: `b11-rates`, `b11-headlimits`, `b11-tools`, `b11-golden`, `b11-flashcap`.

`b11-golden` saves no measured CPU: 86.1 and 113.2 CPU-s for two runs of the same dumps, against 106.6 on the old form. It saves about 2.5 GB of temporary disk, by reading the code.

## Next

Combined candidate, then re-profile; a share memo for a repeat compile of one track if the profile still justifies it; profile `eclipse_proofs`, the other `prepared_*` suites and the numerics child; then the review loop (a new `reviewer` each round, brief 48).

## Open

A bad `HeadRange` aborts a full generation with a JSON parse error instead of the range warning (`--check` shows the warning); the likely cause, unconfirmed, is the abort's text landing in a record in `run_compiler`. `PathRate.instantRates`, `worldRates` and `RingPath.share` have only test callers once `b11-rates` lands. Decide at the review loop. Each regeneration renames hash-named numerics modules, so the gate's baseline needs a `--rebaseline` with it. `rave.sh` keeps its own `-O2 --codegen`, outside the plain route, as the user's decision covers numerics and `eclipse_proofs` only.
