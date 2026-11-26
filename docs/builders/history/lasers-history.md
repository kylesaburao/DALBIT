# lasers: older area-file sections

Moved from `docs/builders/lasers.md` at the 2026-11-25 pause.

## Earlier state (2026-11-19, director session dir6)

- **Live on main:** the flash hold and stadium drop fix (brief 76 items 24 and 25) as f01823851; the scene data
  regenerated at 642bd5099; Rust `numerics generate` replacing generate_numerics.py (079640889..6445f4530).
- **Track structure analysis (brief 76 items 26 to 29), live at 91aa777a8.**
  - `tools/rs/trackanalysis` labels sections from bar features (rms, bass, mid, high and a beat-rate kick) against each
    track's own groove level (its 75th percentile).
  - A breakdown is a low run of 8 bars or more; a shorter low run is a fill and merges into main.
  - A drop is the first 8 bars of a full run after a breakdown or after an intro of 8 bars or more; the rest of that run
    is main.
  - A track that never breaks down drops at its peak: the loudest 8 bars of its loudest full run, snapped to a phrase
    line within 1 dB. Show/DropFallback is deleted.
  - The phrase phase comes from a vote of the kick returns.
  - Level-only tracks ignore the kick: the 7 weak-kick tracks (VoltageEuphoria, ReactorSurge, IgniteTheHorizon,
    EtherealHardstyle, UndergroundRave, TechnoRave, RisingBeyondTheStars) and PlainHardstyle (a striped kick).
  - All 39 tracks: drop 43.6% to 11.2%, main 45.7% to 57.9%, calm 10.0% to 28.0%. Dark Techno has one drop, at 236 s.
  - Against the hand cue maps, 60 of 62 drop moments hit within one bar. The two misses (TechnoPulse 30.5 s,
    AcidWasteland 114.7 s) were accepted by the director.
  - TrackCues fires a Break only when a breakdown or outro run starts.
  - LaserField leaves a target at its own laser's foot dark without a warning.
  - RaveShow lands a ledge head's missed beam on its other floor.
  - The calm look stays as it is (the user, item 29).
  - The TestPlace Play at ea1f67c79, run by a playtest agent (sonnet), passed the drop, the groove and the console.
  - The design is the analyst's (fable); the build is an implementer's (fable).
- **Leftovers:**
  - `rave_runner`'s `WASH_FROM` (studio/club/tests/rave_runner.luau:59) is a fixed sample time tied to today's labels;
    it moves on the next analysis change.
  - `laser_engine_named`'s lone-group check and `laser_fit` scan ECLIPSE's track list for their first case, not main's
    one sampled track.
  - For the user's ear (no Play case):
    - over-calm tracks: RisingBeyondTheStars 93 of 140 bars calm, LegendaryHardstyle 74 of 118, StadiumHardstyle 69
      of 134, OverdriveRave 67 of 149, GlassHorizon 42 of 78;
    - UndergroundRave reads 194 or 97 bpm and the logs can't tell which (at 97 its drop is 4 real bars);
    - StadiumRave's peak drop sits at its start (0.84 s), by the rule.
  - The profile-inputs.json files under 45-precomputed-shows still list DropFallback; profile_prepare.py writes them
    as recorded hash lists.
  - Not built: the Foote novelty pass; RaveShow's blend-target floor (it needs ShowCore's private transition windows);
    the audio-file route (the user would supply the files).
- **Worktrees:** structure, structure-cues and structure-land are removed. `structure-notes/` beside the repo holds
  the final analysis report.

## Pause record (2026-11-18, closeout for director session d2)

- **Brief 76 is live on main** (78809b4f7, landed by d2; gate ALL PASS). Item 13's Play ran in TestPlace6 at
  3978fda97: ECLIPSE main bursts, stadium intro steady, the build quickening and the whole-rig white downbeat hit all
  passed; REDUCE MOTION showed 0 flashes. The stadium drop failed (it stayed lit between hits); the cause was the
  engine's catch-up rule at low frame rates, fixed in the follow-up below. A reviewer passed the 3 captures with nits.
- **The follow-up (brief 76 items 24 and 25, plus the Play's fixes)** is on `lasers-24-hold` at d5ffb8231 (pushed;
  the fix is cbb87e3ed, d5ffb8231 an empty WIP marker), based on 3978fda97, so it needs a rebase onto main. d2 said
  the user wants it pushed to main with no Play ("Skip the test play and just get it in") and that d2 rebases and
  pushes it. It holds:
  - the flash hold: `Kit.LaserEngine.Engine.Fire` FramesPerSecond 60, HoldFrames 4, PeakHoldFrames 3, OnShare 2/3,
    PeakDivisors {3, 6} (item 25: triplet steps in a drop's first bar only); OnBeats removed; LaserFire.floors and
    halving; builds and main snap to whole bursts per bar (LaserFire.onBar);
  - the stadium drop fix: LaserFrame.burstOn keeps the shown burst (Engine.lastBurst), so an off frame separates two
    bursts at low frame rates; a step of a burst gap or more is a jump and clears it;
  - group_chase: a lone laser alternates on and off by chase step (d2's option 1);
  - a drop accent goes dark with a hero that is dark by design; `LaserField.fits` leaves an unholdable snap beam dark;
  - the strobe lattice and room chase are floored by the hold;
  - the sliver rule (pieceHolds) was tried and removed (d2).
- **Its checks:** laser_engine passes 72/0 run directly (the implementer's log, not run_suites); eclipse_spans and
  laser_chase_shapes pass; the other suites passed before the last engine changes. Not yet run on the final tip: the
  ten suites together (laser_fire, laser_engine, laser_snap_shapes, laser_chase_shapes, laser_group_shapes,
  laser_fan_moves, eclipse_spans, laser_stadium, laser_headroom, laser_shape_wiring) and `code_quality
  --check-new`. Test changes the reviewer should see: laser_engine's off-frame allowance (partedBursts), the probe
  across the lattice's dark, the hero-dark rule, and one frame's slack on the slow-frame bound (all d2's orders).
- **Scene data:** regenerated on main at 642bd5099 after the follow-up landed: removing `Engine.Fire.OnBeats`, a Kit
  value the manifest recorded as a compiler read, made the data stale although no scene module changed (only the
  manifest and `Index.luau`'s digest moved). The procedure is generate, `numerics check --plain`, the focused suites and
  proofs; data is stale when a show input in tools/show_inputs.txt or a recorded Kit read changes, removal included.
- **Next session, in order:**
  1. If the follow-up isn't on main yet: rebase `lasers-24-hold` onto main, run the ten suites once and the gate once,
     push (no Play, the user's word).
  2. The test cuts (the user's 5 s budget, "Budget + delete the heavy kinds"; rust's audit rows): time each club,
     show, rave, stadium_render, dance and venuestage suite alone first, cut only those really over 5 s; DELETE rows
     go, CUT rows get a small fixture, ASK rows (flash_cap, rave_bus, rave_hook, rave_room, laser_engine,
     laser_fan_moves, eclipse_spans, laser_fit, the rest of laser_*) keep their rule on a small sample (a few bars,
     one venue). One branch, tests only, no Play, normal landing.
  3. A read-only look at the Hanmadang "no music player" warning (likely streaming at teleport).
- **Place:** TestPlace6 holds the Building and stadium rebuilt at 3978fda97 (gates passed, backups removed); three
  stale scripts Rojo left (LaserGroups, NpcAnimSwitch, DjSwapWalk) were deleted there with d2's yes. MOONLIGHT will
  need the same size-compare check when this range reaches it.
- **Worktrees** beside the repo, `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/`: `24-hold` (the follow-up),
  `76-eng` (brief 76, landed; removable), `76`, `76-fixcap`, `76-fixscore` (stacked, removable), `diag` (detached,
  removable), `area` (this record); `tp6-writer-brief.md` and `tp6-play-brief.md` (the TestPlace6 briefs),
  `76-common.md`, `tp6-old/`. Remove clean ones with plain `git worktree remove`.
- **Process notes:** the pause worktree was force-removed earlier holding an older uncommitted draft of this file,
  against BUILDER.md "No forced discards" (main had the newer record; nothing lost). One classifier denial (a
  rebase plus force-with-lease push) was reported and not retried. `tools/rs/bin/mwait` is missing in checkouts;
  `~/.cargo/bin/mwait` works.

Started 2026-11-16 by the director (session dir4). Earlier owners' state: `docs/builders/b5-lasers.md` (flash cap,
rapid firing, tower shapes) and `docs/builders/b6-club.md` (the club and stadium rig, the movement-data procedure).
