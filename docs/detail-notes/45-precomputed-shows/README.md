# Prepared show package

The offline exporter calls `VenueTrack.prepare` with the production venue adapters.
The authoritative show compiler and movement families own every choreography
calculation. The exporter only saves their plain data; it never implements a
second planner. `PreparedTrackTypes.SchemaVersion` and `InputVersion` define the
runtime compatibility boundary. Runtime baseline readers, cursors and mutable
playback buffers are bound by the loader rather than saved.

Run these from the repository root with `luau` and `stylua` on PATH:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate.py --first
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate.py --check --first
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s docs/detail-notes/45-precomputed-shows/tools -p 'test_*.py'
```

The first-slice command saves the complete Hanmadang
`StadiumBigRoomHouseD` track, including forced scenes and both supported motion
preferences. It is a staging checkpoint. Publish validation uses `--check`
without `--first` and rejects a first-slice package. After the first complete
song's parity passes, the builder releases full generation:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate.py
PYTHONDONTWRITEBYTECODE=1 python3 docs/detail-notes/45-precomputed-shows/tools/generate.py --check
```

Coverage comes from evaluated Kit and `VenueLists.keys`, separately per venue.
Each venue's authored `Show.Flash.MaxRate` is saved with reduced motion off and
on. The current repertoire has 34 Hanmadang and 10 ECLIPSE venue/track pairs.
The exporter uses the production `VenueBeams` overrides, each venue's
manifest and room builders, the track analyses, set membership and cue inputs.
It uses the existing `luau_bundle.py` source transport and temporary studio
mirror, with `KitShim` and the existing Roblox offline host.

`tools/prepared_manifest.json` records the exact compiler/input dependency
SHA-256 digest, per-file dependency hashes, evaluated keys and policies, track
analysis revisions, generated module byte counts and hashes. Dependency coverage
includes all show family/compiler files, transitive relative imports of venue
adapters and preparation types, Kit's actual source files, both generated plans,
the offline host and the exporter/source transport. Generated sinks, Git HEAD
and unrelated documentation are excluded. `--check` verifies this input digest,
current key/policy coverage, complete shipped track inventory and every saved
module's bytes. It does not run expensive whole-song preparation or hash sources
on clients. Missing, stale or modified data fails with a regeneration diagnostic.

Finite numbers are written with 17 significant decimal digits, including signed
zero. Intentional positive/negative infinity sentinels are transported explicitly
and emitted as `math.huge`/`-math.huge`; NaN and non-data values are rejected.
No number is clamped or rounded to a display precision.

Generated modules are ordinary files under the existing
`studio/club/client/PreparedData` mapping. `Index.get(venueId, trackKey)` selects a
statically required typed payload; `Index.supported` checks saved coverage.
Selecting a module on demand does not avoid replication of ModuleScript source.
There are no assets, HTTP requests, symlinks or project mapping changes.

## Required freshness suite and candidate checks

`studio/club/tests/prepared_freshness.py` declares its command in its header, so
normal `run_suites.py` discovery runs full publish freshness. It invokes
`generate.py --check` without a staging bypass. The full required suite therefore
fails until every shipped key and policy/forced-scene variant is present and
current. The standalone `--check --first` remains a local staging check.

```sh
python3 studio/club/tests/prepared_freshness.py
python3 studio/gates/run_suites.py --only prepared_freshness
```

The manifest records each track's actual ordinary policies, configured head
scenes, saved forced-head scenes and forced-room policies, along with schema and
input versions. Validation rejects missing or extra variants. Every generated
file hash is checked; edits/removals of payload contents cannot pass using a
saved manifest. The input digest is calculated from compiler/Kit/plan/generator
sources, never from Git HEAD or unrelated documentation.

For source integration, the builder first combines the exact reviewed runtime,
family, exporter and parity commits in its isolated candidate. It then runs the
commands above and the existing prepared/runtime parity suites appropriate to
that final schema. The required code-quality/full-suite runs and controlled
served-checkout movement remain the builder/director's work. This document
records commands; it does not authorize moving a served checkout or starting a
Studio run.

A fresh offline first-load measurement, including first Index require, payload
parsing and immutable-table freezing, can use this exact command. It makes only
a temporary mirror and does not prepare choreography:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 - <<'PY'
from pathlib import Path
import subprocess, sys, tempfile
sys.path.insert(0, str(Path('studio/gates').resolve()))
import luau_bundle
with tempfile.TemporaryDirectory(prefix='prepared-cold-') as root:
    runner = Path(luau_bundle.mirror(root, 'studio/club/tests/PreparedInspect.luau'))
    runner.write_text(Path('docs/detail-notes/45-precomputed-shows/tools/inspect_first.luau').read_text())
    raise SystemExit(subprocess.run(['luau', str(runner)]).returncode)
PY
```

The diagnostic names the complete first-song schema and its largest draft
family module. If a final subset schema changes those paths, use the final
runtime owner's equivalent fresh-process harness; do not treat the full-data
oracle's timing as the subset's timing.

The complete draft oracle is preserved read-only at
`/private/tmp/moonlight-prepared-oracle-45-a87f1c81`, including its full studio
source mirror, exporter tools, manifest and `SNAPSHOT.json`. Its98 modules total
30,738,826 source bytes. It is behavioral evidence, not the chosen shipping
payload. Lazy require does not avoid replication of these sources.

## Minimal released Play smoke recipe

A fresh Play runner, after the director's released source move, should record
server-confirmed arrival and current rig identity. Start timing before the first
runtime loader/Index require, then separately time first selection and a new
session's re-entry. Count expensive planning calls; do not add FPS/frame-time
instrumentation. Check the following without rebuilding geometry:

1. Enter Hanmadang while the real current track is part-way through. Read the
   music player's `SoundNames.Attr.Track` and song time, and verify all168 current
   heads and the room bind at that time. Select/advance to the actual next track;
   verify its data selection and fresh event cursors.
2. Seek both forward and backward across a cue/transition boundary. Toggle the
   local player's `Kit.House.ReduceMotion` false/true/false and verify the authored
   flash cap remains `venue.Show.Flash.MaxRate`; full and calm state must not leak.
3. Force one scene through ECLIPSE's existing player attribute reader,
   `Kit.ClubLife.Show.ForceScene`, with a value from `ShowNames.SceneId`; clear it
   afterward. ECLIPSE's `RaveRigCones` reads this input. Hanmadang's current
   `VenueRigSession` passes nil for forced scene, so a stadium forced API parity
   result does not establish a stadium UI control. Any temporary stadium input
   probe requires the released runner's explicit scope and cleanup.
4. Stream the rig out and re-enter during the same song, then re-enter after a
   track change. Confirm a new playback session binds the saved immutable data
   and live baseline source, without a repertoire warm-up or stale cursor state.
5. In a separate fresh Play fixture, set Workspace's
   `EclipseShowNames.Attr.NoData` to one real track key before startup. The
   intentionally withheld analysis must follow the explicit warned BASELINE
   path. Clear this attribute afterward; it is read once at session startup.

Record warnings and supported/unsupported selection paths explicitly. Stop Play,
remove every temporary probe/attribute and leave Edit mode. This is a source-only
recipe; no Studio acceptance is claimed by the exporter.

The freshness inventory currently describes `PreparedTrackTypes.PreparedTrack`.
The CPU-versus-size experiment has not chosen its final saved-stage boundary.
If that contract narrows to selected expensive stages, the exporter and required
validator must name those actual stages, families and policies together; the
validator must not require unused full-song tables solely to preserve this draft
inventory.
