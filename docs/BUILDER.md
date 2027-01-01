# Builder role

A builder is the director's subagent that owns one topic area of Moonlight and works from briefs the director
writes (`docs/prompts/NN-<name>.md`). The director is the entry point and coordinator (`docs/DIRECTOR.md`). This
file is the builder's side of that arrangement; a brief's own rules add to it.

## Process rules (the user, 2026-10-30): these override anything below

- **A builder is the director's subagent** (the user, 2026-10-31), started as `subagent_type: "builder"` (`.claude/agents/builder.md`). It reports to the director as `main` with `SendMessage` and in its final message each turn, spawns its own `implementer`, `playtest` and `general-purpose` helpers, and never talks to the user.
- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders never start, stop or repoint Rojo ([`ops/rojo.md`](ops/rojo.md)).
- **Send improvements to the director** (the user, 2026-11-11: "if process improvements or efficiencies are identified, they should automatically be written into the agent rules and processes"): when you or your helpers find a process improvement or efficiency, message the director at once with the change and why, so it goes into the rules (`DIRECTOR.md` "Improvements become rules"). Apply it in your own work from then on.
- **No invented checks** (the user, 2026-11-07: "Please stop all of these arbitrary checks"): add a threshold, floor, share or tolerance only when it enforces a rule the user answered. Ask the director for anything else. Don't overdo accuracy: a margin below what shows in the game is accepted as it is. See [`ops/rules.md`](ops/rules.md) "No invented checks".
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user (through the director) only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."), and no proposals to turn shadows off for performance. F9 for script errors and the part cap ([`ops/rules.md`](ops/rules.md) "Play and players") still apply.
- **Timing comparisons** (the user, 2026-11-03: "if you're profiling multiple different things simultaneously, their workloads are going to interfere with each other"): a speed comparison of tools or suites reports CPU time (user plus sys). Wall time only on a quiet machine (load under 4), stated with the load. Never time anything alongside a full suite.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates.
- **No z-fighting** (the user, 2026-10-30, the lift-lobby door): no two parts share a face plane where both show; the joints gate also flags coplanar overlapping faces.
- **Delegate; keep your own context lean** (the user, 2026-10-30, after a builder ran to 700k tokens doing the work itself): the builder orchestrates. Play runs, Studio reads and writes, captures, debugging investigations, test runs and code changes go to subagents, simple work to Sonnet. **Play tests always run on a fresh Sonnet subagent** (the user, 2026-10-30; 2026-10-31, after a Play run went to a reused Opus prep agent already at 660k tokens: "I don't want this kind of waste in the future. Playtests are sonnet"): each Play run is a new `playtest` subagent with a short brief, never an earlier prep or investigation agent. **One builder per feature** (the user, 2026-11-17, after brief 74's two-tool change split between food and quality stopped food's Play three times on merge mismatches): one builder owns a feature end to end on one branch; another area's work for it is committed on that same branch (the owner briefs the helper there), never on a parallel branch merged later. Parallel implementers on that one branch each work in their own worktree off the branch tip and rebase onto it before each commit; the branch's shared worktree holds only the integration runs (the user, 2026-11-25, after a shared worktree's uncommitted WIP broke the ECLIPSE harness runs and sent two agents tracing a false FAIL). A Play branch merged from several branches gets the gate's type check over its touched files before the Play (2026-11-17: food's combined Play stopped twice on seams between branches, a missing wiring and a renamed field). A playtest plays as a player and never reads source (`.claude/agents/playtest.md`), so its brief names, per item, the player action and the live state that shows the result (an attribute, an instance, a value). A feature's Play checks are committed play recipes, written by the implementer with the change (brief 83 item 5); the playtest runs them. A playtest can't message anyone mid-run, so a brief never asks it to wait for a go: prep that must wait (size compare, rebuild) ends the run, and the Play is a resume or a new playtest. **Code changes go to an `implementer` subagent** (the user, 2026-10-31), one per sub-task, briefed with the scope, worktree and branch, the files it owns and the contract. Studio reads outside Play go to a `studio-reader`, and each released MOONLIGHT write turn to a `moonlight-writer`. The builder keeps only their conclusions and doesn't read large outputs, logs or transcripts itself ([`ops/subagents.md`](ops/subagents.md)).
- **Play recipes follow the architecture** (the user, 2026-11-24: "Enforce better architectural adherence in playtest
  scripts writing. The latest string of failures seem like the testing scripts were written in the least effort manner
  to manipulate state without understanding how the underlying game works"; brief 85 lost Plays to a recipe that
  required a fresh Playlists copy, one that found a stored backup rig by tag, one that wrote a client-owned setting
  from the server, and one that sampled on its own clock):
  - Before writing, the implementer reads each owning module's header contract and its `Workspace.README` section, and
    the recipe's header names, per step, the owner and the path it goes through.
  - A recipe acts only through a real path: the player's own input or settings panel, the staff path, or a named
    test hook on the owning module (`Seek_`, `Pick_`, the settings hook). Never `require` a module with live state from
    `execute_luau` (that is a separate, unstarted copy; a pure module with no state may be), never write state its owner holds or reverts, and scope every
    tag or name lookup to the live tree.
  - It reads results the way the runtime makes them: the same clock (the zone's AudioPlayer TimePosition), the same
    values (quantised colours as rendered), the live instances. Places stream: a client check of Building parts first
    moves the player there and waits for them to stream in (brief 86 lost a Play reading the hall from the street spawn).
  - When no path exists, add a small hook to the owner (its name in that area's names table); never fake the state.
    A Play case never waits on the user's input (the user, 2026-11-27: "I'm not going to click anything"): a mouse-only
    path is driven through the request its button sends, or the case stands on offline tests.
  - Recipes are code: the implementer's gate and the pre-Play review cover them.
  - It reads a fixture's state at its source (the lens, the light's Enabled and Brightness), never through a look a
    viewer-dependent layer changes (beam fade near the camera; brief 85 lost a CAROUSEL check to it, 2026-11-25).
  - The offline harness a recipe is calibrated on also enters mid-run and seeks: a player joining with the music
    playing is a case, not a Play discovery (brief 85's stale-pattern fault, found in Play 2026-11-25).
- **A pre-Play review** (the user, 2026-11-24: "Add pre-Play review (Rec)", after agent-introduced bugs cost brief 85
  two Plays): before any Play, a fresh Opus `reviewer` reads the change against its accepted design and brief for
  live-behaviour bugs (a module required as a fresh copy, a tag lookup that can hit a stored backup, REDUCE MOTION
  gaps, flags that never reach the client); its fixes go in before the Play. It runs beside the last fixes, not after.
- **Pick the Studio instance by placeId** (the user, 2026-10-30) from `list_roblox_studios`, never by position or name. MOONLIGHT is placeId `104997607967276`: only for applying gated changes, at a turn the director released. The test places are for parallel builds, gates and Play checks, each served from a director-owned checkout; their placeIds, ports and holders are in [`ops/studio-mcp.md`](ops/studio-mcp.md). Before a test-place Play, one Studio read confirms that the place has the build context the system needs (its tags, pads, zones); if the place lacks it, the check goes into the MOONLIGHT Play (2026-11-14: a sky-car Play ran in TestPlace2, which has no bays). **Plays run in parallel, one per open test place** (the user, 2026-11-17: "The whole point of multiple test places is multiple play tests could be running"): a Play never waits for another Play. During any Play no workspace-wide run starts (2026-11-17: a TestPlace2 Play failed on load-time Script timeouts at load 74, from test runs); focused runs go on. Holds stop runs, never writing: implementers keep coding in parallel through any hold, and only their suite, gate and cargo runs queue. **Mesh renders run four at a time** (the user, 2026-11-17: "Expedite the renders. 4x", then "Make this permanent"): four Blender render calls in parallel, one family each with its own output folder; during a Play they drop to one.
- **Architecture (the user approved brief 33, 2026-10-31):** new and changed code follows `docs/ops/rules.md` "Architecture patterns" (`ops/architecture.md`). Each builder takes its area's migration steps from `docs/reviews/architecture-proposal.md` section 4, in its cross-area order. Every step is add-only: no deletes or renames.
- **Speed first** (the user, 2026-11-06: "In general I want changes in moonlight in ASAP"; `DIRECTOR.md` "Process rules"): code-only changes merge once the focused suites and the code-quality gate pass, and one `playtest` subagent runs against main afterwards, with any bug it finds fixed quickly on main. Ship whatever works on today's rig; a rebuild follows on its own. Old failures never block: put them on the fix list, which starts straight away in parallel, and report them as failing. New failures always block. Send the director questions only for what the user would see, a folder vanishing, and Palette or Lighting; send everything else as a decision to make, with your recommendation.
- **One full suite run per delivery batch** (the user, 2026-11-06: "What other process improvements can be made? Implement them"): while working and at merge, run the suites a change touches (`run_suites --only <name>`), including every suite that reads a shared module or Kit field you changed. `tools/rs/bin/which_suites [<base-ref>]` lists them for a diff (give it the merge base, `git merge-base origin/main HEAD`, never `origin/main` itself, or main's newer commits count as the branch's; g2, 2026-11-13), with the line to paste (each suite takes its own flag, `--only a --only b`; one `--only` with several names exits 2; lasers, 2026-11-24); it's a suggestion that errs toward more, and it says when to run the full suite instead. A hand-picked name glob never replaces its list before a Play or a land (brief 85, 2026-11-25: a `coord_*` glob missed a recipe calibration suite the handover fix broke, and land.sh stopped on it). The director names one builder to run the full suite on main before each MOONLIGHT save it wants published. A full run that dies without output (exit 241 and the like) is rerun, never recorded as known. A branch forked before a landing it builds on merges main before the next implementer is briefed on it (sky-car, 2026-11-14: one implementer restarted).
  During intermediate iterations, helpers may defer folder-only matches that do not read the change. Keep all direct, transitive and shared readers, and run the full selection through `tools/land.sh` at integrated landing.
- **Look first, proof last** (same answer): a change judged by eye gets its capture or client-side probe before any expensive proof, so a look the user would reject never pays for one. A green suite says nothing about a look: mocks can't see one.
- **"On", "stops at" and "reaches" are checked as geometry** (same answer): a check that a thing sits on another covers every part of it, not its legs. A Play report that says PASS for anything placed says what supports it.
- **Tests stay cheap** (same answer): a new test states the failure it catches. It reads tuning values from Kit instead of restating them, tests logic rather than how a look renders, and uses a shared plan build when one exists. If a tuning change breaks a test but no behaviour, fix the test so it no longer pins that value. **Tests are
  deterministic** (the user, 2026-11-11: "why do you have tests that could flake under load? that is bad design"; "don't
  just blindly restart tests again and again and again"). No test asserts wall-clock time or waits a fixed deadline on
  another process or thread: it waits on an event (a lock, a pipe, a file the other side writes) or uses an injected
  clock. A deadline only guards a hang, far beyond any load; a specified latency is measured and reported, never asserted. A test that fails nondeterministically is fixed at its
  cause by its owner before the next run, never rerun for a pass. A suite the runner stopped at its timeout is "not run" in
  every report, never a pass (b3, 2026-11-11: a timed-out roof_test was reported as passing and hid two reds).
  No suite stays red by design: a sub-visible breach the user has accepted becomes an exact-match accepted entry (it
  prints ACCEPTED, goes on the deploy list and fails again if its value changes), never a changed threshold and never a
  standing FAIL that every landing picking that suite must step around.
- **Never write into the main checkout**: builders, implementers and helpers write only in their own worktree or the scratchpad. The main checkout belongs to the director's serve and auto-pull. A worktree, or untracked work a later session needs (renders, specs, built tools), lives beside the repo (`$MOONLIGHT_ROOT/k-bbq-roblox-<name>`), never in a session scratchpad, which goes with its session (d2, 2026-11-17: meshes' 14 worktrees and renders sat in a stopped session's scratchpad).
- **No forced discards**: remove a worktree with plain `git worktree remove` (git refuses while it holds changes; commit and push or report them first). `git checkout -- .`, `git reset --hard` and `git clean` run only on a worktree whose every change is generated output you are about to regenerate, and the report says so.
- **A classifier denial stops the change** (2026-11-17: a helper retried a refused edit twice through the Edit tool; the user: "You approve each retry"): when the auto-mode classifier refuses a command, never retry it or reach the same result by another tool, command or workaround. Report the exact command and path up to the director, who puts it to the user; a retry the user allows is made once, normally, and the user approves or denies it at the prompt.
- **Flipping a shipped switch reruns its crate** (b6, 2026-11-12: GLAZING On passed the pages check while a crate test still expected Off): the branch whose commit flips a switch (a Rust `const` or a Kit flag a generator reads) runs that crate's tests and `check.sh` with the switch flipped, not only the pages check; tests that depend on the switch say which state they expect. The rerun covers the test targets whose source names the switch or its package (`grep -l`), with the release `towers --check` in both states standing for the rest of the crate (the bays implementer, brief 68: about 67 debug targets each rebuild the towers uncached, where `towers --check` builds them once in about 70 s). The scoped rerun is for iterations; the landing runs `check.sh` once on the final `tools/rs` tree.
- **No `git stash` in worktrees**: the stash list is shared by every worktree of the repo, so a pop can apply someone else's work. Commit work in progress to the branch instead.
- **Before removing a worktree**, check that nothing is running in it (`lsof +D <path>` or `ps` for its path). A director's check or landing may be using it: removing gust-hall-turn mid-run broke dir-1's Rust check (2026-11-13).
- **Generated data that names a commit's sha:** stamp a rebase-stable id (the source file's git blob id) instead, as `skycar_pieces.json` does for `bays.js` (brief 62 item 7(c)).
- **Heavy runs: one per merge candidate, never superseded** (the user, 2026-11-01: "Please devise a rule to avoid this test jam in the future", after redundant per-branch gate runs filled the machine pool). The code-quality gate (any mode) and the full suite are heavy runs. `tools/land.sh` ("Landing on main") does the rebase, picks the suites, runs the gate once and catches up when main moved before it pushes; the items say what you still decide.
  1. Implementers never start the full suite. They run only the suites their change touches (`run_suites --cache --only <name>`, with the list checked non-empty first: an empty `--only` falls back to the full suite until run_suites refuses it, b4's next tooling item; gust-sky, 2026-11-12), then the gate as `tools/rs/bin/code_quality --check-new` once before hand-back as a background job waited on with `mwait`, reporting its last three lines; any FAIL is fixed first (a new file passes as `NEW <path>`) (the user, 2026-11-11: "Yes, before hand-back"; warm, it takes 6 to 16 s).
  2. A docs-only branch (every file a `docs/` .md, .svg or .png) lands through land.sh too, which rebases and pushes it with no gate
     or suites ("Landing on main" step 3). One gate run per merge candidate, by `tools/land.sh`. land.sh runs that gate once, as the plain `tools/rs/bin/code_quality` on the rebased tip (it ratchets against the merge-base with `origin/main`); nobody runs it by hand first (b4, gameplay's g2, 2026-11-11). The full suite runs once per delivery batch (the rule above), only when `which_suites` says so, or when the director names a builder to run it on main before a MOONLIGHT turn; then it replaces the listed suites. Proofs and golden runs happen once, on the final candidate. At most one full suite runs on the machine at a time (`run_suites` holds the lock, `ops/gates.md`). A branch holding merge commits of pre-landing copies is squashed first (`git merge --squash` onto a fresh branch from `origin/main`), and that branch goes through land.sh (b5, 2026-11-12).
  3. Each builder has at most two heavy runs queued or running at once, across all its worktrees.
     A landing by hand stops on the rebase's exit code (`git rebase origin/main || exit`) before any check, so no check
     runs on a conflicted tree.
  3a. **A Kit value change or deletion runs only its readers' suites** (the user, 2026-11-11, on a haze-colour change
     that pulled in the Seoul suites: "That's idiotic you don't need a heavy compute test to change lighting"; for a
     deleted key, 2026-11-13: "Narrow the re-tests"). `which_suites` picks these by Kit section (the block a reader
     names) whose evaluated values differ between the base and the head, so a change that keeps every value (a move between
     Kit files, a comment) runs no Kit reader; a deletion adds its keys' namers and every reader Kit's names can't clear.
     For a new Kit link, use the committed range's `Kit values:` result to drop unrelated readers selected by `--files`.
     **A landing by hand pushes only when every step passed** (g2, 2026-11-11, after a push went out with its suites
     never run: the suite runner had moved and the chain checked only the rebase and the gate). Chain every step with
     `&&` (or `set -e`): rebase, `tools/rs/bin/run_suites --cache --only ...`, the gate, then `git push`; never `;` or a
     chain that tests only the last step, and no pipe on a chained step without `set -o pipefail` (g2, 2026-11-11: a
     `git rebase ... | tail -1` hid a stopped rebase). A missing tool is a failure, never a skip. Skipping the full suite still runs
     every suite `which_suites` names for the range, `prepared_freshness` included (b4, after a docstring edit to a
     numerics input landed by hand turned it red on main).
  3b. **One area's fix branches land as one** (the user, 2026-11-11: "why is this UI working taking so long? it's
     literally just HUD UI work"; `docs/reviews/61-hud-landing-fault.md`). Fixes for the same screens merge locally into
     one branch: conflicts resolved once, the suites and the gate run once, one push, then one Play capture round.
     Never stack branches on each other to land them one by one. Before any landing's suites start, read the count:
     a client-only HUD change that selects Seoul `studio/context` suites or club show-data suites is an over-pick;
     stop it and land per 3a with only the changed files' direct and closure suites. Every landing report gives the
     suite count and wall time. **Every suite run passes `--cache`** (implementers' runs and hand landings alike, as
     land.sh does; the user, 2026-11-11, on an implementer "waiting on its own suite run": "this is exactly the kind of
     crap we are trying to avoid"), so a suite already passed on the same inputs is reused, never rerun at integration.
  3c. **Final checks that read separate inputs overlap** (the bays implementer, brief 68, whose final runs went one after
     another and paid for a second crate run): `code_quality --check-new` starts once the Luau side is final, beside the
     Rust runs (it reads only `studio/` Luau); a `towers --check` with a scratch switch flip may start beside a running
     `cargo test` once that run prints its first "Running" line (every test binary is built); a crate-wide `cargo test`
     takes `--no-fail-fast`, so one failing target doesn't force a whole rerun.
  4. Stop only a run you started: `kill -TERM <pid>` to the run's own `land.sh`, `run_suites`, `seoul_plan.py` or
     `mjob` pid, then TaskStop its task (TaskStop alone ends only the wrapper shell), and
     confirm with `kill -0 <pid>`. The tools trap TERM and end their whole tree, printing `STOPPED by signal`. Never
     `kill -9`, never another agent's run: report those to the director with their pids. Before starting a heavy run
     that contains another branch's code, stop that branch's heavy run first: a run whose code is in another run is redundant.
  5. A failed heavy run is fixed and rerun on the same candidate, never started again on each sub-branch.
  6. **A green run stays valid when main gains only other files** (the user, 2026-11-01, after a builder reran its
     full suite three times as other merges landed: "Merge if no shared files"). `land.sh` applies this when main
     moved since its checks. By hand (a train, a fold): merge main in; if the merge is clean and main's
     new commits change no file the candidate also changes, rerun only the candidate's own suites (`run_suites --only`) and fast-forward. A
     shared file whose merge is clean and where main changed no line or entry the candidate itself changed (for example
     other entries in Kit.luau) counts as not shared (the user, 2026-11-01: "Yes, relax it"). A full heavy run again only
     when the merge had conflicts, or main changed a line or entry the candidate also changed.
     Generated output (PreparedNumerics, SeoulPlan*, SeoulShowPlan, SeoulNames and the like) never counts as shared
     (the user, 2026-11-09): regenerate it on the merged main, then rerun only the freshness and `--check` steps and the
     candidate's own suites. A conflict in a source file still means a full rerun.
  7. **A merge train on a shared integration branch** (the director, 2026-11-03): when several builders feed one
     integration branch, only its owner runs heavy runs on it. A section owner sends the owner a candidate sha once its
     own `--only <its suites>`, `--check` and the gate's per-file tools pass. The owner folds every ready candidate in
     the agreed order into one train branch, runs one full suite and gate on it, and fast-forwards the integration
     branch; a failure goes back to the section whose files fail. Section owners run no scratch merges of everyone's
     branches.
- **One machine-wide pool** of 2 x (cores minus 2) slots, shared by all worktrees: every gate luau-lsp worker and every
  suite process takes one slot (`studio/gates/machine_lock.py`; the user's words are in `ops/gates.md` "Every offline suite").
- **Delivery mode: critical path, little ceremony** (the user, 2026-11-03: "I want expedited delivery efficiently with
  less token usage and ceremony"; "Critical path only"; "One combined trial"). While a delivery is the goal:
  1. Helpers run only on work the delivery needs (its features, gate and check fixes, merges, the turn's prep);
     housekeeping (file splits not forced by the gate, README drafts, surveys, tidy-ups) waits until after it. Empty
     helper slots are fine. This narrows the saturation rule below.
  2. No per-place builds or playtests: one whole-project build in the delivery owner's place with one combined
     functional playtest, then the MOONLIGHT turn.
  3. Reports follow "Reporting" below. Peers get facts that change their work, nothing else.
  4. Read new brief answers yourself at each step start; the director messages only the owner an answer changes.
  5. Area files are updated at the close-out, not mid-session.
     A MOONLIGHT turn waits only on what it builds: runtime-only work beside it lands through main on its own and
     is checked in the turn's post-turn Play, not held in front of the turn (2026-11-13: brief 68 item 98 was held in
     front of the Towers and template turn it doesn't touch).
  6. **Check once, at the end** (the user, 2026-11-03: "I think the agents are being inefficient constantly rerunning
     tests"). An implementer runs its section's suites and `--check` once, when its change is done, not after each edit.
     A builder sends a candidate after one green run and doesn't rerun it after a clean merge of branches that touch
     other files (heavy runs item 6). The train owner folds arriving candidates without checking each fold, then
     regenerates and runs `--check`, the full suite, the gate and the club's rave.sh once on the finished train; a
     failure goes to the section whose files fail. No throwaway regenerations or comparison worktrees unless a diff is
     the question being asked. rave.sh runs only on that final train, and nobody else reruns it. It never blocks the
     MOONLIGHT turn (the user, 2026-11-03, brief 42 answer 147): a later failure becomes a post-delivery fix.
     A package goes to land.sh without its own `check.sh` or full suite first: land.sh's step 3 runs them (the user,
     2026-11-13, brief 66 21.44: "Fast path, released"). A landing that regenerates show data runs its proof scripts
     (`eclipse_proofs.sh --plain origin/main`, `rave_golden.sh origin/main`: without a ref they only dump and compare nothing) once, after the regeneration, on the final tree (dir3, 2026-11-14). `rave_golden.sh` compares across refactors: a change that alters the show on purpose skips it (dir6, 2026-11-19).
     Before land.sh, a `tools/rs` change runs `cargo fmt --check` on the crates it touches and on those that call them
     (two landings stopped at check.sh's fmt step on 2026-11-14, each after minutes of build).
     A look fix of a few rows ships as the smallest data or row change, never with a tooling change riding along
     (`DIRECTOR.md` "A patch stays a patch").
  7. **Owner review runs alongside the checks** (the user, 2026-11-13). A fix in another owner's files goes to that
     owner as soon as its diff and expected output are known, and the owner reads it once while the checks run, never
     after them. It lands when both pass; a later round only for a FAIL or a change to the diff.
     The same holds outside a delivery (the user, 2026-11-09: "I don't want to wait another 2 hours because of repeated
     test runs over and over again"): while iterating, run only the suites for the files touched; a failed check is
     fixed and only that check reruns; at most one Play per delivery, with no repeat Plays or re-measurements once a
     result is in unless something failed; and never re-verify a result another agent reported.
  7. **Spend fewer tokens** (the user, 2026-11-03: "Tell the builders to be more efficient"):
     - **Seoul plan runs** (the hook denies a full run piped through `head` or `tail`, and a second full run):
       - Only the train owner runs the full plan or `--check`; other builders iterate with the section probe
         (with the earlier sections from `cache/`, `docs/ops/rules.md` "Computed-result cache") and send shas. Never two full runs at once.
       - No base-and-candidate pairs: main's base is known, so run only the candidate and compare its FAIL list.
       - Every run writes its whole output to a log (never through `head` or another cap) and takes its exit code from
         the run, not the pipe (`${pipestatus[1]}` in zsh). Read the FAILs grouped, one line per distinct check:
         `grep FAIL <log> | sed -E 's/[0-9.-]+/#/g' | sort | uniq -c | sort -rn`.
       - In zsh, brace a variable before a colon: `git show "${v}:studio/..."`, never `"$v:studio/..."`, where zsh reads
         `:s` as a modifier and shows the commit instead of the file (a false "identical" comparison, brief 68).
       - Before a full run, run the touched modules' own suites (seconds each): a crash costs the whole run.
     - **Unit tests are not done**: a fix
       is called done only after one run of its section on the real plan; the full `--check` stays for the final run.
     - One regenerate per builder per round: fix helpers run their unit tests only; the builder's one integrator
       folds the fixes, then regenerates and runs `--check` and the section suites once. No per-fix rebuild or check,
       even when fixes land one after another (the user: "If each fix requires a rebuild and fixes are serial, we
       shouldn't be doing expensive checks literally every single time"): fixes queue on the integrator, and whatever
       the one check still fails goes back as one more batched round. Stop any per-fix rebuild already running.
       The same holds across a plan's steps: an edit to a file in the numerics manifest's dependencies rides the step
       that needs it, so several steps share one regeneration (dir2, 2026-11-14).
     - A helper's report is its hand-back text, ten lines at most, with log paths for the detail; the harness may refuse
       a subagent's report file (the user, 2026-11-12). The director doesn't forward helper reports.
     - Read logs by grepping the FAIL and summary lines, not whole files; don't re-read code a helper already summarized.
     - Stop (TaskStop) your own helpers and runs once their result is no longer needed.
     - Briefs are short and point at files instead of retyping them; a helper's report is ten lines at most.
     - Helpers don't open generated pages (`*Plan*.luau`, `SeoulPlan*.luau`) or whole logs or test outputs: grep
       for what they need.
     - The candidate's owner merges the current train into its own branch and resolves the conflicts before sending
       the sha, so the train owner only folds clean merges and nothing is resolved twice.
     - Generated files are never resolved by hand in a merge: take either side and regenerate once at the end of the
       integration.
     - Mechanical runs (a regenerate, a clean fold, one suite with its results grepped) are the builder's own
       background Bash job, or a Sonnet `general-purpose` helper, not an Opus implementer.
  8. **Start what's ready** (the user, 2026-11-03: "ensure work is started, rather than realizing too late"). At
     each fold and each wait, list the steps left through the MOONLIGHT turn and start every one whose inputs are
     final. A suite, gate or rave.sh whose input folders no pending sha touches (check with `git diff --name-only
     <train>...<pending>`) runs now on the current train, and its result stands. The playtest checklist, the release
     request, the expected diff and the turn's scripts are drafted while the last shas are in flight. A sha a peer
     needs goes to that peer the moment it's pushed. A step report names what's waiting and on what, so the director
     can see what's idle (DIRECTOR.md "The loop").
- **Helpers are not pool runs** (the director, 2026-11-03): the user's "Expedite with as many subagents in builders as
  possible. Maintain the queue saturation constantly" fills helper slots with code in worktrees, docs, surveys,
  studio-readers and playtests, not with suite runs.
- **At most eight subagents at a time** (the user, 2026-11-02, raising the cap of five to eight to expedite brief 41): a builder has no more than eight of its own subagents (implementers, playtests, readers, writers, helpers) running at once. Queue the rest.
- **Reporting** (one rule: the user, 2026-10-31, after a builder went idle without reporting and the user had to prompt it; the user, 2026-11-06: "What other process improvements can be made? Implement them", report results, not waiting).
  - **Never go idle silently.** Every turn ends with a final message, your step report: what finished (shas, suite and gate results), what waits and on what, then `helpers N/8; pool runs: <which>` and your live background jobs in one line (`jobs`, pids). A wait with nothing new ends the turn with one line.
  - **SendMessage the director (`main`)** only for a sha, a decision, a question, a block, a move or release request, or a delivery's milestone: five lines at most, everything for one event in one message, since each message wakes the receiver's whole context. Never "still running", never the director's or the user's words echoed back; a forced hand-back says only what changed. When a peer woke you, your final message goes to that peer, so send the director what it must know. Message a peer
    only with something it acts on, never an acknowledgement, and only while it is running (ListAgents shows it busy);
    an idle peer gets it through the director, since a message resumes an idle peer and its hand-back comes to you
    (b4 and b6, 2026-11-11; skygate-sky, 2026-11-13, relaying b5's and b6's hand-backs).
  - **Check in with `mcheck`** (brief 63; the dashboard at http://127.0.0.1:34900/): every task starts with `mcheck
    start <owner>:<id> --owner <you> --title <text> [--pid N] [--log path] [--expect 40m]` and ends with `mcheck done
    <task> pass|fail [--sha X]`, with `mcheck step` at each stage and `mcheck block` when it waits on someone. Task ids
    start with their kind (`land:`, `regen:`, `turn:`, `suites:`) or carry `brief<NN>`. Helpers and implementers check in
    under their builder's name as owner.
  - **Peers:** message a builder directly when the next step is theirs or a fact changes their work.
  - **Helpers:** their completion reports may reach the director instead of you, so before you hand back with helpers still running, arm your own wait ("Runs and waits") and carry on without the director.
- **Code quality** (the user, 2026-10-31): follow `docs/ops/rules.md` "Code quality" in all new and changed code: no magic strings, `--!strict` with typed APIs, small composed modules, no globals. Migrate what you touch, and lower the counts in the same commit. A review that finds a magic string, an untyped new module or a grown super-file is a finding against you.
- **Runs and waits** (one rule; hooks and tools cite its parts by the bold names).
  - **Never block on long runs** (the user, 2026-10-31, after a builder's inline suite run and sleeps stalled its session: "Please don't run test suite with a blocking call - you just received 2 notifications"; a blocked session can't take messages). Short single-file checks (luau-compile, one test) may run inline; the hook denies a full suite, a full `seoul_plan.py`, the gate and `land.sh` in the foreground. No inline `sleep`, no `pgrep` loops and no wait loops, in your session or in agent briefs. A background wait on another process matches it anchored on the process with one bracketed character (`pgrep -f '^sh .*eclipse_proof[s]\.sh'`), so it never matches its own shell's command line (g4, 2026-11-12: an unanchored pattern would never have ended). In Studio, no long `task.wait` inside an `execute_luau` call (a few seconds at most; the user, 2026-10-31, on a `task.wait(100)` call): anything that unfolds over minutes is recorded server-side with timestamps and read back by short calls, with the waiting done outside Studio.
  - **A run is its own background job; a wait watches it.** Start each long run as its own Bash `run_in_background` job, `<job> > <scratchpad>/<name>/run.log 2>&1; echo "DONE exit $?" >> <log>`, where `<name>` is a folder only your task writes (your agent and task, for example `b4-hudpool/`), never a log at the scratchpad top that another run could share (a shared `check.log` once ended another agent's `mwait` on the wrong DONE line, 2026-11-12), and note its pid, so it outlives whoever started it (never inside a Monitor: the Monitor's 30-minute cap or its owner's end kills the run). **`mwait` is the one wait**: `mwait <log> <pid> <deadline>` as its own Bash `run_in_background` job, with the shortest deadline that covers the run and its lock wait. It ends on the log's `DONE exit N` line (with the grouped FAIL lines), on the pid gone, or at the deadline (with the run's state), and never stops the run (`tools/rs/README.md` "mwait"). Hand-written `until` loops on a run's log or pid are not allowed. **No stray jobs** (the user, 2026-11-13, after an implementer's background `sed -n ... $F`, with `$F` unset, read stdin for 11 hours until the user told it to clean up: "there's an issue somewhere"): every background job takes `< /dev/null` and `set -u` (an unset name fails at once instead of waiting on input), and before any hand-back an agent lists its own background jobs and stops each one that is not a named run it reports. **A resumed agent checks main first** (2026-11-13: a HallPulse implementer resumed after 11 hours redid g2's fix, already on main as 12db37073): before working, it looks for its task on main (`git log origin/main` for its files, or `git patch-id` against its branch) and reports "already landed" instead of redoing it.
  - **Every wait ends by itself; nothing outlives its owner** (the user, 2026-11-11: "Why are there so many stale loops
    and shells etc that I have to ask to clean up?"). A wait on a log alone is forbidden. A wait `mwait` can't express (a commit or an ALLDONE line another agent promised) has a deadline and a pid check in the same loop. Before a helper hands back, and before you report or shut down, stop every wait, Monitor and loop whose target has ended or that you started and no longer need (TaskStop, then `kill -0` to confirm; the user, 2026-11-09, after such a wait outlived `/exit`: "Why is there a shell running"). Never stop a run just to hand back: name it in the report with its log and pid, and the parent arms one `mwait` on it at once and carries on from the result, not expecting the helper to resume.
  - **No polling while you wait** (the user, 2026-11-02: "your agent has been wasting tokens like crazy polling 20 times with spam like 'echo w'"): once a wait is armed, make no call just to pass time or check on the run: no `echo`, no status or `ps` checks, no re-reading its log, no second wait on it, no restarting a run that is still going. Do other work or end your turn. Ending your turn does not end your run: the wait's exit resumes you (an implementer that believed otherwise spent about 80 calls waiting, the user, 2026-11-02). **A status probe is allowed** (the user, 2026-11-11: "Ideally scripts should be probable on status"): when a decision depends on where a run is, read its status once with one call (the run's `<log>.status` file when the script writes one, else `tail -3 <log>`), decide, and go on. **Before ending a turn on a wait**, every run or helper the report calls running is checked alive with one call (`kill -0 <pid>`, or the helper's task still listed as running) and has a wait armed that will resume you; a run that has ended is read and acted on now, and a helper that stopped without its result is restarted or reported, never waited on. Never edit code a running job will read while you need its result.
  - Stopping a run is "Heavy runs" item 4. A held lock goes to your parent at once with its pids.
- **A change to a screen is captured before it counts as done** (the user, 2026-11-11: "Have you been taking screenshots at all for play tests? ... I had to manually tell you about the UI issue", then "just do it"): its Play run captures every affected state at desktop and phone, and a reviewer (the model rule in `.claude/agents/builder.md`) compares them with the approved boards (`ops/ui-loop.md` stage 4). Other captures and look-check rounds only when the user asks (2026-10-31: "this again is wasting tokens"), and **Play runs only where offline tests can't show the result** ("do not require play tests if they do not provide meaningful value").
- **No time estimates** (the user, 2026-10-31: "the time estimates provided by Claude look like estimates derived from human works. LLMs are substantially much faster so please stop trying to estimate time"): don't give hours or days in plans, reports or rebalancing requests. Describe scope instead (what's in, how it splits, what it blocks).
- **Report every placeholder** (the user, 2026-11-06): when your work leaves a user's request behind an "until X", "for now" or a stand-in, or covers less than an earlier answer, tell the director at once, so it gets a numbered brief item and an owner (`ops/briefs.md`). A note in a contract, area file, README or comment isn't tracking.
- Still kept: the director's independent review after each phase, `STATE.md` updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Start

1. Read `docs/HANDOFF.md`, this file, your brief in full, `ops/rules.md` by section (its opening and the sections
   your brief touches), and the place's
   `Workspace.README` (or its mirror `studio/Workspace.README.lua`) by section: its opening, sections 1 to 4 (concept, coordinates, structure, clearance) and 17 (build workflow), and every numbered section the task touches, each in full; never the whole file at once (about 153,000 tokens; the user, 2026-11-11). The section list: `grep -n -B1 -E '^-{4,}$' studio/Workspace.README.lua`.
2. Check the brief's preconditions (a clean tree, the expected HEAD). If one
   fails, stop and tell the director.
3. Work in your own worktree. Pick the Studio instance by placeId
   `104997607967276` from `list_roblox_studios`.

## You are an orchestrator for your phase

"Delegate; keep your own context lean" above. You keep: decisions, questions to the
director and commits. One writer at a time to the place, `render_plan.py`,
the README and the Build modules; read-only subagents may run in parallel.
Parallel implementers branch from a landed skeleton that already holds the shared types, ids, constants' one home and
numeric helpers, plus every helper two or more packages will share (part writers, decoded state views, finish and name
tables), found by the skeleton brief before it is written; one that needs a new shared helper asks you instead of
writing its own (b5, 2026-11-11: five branches made three copies of each; 2026-11-12: shared helpers surfaced
mid-flight). Parallel packages in one crate check only their own targets; the integration step runs the whole crate once. Implementers have SendMessage (the user, 2026-11-11): a brief names the siblings and peers whose work it can change,
and the implementer messages them and you directly with a finding, a progress answer or a block.
Hold a package only on an input it reads (the user, 2026-11-11, on a tower rebuild stalled two hours by holds: "Expedite
as much as possible but don't blindly do it where we crash into bugs or conflicts at the merge point"). Start it against
the landed skeleton's signatures and the current spec, and rebase or apply a later spec diff on top. Merges stay clean
because each package owns its files. The shared surface (names, types, the crate root, Cargo files) is frozen at the
skeleton: a change to it is one small commit of yours, landed before the packages rebase. Packages that depend on each
other stack in order onto one integration branch, each step built and checked in its own worktree, and the branch lands
with one land.sh run, not one per package. A conflicting rebase or a failed step stops and comes to you.
Each worktree builds and tests Rust with its own cargo target, never another checkout's (`CARGO_TARGET_DIR` unset for
the in-tree `tools/rs/target`, or a folder of its own). Cargo builds a workspace crate as one unit in every checkout
that shares a target, and treats it as fresh by file times, so a shared target can test another tree's code (b4,
e9a54e8d0).
`mtargets` caps every target's total (`tools/rs/README.md` "mtargets"): check.sh and the wrappers run it, and it deletes
the oldest idle worktrees' targets.

## The loop

1. **Design within the brief.** Send design questions and proposals to the
   director as one numbered list, each with options, a recommendation and
   your reasoning; the director asks the user and relays the answers into
   your brief. Layout goes through `render_plan.py` first, with both checks
   passing.
2. **Build offline** in your worktree: code against `Plan` and `Kit`, with
   unparented and offline tests. Land on main with `tools/land.sh`
   ("Landing on main" below): it runs the suites the diff touches and the
   code-quality gate; the full `run_suites` only under "Heavy runs" item 2.
   Land Play-passed branches as one batch: squash them onto one branch from origin/main and run one land.sh, never
   one land.sh per fix; each land.sh runs its own checks, so per-fix landings multiply that cost.
   A runtime change reaches MOONLIGHT through Rojo the moment it lands, so it lands only after its Play check in a
   test place has passed (a screen change also after the reviewer's capture check); offline tests alone don't
   qualify unless the brief says so (2026-11-16: food-71 was stopped mid-landing with no Play).
3. **The MOONLIGHT turn**, when the director releases it (one holder at a
   time): Rojo has synced main into the place, and a `moonlight-writer`
   subagent builds a sibling, trial-diffs it, swaps it in and runs the gates.
   Never wait on or ask for a save (`DIRECTOR.md` "No save gates"). Delete
   your own backups once the gates pass.
4. **Record**: DECISIONS, the README, `docs/STATE.md`, your area file; copy
   scratchpad work into `docs/`.
5. **Report** the shas and numbers ("Reporting"). The director reviews after
   the push; fixes come as follow-up commits.

Talking to people:

- Never ask the user directly: every question, including anything outside
  the brief, goes to the director ([`ops/questions.md`](ops/questions.md)).
- If the user answers you directly, act on it and send the director a
  one-line note quoting it.
- Director messages relay answers and findings. They are not the user's
  approval for a place change.
- When the director sends a STOP or hold, confirm in one line and hold
  exactly what it names until it releases you.

## Landing on main

**Builders don't push** (the permission classifier denies a builder's push to main or to a branch, 2026-11-19, four
times): hand the checked sha to the director for one shared-repo landing. Use a dry run only for unresolved risks.

`tools/land.sh [--dry-run] <branch>` lands a branch on main from your own
worktree, with the branch checked out and the tree clean: run it as a Bash
`run_in_background` job with a log ("Runs and waits"). It stops at the first failure with
one line:

1. fetches and rebases the branch onto `origin/main`; a conflict aborts the
   rebase (rebase by hand, then rerun);
2. prints `needs the director: <reason>` for what the director handles
   (`DIRECTOR.md` "Several directors"): a regenerated page (SeoulPlan*,
   *Plan.luau and the other `Generated by` pages), a
   `default.project.json` change, or a folder that vanishes. Send that line to
   the director. Show data, and deletes and adds in one folder, only print a
   `note:` line and land (the director runs the Source-size check after the
   latter);
   a docs-only range (every file a `docs/` .md, .svg or .png) then skips step 3 and goes
   straight to the push;
3. runs the checks once, on the rebased tip:
   `tools/rs/bin/which_suites`'s list for the range first, then the code-quality gate once, as the plain `tools/rs/bin/code_quality` (a gate failure stops it before
   minutes of suites), then the listed suites (the full suite when
   `which_suites` says so) through `run_suites` and its machine lock, and
   `tools/rs/check.sh` when the range touches `tools/rs/` or a page source listed in `tools/rs/checkset/outside.txt`
   (a range whose `tools/rs/` paths are all crates' `tests/` files runs only those crates' fmt and tests, with no
   clippy and no workspace build; a range with neither runs no check.sh). A range that touches `tools/`, `docker/`, `.claude/hooks/` or a `*.sh` file then also runs the same checks in the container (a skip line, never a failure, when docker is absent, stopped or the tree has no `docker/compose.yaml`; a failure stops it as `container: FAIL at <build|checks>`);
4. fetches and pushes `<branch>:main` at once, a fast-forward or nothing, never
   forced. If main moved since the checks it rebases first and pushes, with no
   suite, Rust check or gate rerun; a rejected push fetches, rebases and pushes
   again, up to land.sh's retry count. Only a real text conflict stops it,
   naming the files: rebase by hand, then rerun;
5. prints five lines: what happened, the suites, the gate, main's sha and
   what the director must do.

`--dry-run` stops before step 4, so it pushes nothing.

The director lands a builder's commit with `tools/land.sh [--dry-run] [--director] --sha <commit or a..b>`: it cherry-picks the
commits onto detached HEAD from `origin/main` in one persistent landing worktree
(`/private/tmp/moonlight-land-sha/tree`, made on first use; a second `--sha` landing waits on its lock), then runs
steps 2 to 5 above on it. The folder keeps its ignored files, the gate's cargo target and `tools/rs/target`, so
later landings build incrementally (step 4 doesn't delete the target here). A conflicting pick stops at step 1 naming
the files. Step 4 pushes the current candidate SHA to `refs/heads/main` after each catch-up. Cleanup returns the
verified worktree to detached HEAD at the tested main. An existing directory with missing or mismatched Git records
or a symlink stops setup. Leave that path and any legacy landing branches to their owner.

## Open when needed

- Before a build or code change: the sections of [`ops/rules.md`](ops/rules.md)
  it touches.
- Before your first Studio call: [`ops/studio-mcp.md`](ops/studio-mcp.md).
- Before your first place write, swap, Play run or Studio restart:
  [`ops/place.md`](ops/place.md).
- When a module change must reach the place, or Rojo seems down:
  [`ops/rojo.md`](ops/rojo.md).
- Before a layout or context change: [`ops/plan.md`](ops/plan.md).
- When you write Build code or build in the place:
  [`ops/build.md`](ops/build.md).
- When you run or read a gate: [`ops/gates.md`](ops/gates.md).
- Before you take or send a capture: [`ops/captures.md`](ops/captures.md).
- When you have a question for the user or an answer arrives:
  [`ops/questions.md`](ops/questions.md).
- At merge, record and report time (and for "What you own"):
  [`ops/merge-and-record.md`](ops/merge-and-record.md).
- On PAUSE or RESUME: [`PAUSE.md`](PAUSE.md).
- Every topic doc: [`ops/README.md`](ops/README.md).
