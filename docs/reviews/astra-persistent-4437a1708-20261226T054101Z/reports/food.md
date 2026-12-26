# Food, tableside and bars review

Start UTC 2026-12-26T05:42:35Z. Earliest completion UTC 2026-12-26T06:27:35Z (+2700s).
Assignment — food, tableside and bars on main 4437a1708.

**05:44:01 UTC** Confirmed main HEAD 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78, no tracked differences. The 364 inventory paths total 114,178 lines including 24,228 generated FoodMeshes lines. Read role, rules, section 31 and applicable brief decisions. Traced TablesideVisit.take into DalbitWork/TablesidePress.press and Service.take. Rejected an over-quota take lead because the caller settles immediately after a successful take. Following competing workers and FoodGrillFor.watch next. Tower service, kitchen and tabs, tools, clients and test coverage remain.

### FOOD-01 | Medium | Confirmed | Bug | A second diner opening MENU can leave REQUEST GRILL disabled for the first diner

**Subsystem and path.** In `studio/services/ServerScriptService/DalbitFood/FoodGrillFor.luau:75-80,107-110,141-146`, `watch` sends only `d.send(player, key, chipOf(key))` but records `watched[key] = chipOf(key)` for the whole table. The periodic broadcast runs only if `chipOf(key) ~= last`. `studio/services/ServerScriptService/DalbitFood/Food.server.luau:361-370,435-437,450` wires that watcher to menu opens, seated players and the food tick. `studio/services/ServerScriptService/DalbitFood/MenuServer.luau:199-205,232-241` targets one player. `studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau:140-153,340-345` retains `grillAt[key]` and blocks both the button and its action on OrderFirst.

**Reproduction and impact.** A and B sit together. A opens MENU before there is meat and gets OrderFirst. A meat plate lands, then B opens MENU before the next food tick. B gets Request. A should also be able to ask for service. Instead B's private update consumes the state transition for the table, so A stays blocked until another state change or reopening MENU. This follows the three assignments and comparisons above. I ran `luau studio/services/ServerScriptService/DalbitFood/tests/food_grillfor.luau` (8 passed). Its watch case at lines 163–176 lacks a second open between load change and tick.

**Direction and regression.** Keep the last table broadcast distinct from a private initial send. Exercise the two-open sequence and assert both clients get the update, with no repeat on an unchanged tick. Small change confined to FoodGrillFor. Preserve seated-only fan-out and first-open delivery.

### FOOD-02 | Medium | Confirmed | Reliability | Staff can accept a grill prompt for a visit another worker already owns

**Subsystem and path.** `studio/services/ServerScriptService/DalbitWork/TablesidePress.luau:87-101,154-168` uses `open[key] == true or TablesideHooks.offerable(p.player, key)` even for a held job. `studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau:131-159` checks a diner and `onGrill > 0`, then installs `held[user]` before the queue claim. `studio/services/ServerScriptService/DalbitFood/FoodTableside.luau:86-89` accepts an open request or a successful post. A repost returns the incumbent job at `studio/npc/TableJobs.luau:71-75`. `studio/npc/Service.luau:216-232` requires `job.staff == nil` to take it. The failed claim only logs. `studio/services/ServerScriptService/DalbitWork/JobPress.luau:114-122` stops visits only for `p.grill ~= nil`, which is set on success at TablesidePress lines 60–64.

**Reproduction and impact.** Put a piece on an occupied grill. Have staff A take GRILL FOR GUESTS while another on-shift worker B is nearby. B still gets the offer through `studio/services/ReplicatedStorage/DalbitWork/JobRules.luau:432-437,541`. Pressing it cannot acquire the job. B receives no visit controls and the food side retains B's player record until a later start or table clear (TablesideVisit lines 89–96, 150, 221–225). No evidence of duplicate payout. I traced this against the actual queue, then ran the existing `luau` tests in server and replicated DalbitTableside (12 and 6 passed). The stand-in seam omits contention.

**Direction and regression.** Distinguish a busy grill from an unrequested grill and unwind a failed claim. Check two workers and an NPC incumbent, including release and re-offer. Moderate integration across Work offers, queue ownership and TablesideVisit. Preserve unrequested visits at unclaimed grills.

**05:46:43 UTC** Followed the queue, menu fan-out and DalbitTableside into JobRules, TableJobs and Service. First two findings above. Direct Luau runs of food_grillfor, tableside_visit and tablesiderules passed 8, 12 and 6 cases. In DalbitBars traced seating, mixed tickets and the tower. Rejected duplicate tower-on-food-lane because BarRules.trayOf checks tray.items.Drink, and replacement of an existing tower is explicit. Checking placement and order tally separately. Bar tests use a temporary-file bundler so I am inspecting them without running that wrapper.

### FOOD-03 | Medium | Strong evidence | Bug | Champagne tower and the other drinks can occupy the same counter space

**Subsystem and path.** `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:151-160,203-213,251-265,351-372` excludes the tower root from raycasts, passes an empty occupancy list to `BarRules.spots` when placing the tower at a seat without a booth marker, and calls `takenOf(folder)` for ordinary drinks. That reads only TableItems. A tower is a separate server model. `studio/services/ServerScriptService/DalbitBars/BarModels.luau:54-63` builds the tray out to `r + t.Rim`, wider than the radius passed to spots. `studio/services/ServerScriptService/DalbitBars/BarRules.luau:203-220,230-243` starts both at zero lateral offset with `math.min(d0 + 2 * r, (d0 + d1) / 2)`.

**Reproduction and impact.** At an unobstructed ECLIPSE service bar stool order a tower with an ECLIPSE cocktail. Both are legal there (`studio/services/ReplicatedStorage/DalbitFood/MenuData.luau:111-115,312,335` and `studio/build/Kit.luau:15549-15555,15581-15588`). A three-stud counter with the front overhang comes from `studio/build/Plan.luau:841,844`, `studio/build/Build/ZonesLowerBars.luau:138-146,209-218,258-273` and `studio/build/Build/Fitout.luau:2144-2153`. For a three-stud usable run, the two centre depths from its near edge are 1.5 and 0.392. Their 1.108-stud separation is less than the tray radius alone (about 1.315), so the glass foot lands inside the tray instead of on a clear spot. Dimensions follow `studio/build/Kit.luau:2736,2872,3287-3288,3599,3619,3624,15115-15124,15229,15593-15599,15621-15624,15708` and `studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau:425-426`. This is a geometry calculation, with the actual raycast run and appearance unverified. It also applies across successive orders.

**Direction and regression.** Reserve the full tower footprint in the same occupancy calculation as the glasses, in either delivery order. Exercise a flat service counter and marked booth with a mixed delivery and a replacement. Moderate work in bar placement. Preserve the existing tower host workflow and overflow route.

### FOOD-04 | Medium | Confirmed | Bug | A moved glass can still change the old table's bond

**Subsystem and path.** `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:166-177` transfers the diner's drinks even while others stay. `studio/services/ServerScriptService/DalbitFood/FoodLay.luau:226-228` does `entry.Parent = world.tableFolder(toKey)`. The glass signal in `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:111-139` calls `onGone()` only when `parent == nil`. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:111-148,180-192` captures the original key in `onFill(key, watch, fill)`, only adds missing watches in sync, and keeps the original table live if anyone still has a meal there. The destination adds a second watcher for the same glass.

**Reproduction and impact.** Have two diners with a watched glass on table A. The glass owner switches to B with a personal drink while the second diner stays at A. After a food pass empty the glass at B, then refill within the window or let the window expire. Both tables now react to one glass and can gain or lose bond toward CHECK at `studio/services/ServerScriptService/DalbitFood/BondRules.luau:57-66,79-87,102-104`. The old table should no longer be responsible for that refill. A pending empty timer can also incorrectly charge A after a transfer. The single-callback stand-in at `studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau:45-46,95-99,200-212` tests removal, not simultaneous observers after a live reparent.

**Direction and regression.** Transfer or retire the prior glass watch and pending timer when its table changes. Check a non-nil reparent across two active tables, including a later clear and a carried glass returning to the same table. Moderate scope in FoodBond and its world adapter. Keep intentional carry monitoring intact.

### FOOD-05 | High | Confirmed | Bug | A bar CHECK can spend a held grill meal's bond entitlement

**Subsystem and path.** `studio/services/ServerScriptService/DalbitFood/FoodFollow.luau:69-73` selects the Tab slot while the player's grill place holds. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:551-567,651-666` keeps the two records separate and assigns the serving to the relevant record. `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:198-220` checks the record at the requested key, then calls `tablets.checked(player, key, meals.mealIdOf(player))`. That last function reads only `meals[player]` and its served count (FoodMeals lines 740–745). `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:291-293` and `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:204-214` pay the supplied table's score and deduplicate by the supplied meal id.

**Reproduction and impact.** A diner with a served grill meal visits a staffed bar during the hold. A positive bar bond paid at CHECK uses the grill meal id. On returning to that same grill, the diner's CHECK sees `paid[player.UserId] == mealId` and pays zero even if the grill has a larger bond. Conversely a served bar tab alongside an unserved grill has a nil payment id. Each player's own CHECK should pay the relevant table's bond under brief 74 item 26. This is a deterministic record mismatch in the payment path, conditional on successful grant and positive bond. No player account was touched.

**Direction and regression.** Bind eligibility and idempotence to the record being checked. Test a held grill and a served bar tab with different scores, both CHECK orders, retry, and promotion or fold. Moderate integration risk with FoodState.fold and the profile grant identity. Preserve once-only payment for each eligible record.

### FOOD-06 | Medium | Confirmed | Bug | CHECK totals omit wraps and PERFECT pieces that earn no new reward

**Subsystem and path.** Brief 74 items 13 and 27 call for wraps with newly discovered classics marked and the table's PERFECT pieces. `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:117-142,166-179` increments `tally.perfect` only for a Play grant with the PERFECT prefix and appends only `{ title = name, classic = true, new = true }` from wrap grants. `studio/services/ServerScriptService/DalbitFood/FoodWraps.luau:92-118` skips free and known wraps, while `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:710-722` refuses further reward ids at the cap. `studio/services/ServerScriptService/DalbitFood/EatMoments.luau:76-93` still recognizes the actual PERFECT bite. `studio/services/ReplicatedStorage/DalbitFood/MealSummaryRules.luau:41-51` renders an empty list as zero and already supports the distinction between an ordinary wrap and a new classic.

**Reproduction and impact.** Eat an already-discovered classic and a freestyle wrap during a meal with no new discoveries. CHECK says zero wraps. Eat one more PERFECT piece after the payment cap and the summary stops at the cap even while the feedback continues. The server writer reports reward receipts as dining totals. I inspected `studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau:242-255`, which injects grants and cannot distinguish the two.

**Direction and regression.** Count qualifying first bites independently of payment, with discovery as a marker. Exercise repeat, free and new wraps and a post-cap PERFECT bite in one summary while holding private MOON to its grant ledger. Moderate scope spanning EatMoments and FoodSummary. Avoid counting multiple bites of the same piece.

**05:49:48 UTC** Traced check and move through FoodMeals, FoodHooks, FoodBondWorld, FoodSummary, FoodMoves and EatMoments. A held grill meal and a bar tab are separate, but CHECK payment selects the grill id regardless of the key. Rejected the theory that the table summary publishes private MOON in its shared attribute because the writer supplies zero and uses a separate remote. Cross-checked Tables.syncPlaces against Kit.tabletPlace and constructors. Investigating the lifetime of abandoned bar orders. Remaining focus includes tool state, grill geometry, client input, startup, tests and cost counts.

### FOOD-07 | High | Confirmed | Bug | Bar anchors miss Open classification and keep abandoned orders indefinitely

**Subsystem and path.** Brief 22 item 44 (`docs/prompts/22-6b1-food-loop.md:624-650`) identifies the open counters and ECLIPSE seating, shared ordering in reach and clearing after vacancy. `studio/build/Build/ZonesLowerBars.luau:138-146,301-305` and `studio/build/Build/Service.luau:1532` construct anchors through `studio/build/Kit.luau:13112-13132`, which writes Place, Key, title and optional Tablet but omits `TP.ClassAttribute`. The ECLIPSE seats share `Eclipse_1` (Kit lines 15549–15555). I searched the runtime and builders for `ClassAttribute`, `TabletPlaceTag`, `tabletPlace(` and the tag literal. The tablet model gets a derived class, but the anchor doesn't. `studio/services/ServerScriptService/DalbitFood/Tables.luau:690-711,726-741` reads the missing value and does `return C.Assigned`. This excludes standing orders outside membership (lines 418–431,565–581).

**Reproduction and impact.** Order full drinks at the ECLIPSE service bar and leave without drinking. The normal grill clear runs only over `Tables.all()` (grill `entries` only, Tables lines 214–245,336–343 and `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-171`). `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:482-489,513-524` collects only Open or set-down keys for vacancy clearing. CHECK clears only finished entries (`studio/services/ServerScriptService/DalbitFood/FoodLay.luau:234-247`), and `studio/npc/LifeTidy.luau:2-8` handles empties. Full drinks therefore survive the vacancy window and count for later customers through `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:320-345,368-377`. At a single seated diner's cap, a later solo diner can see TABLE FULL without ordering anything. The scope is the reproducible construction path on disk. Any manually tagged live anchors are unverified.

**Direction and regression.** Represent the actual Open surfaces and their reach, delivery and vacancy boundaries in the anchor contract. Check standing and seated users, a vacant counter with full drinks and a distant occupied booth, and the Assigned lounge exception using built registration data. Larger change involving build, Tables, Bars and FoodTablets. A flag on the entire zone would collapse distinct surfaces onto one counter.

### FOOD-08 | Medium | Confirmed | Performance | The order counter rescans every player and every table entry per diner on every food tick

**Subsystem and cost path.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:426-450` calls `meals.step(t)` at `T.Tick` (0.5 s nominal in `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051`). `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:467-480,603-613` publishes for every diner regardless of menu visibility. The ticket tally is shared, but `counts` calls `heldAt` and `awayAt` before comparing the change signature (lines 320–345,358–377,386–399). For each non-Open diner `for _, other in Players:GetPlayers()` invokes `Setting.placeOf`, which scans `for key, s in states do` at `studio/services/ServerScriptService/DalbitFood/Setting.luau:1284-1291`. Each diner also allocates a new entry list, attribute records and grouping map for the same table (`studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:228-240`, `studio/services/ServerScriptService/DalbitFood/TableHolds.luau:79-111`).

**Frequency and evidence.** For D non-Open diners, P players and S active setting states this is D × P owner lookups per pass, worst case D × P × S ownership probes. Six diners at one table with P = 30 yield 180 lookups per tick, with the same held entries grouped six times and unchanged output suppressed only afterward. These are control-flow counts, not measured runtime. The extra work occurs even if nobody orders.

**Direction and verification.** Derive away counts once per settled pass and group held counts by key and owner once per occupied table. Preserve fresh admission reads between passes. Moderate work in FoodMeals and TableHolds. Compare calls, allocations and equal published counts for a shared table with a seated owner, an away owner and a seat transfer. A persistent cache would need invalidation across consumption, delivery and moves.

### FOOD-09 | High | Confirmed | Bug | A new party can inherit the checked-out party's bond and meal totals

**Subsystem and path.** Brief 22 item 41 ends a checked visit on standing if no further order was placed. `studio/services/ServerScriptService/DalbitFood/Setting.luau:1329-1342` and `studio/services/ServerScriptService/DalbitFood/PlaceRules.luau:75-77,86-93` release the place. `studio/services/ServerScriptService/DalbitFood/FoodSittings.luau:142-158` clears the now-empty table. But `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:460-463,531-536` uses `FoodFollow.holdFor(atPlace, open, T.SittingGrace, Kit.Food.Place.Hold)` regardless of CHECK or whether any place remains. The grill case always gets Hold (`studio/services/ServerScriptService/DalbitFood/FoodFollow.luau:58-60`). Hold is 180 s, versus 5 s sitting grace (`studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051-1053,1071`).

**Reproduction and impact.** A sole diner has a served dish and positive table bond. They CHECK, stand, and remain in the server without taking another seat. After the first sitting clears and before 180 s, a new diner starts a meal there. The former diner remains in `st.meals`, so `studio/services/ServerScriptService/DalbitFood/FoodState.luau:124-135` still emits the old key to `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:285`. The old bond and toasts never drop. A new served diner can receive that bond on CHECK, with old dishes included by `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:166-182`. A fresh party should start with fresh totals. This concerns table state even if an individual meal is intentionally kept for late credit.

**Direction and regression.** Decouple a departed player's remaining meal credit from membership of the live sitting. Exercise two successive parties with a checked diner who stays connected. Verify a genuine unchecked hold, post-CHECK reorder and carried item still retain the intended state. Moderate cross-module lifetime change involving FoodMeals, FoodState and summary readers.

**05:53:38 UTC** Traced release and sitting expiry into FoodState.heldKeys and grant publication. Inactive diners remain a payment and reporting input after table clear. Surveyed all 364 headers and ran 16 additional direct Luau scripts (19 so far, all exit 0). Registry tests supply Open in stand-ins, missing its construction. Investigating per-tick surface scans and client hand loops.

### FOOD-10 | Medium | Confirmed | Performance | Every half second the server compares the empty ledge registry quadratically

**Subsystem and path.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:426-450` calls `syncPlaceTablets` then `notes` each pass (Tick 0.5 in `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051`). `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:295-301,482-496,513-525,531-537` retains a clear record even for empty surfaces and looks each one up with `table.find(open, key)`. The array is itself built by repeated `table.find(keys, key)` in `studio/services/ServerScriptService/DalbitFood/TableWatch.luau:95-102`. The registry has already rejected duplicate keys and conflicts with places. It materializes and sorts the keys three times per pass, including `studio/services/ServerScriptService/DalbitFood/LedgeSpots.luau:57-65` and twice in FoodTablets. See `studio/services/ServerScriptService/DalbitFood/Tables.luau:256-284,769-793`.

**Evidence and impact.** With Life active and an unchanged registry of N bare ledges, the two searches alone inspect N(N−1)/2 + N(N+1)/2 = N² array positions after warm-up, before adding Open places. The two full radius-9 rings alone imply 2 × ceil(2π × 9 / 2) = 58 tagged segments at minimum (`studio/build/Plan.luau:159-160`, `studio/build/Build/ZonesClub.luau:587-590`, `studio/build/Build/Fitout.luau:1848-1868`, `studio/build/Kit.luau:3280-3281,13139-13157`). Thus even 58 static keys entail 3,364 comparisons/pass, roughly 6,728/s nominal, independent of active diners. Counts are modeled, no elapsed-time claim.

**Direction and measurement.** Share one sorted array per refresh and build its membership set once. Retain ordered iteration and detect added, moved and removed anchors. Small to moderate refactor across the three consumers, trading O(N) transient membership storage for linear membership work. Compare pass time, allocations and comparison counts at 58 and 116 keys with all surfaces empty, then remove a ledge with a pending job and verify cancellation.

### FOOD-11 | Medium | Confirmed | Performance | Serving one glass can rebuild the server's player list hundreds of times

**Subsystem and path.** A tray with no front spot goes from `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:389-403` to `studio/services/ServerScriptService/DalbitFood/SeatServe.luau:243-271,284-325`. The per-lay sight config is only `{ AgentHeight = Kit.Npc.AgentHeight, FloorExclude = bodies() }`. Every downward hit then calls `NpcWalk.sees` (`studio/npc/NpcWalk.luau:240`, `studio/npc/NpcCast.luau:120-122,145-148,242-246`). With no Tick or Manners, `studio/npc/CastFilter.luau:56-67,80-102,123-139,150-161` computes age 0, so even immediately repeated rays enumerate all players, rebuild character/root arrays and usually rebuild filter arrays and params. SeatServe already collected these bodies at lines 101-116.

**Cost and reproduction.** `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:322-335,406-435` visits the whole radius when it sees a floor but no high enough surface. At Reach 12 and Step 1 (`studio/build/Plan.luau:885`, `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1196`, `studio/build/Kit.luau:13792-13804`), summing i²+j² ≤ 144 gives 441 points. A flat floor hit at each means 441 player snapshots before floor placement, 8,820 player visits with 20 players. A single handoff can even invoke the tablet search after removing the only remaining piece. These are conditional operation counts per fallback tray, O(players × (Reach/Step)²) before finer probes, not measured times.

**Direction and measurement.** Reuse one bounded snapshot/filter for the synchronous lay, skip empty searches, and count GetPlayers calls, casts and time on repeated no-top lounge deliveries with 1 and 20 players. Retain sight blocking and dynamic body exclusion. Small to moderate work coordinated with CastFilter's lifetime rules. Sharing across deliveries without invalidation risks stale characters.

**05:56:20 UTC** Followed FoodTray.setDown through TrayCarry and Bars.server into SeatServe, NpcWalk.sees, NpcCast and CastFilter. Rejected a missing bar delivery lead because Bars independently consumes Delivered. Confirmed repeated per-ray player snapshots, distinct from static ledge scans. Read server menu guards and gift validation. An additional 11 direct server scripts and 41 replicated Food scripts passed (71 directly invoked scripts total). Bundled scripts requiring temporary files remain unrun. Next focus is tool ownership, character teardown and menu state. Review continued through the first automatic context compaction at approximately 05:52–05:53 UTC.

### FOOD-12 | Medium | Confirmed | Reliability | A failed Tool rebuild on respawn permanently consumes the carried item

**Subsystem and path.** Brief 37 answers 10, 19 and 77 retain carried food through resets until a player consumes, returns or drops it or leaves. `studio/services/ServerScriptService/DalbitFood/ToolServer.luau:363-370` waits for the Backpack and calls `tools.reissue(player)`. In `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:298-305,440-446,773-783,836-842`, a failed model or thrown constructor becomes nil, and both reissue and repair then call `finished(carried)`. That calls `world.consume`, ultimately `TableItems.remove(entry)` in `studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau:869-875`. A missing model or primary part explicitly returns nil at lines 624-644 and in `studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:297-305,391-405`. The wait-for-Backpack timeout itself takes a different branch and does not consume food.

**Reproduction and impact.** Carry a partially filled glass and reset. Have the copy builder return no primary part once during reissue, then recover. The authoritative carried entry is gone before a second rebuild can use it. The source confirms the failure handling, not the rate of model failures. `studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau:413-438,911-921` passed with the rest of that 50-case script, but checks successful reissue and hand clearance only.

**Direction and regression.** Keep the carried entry and restore its Tool on a bounded later retry, checking owner, character and existing Tool before publishing it. Moderate change in ToolActs and ToolServer, with duplicate tools and stale retries on logout as risks. Inject a single constructor failure in the respawn case and verify exactly one restored Tool, unchanged fill, and no lost capacity.

## Coverage ledger

The level at the start of each row is kept current as work progresses. D indicates a deep trace of relevant behavior, S indicates selected sections or focused direct test execution, M indicates mechanical header and pattern screening. The chronological notes below track further work.

```text
D studio/services/ReplicatedStorage/DalbitBars/TowerClient.client.luau
D studio/services/ReplicatedStorage/DalbitBars/TowerClient.meta.json
D studio/services/ReplicatedStorage/DalbitFood/AwayRing.luau
S studio/services/ReplicatedStorage/DalbitFood/AwayRingGui.luau
D studio/services/ReplicatedStorage/DalbitFood/AwayTimer.luau
D studio/services/ReplicatedStorage/DalbitFood/BiteMomentLink.luau
D studio/services/ReplicatedStorage/DalbitFood/BiteRules.luau
D studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau
D studio/services/ReplicatedStorage/DalbitFood/CarryView.luau
S studio/services/ReplicatedStorage/DalbitFood/ColourMemo.luau
S studio/services/ReplicatedStorage/DalbitFood/DiningArt.luau
S studio/services/ReplicatedStorage/DalbitFood/DiningComponents.luau
S studio/services/ReplicatedStorage/DalbitFood/DiningLayout.luau
S studio/services/ReplicatedStorage/DalbitFood/DiningPage.luau
S studio/services/ReplicatedStorage/DalbitFood/DiningWindow.luau
D studio/services/ReplicatedStorage/DalbitFood/DropRules.luau
S studio/services/ReplicatedStorage/DalbitFood/EatDepthNames.luau
S studio/services/ReplicatedStorage/DalbitFood/EatFxClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/EatFxClient.meta.json
D studio/services/ReplicatedStorage/DalbitFood/EatFxRules.luau
D studio/services/ReplicatedStorage/DalbitFood/EatMomentFx.luau
S studio/services/ReplicatedStorage/DalbitFood/EatWord.luau
D studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau
D studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodDishes.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodDrinks.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeat.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshKeys.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshNames.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshRules.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodModelKit.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodPot.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodRecipes.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodSides.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodTone.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodWorldText.luau
D studio/services/ReplicatedStorage/DalbitFood/FullLook.client.luau
S studio/services/ReplicatedStorage/DalbitFood/FullLook.meta.json
D studio/services/ReplicatedStorage/DalbitFood/FullRules.luau
D studio/services/ReplicatedStorage/DalbitFood/Grill.luau
S studio/services/ReplicatedStorage/DalbitFood/GrillChef.luau
D studio/services/ReplicatedStorage/DalbitFood/GrillCuts.luau
S studio/services/ReplicatedStorage/DalbitFood/GrillFlare.luau
D studio/services/ReplicatedStorage/DalbitFood/GrillGrate.luau
D studio/services/ReplicatedStorage/DalbitFood/GrillPiece.luau
D studio/services/ReplicatedStorage/DalbitFood/Hand.luau
S studio/services/ReplicatedStorage/DalbitFood/HandAim.luau
D studio/services/ReplicatedStorage/DalbitFood/HandArm.luau
S studio/services/ReplicatedStorage/DalbitFood/HandArmRules.luau
D studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/HandClient.meta.json
D studio/services/ReplicatedStorage/DalbitFood/HandCompany.luau
S studio/services/ReplicatedStorage/DalbitFood/HandGhost.luau
D studio/services/ReplicatedStorage/DalbitFood/HandGlow.luau
D studio/services/ReplicatedStorage/DalbitFood/HandIntent.luau
D studio/services/ReplicatedStorage/DalbitFood/HandInterp.luau
D studio/services/ReplicatedStorage/DalbitFood/HandOutline.luau
D studio/services/ReplicatedStorage/DalbitFood/HandRig.luau
D studio/services/ReplicatedStorage/DalbitFood/HandRules.luau
D studio/services/ReplicatedStorage/DalbitFood/HandScene.luau
S studio/services/ReplicatedStorage/DalbitFood/HandSeatArm.luau
D studio/services/ReplicatedStorage/DalbitFood/HandStand.luau
S studio/services/ReplicatedStorage/DalbitFood/HandTap.luau
D studio/services/ReplicatedStorage/DalbitFood/HandTarget.luau
D studio/services/ReplicatedStorage/DalbitFood/HandTools.luau
D studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau
S studio/services/ReplicatedStorage/DalbitFood/Hotbar.meta.json
S studio/services/ReplicatedStorage/DalbitFood/HotbarItem.luau
D studio/services/ReplicatedStorage/DalbitFood/HotbarModel.luau
S studio/services/ReplicatedStorage/DalbitFood/HotbarMoment.luau
D studio/services/ReplicatedStorage/DalbitFood/HotbarRing.luau
D studio/services/ReplicatedStorage/DalbitFood/HotbarRingPath.luau
S studio/services/ReplicatedStorage/DalbitFood/HotbarRules.luau
S studio/services/ReplicatedStorage/DalbitFood/HotbarSlot.luau
S studio/services/ReplicatedStorage/DalbitFood/InputGate.luau
D studio/services/ReplicatedStorage/DalbitFood/Interact.luau
S studio/services/ReplicatedStorage/DalbitFood/MealCard.luau
D studio/services/ReplicatedStorage/DalbitFood/MealCardClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/MealCardClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/MealCardRules.luau
S studio/services/ReplicatedStorage/DalbitFood/MealPages.luau
S studio/services/ReplicatedStorage/DalbitFood/MealSummaryRules.luau
D studio/services/ReplicatedStorage/DalbitFood/MenuBasket.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuCard.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuCardFood.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuCardLayout.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuCardModel.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuCardText.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuChrome.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuData.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuGlyphs.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuIcons.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuLayout.luau
D studio/services/ReplicatedStorage/DalbitFood/MenuNavigation.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuOrderRules.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuOrders.luau
D studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuPanel.meta.json
S studio/services/ReplicatedStorage/DalbitFood/MenuParts.luau
D studio/services/ReplicatedStorage/DalbitFood/MenuReceipt.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuRemotes.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuSend.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuShell.luau
D studio/services/ReplicatedStorage/DalbitFood/MenuState.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuTabs.luau
S studio/services/ReplicatedStorage/DalbitFood/MenuView.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderBar.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderBarDraw.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderBarRules.luau
D studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/OrderRowFit.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderRowIcon.luau
S studio/services/ReplicatedStorage/DalbitFood/OrderRowRules.luau
D studio/services/ReplicatedStorage/DalbitFood/OrderRowView.luau
S studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau
S studio/services/ReplicatedStorage/DalbitFood/PlaceCard.luau
D studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/PlaceClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/PlaceWords.luau
S studio/services/ReplicatedStorage/DalbitFood/PlaceWorldText.luau
D studio/services/ReplicatedStorage/DalbitFood/Scope.luau
D studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/ServiceRings.luau
S studio/services/ReplicatedStorage/DalbitFood/SettingModels.luau
S studio/services/ReplicatedStorage/DalbitFood/SettingRecipes.luau
D studio/services/ReplicatedStorage/DalbitFood/Spots.luau
D studio/services/ReplicatedStorage/DalbitFood/Stew.luau
S studio/services/ReplicatedStorage/DalbitFood/SummaryRows.luau
D studio/services/ReplicatedStorage/DalbitFood/TableDetail.luau
D studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.meta.json
D studio/services/ReplicatedStorage/DalbitFood/TableItems.luau
S studio/services/ReplicatedStorage/DalbitFood/TabletDraw.luau
S studio/services/ReplicatedStorage/DalbitFood/TabletFace.luau
S studio/services/ReplicatedStorage/DalbitFood/TabletLayout.luau
S studio/services/ReplicatedStorage/DalbitFood/TabletScreen.luau
D studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.meta.json
D studio/services/ReplicatedStorage/DalbitFood/TabletsWatch.luau
S studio/services/ReplicatedStorage/DalbitFood/ToolAnim.luau
S studio/services/ReplicatedStorage/DalbitFood/ToolAnimPlayer.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolHit.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolNames.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolReact.luau
D studio/services/ReplicatedStorage/DalbitFood/ToolRules.luau
S studio/services/ReplicatedStorage/DalbitFood/WorkStandDown.luau
S studio/services/ReplicatedStorage/DalbitFood/WrapBookLayout.luau
D studio/services/ReplicatedStorage/DalbitFood/WrapBookView.luau
S studio/services/ReplicatedStorage/DalbitFood/WrapPicture.luau
D studio/services/ReplicatedStorage/DalbitFood/WrapRules.luau
D studio/services/ReplicatedStorage/DalbitFood/WrapsClient.client.luau
S studio/services/ReplicatedStorage/DalbitFood/WrapsClient.meta.json
S studio/services/ReplicatedStorage/DalbitFood/WrapsTab.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/awayring.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/bite_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/carryview.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/colourmemo.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/dininglayout.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/diningmatrix.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/drop_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/eat_fx_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/foodactrules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshkeys.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/foodmeshrules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py
S studio/services/ReplicatedStorage/DalbitFood/tests/foodtone.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/full_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/grill.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/grill_v2.luau
D studio/services/ReplicatedStorage/DalbitFood/tests/hand.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hand_arm_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hand_company.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hand_ghost.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hand_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hand_stand.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_item.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_moment.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/input_gate.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/interact.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/meal_card_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/meal_summary.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/mealpages.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menu.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menubasket.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menucard.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menulayout.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menunavigation.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/menuview.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/order_row_fit.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/orderbar.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/partyclient.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/placewords.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/spots.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/stew.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tabletlayout.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tabletscreen.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tool_anim.luau
D studio/services/ReplicatedStorage/DalbitFood/tests/tool_hit.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tool_intent.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tool_react.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/tool_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/work_stand_down.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/wrap_rules.luau
S studio/services/ReplicatedStorage/DalbitFood/tests/wrapbook_layout.luau
D studio/services/ReplicatedStorage/DalbitTableside/TablesideConfig.luau
D studio/services/ReplicatedStorage/DalbitTableside/TablesideNames.luau
D studio/services/ReplicatedStorage/DalbitTableside/TablesideRules.luau
D studio/services/ReplicatedStorage/DalbitTableside/tests/tablesiderules.luau
D studio/services/ServerScriptService/DalbitBars/BarModels.luau
D studio/services/ServerScriptService/DalbitBars/BarRules.luau
D studio/services/ServerScriptService/DalbitBars/Bars.server.luau
D studio/services/ServerScriptService/DalbitBars/Tower.luau
S studio/services/ServerScriptService/DalbitBars/tests/rules.luau
S studio/services/ServerScriptService/DalbitBars/tests/run.sh
S studio/services/ServerScriptService/DalbitBars/tests/tower.luau
D studio/services/ServerScriptService/DalbitFood/BondRules.luau
D studio/services/ServerScriptService/DalbitFood/CarriedItems.luau
S studio/services/ServerScriptService/DalbitFood/CounterSeats.luau
S studio/services/ServerScriptService/DalbitFood/DropPlace.luau
S studio/services/ServerScriptService/DalbitFood/Eat.luau
D studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau
D studio/services/ServerScriptService/DalbitFood/EatDrinks.luau
D studio/services/ServerScriptService/DalbitFood/EatFood.luau
D studio/services/ServerScriptService/DalbitFood/EatFoodWorld.luau
S studio/services/ServerScriptService/DalbitFood/EatGrill.luau
D studio/services/ServerScriptService/DalbitFood/EatHand.luau
D studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau
S studio/services/ServerScriptService/DalbitFood/EatHeldModel.luau
S studio/services/ServerScriptService/DalbitFood/EatHold.luau
S studio/services/ServerScriptService/DalbitFood/EatMoments.luau
S studio/services/ServerScriptService/DalbitFood/EatMomentsWorld.luau
D studio/services/ServerScriptService/DalbitFood/EatNames.luau
S studio/services/ServerScriptService/DalbitFood/EatWorld.luau
S studio/services/ServerScriptService/DalbitFood/Food.server.luau
D studio/services/ServerScriptService/DalbitFood/FoodBond.luau
D studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau
D studio/services/ServerScriptService/DalbitFood/FoodFollow.luau
D studio/services/ServerScriptService/DalbitFood/FoodGrill.luau
D studio/services/ServerScriptService/DalbitFood/FoodGrillFor.luau
D studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau
D studio/services/ServerScriptService/DalbitFood/FoodHooks.luau
D studio/services/ServerScriptService/DalbitFood/FoodLay.luau
D studio/services/ServerScriptService/DalbitFood/FoodMeals.luau
D studio/services/ServerScriptService/DalbitFood/FoodMoves.luau
S studio/services/ServerScriptService/DalbitFood/FoodNames.luau
S studio/services/ServerScriptService/DalbitFood/FoodNotice.luau
D studio/services/ServerScriptService/DalbitFood/FoodNpcBite.luau
D studio/services/ServerScriptService/DalbitFood/FoodOrderRow.luau
S studio/services/ServerScriptService/DalbitFood/FoodProfile.luau
S studio/services/ServerScriptService/DalbitFood/FoodRules.luau
S studio/services/ServerScriptService/DalbitFood/FoodSittings.luau
D studio/services/ServerScriptService/DalbitFood/FoodState.luau
D studio/services/ServerScriptService/DalbitFood/FoodSummary.luau
D studio/services/ServerScriptService/DalbitFood/FoodTableside.luau
D studio/services/ServerScriptService/DalbitFood/FoodTablets.luau
S studio/services/ServerScriptService/DalbitFood/FoodTray.luau
D studio/services/ServerScriptService/DalbitFood/FoodWire.luau
D studio/services/ServerScriptService/DalbitFood/FoodWorld.luau
D studio/services/ServerScriptService/DalbitFood/FoodWraps.luau
S studio/services/ServerScriptService/DalbitFood/GrillLay.luau
D studio/services/ServerScriptService/DalbitFood/HandPresence.luau
S studio/services/ServerScriptService/DalbitFood/HandServer.luau
S studio/services/ServerScriptService/DalbitFood/HeldSize.luau
S studio/services/ServerScriptService/DalbitFood/HeldTools.luau
D studio/services/ServerScriptService/DalbitFood/LedgeSpots.luau
D studio/services/ServerScriptService/DalbitFood/MealMoon.luau
D studio/services/ServerScriptService/DalbitFood/Menu.server.luau
D studio/services/ServerScriptService/DalbitFood/MenuRules.luau
D studio/services/ServerScriptService/DalbitFood/MenuServer.luau
D studio/services/ServerScriptService/DalbitFood/NpcBite.luau
D studio/services/ServerScriptService/DalbitFood/OrderRowFeed.luau
S studio/services/ServerScriptService/DalbitFood/PairInHand.luau
S studio/services/ServerScriptService/DalbitFood/PlaceRules.luau
D studio/services/ServerScriptService/DalbitFood/PourRules.luau
D studio/services/ServerScriptService/DalbitFood/SeatServe.luau
S studio/services/ServerScriptService/DalbitFood/SeatToolRules.luau
S studio/services/ServerScriptService/DalbitFood/Setting.luau
S studio/services/ServerScriptService/DalbitFood/SettingLayout.luau
S studio/services/ServerScriptService/DalbitFood/SettingPieces.luau
S studio/services/ServerScriptService/DalbitFood/SettingSpots.luau
S studio/services/ServerScriptService/DalbitFood/SpotPlans.luau
D studio/services/ServerScriptService/DalbitFood/TableHolds.luau
D studio/services/ServerScriptService/DalbitFood/TableWatch.luau
D studio/services/ServerScriptService/DalbitFood/Tables.luau
S studio/services/ServerScriptService/DalbitFood/TipGrip.luau
S studio/services/ServerScriptService/DalbitFood/Toast.luau
D studio/services/ServerScriptService/DalbitFood/ToolActs.luau
D studio/services/ServerScriptService/DalbitFood/ToolDrop.luau
S studio/services/ServerScriptService/DalbitFood/ToolFlip.luau
S studio/services/ServerScriptService/DalbitFood/ToolGrip.luau
D studio/services/ServerScriptService/DalbitFood/ToolHold.luau
S studio/services/ServerScriptService/DalbitFood/ToolPose.luau
S studio/services/ServerScriptService/DalbitFood/ToolSeats.luau
D studio/services/ServerScriptService/DalbitFood/ToolServer.luau
D studio/services/ServerScriptService/DalbitFood/ToolStore.luau
D studio/services/ServerScriptService/DalbitFood/ToolWorld.luau
S studio/services/ServerScriptService/DalbitFood/TrayRules.luau
S studio/services/ServerScriptService/DalbitFood/tests/bond_rules.luau
S studio/services/ServerScriptService/DalbitFood/tests/bottle_tools.luau
S studio/services/ServerScriptService/DalbitFood/tests/counter_seats.luau
S studio/services/ServerScriptService/DalbitFood/tests/drinks.luau
S studio/services/ServerScriptService/DalbitFood/tests/eat.luau
S studio/services/ServerScriptService/DalbitFood/tests/eat_depth_names.luau
S studio/services/ServerScriptService/DalbitFood/tests/eat_food.luau
S studio/services/ServerScriptService/DalbitFood/tests/eat_moments.luau
S studio/services/ServerScriptService/DalbitFood/tests/eat_wiring.luau
S studio/services/ServerScriptService/DalbitFood/tests/food.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_bond.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_follow.luau
D studio/services/ServerScriptService/DalbitFood/tests/food_grillfor.luau
D studio/services/ServerScriptService/DalbitFood/tests/food_hooks.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_sittings.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_state.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_summary.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_wire.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau
D studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau
S studio/services/ServerScriptService/DalbitFood/tests/grill_lay.luau
S studio/services/ServerScriptService/DalbitFood/tests/hand_acts.luau
S studio/services/ServerScriptService/DalbitFood/tests/lay.luau
S studio/services/ServerScriptService/DalbitFood/tests/meal_bites.luau
D studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau
S studio/services/ServerScriptService/DalbitFood/tests/meal_panels.luau
D studio/services/ServerScriptService/DalbitFood/tests/npc_bite.luau
S studio/services/ServerScriptService/DalbitFood/tests/open_tables.luau
D studio/services/ServerScriptService/DalbitFood/tests/order_row_feed.luau
S studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau
S studio/services/ServerScriptService/DalbitFood/tests/pair_in_hand.luau
S studio/services/ServerScriptService/DalbitFood/tests/places.luau
S studio/services/ServerScriptService/DalbitFood/tests/seat_tool_rules.luau
S studio/services/ServerScriptService/DalbitFood/tests/second_diner.luau
S studio/services/ServerScriptService/DalbitFood/tests/set_downs.luau
S studio/services/ServerScriptService/DalbitFood/tests/setting.luau
S studio/services/ServerScriptService/DalbitFood/tests/spot_plans.luau
S studio/services/ServerScriptService/DalbitFood/tests/spots_laid.luau
S studio/services/ServerScriptService/DalbitFood/tests/tip_grip.luau
D studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_drops.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_flip.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_grip.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_pose.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_seat.luau
S studio/services/ServerScriptService/DalbitFood/tests/tool_stage.luau
S studio/services/ServerScriptService/DalbitFood/tests/tray.luau
D studio/services/ServerScriptService/DalbitFood/tests/world_names.py
S studio/services/ServerScriptService/DalbitFood/tests/wrap_stage.luau
D studio/services/ServerScriptService/DalbitTableside/Tableside.server.luau
D studio/services/ServerScriptService/DalbitTableside/TablesideVisit.luau
D studio/services/ServerScriptService/DalbitTableside/tests/tableside_visit.luau
```

## Continued investigation

### FOOD-13 | Low | Confirmed | Quality | Typed food contracts disappear between the composition root and the delivery handlers

**Subsystem and evidence.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:133-161,179-187` composes typed modules. `studio/services/ServerScriptService/DalbitFood/FoodWorld.luau:36-60`, `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:112-125` and `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau:97-107` declare the records. Yet eleven Food constructors accept both module and world arguments as any, including `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:70` with `world: any, st: State, lay: any, meals: any, tablets: any`. The current `studio/services/ServerScriptService/DalbitFood/tests/food_hooks.luau:230-279` passes a world without giftEvent or seatedPlayers and a lay without lay. These are consumed together at `FoodHooks.luau:262-277` on a delivered gift.

**Failure scenario and direction.** Extending that passing fixture to an uncarried gift today enters a protected call to a missing function. A carried gift reaches an absent event. Likewise a producer rename can clear type checks and fail only on an infrequent delivery. This is concrete test and refactor burden, not evidence of a missing live gift event. Use narrow contract types for those consumers, sharing the existing owner signatures, and include the gift path for both tray forms. Moderate cross-module typing work. Keep offline stand-ins small and avoid introducing cyclic requires. Verify affected callers and doubles statically and check one GiftEvent and one served tally per delivery.

**05:59:10 UTC** Traced ToolServer character scopes and reissue through ToolWorld, ToolActs and EatHeldModel. Identified permanent loss on rebuild failure and verified actual test omissions. Compared exported types with test doubles at FoodHooks. Followed MenuBasket pending orders across move and close, including the original pending key remap, which rules out the first move-loss theory. Checked client aim and hover paths in HandClient, HandScene and HandTools against brief 89. Evaluating lifetime of offscreen spot proxies and ray height. Coverage ledger synced.

### FOOD-14 | Medium | Confirmed | Performance | A standing diner keeps updating every placement glow previously visited

**Subsystem and trigger.** Walk between sets of ledges without sitting or putting away a glass. Holding food keeps the standing hand active (`studio/services/ServerScriptService/DalbitFood/HandServer.luau:421-423,447-457`, `studio/services/ReplicatedStorage/DalbitFood/HandRules.luau:144-160`). The scene lists table-qualified spot IDs only within reach (`studio/services/ReplicatedStorage/DalbitFood/HandScene.luau:559-589,740-764`). Hovering a usable table with the Tool lights all accepting nearby spots (`studio/services/ReplicatedStorage/DalbitFood/HandTools.luau:423-437`, `studio/services/ReplicatedStorage/DalbitFood/HandGlow.luau:38-49`, `studio/services/ReplicatedStorage/DalbitFood/Spots.luau:105-118`).

**Evidence and impact.** `studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau:403-435,462-476,807-818` loops over `for id, shown in l.shown do` every render. A faded id stays at 0 and still calls spot. `studio/services/ReplicatedStorage/DalbitFood/HandOutline.luau:135-175,218-221` keeps one Part and SelectionBox per id until destroy, updates both visibility properties every call and never refreshes the cached geometry. With H historical ids at 60 fps this retains 2H instances and makes up to 120H property assignments/s even after moving out of range. For H = 50, that is 100 instances and 6,000 assignments/s. These are modeled script calls, not frame-time or engine invalidation measurements.

**Direction and measurement.** Drop a fully faded id and retire its proxy when its config leaves the scene. Invalidate geometry when a spot is replaced. Small client-side change trading a bounded number of rebuilds on revisits for steady work proportional to visible or fading spots. Compare shown/proxy counts and render work after repeated ledge circuits, including a return before the fade ends and a moved spot.

### FOOD-15 | High | Confirmed | Bug | A full soju Tool never qualifies for the promised somaek click

**Subsystem and expected behavior.** Brief 37 answer 63 says clicking a beer on the table or in another diner's hand with a full soju shot makes somaek and leaves the empty shot in the hotbar. `studio/build/Kit.luau:13372-13376,14143-14152` identifies the menu items as Soju and Beer. `studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:165-177,195-214` instead gives an individual entry a numeric name with `entry.Name = tostring(nextId)`. Both ordinary and setting copies go through this naming path (`studio/services/ServerScriptService/DalbitFood/CarriedItems.luau:112-138`).

**Execution evidence.** `studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:108-114,238-242,259-272,311-317` puts the menu item in tool.Name but writes `tool:SetAttribute(N.Id, entry.Name)`. The number and fill updates never replace that attribute. `studio/services/ReplicatedStorage/DalbitFood/HandTools.luau:173,197-209,321-329` reads the attribute for both the shot and the other diner's glass. `studio/services/ReplicatedStorage/DalbitFood/ToolHit.luau:68-77,119-131` tests `somaekFrom[id] == true` and compares dinerItem to Beer. A numeric name satisfies neither. Consequently `studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau:200-212,280-289` bypasses Mix even at full fill. A table beer reads the correct item but the shot still fails. A normal click takes another action.

**Verification and direction.** The ten passing cases in `studio/services/ReplicatedStorage/DalbitFood/tests/tool_hit.luau:66-74,128-137,172-182` supply menu names directly, bypassing publication. Keep instance identity separate from current menu identity, including changes on refill. Small cross-boundary change. Preserve existing ToolAttr.Id consumers and server validation. Test creation from real-shaped numeric entry names through click intent, both beer targets, a sipped shot and a refilled glass.

### FOOD-16 | Medium | Confirmed | Bug | The polite head turn is selected but never played on a shared-table sip

**Subsystem and path.** Brief 74 answer 9 and `docs/detail-notes/74/eating-depth-design.md:137,244` call for a head turn while drinking with company. `studio/build/Kit.luau:14342-14356` maps Glass and Cup to Sip and Aside to TurnAsideSip. That clip has an ID in `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:249`. `studio/services/ReplicatedStorage/DalbitFood/HandTools.luau:233-248,479-504` collects occupants and passes them to `studio/services/ReplicatedStorage/DalbitFood/ToolReact.luau:72-90`, which returns `aside = aside` with the selected key. HandTools consumes only use, sound and reaction. Neither `studio/services/ReplicatedStorage/DalbitFood/ToolAnimPlayer.luau:177-194` nor the server's bite feedback at `studio/services/ServerScriptService/DalbitFood/EatMoments.luau:62-67,88-92` initiates that additional track.

**Reproduction and direction.** Sit with another diner and sip a glass. Even with company correctly detected, the animation calls are identical to a solo sip. `studio/services/ReplicatedStorage/DalbitFood/tests/tool_react.luau:76-86` asserts the returned key only. Play the selected layer for the gesture's lifetime and verify the animation calls for both hands, alone and in company. Small integration change in the animation client. Preserve the primary sip track and cancel both on interruption. Asset appearance remains unverified.

### FOOD-17 | Low | Confirmed | Bug | Tower glasses show a placement preview the server always rejects

**Subsystem and path.** `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:21-24,112-136,304-307` gives a coupe with a custom model builder and explicitly excludes tabletop placement. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:518-526,799-815` stores that builder on a Glass and unconditionally returns `false, R.Spot` on put-back. `studio/services/ReplicatedStorage/DalbitFood/HandTools.luau:197-209,423-436,521-530` sees an ordinary glass with no placement capability flag. At an empty Drink spot, `studio/services/ReplicatedStorage/DalbitFood/Spots.luau:105-118` accepts it and `studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau:225-249` returns PutBack, the same result used for the preview and the actual action.

**Reproduction and direction.** Take a tower coupe, equip at a grill table and aim at a free Drink spot. The client offers a landing and submits it on click, then the glass stays carried. The passing server case `studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau:536-562` expressly expects the refusal. Expose whether a glass can be laid to the intent and preview code. Small client/server contract change. Verify no landing is offered for a coupe while sipping, dropping, and ordinary glass placement still work.

**06:01:55 UTC** Traced the full-shot path from TableItems numeric names through ToolWorld.dress, ToolHit, HandTools and ToolIntent. Confirmed no subsequent sync replaces the ID. Verified tower custom placement policy in the server test and the client's lack of that distinction. Checked explicit Aside clip ownership, config and client play calls. The scan also confirmed that stale placement proxies survive until the hand lifetime ends. Pending deeper review of drop/consume ordering, meal credit transfer, hand intent, tablet and renderer lifetimes. Ledger updated.

### FOOD-18 | High | Confirmed | Bug | Switching tables severs late meal credit for food already in the backpack

**Subsystem and contract.** Brief 22 item 38 moves the existing meal on SWITCH. Brief 37 answers 79–80 keep late bites from the seating eligible without extending the seat hold. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:365-398` captures `mealKey = world.tableOf(source)` on adoption. `studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:315-317` publishes that original value. `studio/services/ServerScriptService/DalbitFood/FoodMoves.luau:105-119,147-176,210-216,233-235` changes `meal.key = toKey` but updates only table entries and a hand copy, never the backpack Tool or carried record.

**Reproduction and impact.** At A receive a dish, take one Tool from it and stow it before any bite. SWITCH to B, then stand and wait out B's hold with only that Tool. The existing meal now says B, and the only carried key is A. `studio/services/ServerScriptService/DalbitFood/FoodMeals.luau:168-203,218-233,531-536,627-638` passes these keys to `studio/services/ServerScriptService/DalbitFood/MealMoon.luau:77-87`. The equality check fails, with no reissue pending. The meal is neither kept nor completed because it has zero bites (`studio/services/ServerScriptService/DalbitFood/FoodRules.luau:171-173`). Eating now logs a bite outside a meal and earns no completion. The existing `studio/services/ServerScriptService/DalbitFood/tests/meal_moon.luau:82-108` cases assume an unchanged meal key or an unrelated drop.

**Direction and regression.** Preserve a stable origin for the meal or explicitly migrate carried ownership through the switch, including respawn reissue. Moderate work touching moves, meals and Tool ownership. Reproduce A to B, expire, then eat and verify one completion. Include unrelated taken drops and two visits to the same table so an old item cannot keep a new visit alive.

### FOOD-19 | Low | Confirmed | Performance | Finished visits and taken drops leave server bookkeeping behind

**Subsystem and evidence.** `studio/services/ServerScriptService/DalbitFood/FoodSummary.luau:75-115,231-237` checks the late-grant window but does not evict an expired `tallies[player.UserId]` record, including its wraps. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:204-214,229-234` retains a paid meal id per user. `studio/services/ServerScriptService/DalbitFood/Food.server.luau:196-205,416-418` ends meals on removal but clears those maps only at Building reset. Independently, `studio/services/ServerScriptService/DalbitFood/ToolDrop.luau:106-107,118-138,165-169,195-205` keeps an empty user list after removing the last drop. Its delay still holds the Loose record until DropSeconds (120 at `studio/build/Kit.luau:14141`) even if the user immediately takes it back.

**Impact and measurement.** In a long-running unchanged server, N distinct players who check out with positive bond, drop, retrieve and leave contribute N tally records, N payment keys and N empty list keys after their late grants and drops expire. The delayed callbacks additionally scale with drops over the last 120 s, independent of the simultaneous drop cap. Counts follow map insertions and removals. No byte or time measurements. This is limited per visitor and does not imply retained Player instances.

**Direction and tradeoffs.** Evict finished users after the valid late-credit window and remove empty drop lists. Have timeout callbacks retain only a unique id or cancel them on cleanup. Small separate ownership changes in Summary, Bond and ToolDrop. Compare map sizes and live timers before and after simulated turnover, final late grants, a rejoin, and immediate pickup. Preserve duplicate-payment protection and drops still available after their owner leaves.

### FOOD-20 | Medium | Confirmed | Quality | Three tablet discovery loops have different stream-out cleanup rules

**Subsystem and path.** `studio/services/ReplicatedStorage/DalbitFood/TabletsWatch.luau:20-68` is the shared watcher used at `studio/services/ReplicatedStorage/DalbitFood/MealCardClient.client.luau:121-134`. `studio/services/ReplicatedStorage/DalbitFood/OrderRowClient.client.luau:160-216,223-239` and `studio/services/ReplicatedStorage/DalbitFood/TabletScreenClient.client.luau:184-232,255-278` each repeat workspace.DescendantAdded, root replacement, ChildAdded and model removal. Only OrderRow has an alive guard on deferred root discovery. The meal card's helper puts every model connection into `rootScope:add(model.AncestryChanged:Connect(...))`, while its deletion callback only removes the undo function. `studio/services/ReplicatedStorage/DalbitFood/Scope.luau:23-26,60-69` retains all items until a complete clean.

**Concrete burden and verification.** Let a tablet stream out and return repeatedly under the same Tablets folder. Atomic tablets are authored at `studio/services/ReplicatedStorage/DalbitFood/FoodDevices.luau:107-111`. Each successful add retains another connection handle in the root scope even when the original instance and connection have gone. OrderRow and Screen disconnect their per-model lists instead. A discovery or stream-out change must currently be audited in three places. This concerns retained handles, not a claim that Roblox still runs destroyed-instance callbacks.

**Direction and regression.** Share folder discovery and per-model teardown with lifetime limited to active models. Keep screen, order and card rendering independent. Moderate client refactor. Test repeated detach/reattach, root replacement, and shutdown with a queued watchRoot. Require balanced setup/teardown, bounded scope size and no redraw after stop.

**06:04:49 UTC** Followed meal retention across a SWITCH, the drop expiry map, TableDetailClient teardown and all three tablet discovery paths. Rejected an isolated missing Screen-part theory because FoodDevices marks the tablet Atomic before adding parts. Traced the order feed, latched pickup and client row phases. Checking the current brief 88 illustration decision and superseded icon code, then renderer stages, drinks and spot ownership. Ledger synced.

### FOOD-21 | Medium | Confirmed | Quality | Superseded food UI modules still describe the current path and attract tests

**Subsystem and evidence.** I followed non-comment module references from Food entrypoints and cross-checked literal names in Studio Luau outside the candidate group and tests. Fifteen modules under `studio/services/ReplicatedStorage/DalbitFood/` have no incoming production reference from outside that group. They total 2,540 lines by wc. The group comprises HotbarSlot, MenuCard, MenuCardText, MenuChrome, MenuGlyphs, MenuIcons, MenuOrders, MenuParts, MenuRows, MenuSend, MenuShell, OrderBar, OrderBarDraw, OrderRowIcon and PlaceWorldText. I excluded MenuCardFood and MenuCardModel, which still have consumers in Hotbar and WorkProps.

**Concrete burden.** A change to ordering cards can target `studio/services/ReplicatedStorage/DalbitFood/MenuRows.luau:91` or `studio/services/ReplicatedStorage/DalbitFood/MenuShell.luau:195` and pass `studio/services/ReplicatedStorage/DalbitFood/tests/menustate.luau:224-267` testing MenuSend's titles and targets, while the active `studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau:19-22,84,124,233` goes through MenuNavigation, MenuView and DiningWindow. Likewise `studio/services/ReplicatedStorage/DalbitFood/OrderRowIcon.luau:5-17,87` describes a turning 3D viewport and `studio/services/ReplicatedStorage/DalbitFood/tests/order_row.luau:300-302` asserts viewYaw, but `studio/services/ReplicatedStorage/DalbitFood/OrderRowView.luau:167-179` calls ServiceRings, which paints a Frame illustration (`studio/services/ReplicatedStorage/DalbitFood/ServiceRings.luau:71-88`, `studio/services/ReplicatedStorage/DalbitFood/DiningArt.luau:104-119`). The latter observation is about conflicting ownership and test evidence. It does not assert that the older artwork should be reinstated.

**Direction and regression.** Establish the live UI owners explicitly and retire or isolate superseded implementations and tests after checking external consumers and served paths. Moderate work because of shared pure helpers, Rojo paths and the risk of a dynamically assembled reference beyond the literal search. Verify active menu and order row behavior with the current component tests and confirm references before removing anything.

### FOOD-22 | Medium | Confirmed | Bug | An already full glass can earn a pour bonus without receiving a drop

**Subsystem and path.** Brief 74 answers 9–10 reward serving another diner. `studio/services/ReplicatedStorage/DalbitFood/Interact.luau:244-254` permits pouring into a full glass, necessary for overflow. `studio/services/ServerScriptService/DalbitFood/PourRules.luau:157-180` gives it zero transfer. `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:398-415,442-458` correctly checks `if r.poured then` for the drink event but calls `notePoured(char, r.glass)` outside that branch. The default listener at `studio/services/ServerScriptService/DalbitFood/FoodHooks.luau:280-286` routes to `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:151-162`. `studio/services/ServerScriptService/DalbitFood/BondRules.luau:49-56` awards Polite whenever intoOwner is false. An unresolved owner also counts as someone else (`studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:98-109`).

**Reproduction and impact.** At a shared table tap a tablemate's full held glass with a bottle and release before SpillAfter. Its fill and drink event stay unchanged but the table gains bond, affecting CHECK earnings. A full self-pour can conversely incur a breach. The passing hook test at `studio/services/ServerScriptService/DalbitFood/tests/drinks.luau:790-820` starts with partial or empty glasses.

**Direction and regression.** Score an actual transfer to an identified recipient. Retain separate overflow and spill handling. Small integration change across pour-end and bond rules. Verify no score for a zero-transfer press or an unassigned glass, one score for a real partial pour, and existing penalties for spills.

### FOOD-23 | Medium | Confirmed | Bug | The two-handed pour cannot resolve a glass another player is holding

**Subsystem and path.** Brief 37 answer 13 supports a held target. Brief 74 answer 9 requires a two-handed gesture when serving others. `studio/services/ServerScriptService/DalbitFood/CarriedItems.luau:91-97,112-138` puts the actual Tool entry in ServerStorage under the owner's UserId. `studio/services/ServerScriptService/DalbitFood/ToolHold.luau:269-282` records that entry as `model`. `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:481-492,530-535` resolves the target diner to that model and publishes `refOf(glass)`. `studio/services/ServerScriptService/DalbitFood/EatDrinkWorld.luau:97-110` joins the immediate parent name (a user id) and the entry name.

**Reproduction and impact.** Have B equip a glass and A start pouring into it. The liquid can transfer but `studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau:575-610` looks up that pair with TableItems.find. `studio/services/ReplicatedStorage/DalbitFood/TableItems.luau:253-268` only searches Workspace food Tables and Settings. The held branch is unreachable for this entry. The client stops its assist even with valid tracks configured (`studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:247-248`). Laid glasses on another seat use a different path.

**Direction and regression.** Publish a replicated indication that the server resolved another holder, separate from the physical entry location and drink accounting id. Verify held target, laid target, self-pour, interruption and both hand preferences. Small integration change across pour start, end and FoodClient. Preserve drink identity across sips.

**06:07:39 UTC** Compared current MenuPanel and OrderRowView consumers to older modules and their test targets, retaining active MenuCardFood and MenuCardModel. Traced pour eligibility, volume and mix, Drink and etiquette hooks, and the held-glass gesture from ServerStorage to the client lookup. Rejected a water reissue concern because answer 147 and the bottle_tools case keep the steel water bottle hand-held. Next focus is meal and drink progression, grill and hand release, and model reuse. Ledger synced.

### FOOD-24 | Medium | Confirmed | Reliability | A continuing pour can refill the glass its recipient just dropped

**Subsystem and contract.** Brief 37 answer 50 requires drops to spill and leave an empty glass. Start a held pour from A into B's glass. After one or more fill ticks B drops it while A keeps pouring. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:641-666` parks the same entry in storage. `studio/services/ServerScriptService/DalbitFood/ToolDrop.luau:245-286` sets fill to 0 and builds the loose model, retaining that entry for TAKE.

**Execution evidence.** `studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:398-415,461-478,481-535` checks the glass only at pour start. Its next tick calls `apply(r, now)` before even checking the pourer's hand. A changed glass fill restarts the curve from the last tick. The target holder, location and reach are never rechecked. At 0.1 s per tick and 1 s to fill a shot glass (`studio/build/Kit.luau:13357-13362`, `studio/services/ServerScriptService/DalbitFood/PourRules.luau:168-180`), another nominal tick puts 0.1 fill into the dropped glass while the loose copy still looks empty. TAKE reuses that entry at `ToolActs.luau:669-695`.

**Direction and regression.** End the pour before mutating either vessel when the source or recipient loses the required hold or the target leaves reach. Preserve sips and concurrent pours that legitimately change fill in place. Moderate change to the running pour's ownership and cancellation logic. Exercise a drop, stow, recipient departure, pourer interruption and an in-place sip between ticks. Assert the empty drop stays empty and no extra bottle volume is consumed.

### FOOD-25 | High | Confirmed | Bug | Taking meat just after it burns can preserve an unearned CHEF bonus

**Subsystem and path.** Brief 31 lines 91–92 charge a burn to the last placer or flipper. The half-second pass (`studio/services/ServerScriptService/DalbitFood/Food.server.luau:254-257,426-450`) calls `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:149-165`, which notes a burn only for pieces still on the grill. At lines 169-203, burnt meat is liftable like done meat, but `wasDone` tests only Done. The take path at lines 100-103 handles a successful grill and never settles an unrecorded burn. `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:262-274` immediately removes the piece. `studio/services/ReplicatedStorage/DalbitFood/GrillGrate.luau:49-54` still adds the dirt.

**Reproduction and impact.** Grill three good pieces. Have a fourth cross the analytical burnt threshold between two steps, then lift it before the second step. The recorded burn count stays 0 even though the piece is burnt and the grate dirt increases. The count feeds CHECK via `studio/services/ServerScriptService/DalbitFood/MealMoon.luau:49-67` and `studio/services/ServerScriptService/DalbitProfile/ProfileHooks.luau:90`. The passing test at `studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau:246-255` always calls `hand.step(clock)` before lifting.

**Direction and regression.** Settle the burn against the original actor when a piece leaves the grate, sharing the existing burned marker with periodic accounting. Moderate change across hand and plate takes. Compare both call orders around the threshold, then return and re-lift to verify one penalty, one dirt charge and no side-food credit.

**06:10:44 UTC** Verified glass identity through ToolActs.drop and take, including the pour path writing into a dropped entry. Checked CHEF event order against the analytical burn transition in Grill and the grill_credit test assumption. Studying grill cuts and hand transitions next, then side and stew contracts, client display and generated visuals. Ledger synced. Context compacted around 06:09–06:10 UTC, review resumed from the handoff.

### FOOD-26 | Medium | Confirmed | Performance | The server rewrites every grill and slab attribute twice a second even when unchanged

**Subsystem and path.** `studio/services/ServerScriptService/DalbitFood/Food.server.luau:426-450` calls grill.step each `studio/services/ReplicatedStorage/DalbitShared/KitFood.luau:1051` tick. `studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:151-154,206-227,478` binds this to `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:125-131,149-166`. Every registered grill with a part and every mirrored piece calls `SetAttribute(k, v)` for the entire freshly built map. The reshape guard skips only the size change. `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:361-383,427-440` has 18 piece fields and 8 grill fields. Cooking progress itself comes from time (`studio/services/ReplicatedStorage/DalbitFood/GrillPiece.luau:176-184,223-231`).

**Cost and verification.** On G grills with P pieces this is 8G + 18P setter calls and G + P maps per pass even with constant encoded state, including 8 calls on each empty grill. One Large grill with 16 pieces (KitFood lines 91–95) accounts for 296 calls per pass, nominally 592/s. Those are source counts, not measured CPU, transmitted bytes or a claim of replicated changes.

**Direction and measurement.** Publish changed fields on events or compare to last values per mirrored instance while preserving burn checks and timed flare, grime and swap transitions. Moderate complexity. A cache costs memory and must invalidate on slab replacement. Profile setter count, allocations and step duration over empty, full steady and flare intervals. Compare decoded states through a flip, douse, burn and reset.

**Clarification on FOOD-25–26.** Brief 74 lines 180–183 removes flipping. The current actor is from placement or return, so test returns and cuts in place of a flip. The between-tick burn case and publication counts are unchanged.

### FOOD-27 | Low | Confirmed | Bug | An NPC can finish a whole plated strip in the bites of a quarter strip

**Contract and trigger.** `studio/npc/LifeBites.luau:2-9,35-44` calls for the same eating stages as a player's. Brief 74 lines 175–179 scales bites by length. `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:520-522,550-565` accepts a whole done strip for a visit. `studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:239-257,361-367,417-429` can place it with Grill.encode on the plate of an occupied NPC seat. The NPC's normal autonomous grill routine prefers cutting, which limits exposure.

**Evidence and impact.** `studio/services/ServerScriptService/DalbitFood/FoodNpcBite.luau:37-59,78-96` passes frozen plated entries. `studio/services/ServerScriptService/DalbitFood/NpcBite.luau:136-152` calls `Rules.bitesFor(item, values.Bites)` without portions. Compare `studio/services/ServerScriptService/DalbitFood/Eat.luau:219-220` and `studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau:221-239`. One full strip worth four portions should last eight bites per KitFood lines 97–103, 1205. Instead the first NPC bite writes one remaining and the next destroys it. Kept counts above two are also discarded.

**Direction and regression.** Share the existing portion decoder for candidate attributes. Small dependency adjustment. Extend `studio/services/ServerScriptService/DalbitFood/tests/npc_bite.luau:206-220` beyond the empty attributes and one remaining cases with a full and partly eaten encoded strip. Keep rice and single pieces unchanged.

### FOOD-28 | High | Confirmed | Bug | Returning a partly eaten piece to the grill restores its full bite count

**Trigger and impact.** Eat one of two bites from a cooked piece. Click the grill with that Tool out (brief 37 lines 156–157), then pick it up again. The remaining bite should be preserved. It now has two, including another first bite. This repeats while the piece is edible, including when burnt. If still graded Perfect on the next bite, the first-bite condition used by `studio/services/ServerScriptService/DalbitFood/EatMoments.luau:53-58,79-84` can be met again, still subject to the meal cap.

**Trace.** `studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau:225-234` routes Piece to Grill. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:440-446,543-560` calls `g.land` before putting the Tool away and destroying its entry. `studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau:248-258,270-272` and `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:277-309,361-383,397-424` decode, adopt and mint the next entry with no EntryBitesLeft field. `studio/services/ServerScriptService/DalbitFood/EatFood.luau:406,785-795,803-817` restores count from that missing attribute. Setting it on the old entry at release is too late.

**Direction and regression.** Preserve remaining bites through grill returns before the source is released. Include a rule for sharing remaining bites across cuts. Moderate change across Tool, grill records and pickup. Extend the credited-return fixture at `studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau:139-151,231-239` with a bite before return, then verify the count, first-bite event and grant count after the next bite.

### FOOD-29 | Medium | Confirmed | Bug | Scissors cut a returned strip into two pieces at exactly the same position

**Execution evidence.** A new strip gets its axis and length from `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:235-245`. After a tool return, `studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau:270-272` calls Grill.decode. Neither encode nor decode in `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:361-383,397-424` transfers the axis. Adopt at lines 287–303 therefore sets `axis = ... else nil`. This concerns cut geometry even on an untouched piece.

**Reproduction and impact.** Lift an uncut done strip, place it back and click the centre with scissors. `studio/services/ReplicatedStorage/DalbitFood/HandIntent.luau:143-148` and `studio/services/ServerScriptService/DalbitFood/EatHand.luau:443-459` route the cut. `studio/services/ReplicatedStorage/DalbitFood/GrillCuts.luau:101-109,119-144,153-155` accepts the half-lengths but returns `pos, axis, pos, axis` for missing axis, instead of two centres one quarter length either side. Both mirrors use the same centre (FoodGrillHand lines 286–298 and `studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:194-226`), so two equal halves occupy one visible footprint.

**Direction and regression.** Reconstruct the local strip axis and current physical length on landing, or preserve them through serialization. Small to moderate. Check centre offsets and total length for returned full and previously cut strips, including a rotated destination table. Keep non-strip pieces uncuttable.

**06:13:25 UTC** Compared GrillCuts geometry and strip fractions to brief 74. Uneven rounding and short valid cuts are intentional under the later brief, so did not infer a fixed four-piece limit. Found missing bite state and missing cut axis after a Tool return, an NPC count discrepancy despite the ordinary autonomous cut path and unnecessary steady-state attribute writes. Checked Tables.reset, FoodGrill.clearTable and CHEF return fixtures. Next examining shared portions, stew clearing and hotbar/UI and model readers. Ledger updated.

### FOOD-30 | Medium | Confirmed | Bug | Water splashed onto a second stew pot goes to the first

**Trigger and impact.** Serve two stews, let both fall to four spoonfuls and use the steel bottle on the second pot. The target should gain two spoonfuls (brief 31 line 330). The first pot goes to six. If the first is scorched, watering the second fails. Multiple pots are supported by `studio/services/ReplicatedStorage/DalbitFood/MenuData.luau:166-168,286-288`, KitFood line 794 and `studio/services/ServerScriptService/DalbitFood/FoodRules.luau:495-499`. Each even gets its own spot in `studio/services/ServerScriptService/DalbitFood/SettingSpots.luau:218-227`.

**Trace.** `studio/services/ReplicatedStorage/DalbitFood/HandTarget.luau:189-204` identifies a specific ray hit. `studio/services/ReplicatedStorage/DalbitFood/HandIntent.luau:106-109` keeps only the table key. `studio/services/ServerScriptService/DalbitFood/Eat.luau:192` accepts only that argument. `studio/services/ServerScriptService/DalbitFood/FoodWire.luau:130-147` always reads `d.potsAt(key)[1]`. On success the bottle is debited (`studio/services/ServerScriptService/DalbitFood/EatDrinks.luau:644-666`).

**Direction and regression.** Carry the targeted entry ID through the splash path. Resolve it among the current table's pots, rejecting missing or moved entries. Moderate change spanning intent, act dispatch and the hook. Extend the single-pot tests at `studio/services/ServerScriptService/DalbitFood/tests/food_wire.luau:286-307` with distinct pots, reversed enumeration, one scorched and a removed target. Verify both pot levels and bottle debit.

### FOOD-31 | High | Confirmed | Bug | Plated banchan and sides disappear from the ingredient list, blocking classic wraps

**Reproduction and impact.** Put a lettuce leaf, spinach, bean sprouts and braised potato on one plate and fold the leaf. NAMUL SSAM should be possible with ssamjang (`studio/build/Kit.luau:14443-14444,14567-14572`, brief 74 line 133). All three fillings are excluded so folding fails for empty contents. With a meat piece present the fold succeeds without the plated morsels, leaving them behind. This also blocks full book completion and its badge through `studio/services/ServerScriptService/DalbitFood/FoodWraps.luau:100-123`.

**Trace.** `studio/services/ServerScriptService/DalbitFood/CarriedItems.luau:207-224,231-238` mints and lays the portion. `studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau:64-91` writes `KIND.Morsel` for Side and Morsel, preserving actual kind separately. `studio/services/ServerScriptService/DalbitFood/EatWorld.luau:93-98` returns that FoodKind. `studio/services/ServerScriptService/DalbitFood/EatFood.luau:553-594` passes only recipe and FoodKind. `studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau:139,192-203,378-380,401-412` accepts Side and Morsel in WRAPPABLE but entryKind produces neither.

**Direction and regression.** Classify the laid ingredient by its stored hand kind, excluding already folded wraps, held entries and whole serving dishes. Moderate change. Exercise the real mint, put-back and fold path on NAMUL and a mixed wrap. The passing `studio/services/ReplicatedStorage/DalbitFood/tests/foodactrules.luau:52-56,293-303` constructs a preclassified morsel. The fold at `studio/services/ServerScriptService/DalbitFood/tests/tool_acts.luau:676-703` uses two pieces.

### FOOD-32 | High | Strong evidence | Bug | Players can pick up grill sides but have no working route to cook them

**Contract and trigger.** Take a slice from the garlic dish, mushroom plate or kimchi banchan and click a free grill. Brief 31 line 79 and `studio/Workspace.README.lua:7168-7178,7185-7186` describe these as grillable, and brief 74 lines 115–116 requires grilled garlic and grilled kimchi for named classics. Brief 37 answer 143 does make unsupported spots inert. The grill expressly accepts Side at `studio/services/ReplicatedStorage/DalbitFood/Spots.luau:108-110`.

**Evidence.** `studio/services/ReplicatedStorage/DalbitFood/HandRules.luau:268-274` picks Side. `studio/services/ServerScriptService/DalbitFood/Eat.luau:304-313` adopts it into the Tool system (`studio/services/ReplicatedStorage/DalbitFood/ToolNames.luau:39-54`). `studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau:134-135,159-172,232-248` emits Grill for Piece alone and forbids PutBack on a grill. `studio/services/ServerScriptService/DalbitFood/ToolActs.luau:543-554` likewise requires Piece. The Side route in `studio/services/ServerScriptService/DalbitFood/EatHand.luau:337-357` belongs to the hand before Tool adoption. This also blocks grilled ingredients independently of FOOD-31.

**Direction and regression.** Align the Tool action with the side grill contract, taking care that an adopted portion was already debited. Moderate complexity. Reconcile competing passing tests in `studio/services/ServerScriptService/DalbitFood/tests/hand_acts.luau:965-979` and `studio/services/ReplicatedStorage/DalbitFood/tests/tool_intent.luau:152-165` through one player flow from dish to cooked side. Verify capacity, remaining portions and that raw kimchi does not qualify as grilled by class alone.

**06:16:50 UTC** Tracked stew targeting through the water hook. Ruled out a stale mesh level from normal simmering because FoodMeshRules uses Stew.spoons and TableDetailClient restages on its schedule. Tool adoption debits a portion immediately, ruling out simultaneous unreserved bites on the normal path. The Fold path skips actual laid morsels despite the successful preclassified test, and the Tool and Hand side tests encode opposing outcomes. Checked WrapBookView's change observer, FullLook's cancellation token and the absence of a player Feed dispatch row. Next inspecting hotbar, dining panels, model staging and fixture contracts. Ledger synced.

### FOOD-33 | Medium | Confirmed | Performance | A changing fill level rebuilds every hotbar slot and its ring

**Path and cost.** `studio/services/ServerScriptService/DalbitFood/ToolWorld.luau:110-113,248-271` follows carried glass Fill changes through ToolHold.sync. `studio/services/ReplicatedStorage/DalbitFood/Hotbar.client.luau:177-180,297-299,346-354,377-405` marks the whole bar dirty for any Tool attribute. `studio/player/client/HudHost.luau:83,103-111` coalesces invalidations, but each visible dirty apply discards the mount. `studio/services/ReplicatedStorage/DalbitFood/CarryBar.luau:53-76,190-251` recreates each slot, binding, picture and one Frame per path piece.

**Reproduction and scale.** Keep ten one-sip glasses and have a diner refill the held one. A full-circle one-segment ring is five straight stretches and four corners of ceil(11 × π / 4) = 9 pieces each. That is 410 ring Frames across the ten glasses per dirty mount, even before counting their controls. See `studio/services/ReplicatedStorage/DalbitFood/HotbarRingPath.luau:61-73,94-126`, HotbarRing lines 77–88, KitFood line 1209 and `studio/build/Kit.luau:287,448,464,13357-13359,14139,14274-14281`. A one-second pour has nominal 0.1-second updates. These are structural counts. Client delivery, coalescing and frame time remain unmeasured.

**Direction and measurement.** Preserve slot bindings on count or fill changes, updating just the changed ring and selected picture. Moderate complexity. Measure mount count, instances, GC and frame time for this sequence versus a single glass. Check reordering, segment count changes, scrolling, empty text and moment cleanup when reusing slots.

**06:19:30 UTC** Checked declared Client contexts against adjacent scripts, Hotbar and CarryBar invalidation through HudHost, tool pose, grip, drop projection and seating helpers. Counted per-ring construction cost under changing Fill. Ran direct read-only order_tally, pair_in_hand, seat_tool_rules, tip_grip, eat_wiring, meal_panels, tool_pose and tool_grip successfully, plus world_names.py with -B (92 distinct world names). Direct tabledetail stopped at the documented BuildingFrame symlink, not a behavioral assertion. The standard wrapper writes temporary trees, so I left that and the larger Kit-dependent suites unrun. The generated Kit chunk is 1,315,177 bytes, beyond this host's 1,048,576-byte argument budget. Ledger synced. Checking active dining panels, effects, gesture state and model staging next.

### FOOD-34 | Medium | Strong evidence | Reliability | A valid table-switch offer can be missed for the entire sit

**Trigger and expected behavior.** Brief 22 lines 356–365 requires a SWITCH or JOIN decision when sitting at a different table. Consider a client receiving OfferSeat before its ObjectValue resolves or before the local SeatPart points to that chair. A late client attaching to an already populated Dine folder has the same issue. The server can have a valid offer while the player never sees a choice until reseating. This is a source-level event-order case, with no measured replication frequency.

**Trace.** `studio/services/ServerScriptService/DalbitFood/Setting.luau:1075-1099,1222-1245` writes the reference and attributes and sets OfferSeat last. `studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau:182-199,648-680` calls `onOffer()` only on a change to the seat number. It returns on a missing ref or seat mismatch. The initial read at lines 682–699,729 calls only onPlace. The seat change at lines 712–721 calls onChair and onPlace. The former uses the original table's seats, and neither retries onOffer. Republishing the same number cannot provide a new attribute change.

**Direction and regression.** Reconcile the offer on binding and when the relevant seat and reference become available. Use an offer identity so explicit KEEP and the ten-second timeout still suppress repeats. Moderate client state change. Exercise initial filled folders, late reference resolution, late local seat, departure, a held target, and two offers at different tables with seat number 2.

### FOOD-35 | Medium | Confirmed | Performance | Remote arms keep updating every frame after the observer leaves range

**Execution path.** `studio/services/ServerScriptService/DalbitFood/HandServer.luau:390-401,447-456` forwards aim only within ShowRadius (60 studs, `studio/build/Kit.luau:13171-13178`). HandOn remains true for a seated diner (`studio/services/ReplicatedStorage/DalbitFood/HandRules.luau:156-161`). After a single packet, `studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau:905-940,953-958,978-997` retains the rig until HandOn clears or the model is removed. The RenderStepped loop never checks distance. `studio/services/ReplicatedStorage/DalbitFood/HandInterp.luau:85-109` keeps returning the last target, and `studio/services/ReplicatedStorage/DalbitFood/HandRig.luau:133-139` writes WorldPosition every frame.

**Trigger and cost.** Walk past several seated diners and move beyond 60 studs with those characters still loaded. For N such rigs and F frames/s this adds N × F buffer samples, pause and attribute reads, and attachment assignments each second for targets the server no longer updates. Ten at 60 fps gives 600 samples and writes per second. This is an operation count, not a frame-time measurement.

**Direction and measurement.** Suspend distant rigs with a cheap distance or relevance check and reactivate on valid fresh data. Moderate change. Preserve deliberate stillness inside range and avoid churning rigs at the boundary. Profile arm update times and active rig counts while walking out and back, with both stationary and moving targets and character removal.

### FOOD-36 | Low | Strong evidence | Reliability | A late hand sample can replace the newest seated pose indefinitely

**Reproduction and impact.** For a seated diner, deliver server-stamped HandAim samples in the order (1.1, X = 1), (1.0, X = 0). At time 2 and delay 0.15, the newest known position is X = 1. Instead the interpolation buffer returns X = 0. A stationary sender then sends no correction. This affects what other players see. Packet order and frequency were not measured in game.

**Path.** `studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau:943-958,978-993` receives the unreliable event and pushes unconditionally. `o.lastAt = math.max(o.lastAt, sentAt)` updates only the standing pulse's age. `studio/services/ReplicatedStorage/DalbitFood/HandInterp.luau:73-83,89-108` appends by arrival order and returns the last appended slot when past all timestamps. The movement threshold at lines 48–57 suppresses a refresh. The original timestamps are available from `studio/services/ServerScriptService/DalbitFood/HandServer.luau:394-399`.

**Direction and regression.** Reject older timestamps on receipt or insert them in time order. Small local change. Ensure the criterion resets for a replacement character, and handle duplicate stamps. Add descending timestamps and a duplicate while wrapping the buffer to `studio/services/ReplicatedStorage/DalbitFood/tests/hand.luau:297-334`, whose current samples increase monotonically.

**06:22:12 UTC** Traced Dine updates and the switch offer through Setting, PlaceClient and PlaceCard. Verified timer cancellation, private MOON on tablet versus the shared Card rows and receipt watcher. Reviewed the effect parser, arm observer, frame loop, HandServer radius and interpolation buffer. The late-packet case follows from a descending timestamp pair, while the distant-rig cost applies only while remote characters remain loaded. Ledger updated. Remaining focus is model/stage management, generated data, cross-checks and evidence readback.

### FOOD-37 | Low | Confirmed | Performance | Grill cut counters outlive the last piece of each strip

**Trigger and impact.** A player repeatedly cooks strips or lifts and replaces the same strip on a busy grill. Each strip placement or re-adoption retains one additional numeric entry, even if the diner never cut the meat. With N placements and no pieces left, the table can still hold N cut counts until the table is deregistered or rebuilt. This small linear retention is separate from the player records in FOOD-19. No heap size or frame cost measured.

**Evidence.** `studio/services/ReplicatedStorage/DalbitFood/GrillCuts.luau:77-79,124-137` increments a unique strip ID and sets `grill.stripCuts[stripId] = 0`. Only sibling pieces on that grill need the cut sequence. `studio/services/ReplicatedStorage/DalbitFood/Grill.luau:145-146,262-286` removes the piece alone, and adoption gets a new ID, including the path from `studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau:215`. Even `clearTable` calls the same take loop in `studio/services/ServerScriptService/DalbitFood/FoodGrill.luau:435-453`. `studio/services/ServerScriptService/DalbitFood/Tables.luau:192,345-348,823-833` keeps the grill record across seatings. No other runtime writer clears stripCuts.

**Direction and measurement.** Retire a strip's count after taking its last sibling. Small local change, trading a bounded remaining-piece check on take for bounded retained entries. Count live keys after repeated full cycles and with one sibling left. Verify cut indices remain distinct for that sibling and after adoption, and compare post-collection heap after identical load.

**06:24:42 UTC** Resumed after context compaction around 06:23 UTC, reconfirmed restrictions and timing. Sampled the last model bodies and generated completeness checks through FoodMeshes, FoodMeshKeys, FoodMeshModels, SettingRecipes, FoodModelKit, FoodDishes, FoodMeat and FoodSides. Missing templates return before dress strips the parts, so rejected destructive fallback. Confirmed the cut-count lifetime through Tables.reset and FoodGrill.clearTable. Ledger is current for all paths. Completing readback of test coverage, current WRAPS tab consumers and verification limits.

**Additional evidence for FOOD-21.** The WRAPS tab shows the same ownership issue outside that 15-module group. `studio/services/ReplicatedStorage/DalbitFood/WrapsClient.client.luau:17,59` calls `WrapsTab.new(found)`, but WrapsTab locally means `require("./WrapBookView")`. The similarly named `studio/services/ReplicatedStorage/DalbitFood/WrapsTab.luau:24,60-81` calls WrapPicture and reads the dedicated columns and height described in `studio/services/ReplicatedStorage/DalbitShared/Kit.luau:14582-14589`. No external production caller turned up for that pair. The rendered `studio/services/ReplicatedStorage/DalbitFood/WrapBookView.luau:91-96,141-150` takes the words and classics, with sizing from HudLook and Layout.grid. A Kit edit to ColumnsWide would change the unused layout alone.

**Reproduction detail for FOOD-31.** Use a regular large table that has room for the initial dishes and basket. `studio/services/ServerScriptService/DalbitFood/Setting.luau:755-783` attempts a cyclic series of foods. `studio/services/ReplicatedStorage/DalbitShared/Kit.luau:236,13562-13564,14444,14568-14572,14634-14640` defines four banchan variants, six dishes for a regular table above two seats, and six plate slots. This makes ingredients two through four available for an isolated NAMUL attempt when those dishes fit. A two-top starts with only three dishes and would be a poor control.

### FOOD-38 | Low | Strong evidence | Reliability | A late R15 limb can leave hand interaction disabled after the character is complete

**Trigger and impact.** On a client with HandOn already true and a valid table scene, make the lower arm available after the initial setup. Once complete, the local player should be able to use their hand and nearby observers should see it. The local client can remain without its input bindings, and an observer that received an aim while the limb was missing can skip the pose even with subsequent valid samples. This depends on character assembly order, which was not measured live. It excludes intentionally unsupported rigs.

**Trace.** `studio/services/ReplicatedStorage/DalbitFood/HandRig.luau:72-89` warns once and returns nil. `studio/services/ReplicatedStorage/DalbitFood/HandClient.client.luau:719-725,757-766,806-809,824-849` returns before binding input and seat changes. The watch responds to HandOn, HandKey and handedness, not limb arrival. `studio/services/ServerScriptService/DalbitFood/HandServer.luau:447-457` writes only changed values. On the observer, `studio/services/ReplicatedStorage/DalbitFood/HandArm.luau:43-49` retains `o.rig = make(chain)` even on nil. HandClient lines 905-940,953-958,980-983 cache the observer, reuse it and skip the nil rig.

**Direction and regression.** Retry on required child arrival within the character's scope and detach when complete or disabled. Moderate complexity. Preserve handedness updates, avoid repeated retries on unsupported avatars, and check teardown on replacement. Exercise a delayed limb both locally and for another player. `studio/services/ReplicatedStorage/DalbitFood/tests/hand.luau:788-800` always returns a rig from its factory.

## Ownership and integration

- `studio/services/ServerScriptService/DalbitFood/Food.server.luau` constructs the shared FoodState records and connects Meal, MenuServer, FoodBus and the tick. Tables owns physical table registration and grills. FoodMeals tracks a player's active or held record, FoodSittings drives sitting turnover and FoodMoves transfers table contents. A meal key can outlive occupancy. Bond state and summary records cross that lifetime boundary.
- FoodGrill mutates the grill through the shared Grill rules. TableItems and Setting carry world entries, while ToolWorld, EatHandWorld and ToolActs bridge an entry to inventory, hands, placed food and dropped objects. Entry identities, recipes and food kinds serve different purposes. The client ToolIntent, HandClient and tablet views interpret those published values. A match between isolated rules tests does not establish agreement at these boundaries.
- Bars.server depends on Tables, MenuServer, FoodBus and TableItems alongside its Tower logic and celebrity connection. A bar seat must receive the right access policy as well as the right service address. Tableside.server binds TablesideVisit to the food grill seam and DalbitWork's hooks. Offer, claim, service completion and clearing involve separate owners.
- FoodMeshKeys and FoodMeshes supply definitions to FoodMeshModels. TableDetailClient manages nearby visual rebuilds and stage scheduling. Model selection, cached templates and rendered asset availability are distinct checks.

## Verification and gaps

I ran the following existing Luau scripts successfully by direct local execution. Names omit the `.luau` suffix.

- `studio/services/ServerScriptService/DalbitFood/tests/` — `bottle_tools`, `counter_seats`, `drinks`, `eat`, `eat_food`, `eat_wiring`, `food_follow`, `food_grillfor`, `food_hooks`, `food_sittings`, `food_state`, `food_wire`, `grill_credit`, `hand_acts`, `lay`, `meal_bites`, `meal_moon`, `meal_panels`, `npc_bite`, `open_tables`, `order_row_feed`, `order_tally`, `pair_in_hand`, `places`, `seat_tool_rules`, `set_downs`, `setting`, `spot_plans`, `spots_laid`, `tip_grip`, `tool_acts`, `tool_drops`, `tool_flip`, `tool_grip`, `tool_pose`, `tray`.
- `studio/services/ReplicatedStorage/DalbitFood/tests/` — `awayring`, `carryview`, `colourmemo`, `dininglayout`, `drop_rules`, `eat_fx_rules`, `foodactrules`, `foodmeshkeys`, `foodmeshrules`, `foodtone`, `full_rules`, `hand`, `hand_arm_rules`, `hand_company`, `hand_ghost`, `hand_rules`, `hand_stand`, `hotbar_item`, `hotbar_moment`, `hotbar_ring`, `hotbar_rules`, `input_gate`, `interact`, `meal_card_rules`, `mealpages`, `menubasket`, `menunavigation`, `menustate`, `menuview`, `order_row_fit`, `orderbar`, `partyclient`, `placewords`, `spots`, `tabletlayout`, `tabletscreen`, `tool_anim`, `tool_hit`, `tool_intent`, `tool_rules`, `work_stand_down`.
- `studio/services/ServerScriptService/DalbitTableside/tests/` — `tableside_visit`.
- `studio/services/ReplicatedStorage/DalbitTableside/tests/` — `tablesiderules`.

For `eat_wiring`, `meal_panels`, `tool_pose` and `tool_grip` I supplied the source text from the files named in each header through Luau's `-a` arguments. I also ran `python3 -B studio/services/ServerScriptService/DalbitFood/tests/world_names.py` successfully. These checks used existing fixtures, including stand-ins for world state. Reported reproduction steps elsewhere are control-flow traces or test scenarios unless explicitly marked as executed.

Direct `luau studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau` stopped loading BuildingFrame through the symlink. That launch did not reach the assertions. I did not run the temporary-file bundle drivers, the full Kit and mock-dependent suites, or any Studio or Play check. The remaining Luau test paths include fixtures and an in-game script. Generated data received sampled inspection, with no asset fetches or visual validation. Runtime timing, heap growth, network ordering, joins, physical clearances and multi-player interactions remain unmeasured. Cost estimates above are derived from code paths. Coverage depth is per path and does not represent line coverage.

**Cross-check on FOOD-05.** To exercise the positive bar score condition, use two bar diners and pour into a glass belonging to the second. `studio/services/ServerScriptService/DalbitFood/Tables.luau:240-248,364-365` includes registered tablet seats in ofSeat. `studio/services/ServerScriptService/DalbitFood/FoodBondWorld.luau:83-86,98-109,155-170` resolves the seat and recipient independently of the grant id. `studio/services/ServerScriptService/DalbitFood/FoodBond.luau:151-162,204-214` and `studio/services/ServerScriptService/DalbitFood/BondRules.luau:49-54` credit that pour at the bar. Use a served held grill meal and check the bar before returning to it. The grant requires a loaded profile and positive net bond.

**06:26:56 UTC** Checked retry and cleanup of local and remote hand rigs. Rejected an ordinary nil-scene leak because HandScene can use the seat itself and HandClient waits when it has neither a frame nor a seat. Rechecked the bar grant against seatKey, held keys and profile gates. The script list now matches the direct test records by path. Read back the coverage ledger and checked cited files and ranges against the checkout. Final checks cover report format and the baseline.

## Scope verdict

The largest player-facing risks are loss or misattribution of meal and bond credit across tables, stale service after turnover, and missing transitions between carried and plated food. A successful isolated ingredient, shot or hand test can still bypass the conversion that fails in play. The strongest cost findings identify repeated server scans and client rebuilds, with no live performance ranking. The ledger matches every assigned inventory path exactly once. I checked the report's finding headings, cited source paths and line-number bounds. The inspection covered the recorded main revision, including selected dependencies outside this assignment. Only this report was written.

I checked the saved list against the ledger and disk. The 79 passing Luau paths resolve uniquely. The ledger also includes fixtures and tests outside the direct checks.

End UTC 2026-12-26T06:27:36Z. Offline review complete.
