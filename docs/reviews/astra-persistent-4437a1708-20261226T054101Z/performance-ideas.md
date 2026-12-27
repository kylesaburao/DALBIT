# Performance ideas for brief 90

See the [latest comparisons](#dining-work-and-traffic-comparisons) at bf18330f9 and the [impact queue](triage.md).

**First two results at 0e64a9874.** SHOW-12 and MOTION-12 have reviewed changes on main. The table below records the original suggestions and overlap assessment. The [review](code-review.md) separates offline comparisons from Play evidence.

| Finding | Matched offline comparison | Remaining work |
| --- | --- | --- |
| SHOW-12 | Full retime 241 to 1 provider reads. Partial retime 237 to 1. Steady state unchanged at one. All 367 action records matched. | No live CPU or frame measurement. |
| MOTION-12 | Stop at the first blocked chord. With every first chord blocked, pose samples fell from 103,968 to 8,208. Attempt 11 fell from 418 to 68. First success stayed at 38. Cast inputs and decisions matched. | Still builds 2,736 plans and 700,416 arc intervals in that worst case. Live incidence and cost remain unknown. |

**Original draft.** The [audit](summary.md#8-ranked-performance-opportunities) covers `4437a1708`. The comparison here ends at `eb6ea7fe9`. The [register](remediation.tsv) has 99 Performance rows with 116 original IDs, including 17 aliases. One row is High, 45 are Medium and 53 are Low. The register marks 94 Open, four Referenced in plan and one Measurement required. None establishes a verified improvement.

## Where to start

| Candidate | What could change | Cheap evidence and what to preserve |
| --- | --- | --- |
| Blocked sky car summons | In `SkyCarPilotServer` and `SkyCarPilotPlace`, consider sampling only as far as the first failed sweep segment. Compare with reusing a local approach shape within one search. | Compare open, partly blocked and fully obstructed searches. Count candidate bearings, arc builds, sampled points and casts separately. Require the same first safe route or refusal. Never cache live clearance or weaken the latest recovery checks. |
| Repeated dining and work queries | Let `FoodMeals` group assignments and held items once per stable publication pass. Let `WorkView` reuse shift counts and ask the profile owner only for display facts. | Count assignment probes, profile merges and chip scans with unchanged state and after a seat or role change. Compare complete per-player output. Keep purchase and work admission authoritative. |
| Dance retiming | Try a single music reading for the synchronous part of `DanceCrowd.lock`. | Replay steady, tempo change and handoff cases in `studio/club/tests/venuedance.luau`. Compare provider calls, chosen dancer actions and phase. Delayed actions must still see the current deck. |
| Towers generation | Explore one element index per join in `tools/rs/luaupage/src/rejoin.rs`, shared by anchor and link resolution within that input. | Count index builds and compare resolved rows, order and errors across pages and repeated loads. Keep fresh checks independent of any cache optimization. |

The original blocked search reached 342 suitable locations × eight headings in a synthetic case without engine queries. The dance harness counted one provider read for steady state and 241 on a full retime. These are historical inputs for comparisons. Actual frequency, server cost, client impact and savings remain unknown.

Use existing offline fixtures and operation counts first. Follow [Builder process rules](../../BUILDER.md#process-rules) for any later tool timing. No FPS, frame-time or MicroProfiler checks, shadow changes or invented performance gates.

## Coverage against the original findings

The first eight themes follow the [audit priorities](summary.md#8-ranked-performance-opportunities). The remaining themes are options to revisit alongside work on their owners. Each comma separates register rows. Slashes join aliases. The comparison uses explicit source and test paths in the [original reports](summary.md#finding-register) and [director notes](verification.md), including aliases, against the Git diff from `4437a1708` to `eb6ea7fe9`.

**59 rows have unchanged cited paths. 40 overlap changes.** One of the 40 overlaps only a suite cache test. File overlap can be unrelated to the operation in question. This is a path comparison with selected source checks. It does not certify that all original mechanisms still reproduce or that a bug fix improved performance. All checks below are suggestions.

| Theme | Unchanged cited paths | Overlapping edits | Idea and evidence to compare |
| --- | --- | --- | --- |
| Summon and replacement | — | MOTION-12, MOTION-49 | `SkyCarPilotServer` still builds the corridor before the sweep. For replacements skip resampling when no player cars can obstruct, retaining pause/resume and the exact current-to-next chord. Compare route decisions with moving blockers. |
| Dining panels and ledges | — | FOOD-08 / VD-17, FOOD-10 / VD-24 | After `FoodMeals.stepPlayer` finishes for everyone, share held and away counts. In `FoodTablets` and `TableWatch`, pair sorted keys with a membership set. Count probes and compare CHECK, transfer, gift ordering, replaced anchors and pending clears. |
| Work and DJ admission | — | ACCOUNT-04 / VD-08, VP-05 | `WorkView` still builds before comparing JSON. Share shift counts per publication and queue positions per revision. Count reads with short and long histories. Compare `acceptingWork`, staff locks, ready/resync, rank, vote and payout behavior. |
| Dance synchronization | SHOW-12 | — | `studio/club/DanceCrowd.luau` owns the lock. Pass song position and rate together, preserving individual lag, heard time and fresh reads outside that lock. |
| Traffic and sky cars | CITY-05 | MOTION-18, MOTION-19 | `studio/context/CarModel.luau` could skip identical poses after the first reveal. Count moves after stop, re-entry and stream-in. For `SkyCarMotion`, preserve hover, fades, doors and sound wakeups. Check proximity at `SkyCarFleet` booking before an NPC claims a car. |
| Grills and utensils | BUILD-15 | FOOD-26, FOOD-37 | Compare changed attributes per slab in `FoodGrillHand`, seat probes in `Build/Ambient.client` and live `GrillCuts` keys. Fully initialize replacement models, wake on occupancy and retain strip numbering until the last sibling leaves. Setter counts alone cannot establish wire traffic. |
| Towers joins and checks | ASSETS-13 / CITY-10 / VO-26, CITY-13 / VO-29, CITY-28, VO-25 | — | Keep emitted helpers and the Rust parser in sync. Reuse Kit per invocation, batch Git reads by fixed blob IDs and count directory visits per cache write. Compare anchors, links, generated bytes and all verdicts on cold, warm and edited input. |
| Focused suites | OPS-17, OPS-63 | OPS-08 / VO-08 | In `tools/rs/suites/src/prepare.rs` count copied paths for one warm pure suite. Narrow only proven dependencies, retaining alias targets, dynamic discovery and queued-edit isolation. Reuse `whichsuites` membership per tree. Gate configuration reuse is blocked by brief 90. |
| Profile publication | — | ACCOUNT-15, ACCOUNT-23, ACCOUNT-60 | In `GoalsRun`, `ProfileView` and `Moments`, compare final public payloads and count sends for unrelated progress, nested rewards, SWAP and loaded queues. Preserve private saves, payment evidence, retry, explicit replies and queue order. |
| Gift lists | — | ACCOUNT-59 / VD-33 | `ProfileResultRuntime` now rejects unavailable MOON gifts before building candidates. Count merges only for allowed requests. Filter self and unready recipients first. Preserve pack rules, incoming reservations, policy and purchase-time validation. |
| Kitchen and offers | ACCOUNT-57 | ACCOUNT-30, ACCOUNT-56, ACCOUNT-26, LIFE-13, LIFE-65 | Use one ordered queue view within `JobOffers`, count matching rush tickets without sorting, and tally open batches in `studio/npc/Kitchen.luau` as they release. Count scans against workers and waiting orders. Keep FIFO, chimes, partial delivery, per-worker eligibility and fresh claims. |
| Host and aim | ACCOUNT-32 | ACCOUNT-38, LIFE-08 | Share `HostDesks` positions for a pass, defer hidden `WorkHost` detail and look up direct mouse hits in `WorkToolsAim`. Count sorts, seat checks and candidate visits. Keep ties, immediate open, late props and assisted aim. |
| Food lifetimes | — | FOOD-19 / VD-27, FOOD-11 | `FoodSummary.prune` now runs and `FoodBond` uses origin payment flags. Recount residual `ToolDrop` owner lists and pending callbacks after pickup. Preserve late credit and live drops. Separately count `SeatServe` body reads per synchronous lay and retain sight blocking. |
| Client food effects | FOOD-35 | FOOD-14, FOOD-33 | Retire faded `HandGlow` proxies, pause distant `HandRig` work and reuse `CarryBar` slots on fill changes. Count live records and mounts during round trips, reorder and respawn. Restore moved targets and still poses. |
| Lift and fall protection | DIR-05 / UI-14 / VP-25 | MOTION-01 / VP-19 | `studio/lifts/LiftBodies.luau` changed placement guards. Reuse one cab result per scan with distinct NPC-root and player rules. Resolve each `Updraft` owner once per scan. Compare query counts and exact rider sets after jumps, rotated landings and owner replacement. |
| NPC walking and poses | VP-35 | LIFE-26, LIFE-27, LIFE-30 | In `studio/npc/`, skip ineligible `PlanMemo` copies, retain a valid approach path only for a matching first leg, defer tablemate lookup until a pose qualifies and track active animation legs. Count plans and visits. Preserve cancellation, obstruction recovery, random draws and final poses. |
| Weather, venue and drones | MOTION-33, MOTION-38, SHOW-09, SHOW-17, MOTION-35, UI-29 | — | Separate `SkyRead` config edits from flashes, diff rain slots and prefilter roof checks. Share `RigStadium` discovery and track `HallPulse` members. Consider staged drone setup ahead of use. Count scans, writes and inactive objects. Preserve late joins, immediate starts and streamed replacements. |
| Music and settings | — | SHOW-06, SHOW-10, UI-07, VP-11, VP-17 | `studio/player/client/MixEngine.luau` now reconciles venue chains separately from control. Count idle targets, prediction reads, echo writes, preload players and fader visits by active chain. Keep routing and scheduled wakes alive, current acknowledgements, cancellation, handoff and rewiring correct. |
| UI and cosmetics | ACCOUNT-42, ACCOUNT-45, UI-18, UI-26, UI-33 | UI-32 | Update `TipsyIndicator` on segment changes and `MoonEventsTab` labels in place. Batch replicated `DjLine` layout changes. Stop idle card motion and unnecessary beat lookups. Compare mounts, solves and subscriptions through input, reduced motion and restoration. Keep Fusion vendored code intact. |
| Mesh construction | ACCOUNT-44, ASSETS-09, BUILD-17 / VO-44 | — | In `ProfileParts` and `TableDetailClient`, resolve a usable mesh before creating discardable parts. Index template siblings once per build. Count constructors and sibling visits for warm, missing and duplicate templates. Preserve procedural fallback, tint, liquid pose and FX. |
| Construction and patching | CITY-11, CITY-31, VO-24, DIR-03 | — | Track incoming group sizes in `DistrictSinks`, bound Towers leaf transfers and reuse geometry summaries within `SeoulPatch`. Count largest move, walks and sorts. Preserve atomic groups, hooks and pairing. Retire `DoorWords` discovery only when retained doors still get canonical prompts. |
| Graph and plan generation | CITY-17, VO-33, BUILD-12, BUILD-21, BUILD-28, BUILD-36 | — | In `tools/rs/`, share immutable graph inputs, retain tile membership, borrow flood neighbors and avoid repeated outlines or unused SVG work. Compare copies, visits, ordered keys, exported bytes and diagnostics. Defer `mock_snapshot.py` formatting changes to its Rust replacement. |
| Show and asset generation | CITY-21, SHOW-24, ASSETS-10, SHOW-25 | — | In `tools/rs/`, consider stopping dispatch after a failed numerics job with deterministic diagnostics. Reuse time grids in `trackanalysis` and bound repeated formatting in `tablemeshes`. Count launches, parses and string builds. Preserve grammar, section boundaries, manifests and exact generated output. |
| Frozen pipelines | ASSETS-21, ASSETS-22, ASSETS-20, ASSETS-28, OPS-48 | — | For future Rust replacements only, explore requested atlas maps, layer-at-a-time composition, shared normals per surface, Kit reads per invocation and one command parse per hook event. Compare retained layers, reads and parses against edge pixels, UVs, animation output and exact guard decisions. |
| PlayKit diagnostics | LIFE-37, LIFE-42, LIFE-43, LIFE-44, LIFE-54, LIFE-62, OPS-07 / VO-05 | LIFE-51 | In `studio/services/ServerStorage/DalbitPlayKit/`, filter before Source and full-name reads, project requested pages, group seats and reuse paths per sample. Inspect live wiring and target stages before full retries. Count visits and compare order, totals, duplicate handling, replacement, timeout and failure reports. |
| Waits and worktrees | OPS-25 / VO-50, OPS-27 | OPS-28 | `common/src/machine_lock` excludes a batch’s own slots but still starts waiters for busy alternatives. Count surviving waiters under one rotating slot. Read `mjob` logs by cursor and reuse checkout stats per run. Keep queue fairness, partial lines, DONE ordering and deletion-time guards. |
| Progress reporting | OPS-40 / VO-56, OPS-41, OPS-59 | OPS-33, OPS-34 / VO-54 | `mcheck/src/flush/copy.rs` replaced the old per-writer history loop with snapshot comparison. Recount reads on long histories and torn tails. Combine redundant notifications, status replacements and dashboard redraws separately. Compare exact journal bytes, recovery, event ordering and final status. Defer Python work. |

## Boundaries

Keep existing gameplay, access, settlement holds, visual design and output contracts. Use disposable fixtures for history and account scenarios. Preserve the [brief 90 gate restriction](../../prompts/90-audit.md#ops-15-only), [frozen Python and cache rules](../../ops/rules.md#tooling-is-rust-the-user-2026-11-11). For later tool or suite comparisons report CPU time (user plus system). Wall time requires a quiet machine with load under 4 and the load reported. Never time work alongside a full suite. This draft makes no runtime changes and adds no tests, timing gates or new authorization.

## Follow-up at 2237ca7f6

See [impact triage](triage.md). Of 99 original opportunities, 24 warrant early attention because of repeated runtime work. The other 75 cover conditional costs and lower-priority work. Count the completed cases only once.

| Change | Matched offline results | Limits |
| --- | --- | --- |
| MOTION-01 / VP-19 | Six stationary lifts, 20 noncontacts. Cab overlaps 12 to 6, roster reads 7 to 1, projections 240 to 120. Six doorway checks preserved. | Root resolution remains per car. Rescue checks stay separate. |
| MOTION-49 | No player cars. Ascent, glide, descent and endpoint positions 80, 43, 2 and 1 to zero each. | Two distant cars retained 43 poses and 86 chord checks. Populated routing remains open. |

## Dining, work and traffic comparisons

| Finding | Matched operation counts | What remains |
| --- | --- | --- |
| FOOD-08 / VD-17 | Forty players with twenty assigned diners used 80 place lookups instead of 840, one held-item scan and one gift sort instead of twenty. Thirty players with six diners used 60 instead of 210 lookups. Six Open diners stayed at six lookups. Sends matched. | Preserve fresh admission reads. No live latency measurement. |
| ACCOUNT-04 / VD-08 | Forty ready players and ten shifts used 400 shift visits instead of 5,200. Forty display-specific reads replaced forty full reads. All 164 captured sends matched under a deterministic encoder. | Both one-grant and thousand-grant histories still required forty profile merges and forty encodes. |
| CITY-05 | The paired junction fixture had 37,058 visible samples. Skipping 22,629 identical poses left 14,429 placement callbacks. The reviewer independently reproduced the totals. | Moving cars retain per-part work. The paired sample had no entries, so separate traces covered re-entry and retry. Runtime uses a clone in the district. |

## Brief 90 runtime priorities at bf18330f9

I compared the release with 4437a1708 using Git, rg and numbered source reads. Counts below follow the source unless attributed to the original audit. No tests, timing or Studio runs. Player-visible savings remain unknown. Within `studio/services`, S means `ServerScriptService`, R means `ReplicatedStorage`.

1. **FOOD-10 / VD-24 · Medium · strongest recurring server target.** Even when nobody eats, `S/DalbitFood/Food.server.luau:439–452` repeats after a half-second wait. `FoodTablets.luau:304–319,510–550` refreshes both registries and checks `table.find(open, key)`. `TableWatch.luau:102–109` already searched `table.find(keys, key)`. Stable Life clears alone examine L² array positions for L ledges, excluding Open surfaces. The club contributes 73 authored keys (58 ring, 7 pit, 8 wall), implying 5,329 positions per pass if registered. See `studio/build/Build/ZonesClub.luau:576–591`, `Fitout.luau:1790–1799,1852–1867`, `Plan.luau:159–160,246,738–743,885`, `Kit.luau:3280,13193–13219`, `R/DalbitShared/KitFood.luau:1196`. Compare membership probes and ordered output across empty passes, late seats and same-key anchor replacement with pending clears. Cross-pass caching risks stale routing.

2. **MOTION-12 · High · largest conditional server burst.** VIP/staff summons can affect everyone. `S/DalbitSkyCar/SkyCarPilotProbe.luau:251–286` now stops sampling on collision. The audit’s roughly one-second synthetic result predates this change. `SkyCarPilotServer.luau:106–122,226` still calls `dropIn` synchronously per eligible bearing. `R/DalbitSkyCar/SkyCarPath.luau:123,247–268,319` builds 256 intervals each, up to 342 × 8 × 256 = 700,416. Player exclusions also rebuild per query. Compare `tests/skycar_summon.luau:249–317` counters for early versus late obstruction and open ground. Preserve first safe bearing, exact cast order and fresh clearance. Actual blocked-search frequency is unknown.

3. **MOTION-33 · Medium · clearest reproduced client waste.** In rain, `studio/sky/client/RainPlan.luau:364–377` can reuse geometry. `RainPool.luau:118` still queues every carrier and `StreetRain.client.luau:91–110,125–135,166–175` reapplies four properties. The motion reviewer reproduced 80 unchanged slots, hence 320 assignments per level cache hit. Compare write counts and resulting slots through capped reselection, glass movement, fades and hiding. `studio/sky/tests/rainpool.luau:191` explicitly expects repeated shows.

4. **UI-33 · Low · broadest idle reach.** `studio/player/client/TipsyIndicator.client.luau:31,60,149` retains a hidden fade timer. `R/DalbitFood/CarryBar.luau:212–226` adds one per visible slot. `R/Packages/Fusion/Animation/ExternalTime.luau:47–79` calls `change(timer)` each render step, creating four tables (`Graph/change.luau:35–37,61`). Compare idle timer counts and remount churn across interrupted fades, Reduce Motion and hover. Keep pinned Fusion untouched.

## Brief 90 fourth batch against 03de76171

These are offline comparisons. Implementers counted calls and compared outputs under matched inputs. See [independent source and test reviews](review-fourth.md). Operation counts alone cannot establish elapsed time, server load, frame rate or live frequency.

| Finding | Before and after | Remaining work |
| --- | --- | --- |
| FOOD-10 / VD-24 | Five warm passes over 73 tagged ledges each went from 5,329 array positions to 146 map reads and 73 inserts. View sorts went from five to two. | Discovery and seat refresh remain. Six total sorts still run, including candidate and diff sorts. |
| MOTION-12 | A fully blocked fitted search avoided 2,103,984 vector records by calculation from 2,736 measured plans times 769 records. The reviewer matched all 18,009 poses and motion results across nine routes. | Still 700,416 intervals, 8,208 poses and 2,736 mock blocks for first-hit rejection. Rejection at chord 17 gave 49,248 poses and 43,776 blocks. Open ground kept one plan, 256 intervals, 38 poses and 36 blocks. |
| MOTION-49 | With two distant cars, glide sampling went from 43 poses to one on a warm check. No cars still required zero. | Cold checks need 43 poses. Both populated checks retained 86 chord tests and a fresh blocker decision. |
| MOTION-33 | At both X=8 and X=16, 80 conversions, 80 shows and 320 modeled property writes became zero on stable hits. | Cell and height changes still cost 240 and 150 modeled writes. Geometry selection and nearby glass discovery remain. |
| UI-33 | Indicator plus 0, 1 or 10 mounted slots implied 1, 2 or 11 resting timers and 4, 8 or 44 work tables per render from source. Controller tests found zero timers once settled. | Simultaneous transitions still use 1, 2 or 11 timers, a scope per burst, observer propagation and a delay per distinct goal. No engine allocation counts. |
| ACCOUNT-04 / VD-08 | For 40 players with either one or 1,000 grants, 40 idle merges became zero. Ten pending profiles required ten merges. The reviewer reproduced both histories. | Still 400 shift visits and 40 encodes. Initial 40 sends and zero repeat sends unchanged. |
| ACCOUNT-15 | A batch of 20 unrelated updates went from one public payload and hint pair per event to zero. Three mixed updates sent one payload and no hints. | All 20 reads and section calls remain. Public equality and changed snapshots cost work. Stale SWAP replies remain forced. |

### Ledge fixture

Ran Luau scratch copies of TableSurfaces, Tables, TableWatch, LedgeSpots and FoodTablets from git show at 03de76171 and 93c449993. Both ran syncPlaceTablets and notes six times on 73 reverse-ordered synthetic tagged ledges with no tablet places or players. Stubbed Roblox services, item and job boundaries, unrelated module loads and side effects. Counted calls around real table.find (positions derived from hit index or full miss length), membership reads and writes, table.sort and ordered dispatch.

Each warm pass (1–5) used 73 append searches covering 2,628 positions and 73 prune searches covering 2,701 before. After, 73 append and 73 prune map reads plus 73 inserts. Cold pass had no prune checks on either version. Ledge and surface view sorts fell from 3 and 2 to 1 and 1 per pass. Total observed sorts fell from 9 to 6 including two LedgeSpots diff sorts and one each for candidate surfaces and place groups, even when empty.

Both dispatched exactly Ledge_01 through Ledge_73 on every pass. With fixture ClearAfter=1, added one loose item at t=2, posted job 1 at 3, replaced the same key's anchor at 4, observed drop before job 2 posted at 5. A late completion for 1 did nothing, job 2 removed the item once, and duplicate completion did nothing. Event and order logs matched byte for byte. No engine, CPU or allocation measurement. Tag discovery and seat rebuilding remain.

### Additional recurring work

- DIR-05 / UI-14 / VP-25 resolves each distinct guard owner once per scan, even when absent. At 60 Building edges plus two park edges with both roots present, this implies 62 to two path splits and 128 to six hierarchy lookups. The fixture verified identical publications on removal, return and replacement. Every edge still participates in each scan.
- SHOW-09 used real WetSteps with simulated services and 40 characters over two rainy rounds. Filter assignments, roof rays, mask calls on forced misses and clock reads each went from 80 to zero indoors and 80 to 40 with half outdoors. Returning to an eligible area refreshes cover immediately. Rapid crossings can incur extra probes. Floor and area checks remain.
- FOOD-26 depends on active grill occupancy and correct attribute refresh through cut, burn and replacement. MOTION-18 still publishes Near continuously. Booking-time sampling alone changes the published contract. Neither was changed.

The profile implementer ran the same WorkView fixture against 03de76171 and d67c1f34a with a deterministic encoder. All 402 payloads matched byte for byte, including failure and mutation cases. The separate GoalsRun comparison against 08ceaa842 matched final payload, hint, sections and rewards. The 20-event batch reduced both sends and hint pairs from 20 to zero. The three-event mixed batch reduced sends from three to one and hint pairs from three to zero. Neither batch issued a grant.

## DJ listener comparison and remaining priorities

I ranked the remaining B findings by repeated work across players or frames, confidence in the counts, and risk to visible or authoritative behavior. With the listener change, the 24 B performance findings include nine landed, five partial and ten open rows. The code under studio at 9c074c017 matched 8a3d76775. No Studio, timings, wide suites or gates. S and R refer to studio/services/ServerScriptService and ReplicatedStorage respectively.

### 1. VP-05 — direct comparison passed at 68f2fad6f

S/DalbitMix/Mix.server.luau:475–499 ticks every built venue each configured second. MixLine.luau:149–185,203–233,324–332,486–490 publishes even on a quiet tick. Role checks precede ownership filtering in MixLinePublish:148–155. S/DalbitWork/WorkAccess:82–101 now obtains the same role list through workRead. S/DalbitProfile/ProfileApiRuntime:203–256 uses stored data only for loaded sessions with a stored record and no ledger entries. Both paths use workFields.

I compared 9c074c017 with clean 68f2fad6f. All **17 ordered, typed strip/mine/panel snapshots matched** across seven ticks and ten intervening joins. Numeric places were 1–10 and textual places were present. The locked totals on successive ticks matched at 20, 20, 20, 10, 7, 7 and 17.

| One tick, 20 listeners | Full reads | Work reads | viewOf merges | Catalogue visits | Direct title checks |
|---|---:|---:|---:|---:|---:|
| Clean or unchanged repeat | 20 → 0 | 0 → 20 | 20 → 0 | 1,800 → 0 | 460 → 0 |
| Ten pending jobs, before and after ten pass grants | 20 → 0 | 0 → 20 | 20 → 10 | 1,800 → 0 | 460 → 0 |
| One staff member, a saved unlock and a saved shift, then ten queued, then pass revocation | 19 → 0 | 0 → 19 | 19 → 10 | 1,710 → 0 | 437 → 0 |

**Method.** The temporary comparison fixture drives real MixLine.tick / join, WorkAccess.mayRole, ProfileApiRuntime, ProfileRoles and ProfileRules. I used Python -B with studio/gates/luau_bundle.source_text for kit and studio/npc/tests/kit.luau, passed the same scratch function and quoted sources to Luau stdin in each tree, and compared every sorted payload line including value types. Counters wrap both API reads, viewOf → Rules.view, Catalogue.List iteration and the runtime's direct Rules.usable calls. Fake decks, clock, players and publication sink. The may hook forwards directly to WorkAccess. This excludes attach waits, live ownership filtering, replication and settlement. Counts exclude the joins from the tick totals. The shared role check also serves admission and payout. Booking readiness still uses a full read.

**Remaining.** R/DalbitMix/MixLineView:153 and MixLinePanel:224 still search twice via MixLineQueue:145–166. For 20 views and ten queued, that is 310 array positions by source arithmetic. Queue order, first-match behavior, and a possible DeckHooks.may attachment yield matter.

### 2. FOOD-26 — repeated server writes even when idle

I ran real FoodGrillHand.step, Grill.new/place/encode/encodeGrill and Kit values with synthetic table keys, a counting attribute sink and a slab mirror forwarding Grill.encode. The second pass at t=0.5 after t=0 changed **zero fields**. Forty-five empty grills made 360 setter calls. One Large with sixteen Thin pieces made 296. Forty-five including one full grill made 648. The 45 are main-floor planned places, not a live registry count. The extra side-bite field is optional. S/DalbitFood/FoodGrillHand:125–166 and FoodGrill:151–155,219–227 publish every pass. R/DalbitFood/Grill:363–386,431–445 owns encoding. Suppressing identical writes must retain initial publication for replacement instances, cuts, douses, grime, boosts, burn credit and swap retries. A changed-field comparison still costs map work. Setter counts do not establish network savings.

### 3. BUILD-15 — nearby empty tables

I enumerated the ten Plan lists in studio/build/Build/Dining:127–153 with Luau. Of 45 places and 222 seats, 28 centers with 152 seats lie within the original 106.5 horizontal subset at plan (68,138), inside Kit.Motion.Range 120. With these streamed, near, empty, motion enabled and settled, Ambient.client:138–189,337–354,514–529 still implies 152 Parent, 152 Occupant and 84 setting/ease reads per Heartbeat. Seat transitions can replace steady polling. Account for detached chair subtrees and retags (BUILD-04), range reentry, elapsed time on wake, Reduce Motion, fading sparks and the communal trench. Build/init:417–431 clones the script into Building, so replacing the source alone does not refresh a running clone.

### Remaining order

4. MOTION-19 has broad client reach and more wake-up risks. SkyCarNames.Part:288–318 yielded 12 belt/buckle, four pod, two cruise, eight lamp and one landing fade per complete trimmed car. Four intact parked cars imply 108 transparency comparisons per render in R/DalbitSkyCar/SkyCarMotion:626–638,744–784,811–837, plus root corrections and sound checks. Existing writes are guarded. Preserve seat and attribute signals, pose clocks, future starts, delayed owner names, pad fades and rider camera updates.
5. FOOD-10/VD-24, ACCOUNT-30, ACCOUNT-04/VD-08 and ACCOUNT-15 still have recurring discovery, rail work, encoding or private profile work. Freshness and ordering constrain reuse.
6. MOTION-12 remains the largest conditional burst. The blocked fixture retains 700,416 intervals. Rotating a shared corridor can change float cast origins near coordinate cancellation. Preserve exact clearance.
7. UI-18, FOOD-14, FOOD-35 and ASSETS-09 depend on active meters, visited spots, retained diners or platter creation. UI-18 has the simplest bounded display change.
8. MOTION-18 and MOTION-38 have meaningful scale but changing published Near or moving drone construction to show start carries additional behavior risk.
