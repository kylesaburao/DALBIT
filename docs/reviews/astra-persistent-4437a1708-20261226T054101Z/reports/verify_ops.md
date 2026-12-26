# VO independent operations verification

Start 2026-12-26 05:53:52 UTC. Deadline 2026-12-26 06:38:52 UTC.

Assignment covers tooling and delivery, tests and gates, instructions, world construction and context, generated content, legacy and current asset pipelines on main at 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78. Offline only.

### VO-01 | High | Confirmed | Reliability | Landing cleanup deletes unrelated local branches

Delivery. `tools/land.sh:120,559-562` promises a temporary branch named with “this plus the landing's pid” but `land_tree` enumerates `"refs/heads/$TEMP_BRANCH_PREFIX*"` and runs `git -C $caller branch -D -q $stale`. `land_commits` acquires the lock then calls it before picking anything (580–587), including on a dry run. A developer's unmerged local `land-sha-recovery` left off checkout loses its branch and branch reflog during any unrelated director SHA landing. The lock excludes another such landing, not the developer's refs. Git protects checked-out branches, but force deletion does not require a merged tip. The expectation in `docs/BUILDER.md:346-351` limits removal to the temporary branch. Recovery of unpushed work may require finding dangling objects before garbage collection.

Verified by the ref pattern and control flow plus read-only `git check-ref-format --branch land-sha-recovery` (valid). No current matching branch or destructive run. `tools/rs/suites/tests/land_sha_test.rs:301-304,534-562` only seeds the landing worktree's own stale numeric branch and assumes all matches should be gone. Direction and regression — identify the exact abandoned worktree branch with ownership evidence, preserve a second unmerged, similarly named branch across the existing reuse and dry-run fixtures. Small change, with the risk of leaving stale refs on interrupted creation.


### VO-02 | Medium | Confirmed | Bug | Folder guard accepts a file replacing a watched directory

Delivery and place moves. `tools/land.sh:200-214` uses `! git cat-file -e "$head:$d"` in `range_review`, and `tools/director/places.sh:137-144` uses `cat-file -e "$new:${f:h}"` in `move`. This mirrors the command in `docs/ops/rojo.md:226-235`. A folder such as `docs/guide.md/` containing its last file `overview.md` can become a single `docs/guide.md` blob. The deleted file's parent still resolves, so both checks pass and the director gets no disappearing-directory warning. The serve can encounter a removed directory under the conditions described at `docs/ops/rojo.md:270-276`; the confirmed fault is the missed guard, not a reproduced crash. A simple last-file deletion with nothing at the same path does stop.

Read-only reproduction — `git cat-file -e` succeeded for both `HEAD:studio/build` and `HEAD:studio/build/Plan.luau`. `-t` returned `tree` and `blob` respectively. `tools/rs/mturn/src/rojo.rs:47-75` already requires the former. `tools/rs/mturn/tests/expected_test.rs:202-248` and `tools/rs/suites/tests/land_docs_test.rs:315-357` test disappearance and catch-up, without a blob at the exact parent path. Direction and regression — use the same tree-type predicate at both shell boundaries and in the instructions, with a directory-to-file fixture alongside the surviving-directory case. Small change, keep the intentional stopped-serve move path.

### VO-03 | Medium | Confirmed | Reliability | Landing tells the director to take no action after a symlink target edit

Source synchronization. `docs/ops/rojo.md:278-279` requires the probe procedure for “Every landing that edits a symlinked file's target”. `tools/land.sh:201-223` records generated files, show data, folder removals and delete/add intersections. A content-only change to `studio/npc/NpcAnimNames.luau` produces none of these. `land_steps` defaults to “director: nothing to do” at 446–455 and skips `sizes_disk` at 462. The server can have changed names while the client link in `studio/npc/client/NpcAnimNames.luau` retains old source until a probe or separate sync procedure. This is a misleading successful delivery report even when a later manual check catches the mismatch.

Checked the tracked mode-120000 entries with `git ls-files -s studio` and the required target procedure. A delete+add in a shared folder does ask for size comparison. The landing fixtures sampled in `tools/rs/suites/tests/land_docs_test.rs:315-401` cover vanishing folders, checkout failures and pull restoration, not a modified linked target. Direction and regression — account for mapped aliases of changed targets in the existing director summary, checking the NPC link and an ordinary unlinked edit. Moderate, depends on project mappings and relative link resolution. An equal-byte change still needs the documented probe.


### VO-04 | Medium | Confirmed | Bug | Duplicate scripts at a mapped root evade both source scans

Source synchronization. The project maps `Workspace.README` itself, not all of Workspace (`default.project.json:33-43`). `tools/rs/msizes/src/disk.rs:47-52` uses `project::topmost` (`tools/rs/msizes/src/project.rs:93-103`). For that root both `studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau:131-151` and the fallback at `tools/rs/msizes/src/snippet.rs:57-69` use `root:FindFirstChild(names[i])` and visit just this child and its descendants. If two identically named README scripts are direct children and the selected one matches, both digest and row comparisons pass. The other copy never reaches the multiset check `place.len() > disk.len()` in `tools/rs/msizes/src/compare.rs:91-105`, contradicting `docs/ops/rojo.md:263-269`. The same issue applies to repeated nested starter-script roots.

Verified the read contract and ran `luau studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau`, 6 passed. Its twins are under a single ServerStorage root and there is exactly one README (150–175). `tools/rs/msizes/tests/digest.rs:177-224` uses the same distinction. Direction and regression — preserve all matches at each non-service root segment, or reject ambiguous roots in both scanners. Exercise duplicate README siblings while excluding Workspace.Other. Moderate, maintain parity without expanding the scan to every object in Workspace.

### VO-05 | Low | Confirmed | Performance | Focused PlayKit checks read every mapped script's Source

Sync tooling. Every `PlayKitSizes.folder` call on a changed folder goes through `Scan.folders`, “`Scan.rowsOf(collect(dataModel, roots), folders)`” at `studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau:161-163`. At 114–128 and 141–154 each script first contributes a full entry, two names when parented, and a `dynamic.Source` read. Only at 86–97 are unrelated rows dropped. The fallback already checks the parent before reading Source (`tools/rs/msizes/src/snippet.rs:93-98`). The focused workflow in `docs/ops/rojo.md:252-256` repeats this per follow-up or small move. For K calls and N scripts this is K×N source reads and temporary records, even for a one-folder request. The tracked non-test, non-symlink Luau file count under mapped source directories from inventory is 2,117 files / 65,013,253 bytes versus 21 / 115,491 directly in NPC client. These are scale proxies, not measured mappings, copies or elapsed time.

Direction and measurement — filter by parent before reading source, preserving the full digest behavior, duplicate accounting and zero-row scope. Count mock Source reads with unrelated scripts present and compare returned bytes with the existing snippet parity test at `tools/rs/msizes/tests/digest.rs:226-251`. Small change, retains all-root traversal cost. The six passing scan cases check text and errors only.


## Progress 2026-12-26 05:56:39 UTC

Verified main, clean tracked state and the exact assigned revision by git status and rev-parse. Four primary columns in inventory account for 3,155 paths before dependency reading (551 ops, 340 build, 1,794 city, 470 assets). I am independently sampling these by behavior. No prior report, handoff or coverage judgement used. Reviewed current role and decisions, then traced landing, target checks and size comparisons. The lock and ordinary failed checkout guards are active. Catch-up repeats the folder review. Discarded the idea that all duplicated descendants are missed, and verified the empty-folder scan explicitly preserves its requested scope. PlayKit's scan tests passed 6/6. Also confirmed VO-03 with readlink, the client require at `studio/npc/client/NpcAnimPlayer.client.luau:19` and both mappings at `default.project.json:74,112`. Remaining checks include suite/cache/gate boundaries, geometry, generated artifacts and assets. No interruptions.

```
S CLAUDE.md
S docs/DECISIONS.md
S docs/ops/README.md
D docs/ops/codex.md
S docs/ops/rules.md
D docs/prompts/32-code-review-whole-repo.md
S docs/BUILDER.md
S docs/DIRECTOR.md
S docs/ops/rojo.md
D .claude/agents/reviewer.md
S studio/Workspace.README.lua
D default.project.json
D tools/land.sh
D tools/director/places.sh
S tools/rs/suites/tests/land_sha_test.rs
S tools/rs/suites/tests/land_docs_test.rs
D tools/rs/mturn/src/rojo.rs
S tools/rs/mturn/tests/expected_test.rs
S tools/rs/README.md
S studio/npc/NpcAnimNames.luau
M studio/npc/client/NpcAnimNames.luau
S studio/npc/client/NpcAnimPlayer.client.luau
S tools/rs/msizes/src/cli.rs
D tools/rs/msizes/src/compare.rs
S tools/rs/msizes/src/disk.rs
D tools/rs/msizes/src/digest.rs
S tools/rs/msizes/src/main.rs
S tools/rs/msizes/src/project.rs
D tools/rs/msizes/src/snippet.rs
D tools/rs/msizes/src/tsv.rs
S tools/rs/msizes/tests/digest.rs
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau
D studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau
D studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau
```

### VO-06 | Medium | Confirmed | Reliability | Suite runner records durations but accepts over-budget tests

Test delivery. The recorded user decision in `docs/DECISIONS.md:2516-2520,2529-2531` says “The runner enforces the 5 s budget (a suite over it fails)”. `tools/rs/suites/src/consts.rs:7-12` sets `SUITE_TIMEOUT_S: u64 = 1800` with a separate five-second grace after a stop. In `tools/rs/suites/src/runner.rs:134-159`, `run_item` records seconds after acquiring its slot but passes only `&run` to `judge`. `tools/rs/suites/src/outcome.rs:59-79` passes exit zero without a FAIL line and `tools/rs/suites/src/hooks.rs` stores that result unchanged. A newly slow, otherwise clean six-second Luau test passes and may subsequently be served from cache. This allows the specific delivery cost regression the user capped. The summary and batch budgets schedule work only.

Verified by control flow through the uncached run and cache-hit paths. `tools/rs/suites/src/outcome.rs:124-140` covers nonzero exit and FAIL text, without a test duration. Direction and regression — align the runner's verdict with the recorded per-test budget, testing elapsed times at and above the boundary independently of slot wait and cache lookup. Moderate, distinguish slow host contention from test work and keep stop grace separate.

### VO-07 | Medium | Confirmed | Reliability | Launcher treats an answering port as proof of the configured project

Director tooling. `tools/director/places.sh:3-4,88-95,112-127` describes checking the pin but `code` discards the body with `-o /dev/null`. For a test port already serving a different checkout, HTTP 200 skips `pin`, and the final summary prints the expected table value `${PLACE[$p]}` and exits zero. Also a failed `pin` leaves startup free to use a pre-existing project. In `move` at 150-159 a lost listener after a successful checkout only changes the printed HTTP number. `sizes` explicitly returns zero. These are misleading service results, which may delay detection of a stale checkout. The later independent plugin and endpoint verification in `docs/ops/rojo.md:293-309` reduces the risk of applying a wrong patch.

Static trace. `tools/rs/suites/tests/land_docs_test.rs:359-401` covers checkout failure, wrong HEAD and pull restoration with “`code() { echo 200 }`”. Direction and regression — distinguish expected ports from verified projects and unplanned outages, including a failed pin, 200 for the wrong project and 000 after a live move. Preserve explicitly stopped moves (140–145) and independent auto-pull recovery. Moderate, depends on available server metadata and process identity.


### VO-08 | Medium | Confirmed | Performance | A one-test cache lookup snapshots the entire studio tree

Test tooling. Before any cache hit is consulted (`tools/rs/suites/src/app.rs:131-155`, `tools/rs/suites/src/hooks.rs:206-226`), `prepare::keys` adds `FULL_SUITE_FILES` and takes `path.split('/').next()` at `tools/rs/suites/src/prepare.rs:61-90`. Both shared inputs live under studio (`tools/rs/whichsuites/src/consts.rs:8,60,81`). `Snapshot::capture` copies every file under that top-level directory by `fs::copy`, including unrelated generated art and show data, before the second dependency walk (`tools/rs/suites/src/snapshot.rs:39-79,88-100`). This happens once per invocation with a discovered selection and keys enabled, including a warm hit. `--list` and `--plan` return earlier. The private snapshot itself protects against a real queued-edit race.

Counted 3,643 tracked studio paths with `git ls-files -s studio | wc -l`, 93,378,034 logical bytes in inventory including 20,736,309 under Prepared* in club/client. The PlayKit size test and its sole required module sum to 13,926 bytes. Counts describe the input size and per-file operations, not physical I/O, wall time or memory. Cost scales with total studio files per invocation across worktrees. Direction and measurement — narrow the immutable copy to proven file and folder inputs for resolved suites, retaining conservative handling of dynamic reads. Compare files copied and elapsed time for one cold and one warm focused run. Moderate to high complexity, preserve symlink, changed-dependency and queued-edit tests at `tools/rs/suites/tests/cache_test.rs:323-405`.

### VO-09 | Low | Confirmed | Quality | Selector emits a command the runner rejects for new tests

Test discovery. `tools/rs/whichsuites/src/closures.rs:20-21,65-91` includes “`--others`” in `TREE_LISTING`. `tools/rs/whichsuites/src/run.rs:130-134` emits the resulting selections. `tools/rs/suites/src/select.rs:42-49` feeds that same discovery function the tracked-only list in `tools/rs/suites/src/repo.rs:68-71`. A new untracked test with a valid header and a changed shared module gets selected alongside tracked readers, then “no suite” stops all readers before execution (`tools/rs/suites/src/app.rs:90-99`). `AGENTS.md:75-81` covers directly running a missed test but an operator also has to repair the printed list to get the other tests. Clean committed landings avoid this path.

Independent fixtures explicitly assert both halves at `tools/rs/whichsuites/tests/new_test_file_test.rs:69-95` and `tools/rs/suites/tests/run_suites_test.rs:165-180`. Direction and regression — make the emitted local command executable by its consumer, identifying untracked files separately if they must stay direct-only. Verify a mixed selection and a true typo end to end. Small, preserve the explicit refusal of unknown names.

### VO-10 | Medium | Confirmed | Reliability | Failed default merge-base lookup recommends a full test run

Tooling and instructions. `tools/rs/whichsuites/src/diffs.rs:28-30` converts any unsuccessful merge-base status into None. Without an explicit base or files, `tools/rs/whichsuites/src/run.rs:105-111` returns `full_lines` with `EXIT_OK` for that state. `tools/rs/whichsuites/src/report.rs:55-60` prints the unrestricted command. A new shallow checkout lacking origin/main can therefore receive a successful recommendation to run everything even on a docs-only edit. That contradicts `docs/DECISIONS.md:2500-2504` and the two-file trigger in `docs/ops/gates.md:61-66`. The selector does not itself execute the suites and `land.sh` passes an explicit SHA.

Verified the fallback separately from normal changed-file and `--files` branches. `tools/rs/whichsuites/tests/default_base_test.rs:121` exercises failed listings and diff reads. Direction and regression — surface unavailable history as a selection error, test a missing upstream and unrelated histories alongside the legitimate shared-runner full answer. Small, callers must distinguish failure from an empty selection.


### VO-11 | Low | Confirmed | Quality | Rust tooling reference advertises retired baseline commands

Instructions. `tools/rs/README.md:174-185,208-214` presents “`--rebaseline`” as a live CLI choice and describes `merge-baseline-lower` as a current conflict resolver. The owning gate contract at `tools/rs/gate/src/lib.rs:43-71` uses a measured merge-base plus protected exceptions. Its argument table at `tools/rs/gate/src/args.rs:12-41,295-301` and regression at `tools/rs/gate/tests/base.rs:249-268` expressly reject the retired option. Following the reference yields usage error 2 (`tools/rs/gate/src/lib.rs:254-256`), sending maintainers toward a baseline conflict process no longer present. This is separate from historical parity evidence, which may legitimately mention prior commands.

Direction and regression — point the reference at the gate's live usage and keep historical repro commands explicitly scoped to their fixtures. Small documentation correction, cross-check against the existing help and retired-option assertions. No gate or exception edits.

### VO-12 | Medium | Confirmed | Reliability | Git-quoted source paths disappear from quality scope and selection

Code-quality and suite discovery. `tools/rs/gate/src/scope.rs:25-55` takes line-oriented “`git ls-files --`” output then checks `path.ends_with(SCOPE_EXT)`. Git's C-quoted path ends with a quote. The existing assertion at 64–69 actually excludes such a line. A tracked Luau module whose Korean name is quoted by Git therefore never reaches the per-file ratchet in `tools/rs/gate/src/run.rs:232-258`. `tools/rs/whichsuites/src/closures.rs:20-21,65-91` and `tools/rs/whichsuites/src/diffs.rs:34-41` likewise preserve the quoted path, so even the top-level `studio` prefix test can fail. That conflicts with the all-tracked-house-Luau scope at `docs/ops/gates.md:87-92`. Current `git ls-files studio` contains zero quoted rows. The confirmed behavior is conditional on such a filename, with no current skipped file claimed.

Direction and regression — route the path representation issue to the gate owner and align readers to raw path records. Compare selection and measured scope for a non-ASCII tracked module under the normal Git quoting modes. Moderate cross-tool change, requires the user's protected gate process and parity judgement.


### VO-13 | Medium | Confirmed | Reliability | Gate wrapper can remove its own checkout target before locking it

Build isolation. `tools/rs/bin/code_quality:28,52-64` encodes a checkout by replacing each slash with “`PATH_MARK=+`”, creates it and its lock, then sweeps entries by replacing every plus with a slash. For a checkout ending in `work+game` and no sibling path `work/game`, the sweep tests the latter, deletes the just-created folder and then cannot acquire its tree lock. If both exist they instead share a target. The expected behavior is one target per checkout regardless of movable root. This is a path-dependent build failure, not reported for the assigned checkout.

Verified by following both substitutions and construction order. `tools/rs/bin/tree_path:1-20` explicitly describes the ambiguity and the reversible format used by `tools/rs/bin/run_suites:75-76,92-94`. The ordinary wrapper fixtures at `tools/rs/suites/tests/wrapper_tree_test.rs:169-192` read the shared wrapper key. Direction and regression — request an owner-controlled reversible checkout identity for the protected wrapper. Compare plus-containing and nested directories, including a sweep with only the former present. Small, preserve independent locks and the gate's protected build boundary.

### VO-14 | Medium | Strong evidence | Reliability | Gate can publish cached diagnostics for a different version of the source

Gate cache. `tools/rs/gate/src/store.rs:290-315` saves `keys.insert(path.clone(), key)` in `recall`. `tools/rs/gate/src/lint/mod.rs:56-86` then runs the external tools on the checkout and calls `memo.keep(path, counts)` with the old key. The analyzer follows the same order at `tools/rs/gate/src/analyze/driver.rs:106-128`, `tools/rs/gate/src/store.rs:262-284`. A concurrent save during an implementer's check can associate a new lint error with previously clean bytes, making the next unchanged run on another worktree fail incorrectly. The reverse can also give a stale pass. Tool errors and parse failures prevent caching, but valid source edits produce neither. The base uses its own detached tree. The wrapper's build lock ends before execution (`tools/rs/bin/code_quality:63-69`).

Static interleaving, no mutation attempted. `tools/rs/gate/tests/incremental.rs:1-10,71-103` tests dependency changes between runs. Direction and regression — ask the protected gate owner to bind reads and execution to one stable input view. Cover a concurrent valid edit with a paused test tool and compare the next incremental result against a fresh measurement. Moderate to high, account for path-sensitive attribution, dependency changes and snapshot cost.


## Progress 2026-12-26 05:59:45 UTC

Traced whichsuites discovery, the suites snapshot, key ownership, cache reuse, timing and final verdict. The cache defaults on in the runner, so land.sh omitting an explicit cache flag is harmless. The runner moves potentially cacheable executions into a private copy, checks changed closures and only classifies a stored failure as known red after an ancestry check. The quality gate rejects missing tools and missing merge bases and falls back to measurement for ambiguous source graphs. Confirmed its base is detached and the ratchet still reads strictness, literals and casts on every measured path. Read-only inspection only for checks that write snapshots, tools or results. Remaining focus includes build metadata, deploy checks, generators, context and asset ID integrity. No interruptions.

```
S AGENTS.md
S docs/ops/gates.md
D tools/rs/bin/code_quality
D tools/rs/bin/tree_path
S tools/rs/bin/run_suites
S tools/rs/bin/which_suites
D tools/rs/suites/src/prepare.rs
D tools/rs/suites/src/snapshot.rs
D tools/rs/suites/src/hooks.rs
D tools/rs/suites/src/outcome.rs
S tools/rs/suites/src/runner.rs
S tools/rs/suites/src/consts.rs
S tools/rs/suites/src/key.rs
S tools/rs/suites/src/cli.rs
S tools/rs/suites/src/app.rs
S tools/rs/suites/src/repo.rs
D tools/rs/suites/src/select.rs
D tools/rs/suites/src/closure.rs
S tools/rs/suites/tests/cache_test.rs
S tools/rs/suites/tests/run_suites_test.rs
S tools/rs/suites/tests/wrapper_tree_test.rs
S tools/rs/whichsuites/src/consts.rs
S tools/rs/whichsuites/src/run.rs
S tools/rs/whichsuites/src/diffs.rs
S tools/rs/whichsuites/src/report.rs
S tools/rs/whichsuites/src/closures.rs
S tools/rs/whichsuites/tests/default_base_test.rs
S tools/rs/whichsuites/tests/new_test_file_test.rs
D tools/rs/gate/src/scope.rs
S tools/rs/gate/src/args.rs
S tools/rs/gate/src/lib.rs
D tools/rs/gate/src/run.rs
D tools/rs/gate/src/ratchet.rs
S tools/rs/gate/src/store.rs
S tools/rs/gate/src/analyze/driver.rs
S tools/rs/gate/src/lint/mod.rs
S tools/rs/gate/tests/base.rs
S tools/rs/gate/tests/incremental.rs
```

### VO-15 | Medium | Strong evidence | Reliability | A stale incoming graft can clear the live unit before refusal

World replacement, `studio/context/SeoulGraft.luau:37–42,208–235,337–358`. The promised pre-write refusal for “a unit no longer under its parent” checks `old ~= nil and old.Parent ~= unit.parent` only. Rewire validates planned reference fields (`studio/context/SeoulRewire.luau:339–346`), which cannot guard an unreferenced incoming unit. After plan, destroy one ordinary changed kit chunk or reparent it out of the kit. With live untouched, `apply` creates a backup and `forward` moves old out *before* attempting `moveTo(new, unit.parent)` (:295–315,409–427). In Studio a destroyed instance has locked Parent, so the live chunk would be missing pending explicit revert (:478–514, `docs/ops/build.md:182–187`). A merely reparented chunk would be taken back from the new owner. This is a static failure trace. `studio/context/tests/seoul_graft.luau:536–542,640–662` covers the moved old unit and injected mid-write failure, leaving the incoming stale case open. Capture and validate both sides’ parents and live destination ancestry up front. Add destroy, moved incoming and detached destination tests requiring unchanged live and no backup. Small linear preflight, depends on keeping intended add/remove cases and rollback semantics separate.

### VO-16 | Medium | Confirmed | Bug | Building graft comparison drops two hall screen properties

Building constructor `studio/build/Build/PropZonesMain.luau:165` calls `HallGear.build`. In `studio/build/Build/HallGear.luau:49–66,87–96` the screen backing Frame gets `backing.BorderSizePixel = 0` and `backing.BackgroundColor3 = Kit.Display.PlateSolid`. Yet the registered Frame fields in `studio/context/SeoulFingerprint.luau:238,301` are only “Size”, “Position”, “BackgroundTransparency”. `fieldValues` and `ownLine` (:449–473,528–551) use those fields and `Snapshot.line`, which ignores Frame (`studio/build/Snapshot.luau:218–227`). A kit and live chunk differing only in backing color or border therefore compare equal (:561–602,776–785,884–897), with no unknown-class warning. A different change in the same replaced chunk can conceal the miss. An isolated drift or intentional border change should be visible under the Building graft contract (`docs/ops/build.md:289–301`). Verified statically against the actual writer and field list. No corresponding pair check in `studio/context/tests/seoul_graft.luau` or `studio/build/tests/hall_gear.luau`. Include the two authored fields and test each as a sole difference plus equal control. Small, depends on mock color encoding and may change persisted comparison baselines.

### VO-17 | Medium | Confirmed | Quality | Generated Towers pages instruct owners to overwrite them with the frozen generator

Generation and review guidance. The current `studio/context/SeoulPlanTowers.luau:2–6` and `studio/context/SeoulPlanTowers1.luau:2–5` explicitly say “change seoul_plan.py or its section script … and re-run it”. Rust reproduces this guidance at `tools/rs/seoul-core/src/assemble/headers.rs:1–2,14–17,168–169`. `studio/context/seoul_plan.py:5–7,173` still has an actual write mode including Towers. Following the header conflicts with the freeze and Rust ownership (`docs/ops/rules.md:405–429`), risks replacing current sections with obsolete output and leaves maintainers sorting an extensive page diff. The diff procedure compounds this problem by prescribing the Python diff universally in `docs/ops/gates.md:285–290` while `docs/ops/build.md:162–171` directs Towers to the Rust writer with `--check --diff`. Verified command ownership in `tools/rs/seoul-facades/src/bin/towers.rs:5,50`. No generator run. Point regeneration and acceptance to the actual section owner and keep legacy instructions scoped to applicable sections. Check a rendered header and the two procedure references together. Small documentation change with a possible large generated-byte churn, respect existing parity fixtures when choosing where to clarify.

## Progress 2026-12-26 06:02:46 UTC

Compared Snapshot rows and pages, Building constructor fields, Seoul graft planning, preflight, rewire handoff, apply and revert, then the Rust page owner, frozen reader and review instructions. Direct focused `luau` checks on snapshot_pages, building_frame (16 checks) and swap_stamp each reported ALL PASS. Equal roots, ordered diff paging and invalid page cap refusal have direct test evidence. Rejected the suspicion of a retired suite reappearing. `seoul_scratch_build.luau` is a snippet explicitly exempted at retired_suites_test.rs:22. No execution of generators or bundlers that write. No independent claim here about all Rust pages being unreadable by Python. Next inspect mover, patch failure and geometry consumers. Automatic context compaction occurred during reading, no external interruption or change of scope.

```
D studio/build/Snapshot.luau
D studio/build/tests/snapshot_pages.luau
D studio/context/SeoulGraft.luau
D studio/context/SeoulFingerprint.luau
D studio/build/Build/HallGear.luau
S studio/context/SeoulRewire.luau
S studio/context/tests/seoul_graft.luau
S studio/build/Build/PropZonesMain.luau
S studio/build/Kit.luau
S docs/ops/build.md
S studio/build/tests/building_frame.luau
S studio/build/tests/swap_stamp.luau
S studio/context/SeoulPatch.luau
S studio/context/seoul_plan_diff.py
S studio/context/seoul_plan.py
S studio/context/seoul_rows.py
S studio/context/SeoulPlan.luau
S studio/context/SeoulPlanTowers.luau
S studio/context/SeoulPlanTowers1.luau
S tools/rs/seoul-core/src/assemble/headers.rs
S tools/rs/seoul-facades/src/bin/towers.rs
S tools/rs/whichsuites/tests/retired_suites_test.rs
S studio/context/tests/seoul_scratch_build.luau
```

### VO-18 | Medium | Confirmed | Reliability | Fresh Edit tree examples keep cached service modules

Build integration. `docs/ops/build.md:150–156` explicitly records a previous stale Palette read and requires replacing clone forwarders. The runnable blocks (:207–225,374–390) and `studio/context/Build5o.luau:3–14,173–185` clone just DalbitBuild and DalbitContext and report “fresh clone” solely by folder ancestry. Trace `studio/build/Kit.luau:119` → `studio/build/KitPalette.luau:14–23` → `require(palette)` on the same live ModuleScript. `studio/context/SeoulBuild.luau:111` also reads live `DalbitClub.VenueNames` directly, used to mark fixtures (`studio/context/SeoulProduction.luau:5–18,152–153`). After an earlier require and a sync in the same Edit session, following the examples can compare live against the old values and certify a stale match. Restarting Studio or manually replacing dependencies mitigates this. Make the shared fresh-tree helper and examples actually resolve clone dependencies before the first require, including direct service lookups. Verify two builds across a changed non-palette shared fixture name in an isolated test place and inspect the module identities. Medium effort, preserve sole shared data ownership and forwarder type contracts. No Studio reproduction.

### VO-19 | Medium | Confirmed | Reliability | Three swap routes leave a duplicate live root in place

`studio/context/Build5o.luau:311–328,352–380` picks a single existing root with `FindFirstChild`, backs it up if no name collision in storage and publishes another. Given two same-named District, Context or mask roots and free backup name this leaves two same-named live roots. `studio/context/SkyMaskWalk.luau:140` and `studio/context/SkyMask.luau:250,319` may then keep reading the stale tree despite the successful swap result. By comparison `studio/context/SeoulBuild.luau:122–142` already counts roots and refuses duplicates before moving any. Static trace, no place access. Apply the same unique-live precondition to the other kinds and require an unambiguous child when resolving a holding folder (:292–299). Test zero, one and duplicate candidates plus a backup collision, asserting no movement on refusal. Small linear sibling check. Preserve the path where a caller passes the named root itself.

### VO-20 | Medium | Confirmed | Reliability | An unreadable terrain tile can survive both sky-mask checks and a rebuild

Mask publication and rain. `studio/context/SkyMask.luau:249–281,318–350,901–940` checks module presence, complete indexes and the geometry sums. `studio/sky/client/SkyMaskGrid.luau:247–256` only requires string values. Take an existing otherwise valid encoded tile and append a single character inside its string, leaving page inventory, marks and sums alone. For an unchanged world, `walkChanged` and `SkyMaskDriver.rebuild` (`studio/context/SkyMask.luau:697–718,789–795`, `studio/context/SkyMaskDriver.luau:519–533`) keep that string via `table.clone(old)`. No glass in a dirty region samples it. Publication checks coverage again and `summary` only examines its first group (:486–494,852–857, `SkyMaskGrid.luau:697–707`). The first client lookup raises the positive-multiple-of-four check (:214–218,507–508) and disables the whole mask (`studio/sky/client/SkyMaskLive.luau:180–187`). Static path confirmed. Existing `studio/sky/tests/skymaskgrid.luau:118–123,187–188,679–680` covers coverage and malformed decode separately. Validate reused bytes during deep check or rebuild, mark the bad tile dirty or refuse it, and test a malformed complete page through reuse and first lookup. Medium effort, keep validation sliced and the instant stamp check cheap.

### VO-21 | Medium | Strong evidence | Bug | Wet-glass cache keys omit the finish values used to classify panes

`studio/context/SkyMask.luau:183–195,232–234` passes only `Kit.SeoulTowers.Glazing` to the settings key. `studio/context/SkyMaskPlan.luau:330–333` joins those names, whereas `studio/context/SkyMaskWalk.luau:182–186,246–253` and `SkyMaskPlan.luau:592–623` match actual material, RGB and transparency. `studio/build/Kit.luau:12774–12778,12818–12831` shows the real non-Glass case, TowerClearGlass is SmoothPlastic. With an approved change to that finish under the same name, a pane retaining the prior values under an unchanged stamped root ceases to match on a fresh walk. The instant check still sees the same key and an incremental build skips the unchanged root, preserving old glass (`SkyMask.luau:672–708,828–844`). A full walk or a swap of every affected root mitigates this. Include the effective matched finish tuple in the setting and exercise a constant name with a changed value against full and incremental output. Small, depends on the existing f32 and byte channel normalization. One deliberate cache invalidation would follow.

### VO-22 | Medium | Confirmed | Reliability | Invalid cached root extents escape mask readback and break fallback

`studio/context/SkyMaskPlan.luau:400–414,476–480` accepts any nine-word mark and assigns `tonumber(words[i]) :: number`. A type cast does no runtime validation. A nonnumeric coordinate in an otherwise valid mark with a matching stamp silently produces a nil extent field. `studio/context/SkyMask.luau:323–358` returns this from its protected read, then `SkyMaskDriver.changed` (:402–415 of `studio/context/SkyMaskDriver.luau`) can trust it, leading to invalid extent arithmetic in `SkyMask.luau:683–689` and `SkyMaskPlan.luau:227–255`, outside the fallback. A nonnumeric top can instead cause a needed overlap fetch to be omitted (:650–658). Expected untrusted metadata should cause a rewalk as a missing mark does. Static route. Validate finite, ordered bounds and valid optional top before accepting the mark. Add malformed coordinate, malformed top and valid absent-root round trips to `studio/context/tests/skymaskplan.luau`. Small, retain the explicit absent token and cancellation behavior.

### VO-23 | Medium | Strong evidence | Reliability | A retry can make two build generations write into one folder

`studio/context/Build5o.luau:26–37,234–266` promises isolation in each job's own folder. `prev.cancel = true` and the generation comparison isolate status. Context, district and Seoul constructors keep running, however, and the caller's `folder` is accepted again without an ownership or emptiness check. On a repeated spawn after a timeout with the same retained folder, `SeoulBuild.buildWith` (`studio/context/SeoulBuild.luau:61–84`) can parent two root models into it. Context and district write into it directly. The newest job can report done while an older one is still writing, and `Build5o.luau:292–305` can choose the first root irrespective of generation. Distinct fresh folders avoid this. Require a fresh detached destination for each job or have the owner allocate one and bind the completed output to that generation. Check same-folder retry during a yield and a distinct-folder retry. Small to medium, preserve the ability to inspect cancelled output. `studio/context/tests/build_progress.luau` covers status formatting, leaving this write path open.

### VO-24 | Medium | Confirmed | Performance | Patch pairing repeatedly formats and sorts descendant geometry without yielding

Every `SeoulPatch.plan` and `apply` independently calls `work` → `SeoulTree.pair` (`studio/context/SeoulPatch.luau:162–184,255–261`). On both trees and at every matched container `childrenByKey` calls `contentOf` (`studio/context/SeoulTree.luau:55–65,124–134,157–178`), which concatenates and hashes sorted `Snapshot.lines` over every descendant (`studio/build/Snapshot.luau:208–213,240–253`). For N parts under D nested groups that is D full descendant formats per part plus its direct key, up to O(D N log N) sorting per tree, before extra twin work. An equal 1,000-part, four-level matched case implies 20,000 part formats across two trees and two calls, excluding the separate before/after snapshot rows. These are analytic counts, no Studio timings. `SeoulPatch.luau:24` explicitly notes no yields. Cache leaf lines within one read and combine sorted child lists or equivalent subtree summaries bottom-up. Compare format calls, peak memory, longest slice and exact pairs on nested equal, unmatched and repeated-name trees. Medium complexity, retain checksum semantics and deterministic pairing. An across-call cache risks stale live state.

## Progress 2026-12-26 06:05:42 UTC

Traced editing and rebuild paths from clone to constructors, duplicate preflight, job state, SwapMover split/restore, Seoul patch pairing, cache admission and tile decode. No failure in the focused direct Luau runs. skymaskplan 18, skymaskdriver 12, skymaskraster 11, skymaskgrid 24 and wetglass 19 all passed with zero failed. build_progress exited 0 with ALL PASS. Positive evidence includes missing tile and invalid index rejection, malformed delta decode rejection, sliced raster/driver budgets, missing stamp invalidation, comparison of tag counts in both directions, PrimaryPart restoration, and checks against an existing backup. Rejected an apparent row table identity bug because Snapshot.rows returns a string. Also rejected treating rays as an automatic full repaint since the header describes dirty tiles even for rays. Studio timing, engine errors, real swap order and live mask contents remain unverified. Next follow generated page reconstruction, geometry and asset writers. No interruption.

```
D studio/context/Build5o.luau
D studio/context/SeoulBuild.luau
D studio/context/SeoulTree.luau
D studio/context/SeoulPatch.luau
D studio/context/SwapMover.luau
D studio/context/SkyMask.luau
D studio/context/SkyMaskDriver.luau
D studio/context/SkyMaskPlan.luau
S studio/context/SkyMaskWalk.luau
S studio/context/BuildRoot.luau
S studio/context/SeoulProduction.luau
S studio/context/SeoulTowers.luau
S studio/context/SeoulStadium.luau
S studio/context/SeoulParts.luau
D studio/build/KitPalette.luau
S studio/context/tests/build_progress.luau
S studio/context/tests/skymaskplan.luau
S studio/context/tests/skymaskdriver.luau
S studio/context/tests/skymaskraster.luau
S studio/sky/client/SkyMaskGrid.luau
S studio/sky/client/SkyMaskLive.luau
S studio/sky/client/WeatherConfig.luau
S studio/sky/client/WetGlass.luau
S studio/sky/tests/skymaskgrid.luau
S studio/sky/tests/wetglass.luau
```

### VO-25 | Low | Confirmed | Performance | Towers diff starts a Git process for each generated page

`tools/rs/seoul-facades/src/bin/towers.rs:189–192` calls `modules_at` for every requested diff. `tools/rs/seoul-facades/src/page/diff.rs:31–42,144–158` runs `ls-tree` then a separate `git show` for each matching module. This checkout has 27 matching paths and 10,216,950 payload bytes at HEAD. Two successful local shell reads of the already listed pages into `wc -c` took 0.445 and 0.391 s sequentially versus 0.030 and 0.032 s for `git cat-file --batch` (10,218,407 bytes including protocol headers). An initial shell probe used zsh's special path variable, failed to find Git and is excluded. These are page-read timings, not full CLI timings. Use one batched read by immutable blob IDs from the listing to avoid O(page count) starts and mixed refs. Recheck exact module text maps, missing blobs and wall time on the same input. Small to medium, introduces framing and error-handling work while keeping the same total content read.

### VO-26 | Medium | Confirmed | Performance | Every tower anchor reconstructs the entire element lookup

Generated Luau and the offline reader. `tools/rs/luaupage/src/rejoin.rs:125–148,185,369–382,428–438,524–534` emits `at(homes()[element], ...)` and likewise rebuilds Rust views and homes per anchor. `tools/rs/luaupage/src/resolve.rs:123–126` calls this once per anchor. The committed `studio/context/SeoulPlanTowers.luau:420–442,527` has 224 anchor calls and its 26 numbered pages have 2,737 Elements rows (counted rows under the Elements block, e.g. `studio/context/SeoulPlanTowers1.luau:4439–4500`). That is 613,088 element visits and generated home records per fresh require for anchors alone, excluding link joins. This is a source count, no runtime timing inferred. Build the map once per resolved page set or module and reuse for anchors and links. Compare require time and allocations plus exact Rust/Luau parity on the 26 pages and `tools/rs/luaupage/tests/rejoin.rs:214–231`. Medium effort, one retained map during reconstruction, avoid sharing state across separate page sets.

### VO-27 | Medium | Confirmed | Bug | A zero page-local link row can change the previous page

Page reader. `tools/rs/luaupage/src/rejoin.rs:484–509` converts a link row with `usize::try_from`, which accepts zero, then indexes `out.get_mut(first + row - 1)`. Given a valid target, valid shifted column, a nonempty first page and a second page link with row zero, this patches the final row of page one. When first is zero the unchecked subtraction can panic with overflow checks. Generated Luau uses `out[first + link[LINK.row]]` (:183–190), also indexing the prior page. Both should reject malformed input. Verified by arithmetic on the two-page shape in `tools/rs/luaupage/tests/rejoin.rs:195–211`, whose negative case checks only an unknown element. Normal generated links are one-based. Check source row against 1..page length before global offset in both readers. Test zero in first and later pages, one beyond the page, and the two valid ends. Small, generated page text and parity tests depend on the template.

### VO-28 | Medium | Confirmed | Bug | A door leaf can keep an incorrect pivot after an equal trial

Unlike the screen presentation omission in VO-16 this concerns moving geometry. Both `tools/rs/seoul-stadium/src/doors/leaves.rs:142–151` and `tools/rs/seoul-facades/src/page/element.rs:336–352` set door attributes and the actual open model pivot. `studio/context/SeoulPlanTowers16.luau:66` contains such a tail. `studio/context/SeoulRowsRead.luau:596–624` decodes it and `studio/context/SeoulRows.luau:144–150,521` sets `models[i].WorldPivot`. The graft's Model field set in `studio/context/SeoulFingerprint.luau:239,528–551` includes only ModelStreamingMode and PrimaryPart beyond shared fields. With correct attributes and unchanged parts, an old or manually displaced pivot is invisible to the trial and can be stamped equal. `studio/club/client/StadiumDoorClient.client.luau:59–66` then calls `leaf:PivotTo(data.closed:Lerp(data.open, k))`, shifting the leaf about the incorrect origin. Source trace, no claim of present live drift. Assert the authored pivot on marked leaves or include it in their comparison, avoiding unstable automatic pivots on ordinary models. Add a pivot-only drift case from `tools/rs/seoul-facades/tests/page_door_leaves.rs:92` through the graft test, with equal and unstamped controls. Small to medium, requires consistent CFrame tolerance and mock support.

## Progress 2026-12-26 06:08:40 UTC

Traced Rust Towers check/publish/diff, grouped row assembly, actual generated anchors and Rust/Luau reconstruction, then an authored door pivot through client placement. Focused read-only Git extraction succeeded after correcting a zsh variable collision, timings in VO-25. Counted Elements rows across the 26 numbered pages. The normal writer first checks local and foreign span references through Assembly.new and Numbering.resolve. Blocked checks return before publish or expected diff. The publication error test preserves an unrestored original and cleans up new pages, so dropped a suspected rollback erasure. LevelOfDetail is explicitly unwritten in the current tower writer, so its omission from the Luau model builder alone is insufficient evidence. No cargo or page-generating test run. Next inspect graph and cache selection, geometry checks and cross-section writers. No interruption.

```
D tools/rs/seoul-facades/src/bin/towers.rs
D tools/rs/seoul-facades/src/page/files.rs
D tools/rs/seoul-facades/src/page/diff.rs
D tools/rs/seoul-facades/src/page/expected.rs
D tools/rs/seoul-core/src/publish.rs
D tools/rs/luaupage/src/rejoin.rs
S tools/rs/luaupage/src/resolve.rs
S tools/rs/luaupage/tests/rejoin.rs
S tools/rs/seoul-core/src/assemble/mod.rs
S tools/rs/seoul-core/src/assemble/grouped.rs
S tools/rs/seoul-core/src/assemble/number.rs
S tools/rs/seoul-core/src/assemble/encode.rs
S tools/rs/seoul-core/src/decode/mod.rs
S tools/rs/seoul-core/src/decode/split.rs
S tools/rs/seoul-core/tests/models_cols.rs
S tools/rs/seoul-facades/src/page.rs
S tools/rs/seoul-facades/src/page/element.rs
S tools/rs/seoul-facades/src/page/extras.rs
S tools/rs/seoul-facades/src/game/elements/models.rs
S tools/rs/seoul-stadium/src/doors/leaves.rs
S tools/rs/seoul-facades/tests/page_door_leaves.rs
S tools/rs/seoul-facades/tests/run_pages.rs
S studio/context/SeoulRowsRead.luau
S studio/context/SeoulRows.luau
S studio/club/client/StadiumDoorClient.client.luau
S studio/context/SeoulPlanTowers16.luau
M studio/context/SeoulPlanTowers2.luau
M studio/context/SeoulPlanTowers3.luau
M studio/context/SeoulPlanTowers4.luau
M studio/context/SeoulPlanTowers5.luau
M studio/context/SeoulPlanTowers6.luau
M studio/context/SeoulPlanTowers7.luau
M studio/context/SeoulPlanTowers8.luau
M studio/context/SeoulPlanTowers9.luau
M studio/context/SeoulPlanTowers10.luau
M studio/context/SeoulPlanTowers11.luau
M studio/context/SeoulPlanTowers12.luau
M studio/context/SeoulPlanTowers13.luau
M studio/context/SeoulPlanTowers14.luau
M studio/context/SeoulPlanTowers15.luau
M studio/context/SeoulPlanTowers17.luau
M studio/context/SeoulPlanTowers18.luau
M studio/context/SeoulPlanTowers19.luau
M studio/context/SeoulPlanTowers20.luau
M studio/context/SeoulPlanTowers21.luau
M studio/context/SeoulPlanTowers22.luau
M studio/context/SeoulPlanTowers23.luau
M studio/context/SeoulPlanTowers24.luau
M studio/context/SeoulPlanTowers25.luau
M studio/context/SeoulPlanTowers26.luau
```

### VO-29 | High | Confirmed | Performance | A warm Towers CLI check still rebuilds and rewrites every element through a quadratic directory scan

`tools/rs/seoul-facades/src/bin/towers.rs:126–138` uses flat `Cache::open_shared` and always sets `checks: true`. In `tools/rs/seoul-facades/src/run.rs:284–293,355,431–471` this intentionally forces fresh stage 2 for checks, bypasses every cache read and sends every element and tower index through serialization, `entries::write` and decode. `tools/rs/seoul-facades/src/run/entries.rs:143–147` calls `put`, which scans the entire shared tool directory then overwrites and flushes even the same fingerprint (`tools/rs/cache/src/store.rs:76–101,133–155,180–200,210–220,280–289,362–364`). Current 2,737 entries plus three tower indexes imply 2,740 puts and roughly 7.5 million directory-entry visits per unchanged invocation at steady state, plus file and directory syncs. Analytic estimate, no cache execution. `tools/rs/seoul-facades/tests/run_pages.rs:130–134,169–185` proves warm reuse only with checks off. Retain required fresh validation, skip identical publications and use the existing per-item layout for this producer. Compare an actual checked warm run against cold using the visit counter (:367–375), write count, duration, output bytes and verdicts. Medium effort, shared readers need matching layout and cache migration can cost a cold run. The baseline expectation is unchanged-element reuse in `docs/ops/rules.md:458–460`.

**VO-29 severity correction — Medium.** The repeated work is confirmed and occurs on the production check path. The counter estimate alone does not establish a player-facing or severe delay. Use Medium for adjudication. The explicit fresh checks should remain.

### VO-30 | Medium | Confirmed | Reliability | Towers generation can silently relocate the entrance from a bad prior page

`tools/rs/seoul-facades/src/run.rs:213–216` calls `game/ground/places.rs:327–333,349–359,375–378` in the same crate. Its seed is the prior generated `LobbyOpenings`, e.g. `studio/context/SeoulPlanTowers.luau:1811–1829`. A missing entrance is rejected, yet an empty polygon passes `At::list` (`tools/rs/seoul-core/src/peers/value.rs:52–59`) and `poly.len().max(1)` computes (0,0), in place of Needle's actual centroid (2539.567, −123). A second entrance silently replaces the first. `tools/rs/seoul-facades/src/game/ground/band.rs:113–129,145–149` then selects the nearest bay to the wrong point, which `tools/rs/seoul-facades/src/page/extras.rs:155–174` writes back as the next seed. Other geometry checks may block output but do not establish source uniqueness. Static read of the seed and consumer. Require one nondegenerate entrance per tower and test empty, duplicate and valid prior openings alongside `tools/rs/seoul-facades/tests/game_ground.rs:1120–1128`. Small, preserve the explicit design to retain the previous side.

### VO-31 | Medium | Strong evidence | Reliability | Site can wait forever when invoked under a multi-slot holder

`tools/rs/seoul-site/src/section/entry.rs:63–68` constructs a pool with `inherited_slots` and asks for `pool.size()` workers with caching off. That helper returns only 0 or 1 (`tools/rs/common/src/machine_lock/mod.rs:142–146`). `tools/rs/graph/src/exec/mod.rs:143–159` takes all slots before starting workers. Under an ancestor holding K>1 slots in a pool of N, Site uses one inherited slot and blocks requesting N−1 more when only N−K are available (`tools/rs/common/src/machine_lock/pool.rs:277–286,311–338`). The parent awaits the child. A wrapped `site_plan --check` under the 4-slot build or 8-slot check profile illustrates the risk (`tools/rs/mhold/src/caps.rs:12–16,94–99`). The hold wrapper is designed for commands that take no slots, so this is a nested invocation hazard, not a demonstrated default-path hang. Use the held count and bound workers to it under a holder as `tools/rs/numerics/src/jobs.rs:42–49` does. Exercise a nested ancestor holding two of four slots with a bounded deadline plus a standalone run. Small, coordinate with machine-pool ownership and existing single-slot callers. Static proof only.

## Progress 2026-12-26 06:11:48 UTC

Followed checked vs unchecked Towers runs, tower index and element serialization, directory enumeration, graph workers, machine-pool leases, Site and Tower/Below input handling. Source controls confirmed for blocked Site publication, decode on ordinary cache hits, corrupt-entry miss handling, partitioned graph state, and worker panic conversion and queued-job skip. Rejected a broad claim that omitting heads.json from DATA_FILES necessarily stales output. Tower places and seat fit are included in the explicit key and heads are read anew. No intentional hang, cache mutation or Rust test run. Next investigate geometry predicates and plan checks before moving to assets. No interruption.

```
D tools/rs/seoul-facades/src/run.rs
D tools/rs/seoul-facades/src/run/entries.rs
D tools/rs/seoul-facades/src/game/ground/places.rs
S tools/rs/seoul-facades/src/game/ground/band.rs
S tools/rs/seoul-facades/src/game/ground.rs
S tools/rs/seoul-facades/src/run/openings.rs
S tools/rs/seoul-facades/tests/game_ground.rs
S tools/rs/seoul-facades/build.rs
S tools/rs/seoul-core/src/peers/value.rs
D tools/rs/cache/src/store.rs
S tools/rs/cache/src/code_hash.rs
S tools/rs/cache/src/closure.rs
S tools/rs/cache/src/lib.rs
S tools/rs/cache/tests/store.rs
S tools/rs/graph/src/key.rs
D tools/rs/graph/src/exec/mod.rs
D tools/rs/graph/src/exec/worker.rs
S tools/rs/graph/src/exec/state.rs
S tools/rs/graph/tests/run.rs
S tools/rs/graph/tests/failures.rs
S tools/rs/common/src/machine_lock/mod.rs
S tools/rs/common/src/machine_lock/held.rs
S tools/rs/common/src/machine_lock/pool.rs
D tools/rs/seoul-site/src/section/entry.rs
S tools/rs/seoul-site/src/bin/site_plan.rs
S tools/rs/mhold/src/caps.rs
S tools/rs/mhold/src/hold.rs
S tools/rs/numerics/src/jobs.rs
S tools/rs/mjob/src/runner/job.rs
S tools/rs/check.sh
S tools/rs/suites/src/record.rs
```

### VO-32 | Medium | Confirmed | Reliability | Towers walk verdict omits collision rows merged after the flood

`tools/rs/seoul-facades/src/run/tower.rs:171–208,324–329` computes joint routes from `ground.clone()` plus the interface. Glazing, hall, details and fit-out merge later (:406–452). `tools/rs/seoul-facades/src/run/checks.rs:190–196` and `tools/rs/seoul-facades/src/checks/joint.rs:185–216` then report those earlier route and guard results. `game/fitout.rs:208–230` in that crate checks package ID ownership, while `game/fitout/pieces.rs:107–118` creates collidable fixtures. A validly owned bench cutting the required width across a previously reached lobby endpoint can leave all these walk verdicts unchanged, although that row would block the flood in `game/ground/check/walk.rs:109–125,177–184`. A package can provide its own clearance checks. GUST's current lobby stub is empty (`game/fitout/gust_lobby.rs:21–24`), so this is a proven coverage hole and no assertion of an existing blocked lobby. Include relevant final colliding rows in the ground assertion or independently verify package keep-outs against the same routes. Test a colliding bench narrowing an endpoint and an identical decor-only control in addition to `tools/rs/seoul-facades/tests/game_ground.rs:215–237`. Medium complexity, exclude intentional movers and keep the relevant height window local.

### VO-33 | Medium | Confirmed | Performance | The ground flood allocates transient vectors at every visited point

Towers checks `tools/rs/seoul-facades/src/game/ground/check/walk.rs:195–225,249–296` build a `Vec` of at most four adjacent indexes inside each queue iteration and collect another `Vec<f64>` for each neighbour's riser-compatible tops. The latter is read once. Every checked tower repeats the flood per distinct start/width (`tools/rs/seoul-facades/src/run/tower.rs:182–196`). An interior visit on a single-level floor with four traversable neighbours entails one nonempty neighbour list and four nonempty step lists, including already visited cells. At STEP 0.5, 100×100 studs represent roughly 40,000 cells, about 200,000 short-lived lists in that illustrative open case, unmeasured. Traverse fixed neighbours and borrow the matching tops directly, preserving the distinction between no step and a seen or blocked step. Small, verify identical reached, visited and unguarded sequences and measure allocation counts and flood time in `tools/rs/seoul-facades/tests/game_ground.rs:215–237`. Tradeoff is slightly more explicit iteration.

## Progress 2026-12-26 06:14:43 UTC

Investigated prepared SAT and GJK boundaries, keep-out membership, broadphase, declaration and visibility handling, actual tower coplanar and route checks, then began locating plan and export contracts. Rejected raising a missing clearance expansion because KeepOut already stores inflated solids. Duplicate IDs are rejected, same-finish coplanarity has a separate texture switch, overlapping face direction is deliberately one-sided, and grid overflow still tests intersections. The Towers CLI names partial and external checks explicitly. The direct route constants 1 and 8.5 agree with the current exported Plan. Geometry was inspected statically with source tests, not exercised in a place. Next inspect plan freshness and asset generation. No interruption.

```
S tools/rs/geom/src/aabb.rs
S tools/rs/geom/src/sat.rs
S tools/rs/geom/src/gjk/mod.rs
S tools/rs/geom/src/prepared/mod.rs
S tools/rs/keepout/src/check.rs
S tools/rs/keepout/src/place.rs
S tools/rs/keepout/src/registry.rs
S tools/rs/keepout/src/keepout.rs
S tools/rs/spatial/src/lib.rs
S tools/rs/planar/src/coplanar.rs
S tools/rs/planar/tests/coplanar.rs
S tools/rs/clash/src/lib.rs
D tools/rs/clash/src/broad.rs
S tools/rs/clash/src/check.rs
S tools/rs/clash/src/contacts.rs
S tools/rs/clash/src/store.rs
D tools/rs/clash/src/run.rs
S tools/rs/clash/src/visibility.rs
S tools/rs/clash/tests/clash_test.rs
D tools/rs/seoul-facades/src/checks/coplanar.rs
S tools/rs/seoul-facades/src/checks/joint.rs
S tools/rs/seoul-facades/src/checks/walks.rs
S tools/rs/seoul-facades/src/run/checks.rs
D tools/rs/seoul-facades/src/game/ground/check/walk.rs
D tools/rs/seoul-facades/src/run/tower.rs
S tools/rs/seoul-facades/src/game/fitout.rs
S tools/rs/seoul-facades/src/game/fitout/gust_lobby.rs
S tools/rs/seoul-facades/src/game/fitout/pieces.rs
S tools/rs/seoul-facades/src/game/hall/mod.rs
S tools/rs/seoul-facades/src/game/hall/keep.rs
S studio/build/Plan.luau
S docs/ops/plan.md
```

### VO-34 | Medium | Confirmed | Bug | A fitting flush against the library can vanish from the UMBRA width check

Plan geometry in both implementations. `plans/render_plan.py:4019–4042` and `tools/rs/plan/src/checks/overhead.rs:127–161` promise the least clear width along the spine, but form the wall only from rows whose start is at the structural wall, then take only `b.rect[0] > left` for the other boundary. A second piece starting exactly at the first piece's outer face belongs to neither set. `studio/build/Plan.luau:123,631–632,983` puts the structural face at 146 and library at 146–147.5. At y=39.5 the clean fixture `tools/rs/plan/tests/fixtures/checks.out:102` gives 12.05 to the cluster. Register a 0.5-deep trim from x=147.5 to 148 across y=39–42. At every interior sample the test still measures from 147.5 and accepts 12.05. The clear gap is 11.55 against the binding 12. The 6-wide library walk target (Plan:1312) does not ensure this width. This is a counterexample to the check, not a claim of bad current clearance.

Merge touching and overlapping intervals from the west before measuring east. Regression should compare flush, slightly overlapping and genuinely separated pieces plus the clean fixture. Small algorithm change in the active generator, moderate parity and frozen-source coordination. Preserve legitimate small detached gaps and the project's geometric tolerance.

### VO-35 | Low | Confirmed | Bug | Exactly coincident room lights escape overhead checks

HWA. `plans/render_plan.py:1356–1359,4055–4068` and `tools/rs/plan/src/checks/overhead.rs:224–242` promise clearance from every other piece but remove **all** matches via `q != (x, y)` or `**q != [x, y]`. Repeat the first (43,220) row from `studio/build/Plan.luau:803–812` instead of changing its coordinates. Both tests now exclude both copies, leaving the same nearest external distance for each. Services see the same minimum as before. `studio/build/Build/ZonesLowerHwa.luau:210–215` creates a model and downlight per entry, with the same name for both. The clean fixture (checks.out:103) and current eight unique rows do not expose this. A near match is correctly rejected.

Exclude one indexed self or explicitly reject coincident inputs. Low complexity, with shared Python and Rust parity considerations. Add a coincident room pair and a room light on a rod alongside an ordinary noncoincident row. Keep legitimate reuse in separate floors outside the check.

### VO-36 | Medium | Confirmed | Bug | Studio fallback can fill an image slot with a mesh ID

Asset registration. `tools/rs/README.md:718–730,736–740` requires matching type and defines the Studio fallback for Mesh uploads. `tools/rs/idfill/src/fill.rs:215–246` skips only `entry.kind == MODEL`. An open Image with a same-name Model in the account export enters `waiting`, even if it has a filtered Image candidate. The snippet returns the sole MeshPart's MeshId (`tools/rs/idfill/src/studio.rs:38–43`). On the next invocation `state.assign(index, &id, How::Studio)` accepts this as an Image. A single open Image A, only Model A in CSV and readback A plus a unique numeric mesh ID therefore print PASS and produce a broken texture binding. Exact Image matches never reach this branch. The positive Mesh readback and unmatched Image in `tools/rs/idfill/tests/fill.rs:212–251,353–400` lack the same-name collision.

Limit this fallback to Mesh uploads, keeping all other types open for type-specific matching. Small local correction, test missing and filtered Image rows with a same-name Model, preserve the valid Mesh path. Existing generated ID lists would need independent type verification if affected.

### VO-37 | Medium | Confirmed | Reliability | A partially filled upload list can pass with duplicate or invalid IDs

`tools/rs/idfill/src/list.rs:109–122` keeps any nonempty cell, `tools/rs/idfill/src/fill.rs:151–156,185–200` inserts it into `claimed` without checking replacement and considers only blanks for proposals. `tools/rs/idfill/src/run.rs:92–104` counts these as kept and prints `PASS` on no problems. Two distinct prefilled Mesh rows with the same numeric ID, or a cell containing a placeholder word, leave no open entries and no problems with a valid export. The duplicate guard for proposed IDs in `tests/fill.rs:185–204` does not cover this. The result certifies an unusable mapping despite the uniqueness promise in `tools/rs/README.md:730`.

Validate positive canonical ID format and uniqueness at ingestion and report both conflicting names without changing the kept cells. Small, account for any supported URI notation and exclude the separate reused-swatches table as the current Markdown parser does. Test both formats, already duplicated values, malformed cells and a unique prefilled plus valid new row.

## Progress 2026-12-26 06:17:34 UTC

Compared the Python and Rust floor checks, generated room/light coordinates, and actual builder. The current eight room fixtures are unique. Rejected a blanket CLI failure claim since clearance reports have diagnostic-only behavior in the source and blocked arrivals have a specific preservation test. The printed clean oracle does not establish negative coverage. Followed ID export type matching, existing values, Studio readback and command status through tests. Exact duplicate proposals and numeric CSV validation are positive guards, while alternate paths differ. No runtime tool invocation. A further automatic context compaction occurred after the last entry, with no lost work or action outside this report. Remaining work includes table meshes, Blender, animation registry and delivery cross-checks.

```
D tools/rs/plan/src/main.rs
D tools/rs/plan/src/checks/mod.rs
D tools/rs/plan/src/checks/overhead.rs
S tools/rs/plan/src/checks/kit.rs
S tools/rs/plan/src/checks/walk.rs
S tools/rs/plan/tests/drift.rs
D tools/rs/plan/tests/checks.rs
S tools/rs/plan/tests/fixtures/checks.out
S plans/render_plan.py
M plans/export_luau.py
S studio/build/Plan.luau
S studio/build/Build/ZonesLowerHwa.luau
S tools/rs/README.md
D tools/rs/idfill/src/fill.rs
D tools/rs/idfill/src/run.rs
D tools/rs/idfill/src/list.rs
S tools/rs/idfill/src/studio.rs
S tools/rs/idfill/src/csv.rs
S tools/rs/idfill/src/cli.rs
S tools/rs/idfill/tests/fill.rs
```

### VO-38 | Medium | Confirmed | Reliability | ID export's second write can destroy its own input

`tools/rs/idfill/src/cli.rs:63–100` accepts independent `--out` and `--snippet` paths with no disjointness check. `tools/rs/idfill/src/run.rs:31–44,51–61,81–84` checks `out.exists()` before parsing, then calls `fs::write` both times. With the existing test fixture containing a waiting Model, a fresh output and the upload list also supplied as the snippet path, the second write replaces the original list with Luau without force. Using the new output path for both replaces the filled list after the report has counted it. Concurrent runs can also both pass the preflight check before truncating the same output. The sequential existing-output check in `tools/rs/idfill/tests/fill.rs:418–453` covers none of these. The intended input-preserving workflow and no-clobber promise are in `tools/rs/README.md:736–744`.

Validate distinct input and output files, including aliases, before publishing either artifact. Use exclusive creation for unforced new output. Moderate filesystem work, with explicit handling for rerunning an intentional snippet update and existing symlinks. Regress the two collisions, competing writers, and a force rerun against disposable fixtures.

### VO-39 | Medium | Confirmed | Reliability | Cosmetic generator can publish a partial or stale catalogue as successful

`tools/meshes/README.md:42–54` instructs repeated batch directories and deterministic regeneration before constructing shared templates. `tools/meshes/gen_catalogue_meshes.py:161–168,181–193` uses `os.walk(out)` without an error handler, stores `items[m["item"]] = m["meshes"]` and asserts only that the combined dictionary is nonempty. One valid directory and a mistyped second directory yield a successful rewrite with the latter batch absent. Two batches exporting different versions of one item silently keep whichever was visited last, even if stale. Sorting keys when rendering cannot select the correct version. The neighboring Rust table generator rejects duplicate items at `tools/rs/tablemeshes/src/generate/manifest.rs:360–367`, a useful positive control. Its `find` also propagates initial read errors, though individual iterator errors are dropped at lines 324–327.

Require successful enumeration of each requested root and reject conflicting manifest origins before replacing the generated module. Small to moderate, respect the frozen Python/tooling rule and legitimate multi-batch use. Regression should preserve existing output for a missing second root, unreadable child or duplicate, and produce identical output when disjoint roots are reordered. No live template changes were attempted.

### VO-40 | Medium | Confirmed | Bug | Invalid mesh URLs are counted as complete by both asset generators

`tools/rs/tablemeshes/src/generate/ids.rs:16–35` accepts all numbers and nonempty strings, even `rbxassetid://` alone. `generate/mod.rs:365–378` asks only `is_some()`. `tools/meshes/gen_catalogue_meshes.py:114–116,137–147` prefixes anything non-null, even an empty string or an already prefixed URL. The generated `studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau:24185–24210` and legacy generator's `completeList` (lines 72–86) check only nil. A pasted placeholder or malformed ID for a map can therefore promote an unfinished asset past the parts fallback. `FoodMeshModels.luau:160–180` still checks the templates root and the cloner can reject a missing template. Neither recovers the false generator verdict. The Rust negative tests (ids.rs:58–62) reject containers, not malformed scalar IDs.

I compared the actual checked-in registry values and generated references. All 910 unique non-null table IDs and 217 unique non-null cosmetic IDs are positive decimal values and exactly cover their generated URL sets. The issue affects regeneration, not the present sets. Validate a canonical positive decimal payload before URL generation, preserving null and the agreed empty-value behavior. Small with two toolchains and legacy parity considerations. Test zero, negatives, fractions, malformed prefixes, a valid prefixed ID and null through completion.

### VO-41 | Medium | Confirmed | Bug | Upload folder contents disagree with the new batch on a rerun

Blender batch packaging. `tools/meshes/lib/export.py:221–240` promises “exactly the files to upload” and uses `os.makedirs(upload_dir, exist_ok=True)`, copies current rows and rewrites the two lists. It never checks for files left from an older run. Both `tools/meshes/build.py:101–104` and `tools/meshes/build_table.py:149–153` use it. First package a batch containing a shared swatch. Repeat into the same folder with that swatch now in a prior batch's `--uploaded` list. The `if name in done` branch correctly skips the copy, but the previous PNG remains in the user's bulk import folder while the TSV excludes it. That can generate duplicate dashboard records and ambiguous ID matching. The same issue occurs when a mesh is removed or renamed.

Use a fresh staging directory or refuse a nonempty destination that cannot be reconciled safely. Do not indiscriminately delete files. Small integration change subject to the frozen-tool rule, test reruns with a now-shared swatch, a removed mesh and unrelated user files. Verify the package file set matches its list and existing user files remain safe.

### VO-42 | Medium | Confirmed | Reliability | Reusing an upload name across batches bypasses mesh equivalence

`docs/detail-notes/72/mesh-contract.md:67–69` requires identical geometry and UVs for a shared mesh. `tools/meshes/lib/table_export.py:88–101` stamps the geometry and `tools/meshes/lib/export.py:155–172` compares it within one output root. But `earlier_names` (195–203) records only the first TSV column, and `write_upload_folder` (225–234) classifies the new mesh as already uploaded solely by name. The current-root comparison cannot see a different FBX from the previous batch. Regenerate a shared vessel in a second root after moving one UV and refer to the first upload directory. The second upload is suppressed, its geometry check has only one sample and `write_batch` (212–216) retains the old ID. The new atlas is now used on the earlier layout. This can happen with completely fresh destination folders, independently of VO-41.

Carry and compare the canonical mesh signature and upload type across batches before reuse. Require explicit resolution for a changed payload. Moderate, with a backward-compatibility question for older TSVs. Check identical builds, a changed UV and same-name type collision across roots, keeping intended swatch reuse.

### VO-43 | Medium | Confirmed | Reliability | The table mesh export can finish successfully after a failed box check

`tools/meshes/lib/table_export.py:94–102` compares reimported FBX bounds to the intended local dimensions, recording `reimport_ok` against `CHECK_TOLERANCE` (0.001 studs in `lib/export.py:22`). A 0.01-stud discrepancy reaches `tools/meshes/build_table.py:107–110,145–157` as a printed False, followed by list/ID generation and normal completion. The documented Rust wrapper forwards process status only (`tools/rs/tablemeshes/src/blender.rs:61–72`), and `generate/manifest.rs:192–229` ignores that flag. An upload can therefore be promoted with an already measured mismatch between geometry and placement. The cosmetics wrapper correctly exits 1 on the very same output (`tools/meshes/export_all.sh:24–32`, tested by `tools/rs/tablemeshes/tests/blender.rs:123–164`).

Fail the export verdict before packaging or accept only explicitly checked manifests for publishing. Small to moderate integration work. Retain diagnostics and distinguish older manifests lacking metadata. Test a bad reimport with normal Blender exit, a genuine process error, and a clean export, asserting the upload list and runtime table do not advance on failure.

## Progress 2026-12-26 06:20:28 UTC

Compared upload registries with generated Luau by extracting all URL payloads. All 4,904 references in FoodMeshes and 344 in CatalogueMeshes agree as sets with non-null IDs. Cosmetic null placeholders total 28. Fourteen names occur in both registries and twelve swatches have different IDs, which alone does not prove differing texture content. Direct offline runs of both template plan tests below ended ALL PASS, including 594 generated templates, 572 appearances and zero incomplete table items or finishes. Verified failed creation explicitly falls back to parts and one cosmetics wrapper catches bad reimports. Brief 83 item 6 describes a later newest-row behavior while the current ID utility documents ambiguity and its tests enforce that. Treated this as a pending requirements discrepancy. No Blender, uploads, Studio or Rust runs. Next are template reuse, animations and delivery wrappers.

```
S docs/detail-notes/72/mesh-contract.md
D tools/rs/idfill/src/main.rs
D tools/rs/idfill/src/cli.rs
D tools/rs/tablemeshes/src/generate/ids.rs
D tools/rs/tablemeshes/src/generate/manifest.rs
S tools/rs/tablemeshes/src/generate/mod.rs
D tools/rs/tablemeshes/src/blender.rs
S tools/rs/tablemeshes/tests/blender.rs
S tools/meshes/README.md
D tools/meshes/gen_catalogue_meshes.py
D tools/meshes/lib/export.py
D tools/meshes/lib/table_export.py
S tools/meshes/lib/bake.py
S tools/meshes/build.py
S tools/meshes/build_table.py
D tools/meshes/export_all.sh
M tools/meshes/table_ids.json
M tools/meshes/ids.json
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshes.luau
M studio/services/ReplicatedStorage/DalbitProfile/CatalogueMeshes.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau
S studio/services/ReplicatedStorage/DalbitFood/FoodMeshRules.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshes.luau
S studio/build/Build/CosmeticMeshes.luau
S studio/build/Build/FoodMeshTemplates.luau
S studio/build/tests/food_mesh_templates.luau
S studio/build/tests/cosmetic_meshes.luau
```

### VO-44 | Low | Confirmed | Performance | A cold template build scans the growing root once per new upload

`studio/build/Build/FoodMeshTemplates.luau:140–145,159–165,197–210` enumerates existing children once for the plan, then `clear` allocates and walks `root:GetChildren()` per removal and per built key, even on an empty start. `studio/build/Build/CosmeticMeshes.luau:140–145,195–207` has the same loop. The existing offline table template test returned 594 distinct templates. With all creates successful, a fresh pass necessarily performs 594 redundant clears and 594 × 593 / 2 = 176,121 child comparisons. A full rebuild over 594 existing entries is roughly 352,836. Counts are calculated, not elapsed Studio time. Warm keep-only builds avoid this path and asset loading may dominate on a cold one.

Index original children by key during the initial scan, including duplicate names, and remove by bucket. O(N) temporary memory and a single-writer assumption across yielding asset creation. Small to moderate. Compare local traversal time and allocated arrays separately from asset loads on empty, unchanged, duplicate and full-change builds. Preserve duplicate cleanup and failed-build fallback.

### VO-45 | Medium | Confirmed | Reliability | An unchanged template stamp conceals missing children on every rebuild

`studio/build/Build/CosmeticMeshPlan.luau:53–75` keeps a unique folder solely on fingerprint equality. Both template builders (`studio/build/Build/FoodMeshTemplates.luau:102–135,159–165,182–202` and `studio/build/Build/CosmeticMeshes.luau:98–135,159–165,182–200`) call their local `problem` check only on new instances. Drop a mapped template's SurfaceAppearance but leave its folder and attribute intact. A rebuild records “kept”, never checks the appearance and counts whatever remains. `studio/services/ReplicatedStorage/DalbitFood/FoodMeshModels.luau:147–156` clones by name and class alone, so an undressed part reaches the game. Removing the MeshPart itself instead triggers a fallback but still fails to repair the template. Both offline plan tests passed because existing inputs expose only names and stamps.

Treat a structurally invalid existing template as dirty, sharing the local validator with newly built ones. Moderate integration, preserve cheap warm checks and verify legitimate untextured meshes. Test intact, missing part, wrong class, duplicate and missing appearance cases with unchanged stamps. IDs and map content require separate verification beyond this structural check.

### VO-46 | Medium | Confirmed | Quality | Animation upload instructions diverge from the current registry and process

`studio/anim/README.md:287–311,473–506` says the eating IDs are zero and asks the user to publish in Studio and send IDs to an integrator. `studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau:239–250` already has twelve nonzero IDs for these twelve keys, including both hold variants. The binding route in `docs/ops/rules.md:192–202` assigns automated publication to the preparing agent or director, with a specific approved batch folder. The build header itself says 16 eating reactions (`studio/anim/build_anims.py:9–10`), whereas its actual output directory contains twelve. Following the local page for a registration handoff risks a redundant upload, unnecessary user work and conflicting sources for an existing ID.

Point the local page to the owning rule and authoritative key table. Replace manually synchronized readiness claims with a reproducible count of logical names, aliases and registered IDs. Small documentation and metadata effort, confirm whether any local instructions are intentionally historical. Check the twelve generated filenames through `anims/emit.py:30–36` against the Kit keys. Nonzero IDs establish registration only, not ownership or moderation status.

### VO-47 | Medium | Confirmed | Reliability | Failed animation validation still replaces mapped outputs

`studio/anim/anims/npc.py:261–275`, `sets/eating.py:171–185` and `sets/dj.py:783–790` accumulate errors then unconditionally call `write_animation` or write timing data. `studio/anim/anims/emit.py:131–134` opens the destination with `"w"`. The parallel parent at `studio/anim/build_anims.py:130–155` checks the status only after collection and can also rewrite the timing module first. For example a failed upper-body fit produces a FAIL exit and still replaces its KeyframeSequence. If a later worker raises, only a subset of files may have been replaced. `default.project.json:29–30` maps the output directory to ServerStorage, so another consumer can see the failed candidate without any commit or upload. No such writes were run in this review.

Stage outputs outside watched paths and publish only after aggregate success. Moderate multi-process coordination under the tooling migration rule. Preserve the per-set error output and deterministic order. Regress one validation error and one worker exception against sentinel outputs, plus an unchanged successful build. Keep the existing no-renaming contract for mapped files.

## Progress 2026-12-26 06:23:15 UTC

Verified both template builders' ownership, creator failures, cache keys and runtime clones. Parsed only the tracked animation XML listed below. All 150 have exactly one named KeyframeSequence matching its filename, priority 2, positive length and strictly increasing keyframe times. 79 loop and 71 are once-offs. 15,074 XML instance referents are distinct. Compared 50 distinct NPC registered IDs and all 37 Once flags with clip metadata. All matched. Compared 32 gear and 41 dance metadata durations with the corresponding XML. The initial filename-only mismatch was the explicit Liquid alias, resolved through FILE_NAMES. Did not load assets, reproduce performances or verify live moderation. Investigating the work gesture placeholders and remaining pipeline and machine-pool tools next.

```
D studio/build/Build/CosmeticMeshPlan.luau
D studio/build/Build/FoodMeshTemplates.luau
D studio/build/Build/CosmeticMeshes.luau
S studio/anim/README.md
D studio/anim/build_anims.py
D studio/anim/anims/emit.py
S studio/anim/anims/npc.py
S studio/anim/anims/sets/eating.py
S studio/anim/anims/sets/dances.py
S studio/anim/anims/sets/dj.py
S studio/anim/anims/sets/work.py
S studio/anim/anims/sets/portraits.py
S studio/anim/anims/rig.py
S studio/anim/anims/clearance.py
D studio/anim/anims/sources.py
S studio/gates/kit_source.py
S studio/services/ReplicatedStorage/DalbitShared/KitNpc.luau
S studio/club/client/DjGearTimes.luau
S studio/club/client/DanceBeats.luau
S studio/anim/rojo-check.project.json
M studio/anim/out/ArmSway.rbxmx
M studio/anim/out/Bounce.rbxmx
M studio/anim/out/Bow.rbxmx
M studio/anim/out/CarryTray.rbxmx
M studio/anim/out/Celeb/AutographSign.rbxmx
M studio/anim/out/Celeb/CartLadle.rbxmx
M studio/anim/out/Celeb/CartPour.rbxmx
M studio/anim/out/Celeb/CartWipe.rbxmx
M studio/anim/out/Celeb/FanCheer.rbxmx
M studio/anim/out/Celeb/GlassHold.rbxmx
M studio/anim/out/Celeb/GuardScan.rbxmx
M studio/anim/out/Celeb/PaparazziShoot.rbxmx
M studio/anim/out/Celeb/PhotoPose.rbxmx
M studio/anim/out/Celeb/StarWave.rbxmx
M studio/anim/out/Chat.rbxmx
M studio/anim/out/Cook.rbxmx
M studio/anim/out/DJ/DjgCueA.rbxmx
M studio/anim/out/DJ/DjgCueB.rbxmx
M studio/anim/out/DJ/DjgDropBass.rbxmx
M studio/anim/out/DJ/DjgDropFilter.rbxmx
M studio/anim/out/DJ/DjgDropSlamA.rbxmx
M studio/anim/out/DJ/DjgDropSlamB.rbxmx
M studio/anim/out/DJ/DjgEqSwapA.rbxmx
M studio/anim/out/DJ/DjgEqSwapB.rbxmx
M studio/anim/out/DJ/DjgFaderA.rbxmx
M studio/anim/out/DJ/DjgFaderB.rbxmx
M studio/anim/out/DJ/DjgFilter.rbxmx
M studio/anim/out/DJ/DjgGroove.rbxmx
M studio/anim/out/DJ/DjgHandsUp.rbxmx
M studio/anim/out/DJ/DjgJogFindA.rbxmx
M studio/anim/out/DJ/DjgJogFindB.rbxmx
M studio/anim/out/DJ/DjgLoad.rbxmx
M studio/anim/out/DJ/DjgMixCueA.rbxmx
M studio/anim/out/DJ/DjgMixCueB.rbxmx
M studio/anim/out/DJ/DjgNudgeA.rbxmx
M studio/anim/out/DJ/DjgNudgeB.rbxmx
M studio/anim/out/DJ/DjgPhonesUp.rbxmx
M studio/anim/out/DJ/DjgPlayA.rbxmx
M studio/anim/out/DJ/DjgPlayB.rbxmx
M studio/anim/out/DJ/DjgPoint.rbxmx
M studio/anim/out/DJ/DjgPrepJogA.rbxmx
M studio/anim/out/DJ/DjgPrepJogB.rbxmx
M studio/anim/out/DJ/DjgPrepLaptop.rbxmx
M studio/anim/out/DJ/DjgPrepPhonesN.rbxmx
M studio/anim/out/DJ/DjgPrepPhonesS.rbxmx
M studio/anim/out/DJ/DjgRide.rbxmx
M studio/anim/out/DJ/DjgSway.rbxmx
M studio/anim/out/DJ/DjgWave.rbxmx
M studio/anim/out/Dining/ChaserRelief.rbxmx
M studio/anim/out/Dining/FeedTablemate.rbxmx
M studio/anim/out/Dining/HiccupHop.rbxmx
M studio/anim/out/Dining/SpoonStew.rbxmx
M studio/anim/out/Dining/Swig.rbxmx
M studio/anim/out/Dining/SwigL.rbxmx
M studio/anim/out/Dining/TipsySway.rbxmx
M studio/anim/out/Dining/ToastRaise.rbxmx
M studio/anim/out/Dining/ToastRaiseL.rbxmx
M studio/anim/out/Dining/WobblyWalk.rbxmx
M studio/anim/out/DjDecks.rbxmx
M studio/anim/out/DjHandsUp.rbxmx
M studio/anim/out/DjHeadphone.rbxmx
M studio/anim/out/DjPoint.rbxmx
M studio/anim/out/DjWave.rbxmx
M studio/anim/out/Drink.rbxmx
M studio/anim/out/Eat.rbxmx
M studio/anim/out/FistPump.rbxmx
M studio/anim/out/Food/BurnLaugh.rbxmx
M studio/anim/out/Food/CheckPresent.rbxmx
M studio/anim/out/Food/ChopsticksPick.rbxmx
M studio/anim/out/Food/FanSmoke.rbxmx
M studio/anim/out/Food/FirstBiteNod.rbxmx
M studio/anim/out/Food/GrateSwap.rbxmx
M studio/anim/out/Food/LiftLoad.rbxmx
M studio/anim/out/Food/LiftUnload.rbxmx
M studio/anim/out/Food/PlateClear.rbxmx
M studio/anim/out/Food/PourTwoHanded.rbxmx
M studio/anim/out/Food/ScissorsCut.rbxmx
M studio/anim/out/Food/SsamWrap.rbxmx
M studio/anim/out/Food/TongsFlip.rbxmx
M studio/anim/out/Food/TongsPlace.rbxmx
M studio/anim/out/Food/TraySetDown.rbxmx
M studio/anim/out/Grill.rbxmx
M studio/anim/out/HandsUpWave.rbxmx
M studio/anim/out/Hardstyle/BerlinSway.rbxmx
M studio/anim/out/Hardstyle/CuttingShapes.rbxmx
M studio/anim/out/Hardstyle/Glowsticks.rbxmx
M studio/anim/out/Hardstyle/Hakken.rbxmx
M studio/anim/out/Hardstyle/Jacking.rbxmx
M studio/anim/out/Hardstyle/Jumpstyle.rbxmx
M studio/anim/out/Hardstyle/JumpstyleMirror.rbxmx
M studio/anim/out/Hardstyle/RunningMan.rbxmx
M studio/anim/out/Hardstyle/Stomp.rbxmx
M studio/anim/out/Hardstyle/TStep.rbxmx
M studio/anim/out/Jump.rbxmx
M studio/anim/out/Laugh.rbxmx
M studio/anim/out/Pour.rbxmx
M studio/anim/out/Shop/CapFlick.rbxmx
M studio/anim/out/Shop/CheersToAll.rbxmx
M studio/anim/out/Shop/DeepBow.rbxmx
M studio/anim/out/Shop/FingerHeart.rbxmx
M studio/anim/out/Shop/HardstyleKick.rbxmx
M studio/anim/out/Shop/HeelTurn.rbxmx
M studio/anim/out/Shop/ShuffleKick.rbxmx
M studio/anim/out/Shop/SteelStomp.rbxmx
M studio/anim/out/Shop/Tutting.rbxmx
M studio/anim/out/Shop/Waacking.rbxmx
M studio/anim/out/Shuffle.rbxmx
M studio/anim/out/Spin.rbxmx
M studio/anim/out/Tablet.rbxmx
M studio/anim/out/Toast.rbxmx
M studio/anim/out/TwoStep.rbxmx
M studio/anim/out/eating/DoubleNod.rbxmx
M studio/anim/out/eating/GentleTap.rbxmx
M studio/anim/out/eating/GentleTapL.rbxmx
M studio/anim/out/eating/LeanIn.rbxmx
M studio/anim/out/eating/PourAssist.rbxmx
M studio/anim/out/eating/PourAssistL.rbxmx
M studio/anim/out/eating/SettleBack.rbxmx
M studio/anim/out/eating/SideShake.rbxmx
M studio/anim/out/eating/SideTilt.rbxmx
M studio/anim/out/eating/SlowNod.rbxmx
M studio/anim/out/eating/SlowSigh.rbxmx
M studio/anim/out/eating/TurnAside.rbxmx
M studio/anim/out/features34/GriddleFlip.rbxmx
M studio/anim/out/features34/GuitarStrum.rbxmx
M studio/anim/out/features34/HandOverHeadWalk.rbxmx
M studio/anim/out/features34/OverarmThrow.rbxmx
M studio/anim/out/features34/SeatArmOverBack.rbxmx
M studio/anim/out/features34/SeatChinRest.rbxmx
M studio/anim/out/features34/SeatCrossLegs.rbxmx
M studio/anim/out/features34/SeatLeanBack.rbxmx
M studio/anim/out/features34/UmbrellaWalk.rbxmx
M studio/anim/out/portraits/PortraitArmsCrossed.rbxmx
M studio/anim/out/portraits/PortraitCheekV.rbxmx
M studio/anim/out/portraits/PortraitChinRest.rbxmx
M studio/anim/out/portraits/PortraitFingerHeart.rbxmx
M studio/anim/out/portraits/PortraitHandOnHip.rbxmx
M studio/anim/out/portraits/PortraitHeadphoneHand.rbxmx
M studio/anim/out/portraits/PortraitHeadsetFist.rbxmx
M studio/anim/out/portraits/PortraitHeartOverhead.rbxmx
M studio/anim/out/portraits/PortraitHeldWave.rbxmx
M studio/anim/out/portraits/PortraitHelmetCarry.rbxmx
M studio/anim/out/portraits/PortraitLookBack.rbxmx
M studio/anim/out/premium/FireworkCheers.rbxmx
M studio/anim/out/premium/Float.rbxmx
M studio/anim/out/premium/SkyStep.rbxmx
M studio/anim/out/tools/HoldFoodChest.rbxmx
M studio/anim/out/tools/HoldFoodChestLeft.rbxmx
M studio/anim/out/work/WorkPoint.rbxmx
M studio/anim/out/work/WorkShake.rbxmx
```

### VO-48 | Medium | Confirmed | Quality | The expected rebuild history omits the source of directory signs

`tools/rs/mturn/src/roots.rs:43` and `tools/rs/mturn/src/expected.rs:93–100` deliberately filter to `["studio/build", "studio/context"]`, matching the command in `docs/ops/rules.md:274–278`. The same rule requires accounting for all Kit changes affecting the live build (283–286). `studio/gates/kit_modules.txt:2–26` lists 25 other shared source paths. In particular `studio/services/ReplicatedStorage/DalbitShared/KitVenues.luau:26` defines the directory title and `studio/build/KitVenues.luau` forwards it into `studio/build/Kit.luau:7971–7973`, used at `studio/build/Build/Circulation.luau:473–476`. A title-only commit leaves the forwarder unchanged and yields no entry in the prescribed history, even with a perfectly fresh require and a new sign in the trial. The writer's stop-on-unexpected-diff rule protects the live place, at the cost of a failed turn and manual reconstruction. This differs from the stale module issue in VO-18.

Keep the required two paths and explicitly surface external build inputs from the existing source list or a dependency projection, with the same instruction in the role and rules. Moderate scope. The fixture at `tools/rs/mturn/tests/expected_test.rs:109–153` distinguishes unrelated paths. Add shared-only sign and unrelated gameplay commits, preserving a clear distinction between candidate dependencies and verified output changes.

### VO-49 | Medium | Confirmed | Reliability | A failed job can publish a successful exit in its final report

The job runner's report promises the final code including failed job steps (`tools/rs/mjob/src/report.rs:32–33,118`). `tools/rs/mjob/src/runner/job.rs:104–130,305–320` renders it **before** cleanup. A check returning zero followed by a failing `git worktree remove` or `git worktree prune` (`tools/rs/mjob/src/git.rs:51–55`) calls `failed` (136–138), changing a zero to 125. The log, process and status say 125 but `tools/rs/mjob/src/main.rs:76–87` prints the already written report, still “exit 0”, with no cleanup error. A reader using the advertised report can hand off success with a stranded worktree. Earlier check failures retain their nonzero code. The setup, bad-ref and worker tests in `tools/rs/mjob/tests/run.rs:87–139,187–208,278–308` do not cover this late failure.

Finalize the report with the same verdict as the log before DONE, keeping any separate check-only code explicit. Small to moderate, preserve waiter ordering and handle report write failure. Simulate failed removal after successful check and verify report, CLI exit, DONE, check-in and status agree.

**VO-31 additional scope.** `tools/rs/mjob/src/main.rs:63`, `runner/job.rs:184–193,212–230` use the same single inherited slot and pool-size clamp. With an ancestor holding two slots in a pool of eight, the `seoul-check` job takes one inherited slot and requests seven more despite having at most six available (`tools/rs/mjob/src/checks.rs:96–106`, `studio/context/seoul_fork.py:40`). The stop flag does poll while waiting (job.rs:228–246) so explicit termination can rescue the wait. This is additional evidence of the nested pattern, not a separate defect.

### VO-50 | Medium | Confirmed | Performance | Catching up on a large log shifts every unread byte after every line

`tools/rs/mjob/src/wait/tail.rs:45–63` reads an entire appended burst, copies it into `partial` then loops on `self.partial.drain(..=end).collect()`. Each front drain of a contiguous Vec moves the remaining suffix and allocates the line. A waiter first attaching to a completed 10,000-line log of 100 bytes per line reads 1 MB but shifts 100 × 9,999 × 10,000 / 2 = 4,999,500,000 bytes inside the loop. This is calculated memory traffic, not a measured delay. The operation recurs per poll's batch and delays the DONE and deadline checks at `tools/rs/mjob/src/wait/mod.rs:167–185`. Small incremental writes normally mask the quadratic case. The documented workflow preserves whole logs (`docs/BUILDER.md:171`).

Parse complete lines in one forward pass and retain only the final partial suffix. Small, preserve split UTF-8, CRLF, lock order and the final unterminated line. Measure CPU and allocations on identical content appended one line at a time versus a late attachment at 1k, 10k and 100k lines, verifying identical DONE and grouped failures.

## Progress 2026-12-26 06:26:10 UTC

Traced current Kit forwarders into the expected-history filter, checked the NUL-delimited Rojo deletion scan and found safeguards for remaining files, removed folders and invalid served refs. The two empty work gesture slots are deliberately outside WorkGearConfig.Live and the current gesture smoke test covers slot names, so no live animation regression was inferred. Followed runner setup, inherited slot behavior, termination polling, process groups, check-in and late cleanup. A stop while awaiting slots is explicitly handled. Reviewed only the code and fixtures, no new worktree or job runs. Remaining checks include status coordination, wait semantics, toolchain and asset content screening.

```
S studio/services/ReplicatedStorage/DalbitWork/WorkGearConfig.luau
S studio/services/ReplicatedStorage/DalbitWork/WorkGearNames.luau
S studio/services/ReplicatedStorage/DalbitWork/tests/workgearrules.luau
S studio/services/ServerScriptService/DalbitWork/WorkGear.luau
S studio/build/KitVenues.luau
S studio/build/Build/Circulation.luau
S studio/services/ReplicatedStorage/DalbitShared/KitVenues.luau
S studio/gates/kit_modules.txt
S .claude/agents/moonlight-writer.md
D tools/rs/mturn/src/rojo.rs
D tools/rs/mturn/src/expected.rs
D tools/rs/mturn/src/roots.rs
S tools/rs/mturn/src/git.rs
S tools/rs/mturn/src/cli.rs
S tools/rs/mturn/tests/expected_test.rs
S tools/rs/mjob/src/runner/mod.rs
D tools/rs/mjob/src/runner/job.rs
S tools/rs/mjob/src/main.rs
S tools/rs/mjob/src/report.rs
S tools/rs/mjob/src/checks.rs
S tools/rs/mjob/src/git.rs
S tools/rs/mjob/src/stop.rs
S tools/rs/mjob/tests/run.rs
S tools/rs/mjob/tests/stop.rs
D tools/rs/mjob/src/wait/tail.rs
S tools/rs/mjob/src/wait/mod.rs
S tools/rs/mjob/src/wait/state.rs
S tools/rs/common/src/machine_lock/held.rs
S studio/context/seoul_fork.py
```

### VO-51 | High | Confirmed | Reliability | Automatic progress flush trusts any sibling repository on the same branch name

`tools/rs/mcheck/src/flush/run.rs:13–40` verifies the main root, but `flush/mod.rs:129–132` derives a sibling `<root>-progress` by name, and `flush/tree.rs:56–65` accepts an existing `.git` when `symbolic-ref` says “progress”. No comparison of common Git directories follows. A fresh clone at a reused path with a still-valid sibling checkout from a different clone passes both checks. `copy::copy` then puts local journal data there, and `tree::push` (151–160) uses that other checkout's origin. The lost-tree branch creation path has the correct root but does not protect existing folders. An automatic flush can consequently send progress to the wrong repository. Static call trace only, no flush or network operations performed.

Require the canonical common Git directory and worktree identity to match the intended checkout before any copy, repair, commit or push. Small. Extend the local repository fixtures at `tools/rs/mcheck/tests/flush.rs:261–312` with an unrelated sibling on the correct branch and verify zero writes or pushes, preserving normal linked-worktree recovery.

### VO-52 | High | Confirmed | Reliability | A progress flush includes unrelated local files in its push

Even in the correct linked checkout, `tools/rs/mcheck/src/flush/tree.rs:109–130` executes `git add --all`, counts the whole cached diff and commits it. `writer_of` filters names for the commit message only. `flush/run.rs:35–40` calls this regardless of the copied count, then pushes. An untracked scratch document left in the dedicated tree, a staged file outside progress, or an accidental unrelated edit is thus committed and potentially published even with no new events. The branch contract in `docs/prompts/63-status-dashboard.md:55–62` concerns daily event journals. A separate worktree reduces likelihood, but neither the flush lock nor the branch check limits the staged paths.

Refuse unrelated dirt and include only verified journal paths, including already staged changes. Moderate because recovery must support an interrupted flush's valid files. Check staged, untracked and modified non-journal files and a resumed partial journal in the existing isolated fixtures. Preserve local unrelated files and leave the remote untouched on rejection.

### VO-53 | Medium | Confirmed | Reliability | A fresh checkout silently discards new check-ins for a returning writer

`tools/rs/mcheck/src/call.rs:70–75` allocates events from the local journal. `journal.rs:58–63,116–141` starts an empty file at sequence 1, and `.gitignore:24–25` excludes the journal from a new clone. In contrast, `flush/tree.rs:73–82` can restore the progress branch from origin and `flush/copy.rs:91–107,137–152` takes the maximum previously published sequence, admitting only `*seq > after`. With writer A previously at 100, new local events 1–100 are skipped as if they were the old ones, regardless of date or content. The command can report nothing new during this entire period. `tests/flush.rs:261–279` exercises loss of the progress tree, retaining the original local journal. It supplies the next number directly. This misses loss of local numbering, violating the delivery expectation in brief 63 items 7–8.

Detect a reset or conflicting overlap explicitly and establish a durable writer sequence floor or distinct writer identity before issuing new event IDs. Moderate because dashboard replay and offline starts must remain compatible. Exercise a prepopulated local bare origin with a fresh journal, same writer, different event, and an ordinary idempotent retry.

### VO-54 | Low | Confirmed | Performance | Every warm progress flush reopens every historical writer-day file

`tools/rs/mcheck/src/flush/copy.rs:68–89,91–107,164–172` scans all date directories per local writer, repairing then reopening each file found to read its final sequence. This still happens when pending journal reads are correctly bounded by the tail optimization at lines 110–132. On 20 writers present every day for 90 days, a no-change flush performs 1,800 file existence checks, up to 3,600 file opens and 20 directory walks, before Git work. At a sustained 30-second cadence under activity (brief 63 item 8) that is up to 7,200 historical opens per minute. Counts are projected, not measured on this user's journals. The warm test at lines 185–189 checks only pending journal bytes.

Index verified high-water values by progress tree identity plus dirty state, retaining a recovery scan when the tree changes or a write is interrupted. Moderate consistency risk. Measure opens and wall time on cold and warm multi-month fixtures, including branch recreation, interrupted appends and a writer returning after a gap.

### VO-55 | Low | Confirmed | Reliability | A waiting flush for another checkout suppresses this checkout's last event

`tools/rs/mcheck/src/flush/mod.rs:126–147` derives both the pending lock and last-flush stamp solely from the machine lock, whereas `flush/due.rs:71–86` suppresses a new waiter whenever the stamp is recent and that pending lock is held. The existing waiter's command is bound to its own `paths.root`. With two separate main clones using the default machine lock and the server down, a waiting flush for A can suppress the only notify fallback for B. `flush/when.rs:58–67` coalesces the second process even if already launched. Only A's journals are read. B's last event can wait indefinitely for another call or a manual flush, beyond the interval in brief 63 item 8. Linked worktrees sharing a common root are correctly coalesced. No second checkout or detached process was started.

Keep global serialization if required but scope pending and stamp state to canonical journal root. Moderate, preserve shared-root wait coalescing. Extend the test-clock cases in `tools/rs/mcheck/tests/flush.rs:375–465` with two independent roots using one pool, checking both final events flush with no subsequent journal writes.

### VO-56 | Medium | Confirmed | Performance | Each active dashboard second rewrites the entire event history

`tools/dash/server.py:60,101–105,215–217` schedules snapshots each second when dirty. `tools/dash/hub.py:115–123,161–165` copies **all** journal events under the same lock as notifications. `tools/dash/journal.py:127–143` serializes the list into one string and fsyncs the whole file and parent. The atomic replace is useful, and idle ticks skip the work. During sustained activity a single new event triggers O(total historical bytes) CPU, memory and disk each tick. For 100,000 historical events of 200 encoded bytes each this is approximately 20 MB per snapshot and 1.2 GB per active minute, excluding temporary allocations. These are projections, not user journal measurements.

Decouple durable checkpoint cadence from the live feed using a bounded dirty-byte or time threshold and journal replay after a crash. Moderate, preserve exact deduplication and the offset/event boundary. Compare snapshot bytes, lock hold times, notify latency and restart replay with synthetic histories of 1k and 100k events, including out-of-order arrival.

### VO-57 | Low | Confirmed | Reliability | A transient snapshot failure clears its own retry flag

`tools/dash/hub.py:161–165` sets `dirty = False` before `tools/dash/server.py:101–105` calls `journal.write_snapshot`. On a temporary write or replace failure the exception is caught by the loop (server.py:238–247), while the next periodic call skips a clean hub. Without another journal change the checkpoint stays stale until a forced shutdown write, even if the disk recovers immediately. The old atomic snapshot and journal replay protect normal restart correctness, limiting impact to checkpoint freshness and recovery cost.

Acknowledge a captured generation on successful write or re-mark it dirty on error, preserving newer events. Small. Regress a one-shot replace failure followed by a timer tick with no new input and with another arrival during the failed write. The current tests were read selectively, no disk fault or daemon run was performed.

## Progress 2026-12-26 06:29:02 UTC

Reviewed the local status writer, remote-flush implementation and dashboard reader as source only. Positive cases include sequence locking, reserving a valid final JSON event missing its newline, repairing a torn output, retrying rejected pushes without force, coalescing same-root waiters and avoiding notify-only events in snapshots. Verified explicit reset and split-line cases in wait tests. The dashboard tests that exercise sockets or write were not run. Remaining checks focus on dashboard event validation, additional toolchain and generated-data inspection and final evidence consistency.

```
S tools/rs/mjob/tests/mwait.rs
S docs/prompts/63-status-dashboard.md
S .gitignore
D tools/rs/mcheck/src/journal.rs
S tools/rs/mcheck/src/call.rs
S tools/rs/mcheck/src/checkin.rs
S tools/rs/mcheck/src/notify.rs
S tools/rs/mcheck/src/root.rs
S tools/rs/mcheck/src/flush/mod.rs
D tools/rs/mcheck/src/flush/copy.rs
D tools/rs/mcheck/src/flush/tree.rs
D tools/rs/mcheck/src/flush/run.rs
S tools/rs/mcheck/src/flush/git.rs
S tools/rs/mcheck/src/flush/due.rs
D tools/rs/mcheck/src/flush/when.rs
S tools/rs/mcheck/tests/write.rs
S tools/rs/mcheck/tests/flush.rs
S tools/dash/server.py
S tools/dash/journal.py
S tools/dash/hub.py
S tools/dash/fold.py
S tools/dash/flush.py
```

### VO-58 | Medium | Confirmed | Bug | A malformed event kind can block the dashboard's journal tail

`tools/dash/events.py:75–96` type-checks the header but uses `if kind not in FIELDS` before checking that kind is a string. A journal event with a valid header and an array or object in that field raises TypeError on the dictionary lookup. `tools/dash/journal.py:92–100,114–125` only catches `ev.Malformed`, so the reader returns no chunk, updates no offset and cannot ingest the valid next line. The whole writer loop at `tools/dash/server.py:90–99,238–248` exits for that pass, then retries the same bytes indefinitely. Other writers later in sort order lose their tail updates too. A valid notify may still supply their transient state. The dashboard expects bad lines counted and skipped. `tests/test_fold.py:117–126` exercises malformed top levels and values, but no unhashable kind.

Validate field type before dispatch and isolate a failed journal read from the rest of a polling pass. Small, test a malformed kind between two good events, another writer and subsequent poll. Existing read-only FoldTest passed all six in-memory cases. TailTest was inspected only.

### VO-59 | Low | Confirmed | Reliability | An invalid numeric snapshot cursor prevents automatic recovery

`tools/dash/journal.py:42–48,154–170` rebuilds `Health(**h)` with type hints but no validation. A version-matching snapshot with a string offset passes loading. `tools/dash/server.py:108–116` labels that snapshot loaded, then `journal.read_new` (lines 103–117) fails comparing file size with the string. A negative offset instead reaches an invalid seek. Both `_first_scan` and the periodic loop catch and repeat exceptions without dropping this cursor (server.py:238–258). The fallback for invalid JSON or malformed event lists does not activate. A damaged checkpoint can therefore suppress journal recovery even when the journal itself is intact.

Validate nonnegative integer health fields, excluding booleans, and raise the existing SnapshotError on invalid values. Small. Verify wrong type, negative, legitimate pending bytes and valid offset beyond a now-shorter journal, preserving the existing reset behavior.

### VO-60 | High | Confirmed | Reliability | Container checks can pass against main after failing to enter the candidate

`tools/land.sh:377–387` mounts a physical path using `PWD:A` but builds `checks="cd ${(q)PWD}; ..."`, then trusts the child status. `docker/compose.yaml:23–24` starts the container at the main checkout. A candidate reached by a logical alias missing inside the container or inaccessible to the dropped container user can fail the directory change. The semicolon still runs the tests on main. If those tests pass, the landing prints container passed for the wrong checkout. I exercised the shell semantics in a clean zsh with an absent directory followed by pwd. The change failed, pwd showed the original main checkout, and zsh returned 0. No actual Docker run. `tools/rs/suites/tests/land_container_test.rs:216–244,276–285` inspects the mock command string and mount but does not execute a failed candidate change.

Use a single canonical mounted candidate path and make entering it a prerequisite for checks. Optionally verify candidate HEAD when available. Small, preserve external temporary worktrees and spaces in paths. Regress missing and inaccessible candidate paths against a passing main sentinel and require no suite invocation there.

### VO-61 | Medium | Confirmed | Reliability | Failed container tool installation leaves the session using a stale binary

`docker/entrypoint.sh:7,22–37,60` uses `set -u` only. An installation failure ends in `|| echo "moonlight: $stamp did not install"`, normally successful. A fingerprint failure returns 1 but its caller also continues. With a previously installed mcheck and changed crate sources, a failed Cargo update lets the requested command run with the old binary on the persistent `/opt/cargo` volume (`docker/compose.yaml:34–38`, `docker/Dockerfile:135–141`). This defeats the automatic update expectation at `docs/ops/container.md:25–26`. The WSL equivalent explicitly exits when installation fails (`docker/wsl-setup.sh:310–320`). `tools/rs/mbridge/tests/setup.rs:63–73` tests fingerprint and binary presence, not failure propagation through startup.

Fail required PATH installation explicitly before command dispatch. Keep optional components and recovery commands distinguishable. Small. Test stale stamp plus failing install, missing output, digest failure and clean cache hit using stand-ins without touching host configuration.

## Progress 2026-12-26 06:31:40 UTC

Ran `python3 -B tools/dash/tests/test_fold.py FoldTest`, six passed in memory, including out-of-order replay and terminal state. TailTest writes, so inspected it only. Followed the Docker entrypoint and PATH helper, confirmed custom bridge preservation and rollback, and compared startup with WSL's explicit installation failure handling. Reproduced the landing shell continuation locally without running Docker. Parsed 235 tracked Python sources with ast.parse and inventoried top-level literal names and item IDs without importing Blender or running generators. The only duplicate literal cosmetic item ID is an intentional throwaway sample. No duplicate literal table prefixes were found among the 86 literal builders. Dynamically computed names, Blender output and official upload status remain unverified. Next are page packing, generated artifacts, remaining instructions and final QA.

```
D tools/dash/events.py
D tools/dash/journal.py
D tools/dash/fold.py
S tools/dash/tests/test_fold.py
S tools/dash/tests/dashtest.py
S docs/ops/setup.md
S docs/ops/container.md
D docker/compose.yaml
D docker/entrypoint.sh
D docker/path-tools.sh
S docker/Dockerfile
S docker/pins.env
S docker/wsl-setup.sh
S tools/rs/mbridge/tests/setup.rs
S tools/rs/suites/tests/land_container_test.rs
S tools/rs/luaupage/src/pack.rs
S tools/rs/luaupage/src/pageset.rs
M studio/anim/anims/__init__.py
M studio/anim/anims/clearance.py
M studio/anim/anims/emit.py
M studio/anim/anims/npc.py
M studio/anim/anims/rig.py
M studio/anim/anims/sets/__init__.py
M studio/anim/anims/sets/celeb.py
M studio/anim/anims/sets/dances.py
M studio/anim/anims/sets/dining.py
M studio/anim/anims/sets/dj.py
M studio/anim/anims/sets/eating.py
M studio/anim/anims/sets/eclipse.py
M studio/anim/anims/sets/features34.py
M studio/anim/anims/sets/food.py
M studio/anim/anims/sets/hardstyle.py
M studio/anim/anims/sets/portraits.py
M studio/anim/anims/sets/premium.py
M studio/anim/anims/sets/restaurant.py
M studio/anim/anims/sets/shop.py
M studio/anim/anims/sets/tools.py
M studio/anim/anims/sets/work.py
M studio/anim/anims/sources.py
M tools/meshes/items/__init__.py
M tools/meshes/items/_batch3_common.py
M tools/meshes/items/_batch4_forms.py
M tools/meshes/items/_chop_kit.py
M tools/meshes/items/_cup_kit.py
M tools/meshes/items/_face_kit.py
M tools/meshes/items/_hand_kit.py
M tools/meshes/items/_hat_kit.py
M tools/meshes/items/_neck_kit.py
M tools/meshes/items/_pin_kit.py
M tools/meshes/items/_plate_kit.py
M tools/meshes/items/_sample.py
M tools/meshes/items/_silk_scarf.py
M tools/meshes/items/aurora_scarf.py
M tools/meshes/items/chopsticks_bangjja_brass.py
M tools/meshes/items/chopsticks_lacquer.py
M tools/meshes/items/chopsticks_najeon.py
M tools/meshes/items/chopsticks_red_lacquer.py
M tools/meshes/items/chopsticks_titanium_2100.py
M tools/meshes/items/cup_brass_soju.py
M tools/meshes/items/cup_celadon_makgeolli.py
M tools/meshes/items/cup_crystal_tumbler.py
M tools/meshes/items/cup_gold_rim_coupe.py
M tools/meshes/items/cup_onggi_shot.py
M tools/meshes/items/cup_smoke_glass_soju.py
M tools/meshes/items/face_hexa_mask.py
M tools/meshes/items/face_round_tinted.py
M tools/meshes/items/face_shield_shades_2100.py
M tools/meshes/items/gold_leaf_plate.py
M tools/meshes/items/gold_moon_chopsticks.py
M tools/meshes/items/gold_moon_cup.py
M tools/meshes/items/hand_brass_fan.py
M tools/meshes/items/hand_mugunghwa_bouquet.py
M tools/meshes/items/hand_terrace_umbrella.py
M tools/meshes/items/hand_unbroken_lightstick.py
M tools/meshes/items/head_black_cap.py
M tools/meshes/items/head_charcoal_beret.py
M tools/meshes/items/head_chefs_toque.py
M tools/meshes/items/head_club_visor.py
M tools/meshes/items/head_dj_headset.py
M tools/meshes/items/head_gat_2100.py
M tools/meshes/items/holo_lightstick.py
M tools/meshes/items/jade_tongs.py
M tools/meshes/items/lantern_umbrella.py
M tools/meshes/items/midnight_velvet_scarf.py
M tools/meshes/items/moon_halo.py
M tools/meshes/items/neck_black_chain.py
M tools/meshes/items/neck_pearl_strand.py
M tools/meshes/items/neck_scarf_ivory.py
M tools/meshes/items/neck_scarf_oxblood.py
M tools/meshes/items/neck_scarf_royal_blue.py
M tools/meshes/items/neck_scarf_signal_red.py
M tools/meshes/items/neck_scarf_teal.py
M tools/meshes/items/neon_fan.py
M tools/meshes/items/obsidian_chopsticks.py
M tools/meshes/items/pin_brass_moon.py
M tools/meshes/items/pin_crescent_enamel.py
M tools/meshes/items/pin_hexa.py
M tools/meshes/items/pin_unbroken.py
M tools/meshes/items/plate_bangjja_brass.py
M tools/meshes/items/plate_black_stoneware.py
M tools/meshes/items/plate_celadon.py
M tools/meshes/items/pocket_norigae_charm.py
M tools/meshes/items/pocket_umbra_square.py
M tools/meshes/items/starlight_shades.py
M tools/meshes/items/tongs_copper.py
M tools/meshes/items/tongs_gilt.py
M tools/meshes/items/tongs_moonstone.py
M tools/meshes/items/tongs_titanium.py
M tools/meshes/items/vip_crescent_pin.py
M tools/meshes/lib/__init__.py
M tools/meshes/lib/atlas.py
M tools/meshes/lib/bake.py
M tools/meshes/lib/ctx.py
M tools/meshes/lib/export.py
M tools/meshes/lib/fit.py
M tools/meshes/lib/frames.py
M tools/meshes/lib/geometry.py
M tools/meshes/lib/materials.py
M tools/meshes/lib/reference.py
M tools/meshes/lib/render.py
M tools/meshes/lib/table_ctx.py
M tools/meshes/lib/table_export.py
M tools/meshes/lib/table_render.py
M tools/meshes/table/__init__.py
M tools/meshes/table/_banchan.py
M tools/meshes/table/_banchan_kinds.py
M tools/meshes/table/_banchan_look.py
M tools/meshes/table/_bite.py
M tools/meshes/table/_bottles.py
M tools/meshes/table/_field.py
M tools/meshes/table/_glass_look.py
M tools/meshes/table/_glassware.py
M tools/meshes/table/_held.py
M tools/meshes/table/_kit.py
M tools/meshes/table/_lettuce.py
M tools/meshes/table/_meat.py
M tools/meshes/table/_meat_look.py
M tools/meshes/table/_morsel.py
M tools/meshes/table/_mushroom.py
M tools/meshes/table/_plated.py
M tools/meshes/table/_plated_food.py
M tools/meshes/table/_plated_parts.py
M tools/meshes/table/_sample_bowl.py
M tools/meshes/table/_sample_glass.py
M tools/meshes/table/_sample_meat.py
M tools/meshes/table/_setting.py
M tools/meshes/table/_shade.py
M tools/meshes/table/_solids.py
M tools/meshes/table/_stew.py
M tools/meshes/table/_stew_plated.py
M tools/meshes/table/_stone.py
M tools/meshes/table/_vessels.py
M tools/meshes/table/banchan_cube.py
M tools/meshes/table/banchan_heap.py
M tools/meshes/table/banchan_leaf.py
M tools/meshes/table/banchan_sprout.py
M tools/meshes/table/beer_glass.py
M tools/meshes/table/beer_glass_somaek.py
M tools/meshes/table/brass_bowl.py
M tools/meshes/table/brass_kettle.py
M tools/meshes/table/brown_bottle.py
M tools/meshes/table/coupe.py
M tools/meshes/table/coupe_gramophone.py
M tools/meshes/table/garlic_dish.py
M tools/meshes/table/gift_card.py
M tools/meshes/table/held_chopsticks.py
M tools/meshes/table/held_scissors.py
M tools/meshes/table/highball_glass.py
M tools/meshes/table/highball_glass_blue_hour.py
M tools/meshes/table/lettuce_leaf.py
M tools/meshes/table/lettuce_wrap.py
M tools/meshes/table/meat_plate_thick_beef.py
M tools/meshes/table/meat_plate_thick_pork.py
M tools/meshes/table/meat_plate_thin_beef.py
M tools/meshes/table/meat_thick_beef.py
M tools/meshes/table/meat_thick_pork.py
M tools/meshes/table/meat_thin_beef.py
M tools/meshes/table/morsel_black_sesame_moon.py
M tools/meshes/table/morsel_blackout_chocolate.py
M tools/meshes/table/morsel_cloudline_bingsu.py
M tools/meshes/table/morsel_cube.py
M tools/meshes/table/morsel_default.py
M tools/meshes/table/morsel_doenjang_jjigae.py
M tools/meshes/table/morsel_garlic.py
M tools/meshes/table/morsel_gyeran_jjim.py
M tools/meshes/table/morsel_haemul_pajeon.py
M tools/meshes/table/morsel_heap.py
M tools/meshes/table/morsel_hotteok.py
M tools/meshes/table/morsel_japchae.py
M tools/meshes/table/morsel_kimchi_fried_rice.py
M tools/meshes/table/morsel_kimchi_jjigae.py
M tools/meshes/table/morsel_leaf.py
M tools/meshes/table/morsel_midnight_naengmyeon.py
M tools/meshes/table/morsel_pine_cloud_tea_set.py
M tools/meshes/table/morsel_sprout.py
M tools/meshes/table/morsel_stage_corn_dogs.py
M tools/meshes/table/morsel_steamed_rice.py
M tools/meshes/table/mushroom_plate.py
M tools/meshes/table/mushroom_slice.py
M tools/meshes/table/piece_thick_beef_long.py
M tools/meshes/table/piece_thick_beef_mid.py
M tools/meshes/table/piece_thick_beef_short.py
M tools/meshes/table/piece_thick_pork_long.py
M tools/meshes/table/piece_thick_pork_mid.py
M tools/meshes/table/piece_thick_pork_short.py
M tools/meshes/table/piece_thin_beef_long.py
M tools/meshes/table/piece_thin_beef_mid.py
M tools/meshes/table/piece_thin_beef_short.py
M tools/meshes/table/plate.py
M tools/meshes/table/plated_black_sesame_moon.py
M tools/meshes/table/plated_blackout_chocolate.py
M tools/meshes/table/plated_cloudline_bingsu.py
M tools/meshes/table/plated_default.py
M tools/meshes/table/plated_doenjang_jjigae.py
M tools/meshes/table/plated_gyeran_jjim.py
M tools/meshes/table/plated_haemul_pajeon.py
M tools/meshes/table/plated_hotteok.py
M tools/meshes/table/plated_japchae.py
M tools/meshes/table/plated_kimchi_fried_rice.py
M tools/meshes/table/plated_kimchi_jjigae.py
M tools/meshes/table/plated_midnight_naengmyeon.py
M tools/meshes/table/plated_pine_cloud_tea_set.py
M tools/meshes/table/plated_stage_corn_dogs.py
M tools/meshes/table/plated_steamed_rice.py
M tools/meshes/table/prop_bottle_brown.py
M tools/meshes/table/prop_bottle_soju.py
M tools/meshes/table/prop_chopstick_rest.py
M tools/meshes/table/prop_chopsticks.py
M tools/meshes/table/prop_tumbler.py
M tools/meshes/table/prop_utensil_box.py
M tools/meshes/table/rocks_glass.py
M tools/meshes/table/rocks_glass_oxblood_negroni.py
M tools/meshes/table/rocks_glass_walnut_smoke.py
M tools/meshes/table/scrap_dish.py
M tools/meshes/table/setting_basket.py
M tools/meshes/table/setting_dish.py
M tools/meshes/table/setting_tools.py
M tools/meshes/table/setting_utensils.py
M tools/meshes/table/soju_bottle.py
M tools/meshes/table/soju_glass.py
M tools/meshes/table/spill.py
M tools/meshes/table/stem_glass.py
M tools/meshes/table/stew_doenjang_jjigae.py
M tools/meshes/table/stew_gyeran_jjim.py
M tools/meshes/table/stew_kimchi_jjigae.py
M tools/meshes/table/tablet.py
M tools/meshes/table/tall_glass.py
M tools/meshes/table/tall_glass_lightstick_soda.py
M tools/meshes/table/tea_cup.py
M tools/meshes/table/teapot.py
M tools/meshes/table/tray.py
M tools/meshes/table/water_bottle.py
```

### VO-62 | Medium | Confirmed | Reliability | The Seoul CLI treats unknown options as a full write and publishes even on validation failure

`studio/context/seoul_plan.py:799–832` combines check booleans and returns generated text alongside a false verdict. `main` at 848–860 recognizes only `"--check" in argv`. A mistaken option or a section request such as the hook's `--only roof` fixture is not a usage error. It runs the full generator and writes all returned paths before reporting FAILED or ALL PASS. Independently, a normal write that fails a section's boolean clearance check still replaces the mapped output. The hold-refusal path exits first and a correctly spelled check mode, as used by `tools/rs/mjob/src/checks.rs:96–100`, avoids writes. `.claude/hooks/guard_rules.py:61–62,536–538` and its test `.claude/hooks/tests/guard_test.py:298–301` correctly classify every such command as full, but classification is not mode validation. The active check of all 52 tracked SeoulPlan module headers found 22,654,621 bytes and no missing require paths. That is exposure size, not a measured diff.

Restrict the write entry to explicit supported arguments and a successful aggregate verdict. Moderate ownership issue under the frozen-source rule, use the authorized tool boundary and keep valid check behavior. Regress unknown mode and failed boolean checks with untouched sentinel outputs, and a successful generation of the expected set. No actual generation was executed.

### VO-63 | High | Confirmed | Bug | Neither documented cosmetic spec dump path resolves this checkout

`tools/meshes/README.md:7–17` and `tools/meshes/dump_specs.py:23–40,62–73` default to branch `mb1-parts`. Read-only `git rev-parse --verify --quiet 'mb1-parts^{commit}'` found no such local ref. The supposedly branch-only VIP items already exist in `studio/build/Catalogue.luau:358,654,1645,1754`. Switching to `--local` or HEAD still bundles only Plan, Kit, ProfileParts and Catalogue. The Luau loader at `tools/meshes/dump_specs.luau:122–140` registers only `modules.Plan` and asserts on every other require. Current `studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau:63` immediately requires `"./ProfileMeshRules"`, whose own dependencies are CatalogueMeshes and FoodMeshes (`ProfileMeshRules.luau:25–26`). Thus the documented local route cannot reach `ProfileParts.pieces`. Opening the requested spec file before calling dump (Python lines 72–73) can also truncate a previous valid export. The separate Rust food-table dump uses a different loader.

Move the authorized dump to a current source closure and current checkout default, preserving old-ref support only where tested. Validate the complete result before publishing. Moderate, coordinate with the frozen-tool rule and offline mocks. Regress the real local dependencies, a missing ref preserving existing output and a VIP spec from the current catalogue. Static loader trace, no file-writing command run.

## Progress 2026-12-26 06:34:37 UTC

Checked 52 generated Seoul modules by individual byte length, strict headers and internal require targets. All are under 700,000 bytes. Fifty-one internal links resolve uniquely, with only the top-level module lacking an incoming link. Followed page span validation, packing, resolver and bounded convergence. No current duplicate page or oversized section was indicated. Examined the hook's foreground and process checks and its intentional classification of every Seoul invocation as full. The full guard fixture writes to disk and was skipped. Identified a current dependency break in the legacy cosmetic dump after checking the branch, loader and actual catalogue. Ten reference images screened by file signatures only. Remaining work is final pipeline integration and report verification.

```
D tools/rs/luaupage/src/pageset.rs
D tools/rs/luaupage/src/pack.rs
D tools/rs/luaupage/src/resolve.rs
S tools/rs/luaupage/src/number.rs
S tools/rs/luaupage/src/parse.rs
S tools/rs/luaupage/src/parse_type.rs
S tools/rs/luaupage/tests/paging.rs
S tools/rs/luaupage/tests/real_pages.rs
S tools/rs/luaupage/tests/roundtrip.rs
S tools/rs/seoul-core/src/assemble/mod.rs
S tools/rs/seoul-core/src/assemble/headers.rs
S .claude/hooks/guard.py
S .claude/hooks/guard_rules.py
S .claude/hooks/tests/guard_test.py
S .claude/settings.json
S .codex/agents/reviewer.toml
D tools/meshes/dump_specs.py
D tools/meshes/dump_specs.luau
S tools/meshes/dump_table_specs.luau
S studio/build/Catalogue.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileParts.luau
S studio/services/ReplicatedStorage/DalbitProfile/ProfileMeshRules.luau
S studio/anim/render_sheets.py
S studio/anim/gear_points.luau
M reference-images/concrete-nook.jpg
M reference-images/enclosed-room.jpeg
M reference-images/kitchen-zone.jpg
M reference-images/nightclub-concentric-layout.png
M reference-images/open-lounge.jpg
M reference-images/pan-pacific-orchard-sky-garden.png
M reference-images/sky-garden-lit-ceiling-art.png
M reference-images/transfer-slab-tower-construction.png
M reference-images/umbra-dense-speakeasy.jpg
M reference-images/wall-lounge.jpeg
M studio/context/SeoulPlan.luau
M studio/context/SeoulPlanBelow.luau
M studio/context/SeoulPlanBelow1.luau
M studio/context/SeoulPlanBelow2.luau
M studio/context/SeoulPlanBelow3.luau
M studio/context/SeoulPlanBelow4.luau
M studio/context/SeoulPlanProduction.luau
M studio/context/SeoulPlanProduction1.luau
M studio/context/SeoulPlanProduction2.luau
M studio/context/SeoulPlanProduction3.luau
M studio/context/SeoulPlanRoof.luau
M studio/context/SeoulPlanRoof1.luau
M studio/context/SeoulPlanRoof2.luau
M studio/context/SeoulPlanRoof3.luau
M studio/context/SeoulPlanRoof4.luau
M studio/context/SeoulPlanRoof5.luau
M studio/context/SeoulPlanRoof6.luau
M studio/context/SeoulPlanRoof7.luau
M studio/context/SeoulPlanRoof8.luau
M studio/context/SeoulPlanRoof9.luau
M studio/context/SeoulPlanSite.luau
M studio/context/SeoulPlanStadium.luau
M studio/context/SeoulPlanStadium1.luau
M studio/context/SeoulPlanStadium2.luau
M studio/context/SeoulPlanStadium3.luau
M studio/context/SeoulPlanTowers.luau
M studio/context/SeoulPlanTowers1.luau
M studio/context/SeoulPlanTowers10.luau
M studio/context/SeoulPlanTowers11.luau
M studio/context/SeoulPlanTowers12.luau
M studio/context/SeoulPlanTowers13.luau
M studio/context/SeoulPlanTowers14.luau
M studio/context/SeoulPlanTowers15.luau
M studio/context/SeoulPlanTowers16.luau
M studio/context/SeoulPlanTowers17.luau
M studio/context/SeoulPlanTowers18.luau
M studio/context/SeoulPlanTowers19.luau
M studio/context/SeoulPlanTowers2.luau
M studio/context/SeoulPlanTowers20.luau
M studio/context/SeoulPlanTowers21.luau
M studio/context/SeoulPlanTowers22.luau
M studio/context/SeoulPlanTowers23.luau
M studio/context/SeoulPlanTowers24.luau
M studio/context/SeoulPlanTowers25.luau
M studio/context/SeoulPlanTowers26.luau
M studio/context/SeoulPlanTowers3.luau
M studio/context/SeoulPlanTowers4.luau
M studio/context/SeoulPlanTowers5.luau
M studio/context/SeoulPlanTowers6.luau
M studio/context/SeoulPlanTowers7.luau
M studio/context/SeoulPlanTowers8.luau
M studio/context/SeoulPlanTowers9.luau
```

### VO-64 | Medium | Confirmed | Bug | Cosmetics batch requests five retired IDs against current specs

Independently of VO-63, even a valid fresh spec file generated from the present catalogue will omit the five retired tong IDs. `studio/build/Catalogue.luau:329,537,1974–1983` defines their successors and lists the old names only under `Retired.items`. `tools/meshes/dump_specs.luau:222–228,256–257` enumerates `Catalogue.Parts`, yet `tools/meshes/export_all.sh:37–41` requests `jade_tongs` in premium and the other four in shop-tongs. In `tools/meshes/build.py:51–57,76–79` the item module could supply ITEM_ID or FRAME_FROM, but none of the five modules supplies either. `tools/meshes/lib/ctx.py:22–32` indexes `specs["items"][frame_from or item_id]` directly. Premium therefore raises KeyError on its third item at the latest, stopping the full run before later batches. Resuming after premium still hits shop-tongs. A compatible archived parts dump would not have this particular failure. The shell correctly stops on failure at lines 21–31 and `tools/rs/tablemeshes/tests/blender.rs:123–164` tests that behavior with a fake exporter which never reads specs.

Align the active batch with supported catalogue IDs and separately identify archived inputs. Moderate because the replacements have different geometry and upload identities, so a blind alias risks a wrong fit. Verify every requested module's effective spec key before export and retain the existing broken-export rejection tests. Static comparison only, no Blender run.

### VO-65 | Low | Confirmed | Reliability | A slash in a valid cosmetic source ref breaks the retained catalogue filename

The explicit `--ref` path in `tools/meshes/README.md:7–17` has a separate failure before any loading or lookup. `tools/meshes/dump_specs.py:62–71` creates only the output parent, interpolates the Git ref into `"Catalogue.%s.luau"` and opens it for writing. With a fresh directory and `--ref fix/gameplay-87` it requests a file inside the nonexistent child `Catalogue.fix/`. Read-only `git cat-file -t` returned blob for the catalogue at both this valid local ref and `archive/relay-01`. Only a single-component name, `--local`, or supplying a separate catalogue avoids this specific failure. VO-63 is downstream and would not be addressed by fixing this filename.

Use a filesystem-safe, unambiguous ref identifier for this optional copy while preserving the exact ref for Git. Small, coordinate with consumers of the archived filename. Regress two names with the same final component under separate prefixes, a plain name and a catalogue override against an empty output directory. No matching retained-copy path test found, no files emitted.

## Progress 2026-12-26 06:37:21 UTC

Compared all 57 distinct cosmetic batch entries against their modules, effective frame overrides and literal current catalogue membership. All modules exist. Exactly five lack the literal parts keys and IDs, matching the retired mapping. The existing fake Blender process exercises the error exit and missing upload guards, without loading those contracts. Rechecked the dump's two source paths, kept-file ordering, and slash-bearing ref availability using object type lookups only. Rechecked main at the assigned revision and found empty tracked diffs. All 780 paths in my initial coverage validation matched the inventory, and heading IDs were contiguous. A third automatic context compaction occurred during this interval. There was no external interruption or manual pause. Remaining checks cover evidence accuracy and the final coverage summary. No claim of comprehensive file-by-file, runtime or live verification.

```
D tools/meshes/build.py
D tools/meshes/lib/ctx.py
S tools/meshes/items/jade_tongs.py
S tools/meshes/items/tongs_copper.py
S tools/meshes/items/tongs_gilt.py
S tools/meshes/items/tongs_moonstone.py
S tools/meshes/items/tongs_titanium.py
D studio/build/Catalogue.luau
S tools/rs/tablemeshes/tests/blender.rs
```

### VO-66 | Medium | Confirmed | Reliability | Landing accepts a symmetric range that includes commits from the other branch

`tools/land.sh:46–50,494–504,576–587` and `docs/BUILDER.md:346–351` give the director a commit or `a..b`. Yet `commits_of` accepts anything containing two dots and passes it directly to rev-list. On two diverged linear builder branches, an extra dot in `A...B` selects unique commits from both branches, including A's unpublished changes. The nonempty and no-merge checks both pass. All selected commits go into cherry-pick and normal delivery even though only B's side was intended. Read-only `git rev-list --reverse --topo-order HEAD...HEAD~1` returned the nonmerge 4437a1708 here, whereas the two-dot form returned no commits. No landing run. `tools/rs/suites/tests/land_sha_test.rs:357–378,473–492` covers the correct two-dot order and unreadable inputs.

Validate the documented range form and both nonempty commit endpoints before selection. Small, preserve named refs and valid revision expressions for each endpoint. Regress diverging branches, a three-dot typo and either missing endpoint alongside the valid two-dot order. No remote operation should occur for an unexpected selection beyond the existing preliminary fetch.

**VO-60 trigger clarification.** `tools/land.sh:468–469` normally enters the Git top level before container checks. Merely starting land.sh through a symlink need not leave PWD logical. The relevant mismatch can instead come from an explicit MOONLIGHT_ROOT that is a logical alias. Lines 360–361 and 379 compare the physical candidate and root, omitting the additional mount when the directory is inside the physical root. Compose mounts the supplied alias at that alias (`docker/compose.yaml:23,35`). A physical candidate path unavailable at its physical name in the container therefore still reaches a failing cd. The dropped-user access example is independent (`docker/entrypoint.sh:13–15`). This narrows the trigger. No assertion of a present alias, affected past landing or Docker execution.

**VO-63 scope clarification.** Opening the requested JSON before dump can truncate it on a local loader error. The missing default ref normally fails earlier on the retained source copy, before the requested JSON is opened. VO-65 also precedes that open.

## Coverage and evidence limits

Coverage validation matched all 780 distinct reported paths to inventory names, counting a path once at its deepest stated level. There are 102 deep, 249 sampled and 429 mechanical. The four assigned owners account for 744 paths, comprising 131 ops, 44 build, 135 city and 434 assets. Another 36 were dependencies. Many unexamined inventory paths remain, especially individual city geometry, build elements, secondary instructions and fixtures. Mechanical parse or header checks establish only the properties recorded above. Rechecked the tracked checkout and revision unchanged. Checked report headings for contiguous identifiers and valid categories, plus line bounds for 271 full-path references before VO-66. The 66 observations comprise 14 bugs, 36 reliability, 11 performance and five quality. With the VO-29 correction, the ratings are five High, 50 Medium and 11 Low. Five carry strong evidence short of confirmation. Confirmation by source trace establishes the described conditional behavior, not a count of production incidents.

The focused pure tests and read-only checks above do not exercise real pushes, registry writes, container startup, application of a swap, server replication, Blender output or uploads. No workspace suite, candidate gate, Studio, Rojo, network, install, configuration, generated write, Git change or test creation. No external interruption. Three automatic context renewals were observed. The longest recorded start-to-progress or progress-to-progress interval was 188 seconds.

## End 2026-12-26 06:38:52 UTC
