# Gates

Open when you run a gate (at the phase start and end, after a swap, in a
review) or read a gate result. The gate scripts are in `studio/gates/`:
`pathfinding.luau` (Play mode, every exported target; hold the swing doors
open with `HoldOpen` first), `clearances.luau` (built clearances, Edit mode),
`locks.luau` (the structural lock, Edit mode), `joints.luau` (joints and
coplanar faces, Edit mode) and `skymask.luau` (the sky mask is current: the
roots' swap stamps against the live Header, then the deep check's tile sums
against the live mask's, Edit mode, run after the turn's skymask swap, in two
calls as its header says). Offline tests are in `studio/gates/tests/`, each
described in its header; `python3 studio/gates/tests/build_mock_test.py`
(from the repo root) is the offline smoke build of `Build.building` and
`Build.slice` on a mock of the Roblox API, and
`python3 studio/gates/tests/joints_mock_test.py` runs `joints.luau` on that
build (below).

What runs when:

- **Snapshots only at the phase start and end**, not after every build step
  (the process rules). The locks gate and the joints gate run with them.
- The plan checks run on every layout change ([plan.md](plan.md)).
- Gates that need Play mode run on a Sonnet subagent ([place.md](place.md)).
- No FPS, frame-time or MicroProfiler checks (the process rules). F9 for
  script errors and the part cap still apply.

## Every offline suite: `tools/rs/bin/run_suites`

`tools/rs/bin/run_suites` (the suites crate, `tools/rs/README.md` "suites"; from the repo root, in the background
with a log, once per delivery batch: `docs/BUILDER.md` "Heavy runs" item 2) runs every offline suite in turn: each test
file under a `tests` directory whose header names its command
(`-- luau studio/...`, `# sh studio/...`, an indented `python3 studio/...` in
a docstring, or "Run from the repo root: <command>"). A new suite joins by
writing its command in its header; a test with no command is run by another
suite's script, is a Studio script, or is a tool run by hand (`eclipse_proofs.sh`
and its two dumps, whose header reads `Usage:` or `Run by:` first). It prints `PASS <name> (<last line>)` or
`FAIL <name>` with the tail of the output, then `DONE <n> passed, <m> failed`,
and exits nonzero on a failure. `--list` names the suites; `--only` and
`--skip` pick them by name or part of it; `tools/rs/bin/which_suites
[<base-ref>]` lists the suites a diff's files and Kit fields reach, as a ready
`--only` line, with a wider line for suites that may read a changed Kit key
generically. A suite that fails on main for a
reason outside the task goes in the tool's `KNOWN` table (`tools/rs/suites/src/consts.rs`) with the reason
(printed `KNOWN`, not failing the run) until its fix lands. Suites run in
parallel on one machine-wide pool of thread slots, `/private/tmp/moonlight-full-suite.lock`
(`studio/gates/machine_lock.py`): 2 slots per core over CPU cores minus 2 ("What I intended was
MAX_CPU_CORES - 2 parallel "threads" could be happening at the same time, instead of an insane 1 thread at a given
time", the user, 2026-11-01; doubled by "Increase the builder lock limit to 2x what it is now", the luau checkers, the user,
2026-11-02), shared by every worktree and taken with `fcntl.flock`, so a killed run frees
its slots. One slot is one running heavy process: each suite process (full and `--only`
runs alike), the code-quality gate's one-shot sourcemap and each of its luau-lsp
processes, and each dump of `rave_golden.sh` and `eclipse_proofs.sh`. Every suite builds its own Kit, Plan and temp files (its own `mktemp -d`, never
a shared generated copy; a bundled test gets its own private copy-on-write clone of
`studio/` from `luau_bundle.py`, a full copy where cloning isn't possible), so all suites
run in parallel and none depends on another; the
`PASS`/`FAIL` lines print in suite order. When no slot is free a run prints
`waiting for lock <path> (<free> of <size> slots free; held by <holders>)` once, each
holder named as `pid <pid> in <worktree> since <start> (<n> slots)`, then `lock taken`.
A gate run whose parent holds a slot for it (mjob's gate check) counts that slot as its first worker
(`MOONLIGHT_LOCK_HELD`), so it always progresses. `--self-test-lock` checks the pool
(holders, waiters, a killed holder) on a small temporary pool in seconds. A full run (no `--only`) also takes a machine-wide exclusive lock,
`/private/tmp/moonlight-full-suite.lock.fullsuite`, before any suite starts, so only one full suite runs on the
machine at a time (the user, 2026-11-09); a second prints `waiting for the full-suite lock ...` naming the holder.
`--only` runs and the standalone gate don't take it. When `which_suites` says to run the full suite, it prints
only the full run line and `FULL_ONLY`: the full run replaces the listed suites, never runs on top of them.

Bundled suites and numerics generation run `luau -O2 --codegen`; `studio/gates/luau_bundle.py` owns those flags and its
plain switch. A delivery's final numerics generation and proofs run on the plain interpreter, because native `%` differs
from the VM's once its operand passes 2^53, so a difference is caught before anything ships:

```
python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py --plain
tools/rs/bin/numerics stamp
tools/rs/bin/numerics check --plain
sh studio/club/tests/show/eclipse_proofs.sh --plain <ref>
```

`numerics check --plain` fails on a manifest generated on native. Everyday `tools/rs/bin/numerics check`, which
`prepared_freshness` runs, passes on either and prints a `NOTE` on native. `numerics stamp` follows every generation (the
generator writes raw file digests; the check compares comment- and whitespace-blind ones), and the Python generator's
`--check`, `--from-saved` and `--verify-reads` fail on a stamped manifest. The steps are in the
[saved movement-data procedure](../detail-notes/45-precomputed-shows/README.md#generation-and-required-validation).

## Code quality: `tools/rs/bin/code_quality`

The enforcement of the Code quality rule ([rules.md](rules.md)), the Rust crate `tools/rs/gate` (its crate docs are
its contract; `tools/rs/README.md` "gate"), run through the wrapper `tools/rs/bin/code_quality`, which builds it into
the checkout's own target under the machine's shared build folder `/private/tmp/moonlight-rs-target`
(`code_quality-trees/<checkout path, + for each />/target`) and runs it from the working directory, inside the repo: a per-file
ratchet over every `.luau` file under `studio/` that git tracks (test files
excluded). `studio/gates/code_quality_baseline.json` records each file's
`--!strict` first line, its literal-string name accesses (`GetAttribute("X")`,
`WaitForChild("X")`, `FindFirstChild`, tags, `.Name == "X"`; comments and
strings don't count), its `luau-lsp analyze` diagnostics on the file's own lines
(Roblox type definitions from `tools/luau/globalTypes.None.d.luau`, a sourcemap
from `rojo sourcemap default.project.json` written once per run; or `too-complex`), its
selene errors and warnings (`selene.toml`: the Roblox standard library in
`roblox.yml` plus the rule's deprecated globals in `moonlight.yml`) and its
StyLua check hunks (`stylua.toml`, check mode only). It fails a file missing
from the baseline (a new file must be strict), a strict file that isn't, any
count above its baseline, a file that becomes too complex to typecheck, and a
missing tool (`brew install luau selene stylua`). `--self-test` checks the
counter and the strict check on fixtures.

A migrated or new file is recorded by the landing: `tools/land.sh` runs the gate as `tools/rs/bin/code_quality --rebaseline`
and commits the baseline on the branch when it changed (docs/BUILDER.md "Heavy runs" item 2).

The gate itself is `tools/rs/bin/code_quality` with no arguments, and `--full` measures every file without the cache.
Both are heavy runs: a Bash `run_in_background` job with a log (docs/BUILDER.md "Heavy runs"); `--self-test` is quick.

Counts only go down and `strict` only goes from false to true: a count that
rose keeps its old value and fails. Nobody runs `--allow-raise`: only the user
can accept a raise, and the hook denies the flag ([rules.md](rules.md) "No
working around the gate"). Regenerate `roblox.yml` (`selene generate-roblox-std`) only in
its own commit with a rebaseline, since a new API dump moves the selene counts.

- **Analyze in batches (the user, 2026-11-01).** "I want the lock to compass a batch for parallelism rather than
  waste trying to pipeline one script at a time." The gate's analyze step runs one `luau-lsp analyze` process per
  batch of files, each holding one slot of the machine pool, with a few batches per slot for load balance. Attribution
  is unchanged: a sentinel file after each file ends its block of output, and each file is charged only the
  diagnostics on its own lines in its own block, exactly as when analyzed alone (too-complex per file, a mirror charged
  to its own entry). A batch that times out or can't be split is analyzed file by file. Thresholds, the file list and
  the baseline are unchanged; `--per-file` and `--dump-analyze <out.json>` compare the two paths on one commit.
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
  moves the hook's protected paths ([rules.md](rules.md) "Hooks") to the Rust gate's files. Faster algorithms and runtime inside the
  runner are in scope ([rules.md](rules.md) "Tooling is Rust", the user's 2026-11-11 scope line) as long as the output stays byte-identical;
  any change to the checks, counts, thresholds, file list, ratchet or baseline is still tampering.
  **Changing the gate's own code** (`tools/rs/gate/`, its wrapper, which the hooks protect from every agent): b4 writes the
  change as a diff outside the tree with its parity evidence (a full and an incremental run byte-identical on five main
  shas, plus the change's own test); the director reviews it and puts it to the user; the user applies and commits it
  (`! git apply <diff> && git commit ...` in a worktree). No agent unprotects the gate's files.

## Snapshots: prove two builds are the same

Gates call `Snapshot.rows` and `Snapshot.diff` in Studio, so only numbers and
changed lines leave Studio; a snapshot's full text is never exported (the
user, 2026-10-28: it is wasteful).

```lua
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
return S.rows(workspace.Dalbit.Building, false, require(game.ServerStorage.DalbitBuild:Clone().Kit).Building)
-- on a mismatch, against the old Building's backup in ServerStorage:
-- return S.diff(game.ServerStorage.<backup>, workspace.Dalbit.Building, false, nil, require(game.ServerStorage.DalbitBuild:Clone().Kit).Building)
```

```lua
-- the slice: reference built by the backup modules, candidate by the current ones
local S = require(game.ServerStorage.DalbitBuild:Clone().Snapshot)
local a, b = Instance.new("Folder"), Instance.new("Folder")
require(game.ServerStorage.DalbitBuild_<backup>:Clone().Build).slice(a)
require(game.ServerStorage.DalbitBuild:Clone().Build).slice(b)
return S.diff(a, b, false)
```

The tables in `studio/snapshots/`, each written byte for byte from the Studio
return (current totals in [`docs/STATE.md`](../STATE.md)):

- `building.sums`: `rows(Workspace.Dalbit.Building, false, require(game.ServerStorage.DalbitBuild:Clone().Kit).Building)`; a row per system,
  zone and Props folder; retaken at each Building swap.
- `context.sums`: `rows(Workspace.DalbitContext, true)`; a row per tower,
  `OwnTower` and `Taxis`.
- `vertical-slice.sums`: `rows(<an unparented Build.slice>, false)`, what
  `Build.slice` must reproduce (the `VerticalSlice` folder is no longer in
  the place).

### `rows` and `diff`

- `Snapshot.rows(root, modelRows)` returns one row per key, in key order,
  then the total row; an optional last argument, the building frame
  (Kit.Building), reads the rows in the Building's own frame:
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
  `b`, row by row; an optional last argument, the building frame
  (Kit.Building), reads the rows in the Building's own frame:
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
  modules (`ServerStorage.DalbitBuild_*`, kept until the phase gate passes)
  and diff the new slice against it.

### What a snapshot line holds

`Snapshot.take(root)` writes one line per BasePart, per Light and per audio
instance under root, without names (so repeated names and hierarchy don't
matter), sorted by the full line text:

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
- Numbers are `%.3f` (0.001); `-0.000` is written `0.000`. Colours are
  `floor(c * 255 + 0.5)`.
- The last line is `count <n> checksum <sum>`; sum is the rolling checksum
  (`sum = (sum * 31 + byte) % 1000000007`) over every byte before that line
  (each body line ends in `\n`).

The field list is a superset of the kit-lock brief's (it adds Shape,
Reflectance, CanTouch, CastShadow and UsePartColor). It cannot see union
geometry (only the bounding box), names, hierarchy, scripts or the Lighting
service; check those separately (the kit-lock session compared a names +
class + PrimaryPart tree of both builds and the SeatResponse source).

### Seoul's trial diff: `SeoulFingerprint` and the plan diff

For a Seoul section `SeoulFingerprint` covers the trial diff's blind spot.
`S.diff(live, kit, false)` runs too, and `SeoulFingerprint.compare` of the same
two sections adds, per node: ClassName, Name, the Snapshot line, Locked, sorted
tags, sorted attributes with their types, and for each class what Snapshot doesn't
read: a part's TopSurface, BottomSurface, AudioCanCollide, CanQuery and PivotOffset; a
SpawnLocation's Duration; a Seat's Disabled; a light's Enabled; a Model's ModelStreamingMode and PrimaryPart; an
Attachment's position and orientation; every Beam and ParticleEmitter field a
constructor sets, with a Beam's attachments; a SurfaceGui, TextLabel and text
constraint's fields; a Frame's size, position and background transparency; a
ProximityPrompt's text, range and RequiresLineOfSight; an ObjectValue's target; a Wire's
ends; a Script's Enabled, RunContext and Source; a ModuleScript's Source (the full list is the module's `FIELDS`). A reference is written by its target's path
and values. A class or value it can't read never passes as equal: it marks its
unit changed and names itself in `unknownClasses`, and `SeoulGraft` then lists it
in `gapUnits`. The root's section versions sit above the section, so no section's
print reads them. It compares only the properties `FIELDS` names, so a constructor
that starts setting a new property adds it there.

A whole-section comparison is read-only and can run at any time outside Play and
between the holder's writes: build the section unparented and run
`SeoulGraft.plan(live, kit, deps)` ([build.md](build.md), call 2), then read
`plan.counts` and `plan.paths`. Nothing moves until `apply`. Destroy the kit after.

The review artefact for the generated `SeoulPlan*` pages is the decoded plan diff,
`python3 studio/context/seoul_plan_diff.py <old-sha> <new-sha> [--section NAME]
[--rows] [--chunks]`, not the page diff, which is mostly encoding noise. It reads
the commits without a checkout and reports rows, chunks, lights and models per
section, and it ends with what no plan diff can see: constructor, Kit and sound
changes. A swap's expected list comes from it.

### Tracing a snapshot diff to constants (kit-lock Gate B)

Build into unparented folders from a fresh clone, overriding constants on the
required `Plan` / `Kit` tables before each `Build.slice` call: all old values
(must equal the old reference), all new values, each group alone, and all new
values minus each group. Read the removed and added lines from
`Snapshot.diff` (the old build as `a`). A line removed or added in the full
diff depends on group g when it changes with g alone (removed lines) or
disappears when only g is reverted (added lines). Every changed line must
depend on at least one changed group.

Phase 3's VENT trace used the same method on the slice terrace grill: the new
kit with `VENT_Z` and `VENT_T` overridden back reproduced the old slice and
`building.txt` exactly; each of the four changed vent lines changed with
`VENT_Z` alone, `VENT_T` alone or both; the same was then done for
`VENT_BRASS`. The candidate went to the director before `vertical-slice.txt`
was re-baselined.

**Tracing a light change** (phase 5b): index both builds' lines by instance
(a part by its name, a light by `<type> < <parent name>`), then count the
lines each tag adds or removes; every changed line must belong to an
intended fixture or part. The script was that session's `gate_trace.luau`
(copied snapshot line functions, test tooling only).

## Structural lock: `studio/gates/locks.luau`

The fixed architecture people walk on, lean on or look through is locked:
floors, slabs, columns, walls, façades, glass and guards, stairs, the core,
every context tower and `OwnTower`. `Locked` stops the Studio editor
selecting or dragging a part in the viewport; scripts are unaffected (the
swing doors, the strips and the taxis move by CFrame). Anything that opens or
moves, gives light or sound, or is furniture, fittings or props stays
editable; "opens or moves" means the moving or lit part itself, not its fixed
mount. Everything under `Workspace.DalbitSeoul` is locked, lights included,
because it's generated: a hand edit is lost at the next regeneration, and an
unlocked part outlines the whole model on hover. Lights outside DalbitSeoul
keep the normal rule. Lock cases are the builder's
call by this rule ("Please stop also asking for roblox part lock, that's trivial"),
recorded in DECISIONS.

- **One rule, in the Kit.** `Kit.structural(target)` marks target and every
  BasePart under it with the attribute named `Kit.STRUCTURAL`, sets
  `Locked`, and errors on a part that is not anchored. The structural
  constructors call it at build time, so every rebuild and swap stays
  locked; nothing is locked by default. Every new structural piece calls it.
- **The gate** (Edit mode, read-only). For every BasePart under
  `Workspace.Dalbit.Building` and `Workspace.DalbitContext` it reports the
  structural parts and how many are Locked and Anchored (pass: all), and the
  non-structural parts that are Locked (pass: 0). It names the first
  failures, and a root with no structural parts fails. It reads the
  attribute name from the Kit and keeps no list of its own. To gate sibling
  builds, pass their folders: `PlayKitLocks.locks({ roots })` (the reply is JSON
  `{ verdict, roots }`). It runs with the snapshot gates.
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

## Joints and coplanar faces: `studio/gates/joints.luau`

The rules are the "Joints" and "No z-fighting" process rules in
[`BUILDER.md`](../BUILDER.md): linear members that meet build through the Kit
joint helper and pass this gate, and no two parts share a face plane where
both show. The gate also flags coplanar overlapping faces. It runs with the
snapshot gates (Edit mode, read-only); `_G.gateRoots` gates sibling builds (the locks gate takes
its roots as an argument instead). What it counts, its tolerances and its exemptions are in
the script's header; each exemption is also a row in DECISIONS (5j). Brief:
`docs/prompts/12-joints.md`. An accepted coplanar row (`ACCEPT_COPLANAR`) can
be scoped to faces facing down (`down = true`: undersides on a floor or over a
sealed slot). A pair that shows but whose Build fix waits for a MOONLIGHT turn
gets a row whose reason starts `SHOWS, held`, so main's gate stays green; the
commit with the fix takes the row off (DECISIONS j0).

On 5o's place run it gates the Building only, offline (no long non-yielding
run in Studio, the user, 2026-10-30); the district, the Sky Garden, the
towers from the ground and the lifts are not gated (DECISIONS 5o-29).

Offline: `python3 studio/gates/tests/joints_mock_test.py` (from the repo root,
a few seconds) builds `Build.building` on `build_mock_test`'s mock and runs
`joints.luau` on it, printing the gate's report and the joint offenders grouped
by kind and name pair; it exits nonzero on a FAIL. Both scripts take their
source list from `build_mock_test.py`'s `bundle()`; details in the header of
`studio/gates/tests/joints_mock_test.luau`.

Every bound in `Kit.Joint.audit` and `Kit.Joint.coplanar` reads with
`Kit.Joint.rounding`'s slack, a float32 rounding of the records' largest
coordinate, so the gate gives one verdict on any building frame and on the mock
(float64) as on Studio (float32); `joints_test` section 8g pins it. The current
numbers, which match Studio's float32 reading of the unturned Building: members
3962, corner 1169, gaps filled by another part 1600, and 16 accepted booster
tenon pairs.

## 5o offline harnesses

In the repo, run from the repo root:

- `luau studio/context/tests/district.luau -a "$(cat studio/build/Kit.luau)" "$(cat
  studio/context/District.luau)" "$(cat studio/context/DistrictSound.luau)" "$(cat
  studio/sound/client/StreetSoundNames.luau)"`: District.build on stand-ins (the
  ground: 10,147 parts, 388 lights, 73 models, chunks at most D.chunk, every
  part within GROUND_Z - 20 .. + 100, the signal lamps unlocked and tagged,
  the day-night tags), and the street's sound; ends
  `ALL PASS`. It does not run Shophouse or Traffic.
- `tools/rs/bin/mockrun boutique` (6c1; the suite `studio/context/tests/boutique.sh`): the MOONLIGHT boutique's
  interior (Shops' boutique) on build_mock_test's mock in the volume
  Shophouse's marketFront gives it, its display anchors (a wall vitrine's
  levels, a flair group's row, indexed per slot, upright) and SHOP prompts,
  and `studio/gates/joints.luau` on it; ends `5 passed, 0 failed`.
- `python3 studio/context/tests/district_counts.py [region or kind ...]`
  (6c1): District.build with every DalbitContext module on build_mock_test's
  mock; parts and lights for the district, each region model, and each child
  of the regions asked for (a model name such as `Block_DALBIT`, or a SHOPS
  kind). Run it in two checkouts and diff the output to find the models a
  change touches before a district swap.
- `luau studio/context/tests/carmodel.luau`: CarModel against
  `district_plan.py --car-samples` and the signal schedule (36 passed).
- `luau studio/lifts/tests/run.luau`: Dispatch (24 passed, a soak among them).
- `luau studio/lifts/tests/lifts.luau`: the cars' geometry and ride times
  (6 passed, the lobby front spots and the butted car leaves among them).
- `luau studio/lifts/tests/rumble.luau`: the ride's camera rumble (5 passed:
  zero outside the ride, bounded, continuous at 60 Hz, a far ride stronger
  than the hop, the jolt and the settle in place).
- `luau studio/lifts/tests/service.luau` (brief 22 B1): the service lift's pure
  parts, its doors, car, banks and tray rack (10 passed).
- `python3 studio/lifts/tests/liftbuild.py`: the lifts built on build_mock_test's
  mock (the passenger cars, the service car and their landings), the service
  car's checks and `studio/gates/joints.luau` on `Workspace.DalbitLifts`, the
  service car's gates shut and raised (8 passed).
- `python3 studio/lifts/tests/runtime.py`: `Lifts.start` and `ServiceLift` on the
  mock: the service lift's round trip (load at 151, ride, Arrived and unload
  at 150) and a passenger hall call; the riders standing in the car before
  its doors open (b26-16); a stand-in player's rides (the destination an added
  focus, the doors shut till their Loaded for that ride, a stale one ignored,
  ArrivalLoadMax with none, b26-18); then `LiftClient` on the same world for
  one local player: the service doors rising only where the car stands open
  (landing leaves by LiftFloor, car gates by LiftServes, halfway through an
  opening, shut while riding), the HUD's floor buttons from the car's Floors,
  the displays and LEDs, and its Loaded (158 passed).
- `python3 studio/gates/tests/joints_mock_test.py`: `studio/gates/joints.luau`
  on the Building built on build_mock_test's mock (the Building only; the
  other families have no harness).

In session scratchpads (not kept: the scratchpad goes with its session).
**Proposed**: move each into the repo as a test with its runner, the context
and district ones into `studio/context/tests/`:

- b1's step G mock
  (`/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3d80ea50-b050-4dc0-9a2b-c0415608037d/scratchpad/b5o/run.sh <repo>`):
  the real Kit and every DalbitContext module on count-b's Roblox mock,
  extended with Clone, IsDescendantOf, CFrame Inverse and task.spawn; runs
  Build5o's builds, swaps (the largest write, the backups, the lobby paths)
  and settings. Beside it in that scratchpad: the buildings and shops
  (`count-b/run.sh`, `count-e/integ.sh`: 59,383 parts), the Sky Garden
  (`sg/run.sh`: needs a CollectionService stub since b3's day tags), the
  traffic (`count-traffic/run.sh`: 1,623 parts) and the towers' seeded count
  (`count/run.sh`: needs DistrictPlan and Kit.Detail's JOINT_ASPECT and
  COPLANAR_SET in its stub Kit, or the mock instead).

## Walkability gate in Play mode

Pathfinding to every exported target, from the arrival point of its floor,
at the NPCs' own walk radius with `AgentHeight = AVATAR_H`
(`AgentCanJump = false`): the gate judges the building at the size of the
NPCs that walk it (the user, brief 66 answer 24).

- **The radius** is the runtime's rule, read from Kit and never copied:
  `Kit.Npc.AgentRadiusUmbra` for a target in a narrow venue
  (`Kit.Npc.NarrowVenues`; UMBRA, its room `Kit.umbraPlate()`, so every
  UMBRA target, seats, bar, library and inside doors alike), and
  `Kit.Npc.AgentRadius` everywhere else. Each row reports the radius probed
  as its last field.
- **Why not `width / 2`:** Roblox's navmesh is a world-axis grid of 4-stud
  voxels. On a building turned off the world axes (Kit.Building's yaw) a
  passage crosses the grid at an angle and loses about 2 to 3 studs of usable
  width, so a radius of half the plan width measures the grid, not the room.
  Each target's width (`Plan.TARGETS`) stays in the report as information;
  the layout's widths are checked by `plans/render_plan.py`'s frame-invariant
  checks. No target's NPC radius is larger than its half width, so the bar
  holds on an unturned building too.
- **Judged as the NPCs walk:** each target goes through the walks' own rule
  (required read-only from DalbitNpcs): a plan at its radius, then the
  narrow retry at `Kit.Npc.AgentRadiusUmbra` (`NpcPlan.plan`,
  `NpcPlan.retryRadius`), then the way (`NpcPlan.way` at `END_TOLERANCE`,
  with `NpcCast.legQueries`). A plan ending within `END_TOLERANCE` of the goal
  is `ok` (or `narrow` at the retry's radius). A short plan whose end is a
  stand point (on the goal's floor, within the leg's reach, its leg in clear)
  reads `leg`. Otherwise the stand search runs (`NpcPlan.finalLeg`): a stand
  point within half a voxel's diagonal of the goal that a plan reaches within
  `END_TOLERANCE`, with a clear straight leg in, reads `leg`. With none, the
  target is a `FAIL`: the walk follows the short path as far as it goes.
  Rows read `ok`, `narrow`, `leg` or `FAIL`, each class counted and listed.
- **Baseline on the turned building** (`Kit.Building` on the move's frame;
  TestPlace2's step 3 replay, 2026-11-12): 334 targets give 330 `ok`,
  3 `narrow`, 1 `leg` and 0 `FAIL`, with both negative controls passing (open
  `ok`, narrowed `FAIL`). The narrow ones: the restroom S vanity, the service
  bar behind and the club lounge sofa group. The leg: the private-room table
  at 2.12. A run's bar is 0 `FAIL` beyond this baseline, with both controls
  behaving.
- **Runtime scripts off for speed** (gust-room, 2026-11-13: 179 of 334 targets in 40 minutes with NPCs and the
  club running): the gate measures geometry, so a run may disable NPC Life and the club scripts from the start, provided
  every door, lift and bookcase the targets or controls pass is set as the baseline had it, read back, and given
  `Kit.Npc.DoorSettle` before its targets run (gust-room, 2026-11-13: two restroom targets failed unsettled and passed on
  rerun). Stand-ins a test place has and MOONLIGHT lacks (scratch towers) come out for the Play only. It writes partial
  counts as it goes.
- `ComputeAsync` can report `Success` for a goal it cannot reach, ending at
  the barrier in front of it (outside the façade glass, past a portal end).
  Count a target reached only when the last waypoint is within 1 stud of the
  goal (horizontally).
- The navmesh is built from 4-stud voxels, so a passage exactly 12 wide can
  fail at radius 6 (the cross-floor route at the stair turn passes at 5).
  Run controls that must fail (a closed lift, both UMBRA bookcases closed,
  below) to show the gate discriminates at the NPC radius.
- **Negative controls in the gate** (`CONTROLS` in `pathfinding.luau`): the
  main core door, and UMBRA's two doors (the bookcase door from HWA and the
  partition's doorway from ECLIPSE) together. Each is narrowed for the probe
  alone, by blocking parts in its jambs that leave a gap of the control's
  radius (under the 2 × radius a walk needs), from `Plan`'s door and wall
  values. The parts are destroyed straight after, and the gate waits
  `Kit.Npc.DoorSettle` for the navmesh each way. A control's goal must be
  reached with its doors open and must `FAIL` with them narrowed. Otherwise
  the control is a `FAIL` row of its own.
- Targets are found on the floor by a downward ray from 4 above the floor
  level, so the pit (−2) and the VIP ledge (+1) need no z in the export.
- **Swing doors** (the ECLIPSE flush door and the two UMBRA bookcases) close
  at run start. Before the gate, set the attribute `HoldOpen` true on each
  door model and wait `SWING_TIME` plus a margin; the leaves open and stay
  open. The control is **both bookcases closed**: UMBRA has two entrances,
  so closing one still leaves a route; with both closed every UMBRA target
  fails (phase 4: 0 of 40 reached).
- Probe a failure from the NPC radius down to 1 and walk it with an avatar
  before calling it a navmesh limit.
- The navmesh rounds some 4.8 gaps between channel cubes open and others
  shut, so a control path across a channel at radius 3 can detour through
  another gap. Avatars can step through every gap.
- NPCs crossing floors path at radius ≤ 5 (DECISIONS G1).
- No walk test is required in 5c (the user's choice, DECISIONS 5c-2).

Results so far (the accepted navmesh limits are in README §19):

- Phase 3: 138 of 144 pass; the six NoPath are navmesh limits the user
  accepted: the four width-12 hall targets beside the 12.00-wide lanes fail
  only at radius 6, and a dead-end 6.4 aisle at x 136 fails at radius ≥ 3.
- Phase 4: 179 targets, 7 failed, all navmesh limits the user accepted: the
  6 of phase 3 and "north private rooms (front)" (74, 198), width 12, NoPath
  at radius 6 and 5.5, passing at 5, 13.40 built. Controls: lifts and fire
  stair NoPath; lobbies at radius 7 NoPath; the UMBRA doors NoPath at radius
  6, pass at 3; G1 NoPath at 6.
- Phase 5c2: 271 targets (102 main, 169 lower), 13 NoPath: the 6 of phase 3;
  the two targets at ECLIPSE's high-top stools at (156, 113), passing at
  radius 2; and west room 3's five targets at radius 3, passing at 2 (an
  avatar walks in; room 4's identical 8-wide gap between its tables passes).
  The last 7 wait for the director's and the user's acceptance (DECISIONS
  5c2).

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

## Audio checks in Play mode

Put an AudioListener on the camera, wire it to an AudioAnalyzer and read
`RmsLevel` (averaged over 2–3 s); wire a second analyzer off the AudioPlayer
to normalise by the track's own level (listener/source). To hear one sound
alone, set the other players' Volume to 0 on the client (local, not
replicated; restart Play after).

## Persistent streaming check in Play mode

`Workspace.StreamingEnabled` is on, so on the client count the BaseParts
under `workspace.DalbitContext` and compare with the snapshot's count in
`studio/snapshots/context.sums`: every Persistent model streams to every
client. With 5o's build in the place, count the Persistent models only (the
towers, the own tower and the taxis): the Sky Garden's and the district's
sub-models are Atomic and stream in near the player (README §20). Check the
snapshots again after Play.
