# Setting up a machine

Open this to set up a fresh machine for this repository: what to install, which version, and how to check it. These
steps are the user's own. Agents never install tools, edit shell profiles or change global settings
([rules.md](rules.md) "Never change the machine's global configuration"); a missing tool is a request to the user.
With Claude, `/moonlight-developer-install` walks you through it: it checks each tool against its pin and hands you
the install commands to run.

## Where the versions live

Every tool's pinned version lives in one file, and nothing else repeats it:

| Pin | File | Current value |
|---|---|---|
| Rojo, luau, luau-lsp, StyLua, selene, rustup, the GitHub CLI, jq, ffmpeg, Blender, Claude Code (image), the Python packages | `docker/pins.env` | read the file: one `NAME_VERSION=` line per tool |
| The Rust toolchain and its components | `tools/rs/rust-toolchain.toml` | `channel = "1.99.1"`, with rustfmt and clippy |
| Python | `.python-version` (repo root) | `3.15.2` |
| The Roblox type definitions for luau-lsp | `tools/luau/globalTypes.None.d.luau` (in the repo) | the luau-lsp release tag it came from ([gates.md](gates.md) "Code quality") |

The container (`docker/Dockerfile`) and `docker/wsl-setup.sh` install exactly what `docker/pins.env` names, with each
download checked against its sha. On macOS, Homebrew installs the latest release, not the pin: after each install,
compare the version against `docker/pins.env` (the Verify section). The gate tools are the ones that must match
exactly: Rojo, luau, luau-lsp, StyLua, selene, Rust and Python. A different version moves the gate's counts or the
tools' output.

On Linux or WSL, skip the per-tool commands below and run `docker/wsl-setup.sh`: it installs everything in the
Required list from the pins, with no sudo except one `NEED:` line it prints for apt packages. The steps are in
[container.md](container.md) "Windows from scratch".

## Required

### Base tools

- **Xcode Command Line Tools (macOS).** git, a C toolchain, and `/usr/bin/python3`, which the project's hooks in
  `.claude/settings.json` run. Install: `xcode-select --install`.
- **Homebrew (macOS).** The installer for most tools below. Install from https://brew.sh.
- **git.** Everything lands on main through git; test places are worktrees beside the main checkout
  (`tools/director/places.sh` finds them in the main checkout's parent folder). macOS: from the Command Line Tools.
  Linux: apt `git`.
- **zsh and `/private/tmp` (Linux only).** The `tools/rs/bin/*` wrappers are zsh scripts, and the tools' temp paths
  use `/private/tmp`. macOS has both. On Linux, `docker/wsl-setup.sh` names the apt package and the `/private/tmp`
  command in its `NEED:` line.

### Roblox Studio, the Rojo plugin and the Studio MCP

- **Roblox Studio.** The game is the place MOONLIGHT; every build, gate in Play and test place runs in Studio. Install
  from https://create.roblox.com. Studio runs on the Mac or on the Windows side of a WSL machine.
- **The Rojo plugin.** Rojo's write path from the repo into a place. Its version must match the Rojo CLI (below):
  `rojo plugin install` installs the matching plugin into Studio. In the plugin's settings, Two-Way Sync stays off
  ([rojo.md](rojo.md), [rojo-setup.md](../detail-notes/rojo-setup.md) "First connect").
- **The Studio MCP.** How Claude reads and drives Studio ([studio-mcp.md](studio-mcp.md)). In Studio: Assistant, "…",
  Manage MCP Servers, Enable Studio as MCP server. Then register it with Claude Code under the name `Roblox_Studio`:
  - macOS: `claude mcp add --scope user Roblox_Studio -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`
  - WSL: the `claude mcp add` line in [container.md](container.md) "Windows from scratch" step 4.

  Check: `claude mcp get Roblox_Studio` reports `Connected`.

### Rojo

Syncs `studio/` into the places from `default.project.json`, and writes the sourcemap the code-quality gate uses.
Pin: `ROJO_VERSION` in `docker/pins.env`.

- macOS: `brew install rojo`, then check `rojo --version` against the pin.
- Serving the places is the director's job: `tools/director/places.sh serve <ports>` ([rojo.md](rojo.md) "The director:
  serving").

### Rust

All new tooling is Rust: the crates in `tools/rs/` and the wrappers in `tools/rs/bin/` ([rules.md](rules.md) "Tooling
is Rust"). Pin: `tools/rs/rust-toolchain.toml`; rustup reads it and installs that toolchain with its components the
first time cargo runs in `tools/rs/`. The rustup version is `RUSTUP_VERSION` in `docker/pins.env`.

- macOS: install rustup from https://rustup.rs (`curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh`).
- Then the machine's PATH tools (`mwait`, `mtargets`, `mstatus`, `msizes`, `mcheck`): the `cargo install` line in
  [`tools/rs/README.md`](../../tools/rs/README.md) "Installed binaries", run from `tools/rs/`.

### Python through pyenv

The plan source `plans/render_plan.py`, the `*_plan.py` generators and the frozen Python tools that the Rust rewrites
replace one at a time. Pin: `.python-version` at the repo root, which pyenv reads in this checkout and every worktree;
never `pyenv global`. The packages the generators import are pinned in `docker/pins.env`: `NUMPY_VERSION`,
`MATPLOTLIB_VERSION` and `PILLOW_VERSION`.

- macOS:
  ```
  brew install pyenv            # then add pyenv's init lines to your shell profile, as `pyenv init` prints them
  pyenv install "$(cat .python-version)"
  . docker/pins.env
  python3 -m pip install "numpy==$NUMPY_VERSION" "matplotlib==$MATPLOTLIB_VERSION" "Pillow==$PILLOW_VERSION"
  ```
  Run the last three lines from the repo root, so `python3` is pyenv's interpreter for `.python-version`.
- Linux/WSL: `docker/wsl-setup.sh` puts the packages in a venv under `~/.local/share/moonlight/venv` on the system
  `python3`.

### luau and luau-lsp

`luau` runs the offline test suites (each folder's `tests/`). `luau-lsp` is the code-quality gate's type checker, run
with the pinned Roblox definitions `tools/luau/globalTypes.None.d.luau`; plain `luau-analyze` is never the checker
([gates.md](gates.md) "Code quality"). Pins: `LUAU_VERSION` and `LUAU_LSP_VERSION` in `docker/pins.env`.

- luau, macOS: `brew install luau`. It has no `--version` flag: check with `brew list --versions luau`.
- luau-lsp has no Homebrew formula. macOS: take the release zip for the pin into `~/.local/bin` (on your PATH):
  ```
  . docker/pins.env
  curl -fsSL -o /tmp/luau-lsp.zip \
    "https://github.com/JohnnyMorganz/luau-lsp/releases/download/${LUAU_LSP_VERSION}/luau-lsp-macos.zip"
  unzip -o /tmp/luau-lsp.zip -d ~/.local/bin
  ```
  `docker/pins.env` holds shas for the Linux zips only, so the macOS zip is not sha checked.

### StyLua and selene

The code-quality gate's formatter check (`stylua.toml`, check mode only) and linter (`selene.toml`, with `roblox.yml`
and `moonlight.yml`). Pins: `STYLUA_VERSION` and `SELENE_VERSION` in `docker/pins.env`.

- macOS: `brew install stylua selene`, then check both versions against the pins.

## Optional

- **Docker** (Docker Desktop on macOS). The Linux container in [container.md](container.md): `tools/land.sh` builds it
  and runs the tests in it when a landing's range touches the tools, scripts or container files, so you need it on any
  machine that lands such ranges. It also runs a builder or Claude Code in Linux.
- **The Windows/WSL route** (`docker/wsl-setup.sh`). For a second machine that takes heavy runs, Plays and whole
  builders ([two-machines.md](two-machines.md)). It installs every tool in `docker/pins.env` natively under your home
  and ends with its own check; the steps, with git, the MCP, Rojo and Remote Control, are in
  [container.md](container.md) "Windows from scratch".
- **mbridge.** Reaches Studio's MCP from inside the container ([container.md](container.md) "The Studio MCP bridge").
  Installed with the other PATH tools by the `tools/rs/README.md` "Installed binaries" line.
- **Blender** (pin `BLENDER_VERSION` in `docker/pins.env`). Only for the table-mesh exports (`tools/rs/tablemeshes`,
  `tools/meshes/`). On macOS it is the app at `/Applications/Blender.app` (the path is `BLENDER_PROGRAM` in
  `tools/rs/tablemeshes/src/blender.rs`; `TABLEMESHES_BLENDER` overrides it). Install from https://www.blender.org.
- **ffmpeg** (pins `FFMPEG_VERSION` and `FFMPEG_RELEASE` in `docker/pins.env`). Only for generating sound assets.
  macOS: `brew install ffmpeg`.
- **The GitHub CLI and jq** (pins `GH_VERSION` and `JQ_VERSION` in `docker/pins.env`). For GitHub work and ad-hoc JSON;
  the WSL route uses `gh` to log git in. macOS: `brew install gh jq`; on macOS the pins bind only the container and WSL.
- **cmake.** Only to build luau from source, which `docker/wsl-setup.sh` does on Linux. Not needed on macOS.

## Verify

Run from the repo root unless the line says otherwise.

1. Versions against the pins: `rojo --version`, `luau-lsp --version`, `stylua --version`, `selene --version` and
   `brew list --versions luau` each match `docker/pins.env`; `python3 --version` matches `.python-version`; from
   `tools/rs/`, `rustc --version` matches `tools/rs/rust-toolchain.toml`.
2. luau runs a script: `echo 'print("ok")' > /tmp/probe.luau && luau /tmp/probe.luau` prints `ok`.
3. The Rust tools build and one suite passes: `tools/rs/bin/run_suites --only no_absolute_paths` ends with
   `DONE 1 passed, 0 failed`. The first run builds the crates, which takes minutes.
4. The gate: `tools/rs/bin/code_quality --self-test` is quick. `tools/rs/bin/code_quality` is the full gate, a heavy run
   (run it in the background with a log, [`BUILDER.md`](../BUILDER.md) "Heavy runs"); its last line is `ALL PASS`. A
   missing tool fails it by name.
5. The PATH tools: `command -v mwait mstatus msizes mcheck` prints a path for each.
6. Studio: `claude mcp get Roblox_Studio` reports `Connected`, and with a serve running the Rojo plugin connects to it.
