# Codex instructions for DALBIT

DALBIT is the repository for MOONLIGHT (달빛), a Roblox restaurant and social
experience set in Seoul. Work from the repository root unless a command says
otherwise. Keep paths portable across checkouts.

## Start with the task

An assigned agent follows its role's reading list first. A fresh `playtest`
reads only its role, operational guidance and checklist. Skip general onboarding,
source inspection and Git checks for that role.

1. Read [the handoff](docs/HANDOFF.md). Use [the operations index](docs/ops/README.md)
   to open procedures for the task. For setup and tool pins use [setup](docs/ops/setup.md).
   Leave global configuration and installations to the user.
2. For numbered work, find the brief in `docs/prompts/`. Its numbered items,
   recorded answers and accepted designs define scope. Check [decisions](docs/DECISIONS.md)
   for constraints. Treat dated handoffs as leads. Verify the branch, worktree,
   working changes and any relevant live state before acting.
3. Before code, construction or briefs, read the opening and applicable sections
   of [the binding rules](docs/ops/rules.md) in full, including **Code quality**
   for implementation and **Hooks** for guarded operations. Role process rules
   take precedence over topic docs. Record standing decisions and process
   improvements in the owning project doc, or relay them to the director.

## Working in Codex

**Codex Computer Use is banned for all project work**, including subagents,
browser and desktop automation via `cua_repl`, and fallback attempts. Never
delegate it. Roblox Studio MCP plugin and player input are allowed within
the assigned role. Report blockers when permitted tools cannot proceed.

For a direct request, stay within its scope. Reading a handoff does not start
a phase, assign place access or authorize a push. Keep existing Claude workflows
intact. Claude slash commands, model names, tool names and hooks are specific
to that host. Use Codex's available tools and enforce the project safeguards
yourself even when no hook runs.

When asked to direct or resume MOONLIGHT, keep the director in the main
conversation. Read [Codex delegation](docs/ops/codex.md), use
`$moonlight-director` and follow [Taking the role](docs/DIRECTOR.md#taking-the-role-zero-context-start).
Delegate to the named project agents as that workflow requires. For a role
question, explain the workflow without starting it.

Before delegating or acting as a project agent, follow [Codex delegation](docs/ops/codex.md).

## Find the source

- [Rojo's project file](default.project.json) maps disk paths to services.
  Use the **Architecture map** in [CLAUDE.md](CLAUDE.md) to locate a subsystem,
  then read the header contracts of modules you change or call. Check symlinks
  before editing. Runtime code lives under `studio/`, including service trees
  in `studio/services/`. Build and context constructors run in Edit mode only.
- Use [architecture patterns](docs/ops/architecture.md) for modules, remotes,
  shared state and file splits. Give each attribute, remote and instance tree
  one owner. Keep pure logic testable offline and Roblox wiring thin. Use
  `--!strict`, typed APIs, named constants and existing helpers. Migrate touched
  code. Keep comments about current behavior.
- Read named values through [Kit](studio/build/Kit.luau). Follow its header
  to the owning section, often in `studio/services/ReplicatedStorage/DalbitShared/`.
  Avoid copying literals into defaults, tests or comments.
- For layout, start with [the plan source](plans/render_plan.py). Pass both
  [plan checks](docs/ops/plan.md) and [regenerate Plan](docs/ops/build.md).
  Follow generator headers for other generated outputs. For construction,
  reserve keep-outs first, cache by element fingerprint and check locally.
  For ECLIPSE or Hanmadang stage, fixture, movement or repertoire changes,
  follow the [movement data procedure](docs/detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure).
- New tools belong in [the Rust workspace](tools/rs/README.md). Use the active
  Rust wrappers. Python is frozen. Follow **Tooling is Rust** for generator
  changes and ports. Preserve byte parity and use a checkout-specific target.

## Verify changes

Apply [Verify once](docs/ops/rules.md#verify-once) in every session and role.
Reuse passing checks and avoid duplicate offline builds and rehearsal copies.

- For Luau behavior changes, update offline tests in the subsystem's `tests/`.
  Each new pure module needs a test with its run command in the header. Run new
  tests directly if suite discovery misses them.
- Select affected suites with `tools/rs/bin/which_suites --files <paths...>`
  for local edits or `tools/rs/bin/which_suites <base-ref>` for a committed range.
  Include shared readers. Skip unrelated folder-only matches locally. For a nonempty focused selection run
  `tools/rs/bin/run_suites --cache --only <name>`, repeating `--only` per suite.
  Reserve full runs for the delivery procedure. For Rust run `./check.sh`
  from `tools/rs/`.
- For changed Luau files, use a fresh temporary directory and run the following
  from the root. Set `file` to each changed path and reuse the sourcemap.

  ```sh
  scratch=$(mktemp -d)
  rojo sourcemap default.project.json -o "$scratch/sourcemap.json"
  luau-lsp analyze --formatter=plain --defs=tools/luau/globalTypes.None.d.luau --sourcemap="$scratch/sourcemap.json" "$file"
  selene "$file"
  stylua --check "$file"
  ```

- Share one final Luau gate result across the batch. Use the landing gate for
  delivery or `tools/rs/bin/code_quality --check-new` once for a standalone
  handoff. Report the last three lines and fix failures. Follow **Runs
  and waits** in Builder for long jobs, using background execution, separate
  logs and `mwait`. Stop only your own processes. For authorized landing,
  `tools/land.sh` owns the candidate gate, rebase and push.
- Never bypass the [gate](docs/ops/gates.md), raise counts, edit its exceptions,
  source, wrapper or cache, or hand-edit a baseline. Report unmet counts to
  the user. Report checks actually run, failures and unverified behavior.

## Protect shared places

- Before exploring or changing a place, read the opening, sections 1–4 and 17
  and every relevant section of `studio/Workspace.README.lua` in full. Locate
  boundaries with `grep -n -B1 -E '^-{4,}$' studio/Workspace.README.lua` and
  read ranges separately. Keep the mirror current. Rojo syncs it via
  `studio/readme/README.server.lua`.
- Follow [Studio MCP](docs/ops/studio-mcp.md) and [place access](docs/ops/place.md).
  Call `list_roblox_studios` first, select by place ID and use the returned
  Studio ID. Match MOONLIGHT against `servePlaceIds` in the root project file.
  Confirm before modifying the game. An answered brief covers its scope.
  Palette, Finish and Lighting changes require explicit user approval.
- Respect the current holder and one writer at a time. Use test places for
  trials. For an authorized MOONLIGHT rebuild, compare the trial against the
  expected diff before swapping. Stop on unexpected changes. Keep HTTP disabled
  except for the documented [band logger](docs/ops/adding-music.md) procedure.
- Only the director manages [Rojo](docs/ops/rojo.md#connected-and-reconnecting),
  including autonomous plugin connects and disconnects via Roblox Studio MCP. Use the main clone's
  `tools/director/places.sh`. The default GitHub clone name `DALBIT` works
  as-is. Test worktrees have separate names in the script. Never move served
  checkouts manually or use Git stash. Coordinate any change that removes a
  served folder or its last file with the director first. Ignore the transient
  WebSocket 400 message.
- For Play, use a fresh playtester following [the Play role](.claude/agents/playtest.md).
  Test player actions against live state. Stop Play before requesting a save.
  Keep [captures](docs/ops/captures.md) local under `docs/*-captures/`, never
  commit them, and describe the evidence in words.
