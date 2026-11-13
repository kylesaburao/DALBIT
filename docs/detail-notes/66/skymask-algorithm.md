# The sky mask: the most efficient build, with no stall

The accepted design (brief 66 21.24, 2026-11-13, for dir1). It is built on `sky-rain-turn`, and TestPlace2's
round 1 and round 2 measured it (`docs/builders/sky-rain.md`). Every time below is the design's estimate with its sum
shown; the measured times are in that file.

## In plain words

- **The user's plane idea is the right one, and it is the fastest.** Instead of dropping 5.5 million test rays, the
  build looks at each part once and marks the ground squares under it with the part's top height, keeping the highest.
  It works from the top of the world downward, one 128-stud square of the map at a time, and stops in each square as
  soon as everything in it is already covered from above. Furniture under a roof is never looked at.
- **The user's suspicion was right, in two separate ways.** The freeze was one unbroken pass over every part
  (`Snapshot.take` inside the fingerprint) that never let Studio draw. The slowness is the opposite fault: by my sum
  (derived from the code, not measured), 37 to 47 seconds of today's build is not work at all, but the build pausing
  for a screen frame 2,000 or more times (once per map square, once per 1,000 parts), and the fingerprint and the
  glass each pass over every part again. The rays themselves are 8 to 30 seconds.
- **Expected time:** a full build in about 5 to 15 seconds, against about a minute. After a normal swap only the
  changed squares rebuild: about 1 to 4 seconds. Asking "is the mask out of date?" costs nothing measurable.
- **It cannot freeze Studio.** The work runs in slices of about 10 thousandths of a second, then lets Studio draw a
  frame. The slice is timed by the clock, not by counting parts, so one heavy area can't make a long slice. It can be
  cancelled, and each MCP call returns at once with a progress line.
- **Real rays stay only where they are needed:** meshes and unions, whose true shape Luau cannot read. They are cast
  only over those parts' own footprints.
- **Fingerprints:** Seoul's own build stamps are per section, and the other roots have none, so the no-walk
  staleness check reads a swap stamp that each swap writes on its root (section 5). The stamp is built
  (`studio/build/SwapStamp.luau`; the swap code's writes are on `sky-rain-stamp`, riding turn B).

## The data and the readers

The grid, `SkyMaskLive` and the rain's lookups stay as they are: a u16 height code per 2-stud cell, 64 by 64 cells a
tile, canonical strings, every tile read through `SkyMaskGrid.decodeTile`. The world is about 4,980 by 4,390 studs, so
2,490 by 2,195 cells (5.47 million) in 39 by 35 tiles (1,365). What changes is how a tile's 4,096 heights are found,
and one more tile kind for size. `SkyMaskGrid` owns the encoding (its header holds the bytes):

- **Encoding a filled tile.** `SkyMaskGrid.encodeCodes(h, codes)` encodes a tile from a filled u16 code buffer, so the
  build does not call a `heightAt` closure 5.47 million times. `buildTile(h, tx, tz, heightAt)` stays for the tests
  and the ray filler, and gives the same canonical string for the same codes.
- **The tile kinds.** Kind 0, uniform, when every cell shares a code. Kind 1, runs: each row is the repeat marker or
  (count, code) runs. Kind 2, delta: kind 1's rows, except that a row below the first may store its difference from
  the row above as (count, delta) runs, flagged on its first count (`DELTA_FLAG`). A row is a delta row exactly when
  that takes fewer pairs, and a tile is the delta kind exactly when its base64 is shorter than the runs kind's; every
  other tile keeps its runs string. The delta kind serves a Tile up to `DELTA_TILE_MAX`; a larger Tile is stored as
  runs.
- **The encoder's version.** `SkyMaskGrid.Encoding` changes whenever `encodeCodes` may write another string for the
  same codes. The build's settings line carries it (section 4), so a mask stored under another encoder reads stale and
  builds whole.
- **Size.** The budget is about 1 MB (brief 66 21.31), met by encoding first: the delta kind. 4-stud cells are only the
  fallback, the user's call if only they meet it. `SkyMaskGrid.sizes` and `tileSizes` give a tile's base64 length with
  the runs kind only and with the delta kind allowed, and the build's stats line reports `tiles plain <bytes> delta
  <bytes>` over the tiles it rebuilt (the whole world's on a full build).

## 1. Top-down rasterisation (the plane)

### The rule every method must share

A part blocks rain when it is a BasePart, Anchored, CanQuery, Transparency below 1 and not under a mover (the
constructor's `MOVERS`, the players' characters). Glass blocks. This is today's ray filter, written once as a
predicate that both the raster and the ray filler call. A raycast also skips parts whose collision group does not
collide with Default; the build should count parts not in the Default group and warn, so the two methods cannot
differ silently.

**The raster must see everything the rays see.** The rays hit the whole Workspace less the movers, not only the five
roots. So the walk covers every child of Workspace except the movers and Terrain, the skyline included. A root's
`skip` list (Skyline, Taxis) only keeps those parts out of the grid's extent and the glass, as today; a skyline part
whose box reaches a tile is painted like any other. Blocking parts found outside the five roots are painted, counted
and warned about, because no swap stamp covers them (section 5).

**Sample at the cell centre, exactly as the ray does.** A cell's height is the top of the highest blocking part on
the vertical line through the cell's centre. Not "any part touching the cell": that would make the raster wetter or
drier than the rays and no byte-for-byte test could exist. A centre that lies exactly on a part's edge counts as
covered (dry). This happens often (centres sit on odd studs, and many parts end on whole studs), so the tests treat
cells within 0.001 studs of an edge as allowed to differ from a ray (section 9).

### Per tile, from the top down

For one tile (128 by 128 studs), with a work buffer of 4,096 f32 heights reused for every tile:

1. Take the tile's blocking parts, grouped in 16-stud height bands by the top of each part's world box (the grouping
   is a counting sort made during the one walk, section 6; no `table.sort`).
2. Start at the highest band. For each part in the band, mark the cells whose centres it covers with its top height
   there, keeping the larger value.
3. After a band, any cell whose height is at or above the band's floor is final: nothing lower can beat it. The tile
   keeps the lowest height of each 8 by 8 block of cells (64 values). A part whose box top is at or below the lowest
   value of the blocks it overlaps is skipped with one comparison. When every block is final the tile stops, and
   every lower band is never read.
4. Then the mesh and union pass (below), then encode.

This is the user's descending plane. It is also what makes the raster reliably cheaper than rays: without it, a
tower's 100 floors would each be painted over the same cells.

### Shapes

| Shape | Treatment | Exact? |
|---|---|---|
| Block with one local axis vertical (yaw-only turns: the Building at -30.928 degrees, almost every wall, slab and prop) | The footprint is a turned rectangle and the top is flat. Per cell row, the covered run of cells is found in closed form from the rectangle's two pairs of edges; the run is filled with one height. No per-cell test | Exact |
| Block, any rotation | Per cell centre in the part's world box (clipped to the tile): the vertical line against the box's three slab pairs, in the part's own frame (the same sum a ray does). The line's terms change by a constant per cell along a row, so it is three adds, three interval clips and one compare per cell. Top = entry point of the line | Exact |
| Wedge, CornerWedge | Convex: the same vertical-line test against its face planes (5 for a wedge). Top = the lowest of its upward-facing planes inside the footprint | Exact |
| Ball | Top = centre Y + sqrt(r^2 - d^2) where d is the centre's horizontal distance, inside the circle | Exact |
| Cylinder | Axis vertical: a disc with a flat top. Otherwise the vertical line against the finite cylinder (one quadratic and the two caps) | Exact |
| MeshPart, UnionOperation, anything else | Real rays (below). Their world box is never used as their shape: a box would call the open middle of a ring or an arch dry | Exact (by rays) |

Roblox's own conventions (which way a wedge slopes, a cylinder's axis and which size is its diameter, a ball in a
non-cubic size) are taken from a ray fixture in the test place, never from memory: section 9's first Studio test
builds one of each at several rotations and the raster must match the rays on it before anything else runs.

### Where real rays are still needed

- **Meshes and unions.** After a tile's primitives are done, the cells under each mesh or union part's world box
  whose current height is below the box's top get one ray each (one per cell, from the highest such box over it,
  not one per part), starting 1 stud above that box's top and ending at the cell's current height (a short ray,
  never from the sky; the 1 stud is because a ray that starts on a surface can miss it). The RaycastParams use an **Include** list holding only the blocking meshes and
  unions, so no hit is ever on an invisible part: the recast loop, `RECAST` and `MAX_CASTS` are not needed. The
  result is max-merged. Cost is proportional to those parts' footprints only. Their count is unmeasured; the walk
  reports it per root on its first run.
- **The oracle.** The existing ray `caster` stays as the brute-force answer for the tests and as a second filler.
- Reading mesh triangles (EditableMesh) is not recommended: it does not cover unions, it yields per asset, and the
  ray is exact by definition.

### The tile driver takes either filler

`fill(tile, heights)` is one of two functions: the raster (with its mesh rays) or the plain per-cell rays. The
driver, the encoding, the dirty tracking, the yielding and the glass pass are the same for both. If the benchmark in
the test place shows rays winning somewhere, nothing else changes.

## 2. Cost against rays

All per-operation times are assumptions for interpreted Luau until measured: a property read 0.2 to 0.5 µs, a
buffer cell write with its compare 0.05 to 0.1 µs, a ray 1.5 to 5.5 µs (measured by sky-rain).

**Today, where the minute goes (my sum from the constructor's code, not a measurement):**

| Step | Work | Waiting for frames at 60 Hz |
|---|---|---|
| Rays: 5.47 M at 1.5 to 5.5 µs, plus about 0.3 µs a cell of closure and encode | 10 to 32 s | 1,365 waits (one per tile, uniform tiles too): 23 s |
| Fingerprint: 414,000 parts, each a 16-number formatted line and an FNV pass, about 20 µs | 8 s | 414 waits: 7 s |
| Glass walk: every instance under the roots, a wait per 1,000 | 1 to 2 s | 400 to 1,000 waits: 7 to 17 s |
| **Total: 56 to 89 s, derived not measured** (sky-rain's figure is "about a minute") | 19 to 42 s | **37 to 47 s** |

**The raster:**

- The walk: 414,000 parts, about 8 property reads and a box sum each: 1 to 2.5 s. This one walk replaces today's
  three (fingerprint, rays' setup, glass).
- Cells painted. The world has 5.47 M cells. The average number of parts stacked over a cell (depth) is unknown; a
  city of towers with floors and fittings suggests 10 to 20, so a raster with no early stop would paint 55 to 110 M
  cells: 3 to 11 s, no better than rays. With the plane and the 8 by 8 block test, a cell is painted about 1.5 to 3
  times: 8 to 16 M cells, 0.5 to 1.6 s. Skipped parts cost one compare each (414,000 by about 0.1 µs: 0.05 s).
- Mesh and union rays: unknown count. At 5,000 such parts of 100 cells each, 0.5 M short rays: 0.8 to 2.8 s.
- Encoding 1,365 tiles (runs and base64 over 5.47 M codes; uniform tiles are 3 bytes): 0.5 to 1 s.
- Glass faces (section 8): 0.1 to 0.3 s.

Sum: **2.9 to 8.2 s of work.** With the slices of section 6 the wall time is about 1.7 times that at the 10 ms
budget round 1 measured (10 ms of work in each 16.7 ms frame): about 5 to 14 s; the budget is now 50 ms (section 6). Rays with only the waiting fixed and the fingerprint walk dropped would be about 13 to 45 s.

## 3. Coarse to fine

- **The 16-stud first pass in today's plan should go.** Sampling coarsely and refining where neighbours differ can
  miss anything narrower than 16 studs that falls between samples (a canopy, a footbridge, a 4-stud beam). The raster
  has no such hole, because its cost follows the parts, not the samples: empty sky costs nothing and a flat roof costs
  one run per row.
- **The levels that do the work:** the tile (128 studs: the unit of work, of dirtiness and of encoding; a tile no
  part reaches is written as uniform "open" with no cell touched); the 8 by 8 block (16 studs: the early-stop test);
  the cell (2 studs).
- **The cell stays 2 studs.** A 1-stud cell would quadruple the painted cells (about 2 to 5 s more) and the data;
  not recommended unless the user finds 2 studs coarse at a roof edge. The format already stores flat areas as runs,
  so there is nothing to gain from a variable cell in storage.

## 4. Incremental rebuilds

- **Per-tile sums.** While the walk reads a part, it adds a 32-bit hash of the part's ray-relevant numbers (the 12
  CFrame components, the size, the shape class, Transparency below 1, Anchored, CanQuery, under-a-mover) to the sum of
  every tile its box touches. The hash is over the numbers' bits (written to a scratch buffer and mixed with `bit32`),
  not a formatted string: about 0.5 µs a part, against about 20 µs today. Sums are kept per root and per tile
  (addition mod 2^32, so order never matters) in a small module in the mask folder (`Sums`: about 1,365 u32 per root,
  sparse).
- **A rebuild** walks, compares the new sums with the stored ones, and rasterises only the tiles that differ. An
  unchanged tile keeps its stored string. The expected diff of a turn is that list of tiles, as the plan's item 4
  wants. A changed settings line (`SkyMaskPlan.settingsLine`: `Cell`, `Tile`, `Quantum`, the rule version
  `SkyMaskPlan.Rule`, the encoder's version `SkyMaskGrid.Encoding`, the wet glass's reach and the wind's world
  direction) or grid line (origin, tiles, base) dirties everything.
- **Walking only what changed.** With the swap stamps of section 5, the build knows which roots changed. It walks
  only those (the Building is 56,000 parts: about 0.2 s), finds their dirty tiles, and fetches every part over each
  dirty tile with `workspace:GetPartBoundsInBox` (a tall box over the tile, movers excluded). That call's speed in
  Edit and its behaviour over 100,000 parts are **unmeasured**; if it disappoints, the fallback is the full walk
  (1 to 2.5 s), which is still fast.
- **Glass** depends on neighbours: a tile's glass faces are recomputed when the tile or any of its 8 neighbours
  changed height. A face reads the mask from 1 stud outside itself out to `Kit.Atmosphere.Rain.Drop.reach` further
  (section 8), and Kit keeps that within one tile less the 1 stud, so the 8 neighbours hold every cell it reads.
- Expected: a typical turn (one root swapped, some tens of tiles) in 1 to 4 s wall.

## 5. Staleness without a part walk

**What exists today, per root:**

| Root | In-place stamp | Repo record |
|---|---|---|
| `Workspace.DalbitSeoul` | **Yes:** `BuildVersion` and six `BuildVersion_<Section>` attributes on the root (Site, Stadium, Production, Towers, Below, Roof), each the `SeoulPlan.Root.version` the section last matched; written by `SeoulBuild` and moved on by `SeoulGraft.stamp` (`studio/context/SeoulNames.luau` `Attr.SectionVersion`). Six sections, not elements, and a plan version, not a hash of what is live | None under `studio/snapshots/` |
| `Workspace.Dalbit.Building` | None | `studio/snapshots/building.sums` (55 rows, 55,964 lines) |
| `Workspace.Dalbit` GroundHall | None | `groundhall.sums` (431) |
| `DalbitContext` (Skyline, OwnTower, SkyGarden, Taxis) | None | `context.sums` (15 rows, 38,757) |
| The district | None (its plans carry no version field) | None |

Other fingerprints exist but none is a stamp in the place. `SeoulFingerprint` compares a live section with a kit
by walking both. `HallGearLayout.fingerprint` is a pure checksum of a layout. The Rust element fingerprints are the
names of entries in `cache/` (2,735 under `cache/towers`), gitignored and deletable, so they say nothing about what
is live. The seoul binary's `--element` and `--diff` are not built yet (`tools/rs/seoul/src/main.rs`: "package
P19's"), and the `SeoulPlan*` modules carry one hash of the whole plan (`Root.version`), none per element. **So: no,
a walk-free staleness check cannot be assembled from what exists. Only Seoul has stamps, per section.**

**Built** (`studio/build/SwapStamp.luau`; the swap code's writes are on `sky-rain-stamp` and ride turn B; it
touches the swap code, not sky-rain's files):

- **A swap stamp per root.** Built output enters the Workspace by: `Build5o.swap` (context, district, garden: the
  old model goes to ServerStorage as a backup and a new model takes its place), `SeoulBuild.swap` for a whole Seoul
  root, `SeoulGraft` for Seoul chunks (the root stays), and the Building's group swaps in `docs/ops/build.md` "Build
  the fit-out and swap" (the root stays). I read `Build5o.swap`; the others from their headers and build.md. The code
  that owns each of those moments writes a **new unique token** (not a counter) to one attribute on the root it
  changed, as its last step (one name from a constant table, for example `SwapStamp`). A counter would fail: a
  whole-root swap makes a new model with no count to add to, so a later build could repeat an old number and read as
  fresh. A unique token cannot repeat, and a root with no stamp reads as stale. The mask never writes to another root.
- **The mask's header** stores the hash of the lines `<root> <stamp>` plus the Building's frame line and the grid
  settings, in the existing `Fingerprint` string. The stale check reads five or six attributes and compares: O(1), no
  yield needed, no thread.
- **What it cannot see, said plainly:** a hand edit in Studio that goes through no swap, a write that forgets the
  stamp, and blocking parts outside the five roots. Two guards:
  - a **deep check**, the walk of section 4 with no raster (1 to 2.5 s, yielding), which names the stale tiles. It
    runs with the snapshot gates each turn, where a full walk is already accepted;
  - the turn recipe already rebuilds the mask after every swap.
- The Snapshot sums are the wrong fingerprint for this in both directions: a Snapshot line carries colour, material,
  reflectance and CanCollide (a recolour would read as stale) and lacks CanQuery (a real change would not). It is
  also what stalled: `Snapshot.take` is one unbroken walk and sort.

## 6. Yielding and no-stall execution

**One rule: the clock decides.** A single helper (`slice()`) is called at every natural step. It reads `os.clock()`;
when the time since the slice began passes the budget, it writes progress, checks for cancel and calls `task.wait()`.

- **Budget: 50 ms** (one named value, `SkyMaskPlan.Budget`; the user, brief 66 21.43). Round 1 measured a 10 ms
  budget keeping Studio at 60 Hz with a wall time about 1.7 times the work; a larger budget trades smoothness for
  time (15 ms: about 1.3 times, a little under 40 frames a second).
- **Where it is called:** after every part in the raster (a part clipped to a tile is at most 4,096 cells, about
  0.4 ms), after every row of a ray-filled footprint, after every 64 instances in the walk (the 64 only spaces the
  clock reads; the clock still decides), after every tile's encode and every module written.
- **Nothing atomic is long.** The walk uses a `GetChildren` stack (`SkyMaskWalk.world`), never `GetDescendants` on a
  root, which is one uninterruptible engine call over hundreds of thousands of instances. No `table.sort` over the
  world (the height bands are a counting sort). No `Snapshot.take`. The longest single step is a `GetChildren` on the
  widest folder or one module's `Source` (capped at 100,000 characters): a few ms.
- **Guarantee, and its proof:** the longest slice is the budget plus one atomic step. The build records
  `maxSliceMs` and the yield count in its stats line, and a test fails above twice the budget (section 9).
- **The measured slice stands** (brief 66 21.31). TestPlace2's round 2 measured a `maxSliceMs` of 25.7 in the walk
  against the 10 ms budget then in force. The excess is one engine heap event of about 16 ms in a 0.8 to 1.3 GB heap, landing inside
  a single `GetChildren` or property read. The user, 2026-11-13: "please dont overengineer the slice time, it's
  fine". No further slice work.
- **A throttled Studio.** When Studio is in the background, a `task.wait()` can take far longer than a frame. The
  helper measures each wait; when waits run past 50 ms it raises the budget, up to `BudgetMax`, so the count of waits falls
  (600 waits at 10 Hz would otherwise add a minute). `BudgetMax` equals the budget (50 ms), so there is no rise
  left. It drops back when frames are fast again.
- **Each MCP call returns fast.** The existing mechanism is the right one and is kept: `Build5o.spawn(kind, folder)`
  starts the job in `task.spawn` and returns, the job lives in `_G.Build5oJobs`, `Build5o.status(kind)` reports it,
  and the job's progress line lives in its `_G.Build5oJobs` record, never an attribute on the job's folder (that folder
  becomes the live root at swap). The progress text gains the phase,
  tiles done of total, and the clock time of the last slice, so a reader can tell "running" from "dead". (`mjob` and
  `mwait` are for repo checks on the machine, not Studio jobs; the Studio poll stays `Build5o.status`.)
- **Cancellation.** `Build5o.cancel(kind)` (a small addition in the jobs' owner, usable by every kind) sets
  `job.cancel`. `slice()` reads it at each yield and raises "cancelled", which `spawn`'s `pcall` already catches. The
  build writes only into its own unparented folder and locals, so a cancelled build leaves the live mask and the
  Workspace untouched. Each `spawn` also gives the job a generation number; an older thread that wakes and sees a
  newer generation stops itself, so a retry after an MCP timeout can never leave two builds running.
- **Memory: buffers, not tables.**
  - per part: one record in `SkyMaskDriver`'s store: its kind, glass flag, root number and salt, its CFrame's 12
    components and its size as f32 (Roblox holds them as f32, so nothing is lost), and its tile range. The Instance is
    kept only for a mesh, union or other Ray part (the rays' Include list);
  - the store grows a page at a time (`SkyMaskDriver`'s fixed count of records a page), never by copying what it
    holds: a doubling buffer near the world's part count would make 40 MB and copy 20 MB in one engine call;
  - the tile grouping: u32 buffers of each tile's running end and its record numbers (`SkyMaskDriver.index`, a
    counting sort); the height bands (`SkyMaskRaster.Band`) are grouped within each tile's paint
    (`SkyMaskRaster.paintTile`);
  - the tile's work buffers, made once a build and reused for every tile (`SkyMaskRaster.new`): the heights and ray
    tops as f64, the u16 codes `encodeCodes` reads and the 8 by 8 blocks' minimums;
  - no world-sized height buffer is needed: finished tiles are their encoded strings (about 1 MB in all, the size
    budget above).
  The peak is the store's pages, released when the job ends.
- **What the store holds.** A full build records every part the walk finds. A rebuild walks only the roots whose swap
  stamp moved and the parts under no root (section 4); the parts of the roots it leaves unwalked, over the dirty tiles
  and their 8 neighbours, are fetched into the same store with no sums (`SkyMaskDriver.reach`), by `SkyMaskWalk.Fetch`:
  - **Box** (the default): per region tile, `workspace:GetPartBoundsInBox` over the tile widened by one Cell, from
    Base up to the highest blocking top, movers excluded, in `FETCH_SPLIT` by `FETCH_SPLIT` boxes; a part across a
    seam is recorded once. A part outside the Default collision group is not found, as a ray passes it (the walk counts
    and warns those);
  - **Walk** (the fallback): each unwalked root whose stored sums reach the region, walked whole.
- **Parallel Luau (Actors): do not plan on it.** Actors run scripts that the engine starts under an Actor; in Edit
  nothing starts scripts, and code run through `execute_luau` is serial. I expect it not to work in Edit and have
  not tested it; running the build in Play to get Actors would break "built in Edit". At 5 to 15 s it is not
  needed. **Native code (`--!native`)** on the raster module might speed the cell loops 2 to 5 times if Studio honours
  it for a module required from an `execute_luau` clone: unverified, a free extra if it works, and no estimate here
  counts on it.

## 7. Offline (Rust)

- **`studio/snapshots/*.sums` cannot feed it.** They hold one line per hierarchy row: a count and a checksum. No
  geometry.
- **A full Snapshot text could feed part of it, but should not.** `Snapshot.take` writes, per part, class and
  shape, material, Transparency, Anchored, CanCollide, position, size and orientation to 0.001. A Rust raster could
  do the primitives from that. It lacks CanQuery, which parts are movers, and all mesh and union geometry. It would
  also be about 60 MB of text to carry out of Studio, and the walk that writes it is the expensive part already.
- **No offline source holds the whole world** (the sky-rain plan's item 1 stands): the Building exists only from its
  Luau constructors, the district and garden from Python generators, Seoul from the Rust crates. Two producers of one
  mask (Rust for Seoul, Studio for the rest) would break "one owner per tree" and still need Studio for the meshes.
- **Recommended:** the mask is built in Studio, in Luau, by one constructor (the rule's "Luau constructors stay
  Luau"). The raster itself is a **pure Luau module** with no Roblox API (shapes in as numbers, heights out to a
  buffer), so it runs offline under `luau` for the tests. A Rust port would only be a second oracle; `tools/rs/geom`
  has the box and SAT code for it, but the Studio rays are already the better oracle. Not recommended now.

## 8. Wet glass, the same way

- **No second walk.** The one walk flags each blocking part that counts as glass, under a root and outside its
  skip list, and notes its tiles; no separate walk over every instance finds the glass.
- **What counts as glass:** Material Glass, or a finish on `Kit.SeoulTowers.Glazing` (TowerClearGlass,
  TowerGuardGlass; dir1's call under 21.15), matched by Material, Color and Transparency (`SkyMaskPlan.glassMatch`).
  The list is in the settings line.
- **The plane's early stop does not lose the glass:** the stop skips painting, not the walk, so every facade pane
  under a roof edge is still listed.
- **The rule: windward and near open sky** (brief 66 21.31; `WetGlass.facesOf`, `SkyMaskPlan.Rule`'s current
  version). A pane whose thinnest axis is more than `MAX_TILT` off horizontal (a roof pane, a skylight) has no faces.
  Each of another pane's two broad faces is wet when both hold:
  - **windward:** its level outward normal points into the wind (its dot with `Kit.windToward()` below 0; a face along
    the wind is lee). `Kit.windToward` is `Kit.Atmosphere.Wind.toward` turned through `Kit.world`, the bearing's one
    world conversion;
  - **near open sky:** some mask cell along the normal is open at the read point's height. The read point is 1 stud
    out from the face's top centre; the reads step outward from it by the mask's Cell, out to
    `Kit.Atmosphere.Rain.Drop.reach` past the read point. Kit's reach covers GUST's 70 to 90 stud overhang over J's
    facade and stays within one tile (section 4).
- **The horizontal stop.** The walk outward ends at the first solid on the pane's own level: one build-time level ray
  per face (`WetGlass.Exposure.clearTo`, `SkyMask`'s level ray: the walk's blocking rule, recasting past the rest,
  movers excluded), from the read point lowered `RAY_BELOW` (or half the pane's height when that is less), under the
  frame's head and the slab over it. It is called only when the read point itself is covered. So an overhang over open
  air reads wet, and a room's far wall, or a wall before the open street, ends the walk dry. The room-side face of a
  window in a lee facade faces into the wind, and its walk ends at the room's far wall, so it stays dry.
- **Falling rain stays vertical.** Its cover is the mask's vertical decision, made at build time; the visible streaks
  keep Kit's lean (`Kit.Atmosphere.Rain.Streak.lean`).
- **The settings line** carries the reach, the wind's world X and Z and the glazing finishes
  (`SkyMaskPlan.settingsLine`), so a change to any of them, or to the rule, rebuilds the whole mask with its glass.
- It runs per tile once that tile and its 8 neighbours have final heights, reading the just-built mask; its only rays
  are the level rays. Buckets are per tile, so glass is incremental with the heights (section 4).
- Cost: per face, the reads out to the reach (one per Cell) and at most one level ray (at most `MAX_CASTS` casts,
  each well under a ms). Unmeasured under this rule.
- Not changed here, for the user if wanted: one walk per face, from its top centre, means a wide pane half under a
  canopy is all wet or all dry.
- The haze's "indoors" needs nothing more: it is `covered(x, y, z)` at the camera, one lookup.

## 9. Correctness tests against a brute-force ray answer

Offline (`luau`, the pure raster module):

1. **Shapes against an independent oracle.** The oracle intersects each cell centre's vertical line with each solid
   in closed form by a different route from the raster's (each solid as its face planes or its implicit equation,
   clipped one cell at a time with no row stepping, no fast paths and no early stop), so it is not the code under
   test and cannot miss a thin slab. 1,000 seeded scenes of turned blocks, wedges, corner wedges, balls and cylinders; every cell's code
   equal, except cells within 0.001 studs of an edge, which are counted.
2. **The plan's scenes:** a roof with a hole, an overhang, a balcony, stacked floors, a glass roof, an invisible
   volume above a roof, a part across four tiles, a part wholly outside the grid.
3. **The plane changes nothing:** each scene with the early stop on and off gives identical tiles.
4. **Incremental equals full:** move, add and remove a part; the dirty rebuild's tiles equal a full rebuild's, and
   only the expected tiles were rebuilt.
5. **Slices:** with a fake clock, no slice passes the budget plus one step; cancel stops at the next slice and
   leaves no output; a superseded generation stops.

In a test place (Edit). **The in-place allowance** (brief 66 21.31, the director's call after TestPlace2's first run,
where Roblox's f32 data put surfaces on cell centres and code steps): a cell may differ by one code where the surface
lies within 0.001 studs of a Quantum step, and by any amount where the cell centre lies within 0.002 studs of a face;
the ray side is a short ray cast from 60 studs above the raster's height (the 2,600-stud oracle rays missed parts that
short rays and the closed form both hit). A cell open on one side and hit on the other is never allowed.


6. **The shape fixture.** One of every class at several rotations, in the Workspace. Raster tiles against ray tiles
   (the existing `caster`), byte for byte outside the edge allowance. This settles Roblox's wedge, cylinder and ball
   conventions and must pass before test 7.
7. **The real world, sampled:** 30 seeded tiles plus named ones (MOONLIGHT, J's hall, the park, the stadium, a
   street, a tower's edge), each filled both ways: about 125,000 rays, under a second. A cell that differs outside
   the allowance is a blocking FAIL with its coordinates and both heights.
8. **The real world, whole, once** before the first MOONLIGHT turn: every tile both ways (about a minute, yielding).
9. **No stall:** the stats line's `maxSliceMs` is at most twice the budget, and the yield count and wall time are
   recorded. Round 2's 25.7 ms in the walk (one engine heap event inside a single step) stands by the user's word
   (section 6, brief 66 21.31).
10. The reader's sample points and the playtest, as the plan already has.

## Ownership (who holds what)

- **Format and encoding:** `SkyMaskGrid` (`encodeCodes`, the delta kind, `Encoding`). Readers unchanged.
- **Raster arithmetic** (shapes, the plane, block test, tile sums' hash): a new pure module beside `SkyMaskPlan`
  in `studio/context`, tested offline.
- **Roblox side:** the walk, the roots, the movers, the blocking predicate and the fetch in `SkyMaskWalk.luau`; the
  mesh rays, the glass's level ray, the filler choice, the stale checks and the modules in `SkyMask.luau`.
- **The time-budget helper:** inside `SkyMask` to begin with. `Kit.chunk`'s flush and `SwapMover` yield by counts
  and are other owners' code; a shared helper is worth proposing only when a second build wants it.
- **Jobs and cancel:** `Build5o` (cancel and the generation number serve every kind).
- **Swap stamps:** the swap code (`Build5o.swap`, `SeoulGraft`, the Building's swap). Not the mask.
- **Glass rule:** `WetGlass` (windward and near open sky, section 8).

## Recommended pipeline

1. **Stale?** Compare the roots' swap stamps with the header: instant. If equal, stop.
2. **Start** through `Build5o.spawn("skymask", folder)`; the call returns at once.
3. **Walk** the changed roots (the whole Workspace less the movers on a first build) with a `GetChildren` stack under the time budget: keep
   each blocking part's box, flags, tile, height band and glass flag; add its hash to its tiles' sums.
4. **Dirty tiles** = tiles whose sums differ from the stored ones (all tiles on a first build).
5. **Per dirty tile, top down:** paint parts band by band, keep the highest, skip what is already covered, stop when
   the tile is covered; then short Include-list rays under meshes and unions only; then encode.
6. **Glass** for dirty tiles and their neighbours, from the new heights.
7. **Write** the modules and the sums into the job folder; the swap into ReplicatedStorage is the separate step it is
   today.
8. **Progress and cancel** throughout, by `Build5o.status` and `Build5o.cancel`.

**Expected time (estimates, to be measured in the first test-place run):**

| Case | Work | Wall time |
|---|---|---|
| Stale check | 5 or 6 attribute reads | instant |
| Full build | 2.9 to 8.2 s | about 5 to 15 s (5 to 14 at a steady 60 Hz) |
| After one root's swap | 0.5 to 2.5 s | about 1 to 4 s |
| Deep check (walk only) | 1 to 2.5 s | about 2 to 4 s |
| Today, for comparison (derived) | 19 to 42 s | 56 to 89 s, 37 to 47 s of it waiting |

**Unmeasured, each with its fallback:** the Luau cost per cell (fallback: the ray filler in the same driver); the
count and footprint of meshes and unions (if large, their rays dominate, and the time moves toward the ray figure for
those tiles only); `GetPartBoundsInBox` in Edit (fallback: the full walk); `--!native` and Actors (not counted on).

**Decisions from outside sky-rain, settled:** the swap stamp rides turn B; `Build5o.cancel` is skygate-sky's
approved patch; `SkyMaskGrid.encodeCodes` is built; the 16-stud first pass is dropped from the plan.
