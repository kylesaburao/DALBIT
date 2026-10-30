# Tooling

## Roblox Studio (MCP)

- Studio is reached through the `Roblox_Studio` MCP server. Its tools are
  deferred in Claude Code: load them with ToolSearch first, e.g.
  `select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__execute_luau`.
- **Always call `list_roblox_studios` first.** Instance ids change between
  sessions; pick the instance by placeId `104997607967276` (it lists as
  `DALBIT (placeId: 104997607967276)`).
- `get_studio_state` shows Edit/Play mode. Builds run in Edit mode; the
  pathfinding, seat-response and walk gates run in Play mode.
- Tools used and how they behaved:
  - `execute_luau` (datamodel `Edit`): runs at a restricted capability. Reading
    `Lighting.Technology` failed with "lacking capability RobloxScript";
    reading and writing `Script.Source` and `Script.Enabled` worked. For bulk
    instance creation, build chunks outside the DataModel, parent each, then
    `task.wait()` before the next.
  - `multi_edit`: creates a script when the path doesn't exist (pass
    `className`, first edit with empty `old_string`); otherwise applies exact
    string replacements. Used to create and update `Workspace.README`.
  - `script_read`: returns content with line numbers.
- `Workspace.README` is a **disabled** Script whose whole Source is one
  `--[==[ … ]==]` comment block. Rojo maps it from `studio/Workspace.README.lua`
  (through the symlink `studio/readme/README.server.lua`), so saving the mirror
  while Rojo is connected updates the place. To verify they match, compare length + a rolling checksum:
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

## Build kit in the place: `ServerStorage.DalbitBuild`

Every module is mirrored byte-for-byte in `studio/build/`; Rojo keeps the
place equal to main.

| Module | Mirror | What it holds |
|---|---|---|
| `Plan` | `Plan.luau` | Generated from `render_plan.py` (below). Layout: positions, footprints, heights, door sizes, wall thicknesses, fin angle, spawns, rails, and the walkability `TARGETS` (`{level, name, points, width}`) and `ARRIVAL_MAIN` / `ARRIVAL_LOWER`. |
| `Kit` | `Kit.luau` | `Kit.world/yaw` (plan → world), `Kit.SLICE`, `Kit.Palette`, `Kit.Finish` (which palette entry a piece uses), `Kit.LightColor*`, `Kit.Light` (one entry per light fixture type; `Kit.light(part, kind, face)` builds it), `Kit.Sound` (assets with library names and reasons, zones, the club muffle), `Kit.Detail` (every finish dimension, timing, seed; one entry each, derived ones such as `VENT_BRASS` computed from others), helpers `box/boxAt/cylinder/segment/subtract/light/folder/chunk/bands/tone/finish`. `Kit.folder` asserts that an existing child of the name is a Folder. |
| `Snapshot` | `Snapshot.luau` | `take(root)`, `lines(root)`, `sum(s)` (below). |
| `Build` | `Build.luau` | `Build.building(root)`: systems → zones → props → motion. The shell, one folder per system in `Build.SYSTEMS` (`Build.system(root, name)` builds one); the fit-out, one zone folder inside its system's folder per `{system, zone}` in `Build.ZONES` (`Build.zone(root, system, name)`); the props, a `Props` folder inside the zone's folder per entry in `Build.PROPS` (`Build.props(root, system, name)`); last, `Build.motion(root)` clones the `Ambient` client motion script into root with the `Kit.Motion` values as its attributes and enables it. `Build.slice(root)`: the vertical slice (regression gate). Children: `Structure`, `Facade`, `Surfaces`, `Raft`, `Furniture`, `Walls`, `Core`, `Stair`, `Fitout` (fit-out constructors), `Props` (prop templates and table settings), `Club` (ECLIPSE: the halo, the corona, the rig's fixtures and par cans, the haze boxes, the table pucks, speakers, DJ gear, LED walls, lasers, the club's dressing) (ModuleScripts, mirrored in `Build/*.luau`) and the Script templates `SeatResponse` and `DoorSwing` (`Build/*.server.luau`) and `ClubMuffle`, `ClubRig` and `Ambient` (RunContext Client, `Build/*.client.luau`). |


### Pushing modules: Rojo

Modules reach the place through Rojo (7.7.1, with its Studio plugin), never by retyping a
Source through a tool call. The project, its design and the offline proof are in
`docs/detail-notes/rojo-setup.md`. The director serves it from the main checkout, always on
(BUILDER.md "Process rules"); builders work in their own worktrees and go live by merging into
main, and never start, stop or repoint it.

- `default.project.json` at the repo root maps DalbitBuild's modules (`Plan`, `Kit`, `Snapshot`,
  `Build` and its children), DalbitContext's (the context, the district, the Sky Garden and
  `Build5o`, with their Script templates), `Workspace.README` (through the symlink
  `studio/readme/README.server.lua`), the runtime scripts (`ServerScriptService` and
  `ReplicatedStorage`: DalbitClub, DalbitLifts, DalbitSound, DalbitSky) and
  `ServerStorage.DalbitAnims`. Never the building.
- Serve: `rojo serve default.project.json` from the main checkout, in the background; check it
  with `curl -s localhost:34872/api/rojo`. The user presses Connect in the plugin (Plugins tab)
  with Two-Way Sync off; when it drops, the director asks for a reconnect (`ROJO CONNECT
  NEEDED`). While connected, every mirror that changes on main writes its Source into the place
  at once.
- **A stale session lock.** `ServerStorage.__Rojo_SessionLock` exists while the plugin is
  connected, with its Value set. If the place was saved while connected, the lock is saved with
  it and is still there after a restart, with its Value nil: no session is live. Leave it; the
  plugin takes it over on Connect (seen at the 5c1 resume). Connected means all three: the lock
  exists, the server answers, and the lock's Value is set.
- **Rojo never deletes what it doesn't map** (`$ignoreUnknownInstances` on every node). A script
  whose node leaves the project stays in the place: delete it there by hand, with the user's yes,
  and confirm the folder's children equal the project's nodes. A new module file needs its node in
  `default.project.json` before it syncs.
- Tell the user to save after any durable push.
- **Worktree agents can't run git on the main checkout** (they can't `git -C` into it from their
  worktree). A builder that runs agents in their own worktrees merges their branches into main itself
  (fast-forward), and that merge is what Rojo syncs.

- `Plan` is generated:
  ```bash
  cd plans && python3 export_luau.py ../studio/build/Plan.luau
  ```
  It exports every numeric UPPER_CASE constant of `render_plan.py`, then
  draws the sheet (`render_plan.build()`) to collect the walkability targets
  and writes them as `TARGETS` (424 constants and 271 targets). It reaches the place
  through Rojo, like every module.
- **`require` caches modules for the whole Edit session.** After changing a
  module's `Source`, `require(game.ServerStorage.DalbitBuild.Kit)` still
  returns the old table. Require a fresh clone of the whole folder instead;
  inside the clone `script.Parent` still resolves:
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, Snapshot = require(c.Build), require(c.Snapshot)
  ```
- **Build the shell** (the builder's standing yes within its brief): build into
  `Workspace.Dalbit.Building` one system per call from a fresh clone, and compare the whole folder with an
  unparented `Build.building` of the same clone and with
  `studio/snapshots/building.sums`:
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local f = Build.system(workspace.Dalbit.Building, "Stair")  -- after destroying the old system folder
  return S.rows(workspace.Dalbit.Building, false)
  ```
- **Rebuild the slice** in the place (it changes the place; the standing yes covers it):
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local root = Instance.new("Folder"); root.Name = "VerticalSlice_Kit"; root.Parent = workspace.Dalbit
  Build.slice(root)
  return S.rows(root, false)
  ```
  `Build.slice` also builds into an unparented Folder, which leaves the place
  unchanged: use that for experiments and diffs. Its rows must equal
  `studio/snapshots/vertical-slice.sums`.
- **Build the fit-out in place** (the builder's standing yes within its
  brief). Build a sibling folder, not inside the live Building, then swap:
  1. Merge the changed modules into main; Rojo syncs them into the place.
  2. From a fresh clone, build `Workspace.Dalbit.Building_Kit` with
     `Build.system` for every entry of `Build.SYSTEMS`, then `Build.zone` for
     every `Build.ZONES` entry, then `Build.props` for every `Build.PROPS`
     entry, one call each group with a `task.wait()` per step, then
     `Build.motion(root)` once, then compare
     `S.diff(workspace.Dalbit.Building, workspace.Dalbit.Building_Kit, false)`:
     only the phase's intended changes may show. Stop at an unanchored
     part or a change outside `Workspace.Dalbit`.
  3. Before any gate, move the old `Building` to ServerStorage (phase 4:
     `ServerStorage.Building_PreLower`, then `Building_Phase4v1` for the
     first lower-floor build) and rename `Building_Kit` to `Building`. Two Buildings in Workspace overlap part for part, which
     doubles colliders, Seats and SpawnLocations and contaminates
     pathfinding, walk tests and captures.
  4. Run the gates on the live `Building` (the locks gate with them), then
     take its rows for the phase end; the builder deletes its own backup
     once its phase gate passes.
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local f = Build.zone(workspace.Dalbit.Building_Kit, "Main", "Kitchen")
  return S.rows(f, false)
  ```
  To rebuild one zone later, destroy its folder (props included) and run
  `Build.zone` and, where it has props, `Build.props`.
- **Pushing a module**: with Rojo (above). The line-patch scripts of phases 4–5b are retired:
  BUILDER.md forbids retyping a module through a tool call.
- Constructors take the target folder first, build a Model outside the
  DataModel (`Kit.chunk`), parent it and yield (`flush`), and return it.
- Observed 2026-10-27:
  - `BasePart:SubtractAsync` works under the restricted capability, but
    needs at least one of its parts in the DataModel ("CSG API requires at
    least one object to be linked to a DataModel"). `Kit.subtract` parks the
    base part in ServerStorage while it cuts, then destroys the inputs. A
    union keeps the base part's CFrame; `Kit.subtract` sets `UsePartColor`.
  - A union's `GetMass() / CurrentPhysicalProperties.Density` gives its real
    volume, which is how the slice's CSG recipes were recovered (cylinders
    come out ~1.3 % under πr²h from faceting).
  - `screen_capture` with a camera position also works during Play mode.
  - `character_navigation` sits the avatar in any Seat its path brushes.
  - Roblox's sun: the dusk azimuth moves toward +Z as GeographicLatitude
    rises above ~23.4 (sweep in SESSION-LOG §13).
  - Neon at palette values like 205,175,140 reads as bright neon stripes;
    keep it near 128,106,82. Even at 128,106,82 a large Neon volume (the
    first light shaft, 12 × 26 × 68) reads as a flat orange slab: keep Neon to
    small recessed strips.
  - **Roblox does not draw a transparent part behind a Glass-material
    part.** A Fabric core at Transparency 0.15 inside a Glass skin vanished;
    an opaque core shows.
  - `_G` persists between `execute_luau` calls in Edit mode (useful for
    holding an unparented clone or build across calls).
  - `screen_capture` failed in one Play session ("missing field `data`") and
    worked again after stopping and restarting Play.
  - `character_navigation` reports "Success" even when it stops short (it
    does not route between floors from every start); read the
    HumanoidRootPart position on the server after each move.
- Observed 2026-10-28 (phase 3):
  - **Unparented parts can't be raycast.** Measure an unparented build by
    bounding boxes (the narrowest gap at any height below `AVATAR_H`); use
    the clearances gate's rays only on a build in Workspace.
  - **`character_navigation` sits the avatar in any Seat it brushes**,
    loungers and stone benches included. Route walk tests through aisle
    centres; to get up, set `Humanoid.Sit = false`, jump and `MoveTo` away at
    once (Space alone can re-seat it on landing).
  - **A SurfaceGui at `LightInfluence` 1 renders black in an unlit spot**:
    the wordmark text (captures 04, 05) is lit like its dark plate. Setting
    `LightInfluence` 0 on the client in Play shows whether the text renders
    (capture 05b); the place keeps 1 (the user's choice) until phase 5.
  - **A Humanoid climbs stacked fronts** (door panels, knob rails, handles,
    an overhanging work top) as a ladder, and steps up anything about 2.8
    high. The user allows climbing ("This is a game, keep it fun"): don't
    fight it, and build no anti-climb measures (README §17).
  - Requiring a lone `Kit` clone fails (`Kit` requires its sibling `Plan`):
    clone the whole `DalbitBuild` folder.
- Observed 2026-10-28 and 2026-10-29 (phase 5c1):
  - **`screen_capture` can miss moving SpotLight pools** that render in the live view: the
    moving heads' pools were missing from the Play captures after W1 (`5c1-play-01`, `-02`) while
    the user saw them live. Judge moving light in Play with the user, not from captures alone.
  - **Saving a capture**: `screen_capture` returns the image with a line
    `[Image: source: <path>]`, the JPEG it saved locally. Copy that file into the phase's captures
    folder under its record name (`cp "<path>" docs/detail-captures/<name>.jpg`); that copy is the
    saved capture.
  - **Local lights render from the editor camera** (the phase 5b observation below) bit the 5c1
    puck test too: a puck's pool only shows when the editor camera is near it. Move the editor
    camera first (`docs/detail-notes/5c1-tools/tablelights/stage2-camera.luau`), wait about 2.5 s,
    then capture at the same position.
  - **A smoothed signal needs its own range.** A threshold measured on the raw `RmsLevel`
    (0.07–0.38) never opened when applied to ClubRig's twice-smoothed swell (max about 0.22): the
    lasers never fired. Log the very signal a rule reads (a 10 Hz client log over one loop of the
    set, `docs/detail-notes/5c1-tools/laser/`) and take its percentiles, then simulate the rule
    on the log before building (`sim_burst.py`).
  - **A ray test of light must skip parts that don't cast shadows.** The VIP rail's glass
    (CastShadow false, Transparency 0.75) passes light but stops rays: a ray test of the VIP pools
    read 50% and 11% on the ledge, against 94% and 85% with the glass excluded.
  - **An invisible part still stops a raycast** while `CanQuery` is true: W3's wave-line carriers
    (Transparency 1) ended the laser beams 0.1 under the ceiling. Hidden carriers that a client
    raycast should pass through need `CanQuery` false (the corona's carriers have it).
  - **A Beam's attachments live in their part's frame**: the first wash test's head beams pointed
    up because their End attachment used the wrong axis; they now run along the light's own Face.
  - **Dark saturated Neon may not bloom** (the wash's violet and blue lenses and haze): judge the
    glow in Play.
  - `luau-analyze` reports `Fitout.luau` as "too complex to typecheck" (a type-inference limit,
    not a syntax error); it builds and runs.

## Context kit in the place: `ServerStorage.DalbitContext`

The context (README §13, §16, §20) has its own kit, mirrored byte-for-byte
in `studio/context/`; Rojo keeps the place equal to main.

| Module | Mirror | What it holds |
|---|---|---|
| `ContextPlan` | `ContextPlan.luau` | Generated from `context_plan.py` (below): `GROUND_Z`, `FADE_GONE`, `TIERS`, `OWN`, `DESIGNS`, `SIGNATURE_FINISHES`, `JUNCTION_H`, `JUNCTION_DECK`, `BRIDGE`, `TAXI`, `DETAIL` (the constructors' own sizes: floor, brass, lawn, tree, junction, mast, crown, bridge, garden, taxi), `TOWERS` (with a seed each), `ROUTES`. |
| `Context` | `Context.luau` | `Context.Finish`; constructors `segment`, `junction`, `crown`, `mast`, `bridge`, `stack`, `garden`, the design recipes in `Context.designs`, `tower`, `ownTower`, `skyline`, `taxi`, `taxis`, `build(root)`. It requires `ServerStorage.DalbitBuild.Kit` (the live folder, not a clone) read-only for the plan → world mapping, the palette and the part helpers, and its sibling `ContextPlan`. |
| `TaxiMotion` | `TaxiMotion.client.luau` | Script template (RunContext Client, disabled); `Context.taxis` clones it, enabled, into the Taxis model. |

- **`studio/context/context_plan.py`** is the source of truth for every
  context value. It reads the building's values from
  `studio/build/Plan.luau`. Pure Python 3:
  ```bash
  cd studio/context
  python3 context_plan.py                       # prints the checks only
  python3 context_plan.py OUT.svg ContextPlan.luau   # also the sketch and the export
  ```
  Each `.svg` argument gets the top-down sketch (rasterise it with the
  headless-Chrome line under "Plan generator"), each `.luau` argument the
  `ContextPlan` export. It prints the scale, ground z and sun bearing; per
  tower its gap to the plate, the sun corridor (clear, with its margin, or
  behind the plate), bearing, tier and how far the design reaches past its
  slot; per taxi route its length, lap time and distance to the plate and
  to the nearest tower; the part estimate from each design's `target`; then
  `checks PASS` or `FAIL`, and it exits non-zero on a fail. The checks use
  `extents(t)`, every design's real plan reach, so a new design adds its
  case there. Change values here, run it, keep the checks passing, re-export
  `ContextPlan.luau` and merge it into main (Rojo syncs it).
  Expected output ends:
  ```
  north        1336     24       320          98  ok
  east         1935     43       301          75  ok
  south (bel   1524     30       330          76  ok
  ...
  checks PASS
  ```
- **`studio/context/render_elevations.py`** draws offline elevations of the
  signature towers from Snapshot lines (unparented parts don't render in
  Studio): for each design, the view from the plate centre toward the
  tower (orthographic, z-buffered) with a small plan, and one lineup sheet
  at one scale, rasterised with headless Chrome:
  ```bash
  python3 render_elevations.py [--suffix=-v2] [--only NW,E] PARTS.txt OUT_DIR
  python3 render_elevations.py --log [--suffix ...] [--only ...] TAG OUT_DIR
  ```
  `PARTS.txt` holds one `<tower>|<Snapshot line>` per line; with `--log`
  the rows come from the newest Studio log (below). Its docstring has the
  Luau that prints them.
- **Build the context in place** (the builder's standing yes within its
  brief). Merge the changed modules into main (Rojo syncs them). Take
  `S.rows(workspace.Dalbit.Building, false)` before and after: the context
  build must leave it unchanged. Build from a fresh clone, one step per call,
  holding the clone in `_G` (it persists between `execute_luau` calls):
  ```lua
  local c = game.ServerStorage.DalbitContext:Clone(); _G.ctxClone = c
  local Context = require(c.Context)
  local sky = Instance.new("Folder"); sky.Name = "Skyline"; sky.Parent = workspace.DalbitContext
  Context.skyline(sky)
  -- next calls: require(_G.ctxClone.Context).ownTower(workspace.DalbitContext)
  --             require(_G.ctxClone.Context).taxis(workspace.DalbitContext)
  ```
  The reference is the same clone built unparented,
  `Context.build(Instance.new("Folder"))`; compare the two with
  `require(game.ServerStorage.DalbitBuild:Clone().Snapshot).rows(root, true)`
  and with `studio/snapshots/context.sums` (total 8930 / 717132973). Before a rebuild,
  move the old models to a ServerStorage backup; the builder deletes it once
  its phase gate passes. `Context.tower` parents each
  tower Model before flushing its chunks, so each write into the DataModel
  is one chunk. Context requires the live `DalbitBuild.Kit`, so `require`
  caching applies to it: after changing a DalbitBuild module in the same
  Edit session, the context build can still see the old Kit.
- **Export `render_elevations.py`'s rows through the Studio log.**
  Returning thousands of lines through `execute_luau` is slow; print them
  instead, tagged and numbered (`TAG|<tower>|<n>|<line>|END`), with a
  `task.wait()` every 250 prints so Studio stays responsive (the Luau is in
  the script's docstring). `--log` reads them from the newest
  `~/Library/Logs/Roblox/*Studio*.log` in order of `n`; a gap or a
  conflicting repeat is an error. Snapshot gates never export lines: they
  use `rows` and `diff` (below).
- **Measure the haze with camera-only captures**: no parts written, only
  `screen_capture` camera positions at set distances from the building (the
  massing and its contrast against the fog), and from higher up at a slant
  (README §16: captures 00a–00d).
- **Persistent streaming check** (Play, BA2's window at the time):
  `Workspace.StreamingEnabled` is on, so on the client count the BaseParts
  under `workspace.DalbitContext` and compare with the snapshot's count
  (8,911): every Persistent model streams to every client. Check the
  snapshots again after Play.
- **Frame time** (Play, client): `Stats.RenderCPUFrameTime` read on the
  client, averaged over 2 s, at the same view with and without the context
  (README §19: +1.6–2.0 ms).
- Observed 2026-10-28 (phase 5a):
  - **`script.Parent` came back nil at call time** inside a function of a
    module required from an unparented clone. Capture what the module needs
    from `script.Parent` when it loads: Context holds its TaxiMotion
    template from load.
  - **`screen_capture` timed out with many parts loaded** (twice during the
    second test). TaskStop the hung call and take it again, one capture at a
    time.
  - **`screen_capture` ignores a client Scriptable camera.** Aim it with a
    camera position instead; for a moving craft, aim about 1.5 s ahead of
    it.
  - **`Stats.RenderCPUFrameTime` is readable on the client;
    `RenderGPUFrameTime` reads 0 in Studio**, and the frame is capped at
    33.3 ms in Studio, so only RenderCPU shows the cost.
  - `execute_luau` can read `Workspace.StreamingEnabled` but not the other
    streaming properties.
- Observed 2026-10-28 (phase 5b):
  - **`screen_capture` lights the scene from the editor camera, not from the
    capture camera.** It moves the camera only for the shot, but Studio picks
    the local lights to render (and their shadows) from where the editor
    camera really is, so a lit view far from it comes out with missing or
    wrong lights. Move the editor camera to the view first, wait, then
    capture at the same position:
    ```lua
    workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(70, 30, -165), Vector3.new(70, 22, -215))
    task.wait(2.5)
    ```
    Lit captures from before phase 5b were taken without this; retake a
    "before" view rather than compare with them.
  - **After an `execute_luau` call that changes the client camera's type,
    the MCP resets it to Custom** ("The execute_luau changed camera type.
    Resetting..."). Move a Scriptable camera and measure inside the same
    call.
  - **Lighting style**: `Lighting.LightingStyle` is readable and writable
    from `execute_luau` (Technology is not). The place attribute
    `RBX_OriginalTechnologyOnFileLoad` (Voxel 1, ShadowMap 3, Future 4)
    shows what the file loaded as.
  - **StreamingEnabled and client scripts**: a client Script can start
    before the parts it needs have streamed in. Stream its model whole
    (`ModelStreamingMode` Atomic: ECLIPSE's Rig model, which holds ClubRig)
    or look a reference up on every use (MusicRooms' faders and doors).
  - **Audio checks** (Play, client): put an AudioListener on the camera,
    wire it to an AudioAnalyzer and read `RmsLevel` (averaged over 2–3 s);
    wire a second analyzer off the AudioPlayer to normalise by the track's
    own level (listener/source). To hear one sound alone, set the other
    players' Volume to 0 on the client (local, not replicated; restart Play
    after).
  - **Rebuilding the Sound system alone** (`Build.system(root, "Sound")`)
    leaves MusicRooms without UMBRA's bookcase door (the UMBRA zone adds
    it) and ClubRig's Music reference on the old player: rebuild the
    Lower/Eclipse and Lower/Umbra zones after it. Those zones need a
    Sound folder beside them, so they can't be built without the systems.

## Phase 5o: the district, the Sky Garden and the lifts

README sections 21 to 26; DECISIONS "5o"; the place's steps in order are
`docs/detail-notes/5o/place-runbook.md`.

### The plans

Each prints its checks and exits non-zero on a fail; each `.luau` argument gets its export
(generated, never hand-edited: re-export after any change, and the export must equal the file
byte for byte). `district_plan.py` and `skygarden_plan.py` read `context_plan.py` and
`studio/build/Plan.luau`, so re-run all three after a change to either.
```bash
cd studio/context
python3 context_plan.py OUT.svg ContextPlan.luau            # the towers, FALL_Z (5o block)
python3 district_plan.py OUT.svg DistrictPlan.luau          # checks 1-7, E (keepers), F (fall height); about 10 s
python3 district_plan.py --car-samples                      # samples for tests/carmodel.luau
python3 skygarden_plan.py OUT.svg SkyGardenPlan.luau        # needs numpy (the walkability grid)
```
To prove an export unchanged, write it to a temp file and `cmp` it with the repo's.

### The build order in the place

`Build5o` (`studio/context/Build5o.luau`, `ServerStorage.DalbitContext.Build5o`, run only from
`execute_luau`): from a fresh session after the Rojo sync (`Build5o.kitFresh()` reads `fresh`),
1. the Building rebuilt by "Build the fit-out in place" (the lift leaves are unlocked; the rows
   stay equal to `building.sums`);
2. `Build5o.spawn("context", folder)`, polled with `Build5o.status`, then `Build5o.swap("context",
   folder)` (the old one to `ServerStorage.DalbitContext_Pre5o`);
3. the same for `"district"` (`Workspace.DalbitDistrict`);
4. `Build5o.garden(folder)` and `Build5o.swap("garden", folder)` into the new
   `Workspace.DalbitContext` (after the context);
5. `Build5o.settings()` (FallenPartsDestroyHeight);
6. the locks gate with `_G.gateRoots` the Building, the Context and the District; rows to
   `studio/snapshots/context.sums`, `district.sums`, `skygarden.sums`.

Every Build5o function yields (task.wait) after each chunk, write or chunk's worth of counted
parts: **no long non-yielding run in any Studio** (the user's rule, 2026-10-30). For the same
reason **the joints and coplanar gate never runs in Studio on the 5o builds**; it runs offline
(below). The locks gate runs in Studio (fast on all three roots).

Measured in b1's TestPlace2 (2026-10-30): Context 19,904 parts in 1.2 s, Sky Garden 7,073 in
0.4 s, District 71,634 in 4.2 s, Building 50,351 in 9.1 s.

### Loading scripts into a place without Rojo

Setting `Script.Source` fails for a source over 200,000 characters (Kit.luau, Build.luau and
DistrictPlan.luau are over it); write those with `ScriptEditorService:UpdateSourceAsync` (b1's
TestPlace2). With Rojo connected, Rojo writes them.

### 5o offline harnesses

In the repo, run from the repo root:
- `luau studio/context/tests/district.luau -a "$(cat studio/build/Kit.luau)" "$(cat
  studio/context/District.luau)" "$(cat studio/context/DistrictSound.luau)" "$(cat
  studio/context/SkyGardenSound.luau)"`: District.build on stand-ins (the ground: 10,147 parts,
  388 lights, 73 models, chunks at most D.chunk, every part within GROUND_Z - 20 .. + 100, the
  signal lamps unlocked and tagged, the day-night tags), and the street's and the garden's sound;
  ends `ALL PASS`. It does not run Shophouse or Traffic.
- `luau studio/context/tests/carmodel.luau`: CarModel against `district_plan.py --car-samples` and
  the signal schedule (36 passed).
- `luau studio/lifts/tests/run.luau`: Dispatch (24 passed, a soak among them).
- `luau studio/lifts/tests/lifts.luau`: the cars' geometry and ride times (4 passed).

In session scratchpads (not kept: the scratchpad goes with its session). **Proposed**: move each
into the repo as a test with its runner, the context and district ones into `studio/context/tests/`,
the joints one into `studio/gates/tests/`:
- b2's 5o joints and coplanar harness, `gate5o.py <repo> own|skyline|traffic|lifts|garden|district`
  (`/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/scratchpad/h/`): builds each family on build_mock_test's mock and runs
  `studio/gates/joints.luau` on it. The only 5o joints gate.
- b1's step G mock (`/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3d80ea50-b050-4dc0-9a2b-c0415608037d/scratchpad/b5o/run.sh <repo>`): the real Kit and every
  DalbitContext module on count-b's Roblox mock, extended with Clone, IsDescendantOf, CFrame
  Inverse and task.spawn; runs Build5o's builds, swaps (the largest write, the backups, the
  lobby paths) and settings. Beside it in that scratchpad: the buildings and shops (`count-b/run.sh`, `count-e/integ.sh`:
  59,383 parts), the Sky Garden (`sg/run.sh`: needs a CollectionService stub since b3's day
  tags), the traffic (`count-traffic/run.sh`: 1,623 parts) and the towers' seeded count
  (`count/run.sh`: needs DistrictPlan and Kit.Detail's JOINT_ASPECT and COPLANAR_SET in its stub
  Kit, or the mock instead) sit beside it.

## Walkability gate in Play mode

Pathfinding to every exported target, from the arrival point of its floor,
with `AgentRadius = width / 2` and `AgentHeight = AVATAR_H`
(`AgentCanJump = false`). Two lessons:
- `ComputeAsync` can report `Success` for a goal it cannot reach, ending at
  the barrier in front of it (outside the façade glass, past a portal end).
  Count a target reached only when the last waypoint is within 1 stud of the
  goal (horizontally).
- The navmesh is built from 4-stud voxels, so a passage exactly 12 wide can
  fail at radius 6 (the cross-floor route at the stair turn passes at 5).
  Run controls that must fail (a closed lift, a 6-wide door at radius 6, the
  12-wide core door at radius 7) to show the gate discriminates.
Targets are found on the floor by a downward ray from 4 above the floor
level, so the pit (−2) and the VIP ledge (+1) need no z in the export.
- **Swing doors** (the ECLIPSE flush door and the two UMBRA bookcases) close
  at run start. Before the gate, set the attribute `HoldOpen` true on each
  door model and wait `SWING_TIME` plus a margin; the leaves open and stay
  open. The control is **both bookcases closed**: UMBRA has two entrances,
  so closing one still leaves a route; with both closed every UMBRA target
  fails (phase 4: 0 of 40 reached).
- The gate uses each target's own width: UMBRA's seat targets are width 3,
  so radius 1.5 (README §4's UMBRA exception).
- Phase 4 result: 179 targets, 7 failed, all navmesh limits the user
  accepted (README §19): the 6 of phase 3 and "north private rooms (front)"
  (74, 198), width 12, NoPath at radius 6 and 5.5, passing at 5, 13.40 built.
  Controls: lifts and fire stair NoPath; lobbies at radius 7 NoPath; the
  UMBRA doors NoPath at radius 6, pass at 3; G1 NoPath at 6.
- Phase 3 result: 138 of 144 pass; the six NoPath are navmesh limits the
  user accepted (README §19): the four width-12 hall targets beside the
  12.00-wide lanes fail only at radius 6, and a dead-end 6.4 aisle at x 136
  fails at radius ≥ 3. Probe a failure at radius 6 down to 1 and walk it with
  an avatar before calling it a navmesh limit.
- Phase 5c2 result: 271 targets (102 main, 169 lower), 13 NoPath: the 6
  of phase 3; the two targets at ECLIPSE's high-top stools at (156, 113),
  passing at radius 2; and west room 3's five targets at radius 3, passing
  at 2 (an avatar walks in; room 4's identical 8-wide gap between its
  tables passes). The last 7 wait for the director's and the user's
  acceptance (DECISIONS 5c2).
- The navmesh rounds some 4.8 gaps between channel cubes open and others
  shut, so a control path across a channel at radius 3 can detour through
  another gap. Avatars can step through every gap.

## Seat-response test in Play mode

For each case (a new terrace grill, the slice terrace grill, a new light-less
table, a slice table with its HoodLight, a banquette bench Seat): record the
assembly's parts (world Y of centre, top, bottom, size; a union by bounding
box) and any HoodLight colour; `PivotTo` the player's character above the
Seat and call `Seat:Sit(humanoid)`; wait `TWEEN_TIME` + 1 and record again;
then set `humanoid.Sit = false`, destroy the SeatWeld, `PivotTo` an aisle
point, wait again and record. Pass: a vent rises `VENT_RISE` with its posts
lengthening from fixed bottoms, and its risen top stays below the seated
head's bottom (the chin: 23.969 for an R15, the risen top 23.800); a hood
drops `HOOD_DROP` with its rod's top fixed at the raft; a HoodLight tweens to
`LightColorSeated` and back; everything returns exactly; no console errors.

## Built clearances: `studio/gates/clearances.luau`

Run it with `execute_luau` (datamodel `Edit`). It casts rays both ways from a
probe point against collidable parts under the root and prints one line per
measure: label, built, plan value, the parts hit. Probes and plan values come
from `Plan` (and `Kit.Detail` for build-detail sizes).
- Root: `Workspace.Dalbit.Building` by default; to gate another build (a
  sibling rebuild), set `_G.gateRoot` to its folder first. It is cleared on
  use, and the first output line names the root measured.
- **Probe height:** probe at the height of the surface the plan registers,
  not blindly at one height: just above the floor for channel cubes, just
  under `COUNTER_Z` for standing-table and work tops, through a grill table's
  top or its chairs' backs, under `BALUSTRADE_H` for the void balustrade.
  Where the plan registers a reach round an obstacle (`STAND_REACH`), the
  line measures the solid edge and its plan value adds the reach.
- A line reads short of its plan value where the plan measures to a glass
  centreline or a void edge and the ray hits the glass face or the
  balustrade shoe (phase 3: six such lines, all above the standard).
- The leaves are measured as built, parked open: decor (props, glow and LED
  strips, brass rings) counts as open; Seats and the swing leaves are solid.
- **Lower-floor lines (phase 4)**: the glass bar's ends, staff aisle and door
  line; the UMBRA and service bar staff aisles; the communal lanes (13.40 /
  13.40); each private room's screen door; the bar-lounge aisles and the
  group north of B2; the pit rim to the DJ plinth; the VIP booth arm; the
  service stools to the pit rail; the flush door's and both bookcases' clear
  widths with their leaves parked; the UMBRA inside target to the south
  glass; the UMBRA spine (west wall to the westmost seat, probed on the
  seat's box edge away from the bar-lounge doorway, so the ray can't leave
  through it: 12.40); one aisle between clusters; cluster to the bar stools;
  the chandelier bottom (11.00) and bulkhead underside (14.00); and the
  heights of the glass-bar top and stool, the communal top, a room hood, the
  pit ceiling and a VIP seat.
- Expected off plan, by design (phase 4): the glass-bar ends 7.45 / 8 and
  door line 12.35 / 12.9 (the glass on its strip's centreline), the VIP arm
  0.45 / 0 and the service stools 14.05 / 13.9 (rails off the edge lines);
  the UMBRA aisle 3.38 / 3.08 and cluster to stools 10.79 / 9.32, wider than
  plan because the plan registers turned seats by their bounding boxes; and
  phase 2–3's known lines.
- Measured by ray outside the file (phase 4): the DJ plinth to the east glass
  0.15, the UMBRA booth backs to the south glass 0.15.
- **Phase 5c2** (100 lines, all within 0.05 of plan or at a documented glass
  offset): west room 1 (`WEST_RESTROOM_ROOM`) has no screen door to probe;
  the UMBRA inside target's lane ends at the piano (plan 33 - 17.7 = 15.3,
  built 16.10); the lower ceiling probe meets a ceiling detector at 15.88,
  as the ceiling services hang below the ceiling.

## Structural lock

The fixed architecture people walk on, lean on or look through is locked:
floors, slabs, columns, walls, façades, glass and guards, stairs, the core,
every context tower and `OwnTower`. `Locked` stops the Studio editor
selecting or dragging a part in the viewport; scripts are unaffected (the
swing doors, the strips and the taxis move by CFrame). Anything that opens
or moves, gives light or sound, or is furniture, fittings or props stays
editable.
- **One rule, in the Kit.** `Kit.structural(target)` marks target and every
  BasePart under it with the attribute named `Kit.STRUCTURAL`, sets
  `Locked`, and errors on a part that is not anchored. The structural
  constructors call it at build time, so every rebuild and swap stays
  locked; nothing is locked by default. Every new structural piece calls it.
- **Gate: `studio/gates/locks.luau`** (Edit mode, read-only). For every
  BasePart under `Workspace.Dalbit.Building` and `Workspace.DalbitContext`
  it reports the structural parts and how many are Locked and Anchored
  (pass: all), and the non-structural parts that are Locked (pass: 0). It
  names the first failures, and a root with no structural parts fails. It
  reads the attribute name from the Kit and keeps no list of its own. To
  gate sibling builds, set `_G.gateRoots` to a list of their folders first;
  it is cleared on use. It runs with the snapshot gates.
- **Hand edits** (the user, in the Studio command bar, with the model
  selected in the Explorer). Unlock:
  ```lua
  for _, m in game.Selection:Get() do local l = m:GetDescendants(); table.insert(l, m); for _, p in l do if p:IsA("BasePart") then p.Locked = false end end end
  ```
  Relock (only parts carrying the Kit's structural attribute):
  ```lua
  local A = require(game.ServerStorage.DalbitBuild:Clone().Kit).STRUCTURAL; for _, m in game.Selection:Get() do local l = m:GetDescendants(); table.insert(l, m); for _, p in l do if p:IsA("BasePart") and p:GetAttribute(A) then p.Locked = true end end end
  ```
  A hand edit to structure goes back into `render_plan.py` (layout) or the
  Kit (finishes and details), or the next rebuild undoes it.

## Captures

Verification views are kept per phase, each camera position (world camera →
look-at) recorded in SESSION-LOG: `docs/slice-captures/`,
`docs/kit-lock-captures/`, `docs/shell-captures/`,
`docs/fitout-main-captures/` (phase 3; plan crops in its `plan/` folder),
`docs/fitout-lower-captures/` (phase 4; plan crops and the §4 proposals in
`plan/`, the facade tint test in `tint/`), `docs/context-captures/` (phase
5a; the plan sketch in `plan/`, the signature towers' elevations, in-place
test and ring captures in `signature/`), `docs/lighting-captures/` (phase 5b)
and `docs/detail-captures/` (phase 5c; files named by phase, `5c1-*`, plan
crops in `plan/`). Camera positions up to phase 4 are given in plan
coordinates (x, y, z) and passed as world (x, z, −y); the context's and phase
5c1's are recorded in world coordinates. Save each capture by copying the file
`screen_capture` names (above).
`screen_capture` returns a 1830 × 1080 JPEG; hide the avatar
(`Transparency` 1, Play only) or park it out of frame.

## Snapshot: prove two builds are the same

`Snapshot.take(root)` writes one line per BasePart, per Light and per audio instance under root,
without names (so repeated names and hierarchy don't matter), sorted by the
full line text:

- part: `part <ClassName>[/<Shape>] <Material> rgb r,g,b t <Transparency>
  refl <Reflectance> anchored collide touch shadow pos x,y,z size x,y,z
  ori x,y,z`, plus `usePartColor` for a union. `/<Shape>` is added for a
  `Part` so a cylinder never matches a block.
- light: `light <ClassName> rgb r,g,b brightness range angle face shadows at
  <parent part position>`; `-` for a PointLight's angle and face.
- audio: `audio AudioPlayer <asset> volume v looping b autoplay b`,
  `audio AudioEmitter <DistanceAttenuationMode> bounds near,far at
  emitter@<part position>`, `audio AudioFader volume v`, `audio AudioFilter
  <FilterType> frequency f`, `audio Wire <source> -> <target>`, a wire end
  being a player's asset, an emitter's `emitter@<position>` or a class name.
  A build without audio gives the same text as before audio lines existed.
- **Tracing a light change** (phase 5b): index both builds' lines by
  instance (a part by its name, a light by `<type> < <parent name>`), then
  count the lines each tag adds or removes; every changed line must belong
  to an intended fixture or part. The script is the session's
  `gate_trace.luau` (copied snapshot line functions, test tooling only).
- Numbers are `%.3f` (0.001); `-0.000` is written `0.000`. Colours are
  `floor(c * 255 + 0.5)`.
- The last line is `count <n> checksum <sum>`; sum is the rolling checksum
  above over every byte before that line (each body line ends in `\n`).

The field list is a superset of the kit-lock brief's (it adds Shape,
Reflectance, CanTouch, CastShadow and UsePartColor). It cannot see union
geometry (only the bounding box), names, hierarchy, scripts or the Lighting
service; check those separately (the kit-lock session compared a names +
class + PrimaryPart tree of both builds and the SeatResponse source).

Gates call `rows` and `diff` in Studio, so only numbers and changed lines
leave Studio; a snapshot's full text is never exported.

- `Snapshot.rows(root, modelRows)` returns one row per key, in key order,
  then the total row:
  ```
  <key> count <n> checksum <sum>
  (total) count <N> checksum <S>
  ```
  A line's key is the path of Folders below the root, joined by `/` (the
  root's own name is never in it), up to the first ancestor that is not a
  Folder; with `modelRows` true, when that ancestor is a Model its name ends
  the key. Lines with no Folder (or row Model) above them go in the
  `(root)` row. `count` counts lines, not parts. A row's checksum is taken
  as `take`'s, over its own sorted lines; every line is in exactly one row,
  so the row counts add up to the total. The `(total)` row is the whole
  root and equals `take`'s last line. Every row ends in `\n`, so the return
  is byte-identical to its `.sums` file: save it and `cmp` the two. Building
  and the slice pass `false` (a row per system, zone and Props folder, e.g.
  `Lower/Eclipse` and `Lower/Eclipse/Props`); the context passes `true` (a
  row per tower, `OwnTower` and `Taxis`).
- `Snapshot.diff(a, b, modelRows, cap)` compares reference `a` (the backup,
  or the live copy when the candidate is built unparented) with candidate
  `b`, row by row:
  ```
  a (total) count <n> checksum <sum>
  b (total) count <n> checksum <sum>
  rows changed <k> removed <r> added <s>
  - <key> | <line>
  + <key> | <line>
  ```
  `-` lines are only in `a`, `+` lines only in `b`, in key order, at most
  `cap` of them (default `Snapshot.DIFF_CAP`, which keeps one
  `execute_luau` return small); the counts cover every changed line. A part
  that moved to another row shows as `-` in one row and `+` in the other.
- Always require Snapshot from a fresh clone of the current `DalbitBuild`,
  whatever modules built the roots: a `DalbitBuild_*` backup's own Snapshot
  may lack `rows` and `diff`.
- On a slice mismatch, build a reference slice unparented with the backup
  modules (`ServerStorage.DalbitBuild_*`, kept until the director's review
  of a phase that changes modules) and diff the new slice against it.

```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.Dalbit.Building, false)
-- on a mismatch, against the old Building's backup in ServerStorage:
-- return S.diff(game.ServerStorage.<backup>, workspace.Dalbit.Building, false)
```
```lua
-- the slice: reference built by the backup modules, candidate by the current ones
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
local a, b = Instance.new("Folder"), Instance.new("Folder")
require(game.ServerStorage.DalbitBuild_<backup>:Clone().Build).slice(a)
require(game.ServerStorage.DalbitBuild:Clone().Build).slice(b)
return S.diff(a, b, false)
```

The tables in `studio/snapshots/`, each written byte for byte from the
Studio return:
- `building.sums`: `rows(Workspace.Dalbit.Building, false)`.
- `context.sums`: `rows(Workspace.DalbitContext, true)`.
- `vertical-slice.sums`: `rows(<an unparented Build.slice>, false)`, what
  `Build.slice` must reproduce (the `VerticalSlice` folder is no longer in
  the place).

### Tracing a snapshot diff to constants (kit-lock Gate B)

Build into unparented folders from a fresh clone, overriding constants on the
required `Plan` / `Kit` tables before each `Build.slice` call: all old values
(must equal the old reference), all new values, each group alone, and all
new values minus each group. Read the removed and added lines from
`Snapshot.diff` (the old build as `a`). A line removed or added in the full diff
depends on group g when it changes with g alone (removed lines) or disappears
when only g is reverted (added lines). Every changed line must depend on at
least one changed group.

Phase 3's VENT trace used the same method on the slice terrace grill: the new
kit with `VENT_Z` and `VENT_T` overridden back reproduced the old slice and
`building.txt` exactly; each of the four changed vent lines changed with
`VENT_Z` alone, `VENT_T` alone or both; the same was then done for
`VENT_BRASS`. The candidate went to the director before `vertical-slice.txt`
was re-baselined.

## Plan generator: `plans/render_plan.py`

Pure Python 3, no dependencies. It writes an SVG sheet and prints the checks.

```bash
cd plans
python3 render_plan.py sky-junction-c3.svg          # writes SVG, prints checks
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
  --disable-gpu --hide-scrollbars --force-device-scale-factor=1.5 \
  --window-size=2520,1860 --screenshot=$PWD/sky-junction-c3.png \
  file://$PWD/sky-junction-c3.svg                    # rasterise to 3780 x 2790 PNG
```
Chrome prints harmless `task_policy_set` / allocator warnings. matplotlib is
not installed on this machine; the SVG + headless-Chrome route was used
instead. To inspect a detail: `sips -c H W --cropOffset Y X in.png --out crop.png`.

### Structure of the script

- **Palette** constants (drawing colours only; not build colours).
- **Geometry constants**: every coordinate the plan uses (`PLATE`, `COLS`,
  `CROSS*`, `CORE`, `AXIS_X`, `VOID`, `SHAFT`, `CHANNELS`, `PORTAL_DOOR`,
  `WING_DOOR`, `TERRACE_X`, `LAWN_RECT`, `BAR_GLASS`, `PARTITION_Y`,
  `CLUB_AXIS_Y`, `CLUB_DOOR`, `VESTIBULE`, `DANCE`, `DJ_CLUB`, `DJ_PLATFORM`,
  `SPEAK_DOOR`, `VIP_RAIL_Y`, the `Z_*` height levels, `PIT_DEPTH`,
  `VIP_RISE`, and the clearance constants `CLEAR_PRIMARY = 12`,
  `CLEAR_AISLE = 6`, `CLEAR_COLUMN = 6`), and the main-floor fit-out's
  (`CHANNEL_*` and `CHANNEL_CUBES`, `STAND_*`, `HOST_DESK`, `WORDMARK`,
  `DJ_*`, `LOUNGE_*`, `KITCHEN_*`, `BUTCHER`, `BANQUETTE*`, `CORE_RAFT`,
  `NORTH_RAFTS`, `WING_RAFT`, `KITCHEN_RAFT`, `RAFT_CUTOUTS` from
  `raft_cutouts()`, `PLANTER_*` and `PLANTER_BAYS`, `LOUNGER_*`,
  `BENCH_ROWS`, `COUNTER_Z`, `VENT_*`). Change geometry here, not in
  literals elsewhere. The water channels are walkable; only their stone cubes
  are registered solid.
- **Registries:**
  - `reg(level, name, x0, y0, x1, y1, kind)` records a footprint in `OBST`.
    `kind="item"` (furniture, default) is checked against columns and blocks
    walking; `kind="room"` is only checked against columns (a room may
    contain a column as a feature); `kind="raised"` (a raised floor one
    riser up, such as the floor-seating platform) is checked against
    columns but is walked onto, so it doesn't block walking; `kind="solid"`
    (walls, glass, water, core, voids) blocks walking but is exempt from the
    column rule.
  - `target(level, name, [(x, y), …], width)` records a point that must be
    reachable at `width` (6 = aisle, 12 = primary route). Any listed
    alternative counts.
  - `table(v, level, name, cx, cy, …)` draws a grill table, registers its
    footprint and adds approach targets on its chair sides.
  - `wall_with_openings(level, x0, y0, x1, y1, openings, horizontal)`
    registers a wall or glass strip as solid with gaps for doors.
- **Drawing functions:** `main_plan`, `lower_plan(v, sec_y)`, `section`,
  `legend`, `notes`, `build`. Shared pieces: `grill_table`, `raft`, `columns`
  (ring + cruciform), `core(v, spawn, svc_door)`, `facade_fins`,
  `stair_plan(v, level)`.
- **Checks** (printed on every run):
  - `clearance_report()`: every non-solid footprint against every column
    (≥ `CLEAR_COLUMN`; rooms that contain a column are measured from the
    inside), plus a fixed list of key walkway widths.
  - `walk_report()`: flood-fills each floor over a `WALK_STEP` (0.5) point
    grid from the arrival point (`ARRIVAL_MAIN`: the lobby spawn;
    `ARRIVAL_LOWER`: the stair foot), keeping points whose exact Euclidean
    distance to every obstacle (plate edge, columns, cruciform, all footprints but
    rooms and raised floors) is at least half the width, and lists every unreachable
    target. A target is reached when a grid point around it is. `table()`
    registers each seated side as its own target.
- Expected output when everything is fine:
  ```
  column clearance (min 6): 1611 pairs checked, 0 below minimum
  ...ok lines for each walkway...
  column drink rings (min 6): 218 pairs checked, 0 below minimum
  corona clearance (min 2): 16 rig points checked, 0 below minimum
  walkability main: 102 targets from (68.0, 138), 0 unreachable
  walkability lower: 111 targets from (82.0, 100.0), 0 unreachable
  ```
- When you add furniture, register it with `reg` (or draw it with `table`)
  and add a `target` for it. Otherwise the checks can't see it, which is
  exactly how the sealed-portal bug slipped through before the walkability
  check existed.
- To prove a check catches a bug, copy the script, reintroduce the bug with
  `sed`, run the copy and confirm the check fails (done for the sealed portal
  and for the old bar-lounge row).
- SVG text is passed through `html.escape`; an unescaped `&` once broke the
  whole sheet.

## Agents used

- A general-purpose subagent on the **Fable** model reviewed the plan sheet
  (see `docs/reviews/`). Its scratch files (crops and a measuring script) were
  in the session scratchpad and are not preserved; the report is.
- Kit lock (2026-10-27): general-purpose subagents "Snapshot Scribe" (paged
  snapshots out of Studio into `studio/snapshots/`, verifying each page's
  checksum) and "Tone Detective" (recovered the tile-tone RNG order from the
  place: one `NextInteger` per grid cell, stone rows-first, paving
  columns-first including cells under the lawn).
- Full shell (2026-10-27): a general-purpose "Snapshot Scribe" subagent paged
  `studio/snapshots/building.txt` (2,715 lines) out of Studio, read-only.
- Main-floor fit-out (2026-10-28): BA1 used subagents for the surveys, the
  plan draft, each zone's constructors, the place writes (one writer at a
  time), the gate runs, the walk test and the captures; Sonnet subagents for
  the mechanical work (traces, checksums, snapshot re-derivations, the
  clearances run). Who did what is in SESSION-LOG §17.
- Lower-floor fit-out (2026-10-28): BA2 used a writer subagent (Kit and Build
  code, unparented tests), Sonnet push-and-build agents, gates agents
  (clearances, pathfinding, walk tests, captures), a tint-test agent (Play
  only) and survey agents. Who did what is in SESSION-LOG §18.
- Context (2026-10-28, phase 5a): BA1 used an implementer subagent for the
  signature-tower code (unparented builds and elevations) and a Sonnet
  subagent to export `studio/snapshots/context.txt`, each reviewed by BA1.
  Who did what is in SESSION-LOG §19.
- ECLIPSE detail (2026-10-28 to 2026-10-29, phase 5c1): BA2, then b2, used a plan writer
  (`render_plan.py`), writers W1 (the rig), W2 (furniture and dressing) and W3 (waves and halo)
  for the Kit and Build code and its unparented tests, a tooling agent (the Rojo project and its
  offline proof), Play-check, test and capture agents (the laser log, the puck and wash tests;
  their tools in `docs/detail-notes/5c1-tools/`), and Sonnet agents for checksums, snapshots and
  mirror checks; each report reviewed by the builder. Briefs in `docs/detail-notes/5c1-briefs/`;
  who did what is in SESSION-LOG §21.
- HWA lower and UMBRA detail (2026-10-30, phase 5c2): b1 ran worktree agents in parallel, one per
  design step group (steps 1–2, 3–4, 5–6, 7–9, 10, 11, 12, 13), each on its own branch, and merged
  their branches into main; b1 ran the values check, the swap and the gates, with a Sonnet agent for
  the clearances run. DECISIONS "5c2: HWA lower and UMBRA detail".
