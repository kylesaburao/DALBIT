# lasers: the laser and show engine, and the stadium's interior lighting zone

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

## Place and worktrees

- Test place: TestPlace6 (placeId 108603495422362, Rojo port 34878, checkout `k-bbq-roblox-testplace6`). Its Building
  was built fresh on 2026-11-16 (it had no `Workspace.Dalbit`); `DalbitSeoul` is to be checked against main before a
  stadium Play. Six stale scripts main deleted (incl. `ReplicatedStorage.DalbitClub.RaveRigLasers`) are deleted in the
  place before the first Play.
- Worktrees under the session scratchpad `lasers/`: `77` (branch `lasers-77`), `76` (branch `lasers-76`, the brief 76
  integration branch).

## Live

Nothing yet.

## In flight

- **Briefs 77 and 78** (`lasers-77`): Stadium AmbientScale 0.55, EnvironmentDiffuseScale 0.65; ShakeAngle 0.6539,
  ShakeMove 0.07475. Runtime Kit values only, no constructor reads. Play captures pending (bowl at night and day, floor
  and stands; shake in ECLIPSE's pit and the stadium floor, slider 0% off).
- **Brief 76** (`lasers-76`): S0 skeleton (names, Sync modes, families, types, draw dispatch by shape, stub modules
  LaserSync, LaserFire, LaserChaseShapes, LaserSnapShapes, Kit keys), then packages: sync, fire and flare, score,
  two shape packages, flash cap and looks; one integration candidate with a numerics regeneration (every
  `Show/Laser/*` module and `Show.Flash.MaxRate` are numerics inputs). The regeneration hold is asked of the director
  and coordinated with npc-clock.

## Settled for brief 76 (items 16-20 and the director's Q4)

- Main: every laser at 1 beam (`Kit.LaserEngine.MainAllLasers`).
- The downbeat hit takes the peak burst's whole-rig exemption from the beam caps; the strobe lattice stays capped.
- The flash limit is 20 a second everywhere, the hall's HallPulse included.
- Tracks re-pick their signature hero from the bigger set.
- Lamp on-time 0.025 s at runtime (`Kit.ClubLife.Show.Flash`), no Build turn; `FLASH_ON` unchanged.
- Readings unopposed: chopped coloured beams count as flashes; chopping applies to every shape outside intro and calm;
  "same family" is a family table falling back to the hero's own shape; Kaleidoscope uses azimuth quarters about the
  floor centre; brightness rises at every level and phase; the build speeds up per bar.

## Coordination

- sky-car: Kit split. Detail stays in `Kit.luau` for now; LaserEngine and LaserTracks moves to club config are this
  area's, later. ClubLife and Atmosphere edits land where they are.
- quality (aba31838cf4b2ae1f): q70-buildperf may touch RigSession, RigClub and RigStadium; it will name the lines.
- rust: brief 76 touches none of the Seoul Production generator's Kit inputs.

## Open

- From b5-lasers: `pattern_probe` and room-wide onset counts; item 61's Play items; the old FlashMaxRate attribute is
  already gone.
