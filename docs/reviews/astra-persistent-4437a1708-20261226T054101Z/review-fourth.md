# Brief 90 fourth batch independent reviews

These are the reviewers’ reports on the original worktree revisions. The delivery record in [code-review.md](code-review.md) maps them to the integrated revisions.

## Brief 90 account and DJ review

Compared each assigned worktree with 03de76171 using git status, git log, git diff and focused source reads. Paths below use R for studio/services/ReplicatedStorage and S for studio/services/ServerScriptService. Ran each listed test with luau, except the two noted fixture runs. No Studio, production data, broad suites, gate, deployment or geometry checks in this offline source review.

### ACCOUNT-48 pass at 98ca53a86

R/DalbitProfile/ProfileOwed.take marks the common repayment receipt only after finding exact legacy giving. ProfileMerge checks that receipt on forwarding. A queued refund still pays once and retires matching stale giving. I ran R/DalbitProfile/tests/profile_owed.luau (14 passed) and S/DalbitProfile/tests/store.luau (33 passed). These cover both orderings, interrupted delivery confirmation, stale proposals, retries, grant eviction and unknown schemas. Historical refunds lacking durable evidence remain unresolved. Protection across deployments depends on compatible writers.

### ACCOUNT-04 / VD-08 pass at d67c1f34a

S/DalbitProfile/ProfileApiRuntime.workRead skips the projection only when loaded, stored and free of pending ledger entries. ProfileRoles builds fresh results from fields unchanged by pending equips. Staff and readiness still use current state. S/DalbitProfile/tests/profile_api.luau passed 32 tests. S/DalbitWork/tests/workview.luau passed with histories of 1 and 1,000 grants. For 40 players, idle pushes merged zero profiles and a mixed push merged the 10 pending ones. Each push retained 400 shift visits and 40 encodes. These are operation counts, without live timing.

### VP-37 pass at 29f52b936

R/DalbitMix/MixLineB2b and MixLineRules document the informational invite snapshot. S/DalbitMix/MixLineApply samples permission at booking and renewal, requires current permission for default payouts and retains source attribution for pending votes. Candidate bookings retain their own authority. Reviewed fixtures/MixVoteRig and ran S/DalbitMix/tests/mix_line.luau (56 passed), mix_vote_ownership.luau and mix_vote_profile.luau (passed), plus S/DalbitWork/tests/deckseats.luau (19 passed). Checked guest readiness, access changes, grant and card parity, renewal and fallback, pending attribution and forfeit. Default grant dispatch is synchronous in this fixture. Live callback ordering is unverified.

### ACCOUNT-15 pass at 08ceaa842

S/DalbitGoals/GoalsRun keeps independent per-session copies for the public payload and Work hint, forces stale SWAP responses, and retains private processing. The final revision retries missing initial deliveries on the legacy and ledger paths. I ran S/DalbitGoals/tests/goals_run.luau (47 passed), S/DalbitProfile/tests/profile_api.luau (32 passed), S/DalbitGoals/tests/goal_eligibility.luau and S/DalbitProfile/tests/goal_overlap_probe.luau (passed). The unchanged batch retained 20 reads and 20 section calls with zero sends and zero hints. The changed purchase test still verifies actual gift completion.

For WorkView, goal_eligibility and goal_overlap_probe, I used python3 -B with luau_bundle.bundle_text and each test's header inputs, passing the source to luau on stdin with its relative requires resolved in the test directory. This kept the runs in memory. Direct WorkView without fixtures failed for missing source, and the initial stdin harness needed explicit require bindings and single-return semantics. All three passed with those corrections. No client checks or real network measurements.

### SHOW-01 / VP-01 related same-DJ rollover pass at 2d97ce173

Reviewed S/DalbitMix/MixDecksWatch.luau and tests/fixtures/MixDecksRig.luau. A coincident incoming louder change now settles before scoring and intersects sampled players with surviving owners. Load deduplication, feedback, HYPE and the separate slower path remain intact. Real judge timing produces SMOOTH, with CLEAN and ROUGH variants injected at the same transition. Ran luau on tests/mix_decks.luau (40 passed), mix_line.luau (52 passed), mix_vote_profile.luau and mix_vote_ownership.luau (passed).

I also ran the added transition cases via luau stdin against the 29f52b936 VP-37 ownership fixture and line, loading the new deck rig by relative path. Both modes passed. A supplemental guest lock at renewal produced zero guest JOBs and one host JOB on the successor card. An initial probe that removed the guest immediately still showed the prior card's three JOBs, so I completed the successor turn to inspect its own card. These isolated tests simulate the venue projection. The broader settlement and ballot risks remain outside this fix.

## Brief 90 sky code review

Pass for both scoped changes. No verified regressions. Reviewed on b90d-sky. The worktree was clean at fcddd859e.

### MOTION-12 · 03de76171..0361a034b

In studio/services/ReplicatedStorage/DalbitSkyCar, SkyCarPath.luau and tests/skycar_path.luau change only the path representation, arithmetic used to construct the same horizontal chords, and coverage. No external flight plan points reader surfaced. SkyCarRecovery's points belong to a separate operation. Each plan keeps its own storage. Vertical-only flights still skip sampling. The discarded Bezier Y was overwritten before use. The scalar operations preserve the order of the horizontal terms, lower sample index and clamp.

I compared the old module from git show 03de76171 with the new module in memory using real dependencies. All nine ordered pairs of A, B and P matched exactly on arcs, flats, length and both returns from pose at 2,001 evenly spaced times per pair, including endpoints. All 18,009 comparisons passed. The path suite passed 14/14.

Summon parity passed for open, next bearing, next candidate, attempt 11, blocked, reopened, no fit and outside band. Open used 1 plan and 38 poses, attempt 11 used 11 and 68, fully blocked used 2,736 and 8,208, and no fit used zero of each. The 700,416 blocked intervals remain. Removing 257 point records and 512 temporary vectors per sampled plan implies 2,103,984 fewer vector constructions in this fixture. This is a source-derived count. The 8,208 poses reflect existing short circuiting. The synchronous search and engine queries remain, so MOTION-12 is partial.

### MOTION-49 · 0361a034b..fcddd859e

In studio/services/ServerScriptService/DalbitSkyCar, SkyCarPilotCars.luau types the per-entry cache, SkyCarPilotServer.luau supplies fresh positions, stores the cache and forwards the inverted result to pause. SkyCarPilotPlace.luau keeps the original time order and first rejection. Only the future schedule on the airborne plan is reusable. A fresh search for the first strictly later time preserves exact samples, holds and rewinds. The first partial chord and terminal self-check remain. Plan identity, earlier construction time under rewind, dimensions and margin guard reuse. Dropping an entry releases its cache. Waiting still uses its original path.

tests/skycar_replacement.luau passed including moving and removed blockers, advancing and rewound time, strict boundary, changed inputs and interleaved plans. Two distant cars at glide used 43 poses cold and 1 warm with 86 chord checks both times. Empty used zero poses and checks. Cold lift used 80 poses, descent 2 and endpoint 1. Chord traversal still scales with populated routes. Pilot glue passed 40/40.

### Scope of independent checks

I ran git status -sb, git log, git diff and git diff --check for the two ranges and searched readers with rg. I used python3 -B with studio/gates/luau_bundle.py bundle_text piped through luau stdin in each test directory, with require resolved there. All four focused tests used kit and studio/npc/tests/kit.luau. skycar_summon additionally used SkyCarPilotProbe and SkyCarPilotPlace, skycar_replacement used SkyCarPilotPlace, and skycar_pilot_glue used SkyCarRecovery. This in-memory run avoids writing a test tree. A bare luau invocation without fixtures failed before these bundled runs.

I did not independently rerun a cross-revision cast trace, chord-17 fixture, wide suites, gate or Studio. No live latency, byte savings or incidence measured. No build or geometry changes. Any director-released Play can check outdoor arrival, blocked refusal with feedback and no cooldown, and replacement hold until the blocking car leaves.

## Brief 90 independent review

**PASS** for all three scoped changes against 03de76171. No supported defects. I inspected each clean branch with git status -sb, git diff 03de76171 HEAD and git diff --check 03de76171 HEAD. All three whitespace checks were clean.

### UI-33 at 27275647f

Reviewed studio/player/client/{HudTween,HudTweenLife,TipsyIndicator.client}.luau, studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau and studio/player/tests/hud_tween.luau. Traced Fusion Tween, Observer and ExternalTime lifetimes. Output persists across motion scopes. A newer target or destruction invalidates pending settlement. Reduced motion still selects the direct fade value. Vendor unchanged.

Ran `luau studio/player/tests/hud_tween.luau`. The modeled indicator plus 0, 1 and 10 slots reached 1, 2 and 11 active timers respectively and zero at settlement. Interrupted targets, duplicate targets, destruction and remount passed.

### MOTION-33 at e4bf54358

Reviewed studio/sky/client/{RainPool,StreetRain.client}.luau and studio/sky/tests/rainpool.luau against RainPlan. Uncapped box identity permits reuse. Capped selections are fresh arrays. Glass is reselected separately. Rate updates visit all shown slots and hiding resets rate history.

Ran `luau studio/sky/tests/rainpool.luau` with 8 passed and 0 failed. At height 5 the flat walk at X 0, 8 and 16 modeled 320, 0 and 0 property assignments. The next cell modeled 240 assignments and the height change 150. Mask recovery restored 320. Sparse replay covered storm factors, moving drops, capped reselection and hiding.

### FOOD-10 / VD-24 at 93c449993

Reviewed FoodTablets, TableWatch, Tables and the three tests below under studio/services/ServerScriptService/DalbitFood. Traced all readers of surfaces and setDownKeys including SettingSpots and LedgeSpots. Frozen arrays refresh independently on registration and clear on reset. Ordered dispatch and anchor checks remain intact. In the 73-ledge empty fixture, the two former membership scans imply 5,329 array comparisons versus 146 membership lookups plus 73 inserts for an equal number of existing clears. These are source counts. VD-24's broader tagged anchor and seat refresh remains each pass.

Ran `luau studio/services/ServerScriptService/DalbitFood/tests/{open_tables,set_downs,table_surfaces}.luau` with 22 passed, 6 passed and registration PASS respectively. Cases include duplicate ledges, anchor replacement, stale completion, late seat and reset.

### Limits

Offline code review only. No Studio, broad gates, frame timing or live allocation measurements. No plan, geometry or snapshot changes. Player-visible checks would cover interrupted tipsy fades and Reduce Motion, carry hover and remount, rain across glass and cell boundaries through weather transitions, and stable tablet prompts and clearing after surface replacement.

### DIR-05 / VP-25 / UI-14 at a365acdcf

PASS against 03de76171. Reviewed studio/player/{Updraft.server,client/UpdraftRules,tests/updraft}.luau. The refresh owns one map for its non-yielding pass and distinguishes false from an unknown result. Initial publication and changed-only edge updates keep their order. The next pass discovers removals or replacements. Player guard and stand checks are unchanged.

git diff --check passed. I ran updraft.luau with luau via stdin from studio/player/tests, supplying the in-memory output of python3 ../../gates/kit_source.py and ../../npc/tests/kit.luau as arguments and forwarding require through an stdin function. 35 passed, 0 failed, including one resolution per owner with and without the park. No live root or replication checks.

### SHOW-09 at 232464288

PASS against 03de76171. Reviewed studio/sound/{client/WetSteps,tests/wetsteps}.luau with WeatherSoundRules and the Footsteps caller. Area eligibility precedes roof work. A rainy indoor check resets the individual deadline and an outdoor return tests cover immediately. The missing sky and unpublished area paths still warn once.

git diff --check passed. Ran `luau studio/sound/tests/wetsteps.luau -a "$(cat studio/sound/client/WetSteps.luau)"`. Across two passes for 40 simulated characters, the all-indoor run issued no roof rays, filters, mask calls or clock reads. The half-outdoor run issued 40 of each. Separate state, covered reentry, open reentry and delayed publication passed. No live sound or CPU measurement.
Also ran `luau studio/sound/tests/weathersound.luau` with 16 passed and 0 failed.

## Brief 90 documentation review

Pass for CITY-02 and BUILD-05 at 03de76171..c8aa3c179. No findings in scope. git diff --stat showed only docs/ops/build.md, with 65 additions and 22 deletions. git diff --check passed.

CITY-02. I traced Kit.luau lines 78–85 and 11494–11500 against Build5o.luau lines 95–96, 234–279 and 334–335. Both Gust and Site now use DalbitDistrict for kit naming and live lookup. The street lobby branches to Dalbit only for Gust. The new procedure checks the job folder and waits for done, retains the plan and pages across calls, and separates review from apply. Snapshot.luau lines 436–447 guarantee at least one frozen page. All four district code blocks extracted with git show parsed with Luau loadstring in memory. An initial multiline REPL invocation split the input and failed locally, so I repeated the parser check with escaped single-line strings.

BUILD-05. I traced Build/init.luau lines 325–329 and 512–528 and Systems.luau lines 152–153. An isolated Stair build omits frame placement. The live route now requires the complete unparented Building, motion followed by one frame placement and a reviewed trial. The parented Building_Kit remains confined to whole replacement. SeoulGraft.luau lines 361–367 and 440–452 confirm Building itself receives the swap stamp on moves independently of a Seoul version stamp. The mask follows swaps.

Source and syntax review only. No Studio, construction, wide checks or live swaps. Fresh dependency cloning and broader graft preflight remain separate audit items.
## Brief 90 retained purchase refusal review

Pass for 03de76171..f6551699e, related to ACCOUNT-16. No findings.

Reviewed git diff, git status and git diff --check in b90d-refusal. The tree was clean and the diff check passed. Under studio/services/ReplicatedStorage/DalbitProfile, ProfileMerge.luau:91 checks the retained refusal for a Buy or balance-checked purchase before ordinary claim, history append, debit, unlock or giving. ProfileShop.saved maps that refusal to cancellation and withholds BUY acknowledgement. Versioned payments still finish through Payments.apply before the guard. ACCOUNT-48 recovery and forwarding use different entries without ordinary purchase fields, so their receipt and queue processing stays intact.

I ran luau studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau (23 passed) and the sibling store.luau (32 passed). Lost replies with 999 and 1,000 newer grants, self-eviction, blind purchase, unlock, held gift cancellation, unrelated count and fresh transaction controls passed. For an additional focused interaction check I passed the 98ca53a86 ProfileOwed and tests/profile_owed sources from git show into luau stdin with f6551699e ProfileRules and ProfileMerge, binding dependencies in memory. All 14 passed.

Evidence is offline. This change relies on unique transaction IDs and retained refusal evidence. It cannot recognize a replay after both histories evict the ID. No general replay guarantee, live data, Studio or broad gate checks.

## VP-05 DJ listener eligibility review

Pass for the listener read change against 8a3d76775. No findings. Queue lookup costs remain outside this slice.

Under studio/services/ServerScriptService, DalbitWork/WorkAccess.mayRole still bypasses profile reads for free roles and staff. Other players receive one current DalbitProfile/ProfileApi.workRead. A missing profile still warns and denies. ProfileApiRuntime uses the same state lookup and workFields as read. ProfileRoles.usable keeps saved unlock and shift checks for backed sessions and evaluates passes from the current projection. The empty-ledger fast path reads the same role inputs. WorkAccess.canBook still uses the full read and acceptingWork. Departure can preserve a role while refusing a new booking. DeckSeats and MixVenue keep their independent admission and presence checks. ProfileApi changed only its comment.

I ran git status, git diff and git diff --check plus luau on DalbitWork/tests/workaccess.luau (5 passed), deckseats.luau (19), DalbitProfile/tests/profile_api.luau (32), DalbitMix/tests/mix_line_panel_server.luau (12) and mix_vote_profile.luau (passed). I ran DalbitWork/tests/workview.luau using python3 -B and luau_bundle.bundle_text with the header's Plan, kit and WorkView sources in memory, resolving relative requires from the test directory in luau stdin. All decisions matched separately sampled full reads. For both 1 and 1,000 grant histories, 20 listeners required 20 narrow and zero full reads, with zero idle merges or 10 merges for 10 pending profiles. These are fixture operation counts. No Studio, live timing or wide checks.

Confirmed the reviewed diff matches commit 68f2fad6f.
