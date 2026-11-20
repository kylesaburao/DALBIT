# Adding music

Open when a music track is added to or removed from a zone's playlist (`Kit.Sound.Playlists`: Dj, Dining, Hwa,
Umbra, Eclipse, and the placed zone Hanmadang) or party list (`Kit.Sound.Party`). A show venue's track, on one of the
lists a `Kit.ShowVenues` entry names (ECLIPSE's club playlist and party set; the stadium's, venue `hanmadang`, zone
Hanmadang), also gets its analysis in `studio/club/client/Show/TrackData.luau` (beats, phrases, sections, energy) from
a band log, by one command (section 3). The show runs every venue track on that data. A listed track with no data
yet still plays, on BASELINE, never an error, but the offline tests fail until it has data. A hand cue map
(`Kit.ClubLife.Cues`) and a hand tempo (`Kit.ClubLife.Tempo`) are optional, and for ECLIPSE's tracks only (section 3,
"Optional").

## 1. Choose the track and check it loads

- **Licensed library audio only**: the Creator Store library creators listed in
  `docs/detail-notes/5d/audio-candidates.md`, "Method" (also how to search them). No user uploads and nothing of our
  own. Pick from title, album, genre and length; no script can hear a track.
- **It loads and reads its TimeLength.** A track that doesn't load within `Kit.Sound.Sync.loadTimeout` is dropped
  from its zone for the server's life (`studio/sound/Playlists.luau`). Check in TestPlace (never MOONLIGHT;
  [studio-mcp.md](studio-mcp.md)) once its Kit entry and playlist key (section 2) are at TestPlace's commit: run the
  logger of section 3 with `KEYS` set to the track's key and read its "loaded" line (true and a TimeLength); for a
  track on no show venue's list, stop Play there.

## 2. Kit, the audition list and the user's ear

1. **`Kit.Sound.Assets` entry** (`studio/build/Kit.luau`, with the playlist tracks): the key is the zone's prefix and a
   short name (`DjAfterhours`, `EclipseDarkTechno`). Fields: `id`; `name`, the store title with the library and
   artist in brackets; `why`, what it brings to the zone; `volume`, the zone's other tracks' (read it from their
   entries; HWA's is `HWA_MUSIC`). `lowpass` is for ambience, not music.
2. **Playlist entry**: append the key to `Kit.Sound.Playlists.<Zone>`. Never put it first: the first key names the
   player Build builds and its fader, so changing it is a Building rebuild ([build.md](build.md)). An event-mode
   track goes on `Kit.Sound.Party.<Zone>` instead; for ECLIPSE that is the hard set, which normal nights also mix in
   at `Kit.Sound.PartyShare.Eclipse` of the plays, so it is logged like the playlist (section 3).
3. **[audio-audition.md](audio-audition.md)**: a row in the zone's table: the name as in Kit, the store link
   `https://create.roblox.com/store/asset/<id>`, the TimeLength in whole seconds, "`<Zone>` playlist".
4. **The user's audition, by ear**: the user plays the store link and hears it in Play, and decides. Ask through
   [questions.md](questions.md). A rejected track comes out by section 5.

## 3. Show venues: log it and generate its data

Every show venue's zone is registered the same way: the keys come from each `Kit.ShowVenues` entry's `Lists` (`Club`,
a `Kit.Sound.Playlists` key; `Hard`, a `Kit.Sound.Party` key), ECLIPSE's first and each key once
(`studio/club/client/VenueLists.luau`), so a new venue's tracks join by its Kit entry alone.

The path: the asset in `Kit.Sound.Assets` and its key on its list (section 2), then one command on this machine and
the band logger in TestPlace2. The tools are the Rust `registersongs` crate (`tools/rs/registersongs`, the command: `cargo run -q --release
--manifest-path tools/rs/Cargo.toml -p registersongs -- [--port N] [--dry-run]`), the Rust `trackanalysis` crate
(`tools/rs/trackanalysis`, which the command runs; to regenerate by hand, run it from the repo root: `cargo run -q
--release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- docs/detail-notes/eclipse-cues/bands
docs/detail-notes/eclipse-cues/hall-bands`; the tools' README, "trackanalysis"), and
`docs/detail-notes/eclipse-cues/tools/` (`recv.py`, `log_relay.server.luau`, `log_tracks.client.luau`), each with a header on how it runs.

1. **Check what will be logged**, from the repo root:
   `cargo run -q --release --manifest-path tools/rs/Cargo.toml -p registersongs -- --dry-run`. It prints every show venue key with no
   data in TrackData (the logger's default keys) and the groups of three that makes.
2. **Start the command**: the same line without `--dry-run`. It runs `recv.py` into a new scratch folder and waits
   for the logger.
3. **Run the logger in TestPlace2**, through a Sonnet `playtest` subagent, with TestPlace2's worktree at your commit
   ([studio-mcp.md](studio-mcp.md), "The test places"). The relay posts to this machine, so it needs HTTP requests:
   the playtest that runs the band logger in TestPlace2 may set HttpService.HttpEnabled true for its run and must set
   it false before its report; nobody changes it anywhere else, and nothing loads code over HTTP (the user,
   2026-11-02). Start Play; run `log_relay.server.luau` (Server; it must return "true 200"), then
   `log_tracks.client.luau` (Client) with `KEYS` empty (the default keys) or set to keys to re-log. It returns at once.
   - **No overload** (the user, 2026-11-02, after a ten-track run overloaded Studio and lost posts): the logger samples
     three tracks at a time, never more, however many are listed. A list runs in groups of three, the last group
     with the rest, and a group starts only after the relay has answered every batch of the one before.
   - **Retries**: rows go in small numbered batches, spaced, and the relay posts them one at a time, retrying a failed
     post with growing gaps. A track with a lost batch (a log with gaps) is re-logged on its own after the groups, its
     file started afresh.
   - The run takes the sum of each group's longest TimeLength plus the loads and re-logs. Poll `get_console_output`
     for "ALL DONE" with short calls, and stop Play only after it (stopping earlier drops the relay's queued batches).
     Note each TimeLength from the "loaded" lines.
4. **Done.** The logger's summary ends the command's wait. It keeps each complete `<key>.csv` in
   `docs/detail-notes/eclipse-cues/bands` (its columns are in `log_tracks.client.luau`'s header) and regenerates
   TrackData from that folder. Adding a track leaves the other tracks' data unchanged, except when the analysis method itself changes: then every track regenerates under the movement-data procedure. A track still with gaps, or one that
   never loaded, is left out with a WARN; run the path again for it.
5. **Offline tests**, from the repo root, as the command prints them: the trackdata test
   (`python3 studio/gates/luau_bundle.py studio/club/tests/show/trackdata.luau kit studio/npc/tests/kit.luau`, which
   fails for any show venue key without data, read from live Kit), the trackcodec test and `stylua --check` on
   TrackData; then the cues gate (section 4) and `python3 studio/gates/tests/build_mock_test.py` (ALL PASS).

**Optional: a hand cue map and tempo, for ECLIPSE's tracks only.** Hand maps and tempos are ECLIPSE's: other venues'
tracks run on their analysis, and the cues gate (section 4) fails a hand map or tempo on another venue's key. The show's
heads take the analysis. On an ECLIPSE track, lasers and halo use a hand cue map when the track has one, else the
analysis's cues, and a track with no `Kit.ClubLife.Tempo` runs on the analysis's own tempo. To add a hand map, follow
`docs/detail-notes/eclipse-cues/` (README.md; cues.md, "How it was measured", "Kinds and confidence" and "Peaks";
`tools/pick.py`, `peaks.py` and `tempo.py`). Its "High confidence only (no builds)" string goes verbatim to
`Kit.ClubLife.Cues.<key>`, and its Tempo line's BPM, two decimals inside `Kit.ClubLife.B2B.TempoRange`, to
`Kit.ClubLife.Tempo.<key>`. Kit asserts at load that every given tempo is in that range and on a list. The track's row
goes on the user's ear-check page, `docs/detail-notes/eclipse-cues/ear-check.md`.

## 4. Merge, and before a save or publish

Merge into main ([merge-and-record.md](merge-and-record.md)). Rojo writes Kit, TrackData and the sound and club
scripts into MOONLIGHT at once ([rojo.md](rojo.md)). Playlists, cue maps and track data are runtime data, read when a
server or client starts, so there is no Building rebuild unless a zone's first key changed.

**The gate**, run from the repo root before the user saves or publishes ([release-check.md](release-check.md),
section 0):

    python3 studio/gates/luau_bundle.py studio/club/tests/cues.luau kit \
      docs/detail-notes/eclipse-cues/cues.md ls:docs/detail-notes/eclipse-cues studio/npc/tests/kit.luau

It must end `ALL PASS`. Hand cue maps and tempos are for ECLIPSE's tracks only, so it fails on a `Kit.ClubLife.Cues`
or `Kit.ClubLife.Tempo` key that is not on ECLIPSE's own lists (its `Kit.ShowVenues` entry's club and hard sets),
including another venue's track; and on a Kit string that is not its cues.md high-confidence string, an entry that
doesn't read, a count that differs from cues.md's high-confidence rows, a map with no peak or over
`Kit.ClubLife.CuePeaks` of them (or a peak off a drop), and a given `Kit.ClubLife.Tempo` that is not two decimals
inside `Kit.ClubLife.B2B.TempoRange` or unlike its cues.md Tempo line. It prints `WARN` for an ECLIPSE track with no
map (another venue's track runs on its analysis, so it has none and gets no warning), a venue track with no loudness
log in `docs/detail-notes/eclipse-cues/` (a hand map's input), and a cues.md section or log
of a key off every venue's lists. Review every warning. Each new track also
has its audition row and the user's yes.

## 5. Removing a track

The reverse: its key from the playlist or party list (if it is the playlist's first key, the next one becomes the built player: a rebuild),
its `Kit.Sound.Assets` entry unless another zone uses it (search Kit for the key), and its audition row. For ECLIPSE
also its `Kit.ClubLife.Cues` and `Kit.ClubLife.Tempo` entries if it has them and its cues.md section; then rerun
the analysis (`cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- <the bands folders>`,
section 3; its README, `docs/detail-notes/show-control/tools/`) so TrackData drops it. Its band log may
stay: the analysis reads only listed keys. Kit asserts at load that every cue map and tempo is on the playlist or
party list, so a map left behind stops every script that requires Kit; the gate catches it offline. Then the tests
and the merge as above.
