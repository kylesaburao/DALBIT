# Moonlight (Roblox)

Moonlight (달빛), a Korean BBQ restaurant on a two-floor "sky junction" ~600 m up a
Seoul megatall in the year 2100, built in Roblox from parts and built-in
materials.

## Read by role

- **Director** (asked to be, or continue as, the entry point that directs the
  phases and delegates them to builders): `docs/DIRECTOR.md`, then
  `docs/DIRECTOR-HANDOFF.md` (the live state). Update the latter when asked
  to stop or before compacting. On taking the role: confirm MOONLIGHT through the MCP, ask the user how many
  test places are open (zero is fine), start Rojo for each, then start the builders.
- **Builder** (the director's `builder` subagent, `.claude/agents/builder.md`): a long-term orchestrator that
  owns a topic area across phases. Read `docs/HANDOFF.md`, `docs/BUILDER.md`, your area file
  `docs/builders/<name>.md`, then your brief.
- **Anyone else**: `docs/HANDOFF.md`.

Each role has a repo skill that gives a fresh reminder of its rules: `/moonlight-director`,
`/moonlight-builder`, `/moonlight-designer`, `/moonlight-reviewer` and `/moonlight-playtest` (before any Play run). Invoke it when you take the role,
after compaction, or when asked.

## Builders and subagent roles

- **Builders are the director's subagents**, one per open test place and never fewer than one ("1 moonlight +
  >=0 test places has at least 1 builder"). Each owns a topic area (the map and the replacement procedure are in
  `docs/builders/README.md`) and keeps its durable state in `docs/builders/<name>.md`. Builders never talk to the
  user; the director asks every question. A subagent can't be compacted: a builder keeps its area until the user
  asks the director to replace it, then a new builder of the same name takes over from its file.
- **Subagent roles** (`.claude/agents/`), each enforcing its own rules:
  - `builder`: orchestrates an area; spawns the roles below.
  - `implementer`: every delegated code change, one per sub-task; enforces "Code quality" and the gate.
  - `playtest` (Sonnet): every Play run, a new one each time.
  - `studio-reader` (Sonnet): read-only Studio questions outside Play.
  - `moonlight-writer`: one released MOONLIGHT write turn (expected diff, sibling build, trial diff, swap, gates);
    stops on anything unexpected.
  - `reviewer`: read-only reviews (the director's phase review, brief 32).
  Simple work goes to Sonnet `general-purpose` helpers.

Then open a topic doc only when your task needs it:
`docs/ops/README.md` lists each one with when to open it.

## For everyone

- The game is the Roblox Studio place **MOONLIGHT** (placeId `104997607967276`),
  reached through the `Roblox_Studio` MCP server: call `list_roblox_studios`
  and pick the instance by placeId (`docs/ops/studio-mcp.md`).
- Confirm with the user before modifying the place; an answered brief is a
  standing yes within its scope (the process rules in the role docs).
- Read `Workspace.README` (mirror `studio/Workspace.README.lua`) before exploring or changing the place,
  by section: its opening, sections 1 to 4 (concept, coordinates, structure, clearance) and 17 (build workflow), and every numbered section the task touches, each in full; never the whole file at once (about 153,000 tokens; the user, 2026-11-11). The section list: `grep -n -B1 -E '^-{4,}$' studio/Workspace.README.lua`. Keep it current.
- Layout changes go through `plans/render_plan.py` first, with both checks
  passing (`docs/ops/plan.md`).
- **ECLIPSE or Hanmadang stage, fixture, movement, or repertoire changes:** follow
  [the saved movement-data update procedure](docs/detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure)
  before delivery. Geometry, exported show plans and generated movement data must agree.
- Palette and Lighting are frozen: ask the user before changing them.
- **Rules live in the repo** (the user, 2026-11-11: "I need these memories to be portable"): a new standing rule from
  the user goes into the doc that owns it (`docs/DIRECTOR.md`, `docs/BUILDER.md`, `docs/ops/*.md`, a role skill), not
  into Claude memory.
- **Improvements become rules at once** (the user, 2026-11-11: "if process improvements or efficiencies are identified, they should automatically be written into the agent rules and processes"): when anyone finds a process improvement or
  efficiency, it is written into the rule or procedure doc that owns it straight away, not left in a report or chat.
  Builders and helpers send it to their director, who writes it (`docs/DIRECTOR.md` "Improvements become rules").
  It edits or replaces the owning rule without growing the doc, and a rule a tool enforces shrinks to a pointer (the user,
  2026-11-11: "Yes, trim").
- **Tooling is Rust** (the user, 2026-11-11): new tools are Rust crates in `tools/rs/`; existing Python tools are
  rewritten whole, one at a time, to byte-identical parity (`docs/ops/rules.md` "Tooling is Rust", brief 62).
  **All future work is based on the Rust tooling** (the user, 2026-11-11): use the Rust tools on main (`mwait`, `mjob`, and
  each rewrite once switched), and write new building work against the Rust crates, never into a Python generator being
  replaced (`docs/ops/rules.md` "Tooling is Rust").
- **Construction architecture** (the user, 2026-11-11): every building script, generator or constructor reserves
  keep-out volumes first, builds per fingerprinted element with the cache, checks locally, and blocks only on visible
  FAILs; no fix-up loops (`docs/ops/rules.md` "Construction architecture").
- MOONLIGHT is an 18+ game: design gameplay for adults, never dumbed down (the user, 2026-11-11;
  `docs/ops/rules.md` "Play and players").
- Code quality (`docs/ops/rules.md` "Code quality"): no magic strings (names come from a constant table),
  `--!strict` and typed APIs in new code, small composed modules, no globals; migrate older code when a
  task touches it. The code-quality gate enforces it.
- **Gate tampering is forbidden (the user, 2026-10-31).** Circumventing, bypassing or working around the
  code-quality gate is a rule violation, whoever does it (director, builder, implementer, any helper) and
  whatever the justification. Each of these counts as an attempted workaround:
  - editing `studio/gates/code_quality_baseline.json` by any means (Edit, Write, sed, python, jq) other than a
    downward `--rebaseline` or taking the lower count per entry in a merge conflict;
  - running `--allow-raise`, or "restoring" a higher count from HEAD, main or another branch;
  - running `--rebaseline` after adding debt, so the new debt becomes the baseline;
  - changing the gate script, its thresholds or its file list, skipping or disabling it, or marking a failure
    "known" to get past it;
  - reasoning that a raise "isn't really a raise", "only matches HEAD" or "is just noise".
  If the code can't meet the count, stop and report it up; only the user can accept a raise. A baseline merge
  conflict takes the lower count per entry, then the code is fixed. `docs/ops/rules.md` "No working around the
  gate".
  A new file starts at 0 analyze diagnostics (the user, 2026-10-31: recording a new file's diagnostics counts as
  adding debt). With the gate's Roblox type definitions (luau-lsp, below), runtime scripts can reach 0 too.
  The gate enforces the ratchet: `--rebaseline` writes nothing and fails if any count rose or a new file has any
  non-zero count, and on success prints `RATCHET DOWN ONLY` with what went down. A downward `--rebaseline` is
  allowed and expected after a fix.
- **luau-lsp, the Roblox-aware type checker** (the user, 2026-10-31). The code-quality gate's analyze step runs
  `luau-lsp` 1.70.1, installed at `~/.local/bin/luau-lsp` (on PATH) from its official GitHub release
  (`JohnnyMorganz/luau-lsp`, `luau-lsp-macos.zip`); there is no Homebrew formula.
  - Per file, the gate runs `luau-lsp analyze --formatter=plain --defs=<repo>/tools/luau/globalTypes.None.d.luau
    --sourcemap=<temp> <absolute file path>` and charges each file only its own diagnostics.
  - The Roblox type definitions are pinned at `tools/luau/globalTypes.None.d.luau` (tag 1.70.1; `tools/` isn't
    Rojo-mapped or in the gate's scope). A copy for ad-hoc runs is at `~/.local/share/luau-lsp/globalTypes.None.d.luau`.
  - The sourcemap comes from a one-shot `rojo sourcemap default.project.json -o <temp>` per run (not a serve), so
    `require(script.Parent.X)` and relative string requires resolve.
  - Plain `luau-analyze` (Homebrew `luau`) can't load definitions and reports every Roblox global and type
    (`game`, `Instance`, `Vector3`, `BasePart`) as unknown: about 96% of its count was that noise (5,139
    diagnostics under it, 180 under luau-lsp with the definitions).
- `studio/build` merges to main only at its owner's MOONLIGHT turn, except Kit values no Build or context
  constructor reads, which merge with their scripts, and type-only edits that change no value or built output
  (`docs/ops/rules.md` "When studio/build merges").
- Asset names (the user, `docs/ops/rules.md` "Asset names"): anything the user uploads (animations, sounds,
  images, meshes) gets a plain name that no safety classifier could flag. Roblox rejected "TipsySway". Name the
  motion or the object, never intoxication, alcohol, drugs, violence, bodies or slang.
- **Never commit screen captures** (the user, 2026-11-02, `docs/ops/captures.md` "Captures are ephemeral"). They
  are local diagnostic files: save them under `docs/*-captures/`, which git ignores, and never `git add -f` one or
  move one to a tracked path. A doc or report that cites a capture gives its path and says in words what it shows,
  since the file may be gone later. Committed images are only design material: `docs/ui-spec/`,
  `reference-images/`, `docs/detail-notes/` and the plan render.
- Rojo quirks (the user, `docs/ops/rojo.md` "Rojo quirks"):
  - A Studio console line `Rojo Disconnected from an error: WebSocket error: 400` is transient: the plugin stays
    connected. Don't act on it, restart a serve or ask the user to reconnect.
  - A folder vanishing crashes the serve; a file delete doesn't. Files may be deleted or renamed while their folder
    survives, with no restart or reconnect. Deleting a folder, removing a folder's last file or swapping `Mod/init.luau`
    for `Mod.luau` crashes `rojo serve` as it reaches a served checkout, so check each range first (the one-line check
    in `docs/ops/rojo.md` "Rojo quirks") and bring any such range to the director for a serve plan.
- Things only the user can do (asset uploads, Roblox badges, ids to pass back) live in
  `USER_REQUIRED_ACTIONS.md`, which the director keeps current; builders report items to the
  director as they become ready.
- Decisions: `docs/DECISIONS.md`. Phase order: `docs/ROADMAP.md`.
  References: `reference-images/`.

## Architecture map

The code is Luau under `studio/`, synced into the place by Rojo from `default.project.json`. Each folder
maps to one place location, and a folder's `client/` goes to ReplicatedStorage under the same name. Each
module's header comment is its contract: what it owns, its API, and its Kit values. Tests live in each
folder's `tests/`; Rojo ignores them, and they run offline with `luau`.

**Data and build (Edit time; never run at server start):**
- `studio/build/` → ServerStorage.DalbitBuild.
  - `Kit.luau`: every named value (Palette, Finish, Light, Display, Food, Npc, Lifts, Settings and the
    rest). Nothing hard-codes a value Kit names.
  - `Plan.luau`: layout data, exported from `plans/render_plan.py`.
  - `Build/*.luau`: the constructors, per system and zone: Structure, Facade, Core, Stair, Walls, Dining,
    Hall, Fitout, Furniture, Props, Service, Club, Moon and the rest.
  - `Snapshot.luau`: the per-model sums the gates compare.
- `studio/context/` → ServerStorage.DalbitContext.
  - the skyline and towers, the ground district and its plan, traffic, shops, the Sky Garden, the sky
    ceiling;
  - generators `*_plan.py` produce `*Plan.luau`, which is never hand-edited;
  - `Build5o.luau` is the place build entry point.
- `studio/services/ReplicatedStorage/DalbitShared/`: symlinks to Kit and Plan, so clients can read them.
- `plans/`: the plan source and its checks: `render_plan.py`, `export_luau.py`, `npc_approaches.py`.
- `studio/gates/`: offline and Studio gates: locks, joints, clearances, pathfinding.
- `studio/anim/`: `build_anims.py` generates the keyframed animations into `out/` (→
  ServerStorage.DalbitAnims, which the user uploads).
- `studio/readme/` → Workspace.README, the place's own README. Read it before place work; it mirrors to
  `studio/Workspace.README.lua`.

**Runtime systems:**

| Folder | Place location | Owns |
|---|---|---|
| `studio/services/ServerScriptService/DalbitFood` and `.../ReplicatedStorage/DalbitFood` | ServerScriptService.DalbitFood, ReplicatedStorage.DalbitFood | The food loop: menu and orders (Menu, MenuRules), tables and places (Tables, Setting, PlaceRules), eating (Eat, Interact), the grill (Grill), models (FoodModels, FoodRecipes, TableDetail), the MENU panel and tablet clients. Contract: `docs/detail-notes/6b/interfaces.md` |
| `studio/services/.../DalbitBars` | ServerScriptService.DalbitBars (+ client) | Delivery at bar and tablet-place seats, and the champagne tower |
| `studio/services/.../DalbitCeleb` | ServerScriptService.DalbitCeleb | Celebrity visits: rules, runtime, looks, photocards, prompts |
| `studio/npc` | ServerScriptService.DalbitNpcs (+ ReplicatedStorage.DalbitNpcs) | NPC parties and staff. `Life.server.luau` is thin wiring over the `Life*` modules (`LifeController` the tick, `LifeState` the shared state); `Machine` is a party's states; `Seating`/`SeatGroups`/`Claims` are seats and reservations; `Service`/`Staff`/`Kitchen` are jobs; `NpcWalk`/`NpcManners`/`NpcFormation` are walking; looks are `NpcLooks`/`Garments`; clients are the seat prompt, host desk panel and party HUD |
| `studio/lifts` | ServerScriptService.DalbitLifts (+ client) | The six lifts and the service lift: dispatch, rides, displays and the lift HUD |
| `studio/club` | ServerScriptService.DalbitClub (+ client) | ECLIPSE: club NPCs, DJs and cues, dances, the rig and lights, the DANCE HUD, glowsticks, the camera shake |
| `studio/player` | ServerScriptService.DalbitPlayer (+ client) | Player features: settings and the mixer, sprint, emotes and the wheel, dance sessions, photo mode, events (folding into MOON in 6c1), the updraft, the shared HUD helpers (`HudText`, `EdgeSlot`) |
| `studio/sky` | ServerScriptService.DalbitSky (+ client) | The day's clock, weather, city lights, the staff sky panel |
| `studio/sound` | ServerScriptService.DalbitSound (+ client) | Zone playlists, ambience, music sync, footsteps |
| `studio/streets` | ServerScriptService.DalbitStreets | Ground pedestrians and the crossing signals |
| `studio/display` | ServerScriptService.DalbitDisplay | Publishes `Kit.Display` (the house UI look) for every client |
| `studio/first` | ReplicatedFirst | The loading screen |
| `studio/services/*` (other folders) | Lighting, SoundService, StarterGui, Teams and so on | Service properties and loose scripts (for example `DoorWords`) |

Conventions: pure-logic modules (no Roblox API, values passed in) sit beside thin runtime scripts, so
tests drive them offline (for example Grill, Interact, MenuLayout, Seating, CelebRules, BarRules). Each
file, attribute, remote and Instance tree has one owner, and other writers go through it.

**Docs:**
- `docs/ROADMAP.md`: phases and their status.
- `docs/DECISIONS.md`: every decision, with the user's words.
- `docs/HANDOFF.md`: everyone's entry point.
- `docs/BUILDER.md` and `docs/DIRECTOR.md`: the two roles. `docs/DIRECTOR-HANDOFF.md` is the live state
  (history in `-history.md`).
- `docs/prompts/NN-*.md`: phase and task briefs, with the user's answers recorded in them. A brief's
  numbered items are the spec.
- `docs/ops/`: procedures by topic; `ops/README.md` says when to open each (Rojo, studio-mcp, plan,
  gates, rules, release-check, subagents).
- `docs/detail-notes/<phase>/`: design and interface notes per phase (for example `6b-design.md`,
  `6b/interfaces.md`, `6c-design.md`).
- `docs/reviews/`: review reports. `docs/dashboard/`: the status dashboard.
- `docs/*-captures/`: captures from past phases, local only: capture images are gitignored and ephemeral
  (`docs/ops/captures.md`).
- `USER_REQUIRED_ACTIONS.md`: the user's to-dos (uploads, badges, ids).
