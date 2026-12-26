# Brief 90 independent code review

Base `ada8f6128`. I reviewed the changes against the original reports and the brief. Scope covers the revisions below only.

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

## OPS-29 / VO-51, OPS-30 / VO-52 and OPS-32 / VO-55 · Initial working diff

Against `639ad3a34`, I reviewed `tools/rs/mcheck/src/flush` including untracked snapshot.rs (SHA-256 prefix `2b6a4f5d7c96`), its dependencies, README and flush tests. Initial tracked diff SHA-256 prefix `b6813e00a343`, tree.rs `6bb254e87f74`. The destination check follows the registered worktree link both ways and compares effective fetch and push destinations. The plan compares both staged and working bytes with committed prefixes and a fixed journal snapshot, including the case where staging reached a later prefix than disk. Waiters and stamps use the canonical main path while the exclusion lock stays shared.

1. **Medium — concurrent staging can enter a local progress commit.** `tools/rs/mcheck/src/flush/tree.rs:179–183` checks the snapshot, then calls `["commit", "--quiet", "-m", &message]`. A user staging a note in that interval loses the staged change into the local commit. The later ahead check blocks publishing that commit, but the index has already changed. Restrict the commit to the literal planned paths.
2. **Medium — push can include unrelated tags.** At `tools/rs/mcheck/src/flush/tree.rs:225`, `["push", "--quiet", REMOTE, &format!("{tip}:{LOCAL_REF}")]` inherits push.followTags. With that setting enabled, a local annotated tag on a reachable progress commit can reach origin alongside the approved ref. Disable automatic tag following for this push.

I verified the relevant Git switches via `git commit -h` and `git push -h` and ran `git diff --check 639ad3a34`. The two findings are conditional source traces. I inspected the disposable Git fixtures without running them.

No Studio, real stores, Docker, landing or Git-writing fixtures were run in this read-only review. Runtime and container results remain outside this evidence. No layout or geometry changed.
