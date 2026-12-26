# Build audit

Start UTC 2026-12-26 05:42:50. Earliest completion UTC 2026-12-26 06:27:50 (+2700 s).
Assignment covers construction, plans, and gates at main 4437a1708.

#### 05:44:31 UTC
I verified HEAD 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78 on main, with no tracked edits. The assignment covers 340 paths and 6,828,370 bytes. I read the workflow, standing rules, build and plan contracts, then traced DoorSwing, SeatResponse, OnFrame and MusicRooms into their construction sites. I rejected the mixed-case door prompt lead because ServerScriptService/DoorWords sets it from Kit.SwingDoors at run start. I still need to check other templates, gates, plan and tool consumers. A mandatory memory index search shared the initial shell command with loading the director's restrictions. I set aside its output and used no historical findings or reports as leads.

### BUILD-01 | Medium | Confirmed | Bug | Six HWA speaker positions drift toward cell corners

**Construction and ambient sound.** `studio/build/Build/Sound.luau:25-32,75-86` defines `hwaPoints` as choosing the “open spot nearest that centre” if a cell's open-area centroid falls in a hole. It computes distance using `s[1] - p[1]` and then assigns `best, p = d, s`. After the first candidate, subsequent distances are to whichever sample last won. In the regular one-stud sampling sweep this usually locks onto the second sample. `Systems.Sound` at `studio/build/Build/Sound.luau:160,185-193,207-211` builds these positions into both MusicLower and BarWalla. `studio/build/Kit.luau:1509-1519` and `docs/DECISIONS.md:1383` describe the intended even spread and linear rolloff.

**Evidence.** I read the active grid from `studio/build/Plan.luau:249,287,314,323-325,632,706,726,1024,1047,1051` and pitch from Kit. An in-memory numerical replay of the 4 by 6 grid compared the running-point scan to an exhaustive nearest-to-fixed-centroid scan. Of 22 emitted cells, six took this branch and all six disagreed. For zero-based cell (0,0), centroid (23.212,21.927) lies inside the first column exclusion. Actual (5.5,6.5) is 23.49 studs from that centroid, nearest (28.5,21.5) is 5.31 away. Other mismatches occur at (0,1), (0,3), (0,5), (1,4), (3,3). This changes attenuation for listeners near the columns and rooms. Actual loudness and live geometry were not measured.

**Direction and regression.** Compare to the fixed centroid and store the winning sample separately. Check blocked cells against an independent minimum distance over eligible samples. Low algorithmic complexity, same scan cost. An approved rebuild would move six carriers and associated emitter and wire snapshot rows. Check the intended coverage and sound balance when accepting that diff.

#### 05:45:46 UTC
### BUILD-02 | Medium | Strong evidence | Reliability | ECLIPSE's analyzer can stay disconnected or listen to the wrong player

**Cross-slice with show.** `studio/build/Build/ZonesClub.luau:333,472-486` puts the atomic rig's `R.Music` reference on the script, targeting the separately built Sound zone (`studio/build/Build/Sound.luau:185-193`, `studio/build/Kit.luau:6663-6669`). `studio/build/Build/ClubRig.client.luau:137-141` samples `musicRef.Value` once. `studio/club/client/ClubRigLevels.luau:50-75` leaves a nil music input unwired (“the lights hear silence”) and returns from `feed` if the Wire is missing. `studio/club/client/ClubRigDrops.luau:99-109` keeps using that initial `s.music` outside a DJ set.

**Execution trace.** A rig arrives before its external AudioPlayer. The analyzer and state initialize without it. After the reference resolves, `studio/club/client/ClubMusic.luau:56-66` and `studio/club/client/RigClub.luau:743-752` see the valid source. However `studio/club/client/ClubAir.luau:48-69` immediately returns for house music without a previous on-air deck. There is no later assignment to `s.music`. Conversely a DJ already active when this atomic model arrives may be published by RigClub after the script exists but before its analyzer does (`studio/club/client/RigClub.luau:589-603`). The ObjectValue records the DJ, `feed` warns and returns, and future frames skip feeding because `v.Value ~= air` is now false. Thus mapped cues and amplitude-driven effects can disagree with the active track until another source transition. I traced both orders through the read and write sites. Actual replication ordering and incidence remain unverified offline.

**Direction and regression.** Reconcile the active reference, state and analyzer on attachment and source change, with a single owner that respects DJ precedence. Moderate complexity involving ClubAir and the template. Exercise late house binding and an unchanged deck published before analyzer creation, checking both mapped drops and the Wire's source. Guard against duplicate wires on reentry and avoid creating new work per frame.

I also traced the door/seat template names into the Kit and the rendering consumers. Remaining work includes stream-out cleanup, snapshot/gate contracts, plan generation and Rust consumers.

#### 05:46:24 UTC
### BUILD-03 | Medium | Confirmed | Bug | Lower HWA grill tables never enter the client ember effect

**Furniture and client effects.** `docs/prompts/22-6b1-food-loop.md:204-211` calls for lit grills to have sparks, colour drift and flicker. `studio/Workspace.README.lua:1748-1759` describes this for “each grill's ember bed”. In `studio/build/Build/Furniture.luau:691-703,852` the tag is only added `if motion then`. `studio/build/Build/ZonesLowerHwa.luau:44-56,126-128,183-188,244-245` enables `seatResponse` on the room and open-floor tables but omits motion, including on the west soban (`{ grill = true }` forwarded through `studio/build/Build/Fitout.luau:3205-3211`). `studio/build/Build/Ambient.client.luau:327-347,460-478` only watches beds with `TAGS.Flicker`. The light and the neon bed exist, but sitting nearby never starts the specified animation even with Reduce Motion off.

**Verification.** I checked all tag writers and compared `studio/build/Build/Dining.luau:326-337,375` and `studio/build/Build/Systems.luau:261-267` (terrace uses the flicker-only option). From `studio/build/Build/Common.luau:99-129` and `studio/build/Plan.luau:618,723-724,1048,1053`, five north, five west, two open and one soban lack the tag. The separate communal trench is already tagged at `studio/build/Build/Fitout.luau:1198-1200`. This is builder output, not live-place inspection.

**Direction and regression.** Use the existing ember-only option consistently for lower HWA grills. Low complexity, dependent on a Building rebuild. Assert tagged bed and light coverage by grill family and ensure lower tables gain no unintended smoke. Check occupancy and reduced motion independently of the tag count.

#### 05:46:56 UTC
### BUILD-04 | Low | Strong evidence | Reliability | Reattaching the same grill can accumulate client effects and seat entries

**Ambient lifetime.** `studio/build/Build/Ambient.client.luau:225-252` caches the new Sparks ParticleEmitter only as `rest.sparks`, parented to the ember. `Ember.stop` at lines 372-383 only disables it. `drop` at lines 447-458 removes the entire record, and `release` at 193-204 only disconnects watches. A lit ember that loses its tag and regains it, or leaves and re-enters with the same children, gets a fresh record via lines 465-478. The next lit frame creates another emitter instead of owning exactly one. Destroying the script (534-543) skips the stop operation entirely for surviving pieces. An in-place tag removal and re-add preserves local children even without relying on a particular engine streaming order.

**Related path.** `seatsIn` (158-176) appends each DescendantAdded with no membership check. `occupied` (179-189) only removes a seat if its direct parent is nil and only when scanned. Removing an entire chair subtree leaves its seat parented to the chair. Reattaching it adds a duplicate. The project's sibling watch in `studio/services/ReplicatedStorage/DalbitShared/AmbientParts.luau:14-40` explicitly handles same-instance removal. The fan test covers this but not the ember. Actual stream-out retention is unknown offline.

**Direction and regression.** Dispose client-made sparks on final release and track seat membership through actual descendant removal. Keep range exit distinct from final release. Low complexity. Repeatedly detach and reattach an occupied chair and a lit ember, also retag the same piece. Require one spark emitter and one entry per present seat while active, no generated emitter after release. Each preserved-child cycle otherwise leaves one more disabled instance, with no claim about measured memory or frame cost.

#### 05:47:33 UTC
### BUILD-05 | Medium | Confirmed | Reliability | The shell recipe would replace a live stair in the wrong coordinate frame

**Cross-slice with director, construction procedure.** `docs/ops/build.md:49-57` instructs a writer to call `Build.system(workspace.Dalbit.Building, "Stair")` “after destroying the old system folder”. This directly contradicts the current sibling requirement in `docs/ops/place.md:48-49`, `docs/ops/rules.md:272-273` and the same recipe's explicit warning at `docs/ops/build.md:103-105`. `studio/build/Build/init.luau:325-329` only builds the system. Its `Build.onFrame` is a separate final step at lines 512-528. `studio/build/Build/Systems.luau:152-153` sends the isolated request to `Stair.stair`. There is no placement or swap stamp on this path.

**Trace.** With `studio/build/Kit.luau:28-49` and `studio/build/BuildingFrame.luau:91-94,133-137`, the default origin, yaw and height differ from the placed Building by over a thousand studs horizontally, a turn of −30.928° and 12 studs vertically. Reading the rows in the building frame afterward transforms the comparison, never the stair. The live hole exists before the comparison, and the sky mask can retain the old stamp. The full sibling and graft paths do not share this defect. Verified by tracing the commands only, never executed in a place.

**Direction and regression.** Remove the conflicting live example in favor of the existing full-kit sibling and graft guidance. Low complexity, documentation only. Trace the example's write targets and last stamp against the existing place procedure. Preserve unparented single-system use for isolated construction.

#### 05:48:47 UTC
I screened all 339 non-binary headers and the PNG metadata (3780 × 2790 RGB). I compiled the 122 assigned Luau files with `luau-compile --null` (69 KLOC, no compile errors). `luau studio/build/tests/build_names.luau studio/build/tests/building_frame.luau studio/build/tests/door_clearance.luau studio/build/tests/snapshot_pages.luau studio/build/tests/swap_stamp.luau` passed, including 171 frozen names, 16 frame checks and pagination past the cap. Summing rows independently agreed with the totals 58,567 Building, 22,466 context, 430 Ground Hall and 544 slice. These are counts, not live checksum comparisons. Snapshot's simplified wire endpoints are intentional and the normal graft compares source and target references separately, so I rejected that as a graft defect. I traced the locks, walk and HUD paste entry points. The Rust checks and partial-cover geometry still need investigation.

### BUILD-06 | Medium | Confirmed | Bug | A distant rail changes whether the same local gap fails the joints gate

**Kit joint audit.** `studio/build/Kit.luau:3606-3614,5773-5776` defines a pairwise rule, “Two linear members of one finish” match if both section dimensions agree within a quarter of the larger. But `Joint.audit` at lines 6035-6052 picks the first family representative that matches, then lines 6274-6283 require `N.family == M.family` without checking the actual sections. The gate reads `root:GetDescendants()` in `studio/gates/joints.luau:312-345`. The grouping uses traversal order even when that representative is far outside the search.

**Numerical trace.** Use three same-finish structural blocks, each length 10 along X and thickness 0.1, centered on the same line. A is far away at x=50 with section height 0.30. B at x=5 has height 0.38 and C at x=15.5 has height 0.48. All are runs. A matches B (0.08 ≤ 0.095), B matches C (0.10 ≤ 0.12), A misses C (0.18 > 0.12). Order A,B,C absorbs B under A, so C never pairs with B. Order B,A,C pairs B and C and the open 0.5 gap exceeds `JOINT_TOL` 0.01 within `JOINT_REACH` 2 (`studio/build/Kit.luau:2736,3599,6136-6150`, `studio/build/Plan.luau:631`). The values remain well away from float slack. This is a deterministic branch trace, not a measured failure of the current Building.

**Direction and regression.** Apply the section comparison to actual local candidates, retaining finish, kind, door and proximity restrictions. Moderate complexity. Check all permutations of these three records and require the same B-C offender with or without A. Reconcile any changed counts against design decisions, without changing tolerances.

#### 05:49:00 UTC
### BUILD-07 | Medium | Confirmed | Bug | A small cover at the middle hides a much larger exposed face conflict

**Kit coplanar gate.** `studio/build/Kit.luau:6434-6452` sets `seen[key] = true` on the whole part pair as soon as one overlapping face is found. Its burial test probes only the overlap center plus `Joint.PROBE_OUT * tol` and returns on any solid there. `studio/gates/joints.luau:315-335,437-450` sends every visible block, including translucent ones, without opacity in the record. Even an opaque sliver is enough to suppress a visible overlap between two different finishes. The visibility rule is in `docs/ops/rules.md:461-466` and `docs/ops/gates.md:357-366`.

**Worked reproduction.** Start with the existing flush sign in `studio/gates/tests/joints_test.luau:731-747` (wall size 20×1×10 centered at (0,0,5), contrasting sign 4×0.1×2 centered at (0,−0.45,5)). Its 8 square studs of front face coincide at y=−0.5. Add a 0.1 cube centered at (0,−0.55,5), touching those faces. At the current 0.01 tolerance, the probe (0,−0.515,5) lies inside the cube, so this pair reports no conflict despite 7.99 square studs uncovered. Reversing the face iteration cannot rescue it because of the pair-wide seen flag. This is a source and geometry proof. The existing buried-leaf fixture only checks a fully covered case.

**Direction and regression.** Suppress a conflict only once an opaque cover accounts for the contested region, and let other faces of the pair be checked if one is buried. Moderate complexity for rotated and partial covers. Extend the flush-sign case with the tiny cover, then a full-width opaque cover. Preserve the latter's exemption and avoid treating translucent glass as a complete cover.

#### 05:51:54 UTC
### BUILD-08 | Medium | Confirmed | Reliability | Changing a computed table key can reuse stale derived Kit values

**Rust Kit and graph inputs.** `tools/rs/kit/src/lib.rs:1-11,22-27` promises source-based invalidation for the supported expression subset. `Machine::table` in `tools/rs/kit/src/eval_expr.rs:97-125` evaluates a computed key but only carries `here.with(&value.sources)` into the entry. The assignment path loses the same input in `tools/rs/kit/src/exec.rs:99-104`. Both string and integer keys are supported (`tools/rs/kit/src/machine.rs:161-169`). A table length uses the values' sources at `tools/rs/kit/src/eval_expr.rs:230-253`. `Kit::fingerprint` at `tools/rs/kit/src/kit.rs:280-321` hashes file, path and source text, with no fallback representation of the computed key or number.

**Reproduction.** In a module use `local k = 1`, `local t = { [k] = 7 }`, `Kit.N = #t`. Change only k's initializer to `"A"`. The local Luau CLI gave 1 then 0. The static evaluator also changes border from 1 to 0, but in both cases includes just the unchanged N statement, t declaration and field spans. A warm lookup using that fingerprint can therefore reuse 1. `tools/rs/seoul-core/src/oracle.rs:74-80,100` is a consumer of the path fingerprint. No current misplaced tower or stale disk cache was established. This is a proof from the key inputs and Luau output, without running a writing Rust test.

**Direction and regression.** Carry the key expression's source dependencies through both writes. Use both literal construction and a later indexed assignment in the existing warm versus cold check pattern (`tools/rs/kit/tests/fingerprint.rs:140-169`). Require distinct N keys without invalidating unrelated fields. Small local change with moderate invalidation risk for shared tables.

Progress also clarifies that the visible coverage rule for BUILD-07 continues through `docs/ops/rules.md:467-468`. I examined the Kit manifest, source, execution, indexing and test contracts. Next I am checking assignment order, the definition of unknown fields and consumers of the plan and clearance tools.

#### 05:52:20 UTC
### BUILD-09 | Low | Confirmed | Bug | Indexed assignments read a later key or execute it twice

**Rust Kit evaluator.** `tools/rs/kit/src/parse_stmt.rs:237-247` represents indexed multiple and compound assignment targets as ordinary expressions. `tools/rs/kit/src/exec.rs:39-65,93-104` evaluates the values, then assigns targets one at a time, re-evaluating the base and key at assignment. For a compound assignment it first reads the whole target at line 55 (index evaluation at `tools/rs/kit/src/eval_expr.rs:68-71`). These statements are explicitly supported by `tools/rs/kit/src/lib.rs:15-21`.

**Reproduction.** The Luau CLI printed `2 5 4` for `local i=1 local a={3,4} i,a[i]=2,5 print(i,a[1],a[2])`. The Rust path writes i first then evaluates a[2], yielding 2,3,5. With i starting at zero and `local function key() i+=1 return i end`, `a[key()]+=2` yielded a[1]=5, a[2]=4, i=1 in Luau. Rust reads a[1] then writes 5 to a[2] with i=2. A valid module can thus publish an incorrect static dimension even on a cold build. I did not find these exact alias patterns in today's Kit.

**Direction and regression.** Resolve and retain assignment locations once in Luau order. Exercise both forms plus a right-hand call that changes the index. Moderate implementation complexity because the trace for unknown writes and key provenance must remain conservative. `tools/rs/kit/tests/subset.rs:20-57` currently exercises basic values.

#### 05:52:51 UTC
### BUILD-10 | Medium | Confirmed | Bug | A possibly deleted list item still counts as present in a static dimension

**Rust Kit list length.** In `tools/rs/kit/src/exec.rs:73-78` an if statement is traced. A write to index 1 takes `taint_field` at `tools/rs/kit/src/walk.rs:122-128,352-360`, `tools/rs/kit/src/walk_res.rs:119-122` and `tools/rs/kit/src/taint.rs:236-249`. This inserts an unknown entry at the known key without marking the whole table unknown (`tools/rs/kit/src/heap.rs:225-235`). `Machine::length` checks only `table.taint` then `contains_key` at `tools/rs/kit/src/eval_expr.rs:230-253`. The result is an ordinary static number even when the unknown entry can be nil.

**Evidence.** With `local t={7} if true then t[1]=nil end Kit.N=#t`, Luau gave 0 for #t. The Rust branch trace counts one entry, contiguous through index 1, returning 1. An unknown conditional item such as `{if 2==2 then nil else 7}` also gives 0 in Luau but one unknown slot in the reader (`eval_expr.rs:160-191`). Neither case has holes at runtime. A tool using N can accept an incorrect count. `studio/build/Kit.luau:9884,10202` illustrates derived list counts, without evidence that these specific lists are affected.

**Direction and regression.** Preserve uncertainty about integer-key presence through length computation. Exercise both examples, a definite nil, an unknown named property and a later known overwrite. Small change unless distinguishing definitely present unknowns. Over-conservatism could reject valid Kit readers.

### BUILD-11 | Low | Confirmed | Reliability | A direct edit through a frozen alias succeeds only in the offline reader

**Rust Kit module load.** `tools/rs/kit/src/call.rs:113-132` records a freeze and correctly keeps a clone writable. `tools/rs/kit/src/heap.rs:153-154,197-220` documents “no later write changes its entries”, but `set` bypasses the `writable` guard used for traced code. A top-level `local t = table.freeze({v=1})`, `local alias=t`, `alias.v = 2`, `Kit.N=t.v` reaches that setter via `tools/rs/kit/src/exec.rs:99-104` and exports 2. The Luau CLI instead raised “attempt to modify a readonly table”. Such a module can appear loadable to generators while its real require fails. This is a malformed-input discrepancy, not an observed load failure of the present Kit.

**Direction and regression.** Reject a definitely executed write to frozen storage with a source location. Keep traced writes conditional, nested mutable tables writable and clones independent. Small change. Extend the distinctions covered by `tools/rs/kit/tests/frozen.rs:35-117` with a direct alias write and removal.

#### 05:54:08 UTC
### BUILD-12 | Low | Confirmed | Performance | The wrap check redraws 25 fixed outlines 1,757 times

**Plan clearance checks.** `plans/render_plan.py:4290-4311` calls `sector_rect_gap` and `sector_outline(w, 0.25)` inside the furniture loop. At `plans/render_plan.py:774-792` each call allocates arcs and coordinates and recomputes trigonometry. `tools/rs/plan/src/checks/wraps.rs:83-129` and `tools/rs/plan/src/sector.rs:36-63` carry the same structure into the Rust replacement. The active Python procedure runs once per render. The Rust port is listed as pending in `tools/rs/README.md:116`.

**Measurement.** On the current registry of 13 rectangular and 8 round wraps, 175 rectangular and 17 round items, the computation makes 8 × (175 + 17) + 13 × 17 = 1,757 outline calls and generates 1,400,904 points. The same 25 shapes generate 34,840 points once. A local Python 3.15.2 `cProfile` call of `wraps_report` counted 1,757 calls and 0.621 s cumulative of 1.310 s profiled, while one unprofiled call took 0.385 s. These times apply only to that Python invocation. The Rust timing and any end-to-end speedup are unmeasured.

**Direction and regression.** Reuse a shape's fixed quarter-degree samples for the duration of one report, preserving pair iteration order. Low complexity in the active port, moderate memory cost to retain samples. Keep the Python freeze in mind. This reduces outline generation from pairs × samples to shapes × samples. Pairwise distance work remains. Count calls and compare repeat times, memory, and exact report bytes against `tools/rs/plan/tests/fixtures/checks.out`.

I ran the pinned Python in memory with `-B`, built and parsed the 400,030-byte SVG (2,780 elements, bytes identical), and compared all 578 constant rows and 334 target rows with `studio/build/Plan.luau`. All rows matched. The 128 report lines also matched the Rust oracle byte for byte. All 151 main and 183 lower targets passed at their registered widths. I ruled out current exported-plan drift from that comparison. Next are the survey, non-walk failures, and construction and clearance readers.

#### 05:55:13 UTC
### BUILD-13 | Medium | Confirmed | Reliability | The Rust plan exporter suppresses a failing column check

**Plan acceptance.** `docs/ops/rules.md:20-26` requires both column clearance and walkability to pass before export. `tools/rs/plan/src/checks/clearance.rs:322-339,526-529` prints the number of violations, then returns only I/O status. `tools/rs/plan/src/checks/mod.rs:23-32` forwards just the unreachable count. In `tools/rs/plan/src/main.rs:68-88` the `EXPORT` path hides diagnostics unless `bad > 0`, replaces the destination, and exits successfully. The existing failure case at lines 96-117 blocks arrival, so it exercises only the condition already handled. Rust is still a pending replacement (`tools/rs/README.md:116`).

**Reproduction.** In memory after `render_plan.build()`, I registered a main-floor item at (19.5,19.5)–(20.5,20.5), entirely inside the existing radius-8 A1 column. Python printed “2925 pairs checked, 1 below minimum” (gap −8), but the two floors still had 151 and 183 targets with zero unreachable. The extra solid cannot affect walkable points because it is inside the existing blocked area. In the Rust output flow that yields bad = 0 and conceals the violation. The current Python workflow at `plans/render_plan.py:4360-4373` does show the diagnostics but never converts check failures to exit status. Its documented manual inspection still matters. No files were replaced and the real plan passed.

**Direction and regression.** Return a distinct blocking result for required column failures, preserve diagnostics and the existing destination on either failure. Cover the A1 case alongside blocked arrival and the clean output oracle (`tools/rs/plan/tests/checks.rs:28-37`). Low to moderate complexity. Keep the printed parity contract and distinguish informational rows from binding limits.

### BUILD-14 | Low | Confirmed | Quality | The vitrine clearance reader owns a stale second Kit manifest

**Plan and Kit ownership.** `tools/rs/plan/src/checks/kit.rs:8-14,30-60,78-96` embeds a two-entry `KIT_FILES` list and takes the first numeric `CallDistance` at a fixed indentation. The canonical `studio/gates/kit_modules.txt:1-26` has 26 entries already. `tools/rs/kit/src/source.rs:1-16` generates its own read side from that canonical manifest. Python's `plans/render_plan.py:4262-4272` at least reads all in-use siblings via `studio/gates/kit_source.py:81-105`, though it also searches by bare field name.

**Concrete risk.** The desired field is currently in the entry module at `studio/build/Kit.luau:10906,11009`, so today's report agrees. Extracting Lifts by the same pattern as the other Kit sections can leave the Rust reader panicking even with a correct manifest update. Adding an unrelated matching field earlier instead silently changes the limit used at `tools/rs/plan/src/checks/clearance.rs:464-491`. The tests above explicitly demonstrate first-match behavior, including falling through to a different field if the intended value becomes an expression.

**Direction and regression.** Give the Rust reader a single named `Lifts.CallDistance` lookup using the canonical Kit source. Verify the same distance after moving the section and adding an unrelated matching name. Moderate integration cost because the plan generator must avoid depending on a newly generated Plan for an input needed before export. Preserve a clear bootstrap path and current report bytes.

The 161-line NPC survey matched the fixture after normalizing its file label. Its own bottleneck/flood checks agreed at widths 3, 4, 6, 10, 12. This is distinct from live Roblox navmesh verification.

#### 05:56:25 UTC
### BUILD-15 | Low | Confirmed | Performance | Settled empty grills still poll every seat on every client frame

**Runtime ambient motion.** `studio/build/Build/Ambient.client.luau:514-529` sorts proximity periodically but runs each nearby Ember step every Heartbeat. The return for `level == 0 and rest.settled` at lines 337-354 comes after the occupancy loop at 179-189, the script and player attribute reads at 68-72,138-142, the EmberEase read and any disabled-spark write. Empty tables therefore cost more seat checks than a table with an early occupied match. `studio/build/Kit.luau:1076,12222-12225` supplies the 120-stud range and motion setting. Proximity does limit this cost.

**Scale.** I enumerated the ten active `Dining.places` lists in `studio/build/Build/Dining.luau:127-153` from the plan. They contain 45 grill places, 222 seat positions in total. At plan (68,138), 28 table centers with 152 planned seats are within 106.5 studs horizontally. With these models fully streamed and empty near floor height, motion enabled, that subset alone gives 152 Parent and 152 Occupant reads plus 84 setting/ease reads per Heartbeat (9,120 Occupant reads per second at 60 Hz). These are conditional operation counts, not measured client times or guaranteed streaming counts. Constructors are at lines 269-274,326-337,372-390, with the model marker at `studio/build/Build/Furniture.luau:875-884`.

**Direction and measurement.** Track occupancy transitions and stop stepping fully settled embers until a seat or setting change. Share the reduce-motion read, retain attribute tuning and re-read on visibility entry. Moderate complexity, more connection lifetime work with BUILD-04. Measure client frame time, subscription cost, and callback and read counts in an empty room versus entering, filling and leaving it. Keep the fade and the continuously lit trench intact.

`luau studio/build/tests/cosmetic_meshes.luau studio/build/tests/floor_landing.luau studio/build/tests/food_mesh_templates.luau` reported ALL PASS on all three, including 20 landing checks. I rejected tag duplication alone as a functional failure because today's strings agree and `studio/build/BuildNames.luau:10-13` records a transition. Next are the asset integration and template mutation paths.

#### 05:57:32 UTC
### BUILD-16 | Low | Confirmed | Reliability | A damaged mesh template keeps passing the incremental rebuild

**Edit-time templates, with food and profile consumers.** `studio/build/Build/FoodMeshTemplates.luau:102-117,121-136,159-165,182-185` checks a new folder for a named MeshPart and matching appearance, but describes an existing folder by name and numeric attribute alone. `studio/build/Build/CosmeticMeshes.luau:98-114,119-136,159-165,182-184` has the same split. `studio/build/Build/CosmeticMeshPlan.luau:53-75` classifies it as kept if `count[id] == 1 and found[id] == sum`. The count at the end does not invalidate a specific malformed item.

**Trigger and impact.** If a previously built BanchanBowl folder keeps its stamp but loses the named child, rerunning the same build never restores it and reports no failed key. I loaded today's FoodMeshKeys and FoodMeshes with the local Luau CLI and passed the planner the exact projection of the 594 stamped folders. All 594 were kept, zero builds. Damage to that child is invisible to this projection. At runtime `studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau:141-155,174-180` fails that clone and the cache falls back to parts. The profile check at `studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau:36-48` likewise rejects missing parts. A missing SurfaceAppearance can survive cloning. This is a recovery edge case. There was no live inspection or evidence that the current templates are damaged.

**Direction and regression.** Reuse the existing structural checks before counting a stamped folder as reusable. Exercise changed children under an intact stamp, a missing appearance and an intact unchanged folder. Rebuild only the broken key. Low complexity, extra local inspections on warm runs. Keep the intentional parts fallback and retry behavior for failed creates.

### BUILD-17 | Low | Confirmed | Performance | Mesh rebuilds rescan every sibling for each new key

**Edit-time templates.** `studio/build/Build/FoodMeshTemplates.luau:139-145,159-165,197-210` enumerates the root during planning, then `clear(root, b.id)` requests a fresh `root:GetChildren()` array for every build, including new names known absent. The cosmetics variant repeats this at `studio/build/Build/CosmeticMeshes.luau:139-145,159-165,195-208`. The cost is proportional to edits × existing siblings plus quadratic growth in a fresh successful build. No such loop runs per frame.

**Counts.** The actual Luau planners over today's data return 594 food builds and 52 cosmetics builds on an empty root. With successful creates the loops inspect 176,121 and 1,326 unrelated siblings respectively. Replacing 594 existing food templates while maintaining that root size inspects 352,836 children. Warm runs with zero changes skip these loops. Asset fetch latency is unmeasured and may dominate wall time.

**Direction and measurement.** Retain the existing child references per name during planning and clear just that list on each replacement. Low complexity under the single-writer contract, extra transient storage proportional to root size. Keep duplicate cleanup and failed-create semantics. Measure enumerated entries and local CPU time separately from asset waits for cold, sparse, duplicate and warm cases.

I rejected removal of a failed changed template as a defect because the headers and `docs/detail-notes/72/runtime-switch.md:29-40` require fallback. No duplicate names were found in the complete current cosmetics items. The coverage register below is maintained in place as I trace further paths. The gate wrappers, remaining construction geometry and Rust checks still need follow-up.

#### 05:57:42 UTC
## Coverage register

```text
D plans/export_luau.py
D plans/npc_approaches.py
D plans/render_plan.py
M plans/sky-junction-c3.png
S plans/sky-junction-c3.svg
D studio/build/Build/Ambient.client.luau
S studio/build/Build/Ambient.meta.json
D studio/build/Build/Architecture.luau
D studio/build/Build/ArchitectureSpec.luau
S studio/build/Build/Circulation.luau
D studio/build/Build/Club.luau
S studio/build/Build/ClubLaserLayout.luau
D studio/build/Build/ClubLasers.luau
D studio/build/Build/ClubRig.client.luau
S studio/build/Build/ClubRig.meta.json
S studio/build/Build/Common.luau
S studio/build/Build/Core.luau
D studio/build/Build/CosmeticMeshPlan.luau
D studio/build/Build/CosmeticMeshes.luau
D studio/build/Build/Dining.luau
S studio/build/Build/DoorSwing.meta.json
D studio/build/Build/DoorSwing.server.luau
S studio/build/Build/Facade.luau
S studio/build/Build/Fitout.luau
D studio/build/Build/FoodMeshTemplates.luau
D studio/build/Build/Furniture.luau
D studio/build/Build/GroundHall.luau
S studio/build/Build/Hall.luau
D studio/build/Build/HallGear.luau
S studio/build/Build/HallGearLayout.luau
D studio/build/Build/HallLights.luau
D studio/build/Build/HallLightsLayout.luau
S studio/build/Build/HwaDetail.luau
S studio/build/Build/Ink.luau
S studio/build/Build/Moon.luau
D studio/build/Build/MusicRooms.client.luau
S studio/build/Build/MusicRooms.meta.json
D studio/build/Build/OnFrame.luau
D studio/build/Build/PlaceSeats.luau
D studio/build/Build/PropZonesLower.luau
S studio/build/Build/PropZonesMain.luau
S studio/build/Build/Props.luau
D studio/build/Build/Raft.luau
S studio/build/Build/Room.luau
S studio/build/Build/RoomSteps.luau
S studio/build/Build/SeatResponse.meta.json
D studio/build/Build/SeatResponse.server.luau
S studio/build/Build/Service.luau
D studio/build/Build/SkyCar.luau
D studio/build/Build/Sound.luau
S studio/build/Build/Stair.luau
S studio/build/Build/Structure.luau
D studio/build/Build/Surfaces.luau
S studio/build/Build/Systems.luau
S studio/build/Build/UmbraParts.luau
S studio/build/Build/Walls.luau
S studio/build/Build/ZonesClub.luau
S studio/build/Build/ZonesHwaDecor.luau
S studio/build/Build/ZonesLowerBars.luau
S studio/build/Build/ZonesLowerHwa.luau
S studio/build/Build/ZonesMain.luau
S studio/build/Build/ZonesUmbra.luau
S studio/build/Build/init.luau
S studio/build/Build/init.meta.json
S studio/build/BuildNames.luau
D studio/build/BuildingFrame.luau
S studio/build/Catalogue.luau
D studio/build/DoorClearance.luau
D studio/build/FloorLanding.luau
S studio/build/Kit.luau
S studio/build/KitCeleb.luau
S studio/build/KitCityScreen.luau
S studio/build/KitClientGate.luau
S studio/build/KitDjScreens.luau
S studio/build/KitEmotes.luau
S studio/build/KitEvents.luau
S studio/build/KitFood.luau
D studio/build/KitForward.luau
S studio/build/KitGrills.luau
S studio/build/KitHallGear.luau
S studio/build/KitHallLights.luau
S studio/build/KitLoading.luau
S studio/build/KitMoonPanel.luau
S studio/build/KitNpc.luau
D studio/build/KitPalette.luau
S studio/build/KitParty.luau
S studio/build/KitPhotoMode.luau
S studio/build/KitPlayer.luau
S studio/build/KitProfile.luau
S studio/build/KitSettings.luau
S studio/build/KitStadiumDoors.luau
S studio/build/KitStore.luau
S studio/build/KitStreets.luau
S studio/build/KitSwingDoors.luau
S studio/build/KitVenues.luau
S studio/build/KitVipBooths.luau
S studio/build/MoonPlan.luau
D studio/build/PlaceNames.luau
D studio/build/Plan.luau
S studio/build/SkyCarAdditions.luau
D studio/build/SkyCarRecipes.luau
D studio/build/Snapshot.luau
D studio/build/SwapStamp.luau
S studio/build/moon_plan.py
D studio/build/tests/build_names.luau
S studio/build/tests/building_frame.luau
S studio/build/tests/club_lasers.luau
S studio/build/tests/cosmetic_meshes.luau
D studio/build/tests/door_clearance.luau
S studio/build/tests/floor_landing.luau
D studio/build/tests/food_mesh_templates.luau
S studio/build/tests/hall_gear.luau
D studio/build/tests/kit_fresh.luau
D studio/build/tests/snapshot_pages.luau
S studio/build/tests/swap_stamp.luau
S studio/gates/clearances.luau
S studio/gates/code_quality_exceptions.txt
D studio/gates/hold.py
D studio/gates/hud_overlap.luau
D studio/gates/joints.luau
D studio/gates/kit_modules.txt
D studio/gates/kit_source.py
D studio/gates/locks.luau
D studio/gates/luau_bundle.py
D studio/gates/machine_lock.py
D studio/gates/machine_slot.py
D studio/gates/mock_snapshot.py
D studio/gates/pathfinding.luau
D studio/gates/skymask.luau
S studio/gates/tests/architecture_test.luau
S studio/gates/tests/build_mock_test.luau
S studio/gates/tests/build_mock_test.py
D studio/gates/tests/circulation_build_test.luau
D studio/gates/tests/circulation_build_test.py
S studio/gates/tests/circulation_joints_test.luau
S studio/gates/tests/dining_joints_test.luau
S studio/gates/tests/hall_joints_test.luau
S studio/gates/tests/hold_test.py
S studio/gates/tests/joints_club_test.luau
D studio/gates/tests/joints_shell_test.luau
D studio/gates/tests/joints_test.luau
S studio/gates/tests/joints_test.py
S studio/gates/tests/moon_test.luau
S studio/gates/tests/moon_test.py
S studio/gates/tests/no_absolute_paths.sh
D studio/gates/tests/prompt_text_test.py
S studio/gates/tests/room_joints_test.luau
S studio/gates/tests/room_steps_joints_test.luau
D studio/gates/tests/screen_text_test.py
S studio/gates/tests/service_joints_test.luau
S studio/snapshots/building.sums
S studio/snapshots/context.sums
S studio/snapshots/groundhall.sums
S studio/snapshots/skymask.sums
S studio/snapshots/vertical-slice.sums
S tools/rs/clash/Cargo.toml
S tools/rs/clash/build.rs
D tools/rs/clash/src/broad.rs
D tools/rs/clash/src/check.rs
D tools/rs/clash/src/contacts.rs
S tools/rs/clash/src/error.rs
S tools/rs/clash/src/lib.rs
S tools/rs/clash/src/model.rs
D tools/rs/clash/src/run.rs
S tools/rs/clash/src/store.rs
D tools/rs/clash/src/visibility.rs
S tools/rs/clash/tests/clash_test.rs
S tools/rs/datum/Cargo.toml
S tools/rs/datum/src/designs/far.rs
S tools/rs/datum/src/designs/mod.rs
S tools/rs/datum/src/designs/piers.rs
S tools/rs/datum/src/designs/signature.rs
S tools/rs/datum/src/designs/twist.rs
S tools/rs/datum/src/detail/mod.rs
S tools/rs/datum/src/detail/parts.rs
S tools/rs/datum/src/error.rs
S tools/rs/datum/src/extents.rs
S tools/rs/datum/src/flat.rs
S tools/rs/datum/src/flat/compound.rs
S tools/rs/datum/src/flat/value.rs
S tools/rs/datum/src/items.rs
D tools/rs/datum/src/lib.rs
D tools/rs/datum/src/plan.rs
S tools/rs/datum/src/scalars.rs
D tools/rs/datum/src/shapes.rs
S tools/rs/datum/src/source.rs
S tools/rs/datum/src/tables.rs
S tools/rs/datum/src/towers.rs
D tools/rs/datum/tests/fixtures/context_plan_values.tsv
D tools/rs/datum/tests/parity.rs
S tools/rs/datum/tests/sources.rs
D tools/rs/datum/tests/support/reference.rs
S tools/rs/keepout/Cargo.toml
D tools/rs/keepout/src/check.rs
S tools/rs/keepout/src/error.rs
S tools/rs/keepout/src/keepout.rs
S tools/rs/keepout/src/lib.rs
S tools/rs/keepout/src/name.rs
D tools/rs/keepout/src/place.rs
D tools/rs/keepout/src/registry.rs
D tools/rs/keepout/src/tiles.rs
S tools/rs/keepout/tests/codec.rs
S tools/rs/keepout/tests/place.rs
S tools/rs/keepout/tests/registry.rs
S tools/rs/keepout/tests/support/mod.rs
S tools/rs/keepout/tests/tiles.rs
S tools/rs/kit/Cargo.toml
S tools/rs/kit/build.rs
S tools/rs/kit/src/assigns.rs
S tools/rs/kit/src/ast.rs
S tools/rs/kit/src/builtins.rs
S tools/rs/kit/src/call.rs
S tools/rs/kit/src/env.rs
S tools/rs/kit/src/error.rs
D tools/rs/kit/src/eval_expr.rs
D tools/rs/kit/src/exec.rs
D tools/rs/kit/src/heap.rs
D tools/rs/kit/src/index.rs
D tools/rs/kit/src/kit.rs
S tools/rs/kit/src/lex.rs
S tools/rs/kit/src/lex_text.rs
S tools/rs/kit/src/lib.rs
S tools/rs/kit/src/machine.rs
S tools/rs/kit/src/parse.rs
D tools/rs/kit/src/parse_expr.rs
S tools/rs/kit/src/parse_stmt.rs
S tools/rs/kit/src/parse_type.rs
S tools/rs/kit/src/source.rs
D tools/rs/kit/src/taint.rs
S tools/rs/kit/src/token.rs
S tools/rs/kit/src/value.rs
D tools/rs/kit/src/values.rs
D tools/rs/kit/src/walk.rs
S tools/rs/kit/src/walk_keys.rs
S tools/rs/kit/src/walk_res.rs
S tools/rs/kit/tests/entries.rs
D tools/rs/kit/tests/fingerprint.rs
D tools/rs/kit/tests/frozen.rs
S tools/rs/kit/tests/keyed_loops.rs
S tools/rs/kit/tests/loop_calls.rs
S tools/rs/kit/tests/modules_drift.rs
S tools/rs/kit/tests/parity.rs
S tools/rs/kit/tests/rewalk.rs
S tools/rs/kit/tests/subset.rs
S tools/rs/kit/tests/support/mod.rs
S tools/rs/plan/Cargo.toml
S tools/rs/plan/src/approaches/floor.rs
D tools/rs/plan/src/approaches/groups.rs
S tools/rs/plan/src/approaches/mod.rs
D tools/rs/plan/src/build.rs
D tools/rs/plan/src/checks/clearance.rs
S tools/rs/plan/src/checks/extras.rs
S tools/rs/plan/src/checks/gap.rs
D tools/rs/plan/src/checks/kit.rs
D tools/rs/plan/src/checks/mod.rs
D tools/rs/plan/src/checks/overhead.rs
D tools/rs/plan/src/checks/walk.rs
D tools/rs/plan/src/checks/wraps.rs
S tools/rs/plan/src/consts/ceiling.rs
S tools/rs/plan/src/consts/core_kitchen.rs
S tools/rs/plan/src/consts/dining.rs
S tools/rs/plan/src/consts/door_plates.rs
S tools/rs/plan/src/consts/eclipse.rs
S tools/rs/plan/src/consts/extras.rs
S tools/rs/plan/src/consts/furniture.rs
S tools/rs/plan/src/consts/hwa_extras.rs
S tools/rs/plan/src/consts/hwa_seating.rs
S tools/rs/plan/src/consts/layout.rs
S tools/rs/plan/src/consts/levels.rs
S tools/rs/plan/src/consts/lower.rs
S tools/rs/plan/src/consts/mod.rs
S tools/rs/plan/src/consts/palette.rs
S tools/rs/plan/src/consts/restrooms.rs
S tools/rs/plan/src/consts/rig.rs
S tools/rs/plan/src/consts/settled.rs
S tools/rs/plan/src/consts/shapes.rs
S tools/rs/plan/src/consts/umbra.rs
S tools/rs/plan/src/consts/wraps.rs
S tools/rs/plan/src/draw/dining.rs
S tools/rs/plan/src/draw/eclipse.rs
S tools/rs/plan/src/draw/extras.rs
S tools/rs/plan/src/draw/furniture.rs
S tools/rs/plan/src/draw/hwa_lounge.rs
S tools/rs/plan/src/draw/hwa_rooms.rs
S tools/rs/plan/src/draw/legend.rs
S tools/rs/plan/src/draw/lower_floor.rs
S tools/rs/plan/src/draw/main_floor.rs
S tools/rs/plan/src/draw/main_labels.rs
S tools/rs/plan/src/draw/main_portal.rs
S tools/rs/plan/src/draw/mod.rs
S tools/rs/plan/src/draw/restrooms.rs
S tools/rs/plan/src/draw/section.rs
S tools/rs/plan/src/draw/shell.rs
S tools/rs/plan/src/draw/umbra.rs
S tools/rs/plan/src/export.rs
D tools/rs/plan/src/exported.rs
S tools/rs/plan/src/lib.rs
D tools/rs/plan/src/main.rs
S tools/rs/plan/src/num.rs
S tools/rs/plan/src/py.rs
D tools/rs/plan/src/pyfmt.rs
D tools/rs/plan/src/registry.rs
D tools/rs/plan/src/sector.rs
S tools/rs/plan/src/svg.rs
S tools/rs/plan/src/value.rs
S tools/rs/plan/tests/approaches.rs
D tools/rs/plan/tests/checks.rs
S tools/rs/plan/tests/drift.rs
D tools/rs/plan/tests/fixtures/approaches.out
D tools/rs/plan/tests/fixtures/checks.out
D tools/rs/plan/tests/fixtures/pyfmt_corpus.txt
D tools/rs/plan/tests/fixtures/registry.txt
S tools/rs/plan/tests/fixtures/render_plan_exprs.txt
D tools/rs/plan/tests/fixtures/target_keys.txt
S tools/rs/plan/tests/parity.rs
D tools/rs/plan/tests/pyfmt_corpus.rs
D tools/rs/plan/tests/registry.rs
S tools/rs/plan/tests/sheet.rs
S tools/rs/planar/Cargo.toml
D tools/rs/planar/src/coplanar.rs
S tools/rs/planar/src/error.rs
S tools/rs/planar/src/lib.rs
D tools/rs/planar/src/panel.rs
S tools/rs/planar/tests/coplanar.rs
S tools/rs/planar/tests/cut_panel.rs
S tools/rs/plandiff/Cargo.toml
S tools/rs/plandiff/src/change.rs
S tools/rs/plandiff/src/csv.rs
D tools/rs/plandiff/src/diff.rs
S tools/rs/plandiff/src/error.rs
S tools/rs/plandiff/src/join.rs
D tools/rs/plandiff/src/lib.rs
D tools/rs/plandiff/src/matching.rs
D tools/rs/plandiff/src/part.rs
D tools/rs/plandiff/src/placed.rs
S tools/rs/plandiff/src/report.rs
D tools/rs/plandiff/src/select.rs
S tools/rs/plandiff/tests/common/mod.rs
S tools/rs/plandiff/tests/real_pages.rs
S tools/rs/plandiff/tests/synthetic.rs
```

## Continuing review

#### 06:00:20 UTC
**Independent execution for BUILD-06 and BUILD-07.** I ran the reported inputs through today's actual `Kit.Joint`, using `studio/npc/tests/kitload.luau` for the offline shims, the manifest Kit source and the committed Plan. For BUILD-06 the B,C pair by itself returned 1 offender. Among the six permutations, A first yielded 0 offenders both times, B or C first yielded 1 each time. For BUILD-07 `#Joint.coplanar(...).overlaps` was 1 without the tiny cube and 0 with it. These direct runs supersede the earlier evidence limits on those two cases.

The normal Luau bundler writes a temporary tree, so I used only its pure `bundle_text` and fed the unchanged bundled scripts to a local Luau process using `-O2 --codegen`, loading the chunk with its own relative filename so its requires work. Earlier attempts using the CLI's `-`, unnamed chunks and raw multiline REPL input gave unsupported input/require, parse errors or no output. I discarded those, then required the explicit success and zero-failure summaries of each script. Existing `studio/build/tests` checks passed for hall gear (51), club lasers (13) and Kit freshness (7). `studio/gates/tests` checks passed for joints (127, no optional base), architecture (24), circulation joints (38), dining (22), hall (12), club (23), room (17), room steps (23) and service (30). No source, test or scratch files were written. I am checking how the Rust geometry and diff readers classify or invalidate the same kinds of evidence.

#### 06:02:23 UTC
### BUILD-18 | Medium | Confirmed | Bug | A long beam lets unrelated small parts match far beyond their permitted distance

**Plan comparison.** The limit at `tools/rs/plandiff/src/lib.rs:46-47` and `tools/rs/plandiff/src/placed.rs:55-56,87-100` is the larger of 8 studs and half the part's longest extent. `Matcher::shift` at `tools/rs/plandiff/src/matching.rs:186-217` applies the limit to its anchor alone. `carried` and `apply` (223-251) then query near the translated position with `SHIFT_TOL`, accepting any same-size compatible hit there. Neither compares the original distance with that part's radius. `tools/rs/plandiff/src/diff.rs:209-239` reports those matches as moves. The facade report at `tools/rs/seoul-facades/src/page/diff.rs:78-107` groups rows by tower, so many different-sized parts share a matching pool.

**Numerical trace.** Put an 80×1×1 beam first at (0,0,0), then unit blocks at (0,10,0) and (0,20,0) in a single element. Translate all three by (30,0,0) in B. No exact or near pair exists. The first anchor has radius 40. Its translation lands all three perfectly, reaches the threshold 3 (lines 34-41), and accepts both small blocks although 30 > 8. The result has three moves instead of one move and two removals and additions under the stated limit. The example was traced through the algorithm, without building Rust.

**Direction and regression.** Check the original radius for every contributed and consumed pairing. Exercise the mixed-size case and the existing dense shifted grid at `tools/rs/plandiff/tests/synthetic.rs:225-245`. Small change. Keep the score and assignment predicates identical. Expected diff counts may change.

### BUILD-19 | Low | Confirmed | Bug | Reordering coincident parts can invent flag changes

**Plan comparison.** `tools/rs/plandiff/src/diff.rs:73-80` groups by shape and finish. The exact key at `tools/rs/plandiff/src/placed.rs:104-123` contains size and points. `tools/rs/plandiff/src/matching.rs:4-5,105-131` pairs exact ties by index. `tools/rs/plandiff/src/diff.rs:235-240` compares the flags only after pairing. Although a flag change must stay matchable, equal flags have no preference even within an otherwise identical multiset.

**Trace.** Feed the same unit block twice with identical element, pose and finish but flags “d” then “s”. Reverse those rows in B. The physical part multiset, including flags, is unchanged. Stage 1 pairs index 0 to 0 and 1 to 1. The result shows d→s and s→d, inflating the change report and named case counts. The adapter preserves the raw flags at `tools/rs/seoul-core/src/diff_parts.rs:27-39`. No evidence that today's generated rows have this reorder was established.

**Direction and regression.** Prefer equal flags among otherwise exact ties before pairing leftovers by index. Low to moderate complexity. Require zero changes for a reordered identical multiset, a single reflag for one real edit and retention of the moved-and-reflagged case at `tools/rs/plandiff/tests/synthetic.rs:416-435`. Preserve the general rule that different flags still allow a paired change.

#### 06:03:28 UTC
### BUILD-20 | Medium | Confirmed | Quality | A ring's visible opening has no field in the plan comparison

**Construction review evidence, shared with city.** `tools/rs/plandiff/src/part.rs:17-19,38-52` explicitly models a ring by its outer cylinder. `tools/rs/plandiff/src/placed.rs:76-80` retains only the outer length, diameter and cap centers. The Seoul facade report feeds just the Parts rows to this representation (`tools/rs/seoul-facades/src/page/diff.rs:78-107`), even though it writes the separate inner diameter at `tools/rs/seoul-facades/src/page/element.rs:118-122`. `tools/rs/plandiff/src/report.rs:197-226` gives tolerances and totals without exposing this coverage gap. The ordinary placed snapshot also records outer bounds and `UsePartColor`, without the union's actual cut (`studio/build/Snapshot.luau:84-117`).

**Concrete risk.** Compare two otherwise identical copies of the tower rows with the first bore at `studio/context/SeoulPlanTowers4.luau:3487-3492` reduced from 12.4 to 4.8. Both values satisfy `studio/context/SeoulRowsRead.luau:742-760` since a smaller positive bore also fits. `studio/context/SeoulRows.luau:167-180,193-195` subtracts a cylinder of that exact diameter. The opening loses 3.8 studs of radius but the caller passes identical inputs to plandiff. An unchanged outer box also makes the snapshot line identical. This is an evidence limitation established by tracing row fields, not a claim that all graph hashes ignore the edit or that it occurred in Studio.

**Direction and regression.** Include a bore comparison in the ring-aware adapter or label such rows unverified and surface the diameter deltas separately. Check a bore-only change against unchanged and reordered rows. Moderate integration cost given global row references and the generic shape representation. Avoid replacing the established outer-solid comparison or changing gate counts without approval.

### BUILD-21 | Low | Confirmed | Performance | Keep-out tile setup discards and reconstructs the producer mapping

**Rust keep-outs and Seoul site graph.** `tools/rs/seoul-site/src/section/tiles.rs:31-47` already enumerates each fill's touched tiles with `g.tiles_touching(&b)`. It saves just the distinct keys, then calls `tile_producers` per key. `tools/rs/keepout/src/tiles.rs:150-180` allocates a fresh boxed vector and clones every producer id for each tile. `tools/rs/graph/src/tiles.rs:17-34` scans those bounds again and clones the matching ids. The site section sets this up before adding its piece nodes (`tools/rs/seoul-site/src/section.rs:191-194`).

**Scale.** Every such graph construction pays P × T producer clones and comparisons beyond the original intersection enumeration, for P nonempty producers and T distinct tile keys. In a sparse example of 100 disjoint fills each touching one distinct tile, 100 known memberships induce 10,000 producer clones and 10,000 box comparisons before sorting the inputs. This is an operation count, not a measurement of current site size or elapsed time. Existing small sites can see little gain.

**Direction and measurement.** Accumulate sorted producer ids per tile during the first enumeration, preserving closed-boundary membership, uniqueness and deterministic order. Moderate tradeoff in retained membership lists. Count clones and compare graph construction time and exact input keys in sparse and dense scenes, including shared-face tiles and shuffled inputs in `tools/rs/keepout/tests/tiles.rs:180-203`.

I checked the Rust classifier's opaque cover handling. It requires every corner inside an exact polyhedron, so BUILD-07 is specific to the Luau gate. I also checked that pair-cache reads are classified again under the current declarations and visibility. The upcoming checks cover remaining geometry and datum readers, shell and room constructors and the gate drivers.

#### 06:06:47 UTC
### BUILD-22 | Low | Confirmed | Quality | Datum’s public parity contract promises a cross-language check the test does not perform

At `tools/rs/datum/src/lib.rs:19-23` the guarantee is that parity “runs context_plan.py” and “a Python edit fails” the tests. In `tools/rs/datum/tests/parity.rs:1-7,204-210,233-248,254-289` Rust output is compared to a committed snapshot produced by Rust itself. Other assertions check names and Plan scalars. An edit to an existing Python scalar or function body that preserves names can therefore be missed. This matters for diagnosing generated geometry differences and for maintainers relying on the stated parity invariant when checking ports. The test header and `tools/rs/README.md:98` already describe the narrower contract correctly.

I compared all 5,760 snapshot entries in `tools/rs/datum/tests/fixtures/context_plan_values.tsv` in memory with the corresponding functions and data in `studio/context/context_plan.py`, following the fixed sample order. With the local Python, 976 of 3,179 rect_dist entries differed by one or two representable steps, at most 4.55e-13. For example rect_dist.7 is 1458.332192951935 versus 1458.3321929519352. Repeating with the legacy compensated hypot from `tools/rs/geom/src/pymath.rs:44-75` on the same inputs gives zero differences across the entire file. See `tools/rs/datum/src/shapes.rs:74-77` and `studio/context/context_plan.py:579-583`. This is evidence about test coverage only. Legacy rounding is intentional and I found no visible world error from these last bits.

Small correction to the public contract, specifying exactly which interpreter semantics and snapshot are authoritative. A source drift check would be a separate choice under frozen-Python policy. Validate by tracing a same-name value edit against each assertion and checking the legacy hypot sample. Avoid changing legacy arithmetic or blindly regenerating golden pages.

Progress — checked the complete datum snapshot independently of its producer, isolated the rounding difference, rejected current visible geometry damage. Continuing through the remaining plan draw, gate and construction paths.

#### 06:07:54 UTC
### BUILD-23 | Medium | Confirmed | Reliability | HudText ownership gate misses assignments through a view record

`docs/ops/rules.md:348-352` and `studio/Workspace.README.lua:3931-3936` require screen text and text roles to go through HudText. `studio/gates/tests/screen_text_test.py:40-43,99-120` matches an optional single receiver preceded by `(?<![\w.])`. A receiver like `piece.label` is common in the real UI, e.g. `studio/player/client/MixPanelView.luau:608` currently calls `HudText.text(piece.label, text)`. Replacing that call with `piece.label.Text = text` would violate the rule and pass this check. The matcher cannot consume both segments and the dot before label prevents starting there.

Verified by feeding single lines by anonymous pipe to the unchanged Python `check` function with the above client path. `label.Text = text` produces a failure, but `piece.label.Text = text`, `piece.label.TextTransparency = 0.5`, `piece.label.FontFace = someFace` and literal-index `piece.label["Text"] = text` all report zero, as does the valid HudText call. `python3 -B studio/gates/tests/screen_text_test.py` passed the present tree, 654 files and two marked 3D lines. A supplemental dotted-property search did not find a present direct violation among those files.

This can let casing and role regressions ship unnoticed. Match the terminal property write independent of receiver length in the maintained gate implementation, respecting the frozen Python rule. Modest complexity for dotted receivers, more for literal keys and excluding strings or comparisons. Add positive and negative examples including the allowed marked display lines to bound false positives.

#### 06:08:25 UTC
### BUILD-24 | Low | Confirmed | Reliability | Unreadable hold text escapes the documented refusal path

The offline hold reader promises a `HoldError` and defined refusal exit for any unreadable hold in `studio/gates/hold.py:16,32-34,194-202`. In `read_hold` at lines 132-145 the UTF-8 decode happens in `f.read()` under only an OS-error catch. The later ValueError handler starts after reading. With a file ending midway through a multi-byte character the UnicodeDecodeError escapes. `tools/director/places.sh:39,175,243` invokes this reader and `studio/context/seoul_plan.py:838-852` only catches HoldError. Those Python paths thus surface a traceback and exit 1 instead of a clear refusal with code 2 for the reader or 3 for the generator. This still stops the run. I found no bypass of the hold and make no claim about the Rust path.

I fed `read_hold` anonymous pipes. A lone opening brace yielded the expected HoldError. A brace followed by byte FF or a suites string truncated at byte E2 yielded UnicodeDecodeError. `studio/gates/tests/hold_test.py:61-72` only supplies corrupted JSON that is valid UTF-8. Low complexity in the supported reader or replacement to include decoding in the unreadable path. Confirm both refusal statuses on malformed bytes, plus the missing-file case, retaining the existing hold protocol and frozen-source policy.

#### 06:09:21 UTC
### BUILD-25 | Medium | Confirmed | Reliability | Failed CSG leaves a build input in live ServerStorage

In `studio/build/Kit.luau:5251-5265` the common `Kit.subtract` assigns `base.Parent = game:GetService("ServerStorage")` before calling SubtractAsync and destroys the base only on a normal return. `studio/build/Build/SkyCar.luau:204-215,240,247-268,598-623` duplicates the lifetime in `join` for both UnionAsync and SubtractAsync. A thrown CSG error leaves at least the base parented outside the trial root. Examples of actual paths include the hood body in `studio/build/Build/Furniture.luau:543-550` and the first union of a SkyCar template. Destroying or abandoning an unparented trial tree cannot clear those instances, contrary to the unchanged-place expectation in `docs/ops/build.md:71-73`. The previous car survives because its removal is late. Retrying can accumulate unrelated solids in the saved service.

Verified offline using the unchanged Kit under `studio/npc/tests/kitload.luau:37-52`, with its globals argument providing a service stand-in and a base whose subtraction throws. The caller received the error, the base’s Parent remained ServerStorage, and neither input had its destroy method called. This checks cleanup semantics under error, not the frequency of Studio CSG failures. The default mock in `studio/gates/tests/build_mock_test.luau:477-490` always returns a stand-in for validly typed inputs.

Use one cleanup boundary around both CSG operations and rethrow the original error. Modest complexity given the two fidelity modes and ownership of intermediate unions. A fault-injected rehearsal should compare the service children, old template and thrown error before and after each call, including a failed second cut. Keep success behavior unchanged.

Progress — checked all 25 Kit forwarders against their PlaceNames values, type targets, Kit references and real shared modules. Both shared symlinks for PlaceNames and Kit resolve to their owners. No name mismatch. Reviewed hold failures and the HudText checker, traced CSG input ownership across structure, fitout and sky car builders. Continuing through remaining constructors, gate wrappers and Rust plan modules.

#### 06:10:12 UTC
### BUILD-26 | Medium | Confirmed | Quality | The cited sky car constructor and recipe parity suite is missing

Three construction contracts rely on `studio/build/tests/sky_car.luau`. `studio/build/SkyCarRecipes.luau:2-5` says the test “fails unless the string is that file byte for byte”, `studio/build/SkyCarAdditions.luau:30-31` says it builds and checks every entry, and `studio/build/Build/SkyCar.luau:51-52,105,598-624` points there for template construction. `docs/detail-notes/68/runtime.md:114-122,456-459` also promises comparison with the runtime stand-in. That file is absent in the checkout and at HEAD. Searching tracked studio and tool sources for the constructor, additions and recipe references found no corresponding automated comparison. The gate mock does not call this builder. `tools/rs/seoul-facades/tests/game_skycar_clearance.rs:5-9,34` uses its own fixture to test clearance.

I extracted the Luau string and compared it byte for byte with `docs/detail-notes/68/sky-car-lens-recipes.json` and the clearance fixture. All currently agree at 78,542 bytes, with 36 unions, 73 parts and 11 rigs. Changing a single recipe offset in the Luau copy would leave both fixtures and the stand-in unchanged. The server’s template lookup and missing-part checks in `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:95-135` cannot attest byte parity. This is a concrete risk when updating the template, not a report of present recipe drift.

Restore an executable comparison or point all callers to an equivalent maintained harness. The byte check is small, the constructor comparison is moderate because of the CSG stand-ins, item 64 additions, root-frame transform and rig mapping. Confirm drift of one same-named offset, one rig axis and one missing trim entry each fail the intended check. Keep the offline geometry claim limited to what a mock models.

#### 06:11:33 UTC
### BUILD-27 | Medium | Confirmed | Reliability | A blocking ground hall keep-out failure is silently accepted by the offline build

`studio/build/Build/GroundHall.luau:15-22,119-127,160-170` calls a part outside the reserved boxes a “blocking FAIL”, consistent with `docs/ops/rules.md:463-468`. If a lobby fitting extends beyond the reveal, `outside` can return the named part. The sole response is `warn`, after which the constructor still moves and parents the model. `studio/gates/tests/build_mock_test.luau:629` binds `warn = function(...) end`. The GroundHall path in `studio/gates/mock_snapshot.py:266-272,295-315` raises only on a thrown error, then reports ordinary snapshot data. It never checks the returned hall against the boxes. The comparison can report changed geometry, but does not classify even a newly expected part as outside the reservation. A live operator could still spot a warning manually.

Verified the return, warning binding and all tracked uses of `GroundHall.outside` and `GroundHall.build`. No additional acceptance check was found on this path. This is a guard defect under a future protrusion, not evidence a current part is outside. Compare `studio/build/Build/RoomSteps.luau:362-364`, which asserts containment. Make failure explicit before the transform or require an affirmative containment result at acceptance. Low complexity, with a dependency on retaining the construction-space check before the frame is applied. Verify a fitting protruding beyond tolerance fails with its name and leaves the target parent unchanged, while a face within EPS passes.

Progress — 73 circulation build checks passed for 585 parts and 19 lights including eight shadow casters. Shell checks passed in current-only mode (23), then with the suite’s two bundled historical Facade and Stair source fixtures (35). Used unchanged driver source order with in-memory Luau CLI input, no temporary runner files. Core cladding child collection was reviewed, but I have no evidence of a wrong lock in the current build. Remaining coverage includes plan rendering and Rust diagnostics.

#### 06:12:32 UTC
### BUILD-28 | Low | Confirmed | Performance | Offline snapshot reporting formats and sorts the same whole root three times

`studio/gates/mock_snapshot.py:249-263,274-315,411-423` calls `Snapshot.lines`, `Snapshot.take` and `Snapshot.rows` for each of five roots, twice with --ref. `studio/build/Snapshot.luau:240-260,305-318,335-337,369-376` shows that take calls lines again only to produce a large text whose last line the caller extracts. Rows re-formats every instance and sorts the whole list a third time to get its total, as well as the per-key lists. There are no geometry writes between these calls. The separately needed descendant digest is additional.

Using the last lines of `studio/snapshots/building.sums:58`, `context.sums:15`, `groundhall.sums:2` and `vertical-slice.sums:8` gives a scale of 82,007 lines for four roots alone. At those sizes this path formats 246,021 lines per revision. Reusing one collection would remove 164,014 line formats and two global sorts per root, besides duplicate body construction. Those are operation estimates from reference counts, not a timed run, and omit District. In the same API `Snapshot.elements` at lines 344-363 passes already sorted results from placedLines to row which sorts them again. I found no active hot caller of that smaller case.

Expose a combined single-capture result for offline reporting, preserving independent APIs where the caller needs only one form. Moderate complexity under the tooling policy. Benchmark wall time, peak resident memory and formatting counts per root on identical inputs and require byte-identical rows, totals and sorted lines, including empty roots. One collection can hold row buckets longer, so avoid a persistent cache across geometry edits or frame changes.

Scope note — mock_snapshot’s Building path passes no frame, whereas the published Building rows use Kit.Building (`docs/ops/gates.md:189-196`). It compares working tree against a selected ref in the same manner. I do not treat its output as interchangeable with a live baseline or count the coordinate choice alone as another defect.

#### 06:13:40 UTC
Progress — independently regenerated all 494 registered obstacles and sectors plus 334 target grouping keys using `plans/npc_approaches.py` and the registry fixture’s flattening rules. Both fixtures match exactly. All 743 unique Python line and name markers in the Rust plan sources match the marker set in `render_plan_exprs.txt`. I sampled the draw and constants families and traced seating grouping into the approach survey. The linear grouping search scales quadratically, but the present input has only 215 seat targets and 123 groups, so I have no evidence it dominates the survey. Remaining focus includes Rust numeric semantics, Kit data propagation, diagnostics and the remaining smaller builders.

#### 06:14:44 UTC
### BUILD-29 | Medium | Confirmed | Bug | UMBRA spine check drops a fitting flush against the library

The route along the west wall must retain 12 studs (`plans/render_plan.py:1082,1456-1459`, `studio/Workspace.README.lua:172`). In `tools/rs/plan/src/checks/overhead.rs:127-161` and `plans/render_plan.py:4019-4042`, the west edge of clear floor is computed only from boxes starting at the wall. East-side boxes then require `b.rect[0] > left`. A fitting attached flush to the room side of a bookcase starts at left, so neither set includes it. This changes the calculated width itself, separately from whether a failed result blocks export.

I used the unchanged Python function with the current registered layout in memory. Baseline is 12.05 at y=39.5, between the library ending at x=147.5 and a cluster starting at x=159.54690669467413. Adding a lower item with rectangle (147.5,39.25,147.75,41.25) still reports 12.05 and returns 0 instead of reporting 11.80, below binding clearance. Changing only its start from 147.5 to 146 makes the same check report LOW 11.80 and return 1. The first case is on a sampled row, so no grid approximation is required to reproduce. I also confirmed a narrower y interval of 39.6–39.9 can fall between samples, which is an explicit limitation of the documented grid.

Merge touching or overlapping occupied intervals from the wall through the last contiguous fitting before taking the nearest east edge. Small to moderate complexity, with tolerance and deterministic reporting of the responsible piece important. Verify both rectangles, a separated obstacle and an unchanged current layout. Preserve the existing report for the present clear case.

#### 06:15:41 UTC
### BUILD-30 | Low | Confirmed | Bug | A type assertion on a call spreads extra values in the Kit reader

The evaluator promises exact local and table assignment semantics for simple functions at `tools/rs/kit/src/lib.rs:15-26`. In `tools/rs/kit/src/parse_expr.rs:114-117,124-129` the parser consumes `:: T` and returns the original expression unchanged. `tools/rs/kit/src/values.rs:71-99` therefore still sees a Call in the tail position and takes every return. `tools/rs/kit/src/call.rs:55-61` returns all results of a known local function. `tools/rs/kit/src/eval_expr.rs:103-109` applies the same expansion to a table’s last item.

I ran the Luau CLI with `local function vals() return 7,11 end`. `local a,b = vals() :: number` gave 7 and nil, and `#{vals() :: number}` gave 1. The unasserted control gives 7 and 11. Tracing the Rust paths for the asserted calls yields 7 and 11 and a list of length 2. A statically consumed table can therefore gain an extra position or a fallback can take a different branch. This is a supported-input edge, without a demonstrated current Kit occurrence. I checked the Luau result directly and the Rust result by control flow.

Preserve the one-value boundary of an assertion as for a parenthesized value. Small parser change with dependencies on the tracer and argument expansion. Compare asserted and plain calls in tail argument, assignment, return, and table contexts including a no-result call.

#### 06:16:58 UTC
### BUILD-31 | High | Strong evidence | Reliability | Python can hold the shared queue waiting for slots a Rust batch cannot release

The multi-slot progress argument in `tools/rs/README.md:148-157` assumes a single-slot client never waits while holding a resource the batch needs. Python’s reader uses a strict prefix of the Rust slots. `studio/gates/machine_lock.py:37-43,81-84,214-225,242-270` uses two slots per counted core and holds the common queue until `_await_any` returns. `tools/rs/common/src/machine_lock/mod.rs:59-65,119-123` uses three. `tools/rs/common/src/machine_lock/pool.rs:200-212,237-273,311-338` claims slots from index zero, drops the queue after **each** claim, and retains all earlier slots while it reacquires the queue for the next slot. The multi-take lock serializes only Rust batches. A Python single taker does not acquire that lock.

A concrete interleaving on four logical CPUs, with separate jobs and no inherited slots, follows.

1. A Rust check wants eight, capped to six (`tools/rs/mhold/src/caps.rs:12,62-76`, `tools/rs/mhold/src/hold.rs:40-49`). It owns 0–3 and drops the queue after taking slot 3.
2. A concurrent `machine_slot.py` caller, e.g. `studio/club/tests/rave_golden.sh:26`, wins the queue. Its entire pool is 0–3. It holds the queue waiting for one of those four, even though 4 and 5 are free.
3. Rust now blocks at `lock(&queue, Mode::Exclusive)` to take its fifth. It cannot reach its command or release 0–3 until the six claims finish. Python cannot finish waiting until one of those four releases. No ordinary third-party slot completion can resolve this cycle.

The same schedule on an 18-core machine requires a batch larger than 32, e.g. an explicit 33 requested by `tools/rs/tablemeshes/src/blender.rs:61-68`, with 16 slots outside Python’s range. A default eight-slot Rust check alone on that 18-core host does **not** trigger this case. Checked the branch conditions and acquisition order by source, including the inherited-slot exemption and the intentional subset assertion at `tools/rs/common/tests/interop.rs:66-68`. I did not manipulate machine locks or try to hang this checkout.

Impact is a stalled check, regeneration or tool job until interruption. Align admission across the two clients so a queue owner never waits only on slots held by the next queue waiter. A common slot universe via the maintained runner is one direction, with moderate complexity around frozen Python wrappers, inherited slots and mixed worktrees. Verify a controlled four-versus-six slot interleaving under an isolated temporary pool with barriers and a deadline, then repeat with an existing inherited slot, ordinary single clients and two Rust batches.

Progress — checked the entire 4,138-case plan formatting corpus against local CPython 3.15.2, including numeric bits, string padding and escaping. All matched the fixture. Verified the distinct type-assertion behavior in native Luau. Traced legacy machine slots into the common Rust queue, identified the mixed-width cycle and limited the claim to supported sizes and independent callers. Continuing through smaller constructors and fixtures.

#### 06:18:07 UTC
### BUILD-32 | Low | Confirmed | Quality | Club lighting writes a second copy of the runtime attribute contract

`studio/build/BuildNames.luau:2-13,467-474` owns the rig names, and `docs/ops/rules.md:76-80` requires a common source. `studio/build/Build/Club.luau:24-25` already resolves this module for pivots. Yet `Club.ledWall` writes literal “Col”, “Row”, “Cols” and “Rows” at lines 869-874, with literal backing at line 857, and the legacy laser writes “Index” at line 942. The wall and console face are built via `studio/build/Build/ZonesClub.luau:367-394`. `studio/club/client/ClubRigFixtures.luau:34-41,113-115,251-284` reads the exported values. A rename in the designated owner alone silently removes panels from discovery for Col or passes missing dimensions to `studio/club/client/ClubRigLed.luau:51-54,79-81,121` for Rows and Cols. These are direct literals in a writer, not the separately documented transitional Kit aliases.

Names agree at this revision. The existing frozen-name test `studio/build/tests/build_names.luau:1-41` passes while never calling this builder. Use the available BuildNames lookup for the writer and check one built panel, backing and both dimensions through the consumer’s keys. Low complexity with one test dependency on the builder’s lazy require. Preserve the distinct laser paths. I specifically rejected a missing-Index defect in the engine rig. `studio/build/Build/ZonesClub.luau:396-418` separates EngineLasers from legacy Lasers, and `studio/club/client/LaserFan.luau:404-440` reads the numbered target suffix for the former.

#### 06:18:53 UTC
### BUILD-33 | Medium | Confirmed | Bug | A sub-tolerance wall remnant connects two separated trim runs diagonally

`studio/build/Build/ArchitectureSpec.luau:98-149` promises continuous paths after cuts. `splitPath` closes a prior path when `#spans == 0`, but if every remaining span is at most JOINT_TOL it emits nothing and never closes that path. A subsequent segment can attach to the preceding parallel face. `centreLine` at lines 153-170 then assumes an orthogonal corner, inventing a point with the wrong coordinates. This is used when fitting the skirting past stations, the wine wall and kitchen in `studio/build/Build/Architecture.luau:202,316-362`.

Direct offline Luau probe of the unchanged module loaded with current Kit and the two module references supplied. Use consecutive faces x from (0,0) to (10,0), y to (10,5), x back to (0,5), cutting the middle face from 0.005 to 5. Tolerance is 0.01. At zero offset the actual result is one line through (0,0), (5,0), (0,5). Cutting from 0 instead gives the expected two paths (0,0) to (10,0) and (10,5) to (0,5). Cutting from 0.02 yields two paths with the small legitimate return retained. This specific fault needs a changed cut, and the current architecture suite passed.

Close the prior run when a face contributes no usable span. Small change to path continuity with downstream panel, sill and joint dependencies. Check forward and reversed faces, exactly-at-tolerance remnants, absent and whole-face cuts and the 0.02 control. Assert no unintended diagonal is produced.

#### 06:19:47 UTC
### BUILD-34 | Low | Confirmed | Bug | Raft cut-out correction can move every hanger beyond its support

`studio/build/Build/Raft.luau:38-53,68-78,113-132` validates only that openings with fascia fit inside the inner rectangle. A hanger inside a hole is repeatedly moved along X to the opposite side plus HANGER_INSET. No check ensures its final centre or footprint stays inside the raft. `studio/build/Build/ZonesMain.luau:155-170` passes the contained cut-outs, including the plan’s existing 20×20 square around (220,20) from `studio/build/Plan.luau:783-788`. `studio/build/Kit.luau:2635-2640` sets fascia to 0.6 and hanger inset to 2.

I ran the unchanged Raft and Surfaces constructors in the Luau CLI with the real Plan and Kit dimensions, substituting recording functions only for engine output. The current wing’s four hanger centres are inside its bounds. A valid smaller rectangle (208.5,8.5,231.5,31.5) around the same column and its (210,10,230,30) cut-out passes the opening check but emits both pairs at x=232 and 208. All four hanger centres are half a stud past the raft, disconnected from the panel. A design that cannot host the supports should be rejected or supplied with valid reserved positions.

Small placement constraint with a possible layout decision for narrow margins. Check final footprints including the nuts against the raft and openings before emitting parts, and test this input plus a current wing and adjacent holes. The change should not silently reposition current supports.

#### 06:20:58 UTC
### BUILD-35 | Low | Strong evidence | Bug | A door already held open at startup never publishes its open state

`studio/build/Build/Walls.luau:317-344` builds the door parked open and adds its prompt, with no initial Open attribute. `studio/build/Build/DoorSwing.server.luau:94-115,145-172` starts with `isOpen = true`. Publishing Open and disabling its prompt happen only in `swing`. If HoldOpen is true before startup the script skips the initial closing, the change hook has no new event to receive, and the heartbeat immediately returns. The physical door remains open while its public Open is nil and the prompt is enabled but inert. On a club entrance this also suppresses the open-door spill in `studio/build/Build/MusicRooms.client.luau:147-159`. `studio/npc/LifeWalk.luau:94-106` can wait a full swing time unnecessarily for the same state.

Verified the startup branches and construction writes statically. This requires a pre-existing hold or another script holding before the door script initializes. The normal case of setting HoldOpen after startup calls swing and works. No Play timing or occurrence rate was observed. Initialize the open attribute and prompt state without a startup sound when preserving the parked pose. Small change with collision and audio dependencies. Test with the hold present before the script runs, then clear it and allow auto-close, and compare with normal unheld startup.

Progress — sampled both prop zones and the HWA and UMBRA builders. I rejected an absent Lever handler as a defect. `docs/DECISIONS.md:618,1146,1180` calls for the prompt and for the Lever to move as a visual hint, and the Carry path covers the latter. PlayKit’s temporary hold and Life’s holds share an attribute, but `studio/services/ServerStorage/DalbitPlayKit/PlayKitWalk.luau:25-27,169-186` explicitly reports lost holds, so that known interference is separate from the startup state above.

#### 06:22:39 UTC
### BUILD-36 | Low | Confirmed | Performance | Plan export and approach surveys build two unused SVG floors

`tools/rs/plan/src/main.rs:40-58,68-87` calls `floors()` for render, export and approaches. Export and approaches need the registry. Only render uses the SVG. `tools/rs/plan/src/build.rs:24-61,114-131` builds and retains both vectors of SVG strings while registering geometry. The drawing methods in `tools/rs/plan/src/svg.rs:222-270,295-340` still format coordinates, attributes and text and allocate strings for every drawn item, even when neither vector is read.

Scale from the unchanged paired Python floor functions at `plans/render_plan.py:3739-3762` with the same view settings — 1,138 main and 1,321 lower elements, 357,396 bytes of SVG text before separators, alongside 469 obstacles, 25 sectors and 334 targets. These are measured Python output sizes, not Rust allocations or timing. Unused formatting work scales with all drawn shapes per export or survey, including decorations without registration effects.

Consider a registry-only pass that suppresses lazy drawing output while preserving each registration and the section-line calculation. Moderate complexity because the functions interleave both jobs and a second copy of the geometry would risk drift. Benchmark CPU, allocated bytes and peak memory on the existing commands first. Require all registered fixtures, export and survey text to remain identical, with the render still byte-for-byte unchanged.

### BUILD-37 | Low | Confirmed | Bug | An opening beyond a wall extends the registered wall past its end

`tools/rs/plan/src/registry.rs:321-340` and `plans/render_plan.py:857-868` append the wall-end sentinel after sorting cuts and register each solid segment to its next opening start without bounding that start. If an opening remains at its previous position after a wall is shortened, the survey invents an obstruction. The builder’s subtraction at `studio/build/Build/Walls.luau:50-67,140-144` ignores a cut entirely past the wall. A register intended to mirror the build should likewise intersect the strip with its bounds, or reject the stale input.

I called the existing Python wall function with a main horizontal wall (1,5,10,6) and opening (13,14). The recorded solid was (1,5,13,6), three studs beyond the wall. I also observed all 23 current registrations, whose opening intervals were inside the supplied bounds. This is a changed-input failure. Low complexity to bound or validate opening coordinates before registration. Verify both axes and cuts wholly outside either end, straddling the end, and overlapping each other. Keep current registry output unchanged.

#### 06:24:39 UTC
Progress — cross-checked the review register against the owner inventory. All 340 paths have exactly one rank. Confirmed the Rust exporter names and all 578 non-target assignments in Plan.luau agree as sets. I am closing the HallGear and Palette traces and checking final citations. Correction to BUILD-13 — the declaration and implementation run through tools/rs/plan/src/checks/mod.rs:23-32. The all-lines check is tools/rs/plan/tests/checks.rs:28-37. The earlier endpoints extended beyond those files. No change to the conclusion.

#### 06:25:23 UTC
### BUILD-38 | Medium | Confirmed | Bug | The hall CDJ centre screens face sideways on both decks

**Booth construction.** Brief 61 item 118 (`docs/prompts/61-monetization.md:537-539`, `docs/detail-notes/61/cdj-booth.md:62,87,101`) calls for a jog centre display. In `studio/build/Build/HallGearLayout.luau:398-410,689-692`, each player makes JogCentre a disc with the GUI on `FACE_TOP`. In `studio/build/Build/HallGear.luau:33-36,50-58,73-82` that becomes `Enum.NormalId.Top` for both boxes and cylinders. The actual part is a Kit cylinder. Its local X is up after `CFrame.Angles(0, 0, math.pi / 2)` in `studio/build/Kit.luau:5134-5140`. See also the explicit face convention in `studio/build/Build/Furniture.luau:700`.

**Evidence.** Applying that rotation to local +Y yields (-1, 0, 0) in construction space and applying it to +X yields (0, 1, 0). The two GUI planes therefore stand vertically on the edge of a 0.02-stud-thick disc instead of covering its 0.62-stud-diameter reading surface (`studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau:40-41,106`). This happens every time PropZonesMain builds the booth (`studio/build/Build/PropZonesMain.luau:165`). OnFrame moves the whole assembly together. Confirmed the orientation by transform, with no claim about live rendering. The pure test checks piece geometry and GUI names at `studio/build/tests/hall_gear.luau:249-277` and passes without seeing the final face.

**Direction and regression.** Resolve the requested layout face relative to the shape's actual axes. Low complexity. Test the constructed normal against the jog axis on both players as well as the flat box and tilted screen, retaining the latter two orientations. Watch GUI rotation within the plane and rectangular backing corners on a circular part.

#### 06:26:08 UTC
### BUILD-39 | Medium | Strong evidence | Bug | The hall booth has no tracked client to draw the mix or move its controls

**Build and mix integration.** Item 118 in `docs/prompts/61-monetization.md:537-539` requires “screens mirror HallMix in 3-band colour, moving caps, idle screens show the house track”. Item 161.4's later panel changes leave the in-world design in place (`docs/prompts/61-monetization.md:845`). The live client contract is in `docs/detail-notes/61/cdj-booth.md:95-110,145-146`. Trigger by approaching the operating hall booth with either the house playlist or a user changing tempo or fader state. Build only creates a black Backing frame under each GUI (`studio/build/Build/HallGear.luau:50-67`) and places the caps once (`studio/build/Build/HallGearLayout.luau:425-442`). The expected reader is absent in this checkout. That leaves static props and blank displays even on correctly oriented parts. This finding is separate from BUILD-38, which would persist even with a reader.

**Verification.** Searched tracked studio sources for `HallGear`, `MixBooth`, `PlayerScreen`, `MixerDisplay`, `TopPlate`, `TempoCap`, `FaderCap`, `CrossCap` and related names defined at `studio/services/ReplicatedStorage/DalbitShared/KitHallGear.luau:108-165`. Checked differently named candidates. `studio/club/client/DjScreens.client.luau:282-289` uses `studio/club/client/DjScreenLevels.luau:80-89,113-119`, which requires parent “DjGear” or a stadium component. The parent here is HallGearPlayerA, HallGearPlayerB or HallGearMixer, without those component tags. `studio/player/client/HallPulse.client.luau:2-19` consumes the state for lighting, and `studio/player/client/HallPulseFixtures.luau:20-41` addresses cans, wash, panels and strips. The panel jog is a HUD control. No evidence of a live external writer was available offline.

**Direction and regression.** Give one streaming-aware client ownership of these named surfaces and local control poses. Moderate to high complexity because house track timing, replicated mix state and local DJ input have different sources. Compare active, idle, paused and streamed-out/in transitions, including unchanged input after reattachment. Retain separate venue ownership and avoid leaving frame callbacks active when the gear unloads.

#### 06:26:47 UTC
Progress — closed the last deep paths after tracing HallGear through both layouts and clients, and KitPalette from its typed forwarder to the mapped shared module. Corrected the reference in BUILD-39 to item 161.4, where the booth design is explicitly retained. The MixPanel jog is separate from those physical surfaces. Completed static checks of all first anchor ranges against current file lengths.

Additional check for BUILD-31 — enumerated CPU counts 1 through 24 in Python using the exact pool formulas, a common CPU count for both runtimes and zero inherited slots. For an eight-slot request the prefix can cover the whole Python pool while Rust still needs slots only at 3, 4 and 5 CPUs (2 of 3, 4 of 6 and 6 of 8 claimed). The 18-CPU explicit 33 request leaves 16 free after taking 32, all outside the Python range. `tools/rs/tablemeshes/src/cli.rs:100-119` accepts such a positive count and `tools/rs/mhold/src/caps.rs:62-76` caps it by the Rust pool. This is a schedule feasibility check, without running the pool, measuring real contention or assuming the two methods of detecting CPU count always return the same value.

#### 06:27:16 UTC
## Ownership and verification boundaries

The plan and its generated Luau data define positions, widths, openings and approach targets shared by construction and movement. The Rust exporters and checkers have their own geometry and comparison code, with fixtures for release parity. A passing current-plan comparison cannot exercise every rejection path in either language. The registry, survey, format fixtures and altered geometry checks above distinguish those cases.

`studio/build/Build/init.luau:509-530` assembles the root in order through systems, zones, sizzle, props and motion. OnFrame applies the building frame last, so targeted reconstruction must pay attention to construction space. `studio/build/BuildNames.luau:2-14` carries the names linking constructors, server templates and consumers. The documented transitional aliases in Kit are intentional. Sound owns placement and wiring, with the per-grill ObjectValue assigned in `studio/build/Build/init.luau:500-503`. MusicRooms applies room levels on the client. ClubAir, the rig, and music references interact at startup as described in BUILD-02. Door, seat and motion templates consume build attributes and subscribe to runtime signals. A build-time name or initial value is separate from the runtime owner and its lifecycle.

For palette ownership I traced `studio/build/Kit.luau:119` through `studio/build/KitPalette.luau:8-23` to `studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau:11-107`. The forwarder explicitly rejects missing shared folders and missing or mistyped modules. Kit freshness checks repeated evaluation and shared swatch identity. I found no second palette definition in the forwarder. The hall fixture lighting client has its own set of named targets, distinct from the deck surfaces.

Snapshot's sorted geometry, light and audio rows (`studio/build/Snapshot.luau:2-17`) normalize placement in the optional building frame and intentionally exclude identity from line comparisons. Matching counts or rows alone cannot establish correct GUI orientation, template source, runtime hookups or the entire object graph. The offline clearance, joint, ground hall and text checks each cover their own representation and acceptance rules. I did not infer a live build pass from these.

## Verdict and remaining gaps

Findings by severity, using the BUILD identifiers above.

- High — 31.
- Medium — 01, 02, 03, 05, 06, 07, 08, 10, 13, 18, 20, 23, 25, 26, 27, 29, 33, 38, 39.
- Low — 04, 09, 11, 12, 14, 15, 16, 17, 19, 21, 22, 24, 28, 30, 32, 34, 35, 36, 37.

Every owner path has exactly one register entry. All 116 requested deep traces and 223 sampled files meet their assigned depth. The PNG has a metadata-only check. Samples and source screening cannot establish line-by-line correctness. No Studio inspection, construction, Play, publication, external asset checks, full gate execution, Rust build, live lock contention test, or performance capture was performed. Rust findings use source traces and read-only data comparisons. No production frame times or incidence rates are claimed. The focused tests, successful checks and rejected leads are recorded alongside the relevant findings. No edits to project sources or tests.

#### 06:27:42 UTC
Final evidence check — replayed the BUILD-38 rotation directly with the sizes parsed from KitHallGear. The existing face has zero alignment with the disc axis and nominal extents 0.8 × 24.8 pixels at 40 pixels/stud. The axial face has alignment 1 and nominal extents 24.8 × 24.8. These are calculations before renderer rounding. A global remap of Top would also hit the planar deck plate (`studio/build/Build/HallGearLayout.luau:380`), so the correction must distinguish the part shape.

Verified the ranked index against all finding headings, the register against the original path list and the cited ranges against local file lengths, including comma-separated ranges. No missing paths or invalid endpoints found. The maximum recorded UTC progress interval through the verdict was 199 seconds. The prior context compaction occurred during citation and final constructor checks, with the next UTC entry inside the five-minute interval. No outside contacts or execution were involved in that transition.

#### 06:27:55 UTC
End UTC 2026-12-26 06:27:55. Elapsed 2705 seconds. Independent offline audit complete at the unchanged main revision. Only this report was written.
