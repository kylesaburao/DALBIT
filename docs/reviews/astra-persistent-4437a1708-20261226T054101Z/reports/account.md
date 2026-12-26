# Account review

Start UTC 2026-12-26 05:42:19. Earliest completion UTC 2026-12-26 06:27:19 (+2700s).

Assignment covers profile, economy and work on main at 4437a1708. Offline review in progress.

## Evidence log

- 05:43:25 UTC. Confirmed main at `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78` with no tracked changes and 249 primary paths in the director's inventory. Read role, binding rules, briefs 25/61 decisions, `studio/Workspace.README.lua` §§30, 34, 35 and celebrity contract. Checked `DalbitProfile/Store.luau`, its ports, the MarketplaceService wiring and `DalbitShared/KitStore.luau`. Rejected treating delayed Robux behavior as live commerce. Kit currently supplies no product or pass IDs, and `Store.canPrompt` blocks missing IDs. Looking at session lifetime, payment replay and whether UI and saved outcomes agree. No prior reports opened. The host's startup registry search returned unrelated notes and review metadata alongside my initial brief read. No prior findings are being used.

### ACCOUNT-01 | High | Confirmed | Bug | The MOON shop offers gifts that every saving server rejects

The profile's payment switch and the shop disagree. `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:6,45-46` deliberately requires “`R.settlement == true`” and a positive storage budget. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:123-154` constructs neither field. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:135,170-171,732-736` uses that object and refuses every MOON Gift with `NotReady` when the DataStore exists. A ready profile never clears this refusal. The intentional hold on payments should protect both the action and its availability.

With two ready players, a cosmetic the second lacks and a sufficient balance, open SHOP, GIFT, choose the second player and confirm. `studio/player/client/MoonShopRules.luau:116-125,343` returns “`gift = true`” for priced items. `studio/player/client/MoonItemPaneView.luau:186-195` only dims that button if short. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:210-244` still returns eligible recipients, applying a store gate only to Robux. The flow promised in `studio/Workspace.README.lua:6854-6879` ends in guaranteed failure, with no payment or gift. A session with no store can behave differently. The store fixture `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:90-91` explicitly enables settlement, hiding the real default.

Direction — Expose the server's actual MOON gift availability to both picker and button while respecting the storage and old-writer hold.

Regression — Exercise the production rule constructor and both saving and no-store cases from query to confirmation. Check enabled, disabled and exhausted capacity. Medium complexity across profile view, picker and shop. Treat the payment rollout as an independent decision and keep the Robux policy separate.

### ACCOUNT-02 | Medium | Confirmed | Reliability | A full purchase route table can strand a paid pack

Store receipt handling, latent until IDs and settlement are enabled. `studio/services/ServerScriptService/DalbitProfile/Store.luau:495-515,572-591` tests “`Payments.enabled(d.R)`” and can open a personal pack purchase without checking route capacity. At receipt time `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:83-92,208-225` only records the immutable destination when “`room(out.routes, R)`” holds. Each ID stays in `routes`, even after its receipt lands. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:458-463,530` saves receipts and trims only grants and refusals per `studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau:46-49`. A missing route returns `NotProcessedYet` at `Store.luau:434-445` on every retry for the same budget.

Source reproduction — With one valid pack ID and an enabled budget of one route, buy the pack twice with distinct receipt IDs. The first purchase fills the table. The second may be charged and can never receive MOON at this budget. This violates `docs/prompts/61-monetization.md:131-139`. The current configuration supplies neither the IDs nor the enabled policy. I ran `luau studio/services/ServerScriptService/DalbitProfile/tests/store.luau` (32 passed, 0 failed). Its saturation case at lines 914-931 is about recipient decisions, separate from purchase routes.

Direction — Tie reservation capacity to outstanding receipts and preserve the final receipt's idempotency when reclaiming its route.

Regression — Two purchases at the smallest configured capacity, including an interrupted first gift and a replay. High complexity across order admission and saved receipt migration. Avoid opening a race where a second route can redirect the same receipt.

- 05:45:11 UTC. Traced `ProfileSaves` through leave, flush and retry, `ProfileRules.merge`, `ProfileApiRuntime`, `WorkShifts`, `WorkView` and `WorkAccess`. Confirmed shop policy withheld in production, enabled only by tests. The failed-load retry uses a second pending check, ruling out a stale in-server read overwriting a completed write on that path. Examining early free shifts, the one-second work pass and consumption of saved grants. Remaining slices include goals, job and line lifetimes, client state and celebrity visits.

### ACCOUNT-03 | Medium | Confirmed | Reliability | Clocking in before profile readiness can cost an entire shift's pay

Work and profile maintain different shift records. In `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:212-218,685-702`, “`s and s.ready`” remains false during the initial read and retry. A free role is available then by design in `studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:64-69` and `studio/services/ReplicatedStorage/DalbitWork/WorkLocks.luau:31-35`. In `studio/player/client/WorkHud.client.luau:168-176` an open chip sends ClockIn independently of profile readiness. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:115-128,156-170` books the shift, fires “`ShiftEvent.ClockIn`” once and starts jobs. `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:156-177` warns and returns when the state is missing. No load callback reconciles the booked shift. `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:51-65,83-87` then refuses both job and shift credits with “`Why.Shift`”.

Source reproduction — Delay the initial profile read past a free HOST clock-in, finish loading, complete paid jobs and clock out after a qualifying shift. The player has served guests but gets neither JOB nor SHIFT MOON or rank credit. A fresh clock-in after load works. The independently run `luau` suites `DalbitWork/tests/workaccess.luau` (4), server `DalbitProfile/tests/profile_roles.luau` (9) and replicated `DalbitProfile/tests/roles.luau` (9) pass separately. The access test at lines 96-101 expressly accepts a free role without a profile.

Direction — Give the profile a replayable, ordered shift start and job history through initial loading while keeping free roles accessible.

Regression — Delay load across a start, jobs and a possible clock-out. Assert original duration and exactly one job/shift credit after readiness. Medium complexity, affected by disconnect cleanup, rank and DJ renewal semantics.

### ACCOUNT-04 | Medium | Confirmed | Performance | Work recomputes every player's full profile and the same chip availability each second

`studio/services/ServerScriptService/DalbitWork/Work.server.luau:340-346` calls “`guarded("views", views.pushAll)`” every `W.Tick`. `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:154-267,693` defines 14 chips, one line, and “`Tick = 1`”. `studio/services/ServerScriptService/DalbitWork/WorkView.luau:43-87` builds the work state and JSON for everyone, even off shift with the panel closed. Equality against `seat.sent` saves network traffic after the work. The access read reaches `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:183-219` and `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:425-435,569-574`, copying the entire stored profile, building grant/refusal sets, replaying the ledger, sorting the album and collecting titles for a view that uses only roles and ranks.

Source counts, no time measurement — With P ready players and S active shifts, each unchanged pass does P profile reads and JSON encodes. `studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau:127-155,309-319` additionally scans all S shifts for each non-line chip for each player, up to 13 × P × S iterations. `studio/services/ReplicatedStorage/DalbitWork/WorkViewRules.luau:48-63` copies the 14 chip rows again. Clock-in/out also pushes everyone. This cost persists with zero visible work panels and no outgoing change.

Direction — Share the book's availability snapshot and refresh each player's narrow work projection on relevant changes, preserving time-driven expirations and Ready resends.

Verification — Compare a fixed unchanged and changing pass at several P and S values using counts of profile merges, book traversals, encodes and equivalent outgoing states. Medium complexity. Invalidating on pass, staff, unlock, load, rank, job, booth and seat changes is necessary to avoid stale permissions.

- 05:49:04 UTC. Traced `DalbitGoals/GoalsRun`, `GoalsConfig`, `GoalMatch` and `GoalsSignals` into the Profile and Work grant producers. The direct replicated goals suite passed 31 checks and the server goals_run suite passed 42. The tests inject some events that lack matching runtime producers. Verified PhotoTaken's only runtime references with a repository text search and followed the real FoodHooks gift signal. Investigating deterministic draw and swap cases, role vs chip keys and job verbs. Lost no audit work to a host context refresh, which consumed part of this interval. Line, celebrity, additional job and client flows remain.

### ACCOUNT-05 | High | Confirmed | Bug | TONIGHT can draw two unfinishable NIGHT goals in succession

Progression. `docs/detail-notes/61/strategy.md:369-374` specifies three daily slots paying 20 each, one swap per slot, 20 more for all three and drink gifts counting. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:72-79,150,178-182` offers “TAKE A PHOTO” and “GIFT SOMEONE” as single goals. Only STAR gets an alternative. A runtime search for PhotoTaken found the spelling in `studio/services/ReplicatedStorage/DalbitGoals/GoalsNames.luau:120` and the definition in GoalsConfig, with no producer. Even a normal stat bump would fail `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:901-905` since `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:122-137,307-323` omits the counter. The test at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:187-192` injects both events directly.

Drink delivery fires “`world.giftEvent:Fire`” at `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:274`. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:223-239` and `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:64-69` only translate ProfileApi.purchased to Purchase, with currency Moon or Robux. No subscriber links Food's event to this goal. On current saving servers ACCOUNT-01 closes the shop alternative and no Robux IDs are supplied.

Reproduction by arithmetic from `studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau:76-85` and `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:51-67,98-130,177-206,242-257` — UserId 10033 on UTC day 20813 (2026-12-26) hashes drawNight to 2477770285, index 1 of 5, Photo. Swap hashes to 2253633598, index 3 of the 4 remaining, Gift. Neither action can complete the slot under those conditions, losing up to 40 daily MOON. The replicated goals suite passed 31 and the server goals_run suite 42, without production signals.

Direction — Make draw and swap eligibility depend on working producers and include completed drink gifts in the server's event contract.

Regression — Follow both actions for this seed from actual producer through payout, with settlement disabled, enabled and no store. Medium complexity. Protect against duplicate deliveries and avoid awarding an unverified client claim.

### ACCOUNT-06 | Medium | Confirmed | Bug | FEED A PLAYER never sees a delivered tray

Work and goals. `docs/detail-notes/61/strategy.md:371` expects delivery to a seated player. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:94-107,149,177` accepts only “`K.Team`” for FEED and `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:75-79` admits that goal for anyone with at least one role. On delivery, `studio/services/ServerScriptService/DalbitWork/WorkTeam.luau:68-85` calls “`ctx.api.grantPlay`” for qualifying workers. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:930-933` emits Kind.Play. `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:35-45` has no mapping for it, so `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:318-323` discards the grant. The missing Team producer is explicitly documented at `studio/Workspace.README.lua:9346-9349`.

Source reproduction — Draw FEED, deliver to a player and earn TEAM. The separate TEAM reward can succeed while the daily goal stays at zero. A swap into FEED leaves no escape before reset. `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:566-576` skips testing that case.

Direction — Report a verified delivery with its worker and diner through a distinct goals signal independent of TEAM's bonus eligibility.

Regression — Deliver to a player, an NPC and self, including solo service and TEAM cooldown. Check only the intended worker gains goal credit and unrelated Play grants stay excluded. Medium complexity across Work, Food and Goals.

### ACCOUNT-07 | Medium | Confirmed | Bug | Bartender and DJ unlocks never make their work goals eligible

Goals, Profile and Work. `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:402-403,445-468,506-507` differentiates post and role, e.g. “`name = "HallDj", role = "Dj"`”. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:607-625`, `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:68-78,214-215` and `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:102-106` export distinct usable roster roles. `studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau:78-87` passes them through unchanged. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:168-176,192-193` instead checks GlassBar, UmbraBar, Cart, EclipseBar and HallDj. None is a roster role. `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:69-85,144-153` filters out MIX 6 DRINKS, PLAY 3 TRACKS and PLAY A GOOD SET for all players, including staff.

There is a second mismatch on that same DJ path. `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:76-78` creates “`{ kind = rules.Names.Kind.Set, delta = 1 }`” with no role. `studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau:53-55,68-75` rejects it even if the goal was drawn. The client actually needs chip IDs at `studio/player/client/WorkGoal.luau:37-55`.

Source reproduction — Unlock Bartender and Dj and generate the next period. The corresponding opportunities in `docs/detail-notes/61/strategy.md:371,374` are absent for every seed. With all cards, no close rank and Chef locked, the remaining weekly pool has only four goals, losing 40 potential MOON. `studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau:598-614` supplies HallDj directly. `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:637-642` checks Set's shape without applying it.

Direction — Distinguish role eligibility from work chip display and make the rated-set criteria match the verified server signal.

Regression — Use the actual roster and pass or MOON unlock outputs, then count real bar, track and rated-set payloads and check HUD targeting. Medium complexity. Preserve the distinction between a DJ unlock and the correct station for the set.

### ACCOUNT-08 | Medium | Confirmed | Bug | A player's first promotion does not qualify for the weekly rank goal

Progression. `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:86-93` starts at NEW and promotes at 5, 15 and 30. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau:58-65` gives a three-shift host “`rank = steps[at].Name`” (NEW), nextAt 5. `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:108,111-113,191` hardcodes an incomplete ladder starting at CREW. `studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau:55-67` fails its name lookup and suppresses that candidate. `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:90-91` therefore rejects RANK despite the next promotion being within three shifts.

Reproduction — Start a week with only two to four shifts in one role and zero in the others. No draw can offer REACH A NEW RANK at the first applicable threshold. The nearest-rank test at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:544-558` calls two and three shifts CREW and expects SENIOR at five, which cannot occur under Kit. The later CREW and SENIOR transitions can work.

Direction — Take the next rank directly from Profile's authoritative ladder.

Regression — Feed the real ranks.read result to GoalsContext at 1, 2, 4, 5, 12, 27 and 30 shifts, with competing roles. Low complexity. Keep the top rank ineligible and existing saved weeks stable.

### ACCOUNT-09 | Medium | Confirmed | Bug | Work goals count unrelated jobs performed in the same role

The goals in `studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau:158-176` and `docs/detail-notes/61/strategy.md:371` describe particular actions. A host can finish SEAT 4 PARTIES by greeting four groups without assigning a table. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:354-362` calls “`ctx.done(p.player, Verb.Greet)`”, separate from the assignment in `studio/services/ServerScriptService/DalbitWork/WorkRequests.luau:88`. Similarly three pairs of TAKE and RETURN satisfy TAKE 6 COATS at `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:455-475`. A PASS worker can MATCH without CALL, since the paid job finishes at JobPress:473-475 and the optional bell at 495-510 never awards a job.

`studio/services/ServerScriptService/DalbitWork/Work.server.luau:109-114` drops the verb in favor of its stat. `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:275-280` even maps Greet and Seat to the same guestsSeated. `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:170-173`, `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:66-77` and `studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau:56-66` export the role alone to Goals. `studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau:46-54` makes every Job worth one and `studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau:46-75` can only filter on the role. The actual server test at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:574-576` likewise fabricates role-only grants.

Direction — Match the actual verified action, retaining general job pay independently from the named goal and deduplicating CALL per tray.

Regression — Run the negative cases above next to successful actions and check both goal payout and SHIFT qualification. Medium complexity. Keep verbs separate from aggregate profile counters and station IDs.

- 05:51:54 UTC. Compared Goals field names against KitNpc, KitProfile and the ProfileApi view. Ruled out a missing perfectDishes producer, since Line and Tableside both provide it. Order also has an actual producer despite the older workspace note. Followed front, cooking, lift and carry actions through JobPress, Jobs, JobOffers, Kitchen and Service. Ran the existing jobpress suite with JobPress and Jobs as Luau command arguments (19 passed). Its cancellation case steps the jobs before the next press, leaving the opposite ordering unchecked. Checking that ordering, shift switch failures, meal persistence and UTC rollover. Remaining areas include Line, celebrity, displays, effects and Work UI.

### ACCOUNT-10 | Medium | Confirmed | Reliability | A cancelled kitchen job can still pay before the next Work pass

Job ownership. Closing a meal cancels tickets in `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:234-238`. `studio/npc/Kitchen.luau:255-261,598-607` and `studio/npc/Service.luau:169-175,249-255` remove both ticket and job and explicitly refuse to finish a dropped job. `studio/services/ServerScriptService/DalbitWork/Jobs.luau:149-155,332-334` checks job loss in stepPlayer but routes requests directly into JobPress between steps. The pass runs once per second at `studio/services/ServerScriptService/DalbitWork/Work.server.luau:340-346`.

Source reproduction — Take a RUN job, have the diner end the meal, then press at the lift before the next pass. `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:119-149` still passes “`job = p.job`” even if ticket is nil. `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:409-414,514-522` still creates the second offer. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:129-140,188-192` checks membership only for Service.finish and unconditionally calls “`env.ctx.done(p.player, verb)`”. JOB MOON, job count and idle reset occur although the lift received nothing. A final COOK step has a similar stale window. The existing cancel case `studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau:669-680` runs step before testing cancellation and passed.

Direction — Revalidate current job ownership and queue membership before any irreversible final press, line grade or reward.

Regression — Cancel the order between take and final press, with the Work tick both before and after that press. Verify release without time, grade or pay credit. Medium complexity. Preserve the ordering of tray and team bookkeeping for real jobs.

### ACCOUNT-11 | Medium | Confirmed | Bug | A shift switch can drop the current role without awarding the selected one

Work UI and server. `studio/player/client/WorkView.luau:346-365` labels choosing a different open role as “`TAP.Switch`”. `studio/player/client/WorkHud.client.luau:168-176` sends ClockOut followed by ClockIn. They enter the ordinary queue at `studio/player/client/WorkState.luau:76,165` and `studio/player/client/MoonRequests.luau:28-54` with a 0.25s gap via `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:591-594` and `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:57`.

Source reproduction — Two workers compete for the single open HOST position. The first chooses Switch while working on a job. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:226-243` immediately ends their shift, releases their job and returns the old NPC. If the second gets HOST in the gap, lines 156-158 discard the first player's request. The old job, seniority toward this shift's minimum time and reserved seat are gone. A house refusal at lines 159-162 has the same outcome even with no competing tap. No explicit decision to abandon the old job if the new one fails was requested.

Direction — Resolve the switch on the server as one operation, retaining the old assignment on refusal.

Regression — Compete for the last place, force an NPC refusal and check valid switches. Verify one ordered clock-out/in on success and no job loss or reset on failure. Medium complexity across LifeClock, Work, profile pay and deck voting. Preserve joining the DJ queue without relinquishing a shift.

### ACCOUNT-12 | Low | Confirmed | Bug | Joining the DJ queue can leave every WORK chip unresponsive

`studio/player/client/WorkHud.client.luau:35-36,162-177` stores “`chosen = view`” and ignores every chip while “`chosen == view`”. `studio/player/client/WorkState.luau:89-97,161-166` only replaces that object on a new Work payload. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:148-155` routes a DJ join straight to the line. `studio/services/ServerScriptService/DalbitMix/Mix.server.luau:388-392` joins via the independent Mix publisher. `studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau:149-152,309-319` still says Line for that chip, and `studio/services/ServerScriptService/DalbitWork/WorkView.luau:72-81` emits only changed JSON.

Source reproduction — With another DJ playing, no shift of your own, DJ unlocked and a quiet shift book, join the line in WORK, then choose an open floor job while waiting. The panel remains open and the latter tap sends nothing until a different Work state arrives or the player closes and reopens it. This undermines the intended ability to work while queued.

Direction — Acknowledge the chosen action or release its temporary guard on a bounded outcome independent of a changed snapshot.

Regression — Join an occupied queue then select another chip, repeat for a refused join, and check duplicate taps still send once. Low complexity. Avoid making every unchanged one-second snapshot a network update.

### ACCOUNT-13 | Medium | Confirmed | Reliability | Server-side shift booking lacks the time clock prerequisite

`docs/detail-notes/6c-design.md:15-25` and `studio/Workspace.README.lua:9360-9373` locate entry at one of two time clocks. `studio/services/ServerScriptService/DalbitWork/WorkClocks.luau:84-90` configures the prompt's reach. Only its handler in `studio/services/ServerScriptService/DalbitWork/Work.server.luau:320-328` opens the seat's panel. The request path in `studio/services/ServerScriptService/DalbitWork/WorkRequests.luau:94-123` validates argument shape and rate but never checks that state. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:143-170` checks role and capacity, then books. It passes the current root into WorkRules for idle tracking, without validating a clock interaction.

Source verification — In a server-side harness, a player with a closed panel, no clock interaction and an open free chip meets all booking checks. This can remove an NPC and occupy a limited role away from the designated entry points. Paid role verification remains in place. Other job verbs have their own reach checks.

Direction — Require a current server-authorized clock session for ordinary booking, preserving the separate DJ seat and line paths.

Regression — Cover closed, expired, remote, legitimate open and switching sessions, plus the independent DJ entry. Low to medium complexity. Account for normal movement and request queue latency.

### ACCOUNT-14 | Medium | Confirmed | Bug | The GOALS tab and work pill can show expired goals after UTC rollover

`docs/detail-notes/61/strategy.md:369-374` specifies 00:00 UTC daily and Monday resets. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:222-263` subscribes to gameplay, profile load and requests, with no period change callback. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:238-244,275-282,354-380` returns “`return entry`” on an already loaded entry with nil input. A later counted signal or expired SWAP refreshes it. `studio/services/ServerScriptService/DalbitGoals/GoalsRequests.luau:35-39,57-65` only admits Swap and Hide. Opening the tab in `studio/player/client/MoonGoalsTab.luau:327-380` reads the last publication.

Source reproduction — Finish all goals on Sunday and stay in one area through Monday midnight. Reopen GOALS without another qualifying event. Old DONE rows with no swaps and the old work attribute persist. The first new action advances the unseen new goals. Even after refresh within a week, an unfinished VISIT 4 VENUES IN ONE NIGHT row can show yesterday's 3/4. `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:156-174,296-305` retains the week and displays entry.have unchanged. `studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau:82-104` clears perDay state only on the next matching venue, making that apparent fourth visit show 1/4.

Direction — Refresh active draws and any unfinished per-day rows on the UTC boundary, using the same period logic when loading after the boundary.

Regression — With a fake clock and quiet player cross midnight midweek and on Monday, including a stale swap and an already completed venue goal. Medium complexity. Avoid paying previously completed entries twice or letting replay of buffered events run against the wrong day.

### ACCOUNT-15 | Medium | Confirmed | Performance | Unrelated progress events resend the entire goals view and invalidate SWAP reviews

`studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:124-138,238-282,318-328` reads Profile, reevaluates milestones and “`save(player, entry)`” for each mapped grant, even when a completed or unrelated goal cannot change. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:956-964` validates the section and computes another merged view to return “same” on equality. `studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau:39-60,74-89` traverses nested tables. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:128-146` ignores that result and unconditionally sends a full payload and both Work attributes.

For E irrelevant JOB or Enter grants, after loading and with progress unchanged, this means E additional profile reads, E section comparisons with a second merged view, E full sends and 2E attribute writes. View construction scales with section size and each profile merge with the player's ledger and saved data. Counts from source only, no runtime timing. This is observable. `studio/player/client/GoalsStore.luau:47-53` replaces the snapshot and fires changed on every publication. `studio/player/client/MoonGoalsTab.luau:342-353` and `studio/player/client/GoalsSheet.luau:14-18` reject a SWAP confirmation on snapshot identity change. Walk into an unrelated venue while reviewing a swap after VISIT is complete and FIRST NIGHT finished. The identical new rows can still cancel that confirmation.

Direction — Track actual goal and projection changes, retaining first load, stale request recovery and period refresh delivery.

Measurement — Compare profile merges, encodes or remote payload bytes and client rebuilds for a fixed sequence of 100 irrelevant and 100 mixed events. Assert real changes still invalidate stale offers. Medium complexity. Saved-only deduplication, flight rewards and player-visible changes need separate handling.

- 05:54:55 UTC. Verified the release-order race against `FoodMeals.close`, `Kitchen.drop` and `Service.dropTicket`, and compared WorkHud's guard with the DJ queue publisher. Traced period changes, per-day rows, goals serialization and profile signals through both GOALS client paths. The profile's shape check protects against cyclic/nonnumeric arrays but cannot validate goal fields. Rejected a suspected Street box infinity issue after checking Kit.world does no rotation there. Examining stale account writes, incomplete records, pay and entitlement changes. Line, celebrity and visual lifetimes remain.

### ACCOUNT-16 | High | Strong evidence | Reliability | A rejected role purchase can still leave the role permanently usable

Profile and Work. `docs/prompts/61-monetization.md:36-39,113-119,174-176` requires a paid unlock for skilled work except for STAFF and grandfathered shifts. `studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau:58-69,74-90` creates a priced entry and admits the role for a recorded unlock or any saved shift. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:484-495,569-574` merges that entry into the current view before the authoritative save. The normal delay is eight seconds at `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:28`. `studio/services/ServerScriptService/DalbitWork/WorkAccess.luau:64-87` reads this optimistic role list.

Source reproduction — A second server loads before the first server's spending lands. In the newer session confirm an unlock and take an available bartender shift as soon as the panel offers it. The later UpdateAsync sees a balance too low and refuses the unlock, precisely the case covered at `studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau:211-224`. But `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:261-276` checks presence and idle, never loss of authorization. `studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:83-108` awards the shift for duration and jobs. That makes “`(held.shifts[role] or 0) > 0`” true forever without the purchase landing. Different sessions racing is a source-derived scenario, not a measured occurrence. Ordinary free shifts and existing valid owners need no change.

Direction — Separate a pending paid entitlement from authority to book or bank its first skilled shift.

Regression — Interleave two profile saves like the existing refused-unlock test, opening Work before the delayed save. Check admission, current shifts and a rejoin after rejection, plus accepted and grandfathered controls. Medium to high complexity across profile settlement, lock UI and shift lifecycle.

### ACCOUNT-17 | High | Confirmed | Reliability | A late save from an older session can undo newer saved goal progress

The account ledger merges counters, but `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:86-90` does “`out.sections[name] = ProfileSections.copy(data)`” for each section. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:493-497,954-964` and `studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau:247-273` preserve only purchase acknowledgements across competing goals writes. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:128-137,162-203,275-282` saves the entire section including unrelated slots, weekly progress, first steps and flight flags. `studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau:172-195` serializes writes per in-memory state, not across servers.

Source reproduction — Sessions A and B both read the same unswapped, unfinished week during a fast reconnect. The old server is still flushing. B saves one completed goal and a swap. A's delayed update merges an earlier full section in which only a different row advanced. The two entry IDs differ, so A overwrites B's completion and spent swap, even though the earlier MOON grant remains. Rejoining shows the reverted rows. Reverse the save order to lose A's progress instead. If the snapshot spans midnight it can also replace the new day. This failure follows directly from the stated replacement semantics and is independent of purchase settlement availability.

Direction — Give Goals an explicit concurrent-write policy for monotonic lifetime and period progress and competing draws or swaps.

Regression — Replay two independent saved sections on the same base in both orders, with a reused and a new day. Assert earned flags survive, one swap is spent, grants remain idempotent and different draw IDs never inherit another row's progress. High complexity. Preserve other section owners' replacement contracts.

### ACCOUNT-18 | Medium | Confirmed | Reliability | A completed policy lookup can restore an earlier session's permission after leave

`studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau:2-11,44-70` requires unknown gift policy to be off and removal on leave. `load` yields for policyOf, then writes “`gift[userId] = info[keys.Gift] == true`” and buy without checking which join is current. Failure logs “gifting off, buying on” and returns without clearing those maps. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:475-479,706-710,979-982` starts that yielding request asynchronously and `studio/services/ServerScriptService/DalbitProfile/Store.luau:625-631` only calls forget at leave.

Source reproduction — Start a lookup, remove the player before it resolves, then return an affirmative answer. The user remains in the cache. A quick return and a failed lookup leave mayGift true from the former session. An older answer can also overwrite a newer explicit denial. Store:483-490,503-509,534-541 trusts the cache in both gate checks. The lifetime bug already affects the cache and projected policy. Actual Robux gift transactions are disabled by current product configuration.

Direction — Associate policy loads with the live join and reject stale completions, restoring documented defaults on unknown policy.

Regression — Yield the old and new lookups independently, remove the player, finish in both orders and fail the later one. Assert both endpoints require current affirmative gift policy and removed entries stay gone. Low to medium complexity. Keep the specified buying default separate.

### ACCOUNT-19 | Medium | Confirmed | Reliability | A pending pass refresh can erase a freshly confirmed purchase

Store entitlement, latent until IDs are provided. `studio/services/ServerScriptService/DalbitProfile/Store.luau:598-603,625-627` treats a successful purchase as proof because the ownership API can lag. `studio/services/ServerScriptService/DalbitProfile/StorePasses.luau:75-95,99-106` accepts “`owned ~= nil`” after a yield and compares against the latest live view. That proves the profile exists but says nothing about the ordering of the observed pass value. A batch can also wait on several subsequent lookups before publishing.

Source reproduction — Start join's ownership read for an unowned pass, let markHeld record a confirmed purchase, then finish the earlier read with false. The mismatch adds false to the batch, and `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:95-99` removes the just-bought pass. There is no further automatic pass refresh that session. A player can temporarily lose paid features and get the wrong multiplier.

Direction — Order observations by session and per-pass purchase generation, rejecting results from requests older than a confirmed purchase.

Regression — Delay an existing fake read across a pass confirmation, including a multi-key refresh and a leave/rejoin, then verify a later genuine loss can still be reconciled. Medium complexity. Preserve explicit pass confirmation and unknown-result semantics.

### ACCOUNT-20 | Medium | Confirmed | Bug | Revoking VIP leaves previously saved VIP cosmetics and title visible

Profile and public appearance. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:366-379,972-988` allows VIP items only while the pass is held. Equip “`title_vip`” or “`gold_moon_cup`” from `studio/build/Catalogue.luau:1677-1683,1931`, save, then reload with an empty equip ledger. A successful loss check at `studio/services/ServerScriptService/DalbitProfile/StorePasses.luau:81-94` removes Vip via `studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau:95-99`. ProfileRules:237,425-426,523-529 copies stored equipment and validates only new ledger equips. The old slot remains even though equipping it now fails.

`studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:206-208,236-252` and `studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau:102-117,154-161` use the stored title or flair directly. `studio/services/ServerScriptService/DalbitProfile/ProfileView.luau:50-53` reports the same stale equip to the client. This requires an existing VIP grant or prior populated account, with pass IDs currently absent.

Direction — Filter every projected stored slot against current ownership, slot identity and pass eligibility, keeping STAFF-only projection transient.

Regression — Save a VIP title and cup, reload and revoke the pass. Check the public title, place setting, client equip list and re-equip rejection together, with an owned item and STAFF as controls. Low to medium complexity. Distinguish a failed entitlement lookup from confirmed loss.

### ACCOUNT-21 | Medium | Confirmed | Reliability | A structurally valid but incomplete saved goals section breaks every progress event

`studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau:39-60,91-99` checks JSON shape. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:84-98,162-203` checks version and only the outer tonight, week and milestones tables before “`return raw :: State`”. A v1 record with empty milestones passes both checks. `studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau:156-174` refreshes expired draws but keeps existing milestones. `studio/services/ReplicatedStorage/DalbitGoals/MilestoneRules.luau:28-34` then calls “`math.max(state.nights, nightsOut)`” with nil. In GoalsRun:272-282 the broken entry is cached before this point, so each later signal repeats the error.

Source reproduction — Load a JSON-safe section with valid dates and draws, deleting only milestones.nights, or keeping a removed goal ID that reaches GoalRules:260-264,296-302. `studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau:44-60` isolates the error to the handler. The account keeps playing without new goals or a usable view. This requires a malformed or partly migrated save, not a normal current write.

Direction — Decode each owned record to a complete shape before caching, preserving paid state and valid unaffected fields.

Regression — Exercise missing milestone counters, bad nested entries, retired IDs and incompatible versions through load and a subsequent event. Medium complexity. Avoid replacing unknown newer formats or resetting lifetime reward claims.

### ACCOUNT-22 | Low | Confirmed | Quality | The migration loop lets a malformed version control unbounded work during account loading

`studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:215-232` promises defaults for malformed fields but accepts any number for “`for step = v, R.version - 1 do`”. There is only one migration at `studio/services/ReplicatedStorage/DalbitProfile/ProfileUpgrades.luau:83-85` and the current version is 2 at `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:24-25`. A stored negative billion forces over one billion empty lookups. A fractional value like 0.5 skips the actual migration at 1 and then ProfileRules:266 marks the result current. `studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau:29-36` protects only the read, with decode occurring later at `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:661-663`, before setting readiness. This is a corrupted-data risk. No normal writer of a negative version was found.

Direction — Bound schema dispatch to supported integer versions, with an explicit policy for malformed or newer values.

Regression — Check operation counts and retained data with missing, fractional, negative, future and valid v1 values. Avoid deliberately executing an unbounded loop. Low complexity. Retain the idempotent v1 item conversion.

- 05:57:17 UTC. Completed first pass of goals and its assigned modules, traced competing section updates and rejected unlocks through the Work book and the profile's shift history. Verified the VIP title branch against the actual catalogue. Started Moments, including owed recovery, current queue size, daily FreeMoment and free vs paid retry behavior. Will compare queue projection cost, moment delivery guarantees and listener ownership, then Line, Work gear, celebrity and displays. The following snapshot names all 249 paths. Deeper work will append revised depths.

## Coverage at 05:57:17 UTC

Current totals are 65 deep, 25 sampled and 159 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
M studio/player/client/WorkCard.luau
M studio/player/client/WorkClientNames.luau
D studio/player/client/WorkGoal.luau
M studio/player/client/WorkHoldPress.luau
D studio/player/client/WorkHud.client.luau
M studio/player/client/WorkHud.meta.json
S studio/player/client/WorkPages.luau
M studio/player/client/WorkPills.luau
S studio/player/client/WorkPrompts.luau
M studio/player/client/WorkSheet.luau
D studio/player/client/WorkState.luau
M studio/player/client/WorkSummary.luau
S studio/player/client/WorkSurface.luau
M studio/player/client/WorkTools.luau
M studio/player/client/WorkToolsAim.luau
M studio/player/client/WorkToolsMark.luau
M studio/player/client/WorkToolsPress.luau
M studio/player/client/WorkToolsRules.luau
M studio/player/client/WorkToolsStart.client.luau
M studio/player/client/WorkToolsStart.meta.json
M studio/player/client/WorkToolsWord.luau
M studio/player/client/WorkUi.luau
S studio/player/client/WorkView.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CardHold.meta.json
M studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau
M studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau
M studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau
M studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.meta.json
M studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau
M studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau
M studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau
D studio/services/ReplicatedStorage/DalbitGoals/FirstNightRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/FlightRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalsNames.luau
D studio/services/ReplicatedStorage/DalbitGoals/MilestoneRules.luau
S studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau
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
D studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.meta.json
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.meta.json
M studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshNames.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau
M studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileUpgrades.luau
M studio/services/ReplicatedStorage/DalbitProfile/StoreRules.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/fx.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/grant_memory.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_rules.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_earn.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau
M studio/services/ReplicatedStorage/DalbitProfile/tests/store_rules.luau
M studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau
M studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau
S studio/services/ReplicatedStorage/DalbitWork/JobRules.luau
M studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkArgs.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearNames.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkGearRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkLocks.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkNames.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPiping.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau
M studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkViewRules.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/WorkKit.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/args.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/front.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/locks.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/work.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau
M studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau
M studio/services/ServerScriptService/DalbitCeleb/Celeb.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebGrip.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebLookData.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebPass.meta.json
M studio/services/ServerScriptService/DalbitCeleb/CelebPass.server.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebPortraits.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau
M studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/card.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/chef.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/data.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/grip.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/held.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/rules.luau
M studio/services/ServerScriptService/DalbitCeleb/tests/run.sh
M studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
M studio/services/ServerScriptService/DalbitGoals/Goals.meta.json
D studio/services/ServerScriptService/DalbitGoals/Goals.server.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsRequests.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsText.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsTypes.luau
S studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
M studio/services/ServerScriptService/DalbitLine/Line.meta.json
M studio/services/ServerScriptService/DalbitLine/Line.server.luau
M studio/services/ServerScriptService/DalbitLine/LineRushLight.luau
M studio/services/ServerScriptService/DalbitLine/LineServerConfig.luau
M studio/services/ServerScriptService/DalbitLine/LineSession.luau
M studio/services/ServerScriptService/DalbitLine/tests/line_session.luau
M studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau
M studio/services/ServerScriptService/DalbitProfile/Displays.meta.json
M studio/services/ServerScriptService/DalbitProfile/Displays.server.luau
D studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau
D studio/services/ServerScriptService/DalbitProfile/MomentRules.luau
D studio/services/ServerScriptService/DalbitProfile/Moments.luau
D studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau
M studio/services/ServerScriptService/DalbitProfile/Profile.meta.json
D studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLeave.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileState.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileView.luau
M studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau
D studio/services/ServerScriptService/DalbitProfile/Store.luau
D studio/services/ServerScriptService/DalbitProfile/StorePasses.luau
D studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau
D studio/services/ServerScriptService/DalbitProfile/StoreSaves.luau
D studio/services/ServerScriptService/DalbitProfile/StoreTypes.luau
M studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
M studio/services/ServerScriptService/DalbitProfile/tests/moments.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_hooks.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_roles.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau
M studio/services/ServerScriptService/DalbitProfile/tests/profile_view.luau
S studio/services/ServerScriptService/DalbitProfile/tests/store.luau
S studio/services/ServerScriptService/DalbitWork/DeckHooks.luau
D studio/services/ServerScriptService/DalbitWork/DeckSeats.luau
M studio/services/ServerScriptService/DalbitWork/Decks.luau
M studio/services/ServerScriptService/DalbitWork/FrontBooths.luau
M studio/services/ServerScriptService/DalbitWork/FrontCoats.luau
S studio/services/ServerScriptService/DalbitWork/FrontJobs.luau
S studio/services/ServerScriptService/DalbitWork/FrontSeams.luau
D studio/services/ServerScriptService/DalbitWork/JobOffers.luau
D studio/services/ServerScriptService/DalbitWork/JobPress.luau
M studio/services/ServerScriptService/DalbitWork/JobStations.luau
M studio/services/ServerScriptService/DalbitWork/JobTypes.luau
D studio/services/ServerScriptService/DalbitWork/Jobs.luau
M studio/services/ServerScriptService/DalbitWork/LineHooks.luau
M studio/services/ServerScriptService/DalbitWork/LinePress.luau
M studio/services/ServerScriptService/DalbitWork/PlayerBody.luau
M studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau
M studio/services/ServerScriptService/DalbitWork/TablesidePress.luau
M studio/services/ServerScriptService/DalbitWork/TablesideRules.luau
M studio/services/ServerScriptService/DalbitWork/Uniform.luau
M studio/services/ServerScriptService/DalbitWork/UniformJacket.luau
M studio/services/ServerScriptService/DalbitWork/Work.meta.json
D studio/services/ServerScriptService/DalbitWork/Work.server.luau
D studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
D studio/services/ServerScriptService/DalbitWork/WorkClocks.luau
M studio/services/ServerScriptService/DalbitWork/WorkGear.luau
M studio/services/ServerScriptService/DalbitWork/WorkGearPlan.luau
M studio/services/ServerScriptService/DalbitWork/WorkHost.luau
M studio/services/ServerScriptService/DalbitWork/WorkPaths.luau
M studio/services/ServerScriptService/DalbitWork/WorkProps.luau
M studio/services/ServerScriptService/DalbitWork/WorkPropsCues.luau
M studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau
M studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau
D studio/services/ServerScriptService/DalbitWork/WorkRequests.luau
D studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
M studio/services/ServerScriptService/DalbitWork/WorkState.luau
D studio/services/ServerScriptService/DalbitWork/WorkTeam.luau
D studio/services/ServerScriptService/DalbitWork/WorkView.luau
M studio/services/ServerScriptService/DalbitWork/WorkWatch.luau
M studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
S studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau
M studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau
M studio/services/ServerScriptService/DalbitWork/tests/tableside.luau
M studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau
S studio/services/ServerScriptService/DalbitWork/tests/workaccess.luau
M studio/services/ServerScriptService/DalbitWork/tests/workgearplan.luau
```

### ACCOUNT-23 | Medium | Confirmed | Performance | One completed goal can send the same full account state three times

Profile publication, separate from the unchanged goals view in ACCOUNT-15. For an ordinary successful JOB that completes just one TONIGHT row, `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:588-603` first synchronously calls “`api.landed(player, e)`”. `studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau:44-59` invokes the subscriber immediately. `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:128-145,275-282` pays a fixed reward then writes the changed section. Each re-enters grant through `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:119-133,171-180`. `studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau:77-86` silences the Section signal, but the grant still calls changed. The original JOB calls it a third time when control returns.

Profile.server:237-255,279-302,350-354 coalesces scheduled saves but performs three full profile projections, public appearance applications, JSON encodes and client State sends. The first already sees both JOB and fixed MOON. The private section does not appear in `studio/services/ServerScriptService/DalbitProfile/ProfileView.luau:44-81`. On an established profile there need be no visible difference in the three payloads. For R earned rows on one grant this path alone sends R + 2 times, each scaling with account history, catalogue, owned slots and album. Static counts, no latency measurement.

Direction — Coalesce nested changes for one player into a final profile publication while preserving individual grants, toast order and prompt feedback.

Measurement — Count view merges, JSON bytes, State events and client redraws for no-goal, single-row and all-bonus completions. Compare visible outcomes and save scheduling. Medium complexity. A thrown subscriber, departure or a nested grant for another player must not suppress a needed publish.

### ACCOUNT-24 | Medium | Confirmed | Quality | Replacing a watched profile event leaves the old producer subscribed

`studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau:2-8,25-57` promises replacement at any path component. Its onFound gets no lifetime handle. On removal it only disconnects its own ancestry connection and calls “`step(parent, i)`” again. Downstream watchers and callbacks remain in the server scope. `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:114-118,185-192` binds a perfect-piece counter and `studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau:194-203` a paid Job handler in that same scope. `studio/services/ReplicatedStorage/DalbitShared/Scope.luau:27-29,64-69` retains registered objects until clean. The profile's server scope at `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:175-177,947-1000` outlives individual producers.

Source reproduction — Detach a live folder containing the Perfect event without destroying it, then restore it at the same path. The leaf subscription remains during detachment. The parent watcher finds the existing child again and attaches a second handler. A single perfect piece can now count twice. Repeating that reparent adds one subscription each time. Destruction of the entire old event can end its active connection, but retained scope entries still accumulate. This is a hot replacement and ownership issue, not evidence of frequent live replacement.

Direction — Scope each watched branch and its leaf subscription to that branch's actual lifetime.

Regression — Remove and restore the leaf and an intermediate folder, then fire once. Assert exactly one update, no detached updates, bounded scope size and safe shutdown. Medium complexity. Retain late discovery for missing initial producers.

### ACCOUNT-25 | Medium | Confirmed | Reliability | A paid moment can run on two servers during a normal server change

Latent before store IDs are supplied. `docs/prompts/61-monetization.md:93-94,221-224` allows the queue to exceed five after a charge and requires recovery if a server dies. `studio/services/ServerScriptService/DalbitProfile/Store.luau:450-460` records “`owed = { kind = product.key, purchaseId = pid }`”. `studio/services/ServerScriptService/DalbitProfile/Moments.luau:80-92,175-199` clears that record only after the effect finishes. `studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau:38-57` deduplicates by a table local to one queue. `studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau:121-124,155-160` requeues the same record on any authoritative profile load.

Source reproduction — A player buys a drone show queued behind another show, then moves to server B while A remains up. A keeps the paid entry by design. B reads the same outstanding purchase and starts it. Even if B clears the saved debt, A never revalidates its queued entry before starting. Both can display and announce the paid show. A failed asynchronous momentDone after actual display has the same replay risk on another server. The existing moments suite passed 15 checks. `studio/services/ServerScriptService/DalbitProfile/tests/moments.luau:272-286` reuses a single queue for deduplication.

Direction — Give each pending paid performance a recoverable server claim tied to its purchase before display.

Regression — Exercise two queues over one saved obligation, including active ownership, a dead owner, missed completion and rejoin. High complexity. Preserve recovery without promising atomicity between a visual effect and a DataStore update.

### ACCOUNT-26 | Low | Confirmed | Performance | ORDER RUSH allocates and orders the whole ticket rail just to count it

`studio/services/ServerScriptService/DalbitLine/Line.server.luau:116-130` polls once per `studio/services/ServerScriptService/DalbitLine/LineServerConfig.luau:6` second. `studio/services/ReplicatedStorage/DalbitLine/LineRush.luau:17-32` uses “`#deps.rail(kitchen)`” only. Its dependency `studio/npc/Kitchen.luau:617-637` traverses all T kitchen tickets, copies R matching tickets into an array and sorts them by working state, priority and ID. The light and one chime depend solely on reaching six or dropping to three per `studio/services/ReplicatedStorage/DalbitLine/LineConfig.luau:89-90`.

Counts from source — Every active kitchen, including with no cook using the interface, incurs T inspections and an unnecessary R-element allocation and sort, roughly R log R comparisons per second. ORDER RUSH needs neither the order nor precise counts above threshold. This is small when quiet. No measured frame-time claim.

Direction — Share Kitchen's rail membership predicate with a count or bounded threshold read, keeping sorted output for display consumers.

Measurement — Compare scan lengths, allocations and time across matched and non-kitchen lanes and bursts, checking 3, 4, 5 and 6 tickets and exactly one rising chime. Low complexity. Do not conflate all Kitchen.counts with the rail's lane and state filter.

### ACCOUNT-27 | Medium | Confirmed | Reliability | Missing station parts are cached as missing even after the building appears

`studio/services/ServerScriptService/DalbitWork/JobStations.luau:60-98` caches an empty result if Building is absent. “`if found == nil then scan()`” is now false and the other refresh requires a previously found part to be removed. On a partial first scan or a lookup in the middle of replacing the building, a key that was absent stays nil. `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:119-137` then has no position from which to offer a rail or cook step. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:446-465,495-502` explicitly rejects MATCH and CALL with no rail.

Source reproduction — Resolve Rail while Building is absent or a station before insertion, restore the missing instance, then request that same key repeatedly. No lookup rescans with nil p. The caches are independent at `studio/services/ServerScriptService/DalbitWork/Jobs.luau:93`, `studio/services/ServerScriptService/DalbitWork/WorkProps.luau:383` and `studio/services/ServerScriptService/DalbitLine/Line.server.luau:51`, so visible props, light and accepted offers can disagree for the rest of the session. A complete static building at first use avoids the trigger.

Direction — Invalidate incomplete station indexes on building or station availability and share the immutable part lookup among readers.

Regression — Resolve before, during and after replacement including a single missing station. Compare results in all three consumers and count full Building scans to avoid scanning on every miss. Medium complexity. Retain nearest-station selection.

- 06:00:02 UTC. Checked replacement lifetime in ProfileWatch, the two stages of meal and perfect-piece signals, and the Moments queue against the explicit exception for paid entries beyond five. Ran existing LineHud, LineRules, LineSteps, LineSession and Work LineHooks suites directly with Luau (10, 32, 11, 9 and 6 checks respectively, all passed). The no-hold PLAIN fallback is deliberate and matching the brief's half-ping grading was checked at the source level only. FLIP's old bar helpers remain but the live client ignores Gap as requested. Following the work gear/prop input path and its polling and ownership costs next.

## Coverage changes at 06:00:02 UTC

Current totals are 81 deep, 32 sampled and 136 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/player/client/WorkPrompts.luau
S studio/player/client/WorkToolsPress.luau
D studio/services/ReplicatedStorage/DalbitLine/LineConfig.luau
D studio/services/ReplicatedStorage/DalbitLine/LineHudRules.luau
S studio/services/ReplicatedStorage/DalbitLine/LineNames.luau
D studio/services/ReplicatedStorage/DalbitLine/LineRules.luau
D studio/services/ReplicatedStorage/DalbitLine/LineRush.luau
D studio/services/ReplicatedStorage/DalbitLine/LineSteps.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linehud.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linerules.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linesteps.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau
D studio/services/ServerScriptService/DalbitLine/Line.server.luau
D studio/services/ServerScriptService/DalbitLine/LineRushLight.luau
D studio/services/ServerScriptService/DalbitLine/LineServerConfig.luau
D studio/services/ServerScriptService/DalbitLine/LineSession.luau
S studio/services/ServerScriptService/DalbitLine/tests/line_session.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau
S studio/services/ServerScriptService/DalbitProfile/tests/moments.luau
D studio/services/ServerScriptService/DalbitWork/JobStations.luau
D studio/services/ServerScriptService/DalbitWork/LineHooks.luau
D studio/services/ServerScriptService/DalbitWork/LinePress.luau
S studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau
```

### ACCOUNT-28 | Low | Strong evidence | Reliability | A delayed jacket restore can supersede the next uniform

Work wardrobe. Host and Security use different layered jackets in `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:236-257,330-331,718-722`. On a switch, `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:115-118,143-170,226-242` removes the old uniform and permits a new one once the shift is released. In `studio/services/ServerScriptService/DalbitWork/Uniform.luau:232-249,267-301` each shift gets its own state. `task.spawn(restore, state, character)` and `task.spawn(dress, player, state, character)` can therefore run concurrently. The old dressing thread can also call `restore(state, character)` after detecting that its state was replaced. In `studio/services/ServerScriptService/DalbitWork/UniformJacket.luau:13-36,39-43` both paths call yielding `ApplyDescriptionAsync` and each new baseline comes from `GetAppliedDescription()`.

Trigger and check — Delay a Host restore, then clock into Security on the same character. A slow old apply can overwrite the new jacket or the second save can capture the first jacket, restoring it after the second clock-out. A rejected competing call is warned with no retry. The guard covers one in-flight dressing within one state, with no ordering across states. Static interleaving only. Expected the latest uniform over the original outfit and the original outfit alone at clock-out.

Direction — Serialize jacket changes per character around a single original description and reconcile against the latest requested shift.

Regression — Force old completion before and after a new request and include respawn during either. Medium complexity. Avoid serializing unrelated players or holding departed characters.

### ACCOUNT-29 | Low | Strong evidence | Quality | Two owners duplicate a bell lifetime with no failed-playback cleanup

Work and Line. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:147-164,493-510` and `studio/services/ServerScriptService/DalbitLine/LineRushLight.luau:39-55,57-69` each create a fresh Sound under the same rail, copy its asset, volume and name, and rely entirely on `s.Ended:Once` for destruction. The latter module's own teardown at lines 32-37 covers the light alone.

Trigger and check — A configured bell with unavailable audio that never signals Ended leaves one Sound and listener per accepted CALL or rush chime on the long-lived rail. Neither owner has a failure or timeout path. Absent kit entries are already guarded, so this is limited to a present entry whose playback does not complete. No server accumulation was measured. The identical lifecycle in separate modules means fixing one route alone leaves the other affected.

Direction — Share one bounded rail chime lifetime, including a cleanup fallback that tolerates an earlier Ended callback.

Regression — Exercise manual and rush calls with a non-ending sound, then check the rail returns to its baseline number of children. Low complexity. Keep audible overlap and choose a bound long enough for normal playback.

- 06:02:51 UTC. Rechecked the uniform transition guard, bell teardown and WorkProps snapshot, including Kitchen.get, Jobs.floor and the sorted rail. The wardrobe checks handle a simple clock-out while a jacket is still dressing. A subsequent shift can overlap that cleanup. Verified that Props diffs skip model rebuilds on unchanged signatures. Tracing the work still done before that diff and validating which plated states are reachable. The brief handoff between context windows preserved the same active audit and timer.

## Coverage changes at 06:02:51 UTC

Current totals are 84 deep, 34 sampled and 131 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
S studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau
D studio/services/ServerScriptService/DalbitWork/Uniform.luau
D studio/services/ServerScriptService/DalbitWork/UniformJacket.luau
D studio/services/ServerScriptService/DalbitWork/WorkProps.luau
```

### ACCOUNT-30 | Medium | Confirmed | Performance | The shared props rebuild two sorted rails and perform nested ticket scans every refresh

Kitchen prop snapshots. `studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau:83` sets `Refresh = 0.25`. Even with unchanged tickets or zero human workers, `studio/services/ServerScriptService/DalbitWork/WorkProps.luau:391-425,453-461` builds a fresh snapshot before checking any live signature. Its `railOf` calls `km.rail(k)` at 166-179. Its `slotsOf` uses only `jobs.floor().plates` at 268-271. In `studio/services/ServerScriptService/DalbitWork/Jobs.luau:227-245,265-285` this builds an unused held-job list and sorted called list and calls `KitchenModule.rail(k)` again just to filter Ready. Both rails scan and sort in `studio/npc/Kitchen.luau:619-636`. Separately `WorkProps.luau:183-210,224-240` calls `km.get(k, id)` once per ticketed job and once per cook. `Kitchen.luau:165-172` linearly scans all tickets for each lookup.

Trigger and verification — Trace one steady refresh with T tickets, R rail entries, J ticketed jobs and C cooks. Two full rail sorts per refresh, nominally eight per second, plus up to (J + C) × T ticket comparisons per refresh. For 40 jobs mapping one-to-one to 40 tickets the jobs loop alone performs 820 comparisons before the model diff, even on an unchanged pass. These are source counts, not elapsed measurements. Order is meaningful for the displayed rail, unlike the independent count-only reader in ACCOUNT-26.

Direction — Reuse one ordered rail and derive Ready once per snapshot, expose only the pass ordering needed here and index the snapshot's tickets for lookups.

Regression — Measure calls, temporary allocation and refresh time at quiet, typical and busy service. Compare identical slot order, calls, carries, lower racks and cooking changes on each refresh against the existing snapshot. Medium complexity. A snapshot-scoped index costs O(T) space and avoids mutation invalidation across ticks.

### ACCOUNT-31 | Medium | Confirmed | Bug | A RUN tray in reach can light up yet fail the server check at the end of the pass

Work tools. `studio/build/Plan.luau:322,635-645,1071` places the pass over X = 6–36 and Y = 164–168 in plate coordinates. Its TicketRail is centered at X = 21 by `studio/build/Build/Service.luau:90-93,572-576,596-598`. `studio/services/ServerScriptService/DalbitWork/WorkProps.luau:135-147` and `studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau:424-452` put the first available tray half a pitch from X = 36. With the 2.8-stud tray and 0.4 gap in `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:553-554` and `studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau:106-108`, its box center is (34.4, 167, 24.35) by `studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau:312-317`.

Trigger and verification — A PASS worker with TRAY stands at (34.4, 162, 23) facing a single open Lift tray. The box is 5.18 studs away. `studio/player/client/WorkTools.luau:394,406-414`, `studio/player/client/WorkToolsRules.luau:252-259` and `studio/services/ReplicatedStorage/DalbitWork/WorkGearRules.luau:247-266` use the box center for PassTray. It qualifies within 8. Yet `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:119-124` and `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:449-457` put the ticket-specific offer at `at.rail`. The X distance alone is 13.4, beyond 8 + 4 per `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:694-697`. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:73-76,404-415` therefore returns false. This is a geometric check, not a live raycast. A player must move toward an unmarked midpoint before the visibly nearby RUN tray can be taken.

Direction — Derive both reach checks from the same authoritative target placement on the pass, keeping the server's latency margin.

Regression — Check RUN at each end and center with one and multiple open trays. Include the similarly positioned MATCH and CALL checks at JobPress lines 463 and 500. Medium complexity. Preserve server authority and account for trays sliding between request and arrival.

### ACCOUNT-32 | Medium | Confirmed | Performance | Mouse aim scans every piece of scenery in the work props folder after the raycast

Client work tools. `studio/player/client/WorkToolsStart.client.luau:5-7` starts the singleton on every client. `studio/player/client/WorkTools.luau:398-414,467-472` starts its index immediately. `studio/player/client/WorkToolsAim.luau:94-116,128-149` tracks every BasePart, including a box record, a vector and two attribute connections per part. `studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau:62-108,112-119` distinguishes non-queryable decorations and named, queryable pick boxes. Both enter this index. At lines 171-189 and 205-218 of WorkToolsAim, `fill` iterates that entire map even with `assist = false` and a single hit Instance or a miss. `WorkTools.luau:196-208,311-321` takes this path each RenderStepped while a work Tool is equipped in mouse mode outside UI and photo mode.

Verification — B replicated BaseParts imply 2B attribute subscriptions per client even off shift and F × B map visits per second at F mouse-aim frames per second per active worker. A miss still scans B entries for zero candidates. These are operation counts. Pooling avoids creating candidate records every frame and RenderStepped disconnects on stow. No device timing was measured.

Direction — Use the existing part-keyed map directly for non-assisted hits and misses, and restrict lifetime indexing to identifiable pick boxes.

Regression — Measure frame time, visited parts and signal count for a crowded pass with rich dish models and on a quiet pass. Check late attributes, streamed parts, mouse misses and gamepad near-misses. Low to medium complexity. Retain enumeration for assisted aim and account for late-arriving target IDs.

- 06:05:28 UTC. Traced shift tool reconciliation through the backpack, client aim, press and server reach checks. Compared WorkProps to Service, Plan and Kit dimensions. Rejected the apparent jade tool ID mismatch after confirming that the Catalogue migrates jade_tongs to jade_chopsticks. Ran the existing work_lifetime harness with three in-memory source arguments (3 checks passed), workgearplan (8), deckseats (17), tableside (9) and replicated front (22), args (9) and team (11), all passed. The harness exercises changing parts under one folder only. Checking replacement of the folder, stale work role data and the actual tool UI next.

## Coverage changes at 06:05:28 UTC

Current totals are 97 deep, 43 sampled and 109 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/player/client/WorkHoldPress.luau
D studio/player/client/WorkTools.luau
D studio/player/client/WorkToolsAim.luau
D studio/player/client/WorkToolsPress.luau
D studio/player/client/WorkToolsRules.luau
D studio/player/client/WorkToolsStart.client.luau
S studio/player/client/WorkToolsWord.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearNames.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/args.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/front.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau
D studio/services/ServerScriptService/DalbitWork/WorkGear.luau
D studio/services/ServerScriptService/DalbitWork/WorkGearPlan.luau
D studio/services/ServerScriptService/DalbitWork/WorkPropsCues.luau
D studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau
D studio/services/ServerScriptService/DalbitWork/WorkWatch.luau
S studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
S studio/services/ServerScriptService/DalbitWork/tests/tableside.luau
S studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau
S studio/services/ServerScriptService/DalbitWork/tests/workgearplan.luau
```

### ACCOUNT-33 | Medium | Confirmed | Reliability | Restarting the prop producer permanently disconnects current clients' aim

Work world interaction. `studio/services/ServerScriptService/DalbitWork/WorkProps.luau:12-13,314-321,369-382,439` explicitly supports replacement. `WorkProps.start` calls `WorkProps.stop()`, cleans the scope owning the original folder and parents a fresh one. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:233-239` binds the producer through a replacement-aware watcher. By contrast `studio/player/client/WorkToolsAim.luau:128-149,155-163,205-217` sets `watched = true` once, then returns immediately for every subsequent folder. The ray's inclusion filter and descendant connections stay attached to the original Instance. `studio/player/client/WorkTools.luau:362-375,484-490` keeps the same singleton across characters.

Trigger and check — Start the producer twice in one session. Old target boxes disappear and new ones are ignored for existing clients despite the visible replacement props. Respawn does not rebuild the index. The existing test at `studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau:85-130` passed but exercises member churn only in the same folder.

Direction — Bind the active folder by identity and replace the member index, connections and ray filter together when that folder goes away.

Regression — Exercise replacement after removal, replacement already present at removal and a delayed new folder. Check fresh target resolution and one active listener set. Low to medium complexity. Avoid keeping old member records or reattaching to a stale same-name folder.

### ACCOUNT-34 | Low | Confirmed | Quality | The retired shift display is still documented and tested as the active UI

Work HUD. The reference at `studio/Workspace.README.lua:9374-9388` describes WorkUi and WorkPills, including top-center controls. `studio/player/client/WorkPills.luau:98-109,195-220` sends ClockOut directly and uses the top stack. Its only WorkUi import is at line 38. The live path is `studio/player/client/WorkHud.client.luau:17-34` → `studio/player/client/WorkCard.luau:39-42,65-73,113-125` → `studio/player/client/WorkPages.luau:257-264`, using side placement and the required STAY confirmation. The accepted layout and confirmation changed in `docs/prompts/61-monetization.md:958-962,1018-1019`.

Trigger and verification — A developer following the reference to change or validate clock-out would edit unreachable code. A tracked-source reverse-reference search found no production importer of WorkPills and no other importer of WorkUi. `studio/player/tests/work_pills_clear.luau:2-11,40-49` describes checking the shift pills but only exercises MoonRules.toastX. That test can remain green through broken actual placement, which uses `studio/player/client/WorkSheet.luau:198-234`. This is a maintenance and test-meaning problem. No failure of the currently mounted confirmation was observed.

Direction — Reconcile the retired modules and reference with the actual WorkCard/WorkSurface path, and scope layout checks to the path they cover.

Regression — Confirm no dynamic or external consumers before retirement. Exercise the live placement model under the existing screen matrix and verify the first press cannot send ClockOut. Low complexity, with shared MoonRules utility coverage to preserve.

### ACCOUNT-35 | Medium | Confirmed | Reliability | Recreated WORK remotes strand existing HUDs on stale endpoints

Work state. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:92,350-359` creates remotes and cleans its scope on destruction. `studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau:25-32,53-69` deliberately destroys an old same-name endpoint before parenting the replacement. `studio/player/client/WorkState.luau:81-112,115-154,170-176` binds one State listener and one Request target using `not listening` and `not found`, and latches `attached` for the whole singleton's life. None is reset on removal. The Profile Request uses the same one-way latch.

Trigger and check — Replace the Work script and its RemoteEvents during a running session. Old players retain their cached view and request target, ignoring both new RemoteEvents despite the ChildAdded hooks. No fresh Ready is sent. A newly joined client binds normally. This is independent of prop streaming, affects clock and all shift panels, and requires runtime replacement. Traced both endpoint creation orders statically.

Direction — Let the HUD own one replaceable subscription and outbox target per live endpoint, and request a full view once both current endpoints are present.

Regression — Replace each endpoint separately and the folder together in both creation orders. Assert one active listener and a fresh Ready response, with stale queued purchases and shift actions discarded. Medium complexity, shared MoonRequests semantics must be respected.

### ACCOUNT-36 | Low | Confirmed | Bug | Wrapping coat tickets can remove a different guest's coat

Coat check. `studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau:124-125` allows ten live coats with numbers wrapping at 99. `studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:189-211,224-236` allocates `(rail.issued - 1) % wrap + 1` without checking tickets in use, then lifts or rekeys by ticket alone. `studio/services/ServerScriptService/DalbitWork/FrontCoats.luau:177-191` destroys another displayed coat with the same ticket. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:145-165,355-366` uses those keys for player returns and NPC collection.

Trigger and check — Keep ticket 1 hanging, rotate 98 coats through a second hook, then hang one more. Both owners have ticket 1, only the newest model remains, and returning by ticket can remove the other record. Either of the two guest returns addresses the same first match. The passing wrap test at `studio/services/ReplicatedStorage/DalbitWork/tests/front.luau:132-141` uses only one hook and removes every coat before issuing the next. This affects the simulated wardrobe on long-lived rails.

Direction — Keep ticket numbers unique among live coats or key all lookups and models by a distinct stable handle.

Regression — Repeat the wrap case with two hooks and three ticket numbers, preserving a resident coat through wrap and returning both in reverse order. Low complexity. Keep short visible numbers and existing guest ownership.

### ACCOUNT-37 | Medium | Confirmed | Bug | TAKE COAT emits a paid job even when no coat was accepted

Coat check. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:284-290` checks rail capacity when routing the NPC. The actual queue admission at lines 229-239 and 268-270 only requires an attendant, and a player's GIVE COAT at 145-149 can use the final hook in the meantime. Lines 521-525 still expose TAKE COAT whenever a guest waits. In `takeCoat` at 455-466 the guest leaves the queue, `FrontRules.hang` returns nil on the full rail (`studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:189-202`), and the unconditional `ctx.done(w.player, Verb.TakeCoat)` still reaches the Job event in `studio/services/ServerScriptService/DalbitWork/Work.server.luau:109-114`.

Trigger and check — Start with nine occupied hooks, route one NPC, fill the tenth by player prompt, then serve the waiting NPC. There is no coat or ticket for that guest yet the worker receives progress and the queue loses the request. Traced statically. This race is independent of ticket wrap.

Direction — Only complete the job after successfully allocating its coat, and account for capacity changes while a guest waits.

Regression — Fill the last hook between arrival and press. Verify no Job on failed allocation and exactly one if the coat is later accepted. Low complexity. Preserve guest timeouts and avoid extending a queue indefinitely.

### ACCOUNT-38 | Medium | Confirmed | Performance | A closed HOST panel still enumerates every table and seat for every waiting party

Host desk. `studio/services/ServerScriptService/DalbitWork/WorkHost.luau:128-164` computes `d.freeTables(r.size, r.players)` and numbers every result for each party *before* attaching the panel's open flag. `studio/npc/HostDesk.luau:184-208` builds a fresh table and seat snapshot per call and `studio/npc/HostRules.luau:320-342` sorts fitting tables. `studio/services/ServerScriptService/DalbitWork/WorkView.luau:43-58,61-86` calls this before JSON equality filtering once a second from `studio/services/ServerScriptService/DalbitWork/Work.server.luau:340-347`. Each newly queued request also invokes both Changed and the picker in `studio/npc/HostDesk.luau:441-449`, both connected to push in WorkHost lines 81-83 and 102-108.

Trigger and verification — Clock in as Host and leave the panel closed with Q pending parties and S seats in T grill tables. Up to Q × S seat snapshots plus Q sorts of up to T results per tick, with two extra host pushes on request arrival. `studio/player/client/HostHud.client.luau:26-35` renders none of those rows while closed. Source counts only. No claimed frame-time effect. The player-specific placement rules and fresh checks on assignment are necessary.

Direction — Skip hidden rows, coalesce redundant notifications and reuse one occupancy snapshot across the visible requests in a single build.

Regression — Count freeTables calls, seat-fact reads, JSON size and host build time with the panel closed and open under a queue. Verify reopening queries current conditions, party-owned reservations sort first and assignment still rechecks occupancy. Medium complexity. Keep per-party membership separate from shared seat facts.

- 06:08:12 UTC. Cross-referenced both HUD implementations and WorkState against the actual WorkRemotes teardown, plus FrontJobs, FrontCoats and HostDesk against NPC stop timing and the working HUD. Rejected unconditional VIP crowd scans because stepLedge has a no-worker return. The FrontRules test that wraps tickets frees the only live hook on every iteration. Verified the closed-panel HOST cost separately from profile snapshots. Next checking guest timing and rate ownership, then celebrity state and profile rendering.

## Coverage changes at 06:08:12 UTC

Current totals are 109 deep, 48 sampled and 92 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/player/client/WorkCard.luau
S studio/player/client/WorkClientNames.luau
D studio/player/client/WorkPills.luau
S studio/player/client/WorkSheet.luau
S studio/player/client/WorkSummary.luau
D studio/player/client/WorkToolsMark.luau
D studio/player/client/WorkToolsWord.luau
S studio/player/client/WorkUi.luau
S studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau
D studio/services/ServerScriptService/DalbitWork/Decks.luau
D studio/services/ServerScriptService/DalbitWork/FrontBooths.luau
D studio/services/ServerScriptService/DalbitWork/FrontCoats.luau
D studio/services/ServerScriptService/DalbitWork/TablesidePress.luau
D studio/services/ServerScriptService/DalbitWork/TablesideRules.luau
D studio/services/ServerScriptService/DalbitWork/WorkHost.luau
D studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau
D studio/services/ServerScriptService/DalbitWork/WorkState.luau
```

### ACCOUNT-39 | Medium | Confirmed | Reliability | A failed quiet-night guest dispatch resets the entire two-minute guarantee

Front staffing. `docs/prompts/61-monetization.md:324-326` requires NPC guests at least every two minutes for staffed posts. `studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau:100-105` gives the 120-second window. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:400-430` marks `FrontRules.floorJob(floor, post, now)` before checking the club hook, coat availability or whether the visitor was sent. In `studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:94-121` this overwrites the post's prior time. `studio/club/ClubLifeExtras.luau:236-245,264-275` can return false if spawning fails. True means a thread was started, before the guest enters or reaches a stop.

Trigger and verification — With no natural arrivals, start a staffed security post at t = 0. Cause one failed NPC creation at t = 120 and restore availability at t = 121. The next due time is now t = 240 despite no guest. A missing hook or full player-only coat rail follows the same reset. This follows the actual failed branch, not a measured crowd test.

Direction — Track attempted dispatch separately from a successfully supplied guest and retry failures with bounded backoff.

Regression — Exercise missing hook, failed spawn, canceled entry, blocked rail then one free hook and a natural arrival during retry. Check time to a usable job and concurrent visitor count. Medium complexity. Avoid flooding a busy club with duplicate spawns.

### ACCOUNT-40 | Medium | Confirmed | Bug | A repeat autograph on a later night never reaches the nightly MOON rule

Celebrity and profile progression. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:854-878` separates `celeb:` keyed by server, night and star from album ownership once per star. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:637-647` sends the current night to that rule. However, `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:165-174,193-197` relies on CardGranted for autograph meetings. `studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:237-245,462-472` only emits CardGranted when the player's session attribute was absent per `studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau:588-590`.

Trigger and verification — Remain connected, obtain a star's autograph, then obtain the same star's autograph on another server night without toasting. It signs and shows the card again but the nightly grant has no input. The existing celebrity tests in `studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau:320-334,540-552` expressly require a single card event even when signing again. That contract is appropriate for a collectible, but cannot represent repeated meetings. The separate toast path remains available.

Direction — Expose each accepted autograph encounter independently of first-card ownership and retain the profile's existing night-based deduplication.

Regression — Exercise two autographs in one night, one on the next night, and a same-night toast. Expect one album entry and two meeting credits. Medium complexity. Preserve restored-card silence.

### ACCOUNT-41 | Medium | Strong evidence | Reliability | An autograph obtained while profile loading can remain a prop without an album entry

Celebrity persistence. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:212-229,676-702` sets `s.ready = true` after the initial load, and `grantState` warns and returns nil earlier. The CardGranted listener at `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:165-175` then does nothing. `studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau:48-59` checks character health and distance without profile readiness. `studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:237-245,468-471` sets the session attribute and puts the card in hand regardless of downstream acceptance. The subsequent attribute guard suppresses retries.

Trigger and check — During a delayed first read, meet a nearby star, obtain a new card, complete the load and repeat the autograph. The player can see the card but the first event was discarded and the same session cannot add it again. No reconciliation from CardPrefix attributes exists on load. The later album hold check at Profile.server lines 718-724 uses the profile view. Static interleaving only. Unlike the nightly-credit issue, this affects the collectible itself on its first grant.

Direction — Reconcile pending first-time card grants after initial load or defer acceptance until persistence can record them.

Regression — Delay loading through a first autograph, repeat before and after readiness, and exercise an already-owned star. Verify exactly one persisted album entry, no stale-player replay and no duplicated credits. Medium complexity with the session-only fallback and leave path.

- 06:10:42 UTC. Checked dispatch against ClubLifeExtras.visitor, per-shift gates, WorkArgs, TEAM chain expiry and deck rules. TEAM retention is deliberately pruned on the next touch and its own tests document leaving the server resets the limit. Traced celebrity autographs through ProfileHooks including late profile loads and repeat nights. Ran DalbitCeleb/tests/rules.luau directly, 34 passed. Kit fixture source alone is 1,315,177 bytes, above this host's 1,048,576-byte argument limit. The supported wrapper writes a temp tree, and the local Luau CLI rejected a dash as stdin. I have not run the large fixture tests. Next checking celebrity scheduling, model and cue lifetimes and their performance, then profile displays and exception paths.

## Coverage changes at 06:10:42 UTC

Current totals are 116 deep, 65 sampled and 68 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
S studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau
D studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkArgs.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkNames.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkPiping.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/WorkKit.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/locks.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau
D studio/services/ServerScriptService/DalbitCeleb/Celeb.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPass.server.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/chef.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/rules.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/run.sh
S studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
S studio/services/ServerScriptService/DalbitWork/JobTypes.luau
S studio/services/ServerScriptService/DalbitWork/PlayerBody.luau
S studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau
S studio/services/ServerScriptService/DalbitWork/WorkPaths.luau
```

### ACCOUNT-42 | Low | Confirmed | Performance | Held-card motion work continues on every frame with Reduce Motion enabled

Celebrity client. `studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau:49-100` keeps a RenderStepped callback as long as anyone holds a card. Every frame scans all H entries and transforms the eye and recalculates tilt for the selected cards. Every 0.5 seconds it also creates H distance records and sorts those within 40 studs, selecting at most four (`studio/build/Kit.luau:15466-15470`, `studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau:14-29`). `studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau:175-181,306-309,336-347` applies the reduce flag only downstream. `studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau:49-55` returns the fixed base yaw, yet `studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau:57-61,244-248` recalculates the same camera frame, hidden band and offset.

Trigger and verification — Turn on Reduce Motion and hold a card near the viewer. With four nearby at 60 frames per second this permits 240 redundant tilt calculations and camera updates per second plus the distance selection, even when nothing changes. Source counts only. The disabled motion itself is respected.

Direction — Pause selection and tilt updates while reduced, apply a single still frame and immediately choose current cards when motion resumes.

Regression — Count step, selection and tilt invocations before, during and after toggling the setting, including cards added or removed while reduced. Low complexity. Keep the still portrait visible and preserve the nearest-four policy.

### ACCOUNT-43 | Medium | Strong evidence | Reliability | Held portraits can miss a delayed card or SurfaceGui descendant

Celebrity client replication. `studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau:36-46,112-135` requires a character's Held model, nested Card part and its Front SurfaceGui. At lines 139-151 the watcher listens to the two held attributes and immediate `character.ChildAdded` and `ChildRemoved` only. `studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau:34-55` creates the nested tree before the server attaches it. This reduces the exposure but the client has no recovery if the children become available separately.

Trigger and check — Deliver the held attributes and direct model before the Card or Front child, with no subsequent immediate character changes. Refresh finds nothing and nested arrivals do not call it. The static paint can appear while the portrait never mounts until some other character child changes. Likewise the existing mount does not follow replacement of just the Front child. Static ordering check, no live streaming claim. The scheduler test in `studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau:114-131` covers already mounted cards.

Direction — Observe the relevant nested chain while a card is held and reconcile on identity changes including the front surface.

Regression — Deliver attributes, model, part and front in different orders, then replace just the front. Require one mounted view and no retained handlers after drop. Medium complexity. Filter changes so the client's own portrait descendants cannot trigger a remount loop.

- 06:13:49 UTC. Reviewed the character, held model and nested Front SurfaceGui lifetime, client blink cancellation, scheduler and Reduce Motion, and sampled the portrait, grip, data and card tests. Rejected an apparent incorrect cap because Kit explicitly intends other portraits to keep their first pose. Traced the chef claim cleanup on send-home and table departure against Kitchen.update and Service.finish. No separate confirmed stale-claim path under normal service. Following the profile display, mesh and effects paths next. Context compacted during the active review, with the previous findings and coverage preserved.

## Coverage changes at 06:13:49 UTC

Current totals are 127 deep, 72 sampled and 50 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau
S studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau
D studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau
S studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebGrip.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebLookData.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPortraits.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/card.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/data.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/grip.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/held.luau
```

### ACCOUNT-44 | Medium | Confirmed | Performance | Meshed cosmetics construct and discard the full parts geometry on every use

Profile appearance. `studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau:444-455,523-557,585,624,720` calls `ProfileParts.pieces(spec, unit)` before `meshes.get(id)` in itemRecs on every wear, flair and display build. Even with a warm template, `studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau:65-88` needs source pieces only for liquid and glow. A plain mesh uses neither.

Trigger and evidence — The 300 MOON BANGJJA BRASS plate in `studio/build/Catalogue.luau:123-131,584-591,1734-1740` expands to two discs, 24 + 24 + 16 ring blocks and eight dimples. That is 74 temporary records, including 64 trigonometric ring placements per plate build (ProfileParts lines 283-296,302-326), before using a single mesh with no glow or liquid in `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau:1064-1078`. These are allocation and arithmetic counts, not extra Instances. Every display, preview or table rebuild pays per item per constructing machine, including repeat table builds in `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:136-163,181-188`. No runtime timing claim.

Direction — Resolve the mesh first and generate piece records lazily for fallback or placements that actually require them.

Regression — Count calls to pieces and temporary allocations on warm plain, glowing, liquid and missing-template cases and compare repeated table rebuild timings. Low to medium complexity. Preserve liquid pose, FX matching, scaled rigs and the exact parts fallback. Mesh cache and placement tests pass but do not count this work.

### ACCOUNT-45 | Low | Confirmed | Performance | The Moon Halo performs beat-location queries that cannot affect its brightness

Profile effects. In `studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau:144-163`, every glow including Breathe computes the club and hall tests while their signals are present. `studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau:40-55` returns the Breathe level from time and tuning alone. `studio/club/client/VenueHere.luau:45-67` and `studio/club/client/VenueHereRules.luau:54-63` search configurations and read four attributes per available venue tested.

Trigger and count — With motion enabled and a beat present, a single halo is one glow when meshed or 20 in the parts fallback (`studio/build/Catalogue.luau:982-996,1815-1820`, `studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau:814-836`). At 60 frames per second that is 60 or 1,200 unneeded venue calls per halo per viewer per second, plus hall checks where active. Counts from source, no elapsed timings. This is a Robux item, so exposure depends on ownership or preview and rollout.

Direction — Compute Breathe once per frame independent of position and restrict beat-location queries to beat-sensitive effects.

Regression — Count venue calls with only Breathe and with mixed lightsticks, compare rendered levels and frame time with motion enabled and disabled. Low complexity. Preserve the per-part location choice for Pulse and Shimmer.

### ACCOUNT-46 | Low | Confirmed | Bug | Removing a display tag leaves an empty riser marked as filled

Profile displays. `studio/build/Kit.luau:12365-12369,12384` assigns the item ID and empty-support state to the display system. In `studio/services/ServerScriptService/DalbitProfile/Displays.server.luau:76-82,115-134,178-185,195-208`, a removed anchor triggers refresh. `clear(a)` destroys its model and drops the table entry. Only `show` updates Item and invokes DisplaySpare, and a removed tag excludes the anchor from that loop.

Trigger and evidence — Remove just the display tag from the last filled attachment on an existing pad or riser. The model disappears but its Item and visible support remain. `studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau:60-69,72-93` counts any sibling Attachment with Item, including this untagged one, so another empty anchor still cannot hide the pad. Static trace for retagging, not a claim about normal daily refill or destruction of the entire part. The three tests in `studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau:75-107` pass and explicitly remove Item in the fake before testing empty.

Direction — Clear the outgoing Item and reconcile its surviving support when a tag disappears.

Regression — Remove and reattach one tag on both a single riser and a shared pad, with and without another filled anchor. Low complexity. Avoid mutating destroyed supports or hiding a still-occupied pad.

### ACCOUNT-47 | Low | Strong evidence | Reliability | A temporarily missing cosmetic template selects fallback geometry for the whole client session

Profile meshes. `studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau:36-50,53-68,85-87` does immediate `FindFirstChild` lookups of the root, item and parts. A completed catalogue entry whose corresponding template is still arriving returns nil, which `studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau:41-53` stores as a final answer. `studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau:19-27` and `studio/player/client/MoonPreview.luau:269,285` share that session.

Trigger and check — Build a table or preview before the last MeshPart arrives, then use the same item after the full folder is present. The second get returns the cached nil without even consulting the new folder. Parts preserve usability but subsequent builds continue using lower-detail, potentially many-part geometry. The existing no-retry contract and `studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau:59-76` intentionally protect permanent failures from rebuild storms. Exposure to delayed replication is unmeasured. The late flair *builder* path already has separate recovery through `studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau:181-188`, contrary to the older `studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau:4-5` comment. That callback does not invalidate a template miss.

Direction — Distinguish incomplete replication of a known item and invalidate that miss on relevant folder readiness, keeping permanent failures bounded.

Regression — Deliver one mesh after an initial miss and require a single successful build on reuse. Keep warn-once and no recurring work for permanently absent IDs. Medium complexity. Coordinate readiness across flair and preview without yielding in the table build.

- 06:15:57 UTC. All 249 owned files have now had at least a sample. Traced display tag removal, fitting, template creation, table-builder registration, mesh fallback, wearable effects and the profile API/config/request boundary. Rejected permanent missing flair solely from late builder registration because TableDetail.onFlair requeues those entries. Checked every owned JSON file for enabled, expected RunContext and matching script on disk against default.project.json. Focused direct Luau passes with zero failures in the replicated profile tests fx 7, grant_memory 2, mesh_cache 14, mesh_rules 27, meshes 468, profile_owed 12, profile_result 5 and store_rules 4. Server profile passes were display_spare 3, profile_api 29, profile_hooks 7, profile_leave 6, profile_requests 9, profile_result_rules 14 and profile_view 1. The 468 mesh assertions verify structure and small fixtures and do not load any asset. Continuing with legacy refund ordering, profile and work configuration ownership, job rate gates and goals listeners.

## Coverage changes at 06:15:57 UTC

Current totals are 158 deep, 91 sampled and 0 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/player/client/WorkHud.meta.json
D studio/player/client/WorkToolsStart.meta.json
D studio/services/ReplicatedStorage/DalbitCeleb/CardHold.meta.json
D studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.meta.json
S studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau
D studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.meta.json
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.meta.json
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshNames.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau
D studio/services/ReplicatedStorage/DalbitProfile/StoreRules.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/fx.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/grant_memory.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_rules.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/store_rules.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPass.meta.json
D studio/services/ServerScriptService/DalbitGoals/Goals.meta.json
D studio/services/ServerScriptService/DalbitLine/Line.meta.json
D studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau
D studio/services/ServerScriptService/DalbitProfile/Displays.meta.json
D studio/services/ServerScriptService/DalbitProfile/Displays.server.luau
D studio/services/ServerScriptService/DalbitProfile/Profile.meta.json
D studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau
D studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_hooks.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_view.luau
D studio/services/ServerScriptService/DalbitWork/Work.meta.json
```

### ACCOUNT-48 | Medium | Confirmed | Reliability | Legacy gift recovery can credit the same payment twice when the giver recovers first

MOON migration. `studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau:52,147-159,166-177,196-207` assigns different identities to a later session's recovery of giving (`givingpaid:`) and the recipient's debt repayment (`owed:`). Recovering giving removes that record and credits the amount, without recording the owed receipt. `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:441-462,470-475,490-494` accepts the later owed entry with its separate ID and receipt. `studio/services/ServerScriptService/DalbitProfile/Store.luau:294-312` credits that amount at once if the giver is online or creates owedMoon for later. A missing giving record does not stop the repayment.

Trigger and evidence — Historical delivery persisted a recipient's dropped claim and owedOut, while the giver's separate GiftDone write failed. Both records can survive because `studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau:180-186` adds entries to distinct ledgers. Let the giver rejoin and settle before the recipient returns and forwards the debt via `studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau:74-88,106-113`. A 100 MOON payment gets a 200 MOON total return instead of 100. This is a source-order example for the exact legacy schema only. No affected live records verified and new versioned payments use a different finalizer. The passed tests at `studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau:211-238` exercise each direction separately, and `studio/services/ServerScriptService/DalbitProfile/tests/store.luau:725-740` explicitly saves GiftDone before the recipient.

Direction — Store a common durable repayment receipt when recovering legacy giving, observing the same receipt before either path pays.

Regression — Retain both records, test both rejoin orders and repeat forwarding after grant history truncation. Require one refund and removal of the recipient debt. Medium complexity. Preserve unrelated legacy, malformed and versioned records and distinguish old refunds already lacking evidence.

### ACCOUNT-49 | Low | Confirmed | Quality | A redundant WORK configuration publishes a second chip and recipe contract

Work configuration ownership. `studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau:35-56,68` mirrors every Client value, then manually projects and encodes Chips and Recipes. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:86-92` even filters that chip list through the live roster. The actual HUD reads `WorkConfig.build(Kit, Plan)` in `studio/player/client/WorkState.luau:2-7,66-69,99-113`. It ignores the Configuration and draws only the State chips in `studio/player/client/WorkView.luau:341-356`. `studio/player/client/BarHud.client.luau:46` reads `state.config.Bar.Recipes`.

Trigger and verification — Change one recipe field or chip label in the JSON projection. The purported client configuration changes on every server and is replicated, but the HUD still uses the local values. A source search found no other runtime reader of ChipsAttribute, RecipesAttribute or those named attribute values. This makes the projection an easy place for an ineffective change or for a test to verify a wire format no player sees. Roster filtering itself survives through State.

Direction — Give the shared config and the State callback the documented ownership and retire the unused projection after checking any external tooling dependency.

Regression — Verify displayed chip filtering and actual recipe selection from a deliberately varied shared fixture, then compare replicated startup bytes. Low complexity. Preserve the two live remotes and the server shift event.

### ACCOUNT-50 | Medium | Strong evidence | Reliability | A restarted profile script exposes fresh remotes over a stale server API

Profile system lifetime. `studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau:2-5,28-35,81-89` recreates remotes specifically to handle restart. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:156-165,617-634,947-977` creates a fresh backend around its own stateOf, grant and changed functions, then tracks current players. However `studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau:222-230` passes it to `studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau:91-104,146-160`, whose persistent module variable explicitly keeps the first backend and offers no release.

Trigger and evidence — Restart only Profile.server with ProfileApi still loaded. The second bind warns and returns, so calls such as setSection or read use the old state while the new remotes and loaded signals use the new session. For a user joining after restart the first state map may have no entry. Existing profiles risk grants going to a stale ledger. Static lifetime trace only. A whole-server restart reloads the module and avoids the issue.

Direction — Give backend binding an ownership lifetime and retire the old backend and listeners coherently before accepting a replacement.

Regression — Simulate two owner lifetimes sharing one ProfileApi with distinct session maps. Check that reads, goal writes and grants all go to the current owner exactly once, including if the old cleanup runs late. Medium complexity. Preserve protection against two simultaneously active writers.

### ACCOUNT-51 | Medium | Confirmed | Bug | Dance goals retain ECLIPSE credit through the character's absence

Nightly goals. `studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau:31-50` requires the player still be in ECLIPSE and clears a sighting on `setArea(nil)`. `studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau:69-81` sets the area's local state to nil on root loss or outside the mapped boxes, but calls enter only for non-nil areas. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:223-228` forwards only non-nil Enter or Visit. `studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau:44-57,61-87` has no CharacterRemoving reset.

Trigger and verification — Dance in ECLIPSE, reset, and let the track change after root loss but before another area enters. Even a final Dancing=false only updates dancing. It leaves seen and inEclipse true. The track change therefore awards one of the two required songs to an absent avatar. The passing tracker tests in `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:618-633` explicitly supply nil, a transition the live glue omits. Each respawn also appends another connection handle to the player's scope until leave (`studio/services/ReplicatedStorage/DalbitShared/Scope.luau:27-29,64-69`), even if destroying the old character disconnects it.

Direction — Deliver area exits explicitly to this tracker and replace its character scope on removal, invalidating late callbacks.

Regression — Test reset and an unmapped-area exit at a track boundary, returning to the same club and many respawns. Require no absent credit, a bounded number of handles and normal consecutive-song credit. Medium complexity. Keep the existing Enter grant limited to actual named entries.

### ACCOUNT-52 | Low | Strong evidence | Reliability | A delayed friendship lookup can take over a rejoining pair's waiters

Goals friendship awards. `studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau:47-73` stores `waiting[pair] = {}` before a yielding ask and fetches it by the pair's two IDs afterwards. `studio/services/ServerScriptService/DalbitGoals/Goals.server.luau:99-109,256-262` forgets the cache on leave without retiring the outstanding waiter list. `studio/npc/FriendCache.luau:31-56` will start a new ask for a forgotten pair and accepts an answer whenever that key now exists.

Trigger and evidence — An ask stalls through a leave and rejoin. A second meal starts another lookup for the same user IDs. That replaces the first waiters. The first completion can write over the new cache and resume the new waiters. The second completion then iterates nil. A still-connected diner's original wait may never resume, and `studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau:285-308` already marked the meal as seen. The exception is caught as a failed friendship check, so WITH FRIENDS can be missed. Requires the overlap. The ordinary concurrent and failed-ask tests at `studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau:366-424` cover one generation.

Direction — Tie each waiter list and cache write to the same lookup identity, settling only that list on completion or cancellation.

Regression — Suspend two asks across forget and rejoin, resolve them in both orders and include a waiter on each. Check each resumes once and only current data remains cached. Medium complexity. Preserve pair symmetry and the existing failed-check cooldown.

- 06:18:38 UTC. Checked both legacy repayment orders and the newer payment finalizer. The latter checks the decision identity, while historical giving can be refunded before a debt arrives. Checked WORK Configuration against the actual State reader and traced profile binding after restart. The loaded-state weak-key map does not by itself retain departed sessions. Traced song tracking from profile areas, friendship waits through FriendCache.forget and first-pass front jobs through the actual ClubLifeExtras walker. Investigating multiple stops on one visitor, the minute gate and late WELCOME completion. No external or live services used.

## Coverage changes at 06:18:38 UTC

Current totals are 161 deep, 88 sampled and 0 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/player/client/WorkView.luau
D studio/services/ServerScriptService/DalbitWork/FrontJobs.luau
D studio/services/ServerScriptService/DalbitWork/FrontSeams.luau
```

### ACCOUNT-53 | Medium | Confirmed | Bug | An earlier podium or coat stop erases the guest's upcoming bar order

ECLIPSE service. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:292-336` prepares one NPC's ordered stop list up front, storing `drinkOf[npc] = drink` for the bar stop at the end. Its shared stopOf at lines 254-262 clears that drink and both claim fields at the finish of **every** stop. `studio/club/ClubLifeExtras.luau:89-112,116-132` finishes the first stop before starting the next. When the bar guest joins, FrontJobs lines 721-736 record the bartender's claim but return the missing drink. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:339-353` treats that as no guest and falls back to the kitchen or an empty mixer.

Trigger and check — Run coat and bar with spare rail capacity and both counts aligned. The shared sequence in `studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:59,124-130` gives 0.03444185 at arrival 13, under both 1/20 and 1/3 (`studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau:108-117`). I calculated the first qualifying bar indices as 13, 34, 47, 68. Each also qualifies for coat if the minute gate is open. A podium before bar also suffices. There are eligible drinks, e.g. `studio/services/ReplicatedStorage/DalbitFood/MenuData.luau:111,312`. No live traffic estimate.

Direction — Restrict clearing the drink and its claim to the matching bar stop's lifetime.

Regression — Drive combined wave, coat and bar stops through the sequential walker including cancellation, then require MIX to return the chosen drink exactly once. Low complexity. Preserve cleanup when a retired guest skips remaining stops.

### ACCOUNT-54 | Medium | Confirmed | Bug | Clocking back in clears the front roles' one-minute pay limits

Work pay. `studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau:89-99` defines one job of each kind per player every 60 seconds to keep pay in band. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:211-221,584-587,600-602` deletes gates on stop and replaces them with an empty table on start. `studio/services/ServerScriptService/DalbitWork/FrontSeams.luau:101-110,238-259` does the same for completed hold, seat and pour actions. A nil last time always passes `studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:86-88`.

Trigger and verification — Complete a gated job, end the shift and take the open chip again within the minute. If another request is ready, the previous deadline no longer applies. `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:118-127,143-170,226-243` drives `studio/services/ServerScriptService/DalbitWork/Jobs.luau:125-135` through both resets. The profile pays each Job independently of whether a full Shift bonus is earned (`studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau:61-82`).

Direction — Separate per-player cooldown history from active worker registration, with bounded retirement on expiry or departure.

Regression — Complete each class of job and reassign the same worker before and after 60 seconds. A second worker should retain an independent allowance. Medium complexity. Preserve the guest-floor exception and distinguish arrival throttling from completed-action throttling.

### ACCOUNT-55 | Medium | Confirmed | Bug | WELCOME pays for a guest who has left the ledge

VIP host. `studio/services/ServerScriptService/DalbitWork/FrontJobs.luau:619-670` identifies newcomers from the current ledge population but removes entries from welcomeQ only by timeout, even when the guest has gone. Lines 490-500,521-525,553-563 test `FrontRules.first(welcomeQ)` and worker reach, then bow and credit the job. `studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau:263-265` returns the queued ID without checking presence or time.

Trigger and evidence — A visitor steps on, is queued, then steps off or leaves the server. A host can still welcome the absent guest during the 20-second window. If the last host clocks out, FrontJobs lines 600-617 clear three queues but omit welcomeQ. With no host, stepLedge returns before expiry. A new host can receive the stale prompt on the immediate push at `studio/services/ServerScriptService/DalbitWork/WorkShifts.luau:118-127` and act before the next one-second step (`studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:693`).

Direction — Drop departed or expired visitors and clear the queue with the final host, checking the selected guest again before credit.

Regression — Step off, disconnect, let the timer expire and switch hosts with an outstanding welcome. Require no prompt or pay for absent guests and retain the one-welcome rule for real arrivals. Low to medium complexity. Avoid another full crowd scan per prompt.

### ACCOUNT-56 | Medium | Confirmed | Performance | Idle runners rescan the service queue four times per offer build

Work HUD and action validation. `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:186-191,693` gives Runner both Run and Carry, allowed for Server in `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:90-98`. `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:30-57,69-100,112-138` calls openOf once for each, then toolState asks both again. `studio/npc/Service.luau:276-284` scans all jobs and allocates a new filtered list each time. The second Carry pass looks up a ticket before testing the job kind, using `studio/npc/Kitchen.luau:165-172`'s linear search. For the active RUN tool path, `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:441-458` does not even consume the first Lift result when runTickets is present.

Trigger and count — Idle Runner with zones and a live kitchen. Four full scans of J jobs plus up to two linear lookups per open Carry among T tickets. W such workers cost up to O(W × J × T) for this path, once per one-second pass and again on pushes or relevant presses. `studio/services/ServerScriptService/DalbitWork/WorkView.luau:43-57,66-80`, `studio/services/ServerScriptService/DalbitWork/Jobs.luau:287-299` and `studio/services/ServerScriptService/DalbitWork/JobPress.luau:400-404` all reach it. JSON comparison comes later. These are code counts, separate from building physical props.

Direction — Summarize permitted open jobs in one pass per current snapshot and resolve only matching tickets through a keyed lookup.

Regression — Count Service.open, Kitchen.get, temporary lists and CPU for idle Runner and Server on mixed queues. Compare offer order, glow, zones, waiting flags and late claims. Medium complexity. Revalidate against current queue state at action time.

### ACCOUNT-57 | Medium | Confirmed | Performance | Every free grilling worker sorts all tables and recomputes the same offer eligibility

GRILL FOR GUESTS. In `studio/services/ServerScriptService/DalbitWork/TablesidePress.luau:39-42,137-169`, an eligible free worker fetches all keys, computes open jobs, allocates a row and resolves a position for **every** table, before learning whether the table needs a prompt. `studio/services/ServerScriptService/DalbitFood/Tables.luau:336-343` copies and sorts the keys each time. `studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau:131-138` ignores the user argument for offerable. Table job matching in `studio/services/ServerScriptService/DalbitWork/TablesideRules.luau:32-60` can search all keys per job because `studio/npc/TableJobs.luau:71-83` posts by party, with no direct key in `studio/npc/Service.luau:190-202`.

Trigger and count — Even with no guests, each second and on extra pushes through `studio/services/ServerScriptService/DalbitWork/JobOffers.luau:138-155`, W free cooks, servers or runners with T tables cause W sorts and W × T table probes and temporary rows. With G open grill jobs, fallback matching can add W × G × T party comparisons. No measured timings. `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:432-438` emits nothing for all the false rows.

Direction — Share sorted keys and current eligibility across workers in one view pass, index table parties and resolve positions only for eligible tables.

Regression — Compare sort, probe and row counts and per-pass CPU with empty and busy tables as worker count grows. Medium complexity. Preserve dynamic tables, player-specific held visits and fresh server checks on action.

### ACCOUNT-58 | Medium | Confirmed | Reliability | A second worker can start a grill visit on an already staffed job

Tableside ownership. `studio/services/ServerScriptService/DalbitWork/TablesidePress.luau:154-168` uses `open[key] == true or TablesideHooks.offerable(p.player, key)`. An already claimed job is absent from open, but `studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau:131-159` still reports eligible when a diner and cooking piece remain. The grill request stays open until closed (`studio/services/ServerScriptService/DalbitFood/FoodGrillFor.luau:91-105,150-152`). `studio/services/ServerScriptService/DalbitFood/FoodTableside.luau:87-89` therefore accepts ensureJob.

Trigger and evidence — One worker takes the requested job while a piece is cooking. Another sees the prompt and presses. The second visit writes held[user] before TablesidePress lines 46-65,87-101 try to take a job. `studio/npc/Service.luau:216-226` skips the staffed job. The warning path leaves the new visit registered without a corresponding p.grill. Even `studio/services/ServerScriptService/DalbitWork/JobPress.luau:114-122` only calls stopped when p.grill exists. The player sees a prompt that cannot succeed and the second visit survives until cleared or replaced. No claim that the same job pays twice.

Direction — Exclude staffed tables from fresh offers and undo the food-side visit whenever taking the job fails.

Regression — Keep two workers in reach of one cooking table, take it with the first, then exercise a stale second press and clock-out. Require one active visit, one owner, no stale held entry. Medium complexity. Preserve spontaneous visits where no request exists.

### ACCOUNT-59 | Medium | Confirmed | Performance | Gift recipient lists merge the entire server's profiles per item selection

MOON shop. `studio/player/client/MoonPaneRules.luau:296-302` requests GiftTargets for an item. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:210-244` calls owns for every player including the asker, unready and ineligible players for every non-pack query. Filtering comes later in `studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau:120-127`. The server's owns at `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:539-552` reaches `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:425-436,569-574,658-660`, deep-copying stored sections and replaying the ledger for one membership question.

Trigger and count — With P session states, one approved item query can cause P full profile merges. P players opening the picker once together cause P². Per-player admission is every 0.2 seconds (0.25 × 0.8 in `studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau:57`, `studio/services/ReplicatedStorage/DalbitShared/KitProfile.luau:158-161,306`), not a global work budget. These are scaling counts, not traffic estimates. The ordinary MOON query is available even with recipient settlement off.

Direction — Filter the candidates before the expensive check and share a current ownership projection across repeated reads, accounting for incoming reservations.

Regression — Count full merges, temporary memory and elapsed picker latency for several populations and large pending ledgers. Medium complexity. Invalidate on load, refusal, settlement, incoming hold and release. Preserve candidate order, policy and final purchase validation.

### ACCOUNT-60 | Low | Confirmed | Performance | Loading owed moments publishes every intermediate queue to every player

Moments. `studio/services/ServerScriptService/DalbitProfile/Moments.luau:94-101,159-165,182-199,230-234` loops over owed purchases. Each successful add pumps and calls changed, even while another effect runs. `studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau:150-159` connects that to publishAll, which applies public state, encodes and sends every ready player's full profile in `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:279-301,575-581`. `studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau:48-64,81-83` and `studio/services/ServerScriptService/DalbitProfile/MomentRules.luau:89-104` clone and map the waiting entries every time.

Trigger and count — A reconnect with M distinct owed purchases into an idle queue, with P ready viewers, causes P × M full sends and P × M × (M−1) / 2 waiting rows mapped before the first effect finishes. Five purchases and 20 viewers mean 100 sends instead of 20 for one final queue. Source counts, no measured bytes. Paid entries can exceed five by design (`docs/prompts/61-monetization.md:221-224`). Exposure depends on actual sales and owed records.

Direction — Batch a restored list and pump once for its final state.

Regression — Compare sends, encoded bytes and elapsed load time for zero, one, five and over-limit owed entries. Low complexity. Preserve queue order, duplicates suppression, immediate start and notifications for subsequent completions.

- 06:21:18 UTC. Verified that ClubLifeExtras finishes each stop before the next, and confirmed the first four qualifying bar indices against the shared arrival sequence. Traced pay cooldowns across shift lifetimes, grill ownership across Work, Food, Tableside and TableJobs, and separate queue, offer and gift-list costs. Rejected a future-post timing lead as Service.take's time check has no proven future production post on this path. Checked loaded-moment fan-out including accepted queues over capacity. Next rechecking high-impact findings and sampling gaps against live source contracts and the report's latest path list.

## Coverage changes at 06:21:18 UTC

Current totals are 165 deep, 84 sampled and 0 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau
D studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
D studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau
```

### ACCOUNT-61 | Medium | Strong evidence | Bug | A refused MOON purchase can still display BOUGHT and EQUIP

MOON results. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:786-794` answers immediately after the session buy, before the authoritative write. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:248-255` sends Ok. `studio/player/client/MoonPaneRules.luau:491-500` clears m.action and sets Bought. `studio/player/client/MoonItemPaneView.luau:328-331,485-499` deliberately sets `shown.owned = true` in that phase even when fresh state lacks ownership.

Trigger and evidence — Keep the item pane open on the same key and use the stale-balance case from `studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau:470-482`. The merge refuses the item. `studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau:193-201,205-218` republishes state but Profile.server lines 322-330 send only a generic refusal toast for buys. There is no correction to the individual success. `studio/player/client/MoonPane.luau:405-413` keeps the machine when the key is unchanged. The player can see success and an equip control for an item they do not own. The toast is an existing safeguard. No incorrect persisted ownership claimed.

Direction — Separate provisional selection from the final purchase result and make the item's pane reconcile a refused write.

Regression — Apply the failed-merge fixture through the Result and State handlers in either delivery order, with the pane kept open. Require accurate final ownership and retry control. Medium complexity. Preserve immediate session-only buys and responsive accepted purchases.

### ACCOUNT-62 | Medium | Confirmed | Reliability | A retried held gift can settle without ever completing the sender's pending result

Versioned MOON settlement, currently gated off on saving servers. `studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau:106-110,138-166` remembers the held recipient entry and sends Pending. `studio/player/client/MoonPaneRules.luau:494-497,515-529` cancels the response deadline. `studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau:166-174,210-222` removes the original hold when the debit first saves. `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:309-320,502-515` passes that one outcome's deliver list to the recovery code.

Trigger and verification — With versioned settlement enabled, let the debit save but interrupt the recipient or final giver write (`studio/services/ServerScriptService/DalbitProfile/Store.luau:264-280`). In `studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau:62-71,90-103` failure only warns. The next save or load can see stored.giving and successfully resolve the debt, but the old hold is no longer in the new deliver list. The branch `elseif g ~= nil` skips giftResult. Financial recovery and the visible Pending state now disagree. A separate save is needed even to initiate the retry.

Direction — Carry the sender's active result association through retries by payment ID and emit a single terminal answer after durable resolution.

Regression — Fail recipient write and giver finalization separately, recover in the original session, then repeat with the giver gone. Verify balance, recipients, no duplicate result and no unresolved active pane. Medium complexity. Avoid a late response being associated with a different gift.

### ACCOUNT-63 | Low | Confirmed | Quality | The Result validator and its tests accept impossible combinations of action and status

Profile protocol. `studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau:11-30,89-127` describes a well-formed result and asserts valid before sending. It checks the type of action but accepts any text and validates targets independently of the action. `studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau:42-48,68-72` explicitly calls Buy with Sent a valid gift and Buy with targets a valid picker reply. Those five passing tests validate combinations the actual server does not intend to emit.

Trigger and evidence — A future response builder accidentally emits Buy with Sent for the current item. It passes both checks, including `studio/player/client/MoonPane.luau:521-530`. `studio/player/client/MoonPaneRules.luau:484-507` then treats the matching Buy as a sent gift. An Ok picker response without targets appears as an empty list at lines 471-480. This is a concrete blind spot in contract testing, not evidence that a current server sends such packets.

Direction — Express the legal variants by action and status and align the tested examples with real response builders.

Regression — Round-trip each actual result builder and reject crossed action, target and status combinations. Low to medium complexity. Retain valid failures without echoed item data and optional recipients for own purchases.

### ACCOUNT-64 | Low | Confirmed | Quality | The automatic cover path treats every tray as a lift tray

Work and NPC kitchen boundary. `studio/npc/Kitchen.luau:124-133,319,566` defines and writes a boolean lift on each Ticket. `studio/services/ServerScriptService/DalbitWork/Jobs.luau:174-184` checks `t.lift ~= nil` before calling unload. A non-riding Carry has false and passes this test. Manual pickup correctly uses `t.lift == true` in `studio/services/ServerScriptService/DalbitWork/JobPress.luau:231-234`. Both ignore any unload exception. Despite the concrete imports in `studio/services/ServerScriptService/DalbitWork/Work.server.luau:58-59,214-215`, `studio/services/ServerScriptService/DalbitWork/JobTypes.luau:34-36,78-81` models the Ticket as arbitrary values and KitchenModule as any, obscuring the shared field contract.

Trigger and impact — Have automatic cover take a stalled main-floor Carry. The lift owner receives a call for a tray that never boarded. `studio/npc/LifeClock.luau:193-199` currently protects the rack by independently checking aboard. No incorrect tray movement claimed. The two callers now rely on different preconditions, with an invisible call and swallowed errors on the fallback path. A future side effect in the lift owner would run for ordinary tickets.

Direction — Apply the kitchen's boolean contract consistently at this boundary and make a failed unload observable.

Regression — Extend the cover fixture at `studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau:611-680` with riding and non-riding Carry cases and a throwing fake, mirroring its manual unload checks at lines 466-488. Low complexity. Keep cover moving if the lift is unavailable.

- 06:23:54 UTC. Cross-checked the production settlement constructor, daily PhotoTaken producer search, locked role access, session ledger and goal save paths. Followed provisional buys and pending gifts through both the server Result path and the keyed pane's display override, and checked actual tray fields against the cover path. Rejected missing tray geometry as proof of lost food because TrayCarry.delivery has a plain fallback. A script check confirmed 249 unique coverage paths and passing path-and-line bounds for cited ranges so far. Continuing through remaining tool targeting, QA checks, final cross-checks and explicit gaps.

## Coverage changes at 06:23:54 UTC

Current totals are 169 deep, 80 sampled and 0 mechanical. Later rows supersede earlier depths for the same path. M represents the initial header or format inspection only.

```text
D studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau
D studio/services/ServerScriptService/DalbitWork/JobTypes.luau
```

### ACCOUNT-65 | Low | Confirmed | Quality | Server fixtures treat an empty mixer as a completed paid drink

Work bar contract. `studio/player/client/WorkPages.luau:169-184` gives an empty mixer no finish action and `studio/player/client/BarHud.client.luau:65-70` repeats “`#taps > 0`”. The one-ingredient minimum is missing from the paid completion path. `studio/services/ReplicatedStorage/DalbitWork/WorkArgs.luau:53-69,90-91` accepts an empty list, explicitly for free mixing in `studio/services/ReplicatedStorage/DalbitWork/tests/args.luau:98-106`. `studio/services/ServerScriptService/DalbitWork/WorkRequests.luau:107-122` dispatches it whenever clocked in and within limits. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:339-354,366-380,513-552` checks only the maximum and membership, calls served for a live order and credits the job even with no ingredients. `studio/services/ServerScriptService/DalbitWork/Work.server.luau:108-115` restarts the idle clock and sends a Job stat for pay.

Verification — The live-guest branch at `studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau:575-595` actually submits an empty list and asserts one done call, passed offline. That passing fixture entrenches an interaction the shipped panel cannot perform. The inconsistency matters for a future panel or client regressions. Wrong recipes still going out under `studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau:499-503` is intentional and distinct from mixing nothing.

Direction — Give paid completion the same minimum as the panel and keep free-mix initialization separate.

Regression — Exercise an empty and a one-tap mix for both guest and ticket. Expect no completion for empty and preserve Off grading and job credit for incorrect ingredients. Low complexity across JobPress and its fixture. Avoid changing the optional free-mix state.

- 06:26:34 UTC. Checked pickup semantics in `docs/detail-notes/61/mech-design.md:225-232` against JobRules, WorkGearRules and JobPress. Taking the oldest eligible main-floor Carry is intended. Bar prompt retention is explicit before the next slice in `studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau:420-441`. Dropped those leads. WorkArgs rejects sparse lists upstream of the bar handler, though paid empty completion is covered in ACCOUNT-65. Rechecked main, SHA, tracked status, 65 consecutive finding headers, directions and full-path citation line bounds. Context compression occurred during this last pass. No external waiting or blocked progress. Final coverage follows.

## Consolidated assignment coverage

169 deep, 80 sampled and zero mechanical-only. These 249 primary file depths supersede earlier snapshots. Dependency traces outside this inventory, including BarHud.client, shared Kit, NPC and food code, document integration only.

```text
D studio/player/client/WorkCard.luau
S studio/player/client/WorkClientNames.luau
D studio/player/client/WorkGoal.luau
D studio/player/client/WorkHoldPress.luau
D studio/player/client/WorkHud.client.luau
D studio/player/client/WorkHud.meta.json
S studio/player/client/WorkPages.luau
D studio/player/client/WorkPills.luau
D studio/player/client/WorkPrompts.luau
S studio/player/client/WorkSheet.luau
D studio/player/client/WorkState.luau
S studio/player/client/WorkSummary.luau
S studio/player/client/WorkSurface.luau
D studio/player/client/WorkTools.luau
D studio/player/client/WorkToolsAim.luau
D studio/player/client/WorkToolsMark.luau
D studio/player/client/WorkToolsPress.luau
D studio/player/client/WorkToolsRules.luau
D studio/player/client/WorkToolsStart.client.luau
D studio/player/client/WorkToolsStart.meta.json
D studio/player/client/WorkToolsWord.luau
S studio/player/client/WorkUi.luau
D studio/player/client/WorkView.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CardHold.meta.json
S studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau
D studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau
D studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau
D studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.meta.json
D studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau
D studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau
S studio/services/ReplicatedStorage/DalbitCeleb/tests/living.luau
D studio/services/ReplicatedStorage/DalbitGoals/FirstNightRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/FlightRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalMatch.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalRules.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalsConfig.luau
D studio/services/ReplicatedStorage/DalbitGoals/GoalsNames.luau
D studio/services/ReplicatedStorage/DalbitGoals/MilestoneRules.luau
S studio/services/ReplicatedStorage/DalbitGoals/tests/goals.luau
D studio/services/ReplicatedStorage/DalbitLine/LineConfig.luau
D studio/services/ReplicatedStorage/DalbitLine/LineHudRules.luau
S studio/services/ReplicatedStorage/DalbitLine/LineNames.luau
D studio/services/ReplicatedStorage/DalbitLine/LineRules.luau
D studio/services/ReplicatedStorage/DalbitLine/LineRush.luau
D studio/services/ReplicatedStorage/DalbitLine/LineSteps.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linehud.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linerules.luau
S studio/services/ReplicatedStorage/DalbitLine/tests/linesteps.luau
S studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau
D studio/services/ReplicatedStorage/DalbitProfile/DisplayRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlair.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.client.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFlairClient.meta.json
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.client.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxClient.meta.json
D studio/services/ReplicatedStorage/DalbitProfile/ProfileFxRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileGrantMemory.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileKinds.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshCache.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshNames.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileMultiplier.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileOwed.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfilePayments.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileRanks.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileResult.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileSections.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
D studio/services/ReplicatedStorage/DalbitProfile/ProfileUpgrades.luau
D studio/services/ReplicatedStorage/DalbitProfile/StoreRules.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/display.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/fx.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/grant_memory.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_cache.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/mesh_rules.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/meshes.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/parts.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_earn.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile_owed.luau
D studio/services/ReplicatedStorage/DalbitProfile/tests/profile_result.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/roles.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/store_rules.luau
S studio/services/ReplicatedStorage/DalbitWork/DeckRules.luau
D studio/services/ReplicatedStorage/DalbitWork/FrontConfig.luau
D studio/services/ReplicatedStorage/DalbitWork/FrontRules.luau
S studio/services/ReplicatedStorage/DalbitWork/JobRules.luau
D studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkArgs.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearNames.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkLocks.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkNames.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkPiping.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkPropsConfig.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkPropsRules.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau
D studio/services/ReplicatedStorage/DalbitWork/WorkViewRules.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/WorkKit.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/args.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/contract.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/decks.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/front.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/locks.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/team.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/work.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau
D studio/services/ServerScriptService/DalbitCeleb/Celeb.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebGrip.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebLookData.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPass.meta.json
D studio/services/ServerScriptService/DalbitCeleb/CelebPass.server.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPortraits.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau
S studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau
D studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/card.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/chef.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/data.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/grip.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/held.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/rules.luau
S studio/services/ServerScriptService/DalbitCeleb/tests/run.sh
S studio/services/ServerScriptService/DalbitCeleb/tests/runtime.luau
D studio/services/ServerScriptService/DalbitGoals/Goals.meta.json
D studio/services/ServerScriptService/DalbitGoals/Goals.server.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsContext.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDance.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsDanceWatch.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsFriends.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsRequests.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsSignals.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsText.luau
D studio/services/ServerScriptService/DalbitGoals/GoalsTypes.luau
S studio/services/ServerScriptService/DalbitGoals/tests/goals_run.luau
D studio/services/ServerScriptService/DalbitLine/Line.meta.json
D studio/services/ServerScriptService/DalbitLine/Line.server.luau
D studio/services/ServerScriptService/DalbitLine/LineRushLight.luau
D studio/services/ServerScriptService/DalbitLine/LineServerConfig.luau
D studio/services/ServerScriptService/DalbitLine/LineSession.luau
S studio/services/ServerScriptService/DalbitLine/tests/line_session.luau
D studio/services/ServerScriptService/DalbitProfile/DisplaySpare.luau
D studio/services/ServerScriptService/DalbitProfile/Displays.meta.json
D studio/services/ServerScriptService/DalbitProfile/Displays.server.luau
D studio/services/ServerScriptService/DalbitProfile/MomentQueue.luau
D studio/services/ServerScriptService/DalbitProfile/MomentRules.luau
D studio/services/ServerScriptService/DalbitProfile/Moments.luau
D studio/services/ServerScriptService/DalbitProfile/MomentsRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/Profile.meta.json
D studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileApi.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileConfig.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileGrant.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLeave.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLoad.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileOwedRun.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRequests.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRules.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileSaves.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileSignal.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileState.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileView.luau
D studio/services/ServerScriptService/DalbitProfile/ProfileWatch.luau
D studio/services/ServerScriptService/DalbitProfile/Store.luau
D studio/services/ServerScriptService/DalbitProfile/StorePasses.luau
D studio/services/ServerScriptService/DalbitProfile/StorePolicy.luau
D studio/services/ServerScriptService/DalbitProfile/StoreSaves.luau
D studio/services/ServerScriptService/DalbitProfile/StoreTypes.luau
D studio/services/ServerScriptService/DalbitProfile/tests/display_spare.luau
S studio/services/ServerScriptService/DalbitProfile/tests/moments.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_api.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_hooks.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_leave.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_requests.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_result_rules.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_roles.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_saves.luau
S studio/services/ServerScriptService/DalbitProfile/tests/profile_view.luau
S studio/services/ServerScriptService/DalbitProfile/tests/store.luau
S studio/services/ServerScriptService/DalbitWork/DeckHooks.luau
D studio/services/ServerScriptService/DalbitWork/DeckSeats.luau
D studio/services/ServerScriptService/DalbitWork/Decks.luau
D studio/services/ServerScriptService/DalbitWork/FrontBooths.luau
D studio/services/ServerScriptService/DalbitWork/FrontCoats.luau
D studio/services/ServerScriptService/DalbitWork/FrontJobs.luau
D studio/services/ServerScriptService/DalbitWork/FrontSeams.luau
D studio/services/ServerScriptService/DalbitWork/JobOffers.luau
D studio/services/ServerScriptService/DalbitWork/JobPress.luau
D studio/services/ServerScriptService/DalbitWork/JobStations.luau
D studio/services/ServerScriptService/DalbitWork/JobTypes.luau
D studio/services/ServerScriptService/DalbitWork/Jobs.luau
D studio/services/ServerScriptService/DalbitWork/LineHooks.luau
D studio/services/ServerScriptService/DalbitWork/LinePress.luau
S studio/services/ServerScriptService/DalbitWork/PlayerBody.luau
D studio/services/ServerScriptService/DalbitWork/TablesideHooks.luau
D studio/services/ServerScriptService/DalbitWork/TablesidePress.luau
D studio/services/ServerScriptService/DalbitWork/TablesideRules.luau
D studio/services/ServerScriptService/DalbitWork/Uniform.luau
D studio/services/ServerScriptService/DalbitWork/UniformJacket.luau
D studio/services/ServerScriptService/DalbitWork/Work.meta.json
D studio/services/ServerScriptService/DalbitWork/Work.server.luau
D studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
D studio/services/ServerScriptService/DalbitWork/WorkClocks.luau
D studio/services/ServerScriptService/DalbitWork/WorkGear.luau
D studio/services/ServerScriptService/DalbitWork/WorkGearPlan.luau
D studio/services/ServerScriptService/DalbitWork/WorkHost.luau
S studio/services/ServerScriptService/DalbitWork/WorkPaths.luau
D studio/services/ServerScriptService/DalbitWork/WorkProps.luau
D studio/services/ServerScriptService/DalbitWork/WorkPropsCues.luau
D studio/services/ServerScriptService/DalbitWork/WorkPropsParts.luau
D studio/services/ServerScriptService/DalbitWork/WorkRemotes.luau
D studio/services/ServerScriptService/DalbitWork/WorkRequests.luau
D studio/services/ServerScriptService/DalbitWork/WorkShifts.luau
D studio/services/ServerScriptService/DalbitWork/WorkState.luau
D studio/services/ServerScriptService/DalbitWork/WorkTeam.luau
D studio/services/ServerScriptService/DalbitWork/WorkView.luau
D studio/services/ServerScriptService/DalbitWork/WorkWatch.luau
S studio/services/ServerScriptService/DalbitWork/tests/deckseats.luau
S studio/services/ServerScriptService/DalbitWork/tests/jobpress.luau
S studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau
S studio/services/ServerScriptService/DalbitWork/tests/tableside.luau
S studio/services/ServerScriptService/DalbitWork/tests/work_lifetime.luau
S studio/services/ServerScriptService/DalbitWork/tests/workaccess.luau
S studio/services/ServerScriptService/DalbitWork/tests/workgearplan.luau
```

## Hand-off and evidence limits

Profile.server owns player sessions and exposes the account through ProfileApi. Store, ProfileSaves and the payment rules separate pending intent from durable settlement. Goals owns game progress but persists a whole section through the profile, and Work owns shifts and emits their job events. Kitchen, Service and StaffBus determine when a physical job is still live. A current local session, a valid action, a correct published view and a successful persistent write are separate claims throughout this review.

The four High findings concern the unavailable gift flow (01), blocked NIGHT sequence (05), rejected role unlock surviving reconciliation (16, strong evidence) and cross-session progress loss (17). Overall 4 High, 44 Medium and 17 Low. By category 20 bugs, 23 reliability, 14 performance and 8 quality. Of the 65 findings, 56 are confirmed in source or offline behavior and 9 carry strong evidence with stated conditions.

Focused read-only checks are recorded in the log. Coverage S includes partial reads and exercised fixtures. I did not run the full suite or fixture generation that needs writes. No Studio, network, live payment, deployed account, real server transfer, simultaneous player or profiler observations. Operation counts and asymptotic comparisons denote work traced in source. They are not measured frame times or savings. Active product IDs and payment rollout are separate from the latent risks documented here. The report is my only write.

- 06:27:22 UTC. End of active review, 2026-12-26. Verified 249 distinct consolidated paths, no missing files, 65 directions and regression or measurement entries, and a maximum progress interval of 233 seconds. Branch and tracked files unchanged.
