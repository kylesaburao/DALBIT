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

## Generation and required validation

Commands run from the repository root with `luau` and `stylua` on PATH:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py --check
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s docs/detail-notes/45-precomputed-shows/tools -p 'test_*.py'
python3 studio/club/tests/prepared_freshness.py
```

`--oracle-first` is an explicit experiment-only extraction of the complete saved
first-song oracle. Default/check modes do not require it. Full generation uses `generate_numerics.py` without staging flags, followed by
`generate_numerics.py --check`. Normal generation calls the authoritative offline
compiler and extracts only scene numerics, one track at a time. It never writes
complete cue/window/room artifacts or prepares work during client/server startup.

`studio/club/tests/prepared_freshness.py` declares its command in its header, so
existing `studio/gates/run_suites.py` discovery makes publish freshness required.
It invokes the narrow generator's full `--check`, without a staging bypass:

```sh
python3 studio/gates/run_suites.py --only prepared_freshness
```

The full suite correctly fails for a first-song experiment. Its inventory follows
the actual saved scene-stage contract, not the complete oracle's room/forced-cue
inventory. Expected scene IDs come from the authoritative `EclipseShow.config`
scene/spec membership, excluding BASELINE and plain non-spec scenes. Coverage
comes from evaluated Kit and `VenueLists.keys`, separately per venue: current
Hanmadang34 and ECLIPSE10 venue/track pairs. Runtime inputs such as current time,
comfort, Instances and baseline levels are not saved.

`tools/numerics_manifest.json` records schema/kind/input identity, exact key and
scene-stage inventory, analysis revision/duration, canonical dependency hashes
and each output's SHA-256/byte count. `--check` rejects stale compiler/Kit/plan/
generator inputs, missing keys/stages, incompatible kind/versions and missing or
modified generated files. Exact directory validation rejects unlisted files,
subdirectories and symlinks, counts every mapped source byte, and never deletes
obsolete modules. Regeneration with obsolete entries fails and requests an
explicit safe migration. Generated sinks, Git HEAD and unrelated documentation
are excluded from the digest. No full source hash runs on clients.

A reviewed emitter/checker-only change can use `generate_numerics.py --from-saved`:
it first verifies the exact saved directory and all hashes, permits changed
inputs only in the three Python emitter helpers, and requires current evaluated
coverage to match. It then re-emits the verified scene numerics through the same
serializer/interner with zero expensive preparation calls. Any Luau/compiler,
Kit, plan or other input change rejects this path and requires ordinary
generation. It updates fingerprints reproducibly; manifests are never hand-edited.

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
ECLIPSE's existing force reader uses `Kit.ClubLife.Show.ForceScene`; Hanmadang's
current `VenueRigSession` passes nil for force, so forced API parity does not
establish a stadium UI control. No Studio run or live acceptance has been
performed by the exporter.
