# Binding build rules

These bind every agent and every brief. Read by section: this opening, then each section your brief or task
touches, in full (an implementer always reads "Code quality" in full). The process rules at the top of
[`BUILDER.md`](../BUILDER.md) and [`DIRECTOR.md`](../DIRECTOR.md) override anything here.

Sections (`grep -n '^## ' docs/ops/rules.md`): Layout and clearance; Values have one home; Saved movement data for
ECLIPSE and Hanmadang; Code quality (with the gate); Architecture patterns; Asset names; Materials and geometry;
Building in the place (when build code goes live and merges); Play and players (the part cap); Screen UI; The user's
global rules; No invented checks; Computed-result cache; Tooling is Rust; Construction architecture; Hooks; When a rule
gets in the way.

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
- A generator reads another package's numbers from that package's own public constants, never a copy, and a lookup
  that finds nothing is an error (b7, 2026-11-12: copied study site numbers went stale after a regeneration and the
  terrace, trim and glazing lookups silently built nothing). A regenerated page's landing compares part counts per
  tower or section with the last page's, since 0 blocking FAILs can hide missing detail.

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
  `luau-lsp analyze` (the gate's invocation, [gates.md](gates.md) "Code quality") on every new or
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
- **States and screen space are explicit, so Play confirms and never discovers** (the user, 2026-11-11: "This
  constant iteration requiring play test to find issues is unacceptable. The code should've been following coding
  guidelines with modular interfaces and public APIs. A junior developer could easily handle this state transitions
  and interactions"):
  - every player flow (taking and leaving the decks, handovers, the DJ line, shifts, purchases, cards and prompts)
    is one pure state machine module with typed states and events, a transition table and a typed public API; the
    runtime glue only feeds it events and applies its outputs;
  - generalise, never enumerate (the user, 2026-11-11: "you don't need to specify the different cases of leaving the
    DJ area, you just need to generalize. I'm worried you're trying to make 100 edge cases when there's 1 general
    solution"): a flow has the few states it really needs, and one general rule handles a whole class of situations
    (one "leaves the music area" event however the player left; one "place the player" step that first frees the
    character from whatever holds it, a seat or anything else). Its test covers each state and event once, never a
    list of special cases;
  - screen space has one owner: every HUD element claims a named region through one shared layout module, which
    resolves overlaps and hiding (panels, the rail, the hotbar, chat, jump and the thumbstick) for every device size;
    no element positions itself, and the offline test proves no two visible elements overlap across the size matrix
    (one overlay layer, for the emergency pill alone, may cover a panel; brief 61 item 180);
  - a bug found in Play means a rule was too narrow: the fix generalises the rule, and its test, rather than adding a special case.
- **UI is built with Fusion** (the user, 2026-11-11: "it makes no sense for everything to be manually rolled"; brief 61
  item 184): house UI is written as Fusion components and trees driven by state objects, never hand-built Instances;
  Fusion is vendored at one pinned version, never edited, and its one folder is outside the gate's file list by the
  user's word; all our own code stays gated.
- **UI is composed from one component hierarchy** (the user, 2026-11-11: "There HAS to be a clear component hiearchy
  that is reused rather than a random lazy list"): one client module per house component (Button by role, Toggle,
  Pill, Disc, Amount, ActionStack, PriceBlock, PaneHeader, Pane, EdgePanel, Card), each with a typed API and its
  sizes from Kit.Display; screens only compose them and never build a control inline (brief 61 item 176).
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
- **Enforcement:** the code-quality gate ([gates.md](gates.md) "Code quality") runs with every suite. Per file it
  counts selene and StyLua findings, literal-string accesses, `luau-lsp analyze` diagnostics and `:: any` casts (code
  only), and it fails a new file without `--!strict`; a new file starts at 0. Baselines only go down; a task that
  migrates a file lowers its baseline in the same commit (the gate's `--rebaseline`). How it runs (analysis in batches,
  luau-lsp and its pinned definitions, the fast gate) is in gates.md.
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
  conflict takes the lower count per entry (`tools/rs/bin/code_quality merge-baseline-lower <ours> <theirs> <out>`),
  then the code is fixed.
  A new file starts at 0 analyze diagnostics (the user, 2026-10-31: recording a new file's diagnostics counts as
  adding debt). With the gate's pinned Roblox type definitions (`tools/luau/globalTypes.None.d.luau`), runtime scripts
  reach 0 too.
  The gate enforces the ratchet: `--rebaseline` writes nothing and fails if any count rose or a new file has any
  non-zero count, and on success prints `RATCHET DOWN ONLY` with what went down. A downward `--rebaseline` is
  allowed and expected after a fix.
- **Whole-codebase debt:** brief 32 (the read-only review) maps the debt when the user asks for it, and its
  findings feed migration tasks.
- **Wiring tables are tested whole** (2026-11-17: food's Play stopped at server start because EatFood loaded Grill and
  Eat never wired it; the offline tests stubbed the loader): a module that receives its dependencies by name through a
  wiring table has a pure test that every name it loads is wired by its real caller.

## Architecture patterns (the user approved brief 33, 2026-10-31)

New and changed code follows the nine patterns in [architecture.md](architecture.md), each with the file that shows it
best; existing code moves to them by the migration plan in `docs/reviews/architecture-proposal.md` section 4, add-only.
P1 a system's parts (Names, Config, Remotes, API, State, pure Rules, thin wiring, tests); P2 one frozen names table per
system; P3 remotes declared once, every handler checking types, the rule and the limiter; P4 state handed over through
the owner's typed API; P5 typed requires, never `:: any`; P6 shared state with a named owner; P7 a big file splits into
strict siblings and keeps its path; P8 lifetimes in a `Scope`; P9 a retired file stays and is no longer required.

## Asset names (the user, 2026-10-31)

Every asset the user uploads (an animation's KeyframeSequence, a sound, an image, a mesh) and its file under
`studio/anim/out/` or elsewhere gets a name no safety classifier could read as a violation. Roblox's name
filter rejected "TipsySway" (the user uploaded it as "CannotWalk"), so:
- name the motion or the object ("Sway", "Stagger", "RaiseCup", "BottleGreen"), never the state or theme
  behind it;
- no words for intoxication, alcohol or drink brands, drugs, violence or injury, body parts, romance, slang or
  insults, in any language, and no numbers or spellings that read as them;
- the Kit key or code name may stay descriptive (`TipsySway`); only the uploaded asset's name must be plain.

**Upload folders** (the user, 2026-11-19: "Please have the food meshes and textures ready in 1 folder"; 2026-11-20:
"put the reupload in a new subfolder so its clear for me to see", "don't add them to the same folder or I will never be
able to find them"): each batch the user uploads is one flat folder under `$MOONLIGHT_ROOT/uploads/` with its own
`upload_list.md`/`.tsv`. Re-uploads that replace existing assets go in their own folder, never mixed into a batch of
new assets.

**Uploads are automatic** (the user, 2026-11-20: "Please do upload automatically from now on"): the agent that
prepares a batch (or the director) uploads it itself through Studio's `open_cloud_invoke`, never asking the user to.
`POST /assets/v1/assets` with scopes `asset:read`, `asset:write`, `files: [{name: "fileContent", path}]` and
`request: {assetType, displayName: <upload name>, description: <upload name>, creationContext: {creator: {groupId:
"802018614"}}}` (802018614 is the DALBIT group, MOONLIGHT's owner); then poll `GET /assets/v1/operations/<id>` until
`done`, which gives the asset id and its moderation state. PNGs are `Image`; an FBX is `Model`, and its MeshId comes
from idfill's Studio snippet; an animation is `Animation`, from its `studio/anim/out/<name>/*.rbxmx` with
`contentType: "model/x-rbxm"` (the user, 2026-11-20: "Do it for animations too"). Record each id in the folder's `upload_ids.tsv` (`tools/rs/bin/idfill`). The file must
be under an upload directory the user approved in Studio's MCP Permissions; a refusal goes to the user, who approves folders one
at a time (the user, 2026-11-20: "I'm not going to do a mass approval"): ask for exactly the batch's folder, never a
parent, and never copy or move a file to get round it.
  When the two differ, the upload item in `USER_REQUIRED_ACTIONS.md` lists both.

## Materials and geometry

- **Built-in Roblox materials only, Parts and unions only** (no custom meshes,
  no MaterialVariants, no uploaded textures). The exceptions the user chose:
  6e's uploaded animations, and catalog clothing and accessories for avatar
  items in 6a (ROADMAP); and the table's food, drinks and tableware (everything on the
  table except the grill top) as uploaded Blender meshes with colour and normal
  maps (brief 72; the user, 2026-11-16: "Convert the food items into meshes made
  in blender rather than blocks").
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
- **Designed joins and grafts** (the user, 2026-11-13, brief 66 21.28: "Make corrections to joined floor parts which
  are currently not handled to connect"; balconies that "look like forced additions rather than natural integration to
  the gust facade"): a design resolves every join it draws (angled meets mitred, crossings as one designed piece, ends
  stopping at a border or kerb, borders closed), and an addition to an existing or accepted piece follows that piece's
  own grid and language (openings on its bay lines, guards and rails carried by its members). A design table emits
  stacked and butted pieces from rounded shared edges, never rounded centres and sizes, so meets are exact (gust-hall,
  2026-11-13: rounded centres overlapped two column bands by 0.0001). Every Fable design's judge round checks all three.
- **Joints and z-fighting:** the "Joints" and "No z-fighting" process rules
  in [`BUILDER.md`](../BUILDER.md). The gate is in [gates.md](gates.md).

## Building in the place

**A moving object moves as one unit** (the user, 2026-11-17: "moving build objects must exist as one logical unit being
moved, rather than every part individually being animated/repositioned"; the sky car had to be rebuilt as one unit, and
the moving park lift's 28 separately pivoted parts jittered in Play). Anything that travels (a car, a lift cab, a vehicle,
a moving platform) is one assembly: its static parts are welded to one root part, and code moves only that root (its
CFrame, or its velocity for physics). Parts that move relative to it (doors, wheels) are their own small assemblies
driven from the root. Never loop over the parts to pivot, tween or reposition each one.

**A build doesn't wait on a player-safety mechanism** (the user, 2026-11-13: "we shouldn't be holding back the actual
physical build on the player safety mechanism"): a building turn ships with a catch, carry or respawn mechanism as it
stands once the build itself is proven; the mechanism's open fixes follow in their own turn.

**An accepted design artifact is the spec** (the user, 2026-11-11: "Enforce the rule that once the design artifact is
accepted, the game build MUST match it. I am approving what I see in the artifact, not an approximation by a builder").
- When the user accepts a design shown in an artifact (a 3D study, a render, a drawing), its source is committed beside
  its brief (`docs/detail-notes/<brief>/`) at the accepted version, and the brief records that version.
- The build takes its geometry, proportions, counts, materials and colours from that source, not from a description of
  it; a value the artifact does not fix is the builder's, recorded as such. The design is never laid onto existing forms
  or constraints (the user: "I am approving the artifact design, not an adaptation of the design onto existing
  constraints"): what exists changes to match it, or the conflict goes to the user (below). A study sets the floor, not the ceiling
  (the user: "don't literally take it at face value because it is still a study"; 2026-11-13: "the plan/design is the
  high level, the actual roblox build should have high detail"): the build keeps every element at its layout and adds
  the fine detail a close look in the game needs (trims, joints, fixings, edges), listing each addition.
- Acceptance compares the build with the artifact from the same named views (a capture of each beside the artifact's
  view); every visible difference is listed. A difference ships only with the user's word; otherwise the build is fixed.
- A builder who finds the artifact can't be built as drawn (a part cap, a clearance, an engine limit) stops and brings it
  to the director, who asks the user before anything is built differently.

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
- **A Towers turn that changes footprints or facts carries the Site in the same turn** (brief 64 item 37: the Rust
  towers went live without their Site page, and the ground round every tower foot opened for two days).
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
  Proven-identical refactors (the user, 2026-11-16, on the Kit cleanup: "Land each when proven (Recommended)"): a
  split or move in `studio/build` or `studio/context` that `mock_snapshot --ref` shows rebuilds identically (0 diff)
  lands on main when proven, one step at a time; the root's next MOONLIGHT rebuild then has an empty expected diff.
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
  at most about 750,000, with streaming (the user, 2026-11-12: "750k part is approved", for brief 64's tower detail
  and fit-out; brief 15 section 1, DECISIONS 5o-1). When the user says "build limit" or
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

**Never change the machine's global configuration** (the user, 2026-11-11: "DO NOT EVER AFFECT GLOBAL CONFIGURATION. YOU
DO NOT OWN THIS COMPUTER OR ANY COMPUTER."): no global or user-level settings, shell profiles, `pyenv global`, packages
installed into a shared interpreter, brew installs, or config files outside the repo and its worktrees. Project needs go
in the repo (for example its `.python-version`), and anything machine-wide is a request to the user.

## No invented checks (the user, 2026-11-07)

"Please stop all of these arbitrary checks", on a 90% beam pass share and a 0.54 lit-share floor that no brief asked for. A check, threshold, floor, share or tolerance goes into code, tests or a gate only when it enforces a rule the user answered, or the code-quality gate. Don't invent a number to judge a look or to accept partial failure. If a rule seems to need a number the user never gave, bring it to the director as a question instead of picking one. Don't add in-game work (casting, sampling, preparation) to settle something the data already fixes.

**Don't overdo accuracy** (the user, 2026-11-11: "6 decimals seems like an extremely tiny and imperceptible margin, you are over engineering this"). Precision only needs to be good enough that nothing shows in the game. When a check, oracle or parity test already agrees far below what a player could see, accept it as it is. Never add work to tighten it: no extra outputs or stricter bounds, and no rework.
A Play's pass mark is what a player would see, never a number the agent sets itself (the user, 2026-11-17: "a tenth of a stud is nothing", after a lift rider check failed a self-set 0.1-stud limit and a fix was started for it).

## Computed-result cache (the user, 2026-11-11)

"Add a cache but strictly gitignored and new cache updates directly invalidate the old one (a cache folder in the repo
that cannot be missed or hidden in tmp)". This replaces the earlier "don't persist anything to disk" (2026-11-06) and its
scratch-file exception for section fixes. Still make the computation itself cheaper first; the cache is for results
that don't change between rounds (the Seoul sections before the one being fixed, a section whose inputs are unchanged).

- **One place, shared** (the user, 2026-11-11: "One shared cache"): `cache/` at the **main checkout's** root
  (`<repo>/cache/`, found from any worktree as the parent of `git rev-parse
  --git-common-dir`), listed in `.gitignore` (`/cache/`); every worktree and job reads and writes that one folder. Never
  a computed result in a worktree's own cache/, the scratchpad, `/tmp` or any other folder, never a hidden folder, and
  never committed (`git add -f` included).
- **Keyed by every input:** each entry's name carries a fingerprint (a hash) of everything that produced it: the source
  of every module it imports and every parameter. A read uses an entry only on an exact fingerprint match; anything
  else is a miss, recomputed.
- **A write invalidates the old one:** an entry is written to a temp name inside `cache/` and renamed into place, and
  the same write deletes every older entry for the same item, so each item has at most one entry and a stale one
  can't be read. The gate is the one exception (the user, 2026-11-19): each analysis key is its own item and it keeps
  the newest 8 per file, so a landing's base and head, and other worktrees, don't evict each other.
- **Deleting is always safe:** removing the `cache/` folder costs only a rebuild; a tool never depends on an entry
  being there.
- **Deliveries:** cold `--check` runs until a cold and a warm run match: brief 62 rule 6.
- Generated files the repo already tracks are unaffected (the committed `numerics_manifest.json` included). State a
  cost or saving only once it's measured.

## Tooling is Rust (the user, 2026-11-11)

**Python is frozen** (the user, 2026-11-11: "I don't want to further degenerate into building shitty python code"; and "this
project has severely degenerated into just running tooling code rather than doing anything useful"). No new Python code
and no Python fixes: towerfix2, already written, is the last Python change. The Python test harness gets no new
infrastructure. What the Python generators still own changes only by its Rust rewrite. Tooling work is limited to what
directly shortens delivery of game changes; game work (the Rust towers, the Rust Seoul sections) comes first. The Python Seoul
test suites (`studio/context/tests/seoul_*.py`, `seoul_plan_check` among them) and their drivers are deleted and out of
every landing's selection (the user, 2026-11-11: "Retire and delete"): frozen Python can't change, so they guard nothing.
The Rust tests and the committed oracle dumps guard the new code; the oracle dump scripts stay as tools. The Luau Seoul
suites are deleted too, with the stadium render, prepared-show parity and whole-place mock-build suites (the test budget, the
user, 2026-11-17: "Budget + delete the heavy kinds"); `prepared_freshness` stays (the director, 2026-11-11). The graft suite
and the shared mock stay in that folder; `whichsuites`'s `retired_suites_test` fails on any other `seoul_*` file there.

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
into the Rust design. b4's priority and how it runs: brief 62 rule 5.
**Algorithmic and runtime improvements are in scope** (the user, 2026-11-11: "In scope for rust tooling is also
algorithmic and runtime improvements"): a rewrite is not a line-by-line port. Better algorithms and data structures,
spatial indexes, incremental and cached work, parallelism and lower start-up cost are all part of it. Parity is on the
outputs (byte-identical pages and PASS, FAIL and WARN lines), never on the method; seoul keeps its own acceptance.

**No absolute paths** (the user, 2026-11-20: "Please generalize the file and folder paths in this repo, as I want to be
able to move the folder in the future"): code, scripts, agent files, skills and docs name a path relative to the
checkout (`<repo>/...`), or relative to the folder holding the checkouts, worktrees and uploads (`$MOONLIGHT_ROOT`, by
default the main checkout's parent, derived at run time), never a home folder or a machine's absolute path. The OS temp
folder (`/private/tmp`) is not part of the folder and stays. Brief 84 item 7.

**Tools over agents** (the user, 2026-11-20: "I generally want new deterministic tooling that reduces on the reliance of
LLMs and improves throughput"): any sequence an agent repeats with fixed steps (a write turn, a landing, a sync check, a
Play setup, an id fill) becomes a Rust tool, or a tool-generated script for steps that only run through the Studio MCP,
so the agent only runs it and stops on a FAIL. Anyone who spots such a sequence sends it to the director, who adds it to
brief 83's list.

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
3. **Local checks:** a changed element is checked only against its neighbours: element bounds (box or hull) in a
   spatial index first, exact part tests (separating axis, GJK) only on overlapping pairs; no all-pairs scan.
   **Declared contacts** (the user, 2026-11-11: "apply the recommendations on the test improvements"): a builder records
   each intended joint as it places it (this shoe seats on that bearer); a contact check reports only undeclared ones.
4. **Two tiers:** every check is marked blocking (a player could see it: a gap, a hole, a part through a face, a blocked
   path) or warning; only blocking FAILs stop a merge or a MOONLIGHT turn. A check counts only what can be seen:
   coplanar faces only when their finishes differ (or a textured material's tiling could shimmer), overlaps not buried
   inside solid mass or behind an opaque face.
5. **The expected diff comes from the elements:** a deploy's expected diff is the list of elements whose fingerprints
   changed, never a hand-written list.
6. **No fix-up loops:** a generator never places a piece and then lifts, shifts or trims it in repeated rounds until a
   check passes; a conflict found that way is fixed at its source, in the keep-out or the placement rule.
7. **A new package is one switch:** every change it makes to an existing element (a cut, a removed light, rows merged
   into another package's element) is keyed to that package being built, and its "nothing moves with it off" proof
   (`towers --check` or the sums) runs on the final branch as committed, with no restore script or scratch edit (b6,
   2026-11-13: gust-hall's balcony cut sat in the live junction table, and a restore script hid it). A test-place
   branch for the package turns its switch on and regenerates the pages before the folder check and the move. With
   the switch off, the served pages hold none of the package, so the place would need a second move (gust-hall's TEST
   branch, 2026-11-13).

**Now:** new building code follows it from its first commit, and a building script that a task changes beyond a fix
moves to it in that task (a fix to a script whose Rust rewrite is scheduled stays a fix). **Existing scripts** move in
brief 62's order: seoul_plan first, then district_plan, skygarden_plan, skyceiling_plan, render_plan and the other
generators, each rewritten in Rust with this architecture. Luau constructors stay Luau (game-side code) and move to
points 1 to 6 in Luau when a task touches them, with element sums in `Snapshot.luau` as the fingerprints the gates read.

## Hooks (the user, 2026-11-11)

Project hooks (`.claude/settings.json`, checked in) run `.claude/hooks/guard.py` before every Bash, Edit, Write,
MultiEdit, NotebookEdit and `execute_luau` call. A call that breaks one of these rules is denied with a one-line reason
naming the rule and the allowed route:
- **The gate's files** ("No working around the gate" above): an edit, a Bash write or a delete of the gate's baseline,
  its wrapper `tools/rs/bin/code_quality` or anything in its crate `tools/rs/gate/` (in place, a redirect, a copy, a
  move, a git restore, a `git checkout <ref>` or `git restore` of a folder above one (`.`, `studio`, `tools/rs`, the
  root by absolute path), inline code whose write or delete targets one, a script handed its path, the gate's own
  `--dump-analyze` aimed at one), a write into its cache folder `cache/gate/` or onto its build (`release/code_quality`
  and `code_quality-trees/` in `/private/tmp/moonlight-rs-target`, each checkout's target and link; deleting entries or builds
  is safe, and the wrapper itself removes the folders of vanished checkouts), any
  `--allow-raise`, and any abbreviation of it given to the gate. Allowed: the gate's own `--rebaseline`,
  and `tools/rs/bin/code_quality merge-baseline-lower <ours> <theirs> <out>` for a baseline merge conflict.
- **Served checkouts** ([rojo.md](rojo.md) "The test places' project files"; BUILDER.md "Never write into the main
  checkout"): a git command that moves a test-place checkout `tools/director/places.sh` serves, or changes the main
  checkout's `studio/`. Allowed: `places.sh move` (the director), MCP source writes, and every git command in your own
  worktree.
- **Seoul plan runs** (BUILDER.md "Seoul plan runs"): `seoul_plan.py` piped through `head` or `tail`, and a second full
  run (not `--only`) while one is running.
- **Long runs in the foreground** (BUILDER.md "Runs and waits", "Never block on long runs"): a full `run_suites`, a
  full `seoul_plan.py`, the gate (the wrapper, its binary, `cargo run` of it or `mjob run <ref> gate`; other than
  `--self-test`) or `tools/land.sh` without `run_in_background`.
- **HttpEnabled** ([adding-music.md](adding-music.md) step 3): `execute_luau` code that sets `HttpEnabled` to anything
  but `false`, except the band-logger playtest in TestPlace2 (marker comment `-- band-log run TestPlace2`).
- **Folder deletes** ([rojo.md](rojo.md) "Rojo quirks"): `rm -r`, `rmdir` or `git rm -r` of a folder inside a served
  checkout or under the main checkout's `studio/`.

The hooks read only the command line or the edit, not a script's contents, a Monitor command or what the shell
expands, so the rules still bind there. A hook bug lets the call through. Test them with
`python3 .claude/hooks/tests/guard_test.py`.

## When a rule gets in the way

Process rules serve the work. When a documented rule forces a slow or clumsy
workaround (the user, 2026-10-29, on hand-pushing the README instead of
syncing it with Rojo: "Why can't you just use ROJO?", "this is insane"), stop
and raise the rule with the user through the director, with a
recommendation, instead of grinding through it.
