# Brief 90 independent plan validation at 03de76171

## Accounts and earnings


Independent source review only. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

ACCOUNT-48 PASS. Under studio/services/ReplicatedStorage/DalbitProfile, ProfileOwed.luau:147–177 takes the record without a receipt while owe supplies one. ProfileMerge.luau:105–126 processes entry receipts before take. ServerScriptService/DalbitProfile/Store.luau:294–312 checks the durable receipt before clearing the recipient. Marking only consumed exact legacy giving within take closes the giver-first route and avoids false receipts from stale proposed settlements. Queue redemption stays independent. Require the plan's two write orders, retries, missing records, malformed data, normal queue and grant eviction checks. Historical unmarked payouts remain unresolved.

Used git rev-parse HEAD, rg and sed on audit, plan, sources and tests. No implementation, test execution or Studio checks.

VP-37 PASS for the default path. Under studio/services/ServerScriptService, DalbitMix/MixLineApply.luau:130–153,310–312 checks the stale invitation while the candidate booking uses the returned paid bit. DalbitWork/DeckSeats.luau:90–132 and DalbitProfile/ProfileRoles.luau:299 onward check actual access. Preserve token provenance during temporary entitlement loss. At MixLineApply:558–564 capture based on booked eligibility so a restored guest at verdict has a source at line 387. Check this sequence alongside renewal, reseat and card-to-payout parity. No live callback ordering verified.

ACCOUNT-04 / VD-08 PASS. DalbitProfile/ProfileApiRuntime.luau:203–221 builds fresh roles and ranks via ProfileRoles.luau:112–132 from passes, confirmed unlocks and shifts. ReplicatedStorage/DalbitProfile/ProfileRules.luau:441–447 projects via ProfileMerge. Empty entries with loaded decoded state leave those inputs unchanged, even for pending equips. Keep all fallbacks and current readiness checks. JSON work remains.

ACCOUNT-15 PASS for public updates. DalbitGoals/GoalsRun.luau:129–148,248–258,526–585 separates display from section writes and has two stale request paths. Comparing copied public payload and Work pair independently preserves private-only changes, provided explicit stale replies remain forced and lifecycle state resets as planned. ReplicatedStorage/DalbitProfile/ProfileSections.luau:63–89 provides copy and equality. Profile reads and private saves remain.

## Sky cars


Independent source review only. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

- MOTION-12 PASS for partial allocation reduction. In studio/services/ReplicatedStorage/DalbitSkyCar, SkyCarPath.luau:138–146,210–212,247–267,385–391 discard Bézier y before distance and replace it at pose time. SkyCarVec.luau:39–41,55–57,72–74 confirm scalar horizontal chord equivalence. Searched both SkyCar trees for .points, finding unrelated Recovery uses only outside Path. At 256 intervals the plan removes 257 sample records and 512 difference/flat vectors per normal arc, or 2,103,984 at 2,736 arcs. Arithmetic estimate only. Require the specified old-module pose and swept-prefix comparison. Repeated full arc computation and engine-query cost remain.
- MOTION-49 PASS. In studio/services/ServerScriptService/DalbitSkyCar, SkyCarPilotServer.luau:320–353 distinguishes waiting and airborne plans. SkyCarPilotPlace.luau:258–322 samples since first, uses strictly increasing scheduled times and tests even the final self-chord. The cache keeps that suffix separate from the live first point, keyed per replacement with plan/geometry and rewind validation. Existing tests/skycar_replacement.luau instruments actual poses and nearChord lengths. Require moving-blocker and advancing-time parity as planned.

Used git rev-parse HEAD, rg and sed on the plan, audit and code. No tests or live profiling performed in this planning-only review.

## Rain carriers

MOTION-33 — PASS. Reviewed plan-rain-fourth.md at DALBIT 03de76171. RainPlan:295–328,364–378 returns the same uncapped array on a cache hit but constructs a new capped selection. Identity reuse of only the box prefix is sound for the fixed config. Keep that conversion helper pure in RainPool, with state provided by StreetRain, so the offline fixture measures actual conversion reuse. Never append glass into the saved prefix. StreetRain:119–176 is the only live caller. Keep the post-query ready check, replan success and lastCamera updates even if the diff is empty. Rate comparison on every visible slot when planned or factor changed covers fades and storm transitions without movement. Clear state on hide and reinitialize even if geometry matches.

rainpool:191 and :249 expect full shows, both correctly identified for revision. The planned independent slot replay checks visible state instead of counting sparse updates as totals. WeatherConfig:99–116 and Kit:2306 confirm limits and nominal cadence. 320 repeated writes per 80-slot hit is audit-derived and conditional on the reported fixture. No measurements or tests run for plan review. Live glass, storm, camera loss and rain restoration remain engine checks. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## Drink ledges

FOOD-10 / VD-24 — PASS for the scoped membership and repeated-sort fix. Reviewed plan-food-fourth.md against 03de76171. Tables:179–181,217–274 mutates registries at reset and the two setters. Callers in LedgeSpots:59, SettingSpots:351, FoodTablets:309,319,512,517 and tests read these lists without mutation. Preserve the distinct Tables.places() group view used by seat prompts. The proposed second return keeps clearKeys callers consuming the first list, including open_tables:411–414. Preserve cancellation on missing key or different active anchor before the Life checks, including pending jobs and late completions.

Confirmed source model from ZonesClub, Fitout, Plan, Kit and KitFood. 58 + 7 + 8 authored ledges implies 2,628 + 2,701 array positions versus 146 map probes and 73 inserts on a stable ledge-only pass if all registered. TableWatch:102 and FoodTablets:517–522 account for that work. One sort per refreshed key view excludes other sorts such as LedgeSpots.diff. VD-24 tag and seat rediscovery remains by design. Tables is 991 lines, keep helper compact. Proposed offline tests and focused checks cover scope. No execution, engine timing or live verification. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## HUD timers

UI-33 — PASS. Reviewed plan-ui-fourth.md against 03de76171 and verified the isolated b90d-ui checkout at that revision. git grep of house Tween constructors confirms TipsyIndicator.client:31, CarryBar:218 and HudPane:258. No runtime import found for SkyCarHudPanel. Fusion Animation/Tween:61–65,158–168, ExternalTime:47–79 and Graph/change:35–37,61 support the proposed count of four temporary tables per idle timer per render. Hotbar.client:346–352 owns mount release. The existing GuiState mapping and Fusion Oklab interpolation (Animation/lerpType:32–39) stay intact. The reduced-motion bypass in TipsyIndicator:60–62 needs the raw goal and continued animation underneath it, as planned.

Use the disposable scope for the Observer too. Require one parent cleanup, invalidation on destruction and stale delayed settlement guards across retarget, including A → B → A. Keep actual release outside the update traversal. Tests for the pure controller measure lifecycle counts, while visual smoothness, engine timer disposal, scheduling of the last rendered sample relative to task.delay and added active propagation cost remain unverified. Named existing test files and command headers checked. No tests or Play run in plan review. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## DJ handover

SHOW-01 / VP-01 related same-DJ boundary — PASS at 03de76171 in clean b90d-dj. I independently ran both read-only Luau probes from plan-dj-fourth.md in studio/services/ServerScriptService/DalbitMix/tests. Real judge delivered SMOOTH on B before louder B at 1003.25. The separate line fixture in both modes gave four grades instead of three, ROUGH downgraded GREAT SET to SET DONE and CLEAN left zero successor JOBs. Reversed-order controls kept three grades, GREAT SET and CLEAN successor amounts 1 default or 7 candidate. These are separate probes, so the combined regression in step 3 matters.

MixDecksWatch.judgeAndWatch currently dispatches before watchLouder. MixLine:317–331,492–514 settles onAir and projects holds before returning. MixLineHolds.decksOf gives an incoming DJ both decks. MixDecks:101–126,270 and MixDecksCore:218–232 allow intersection by player identity after projection. Retain the sampled tell, CLEAN HYPE and two spent serials. For a simultaneous accepted incoming change only, dispatch a nonempty surviving subset once after projection. Preserve off-air nil distinct from no accepted change. Leave MixVenue:325–335 and MixLine active booking checks intact.

VP-37 owns default eligibility, renewal and reseat earnings in MixLineApply and related mix_line and mix_vote_profile tests. This fix owns MixDecksWatch, mix_decks and mix_vote_ownership. Keep that split and test the combined result after integration, particularly one unlocked B2B member, access changed across rollover, no replacement-owner payout and deferred old-token verdict. No changes to vote policy, activation, default premature settlement or payout calculations. No Play or implementation checks run.
Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## Construction procedures

03de76171 • plan-ops-followup.md lines 52,59 • documentation only in docs/ops/build.md.

CITY-02 PASS. Lines 274–278 select Dalbit under Gust and DalbitDistrict under Site via Kit:78–85,11494–11500. Match Build5o:96 with the cloned Kit.WorldRoots.District in both fresh kit naming and live lookup. Separate spawn, done check and read-only plan from apply. Retain the kit, plan and full trial pages across calls. Stop on unexpected paths, missing pages or refusals.

BUILD-05 PASS with clarification. The “sibling kit” for graft must be an unparented Folder named Building per build.md:287–293. Building_Kit is the whole-swap route only. Remove lines 49–58 live deletion and write. Build/init:325–329 calls Systems.Stair:152–153 without placement. Preserve isolated unparented use. For live changes finish the full kit with Build.onFrame once (init:512–528), compare all pages, then follow the existing graft route. No Seoul version stamp argument. SeoulGraft:361–367,450–452 writes a swap stamp on Building for moves. Whole replacement uses SwapStamp.publish and the sky mask follows all swaps. Source trace only, no Studio or edits to procedures.
Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## Fall guards

DIR-05 / UI-14 / VP-25 PASS. Checked b90d-extra at 03de76171. Updraft.server:237–258,323–325,401–406 resolves the same hierarchy per edge on initial publication and before every scan, including empty servers. UpdraftEdge:66 starts live optional and UpdraftRules:292,495,522 skip only false. Preserve nil→false publication, explicit nil memo misses and independent changed-only writes in order. A scan-local boolean map is sufficient even for replacement at the same path. No cached Instances or cross-scan ownership.

Counted Kit:15841–15953 rail vertices 14,3 repeated four times. UpdraftRing:34–55 gives 60 edges. Kit:16025–29 and skygatepark_fixture:38–41 confirm the conditional model for two present roots, two park edges and no stands. 62 splits and 128 lookups become two and six per refresh. Attribute write counts should be identical. Existing bundled test command verified by header. No runtime measurements or Play. FOOD-26 remains outside this fix.
Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

## Wet footsteps

SHOW-09 PASS in clean b90d-extra-motion at 03de76171. Footsteps.client:191–215 checks a present floor before movement. WeatherPlace:99–110 distinguishes not-ready from nil outside. WeatherSoundRules:93–101 and WeatherSoundConfig:128–139 make unroofed eligibility a valid early guard after readiness. WetSteps:79–98 can skip filter, ray and mask there. Preserve initial dry and warning paths, per-character roof deadline, model exclusion and ray-hit mask short circuit. Clearing only that character's deadline after an ineligible rainy check intentionally fixes stale cover on immediate reentry. Rapid repeated boundary crossings could increase eligible probes, so restrict the zero-ray claim to continuously ineligible models.

The real-source bundle and fixture controls are appropriate. 40 indoor models × two due rounds imply 80→0 roof rays and filter assignments, and 80→0 masks on forced misses. Half outdoor implies 40 rays. No timing or live results. MOTION-18 deferral is sound. SkyCarFleet:285–291,328 still publishes Near, runtime.md:318–319 specifies it, and SkyCarTrips:128 uses current proximity for booking. Leave that contract outside this slice.
Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.
## Grant retry and rollback

Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

PASS for withholding ACCOUNT-17 / VD-13 and SHOW-01 / VP-01 activation and general retry changes this batch. No protocol is ready for implementation. S and R below are studio/services/ServerScriptService/DalbitProfile and studio/services/ReplicatedStorage/DalbitProfile.

**High risk independently reproduced.** R/ProfileMerge.luau:91–96 tests “if seen[e.id] then” before “if wasRefused[e.id] then”. R/ProfileGrantMemory.luau:43–47 trims “out.grants” and “out.refusals” independently. In read-only luau stdin from R I required ./ProfileRules and ./ProfileKinds. With items={} and grantMemory from studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau, used ProfileRules.merge on fresh() with entries containing a single Kind.Buy, id retry, price 7, item test, equips={}. Confirmed first refusal. Separately merged N new unique entries beginning with points=10 followed by stats={other=1}, then retried the original entry. N=999 retained both records, balance stayed 10, no ownership, one refusal. N=1000 retained the refusal alone, balance fell 10 to 3, ownership true, zero returned refusals. Memory 3 with N=2 and 3 gave the same split. Synthetic merge fixtures only. This concerns ordinary checked debits. Versioned payments dispatch earlier. A narrow guard against bypassing a still-recorded refusal could be separately planned with coverage for contradictory historical outcomes, covered-prefix delivery and both lists evicting. It cannot establish general retry safety.

**Evidence boundary.** S/ProfileSaves.luau:194–226 snapshots a prefix and only calls saved on confirmation. S/StoreSaves.luau:45–85 handles direct writers too. R/ProfileRules.luau:606–635 supplies a meal ID, points and meals stat. R/ProfileMerge.luau:105–107,140–156,180 retains no independent meal witness. Two histories with a different writer earning equivalent points and stats converge once the differing IDs are evicted, despite opposite retry obligations. Self-eviction requires no other writer. Chunking alters ordering and atomicity. No larger finite bound resolves arbitrary overlap. S/tests/goal_overlap_probe.luau:366–377 explicitly allows replay via extraBase. I inspected the disposable probe source and original test, without rerunning the investigator's ledger or DJ measurements.

**Rollback.** R/ProfileProgress.luau:37–54,70–80 routes the default reader to S/ProfileSession.luau:15–40, which requires “data.goalLedgerVersion == nil”. Candidate rejects legacy snapshots. Using git show 4437a1708 on R/ProfileStoreFields.luau:86–90 confirmed “out.sections[name] = ProfileSections.copy(data)”. A stale historical write can replace a marked page and erase later progress. Current default refusal protects the key but blocks routine operations. No verified compatible rollback, writer drainage or durable bounded retry evidence. Retain brief 90's specific incomplete-goal decision without extending it to other payments.

No Studio, production operations, repository edits, broad checks or live performance or incidence measurements.
## Retained purchase refusals

PASS for the narrow plan at 03de76171, compatible with 98ca53a86. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

Under studio/services/ReplicatedStorage/DalbitProfile, ProfileMerge.luau:43–46,85–96,126–139 defines checked purchases, dispatches versioned payments first and records ordinary Buy claim failures and inadequate funds. The plan's additional condition requires both a retained refusal and a Buy or checked debit. Keep the old seen case unchanged. ProfileRules.luau:481–484 issues session-specific IDs. A different ID remains independently eligible. ProfileShop.luau:201–223 converts returned refusals to held gift cancellation and suppresses Buy acknowledgement. ServerScriptService/DalbitProfile/ProfileSaves.luau:221–235 confirms only newly opened locks.

Checked git show 98ca53a86 and git diff from 03de76171. No diff to ProfileMerge or tests/profile_saves. ProfileOwed.take at 98ca53a86:155–174 consumes records and shares receipts after settlement. Refund and queue entries do not satisfy the proposed purchase predicate. A retained refusal prevents a new legacy giving record, leaving independent historical evidence untouched.

Reviewed tests/profile_saves.luau:197–226,281–307 and the retry fixtures. Earlier isolated merge reproduction at the configured limit retained the refusal after grant eviction yet charged 7 from 10 at 1,000 newer grants. At 999 the refusal still worked. Require the proposed save-level round trips, ordinary debit and cancellation assertions, fresh IDs, independent ownership and versioned controls. No general guarantee after both windows expire. No activation, migration, live checks, implementation or broad runs.

## DJ listener reads

PASS for the role-check portion at b90d-listeners 8a3d76775. Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

Under studio/services/ServerScriptService, DalbitMix/MixLine.luau:203–208 calls hooks.may per personal view. MixVenue.luau:154–160 and DalbitWork/DeckHooks.luau:299–302 retain attachment and presence checks. WorkAccess.luau:82–105 reads only roles after free and staff exemptions. DalbitProfile/ProfileApiRuntime.luau:203–260 uses the same workFields and staff lookup for both projections. ProfileRoles.luau:112–132 reads current passes and confirmed unlocks/shifts on backed sessions. A loaded, stored session with no entries can use those fields directly even with pending equips. All other ready states still project. Keep separate canBook and nil handling, full read for uniforms and current authorization at every decision. MixLineApply.luau:119–145 and WorkBookings.luau:96–107 keep default checks and candidate booking delegation distinct. ProfileMerge.luau:85–96 still delegates versioned payments before checking ordinary refusals.

git rev-parse HEAD and git status confirmed the assigned clean checkout before review. rg found five WorkAccess.new call sites. The two test ports in workaccess and workview need workRead. The other three already expose it. Ran the plan's isolated Catalogue count via luau stdin and obtained 90 items and 23 titles, consistent with 1,800 catalogue iterations and 460 title checks for 20 full listener reads. Those are source counts. Keep independent counters for display and eligibility, full-read comparisons, pending state and authorization controls. No timings or live tests. Repeated queue searches remain open.
