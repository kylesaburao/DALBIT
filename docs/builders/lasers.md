# lasers: the laser and show engine, and the stadium's interior lighting zone

## Pause record (2026-11-17, form: hand-over to director session d2)

- **Phase / step:** brief 76 (laser patterns): the six packages are written on their own branches and none is
  integrated. Briefs 77 and 78 are live on main.
- **Done this session (dir5):**
  - `lasers-77` (briefs 77+78) rebased and landed: main e2e4ddacd (suites 215 passed, 0 failed; gate ALL PASS,
    baseline unchanged). Its stale area-file commit was dropped in the rebase (this file is newer). No new Play was
    needed: main's Kit changes since its Play touched neither `Interiors.Entries.Stadium` nor the Shake values.
  - The director's answers to the open questions are recorded as brief 76 round 4, items 21 to 23
    (`docs/prompts/76-laser-patterns.md`, "director, keeps today's build"), committed with this record.
- **Place:** none (TestPlace6 was not open in dir5). The earlier TestPlace6 build was unsaved, so item 13's Play
  needs the Building and the stadium rebuilt there first.
- **Branches** (all pushed to origin; none merged; each based on 3b19af812):
  - `lasers-76` f912ea4ae: the skeleton (S0 to S0g), the integration branch.
  - `lasers-76-cap` 1d3659d7d (WIP): FLASH_CAP_RATE 20, Tolerance a quarter of the gap, lamp on-time from
    `Show.Flash.OnSeconds` 0.025, punch look values. rave_bus (6) and rave_hook (3) fail: the RaveMock FlashOn
    change or a real change under the 20/s cap, not yet told apart.
  - `lasers-76-sync` 7409cfbf9: LaserSync, syncPlace, synced fan moves, item 16 (laser_sync, laser_fan_moves pass).
  - `lasers-76-score` 9b7129083: menus, same-family accent, sync pick, strobe lattice, LaserForce (25/0 and 16/0
    before its last edits).
  - `lasers-76-chase` 94ac0544c: room chase, call and response, stack up, zigzag, waterfall, starfield (139/4; the 4
    pass at 20/s).
  - `lasers-76-snap` e39a39181: beat snaps, strobe lattice, shockwave, pinwheel, wipe (79/0).
  - `lasers-76-fire` 1264d9c59: LaserFire, chop and latch, downbeat hits, flare and level, onsets (laser_fire 26/0,
    laser_fan 61/0; laser_engine not rerun).
  - Main moved 80+ commits since 3b19af812; the only overlapping files are `studio/build/Kit.luau` (all branches)
    and `studio/Workspace.README.lua` (cap). Rebase `lasers-76` onto origin/main first.
- **Held work:** none uncommitted. No runs or helpers are running. Old dir4 worktrees are still on disk under
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/035226ac-9951-41ff-8e5d-66e8e6db5ace/scratchpad/lasers/`
  (all clean); remove them with plain `git worktree remove` when no longer wanted.
- **Resume, first action:** rebase `lasers-76` onto origin/main, then merge the packages onto it in order: cap (the
  others' tests need 20/s), then sync, score, chase and snap, then fire. Apply round 4 while integrating: in score,
  fix `stepOf` LEVELS so a STAFF force at room level draws; in fire, a missing RoomShow means no gate (StadiumLasers
  fires as before brief 76, never dark). Run the laser suites once on the integration, fix them (rave_bus,
  rave_hook, laser_engine first), run the gate, then ask the director for the regeneration hold and regenerate
  PreparedNumerics (the movement-data procedure). Item 13's Play waits for a place.
- **Open questions:** none (round 4 answered them).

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
