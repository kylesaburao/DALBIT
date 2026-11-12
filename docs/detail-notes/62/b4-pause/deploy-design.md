# The Seoul deploy driver (b4 for b6, read-only design). Citations: Seoul and Build5o modules at 346ae3d7c (b6-64-d1a); docs, Kit, locks.luau at origin/main.
## 1. Today's path (build.md 117-204, 263-293; moonlight-writer.md 16-54), with whether each step yields
- **Fresh tree:** clone DalbitBuild and DalbitContext into an unparented Folder in `_G` (build.md 162-167; `Build5o.fresh` Build5o:156). Instant. `Build5o.kit()` (:166) names the kit in use.
- **Expected list:** offline (`seoul_plan_diff.py --chunks` plus constructor and Kit commits, build.md 119-131). b6's `expected-<Section>.json` replaces it.
- **Sibling build:** `SeoulBuild.deps()` (SeoulBuild:92), then `deps.sections[mod].build(kit, plan, deps.kit)`, which is `SeoulParts.locked` (SeoulParts:246). It yields: `SeoulRows.build` (SeoulRows:407) every `Root.chunk` writes, `lockAll` (SeoulParts:232) every cap. Towers is about 85k parts.
- **Plan:** `SeoulGraft.plan` (SeoulGraft:241) = `SeoulFingerprint.take` x2 (SeoulFingerprint:632, yields every YIELD_EVERY :556) + `compare` (:858, no yield) + `SeoulRewire.plan`. Also `Build5o.counts(kit)` (Build5o:100, yields via `walk` :88, returns a string) and the trial diff `Snapshot.diff(live, kit, false)` (Snapshot:264, no yield).
- **Route (build.md step 4):** refused or a whole-section unit goes to the whole swap; tags or Locked only goes to the patch.
- **Apply:** `SeoulGraft.apply` (SeoulGraft:393): preflight (:338), one write plus `task.wait` per move (:287-293), rewire, re-take and compare, then the stamp via `sectionStamp` (:368) only if equal. Brief 60 Towers: 347 moves in about 10 s, one apply, polled by hand (60-towers/turn-log.md "e").
- **Patch:** `SeoulPatch.plan` (SeoulPatch:183), then `apply(live, kit, deps, expectedCounts)` (:255). Pairing and `Snapshot.rows` don't yield; writes yield every 2000 (:70). Then `SeoulGraft.plan` must list no unit, and its apply stamps (build.md 280-282).
- **Whole swap:** `SeoulBuild.build` (SeoulBuild:117; `buildWith` :64 yields per section, :82) or `Build5o.spawn`/`status` (Build5o:201/215), then `SeoulBuild.swap` (:132) via SwapMover, about 2.8 s in and 1 s out (build.md 289).
- **Gates:** the pasted `locks.luau` with `_G.gateRoots = {section}` (no yield, :12-63); `Build5o.counts(section)` against the kit's counts; nothing stray; console (moonlight-writer.md 48-52).
- **Turn-log line:** the fields in 60-towers/writer-brief.md:166.
- **The gap:** build and apply outlast one MCP call. The driver runs every stage in one spawned thread (precedent `Build5o.spawn`, Build5o:201-213), and each `execute_luau` call only starts the job or reads it.
## 2. API: `SeoulDeploy` (runtime) over `SeoulDeployPlan` (pure)
- **Call plan** (b6's JSON, pasted as a Luau table): `{ turn, sections = { { section, route = "graft"|"patch"|"swap", changed = {id}, added = {id}, removed = {id} } } }`. `SeoulDeployPlan.validate(plan) -> {string}` refuses an unknown section (`SeoulNames.Models`), a repeated section, and "swap" mixed with any other route (a swap moves the whole root, so it is one root step).
- **`SeoulDeploy.start(plan) -> string`:** validates, refuses while a job runs or is paused, records Workspace's children (for the stray check), spawns the job, returns a status line.
- **`SeoulDeploy.resume() -> string`:** runs on a new fresh tree (picks up a fix Rojo synced). Paused at or before Apply: re-enters at Build with a new kit and a new plan (an apply consumes kit units, build.md 192). Paused after Apply: re-enters at the paused gate, using the kit counts kept in the job. Applied sections are not touched again.
- **Entry calls (pasted):** `start` and `resume` each make the tree, as `Build5o.fresh` does (Build5o:156): `local t = Instance.new("Folder"); game.ServerStorage.DalbitBuild:Clone().Parent = t; game.ServerStorage.DalbitContext:Clone().Parent = t; _G.SeoulDeployTree = t; return require(t.DalbitContext.SeoulDeploy).start(<plan>)` (or `.resume()`). `require` caches per instance (Build5o:3-11), so the driver reaches b6's modules by relative require from its own instance, which is the new tree's. The verdict call is `return require(_G.SeoulDeployTree.DalbitContext.SeoulDeploy).verdict()`, and it reads only `_G.SeoulDeployJob`.
- **`SeoulDeploy.verdict() -> Verdict`:** `{ ok, section, stage, blocking: {string}, line }`. Running: ok false, blocking empty, stage the current one. Paused: ok false, blocking not empty. Finished: ok true, stage Done. `line` is the turn-log text so far, one line per finished or paused section.
- **Stages** (a constant table in SeoulDeployPlan): Tree, Build, Plan, Expected, Apply | Patch | Swap, Locks, Counts, Stray, Console, Done.
- **State:** `_G.SeoulDeployJob` = { plan, tree, cursor {index, stage}, per-section results, lines, verdict }. `_G` persists in Edit (studio-mcp.md:78); module state wouldn't survive a resume, which requires from a new tree. Each stage runs in `pcall`, so an error becomes a blocking line instead of losing the verdict. A Studio restart clears `_G`. The user saves first (place.md 93-107), then the writer `start`s the remaining sections from the turn log. Stamps aren't used as done-markers: a constructor-only or Kit-only turn keeps the version (build.md 126-127).
- **Yielding:** the driver's own walks (lock tally, counts, stray, unit-to-element mapping) yield every `SeoulPlan.Root.chunk` instances. `Kit.chunk` (Kit.luau:5658) is a flush helper, not a cap. `compare` and the Patch pairing still run unyielded inside the thread (Q12).
- **Line:** `<turn> DalbitSeoul.<S>, <route>, stamp <attr> <old> -> <new>. Live <n>, kit <n>, after <place BaseParts>. Plan <u> units (<c> changed, <l> onlyLive, <k> onlyKit; out <n>, in <n>), refused <..>, gaps <..>; expected <k>: unexpected <..>, absent <..>; locks <PASS|FAIL counts>; counts <equal|differ>; stray <..>; console <..>; backup <name>.`
## 3. Blocking checks (each from an existing rule; no new thresholds)
- **Tree:** `Build5o.kit()` must read "fresh clone" (Build5o:164-169). Whether Rojo matches main stays the writer's precheck (moonlight-writer.md 16-18).
- **Build:** a constructor error (moonlight-writer.md:43, "a script error"), or unanchored parts in the kit (build.md:137). `Kit.structural` already errors on an unanchored part (Kit.luau:5608).
- **Plan:** on a "graft" entry, `plan.refused` not empty blocks and names the whole swap (build.md step 4; `classRefusal` SeoulGraft:179). So does `plan.gapUnits` not empty (build.md:136).
- **Expected:** map each unit via `plan.units[i].old`/`.new` to the nearest ancestor-or-self Model carrying an element id (Q1). Never split `plan.paths`: the SeoulFingerprint header says paths are "for reading, never split", shared by twins. changed -> changed, onlyLive -> removed, onlyKit -> added. A unit outside the expected sets blocks (build.md:136; moonlight-writer.md 41-44). Expected but absent is reported, not blocking (a re-plan after a partial apply lists fewer units). The verdict prints the units' paths.
- **Apply:** `result.refused` not empty, `failed` set, or `equal` false (build.md:132-133; SeoulGraft:393-434). Never revert (moonlight-writer.md:45).
- **Patch:** `SeoulPatch.apply` errors with a Refusal (SeoulPatch:72-77), or the follow-up `SeoulGraft.plan` lists a unit (build.md:281-282).
- **Locks:** locks.luau:28-63's rule: every structural part Locked and Anchored, no non-structural part Locked, structural > 0. A section whose kit shows `structural 0` reads "no structural parts", as its build does (build.md 146-147). locks.luau is a pasted script, not Rojo-mapped, so the driver can't require it (Q10).
- **Counts:** the kit's counts are taken before apply (build.md:137, "keep the kit's counts for step 6"), since a graft consumes the kit and a swap makes it live. The after-apply counts must equal them: parts, lights, structural, locked, unanchored 0 (build.md 146-149). Needs a typed tally, since `Build5o.counts` returns a string (Q9).
- **Stray:** a Workspace child absent at `start`, or a `DalbitSeoul` count other than 1 (moonlight-writer.md:49,51; review.md:24; SeoulBuild:136).
- **Console:** an error logged during the job (moonlight-writer.md:43). Reading it through `LogService.MessageOut` at `execute_luau`'s capability is unproven: the implementer tests it in the test place. Fallback: the writer's one `get_console_output` after the verdict.
- **Left out:** the trial diff `Snapshot.diff` (build.md step 3); the spec's step list omits it. The part cap (rules.md:262) is reported only (Q7). Backups are always kept (moonlight-writer.md:54).
## 4. The first-deploy whole swap against graft and patch
- **Graft and patch:** per section, a kit Folder named for the section, then plan, apply and stamp. The backup is `SeoulGraft_<turn>_<section>`. A resume after a partial apply hits preflight's label refusal (SeoulGraft:340-343) (Q8).
- **Swap (one root step):** `SeoulBuild.build` builds all six sections into an unparented Folder. Before the swap: no unanchored part in any section's kit, and `SeoulBuild.swap`'s asserts (no second root, no `ServerStorage.DalbitSeoul_PreSeoul`, SeoulBuild:134-143) are read first, so they block instead of erroring. Then `SeoulBuild.swap(root)`, then locks, counts, stray and console on each of the six sections. The new root carries `BuildVersion` and all six stamps (SeoulBuild:68-70).
- **No per-element comparison on the swap:** `classRefusal` makes each section one class-changed unit, and SeoulFingerprint never enters a pair whose own lines differ. So nothing checks that the five Python sections are unchanged (Q4).
- **Swap resume:** a swap can't run twice (the backup assert). Within a session, the job's cursor records whether the Swap stage completed, and resume then reruns only the gates. After a restart, the writer decides from the turn log, as for sections. `BuildVersion` is no done-marker (build.md 126-127).
## 5. Files the implementer owns (SeoulBuild, SeoulGraft, SeoulRows and SeoulPatch stay b6's; the driver only calls them)
- `studio/context/SeoulDeployPlan.luau` (pure, `--!strict`): types, `validate`, stages, the unit-to-id mapping and expected compare, lock/count/stray verdicts from tallies, the line format.
- `studio/context/SeoulDeploy.luau`: the job, `start`/`resume`/`verdict`, the walks. Tests: `studio/context/tests/seoul_deploy_plan.luau` (offline luau), plus a graft and a swap run on `seoul_mock`, as `tests/seoul_folders.luau` does.
- The README mirror's Seoul "Build" passage (Workspace.README.lua 7160-7176). The build.md recipe and the moonlight-writer.md pointer go to the director.
- New files enter the code-quality gate at 0. `studio/context` merges only at its MOONLIGHT turn (CLAUDE.md; rules.md "When studio/build merges"), after a test-place run (b5-rust-seoul.md at 5613b881c).
## 6. Open questions
- **b6, Q1:** Elements rows `{id, hash, page, first, last}` (seoul-core assemble/mod.rs 16-22) carry no instance link, and nested models keep their row name (SeoulRows header). Will each element's Models row carry an `ElementId` attr (SeoulRows sets row attrs), and does every element declare a Model holding all its parts? The answer also decides whether a pre-swap check can work: `Snapshot.elements` (Snapshot:227) finds Models by name, so it can prove every Elements id is built only once an id leads to a Model.
- **b6, Q2:** Which id text: `towers.<Tower>...` (your message) or seoul-core's `seoul.<section>.<kind>.<key>` (element.rs 22-41)? The turn label isn't in the JSON either.
- **b6, Q3:** The patch route needs SeoulPatch's expected counts `{tags, lockedOn, lockedOff, lockAttributes}` (SeoulPatch:14-16). Add a `patch` field?
- **b6, Q4:** On the swap, what proves the five Python sections unchanged: `Snapshot.diff` rows (no tags or Locked), or a fingerprint option that skips the root line (your module)?
- **b6, Q5:** When a tower container's own line changes, it moves whole. Does the generator then list `towers.<Tower>`?
- **b6, Q6:** Your area file's call 3 says "except the lights and the planting", but D1a's `SeoulParts.locked` locks everything. Which rule do the locks hold?
- **Director, Q7:** rules.md:262's "about 500,000" doesn't name DalbitSeoul. Block or report?
- **Director, Q8:** May a resumed section's backup label take an attempt suffix (`<turn>_<section>_<n>`)?
- **Director, Q9:** May Build5o gain a typed tally that `counts` formats (D1a touches Build5o)?
- **Director, Q10:** The lock rule's one owner: a Rojo-mapped pure module that both locks.luau and the driver require?
- **Director, Q11:** Do console warnings block? SeoulBuild warns on a skipped section (:76-78).
- **Director, Q12:** Is the unyielded compare and diff over about 85k parts in the thread acceptable, as brief 60 ran them? Which test place does the driver run in?

## 7. Director's answers (2026-11-11)
- Q7: the whole-place part cap blocks; per-section counts are reported. Q8: backup label `<turn>_<section>_<n>` on resume.
- Q9: Build5o gains a typed tally that `counts` formats, coordinated with b6. Q10: one Rojo-mapped pure lock module that
  locks.luau and the driver both require. Q11: console errors block, warnings report. Q12: the compare runs unyielded in
  the spawned thread. Trial place: TestPlace2 (port 34873, checkout k-bbq-roblox-testplace2, MCP studio id
  2fc86d02-37f6-40ed-bcbb-be943d4a08f6); the director moves the serve to a named branch after the folder check.
  Never change HttpEnabled or load code over HTTP. The driver is off b6's first-turn path (that turn uses today's SeoulBuild).

## 8. b6's answers (2026-11-11)
- Q1: every element has exactly one Model holding all its parts (elements nest under the tower's container Model); each
  element Model carries a string attribute `ElementId` (R1 writes it).
- Q2: ids are the Elements table's own text, seoul-core's `seoul.<section>.<node_kind>.<id text>` (`ElementId::rows_id`);
  the attribute and the expected JSON use it. The JSON gains `label` (the turn label).
- Q3: route "patch" carries `patch = {tags, lockedOn, lockedOff, lockAttributes}`; the first Towers deploy is a swap.
- Q4: on a swap, `Snapshot.diff` rows per section: the five Python sections' rows unchanged.
- Q5: the container element is listed when its own line changes. Q6: everything under DalbitSeoul is locked (item 22).
