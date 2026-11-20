# linux: the repository in a Linux container

Brief: [`docs/prompts/84-linux-container.md`](../prompts/84-linux-container.md) (the user, 2026-11-20), items 1 to 7.
How to use the container: [`docs/ops/container.md`](../ops/container.md).

## Area

The Linux container and everything that makes the repo run in it: the image and compose files, portable paths
(no absolute home paths: `docs/ops/rules.md` "No absolute paths" and its suite), Rojo serving from the container to
Studio on the host, Claude Code inside the container and its Studio MCP bridge, the container step in `tools/land.sh`,
and `docs/ops/container.md`.

## Files owned

- `docker/Dockerfile`, `docker/compose.yaml`, `docker/entrypoint.sh` (each header is its contract and holds the pins).
- `docs/ops/container.md`.
- `tools/rs/mbridge` (the stdio-to-TCP bridge for the Studio MCP; loopback only, port 44890, `MOONLIGHT_MCP_PORT`).
- `studio/gates/tests/no_absolute_paths.sh` and its check `tools/rs/common/tests/no_absolute_paths_test.rs` (an exact
  allow-list of three frozen-Python files).
- Shared with their owners, changed through them: `tools/land.sh` (the container step; rust owns the rest),
  `tools/director/places.sh` (`ROJO_ADDRESS`), `tools/meshes/export_all.sh` (`MOONLIGHT_ROOT`, `MOONLIGHT_UPLOADS`,
  `TABLEMESHES_BLENDER`; meshes), whichsuites' `READS=repo` (rust).

## Worktrees and branches

- `$MOONLIGHT_ROOT/k-bbq-roblox-linux-win`, branch `linux-84-win`: mbridge.exe cross-build, the Studio MCP launcher
  path on Windows, "Windows from scratch", this file.
- `$MOONLIGHT_ROOT/k-bbq-roblox-linux-land`, branch `linux-84-land` (013822c39, on `rust-83-land-sha`): item 5.
- Landed and removable once clean: `k-bbq-roblox-linux` (linux-84), `-linux-bridge`, `-linux-paths`.

## Live (main 6499bc980)

- Items 1 to 4 and 6: the arm64 image (2.37 GB) builds; the code check, which_suites and a suite pass inside; a
  container Rojo serve answers on the host and sees host file edits; mbridge is proved from inside the container
  (read-only `get_studio_state` on MOONLIGHT returned Edit).
- Item 7: home paths swept, the guard suite live (which_suites picks it for any file through `READS=repo`).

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

- `mbridge-exe` builds `<repo>/out/mbridge.exe` (PE32+ x86-64, 1.3 MB) in the container; it has not run on a
  Windows host yet.
- `mbridge.exe serve -- cmd.exe /c "%LOCALAPPDATA%\Roblox\mcp.bat"` (Roblox's documented launcher,
  https://create.roblox.com/docs/studio/mcp) is untested on a Windows host.
- `linux-84-land`: rebase and dry-run once `rust-83-land-sha` lands.
