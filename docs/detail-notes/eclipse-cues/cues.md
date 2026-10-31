# ECLIPSE cue times (measured, for the user's ear check)

Cue data for the club rig's cue maps (see lag-report.txt). Each track's high-confidence string is its
`Kit.ClubLife.Cues` entry, verbatim, and its Tempo line's BPM its `Kit.ClubLife.Tempo` entry
(`studio/club/tests/cues.luau` checks them; adding a track: `docs/ops/adding-music.md`). Times are TimePosition seconds
of each track (the player's own clock, which the rig reads against the `Track` attribute).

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
- The party set (ECLIPSE's hard techno, `Kit.Sound.Party.Eclipse`) was logged the same way in a second run, its five
  tracks in parallel (b4), and picked by the same tool and checks (b3). That run stalled at times: TimePosition jumps between
  two rows by 0.1 to 0.6 s (35 times in the longest log, the same spans in all five) and once by 1.0 s (at 55.4 s),
  with no rows between; the 0.05 s bins repeat the last level across a jump. No cue lands inside one; Dark Matter's
  230.65 follows one directly (its note). Hardstyle (its last 2.0 s) and Industrial Heartbeat (its last 0.2 s) fade
  to rms 0 (below the logger's last digit), and the logs read 0 before the first sound (Hardstyle's first 0.34 s);
  `pick.py` reads a window's level as at least the rig's own silence level (its header). Entries moved or added by hand there: Gravity Pulse 157.70, Dark Matter 25.85, 170.25 and 192.30,
  Hardstyle 118.10; the confidence of 3 (Gravity Pulse 42.60, Dark Matter 1.55, Acid Wasteland 25.70) was set low
  by hand. Each says why in its note.
- Placed bursts (Acid Wasteland, the director's call): its loud sections are steady, so nothing is detected in them and
  the rig's swell never opens its peaks there. A burst is set on every 8-bar phrase start of its two full sections,
  counted from each section's first loud kick (13.80, 131.80). The beat is the log's own kick period: the
  autocorrelation of the rms (on a 5 ms grid) summed at 32 beat multiples, best at 0.4363 s (137.5 BPM) over 14 to
  104 s and 0.4320 s (138.9 BPM) over 132 to 189 s; the level folded on that beat peaks 0.02 to 0.08 s after the grid
  in every quarter of a section, so it does not drift. 8 bars = 32 beats = 13.96 s and 13.82 s; each time is rounded
  to 0.05 s. The first phrase start, 27.75, falls on the kick's return after the 25.70 gap (27.80), which the tool
  found on its own. Every 8 bars gives 10 bursts and with the 3 drops 13 cues in 3.23 min, 4.0 a minute (rates.py);
  every 16 bars would give 5 bursts and 2.5 a minute. No burst within 8 bars after the 114.70 drop (the 129.80 gap
  would cut it).
- The logger is `tools/log_relay.server.luau` and `tools/log_tracks.client.luau` with `tools/recv.py`; the automatic
  part of the analysis is `tools/pick.py` (its rows, before the hand moves and confidences above).
- jump = the mean rms over the 2 s after the cue (0.6 s guard) divided by the mean over the 2 s before. For a drop it
  is above 1, for a break below 1, for a burst the ratio into the burst.
- Peaks (`tools/peaks.py`): each map's drops ranked by their post-drop level, the mean rms over the same 2 s after the
  drop (0.6 s guard) as the jump's after half. The highest is the peak; a second is one too when its level is within 2%
  of the first's (no map has a third inside that margin), at most `Kit.ClubLife.CuePeaks` (2). Then the musical check
  by hand: a peak is the track's main drop, not the kick's first entry after the intro (Acid Wasteland 13.80 and
  Hardstyle 9.90 fail it; the next drop by level takes Acid Wasteland's place). Each peak's note gives its level and
  the runner-up's share.
- Tempo (`tools/tempo.py`): each track's loud sections (each map drop to the next break or drop of its "All" string)
  measured as Acid Wasteland's beat was ("Placed bursts" above: the autocorrelation of the rms on a 5 ms grid summed at
  32 beat multiples, or as many as fit in half the section, over the beats of `Kit.ClubLife.B2B.TempoRange`), with the
  fold check as a drift: each quarter's fold laid on the whole section's at its best shift, the spread of the four
  shifts (0 when the beat holds). The track's tempo (`Kit.ClubLife.Tempo`, its section's "Tempo" line) is its main
  section's: its top peak's, two decimals. Most tracks hold one tempo in every section to 0.05 BPM; Techno Pulse and
  Minimal speed up through the track, Gravity Pulse and Acid Wasteland differ between sections, each said in its line.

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
- peak: a flag on a drop (`"t drop peak"`, in both strings): the track's biggest drop, and a second only when its
  post-drop level is within 2% of the first's ("Peaks" above); every map has 1 or 2, each a high-confidence drop. The
  table's kind stays drop; its note starts "peak:" with the numbers. The rig gets `peak = true` on the club's cue
  signal for it.
- burst: a short loud block of 1 to 2 s with quiet before and after; or a phrase start placed on the beat (Acid
  Wasteland, "Placed bursts" above; high, so it is in the map, and its note says placed).
- confidence high: the peak-hold or the mean rms changes by a clear factor (about 1.6x or 0.62x or more) and the
  timeline agrees. Low: the step is gradual or small (a mid-energy shuffle), or the time was placed by eye.

## Cue lists as strings (all cues, and a high-confidence-only form)

### MusicEclipse

Modern Techno Instrumental Mix (MusicEclipse, length 227.88 s)

Tempo: 120.00 BPM, the main section's (the 96.05 peak drop to 119.65): beat 0.5000 s, fold drift 0. Every loud section measures 120.00.

All: `"11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, 96.05 drop peak, 119.65 break, 128.05 break, 144.05 drop, 157.85 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"`

High confidence only (no builds): `"11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, 96.05 drop peak, 119.65 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 11.65 | break | high | x0.59 |  |
| 16.05 | drop | high | x2.04 |  |
| 27.65 | break | high | x0.37 |  |
| 32.05 | drop | high | x3.48 |  |
| 60.00 | break | high | x0.70 |  |
| 64.05 | drop | high | x1.60 |  |
| 91.65 | break | high | x0.58 |  |
| 96.05 | drop | high | x1.99 | peak: post-drop level 0.221, the track's highest (the next, 160.05, 91% of it) |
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

Tempo: 122.00 BPM, the main section's (the 330.50 peak drop to 357.65): beat 0.4918 s, fold drift 0. Every loud section measures 121.99 to 122.01.

All: `"42.90 break, 46.25 build, 47.25 drop, 74.35 break, 77.70 build, 78.70 drop, 106.10 break, 109.15 build, 110.20 drop, 133.35 break, 141.65 drop, 164.85 break, 198.25 break, 205.40 break, 208.55 drop, 213.60 break, 229.00 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 294.05 break, 299.05 drop, 322.25 break, 330.50 drop peak, 357.65 break, 362.60 break"`

High confidence only (no builds): `"42.90 break, 47.25 drop, 74.35 break, 78.70 drop, 106.10 break, 110.20 drop, 133.35 break, 141.65 drop, 164.85 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 299.05 drop, 322.25 break, 330.50 drop peak, 362.60 break"`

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
| 330.50 | drop | high | x1.86 | peak: post-drop level 0.181, the track's highest (the next, 267.55, 96%); the last drop before the outro, though its section's mean (0.168) is under 236.10's and 299.05's (0.179) |
| 357.65 | break | low | x0.85 | outro starts |
| 362.60 | break | high | x0.03 | outro fades to silence |

### EclipseDarkHouse

Club Music 2026 Dark House (EclipseDarkHouse, length 304.44 s)

Tempo: 122.00 BPM, the main section's (the 63.10 peak drop to 90.20): beat 0.4918 s, fold drift 0. Every loud section measures 121.98 to 122.01.

All: `"28.55 build, 31.60 drop, 54.85 break, 63.10 drop peak, 90.20 break, 94.55 drop, 117.75 break, 126.05 drop, 149.20 break, 154.00 break, 161.25 break, 186.30 break, 189.00 drop, 212.20 break, 218.90 build, 220.45 drop, 243.65 break, 247.90 break, 251.95 drop, 275.15 break, 279.75 break, 281.80 build, 283.40 drop, 299.30 break"`

High confidence only (no builds): `"31.60 drop, 54.85 break, 63.10 drop peak, 90.20 break, 94.55 drop, 117.75 break, 126.05 drop, 149.20 break, 186.30 break, 189.00 drop, 212.20 break, 220.45 drop, 243.65 break, 251.95 drop, 275.15 break, 283.40 drop, 299.30 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 28.55 | build | low |  | riser 3.1 s before the drop |
| 31.60 | drop | high | x1.61 |  |
| 54.85 | break | high | x0.58 |  |
| 63.10 | drop | high | x1.76 | peak: post-drop level 0.205, the track's highest (the next, 94.55, 95%) |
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

Tempo: 126.17 BPM, the main section's (the 45.70 peak drop to 56.75, 11 s): beat 0.4755 s, fold drift 0. The track speeds up through its length: its loud sections measure 126.05 (15.25) rising steadily to 127.56 (250.35), each with fold drift 0; the tracks logged in the same run hold steady (Dark Techno 122.00 throughout), so the rise is the track's own.

All: `"11.10 break, 14.20 build, 15.25 drop, 28.25 break, 30.50 drop, 41.55 break, 44.15 build, 45.70 drop peak, 56.75 break, 60.95 drop, 72.80 break, 76.10 burst, 83.80 burst, 91.35 drop, 117.60 break, 121.75 drop, 137.70 break, 144.50 burst, 152.05 drop peak, 163.10 break, 167.25 drop, 178.30 break, 182.40 drop, 193.40 break, 197.50 drop, 208.55 break, 212.65 drop, 223.60 break, 227.70 burst, 229.55 break, 234.30 build, 235.25 drop, 246.25 break, 248.80 build, 250.35 drop, 291.40 break, 296.75 break"`

High confidence only (no builds): `"11.10 break, 15.25 drop, 28.25 break, 30.50 drop, 41.55 break, 45.70 drop peak, 56.75 break, 60.95 drop, 76.10 burst, 83.80 burst, 91.35 drop, 117.60 break, 121.75 drop, 137.70 break, 144.50 burst, 152.05 drop peak, 163.10 break, 167.25 drop, 178.30 break, 182.40 drop, 193.40 break, 197.50 drop, 208.55 break, 212.65 drop, 223.60 break, 227.70 burst, 229.55 break, 235.25 drop, 246.25 break, 250.35 drop, 296.75 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 11.10 | break | high | x0.55 |  |
| 14.20 | build | low |  | riser 1.0 s before the drop |
| 15.25 | drop | high | x2.72 |  |
| 28.25 | break | high | x0.78 |  |
| 30.50 | drop | high | x1.50 |  |
| 41.55 | break | high | x0.58 |  |
| 44.15 | build | low |  | riser 1.5 s before the drop |
| 45.70 | drop | high | x2.41 | peak: post-drop level 0.235, the track's highest |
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
| 152.05 | drop | high | x2.28 | peak: post-drop level 0.233, 99.4% of 45.70's, inside the 2% margin; its 4 s and section means are the track's highest |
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

Tempo: 127.21 BPM, the main section's (the 30.25 peak drop to 58.10): beat 0.4716 s, fold drift 0. The track speeds up through its length: its loud sections measure 127.21 rising to 128.34 (210.75).

All: `"27.45 break, 30.25 drop peak, 58.10 break, 60.45 drop, 86.85 break, 90.60 drop peak, 101.75 break, 105.65 drop, 137.65 break, 142.20 build, 143.25 burst, 147.00 burst, 150.75 drop, 162.05 break, 165.80 drop, 176.65 break, 180.75 drop, 206.95 break, 210.75 drop, 217.90 break"`

High confidence only (no builds): `"27.45 break, 30.25 drop peak, 58.10 break, 60.45 drop, 86.85 break, 90.60 drop peak, 105.65 drop, 137.65 break, 143.25 burst, 147.00 burst, 150.75 drop, 206.95 break, 210.75 drop, 217.90 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 27.45 | break | high | x0.50 |  |
| 30.25 | drop | high | x2.54 | peak: post-drop level 0.153, the track's highest; the first drop, but after a loud opening (the track starts straight in), not the intro's |
| 58.10 | break | high | x0.42 |  |
| 60.45 | drop | high | x1.70 |  |
| 86.85 | break | high | x0.51 |  |
| 90.60 | drop | high | x2.77 | peak: post-drop level 0.152, 99.8% of 30.25's, inside the 2% margin |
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

### EclipseIndustrialHeartbeat

Industrial Heartbeat (Dark Techno) (EclipseIndustrialHeartbeat, length 303.16 s)

Tempo: 133.02 BPM, the main section's (the 155.30 peak drop to the low 198.60 break): beat 0.4510 s. Every loud section measures 132.99 to 133.04. Its fold drift is 0.21 s, about half a beat, from its last quarter alone: the kick fades out from about 193 before the 198.60 break, so the fold's loudest hit there is the off-beat; the first three quarters keep one phase.

All: `"11.35 drop, 14.55 drop, 72.00 break, 84.95 drop, 98.35 break, 99.40 break, 102.95 drop, 117.50 break, 124.60 drop, 149.50 break, 151.60 break, 155.30 drop peak, 198.60 break, 238.45 break, 241.90 drop peak, 284.30 build, 285.25 drop, 299.65 break"`

High confidence only (no builds): `"14.55 drop, 72.00 break, 102.95 drop, 117.50 break, 124.60 drop, 151.60 break, 155.30 drop peak, 241.90 drop peak, 299.65 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 11.35 | drop | low | x1.18 | the intro rising, no kick yet |
| 14.55 | drop | high | x1.44 | the kick comes in after the intro |
| 72.00 | break | high | x0.67 | kick drops out: a 31 s breakdown |
| 84.95 | drop | low | x1.27 | a swell inside the breakdown, no kick |
| 98.35 | break | low | x0.78 | step down before the drop |
| 99.40 | break | low | x0.79 | second step down before the drop |
| 102.95 | drop | high | x1.46 |  |
| 117.50 | break | high | x0.65 | kick drops out: a 7 s breakdown |
| 124.60 | drop | high | x1.57 |  |
| 149.50 | break | low | x0.79 | the kick stutters before the break |
| 151.60 | break | high | x0.48 |  |
| 155.30 | drop | high | x2.29 | peak: post-drop level 0.201, the track's highest |
| 198.60 | break | low | x0.86 | kick drops out (a 43 s breakdown); its pads stay loud, so the step is small |
| 238.45 | break | low | x0.63 | the dip before the drop |
| 241.90 | drop | high | x1.69 | peak: post-drop level 0.197, 98.2% of 155.30's, inside the 2% margin; the drop after the 43 s breakdown |
| 284.30 | build | low |  | riser 0.9 s before the drop |
| 285.25 | drop | low | x1.42 | the full mix back after 7 s of stuttered kick |
| 299.65 | break | high | x0.11 | outro fades to silence |

### EclipseGravityPulse

Gravity Pulse Through Endless Darkness (EclipseGravityPulse, length 173.77 s)

Tempo: 144.18 BPM, the main section's (the 79.40 peak drop to the low 120.55 break): beat 0.4161 s, fold drift 0. The earlier sections measure faster: 145.99 (26.35, 11 s) and 144.58 (52.75).

All: `"6.40 drop, 13.20 drop, 18.70 break, 26.35 drop, 37.15 break, 38.15 break, 39.50 drop, 42.60 drop, 45.50 burst, 49.75 break, 52.75 drop, 64.15 break, 66.10 drop, 76.05 break, 79.40 drop peak, 120.55 break, 126.00 drop, 132.70 drop, 157.70 break, 159.40 drop"`

High confidence only (no builds): `"18.70 break, 26.35 drop, 37.15 break, 52.75 drop, 76.05 break, 79.40 drop peak"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 6.40 | drop | low | x1.39 | intro step up |
| 13.20 | drop | low | x1.18 | small step up, the kick under it throughout |
| 18.70 | break | high | x0.57 |  |
| 26.35 | drop | high | x1.37 |  |
| 37.15 | break | high | x0.59 | start of a 15 s breakdown of short stabs |
| 38.15 | break | low | x0.81 | step down inside the breakdown |
| 39.50 | drop | low | x1.06 | 0.5 s stab inside the breakdown |
| 42.60 | drop | low | x1.14 | 0.6 s stab inside the breakdown, which carries on after it (set low by hand) |
| 45.50 | burst | low | x1.22 | 1.8 s loud block; 1.8 s loud block inside the breakdown |
| 49.75 | break | low | x0.69 | the quiet 3 s before the drop |
| 52.75 | drop | high | x2.10 |  |
| 64.15 | break | low | x0.90 | kick drops out for 2 s |
| 66.10 | drop | low | x1.14 | kick back; a small step |
| 76.05 | break | high | x0.65 |  |
| 79.40 | drop | high | x1.76 | peak: post-drop level 0.305, the track's highest (the next, 52.75, 95%) |
| 120.55 | break | low | x0.81 | kick drops out for 5 s; the pads keep the level up |
| 126.00 | drop | low | x1.17 | kick back; a small step |
| 132.70 | drop | low | x1.20 | back after a 0.4 s gap |
| 157.70 | break | low | x0.75 | the kick drops out 1.7 s before the drop (moved by eye from 156.00, where the level holds) |
| 159.40 | drop | low | x1.47 | the drop after the 1.7 s gap; a small step |

### EclipseDarkMatter

DARK MATTER Hard Techno (EclipseDarkMatter, length 250.04 s)

Tempo: 150.00 BPM, the main section's (the 230.65 peak drop to the low 238.60 break, 8 s): beat 0.4000 s, fold drift 0. Every loud section measures 150.00, the longer ones included.

All: `"1.55 drop, 4.10 build, 6.70 drop, 13.05 burst, 25.85 drop, 38.40 break, 51.45 drop, 73.65 break, 77.05 drop, 96.05 break, 103.25 break, 115.45 drop, 137.65 break, 141.10 drop, 153.65 break, 170.25 drop, 192.30 drop, 203.25 break, 205.05 drop, 228.75 break, 230.65 drop peak, 238.60 break, 243.10 drop, 248.25 break"`

High confidence only (no builds): `"25.85 drop, 38.40 break, 51.45 drop, 73.65 break, 77.05 drop, 96.05 break, 115.45 drop, 137.65 break, 141.10 drop, 153.65 break, 228.75 break, 230.65 drop peak, 248.25 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 1.55 | drop | low | x1.82 | the intro fading in from the track's start, not a drop (set low by hand) |
| 4.10 | build | low |  | riser 2.6 s before the drop |
| 6.70 | drop | low | x1.44 | intro step up |
| 13.05 | burst | low | x1.47 | 2.8 s loud block; a stab at 13.05 to 13.35 in the intro, then a mid level |
| 25.85 | drop | high | x1.89 | the first loud kick hit (moved by eye from 25.95: the refinement's search began after it) |
| 38.40 | break | high | x0.68 |  |
| 51.45 | drop | high | x1.53 |  |
| 73.65 | break | high | x0.40 |  |
| 77.05 | drop | high | x2.25 |  |
| 96.05 | break | high | x0.62 |  |
| 103.25 | break | low | x0.79 | after a 0.3 s stab at 102.65 inside the breakdown |
| 115.45 | drop | high | x1.55 |  |
| 137.65 | break | high | x0.53 |  |
| 141.10 | drop | high | x1.54 |  |
| 153.65 | break | high | x0.61 | start of a 75 s stretch at mid and then full energy, with the kick |
| 170.25 | drop | low | x1.36 | step up to the full level, gradual from 166 (placed by eye) |
| 192.30 | drop | low | x1.54 | the full mix back after 3 s of kick alone, as 205.05 (placed by eye) |
| 203.25 | break | low | x0.71 | 1.5 s of kick alone |
| 205.05 | drop | low | x1.52 | the full mix back after the kick alone |
| 228.75 | break | high | x0.70 | kick drops out (after 4 s at a lower level from 224.35) |
| 230.65 | drop | high | x1.70 | the log jumps from 230.50 to 230.62 with no rows between, so the first hit is within that 0.13 s; peak: post-drop level 0.406, the track's highest (the next, 115.45, 88%) |
| 238.60 | break | low | x0.67 | step down; a rise follows |
| 243.10 | drop | low | x1.31 | the end of the rise; a small step |
| 248.25 | break | high | x0.29 | outro fades to silence |

### EclipseAcidWasteland

Industrial Techno : Acid Wasteland (EclipseAcidWasteland, length 194.00 s)

Tempo: 138.90 BPM, the main section's (the 131.80 peak drop to 191.20): beat 0.4319 s, fold drift 0.02 s; the placed bursts' beat for that section ("Placed bursts"). The first section measures 137.44 (13.80 to 25.70; 137.5 over 14 to 104 s) and the kick alone 140.09 (114.70).

All: `"13.80 drop, 25.70 break, 27.75 burst, 27.80 drop, 41.70 burst, 55.70 burst, 69.65 burst, 83.60 burst, 97.55 burst, 104.65 break, 108.85 break, 114.70 drop, 129.80 break, 131.80 drop peak, 145.60 burst, 159.45 burst, 173.25 burst, 187.10 burst, 191.20 break"`

High confidence only (no builds): `"13.80 drop, 27.75 burst, 41.70 burst, 55.70 burst, 69.65 burst, 83.60 burst, 97.55 burst, 104.65 break, 114.70 drop, 129.80 break, 131.80 drop peak, 145.60 burst, 159.45 burst, 173.25 burst, 187.10 burst, 191.20 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 13.80 | drop | high | x1.79 | the kick comes in after the intro; not a peak: its post-drop level (0.125) is the track's highest, but it is the kick's first entry after the intro |
| 25.70 | break | low | x0.81 | a 2 s kick gap in the steady first section; its drop back is small, so the pair stays out (set low by hand) |
| 27.75 | burst | high |  | placed, not detected: the phrase start 1 x 8 bars after 13.80 (13.80 + 1 x 32 x 0.4363 s) |
| 27.80 | drop | low | x1.19 | kick back after the 2 s gap, on the 27.75 phrase start |
| 41.70 | burst | high |  | placed, not detected: the phrase start 2 x 8 bars after 13.80 (13.80 + 2 x 32 x 0.4363 s) |
| 55.70 | burst | high |  | placed, not detected: the phrase start 3 x 8 bars after 13.80 (13.80 + 3 x 32 x 0.4363 s) |
| 69.65 | burst | high |  | placed, not detected: the phrase start 4 x 8 bars after 13.80 (13.80 + 4 x 32 x 0.4363 s) |
| 83.60 | burst | high |  | placed, not detected: the phrase start 5 x 8 bars after 13.80 (13.80 + 5 x 32 x 0.4363 s) |
| 97.55 | burst | high |  | placed, not detected: the phrase start 6 x 8 bars after 13.80 (13.80 + 6 x 32 x 0.4363 s) |
| 104.65 | break | high | x0.21 | a 10 s near-silent breakdown |
| 108.85 | break | low | x0.88 | step down inside the breakdown |
| 114.70 | drop | high | x6.21 | the kick alone comes back after the breakdown |
| 129.80 | break | high | x0.49 | a 2 s gap |
| 131.80 | drop | high | x2.18 | the full mix back after the gap; peak: post-drop level 0.119, 95% of 13.80's: the track's main drop, the full mix back after its deepest breakdown (104.65), its section's mean (0.138) over the first section's (0.132) |
| 145.60 | burst | high |  | placed, not detected: the phrase start 1 x 8 bars after 131.80 (131.80 + 1 x 32 x 0.4320 s) |
| 159.45 | burst | high |  | placed, not detected: the phrase start 2 x 8 bars after 131.80 (131.80 + 2 x 32 x 0.4320 s) |
| 173.25 | burst | high |  | placed, not detected: the phrase start 3 x 8 bars after 131.80 (131.80 + 3 x 32 x 0.4320 s) |
| 187.10 | burst | high |  | placed, not detected: the phrase start 4 x 8 bars after 131.80 (131.80 + 4 x 32 x 0.4320 s) |
| 191.20 | break | high | x0.32 | outro fades to silence |

### EclipseHardstyle

Hardstyle (EclipseHardstyle, length 127.56 s)

Tempo: 151.00 BPM, the main section's (the 92.60 peak drop to 118.10): beat 0.3973 s, fold drift 0. Every loud section measures 151.00 to 151.04.

All: `"2.55 drop, 8.30 break, 9.90 drop, 22.50 break, 29.00 drop, 41.45 break, 45.55 break, 49.05 drop, 54.45 drop, 78.35 break, 91.05 break, 92.60 drop peak, 118.10 break"`

High confidence only (no builds): `"8.30 break, 9.90 drop, 22.50 break, 29.00 drop, 41.45 break, 54.45 drop, 78.35 break, 92.60 drop peak, 118.10 break"`

| time | kind | confidence | jump | note |
|---|---|---|---|---|
| 2.55 | drop | low | x1.46 | intro: the level settling after the track's first sound at 0.40 |
| 8.30 | break | high | x0.83 | the quiet 1.6 s before the first drop |
| 9.90 | drop | high | x3.10 | not a peak: post-drop level 0.323, 98.6% of 92.60's, but the first drop, 10 s in after the intro |
| 22.50 | break | high | x0.69 |  |
| 29.00 | drop | high | x1.24 |  |
| 41.45 | break | high | x0.48 |  |
| 45.55 | break | low | x0.78 | step down inside the breakdown |
| 49.05 | drop | low | x1.07 | small lift inside the breakdown |
| 54.45 | drop | high | x2.02 | the first loud hit after 0.4 s of near silence |
| 78.35 | break | high | x0.62 | start of a 13 s half-energy stretch, the kick under it |
| 91.05 | break | low | x0.87 | the quiet 1.5 s before the drop |
| 92.60 | drop | high | x2.02 | peak: post-drop level 0.328, the track's highest; the last drop, after the half-energy stretch |
| 118.10 | break | high | x0.02 | outro fades to silence; the last loud kick is at 118.05 (moved by eye from 118.70, where the step windows met the fade) |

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
- The party set (hard techno) keeps its kick under most of each track, so its breakdowns are shorter or lower in
  contrast than the club set's, and many of its steps are small. The least sure, by track: Industrial Heartbeat's
  198.60 to 241.90 (kick out, pads loud, its break low) and 285.25 (back after a stutter); Gravity Pulse's whole
  stretch after 79.40 (one long loud part whose dips are all low) and its 37.15 to 52.75 breakdown of stabs; Dark
  Matter's 153.65 to 228.75 (mid energy, then full, its steps low or placed by eye); Acid Wasteland's placed bursts (phrase
  starts in steady sections, not heard moments) and its 114.70 drop (the kick alone back, the full mix only at 131.80); Hardstyle's 78.35 to 92.60 (half energy with the kick).
- Short fills of about 1 s (the kick gone for a beat or two, as Hardstyle 66 and 104) are not marked: the 2 s step
  windows smooth them away.
- Track lengths are the AudioPlayer's TimeLength (Dark Techno 367.68, Dark House 304.44, Techno Pulse 300.36, Minimal 219.92,
  Modern Techno 227.88; Industrial Heartbeat 303.16, Gravity Pulse 173.77, Dark Matter 250.04, Acid Wasteland 194.00,
  Hardstyle 127.56).
