# ECLIPSE light cues: lag analysis and tools

The club rig's drop detection trails the music; `lag-report.txt` has the estimate, the options and the
chosen fix (per-track cue maps, approved for after the publish). Run the tools from the repo root:

- `tools/sim_lag.py <log.csv>`: the detector's update equations on steps, ramps and a kick model, then a
  replay of a logged run.
- `tools/sweep.py`, `tools/measured.py`, `tools/peek.py`: the averages sweep, onset to detection, and the
  loudness spread, on the 5c1 laser log (`docs/detail-notes/5c1-tools/laser/laserlog.csv`).
- `tools/analyze.py <log.csv>`: drops in a logged run.
