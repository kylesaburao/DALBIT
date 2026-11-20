# The Linux container

Brief 84 (`docs/prompts/84-linux-container.md`). Open this when you start the container, connect Studio to it, run a
builder inside it, or set the repository up on a Windows host.

## What it is

One image holding everything the repository runs, so a Windows or Linux host needs only Docker and Studio. It has the
Rust toolchain and the `tools/rs` binaries, `luau`, `luau-lsp` with the Roblox definitions, `rojo`, `stylua`, `selene`,
git, the GitHub CLI, the frozen tools' Python, Claude Code and, on amd64 only, Blender. The pins are in the header of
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

## Windows from scratch

The checklist the user follows once on the Windows desktop (brief 84 item 8). Each step ends with what it prints, and a
step whose output differs stops the checklist: send that step's number and its output to the Mac director. The desktop's
place among the machines is in [two-machines.md](two-machines.md). The repository lives in WSL2's own filesystem, not on
NTFS, because the symlinks in `studio/services/ReplicatedStorage/DalbitShared`, Rojo's file events and speed all need
it.

Before you start you need: Windows on x64 with administrator rights; Roblox Studio installed and signed in; a GitHub
account with write access to the repository; a claude.ai login on a plan with Remote Control (an API key can't use it).

1. **WSL.** In an administrator PowerShell run `wsl --install`, reboot, and create the Linux user it asks for. Check in
   PowerShell: `wsl -l -v` lists `Ubuntu` with VERSION `2`.
2. **Docker.** Install Docker Desktop with the WSL2 backend. In Settings, Resources, WSL integration, turn it on for
   Ubuntu. Check in the WSL shell: `docker version --format '{{.Server.Os}}/{{.Server.Arch}}'` prints `linux/amd64`.
3. **The shell profile.** In WSL, add `export MOONLIGHT_ROOT=$HOME/moonlight`, `export MOONLIGHT_UID=$(id -u)` and
   `export MOONLIGHT_GID=$(id -g)` to `~/.bashrc`, then run `mkdir -p "$MOONLIGHT_ROOT"` and open a new shell. Check:
   `echo $MOONLIGHT_ROOT` prints the folder.
4. **The clone.** In WSL run `sudo apt install -y gh`, then `gh auth login` (GitHub.com, HTTPS, sign in in a browser on
   Windows with the code it shows) and `gh auth setup-git`. Clone with the repository the Mac's `git remote -v` names:
   `gh repo clone <owner>/<repo> "$MOONLIGHT_ROOT/k-bbq-roblox" -- -c core.autocrlf=false`. Check: `git -C "$MOONLIGHT_ROOT/k-bbq-roblox" config core.autocrlf` prints `false`, and
   `ls -l "$MOONLIGHT_ROOT/k-bbq-roblox/studio/services/ReplicatedStorage/DalbitShared"` shows links (`->`), not files.
5. **The image.** From the checkout run `docker compose -f docker/compose.yaml build`. It ends without an error line,
   and `docker image inspect moonlight-dev --format '{{.Architecture}}'` prints `amd64`. A `sha256sum: WARNING` line
   means a pinned download changed: send that line.
6. **The container shell.** Run `docker compose -f docker/compose.yaml run --rm --service-ports moonlight`. This one
   shell publishes Rojo's ports, and everything below runs in it unless a step says Windows. Its Rojo serves and Claude
   Code live as long as it does, so leave the window open. The first start prints `moonlight: installing mjob`, then
   the same line for `mstatus`, `msizes`, `mcheck` and `mbridge`, and it prints no `Blender skipped` line. Check:
   `"$TABLEMESHES_BLENDER" --version | head -1` prints `Blender 5.3.0`. `rojo --version`, `gh --version` and
   `claude --version` print the pins in the header of `docker/Dockerfile`.
7. **Git in the container.** Run `gh auth login`, choose GitHub.com and HTTPS, and sign in in a browser on Windows with
   the code it shows. Then run `gh auth setup-git`, `git config --global user.name "<name>"` and
   `git config --global user.email "<email>"`, using the same identity as on the Mac. These live in the container's
   `home` volume, so you do them once. Check: `gh auth status` says `Logged in to github.com`, and
   `git ls-remote origin main` prints a sha and `refs/heads/main`.
8. **One suite and the code check.** Run `tools/rs/bin/run_suites --only no_absolute_paths`. It ends with
   `PASS gates/tests/no_absolute_paths.sh (...)` and `DONE 1 passed, 0 failed`. Then run `tools/rs/bin/code_quality`;
   its last line is `ALL PASS`. The first run of each builds its crate.
9. **The bridge.** Open a second WSL window: in its checkout run
   `docker compose -f docker/compose.yaml run --rm moonlight mbridge-exe`, which ends with
   `moonlight: wrote <checkout>/out/mbridge.exe`. Copy it to Windows with
   `cp out/mbridge.exe /mnt/c/<a Windows folder>/`.
   - In Studio, turn on the MCP server: Assistant, "…", Manage MCP Servers, Enable Studio as MCP server.
   - In a Windows PowerShell (not WSL), from that folder, run
     `.\mbridge.exe serve --port 44890 -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"` and leave it running. It prints
     `mbridge: listening on 127.0.0.1:44890, serving cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat`.
   - If Windows asks to allow it through the firewall, it needs no access: the bridge listens on this computer only.
   - A Claude session run in WSL itself (not in the container) needs no bridge: WSL starts Windows programs, so its
     Studio MCP server is `cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"` with the working folder under `/mnt/c` (cmd.exe
     warns on a WSL path). Proved on the desktop 2026-11-20 (initialize answered `RobloxStudio 1.0.0`).
10. **Rojo to Studio.** The desktop serves TestPlace4 to TestPlace8 ([two-machines.md](two-machines.md)). For the proof,
    TestPlace4 is enough.
    - In the container, run `git worktree add --detach "$MOONLIGHT_ROOT/k-bbq-roblox-testplace4" origin/main`, then
      `tools/director/places.sh serve 34876`. It prints `34876 k-bbq-roblox-testplace4: http 200, placeId
      132261704591630`.
    - In Studio, open TestPlace4 and install the Rojo plugin at the version `rojo --version` printed. Connect it to
      `localhost:34876`; the plugin shows it connected.
    - In the second WSL window, `curl -s localhost:34876/api/rojo` answers with JSON, which proves the port reaches
      Windows.
11. **Claude Code with Remote Control.** In the container shell, run `claude auth login` and choose the claude.ai
    account. Press `c` to copy the URL, open it in a browser on Windows, and paste the code it shows at
    `Paste code here`. Then start the session with `claude --remote-control windows`.
    - At the first start, accept the Enable Remote Control dialog. The prompt shows `/rc active`.
    - In `/config`, turn on Enable Remote Control for all sessions.
    - Use the permission mode the Mac director's session runs in, so the two sessions' messages are delivered, not held
      for approval.
    - Check in the session: `/mcp` lists `Roblox_Studio` as connected. Ask it to call `list_roblox_studios`, and the
      answer names TestPlace4 by its placeId.
    - Tell the Mac director the session's name, `windows`, and it messages the session to confirm. That message
      arriving is the proof.

What the Mac proves before the desktop's turn: the amd64 image builds with Blender 5.3 and the pinned tools, and
`mbridge.exe` cross-builds from it (a PE32+ x86-64 file); see the linux area file. Only the desktop proves steps 1 to 4
and 7, `mbridge.exe` running on Windows and reaching `mcp.bat`, the published ports reaching Windows Studio, and Remote
Control from the container.

If step 11's `/mcp` shows `Roblox_Studio` failed while the bridge is running, send these:
- the bridge window's last lines;
- what `timeout 3 bash -c '</dev/tcp/host.docker.internal/44890' && echo reached || echo blocked` prints in the
  container. `blocked` means `host.docker.internal` doesn't reach Windows' loopback.
If the bridge window prints an `mbridge:` error naming `mcp.bat`, send it, along with `echo %LOCALAPPDATA%` from cmd.

## After moving the folder

Run `git worktree repair <moved worktree path>...` from the main checkout, and `git worktree repair` from inside each
worktree, then set `MOONLIGHT_ROOT` to the new parent folder.
