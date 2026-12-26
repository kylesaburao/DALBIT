# The Linux container

Brief 84 (`docs/prompts/84-linux-container.md`). Open this when you start the container, connect Studio to it, run a
builder inside it, or set the repository up on a Windows host.

## What it is

One image holding everything the repository runs. The Mac uses it for the landing's Linux checks; the Windows desktop
runs the same pinned tools natively in WSL instead ("Windows from scratch"). It has the Rust toolchain and the
`tools/rs` binaries, `luau`, `luau-lsp` with the Roblox definitions, `rojo`, `stylua`, `selene`, git, the GitHub CLI,
jq, ffmpeg, the frozen tools' Python, Claude Code and, on amd64 only, Blender. The pins are in `docker/pins.env`, which the
Dockerfile and `docker/wsl-setup.sh` both read; `docker/compose.yaml` holds the run configuration and
`docker/entrypoint.sh` the start. The repo is mounted, never copied.

## Start

```
export MOONLIGHT_ROOT=<the folder holding the main checkout and its sibling worktrees>
docker compose -f docker/compose.yaml build
docker compose -f docker/compose.yaml run --rm moonlight
```

`MOONLIGHT_ROOT` is mounted at the same path inside, so worktrees' `.git` links resolve. The container starts in
`$MOONLIGHT_ROOT/DALBIT`. For a differently named clone, export `MOONLIGHT_MAIN` with its absolute path
before running Compose. The entrypoint installs the PATH tools (`mwait`,
`mstatus`, `mbridge` and the rest) into the cargo volume when missing or when `tools/rs` changed.

## Connect Studio

`tools/director/places.sh serve` inside the container binds to `ROJO_ADDRESS` (the image sets it to 0.0.0.0 so the published
ports reach the host). Publish the Rojo ports with `run --service-ports` or `up`; they bind `127.0.0.1` on the host with
the same numbers as `places.sh` (34872 to 34880), so Studio's Rojo plugin connects as usual.

A Mac that runs its own serves on those ports sets the per-port override before starting, for example
`MOONLIGHT_PORT_34872=44872`; the compose header lists the variable.

## The Studio MCP bridge

Studio's MCP is a stdio program, so the container reaches it through `mbridge` (`tools/rs/README.md` "mbridge"), on
`127.0.0.1` of the host only. The entrypoint registers `Roblox_Studio` for Claude Code in the container
(`mbridge connect host.docker.internal:44890`; `MOONLIGHT_MCP_PORT` changes the port).

- Mac host: `mbridge serve --port 44890 -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`.
- Windows host: the host needs no Rust. The image cross-builds `mbridge.exe`:
  `docker compose -f docker/compose.yaml run --rm moonlight mbridge-exe` writes `<repo>/out/mbridge.exe` (`out/` is
  gitignored; the container's `cache/` is a volume the host can't see). Serve Studio's launcher, which Roblox documents
  as `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` (a batch file that finds the versioned `StudioMCP.exe`, so there is no
  version folder to look up; source: https://create.roblox.com/docs/studio/mcp):
  `mbridge.exe serve --port 44890 -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"`. Run it in PowerShell or cmd, not WSL.

## Run a builder or Claude Code inside

Log in once in the container; the login lives in the `home` volume. The project's hooks in `.claude/settings.json` run
`/usr/bin/python3`, which the image provides. Your global `~/.claude` hooks are not carried in.

## Cache and targets

The container has its own `cache` volume over the main checkout's `cache/`, so its computed results don't evict the
host's. `/private/tmp` exists inside with `/tmp` linked to it, so the tools' temp constants work unchanged. The wrappers'
cargo targets live in the cache volume. Build a worktree from one side only, host or container, not both.

## Blender

Container Blender is amd64 only (Windows and Linux PCs). On an arm64 Mac the entrypoint prints a skip line and the
host's Blender keeps doing the mesh exports.

## Landing

`tools/land.sh` builds the image and runs the tests in the container when the range touches the tools, scripts or
container files; see `docs/BUILDER.md` "Landing on main".

## Windows from scratch

The desktop runs everything natively in WSL2's Ubuntu, with no container: Claude Code (a visible session, never a
headless one), the suites, the gate and `places.sh serve` (brief 84 item 10). Its role is in
[two-machines.md](two-machines.md). Keep the repository in WSL's own filesystem, not under `/mnt/c`, because the
symlinks, Rojo's file events and speed all need it.

1. **Prerequisites (the user, once, in their own WSL window).** If `docker/wsl-setup.sh` stops with a `NEED:` line,
   run that line. It is the only step that needs sudo.
2. **Setup.** From the checkout, run `docker/wsl-setup.sh`. It installs every tool pinned in `docker/pins.env` under
   your home, with no sudo, and prints `PASS <tool> <version>` for each one. It adds a marked block to `~/.profile`
   and `~/.bashrc` (PATH, `MOONLIGHT_ROOT`, `TABLEMESHES_BLENDER`), then runs the `no_absolute_paths` suite and
   `code_quality`. It ends with `wsl-setup: ALL PASS`. A rerun skips anything already at its pin, and a `FAIL <tool>`
   line names what broke. Open a new shell afterwards.
3. **Git.** Run `gh auth login`, then `gh auth setup-git`, then `git config --global user.name`/`user.email` with the
   Mac's identity. Check: `git ls-remote origin main` prints a sha.
4. **Studio's MCP.** In Studio: Assistant, "…", Manage MCP Servers, Enable Studio as MCP server. Then register it once:
   `claude mcp add --scope user Roblox_Studio -- sh -c 'cd /mnt/c && exec cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"'`.
   cmd.exe needs a Windows working folder, hence `/mnt/c`. Check: `/mcp` in Claude lists `Roblox_Studio` as connected.
5. **Rojo.** Create the checkout with `git worktree add --detach "$MOONLIGHT_ROOT/k-bbq-roblox-testplace4" origin/main`,
   then serve it with `tools/director/places.sh serve 34876`. It prints `34876 k-bbq-roblox-testplace4: http 200,
   placeId 132261704591630`. Open TestPlace4 in Studio. The director [connects the matching Rojo plugin](rojo.md#connected-and-reconnecting)
   via Studio MCP. Which test places a machine opens is asked when its director takes the role (two-machines.md).
6. **Remote Control.** Start Claude with `claude --remote-control <name>` and accept the dialog; the prompt shows
   `/rc active`. Use the permission mode the Mac director's session runs in, so peer messages are delivered rather
   than held for approval.

## After moving the folder

Run `git worktree repair <moved worktree path>...` from the main checkout, and `git worktree repair` from inside each
worktree, then set `MOONLIGHT_ROOT` to the new parent folder.
