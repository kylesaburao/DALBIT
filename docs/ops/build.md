# Building: the kits and the recipes

Open when you write Build or Context code, or build, rebuild or swap in the
place. The rules for the place are in [place.md](place.md); the gates the
recipes end with are in [gates.md](gates.md).

## Build kit: `ServerStorage.DalbitBuild`

Every module is mirrored byte for byte in `studio/build/`; Rojo keeps the
place equal to main ([rojo.md](rojo.md)).

| Module | Mirror | What it holds |
|---|---|---|
| `Plan` | `Plan.luau` | Generated from `render_plan.py` (below). Layout: positions, footprints, heights, door sizes, wall thicknesses, fin angle, spawns, rails, and the walkability `TARGETS` (`{level, name, points, width}`) and `ARRIVAL_MAIN` / `ARRIVAL_LOWER`. |
| `Kit` | `Kit.luau` | `Kit.world/yaw` (plan → world), `Kit.SLICE`, `Kit.Palette`, `Kit.Finish` (which palette entry a piece uses), `Kit.LightColor*`, `Kit.Light` (one entry per light fixture type; `Kit.light(part, kind, face)` builds it), `Kit.Sound` (assets with library names and reasons, zones, the club muffle), `Kit.Detail` (every finish dimension, timing, seed; one entry each, derived ones such as `VENT_BRASS` computed from others), `Kit.Motion`, `Kit.ClubLife`, `Kit.Atmosphere`, `Kit.structural` and `Kit.STRUCTURAL`, helpers `box/boxAt/cylinder/segment/subtract/light/folder/chunk/bands/tone/finish`. `Kit.folder` asserts that an existing child of the name is a Folder. |
| `Snapshot` | `Snapshot.luau` | `take(root)`, `lines(root)`, `sum(s)`, `rows`, `diff` ([gates.md](gates.md)). |
| `Build` | `Build/init.luau` | `Build.building(root)`: systems → zones → props → motion. The shell, one folder per system in `Build.SYSTEMS` (`Build.system(root, name)` builds one); the fit-out, one zone folder inside its system's folder per `{system, zone}` in `Build.ZONES` (`Build.zone(root, system, name)`); the props, a `Props` folder inside the zone's folder per entry in `Build.PROPS` (`Build.props(root, system, name)`); last, `Build.motion(root)` clones the `Ambient` client motion script into root with the `Kit.Motion` values as its attributes and enables it. `Build.slice(root)`: the vertical slice (regression gate). Children (ModuleScripts, mirrored in `Build/*.luau`) include `Structure`, `Facade`, `Surfaces`, `Raft`, `Furniture`, `Walls`, `Core`, `Stair`, `Fitout` (fit-out constructors), `Props` (prop templates and table settings) and `Club` (ECLIPSE: the halo, the corona, the rig's fixtures and par cans, the haze boxes, the table pucks, speakers, DJ gear, LED walls, lasers, the club's dressing), and the Script templates `SeatResponse` and `DoorSwing` (`Build/*.server.luau`) and `ClubRig`, `MusicRooms` and `Ambient` (RunContext Client, `Build/*.client.luau`). Rojo maps the whole `studio/build` directory, so a new child file syncs with no project edit. |

The full module list and what each holds is in README §17.

## Generating `Plan`

```bash
cd plans && python3 export_luau.py ../studio/build/Plan.luau
```

It exports every numeric UPPER_CASE constant of `render_plan.py`, then draws
the sheet (`render_plan.build()`) to collect the walkability targets and
writes them as `TARGETS`. It reaches the place through Rojo, like every
module. Never hand-edit it.

## Requiring modules in Studio

- **`require` caches modules for the whole Edit session.** After a module's
  `Source` changes, `require(game.ServerStorage.DalbitBuild.Kit)` still
  returns the old table. Require a fresh clone of the whole folder instead;
  inside the clone `script.Parent` still resolves:
  ```lua
  local c = game.ServerStorage.DalbitBuild:Clone()
  local Build, Snapshot = require(c.Build), require(c.Snapshot)
  ```
- Requiring a lone `Kit` clone fails (`Kit` requires its sibling `Plan`):
  clone the whole `DalbitBuild` folder.
- Constructors take the target folder first, build a Model outside the
  DataModel (`Kit.chunk`), parent it and yield (`flush`), and return it.

## Recipes (the builder's standing yes within its brief)

**Build the shell in isolation.** For a single-system experiment, use an
unparented Folder. For example, `Build.system(root, "Stair")` constructs the
stair in local coordinates. Never remove or rebuild a system in the live
`Workspace.Dalbit.Building`.

For a live change, follow the Building graft recipe below. Build the complete
kit in a separate, unparented Folder named `Building`. Finish with
`Build.onFrame(root)` exactly once after motion, as `Build.building` already
does. Compare the planned paths and every trial page against the expected
changes before applying. Reserve the parented sibling `Building_Kit` for
the whole swap below. Rebuild the sky mask after all swaps.

**Rebuild the slice** in the place (it changes the place; the standing yes
covers it):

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

**Build the fit-out and swap.** Build a sibling folder, not inside the live
Building, then swap:

1. Merge the changed modules into main; Rojo syncs them into the place.
2. From a fresh clone, build `Workspace.Dalbit.Building_Kit` with
   `Build.system` for every entry of `Build.SYSTEMS`, then `Build.zone` for
   every `Build.ZONES` entry, then `Build.sizzle(root)` once, then
   `Build.props` for every `Build.PROPS` entry, one call each group with a
   `task.wait()` per step, then `Build.motion(root)` once, then
   `Build.onFrame(root)` once (the order of `Build.building`), then compare
   `S.diffPages(workspace.Dalbit.Building, workspace.Dalbit.Building_Kit, false, nil, require(c.Kit).Building)`:
   retain this frozen array across calls and compare each numbered page, in order, against the expected changes. Restart the comparison if either root changes. Only the intended changes may show. Stop at an unanchored part or
   a change outside `Workspace.Dalbit`.
3. Before any gate, move the old `Building` to ServerStorage as a backup
   (`Building_<name>`) and publish the replacement with `require(c.SwapStamp).publish(workspace.Dalbit.Building_Kit, "Building")`. This names the new root and verifies a fresh stamp as the final write. Use the same step for any hand replacement, including a refused graft. A missing stamp stops the turn. Two Buildings
   in Workspace overlap part for part, which doubles colliders, Seats and
   SpawnLocations and contaminates pathfinding, walk tests and captures.
4. Run the gates on the live `Building` (the locks and joints gates with
   them), then take its rows for the phase end; the builder deletes its own
   backup once its phase gate passes.

```lua
local c = game.ServerStorage.DalbitBuild:Clone()
local Build, S = require(c.Build), require(c.Snapshot)
local f = Build.zone(workspace.Dalbit.Building_Kit, "Main", "Kitchen")
return S.rows(f, false)
```

A change to the live Building goes in as a chunk graft of a full kit (below), never a
section or zone rebuilt in place: on the move's turned frame a section built alone lands
unturned (skygate-sky's turn A writer, 2026-11-13).

**Rebuild the sky mask last.** In every turn that swaps built output (any
Build5o kind, the Building, a Seoul or district chunk), after every other swap,
bring the sky mask up to date from a fresh Build5o tree. It reads the live
Workspace, so it goes after the other swaps. On the mask's first turn only,
before its first build, stamp each root it lists that has no stamp yet
(`SkyMask.unstamped()`, the present roots whose `SwapStamp.read` is nil) with
`SwapStamp.write`, which writes one attribute and nothing else. That step runs
ONLY once turn B's stamp chain is live in MOONLIGHT (SwapStamp in the swap code
and b5's SeoulFingerprint skip of `SwapStamp.Attr`), never before. First the instant check, which
reads the roots' swap stamps and checks the header’s tile module inventory without walking the world (`SkyMask.stale`); when it reads
stale, spawn the build, poll its status (each call returns at once with the
phase, the work done and the build's clock), cancel it if it must stop (it
stops at its next slice and leaves the live mask untouched), then swap. Only
the tiles whose parts changed repaint. Check its stats line: `maxSliceMs` at
most twice the budget peak it names, the dirty tiles, the glass faces,
`capped cells 0` and no warning (an unstamped root, parts outside the roots or
off the Default group). Then record the rows the swap returns (`SkyMask.rows`,
the mask's tiles and glass) into `studio/snapshots/skymask.sums`, which holds exactly those two rows:

```lua
-- the mask's first turn only, once turn B's stamp chain is live: stamp the roots that have none
local SwapStamp = require(_G.B5tree.DalbitBuild.SwapStamp)
for _, root in require(_G.B5tree.DalbitContext.SkyMask).unstamped() do SwapStamp.write(root) end
return require(_G.B5tree.DalbitContext.SkyMask).stale()  -- true and its line: rebuild; false: the mask is current
_G.B5.spawn("skymask", Instance.new("Folder"))        -- then _G.B5.status("skymask") until done
_G.B5.cancel("skymask")                               -- only to stop it; status then reads cancelled
return _G.B5.swap("skymask", _G.Build5oJobs.skymask.folder)  -- the old one to ServerStorage.DalbitSkyMask_Pre5o
```

**Rebuilding the Sound system alone** (`Build.system(root, "Sound")`) leaves
MusicRooms without UMBRA's bookcase door (the UMBRA zone adds it) and
ClubRig's Music reference on the old player: rebuild the Lower/Eclipse and
Lower/Umbra zones after it. Those zones need a Sound folder beside them, so
they can't be built without the systems. A chunk graft of the whole Building
(below) needs none of this: its kit is a full build and it repoints the
references.

**ClubRig in the live Rig** is a copy of its template: copy the Source after
changing the template.

**Seoul: swap only the chunks that differ.** The default for a Seoul change
(`SeoulGraft`, `SeoulFingerprint`). One section per call, in this order:

1. **Fresh tree**, made after the Rojo sync (call 1 below). Edit's require cache keeps a module required by service
   path, so a plain `DalbitBuild:Clone()` still reads the old `ReplicatedStorage.DalbitShared.KitPalette` (and
   `DalbitSkyCar`'s modules): the tree swaps every cloned Kit section forwarder (the `Kit<Section>` lines in `studio/gates/kit_modules.txt`,
   KitPalette among them) for a fresh clone of its same-named `DalbitShared` module, requires a PlayKit module only
   from a clone of the whole `DalbitPlayKit` folder, and
   puts clones of any service-path folder a constructor requires under same-named folders in the tree (brief 68's turn,
   2026-11-13: a plain clone failed at `Kit.Palette.ThrusterGlow`; a Studio restart also clears the cache).
2. **Expected list.** Each section's last match is on the root:
   `SeoulNames.Attr.SectionVersion` (for example `BuildVersion_Stadium`), or
   `BuildVersion` where the root has none. That value is a plan version, so find
   its first commit with
   `git log --reverse --format=%h -S'version = "<value>"' -- studio/context/SeoulPlan.luau`.
   A version doesn't change for a turn that changed only a constructor or Kit, nor
   when the Rust page writers regenerate a section's pages, so a later turn's record
   of the live commit wins over it: the writer's report and the owner's area file.
   Towers, Below and Stadium are live from a8927c925 (item 30's turn, 2026-11-12)
   though their stamp reads an older version, until `apply` stamps the live commit
   per section (b4's tooling item). Then the package owner's
   `towers --check --diff <last-live-sha> --label <turn>` file lists the elements the pages changed (the Python
   `seoul_plan_diff.py` can't read the Rust pages). Add what rows can't see: every constructor,
   Kit or `SeoulProductionSound` commit in
   `git log <last-live-sha>..main -- studio/build studio/context`.
3. **Build the section unparented, plan and trial diff** (call 2, read-only).
   Compare `plan.paths` with the expected list, and read the trial diff
   `S.diffPages(live, kit, false)` against it too, every page in order: `SeoulFingerprint` adds tags, Locked,
   attributes and the rest of its fields on top of the rows ([gates.md](gates.md)).
   **Stop** on a difference outside the expected list, a gap (`plan.gapUnits`) or
   an unanchored part in the kit's counts. Keep the kit's counts for step 6.
4. **Route.** A plan with `plan.refused` lines, or a section that is itself the
   changed unit, takes the whole-root route below (GroundHall always does: its graft at
   `SeoulGraft.BUILDING_CAP` refuses, since the section is itself the unit). Tags and Locked
   alone take the patch route below.
5. **Apply** (call 3). `result.equal` must be true. `apply` compares the section
   again after its moves and lists anything else in `result.differs`; it never
   reverts by itself. On anything else pause and report, keeping what was applied ("Keep, resolve, resume", the user,
   2026-11-11, `.claude/agents/moonlight-writer.md`): the issue is resolved and the turn resumes from the pause.
   `SeoulGraft.revert(result, deps)`, which puts the old units and the stamp back, runs only on the user's word.
6. **Gates on the section:** the locks gate, `PlayKitLocks.locks({ section })`
   (a section whose kit counts show `structural 0` reads a `no structural parts` note,
   as its build does), `Build5o.counts(section)` against the kit's counts from
   step 3 (parts, lights, structural, locked, unanchored 0), and the console.
   Joints stay offline. Part cap as usual.
7. **The stamp.** `apply` writes the section's version on the root when
   `result.equal` is true, and a plan with no units takes the same path: it moves
   nothing, takes no backup and writes the stamp alone, so a section compared equal
   is stamped by calling `apply` on its plan. `BuildVersion` stays the last
   whole-root build. Apart from the version, `apply` writes a new swap stamp
   (`DalbitBuild.SwapStamp`) as its last step whenever a unit moved, equal or
   not, on `SeoulGraft.swapRoot(section)`: the Seoul root above a Seoul section,
   or the section itself where it is a root (the district's, the Building). A
   `revert` writes another; no section print reads the swap stamp.
8. **Backups.** Old units stay in ServerStorage as `SeoulGraft_<label>` until the
   section's gates pass; then the writer destroys them if its brief says so, and otherwise the director deletes
   them at the next released turn. No turn waits on a save
   (`DIRECTOR.md` "No save gates"). Name the label `<turn>_<section>`: a label
   already there refuses the apply.

```lua
-- call 1: the fresh tree
local tree = Instance.new("Folder")
game.ServerStorage.DalbitBuild:Clone().Parent = tree
game.ServerStorage.DalbitContext:Clone().Parent = tree
_G.seoulTree = tree
```

```lua
-- call 2: one section, unparented; the plan and the trial diff write nothing
local ctx = _G.seoulTree.DalbitContext
local N = require(ctx.SeoulNames)
local deps = require(ctx.SeoulBuild).deps()
local S = require(_G.seoulTree.DalbitBuild.Snapshot)
local name = N.Models.Stadium
local kit = Instance.new("Model"); kit.Name = name
deps.sections[N.Modules[name]].build(kit, deps.plan, deps.kit)
local live = workspace[N.Root][name]
local plan = require(ctx.SeoulGraft).plan(live, kit, { Snapshot = S, cap = deps.plan.Root.chunk })
_G.seoulPlan = plan
_G.trialPages = S.diffPages(live, kit, false)
return table.concat({
  `units {plan.counts.units} parts out {plan.counts.partsOut} in {plan.counts.partsIn}`,
  "paths: " .. table.concat(plan.paths, " | "),
  "refused: " .. table.concat(plan.refused, " | "),
  "gaps: " .. table.concat(plan.gapUnits, " | "),
  require(ctx.Build5o).counts(kit),
  _G.trialPages[1],
}, "\n")
```

```lua
-- Before call 3, read _G.trialPages[i] for every remaining page. Stop on a missing or unexpected line.
-- call 3: the graft; it consumes the kit's changed units, so a second try builds a new kit
local ctx = _G.seoulTree.DalbitContext
local deps = require(ctx.SeoulBuild).deps()
local result = require(ctx.SeoulGraft).apply(_G.seoulPlan, {
  Snapshot = require(_G.seoulTree.DalbitBuild.Snapshot),
  cap = deps.plan.Root.chunk,
  storage = game.ServerStorage,
  label = "<turn>_Stadium",
  stamp = require(ctx.SeoulGraft).sectionStamp(deps.plan.Root.version),
})
_G.seoulResult = result
return tostring(result.equal) .. " moves " .. #result.moves .. " differs " .. #result.differs
  .. " refused " .. table.concat(result.refused, " | ") .. " failed " .. tostring(result.failed)
```

**The district: the same chunk route.** Steps 1 and 3 to 6 and 8
above hold, with these differences. The section is `Workspace.<district root>`
(`Kit.WorldRoots.District`), built by `Build5o.spawn` into a folder (wait for `Build5o.status` to read done). `cap` is
the plan's chunk, `DistrictPlan.GROUND.D.chunk`. The root
has no version attribute, so `apply` takes no `stamp` and writes nothing outside the
section. The kit root must have the live root's name: a differently named district folder
lists as one changed unit, the whole root. The expected list is `git log <last-live-sha>..main -- studio/build studio/context`;
`Traffic` holds a clone of `DistrictPlan`, so any plan change also lists
`Traffic > DistrictPlan`. A root-level refusal goes to `Build5o.swap`, as the Seoul route's
goes to `SeoulBuild.swap`.

The context's root is not a section: it stays a whole-root
`Build5o.swap("context", built)` until it is sectioned. `Build5o.swap` (the
context, the district) writes a new swap stamp (`DalbitBuild.SwapStamp`) on
the new root as its last step.

```lua
-- call 2a after call 1 above
local tree = _G.seoulTree
local B = require(tree.DalbitContext.Build5o)
local kit = Instance.new("Folder")
kit.Name = require(tree.DalbitBuild.Kit).WorldRoots.District
_G.districtKit = kit
return B.spawn(B.Kinds.district, kit)
```

```lua
-- call 2b: check the same job until done
local B = require(_G.seoulTree.DalbitContext.Build5o)
assert(_G.Build5oJobs[B.Kinds.district].folder == _G.districtKit, "district job superseded")
return B.status(B.Kinds.district)
```

Proceed only when this job reads done. Both Gust and Site use the same
district root. The street lobby path depends on the arrival choice.

```lua
-- call 2c: read-only plan and trial
local tree = _G.seoulTree
local ctx, S = tree.DalbitContext, require(tree.DalbitBuild.Snapshot)
local name = require(tree.DalbitBuild.Kit).WorldRoots.District
local kit, live = _G.districtKit, workspace[name]
local plan = require(ctx.SeoulGraft).plan(live, kit,
  { Snapshot = S, cap = require(ctx.DistrictPlan).GROUND.D.chunk })
_G.districtPlan = plan
_G.trialPages = S.diffPages(live, kit, false)
return table.concat({
  "paths: " .. table.concat(plan.paths, " | "),
  "refused: " .. table.concat(plan.refused, " | "),
  "gaps: " .. table.concat(plan.gapUnits, " | "),
  require(ctx.Build5o).counts(kit),
  _G.trialPages[1],
}, "\n")
```

Read every remaining `_G.trialPages[i]` in order. Stop the graft on any
missing page, unexpected path or difference, gap, unanchored part or refusal.
Follow step 4 for a whole-root change or refusal.

```lua
-- call 3: apply the reviewed plan without a Seoul version stamp
local tree, plan = _G.seoulTree, _G.districtPlan
local result = require(tree.DalbitContext.SeoulGraft).apply(plan, {
  Snapshot = require(tree.DalbitBuild.Snapshot),
  cap = plan.livePrint.cap,
  storage = game.ServerStorage,
  label = "<turn>_District",
})
_G.seoulResult = result
return tostring(result.equal) .. " moves " .. #result.moves .. " differs " .. #result.differs
  .. " refused " .. table.concat(result.refused, " | ") .. " failed " .. tostring(result.failed)
```

**The Building: the same chunk route, with references kept right.** Steps 1 and 3 to 6
and 8 of the Seoul route hold. Omit the Seoul version `stamp` argument. When units move,
`apply` writes the swap stamp on `Workspace.Dalbit.Building` itself.
The kit is `Build.building` of a fresh clone into an unparented Folder named `Building`
(one call per group, as "Build the fit-out and swap"), never a parented or differently
named one, since the fingerprint compares paths from the section's name. `cap` is
`SeoulGraft.BUILDING_CAP`. The expected list is `git log <last-live-sha>..main --
studio/build studio/context` (`tools/rs/bin/mturn expected`), plus every unit holding a union.

- **Unions always swap.** A union's cut can't be read, only its bounding box, so a unit
  holding one lists in `plan.paths` with `SeoulFingerprint.Reason.Union` on every plan,
  and it doesn't stop `result.equal`. A changed cut is proved only by the new kit's box.
  So a writer brief never limits a graft to the changed unit: the union units always ride
  along (a "Sound only" brief stopped the brief 86 turn).
- **References follow.** ObjectValues (and any other reference field) cross units here,
  and a stale one fails silently at Play. `SeoulGraft.plan` works out, from the kit's
  references, each write that keeps them right (`plan.rewire.writes`), and `apply` performs
  them after its moves; `revert` restores the old values. A change in the Sound system is
  no special case on this route. The compare after the moves reads a target outside the
  section, a stale or kit one, as a difference.
- **Fallback.** `plan.refused` (a target outside the section, a holder or target with no
  partner or a twin no pairing can tell apart, a gap no unit holds) goes to the whole
  swap, "Build the fit-out and swap" above.

**Seoul: patch with no geometry.** A change that is only tags or Locked (with
`Kit.STRUCTURAL`) goes through `SeoulPatch`. Build the section unparented as in
call 2, then:

```lua
-- ctx, deps, S, live and kit as in call 2
local Patch = require(ctx.SeoulPatch)
local patchDeps = { Snapshot = S, structuralAttr = deps.kit.Kit.STRUCTURAL }
-- first read-only: Patch.plan(live, kit, patchDeps) gives counts, attributes and unmatched, to compare with the commit
-- then the write, with the counts the commit should give, in the shape of the plan's
local expected = { tags = { ["<tag>"] = { adds = 190, removes = 0 } }, lockedOn = 0, lockedOff = 0, lockAttributes = 0 }
return Patch.apply(live, kit, patchDeps, expected).rowsUnchanged
```

The proof is exact counts and rows unchanged: `apply` refuses before any write
unless the counts equal `expected`, nothing is unmatched and no other attribute
differs, and it compares `Snapshot.rows` before and after. No backup: a repeat of
`Patch.plan` shows nothing, and the patch's undo is its own reverse. Then
`SeoulGraft.plan` on the same kit must list no unit, and `apply` on it writes the
stamp; a unit it lists means the change wasn't only tags and Locked, so stop.

**Seoul: swap the whole root.** For `plan.refused`, a section that is itself the
changed unit, or a large change: `SeoulBuild.build` unparented, then
`SeoulBuild.swap` (`Build5o.swap("seoul", built)` is the same call). Two copies
never overlap, the live root goes to `ServerStorage.DalbitSeoul_PreSeoul`, and the
new root carries `BuildVersion`, all six section versions and a new swap stamp. It takes seconds
(measured: Towers, 305 writes, about 2.8 s in and 1 s out). A SeoulGraft apply of a whole section is
slower: brief 60's Towers, 347 units and 85,349 parts, took about 10 s yielding after each move, the Roof (69 units)
about 3 s. `Build5o.swap` moves every
kind through the same mover, `SwapMover`, its limit that plan's chunk plus
`Kit.SeoulSwap.overCap`.

## Shared constructors and the Ambient API

- **Ambient** (README §13, `Build/Ambient.client.luau`), the shared client
  motion script: a constructor tags a moving piece with a `Kit.Motion` tag
  (`FlickerTag` on a light or ember part; `FanTag` on a `Blades` model with a
  `Pivot` CFrame attribute; `SwayTag` on canopy parts with their tree's
  `Pivot`; `SteamTag` on a ParticleEmitter built off), and
  `Build.motion(root)` installs the script once with the `Kit.Motion` values
  as attributes it reads live. New effects extend this script rather than
  adding a second. The main floor's portal and lounge trees don't sway
  (`spec.sway` off).
- `Fitout.downlight(m, cx, cy, zCeil, f, kind)`: a lit square in a black
  ring, `Kit.Light` `HwaDown` by default or `HwaWalkDown`; in a duct, pass its
  underside plus `DOWNLIGHT_H`; not structural.
- `Fitout.ceilingService(m, kind, cx, cy, zCeil, f)`: sprinkler, detector,
  speaker grille or diffuser; structural.
- The furniture families are parametric constructors; their options are in
  `docs/detail-notes/5c1-w2-report.md`.
- `export_luau.py` exports empty tuples as `{}` (DECISIONS 5c2-8).

## Context kit: `ServerStorage.DalbitContext`

The context (README §13, §16, §20) has its own kit, mirrored byte for byte in
`studio/context/`; Rojo keeps the place equal to main.

| Module | Mirror | What it holds |
|---|---|---|
| `ContextPlan` | `ContextPlan.luau` | Generated from `context_plan.py` ([plan.md](plan.md)): `GROUND_Z`, `FADE_GONE`, `TIERS`, `OWN`, `DESIGNS`, `SIGNATURE_FINISHES`, `JUNCTION_H`, `JUNCTION_DECK`, `BRIDGE`, `TAXI`, `DETAIL` (the constructors' own sizes: floor, brass, lawn, tree, junction, mast, crown, bridge, garden, taxi), `TOWERS` (with a seed each), `ROUTES`. |
| `Context` | `Context.luau` | `Context.Finish`; constructors `segment`, `junction`, `crown`, `mast`, `bridge`, `stack`, `garden`, the design recipes (registry `ContextParts.designs`), `tower`, `ownTower`, `skyline`, `taxi`, `taxis`, `build(root)`; each built by its strict sibling (`ContextOwnTower`, `ContextJunction`, `ContextShaft`, `ContextDesigns*` and the rest), wired from `Context.Finish` by `ContextParts`. It requires `Kit` read-only, from the `DalbitBuild` its sibling `BuildRoot` names, for the plan → world mapping, the palette and the part helpers, and its sibling `ContextPlan`. |
| `BuildRoot` | `BuildRoot.luau` | The `DalbitBuild` folder every Edit-time constructor here builds with: the `DalbitBuild` beside this `DalbitContext` (the live one in ServerStorage; the clone in a fresh tree), else `ServerStorage.DalbitBuild`. |
| `TaxiMotion` | `TaxiMotion.client.luau` | Script template (RunContext Client, disabled); `Context.taxis` clones it, enabled, into the Taxis model. |

**Build the context in place.** Merge the changed modules into main (Rojo
syncs them). Take `S.rows(workspace.Dalbit.Building, false, require(game.ServerStorage.DalbitBuild:Clone().Kit).Building)` before and
after: the context build must leave it unchanged. `require` caches a module
per instance for the Edit session, so build from a fresh tree: clones of
`DalbitBuild` and `DalbitContext` in one Folder, held in `_G` (it persists
between `execute_luau` calls). The constructors build with the `DalbitBuild`
beside their `DalbitContext` (`BuildRoot`), so the tree's modules are the ones
Rojo last synced; make a new tree after each sync. One step per call:

```lua
local tmp = Instance.new("Folder")
game.ServerStorage.DalbitBuild:Clone().Parent = tmp
game.ServerStorage.DalbitContext:Clone().Parent = tmp
_G.ctxTree = tmp
local Context = require(tmp.DalbitContext.Context)
local sky = Instance.new("Folder"); sky.Name = "Skyline"; sky.Parent = workspace.DalbitContext
Context.skyline(sky)
-- next calls: require(_G.ctxTree.DalbitContext.Context).ownTower(workspace.DalbitContext)
--             require(_G.ctxTree.DalbitContext.Context).taxis(workspace.DalbitContext)
```

The reference is the same tree's Context built unparented,
`Context.build(Instance.new("Folder"))`; compare the two with
`require(game.ServerStorage.DalbitBuild:Clone().Snapshot).rows(root, true)`
and with `studio/snapshots/context.sums`. Before a rebuild, move the old
models to a ServerStorage backup; the builder deletes it once its phase gate
passes. `Context.tower` parents each tower Model before flushing its chunks,
so each write into the DataModel is one chunk.

## Runtime scripts outside the Building

Rojo maps these outside `Workspace.Dalbit.Building`, so they don't change its
snapshot:

- **ECLIPSE life (6e)**: `studio/club/` and `studio/anim/`: `ClubLife` and
  `ClubLooks` (ServerScriptService.DalbitClub), `ClubShake` and `DanceHud`
  (ReplicatedStorage.DalbitClub, RunContext Client); the animation generator
  and its `.rbxmx` (also `ServerStorage.DalbitAnims`). Values in
  `Kit.ClubLife`. Record: [`docs/detail-notes/6e.md`](../detail-notes/6e.md).
- **Sound (5d)**: `studio/sound/`: `Playlists`, `Ambience` and `Sound`
  (ServerScriptService.DalbitSound), `MusicSync` and `Footsteps`
  (ReplicatedStorage.DalbitSound, RunContext Client). Values in `Kit.Sound`;
  the building's audio is `Systems.Sound` and `Build.sizzle`.
- **Sky (5d)**: `studio/sky/`: `Sky` (ServerScriptService.DalbitSky: the
  clock, the rain schedule, the staff check, panel requests and chat
  commands), `SkyCycle`, `CityLights`, `Weather` and `SkyPanel`
  (ReplicatedStorage.DalbitSky, RunContext Client), `SkyRead` and `RainLevel`
  (ModuleScripts). Values in `Kit.Atmosphere` and `context_plan.py`'s 5d
  block (`CITY`, `CLOUDS`).
- **Lifts (5o)**: `studio/lifts/`: `Lifts`, `Dispatch`, `LiftBuild`, `ServiceLift`
  (the service lift's trays, brief 22 B1) and `LiftServer`
  (ServerScriptService.DalbitLifts), `LiftClient`
  (ReplicatedStorage.DalbitLifts, RunContext Client) and `Rumble` (beside it, the
  ride's camera rumble); offline tests in
  `studio/lifts/tests/` ([gates.md](gates.md), "5o offline harnesses").
  Values in `Kit.Lifts`. Design:
  [`docs/detail-notes/5o/lifts.md`](../detail-notes/5o/lifts.md); README
  §22, §25.

## Phase 5o: the district, the Sky Garden and the lifts

README sections 21 to 26; DECISIONS "5o"; the place's steps in order are
[`docs/detail-notes/5o/place-runbook.md`](../detail-notes/5o/place-runbook.md).
The plans are in [plan.md](plan.md); the offline harnesses in
[gates.md](gates.md). In `ServerStorage.DalbitContext` beside the context's
modules: `DistrictPlan`, `SkyGardenPlan` and `SkyCeilingPlan` (generated), `District`,
`StreetKit` (every street piece), `BuildRoot` (the kit a build uses), `Shophouse`, `Shops`, `Traffic`, `CarModel`, `DistrictSound`, the client templates `CarMotion` and `StreetSound`, and
`Build5o`.

### The build order in the place

`Build5o` (`studio/context/Build5o.luau`, `ServerStorage.DalbitContext.Build5o`,
run only from `execute_luau`): required from a fresh tree made after the Rojo
sync (the runbook's §1.7, `Build5o`'s header; `Build5o.kit()` reads
`fresh clone ...`),

1. the Building rebuilt by "Build the fit-out and swap" (above; the lift
   leaves are unlocked, not Structural, tagged and given attributes);
2. `Build5o.spawn("context", folder)`, polled with `Build5o.status`, then
   `Build5o.swap("context", folder)` (the old one to
   `ServerStorage.DalbitContext_Pre5o`);
3. the same for `"district"` (`Workspace.DalbitDistrict`);
4. `Build5o.settings()` (FallenPartsDestroyHeight);
5. the locks gate, `PlayKitLocks.locks({ roots })` with the Building, the Context and the
   District, and the part counts per root against the cap; the Building's
   joints and coplanar gate offline. No snapshot rows or `.sums` for the new
   roots (DECISIONS 5o-29).

Every Build5o function yields (task.wait) after each chunk, write or chunk's
worth of counted parts: **no long non-yielding run in any Studio** (the
user, 2026-10-30). For the same reason **the joints and coplanar gate never
runs in Studio on 5o's place run**; it runs on the Building only, offline
([gates.md](gates.md)). The locks gate runs in Studio (fast on all three
roots).

Measured in MOONLIGHT (2026-10-30): Building 50,588 parts, Context with the
garden 27,088, District 69,914, 147,590 in all.

### Loading scripts into a place without Rojo

Setting `Script.Source` fails for a source over 200,000 characters
(`Kit.luau`, `Build/init.luau` and `DistrictPlan.luau` are over it); write those
with `ScriptEditorService:UpdateSourceAsync` (b1's TestPlace2). With Rojo
connected, Rojo writes them.
