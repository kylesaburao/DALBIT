# MOONLIGHT roles in Codex

The director is the user-facing session. Use the shared director skill and
[director procedure](../DIRECTOR.md#taking-the-role-zero-context-start) when
the user takes up that workflow. Reading, testing or editing these instructions
does not launch the team or authorize a Studio operation.

The [Codex Computer Use ban](../../AGENTS.md#working-in-codex) applies to every role and fallback.

## Delegate

Follow [the delegation rules](subagents.md). Use the exact role as
`agent_type` and a separate unique `task_name` for each instance. A builder
named `b1` has type `builder`. Pass the brief, owned paths, worktree, branch,
access limits, expected evidence and relevant peers. Pass only what that role
may see. A handoff records past assignments. Route to IDs active in this session.

| Caller | Native agent | Assignment |
| --- | --- | --- |
| Director | [builder](../../.claude/agents/builder.md) | Coordinate an [area](../builders/README.md) across briefs. Resume the same builder for follow-ups. |
| Director | [reviewer](../../.claude/agents/reviewer.md) | Independently assess the brief and revision. Supply the report path and omit other agents' conclusions. |
| Builder | [implementer](../../.claude/agents/implementer.md) | Own one scoped change with its tests and gate evidence. |
| Director or builder | [studio-reader](../../.claude/agents/studio-reader.md) | Answer a read-only question outside Play. |
| Builder | [moonlight-writer](../../.claude/agents/moonlight-writer.md) | Execute one released write turn. Include the director's release, root, commits and gates. |
| Director or builder | [playtest](../../.claude/agents/playtest.md) | Start fresh per run. Supply the place, player actions, observable outcomes and prepared recipes. Keep source and investigation history out. |

## Translate host instructions

- Read the assigned Markdown body as the role contract. Claude frontmatter,
  vendor model routing and tool syntax apply to Claude. In Codex preserve
  the access limits and reporting chain. Agent permissions are inherited.
  A read-only role must decline writes even if the tool is available.
- Use `spawn_agent` with `fork_turns: "none"` and an explicit `reasoning_effort`
  per the user's Codex instructions. Resolve the assigned effort or the
  parent's active effort before launching. If unavailable, report the limitation
  first. Inherit the model unless the user selects one. Distinguish requested
  settings from runtime evidence.
- Use `send_message` for live updates, `followup_task` to resume an idle
  builder and `wait_agent` for reports. Share changes affecting peers promptly.
  Only the director asks the user questions. Use Codex's user input tool for
  choices. Use tracked background jobs and the [builder wait procedure](../BUILDER.md)
  for long commands. Do not assume a Claude hook, monitor or notification ran.
- If a host lacks nested delegation, the director can launch the builder's
  scoped helper and return its findings to that builder. If named roles are
  unavailable, include this document and the exact role path in a fresh
  agent's brief. Preserve separation of duties. Report unavailable capabilities
  and leave any dependent action unperformed.
- Resolve `/moonlight-…` role reminders through the Codex skill catalogue
  as `$moonlight-…`. For Studio work use the registered Roblox tools and
  their required skill discovery. The parent prepares place context before
  handing a player-only checklist to a fresh playtester.

## Keep Rojo running in Codex

The director uses the [Rojo launcher](rojo.md#codex-command-lifetime)
in a dedicated, long-running Codex command session. Keep its session ID
with the active ports in the live handoff. A completed command and PID
files alone do not establish that Studio can connect. Check the ports
from a second command before [connecting via Studio MCP](rojo.md#connected-and-reconnecting). Reuse healthy
serves across turns and compaction.

## Maintain one contract

Edit behavior once in `.claude/agents/<role>.md`. Claude loads it directly.
Each [Codex definition](../../.codex/agents/) points to that same file.
Keep TOML limited to discovery and loading. Add a matching TOML when adding
a new role. Keep host translation here and project procedures in their owning
docs. Use the [official custom agent schema](https://learn.chatgpt.com/docs/agent-configuration/subagents#custom-agents).

The director, builder, designer, reviewer and playtest skills under
`.agents/skills/` are relative links into `.claude/skills/`. Edit the target
once. Preserve symlinks when cloning. To verify discovery, run
`codex debug prompt-input` locally in a trusted checkout and inspect
`spawn_agent`'s available roles and the skill list. Keep the prompt private.
