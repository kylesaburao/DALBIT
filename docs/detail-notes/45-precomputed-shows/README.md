# Saved scene numerics

The measured saved boundary is `PreparedSceneData.TrackNumerics`:
`kind = "scene-numerics"`, explicit schema/input versions, venue/key,
duration/analysis revision, and every configured family's `SceneData` keyed by
scene ID. The authoritative families still own every numerical formula.
`VenueTrack.compileNumerics` binds those saved scene constants while retaining
the existing cue, transition and room compiler. Runtime playback state and live
BASELINE readers remain session-local. Scene constants are shared by all comfort
policies; there is no separate saved room/policy/cue package.

The production folder is `PreparedNumerics`; its `Index.get(venueId, key)`
returns `TrackNumerics?`, selected through the `PreparedTracks` facade. Production
`RaveRigVenue` supplies `deps.numerics`; it does not require the complete
`PreparedData` oracle. That full artifact is behavioral evidence and must not be
included in the shipped source selection.

## Stage and fixture changes: required update procedure

This procedure applies to **both ECLIPSE and Hanmadang**. The geometry owner
updates the built stage/rig and its exported inputs; the shared show owner owns
numerical preparation and validation; the integration owner generates the final
package after those inputs are combined. One agent may hold more than one role.

### Decide what changed

| Change | Agent action |
|---|---|
| Stage/pit/floor elevation or footprint, target position, aiming-zone bounds, fixture placement/orientation, rest pose, capability or movement limit | Update the authoritative geometry and exported manifest inputs, then regenerate movement numerics. Reconcile the actual built rig with those inputs. |
| Movement-family formulas, scene parameters, tempo/beat analysis, seed derivation, venue beam overrides, track membership or relevant Kit values | Regenerate using the authoritative compiler and current venue lists. Check affected normal, reduced-motion and forced outputs. |
| Code, tools, cosmetic geometry/material, runtime-only control or Kit value the compiler doesn't read | No regeneration (docs/DECISIONS.md "Regenerate only on show changes"). `prepared_freshness` still runs on a Kit change and passes; separately check any changed obstruction or visible beam clearance. A failure names the changed show data file or Kit read: regenerate. A venue's `Beams` fields other than `HeadRange` and `HeadTiltMax` are runtime-only: the compile doesn't read them. |

ECLIPSE inputs include `studio/build/Plan.luau`, its plan sources, Kit, the
`Build/ClubRig*` construction and `studio/club/client/EclipseManifest.luau` /
`EclipseRoom.luau`. Hanmadang inputs include the `studio/context/seoul_stadium*`
and `seoul_production*` generators, the exported
`studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau`, Kit, and
`SeoulManifest.luau` / `SeoulRoom.luau`. `VenueHeadLimits` applies the venue overrides the compile reads, `HeadRange` and `HeadTiltMax`.
Use each area's existing plan export/build procedure; generated plan files are
outputs, not editing surfaces.

### Update, regenerate and deliver

1. **Reconcile the inputs.** Record the affected venue, fixture IDs/bindings,
   transforms, limits and target zones. Change their owning generator/Kit source
   and export the final geometry/show plans. Preserve functional bindings, tags
   and moving hierarchies, or update their consumers together. Studio-only moves
   must be represented in these sources before a durable delivery: the offline
   compiler cannot discover an unexported change in the live place.
2. **Regenerate once on the integrated inputs.** In an isolated worktree, run the
   full `generate_numerics.py --plain` command below, then
   `tools/rs/bin/numerics check --plain`. Generate
   coverage from current Kit/venue lists and configured scenes for both venues;
   do not use a fixed historical song/fixture count as the expected inventory.
   Commit the complete `studio/club/client/PreparedNumerics/` output and
   `tools/numerics_manifest.json` with the changed inputs. Keep numerical formulas
   in their existing family/compiler owners. Generated modules/manifests are
   never hand-edited. Geometry or calculation changes require ordinary generation;
   `--from-saved` is only for the restricted emitter-only case described below.
3. **Resolve a blocked generation explicitly.** Content-shared module names may
   change when inputs change. If the generator reports obsolete mapped files,
   have the director arrange the approved migration under
   [Rojo's deletion/rename rules](../../ops/rojo.md#rojo-quirks-the-user-2026-10-31).
   Keep delivery blocked until the actual directory inventory passes. Editing
   hashes or leaving obsolete payloads mapped does not resolve stale data.
4. **Validate the final candidate.** Run the generation/check commands below and
   the focused suites:

   ```sh
   tools/rs/bin/run_suites --only prepared --only venue_wire --only rave_show
   ```

   Compare saved-data outputs with the authoritative compiler for affected
   fixtures/scenes, cue and transition boundaries, full/reduced motion, forced
   scenes, seeks and fresh sessions. Keep live BASELINE inputs and mutable cursors
   session-local. Update legitimate geometry-dependent test expectations to the
   new plan while preserving these assertions. Require zero expensive family
   preparation calls on the shipped path. If a new input/dependency is introduced,
   extend the generator's dependency/coverage discovery and invalidation checks, and
   list a new show data file in `tools/show_inputs.txt` and in `prepared_freshness.sh`.
   Run the repository's normal final integration/quality checks once as required
   by the build workflow; preserve valid results when later inputs are unchanged.
5. **Deliver matching geometry and data.** Through the existing director/build
   workflow, verify that the actual rig's bindings, pivot transforms and target
   geometry match the exported manifest. Freshness hashes verify repository
   inputs, not live Studio geometry. A geometry rebuild without regenerated data,
   or regenerated data without its matching built rig, is incomplete. Use one
   released, focused Play check for affected current/next playback, seek, comfort
   and session re-entry; exercise existing forced controls where applicable.
   Report first-load/preparation cost, generated bytes and any unobserved items;
   keep natural arrival timing distinct. Stop once the scoped checks pass or a
   concrete blocker is identified. The user saves/publishes the verified result.

Keep generation offline. Clients select immutable saved scene constants and
construct the lighter per-song cue/transition/room state with the existing
compiler. Reintroducing a whole-playlist warm-up or masking stale shipped data
with expensive fallback would undo this procedure's purpose.

### Reading live playback state

If MCP-required `VenueShows` / `Playlists` state is nil while actual audio or
fixtures are active, confirm state from normal game LocalScript / server Script
context before diagnosing an initialization bug. The delivered evidence records
such an unresolved discrepancy; separate module-cache context remains a
hypothesis. This maintenance procedure does not mark that live check complete.

## Generation and required validation

Commands run from the repository root with `luau` and `stylua` on PATH. A delivery's
final generation and check use the plain forms:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py --plain
tools/rs/bin/numerics check --plain
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s docs/detail-notes/45-precomputed-shows/tools -p 'test_*.py'
sh studio/club/tests/prepared_freshness.sh
```

The package is regenerated only when a show input changes (docs/DECISIONS.md "Regenerate only on show changes"): a
show data file listed in `tools/show_inputs.txt` (the tracks' analysis `Show/TrackData.luau`, ECLIPSE's
`studio/build/Plan.luau`, Hanmadang's `SeoulShowPlan.luau`) or a Kit value the compiler reads (cue maps, tempo, venues
and rig). `generate_numerics.py` writes a digest of every file it reads into the manifest's `dependencies`, a
`sourceDigest` over them and the same value as `Index.luau`'s `SourceDigest`. `numerics check [--plain] [--first]`
compares only the show data files' digests, each current as its raw sha256 or its digest without comments and
whitespace, and the Kit reads path by path; it writes nothing. The other dependencies and the source digest are the
generator's record and aren't compared, so a change to code, Kit's text or the tools needs no regeneration. The
Python's `--check`, `--from-saved` and `--verify-reads` compare every digest raw, so each fails as stale inputs on a
manifest holding comment-blind digests (the committed one does until the next generation) or after a change to any
input; `numerics check` is the check.

Everyday runs leave out `--plain` and use the default in `studio/gates/luau_bundle.py`,
`-O2 --codegen`. `--plain` runs Luau's plain interpreter. Native `%` differs from the
VM's once its operand passes 2^53, so a delivery's final numbers and proofs come from
the plain interpreter, and a difference is caught before anything ships. The manifest
records the mode outside every digest: `numerics check` passes on either and prints a `NOTE`
on native, `numerics check --plain` fails on native.

`generate_numerics.py --verify-reads` is run once when the fingerprint's mechanism
changes, not by a suite, straight after a generation: see below.

`--oracle-first` is an explicit experiment-only extraction of the complete saved
first-song oracle. Default/check modes do not require it. Full generation uses `generate_numerics.py` without staging flags, followed by
`tools/rs/bin/numerics check`. Normal generation calls the authoritative offline
compiler and extracts only scene numerics, one track at a time. It never writes
complete cue/window/room artifacts or prepares work during client/server startup.

`studio/club/tests/prepared_freshness.sh` declares its command in its header and names
the show data files, so `tools/rs/bin/run_suites` discovery selects it for a change to one, to Kit or to the
`numerics` crate. It runs the everyday `tools/rs/bin/numerics check`, without a staging bypass:

```sh
tools/rs/bin/run_suites --only prepared_freshness
```

Any change that could change what ECLIPSE writes also runs `sh studio/club/tests/show/eclipse_proofs.sh <ref>` against its base; a delivery's final run is `sh studio/club/tests/show/eclipse_proofs.sh --plain <ref>`, plain on both sides. `ECLIPSE PROOFS SAME` proves the show core's compile-level values in normal motion are unchanged, with ECLIPSE's flashes through `eclipse_dump`'s `ACCEPTED` lines and Hanmadang's through `flash_probe`; it does not cover reduced motion, forced scenes or the session's write order. Every dump line is laser-free or a laser line, so a change to the lasers alone shows where it lands: the laser lines are `eclipse_dump`'s `LASER_KITSHOW`, `LASER_ROOM`, `LASER_CUES`, `LASER_ONSETS`, `LASER_ACCEPTED`, `LASER_FRAMES` and `LASER_OUTPUT` and `flash_probe`'s `LASER_TRACK` and `LASER_LOOK`; every other line holds no laser value. The flash budget is one for every family (`FlashGuard`), so a laser change can also move the laser-free `ACCEPTED` and `OUTPUT` lines (through the architecture's flash gate and the accepted events) and `flash_probe`'s `TRACK` counts, and it can move both dumps' `ROOMRATE` lines, the room-wide rate over every family's flashes against the cap (`CALMRATE` is the reduced-motion plan's rate against the calm cap). The `NOLASER_` lines (`eclipse_dump`'s `NOLASER_ACCEPTED`, `NOLASER_ROOMRATE` and `NOLASER_OUTPUT`, `flash_probe`'s `NOLASER_TRACK` and `NOLASER_ROOMRATE`) repeat the flash-dependent laser-free lines for the room with no lasers, the guard's plan over every other family's onsets, so a change to the lasers alone leaves them the same; the other laser-free lines may then move only through the shared flash budget. This step is run by hand: no suite runs `eclipse_proofs.sh` in either form, and with no ref it only prints the two dumps and fails when one doesn't reach `DONE`. A change to the rig session also runs `sh studio/club/tests/rave_golden.sh <ref>`: `GOLDEN SAME` proves ECLIPSE's bus fields, rig attributes, writes and warnings are unchanged across its matrix of tracks, staff cues, calm and both handler orders. Blasts aren't in it; ClubBlastsWire is checked in Play. `rave_golden.sh <ref>` runs both dumps at once and compares them as they stream, so neither is written to disk; it takes two slots of the machine pool, and each `eclipse_proofs.sh` dump takes one.

When these two run (the director, 2026-11-06): only when the diff touches code ECLIPSE runs, or its show's data inputs. A stadium-only change skips both, and shows that with a `git diff --name-only` against its base. Each runs once per change, on the final candidate; merging main doesn't repeat them unless the merge brought in code ECLIPSE runs. The full suite and a change that's meant to move ECLIPSE aren't affected.

The full suite correctly fails for a first-song experiment. Its inventory follows
the actual saved scene-stage contract, not the complete oracle's room/forced-cue
inventory. Expected scene IDs come from the authoritative `EclipseShow.config`
scene/spec membership, excluding BASELINE and plain non-spec scenes. Coverage
comes from evaluated Kit and `VenueLists.keys`, separately per venue: current
Hanmadang34 and ECLIPSE10 venue/track pairs. Runtime inputs such as current time,
comfort, Instances and baseline levels are not saved.

`tools/numerics_manifest.json` records schema/kind/input identity, exact key and
scene-stage inventory, analysis revision/duration, canonical dependency hashes,
the Kit values the compiler read and each output's SHA-256/byte count. `numerics check`
rejects a changed show data file, a changed Kit read, missing
keys/stages, incompatible kind/versions and missing or modified generated files.
Exact directory validation rejects unlisted files, subdirectories and symlinks,
counts every mapped source byte, and never deletes obsolete modules. Regeneration
with obsolete entries fails and requests an explicit safe migration. Generated
sinks, Git HEAD and unrelated documentation are excluded from the digest. No full
source hash runs on clients.

The generator hashes every input file whole except Kit's two source files. In their place
`dependencies` holds the virtual key `studio/build/Kit.luau#reads`, the digest of
the evaluated Kit values the compiler reads, listed per path under `kitReads`. An
edit to a Kit value no compile reads, or to a comment, passes `numerics check` with
no regeneration; an edit to one it reads fails, naming the first read path that changed.

Full generation records the reads (`studio/club/tests/KitReads.luau`). After Kit
loads, its dict tables are converted in place, so function upvalues and local
aliases are traced too. A read records every route to the table, since an edit
could later un-share it; iterating a table records its keys in `next` order and
all its values. Tables with a non-string key, a metatable (the Roblox stubs) or no
entries are recorded whole where they are read; Plan's tables are a token, as
Plan is hashed as a file. Kit's freezes are deferred until the conversion, then
applied. Raw `next`/`pairs` on a traced table gets a trap entry that errors when
used, and any write to a Kit table errors. `numerics check` evaluates Kit untraced inside
its coverage run and recomputes each saved path's value.

A read is any access, not only a value that reaches the output, and the compile's
range checks count. The compile checks a venue's `Beams` through `VenueHeadLimits`,
which reads only `HeadRange` and `HeadTiltMax` and aborts on an invalid one. Every
other `Beams` field, such as the stadium pool's `PatchT`, is checked by
`VenueBeams.of` for the runtime and by `studio/club/tests/show/venue_beams.luau`, so
editing one doesn't regenerate and an invalid one fails that suite, not the compile.

A read function has no value to hash, so it hashes its source (`tools/kit_reads.py`):
its `function Kit.x` statement and the top-level locals it names, transitively,
with any top-level statement that could write them and without comments. When that
can't be bounded (no such statement, or a local computed from Kit values), it
hashes the whole Kit text, so any Kit edit fails.

`generate_numerics.py --verify-reads` compiles every track on a Kit pruned to the
saved read paths and compares every module's bytes with the saved package, writing
nothing. A difference means a read the trace missed mattered. It costs a full
compile, so it runs once when the mechanism changes, not in a suite.

A reviewed emitter/checker-only change can use `generate_numerics.py --from-saved`
(on a manifest whose every input is current): it first verifies the exact saved directory and all hashes, permits changed
inputs only in the three Python emitter helpers, and requires current evaluated
coverage to match. It then re-emits the verified scene numerics through the same
serializer/interner with zero expensive preparation calls. Any Luau/compiler,
plan or other input change, or a changed Kit read, rejects this path and requires
ordinary generation. It updates fingerprints reproducibly; manifests are never hand-edited.

Finite numbers use17 significant digits including signed zero; intentional
infinities are explicit `math.huge`/`-math.huge`; NaN/non-data values fail.
Substantial identical family scene records share a typed module only when both
exact content and domain type agree, using the existing offline interner. There
is no numerical codec, lossy sampling or second choreography implementation.
Generated source uses typed records and one typed deep-freeze helper; cold-load
measurements include its work. The formatter is bounded and checked to a stable
StyLua result. Modules are ordinary files under existing mappings; no assets,
HTTP, symlinks, project mapping, geometry or streaming changes are involved.

## Evidence and source integration

The immutable complete oracle is preserved read-only at
`/private/tmp/moonlight-prepared-oracle-45-a87f1c81`, including its studio source,
exporter tools, manifest and `SNAPSHOT.json`. Its98 modules total30,738,826 source
bytes. Production coverage is44 venue/track pairs and704 configured scene stages:
68 exact mapped files total47,823,810 **formatted source bytes**, including all
files in `PreparedNumerics` (no unlisted files). Track modules total43,258,565B;
22 shared family-scene modules4,558,595B; Index/Freeze6,650B. These are source
bytes, not network download size. The first-song experiment was1.56MB in3
modules; its44-times projection was not an upper bound. Lazy require does not
avoid ModuleScript source replication.

The builder combines reviewed family/runtime/exporter/parity commits in its
isolated candidate, generates the released production folder, then runs required
freshness, relevant parity and normal quality/full-suite checks. Only the
builder/director moves a served checkout. The user saves/publishes.

A standalone fresh-process cold source-load/freeze command for the production data is:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 - <<'PY'
from pathlib import Path
import subprocess, sys, tempfile
sys.path.insert(0, str(Path('studio/gates').resolve()))
import luau_bundle
source = '''local started=os.clock()
local Index=require("../client/PreparedNumerics/Index")
local data=Index.get("hanmadang","StadiumBigRoomHouseD")
assert(data~=nil and data.kind=="scene-numerics")
print("COLD_SOURCE_SECONDS",os.clock()-started)
'''
with tempfile.TemporaryDirectory(prefix='numerics-cold-') as root:
    runner=Path(luau_bundle.mirror(root,'studio/club/tests/NumericsCold.luau'))
    runner.write_text(source)
    raise SystemExit(subprocess.run(['luau',str(runner)]).returncode)
PY
```

The parity worker's fresh-process probe additionally measures
`VenueTrack.compileNumerics` and direct first-force work with planning counters.
Those isolated measurements are labeled separately from live arrival.

Use the [single-Play smoke sequence](tools/smoke_ready_sequence.luau), with
its linked server/client probe modules (families source commits `5efe9cce` and
`b9048fda`). The isolated168-head scope explicitly prepares all34 sorted
Hanmadang keys once and yields between them, measuring first code/registry/payload
load, preparation distribution and planning counters against the91.061-second
baseline scope. This is a diagnostic fixture, not a production eager warm-up;
natural-arrival observations remain separate and server-position-confirmed. They use ONE fresh Play runner after the director releases the
final source: server-confirmed player position/current rig, real current/next
track, seek, comfort and re-entry, plus isolated cold-clone load/prepare timings
and counters. NoData is covered offline; no second Play run is needed for it.
ECLIPSE's force reader uses `Kit.ClubLife.Show.ForceScene`; Hanmadang's
`RigStadium` reads the rig model's attribute named the venue's
`Show.ForceScene`, set on that client for a Play check, which is not a stadium
UI control. No Studio run or live acceptance has been
performed by the exporter.
