# lasers: the laser and show engine, and the stadium's interior lighting zone

## Current state (2026-11-17, director session d2)

- **Phase / step:** brief 76 (laser patterns) is integrated, fixed and regenerated on `lasers-76-eng`, waiting for
  d2's go to run the landing set and land.sh. Item 13's Play follows the landing, in TestPlace6 (closed until then;
  the Building and stadium need a rebuild there by this area's moonlight-writer).
- **Done this session:**
  - The six packages cherry-picked in order (cap, sync, score, chase, snap, fire) onto `lasers-76` rebased on main
    (ad319c375). The laseraims fixture's room methods: chase's `Steps`, snap's `Poses`, `Lattice`, `Wheel`
    (pinwheel), `Line`.
  - Three fix packages stacked on `lasers-76-eng`: fixcap (rave_bus and rave_hook test stimuli at the 20/s gap;
    production unchanged; the reviewer checks them), fixscore (item 21: Room in stepOf's LEVELS; a test bug in the
    reshuffle check), eng (item 22's steady frame with no RoomShow under the refuse gate;
    `LaserSnapShapes.darkByDesign`; the whole-rig hit as the venue sweep with the facing rule; the dark-accent
    facing fallback; LaserFit's even turns, runs keyed by drawn shapes, the accent's own Turns record).
  - The director's decisions are in brief 76 round 4 and item 20's builder's readings; item 13's Play cut is under
    item 13.
  - Narrowed set green (24/0); gate ALL PASS (ab4bacc19); PreparedNumerics regenerated (324de16e1: dependency
    digests only, the scene numerics unchanged; check PASS).
  - The dir5-era worktrees: the six package worktrees, `77` and `pause-docs` removed clean. `pause` was
    force-removed holding an uncommitted older draft of this file, against BUILDER.md "No forced discards"; main
    held the newer record, so nothing was lost.
- **Next:** on d2's go, the landing set (which_suites' list) and land.sh (it stops for the show data: send d2 the sha
  and range; dir5 clears it). Then item 13's Play (3 captures, 4 reads), then this file and the reviewer items.
- **Reviewer items:** the fixcap test changes; the LaserFit thinning change (kept units on existing tracks after the
  first run); runs keyed by drawn shapes.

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

- Beside the repo, `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-lasers/`:
  - `76-eng` (`lasers-76-eng`): the landing branch, every fix stacked;
  - `76` (`lasers-76`, the integration at ad319c375), `76-fixcap`, `76-fixscore`: already stacked onto `76-eng`;
  - `76-common.md`: the shared rules the packages followed (brief items 16-23 and "Settled" carry them);
  - `tp6-old/`: the old TestPlace6 size-compare files.
- The package branches (`lasers-76-{cap,sync,score,chase,snap,fire}`) stay on origin as the record.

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

- **Rig rework, its own pass after brief 76** (the user, DECISIONS 929cfb1fe; rules.md "Building in the place": move
  one root, not each part). Starts with a short Opus design look at frame rate (models with roots, pan and tilt
  sub-assemblies, anchored PivotTo against BulkMoveTo). The ring hangers are the stated exception. The audit's
  per-part moves:
  - `studio/club/client/ClubRigHeads.luau:133-144` (pose) and `:215`: club heads' pan and tilt parts each framed,
    one BulkMoveTo.
  - `studio/club/client/StadiumHeads.luau:318-335` (place; offsets `:169-176`): stadium heads' pan, tilt and cone
    carrier parts.
  - `studio/club/client/StadiumRig.luau:487`: the per-frame BulkMoveTo every stadium item lands in.
  - `studio/club/client/StadiumRings.luau:349-358` (queueRiders): each part of each ring-mounted fixture.
  - `StadiumRings.luau:365-380` (queueMembers): hangers, cross members, PA carriers stretched between rings (the
    exception: a deform).
  - `StadiumRings.luau:385-398` (queueRams): PA ram sleeve, rod and bracket.
  - `StadiumRings.luau:325-328` (drop): a streamed-out ring part restored on its own.
  - Borderline, single parts: `StadiumCones.luau:569-570` (floor pool), `ClubRigHaze.luau:281` (haze patches).
- **Hanmadang warning** (quality's MOONLIGHT Play, d2): "RigStadium (hanmadang): no music player for zone Hanmadang;
  the rig rests dark" was logged while the rig was lit. Read-only diagnosis after the brief 76 landing: startup order
  or a real miss, and the smallest fix.
- **STAFF panel room row:** `ClubLightsNames.Laser.LEVELS` has no "room", so a room force can't be pressed (the
  engine draws one, item 21). Next pass, not brief 76 (d2).
- From b5-lasers: `pattern_probe` and room-wide onset counts; item 61's Play items.
