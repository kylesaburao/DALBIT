# Roblox Studio through MCP

Open before your first Studio call in a session, or when a Studio tool
behaves oddly. The rules for using the place are in [place.md](place.md).

## Plugin windows

Use Roblox Studio MCP for plugin interaction. The [Rojo procedure](rojo.md#connected-and-reconnecting)
is director-only. The [Codex Computer Use ban](../../AGENTS.md#working-in-codex) applies even if MCP fails.

- After selecting the Studio instance, call `list_roblox_skills` and load
  `rbx-plugins` with `get_roblox_skill`. Keep the same `studio_id` throughout.
- For an installed plugin, use `execute_luau` in Edit to identify its widget
  by Title and owner under `PluginGuiService`, including hidden copies.
  If hidden, set only that widget's `Enabled` to true. For built-ins only,
  choose by label in `list_plugin_actions` and pass that row's four IDs to `open_plugin`.
- Match the visible widget and data model in `list_plugin_guis`. Pass its
  `plugin_gui_id` to `capture_plugin_gui`, `user_mouse_input` and `user_keyboard_input`.
  Inspect the capture and use `execute_luau` to locate the visible control.
  Click at `AbsolutePosition + AbsoluteSize / 2` in widget coordinates.
  Focus fields before typing. Recheck after each action and rediscover IDs
  after reloads or window changes. If ambiguous or unreadable, stop and
  report the blocker. Never guess coordinates or send unscoped input.

## Picking the instance

- Studio is reached through the `Roblox_Studio` MCP server. Its tools are
  deferred in Claude Code: load them with ToolSearch first, e.g.
  `select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__execute_luau`.
- **`notnorminal` and `spicyrotato` are accepted users** (the user, 2026-11-24). A console line `<name> joined live
  editing session` (Team Create) and a `__Rojo_SessionLock` naming Players.`<name>`, for either name, are expected:
  neither is reported or acted on.
- **Always call `list_roblox_studios` first.** Instance ids change between
  sessions. Pick the instance by placeId, never by position or name.
- **Three Studio windows are open** (the user, 2026-10-30):
  - **MOONLIGHT, placeId `104997607967276`** (pick it by that placeId): the
    game. Only the apply step happens here: a change already built and gated in a test place
    is merged to main, rebuilt or swapped in, glanced at in one Sonnet Play
    run, and left at a save point. Turns are short and follow the place-slot
    order.
  - **The test places** (the user, 2026-10-30: "the other test places have
    rojo running and could be used for parallel checks"): builds, gates and
    Play checks run here, in parallel with MOONLIGHT. Nothing in them ships, and
    they hold no place slot. Each has a director-owned worktree that Rojo
    serves live. The director moves it to a builder's commit with
    `tools/director/places.sh move` ([rojo.md](rojo.md) "Rojo quirks"); the
    builder never checks out, starts or stops Rojo there, and never commits in
    that worktree. Two builders sharing a place coordinate directly (one
    writer or Play at a time), and the director assigns who uses which.
    - **TestPlace2, placeId `72231162201649`**: the full world (Building,
      DalbitContext, DalbitDistrict). Rojo 34873 serves
      `$MOONLIGHT_ROOT/k-bbq-roblox-testplace2`. For context, district
      and Sky Garden work.
    - **TestPlace, placeId `135283198056591`**: the Building only, with no
      district or context. Rojo 34874 serves
      `$MOONLIGHT_ROOT/k-bbq-roblox-testplace`. For Building, lift, NPC
      and UI work.
    - **TestPlace3, placeId `115358272845375`**: an empty place (the user,
      2026-10-30, "to expedite"). Rojo 34875 serves
      `$MOONLIGHT_ROOT/k-bbq-roblox-testplace3`. Builders build the
      world they need there from code. b1 has it first, for 5g.
- `get_studio_state` shows Edit/Play mode. Builds run in Edit mode; the
  pathfinding, seat-response and walk gates run in Play mode.

## The tools

- `execute_luau` (datamodel `Edit`): runs at a restricted capability. Reading
  `Lighting.Technology` failed with "lacking capability RobloxScript";
  reading and writing `Script.Source` and `Script.Enabled` worked. Use
  `inspect_instance`, or ask the user, for what it can't read. For bulk
  instance creation, build chunks outside the DataModel, parent each, then
  `task.wait()` before the next.
- **Long runs must yield.** Any gate, scan or build over a large tree
  (tens of thousands of parts) runs in chunks with `task.wait()` between them,
  or runs offline. A call that never yields keeps Studio frozen after the MCP
  call times out, and it can't be stopped from outside. A non-yielding joints
  run on the 72k-part district froze TestPlace2 for about 40 minutes
  (2026-10-30). The district's joints gate runs offline only.
- `multi_edit`: creates a script when the path doesn't exist (pass
  `className`, first edit with empty `old_string`); otherwise applies exact
  string replacements.
- `script_read`: returns content with line numbers.
- `Workspace.README` is a **disabled** Script whose whole Source is one
  `--[==[ … ]==]` comment block. Rojo maps it from
  `studio/Workspace.README.lua` (through the symlink
  `studio/readme/README.server.lua`), so merging the mirror into main updates
  the place. To compare the two by hand (not a gate: the process rules drop
  mirror checksums), compare length and a rolling checksum:
  ```lua
  local s = workspace.README.Source
  local sum = 0
  for i = 1, #s do sum = (sum * 31 + string.byte(s, i)) % 1000000007 end
  return #s .. " " .. sum
  ```
  ```bash
  python3 -c "b=open('studio/Workspace.README.lua','rb').read();s=0
  for c in b: s=(s*31+c)%1000000007
  print(len(b), s)"
  ```
- `_G` persists between `execute_luau` calls in Edit mode (useful for
  holding an unparented clone or build across calls).

## Quirks of Studio and Roblox

Capture quirks are in [captures.md](captures.md).

- **`require` in Play gives a fresh copy** (a playtest, 2026-11-12): a module required from `execute_luau` is a
  separate instance from the one the running scripts hold, so its state tables are empty and wrapping its functions
  observes nothing. Read live state from what the game publishes (attributes, folders, stats such as
  DalbitNpcStats, console lines), and plan a trace on those before the run.

- **Capability.** `execute_luau` can read `Workspace.StreamingEnabled` but not
  the other streaming properties. `Lighting.LightingStyle` is readable and
  writable from `execute_luau` (Technology is not). The place attribute
  `RBX_OriginalTechnologyOnFileLoad` (Voxel 1, ShadowMap 3, Future 4) shows
  what the file loaded as.
- **Camera type.** After an `execute_luau` call that changes the client
  camera's type, the MCP resets it to Custom ("The execute_luau changed
  camera type. Resetting..."). Move a Scriptable camera and measure inside
  the same call.
- **CSG.** `BasePart:SubtractAsync` works under the restricted capability,
  but needs at least one of its parts in the DataModel ("CSG API requires at
  least one object to be linked to a DataModel"). `Kit.subtract` parks the
  base part in ServerStorage while it cuts, then destroys the inputs. A
  union keeps the base part's CFrame; `Kit.subtract` sets `UsePartColor`.
- A union's `GetMass() / CurrentPhysicalProperties.Density` gives its real
  volume, which is how the slice's CSG recipes were recovered (cylinders
  come out ~1.3 % under πr²h from faceting).
- **Unparented parts can't be raycast.** Measure an unparented build by
  bounding boxes (the narrowest gap at any height below `AVATAR_H`); use
  the clearances gate's rays only on a build in Workspace.
- **An invisible part still stops a raycast** while `CanQuery` is true: W3's
  wave-line carriers (Transparency 1) ended the laser beams 0.1 under the
  ceiling. Hidden carriers that a client raycast should pass through need
  `CanQuery` false (the corona's carriers have it).
- **A ray test of light must skip parts that don't cast shadows.** The VIP
  rail's glass (CastShadow false, Transparency 0.75) passes light but stops
  rays: a ray test of the VIP pools read 50% and 11% on the ledge, against
  94% and 85% with the glass excluded.
- **`character_navigation` sits the avatar in any Seat it brushes**,
  loungers and stone benches included. Route walk tests through aisle
  centres; to get up, set `Humanoid.Sit = false`, jump and `MoveTo` away at
  once (Space alone can re-seat it on landing).
- `character_navigation` reports "Success" even when it stops short (it
  does not route between floors from every start); read the
  HumanoidRootPart position on the server after each move.
- **A Humanoid climbs stacked fronts** (door panels, knob rails, handles,
  an overhanging work top) as a ladder, and steps up anything about 2.8
  high. The user allows climbing ("This is a game, keep it fun"): don't
  fight it, and build no anti-climb measures (README §17).
- **Roblox does not draw a transparent part behind a Glass-material part.**
  A Fabric core at Transparency 0.15 inside a Glass skin vanished; an opaque
  core shows.
- Neon at palette values like 205,175,140 reads as bright neon stripes;
  keep it near 128,106,82. Even at 128,106,82 a large Neon volume (the first
  light shaft, 12 × 26 × 68) reads as a flat orange slab: keep Neon to small
  recessed strips.
- **Dark saturated Neon may not bloom** (the wash's violet and blue lenses
  and haze): judge the glow in Play.
- **A SurfaceGui at `LightInfluence` 1 renders black in an unlit spot**: the
  wordmark text (captures 04, 05) is lit like its dark plate. Setting
  `LightInfluence` 0 on the client in Play shows whether the text renders
  (capture 05b); the place keeps 1 (the user's choice).
- **A Beam's attachments live in their part's frame**: the first wash test's
  head beams pointed up because their End attachment used the wrong axis;
  they now run along the light's own Face.
- Roblox's sun: the dusk azimuth moves toward +Z as GeographicLatitude rises
  above ~23.4 (sweep in SESSION-LOG §13). The place uses LightingStyle
  Realistic, GeographicLatitude 37.5.
- **StreamingEnabled and client scripts**: a client Script can start before
  the parts it needs have streamed in. Stream its model whole
  (`ModelStreamingMode` Atomic: ECLIPSE's Rig model, which holds ClubRig) or
  look a reference up on every use (MusicRooms' faders and doors).
- **`script.Parent` came back nil at call time** inside a function of a
  module required from an unparented clone. Capture what the module needs
  from `script.Parent` when it loads: Context holds its TaxiMotion template
  from load.
- **A smoothed signal needs its own range.** A threshold measured on the raw
  `RmsLevel` (0.07–0.38) never opened when applied to ClubRig's
  twice-smoothed swell (max about 0.22): the lasers never fired. Log the
  very signal a rule reads (a 10 Hz client log over one loop of the set,
  `docs/detail-notes/5c1-tools/laser/`) and take its percentiles, then
  simulate the rule on the log before building (`sim_burst.py`).
- `Stats.RenderCPUFrameTime` is readable on the client;
  `RenderGPUFrameTime` reads 0 in Studio, and the frame is capped at 33.3 ms
  in Studio. There are no frame-time checks (the process rules).
- `luau-analyze` reports `Fitout.luau` as "too complex to typecheck" (a
  type-inference limit, not a syntax error); it builds and runs.
- Studio is slower with many parts loaded (noticed at about 16,500).

- **HTTP from MCP-run code needs the Assistant's permission, port included** (the user, 2026-11-11). Besides
  HttpEnabled, Studio checks MCP Permissions (MCP at the bottom right, or Assistant > ... > Settings): Connect to the
  internet on Allow, and each target on the HTTP domain allow list as host and port (`127.0.0.1:8791` for the band
  logger's recv.py; a bare `127.0.0.1` is refused with "domain 127.0.0.1:8791 is not in the Assistant HTTP allowlist").
  Permissions are saved per game and per person, so set them in that place's own window. They cover the Edit
  datamodel only: in Play, MCP-run code in the Server datamodel is refused with "Assistant HTTP permissions are not
  configured" even with the list set. HTTP during Play goes through an ordinary Script in the place (the band logger's
  relay, the user's yes, 2026-11-11), deleted after the run and never saved.

## `start_stop_play` stuck on "Start play hasn't finished yet"

Both start and stop return this while Studio sits in Edit and still answers reads. Don't retry in a loop. Ask the user to press Play once in Studio; a `start_stop_play` stop then returns "Game Stopped" and the tool works again (2026-11-06, after a playtest kept calling tools past its report).
