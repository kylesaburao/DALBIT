# Test audit, 2026-11-06

The question: "Are the tests overengineered and can wide portions be deleted?", from the complaint that a simple feature request takes about an hour.

This is a read-only audit. Nothing was changed, deleted or dispatched. What to do with it is the user's decision.

## The short answer

**Overengineered in a few places, yes. Wide portions can't be deleted usefully.** Cost and lines sit in different tests:

- **Most of the time is in very few suites.** The 20 costliest suites of about 450 use 76% of the CPU. The 65 costliest use 95%.
- **Most of the lines cost almost nothing to run.** 385 suites use under 5 CPU seconds each. They hold about 120,000 of the 170,000 lines and use 5% of the CPU. Deleting all of them would save 237 CPU seconds and remove the only offline cover for food, NPCs, player features, lifts and sky.
- **One suite sets how long a full run takes.** `seoul_plan_check.py` took 687 s of a 700 s run, and it does the same plan generation twice. Removing that repeat loses no check and should about halve a full run.
- **Safe deletion is small.** I can support about 2,500 lines (1.5%) and about 660 CPU seconds (about 15%) now. Sharing one Seoul plan build between tests is the only large saving left, and I couldn't measure it.
- **Deleting tests won't fix the hour on its own.** A small change no longer needs a full suite (`docs/DIRECTOR.md`, "Every change takes the shortest path"). Its suites take seconds and its gate 42 to 92 s. The hour must be mostly elsewhere. I didn't time a whole request, so that part is inference.
- **Writing tests may matter more than running them.** Since 11-03, small code commits changed more test lines (1,191) than code lines (882).
- **One suspicion wasn't borne out.** Tuning changes rarely force test edits with no behaviour change. Of 115 commits whose only code change was Kit, 2 had number-only test edits.

## How to read the numbers

- **Measured** means I read it from a log, a timer or git.
- **Judged** means it's my estimate, and it's marked each time.
- **CPU** is user plus system seconds. **Wall** is real elapsed time.
- **The base timing run** is `profile/suites_full`, from today at 13:43: 423 suites, 700 s wall, 4,167 CPU seconds in total. It ran while other builders were working.
- **I timed the 29 suites that run didn't cover** (`--only`, one pass, at load 20 to 50). Their wall times are inflated by that load, so those are marked `*`.
  - The CPU looks trustworthy: the rave parts add up to 522 CPU seconds here, against 529 for the single rave suite in the base run.
- **The combined total is 4,534 CPU seconds.** Main moved during the audit and added at least `seoul_swap.luau`, which is unmeasured.
- **Red in a log is weak evidence.**
  - I scanned 1,151 suite logs still on disk from 20 sessions.
  - A red line can be a caught bug, a half-finished edit or a machine problem, and I only sorted the top four by cause (below).
  - Older logs are gone, so a system nobody touched lately (food, for one) shows 0 by sampling, not by proof.
- **Commit messages rarely say a test caught something.** `git log --grep` found only 2. Session transcripts gave about a dozen plain catches, such as the no-twins check in `looks.luau`, the stricter geometry check on the cart canopy, and the uniqueness test on new names. That is anecdote, and no suite can be ranked by it.

## Where the cost is

The kind of test is my judgement, from reading about 30 files and scanning the rest.

| Group | Suites | Lines | CPU s | Share | Kind | Commits touching | Logs red |
|---|---|---:|---:|---:|---|---:|---:|
| `context/seoul_*` core (plan check, site, patch tools) | 17 | 7,143 | 1,040 | 22.9% | generated output, geometry | 81 | 60 |
| `context/seoul_towers*` | 19 | 5,151 | 721 | 15.9% | geometry on the real plan, negative cases | 92 | 144 |
| `context/seoul_roof*` | 8 | 1,619 | 525 | 11.6% | geometry on the real plan | 43 | 45 |
| `club/rave*` | 6 | 7,029 | 522 | 11.5% | mock render, old-commit comparison | 124 | 54 |
| `context/seoul_production*` | 13 | 3,823 | 440 | 9.7% | geometry, generated output | 56 | 20 |
| `gates` (of which the code-quality gate is 212) | 18 | 8,332 | 244 | 5.4% | static rules, joints, smoke build | 141 | 32 |
| `club/show` other (includes `flash_cap` 168) | 54 | 23,328 | 222 | 4.9% | pure logic, some golden traces | 177 | 36 |
| `club/show/prepared_*` | 6 | 1,738 | 152 | 3.3% | generated output parity | 23 | 6 |
| `club/show/eclipse_*` (includes `eclipse_proofs` 84) | 6 | 2,800 | 133 | 2.9% | real-track sweeps | 23 | 8 |
| `club/show/rave_show` | 2 | 1,075 | 126 | 2.8% | real-track sweep | 16 | 7 |
| `context/seoul_stadium*` | 11 | 2,738 | 125 | 2.8% | geometry | 44 | 5 |
| `context/seoul_below*` | 14 | 3,741 | 105 | 2.3% | geometry, layout | 56 | 2 |
| `club` other (includes `stadium_render`, 4,782 lines, 6 CPU s) | 62 | 24,931 | 54 | 1.2% | pure logic, mock render | 307 | 69 |
| `club/show/venue*` and `room*` | 22 | 8,287 | 54 | 1.2% | pure logic, wiring | 89 | 17 |
| food, NPC, player, lifts, sky, sound, streets, celeb, profile, bars and the rest | 193 | 68,372 | 72 | 1.6% | mostly pure logic | 1,106 | 18 |

Seoul is 65% of all CPU.

The costliest suites:

| CPU s | Wall s | Lines | Red logs | Suite |
|---:|---:|---:|---:|---|
| 812 | 687 | 123 | 46 | `context/tests/seoul_plan_check.py` |
| 409 | 369 | 298 | 16 | `context/tests/seoul_production_plan.py` |
| 225 | 317 | 243 | 14 | `context/tests/seoul_roof_test.py` |
| 212 | 92 | 1,182 | 32 | `gates/tests/code_quality_test.py` (user's only) |
| 169 | 366* | 276 | 2 | `club/tests/rave_hook` |
| 168 | 364* | 420 | 4 | `club/tests/show/flash_cap.luau` |
| 156 | 338* | 82 | 3 | `club/tests/rave_split` |
| 144 | 196 | 152 | 47 | `context/tests/seoul_towers_test.py` |
| 128 | 188 | 320 | 17 | `context/tests/seoul_towers_lobby_test.py` |
| 125 | 222 | 964 | 7 | `club/tests/show/rave_show.luau` |
| 117 | 226* | 1,063 | 3 | `club/tests/rave_bus` |
| 116 | 169 | 233 | 18 | `context/tests/seoul_towers_sky_test.py` |
| 105 | 193 | 632 | 3 | `context/tests/seoul_site_test.py` |
| 85 | 182 | 159 | 3 | `club/tests/show/prepared_parity_repertoire.luau` |
| 84 | 167* | 109 | 0 | `club/tests/show/eclipse_proofs.sh` |

Measured times for the steps around a change:

| Step | Wall |
|---|---|
| A pure Luau suite | under 0.1 s |
| A suite that loads Kit | about 3 to 5 s |
| Code-quality gate | 42 to 92 s |
| `generate_numerics.py` | 104 s |
| `seoul_plan.py` | 250 to 271 s |
| Full suite | 700 s |

## 1. Ranked table

The ranking is saved cost for the risk taken. "Lines" is what leaves the repo. "Basis" says whether the saving is measured or judged.

| # | Action | What | CPU s saved | Lines saved | Basis | Risk, in one sentence |
|---:|---|---|---:|---:|---|---|
| 1 | **Merge** | `seoul_plan_check.py` generates once instead of twice | about 370, plus about 340 s off the longest wall time | about 5 | CPU measured, wall judged | The `--check` command line itself is no longer run by a test. |
| 2 | **Delete** | `rave_split` | 156 | 86 | measured | ClubRig's writes are no longer compared with its 11-02 self on every full run, only against the base by `rave_golden.sh` when the session changes. |
| 3 | **Delete from the suite, keep the tool** | `eclipse_proofs.sh` with no ref | 84 | 0 | measured | A dump that stops finishing is found only when someone next runs the tool with a ref. |
| 4 | **Delete** | `laser_pin.luau` and `LaserPinMock.luau`, after moving the few cases only it holds | about 1 | about 1,500 | measured | Exact frame-by-frame laser writes are no longer pinned, so a change that keeps every rule but alters write order goes unseen. |
| 5 | **Delete** | Dead files: `seoul_ctx_stub.py`, `prepared_parity_measure.luau`, the empty `npc/tests/studio/npc/tests/.kitcheck/Kit.luau` | 0 | 289 | measured | Practically none: a past delivery review mentions the measure script, and the empty folder needs the Rojo folder check first. |
| 6 | **Delete** | `closing_pass.luau`, the Play script for closed phase 6b1 | 0 | 619 | measured | A rerun of that old Play pass would have to be rewritten. |
| 7 | **Shrink** | The "same on a second run" rebuilds in the Seoul tests | 46 measured for `seoul_towers_test`; about 46 more for lobby (judged); others unmeasured | about 10 | part measured | A random-order bug visible only within one process is missed, though the staleness check in a fresh process catches the stronger case. |
| 8 | **Merge** | One shared Seoul plan build per run, instead of each suite rebuilding | unmeasured; the suites involved total 1,686 (towers, roof, production) | small | judged | A test that edits shared tables could leak into another, so tests need copies; this is real work, not a deletion. |
| 9 | **Shrink** | `rave_hook` old-commit matrix: 13 runs, each run three ways | about 80 (judged) | about 20 | judged | Fewer combinations of reduce motion and staff cues get compared. **Needs the user's say-so: reduce motion.** |
| 10 | **Shrink** | `rave_bus` tests against old commits (`PREV`, `SPLIT`) | about 40 (judged) | about 100 | judged | The same drift risk as row 2, for the cones and room fields. |
| 11 | **Shrink** | `rave_show`, `eclipse_show`: fewer tracks in the "every logged track" sweeps | about 60 (judged) | about 0 | judged | A problem only one track's data triggers could get through. |
| 12 | **Shrink** | `stadium_render.luau`: split into a few files, drop checks that only repeat the renderer's sums | under 5 | 1,000 to 1,500 (judged) | judged | It's the only offline cover for `StadiumRig`, so cutting wrongly loses real logic. |
| 13 | **Delete later** | Replay tools from brief 47 (`seoul_graft_replay`, `seoul_fingerprint_replay`, `seoul_patch_delivery`), once it's delivered | 0 | 736 | measured | They'd need rewriting if those deliveries are ever replayed. |
| 14 | **Merge, low value** | 12 `*names.luau` tests into one walker | 0 | 400 to 600 (judged) | judged | Their cross-table agreement checks must each be carried over. |
| 15 | **Merge, not now** | One shared test helper instead of the `test()` and `eq()` copied in 316 files | 0 | 3,000 to 5,000 (judged) | judged | It touches 316 files for no speed gain and no catch gained. |
| - | **Keep** | The code-quality gate | - | - | - | User's only (section 2). |
| - | **Keep** | Food, NPC, player, lifts, sky, sound, streets, celeb, profile suites | about 60 in all (1.3%) | - | judged | Deleting them saves almost nothing and loses the only offline cover. |
| - | **Keep** | Seoul negative cases ("the checks catch a part in a shaft"), joints tests, `prepared_freshness`, `flash_cap` | - | - | judged | These hold rules or prove that a check can fail. |

**Totals, kept apart so they don't look bigger than they are:**

| | CPU s | Share of 4,534 | Lines | Share of 170,107 |
|---|---:|---:|---:|---:|
| Measured (rows 1 to 6, and the measured part of 7) | about 660 | about 15% | about 2,500 | 1.5% |
| Add my judged estimates (rows 7, 9, 10, 11) | about 225 more | about 20% in all | about 130 more | |
| Add row 12 | under 5 | | 1,000 to 1,500 more | about 2.3% in all |
| Row 8, the shared build | unmeasured | at most 37% more by the suites' own total; less in practice | | |

**Wall time:** after row 1 the next longest suite is 369 s, or 366 s for `rave_hook` under heavier load. So I judge a full run falls from about 12 minutes to about 6. Nothing else in the table shortens a full run until row 1 is done.

## What the red logs were

I sorted the four most-red suites by the message in each log. Much of it looks like unfinished work on a branch, not bugs stopped from reaching main.

| Suite | Red logs | What they were |
|---|---:|---|
| `seoul_towers_test.py` | 47 | 13 section-order errors, 13 crashes, 2 named assertions, 11 unsorted, 8 with no message |
| `seoul_plan_check.py` | 46 | 23 with only a "1 FAILED" tail, 8 crashes, 3 stale generated files, 4 other, 8 with no message |
| `stadium_render.luau` | 58 | 17 assertions (6 named, 11 tail only), 12 crashes, 3 over Luau's local-variable limit, 1 missing file, 4 other, 21 with no message |
| `code_quality_test.py` | 32 | 25 new files not yet in the baseline, 1 other, 6 with no message |

The sort is a rough pattern match. It shows these suites are run against work in progress all the time, but it doesn't show how many real bugs they stopped.

## What I checked by reading

**`seoul_plan_check.py` (row 1).**
- Line 66 runs `seoul_plan.py --check`, and line 76 calls `plan["generate"]` again.
- `seoul_plan.py`'s `main` is just `generate()` plus printing, so the first call yields nothing the second can't return.
- Measured: `--check` alone is 366 CPU seconds, and this suite is 812.

**`rave_split` (row 2).**
- It holds one test (`rave_split.luau:47`): today's ClubRig writes the same as ClubRig at commit d336b6bf, over 52 run pairs on a mock rig.
- The split it was proving finished on 11-02 or 11-03.
- Its recent edits are carve-outs: when the flash cap moved (item 61), the old commit had only one rate, so runs were forced to `opts.floorCap` (de22d4e0, bb22b7a7). Its 2 red hits with a message both read as that comparison failing. I didn't trace them further.
- `rave_golden.luau` dumps the same kind of write log, poses included, against any base, and the procedure already calls for it when the session changes.
- **Held alone:** nothing that's still a rule. Its one remaining role is catching drift on every full run instead of per change.

**`laser_pin` (row 4).**
- It was written to pin writes "before the move" (e6e16d2e), and the move landed the same day (0aad5eae).
- It did its job. Now it's a 1,192-line golden trace, and a bug fix had to change 47 of its lines (437a17e5).
- I searched for each of its case topics. `laser_aims.luau` covers `writeClub`, `writeRoom`, invalid rays, the largest unit, `LaserMinY`, colours and `clearColours`. `laser_system.luau` covers `handBack` and `handBackColours`.
- **Held alone:**
  - `LaserAims.clearLevels` (`laser_pin.luau:454`), called from `RigClub.luau:356`. No other test calls it.
  - "club rig without a Lasers model" (line 258), the fallback in `ClubRigLasers.luau:24`. I found no other test for it.
  - The `y` half of "x and y held to their limits" (line 393). `laser_aims.luau:354` only sends `x` beyond its limit.
- **Partly elsewhere:** "club raving writes nothing and forgets its fan" (line 263). `rave_room.luau:365-381` covers the hand-off back to ClubRig, but I didn't confirm it covers forgetting the fan.
- These small cases must move to `laser_aims.luau` before deletion. My search was by name and by reading those cases, so whoever does it should check once more.

**`eclipse_proofs.sh` (row 3).**
- With no ref, lines 50 to 56 only require each dump to exit 0 and end in `DONE`. `eclipse_dump.luau` says "It compares nothing itself".
- The same compile path runs in `eclipse_room.luau` ("compiling on every logged track") and `eclipse_show.luau`. `flash_cap.luau` checks accepted flashes on every track of both venues.
- **Held alone:** only that the two dump files still run.
- The form with a ref is a required step (`docs/detail-notes/45-precomputed-shows/README.md`, line 130). It must stay.

**The second-run rebuilds (row 7).**
- `seoul_towers_test.py:135` rebuilds the whole section just to compare counts. In a scratch script the first build took 50.1 CPU seconds and the second 46.5, so about a third of that suite.
- `seoul_plan_check` compares a new generation with the committed files in a fresh process, which is a stronger check for the same thing.

**`stadium_render.luau` (row 12).**
- It mixes real logic with checks that repeat the code. Real logic to keep: write only on a change, streaming a part out and back, beams stopping on the rig's steel, the ring-head cap.
- The weak checks restate the renderer's formula, for example at line 631: `spot1.Brightness - Kit.Light.ClubHead.Brightness * 0.5`, the same sum as `StadiumHeads.luau:383`. A mock can see that write, but the check only proves the sum was copied.
- It has 69 commits, and most are this file growing with each brief 46 item.
- Two commits only wrapped it to stay under Luau's local-variable limit, changing 6,654 lines.
- The user's rule sets the limit on what it proves: "A green suite says nothing about a look: mocks can't see one, and a floating laptop and an unseen floor pool both got through them" (`docs/BUILDER.md:30`). So this file should stay a logic test and not grow as a stand-in for looking.

**Tuning edits, checked against my own suspicion.**
- 115 commits changed only Kit as code. 29 of them also edited tests, mostly because a new field needed a new check. 2 had number-only test edits.
- Across all commits that touched Kit, 54 of 2,583 had number-only test lines (259 line pairs), most often in `edge.luau`, `life.luau`, `run.luau` and `kit.luau`.
- My scan for direct pins found 15 in 12 files. That's an undercount: `eq(D.Radius, 50, ...)` at `food.luau:1025` goes through an alias and the scan missed it.
- So value pinning exists but isn't a large cost. The new "Tests stay cheap" rule (`docs/BUILDER.md:32`) covers what's left.

## 2. What needs the user's say-so

**Only the user can change the code-quality gate.** `gates/tests/code_quality_test.py` (212 CPU seconds, 5%) isn't a candidate. That covers its thresholds, its file list, skipping it and its baseline (`CLAUDE.md`, "Gate tampering is forbidden"). Nothing in the table touches it.

These tests hold a rule the user stated. None is on my delete list. Leave them unless the user says otherwise:

| Rule | Tests |
|---|---|
| Screen and prompt text upper case | `gates/tests/prompt_text_test.py`, `gates/tests/screen_text_test.py` |
| Joints and no z-fighting (`docs/BUILDER.md:21-22`) | `gates/tests/joints_*`, the `*_joints_test.luau` files, `seoul_stadium_joints_test.py` |
| Flash cap, flash safety (`docs/DECISIONS.md:848`, brief 46 item 61) | `show/flash_cap.luau`, `show/flashguard.luau`. **Row 11 must not touch these.** |
| Reduce motion behaviour (touched by row 9) | `rave_hook` first test, `flash_cap` |
| No middle dot | `LookChecks.luau:211`, `clublights.luau:57`, `show/rig_families.luau:99`, `seoul_below_corridor_test.py:280` |
| The user's numbers and words | `tipsy.luau:66` ("keeps the user's numbers"), `food.luau:1025`, `seat_poses.luau:57`, `wheel.luau:291`, `early.luau:124`, `halo.luau:201` |
| Looks the user settled | `npc/tests/lookrules.luau:5` ("Upscale Nightlife"), `npc/tests/looks.luau:80-92`, `npc/tests/kit.luau:119` (roster size) |
| Food and profile answers | `hand_rules.luau:243,307`, `food_follow.luau:2`, `counter_seats.luau:2`, `places.luau:159`, `profile.luau:378-640`, `menulayout.luau:338`, `moon.luau:879` |
| No manual tests for the user | `second_diner.luau` (decision 9). That's why row 6 takes `closing_pass.luau` only. |

Other limits on a deletion:
- **Saved shows:** `CLAUDE.md` requires following the saved movement-data procedure for ECLIPSE and Hanmadang. Keep `prepared_freshness.py` and `eclipse_proofs.sh <ref>`. That page's timing rule for the proofs is the director's (2026-11-06). The README text on the suite form would need updating with row 3.
- **Pure modules:** `docs/ops/rules.md` says every new pure module ships with an offline test. That's guidance, but it counts against deleting pure-logic suites wholesale.
- **Rojo:** a vanishing folder crashes the serve. Run the check in `docs/ops/rojo.md` before any range removes a folder's last file (rows 5 and 13).

My grep only finds tests that say "the user" in words. Others may hold a user rule without saying so, particularly among the 208 test files that name a brief, an answer or an item. I checked the ones on the delete list; rows 9 to 12 need the same check first.

## 3. The five I'd do first

By saved cost per risk:

1. **`seoul_plan_check.py` generates once** (row 1). About 370 CPU seconds and about half a full run's wall time, with no check lost. It's the best item here by a long way, though it's a fix and not strictly a deletion.
2. **`eclipse_proofs.sh` out of the suite, the tool stays** (row 3). 84 CPU seconds, and it compares nothing in that form.
3. **`rave_split`** (row 2). 156 CPU seconds, and `rave_golden` does the same job better. It has already had to be edited around a feature.
4. **The dead files** (row 5), plus `closing_pass.luau` (row 6). 908 lines at essentially no risk, though with no speed gain.
5. **`laser_pin` and its mock** (row 4), moving the few cases only it holds first. About 1,500 lines, and the next laser change won't have to rewrite a golden trace.

Together: about 610 CPU seconds, about 2,500 lines and about half the full suite's wall time.

The largest further saving is the shared Seoul build (row 8). Measure it on one section first, because it's work rather than deletion.

## What I measured and what I judged

**Measured:**
- `python3 studio/gates/run_suites.py --list` gave 451 suites at the start.
- `git ls-files` gave 534 test files and 170,107 lines (423 Luau, 93 Python, 18 shell).
- The per-suite CPU and wall in the base timing run.
- I ran the 29 uncovered suites under the same timer (all 29 passed). `git status` stayed clean.
- A scratch script timed two towers section builds.
- `git log -p` on all 2,583 non-merge commits gave the churn and number-only counts.
- FAIL lines in 1,151 logs.

**Judged:** the kind of each group, every saving marked judged, the 6-minute full run, and which tests hold a user rule beyond the ones they name.

**Couldn't check:**
- **Where the hour goes.** I timed the test steps, not a whole request from start to finish.
- **How often a suite caught a real bug.** Commit messages rarely say, and only recent logs survive. Absence of evidence isn't evidence that a test is useless. That matters most for the cheap suites, which is one more reason they're on the keep list.
- **`rave_golden.sh` in use.** I read it but didn't run it, because a dump is about a gigabyte.
- **Row 8's saving,** without changing code.
- **`seoul_production_plan.py`.** After row 1 it sets the full run's length (409 CPU seconds, 369 s), so it's the next place to look. I read only its header and first tests, so it isn't in the table.

I didn't use Studio or change `HttpEnabled`. My working files are under `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/0ed8ea66-63e7-4fb8-bb59-50282fa4c7b1/scratchpad/` (`audit_*`, `profile/tm`) and may be gone later.
