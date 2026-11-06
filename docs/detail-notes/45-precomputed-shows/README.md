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
