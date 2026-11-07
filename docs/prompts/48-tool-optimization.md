# Brief 48: make the offline tools as cheap as they can be

The user, 2026-11-06: "everything right now is pretty much blocked on CPU contention, so you have to identify algorithmic improvements now", then "Optimize it as far as possible".

## Fixed rules, the user's

1. **Structures stay computationally generated** ("I need computationally generated structured").
2. **Nothing new is persisted to disk as a speedup** ("Don't persist anything to disk"). No result caches, stored layouts or saved dumps. Memoizing inside one process is fine. Files already tracked stay tracked.
3. **Measure, don't claim** ("You need to stop making claims before you understand what you're talking about"). A saving is a measured count from a real run, and each report says what wasn't measured.

## The director's rules for this work

4. **Output stays identical.** Seoul plan files are byte-identical on Python 3.9.6, comparing a real write run against the committed files, because `seoul_plan.py --check` doesn't compare them. Numerics: `generate_numerics.py`, then `--check`, with no diff. ECLIPSE: `eclipse_proofs.sh` SAME where its code is touched. A fix that can't stay identical stops and comes to the director.
5. **No check is removed or weakened.** A check may get cheaper, or move to a mode that doesn't run it on every call, as long as a delivery's final run still runs every check. Removing a check is the user's decision.
6. **The machine is the constraint.** One heavy job at a time per builder, through the `one_at_a_time.py` queue. No full-suite timing runs. Compare call counts first. Work from existing profiles and reading code where they answer the question.
7. **Stay on Python 3.9.6 until this batch of deliveries lands.** 3.15.2 changes 18 of the 28 Seoul plan files; that's its own item below.
8. **Order by measured cost.** Re-profile after each group, with forked children merged in, and take the next largest cost.
9. **Commits are small and land on their own**, with `which_suites.py`'s focused suites and the gate.

## The review loop (the user, 2026-11-06: "run a loop of code review until no major/minor issues are found, and no more optimizations are found")

Each builder, b10 and b11, repeats this for its own area once its listed work has landed:

1. Start a **new** read-only `reviewer` subagent each round, with no earlier round's conclusions. It reads the area's optimization commits and the area's hot code, using the latest profile.
2. It reports each finding as **major**, **minor** or **optimization**, with file:line and why. An optimization finding names the wasted work and how it would stay identical under rule 4. It runs no heavy job.
3. The builder fixes every major and minor issue and tries every optimization, one small commit each. An optimization that can't keep rule 4 or rule 5 goes to the director for the user's decision, with what it would save. It doesn't count as open once it's there.
4. The loop ends only when a whole new round finds no major issue, no minor issue and no optimization. The builder reports that round's reviewer and what it covered.

A style nit that changes nothing isn't a minor issue. A reviewer's suspicion it can't support with file:line goes to the builder to check, not into the count.

**The loop ends early (the user, 2026-11-07, the rec: "Stop after this round").** This replaces "until a whole new round finds nothing" above. Each area lands its current round's bug fixes and the savings that measure well, then the brief closes. Smaller savings wait until after delivery. No new review round starts.

**Two savings that weaken a check are refused (the user, 2026-11-07, the rec: "Allow neither").** Numerics generation keeps its room and cue planning, and `flash_cap` keeps its independent compile.

**Closing up (the user, 2026-11-07: "just start focusing on closing up, further optimization pass can be done later if any exist").** The show tools' remaining candidates stay on unmerged branches for a later pass.

## Seoul plan (b10)

From the merged profile of 2026-11-06 17:46; seconds are profiler ceilings and overlap. Stage 1 generation is about a third of its CPU; stage 2, the sections' checks and client tables in forked jobs, is about two-thirds.

1. `_depth` (2.29M calls, 92 s): build cross axes only if no face normal separates; project less per axis.
2. `_pair_overlap`/`_overlap` (71.8M `_overlap` calls, 55 s): compare only faces in one plane.
3. `seoul_roof_ribs_resolve._rounds` (49 to 59 s): after round one, retest only changed parts.
4. `_row_gap` (7,663 calls, 70 s): skip outlines whose box is already farther than the best gap.
5. Landscape coverage and underside checks (`check_coverage` 45 s, `check_underside` 24 s): box rejection first, stop at the first polygon within `tol`, no full distance when only "within tol" is asked.
6. `seoul_memo`'s `deepcopy` and repeated in-run work: Below `layout` ran 10 times (64 s), `plate_openings` 5, `ramp` 3. Find out whether inputs repeat, and if so compute once in the process.
7. Towers' checks (205 s): `rule_hits` (55 s), lobby checks (71 s), and the rest, unread.
8. Roof deck fitting: `_strays`/`_fit` (16,892 and 8,276 calls), `height` (2.6M calls), `boundary_distance` (3M calls).
9. A plan-only mode: tools and suites that need rows and not the checks ask for rows alone. Every delivery's final run still runs every check.
10. Batch the overlap geometry into compiled code, only after the algorithmic fixes, re-measured, and only if it stays byte-identical. Called per function from Python, Rust gained only about 2x; the whole overlap check has to move as one piece.

## Show tools and tests (b11)

Not yet analysed. In the audit: `rave_hook` 169 CPU-s, `flash_cap` 168, `rave_split` 156, `rave_show` 126, `eclipse_proofs` 84, `prepared_*` 152; `rave_golden` at about 1.27 GB per dump, and numerics generation. Find what each actually computes, then apply the same rules.

### Native compile mode (the user's decision, 2026-11-06: "Native, plain at delivery")

`--codegen` rounds `%` differently from the VM above 2^53, which changed `eclipse_dump`'s hash; all 9,647,120 show outputs on the 5 affected tracks were byte-identical. Everyday suites run `-O2 --codegen`. The dump's hash fold stays below 2^53. Each delivery's final numerics generation and `eclipse_proofs.sh` run on the plain interpreter, so a difference is caught before anything ships.

## Python 3.15 (director, after this batch lands)

The user asked for a repo `.python-version` on 3.15. It stays out until the Seoul plan change is understood. Find the decision that flips, one variable at a time (`numpy` version, Python version); if it's a borderline fit, make it stop depending on the last digit; then add the file and rebuild once if geometry truly changes.

## Close-out

Before and after: Seoul plan calls and CPU from one uncontended run; which fixes landed; each review round's counts and the clean final round; anything sent to the user's decision. Report in `docs/reviews/`.
