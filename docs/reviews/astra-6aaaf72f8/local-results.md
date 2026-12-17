# MOONLIGHT implementation and offline verification

Base `6aaaf72f87c2ad6550379044e638bc0c1d37036b`. The reviewed checkout's tracked diff and non-review untracked contents reproduced both SHA-256 values in the local intake verification. Local worktrees beside DALBIT isolate edits by owner. The combined branch `astra-review-6aaaf72f8` is in `../k-bbq-roblox-astra-integration` relative to the repository root. I pushed commits to the review branch. No main landing, release, live access or account change. Commit `4e9a798d0` includes the 22 requested Codex paths.

The director verified the turn_context model and effort in the local session records for the director, builder, all eight implementers and the independent reviewer. Each recorded gpt-6.3-astra and medium. The builder's eight spawn records also show explicit model, effort and fork_turns none.

## Outcome

Of 107 findings, 97 have implemented changes and offline evidence, four have restricted portions (72, 81, 91, 103), two are blocked by gate protection (66, 99), and four require whole-tool migrations (78, 79, 93, 97). These counts describe individual findings. They do not certify the branch for release. The independent reviewer inspected the code and ran separate Luau and synthetic challenges. Rust execution evidence comes from the implementers and my combined check.

The implementation revision is `eceb50419`, 21 commits after the intake revision. The original checkout retains its working edits and untracked material. New test results supersede earlier observations in the independent report.

## Combined Rust check failed

I ran `./check.sh` in tools/rs on the implementation revision. It selected 36 packages. Formatting and Clippy passed. Cargo recorded 1,870 passed, 20 ignored and one failure before stopping with exit 101. The failing test was `whichsuites/tests/retired_suites_test.rs::no_retired_seoul_suite_is_in_the_tree`. It detected `studio/context/tests/seoul_head_limits_test.py`, already tracked at intake from `1b9bf87ee`. I left the frozen file and the check unchanged.

I ran the remaining three whichsuites test programs with `cargo test -p whichsuites --no-fail-fast --test which_suites_test --test whole_repo_read_test --test wrapper_tree_test` and the selected library documentation tests with `cargo test --doc --no-fail-fast` under `bin/mhold slots check`. Those added 31 passes. The combined result remains **1,901 passed, 1 failed, 20 ignored**.

## Director checks

- In the integration checkout I used `tools/rs/bin/which_suites --files` with the changed studio paths and ran the selected suites with `tools/rs/bin/run_suites --cache` and one `--only` per suite. I excluded the retired `context/tests/seoul_head_limits_test.py` per the binding rules. The first run passed 466 with zero failures and zero cached. The follow-up for arrivals, booking and meal adapters plus prepared freshness passed 41 with zero failures and zero cached. The union contains 468 distinct suites. I also ran `luau studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau` and `luau studio/sound/tests/room_tween.luau`, one passing check each. Bars runs through its shell suite. The stadium world and tool stage are fixtures used by their callers.
- I ran `tools/rs/bin/code_quality --check-new` against the intake base. The last three lines were

```text
NEW studio/sound/client/RoomTween.luau: strict, every count 0
totals: 1942 of 2005 files strict, 130 literal accesses, 48 analyze diagnostics, 0 too-complex files, 0 selene errors, 60 selene warnings, 417 stylua hunks, 183 any casts
ALL PASS
```

- The gate compares against the base. Existing diagnostics remain. Implementers ran the sourcemap, luau-lsp, Selene and StyLua checks by area. They reported existing diagnostics in the food, settings and shared dependency paths. Payments initially failed in isolation because the new profile callbacks were absent. The combined profile run and my integrated gate passed. The two later files under tests are outside runtime gate scope.
- I checked `git diff --check 6aaaf72f8 HEAD` and the protected file list. No gate implementation, wrapper, baseline, frozen Python source or generated plan page was changed.

- The tools implementer ran `generate --first --plain` and `check --first --plain` on a disposable copy, first without outputs and then with outputs present. I checked the parity log. The three StadiumBigRoomHouseD modules totaled 677,665 bytes in each run and the manifests matched. This covers one track.
- Ran `python3 -B render_plan.py <scratch>/plan.svg` and `python3 -B export_luau.py <scratch>/Plan.luau` from plans. Both cmp checks against tracked outputs passed. All 2,916 column pairs cleared the minimum. All 151 main and 183 lower targets were reachable.
- Separate unranked PlayKitWalkProbe concern. Ran Luau with extracted lines 145–193, real NpcPlan and PlayKitWalkRules, no stand candidate, and injected paths retaining readable NoPath. Both a completed search and an exception produced two compute attempts, ran true, shut FAIL and held true. The engine's actual post-exception status remains unknown.

## Evidence for the gate maintainer

- ID 66. In tools/rs/gate/src, store.rs 294–304 retains the key for source A. lint/mod.rs 69–87 runs tools on the live path and store.rs 309–314 publishes under that key. A clean B read between hashing A and restoring A could certify A. This is a source trace. No live cache experiment. Bind measurements to immutable inputs and challenge edits during lint and analysis before accepting a warm hit.
- ID 99. Graph discovery and hashing read separately at deps/graph.rs 91 and 127. Lint hashing reads via keys.rs 64 and token counting via run.rs 164. Applying scope.rs exclusions to tracked files and excluding links reproduced 1,984 regular sources totaling 64,802,905 bytes. Four reads across two identical trees imply 15,872 logical reads totaling 518,423,240 bytes. This excludes operating system buffering. Reusing immutable bytes within one measurement would address this under separate gate authority.
- Protected code, wrappers, thresholds, exceptions and stored results must remain intact. This report records the evidence for the maintainer. No direct message was sent.

## Findings

Intake references refer to the original local review files. See [independent verification](independent-verification.md) for the reviewer’s tests, source inspections and follow-ups. Dispositions below refer to local implementation only.

| ID | Severity | Finding | Disposition | Intake |
|---|---|---|---|---|
| 1 | High | Failed profile reads can replace saved goals, milestones and flight history | Verified offline. Reviewer reran 29 Profile API and 41 GoalsRun checks including recovery and session-only behavior. Venue lookup used a stand-in. | profile §1 · savecheck §1 |
| 2 | High | A MOON gift can charge without delivery or refund after delivery | Verified with fake storage only. The reviewer reproduced both competing outcomes. New payments require compatible writers and a storage budget before activation. | payments §1 · savecheck §2 |
| 3 | High | Nine work goals and the terrace meal lose the qualifiers needed for credit | Verified offline. Reviewer reran 29 Profile API and 41 GoalsRun checks including recovery and session-only behavior. Venue lookup used a stand-in. | profile §2 |
| 4 | High | Matching a second plate can strand a lower-floor order until shift cleanup | Verified offline. Reviewer reran 19 JobPress checks including timeout, cancellation, clock-out and NPC cover. | staff §1 · kitchen §1 |
| 5 | High | Finishing a jog scrub can suppress subsequent continuous DJ controls | Verified offline. Mix implementer reports 33 selected suites passing, including input, waveform and preview tests. | hud §1 |
| 6 | High | Listeners start future transport states early and seek backwards | Verified offline. Audio implementer reports 149 direct checks, LSP, Selene and StyLua passing. | shows §1 · playback §1 |
| 7 | High | One piece counts repeatedly toward CHEF, perfect pieces or grate dirt | Verified offline after review found a missed seated path. The reviewer reran all six credit checks after the fix. | grill §1 |
| 8 | Medium | Pilot reports can earn unverified flight or landing credit | Verified offline. 10 selected suites passed per food implementer. Live network and physics unverified. | transit §1 · world §1 |
| 9 | Medium | Accepted progress expires when the pilot exits | Verified offline. 10 selected suites passed per food implementer. Live network and physics unverified. | transit §2 |
| 10 | Medium | A delayed SKIP can move the replacement character | Verified offline. 10 selected suites passed per food implementer. Live network and physics unverified. | transit §3 · world §2 |
| 11 | Medium | A passenger can board a locked car after dismissal | Verified offline. 10 selected suites passed per food implementer. Live network and physics unverified. | transit §4 |
| 12 | Medium | UMBRA discovery is lost before goal selection | Verified offline. Reviewer reran 29 Profile API and 41 GoalsRun checks including recovery and session-only behavior. Venue lookup used a stand-in. | profile §3 · savecheck §4 |
| 13 | Medium | Cancelled gifts count toward purchase goals | Verified with fake storage only. The reviewer reproduced both competing outcomes. New payments require compatible writers and a storage budget before activation. | savecheck §3 |
| 14 | Medium | A cancelled gift can redirect a self-purchase when products are enabled | Verified with fake storage only. The reviewer reproduced both competing outcomes. New payments require compatible writers and a storage budget before activation. | payments §2 |
| 15 | Medium | A retried pack receipt can pay two profiles when products are enabled | Verified with fake storage only. The reviewer reproduced both competing outcomes. New payments require compatible writers and a storage budget before activation. | payments §3 |
| 16 | Medium | Registering sky late drops the queue’s drone completion listener | Verified offline. Profile implementer reports passing Profile API 28, GoalsRun 41, moments 14, sky moments 12, hooks 7, roles 9 and saves 5. | visits §1 |
| 17 | Medium | Failed paid shows cannot retry on same-server rejoin | Verified offline. Profile implementer reports passing Profile API 28, GoalsRun 41, moments 14, sky moments 12, hooks 7, roles 9 and saves 5. | visits §2 |
| 18 | Medium | Recovery of profile data misses owed shows | Verified offline. Profile implementer reports passing Profile API 28, GoalsRun 41, moments 14, sky moments 12, hooks 7, roles 9 and saves 5. | visits §3 |
| 19 | Medium | Leaving during a failed save loses settings | Verified offline. Mix implementer reports 33 selected passing with preexisting settings diagnostics. Touch behavior awaits Play. | client §1 |
| 20 | Medium | Opening PHOTO over Settings on touch can leave Jump and RUN disabled | Verified offline. Mix implementer reports 33 selected passing with preexisting settings diagnostics. Touch behavior awaits Play. | client §2 |
| 21 | Medium | A delayed staff job can clear the next diner’s food | Verified offline. Food implementer reports 54 selected suites passing, 11 Selene warnings and LSP diagnostics. | food §1 |
| 22 | Medium | An unfinished drink goes missing from the diner’s order count | Verified offline. Food implementer reports 54 selected suites passing, 11 Selene warnings and LSP diagnostics. | food §2 |
| 23 | Medium | A pour can reverse a tablemate’s sip | Verified offline. Food implementer reports 54 selected suites passing, 11 Selene warnings and LSP diagnostics. | grill §2 |
| 24 | Medium | Onlookers see the old arm after handedness changes | Verified offline. Food implementer reports 54 selected suites passing, 11 Selene warnings and LSP diagnostics. | grill §3 |
| 25 | Medium | Releasing a room can free a surviving party’s table | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | npc §1 |
| 26 | Medium | Two accepted invitations point to one chair | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | npc §2 · seatcheck §1 |
| 27 | Medium | A departing guest’s undelivered order escapes the table cap | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | seatcheck §2 |
| 28 | Medium | A host earns credit for an empty request | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | seatcheck §3 |
| 29 | Medium | A bartender can earn credit after the guest leaves | Verified offline. Work implementer reports JobPress 15, Celeb 27, Front 22 and lifetime 2 passing. | staff §2 |
| 30 | Medium | Releasing a gamepad axis can strand the last update | Verified offline. Mix implementer reports 33 selected suites passing, including input, waveform and preview tests. | hud §2 |
| 31 | Medium | CUE release can target a different deck after focus moves | Verified offline. Mix implementer reports 33 selected suites passing, including input, waveform and preview tests. | hud §3 |
| 32 | Medium | A pending handback can play a song excluded by event mode | Verified offline. Audio implementer reports 149 direct checks, LSP, Selene and StyLua passing. | shows §2 |
| 33 | Medium | An incoming song clock drives the previous DJ animation | Verified offline. NPC tests improved from 29 pass and 2 fail to 31 pass per audio implementer. | atelier §1 |
| 34 | Medium | A pending dance switch can undo JOIN | Verified offline. Mix implementer reports direct tests passing. | social §1 |
| 35 | Medium | A stale CHEERS response can consume the next request | Verified offline. Mix implementer reports direct tests passing. | social §2 · atelier §2 |
| 36 | Medium | Cancelled arrivals accumulate while the lift remains visible | Verified offline. Review caught a stale arrival loop after shutdown. Stop and restart challenges and 18 venuecrowd tests now pass. | crowd §1 |
| 37 | Medium | A superseded staff walk can teleport the worker to an old post | Verified offline. Review caught a stale arrival loop after shutdown. Stop and restart challenges and 18 venuecrowd tests now pass. | crowd §2 |
| 38 | Medium | Two returning casts can fill the same slots | Verified offline. Review caught a stale arrival loop after shutdown. Stop and restart challenges and 18 venuecrowd tests now pass. | crowd §3 |
| 39 | Medium | An extra can walk onto an occupied spot | Verified offline. Review caught a stale arrival loop after shutdown. Stop and restart challenges and 18 venuecrowd tests now pass. | crowd §4 |
| 40 | Medium | Haze easing ignores skipped time | Verified offline. Food reports 48 selected passing and final gate passing. | sky §1 |
| 41 | Medium | A distant simulated car can remain parked beside a listener | Verified offline. Food reports 48 selected passing and final gate passing. | sky §2 |
| 42 | Medium | An earlier banner reply clears a later submission | Verified offline. Mix implementer reports direct tests passing. | sky §3 |
| 43 | Medium | An upstairs player can keep the downstairs ECLIPSE door open | Verified offline. Food reports 48 selected passing and final gate passing. | layout §1 · build §3 |
| 44 | Low | Listeners joining during preload miss the upcoming asset | Verified offline. Audio implementer reports 149 direct checks, LSP, Selene and StyLua passing. | shows §3 |
| 45 | Medium | Street audio rebuilds car motion tables solely for indexing | Verified offline. Food reports 48 selected passing and final gate passing. | context §2 · sky §4 |
| 46 | Medium | Baseline head aiming allocates temporary records per active frame | Verified offline. Audio reports aim 11, scenes 14, baselinerate 17 and stadium harness 3 passing. No live measurement. | motion §1 |
| 47 | Medium | Hidden DJ waveforms keep drawing | Verified offline. Mix implementer reports 33 selected suites passing, including input, waveform and preview tests. | hud §4 |
| 48 | Medium | A hidden MOON preview keeps moving | Verified offline. Mix implementer reports 33 selected suites passing, including input, waveform and preview tests. | hud §5 |
| 49 | Medium | Invalid WORK verbs accumulate server-lifetime warning keys | Verified offline. Work implementer reports JobPress 15, Celeb 27, Front 22 and lifetime 2 passing. | staff §3 |
| 50 | Medium | Visitor cooldowns retain departed players | Verified offline. Work implementer reports JobPress 15, Celeb 27, Front 22 and lifetime 2 passing. | visits §4 |
| 51 | Medium | Unloaded DJ one-shots can accumulate | Verified offline. NPC tests improved from 29 pass and 2 fail to 31 pass per audio implementer. | atelier §3 |
| 52 | Low | Haze and DJ callbacks survive stadium distance culling | Verified offline. Audio reports aim 11, scenes 14, baselinerate 17 and stadium harness 3 passing. No live measurement. | motion §2 |
| 53 | Low | Booking passes recompute room membership | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | npc §3 |
| 54 | Low | Per-table totals rescan kitchen tickets by player | Verified offline. Work implementer reports 39 hostdesk checks and order tally passing, 272 selected suites and gate passing. | food §3 · seatcheck §4 |
| 55 | Low | First load publishes the same goals twice | Verified offline. Reviewer reran 29 Profile API and 41 GoalsRun checks including recovery and session-only behavior. Venue lookup used a stand-in. | profile §4 |
| 56 | Low | Each arriving work prop part rebuilds the aim index | Verified offline. Work implementer reports JobPress 15, Celeb 27, Front 22 and lifetime 2 passing. | client §3 |
| 57 | Low | Wrap records retain connection handles across joins | Verified offline. Food implementer reports 54 selected suites passing, 11 Selene warnings and LSP diagnostics. | grill §4 |
| 58 | Low | Three client consumers rescan the Building | Verified offline. Mix implementer reports direct tests passing. | social §3 |
| 59 | Low | Idle lift publication recreates tables each heartbeat | Verified offline. Food reports 25 suites and direct dispatch_stops and liftframe checks passing. | world §3 |
| 60 | Low | Idle lift rescue repeats shaft and floor transforms | Verified offline. Food reports 25 suites and direct dispatch_stops and liftframe checks passing. | transit §5 |
| 61 | Low | Unchanged music levels still create tweens | Verified offline. Audio reports direct RoomTween regression and per-file checks passing. | build §4 |
| 62 | Low | Rain replans repeat mask lookups in one cell | Verified offline. Food reports 48 selected passing and final gate passing. | sky §5 |
| 63 | Low | Starting an idle moment broadcasts an intermediate queue | Verified offline. Profile implementer reports passing Profile API 28, GoalsRun 41, moments 14, sky moments 12, hooks 7, roles 9 and saves 5. | visits §5 |
| 64 | Medium | Mixed external inputs can skip Rust readers and print PASS | Verified offline. Mixed readers, Git errors, wrapper and queued source fixtures passed targeted checks. Existing retired_suites_test fails on frozen seoul_head_limits_test.py. | compiler §1 |
| 65 | Medium | Suites can publish results under a different source fingerprint | Verified offline. Private suite inputs now also determine commit attribution. Eight cache tests passed including restore during a queued run. | gates §1 · pipeline §2 |
| 66 | Medium | Lint results can be cached against earlier source bytes | Blocked. Protected gate. See diagnostic ordering above. | compiler §2 |
| 67 | Medium | Failed Git enumeration can empty the suite requirement | Verified offline. Mixed readers, Git errors, wrapper and queued source fixtures passed targeted checks. Existing retired_suites_test fails on frozen seoul_head_limits_test.py. | gates §2 |
| 68 | Medium | Prebuilt sharing ignores a Git error in its ignored-input check | Verified offline. Mixed readers, Git errors, wrapper and queued source fixtures passed targeted checks. Existing retired_suites_test fails on frozen seoul_head_limits_test.py. | compiler §3 |
| 69 | Medium | A clean rebase can invalidate the Rojo folder clearance | Verified offline. Delivery implementer reports 7 simulations, 25 msizes and 6 Luau checks, 8 suites and gate passing. | jobs §1 · pipeline §1 |
| 70 | Medium | An existing serve masks a dead auto-pull | Verified offline. Delivery implementer reports 7 simulations, 25 msizes and 6 Luau checks, 8 suites and gate passing. | jobs §2 |
| 71 | Medium | A failed checkout can report a successful move | Verified offline. Delivery implementer reports 7 simulations, 25 msizes and 6 Luau checks, 8 suites and gate passing. | jobs §3 · pipeline §3 |
| 72 | Medium | Checkout names containing plus signs can share wrapper targets | Partial. Permitted wrappers integrated. Protected code_quality target naming remains blocked. | jobs §4 |
| 73 | Medium | Status write failure can strand a worktree | Verified offline. Delivery reports 28 mjob tests and 16 wrapper fixtures passing. | jobs §5 |
| 74 | Medium | A missing folder can pass focused size checks | Verified offline. Delivery implementer reports 7 simulations, 25 msizes and 6 Luau checks, 8 suites and gate passing. | clockwork §1 |
| 75 | Medium | A torn journal can swallow an acknowledged event | Verified offline. Delivery reports 37 mcheck tests and Clippy passing. | clockwork §2 |
| 76 | Medium | A competing flush can strand a check-in | Verified offline. Delivery reports 37 mcheck tests and Clippy passing. | clockwork §3 |
| 77 | Medium | A suggested size command rejects its own arguments | Verified offline. Delivery implementer reports 7 simulations, 25 msizes and 6 Luau checks, 8 suites and gate passing. | clockwork §4 |
| 78 | Medium | The checkout guard misses a main checkout move | Deferred. The frozen checkout guard omits main resets from MAIN_GIT. Requires whole-hook migration and sanctioned operation fixtures. | ops §1 |
| 79 | Medium | Malformed events can block dashboard recovery | Deferred. Frozen dashboard events.py looks up an untyped kind, journal.py catches only Malformed. Requires dashboard migration with replay across writers. | ops §2 |
| 80 | Medium | Show generation can certify inputs it never compiled | Verified on one track. Clean and repeat generation matched in three modules and the manifest. The reviewer checked drift rejection and retained backups. Full catalogue parity unverified. | geo §1 · playback §2 |
| 81 | Medium | Walkability failure can exit successfully | Partial. Rust rejects failed walks before export. Active Python remains frozen. Clean layout checks and byte parity passed. | geo §2 |
| 82 | Medium | A parameter-only Kit helper edit can reuse stale tower data | Verified offline. Delivery reports 21 tests across plan, kit and planar and clean Clippy. | geometry §1 |
| 83 | Medium | Whole-root fallback can leave the sky mask without a stamp | Verified offline. Includes writer procedure and offline regression fixtures. No live swap or geometry inspection. | build §1 |
| 84 | Medium | Capped trial diffs cannot verify every changed line | Verified offline. Includes writer procedure and offline regression fixtures. No live swap or geometry inspection. | build §2 |
| 85 | Medium | Missing sky-mask tiles survive validation | Verified offline. Includes writer procedure and offline regression fixtures. No live swap or geometry inspection. | context §1 |
| 86 | Medium | Column clearance rays miss the building rotation | Verified offline. Includes writer procedure and offline regression fixtures. No live swap or geometry inspection. | layout §2 |
| 87 | Medium | Below consumes stale tower keep-outs | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | city §1 |
| 88 | Medium | Towers defaults skip Site input | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | city §2 |
| 89 | Medium | Site and Stadium can publish before reporting blocking failure | Verified with isolated publisher tests. The work implementer reports an invalid Stadium candidate returned 4 with all four files unchanged. The reviewer inspected all three callers. | seoulcheck §1 · city §3 |
| 90 | Medium | A misspelled comparison option can empty venue analysis | Verified offline. All 46 targeted checks passed after retaining backups on a double failure. The implementer compared 39 tracks. No external drive used. | assets §1 |
| 91 | Medium | Failed cosmetics batches appear complete and feed partial catalogues | Partial. Shell batch stops on failure. Catalogue and Blender Python remain frozen pending whole-tool migration. | assets §2 · atelier §4 |
| 92 | Medium | The Markdown ID filler treats a second table as uploads | Verified offline. Payments implementer reports focused Rust check passed for idfill, registersongs, tablemeshes and trackanalysis. | assets §3 |
| 93 | Medium | Rejected animation builds overwrite usable files | Deferred. Frozen dj.py writes even after failed validation. Whole animation exporter migration must preserve accepted bytes and reject invalid sets before publication. | atelier §5 |
| 94 | Low | Container port changes retain the old bridge destination | Verified offline. Delivery reports two isolated setup fixtures and shell syntax passing. No live registration or installation. | ops §3 |
| 95 | Low | Panel cutting removes a face exactly at the allowed depth | Verified offline. Delivery reports 21 tests across plan, kit and planar and clean Clippy. | geometry §2 |
| 96 | Low | Stadium text comparison can miss byte differences | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | seoulcheck §2 |
| 97 | Low | Duplicate manifests make output traversal-dependent | Deferred. Frozen gen_catalogue_meshes.py overwrites by item during unsorted traversal. Requires whole catalogue migration with reversed conflicting manifest fixtures. | atelier §6 |
| 98 | Low | Cache writes enumerate sibling entries for graph nodes and suite timings | Verified offline. Tools reports zero sibling entry visits for 40 cold writes and 40 visits for 40 updates. Gate storage remains flat. | compiler §5 · gates §3 |
| 99 | Low | Warm gates repeatedly read the runtime source tree | Blocked. Protected gate. See the four source reads above. | compiler §4 |
| 100 | Low | Private Luau runners copy the full Studio tree for narrow queries | Verified for exercised inputs. Narrow copies covered 223 compiler paths, 10 venue paths and 4 hall paths. Dynamic imports fall back to a full tree and remain uncertified. | geo §3 · assets §4 |
| 101 | Low | Waiting jobs materialize whole worktrees before admission | Verified offline. Delivery reports 28 mjob tests and 16 wrapper fixtures passing. | jobs §6 |
| 102 | Low | Fixture edits invalidate unrelated tool installs | Verified offline. Delivery reports two isolated setup fixtures and shell syntax passing. No live registration or installation. | ops §4 |
| 103 | Low | Check-ins repeatedly process the retained journal | Partial. Rust tail reading tested. Frozen dashboard still snapshots retained history. | clockwork §5 |
| 104 | Low | Status polling walks the unfinished construction tree | Verified offline. Includes writer procedure and offline regression fixtures. No live swap or geometry inspection. | context §3 |
| 105 | Low | Towers resolves a previous output for three points | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | city §4 |
| 106 | Low | Door suffix removal repeatedly decodes Stadium | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | seoulcheck §3 |
| 107 | Low | Towers reads the Production portal twice | Verified offline. Work reports focused Seoul tests and Clippy passing. Generated content remains unchanged. | seoulcheck §4 |

## Release and recovery limits

- The new durable settlement path is disabled. In this revision, store-backed MOON gifting returns NotReady before a debit. Receipt routing for item and pack products also requires activation. No products were enabled. Keep readers compatible across the fleet and establish a safe storage budget before enabling writes. Do not refund unknown legacy records by inference or remove terminal evidence. After any new-format write, recover with compatible readers and roll forward.
- No Studio access, Play, screen captures, live checkout moves, real transactions, production data writes or place publication. Live timing, touch input, boarding physics, streamed replacement, and actual swaps still need the separately authorized project procedures. Older servers without sequence IDs can have their responses ignored by newer clients.
- File replacement tests cover handled failures. They do not establish atomicity across a machine crash or power loss. Retain reported backups after failed restoration. Use the last validated output set. A quick sky mask check can detect absent modules. Malformed contents still require a deep or client read.
- The changes are separated by subject in Git. Revert dependent commits together, including the profile and payment adapters, the wrapper naming and discovery consumers, and the page writers and their shared publisher. No rollback has been performed.
