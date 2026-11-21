# linux: the repository in a Linux container

Brief: [`docs/prompts/84-linux-container.md`](../prompts/84-linux-container.md) (the user, 2026-11-20), items 1 to 10.
How to use the container: [`docs/ops/container.md`](../ops/container.md).

## Area

The Linux container and everything that makes the repo run in it: the image and compose files, portable paths
(no absolute home paths: `docs/ops/rules.md` "No absolute paths" and its suite), Rojo serving from the container to
Studio on the host, Claude Code inside the container and its Studio MCP bridge, the container step in `tools/land.sh`,
and `docs/ops/container.md`.

## Files owned

- `docker/pins.env` (every tool pin, read by both of the next two), `docker/Dockerfile`, `docker/wsl-setup.sh` (the
  desktop's native WSL2 setup, user-local, no sudo but its one `NEED:` line), `docker/compose.yaml`,
  `docker/entrypoint.sh` (each header is its contract).
- `docs/ops/container.md` (with "Windows from scratch", item 8's checklist) and `docs/ops/two-machines.md` (item 9).
- `tools/rs/mbridge` (the stdio-to-TCP bridge for the Studio MCP; loopback only, port 44890, `MOONLIGHT_MCP_PORT`).
- `studio/gates/tests/no_absolute_paths.sh` and its check `tools/rs/common/tests/no_absolute_paths_test.rs` (an exact
  allow-list of three frozen-Python files).
- Shared with their owners, changed through them: `tools/land.sh` (the container step; rust owns the rest),
  `tools/director/places.sh` (`ROJO_ADDRESS`), `tools/meshes/export_all.sh` (`MOONLIGHT_ROOT`, `MOONLIGHT_UPLOADS`,
  `TABLEMESHES_BLENDER`; meshes), whichsuites' `READS=repo` (rust).

## Worktrees and branches

- `$MOONLIGHT_ROOT/k-bbq-roblox-linux-win`, branch `linux-84-wsl`: item 10 (pins.env, wsl-setup.sh, jq and ffmpeg in
  the pins), this file.
- Landed and removable: `k-bbq-roblox-linux-land` (`linux-84-land`, item 5, main 5e4a1398e).
- Landed and removable once clean: `k-bbq-roblox-linux` (linux-84), `-linux-bridge`, `-linux-paths`.

## Live (main 6499bc980)

- Items 1 to 4 and 6: the arm64 image (2.37 GB) builds; the code check, which_suites and a suite pass inside; a
  container Rojo serve answers on the host and sees host file edits; mbridge is proved from inside the container
  (read-only `get_studio_state` on MOONLIGHT returned Edit).
- Item 7: home paths swept, the guard suite live (which_suites picks it for any file through `READS=repo`).

## Item 5 landed (main 5e4a1398e)

The container step in `land.sh`, with the Linux-red fixes its first run found: check.sh in the container builds in a
per-checkout `CARGO_TARGET_DIR` on the cache volume (Docker Desktop's `fakeowner` bind mount ignores file modes);
land.sh's logs dir from a portable mktemp template; compose `init: true` (a reaping PID 1, for mjob's stop); a
seoul-roof plumb-noise fix; seoul-production compounds_page exact on macOS only, with a 1-milli allowance for the two
parts where Apple's and glibc's `cos` differ in the last bit. check.sh passes whole in the container.

## Item 10 (the desktop runs natively in WSL2)

The user refuses a headless Claude in the container: the desktop's director is a visible Claude in WSL2 that reaches
Studio's MCP through `cmd.exe /c mcp.bat` (container.md "Windows from scratch"). `docker/wsl-setup.sh` installs the
pins user-local and ends `wsl-setup: ALL PASS`, proved on an amd64 ubuntu:24.04 stand-in (fresh: the NEED line, exit 2;
after it: every PASS and the final check; rerun: all `(already)`). The ffmpeg pin is a BtbN autobuild, which BtbN
prunes: when its download 404s, move the release lines in pins.env to a current 9.0.2 autobuild.

## Design facts a successor needs

- The image makes `/private/tmp` the real temp folder and links `/tmp` to it, as macOS does, so every `/private/tmp`
  constant (wrappers, Rust locks and jobs, frozen Python, hooks) works unchanged.
- The container has its own `cache/` (a named volume over `<main>/cache`) and its own `/private/tmp`; the wrappers'
  shared cargo target `/private/tmp/moonlight-rs-target` is a link into that cache volume, because the prebuilt
  cache's hard links fail across mounts. A worktree is built from one side only.
- On a Mac the host and container pools don't see each other: host `mhold` wraps every docker run.
- Blender 5.3 only in the amd64 image (the user: "Container Blender on PC only"); on arm64 a skip line.
- The entrypoint installs the PATH tools and mbridge from `MOONLIGHT_MAIN`'s `tools/rs` and registers the
  `Roblox_Studio` MCP server for the container's user (`mbridge connect host.docker.internal:44890`).

## Linux-red list (Q4, 2026-11-20)

The container full run on linux-84 before main's mv guard: 706 passed, 5 failed (prepared_freshness,
boutique, production_kit_inputs, hold_test.py, hud_icons). All five were the GNU `mv` "are the same file" failure in
the mhold wrapper, fixed on main (7cd991e9e, f7025eac0). A focused container rerun of the five on main b8cfca5c6:
four passed; hold_test.py failed on `USER` unset in the container (places.sh hold reads it), fixed by the entrypoint
setting USER and LOGNAME, after which it passed (25 checks). The Linux-red list is empty. Slower on Linux, not red:
frozen `luau_bundle.py` makes a full copy of `studio/` where macOS clones it.

## Open items

- Item 8's desktop-only steps (container.md "Windows from scratch": WSL, the clone, gh login, mbridge.exe on Windows
  reaching `mcp.bat`, the published ports reaching Windows Studio, Remote Control) wait on the user at the desktop.
- Decided by the director (2026-11-20): the Mac holds MOONLIGHT and opens TestPlace, TestPlace2, TestPlace3; the
  test places are chosen per machine at "Taking the role" (no fixed split, the user 2026-11-20); git auth in the container is the GitHub CLI (`gh auth setup-git`).
