# Onboarding a new developer

Open this when you join the project: the path from a fresh machine to your first change, in order. Each step points to
the doc that owns it; read that doc for the detail. With Claude, `/moonlight-onboarding` walks you through these steps.

Work here runs through Claude Code sessions in roles (a director, its builders and their helpers), so most steps below
are about which role does what and which doc or skill it reads.

## 1. Set up the machine

- Follow [setup.md](setup.md): the required tools, their pins (each pin lives in one file setup.md names), the
  optional ones and the "Verify" section.
- In Claude Code, `/moonlight-developer-install` checks each tool against its pin and hands you the install commands.
  You run them yourself: agents never install tools or change the machine's global configuration
  ([rules.md](rules.md) "Never change the machine's global configuration").
- Done when every "Verify" step in setup.md passes, including `claude mcp get Roblox_Studio` reporting `Connected`.
  Its last check, the Rojo plugin connecting to a serve, needs a running serve: finish it in section 5.

## 2. Learn what the project is

Read in this order:

1. [`README.md`](../../README.md): what the game is and the repo layout.
2. [`docs/HANDOFF.md`](../HANDOFF.md): the entry point for anyone; where the current state lives.
3. [`CLAUDE.md`](../../CLAUDE.md) "Architecture map": the code folders, where each maps in the place, and the docs.
4. `Workspace.README`, the place's own README (mirror [`studio/Workspace.README.lua`](../../studio/Workspace.README.lua)).
   It is very long: read it by section, never whole. CLAUDE.md "For everyone" names the sections to read first (the
   opening, sections 1 to 4 and 17) and the `grep` that lists them; then read each section your task touches, in full.
5. [`docs/ROADMAP.md`](../ROADMAP.md) for the phases and [`docs/DECISIONS.md`](../DECISIONS.md) for every decision,
   with the user's words.

## 3. Roles and their skills

Each role has a skill under `.claude/skills/` that reminds a session of its rules. Invoke it when you take the role,
after a compaction, or when asked.

| Skill | Invoke when | It reads |
|---|---|---|
| `/moonlight-onboarding` | you are new to the project | this guide |
| `/moonlight-developer-install` | setting up or checking a machine, or a tool is missing or at the wrong version | [setup.md](setup.md) |
| `/moonlight-director` | you start or resume as director (the session that talks to the user, starts the Rojo serves and builders, and releases MOONLIGHT write turns) | [`DIRECTOR.md`](../DIRECTOR.md), [`DIRECTOR-HANDOFF.md`](../DIRECTOR-HANDOFF.md), [`M1-HANDOFF.md`](../M1-HANDOFF.md) |
| `/moonlight-builder` | a builder already at work needs a refresher (a new builder subagent starts from its agent file instead) | [`BUILDER.md`](../BUILDER.md), [rules.md](rules.md) |
| `/moonlight-designer` | designing a phase or feature with the user, or writing a `docs/detail-notes/*-design.md` | [`HANDOFF.md`](../HANDOFF.md), [`DECISIONS.md`](../DECISIONS.md), [`ROADMAP.md`](../ROADMAP.md) |
| `/moonlight-reviewer` | a read-only code review (brief 32 or a branch) or an independent phase review | [review.md](review.md), [rules.md](rules.md) "Code quality" |
| `/moonlight-playtest` | before any Play run, when briefing a Play-test subagent, or when acting as one | [studio-mcp.md](studio-mcp.md) |
| `/session-progress` | you want one progress diagram across every director in the session | the directors' reports |

A new session that should run the project takes the director role: CLAUDE.md "Read by role", then
`/moonlight-director`. Builders never talk to the user; the director asks every question.

The subagent roles live in `.claude/agents/`, and each file holds its own rules:

| Agent | Started by | Does |
|---|---|---|
| `builder` | the director | owns a topic area across phases ([`docs/builders/README.md`](../builders/README.md)) and delegates the rest of this table |
| `implementer` | a builder | every code change, one per sub-task, under the code-quality rules and gate |
| `playtest` | a builder, for every Play run | one Play run, a new one each time |
| `studio-reader` | the director or a builder | read-only Studio questions outside Play |
| `moonlight-writer` | a builder, once the director releases the turn | one MOONLIGHT write turn |
| `reviewer` | the director | read-only reviews, one report each |

When to delegate and which model to use: [subagents.md](subagents.md).

## 4. The Roblox places

Open the places in Roblox Studio and confirm each one through the Studio MCP by placeId, never by name or position
([studio-mcp.md](studio-mcp.md) "Picking the instance").

- **MOONLIGHT, placeId `104997607967276`: the game.** Rojo serves it from the main checkout. Only the apply step
  happens here: a change already built and checked in a test place lands on main, is rebuilt or swapped in during a
  MOONLIGHT write turn, and gets one short Play check. One holder writes at a time ([place.md](place.md) "The place is
  shared").
- **The test places:** builds, gates and Play checks run here, in parallel with MOONLIGHT. Nothing in them ships and
  they are not saved. Each has its own checkout beside the main checkout (under `$MOONLIGHT_ROOT`), served live by
  Rojo. What the documented ones hold ([studio-mcp.md](studio-mcp.md) "Picking the instance"):
  - **TestPlace2:** the full world (the Building, the context and the district), for context, district and Sky
    Garden work.
  - **TestPlace:** the Building only, for Building, lift, NPC and UI work.
  - **TestPlace3:** an empty place; builders build the world they need there from code.
  - **TestPlace4 to TestPlace8:** further test places the director assigns to builders by area. Which are open and
    who uses each is in [`DIRECTOR-HANDOFF.md`](../DIRECTOR-HANDOFF.md).
- **Ports and placeIds:** the `DIR` and `PLACE` arrays in [`tools/director/places.sh`](../../tools/director/places.sh)
  are the one source for each place's port, checkout and placeId; [rojo.md](rojo.md) "Ports" lists the same table.
  Read them there rather than from memory.
- **Which to open:** always MOONLIGHT; test places only as the work needs them (zero is fine). The director asks which
  are open when it takes the role, and asks you to close one once no Play is queued for it.
- **Accepted users:** a console line that `notnorminal` or `spicyrotato` joined the live editing session, or a
  `__Rojo_SessionLock` naming either, is expected and needs nothing ([studio-mcp.md](studio-mcp.md) "Picking the
  instance").
- **Saving:** only the user saves a place, and nothing waits on a save ([place.md](place.md) "Approval and saving").

## 5. Rojo

Rojo syncs the scripts under `studio/` into each place; it is how code reaches the places, never retyping a module
through a tool call ([place.md](place.md) "How to write"). Built geometry does not
sync: a place's Building stays as last built until a build runs. Full detail: [rojo.md](rojo.md).

### Serving

The director owns every serve, keeps them on while the session runs and stops them at close-up
([rojo.md](rojo.md) "Who runs it"). Builders never start, stop or repoint Rojo. The director's commands, in
[`tools/director/places.sh`](../../tools/director/places.sh) (its header documents each):

- `places.sh serve <port>...` starts a serve per port and checks each answers. Serving MOONLIGHT's port also starts the
  main auto-pull: a loop that fast-forwards the main checkout to `origin/main`, so every push to main reaches MOONLIGHT
  without anyone touching the checkout.
- `places.sh move <port> <sha>` moves a test-place checkout to a commit, after the folder check and the project-file
  check pass, and prints the size compare to run. MOONLIGHT's checkout moves only by the auto-pull.
- `places.sh status` shows every serve and the auto-pull: pid, HTTP code and checkout HEAD.
- `places.sh stop` stops every serve and the auto-pull, at close-up only ([`PAUSE.md`](../PAUSE.md)).

### Connecting the plugin

Only the user presses Connect. In each place's Studio window: the Plugins tab, the Rojo plugin, address `localhost`
and that place's port (from `places.sh` or [rojo.md](rojo.md) "Ports"), Two-Way Sync off, then Connect and accept the patch
([container.md](container.md) "Windows from scratch" step 5; the first-connect checks are in
[`rojo-setup.md`](../detail-notes/rojo-setup.md) "First connect"). After every serve start the director asks you to
connect and waits for your answer before any other step ([rojo.md](rojo.md) "Connected, and reconnecting"). A console
line `Rojo Disconnected from an error: WebSocket error: 400` is transient: don't act on it.

### The project files

- `default.project.json` (repo root) maps the `studio/` folders into the place; MOONLIGHT's serve uses it. Where new
  code goes and how a file name becomes a script type: [rojo.md](rojo.md) "How it maps the place".
- `testplace.project.json` is untracked: `places.sh` writes it in each test-place checkout from `default.project.json`
  with `servePlaceIds` pinned to that place, so a serve only syncs into its own place.
- New and edited files inside mapped folders sync live. Only a project-file change needs a serve restart and a
  reconnect, and only the director makes one ([rojo.md](rojo.md) "The test places' project files").

### The quirks you must know

All in [rojo.md](rojo.md) "Rojo quirks":

- **A vanishing folder crashes the serve.** Deleting a folder, removing a folder's last file or swapping
  `Mod/init.luau` for `Mod.luau` crashes `rojo serve` when it reaches a served checkout; a file delete or rename inside
  a surviving folder is safe. Run the one-line folder check from that section before merging, and send any output to
  the director.
- **The probe-file fix for stale folders.** A range that deletes and adds files in a folder can leave some modules
  missing or with old Source in the place. Adding a new file to each affected folder brings them in; delete it after.
- **The size compare before a Play.** After a merge or checkout move like that, compare every mapped script's Source
  size in the place with the disk (`msizes` on the disk side, `PlayKitSizes` in the place). Play and publishing wait
  until every size matches.
- **Symlinks.** A new symlink under a mapped path doesn't sync under a running serve: use a regular file. An edit to a
  symlink's target needs the probe file in the link's folder.

### Never write into the main checkout

The main checkout is what Rojo serves into MOONLIGHT, so any edit, checkout, stash, pull or rebase under its `studio/`
writes straight into the live game. Changes reach it only by landing on main. Work in your own worktree
([`BUILDER.md`](../BUILDER.md) "Never write into the main checkout"; [merge-and-record.md](merge-and-record.md)
"Worktrees and main"). The project's hooks deny the routes ([rules.md](rules.md) "Hooks").

## 6. The Studio MCP

Claude reads and drives Studio through the `Roblox_Studio` MCP server. Read [studio-mcp.md](studio-mcp.md) before the
first Studio call in a session: loading the deferred tools with ToolSearch, calling `list_roblox_studios` first and
picking by placeId, the restricted capability of `execute_luau`, long runs that must yield, and Studio's quirks. The
rules for writing to and playing in a place are in [place.md](place.md).

## 7. How work flows

1. **Design.** The director (or a `/moonlight-designer` session for a phase) settles every question with the user. The
   answers go into a brief, `docs/prompts/NN-*.md`, whose numbered items are the spec ([briefs.md](briefs.md)), and
   decisions into [`DECISIONS.md`](../DECISIONS.md).
2. **Build in a worktree.** The director routes the work to a builder by area; the builder works in its own worktree
   and branch, with an `implementer` per code change. Layout changes go through `plans/render_plan.py` first
   ([plan.md](plan.md)).
3. **Check.** The offline suites and the code-quality gate ([gates.md](gates.md) "Every offline suite" and "Code
   quality"). Long runs go in the background with a log ([`BUILDER.md`](../BUILDER.md) "Runs and waits"). Never
   circumvent, bypass or work around the gate; if code can't meet a count, stop and report it ([rules.md](rules.md)
   "No working around the gate").
4. **Play in a test place.** The director moves the place's checkout to the commit; a new `playtest` subagent runs the
   checklist (`/moonlight-playtest`), only for what offline tests can't show.
5. **Land on main.** `tools/land.sh` rebases, checks and pushes a branch to main ([`BUILDER.md`](../BUILDER.md)
   "Landing on main"). Builders run it with `--dry-run` and hand the director the sha; the director lands it with
   `--sha`. The auto-pull then brings main into MOONLIGHT's checkout and Rojo syncs the scripts. Commits and records:
   [merge-and-record.md](merge-and-record.md).
6. **MOONLIGHT write turn.** Build code (`studio/build`, `studio/context`) on main is not live until its root is
   rebuilt in MOONLIGHT. The director releases the turn; a `moonlight-writer` runs the expected diff, the sibling
   build, the trial diff, the swap and the gates ([place.md](place.md), [build.md](build.md)).
7. **The user saves.** Only the user saves MOONLIGHT. Nothing waits on a save; once a turn's Play passes, the
   director sends a notification asking for one ([`DIRECTOR.md`](../DIRECTOR.md) "No save gates"). What else only the user can do (uploads, badges, ids) is in
   [`USER_REQUIRED_ACTIONS.md`](../../USER_REQUIRED_ACTIONS.md).

Questions for the user and how the user works: [questions.md](questions.md).

## 8. The rules newcomers trip on

The full set is [rules.md](rules.md), read by section; these catch most newcomers.

- **Rules live in the repo.** A new standing rule from the user goes into the doc that owns it, not into Claude
  memory, and a process improvement is written into its owning rule at once (CLAUDE.md "For everyone";
  [`DIRECTOR.md`](../DIRECTOR.md) "Improvements become rules").
- **Tooling is Rust.** New tools are Rust crates in `tools/rs/`, and new work uses the Rust tools on main
  ([rules.md](rules.md) "Tooling is Rust").
- **No magic values.** A value with one home (Kit, Plan, a constant table) is read from it, never copied
  ([rules.md](rules.md) "Values have one home" and "Code quality").
- **Never commit captures.** They are local files under `docs/*-captures/`, which git ignores
  ([captures.md](captures.md) "Captures are ephemeral").
- **Never change `HttpEnabled`** or load code over HTTP; the one exception is in [rules.md](rules.md) "Hooks".
- **Asset names** are plain names of the motion or object that no safety classifier could flag
  ([rules.md](rules.md) "Asset names").
- **Palette and Lighting are frozen**: ask the user before changing them ([rules.md](rules.md) "Values have one
  home").
- **Never change the machine's global configuration**: a missing tool is a request to the user
  ([rules.md](rules.md) "The user's global rules").

## First-day checklist

- [ ] Every "Verify" step in [setup.md](setup.md) passes (`/moonlight-developer-install`).
- [ ] Read README.md, HANDOFF.md, CLAUDE.md's "Architecture map", and the `Workspace.README` sections CLAUDE.md "For
      everyone" names.
- [ ] Studio is open on MOONLIGHT, and `list_roblox_studios` shows it with placeId `104997607967276`.
- [ ] You know which test places are open, and each shows in `list_roblox_studios` with the placeId from
      `places.sh`.
- [ ] The director's serves are up (`places.sh status`), and you have connected the Rojo plugin in each open place,
      Two-Way Sync off.
- [ ] You know your role and have invoked its skill.
- [ ] You have read [rules.md](rules.md) "Code quality" and "Hooks", and [rojo.md](rojo.md) "Rojo quirks".
- [ ] Your first change is in your own worktree, never the main checkout.
