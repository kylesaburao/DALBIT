# Dalbit (Roblox)

Dalbit (달빛), a Korean BBQ restaurant on a two-floor "sky junction" ~600 m up
a Seoul megatall in 2100, built in Roblox Studio from parts and built-in materials.

**Start with [`docs/HANDOFF.md`](docs/HANDOFF.md).**

In a fresh Codex session in this trusted clone, ask “Act as the MOONLIGHT
director” or use `$moonlight-director`. Claude Code uses `/moonlight-director`.
See [how the two share their agents](docs/ops/codex.md).

## Developer setup

Everything a fresh machine needs, with each tool's pinned version and where the pin lives:
[`docs/ops/setup.md`](docs/ops/setup.md).

- **Required:** Roblox Studio with the Rojo plugin and the Studio MCP, Rojo, Rust (rustup), Python through pyenv,
  luau and luau-lsp, StyLua and selene, git.
- **Optional:** Docker, the Windows/WSL route (`docker/wsl-setup.sh`), Blender, ffmpeg, gh and jq.
- **Guided:** in Claude Code, run `/moonlight-developer-install`: it checks each tool against its pin and hands you
  the install commands to run.
- **Check:** the guide's "Verify" section (version checks, one suite, a first gate run).
- **Onboarding:** from setup to your first change (roles and their skills, the places, Rojo):
  [`docs/ops/onboarding.md`](docs/ops/onboarding.md), or `/moonlight-onboarding` in Claude Code.

## Layout

| Path | Contents |
|---|---|
| `docs/` | Handoff, decision log, session log, plan evolution, tooling, reviews, the user's correction screenshots |
| `studio/Workspace.README.lua` | Verbatim copy of the design language stored in the place as `Workspace.README` |
| `plans/` | `render_plan.py` (plan geometry, drawing, clearance + walkability checks) and the rendered sheet |
| `reference-images/` | Architectural references |
| `CLAUDE.md` | Instructions for Claude Code sessions in this folder |
| [`AGENTS.md`](AGENTS.md) | Codex instructions for project roles, verification and safe Studio access |

## Afterword

*나의 내일을 오늘로 만들어 준 최예린에게*

*Love undeterred by language, time, and death.*
