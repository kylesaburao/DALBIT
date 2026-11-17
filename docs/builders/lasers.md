# lasers: the laser and show engine, and the stadium's interior lighting zone

## Pause record (2026-11-17, form: pause)

- **Phase / step:** brief 76 (laser patterns): the six packages are written on their own branches and none is
  integrated. Briefs 77 and 78 are Play-checked and reviewed but NOT on main: their land.sh was stopped at the pause
  during its suites (nothing pushed to main).
- **HEAD:** this record lands docs-only on main. Every branch below is pushed to origin, and no work is left
  uncommitted.
- **Place:** TestPlace6 (placeId 108603495422362), Edit mode, not saved.
  - Building: built fresh (57,474 parts).
  - Whole Seoul root: swapped in by `Build5o.swap("seoul")`, every section at 4ba9a42047eb, 220,968 parts.
  - Total: 278,445 BasePart.
  - Six stale scripts deleted (main had already deleted them). Size digest 57/57.
  - No backups or half-built folders. The place is unsaved, so a reopen loses the stadium and the Building.
- **Transient changes left in the place:** none (the playtest cleared its ClubShakeScale attribute).
- **Done:**
  - Briefs 77 and 78 (`lasers-77`: AmbientScale 0.55, EnvironmentDiffuseScale 0.65; ShakeAngle 0.6539, ShakeMove
    0.07475).
    - Suites: all 222 passed; prepared freshness PASS.
    - Play on TestPlace6:
      - the bowl factors read 0.55 / 0.65 inside the bowl, by day and by night;
      - the shake is live in ECLIPSE's pit and on the stadium floor, and off at a 0% slider;
      - no script errors.
    - Reviewer: all 4 captures PASS. The night floor reads near-black in a red phase, mostly the show phase and the
      floor's own dark navy.
    - Captures (local only): `docs/76-captures/hanmadang-{day,night}-{floor,outer-ring}.jpg`.
  - Brief 76 skeleton on `lasers-76` (S0 to S0g, f912ea4ae, laser suites green).
- **Half done (brief 76):** each package branch is rebased on `lasers-76` and pushed:
  - **`lasers-76-sync` 7409cfbf9:** LaserSync, syncPlace, synced fan moves, item 16. The laser_sync and
    laser_fan_moves suites pass when run directly. run_suites and the gate have not run.
  - **`lasers-76-fire` 1264d9c59:** LaserFire, the chop and latch, downbeat hits, the whole-rig hit, flare and level,
    and onsets. laser_fire passes 26/0 and laser_fan 61/0. The rewritten laser_engine has not been rerun (its last run
    had 4 failures, which the rewrite targets). The gate has not run.
  - **`lasers-76-score` 9b7129083:** menus, the same-family accent, the sync pick, the strobe lattice after the peak
    burst, LaserForce ready-filtered. laser_score passes 25/0 and laser_force 16/0 before the last edits; not rerun
    since. The gate has not run.
  - **`lasers-76-chase` 94ac0544c:** room chase, call and response, stack up, zigzag, waterfall, starfield.
    laser_chase_shapes passes 139/4, and the 4 pass at FLASH_CAP_RATE 20. laser_aim_windows passes. The gate has not
    run.
  - **`lasers-76-snap` e39a39181:** beat snaps, strobe lattice, shockwave, pinwheel, wipe. laser_snap_shapes passes
    79/0 and aim windows pass. run_suites and the gate have not run.
  - **`lasers-76-cap` 1d3659d7d (WIP):**
    - FLASH_CAP_RATE 20; Tolerance a quarter of the gap; lamp on-time from `Show.Flash.OnSeconds` 0.025 at runtime;
      punch look values (starting values); tests.
    - rave_bus (6 failures) and rave_hook (3 failures) fail. The cause may be the RaveMock FlashOn change (not rerun)
      or a real change under the 20/s cap.
    - The gate has not run.
- **Resume, first action:** a new lasers builder lands `lasers-77` (pushed at 26dade92e and a8a851d94 on top of the
  old main: rebase, `tools/land.sh lasers-77`; its Play and review already passed, so no new Play is needed unless
  the rebase brings in changes to the same Kit entries). Then it merges the six package branches onto `lasers-76` in this order:
  1. cap (the others' tests need 20/s);
  2. sync, score, chase and snap;
  3. fire.
  It then runs the laser suites once on the integration, fixes them, runs the gate, and asks the director for a
  regeneration hold. It regenerates PreparedNumerics (the movement-data procedure) and runs brief 76 item 13's Play
  on TestPlace6 (rebuild it if the place was reopened unsaved).
- **Open questions for the director or user:**
  1. Score:
     - The strobe lattice plays on the drop slot after the peak burst (on techno that slot is 8 bars).
     - Shockwave isn't limited to the downbeat slot.
     - A STAFF force at the room level draws nothing (stepOf LEVELS).
  2. Fire:
     - With no RoomShow, StadiumLasers passes a refuse-all gate, so chopped stretches go dark: should a missing room
       mean no gate?
     - A merged onset is all-or-nothing.
     - A STAFF force is never chopped.
  3. Main sections no longer play ripple and roll (static at 1 beam), the consequence of item 16. The director was
     to be told.

Started 2026-11-16 by the director (session dir4). Earlier owners' state: `docs/builders/b5-lasers.md` (flash cap,
rapid firing, tower shapes) and `docs/builders/b6-club.md` (the club and stadium rig, the movement-data procedure).

## Area

- The laser engine on both venues: `studio/club/client/Show/Laser/` (LaserScore, LaserNames, the fan, group and venue
  shapes, LaserFrame, LaserDraw, LaserPlan*, LaserField*), `Kit.LaserEngine`, `Kit.LaserTracks`.
- The per-emitter flash limit for lasers and lamps: `Kit.Detail.FLASH_CAP_RATE`, `Kit.ClubLife.Show.Flash`,
  FlashGuard and the lamps' gates (brief 55 items 6, 7, 23; brief 76 items 5, 8).
- The compiled show plans and PreparedNumerics when a laser or flash change moves them (the movement-data procedure,
  `docs/detail-notes/45-precomputed-shows/README.md`).
- The stadium's interior ambient zone: `Kit.Atmosphere.Interiors.Entries.Stadium` (brief 65, brief 77).
- The club camera shake values, `Kit.ClubLife.Client` Shake* (brief 78).

## Worktrees and branches

- Scratchpad (session 035226ac) `lasers/`:
  - `77` (`lasers-77`);
  - `76` (`lasers-76`, the integration branch);
  - `76-sync`, `76-fire`, `76-score`, `76-chase`, `76-snap`, `76-cap`;
  - `pause`.
- Every branch is pushed to origin. The worktrees may be gone after the session; the branches are the record.
- The shared common rules the packages followed were in the scratchpad's `76-common.md`. The brief, items 16-20 and
  "Settled" below carry them.

## Brief 76: the shared surface on `lasers-76` (S0 to S0g)

- **LaserNames:**
  - `Level.Room` for 11 room shapes.
  - `Sync` {Together, Mirrored, Wave, Kaleidoscope}.
  - `Family` {FanSweep, Chase, Snap, Sheet, Radial} and `FamilyOf`.
- **LaserDraw:**
  - Dispatches by shape (`drawsByShape`, `isReady`, `oneBeam`).
  - Each shape module exports `Shapes`, `Ready`, `OneBeam` and `evaluate`.
- **Types:**
  - Optional fields: `Step.sync`, `Step.fire`, `Step.hit`, `Frame.sync`, `BeamOut.flare`, `BeamOut.level`,
    `Beam.level`, `Engine.lastBeat`.
  - `Layout.syncPlace {side, waveRank, quarter}`.
- **Kit.LaserEngine:**
  - `Shapes.Sync`, `Shapes.Room.{Chase,Snap}`.
  - `Engine.{MainAllLasers, DownbeatHitWholeRig, Fire, Flare}`.
  - `Kit.ClubLife.Show.Flash.OnSeconds` 0.025.

## Settled for brief 76 (items 16-20 and the director's Q4)

- Main: every laser at 1 beam (`Engine.MainAllLasers`).
- The downbeat hit takes the peak burst's whole-rig exemption from the beam caps; the strobe lattice stays capped.
- The flash limit is 20 a second everywhere, the hall's HallPulse included.
- Tracks re-pick their signature hero from the bigger set.
- Lamp on-time is 0.025 s at runtime (`Kit.ClubLife.Show.Flash.OnSeconds`), with no Build turn; `FLASH_ON` is
  unchanged.
- Readings no one opposed:
  - chopped coloured beams count as flashes;
  - chopping applies to every shape outside intro and calm, except Chase-family shapes, strobe_lattice and
    shockwave, which fire themselves;
  - "same family" means `FamilyOf`, falling back to the hero's own shape;
  - Kaleidoscope uses azimuth quarters, and a laser with no counterpart stays dark;
  - Hanmadang's stage front is its main DJ set's `Facing`;
  - brightness rises at every level and phase;
  - the build speeds up per bar.

## Coordination

- **sky-car:** Kit split. Detail stays in `Kit.luau` for now. The LaserEngine and LaserTracks moves to club config
  belong to this area, later. ClubLife and Atmosphere edits land where they are.
- **quality:** q70-buildperf may touch RigSession, RigClub and RigStadium.
- **rust:** brief 76 touches none of the Seoul Production generator's Kit inputs.
- **gust:** owns brief 79's park entry in `Kit.Atmosphere.Interiors`.

## Open

- From b5-lasers: `pattern_probe` and room-wide onset counts; item 61's Play items.
