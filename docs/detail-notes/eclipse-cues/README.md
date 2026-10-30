# ECLIPSE light cues: lag analysis and tools

The club rig's drop detection trails the music; `lag-report.txt` has the estimate, the options and the
chosen fix (per-track cue maps, approved for after the publish). Run the tools from the repo root:

- `tools/sim_lag.py <log.csv>`: the detector's update equations on steps, ramps and a kick model, then a
  replay of a logged run.
- `tools/sweep.py`, `tools/measured.py`, `tools/peek.py`: the averages sweep, onset to detection, and the
  loudness spread, on the 5c1 laser log (`docs/detail-notes/5c1-tools/laser/laserlog.csv`).
- `tools/analyze.py <log.csv>`: drops in a logged run.

## Cue maps: the data format

The fix is built: `studio/club/ClubCues.luau` (ReplicatedStorage.DalbitClub.ClubCues) reads the maps for ClubRig;
`luau studio/club/tests/cues.luau` tests it offline.

- **Where:** `Kit.ClubLife.Cues` in `studio/build/Kit.luau`, one string per track of `Kit.Sound.Playlists.Eclipse`,
  keyed by its `Kit.Sound.Assets` key. ClubLife publishes each as the attribute `CueMap_<key>` of
  ReplicatedStorage.ClubLife when the server starts, so new times need no Building rebuild.
- **Format:** comma-separated `t:kind` entries, for example `"31.25:build,46.80:drop,108.40:break,139.10:burst"`.
  `t` is seconds of the track's TimePosition, two decimals; spaces are allowed and the order is free. An entry
  that doesn't read is skipped.
- **Kinds:** `drop` starts the rig's drop (head and strobe flashes, the wash cut, the lasers, the club's Drop
  count); `burst` starts a peak's burst (the lasers and the heads' opening); `break` ends a running drop and burst
  at once (the rig has no falling-energy look); `build` is accepted and does nothing (the rig has no pre-look).
- **Timing:** a cue fires `CueLead` seconds before `t` (derived in Kit so the lasers' fan is a quarter open at
  `t`). A jump of the player's TimePosition over `SeekJump` (half MusicSync's seek tolerance) against the frame's
  advance (a seek, a loop) or a new track skips the cues the music has passed.
- **Fallback:** an empty map (every track as shipped) leaves that track to the loudness detector. While a mapped
  track plays, the detector fires no drop or peak; the level, motion, swell and Beat still follow the music.
