# Brief 84: the repository in a Linux container

The user, 2026-11-20: "I also want this repository to be supported inside a docker container ie Linux so work can be
done on different environments including windows hosts". Owner: the linux builder (`docs/builders/linux.md`).

## The user's answers (2026-11-20)

- What works inside the container, besides the code tools, tests, code check and landing (always in): the user chose all
  three of "Rojo serve to Studio" (Rojo runs in the container with its ports published, so Studio on the Windows or Mac
  host connects to it as today), "Claude Code inside" (the director and builders run in the container, so a Windows host
  needs only Docker and Studio) and "Blender mesh pipeline" (Blender in the container for the mesh exports).
- Keeping it working: "Check only on tooling changes (Recommended)": a landing that touches the tools, scripts or the
  container files also builds and runs the tests in the container; other landings don't pay for it.
- Blender on the arm64 Mac (official Linux Blender may be x86_64 only): "Container Blender on PC only (Recommended)":
  Windows and Linux PCs get Blender 5.3 in the container; on the Mac the container prints a skip line and the Mac's own
  Blender keeps doing the exports.
- The Studio MCP from inside the container: "Yes, bridge it (Recommended)": a host bridge carries Studio's MCP into the
  container, listening only on this computer, so a Windows host runs the full director and builders from the container.
- Director's calls (2026-11-20): the image mirrors macOS's `/private/tmp` (with `/tmp` linked to it) instead of editing
  the path constants; one full-suite run in the container, under the pool and with no Play live, lists the Linux-red
  suites before item 5's landing check goes live.

## Items

1. **The image.** One Dockerfile (and a compose file) at a pinned Linux base with pinned versions of everything the
   repo runs: the Rust toolchain, `luau`, `luau-lsp` with the pinned Roblox definitions, `rojo`, git, Blender, Claude
   Code, and the Python the frozen tools still need (unchanged; no new Python). The repo is mounted, not copied.
2. **Portable paths and commands.** Every hard-coded macOS path (`/Users/...`, `/private/tmp/...`) and macOS-only
   command (`sips`, BSD `sed -i ''`, `open`) in the tools, scripts, hooks, agent files and skills either derives its
   path from the checkout or a variable, or has a Linux equivalent; behaviour on the Mac is unchanged. The machine pool,
   prebuilt cache, gate cache and job folders work under Linux paths.
3. **Rojo to the host.** `places.sh serve` in the container binds so the published ports reach Studio on the host
   (Windows and Mac), with the same port table; the auto-pull runs there too.
4. **Claude Code inside.** The project's `.claude/` hooks, agents and skills work in the container; the MCP connection
   to Studio on the host is documented (and wired if the Studio MCP can reach across).
5. **The landing check.** `land.sh` runs the container build and its tests only when the range touches the tools,
   scripts or container files (the user's answer); Docker absent on a machine is a clear skip line, not a failure.
6. **Docs.** `docs/ops/container.md`: start, connect Studio, run a builder, and what differs on Windows.
7. **A movable folder** (the user, 2026-11-20: "Please generalize the file and folder paths in this repo, as I want to be
   able to move the folder in the future"; rule: `docs/ops/rules.md` "No absolute paths"). Every absolute home path in the
   repo (about 138 lines in 80 files when written: tools, scripts, places.sh's checkout table, the dash, test fixtures,
   the ops docs, the builder and handoff files, briefs, detail notes and records) becomes relative to the checkout or to
   `$MOONLIGHT_ROOT`, which the tools derive from the main checkout's parent unless it is set. A test fixture that
   recorded a path is regenerated with the path normalized. A guard check (in the existing gate or a which_suites suite,
   not a new landing step) fails on a new absolute home path. Moving the folder then needs no edit; git's worktree links
   are repaired with `git worktree repair`, documented in `docs/ops/container.md`.

## The Windows desktop as a second machine (the user, 2026-11-20)

The user: "I want to later run Roblox Studio and a copy of this repo on my windows desktop so we can offload more
compute and playtests to there." Answers:
- How it takes work: "Its own claude session with /rc enabled so you can talk to it": Claude Code runs on the Windows
  desktop in the container, with its own clone, Studio and test places, and Remote Control on, so the Mac director
  messages it with SendMessage.
- What it takes on: "Playtests, Test and check runs, Whole builders".

8. **Windows bring-up.** A checklist in `docs/ops/container.md` "Windows from scratch" that the user follows once on
   the desktop, ending in a proof: the container builds (amd64, with Blender), `mbridge.exe` carries Studio's MCP in,
   a container Rojo serve reaches Windows Studio, one suite and the code check pass, and Claude Code starts with
   Remote Control on. Each step's expected output is written down, so a failure is named, not guessed.
9. **Two machines, one main.** `docs/ops/two-machines.md`: the Windows session is a peer director with its own
   builders and test places, landing its own work on main as the Mac director does. Work crosses machines by git
   only: a branch for a Play or a run elsewhere is pushed to origin by its director, and the result comes back by
   SendMessage. Which machine holds MOONLIGHT's writes (one holder at a time, as today) and which test places each
   machine opens are in the doc. Plays and runs offloaded to the desktop follow the same rules as on the Mac.

## Claude in WSL2, not in the container (the user, 2026-11-20)

The user: "I'm not going to permit a headless claude to run. Can the claude run inside wsl2 or must it be in windows?"
The desktop's director is a visible Claude session in WSL2 (like windows1), which reaches Studio's MCP directly
through `cmd.exe /c mcp.bat` (proved). Item 4's "Claude Code inside" the container no longer applies to the desktop.

10. **Native WSL setup.** One script (`docker/` keeps the pins; the script and the Dockerfile read the same pin list,
    so the versions can't drift) installs the container's pinned tools straight into WSL2's Ubuntu: Rust, luau,
    luau-lsp with the pinned definitions, rojo, stylua, selene, gh, jq, Blender 5.3 (amd64) and the PATH tools from
    `tools/rs`. The session in WSL then runs the hooks, suites, gate and `places.sh serve` natively. The container stays
    for the Mac's Linux checks (item 5). `docs/ops/container.md` "Windows from scratch" becomes the WSL steps.

