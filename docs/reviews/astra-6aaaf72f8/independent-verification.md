# Independent verification of the Astra working revision

I reviewed released files in the integration worktree against 6aaaf72f87c2ad6550379044e638bc0c1d37036b. This is a rolling review. Pass means the listed offline checks and source inspection support that row. No live Studio, replication, production storage, real serve, push or checkout tests were authorized. I did not run writing test harnesses, builds or gates.

## Findings

1. **High · 7 · seated take**. In the first reviewed slice, studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:299 called `onPlate(key, piece, seat)` before `noteTaken(piece, wasDone)` at 301. The plate already stored `local attrs = Grill.encode(piece)` at 248. Picking up that Done piece and returning it via ToolActs.luau:549 and 554 restores an unset marker and permits another award. Settle before copying the plate attributes and cover this route. The original grill_credit fixture encodes after hand.lift, so it misses this path.

## Results by ID

I ran Luau tests directly by path under studio, using the test stems below. For Kit tests I supplied kit_source.kit_chunk() and the indicated Plan or NPC stub through Luau stdin with loadstring using the test filename and directory. Plain invocation of moon_preview lacks the two arguments, and the first in-memory trial lacked the module path. Counts below are from the corrected invocation.

| IDs | Verdict and independent evidence |
|---|---|
| 5, 30, 31 | Pass. DalbitMix/tests/mix_panel_input 28/28. Finite forced sends, neutral axis with pending sends, close and reopen, captured CUE name across focus change. Checked End and Cancel routing and releaseAll in MixPanelInput. |
| 47, 48 | Pass. mix_wave_rules 19/19 and player/tests/moon_preview 21/21. I traced retained mount visibility, enabled changes, ancestor rebinding, drag cancellation and render disconnection. Engine visibility callbacks remain untested live. |
| 6, 32, 44 | Pass offline. listener_clock 9/9, mix_audio_rules 13/13, mix_local_session 10/10, sound/tests/playlistrules 17/17 and transport 14/14. Checked MixLineProbe passes the anchor, MixEngine supersedes timed wakes, MixOnAir reads active transport, the playlist token cancels pending probes or starts on retake and invalid list draws, and MusicSync refreshes on initial bind, change and teardown. Actual engine playback, readiness and attribute ordering remain unverified. |
| 7 | Open as above. DalbitFood/tests/grill 23/23 and grill_credit 5/5 including real ToolActs with simulated entries, dirt, cuts and old payloads. |
| 21, 22, 23, 24, 57 | Pass offline. open_tables 17/17, DalbitBars/tests/rules 14/14, drinks 23/23, hand 41/41 and food_wraps 9/9. Checked matching job ID, exact entry set and vacancy before removal, owner before both placements, rebasing transfer against a changed glass, arm rebinding, and per-player disconnects. |
| 69, 71 | Pass on simulated functions. Both scripts passed zsh -n. I loaded range_review, review_candidate and move into zsh -f with synthetic Git, HTTP, sizes and sleep functions. A surviving folder returned 0, vanished 3, failed diff 1. Failed checkout, wrong HEAD and failed status each returned 1. Only success returned 0 and reached sizes. Inspected catch_up propagating review before push. No actual rebase or move. |
| 70 | Pass by inspection. places.sh checks pull_alive before skipping a healthy HTTP endpoint and checks both after startup. I reviewed the simulated process fixture without starting processes. |
| 74, 77 | Pass by inspection. msizes parses the scope and row count per scan, restricts disk by requested folders and excludes unmapped names from snippet arguments. I checked the zero-row, missing input, mixed scope and parser round-trip cases in tests/digest.rs. Rust fixture execution requires writes outside this review. |

## Second integration review

The earlier High finding on 7 is **resolved**. FoodGrill now calls noteTaken before onPlate. I reran grill_credit and all 6 tests passed, including the additional credited plate and second diner regression.

| IDs | Verdict and independent evidence |
|---|---|
| 1, 55 | Pass offline. ServerScriptService/DalbitProfile/tests/profile_api 28/28, profile_saves 5/5 and DalbitGoals/tests/goals_run 41/41. Followed initial read failure through read, save and leave recovery. Covered pending events across midnight, repeated IDs, saved hidden, flight, weekly and milestone progress, total outage, and one initial publish. |
| 2, 13 | Pass in gated fixtures only. ReplicatedStorage/DalbitProfile/tests/profile_owed 12/12 and ServerScriptService/DalbitProfile/tests/store 32/32. Checked both rejoin orders and 12 pre-commit or lost-reply schedules over debit, decision and finalization, late cancellation, immutable identity, capacity seal and purchase acknowledgement. Execution used fake storage. Simultaneous live servers and real serialized size limits remain unverified. Production settlement stays disabled pending compatible writers and budget. |
| 3, 12 | Pass offline. profile_api exercised all nine role-filtered jobs, wrong roles, terrace and UMBRA matcher cases and discovery gating. Checked ProfileHooks and the server table-to-position lookup. Tests supply venue lookup, leaving actual place coordinates unverified. |
| 4, 29, 49, 56 | Pass offline. jobpress 15/15 and work_lifetime 2/2 with JobPress or WorkRequests and WorkToolsAim supplied through luau -a, DalbitWork/tests/front 22/22. Traced canTake before Service mutation and card creation, live guest check before reward, rejection categories and incremental indexing. |
| 14, 15 | Pass in gated fixtures. Store tests included cancelled intent, failed flush preventing prompt, retry after delivered pack with a new target and restart. Checked route reservation and intent identity in merge. No real products enabled. |
| 16, 17, 18, 63 | Pass offline. moments 15/15. Checked listener retention, disconnects and stale handle guard in SkyMoments, failed queue ID release, authoritative loaded listener and one changed callback per pump. |
| 19, 20 | Pass offline. player/tests/settings 33/33 and jump_hold 2/2. Checked finalization joining a timed writer, retry bound, last reason restoring the original jump state and the cover, photo and ride callers. Touch and keyboard device behavior unverified. |
| 25, 26, 28, 53 | Pass offline. npc/tests/hostdesk 39/39. Traced transfer of claims before notifications, per-chair Join exclusions, refreshed membership and guest presence before assignment. No live seating. |
| 27, 54 | Pass offline. DalbitFood/tests/order_tally 1/1. Checked one ticket pass for settled panels, independent admission tally, per-owner and table totals surviving departure, and exclusion of gift and NPC rows. |
| 33, 51 | Pass offline. npc/tests/npcanimrun 31/31. Traced mismatched track suppression and deadline expiry for zero-length one-shots. |
| 50 | Pass offline. DalbitCeleb/tests/runtime 27/27 with Kit and stub source. Checked departure cleanup of pressed entries. |
| 64, 67, 68 | Pass by inspection. checkset adds mapped consumers to the crate set, whichsuites checks inventory and diff command success, and prebuilt checks the uncollapsed paths with only exit 1 accepted and declines failed hashes. Rust and generated Git fixtures not run. |
| 72, 73, 101 | Partial for 72 under gate protection. Passed permitted code inspection for 73 and 101. I called tree_name in zsh -f with /a+b, /a/b, /a~pb, /a~tb and got four distinct names. Checked the Rust reverse mapping, legacy protection, unconditional cleanup attempt, slot admission before fixed checkout and source-ready status after creation. Protected code_quality unchanged. No cleanup, cancellation or status injection executed. |
| 75, 76, 103 | Pass by inspection for the Rust portions. Checked locked sequence recovery after a missing newline, bounded reads to a length snapshot, confirmation against the progress tree and rechecking after a competing flush. Dashboard implementation and tests remain outside this slice. |

### Independent challenge for 2 and 13

I ran the store test source through Luau stdin with an in-memory suspension added at the entrance to the fake recipient flush. I parked the first settleGift coroutine after its decision was recorded locally, ran a competing call with the opposite decision for the same paid ID, then resumed the first. Both schedules passed. Delivery first produced one charged item. Cancellation first produced a full refund without an item. Both callers agreed on the outcome and the pending record was consumed in each run. No test or application source on disk was changed.

## Ride, stadium, suite cache and setup review

2. **Medium · 65 · failure attribution remains open**. In tools/rs/suites/src/app.rs:135–138, `let keys = prepare::keys(...)` captures the private tree before `head_state(&root)` reads the live checkout. In tools/rs/suites/src/hooks.rs:182–184, `files.is_disjoint(dirty).then(|| head.clone())` names the live commit on the stored result. A developer can restore a failing local edit to clean main after snapshot capture but before that Git query. The private test correctly fails, yet its stored result names main. Reintroducing the same edit with --known-red then makes a new failure eligible for `Outcome::KnownRed` at hooks.rs:157–177. app.rs:154–159 returns zero without a Fail. Only attribute a result to a commit whose relevant contents match the captured inputs. I traced this ordering in source, without running a writing Git fixture.

| IDs | Verdict and independent evidence |
|---|---|
| 8, 9, 10, 11 | Pass offline. skycar_pilot_glue 27/27 and skycar_ride 11/11 using the Kit and NPC stubs. Server movement edges are consumed synchronously during the original pilot tenure. I traced displaced motion, seat checks, height and roof gating, pending SKIP trip identity and passenger eligibility after friendship and seating waits. Real network physics and engine callbacks unverified. |
| 46, 52 | Pose and lifecycle checks passed. club/tests/show/aim 11/11, baselinerate 17/17, comfort 11/11, showcore 13/13, stadium_head_cap 12/12 and coord_harness_stadium_heads 3/3. The bundled stadium harness reported 441 frames, peak 32 lit of 48, zero over cap, and exercised repeated culling, wake and teardown. Traced scalar baseline math and removal of the independent lighting callback. I did not measure actual heap allocations for the full set. |
| 65 | Partial. I checked that private copies supply both the key walk and working directory for keyed runs and that the changed-and-restored script fixture targets the queued interval. Separate attribution issue above. |
| 94, 102 | Bridge behavior passed a synthetic shell check. I sourced docker/path-tools.sh with simulated Claude commands and in-memory JSON supplied to jq. Changed managed port produced one removal and one addition to the new target. Current and custom entries produced zero changes, with a diagnostic for custom. Shell syntax passed. Inspected install_key for manifests, src, build script, toolchain, lock and local dependency traversal, and outputs_present for mwait and mtargets. No actual installation, container or WSL run. |
| 98 | Pass by inspection. Only graph/src/exec/state.rs and suites/src/record.rs opt into by_item. The gate's Cache::open_shared and put_keyed paths remain flat. Inspected encoded item paths, directory lock, atomic rename and the visit counter fixture for 40 cold writes followed by 40 replacements. No access to protected data or test execution against it. Concurrent Rust fixture execution remains unverified. |

## Follow-up on profiles, work, audio, tooling and builds

3. **Medium · 90 · cross-filesystem publication**. tools/rs/trackanalysis/src/run.rs publish uses luaubundle::TempDir, which chooses std::env::temp_dir at luaubundle/src/tree.rs:26. Both replacement and restoration use fs::rename onto a checkout path. A valid export on an external volume or a separate container mount can fail with EXDEV even when both directories are writable. Use same-filesystem staging beside each output and clean up on failure. This is a source trace. No real publication attempted.

The earlier issue on 65 is **resolved by inspection**. app.rs obtains the private snapshot path from prepared keys, and repo.rs compares that working tree against the explicit commit, including other files. I inspected restoring_main_after_snapshot_does_not_certify_a_dirty_failure, which switches the source back after capture and requires the second cached run to fail without KNOWN RED. I did not run the Rust fixture.

| IDs | Verdict and independent evidence |
|---|---|
| 1, 13 | Revised session-only behavior passed. profile_api 29/29 and goals_run 41/41. Traced store == nil through ProfileApiRuntime and GoalsRun. Purchases and ordinary gains reach goals without claiming an authoritative load. Failed reads with a configured store continue to defer. |
| 4 | Revised jobpress 19/19, including the four lifecycle cases with Jobs and JobPress source supplied. |
| 34, 35, 42 | Pass offline. player/tests/dance 54/54, DalbitShared/tests/latest_reply 3/3. Traced accepted JOIN into dropHeld, stop and task cancellation. Checked Cheers ask, validation and reply token through clear and replacement. Checked banner sequence along PanelUi, queued StaffRules control, SkyBanner filtering and PanelBanner text comparison. No engine delivery or filtering performed. |
| 58 | Pass offline. club/tests/club_rig_locator 1/1. Checked shared acquire, last release, Building identity and stale observer handling. Real streaming unverified. |
| 59, 60, 61 | Pass offline. dispatch_stops passed, liftframe 8/8 and room_tween 1/1. Idle publication bypass checks prior closed stationary state and matching floor without calls. Checked bank frame and plate identity for cached transforms, rescue sampling by player, per-zone tween reuse, replacement and drift. No live motion profile. |
| 81, 82, 95 | Rust portions pass by inspection. Checked walk failure count before replacement, obstruction fixture, parameter and return dependencies, helper argument swap warm and cold outputs, and strict section-plane tests on both sides and at zero remaining depth. No Rust execution. Frozen Python path unverified. |
| 83, 84, 85, 86, 104 | Pass offline. swap_stamp, snapshot_pages and build_progress passed, building_frame 16/16, skymaskplan 18/18 and skymaskgrid 24/24. Checked the writer and build procedure for retained numbered pages and publish after backup. Checked tile inventory, independent dense key coverage on rebuild and read, sparse glass exemption, transformed clearance vector, progress callback sites and status. No real replacement, writer turn or gate execution. |
| 90, 91, 92 | Partial for 90 per finding above. Inspected unknown option rejection, directory and empty analysis checks before publication, explicit Blender exit and log checks, and termination of the Markdown table before reused swatches. zsh -n tools/meshes/export_all.sh passed. No Blender or Rust execution. Python portion outside this slice. |

For 91 I additionally piped export_all.sh to zsh -f with mkdir disabled and log paths redirected to /dev/null in memory. TABLEMESHES_BLENDER=/usr/bin/false produced only FAILED vip, exit 1, and no later batch or success line.

## Weather, street, geometry and publication

I compared the working files, including pending additions, against 6aaaf72f8 after integration commits began. The earlier issue on 90 is **resolved by inspection**. Stage::write exclusively creates a sibling of each destination, Stage::replace renames it and Drop removes an unused candidate. The restoration path uses the same staging routine. I inspected the sibling and second-output failure tests. No cross-volume export performed.

| IDs | Verdict and independent evidence |
|---|---|
| 40, 41, 43, 45, 62 | Pass offline. indoorhaze 4/4, carmodel 36/36, door_clearance passed and rainplan 20/20. Checked SkyCycle's previous weather evaluation time, hinge-space projection, initially hidden fleet, BulkMoveTo before reveal and Wire removal on range exit. StreetSound uses the loop and slot mapping directly. RainPlan keys uncapped geometry by grid reader, cell, configuration, height and wind, then reranks by current camera. StreetRain clears geometry on loss of mask. Streaming, rendering, spatial audio and actual door motion unverified. |
| 87, 88, 89, 96 | Pass by inspection. I parsed the tracked towers.json and found schema 3 with three distinct tower keys. Checked unconditional inclusion in both towers modes, shared Site and Below path and schema, Site source mutation and Below jamb collision fixtures, Site blocking report before served page writes, stadium acceptance before replacement and exact comparison against the bytes parsed. Checked final-newline and rollback fixtures. No actual generated page writes or cold and warm comparisons performed. |
| 105, 106, 107 | Pass by inspection. Followed section-root LobbyOpenings without resolving Parts and the root-only fixture. Counted one page_portal call in the run path feeding both fit and band. Stadium strip validates tails and tries the entire matching suffix with a single post-truncation decode before bounded prefix search for shared strings. Runtime parse and decode counts, malformed input and byte parity remain unverified. |

## Cast, compiler and remaining boundaries

4. **Resolved · adjacent to 39 · stop during a batch of arrivals**. studio/club/VenueCrowd.luau:304–310 computes delta.arrive once. If the first spawn yields, stop replaces d.taken. The first returning body is retired correctly, but the same step loop enters arrive four more times under the new reservation table. I reproduced this with the venuecrowd test helpers through Luau stdin, leaving the fixture unchanged on disk. Use signals(LEVELS.Low) and STADIUM, wrap adapter.spawn to yield once before delegating, start a runner and a coroutine doing run(w,s,2), stop the runner during that yield, then resume the coroutine. Observed count 4, created 5, retired 1. Retain the reservation generation at the start of step and leave the loop when it changes, even if the runner has since been restarted.

5. **Medium · 80 · rollback failure**. In tools/rs/numerics/src/generate.rs replace, a failed rename of previous during restoration is reported but the owning TempDir is then dropped, deleting the only backup when deletion succeeds. Keep that directory and identify it in the error if recovery fails. Ordinary late source drift does trigger reverse restoration.

6. **Coverage gap · 100**. Compiler::new enables narrow mode unconditionally. The current ordinary runner imports literals. compiler_inputs skips dynamic imports and even a spaced literal such as `require ("./extra")` because the expression matches an immediate opening parenthesis. An added dependency outside the known roots can disappear from the compiler's private tree. Full mirror is selected by mode only in numerics. Trackanalysis has a separate ambiguous-import fallback.

| IDs | Verdict and independent evidence |
|---|---|
| 36, 37, 38, 39 | Pass offline after the adjacent stale tick correction. 37 concerns superseded walks. 39 concerns spot reservation and revalidation across a yielding spawn. venuecrowd 16/16, npcplan 16/16, clublifecast 8/8 with Kit and host supplied after direct invocation lacked arguments. Inspected unseen removal before exit walks, spot ownership across yields, cast wave generation and slot reservation, and cancellation propagated through plan, final leg, walk and LifeWalk fallback. No engine pathfinding performed. |
| 80 | Partial. Traced one compiler snapshot for Kit reads, dependency membership and content checks before movement writes and again before manifest, destination-local next and previous files and reverse restoration. Inspected the reexport and late failure tests. Live writes, rollback failures, clean and incremental parity remain unverified. |
| 100 | Partial. Checked mirror_files relative path validation and symlink target copying, narrow printer traversal and the fallback fixture. I ran venuekeys and hallkeys against the integration tree using the Kit and NPC host through stdin, receiving 33 and 6 output lines respectively. Rust narrow versus full byte parity and copied path counts for coverage, registration and analysis were not independently measured. |
| 66, 99 | Blocked by the protected gate boundary. No gate modification or measurement attempted. The working diff showed no code_quality file change. |
| 78, 79, 93, 97 | Deferred under the frozen Python route. No Python producer changed in the original-to-working diff. No independent replacement tool or parity evidence reviewed. This boundary also applies to the remaining Python work on 81, 91 and 103. |

For 100 I independently followed the literal printer imports with a read-only path walk. The venue printer closure contained 10 files and the hall printer closure 4, both including studio/build/Plan.luau. These are static inventory counts. Actual Rust copy counts remain unverified.

## Follow-up on cancellation and exporter recovery

The stale tick was an additional cancellation defect beside the VenueCrowd work on 39. It is separate from the superseded walk in 37. The revised step checks the captured reservation table and running state before every arrival and departure. I repeated the suspended five-arrival challenge with stop and separately with stop followed by start before resuming. Both produced count 0, created 1, retired 1. The full venuecrowd suite passed 18/18.

For 90 I inspected publish_with and failed_restore_keeps_the_original_at_the_reported_path. Existing outputs receive separate sibling backups before the first publication. On failed replacement followed by failed restoration, taking the backup path out of Stage prevents drop cleanup and supplies the recovery path in the diagnostic. The fixture checks original bytes at that path and the still-published candidate at the destination. The ordinary second-replacement failure fixture checks successful restoration. Pass by inspection. Rust execution remains unverified.

## Compiler recovery and dependency follow-up

The earlier 80 rollback finding is resolved by inspection. The revised failure branch drains only previously published entries in reverse order. An existing destination that cannot be restored transfers ownership via TempDir::keep, leaves previous on disk and names that file in the error. I checked the fixture that replaces the published destination with a directory before manifest validation and asserts the retained original bytes.

The earlier 100 missing-import finding is resolved for execution by inspection. Compiler::prepare checks the reachable token stream starting from the runner, resolves imports at its virtual path and requests a full private mirror when the import cannot be proven. Both `require(name)` and `require ("./Extra")` hit this fallback. The new fixture checks that the extra file exists privately and runs each case. Publication is conservative. Both forms still fail verify_snapshot because the narrow dependency list cannot certify their inputs. No independent Rust execution, full generation parity or dynamic-input publication was performed.

## Final verdicts for challenged items

These verdicts supersede the earlier findings. The integration review compared 688719585 plus pending files against 6aaaf72f8. The final Towers check used eceb50419 with a clean integration worktree. Rust verdicts reflect code and fixture inspection only.

| IDs or scope | Final independent verdict |
|---|---|
| 7 | Resolved offline. The award marker precedes the plate copy. All six grill_credit checks passed. |
| 25, 26, 28, 53 | Pass offline. I additionally ran hostdesk_runtime with the current HostDesk source supplied via luau -a, 1/1. The real desk methods retained the survivor's chair, rejected competing parties and duplicate invites, released the departed invitee's hold, rejected an empty picker and refreshed room membership once per pass. |
| 27, 54 | Pass offline. I ran meal_panels with the current FoodMeals source supplied via luau -a, 1/1. Three personal ticket visits served both panels, including the absent owner's quantity in the table total. A transfer and completion affected fresh admission totals immediately. |
| 37, 39 and adjacent cancellation | Pass offline. Superseded walks stop before fallback. Both independent interrupted-batch schedules left zero bodies after the runner generation changed. |
| 65 | Resolved by inspection. The private source tree is compared against the pinned revision for attribution. |
| 80 | Resolved by inspection for source drift, rollback and backup retention after failed restoration. Clean and incremental generation parity remains unverified. |
| 87, 88, 89, 96 | Shared publication and rollback pass by inspection under the documented single-writer condition. Site checks the blocking report before writing the served folder. Stadium filters on acceptance and exact original bytes. Facades submits all differing pages and facts together. Towers write-mode validation passed inspection at eceb50419. Both modes request checks for every tower, including otherwise cached stage 2 builds. A blocking verdict returns exit 4 before the shared publisher or the optional expected-diff write. I inspected blockers_preserve_both_tower_pages_and_facts for rejected and accepted candidates. |
| 90 | Resolved by inspection. Destination-local staging and retained recovery paths cover the cross-volume and double-failure findings. |
| 100 | Resolved by inspection for execution fallback. Dynamic and spaced calls run privately against a full mirror. Certification still declines these inputs. Runtime copy counts and full output parity remain unverified. |

For 89 I traced tools/rs/seoul-core/src/publish.rs through each caller and its injected failure fixture. All temporary siblings are written and synced and prior files hard-linked before any replacement. A later failure restores prior destinations in reverse order and removes newly created outputs. Taking the backup path before a failed restore prevents cleanup from erasing it. The error identifies the recovery path. A staging failure exits before destination changes. These checks cover returned errors on filesystems supporting hard links. They establish neither crash recovery nor isolation from concurrent readers. No generated outputs were written during this review.
