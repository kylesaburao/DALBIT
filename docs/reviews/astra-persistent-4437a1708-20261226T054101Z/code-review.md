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
