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

## Answer check

Read at main fc83bc81 (b1, 2026-11-07, brief 50 item 5), from the code, not earlier reports. Live: read working in the code, naming what drives it; the sha is where it landed on main, and for `studio/build` or `studio/context` the delivery that took it to MOONLIGHT. A decision is live at the sha that enacted it. The last column is what a Play run still has to show (none where offline tests or the code read show it, or where it was seen in Play).

| Item | What | Status | Sha | How read working | Play |
|---|---|---|---|---|---|
| R1 | Structures stay computationally generated | live (decision) | 463be91b | Every Seoul fix speeds up generation or its checks; nothing replaces generation. | N |
| R2 | Nothing new persisted to disk as a speedup | live (decision) | 463be91b, 3e1346ce | Only in-process memos landed; 7a807fe0 reverted in 3e1346ce. | N |
| R3 | Measure, don't claim | live | 46622dc0, 1365b9ef | Both close-outs give measured pairs and a "Not measured" section. | N |
| R4 | Output stays identical | live | 2a42f80f, 8024fdcf, 0e0ca74d, 955017c6, 46622dc0 | Seoul real writes left git clean; numerics regenerated on plain with only manifest and digest lines changed; PROOFS SAME, GOLDEN SAME. | N |
| R5 | No check removed or weakened | live | a42382eb | The two weakening savings refused (the user: "Allow neither"). | N |
| R6 | One heavy job at a time | live (decision) | 463be91b | `one_at_a_time.py` bound in `b10-tools.md`; no full-suite timing. | N |
| R7 | Stay on Python 3.9.6 | live (decision) | 463be91b | No `.python-version` in the repo. | N |
| R8 | Order by measured cost | live | 3c7dead7, 7d768550, ce2581fa, b5a86b18 | Four groups landed in turn, each with a measured pair. | N |
| R9 | Small commits with focused suites and the gate | live | as R8, 00359ce7, a27d1952, 2bf8b01e | Each landing records `which_suites.py`'s counts and the gate. | N |
| S1 | `_depth` | live | 20ee992d (in 3c7dead7) | `seoul_stadium_checks.py:523`. | N |
| S2 | `_pair_overlap` | live | 16a00405, e3eedb0a (in 3c7dead7) | `seoul_stadium_checks.py:390`. | N |
| S3 | `_rounds` retests changed parts | live | 73d275c3, 3072c4d7 (in 3c7dead7) | `seoul_roof_ribs_resolve.py:128`, `PairSweep` (`seoul_stadium_checks.py:564`). | N |
| S4 | `_row_gap` bound | live | 078c5f04 (in 3c7dead7) | `seoul_roof_checks.py:477`. | N |
| S5 | Coverage and underside checks | live | e0cd42ca (in 7d768550) | `seoul_landscape_checks.py:130, 170`. | N |
| S6 | `seoul_memo` and repeated work | live in part; the rest dropped | 22e472a7, c856bbfa, 685a9e59 | Below layout built once per process for equal inputs (`seoul_below_layout.py:214`). `deepcopy`, `plate_openings` and `ramp`: dropped (the user: "just start focusing on closing up, further optimization pass can be done later if any exist"). | N |
| S7 | Towers checks | live in part; the rest dropped | 2d665884, 54703244 (in 7d768550) | `rule_hits` and the clearance grids. Lobby checks and the rest: dropped (the user: "Stop after this round"). | N |
| S8 | Roof deck fitting | live | 40fd8f25, 1522ecd1, 7c728236 | `seoul_roof_deck.py:660` `_fit`, `Shell.height`, `boundary_distance`. | N |
| S9 | A plan-only mode | dropped | | The user: "just start focusing on closing up, further optimization pass can be done later if any exist". | N |
| S10 | Compiled overlap batch | dropped | | The same words. | N |
| Show tools | b11's area | live in part; moved in part | see the close-out | Landed savings in `docs/reviews/2026-11-07-show-tool-speed.md`; `b13-r1b` (5219a54e) moved to brief 50 item 6; `b13-r1c` to `-r1e` dropped ("just start focusing on closing up ..."). | N |
| Native | Native everyday, plain at delivery | live | 2c211556, be8dd324, ec766ce1, a93d491a, 1b8f8b31 | `studio/gates/luau_bundle.py:46-49`, `studio/club/tests/rave.sh:27`, `eclipse_proofs.sh --plain`; the hash fold below 2^53 (`eclipse_dump.luau:31-34, 111`). | N |
| Python 3.15 | `.python-version` on 3.15 | none | | Not started; no owner in brief 50 (finding). | N |
| Review loop | Rounds until clean | dropped | | Ended early (the user: "Stop after this round"). | N |
| Close-out | Report in `docs/reviews/` | live | 46622dc0, 1365b9ef | Both reports exist; neither has one uncontended whole-plan before and after run (each says so). | N |
