# City and Seoul context audit

Reviewer city. Start 2026-12-26 05:42:08 UTC. Earliest finish 2026-12-26 06:27:08 UTC (+2700 seconds). Assigned context/Seoul on main 4437a1708.

## Review record and findings in discovery order

**05:43:19 UTC.** Confirmed main at `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78` with no tracked changes. Read the reviewer contracts, code-quality and construction rules, active audit order and `studio/Workspace.README.lua` §§1–4, 16–17, 20–21, 23–27 and 33 including subsections. I screened the contents of all 1,794 assigned files (52,582,580 bytes) by path using a read-only Perl scan for line counts, control flow and fallback markers, callbacks, cache names, unsafe blocks, non-strict headers, finite-number handling, imports, long files and format outliers. This is only mechanical coverage. `studio/context/` has 433 files including 17 tests and 15 files matching callback/descendant/loop patterns. I found no Rust unsafe block candidate in the scan. I am treating the Python Seoul scripts and historical tower descriptions as leads pending confirmation against active Rust generators, current data and consumers. Next I am tracing the shared graft / swap path and runtime templates, then the generators, tests and library contracts. No Studio or code changes.

### CITY-01 | Low | Confirmed | Reliability | Building graft silently ignores two hall screen properties

**05:44:29 UTC · Shared graft / Building.** `studio/build/Build/PropZonesMain.luau:164–166` calls `HallGear.build(f)`. In `studio/build/Build/HallGear.luau:50–66,81–83`, `screen` writes `backing.BorderSizePixel = 0` and `backing.BackgroundColor3 = Kit.Display.PlateSolid`. The graft's `studio/context/SeoulFingerprint.luau:236–239,301,449–463,528–551` covers Frame with only `fieldSet({ "Size", "Position", "BackgroundTransparency" })`. Frame is known, so neither omission reports a gap. `studio/build/Snapshot.luau:218–231` produces no line for a Frame.

**Trigger and consequence.** A kit and a live hall console differ only in backing color or border after a screen-only change, or after accidental live drift. A fresh build contains the expected backing. The graft hashes identical values, skips that unit and can still report equal (`studio/context/SeoulFingerprint.luau:776–786,884–898`, `studio/context/SeoulGraft.luau:437–445`). A data-only check of the selected fields reproduces the omission, with no assumption about the rendering engine. The hall props row is 493 objects in `studio/snapshots/building.sums:39`, within the 1,000-part Building unit. Other simultaneous changes can cause a replacement and mask this defect. I did not observe a live mismatch.

**Direction and regression.** Include the constructor-owned Frame properties in the fingerprint and exercise same-size sibling builds differing only by each property in the graft mock. Small, local change. Check other Frame users for newly detected differences.

**05:44:30 UTC.** Checked the patch and graft routing against `docs/ops/build.md:147–208,255–337`. Discarded two candidate gaps. The untracked SwapStamp is on the root above a patched Seoul section, and the two SurfaceAppearance constructors build separate replicated templates. The existing graft fixture checks stale live parents. I am checking the incoming side and the reference writes separately.

### CITY-02 | Medium | Confirmed | Bug | The district graft recipe targets the restaurant root under GUST

**05:45:16 UTC. Cross-slice with build and operations.** `docs/ops/build.md:255–263,271–284` correctly names `Kit.WorldRoots.District` in prose but instructs the operator to use `string.split(L.Floors[L.STREET].lobby, ".")[1]`, name the new District kit accordingly and pass `workspace[name]` to `SeoulGraft.plan`. On this revision `studio/build/Kit.luau:78–85,10923,11494–11500` selects `Kit.ARRIVAL.Gust`, `STREET = "G"` and the lobby `Dalbit.GroundHall.CoreG.LiftLobby`. The expression deterministically selects `Workspace.Dalbit` (Building and GroundHall). `studio/context/Build5o.luau:61–63,94–97,330–335` independently targets `DalbitDistrict` on a whole swap.

**Impact and verification.** I evaluated both current Kit branches and checked the plan consumer. Even if the author uses a fresh Folder and waits for the job to finish, the example compares the wrong two trees. The mandatory expected-path comparison should halt the turn. A same-named pair of Folder roots with no other differing root values could instead produce valid one-sided graft units for Building, GroundHall and district children (`studio/context/SeoulFingerprint.luau:776–814`, `studio/context/SeoulGraft.luau:223–234,295–315`). The graft does not know this is a district operation. I did not apply it or observe live damage.

**Direction and regression.** Use the same `Kit.WorldRoots.District` owner as `Build5o.swap` for the kit and live lookup in the recipe. Small documentation change. Verify the dry-run target under both Arrival values and retain the expected-list stop.

### CITY-03 | Medium | Confirmed | Reliability | A stale incoming graft unit passes preflight and can remove its live counterpart

**05:45:16 UTC. Shared graft.** `studio/context/SeoulGraft.luau:37–44` promises a refusal with no writes if a unit has left its parent. The captured `Unit` records only the live parent (81–91, 208–234), and `preflight` checks only `old ~= nil and old.Parent ~= unit.parent` (336–358). `studio/context/SeoulRewire.luau:339–347` checks holders of planned reference writes only. Neither checks incoming ownership. `docs/ops/build.md:215–243` retains the plan across separate Edit calls.

**Trigger and consequence.** In the tag-only fixture at `studio/context/tests/seoul_graft.luau:536–542`, remove the kit chunk from its parent between plan and apply, instead of the old live chunk the test removes. There are no references. A reparented kit unit is silently taken from its new owner. If that kit unit was destroyed, `forward` first moves the live chunk to the backup, then tries to parent the destroyed instance (`studio/context/SeoulGraft.luau:286–315,409–452`). The write failure is caught only after the missing live chunk, and the caller must handle recovery. The post-move comparison and backup aid detection and recovery but cannot prevent this partial apply. This is a static control-flow trace, with no live mutation.

**Direction and regression.** Record both units' expected parents and validate them before any move. Small change to plan / preflight. Cover a displaced incoming changed unit and a kit-only unit with zero writes, no backup and an unchanged live tree.

### CITY-04 | Medium | Strong evidence | Reliability | Build5o's fresh tree still uses cached shared modules

**05:45:52 UTC. Edit constructors, operations integration.** `studio/context/Build5o.luau:2–14,171–185` says “every module of the build is the one Rojo last synced”. `fresh()` clones only DalbitBuild and DalbitContext. `kit()` prints `"fresh clone "` by checking that the DalbitBuild folder sits beside the context outside the DataModel. The equivalent recipe at `docs/ops/build.md:208–212` omits the extra handling required at 150–156. The source path `studio/build/Kit.luau:119` → `studio/build/KitPalette.luau:8–24` still reaches `require(palette)` on the existing ReplicatedStorage instance. In addition `studio/context/SeoulBuild.luau:105–112` and `studio/context/ContextTaxi.luau:24` explicitly require service paths for VenueNames and StreetSoundNames even if the tree holds clones.

**Trigger and impact.** Require the kit, update a shared section or tag name during the same Edit session, then make the documented fresh tree. The direct dependencies retain their module identity. Under the Edit require caching documented at `docs/ops/build.md:150–156`, a supposedly fresh build can emit old values or old venue tags (`studio/context/SeoulShow.luau:83–97`) and compare equal against a stale live tree. The build procedure itself identifies a prior cached Palette value as an example of this mechanism. I confirmed the current require paths offline. I did not measure Edit behavior. A clean session or a caller that explicitly substitutes fresh dependencies limits exposure.

**Direction and regression.** Give the clone procedure and constructors one resolver for fresh shared dependencies, preserving normal service reads outside Edit. Moderate impact across Kit and scripts. Validate a second build with distinct live and cloned sentinels for both a forwarder and a direct dependency.

**05:45:53 UTC.** The cap check in `studio/context/tests/seoul_graft.luau:265–305` explicitly accepts oversized own-line and crossing units. I excluded a cap correctness allegation. `SwapMover` separately splits whole-root moves. Checked `SeoulRewire` restore order and holder freshness, `SeoulPatch` counts, `Build5o` cancellation semantics and the service dependency routes. Next review of rendered traffic, streamed signals, park lighting and mask invalidation.

```
D studio/context/Build5o.luau
D studio/context/BuildRoot.luau
D studio/context/SeoulBuild.luau
D studio/context/SeoulFingerprint.luau
D studio/context/SeoulGraft.luau
D studio/context/SeoulPatch.luau
D studio/context/SeoulRewire.luau
D studio/context/SeoulTree.luau
D studio/context/SwapMover.luau
S studio/context/tests/seoul_graft.luau
```

### CITY-05 | Medium | Confirmed | Performance | Stopped traffic still rebuilds and submits every part pose on every frame

**05:46:56 UTC. District traffic, client.** `studio/context/Traffic.luau:34–45,75–167,175–194` builds a PrimaryPart plus individually positioned pieces. `studio/context/CarMotion.client.luau:39–50,53–88,156–164` visits all streamed cars every RenderStepped, reconstructs `cfs[k] = frame * offs[k]` for every in-range part, overwrites the four spoke poses, and calls `workspace:BulkMoveTo(c.parts, cfs, BULK)` per visible vehicle. `studio/context/CarModel.luau:64–73,154–189` calls `place` whenever visible, even when `s` is identical, in which case position, heading and spoke phase are identical. Reused arrays and range culling do save work. The loop over every body part also conflicts with the one-root rule at `docs/ops/rules.md:242–247`.

**Verification and scale.** `luau studio/context/tests/carmodel.luau` gave 36 passed, 0 failed. I used read-only Luau queries over the actual CarModel and `studio/context/DistrictPlan.luau:5176–5417,5533–5660`. Counting constructors gives 37/38/41/40/39/67 parts for two-seater/pod/sedan/robotaxi/van/bus respectively, 1,623 for 40 cars. With a stationary camera at plan (68, −200), five studs over the road, I sampled t = 0 through 1,439 in one-second increments and compared each visible car's `pose` arc length at t and t − 1/60. Of 37,058 visible-car samples, 22,629 repeated their pose, representing 935,055 of 1,528,478 part submissions (61.2%). At t = 60 alone all 28 in range repeated, 1,149 parts. These are modeled operations from source and sampled data, not measured CPU or FPS or an estimate across all player viewpoints.

**Direction and regression.** Skip stationary repeats while retaining placement before reveal and sound wiring. Move the fixed body as one assembly with relative wheel motion. Small for deduplication, moderate for geometry and anchoring. Compare place-call counts over the same schedule, including stops, first reveal, movement and re-entry. Preserve client-only motion, spoke phase, PrimaryPart audio and hidden-car muting.

### CITY-06 | Low | Confirmed | Bug | The park glow overwrites the ceiling's daytime black seam overlays

**05:48:36 UTC. SKY GATE painting.** `tools/rs/seoul-facades/src/game/ceiling.rs:12–16,72–78,116–130` and `studio/build/Kit.luau:12812–12816` specify a translucent black strip to darken whichever tile it crosses, `rgb(0, 0, 0), Transparency = 1 - Kit.SkyArt.Seam`. The in-game glow template claims to restore built colors. `studio/context/SkyCeilingGlow.client.luau:242–257` instead computes `c.Seam = mix(paper, BLACK, ART.Seam)` for DAY too. At wake zero `stepRoles` uses that color (348–365), and `stepQueue` writes `part.Color = target[role]` (380–387) without changing transparency. This fires on initial tag discovery (297–323,472–477) and settling at dawn.

**Verification.** Requiring `studio/context/SeoulPlanTowers.luau` in the Luau CLI and joining PartTags → PartNames → Parts → Strings and Lights gave 5,804 tagged parts, including nine spill carriers and 46 seams with the TowerCeilingSeam finish. The page supplies the script (`studio/context/SeoulPlanTowers18.luau:4269–4271,4399,4429,4466`, `studio/context/SeoulRows.luau:468–482`). With `Kit.luau:12564,12597` the daytime target is about (202,205,207), still at 9% opacity. Dark ink then gets a pale overlay, and the overlay on Paper darkens far less than intended. This is a property-level result, not a visual measurement.

**Direction and regression.** Preserve the built daytime overlay as the daytime target and retain brief 67's night glow. Check first-day, wake and dawn colors and transparencies against the generated coating's contract. Local change with a ramp-transition risk.

**05:48:36 UTC.** Direct Luau checks passed for `studio/context/tests/build_progress.luau` (ALL PASS), `jeongjaroute.luau` (9), `skyceilingqueue.luau` (4), `skymaskdriver.luau` (12), `skymaskplan.luau` (18) and `skymaskraster.luau` (11). Loaded the real 26 tower pages through their joiner (2,737 elements, 95,567 part rows, 380 light rows and one script row). A first exploration assumed a nested Rows table and reported nil after printing the top-level keys. All follow-ups use the actual top-level arrays. Rejected an allegation that SKY GATE's glow dims GUST lights, as their model ancestors differ. Looking at mask change detection, geometry identity, page integrity and player-facing consumers next.

```
D studio/context/CarMotion.client.luau
D studio/context/CarModel.luau
D studio/context/Traffic.luau
D studio/context/TaxiMotion.client.luau
D studio/context/StreetSound.client.luau
D studio/context/SkyCeilingGlow.client.luau
D studio/context/SkyCeilingQueue.luau
S studio/context/SeoulShow.luau
S studio/context/tests/carmodel.luau
S studio/context/tests/build_progress.luau
S studio/context/tests/jeongjaroute.luau
S studio/context/tests/skyceilingqueue.luau
S studio/context/tests/skymaskdriver.luau
S studio/context/tests/skymaskplan.luau
S studio/context/tests/skymaskraster.luau
S tools/rs/seoul-facades/src/game/ceiling.rs
S tools/rs/seoul-facades/src/run/park_hooks.rs
```

### CITY-07 | Medium | Confirmed | Reliability | Changed CSG cutouts can reuse the old rain shadow even after a deep check

**05:50:51 UTC. Weather mask generation.** `studio/context/SkyMaskWalk.luau:217–253` classifies a queryable, anchored visible union as Ray, but `meshSalt` reduces it to its class, an empty mesh ID and its collision fidelity. `studio/context/SkyMaskDriver.luau:261–291,352–389` adds only the frame, size, kind and glazing bit to that salt, then compares `pa.count == pb.count and pa.sum == pb.sum` by root and tile. A new swap stamp causes a walk, yet the same grid and settings retain the old sums for comparison (`studio/context/SkyMask.luau:672–710`). Only dirty tiles cast rays (783–807). The deep check uses the same sums (909–940).

**Trigger and evidence.** Replace an otherwise unchanged exposed horizontal ring with a wider hole crossing a cell center. Hold its position, outside dimensions and collision fidelity fixed. When the two collision shapes differ at that cell, a full cast will see through where the old one did not. All inputs to the incremental comparison are identical, so it can return zero stale tiles and the old roof height. `studio/context/SeoulRows.luau:167–175,193–195` constructs just such separate outer-cylinder and bore dimensions, with 137 RingBores rows in today's tower plan. This establishes the input path, not that any specific live deck is open underneath. `studio/context/SeoulFingerprint.luau:39–42,781–784` already accounts for opaque union interiors on graft. The fake-disc rays in `studio/context/tests/skymaskdriver.luau:8–9` do not exercise changing an interior independent of the box.

**Direction and regression.** Carry a stable authored CSG input digest where available. Otherwise conservatively invalidate union tiles in rewalked roots and qualify the deep check for opaque geometry. Moderate, with a tradeoff in recast time. Compare incremental versus full with a fixed bounding box and two collision apertures, including a grid point in the difference.

**05:50:51 UTC.** Confirmed `SkyMask.walkChanged` rewalks the remaining roots on changed settings, ruling out the suspected stale glazing-rule path. Traced the mask readback and `studio/sky/client/SkyMaskLive.luau` into separate sparse glass buckets. Next checks cover bucket loss, changed roots and row validation.


### CITY-08 | Low | Confirmed | Reliability | Losing a wet-glass page silently survives both checks and a rebuild

**05:51:07 UTC. Weather data handoff.** `studio/context/SkyMask.luau:852–857` knows the generated number of glass pages but writes the Header first. `studio/context/SkyMaskPlan.luau:299–314` only writes `TileModules`. `SkyMask.liveFingerprint` checks Tiles1…N (249–269), while `entries` and `readLive` (285–303,318–349) read whatever Glass pages remain. Their sparse bucket map is valid even after a whole page is lost. There is no independent check of those output pages at 909–940.

**Reproduction by control flow.** Given an intact generated mask with one Glass1 page, lose that module while retaining its Header, Sums and Tiles. The fingerprint and world sums still match. With no dirty tiles, `studio/context/SkyMaskDriver.luau:644–703` clones the now-empty map, updates no regions, then `SkyMask.luau:829,855` writes that empty output back. `studio/sky/client/SkyMaskLive.luau:154–177,194–205` can be ready with zero matching glass faces. Windows lose their rain effect with no stale warning, even on an otherwise successful rebuild. This requires partial data loss, not an ordinary clean build.

**Direction and regression.** Store the glass module count (zero valid) and verify each expected page on freshness checks and readback, treating missing pages as a rebuild requirement. Small, with existing header compatibility to address. Check missing first/interior/last glass pages and a legitimate glass-free mask.


**05:52:41 UTC. Correction to CITY-07.** A follow-up join of all 137 current ring rows to their flags found `ds` on every row. `studio/context/SeoulRows.luau:176–179` sets those decorative unions to Box, so the current Towers rings do **not** exhibit bore-sensitive collision. The regression is specifically for non-Box, shape-sensitive unions. The construction path supports those (no `d`), and bare CSG cuts are used elsewhere, e.g. `studio/build/Build/Furniture.luau:672–675`. Existing player-visible incidence is unverified. I assess the priority as Low after that narrowing.

### CITY-09 | Medium | Confirmed | Quality | Active tower pages direct future editors to a retired writer that can replace other sections

**05:52:41 UTC. Generator ownership.** All 27 `studio/context/SeoulPlanTowers*.luau` files name the Python script. The joiner at `studio/context/SeoulPlanTowers.luau:2–6` directs maintainers to “change seoul_plan.py or its section script” and rerun. This comes from the active Rust emitter `tools/rs/seoul-core/src/assemble/headers.rs:1–2,14–17,92,129`, so regenerating reproduces it. The current writer is `tools/rs/seoul-facades/src/bin/towers.rs:5–20` and the Python freeze is explicit at `docs/ops/rules.md:405–411,418–427`.

**Risk and verification.** Following the generated instructions outside a hold invokes `studio/context/seoul_plan.py:166–175,799–832,848–860`. It generates all six sections and writes every returned path unless `--check` was supplied, even when a check sets `ok` false. That can overwrite Rust output with a different, frozen generator's rows. No generator was run. This is more than outdated attribution because it names an unsafe way to edit active output.

**Direction and regression.** Route the active Rust emitter's guidance by section to its current owner, or point to a single maintained ownership table. Test that converted sections direct edits to their actual writer. Small at the source, broad generated-header churn. Keep parity requirements for untouched legacy sections distinct.


### CITY-10 | Low | Confirmed | Performance | Towers rebuilds the entire element index for every anchor

**05:53:28 UTC. Generated plan load in Edit.** `studio/context/SeoulBuild.luau:95` loads the plan. `studio/context/SeoulPlanTowers.luau:420–442,478–485,527–551` constructs `{ page = p, row = row }` per element in `homes()` on each `anchor` call, and again for each linked list on each page. The source is `tools/rs/luaupage/src/rejoin.rs:125–147,185`. All pages are immutable for this join.

**Verification and scale.** I counted 224 anchor calls (225 matches including the declaration), then queried the 26 page modules through Luau. They hold 2,737 elements and 23 linked lists across the pages with 2,582 links. That means 247 index builds and 676,039 per-element table allocations where 2,737 suffice. This is linear in element count times anchor count plus linked lists. A single first require after preloading those pages took 0.106 s for the entire join in the offline CLI, including row copies. That number is neither an isolated index cost nor a Studio timing. This recurs per fresh module tree, not per frame.

**Direction and measurement.** Keep one local index for the join, including anchor resolution. Small emitter change, with fixture and generated-byte implications. Compare output row references, whole-join time and peak heap on warm pages in fresh module trees. Release the index after module evaluation.

**05:53:28 UTC.** Required all six section plans in the offline Luau CLI. Models / parts were Site 19 / 7,338, Stadium 136 / 17,932, Production 626 / 11,609, Towers 2,771 / 95,567, Below 262 / 23,757 and Roof 67 / 52,732. Checked the optional model tail. All 54 full-length rows have zero at column 11, and the facades writer explicitly leaves LOD unset, so ignoring that field is not dropping a live setting. The weather raster's tile range uses full extents independently of cell-center coverage, ruling out an inferred tiny-pane omission. Tracing row validation, integration and generator ownership next.

```
D studio/context/SkyMask.luau
D studio/context/SkyMaskDriver.luau
D studio/context/SkyMaskWalk.luau
S studio/context/SkyMaskPlan.luau
S studio/context/SkyMaskRaster.luau
D studio/context/SeoulPlanTowers.luau
S studio/context/SeoulPlan.luau
S studio/context/SeoulPlanSite.luau
S studio/context/SeoulPlanStadium.luau
S studio/context/SeoulPlanProduction.luau
S studio/context/SeoulPlanBelow.luau
S studio/context/SeoulPlanRoof.luau
S studio/context/SeoulPlanTowers18.luau
S studio/context/seoul_plan.py
S studio/context/seoul_plan_luau.py
S tools/rs/seoul-core/src/assemble/headers.rs
S tools/rs/seoul-facades/src/game/elements/models.rs
S tools/rs/seoul-facades/src/game/elements/kind.rs
S tools/rs/seoul-facades/src/game/skycar/parts.rs
S tools/rs/seoul-facades/src/page/element.rs
```


### CITY-11 | Medium | Confirmed | Performance | Three tower leaf models exceed the published chunk size and graft whole

**05:54:56 UTC. Facades and shared graft.** `studio/context/SeoulPlan.luau:19` and `tools/rs/seoul-facades/src/page/extras.rs:75–76,226` specify 1,000 parts per chunk. `docs/detail-notes/seoul/rows.md:19–20` calls a model a chunk. The Rust emitter at `tools/rs/seoul-facades/src/page/element.rs:80–96,109–117` assigns ordinary element rows to `models.element` without partitioning by that cap. `studio/context/SeoulRows.luau:120–141,183–205` builds these as single models.

**Scale and execution.** I grouped actual Parts by column 14 and checked Models column 2 for submodels. The largest direct counts in the other five sections were 835–1,000. Towers has three Atomic leaf models exceeding even the whole-swap allowance of 1,100. GUST `detail-16-5-0` has 2,267 parts and SKY GATE `park-6-0-0` / `park-6-1-0` have 1,813 / 1,159, respectively (`studio/context/SeoulPlanTowers3.luau:4833–4834`, `studio/context/SeoulPlanTowers24.luau:4397–4400`, joined Models 177, 2435, 2436). None has a nested model. Their part centers span up to 269 studs on one axis. `studio/context/SeoulFingerprint.luau:711–716,777–784` cannot descend into these leaves. A single property change that takes the graft route moves the entire leaf out and in before each corresponding yield (`studio/context/SeoulGraft.luau:286–315`). This is up to 4,534 part moves for one changed part. `SwapMover` can split a whole-root swap, but does not govern the default graft. The same objects stream as a large atomic unit when players approach. This is a count, not a measured frame stall or memory cost.

**Direction and measurement.** Bound spatially independent detail models at emission or give grafts a bounded transfer path where model identity must survive. Moderate. Preserve hooks, streamed functional groups, metadata and links. Measure the largest unit and maximum write duration on a one-detail edit, and check approach streaming separately.


### CITY-12 | Low | Confirmed | Reliability | The row validator accepts holes and drops the rest of a list

**05:55:20 UTC. Section ingestion.** `studio/context/SeoulRowsRead.luau:2–5,412–429,935–951` promises validation of every row before construction. Both `rowsOf` and `stringsOf` use `ipairs`, which ends at the first missing position, with no density check. `studio/context/SeoulRows.luau:6–14,512–530` accepts generated or in-memory tables and builds the shortened lists. An unrelated later reference can fail and expose the problem, but an unreferenced tail silently disappears.

**Reproduction.** In the Luau CLI I passed the real `SeoulPlanSite` strings, the PlazaSlabs1 model row at keys 1 and 3, and the first Parts row only at key 2 to `SeoulRowsRead.read`. It returned one model and zero parts without an error. The same input shape could be produced by clearing a row during table composition. No claim that the checked-in pages contain holes.

**Direction and regression.** Check positive dense integer keys on lists before decoding, including Strings. Report the first missing index and list key. Small, with an extra linear pass to account for on the longest lists. Check leading and interior holes, non-array keys and valid empty optional lists.

**05:55:20 UTC.** Read all joined Parts sizes and model ancestry across the six plans. No direct sizes below 0.001 or above 2,048 studs, no parts assigned to model zero. Distinguished large aggregating roots from the three actual oversized leaf models in CITY-11. Reviewed the two simple constructor delegates and the model, flags, tag, reference and script validation paths. Next tracing cross-section data and active Rust CLI/cache paths.

```
D studio/context/SeoulRows.luau
D studio/context/SeoulRowsRead.luau
D studio/context/SeoulTowers.luau
D studio/context/SeoulRoof.luau
D studio/context/SeoulBelow.luau
S studio/context/SeoulNames.luau
S studio/context/SeoulParts.luau
S studio/context/SeoulTowersFacade.luau
S studio/context/SeoulPlanTowers3.luau
S studio/context/SeoulPlanTowers24.luau
S tools/rs/seoul-facades/src/page/extras.rs
```


### CITY-13 | Medium | Confirmed | Performance | Every towers check rewrites all cached elements and rescans the full directory per write

**05:56:11 UTC. Active Rust CLI.** `tools/rs/seoul-facades/src/bin/towers.rs:126–137` uses `Cache::open_shared` and unconditionally sets `checks: true`, including with `--element`. In `tools/rs/seoul-facades/src/run.rs:243–245,284–293,324–355,431–448,465–471`, that makes every tower a cache miss. The reasons for fresh geometry are real, as the checks need parts and a map report. However, every element and index is serialized, put and decoded again even if every input and output is identical. `run/entries.rs:143–147` calls `cache.put`. `tools/rs/cache/src/store.rs:75–102,133–149,180–198,211–220,277–289,360–364` opens the flat layout, scans the entire tool directory, and replaces an identical fingerprint's file by a synced write and rename.

**Scale and evidence.** The current pages' 2,737 Elements plus the three tower indexes imply 2,740 puts per successful full generation, hence 7,507,600 directory entries visited with those 2,740 files already present and no others or concurrency. Starting empty, the modeled count is 3,752,430. Quadratic directory work precedes any benefit from the shared cache. These are operation counts, not elapsed-time measurements. The cold/warm parity test verifies reuse with `checks: false` (`tools/rs/seoul-facades/tests/run_pages.rs:124–139,169–185`), unlike the CLI.

**Direction and measurement.** Use the established per-item layout for this store and avoid rewriting verified identical payloads. For reuse of the actual stage, cache the facts needed by the checks under complete input fingerprints. Preserve every blocking check. Small for the layout change, larger for checked data and invalidation. Measure two real CLI checks on identical inputs, tracking puts, directory visits, total wall time and verdict/byte identity, then change just one tower. Account for a cold cache on layout migration.


### CITY-14 | Medium | Confirmed | Reliability | A failed Below write can leave its own next input half updated

**05:57:09 UTC. Below service-lift publisher.** `tools/rs/seoul-below/src/bin/below_shaft.rs:106–121` appends `facts/below_heads.json` after the page files and loops over them using `read_to_string(&path).unwrap_or_default()` followed by unguarded per-file `std::fs::write`. It treats all read errors as missing data and publishes earlier files before checking the next destination. The CLI reports failure on a write error but does not restore earlier successful writes.

**Trigger and evidence.** A lift move changes a section table, Parts pages and the heads fact. A late I/O failure, for example a read-only facts destination, occurs after new pages have landed. The next run consumes those very pages (`tools/rs/seoul-below/src/node.rs:1–8,125–136`), while Towers reads the old heads (`tools/rs/seoul-facades/src/game/ground/places.rs:7,59,244`). A failed page write can additionally truncate a page required to retry. This is a control-flow result, with no simulated filesystem damage. Towers and Site already use `tools/rs/seoul-core/src/publish.rs:52–97` to stage a set and roll back an I/O failure.

**Direction and regression.** Distinguish NotFound from unreadable data, collect changed outputs first and use shared publication for pages plus facts together. Small, dependent on sibling temporary files and backup support. Exercise a late fact failure and failure midway through a multi-page move, asserting original bytes remain available for rerun.


### CITY-15 | Medium | Confirmed | Bug | The replacement lift checks its basement lobby and passage but never its shaft against basement blockers

**05:58:26 UTC. Below placement.** `tools/rs/seoul-below/src/rule.rs:440–449,497–503,531–545` routes the replacement search through `Hall::fails` on the street-level heads and `lift_fit` on the B1 blockers. `tools/rs/seoul-below/src/keep.rs:218–236,248–266` includes other L1 rooms, corridors and shafts. `tools/rs/seoul-below/src/fit.rs:304–331,343–378` constructs `shaft` and adds it to the exclusions for the new passage. It checks the lobby and candidate passages against other blockers, then returns the shaft itself unchecked. The write path in `tools/rs/seoul-below/src/node.rs:157–176` accepts that fit.

**Counterexample.** Use the existing GUST R2 case (`tools/rs/seoul-below/tests/place.rs:227–279`), reserving a small distinct B1 blocker wholly inside the preferred replacement shaft footprint. Its selected center is (1474.232, 66.432), the 20 by 15 shaft in `studio/context/SeoulPlanBelow.luau:4048–4049`. A centered 2 by 2 blocker is clear of the 12-deep lobby ending at x 1464.232 and the eight-wide passage centered at y 53.765 (same file 461–475,2545–2559, verified through the joined Luau table). It affects neither the street hall nor those two checks. R2 can still select that candidate and build through the blocker. This demonstrates an omitted predicate, not an existing intersection in the checked-in map.

**Direction and regression.** Reject candidate shafts failing the existing `geo::clear` check against relevant B1 blockers before scoring or accepting the fit. Small. Keep the lift's own records excluded. Extend the R2 case with the shaft-only obstruction and retain the no-change rerun check.

**05:58:26 UTC.** Reviewed the current Towers, Site and Below publishers, element-index and cold/warm checks, cross-owned heads fact, and lift placement. Ruled out a cached blocking-check bypass in Towers because the CLI forces fresh checks. Site and Towers both stage committed outputs. A first corridor query used keyed coordinates, then the correct tuple form confirmed the GUST rows. Continuing through graph cache behavior, geometry kernels and the remaining constructors.

```
D tools/rs/seoul-facades/src/bin/towers.rs
D tools/rs/seoul-facades/src/run.rs
D tools/rs/seoul-facades/src/run/entries.rs
D tools/rs/seoul-facades/src/page/files.rs
D tools/rs/seoul-facades/src/page/expected.rs
S tools/rs/seoul-facades/src/page.rs
S tools/rs/seoul-facades/src/page/show_plan.rs
S tools/rs/seoul-facades/src/run/checks.rs
S tools/rs/seoul-facades/src/game/ground/places.rs
S tools/rs/seoul-facades/tests/run_pages.rs
S tools/rs/seoul-facades/facts/towers.json
D tools/rs/seoul-core/src/publish.rs
D tools/rs/seoul-below/src/bin/below_shaft.rs
D tools/rs/seoul-below/src/node.rs
D tools/rs/seoul-below/src/rule.rs
D tools/rs/seoul-below/src/fit.rs
S tools/rs/seoul-below/src/geo.rs
S tools/rs/seoul-below/src/keep.rs
S tools/rs/seoul-below/src/doors.rs
S tools/rs/seoul-below/src/fact.rs
S tools/rs/seoul-below/src/pages.rs
S tools/rs/seoul-below/tests/place.rs
S tools/rs/seoul-below/facts/below_heads.json
S tools/rs/seoul-site/src/section/entry.rs
S tools/rs/seoul-site/src/section/page.rs
S studio/context/seoul_below_slots.py
```


### CITY-16 | Low | Confirmed | Reliability | A point with a NaN coordinate can produce a valid-looking bounds box

**05:59:47 UTC. Geometry library.** `tools/rs/geom/src/aabb.rs:25–33` promises an error if any input to `Aabb3::from_points` is nonfinite, but validates only the folded extrema. `tools/rs/geom/src/vec.rs:160–175` uses component-wise floating-point min and max, both of which ignore one NaN when paired with a number. Given (0,0,0) and (NaN,10,1), the extrema become (0,0,0) and (0,10,1). The finite and order checks at `aabb.rs:14–23` then pass.

**Impact and regression.** Invalid geometry can become a plausible narrow exclusion box instead of a diagnostic. Callers include `tools/rs/seoul-facades/src/game/strips.rs:293–300,326–329` and `tools/rs/seoul-core/src/rows/geometry.rs:106–115`. Normal generated lattice rows are finite. I did not observe malformed shipped geometry. Check each vector's existing `is_finite` during reduction. Local change, still linear. Extend `tools/rs/geom/tests/vec_aabb.rs:58–63` beyond empty/finite lists to mixed valid and NaN points in either order.


### CITY-17 | Medium | Confirmed | Performance | Graph copies source bytes for every dependency edge before it knows whether a job will run

**06:01:08 UTC. Graph and Site.** `tools/rs/graph/src/codec.rs:9–22` owns source bytes in a Vec. For each ready reader, `tools/rs/graph/src/exec/state.rs:115–149` shares existing node outputs via `Arc::clone`, but reconstructs `Arc::from(source.value.as_bytes())` from a borrowed slice per source. This allocates and copies even on a cache hit, before the lookup returns and discards those values. `tools/rs/graph/src/exec/mod.rs:90–127` eagerly fills an unbounded job queue, so ready readers can retain multiple copies simultaneously.

**Concrete path and scale.** Earlier layers become sources in `tools/rs/seoul-core/src/node.rs:71–77`. `tools/rs/seoul-site/src/section/sources.rs:108–112` first copies the output with `out.bytes.to_vec()`. The five Form::W checks at `tools/rs/seoul-site/src/checks.rs:86,89,104–105,129` each read every placer (`checks/plan.rs:15–23,40–47,61–64`), as do selected route checks. Thus for a layer with B bytes of combined placer output there are at least 5B additional source-copy bytes per Site check build from the W nodes alone, before their own decoding. The committed Site plan has 7,338 part rows. The pre-compaction serialized byte count and peak memory were not measured. Site currently takes the cold path (`section/entry.rs:66–68`), so this cost is independent of delivery cache policy.

**Direction and measurement.** Store a shared immutable source buffer once per graph and clone the handle for readers. Delay preparing values until a miss where practical. Moderate ownership/API work. Measure allocation bytes and peak memory on the real Site check layer and on warm high-fanout graphs, comparing outcome bytes and errors.

**06:01:08 UTC.** Examined graph scheduling, cache state, spatial overflow and Site source propagation, including the baseline cold delivery requirement in brief 62. Rejected a duplicate-candidate allegation in Site checks as `checks/plan.rs:52` removes the element from its own read list. Confirmed the executor deduplicates dependency counts, guards zero slots, and catches ordinary panics in the build function. Continuing through site checks, kernel and runtime-integration edge cases.

```
D tools/rs/graph/src/exec/mod.rs
D tools/rs/graph/src/exec/state.rs
D tools/rs/graph/src/exec/worker.rs
S tools/rs/graph/src/lib.rs
S tools/rs/graph/src/node.rs
S tools/rs/graph/src/key.rs
S tools/rs/graph/src/codec.rs
S tools/rs/graph/src/tiles.rs
S tools/rs/graph/tests/failures.rs
S tools/rs/graph/tests/run.rs
D tools/rs/spatial/src/lib.rs
D tools/rs/geom/src/aabb.rs
S tools/rs/geom/src/vec.rs
S tools/rs/geom/src/solid/block.rs
S tools/rs/geom/src/sat.rs
S tools/rs/geom/src/prepared/mod.rs
S tools/rs/geom/tests/vec_aabb.rs
S tools/rs/poly/src/boxes.rs
S tools/rs/seoul-facades/src/game/strips.rs
S tools/rs/seoul-core/src/rows/geometry.rs
S tools/rs/seoul-core/src/node.rs
D tools/rs/seoul-site/src/section.rs
D tools/rs/seoul-site/src/section/tiles.rs
D tools/rs/seoul-site/src/checks/plan.rs
S tools/rs/seoul-site/src/checks.rs
S tools/rs/seoul-site/src/checks/run.rs
S tools/rs/seoul-site/src/section/plans.rs
S tools/rs/seoul-site/src/section/sources.rs
S tools/rs/seoul-site/src/bin/site_plan.rs
S tools/rs/seoul-site/tests/section.rs
S tools/rs/seoul-site/tests/support/site_run.rs
```


### CITY-18 | Medium | Confirmed | Reliability | A district build can report done after dropping all buildings or traffic

**06:02:36 UTC. District construction.** The served mapping `default.project.json:25–26` includes the complete context tree. `studio/context/Build5o.luau:17,198–200` describes the district with Shophouse, Shops, Traffic and DistrictSound. `studio/Workspace.README.lua:5991–5996,6069–6076` includes the ground-floor buildings and 40 cars. Yet `studio/context/District.luau:298–309,339–362` treats all three production modules as optional, swallowing any require error after a warning and silently ignoring an absent module. `studio/context/DistrictSound.luau:169–188` only warns if Traffic is gone.

**Reproduction by control flow.** A broken nested require while loading Shophouse yields nil for Shophouse. Ground and furniture still build, no shophouses, shops or hall are made, and `Build5o.spawn` marks the pcall successful and the job done (260–264). `Build5o.swap` (352–379) checks location and backup, not required outputs. This can waste a trial and make a partial root appear eligible for release. Expected-diff review should still catch unexpected removals. The district harness deliberately omits these modules (`studio/context/tests/district.luau:374–375,399–400`), explaining why a ground-only run can pass.

**Direction and regression.** Make omitted modules an explicit partial-build option for the ground harness and require them in the full build. Small constructor/API change. Exercise a missing module, an existing module throwing at require time and the deliberate ground-only path. Check that incomplete full builds report failed before a swap.


### CITY-19 | Medium | Strong evidence | Reliability | Retrying a district job can discard the other job's pending shop models

**06:02:59 UTC. Build job ownership.** `studio/context/Build5o.luau:26–37,198–200,234–265` explicitly lets a superseded district build finish in parallel and says each folder remains valid. The district gets only the progress callback. Reusing the same loaded Build5o tree for a timeout retry also reuses `studio/context/ShophouseState.luau:29–36`, a module singleton. `studio/context/Shophouse.luau:43,61–80,133–155` resets that singleton per call, accumulates unparented shops and flushes the pending list at the end. `studio/context/ShophouseShells.luau:100–102,135–146` shares the same list.

**Interleaving.** Job A puts an enterable shop in `state.pending`, then yields at a later block flush (`studio/build/Kit.luau:6663–6670`). Job B reaches `ShophouseState.reset()` before A's final drain. A's earlier pending entry is now unreachable there. Both builders also update `state.made`, so chunk boundaries can change in the newer job. The actual plan contains seven such shops (`studio/context/DistrictPlan.luau:2275–2331`). This concerns retries on one module tree. Independent fresh clones have separate state. The superseded job is normally discarded, reducing the impact. I did not execute overlapping builds in Studio.

**Direction and regression.** Move the mutable state into the invocation or serialize just the shared phase, including error cleanup. Moderate across the helper callers. Interleave two builds on distinct folders with a yield between enqueue and flush and compare each tree and the newest job's counts to a clean run.


### CITY-20 | Low | Confirmed | Bug | The tea attendant's two authored pavilion facings are lost before movement

**06:04:04 UTC. SKY GATE park and NPC route.** `studio/context/JeongjaRoute.luau:9–19,49–78` states how the body should face on each leg in both directions. The Rust page writer emits those vectors (`tools/rs/seoul-facades/src/page/park_plan.rs:402–413`). `JeongjaRoute.path` (122–150) returns only coordinates and hop flags. In particular the reverse loop ignores the third result of `leg`. `studio/services/ServerScriptService/DalbitBars/Bars.server.luau:436–446` transforms only positions and hands those two results to the NPC. `studio/npc/LifeWalk.luau:584–607` sets `turn` exclusively from travel direction and uses it for both the step and landing.

**Verification.** Requiring the real 20-point `studio/context/SkyGateParkPlan.luau` in Luau and comparing normalized point differences with the supplied faces (lines 306–336) gives a 68.75° deviation on the inward maru entry and 88.79° on the tea-table step. These are direction calculations, not a visual observation. `studio/context/tests/jeongjaroute.luau:84–90,133–140` checks faces in the decoded route and individual legs but the path tests at 152–189 check points and flags only.

**Direction and regression.** Preserve optional facing vectors through the path and FoodBus contract, transform directions through the park frame and use them on scripted steps when present. Moderate across Bars and NPC callers. Exercise both directions with the real page and ensure unmarked steps retain travel-facing behavior.

**06:04:04 UTC.** Exercised actual district and park data, including all seven shop specifications and the park's 20-point path, and traced the service handoff to NPC motion. The initial no-reset concern for `ShophouseState.services` does not change a normal full rerun because 4 × 5 coffers × 2 services is divisible by the four kinds. Site has 410 decorative piece records across seven named kinds. Next checking skyline, taxi, sound and the remaining build integrations.

```
D studio/context/District.luau
D studio/context/Shophouse.luau
D studio/context/ShophouseState.luau
D studio/context/JeongjaRoute.luau
D studio/context/SeoulSite.luau
D studio/context/CityScreens.luau
S studio/context/DistrictPlan.luau
S studio/context/DistrictSound.luau
S studio/context/ShophouseHall.luau
S studio/context/ShophouseParts.luau
S studio/context/ShophouseShells.luau
S studio/context/ShophouseUpper.luau
S studio/context/tests/district.luau
S studio/context/SkyGateParkPlan.luau
S tools/rs/seoul-facades/src/page/park_plan.rs
```


**06:07:07 UTC.** Traced the context tower split and taxi transforms, the park sound carriers and the Seoul run-to-part join. `ContextOwnTower.luau:101–104` actually builds JunctionMid. The direction of the backing plane follows Kit's negative world Z. The version in the shared show plan matches the server plan (4ba9a42047eb). Read-only CLI joins found 30 / 40 / 221 named runs associated with 246 / 1,736 / 4,738 tagged parts in Production, Stadium and Towers. All joined samples had a matching client domain and valid index. No repeated object/key pair found in the six plans' attribute/tag rows. Next investigating stadium audio and remaining geometry and Rust consumers. Automatic context compactions around 05:49–05:50 and 06:06–06:07 compressed working history. No voluntary wait or suspension.

```
S studio/context/Context.luau
S studio/context/ContextTower.luau
S studio/context/ContextGeom.luau
S studio/context/ContextOwnTower.luau
S studio/context/ContextTaxi.luau
S studio/context/SkyGateParkSound.luau
S tools/rs/seoul-facades/src/game/show.rs
S tools/rs/seoul-facades/src/game/show/runs.rs
```

### CITY-21 | Medium | Confirmed | Performance | A failed numerical track still runs every remaining track before reporting it

**06:07:58 UTC. Show preparation.** `tools/rs/numerics/src/compiler.rs:142–160` returns an error for a failed Luau process or record. In `tools/rs/numerics/src/generate.rs:76–81,153–186`, `run_process` puts that error inside `Run.records`, then the job wraps the entire run in `Ok(run_process(...))`. The `done` callback only sees the outer result. It stores the run and keeps returning true, so the stop flag at `tools/rs/numerics/src/jobs.rs:94–117` only works for infrastructure failures. The promised in-order output as soon as predecessors complete (`generate.rs:8–11`) actually starts after the workers have joined. A failed compile therefore leaves the operator waiting without the diagnostic while holding shared compute capacity. It does block publication eventually.

For each full regeneration, the saved manifest has 10 + 33 tracks (43 separate jobs, plus inventory). A single-slot, first-scheduled compiler failure still starts 42 other track compilers, up to all remaining compute cost. This is a static count, not a timing. The success path also holds every prepared JSON result before draining, then deep-copies via `records.prepared.iter().cloned()` even though it owns each result. The saved 17,688,632 transport bytes indicate serialized workload, not resident memory. Drain completed contiguous results from the callback, move owned records and stop dispatching work once the ordered failure is known. Keep already-started work bounded and preserve the deterministic diagnostic order despite duration-based scheduling. Moderate complexity. Compare successful module/manifest bytes and log order, then feed a failed early and late job under one and multiple slots and measure launches, diagnostic latency and peak RSS. `tools/rs/numerics/tests/package.rs` covers package checks but does not drive that failed job path.

### CITY-22 | Medium | Confirmed | Reliability | A missing or partial kitReads manifest disables the corresponding freshness checks

**06:08:54 UTC. Prepared scene package.** In `tools/rs/numerics/src/check.rs:209–223,243–268`, `saved_reads` defaults an absent key to an empty object. It takes the comparison path list from that same map. `docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau:40–46,246–249` deliberately disables tracing in coverage mode. `studio/club/tests/KitReads.luau:345–361` evaluates only the supplied paths. No paths in yields no rows, an empty `read_digests` at `tools/rs/numerics/src/kitreads.rs:269–279` and no mismatch at `check.rs:94–111`. The show data file, key coverage, scope and module checks do not check those paths. Losing one read during a merge creates the same hole for that read. The suite selector at `tools/rs/whichsuites/src/numerics.rs:70–83` also maps an explicit empty object to an empty set of Kit blocks.

The committed 2,803 entries are present and intact. I independently verified their sorted compact JSON digest equals the existing `studio/build/Kit.luau#reads` entry, emitted by `tools/rs/numerics/src/generate.rs:222–230,278` and `tools/rs/numerics/src/inputs.rs:221–232`. The issue is acceptance of a broken record, with stale motion after a subsequent cue/rig change possible. In an isolated fixture remove `kitReads`, then separately remove one `Kit.ShowVenues.hanmadang.Beams.HeadTiltMax` read without changing other records. Both should fail before running Luau. Require a nonempty typed map and verify its internal consistency against the recorded reads digest, preserving the decision at `docs/DECISIONS.md:2504–2506` to ignore unrelated code changes. Low complexity, check compatibility with old manifest versions. This finding follows the check paths statically. No fixture or gate was changed.

### CITY-23 | Low | Confirmed | Bug | The numerics state JSON stream includes progress lines

**06:09:13 UTC. Offline data tools.** `tools/rs/README.md:557–559` promises one JSON object. `tools/rs/numerics/src/main.rs:71–81` passes the very same stdout to `current_state` and `writeln!` for the object. In `tools/rs/numerics/src/check.rs:65–89,274–286` the coverage run forwards that handle. The call uses `job = None`, so `quiet_reads` is false in `tools/rs/numerics/src/compiler.rs:97–103` and `take_line` writes a “PHASE parse record start” line at 181–184 and a completion line per record. `docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau:194,249` emits two venue records and the reads. Even successful output therefore fails a standard parser reading the whole stdout. I found no automated in-tree caller relying on the full stream. Route progress to stderr or a sink in this mode only, then decode the entire stdout of the real state command in a fixture and confirm check/generate logging is unchanged. Small change, with compatibility risk for programs currently filtering by the last line.

**06:09:13 UTC.** In the production sound path I checked plan coordinates, height conversion and Kit emitter placement. For numerics, reviewed snapshot selection, generation, error scheduling, manifest checks and the state hook. Rejected a partial overwrite from staging with `--first` on the current full package. Inventory rejects extra files before publication, and replacement uses rollback. The three saved show inputs match their exact byte checksums. Next examining geometry, source scanning and the remaining Rust section builders.

```
D studio/context/SeoulProductionSound.luau
S studio/context/SeoulProduction.luau
D tools/rs/numerics/src/check.rs
D tools/rs/numerics/src/compiler.rs
D tools/rs/numerics/src/generate.rs
D tools/rs/numerics/src/inventory.rs
D tools/rs/numerics/src/jobs.rs
D tools/rs/numerics/src/main.rs
S tools/rs/numerics/src/lib.rs
S tools/rs/numerics/src/inputs.rs
S tools/rs/numerics/src/deps.rs
S tools/rs/numerics/src/kitreads.rs
S tools/rs/numerics/src/names.rs
S tools/rs/numerics/src/modules.rs
S tools/rs/numerics/src/sharing.rs
S tools/rs/numerics/tests/package.rs
```

### CITY-24 | Medium | Confirmed | Bug | The convex polygon validator accepts a self-crossing star

**06:10:01 UTC. Geometry kernel.** `tools/rs/poly/src/convex.rs:20–40` checks only finite points, distinct consecutive vertices, area and the signs of adjacent turns. That does not prove simplicity. `tools/rs/planar/src/panel.rs:72–91` trusts this validation before constructing a convex panel. `tools/rs/poly/src/strip.rs:173–193` promises an error for nonconvex input but uses the same validator, and `side_edges` at 101–113 then keeps only the first and last crossings.

A concrete input in order is (0,3), (−2,−3), (3,1), (−3,1), (2,−3). I independently computed signed area 16 and all five turn products positive (22 or 24). The horizontal line at y=0 hits four times at −1.75, −1, 1 and 1.75. This malformed outline is accepted and passed to operations assuming a single span. No current saved panel is claimed affected. Check for crossing or multiple winding before accepting the outline. The existing `first_crossing` in `tools/rs/poly/src/simple.rs:13–26` is used by triangulation. Reusing it is low complexity but quadratic, so measure high-sided inputs. Add the star in both windings and a twice-traced square to `tools/rs/poly/tests/analytic.rs:115–128`, and assert rejection by panel and strip constructors while retaining legal collinear runs.

### CITY-25 | Medium | Confirmed | Reliability | Invalid district paving inputs can stall or panic the site generator

**06:10:39 UTC. Rust Site.** `tools/rs/seoul-site/src/inputs/district.rs:83–96` accepts `joint_step` as a number and `band_every` as a count. `tools/rs/seoul-core/src/peers/value.rs:71–91` allows zero in both. `Paving::new` copies them unchanged at `tools/rs/seoul-site/src/fills/path.rs:57–71`. For a normal nonempty path (`fills/walk.rs:166,173`), the modulus `(k + 1) % every` at `fills/path.rs:191–201` panics if band_every is zero. A zero grid keeps the `s0` update stuck at zero (196,227) and a negative grid moves it backwards. Even an independent plaza build appends to an unbounded vector in `tools/rs/seoul-site/src/fills/plaza/ring.rs:78–88` as `rr -= rules.paving.grid` never reaches the drum. A very small positive step that rounds away can do the same in `tools/rs/poly/src/spans.rs:40–49`.

The saved district is valid at `studio/context/DistrictPlan.luau:20300–20301` (8, 2). These are failures on editing inputs. Reject zero band cadence, nonpositive or geometrically unusable step before creating graph facts. Bound sample counts or reject lack of progress in range expansion too. Validate isolated zero/negative/tiny cases as typed site input errors in `tools/rs/seoul-site/tests/inputs.rs:70`, retaining current page parity. Low complexity at the reader, moderate if generic range consumers also gain explicit errors. Avoid introducing an arbitrary spacing limit that excludes valid plans. I inspected the loop and divisor directly and did not execute a runaway case.

### CITY-26 | Low | Confirmed | Reliability | A one-point column can underflow the convexity predicate

**06:11:06 UTC. Polygon kernel and site archive.** `tools/rs/poly/src/lib.rs:1–3` requires degenerate input to fail without a panic. `is_convex` in `tools/rs/poly/src/convex.rs:15–18` indexes by `(i + n - 2) % n`. A one-vertex input starts at i=0, n=1. The unsigned subtraction underflows with overflow checks, while wrapping builds index the sole point repeatedly and return true. Empty and two-point arrays also test as convex. This path differs from the checked `convex_ccw` constructor. `tools/rs/seoul-core/src/frames.rs:205` returns exactly one plan point for Point geometry. A column-role object of that kind is read by role, without a vertex count check at `tools/rs/seoul-site/src/inputs/archive.rs:114–116`, then `tools/rs/seoul-site/src/primaries/columns.rs:26–35` calls `is_convex_any` directly. No malformed shipping column identified. Reject fewer than three points in the predicate so the caller reaches `prepared` and its typed error at `tools/rs/poly/src/triangulate.rs:16–21`. Low cost. Exercise 0, 1 and 2 vertices in debug and release profiles and one bad column fixture.

**06:11:06 UTC.** Followed geometry library guards through their consumers. Offset collapse checks compare side directions, so a square inset through its centre is already rejected. Existing random tests deliberately generate simple shapes or hulls and miss the two malformed inputs above. Evaluated conditional paving failures separately from today's valid grid. Next examining source extraction and random parity plus unreviewed section generation.

```
D tools/rs/poly/src/convex.rs
D tools/rs/poly/src/spans.rs
D tools/rs/poly/src/simple.rs
S tools/rs/poly/src/lib.rs
S tools/rs/poly/src/triangulate.rs
S tools/rs/poly/src/offset.rs
S tools/rs/poly/src/strip.rs
S tools/rs/poly/src/polygon.rs
S tools/rs/poly/tests/analytic.rs
S tools/rs/poly/tests/random.rs
S tools/rs/seoul-core/src/archive/object.rs
S tools/rs/seoul-core/src/frames.rs
S tools/rs/seoul-core/src/peers/value.rs
S tools/rs/seoul-roof/src/facts.rs
S tools/rs/seoul-facades/src/lower/section.rs
D tools/rs/seoul-site/src/primaries/columns.rs
D tools/rs/seoul-site/src/inputs/district.rs
D tools/rs/seoul-site/src/fills/path.rs
D tools/rs/seoul-site/src/fills/plaza/ring.rs
S tools/rs/seoul-site/src/inputs/archive.rs
S tools/rs/seoul-site/src/fills/plaza/slab.rs
S tools/rs/seoul-site/src/fills/plaza/courses.rs
S tools/rs/seoul-site/src/fills/yard.rs
S tools/rs/seoul-site/src/pieces/groves.rs
S tools/rs/seoul-site/tests/inputs.rs
```

### CITY-27 | Low | Confirmed | Quality | Python drift checks fall back to stale constants after multi-character updates

**06:12:02 UTC. Port verification only.** `tools/rs/pysource/src/lib.rs:1–8,126–138` promises that a name changed by augmented assignment is an error. In `tools/rs/pysource/src/scan.rs:21–26,115–128,139–144` the parser strips one character for augmented assignment and filters invalid target names. For a second line `FULL_TURN //= 2`, the residual `FULL_TURN /` fails that filter. `**=` has the same issue and shifts are discarded as comparisons. The last *recognized* assignment then points to the earlier unchanged value. A parity test like `tools/rs/seoul-stadium/tests/drift.rs:11–18` can silently pass even though Python would read the modified value. The rig literal comparison at `tools/rs/seoul-production/tests/rig_drift.rs:52–55` relies on the same API.

A two-line in-memory fixture `N = 8` followed by `N //= 2` should fail static extraction, as `N += 1` does in the existing tests. Recognize complete augmented operator tokens before comparison filtering, and test all four compound cases against plain comparisons. Small change confined to test support. No such multi-character top-level update located in today's frozen context Python sources.

### CITY-28 | Low | Confirmed | Performance | A checked Towers run evaluates the same Kit at least five times

**06:13:24 UTC. Facade inputs.** Both modes of `tools/rs/seoul-facades/src/bin/towers.rs:122–138` run checks, and `PARK_RUNTIME` is on (`src/page/park_plan.rs:32`). First, `src/game/fitout/skygate_sky/plan.rs:85–93` loads Kit and TowerContext for the park. Then `src/run.rs:156–160` independently loads the same pair for the towers. Each `TowerContext::load` at `tools/rs/seoul-towers/src/context.rs:97–100` itself loads the full archive and a fresh Kit. Finally `tools/rs/seoul-facades/src/run/checks.rs:226–228` reloads Frames through `tools/rs/seoul-core/src/frames.rs:87–93` and `tools/rs/datum/src/source.rs:91–93`, which evaluates Kit again. There is no shared evaluator here. Each `Kit::load_module` creates a new Machine at `tools/rs/kit/src/kit.rs:39–49`.

I measured 965,264 source bytes for Kit alone. The double archive parse at `tools/rs/seoul-core/src/archive/mod.rs:49–77` visits 651,410 bytes of chunks plus 1,209,923 bytes of scene and index per load. These are file sizes and call counts, not times or disk traffic. Reuse a per-run Kit, frame, placement and context across the park, builder and checks. This removes at least four redundant Kit evaluations and one archive load per invocation and avoids reading two versions during a concurrent edit. Moderate API changes, care with peak memory and preserving independent test construction. Instrument the loader counts and wall time under a cached filesystem and compare the files and verdicts byte for byte.

**06:13:24 UTC.** Examined random sequence order and limits, Python drift extraction, and how the current facades invocation obtains its inputs and uses cache entries. Zero-bit draws, integer range widths and the two sample strategies have explicit handling. I found no current assertion of a stale cross-tower output from cached rows because the production binary runs checks and rebuilds all three towers. Remaining focus on stadium/production checks and roof geometry.

```
D tools/rs/pyrandom/src/random.rs
D tools/rs/pyrandom/src/sample.rs
S tools/rs/pyrandom/src/lib.rs
S tools/rs/pyrandom/tests/parity.rs
D tools/rs/pysource/src/scan.rs
D tools/rs/pysource/src/lib.rs
S tools/rs/pysource/src/parse.rs
S tools/rs/seoul-production/tests/rig_drift.rs
S tools/rs/seoul-stadium/tests/drift.rs
S tools/rs/seoul-roof/tests/primaries_drift.rs
S tools/rs/seoul-towers/tests/drift.rs
S tools/rs/seoul-core/src/archive/mod.rs
D tools/rs/seoul-facades/src/run/place.rs
D tools/rs/seoul-facades/src/run/band.rs
S tools/rs/seoul-facades/src/run/park_runtime.rs
S tools/rs/seoul-facades/src/run/tower.rs
S tools/rs/seoul-facades/build.rs
S tools/rs/seoul-facades/src/game/fitout/skygate_sky/plan.rs
S tools/rs/seoul-facades/src/game/fitout/skygate_sky.rs
S tools/rs/seoul-towers/src/context.rs
S tools/rs/seoul-towerkit/src/values.rs
```

### CITY-29 | Medium | Confirmed | Reliability | Rebuilding stadium doors can delete a base model's later attributes

**06:14:42 UTC. Stadium page ownership.** The contract at `tools/rs/seoul-stadium/src/doors/page.rs:217–219` rejects rows outside the closure suffix. Yet `base_counts` at 198–214 sums per-model attribute/tag counts, and `strip` at 223–248 validates only the model, Meta and Parts suffixes before truncating the raw ModelAttrs and ModelTags lists by those totals. `tools/rs/seoul-core/src/decode/mod.rs:373–400` gathers rows by their model index in any order and does not reject duplicates. With a new unrelated string at the end, `page.rs:256–260` skips the remaining base-decode check. `tools/rs/seoul-stadium/src/doors/append.rs:122–126` appends fresh leaf attributes. The door checks use a first match (`doors/checks.rs:51–52,186–192`) and compare selected show keys (223–234), so they need not catch the loss before `src/bin/stadium_doors.rs:118–134` publishes.

The current page is ordered. Read-only Luau inspection of `studio/context/SeoulPlanStadium.luau:160–360` found 198 ModelAttrs, of which #18 is Set02.FacingYaw and #19 is DoorLeaf.Entrance (model 101). In a fixture append a new attribute name to Strings and a corresponding numeric attribute for model 51 to the end of ModelAttrs. The new base count is 19. Truncation keeps the old leaf Entrance as #19 and drops the new Set02 attribute. After append that Entrance now occurs twice. The same failure applies to a new base tag. Validate the raw sections by model ownership before truncating, failing on interleaving, or preserve raw non-leaf rows in order. Low complexity. Assert the base round-trip and second-run byte parity with both cases in `tools/rs/seoul-stadium/tests/doors.rs:156–184`. No pages were rewritten.

**06:15:57 UTC.** Checked the Stadium closure's patch boundaries, rig mapping, head limits and roof shell bearing/table construction. The six Production rig columns each fall in one of the six separate study boxes (two per tower). A missing expected column fails the tower fit at `run/fit.rs:127–141`, despite empty Rig tables being allowed by the generic reader. All eight HeadLimits in the shared plan equal the independently evaluated Kit angles/speeds at the three-decimal lattice. A zero shell grid is not a current input (RoofDims supplies 3,600 and integral evaluation checks table lookups). Next checking reserved geometry, worker failure paths and generated-page consistency against their consumers. At the previous cross-check all 200 D/S lines so far were unique assigned paths.

```
D tools/rs/seoul-stadium/src/bin/stadium_doors.rs
D tools/rs/seoul-stadium/src/doors/append.rs
D tools/rs/seoul-stadium/src/doors/checks.rs
D tools/rs/seoul-stadium/src/doors/page.rs
S tools/rs/seoul-stadium/src/doors/closure.rs
S tools/rs/seoul-stadium/src/doors/spec.rs
S tools/rs/seoul-stadium/tests/doors.rs
S tools/rs/seoul-core/src/decode/mod.rs
S tools/rs/seoul-core/src/peers/tables.rs
S tools/rs/seoul-core/src/consts/roof_dims.rs
S tools/rs/seoul-facades/src/run/fit.rs
S tools/rs/seoul-facades/data/site.json
S tools/rs/seoul-production/src/envelope.rs
S tools/rs/seoul-production/tests/kit_inputs.rs
S tools/rs/seoul-production/tests/support/head_limits.rs
S studio/context/seoul_production_client.py
S tools/rs/seoul-roofshell/src/lib.rs
D tools/rs/seoul-roofshell/src/index.rs
S tools/rs/seoul-roofshell/src/construct.rs
S tools/rs/seoul-roofshell/src/surface.rs
S tools/rs/seoul-roofshell/src/outline.rs
S tools/rs/seoul-roofshell/tests/shell.rs
S tools/rs/seoul-roof/src/primaries/shell.rs
```

### CITY-30 | Low | Confirmed | Quality | Fifteen constructor references still tell maintainers to run deleted Seoul tests

**06:17:47 UTC. Verification contracts.** A path scan of the current top-level `studio/context/*.luau` sources found 15 explicit references to 13 missing test files. Examples are `studio/context/SeoulStadium.luau:13–15` (the runnable-looking `seoul_stadium.luau` bundle), `SeoulProductionSound.luau:23`, `SeoulPatch.luau:27`, `SeoulFingerprint.luau:51`, `SeoulTowers.luau:27` and the assertion in `SeoulNames.luau:256` that `seoul_rows.luau` checks agreement. Even `SeoulGraft.luau:63` pairs the retained graft suite with a deleted replay. Following the named command fails to open the file, and relying on the claims masks the actual remaining coverage.

Retirement is intentional at `docs/ops/rules.md:410–415`, enforced by `tools/rs/whichsuites/tests/retired_suites_test.rs:13–25`. Update header references to the actual relevant Rust check, surviving suite or required manual inspection. Keep the retirement intact. Low effort. Repeat the literal path query for `studio/context/tests/` files and ensure the surviving tests actually cover the behavior claimed. This issue concerns the verification instructions, separate from the retired writer in CITY-09.

**06:18:43 UTC.** Queried all six generated sections under Luau. The 208,935 compact Parts rows had no exact duplicate tuple of shape, centre, sizes and angles, and no dimension outside 0.001–2,048. This narrow test does not rule out coplanar faces, equivalent rotations or partial intersections. Loaded each of the 45 numbered page modules separately, reconciling total raw Parts with each joined section. Production3 is a Beam slice (499 of 604). Cross-checked shop frames, counters, shelves and boutique anchor heights. The apparent missing ground offset in `ShopsVitrine.anchors` is correctly supplied by both callers. The plan version is stale for Rust-written sections, explicitly addressed by the live-commit fallback at `docs/ops/build.md:157–171`, so I am not treating Root.version as evidence of deployment parity. Next checking remaining dispatch and placement edge cases.

```
D studio/context/SeoulStadium.luau
D studio/context/Shops.luau
S studio/context/ShopsFrame.luau
S studio/context/ShopsValues.luau
S studio/context/ShopsVitrine.luau
S studio/context/ShopsBoutique.luau
S studio/context/ShopsBooks.luau
S studio/context/ShopsPhone.luau
S studio/context/ShopsFlower.luau
S studio/context/ShopsTea.luau
S studio/context/ShopsNoodle.luau
S studio/context/ShopsConvenience.luau
S studio/context/ShopsFixtures.luau
S studio/context/ShopsPolish.luau
S studio/context/ShopsSign.luau
S studio/context/ShopFronts.luau
S studio/context/ShophouseFamilies.luau
S studio/context/ShophouseLobbies.luau
S studio/context/tests/boutique.luau
S studio/context/tests/seoul_scratch_build.luau
S studio/context/seoul_scratch.py
S studio/context/SeoulPlanBelow1.luau
S studio/context/SeoulPlanBelow2.luau
S studio/context/SeoulPlanBelow3.luau
S studio/context/SeoulPlanBelow4.luau
S studio/context/SeoulPlanProduction1.luau
S studio/context/SeoulPlanProduction2.luau
S studio/context/SeoulPlanProduction3.luau
S studio/context/SeoulPlanRoof1.luau
S studio/context/SeoulPlanRoof2.luau
S studio/context/SeoulPlanRoof3.luau
S studio/context/SeoulPlanRoof4.luau
S studio/context/SeoulPlanRoof5.luau
S studio/context/SeoulPlanRoof6.luau
S studio/context/SeoulPlanRoof7.luau
S studio/context/SeoulPlanRoof8.luau
S studio/context/SeoulPlanRoof9.luau
S studio/context/SeoulPlanStadium1.luau
S studio/context/SeoulPlanStadium2.luau
S studio/context/SeoulPlanStadium3.luau
S studio/context/SeoulPlanTowers1.luau
S studio/context/SeoulPlanTowers10.luau
S studio/context/SeoulPlanTowers11.luau
S studio/context/SeoulPlanTowers12.luau
S studio/context/SeoulPlanTowers13.luau
S studio/context/SeoulPlanTowers14.luau
S studio/context/SeoulPlanTowers15.luau
S studio/context/SeoulPlanTowers16.luau
S studio/context/SeoulPlanTowers17.luau
S studio/context/SeoulPlanTowers19.luau
S studio/context/SeoulPlanTowers2.luau
S studio/context/SeoulPlanTowers20.luau
S studio/context/SeoulPlanTowers21.luau
S studio/context/SeoulPlanTowers22.luau
S studio/context/SeoulPlanTowers23.luau
S studio/context/SeoulPlanTowers25.luau
S studio/context/SeoulPlanTowers26.luau
S studio/context/SeoulPlanTowers4.luau
S studio/context/SeoulPlanTowers5.luau
S studio/context/SeoulPlanTowers6.luau
S studio/context/SeoulPlanTowers7.luau
S studio/context/SeoulPlanTowers8.luau
S studio/context/SeoulPlanTowers9.luau
```

### CITY-31 | Medium | Confirmed | Performance | District chunks rescan their contents for every prop yet can still exceed their cap

**06:20:04 UTC. District construction.** `studio/context/DistrictSinks.luau:65–86` calls `#s.m:GetChildren()` before each append and for grouped calls then overwrites that result after another full `GetDescendants()` count. The allocation and scan cost is quadratic in the placements per open chunk. At `studio/context/DistrictFurniture.luau:33–52`, the same Furniture chunk can receive differently sized lamps, lanterns and trees. The normal path checks only whether it was already full. The grouped path predicts the next size using the last group. Neither bounds the incoming work, despite the contract at `studio/context/District.luau:9`.

Per district build the saved data has 437 street poles, 166 individual trees and 31 median maples. Using the actual pole positions and `DistrictBase.regionAt` (305–322), I counted at most 52 poles per region, no distance ties and 6,186 earlier lamp placements revisited across regions. Each lamp is 11 immediate parts (`StreetKit.luau:112–132`, five cylinders, head, four bezel strips and lens, `studio/build/Kit.luau:5187–5228`). That implies 68,046 children copied in those lookups alone, excluding later props. No elapsed time measured. A fixture with 82 lamps in one region appends the 82nd to 891 parts, producing 902 against D.chunk=900. The current 437-pole layout alone does not exceed it. `studio/context/tests/district.luau:294–322,509–511` substitutes one part per prop for its size assertion.

Track running counts per sink and reserve the incoming group's known size, or count variable groups once before handing them to a chunk. Preserve model naming and seeded draw order. Test that boundary and a small group followed by a much larger one, then measure peak chunk descendants, total enumerations and district build time with real StreetKit. Moderate complexity. Moving whole variable groups can change existing chunk identities and graft diffs.

**06:21:56 UTC.** Checked the District sink cap and the mapping to Kit, verified street lamp counts and found no nearest-edge ties in the sampled direct furniture placements. NE-a and NE-b are aligned at plan y=600 and share both of the referenced junctions, so the bridge's axis assumption holds there. Equal-piece merging in `ContextStack` reads only geometric components when glazing. The face masks that the comparator omits are consumed separately for floor details. Person silhouettes can share a random bay, but I found no evidence of an unacceptable visual or gate failure from this on the saved seed. Next reconciling the inventory against the report, then checking build/graph integration risks independently of current valid inputs.

```
D studio/context/BuildProgress.luau
D studio/context/DistrictSinks.luau
D studio/context/DistrictFurniture.luau
S studio/context/DistrictMarket.luau
S studio/context/DistrictDeck.luau
S studio/context/DistrictPlaza.luau
S studio/context/DistrictNames.luau
S studio/context/DistrictBase.luau
S studio/context/StreetKit.luau
S studio/context/GroundParts.luau
S studio/context/ShophouseConcourse.luau
S studio/context/ContextPlan.luau
S studio/context/ContextBridge.luau
S studio/context/ContextCrown.luau
S studio/context/ContextGarden.luau
S studio/context/ContextJunction.luau
S studio/context/ContextStack.luau
S studio/context/ContextParts.luau
S studio/context/ContextRecipe.luau
S studio/context/ContextTypes.luau
S studio/context/ContextMembers.luau
S studio/context/ContextShaft.luau
S studio/context/ContextDesignsNature.luau
S studio/context/ContextDesignsSlabs.luau
S studio/context/ContextDesignsTradition.luau
S studio/context/tests/seoul_mock.luau
S studio/context/tests/skygatepark_fixture.luau
S studio/context/SkyCeilingPlan.luau
S studio/context/SkyGardenPlan.luau
```

**06:23:51 UTC.** Resumed after automatic context compaction between 06:22:26 and 06:23:20 UTC. Verified the iterative cycle walk in `tools/rs/graph/src/cycle.rs`, missing input collection, duplicate checks before insertion in `graph.rs`, and worker lifetime in `exec/mod.rs` and `exec/worker.rs`. A leaked coordinator sender did not reproduce by inspection. The first dispatch takes and drops that sender and ordinary build panics are caught. Geometry follow-up is comparing plane intersections to the promised closed polyhedron. Roof `rise` always adds every keep-out face, which protects this caller from a missing bounding plane.

### CITY-32 | Low | Confirmed | Bug | Half-space construction can return an open solid for an unbounded region

**06:23:51 UTC. Geometry kernel.** `tools/rs/geom/src/solid/hull.rs:110–141,191–215` promises the “polytope the planes bound” or an error. `from_planes` keeps finite three-plane intersections, then `assemble` discards planes touching fewer than three corners and accepts four surviving planes and four distinct points. Repro by tracing unit-normal forms of −1 ≤ x,y ≤ 1, z ≥ 0 and z ≥ x + 0.5. The six finite corners have y = ±1 at each (x,z) of (−1,0), (−0.5,0), (1,1.5). The two x faces are discarded, the two y faces and both floor faces pass, yet the region extends infinitely upward. `tools/rs/geom/src/solid/polyhedron.rs:33,98–126` promises a “closed solid” but now yields a finite maximum z of 1.5 for bounds, support and projections. Enforce boundedness or a closed surface with normalized, deduplicated faces before constructing the polyhedron. Regression should reject those six planes, accept the same set with a top above 1.5, and allow redundant coplanar constraints. Medium complexity because face tolerances and duplicate clipping planes matter. This is a public geometry contract failure. `tools/rs/seoul-roof/src/rise.rs:35–50` combines the piece sides with a normally closed keep-out, so I found no unbounded active roof example.

### CITY-33 | Low | Confirmed | Bug | A top-face sample becomes two false cube edges

**06:24:16 UTC. Geometry topology.** `tools/rs/geom/tests/solid.rs:35–39,97–111` explicitly retains the face centre (0.5,0.5,1) in a unit cube, asserting “the face point kept” and five indices in the top face. Keeping the point in the cloud is harmless. Including it in the boundary cycle breaks the contract at `tools/rs/geom/src/solid/polyhedron.rs:20–30,129–166`. `tools/rs/geom/src/solid/hull.rs:95–100,206–228` sorts *all* coplanar samples by angle. The centre enters between two top corners. The top cycle then has area 0.75, and `edges()` retains the true missing perimeter edge from the adjoining side and adds two spokes for 14 distinct edges, versus 12. Extend the existing fixture to compare boundary area, edges and directions before and after adding interior samples. Keep face membership separate from boundary indices or project each face and form its 2D convex perimeter before `edges`. Medium complexity and a compatibility risk for persisted indices and current count assertions. `tools/rs/geom/src/sat.rs:100–117`, `tools/rs/geom/src/prepared/axes.rs:52–65` and `tools/rs/seoul-roof/src/spines/sweep.rs:18–27` then also stop considering spurious directions. I did not establish a wrong collision verdict from the extra axes.

```
D tools/rs/graph/src/cycle.rs
D tools/rs/graph/src/graph.rs
S tools/rs/graph/tests/graph.rs
S tools/rs/geom/src/lattice.rs
S tools/rs/geom/tests/lattice.rs
D tools/rs/geom/src/solid/hull.rs
D tools/rs/geom/src/solid/polyhedron.rs
S tools/rs/geom/tests/solid.rs
S tools/rs/geom/src/prepared/axes.rs
S tools/rs/seoul-roof/src/spines/sweep.rs
S tools/rs/seoul-roof/src/rise.rs
S tools/rs/seoul-roof/src/edges/trim.rs
```

### CITY-34 | Low | Confirmed | Reliability | Parallel diagonal axes produce a singular frame

**06:24:56 UTC. Geometry and roof.** `tools/rs/geom/src/frame.rs:103–111` promises an error when the “up_hint runs along” x. `Frame::from_axes` normalizes the residual of a floating point projection. `tools/rs/geom/src/vec.rs:107–151` treats any finite positive residual as a direction. Repeating those exact scalar operations with binary64 arithmetic and x = up = (1,1,0) gives ux = uy = 0.7071067811865475, residual x and y of 2.220446049250313e−16, w = u, and therefore v = (0,0,0). The routine returns success and `tools/rs/geom/src/solid/block.rs:52–58,71–77` accepts all three axes as finite.

A malformed `SkinPart` would check bounds against this collapsed solid in `tools/rs/seoul-roof/src/skin/part.rs:181–185` but publish row angles and thus a full rotation through `tools/rs/seoul-roof/src/skin/emit.rs:78–81`. No current roof instance established. Detect scale-relative near-parallel vectors before normalizing and require an orthonormal result. Small local change with tolerance and output parity risks. Extend `tools/rs/geom/tests/frame.rs:175–182` beyond axis-aligned parallel inputs to this pair, its antiparallel counterpart and well-separated oblique vectors.

**06:24:56 UTC.** The independent `Prism::new` rejects CITY-24's star with a winding check and its test includes a pentagram. The ring writer in `tools/rs/seoul-core/src/rows/writer.rs:269,279,285–302` checks every dimension even though the preliminary `min` can mask NaN. I found no route through this writer to CITY-16. `Cylinder::from_row` in `tools/rs/geom/src/solid/round.rs:43–45` also takes a raw min, but I found no active Seoul call site to that convenience constructor.

```
D tools/rs/geom/src/solid/prism.rs
S tools/rs/geom/src/solid/round.rs
S tools/rs/geom/src/frame.rs
S tools/rs/geom/tests/frame.rs
S tools/rs/seoul-core/src/rows/writer.rs
S tools/rs/seoul-roof/src/skin/part.rs
S tools/rs/seoul-roof/src/skin/emit.rs
S tools/rs/seoul-roof/src/skin/lift.rs
S tools/rs/seoul-roof/src/skin/crest.rs
S tools/rs/seoul-roof/src/ribs/emit.rs
S tools/rs/seoul-roof/src/envelopes/members.rs
```

## Remaining mechanically screened inventory

```
M studio/context/CarMotion.meta.json
M studio/context/SkyCeilingGlow.meta.json
M studio/context/StreetSound.meta.json
M studio/context/TaxiMotion.meta.json
M studio/context/context_plan.py
M studio/context/district_cull.py
M studio/context/district_plan.py
M studio/context/maple_plan.py
M studio/context/render_elevations.py
M studio/context/seoul_below.py
M studio/context/seoul_below_base.py
M studio/context/seoul_below_checks.py
M studio/context/seoul_below_clear.py
M studio/context/seoul_below_corridor.py
M studio/context/seoul_below_corridor_base.py
M studio/context/seoul_below_corridor_risers.py
M studio/context/seoul_below_crew.py
M studio/context/seoul_below_crew_base.py
M studio/context/seoul_below_crew_pieces.py
M studio/context/seoul_below_crew_plan.py
M studio/context/seoul_below_dock.py
M studio/context/seoul_below_export.py
M studio/context/seoul_below_fitchecks.py
M studio/context/seoul_below_fitout.py
M studio/context/seoul_below_kit.py
M studio/context/seoul_below_layout.py
M studio/context/seoul_below_lifts.py
M studio/context/seoul_below_locks.py
M studio/context/seoul_below_luau.py
M studio/context/seoul_below_overlap.py
M studio/context/seoul_below_pit.py
M studio/context/seoul_below_plant.py
M studio/context/seoul_below_plant_equipment.py
M studio/context/seoul_below_plant_layout.py
M studio/context/seoul_below_routes.py
M studio/context/seoul_below_service.py
M studio/context/seoul_below_signs.py
M studio/context/seoul_below_stair.py
M studio/context/seoul_below_stores.py
M studio/context/seoul_below_structure.py
M studio/context/seoul_below_yard.py
M studio/context/seoul_face_cuts.py
M studio/context/seoul_fork.py
M studio/context/seoul_landscape.py
M studio/context/seoul_landscape_base.py
M studio/context/seoul_landscape_checks.py
M studio/context/seoul_landscape_entry.py
M studio/context/seoul_landscape_geom.py
M studio/context/seoul_memo.py
M studio/context/seoul_plan_compact.py
M studio/context/seoul_plan_diff.py
M studio/context/seoul_production.py
M studio/context/seoul_production_checks.py
M studio/context/seoul_production_compounds.py
M studio/context/seoul_production_emitters.py
M studio/context/seoul_production_fixgeom.py
M studio/context/seoul_production_fixheads.py
M studio/context/seoul_production_fixlaser.py
M studio/context/seoul_production_fixturelist.py
M studio/context/seoul_production_fixtures.py
M studio/context/seoul_production_kitrig.py
M studio/context/seoul_production_laserrows.py
M studio/context/seoul_production_lasers.py
M studio/context/seoul_production_locks.py
M studio/context/seoul_production_monitors.py
M studio/context/seoul_production_rams.py
M studio/context/seoul_production_rig.py
M studio/context/seoul_production_rigchecks.py
M studio/context/seoul_production_rigtable.py
M studio/context/seoul_production_rings.py
M studio/context/seoul_production_risers.py
M studio/context/seoul_production_rows.py
M studio/context/seoul_production_spines.py
M studio/context/seoul_production_spots.py
M studio/context/seoul_production_strips.py
M studio/context/seoul_roof.py
M studio/context/seoul_roof_checks.py
M studio/context/seoul_roof_checks_clearance.py
M studio/context/seoul_roof_checks_lines.py
M studio/context/seoul_roof_checks_names.py
M studio/context/seoul_roof_checks_outlines.py
M studio/context/seoul_roof_checks_peers.py
M studio/context/seoul_roof_checks_solids.py
M studio/context/seoul_roof_deck.py
M studio/context/seoul_roof_deck_base.py
M studio/context/seoul_roof_deck_board.py
M studio/context/seoul_roof_deck_checks.py
M studio/context/seoul_roof_deck_cover.py
M studio/context/seoul_roof_deck_joints.py
M studio/context/seoul_roof_deck_lay.py
M studio/context/seoul_roof_deck_run.py
M studio/context/seoul_roof_deck_write.py
M studio/context/seoul_roof_dims.py
M studio/context/seoul_roof_edge_slides.py
M studio/context/seoul_roof_edges.py
M studio/context/seoul_roof_edges_checks.py
M studio/context/seoul_roof_edges_return.py
M studio/context/seoul_roof_envelopes.py
M studio/context/seoul_roof_fit.py
M studio/context/seoul_roof_fork_rules.py
M studio/context/seoul_roof_geom.py
M studio/context/seoul_roof_kit_faces.py
M studio/context/seoul_roof_lattice.py
M studio/context/seoul_roof_pieces.py
M studio/context/seoul_roof_ribs.py
M studio/context/seoul_roof_ribs_corner.py
M studio/context/seoul_roof_ribs_cross.py
M studio/context/seoul_roof_ribs_follow.py
M studio/context/seoul_roof_ribs_layout.py
M studio/context/seoul_roof_ribs_resolve.py
M studio/context/seoul_roof_ribs_stations.py
M studio/context/seoul_roof_ribs_wedge.py
M studio/context/seoul_roof_skin.py
M studio/context/seoul_roof_skin_checks.py
M studio/context/seoul_roof_skin_corner.py
M studio/context/seoul_roof_slot.py
M studio/context/seoul_roof_spines.py
M studio/context/seoul_roof_tower_rules.py
M studio/context/seoul_roof_window.py
M studio/context/seoul_rows.py
M studio/context/seoul_rows_compact.py
M studio/context/seoul_rows_finish.py
M studio/context/seoul_show_runs.py
M studio/context/seoul_site.py
M studio/context/seoul_stadium.py
M studio/context/seoul_stadium_checks.py
M studio/context/seoul_stadium_dims.py
M studio/context/seoul_stadium_djgear.py
M studio/context/seoul_stadium_djsets.py
M studio/context/seoul_stadium_drum.py
M studio/context/seoul_stadium_drum_checks.py
M studio/context/seoul_stadium_entrances.py
M studio/context/seoul_stadium_entrances_checks.py
M studio/context/seoul_stadium_floor.py
M studio/context/seoul_stadium_geom.py
M studio/context/seoul_stadium_heads.py
M studio/context/seoul_stadium_innerwall.py
M studio/context/seoul_stadium_innerwall_piers.py
M studio/context/seoul_stadium_joint_band.py
M studio/context/seoul_stadium_joint_block.py
M studio/context/seoul_stadium_joints.py
M studio/context/seoul_stadium_lobby.py
M studio/context/seoul_stadium_parts.py
M studio/context/seoul_stadium_stage.py
M studio/context/seoul_stadium_walk.py
M studio/context/seoul_stadium_wall.py
M studio/context/seoul_stadium_wall_band.py
M studio/context/seoul_stadium_wall_base.py
M studio/context/seoul_stadium_wall_beams.py
M studio/context/seoul_stadium_wall_checks.py
M studio/context/seoul_stadium_wall_dims.py
M studio/context/seoul_stadium_wall_fork_runs.py
M studio/context/seoul_stadium_wall_forks.py
M studio/context/seoul_stadium_wall_forks_checks.py
M studio/context/seoul_stadium_wall_forks_ends.py
M studio/context/seoul_stadium_wall_forks_faces.py
M studio/context/seoul_stadium_wall_forks_geom.py
M studio/context/seoul_stadium_wall_forks_give.py
M studio/context/seoul_stadium_wall_forks_knuckle.py
M studio/context/seoul_stadium_wall_forks_land.py
M studio/context/seoul_stadium_wall_forks_tie.py
M studio/context/seoul_stadium_wall_forks_tie_checks.py
M studio/context/seoul_stadium_wall_grid.py
M studio/context/seoul_stadium_wall_joints.py
M studio/context/seoul_stadium_wall_line_runs.py
M studio/context/seoul_stadium_wall_lines.py
M studio/context/seoul_stadium_wall_louvres.py
M studio/context/seoul_stadium_wall_piers.py
M studio/context/seoul_stadium_wall_strips.py
M studio/context/seoul_tower_gust.py
M studio/context/seoul_tower_gust_interior.py
M studio/context/seoul_tower_needle.py
M studio/context/seoul_tower_needle_plan.py
M studio/context/seoul_tower_needle_scratch.py
M studio/context/seoul_tower_needle_spec.py
M studio/context/seoul_tower_skygate.py
M studio/context/seoul_towerkit_band.py
M studio/context/seoul_towerkit_bracket.py
M studio/context/seoul_towerkit_cap.py
M studio/context/seoul_towerkit_collar.py
M studio/context/seoul_towerkit_crown.py
M studio/context/seoul_towerkit_eave.py
M studio/context/seoul_towerkit_face.py
M studio/context/seoul_towerkit_fin.py
M studio/context/seoul_towerkit_form.py
M studio/context/seoul_towerkit_glyphs.py
M studio/context/seoul_towerkit_junction.py
M studio/context/seoul_towerkit_lattice.py
M studio/context/seoul_towerkit_planter.py
M studio/context/seoul_towerkit_prism.py
M studio/context/seoul_towerkit_rhythm.py
M studio/context/seoul_towerkit_roofstone.py
M studio/context/seoul_towerkit_sample.py
M studio/context/seoul_towerkit_seal.py
M studio/context/seoul_towerkit_show.py
M studio/context/seoul_towerkit_sink.py
M studio/context/seoul_towerkit_skin.py
M studio/context/seoul_towerkit_spec.py
M studio/context/seoul_towerkit_stair.py
M studio/context/seoul_towerkit_values.py
M studio/context/seoul_towers.py
M studio/context/seoul_towers_crown.py
M studio/context/seoul_towers_crown_band.py
M studio/context/seoul_towers_crown_checks.py
M studio/context/seoul_towers_crown_gate.py
M studio/context/seoul_towers_drum_line.py
M studio/context/seoul_towers_facade.py
M studio/context/seoul_towers_facade_recess.py
M studio/context/seoul_towers_facade_recess_checks.py
M studio/context/seoul_towers_facade_recess_geom.py
M studio/context/seoul_towers_fill_cuts.py
M studio/context/seoul_towers_frame.py
M studio/context/seoul_towers_frame_aperture.py
M studio/context/seoul_towers_frame_checks.py
M studio/context/seoul_towers_frame_geom.py
M studio/context/seoul_towers_frame_levels.py
M studio/context/seoul_towers_frame_needle.py
M studio/context/seoul_towers_frame_values.py
M studio/context/seoul_towers_frame_writer.py
M studio/context/seoul_towers_gallery.py
M studio/context/seoul_towers_heads.py
M studio/context/seoul_towers_joint.py
M studio/context/seoul_towers_kit.py
M studio/context/seoul_towers_layout.py
M studio/context/seoul_towers_lift.py
M studio/context/seoul_towers_lines.py
M studio/context/seoul_towers_lobby.py
M studio/context/seoul_towers_lobby_checks.py
M studio/context/seoul_towers_lobby_design.py
M studio/context/seoul_towers_lobby_design_checks.py
M studio/context/seoul_towers_lobby_design_plan.py
M studio/context/seoul_towers_lobby_hall.py
M studio/context/seoul_towers_locks.py
M studio/context/seoul_towers_loft.py
M studio/context/seoul_towers_raft.py
M studio/context/seoul_towers_ring.py
M studio/context/seoul_towers_ring_plan.py
M studio/context/seoul_towers_roof_brace.py
M studio/context/seoul_towers_roof_fill.py
M studio/context/seoul_towers_roof_seat.py
M studio/context/seoul_towers_roof_seat_checks.py
M studio/context/seoul_towers_rows.py
M studio/context/seoul_towers_sky.py
M studio/context/seoul_towers_sky_bench.py
M studio/context/seoul_towers_sky_checks.py
M studio/context/seoul_towers_sky_floor.py
M studio/context/seoul_towers_sky_geom.py
M studio/context/seoul_towers_sky_pod.py
M studio/context/seoul_towers_sky_shell.py
M studio/context/seoul_towers_sky_values.py
M studio/context/seoul_towers_stadium.py
M studio/context/seoul_towers_stadium_checks.py
M studio/context/seoul_towers_terrace.py
M studio/context/seoul_towers_terrace_checks.py
M studio/context/seoul_towers_terrace_hall.py
M studio/context/seoul_towers_terrace_joint.py
M studio/context/seoul_towers_terrace_ledge.py
M studio/context/seoul_towers_terrace_names.py
M studio/context/seoul_towers_terrace_plan.py
M studio/context/seoul_towers_values.py
M studio/context/seoul_towers_venue_checks.py
M studio/context/skyceiling_plan.py
M studio/context/skygarden_plan.py
M studio/context/tests/boutique.sh
M studio/context/tests/district_cull_test.py
M studio/context/tests/production_kit_inputs.sh
M studio/context/tests/roof_accepted.py
M tools/rs/geom/Cargo.toml
M tools/rs/geom/src/cut.rs
M tools/rs/geom/src/error.rs
M tools/rs/geom/src/gjk/convex.rs
M tools/rs/geom/src/gjk/mod.rs
M tools/rs/geom/src/gjk/simplex.rs
M tools/rs/geom/src/lib.rs
M tools/rs/geom/src/mat3.rs
M tools/rs/geom/src/pymath.rs
M tools/rs/geom/src/pymath/round.rs
M tools/rs/geom/src/solid/mod.rs
M tools/rs/geom/src/solid/triangle.rs
M tools/rs/geom/tests/cut.rs
M tools/rs/geom/tests/cut_random.rs
M tools/rs/geom/tests/cut_sat.rs
M tools/rs/geom/tests/gjk.rs
M tools/rs/geom/tests/gjk_random.rs
M tools/rs/geom/tests/prepared.rs
M tools/rs/geom/tests/sat.rs
M tools/rs/graph/Cargo.toml
M tools/rs/graph/build.rs
M tools/rs/graph/src/error.rs
M tools/rs/graph/src/id.rs
M tools/rs/graph/src/report.rs
M tools/rs/graph/src/timing.rs
M tools/rs/graph/tests/support/mod.rs
M tools/rs/numerics/Cargo.toml
M tools/rs/numerics/src/error.rs
M tools/rs/numerics/src/format.rs
M tools/rs/numerics/src/literal.rs
M tools/rs/numerics/src/py.rs
M tools/rs/numerics/src/pyjson.rs
M tools/rs/numerics/src/tokens.rs
M tools/rs/numerics/tests/kit_reads_luau.rs
M tools/rs/numerics/tests/show_inputs.rs
M tools/rs/numerics/tests/wrapper_test.rs
M tools/rs/poly/Cargo.toml
M tools/rs/poly/src/band.rs
M tools/rs/poly/src/difference.rs
M tools/rs/poly/src/disc.rs
M tools/rs/poly/src/eps.rs
M tools/rs/poly/src/error.rs
M tools/rs/poly/src/fit.rs
M tools/rs/poly/src/locate.rs
M tools/rs/poly/src/pieces.rs
M tools/rs/poly/src/rect.rs
M tools/rs/poly/tests/rect_fit.rs
M tools/rs/poly/tests/strip_boxes.rs
M tools/rs/pyrandom/Cargo.toml
M tools/rs/pyrandom/src/error.rs
M tools/rs/pyrandom/src/mt.rs
M tools/rs/pyrandom/src/seed.rs
M tools/rs/pyrandom/tests/fixtures/programs.tsv
M tools/rs/pysource/Cargo.toml
M tools/rs/pysource/src/text.rs
M tools/rs/seoul-below/Cargo.toml
M tools/rs/seoul-below/src/block.rs
M tools/rs/seoul-below/src/error.rs
M tools/rs/seoul-below/src/house.rs
M tools/rs/seoul-below/src/lib.rs
M tools/rs/seoul-below/src/names.rs
M tools/rs/seoul-below/src/pages/estimate.rs
M tools/rs/seoul-below/src/passage/chord.rs
M tools/rs/seoul-below/src/passage/dims.rs
M tools/rs/seoul-below/src/passage/fixtures.rs
M tools/rs/seoul-below/src/passage/ids.rs
M tools/rs/seoul-below/src/passage/kit.rs
M tools/rs/seoul-below/src/passage/mod.rs
M tools/rs/seoul-below/src/passage/names.rs
M tools/rs/seoul-below/src/passage/page.rs
M tools/rs/seoul-below/src/passage/record.rs
M tools/rs/seoul-below/src/passage/section.rs
M tools/rs/seoul-below/src/passage/values.rs
M tools/rs/seoul-below/src/place.rs
M tools/rs/seoul-below/src/shell/ceiling.rs
M tools/rs/seoul-below/src/shell/frame.rs
M tools/rs/seoul-below/src/shell/mod.rs
M tools/rs/seoul-below/src/shell/record.rs
M tools/rs/seoul-below/src/shell/room.rs
M tools/rs/seoul-below/src/shell/wall.rs
M tools/rs/seoul-below/src/slots.rs
M tools/rs/seoul-below/src/tables.rs
M tools/rs/seoul-below/tests/beside.rs
M tools/rs/seoul-below/tests/fit.rs
M tools/rs/seoul-below/tests/fixtures/python_lobby.json
M tools/rs/seoul-below/tests/fixtures/towers.json
M tools/rs/seoul-below/tests/fixtures/unmoved/README.md
M tools/rs/seoul-below/tests/fixtures/unmoved/below_0.luau.txt
M tools/rs/seoul-below/tests/fixtures/unmoved/below_1.luau.txt
M tools/rs/seoul-below/tests/fixtures/unmoved/below_2.luau.txt
M tools/rs/seoul-below/tests/fixtures/unmoved/below_3.luau.txt
M tools/rs/seoul-below/tests/fixtures/unmoved/below_4.luau.txt
M tools/rs/seoul-below/tests/moved.rs
M tools/rs/seoul-below/tests/paging.rs
M tools/rs/seoul-below/tests/parity.rs
M tools/rs/seoul-below/tests/passage.rs
M tools/rs/seoul-below/tests/replace.rs
M tools/rs/seoul-below/tests/unmoved/mod.rs
M tools/rs/seoul-core/Cargo.toml
M tools/rs/seoul-core/oracle/dump_finishes.py
M tools/rs/seoul-core/oracle/dump_seat_datum.py
M tools/rs/seoul-core/src/archive/scene.rs
M tools/rs/seoul-core/src/assemble/columns.rs
M tools/rs/seoul-core/src/assemble/encode.rs
M tools/rs/seoul-core/src/assemble/grouped.rs
M tools/rs/seoul-core/src/assemble/ledger.rs
M tools/rs/seoul-core/src/assemble/mod.rs
M tools/rs/seoul-core/src/assemble/number.rs
M tools/rs/seoul-core/src/compact/hidden.rs
M tools/rs/seoul-core/src/compact/join.rs
M tools/rs/seoul-core/src/compact/mod.rs
M tools/rs/seoul-core/src/consts/drum.rs
M tools/rs/seoul-core/src/consts/edges.rs
M tools/rs/seoul-core/src/consts/forks.rs
M tools/rs/seoul-core/src/consts/kit_refs.rs
M tools/rs/seoul-core/src/consts/mod.rs
M tools/rs/seoul-core/src/consts/needle.rs
M tools/rs/seoul-core/src/consts/plan.rs
M tools/rs/seoul-core/src/consts/production.rs
M tools/rs/seoul-core/src/consts/roof_line.rs
M tools/rs/seoul-core/src/consts/seat.rs
M tools/rs/seoul-core/src/consts/show_runs.rs
M tools/rs/seoul-core/src/consts/skin.rs
M tools/rs/seoul-core/src/consts/source.rs
M tools/rs/seoul-core/src/consts/stadium.rs
M tools/rs/seoul-core/src/consts/towers.rs
M tools/rs/seoul-core/src/consts/wall.rs
M tools/rs/seoul-core/src/consts/wall_lines.rs
M tools/rs/seoul-core/src/decode/split.rs
M tools/rs/seoul-core/src/diff_parts.rs
M tools/rs/seoul-core/src/element.rs
M tools/rs/seoul-core/src/error.rs
M tools/rs/seoul-core/src/facts/envelope.rs
M tools/rs/seoul-core/src/facts/form.rs
M tools/rs/seoul-core/src/facts/joint.rs
M tools/rs/seoul-core/src/facts/member.rs
M tools/rs/seoul-core/src/facts/mod.rs
M tools/rs/seoul-core/src/facts/mouth.rs
M tools/rs/seoul-core/src/facts/outline.rs
M tools/rs/seoul-core/src/facts/peers.rs
M tools/rs/seoul-core/src/facts/production.rs
M tools/rs/seoul-core/src/facts/production/anchors.rs
M tools/rs/seoul-core/src/facts/production/compounds.rs
M tools/rs/seoul-core/src/facts/production/domains.rs
M tools/rs/seoul-core/src/facts/production/fixtures.rs
M tools/rs/seoul-core/src/facts/production/rig.rs
M tools/rs/seoul-core/src/facts/production/show.rs
M tools/rs/seoul-core/src/facts/production/tests.rs
M tools/rs/seoul-core/src/facts/rig.rs
M tools/rs/seoul-core/src/facts/section.rs
M tools/rs/seoul-core/src/facts/shell.rs
M tools/rs/seoul-core/src/facts/spring.rs
M tools/rs/seoul-core/src/facts/stadium.rs
M tools/rs/seoul-core/src/facts/stadium/entrances.rs
M tools/rs/seoul-core/src/facts/stadium/forks.rs
M tools/rs/seoul-core/src/facts/stadium/plan.rs
M tools/rs/seoul-core/src/facts/stadium/stage.rs
M tools/rs/seoul-core/src/facts/stadium/strips.rs
M tools/rs/seoul-core/src/facts/stone.rs
M tools/rs/seoul-core/src/facts/tower_key.rs
M tools/rs/seoul-core/src/facts/truss.rs
M tools/rs/seoul-core/src/facts/zones.rs
M tools/rs/seoul-core/src/finishes/error.rs
M tools/rs/seoul-core/src/finishes/key.rs
M tools/rs/seoul-core/src/finishes/mod.rs
M tools/rs/seoul-core/src/finishes/resolve.rs
M tools/rs/seoul-core/src/finishes/set.rs
M tools/rs/seoul-core/src/finishes/swatch.rs
M tools/rs/seoul-core/src/keepouts.rs
M tools/rs/seoul-core/src/lib.rs
M tools/rs/seoul-core/src/oracle.rs
M tools/rs/seoul-core/src/peers/key.rs
M tools/rs/seoul-core/src/peers/mod.rs
M tools/rs/seoul-core/src/peers/rows.rs
M tools/rs/seoul-core/src/peers/source.rs
M tools/rs/seoul-core/src/peers/towers.rs
M tools/rs/seoul-core/src/rows/detail.rs
M tools/rs/seoul-core/src/rows/house.rs
M tools/rs/seoul-core/src/rows/mod.rs
M tools/rs/seoul-core/src/rows/names.rs
M tools/rs/seoul-core/src/rows/part.rs
M tools/rs/seoul-core/src/rows/schema.rs
M tools/rs/seoul-core/src/rows/value.rs
M tools/rs/seoul-core/src/sources.rs
M tools/rs/seoul-core/src/tolerance.rs
M tools/rs/seoul-core/tests/attr_kinds.rs
M tools/rs/seoul-core/tests/build_scripts.rs
M tools/rs/seoul-core/tests/consts.rs
M tools/rs/seoul-core/tests/datum.rs
M tools/rs/seoul-core/tests/diff_parts.rs
M tools/rs/seoul-core/tests/facts.rs
M tools/rs/seoul-core/tests/facts_stadium.rs
M tools/rs/seoul-core/tests/finishes.rs
M tools/rs/seoul-core/tests/finishes_oracle.rs
M tools/rs/seoul-core/tests/fixtures/finishes.inputs
M tools/rs/seoul-core/tests/fixtures/finishes.json
M tools/rs/seoul-core/tests/fixtures/seat_datum.inputs
M tools/rs/seoul-core/tests/fixtures/seat_datum.json
M tools/rs/seoul-core/tests/grouped.rs
M tools/rs/seoul-core/tests/keepouts.rs
M tools/rs/seoul-core/tests/models_cols.rs
M tools/rs/seoul-core/tests/node.rs
M tools/rs/seoul-core/tests/oracle_inputs.rs
M tools/rs/seoul-core/tests/peers.rs
M tools/rs/seoul-core/tests/rings_and_marks.rs
M tools/rs/seoul-core/tests/roundtrip.rs
M tools/rs/seoul-core/tests/script_keys.rs
M tools/rs/seoul-core/tests/tablet_place_offset.rs
M tools/rs/seoul-facades/.gitignore
M tools/rs/seoul-facades/Cargo.toml
M tools/rs/seoul-facades/data/ceil.rle
M tools/rs/seoul-facades/data/hall_pieces.json
M tools/rs/seoul-facades/data/heads.json
M tools/rs/seoul-facades/data/interface_rows.json
M tools/rs/seoul-facades/data/junction_pieces.json
M tools/rs/seoul-facades/data/park.json
M tools/rs/seoul-facades/data/skycar_pieces.json
M tools/rs/seoul-facades/data/spec.sha256
M tools/rs/seoul-facades/oracle/README.md
M tools/rs/seoul-facades/oracle/export.js
M tools/rs/seoul-facades/oracle/geom.js
M tools/rs/seoul-facades/oracle/harness.js
M tools/rs/seoul-facades/oracle/kernel_ref.js
M tools/rs/seoul-facades/oracle/prims_ref.js
M tools/rs/seoul-facades/oracle/recorder.js
M tools/rs/seoul-facades/oracle/rooms.js
M tools/rs/seoul-facades/oracle/rooms_ref.js
M tools/rs/seoul-facades/oracle/skycar_bays.js
M tools/rs/seoul-facades/oracle/tris.js
M tools/rs/seoul-facades/src/bin/hall_table.rs
M tools/rs/seoul-facades/src/checks/coplanar.rs
M tools/rs/seoul-facades/src/checks/envelope.rs
M tools/rs/seoul-facades/src/checks/grid.rs
M tools/rs/seoul-facades/src/checks/guards.rs
M tools/rs/seoul-facades/src/checks/joint.rs
M tools/rs/seoul-facades/src/checks/junction.rs
M tools/rs/seoul-facades/src/checks/lift_paths.rs
M tools/rs/seoul-facades/src/checks/mod.rs
M tools/rs/seoul-facades/src/checks/study_map.rs
M tools/rs/seoul-facades/src/checks/values.rs
M tools/rs/seoul-facades/src/checks/walks.rs
M tools/rs/seoul-facades/src/error.rs
M tools/rs/seoul-facades/src/facts.rs
M tools/rs/seoul-facades/src/game/ceiling/glow.rs
M tools/rs/seoul-facades/src/game/ceiling/rects.rs
M tools/rs/seoul-facades/src/game/elements.rs
M tools/rs/seoul-facades/src/game/elements/classify.rs
M tools/rs/seoul-facades/src/game/elements/error.rs
M tools/rs/seoul-facades/src/game/elements/slices.rs
M tools/rs/seoul-facades/src/game/fitout.rs
M tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs
M tools/rs/seoul-facades/src/game/fitout/needle_lobby.rs
M tools/rs/seoul-facades/src/game/fitout/needle_sky.rs
M tools/rs/seoul-facades/src/game/fitout/pieces.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_lobby.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk/cart.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk/lay.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk/stool.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk/values.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/kiosk/ware.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/layout.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/pavilion.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/route.rs
M tools/rs/seoul-facades/src/game/fitout/skygate_sky/site.rs
M tools/rs/seoul-facades/src/game/garden_fit.rs
M tools/rs/seoul-facades/src/game/garden_fit/fittings.rs
M tools/rs/seoul-facades/src/game/garden_fit/pavilion.rs
M tools/rs/seoul-facades/src/game/garden_fit/plants.rs
M tools/rs/seoul-facades/src/game/garden_fit/stone.rs
M tools/rs/seoul-facades/src/game/garden_fit/terrace.rs
M tools/rs/seoul-facades/src/game/glazing.rs
M tools/rs/seoul-facades/src/game/glazing/blind.rs
M tools/rs/seoul-facades/src/game/glazing/closer.rs
M tools/rs/seoul-facades/src/game/glazing/loggia.rs
M tools/rs/seoul-facades/src/game/glazing/louvre.rs
M tools/rs/seoul-facades/src/game/glazing/pieces.rs
M tools/rs/seoul-facades/src/game/glazing/seed.rs
M tools/rs/seoul-facades/src/game/glazing/silhouette.rs
M tools/rs/seoul-facades/src/game/glazing/sill.rs
M tools/rs/seoul-facades/src/game/glazing/sink.rs
M tools/rs/seoul-facades/src/game/glazing/transom.rs
M tools/rs/seoul-facades/src/game/glazing/walk.rs
M tools/rs/seoul-facades/src/game/ground.rs
M tools/rs/seoul-facades/src/game/ground/band.rs
M tools/rs/seoul-facades/src/game/ground/check.rs
M tools/rs/seoul-facades/src/game/ground/check/walk.rs
M tools/rs/seoul-facades/src/game/ground/geo.rs
M tools/rs/seoul-facades/src/game/ground/hall.rs
M tools/rs/seoul-facades/src/game/ground/house_hall.rs
M tools/rs/seoul-facades/src/game/ground/joint.rs
M tools/rs/seoul-facades/src/game/ground/legs.rs
M tools/rs/seoul-facades/src/game/ground/stops.rs
M tools/rs/seoul-facades/src/game/hall/classes.rs
M tools/rs/seoul-facades/src/game/hall/detail.rs
M tools/rs/seoul-facades/src/game/hall/detail/corridor.rs
M tools/rs/seoul-facades/src/game/hall/detail/edging.rs
M tools/rs/seoul-facades/src/game/hall/detail/joints.rs
M tools/rs/seoul-facades/src/game/hall/detail/stair.rs
M tools/rs/seoul-facades/src/game/hall/detail/tests.rs
M tools/rs/seoul-facades/src/game/hall/frame.rs
M tools/rs/seoul-facades/src/game/hall/keep.rs
M tools/rs/seoul-facades/src/game/hall/keys.rs
M tools/rs/seoul-facades/src/game/hall/lift.rs
M tools/rs/seoul-facades/src/game/hall/lights.rs
M tools/rs/seoul-facades/src/game/hall/mod.rs
M tools/rs/seoul-facades/src/game/hall/planting.rs
M tools/rs/seoul-facades/src/game/hall/plants/bamboo.rs
M tools/rs/seoul-facades/src/game/hall/plants/maple.rs
M tools/rs/seoul-facades/src/game/hall/plants/mod.rs
M tools/rs/seoul-facades/src/game/hall/plants/moss.rs
M tools/rs/seoul-facades/src/game/hall/plants/pine.rs
M tools/rs/seoul-facades/src/game/hall/plants/rock.rs
M tools/rs/seoul-facades/src/game/hall/plants/tests.rs
M tools/rs/seoul-facades/src/game/hall/plants/zelkova.rs
M tools/rs/seoul-facades/src/game/hall/pond.rs
M tools/rs/seoul-facades/src/game/hall/seats.rs
M tools/rs/seoul-facades/src/game/hall/status.rs
M tools/rs/seoul-facades/src/game/hall/table.rs
M tools/rs/seoul-facades/src/game/hall/tests.rs
M tools/rs/seoul-facades/src/game/junction/bays.rs
M tools/rs/seoul-facades/src/game/junction/braces.rs
M tools/rs/seoul-facades/src/game/junction/ceiling.rs
M tools/rs/seoul-facades/src/game/junction/ceiling_lights.rs
M tools/rs/seoul-facades/src/game/junction/classes.rs
M tools/rs/seoul-facades/src/game/junction/doorways.rs
M tools/rs/seoul-facades/src/game/junction/finish.rs
M tools/rs/seoul-facades/src/game/junction/frame.rs
M tools/rs/seoul-facades/src/game/junction/kerb_head.rs
M tools/rs/seoul-facades/src/game/junction/keys.rs
M tools/rs/seoul-facades/src/game/junction/lights.rs
M tools/rs/seoul-facades/src/game/junction/mod.rs
M tools/rs/seoul-facades/src/game/junction/posts.rs
M tools/rs/seoul-facades/src/game/junction/table.rs
M tools/rs/seoul-facades/src/game/layers.rs
M tools/rs/seoul-facades/src/game/light_face.rs
M tools/rs/seoul-facades/src/game/mod.rs
M tools/rs/seoul-facades/src/game/park.rs
M tools/rs/seoul-facades/src/game/park/guards.rs
M tools/rs/seoul-facades/src/game/park/jeongja.rs
M tools/rs/seoul-facades/src/game/park/lights.rs
M tools/rs/seoul-facades/src/game/park/lobby.rs
M tools/rs/seoul-facades/src/game/park/lobby/hall.rs
M tools/rs/seoul-facades/src/game/park/lobby/layout.rs
M tools/rs/seoul-facades/src/game/park/lobby/names.rs
M tools/rs/seoul-facades/src/game/park/lobby/turn.rs
M tools/rs/seoul-facades/src/game/park/pieces.rs
M tools/rs/seoul-facades/src/game/park/seats.rs
M tools/rs/seoul-facades/src/game/park/solids.rs
M tools/rs/seoul-facades/src/game/park/stairs.rs
M tools/rs/seoul-facades/src/game/park/stones.rs
M tools/rs/seoul-facades/src/game/planting.rs
M tools/rs/seoul-facades/src/game/planting/plants.rs
M tools/rs/seoul-facades/src/game/planting/shapes.rs
M tools/rs/seoul-facades/src/game/planting/stems.rs
M tools/rs/seoul-facades/src/game/played.rs
M tools/rs/seoul-facades/src/game/rooms.rs
M tools/rs/seoul-facades/src/game/rooms/clear.rs
M tools/rs/seoul-facades/src/game/rooms/tone.rs
M tools/rs/seoul-facades/src/game/seal.rs
M tools/rs/seoul-facades/src/game/seal/art.rs
M tools/rs/seoul-facades/src/game/seal/glyphs.rs
M tools/rs/seoul-facades/src/game/show/order.rs
M tools/rs/seoul-facades/src/game/show/play.rs
M tools/rs/seoul-facades/src/game/skycar.rs
M tools/rs/seoul-facades/src/game/skycar/build.rs
M tools/rs/seoul-facades/src/game/skycar/frame.rs
M tools/rs/seoul-facades/src/game/skycar/keep.rs
M tools/rs/seoul-facades/src/game/skycar/marks.rs
M tools/rs/seoul-facades/src/game/skycar/table.rs
M tools/rs/seoul-facades/src/game/skycar/values.rs
M tools/rs/seoul-facades/src/game/trim.rs
M tools/rs/seoul-facades/src/game/trim/bands.rs
M tools/rs/seoul-facades/src/game/trim/eave.rs
M tools/rs/seoul-facades/src/game/trim/lane.rs
M tools/rs/seoul-facades/src/game/trim/lintel.rs
M tools/rs/seoul-facades/src/game/trim/names.rs
M tools/rs/seoul-facades/src/game/trim/rafters.rs
M tools/rs/seoul-facades/src/game/trim/ribs.rs
M tools/rs/seoul-facades/src/game/trim/rolls.rs
M tools/rs/seoul-facades/src/game/trim/rows.rs
M tools/rs/seoul-facades/src/game/trim/solids.rs
M tools/rs/seoul-facades/src/ground/interface.rs
M tools/rs/seoul-facades/src/ground/interface/copied.rs
M tools/rs/seoul-facades/src/ground/interface/error.rs
M tools/rs/seoul-facades/src/ground/interface/neck.rs
M tools/rs/seoul-facades/src/ground/interface/pilaster.rs
M tools/rs/seoul-facades/src/ground/interface/plumb.rs
M tools/rs/seoul-facades/src/ground/mod.rs
M tools/rs/seoul-facades/src/keep/column.rs
M tools/rs/seoul-facades/src/keep/error.rs
M tools/rs/seoul-facades/src/keep/mod.rs
M tools/rs/seoul-facades/src/keep/peers.rs
M tools/rs/seoul-facades/src/keep/plate.rs
M tools/rs/seoul-facades/src/keep/rig.rs
M tools/rs/seoul-facades/src/keep/stadium.rs
M tools/rs/seoul-facades/src/lib.rs
M tools/rs/seoul-facades/src/lower/boxes.rs
M tools/rs/seoul-facades/src/lower/error.rs
M tools/rs/seoul-facades/src/lower/finish.rs
M tools/rs/seoul-facades/src/lower/limits.rs
M tools/rs/seoul-facades/src/lower/mod.rs
M tools/rs/seoul-facades/src/lower/opening.rs
M tools/rs/seoul-facades/src/lower/place.rs
M tools/rs/seoul-facades/src/lower/prism.rs
M tools/rs/seoul-facades/src/lower/report.rs
M tools/rs/seoul-facades/src/lower/ring.rs
M tools/rs/seoul-facades/src/lower/route.rs
M tools/rs/seoul-facades/src/lower/row.rs
M tools/rs/seoul-facades/src/lower/set_back.rs
M tools/rs/seoul-facades/src/lower/solid.rs
M tools/rs/seoul-facades/src/names.rs
M tools/rs/seoul-facades/src/names/checks.rs
M tools/rs/seoul-facades/src/names/detail.rs
M tools/rs/seoul-facades/src/names/doors.rs
M tools/rs/seoul-facades/src/names/element.rs
M tools/rs/seoul-facades/src/names/mat.rs
M tools/rs/seoul-facades/src/names/source.rs
M tools/rs/seoul-facades/src/names/tower.rs
M tools/rs/seoul-facades/src/page/diff.rs
M tools/rs/seoul-facades/src/page/groups.rs
M tools/rs/seoul-facades/src/page/hooks.rs
M tools/rs/seoul-facades/src/run/error.rs
M tools/rs/seoul-facades/src/run/floors.rs
M tools/rs/seoul-facades/src/run/lifts.rs
M tools/rs/seoul-facades/src/run/openings.rs
M tools/rs/seoul-facades/src/run/park.rs
M tools/rs/seoul-facades/src/run/stage1.rs
M tools/rs/seoul-facades/src/study/ceiling.rs
M tools/rs/seoul-facades/src/study/fbox.rs
M tools/rs/seoul-facades/src/study/gate.rs
M tools/rs/seoul-facades/src/study/gate/frames.rs
M tools/rs/seoul-facades/src/study/gate/furniture.rs
M tools/rs/seoul-facades/src/study/gate/lift_stop.rs
M tools/rs/seoul-facades/src/study/gate/lintel.rs
M tools/rs/seoul-facades/src/study/gate/segment.rs
M tools/rs/seoul-facades/src/study/gate/segs.rs
M tools/rs/seoul-facades/src/study/gate/sites.rs
M tools/rs/seoul-facades/src/study/gate/terrace.rs
M tools/rs/seoul-facades/src/study/gust.rs
M tools/rs/seoul-facades/src/study/gust/block.rs
M tools/rs/seoul-facades/src/study/gust/blocks.rs
M tools/rs/seoul-facades/src/study/gust/junction.rs
M tools/rs/seoul-facades/src/study/gust/sites.rs
M tools/rs/seoul-facades/src/study/gust/tier.rs
M tools/rs/seoul-facades/src/study/jsmath.rs
M tools/rs/seoul-facades/src/study/mat4.rs
M tools/rs/seoul-facades/src/study/mod.rs
M tools/rs/seoul-facades/src/study/needle.rs
M tools/rs/seoul-facades/src/study/needle/bays.rs
M tools/rs/seoul-facades/src/study/needle/course.rs
M tools/rs/seoul-facades/src/study/needle/crown.rs
M tools/rs/seoul-facades/src/study/needle/fin.rs
M tools/rs/seoul-facades/src/study/needle/foot.rs
M tools/rs/seoul-facades/src/study/needle/shaft.rs
M tools/rs/seoul-facades/src/study/needle/sites.rs
M tools/rs/seoul-facades/src/study/park.rs
M tools/rs/seoul-facades/src/study/park/data.rs
M tools/rs/seoul-facades/src/study/park/ground.rs
M tools/rs/seoul-facades/src/study/park/jeongja.rs
M tools/rs/seoul-facades/src/study/park/planting.rs
M tools/rs/seoul-facades/src/study/pieces/bars.rs
M tools/rs/seoul-facades/src/study/pieces/collar.rs
M tools/rs/seoul-facades/src/study/pieces/mod.rs
M tools/rs/seoul-facades/src/study/pieces/profiles.rs
M tools/rs/seoul-facades/src/study/pieces/recess.rs
M tools/rs/seoul-facades/src/study/pieces/seat.rs
M tools/rs/seoul-facades/src/study/pieces/seat/casing.rs
M tools/rs/seoul-facades/src/study/pieces/seat/face.rs
M tools/rs/seoul-facades/src/study/pieces/seat/jamb.rs
M tools/rs/seoul-facades/src/study/pieces/seat/shaft.rs
M tools/rs/seoul-facades/src/study/pieces/stop.rs
M tools/rs/seoul-facades/src/study/pieces/terrace.rs
M tools/rs/seoul-facades/src/study/poly.rs
M tools/rs/seoul-facades/src/study/prim.rs
M tools/rs/seoul-facades/src/study/prism.rs
M tools/rs/seoul-facades/src/study/quad.rs
M tools/rs/seoul-facades/src/study/ring.rs
M tools/rs/seoul-facades/src/study/rng.rs
M tools/rs/seoul-facades/src/study/rooms.rs
M tools/rs/seoul-facades/src/study/rooms/faces.rs
M tools/rs/seoul-facades/src/study/site.rs
M tools/rs/seoul-facades/src/study/site/bay.rs
M tools/rs/seoul-facades/src/study/tower.rs
M tools/rs/seoul-facades/tests/ceiling.rs
M tools/rs/seoul-facades/tests/checks_joint.rs
M tools/rs/seoul-facades/tests/checks_planted.rs
M tools/rs/seoul-facades/tests/fitout_pieces.rs
M tools/rs/seoul-facades/tests/fitout_skygate_sky.rs
M tools/rs/seoul-facades/tests/fixtures.rs
M tools/rs/seoul-facades/tests/fixtures/game_seal_glyphs.json
M tools/rs/seoul-facades/tests/fixtures/gate.json
M tools/rs/seoul-facades/tests/fixtures/gust.json
M tools/rs/seoul-facades/tests/fixtures/kernel_mat4.json
M tools/rs/seoul-facades/tests/fixtures/kernel_math.json
M tools/rs/seoul-facades/tests/fixtures/kernel_poly.json
M tools/rs/seoul-facades/tests/fixtures/kernel_rng.json
M tools/rs/seoul-facades/tests/fixtures/lift_stops_today.json
M tools/rs/seoul-facades/tests/fixtures/needle.json
M tools/rs/seoul-facades/tests/fixtures/prims_ref.json
M tools/rs/seoul-facades/tests/fixtures/python_unused_page.txt
M tools/rs/seoul-facades/tests/fixtures/rig_envelopes.json
M tools/rs/seoul-facades/tests/fixtures/rooms.json
M tools/rs/seoul-facades/tests/fixtures/rooms_faces.json
M tools/rs/seoul-facades/tests/fixtures/sky-car-lens-recipes.json
M tools/rs/seoul-facades/tests/game_ceiling.rs
M tools/rs/seoul-facades/tests/game_elements.rs
M tools/rs/seoul-facades/tests/game_elements_towers.rs
M tools/rs/seoul-facades/tests/game_finishes.rs
M tools/rs/seoul-facades/tests/game_garden_fit.rs
M tools/rs/seoul-facades/tests/game_garden_rebuilt.rs
M tools/rs/seoul-facades/tests/game_glazing.rs
M tools/rs/seoul-facades/tests/game_glazing_towers.rs
M tools/rs/seoul-facades/tests/game_ground.rs
M tools/rs/seoul-facades/tests/game_house_hall.rs
M tools/rs/seoul-facades/tests/game_junction.rs
M tools/rs/seoul-facades/tests/game_junction_checks.rs
M tools/rs/seoul-facades/tests/game_junction_table.rs
M tools/rs/seoul-facades/tests/game_light_faces.rs
M tools/rs/seoul-facades/tests/game_merge.rs
M tools/rs/seoul-facades/tests/game_park.rs
M tools/rs/seoul-facades/tests/game_park_support/grid.rs
M tools/rs/seoul-facades/tests/game_park_support/mod.rs
M tools/rs/seoul-facades/tests/game_park_walk.rs
M tools/rs/seoul-facades/tests/game_planting.rs
M tools/rs/seoul-facades/tests/game_rooms.rs
M tools/rs/seoul-facades/tests/game_rooms_towers.rs
M tools/rs/seoul-facades/tests/game_seal.rs
M tools/rs/seoul-facades/tests/game_show.rs
M tools/rs/seoul-facades/tests/game_skycar.rs
M tools/rs/seoul-facades/tests/game_skycar_clearance.rs
M tools/rs/seoul-facades/tests/game_skycar_hall.rs
M tools/rs/seoul-facades/tests/game_skycar_park.rs
M tools/rs/seoul-facades/tests/game_skycar_park_walk.rs
M tools/rs/seoul-facades/tests/game_skycar_table.rs
M tools/rs/seoul-facades/tests/game_trim.rs
M tools/rs/seoul-facades/tests/garden_constants.rs
M tools/rs/seoul-facades/tests/gate.rs
M tools/rs/seoul-facades/tests/grade_hall.rs
M tools/rs/seoul-facades/tests/ground_support/mod.rs
M tools/rs/seoul-facades/tests/gust.rs
M tools/rs/seoul-facades/tests/gust_ring_kit.rs
M tools/rs/seoul-facades/tests/heads_fact.rs
M tools/rs/seoul-facades/tests/interface_copied.rs
M tools/rs/seoul-facades/tests/interface_parity.rs
M tools/rs/seoul-facades/tests/interface_support/mod.rs
M tools/rs/seoul-facades/tests/keep_peers.rs
M tools/rs/seoul-facades/tests/keep_plate.rs
M tools/rs/seoul-facades/tests/kernel_poly.rs
M tools/rs/seoul-facades/tests/kernel_ref.rs
M tools/rs/seoul-facades/tests/kernel_rooms.rs
M tools/rs/seoul-facades/tests/lower_cover.rs
M tools/rs/seoul-facades/tests/lower_finish.rs
M tools/rs/seoul-facades/tests/lower_report.rs
M tools/rs/seoul-facades/tests/lower_set_back.rs
M tools/rs/seoul-facades/tests/needle.rs
M tools/rs/seoul-facades/tests/oracle_sample.rs
M tools/rs/seoul-facades/tests/page_door_leaves.rs
M tools/rs/seoul-facades/tests/page_park_hooks.rs
M tools/rs/seoul-facades/tests/page_park_plan.rs
M tools/rs/seoul-facades/tests/page_show_plan.rs
M tools/rs/seoul-facades/tests/park.rs
M tools/rs/seoul-facades/tests/prims/mod.rs
M tools/rs/seoul-facades/tests/prims_records.rs
M tools/rs/seoul-facades/tests/prims_ref.rs
M tools/rs/seoul-facades/tests/prims_site.rs
M tools/rs/seoul-facades/tests/prims_tags.rs
M tools/rs/seoul-facades/tests/rig_page.rs
M tools/rs/seoul-facades/tests/rooms_faces.rs
M tools/rs/seoul-facades/tests/sample/csv.rs
M tools/rs/seoul-facades/tests/sample/mod.rs
M tools/rs/seoul-facades/tests/sample/study.rs
M tools/rs/seoul-facades/tests/sample/write.rs
M tools/rs/seoul-facades/tests/support/mod.rs
M tools/rs/seoul-facades/tests/support/parity.rs
M tools/rs/seoul-production/Cargo.toml
M tools/rs/seoul-production/build.rs
M tools/rs/seoul-production/oracle/dump_rig_envelopes.py
M tools/rs/seoul-production/src/anchors.rs
M tools/rs/seoul-production/src/checks/compounds.rs
M tools/rs/seoul-production/src/checks/fixtures.rs
M tools/rs/seoul-production/src/checks/mod.rs
M tools/rs/seoul-production/src/checks/rig.rs
M tools/rs/seoul-production/src/checks/section.rs
M tools/rs/seoul-production/src/checks/strips.rs
M tools/rs/seoul-production/src/client.rs
M tools/rs/seoul-production/src/compound_index.rs
M tools/rs/seoul-production/src/compounds/cabinets.rs
M tools/rs/seoul-production/src/compounds/detail.rs
M tools/rs/seoul-production/src/compounds/fence.rs
M tools/rs/seoul-production/src/compounds/floor.rs
M tools/rs/seoul-production/src/compounds/gate.rs
M tools/rs/seoul-production/src/compounds/ground.rs
M tools/rs/seoul-production/src/compounds/ladder.rs
M tools/rs/seoul-production/src/compounds/mod.rs
M tools/rs/seoul-production/src/compounds/pieces.rs
M tools/rs/seoul-production/src/compounds/plan.rs
M tools/rs/seoul-production/src/compounds/pylon.rs
M tools/rs/seoul-production/src/compounds/rows.rs
M tools/rs/seoul-production/src/compounds/table.rs
M tools/rs/seoul-production/src/compounds/writer.rs
M tools/rs/seoul-production/src/detail.rs
M tools/rs/seoul-production/src/error.rs
M tools/rs/seoul-production/src/fixtures/geom.rs
M tools/rs/seoul-production/src/fixtures/heads.rs
M tools/rs/seoul-production/src/fixtures/laser.rs
M tools/rs/seoul-production/src/fixtures/mod.rs
M tools/rs/seoul-production/src/fixtures/model.rs
M tools/rs/seoul-production/src/frame/beam.rs
M tools/rs/seoul-production/src/frame/column.rs
M tools/rs/seoul-production/src/frame/cross.rs
M tools/rs/seoul-production/src/frame/footing.rs
M tools/rs/seoul-production/src/frame/hanger.rs
M tools/rs/seoul-production/src/frame/mod.rs
M tools/rs/seoul-production/src/frame/pa.rs
M tools/rs/seoul-production/src/frame/ring.rs
M tools/rs/seoul-production/src/lib.rs
M tools/rs/seoul-production/src/lines/mod.rs
M tools/rs/seoul-production/src/lines/posts.rs
M tools/rs/seoul-production/src/lines/ring_lines.rs
M tools/rs/seoul-production/src/lines/strips.rs
M tools/rs/seoul-production/src/names/ids.rs
M tools/rs/seoul-production/src/names/keepout.rs
M tools/rs/seoul-production/src/names/kinds.rs
M tools/rs/seoul-production/src/names/mod.rs
M tools/rs/seoul-production/src/names/rows.rs
M tools/rs/seoul-production/src/node.rs
M tools/rs/seoul-production/src/nodes.rs
M tools/rs/seoul-production/src/portal.rs
M tools/rs/seoul-production/src/register.rs
M tools/rs/seoul-production/src/rig/cross.rs
M tools/rs/seoul-production/src/rig/hangers.rs
M tools/rs/seoul-production/src/rig/mod.rs
M tools/rs/seoul-production/src/rig/pa.rs
M tools/rs/seoul-production/src/rig/rams.rs
M tools/rs/seoul-production/src/rig/rings.rs
M tools/rs/seoul-production/src/risers.rs
M tools/rs/seoul-production/src/section.rs
M tools/rs/seoul-production/src/show/emitters.rs
M tools/rs/seoul-production/src/show/fixturelist.rs
M tools/rs/seoul-production/src/show/laserrows.rs
M tools/rs/seoul-production/src/show/lasers.rs
M tools/rs/seoul-production/src/show/mod.rs
M tools/rs/seoul-production/src/show/monitors.rs
M tools/rs/seoul-production/src/show/spots.rs
M tools/rs/seoul-production/tests/compounds_drift.rs
M tools/rs/seoul-production/tests/compounds_nodes.rs
M tools/rs/seoul-production/tests/compounds_page.rs
M tools/rs/seoul-production/tests/drift.rs
M tools/rs/seoul-production/tests/fixtures/kit_inputs.txt
M tools/rs/seoul-production/tests/fixtures/rig_envelopes.inputs
M tools/rs/seoul-production/tests/fixtures/rig_envelopes.json
M tools/rs/seoul-production/tests/hangers_page.rs
M tools/rs/seoul-production/tests/oracle.rs
M tools/rs/seoul-production/tests/portal_page.rs
M tools/rs/seoul-production/tests/real_archive.rs
M tools/rs/seoul-production/tests/rig/mod.rs
M tools/rs/seoul-production/tests/rig_nodes.rs
M tools/rs/seoul-production/tests/rig_page.rs
M tools/rs/seoul-production/tests/skeleton.rs
M tools/rs/seoul-production/tests/support/mod.rs
M tools/rs/seoul-roof/Cargo.toml
M tools/rs/seoul-roof/build.rs
M tools/rs/seoul-roof/oracle/dump_edges.py
M tools/rs/seoul-roof/oracle/dump_joint.py
M tools/rs/seoul-roof/oracle/dump_lattice.py
M tools/rs/seoul-roof/oracle/dump_p11.py
M tools/rs/seoul-roof/oracle/dump_primaries.py
M tools/rs/seoul-roof/oracle/dump_ribframes.py
M tools/rs/seoul-roof/oracle/dump_ribparts.py
M tools/rs/seoul-roof/oracle/dump_spines.py
M tools/rs/seoul-roof/oracle/sample_joint.py
M tools/rs/seoul-roof/oracle/sample_ribframes.py
M tools/rs/seoul-roof/oracle/sample_ribparts.py
M tools/rs/seoul-roof/src/checks/mod.rs
M tools/rs/seoul-roof/src/deck/bays.rs
M tools/rs/seoul-roof/src/deck/board.rs
M tools/rs/seoul-roof/src/deck/consts.rs
M tools/rs/seoul-roof/src/deck/cover.rs
M tools/rs/seoul-roof/src/deck/fit.rs
M tools/rs/seoul-roof/src/deck/joints.rs
M tools/rs/seoul-roof/src/deck/lay.rs
M tools/rs/seoul-roof/src/deck/lift.rs
M tools/rs/seoul-roof/src/deck/mod.rs
M tools/rs/seoul-roof/src/deck/pieces.rs
M tools/rs/seoul-roof/src/deck/run.rs
M tools/rs/seoul-roof/src/deck/window.rs
M tools/rs/seoul-roof/src/edges/arrival.rs
M tools/rs/seoul-roof/src/edges/checks.rs
M tools/rs/seoul-roof/src/edges/chords.rs
M tools/rs/seoul-roof/src/edges/clip.rs
M tools/rs/seoul-roof/src/edges/consts.rs
M tools/rs/seoul-roof/src/edges/emit.rs
M tools/rs/seoul-roof/src/edges/ends.rs
M tools/rs/seoul-roof/src/edges/error.rs
M tools/rs/seoul-roof/src/edges/frames.rs
M tools/rs/seoul-roof/src/edges/lights.rs
M tools/rs/seoul-roof/src/edges/line.rs
M tools/rs/seoul-roof/src/edges/lineband.rs
M tools/rs/seoul-roof/src/edges/mod.rs
M tools/rs/seoul-roof/src/edges/mouth.rs
M tools/rs/seoul-roof/src/edges/nodes.rs
M tools/rs/seoul-roof/src/edges/pieces.rs
M tools/rs/seoul-roof/src/edges/tower.rs
M tools/rs/seoul-roof/src/edges/uplights.rs
M tools/rs/seoul-roof/src/edges/vecs.rs
M tools/rs/seoul-roof/src/element.rs
M tools/rs/seoul-roof/src/envelopes.rs
M tools/rs/seoul-roof/src/envelopes/tiles.rs
M tools/rs/seoul-roof/src/error.rs
M tools/rs/seoul-roof/src/joint/bar.rs
M tools/rs/seoul-roof/src/joint/clear.rs
M tools/rs/seoul-roof/src/joint/corner.rs
M tools/rs/seoul-roof/src/joint/mitre.rs
M tools/rs/seoul-roof/src/joint/mod.rs
M tools/rs/seoul-roof/src/joint/turn.rs
M tools/rs/seoul-roof/src/joint/wedge.rs
M tools/rs/seoul-roof/src/lattice/crossings.rs
M tools/rs/seoul-roof/src/lattice/lines.rs
M tools/rs/seoul-roof/src/lattice/mod.rs
M tools/rs/seoul-roof/src/lib.rs
M tools/rs/seoul-roof/src/names/ids.rs
M tools/rs/seoul-roof/src/names/keepout.rs
M tools/rs/seoul-roof/src/names/kinds.rs
M tools/rs/seoul-roof/src/names/mod.rs
M tools/rs/seoul-roof/src/names/peers.rs
M tools/rs/seoul-roof/src/names/rows.rs
M tools/rs/seoul-roof/src/node.rs
M tools/rs/seoul-roof/src/peers.rs
M tools/rs/seoul-roof/src/peers/rows.rs
M tools/rs/seoul-roof/src/peers/source.rs
M tools/rs/seoul-roof/src/peers/tables.rs
M tools/rs/seoul-roof/src/peers/value.rs
M tools/rs/seoul-roof/src/primaries/band.rs
M tools/rs/seoul-roof/src/primaries/edge.rs
M tools/rs/seoul-roof/src/primaries/envelope.rs
M tools/rs/seoul-roof/src/primaries/error.rs
M tools/rs/seoul-roof/src/primaries/keepoff.rs
M tools/rs/seoul-roof/src/primaries/mod.rs
M tools/rs/seoul-roof/src/primaries/offset.rs
M tools/rs/seoul-roof/src/primaries/plan.rs
M tools/rs/seoul-roof/src/primaries/seat.rs
M tools/rs/seoul-roof/src/primaries/slot.rs
M tools/rs/seoul-roof/src/primaries/tower.rs
M tools/rs/seoul-roof/src/primaries/trusses.rs
M tools/rs/seoul-roof/src/register.rs
M tools/rs/seoul-roof/src/ribs/cross.rs
M tools/rs/seoul-roof/src/ribs/cross_lay.rs
M tools/rs/seoul-roof/src/ribs/cross_lobe.rs
M tools/rs/seoul-roof/src/ribs/cross_piece.rs
M tools/rs/seoul-roof/src/ribs/face.rs
M tools/rs/seoul-roof/src/ribs/follow.rs
M tools/rs/seoul-roof/src/ribs/frames.rs
M tools/rs/seoul-roof/src/ribs/lay.rs
M tools/rs/seoul-roof/src/ribs/members.rs
M tools/rs/seoul-roof/src/ribs/mod.rs
M tools/rs/seoul-roof/src/ribs/nodes.rs
M tools/rs/seoul-roof/src/ribs/parts.rs
M tools/rs/seoul-roof/src/ribs/pieces.rs
M tools/rs/seoul-roof/src/ribs/reads.rs
M tools/rs/seoul-roof/src/ribs/reserve.rs
M tools/rs/seoul-roof/src/ribs/rib.rs
M tools/rs/seoul-roof/src/ribs/runs.rs
M tools/rs/seoul-roof/src/ribs/stations.rs
M tools/rs/seoul-roof/src/ribs/stop.rs
M tools/rs/seoul-roof/src/skin/accept.rs
M tools/rs/seoul-roof/src/skin/bay.rs
M tools/rs/seoul-roof/src/skin/capping.rs
M tools/rs/seoul-roof/src/skin/caps.rs
M tools/rs/seoul-roof/src/skin/cells.rs
M tools/rs/seoul-roof/src/skin/chain.rs
M tools/rs/seoul-roof/src/skin/consts.rs
M tools/rs/seoul-roof/src/skin/corner.rs
M tools/rs/seoul-roof/src/skin/courses.rs
M tools/rs/seoul-roof/src/skin/crown.rs
M tools/rs/seoul-roof/src/skin/domain.rs
M tools/rs/seoul-roof/src/skin/lay.rs
M tools/rs/seoul-roof/src/skin/laying.rs
M tools/rs/seoul-roof/src/skin/mod.rs
M tools/rs/seoul-roof/src/skin/piece.rs
M tools/rs/seoul-roof/src/skin/plate.rs
M tools/rs/seoul-roof/src/skin/seam.rs
M tools/rs/seoul-roof/src/skin/stretch.rs
M tools/rs/seoul-roof/src/skin/strip.rs
M tools/rs/seoul-roof/src/spines/consts.rs
M tools/rs/seoul-roof/src/spines/crown.rs
M tools/rs/seoul-roof/src/spines/curve.rs
M tools/rs/seoul-roof/src/spines/error.rs
M tools/rs/seoul-roof/src/spines/layout.rs
M tools/rs/seoul-roof/src/spines/mod.rs
M tools/rs/seoul-roof/src/spines/pieces.rs
M tools/rs/seoul-roof/src/spines/solids.rs
M tools/rs/seoul-roof/src/spines/spine.rs
M tools/rs/seoul-roof/src/spines/web.rs
M tools/rs/seoul-roof/src/spines/write.rs
M tools/rs/seoul-roof/src/tower_offset.rs
M tools/rs/seoul-roof/tests/deck/mod.rs
M tools/rs/seoul-roof/tests/deck_consts.rs
M tools/rs/seoul-roof/tests/deck_oracle.rs
M tools/rs/seoul-roof/tests/deck_rules.rs
M tools/rs/seoul-roof/tests/edges_dump/mod.rs
M tools/rs/seoul-roof/tests/edges_dump/rows.rs
M tools/rs/seoul-roof/tests/edges_oracle.rs
M tools/rs/seoul-roof/tests/edges_rules.rs
M tools/rs/seoul-roof/tests/fixtures/edges.inputs
M tools/rs/seoul-roof/tests/fixtures/edges.json
M tools/rs/seoul-roof/tests/fixtures/joint.inputs
M tools/rs/seoul-roof/tests/fixtures/joint.json
M tools/rs/seoul-roof/tests/fixtures/lattice.inputs
M tools/rs/seoul-roof/tests/fixtures/lattice.json
M tools/rs/seoul-roof/tests/fixtures/p11.inputs
M tools/rs/seoul-roof/tests/fixtures/p11.json
M tools/rs/seoul-roof/tests/fixtures/primaries.inputs
M tools/rs/seoul-roof/tests/fixtures/primaries.json
M tools/rs/seoul-roof/tests/fixtures/ribframes.inputs
M tools/rs/seoul-roof/tests/fixtures/ribframes.json
M tools/rs/seoul-roof/tests/fixtures/ribparts.inputs
M tools/rs/seoul-roof/tests/fixtures/ribparts.json
M tools/rs/seoul-roof/tests/fixtures/spines.inputs
M tools/rs/seoul-roof/tests/fixtures/spines.json
M tools/rs/seoul-roof/tests/joint_consts.rs
M tools/rs/seoul-roof/tests/joint_corner.rs
M tools/rs/seoul-roof/tests/joint_oracle.rs
M tools/rs/seoul-roof/tests/joint_wedge.rs
M tools/rs/seoul-roof/tests/lattice/mod.rs
M tools/rs/seoul-roof/tests/lattice_consts.rs
M tools/rs/seoul-roof/tests/lattice_oracle.rs
M tools/rs/seoul-roof/tests/mouth_page.rs
M tools/rs/seoul-roof/tests/p11_drift.rs
M tools/rs/seoul-roof/tests/p11_oracle.rs
M tools/rs/seoul-roof/tests/peers.rs
M tools/rs/seoul-roof/tests/primaries_oracle.rs
M tools/rs/seoul-roof/tests/reader/mod.rs
M tools/rs/seoul-roof/tests/ribframes_oracle.rs
M tools/rs/seoul-roof/tests/ribparts_consts.rs
M tools/rs/seoul-roof/tests/ribparts_lattice.rs
M tools/rs/seoul-roof/tests/ribparts_oracle.rs
M tools/rs/seoul-roof/tests/ribs_consts.rs
M tools/rs/seoul-roof/tests/rise.rs
M tools/rs/seoul-roof/tests/skeleton.rs
M tools/rs/seoul-roof/tests/skin/mod.rs
M tools/rs/seoul-roof/tests/skin_gate.rs
M tools/rs/seoul-roof/tests/skin_oracle.rs
M tools/rs/seoul-roof/tests/skin_parity.rs
M tools/rs/seoul-roof/tests/spines/mod.rs
M tools/rs/seoul-roof/tests/spines_consts.rs
M tools/rs/seoul-roof/tests/spines_nodes.rs
M tools/rs/seoul-roof/tests/spines_oracle.rs
M tools/rs/seoul-roof/tests/support/mod.rs
M tools/rs/seoul-roof/tests/support/roof_page.rs
M tools/rs/seoul-roofshell/Cargo.toml
M tools/rs/seoul-roofshell/oracle/dump_shell.py
M tools/rs/seoul-roofshell/oracle/sample_shell.py
M tools/rs/seoul-roofshell/src/consts.rs
M tools/rs/seoul-roofshell/src/creases.rs
M tools/rs/seoul-roofshell/src/error.rs
M tools/rs/seoul-roofshell/src/eval.rs
M tools/rs/seoul-roofshell/src/fan.rs
M tools/rs/seoul-roofshell/src/lines.rs
M tools/rs/seoul-roofshell/src/plane.rs
M tools/rs/seoul-roofshell/src/slides.rs
M tools/rs/seoul-roofshell/src/turn.rs
M tools/rs/seoul-roofshell/src/window.rs
M tools/rs/seoul-roofshell/tests/common/mod.rs
M tools/rs/seoul-roofshell/tests/drift.rs
M tools/rs/seoul-roofshell/tests/fixtures/shell.inputs
M tools/rs/seoul-roofshell/tests/fixtures/shell.json
M tools/rs/seoul-roofshell/tests/oracle.rs
M tools/rs/seoul-roofshell/tests/slides.rs
M tools/rs/seoul-site/.gitignore
M tools/rs/seoul-site/Cargo.toml
M tools/rs/seoul-site/build.rs
M tools/rs/seoul-site/src/checks/coverage.rs
M tools/rs/seoul-site/src/checks/district.rs
M tools/rs/seoul-site/src/checks/frames.rs
M tools/rs/seoul-site/src/checks/geo.rs
M tools/rs/seoul-site/src/checks/index.rs
M tools/rs/seoul-site/src/checks/outcome.rs
M tools/rs/seoul-site/src/checks/owners.rs
M tools/rs/seoul-site/src/checks/page.rs
M tools/rs/seoul-site/src/checks/ramp.rs
M tools/rs/seoul-site/src/checks/road.rs
M tools/rs/seoul-site/src/checks/routes.rs
M tools/rs/seoul-site/src/checks/subject.rs
M tools/rs/seoul-site/src/checks/walk.rs
M tools/rs/seoul-site/src/checks/yard.rs
M tools/rs/seoul-site/src/consts/base.rs
M tools/rs/seoul-site/src/consts/checks.rs
M tools/rs/seoul-site/src/consts/court.rs
M tools/rs/seoul-site/src/consts/district.rs
M tools/rs/seoul-site/src/consts/entry.rs
M tools/rs/seoul-site/src/consts/geom.rs
M tools/rs/seoul-site/src/consts/landscape.rs
M tools/rs/seoul-site/src/consts/mod.rs
M tools/rs/seoul-site/src/consts/site.rs
M tools/rs/seoul-site/src/diff.rs
M tools/rs/seoul-site/src/diff/stage_b.rs
M tools/rs/seoul-site/src/error.rs
M tools/rs/seoul-site/src/facts.rs
M tools/rs/seoul-site/src/fills/approach.rs
M tools/rs/seoul-site/src/fills/apron.rs
M tools/rs/seoul-site/src/fills/apron/sweep.rs
M tools/rs/seoul-site/src/fills/cut.rs
M tools/rs/seoul-site/src/fills/entrance_court.rs
M tools/rs/seoul-site/src/fills/entrance_court/axis.rs
M tools/rs/seoul-site/src/fills/entrance_court/edge.rs
M tools/rs/seoul-site/src/fills/entrance_court/furnish.rs
M tools/rs/seoul-site/src/fills/entry.rs
M tools/rs/seoul-site/src/fills/entry/marks.rs
M tools/rs/seoul-site/src/fills/entry/paving.rs
M tools/rs/seoul-site/src/fills/entry/totem.rs
M tools/rs/seoul-site/src/fills/exit.rs
M tools/rs/seoul-site/src/fills/face_kerb.rs
M tools/rs/seoul-site/src/fills/footpath.rs
M tools/rs/seoul-site/src/fills/footpath/links.rs
M tools/rs/seoul-site/src/fills/footpath/north.rs
M tools/rs/seoul-site/src/fills/footpath/yard.rs
M tools/rs/seoul-site/src/fills/forecourt.rs
M tools/rs/seoul-site/src/fills/frames.rs
M tools/rs/seoul-site/src/fills/frames/kerb.rs
M tools/rs/seoul-site/src/fills/frames/rail.rs
M tools/rs/seoul-site/src/fills/lawn.rs
M tools/rs/seoul-site/src/fills/lawn/ground.rs
M tools/rs/seoul-site/src/fills/lawn/strips.rs
M tools/rs/seoul-site/src/fills/mod.rs
M tools/rs/seoul-site/src/fills/out.rs
M tools/rs/seoul-site/src/fills/out/wedge.rs
M tools/rs/seoul-site/src/fills/plaza.rs
M tools/rs/seoul-site/src/fills/service_head.rs
M tools/rs/seoul-site/src/fills/service_head/path.rs
M tools/rs/seoul-site/src/fills/service_head/top.rs
M tools/rs/seoul-site/src/fills/service_head/walls.rs
M tools/rs/seoul-site/src/fills/walk.rs
M tools/rs/seoul-site/src/fills/yard/booth.rs
M tools/rs/seoul-site/src/inputs/district/keys.rs
M tools/rs/seoul-site/src/inputs/district/plates.rs
M tools/rs/seoul-site/src/inputs/district/streets.rs
M tools/rs/seoul-site/src/inputs/district_block.rs
M tools/rs/seoul-site/src/inputs/mod.rs
M tools/rs/seoul-site/src/inputs/openings.rs
M tools/rs/seoul-site/src/inputs/read.rs
M tools/rs/seoul-site/src/inputs/towers_facts.rs
M tools/rs/seoul-site/src/lib.rs
M tools/rs/seoul-site/src/names/ids.rs
M tools/rs/seoul-site/src/names/keepout.rs
M tools/rs/seoul-site/src/names/kinds.rs
M tools/rs/seoul-site/src/names/mod.rs
M tools/rs/seoul-site/src/names/rows.rs
M tools/rs/seoul-site/src/node.rs
M tools/rs/seoul-site/src/oracle.rs
M tools/rs/seoul-site/src/pieces/ground.rs
M tools/rs/seoul-site/src/pieces/kinds.rs
M tools/rs/seoul-site/src/pieces/mod.rs
M tools/rs/seoul-site/src/pieces/path_lamps.rs
M tools/rs/seoul-site/src/pieces/ring_furniture.rs
M tools/rs/seoul-site/src/pieces/ring_furniture/arcs.rs
M tools/rs/seoul-site/src/primaries/drum.rs
M tools/rs/seoul-site/src/primaries/footprint.rs
M tools/rs/seoul-site/src/primaries/footprint/cut.rs
M tools/rs/seoul-site/src/primaries/footprint/facades.rs
M tools/rs/seoul-site/src/primaries/footprint/hull.rs
M tools/rs/seoul-site/src/primaries/footprint/raft.rs
M tools/rs/seoul-site/src/primaries/frame.rs
M tools/rs/seoul-site/src/primaries/frame/doors.rs
M tools/rs/seoul-site/src/primaries/frame/east.rs
M tools/rs/seoul-site/src/primaries/frame/north.rs
M tools/rs/seoul-site/src/primaries/frame/roads.rs
M tools/rs/seoul-site/src/primaries/head.rs
M tools/rs/seoul-site/src/primaries/mod.rs
M tools/rs/seoul-site/src/primaries/opening.rs
M tools/rs/seoul-site/src/primaries/plate.rs
M tools/rs/seoul-site/src/primaries/view.rs
M tools/rs/seoul-site/src/primaries/view/keep.rs
M tools/rs/seoul-site/src/primaries/view/parts.rs
M tools/rs/seoul-site/src/primaries/view/plan.rs
M tools/rs/seoul-site/src/register.rs
M tools/rs/seoul-site/src/section/page/chunks.rs
M tools/rs/seoul-site/src/section/page/extras.rs
M tools/rs/seoul-site/src/section/page/hidden.rs
M tools/rs/seoul-site/tests/checks.rs
M tools/rs/seoul-site/tests/consts.rs
M tools/rs/seoul-site/tests/courts.rs
M tools/rs/seoul-site/tests/diff.rs
M tools/rs/seoul-site/tests/fills_s4.rs
M tools/rs/seoul-site/tests/fills_s5.rs
M tools/rs/seoul-site/tests/fills_s6.rs
M tools/rs/seoul-site/tests/fixtures/stage_a/README.md
M tools/rs/seoul-site/tests/fixtures/stage_a/seoul_plan_site.luau.txt
M tools/rs/seoul-site/tests/footprint.rs
M tools/rs/seoul-site/tests/footprint_facades.rs
M tools/rs/seoul-site/tests/ground_east.rs
M tools/rs/seoul-site/tests/oracle.rs
M tools/rs/seoul-site/tests/page.rs
M tools/rs/seoul-site/tests/primaries.rs
M tools/rs/seoul-site/tests/skeleton.rs
M tools/rs/seoul-site/tests/support/page_classes.rs
M tools/rs/seoul-site/tests/support/site_view.rs
M tools/rs/seoul-stadium/Cargo.toml
M tools/rs/seoul-stadium/build.rs
M tools/rs/seoul-stadium/src/checks/drum.rs
M tools/rs/seoul-stadium/src/checks/entrances.rs
M tools/rs/seoul-stadium/src/checks/floor.rs
M tools/rs/seoul-stadium/src/checks/forks.rs
M tools/rs/seoul-stadium/src/checks/heads.rs
M tools/rs/seoul-stadium/src/checks/joints.rs
M tools/rs/seoul-stadium/src/checks/lobby.rs
M tools/rs/seoul-stadium/src/checks/mod.rs
M tools/rs/seoul-stadium/src/checks/section.rs
M tools/rs/seoul-stadium/src/checks/stage.rs
M tools/rs/seoul-stadium/src/checks/tie.rs
M tools/rs/seoul-stadium/src/checks/walk.rs
M tools/rs/seoul-stadium/src/checks/wall.rs
M tools/rs/seoul-stadium/src/djgear/counter.rs
M tools/rs/seoul-stadium/src/djgear/gear.rs
M tools/rs/seoul-stadium/src/djgear/layout.rs
M tools/rs/seoul-stadium/src/djgear/mod.rs
M tools/rs/seoul-stadium/src/djsets.rs
M tools/rs/seoul-stadium/src/doors/leaves.rs
M tools/rs/seoul-stadium/src/doors/mod.rs
M tools/rs/seoul-stadium/src/drum/base.rs
M tools/rs/seoul-stadium/src/drum/column.rs
M tools/rs/seoul-stadium/src/drum/elevation.rs
M tools/rs/seoul-stadium/src/drum/foot.rs
M tools/rs/seoul-stadium/src/drum/mod.rs
M tools/rs/seoul-stadium/src/drum/roof.rs
M tools/rs/seoul-stadium/src/drum/screen.rs
M tools/rs/seoul-stadium/src/entrances/canopy.rs
M tools/rs/seoul-stadium/src/entrances/doors.rs
M tools/rs/seoul-stadium/src/entrances/frame.rs
M tools/rs/seoul-stadium/src/entrances/leaves.rs
M tools/rs/seoul-stadium/src/entrances/lobby_panel.rs
M tools/rs/seoul-stadium/src/entrances/mod.rs
M tools/rs/seoul-stadium/src/entrances/records.rs
M tools/rs/seoul-stadium/src/entrances/specs.rs
M tools/rs/seoul-stadium/src/entrances/totems.rs
M tools/rs/seoul-stadium/src/error.rs
M tools/rs/seoul-stadium/src/floor/heads.rs
M tools/rs/seoul-stadium/src/floor/inlays.rs
M tools/rs/seoul-stadium/src/floor/mod.rs
M tools/rs/seoul-stadium/src/floor/ring.rs
M tools/rs/seoul-stadium/src/floor/runner.rs
M tools/rs/seoul-stadium/src/floor/slab.rs
M tools/rs/seoul-stadium/src/floor/trims.rs
M tools/rs/seoul-stadium/src/forks/beam.rs
M tools/rs/seoul-stadium/src/forks/bearings.rs
M tools/rs/seoul-stadium/src/forks/branches.rs
M tools/rs/seoul-stadium/src/forks/emit.rs
M tools/rs/seoul-stadium/src/forks/face_cuts.rs
M tools/rs/seoul-stadium/src/forks/frame.rs
M tools/rs/seoul-stadium/src/forks/give.rs
M tools/rs/seoul-stadium/src/forks/glass.rs
M tools/rs/seoul-stadium/src/forks/ids.rs
M tools/rs/seoul-stadium/src/forks/knuckle.rs
M tools/rs/seoul-stadium/src/forks/land.rs
M tools/rs/seoul-stadium/src/forks/lattice.rs
M tools/rs/seoul-stadium/src/forks/mod.rs
M tools/rs/seoul-stadium/src/forks/nodes.rs
M tools/rs/seoul-stadium/src/forks/shoe.rs
M tools/rs/seoul-stadium/src/forks/specs.rs
M tools/rs/seoul-stadium/src/forks/strips.rs
M tools/rs/seoul-stadium/src/forks/tie.rs
M tools/rs/seoul-stadium/src/innerwall/mod.rs
M tools/rs/seoul-stadium/src/innerwall/piers.rs
M tools/rs/seoul-stadium/src/innerwall/wall.rs
M tools/rs/seoul-stadium/src/interfaces.rs
M tools/rs/seoul-stadium/src/joint/band.rs
M tools/rs/seoul-stadium/src/joint/block.rs
M tools/rs/seoul-stadium/src/joint/mod.rs
M tools/rs/seoul-stadium/src/joints.rs
M tools/rs/seoul-stadium/src/keepouts.rs
M tools/rs/seoul-stadium/src/lib.rs
M tools/rs/seoul-stadium/src/lobby.rs
M tools/rs/seoul-stadium/src/names/components.rs
M tools/rs/seoul-stadium/src/names/doors.rs
M tools/rs/seoul-stadium/src/names/ids.rs
M tools/rs/seoul-stadium/src/names/keepout.rs
M tools/rs/seoul-stadium/src/names/kinds.rs
M tools/rs/seoul-stadium/src/names/mod.rs
M tools/rs/seoul-stadium/src/names/rows.rs
M tools/rs/seoul-stadium/src/node.rs
M tools/rs/seoul-stadium/src/nodes.rs
M tools/rs/seoul-stadium/src/parts.rs
M tools/rs/seoul-stadium/src/plan/arch.rs
M tools/rs/seoul-stadium/src/plan/drum_plan.rs
M tools/rs/seoul-stadium/src/plan/grid.rs
M tools/rs/seoul-stadium/src/plan/joints_geom.rs
M tools/rs/seoul-stadium/src/plan/mod.rs
M tools/rs/seoul-stadium/src/plan/omitted.rs
M tools/rs/seoul-stadium/src/plan/openings.rs
M tools/rs/seoul-stadium/src/plan/screens.rs
M tools/rs/seoul-stadium/src/plan/spans.rs
M tools/rs/seoul-stadium/src/register/mod.rs
M tools/rs/seoul-stadium/src/register/plans.rs
M tools/rs/seoul-stadium/src/section.rs
M tools/rs/seoul-stadium/src/show/fork_runs.rs
M tools/rs/seoul-stadium/src/show/lines.rs
M tools/rs/seoul-stadium/src/show/mod.rs
M tools/rs/seoul-stadium/src/show/runs.rs
M tools/rs/seoul-stadium/src/show/strips.rs
M tools/rs/seoul-stadium/src/stage/deck.rs
M tools/rs/seoul-stadium/src/stage/guard.rs
M tools/rs/seoul-stadium/src/stage/mod.rs
M tools/rs/seoul-stadium/src/stage/wall.rs
M tools/rs/seoul-stadium/src/wall/arch_beam.rs
M tools/rs/seoul-stadium/src/wall/band.rs
M tools/rs/seoul-stadium/src/wall/cap.rs
M tools/rs/seoul-stadium/src/wall/joint_beam.rs
M tools/rs/seoul-stadium/src/wall/louvre.rs
M tools/rs/seoul-stadium/src/wall/mod.rs
M tools/rs/seoul-stadium/src/wall/pane.rs
M tools/rs/seoul-stadium/src/wall/pier.rs
M tools/rs/seoul-stadium/src/wall/plan.rs
M tools/rs/seoul-stadium/src/wall/ring.rs
M tools/rs/seoul-stadium/src/wall/saddle.rs
M tools/rs/seoul-stadium/tests/oracle.rs
M tools/rs/seoul-stadium/tests/skeleton.rs
M tools/rs/seoul-towerkit/Cargo.toml
M tools/rs/seoul-towerkit/oracle/dump_face_query.py
M tools/rs/seoul-towerkit/oracle/sample_face_query.py
M tools/rs/seoul-towerkit/src/eave.rs
M tools/rs/seoul-towerkit/src/eave_split.rs
M tools/rs/seoul-towerkit/src/eaves.rs
M tools/rs/seoul-towerkit/src/error.rs
M tools/rs/seoul-towerkit/src/face.rs
M tools/rs/seoul-towerkit/src/fins.rs
M tools/rs/seoul-towerkit/src/form.rs
M tools/rs/seoul-towerkit/src/law.rs
M tools/rs/seoul-towerkit/src/lib.rs
M tools/rs/seoul-towerkit/src/needle.rs
M tools/rs/seoul-towerkit/src/plan.rs
M tools/rs/seoul-towerkit/src/rhythm.rs
M tools/rs/seoul-towerkit/src/stone.rs
M tools/rs/seoul-towerkit/src/union.rs
M tools/rs/seoul-towerkit/tests/eave.rs
M tools/rs/seoul-towerkit/tests/face.rs
M tools/rs/seoul-towerkit/tests/fins.rs
M tools/rs/seoul-towerkit/tests/fixtures/face_query.inputs
M tools/rs/seoul-towerkit/tests/fixtures/face_query.json
M tools/rs/seoul-towerkit/tests/kit_values.rs
M tools/rs/seoul-towerkit/tests/needle.rs
M tools/rs/seoul-towerkit/tests/oracle.rs
M tools/rs/seoul-towerkit/tests/python_drift.rs
M tools/rs/seoul-towerkit/tests/support/mod.rs
M tools/rs/seoul-towers/Cargo.toml
M tools/rs/seoul-towers/build.rs
M tools/rs/seoul-towers/oracle/dump_form_joints.py
M tools/rs/seoul-towers/src/drum_line.rs
M tools/rs/seoul-towers/src/error.rs
M tools/rs/seoul-towers/src/form.rs
M tools/rs/seoul-towers/src/form_query.rs
M tools/rs/seoul-towers/src/housed.rs
M tools/rs/seoul-towers/src/housed/ring.rs
M tools/rs/seoul-towers/src/joint.rs
M tools/rs/seoul-towers/src/joint_line.rs
M tools/rs/seoul-towers/src/kit_form.rs
M tools/rs/seoul-towers/src/law/gust.rs
M tools/rs/seoul-towers/src/law/mod.rs
M tools/rs/seoul-towers/src/law/needle.rs
M tools/rs/seoul-towers/src/law/skygate.rs
M tools/rs/seoul-towers/src/lib.rs
M tools/rs/seoul-towers/src/nodes.rs
M tools/rs/seoul-towers/src/place.rs
M tools/rs/seoul-towers/src/shoes.rs
M tools/rs/seoul-towers/src/spec/face.rs
M tools/rs/seoul-towers/src/spec/gust.rs
M tools/rs/seoul-towers/src/spec/mod.rs
M tools/rs/seoul-towers/src/spec/needle.rs
M tools/rs/seoul-towers/src/spec/needle_fins.rs
M tools/rs/seoul-towers/src/spec/node.rs
M tools/rs/seoul-towers/src/spec/skygate.rs
M tools/rs/seoul-towers/src/spec/values.rs
M tools/rs/seoul-towers/src/towers.rs
M tools/rs/seoul-towers/tests/code_hash.rs
M tools/rs/seoul-towers/tests/fixtures/form_joints.inputs
M tools/rs/seoul-towers/tests/fixtures/form_joints.json
M tools/rs/seoul-towers/tests/fixtures/stone_spec.inputs
M tools/rs/seoul-towers/tests/fixtures/stone_spec_portal.json
M tools/rs/seoul-towers/tests/oracle.rs
M tools/rs/seoul-towers/tests/p11_drift.rs
M tools/rs/seoul-towers/tests/p11_oracle.rs
M tools/rs/seoul-towers/tests/real.rs
M tools/rs/seoul-towers/tests/stone_spec.rs
M tools/rs/seoul-towers/tests/support/mod.rs
M tools/rs/seoul/Cargo.toml
M tools/rs/seoul/build.rs
M tools/rs/seoul/src/main.rs
M tools/rs/seoul/tests/layers.rs
M tools/rs/spatial/Cargo.toml
M tools/rs/spatial/tests/grid.rs
```

## Coverage reconciliation and limitations

**06:26:20 UTC.** Checked the inventory against this report by literal path. All 1,794 assigned paths appear exactly once, comprising 84 deep traces (801,040 bytes), 254 sampled files (25,879,067 bytes), 1,456 mechanical screens (25,902,473 bytes). Sizes are the original file sizes. I checked the existence and line range of 185 explicit qualified source references across 138 files, with no out-of-bounds first ranges found. Main remained at `4437a1708c81b31b9b2e2796e6b7eaf9553bcc78` with no tracked diff in the assigned trees.

I split a final Luau probe that gave no output into two smaller queries. Joined Towers, Below and Stadium have 15, 35 and 27 repeated sibling names respectively. `studio/context/SeoulFingerprint.luau:45–46` explicitly pairs same-name siblings by sorted hash, so duplicates alone do not imply a graft bug. Across the six sections I checked 36,016 records from the available Parts, Models, Lights and Attachments name, tag and attribute tables. None had a duplicate key on the same target or a missing target index. Clarification to CITY-11: 4,534 counts descendants leaving and entering the live hierarchy for a like-sized replacement. There are two parent writes on the two models themselves, one yield after each, per `studio/context/SeoulGraft.luau:285–315`.

The 34 findings break down as 15 reliability, 8 bug, 8 performance, 3 quality. Counting CITY-07 at its corrected severity gives 18 Medium and 16 Low. CITY-04 and CITY-19 are Strong evidence, the rest Confirmed within the stated scope, including cases proved on malformed inputs only. Unmeasured performance costs are counts and complexity arguments. No frame-time, Studio or production observations. The offline sample does not establish entire Python and Rust parity, full cache correctness, every roof, tower, facade or stadium variant, the behavior of concurrent Studio jobs, actual streaming, or rendered sky and rain behavior. The Rust build and test suites, bundled suites, generators, full gates and Studio procedures were outside this read-only review. The generated-table probes and selected direct Luau tests are the executable evidence.

**06:26:48 UTC.** Final graft cross-check. `studio/context/SeoulFingerprint.luau:746–773,793–812` matches equal hashes first and handles each surplus separately. `studio/context/SeoulRewire.luau:112–153` rejects an indistinguishable twin within the path to the pairing anchor. `addWrite` at 211–229 keys by holder instance and field. This rules out a simple string-key collision. A related CITY-03 regression fixture should also exercise moving a reference destination between planning and apply. The stale check at 339–347 records the holder's parent and field value but never the intended target's parent. That test must distinguish expected movement *by* the graft from earlier unexpected reparenting. No further independent finding asserted.

**End 2026-12-26 06:27:09 UTC.** All four client template metadata files in studio/context declare RunContext Client and Disabled true. Verified the final report is untracked and limited to this assignment. No other files written.
