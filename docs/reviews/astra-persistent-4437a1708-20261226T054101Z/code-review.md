# Brief 90 independent code review

Base `ada8f6128`. I reviewed the changes against the original reports and the brief. Scope covers the revisions below only.

**Open acceptance gap — VD-12.** The interim guard protects saved wraps. A new discovery during an outage still requires a repeat bite.

**Offline proof only — ACCOUNT-17 / VD-13.** Retain the goal replay model. Production writers, migration and rollout remain on hold.

**Resolved findings.** OPS-01's caller index, OPS-30's staging and tag issues, and FOOD-09's Play grant attribution were corrected and rechecked. Numbered findings in these sections describe the earlier revisions. Play and environment limits are recorded separately for each check.

## VD-12 · Interim guard passes at 01cd9fd34

`DalbitFood/FoodProfile.luau` accepts an authoritative read or deliberate session-only mode. `EatMomentsWorld.luau` forwards the read, and `FoodWraps.luau` applies that predicate before either book publication or discovery. I checked the flags against ProfileApiRuntime and Profile.server. The loaded signal still sends the book.

I ran `python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau kit studio/npc/tests/kit.luau` (12 passed) and `luau studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau` (29 passed). The tests separately exercise recovery and book publication. They do not drive the complete runtime signal chain.

**Remaining acceptance gap.** At `studio/services/ServerScriptService/DalbitFood/FoodWraps.luau:108–110`, “not saved or paid” precedes `return false`. Saved A and B survive both retry-first and save-first recovery. A new C eaten during the outage still requires another first bite. The [original VD-12 scenario](reports/verify_data.md#vd-12--high--confirmed--reliability--a-failed-profile-read-can-replace-a-returning-diners-wrap-book-with-one-recipe) requires retaining C. Keep this item open for recovery without another bite.

## SHOW-04 / VP-02 · Pass at e2deaf296

`DalbitMix/MixDecksWatch.luau` still updates the louder deck for publication. Only the fill event reaches MixLine during that transition. The house-held path returns before both callbacks. The `mix_takeover` regressions hold a fill past the ordinary counting interval and require an actual player transition after a handover fill.

I ran `luau` on `studio/services/ServerScriptService/DalbitMix/tests/{mix_takeover,mix_line,mix_decks}.luau` (25, 52, 38 passed respectively) and `studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau` (45 passed). The two tested files matched the subsequent commit by SHA-256. In Play, check one ROUGH count after silence and a waiting handover until the incoming DJ changes the audible deck.

## OPS-01 / VO-01 · Pass after correction

The revised `tools/land.sh` (SHA-256 prefix `6ed9f4e07079`, lines 582–585) refuses index and checkout overrides before Git setup. I verified the predicate with an exported caller index under `zsh -fc` and reran `zsh -n tools/land.sh` and `git diff --check ada8f6128`. The new `refuses_caller_index_override` fixture in `land_sha_test.rs` (`04b9aae55454`) checks refusal before worktree creation, origin preservation and caller state. This resolves the following finding on the initial diff.

1. **High — caller staging can be replaced under an index override.** `tools/land.sh:519–539` verifies the tree, Git directory and backlink, then runs `git -C $tree checkout -q --detach --force $sha`. An exported absolute `GIT_INDEX_FILE` can still select the caller's staged index. A dry run can overwrite that index with the tested tree while the caller's files remain unchanged. This is a pre-existing exposure in the reset path. Refuse the override before setup or isolate index selection and exercise the staged caller fixture.

I verified selection without mutating Git. From brief90-ops, `GIT_INDEX_FILE=$(git rev-parse --path-format=absolute --git-path index) git -C ../brief90-profile rev-parse --absolute-git-dir --path-format=absolute --git-path index` identified the profile Git directory and the **ops** index. I did not perform a destructive checkout. The detached candidate otherwise removes both branch deletion paths. The Rust fixtures inspect caller staging, refs, retry, invalid paths and signal handling.

## OPS-43 / VO-60 and OPS-44 · Source and shell checks pass

I ran `zsh -n tools/land.sh` and extracted the candidate predicate for `zsh -fc`. Correct checkout and HEAD returned 0. A missing path, nested directory and mismatched HEAD each returned 1 before the success marker. The sourced `tools/rs/bin/tree_path` encoded `/a-b/c` and `/a/b-c` as `v2+a-b+c` and `v2+a+b-c`. The generated command passes the target as a quoted argument. I inspected the Docker stub tests for failed entry, hidden metadata, aliases with spaces and target isolation.

Working diff SHA-256 prefixes at base `ada8f6128` were `docs/BUILDER.md 39ecd17f5106`, `tools/land.sh 604a301126dd`, `tools/rs/suites/tests/land_container_test.rs 3127b6a613e6` and `land_sha_test.rs b60c372a83a7`.

I compared `git show <revision>:<path> | shasum -a 256` for each path changed from the base. All four files in `639ad3a34` match the reviewed versions after correction. Both files in `e2deaf296` match the reviewed versions (`5a675b2f4cf9` and `d9d4044c46d1`).

## ACCOUNT-01 / VD-01 / UI-23 · Pass at 5ed2f0b37

I reviewed all 18 changed files since `01cd9fd34`. The tested diff matched the commit (`git diff 01cd9fd34 5ed2f0b37 -- studio | shasum -a 256`, prefix `f9bee3150ca0`). Profile.server derives the MOON capability once from store presence and the existing settlement rule. ProfileResultRuntime checks it before enumerating recipients or admitting a direct gift. The same value reaches ProfileView, ProfileApi and the goal context. MoonRules requires an explicit true flag. MoonShopRules keeps premium policy separate. MoonPaneRules clears invalid drafts, including delayed responses and fallback targets, while preserving pending results. No settlement flag was enabled. Goal selection and self-buy save acknowledgment are separate work.

I ran `luau` on `studio/services/ServerScriptService/DalbitProfile/tests/{profile_result_rules,profile_view,profile_api,store}.luau` (15, 1, 29, 32 passed), `studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau` (12 passed), and `studio/player/tests/moon_shop_detail.luau` (passed). I ran `python3 -B studio/gates/luau_bundle.py <test> kit studio/npc/tests/kit.luau` for `studio/player/tests/{moon_pane,moon_shop}.luau` (25 and 15 passed). The disabled runtime test supplies an empty rules table. I also checked the constructor defaults in source. In isolated Play, confirm a funded persistent profile sees no MOON gift action and retains self-buy, then compare session-only availability with a second player.

I inspected the three TestPlace SHOP captures under `docs/90-captures/`. Both funded views (`shop90desktop.jpg`, `shop90phone.jpg`) show Lacquer Chopsticks priced at 150 with a single BUY action. The compact description ends in an ellipsis. `shop90needdesktop.jpg` shows NEED 115 and GOALS. No GIFT action or overlapping action was visible. The fixture changed the display balance. The images alone cannot establish storage mode or a transaction result. Profile.server allows SAVING OFF both after an initial read failure with a backing store and without a store. Only the latter bypasses the settlement hold.

## SHOW-02 / VP-06 · Pass at 71f33ed3a

I reviewed all 11 changed files since `e2deaf296`. PanelMusic sends a zone and tenure with the selected action. SkyDj checks the token again after the staff limiter can delay a request. DeckHooks forwards it to Mix, where the zone must still be handed and the live line must have the same tenure. A changed pair or turn invalidates the selection. Chat resolves the hall explicitly. I checked the mapped HallDj module, SoundSync attribute publication, pending state, staff admission and the final forfeit path.

I ran `luau` on `studio/sky/tests/halldj.luau` (4 passed), `studio/services/ServerScriptService/DalbitMix/tests/{mix_line_venue,mix_line,mix_takeover}.luau` (14, 52, 25 passed) and `studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau` (17 passed), then `python3 -B studio/gates/luau_bundle.py studio/sky/tests/staff.luau studio/build/Plan.luau kit` (32 passed). The tests cover the individual seams. In multiplayer Play, check both buttons against simultaneous DJs, an empty hall and a pair replacement while a request waits. Only the current selected set should forfeit, with a bar only on REMOVE AND BAR.

## OPS-42 · Pass at ff4e68a34

Against `ada8f6128`, I checked `docker/wsl-setup.sh` and `tools/rs/suites/tests/wsl_profile_test.rs`. Both inputs are prepared before either rename. The script preserves the surrounding text and file modes and reports a failed second rename after the first succeeds. The two renames cannot guarantee rollback as a pair.

`git show ff4e68a34:docker/wsl-setup.sh | sh -n` and the range whitespace check passed. I extracted only the marked functions and ran `profile_ranges /dev/stdin` with synthetic BEGIN and END markers under `sh -uc`. Unterminated, reversed, nested and repeated markers returned 1. A complete block and a block between unrelated lines returned 0 with boundaries `0 2 2` and `1 4 5`. I inspected the five Rust tests without running profile writes. No installer body ran.

## VP-12 / UI-01 · Pass at d1a6b7801

Against `71f33ed3a`, I checked LoadingScreen, LoadingRules, the new KitLoading symlink and loading_rules under `studio/first`. The deadline starts before PlayerGui lookup and survives a stalled HUD require. Cleanup targets the mounted GUI, runs once and prevents a late worker from showing the mark. Normal fade uses a timer independent of tween completion. A timeout removes the sheet immediately, including when a fade is underway.

`python3 -B studio/gates/luau_bundle.py studio/first/tests/loading_rules.luau kit studio/npc/tests/kit.luau` passed 25 tests. `git ls-tree d1a6b7801 studio/first/KitLoading.luau` confirmed mode 120000. The symlink targets the shared KitLoading source, and file hashes matched after commit. In a delayed phone load, verify disappearance at the configured deadline and HUD usability after late replication. Bootstrap replication and rendering were not exercised offline.

## VD-10 / ACCOUNT-03 · Readiness guard passes at e14520333

I reviewed all 17 paths since `5ed2f0b37` (diff SHA-256 prefix `f8575347189f`). ProfileState.reader exposes ready sessions, including leavers for final grants. ProfileApiRuntime denies new bookings during departure. WorkAccess separates readiness from role eligibility. WorkShifts checks before NPC retirement and DeckSeats checks before takeover or renewal. The WORK view disables bookings while loading and refreshes through the existing shift pass. A failed initial read with a ready ledger still permits work.

I ran `luau` on `studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau` (30 passed), `DalbitWork/tests/workaccess.luau` (5 passed) and `DalbitWork/tests/deckseats.luau` (18 passed) under the same service, then `python3 -B studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau studio/build/Plan.luau kit` (10 passed). The profile test simulates booking by calling ProfileRules.clockIn directly. WorkShifts still fires a ClockIn event. Synchronous acceptance and ACCOUNT-16 entitlement reconciliation remain separate. In isolated Play, delay the initial read, verify no shift or NPC takeover, retry after readiness and check job and shift pay on clock-out.

## FOOD-15 · Pass at e770d2b05

Against `d1a6b7801`, I checked HandTools and ToolHit against ToolWorld's creation and FoodItem update paths. Both held drink lookups now use Tool.Name for menu identity. Table targeting still uses the numeric entry identifier, and ToolActs retains server validation.

I ran `luau` on `studio/services/ReplicatedStorage/DalbitFood/tests/{tool_hit,tool_intent}.luau` (11 and 26 passed) and `studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau` (50 passed). Direct tool_react execution lacked Kit arguments. The documented `python3 -B studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/tool_react.luau kit studio/npc/tests/kit.luau` passed 6. The numeric fixture supplies the menu name itself. In Play, verify a full shot against table and held beer, an empty shot after mixing and a changed name after refill.

## FOOD-31 · Pass at 9eb9d077a

I checked the six-file working diff (SHA-256 prefix `e50ccaa78663`) in the DalbitFood trees. EatFood consults the laid hand kind for Morsel records only. FoodActRules.wrapKind preserves existing whole-entry pickup and filtering. I checked the field against EatHandWorld.laidAttrs and TableItems.read. WrapRules distinguishes raw kimchi by banchan index from a frozen grill side, whose CarriedItems record supplies just the class.

I ran `luau` on `studio/services/ReplicatedStorage/DalbitFood/tests/foodactrules.luau` (20 passed) and `studio/services/ServerScriptService/DalbitFood/tests/{eat_food,tool_acts}.luau` (28 and 50 passed), then `python3 -B studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/wrap_rules.luau studio/build/Plan.luau kit` (20 passed). The stand-in world exercises picking, laying, folding, dipping and biting NAMUL SSAM. In Play, check the physical controls, consumption of the three portions and book recognition.

## ACCOUNT-05 / VD-07 · Pass at 9e6bd168e plus af251f185

I reviewed the changes from `e14520333` through `af251f185`. GoalRules filters the initial draw, the alternative to Star and the swap. Photo stays available for completed saved rows. Gift requires the server capability and a qualifying MOON purchase event. Same-day repair preserves a valid partner and progress, the swap flag and the original reward ID. The follow-up handles a retired NIGHT identifier before looking up its requirements.

I ran `luau` on `studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau` (33 passed), `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau` (42 passed) and `studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau` (30 passed). The regression covers day 20813 and 201 seeds including 10033 with gifts enabled and disabled. The session-only fixture delivers an item through ProfileRules, checks recipient ownership and passes the purchase to the goals runtime. TestPlace should show no unavailable NIGHT option on a saving server. I did not make a live purchase.

## BUILD-31 · Source review passes at 782d02381

Against `ff4e68a34`, I traced the four-of-six interleaving through Rust pool.rs and wait.rs and Python's unchanged machine_lock.py. The Rust batch takes inherited credits first, then holds the same queue file through all remaining claims. Each probe excludes previously acquired indices. Waiting releases the short gate and failure unwinds partial reservations. A four-slot client cannot take the queue between the fourth and fifth claims. Single jobs can now wait longer behind a batch.

I ran `git diff --check ff4e68a34 782d02381` and inspected the interop and pool fixtures, including the prefix child process, staggered blocker releases, inherited-only acquisition and partial-error rollback. I did not manipulate lock files, reproduce scheduling under load or measure elapsed time. Nested holders are a separate case.

## OPS-29 / VO-51, OPS-30 / VO-52 and OPS-32 / VO-55 · Source review passes after corrections

The revised tracked diff SHA-256 prefix is `4a383e8d56f3`. Revised tree.rs (`455e5a6a80cd`) restricts commit to literal planned paths with `--only`, rechecks the resulting tree, index, working files and message, and pushes the verified tip with `--no-follow-tags`. I inspected both added regression fixtures in tests/flush.rs (`6430ae3db57d`) and reran the range whitespace check. These changes resolve both initial findings below.

Against `639ad3a34`, I reviewed `tools/rs/mcheck/src/flush` including untracked snapshot.rs (SHA-256 prefix `2b6a4f5d7c96`), its dependencies, README and flush tests. Initial tracked diff SHA-256 prefix `b6813e00a343`, tree.rs `6bb254e87f74`. The destination check follows the registered worktree link both ways and compares effective fetch and push destinations. The plan compares both staged and working bytes with committed prefixes and a fixed journal snapshot, including the case where staging reached a later prefix than disk. Waiters and stamps use the canonical main path while the exclusion lock stays shared.

1. **Medium — concurrent staging can enter a local progress commit.** `tools/rs/mcheck/src/flush/tree.rs:179–183` checks the snapshot, then calls `["commit", "--quiet", "-m", &message]`. A user staging a note in that interval loses the staged change into the local commit. The later ahead check blocks publishing that commit, but the index has already changed. Restrict the commit to the literal planned paths.
2. **Medium — push can include unrelated tags.** At `tools/rs/mcheck/src/flush/tree.rs:225`, `["push", "--quiet", REMOTE, &format!("{tip}:{LOCAL_REF}")]` inherits push.followTags. With that setting enabled, a local annotated tag on a reachable progress commit can reach origin alongside the approved ref. Disable automatic tag following for this push.

I verified the relevant Git switches via `git commit -h` and `git push -h` and ran `git diff --check 639ad3a34`. The two findings are conditional source traces. I inspected the disposable Git fixtures without running them.

I verified `69d22d72b` from `c797744a8` matches the revised diff and separate snapshot.rs hash. `git range-diff` confirmed equivalent landing, WSL and batch patches at `c797744a8`, `94dda460e` and `252bf6981`.

I did not run Studio, real stores, Docker, landing or Git-writing fixtures in this read-only review. I inspected the supplied SHOP images separately. No layout or geometry changed.

## SHOP evidence and LIFE-16 / VP-21

The director relayed Play's DalbitProfile GetAsync denial. This identifies a failed read with an existing store handle, so the settlement capability correctly stayed false under SAVING OFF. The display-only fixture provided no transaction evidence.

I reviewed the five NPC files against `9eb9d077a` (diff SHA-256 prefix `3d6ec49ec3a9`). SkyCarPartyRules publishes the booking before setup. Failed setup, unsuccessful current-epoch walk results, party removal and controller teardown share identity-checked release. Transfer clears the hold before the ride starts, protecting the boarded trip and any later booking from stale watchers. No new defect found. I ran the bundled skycarlife suite (14 passed) and range whitespace check. The tests drive watcher timing and ownership with stand-ins. Actual scheduling, prompt restoration and another successful booking after abandonment remain Play checks.

I confirmed the reviewed NPC diff at `00cedc8d0` and verified the mcheck patch at `6b386b0e4` equals `69d22d72b` with git range-diff.

## VD-06 / ACCOUNT-06 · Pass at b5c3d332b

From `af251f185`, JobPress checks Carry identity, claimant, queue, offer and ticket before set-down and again after it. FoodLay filters the owner to a Player. FoodTray requires the active ticket, a nonempty lay and the owner's live seat at that table. TrayCarry emits the receipt on the first complete set only. Job completion signals FEED for the carrier without paying another work grant or changing the TEAM chain. Delivery to self, missing set, bar fallback, deferred tablet lay and NPC work supply no qualifying signal. Goal draw now requires a carry role.

I ran the bundled DalbitWork jobpress suite (20 passed), DalbitFood tray (29) and DalbitGoals goals_run (43) plus the range whitespace check. The tests cover stale identity, reassignment, cancellation, failed set-down, duplicate press, self, generic grants and fixed slot and daily bonus payouts. These separate fixtures verify the contracts at each boundary. A live two-player delivery remains unverified.

## LIFE-18 / 19 / 68 and VP-22 · Pass at 97b96a8fa

LifeHost checks that players exit the core onto the hall floor near the desk. Staff drops self and stale current and queued arrivals, preserving zero for another player and nil for nobody. A party rejected by Machine.handle yields no credit. I ran the bundled JobPress suite (20 passed). Its greeting fixture observes the completion callback and guest count. The actual profile payout and physical desk reach were outside the fixture.

## FOOD-05 · Pass at d1d1b78ed

FoodHooks uses the requested meal's own served count excluding folded portions. FoodState assigns the original ID at creation and FoodBond marks that origin paid only after successful grant. I checked the two newMeal call sites and ran bundled food_bond (11 passed), food_hooks (20) and food_state (7), including alternating CHECK order and refusal then retry. I checked range whitespace. Carried food attribution after moves belongs to the separate FOOD-18 review.

I compared `252bf6981..ec7ca9002`. Only a blank Rust documentation line changed in land_sha_test.rs.

## OPS-15 · Pass at 6ed16fa11

I checked the full diff from the narrow authorization in `089271ce4` (SHA-256 prefix `ddbafcac365b`) and ran git diff --check. It changes only the StyLua parser, process reader result handling and regression tests. Only StyLua propagates a reader failure. Other tools retain the prior behavior. No changes to thresholds, baselines, stored counts, exceptions, wrappers or other gate behavior found.

The parser returns failure before the lint memo loop on exit by signal, unexpected status, malformed output or disagreement between hunks and status. I inspected the crash fixtures for empty SIGKILL and SIGSEGV with one complete diff, malformed stdout and stderr, duplicate paths, bad schemas, timeout and zero memo writes. The success cases include ordinary hunks, mixed diagnostics and cold to warm cache reuse. I inspected the reader regression and did not run Rust or Docker. The implementer reported focused checks using StyLua 2.7.0. This review does not establish parity with Docker's pinned 2.6.0 or repair previously stored results.

## LIFE-22 · Pass at 5f39ec3a1

I traced endpoint and stand-path acceptance, final leg height, leader and formation arrival, placement and seat approach. NpcPlan.reached subtracts root height for live walkers and uses path points directly. Steering stays flat. I ran luau studio/npc/tests/npcplan.luau (18 passed) and checked whitespace. The fixtures cover stacked endpoints, lower reroutes, differing root heights, slopes and stairs. The runtime formation and a physical venue transition remain unobserved.

## MOTION-11 · Pass at a1f4930e3

I traced Sink and SetDown through the held root position, server planning, publication before Start and client reconstruction. The vertical-only path has no lift or glide intervals. Other pilot flights explicitly clear the flag. NPC bookings use fleet trips, with no new path from the LIFE-16 hold logic to pilot mode. A pilot adoption removes the fleet car and calls for a replacement. I ran the bundled skycar_pilot_glue suite (28 passed) and range whitespace check. The descent fixture compares 901 server and reconstructed poses at each of 10, 300 and 790 studs. It tests the shared decoder, not live attribute replication or rendered movement.

## FOOD-18 / VD-15 · Pass at 158299cc9

I checked the integration with FOOD-05. ToolStore retains the same server-side origin while the meal's table key changes. Taken drops retain their original attribution. A folded tab resolves to its parent for late bites, while its CHECK grant state remains its own. Retained credit checks the actual consumed entry against the eater's store before removal. An unrelated diner or a later visit to the same key has a different origin. I ran meal_bites (5 passed), meal_moon (13), tool_acts (51) and tool_drops (9) and checked whitespace. The repeated SWITCH fixture changes the meal key directly and uses the real tool actions to stow and eat after expiry. It checks one completion and original departure time. It does not exercise physical table movement or failed Tool reconstruction.

## ACCOUNT-16 · Pass at 5a18460ed

Backed access uses saved locks and shifts, with live pass and staff access preserved. Session-only access uses the session view. The ledger rejects another pending debit. I traced admission, Job and late ClockOut including a provisional shift after refusal. The last save transform supplies the unlocked list, so an already-open lock after a lost reply refreshes ownership without a second debit toast. I ran profile_api (31 passed), profile_roles (9), profile_saves (7) and range whitespace. The tests use fake storage and an already-open case rather than inducing a real lost reply.

## FOOD-09 / VD-20 · Pass after correction at ea18a6ff0

FoodMeals ends a checked visit at the first pass after standing. The bond pass follows the meal pass. Comparing whole sets of origins protects same-step reuse without an empty pass and preserves a continuing diner or genuine hold. MEAL and CHEF route by original id to the old summary during its late window. I ran food_follow (15 passed), meal_bites (6), bundled food_summary (11) and bundled food_bond (12), and checked whitespace.

1. **Medium — the real Play grant namespace bypasses attribution.** `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:918` uses `string.lower(kind) .. ":" .. ev.id`. ServerScriptService/DalbitProfile/ProfileGrant.luau:59 preserves `id = e.id`. DalbitFood/FoodSummary.luau:134–159 tests `string.sub(grant.id, 1, #GRANT.Bond) == GRANT.Bond` and similar bare prefixes. A bar CHECK while a grill meal remains open sends `play:bond:...` to the grill tally. PERFECT and wrap classifications also miss. Decode the Play namespace in the summary and test the real signal shape for concurrent grill and tab.

**FOOD-09 finding resolved in the two-file follow-up** (diff SHA-256 prefix `395b7e59840d`). FoodSummary normalizes the Play namespace before origin routing and classification. I reran the bundled summary suite, 12 passed, including simultaneous bar and grill balances with production-shaped grant IDs.

## LIFE-01 / 25 · Pass at 497533fa0

I traced HostDesk.bookingOf through the assignment, walk, seat and bench slide. A walking party invalidates old wants before releasing its own holds to active bookings. Already seated parties retain their assignment. The check uses the live booking, so release before polling does not trigger a redirect. I ran the bundled hostdesk_runtime fixture (2 passed), npc/tests/run (66) and range whitespace. The test drives Claims and HostDesk with a paired group, a different holder, stale want and a booking arriving after seating. It does not drive physical seat welds during Play.

The FOOD-09 follow-up hash matches `ea18a6ff0` exactly. I checked the README-only diff at `8bb48fde0` against the account changes above. It describes the interim wrap limitation, capability-gated gifts, goal eligibility, verified delivery and backed versus session-only unlocks.

## OPS-31 / VO-53 · Pass at 386839370

From `99b556a9b` I checked generation selection, writer precedence, local reservation, append, the existing progress planner and Python dashboard reader contracts. A logical writer lock covers generation choice and append. The random suffix keeps the physical name within 64 ASCII characters. The reserved sequence and expected length are persisted before append. Missing journals, truncated acknowledged rows and interrupted reservations select a new physical journal. An intact final object missing its newline retains its sequence. Legacy rows remain under their own names. A truncated published prefix fails reconciliation explicitly and requires recovery of the original history.

I reviewed the concurrent append, independent checkout, torn line, case-sensitive and dotted writer, interrupted initialization, replay and truncated history fixtures. The frozen event parser accepts the physical name and ID form. Fold and speed deduplicate on ID. I ran range whitespace and inspected tests and consumers. I did not execute the Rust write fixtures, a dashboard replay or timing measurements.

## FOOD-12 · Pass at 16525da93

ToolReissue retains the authoritative carried entry and fill after a failed rebuild. Healing and reissue share a bounded retry. Character, Backpack, current Tool and entry ownership checks protect against stale callbacks and duplicate replacements. ToolActs ignores consumed entries for late meal credit. A second failure leaves the item pending until a later reissue. Initial adoption remains outside this repair.

I reran tool_reissue (7 passed), tool_acts (51), tool_drops (9) and meal_bites (6) on the committed revision and checked range whitespace. These fixtures cover thrown and nil constructors, leave, respawn, changed Backpack, consumption and an unaffected sibling. I did not observe a live respawn.

## LIFE-14 · Single Pass loss passes at f8d9fd141

From `497533fa0`, I traced new orders through role and zone checks for Cook, Plate, Lift and Carry. A missing Pass blocks ordinary kitchen orders during startup, while a staffed bar can still handle its own classes. One thread per post handles bounded retries. After a lost worker it returns queue jobs and hands before rebuilding. Exhaustion removes affected tickets and their jobs, decrements batch counts and notifies affected player owners. The player-cover check uses StaffBus.holder on the retired record.

I ran luau on kitchen_coverage (1 passed), buildretry (8), kitchen (61), run (66) and food_hooks (20) in the gameplay checkout. I checked range whitespace. The patch passed `git apply --check` against main `dba9cef6f`. Only FoodBus, FoodHooks and tests/food_hooks overlap, with disjoint changes to FEED receipts and CHECK attribution. These are branch tests and a read-only patch check. Multiplayer, actual body loss and the combined test run remain unverified here.

**Adjacent limitation — pre-existing, outside the single Pass fix.** A moved order can still enter an unavailable delivery zone. In `studio/npc/LifeFood.luau:222–252`, `Food.orderAt(seat, specPlace)` supplies the destination and `Kitchen.rekey` accepts a nonempty zone without a staffing check. If the lower servers have already exhausted recovery and no player covers them, an unplated move from main to lower can leave a future Carry with no taker. The exhaustion callback already ran. Check destination service before splitting or rekeying as part of the table-move work alongside LIFE-09.

## ACCOUNT-17 / VD-13 · Retain the offline proof at 4a3f543f6, hold production

Against `8bb48fde0`, only `studio/services/ReplicatedStorage/DalbitGoals/tests/goal_replay.luau` changed. I ran that file with luau (14 passed) and checked range whitespace. The fixture's day length and grant window match current KitProfile. It exercises real draws, GoalMatch, fixed grants, section safety and ProfileRules encode/decode. Both synthetic write orders retain independent rows. Replaying partial work after 1,001 unrelated grants adds nothing. Swap races, rollover, distinct rows, weekly positions, combined bonuses and either-slot retirement have explicit assertions. The selected draw retains 22 additive keys at 32 bytes each. The 704 bytes count only raw keys, excluding serialization, distinct values, other evidence and write volume.

The legacy case implements the decision in `a04b1e0c4` for a valid Table row. Import preserves progress without paying. The next legitimate completion pays once when historical payment is unknowable. A retained fixed grant or completed row suppresses repayment after trimming. An older payment with no surviving evidence can still be duplicated, as the owner accepted.

**Production remains open.** The test copies and reduces plain profiles using its own acceptance and commit functions. Its serial tokens assume producers preserve source identity. Replaying an operation simulates a lost acknowledgment. The test never yields in ProfileSaves or injects an exception after a durable write. Its prefix and tail are sliced manually, and GoalsText builds the expected payload directly. The 100 iterations reuse one frozen record. They do not test real joins, same-ID player replacement, stale callbacks or publication to live GoalsRun caches.

Before enabling writers, the remaining evidence includes the current overlapping-writer failure and corrected interleavings through ProfileApiRuntime, GoalsRun and ProfileSaves, real signal deduplication, payment consumption, lifetime progression, capability repair with retained partners, malformed and future records, migration against the latest durable state, compatible rollback and exclusion of legacy writers. Measure full serialized size and write volume. The model leaves production behavior unchanged.

## LIFE-14 integration and dining Play

The reviewer checked the merged FoodBus, FoodHooks and food_hooks tests at
ef95b40a4. The patch retained the seated receipt and served-origin guards.
At dba9cef6f in TestPlace a player ordered one free Samgyeopsal at table 12,
seat 4. The tablet showed Cooking and Carrying. CHECK counted one dish and
0 WON. After checkout, standing and reseating, the new summary counted zero
dishes and 0 WON. This tests FOOD-09. Nonzero balance reset, physical plate
placement and loss of a worker were outside this run. Studio reported API
access and texture packing failures, no game script errors. Play stopped.

## UI-03 / VP-15 at 0109ef1bd

The independent reviewer passed the eight files including shared HUD
placement and text sizing. The reviewer reran flash_notice (20), hud_regions
(28 including 130 cases) and hud_rail_layout (6) with bundled dependencies.
The implementer also passed hud_font_metrics, hud_slot_pill and hud_type.
Two dependency diagnostics remain in Fusion. Offline cases include 375 and
390 px portrait and 568 by 320 landscape. Runtime sizing and exposure need
Play. The tests copy three HudHost priority values. A future priority change
could invalidate the fixture without failing the test. Keep this low-priority
maintenance issue open.

The TestPlace3 run at ca0bd6966 started with both seen flags false.
ECLIPSE desktop rendered the full warning at 386 by 18 with TextFits true.
The flag changed after 3.027 seconds. On the 844 by 390 override, Hanmadang
rendered at 344 by 16 with TextFits true, visible and opaque. The flag changed
after 4.317 seconds. These are observed intervals from label appearance.
The reviewer confirmed the desktop still. The first phone still missed the
notice. The existing words-only pill lacks the Settings icon and tap action
shown in design 88. The sizing change leaves that separate discrepancy open.

On fresh first entry to ECLIPSE with the 844 by 390 override the reviewer
confirmed the full one-line wording, padding and clearance from both rails
and RUN. The compact portrait variant still has only offline coverage.
The tester restored the desktop layout, closed PlayKit and stopped Play.

## LIFE-63 · Pass at 9ebababbf

I reviewed the final six-file diff from `f60177f31` (SHA-256 prefix `53554892b4f3`), including WorkerShift and tests/workerShift. The branch was clean. The worker stays retired through the real NpcBody.enter yield and setup. The controller, takeover, tidy and active worker coverage checks exclude the returning worker. Parking and repost callbacks verify the walk, house and body. A failed current queue return destroys the unusable model and releases the existing LifeStaff thread to give back jobs and trays before bounded recovery. A failed non-queue return stays unavailable.

I ran luau on workerShift (PASS), staffbus (12 passed), kitchen_coverage (1) and buildretry (8) and ran git diff --check. The coroutine fixture exercises the actual WorkerShift adapter with Staff, Service and StaffBus, including a controller pass and attempted takeover during entry, one Carry completion with either worker, stale parking, interrupted returns, host repost and shutdown. Delivery here is a completed Service job. Physical tray handoff, engine scheduling and actual rebuild after a failed return remain unverified in Play.

## SHOW-01 / VP-01 · Rollover eligibility passes at f22c9fe55

The two-file diff from `f60177f31` matches the reviewed patch (SHA-256 prefix `a8d154a55956`). The only runtime change removes `fresh.voteSpent = true` in MixLineTurn.rollover. The old vote still blocks another ballot while running. A timeout leaves the new turn eligible at its own opening time, and a successful start spends that opportunity. Both the strip and the panel derive eligibility from canStartVote.

I ran the new panel test source in memory with its dependencies preloaded from the unchanged baseline DalbitMix modules. It reproduced 11 passes and one failure, “vote spent ~= too early”. Direct Luau runs on the patch passed mix_line_rules (45) and mix_line_panel_server (12). The scenarios include louder-deck and fill rollovers, original deadline and tally, no overlapping vote, carried pass, timeout at equality, delayed reopening, a second timeout or pass, and queued handover. The committed range passed whitespace checks.

**SHOW-01 and SHOW-03 remain open for settlement.** Rollover still retargets the ballot. Early payout, original pair identity, departures and outcome side effects are unchanged. This review covers the narrow eligibility change only, with no Studio run.

## FOOD-32 at c897d3cc6

The grill reviewer reran hand_acts, tool_acts, grill_credit, tool_intent
and hand_rules (182 checks) plus a 19-case temporary fixture with the Kit
side classes. The implementer reproduced refusal after the first debit on
garlic, mushroom and kimchi, then tested fresh and frozen portions, held
and stowed returns, refusal on short space and plated relift. The fix
landed at 1aa6b2021 with 64 delivery suites and the gate passing.
The first Play at ca0bd6966 left the menu open while the dish was in
transit and could not confirm pickup. That run cannot establish the defect.
FOOD-28 remains open for partly eaten meat.

## VP-10 at defa5156e

The guest reviewer reproduced premature return when releasing a claim
threw. The retry skipped cleanup even though the model was still anchored.
The final patch keeps the request until release completes and guards stale
callbacks, occupied booth positions and interrupted handovers. The reviewer
reran guestloan (9 groups), guest (11) and celebrity runtime (27) with two
expected injected errors. The implementer passed 23 selected suites.
These checks exercise the 600-second boundary, missing bodies, interrupted
cleanup and immediate reloan with simulated motion and player turns.
Live movement through the full loan interval is unverified.

## VP-07 · Public routing passes offline at 91fca389b

I reviewed the 15-file range from `f60177f31` to `91fca389b` (diff SHA-256 prefix `c41eef1c34bf`). The worktree was clean and the range passed git diff --check. Each enabled venue with matching state gets one MusicBinding.venue slot for control or a finite handoff stamp, including future stamps. MixEngine uses published ownership in the bound session for the shared clock, zone marker and deck-specific PHONES. Background callbacks cannot write panel status. The public route compares the current zone player's terminal target identities. MixOnAir follows the matching graph even while another venue holds control.

**Review findings resolved.** In the working patch I reproduced a silent interval with handoff at 100, server time 100.1 and buffer 0.2. Losing control elsewhere moved the clock back before the handoff. The deck disconnected but the old house mark still blocked playback. My focused rerun passed after Transport.held distinguished a positive delay from a nil release, which still waits for a fresh start or asset. MixBound now finds a replacement already present on removal. The graph renews its player watch across SoundSync changes, and superseded cleanup cannot clear the replacement sync.

I reran mix_bind (10), mix_local_session (12), mix_audio_rules (13), mix_on_air_local (15), mix_on_air_rules (1), listener_clock (10) and transport (16). All 77 passed. The fixtures exercise the production venue slots, staggered demand, repeated transfers, stale callbacks, target comparison, prediction release, B2B guest monitoring and handoff timing. I checked the Roblox attribute and wire operations by source. No Studio or audio access. Opposite HWA door approaches, door closure, hall queue entry to ECLIPSE, audible transitions, actual node and wire counts and frame cost remain unverified in Play.

## MOTION-10 / VP-23 and MOTION-47 at 1e1aff754

The implementer reproduced unsupported and repeated exit positions using
stubbed probes. The reviewer found late reseating after dismissal, stranded
unseated riders after a lost ledge, missing lateral options for a single
rider and insufficient checks on rotated or occupied space. The final
revision passed independent runs of skycar_pilot_glue (34), skycar_spots
(13) and lift_holds (6). The implementer passed 20 affected suites. Injected
geometry covers a full car at four corners of the city limits and a route
that reopens after every initial approach failed. The car holds and retries
if no supported route is available. These checks do not establish a route
out of a permanently enclosed area or simulate actual Studio seat physics.

## Second delivery Play evidence

TestPlace and TestPlace3 both reported a 1 by 1 camera during the first
attempts. No meaningful player input was possible. The user reported the
computer had resumed from sleep. At 3bcf62025 the fresh TestPlace run used
a 1019 by 591 viewport. E opened WORK, the Server shift parked Minho,
and CLOCK OUT with confirmation returned a single worker. The lower-floor
worker stayed in place. This verifies ordinary shift turnover. The
interleaved Carry claim is covered by the offline regression.

At 3bcf62025 in TestPlace the diner received the free order, picked up
kimchi and placed it on the grate. A lift and return preserved 17.76 seconds
of cooking. A separate player test ate one bite of two, put the side back
on the grill and verified one remaining bite on the grill and after pickup.
The initial hover checks looked at seat mat lines or a single DalbitHand
folder. The work and food tools create separate folders with that name.

## Sky-car trial at 9e5df6496

TestPlace3 lacked the tagged pads and template needed to start a fleet.
TestPlace2 had all six pads and the template. On the first trial there,
the player took SkyCar1 at Gust with F and used SEND AWAY. The pilot stayed
seated in recovery for at least 28 seconds. No route was found. The reader
checked the deck at Y32.60 below the car at (1440.953, 81.668, -6.918),
with a ceiling at Y91.40 to 92. The original lateral path climbed through
that ceiling. The nearest Home lay about 23.5 studs away, so its exclusion
also ruled out the vertical path. This trial failed before landing on main.

In a separate fresh TestPlace hover check the tester enumerated both
DalbitHand folders. The second held the preview and three visible
SelectionBoxes. The center outline had zero transparency. The ghost
showed the kimchi portion. Clicking created Piece_1 with both meshes
and cleared the preview. The earlier missing-preview report resulted
from inspecting the wrong folder. No preview change was needed.
The tester also saw a separate missing smoke and sizzle warning at
Communal_8. No server script error appeared.

### Recovery under the overhang

The reader found a clear path at local X −12 in TestPlace2. The other
direction intersects four parts. The revised path at 04f58d18e descends
before turning, checks turn room in the car's frame and compares oriented
footprints against the pads. The reviewer confirmed that a parallel
vertical drop would overlap the nearest Home and that the transferred
position clears all three pad footprints. The independent rerun passed
35 pilot glue and 13 spot tests. The implementer's gate passed. The
combined trial revision is eb6ea7fe9.

TestPlace2 at eb6ea7fe9 passed the repeat flight. The player used SEND
AWAY once at (1440.789, 81.949, -6.543). At 10.02 seconds the car switched
from vertical descent to lateral transfer with the pilot still seated.
At 24.62 seconds the pilot was standing on concrete and the car returning.
At 40.98 seconds the car was gone and both feet were within 0.008 studs of
the Gust deck. No game-script errors appeared. The console logged a section
request rate limit and one incomplete placement retry. The revision passed
the delivery gate and 21 suites.

The warning prompted a separate test of a failed placement with a stale
SeatPart, empty occupant cache and empty cabin query. The implementer and
reviewer each reproduced premature completion with zero confirmed stands.
The live run did not establish which guard triggered the retry.

### Conflicting seat updates at 95bb20cb5

The independent reviewer reran 40 pilot tests on 40384b799. A stale seat
pointer or stale occupant now pauses the release. After agreement returns,
the reproduced failure produces exactly one supported stand and one
completion. A delayed callback cannot release a rider who transferred
to another seat. The delivery gate and four selected suites passed.

The repeat Play at 95bb20cb5 could not complete the formal startup log
check. Automatic approval review identified the PlayKit setup as targeting
TestPlace3 while Studio listed only TestPlace2 in Play. The tester stopped
without starting PlayKit. A supplemental player-only run using Studio's
console could not find a walking route from street level to Gust Door1.
These attempts provide no additional evidence of a rooftop dismissal.

In a separate player-only check at street spawn MOON displayed staff access
and SUMMON SKY CAR. No accessible car arrived. Four cars remained more than
240 studs away. The console reported a rate-limited Section request. The
cause of the failed summon is unconfirmed. Track this with MOTION-12
before interpreting blocked searches as a performance issue. Final seat
guard verification is offline. All test places returned to Edit.

## Third batch from ee584a0e6

### MOTION-10 and VP-23

A fresh player test in TestPlace2 at 95bb20cb5 used the live Gust Door1
at (1447.754, 32.6, 24.564). F seated the pilot in SeatB2. One SEND AWAY
kept seat, occupant and weld through descent to seat Y 37.8. After a placement
retry the player stood on Concrete above Gust. SeatPart, Occupant and weld
cleared and Sit was false. The same car departed. No game-script errors.
This does not reproduce a forced conflict, multiple riders or permanent blockage.

At street spawn (1463.613, -1995.996, -233.434), Ready followed by one
SUMMON returned Failed/Summon/NoSpot. Four docked cars had no owner. The
nearest was 1,831.52 studs away. A Section request was throttled. The
separate Summon allowance was not exhausted. This does not establish which
clearance check refused the approach.

### SHOW-12 independent review

Reviewed b90c-dance at a73a90449 against ee584a0e6. No findings. The diff touches only studio/club/DanceCrowd.luau and studio/club/tests/venuedance.luau.

I checked git diff ee584a0e6 a73a90449 and traced ClubDance, VenueDance, NpcBody and DanceRecord. Lock passes local raw and heard timing plus the hype decision through synchronous publication. Active moves already have their tracks. Standalone calls sample after track and animation ID checks. Clock fallback, lag, cycle, delay and placement remain intact.

I ran python3 -B feeding luau over stdin from studio/club/tests. I used luau_bundle.bundle_text with kit and studio/npc/tests/kit.luau, inlined each git show revision of DanceCrowd into the new venuedance harness with its relative DanceRecord import adjusted, and printed counts. For the baseline only I changed the expected reads to 1 + 2N. Both runs passed 24/24. Steady reads stayed at 1 for zero actions. Full BPM and key changes each went from 241 reads to 1 for 120 actions. Partial went from 237 to 1 for 118 actions. A second instrumented run compared all 367 checked publications in order, including every record field, dancer, track, effective speed and position. Both traces matched. luau studio/club/tests/dancerecord.luau passed 6/6.

The stdin harness avoided a temporary filesystem mirror. Handoff, delayed calls and timing used fake providers and bodies. No Studio, live scheduling, frame-time measurement, broader suites or gates in this focused review.

### MOTION-12 street comparison

The TestPlace2 reader reconstructed the search in Edit with the current
template and the lobby spawn orientation. The original player heading was
unrecorded. Of 342 locations, nine lay outside the height band and 56
overlapped. All 2,216 approaches to the 277 fitting locations were blocked.
The first overlap was a Gust lobby part. The first attempted approach hit
the Gust tower on chord 17. Across 16 headings neither beside location fit,
and the first lawn approach cleared at (1280.451, -1996.516, -480.571).
These static results support a legitimate refusal but cannot establish
the exact live server path.

### Independent reviews of the third batch

The following reports refer to their stated revisions. Later corrections
and delivery results are recorded separately.
### Brief 90 · MOTION-12 and summon feedback

**Pass for the scoped change** at ee584a0e6..88656a30d in the sky worktree. No verified regressions. MOTION-12 remains partial.

I inspected all six changed files and checked the server's refusal and cooldown paths, pilot rules, client reply handling and tab timer. SkyCarPilotPlace.walkCorridor preserves the eager schedule, including distinct times at coincident points and endpoint rejection. The collector continues to supply full routes. SkyCarPilotProbe shares the cast arithmetic and keeps previous point and exclusions local to each sweep. SkyCarPilotServer changes only the clearance call. SkyCarVipFlow preserves a pending press and deadline through Ready, including an existing car. A future Wait with an assigned car acknowledges success. Failures match the pending verb. NoSpot displays Kit's NO OPEN SPOT and allows immediate retry. A refused search never reaches the registry's cooldown write.

#### Independent checks

Ran the following in the isolated worktree. Clean status and diff check. Summon parity passed, pilot glue 40 passed and VIP flow 11 passed, zero failures.

```sh
git status -sb
git rev-parse HEAD
git diff --check ee584a0e6..88656a30d
S=studio/services/ServerScriptService/DalbitSkyCar
R=studio/services/ReplicatedStorage/DalbitSkyCar
python3 studio/gates/luau_bundle.py "$S/tests/skycar_summon.luau" kit studio/npc/tests/kit.luau "$S/SkyCarPilotProbe.luau" "$S/SkyCarPilotPlace.luau"
python3 studio/gates/luau_bundle.py "$S/tests/skycar_pilot_glue.luau" kit studio/npc/tests/kit.luau "$S/SkyCarRecovery.luau"
python3 studio/gates/luau_bundle.py "$R/tests/skycar_vip_flow.luau" kit studio/npc/tests/kit.luau
```

| Scenario | Ground / fit | Plans | Arc intervals | Eager → lazy poses | Chords | Mock blocks |
|---|---:|---:|---:|---:|---:|---:|
| Open or reopened | 1 / 1 | 1 | 256 | 38 → 38 | 37 | 36 |
| Next bearing | 1 / 1 | 2 | 512 | 76 → 41 | 39 | 37 |
| Next candidate | 2 / 2 | 9 | 2304 | 342 → 62 | 53 | 44 |
| Attempt 11 | 2 / 2 | 11 | 2816 | 418 → 68 | 57 | 46 |
| All blocked early | 342 / 342 | 2736 | 700416 | 103968 → 8208 | 5472 | 2736 |
| No fit | 342 / 342 | 0 | 0 | 0 → 0 | 0 | 0 |
| Missing or outside band | 342 / 0 | 0 | 0 | 0 → 0 | 0 | 0 |

Eager counts use the test oracle, lazy poses use the forwarding wrapper, chords derive from visited prefixes and mock calls are counted. The tests cover middle and last hits, rotated subdivided recovery, repeated searches, oblique translated corridor samples, verb isolation, access loss, timeout and retry. No savings are expected on last-chord hits.

#### Limits

Focused offline review only. No gates, Studio or Play. Real geometry at street spawn, engine casts, player-visible delivery, server incidence and latency remain unverified. Arc generation remains synchronous. Replies lack same-verb request identity. In TestPlace2 check eligible open-ground summon, arrival, boarding and send-away, then street spawn and cover after cooldown. Record actual availability, notice, cooldown, ownership, landing location and warnings. An explicit NoSpot alone cannot distinguish failed ground or clearance from missing root or a caught search error.

### VD-23 review — changes requested

Reviewed ee584a0e6..b10d656da on b90c-orders against brief 90 and 90play B. Six files. Paths below are relative to studio/services/ServerScriptService/DalbitFood.

1. **Medium — A new party can inherit expired drinks.** FoodSittings.luau:216–218 runs `s.sat, s.lastSat = true, t` then `continue` before the expiry check at 226. The first snapshot is at 230, only while empty. I ran this in memory after the fixture definition in tests/food_sittings.luau, with its grace of 10, no holds, and a single anchor.

```luau
local f, st, tick = fixture()
f.seats={1}
f.entries={{key=key}}
tick(0)
f.seats={}
for i=1,19 do tick(i*0.51) end
f.seats={2}
tick(10.2)
tick(20)
print("inherited",#f.entries)
```

Observed `inherited 1`. Diner 1 leaves immediately after zero. The group is observed empty through 9.69. Diner 2 sits at 10.1, after expiry but before the next pass. The unfinished item still counts against TABLE throughout their visit. Production uses five seconds and a nominal half-second wait, so elapsed time need not land exactly on expiry. Direction — track prior loose entry identities during observed vacancy and distinguish prior holds from new visits. Only retire proven expired debris, never sweep an occupied group. A different entry delivered before the 10.2 pass must survive, as must a pickup, active movable order, or return during grace.

2. **Medium — The claimed lifecycle cases bypass the owners.** tests/food_sittings.luau:170–172 sets `meal.checked = checked` then `st.meals[1] = nil` before either branch observes it. Lines 147–150 insert and delete a tab manually. tests/food.luau:735–752 checks `meals.openAt(diner, key).table` but skips meals.step. If the open ticket stops extending grace or disconnect leaves membership behind, these tests still pass. Direction — drive the actual meal step and disconnect path with fake time, a live kitchen ticket through its release, and checked and unchecked visits before the assigned pass.

#### Independent checks

- git status -sb, git rev-parse HEAD and git diff ee584a0e6 b10d656da. Clean reviewed tree at b10d656da. Only GlassBar_Lounge opts in. Traced sync replacement to FoodState.drop, seat occupancy including NPCs, meal expiry via FoodFollow.holdFor, Kitchen.drop, heldKeys and TableItems.remove. No grill, Open timer or credit rule changes.
- From DalbitFood, luau tests/food_sittings.luau passed 9/9. From repo root, used python3 -B with studio/gates/luau_bundle.bundle_text for tests/food.luau, studio/build/Plan.luau and kit, piped as in-memory chunks to luau in the tests directory. Passed 66/66 including 25 simulated rounds against 24 per diner. Direct multiline piping failed before the successful chunked run.
- No Studio, gates or production access per assignment. Play remains unverified. Deliver a full glass, stand, return within grace, depart again, and order after expiry. Include a new party crossing expiry, another occupied booth, and distinct booths after C. Live time to capacity remains unknown.

### LIFE-07 review

**Candidate 68cdf1256 passes offline review. Live acceptance is pending.** One finding in the isolated trial only.

1. **Low — Eligible prompt text cannot be verified with this fixture.** In c704a6b2c, studio/npc/client/VipBoothClient.client.luau:50–53 sets `vip, staff = false, false` whenever the marker exists. studio/services/ServerStorage/DalbitPlayKit/PlayKitVip.luau:75–79 sets `ref:SetAttribute(ELIGIBLE, eligible)` only on the server reference. With set(true,true), studio/npc/SeatPrompts.server.luau:226–228 reads `vip, staff = VipFixture.eligible(player), false`, so the player still sees Reserved on an eligible held press. Limit label evidence to ordinary mode or mirror simulated eligibility for display. Staff remains untested by this seam.

#### Evidence

In the vip worktree, git status -sb showed a clean b90c-vip. Reviewed git diff ee584a0e6..68cdf1256 (six files), git show c704a6b2c (four trial files, direct child), and git diff --check for each change, clean. Against brief 90, 90play A and b61-18, traced VipBooths.server, VipSeats, Claims and VipBooth through hold, occupancy, prior CanTouch, foreign ownership, prompt detachment, stale callbacks and retirement. Disabled and collision are left alone. SeatPrompts.server checks prompt identity, ancestry, offer, rate, reach, health and sight before held placement. Both mark and VIP claim are required. SeatBench.luau:449–452 includes entry and destination in the path checked by SeatPrompt.pathFree.

- luau studio/npc/tests/seatprompts.luau — 25 passed, 0 failed.
- luau studio/npc/tests/vipbooth.luau — 13 passed, 0 failed.

Trial inputs require Studio Play, TestPlace3 server and active PlayKit run. Player removal and undo retire the fixture. No entitlement writes, new client authority, purchase or external access found. Keep the entire trial separate. Its unconditional guard asserts outside TestPlace3. Synthetic presence adds to real players, so confirm held=false on the same empty seat before control and after release.

No Studio or gates by assignment. No layout or build changes. Engine contact suppression, eligible placement by input, visible labels, climbing, existing sitter, concurrent attempts, release and replacement require Play. Verify baseline contact actually seats, then compare server Occupant transitions and SeatPart during hold and release. No live effectiveness conclusion from these tests.

### Brief 90 review · ee584a0e6..d0307d5d8

Verdict — hold shared preservation and G2. No separate VD-12 failure reproduced. Paths below start at studio/services, with R for ReplicatedStorage and S for ServerScriptService.

1. **High · ACCOUNT-17 / VD-13 · known payments can be paid again.** R/DalbitGoals/GoalLedger.luau:45–67 imports only the saved draw via `string.format(ID.Slot, t.day, name)` and returns nil when the section is absent. Line 123 replaces the evidence with `draw.tonight, Decode.history()`. A legacy writer can overwrite today's draw with yesterday's after another server paid today's slot. In a Luau stdin probe I used ProfileRules.decode, merge, encode and decode with the real GoalLedger injected, seed 13, day 20812 legacy state, balance and earned 20 and retained `fixed:tonight:20813:Table`. One unrelated entry with grantMemory set to 1 evicted that ID. Binding a two-meal event for day 20813 and saving again increased both totals to 40 with the same grant. This payment was knowable at migration. Preserve retained evidence across missing or stale draws until the matching period is initialized or superseded.
2. **High · shared default preservation · future unmarked Goals overwritten.** R/DalbitProfile/ProfileProgress.luau:22–25,50–51,79–80 relies on `data.goalLedgerVersion == nil and Sections.safe(data)`. S/DalbitGoals/GoalsRun.luau:92,170–187,282–283 rejects an unfamiliar state version locally, then starts afresh and saves. A previously queued snapshot can also replace a more recent format in either writer. R/DalbitProfile/ProfileStoreFields.luau:89 assigns `out.sections[name] = ProfileSections.copy(data)`. I passed an unmarked section containing state.v=999 and other=true through the shared default legacyGoals path and merged a valid legacy section. After encode/decode v was 1 and other was nil. Even supported versions lose unknown siblings on replacement. Validate legacy schema on reads and every transform, refuse incompatible snapshots atomically and preserve unowned fields on supported updates.
3. **Medium · G2 · impossible short weekly draws can pay a bonus.** R/DalbitGoals/GoalDecode.luau:137 accepts `#w.goals > 0 and #w.goals <= C.WeekGoals`. GoalsConfig.luau:192–195 has three unconditional candidates, Shifts, Meals and Venues. GoalRules.drawWeek drops candidates only above the configured cap. I truncated a real draw to Shifts alone at need minus one, decoded it and applied one Shift event. Ledger returned week:2973:1 for 40 and week:2973:all for 100. Reject impossible weekly compositions before migration or payment, allowing legitimate shorter draws based on available candidates.

#### Checks run from the wrap worktree

- git rev-parse HEAD yielded d0307d5d8bed6326e30093278221af329800b204. git diff --check ee584a0e6..d0307d5d8 was clean.
- python3 -B studio/gates/luau_bundle.py FILE kit studio/npc/tests/kit.luau for S/DalbitFood/tests/food_wraps.luau (8 passed), wrap_recovery.luau (pass, both modes, recovery orders, overlapping writers, retry, leave, replacement and rollback) and R/DalbitGoals/tests/goal_ledger.luau (three groups passed).
- luau FILE for S/DalbitProfile/tests/profile_api.luau (31 passed) and profile_saves.luau (16 passed). I traced ProfileSession.configure, both writers' shared transform and ProfileApiRuntime effects. Server defaults keep unmarked wraps and legacy Goals. Injected marked wrap recovery restores winner acknowledgment. Unmarked lost replies cannot prove the winner. The old replacement control strips evidence.
- Additional in-memory luau stdin probes above ran from R/DalbitGoals. Focused offline scope only. No Studio, gates, real stores, release, serialized size checks or later G3 work reviewed. Combined G3 and wrap overlap, live delivery and exclusion of incompatible old writers remain unverified. An isolated Play check after source fixes should confirm a failed-read classic appears once on recovery without another bite, no early award, and correct book on rejoin.

### VD-23 targeted re-review — pass

Both findings in revieworders.md are resolved. Reviewed git diff b10d656da 1a06014a4 covering 69855dcb5 and 1a06014a4 on clean b90c-orders. No new findings in the four changed files.

- FoodState.Vacancy stores prior loose identities and visit origins on the existing per-table state. FoodSittings.assigned retires only that snapshot on an expired handover and checks current protection, registration, table state and loose membership before removal. Replayed the original in-memory fixture with a last occupied tick at 0, empty ticks 1–19 multiplied by 0.51, a different diner at 10.2 and again at 20. Inherited count fell from 1 to 0. The new regression preserves a pickup, another table and the fresh delivery.
- tests/food.luau now drives FoodMeals.step before assigned, FoodHooks.onCheck, Kitchen.order/drop and meals.endMeal. It covers 25 rounds against a 24-item allowance, checked and unchecked departures, a new delivery across expiry, extended protection and release, and disconnect with a held grill meal and a separate lounge tab while another diner remains.

From studio/services/ServerScriptService/DalbitFood/tests, luau food_sittings.luau passed 9/9 and luau food_state.luau passed 7/7. Used python3 -B with studio/gates/luau_bundle.bundle_text from repo root to feed tests/food.luau with studio/build/Plan.luau and kit as in-memory chunks to luau from the tests folder. Passed 66/66. Total 82 passed. World, seat and delivery instances are stand-ins. No gates, Studio access or live Play verification by this reviewer. Physical booth turnover remains for the director's live checklist.

### LIFE-07 contact trial

TestPlace3 used a separate test-only change to supply VIP presence and
eligibility without editing player entitlements. The first helper selected
MenuPrompt instead of SitPrompt. The corrected trial at 1b399a5fb selected
the named attachment and tag. The player jumped onto a touchable cushion,
remained seated as presence changed, and jumped clear. While held, the
client read RESERVED. Neither E nor standing directly on the cushion
caused an Occupant or SeatPart transition. A ray hit the collidable seat
underfoot. Synthetic VIP input admitted the E press. Removing presence
restored SIT, touch and ordinary contact on the original cushion. PlayKit
undid all four changes, Play stopped and I removed the fixture from the
served checkout. All mapped scripts matched 68cdf1256.

The trial kept the ordinary label for synthetic VIP access. It cannot
establish real pass or staff behavior, the VIP label, simultaneous players
or runtime replacement. The tester saw no SeatPrompts or VIP errors.

### MOTION-12 and summon feedback in Play

A fresh player trial at 88656a30d in TestPlace2 showed NO OPEN SPOT in
the lobby on desktop and phone. An immediate phone retry was available
and repeated the refusal. One lawn request produced a player-owned car.
It landed near (1296.949, -2000.320, -480.570). The cooldown counted
down and cleared. F seated the pilot in SeatA2, Space exited and SEND
AWAY returned and removed that car. The tester saw no startup or area
game-script errors. Visible warnings included a placement retry, NPC
path failures and another party falling back to a lift. The console was
truncated. Nothing here measures engine cost.

### VD-23 in TestPlace

The playtester received two full soju glasses in separate visits at BAR
LOUNGE. Glass 485 disappeared during 17.66 seconds of vacancy. Glass 562
was present at 2.55 seconds. The return registered after 11.81 seconds,
too late to verify a return inside the five-second grace. The tester
flagged TABLE 1 / 96 then 1 / 24. FoodMeals.counts uses occupied seats
plus away holds for Assigned groups. MenuData.caps multiplies that
count by the diner allowance. The two denominators are consistent with
four diners and one diner, respectively. The first group count was not
independently recorded. Both numerators show one item on review. No
startup, area or close game-script errors were reported.

The combined delivery at 0e64a9874 passed quality and 277 suites, six
cached. MOONLIGHT matched all mapped script sizes. Save requested.

### TestPlace2 VIP capture review

**Refusal feedback passes visually on desktop and phone. Full stage 4 remains unverified.** I inspected all 14 local docs/detail-captures/vip2_*.jpg frames, including both full-resolution refusal frames. I used brief 69 items 9, 25–26, 47, 61, 69 and Menu.dc.html states 1–7 for behavior and the approved brief 88 redesign (docs/prompts/88-hud.md:13–18, docs/ui-spec/88/activity.js:88–109) for current presentation.

1. **Low — notice alignment differs from the current board.** docs/ui-spec/88/service-boards.css:42 specifies “place-items:center” for the VIP notice. In both refusal images NO OPEN SPOT starts at the action's left edge (approximately x599 desktop and x660 phone), far left of center. Desktop CAR SENT AWAY also sits left. The notices are legible. Reconcile VIP notice alignment with the approved board. This is a presentation difference, with no evidence of a regression from the state change.
2. **Low — phone scrollbar has no visible gutter.** In vip2_phone_refusal.jpg the bar at x1323 abuts the right edge of SUMMON SKY CAR and nearly touches STAFF. The same tight edge appears in phone_ready and phone_send. docs/ops/rules.md under Screen UI requires “nothing touches an edge.” Preserve separation between the scrolling indicator and the action stack. No glyph is visibly cut.

#### Element comparison

- Built in both ready and refusal pairs — dark pane, MOON return, VIP heading and divider, SKY CAR, STAFF for this account, arc and dots, one filled primary, clear space to the right rail. Ready leaves row two empty. Refusal shows NO OPEN SPOT on one line above a distinct filled SUMMON SKY CAR, with no clock or SEND AWAY. The pane stays fixed between these states in each layout. The text and action remain inside the pane with clear vertical separation. Brief 69's older warning triangle and tab strip are absent in the current redesign, whose notice is text only.
- Built in both summon frames — cooldown and SEND AWAY in separate rows, 0:13 desktop and 0:30 phone. Both send frames show the available primary and outlined SEND AWAY after cooldown. Desktop sent shows CAR SENT AWAY below the available primary. The board's example clock depends on the remaining cooldown. No overlapping labels or wrapping seen.
- Missing evidence — phone_sent shows Ready with no notice. Neither summon nor send pair shows a pending state. Access and board show the world and rail, with no VIP pane or legible boarding prompt. They cannot establish access or boarding. No locked or purchase states supplied.
- Seated pair — HOVER, speed, height, clearance, LOCK and EXIT are visible and separated from the rail. Desktop has keyboard hints, phone has UP, DOWN and BOOST. The board's down icon beside clearance is not visible. No text clipping seen.

I read the board sources and viewed the files locally, using ffmpeg for full-frame previews. No Studio access or changes. Captures cannot establish actual input, retry, timeout, focus, measured target and font sizes or engine overlap checks. No PlayKitHud.hudOverlap output was supplied for this review. No new design or publishing action is authorized by this report.

### SHOW-01 / VP-01 and SHOW-03 / VP-04

Reviewed e16253e61..bd270a319 in b90c-djwork. Changes required for the candidate. Keep settlement disabled, SHOW-01 partial and SHOW-03 open. Paths below use S for studio/services/ServerScriptService.

1. **High — Incoming ratings can change the outgoing voted booking and disappear from the incoming score.** S/DalbitMix/MixDecksWatch.luau:254–256 calls `rated(core, deps, event)` before `watchLouder(core, deps, now, levels)`. S/DalbitMix/MixLineApply.luau:603,623 stores `table.insert(ctx.ratings, rating :: MixNames.RatingName)` and `ctx.jobsMoon[id] = (ctx.jobsMoon[id] or 0) + amount`. S/DalbitMix/MixLineBookings.luau:68–70 snapshots the shared ratings and MixLineApply:524 calls `resetSet(ctx)` at handover. I reproduced a DJ 2 ROUGH changing DJ 1's timeout card from GREAT SET to SET DONE and suppressing DJ 1's grade. With CLEAN, DJ 2 gets a JOB worth 7 but their card shows 0. The incoming player can also cancel before the handover, leaving their grade with the outgoing DJ. Direction — keep scores by booking/control generation from admission through handover or cancellation, and test ratings on either side of the switch.

2. **Medium — Candidate startup depends on script order.** S/DalbitProfile/ProfileApi.luau:117 returns `if backend ~= nil then backend.bookings else nil`. S/DalbitWork/Work.server.luau:291 reads `profile = ProfileApi.bookings()` once. S/DalbitMix/Mix.server.luau:259 captures `local bookings = DeckHooks.bookings()` once. S/DalbitWork/DeckHooks.luau:164 also returns nil before attach. Work starting before an injected Profile bind selects legacy settlement indefinitely. Mix starting before candidate Work attach constructs legacy lines whose seats subsequently fail the live `DeckHooks.bookings() == nil` at S/DalbitMix/MixVenue.luau:138. The fixture binds in one order only (S/DalbitMix/tests/mix_vote_profile.luau:271–275). Direction — distinguish pending dependencies from an explicitly disabled capability before admission, with one fixed selection and ordered-start tests. This affects future injected startup only.

#### Reproduction

Run from bd270a319 root. Uses the committed fixture through Luau stdin without changing files.

```sh
cd studio/services/ServerScriptService/DalbitMix/tests
{ echo 'do'; head -168 mix_vote_ownership.luau; cat <<'EOF'
for _,candidate in {false,true} do
for _,rating in {N.Rating.Clean,N.Rating.Rough} do
local r=setup(candidate,false)
local h=r.live[1]
r.line.join(2)
r.line.takeDecks(2)
r.line.onRated(B,rating,{2})
r.line.onLouder(B)
r.verdict(false)
r.line.seatEnded(2,End.Asked)
print(candidate,rating,r.seen.mine[1].setWord,r.seen.mine[2].setJobs,table.concat(r.log,", "))
end
end
end
EOF
} | sed -E 's/--.*$//' | tr '\n' ' ' | luau
```

#### Default and checks

No new default-mode regression identified. The handover repro gave the same cards in both modes. The shared score and reset already appear at e16253e61 in MixLineApply:378,485–486,536,550 (git show). Profile.server:629–649 supplies no booking driver. Metadata pairs the default GreatSets bump and SetRated and changes on renewal. Default diagnostic traces show one renewal and one bump before Forfeit, and the departed host Completed with no bar while the guest forfeits. These remain intentional baseline observations.

I ran each with luau from root. S/DalbitMix/tests/mix_vote_ownership.luau and mix_vote_profile.luau passed all 3 and 11 printed PASS groups. Existing tests passed 150 checks in total across ReplicatedStorage/DalbitMix/tests/mix_line_rules (45), S/DalbitMix/tests/mix_line (52), mix_line_panel_server (12), S/DalbitWork/tests/deckseats (18), S/DalbitProfile/tests/profile_roles (10), profile_saves (7) and profile_leave (6). The injected shutdown tests cover leave in both orders, rejoin, lost reply, no store, teardown, unavailable drain and insufficient budget. On drain failure ProfileSaves:297–313 retains a leaving state with no automatic retry. This is a reported activation hold. No Studio, live callback ordering, production saves, shutdown headroom, gates or geometry checks under this offline brief. Before activation, isolated multiplayer evidence is still needed for simultaneous venues, incoming grades during transfer, disconnect/rejoin and shutdown near ballot start.

### SHOW-01 / VP-01 and SHOW-03 / VP-04 follow-up

Changes required for startup. Reviewed 4ba473436..e28fb36db in b90c-accountmerge, including 30e1424b3 and 08404f140. S means studio/services/ServerScriptService.

1. **High impact, conditional — A slow dependency now disables all shifts or the mixer for the server lifetime in default mode.** S/DalbitWork/DeckHooks.luau:95 sets `AttachWaitSeconds = 30`. S/DalbitWork/Work.server.luau:87–92 waits on Profile even with candidate settlement disabled, then `if selection == nil then` warns and returns before `WorkRemotes.make(W, chips, scope)` at 101. S/DalbitMix/Mix.server.luau:126–133 independently runs `local work = DeckHooks.awaitWork()` and returns on nil before creating its bus or venues. Profile binding after Work's timer has fired cannot resume initialization because S/DalbitProfile/ProfileBookings.luau:76–83 disconnects the listener. Even if Profile binds in time, Mix can start its timer before Work starts its own, or Work can wait for more dependencies at Work.server:217,228–229,283–284. A late Work attachment leaves Mix offline because DeckHooks:254–268 removes the waiter. S/DalbitMix/tests/mix_vote_profile.luau:352–367 reproduces both nil responses followed by late binding and asserts `eq(blocked, 2, "startup timeout cannot select legacy")`. Neither top-level script has a recovery path. Previously the deadline applied to an individual access check. Direction — preserve explicit selection and block premature DJ admission while allowing late readiness to complete initialization once. Cover late disabled and injected startup and continued non-DJ availability. The frequency of these delays in live servers is unknown.

#### Resolved and verified

- The original handover reproduction from the first DJ review above now returns GREAT SET for DJ 1 in all four cases. DJ 2 CLEAN reports 1 default and 7 injected, matching fixture pay. ROUGH reports zero in both. Default handover now preserves the incoming blend and JOB count, including the cap. The existing cancellation, re-admission, no-ballot and deferred tests pass.
- Timely selection passes all six startup permutations in each mode. The first binding distinguishes an explicit disabled selection from pending startup. No production booking driver was added. Settlement remains off. The original default renewal before Forfeit and changed subject after host departure remain outside this repair.
- Ran luau per file from root. DalbitMix/tests/mix_vote_ownership and mix_vote_profile passed 6 and 12 printed groups. Existing tests passed 195 checks across ReplicatedStorage/DalbitMix/tests/mix_line_rules (45), S/DalbitMix/tests/mix_line (52), mix_line_panel_server (12), S/DalbitWork/tests/deckseats (18), workaccess (5), S/DalbitProfile/tests/profile_api (31), profile_roles (10), profile_saves (16), profile_leave (6). There is no standalone deckhooks.luau test at the attempted path. DeckHooks was exercised via its callers.
- No gates or Studio. The fixture drives actual selection methods and timers with controlled scheduling. I traced the server startup returns in source. Live startup timing, shutdown headroom and simultaneous multiplayer transfers remain unverified. Keep activation withheld.

### SHOW-01 / SHOW-03 late startup review

208ad0f9d in b90c-accountmerge fixes the prior timeout regression. The ordinary single-attachment path passes. One low-severity caveat remains for attachment replacement during startup. Paths use S for studio/services/ServerScriptService.

1. **Low — Replacing Work during a deferred startup wake can still strand Mix.** S/DalbitWork/DeckHooks.luau:194–206 executes `table.clear(waiting)` then `DeckHooks.wake(thread, w)`. The default wake defers delivery. At lines 273–284, `if w == nil or work ~= w then` returns nil on replacement. S/DalbitMix/Mix.server.luau:129–132 then returns without constructing venues. I reproduced this through luau stdin in S/DalbitWork using real DeckHooks and Scope, capturing delay and wake callbacks. Start awaitWork(scope), fire the warning timer, attach A, detach A, attach B, then deliver the saved wake for A. The Mix waiter finished with nil while DeckHooks.may succeeded on B. With only A, the waiter correctly returned A after the warning. The fixture resumes synchronously, so it misses that interval. This requires replacement in the deferred window, which I did not establish as normal production behavior. Direction — if the startup scope is live, reacquire the current selection on a stale wake before constructing any venue.

#### Verified

- Work.server:87–93,290–345 creates state, remotes, requests and clocks independently of the Profile booking notification. WorkShifts:140–183 and WorkAccess:59–82 still require an accepting profile for new ordinary shifts. The delayed fixture calls WorkRules.clockIn directly, so it demonstrates book preservation, not player permission before Profile is ready.
- ProfileBookings:55–81 delivers one explicit choice. WorkShifts:271–305 leaves legacy seats available for a disabled choice and constructs WorkBookings only for the enabled choice. Work.server:305–323 attaches DeckSeats after selecting. Profile.server:628 still omits a candidate driver. The startup waiter survives its warning deadline while individual access requests still expire. No change to the settlement hold.
- I ran luau on S/DalbitMix/tests/mix_vote_profile and mix_vote_ownership, 12 and 6 PASS groups including six startup permutations in both modes, late binding and handover scoring. Eight additional files passed 150 checks total under S, DalbitMix/tests/mix_line (52), mix_line_panel_server (12), DalbitWork/tests/deckseats (18), workaccess (5), DalbitProfile/tests/profile_api (31), profile_roles (10), profile_saves (16), profile_leave (6). No Studio, gates or live timing checks. I inspected Work.server and WorkShifts wiring in source. The fixture substitutes the binding callback and seat function.

#### Final recheck at a9c60acef

Pass. Finding 1 above is resolved. S/DalbitWork/DeckHooks.luau:275–282 selects the current Work attachment when the deferred wake runs, waits again through an attachment gap and respects scope cancellation. I reproduced the previous failure sequence using Luau stdin with the real DeckHooks and Scope, firing the warning timer before attachment. All four checks passed. A stable attachment returned A, replacement before wake returned B, replacement after wake suspended until B arrived, and cancellation before wake returned nil. Running luau S/DalbitWork/tests/deckseats.luau passed 19 tests with zero failures. This narrow recheck involved no gates or Studio. Settlement remains disabled.

### ACCOUNT-17 / VD-13 and VD-12 re-review

Verdict — prior three findings closed. One medium G3 producer issue remains at 72aaebf4b relative to ee584a0e6 and in combined 4ba473436. Keep activation off.

1. **Medium — a retried Robux gift can reach Goals as a new purchase.** Under studio/services/ServerScriptService/DalbitProfile, Store.luau:359–366 calls `tell(intent.recipient, { kind = EVENT.Item, item = key, from = intent.from, buyer = buyerId })` before `return grant(buyerId, marker, pid)`. Profile.server.luau:461 forwards no receipt. ProfileApiRuntime.luau:361 emits `purchased(buyer, itemId, d.api.Currency.Robux, true, nil)`. Lines 317–325 assign `paymentId or string.format("%s:purchase:%d", state.session.id, purchases)`. With the real tests/store.luau fixture lines 1–294 piped into luau, I joined both players, saved the gift intent, set failAt=3 to fail the buyer marker, delivered one receipt, rejoined the buyer and retried the same receipt. LATER with one notification became GRANTED with two. Both events carried recipient 200, buyer 100, obsidian_chopsticks and nil paymentId. The ledger listener accepts this as a fresh operation even across a period change. Current purchase goals require MOON, so no duplicate Robux goal reward demonstrated. Carry the durable purchase identity through notification and admission, with a replay test across buyer sessions.

#### Verification

- the goals worktree at 72aaebf4b. Replayed prior Luau probes using ProfileRules decode, merge, encode and fresh decode. Retained day 20813 Table evidence on day 20812 after an unrelated entry at grantMemory=1 kept balance and earned at 20 after completion. Default ProfileSession rejected v999 and kept a supported page's unknown sibling. Single-row week failed with missing unconditional weekly goal.
- python3 -B studio/gates/luau_bundle.py FILE kit studio/npc/tests/kit.luau passed for studio/services/ReplicatedStorage/DalbitGoals/tests/goal_ledger.luau, studio/services/ServerScriptService/DalbitFood/tests/wrap_recovery.luau and studio/services/ServerScriptService/DalbitProfile/tests/goal_overlap_probe.luau. Probe covered both orders, lost replies, trim, uncovered tail, joint outage with direct update (7 writes), 26-write repeated join scenario, dance, duplicates and purchase credits. Compact fixture estimates 1,107 and 43,822 bytes with 2 and 22 witnesses. These are fixture measurements only. The real underlying meal replay after grant eviction still adds 2 meals and 40 MOON independently of successful fixed-goal deduplication.
- Direct luau tests under studio/services/ServerScriptService passed for DalbitGoals/tests/goals_run.luau (43), DalbitProfile/tests/profile_api.luau (31), profile_saves.luau (16) and store.luau (32). git diff --check clean for both requested ranges.
- the accountmerge worktree at 4ba473436. Repeated bundled goal_overlap_probe and direct luau DalbitMix/tests/mix_vote_profile.luau successfully. Traced MixVenue's trailing token and time into Goals.server and ProfileRoles' GreatSets source, verified delivery ticket and session composition and the song boundary adapter. DJ ownership test edits by a peer excluded. The tests exercise separate adapters, not an actual Studio bus or activated DJ settlement.
- Offline review only. No gates, live stores, Play, publication or rollout. Defaults retain legacy Goals and unmarked wrap storage. Activated overlap behavior depends on injected capabilities. Writer exclusion, rollback coordination and production size remain release concerns. In isolated Play, verify rejoin after a failed read, current Goals and Work display, and a repeated set verdict around UTC rollover.

### ACCOUNT-17 / VD-13 receipt re-review

Pass for the receipt identity correction at bf878553c. The prior producer finding is closed. I compared all seven paths with 1f2c79435. The combined commit is a separate integration with only DJ booking wiring differences in Profile.server and ProfileApiRuntime. git diff --check bf878553c^ bf878553c passed.

I replayed the original failure with the actual store.luau test fixture via Luau stdin. Both players joined, gift intent saved, failAt=3 failed the buyer marker, buyer rejoined and the same receipt retried. LATER with one notification became GRANTED with two. Both notifications carried receipt:replay for the same recipient 200, buyer 100 and obsidian_chopsticks. Store passes the receipt through Profile.server to ProfileApiRuntime. The opt-in ledger persists the acknowledgment and the default API keeps the legacy payment argument nil.

From the accountmerge worktree I ran luau studio/services/ServerScriptService/DalbitProfile/tests/store.luau (32 passed), luau studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau (31 passed) and python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitProfile/tests/goal_overlap_probe.luau kit studio/npc/tests/kit.luau (passed, including repeated gift notification, buyer rejoin and independent next receipt).

Default behavior still allows repeated recipient notifications, including gift toasts. ProfileSession.luau:35–40 keeps legacy Goals and unmarked wraps. Default Goals still uses whole snapshots and has no durable Robux acknowledgment. Current purchase goals require MOON. Activating the new ledger requires compatible writers and rollback, and accounting for the growing acknowledgment map. No gates, Studio, live purchases or changes to activation.

### FOOD-07 / VD-22 · kitchen review

Reviewed 1a06014a4..d2e09fbf4 in the bar worktree against brief 90 and 90play C. Verdict — two findings.

1. **High — a completed delivery can still move, losing the drink while crediting it.** In studio/services/ServerScriptService/DalbitWork/JobPress.luau:278–288 the player worker calls “pcall(setDown, p.player, ticket)” then “finish(env, p, q, Verb.Carry)”. For a kitchen-lane tablet drink, DalbitFood/FoodTray.luau:472–516 defers placement and returns “true, diner”. Until Kitchen.update runs, the diner returning to a grill can still transfer the open drink. studio/npc/LifeFood.luau:336–354 guards only partial splits and studio/npc/Kitchen.luau:795–830 checks “Kitchen.get(k, t.id) ~= t or not canRekey(k, t, to)” without checking completed Carry. It calls “cancel(t)” and clears bar status on the move to grill. LifeFood.luau:408–431 forwards carried success. DalbitFood/FoodHooks.luau:305 skips lay for carried, then :318 calls “meals.served(tray)”. No placement occurred.
   Direction — freeze delivery destination once Carry finishes or set-down starts and test a transfer immediately before Kitchen.update.
2. **Medium — plain grill fallback still credits unsuccessful placement.** Existing gap in C4's shared delivery path. studio/services/ServerScriptService/DalbitFood/FoodLay.luau:211–212 returns “{}” when the grill disappears. FoodHooks.luau:306–318 uses “local ok, err = pcall(lay.lay, tray)” and only resets laidOk on exception. A plain gift with missing trays to a removed grill fires GiftEvent despite no placement. An exception still reaches “meals.served(tray)” for a player order, incrementing served at FoodMeals.luau:692. Explicit bar commits do guard failure.
   Direction — propagate a positive placement result through plain delivery, accounting for legitimate refill-only success, and gate both credit and gift notification on it.

#### Reproduction and scope

Ran luau via stdin with real Kitchen, Service and TrayCarry. Ordered a kitchen-lane bar Drink, finished Plate, advanced Kitchen.update, used TrayCarry.setDown with the deferred true/nil result, finished Carry, moved the whole ticket to a grill, then updated Kitchen. Observed “moved true cancelled true bar false key grill carried true”. Worker and diner timing and the final event handler were traced from source. Finding 2 is source evidence.

Ran luau separately on studio/npc/tests/{kitchen,kitchen_coverage,tablejobs,traycarry}.luau (61, 2, 30, 29 passed), studio/services/ServerScriptService/DalbitFood/tests/tray.luau (30 passed), and DalbitBars/tests/reservations.luau (PASS). DalbitFood/tests/food_hooks.luau passed 24 after the checkout advanced to a1599a496. Focus included rollback, split, duplicate finish, cancellation, missing callback, stale anchor, capacity and warm NPC owner preservation. The reservation tests substitute the world and the kitchen coverage test substitutes the bar callbacks. Neither runs live NPC placement. No Studio, gates, geometry, production or multiplayer checks per assignment. Play should verify a player worker delivery during return to a grill, warm and seated NPC service, and stale anchors with a pending order.

### FOOD-07 / VD-22 focused recheck

Pass for 7ad807291 in the kitchen worktree. No regression found in the transfer path.

I reran the single Drink reproducer through luau stdin using Kitchen, Service and TrayCarry. After deferred set-down and Service.finish but before Kitchen.update, the grill move returned nil. Output was “moved false cancelled false bar true key cart carried true”. The original token survived. The control moved an unfinished Carry to the grill and released its reservation. The new kitchen_coverage case also verifies refusal of a split and one successful bar completion.

Source trace covers the earlier window. studio/npc/TrayCarry.luau:369 sets “set.laid = true” before invoking the adapter at :373. LifeFood.luau:337 now rejects this set before Kitchen.move. Kitchen.luau:744 rejects a done Carry even without a tray set.

I ran luau separately on studio/npc/tests/kitchen.luau (61 passed), kitchen_coverage.luau (3 passed), and traycarry.luau (29 passed). No Studio or gate runs. The earlier plain grill failure and gift-credit issue is independent of this three-file change and remains outside this recheck.

### Brief 90 C · FOOD-07 and VD-22

**Verdict — changes needed.** Reviewed 1a06014a4..d2e09fbf4 in b90c-bar. Server paths below are relative to studio/services/ServerScriptService/DalbitFood. Shared paths are relative to studio/services/ReplicatedStorage/DalbitFood.

1. **High — a carried drink can become unreachable and consume TABLE capacity indefinitely.** ToolActs.luau:539 calls `world.lay(carried.entry, key, world.landing(spot, at), spotId)`. EatHandWorld.luau:144 resolves `key = groupOf(key)` for its folder. CarriedItems.luau:119–122 and 231–238 retain the old SurfaceAttribute, writing only `{ [A.Pivot] = at, [SA.Spot] = spotId, [A.Held] = TableItems.NONE }`. Carry a full Cart_1 glass to a Stand at another Open group. Tables.luau:630 returns `if top ~= nil and top.key == key then top.surface else nil`. The foreign ID fails pickup (HandServer.luau:226) and every local vacancy pass (FoodTablets.luau:436, `Tables.entrySurface(key, entry) == surface`), while FoodMeals.luau:315–339 still counts the glass. Within one group the old booth can clear the new booth's drink. An unmarked tool defaults to the primary even at a sibling. Scrap uses the same path at ToolActs.luau:610. **Direction** — use the hand's destination stamping rule for Tool lays, clearing obsolete identities away from registered tops. Test cross-group and sibling moves through pickup and cleanup.

2. **Medium — pouring or mixing into a laid glass fails at a sibling booth.** HandServer.luau:467 sets `seated = d.surface` for HandKey. Shared HandTools.luau:279 returns `on, scene.key` for a seated click. Shared ToolHit.luau:123,136 takes the pick's ID but the scene's key. Shared ToolIntent.luau:209,259 sends `i.key, i.id = hit.key, hit.item`. A seated bottle pour into a glass on a secondary ECLIPSE top consequently looks in Tables/<surface> (HandServer.luau:262, shared TableItems.luau:261), while ../DalbitBars/Bars.server.luau:476 writes `TableItems.table(tablesRoot, d.key, nil)` under the group. **Direction** — retain the picked entry's TABLE key separately from the spot key and test a seated sibling pour and mix through server lookup.

3. **Medium — a nearby held glass is judged against the distant primary counter.** HandServer.luau:260 returns `diner, if diner ~= nil then m.seatKey(diner) else nil` for a held target. EatWorld.luau:77 resolves the group. HandServer.luau:225–226 uses `if target ~= nil and target:IsA("Configuration") then Tables.entrySurface(key, target) else key`. A diner Model takes the group fallback. Two diners together at a distant Open booth cannot pour into one another's held glasses because neither the exact seat nor distance matches the primary. **Direction** — resolve the recipient's actual seat surface for held pours, retaining the person-distance and movement checks. Test a pair near each other far from the primary.

#### Evidence and limits

Ran git diff and source traces of registration, prompts, hooks, standing selection and departure, held meals and tabs, follow, CHECK, reach and vacancy. Ran luau on each server tests/{food_hooks,food_follow,food_sittings,open_tables,table_surfaces,food_wire}.luau. Respectively 24, 17, 9, 19, registration PASS and 18 passed. Shared tests/{tool_hit,tool_intent,hand_rules}.luau passed 11, 27 and 36. Build commit a1599a496 arrived during review without changing these runtime files. The above failures are source traces across module boundaries, outside the tested combinations. The Play recipe in docs/detail-notes/90 was untracked when inspected. Extend step 3 to transfer a full glass to a different group, then between sibling tops, pour into placed and held glasses, and confirm only local vacancy clears it. No Studio, live multiplayer, gates or build verification in this assignment.

### FOOD-07 / VD-22 construction review

**Pass for coordinated construction only.** No actionable defect found in b10d656da..31cf0942e against plan-play-third.md C. Live acceptance remains open.

I checked git status -sb, rev-parse HEAD, git diff --check and the seven-file diff on b90c-barbuild. Clean checkout and no whitespace errors. I traced tabletPlace, TabletPlaceTag and placeSeats callers, b23-7/8/12/14 and the retained procedure in the logs worktree/barbuild/refresh.md. Kit stamps the relative frame and usable extent. PlaceSeats partitions seats by holder and nearest top, retains the group key and marks only the seven GlassBar_Lounge tops Assigned. The piano marker has no lay area. OnFrame preserves local attributes. VIP offsets use the same dimensions and gap. No part, device, prompt, grill, menu, service ownership or generated page changes found. Snapshot geometry cannot certify metadata.

I independently grouped check.log by key with awk and checked duplicate IDs and up vectors. All 59 IDs distinct and upright, 216 seat refs. Cart home, garden and lounge have 1/2, 8/10 and 1/8 surfaces/seats. Glass bar and lounge have 1/7 and 7/35. Umbra and Eclipse have 20/82 and 21/72. This matches +52 attachments, +52 folders and +52 list pointers over seven legacy groups. SeoulPlanTowers22.luau lines 4151–55 and 4253–61 name TeaTable part 3741 and four cushion rows 3808–11. With a complete park expect 60 surfaces, 220 seat refs and five devices.

I compared mock.log and mock2.log byte for byte. Both report 57,466 parts, 459 lights, four device clearances, two tower clearances and 196 seat lays. The committed mock checks group coverage, uniqueness, top heights, refresh and a rotated synthetic tea row. It does not independently assert every local seat assignment or detect equal local offsets exchanged between identical hosts. The separate integration.luau and integration2.log report two successful transformed registrations and stale identity checks against a companion runtime. The construction commit alone still keeps only the first same-key anchor (Tables.luau lines 723–762). Use the complete integrated runtime before Play.

Require Edit preflight, verified streams and roots, an unparented clone with internal references, two matching passes and zero geometry diff before a released refresh. Compare each surface ID to its host, seat identities, device pose and attributes. Stop on unknown content or partial generations. Check the park separately and retain its instances. Include distant booth service in Play given the 6.476-stud Umbra booth edge distance in check.log. No new standing devices are introduced. I reviewed logs only and did not independently reproduce cache modes, run gates, inspect Studio or verify deployed metadata, multiplayer or delivery.

### Brief 90 C follow-up — FOOD-07 and VD-22

**Pass for the three previous findings.** Reviewed the integrated b90c-bar revision 57ba22ecb1239a8552680e8b4452d985508e5257 using git diff d2e09fbf4..57ba22ecb -- studio/services and traced callers. The worktree was clean.

1. Carried items now take both destination values from EatHandWorld.luau:141–154 via ToolServer.luau:146. CarriedItems.luau:232–243 updates the surface on each lay and clears it on a ledge. The regression exercises transfer across groups, sibling surfaces, scrap and ledge, then checks lookup, surface filtering and occupancy.
2. ToolHit.luau:123 preserves the picked TABLE ID separately. ToolIntent.luau:177–182 uses that ID for entry actions while spot landings retain the local key. The regression resolves the resulting pour and mix intents through TableItems.find.
3. In 4fd0af5fb, HandServer.luau:260 and 460 share Tables.handKey. Tables.luau:623–635 validates the seated recipient and resolves their Open surface. The local reach test passes with the primary out of reach and rejects a lost occupant.

I ran luau on studio/services/ServerScriptService/DalbitFood/tests/{table_surfaces,open_tables}.luau (registration PASS and 19 passed) and studio/services/ReplicatedStorage/DalbitFood/tests/{tool_hit,tool_intent,hand_rules}.luau (11, 27 and 36 passed). Two direct runs lacked fixture setup. From the repository root with d=studio/services/ServerScriptService/DalbitFood, luau "$d/tests/meal_panels.luau" -a "$(cat "$d/FoodMeals.luau")" passed 1 after supplying the source, and python3 -B studio/gates/luau_bundle.py "$d/tests/carried_surfaces.luau" passed after resolving the BuildingFrame symlink through the fixture runner.

Offline evidence only. I did not exercise live remotes, multiplayer pours or timed staff cleanup. The transfer test checks the vacancy filter input, not a complete staff job.

## SkyBar correction at 935c3f31a

**Pass for construction.** My earlier review missed the unrelated SkyBar_1 row. At 31cf0942e the generic context path would have moved this seat-only marker and classified it Open on a fresh build. The three files changed in fece0f332 compare identically to 935c3f31a by git diff. The integrated SeoulRows.buildFixtures now scopes the physical surface to the garden key. SeoulPlanTowers4.luau lines 3479–86 carry tablet flag zero, an authored offset and three seat references. Kit.tabletMarker keeps that offset, tag, service fields, Tablet=false and the list without adding Class or surface attributes. The separate Jeongja row remains a device. The new synthetic mock checks marker pose, tag, key, false flag, seat link and four absent attributes. Reviewed committed files only. No tests or Studio checks performed on this follow-up. Exclude SkyBar from the eight-group migration totals and preserve it separately.

### Brief 90 combined account compatibility

Two findings for ee584a0e6..a9c60acef in b90c-accountmerge. Paths below start at studio/services.

1. **Medium – delayed set verdict clears newer progress (ACCOUNT-17 / VD-13 integration).** ServerScriptService/DalbitMix/MixLineApply.luau:561 captures “sources[id] = sourceOf(ctx, id, now)” while a vote is pending. A failed vote completes that deferred turn (ReplicatedStorage/DalbitMix/MixLineVote.luau:185–192). MixLineApply.luau:387–392 reuses “score.sources[id]” and calls “ctx.deps.setRated(id, word, source)”. ServerScriptService/DalbitGoals/GoalsRun.luau:521 takes “at = if source ~= nil then source.at else deps.now()”. The default snapshot path does “rules.GoalRules.ensure(state, ctx.now, ctx)” at 230 and “rules.GoalRules.ensure(entry.state, now, context(player, view, now))” at 411. Both dates replace the draw. A Sunday set resolving after a Monday event therefore clears the new week's progress. Use monotonic periods or retain legacy arrival time for delayed events.
2. **Low – existing repair contract becomes unreachable (ACCOUNT-05 / VD-07).** ReplicatedStorage/DalbitGoals/tests/goals.luau:277 uses “GoalMatch.newEntry("removed-night-goal")” for a repairable unfinished NIGHT. ServerScriptService/DalbitProfile/ProfileSession.luau:20 runs “local checked = Decode.read(data)” at preflight. ReplicatedStorage/DalbitGoals/GoalDecode.luau:108 asserts “first ~= nil and C.Tonight[first.id] ~= nil” before any repair. The fixture now blocks loading and both writers even for unrelated updates. I found no shipped retired ID in the GoalsConfig and GoalsNames history, so actual affected accounts remain unknown. Align the preflight contract with the supported unfinished NIGHT repair while keeping ambiguous payment data protected.

#### Independent checks

Git status clean at a9c60acef. Used git diff, git show, git log and rg to trace legacy writers, ProfileSession.configure, both save transforms, purchase acknowledgements, Food refresh and Mix event timing. The default keeps unmarked wraps and legacy goals. Marked retry effects and goal replay are opt-in. No additional verified ownership issue.

Luau stdin from ServerScriptService/DalbitGoals/tests with the test's own clock and fake ProfileApi

~~~sh
{ echo do; sed -n '1,158p' goals_run.luau | sed 's/--.*//'; echo 'local h=newEnv(1,{N.Role.HallDj}); h.now=math.floor(NOW/DAY)*DAY+2; h.run.load(me); h.run.granted(me,{id="entry",kind=G.Enter,area=N.Area.Eclipse,points=0}); local function show() local s=h.sections[N.Section.Saved].state; print(s.tonight.day,s.week.week); for _,row in s.week.goals do print(row.id,row.have) end end; show(); h.run.setRated(me,{token="outgoing",at=h.now-4}); show(); end'; } | tr '\n' ' ' | luau
~~~

Day 35004 and week 5001 both times. WeekVenues fell from 1 to 0. Replacing G.Enter and area with G.Shift and role=N.Role.HallDj also took WeekShifts from 1 to 0.

Luau stdin from ReplicatedStorage/DalbitGoals with R=GoalRules, D=GoalDecode, M=GoalMatch and N=GoalsNames

~~~luau
local c={now=100,daySeconds=10,seed=1,roles={},umbraFound=false,missingCard=false,canGiftMoon=false}
local s=R.ensure(nil,c.now,c)
local raw={state=s}
print(pcall(D.read,raw))
s.tonight.slots[N.Slot.Night].goals={M.newEntry("removed-night-goal")}
print(pcall(D.read,raw))
R.ensure(s,c.now,c)
print(pcall(D.read,raw))
~~~

Observed success, failure at GoalDecode:108, success. No full suites, Studio, HTTP or production reads per scope. Actual live vote timing and save population unverified.

### Brief 90 medium review

Pass for a9c60acef..80ee7d1cbff5f568b7a17b6acbb2c477f4d5acd1 in clean b90c-medium. No verified defects in the assigned changes. Handoff workflow excluded by request.

I checked the 22-file diff against plan-medium-third, validation-medium-third, ACCOUNT-07/08 and the two compatibility cases. In ReplicatedStorage, DalbitWork/WorkNames and WorkConfig supply the Job counters. DalbitGoals/GoalsConfig separates roster eligibility, Job evidence and station hints consumed by player/client/WorkGoal and WorkCard. ServerScriptService/DalbitProfile/ProfileGrant rejects ambiguous Job counters. DalbitGoals/GoalsSignals and GoalsRun keep Job and Stat delivery separate and leave rated events roleless. ProfileRanks.read supplies the actual next step to GoalsContext through ProfileApi, including the first promotion and no successor at maximum. No mode or settlement change.

#### Independent checks

- git status -sb, git rev-parse HEAD and git diff --check a9c60acef..80ee7d1cb were clean. Inspected runtime and test changes with git diff, rg and sed.
- ACCOUNT-17 / VD-13. I reran the delayed rating example via luau stdin using lines 1–158 of DalbitGoals/tests/goals_run.luau and N.Role.Dj. At midnight plus two seconds with a source four seconds earlier, day 35004 and week 5001 remained stable. WeekVenues stayed at 1 and WeekSet advanced from 0 to 1. Snapshot mode credits arrival week. The optional ledger retains source time.
- ACCOUNT-05 / VD-07. I ran the command below. Both default and ledger preflight accepted the repairable unfinished NIGHT cases. The test checked partner progress, swap preservation, payment after legitimate completion, and rejection of unsupported version, completed unknown, malformed count and wrong pool. All five overlap cases passed with Table/Work/week counts 2/8/2. Joint outage and retries passed at 7 and 26 writes. The real meal case explicitly excludes two replayed base meals (+40 MOON) from its fixed-goal assertion. This pass does not establish general base-grant idempotency.

~~~sh
python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitProfile/tests/goal_overlap_probe.luau kit studio/npc/tests/kit.luau
~~~

Offline scope only. I inspected the eligibility and HUD fixtures without running suites or gates. Isolated Play still needs to confirm actual unlocked station hints, bar and deck producers, GOOD/GREAT verdict delivery and first promotion with one weekly payment. No Studio or production data access.

### Bond review — pass

I found no blocking or lower-ranked defects in e119f268889dad26b34ee9ea928c3bd9189106c4 against plan-bond-third.md, validation-bond-third.md and brief 74 answers 9, 10 and 26.

- FOOD-04 / VD-18. FoodBondWorld checks the reported folder for direct moves and current placement for Fill and Tick. FoodBond retires the previous watch on either source pruning or destination discovery before scoring. Identity guards protect a fresh watch after return, and BondRules.forget removes both timer and breach state. CarriedItems keeps same-entry carry separate from setting copies. I traced both key orders, inactive destinations, removal and reset. tests/food_bond.luau checks the destination reaction key, listener lifetime, pending timer and stale callbacks.
- FOOD-22 / VD-28. EatDrinks gates instant notification on room before filling and held notification on the latched increase after spill and water handling. FoodBond skips an unresolved recipient before creating state. Independent refill credit, self-pour rules, meal continuity and CHECK payment remain intact. tests/drinks.luau covers immediate release, full holds and overflow with drain and spill assertions, instant targets and positive multi-tick pours. The bond fixture checks unknown recipients.

I ran git status -sb and git rev-parse HEAD in b90c-bond, inspected git show and searched construction and listener sites with rg. The worktree was clean. git diff --check HEAD^ HEAD produced no diagnostics. The five changed files are under studio/services/ServerScriptService/DalbitFood. No build or place changes.

Source review only. I did not run tests, suites, gates or Studio. In isolated multiplayer Play, leave a diner at A, SWITCH a drink to B, empty and refill there and compare both bonds and reactions. Check same-table pickup, a short full pour and overflow. Actual deferred ancestry timing and replication remain unverified.

## Third delivery verification

- TestPlace2 at 95bb20cb5 retained the occupied seat on descent. At the supported landing the player stood, the weld and occupant cleared, and the same car disappeared. At 88656a30d the lobby refused an obstructed summon directly on desktop and phone. A lawn summon, boarding, cooldown and dismissal worked. Offline replay found every one of 2,216 bearings blocked at the lobby. A supported route there remains unavailable. The phone pending state and multi-passenger cases remain unverified.
- TestPlace3 exercised real VIP contact, hold denial, climb, authorized prompt and restoration with isolated eligibility and presence fixtures. No real staff entitlement or multiplayer claim. TestPlace cleared the untouched lounge soju after 17.66 seconds of vacancy. Quick return covered offline only.
- TestPlace at 208ad0f9d ran without game-script errors. Profile access was denied. GOALS showed PROFILE UNAVAILABLE, a server shift started, the DJ line was free and music advanced. No confirmed clock-out, live settlement, purchase or store test. Late attachment and replacement are offline checks. Default snapshot mode uses arrival time for delayed ratings. The optional ledger uses source time. Base meal replay after grant eviction still produced two meals and 40 extra MOON in the isolated probe.
- After detached trials and owner authorization, TestPlace3 received 52 new attachments with seat lists and 52 links. Seven existing groups now cover 59 anchors and 216 seats, 52 Open and seven Assigned, with four device poses unchanged. TestPlace2 received four Jeongja attributes, unchanged 82 descendants. Neither operation changed geometry.
- At 57ba22ecb, TestPlace3 standing MENU closed on walk-away and reopened. Beer glass 573 and bottle 574 arrived clear of the device. Stool 2 received glass 575 and bottles 576 and 577. Seat 15 in UMBRA received glass 603, equipped and returned to the same top. One visit job warned after three failed walks. Table counts changed with the order. Shared limits and multiplayer transfers still need direct coverage.
- TestPlace2 opened MENU standing and seated the tester by review. Tea pot 329 and cup 330 arrived on server and client. CHECK ended in THANK YOU. Zero WON is expected under decision 41. Sipping unverified. A floating card warning appeared. Both places returned to Edit. The 20 drink suites and part of the role selection overlapped the cart Play by mistake. A sandboxed gate stopped before creating its base. Combined checks began after all four places were in Edit.

### MOTION-01 / VP-19 — Pass on source review

I reviewed dfd8c42f8576aacb0fac71d677ab701e1d314104 in the lift worktree against the lift sections of 90perf.md and 90perfvalidation.md. No findings.

- LiftBodies.luau lines 167–247 preserve direct Humanoid root equality, player exclusion from NPC results, nested ancestor traversal and model-keyed root identities. Both wrappers still query independently. A cab shares one filtered overlap. Touch bypasses projection after root eligibility. The remaining path uses the same floor frame and bank inverse, with both endpoints included by LiftGeometry.luau lines 456–460.
- LiftLoop.luau lines 194–230 use one roster within scan. I traced the clock, Dispatch calls and separate doorway query through the final roster loop and found no intervening yield or membership mutation. Each ordinary car still resolves current characters and roots. LiftState.luau lines 148–161 preserve the live boarded override. RideStart, requests, moves and set-out omit the roster. Rescue order is unchanged.
- tests/lift_occupancy.luau lines 212–309 drive a due heartbeat and compare exact model/root pairs, attributes, rescue eligibility and dispatch flags. Cases cover empty cars, duplicate NPC roots, limb-only NPCs, nested contact outside the footprint, missing character/root, a turned bank, floor and reach boundaries, above and below, changed roster and position across scans and before a direct check, and live/dead moving riders. The synthetic doorway uses a separate rootsIn call matching LiftCars.luau lines 68–70. Real door timing and rescue effects are outside this fixture.

I used git status -sb, git rev-parse HEAD, git show, git diff --stat and --check against 0e64a9874 for studio/lifts, rg and sed. Clean branch, four changed files, 348 insertions, 27 deletions, no whitespace errors. Source arithmetic for six ordinary cars and twenty rooted noncontacts gives 12 → 6 cab overlaps, 7 → 1 roster reads, 240 → 120 projections and six unchanged doorway calls. The mixed scan expects three projections and the moving scan zero cab overlaps or projections. Baseline cost failures accumulate until after identity assertions.

These counts are derived from source. I did not execute the temporary-file bundle, suites, gates or Studio under the read-only source assignment. No timing or live behavior claims.

### Brief 90 independent diff review

**Pass** for MOTION-49's empty case at e676af335 and the isolated bar correction at fd3b353fa. No findings.

Under studio/services/ServerScriptService/DalbitSkyCar, SkyCarPilotServer.luau:320–351 builds a dense list with table.insert before reverse traversal. Only the valid airborne branch changed. SkyCarPilotPlace.luau:317–322 returns true before sampling an empty list, so that check makes zero pose calls and the caller still sends pause(false). SkyCarFleet.luau:370–379 clears a hold and corrects Start. Waiting, cleanup and launch retain their existing paths. Populated checks still construct the full remaining corridor and use the same chord order, margin and endpoint. That cost remains open.

I inspected tests/skycar_replacement.luau's 19 comparisons across four phases and successive occupancy changes, and tests/skycar_pilot_glue.luau:455–475 for heldStart continuity. These check pure decisions and pose math. Actual pause wiring was traced in source only.

At fd3b353fa, DalbitBars/Bars.server.luau:50 loads EatNames before line 303 uses EatNames.MODULE.Spots. DalbitFood/EatNames.luau:116 defines Spots = "Spots" in the frozen module table. The parent remains unchanged and git ls-tree confirms the shared Spots.luau exists.

I used git show, git diff --check on both commits, rg, sed and luau-compile --null on all four changed files in their respective checkouts. Both diffs passed whitespace checks and all four compiled. No suites, gate, Studio, Play or timing checks by assignment. I did not reproduce the reported 43-pose baseline or verify live docking. No plan or built geometry changes.

## Integration at 2237ca7f6

The first combined check found Bars.server at 17 literal accesses against 16. The reviewed correction reads EatNames.MODULE.Spots and passed nine focused suites. The combined check then passed, followed by the delivery gate and 163 selected suites (117 run, 46 cached). The main checkout fast-forwarded. Studio mapped sizes matched with the place-only sky mask.

The approved MOONLIGHT trial used fresh build sources and detached copies. All seven Building totals matched TestPlace3 across 17,866 geometry rows. The garden tea table measured 75 rows, checksum 157406998. Originals remained unchanged until a separate director release. The writer verified the same frozen original instances, repeated the trials and applied ordering metadata once. Main lounge, portal garden, portal terrace, lower bar, bar lounge, UMBRA and ECLIPSE respectively hold 1, 8, 1, 1, 7, 20 and 21 anchors with 8, 10, 2, 7, 35, 82 and 72 seats. The tea table retained its four references and received four attributes. SkyBar_1 remained separate. No save or publication.
### CITY-05 source review of 5c6ba2ce9

**Pass for stationary placement suppression.** No findings. The clean b90c-traffic worktree was at 5c6ba2ce9 with parent 0e64a9874. I checked git show, git diff --check HEAD^ HEAD and the runtime readers with rg. Only CarModel and its test changed.

CarModel.luau:64–91 compares all four exact scalars on a continuously visible record, records them after place returns and calls show before updating visibility. CarMotion.client.luau:32–88,156–165 initializes a fresh hidden record per car, uses x/y/h for the frame and s for spoke spin, and still samples time and range each frame. I found no competing writer. StreetSound.client.luau:91–114 tracks PrimaryPart and InRange transitions. SkyCarPilot.luau:341–360 queries bounds. Moving cars retain their per-part work. Assembly conversion remains separate.

I ran `luau studio/context/tests/carmodel.luau` (36 passed, 0 failed plus the callback assertions) and `luau studio/sound/tests/streetsound.luau` (10 passed, 0 failed). I also piped the parent revision’s present function and the new paired fixture into Luau in memory, using the unchanged model for poses. It printed 37,058 placements and failed the new count assertion as expected. The new implementation made 14,429 placements. Both runs had 37,058 visible samples, 22,629 repeats and zero measured entries. No historical count drift.

The fixture at tests/carmodel.luau:30–102 starts each of 57,600 pairs hidden, warms at t − 1/60, measures only t and independently checks smooth pose range in world coordinates, including road height and the sign of plan y. Callback observations check retained visible output and transition order independently of the cache. The schedule has no measured entries, so the original trace and lines 104–127 supply the explicit reveal, re-entry, independent field changes, hidden motion, interleaving, replacement and failed-placement retry evidence.

**Deployment remains unverified.** default.project.json:25–26 maps the template to ServerStorage. Traffic.luau:175–202 clones CarModel into Atomic Traffic and CarMotion.client.luau:20–23 requires that sibling. Template sync alone leaves the built clone stale. For authorized deployment follow docs/ops/build.md:255–284, expect only Traffic > CarModel source on a matching base, stop on surprises and verify applied source using the source-aware fingerprint (SeoulFingerprint.luau:314) and readback. No suites, gate rerun, Studio or Play under this assignment. Live resume, spokes, lamps, moving hum, hide/mute, return and streaming remain unverified. Callback counts establish no frame-time or FPS result.

### Live readback

The independent reader counted 60 classified anchors, 220 distinct seats and five devices, including Jeongja. The unclassified SkyBar_1 retained its three seats and Tablet=false. No other active group appeared. The owner was notified to save without publishing. A previous save error appeared in the console, so do not assume a save succeeded.

At 2237ca7f6, TestPlace2 Lift 1 held the doorway on two readings. A stationary jump rose from 35.80 to 41.40 and returned. The car and avatar descended 20 studs from 151 to 150. After exit the controls disappeared, doors closed and DoorHeld cleared. Passenger count was not exposed. No game-script errors observed.

### ACCOUNT-04 / VD-08 — Pass for partial reduction

Reviewed a5a723a81ba88c229f31b4313aa2eebb56d2f9b7 against 8c1259b5c in b90c-workview. No findings. Paths below start at studio/services.

- ServerScriptService/DalbitProfile/ProfileState.luau:48–54 hides missing and unready profiles. ProfileApi.luau:211–216 and ProfileApiRuntime.luau:199–264 preserve nil on unbound or missing state. Both reads use the same view, staff status, readiness and departure check, roles and ranks. A ready failed load can still work. A leaver cannot. ProfileRoles.luau:112–131 still uses confirmed unlocks and shifts on backed servers, live passes and current view ranks. Only display skips album sorting, ownership copying, title filtering and extra stats.
- ServerScriptService/DalbitWork/Work.server.luau:281–289 injects the display read into WorkView.luau:44–87. WorkAccess retains full admission reads. ReplicatedStorage/DalbitWork/WorkViewRules.luau:48–64 still masks locks and chips while loading. Per-player error isolation, jobs, host, line expiry, JSON suppression and WorkRequests.luau:104,151 resend resets remain intact.
- ReplicatedStorage/DalbitWork/WorkRules.luau:127–166,318–342 preserves Line precedence and checks configured name membership per chip. Synthetic or unrelated names cannot fill a missing name. No index survives a callback between builds.

I ran git status -sb, git rev-parse HEAD and HEAD^, git show HEAD, git diff --check HEAD^ HEAD, rg, sed and a read-only Python name intersection of WorkConfig.luau:154–267 against DalbitShared/KitNpc.luau. Clean branch and diff check. All 14 chips resolve, only HallDj is line. With 40 ready players and 10 shifts, visits per pass fall from 40 × 13 × 10 = 5,200 to 400. At both 1 and 1,000 grants, 40 full display reads become 40 narrow reads, with 40 merges and 40 encodes still expected. The fixture expects 40 initial sends and zero unchanged sends. ProfileMerge.luau:65–73 still copies and indexes grants, at least 80,000 grant visits at saturation.

These counts are source-derived. I inspected changes to tests/work, contract, profile_api, profile_roles and workview, including isolated state comparisons, forbidden enumeration probes and callback mutation. No suites or Studio under this assignment. The deterministic fake encoder cannot establish Roblox JSON behavior or server timing. Isolated TestPlace coverage remains loading through clock-in/out, role locks, rank updates and respawn resend.

### FOOD-08 / VD-17 — Pass

Reviewed 8c1259b5c..de1ce50b4 on clean b90c-meals. No actionable findings. Used git status -sb, git rev-parse HEAD^, git show, git diff --check HEAD^ HEAD (clean), rg and sed across the six changed files and their readers. Paths below are in studio/services/ServerScriptService/DalbitFood.

- FoodMeals.luau lines 329–366, 455–481 and 663–672 build facts after all visits. A player's single place key contributes to exactly one requested non-Open table when their actual seat key differs. Occupied seats still include nonplayers. Open uses CapDiners. Admission recomputes orders, entries and seat counts. giftsAt still reads current tickets and entries. No shared facts survive publication.
- TableHolds.luau lines 77–125 preserve item, kind and owner grouping, exclusions and rounding before summing by numeric owner. Personal ticket rows still use Player identity and ticket order. The mixed fixture totals 4 + 1 + 1 ownerless = 6, with one separate gift.
- FoodRules.luau lines 188–225 order unique seated keys by numbered status, number and key. Excluding own before filling the cap preserves order and returns fresh rows. MenuServer.luau lines 226–236 and 254–262 validate and fire without yielding or changing shared inputs. Setting.numberOf does prune dead setting parts and invalidate the pieces cache (Setting.luau lines 261–268 and 1306–1313). That call remains after the first orders send, once per grill, and leaves owners, seats, food entries and tickets untouched. No publication reader changes the shared facts.
- Traced tests/meal_panels.luau, tests/open_tables.luau and tests/food.luau against both control flows. Stable 40 players with 20 assigned diners at one key gives 840 → 80 place lookups, 20 → 1 held enumerations and 20 → 1 gift candidate sorts. At 30 with six assigned these are 210 → 60, 6 → 1 and 6 → 1. Six Open diners retain six lookups. Forty with no panels retain 40 lookups and no publication. New diners receive two sends each, unchanged repeats zero. Candidate sorts exclude Tables.all's existing key sort, which still occurs even when gifts are off.

These are source-derived counts. The brief excluded suites and Studio, so I did not execute fixtures, measure speed or verify live behavior. For assigned Play, check transfer and CHECK, near-cap ordering after delivery or clearing, away and Open counts, and own-table exclusion in gifts.

### Test district coverage

TestPlace3 had an older district. Its plan and three traffic scripts differed, so no traffic edits were attempted. Before the next Rojo move, TestPlace2's movement, car and sound scripts matched 2237ca7f6 exactly. Its plan length differed (270824 bytes). MOONLIGHT matched all four templates including the 865477-byte plan. On TestPlace2 at bf18330f9 a detached Traffic clone retained its own plan, sound and movement. Replacing only CarModel produced one fingerprint change and zero changed parts. Forty cars and 57,600 paired observations reproduced 37,058 to 14,429 placements with matching poses. Explicit hide, re-entry and retry passed. Clones were removed. Live motion, streaming and audio are separate checks.

## Performance delivery at bf18330f9

The combined preflight passed and the delivery procedure passed the gate and 74 suites, 71 executed and three cached. MOONLIGHT synced the mapped scripts. Work and dining changes use those scripts directly. The traffic controller consumes a separate clone. The first panel Play found no route from spawn to either control. No interaction result was inferred from startup.

In the fresh TestPlace3 follow-up, PlayKit positioning reached the controls. WORK showed 14 roles, Cook entered ON SHIFT and CLOCK OUT cleared it. At Drinks Cart Seat 2, Kimchi Jjigae quantity increased from one to three and stayed at 3/10 after 3.37 seconds. CHECK showed the correct seat, zero WON and both actions. No order or check was submitted in this follow-up. The quantity was local selection, so server publication counts still rely on the matched fixture. No game-script errors. FoodBus kitchen startup and API access warnings remained.

The MOONLIGHT detached trial at bf18330f9 produced one changed unit, Traffic.CarModel, 7913 to 8353 bytes. All 109868 district rows matched, checksum 996997256. 107248 parts, 584 lights, 66282 structural/locked and zero unanchored. The workspace held 408472 of 750000 parts. No rewires, gaps, refusals or unknown units. The mask started current. The standard graft moved only CarModel, returned equal and reported zero differences.

The writer verified ownership and structural locks, unchanged counts and source parity. After the district stamp changed, the sky mask refreshed from 9da33cad to 9ac0ca43 with 0 dirty tiles of 1295, no capped cells and 50.1 ms maximum slice against a 50 ms budget (inside the two-budget check). The deep gate checked 406713 parts and reported no stale tiles. Glass count 7473 bytes 119568 checksum 558896379 and Tiles count 1295 bytes 935224 checksum 645873961 matched studio/snapshots/skymask.sums. The writer removed its backups and trial references. No other roots were replaced.

After the owner confirmed Studio API access was off, a fresh MOONLIGHT Play observed DAERO_E_3 stationary for 2.008 seconds and then moving 80.12 studs over 2.002 seconds. A spoke rotated 3.13 radians relative to the body. Both inspected lamps were Neon. MixerAmbience connected to HumEmitter. BUS_2 and SMID_1 changed local transparency from zero to one and back. The hum sources disconnected at distance and returned playing at volume 0.5. These checks establish motion and sound wiring, not measured audio quality. The models stayed present so complete stream-out was not observed. No traffic-script errors. Studio reported texture-packing failures and three tester inspection errors. Play stopped, Edit was confirmed and the owner was notified to save. No publication.

## Publication on 26 December 2026

The owner confirmed “published” after the brief 90 delivery at c9c66df66. The last runtime commit was bf18330f9. Verification covered Studio Play and offline tests. Live server behavior remains unverified.

## Fourth batch at 03de76171

[Independent reviews](review-fourth.md) and [plan validation](validation-fourth.md) cover different stages. The implementers worked in isolated checkouts. The director integrated the reviewed changes in the order below. Suite counts for individual branches overlap. See [offline comparisons](performance-ideas.md) and [grant replay](grant-replay.md) for evidence and limits.

| Scope | Reviewed | Integrated |
| --- | --- | --- |
| Legacy gift receipt | 98ca53a86 | e70430e33 |
| Sky path | 0361a034b | 0ddde79c2 |
| Work read | d67c1f34a | 871e25010 |
| Idle timers | 27275647f | 2af993000 |
| Rain carriers | e4bf54358 | 435945361 |
| Replacement corridor | fcddd859e | cee5861a7 |
| Drink ledges | 93c449993 | 925fbf1a0 |
| Guest pay | 29f52b936 | 6605e37e6 |
| Goals publication | 08ceaa842 | 978cf534d |
| District and stair procedures | c8aa3c179 | 81625c8fb |
| Same-DJ rating | 2d97ce173 | adef9c594 |
| Fall guard owners | a365acdcf | 68eb718f7 |
| Wet footsteps | 232464288 | cfccf74a3 |
| Retained purchase refusals | f6551699e | 8a3d76775 |

The director ran mix_vote_ownership, mix_vote_profile, mix_decks (40 passed) and mix_line (56 passed) on the integrated DJ changes. The shared test file merged cleanly. A simultaneous incoming grade now follows the louder change and scores only sampled owners still on the decks. The optional settlement driver remains absent. Default early settlement and pair-vote risks remain open. Rollback compatibility and grant replay still block activation.

### Fresh Studio checks

Rojo 7.8.1 connected in Edit with Two-Way Sync off and initial confirmation enabled. The director verified all four service responses, locks and mapped source sizes against their served revisions. The two test districts retained different road plans. TestPlace2 had two sky-car posts, six pads and the sky mask. TestPlace3 lacked these and retained six unmapped ScratchNeedle scripts. TestPlace had the Building only. No constructor, template graft or metadata change was required.

At 925fbf1a0, the TestPlace2 tester saw NO OPEN SPOT at the Gust lobby and a player-owned PilotCar1 land near (1296.95, −2000.23, −480.57) at the lawn. In natural rain at least 92 emitters stayed active over 183 samples after movement began. No game-script error was observed. The console reported one unapproved sound and a rate-limited Section request. The tester saw SEND AWAY without pressing it.

At cfccf74a3, TestPlace showed SAVING OFF and PROFILE UNAVAILABLE. Studio refused UpdateAsync. The tester saw 13 open roles and Hall DJ, started a Server shift, confirmed clock-out and saw the shift HUD clear. ECLIPSE showed DECKS FREE and JOIN DJ LINE. The music position advanced, with asset-type warnings. No game-script error was identified. The tester could not locate guard tags. TestPlace2 had dry weather on the follow-up. Running sound started and stopped. SEND AWAY returned the landed PilotCar1 and removed it. Wet audio remained unobserved.

At 925fbf1a0, TestPlace3 accepted standing soju ticket 29. The tester saw Cooking with done=true at +81 s, then no row or observed delivery by +116 s. The separate food.drink recipe exposed a Beer tool. Its step-down, foam, empty-stage and pour assertions failed with zero held snapshots and no compatible return spot. This does not establish mesh parity. Manual hover, press and leave changed slot tint. Equipping and taking three sips reduced the fill from three to zero, showed EMPTY and raised TipsyShots to two with the indicator visible and opaque. Reduce Motion and interrupted fades were not observed.

At 8a3d76775 the director ran profile_owed (14 passed), profile_saves (23 passed) and store (33 passed) with both gift and refusal changes. The retained-refusal guard does not reconstruct lost receipts or resolve general award replay. See [the feasibility analysis](plan-retry-fourth.md).

The director verified that ReplicatedStorage.DalbitFoodMeshes was absent from TestPlace3 and present with 594 MeshParts in MOONLIGHT. The missing templates cause a parts fallback, so a recipe looking for the held beer mesh does not test the normal mesh path there. The observed ScrapDish belongs under Settings. Bars delivers into Tables, so the original check did not establish a failed lay. No templates or world roots were edited.

At 8a3d76775, a fresh TestPlace3 tester watched Tables.Cart_1 during a standing soju order. POURING at +0.17 s and ON ITS WAY at +4.22 s preceded both owned items at +30.96 s. SojuGlass and SojuBottle each had Fill 1. NO OPEN ORDERS followed at +31.28 s. Delivery passed. The click did not pick up the glass and return was untested. No game-script errors were observed. Studio blocked GetAsync and UpdateAsync. UpdraftConfig published 60 live and two inactive configurations.

### First delivery

All implementation branches passed their selected suites and code_quality --check-new. The integrated range through 9c074c017 passed tools/land.sh with 89 selected suites (73 executed and 16 cached), no failures and ALL PASS. GitHub main and the served checkout matched. The director verified all 2,154 mapped source sizes across 59 folders in MOONLIGHT. DalbitSkyMask was the only extra folder. The new HudTween and HudTweenLife modules were present. No runtime clone, construction metadata, rebuild or production migration was required. The director notified the owner. No Roblox publication was performed.

### DJ listener follow-up

The implementer checked 68f2fad6f against the same runtime as 9c074c017. The director verified the integrated 201517c62 studio tree matches the tested revision. Twelve selected suites, direct admission tests, file checks and code_quality --check-new passed. See [the separate code review](review-fourth.md#vp-05-dj-listener-eligibility-review) and [matched comparison](performance-ideas.md#dj-listener-comparison-and-remaining-priorities). Queue searches remain open.

At 68f2fad6f, TestPlace3's DJ tester pressed E at JOIN DJ LINE. The same player saw YOU’RE UP, TAKE THE DECKS at 0:41 and 0:34 without taking the decks. Music playback advanced. No game-script errors or repeated DJ permission failures were observed. Studio blocked data access and warned about asset types. No multiplayer payout or live persistence test ran.

The follow-up landed at aa60d88fc. The delivery gate passed with 12 suites, eight executed and four cached. The director verified GitHub main, the main checkout, HTTP 200, the active MOONLIGHT plugin and session lock, all 2,154 mapped sizes and the current WorkAccess and ProfileMerge source branches. DalbitSkyMask was the only unmapped folder. HTTP remained disabled in the game. The owner was notified to save. No Roblox save or publication by the director.

### Owner publication confirmation

The owner confirmed publication of MOONLIGHT after the final sync at aa60d88fc. This covers both deliveries through runtime 201517c62. The Studio tree at 18b235b6e was identical. Live server behavior was not independently verified.
