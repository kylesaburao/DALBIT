# Compaction protocol

Open when the user asks to compact a session, or after an auto-compaction.

Long sessions (the director and the builders) lose quality as their context
grows ("context rot"), and Claude Code may auto-compact a session without
warning. This protocol keeps every session ready to compact at any moment, and
gives a fixed procedure when the user asks for one.

The focus is the user's request: "I need to compact <session>". The
director coordinates it so the session hands over its state first.

## 1. Between compactions: keep it light

Don't keep a handoff file updated after every step; that spends the token
budget it is meant to save. The normal records are enough: briefs carry
scope, DECISIONS and the phase notes carry what a phase records anyway, and
commits carry the work. The state handover happens when a compaction is
requested (section 3). An unplanned auto-compaction is recovered from those
records plus questions (section 4); a little rework there is cheaper than
constant upkeep.

## 2. When to compact

The user checks token usage (`/context` in the session) and decides. Guide
figures, for the user's call:

| Session | Consider compacting | Compact now |
|---|---|---|
| Director | ~300k tokens | ~500k, or answers start missing earlier decisions |
| Builder | at each committed phase end (BUILDER.md) | ~400k mid-phase, at the next safe point |

Signs of rot, whatever the size: re-asking settled questions, forgetting a
standing rule, citing old values or hashes, contradicting the brief.

## 3. A requested compaction (the user asks for it)

### Builder

1. The user tells the director (or the builder directly) which session to
   compact.
2. The director sends the builder **PREPARE TO COMPACT**.
3. The builder reaches a **safe point**:
   - no subagent mid-write to the place, `render_plan.py`, the README or a
     module (finish or stop the current chunk at a `flush` boundary);
   - no Play mode running; Studio left in Edit mode;
   - transient test changes in the place restored, or listed in the state.
4. The builder writes its state into its phase notes (template in section
   5), commits and pushes, and replies to the director: `READY: <notes
   path>, HEAD <hash>, place <snapshot count/checksum or "mid-build: …">`.
5. The director writes the `/compact` line (section 6), sends it to the
   user, and tells the other builder whether to hold anything meanwhile.
6. The user runs `/compact <line>` in the builder's session (or clears it).
7. **Resume:** the builder re-reads `BUILDER.md`, its brief, and the state
   it wrote; checks `git log -1`, `git status` and the place (snapshot or
   the folders it named); then replies to the director `RESUMED: <step>,
   <any mismatch>`. The director replies with anything sent or decided while
   it was compacting.

### Director

1. Tell the builders **DIRECTOR COMPACTING**: keep working within the brief,
   hold questions and reports, and send them again after the resume message.
2. Update `DIRECTOR-HANDOFF.md`: phase states, who holds what, the session
   names in use (the user's names), pending questions to the user, messages
   awaited, the dashboard agent's name, the next actions. Commit and push.
3. Write the `/compact` line (section 6) and give it to the user.
4. After the resume: follow "Taking the role" in `DIRECTOR.md` (it restarts
   Rojo and the auto-pull loop, [`ops/rojo.md`](ops/rojo.md)), but skip
   asking for session names if the handoff lists them from this same
   session and `ListAgents` still shows them. Then message each builder:
   `DIRECTOR RESUMED: send anything queued since <time>`.

## 4. After an unplanned auto-compaction

The session notices it lost detail (the summary says it continued from a
previous conversation).

- **Builder:** stop starting new place writes. Re-read `BUILDER.md`, the
  brief and its phase notes. Check the place: the last snapshot and any
  half-built sibling folder. Tell the director:
  `AUTO-COMPACTED: last recorded step <…>, place <matches | differs: …>`.
  The director re-sends the corrections given since the brief's last
  amendment.
- **Director:** re-read `DIRECTOR.md`, `DIRECTOR-HANDOFF.md`, `ROADMAP.md`
  and the current briefs; check `git log`; ask each builder for its live
  state; ask the user only what the files can't answer.
- Anything that was lost (a reply never sent, an answer never recorded) is
  re-asked, never guessed.

## 5. Builder state template

Written at PREPARE TO COMPACT, at the top of the phase notes (e.g.
`docs/detail-notes/5c1.md`); replaced, not appended, each time:

```markdown
## Live state (updated <ISO time>)
- Phase / step: <e.g. 5c1, W3 furniture families, 2 of 4 zones built>
- HEAD: <hash>, pushed: <yes/no>; uncommitted: <paths>
- Place: <live Building snapshot count/checksum>; siblings or backups: <names>
- Done this phase: <short list, with snapshot lines per step>
- In progress: <what, which subagent, which files>
- Waiting on: <director answers, user confirmations>
- Answers received not yet in DECISIONS: <quoted>
- Next action: <one line>
```

## 6. The /compact line

Use the `write-compact-prompt` skill (Harness). One line, about 120 words:
the goal, decisions, rejected approaches with reasons, open items, the next
action, and the paths of the files that hold the state (the brief, the notes,
`DIRECTOR-HANDOFF.md`). Point to files; don't restate them. The compacting
session's own files and memory are restored automatically, so leave them out.

A director's `/compact` line ends by telling the resumed session to invoke `/moonlight-director` first (the user,
2026-11-11), so the role's rules are reloaded before it acts; a builder's names `/moonlight-builder` the same way.
