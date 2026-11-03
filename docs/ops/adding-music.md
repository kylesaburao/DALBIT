# Adding music

Open when a music track is added to or removed from a zone's playlist (`Kit.Sound.Playlists`: Dj, Dining, Hwa,
Umbra, Eclipse) or party list (`Kit.Sound.Party`). Every ECLIPSE track, on the club's playlist or its party set, also
gets a cue map: the drop, break and burst times its light rig fires on.
A track with no map still plays; the rig runs it on its loudness detector, which trails the music (the fallback is in
`studio/build/Build/ClubRig.client.luau`, the "Cue maps" comment at its head: "A track with no map ... keeps the
detector"). The cues test warns about every unmapped track; mapping it is the normal step.

## 1. Choose the track and check it loads

- **Licensed library audio only**: the Creator Store library creators listed in
  `docs/detail-notes/5d/audio-candidates.md`, "Method" (also how to search them). No user uploads and nothing of our
  own. Pick from title, album, genre and length; no script can hear a track.
- **It loads and reads its TimeLength.** A track that doesn't load within `Kit.Sound.Sync.loadTimeout` is dropped
  from its zone for the server's life (`studio/sound/Playlists.luau`). Check in TestPlace (never MOONLIGHT;
  [studio-mcp.md](studio-mcp.md)) once its Kit entry and playlist key (section 2) are at TestPlace's commit: run the
  logger of section 3 with `KEYS` set to the track's key and read its "loaded" line (true and a TimeLength); for a
  non-ECLIPSE track, stop Play there.

## 2. Kit, the audition list and the user's ear

1. **`Kit.Sound.Assets` entry** (`studio/build/Kit.luau`, with the playlist tracks): the key is the zone's prefix and a
   short name (`DjAfterhours`, `EclipseDarkTechno`). Fields: `id`; `name`, the store title with the library and
   artist in brackets; `why`, what it brings to the zone; `volume`, the zone's other tracks' (read it from their
   entries; HWA's is `HWA_MUSIC`). `lowpass` is for ambience, not music.
2. **Playlist entry**: append the key to `Kit.Sound.Playlists.<Zone>`. Never put it first: the first key names the
   player Build builds and its fader, so changing it is a Building rebuild ([build.md](build.md)). An event-mode
   track goes on `Kit.Sound.Party.<Zone>` instead; for ECLIPSE that is the hard set, which normal nights also mix in
   at `Kit.Sound.PartyShare.Eclipse` of the plays, so it is mapped like the playlist (section 3).
3. **[audio-audition.md](audio-audition.md)**: a row in the zone's table: the name as in Kit, the store link
   `https://create.roblox.com/store/asset/<id>`, the TimeLength in whole seconds, "`<Zone>` playlist".
4. **The user's audition, by ear**: the user plays the store link and hears it in Play, and decides. Ask through
   [questions.md](questions.md). A rejected track comes out by section 5.

## 3. ECLIPSE: the cue map

The data and its format are in `docs/detail-notes/eclipse-cues/` (README.md; cues.md, "How it was measured" and
"Kinds and confidence"). The tools are in its `tools/` folder, each with a header on how to run it.

1. **Log it.** A Sonnet subagent in TestPlace2, with TestPlace2's worktree checked out at your commit
   ([studio-mcp.md](studio-mcp.md), "The test places"). The relay posts to this machine, so HTTP requests must be
   allowed in TestPlace2's Game Settings; only the user changes that setting (no code turns `HttpEnabled` on, and
   nothing is loaded over HTTP). On this machine: `recv.py` into an empty scratch folder. Start Play; run
   `log_relay.server.luau` (Server; it must return "true 200"), then `log_tracks.client.luau` (Client) with `KEYS` set
   to the new keys (empty, it logs every track ECLIPSE plays; to re-log one track on its own, set `KEYS` to that key).
   The logger samples three tracks at a time, never all ten (the user, 2026-11-02, after a ten-track run overloaded
   Studio and lost posts): ten tracks run as groups of 3, 3, 3 and 1, and a group starts only after the relay has
   answered every batch of the one before. Rows go in small numbered batches, spaced, and the relay posts them one at
   a time, retrying a failed post with growing gaps. It returns at once; the run takes the sum of each group's longest
   TimeLength plus the loads. Poll `get_console_output` for "ALL DONE" with short calls, and stop Play only after it
   (stopping earlier drops the relay's queued batches). Note each TimeLength from the "loaded" lines and each "bins"
   line (the spectrum's bin count and width, and each band's bins). Each track's "done" line ends with its count of
   lost batches, and a "lost <key> <seq>" line names each; re-log a track with any lost batch on its own, into an
   empty folder. Each `<key>.csv` has the columns `t,rms,peak,bass,mid,high,wall`: the
   TimePosition, the analyzer's RmsLevel and PeakLevel, the bass (20 to 250 Hz), mid (250 to 4,000 Hz) and high
   (4,000 to 16,000 Hz) band levels, and the seconds since its group started playing; a row with no spectrum leaves the band fields
   empty. The tools read the columns by name, so logs without the band columns read the same. Copy each `<key>.csv`
   into `docs/detail-notes/eclipse-cues/`.
2. **Pick the cues**: `python3 docs/detail-notes/eclipse-cues/tools/pick.py docs/detail-notes/eclipse-cues/<key>.csv
   --title "<name>" --length <TimeLength>` prints the track's cues.md section: the table and both strings. It is a
   draft: drops at the first loud kick, breaks just after the last, builds always low confidence.
3. **Write cues.md**: paste the section under "Cue lists as strings"; check each row against the levels (cues.md's
   "How it was measured"); move, add or set a row's confidence by hand with a note, and keep both strings equal to
   the table. Only high-confidence drops, breaks and bursts go to Kit; builds and low rows stay out until the light
   check.
4. **Peaks and tempo**: `python3 docs/detail-notes/eclipse-cues/tools/peaks.py` ranks the track's drops by their
   post-drop level; flag the top one `"t drop peak"` in both strings, and a second only when the tool marks it a
   candidate (within its margin), each after the musical check (not the kick's first entry after the intro) and with a
   "peak:" note (cues.md's "Peaks"). Then `python3 docs/detail-notes/eclipse-cues/tools/tempo.py <key>` measures each
   loud section's BPM; the main one (marked `*`) goes in the section's `Tempo:` line, with the method's notes.
5. **`Kit.ClubLife.Cues.<key>`**: the "High confidence only (no builds)" string, copied verbatim; and
   **`Kit.ClubLife.Tempo.<key>`**: the Tempo line's BPM, two decimals. Kit asserts at load that every ECLIPSE track
   (both lists) has a tempo inside `Kit.ClubLife.B2B.TempoRange`, so the tempo is due with the playlist entry.
6. **Offline tests**, from the repo root: the cues test (section 4), `python3 studio/gates/tests/build_mock_test.py`
   (ALL PASS) and `luau-analyze` on what you changed.
7. **The light check, by eye and ear** (`docs/detail-notes/eclipse-cues/ear-check.md` is the user's page for it: add
   the track's row): the user, in Play in ECLIPSE (TestPlace at your commit), while the track
   plays (the set's player's `Track` attribute names the playing track). If drops
   feel late, use the build rows' times for them; confirmed low rows go high; wrong rows go. Each change is made in
   cues.md first (table, both strings, a note), then copied to Kit.

## 4. Merge, and before a save or publish

Merge into main ([merge-and-record.md](merge-and-record.md)). Rojo writes Kit and the sound and club scripts into
MOONLIGHT at once ([rojo.md](rojo.md)). Playlists and cue maps are runtime data, read when a server starts, so there is
no Building rebuild unless a zone's first key changed.

**The gate**, run from the repo root before the user saves or publishes ([release-check.md](release-check.md),
section 0):

    luau studio/club/tests/cues.luau -a "$(cat studio/build/Kit.luau)" \
      "$(cat docs/detail-notes/eclipse-cues/cues.md)" "$(ls docs/detail-notes/eclipse-cues)"

It must end `ALL PASS`. It fails on a `Kit.ClubLife.Cues` key that is not on ECLIPSE's playlist or party list
(`Kit.Sound.Playlists.Eclipse`, `Kit.Sound.Party.Eclipse`), a Kit string that is not its cues.md high-confidence
string, an entry that doesn't read, a count that differs from cues.md's high-confidence rows, a map with no peak or
over `Kit.ClubLife.CuePeaks` of them (or a peak off a drop), and a track on either list whose `Kit.ClubLife.Tempo`
is missing, not two decimals inside `Kit.ClubLife.B2B.TempoRange`, or unlike its cues.md Tempo line. It prints `WARN` for an ECLIPSE track with no map (it ships on the detector), a track with no
`<key>.csv`, and a cues.md section or log of a key off the playlist and party list. Review every warning: an unmapped track ships
only by choice. Each new track also has its audition row and the user's yes.

## 5. Removing a track

The reverse: its key from the playlist or party list (if it is the playlist's first key, the next one becomes the built player: a rebuild),
its `Kit.Sound.Assets` entry unless another zone uses it (search Kit for the key), and its audition row. For ECLIPSE
also its `Kit.ClubLife.Cues` and `Kit.ClubLife.Tempo` entries, its `<key>.csv` and its cues.md section. Kit asserts at
load that every cue map and tempo is on the playlist or party list, so a map left behind stops every script that requires Kit; the gate catches it offline. Then the
tests and the merge as above.
