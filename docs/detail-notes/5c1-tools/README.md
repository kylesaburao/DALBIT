# 5c1 test tools and data

Kept from b2's 5c1 session so a later session can rerun or extend the tests. None of
these files ship: they are not mapped by Rojo and nothing in the place requires them.

- `laser/laserlog.csv`: one full loop (227.9 s) of the club's set, logged on the
  client in Play at 10 Hz: t, track_pos, raw RmsLevel, swell (ClubRig's
  twice-smoothed level), fast and slow averages (DropFast 0.6 s, DropSlow 4 s),
  strobe and beam state. The source for HALO_LEVEL_LO/HI (the swell's p5/p95) and
  the CLUB_BURST_* values.
- `laser/analyze.py`: the percentiles and the peak-rule table from that log.
- `laser/sim_burst.py`: ClubRig's burst rule ported to Python; on the log it gives
  5.09 bursts/min, on 0.233 of the time (drops plus peaks).
- `wash/wash-test.client.luau`: the Play-mode client test of the colour wash
  (item 17), generated from a ClubRig draft. It disables the live ClubRig, runs
  the proposed loop and cleans up with `_G.WashTest.stop()`. Test-only.
- `tablelights/`: the table-puck test harnesses (item 15). `assemble.sh` builds
  `test-B.luau` (a puck on a clone of HighTop_4) and `test-B-cocktail.luau` (a
  puck on Banquette_1's middle table); `stage2-camera.luau` moves the editor
  camera before a capture (local lights render from the editor camera);
  `stage2-cleanup.luau` removes every TableLight_* model and prints the snapshot
  line.
