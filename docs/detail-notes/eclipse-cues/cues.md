# ECLIPSE cue times (measured, for the user's ear check)

Cue data for the club rig's cue maps (see lag-report.txt). Each track's high-confidence string is its
`Kit.ClubLife.Cues` entry, verbatim (`studio/club/tests/cues.luau` checks them; adding a track:
`docs/ops/adding-music.md`). Times are TimePosition seconds of each track (the player's own clock, which the rig reads
against the `Track` attribute).

## How it was measured

- TestPlace (placeId 135283198056591), Play, Client datamodel. One AudioPlayer per track with the Kit volume (0.8),
  Wire to its own AudioAnalyzer and to nothing else (no AudioDeviceOutput), all 5 played in parallel in one run.
- Sampled on every Heartbeat (about 120 rows a second): TimePosition, AudioAnalyzer.RmsLevel and PeakLevel. TimePosition
  and the levels advance once per audio block (about 10.7 ms), so the real time resolution is about 11 ms; rows that
  share a TimePosition repeat the same block. The analysis binned the levels to 0.05 s, so cue times are good to
  0.05 s. Raw logs: one CSV per track in this folder, columns t (TimePosition), rms, peak, wall (seconds since the
  run started; not needed to read the cues).
- Each track has a regular kick pattern (the rms swings a lot inside each beat), so the analysis works on the
  peak-hold of the rms (the loud kick hits), not on single samples. A step is found where the median peak-hold over a
  2 s window (starting 0.6 s after the point) differs by 1.3x or more from the same window before it. The cue time is
  then refined on the 0.05 s rms: a drop is the first sample at or above the midpoint of the before and after levels
  (the first loud kick hit); a break is the first sample after the last loud hit (nothing at or above the midpoint in
  the next 1 s). A build is the first time the rms's quiet floor rises clearly above the breakdown's floor and stays up
  until the drop (a riser). Every list was checked against the 1 s mean timeline and 0.05 s views of the rms. A few
  entries (TechnoPulse 72.80, 76.10, 208.55, 227.70 and Minimal 142.20) were added or moved by hand after that check,
  and the confidence of 8 entries was set by hand.
- The logger is `tools/log_relay.server.luau` and `tools/log_tracks.client.luau` with `tools/recv.py`; the automatic
  part of the analysis is `tools/pick.py` (its rows, before the hand moves and confidences above).
- jump = the mean rms over the 2 s after the cue (0.6 s guard) divided by the mean over the 2 s before. For a drop it
  is above 1, for a break below 1, for a burst the ratio into the burst.

## Analyzer check: does an unwired, muted player report levels?

Yes. One track (Dark Techno) played twice at once on the Client, 3 s after load, max over 3 s:

| player | RmsLevel | PeakLevel |
|---|---|---|
| wired to an AudioDeviceOutput and the analyzer | 0.403 | 0.645 |
| wired to the analyzer only, no output | 0.403 | 0.645 |

The two are identical. So an AudioPlayer with no output wired still plays and its analyzer reports the full level
(this is how all five tracks were logged at once). Setting the player's Volume to 0 is NOT a way to mute it for this: with
Volume 0, both players reported rms and peak 0, because the analyzer is fed after the player's volume. A look-ahead player
therefore has to be left at the track's volume with no AudioDeviceOutput on it. The unwired player's TimePosition
advanced in step with the wired one (11.051 vs 11.051 at the end of the check).

## Kinds and confidence

- drop: the energy jumps up (the first loud kick hit back after a breakdown).
- break: the energy falls back (the first sample after the last loud kick hit; the kick or the bass drops out).
- build: a riser before a drop or burst; informational only, always low confidence (short, 1 to 3 s).
- burst: a short loud block of 1 to 2 s with quiet before and after.
- confidence high: the peak-hold or the mean rms changes by a clear factor (about 1.6x or 0.62x or more) and the
  timeline agrees. Low: the step is gradual or small (a mid-energy shuffle), or the time was placed by eye.

## Cue lists as strings (all cues, and a high-confidence-only form)

### MusicEclipse

Modern Techno Instrumental Mix (MusicEclipse, length 227.88 s)

All: `"11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, 96.05 drop, 119.65 break, 128.05 break, 144.05 drop, 157.85 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"`

High confidence only (no builds): `"11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, 96.05 drop, 119.65 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 11.65 | break | high | x0.59 |  |
| 16.05 | drop | high | x2.04 |  |
| 27.65 | break | high | x0.37 |  |
| 32.05 | drop | high | x3.48 |  |
| 60.00 | break | high | x0.70 |  |
| 64.05 | drop | high | x1.60 |  |
| 91.65 | break | high | x0.58 |  |
| 96.05 | drop | high | x1.99 |  |
| 119.65 | break | high | x0.73 | start of a 40 s mid-energy stretch |
| 128.05 | break | low | x0.69 | step down inside the mid-energy stretch |
| 144.05 | drop | low | x1.31 | step up inside the mid-energy stretch |
| 157.85 | break | low | x0.81 | step down before the drop |
| 160.05 | drop | high | x2.23 |  |
| 187.65 | break | high | x0.73 |  |
| 192.05 | drop | high | x1.63 |  |
| 219.65 | break | high | x0.75 | outro starts |
| 224.05 | break | high | x0.04 | outro fades to silence |

### EclipseDarkTechno

Dark Techno (EclipseDarkTechno, length 367.68 s)

All: `"42.90 break, 46.25 build, 47.25 drop, 74.35 break, 77.70 build, 78.70 drop, 106.10 break, 109.15 build, 110.20 drop, 133.35 break, 141.65 drop, 164.85 break, 198.25 break, 205.40 break, 208.55 drop, 213.60 break, 229.00 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 294.05 break, 299.05 drop, 322.25 break, 330.50 drop, 357.65 break, 362.60 break"`

High confidence only (no builds): `"42.90 break, 47.25 drop, 74.35 break, 78.70 drop, 106.10 break, 110.20 drop, 133.35 break, 141.65 drop, 164.85 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 299.05 drop, 322.25 break, 330.50 drop, 362.60 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 42.90 | break | high | x0.48 |  |
| 46.25 | build | low |  | riser 1.0 s before the drop |
| 47.25 | drop | high | x2.31 |  |
| 74.35 | break | high | x0.54 |  |
| 77.70 | build | low |  | riser 1.0 s before the drop |
| 78.70 | drop | high | x2.03 |  |
| 106.10 | break | high | x0.81 |  |
| 109.15 | build | low |  | riser 1.0 s before the drop |
| 110.20 | drop | high | x1.38 |  |
| 133.35 | break | high | x0.72 |  |
| 141.65 | drop | high | x1.70 |  |
| 164.85 | break | high | x0.74 | start of a 71 s mid-energy stretch |
| 198.25 | break | low | x0.66 | gradual fall to a low stretch |
| 205.40 | break | low | x0.77 | deepest point of the low stretch |
| 208.55 | drop | low | x1.51 | small lift, no kick |
| 213.60 | break | low | x0.81 |  |
| 229.00 | break | low | x0.67 | fall to the quietest part before the drop |
| 236.10 | drop | high | x2.48 |  |
| 263.20 | break | high | x0.49 |  |
| 267.55 | drop | high | x2.02 |  |
| 290.75 | break | high | x0.64 |  |
| 294.05 | break | low | x0.77 | second step down inside the breakdown |
| 299.05 | drop | high | x1.87 |  |
| 322.25 | break | high | x0.65 |  |
| 330.50 | drop | high | x1.86 |  |
| 357.65 | break | low | x0.85 | outro starts |
| 362.60 | break | high | x0.03 | outro fades to silence |

### EclipseDarkHouse

Club Music 2026 Dark House (EclipseDarkHouse, length 304.44 s)

All: `"28.55 build, 31.60 drop, 54.85 break, 63.10 drop, 90.20 break, 94.55 drop, 117.75 break, 126.05 drop, 149.20 break, 154.00 break, 161.25 break, 186.30 break, 189.00 drop, 212.20 break, 218.90 build, 220.45 drop, 243.65 break, 247.90 break, 251.95 drop, 275.15 break, 279.75 break, 281.80 build, 283.40 drop, 299.30 break"`

High confidence only (no builds): `"31.60 drop, 54.85 break, 63.10 drop, 90.20 break, 94.55 drop, 117.75 break, 126.05 drop, 149.20 break, 186.30 break, 189.00 drop, 212.20 break, 220.45 drop, 243.65 break, 251.95 drop, 275.15 break, 283.40 drop, 299.30 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 28.55 | build | low |  | riser 3.1 s before the drop |
| 31.60 | drop | high | x1.61 |  |
| 54.85 | break | high | x0.58 |  |
| 63.10 | drop | high | x1.76 |  |
| 90.20 | break | high | x0.70 |  |
| 94.55 | drop | high | x2.05 |  |
| 117.75 | break | high | x0.70 |  |
| 126.05 | drop | high | x1.75 |  |
| 149.20 | break | high | x0.75 | start of a 38 s mid-energy stretch |
| 154.00 | break | low | x0.79 | stair step down |
| 161.25 | break | low | x0.79 | stair step down |
| 186.30 | break | high | x0.47 | quiet dip right before the drop |
| 189.00 | drop | high | x3.11 |  |
| 212.20 | break | high | x0.84 |  |
| 218.90 | build | low |  | riser 1.6 s before the drop |
| 220.45 | drop | high | x1.57 |  |
| 243.65 | break | high | x0.83 |  |
| 247.90 | break | low | x0.79 | second step down inside the breakdown |
| 251.95 | drop | high | x1.35 |  |
| 275.15 | break | high | x0.69 |  |
| 279.75 | break | low | x0.83 | second step down inside the breakdown |
| 281.80 | build | low |  | riser 1.6 s before the drop |
| 283.40 | drop | high | x1.51 |  |
| 299.30 | break | high | x0.22 | outro fades to silence |

### EclipseTechnoPulse

Deep House Techno Pulse (EclipseTechnoPulse, length 300.36 s)

All: `"11.10 break, 14.20 build, 15.25 drop, 28.25 break, 30.50 drop, 41.55 break, 44.15 build, 45.70 drop, 56.75 break, 60.95 drop, 72.80 break, 76.10 burst, 83.80 burst, 91.35 drop, 117.60 break, 121.75 drop, 137.70 break, 144.50 burst, 152.05 drop, 163.10 break, 167.25 drop, 178.30 break, 182.40 drop, 193.40 break, 197.50 drop, 208.55 break, 212.65 drop, 223.60 break, 227.70 burst, 229.55 break, 234.30 build, 235.25 drop, 246.25 break, 248.80 build, 250.35 drop, 291.40 break, 296.75 break"`

High confidence only (no builds): `"11.10 break, 15.25 drop, 28.25 break, 30.50 drop, 41.55 break, 45.70 drop, 56.75 break, 60.95 drop, 76.10 burst, 83.80 burst, 91.35 drop, 117.60 break, 121.75 drop, 137.70 break, 144.50 burst, 152.05 drop, 163.10 break, 167.25 drop, 178.30 break, 182.40 drop, 193.40 break, 197.50 drop, 208.55 break, 212.65 drop, 223.60 break, 227.70 burst, 229.55 break, 235.25 drop, 246.25 break, 250.35 drop, 296.75 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 11.10 | break | high | x0.55 |  |
| 14.20 | build | low |  | riser 1.0 s before the drop |
| 15.25 | drop | high | x2.72 |  |
| 28.25 | break | high | x0.78 |  |
| 30.50 | drop | high | x1.50 |  |
| 41.55 | break | high | x0.58 |  |
| 44.15 | build | low |  | riser 1.5 s before the drop |
| 45.70 | drop | high | x2.41 |  |
| 56.75 | break | high | x0.47 |  |
| 60.95 | drop | high | x2.00 |  |
| 72.80 | break | low | x0.5 | kick drops out; sparse clicks follow |
| 76.10 | burst | high | x2.1 | 1.5 s loud stab |
| 83.80 | burst | high | x2.67 | 1.3 s loud stab after 6 s near silence |
| 91.35 | drop | high | x1.51 |  |
| 117.60 | break | high | x0.61 |  |
| 121.75 | drop | high | x1.76 |  |
| 137.70 | break | high | x0.50 |  |
| 144.50 | burst | high | x2.47 | 1.4 s loud stab |
| 152.05 | drop | high | x2.28 |  |
| 163.10 | break | high | x0.62 |  |
| 167.25 | drop | high | x1.77 |  |
| 178.30 | break | high | x0.54 |  |
| 182.40 | drop | high | x1.78 |  |
| 193.40 | break | high | x0.52 |  |
| 197.50 | drop | high | x1.96 |  |
| 208.55 | break | high | x0.55 |  |
| 212.65 | drop | high | x1.68 |  |
| 223.60 | break | high | x0.69 |  |
| 227.70 | burst | high | x1.8 | 1.8 s loud stab |
| 229.55 | break | high | x0.48 |  |
| 234.30 | build | low |  | riser 0.9 s before the drop |
| 235.25 | drop | high | x2.09 |  |
| 246.25 | break | high | x0.59 |  |
| 248.80 | build | low |  | riser 1.6 s before the drop |
| 250.35 | drop | high | x1.70 |  |
| 291.40 | break | low | x0.71 |  |
| 296.75 | break | high | x0.05 | outro fades to silence |

### EclipseMinimalTechno

Deep Focus Futuristic Minimal Techno (EclipseMinimalTechno, length 219.92 s)

All: `"27.45 break, 30.25 drop, 58.10 break, 60.45 drop, 86.85 break, 90.60 drop, 101.75 break, 105.65 drop, 137.65 break, 142.20 build, 143.25 burst, 147.00 burst, 150.75 drop, 162.05 break, 165.80 drop, 176.65 break, 180.75 drop, 206.95 break, 210.75 drop, 217.90 break"`

High confidence only (no builds): `"27.45 break, 30.25 drop, 58.10 break, 60.45 drop, 86.85 break, 90.60 drop, 105.65 drop, 137.65 break, 143.25 burst, 147.00 burst, 150.75 drop, 206.95 break, 210.75 drop, 217.90 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 27.45 | break | high | x0.50 |  |
| 30.25 | drop | high | x2.54 |  |
| 58.10 | break | high | x0.42 |  |
| 60.45 | drop | high | x1.70 |  |
| 86.85 | break | high | x0.51 |  |
| 90.60 | drop | high | x2.77 |  |
| 101.75 | break | low | x0.66 |  |
| 105.65 | drop | high | x1.47 |  |
| 137.65 | break | high | x0.40 |  |
| 142.20 | build | low |  | riser before the 143.25 burst |
| 143.25 | burst | high | x2.86 | 1.8 s loud block after the riser |
| 147.00 | burst | high | x1.19 | 1.8 s loud block |
| 150.75 | drop | high | x2.09 |  |
| 162.05 | break | low | x0.71 |  |
| 165.80 | drop | low | x1.33 | small lift |
| 176.65 | break | low | x0.74 |  |
| 180.75 | drop | low | x1.19 | small lift |
| 206.95 | break | high | x0.62 |  |
| 210.75 | drop | high | x1.60 |  |
| 217.90 | break | high | x0.16 | outro fades to silence |

## Things to check by ear

- Each track is built of loud kick sections and breakdowns, mostly 4 to 8 s long, so the high-confidence drops and breaks should be
  obvious. The tracks with long stretches in between are Modern Techno (119.65 to 160.05, mid energy), Dark Techno
  (164.85 to 236.10, mid energy with a low part about 198 to 229) and Dark House (149.20 to 189.00). Their inner steps are all
  low confidence.
- Deep House Techno Pulse has many short breakdowns of about 4 s and short loud stabs (the burst rows); the stabs
  at 76.10, 83.80, 144.50 and 227.70 sit inside near-quiet stretches.
- Minimal Techno's levels move less (the loud sections are only 1.5 to 1.7x the breakdowns), so its small-lift rows (165.80,
  180.75) are the least sure.
- A drop time is the first loud kick hit, often 0.5 to 1 s after a riser or pad has already started to rise (the build
  rows); if the user hears the drop as the riser's start, use the build time instead.
- Intro sections before the first listed cue were not marked: Dark House has a gradual build over about 28 to 31.6 s and a
  few stabs in its first 25 s; Techno Pulse and Minimal start straight in.
- Outro rows: each track fades to silence in its last 4 to 7 s; the fade's start is marked as a break (low
  confidence where the fade is slow).
- Track lengths are the AudioPlayer's TimeLength (Dark Techno 367.68, Dark House 304.44, Techno Pulse 300.36, Minimal 219.92,
  Modern Techno 227.88).
