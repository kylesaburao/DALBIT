# ECLIPSE light cues: lag analysis and tools

The club rig's drop detection trails the music; `lag-report.txt` has the estimate, the options and the
chosen fix (per-track cue maps, approved for after the publish). Run the tools from the repo root:

- `tools/sim_lag.py <log.csv>`: the detector's update equations on steps, ramps and a kick model, then a
  replay of a logged run.
- `tools/sweep.py`, `tools/measured.py`, `tools/peek.py`: the averages sweep, onset to detection, and the
  loudness spread, on the 5c1 laser log (`docs/detail-notes/5c1-tools/laser/laserlog.csv`).
- `tools/analyze.py <log.csv>`: drops in a logged run.
- `tools/recv.py`, `tools/log_relay.server.luau`, `tools/log_tracks.client.luau`: the loudness and band logger (a
  receiver on this machine, then a Server and a Client call in TestPlace2's Play, with HTTP requests allowed in
  TestPlace2's Game Settings by the user). Studio's Assistant also gates HTTP from code run through MCP: in TestPlace2's
  own window, MCP (bottom right) > MCP Permissions > Connect to the internet set to Allow, with `127.0.0.1:8791` on the
  HTTP domain allow list. The list matches host and port, so a bare `127.0.0.1` is refused ("domain 127.0.0.1:8791 is
  not in the Assistant HTTP allowlist"), and the permissions are saved per game (the user, 2026-11-11). They don't reach
  Play's Server datamodel ("Assistant HTTP permissions are not configured"), so the relay runs as an ordinary Script in
  ServerScriptService, put in before Play and deleted after, unsaved (the user's yes, 2026-11-11). It samples three tracks at a time, never more, however many are listed (the user, 2026-11-02,
  after a ten-track run overloaded Studio and lost posts); the relay posts one batch at a time with a bounded retry
  and answers each, and the logger prints a `lost` line for any batch that failed (re-log one track by setting `KEYS`
  to its key). It writes `<key>.csv` with the columns `t,rms,peak,bass,mid,high,wall`: the
  bands are the AudioAnalyzer spectrum's bass (20 to 250 Hz), mid (250 to 4,000 Hz) and high (4,000 to 16,000 Hz), each
  the root of the sum of squares of its bins, and empty in a row whose spectrum is empty. The logs in this folder have
  no band columns (`t,rms,peak,wall`); every tool reads the columns by name, so both formats read the same.
- `tools/pick.py <key>.csv`: a track's cues from its log, as a cues.md section (the draft before the hand checks).
- `tools/peaks.py`: each mapped track's drops ranked by their post-drop level (pick.py's window), with the peak
  candidates (within its margin of the highest, at most `Kit.ClubLife.CuePeaks`) and the map's first drop marked for the
  musical check (cues.md's "Peaks").
- `tools/tempo.py [key ...]` (needs numpy; the other tools are the standard library's): each mapped track's loud
  sections' BPM from its log's kick period, with the fold drift, and the main section (the top peak's) marked: its BPM
  is the track's `Kit.ClubLife.Tempo` (cues.md's "Tempo").
- `tools/rates.py`: the detector's drops and peaks a minute replayed on each ECLIPSE track's log (`<key>.csv`, b4's),
  against the cue maps' drops and the peaks the rig shows with them (the map's burst cues, and the detector's away from
  them), with the burst signal's rate (drops and peaks) for each set.

## Cue maps: the data format

The fix is built: `studio/club/client/ClubCues.luau` (ReplicatedStorage.DalbitClub.ClubCues) reads the maps for ClubRig;
`studio/club/tests/cues.luau` tests it offline (the run line, with its four sources (Kit, cues.md, the folder's file
names and the Kit shim, studio/npc/tests/kit.luau), is in its header), checks Kit's strings against `cues.md` and is the
release check's gate on the maps. Adding or removing a track: `docs/ops/adding-music.md`.

- **Where:** `Kit.ClubLife.Cues` in `studio/build/Kit.luau`, one string per track ECLIPSE plays: the club's playlist
  (`Kit.Sound.Playlists.Eclipse`) and its party set (`Kit.Sound.Party.Eclipse`), keyed by its `Kit.Sound.Assets` key. ClubLife publishes each as the attribute `CueMap_<key>` of
  ReplicatedStorage.ClubLife when the server starts, so new times need no Building rebuild.
- **Tempo:** `Kit.ClubLife.Tempo`, one BPM per track ECLIPSE plays (both lists; Kit asserts each is there, inside
  `Kit.ClubLife.B2B.TempoRange`), its main section's, from cues.md's section `Tempo:` line (two decimals). ClubLife
  publishes it with the maps, as `Tempo_<key>` (`Kit.ClubLife.TempoAttribute`) beside `CueMap_<key>`; the B2B phrases
  the track at it.
- **Data:** each track's "High confidence only (no builds)" string from `cues.md`, copied verbatim. The
  low-confidence rows and the builds stay out until the user's check in Play.
- **Format:** `cues.md`'s own: comma-separated `t kind` entries, for example `"11.65 break, 16.05 drop, 76.10 burst"`.
  `t` is seconds of the track's TimePosition, two decimals; spaces round an entry are allowed and the order is free.
  A drop may carry the flag `peak` after its kind (`"76.10 drop peak"`): the track's biggest drop, and a second only
  when all but level with it (1 to `Kit.ClubLife.CuePeaks` in every map; cues.md's "Peaks"), published as
  `peak = true` on the club's server cue signal (`Kit.ClubLife.DropSignal`); any other trailing word is unreadable.
  An entry that doesn't read is skipped, with one warning per track key and map in the client's output:
  `ClubCues: <key> entry '<text>' skipped`.
- **Kinds:** `drop` starts the rig's drop (head and strobe flashes, the wash cut, the lasers, the club's Drop
  count); `burst` starts a peak's burst (the lasers and the heads' opening); `break` ends a running drop and burst
  (the rig has no falling-energy look); `build` is accepted and does nothing (the rig has no pre-look).
- **Timing:** what ramps starts `CueLead` seconds before `t` (derived in Kit so the lasers' fan is a quarter open at
  `t`): a drop's burst and a burst cue's peak. What is instant lands on `t` itself (the first frame at or past it):
  a drop's flashes, the wash cut and the Drop count, and a break. A jump of the player's TimePosition over `SeekJump`
  (half MusicSync's seek tolerance) against the frame's advance (a seek, a loop) or a new track skips the cues the
  music has passed.
- **Fallback:** an empty map leaves that track to the loudness detector. While a mapped track plays, the detector
  fires no drop, and no peak within `CuePeakWindow` (a peak's burst and its cooldown) of a burst entry's time;
  elsewhere its peaks run as on an unmapped track.
  The level, motion, swell and Beat always follow the music.
