# Plan checks: `render_plan.py` and `context_plan.py`

Open before any layout or context change, and to reproduce the plan checks
in a review. The rules they enforce are in [rules.md](rules.md).

## `plans/render_plan.py`

The source of truth for plan coordinates. Pure Python 3, no dependencies. It
writes an SVG sheet and prints the checks.

```bash
cd plans
python3 render_plan.py sky-junction-c3.svg          # writes SVG, prints checks
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
  --disable-gpu --hide-scrollbars --force-device-scale-factor=1.5 \
  --window-size=2520,1860 --screenshot=$PWD/sky-junction-c3.png \
  file://$PWD/sky-junction-c3.svg                    # rasterise to 3780 x 2790 PNG
```

Chrome prints harmless `task_policy_set` / allocator warnings. matplotlib is
not installed on this machine; the SVG + headless-Chrome route is used
instead. To inspect a detail: `sips -c H W --cropOffset Y X in.png --out crop.png`.
The sheet (`plans/sky-junction-c3.png` / `.svg`) is regenerated, never
hand-edited. Then regenerate `Plan` ([build.md](build.md)).

The user checks circulation closely: never show a plan that hasn't passed the
checks and been inspected in a crop.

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
    inside), plus a fixed list of key walkway widths; also the column drink
    rings (min 6) and the corona clearance (min 2).
  - `walk_report()`: flood-fills each floor over a `WALK_STEP` (0.5) point
    grid from the arrival point (`ARRIVAL_MAIN`: the lobby spawn;
    `ARRIVAL_LOWER`: the stair foot), keeping points whose exact Euclidean
    distance to every obstacle (plate edge, columns, cruciform, all
    footprints but rooms and raised floors) is at least half the width, and
    lists every unreachable target. A target is reached when a grid point
    around it is. `table()` registers each seated side as its own target.
- A clean run prints, in this order, 0 below minimum and 0 unreachable on
  every line (the current counts are in [`docs/STATE.md`](../STATE.md)):
  ```
  column clearance (min 6): <n> pairs checked, 0 below minimum
  ...ok lines for each walkway...
  column drink rings (min 6): <n> pairs checked, 0 below minimum
  corona clearance (min 2): <n> rig points checked, 0 below minimum
  walkability main: <n> targets from (68.0, 138), 0 unreachable
  walkability lower: <n> targets from (82.0, 100.0), 0 unreachable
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

## `studio/context/context_plan.py`

The source of truth for every context value. It reads the building's values
from `studio/build/Plan.luau`. Pure Python 3:

```bash
cd studio/context
python3 context_plan.py                       # prints the checks only
python3 context_plan.py OUT.svg ContextPlan.luau   # also the sketch and the export
```

Each `.svg` argument gets the top-down sketch (rasterise it with the
headless-Chrome line above), each `.luau` argument the `ContextPlan` export.
It prints the scale, ground z and sun bearing; per tower its gap to the
plate, the sun corridor (clear, with its margin, or behind the plate),
bearing, tier and how far the design reaches past its slot; per taxi route
its length, lap time and distance to the plate and to the nearest tower; the
part estimate from each design's `target`; then `checks PASS` or `FAIL`, and
it exits non-zero on a fail. The checks use `extents(t)`, every design's real
plan reach, so a new design adds its case there. Change values here, run it,
keep the checks passing, re-export `ContextPlan.luau` and merge it into main
(Rojo syncs it). Expected output ends:

```
north        1336     24       320          98  ok
east         1935     43       301          75  ok
south (bel   1524     30       330          76  ok
...
checks PASS
```

## `district_plan.py` and `skygarden_plan.py` (phase 5o)

The sources of truth for the ground district and the Sky Garden (README §23,
§24), in `studio/context/`. Each prints its checks and exits non-zero on a
fail; each `.luau` argument gets its export (generated, never hand-edited:
re-export after any change, and the export must equal the file byte for
byte). Both read `context_plan.py` and `studio/build/Plan.luau`, so re-run
all three after a change to either. `district_plan.py` also reads the Seoul
site's district values (`seoul_plan.py`'s `district_interface`, from
`seoul_site.py`: README §33), so re-export it after a change there too. Its
ground is 9 plate tiles, 18 plates once the pit, the moon pool and the
stadium are cut out.

```bash
cd studio/context
python3 context_plan.py OUT.svg ContextPlan.luau            # the towers, FALL_Z (5o block)
python3 district_plan.py OUT.svg DistrictPlan.luau          # checks 1-7, E to I; about 20 s
python3 district_plan.py --car-samples                      # samples for tests/carmodel.luau
python3 skygarden_plan.py OUT.svg SkyGardenPlan.luau        # needs numpy (the walkability grid)
```

To prove an export unchanged, write it to a temp file and `cmp` it with the
repo's. The offline tests that read these exports are in
[gates.md](gates.md), "5o offline harnesses".

## `studio/context/render_elevations.py`

Draws offline elevations of the signature towers from Snapshot lines
(unparented parts don't render in Studio): for each design, the view from the
plate centre toward the tower (orthographic, z-buffered) with a small plan,
and one lineup sheet at one scale, rasterised with headless Chrome:

```bash
python3 render_elevations.py [--suffix=-v2] [--only NW,E] PARTS.txt OUT_DIR
python3 render_elevations.py --log [--suffix ...] [--only ...] TAG OUT_DIR
```

`PARTS.txt` holds one `<tower>|<Snapshot line>` per line; with `--log` the
rows come from the newest Studio log. Its docstring has the Luau that prints
them.

**Export its rows through the Studio log.** Returning thousands of lines
through `execute_luau` is slow; print them instead, tagged and numbered
(`TAG|<tower>|<n>|<line>|END`), with a `task.wait()` every 250 prints so
Studio stays responsive (the Luau is in the script's docstring). `--log`
reads them from the newest `~/Library/Logs/Roblox/*Studio*.log` in order of
`n`; a gap or a conflicting repeat is an error. Snapshot gates never export
lines: they use `rows` and `diff` ([gates.md](gates.md)).
