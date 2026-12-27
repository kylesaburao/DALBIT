# Performance ideas for brief 90

**Third batch results at 0e64a9874.** SHOW-12 and MOTION-12 have reviewed changes on main. The table below records the original suggestions and overlap assessment. The [review](code-review.md) separates offline comparisons from Play evidence.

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
