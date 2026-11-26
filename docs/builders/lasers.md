# lasers: the laser and show engine, and the stadium's interior lighting zone

## Pause record (2026-11-25, brief 85 round 2: close-up mid step 1)

The director's fix plan (after three Fable reviews, `docs/reviews/85-review-{eclipse,hanmadang,verification}.md`; brief
items 26 to 28) runs on ONE integration branch: **`lasers-85-r2`** (worktree `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-r2`,
pushed at 66c8e459b; lasers-85 4ff37e394 + main merged at 73ce5e035). Shared agent rules:
`$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-r2-common.md`. No runtime code has changed yet (plan step 3 not started).
Rulings this session (the director): harness suites use stage windows, each file under 5 s (the test budget), built on
coord_prep data, no whole-place mock build; rig.py/plots.py are a frozen record, archived unchanged outside git at
`$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-spec-src/firing/`; Kit-backed cap checks live in Luau; the no-pattern stretch plays
a track intro (EclipseTechnoPulse 0.02-11.45 s, StadiumTribalTechno 0.35-15.02 s).

- **Oracle and caps (done):** de4d5f323 `CoordOracle` (patterns.py `state()` ported; coord_oracle 64 PASS against
  patterns.py output, fixture `coord_oracle_expected.txt`); 58628f76b, 5fc11a41b `coord_spec_caps` 54 PASS (real caps:
  every move fits; stadium KICK WAVE and BURST RINGS<->SPIRAL need 0.437 s, so they fit only with item 17's two beats).
- **ECLIPSE harness (WIP, f1747b882):** `CoordHarnessEclipse{World,Read,Cases,Checks}` run the real RaveRig.client and
  ClubRig.client on RaveMock with a flags-on Kit view. `coord_harness_eclipse` (1.24 s) 2 PASS 6 FAIL;
  `coord_harness_eclipse_calm` (1.15 s) 2 PASS 4 FAIL. RED: REDUCE MOTION no CoordPattern (244/244 and 866/866 frames)
  and heads/pars off the reduced form; lasers off the reduced figures (still ceiling); black beat heads lit 2 frames,
  pars and LED 1 (connection order); the hit's first frame heads 0/12 and strobes 0/6 white; drop flashes white on
  55 frames; head lag 6 to 20 frames (median 15). Not written: A4 KICK WAVE aims, A7 whole-track planner pass. Lint
  and gate not run. The fake's CFrames don't turn (landing and head beams unread).
- **Stadium harness (WIP, d167cc018):** `CoordHarnessStadium{Roblox,Modules,Rig,World,Schedule}` run the real RigStadium,
  StadiumRig, LaserFan, Strips, Strobes, Rings, LandingRig on fakes; `CoordHarnessStadiumRead` written, never run. No
  suite or assertion yet. Scratch smoke run: lit beams RUNWAY 24, CAROUSEL 24 (spec 32), KICK WAVE 12 (spec 28), CANOPY
  24, RISER 28, BURST 40. About 6 ms a frame. Smoke script kept at
  `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-r2-scratch/lasers-85-r2-stadium/` (args.txt). Open: walls check baseline
  (flags-off run or drop frames only).
- **Recipes (WIP, 66c8e459b):** venue-scoped census, both clock stamps and the setting on every sample, aims in the lens
  frame (`AimToleranceDeg` 0.5), spec counts in `Data.want`, stage windows, `coord.limits`, `coord.<venue>_no_pattern`,
  `no_drop_flash`; split into PlayKitRecipeCoord{Rules,Beat,Aims,Landing,Limits,Steps}. `coord_recipe_windows` 43 PASS
  3 FAIL (stadium CAROUSEL 12 vs 32, KICK WAVE 12 vs 28: the engine fault, failing plainly). Open: test lint (pcall
  arity, unused `ids`), the limits test, calibration against the harness exports, `hanmadang_walls` (needs a runtime
  mark of which strip lines the Led layer holds), the spec's ECLIPSE landing 16 lights vs LandingRig's 12. Gate showed
  new debt in the three recipe modules at 58628f76b (before the split): recheck.
- **The four proven faults:** REDUCE MOTION gives ECLIPSE no pattern: RED. Lasers' reduced form not drawn: RED
  (ECLIPSE). CAROUSEL 12 of 32: RED in coord_recipe_windows (engine output); the stadium harness has no suite yet. Ring-head
  cap under patterns: not yet asserted.
- **Play brief draft:** `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-r2-play-brief.md` (ECLIPSE on TestPlace, HANMADANG on
  TestPlace2; fold in the recipe names above). TestPlace build needs: `.../tp-85-build-needs.md`. Expected diff:
  `.../85-turn-expected.md` (Seoul Stadium live from a8927c925).
- **First resume action:** resume the stadium harness (one opus implementer): debug Read with the kept smoke script,
  then the per-pattern suites (each under 5 s) asserting CAROUSEL 32, KICK WAVE 28, item 27's 72 heads, REDUCE MOTION
  figures and ring-frame aims, so all four faults show RED. In parallel: ECLIPSE harness A4/A7 and lint; recipes lint,
  limits test and calibration. Then plan step 3.

## Closeout (2026-11-25, brief 85: the final TestPlace2 Play FAILED; the user ordered closeout)

The user, on a FAIL: "Step back from the issues and stop attempting patches on observed issues, and focus on the wider
picture." The next director's first action is a complete code review through Fable agents to find the faults. No
further patches on lasers-85 until that review reports.

- **Branches (pushed, not landed):** `lasers-85` at 4deb9b032 (brief 85 plus five fix branches merged: fix-pat,
  fix-hriser, fix-motion, fix-landing, fix-stream; 32 suites PASS, prepared_freshness PASS, gate ALL PASS);
  `lasers-85-play` at 0eb986b00 (lasers-85 + the Play-only flags commit 435ef7787; never lands). Recipe fixes on the way:
  bbe9e588e (Pick_ hook in Sound.server, `Kit.Sound.Staff.PickAttribute`), 7ac489edd (server rigOf Workspace only).
- **TestPlace2** (Rojo 34873) is at 0eb986b00, Building rebuilt from it (gates passed), stadium from 435ef7787;
  ServerStorage's Building_look66_* leftovers deleted (unsaved place).
- **Rulings recorded in brief 85:** item 23 (MOONLIGHT turn on a passing Play), 24 (the pattern owns the heads through
  RISER's black beat and BURST's hit; the peak-drop moment takes them from the next stage), 25 (a lit laser may cut to
  its new aim at a pattern handover); the director: static LedFace panels are out of REDUCE MOTION's white count; option
  B, a settings panel test hook (`SettingsNames.Inst.Hook`).
- **Final Play (playtest opus, 0eb986b00), 15 recipes:** PASS eclipse_runway, eclipse_carousel, eclipse_canopy,
  hanmadang_carousel, hanmadang_riser_burst, hanmadang_canopy, hanmadang_reduce_motion, hanmadang_landing, console.
  FAIL / NOT RUN:
  - eclipse_kick_wave.aims_still: 1 lit beam end moved inside a pattern (2 at the handover);
  - hanmadang_kick_wave.aims_still: 12 moved inside a pattern;
  - eclipse_riser_burst.black_beat: 12 fixtures lit in the last beat before the downbeat (0 just before);
  - eclipse_landing.landing_lights: "0 pools and 12 lights for 0 heads lit with a pool at 71.914 s";
  - eclipse_reduce_motion NOT RUN: "no pattern showed" in its window, and the client's Setting_ReduceMotion read
    false before and after both reduce_motion cases (so the hook path did not visibly take; hanmadang's PASS is
    therefore unproven);
  - hanmadang_runway.lasers_after_rows NOT RUN: no lasers lit in 1.2 to 8 s.
  - Stadium LED strips: the 30 led_strip runs are on the client (30 of 30), but during CANOPY LedStrip001..005 held
    Transparency 0.60, colour 140,80,255 over 3 s (not driven). StadiumStrips warns 212, 31, 32, 30 "of 293 LED fixtures
    have no part yet" and "no ring underside line yet" at successive sessions. CoordVenueHeads warns lit moves that don't
    fit the caps (one_ring to tight_ring, 0.938 s) and goes dark.
- **History of this round:** three Plays failed on recipe faults before the engine was reached (a fresh Playlists
  require; a ServerStorage backup rig; a server-side settings write the panel reverts), then five Opus fix branches,
  two pre-Play reviews (`$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-preplay-review.md`), and this Play. Briefs and drafts
  beside the repo: `85-fix-common.md`, `tp2-85-play-brief-final.md`, `tp2-85b-writer-brief.md`, `85-turn-expected.md`,
  `85-writer-brief.md` (the ECLIPSE turn is NOT run; its expected diff must add the ClubRig.client changes 9948cd1c2,
  a1f401216, f6d02d3a4).
- **Open low notes from the second review:** overMoment decides by "Heads lead this stage"; the sampler drops all
  samples on any backward TimePosition step; the recipe rule could name the pure-module exception; a stadium head outside
  the Heads layer shows the session colour. `LIGHT_RANGE_MAX` 60 is named in both VenueBeams and LandingLights.
- **Worktrees** beside the repo: `85`, `85-play`, `85-recipe`, `85-fix-{motion,landing,hriser,pat,stream}` (all merged
  into lasers-85), plus the earlier package worktrees listed below.

## State (2026-11-24, brief 85: coordinated firing; handed over at about 425k tokens)

- **Branch `lasers-85`** (worktree `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85`, tip 4adbddb66 + this record) holds
  brief 85 whole: items 1 to 9 (the generic layer) and item 13 (the six accepted patterns as data), with the user's
  answers in items 10 to 21 built as recorded. Not landed. Gate ALL PASS on 4adbddb66; the regen branch ran 255 of
  255 `which_suites` suites green; `numerics check` PASS; with the flags off the proofs and golden are SAME against
  95aabf603.
- **Play-only commit** 435ef7787 (branch `lasers-85-play`, pushed): lasers-85 plus `Kit.ShowCoord.Pattern.Enabled`
  and `Landing.Enabled` on. It never lands. TestPlace2 (34873) is served at it and rebuilt from it (Building and the
  Hanmadang stadium; gates passed; backups removed).
- **The Play** (TestPlace2, recipe `PlayKitRecipe.report("coord.*")`, brief
  `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/tp2-85-play-brief.md`): run 2026-11-24 by a
  playtest (sonnet): 1 of 13 cases PASS (13, console: 0 errors from Show.Coord, CoordVenue, LandingRig, StadiumRig,
  ClubRig, server and client). Cases 1 to 12 NOT RUN: every recipe stopped at its music gate ("EclipseIndustrialHeartbeat
  did not start in zone Eclipse in 13s"; Hanmadang the same with StadiumPeakTimeTechno). The zones kept playing their
  own tracks (MusicEclipse, StadiumRave), so the recipe's track pick (`Playlists.pick` in PlayKitRecipesCoord) did not
  take. The console also shows many "ContentId rbxassetid://... Asset type does not match" lines, the zones' playing
  ids among them, so asset access in TestPlace2 may also matter. No capture taken. **First next step:** diagnose the
  pick (a studio-reader or a sonnet implementer on lasers-85-recipe: how the STAFF panel picks a song, and whether
  the recipe's server call reaches it), fix the recipe, then rerun the 15 recipes in TestPlace2 (still at 435ef7787,
  rebuilt; the user's advance release, item 21, covers the rerun).
- **What is where** (all new code in `studio/club/client/Show/Coord/` unless named):
  - SongGrid (one song read, one drop downbeat), FixtureOrders (rows, quarters, mirror, halves, blocks, rings,
    stations; per-site Lanes, Depth, RingSites; layer-local `groupsOf`), PhaseRule, HeadLooks and MovePlan,
    LandingLights, PatternSlot and CoordResolve (the slot), CoordSites (real sites; anchors in plan and world frames),
    CoordPatterns (the registry), `Patterns/` (Runway, Carousel, KickWave, Riser, Burst, Canopy, PatternParts,
    PatternValues), CoordTestPattern (tests only).
  - Runtime glue: `studio/club/client/CoordVenue*.luau` (Heads, Lamps, Orders, Sites), `LandingRig.luau`; laser
    figures `Show/Laser/LaserCoordFigures.luau` (+ Eclipse, Stadium parts) and `LaserCoordEpoch.luau`.
  - Kit: `Kit.ShowCoord` (Grid, Orders, Phase, Heads, Landing, Pattern), `Kit.LaserEngine.Shapes.Room.Coord`, the
    head caps x1.5 and `Kit.ClubLife.Rave.Cones.HeadTiltPastDown` 47.7 (item 18 said 47.6; the need is 47.64 and the
    page rounds to 3 places).
  - Regen commit dad6d2c58: PreparedNumerics, the manifest, SeoulShowPlan's HeadLimits block only (with
    `studio/context/tests/seoul_head_limits_test.py`), joints_test CHANGED rows and their DECISIONS rows, the
    seoul-production kit_inputs guard.
- **Other owners' files touched** (no builder held them; the director said proceed): StadiumRig, StadiumCones,
  StadiumStrips, StadiumStrobes, StadiumFixtures, RigStadium, RigStadiumSetup, RigClub, ClubRigHeads, ClubRigLook,
  ClubRigPars, ClubRigLed, ClubRigState, ClubRigHook, ClubRigFixtures, ClubRigNames, RaveBus(es), RaveRigLoop,
  RaveRigCones, RaveRigVenue, RaveRigDj, DjLight, StadiumLasers, EclipseLasers, VenueTrack, LaserDraw/Frame/Engine,
  `studio/build/Build/ClubRig.client.luau`; the PlayKit recipe registry (PlayKitRecipe, PlayKitRecipeNames,
  PlayKitRecipeClient, PlayKitNames).
- **Next, in order:**
  1. If the Play passed: land lasers-85 (not lasers-85-play): `tools/land.sh --dry-run lasers-85` from its worktree,
     then hand the director the sha (builders don't push main). land.sh prints "needs the director" for SeoulShowPlan
     (a generated page; the director lands it, item 19). Run the folder check first (it printed nothing at 4adbddb66).
  2. The ECLIPSE MOONLIGHT turn, once the director relays the user's release: expected diff
     `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-turn-expected.md` (base c1c70a6f6: the Building's diff is the ClubRig
     script's Source plus PanSpeed 120->180 and TiltSpeed 90->135; three studio/build or context commits since,
     f1b5be032, aee69e0ef, 20e8c8c09, change no Building row), writer brief draft
     `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-writer-brief.md` (fill in the landed sha and the release). Hanmadang
     needs no build turn: SeoulShowPlan and PreparedNumerics are Rojo-synced runtime data.
  3. The flags stay off on main until the user says turn them on (after the turn).
- **Open items:**
  - LaserSync keeps its own lag code: delegating it to PhaseRule was not bit-identical (n=22, rank=15 first) and
    would change the numerics. A deliberate separation, recorded here.
  - Spec differences ruled by the user or the director: ECLIPSE wall faces from Plan (beam ends up to 2 studs off);
    CANOPY rescaled into the headroom (top 14.51); BURST rungs and Stacks fans clipped by clearance; HoopInner
    slopes 1.4 deg; stadium strobes on/off only; RUNWAY's REDUCE MOTION outro is a fade-out; the DJ light reads the
    previous frame's lamps.
  - The Play recipe reads RISER only from 2 bars before the drop (ECLIPSE builds are 8 bars), so the quarter to
    sixteenth climb is proven offline only.
- **Worktrees** beside the repo, `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/`: `85` (lasers-85, the integration),
  `85-play`, and the package worktrees `85-{grid,orders,phase,phase2,heads,landing,slot,fig,pat-drop,pat-main,
  pat-calm,sites,int,lamps,prep,looks,tests,fix,regen,recipe,trialregen}`, all merged into lasers-85 (trialregen is
  throwaway). Remove clean ones with plain `git worktree remove`. Drafts: `85-common.md`, `85-patterns.md`,
  `85-play-draft.md`, `tp2-85-writer-brief.md`, `tp2-85-play-brief.md`.

## Area

- The track structure analysis (`tools/rs/trackanalysis`) and its generated TrackData and HallTrackData (brief 76
  items 26 to 29).
- The laser engine on both venues: `studio/club/client/Show/Laser/` (LaserScore, LaserNames, the fan, group and venue
  shapes, LaserFrame, LaserDraw, LaserPlan*, LaserField*), `Kit.LaserEngine`, `Kit.LaserTracks`.
- The per-emitter flash limit for lasers and lamps: `Kit.Detail.FLASH_CAP_RATE`, `Kit.ClubLife.Show.Flash`,
  FlashGuard and the lamps' gates (brief 55 items 6, 7, 23; brief 76 items 5, 8).
- The compiled show plans and PreparedNumerics when a laser or flash change moves them (the movement-data procedure,
  `docs/detail-notes/45-precomputed-shows/README.md`).
- The stadium's interior ambient zone: `Kit.Atmosphere.Interiors.Entries.Stadium` (brief 65, brief 77).
- The club camera shake values, `Kit.ClubLife.Client` Shake* (brief 78).

## Worktrees and branches

- Beside the repo, `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/`:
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
- **Next-pass nits from item 13** (d2): a lone red beam in the stadium drop; the dark pitch floor; heavy bloom at the
  downbeat hit; the cross_x accent pair (Laser020/026) can't reach its shape on the stadium (the facing fallback draws
  it: keep cross_x off the stadium accent menu or fix its aim); the wipe's Laser023/017 "left dark" (13 frames).
- **STAFF panel room row:** `ClubLightsNames.Laser.LEVELS` has no "room", so a room force can't be pressed (the
  engine draws one, item 21). Next pass, not brief 76 (d2).
- From b5-lasers: `pattern_probe` and room-wide onset counts; item 61's Play items.
