# Builder role

A builder is a Claude Code session that builds one phase of Moonlight from a
brief the director wrote (`docs/prompts/NN-<phase>.md`). The user names
builder sessions; names change between sessions, so the brief and the
director's message say who you are. The director is the entry point and
coordinator (`docs/DIRECTOR.md`). This file is the builder's side of that
arrangement. Every brief points to it, and the brief's own rules add to it.

## Process rules (the user, 2026-10-30): these override anything below

- **A builder is the director's subagent** (the user, 2026-10-31), started as `subagent_type: "builder"` (`.claude/agents/builder.md`). It reports to the director as `main` with `SendMessage` and in its final message each turn, spawns its own `implementer`, `playtest` and `general-purpose` helpers, and never talks to the user. Wherever this file says "session", read "builder subagent".
- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders never start, stop or repoint Rojo; "Starting Rojo" (now "Connected, and reconnecting" in [`ops/rojo.md`](ops/rojo.md)) applies only to the director, and only to send `ROJO CONNECT NEEDED` when the plugin drops.
- **Send improvements to the director** (the user, 2026-11-11: "if process improvements or efficiencies are identified, they should automatically be written into the agent rules and processes"): when you or your helpers find a process improvement or efficiency, message the director at once with the change and why, so it goes into the rules (`DIRECTOR.md` "Improvements become rules"). Apply it in your own work from then on.
- **No invented checks** (the user, 2026-11-07: "Please stop all of these arbitrary checks"): add a threshold, floor, share or tolerance only when it enforces a rule the user answered. Ask the director for anything else. See [`ops/rules.md`](ops/rules.md) "No invented checks".
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user (through the director) only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."), and no proposals to turn shadows off for performance. F9 for script errors and the part cap ([`ops/rules.md`](ops/rules.md) "Play and players") still apply.
- **Timing comparisons** (the user, 2026-11-03: "if you're profiling multiple different things simultaneously, their workloads are going to interfere with each other"): a speed comparison of tools or suites reports CPU time (user plus sys). Wall time only on a quiet machine (load under 4), stated with the load. Never time anything alongside a full suite.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates. Until the helper lands (5j), size such members from shared corner points so ends meet flush on the same plane.
- **No z-fighting** (the user, 2026-10-30, the lift-lobby door): no two parts share a face plane where both show; the joints gate also flags coplanar overlapping faces.
- **Delegate; keep your own context lean** (the user, 2026-10-30, after a builder ran to 700k tokens doing the work itself): the builder session orchestrates. Play runs, Studio reads and writes, captures, debugging investigations, test runs and code changes go to subagents (simple work to Sonnet; **Play tests always run on a fresh Sonnet subagent**, the user, 2026-10-30; 2026-10-31, after a Play run went to a reused Opus prep agent already at 660k tokens: "I don't want this kind of waste in the future. Playtests are sonnet". Start each Play run as a new `playtest` subagent (`subagent_type: "playtest"`, `.claude/agents/playtest.md`, pinned to Sonnet) with a short brief; never hand it to, or continue, an earlier prep or investigation agent). **Code changes go to an `implementer` subagent** (`subagent_type: "implementer"`, `.claude/agents/implementer.md`; the user, 2026-10-31), one per sub-task, briefed with the scope, worktree and branch, the files it owns and the contract; it enforces `docs/ops/rules.md` "Code quality" and the gate. Studio reads outside Play go to a `studio-reader` subagent (Sonnet, read-only), and each released MOONLIGHT write turn to a `moonlight-writer` subagent (`.claude/agents/moonlight-writer.md`), and the session keeps only their conclusions. It doesn't read large outputs, logs or transcripts itself (see "You are an orchestrator for your phase" below and [`ops/subagents.md`](ops/subagents.md)).
- **Three Studio windows are open** (the user, 2026-10-30). Always pick the instance by placeId from `list_roblox_studios`, never by position or name:
  - **MOONLIGHT, placeId `104997607967276`**: the game. Every phase's place work, gates and saves happen here, under the place-slot order.
  - **TestPlace (Building only, Rojo 34874) and TestPlace2 (the full world, Rojo 34873)**: test places for parallel builds, gates and Play checks. MOONLIGHT is only for applying gated changes. Each is served from a director-owned worktree where the builder using it checks out its own commit (detached). The terms and the current assignment are in docs/ops/studio-mcp.md.
- **Architecture (the user approved brief 33, 2026-10-31):** new and changed code follows `docs/ops/rules.md` "Architecture patterns". Each builder takes its area's migration steps from `docs/reviews/architecture-proposal.md` section 4, in its cross-area order, after its current work and brief 34. Every step is add-only: no deletes or renames.
- **Speed first** (the user, 2026-11-06: "In general I want changes in moonlight in ASAP"; `DIRECTOR.md` "Process rules"): code-only changes merge once the focused suites and the code-quality gate pass, and one `playtest` subagent runs against main afterwards, with any bug it finds fixed quickly on main. Ship whatever works on today's rig; a rebuild follows on its own. Old failures never block: put them on the fix list, which starts straight away in parallel, and report them as failing. New failures always block. Send the director questions only for what the user would see, a folder vanishing, and Palette or Lighting; send everything else as a decision to make, with your recommendation.
- **One full suite run per delivery batch** (the user, 2026-11-06: "What other process improvements can be made? Implement them"): while working and at merge, run the suites a change touches (`run_suites.py --only <name>`), including every suite that reads a shared module or Kit field you changed: `seoul_room` went red on main when one was left out. `python3 studio/gates/which_suites.py [<base-ref>]` lists them for a diff, with the line to paste; it's a suggestion that errs toward more, and it says when to run the full suite instead. The director names one builder to run the full suite on main before each MOONLIGHT save it wants published. A full run that dies without output (exit 241 and the like) is rerun, never recorded as known.
- **Look first, proof last** (same answer): a change judged by eye gets its capture or client-side probe before any expensive proof, so a look the user would reject never pays for one. A green suite says nothing about a look: mocks can't see one, and a floating laptop and an unseen floor pool both got through them.
- **"On", "stops at" and "reaches" are checked as geometry** (same answer): a check that a thing sits on another covers every part of it, not its legs. A Play report that says PASS for anything placed says what supports it.
- **Tests stay cheap** (same answer): a new test states the failure it catches. It reads tuning values from Kit instead of restating them, tests logic rather than how a look renders, and uses a shared plan build when one exists. If a tuning change breaks a test but no behaviour, fix the test so it no longer pins that value.
- **Report results, not waiting** (same answer): message the director for a sha, a decision, a question or a block. Don't send "still running" reports, and a forced hand-back says only what changed. Message the builder directly, not the director, when the next step is theirs.
- **Never write into the main checkout** (2026-11-01, after capture helpers left untracked PNGs in `k-bbq-roblox/` that a later commit tracked, so the main auto-pull failed and MOONLIGHT's Rojo fell 9 commits behind): builders, implementers and helpers write only in their own worktree or the session scratchpad. The main checkout belongs to the director's serve and auto-pull.
- **No forced discards** (2026-11-11, after a builder's `git worktree remove --force` and `git checkout -- . && git clean -fd` were flagged as irreversible local destruction): remove a worktree with plain `git worktree remove` (git refuses while it holds changes; commit and push or report them first). `git checkout -- .`, `git reset --hard` and `git clean` run only on a worktree whose every change is generated output you are about to regenerate, and the report says so.
- **No `git stash` in worktrees** (2026-11-01, after an implementer's `git stash pop` applied another session's stash): the stash list is shared by every worktree of the repo, so a pop can apply someone else's work. Commit work in progress to the branch instead.
- **Heavy runs: one per merge candidate, never superseded** (the user, 2026-11-01: "Please devise a rule to avoid this test jam in the future", after redundant per-branch gate runs filled the machine pool, 0 of 16 slots free, and the builders' kills by pid were denied). The code-quality gate (any mode, `--rebaseline` included) and the full suite are heavy runs.
  1. Implementers never start a heavy run. They run only the suites their change touches (`run_suites.py --only <name>`) and check the files they changed with the gate's per-file tools (`luau-lsp analyze` with the pinned definitions, selene and StyLua on those files, as CLAUDE.md "luau-lsp" gives it), which must show no new diagnostic.
  2. The builder runs the gate once per merge candidate (the branch it is about to fast-forward main to, rebased onto main), together with the suites `which_suites.py` lists for that diff: `tools/land.sh` ("Landing on main") does both. When the diff touches `tools/rs/`, it also runs `tools/rs/check.sh` (fmt, clippy, cargo test); `which_suites.py` lists no Python suites for `tools/rs/` paths. A `--rebaseline` (downward only) happens in that branch, once, before the run, so new files enter the baseline at 0. The full suite runs once per delivery batch (the rule above), only when `which_suites.py` says so, or when the director names a builder to run it on main before a MOONLIGHT turn; then it replaces the listed suites, never runs on top of them. Proofs and golden runs happen once, on the final candidate. At most one full suite runs on the machine at a time: `run_suites.py` takes a machine-wide lock for a full run and waits for it (`docs/ops/gates.md`).
  3. Each builder has at most two heavy runs queued or running at once, across all its worktrees.
     **A delivery's regeneration runs alone** (2026-11-11: with b2's brief 60 regeneration on the critical path, two
     landings and a suite run each spawned many `seoul_plan_check.py` processes, load 77 on 18 cores, and seoul_plan got
     about 20% of a core). While the managing director has announced a deploy regeneration, no session starts a landing or
     suite run that includes `seoul_plan_check` or `prepared_freshness`, nor a full plan run; single-module suites,
     docs and Studio work go on. The director announces the end. **The hold is a file the tools read** (g3's proposal via gameplay, 2026-11-11, after
     a held suite started through a closure): the director sets it with `tools/director/places.sh hold <suites>` and
     ends it with `places.sh hold --clear`; it is one machine-wide file beside the machine-lock files
     (`/private/tmp/moonlight-hold.json`: the held suites, who set it, why, since when). While it exists, `run_suites.py`,
     `land.sh` and `which_suites.py` expand each run's suites through their closures and refuse to start any held
     one (land.sh stops before step 3, printing the hold), and `seoul_plan.py` refuses a full run unless it is the
     regeneration the hold names. Until b4's change lands, the director's message is the hold. **Landing during a hold** (the user via gameplay, 2026-11-11: "why is
     gameplay held when none of it needs a place rebuild"): a branch whose diff touches no Kit file (`Kit.luau`,
     `KitPalette.luau`, the Kit modules), no `Plan.luau`, nothing under `studio/context/` or `studio/build/`, and no show
     data or numerics input lands beside the regeneration on its own direct suites plus the gate, skipping the held suites
     that `which_suites.py` adds; the landing message says so. A branch that touches a Kit file needs
     `prepared_freshness` (it hashes Kit's whole text), so it lands after the clear, with its direct suites and
     `prepared_freshness` but no `seoul_*` suite unless it touches what the Seoul generators read. Until `land.sh`
     takes this from the hold file, such a landing is done by hand: rebase, the gate, `run_suites.py --only` on the
     direct suites, fast-forward push.
  4. Before starting a heavy run that contains another branch's code, stop that branch's heavy run first: a run whose code is in another run is redundant. Whoever started a run stops it: TaskStop ends only the wrapper shell, so first send `kill -TERM <pid>` to the run's own
     `land.sh`, `run_suites.py`, `seoul_plan.py`, `seoul_plan_check.py` or `mjob` pid (TERM only, only a run you started),
     then TaskStop the task (an implementer that hands back stops its own heavy Monitor first). Never `kill -9`, never another
     agent's run: report those to the director with their pids. **A stop takes the whole tree** (2026-11-11: TERM to two
     landings and a suite run left their `seoul_plan_check` pool workers running as orphans beside a delivery
     regeneration): `land.sh`, `run_suites.py`, `seoul_fork.py` (seoul_plan and seoul_plan_check) and `mjob` trap TERM and
     INT, end each child's process group (every suite and pool worker, KILL after a grace), print `STOPPED by signal`
     and exit 128+n. Until b4's b4-62-trap lands, a stopped run is checked with `ps` for orphans (parent pid 1) and those
     go to the director.
  5. A failed heavy run is fixed and rerun on the same candidate, never started again on each sub-branch.
  6. **A green run stays valid when main gains only other files** (the user, 2026-11-01, after a builder reran its
     full suite three times as other merges landed: "Merge if no shared files"). If main moved after the candidate's
     green heavy run, merge main in; if the merge is clean and main's new commits change no file the candidate also
     changes, rerun only the candidate's own suites (`run_suites.py --only`) and fast-forward. A shared file whose
     merge is clean and where main changed no line or entry the candidate itself changed (for example other entries
     in Kit.luau) counts as not shared (the user, 2026-11-01: "Yes, relax it"). A full heavy run again only when the
     merge had conflicts, or main changed a line or entry the candidate also changed.
     Generated output (PreparedNumerics, SeoulPlan*, SeoulShowPlan, SeoulNames and the like) never counts as shared
     (the user, 2026-11-09): regenerate it on the merged main, then rerun only the freshness and `--check` steps and the
     candidate's own suites. A conflict in a source file still means a full rerun.
  7. **A merge train on a shared integration branch** (the director, 2026-11-03, on the user's "identify optimization or
     improvement on coordination, and apply it", after five builders' full suites queued on one saturated pool and one
     was killed after 33 of 335 suites): when several builders feed one integration branch (brief 42's `seoul`), only its
     owner (the core's builder) runs heavy runs on it. A section owner sends the owner a candidate sha once its own
     `--only <its suites>`, `--check` and the gate's per-file tools on its changed files pass. The owner folds every
     ready candidate in the agreed merge order into one train branch, runs one full suite and gate on it, and
     fast-forwards the integration branch to it; a failure goes back to the section whose files fail. The full suite and
     gate still run on every sha that reaches the integration branch; several branches reach it as one sha (item 4:
     a run whose code is inside another is redundant). The owner's whole-merge scratch check is the train's pre-check;
     section owners run no scratch merges of everyone's branches.
- **One machine-wide pool of 2 x (cores minus 2) slots** (doubled by the user, 2026-11-02: "Increase the builder
  lock limit to 2x what it is now", the luau checkers; the user, 2026-11-01: "What I intended was MAX_CPU_CORES - 2
  parallel "threads" could be happening at the same time, instead of an insane 1 thread at a given time"): every
  gate luau-lsp worker and every suite process takes one slot from `studio/gates/machine_lock.py`'s pool, shared by
  all worktrees; full runs run their suites in parallel. A branch uses the pool only once it holds main at or after
  09cb4694 (older code holds the whole queue), so merge main into a branch before running its gate or full suite.
- **Delivery mode: critical path, little ceremony** (the user, 2026-11-03: "I want expedited delivery efficiently with
  less token usage and ceremony"; "Critical path only"; "One combined trial"). While a delivery is the goal:
  1. Helpers run only on work the delivery needs (its features, gate and check fixes, merges, the turn's prep);
     housekeeping (file splits not forced by the gate, README drafts, surveys, tidy-ups) waits until after it. Empty
     helper slots are fine. This narrows the saturation rule below.
  2. No per-place builds or playtests: one whole-project build in the delivery owner's place with one combined
     functional playtest, then the MOONLIGHT turn.
  3. Report to the director only when it must act or know: a question, a move or release request, a merge to main, a
     blocker, the delivery's milestones. Five lines at most. Peers get facts that change their work, nothing else.
  4. Read new brief answers yourself at each step start; the director messages only the owner an answer changes.
  5. Area files are updated at the close-out, not mid-session.
  6. **Check once, at the end** (the user, 2026-11-03: "I think the agents are being inefficient constantly rerunning
     tests"). An implementer runs its section's suites and `--check` once, when its change is done, not after each edit.
     A builder sends a candidate after one green run and doesn't rerun it after a clean merge of branches that touch
     other files (heavy runs item 6). The train owner folds arriving candidates without checking each fold, then
     regenerates and runs `--check`, the full suite, the gate and the club's rave.sh once on the finished train; a
     failure goes to the section whose files fail. No throwaway regenerations or comparison worktrees unless a diff is
     the question being asked. rave.sh runs only on that final train, and nobody else reruns it. It never blocks the
     MOONLIGHT turn (the user, 2026-11-03, brief 42 answer 147): a later failure becomes a post-delivery fix.
     The same holds outside a delivery (the user, 2026-11-09: "I don't want to wait another 2 hours because of repeated
     test runs over and over again"): while iterating, run only the suites for the files touched; a failed check is
     fixed and only that check reruns; at most one Play per delivery, with no repeat Plays or re-measurements once a
     result is in unless something failed; and never re-verify a result another agent reported.
  7. **Spend fewer tokens** (the user, 2026-11-03: "Tell the builders to be more efficient"):
     - **Seoul plan runs** (the director's pipeline measurement, 2026-11-11: brief 60's paused evening ran about 31 full
       seoul_plan runs in under 4 hours, 2 to 4 at once for long stretches, so each took 4 to 24 min against 3.2 alone;
       failures came in 12 waves because the first combined run was cut at `head -60`):
       - Only the train owner runs the full plan or `--check`; other builders iterate with the section probe
         (with the earlier sections from `cache/`, `docs/ops/rules.md` "Computed-result cache") and send shas. Never two full runs at once.
       - No base-and-candidate pairs: main's base is known, so run only the candidate and compare its FAIL list.
       - Every run writes its whole output to a log (never through `head` or another cap) and takes its exit code from
         the run, not the pipe (`${pipestatus[1]}` in zsh). Read the FAILs grouped, one line per distinct check:
         `grep FAIL <log> | sed -E 's/[0-9.-]+/#/g' | sort | uniq -c | sort -rn`.
       - Before a full run, run the touched modules' own suites (seconds each): a crash costs the whole run.
     - **Unit tests are not done** (b3, 2026-11-11: the roof curb's unit suite passed while the real roof crashed): a fix
       is called done only after one run of its section on the real plan; the full `--check` stays for the final run.
     - One regenerate per builder per round: fix helpers run their unit tests only; the builder's one integrator
       folds the fixes, then regenerates and runs `--check` and the section suites once. No per-fix rebuild or check,
       even when fixes land one after another (the user: "If each fix requires a rebuild and fixes are serial, we
       shouldn't be doing expensive checks literally every single time"): fixes queue on the integrator, and whatever
       the one check still fails goes back as one more batched round. Stop any per-fix rebuild already running.
     - Helpers end with their report in a file (`<scratchpad>/<builder>/<helper>.md`) and its path, so the builder
       reads it on its own armed wait; the director doesn't forward helper reports.
     - Waiting with nothing for the director: end the turn with one line, no SendMessage (this overrides "Report every
       step's end" while a delivery runs). Never echo the director's or the user's words back.
     - Read logs by grepping the FAIL and summary lines, not whole files; don't re-read code a helper already summarized.
     - Stop (TaskStop) your own helpers and runs once their result is no longer needed.
     - Every message wakes the receiver's whole context, so send one message per event: put everything for one
       agent into one SendMessage, and message a peer only when it changes that peer's work.
     - Briefs are short and point at files instead of retyping them; a helper's report is ten lines at most.
     - Helpers don't open generated pages (`*Plan*.luau`, `SeoulPlan*.luau`) or whole logs or test outputs: grep
       for what they need.
     - The candidate's owner merges the current train into its own branch and resolves the conflicts before sending
       the sha, so the train owner only folds clean merges and nothing is resolved twice.
     - Generated files are never resolved by hand in a merge: take either side and regenerate once at the end of the
       integration.
     - Mechanical runs (a regenerate, a clean fold, one suite with its results grepped) are the builder's own
       background Bash job, or a Sonnet `general-purpose` helper, not an Opus implementer.
     - A wait on a run ends on its DONE line or when the run's process is gone, whichever comes first (`mwait <log>
       <pid> <deadline>` ends on either, "A run is its own background job"). A wait keyed only on DONE hangs when the
       run dies before writing it (b4's merge helper, 2026-11-03: its tests had passed but the wait never woke).
  8. **Start what's ready** (the user, 2026-11-03: "ensure work is started, rather than realizing too late"). At
     each fold and each wait, list the steps left through the MOONLIGHT turn and start every one whose inputs are
     final. A suite, gate or rave.sh whose input folders no pending sha touches (check with `git diff --name-only
     <train>...<pending>`) runs now on the current train, and its result stands. The playtest checklist, the release
     request, the expected diff and the turn's scripts are drafted while the last shas are in flight. A sha a peer
     needs goes to that peer the moment it's pushed. A step report names what's waiting and on what, so the director
     can see what's idle (DIRECTOR.md "The loop").
- **Helpers are not pool runs** (the director, 2026-11-03): the user's "Expedite with as many subagents in builders as
  possible. Maintain the queue saturation constantly" fills helper slots with code in worktrees, docs, surveys,
  studio-readers and playtests, not with suite runs. Every step report opens with `helpers N/8; pool runs: <which>`,
  so the director sees idle slots without asking.
- **At most eight subagents at a time** (the user, 2026-11-02, raising the cap of five to eight to expedite brief 41): a builder has no more than eight of its own subagents (implementers, playtests, readers, writers, helpers) running at once. Queue the rest.
- **Report every step's end to the director** (the user, 2026-10-31, after a builder went idle without reporting and the user had to prompt it): when a step ends, you're waiting on someone, or you're about to go idle, SendMessage the director with the state, even when nothing is needed. Never go idle silently. Send it to `main` whoever woke you: a hand-back after a peer's message goes to that peer, not to the director. Your helpers' completion reports may reach the director instead of you, so before you hand back with helpers still running, arm your own background wait (Bash `run_in_background`, an `until` loop that exits when the helper's branch commits or its log shows its end) so you wake and carry on without the director.
- **Code quality** (the user, 2026-10-31): follow `docs/ops/rules.md` "Code quality" in all new and changed code: no magic strings, `--!strict` with typed APIs, small composed modules, no globals. Migrate what you touch, and lower the gate's baseline in the same commit. A review that finds a magic string, an untyped new module or a grown super-file is a finding against you.
- **Never block on long runs** (the user, 2026-10-31, after a builder's inline suite run and sleeps stalled its session: "Please don't run test suite with a blocking call - you just received 2 notifications"; a blocked session can't take messages): short single-file checks (luau-compile, one test) may run inline. Run long suites and gates in the background with a log, and watch them with Monitor (FAIL lines, a stall after a quiet spell, DONE with counts). The Monitor ends itself on the DONE line or the process's exit (never a bare `tail -f`) and is stopped once its result is read. A wait that wakes you emits only the end line or a FAIL line, never per-test PASS lines: each event wakes you and costs tokens. No inline `sleep`, no `pgrep` wait loops and no foreground `until` loops used to get around the sleep block, in your session or in agent briefs. The wait on a run is `mwait` ("A run is its own background job"). In Studio, no long `task.wait` inside an `execute_luau` call (a few seconds at most; the user, 2026-10-31, on a `task.wait(100)` call): anything that unfolds over minutes is recorded server-side with timestamps and read back by short calls, with the waiting done outside Studio.
- **No polling while you wait** (the user, 2026-11-02: "your agent has been wasting tokens like crazy polling 20 times with spam like 'echo w'"): once a run's Monitor is armed, make no call just to pass time or check on it: no `echo`, no status or `ps` checks, no re-reading its log, no second Monitor on the same run, no restarting a run that is still going. The Monitor's FAIL or DONE event wakes you; until then do other work or end your turn. Ending your turn does not end your run: a background job or Monitor that finishes resumes you (an implementer that believed otherwise spent about 80 calls waiting, the user, 2026-11-02). If you doubt that, hand back at once with the run's log path and what to read in it; never keep a turn alive with no-op calls, since each one re-sends the whole conversation. **A status probe is allowed** (the user, 2026-11-11: "Ideally scripts should be probable on status", after a builder ended its turn unsure whether a probe had already imported the module it wanted to edit): when a decision depends on where a run is (has it loaded its sources, which section is it on), read its status once with one call (the run's `<log>.status` file when the script writes one, else `tail -3 <log>`), decide, and go on; that is a probe, not polling. Polling is repeating it to pass time. **Before ending a turn on a wait** (2026-11-11: b3 reported a probe "still in its checks" and a helper still trying, then went idle; the probe had ended 10 minutes earlier and the helper had stopped, which stalled the deploy): every run or helper the report calls running is checked alive with one call (`kill -0 <pid>`, or the helper's task still listed as running), and each has a wait armed that will resume you. A run that has ended is read and acted on now, and a helper that stopped without its result is restarted or reported, never waited on. Never edit code a running job will read while you need its result. If a run is still pending when your work is done, hand back with its log path. A helper that hands back with a check run pending gives the run's log path and pid, and the builder arms one wait on it at once (Bash `run_in_background`: `mwait <log> <pid> <deadline>`) and carries on from the result, not expecting the helper to resume itself (b2, 2026-11-11: a helper handed back mid-run and never resumed, costing a round and a re-brief).
- **Runs that can outlast a Monitor run as background jobs** (the director, 2026-11-03, after a full suite under a
  Monitor was killed by its 30-minute cap while it waited for pool slots): a Monitor's timeout is at most 30 minutes
  and ends its job. A full suite, a gate, or any run that may wait on the pool runs as a Bash `run_in_background` job
  (no cap) writing its log, for example `python3 studio/gates/run_suites.py > <scratchpad>/<name>/full.log 2>&1;
  echo "DONE exit $?" >> <scratchpad>/<name>/full.log`; its exit wakes you, so it needs no Monitor. Short runs keep the rule below.
- **A run is its own background job; a wait watches it** (b3, 2026-11-11: a probe started as a helper's Monitor command died when the helper ended, losing J's probe after its Roof build; earlier, 2026-11-01, Monitors tailing a log from a killed run left orphaned `tail -F` processes and idle helpers): start each long run as its own Bash `run_in_background` job, `<job> > <scratchpad>/<name>/run.log 2>&1; echo "DONE exit $?" >> <log>`, and note its pid, so the run outlives whoever started it. Watch it with a Monitor or wait that ends on the DONE line or on the pid's exit, never on the log alone: `mwait <log> <pid> <deadline>` as its own Bash `run_in_background` job. Its timeout is the shortest that covers the run. Never stop a run just to hand back: hand back with its log and pid, and whoever resumes arms the wait ("No polling while you wait"). A held lock, or a run that needs stopping, goes to your parent at once with its pids, before any attempt to kill it. A wait on a marker another agent promised (an ALLDONE line, a commit) gets a deadline (`timeout` or a loop count) and also ends when that agent's process exits; before reporting or shutting down, stop any wait whose target finished another way (the user, 2026-11-09, after such a wait outlived `/exit`: "Why is there a shell running").
  - **`mwait` is the one wait** (brief 62; `tools/rs/README.md` "mwait"). `<pid>` may instead be an mjob job id or
    job folder, with `-` as the log; `<deadline>` is `90s`, `20m`, `2h` or bare seconds. It checks the log's new
    bytes, the pid and the clock at a short fixed interval, never stops the run, and ends on exactly one of three exits, each one stdout
    line: **0** the log has a line starting `DONE exit N` (`mwait: DONE exit N (<log>)`, then the log's grouped FAIL
    lines, so the result arrives in the same notification; 0 whatever N is); **3** the pid is gone with no DONE line
    (`mwait: ended without DONE: pid P is gone (<log>)`); **4** the deadline passed (`mwait: deadline <d> passed; the
    run is <state> (<log>)`, the state `queued for the machine lock`, `queued for the full-suite lock`, `queued for
    the multi-slot lock` or `running`, with the status file's stage and step when there is one). A bad command line exits 2 and an unreadable log or pid 1, each with one line.
  - It is installed once for the machine, on PATH at `~/.cargo/bin/mwait`; after a change to it lands, b4 reinstalls
    from `tools/rs` in its own worktree at main's sha (never the main checkout): `CARGO_BUILD_JOBS=2 cargo install
    --locked --path mjob --bin mwait`.
  - Hand-written `until` wait loops on a run's log or pid (`until grep -q DONE <log> || ! kill -0 <pid>` and its
    variants) are no longer allowed, in your session or in agent briefs.
  - Waits mwait can't express (a commit marker, an ALLDONE line) still follow "Every wait ends by itself" below: a
    deadline and a pid check in the same loop.
- **Every wait ends by itself; nothing outlives its owner** (the user, 2026-11-11: "Why are there so many stale loops
  and shells etc that I have to ask to clean up?"; a helper's `until grep DONE <log>` loop ran 22 minutes on a log
  whose run never started, because it was queued for the lock, and outlived the helper). Three rules, for builders and every helper:
  1. A wait has three exits: the DONE line, the run's pid gone, and a deadline no longer than the run's expected length
     plus its lock wait (`mwait <log> <pid> <deadline>`, "A run is its own background job"). A wait on a log alone is
     forbidden; if the run has no pid yet (queued for the lock), the wait also ends when the queue's own process ends.
  2. Before any helper hands back, it stops every wait, Monitor and loop it started (TaskStop on each, then
     `kill -0` to confirm). A run it leaves going is named in its report with log and pid, and its parent arms the wait.
  3. At each step report, a builder lists its live background jobs in one line (`jobs`, pids) and stops any whose target
     has ended. The director asks only when a report omits it.
- **Holds name suites; closures count** (g1, 2026-11-11, during b2's regeneration hold on seoul_plan_check and
  prepared_freshness): (1) a held suite can be pulled in through another suite's closure (clublife runs
  seoul_plan_check), so grepping `which_suites`' printed list misses it. During a hold, treat any branch whose files
  reach Kit, studio/club or studio/sound as touching the held suites, and ask the director before starting it.
  (2) TaskStop on a background job ends only its wrapper shell; `land.sh` and its suites keep running as orphans.
  To stop a run, report its pids to your parent; never assume a TaskStop stopped it, and check with `kill -0 <pid>`.
- **No captures or look-check rounds unless the user asks** (2026-10-31: "this again is wasting tokens"), and **Play runs only where offline tests can't show the result** ("do not require play tests if they do not provide meaningful value").
- **No time estimates** (the user, 2026-10-31: "the time estimates provided by Claude look like estimates derived from human works. LLMs are substantially much faster so please stop trying to estimate time"): don't give hours or days in plans, reports or rebalancing requests. Describe scope instead (what's in, how it splits, what it blocks).
- **Report every placeholder** (the user, 2026-11-06): when your work leaves a user's request behind an "until X", "for now" or a stand-in, or covers less than an earlier answer, tell the director at once, so it gets a numbered brief item and an owner (`ops/briefs.md`). A note in a contract, area file, README or comment isn't tracking.
- Still kept: the director's independent review after each phase, HANDOFF updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Start

1. Read `docs/HANDOFF.md`, this file, your brief in full, and the place's
   `Workspace.README` (or its mirror `studio/Workspace.README.lua`) by section: its opening, sections 1 to 4 (concept, coordinates, structure, clearance) and 17 (build workflow), and every numbered section the task touches, each in full; never the whole file at once (about 153,000 tokens; the user, 2026-11-11). The section list: `grep -n -B1 -E '^-{4,}$' studio/Workspace.README.lua`.
2. Check the brief's preconditions: a clean tree, the expected HEAD, the
   snapshots equal to the repo. If one fails, stop and tell the director.
3. Work in your own worktree. Pick the Studio instance by placeId
   `104997607967276` from `list_roblox_studios`.

## You are an orchestrator for your phase

Dispatch the work to subagents and keep only their conclusions, so your own
context stays clean (DECISIONS D1). Simple work and every Play test go to
Sonnet. You keep: decisions, questions to the director, confirmations with
the user, and commits. One writer at a time to the place, `render_plan.py`,
the README and the Build modules; read-only subagents may run in parallel.
Details: [`ops/subagents.md`](ops/subagents.md).

## The loop

1. **Design within the brief.** Send design questions and proposals to the
   director as one numbered list, each with options, a recommendation and
   your reasoning; the director asks the user and relays the answers into
   your brief. Layout goes through `render_plan.py` first, with both checks
   passing.
2. **Build offline** in your worktree: code against `Plan` and `Kit`, with
   unparented and offline tests. Land on main with `tools/land.sh`
   ("Landing on main" below): it runs the suites the diff touches and the
   code-quality gate; the full `run_suites.py` only under "Heavy runs" item 2.
3. **Take the place slot** when the director gives it (one holder at a time).
   Merge into main; the director's Rojo syncs it into the place. Build a
   sibling, gate it, swap it in. Never wait on or ask for a save
   (`DIRECTOR.md` "No save gates").
4. **Gate** at the phase start and end: snapshot rows, locks and joints.
5. **Record**: DECISIONS, the README, HANDOFF, `docs/STATE.md`, your phase
   notes; copy scratchpad work into `docs/`.
6. **Commit, land, report** to the director with the numbers: `tools/land.sh`
   pushes to main. The director reviews after the push; fixes come as
   follow-up commits.
7. Delete your own backups once the phase gate passes. Compact at the end of
   each committed phase.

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

`tools/land.sh [--dry-run] <branch>` lands a branch on main from your own
worktree, with the branch checked out and the tree clean. It replaces the
manual merge candidate steps: run it as a Bash `run_in_background` job with a
log (a hook denies it in the foreground). It stops at the first failure with
one line:

1. fetches and rebases the branch onto `origin/main`; a conflict aborts the
   rebase (rebase by hand, then rerun);
2. prints `needs the director: <reason>` for what the director handles
   (`DIRECTOR.md` "Several directors"): a regenerated page (SeoulPlan*,
   *Plan.luau and the other `Generated by` pages), show data, a
   `default.project.json` change, a folder that vanishes, or deletes and adds
   in one folder. Send that line to the director;
3. runs the suites `which_suites.py` lists for the range (the full suite when
   it says so), through `run_suites.py` and its machine lock;
4. runs the code-quality gate once;
5. pushes `<branch>:main`, a fast-forward or nothing, never forced; if main
   moved meanwhile it stops, and you rerun it;
6. prints five lines: what happened, the suites, the gate, main's sha and
   what the director must do.

`--dry-run` stops before the push. A downward `--rebaseline` still happens in
the branch before it ("Heavy runs" item 2).

## Open when needed

- Before your first build or code change: [`ops/rules.md`](ops/rules.md)
  (the binding build rules, formerly "Values and code").
- Before your first Studio call: [`ops/studio-mcp.md`](ops/studio-mcp.md).
- Before your first place write, swap, Play run or Studio restart:
  [`ops/place.md`](ops/place.md) (formerly "Using Roblox Studio").
- When a module change must reach the place, or Rojo seems down:
  [`ops/rojo.md`](ops/rojo.md) (formerly "Starting Rojo").
- Before a layout or context change: [`ops/plan.md`](ops/plan.md).
- When you write Build code or build in the place:
  [`ops/build.md`](ops/build.md).
- When you run or read a gate: [`ops/gates.md`](ops/gates.md).
- Before you take or send a capture: [`ops/captures.md`](ops/captures.md).
- When you have a question for the user or an answer arrives:
  [`ops/questions.md`](ops/questions.md).
- At merge, record and report time (and for "What you own"):
  [`ops/merge-and-record.md`](ops/merge-and-record.md).
- On PREPARE TO COMPACT, or after an auto-compaction:
  [`COMPACTION.md`](COMPACTION.md). Reach a safe point, write your state into
  your phase notes (its template), push, and reply READY. No running handoff
  file between compactions.
- On PAUSE or RESUME: [`PAUSE.md`](PAUSE.md). Reach a safe point, write the
  pause record at the top of your phase notes, move everything durable into
  the repo, commit and push, and reply PAUSED. On RESUME, re-read this file,
  your brief and the record, check the place, and reply RESUMED.
- Every topic doc: [`ops/README.md`](ops/README.md).
