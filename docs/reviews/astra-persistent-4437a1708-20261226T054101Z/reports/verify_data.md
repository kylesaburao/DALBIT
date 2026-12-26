# VD independent data and service review

Start UTC 2026-12-26 05:53:44

Deadline UTC 2026-12-26 06:38:44 (2700 seconds)

Assignment — independently verify economy, account and persistence, progression, purchases, social state, work, dining, service, bar and table turnover and their integration at main 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78. Offline inspection only.


## Evidence 05:55:20 UTC

### VD-01 | High | Confirmed | Bug | SHOP lets players confirm a MOON gift the server always refuses

**Profile and SHOP.** With a DataStore, two ready players, sufficient MOON and a priced item the other player lacks, the expected gift is a debit plus a delivery or a clear indication before sale that gifting is unavailable. See `docs/detail-notes/6c-design.md:153` and `docs/prompts/61-monetization.md:218-219`. Instead the interface accepts a recipient and confirmation, then invariably refuses. No money leaves either account.

- `studio/player/client/MoonShopRules.luau:92-117,343` sets `gift = true` for MOON items. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:210-244` returns eligible players with `allowed = not robux or ...`. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau:120-127` filters self, readiness, ownership and policy. None checks settlement. `studio/player/client/MoonPaneRules.luau:320-332` sends `A.Gift`.
- `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:135-137,170-173,732-736,797-798` constructs R and, for every store-backed gift, hits `not ProfileRules.settlementEnabled(R)` and `Reason.NotReady` before the target lookup. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:123-154` omits both inputs required by `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:45-46` (`R.settlement == true` and a positive `R.settlementLimit`). A runtime-source search found no assignment. Only an absent DataStore bypasses the gate.
- Direct checks with `luau` passed `studio/services/ServerScriptService/DalbitProfile/tests/store.luau` (32), `studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau` (12) and `studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau` (6). The store fixture opts in at lines 90-91. The rollout guard is deliberate in profile_owed lines 312-319. The bug is exposing a permanently failing workflow under the shipped configuration. Robux pack and item prompts have a similar guard at `studio/services/ServerScriptService/DalbitProfile/Store.luau:495-502` and also lack product IDs today.
- Direction — share the server's actual gifting availability with the card and target query while retaining the safety guard. Moderate, depends on the profile view contract and purchase UI. Verify real defaults and an explicitly enabled configuration through card, target list and confirmation, with no debit when disabled. Enabling settlement without a compatible budget risks saved data.

## Evidence 05:55:41 UTC

### VD-02 | Medium | Confirmed | Reliability | A full route table can strand a paid pack or item after rollout

**Store receipt handling, dormant configuration.** Current Kit.Store has no product IDs, and `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:6,45-46` explicitly keeps the policy off pending older writers and a budget. This is a code path exercised by the configured store fixture, with no claim of a live charge. It is separate from the current SHOP visibility issue.

`studio/services/ServerScriptService/DalbitProfile/Store.luau:495-516,572-590` checks `Payments.enabled(d.R)` and permits another self pack prompt when other checks pass. With a valid product, an eligible buyer and exactly the configured number of earlier distinct pack purchases, each previous route remains under its PurchaseId. `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:11,27-43,83-92,208-225` persists those routes and allows another only under `room(out.routes, R)`. No terminal write removes them. `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:100-115` clears only the pending product intent. For a fresh ID the successful write thus makes no reservation. `studio/services/ServerScriptService/DalbitProfile/Store.luau:425-445` returns `D.NotProcessedYet` on a missing route every delivery, with no grant and no progress for this or later pack/item receipts. The expected invariant in `docs/prompts/61-monetization.md:134-143,220-223` is grant once after payment.

Static boundary trace with any finite positive integer limit, including a single-slot store after one pack. The 32 passing store cases cover replay and saturation of the **recipient** decision map at `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:919-928`, leaving exhausted **buyer** routes untested. Direction — bound outstanding work while preserving a durable receipt for terminal grants. High complexity due to cross-server replay, recipient write interruptions and existing profiles. Regression should buy two distinct receipts with one slot, interrupt between recipient and buyer commits, then replay both without changing destination or total grant.

## Progress 05:55:58 UTC

Baseline verified by `git rev-parse HEAD`, `git branch --show-current`, `git status --short --untracked-files=no` and `pwd` at the assigned checkout. No tracked changes. Applied MOONLIGHT reviewer and conceptual-first ownership checks. The audit's separate verification instructions supersede brief 32 on independence, timing, tests and scope.

**Checked.** Profile.server owns the player-indexed sessions and publishes State. ProfileSaves snapshots the covered prefix and equips, parks competing writers, preserves later entries, restores dirty equips on failure, and waits through pending work on leave. ProfileLoad checks that a yielding read still belongs to an active, unloaded session. Store owns receipts and StoreSaves does the offline-player write. ProfileRules merges against the actual saved profile. Receipt and intent handling are separate from the rolling grant history. The receipt replay and protected leave cases in the focused runs above passed. Rejected an apparent duplicate receipt on an overwritten intent after reservation because the route and conditional intent clear carry the original identity. A failed-load purchase retaining an item is an explicit decision b25-15. The deliberate rollout gate is documented at ProfilePayments line 6. No live service behavior observed. Remaining checks include reward deduplication, avatar/player lifecycle, goals and social, work, order and service transitions. No interruption.

```
D studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau
D studio/services/ServerScriptService/DalbitProfile/StoreSaves.luau
D studio/services/ServerScriptService/DalbitProfile/Store.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau
S studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/store.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
S studio/services/ReplicatedStorage/DalbitShared/KitStore.luau
S studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau
S studio/player/client/MoonPaneRules.luau
S studio/player/client/MoonShopRules.luau
S CLAUDE.md
S docs/DECISIONS.md
S docs/ops/rules.md
S docs/prompts/61-monetization.md
S studio/Workspace.README.lua
```


## Evidence 05:56:44 UTC

### VD-03 | Medium | Confirmed | Bug | Saved VIP cosmetics remain on display after verified pass loss

**Account, avatar and dining flair.** A non-staff profile saved with `equipped.PIN = "vip_crescent_pin"` and the VIP pass, then refunded, should lose the VIP-only pin on a successful ownership refresh. Former MOON title purchasers retain their actual ownership. See `docs/prompts/61-monetization.md:62,91,98` and `studio/services/ReplicatedStorage/DalbitShared/Catalogue.luau:1754-1758`. This is conditional on pass IDs and formerly entitled accounts, not demonstrated in a running place.

`studio/services/ServerScriptService/DalbitProfile/StorePasses.luau:75-94` records the successful negative lookup. `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:95-99` clears the pass. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:237,366-378,425-426,523-528` copies existing equips and runs `ProfileRules.usable` only for incoming `ledger.equips`. The untouched saved pin survives despite failing that function. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:237-252` calls wear and flair and uses the equipped title directly. `studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau:142-160` uses `v.equipped[slot]` even when rebuilding a fresh character, and `studio/services/ServerScriptService/DalbitProfile/ProfileView.luau:50-54` publishes it.

The passing store tests (lines 478-494 and 521-530) check removal of the pass and the usability predicate separately. Neither supplies an equipped pass-only item to the merge. The focused profile_view case also passed. Direction — apply current usability to saved display slots in the profile view. Small to moderate. Cover a saved pin, a cup and a legacy owned title on refund, failed lookup, rejoin and STAFF override. Avoid erasing unknown forward-version items during persistence.

## Evidence 05:57:44 UTC

### VD-04 | High | Strong evidence | Bug | Moving a served meal can earn a second first-toast payment

**Dining and progression.** Have two diners with drinks toast after service at A. Move the first diner with SWITCH to B, then have a valid group toast at B once the first cue is over. One meal follows the move, retaining its service and start. Its first toast should earn MOON and later toasts should only advance the stats. The same diner instead receives the award twice. `docs/DECISIONS.md:1995,2011` specifies the first toast only and also describes the original table-based convention. The explicit current meal contract in `docs/detail-notes/6b/interfaces.md:204-208,220-222` says a moved meal keeps its start and takes its final table's name.

- `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:152-157,233-245` assigns `meal.key = toKey` to the existing record. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:740-745` uses the current key in `FoodRules.mealId` for any served meal. `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:167-172` formats key, user and start. `studio/services/ServerScriptService/DalbitFood/Food.server.luau:219` passes this accessor through Eat to `studio/services/ServerScriptService/DalbitFood/Toast.luau:208-214`.
- `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:121-132` forwards both strings to `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:801-815`. Each new `session.memory.toasted[ev.meal]` pays `R.earn.Toast`. At current base rates two cues grant 10 instead of 5. Cleanup at line 723 clears only B. A served but never bitten meal can also leave a marker because completion requires a bite. Markers last until session teardown.
- The source of `studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau:819-831,856-869` explicitly treats `a:1:0` and `b:1:0` as two meals. Those are the same transition a move produces. The direct profile test needs bundled source arguments, so this is a static integration trace. The separate profile_hooks tests passed 7 cases.
- Direction — carry a stable award identity for a sitting independently of the current table used by social and venue goals. Moderate coordination between FoodMeals, Toast and ProfileHooks. Exercise two tables, a return move and an ended meal without bites. Preserve toast counts and legitimate payment on the next meal.

## Evidence 05:58:34 UTC

### VD-05 | Medium | Strong evidence | Bug | Friends at a tablet-only table cannot qualify for WITH FRIENDS

**Social progression and food.** Two friends start directly at the two stools of Cart_1, with no grill reservation. One places an order, receives it, consumes at least the MEAL minimum, and ends the meal while the other remains seated. The contract groups Cart_1 as a TABLE (`docs/detail-notes/6b/interfaces.md:411-416`) and the goal rule says a Meal at a table checks friends (`studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:13-14`). No documented grill-only condition was found. Under that reading a friend should qualify, yet the friendship check receives no candidates.

`studio/services/ServerScriptService/DalbitFood/FoodFollow.luau:62-75` and `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:520-536,574-596,651-669,195-204` support a regular served meal there. `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:71-87` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:730-745` carry the final table key. But `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:112-119` asks only `Setting.placeOf(player)`. `studio/services/ServerScriptService/DalbitFood/Setting.luau:1283-1292` returns a held grill place. `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-153,165-173` runs Setting.seat over `Tables.all()`, which reads the grill registry, distinct from the tablet places in `studio/services/ServerScriptService/DalbitFood/Tables.luau:151-152,290-297,336-342`. The contract at interfaces lines 458-459 explicitly excludes Setting.seat for these seats. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:285-309` thus never grants the play bonus.

The focused goals_run suite passes 42 cases but injects `env.at = { me, pal }` at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:318-328`. Direction — resolve present diners from the actual table class. Moderate due to held grill places and separate tabs. Verify true/false friendships at Cart_1, another group sharing a place name and a held grill plus independent tab, preserving one grant per meal.

## Progress 05:58:48 UTC

**Profile and dining integration.** Traced the served meal ID from FoodMoves and FoodMeals through Toast, ProfileHooks and ProfileRules into GoalsRun. Followed the grant, stat and purchase callbacks, first authoritative load, area changes, the relationship cache and the client gift paths. Distinct guards include a stale SWAP day check, a payment-ID acknowledgement, the check that a yielding friendship result still belongs to this player's meal memory and a character identity check before redressing. The saved STAFF access path is distinct from recorded ownership. No duplicate grant inferred from the same ID within grant memory. A possible friend-cache race on leave and immediate rejoin still needs assessment.

Direct `luau` runs passed for profile_view (1), profile_earn (15), profile_hooks (7), goals_run (42), goals (31), meal_bites (4) and food_follow (14). A direct `luau` invocation of DalbitProfile/tests/profile.luau stopped at its line 15 argument assertion. Its header requires the Plan and Kit source bundle. No bundle was written. Existing coverage does not establish the live wiring between seating and rewards. Still reviewing goals, work execution, persistent sections, ordering and service transitions. No interruption.

```
D studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
D studio/services/ServerScriptService/DalbitProfile/StorePasses.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileView.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileUpgrades.luau
D studio/services/ServerScriptService/DalbitGoals/Goals.server.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau
D studio/npc/FriendCache.luau
D studio/services/ServerScriptService/DalbitFood/FoodFollow.luau
D studio/services/ServerScriptService/DalbitFood/FoodMoves.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_hooks.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_view.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_earn.luau
S studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau
S studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau
S studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau
S studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
S studio/services/ReplicatedStorage/DalbitShared/Catalogue.luau
S studio/services/ReplicatedStorage/DalbitShared/KitFood.luau
S studio/services/ServerScriptService/DalbitFood/Food.server.luau
S studio/services/ServerScriptService/DalbitFood/FoodMeals.luau
S studio/services/ServerScriptService/DalbitFood/FoodRules.luau
S studio/services/ServerScriptService/DalbitFood/FoodHooks.luau
S studio/services/ServerScriptService/DalbitFood/FoodSittings.luau
S studio/services/ServerScriptService/DalbitFood/Toast.luau
S studio/services/ServerScriptService/DalbitFood/Tables.luau
S studio/services/ServerScriptService/DalbitFood/Setting.luau
S studio/services/ServerScriptService/DalbitFood/Eat.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_follow.luau
S studio/services/ServerScriptService/DalbitFood/tests/meal_bites.luau
S docs/detail-notes/6b/interfaces.md
S docs/detail-notes/6c-design.md
```


## Evidence 05:59:39 UTC

### VD-06 | High | Confirmed | Bug | FEED A PLAYER cannot receive the event emitted for a team delivery

**Work and daily goals.** A worker draws FEED A PLAYER and completes an eligible dish for a player diner with another participant and no cooldown. TEAM pays, yet the work goal remains at zero. This also holds up the daily all-done bonus, with no replacement if the slot was drawn by SWAP.

`studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:95-107,149,177` draws FEED and accepts only `K.Team`. A player with any available role qualifies via `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:75-79,115-121`. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:187-198` hooks delivery. `studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:68-86` calls `ctx.api.grantPlay` after the team rules settle a ticket. `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:222-225,240-244` routes this through `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:930-933` as `KIND.Play`. `studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau:49-58` preserves that kind. `studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau:14-15` explicitly says Team is declared and never fired. `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:35-45` drops Play. The startup spelling check at lines 80-89 succeeds because the constant exists.

Focused goals (31) and goals_run (42) passed. `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:571-572` explicitly skips a drawn FEED in the work case. Direction — supply a dedicated team-delivery event to the goal matcher, retaining the payment rules. Moderate. Exercise one actual worker-to-player delivery through the profile event translation, plus a non-team Play credit and an unrelated diner. Mapping every Play credit to Team would miscount rewards.

## Evidence 06:00:09 UTC

### VD-07 | High | Confirmed | Bug | The nightly draw includes TAKE A PHOTO without a photo event

**Progression and photo mode.** Draw TAKE A PHOTO as the only night goal, use PHOTO, hide the controls and take a shot. The goal should advance. It remains unfinished because the server has no matching stat. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:150,178` requires `N.Stat.PhotoTaken`, named at `studio/services/ReplicatedStorage/DalbitGoals/GoalsNames.luau:120`. No prerequisite filters this draw (`studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:69-73,115-130`). `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:230-232` feeds only ProfileApi.stat to this path.

A focused runtime search for PhotoTaken and casing variants found the declaration and consumer, no producer. `studio/player/PhotoMode.server.luau:39-63` only publishes configuration and price. `studio/player/client/PhotoCamera.client.luau:359-412` manages local camera and controls. Even an ordinary bump via `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:148-160` fails `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:901-905` because `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:122-137,309-323` excludes this stat. The passing goals_run tests inject `N.Stat.PhotoTaken` directly (lines 188-190 and 677). They cannot establish a working photo source.

The same slot's GIFT SOMEONE (GoalsConfig lines 150,181) accepts only a gift purchase. Under VD-01 a normal store-backed player has no supported cosmetic gifting route, and the Robux products have no IDs. A swap between these two can make the daily bonus unreachable even after using the free swap.

Direction — constrain offered goals to available producers until a trustworthy photo completion event exists. Moderate because the current camera is local. Verify draw and swap eligibility against the shipped counter set and gift capability, and verify action-to-reward delivery without granting MOON for an unverified client claim.

## Progress 06:02:22 UTC

Traced goal matching from role, area, team and photo producers, then work reads from the per-second fan-out through profile materialization. Area arrival has an actual producer. The team handoff emits Play, and the photo mode toggle cannot stand for a completed capture. The comparison against seat.sent protects network sends after encoding. Checked direct team (11) and profile_requests (9) tests successfully. Next verify role and job distinctions, shift loading, and dining handoffs. No interruption.

```
D studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau
D studio/services/ServerScriptService/DalbitWork/WorkTeam.luau
D studio/services/ServerScriptService/DalbitWork/WorkView.luau
D studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
D studio/player/PhotoMode.server.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
S studio/services/ReplicatedStorage/DalbitGoals/GoalsNames.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau
S studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau
S studio/services/ServerScriptService/DalbitWork/Work.server.luau
S studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
S studio/player/client/PhotoCamera.client.luau
```


## Evidence 06:02:44 UTC

### VD-08 | Medium | Confirmed | Performance | Even idle diners rebuild their financial history for the Work panel each second

**Work and profile reads.** Join with a loaded profile, leave the Work panel closed and stay off shift. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:340-347` calls `guarded("views", views.pushAll)` every `W.Tick` (one second plus work at `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:693`). Shift transitions also push immediately (`studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:127,243`). `studio/services/ServerScriptService/DalbitWork/WorkView.luau:43-58,61-87` visits all players, calls `ctx.access.read(player)`, builds a view and JSON-encodes it. `json ~= seat.sent` successfully suppresses unchanged network sends after all this work.

`studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:61-63` routes to `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:183-219`. It sorts album entries, copies ownership, scans the catalogue for titles and computes all ranks. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:206-209` materializes a profile via `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:569-575,425-434,518-530,94-110`, including `deepCopy(stored)`, `set(out.grants)`, ledger replay and unlocks. With P loaded players at `GrantMemory` of 1,000 (`studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:47`), the copy and set alone visit at least 2,000P grant elements per pass, plus P ledger replays, catalogue scans and encodes. These are source counts, no runtime measurements.

The lock and rank inputs normally stay identical for idle players. Reuse an immutable work projection until the relevant profile or staff state changes, and skip unchanged view construction where practical. Moderate complexity. Retain job and line expiry, panel open, rank unlock, readiness after loading and respawn updates. Measure reads, encodes, sends, elapsed server time and allocations per pass with short and saturated histories at several player counts, comparing emitted states on each transition. Stale lock hints are the main tradeoff. Keep server role checks authoritative.

## Evidence 06:03:28 UTC

### VD-09 | Medium | Confirmed | Bug | Returning a coat advances TAKE 6 COATS

**Work and goal semantics.** Take three coats on Coat Check, then use RETURN COAT once each owner has gone. The six jobs pay normally. The advertised action occurred three times, yet all six count toward the nightly goal. Similarly, HOLD BACK counts for WAVE IN 6 GROUPS and POUR TOWER for WELCOME 6 GUESTS. The UI distinguishes each of those actions (`studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau:154-161`).

`studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:455-477` and `studio/services/ServerScriptService/DalbitWork/FrontSeams.luau:233-247` hand the correct verbs to `done`. `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:244-265,286-301` gives each role multiple verbs and deliberately gives all these front jobs no stat. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:109-114` sends just the optional stat (`studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau:301-307`). `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:170-175` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:61-77` accept nil on a valid shift. The projection `studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau:49-65` and `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:35-54` forwards the role and delta 1. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:158-176` and `studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau:46-75` can only filter that job by role. CARRY also counts non-tray work on its eligible roles (WorkConfig lines 170-191,275-282).

The passing `studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau:249-250` rejects Host and accepts any CoatCheck job. It loses the distinction at issue. Direction — match a trusted action identity for action-specific goals or describe the intended role-wide jobs accurately. Low cost for wording if that is the desired product rule, moderate across the event adapters for action filtering. Test pairs of different jobs on the same role, and verify the ordinary job pay and shift counters remain independent of goal credit.

## Evidence 06:04:01 UTC

### VD-10 | High | Strong evidence | Reliability | A shift begun during profile load can go unpaid for its entire duration

**Work, profile and progression.** Delay the initial GetAsync long enough for a player to open WORK and choose a free role. Let the profile load, perform jobs, satisfy the shift minimums and clock out. The shift remains booked in Work and the NPC is covered, yet Profile refuses each job and the shift. Rank and goal progress disappear with the MOON. This needs a slow initial read, no special client behavior.

The free chip can be tapped (`studio/player/client/WorkView.luau:354-365`, `studio/player/client/WorkHud.client.luau:176`). `studio/services/ServerScriptService/DalbitWork/WorkRequests.luau:94-104,112-122` validates the request and timing. `studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:64-83` explicitly admits free roles independently of profile availability. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:115-127,141-171` books a free seat and fires ClockIn once. Its regular pass (261-277) refreshes the uniform, never the profile shift.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:650-660,676-705,933` yields on `loader.initial` before `s.ready = true`. Two attempts may include a retry delay (`studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau:40-48`, `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:28-29`). `stateOf` at Profile.server lines 212-217 returns nil in this window. `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:156-175,194-204` warns and drops the ClockIn. Once ready, `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:61-65,83-87` returns `Why.Shift` on both paths. No reconciliation happens at readiness. Starting after initial load failure, when session play is explicitly enabled, is a separate path and avoids this gap.

Direct workaccess (4) and profile_roles (9) tests passed. The access tests explicitly allow free pre-load work. The role tests supply a profile state at clock-in. Preserve the accepted shift's identity and start across readiness, including release before completion. Moderate complexity. Test a delayed profile with a free role, a role requiring ownership, clock-out before readiness, and one fresh clock-in afterward. Guard against orphan shifts, duplicate pay and bypassing the pass check.

## Evidence 06:05:08 UTC

### VD-11 | Medium | Confirmed | Bug | Open goals and shift hints can stay on yesterday's draw after UTC reset

**Progression and client state.** Leave a player still on shift without a new goal event across midnight UTC, with the GOALS tab open. The daily list and current-role hint still advertise the prior day, including any spent swaps. On Monday the weekly list also remains stale. The next eligible action is scored against the new draw, so a player can chase a task no longer available. The reset and disappearance of unfinished goals are specified at `docs/detail-notes/61/strategy.md:369,373-374`.

`studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:51-56,157-174` computes the correct day and week on ensure. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:128-138,223-226,238-243,275-282,354-379` publishes only on processing. With an entry already loaded, a nil input returns it as-is. SWAP explicitly refreshes an expired request without spending today's allowance, verified by `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:488-495`. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:136-146,223-254` has grant, stat, purchase, load and request handlers and no day transition. `studio/player/client/GoalsHud.client.luau:41-53` and `studio/player/client/GoalsStore.luau:43-57` retain the last payload and an open tab never refreshes itself at the boundary.

Direction — refresh eligible connected players' draws at the authoritative day change while keeping the stale-SWAP guard. Low to moderate complexity. Check open and closed tabs, a finished list with no swap left, work text, Monday turnover and a queued pre-midnight event. Do not grant the daily login award again or duplicate the first event of the new day.

## Progress 06:05:17 UTC

Followed distinct FRONT prompts through job pay into their goal text, sampled the ordinary clock-in UI, and traced profile readiness, leave and shift accounting. Direct workaccess (4), profile_roles (9), and profile_leave (6) passed. Bounded leave writes do include grants during the grace window and a subsequent pass for entries received during a write. A stale SWAP preserves the new day's allowance. Equal section data suppresses another ledger entry, so this is not an unconditional DataStore write per signal. Examining stale section risk across reconnects, friend lifetimes and pending track state before returning to table turnover. No interruption.

```
D studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
D studio/services/ServerScriptService/DalbitWork/WorkRequests.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLeave.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau
D studio/player/client/GoalsStore.luau
S studio/services/ServerScriptService/DalbitWork/FrontJobs.luau
S studio/services/ServerScriptService/DalbitWork/FrontSeams.luau
S studio/services/ServerScriptService/DalbitWork/JobPress.luau
S studio/services/ServerScriptService/DalbitWork/tests/workaccess.luau
S studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_roles.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
S studio/player/client/WorkView.luau
S studio/player/client/WorkHud.client.luau
S studio/player/client/GoalsHud.client.luau
S studio/player/client/MoonGoalsTab.luau
S studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau
S studio/npc/FriendCache.luau
S docs/detail-notes/61/strategy.md
```


## Evidence 06:06:15 UTC

### VD-12 | High | Confirmed | Reliability | A failed profile read can replace a returning diner's wrap book with one recipe

**Food progression and persistence.** Start with saved classics A and B. Fail both initial reads against an existing store. Before a successful retry or merge, take a first bite of classic C. Allow the next save to succeed. The expected set is A, B, C. The actual stored set is C, even when UpdateAsync sees A and B. This can erase progress toward SSAM MASTER.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:690-704` enables play after failure. `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:183-208` returns a non-nil read with `authoritative = false`. `studio/services/ServerScriptService/DalbitFood/EatMomentsWorld.luau:141-156` interprets `found.read(player) ~= nil` as loaded. `studio/services/ServerScriptService/DalbitFood/FoodWraps.luau:56-66,92-123` reads an empty saved set, then saves the one ID and requests NEW WRAP and a stat. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:569-575,949-964,696-707` uses a fresh profile while unloaded, accepts the section and appends it with a new entry ID. A later successful load at lines 555-558 retains those entries. `studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau:111-113,185-196` will also merge entries directly against the latest store value. `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:87-90` replaces the entire named section. The special union at `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:249-272` only protects goal purchase acknowledgments.

`studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau:231-249` models the unavailable case as a false boolean. The integration produces true in this case. Direct execution stopped before tests at line 11 for missing bundled Kit arguments. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:243-259` distinguishes authoritative reads from deliberate session-only operation. Apply the same distinction to discoveries, retaining discoveries until a trustworthy union is possible. Moderate complexity. Verify A/B + C and A/B + A under failed read, retry, save-first and offline session-only modes. Preserve one payment and stat per new recipe (`studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:62`), including a known recipe whose grant ID has aged out.

## Evidence 06:06:41 UTC

### VD-13 | High | Strong evidence | Reliability | Reconnecting before a leave save lands can roll back other goal slots

**Cross-server goals.** Two individually healthy reads and writes suffice. On server A swap an unfinished TABLE slot, then leave before the scheduled save. Rejoin B while the old leave save is delayed. B loads the old unswapped table, then advances a WORK goal, a legitimate local change. Allow A to commit and then B. B's transform sees A's change in the stored profile, yet replaces TONIGHT with B's entire stale copy. On the next load the TABLE swap and replacement are lost and its daily allowance can be used again. Completed slots or weekly counts can likewise move backward.

`studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:28,38-42` permits an eight-second scheduled delay and a one-second leave grace plus retries. `studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau:166-196,263-279` serializes one session's writes, while `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:650-656,676-686` loads a new independent session. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:128-135,162-170,238-244,272-281,362-382` keeps the draw in memory and submits a whole new section on change. `studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau:34-37` documents last-write semantics within a session. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:493-497,956-964` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:87-90` also use that replacement across sessions. Purchase acknowledgments have a specific union guard. Ordinary goals do not. Fixed reward IDs at `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:184-203` reduce repeat-payment risk. This finding concerns lost progression.

Separate from VD-12, waiting for authoritative reads alone cannot prevent this race. Preserve a revision or session ownership check for the saved goals state, reconciling concurrent progress. Substantial complexity across goal identity, changed draws and acknowledgment history. Reproduce with interleaved sessions in both commit orders, checking both slots, week progress and fixed grants. The passing stale-day and sequential leave tests at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:488-508` do not overlap session writes.

## Evidence 06:07:15 UTC

### VD-14 | Medium | Strong evidence | Bug | A track can count for DANCE IN ECLIPSE after the player leaves the mapped area

**Venue goals.** Dance in ECLIPSE, then leave the mapped areas or lose the character, remain without a mapped root across an area tick, and cross a track boundary before entering another named area. The tracker should clear the prior sighting. It can credit the dance as if the player were still there. Entering another named area beforehand correctly cancels the credit.

`studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau:2-3,31-50` requires that the player still be in ECLIPSE, with `setArea(nil)` explicitly clearing the sighting. `studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau:67-82` computes nil for a missing character or root, or outside `studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau:118-137`'s boxes. It records the change in `s.area` but only publishes non-nil entries. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:223-229,255-262` likewise calls `dance.area` only with non-nil grants and removes the player on departure from the server. `studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau:44-57,61-87` watches CharacterAdded and the dancing attribute. Setting dancing to false does not invalidate the remembered sighting for this song. An old character's connections also remain in the player scope until final removal.

`studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:603-628` passes both stopped dancing and explicit nil-area tests. The missing transition is in the wiring. Convey loss of area to the tracker and bound each character subscription to its lifetime. Moderate complexity. Test mapped-to-unmapped, root removal and respawn, another named area, and stopping the dance while staying in ECLIPSE. Preserve the last case and avoid treating nil as a venue visit.

## Evidence 06:08:00 UTC

### VD-15 | High | Strong evidence | Bug | Packed food loses its meal credit when its owner changes tables

**Tool inventory and meal turnover.** `docs/prompts/37-food-tools.md:167-168` requires bites from the seating to count wherever eaten, with the normal seat timeout. Receive a tray at A. Pack the food into the Backpack before taking any bite, move the existing setting and meal to B, then leave B past the away limit while carrying only that Tool. Eat it away from the table before starting a new meal. The expected meal earns on the bite. It actually closed without one and the late bite has no meal.

`studio/services/ServerScriptService/DalbitFood/ToolActs.luau:372-396` captures `world.tableOf(source)` as mealKey. `studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:317` writes that value on the Tool. `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:103-120,152-175` changes `meal.key` and relays a held copy or table entries. It does not change carried Tool keys. A runtime search found no other MealKey writer. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:168-204,218-233,528-535,597-599` finds A in the Backpack and compares against B. With all Tools issued, the pending reissue exception is false. `studio/services/ServerScriptService/DalbitFood/MealMoon.luau:77-86` rejects it. `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:171-172` requires one bite, and FoodMeals lines 271-279,626-638 can no longer apply one.

Direct meal_moon passed 13 tests, including the intended rejection of a different table's drop at `studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau:83-87`. Carry a stable originating meal identity or transfer just this meal's carried associations on moves. Moderate complexity. Exercise a stowed drink and food before and after a move, reissue, and an unrelated picked-up drop. Preserve the seat expiry and prevent unrelated Tools from keeping a meal alive. This is separate from the first-toast grant key in VD-04.

## Progress 06:08:10 UTC

Tested the meal-key predicate directly (meal_moon, 13 passed) and compared its different-drop guard against the table move and carried-Tool writers. Checked goals' pending queue and distinct auth/session-only flags against wrap discoveries and save retries. Found that purchase acknowledgments have explicit union handling. A non-nil area transition correctly clears the dance tracker. The same-pair friend lookup shares an in-flight answer in goals_run. A second ask after a reconnect during a still-yielding first lookup is a narrow timing case, unmeasured. The profile_sections test named in the module header is absent. Matching section value tests exist in profile_earn. Direct food_wraps needs bundled Kit sources and did not run, and the bundle tool writes a scratch tree. Next trace order delivery, seat release and gifts. No interruption.

```
D studio/services/ServerScriptService/DalbitFood/FoodWraps.luau
D studio/services/ServerScriptService/DalbitFood/MealMoon.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
S studio/services/ServerScriptService/DalbitFood/EatMomentsWorld.luau
S studio/services/ServerScriptService/DalbitFood/ToolActs.luau
S studio/services/ServerScriptService/DalbitFood/ToolWorld.luau
S studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau
S docs/prompts/37-food-tools.md
S studio/gates/luau_bundle.py
```


## Evidence 06:10:01 UTC

### VD-16 | Medium | Strong evidence | Bug | A gift sent before CHECK can land on the next party's table

**Gift orders and table turnover.** Send DOENJANG JJIGAE to a seated party, let its last diner CHECK and stand or leave the server, let the table clear, and seat a new group before the stew arrives. The gift and FROM card can go to the next group, counting against their unfinished-gift cap. With no new group it can land after the last clear. This is a free food SEND (`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:879-894`), so there is no MOON loss.

`studio/services/ServerScriptService/DalbitFood/MenuServer.luau:316-340` validates a single non-refill item. `studio/services/ReplicatedStorage/DalbitFood/MenuData.luau:286` and `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:157,806,1053,1071` make this a 70-second cook plus seven-second plate against a five-second sitting grace when no player's place is held. `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:232-259` checks the current occupants and gift count and orders against a synthetic string owner. `studio/npc/FoodBus.luau:181-197` carries the sender and basket, with no sitting identity. `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-158` and `studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:435-451` clear existing entries. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:234-237,252-257` and `studio/npc/Kitchen.luau:598-614` drop by actual owner. The synthetic gift survives.

`studio/services/ServerScriptService/DalbitFood/FoodTray.luau:469-485` tests the physical table's existence. `studio/services/ServerScriptService/DalbitFood/FoodLay.luau:162-166,185-193` accepts it and lays the card. FoodHooks lines 262-277 report whichever players are seated now. A still-held original place correctly delays clearing. Direct open_tables (17) and order_tally (1) passed, including separation of gifts from personal tickets. Tie pending gifts to the target sitting and retire outstanding trays at its end. Moderate complexity. Check no recipient after clear, a replacement party, a temporary absence with a held place and a gift already on a carried tray. Release the kitchen job and cap exactly once.

## Evidence 06:10:43 UTC

### VD-17 | Medium | Confirmed | Performance | Each seated diner rescans everyone else's place assignments twice a second

**Meal and panel publication.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:434-450` runs the meal pass after sittings, nominally every 0.5 s (`studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051`). `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:467-480,574-585,603-614` calls `Setting.placeOf` once per player, then publishes for each diner, even with unchanged orders. Lines 358-377,386-401 call `awayAt` per non-Open panel. Each call walks every player again, and `studio/services/ServerScriptService/DalbitFood/Setting.luau:1284-1292` walks table states until it finds an owner or exhausts the map. The order signature suppresses unchanged sends after these scans.

With P players, D such diners and T registered table states, that is P + D×P place lookups per pass, each up to T probes. With 40 players and 20 diners it is 840 lookups per pass, roughly 1,680 per second before work time. Each of the other 20 players without an assignment costs all T probes in every scan. Likewise, the shared gift rows at FoodMeals lines 406-423 are filtered and sorted again per diner in `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:182-204`, before applying the target limit. These are static counts. The personal kitchen tally itself is correctly shared. The focused `studio/services/ServerScriptService/DalbitFood/tests/meal_panels.luau:115-124` passed with FoodMeals source passed directly via Luau's program arguments.

Reuse the seat and place facts for the duration of the pass, tally away counts once per table, and share sorted gift candidates while excluding each diner's own table. Moderate complexity. Measure place probes, candidate sorts, allocations and pass time with occupied versus empty tables at fixed player counts. Compare away caps, gift order and panel payloads during CHECK, moves and immediate order admission. A cache extending across ticks risks accepting stale availability.

## Progress 06:11:05 UTC

Traced food SEND admission through menu gates, kitchen owner keys, carried and ordinary tray placement, gift counts and empty-table clearing. The handler rejects refills and empty destinations at submission. A held place explicitly prevents the sitting from clearing. Work on panel cost found a shared ticket tally and changed-only sends, with repeated place ownership queries before that suppression. Direct open_tables (17), order_tally (1) and meal_panels (1, runtime source passed through Luau program arguments) passed. Continuing with CHECK, table bond and tablet-place crossover, then kitchen and bar dispatch. No interruption.

```
D studio/services/ServerScriptService/DalbitFood/FoodHooks.luau
D studio/services/ServerScriptService/DalbitFood/FoodSittings.luau
D studio/services/ServerScriptService/DalbitFood/FoodMeals.luau
D studio/services/ServerScriptService/DalbitFood/FoodMoves.luau
S studio/services/ServerScriptService/DalbitFood/MenuServer.luau
S studio/services/ServerScriptService/DalbitFood/FoodGrill.luau
S studio/services/ServerScriptService/DalbitFood/FoodLay.luau
S studio/services/ServerScriptService/DalbitFood/FoodTray.luau
S studio/services/ServerScriptService/DalbitFood/TableHolds.luau
S studio/services/ServerScriptService/DalbitFood/FoodWorld.luau
S studio/services/ServerScriptService/DalbitFood/FoodTablets.luau
S studio/services/ServerScriptService/DalbitFood/Food.server.luau
S studio/services/ServerScriptService/DalbitFood/tests/open_tables.luau
S studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau
S studio/services/ServerScriptService/DalbitFood/tests/meal_panels.luau
S studio/npc/Kitchen.luau
S studio/npc/LifeFood.luau
S studio/npc/FoodBus.luau
S studio/npc/LifeParties.luau
S studio/npc/LifePartyStep.luau
S studio/services/ReplicatedStorage/DalbitShared/KitFood.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuData.luau
S docs/prompts/22-6b1-food-loop.md
```


## Evidence 06:12:02 UTC

### VD-18 | Medium | Confirmed | Bug | One moved glass can change the bond at two tables

**Dining etiquette and payouts.** Start at A with another player, let their active meal keep A live, then SWITCH your place to a free seat at B. After the next bond pass, empty and promptly refill your moved place glass at B. A can also gain a polite refill, or lose a point if that glass stays empty. The previous diners' CHECK and reactions should depend on events at their own table (`docs/prompts/74-eating-depth.md:67-69,153-155`).

`studio/services/ServerScriptService/DalbitFood/Setting.luau:829-833,1434-1456,1511-1542` moves the same Cup instance by assigning a new parent directly. `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:111-139` finds that glass in the settings folder, yet the ancestry callback only calls `onGone` for `parent == nil`. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:111-149,180-193` keeps the original callback bound to A, and B's next sync sees an untracked glass in its own map and installs a second callback. Both remain live under `studio/services/ServerScriptService/DalbitFood/FoodState.luau:124-135`. Both see the same fill transitions in `studio/services/ServerScriptService/DalbitFood/BondRules.luau:57-66,79-87`. Dropping A entirely correctly removes its listeners.

`studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau:187-212` covers a refill and an explicit gone callback, without reparenting between active tables. Direction — give the current table sole responsibility for the glass and forget its previous empty timer when ownership changes. Moderate complexity. Assert one watcher and a change only at B after moving a full glass, then test moving an empty glass, temporary pickup and clearing either table.

## Evidence 06:12:48 UTC

### VD-19 | Medium | Confirmed | Bug | CHECK cannot recognize paid PERFECT pieces or newly discovered wraps

**Meal summary and profile grants.** During a served meal with a loaded profile, earn a PERFECT piece and discover a new classic. Press CHECK. The tablet and card should show the piece count and classic name (`docs/prompts/74-eating-depth.md:79-81,156-157`). The points can land and contribute to private MOON, while the public PERFECT count stays zero and the wrap never appears.

`studio/services/ReplicatedStorage/DalbitFood/EatDepthNames.luau:121-125`, `studio/services/ServerScriptService/DalbitFood/EatMoments.luau:83` and `studio/services/ServerScriptService/DalbitFood/FoodWraps.luau:117` supply IDs beginning with `perfect:` or `wrap:`. `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:119-132,222-225` calls Rules.play. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:911-922,931-933` prepends `string.lower(kind) .. ":"`, making `play:perfect:…` or `play:wrap:…`. `studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau:56-59` forwards that ledger ID unchanged. ProfileApiRuntime lines 240-244 deliver it to `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:254-261`'s subscriber. `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:84,117-144,166-179,196-198` checks the raw prefix from byte one. Both branches always miss.

Direct profile_api (29) passed, including quiet grant points and kind at lines 473-481. `studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau:146-148` injects unprefixed IDs. Preserve the stored idempotency keys and expose or interpret the originating play ID consistently in the summary. Small change with a cross-module test. Feed real ProfileRules and ProfileGrant payloads through the summary, including duplicate grants and an unrelated Play reward. Verify the public totals and keep personal balances private.

## Evidence 06:13:53 UTC

### VD-20 | High | Strong evidence | Bug | CHECK releases the chair but leaves its meal active for three minutes

**Dining turnover.** `docs/prompts/22-6b1-food-loop.md:399-404` says standing after CHECK with no new order ends the visit. Finish a served meal alone at grill A, CHECK, stand, let the physical table clear, then sit at the same table again 20 seconds later. The previous meal is still current. Its checked state, served items, bites and meal ID can span the new sitting. Leaving an unfinished kitchen ticket at CHECK also lets it outlive this table reset.

`studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:198-220` marks the meal checked and releases the place. `studio/services/ServerScriptService/DalbitFood/PlaceRules.luau:71-98` handles no-hold checked places correctly. `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-158` clears a vacant table after grace. `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:192-205` removes placed pieces at a place's end. None closes the meal. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:460-464,522-536` passes only the place class and open count to `studio/services/ServerScriptService/DalbitFood/FoodFollow.luau:58-60`. At a grill this always returns Hold, 180 seconds (`studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1053,1071`). A same-key reseat just updates lastAt. Ticket dropping happens on closeMeal (FoodMeals lines 218-237), and reordering in FoodHooks lines 157-163 resets checked and billed without starting another meal. `studio/services/ServerScriptService/DalbitFood/FoodState.luau:124-135` also keeps this table live for the bond.

Direction — end the checked meal when its checked place expires, preserving the separate carried-bite rule and an order that reopens before standing. Moderate complexity across the seat and meal owners. Check same-table return, served totals, pending trays and a new party after 20 s. `studio/services/ServerScriptService/DalbitFood/tests/setting.luau:298-311` tests place release. The passing food_follow cases do not combine it with a checked meal and a subsequent meal tick.

## Progress 06:13:59 UTC

Traced CHECK through PlaceRules, meal holds, bond glass subscriptions and the private/public summary split. ProfileApi tests passed directly (29), including a quiet grant that still emits the correct multiplied points. The public summary does not serialize a player's MOON, and OwnMoon is a targeted FireClient. Same-table grant payloads and cross-table subscriptions need integration coverage beyond the isolated tests. Next probe plate and tool lifetimes, service cancellation and bar dispatch. No interruption.

```
D studio/services/ServerScriptService/DalbitFood/FoodBond.luau
D studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau
D studio/services/ServerScriptService/DalbitFood/FoodSummary.luau
D studio/services/ServerScriptService/DalbitFood/FoodState.luau
D studio/services/ServerScriptService/DalbitFood/FoodFollow.luau
D studio/services/ServerScriptService/DalbitFood/BondRules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau
S studio/services/ServerScriptService/DalbitFood/PlaceRules.luau
S studio/services/ServerScriptService/DalbitFood/EatMoments.luau
S studio/services/ServerScriptService/DalbitFood/FoodProfile.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau
S studio/services/ServerScriptService/DalbitFood/tests/setting.luau
S studio/services/ServerScriptService/DalbitFood/tests/bond_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/EatDepthNames.luau
S docs/prompts/74-eating-depth.md
S studio/npc/tests/kitload.luau
```


## Evidence 06:15:51 UTC

### VD-21 | Medium | Strong evidence | Bug | A canceled RUN can still pay the worker before the next Work pass

**Kitchen service and wages.** A runner picks up a lift job. The orderer leaves and the kitchen drops the ticket just before the runner presses RUN again at the rack. If the press arrives before the next one-second Work pass, there is no tray left to load but the runner gets JOB pay and advances the shift count.

`studio/npc/Kitchen.luau:598-602,255-260` and `studio/npc/Service.luau:169-175` remove the queued job. `studio/services/ServerScriptService/DalbitWork/Jobs.luau:150-157,332-334` drops stale hands on the periodic step, with requests routed directly in between. `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:119-125,148-155` passes the old hand to `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:409-414,514-522`, which offers RUN from the lift position and old job. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:393-417,188-192,129-140` checks reach and tool. It skips Service.finish if the queue no longer contains the job but still calls `env.ctx.done`. The team hook correctly ignores a nil ticket (`studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:54-57`). `studio/services/ServerScriptService/DalbitWork/Work.server.luau:109-114,340-347` still emits a profile Job. The last Cook step at JobPress lines 324-329 has the same unconditional finish after an optional ticket lookup.

Direct jobpress passed all 19 cases with the specified JobPress and Jobs sources. Its cancellation case at `studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau:669-687` calls jobs.step before any further press. Require current membership and staffing at job completion, preserving the independent front and guest-order paths. Low to moderate complexity. Test cancellation immediately before the final press and immediately before the next step, with no payment, shift progress or stuck tray, then verify the normal RUN still pays once.

## Progress 06:16:54 UTC

Verified the queue’s dropped-job cleanup, original lift timer fallback and the Work hand’s pre-step request path. Direct jobpress passed 19 with JobPress and Jobs source arguments, including timeout, cancellation, shift and cover. The tower’s item limit really is one per order and an ineligible table move holds back the whole drink class containing a tower. Investigating the standing Open-table path into Food.orderAt, then the lifetime of bar stations and their cleanup. No interruption.

```
D studio/services/ServerScriptService/DalbitBars/Tower.luau
D studio/services/ServerScriptService/DalbitWork/JobOffers.luau
S studio/services/ServerScriptService/DalbitWork/Jobs.luau
S studio/services/ServerScriptService/DalbitWork/LineHooks.luau
S studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau
S studio/services/ServerScriptService/DalbitLine/LineSession.luau
S studio/services/ReplicatedStorage/DalbitWork/JobRules.luau
S studio/services/ServerScriptService/DalbitBars/Bars.server.luau
S studio/services/ServerScriptService/DalbitBars/BarRules.luau
S studio/services/ServerScriptService/DalbitBars/tests/rules.luau
S studio/services/ServerScriptService/DalbitBars/tests/tower.luau
S studio/npc/Service.luau
S studio/npc/tests/kitchen.luau
S studio/services/ServerScriptService/DalbitFood/MenuRules.luau
S studio/services/ServerScriptService/DalbitFood/FoodOrderRow.luau
S studio/services/ServerScriptService/DalbitFood/SeatServe.luau
S docs/prompts/23-6b2-reach-and-celebrities.md
S studio/build/Build/ZonesMain.luau
S studio/build/Build/Fitout.luau
S studio/build/Kit.luau
```


## Evidence 06:17:48 UTC

### VD-22 | High | Confirmed | Bug | A diner standing at the drinks cart cannot order through the Open-table route

**Open dining, serving and bars.** Build the cart from the checked-in source, stand within four studs without a seat, and order a valid drink. `docs/prompts/22-6b1-food-loop.md:627-632,647-650` specifically classifies the drinks cart, loungers and pavilion as Open. `docs/prompts/31-6b3-hand-eating.md:93-104` requires ordering within reach and a three-minute clear. The checked-in cart fails both classification and standing service. This is a source trace, with no assertion about manually edited Studio anchors.

* `studio/build/Build/Service.luau:1532` calls `studio/build/Kit.luau:13112-13132` for Cart_1 (line 4408). The new attachment receives place, key and name, without the Class attribute defined at Kit lines 15272-15281. `studio/services/ServerScriptService/DalbitFood/Tables.luau:690-711,726-741,461-470` defaults a missing Class to Assigned. The membership branches at lines 411-431,565-581 refuse the unseated visitor. `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:460-485` only schedules the Open cleanup for Open or set-down surfaces.
* Even with Class set correctly, `studio/services/ServerScriptService/DalbitFood/FoodWorld.luau:164-169` returns nil SeatPart for that player. `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:96-129` supplies no seat unless the player has an assigned place or lead. `studio/npc/LifeFood.luau:154-176,183-191` now has no group, serving area or floor and explicitly sets the bar place to nil without a seat. `studio/npc/Kitchen.luau:236-241,270-280` has neither a ride nor a bar lane. This yields NotServed. `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:226-235,341-350` independently requires a seat to lay the order.

A seated cart user does have a valid destination. Direct open_tables passed 17 with explicitly constructed Open fixtures (`studio/services/ServerScriptService/DalbitFood/tests/open_tables.luau:48-54,99-105`). Supply the intended class on the real anchors and a valid surface destination independent of the diner's seat through reservation, routing and lay. Substantial integration risk around assigned booths, cross-table reach and bar placement. Exercise real cart metadata, an unseated nearby diner, an out-of-reach diner, an assigned booth and clearing a delivered order.

## Evidence 06:18:59 UTC

### VD-23 | High | Strong evidence | Reliability | Unfinished drinks at Assigned bar seats survive the entire party leaving

**Bar service and turnover.** Sit at a non-grill Assigned place such as the bar lounge, receive drinks, leave a full glass on the surface and disconnect. After everyone has gone and another party sits down, the old glass continues to occupy room and count against the new party's TABLE allowance. Repeating the turnover can eventually block normal orders. This affects legitimately Assigned seats even if Open metadata is corrected as in VD-22.

`studio/build/Kit.luau:15533-15538` defines GlassBar_Lounge. `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:235-257` gives a seated occupant access regardless of a physical tablet. `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:341-359,375-385` lays owner-marked entries and later treats existing ones as taken space at lines 203-212. A delivered glass has positive fill (`studio/services/ServerScriptService/DalbitFood/FoodRules.luau:482-485,524-525,223-224`). `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:315-339,368-377` and `studio/services/ServerScriptService/DalbitFood/TableHolds.luau:79-103` count that glass in the aggregate even for a new owner.

`studio/services/ServerScriptService/DalbitFood/Food.server.luau:196-204` and FoodMeals lines 218-267 close the departing player's records and kitchen tickets. `studio/services/ServerScriptService/DalbitFood/FoodLay.luau:234-246` only removes finished items on CHECK. `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-166` clears grills via Tables.all, the separate registry from tablet places (`studio/services/ServerScriptService/DalbitFood/Tables.luau:292-301,336-347`). FoodTablets lines 482-489 gather only Open and set-down keys. No empty-sitting collector covers this Assigned place.

Direction — include the non-grill Assigned sitting in a vacancy cleanup lifecycle. Moderate complexity. Verify an abandoned full glass and bottle, departure without CHECK, a remaining diner, a newly seated party during cleanup and a carried Tool. Count retained entries and capacity after repeated turnovers. The existing open_tables tests exercise public cleanup and item counts independently.

## Evidence 06:19:32 UTC

### VD-24 | Medium | Confirmed | Performance | The empty dining room still rebuilds the entire tablet and ledge registry every half second

**Food topology and cleanup.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:434-450` calls `syncPlaceTablets` and notes each `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051` tick, with no occupancy or geometry change needed. `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:295-326` rebuilds the tables before testing what visibly changed. `studio/services/ServerScriptService/DalbitFood/Tables.luau:596-611,726-752,769-792,214-251` scans both tagged anchor sets, constructs fresh seat lists, clears and restores the seat index. Places are repeatedly collected and sorted (Tables lines 277-295, FoodTablets lines 252-257,310,484). Late-added seats do need discovery.

`studio/services/ServerScriptService/DalbitFood/TableWatch.luau:95-102` and FoodTablets lines 482-495,513-521,531-537 add quadratic membership work. With L distinct set-down keys and no other Open keys on a steady server running Life, the first series of linear searches examines L(L−1)/2 entries, then existing clear records require L(L+1)/2, for L² comparisons per pass even without loose food. Each long surface adds multiple anchors (`studio/build/Kit.luau:13134-13147`). The short-circuit at line 517 correctly saves the player-distance scan on empty surfaces. Source counts only.

Reuse registered lists until a tag, anchor, seat reference or building changes and use membership maps alongside ordered lists. Moderate complexity, with stale routing on a late rebuild the main risk. Compare allocations, list rebuilds, passes per second and server time at several ledge counts before and after adding or removing seats, and verify stable tablet models, unique prompts and cancellation of stale clear jobs. Existing open_tables tests cover key inclusion and clearing decisions, without a scaling check.

## Progress 06:19:53 UTC

Compared cart and bar constructors with the actual attachment reader, menu admission, kitchen service-area selection, tray laying and both cleanup loops. An Open fixture correctly uses edge reach, and a valid seated bar destination exists. A cleanup completion verifies the job identity, current entries and proximity, with proximity short-circuited for empty surfaces. Counter_seats passed six direct cases. Next examine tableside, the cooking line and celebrity/player social state, plus cross-module quality. No interruption.

```
D studio/services/ServerScriptService/DalbitFood/FoodTablets.luau
D studio/services/ServerScriptService/DalbitFood/TableWatch.luau
D studio/services/ServerScriptService/DalbitFood/Tables.luau
D studio/npc/LifeFood.luau
D studio/services/ServerScriptService/DalbitBars/Bars.server.luau
S studio/services/ServerScriptService/DalbitFood/CounterSeats.luau
S studio/services/ServerScriptService/DalbitFood/LedgeSpots.luau
S studio/services/ServerScriptService/DalbitFood/tests/counter_seats.luau
S studio/npc/LifeJobs.luau
S studio/npc/LifeTidy.luau
S studio/build/Build/Service.luau
S studio/build/Build/PlaceSeats.luau
S studio/build/Build/ZonesLowerBars.luau
S studio/build/BuildNames.luau
S studio/context/SeoulRows.luau
S docs/prompts/31-6b3-hand-eating.md
```


## Progress 06:23:31 UTC

Inspected held and canceled grill visits, requested versus unrequested pay, cook grading, kitchen split and staff takeover paths. Direct line_session (9), tableside_visit (12), kitchen (61) and linehooks (6) passed. The accepted tableside design at docs/detail-notes/61/phase3-design.md:53 specifically limits the 300-second gap to unrequested visits. Requested pay is intentional. A filled tray prevents a mixed-ticket split. Next verify ticket-specific payload effects and social/account progress. No interruption.

```
D studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau
D studio/npc/Kitchen.luau
D studio/services/ServerScriptService/DalbitFood/FoodTableside.luau
D studio/services/ServerScriptService/DalbitFood/FoodGrillFor.luau
D studio/services/ServerScriptService/DalbitWork/TablesidePress.luau
D studio/services/ServerScriptService/DalbitWork/LinePress.luau
S studio/services/ServerScriptService/DalbitTableside/Tableside.server.luau
S studio/services/ServerScriptService/DalbitTableside/tests/tableside_visit.luau
S studio/services/ServerScriptService/DalbitLine/tests/line_session.luau
S studio/services/ServerScriptService/DalbitWork/TablesideRules.luau
S studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau
S studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau
S studio/npc/FoodBus.luau
S studio/npc/TableJobs.luau
S studio/player/client/LineGlint.luau
S studio/services/ReplicatedStorage/DalbitTableside/TablesideRules.luau
S docs/detail-notes/61/phase3-design.md
S docs/detail-notes/61/phase2-design.md
```


## Evidence 06:24:08 UTC

### VD-25 | Medium | Confirmed | Bug | PERFECT marks and kitchen credit spread to other trays in the order

**Dining and work.** A diner orders a stew and a drink at a grill. Have a cook finish the stew PERFECT before the drink is laid, for example with the fast tray awaiting a runner. The drink inherits both the glint and the cook card despite never undergoing a Cook step. Serving that same drink first avoids the effect. The design scopes the mark to each dish in `docs/detail-notes/61/phase2-design.md:135-140`.

`studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:153-157` creates one basket payload. `studio/npc/LifeFood.luau:193-203` forwards it. The Drink and Stew classes use different lanes (`studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:153-158`). `studio/npc/Kitchen.luau:283-301,314-325,264-267` allocates separate tickets and clones items but assigns `payload = spec.payload` to both and forwards the same table to each tray. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:324-329` calls `studio/services/ServerScriptService/DalbitWork/LinePress.luau:37-47`, which mutates `[key] = mark` in place for a table. Likewise `studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:54-65` writes the first Cook or Mix credit there. `studio/services/ServerScriptService/DalbitFood/FoodLay.luau:134-141,178-195` unconditionally reads both for the sibling's entries. `studio/player/client/LineGlint.luau:40-45` only checks the attribute and whether it was seen. No evidence here that the second tray creates a second paid Cook job.

Separate ticket-local stamps from the shared basket at ticket creation. Low to moderate complexity, with split and moved trays, opaque payloads and gift fields to preserve. Direct kitchen and linehooks tests pass, but `studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau:115-131` stamps an isolated ticket. Check both arrival orders and two employees with the same basket, inspecting each laid entry and card.

### VD-26 | Low | Confirmed | Quality | The ticket move receiver describes a class list where both ends require a map

**FoodBus and Life.** `studio/npc/LifeFood.luau:215,223-226,502-505` installs a handler with `classes: { string }?`. `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:605-631` instead correctly returns a class-count map, `mine[class] = n`. `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:65-75` passes it through the bus. `studio/npc/Kitchen.luau:493-517` requires `{ [string]: number }` and performs keyed lookups. A future caller following the declared type and passing `{"Drink"}` will move no drinks on a partial split, since the numeric array has no Drink key. No current runtime failure inferred for the existing producer.

Align the receiver and bus interface with the map type. Low complexity. Retain nil for whole moves, check type compatibility via the actual bus and include both filled and unfilled mixed trays. `studio/npc/tests/kitchen.luau:1264-1288` exercises the correct shape directly, including the filled guard, bypassing that interface.

## Evidence 06:24:41 UTC

### VD-27 | Low | Confirmed | Performance | Meal tables retain departed visitors after their usefulness ends

**Food state and memory.** Take and use a loose drink without ever opening a meal. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:26-33,495` and `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:312` allow the eater's SipAt to change. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:137-140,617-639` then sets `warned[player] = true` in a strong table. PlayerRemoving at `studio/services/ServerScriptService/DalbitFood/Food.server.luau:196-205` calls endMeal, but FoodMeals lines 218-226,264-268 return before clearing warned when that player has no meal. Starting a meal clears the key at line 489, which does not help a player who already left.

Even for ordinary diners, `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:89-114,206-238` stores one tally including a wraps array per distinct participating UserId. The late award time window restricts reads, with no expiry of the entry. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:81,204-213,229-235` similarly keeps a string per paid user. The latter two are cleared on a Building reset (`studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:298-300`, `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:552-556`, Food.server lines 416-418). This is cumulative per departure on a long-lived building, independent of concurrent occupancy. Those two use IDs and do not themselves pin Player instances.

Clear transient player keys on departure and expire the per-user records once their late-credit and deduplication windows are closed. Modest complexity, with premature removal risking lost or repeated rewards. Compare retained key counts and Lua heap after collection over repeated join/use/leave cycles for non-diners, checked diners and paid diners, holding concurrent population fixed. Check reconnect and late grants. Counts above are static bounds per participating user, without measured memory or timing.

## Evidence 06:25:57 UTC

### VD-28 | Medium | Confirmed | Bug | A pour into a full glass earns bond despite zero change in its contents

**Eating etiquette and CHECK.** Hold a bottle near a tablemate's compatible full glass and release quickly, below the 0.5 s spill delay at `studio/build/Kit.luau:13358`. Repeat at the allowed cadence with a nonempty bottle. The expected polite event is a pour for another diner (`docs/prompts/74-eating-depth.md:64-68,153-155`). Actual positive credit can reach the 10 MOON cap without delivering any liquid into their glass.

`studio/services/ReplicatedStorage/DalbitFood/ToolHit.luau:110-131`, `studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau:251-262` and `studio/services/ReplicatedStorage/DalbitFood/Interact.luau:244-254` require matching kinds, reach and a nonempty bottle, with no capacity check. `studio/services/ServerScriptService/DalbitFood/PourRules.luau:156-178` clamps growth to zero for a full glass. The bottle still drains. `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:398-415,442-458,489-536` records a real increase in r.poured and correctly guards the drink event but calls `notePoured(char, r.glass)` unconditionally. `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:280-290` forwards through `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:546`. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:151-162,200-214` and `studio/services/ServerScriptService/DalbitFood/BondRules.luau:49-56` award Polite each time and pay once per meal, capped per `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:69`.

Limit the etiquette event to positive delivery, preserving spill handling. Low complexity. Direct drinks passed 23 cases. `studio/services/ServerScriptService/DalbitFood/tests/drinks.luau:790-825` checks held and laid targets for ordinary pours. Combine this with bond accounting for a full glass, instant release, a genuine top-up and overflow.

### VD-29 | Medium | Confirmed | Bug | A diner changing chairs can earn courtesy credit for pouring into their own glass

**Place assignment and bond.** Settle in a seat, move to a nearby chair at the same grill without choosing SWITCH and pour into the original empty place glass within reach. With another diner seated, this should be a breach. Alone, there should be no credit for filling a freshly laid glass. The two cases both award Polite. This path requires real liquid, independently of VD-28.

`studio/services/ServerScriptService/DalbitFood/Setting.luau:24-33,829-833,1247-1266` keeps the place at the original seat and sets the glass's seat reference. `studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:219-225,242-264` preserves the reference and can find the setting as a target. `studio/services/ServerScriptService/DalbitFood/HandServer.luau:217-225,242-251` and `studio/services/ReplicatedStorage/DalbitFood/HandRules.luau:129-139` admit a seated member at the same table. `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:83-91,98-109` resolves the **physical occupant** of the seat, including nil or a replacement sitter. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:151-162` equates ownership only when `deps.ownerOf(target) == char`. Thus nil also means another diner to `studio/services/ServerScriptService/DalbitFood/BondRules.luau:49-56`. The attached glass case correctly identifies its holder and an unseated pourer receives no event.

Use the current place owner for a place setting and distinguish an ownerless glass from a confirmed other diner. Moderate integration risk with NPC places, held glasses and released settings. Verify original seat, adjacent unswitched seat, SWITCH, replacement occupant and truly unclaimed glass against `docs/prompts/74-eating-depth.md:64-68,153-155`. `studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau:83-85,215-227` stubs ownerOf and checks known owners.

## Progress 06:26:26 UTC

Traced mixed-ticket identity and typed split through order, job finish, tray and display. Followed visitor cleanup and both pour outcomes through the hand client, seat and reach guards, tool use, real glass fill, bond and CHECK. A positive transfer to a held glass maps to its holder, and a pour away from a table earns no event. A full glass consumes bottle contents even before a spill, ruling out a claim of completely free liquid. Direct drinks passed 23 cases and celebrity rules passed 34. The latter explicitly protects restore silence. Next check autograph, toast and profile load timing, followed by player settings. No interruption.

```
D studio/services/ServerScriptService/DalbitWork/WorkTeam.luau
D studio/services/ServerScriptService/DalbitFood/EatDrinks.luau
D studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau
D studio/services/ServerScriptService/DalbitFood/FoodBond.luau
D studio/services/ServerScriptService/DalbitFood/BondRules.luau
D studio/services/ServerScriptService/DalbitFood/FoodSummary.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolHit.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau
D studio/services/ReplicatedStorage/DalbitFood/Interact.luau
S studio/npc/tests/kitchen.luau
S studio/services/ReplicatedStorage/DalbitShared/KitFood.luau
S studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau
S studio/services/ServerScriptService/DalbitFood/ToolActs.luau
S studio/services/ServerScriptService/DalbitFood/HandServer.luau
S studio/services/ServerScriptService/DalbitFood/Setting.luau
S studio/services/ServerScriptService/DalbitFood/PourRules.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau
S studio/services/ServerScriptService/DalbitFood/tests/bond_rules.luau
S studio/services/ServerScriptService/DalbitFood/tests/drinks.luau
S studio/services/ReplicatedStorage/DalbitFood/TableItems.luau
S studio/services/ReplicatedStorage/DalbitFood/HandRules.luau
S studio/services/ReplicatedStorage/DalbitFood/HandTools.luau
S studio/services/ReplicatedStorage/DalbitFood/HandIntent.luau
S studio/services/ServerScriptService/DalbitCeleb/Celeb.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/rules.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/held.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/card.luau
S docs/detail-notes/74/eating-depth-design.md
S docs/prompts/74-eating-depth.md
```


## Evidence 06:27:08 UTC

### VD-30 | Medium | Confirmed | Bug | A returning star's autograph cannot earn the next night's meeting award in one session

**Celebrity progression.** Stay connected across two game nights. Get the same star's autograph on each night without a prior toast. The first gives the card and meeting award. The second still signs and holds the card but never reaches the new night's meeting rule. A toast with that star still works. `docs/detail-notes/6c-design.md:83-86` specifies an autograph or toast once per star per night. `docs/DECISIONS.md:1998` keys it to the server's night.

`studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:383-405,440-471` refreshes the visit schedule, checks current star and cooldown and calls grant on Autograph. Grant at lines 237-245 stores `Card_` on the player and consults `studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau:588-590`, which requires `not had`. This correctly implements the **card** contract (`docs/detail-notes/6b2/interfaces.md:68-78`). `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:165-175,193-197` depends on that single session event to run both card and met. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:638-647` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:856-879` already distinguish nightly meeting and once-only album. A rejoin may restore the opportunity because the album is restored without restoring this session flag.

Distinguish the autograph interaction from the first-card notification. Low to moderate complexity. Keep silent restoration and album HOLD, duplicate same-night attempts, server night changes and toast overlap in the regression. `studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau:992-1001` exercises next night at the rule level. The 34 passing celebrity rule tests include first-card-only behavior. Their combination leaves this integration uncovered.

## Evidence 06:28:05 UTC

### VD-31 | Medium | Strong evidence | Reliability | An autograph taken during the initial profile read can be held but never saved

**Account loading and celebrity cards.** Delay the join's first GetAsync through a star interaction by the lobby. A healthy character within the prompt's reach can sign before that read returns. `studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau:48-62` checks life and reach and forwards the press. `studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:237-245,440-471` sets the session's card attribute and holds it, with no acknowledgement from the album.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:212-229,676-702` puts the fresh session in states before yielding in loader.initial. It sets ready only after the initial attempts. `studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau:24-50` can wait and retry. In this interval `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:165-175` gets nil from grantState and skips both the card and meeting. Later attempts after readiness still see `had` in grant and do not send CardGranted. The album's HOLD checks the server profile, Profile.server lines 718-726, and the card is gone on rejoin. Distinct from VD-30, here even the first-ever collectible is lost. The normal post-load-failure session is ready and can accrue grants during background retries.

Preserve the first grant for application once ready, or defer a successful interaction until durable ownership can be recorded. Moderate complexity. Protect leave and retry identity. Test slow initial success, initial failure then retry, normal join and departure during a pending read, inspecting the saved album on rejoin. `studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau:320-332,544-551` confirms a second signature cannot re-emit. Timing feasibility is unmeasured in Play.

### VD-32 | Medium | Confirmed | Reliability | A late settings save can undo another session's accessibility changes

**Player preferences.** Allow an old server's final save of a music change to lag behind a rejoin, then change Reduce Motion or record a venue notice in the new session. Commit the new session first, then let the old session's pending update complete or retry. The newer setting reverts, including a true notice flag becoming false despite the true-only input contract. No concurrent avatar in both servers is required.

`studio/player/Settings.server.luau:83-97` closes over the entire precomputed snapshot and its UpdateAsync callback always returns `stored`, ignoring the current value even on a conflict retry. Lines 116-151 only disable saving on an outright read failure. Lines 195-233 include late, retried final saves. `studio/player/client/SettingsRules.luau:101-107,129-138,163-190,271-324` initialize flags false, encode all fields, clear per-name pending state and serialize a local writer. That writer prevents overlapping saves within one State. `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:24-38,86-92` and `studio/player/client/FlashNotice.luau:65-78` confirm that these preferences and hidden flags share a key.

Merge the fields changed by this session with the latest stored record and preserve monotonic flags. Moderate complexity, especially for concurrent changes to the same field or a change while saving. Direct settings passed 33 cases including a single scheduler's close drain at `studio/player/tests/settings.luau:316`. Exercise two schedulers with a shared delayed store, reversed completion and callback retry, confirming each independent field survives.

## Evidence 06:28:43 UTC

### VD-33 | Medium | Confirmed | Performance | Every item gift target query deep-copies all local profiles

**SHOP and ownership reads.** Opening an eligible item gift picker only needs availability, readiness and ownership. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:210-244` builds a candidate for every player and eagerly calls `d.owns(other, key)` on non-packs. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau:88-107,120-127` filters out self, unready, owners and disallowed recipients afterwards. The enabled MOON query path also runs when actual sending is disabled. Packs bypass ownership and an invalid query does not enumerate.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:539-552,766-783,795-796` forwards each ownership check to `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:658-660,569-575,425-435` including `deepCopy(stored)`, grant and refusal sets and ledger replay. Per admitted selection, up to N such materializations for N players. Each player asking once yields up to N². `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:57`, `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:158-161,306` and `studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau:52-67` give a 0.2 second server gap per player for this action. Theoretical sustained ceiling near 5N² per second, not measured traffic. This caller is independent of the regular work refresh in VD-08.

Check cheap exclusions and availability first and reuse a current effective ownership view, including incoming reservations. Moderate complexity, with stale ownership after a buy, save rejection, release or incoming gift a risk. Count profile merges, allocations, request time and returned recipients at varying population and ledger size. Include a mixed pack/item workload. `studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau:113-123,172,336-341` checks filtering with stubbed ownership.

## Progress 06:29:21 UTC

Compared per-session celebrity event identity with nightly profile rewards, held-card and profile-load timing, then checked settings persistence, notices and gift query cost. ProfileLoad rechecks session identity after GetAsync, silent restore is explicit, and departure clears celebrity cooldowns. The settings scheduler drains a local outstanding writer and direct settings passed 33. No claim of same-session write overlap. A query for current card contracts also matched lines in a dated 6c status file, which was excluded from evidence. Examining section validation and late goal signals next. No interruption.

```
D studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau
D studio/player/client/SettingsRules.luau
D studio/player/Settings.server.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebPass.server.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
S studio/player/client/FlashNotice.luau
S studio/player/client/FlashNoticeRules.luau
S studio/player/client/Settings.client.luau
S studio/player/client/MoonPaneRules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau
S studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau
S studio/services/ReplicatedStorage/DalbitGoals/FirstNightRules.luau
S studio/services/ServerScriptService/DalbitGoals/GoalsText.luau
S studio/player/tests/settings.luau
S studio/player/tests/flash_notice.luau
S docs/detail-notes/6c-design.md
S docs/detail-notes/6b2/interfaces.md
S docs/prompts/23-6b2-reach-and-celebrities.md
S docs/prompts/25-6c-progression-and-roles.md
```


## Evidence 06:29:57 UTC

### VD-34 | Low | Confirmed | Quality | One incomplete saved goal field defeats the advertised invalid-data fallback

**Progression decoding.** A version-matching goals state with table-valued tonight and week and `milestones = {}` is JSON-safe and passes `studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau:39-60,91-99` and `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:84-97`. The latter casts `raw :: State` without checking fields required on every load. Unlike a wrong version it bypasses lines 171-176. `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:156-174` replaces expired draws but never repairs milestones. GoalsRun lines 149-159,272-281 call `studio/services/ReplicatedStorage/DalbitGoals/MilestoneRules.luau:28-34` and `math.max(state.nights, nightsOut)` receives nil. The saved entry is retained before the call. Later events encounter the same error. `studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau:45-59` contains callback failures so this does not imply a whole-profile crash.

Concrete migration risk for partial or old same-version records. No evidence that today's fresh-state builder writes this malformed case. Validate required nested keys and draw IDs at the owning decoder and preserve valid paid history on recovery. Moderate complexity with replayed one-time milestones the main risk. Test missing nights, paid sets and current-day slots separately through the stand-in API in `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:115,225-258`, alongside a valid state and an expired day.

## Evidence 06:30:51 UTC

### VD-35 | Medium | Confirmed | Reliability | One paid drone show can run in two live servers after the buyer rejoins

**Moment delivery, contingent on rollout.** The baseline has no product IDs in `studio/services/ReplicatedStorage/DalbitShared/KitStore.luau:5-8,126-141`. This concerns the implemented receipt path once configured, without claiming current live charges. `docs/prompts/61-monetization.md:220-224` specifies recovery when the server dies before fulfillment.

Take server A with a paid drone show waiting behind a staff show. The buyer changes to server B while A remains populated. `studio/services/ServerScriptService/DalbitProfile/Store.luau:450-458` durably records the receipt and debt. `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:116-127` stores only kind and purchaseId and clears by ID after fulfillment. `studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau:121-124,153-160` and `studio/services/ServerScriptService/DalbitProfile/Moments.luau:175-198` enqueue the debt again on B. A's pending event remains live. `studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau:38-65` deduplicates only inside one queue. Once A's existing show ends, Moments lines 138-153,218-229 start the waiting event without revalidating the debt. Both shows can run even if B finishes and clears it first. The cleanup at lines 80-91 is asynchronous. This duplicates the effect, with no second debit implied.

Give paid fulfillment a cross-server claim with bounded recovery after a dead owner. Substantial complexity, including lease expiry and the interval between starting an external effect and acknowledging completion. Test two Moments instances over the same owed record, delayed start, buyer transfer, server death and delayed completion save. Direct moments passed 15 cases. `studio/services/ServerScriptService/DalbitProfile/tests/moments.luau:272-285,357-367` protects one queue across repeated ready calls and local retry.

## Evidence 06:31:32 UTC

### VD-36 | Medium | Confirmed | Reliability | Successful ownership checks during an unloaded session are discarded after recovery

**Store and entitlements.** Configured pass IDs are required. Baseline `studio/services/ReplicatedStorage/DalbitShared/KitStore.luau:5-8,59-99` leaves them unset. With a pass configured, let initial profile reads fail, return a successful ownership result while the profile remains unavailable, then let its background read or first save recover a profile with the opposite cached value. The successful result is lost and the stale entitlement survives until another refresh. This concerns whether the pass itself is owned, separate from the cosmetic issue in VD-03.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:676-713` spawns robux.join even after failure, while lines 359-365,418-428 intentionally exclude unloaded ledgers from live store operations. `studio/services/ServerScriptService/DalbitProfile/Store.luau:625-628` runs one refresh. `studio/services/ServerScriptService/DalbitProfile/StorePasses.luau:75-95` obtains ownership first, then skips it on nil live. Profile.server lines 309-330,669-673 settle a successful recovery without calling refresh again. A failed ownership query intentionally preserves a cached answer. This is a successful one.

Tie pass reconciliation to the authoritative session and guard responses by join identity and later purchases. Moderate complexity. Test successful true and false checks before recovery, after recovery and after departure, plus purchase-finished during a delayed check. `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:478-495` verifies cache replacement with a live profile on an explicit new join call.

### VD-37 | Medium | Strong evidence | Reliability | An old policy lookup can restore a departed user's gift permission

**Store policy lifecycle.** A policy request starts in session A, the player leaves and rejoins this server, and session B receives a refusal or a failed lookup. If A's delayed response arrives last, it can overwrite that refusal with true. Even when A returns after leaving but before B starts, a failed B read retains A's cached value, contrary to the unknown-means-gifting-off rule. No claim about actual platform billing, which also requires configured products and rollout.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:475-479,707-710,979-982` resolves a Player before the yielding policy call, starts it in a task and clears by UserId on leave. `studio/services/ServerScriptService/DalbitProfile/Store.luau:625-631` delegates load and forget. `studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau:38-71` stores by UserId, clears no cached answer on failure and checks no session after yielding. The filter at Store lines 538-543 requires both to be true, as required by `docs/DECISIONS.md:2411`, but trusts that cache. A clean first-time failed read correctly denies gifting.

Bind answers to the active join and initialize its policy independently. Low to moderate complexity. Preserve the existing unknown-buy fallback. Extend the scenarios at `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:454-475,632-648` with reordered outcomes, a failed second read, no rejoin and both buyer and recipient queries.

## Evidence 06:32:06 UTC

### VD-38 | Medium | Strong evidence | Bug | WITH FRIENDS samples the next party instead of the meal's companions

**Social rewards at a grill.** Dine together with a friend, both receive and eat enough to qualify, both CHECK and leave the chairs together. The friend's place has been released when the delayed meal event runs. Neither may earn the shared dining bonus. Conversely a solo diner whose friend arrives for the next sitting before the original hold expires can qualify without eating together. This concerns time even where Setting is the correct registry, distinct from the missing tablet registry in VD-05.

`docs/detail-notes/61/strategy.md:381` specifies a MEAL eaten with a friend. `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:210-220` releases the place on CHECK. `studio/services/ServerScriptService/DalbitFood/Setting.luau:1284-1292,1329-1339` removes current ownership, and a checked reseating ends on standing. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:195-213,218-234,520-536` emits completion at close, potentially later still for carried tools. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:285-308,318-326` looks up other players by table key only at that time. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:112-120` reads the current Setting owners with no sitting identity or meal overlap check.

Keep companion evidence tied to the qualifying meal and validate friendship against those participants. Moderate complexity around CHECK, a player leaving, moves and carried food. Retain the once-per-meal and stale callback guards. `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:318-351` uses a current player list. Vary that list between meal qualification and completion in both directions.

## Progress 06:32:19 UTC

Verified goal section depth against actual state shapes. The deepest seen-list fits the cap of eight tables. Checked milestone fallback and protected ProfileSignal fan-out, local moment deduplication versus queued fulfillment, pass and policy lifecycles and the time of social eligibility. Direct moments passed 15. Correct defenses include one local queue token, preserved debt on failed start and the explicit cache fallback for a failed pass check. Config lacks live commerce IDs, so rollout cases are conditional. Next compare final-state cleanup with service ownership, examine test seams and reconcile coverage and references. No interruption.

```
D studio/services/ServerScriptService/DalbitProfile/Moments.luau
D studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau
D studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/StorePasses.luau
D studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau
D studio/npc/FriendCache.luau
D studio/services/ReplicatedStorage/DalbitGoals/MilestoneRules.luau
S studio/services/ServerScriptService/DalbitGoals/GoalsTypes.luau
S studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
S studio/services/ServerScriptService/DalbitProfile/tests/store.luau
S studio/services/ServerScriptService/DalbitProfile/tests/moments.luau
S studio/services/ReplicatedStorage/DalbitShared/KitStore.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
S docs/detail-notes/61/strategy.md
```


## Evidence 06:33:30 UTC

### VD-39 | Medium | Confirmed | Bug | GRILL FOR GUESTS stays available to a second worker after the job is taken

**Tableside service.** A grill has a diner and a piece. Have one eligible worker claim its visit, then a second approach with the correct tool while that visit is still active. Multiple roles have Grill at `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:158,174,182,190`. The second worker sees a start prompt that cannot succeed even after offers refresh.

`studio/services/ServerScriptService/DalbitWork/TablesideRules.luau:44-59` correctly excludes staffed jobs. `studio/services/ServerScriptService/DalbitWork/TablesidePress.luau:137-169` ORs the result with offerable, which checks only diner and load at `studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau:131-137`. `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:431-438,540-543` offers the prompt. Starting at TablesideVisit lines 140-159 writes `held[user]` after ensureJob. `studio/services/ServerScriptService/DalbitFood/FoodTableside.luau:86-89` accepts an existing request or repost. `studio/services/ServerScriptService/DalbitFood/Food.server.luau:384-390` treats a non-nil repost as success and `studio/npc/TableJobs.luau:71-75` returns the busy job.

`studio/npc/Service.luau:216-232` correctly prevents double claim. TablesidePress lines 46-65,87-101 only warn when takeAt fails. No p.grill is set, so normal stopped cleanup in `studio/services/ServerScriptService/DalbitWork/JobPress.luau:119-122` misses the orphaned held record until table clear or overwrite. No double pay shown.

Distinguish a busy table from one with no job at all and unwind any failed claim. Moderate complexity with real-time offer changes. Direct Work tableside passed nine cases including open-key lookup at `studio/services/ServerScriptService/DalbitWork/tests/tableside.luau:146-170`. Exercise two staff, an NPC taker, a simultaneous release and a genuinely unrequested table through offer, claim and cleanup.

## Evidence 06:34:51 UTC

### VD-40 | Low | Confirmed | Bug | Rejoining the same server clears the per-minute TEAM limit

**Social pay.** The accepted TEAM rule at `docs/prompts/61-monetization.md:243-246` and `docs/detail-notes/61/strategy.md:190-201` limits each player to one payment a minute. A diner who receives a bonus, leaves and rejoins the same running server within a minute is eligible for another qualifying delivery immediately. Two distinct tickets and at least two distinct participants are still required.

`studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:98-101` sets Gap to 60 and Moon to 5. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:198-201` and `studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:78-92` call leave on PlayerRemoving. `studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau:74-98` sets `paidAt[userId] = nil` and treats nil as eligible. The ledger ID at WorkTeam lines 41,84 distinguishes tickets, so it does not enforce a rolling time limit. Direct team passed 11 cases. `studio/services/ReplicatedStorage/DalbitWork/tests/team.luau:124-135` explicitly expects this reset.

Keep the short-lived numeric UserId timestamp until its normal expiry. Low complexity, with bounded cleanup independent of Player instances. Check the same player on a second ticket before and at the gap across leave and rejoin, retaining distinct-user and unsuccessful-payment controls. No inference about how often a real rejoin is that fast.

### VD-41 | Medium | Strong evidence | Bug | A worker's TEAM pay can appear as earnings from an unrelated meal

**Meal summary accounting.** Work on a ticket for a different diner. Sit down to start your own meal before a runner delivers that ticket. When it lands, TEAM pays you, and CHECK at your table counts that work reward as your meal's earnings. This is an attribution error in the private display, with no extra ledger credit or public exposure implied.

`studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:41,54-58,68-87` tracks workers until delivery and pays via grantPlay with a ticket-based id. `studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau:55-65` passes kind and id on. `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:204-221` includes all Play grants. `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:18-23,93-115,131-145` chooses whatever meal is current and adds `grant.points` even when tallyPlay recognized no food event. A checked tally without a current meal can also accept these events for 192 seconds in the default configuration (`studio/build/Kit.luau:14391-14393,14413-14416`, `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1071`). The requested display is meal-specific (`docs/prompts/74-eating-depth.md:79-81,156-158`).

Scope rewards by meal identity or explicit food source, preserving valid diner TEAM, late MEAL and WITH FRIENDS where applicable. Moderate cross-system complexity. Test a worker and diner receiving the same ticket's reward while the worker has an unrelated meal, and a delayed grant after a table change. `studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau:176-210` checks Fixed and expired grants without checking unrelated Play grants.

## Evidence 06:35:10 UTC

### VD-42 | Low | Strong evidence | Reliability | Overlapping friendship checks can lose their waiters across rejoin

**WITH FRIENDS.** `studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau:47-73` and `studio/npc/FriendCache.luau:31-57` associate two mutable records with the same sorted user pair. Normally one yielding lookup answers both directions. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:101-110,255-262` forgets the cache on PlayerRemoving while a suspended checker can still own a waiter list.

Take an outstanding A/B lookup with a B/A waiter. A leaves, rejoins and the pair is queried again before the old lookup resumes. The new request replaces `waiting[pair]` and the original waiter is never resumed. The first lookup to finish now answers the replacement cache, consumes its waiter list and sets it nil. The second reaches `for _, thread in threads do` with nil. GoalsFriends.anyFriend lines 27-38 catches errors and counts no friendship for the failed lookup. GoalsRun's player record guard prevents late payout after removal but cannot restore another player's lost waiter. Timing requires a long pending request and quick rejoin.

Give each in-flight query its own waiter list and couple cache completion to that request's identity. Modest complexity. Extend the yielding coroutine scenario at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:366-400` with forget followed by a new lookup, release in both orders, check every waiter resumes and only the new answer is retained.

## Progress 06:35:18 UTC

Compared Work's idle prompts, an occupied service job, the food visit and cleanup together. Service correctly refuses a second claim and onCleared removes held visits. Work tableside passed nine and team passed 11, including the current leave reset. Checked the actual shared Play grant and private display consumers, plus opposite-direction concurrent friendship checks. Began mechanical reconciliation of my own citations and coverage. Remaining work is counterexample review, corrections, final coverage and constraints. No interruption.

```
D studio/services/ServerScriptService/DalbitWork/TablesideRules.luau
D studio/services/ServerScriptService/DalbitWork/JobOffers.luau
D studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau
D studio/npc/TableJobs.luau
D studio/npc/Service.luau
S studio/services/ServerScriptService/DalbitWork/tests/tableside.luau
S studio/services/ServerScriptService/DalbitWork/Work.server.luau
S studio/services/ServerScriptService/DalbitWork/JobPress.luau
S studio/services/ServerScriptService/DalbitWork/Jobs.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/JobRules.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
S studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau
S studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
```


## Evidence 06:36:14 UTC

### VD-43 | Low | Confirmed | Quality | Six pure-module headers direct maintainers to absent test files

**Profile and dining test discovery.** Following the advertised relative test path from each module fails before any assertion runs. A narrower ownership review based on these contracts can therefore miss the suites containing the actual regressions.

- `studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau:15` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau:12` both name `tests/profile_multiplier.luau`. `studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau:12` names `tests/profile_sections.luau`. The actual imports and command are at `studio/services/ReplicatedStorage/DalbitProfile/tests/profile_earn.luau:1-10`.
- `studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau:14` names `tests/ranks.luau`. See `studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau:1-10`.
- `studio/services/ServerScriptService/DalbitFood/TableWatch.luau:4` and `studio/services/ServerScriptService/DalbitFood/TableHolds.luau:6` name `tests/tablewatch.luau` and `tests/tableholds.luau`. `studio/services/ServerScriptService/DalbitFood/tests/open_tables.luau:9-10` imports both.

A path search under studio found none of those five advertised filenames. Direct profile_earn passed 15, roles passed nine. The concern is misleading test discovery, with real tests present. Align the references with the actual suite owners. Low complexity and no behavior change. Verify those header targets resolve to a test that imports the module.

## Coverage 06:36:35 UTC

**Independent mechanical screen.** I read the checkout's 583 Luau paths routed by the inventory to account or food. A text screen checked leading strict directives, test filenames mentioned in the first 3,500 characters, and quoted relative imports. Of 418 outside tests, 28 did not begin with the strict directive after whitespace. Of 165 inside tests, 73 did not. These are only text counts, with no blanket finding based on them. Raw filesystem-relative import checks alone are unreliable. For example `studio/player/client/WorkCard.luau:5-9` uses paths relative to the place tree, where DalbitPlayer is mapped by `default.project.json:103-106`. No missing runtime dependency is inferred from such a text match. VD-43 uses verified offline test paths.

The following S entries reflect direct source checks. M entries received the text screen only. Earlier D and S entries keep their stronger coverage. This is independent of any earlier reviewers' work.

```
S studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau
S studio/player/client/WorkCard.luau
S default.project.json
```

```
M studio/player/client/WorkClientNames.luau
M studio/player/client/WorkGoal.luau
M studio/player/client/WorkHoldPress.luau
M studio/player/client/WorkPages.luau
M studio/player/client/WorkPills.luau
M studio/player/client/WorkPrompts.luau
M studio/player/client/WorkSheet.luau
M studio/player/client/WorkState.luau
M studio/player/client/WorkSummary.luau
M studio/player/client/WorkSurface.luau
M studio/player/client/WorkTools.luau
M studio/player/client/WorkToolsAim.luau
M studio/player/client/WorkToolsMark.luau
M studio/player/client/WorkToolsPress.luau
M studio/player/client/WorkToolsRules.luau
M studio/player/client/WorkToolsStart.client.luau
M studio/player/client/WorkToolsWord.luau
M studio/player/client/WorkUi.luau
M studio/services/ReplicatedStorage/DalbitBars/TowerClient.client.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau
M studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau
M studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau
M studio/services/ReplicatedStorage/DalbitFood/AwayRing.luau
M studio/services/ReplicatedStorage/DalbitFood/AwayRingGui.luau
M studio/services/ReplicatedStorage/DalbitFood/AwayTimer.luau
M studio/services/ReplicatedStorage/DalbitFood/BiteMomentLink.luau
M studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau
M studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau
M studio/services/ReplicatedStorage/DalbitFood/CarryView.luau
M studio/services/ReplicatedStorage/DalbitFood/ColourMemo.luau
M studio/services/ReplicatedStorage/DalbitFood/DiningArt.luau
M studio/services/ReplicatedStorage/DalbitFood/DiningComponents.luau
M studio/services/ReplicatedStorage/DalbitFood/DiningLayout.luau
M studio/services/ReplicatedStorage/DalbitFood/DiningPage.luau
M studio/services/ReplicatedStorage/DalbitFood/DiningWindow.luau
M studio/services/ReplicatedStorage/DalbitFood/DropRules.luau
M studio/services/ReplicatedStorage/DalbitFood/EatFxClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau
M studio/services/ReplicatedStorage/DalbitFood/EatMomentFx.luau
M studio/services/ReplicatedStorage/DalbitFood/EatWord.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodDishes.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeat.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeshKeys.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeshNames.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeshRules.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodModelKit.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodPot.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodSides.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodTone.luau
M studio/services/ReplicatedStorage/DalbitFood/FoodWorldText.luau
M studio/services/ReplicatedStorage/DalbitFood/FullLook.client.luau
M studio/services/ReplicatedStorage/DalbitFood/FullRules.luau
M studio/services/ReplicatedStorage/DalbitFood/Grill.luau
M studio/services/ReplicatedStorage/DalbitFood/GrillChef.luau
M studio/services/ReplicatedStorage/DalbitFood/GrillCuts.luau
M studio/services/ReplicatedStorage/DalbitFood/GrillFlare.luau
M studio/services/ReplicatedStorage/DalbitFood/GrillGrate.luau
M studio/services/ReplicatedStorage/DalbitFood/GrillPiece.luau
M studio/services/ReplicatedStorage/DalbitFood/Hand.luau
M studio/services/ReplicatedStorage/DalbitFood/HandAim.luau
M studio/services/ReplicatedStorage/DalbitFood/HandArm.luau
M studio/services/ReplicatedStorage/DalbitFood/HandArmRules.luau
M studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/HandCompany.luau
M studio/services/ReplicatedStorage/DalbitFood/HandGhost.luau
M studio/services/ReplicatedStorage/DalbitFood/HandGlow.luau
M studio/services/ReplicatedStorage/DalbitFood/HandInterp.luau
M studio/services/ReplicatedStorage/DalbitFood/HandOutline.luau
M studio/services/ReplicatedStorage/DalbitFood/HandRig.luau
M studio/services/ReplicatedStorage/DalbitFood/HandScene.luau
M studio/services/ReplicatedStorage/DalbitFood/HandSeatArm.luau
M studio/services/ReplicatedStorage/DalbitFood/HandStand.luau
M studio/services/ReplicatedStorage/DalbitFood/HandTap.luau
M studio/services/ReplicatedStorage/DalbitFood/HandTarget.luau
M studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarItem.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarModel.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarMoment.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarRing.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarRingPath.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarRules.luau
M studio/services/ReplicatedStorage/DalbitFood/HotbarSlot.luau
M studio/services/ReplicatedStorage/DalbitFood/InputGate.luau
M studio/services/ReplicatedStorage/DalbitFood/MealCard.luau
M studio/services/ReplicatedStorage/DalbitFood/MealCardClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/MealCardRules.luau
M studio/services/ReplicatedStorage/DalbitFood/MealPages.luau
M studio/services/ReplicatedStorage/DalbitFood/MealSummaryRules.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuBasket.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuCard.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuCardFood.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuCardLayout.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuCardModel.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuCardText.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuChrome.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuGlyphs.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuIcons.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuLayout.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuNavigation.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuOrderRules.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuOrders.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuParts.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuReceipt.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuRemotes.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuSend.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuShell.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuState.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuTabs.luau
M studio/services/ReplicatedStorage/DalbitFood/MenuView.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderBar.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderBarDraw.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderBarRules.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderRowFit.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderRowIcon.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderRowRules.luau
M studio/services/ReplicatedStorage/DalbitFood/OrderRowView.luau
M studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau
M studio/services/ReplicatedStorage/DalbitFood/PlaceCard.luau
M studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/PlaceWords.luau
M studio/services/ReplicatedStorage/DalbitFood/PlaceWorldText.luau
M studio/services/ReplicatedStorage/DalbitFood/Scope.luau
M studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/ServiceRings.luau
M studio/services/ReplicatedStorage/DalbitFood/SettingModels.luau
M studio/services/ReplicatedStorage/DalbitFood/SettingRecipes.luau
M studio/services/ReplicatedStorage/DalbitFood/Spots.luau
M studio/services/ReplicatedStorage/DalbitFood/Stew.luau
M studio/services/ReplicatedStorage/DalbitFood/SummaryRows.luau
M studio/services/ReplicatedStorage/DalbitFood/TableDetail.luau
M studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletDraw.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletFace.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletLayout.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletScreen.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/TabletsWatch.luau
M studio/services/ReplicatedStorage/DalbitFood/ToolAnim.luau
M studio/services/ReplicatedStorage/DalbitFood/ToolAnimPlayer.luau
M studio/services/ReplicatedStorage/DalbitFood/ToolNames.luau
M studio/services/ReplicatedStorage/DalbitFood/ToolReact.luau
M studio/services/ReplicatedStorage/DalbitFood/ToolRules.luau
M studio/services/ReplicatedStorage/DalbitFood/WorkStandDown.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapBookLayout.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapBookView.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapPicture.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapRules.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapsClient.client.luau
M studio/services/ReplicatedStorage/DalbitFood/WrapsTab.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/awayring.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/bite_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/carryview.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/colourmemo.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/dininglayout.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/diningmatrix.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/drop_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/eat_fx_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/foodactrules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshkeys.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshrules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/foodtone.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/full_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/grill.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/grill_v2.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand_arm_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand_company.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand_ghost.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hand_stand.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_item.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_moment.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/input_gate.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/interact.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/meal_card_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/meal_summary.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/mealpages.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menubasket.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menunavigation.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/menuview.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/order_row_fit.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/orderbar.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/partyclient.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/placewords.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/spots.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/stew.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tabletlayout.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tabletscreen.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tool_anim.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tool_hit.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tool_intent.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tool_react.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/tool_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/work_stand_down.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/wrap_rules.luau
M studio/services/ReplicatedStorage/DalbitFood/tests/wrapbook_layout.luau
M studio/services/ReplicatedStorage/DalbitGoals/FlightRules.luau
M studio/services/ReplicatedStorage/DalbitLine/LineConfig.luau
M studio/services/ReplicatedStorage/DalbitLine/LineHudRules.luau
M studio/services/ReplicatedStorage/DalbitLine/LineNames.luau
M studio/services/ReplicatedStorage/DalbitLine/LineRules.luau
M studio/services/ReplicatedStorage/DalbitLine/LineRush.luau
M studio/services/ReplicatedStorage/DalbitLine/LineSteps.luau
M studio/services/ReplicatedStorage/DalbitLine/tests/linehud.luau
M studio/services/ReplicatedStorage/DalbitLine/tests/linerules.luau
M studio/services/ReplicatedStorage/DalbitLine/tests/linesteps.luau
M studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshNames.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau
M studio/services/ReplicatedStorage/DalbitProfile/StoreRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/fx.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/grant_memory.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_rules.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/store_rules.luau
M studio/services/ReplicatedStorage/DalbitTableside/TablesideConfig.luau
M studio/services/ReplicatedStorage/DalbitTableside/TablesideNames.luau
M studio/services/ReplicatedStorage/DalbitTableside/tests/tablesiderules.luau
M studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau
M studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkArgs.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearNames.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearRules.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkLocks.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkNames.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPiping.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkViewRules.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/WorkKit.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/args.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/front.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/locks.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/work.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau
M studio/services/ServerScriptService/DalbitBars/BarModels.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebGrip.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebLookData.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebPortraits.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/chef.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/data.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/grip.luau
M studio/services/ServerScriptService/DalbitFood/CarriedItems.luau
M studio/services/ServerScriptService/DalbitFood/DropPlace.luau
M studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau
M studio/services/ServerScriptService/DalbitFood/EatFood.luau
M studio/services/ServerScriptService/DalbitFood/EatFoodWorld.luau
M studio/services/ServerScriptService/DalbitFood/EatGrill.luau
M studio/services/ServerScriptService/DalbitFood/EatHand.luau
M studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau
M studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau
M studio/services/ServerScriptService/DalbitFood/EatHold.luau
M studio/services/ServerScriptService/DalbitFood/EatNames.luau
M studio/services/ServerScriptService/DalbitFood/EatWorld.luau
M studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau
M studio/services/ServerScriptService/DalbitFood/FoodNames.luau
M studio/services/ServerScriptService/DalbitFood/FoodNotice.luau
M studio/services/ServerScriptService/DalbitFood/FoodNpcBite.luau
M studio/services/ServerScriptService/DalbitFood/FoodWire.luau
M studio/services/ServerScriptService/DalbitFood/GrillLay.luau
M studio/services/ServerScriptService/DalbitFood/HandPresence.luau
M studio/services/ServerScriptService/DalbitFood/HeldSize.luau
M studio/services/ServerScriptService/DalbitFood/HeldTools.luau
M studio/services/ServerScriptService/DalbitFood/Menu.server.luau
M studio/services/ServerScriptService/DalbitFood/NpcBite.luau
M studio/services/ServerScriptService/DalbitFood/OrderRowFeed.luau
M studio/services/ServerScriptService/DalbitFood/PairInHand.luau
M studio/services/ServerScriptService/DalbitFood/SeatToolRules.luau
M studio/services/ServerScriptService/DalbitFood/SettingLayout.luau
M studio/services/ServerScriptService/DalbitFood/SettingPieces.luau
M studio/services/ServerScriptService/DalbitFood/SettingSpots.luau
M studio/services/ServerScriptService/DalbitFood/SpotPlans.luau
M studio/services/ServerScriptService/DalbitFood/TipGrip.luau
M studio/services/ServerScriptService/DalbitFood/ToolDrop.luau
M studio/services/ServerScriptService/DalbitFood/ToolFlip.luau
M studio/services/ServerScriptService/DalbitFood/ToolGrip.luau
M studio/services/ServerScriptService/DalbitFood/ToolHold.luau
M studio/services/ServerScriptService/DalbitFood/ToolPose.luau
M studio/services/ServerScriptService/DalbitFood/ToolSeats.luau
M studio/services/ServerScriptService/DalbitFood/ToolServer.luau
M studio/services/ServerScriptService/DalbitFood/ToolStore.luau
M studio/services/ServerScriptService/DalbitFood/TrayRules.luau
M studio/services/ServerScriptService/DalbitFood/tests/bottle_tools.luau
M studio/services/ServerScriptService/DalbitFood/tests/eat.luau
M studio/services/ServerScriptService/DalbitFood/tests/eat_depth_names.luau
M studio/services/ServerScriptService/DalbitFood/tests/eat_food.luau
M studio/services/ServerScriptService/DalbitFood/tests/eat_moments.luau
M studio/services/ServerScriptService/DalbitFood/tests/eat_wiring.luau
M studio/services/ServerScriptService/DalbitFood/tests/food.luau
M studio/services/ServerScriptService/DalbitFood/tests/food_grillfor.luau
M studio/services/ServerScriptService/DalbitFood/tests/food_hooks.luau
M studio/services/ServerScriptService/DalbitFood/tests/food_sittings.luau
M studio/services/ServerScriptService/DalbitFood/tests/food_state.luau
M studio/services/ServerScriptService/DalbitFood/tests/food_wire.luau
M studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau
M studio/services/ServerScriptService/DalbitFood/tests/grill_lay.luau
M studio/services/ServerScriptService/DalbitFood/tests/hand_acts.luau
M studio/services/ServerScriptService/DalbitFood/tests/lay.luau
M studio/services/ServerScriptService/DalbitFood/tests/npc_bite.luau
M studio/services/ServerScriptService/DalbitFood/tests/order_row_feed.luau
M studio/services/ServerScriptService/DalbitFood/tests/pair_in_hand.luau
M studio/services/ServerScriptService/DalbitFood/tests/places.luau
M studio/services/ServerScriptService/DalbitFood/tests/seat_tool_rules.luau
M studio/services/ServerScriptService/DalbitFood/tests/second_diner.luau
M studio/services/ServerScriptService/DalbitFood/tests/set_downs.luau
M studio/services/ServerScriptService/DalbitFood/tests/spot_plans.luau
M studio/services/ServerScriptService/DalbitFood/tests/spots_laid.luau
M studio/services/ServerScriptService/DalbitFood/tests/tip_grip.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_drops.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_flip.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_grip.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_pose.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_seat.luau
M studio/services/ServerScriptService/DalbitFood/tests/tool_stage.luau
M studio/services/ServerScriptService/DalbitFood/tests/tray.luau
M studio/services/ServerScriptService/DalbitFood/tests/wrap_stage.luau
M studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau
M studio/services/ServerScriptService/DalbitGoals/GoalsRequests.luau
M studio/services/ServerScriptService/DalbitLine/Line.server.luau
M studio/services/ServerScriptService/DalbitLine/LineRushLight.luau
M studio/services/ServerScriptService/DalbitLine/LineServerConfig.luau
M studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau
M studio/services/ServerScriptService/DalbitProfile/Displays.server.luau
M studio/services/ServerScriptService/DalbitProfile/MomentRules.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileState.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau
M studio/services/ServerScriptService/DalbitProfile/StoreTypes.luau
M studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
M studio/services/ServerScriptService/DalbitWork/DeckHooks.luau
M studio/services/ServerScriptService/DalbitWork/DeckSeats.luau
M studio/services/ServerScriptService/DalbitWork/Decks.luau
M studio/services/ServerScriptService/DalbitWork/FrontBooths.luau
M studio/services/ServerScriptService/DalbitWork/FrontCoats.luau
M studio/services/ServerScriptService/DalbitWork/JobStations.luau
M studio/services/ServerScriptService/DalbitWork/JobTypes.luau
M studio/services/ServerScriptService/DalbitWork/PlayerBody.luau
M studio/services/ServerScriptService/DalbitWork/Uniform.luau
M studio/services/ServerScriptService/DalbitWork/UniformJacket.luau
M studio/services/ServerScriptService/DalbitWork/WorkClocks.luau
M studio/services/ServerScriptService/DalbitWork/WorkGear.luau
M studio/services/ServerScriptService/DalbitWork/WorkGearPlan.luau
M studio/services/ServerScriptService/DalbitWork/WorkHost.luau
M studio/services/ServerScriptService/DalbitWork/WorkPaths.luau
M studio/services/ServerScriptService/DalbitWork/WorkProps.luau
M studio/services/ServerScriptService/DalbitWork/WorkPropsCues.luau
M studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau
M studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau
M studio/services/ServerScriptService/DalbitWork/WorkState.luau
M studio/services/ServerScriptService/DalbitWork/WorkWatch.luau
M studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
M studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau
M studio/services/ServerScriptService/DalbitWork/tests/workgearplan.luau
```

## Coverage 06:37:02 UTC

**Remaining mechanical cases.** Parsed the 26 account and food metadata files as JSON and checked same-stem scripts. Twenty use Client with a .client.luau sibling and six use Legacy with a .server.luau sibling, all enabled. The two shell entry points passed bash -n. Both Python test files parsed via ast.parse. These checks establish syntax and file pairing only. Their test procedures and Roblox execution were not run by this screen.

```
M studio/player/client/WorkHud.meta.json
M studio/player/client/WorkToolsStart.meta.json
M studio/services/ReplicatedStorage/DalbitBars/TowerClient.meta.json
M studio/services/ReplicatedStorage/DalbitCeleb/CardHold.meta.json
M studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.meta.json
M studio/services/ReplicatedStorage/DalbitFood/EatFxClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/FoodClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/FullLook.meta.json
M studio/services/ReplicatedStorage/DalbitFood/HandClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/Hotbar.meta.json
M studio/services/ReplicatedStorage/DalbitFood/MealCardClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/MenuPanel.meta.json
M studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/PlaceClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/WrapsClient.meta.json
M studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.meta.json
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.meta.json
M studio/services/ServerScriptService/DalbitBars/tests/run.sh
M studio/services/ServerScriptService/DalbitCeleb/CelebPass.meta.json
M studio/services/ServerScriptService/DalbitCeleb/tests/run.sh
M studio/services/ServerScriptService/DalbitFood/tests/world_names.py
M studio/services/ServerScriptService/DalbitGoals/Goals.meta.json
M studio/services/ServerScriptService/DalbitLine/Line.meta.json
M studio/services/ServerScriptService/DalbitProfile/Displays.meta.json
M studio/services/ServerScriptService/DalbitProfile/Profile.meta.json
M studio/services/ServerScriptService/DalbitWork/Work.meta.json
```


## Progress 06:37:58 UTC

Rechecked the end of the checked-place hold against meal expiry and gift readiness against the rollout guard. Confirmed the venue flags share a settings key and role ladders have real tests under a different filename. Direct display_spare (3), profile_requests (9), profile_result_rules (14) and profile_leave (6) passed with exit zero. Their controls cover shared display pads, limiter cleanup, target exclusions and bounded leave loops. Reconciled my own coverage paths, inventory and citation ranges. No tracked changes. Final assessment below distinguishes trace depth and live gaps. No interruption.

```
S studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau
S studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
```


## Assessment 06:38:24 UTC

**Verification result.** The 43 evidence entries contain 11 High, 26 Medium and 6 Low ratings. I classified 28 as Confirmed and 15 as Strong evidence. Confirmed refers to source logic under the given trigger. It does not imply observed production impact. The largest account risks involve replacing saved progress during unavailable or overlapping reads (VD-12, VD-13), losing shift earnings during initial load (VD-10), and presenting unavailable purchases and goals (VD-01, VD-06, VD-07). Dining risks center on which meal a move or CHECK owns (VD-04, VD-15, VD-20) and whether a public cart or Assigned bar can reliably serve its next party (VD-22, VD-23).

**Coverage and limits.** Using the strongest label per path, the 249 account and 364 food inventory rows include 79 deep, 102 sampled and 432 mechanical only. Across 674 distinct files including dependencies, 88 deep, 154 sampled and 432 mechanical only. All reported paths resolve. A mechanical screen does not establish runtime correctness. Large portions of the display, gear, card artwork, detailed recipes and test fixtures received only that screen. Costs are source counts, with no live timings. No Studio, network, marketplace, policy, DataStore or real device exercise. No full suite, bundle generation, new tests or gate run. Profile and food_wraps standalone attempts lacked required source arguments as logged above. The report is the only written output.

**Window.** Automatic context compactions occurred, with work resumed and no observed task stoppage or deliberate wait. The largest progress interval was 218 seconds from 06:19:53 to 06:23:31 UTC. The director's session metadata table reports gpt-6.3-astra with persistent effort for verify_data.

## Verification 06:38:37 UTC

Final integrity checks confirmed 43 consecutive finding IDs, paired Markdown fences, 15 progress entries, existing citation paths and in-range explicit line references. Both staged and unstaged tracked diffs were empty at the assigned commit. The reported duration includes host processing.

End UTC 2026-12-26 06:38:46
