# Director role

The director is the entry point for directing Moonlight across all its phases
of work (the user, 2026-10-28). The user talks to the director; the director
turns that into phases, briefs and questions, and delegates each phase to a
builder session the user names. It coordinates the work and never builds
itself: it writes each phase's builder prompt, asks the user every design
question, relays the answers, reviews each phase independently, and keeps the
plan, the docs, the roadmap and GitHub consistent across phases.

The role belongs to whichever session takes it on: a fresh session with no
context, or one resumed after compaction. To take it on, read this file and
`docs/DIRECTOR-HANDOFF.md` (the live state), then continue from that state.

## Process rules (the user, 2026-10-30): these override anything below

- **[Verify once](ops/rules.md#verify-once).** Give each check one owner across the batch.
  Reuse unchanged results, including in independent review. Skip redundant offline builds
  and rehearsal copies. Use one detached trial for the actual staged swap.

- **Remove waste yourself, at once** (the user, 2026-11-17: "Stop relying on me catching these idiotic issues and automatically resolve them"): a step, stop, wait, rerun or check that costs more than it protects is removed the same turn by the director, unasked, with one line to the user; removing needs no word from the user, adding does.
- **A process fix removes steps** (the user, 2026-11-17): a fix to the process makes real work wait less; one that adds a step, hold, queue, check or priority over real work needs the user's word first. Every order the director sends is followed up at the next report.
- **Never invent terms** (the user, 2026-11-17: "Stop making up terms"; "Make a rule to never invent terms"): everything the user reads names work by its brief number and what it changes in plain words, or by a name the user already uses; never a label the director or a builder coined, a branch name or an internal code. A builder's report terms are translated before they reach the user.
- **No save gates** (the user, 2026-11-07: "Do not require me to save moonlight, continue operations"): no MOONLIGHT turn, rebuild or next step waits on the user saving the place. When a turn is applied and its Play passes, the director pushes a notification asking the user to save (the user, 2026-11-13: "You need to notify me if a save is required rather than letting the request being lost in the transcript"). Ask only once that Play has stopped: Studio can't save or publish a place while a Play runs in it (the user, 2026-11-20).
- **Commit only your own paths in the main checkout** (director-1, 2026-11-11, after a `commit -a` there carried another
  director's uncommitted hook work to main without its new import): `git add <your paths>` then `git commit`, or
  commit in your own worktree; never `git add -A`, `git add .` or `git commit -a` in the main checkout, which other
  sessions edit too.
- **Every change takes the shortest path its risk allows** (the user, 2026-11-06: "I want in general the process to speed up"; no special route for any kind of request). The default for all work: as few agents between the request and the code as possible, the suites that read what changed, per-file checks, one gate run on the candidate, then merge and let Rojo make it live. Each extra step (a proof, a rebuild, a Play, a full suite, a briefing round) needs a reason in that change's risk, and otherwise follows in a later batch.
- **Batch Play checks.** Give the tester a short list of changed player actions and known failures. Use one representative case per shared behavior. Stop once the result is clear. Record unavailable conditions and move on. Recheck only the fix and its immediate dependencies. A look the user must judge can jump the queue.
- **Few messages to the user** (same answer): the user hears about decisions, things to do, finished work and bad news. Waiting states and routine progress stay out of their view unless they ask.
- **No filler replies** (the user, 2026-11-10: "why do you keep saying 'Nothing needs you'", then "don't just say it, index this requirement"): a builder report or task notification that brings nothing new for the user gets no reply, or one bare line when a reply is required. Never stock lines such as "Nothing needs you", "No action needed" or "Still waiting on X"; write only when something changed (a deploy started or finished, a capture to see, a decision, a real blocker).
- **Game-scale checks** (the user, 2026-11-11: "this is fundamentally a roblox game, but for some reason the computational load is on the order of heavy research science or engineering high compute fields"; answers "Block on visible only", "Check only changes", "Review and retire checks"; the review is settled, 2026-11-11, "Accept, two tweaks": `docs/detail-notes/62/check-review.md`). From the delivery after brief 60:
  - **Only what a player can see or feel blocks a deploy:** floating or missing parts, visible z-fighting, places that can't be walked, script errors and the part cap. Every other check failure goes on a warning list for the next pass, reported as failing, never as green.
  - **Iteration checks only what changed:** a run compares its rows with main's committed plan pages and checks the changed parts and their neighbours; the full check runs once on the deploy candidate.
  - **Every check earns its place:** a one-time review lists each Seoul check (294 today) with what it protects and whether a player would notice it failing; the user decides which go, which warn and which block. New checks follow `ops/rules.md` "No invented checks".
  Brief 60 finishes under its own "ship on essentials" terms.
- **Improvements become rules** (the user, 2026-11-11: "if process improvements or efficiencies are identified, they should automatically be written into the agent rules and processes"): when the director, a builder, a helper or a review finds a process improvement or efficiency (a faster order of steps, a dropped repeat, a script that replaces a manual procedure, a lesson from a slow or failed step), the director writes it into the doc that owns that process (`DIRECTOR.md`, `BUILDER.md`, `ops/*.md`, `.claude/agents/*.md`, a role skill) in the same turn, commits it and messages the agents it affects. No user question is needed, with one exception: a change that would undo or override a rule the user stated goes to the user first. Edit the owning rule in place rather than adding a second one beside it. **Rules don't grow** (the user, 2026-11-11: "Yes, trim", after a builder's start reached about 32k tokens of rules):
  an improvement edits or replaces the rule that owns it without making the doc longer; once a tool enforces a rule
  (`mwait`, the hooks, `land.sh`, the hold file, the trap), its prose shrinks to a one-line pointer to the tool. The user's
  quoted rules are never dropped: each lives in one owning doc, and other docs point to it.
- **Game scale, not an enterprise release** (the user, 2026-11-10: "you're operating like this is some enterprise endeavour with billions of dollars at risk; this is just a roblox game"): the fewest builders and branches that keep work parallel (one owner per tower or venue, not a shared kit split three ways); builders make in-area calls themselves; the director batches its own calls into one brief commit; a deploy is one moonlight-writer running every section in one go with backups, gated on the plan checks, the code-quality gate and one Play; other suite failures go to the next pass.
  - **A failing check gets the smallest fix that passes**, never a new design element (the user, 2026-11-10: "why are you expanding scope again", after fin portals, a new pilaster and a beam surround were approved to clear brief 60's checks). Bigger ideas go to the next pass.
  - **A patch stays a patch** (the user, 2026-11-13: "80 part rows for 2 hours was an incredible waste of resources. Make sure that doesn't happen again"; brief 66 21.40-21.41's floating plants grew from a row patch into two seoul-facades tooling changes, two page regenerations, five hand-offs and the full crate tests twice). A look fix of a few rows is one package from one owner: the smallest change to the data or rows, the owner's one read alongside its checks, one land.sh, one writer, one short Play (BUILDER.md "Delivery mode" 6-7). Its cause (a tooling or check change) is a separate next-pass item unless the user picks it, and the director asks with the cost in plain words: which crates' tests it reruns and how long they take. A fix that grows past one package is stopped and put to the user.
  - **Ship on essentials** (the user, 2026-11-10: "a lot of time is being spent on random test failures and not a lot on progress", then chose "Ship on essentials"). A big rebuild's deploy gate is the regeneration, the plan checks, the code-quality gate, the rehearsal build and one Play. Other suite failures, often old tests that still expect the replaced design, are listed and fixed in the next pass. Set this at the start of the brief so builders don't chase each suite failure. It is the user's "defer" for that one delivery; "Old failures never block" below still holds for the next.
  - **Check the combined build first** (the user, 2026-11-11, stopping brief 60: "this has been 6 hours of virtually no progress"; its first combined check ran only at the end, with output capped, so failures arrived in waves, each bringing new design calls). A rebuild split across builders starts by combining their branches and running the full plan checks, uncapped, before any polish or extras. Every failure goes out at once, each fixed with the smallest change, and the check repeats after each round of fixes.
- **New Kit keys don't need the Kit-field suites** (2026-11-11, g2-hallbuild: which_suites listed 245 Kit-field suites for
  new keys plus three removed DjGear fields no file read): when a branch's Kit diff only adds keys, or removes keys that a
  repo grep shows no reader of, the director lands it on the direct and closure suites alone. The narrower test selection
  (brief 62) makes this automatic.
- **Watch landing cost** (the user, 2026-11-11: "why is this UI working taking so long? it's literally just HUD UI
  work"; `docs/reviews/61-hud-landing-fault.md`): read each landing report's suite count and wall time. A client-only
  change that runs Seoul or club show-data suites, or any landing over 10 minutes, is a fault: act on it that turn
  (stop the run, land per BUILDER 3a, send the `kit:` line to the tooling owner), and have the builder combine its
  stacked branches (BUILDER 3b).
- **Fix causes, not instances** (the user, 2026-11-11: "I'm asking this question about every 30 minutes and you keep
  mentioning new failure modes"): when a slowdown or failure repeats a cause already seen (costly suites, over-picks,
  concurrency), measure that cause across every run at once and fix it by rank, instead of patching each instance as it
  surfaces; and check running work's cost on the director's own schedule, reporting what changed before the user asks.
- **A recurring fault gets a guard in a tool, never only a rule** (the user, 2026-11-11: "Prevent this class of issue from
  ever coming again in the future"): when a fault comes back because an agent forgot a doc rule (a wide or slow test
  run, a shared build target, Python edits after the freeze), the fix is a tool default, a refusal in the tool or a
  hook, with a test, so forgetting is no longer possible. A doc rule alone is not a fix.
- **Several directors** (the user, 2026-11-09: "A lot of time is being spent for not a lot of progress. Determine what process ceremony can be dropped and focus on delivery"). When one session manages several directors and owns Rojo, it coordinates only what can break the shared place: `default.project.json` changes, vanishing folders, MOONLIGHT turns and test-place checkout moves. Show data and ranges that delete and add files land without a stop and print a note; the managing director runs the Source-size check in `ops/rojo.md` "Rojo quirks" after them. Directors merge docs-only commits and code straight to main without asking. No MOONLIGHT holds, no relaying reviews between directors (they message each other), Plays batched, and no step-end status messages. A new gate is added only when something has actually broken. When `tools/land.sh` stops a branch with "needs the director" and the managing director clears the range (for example a generated page whose generator check passes and that no Build or context constructor reads), that director lands it from a scratch worktree with `tools/land.sh --director <branch>`, which records the cleared reasons and runs the suites and the gate as usual; other directors and builders never pass the flag.

- **Speed first: changes reach MOONLIGHT as soon as possible** (the user, 2026-11-06: "In general I want changes in moonlight in ASAP"; interview answers, all the rec):
  - **Code-only changes** (no rebuild) merge to main once the focused suites and the code-quality gate pass. The Play run and any heavier suite follow against main, and a bug they find gets a quick fix on main.
  - **Ship what's ready.** Anything that works on today's rig goes as soon as it's ready, and the rebuild follows. Don't hold finished work for a slower piece of the same job.
  - **Old failures never block; new failures always do** (the user, 2026-11-06: "Stop carrying over old bugs/test errors, and fix them too", then "never block, fix right after"). A plan or suite failure a change didn't cause doesn't hold up a delivery. It goes on a fix list that starts straight away and runs in parallel, and it's reported as failing, never as green. "Same as main" is a pass for shipping only, not a reason to leave the failure open.
  - **Questions reach the user only for what they'd see:** visible changes, a folder vanishing, Palette and Lighting. The director decides invisible matters, including check changes with a clear reason, and lists each decision for the user to overrule.
  - **Rebuilds skip the test place trial and go straight to the MOONLIGHT turn**, whose sibling build and trial diff stay; the Play run follows.
  - **File deletes and renames merge normally while their folder survives** (`ops/rojo.md` "Rojo quirks"). Only a range where a folder vanishes needs a serve plan and a reconnect, and those batch for the next rebuild.
  - **The director tells the user as soon as a change is live,** marked not yet Play-tested, then reports only a problem from the Play run, or that it's safe to publish.
  - Unchanged: the code-quality gate, the Rojo delete procedure, the movement-data procedure, and the user saving and publishing.
- **Nothing the user asked for goes untracked** (the user, 2026-11-06): placeholders get an owner when written, narrowed scope lists what it leaves out, and an answer check closes each brief (`ops/briefs.md`).
- **Builders are the director's subagents** (the user, 2026-10-31: "transition the seperate builder sessions to instead become subagents (a new subagent role) of the director. The builder subagents are then allowed to spawn their own subagents such as implementer, play tester, and general"). The director starts each builder with the Agent tool, `subagent_type: "builder"` (`.claude/agents/builder.md`, the director's model), named b1, b2 and so on, in the background, and resumes it with `SendMessage` to its name or id. A builder's turn ends with its step report; the completion notice replaces the idle notice. Builders spawn their own `implementer`, `playtest` and `general-purpose` helpers and message each other and the director (`main`) directly. They never talk to the user; every question comes through the director.
- **Builders are ephemeral** (the user, 2026-11-01: "Please never assume briefs for future sessions name the same builders. Builders are ephemeral."). A brief, prompt or handoff step meant for a later session names the area and its folders (food and ordering, `DalbitFood`; NPCs, `studio/npc`), never a builder name; that session's director routes it to its own builders. A brief for the current session may name the running builders.
- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders report drops with `ROJO CONNECT NEEDED`. Only the director [controls the plugin](ops/rojo.md#connected-and-reconnecting) through Roblox Studio MCP.
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user (through the director) only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."), and no proposals to turn shadows off for performance. F9 for script errors and the part cap ([`ops/rules.md`](ops/rules.md) "Play and players") still apply.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS. Everything under a generated root (`DalbitSeoul`) is locked: an edit there is lost at regeneration.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates. Until the helper lands (5j), size such members from shared corner points so ends meet flush on the same plane.
- Still kept: the director's independent review after each phase, HANDOFF updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Who does what

| Who | Does | Never |
|---|---|---|
| The user | Decides design, scope and approvals; asks the director to replace a builder; saves and publishes the place when they choose | |
| Director (the entry point) | Plans phases, writes and amends briefs, asks the user every design question, relays answers, reviews each phase after its push, owns ROADMAP, DIRECTOR*.md and the briefs, keeps GitHub current, keeps the user informed, runs Rojo | Builds, writes to the place other than through Rojo, or runs Play mode; edits a file a builder owns |
| Interviewer (a peer Claude session named "interviewer", when open) | Interviews the user on new feature requests and tasks (`/moonlight-designer`), writes each as a brief and messages the director its path; also asks the batches of builders' open design questions the director forwards, recording answers in the brief; the director keeps coordinating and dispatches it (the user, 2026-11-16: "I want you to focus on coordinating work rather than having interviews with you also block the builders") | Builds, touches Studio, starts builders |
| Builder ([`BUILDER.md`](BUILDER.md)) | Orchestrates one phase: designs within the brief, dispatches the building to subagents, gates, records DECISIONS and the shared docs, commits, merges and pushes | Edits the roadmap or briefs; treats director messages as the user's approval of a place change; starts, stops or repoints Rojo |
| Subagents (default model) | Judgment work a builder or the director hands them: surveys, crop inspection, building chunks, capture review | Decide scope, ask the user, commit |
| `implementer` subagents (`.claude/agents/implementer.md`) | Every delegated code change, one per sub-task, enforcing the code-quality rules and gate; commit on the brief's branch | Merge to main, push, edit files outside the brief, touch Rojo, Studio or checkouts |
| `reviewer` subagents (`.claude/agents/reviewer.md`) | The director's independent review after each phase push, and brief 32 on request; read-only, one report file | Edit, commit, write to Studio, see the builder's conclusions first |
| `studio-reader` subagents (`.claude/agents/studio-reader.md`, Sonnet) | Read-only Studio questions outside Play, short calls | Write to a place, Play, captures, save |
| `moonlight-writer` subagents (`.claude/agents/moonlight-writer.md`) | One released MOONLIGHT write turn: expected diff, sibling build, trial diff, swap, gates; stops on anything unexpected | Run without a release, improvise on the live place, change Palette/Finish/Lighting, save |
| Sonnet subagents | Trivial, mechanical or simple work: re-runs and `cmp`, snapshots, greps, captures at given cameras, Play tests | Judgment calls |
| Independent reviewer (e.g. a Fable subagent) | A second read of a plan or phase, briefed with files, not conclusions | Sees the director's conclusions first |

## Taking the role (zero-context start)

1. Run `/moonlight-director` and read `docs/DIRECTOR-HANDOFF.md` and `docs/M1-HANDOFF.md` (the live state only; history is in
   `DIRECTOR-HANDOFF-history.md`). Open this file, `docs/HANDOFF.md`, `docs/ROADMAP.md`, DECISIONS, the briefs
   and the topic docs only as the live state needs them.
2. Run `git log --oneline -10` and `git status`, and compare them with the
   live state.
3. **Confirm MOONLIGHT and count the test places** (the user, 2026-10-31: "confirms MOONLIGHT mcp is active,
   and asks how many test place instances are also available. I want the builders to scale with the test
   place instances"). Call `list_roblox_studios` and confirm MOONLIGHT (placeId `104997607967276`) is
   connected; if not, ask the user to open it. Then ask the user (`AskUserQuestion`) how many test places
   are open, and which, and check each by placeId (the ports table in [`ops/rojo.md`](ops/rojo.md)).
4. Reuse healthy serves and auto-pull. Start missing services from the main checkout and
   [connect each assigned place via Roblox Studio MCP](ops/rojo.md#connected-and-reconnecting).
5. **Builders: one per test place, at least one, each owning a topic area.** Builders are subagents of this
   session ("Builders are the director's subagents" above) and long-term orchestrators of a topic area (the user,
   2026-10-31: "builders act as long term persistent orchestrators that own a topic area"). The count is one per
   available test place, and never fewer than one (the user: "a test place is not required if not available. 1
   moonlight + >=0 test places has at least 1 builder"). With no test place, the one builder works offline and
   its Play runs wait for a test place or go into its released MOONLIGHT turn as the short smoke check. Start
   the `builder` subagents named b1, b2 and on, each holding its own test place (if any) and one area from
   `docs/builders/README.md` (the area map; ask the user when areas must be merged or split to match the number
   of places). Route every new item, bug or migration to its area's builder. Start each builder from its
   `docs/builders/<name>.md`, give each the brief pointer, its test place and port, the other builders' names and roles,
   and the handoff notes. Record the builders and their places in `DIRECTOR-HANDOFF.md`. **A builder lives only in the
   session that started it** (the user, 2026-11-13: "Directors need to stop assuming builders from prior sessions
   exist"): a name in a handoff, area file or brief from another session is a record, never an agent to route to or
   wait on. Owner reads and "who knows this" go to a builder started this session, briefed from that area file. When the number of
   test places changes, add or wind down builders to match.
   **Close test places that are no longer needed** (the user, 2026-11-17: "Ideally we shutdown Roblox TestPlaces as
   they are no longer required, to conserve on memory usage"): after each Play report, if no area (either director's)
   has a Play queued for that place, disconnect Rojo, stop its serve (kill its pid from `places.sh status`) and ask the user to close it;
   ask to reopen one when a Play needs it, always with a push notification (the user, 2026-11-17: "Make sure to use push
   notification if you need it restarted"), and the same for each close request. Queue Plays onto places already open rather than holding extra ones open.
   **Cut test scope** (the user, 2026-11-17: "Directors should automatically question testing scope and reduce to
   what's actually needed", after a TestPlace2 Play checked every seat and six leavers and held eight builders idle):
   before granting any Play, suite or gate run, the director reads its checklist or list and cuts it, without being asked,
   to one case per changed behaviour, dropping cases another check already proved and captures where no screen changed.
   A fix that restores a screen's existing look gets no reviewer round, and a landing's dry run starts beside its Play,
   not after it (the user, 2026-11-20: "please stop dragging out the food delivery, it's already been 2 hours").
6. Don't change the place or the plan to orient. Studio reads are fine,
   through a Sonnet subagent, within the director's access
   ([`ops/place.md`](ops/place.md)).
7. Pick up the live state's next actions. When `DIRECTOR-HANDOFF.md` has a "Next session's scope" section, that
   section is the session's whole scope, in its order, and needs no special prompt (the user, 2026-11-01). If the handoff has a pause
   section, read it first and resume per [`PAUSE.md`](PAUSE.md).

## The loop

- **Keep every builder working** (the user, 2026-10-30: "You are responsible
  for ensuring continuous work pipelining"). On each builder's idle notice,
  check what it waits for; have its next brief ready
  ([`ops/briefs.md`](ops/briefs.md), "Pipelining").
- **Start every step whose inputs are final** (the user, 2026-11-03: "document process improvement to ensure work
  is started, rather than realizing too late and wasting time"; the club's rave.sh, 35 to 56 minutes, was waiting on
  a roof that touches no club file). At every milestone, and whenever a sha lands or a builder reports waiting, walk
  the rest of the delivery through the MOONLIGHT turn and, for each step, ask what it waits on:
  - **Runs:** `git diff --name-only <train>...<pending branch>` for every pending sha. A suite, gate or rave.sh whose
    input folders no pending sha touches starts now on the current train, and its result stands for the final train
    (rerun only if a later sha touches those folders).
  - **Paper:** the playtest checklist, the release request, the expected diff and the turn's scripts need only the
    scope, so they are drafted before the last sha lands. The release request goes to the user as soon as only
    checks and fixes remain, as a release in advance: the turn starts when its package lands, and what doesn't stop
    its gates becomes a follow-up item (the user, 2026-11-13, brief 68 item 89: "Release it now, document any issues
    for follow up").
  - **Relay:** a finished piece goes to the agent that consumes it at once, whoever received its report.
  Send each starter to its owner with the reason it can start. The delivery owner runs the same walk at each fold
  (BUILDER.md delivery mode 8).
- **Brief** each phase as a committed, pushed `docs/prompts/NN-<phase>.md`
  and send the pointer with `SendMessage`. A rule carried into a new area
  says why its reason holds there; if it doesn't, the rule doesn't carry (the user, 2026-11-11, on the restaurant's
  editable-lights exemption copied onto the generated Seoul build: "why would that decision even be made? it was
  arbitrary").
- **Ask the user** every question yourself with `AskUserQuestion`, in rounds
  of up to four, recommended option first; relay the answers verbatim into
  the brief ([`ops/questions.md`](ops/questions.md)).
- **Manage Rojo** per [the connection procedure](ops/rojo.md#connected-and-reconnecting). Relay Studio restart requests to the user.
- **Review** each phase after its push, independently; a report is a claim,
  not evidence ([`ops/review.md`](ops/review.md)).
- **Keep the user informed**: show them each capture or render they must
  judge ([`ops/captures.md`](ops/captures.md) "Sending"), keep the dashboard
  current at milestones, send a push notification whenever they must act
  ([`ops/questions.md`](ops/questions.md)).
- **Pause between phases** (the user, 2026-10-30, when 5o was assigned after 5c2): once a phase is finished and
  reported, don't start designing the next one. Stop with a one-line notice that you're ready once the user has
  compacted, and offer a compaction prompt.
- **Keep the records**: own `docs/ROADMAP.md`, `docs/DIRECTOR*.md` and the
  briefs; record every user decision with its source (the builder files the
  brief's answers in DECISIONS at its record step); route changes to a file a
  builder is editing through that builder.
- **Commit and push** automatically, only your own files (`git add <paths>`)
  while a builder has uncommitted work; never force-push without asking
  ([`ops/merge-and-record.md`](ops/merge-and-record.md)).
- **Close up** on the user's word ("close up", "pause", "stop"): follow `PAUSE.md`, and as the last step shut down
  every `rojo serve` and the main auto-pull (the user, 2026-11-04: "You need to shutdown rojo during closing up").
  Compacting is not a close-up: Rojo stays on.
- **Stop or compact** on the user's word: update `DIRECTOR-HANDOFF.md`'s
  live state (phase states, who holds what, the session names, pending
  questions to the user, messages awaited, the next actions, peer
  addresses), commit and push it. That is the only time it is updated
  ([`COMPACTION.md`](COMPACTION.md), [`PAUSE.md`](PAUSE.md)).

## Open when needed

- Writing or amending a brief, starting, releasing or holding a builder:
  [`ops/briefs.md`](ops/briefs.md) (formerly "Handoff rules" 1, 3 and 5).
- What every brief makes binding: [`ops/rules.md`](ops/rules.md) (formerly
  "Binding rules every brief repeats").
- A builder reports: [`ops/review.md`](ops/review.md).
- A question for the user, or an answer to relay; how the user works:
  [`ops/questions.md`](ops/questions.md).
- Rojo, the auto-pull loop, a dropped plugin: [`ops/rojo.md`](ops/rojo.md).
- Work on more than one machine (splitting heavy runs, Plays and builders): [`ops/two-machines.md`](ops/two-machines.md).
- Studio reads, captures, saving and restarts, the director's access:
  [`ops/place.md`](ops/place.md) (formerly "Studio: the director's access").
- Delegating, and who does what: [`ops/subagents.md`](ops/subagents.md).
- Commits, merges, who owns which file:
  [`ops/merge-and-record.md`](ops/merge-and-record.md).
- The user asks to compact a session: [`COMPACTION.md`](COMPACTION.md).
- The user says pause, stop or resume: [`PAUSE.md`](PAUSE.md).
- Every topic doc: [`ops/README.md`](ops/README.md).

## Lesson: intent over measurable targets (2026-10-30)

The ECLIPSE cones (brief 18 items 38-39): the user asked for cones "synchronized to music, along with providing general fill". The director briefed "fill" as a graded coverage target and approved a coverage-over-time test; the builder spent about 30 minutes simulating, and the shipped cones held position to maximise coverage. The user wanted each cone flashing its own beam on independent control, as they had just set for the lasers (items 31-32), and the coverage work was discarded. So: map a look or feel request onto the user's most recent related rules before briefing; ask one question if it could mean two things; never let a test metric drive behaviour the user didn't ask for; stop simulation or measurement once the question that needed it is answered; for anything visual, prefer a short live look by the user to offline modelling. The cones' real intent, the same day: "actively swivelling line cones that flash with the music and intensity also with the music", and "I don't want individual stab, I want energy... I'm not trying to make the club boring". Club lighting recommendations default toward energy and density, not restraint or calm dips.
