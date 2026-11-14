# Show-control tools

## goldens.py

Writes the golden vectors for the Luau ports of the show core (brief 41 item 7). It imports the archive's Python
reference (`psc`) and writes one `--!strict` fixture module per reference module into
`studio/club/tests/show/fixtures/`: `clock`, `hash`, `geometry`, `motion`, `patterns`, `topology`, `compositor` and
`planner`. Each fixture returns one frozen table of plain data, every input of a case beside the reference's output,
and its header names the Python function each array came from. The fixtures are generated, never hand-edited, and
their headers name no run command, so the suite runner doesn't take them as suites. Two runs write byte-identical
files.

The archive is downloaded data, so its Python never runs from inside `archive/`. Copy `archive/reference/` to a
folder outside the repo and run the generator from the repo root in Python's isolated mode, giving the copy's path:

    cp -R docs/detail-notes/show-control/archive/reference <scratch>/psc-ref
    python3 -I docs/detail-notes/show-control/tools/goldens.py <scratch>/psc-ref

The generator refuses a reference path inside the repo. It reads `archive/examples/hash-golden-vectors.json` in place
(data only) and checks each row against `keyed_u32` before writing it.

The reference's own tests (85) run from the copy the same way, with a short runner outside the copy that puts the
copy on `sys.path` (isolated mode ignores `PYTHONPATH` and the working directory) and calls
`unittest.defaultTestLoader.discover("<copy>/tests", top_level_dir="<copy>/tests")`.

After regenerating, check the fixtures from the repo root:

    stylua --check studio/club/tests/show/fixtures
    luau-lsp analyze --formatter=plain --defs=tools/luau/globalTypes.None.d.luau studio/club/tests/show/fixtures/<name>.luau

## track_analysis.py (the Rust trackanalysis)

The analysis is the Rust crate `tools/rs/trackanalysis` (its crate docs are its contract), a whole port of
`track_analysis.py` with byte-identical outputs and report at each output's hop. Run it from the repo root:

    cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- docs/detail-notes/eclipse-cues/bands docs/detail-notes/eclipse-cues/hall-bands

The second folder, the hall's band logs, adds `studio/club/client/HallTrackData.luau`. `--check` writes nothing and
prints `PASS` or `FAIL` per output against the committed file (exit 1 on a FAIL); `--gaps` adds each track's gap-bin
counts. Each output's hop and gap-fill span are its entry in `tools/rs/trackanalysis/src/config.rs`. The Python script
stays until its deletion is scheduled, since `register_songs.py` still runs it.

Derives each listed track's analysis (brief 41 item 9: beats, downbeats, 32-beat phrases, sections, band energy and
confidence) from its band log and writes `studio/club/client/Show/TrackData.luau`, decoded by
`studio/club/client/Show/TrackCodec.luau`, with an analysis for every listed key that has a log. The listed keys are
every show venue's lists (Kit.ShowVenues[*].Lists, ordered by `studio/club/client/VenueLists.luau`: the default venue
first, then the others by id). It reads the keys by evaluating Kit through `studio/club/tests/show/venuekeys.luau`
(run by `luau` as luau_bundle runs a test), because some lists (Playlists.Hanmadang) are built in code. TrackData is generated, never hand-edited.
The input is a folder of band logs, one `<key>.csv` per track
(`docs/detail-notes/eclipse-cues/tools/recv.py`'s output from the band logger).
The committed TrackData comes from the committed logs in `docs/detail-notes/eclipse-cues/bands`, and its header
records the folder and command of the run that wrote it. Run as above.

It prints, per track, its rows and skipped lines, then the comparison report: the derived BPM against
`Kit.ClubLife.Tempo` (where the track has one) with the fold (half, same or double), the band lag, bar phase, phrase
offset and confidence, the sections, and each cue map drop and break (`Kit.ClubLife.Cues`) against the derived ones, in
seconds. It warns for a key with no log. The method and every constant's reason are in the script's header. Two runs on
the same logs write byte-identical files. After a run, check the outputs from the repo root:

    python3 studio/gates/luau_bundle.py studio/club/tests/show/trackdata.luau kit studio/npc/tests/kit.luau
    luau studio/club/tests/show/trackcodec.luau
    stylua --check studio/club/client/Show/TrackData.luau

`studio/club/tests/show/fixtures/trackkeys.luau` is retired: nothing writes or reads it, and the trackdata test takes
the keys from live Kit.

## register_songs.py

The song registration path's one command (brief 41 item 17; the steps are in `docs/ops/adding-music.md`). Run from the
repo root before the relay starts in TestPlace2:

    python3 -I docs/detail-notes/show-control/tools/register_songs.py [--port N] [--dry-run]

It prints the keys the band logger logs by default (the keys on every show venue's lists, in VenueLists' order, with no
analysis in TrackData), runs `recv.py` into a new scratch folder until the logger's summary arrives, copies each log
with no lost batch into `docs/detail-notes/eclipse-cues/bands` and runs `track_analysis.py` on that folder. A track with
lost batches after the logger's re-logs is left out with a WARN and selected again next time. `--dry-run` prints the
selection and stops.

## scene_specs.py

Writes the scene catalogue's heads rows (brief 41 item 15) as `studio/club/tests/show/fixtures/scenespecs.luau`, so
the scene families test against the catalogue's numbers. It reads `archive/examples/presets.json` in place as data
(it runs none of the archive's code) and writes one row per preset, in the catalogue's order, with the SceneSpec
fields the catalogue gives (`ShowTypes.SceneSpec`): pattern, grouping, periodBeats, envelope (heads.intensity_mode),
floor (heads.base), peak, activeShare, entry, exit, durationBeats and rare. activeShare is brief 41 answer 17's: the
catalogue's for REST, NOCTURNE and VOID, 1 for every other scene. The venue knobs (zoneId, spreadShare, groups,
pulseEvery, pulseWidth, mirror) are the tests' own, added by `studio/club/tests/show/specs.luau`. The fixture is
generated, never hand-edited, and two runs write byte-identical files. Run from the repo root:

    python3 -I docs/detail-notes/show-control/tools/scene_specs.py
    stylua --check studio/club/tests/show/fixtures/scenespecs.luau

## goldens_room.py (b3's)

Writes the room primitives' golden vectors into `studio/club/tests/show/fixtures/roommath.luau`, from the archive's
Python reference:
- patterns: `ring_distance`, `halo_lobe` and `laser_fan`;
- atmosphere: `density_at`, `preparation_source`, `optical_visibility` and `particle_position`.

It writes every error case the reference raises on. Copy the archive's `reference/` folder to a scratch folder
first, then run from the repo root:

    python3 -I docs/detail-notes/show-control/tools/goldens_room.py <scratch>/reference

Two runs are byte-identical. It copies goldens.py's emitter rather than loading it, since loading goldens.py runs it.
`studio/club/tests/show/roommath.luau` replays every row within 1e-9.

## room_specs.py (b3's)

Writes each scene's room row into `studio/club/tests/show/fixtures/roomspecs.luau`, in `RoomTypes.RoomRow`'s shape:
the lasers, the architecture, the atmosphere and the jets, confetti and sparks permissions. It reads
`archive/examples/presets.json` in place as data. Run from the repo root with no arguments:

    python3 -I docs/detail-notes/show-control/tools/room_specs.py

It stops on:
- a missing or non-finite value;
- a name outside the RoomNames unions (parsed from `RoomNames.luau`);
- a scene that is only in one of presets.json and the catalogue prose (`archive/docs/12-presets-and-configuration.md`);
- any disagreement between the two on a room field.

BASELINE has no row. `studio/club/tests/show/roomspecs.luau` checks the fixture against RoomNames and
`ShowNames.SceneId`.

## The scene families (SceneSpec and PatternFamily)

A scene's heads row is a `ShowTypes.SceneSpec`; `ShowConfig.specs` gives one per scene, and a listed scene with a spec
runs its pattern's `PatternFamily` (`studio/club/client/Show/SceneTypes.luau`), registered in `Show/Scenes.luau`.
ShowCore forms the scene's grouping once (`Show/Groupings.luau`), calls `family.prepare(scene)` once per show, and
compiles each cue with `prepared.compile(cue, motionScale)` at full motion and at the calm share. The light is always
`Show/Envelopes.luau`'s, by `spec.envelope`, over the active share's lit subset. Each family lives in its own
`Show/<Name>Family.luau`, which returns its PatternFamily; `OrbitFamily` and `HoldFanFamily` adapt Orbit and Hammer.
