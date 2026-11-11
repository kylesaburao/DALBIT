# Binding build rules

Open before your first build or code change in a phase. These bind every
session and every brief; each brief restates the ones that matter for its
phase. The process rules at the top of [`BUILDER.md`](../BUILDER.md) and
[`DIRECTOR.md`](../DIRECTOR.md) override anything here.

## Layout and clearance

- **Layout changes go through `plans/render_plan.py` first**: edit it, run it
  (it prints the checks), make both checks pass (column clearance ≥ 6, exact
  walkability), re-render the PNG, then `export_luau.py`, then build. Commands
  in [plan.md](plan.md).
- **Clearance standard:** primary routes ≥ 12 studs, aisles ≥ 6, furniture and
  room walls ≥ 6 from any column, every seat, room, door and zone reachable.
  The one exception: UMBRA's aisles between seat groups are 3 (README §4, U10).
- **Seating floats off the walls** (the user, 2026-10-31: "In general, moving all furniture
  to hug the wall is bad form. You usually want seating arrangements to sit away from the
  wall"): seating groups (chairs, sofas, booths, benches with their tables) stand out in the
  room as arrangements with space behind them, not lined against walls. Wall-mounted pieces
  (shelves, cabinets, counters, ledges, built-in banquettes that belong to a wall by design)
  stay on walls. Exception: the HWA west nook's reading chairs, 1.5 off the library walls (the user,
  DECISIONS b21-15).
- **Context values go through `studio/context/context_plan.py` first**
  (README §17 item 7): tower slots, designs, tiers, the own tower, the taxi
  routes and motion. Run it, keep its checks passing (sun corridor, gap to
  the plate, taxi clearances), re-export `ContextPlan.luau` (never
  hand-edited) and merge it into main. Context finishes live in
  `Context.Finish`; the context reads building values from `Plan` and `Kit`
  read-only.

## Values have one home

- Layout goes in `render_plan.py` and is exported to `Plan`. `Plan.luau` is
  generated: re-run `plans/export_luau.py` after changing `render_plan.py`,
  never hand-edit it.
- Finishes and details go in `Kit`, with reasons. Build code reads
  coordinates from `Plan` and finishes from `Kit`; it never types plan
  coordinates or finish values (README §17). No stray numeric literals in
  Build: grep every module, Context included.
- **Frozen:** `Kit.Palette`, `Kit.Finish` and every Lighting value (README §7,
  §9), and the context's `Context.Finish` (README §20). Ask the user before
  changing any of them.

## Saved movement data for ECLIPSE and Hanmadang

Before changing either venue's stage/floor, rig, fixture transforms or limits,
aiming zones, movement settings/compiler, song analysis or playlist, follow the
[saved movement-data update procedure](../detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure).
The geometry owner and show owner deliver matching built geometry, exported plans
and generated numerics together; the final candidate must pass freshness validation.

## Code quality (the user, 2026-10-31)

The user's words: "I'm starting to suspect there's code debt, poor decisions and \"random shit\" thrown all
across the place. No magic string accesses, use types, compose behaviours and modules where appropriate.
New code should follow better practices, older code should be migrated over time."

Every new or changed Luau file follows these rules. Older code is migrated when a task touches it (the
touched function at least, the whole file when the task owns it). Any task may also take a migration as
its own scope.
- **No magic strings.** Attribute names, child and instance names, tags, remote names, event names, kinds
  and states come from one named constant table: the owning module's exported names, or Kit where Kit
  owns the value. Write `GetAttribute(ATTR.HeldItem)`, never `GetAttribute("HeldItem")`; the same goes for
  `WaitForChild`, `FindFirstChild`, `CollectionService` tags, `SetAttribute` and string comparisons on
  states. The exception is a string that appears exactly once and is that name's single definition.
- **Types.** New modules start with `--!strict` and type their public API (exported types for records
  like a party, a piece or a held item). Changed modules move to `--!strict` when the task owns the file.
  `any` only where a value really is dynamic: no `:: any` on a require, a deps table or a returned module to
  quiet the checker, since strict then checks nothing across modules. Require siblings with the string form
  (`require("./X")`), which keeps their types; a `:: any` added to reach 0 is a workaround, like any other.
  `luau-lsp analyze` (the gate's invocation, with the Roblox definitions in `tools/luau/`) on every new or
  changed file is clean, with no new warnings.
- **Compose behaviours and modules.**
  - one module, one responsibility;
  - pure logic (no Roblox API, values passed in) apart from thin runtime glue, so tests drive it offline;
  - behaviour built from small modules that a caller wires together, not from flags inside one large
    function;
  - no file grows past what one owner can hold. A file over about 1,000 lines, or close to Luau's 200
    local registers, is split before more is added (as 6b3-L does for Life.server);
  - no `_G` or `shared`, and no hidden module-level mutable state. Shared state lives in one explicit
    module that names its owner.
- **Explicit nil checks.** Write `x ~= nil` for any value that can be a table, `false` or `0`; never test
  such a value by truthiness. Never use `a and b or c` where `b` can be falsy. (Builder4's celebrity bug:
  a lobby list is a table, so it's always truthy.)
- **No silent failures.** Every early return, skip or fallback that loses work, or changes what the player
  sees, warns, naming the module and the reason, rate-limited where it can repeat.
- **Connection lifetimes.** Every `:Connect` is stored and disconnected, or registered with its system's
  cleanup helper (one small Janitor-style module, shared), so nothing outlives the NPC, table, HUD or
  session it belongs to.
- **Remotes trust nothing.** Each remote is defined in one module that names it. The server checks every
  argument's type and range, rate-limits per player, and never takes the client's word for positions,
  ownership, prices or points.
- **Yields and external calls** (DataStore, asset loads, HTTP, MarketplaceService) run in `pcall` with a
  bounded retry. Nothing yields inside a per-frame callback.
- **No deprecated APIs.** Use `task.wait`, `task.spawn` and `task.delay`, never `wait`, `spawn` or
  `delay`. `Instance.new(class)` gets its properties first and its `Parent` last.
- **Events over polling.** Use `Changed`, attribute signals and events rather than `while ... task.wait()`
  loops, and allocate nothing per frame in hot loops.
- **Guidance**, checked by reviews (brief 32) rather than the gate:
  - the client/server boundary: clients never require server-only modules, and ReplicatedStorage holds only
    what clients need;
  - functions at roughly 60 lines or fewer, with nesting about 4 deep at most;
  - naming: PascalCase for modules and types, camelCase for locals and functions, UPPER_CASE for constants,
    `is`/`has`/`can` for booleans; constant tables `table.freeze`d;
  - every new pure module ships with an offline test.
- **No duplicated helpers.** Before writing a helper, search for an existing one (HudText, EdgeSlot,
  NpcWalk, Kit's builders) and reuse or extend it.
- **Enforcement:** the code-quality gate (`studio/gates/tests/code_quality_test.py`) runs with every
  suite. It runs selene (Roblox standard library: deprecated APIs, unused and shadowed variables, suspicious
  conditions) and StyLua (one formatting style, check mode), each with a per-file baseline. It fails a new
  file without `--!strict`. It fails any file whose count of literal-string accesses
  rises above its recorded baseline. It fails any rise in a file's `luau-lsp analyze` diagnostics (Roblox type definitions from
  `tools/luau/globalTypes.None.d.luau`, a Rojo sourcemap of the project). It counts each file's `:: any` casts
  (code only, not comments or strings), ratcheted down only; a new file starts at 0. Baselines only go down; a task
  that migrates a file lowers its baseline in the same commit
  (`python3 studio/gates/tests/code_quality_test.py --rebaseline`).
- **Analyze in batches (the user, 2026-11-01).** "I want the lock to compass a batch for parallelism rather than
  waste trying to pipeline one script at a time." The gate's analyze step runs one `luau-lsp analyze` process per
  batch of files, each holding one slot of the machine pool, with a few batches per slot for load balance. Attribution
  is unchanged: a sentinel file after each file ends its block of output, and each file is charged only the
  diagnostics on its own lines in its own block, exactly as when analyzed alone (too-complex per file, a mirror charged
  to its own entry). A batch that times out or can't be split is analyzed file by file. Thresholds, the file list and
  the baseline are unchanged; `--per-file` and `--dump-analyze <out.json>` compare the two paths on one commit.
- **No working around the gate (the user, 2026-10-31).** Gate tampering is forbidden. Circumventing, bypassing or working around the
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
  conflict takes the lower count per entry (`python3 tools/gate/merge_baseline_lower.py <ours> <theirs> <out>`), then
  the code is fixed.
  A new file starts at 0 analyze diagnostics (the user, 2026-10-31: recording a new file's diagnostics counts as
  adding debt). With the gate's pinned Roblox type definitions (`tools/luau/globalTypes.None.d.luau`), runtime scripts
  reach 0 too.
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
- **The fast gate (the user, 2026-11-11: "Improve whatever necessary. This project has bloated to checks and processes
  rather than actually getting work done"; asked directly, "Yes, both").** The gate's runner is rewritten in Rust (brief
  62 order item 5's "gate's runner", moved ahead) with two speed changes the user approved, which are not tampering:
  (1) **incremental and cached**: it analyzes the changed files plus their reverse dependents (the sourcemap and require
  graph) and reuses every other file's result from `cache/`, keyed by a fingerprint of the file, its dependencies, the
  luau-lsp version, the definitions file and the configs (selene, StyLua, the gate's own); (2) **one pass per landing**:
  the downward `--rebaseline` and the gate share one analysis. The checks, counts, ratchet, file list and baseline stay
  exactly as they are. Before the switch: a full run and an incremental run at the same sha give byte-identical output,
  over at least five landed commits on main; after it, `--full` stays available and runs on demand. The switch commit
  moves the hook's protected paths ("Hooks" below) to the Rust gate's files. Faster algorithms and runtime inside the
  runner are in scope ("Tooling is Rust", the user's 2026-11-11 scope line) as long as the output stays byte-identical;
  any change to the checks, counts, thresholds, file list, ratchet or baseline is still tampering.
- **Whole-codebase debt:** brief 32 (the read-only review) maps the debt when the user asks for it, and its
  findings feed migration tasks.

## Architecture patterns (the user approved brief 33, 2026-10-31)

From d3's architecture proposal (`docs/reviews/architecture-proposal.md`, e4a37a42), which also holds each system's
parts (section 2.1), the owner of every cross-system fact (2.3) and the migration plan per area (4). New and changed
code follows these patterns; existing code moves to them by the migration plan, add-only.


One page. Each pattern names the file in the repo that shows it best.

**P1. A system's parts.** Names, Config, Remotes, API, State, pure Rules, thin wiring, `tests/` (table 2.1). The food
hand is the model: `Hand.luau` (names, no requires) → `HandRules.luau`, `Spots.luau` (pure) → `HandServer.luau`
(remotes, validation, limiter) → `HandClient.client.luau` over pure helpers → `tests/hand*.luau` (6b3-b2).

**P2. Names tables.** One frozen table per system, every name it owns, nothing else. Others import it; nobody retypes.
```lua
--!strict  -- studio/club/client/RaveNames.luau:1-16
RaveNames.MUSIC = "Music"
RaveNames.PREFIX = "Rave_"
```
A name another system owns is read from that system's table, never copied into yours (not `StreetNames.Inst.SkySync`).

**P3. Remotes.** Declared once with their classes; made by one idempotent creator; every handler checks types, the
pure rule, the per-player limiter, then acts.
```lua
-- 6b3-b2: ReplicatedStorage/DalbitFood/Hand.luau:172-184
Hand.REMOTE = table.freeze({ Hand = "Hand", HandResult = "HandResult", HandAim = "HandAim", Tablet = "Tablet" })
Hand.REMOTE_CLASS = table.freeze({ [Hand.REMOTE.HandAim] = "UnreliableRemoteEvent", ... })
-- 6b3-b2: ServerScriptService/DalbitFood/HandServer.luau:87-98
local function remote(name: string): Inst
	local r = remotes:FindFirstChild(name)
	if r == nil then r = Instance.new(Hand.REMOTE_CLASS[name]); r.Name = name; r.Parent = remotes end
	return r
end
local limiter = m.Interact.limiter(H.Gaps)
```
The handler shape is the sky's request entry (`Sky.server.luau:1105-1123`: type check, `target.ok`, gap, staff,
`StaffRules.refused`).

**P4. Handing state to another system: the owner's typed API (Q2).** The owner alone writes its state; another system
calls a function the owner exports, with a typed record. Reading attributes is free, with the owner's names.
```lua
-- studio/lifts/Lifts.luau:1487-1522: a narrow handle, the model to copy (add types)
function Lifts.service()
	...  serviceHandle = { floors = bank.floors, model = car.model, slots = car.slots,
		state = function() return stateOf(car) end, call = function(floor: string, dir: number?) ... end,
		send = function(floor: string) ... end, opened = bank.opened.Event }
-- 6b3-b2: DalbitFood/FoodWire.luau:42-48: dependencies passed in, typed by shape
export type DrinkDeps = { bus: { postJob: ((kind: string, key: string, spotId: string?, opts: any) -> any)? },
	playerOf: (char: Inst) -> Inst?, stewWater: (key: string) -> boolean, say: Say }
```
So the sky calls `ClubEvent`/`Crowd`, not `SetAttribute` on their folders. A build template script (DoorSwing and the
like) that others must steer gets a small module to call (Q6): the NPCs call `Doors.hold(door, on)`, and each door's
script listens to it.

**P5. Typed requires (Q5).** Siblings: `require("./X")`. Another system's module: declare its type from its fixed
location, which luau-lsp checks against the Rojo sourcemap and which never runs; find the module by names from the
owner's names table and cast it to that type. Never `:: any`.
```lua
type NpcWalk = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))     -- a type only, never run
local NpcWalk = require(npcs:WaitForChild(NpcNames.Module.NpcWalk)) :: NpcWalk
type Night = typeof(require(ReplicatedStorage.DalbitSky.NightCount))
local Night = require(sky:WaitForChild(SkyNames.Module.NightCount)) :: Night
```
I checked this with the gate's invocation (luau-lsp 1.70.1, `tools/luau/globalTypes.None.d.luau`, a
`rojo sourcemap` of `default.project.json`) on a probe file. The static path typed `NpcWalk` and reported
`Key 'thisDoesNotExist' not found in table 'NpcWalk'`. The cast typed `Night.at` and caught a wrong return type.
The same `require(folder:WaitForChild(...))` without the cast reports `Unknown require: unsupported path`, which is
why migrations reached for `:: any`. b1's `LifeCelebParty.luau:64` already uses the `typeof` form. A direct
`require` of the fixed location is not used (Q5). Always declare the `type` alias first: the inline form
`require(...) :: typeof(require(<path>))` types the module as `any` under luau-lsp, so a probe `local _g: number = X`
raises no error (b2's implementer, 2026-10-31 night), and the gate's `:: any` count can't see it.

**P6. Shared state with a named owner.** One `State` module per system, made once by the script and handed to its
modules; the header lists each field and its one writer module. No module-level mutable tables elsewhere.
```lua
-- 6b3-b2: ServerScriptService/DalbitFood/Food.server.luau:102-110
local state = FoodState.new()     -- each table's record and each player's meal; then handed to every module
```
`RaveBus.luau:2-3` and `StaffSpeech.luau` ("State: this module owns ...") show the header form.

**P7. Splitting a big file.** The file keeps its path and shrinks to a facade or thin wiring; the parts go to new
strict sibling files, each at 0 on every gate count when it lands (so the cut is a migration, not a paste), and the
baseline goes down in the same commit. Food.server on 6b3-b2 is the model (1,370 to 257 lines, twelve strict
siblings). Never rename the old file: the gate keys its baseline by path, and a rename needs a serve restart.

**P8. Lifetimes.** Every connection, Instance and callback a lifetime makes goes into its `Scope` and is cleaned once.
```lua
local scope = Scope.new()                          -- DalbitShared.Scope (from 6b3-b2's DalbitFood/Scope.luau)
local c = scope:add(signal:Connect(fn))
scope:clean()                                      -- newest first; the scope stays usable
```

**P9. Retiring a file.** Leave the file; stop requiring it. A Script that would still run gets `"Disabled": true` in its
`.meta.json`. Never make a mapped folder vanish (`docs/ops/rojo.md` "Rojo quirks").

## Asset names (the user, 2026-10-31)

Every asset the user uploads (an animation's KeyframeSequence, a sound, an image, a mesh) and its file under
`studio/anim/out/` or elsewhere gets a name no safety classifier could read as a violation. Roblox's name
filter rejected "TipsySway" (the user uploaded it as "CannotWalk"), so:
- name the motion or the object ("Sway", "Stagger", "RaiseCup", "BottleGreen"), never the state or theme
  behind it;
- no words for intoxication, alcohol or drink brands, drugs, violence or injury, body parts, romance, slang or
  insults, in any language, and no numbers or spellings that read as them;
- the Kit key or code name may stay descriptive (`TipsySway`); only the uploaded asset's name must be plain.
  When the two differ, the upload item in `USER_REQUIRED_ACTIONS.md` lists both.

## Materials and geometry

- **Built-in Roblox materials only, Parts and unions only** (no custom meshes,
  no MaterialVariants, no uploaded textures). The exceptions the user chose:
  6e's uploaded animations, and catalog clothing and accessories for avatar
  items in 6a (ROADMAP).
- **Detail over low poly, even for distant context** (the user, 2026-10-28,
  on a 49-part test tower: "Please add more detail. This is too low poly.";
  DECISIONS C3). The world reads as real architecture: fins, floor edges,
  lit windows, crowns. When proposing part budgets, lead with the detailed
  option and present its part cost as the user's trade-off, even when a
  brief says "cheap in parts", and prototype at the detail you'd ship.
- **Single height datum:** lower finished floor = ±0. Main floor +20, rafts
  +44, soffit +68, deck top +80, deck bottom −12, dance pit −2, VIP ledge +1.
- **World mapping:** plan x → world +X, plan y → world −Z, plan z → world +Y,
  plate SW corner at world (0, 0, 0).
- **Structural lock:** every new structural piece uses the Kit's lock rule
  (`Kit.structural`, README §17 item 9), and the locks gate
  (`studio/gates/locks.luau`) runs with the snapshot gates. Lock cases are the
  builder's call by the 5s rule (the user: "Please stop also asking for
  roblox part lock, that's trivial"), recorded in DECISIONS. Details in
  [gates.md](gates.md).
- **Joints and z-fighting:** the "Joints" and "No z-fighting" process rules
  in [`BUILDER.md`](../BUILDER.md). The gate is in [gates.md](gates.md).

## Building in the place

- Build in chunks (`Kit.chunk`/`flush`). Gate with snapshots at the phase
  start and end. `Build.slice` must keep reproducing
  `studio/snapshots/vertical-slice.sums`. Recipes in [build.md](build.md).
- Never rebuild the live `Workspace.Dalbit.Building` in place: build a
  sibling, gate it, swap it in ([place.md](place.md)).
- **Build code on main isn't live until its root is rebuilt.** Rojo syncs the constructors, but the built
  parts change only at a MOONLIGHT turn that rebuilds them, so live can drift behind main. A rebuild's
  expected diff therefore lists every commit to `studio/build` and `studio/context` on main since that root
  was last built live (`git log <its last sums commit>..main -- studio/build studio/context`;
  building.sums for the Building, context.sums for the context and district), other builders' included.
  Found 2026-10-31, when 6c1's district swap met two approved directory-sign commits that had never gone
  live.
- **When `studio/build` merges.** Build modules, Plan and geometry or Build-read Kit values merge to main
  only at the builder's MOONLIGHT turn, so another turn's rebuild never picks up an unreleased change.
  Exception (the user, 2026-10-31): additive, gameplay-only Kit values (new keys or tables that no Build
  constructor reads, such as grill times or screen text) merge with their scripts at any time. Changing or
  removing an existing Kit value that a constructor reads, or adding one a constructor reads, still waits for
  the turn. A change to a value no constructor reads (for example appending to the client-only
  `Kit.Display.EdgeButtons`) may merge with its script (the director, 2026-10-31, from the rule's reason: a
  rebuild can't be affected by a value the build never reads). Type-only edits in `studio/build` (the user, 2026-10-31
  night: "Yes, type-only edits may land"): an annotation, a cast-free local or a nil check that changes no value and no
  built output may land on main with the code that needs it. Grep `studio/build/Build` and `studio/context`
  to confirm before merging.
- **Keep `Workspace.README` current.** Its mirror `studio/Workspace.README.lua`
  and the module mirrors in `studio/build/` and `studio/context/` reach the
  place through Rojo when merged into main ([rojo.md](rojo.md)); never retype
  a module through a tool call.

## Play and players

- **Players may climb** (the user, 2026-10-28): "Please don't over engineer
  anti jump. Let players stand on tables." and "This is a game, keep it fun.
  Preventing standing on tables is restrictive." Players may climb and stand
  on furniture, counters and tables. Build no anti-climb or anti-jump
  measures; barriers only where the plan needs them (envelope, edges, room
  and back-of-house access such as the kitchen's west upstand); ask the
  director before any other restriction (README §17). A fall edge gets the
  updraft (README §32, `Kit.Updraft`), never an invisible wall (brief 30).
- **No middle dot in the game** (the user, 2026-10-29: "remove "·" from
  everywhere in the game, and document to not add it ever again"): no sign,
  label, UI text or script string in the place uses U+00B7. Use a space or a
  line break. The wordmark is "달빛 MOONLIGHT" (README §15).
- **The game's name is MOONLIGHT** (the user, 2026-11-01: "There should be no
  recorded rule on the "DALBIT" claim. It's always "MOONLIGHT""; the HUD
  spec's decisions say the same). Player-facing text never says "DALBIT";
  game text that still does is to become MOONLIGHT. Code identifiers
  (`DalbitBuild`, `DalbitFood`), the DALBIT GitHub repo and the Roblox group
  are names, not wordmarks, and stay.
- **An adults' game** (the user, 2026-11-11: "don't dumb it down. Make it
  closer to an enjoyable experience for adults"). MOONLIGHT requires 18+
  verification. Every gameplay design proposes real-world depth and adult
  pacing: no hand-holding, childish feedback words or toy-like
  simplifications (the user chose a true CDJ mixer over a DJ timing game).
  Asset names still follow "Asset names".
- **Character clothing** (the user, 2026-10-28): a Sonnet subagent visually
  judges every NPC or uniform outfit against its intended look (from
  captures) before it is accepted. Every brief that builds characters
  repeats this rule.
- **The part cap:** total parts in the whole place (`Workspace.Dalbit`,
  `Workspace.DalbitContext` with the Sky Garden, and `Workspace.DalbitDistrict`)
  at most about 500,000, with streaming (the user, 2026-11-02: "I am raising the build limit to 500k";
  brief 15 section 1, DECISIONS 5o-1). When the user says "build limit" or
  "Roblox token count", they mean this part count, not the builder
  replacement token trigger in [`builders/README.md`](../builders/README.md);
  ask one plain question before editing rules over an ambiguous limit.

## Screen UI

Every screen UI (HUDs, panels, menus, banners, the loading screen) follows the
HUD spec `docs/ui-spec/moonlight-hud/` (the user, 2026-11-01: a required
refinement; brief 36): black glass, cool-white LED type, all from the shared
`Kit.Display` values and the shared components (`docs/detail-notes/36/hud-components.md`).
Items and actions are ringed chips with the active one lit; tabs that own content
sit ringless in one filled track with the selected tab a solid fill; cancel and
dismiss are a solid grey fill, never an outline (brief 36 answer 13: the spec wins
over the earlier "every button is a flush key with a ring"). Violet is the DANCE
panel's and its disc's only.
Screen UI text is English only (the user, 2026-10-30: "remove all korean text
from the HUD UI, english only"); the one exception is the loading screen's
달빛 MOONLIGHT wordmark. Signs and displays in the 3D world stay bilingual.

- Screen UI has no pixel or dot-matrix icons or digital fonts (the user, 2026-10-30): icons are clean vector-style shapes (rotated Frames with UICorner, or LabelFont glyphs). Spacing comes from one base unit in Kit.Display: panel padding, row and button gaps, screen margins and text insets all derive from it, and nothing touches an edge.
- World displays and signs (lift door and car displays, call LEDs, directory boards, tablets, fascias) follow the same spacing (the user, 2026-10-31, on the lift door display: "Text should be on 1 row ... There should be margin and padding between sections and within sections"): one line of text per display unless the design says otherwise, a margin inside the frame, padding inside each section and a gap between sections, all from the Kit.Display base unit, and no text touching an edge, a divider or another text.
- Screen UI text is UPPER CASE in Kit.Display's HUD face only (Montserrat Medium, brief 36 answer 3; in-world displays keep LabelFont) (the user, 2026-10-30: "Emote is \"Emote\", but Staff is \"STAFF\". Switch everything to upper case"), through Kit.Display's text helper; user-typed text and track names keep their own case. ProximityPrompt ActionText and ObjectText are upper case too (brief 22 item 39); gate `studio/gates/tests/prompt_text_test.py` checks Kit's prompt words and literals in studio/.
- Screen UI text colour and transparency come from a few fixed text roles in Kit.Display (the user, 2026-10-30: "The font color and transparency is inconsistent too"); no client sets TextColor3, TextTransparency or a stroke directly.
- A panel opened from a right-edge disc has no CLOSE button; its disc toggles it (the user, 2026-10-30: "It doesn't need a close button because you can just toggle the right UI").
- Every screen text is made and set through `ReplicatedStorage.DalbitPlayer.HudText`, in Kit.Display's HUD face
  (brief 36 answer 3); `studio/gates/tests/screen_text_test.py` fails any other text instance, face or text property
  set, and reads the face from Kit.Display (its owner points it at the HUD face value as part of brief 36).
- The right-edge discs stand in one column centred on the screen's vertical middle, from the bottom SETTINGS,
  STAFF, DANCE, EMOTE, MOON, PHOTO (`Kit.Display.EdgeButtons`; the user, 2026-10-31, brief 25 Answers 1: EVENTS is
  the MOON panel's tab), placed by `EdgeSlot`; a disc the player lacks takes no place. One disc's panel is open at a
  time (`EdgeSlot.panel`).

## The user's global rules

The user's global instructions (in `~/.claude/CLAUDE.md` and
`~/.llm/AGENTS.md`) apply: read `Workspace.README` by section before exploring
or changing the place (CLAUDE.md: the opening, sections 1 to 4 and 17, and the sections the task touches); confirm before modifying the user's game (an answered
brief is the standing yes within its scope); no magic values in code;
current-state comments only.

## No invented checks (the user, 2026-11-07)

"Please stop all of these arbitrary checks", on a 90% beam pass share and a 0.54 lit-share floor that no brief asked for. A check, threshold, floor, share or tolerance goes into code, tests or a gate only when it enforces a rule the user answered, or the code-quality gate. Don't invent a number to judge a look or to accept partial failure. If a rule seems to need a number the user never gave, bring it to the director as a question instead of picking one. Don't add in-game work (casting, sampling, preparation) to settle something the data already fixes.

## Computed-result cache (the user, 2026-11-11)

"Add a cache but strictly gitignored and new cache updates directly invalidate the old one (a cache folder in the repo
that cannot be missed or hidden in tmp)". This replaces the earlier "don't persist anything to disk" (2026-11-06) and its
scratch-file exception for section fixes. Still make the computation itself cheaper first; the cache is for results
that don't change between rounds (the Seoul sections before the one being fixed, a section whose inputs are unchanged).

- **One place, shared** (the user, 2026-11-11: "One shared cache"): `cache/` at the **main checkout's** root
  (`/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox/cache/`, found from any worktree as the parent of `git rev-parse
  --git-common-dir`), listed in `.gitignore` (`/cache/`); every worktree and job reads and writes that one folder. Never
  a computed result in a worktree's own cache/, the scratchpad, `/tmp` or any other folder, never a hidden folder, and
  never committed (`git add -f` included).
- **Keyed by every input:** each entry's name carries a fingerprint (a hash) of everything that produced it: the source
  of every module it imports and every parameter. A read uses an entry only on an exact fingerprint match; anything
  else is a miss, recomputed.
- **A write invalidates the old one:** an entry is written to a temp name inside `cache/` and renamed into place, and
  the same write deletes every older entry for the same item, so each item has at most one entry and a stale one
  can't be read.
- **Deleting is always safe:** removing the `cache/` folder costs only a rebuild; a tool never depends on an entry
  being there.
- **Deliveries:** the train owner's pre-merge `seoul_plan --check` runs cold (no cache) until a cold and a warm run of the
  same sha have once been compared and match; the director records that result here before warm delivery runs start.
- Generated files the repo already tracks are unaffected (the committed `numerics_manifest.json` included). State a
  cost or saving only once it's measured.

## Tooling is Rust (the user, 2026-11-11)

"Immediately begin Rust tooling adoption, and new tooling is Rust". Every new tool, checker, generator or runner is a
Rust crate in the workspace `tools/rs/`; existing Python and zsh tools are rewritten whole, one tool at a time, and keep
running until their Rust rewrite reaches byte-identical parity ("Full rewrite per tool": no Python and Rust mixed in one
tool). Fixes to an existing tool stay in its language until then. seoul_plan is the one exception to byte parity: it is re-architected during its rewrite (keep-out volumes first, a dependency graph with the cache, local checks, blocking and warning tiers) and switches on the acceptance in brief 62 order item 3 (the user, 2026-11-11). The game's Luau code is unaffected. The procedure,
quality bar and order: `docs/prompts/62-rust-tooling.md`; owner b4 (`docs/builders/b4-rust.md`).

**All future work is based on the Rust tooling** (the user, 2026-11-11 evening: "Expedite on b4 rust tooling work. I want
ALL future work to be based on the rust tooling"; and "Start it now" for the Rust seoul rewrite). Once a Rust tool has
switched in, everyone uses it and the Python or zsh one is gone; meanwhile the Rust tools already on main are the ones to
use (`mwait` for every wait, `mjob` for queued checks). New building work (a new generator, section, element or check)
is written against the Rust crates (the `seoul` crate, the kernel, graph, checks, cache, kit and luaupage crates), never
added to a Python generator the rewrite is replacing; a fix to a Python generator stays a fix and b4 carries its intent
into the Rust design. Brief 62 is b4's top priority: b4 runs as many parallel helpers as the machine pool allows,
runs its parity batches without asking the director first (one heavy run at a time, never beside a delivery
regeneration), and starts the Rust seoul rewrite (order item 3) now, beside the remaining tooling items.
**Algorithmic and runtime improvements are in scope** (the user, 2026-11-11: "In scope for rust tooling is also
algorithmic and runtime improvements"): a rewrite is not a line-by-line port. Better algorithms and data structures,
spatial indexes, incremental and cached work, parallelism and lower start-up cost are all part of it. Parity is on the
outputs (byte-identical pages and PASS, FAIL and WARN lines), never on the method; seoul keeps its own acceptance.

## Construction architecture (the user, 2026-11-11)

"I want this improved process to be applied to all building scripts now and in the future". Every building script
follows it: the plan generators (`studio/context/*_plan.py`, `plans/render_plan.py` and their modules), their Rust
rewrites, and the Luau constructors (`studio/build/Build/*.luau`, the Seoul and context builders). The design and its
acceptance are in `docs/prompts/62-rust-tooling.md` order item 3.

1. **Keep-out first:** whatever must stay clear (a tower, a column, a rig member, a fixture, a walkway's headroom)
   reserves its keep-out volume, clearance included, before anything that must clear it is placed; later pieces are cut
   or placed against those volumes, so a clearance holds by construction. A check that finds a clash is an assertion that
   should never fire, never the search that finds where to fix.
2. **Elements with fingerprints:** output is built per element (a tower, a roof bay, a deck run, a district block, a
   room's furniture group) from named inputs; an element rebuilds only when an input's fingerprint changes, and
   unchanged elements come from `cache/` ("Computed-result cache"). Tools take `--only <section>` and `--element <id>`.
3. **Local checks:** a changed element is checked only against its neighbours, through a spatial index; no global
   all-pairs scan on each run.
4. **Two tiers:** every check is marked blocking (a player could see it: a gap, a hole, a part through a face, a blocked
   path) or warning; only blocking FAILs stop a merge or a MOONLIGHT turn.
5. **The expected diff comes from the elements:** a deploy's expected diff is the list of elements whose fingerprints
   changed, never a hand-written list.
6. **No fix-up loops:** a generator never places a piece and then lifts, shifts or trims it in repeated rounds until a
   check passes; a conflict found that way is fixed at its source, in the keep-out or the placement rule.

**Now:** new building code follows it from its first commit, and a building script that a task changes beyond a fix
moves to it in that task (a fix to a script whose Rust rewrite is scheduled stays a fix). **Existing scripts** move in
brief 62's order: seoul_plan first, then district_plan, skygarden_plan, skyceiling_plan, render_plan and the other
generators, each rewritten in Rust with this architecture. Luau constructors stay Luau (game-side code) and move to
points 1 to 6 in Luau when a task touches them, with element sums in `Snapshot.luau` as the fingerprints the gates read.

## Hooks (the user, 2026-11-11)

Project hooks (`.claude/settings.json`, checked in) run `.claude/hooks/guard.py` before every Bash, Edit, Write,
MultiEdit, NotebookEdit and `execute_luau` call. A call that breaks one of these rules is denied with a one-line reason
naming the rule and the allowed route:
- **The gate's files** ("No working around the gate" above): an edit of `studio/gates/code_quality_baseline.json` or
  `studio/gates/tests/code_quality_test.py`, or a Bash write of either (sed or perl in place, a redirect, tee, cp or mv
  onto it, git checkout or restore of it from any ref, inline Python that writes it, another script handed its path),
  and any `--allow-raise`. Allowed: the gate itself (`--rebaseline` only ratchets down), and for a baseline merge
  conflict `python3 tools/gate/merge_baseline_lower.py <ours> <theirs> <out>` (the lower count per entry; its header
  gives the git stage commands), then `git add`.
- **Served checkouts** ([rojo.md](rojo.md) "The test places' project files"; BUILDER.md "Never write into the main
  checkout"): git checkout, switch, pull, reset, rebase, merge, stash or restore inside, or with `-C` on, a test-place
  checkout `tools/director/places.sh` serves; a checkout, switch, restore or stash that changes the main checkout's
  `studio/`. Allowed: `places.sh move` (the director), MCP source writes, and every git command in your own worktree.
- **Seoul plan runs** (BUILDER.md "Seoul plan runs"): `seoul_plan.py` piped through `head` or `tail`, and a second full
  run (not `--only`) while one is running (found with `ps`; the reason gives its pid).
- **Long runs in the foreground** (BUILDER.md "Runs and waits", "Never block on long runs"): a full `run_suites.py` (no `--only`), a full
  `seoul_plan.py`, the gate (other than `--self-test`) or `tools/land.sh` without `run_in_background`.
- **HttpEnabled** ([adding-music.md](adding-music.md) step 3): `execute_luau` code that sets `HttpEnabled` to anything
  but `false`. The one exception is the band-logger playtest in TestPlace2, whose code carries the marker comment
  `-- band-log run TestPlace2`. Setting it false is always allowed.
- **Folder deletes** ([rojo.md](rojo.md) "Rojo quirks"): `rm -r`, `rmdir` or `git rm -r` of a folder inside a served
  checkout or under the main checkout's `studio/`. Delete the files and keep the folder, or bring the range to the
  director.

The hooks read the command line or the edit only: a script file's contents, a Monitor command and what the shell
expands at run time are not seen, so the rules still bind there. A hook bug lets the call through: a missing
`guard.py` is skipped and an error is reported, never a block. A session loads the hooks when it starts (or from the
`/hooks` menu). Test them with
`python3 .claude/hooks/tests/guard_test.py`, which feeds sample inputs against a fixture tree and checks each allow and
deny and each call's CPU time.

## When a rule gets in the way

Process rules serve the work. When a documented rule forces a slow or clumsy
workaround (the user, 2026-10-29, on hand-pushing the README instead of
syncing it with Rojo: "Why can't you just use ROJO?", "this is insane"), stop
and raise the rule with the user through the director, with a
recommendation, instead of grinding through it.
