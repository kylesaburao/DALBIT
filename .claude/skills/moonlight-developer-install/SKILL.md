---
name: moonlight-developer-install
description: Walk a developer through setting up a machine for the Moonlight repo (Rojo, Rust, pyenv Python, luau, luau-lsp, StyLua, selene, Studio's Rojo plugin and MCP; optional Docker, WSL, Blender). Use when the user asks to install or check the project's dependencies, set up a new machine, or fix a missing or wrong-version tool.
---

# Moonlight developer install

The procedure is `docs/ops/setup.md`; read it by section (`## Required`, `## Optional`, `## Verify`) and follow it.
This skill is the order of work.

**You never install.** Agents don't install tools, edit shell profiles or change global settings (`docs/ops/rules.md`
"Never change the machine's global configuration"). You check, then hand the user each install command to run
themselves with the `!` prefix (`! brew install rojo`), one step at a time, and re-check after each.

1. **Find the machine.** macOS, or Linux/WSL. On Linux or WSL the whole Required list is `docker/wsl-setup.sh`
   (`docs/ops/container.md` "Windows from scratch"): hand the user that route and skip to step 4.
2. **Check what's there.** For every Required item in setup.md, run its read-only version check and compare it with
   its pin in the file setup.md names (`docker/pins.env`, `tools/rs/rust-toolchain.toml`, `.python-version`); never
   copy a pin from memory. Report one table: tool, found version, pin, OK / missing / wrong version.
3. **Fix the gaps, Required first.** For each missing or wrong tool, give the user setup.md's command for their
   machine, wait for them to run it, and re-check that tool only. The gate tools (Rojo, luau, luau-lsp, StyLua, selene,
   Rust, Python) must match their pins exactly; a Homebrew install that lands on another version is not done.
4. **Studio.** Roblox Studio with the Rojo plugin (Two-Way Sync off) and the Studio MCP registered as `Roblox_Studio`,
   as setup.md says; confirm with `claude mcp get Roblox_Studio` and `list_roblox_studios`.
5. **Optional, only on request.** Docker, the WSL route, Blender, ffmpeg, gh, jq: list them with setup.md's one line on
   when each is needed, and install only the ones the user asks for.
6. **Verify.** Run setup.md's `## Verify` commands in order and report each result; the first gate run in the
   background (the hook denies it in the foreground).

If setup.md is wrong or a step fails for a reason it doesn't cover, say what failed with its output, and fix
setup.md in the same turn (improvements become rules at once).
