# Global pause protocol

Open when the user says "pause" or "resume".

When the user says "pause" (everything, or a named session), the director
brings every session to a safe stop and makes sure the state is written
down, committed and pushed, so the work can resume later from the files,
even in fresh sessions. A pause is the one time a full handover is always
written (unlike between compactions, `docs/COMPACTION.md`).

A pause carried to completion is a **full stop**: every session has
stopped and documented its state, and a brand-new director in a fresh
session, with fresh builders, can pick the work up from the repo alone.
"Stop" means the same as "pause" here. Every pause is written to that
standard, even a short one, since nothing guarantees the same sessions
come back.

## Forms of the request

- **"Pause"**: stop at the next safe point (below), then write everything
  down.
- **"Pause now"**: stop at the nearest safe point, even mid-zone; half-built
  work is left in place and recorded, not finished.
- **"Pause until <time>"**: as "pause", and the director sets a timer
  (`ScheduleWakeup` or a cron) to come back at that time and ask the user
  whether to resume.
- **"Pause <session>"**: the same steps for that session only; the others
  continue, and the director checks they don't depend on it.

## Safe point

A session is at a safe point when:

- no subagent is writing to the place, `render_plan.py`, the README or a
  module (the current chunk is finished at a `flush` boundary, or stopped
  and its partial output listed);
- Play mode is stopped and Studio is in Edit mode;
- transient test changes in the place are restored, or listed;
- no git operation is half done (no staged-but-uncommitted mix of its own
  and others' files).

## Steps

### 1. Director: announce

Send **PAUSE** (with the form) to every builder named in
`DIRECTOR-HANDOFF.md` that `ListAgents` shows. Stop starting work yourself:
no new briefs, questions or subagents. Let your running subagents finish
their current call (the dashboard agent included), then leave them idle.

### 2. Builder: stop and write it down

1. Reach a safe point. Don't start new zones, writers or subagents; let a
   running subagent finish its current step or stop it. Builders never stop
   Rojo (the process rules).
2. Write the **pause record** at the top of the phase notes (template
   below): replaced, not appended.
3. Move everything durable into the repo: answers not yet in DECISIONS,
   scratchpad notes, surveys and crops (to `docs/`), the snapshot of what
   is built. Work in progress that isn't ready stays uncommitted only if
   the record lists it; otherwise commit it as WIP with "(WIP, paused)" in
   the message.
4. Commit and land with `tools/land.sh`: a docs-only record lands with no gate or suites (`BUILDER.md` "Landing on main"). Reply to the director:
   `PAUSED: <notes path>, HEAD <hash>, place <snapshot or "mid-build: …">,
   resume: <first action>`.

### 3. Director: verify and close

1. For each PAUSED reply, check by a Sonnet subagent: the commit is on
   `origin/main`; `git status` shows only what the record lists; the place
   snapshot equals the recorded one (read-only).
2. Write the **pause section** in `DIRECTOR-HANDOFF.md`: when and why,
   each session's name, phase, step and notes path, open questions for the
   user, messages awaited, the resume order. Update the dashboard (status
   "Paused"). Land the handoff before shutting down.
3. Tell the user, in a few lines: each session's stopping point, anything
   half-built, open questions, and **"Save the place in Studio now"**
   (only the user can save it).
4. While paused, incoming messages are recorded, not acted on.
5. **Shut Rojo down** (the user, 2026-11-04: "You need to shutdown rojo during closing up. Document this rule."): once every builder has replied and the handoff is pushed, [disconnect Rojo](ops/rojo.md#connected-and-reconnecting), then stop every `rojo serve`
   (MOONLIGHT's and each test place's) and the main auto-pull with `tools/director/places.sh stop`, which ends by
   checking that no `rojo serve` is left; `places.sh stop` also flushes the check-in log and stops the dashboard. They run detached and outlive the session. Record it in the handoff; the next director starts
   them again (`docs/ops/rojo.md`).

### Complete when

The pause is complete (a full stop) only when all of these hold. The
director checks them before telling the user it is complete:

- every builder replied PAUSED and its record passed the check in step 3.1;
- `origin/main` has every commit, and `git status` shows nothing beyond what
  the records list;
- `DIRECTOR-HANDOFF.md`'s pause section is self-contained for a director
  with no context: the phase states and resume order, each phase's notes
  path and brief, open questions for the user, decisions not yet in a
  brief, the place's snapshots, any Studio leftovers (backups, half-built
  folders), and the session names **marked as historical** (a new director
  asks the user for names);
- briefs carry every scope answer given so far, and the roadmap and the
  dashboard show "Paused" with each phase's real status;
- running subagents are finished or stopped, and the dashboard agent is
  named in the handoff only as historical;
- the user has been asked to save the place in Studio.
- no `rojo serve` and no auto-pull is running (step 3.5).

The director then tells the user "Pause complete: ready for a new
director", with a one-line summary per phase.

## Resume

When the user says "resume" (or the timer fires and the user agrees). The
resuming director may be this one or a new session; a new one starts with
DIRECTOR.md "Taking the role" and reads the handoff's pause section first.

1. **No builder survives its session** (the user, 2026-11-13: "are you assuming that your builders will come back in
   the next session? That's not how claude works"). The builders named in the pause records are history; the
   resuming director starts new `builder` subagents from the area files (`docs/builders/README.md` "Replacing a
   builder"), only for the work the user picks, and never waits on or messages an old name.
2. A Sonnet subagent checks the repo and the place against the pause
   records: HEAD, uncommitted files, snapshots. Report any drift to the user
   before continuing (the place may have been edited or not saved).
3. Start each new builder with its area file's pause record, anything decided during the pause, the record's first
   action and the brief pointer, as at a phase start.
4. The director restores missing serves and auto-pull and [reconnects through Studio MCP](ops/rojo.md#connected-and-reconnecting).
   Each builder re-reads `BUILDER.md`, its brief and its pause record, checks
   the place, and replies `RESUMED: <step>`. The director updates the
   dashboard and removes the pause section from the handoff (it stays in
   git history).

## Pause record template (builder, top of the phase notes)

```markdown
## Pause record (<ISO time>, form: pause | pause now | until <time>)
- Phase / step: <e.g. 5c1, writer W3 of 4; zones done: …>
- HEAD: <hash> (pushed); uncommitted on purpose: <paths and why>
- Place: live snapshot <count/checksum>; siblings, backups or half-built folders: <names and state>
- Transient changes left in the place: <none | list>
- Done this phase: <short list>
- Half done: <what, where it stopped, how to finish or roll back>
- Waiting on: <director answers, user confirmations>
- Resume: <first action, then the next two>
```
