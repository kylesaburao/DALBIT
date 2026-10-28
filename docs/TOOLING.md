# Tooling

## Roblox Studio (MCP)

- Studio is reached through the `Roblox_Studio` MCP server. Its tools are
  deferred in Claude Code: load them with ToolSearch first, e.g.
  `select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__execute_luau`.
- **Always call `list_roblox_studios` first.** Instance ids change between
  sessions; pick the instance by placeId `104997607967276` (it lists as
  `DALBIT (placeId: 104997607967276)`).
- `get_studio_state` shows Edit/Play mode. All work so far was in Edit mode.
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
  `--[==[ … ]==]` comment block. Keep `studio/Workspace.README.lua` identical
  to it. To verify they match, compare length + a rolling checksum:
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

Every module is mirrored byte-for-byte in `studio/build/` (compare with the
checksum recipe above).

| Module | Mirror | What it holds |
|---|---|---|
| `Plan` | `Plan.luau` | Generated from `render_plan.py` (below). Layout: positions, footprints, heights, door sizes, wall thicknesses, fin angle, spawns, rails, and the walkability `TARGETS` (`{level, name, points, width}`) and `ARRIVAL_MAIN` / `ARRIVAL_LOWER`. |
| `Kit` | `Kit.luau` | `Kit.world/yaw` (plan → world), `Kit.SLICE`, `Kit.Palette`, `Kit.Finish` (which palette entry a piece uses), `Kit.LightColor*`, `Kit.Detail` (every finish dimension, light value, seed; one entry each), helpers `box/boxAt/cylinder/subtract/light/folder/chunk/bands/tone/finish`. |
| `Snapshot` | `Snapshot.luau` | `take(root)`, `lines(root)`, `sum(s)` (below). |
| `Build` | `Build.luau` | `Build.building(root)`: the full shell, one folder per system in `Build.SYSTEMS` (`Build.system(root, name)` builds one); `Build.slice(root)`: the vertical slice (regression gate). Children: `Structure`, `Facade`, `Surfaces`, `Raft`, `Furniture`, `Walls`, `Core`, `Stair` (ModuleScripts, mirrored in `Build/*.luau`) and `SeatResponse` (Script template, `Build/SeatResponse.server.luau`). |

- `Plan` is generated:
  ```bash
  cd plans && python3 export_luau.py ../studio/build/Plan.luau
  ```
  It exports every numeric UPPER_CASE constant of `render_plan.py`, then
  draws the sheet (`render_plan.build()`) to collect the walkability targets
  and writes them as `TARGETS`. Push it into the place (e.g. `multi_edit`, or
  set `Source` from `execute_luau` with the text in a long-bracket string)
  and compare checksums.
- **`require` caches modules for the whole Edit session.** After changing a
  module's `Source`, `require(game.ServerStorage.DalbitBuild.Kit)` still
  returns the old table. Require a fresh clone of the whole folder instead;
  inside the clone `script.Parent` still resolves:
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, Snapshot = require(c.Build), require(c.Snapshot)
  ```
- **Build the shell** (asks the user first): build into
  `Workspace.Dalbit.Building` one system per call from a fresh clone, taking
  `S.take(folder)` after each, and compare the whole folder with an
  unparented `Build.building` of the same clone:
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local f = Build.system(workspace.Dalbit.Building, "Stair")  -- after destroying the old system folder
  return S.take(workspace.Dalbit.Building):match("count[^\n]*")
  ```
- **Rebuild the slice** (asks the user first: it changes the place):
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local root = Instance.new("Folder"); root.Name = "VerticalSlice_Kit"; root.Parent = workspace.Dalbit
  Build.slice(root)
  return S.take(root):match("count[^\n]*")
  ```
  `Build.slice` also builds into an unparented Folder, which leaves the place
  unchanged: use that for experiments and diffs.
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

## Walkability gate in Play mode (phase 2)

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

## Snapshot: prove two builds are the same

`Snapshot.take(root)` writes one line per BasePart and per Light under root,
without names (so repeated names and hierarchy don't matter), sorted by the
full line text:

- part: `part <ClassName>[/<Shape>] <Material> rgb r,g,b t <Transparency>
  refl <Reflectance> anchored collide touch shadow pos x,y,z size x,y,z
  ori x,y,z`, plus `usePartColor` for a union. `/<Shape>` is added for a
  `Part` so a cylinder never matches a block.
- light: `light <ClassName> rgb r,g,b brightness range angle face shadows at
  <parent part position>`; `-` for a PointLight's angle and face.
- Numbers are `%.3f` (0.001); `-0.000` is written `0.000`. Colours are
  `floor(c * 255 + 0.5)`.
- The last line is `count <n> checksum <sum>`; sum is the rolling checksum
  above over every byte before that line (each body line ends in `\n`).

The field list is a superset of the kit-lock brief's (it adds Shape,
Reflectance, CanTouch, CastShadow and UsePartColor). It cannot see union
geometry (only the bounding box), names, hierarchy, scripts or the Lighting
service; check those separately (the kit-lock session compared a names +
class + PrimaryPart tree of both builds and the SeatResponse source).

```lua
local S = require(game.ServerStorage.DalbitBuild.Snapshot)
return S.take(workspace.Dalbit.VerticalSlice):match("count[^\n]*")
-- page out the text: table.concat(S.lines(root), "\n", i, j), ~100 lines per call
```
```bash
python3 -c "
b=open('studio/snapshots/vertical-slice.txt','rb').read()
i=b.rstrip(b'\n').rfind(b'\n')+1; s=0
for c in b[:i]: s=(s*31+c)%1000000007
print(len(b), b[:i].count(b'\n'), s, b[i:])"
```
- `studio/snapshots/building.txt`: `Workspace.Dalbit.Building`, the full shell
  (2,715 lines, checksum 770339054).
- `studio/snapshots/vertical-slice.txt`: the slice `Build.slice` must still
  reproduce (unparented; the `VerticalSlice` folder is no longer in the place).
- `studio/snapshots/vertical-slice-gate-a.txt`: the slice before kit lock's
  approved changes (the hand-built original; Gate A rebuilt it exactly).

### Tracing a snapshot diff to constants (kit-lock Gate B)

Build into unparented folders from a fresh clone, overriding constants on the
required `Plan` / `Kit` tables before each `Build.slice` call: all old values
(must equal the old reference), all new values, each group alone, and all
new values minus each group. A line removed or added in the full diff
depends on group g when it changes with g alone (removed lines) or disappears
when only g is reverted (added lines). Every changed line must depend on at
least one changed group.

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
  `CLEAR_AISLE = 6`, `CLEAR_COLUMN = 6`). Change geometry here, not in
  literals elsewhere.
- **Registries:**
  - `reg(level, name, x0, y0, x1, y1, kind)` records a footprint in `OBST`.
    `kind="item"` (furniture, default) is checked against columns and blocks
    walking; `kind="room"` is only checked against columns (a room may
    contain a column as a feature); `kind="solid"` (walls, glass, water,
    core, voids) blocks walking but is exempt from the column rule.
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
    distance to every obstacle (plate edge, columns, cruciform, all non-room
    footprints) is at least half the width, and lists every unreachable
    target. A target is reached when a grid point around it is. `table()`
    registers each seated side as its own target.
- Expected output when everything is fine:
  ```
  column clearance (min 6): 774 pairs checked, 0 below minimum
  ...ok lines for each walkway...
  walkability main: 90 targets from (68.0, 138), 0 unreachable
  walkability lower: 42 targets from (82.0, 100.0), 0 unreachable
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
