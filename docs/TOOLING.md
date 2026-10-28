# Tooling

## Roblox Studio (MCP)

- Studio is reached through the `Roblox_Studio` MCP server. Its tools are
  deferred in Claude Code: load them with ToolSearch first, e.g.
  `select:mcp__Roblox_Studio__list_roblox_studios,mcp__Roblox_Studio__execute_luau`.
- **Always call `list_roblox_studios` first.** Instance ids change between
  sessions; pick the instance named `Glorious K-BBQ (placeId: 104997607967276)`.
  On 2026-10-27 the id was `6673a8ae-dc4f-4297-b573-5e58814d8c38`.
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

## Build kit: plan data and palette in the place

- `ServerStorage.KBBQBuild.Plan` (ModuleScript) is generated:
  ```bash
  cd plans && python3 export_luau.py ../studio/build/Plan.luau
  ```
  It exports every numeric UPPER_CASE constant of `render_plan.py`. Push the
  file into the place (e.g. `multi_edit` on the module) and compare checksums
  with the recipe above.
- `ServerStorage.KBBQBuild.Kit` mirrors `studio/build/Kit.luau`: `Kit.world`
  (plan → world), `Kit.yaw`, `Kit.SLICE`, `Kit.Palette`, `Kit.LightColor*`,
  `Kit.Detail`, `Kit.box/boxAt/cylinder/light`, `Kit.folder`, `Kit.chunk`
  (build outside the DataModel, `flush()` parents it and yields).
- Use in `execute_luau`: `local Kit = require(game.ServerStorage.KBBQBuild.Kit)`.
  Require the module in place. A `:Clone()` has no parent, so its
  `require(script.Parent.Plan)` fails.
- Observed 2026-10-27:
  - `BasePart:SubtractAsync` works under the restricted capability, even on
    parts not yet in the DataModel. A union keeps the first part's CFrame;
    set `UsePartColor` and colour it by hand.
  - `screen_capture` with a camera position also works during Play mode.
  - `character_navigation` sits the avatar in any Seat its path brushes.
  - Roblox's sun: the dusk azimuth moves toward +Z as GeographicLatitude
    rises above ~23.4 (sweep in SESSION-LOG §13).
  - Neon at palette values like 205,175,140 reads as bright neon stripes;
    keep it near 128,106,82.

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
  - `walk_report()`: rasterises each floor at 1 stud (plate edge, columns,
    cruciform, all non-room footprints), computes a chamfer distance
    transform, flood-fills from the arrival point (main: in front of the
    lift-lobby door; lower: the stair foot) for each required width, and
    lists every unreachable target.
- Expected output when everything is fine:
  ```
  column clearance (min 6): 792 pairs checked, 0 below minimum
  ...ok lines for each walkway...
  walkability main: 54 targets from (68.0, 108), 0 unreachable
  walkability lower: 31 targets from (82.0, 100.0), 0 unreachable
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

## Agents used this session

- A general-purpose subagent on the **Fable** model reviewed the plan sheet
  (see `docs/reviews/`). Its scratch files (crops and a measuring script) were
  in the session scratchpad and are not preserved; the report is.
