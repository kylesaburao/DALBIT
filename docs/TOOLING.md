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
| `Kit` | `Kit.luau` | `Kit.world/yaw` (plan → world), `Kit.SLICE`, `Kit.Palette`, `Kit.Finish` (which palette entry a piece uses), `Kit.LightColor*`, `Kit.Detail` (every finish dimension, light value, seed; one entry each, derived ones such as `VENT_BRASS` computed from others), helpers `box/boxAt/cylinder/segment/subtract/light/folder/chunk/bands/tone/finish`. `Kit.folder` asserts that an existing child of the name is a Folder. |
| `Snapshot` | `Snapshot.luau` | `take(root)`, `lines(root)`, `sum(s)` (below). |
| `Build` | `Build.luau` | `Build.building(root)`: systems → zones → props. The shell, one folder per system in `Build.SYSTEMS` (`Build.system(root, name)` builds one); the fit-out, one zone folder inside its system's folder per `{system, zone}` in `Build.ZONES` (`Build.zone(root, system, name)`); the props, a `Props` folder inside the zone's folder per entry in `Build.PROPS` (`Build.props(root, system, name)`). `Build.slice(root)`: the vertical slice (regression gate). Children: `Structure`, `Facade`, `Surfaces`, `Raft`, `Furniture`, `Walls`, `Core`, `Stair`, `Fitout` (fit-out constructors), `Props` (prop templates and table settings) (ModuleScripts, mirrored in `Build/*.luau`) and the Script templates `SeatResponse`, `DoorSwing` and `StripMotion` (`Build/*.server.luau`). |

- `Plan` is generated:
  ```bash
  cd plans && python3 export_luau.py ../studio/build/Plan.luau
  ```
  It exports every numeric UPPER_CASE constant of `render_plan.py`, then
  draws the sheet (`render_plan.build()`) to collect the walkability targets
  and writes them as `TARGETS` (284 constants and 179 targets). Push it into the place (e.g. `multi_edit`, or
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
- **Build the fit-out in place** (asks the user first). Build a sibling
  folder, not inside the live Building, then swap:
  1. Push the changed modules and compare every checksum with its mirror.
  2. From a fresh clone, build `Workspace.Dalbit.Building_Kit` with
     `Build.system` for every entry of `Build.SYSTEMS`, then `Build.zone` for
     every `Build.ZONES` entry, then `Build.props` for every `Build.PROPS`
     entry, taking `S.take` of the new folder (or of the zone folder) after
     each step and comparing it with the same step built unparented. Stop at
     the first mismatch, unanchored part, or change outside
     `Workspace.Dalbit`.
  3. Before any gate, move the old `Building` to ServerStorage (phase 4:
     `ServerStorage.Building_PreLower`, then `Building_Phase4v1` for the
     first lower-floor build) and rename `Building_Kit` to `Building`. Two Buildings in Workspace overlap part for part, which
     doubles colliders, Seats and SpawnLocations and contaminates
     pathfinding, walk tests and captures.
  4. Run the gates on the live `Building`; delete the backup only after the
     director's review and the user's approval.
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, S = require(c.Build), require(c.Snapshot)
  local f = Build.zone(workspace.Dalbit.Building_Kit, "Main", "Kitchen")
  return S.take(f):match("count[^\n]*")
  ```
  To rebuild one zone later, destroy its folder (props included) and run
  `Build.zone` and, where it has props, `Build.props`.
- **Pushing a module by line patch** (phase 4; HttpService is disabled in
  the place, so a module can't be fetched from a local server, and a whole
  module is too long for one `execute_luau` call). From the place, return one
  short hash per line of the module's `Source` (`h = (h * 31 + byte) % 65521`
  per line, as 4 hex digits) and save them locally. Diff them against the
  same hashes of the mirror with Python's `difflib.SequenceMatcher`, then
  generate one Luau script that rebuilds the new Source from the old lines:
  `C(a, b)` copies old lines a..b, `T([==[ … ]==])` inserts new text (assert
  the text holds no `]==]`). The script computes the rolling checksum of
  the result and sets `Source` only when its length and checksum equal the
  mirror's, then returns both. Re-check every module against its mirror
  afterwards.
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

## Captures

Verification views are kept per phase, each camera position (world camera →
look-at) recorded in SESSION-LOG: `docs/slice-captures/`,
`docs/kit-lock-captures/`, `docs/shell-captures/`,
`docs/fitout-main-captures/` (phase 3; plan crops in its `plan/` folder),
`docs/fitout-lower-captures/` (phase 4; plan crops and the §4 proposals in
`plan/`, the facade tint test in `tint/`). Camera positions are given in plan
coordinates (x, y, z) and passed as world (x, z, −y).
`screen_capture` returns a 1830 × 1080 JPEG; hide the avatar
(`Transparency` 1, Play only) or park it out of frame.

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
- `studio/snapshots/building.txt`: the building after the main-floor fit-out
  (5,552 lines, checksum 164796100). After the director's review of phase 4
  it takes the lower-floor fit-out's baseline (7,613 lines, checksum
  600961001).
- `studio/snapshots/vertical-slice.txt`: the slice `Build.slice` must still
  reproduce (unparented; the `VerticalSlice` folder is no longer in the place):
  489 lines, checksum 546628619.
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
  column clearance (min 6): 1242 pairs checked, 0 below minimum
  ...ok lines for each walkway...
  walkability main: 102 targets from (68.0, 138), 0 unreachable
  walkability lower: 77 targets from (82.0, 100.0), 0 unreachable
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
