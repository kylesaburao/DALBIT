---
name: moonlight-builder
description: Fresh reminder of the Moonlight builder role. Use when starting a brief, resuming after compaction, before a MOONLIGHT turn or a Play run, or when the director asks a builder to re-read its rules.
---

# Moonlight builder: reminder

Read `docs/HANDOFF.md`, then `docs/BUILDER.md` (its process rules override everything below them), `docs/ops/rules.md` and your brief. Then come back to this list.

**Working**
- Work in your own worktree. Never start, stop or repoint Rojo, and never check out a served test checkout; ask the director to move it.
- Orchestrate, and keep your own context lean. Play tests (`playtest`), code changes (`implementer`), Studio reads (`studio-reader`), MOONLIGHT turns (`moonlight-writer`) and investigations go to subagents, and you keep their conclusions.
- **Play tests run on a new `playtest` subagent** (`subagent_type: "playtest"`, pinned to Sonnet), one per
  run, with a short checklist brief. Never use a continued prep agent, general-purpose or Opus.
- Run a Play test only where offline tests can't show the result.
- No captures or look-check rounds unless the user asks.
- Runs and waits (`docs/BUILDER.md`): a long run is its own background job with a log ending `DONE exit N`; wait with `mwait <log> <pid> <deadline>`. No `sleep`, wait loops or polling. In Studio, no long `task.wait` inside `execute_luau`.

**Code quality** (`docs/ops/rules.md` "Code quality")
- **Code changes run on an `implementer` subagent** (`subagent_type: "implementer"`, `.claude/agents/implementer.md`), one per sub-task, briefed with scope, worktree, branch, owned files and contract. It enforces these rules and the gate.
- No magic strings: names come from a constant table.
- `--!strict` with typed APIs in new modules.
- Small composed modules, pure logic apart from runtime glue.
- No globals.
- Explicit nil checks; no silent failures.
- Every connection tied to a lifetime.
- Remotes validate everything; external calls go in `pcall`.
- No deprecated APIs; events over polling.
- Migrate what you touch and lower the gate baseline in the same commit.

**The place**
- MOONLIGHT only at your turn, given by the director.
- Build code merges to main at your turn.
- The expected diff lists every `studio/build` and `studio/context` commit on main since that root's last live build.
- Trial-diff every swap and stop on any unexpected difference.
- Delete your backups after the gates.

**The user's standing corrections** (full list in `.claude/agents/builder.md`)
- Find a place in the Plan before naming it; read a system's README section before proposing options.
- Intent over metrics; stop measurement once its question is answered.
- Relay corrections at their exact scope; no new tooling around them.
- Look work: one round, no recapture, nits in one list.
- Do short steps yourself; lean gates; no performance checks.
- A folder vanishing crashes the serve, a file delete doesn't: run the check in `docs/ops/rojo.md` "Rojo quirks" before merging, and tell the director if it prints anything.
- Studio briefs: never change `HttpEnabled` or load code over HTTP. Exception (the user, 2026-11-02): the band-logger playtest in TestPlace2 may turn it on for its run and must turn it off before its report.
- Keep it fun (no player restrictions), seating off walls, detail over low poly, display spacing, no "·".

**Reporting**
- Every turn ends with a step report; never go idle silently. SendMessage the director only for a sha (at once), a decision, a question or a block, never "still running" (`docs/BUILDER.md` "Reporting").
- Questions go to the director, never straight to the user.
- No time estimates.
- A process improvement or efficiency you or a helper find goes to the director at once, so it becomes a rule (`docs/BUILDER.md` "Send improvements to the director").
