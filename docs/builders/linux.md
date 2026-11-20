# linux: the repository in a Linux container

Brief: [`docs/prompts/84-linux-container.md`](../prompts/84-linux-container.md) (the user, 2026-11-20).

## Area

The Linux container and everything that makes the repo run in it: the image and compose files, portable paths and
commands in tools, scripts and hooks, Rojo serving from the container to Studio on the host, Claude Code inside the
container, the container step in `tools/land.sh`, and `docs/ops/container.md`.

## Files owned

- `docker/` (Dockerfile, compose file, entrypoint): to be created.
- `docs/ops/container.md`: to be created.
- Shared with their owners, changed through them: `tools/land.sh` (the container step; rust owns the rest),
  `tools/director/places.sh` (a `ROJO_ADDRESS` variable), `tools/meshes/export_all.sh` and
  `tools/rs/tablemeshes/src/blender.rs` (meshes: the Blender path override; `TABLEMESHES_BLENDER` already exists).

## Worktrees and branches

- `~/Documents/MOONLIGHT/k-bbq-roblox-linux`, branch `linux-84` from origin/main 5a2a76375 (items 1 to 4 and 6).
- `linux-84-land` (item 5), to be branched from `rust-83-land-sha` (b38675329, on rust-land-trim): one call inside `land_steps` after step 3's checks (agreed with rust).

## Live

Nothing yet.

## In flight

- The plan went to the director on 2026-11-20 with four questions; building waits on the answers and on Docker
  Desktop being started (its socket was absent).

## Findings that shape the design

- `/private/tmp` is named in about 20 files (zsh wrappers, check.sh, places.sh, Rust lock and job constants and their
  tests, frozen Python hold.py and machine_lock.py, the hooks). The proposed route: the image makes `/private/tmp` the
  real temp folder and `/tmp` a link to it, as macOS does, so none of them change.
- The prebuilt cache keeps one entry per item, keyed with `$OSTYPE`/`$MACHTYPE`: a Linux build would evict the Mac's.
  The container gets its own `cache/` (a named volume over `<main>/cache`) and its own `/private/tmp`.
- luau 0.747 has only an x86_64 Linux release: build from the source tag. rojo 7.7.1 and luau-lsp 1.70.1 ship linux
  arm64 and x86_64. Blender: the pipeline needs 5.3 with headless CPU Cycles, no add-ons (meshes).
- `rojo serve` binds 127.0.0.1 unless `--address` is given.
- The Studio MCP is a stdio binary inside Studio.app; reaching it from the container needs a host bridge.

## Open items

- The director's answers to Q1 (Blender on arm64), Q2 (the `/private/tmp` mirror), Q3 (the Studio MCP bridge) and
  Q4 (a full-suite run in the container to list Linux reds).
