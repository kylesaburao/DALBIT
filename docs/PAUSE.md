# Global pause protocol

When the user says "pause" (everything, or a named session), the director
brings every session to a safe stop and makes sure the state is written
down, committed and pushed, so the work can resume later from the files,
even in fresh sessions. A pause is the one time a full handover is always
written (unlike between compactions, `docs/COMPACTION.md`).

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
   running subagent finish its current step or stop it.
2. Write the **pause record** at the top of the phase notes (template
   below): replaced, not appended.
3. Move everything durable into the repo: answers not yet in DECISIONS,
   scratchpad notes, surveys and crops (to `docs/`), the snapshot of what
   is built. Work in progress that isn't ready stays uncommitted only if
   the record lists it; otherwise commit it as WIP with "(WIP, paused)" in
   the message.
4. Commit and push. Reply to the director:
   `PAUSED: <notes path>, HEAD <hash>, place <snapshot or "mid-build: …">,
   resume: <first action>`.

### 3. Director: verify and close

1. For each PAUSED reply, check by a Sonnet subagent: the commit is on
   `origin/main`; `git status` shows only what the record lists; the place
   snapshot equals the recorded one (read-only).
2. Write the **pause section** in `DIRECTOR-HANDOFF.md`: when and why,
   each session's name, phase, step and notes path, open questions for the
   user, messages awaited, the resume order. Update the dashboard (status
   "Paused"). Commit and push.
3. Tell the user, in a few lines: each session's stopping point, anything
   half-built, open questions, and **"Save the place in Studio now"**
   (only the user can save it).
4. While paused, incoming messages are recorded, not acted on.

## Resume

When the user says "resume" (or the timer fires and the user agrees):

1. If sessions changed (cleared, compacted, new names), ask the user for the
   session names (DIRECTOR.md "Taking the role").
2. A Sonnet subagent checks the repo and the place against the pause
   records: HEAD, uncommitted files, snapshots. Report any drift to the user
   before continuing (the place may have been edited or not saved).
3. Send each builder **RESUME**: its notes path, anything decided during the
   pause, and the first action from its record. A fresh builder session gets
   the brief pointer as at a phase start.
4. Each builder re-reads `BUILDER.md`, its brief and its pause record, checks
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
