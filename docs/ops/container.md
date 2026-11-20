# The Linux container

Brief 84 (`docs/prompts/84-linux-container.md`). Open this when you start the container, connect Studio to it, run a
builder inside it, or set the repository up on a Windows host.

## What it is

One image holding everything the repository runs, so a Windows or Linux host needs only Docker and Studio. It has the
Rust toolchain and the `tools/rs` binaries, `luau`, `luau-lsp` with the Roblox definitions, `rojo`, `stylua`, `selene`,
git, the frozen tools' Python, Claude Code and, on amd64 only, Blender. The pins are in the header of
`docker/Dockerfile`; `docker/compose.yaml` holds the run configuration and `docker/entrypoint.sh` the start. The repo is
mounted, never copied.

## Start

```
export MOONLIGHT_ROOT=<the folder holding the main checkout and its sibling worktrees>
docker compose -f docker/compose.yaml build
docker compose -f docker/compose.yaml run --rm moonlight
```

`MOONLIGHT_ROOT` is mounted at the same path inside, so worktrees' `.git` links resolve. The container starts in
`$MOONLIGHT_ROOT/k-bbq-roblox` (`MOONLIGHT_MAIN` changes it). The entrypoint installs the PATH tools (`mwait`,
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

## Windows

- Keep the repo inside WSL2's filesystem, not NTFS: the symlinks in `studio/services/ReplicatedStorage/DalbitShared`,
  file events for Rojo and speed all need it.
- Run `git config core.autocrlf false`.
- Use Docker Desktop with the WSL2 backend.
- Set `MOONLIGHT_UID` and `MOONLIGHT_GID` (`id -u`, `id -g` in WSL) before building so files keep their owner.

## Windows from scratch

1. In an administrator PowerShell run `wsl --install`, then reboot.
2. Install Docker Desktop with the WSL2 backend; in its settings turn on WSL integration for your distro.
3. In the WSL shell: `git clone -c core.autocrlf=false <remote> "$MOONLIGHT_ROOT/k-bbq-roblox"`, with `MOONLIGHT_ROOT`
   a folder inside WSL's filesystem (create it first).
4. Open it in VS Code through its WSL extension: `code .` from `$MOONLIGHT_ROOT/k-bbq-roblox`.
5. Put `export MOONLIGHT_ROOT=...`, `export MOONLIGHT_UID=$(id -u)` and `export MOONLIGHT_GID=$(id -g)` in the shell
   profile, and open a new shell.
6. From the checkout: `docker compose -f docker/compose.yaml build`, then `docker compose -f docker/compose.yaml up`
   (or `run --service-ports --rm moonlight`) to publish Rojo's ports. Start the serves inside with
   `tools/director/places.sh serve`.
7. In Studio's Rojo plugin connect to `localhost:<port>` (34872 to 34880).
8. Build the bridge: `docker compose -f docker/compose.yaml run --rm moonlight mbridge-exe`, then copy
   `<repo>/out/mbridge.exe` to the Windows side (`cp out/mbridge.exe /mnt/c/<a Windows folder>/`, or browse to
   `\\wsl$\<distro>` in Explorer). In PowerShell run
   `.\mbridge.exe serve --port 44890 -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"` and leave it running.
9. Start Claude Code in the container (`docker compose -f docker/compose.yaml run --rm moonlight`, then `claude`) and log
   in; the entrypoint has registered `Roblox_Studio`.

## After moving the folder

Run `git worktree repair <moved worktree path>...` from the main checkout, and `git worktree repair` from inside each
worktree, then set `MOONLIGHT_ROOT` to the new parent folder.
