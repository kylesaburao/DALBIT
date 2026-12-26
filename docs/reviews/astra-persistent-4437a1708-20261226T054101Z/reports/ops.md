# Ops independent offline review

Start 2026-12-26 05:42:25 UTC. Minimum deadline 2026-12-26 06:27:25 UTC (+2700 seconds).
Main checkout 4437a1708c81b31b9b2e2796e6b7eaf9553bcc78. My assignment is the ops inventory, including tools, shell, Rust, gates, suites, deployment, Docker and operational instructions. Read-only investigation. My only output is this report. No prior findings are used.

## Progress and findings

**05:44:03 UTC** Confirmed `main` and full SHA via Git, with no tracked changes. Read the role, user rules, applicable README sections, landing decision and scope. Counted 551 ops paths. Read `tools/land.sh` and `tools/director/places.sh` including failure and cleanup paths. Both parse under `zsh -n`. Dropped a possible concern about catch-up omitting repeated checks because `docs/DECISIONS.md:2492–2497` explicitly prescribes that. The deployment conclusions below are source-based. I have not run Rojo, performed a landing or accessed services. Still to examine Rust and dashboard consumers, hooks, container and auxiliary scripts.

### OPS-01 | High | Confirmed | Bug | A landing can delete an unrelated local branch

Git delivery cleanup. `tools/land.sh:120,559–562` names a temporary branch using a PID but `land_tree` enumerates `"refs/heads/$TEMP_BRANCH_PREFIX*"` and calls `branch -D -q $stale` on **every** match. At lines 575–585 this runs before picking, even for a dry run. A developer's unchecked-out `land-sha-review` with unmerged commits loses its ref when anyone next runs a SHA landing. The lock excludes competing holders, yet says nothing about branches created elsewhere. The documented purpose is to remove that landing's leftover temporary branch. Losing an unpushed ref can require recovery before Git prunes objects.

I verified the example is valid with `git check-ref-format refs/heads/land-sha-review` and traced the unconditional glob. `tools/rs/suites/tests/land_sha_test.rs:543,562` creates a numeric stale branch and asserts that the **whole namespace** is empty. It never protects a bystander. I did not perform a deletion. Limit cleanup to a ref demonstrably owned by an interrupted landing. Extend the stale-worktree fixture with an unrelated unmerged branch that must survive dry run and failure. Small to moderate complexity. Preserve cleanup after signals and distinguish existing refs if PIDs repeat.

### OPS-02 | Medium | Confirmed | Reliability | The folder safeguard accepts a file replacing a watched directory

Rojo delivery. `tools/land.sh:209–213`, `tools/director/places.sh:137–144` and the manual recipe in `docs/ops/rojo.md:226–236` all use `git cat-file -e` on the old parent path. For an old directory `docs/example` with one deleted child and a new regular file at `docs/example`, that test succeeds. Neither automated path flags disappearance of the directory. The project explicitly requires a serve plan even for disappearing directories outside mapped code. No unrelated generated-page or project change is needed to trigger this. The missed stop can interrupt a running serve.

Read-only verification at HEAD gave exit 0 from `git cat-file -e` for both `HEAD:tools/land.sh` and `HEAD:tools/director`, with `-t` returning `blob` and `tree`. This demonstrates the failed distinction, without simulating a live crash. Require a tree at the old path in all three checks. Regression cases should cover directory to file, symlink, and retained directory with a changed child. Low complexity, shared between the two scripts and documented manual fallback.

Further evidence for OPS-02. The Rust implementation `tools/rs/mturn/src/rojo.rs:47–74` already reads NUL-delimited paths, deduplicates parents and requires `kind.trim() == TREE`. It runs for `mturn expected` at `tools/rs/mturn/src/expected.rs:102`, outside the two shell checks. This also exposes the duplicated rule's concrete maintenance cost.

### OPS-03 | Medium | Confirmed | Reliability | A failed HTTP probe authorizes moving a potentially live checkout

Rojo checkout movement. `tools/director/places.sh:88,137–154` treats `$(code $p) == 000` as proof a serve is down and proceeds with a checkout that removes a watched directory. But `docs/ops/rojo.md:169–174,210–215` explicitly records HTTP 000 for a healthy service and requires process evidence. A transient socket failure or blocked local connection can therefore let the operation it is meant to stop proceed. The subsequent HTTP value is only echoed. `sizes` at lines 157–160 always returns success, even if the listener went away. This can leave a detached checkout at the intended SHA but a crashed server and stale Studio.

I traced the branch, including the lack of a PID check in `move`. No live probe ran. Distinguish verified stop from unknown health, check the listener after a move that began live, and retain the intentional offline workflow. Exercise unreachable-with-live-PID, confirmed stopped, and 200 before but unavailable after. Moderate complexity, shared with status and process identity checks. Avoid treating PID existence alone as ownership.

### OPS-04 | Medium | Confirmed | Reliability | A successful port probe is reported as a verified place mapping

Rojo launcher. The promise in `tools/director/places.sh:3–4` is to verify the listener and pin its own place ID. `code` at line 88 discards the response with `-o /dev/null`. In `serve` at lines 112–126, 200 immediately skips pinning, the exit status from `pin` is ignored on fresh start, and the ID printed is `${PLACE[$p]}` from the table. A leftover listener from a different checkout or stale test project can produce success and a convincing but unrelated ID. `default.project.json:3–5` agrees with the main table today. The issue concerns reuse and failed refresh. Manual plugin checks in `docs/ops/rojo.md:294–300` still help and I do not infer an incorrect live sync.

I checked the return paths and observed that no server response body is consumed. Fail on a pin error and report configured and independently verified listener identity separately. Exercise an existing 200 listener with a different project, matching reuse and a pin failure with a stale file. Moderate complexity, dependent on the available launcher/process metadata and the director's plugin confirmation.

### OPS-05 | Medium | Confirmed | Bug | Landing tells the director nothing is needed for changed symlink targets

Cross-checkout sync. `docs/ops/rojo.md:278–279` requires refreshing the link's folder and comparing sources after an edit to a mapped symlink target. `tools/land.sh:201–223,447–462` only populates `size_dirs` with the intersection of deleted and added parents. An ordinary edit to `studio/npc/NpcAnimNames.luau` reaches no branch in that logic. The landing can print `director: nothing to do` while the symlinked client copy still needs the documented refresh. A stale client module may disagree with the server.

I counted 12 symlinks under studio. `git diff --name-status --no-renames 6c74bec16^ 6c74bec16` shows exactly one M on this target, `git ls-tree 6c74bec16 studio/npc/client/NpcAnimNames.luau` confirms mode 120000, and the target's first five lines lack a generated marker. This is a real shape for the current logic, independent of what happened live at that commit. Have landing include changed targets' mapped link folders in the director handoff and disk comparison. Check a target-only edit with both ordinary and symlinked consumers, alongside an unrelated edit. Moderate complexity. Resolve relative links in the candidate tree and refresh the list after any rebase.

### OPS-06 | Medium | Confirmed | Bug | Duplicate script roots are invisible to both source scans

msizes and PlayKit. In `default.project.json:33–43`, `Workspace.README` is itself a mapped root, and Workspace preserves unknown siblings. `tools/rs/msizes/src/project.rs:94–103` selects topmost mapped roots. Both `tools/rs/msizes/src/snippet.rs:57–66` and `studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau:131–149` descend from the service using a single `FindFirstChild`. If two README scripts have the same name and class, only one subtree is visited. When both match disk size the digest and row check can agree despite a duplicate. `tools/rs/msizes/src/compare.rs:95–100` needs both place rows to identify it.

I traced the literal project mapping, both walks and the comparator. `studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sizes.luau:151–183` exercises duplicate children under a scanned service and one script root. Cover duplicate **roots** in that mock and in the parity fixture. Enumerate all matching children at each non-service root step or explicitly reject ambiguous roots. Low to moderate complexity, preserving script children and avoiding double counts on nested mappings. This is a scanner blind spot, no claim about the current place.

### OPS-07 | Low | Confirmed | Performance | A focused PlayKit comparison reads every script's Source

The documented folder route in `tools/rs/README.md:619–633` calls `PlayKitSizes.folder` (`studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau:37–40`). Every such call constructs all entries via `Scan.rowsOf(collect(dataModel, roots), folders)` in `studio/services/ServerStorage/DalbitPlayKit/PlayKitSizesScan.luau:161–163`. Lines 113–128,141–151 read `dynamic.Source` and the full path for each script before the name filter at lines 86–99. Thus even a single-folder check incurs N Source reads over N scripts, repeated for each follow-up call. The equivalent Rust-emitted Luau at `tools/rs/msizes/src/snippet.rs:94–97` already filters by parent before reading Source.

I counted 1,349 regular non-test Luau paths and 58,385,878 bytes on disk using `git ls-files -s` and `wc -c` for just studio/{services/ReplicatedStorage,services/ServerScriptService,club/client,context,build}. This is an indication of input scale, **not** a timed result, amount copied, or live instance count. Filter during collection for folder mode, retaining one tree walk and full collection for digest. Low complexity. Check mock Source accesses for one requested folder and parity on empty and duplicate rows. Additional filtering should retain parent-name handling for scripts under scripts.

**05:45:58 UTC** Cross-checked the landing checklist with `mturn`, twelve symlinks, two real historical commit ranges, the project map, `msizes` and PlayKit. Rejected the empty focused scope lead because `tools/rs/msizes/tests/digest.rs:371–388` explicitly accepts zero expected and observed rows. The active wrapper may write and the installed copy is disallowed in `tools/rs/README.md:600`, so I used source, fixtures and read-only counts. Next I am tracing suite selection, caching and failure isolation.

### OPS-08 | Medium | Confirmed | Performance | A single cached suite copies the whole studio tree before lookup

Suite cache preparation. `tools/rs/suites/src/prepare.rs:56–89` widens each closure entry to the first path component, including `FULL_SUITE_FILES`. Those two required files at `tools/rs/whichsuites/src/consts.rs:8,60,81` are always under studio. `tools/rs/suites/src/snapshot.rs:39–80,88–100` therefore walks and copies every listed ordinary studio file into the private tree, plus symlinks as copies, even for one small pure test. This happens once per invocation, including a warm hit or a test ultimately classed uncacheable. The lookup at `tools/rs/suites/src/hooks.rs:206–226` follows preparation via `tools/rs/suites/src/app.rs:131–155`.

Read-only `git ls-tree -r -l HEAD studio` grouped by file mode gives 3,631 regular files totaling 93,377,732 bytes before links and untracked files, a lower bound on logical file inputs in this checkout. Operation count scales with all studio files, independent of requested suite size. Filesystem cloning may reduce actual transfer. No timing or actual written-byte claim. Narrow capture to required files, alias targets and enumerated folders where completeness can be established. Retain snapshot isolation and broad capture when required for bundle discovery. Moderate to high complexity. Compare copied paths, cold and warm wall time and identical outcomes on a single pure suite, bundled test and queued-source mutation fixture.

### OPS-09 | Low | Confirmed | Quality | The selection command for a new untracked suite cannot run as printed

Local verification workflow. `tools/rs/whichsuites/src/closures.rs:21,65–86` includes `"--others", "--exclude-standard"`, while `tools/rs/suites/src/repo.rs:68–71` invokes `git ls-files --` on suite roots without others. The shared discoverer thus has two distinct input sets. The fixture at `tools/rs/whichsuites/tests/new_test_file_test.rs:17–21,34–50` explicitly requires listing the untracked `x/tests/new.luau`. The command emitted by `tools/rs/whichsuites/src/report.rs:47–51` puts it after `--only`, so `tools/rs/suites/src/select.rs:42–49,87–92` cannot match it and `tools/rs/suites/src/app.rs:91–98` aborts **before any selected existing tests run**.

Traced the committed fixture against both Git argument lists. The runner's rejection itself is documented (`tools/rs/README.md:938–943`), so this is a mismatch in the advertised handoff for local edits, not a lost committed landing test. Keep discovery inputs consistent, or separate newly discovered but presently unrunnable names in the selector's response. Small integration change. Assert the selector's command and runner's accepted names agree on a mix of tracked and untracked tests while preserving ignored-path exclusions.

### OPS-10 | Medium | Confirmed | Reliability | A suite can outlive its deadline after closing both output pipes

Process supervision. `tools/rs/suites/src/procs.rs:119–120,194–213` promises to stop the suite group at the timeout, but `both(..., Instant::now() + timeout)` only waits for EOF. On EOF the next operation is unbounded `child.wait()?`. A suite redirecting both descriptors to its own log and then hanging is never terminated by the runner. It can hold a machine slot via `tools/rs/suites/src/runner.rs:120–161` and the full-run lock via `tools/rs/suites/src/app.rs:128,155–167`. There is a second problem on the timeout path. If the first pipe closes but the second stalls, `both` at lines 172–176 consumes the first buffer and drops it when the second times out. Calling it again at 211 cannot retrieve the consumed buffer, so diagnostic text is lost.

I traced both orderings against the timeout test at `tools/rs/suites/src/procs.rs:265–291`, which leaves pipes open. Keep one deadline across exit and both readers, preserving any completed reads. Moderate complexity with stop handling. Add process fixtures for early EOF on both streams and early stdout with late stderr, using an explicit marker for coordination. `tools/rs/gate/src/proc.rs:80–89` already checks exit separately from EOF.

### OPS-11 | Medium | Confirmed | Bug | A fresh timeout may be counted as a known failure on main and exit successfully

Suite verdict ownership. With `--no-cache --known-red` and a matching cached FAIL from main, `tools/rs/suites/src/hooks.rs:206–218` retains the stored result but performs the run. A timeout yields `finished: false` at `tools/rs/suites/src/procs.rs:214–218`, and failure at `tools/rs/suites/src/outcome.rs:61–62,81–91`. In `tools/rs/suites/src/hooks.rs:229–259` the flag only guards storing timing and results. The unconditional `self.known_red(...)` then maps any FAIL to KnownRed when the old record is a FAIL from main (lines 158–177). It discards the new verdict header, including its timeout diagnosis. With no other failure, `tools/rs/suites/src/app.rs:161–167` returns 0. A process that failed to start has the same problem via `tools/rs/suites/src/runner.rs:135–146`. This conflicts with `docs/BUILDER.md:61–62` on unrun tests.

The exact flag pairing appears in `tools/rs/suites/tests/cache_test.rs:216–240` but the fresh process there reaches a normal failure. I verified the distinct error paths by inspection, without running the timeout. Exclude incomplete execution from known-red conversion, keeping matching deterministic failures eligible. Low complexity. Extend the fixture with an unfinished run and failed start, both requiring nonzero exit and the original diagnostic.

### OPS-12 | Medium | Confirmed | Bug | Markdown used as test input is classified as inert prose during landing

Delivery selection. `tools/land.sh:81–83,230–233,408–422` treats every `^docs/.*\.(md|svg|png)$` range as safe to land without planning suites. But `studio/club/tests/cues.luau:3–4,27,495–513,585–588` directly reads `docs/detail-notes/eclipse-cues/cues.md` as data. Editing a high-confidence string or Tempo line alone can introduce a script/data disagreement while this path prints `suites: none`. The mandatory release check at `docs/ops/release-check.md:32–42` can catch the failure later, after it has reached main and blocks the save. `docs/BUILDER.md:75–76` codifies the extension shortcut too.

I checked the tracked filename against the actual regular expression with grep and traced multiline command extraction in `tools/rs/whichsuites/src/discover.rs:65–80` and root capture in `tools/rs/whichsuites/src/suites.rs:43–55`. The separate `studio/gates/tests/no_absolute_paths.sh:9–15` also declares a repo-wide read. The generic fixture in `tools/rs/suites/tests/land_docs_test.rs:226–278` uses ordinary notes and render names. Distinguish known executable inputs from prose before taking the shortcut. Add a cue-data-only case to the landing fixture while retaining ordinary prose behavior. Low to moderate complexity, keeping the accepted fast path and selection logic aligned.

**05:48:52 UTC** Examined selection, private source snapshots, result lookup and timeout behavior, including `tools/rs/suites/src/{procs,hooks,prepare}.rs`. Traced the actual cue-data argument through selector discovery and the landing shortcut. The smoke selection for process changes is deliberate in `whichsuites/tests/process_test.rs`, so I did not assume a full run was required. Reviewing cache provenance and dependencies before moving to gate internals. No tests with side effects have been run.

### OPS-13 | Medium | Strong evidence | Bug | A private function change can suppress the affected Kit geometry tests

Suite selection for committed changes. `tools/rs/whichsuites/src/kitvalues/dump.luau:129–131` records exported functions by location. `tools/rs/whichsuites/src/kitvalues/compare.rs:33–40,91–102` compares only their extracted bodies via `tools/rs/whichsuites/src/kitvalues/functext.rs:7–8,21–42`. In `studio/build/Kit.luau:5298–5300`, private `vlen` provides lengths for `Joint.plan` at lines 5443–5446 and `Joint.audit` at 6091 and 6115. An edit to the calculation alone, for example unintentionally returning squared length, leaves those exported bodies and their evaluated Kit data unchanged. `tools/rs/whichsuites/src/kitmap/mod.rs:152–155` and `tools/rs/whichsuites/src/analyze.rs:122–131,143` then exclude Kit readers, including the planner checks at `studio/gates/tests/joints_test.luau:75,232–265`. Their inputs change at execution time.

I traced the private references, the real test's driver and both selection paths. This documented limitation (`tools/rs/README.md:873–881`) is specific to successful evaluated comparisons. A raw `--files` selection or fallback is different. My attempt to run the existing dump from a pipe failed because Luau could not open /dev/stdin, and the normal tool writes scratch files, so I did not reproduce the full selector. Track captured helper changes or conservatively use line detection for private computation changes. Moderate complexity. Extend `tools/rs/whichsuites/tests/kit_values_test.rs:217` with an exported function using a private helper, preserving benign code moves.

### OPS-14 | Medium | Strong evidence | Reliability | A dirty folder input can give a local failure a main commit label

Suite cache provenance. In `tools/rs/whichsuites/src/suites.rs:43–47,65–75` and `tools/rs/whichsuites/src/closures.rs:135–163`, `ls:<folder>` is held separately from files. `tools/rs/suites/src/closure.rs:125–158` fingerprints shallow folder entries. However `tools/rs/suites/src/prepare.rs:113–122` only carries direct files, infrastructure and Kit files into `SuiteKey.files`. `tools/rs/suites/src/hooks.rs:180–185,238–248` certifies that a failure belongs to HEAD when those files are disjoint from the dirty list. A local run on main where a new, untracked member breaks a cacheable directory-list assertion can therefore store that failure with a clean main SHA. A later branch containing exactly that new member hits the same key and can receive `KNOWN RED on main` via `tools/rs/suites/src/hooks.rs:158–177,206–226`, although main never contained the member.

I traced the separate sets, including the dirty snapshot comparison in `tools/rs/suites/src/repo.rs:86–108`. The `ls:` form is real (`studio/club/tests/cues.luau:4`, `studio/gates/luau_bundle.py:114–125`), not an assertion that a particular current cue warning fails or is cached. Include folder membership changes in provenance or withhold SHA when uncertain. Moderate complexity, especially for deletions and renamed entries. Extend `tools/rs/suites/tests/cache_test.rs:376–406` beyond dirty direct files with an otherwise cacheable shallow-folder assertion and untracked member.

### OPS-15 | High | Confirmed | Reliability | A terminated StyLua check can certify zero hunks in the shared gate cache

Code-quality gate. A formatter process terminated before producing output still yields `Outcome::Done` with a negative exit code in `tools/rs/gate/src/proc.rs:91–99,126–130`. `tools/rs/gate/src/lint/stylua.rs:60–100,141–148` starts every path at zero and reads stdout and stderr but never consults `run.code`. Empty output therefore yields no errors. If Selene returned normally, `tools/rs/gate/src/lint/mod.rs:69–88` sets `clean`, calls `memo.keep` and credits every unfinished path with zero hunks. Subsequent measurements can reuse those values via `tools/rs/gate/src/store.rs:290–315`. This can admit a formatting regression or later make a valid candidate appear to regress from a falsely clean base.

I traced an empty-output signal exit through the parser, cache and `tools/rs/gate/src/run.rs:239–270`. `tools/rs/gate/src/lint/selene.rs:62–65` and `tools/rs/gate/tests/crash.rs:147–160` explicitly handle the sibling tool's signal and empty failure. Timeout handling is separate. Reject abnormal formatter completion before caching, retaining ordinary reported formatting differences. Regression fixture with empty and partial interrupted output plus ordinary reported hunks. Small logical change, subject to the protected gate's parity and user-controlled change process. No gate code or cache touched.

### OPS-16 | Medium | Strong evidence | Reliability | The gate can save counts under a different source revision

Gate input lifetime. The head path in `tools/rs/gate/src/run.rs:146–166,232–239` is measured directly from the working checkout. `tools/rs/gate/src/lint/mod.rs:56–70,81–88` calculates lookup keys before opening the files in the two lint subprocesses. `tools/rs/gate/src/store.rs:290–315` retrieves the old key when writing counts without comparing inputs again. Likewise `tools/rs/gate/src/deps/graph.rs:90–98,127–131` separately reads bytes for content and dependency discovery, and `tools/rs/gate/src/analyze/driver.rs:106–129` runs analysis using paths after key construction. An auto-pull or other independent checkout refresh between these reads lets revision B's counts be reused later for revision A. The documented no-edit rule lowers exposure on dedicated worktrees. The shared cache extends impact beyond a run that raced. I have no evidence of actual cache corruption.

I traced both read/measure/write paths and checked the separate detached base in `tools/rs/gate/src/run.rs:303–315`. Bind measurements to immutable inputs, or discard and report any run whose inputs changed. Reproduce with an injected runner synchronized between discovery and execution, then compare a warm measurement of the original files with its cold result. Moderate to high complexity. Include transitive inputs and keep the protected gate's fixed counts and existing authority intact.

### OPS-17 | Low | Confirmed | Performance | Warm analysis rebuilds the same configuration inputs thousands of times

Gate cache preparation. For every keyed analysis target, `tools/rs/gate/src/store.rs:202–215` constructs a dependency closure and calls `keys::luau_configs`. At `tools/rs/gate/src/keys.rs:61–68,80–92` ancestors are deduplicated only within that target. Each directory incurs two `content` calls for the config pair, another on `.luaurc` and when absent a fourth for the older fallback, before any cache hit is known. `tools/rs/gate/src/deps/graph.rs:191–204` also allocates and scans a graph-sized bitmap per closure, even on a one-node closure.

I counted `git ls-files -s studio` after the gate filter, excluding 11 symlink names already mapped to existing files. The remaining 2,057 ordinary paths have 8,686 directory visits through the repository root across just 53 unique in-repo ancestors. At three probes per ancestor that is 26,058 projected `content` calls if all are keyed, before dependencies or ancestors above the checkout. These are source-level counts, not timings. Memoize per-directory content within each immutable tree while preserving ordered key construction. Measure metadata calls and warm wall time separately from full analysis, compare exact keys and results. Moderate complexity, with snapshot lifetime and protected gate parity as constraints.

**05:51:57 UTC** Checked `gate/src` scope, base handling, graph, linter status handling, cache lifetime and warm key construction. Found an unhandled StyLua signal despite explicit Selene coverage. Counted 2,068 tracked gate paths including 11 aliases. Excluded a hypothesized live duplicate-source incident from the conclusions because I have no live evidence. Reviewed the documented Kit function limitation and traced it to a particular joint helper. The optional read-only Luau stdin attempt failed before execution. No scratch files used. Next checks cover wrappers and cache sharing.

### OPS-18 | Medium | Confirmed | Bug | A relative Cargo target breaks cold wrapper builds from the repository root

Rust wrapper integration. `tools/rs/README.md:14–22` permits the caller's own target. In `tools/rs/bin/run_suites:59–66,74–86,91–98`, `folder` makes an absolute path solely for the refusal check. The wrapper creates its tree relative to the caller, then changes directory to `tools/rs` before redirecting JSON and running Cargo with that **same relative string**. The subsequent hard link resolves it from the caller directory again. A cold run with `CARGO_TARGET_DIR=target` from the root normally fails before invoking Cargo because the redirect's parent was created under a different directory. A cache hit can conceal this. `bin/mhold:68,81` has the same issue and can fail first. The same assignment and directory switch occur in the other wrappers, including `bin/code_quality:53,64`, which builds in one directory and tries to link from another.

Read-only verification using zsh's `${tree:a}` across the actual directory change resolved to `DALBIT/target/…` then `DALBIT/tools/rs/target/…`. No target was created. Resolve the override once against the invocation directory and retain that identity across subprocesses. Add a cold relative-target integration fixture to `tools/rs/suites/tests/wrapper_tree_test.rs`, covering both caller directories and the existing shared-folder refusal. Low complexity per wrapper. Duplication across ten launchers and the protected gate raise coordination costs.

**05:54:48 UTC** Checked all 551 assigned paths against Git line endings and sizes. Shell syntax checks covered 4 sh and 15 zsh files. Node checked 4 JavaScript files, Python parsed 55 files without bytecode, Luau compiled 31 sources to null excluding declarations, and pinned rustfmt checked the 339 assigned Rust files with child traversal disabled. This is parse and format coverage, not build or runtime verification. Read `bin/prebuilt`, launcher path/locking behavior and contracts. Rejected unconditional claims about cross-worktree collisions because the generated tree includes the checkout. The review context compacted around 05:53–05:54. I resumed from the report and the same inventory. Next are shared cache and Rust test selection.

### OPS-19 | Low | Confirmed | Quality | Combining two public cache operations silently loses reads

Shared cache API. `tools/rs/cache/src/store.rs:85–118` creates a `Cache` view with `by_item()` that computes paths in `items-v1/<item>/`. `put_keyed` at lines 161–169 still writes directly under `self.dir`. A caller switching an existing keyed writer to this view gets `Ok(())` from a write, followed by `Lookup::Miss` when it immediately calls `get` on the **same view**. This is a reproducible path mismatch by inspection. `tools/rs/cache/tests/store.rs:110–126,355–372` tests each API separately. The current gate uses a flat cache and suites use per-item ordinary puts, so I found no affected production call pair.

Make the incompatible operations unrepresentable or reject the wrong method explicitly, with a round-trip or rejection test at this API boundary. Low complexity. Retain the flat gate layout and per-item writer locking.

### OPS-20 | Medium | Confirmed | Reliability | Adding a README edit to a shared test change drops its second consumer

Rust test selection. `tools/rs/checkset/src/select.rs:291–317` only gathers cross-crate test readers when **all** changed paths are inside tests. Add `tools/rs/README.md` or a normal `suites/src` change to an edit of `tools/rs/suites/tests/wrapper_tree_test.rs`. The latter is also compiled at `tools/rs/whichsuites/tests/wrapper_tree_test.rs:4` via `#[path]` and chooses a different wrapper using `CARGO_PKG_NAME` at `tools/rs/suites/tests/wrapper_tree_test.rs:165–166`. In the mixed case the selector emits `Crates`, which takes only changed and reverse-dependent crates at `tools/rs/checkset/src/select.rs:202–210`. The dependency is suites → whichsuites, so the second wrapper's integration test disappears. A change that breaks only that wrapper can pass.

I traced both selections and their cargo arguments against the manifests and the existing single-file regression at `tools/rs/checkset/tests/tests_only.rs:115–139`. Preserve the full set of test readers when selecting the stricter mixed steps. Add the two mixed cases to the same fixture and verify both packages plus clippy. Moderate complexity, since the reader scan adds work for mixed changes containing tests.

### OPS-21 | Medium | Confirmed | Reliability | Deleting the size-check launcher selects no test of the missing launcher

Delivery selection. In `tools/rs/checkset/src/main.rs:107–121` the only wrapper source is the current tree. `tools/rs/checkset/src/select.rs:263–289` discards an unreadable, missing or no-longer-identifiable launcher if it cannot find the current `CRATE=` line. The deleted case is explicitly classified as `Selection::Nothing` at `tools/rs/checkset/tests/select.rs:191–197`. Yet deleting only `tools/rs/bin/msizes` removes the release size checker. `tools/rs/msizes/tests/wrapper_test.rs:29,121–122` would catch the missing file on the first read. `tools/rs/check.sh:99–112` instead skips all checks on no arguments and prints PASS. `tools/land.sh:617` treats absence as a nonfatal post-landing warning, so this separate check cannot recover the missed regression before delivery.

Static trace corroborated by the selector's own deletion fixture. Consult the base wrapper's owner as well as the working tree's, keeping unowned plain helper files separate. Exercise deleting, replacing and moving a known launcher while retaining a negative test for a file never owned by a crate. Low to moderate complexity, requiring a base lookup only for changed launchers.

### OPS-22 | Low | Confirmed | Quality | The tier test cannot distinguish which approved pair was excepted

Construction checks. `tools/rs/checks/tests/seoul_table.rs:1–4,94–104` promises to check accepted exceptions against the director's rulings. It compares only `table.exceptions().count()`. Its other assertions cover selected check IDs, with no exception identity assertion. I counted nine rows in `tools/rs/checks/tables/seoul.tiers:788–796` (six clearance, three coplanar). Substituting a different valid partner on one line while retaining nine distinct rows passes that assertion. `tools/rs/checks/src/table.rs:110–115,192–215` normalizes pair order and checks syntactic validity. `tools/rs/checks/src/report.rs:123–136` then exempts the substituted collision, changing a blocking verdict.

I verified the identity checks are absent from that test and traced the runtime decision, without modifying the table. Compare the approved set of normalized triples in an independent regression fixture, including a same-count swap as the negative case. Low complexity. Keep the existing governance over accepted pairs. No evidence an unauthorized pair is currently present.

## Coverage

The live ledger includes every assigned file exactly once. D means a deep trace of a contract or code path, S means selected checks or reading, and M records only mechanical verification. Ratings advance in place as this investigation progresses.

```text
D .agents/skills/moonlight-builder
D .agents/skills/moonlight-designer
D .agents/skills/moonlight-director
D .agents/skills/moonlight-playtest
D .agents/skills/moonlight-reviewer
S .claude/agents/builder.md
S .claude/agents/implementer.md
S .claude/agents/moonlight-writer.md
D .claude/agents/playtest.md
D .claude/agents/reviewer.md
S .claude/agents/studio-reader.md
S .claude/hooks/code_writes.py
D .claude/hooks/guard.py
D .claude/hooks/guard_rules.py
D .claude/hooks/shell_parse.py
S .claude/hooks/tests/guard_test.py
D .claude/settings.json
S .claude/skills/moonlight-builder/SKILL.md
S .claude/skills/moonlight-designer/SKILL.md
S .claude/skills/moonlight-developer-install/SKILL.md
S .claude/skills/moonlight-director/SKILL.md
S .claude/skills/moonlight-onboarding/SKILL.md
S .claude/skills/moonlight-playtest/SKILL.md
D .claude/skills/moonlight-reviewer/SKILL.md
S .claude/skills/session-progress/SKILL.md
D .codex/agents/builder.toml
D .codex/agents/implementer.toml
D .codex/agents/moonlight-writer.toml
D .codex/agents/playtest.toml
D .codex/agents/reviewer.toml
D .codex/agents/studio-reader.toml
S .gitattributes
S .gitignore
S .python-version
D AGENTS.md
D CLAUDE.md
S docker/Dockerfile
D docker/compose.yaml
D docker/entrypoint.sh
D docker/path-tools.sh
S docker/pins.env
D docker/wsl-setup.sh
S docs/detail-notes/45-precomputed-shows/tools/extract_numerics.luau
D docs/detail-notes/45-precomputed-shows/tools/generate.py
S docs/detail-notes/45-precomputed-shows/tools/inspect_first.luau
D docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json
S docs/detail-notes/45-precomputed-shows/tools/prepare_shows.luau
S docs/detail-notes/45-precomputed-shows/tools/profile_prepare.luau
S docs/detail-notes/45-precomputed-shows/tools/profile_prepare.py
S docs/detail-notes/45-precomputed-shows/tools/profile_prepare_meter.luau
S docs/detail-notes/45-precomputed-shows/tools/sharing.py
D docs/detail-notes/45-precomputed-shows/tools/show_inputs.txt
S docs/detail-notes/45-precomputed-shows/tools/smoke_ready_client.luau
S docs/detail-notes/45-precomputed-shows/tools/smoke_ready_sequence.luau
D docs/detail-notes/45-precomputed-shows/tools/smoke_ready_server.luau
S docs/detail-notes/45-precomputed-shows/tools/test_generate.py
D docs/detail-notes/5c1-tools/README.md
S docs/detail-notes/5c1-tools/laser/analyze.py
D docs/detail-notes/5c1-tools/laser/laserlog.csv
D docs/detail-notes/5c1-tools/laser/sim_burst.py
D docs/detail-notes/5c1-tools/tablelights/assemble.sh
D docs/detail-notes/5c1-tools/tablelights/harness-cocktail.luau
D docs/detail-notes/5c1-tools/tablelights/harness.luau
S docs/detail-notes/5c1-tools/tablelights/stage2-camera.luau
D docs/detail-notes/5c1-tools/tablelights/stage2-cleanup.luau
D docs/detail-notes/5c1-tools/tablelights/test-B-cocktail.luau
D docs/detail-notes/5c1-tools/tablelights/test-B.luau
S docs/detail-notes/5c1-tools/wash/wash-test.client.luau
S docs/detail-notes/5c3/tools/.gitignore
S docs/detail-notes/5c3/tools/crop.py
S docs/detail-notes/5c3/tools/dining-annot.py
S docs/detail-notes/5c3/tools/dining-diag.py
S docs/detail-notes/5d/tools/README.md
S docs/detail-notes/5d/tools/capture_camera.luau
S docs/detail-notes/5d/tools/club_level.luau
S docs/detail-notes/5d/tools/clubrig_bursts.luau
S docs/detail-notes/5d/tools/dawn_light_switch.luau
S docs/detail-notes/5d/tools/dawn_noon_lighting.luau
S docs/detail-notes/5d/tools/hwa_field.py
S docs/detail-notes/5d/tools/inject_server_call.luau
S docs/detail-notes/5d/tools/muffle_state.luau
S docs/detail-notes/5d/tools/sky_request.luau
S docs/detail-notes/5d/tools/sky_watch.luau
S docs/detail-notes/eclipse-cues/tools/analyze.py
D docs/detail-notes/eclipse-cues/tools/log_relay.server.luau
D docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau
S docs/detail-notes/eclipse-cues/tools/measured.py
S docs/detail-notes/eclipse-cues/tools/peaks.py
S docs/detail-notes/eclipse-cues/tools/peek.py
S docs/detail-notes/eclipse-cues/tools/pick.py
S docs/detail-notes/eclipse-cues/tools/rates.py
D docs/detail-notes/eclipse-cues/tools/recv.py
S docs/detail-notes/eclipse-cues/tools/sim_lag.py
S docs/detail-notes/eclipse-cues/tools/sweep.py
S docs/detail-notes/eclipse-cues/tools/tempo.py
S docs/detail-notes/show-control/archive/tools/benchmark_reference.py
S docs/detail-notes/show-control/archive/tools/render_diagrams.py
S docs/detail-notes/show-control/archive/tools/validate_artifact.py
S docs/detail-notes/show-control/archive/tools/verify_manifest.py
S docs/detail-notes/show-control/tools/README.md
S docs/detail-notes/show-control/tools/goldens.py
S docs/detail-notes/show-control/tools/goldens_room.py
S docs/detail-notes/show-control/tools/heads_golden.luau
S docs/detail-notes/show-control/tools/heads_golden.out
S docs/detail-notes/show-control/tools/room_specs.py
S docs/detail-notes/show-control/tools/scene_plan.luau
S docs/detail-notes/show-control/tools/scene_plan.py
S docs/detail-notes/show-control/tools/scene_specs.py
S docs/detail-notes/tools/crop.py
S docs/detail-notes/tools/live.luau
S docs/detail-notes/tools/proof.py
D docs/ops/README.md
D docs/ops/adding-music.md
S docs/ops/architecture.md
S docs/ops/audio-audition.md
D docs/ops/briefs.md
S docs/ops/build.md
S docs/ops/captures.md
D docs/ops/codex.md
D docs/ops/container.md
S docs/ops/gates.md
D docs/ops/history-rewrite-2026-11-commit-map.txt
D docs/ops/history-rewrite-2026-11.md
S docs/ops/massing.md
D docs/ops/merge-and-record.md
S docs/ops/onboarding.md
S docs/ops/place.md
S docs/ops/plan.md
S docs/ops/questions.md
S docs/ops/release-check.md
D docs/ops/review.md
S docs/ops/rojo.md
D docs/ops/rules.md
S docs/ops/setup.md
D docs/ops/studio-mcp.md
D docs/ops/subagents.md
S docs/ops/two-machines.md
S docs/ops/ui-loop.md
S docs/tools/hud-roles-demo.luau
S docs/ui-spec/moonlight-hud/source/tools/calib.js
S docs/ui-spec/moonlight-hud/source/tools/calib2.js
S docs/ui-spec/moonlight-hud/source/tools/check.js
S docs/ui-spec/moonlight-hud/source/tools/export.js
D tools/dash/events.py
D tools/dash/flush.py
D tools/dash/fold.py
D tools/dash/hub.py
D tools/dash/index.html
D tools/dash/journal.py
D tools/dash/knownred.py
S tools/dash/observe.py
S tools/dash/procview.py
D tools/dash/reconcile.py
S tools/dash/runstatus.py
D tools/dash/server.py
D tools/dash/speed.py
S tools/dash/tests/dashtest.py
D tools/dash/tests/test_fold.py
D tools/dash/tests/test_knownred.py
S tools/dash/tests/test_procview.py
S tools/dash/tests/test_runstatus.py
D tools/dash/tests/test_speed.py
D tools/dash/watch.py
D tools/director/places.sh
M tools/gate/.gitkeep
M tools/gate/tests/.gitkeep
D tools/land.sh
S tools/luau/README.md
S tools/luau/globalTypes.None.d.luau
S tools/rs/Cargo.lock
S tools/rs/Cargo.toml
S tools/rs/README.md
S tools/rs/bin/code_quality
S tools/rs/bin/hudicons
S tools/rs/bin/idfill
S tools/rs/bin/mhold
S tools/rs/bin/mockrun
S tools/rs/bin/msizes
S tools/rs/bin/mturn
S tools/rs/bin/numerics
D tools/rs/bin/prebuilt
D tools/rs/bin/run_suites
D tools/rs/bin/tree_path
S tools/rs/bin/which_suites
S tools/rs/cache/Cargo.toml
S tools/rs/cache/src/closure.rs
S tools/rs/cache/src/code_hash.rs
S tools/rs/cache/src/entry.rs
S tools/rs/cache/src/error.rs
S tools/rs/cache/src/fingerprint.rs
S tools/rs/cache/src/lib.rs
S tools/rs/cache/src/manifest.rs
D tools/rs/cache/src/name.rs
D tools/rs/cache/src/store.rs
S tools/rs/cache/tests/closure.rs
S tools/rs/cache/tests/fingerprint.rs
D tools/rs/cache/tests/store.rs
D tools/rs/check.sh
S tools/rs/checks/Cargo.toml
S tools/rs/checks/src/error.rs
S tools/rs/checks/src/id.rs
S tools/rs/checks/src/lib.rs
S tools/rs/checks/src/outcome.rs
D tools/rs/checks/src/report.rs
D tools/rs/checks/src/table.rs
S tools/rs/checks/src/tier.rs
D tools/rs/checks/tables/seoul.tiers
S tools/rs/checks/tests/report.rs
D tools/rs/checks/tests/seoul_table.rs
S tools/rs/checks/tests/table.rs
S tools/rs/checkset/Cargo.toml
D tools/rs/checkset/outside.txt
S tools/rs/checkset/src/additive.rs
S tools/rs/checkset/src/data.rs
S tools/rs/checkset/src/error.rs
S tools/rs/checkset/src/lib.rs
D tools/rs/checkset/src/main.rs
S tools/rs/checkset/src/metadata.rs
D tools/rs/checkset/src/select.rs
S tools/rs/checkset/src/sources.rs
S tools/rs/checkset/src/toml.rs
S tools/rs/checkset/tests/additive.rs
S tools/rs/checkset/tests/check_steps.rs
S tools/rs/checkset/tests/data.rs
S tools/rs/checkset/tests/default_base.rs
S tools/rs/checkset/tests/fixtures/facades-after.lock
S tools/rs/checkset/tests/fixtures/facades-after.toml
S tools/rs/checkset/tests/fixtures/facades-before.lock
S tools/rs/checkset/tests/fixtures/facades-before.toml
S tools/rs/checkset/tests/fixtures/metadata.json
S tools/rs/checkset/tests/select.rs
D tools/rs/checkset/tests/tests_only.rs
S tools/rs/clippy.toml
S tools/rs/common/Cargo.toml
S tools/rs/common/src/deadline.rs
S tools/rs/common/src/jobs.rs
S tools/rs/common/src/lib.rs
D tools/rs/common/src/machine_lock/files.rs
D tools/rs/common/src/machine_lock/full_suite.rs
D tools/rs/common/src/machine_lock/held.rs
S tools/rs/common/src/machine_lock/lines.rs
D tools/rs/common/src/machine_lock/mod.rs
S tools/rs/common/src/machine_lock/multi.rs
D tools/rs/common/src/machine_lock/pool.rs
D tools/rs/common/src/machine_lock/wait.rs
D tools/rs/common/src/process.rs
D tools/rs/common/src/runlog.rs
D tools/rs/common/src/status/line.rs
D tools/rs/common/src/status/mod.rs
D tools/rs/common/src/template.rs
S tools/rs/common/tests/interop.rs
S tools/rs/common/tests/no_absolute_paths_test.rs
S tools/rs/common/tests/pool.rs
S tools/rs/common/tests/runlog_status.rs
S tools/rs/common/tests/support/mod.rs
S tools/rs/gate/Cargo.toml
D tools/rs/gate/build.rs
S tools/rs/gate/src/analyze/attrib.rs
S tools/rs/gate/src/analyze/batch.rs
D tools/rs/gate/src/analyze/driver.rs
S tools/rs/gate/src/analyze/mod.rs
S tools/rs/gate/src/args.rs
S tools/rs/gate/src/bin/code_quality.rs
S tools/rs/gate/src/counts.rs
D tools/rs/gate/src/deps/graph.rs
S tools/rs/gate/src/deps/mod.rs
S tools/rs/gate/src/deps/names.rs
S tools/rs/gate/src/deps/requires.rs
D tools/rs/gate/src/deps/sourcemap.rs
S tools/rs/gate/src/deps/strings.rs
S tools/rs/gate/src/deps/view.rs
S tools/rs/gate/src/error.rs
S tools/rs/gate/src/exceptions.rs
D tools/rs/gate/src/keys.rs
S tools/rs/gate/src/lex.rs
S tools/rs/gate/src/lib.rs
D tools/rs/gate/src/lint/mod.rs
D tools/rs/gate/src/lint/selene.rs
D tools/rs/gate/src/lint/stylua.rs
S tools/rs/gate/src/out.rs
D tools/rs/gate/src/proc.rs
S tools/rs/gate/src/py/json.rs
S tools/rs/gate/src/py/jsonout.rs
S tools/rs/gate/src/py/mod.rs
S tools/rs/gate/src/py/ops.rs
S tools/rs/gate/src/py/repr.rs
S tools/rs/gate/src/py/text.rs
S tools/rs/gate/src/ratchet.rs
S tools/rs/gate/src/record.rs
D tools/rs/gate/src/rows.rs
D tools/rs/gate/src/run.rs
D tools/rs/gate/src/scope.rs
S tools/rs/gate/src/selftest/batch.rs
S tools/rs/gate/src/selftest/cases.rs
S tools/rs/gate/src/selftest/fake.rs
S tools/rs/gate/src/selftest/mod.rs
D tools/rs/gate/src/store.rs
S tools/rs/gate/src/temp.rs
S tools/rs/gate/src/util.rs
S tools/rs/gate/tests/base.rs
S tools/rs/gate/tests/crash.rs
S tools/rs/gate/tests/incremental.rs
S tools/rs/gate/tests/selftest.expected
D tools/rs/gate/tests/selftest.rs
S tools/rs/gate/tests/support/mod.rs
D tools/rs/gate/tests/unusable_cache.rs
D tools/rs/luaubundle/Cargo.toml
D tools/rs/luaubundle/src/boutique.rs
D tools/rs/luaubundle/src/lib.rs
D tools/rs/luaubundle/src/main.rs
D tools/rs/luaubundle/src/mock.rs
D tools/rs/luaubundle/src/run.rs
D tools/rs/luaubundle/src/source.rs
D tools/rs/luaubundle/src/tree.rs
D tools/rs/luaubundle/src/wrap.rs
S tools/rs/luaubundle/tests/wrapper_test.rs
S tools/rs/mbridge/Cargo.toml
S tools/rs/mbridge/src/cli.rs
D tools/rs/mbridge/src/connect.rs
D tools/rs/mbridge/src/lib.rs
S tools/rs/mbridge/src/main.rs
D tools/rs/mbridge/src/relay.rs
D tools/rs/mbridge/src/serve.rs
D tools/rs/mbridge/tests/bridge.rs
S tools/rs/mbridge/tests/setup.rs
S tools/rs/mcheck/Cargo.toml
D tools/rs/mcheck/src/call.rs
D tools/rs/mcheck/src/checkin.rs
S tools/rs/mcheck/src/cli.rs
S tools/rs/mcheck/src/discover.rs
S tools/rs/mcheck/src/error.rs
D tools/rs/mcheck/src/event.rs
D tools/rs/mcheck/src/flush/copy.rs
D tools/rs/mcheck/src/flush/due.rs
S tools/rs/mcheck/src/flush/git.rs
S tools/rs/mcheck/src/flush/lock.rs
D tools/rs/mcheck/src/flush/mod.rs
D tools/rs/mcheck/src/flush/run.rs
D tools/rs/mcheck/src/flush/tree.rs
D tools/rs/mcheck/src/flush/when.rs
D tools/rs/mcheck/src/journal.rs
S tools/rs/mcheck/src/json.rs
S tools/rs/mcheck/src/lib.rs
D tools/rs/mcheck/src/main.rs
S tools/rs/mcheck/src/names.rs
S tools/rs/mcheck/src/notify.rs
S tools/rs/mcheck/src/root.rs
S tools/rs/mcheck/tests/checkin.rs
D tools/rs/mcheck/tests/flush.rs
S tools/rs/mcheck/tests/notify.rs
S tools/rs/mcheck/tests/root.rs
S tools/rs/mcheck/tests/support/mod.rs
S tools/rs/mcheck/tests/write.rs
S tools/rs/mhold/Cargo.toml
D tools/rs/mhold/src/caps.rs
S tools/rs/mhold/src/cli.rs
D tools/rs/mhold/src/hold.rs
S tools/rs/mhold/src/lib.rs
S tools/rs/mhold/src/main.rs
S tools/rs/mhold/tests/slots.rs
S tools/rs/mhold/tests/support/mod.rs
S tools/rs/mhold/tests/wrapper_test.rs
S tools/rs/mjob/Cargo.toml
S tools/rs/mjob/src/bin/mtargets.rs
S tools/rs/mjob/src/bin/mwait.rs
D tools/rs/mjob/src/checks.rs
S tools/rs/mjob/src/cli.rs
D tools/rs/mjob/src/git.rs
S tools/rs/mjob/src/lib.rs
D tools/rs/mjob/src/main.rs
D tools/rs/mjob/src/report.rs
D tools/rs/mjob/src/runner/job.rs
S tools/rs/mjob/src/runner/mod.rs
D tools/rs/mjob/src/stop.rs
D tools/rs/mjob/src/targets/busy.rs
D tools/rs/mjob/src/targets/find.rs
S tools/rs/mjob/src/targets/format.rs
D tools/rs/mjob/src/targets/measure.rs
D tools/rs/mjob/src/targets/mod.rs
S tools/rs/mjob/src/targets/plan.rs
S tools/rs/mjob/src/wait/args.rs
D tools/rs/mjob/src/wait/mod.rs
S tools/rs/mjob/src/wait/state.rs
D tools/rs/mjob/src/wait/tail.rs
S tools/rs/mjob/src/workers.rs
S tools/rs/mjob/tests/checkin.rs
S tools/rs/mjob/tests/mwait.rs
D tools/rs/mjob/tests/run.rs
S tools/rs/mjob/tests/stop.rs
S tools/rs/mjob/tests/support/mod.rs
D tools/rs/mjob/tests/targets.rs
S tools/rs/msizes/Cargo.toml
S tools/rs/msizes/src/cli.rs
D tools/rs/msizes/src/compare.rs
D tools/rs/msizes/src/digest.rs
S tools/rs/msizes/src/disk.rs
S tools/rs/msizes/src/error.rs
S tools/rs/msizes/src/lib.rs
D tools/rs/msizes/src/main.rs
D tools/rs/msizes/src/project.rs
S tools/rs/msizes/src/served.rs
D tools/rs/msizes/src/snippet.rs
D tools/rs/msizes/src/source.rs
S tools/rs/msizes/src/sourcemap.rs
D tools/rs/msizes/src/tsv.rs
S tools/rs/msizes/tests/compare.rs
S tools/rs/msizes/tests/digest.rs
S tools/rs/msizes/tests/disk.rs
S tools/rs/msizes/tests/wrapper_test.rs
S tools/rs/mstatus/Cargo.toml
S tools/rs/mstatus/src/cli.rs
S tools/rs/mstatus/src/format.rs
S tools/rs/mstatus/src/gather/branches.rs
S tools/rs/mstatus/src/gather/git.rs
D tools/rs/mstatus/src/gather/jobs.rs
S tools/rs/mstatus/src/gather/mod.rs
S tools/rs/mstatus/src/gather/places.rs
D tools/rs/mstatus/src/gather/pool.rs
S tools/rs/mstatus/src/lib.rs
S tools/rs/mstatus/src/main.rs
S tools/rs/mstatus/src/model.rs
S tools/rs/mstatus/src/render.rs
D tools/rs/mstatus/src/select.rs
S tools/rs/mstatus/tests/gather.rs
S tools/rs/mstatus/tests/render.rs
S tools/rs/mturn/Cargo.toml
S tools/rs/mturn/src/candidates.rs
D tools/rs/mturn/src/cli.rs
S tools/rs/mturn/src/expected.rs
S tools/rs/mturn/src/git.rs
S tools/rs/mturn/src/lib.rs
S tools/rs/mturn/src/main.rs
D tools/rs/mturn/src/rojo.rs
S tools/rs/mturn/src/roots.rs
S tools/rs/mturn/tests/expected_test.rs
S tools/rs/rust-toolchain.toml
S tools/rs/rustfmt.toml
S tools/rs/suites/Cargo.toml
S tools/rs/suites/build.rs
D tools/rs/suites/src/app.rs
S tools/rs/suites/src/batch.rs
D tools/rs/suites/src/bin/run_suites_parity.rs
S tools/rs/suites/src/checkin.rs
S tools/rs/suites/src/cli.rs
D tools/rs/suites/src/closure.rs
S tools/rs/suites/src/consts.rs
S tools/rs/suites/src/error.rs
D tools/rs/suites/src/hooks.rs
D tools/rs/suites/src/key.rs
S tools/rs/suites/src/lib.rs
S tools/rs/suites/src/main.rs
D tools/rs/suites/src/outcome.rs
S tools/rs/suites/src/parity/mask.rs
S tools/rs/suites/src/parity/mod.rs
S tools/rs/suites/src/parity/replay.rs
S tools/rs/suites/src/parity/uncacheable.rs
S tools/rs/suites/src/patterns.rs
D tools/rs/suites/src/prepare.rs
D tools/rs/suites/src/printer.rs
D tools/rs/suites/src/procs.rs
S tools/rs/suites/src/record.rs
D tools/rs/suites/src/repo.rs
D tools/rs/suites/src/runner.rs
S tools/rs/suites/src/scan/formatters.rs
S tools/rs/suites/src/scan/luau.rs
S tools/rs/suites/src/scan/mod.rs
S tools/rs/suites/src/scan/python.rs
S tools/rs/suites/src/scan/shell.rs
D tools/rs/suites/src/select.rs
S tools/rs/suites/src/selftest.rs
D tools/rs/suites/src/snapshot.rs
D tools/rs/suites/src/stop.rs
S tools/rs/suites/src/summary.rs
D tools/rs/suites/src/template.rs
D tools/rs/suites/src/timing.rs
S tools/rs/suites/tests/build_script_test.rs
S tools/rs/suites/tests/cache_test.rs
S tools/rs/suites/tests/check_target_test.rs
S tools/rs/suites/tests/land_container_test.rs
S tools/rs/suites/tests/land_docs_test.rs
S tools/rs/suites/tests/land_rebaseline_test.rs
S tools/rs/suites/tests/land_sha_test.rs
S tools/rs/suites/tests/run_suites_test.rs
S tools/rs/suites/tests/wrapper_tree_test.rs
S tools/rs/whichsuites/Cargo.toml
D tools/rs/whichsuites/src/analyze.rs
D tools/rs/whichsuites/src/bin/which_suites_parity.rs
S tools/rs/whichsuites/src/buildread.rs
S tools/rs/whichsuites/src/buildread/prose.rs
S tools/rs/whichsuites/src/buildread/pyquoted.rs
S tools/rs/whichsuites/src/buildread/rowkeyed.rs
S tools/rs/whichsuites/src/cli.rs
D tools/rs/whichsuites/src/closures.rs
D tools/rs/whichsuites/src/consts.rs
D tools/rs/whichsuites/src/crates.rs
S tools/rs/whichsuites/src/diffs.rs
S tools/rs/whichsuites/src/discover.rs
S tools/rs/whichsuites/src/disk.rs
S tools/rs/whichsuites/src/error.rs
S tools/rs/whichsuites/src/git.rs
S tools/rs/whichsuites/src/kitmap/deleted.rs
S tools/rs/whichsuites/src/kitmap/fields.rs
S tools/rs/whichsuites/src/kitmap/lines.rs
S tools/rs/whichsuites/src/kitmap/mod.rs
S tools/rs/whichsuites/src/kitmap/parse.rs
S tools/rs/whichsuites/src/kitmap/paths.rs
S tools/rs/whichsuites/src/kitmap/paths/calls.rs
S tools/rs/whichsuites/src/kitmap/sections.rs
S tools/rs/whichsuites/src/kitmap/sibling.rs
S tools/rs/whichsuites/src/kitmap/spread.rs
S tools/rs/whichsuites/src/kitreaders.rs
S tools/rs/whichsuites/src/kitrule.rs
D tools/rs/whichsuites/src/kitvalues/compare.rs
S tools/rs/whichsuites/src/kitvalues/dump.luau
S tools/rs/whichsuites/src/kitvalues/dump.rs
D tools/rs/whichsuites/src/kitvalues/functext.rs
S tools/rs/whichsuites/src/kitvalues/mod.rs
D tools/rs/whichsuites/src/kitvalues/sources.rs
S tools/rs/whichsuites/src/lib.rs
S tools/rs/whichsuites/src/main.rs
S tools/rs/whichsuites/src/numerics.rs
S tools/rs/whichsuites/src/parity/cases.rs
D tools/rs/whichsuites/src/parity/compare.rs
D tools/rs/whichsuites/src/parity/mod.rs
S tools/rs/whichsuites/src/patterns.rs
D tools/rs/whichsuites/src/process.rs
S tools/rs/whichsuites/src/py/errors.rs
S tools/rs/whichsuites/src/py/json.rs
S tools/rs/whichsuites/src/py/mod.rs
S tools/rs/whichsuites/src/py/path.rs
S tools/rs/whichsuites/src/py/re.rs
S tools/rs/whichsuites/src/py/shlex.rs
S tools/rs/whichsuites/src/py/text.rs
S tools/rs/whichsuites/src/reads.rs
S tools/rs/whichsuites/src/report.rs
D tools/rs/whichsuites/src/run.rs
D tools/rs/whichsuites/src/suites.rs
S tools/rs/whichsuites/src/syspath.rs
S tools/rs/whichsuites/src/tree.rs
S tools/rs/whichsuites/tests/built_crates_test.rs
S tools/rs/whichsuites/tests/default_base_test.rs
S tools/rs/whichsuites/tests/kit_derive_test.rs
S tools/rs/whichsuites/tests/kit_sections_test.rs
S tools/rs/whichsuites/tests/kit_sibling_test.rs
S tools/rs/whichsuites/tests/kit_values_test.rs
D tools/rs/whichsuites/tests/new_test_file_test.rs
S tools/rs/whichsuites/tests/process_test.rs
S tools/rs/whichsuites/tests/retired_suites_test.rs
S tools/rs/whichsuites/tests/which_suites_test.rs
S tools/rs/whichsuites/tests/whole_repo_read_test.rs
S tools/rs/whichsuites/tests/wrapper_tree_test.rs
```

## Continued evidence


**05:57:28 UTC** Compared `check.sh` with `checkset`, the real cross-crate test imports, wrapper selection, the cache API and the hand-curated checks table. The table has 242 blocking, 371 warning and 147 retired entries plus nine exceptions. Rejected concerns about case collisions in encoded cache keys and unlisted checks defaulting to warning. Logged all 551 paths above. The remaining areas include job and process lifetimes, machine slots, dashboard and status consumers, Docker, hooks and auxiliary tools.

### OPS-23 | Medium | Confirmed | Reliability | A nested Seoul check can wait forever for slots its parent already holds

Job scheduling. `tools/rs/mhold/src/caps.rs:11–16,62–74,89–99` advertises how many slots its children already have. `tools/rs/mjob/src/main.rs:58–64` instead reads `inherited_slots`, a **boolean** converted to 0 or 1 at `tools/rs/common/src/machine_lock/mod.rs:119–145`. A four-core machine has six slots. A parent `mhold slots check` takes all six, then waits for `mjob run HEAD seoul-check`. That job reads eight workers from `studio/context/seoul_fork.py:40` via `tools/rs/mjob/src/checks.rs:98–105`, clamps to six, and asks for six slots at `tools/rs/mjob/src/runner/job.rs:183–193,212–231`. After consuming its one inherited slot, `tools/rs/common/src/machine_lock/pool.rs:276–286,311–340` waits for five machine slots. All are held by the waiting parent. A multi-taker lock cannot release the parent's slots.

I traced this schedule, without starting a blocking process. `tools/rs/mhold/tests/slots.rs:53` covers a nested mhold, not an mjob. Use the ancestor's actual reservation for the matching pool, and refuse or limit work that would require growing it while nested. Exercise both adequate and undersized parent reservations with a short bounded private-pool fixture. Moderate complexity. Respect Python workers' separate concurrency controls and avoid oversubscribing the machine. This affects nested use, not every standalone job.

### OPS-24 | Medium | Confirmed | Bug | A failed cleanup can leave a successful job report

Job result ownership. `tools/rs/mjob/src/runner/job.rs:104–131,305–335` writes `exit` to the grouped report **before** status and worktree cleanup. If a successful check leaves a locked worktree or removal fails, `tools/rs/mjob/src/git.rs:52–55` returns an error, `failed` changes 0 to 125, and DONE, status and the process reflect that failure. `tools/rs/mjob/src/main.rs:76–87` still prints the saved `exit 0` report. Its header explicitly promises the job exit when a step fails (`tools/rs/mjob/src/report.rs:32–35`). A person or reader taking just the report as the result misses the failed cleanup and leftover checkout.

I followed a return error from `worktree_remove` through both writers. Existing `tools/rs/mjob/tests/run.rs:87–144` checks report/status agreement on a failing check with successful removal. Finalize the overall exit after cleanup, preserving the guarantee that the report exists before DONE. Add cleanup failure after a passing command and after a nonzero command. Low complexity. Keep the primary failure code when both steps fail.

### OPS-25 | Medium | Confirmed | Performance | The waiter repeatedly moves almost an entire log on large reads

`mwait` polling. `tools/rs/mjob/src/wait/tail.rs:45–63` reads new bytes into a vector, copies them into `partial`, then `drain(..=end).collect()` removes **one line from the front** per iteration. Each drain leaves the rest contiguous, shifting the unread suffix. Attaching to an existing long job or reading a burst of n equal L-byte lines implies L × n × (n−1)/2 bytes of suffix relocation, plus a new allocation for every line. At 10,000 lines of 100 bytes a 1 MB read entails about 5 GB of logical moves. A 5 MB read at the same density entails about 125 GB. These are algorithmic counts, not timings or claims about typical log sizes. `tools/rs/mjob/src/wait/mod.rs:164–187` checks the deadline only after parsing.

Use one pass with a cursor and retain only the incomplete suffix per read. Measure time, allocations and deadline overshoot at fixed line width with doubled line counts for both backlog and incremental input. Compare DONE precedence, split lines, lock state and grouped failures with `tools/rs/mjob/tests/mwait.rs`. Low to moderate complexity. The iterator must preserve CRLF handling and the final unterminated line.

### OPS-26 | Medium | Strong evidence | Reliability | Target pruning can remove a build that started after the process scan

Cargo housekeeping. `tools/rs/mjob/src/targets/mod.rs:107–145` measures targets, snapshots processes once, then walks every eligible checkout's tracked files **before** computing a deletion order. At lines 181–189 `delete_target` checks only the name `target` and directory type before recursive removal. `recently_checked` at lines 169–178 sets its timestamp before the walk. A second worktree with a previously idle target can therefore skip its own cap check because the first is recent, acquire its wrapper tree lock (`tools/rs/bin/run_suites:79–85,95–98`), start writing build products and then lose that same target to the first process. Its tracked sources need not change. The cap neither takes that lock nor revisits activity. The protections for the caller and main in `tools/rs/mjob/src/targets/find.rs:87–97` do not extend to this second linked worktree.

This is an interleaving I traced, not an observed deletion. Require mutually exclusive use and deletion for managed targets, with fresh liveness and activity checks at deletion for independently invoked builders. Reproduce using a tiny test cap, an older linked checkout and a build synchronized after the first process sample. Keep unreadable probes conservative as `tools/rs/mjob/tests/targets.rs:386` does. Moderate complexity, especially avoiding lock inversion with an invoked wrapper.

### OPS-27 | Low | Confirmed | Performance | The target cap restats a whole checkout once per tool

Over-cap runs of `mtargets`. `tools/rs/mjob/src/targets/find.rs:76–108` deduplicates target paths, while `tools/rs/mjob/src/targets/mod.rs:133–142` calls `tracked_newest` once per unprotected **target**. `tools/rs/mjob/src/targets/measure.rs:58–82` runs `git ls-files -z` and stats each tracked path. I counted 7,239 tracked names and ten distinct `TREES_DIR` values in `tools/rs/bin/`. With all ten wrappers built plus an in-tree target in a linked checkout this means up to 11 Git launches and 79,629 tracked path probes instead of one launch and 7,239 probes. This is an upper-bound count for one such checkout, not timing. The ten-minute stamp normally limits frequency and below-cap runs avoid this phase.

Compute the tracked timestamp once per distinct canonical worktree within one run. Benchmark a single checkout with one and then several wrapper targets, counting git processes, metadata calls and elapsed time. Preserve conservative errors and do not treat a memoized timestamp as a substitute for the deletion-time guard in OPS-26. Low complexity.

### OPS-28 | Medium | Confirmed | Performance | Waiting for one slot leaves a thread per long-held slot behind

Machine pool. When no slot is free, `tools/rs/common/src/machine_lock/pool.rs:260–273` passes every busy file to `await_any`. `tools/rs/common/src/machine_lock/wait.rs:36–65,69–90` spawns a detached thread per file. The first successful lock returns a slot and sets `done`. The other threads cannot read that flag until their **blocking** lock succeeds. Subsequent saturated acquisitions in the same process spawn new groups. The queue lock serializes the callers, not the earlier detached threads. `tools/rs/suites/src/runner.rs:121` is a recurring consumer.

For example, with 48 slots and 47 held for the duration, 20 fully occupied waits won by the same short-lived slot leave up to 940 extra blocked threads and open files. This is a schedule bound from the code, not a measured peak. The next thread spawn or file open can then fail, and later releases have many stale waiters. Bound outstanding waiters across acquisitions, retaining fair queue order, fast wakeups and Python interoperability. Instrument live thread and file counts in a private pool with one rotating slot across many acquisitions, and test partial spawn failures. Moderate to high complexity due to fairness and process boundaries.

**06:00:05 UTC** Traced machine-lock acquisition and inheritance, job stop and report paths, `mwait` parse costs and `mtargets` discovery and cleanup. Compared against `mhold/tests/slots.rs`, `mjob/tests/{run,mwait,targets}.rs` and the README. The old wrapper-name decoder protects legacy names and final deletion rejects direct symlink targets. The live-build race remains. No job, waiter, process probe or pruning operation ran. Next are job evidence, check-in and status readers.

### OPS-29 | High | Confirmed | Reliability | A stale sibling repository can receive this checkout's journal and push it to the wrong origin

Progress delivery. `tools/rs/mcheck/src/flush/mod.rs:125–145` derives a sibling directory from the checkout name. `tools/rs/mcheck/src/flush/run.rs:11–38` validates the source root's Git common directory. For an existing destination, `tools/rs/mcheck/src/flush/tree.rs:56–65` checks only `.git` and `symbolic-ref --short HEAD == progress`. A same-named sibling left after moving or replacing the main clone can be a separate repo or a worktree of the former clone still on `progress`. It passes. Copy, commit and `push --set-upstream origin progress` all then run against the unrelated destination (`tools/rs/mcheck/src/flush/run.rs:37–41`, `tools/rs/mcheck/src/flush/tree.rs:111–130,151–168`). This can disclose local operational events to another repository or change its history. A failed dashboard notify initiates this in the background (`tools/rs/mcheck/src/main.rs:44–53`).

I traced path acceptance and destination selection without accessing a remote. Require canonical common-directory identity and the expected worktree before any repair, copy or Git mutation. Extend `tools/rs/mcheck/tests/flush.rs:239–282` with a second disposable local repository on the same branch at the predicted path and check no changes in either repository. Low to moderate complexity, including canonical paths and orphan-branch initialization. No evidence of an actual misdirected push.

### OPS-30 | High | Confirmed | Bug | The progress publisher includes unrelated staged and untracked files

Even in the correct progress worktree, `tools/rs/mcheck/src/flush/tree.rs:109–130` uses `git add --all`, reads the entire cached diff and commits it. `writer_of` is for the message alone. `tools/rs/mcheck/src/flush/run.rs:35–41` attempts this after a copy of **zero** events as well. An unrelated unignored scratch note, existing staged edit, or deletion in that worktree can be captured and pushed on an automatic flush. The stated contract is journal files and completion of interrupted copies (`tools/rs/README.md:498–507`), and the worktree is an ordinary local directory.

Source trace, no staging or publishing. Restrict the worktree changes accepted for a progress commit to verified journal output, including previously interrupted copies. Refuse unrelated staged state rather than committing it incidentally. Add tracked, untracked and staged bystanders to the no-new-events fixture in `tools/rs/mcheck/tests/flush.rs:191–208`; verify they remain local and unmodified. Moderate complexity, keeping partial journal repair and exact commit accounting.

### OPS-31 | High | Confirmed | Bug | A fresh clone silently drops a returning writer's events

Journal continuity. `.gitignore:25` excludes `/status/`. A new clone starts a writer's local journal empty. `tools/rs/mcheck/src/call.rs:47–75`, `tools/rs/mcheck/src/journal.rs:57–65,112–141` and `tools/rs/mcheck/src/event.rs:65–75` derive identities like `director:1` solely from the local tail. On first flush, `tools/rs/mcheck/src/flush/tree.rs:69–82` can recover an existing progress branch, then `tools/rs/mcheck/src/flush/copy.rs:91–107,137–152,164–168` retains **only** sequences above that writer's prior maximum across all dates. If origin already has director through 250, up to 250 different new events are skipped as already published. Repeated flushes cannot recover them. The same issue follows removal of one local journal. This violates the eventual delivery contract of `docs/prompts/63-status-dashboard.md:55–63`.

I traced empty local state against a nonempty branch. The lost-tree fixture at `tools/rs/mcheck/tests/flush.rs:261–281` keeps the local journal, testing the inverse. Establish writer continuity at clone initialization or use an unambiguous writer identity per independent sequence. Detect equal IDs with different contents before considering them delivered. Moderate to high complexity, including offline writes, dashboard deduplication and old progress history. No remote queried.

### OPS-32 | Medium | Confirmed | Reliability | One clone's delayed flush suppresses another clone's only flush

Progress scheduling. `tools/rs/mcheck/src/flush/mod.rs:126–147` gives every checkout on a machine the same default stamp and pending lock, although the source journal and destination tree differ between independent clones. With the server down and a recently stamped flush, A's deferred publisher holds the pending lock. B records a distinct writer's final event and reaches `tools/rs/mcheck/src/flush/due.rs:69–76`, which returns without spawning because the stamp is recent and **a** waiter exists. Even if B starts a waiter, `tools/rs/mcheck/src/flush/when.rs:52–67` skips on an occupied pending lock. A's process only reads A's root. B can remain unflushed indefinitely until another manual or automatic trigger.

Static two-root trace, independent of OPS-31's writer collisions. Preserve the machine exclusion lock but scope due and pending work to the main checkout, or make the waiter drain every pending root. Extend the fake-clock waiter tests in `tools/rs/mcheck/tests/flush.rs:375–465` with two independent roots and no later calls. Moderate complexity. Linked worktrees sharing a main root should continue coalescing.

### OPS-33 | Medium | Confirmed | Performance | Slow dashboard notifications serialize suite completion and distort the timeline

`tools/rs/suites/src/timing.rs:145–186` enqueues a progress event per logged suite, then a final done. `tools/rs/mcheck/src/checkin.rs:240–285` uses an unbounded queue and one worker. The worker runs `call::write` and a synchronous `deliver` before taking the next event. `finish` joins it. Worse for the development-speed record required in `docs/prompts/63-status-dashboard.md:63–65`, `tools/rs/mcheck/src/call.rs:73–75` stamps time at the delayed write. A server accepting connections but withholding responses can consume the 200 ms budget (`tools/rs/mcheck/src/notify.rs:14–15,118–133`) for every event. A fast batch of 100 cached suites can then introduce roughly 20 seconds of notification backlog and apparent step time, even when the logged checks already finished. This is a modeled case, not an observed slowdown. A refused connection normally returns much faster.

Record occurrence time when enqueuing, preserve every journal record, and bound or combine redundant wakeups independently of that writer. Measure finish latency and event timestamp skew with a delayed local responder versus refusal and normal service. Assert exact journal ordering, fallback flushing and final status across a burst. Moderate complexity because delivery is best effort but journal durability is required.

### OPS-34 | Low | Confirmed | Performance | Each flush rescans every historical date for every writer

Progress branch. At `tools/rs/mcheck/src/flush/copy.rs:90–108,164–168` every local journal calls `flushed_seq`, which relists the full progress folder, stats every date's writer file, and when present opens each file for repair and then for a separate tail read. Work grows with local writers × days of history, even if only one line was added. At 20 writers and 365 days there are 7,300 existence checks and up to 14,600 existing-file opens per flush. These are illustrative counts, not measured repository history. The dashboard arms another flush every 30 seconds during continuous activity (`tools/dash/flush.py:1–23`).

Share one historical index across writers and avoid double reads of complete tails, retaining a verifiable fallback for interrupted copies or a rebuilt worktree. Compare filesystem calls and elapsed time on synthetic one-day and one-year histories with identical pending lines. Verify exact bytes, partial tails and missing dates. Moderate complexity. Avoid a persistent cursor that could falsely certify unpublished data.

**06:03:03 UTC** Compared `mcheck` journal, writer/sequence, notification and progress flushing with brief 63 and `mjob`/suite check-in consumers. Confirmed the tests reserve sequences on a torn final newline, preserve records after loss of the progress tree and avoid force pushes. The independent root and fresh-local-journal cases differ from those tests. Checked `mstatus` against the documented four blocks. The common pool probe is under review. Mapped coverage is current through this check.

### OPS-35 | Low | Confirmed | Bug | Read-only status creates machine slot files

`tools/rs/README.md:575–590` describes a read-only screen. `tools/rs/mstatus/src/gather/pool.rs:10–14` uses `Pool::probe_held` in `tools/rs/common/src/machine_lock/pool.rs:183–196`. It calls `tools/rs/common/src/machine_lock/files.rs:30–38` with `.write(true).create(true)` for each slot. An idle machine with no existing files gains one per slot on the first status query. Read-only paths can also cause an unavailable status even when the existing files permit a shared read. By contrast `tools/rs/common/src/machine_lock/full_suite.rs:32–41` treats absence as free without creation.

I inspected the open flags without running a status probe. Use the read-only approach for observation, preserving the acquisition path used by real holders. Extend `tools/rs/mstatus/tests/gather.rs:146–160` with an initially absent pool and assert the directory is unchanged. Low complexity. Account for the gap between a missing file and a concurrent creation as an ordinary snapshot race.

### OPS-36 | Medium | Confirmed | Bug | The dashboard cannot see newly cached main failures

Suite cache → dashboard. `tools/rs/suites/src/record.rs:20,131,157–164` now opens `Cache::open(root, RESULTS_TOOL)?.by_item()`. `tools/rs/cache/src/store.rs:23,88–104,134–149` writes under `cache/run_suites/items-v1/<encoded-item>/<entry>.bin`. The active watcher at `tools/dash/watch.py:120–123` points `tools/dash/knownred.py:130–159` at `cache/run_suites`, checks that folder's mtime, and uses only a single `os.scandir` level. It skips the `items-v1` directory. Even a forced scan cannot see any current result, while a leftover old flat failure can appear indefinitely. Normal ongoing nested writes also leave the root mtime unchanged.

The path comparison establishes the mismatch without reading anyone's cache. `tools/dash/tests/test_knownred.py:118–157` uses a flat fixture and skips the real-cache check if neither records nor skipped files are found. Make the consumer follow the writer's versioned layout and nested invalidation, with a fixture exercising replacement of an existing item, a stale flat result and failure-to-pass. Moderate complexity. Preserve read-only behavior and avoid rescanning all payloads every dashboard tick.

### OPS-37 | Medium | Confirmed | Reliability | One malformed event prevents later journal events from being read

Dashboard replay. `tools/dash/events.py:88–91` performs `kind not in FIELDS` before establishing that the value is a string. A JSON object or list there raises a Python `TypeError`, outside the `Malformed` handling at `tools/dash/journal.py:92–100`. `tools/dash/server.py:90–99,238–248` then exits the entire poll with the old cursor. Every subsequent pass retries that same line and cannot reach later valid lines in that writer's journal or the remaining sorted writers. Successful live notifies can mask missing replay.

I directly invoked the unchanged `events.parse_line` from `tools/dash` under `python3 -B` with a valid id, writer, seq and UTC timestamp, and `"kind":[]`. It raised `TypeError: cannot use 'list' as a dict key` at line 90. Normalize invalid kind types to `Malformed` and retain per-journal fault isolation. Add list and object kinds between two valid records to `tools/dash/tests/test_fold.py:117–127` and assert an accurate malformed count plus cursor advancement. Low complexity.

### OPS-38 | Medium | Confirmed | Quality | Documented automatic landing check-ins are absent

Operational ownership. `docs/prompts/63-status-dashboard.md:21–23` assigns tool-level progress to the tools. `tools/rs/README.md:494–496`, `tools/rs/mcheck/src/checkin.rs:12` and `tools/rs/suites/src/checkin.rs:5` all assert that the landing script exports `MCHECK_TASK` for `land:<branch>`. An ordinary invocation of `tools/land.sh:307–321,402–464,601–624` neither exports this nor creates a landing start, steps or done. A logged suite opens its own task if the caller didn't supply one, so the dashboard's landing durations and parent grouping are incomplete. A manual caller could supply its own events, but the documented handoff assigns this to the launcher.

I searched the whole script and checked the actual parent test at `tools/rs/mcheck/src/checkin.rs:159–167`. Related brief-63 entry points are also incomplete. `tools/director/places.sh:103–163,223–228,242–273` flushes the dashboard on request without recording hold, move or serve stages, and I found no mcheck call in `studio/context/seoul_plan.py`. Align the stated responsibility with the supported tools, preserving one owner per task. A recording stub should see one lifecycle for success and failure, with the nested suite reusing the task. Moderate complexity, including no-feedback and no-publish fixtures, shell hook protection and the frozen Python policy.

### OPS-39 | Medium | Confirmed | Bug | Updating a blocking reason counts the same blocked time twice

Dashboard development statistics. A second block while a task is already blocked just updates the reason (`tools/dash/fold.py:47–58`). However `tools/dash/speed.py:72–100` independently sums a span from **each** block to the next step or done. A reason update therefore overlaps the earlier interval. The inflated value is aggregated by kind, builder and brief at `tools/dash/speed.py:125–140` and displayed at `tools/dash/index.html:390–402`.

I called the existing pure `speed.task_figures` under bytecode-disabled Python with a start at second 0, blocks at 1 and 2 and done at 5. It returned `duration_s: 5.0` and `blocked_s: 7.0`. The actual blocked interval is four seconds. Use state transitions to count the union of blocked intervals, with a regression for consecutive blocks and a later separate blocked interval in `tools/dash/tests/test_speed.py:53–62`. Low complexity. Preserve the exclusion of unfinished intervals.

### OPS-40 | Medium | Confirmed | Performance | Every active dashboard snapshot rewrites the full event history

`tools/dash/server.py:59–60,101–105,212–217` schedules a snapshot every second when dirty. Each journal update marks the hub dirty. `tools/dash/hub.py:115–123,161–165` gathers references to **every** journal event under the same lock used by subscribers and notifications. `tools/dash/journal.py:127–143` converts the entire list to one JSON string, writes and fsyncs it, replaces the snapshot and fsyncs the folder. At E historical events, every changed second costs O(E) even for one appended event. For an illustrative 100,000 events averaging 200 serialized bytes, that is about 20 MB per snapshot or 1.2 GB per minute of continuous activity, before filesystem overhead. These are estimated logical bytes, not disk traffic measurements. Idle intervals skip the write.

Checkpoint less often or after a meaningful increment, while retaining immediate journal and live-event processing and replay from the last durable position. Measure bytes written, lock duration, notify latency and restart recovery after 1k, 10k and 100k historical events. Moderate complexity. More replay at startup is the main tradeoff.

### OPS-41 | Low | Confirmed | Performance | The dashboard redraws all panels for each event in a burst

`tools/dash/index.html:415–451` invokes `render()` separately for every SSE task and part and each one-second tick. It runs all panels including unchanged speed and journal data. `renderLanes` at lines 246–263 walks every task including old completed ones. `table` and `morph` at lines 119–179 build a fresh DOM tree and recursively compare nodes, even when the final visible mutation is tiny. The morph preserves much existing state, but still pays that allocation and walk. A batch changing 100 distinct tasks produces 100 task messages (`tools/dash/hub.py:95–101`), hence 100 passes and 100,000 task visits at a 1,000-task history, before other messages. Static counts only.

Combine same-frame changes and refresh only affected panels and live clock cells. Measure render calls, allocations, long frames and event-to-display latency in a burst, preserving one-second visibility, text selection and horizontal scrolling. Moderate complexity. I performed no browser or desktop interaction.

**06:06:21 UTC** Compared dashboard replay, SSE fan-out, the speed fold and active known-red reader with the writer. Ran 29 existing read-only Python checks under `python3 -B -m unittest` from `tools/dash/tests`, all passed. Selected `test_fold.FoldTest`, `test_procview`, `test_runstatus.FormatTest`, `test_knownred.FormatTest`, `test_knownred.RedTest.test_latest_and_red` and the five pure figure/convention/summary methods of `test_speed.SpeedTest`. Reproduced two defects by calling existing pure functions, without installing or writing fixtures. The snapshot writer, server, live cache and network were not exercised. Next are Docker, host/container handoffs and deployment scripts.

### OPS-42 | High | Confirmed | Bug | A damaged WSL profile marker discards the rest of the user's shell configuration

Setup. `docker/wsl-setup.sh:349–361,377–378` filters the existing `.profile` and `.bashrc` into a new file. The opening marker sets `skip = 1`. If a previous interruption or user edit left no closing marker, every subsequent line is dropped with a successful awk exit. The script then truncates the original file and copies back the filtered version. This exceeds the documented ownership of a single marked block. The final in-place copy can itself leave a partial file on interruption.

I piped five synthetic lines to the actual awk body from lines 355–359, with an opening marker and unrelated personal setting after it. Only the pre-marker line survived. No real profile was accessed. Validate balanced, unambiguous markers before replacing anything and preserve the original on failure. Check missing end, extra begin, complete rerun and interrupted writes in disposable fixture profiles. Moderate complexity, including permissions, symlinks and the two separate targets.

### OPS-43 | High | Confirmed | Reliability | A failed directory change can run container checks against main and report candidate success

The launch string in `tools/land.sh:376–387` uses `cd <candidate>;` followed by the suite and Rust checks. `docker/compose.yaml:23–36` starts in the **main** checkout. If the candidate directory is inaccessible in the container, the shell logs a failed cd and continues in main. A passing command there yields zero and `container: passed`. This can also yield a no-change Rust selection even though the candidate changed Rust. Explicit bind mounts for outside paths reduce exposure but do not verify a successful directory change.

Read-only zsh check with a nonexistent directory followed by the no-op builtin printed the missing-directory error and status 0. No container was built. Require successful entry and verify the intended checkout identity before any check. A simulated missing mount must fail before running a command, with an otherwise passing main checkout. Low complexity. Include paths with spaces and the SHA worktree.

### OPS-44 | Medium | Confirmed | Reliability | Two checkout names can still share a container Cargo target

`tools/land.sh:94–97,376–381` promises one container check target per checkout but encodes the absolute path by substituting hyphens for slashes, unlike the reversible wrapper encoder in `tools/rs/bin/tree_path:1–21`. I evaluated the exact zsh substitution for `/a-b/c` and `/a/b-c`. Both returned `-a-b-c`. The named volume persists, so a check of a second checkout can encounter another checkout's Cargo products and freshness decisions. This is the specific hazard described in `tools/rs/README.md:14–16`. Also, a space in that generated name enters the shell command without quoting.

Use a collision-free and shell-safe checkout identity for the check target. Exercise two colliding paths plus spaces through the landing command construction, mirroring the wrapper isolation fixture. Low to moderate complexity. Preserve the Linux volume placement and avoid deleting old targets without proving ownership.

### OPS-45 | Medium | Strong evidence | Reliability | A disconnected bridge client can leave its child behind indefinitely

Studio MCP bridge lifecycle. `tools/rs/mbridge/src/serve.rs:48–70` has an upstream thread pumping socket → child stdin, then the server blocks on `pump(stdout, &stream)` before the only kill and wait. A program ignoring stdin EOF while keeping stdout open but silent leaves this downstream read blocked after the client disconnects. The completed upstream thread does not notify or interrupt the reader. Reconnecting starts another child, so stale processes accumulate. The expected protocol shutdown usually exits on stdin closure, as `mbridge/src/lib.rs` documents. The claim that no connection leaves a process behind therefore depends on child cooperation.

Static trace through `tools/rs/mbridge/src/relay.rs:11–29`. `tools/rs/mbridge/tests/bridge.rs:148–181` covers an echo and a process closing **stdout**, the converse case. Bound shutdown after upstream completion, allow a final output grace period and ensure reaping on errors. Add a bounded silent-child fixture plus delayed final-output coverage. Moderate complexity, preserving ordinary half-close semantics and cross-platform shutdown. No bridge or socket was opened.

### OPS-46 | Medium | Confirmed | Reliability | Failed tool installation leaves the container running stale tools

`docker/entrypoint.sh:22–42` tries to install the current PATH binaries when input stamps differ. A failed fingerprint returns 1, ignored by the calling list. A failed install or output check ends in `|| echo`, normally returning success. The final `exec "$@"` proceeds unconditionally. On a persistent cargo volume (`docker/compose.yaml:34–38`), yesterday's binary can therefore handle today's job. A missing or stale `mbridge` affects registration too. The only indication is stderr, which the landing launcher redirects into the container log and normally leaves there on a zero exit. `docker/wsl-setup.sh:307–320` already treats these same failures as fatal.

I followed both failure codes without installing tools. Distinguish required startup binaries from optional integration and fail the affected command before using a previous version. Cover a failed fingerprint, a failed install with an old binary present and a missing secondary output in the stand-in setup fixtures at `tools/rs/mbridge/tests/setup.rs`. Low complexity, with compatibility for intentional offline cache hits.

### OPS-47 | Low | Confirmed | Quality | WSL verification cannot establish the exact Python version the install guide requires

Setup guidance. `docs/ops/setup.md:17–28,89–93` and `.claude/skills/moonlight-developer-install/SKILL.md:15–22` require exact gate versions, including Python, but WSL is directed to use its system `python3`. `docker/wsl-setup.sh:129–134,292–304` checks venv support and the installed **package** versions only. A matching package set on a different compatible interpreter can reach the success message while failing that documented pin. The explicit WSL decision in `docs/prompts/84-linux-container.md:73–77` lists pinned tools without Python, so the intended exception needs to be explicit.

Compared the guide, skill, script, `.python-version` and image base without changing machine settings. Resolve the WSL policy at its source and test the reported setup status against a mismatched interpreter with the right packages. Small documentation or version-check change, with possible WSL distribution compatibility implications.

**06:08:50 UTC** Compared Docker image, Compose, WSL and `mbridge` startup/cleanup with docs and brief 84. Verified the WSL awk partial-marker behavior with synthetic stdin, ambiguous container target names via zsh parameter expansion and failed-cd status with a no-op. No profiles, processes, containers or installation paths were changed. Root-owned Cargo volume creation is explicitly countered by the image's chown, so I dropped that lead. Next are instruction and hook contracts.

### OPS-48 | Low | Confirmed | Performance | The pre-tool hook parses an ordinary Git command five times

Claude hook. `.claude/settings.json:4–10` routes Bash calls to `.claude/hooks/guard.py:45–53`. After the word prefilter, each of five predicates in `.claude/hooks/guard_rules.py:185–186,340,494,542,587,624` independently runs `_commands(tool_input, cwd)`, including heredoc separation and tokenization in `.claude/hooks/shell_parse.py:172–190`. Most allowed foreground Git commands reach all five. The same input and same cwd should require only one parse. The extra four passes scale with the command text and token count.

A read-only in-process cProfile of `guard.decide` on a synthetic Bash event for `git status --short` counted five calls each to `parse`, `_split_heredocs` and `_tokens`. Median of five batches of ten in-process calls with 100 synthetic path arguments to `git status --short --` (3,011 bytes) measured 3.198 ms for decide and 0.540 ms per isolated parse. At zero paths those figures were 0.166 and 0.010 ms. These measurements exclude interpreter startup and do not show violation of the 100 ms reporting target in `.claude/hooks/tests/guard_test.py:34–38`. Small refactor to share immutable parsed commands per event. Preserve rule order, short-circuiting and nested command handling, then compare decision parity and parse count across the existing fixture corpus.


### OPS-49 | Low | Confirmed | Quality | The fresh Play checklist gives two incompatible first Studio calls

Shared Play role. `.claude/agents/playtest.md:28–29,68–71` says both to select a place from `list_roblox_studios` and “Your first Studio call is `get_studio_state`”. `docs/ops/studio-mcp.md:33–34` requires listing first because instance IDs change, echoed by `.claude/skills/moonlight-playtest/SKILL.md:23`. `.codex/agents/playtest.toml:3–5` imports that role unchanged. On a fresh run with multiple windows, taking the second statement literally requires an ID before discovery. This can stall preflight or invite reuse of a stale ID, precisely where the checklist aims to avoid attaching to another active run.

Verified by tracing both hosts' written preflight from a fresh agent with only its assigned place ID. No Studio access. Small wording change to identify state inspection as the first *targeted* call after discovery and matching. Check the cold-start checklist against two same-named windows and an already-running Play so stop-and-report stays before any action.


**06:11:45 UTC** Traced hook configuration, shared Bash parsing, Codex role definitions, skill links and Play preflight in `.claude`, `.agents`, `.codex` and `docs/ops/studio-mcp.md`. An automatic context compaction interrupted the hook inspection around 06:09–06:10, followed by a fresh read of the audit contract and hook lines. Reproduced five parses in memory without executing the command. The advertised hook CPU target is informational, so no target failure is claimed. Builder look work and required Play evidence have separate scopes. Next are auxiliary tools referenced by operating procedures and archived diagnostics.

### OPS-50 | Low | Confirmed | Quality | All 67 numerics headers send maintainers to a retired command

Show tooling. `tools/rs/numerics/src/modules.rs:16–18` still emits “Generated by docs/detail-notes/45-precomputed-shows/tools/generate.py”, including `studio/club/client/PreparedNumerics/Index.luau:2`. A maintainer following the project's generator-header rule arrives at `docs/detail-notes/45-precomputed-shows/tools/generate.py:4,356–362`, which exits 2 and points to `generate_numerics.py`. Git lists no such file. The active pair in `docs/detail-notes/45-precomputed-shows/README.md:106–115` is `tools/rs/bin/numerics generate` and `check`. A regeneration request reaches a dead end unless the reader discards both instructions.

Counted all 67 headers and traced the CLI without running generation. Independently verified declared modules' bytes, digests, coverage and three inputs against the manifest. This is operator guidance drift, with no evidence of corrupt outputs. Smallest change is the retired command's redirect to the live tool. Check that redirect and its target in the tooling tests. Editing the emitted header immediately would disturb byte parity and the manifest, so coordinate such a change with authorized regeneration.


### OPS-51 | Low | Confirmed | Bug | The archived table-light assembler overwrites working examples with incomplete output and exits zero

Diagnostic harness. `docs/detail-notes/5c1-tools/README.md:17–19` says to rebuild the two scripts using `docs/detail-notes/5c1-tools/tablelights/assemble.sh`. Its `build` opens the destination with `} > "$1"` (line 51), then attempts to read `KitEntries.luau` and `TablePuck.body.luau` (14,48), both absent from the checkout and the tracked tree. The harness at line 50 exists and supplies a zero exit status. Lines 53–54 repeat the error for both tracked examples, erasing the embedded definitions used in `docs/detail-notes/5c1-tools/tablelights/test-B.luau:7–16` and `docs/detail-notes/5c1-tools/tablelights/test-B-cocktail.luau:7–16`.

Replayed only the three input reads in a shell group piped to a byte count. Both missing-file errors appeared, the group returned 0 and only the 1,215-byte cocktail harness came through. No assembler run or redirected files. Scope is optional non-shipping diagnostics. Small correction to retire this path or restore the inputs and validate them before emitting either example. A missing-input fixture should leave both existing examples byte-identical, with a nonzero result.

### OPS-52 | Low | Confirmed | Quality | The table-light cleanup instructions leave both fixtures in place

Diagnostic operator guidance. `docs/detail-notes/5c1-tools/README.md:19–22` promises that `stage2-cleanup.luau` “removes every TableLight_* model”. In `docs/detail-notes/5c1-tools/tablelights/stage2-cleanup.luau:1–17`, `local OPTION = nil` skips the only destroy call. A non-nil value selects exactly one named object. The rest of the code lists objects and prints the building snapshot. Following the guide as written with both B and B2 present leaves both in place. A repeat run reaches the existing-object guards in `docs/detail-notes/5c1-tools/tablelights/harness.luau:6` and `docs/detail-notes/5c1-tools/tablelights/harness-cocktail.luau:6`.

Verified the three branches from source. Small guide correction to require one explicit cleanup per owned fixture, then check the remaining list. Validate nil, B and B2 separately with an unrelated model present. Preserve the conservative default to avoid deleting someone else's work.


### OPS-53 | Medium | Confirmed | Reliability | The logger can print ALL DONE while registration waits forever for the summary

Band-log handoff. `docs/ops/adding-music.md:55–72` tells the operator to stop Play after “ALL DONE” because the summary ends the receiver's wait. `docs/detail-notes/eclipse-cues/tools/log_relay.server.luau:49–57,78–87` returns `(name, seq, ok)` with `ok=false` after exhausted post retries. `docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:378–398,417–419` ignores that boolean in the summary callback, sets `answered=true` for any matching name and prints success even if the 120-second wait times out. The scratch receiver `docs/detail-notes/eclipse-cues/tools/recv.py:33–43,54–55` shuts down only on a written summary. `tools/rs/registersongs/src/main.rs:86–100,122–130` blocks on `.status()` with no independent deadline.

Source replay of a refused final post while the receiver keeps listening gives a negative ACK, a success line, and no possible completion after stopping Play. Earlier positive batches do not release the wait. No network or Studio calls. Small-to-medium protocol change to require a successful final acknowledgement and expose a clear bounded failure or recovery path to both ends. Cover negative ACK, silence, success, and a lost reply after receipt. A timeout must accommodate long legitimate logging sessions and preserve scratch results.


### OPS-54 | Medium | Confirmed | Bug | A stopped player can replace a full band log with a partial one

Logger completion. `docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:255–259,269–285,368–374` records `TimeLength` but also marks any stop after progress as `done`. It reports only lost posts. A player loaded for 180 seconds that stops after 60 with every sent batch acknowledged gives `lost=0`, even though two thirds are missing. Re-logs require a positive loss count (408–414). `tools/rs/registersongs/src/keep.rs:19–36,40–48` accepts the file based on existence and that zero and copies it over the prior log. `tools/rs/trackanalysis/src/analyse.rs:89–96` takes duration from the last sample, so its coverage check cannot detect the missing tail. This violates the complete-log contract in `docs/ops/adding-music.md:66–73`.

Source walkthrough, with no actual playback or data changes. Treat an early stop/reset well short of length as incomplete and keep the old log until a full attempt succeeds. Small-to-medium change in the completion predicate and loss/retry status. Test early stop and reset, a normal end resetting to zero, and low-rate sampling near the final frame. Account for sampling jitter.

### OPS-55 | Medium | Strong evidence | Reliability | A ready player that never advances blocks the entire logger

Logger liveness. `docs/detail-notes/eclipse-cues/tools/log_tracks.client.luau:240–266` bounds readiness, and `awaitAnswers` (312–323) bounds pending posts. Neither covers the intervening `while not groupEnded(group)` at 364–368. A ready player reporting positive length and a persistent position of zero can remain stopped. In `step` (269–285), zero fails the end threshold, the fallback check and `log.reached > 0`. The callback keeps accumulating and posting repeated rows on Heartbeat. This holds the group and every later one and prevents the summary even if all posts are acknowledged.

Evaluated the predicates with a constant position and length 180 from source, without asserting a measured rate of device stalls. Add a bounded no-progress interval, disconnect on expiry and feed that attempt into the incomplete-log path. Small change shared with OPS-54's retry policy. Exercise startup delay, a persistent zero position, steady progress and a mid-run stall without penalizing legitimate slow loads.


**06:14:38 UTC** Checked all 67 emitted numerics files against the manifest (20,734,001 bytes, 43 tracks, no unexpected files or coverage delta). All three declared input digests and freshness suite paths agree. Sampled historical 5c1/5c3/5d tools, reproduced the 5.09 bursts/min fixture aggregate and the assembler's masked missing reads without invoking its redirection. Traced the logger handoff into `registersongs` and `trackanalysis`. Exact duplicate rows are deduplicated in `trackanalysis/src/log.rs`, so I dropped duplicate-post corruption as a finding. Remaining work includes show-control reference utilities, guidance cross-checks and the Rust bundler.

### OPS-56 | Medium | Confirmed | Quality | Three delivery guides still assign the director's push to builders

Operational ownership. `docs/BUILDER.md:308–315` explicitly states “Builders don't push” and assigns the dry-run SHA to the director for landing, consistent with `docs/ops/two-machines.md:15–18`. Yet `docs/ops/briefs.md:52–56` says “The builder commits and pushes”, `docs/ops/subagents.md:52–57` assigns merging into main to that builder, and `docs/ops/merge-and-record.md:13–17,23–32` calls for immediate pushes to main. A newly assigned builder following phase closeout is told to perform a denied action or to attempt a direct main merge outside the landing workflow.

Verified the cross-links and the explicit process precedence in `docs/ops/merge-and-record.md:3–5`. That precedence resolves the authority, so this is a documentation defect, not evidence of a push. Small change to point all three closeout instructions to the owning procedure, with a walkthrough from a completed branch checking one dry run, SHA handoff and one director landing. Preserve owner-directed authorization exceptions.

### OPS-57 | Medium | Confirmed | Quality | A phase reviewer cannot execute the mandatory live snapshot recipe

Review protocol. `.claude/agents/reviewer.md:17–20,31–32` forbids `execute_luau` but requires live snapshot rows and gates. `docs/ops/review.md:3–9,17–23` assigns that reviewer a fresh `require`, snapshot and on-mismatch Studio diff. The only referenced recipe, `docs/ops/gates.md:154–174,224–225`, calls `require(game.ServerStorage.DalbitBuild:Clone().Snapshot)` and invokes its functions inside Studio. The read-only tool list at `.claude/agents/reviewer.md:4` cannot evaluate that code. Codex also inherits the role limits (`docs/ops/codex.md:29–33`).

Walked an ordinary geometry phase review on an authorized idle place from the documented role. The comparison needs fresh rows, yet there is no named handoff to supply them. This invites a blocked review or a reviewer conflating someone else's observations with personal verification. Small procedural correction to assign collection to an authorized role and give the reviewer the exact place, version and rows for comparison. Walk through clean and mismatch scenarios with the reviewer remaining read-only. This does not affect the requested offline audit.


### OPS-58 | Low | Confirmed | Bug | Luau long-string quoting can choose a delimiter that closes across the boundary

Offline bundling. `tools/rs/luaubundle/src/source.rs:26–32,89–98,109–113` checks that the full closing marker is absent, then concatenates it immediately after the text. If a valid source ends with the comment `-- ]=`, the first bracket of the closing marker completes an earlier marker. `tools/rs/luaubundle/src/wrap.rs:17–24` emits an invalid call. The alternative implementation at `tools/rs/whichsuites/src/kitvalues/dump.rs:34–50` begins with level zero so even `return t[1]` with no final newline can end the literal early. `studio/gates/tests/build_mock_test.py:23–28` has the same boundary check as the first variant.

Replayed both generated literal shapes through the offline Luau interpreter's `loadstring` over standard input. The first gave “Expected <eof>, got '='” and the second “Expected <eof>, got ']'”. Both controls with non-overlapping delimiters parsed. The compiler CLI did not accept piped input, so these results are from the interpreter. No current tracked Studio Luau input ended with the first suffix after newline trimming. Small correction to reject overlapping delimiter prefixes as well as full markers, maintaining parity across owners. Test round-trip text including final brackets, equals signs, nested comments and trailing newlines.


**06:17:23 UTC** Compared phase closeout and reviewer authority with `docs/BUILDER.md`, `docs/ops/{briefs,merge-and-record,review,gates}.md`, shared role files and native definitions. All checked Markdown link targets exist. The rewrite map has 3,967 source hashes and 3,961 targets, consistent with documented consolidation. Sampled archive and HUD utilities without running downloaded code or browser tools. Traced `luaubundle` main, source, wrapper, tree and process paths. A delimiter overlap reproduced via the offline interpreter, while `with_args` empty input has no current production caller. Remaining coverage concentrates on Rust test, parity and compatibility helpers.

### OPS-59 | Low | Confirmed | Performance | Each suite completion publishes the same status file twice

Local progress reporting, independent of the network notification path in OPS-33. In `tools/rs/suites/src/timing.rs:145–173` one locked completion calls `inner.status.stage(&stage)` then `inner.status.step(done)`. Each method in `tools/rs/common/src/status/mod.rs:89–112,126–131` obtains time, formats the line, writes the temporary file and renames it. A logged run of N suites therefore issues 2N status replacements just for suite completions, holding the common timing mutex through both. The first exposes the new name with the old counter. A reader can observe that pair via `tools/rs/mstatus/src/gather/jobs.rs:40–43`. `tools/rs/mjob/src/runner/job.rs:149–164` also updates the two fields separately.

Counted source-level operations, without claiming wall-time savings. For 100 logged completions this gives 200 replacements, of which 100 are avoidable. A small combined transition can validate both fields and publish once while retaining the single-field API for other callers. Measure rename counts and elapsed time under a warm cached run, sample status during progress and preserve the existing status parser/format and failure reporting.


### OPS-60 | Low | Confirmed | Quality | The gate's new-file note contradicts an accepted measurement

Ratchet diagnostics. `tools/rs/gate/src/exceptions.rs:7–11` explicitly covers new files. For any authorized exception that applies to a new file, `tools/rs/gate/src/ratchet.rs:82–89` returns `Allowed`. `tools/rs/gate/src/rows.rs:40–60` adds an ACCEPTED note, but only failures enter `debt`. If the rest pass, the same file also receives “strict, every count 0” regardless of the actual raised measurement. `tools/rs/gate/src/run.rs:256–261` prints both. An operator copying the summary could attribute zero measured debt to a file that passed with a recorded allowance.

Verified via branch tracing against the independent new-file and allowance cases in `tools/rs/gate/tests/base.rs`. No gate or exception changes and no bypass proposed. Small reporting-only distinction between a clean new file and one with authorized allowances. A fixture should assert mutually consistent notes, identical measured counts and unchanged exit decisions. Gate ownership and explicit authorization apply.


### OPS-61 | Medium | Confirmed | Bug | The rebuild report drops files changed by a merge resolution

Deployment diff. `tools/rs/README.md:758–763` and `tools/rs/mturn/src/expected.rs:29–46` promise changed files per listed build/context commit. `expected` requests `git log --reverse --name-only` with no merge-diff mode (93–100). The parser at 138–152 accepts a record with zero files, and `render` prints a blank field (155–166). A merge result differing from both parents can carry geometry changes in that field.

Read-only comparison using that log format on each `<merge>^1..<merge>` range showed headers with **zero** file names for `35c817cb9`, `ea4d212b5`, `82ba919aa` and `d9872eb43`. `git diff-tree --cc --name-only -r <merge> -- studio/build studio/context` names `studio/build/Kit.luau` in all four. The SHA remains visible, but its file-level rebuild evidence is incomplete. Small-to-medium correction to define a merge comparison and include those paths while preserving the chronological listing. Cover a two-parent merge with a resolution differing from each parent, and an ordinary merge with no extra resolution.

### OPS-62 | Medium | Strong evidence | Reliability | A single rebuild report can combine different origin/main revisions

Deployment diff. `tools/rs/mturn/src/cli.rs:6,52–60` defaults to a moving `origin/main`. `tools/rs/mturn/src/expected.rs:81–103` resolves the base and served SHAs, yet passes that head name separately to the ancestry probe, log and folder comparison. `tools/rs/mturn/src/rojo.rs:48–74` resolves the name again for each directory type check. The director's auto-pull can update it every 15 seconds (`tools/director/places.sh:109`). An intervening fetch after log collection can advance both served HEAD and origin/main. The listing then omits the new commit and the folder comparison examines the newer pair under the same display label.

Verified separate Git invocations and the existing auto-pull cadence in source. No concurrent fetch was executed. The output should describe one reproducible target. Resolve the target once for all operations and retain its identity alongside the friendly name. Small change with output-format consumers to consider. Test a moving symbolic ref between reads and verify the listing and folder verdict both refer to the same captured SHA.


**06:20:08 UTC** Compared status writer transitions, gate row formatting, cache and batch tests, mjob/msizes/mturn entry points and suite stop paths. Found an existing merge-history counterexample with four blank mturn file listings despite combined diffs naming `studio/build/Kit.luau`. The ancestry guard is present and the mjob and nested suite `.status` files have distinct names. Sampled fixture differences and tested setup links against type definitions. Remaining targeted checks include suite and selector tests, parity and dependency readers, and final ledger validation.

### OPS-63 | Low | Confirmed | Performance | The selector rebuilds its workspace index for each Rust-backed suite

Suite dependency analysis. `tools/rs/whichsuites/src/analyze.rs:115–122` and `tools/rs/whichsuites/src/closures.rs:149–159` build suites separately. `tools/rs/whichsuites/src/suites.rs:65–69` always calls `built_files`. For each matching shell root, `tools/rs/whichsuites/src/crates.rs:45–64,96–134,143–149` lists Rust files, reparses all workspace manifests, then checks every crate to find each file's deepest owner. `tools/rs/whichsuites/src/tree.rs:67–75,87–98` caches raw text only and clones every matching path on each listing.

Counted five current shell roots with both a suite command and a CRATE key (e.g. `studio/club/tests/prepared_freshness.sh:5,12`), 46 member manifests and 2,028 tracked files under tools/rs. One pass over those five with successfully parsed manifests thus reaches 235 manifest parses and 466,440 path-owner comparisons, versus 47 and 93,288 for a shared index. These are source-level counts, not timings or disk reads. Moderate change to cache membership and ownership per immutable tree, retaining the existing conservative fallback when manifests are invalid. Measure selector CPU and allocations for one versus five such suites, and compare selected sets for changed membership, nested crates and missing keys.


### OPS-64 | Medium | Confirmed | Reliability | The parity harnesses can count two interrupted invocations as a match

Verification processes. In `tools/rs/whichsuites/src/parity/mod.rs:63–83,195–205`, `output.status.code()` maps every signal termination to None. `tools/rs/whichsuites/src/parity/compare.rs:9–16,46–54` considers two absent codes with matching streams identical, and `tools/rs/whichsuites/src/bin/which_suites_parity.rs:91–99` returns 0 on all such matches. Likewise `tools/rs/suites/src/parity/replay.rs:51–64,85–95` maps every signal to -1. Two runs terminated by different signals after the same partial output can therefore show SAME, or PASS if suite timing files already exist. Neither run supplied a completed verdict.

Verified the two comparisons by tracing equal stdout/stderr and absent exit codes. No process was signalled. Distinguish signal termination as a harness failure while continuing to compare intentional nonzero exits for error cases. Small correction. Exercise different signals after equal partial output and valid, identical argument-error cases. The harness must still clean up its own worktrees.

### OPS-65 | Medium | Confirmed | Bug | A relative parity scratch directory changes meaning inside the replay worktree

Parity CLI. `tools/rs/suites/src/bin/run_suites_parity.rs:38–44` absolutizes the executable only. `tools/rs/suites/src/parity/replay.rs:51–60,78–88` passes relative log paths to a child after switching its working directory to the temporary checkout, then reads those names from the parent. With scratch `scratch` and short SHA `123456789`, the child sees `scratch/replay-123456789/scratch/replay-123456789-cached.log` relative to the original root, while the reader expects `scratch/replay-123456789-cached.log.times`. A fresh run can fail or a reused directory can supply stale timings. The sibling selector harness similarly builds links relative to the caller in `tools/rs/whichsuites/src/parity/mod.rs:170–185` and attempts to launch them from a changed directory (64–70,195–201). Its default scratch path is normally absolute.

Verified the path composition without creating a worktree. The CLI descriptions in `tools/rs/README.md:845,992–996` permit scratch folders without requiring absolute paths. Small shared convention to resolve caller-relative paths once before switching directories. Compare a relative path, a path with spaces and an absolute path, including a launch from a subdirectory.

### OPS-66 | Medium | Confirmed | Reliability | Suite replay silently discards missing or damaged timing evidence

Cache verification. `tools/rs/suites/src/parity/replay.rs:31–49` skips the first line unchecked, drops rows without exactly seven fields and collapses duplicate names into a map. At 87–120 the runner counts hits and compares keys only in those surviving entries. There is no comparison to the number of suites printed or even a check for matching name sets. If a timing file has only a header after a write failure, this can report “PASS replay” with zero entries despite having run suites. A missing hit row at the first commit evades the documented cold-start assertion (`tools/rs/README.md:992–997`). The writer can actually encounter this condition because `tools/rs/suites/src/timing.rs:165–170` only warns on write failure, and replay drops stderr.

Verified an equal-output, equal-exit case with a header-only timing file by following the empty iterator and empty problems vector. Distinct from signal termination, this affects ordinary completed runs. Small-to-medium correction to validate header, rows, uniqueness and completeness against the actual suite inventory before comparisons. Cover truncated, duplicate and missing rows with an intentionally empty valid selection distinguished explicitly.


**06:22:49 UTC** Finished the coverage ledger for 551 paths. Only two empty `.gitkeep` placeholders have M. Sampled selectors and parity cases, then traced `run_suites_parity` and `which_suites_parity` through output comparison and working-directory changes. Rechecked high-severity landing, lint, Docker and progress-publisher paths. Confirmed a spaced container target splits into separate zsh words in memory. Both Docker and WSL explicitly provide `/private/tmp`, so that portability lead is closed. Remaining work is independent cross-checking and report consistency.

### OPS-67 | Low | Strong evidence | Reliability | An interrupted flush can skip a lower sequence when the clock crosses midnight backwards

Journal recovery. `tools/rs/mcheck/src/call.rs:73–75` samples `event::now` (`tools/rs/mcheck/src/event.rs:46–49`, UTC wall time) under the sequence lock. Sequence is monotonic, dates need not be. `tools/rs/mcheck/src/flush/copy.rs:135–173` regroups sequenced lines into a date-sorted map before writing. If sequence 21 has date Dec 26, then a clock correction puts 22 on Dec 25, the earlier-date file is written first. Interrupt after that write. On retry, `flushed_seq` at 90–107 takes the maximum 22 over all dates, so the filter at 146 rejects 21 permanently. The journal and writer identity have remained intact in this example.

Source trace against the recovery guarantee in `docs/prompts/63-status-dashboard.md:60–63` and the same-date interruption fixture at `tools/rs/mcheck/tests/flush.rs:239–259`. No interruption simulated on disk. Preserve sequence order across date boundaries when publishing or establish a contiguous durable position. Moderate complexity with partial-line repair and replay idempotence. Extend that fixture with a date regression and an interruption between writes, checking both events exactly once.


### OPS-68 | Medium | Strong evidence | Reliability | The gate's timeout waits without a bound for inherited output pipes

Gate process control. `tools/rs/gate/src/proc.rs:50–79,103–123` reads both pipes on threads using `read_to_end` and sets a deadline for receiving their buffers. At timeout it kills and waits for the direct child only, then unconditionally joins both readers. A helper process that has inherited a pipe and outlives its parent holds that join open. For example, the 600-second base-worktree guard at `tools/rs/gate/src/run.rs:51–52,357–374` can wait past its own timeout if a Git subprocess has retained its output descriptor. This is distinct from OPS-10's suite path where both pipes close early.

A focused in-memory `os.pipe` check showed that closing the original write descriptor did not make the reader ready while a duplicate remained open. EOF arrived only after closing the duplicate. I did not run or interrupt the gate. Moderate correction to bound reader shutdown and contain descendants belonging to the invoked tool. Verify with a helper retaining stdout past its parent's termination, with separate normal completion and truncated-output cases. Avoid affecting unrelated processes or accepting incomplete measurements.

### OPS-69 | Low | Confirmed | Quality | Three copies of the message formatter have separate parity obligations

Rust reporting. `tools/rs/common/src/template.rs:7–28`, `tools/rs/suites/src/template.rs:9–30` and `tools/rs/gate/src/lib.rs:211–230` each implement the same one-pass `fill` contract, including unknown and unclosed fields. A direct source comparison found identical function bodies in common and suites. The gate duplicate uses separate delimiter arithmetic. These serve lock messages, suite summaries and analyzer diagnostics (`tools/rs/common/src/machine_lock/pool.rs:167–176`, `tools/rs/suites/src/summary.rs:25–37`, `tools/rs/gate/src/analyze/mod.rs:200`). A correction to literal-brace handling or nonrecursive substitution requires three edits and separate parity verification. The latter two crates already depend on common.

No output divergence demonstrated. The concrete burden is duplicated behavior and tests, with diagnostic compatibility required. Small consolidation behind the shared implementation when authorized, or one common contract fixture for all three. Exercise embedded field names in replacement values, unmatched delimiters and empty values. Keep emitted messages byte-stable, and preserve the protected gate's ownership.


## Ownership, evidence and limits

- The director controls served checkouts and final landing. `tools/land.sh`, `tools/director/places.sh`, `mturn`, and `msizes` share the assumptions about commit identity, directories and Studio roots. Git refs and the SHA landing lock span worktrees. Neither source parity nor the probes in this review establish a live place's contents.
- Tool owners maintain the gate, suite selector and cached runner. Gate policy, accepted changes and exceptions stay with the user. Cache identity spans worktrees, while candidate inputs and Cargo outputs require checkout isolation. The machine pool, child process groups and completion/status files couple fallback and cancellation behavior across tools.
- The journal writer owns sequence allocation and append. The flush process owns the progress checkout and its delivery. Dashboard replay, live notifications and the speed fold consume that data, with different recovery behavior. The TestPlace2 band logger, its local receiver and the Rust registration tool form a separate acknowledgement chain. I reviewed transport and metadata only.
- Historical diagnostics and retired generators have a smaller impact than active delivery tools. Coverage ratings reflect the depth of the particular path reviewed. A sampled file may have only a selected function, assertion, fixture delta or contract examined. D is a traced path or contract, not exhaustive line coverage. The two M entries are zero-byte directory placeholders.
- Checks were offline and read-only, apart from this report. No Studio, Rojo, browser automation, network service, real Git landing or push, container start, package installation, source changes or gate/cache writes. I did not execute the archive's downloaded code, Rust builds or tests, live shell harnesses, or tests that would create files. Mechanical and narrowly scoped Python and Luau results are recorded above. All concurrency schedules are source traces unless a specific measurement is named. Existing scripts were never used to mutate a test place or host configuration.


**06:25:37 UTC** Rechecked the nested slot budget, gate reader lifetime, progress retry watermark and activation paths. The retained-pipe experiment confirmed EOF depends on every writer closing. Expanded abbreviated citations to repository-relative paths in place, leaving all claims and earlier entries intact. Verified 302 file-line references against actual file lengths, all 69 sequential headings and all 551 ledger paths against inventory. Final pass is checking the distribution of severity and confidence, cross-checking the scope boundary and reading back the saved report.

### OPS-70 | Medium | Confirmed | Reliability | A moved test checkout can still serve uncommitted scripts from the previous run

Place movement. `tools/director/places.sh:147–154,157–160` checks `git status --porcelain --untracked-files=no`, detaches at the target SHA and generates the disk side of the Source comparison from that same directory. A leftover untracked diagnostic script under `studio/services/ServerScriptService` can survive a move if neither commit tracks its name. The mapping at `default.project.json:7–13,45–48` includes that directory. `.claude/skills/moonlight-director/SKILL.md:57–58` explicitly states untracked files are served. Thus both the move's SHA check and a Studio-to-disk comparison can agree on a checkout whose behavior differs from the committed candidate.

Confirmed the flag behavior read-only with this untracked report itself, invisible with `--untracked-files=no` and visible with `--untracked-files=all`. The mapped-script case is a source walkthrough, not evidence of a current extra live script. Check unexpected untracked files in served source roots before moving. Preserve the intentionally untracked project in `docs/ops/rojo.md:333`, ignored test inputs and local work. Moderate scope. Test an extra mapped script versus a legitimate test project and out-of-scope captures. Never remove unrelated files as part of that check.


## Audit summary

The final findings cover 70 distinct cases. The seven high-severity cases concern possible loss of a local branch (OPS-01), false formatting results reused from cache (OPS-15), progress delivery to an unrelated repository or with unrelated files (OPS-29 and OPS-30), undispatched events after a clone (OPS-31), profile truncation during WSL setup (OPS-42) and container checks in the wrong checkout (OPS-43). These are code paths and documented failure scenarios. I did not observe a production incident or trigger a destructive action.

| Category | High | Medium | Low | Total |
| --- | ---: | ---: | ---: | ---: |
| Bug | 4 | 12 | 3 | 19 |
| Reliability | 3 | 22 | 1 | 26 |
| Performance | 0 | 5 | 8 | 13 |
| Quality | 0 | 3 | 9 | 12 |
| Total | 7 | 42 | 21 | 70 |

61 confirmed and 9 with strong evidence. No critical findings or unverified hypotheses included. Confidence describes the branch or evidence shown, with runtime limitations given separately. The earlier 69-heading checkpoint preceded OPS-70. The saved report now has 306 path-and-line citations checked against this checkout.

The ledger matches all 551 ops paths exactly once. There are 193 D, 356 S and 2 M. The D traces include the principal deployment, job, cache, gate, dashboard and container failure paths. S coverage leaves residual gaps in individual Rust helper branches, generated data, archive parity, manuals and hardware-dependent behavior. The type declaration file was sampled and checked against its documented purpose, without verifying every declaration. Two automatic context compactions are noted above. The largest interval between recorded investigation updates was 198 seconds.


**06:27:10 UTC** Final readback matched every assigned working-tree file or symlink to its tracked Git blob at `4437a1708`. Found zero mismatches and no tracked diff. The 306 line references span 168 inventory paths and 22 supporting dependency paths, with no finding citing a mechanical-only placeholder. Every high-severity finding includes a deeply traced primary file. Confirmed that this report remains untracked.

End 2026-12-26 06:27:26 UTC. Elapsed 2701 seconds. Offline audit complete on the original main revision.
