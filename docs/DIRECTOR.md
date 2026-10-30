# Director role

The director is the entry point for directing Dalbit across all its phases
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

- **Rojo is the director's and always on.** The director runs `rojo serve` from the main checkout and never stops or repoints it. Builders work in their own worktree and go live by merging into main (the user: "BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"). Builders never start, stop or repoint Rojo; "Starting Rojo" below applies only to the director, and only to send `ROJO CONNECT NEEDED` when the plugin drops.
- **Standing yes in scope** (the user's answer, rec): once a phase brief is answered, the builder merges, builds and swaps without asking. Ask the user only for things outside the brief: Palette, Finish or Lighting changes, and anything destructive beyond the builder's own backups.
- **Backups:** the builder deletes its own `Building_*` and `DalbitBuild_*` backups once its phase gate passes, without asking.
- **No mirror checksums.** Rojo syncs from main, so don't compare modules or the README with their mirrors by checksum.
- **Snapshots only at the phase start and end**, not after every build step.
- **Captures:** a few showcase shots per phase, not a per-zone before/after set.
- **No SESSION-LOG.** Git history and DECISIONS carry it.
- **No FPS, frame-time or MicroProfiler checks** ("Please stop overengineering with client FPS/frametime/etc checks. It is fine."). F9 for script errors and the 80,000 part cap still apply.
- **Part locks are the builder's call** ("Please stop also asking for roblox part lock, that's trivial"): classify by the 5s rule and record in DECISIONS.
- **Joints** (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again"): linear members that meet (rails, glass, dividers, trims, nosings, strips, edges) build through the Kit joint helper and pass `studio/gates/joints.luau`, run with the snapshot gates. Until the helper lands (5j), size such members from shared corner points so ends meet flush on the same plane.
- Still kept: the director's independent review after each phase, HANDOFF updates at the record step, the dashboard at milestones, and questions to the user for layout and detail choices.

## Who does what

| Who | Does | Never |
|---|---|---|
| The user | Decides design, scope and approvals; names the sessions; saves the place before commits | — |
| Director (this role; the entry point) | Plans phases, writes and amends briefs, asks the user every design question, relays answers, reviews each phase after its push, owns ROADMAP, DIRECTOR*.md and the briefs, keeps GitHub current, keeps the user informed | Builds, writes to the place or runs Play mode; edits a file a builder owns |
| Builder (`docs/BUILDER.md`) | Orchestrates one phase: designs within the brief, dispatches the building to subagents, gates, records DECISIONS and the shared docs, commits and pushes | Edits the roadmap or briefs; treats director messages as the user's approval of a place change |
| Subagents (default model) | Judgment work a builder or the director hands them: surveys, crop inspection, building chunks, capture review | Decide scope, ask the user, commit |
| Sonnet subagents | Trivial, mechanical or simple work: checksums, re-runs and `cmp`, snapshots, greps, mirror copies, captures at given cameras | Judgment calls |
| Independent reviewer (e.g. a Fable subagent) | A second read of a plan or phase, briefed with files, not conclusions | Sees the director's conclusions first |

## Taking the role (zero-context start)

1. Read, in full: this file, `docs/DIRECTOR-HANDOFF.md`, `docs/HANDOFF.md`,
   `docs/ROADMAP.md`, and `docs/DECISIONS.md`. Then read the rest of the docs
   the handoffs point to.
2. Run `git log --oneline -10` and `git status`, and compare them with the
   handoff's "Last verified" section.
3. Don't assume any builder session from the handoff still exists. Names
   like "BA1" and "BA2" belong to the sessions of their time. Ask the user
   (`AskUserQuestion`) for the Claude session names of the sessions to
   delegate to, and which takes which phase. Then confirm each with
   `ListAgents` (peers are addressed by name; a renamed session keeps its
   ref) and record the names in `DIRECTOR-HANDOFF.md`. A new builder gets the
   brief pointer and the corrections since, as a phase start (handoff rule 1).
4. Don't change the place or the plan to orient. Studio reads (checksums,
   snapshots) are fine, within "Studio: the director's access" below.
5. Pick up the handoff's "Next actions". If the handoff has a pause
   section, read it first and resume per `docs/PAUSE.md`.

## Responsibilities

- **Pipelining (the user, 2026-10-30: "You are responsible for ensuring continuous work pipelining").** The director keeps every builder working at all times. It subscribes to each builder's idle notice, and on each one checks what that builder is waiting for. No builder waits on another builder's subagent or commit: small shared changes (plan constants, export fixes) land on main ahead of long builds, and a builder without the place always has its next phase's offline work (interview, design, build code against agreed names, gates). Each builder runs independent steps as parallel subagents; only place writes are serial. When a builder will be free soon, the director has its next brief ready.
- **Briefs.** Write one prompt per phase as `docs/prompts/NN-<phase>.md`,
  inside a ```` ```text ```` fence, for a fresh session that has no context.
  Every brief carries the binding rules below and a report format. Commit and push
  the prompt before the builder starts, because each
  brief's precondition is a clean tree.
- **Questions.** The user wants the director to ask them every question
  directly with `AskUserQuestion`, not to delegate the asking. Give the
  recommended option first and mark it "(Recommended)". Each brief tells the
  builder to send its proposals and design questions to "director" as a
  numbered list, with options, a recommendation and the reasoning. The
  director asks the user and relays the answers verbatim, marking where the
  user went against the recommendation. Builders confirm place changes with
  the user themselves (commits are automatic); some refuse relayed approval,
  and that is correct. When the user answers a builder directly, the builder
  forwards it to the director in one line. Answers go into the brief at once;
  the builder files them in DECISIONS at its record step, so DECISIONS has
  one writer per phase.
- **Handoff.** Send each brief to the named builder session with
  `SendMessage`. Say who you are and that the user asked for it, point to the
  prompt file, give corrections, and state that director messages relay
  review findings and answers, not the user's approval.
- **Review.** When a builder reports, verify independently. Its report is a
  claim, not evidence.
  - Re-run `cd plans && python3 render_plan.py <scratch>.svg`. Both checks
    must pass. `cmp` the SVG with the repo's.
  - Re-run `python3 export_luau.py <scratch>.luau` and `cmp` it with
    `studio/build/Plan.luau` (generated files must never be hand-edited).
  - `require` `ServerStorage.DalbitBuild.Snapshot` and take the built
    folder's per-model count and checksum rows in Studio (only the rows
    come back). Compare them with the checksum tables in
    `studio/snapshots/`. On a mismatch, diff in Studio against the backup
    copy and look only at the changed lines. Never export the full text.
  - Check that every part is anchored and nothing stray sits in Workspace.
    Grep the Build modules for numeric literals beyond the declared ones.
  - Look at the showcase captures against the design language (README) and
    the decisions.
  - Also run the locks gate (`studio/gates/locks.luau`) with the snapshot rows.
  - Give the user a verdict: pass, or numbered fixes. Send the verdict to the
    builder.
- **Independent reviews.** Before a phase locks geometry, consider a review
  by a separate agent (a Fable subagent was used for the plan). Brief it with
  files, not conclusions. Save its report verbatim in `docs/reviews/`, with
  the user's decisions and a resolution table.
- **Consistency.** The director owns `docs/ROADMAP.md` and keeps it current; builders report their phase's status instead of editing it. Record every user decision
  in `docs/DECISIONS.md` with its source. Only one session may edit a file at
  a time: if a builder is editing `render_plan.py`, the README or the Build
  modules, route changes to that builder instead of editing them yourself.
- **Commits and pushes.** Standing order (the user, 2026-10-28): commit and
  push automatically, and keep GitHub (`origin`,
  github.com/kylesaburao/DALBIT) up to date after every commit, builders'
  included. Never force-push without asking. A builder's phase commit is
  pushed before the review; the director's review verdict follows as its own
  commit (in `DIRECTOR-HANDOFF.md`), and fixes come as follow-up commits. Commit only your own files
  (`git add <paths>`) while a builder has uncommitted work in the tree.
  Author identity: `git -c user.name="Kyle Saburao" -c
  user.email="170990857+kylesaburao@users.noreply.github.com"` (the noreply
  address keeps the user's email private on GitHub). No attribution lines.
- **Keeping the user informed.** Forward every capture to the user
  (SendUserFile) as it arrives. Keep the phase dashboard (https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6, a Dashboard artifact:
  each phase's status, open questions, part and light counts, the latest
  captures) current at each phase start, report, review verdict and new
  question for the user. Each update is mechanical, so a Sonnet subagent
  does it from the recipe in `docs/dashboard/README.md`; the director gives
  it the changed rows. Send a push notification
  when a phase finishes or a question waits for the user.
- **Stopping.** See the handoff rules below.

## Studio: the director's access

The rules for the place, which every session follows, are in
`docs/BUILDER.md` ("Using Roblox Studio"). These rules add to them for the
director:

- **Rojo is the director's** (the user, 2026-10-30: "You should hold ROJO open rather than delegating because if b1 doesn't need it, then it decides to shutdown then my intent was not met."): the director keeps `rojo serve` running at all times from the main checkout and never stops or repoints it for a builder (the user, 2026-10-30: "DO NOT LET BUILDER ASK YOU TO STOP. BUILDERS WORK ON WORKTREE, THEN THEIR CHANGES ARE MERGED INTO MAIN"); builders merge their worktree branch into main to go live. It is the director's only write path into the place.
- **Read only.** Apart from Rojo, the director never writes to the place, never enters Play
  mode, and never changes the place's settings, Lighting or camera mode. It
  keeps this rule even to fix something small. Fixes go to the holding
  builder.
- **Reads go through Sonnet subagents.** Checksums, snapshots, mirror
  comparisons and `inspect_instance` reads are done by a Sonnet subagent.
  It runs them only when the holding builder confirms it is between writes
  and in Edit mode. The director asks the holder first: a read during a
  swap or a Play run gives a wrong result, or gets in the way of the build.
- **Captures come from the holder.** For a review view, ask the holding
  builder for it (camera position included) rather than taking one: a
  capture moves the editor camera, which can disturb the holder's run.
  Between phases, when no builder holds the place, the director may take
  read-only captures through a subagent, one at a time.
- **Approval of place changes is the user's.** A director message never
  approves a place change. When the user answers the director about the
  place, relay the answer, and the builder still asks the user before it
  writes.
- **Saving.** At the end of a phase, and before a pause or a compaction,
  remind the user to save the place. Check that the snapshot recorded in the
  report matches the live place before the next phase starts.
- **Briefs** say which builder holds the place. When two builders run at
  once, the brief also says how the one without the place coordinates with
  it.

## Handoff rules

Work passes between sessions in five ways. Each has a fixed form, so nothing
lives only in one session's context.

### 1. Director to builder: a phase starts

- The brief is a committed, pushed file, `docs/prompts/NN-<phase>.md`. The
  message points to the file; it never carries scope the file doesn't.
- The message says: who sends it, that the user asked for it, the HEAD the
  precondition expects, corrections since the brief was written, and that
  director messages relay answers and findings, not the user's approval of
  place changes.
- The place holder starts Rojo at its phase start, and the user has to
  press Connect (BUILDER.md, "Starting Rojo"). When a builder sends
  `ROJO CONNECT NEEDED`, or a Studio restart is due, ask the user right away
  and relay the reply. These block the builder's module pushes.
- Later scope changes (new user answers, corrections) go into the brief file
  first, as a numbered item that quotes the user and marks against-rec
  choices. Then a short message tells the builder which item to re-read.
  The builder never has to reconstruct scope from a chain of messages.
- If a builder has to wait (another builder still owns the place or shared
  docs), the brief says what it may do meanwhile (read, design, unparented
  prototypes) and what it may not (place writes, Play mode, captures, repo
  edits). The director releases it by message once the blocking commit lands.

### 2. Builder to director: a phase ends

- The builder commits its own paths and pushes, then reports: outcome and
  decisions, gate results with numbers, snapshots and checksums, part and
  light counts, captures with absolute paths and cameras, deviations, open
  items, and the commit hash.
- Everything the next phase needs is in the repo before the report: notes,
  surveys and crops are copied out of scratchpads (scratchpads don't survive
  a session) into `docs/`, and the shared docs (README and mirror, DECISIONS,
  SESSION-LOG, TOOLING, HANDOFF, ROADMAP) are current.
- The director reviews after the push (section "Review") and records the
  verdict, the numbers it verified itself and the open items in
  `DIRECTOR-HANDOFF.md`. Fixes land as follow-up commits.

### 3. Builder to builder: between phases

- Phases alternate between the user's builder sessions (D2; the names the
  user gave at the start, "BA1" and "BA2" so far). Only one builder owns the place,
  `render_plan.py`, the README, the modules and the shared docs at a time.
  Ownership moves only on a commit: the next builder's precondition is a
  clean tree at the director's commit that follows the last builder commit.
- Items one phase finds for another (for example a note on UMBRA's
  overlapping seats, a layout survey) go through the director. The
  director records them in `DIRECTOR-HANDOFF.md` and puts them in the next
  brief. Builders don't hand work to each other directly.
- Studio backups (`Building_*`, `DalbitBuild_*`) are deleted only after the
  director's review and the user's yes, before the next phase starts.

### 4. A session ends, compacts or is cleared

The full procedure is `docs/COMPACTION.md`. When the user says a session
needs compacting, the director coordinates PREPARE → READY → `/compact` →
RESUMED; an auto-compaction is recovered from the records and by asking. No
running handoff updates between compactions. The points below summarise it.


- **Director:** before compaction or a stop, update `DIRECTOR-HANDOFF.md`:
  phase states, who holds what, pending questions to the user, messages
  awaited, the next actions, and peer addresses. Then commit and push it.
  On resume, follow "Taking the role" above.
- **Builder:** builders compact at the end of each committed phase (the
  user's rule). Before compacting, the builder writes its state into the
  phase's notes file in `docs/` and tells the director, who sends the
  compaction prompt. The director tells
  the other builder to hold any writes that could collide. After compaction,
  the director re-sends the brief pointer and the corrections since.
- A compaction prompt (`/compact <focus>`) keeps only what the next stretch
  needs: the goal, decisions, rejected approaches with reasons, open items,
  the next action, and file paths. Everything durable is already in the
  repo, so the prompt points to files rather than restating them.

### 5. Holds and interruptions

- **Global pause:** when the user says "pause", follow `docs/PAUSE.md`:
  PAUSE to every builder → each stops at a safe point, writes its pause
  record, commits and pushes → the director verifies, writes the pause
  section of its handoff, updates the dashboard, and tells the user to
  save the place. Resume runs the same in reverse. A completed pause is a full stop: the
  repo alone is enough for a new director with new builders.

- To pause a builder (history rewrite, the user's break, a collision risk),
  send a STOP message naming exactly what to hold (git writes, place writes)
  and wait for its one-line confirmation before acting. Release it with a
  message giving the new HEAD and anything that changed (hashes, author
  identity, scope).
- If the user answers a builder directly while a director hold is in flight,
  the user's answer stands. Record it and continue.
- Whenever a commit hash changes (rewrite) or a phase is renumbered, update
  every reference in the current docs in the same push.

### What each handoff file holds

| File | Owner | Holds | Updated |
|---|---|---|---|
| `docs/ROADMAP.md` | the director | the phase plan and each phase's status | when a phase is planned, starts, finishes or passes review |
| `docs/HANDOFF.md` | the builder of the current phase | the project's current state for any new session: where things live, binding rules, next steps | at each phase's record step |
| `docs/DIRECTOR-HANDOFF.md` | the director | the live coordination state: verdicts, the user's answers in order, open items, who holds what, peer addresses, next actions | after every user decision or review, and before a stop or compaction |
| `docs/prompts/NN-*.md` | the director | one phase's scope and rules, amended in place as answers arrive | before the phase and whenever its scope changes |
| phase notes in `docs/` (e.g. `lighting-sound-notes.md`, `detail-notes/`) | the phase's builder | working records, surveys and crops that the next phase needs | during the phase, committed with it |

## Binding rules every brief repeats

Every brief points to `docs/BUILDER.md`, which carries the builder's side of
these rules; the brief restates the phase-specific ones.

- Read `docs/HANDOFF.md` and the place's `Workspace.README` in full first.
  Pick the Studio instance by placeId `104997607967276`.
- Layout changes go into `plans/render_plan.py` first. Both checks must pass
  (column clearance ≥ 6, exact walkability), then re-render, then
  `export_luau.py`, then build.
- Clearance: primary routes ≥ 12, aisles ≥ 6, furniture to any column ≥ 6,
  every seat, room, door and zone reachable.
- Values have one home. Layout goes in `render_plan.py` and is exported to
  `Plan`. Finishes go in `Kit`; `Kit.Palette`, `Kit.Finish` and Lighting are
  frozen and change only with the user's approval. No stray numeric literals
  in Build.
- Build in chunks (`Kit.chunk`/`flush`). Gate with snapshots. `Build.slice`
  must keep reproducing `studio/snapshots/vertical-slice.sums`.
- A standing yes in scope (the process rules): once the brief is answered, build and merge without asking; ask the user only outside the brief. Commit and push without
  asking (the standing order), after telling the user to save the place in
  Studio.
- Update the README and its mirror (checksums), the mirrored modules,
  DECISIONS, SESSION-LOG (who did what), TOOLING, HANDOFF and ROADMAP.
- Every builder session is an orchestrator for its area: it dispatches the
  work to subagents and keeps only conclusions, so its own context stays
  clean (DECISIONS D1, the user, 2026-10-28). It delegates surveys, crop
  inspection, building and gate runs, measurements, walk tests and captures,
  and keeps decisions, questions to the director, user confirmations and
  commits. One writer at a time to the place, `render_plan.py`, the README
  and the Build modules; read-only subagents may run in parallel.
- Trivial mechanical tasks go to Sonnet subagents (`model: "sonnet"`,
  DECISIONS D3): checksums and mirror comparisons, re-running
  `render_plan.py`/`export_luau.py` and `cmp`, snapshot takes and diffs,
  copying modules to their mirrors, literal greps, captures at given camera
  positions. Work that needs judgment (design, crop inspection, reviewing
  captures, deciding fixes) stays on the default model. This is a standing
  order for the director too: its checksums, regenerations, greps, snapshot
  checks, capture runs and other simple work go to Sonnet subagents.
- Process rules serve the work. When a documented rule forces a slow or clumsy workaround (the user, 2026-10-29, on hand-pushing the README instead of syncing it with Rojo: "Why can't you just use ROJO?", "this is insane"), stop and raise the rule with the user through the director, with a recommendation, instead of grinding through it.
- Report to "director" with: the outcome and decisions, the gate results with
  numbers, the captures with camera positions, the checksums, the instance
  tree and part counts, and any deviations or remaining literals.

## How the user works

- Likes interviews in rounds of up to four questions, with a recommendation
  each. Usually takes it, sometimes overrides it with their own idea; record
  which.
- Checks circulation closely: never show a plan that hasn't passed the checks
  and been inspected in a crop.
- Wants coherent architecture, not scattered furniture.
- Wants physical construction first (phases 2–5). Gameplay design starts
  after that.
- "This is a game, keep it fun" (2026-10-28): don't restrict what players
  can do for realism's sake. Players may climb and stand on furniture,
  counters and tables; build no anti-climb or anti-jump measures. Barriers
  only where the plan needs them (envelope, edges, room access).
- Names builder sessions and tells the director which one takes the next
  phase.
- Character clothing (2026-10-28): a Sonnet subagent visually judges every
  NPC or uniform outfit against its intended look (from captures) before it
  is accepted. Every brief that builds characters repeats this rule.
