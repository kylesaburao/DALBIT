# Codex instructions for DALBIT

DALBIT is the repository for MOONLIGHT (달빛), a Roblox restaurant and social
experience set in Seoul. Work from the repository root unless a command says
otherwise. Keep paths portable across checkouts.

## Start with the task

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

For a direct request, stay within its scope. Reading a handoff does not start
a phase, assign place access or authorize a push. Keep existing Claude workflows
intact. Claude slash commands, model names, tool names and hooks are specific
to that host. Use Codex's available tools and enforce the project safeguards
yourself even when no hook runs.

- **Directing phases** — Read [Director](docs/DIRECTOR.md), [director handoff](docs/DIRECTOR-HANDOFF.md)
  and [gameplay handoff](docs/M1-HANDOFF.md). Coordinate briefs, user decisions,
  place access and review. Keep [user actions](USER_REQUIRED_ACTIONS.md) current.
- **Assigned builder** — Read [Builder](docs/BUILDER.md), the [area map](docs/builders/README.md),
  your area file and brief. Keep one owner per feature. Builders coordinate
  through the director. Work in the assigned worktree, away from served checkouts.
- **Delegated work** — Follow [delegation rules](docs/ops/subagents.md) and the
  matching role description in `.claude/agents/` for scope, access and reporting.
  Give each authorized helper its files, branch, worktree, contract and checks.
  Preserve read-only and independent roles. If a required role or capability
  is unavailable, report the gap and continue unaffected work.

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

- For Luau behavior changes, update offline tests in the subsystem's `tests/`.
  Each new pure module needs a test with its run command in the header. Run new
  tests directly if suite discovery misses them.
- Select affected suites with `tools/rs/bin/which_suites --files <paths...>`
  for local edits or `tools/rs/bin/which_suites <base-ref>` for a committed range.
  Include shared readers. With a nonempty selection, run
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

- Implementers run `tools/rs/bin/code_quality --check-new` once on final Luau
  before handoff and report the last three lines. Fix failures. Follow **Runs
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
- Only the director manages [Rojo](docs/ops/rojo.md). Use the main clone's
  `tools/director/places.sh`. The default GitHub clone name `DALBIT` works
  as-is. Test worktrees have separate names in the script. Never move served
  checkouts manually or use Git stash. Coordinate any change that removes a
  served folder or its last file with the director first. Ignore the transient
  WebSocket 400 message.
- For Play, use a fresh playtester following [the Play role](.claude/agents/playtest.md).
  Test player actions against live state. Stop Play before requesting a save.
  Keep [captures](docs/ops/captures.md) local under `docs/*-captures/`, never
  commit them, and describe the evidence in words.
