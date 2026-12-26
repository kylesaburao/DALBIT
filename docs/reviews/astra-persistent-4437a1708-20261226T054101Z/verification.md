# Director verification

## Director discovery, 05:43 UTC

### DIR-01 | Medium | Strong evidence | Reliability | Rejoining during a settings write can undo unrelated preferences

Settings persistence. studio/player/Settings.server.luau:79–97 keyOf/save assigns one key per UserId, builds a snapshot before UpdateAsync and unconditionally returns it ("return stored"). Lines 116–151 load into a Player-specific state. Lines 195–223 detach it before final write. studio/player/client/SettingsRules.luau:163–191 decode/encode all preferences and one-way seen flags. The single-writer guard at 291–325 belongs to one scheduler. No guard spans two Player objects or servers.

A turns on Reduce Motion and sees a venue notice, then leaves. If B rejoins before A commits, B loads old values. A commits. B only changes music volume. B's next write replaces both of A's changes, even though neither was edited in B. Expect disjoint settings to survive and a seen flag to remain true. Actual next load can restore motion and repeat the notice. Live overlap frequency unknown. No claim of profile currency loss.

I ran luau studio/player/tests/settings.luau (33 passed). In isolated Luau using the real SettingsRules, SettingsNames and PlayerNames with a single slider, toggle and flag, decode nil twice before any commit, set A.ReduceMotion and A.FlashSeen_A true, set B.Music to 0.5, then apply the two encoded snapshots as the server transform does. Stored music/reduceMotion/flashSeen_A went from 1/true/true to 0.5/false/false. This reproduces the transform conditional on ordering, without a real DataStore. Medium complexity. Merge touched fields against the latest valid record and preserve true flags. Test overlapping sessions in both completion orders and mutations while a write yields. Decide same-field precedence and avoid clearing dirty fields from newer revisions.

### DIR-02 | Medium | Confirmed | Reliability | A throwing cleanup drops older resources permanently

Shared lifetime helper studio/services/ReplicatedStorage/DalbitShared/Scope.luau:36–70 release/clean. It assigns "self.items = {}" before calling "release(items[i])" directly. A cleanup callback error aborts the reverse walk. Older callbacks and disconnects should still run once. A later clean has no reference to them. This can leave subscriptions alive after teardown. Confirmed helper behavior, no specific live leak observed. In isolated Luau load the unmodified Scope, add a callback setting released=true then a callback raising an error. Call clean under pcall and clean again. Observed false from pcall, released false, size 0. Low complexity. Protect each release and report failures after draining, preserving newest-first behavior, reentrancy and error visibility. Regression should include a throwing middle callback and a connection spy.

### DIR-03 | Low | Confirmed | Performance | Door labels require a full server world scan

studio/build/Build/Walls.luau:306–345 Walls.swing builds "Open" despite studio/services/ReplicatedStorage/DalbitShared/KitSwingDoors.luau:19–20 specifying "OPEN". studio/services/ServerScriptService/DoorWords.server.luau:18–30 corrects it on every server start via "workspace:GetDescendants()" then door:GetDescendants(). The expected uppercase prompt depends on a second writer. For N world descendants and matched door subtrees of size dᵢ the correction materializes and visits N + sum(dᵢ) entries once per server. This is source-derived work, no timing claim. Inspect both assignments and count traversal on a representative build. studio/build/Build/DoorSwing.server.luau:71–76 already collects its own prompts. Use the canonical text during construction and retire global discovery only after old built doors are covered, or reuse that local traversal. Low code complexity, moderate deployment risk for existing clones and snapshots. Compare server startup CPU and allocations, inspect prompt text on both fresh and retained doors. Cutting this scan does not eliminate independent food or client prompt discovery.

Rejected direct conflict between the house and club door releases. studio/club/ClubLifeDoors.luau:34–55 checks LifeState.held and restores the attribute while its own count is positive. studio/club/VenueStageSwaps.luau:38–74 targets Seoul, a different tree. Multiple writers alone do not demonstrate a lost hold.

## Adjudication starting 05:45 UTC

- ACCOUNT-01 — Confirmed, High. I traced ProfileRules.new:123–154 and Profile.server:135–137,170,732–736. Only purchase keys are added, and a search of non-test Luau found no assignment enabling settlement. ProfilePayments:46 requires both settings. MoonShopRules:116–134,343 returns a giftable card before the Robux-only policy check. MoonItemPaneView:186–196 tests affordability. A store-backed server refuses even a funded MOON gift. The hold is intentional. The defect is exposing the flow. Do not infer permission to turn payments on.
- OPS-01 — Confirmed destructive selector, conditional on an unchecked-out matching ref. I checked tools/land.sh:120,545–563,573–585. The lock protects only landing users. The wildcard includes nonnumeric branches before dry-run handling. A read-only git for-each-ref with refs/heads/hu* selected hud88 and hud88-ambient among others. No local land-sha-* match now. No destructive command run. High potential impact, limited likelihood, no observed loss.
- UI-02 duplicates DIR-01. Independently reproduced before reading UI evidence.
- LIFE-01 — Confirmed by trace. Brief 29:57–68 distinguishes walking from seated. HostRules.book:555–573 checks room and booker only. HostDesk:587–601,917–926 records bookings but reacquires only free seats. Claims:48–58 and LifeSeek:124–139,180–199 keep the same NPC owner. With no occupant, Seating.taken:176–183 returns false. HostTrail reads the map for directions, which cannot trigger Taken.
- SHOW-01 — Confirmed rollover and forfeit ordering. In an isolated copy of the mix modules I used the real MixLine and the rig setup from mix_line_panel_server.luau:1–154 with a successful renewal spy. Started a solo DJ with four present, no one queued, counted songs per configuration, started a vote at 1120 with a second YES, counted the last song at 1121, switched louder deck at 1123, voted YES at 1125. Observed renew 1 1123, OnDecks, then Forfeit and bar ending 2025. DeckSeats:81–83,103–108 and WorkShifts:246–260 turn renewal into an eligible completed clock-out before the next clock-in. Payout inferred, no real account credited. DJ workflow:173,344–348 makes turns separate but still requires forfeiture of the voted shift.
- SHOW-02 — Confirmed. PanelMusic:74–85 uses zone for pending display only, lines 192–200 and 236–240 instantiate and reveal each handed row. Playlists:200 publishes per zone. SkyDj:55 and DeckHooks:177–184 pass no zone. Mix.server:393–395 removes only from hall. Staff access limits who triggers it, not the wrong target.
- UI-03 — Requires live verification. I reproduced 298.656 vs 335.68 and 223.664 vs 247.84 px with actual HudFontMetrics.width at 16px before/after string.upper. MoonToast:30–40 selects mixed case. HudSlotPill:144–151 omits keep, HudText:189–190,249–253 uppercases. HudRegions:405–420 can reject an oversized row. Confirmed discrepancy, not engine text bounds or persistent invisibility. Verify the notice on a narrow portrait device before treating the visibility claim as demonstrated.
- SHOW-03 — Confirmed independently with the same real MixLine rig as SHOW-01, adding guest 5 and ending the host seat at 1123 instead of switching decks. Host closed Completed, no bar. Guest closed Forfeit with bar until 2025. MixLineTurn:64–87,245–265 defers a pair departure only during handover, then replaces the host. This is distinct from rollover but shares the need to preserve vote subjects until settlement.

#### Director path log

```
D default.project.json
D studio/services/ReplicatedStorage/DalbitShared/Scope.luau
D studio/services/ReplicatedStorage/DalbitShared/StoreRetry.luau
D studio/services/ReplicatedStorage/DalbitShared/Limiter.luau
D studio/services/ReplicatedStorage/DalbitShared/LatestReply.luau
D studio/services/ReplicatedStorage/DalbitShared/SayOnce.luau
D studio/services/ReplicatedStorage/DalbitShared/ProximityGate.luau
D studio/services/ReplicatedStorage/DalbitShared/PathFind.luau
D studio/services/ReplicatedStorage/DalbitShared/AmbientParts.luau
D studio/services/ServerScriptService/DoorWords.server.luau
D studio/player/Settings.server.luau
D studio/player/client/SettingsRules.luau
S studio/player/client/Settings.client.luau
S studio/player/tests/settings.luau
S studio/services/ReplicatedStorage/DalbitShared/KitSettings.luau
S studio/services/ReplicatedStorage/DalbitShared/KitSwingDoors.luau
S studio/build/Build/Walls.luau
D studio/build/Build/DoorSwing.server.luau
D studio/club/ClubLifeDoors.luau
S studio/club/VenueStageSwaps.luau
S studio/npc/LifeWalk.luau
S studio/npc/LifeVisits.luau
S docs/HANDOFF.md
S docs/ops/rules.md
S docs/DIRECTOR.md
S docs/ops/codex.md
S docs/ops/subagents.md
S docs/prompts/32-code-review-whole-repo.md
S docs/ops/README.md
S docs/DIRECTOR-HANDOFF.md
S docs/M1-HANDOFF.md
```
- SHOW-04 — Confirmed in my isolated MixLine rig. With player 1 seated, invoke onFilled(A) and onLouder(A) at +10, tick after Turn.OnAirSeconds, then onFilled(B) ten seconds later. Observed Completed and no seat after only two fills. MixDecksWatch:199–211 excludes a house-held deck, but a seated DJ's first fill leaves the core active. MixVenue:318–334 forwards both callbacks. MixLine:376–389 sends both to the counting logic. Handover branch confirmed by source only.
- LIFE-07 — Requires live verification. I checked brief 61:107–108,164–165, Furniture:71–76, VipBooths:65–90 and SeatPrompts:178–185. The booking owns the claim and attribute, not seat contact. No booth-specific disable found. Actual character contact, collision geometry and session behavior remain untested. Preserve the no-eviction decision.

### DIR-04 | Medium | Confirmed | Reliability | The band logger can acknowledge duplicate or missing batches

docs/detail-notes/eclipse-cues/tools/log_relay.server.luau:38–58,78–87 postOnce returns pcall's flag. A returned HTTP failure table is still a successful call. A lost response after writing instead retries the batch. docs/detail-notes/eclipse-cues/tools/recv.py:31–41 Handler.do_POST uses "wb" for zero and "ab" otherwise without comparing sequence numbers. log_tracks.client.luau in that directory:342–352,408–418 counts only failed or missing acknowledgments. tools/rs/registersongs/src/keep.rs:20–49 accepts any existing log with zero reported losses and copies it over the previous one.

A successful logging run should contain each batch exactly once. I invoked the actual Python Handler.do_POST with BytesIO request bodies, fake response methods and an isolated directory, no listener. Sending sequence 0 header, 1 batch1, 1 batch1 produced three 200s and header/batch1/batch1. The duplicate is demonstrated. Frequency of ambiguous responses and effect on downstream analysis are unknown. Medium complexity. Check HTTP success and acknowledge repeated identical sequence numbers without rewriting. Distinguish new attempts from late retries. Regress response loss, sequence gaps, non-success responses and restarting a track at zero. Avoid replacing a sound prior log on incomplete input.

```
D docs/detail-notes/eclipse-cues/tools/log_relay.server.luau
D docs/detail-notes/eclipse-cues/tools/recv.py
S docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau
D tools/rs/registersongs/src/keep.rs
S tools/rs/registersongs/src/main.rs
```
- FOOD-05 — Confirmed identity mismatch. MenuServer:299–305 admits CHECK via FoodHooks:147–149 at the actual seat, even while the grill is assigned. FoodFollow:69–73 selects a parallel tab. FoodMeals:551–567,651–666 records service separately, but :740–745 reads only meals[player]. FoodHooks:198–220 calls that getter after resolving the requested record. FoodBondWorld:291–293 passes the mixed pair on. FoodBond:204–214 deduplicates the positive grant by that ID. Conditional on a positive bond and a successful grant. No live currency transaction performed.

### DIR-05 | Low | Confirmed | Performance | Fall protection repeatedly resolves the same owner in a scan

studio/player/Updraft.server.luau:237–258,323–325,401–406 calls built(U[e.owner]) for every edge on each scan. Every call splits the dotted string and walks from workspace. studio/build/Kit.luau:15914,15953–15960 defines a 0.1 s scan wait and two owner paths. studio/player/tests/updraft.luau:130–138 expects two park guards plus ring runs when both are present. The same non-yielding scan should see one result per owner. For E edges, O distinct owners, E−O avoidable splits and path traversals per scan, nominally up to about ten scans/s, independent of player count. No timing measurement. Also inspect studio/player/client/UpdraftRules.luau:275–300 and UpdraftStand.luau:237–248 if profiling this system. Each qualifying stand can rescan the same edge list for one owner and position, up to E×S visits for S qualifying stand faces per zone query, conditional on actual stand layout.

Low complexity. Resolve each owner once per refresh and compare attribute changes and traversal counts on addition/removal of either root. Avoid caching past a refresh. For stand checks first measure eligible face counts and CPU per Heartbeat and server player scan. Extra memoization can cost more than early exits in simple layouts.

## Evidence inspected before and during separate confirmation dispatch

- ACCOUNT-05 — Confirmed draw and missing trigger. I ran the real GoalRules.ensure and swap with day 20813, seed 10033, empty roles, no missing card and Umbra undiscovered. TonightPhoto became TonightGift, second swap false. Non-test PhotoTaken matches only define or consume it. Goals.server:223–239 reads ProfileApi events. FoodHooks:274 fires the distinct food event. No active product IDs found in KitStore and ACCOUNT-01 limits MOON gifts. Dependence on rollout matters for the gift alternative.
- FOOD-07 — Confirmed missing class on authored anchors. Kit.tabletPlace:13112–13132 sets no class. Tables:458–470,690–711 treats an existing place as Assigned by default, even though bare set-down keys are Open. FoodTablets:206 copies the derived value onto a different object and :482–489 filters vacancy candidates. Brief 31:94–99 requires open ordering and clearance. Live tagging and actual accumulation require verification.
- FOOD-09 — Confirmed by trace. FoodSittings:142–158 clears physical settings and grill after the grace period when no hold remains. FoodMeals:460–463,531–536 and FoodFollow:58–60 retain a grill record for the longer hold independent of CHECK. FoodState:124–135 still includes its key. FoodBond:180–193 cannot drop it while present, FoodSummary:166–173 sums records by key. Requires no new seat for the first diner during turnover.
- OPS-15 — Confirmed by static inspection only. tools/rs/gate/src/proc.rs represents signaled exits as completed with negative code. lint/stylua.rs:60–76,146–147 initializes zeros, checks the output but ignores status on Done, unlike TimedOut. store.rs:290–315 can retain counts. No formatter interrupted, no actual contamination observed or gate/cache modified.
- MOTION-10 — Confirmed branch. SkyCarPilotProbe:100–116 and SkyCarPilotApply:193–243 use the same finite downward search. Kit:16529,16564 permits height above tower tops but probes 800 studs. On no hit, dismissal executes setOut at current coordinates and death holds the car without moving. No live trajectory or eventual rescue inferred.
- LIFE-14 — Confirmed conditional stall. LifeStaff:503–537 returns after postEmpty on either failure. KitNpc:96,398 gives one Pass worker. LifeFood:71–85 and HouseRules:520–530 remove only explicit zones, which this post lacks. Service:216–246 needs role and zone. Jobs:169–185 exits with no held shifts. Kitchen:217–232 needs Plate. Guest plating, a player shift or a restart may intervene. No measured frequency.
- MOTION-11 — Confirmed by independent calculation. SkyCarPilotApply:193–202 and SkyCarPilotFlights:90–121 use the standard plan and pivot to its samples. SkyCarPath:267–285 uses 3D separation and the same outward vector here. At halfway, lateral offset is 0.75 × 0.6 × |300 + 0.5 − 30| = 121.725 studs matching the motion review. The horizontal derivative changes sign there. Physical contacts untested.
- MOTION-12 — Requires performance measurement on a server. I confirmed 2 + sum(floor(2πi), i=1…10) = 342 candidates, each with up to eight bearings, from Kit:16801–16808 and SkyCarPilotPlace:105–116. SkyCarPilotServer:93–121 calls dropIn and eagerly generates corridor before sweep. Motion measured a synthetic CPU case. No claim that 2,736 plans or those timings are typical.
- LIFE-16 — Confirmed ordering under immediate task.spawn semantics, requires live verification of loss frequency. LifeSkyCar:533–539,565–578 spawns a watch before the first nonnil skyCarLeave assignment. Both equality checks fail on immediate entry. SkyCarTrips:103–114 excludes Waiting and :124–132 excludes held cars. Normal boarding and explicit finish are separate paths.
- VO-01 independently corroborates OPS-01. VP-01 corroborates SHOW-01. VD-01 corroborates ACCOUNT-01. All three sets of investigation timestamps overlap, so these are independent traces of the same causes.
- ACCOUNT-16 — Strong evidence, partially confirmed. ProfileLocks:58–90 accepts any prior saved shift. ProfileRules:484–497,569–574 initially merges a locally affordable entry and can later refuse it. WorkAccess:64–87 checks the current view for admission. WorkShifts:261–276 has no corresponding revocation, and ProfileShift:83–108 can credit by job/time. Permanent access depends on completing a qualifying shift despite rejection. Verify with overlapping sessions before asserting incidence.
- ACCOUNT-17 — Confirmed section replacement conditional on two sessions. GoalsRun:128–137 submits the entire goals section. ProfileStoreFields:86–90 replaces it, ProfileRules:493–497 restores only acknowledged purchases. Unlike DIR-01 the owner here is the profile ledger. A per-session writer alone cannot resolve cross-session conflicts.
- VP-02 independently corroborates SHOW-04.
- LIFE-18 — Confirmed. LifeHost:51–61 prunes departed players, not the host. Lines 103–117 enqueue every player crossing, Staff:507–516 deduplicates active arrivals only. LifeHost:131–152 accepts the current holder and consumes the queue without identity comparison. JobPress:354–362 rewards nonnil including zero.
- VP-04 independently corroborates SHOW-03. VO-02, VO-03, VO-04 and VO-05 independently reproduce OPS-02, OPS-05, OPS-06 and OPS-07 respectively.

## Mapping and independent verification

- VP-06 corroborates SHOW-02. Same missing venue identifier.
- Rejected EmoteWheel startup concern. Its explicit metadata is absent. In an isolated offline build using the current emitLegacyScripts setting, both EmoteWheel.client.luau and Settings.client.luau with explicit Client metadata emitted RunContext 2. No place operation.
- Offline rojo sourcemap counted 2,130 script nodes. I resolved 7,392 quoted relative require occurrences in non-vendored mapped Lua/Luau sources by instance path, ignoring whole-line comments. No missing target, duplicate instance key, mapped tests folder or cycle in this graph. Includes type-only imports. Does not resolve dynamically loaded names. 1,290 ReplicatedStorage nodes referenced 33,171,493 bytes of disk inputs, including 24,394,011 for DalbitClub. This is source volume only, not network bytes, memory or evidence that all modules execute.
- VD-04 — Partially confirmed. FoodMoves:152–157 mutates the key. FoodRules:167–169 changes the resulting ID even with a constant start. ProfileRules:801–816 credits each ID. DECISIONS:1995,2011 names both a sitting and a table key, while interfaces:220–222 treats a move as the same meal. A second payment follows mechanically, but the table-key decision makes intent ambiguous. Rank Medium pending design interpretation. Preserve both tests and the discrepancy.
- LIFE-22 — Confirmed wrong-floor predicate. LifeWalk:174–180 protects only the shortcut. NpcWalk:256–258,673–676 zeroes the vertical dimension even after a route exists, then :765–772 returns success. NpcParty:283–286 repeats the check. Identical horizontal coordinates separated by a full floor evaluate as zero distance.
- VD-02 independently corroborates ACCOUNT-02. Conditional on payment rollout. VD-03 matches ACCOUNT-20. VO-07, VO-08 and VO-09 match OPS-04, OPS-08 and OPS-09. Distinguish VO-06's elapsed budget policy from OPS-10's failure to terminate a child.
- VD-06 — Confirmed. WorkTeam:84 calls grantPlay and ProfileRules:930–933 labels it Play. GoalsSignals:35–45 translates only configured GrantEvents. GoalsConfig:95–107,177 expects Team. ProfileApi:14–15 expressly acknowledges the producer gap. This is a separate goal signal from Photo or Gift.
- VD-07 corroborates the photo side of ACCOUNT-05. No separate goal count for this duplicate.
- VP-07 — Partially confirmed. MixBound:87–101 passes both player location and held line to MixBind:24–28. MixVenueLine:32–41 prioritizes held venue. MixEngine:724–745 tears down the old chain, MusicSync:73–86 stops the handed house source. MusicRooms:146–161,193 still expects door spill. A queued listener can therefore bind to the wrong live mix. Verify actual audio and zone transition duration in Studio.

### DIR-06 | Low | Confirmed | Reliability | Legacy Seoul precheck reports process success after failed checks

docs/detail-notes/seoul/s1-handover/precheck.sh:82–86,131–148,175. A caller runs this historical merge helper and consumes its exit status. Regeneration, validation and suite status are saved for printed diagnostics but the final call is "finish 0". A failed suite still reports success to a wrapper if execution reaches the summary. This can mislabel a merge rehearsal. It does not establish an active land.sh bypass. Reproduction by control flow only, no merge performed. Set SUITES nonzero in a pure status fixture, trace the final argument to exit. Low complexity. Mark this historical tool as non-authoritative or propagate the recorded failures after the summary. Check both success and one failed stage with stubbed commands if revived. Preserve diagnostics and avoid touching the protected gate.
- FOOD-15 — Confirmed. TableItems:174,213 uses tostring(nextId), ToolWorld:315 copies the numeric string as Id, HandTools:206–208,326–329 reads it for menu semantics. ToolHit:76 looks up the Soju key from Kit:13374. The resulting false fullShot excludes ToolIntent:280–289 even against a correctly classified beer.
- OPS-29 — Confirmed conditional destination error. tools/rs/mcheck/src/flush/run.rs:11–41 canonicalizes only the root. tree.rs:56–65 returns success on an existing .git and matching branch name. Lines 151–168 push from that target. This checkout's progress worktree appears in git worktree list, so the stale-sibling scenario is not established locally.
- OPS-30 — Confirmed scope error independent of OPS-29. tree.rs:110–130 stages --all, considers every cached row and commits without a path filter. run.rs:35–41 calls it even if no files were copied. No publishing test performed.
- VO-14 corroborates OPS-16 about cached diagnostics. VO-13 is a path encoding defect, distinct from concurrent target pruning in OPS-26.
- OPS-31 — Confirmed conditional omission. git check-ignore status/director.jsonl succeeds. Writer choice in call.rs:47–63 is reusable across clones, journal.rs starts an empty tail at zero. flush/copy.rs:91–107,145–168 takes the maximum published sequence then excludes all local rows at or below it without comparing contents. Distinct new rows with reused numbers are skipped.

## Additional lifecycle checks

- FOOD-18 — Confirmed for stowed carried items. FoodMoves:155,213 changes the meal key. The copy created at adoption in ToolActs:365–398 is separate. FoodMeals:229,598 and MealMoon:77–87 require a matching carried key or a pending reissue. The pending exception prevents this failure for some handovers. Verify with one stowed item and zero earlier bites.
- VD-10 and ACCOUNT-03 — Confirmed mechanism. WorkAccess:64–70 allows the free role, Profile.server:686,701 has a real readiness interval, ProfileRoles:156–166 discards the only initial ClockIn. Later successful load does not synthesize a clock-in. Retain High for a whole shift of lost progression, conditional on delayed loading. Test a gated initial read followed by one completed job.
- VP-10 — Partially confirmed. Visit.reclaim at LifeCelebParty:670–675 calls the local return path. ClubLifeGuest:166–189 and ClubLifeTrip:75–77,298–315 retain independent ownership until later return. Test a hand held past LentLimit in a live place to establish duration and visible overlap. No assertion about prevalence.

### DIR-07 | Low | Confirmed | Quality | Food uses a second copy of the shared cleanup helper

Lifetime ownership. Compare studio/services/ReplicatedStorage/DalbitFood/Scope.luau:16–72 against studio/services/ReplicatedStorage/DalbitShared/Scope.luau:20–76 with diff -U0. Only the header differs and they are distinct regular files. studio/services/ReplicatedStorage/DalbitFood/TabletsWatch.luau:12,22 and studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau:64 resolve the food copy. The shared module names itself the common owner. A change tested in the shared scope can leave the food HUD on the older behavior, including DIR-02. No current behavioral divergence claimed. Low complexity to use the existing shared dependency, retaining an alias if external readers require it. Verify all require sites, execute the shared lifetime tests and exercise food HUD teardown. Keep offline module resolution working.

```
D studio/services/ReplicatedStorage/DalbitFood/Scope.luau
S studio/services/ServerScriptService/DalbitWork/WorkAccess.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileRoles.luau
S studio/services/ServerScriptService/DalbitFood/FoodMoves.luau
S studio/services/ServerScriptService/DalbitFood/FoodMeals.luau
S studio/npc/LifeCelebParty.luau
S studio/club/ClubLifeGuest.luau
S studio/club/ClubLifeTrip.luau
```

### DIR-08 | Low | Confirmed | Reliability | Arrival measurement installer can be generated with an empty client

Offline brief 26 diagnostic harness. docs/detail-notes/26/arrival-lag/build.sh:4–7,38–48 validates a string delimiter but silently accepts grep's read failure and ignores failed cat calls. The output file is opened directly. A missing client source should stop generation while retaining any usable installer. Instead the final echo succeeds, leaving the ride measurement without a client. docs/detail-notes/26/arrival-lag/runbook.md:33–34 depends on this generator. Isolated control with all three inputs regenerated the exact checked-in bytes (cmp status 0). Repeated with only ArrivalLag.lib.luau and ArrivalLagServer.luau under scratch src and an empty snippets directory. Shell returned 0 after two error diagnostics and emitted an empty CLIENT long string. No Studio calls. Low complexity. Require readable inputs and a successful complete temporary output before replacement. Test missing input and unwritable destination plus byte parity on the complete fixture. Preserve the closing delimiter check. This affects diagnostic reuse only.
```
D docs/detail-notes/26/arrival-lag/build.sh
S docs/detail-notes/26/arrival-lag/README.md
S docs/detail-notes/26/arrival-lag/runbook.md
M docs/detail-notes/26/arrival-lag/snippets/E2_install.luau
```

### DIR-09 | Low | Confirmed | Bug | Arrival patch test passes both empty coverage and a failed round trip

Diagnostic test contract. docs/detail-notes/26/arrival-lag/tests/run_patch.sh:6–19 walks an absolute path to a different checkout name, yielding zero scripts if absent or checking another clone if present. docs/detail-notes/26/arrival-lag/tests/patch_roundtrip.luau:19–32 prints mismatches without failing. A user relying on exit status can approve an unsafe patch. In scratch, prepend “local FILES, ARGS = {}, {}” and run the unchanged Luau test. It prints 0 ok, 0 bad and exits 0. Repeat with FILES containing one string "__ALRS" and ARGS containing 1. It prints MISMATCH, 0 ok, 1 bad, exits 0. E9_restore.luau:29 really replaces this sentinel. Synthetic collision only. Resolve the active checkout, fail on empty or nonzero mismatch count, and propagate fixture generation errors. Small change. Recheck those fixtures plus one ordinary positive case. Scope this check to the intended scripts and keep separate from live place certification.
```
D docs/detail-notes/26/arrival-lag/tests/run_patch.sh
D docs/detail-notes/26/arrival-lag/tests/patch_roundtrip.luau
S docs/detail-notes/26/arrival-lag/snippets/E3_patch.luau
S docs/detail-notes/26/arrival-lag/snippets/E9_restore.luau
S docs/dashboard/index.html
S docs/dashboard/README.md
```

Control for DIR-09. The same round trip on a scratch bundle of all 87 tracked non-test studio client scripts in this checkout reported 87 ok and zero bad. It therefore exposes a test weakness without showing a current source collision.

### DIR-10 | Low | Confirmed | Bug | The phase board omits a dated pass from its total

Documentation dashboard. docs/dashboard/index.html:36,101–103 describes completed reviews, counting only exact "Pass" values. docs/dashboard/phases.json:9 records phase 5c1 as Done with "Pass (2026-10-29)". On the saved dataset, counting exact review literals gives 7/18 while including just that explicitly dated pass gives 8/18. Other Done rows without an unambiguous pass excluded. The board understates reviewed progress if loaded with these local inputs. Remote data and board activity unknown. Low complexity to keep review status categorical and move dates into the note, or accept the dated form explicitly. Test bare pass, dated pass, failed review and blank against the calculation. Maintain compatibility with the dataset fields.
```
S docs/dashboard/phases.json
M docs/dashboard/budget.json
M docs/dashboard/questions.json
```

## Section persistence and initial loading

- VD-12 — Confirmed. EatMomentsWorld:145–155 checks read availability, FoodWraps:92–123 uses it to submit the new set. ProfileApiRuntime:183–208 distinguishes availability from authority. Bundled food_wraps.luau with kit and studio/npc/tests/kit.luau, 9 passed. This fixture's unloaded=false path misses the live adapter. Further proof below.
- VD-13 and ACCOUNT-17 — Confirmed same cause for goals. Serializing writes in ProfileSaves protects a single session. Goal draws are still replaced as a unit by independent sessions, even on successful reads. Receipt acknowledgment union and stable reward IDs do not reconcile the rest of the state.
- VP-12 and UI-01 — Confirmed unbounded wait at LoadingScreen:129–146 after the black GUI is mounted and before the loop at 332–347. KitLoading:25–28 specifies 30 seconds. Keep High for potential indefinite loss of access. Requires live verification for frequency and client recovery. The case requires a delayed or absent Loaded event or a blocked require.

Reproduction for VD-12 and VD-13. Used the first 130 lines of studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau for parameters R and real modules in an isolated Luau bundle with Plan and kit. P = ProfileRules. Make saved=P.fresh() with saved.sections.wraps.found holding a and b. P.session("returning", nil, false) sees no wraps. P.setSection of wraps containing only c succeeds. On P.merge(saved, session.ledger, R) the flags a,b,c are nil,nil,true. Calling P.loaded(session,saved) then P.section also returned nil,nil,true. For a fresh pair of loaded sessions with different IDs set goals to {left=1,right=0} and {left=0,right=1}. Merge the first ledger then the second against the result. Observed 0,1. Synthetic section payloads demonstrate replacement in the actual merge engine. These are distinct producer failures requiring authority on failed read and reconciliation between concurrent loaded sessions respectively. No datastore traffic.

```
S studio/first/LoadingScreen.luau
S studio/services/ServerScriptService/DalbitFood/EatMomentsWorld.luau
S studio/services/ServerScriptService/DalbitFood/FoodWraps.luau
S studio/services/ServerScriptService/DalbitFood/tests/food_wraps.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileApiRuntime.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileStoreFields.luau
S studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau
```

- Rejected extending VD-12 to goal reads during the same outage. GoalsRun:243–245 defers when authority is missing and this is not a session-only profile. This guard does not address two successful overlapping sessions.
- OPS-42 — Confirmed conditional data loss. docker/wsl-setup.sh:349–361,377–378 never checks skip at EOF. An unmatched opening marker makes the filtered remainder end early, and cat then overwrites the original. Applies to a damaged block. A balanced ordinary block retains the tail. No user profiles read or written.
- OPS-43 — Confirmed command-chain defect. tools/land.sh:375–387 mounts the canonical path but changes to PWD with a semicolon in a new zsh -lc. The && join protects only subsequent checks. docker/compose.yaml:23–36 sets a usable main working directory. A missing logical path with a valid physical mount can therefore test main. A nonzero docker invocation itself is caught. Container behavior remains untested.
```
S studio/services/ServerScriptService/DalbitGoals/GoalsRun.luau
S docker/wsl-setup.sh
S tools/land.sh
S docker/compose.yaml
```

- VD-15 — Confirmed. Independent corroboration of FOOD-18 using the same stow before SWITCH path. One underlying defect.

## Additional tests and counterexamples

- FOOD-25 — Confirmed. In an isolated copy, used the first 111 lines of studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau as a fixture. Place Brisket, Thin at 0 with ACTOR, advance clock to Grill.times("Thin",G).burnt, lift, then call hand.step(clock). Observed dirt 1, penalties 0. Repeating with step also immediately before lift gave dirt 1, penalties 1. FoodGrillHand:149–165 checks only pieces still on the grill, :192–203 treats only Done as success. Retain Medium in consolidation. A timing-dependent difference in bonus eligibility, with no evidence of severe economy-wide impact.
- UI-23 — Confirmed same MOON gift refusal as ACCOUNT-01 and VD-01. Profile.server:733–736 checks before target resolution. Session-only success is a misleading control.
- VO-29 and CITY-13 — Confirmed repeated work. Requires performance measurement. Accept the Medium correction. towers.rs:126,134 opens shared flat cache and sets checks, run.rs:284 bypasses cache reads, store.rs:133–155,181 enumerates during put. Retain fresh validation and measure directory enumeration separately. No elapsed savings established.
- Shared guards. DanceGate.canDance receives the same health and SeatPart/Sit condition at Emotes.server:349 and DanceHudDance:232. Rejected a difference at admission. FrameAttributes rejects partial frames. Updraft.server:190–262 assembles children before parenting config. Rejected an assumed server-side partial publication. Late arrival on clients remains unmeasured. HudLayout.proxy reads through every time, so a stale cached value in that helper is unsupported. Dancegate and hudlayout passed 1 and 4 tests. Direct frameattributes invocation failed on the BuildingFrame symlink. Its documented luau_bundle invocation passed 3/3.
```
D studio/services/ReplicatedStorage/DalbitShared/DanceGate.luau
D studio/services/ReplicatedStorage/DalbitShared/FrameAttributes.luau
S studio/services/ReplicatedStorage/DalbitShared/HudLayout.luau
S studio/services/ReplicatedStorage/DalbitShared/tests/frameattributes.luau
S studio/services/ReplicatedStorage/DalbitShared/tests/hudlayout.luau
M studio/services/ReplicatedStorage/DalbitShared/tests/dancegate.luau
S studio/player/Emotes.server.luau
S studio/club/client/DanceHudDance.luau
S studio/sound/client/WeatherPlace.luau
S studio/sound/WeatherSound.server.luau
S studio/services/ServerScriptService/DalbitFood/tests/grill_credit.luau
S studio/services/ServerScriptService/DalbitFood/FoodGrillHand.luau
S tools/rs/seoul-facades/src/run.rs
S tools/rs/seoul-facades/src/bin/towers.rs
S tools/rs/cache/src/store.rs
```

## Non-source coverage

Decoded 208 PNGs and eight JPEGs locally, checked the WOFF2 header and declared file length and tested all 127 ZIP entries by CRC. All passed. All 218 tracked binary file digests were distinct. Binary inventory coverage is mechanical unless an individual reviewer recorded more. No aesthetic, accessibility or rendered-game verdict from these checks. The 114 non-directory files in docs/ui-spec/moonlight-hud.zip have disk counterparts, four with changed contents (README, source/generator/kit.py, source/tools/check.js and export.js). Components.dc.html and components.md are disk additions. No broken active package contract inferred. docs/ops/ui-loop.md:13,56 and docs/ops/rules.md:333 use the unpacked directory.
```
S docs/ui-spec/moonlight-hud/README.md
S docs/ui-spec/moonlight-hud/source/tools/check.js
S docs/ui-spec/moonlight-hud/source/tools/export.js
S docs/ui-spec/moonlight-hud/source/generator/kit.py
S docs/ops/ui-loop.md
```

### DIR-11 | Medium | Confirmed | Reliability | The default suite inventory misses standalone order and room tween regressions

Offline discovery. tools/rs/whichsuites/src/discover.rs:20–22,49–83,130–176 and tools/rs/whichsuites/src/patterns.rs:224–226 require a command header or the exact inline prefix ending in a colon. studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau:2 says “Run from the root with luau” and studio/sound/tests/room_tween.luau:2 says “Run from the repo root with luau”. Neither matches. No wrapper invokes these scripts by name. Thus even full discovery omits their order transfer and stream-out cancellation assertions despite docs/ops/gates.md:26–37. Reproduce by matching their first 60 lines against the three command patterns, then running each directly with luau. Both printed 1 passed, 0 failed. Low complexity to use canonical headers in these files. Verify both appear in --list and the relevant focused selections. Avoid registering helpers that explicitly depend on another wrapper.
```
S docs/ops/gates.md
S tools/rs/whichsuites/src/discover.rs
S tools/rs/whichsuites/src/patterns.rs
S studio/services/ServerScriptService/DalbitBars/tests/run.sh
S studio/services/ServerScriptService/DalbitFood/tests/order_tally.luau
S studio/sound/tests/room_tween.luau
```

DIR-11 extension. Found six additional standalone files with the same symptom, eight total. At line 2 of each, “Run:” or “Run from repository root:” fails the exact patterns. The active adapter tools/rs/suites/src/select.rs:45–47 uses this same discovery. Checked other references to these names. Ran HUD controls and focus directly, photo and transit matrices with their indicated Kit and stub arguments in the bundler. All passed, including the 17-screen transit case. Motion independently recorded travel layout and VIP request passes at 05:59. Excluded the two DalbitBars scripts because tests/run.sh explicitly bundles them. The boutique mock and foodmodels are also wrapper inputs. This is a source-derived registration check, no workspace-wide runner invocation.

```
S tools/rs/suites/src/select.rs
S studio/player/tests/hud_controls.luau
S studio/player/tests/hud_focus.luau
S studio/player/tests/photo_matrix.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_layout.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/travel_matrix.luau
S studio/services/ReplicatedStorage/DalbitSkyCar/tests/vip_request.luau
```

- FOOD-28 — Confirmed state loss. ToolActs:543–560 calls world.pieceOf and g.land before hold.putAway and finished. Grill.encode/decode:361–424 has no saved bite field and EatFood:785–795 restores only from the new source. A piece returned after one bite can therefore begin again. Medium impact given the separate reward cap. No evidence of unlimited currency.
- VD-20 and FOOD-09 — Confirmed stale visit after CHECK. Brief 22:399–404 explicitly ends a re-taken place on standing without a new order. FoodMeals:460–469,522–536 does not consult checked at expiry and refreshes lastAt on same-key reseat. This also explains lingering totals on turnover. Count once. Distinct from an unclassified open bar anchor.
- VD-19 and FOOD-06 stay separate. Recognition of a paid entry by its ID differs from recording a non-rewarded dining event. A corrected prefix alone would still omit non-new wraps. VD-09 is one example of the work-role attribution issue in ACCOUNT-09.
- Citation notes. MOTION-16 and UI-15 both already have append-only corrections. Use docs/prompts/75-sky-car-exit.md:33–39 and docs/prompts/30-updraft-edges.md:26–29 respectively. The Catalogue symlink line citation resolves in its 2,042-line target.

- FOOD-31 — Confirmed by running actual EatHandWorld.laidAttrs → FoodActRules.entryKind → wrapContents in a temporary mirror. Used one untaken entry on spot A of the leaf plate, item Spinach, synthetic attribute names and the Piece, Leaf, Bottle and Glass keys. Side and Morsel both emitted FoodKind Morsel, retaining their individual hand kind. entryKind returned nil for both and each produced zero candidates. Control Piece returned one candidate. A laid Wrap correctly produced zero and must remain excluded. Kit:14568–14572 requires three non-meat fillings for NamulSsam. Pure rules tested with preclassified ingredients skip this failure.
- FOOD-32 — Partially confirmed. Spots:108–110 admits Side and Eat:304–313 adopts picked tools. ToolIntent:232 restricts Grill to Piece. ToolActs:507,549–554 excludes an ordinary PutBack and refuses a non-Piece grill action. No evidence the older hand-only path helps the adopted Tool user. Live availability of any other input remains unverified.
- BUILD-31 — Confirmed possible circular wait by trace, not a measured hang. Python SLOTS_PER_CORE=2 and Rust SLOTS_PER_CORE=3. Four CPUs leave 4 and 6 slots respectively. A Rust caller retains slots 0–3 between takes (pool.rs:319–338). The multi lock covers other batch takers. A Python single taker can then hold the common queue awaiting any of 0–3 (machine_lock.py:242–270), while Rust needs the queue for 4. No inherited slots assumed. This needs a request above the smaller pool size and a particular interleaving. No machine lock manipulation.
```
S studio/services/ServerScriptService/DalbitFood/EatHandWorld.luau
S studio/services/ServerScriptService/DalbitFood/EatFood.luau
S studio/services/ServerScriptService/DalbitFood/EatNames.luau
S studio/services/ServerScriptService/DalbitFood/Eat.luau
S studio/services/ServerScriptService/DalbitFood/ToolActs.luau
S studio/services/ReplicatedStorage/DalbitFood/ToolIntent.luau
S studio/services/ReplicatedStorage/DalbitFood/Spots.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodActRules.luau
S studio/gates/machine_lock.py
S tools/rs/common/src/machine_lock/mod.rs
S tools/rs/common/src/machine_lock/pool.rs
```

- VD-22 — Confirmed by trace. The Cart_1 attachment at Service:1532 shares FOOD-07's missing Class. There is also a distinct downstream assumption. FoodHooks:96–112 returns no seat for a standing player without a held assignment. LifeFood:154–176 explicitly drops place in that case and derives no group, while Bars.server:341–350 also fails with no seat. Even with correct membership, standing service lacks a destination. Count VD-22 for that second cause alone.
```
S studio/build/Build/Service.luau
S studio/services/ServerScriptService/DalbitFood/Tables.luau
S studio/services/ServerScriptService/DalbitFood/FoodHooks.luau
S studio/npc/LifeFood.luau
S studio/npc/Kitchen.luau
S studio/services/ServerScriptService/DalbitBars/Bars.server.luau
```

- VP-23 — Confirmed independent overlap with MOTION-10. SkyCarPilotProbe:100–116 returns nil on a missed ray. SkyCarPilotApply:194,217–225 includes the no-ground fallback. The trigger is a miss within the probe depth, not altitude alone. A lower rooftop can supply a valid hit.
- VD-23 — Confirmed coverage gap, strong evidence for the cumulative impact. Brief 22:634–637 makes the seven horseshoe booths Assigned, distinct from Open counters. Kit:15533–15538 names GlassBar_Lounge. FoodTablets:482–489 chooses Open or set-down keys and FoodSittings:142–166 iterates grills. This means even a correctly classified non-grill Assigned booth misses both clearing paths. Verify full turnover in Studio. Distinct from FOOD-07.

## Reference resolution

Use the directory of the named module when a later line in a report uses a shortened path. The following identify potentially ambiguous Rust crates and Luau roots in the source evidence. File counts include symlinks separately. Line numbers on a symlink refer to target contents.

- ASSETS-01 cites both src/fill.rs and tests/fill.rs in tools/rs/idfill. ASSETS-12 and ASSETS-14 use tools/rs/luaupage, including its reader and tests.
- CITY-21 and CITY-22 use tools/rs/numerics/src. CITY-28 uses tools/rs/seoul-facades/src/run.rs. CITY-29 uses tools/rs/seoul-stadium/src/doors/page.rs.
- LIFE-14 uses studio/npc/Service.luau. LIFE-24 uses studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau. Kit line references for CITY-06 and SHOW-07 resolve to studio/build/Kit.luau.
- OPS-11 and OPS-14 use tools/rs/suites/src. OPS-15 through OPS-17 refer to tools/rs/gate/src. OPS-20 and OPS-21 use tools/rs/checkset/src/select.rs. OPS-22 uses tools/rs/checks/src/report.rs.
- OPS-24 uses tools/rs/mjob. OPS-33 uses tools/rs/mcheck/src/notify.rs. OPS-35 uses tools/rs/common/src/machine_lock/files.rs. VO-40 uses tools/rs/tablemeshes/src/generate/ids.rs.

- LIFE-63 — Partially confirmed. LifeClock:159–179 clears retired before NpcBody.enter:380–386 yields. LifeController:268–276 can then call LifeStaff:305–326. Staff.update may reserve a job, Service:218–231 excludes reserved jobs, and Food.freshMachine at LifeFood:496–499 discards the claimant's state on return. The isolated queue result supports the consequence. Requires live verification for the intervening controller step.
- MOTION-47 — Confirmed missing support test. SkyCarPilotApply:148–169,205–219 checks below the center then places at distinct door offsets. LiftBodies:252–261,374–399 frees and applies hip height to the supplied pose. It does not look for support beneath the exit. A platform narrower than the separation of exit points can pass the center probe. Verify actual landing sites and recovery in Studio.
- Nested scope audit. Scanned authored studio files for directly assigned Scope.new objects registered with add. Four matches in SeatClient, SkyCarChatBox, SkyCarPilotLink and SkyCarSeatWatch. LIFE-05 and MOTION-20 share an unsupported child lifetime contract. The retained list after explicit cleanup is an additional sky car symptom. Separate from DIR-02, which concerns a callback that actually throws.
```
S studio/npc/LifeClock.luau
S studio/npc/LifeController.luau
S studio/npc/LifeStaff.luau
S studio/npc/NpcBody.luau
S studio/npc/Staff.luau
S studio/npc/Service.luau
S studio/lifts/LiftBodies.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotApply.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotProbe.luau
S studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotPlace.luau
```

- SHOW-31 — Rejected as a current defect. The fast-playback interval calculation omitted the active coordinated writer. The author ran the integrated mock with three tracks and reported no sub-50 ms dark-to-lit pairs in the sampled windows. This is negative evidence for the claim, not certification of all live effects. Retained in the original report and excluded from consolidated counts.

## Additional independent overlaps

The two slide reports identify the same unresolved attempt to take a held seat (LIFE-03, VP-26). The host greeting after departure (LIFE-19, VP-22) differs from greeting oneself. VP-29 extends MOTION-41’s unchecked street handoff to shutdown. The late lift OPEN and a door crossing both extend dwell beyond the rider deadline, so MOTION-03 and VP-18 count once. The source-traced lock ordering in a nested job (OPS-23, VO-31) is distinct from the different Python and Rust pool sizes in BUILD-31. OPS-24 and VO-49 identify the same premature job report. The empty order and delivery cancellation cases in ACCOUNT-10 and VD-21 share the stale claim path.

- VO-51 and VO-52 — Confirmed independent traces of OPS-29 and OPS-30. The sibling branch check and unscoped staging are separate causes. tree.rs:158 pushes using the selected tree. No remote contacted.

## Controls after primary investigations

Direct tabledetail execution reported by food stopped before assertions. I ran the documented python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitFood/tests/tabledetail.luau. It returned 0 and 21 passed, 0 failed. A raw symlink resolution failure is not a failure of the tested rules. The same distinction applies to frameattributes and the missing Kit arguments for food_wraps.

- VD-32 — Confirmed. The isolated replay in DIR-01 used old commit then new stale snapshot. Reversing the actors also loses newer preferences, as the settings transform never reads persisted content. UI-02 reached the same issue. Count once. This concerns successful reads, distinct from the existing no-save guard on a failed load.
- VD-31 — Same profile readiness gap for autographs as ACCOUNT-41. Separate from ACCOUNT-40 and VD-30, which concern later-night eligibility under a loaded profile.
- VP-30, VP-31 — The invalid command and late banner results correspond to MOTION-26 and MOTION-25 respectively. VP-32 concerns the separate command admission contract. No staff command executed.

### Measured offline profile lookup cost · ACCOUNT-59 and VD-33

I timed only ProfileRules.owns, without the picker, Roblox, JSON, network or datastore. Built the real module in an isolated Luau mirror using setup through line 130 of studio/services/ReplicatedStorage/DalbitProfile/tests/profile.luau with Plan and kit. Constructed 40 fresh loaded sessions, no pending ledger entries, fixture CHEAP owned on the odd numbered profiles only. Varied the number of true string keys in each stored receipts map. Warmed once, then timed seven batches of 40 sequential owns calls using os.clock, asserting 20 positive results each time. Setup excluded. Unmodified local Luau CLI with no native flag.

| Synthetic receipts per profile | Min ms | Median ms | Max ms |
|---:|---:|---:|---:|
| 0 | 0.129 | 0.140 | 0.150 |
| 100 | 0.209 | 0.261 | 0.572 |
| 1,000 | 1.109 | 1.208 | 1.378 |

The unrelated receipt collection changes lookup cost because ProfileRules:658–660 goes through view and merge at :569–575,425–426, recursively copying stored fields at :102–109. These synthetic sizes test sensitivity, not typical account sizes. This is evidence for profiling calls in bulk. It does not establish a slowdown visible to players. Any projected lookup must still include pending gifts, unsettled purchases and unlocks. Compare that behavior independently of the timing.

### Further reproduction · ACCOUNT-16 and ACCOUNT-01

ACCOUNT-16 — Confirmed at the rules boundary. I reproduced the entire provisional authorization, refusal and grandfathering sequence. Used the profile test's first 130 lines for offline setup, then the actual Profile.server:135 constructor ProfileRules.new(Kit.Profile, Catalogue, Kit.Celeb.Stars, Kit.Store.VipPass, Kit.Store), and ProfileLocks.new(Kit.Profile.RoleLocks, ProfileRules).

1. Fresh profile with 1,000 MOON, no passes or shifts. ProfileLocks.usable for Bartender returned zero roles.
2. In a loaded session, unlock Bartender and check the view. One role. Clock in at t=0.
3. Merge against a zero-balance fresh profile representing concurrent spending. One refusal. Apply ProfileRules.saved with the full ledger length and refusals. Now zero usable roles, but memory.shift.role is still Bartender.
4. Credit six drinksMixed jobs 60 seconds apart and clock out at t=1200. Merge against the prior authoritative result. Observed one usable role, one Bartender shift, nil unlock, nil pass and 80 MOON. A separate run using the test configuration produced the same values. This reproduces the persistence consequence if an active worker stays clocked in. The timing of the production race remains unmeasured.

The production constructor also returned false from ProfileRules.settlementEnabled. This corroborates the gift guard without changing any flags. No real payment or account mutation.

```
S studio/services/ReplicatedStorage/DalbitProfile/ProfileLocks.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileShift.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileShop.luau
S studio/services/ServerScriptService/DalbitProfile/Profile.server.luau
S studio/services/ServerScriptService/DalbitProfile/ProfileResultRuntime.luau
```

- VO-60 — Confirmed independently as OPS-43. Isolated zsh -f launched from an empty scratch directory named main, with a separate physical candidate directory present and a missing logical alias. The command shape from tools/land.sh:380 logged a failed cd, then the location predicate ran in main and the process exited 0. A control chaining the same location predicate to successful cd exited 1 and never ran the predicate. This reproduces the shell mechanism without Docker, Git operations or the landing script.
- VD-35 and ACCOUNT-25 — Same cross-server paid moment ownership issue. The current blank product IDs in KitStore mean an actual charge is not established. Treat as a rollout condition. The similar-sounding performance finding on publishing intermediate queues is independent.

### Portrait warning integration probe · UI-03 and VP-15

The documented flash_notice.luau bundle passed 25/25. In a separate scratch bundle I used lines 1–23 of that fixture and the real HudFontMetrics.width, HudLayout.scale, HudRegions.area, FlashNoticeRules.pick and HudRegions.solve. Touch phone, height 812, zero insets, panel closed, no competing claims. Pick uses mixed-case widths from the Kit forms at ScreenCompactName and ScreenCompactMeta as in MoonToast. For the only Band claim, supplied the uppercase metrics estimate at the selected size plus two SectionGap paddings, height 46. Control forces the tight wording at the ordinary name size.

| Width | Pick | Selected estimate placed | Tight control placed |
|---:|---|---|---|
| 320 | tight | yes | yes |
| 360 | tight | yes | yes |
| 375 | full | no | yes |
| 390 | full | no | yes |
| 412 | full | yes | yes |

This reproduces a gap at intermediate widths in actual selection and positioning logic under modeled dimensions. Row.AbsoluteSize is engine-supplied. Confirm that value, font scaling and insets on real clients before claiming the warning is hidden in Play. The sighting guard avoids marking a hidden warning seen, but retrying the same size can repeat the rejection.
```
S studio/player/client/HudRegions.luau
S studio/player/client/HudViewport.luau
S studio/player/client/MoonToast.luau
S studio/player/client/FlashNoticeRules.luau
S studio/player/tests/flash_notice.luau
S studio/player/tests/hud_regions.luau
```

- VP-36 — Partially confirmed. In scratch, two actual MixLineRules.new lines, first line bars[99]=900 and now=10. MixLineRules.isBarred returned true and false respectively. With the seated phase explicitly Off and no active line state, MixVenueLine.join permitted transfer. Calling join on each produced queues of size 0 and 1. A control missing the Off phase was refused. Production Mix.server:211,222–241 supplies the real phase, and a still-seated DJ is excluded. Brief 61:402–405 bars “that player” for 15 minutes, but :622–623 extends the rules to each booth without explicitly defining a global penalty store. The mechanical difference is confirmed. Keep Medium pending interpretation, without assuming a disciplinary policy across venues.
```
S studio/services/ReplicatedStorage/DalbitMix/MixVenueLine.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineQueue.luau
S studio/services/ReplicatedStorage/DalbitMix/MixLineData.luau
S studio/services/ServerScriptService/DalbitMix/Mix.server.luau
```

- VO-63 — Confirmed as ASSETS-03. git rev-parse --verify --quiet for mb1-parts^{commit} returned 1. dump_specs.py:23,62–73 uses it by default and opens its output before evaluation. For local sources, dump_specs.luau:122–140 registers Plan only, while ProfileParts.luau:63 requires ./ProfileMeshRules. The asset reviewer also reproduced the local failure with the actual loader. Retain Medium because this prevents offline regeneration in this checkout, with no evidence that existing deployed cosmetics fail. Do not run it against valued output.
```
S tools/meshes/dump_specs.py
S tools/meshes/dump_specs.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
```

### Additional decisions at close

- VO-66 confirmed for commit selection. At tools/land.sh lines 494–504 and 576–587 the glob accepts three dots and the resulting list goes to cherry-pick. The director's read-only rev-list counts on HEAD...HEAD~1 and HEAD..HEAD~1 were respectively 1 and 0. No branch was created and no delivery was attempted.
- SHOW-10 and VP-08 share the pause event. Client loading depends on stale NextAsset, whereas the skip depends on consuming a bag entry. Either can persist independently, so both remain.

## Historical material after independent review

The following archived documents received a mechanical heading and topic scan for persistence, interaction, tooling and performance. Plans were excluded by path. Specific evidence sampled is identified in summary section 13.

```
M docs/reviews/2026-11-01-external-review/PICKS.md
M docs/reviews/2026-11-01-external-review/REVIEW.md
M docs/reviews/2026-11-01-external-review/passes/01-food-server.md
M docs/reviews/2026-11-01-external-review/passes/02-food-client.md
M docs/reviews/2026-11-01-external-review/passes/03-bars-profile.md
M docs/reviews/2026-11-01-external-review/passes/04-npcs-staff.md
M docs/reviews/2026-11-01-external-review/passes/05-celebrity-visits.md
M docs/reviews/2026-11-01-external-review/passes/06-player-features-hud.md
M docs/reviews/2026-11-01-external-review/passes/07-eclipse-club.md
M docs/reviews/2026-11-01-external-review/passes/08-lifts.md
M docs/reviews/2026-11-01-external-review/passes/09-sky-weather-staff.md
M docs/reviews/2026-11-01-external-review/passes/10-sound.md
M docs/reviews/2026-11-01-external-review/passes/11-streets.md
M docs/reviews/2026-11-01-external-review/passes/12-loose-services.md
M docs/reviews/2026-11-01-external-review/passes/13-build-context.md
M docs/reviews/2026-11-01-external-review/passes/14-gates-tooling.md
M docs/reviews/2026-11-01-external-review/passes/15-remote-inventory-trust.md
M docs/reviews/2026-11-01-external-review/passes/16-attribute-ownership.md
M docs/reviews/2026-11-01-external-review/passes/17-lifecycles.md
M docs/reviews/2026-11-01-external-review/passes/18-contracts-vs-code.md
M docs/reviews/2026-11-01-external-review/passes/19-spec-conformance.md
M docs/reviews/2026-11-01-external-review/passes/20-systemic-themes.md
M docs/reviews/2026-11-01-hud-club-lifts-npc.md
M docs/reviews/2026-11-01-hud-food.md
M docs/reviews/2026-11-01-hud-player.md
M docs/reviews/2026-11-01-npc-efficiency.md
M docs/reviews/2026-11-01-staff-panel.md
M docs/reviews/2026-11-06-partial-rebuilds.md
M docs/reviews/2026-11-06-stadium-gaps-answers.md
M docs/reviews/2026-11-06-stadium-gaps-built.md
M docs/reviews/2026-11-06-stadium-gaps-census-after.md
M docs/reviews/2026-11-06-stadium-gaps-census.md
M docs/reviews/2026-11-06-stadium-gaps-parity.md
M docs/reviews/2026-11-06-stadium-gaps.md
M docs/reviews/2026-11-06-test-audit.md
M docs/reviews/2026-11-06-undelivered-promises.md
M docs/reviews/2026-11-07-show-tool-speed.md
M docs/reviews/41-show-control-review.md
M docs/reviews/61-board-check.md
M docs/reviews/61-bug-loop.md
M docs/reviews/61-dj-review.md
M docs/reviews/61-hud-landing-fault.md
M docs/reviews/61-state-audit.md
M docs/reviews/64-towers-review.md
M docs/reviews/69-play-b10-captures.md
M docs/reviews/69-screens-vs-boards.md
M docs/reviews/85-review-eclipse.md
M docs/reviews/85-review-hanmadang.md
M docs/reviews/85-review-verification.md
M docs/reviews/88-dining-transit.md
M docs/reviews/88-hierarchy.md
M docs/reviews/88-layout.md
M docs/reviews/88-navigation.md
M docs/reviews/88-play-dining.md
M docs/reviews/88-play-family.md
M docs/reviews/88-play.md
M docs/reviews/88-service.md
M docs/reviews/88-shell.md
M docs/reviews/88-social.md
M docs/reviews/88-ux.md
M docs/reviews/88-work.md
M docs/reviews/architecture-proposal.md
M docs/reviews/astra-6aaaf72f8/independent-verification.md
M docs/reviews/astra-6aaaf72f8/local-results.md
M docs/reviews/bug-triage-2026-10-31.md
M docs/reviews/machine-contention-2026-10-31.md
```

Sampled historical evidence after close

```
S docs/reviews/astra-6aaaf72f8/local-results.md
S docs/reviews/astra-6aaaf72f8/independent-verification.md
```
