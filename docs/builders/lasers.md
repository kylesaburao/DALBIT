# lasers: the laser and show engine, and the stadium's interior lighting zone

Older records (brief 76, brief 85 rounds 1 and 2 working notes): `history/lasers-history.md`.

## State (2026-11-25, brief 85 round 2 landed)

- **Landed on main at 1b9bf87ee** (squash of `lasers-85-r2` at 33dffa2c9). `Kit.ShowCoord.Pattern.Enabled` and
  `Landing.Enabled` are on (item 26). The design record is
  `docs/detail-notes/85-coordinated-firing/renderer-contract.md`.
- **MOONLIGHT turn:** Part 1 passed: the size compare matched, and the Building trial diff of main against live was
  empty (58559 rows, checksum 306959542, union units only). The director runs Part 2 with writer-85 from
  `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/85-turn-expected.md`, chunks P2-0 to P2-10: the ClubRig unit graft only
  (Source, PanSpeed 180, TiltSpeed 135), the gates, then the sky mask. The user saves. Seoul sections are out of this
  turn.
- **What landed.** Every fault was proven RED offline first, on the flags-on harnesses `coord_harness_eclipse*` and
  `coord_harness_stadium*`:
  - REDUCE MOTION reaches ECLIPSE's rig, and the lasers draw the reduced figures.
  - Laser looks by membership (stadium CAROUSEL 32, KICK WAVE 28), and the same-figure union look.
  - Ring heads are lit as drawn under patterns (item 27). Ring lasers ride their rings in still-aim figures (item 28).
  - One resolve per frame in the session step, with render priorities in `Kit.ClientGate.Render`.
  - BURST: the strobes hold through the hit at both venues, and the wave grid sits on the spec.
  - ECLIPSE landing is 16 lights, one per spot: 12 heads, plus 4 pars whose own light is off while landed.
  - Held-run and join stale frames.
  - Heads go dark at unrelated handovers. Related looks sweep lit and land on the line (INDEX.md:51).
- **Recipes.** They are calibrated on the harnesses (`PlayKitRecipeCoordJudge`, `playkit_recipe_coord_calib_*`).
  The stadium pointer reads the head's lens, which doesn't depend on the viewer. no_drop_flash excuses the peak-drop
  moment's heads (item 24).
- **Plays passed** on TestPlace (ECLIPSE) and TestPlace2 (HANMADANG) at 18d6d0977, with 0 console errors.

## Worktrees and branches

- Beside the repo, `$MOONLIGHT_ROOT/k-bbq-roblox-lasers/`:
  - `85-r2` is the integration (`lasers-85-r2`, 33dffa2c9).
  - `85-r2-final2` holds the landed squash (`lasers-85-final2`). Its upstream is origin/main, so push it by branch
    name only.
  - `85-r2-land` is the director's dry-run worktree.
  - The implementer worktrees are `85-r2-{lasers,rig,recipes,diag,diagec,fixhm,fixec,handover,burst,strobes,docs,`
    `types,time,calib}`.
  - `main-seoul-check` and `branch-seoul-check` are clean. All of these can be removed.
  - The files are `85-turn-expected.md` (the turn brief), `tp-85-build-needs.md`, `85-r2-play-brief.md` and
    `85-r2-common.md`.
- The older `76*` and `85` worktrees and the `lasers-76-*` and `lasers-85*` branches on origin are the record.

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
- **Brief 85 open items (2026-11-25):**
  - **Seoul version stamp.** dad6d2c58 changed SeoulShowPlan's HeadLimits but not `version`. A regeneration moves it
    from 4ba9a42047eb to 9926f9bd4a10 in `SeoulPlan.luau` and the SeoulShowPlan Root. It lands with the next Seoul
    rebuild, since MOONLIGHT's sections were built at the old stamp.
  - **seoul_plan.py drift on main.** A full run rewrites 35 pages and fails 13 Roof checks. The drift is main's own;
    the brief 85 squash adds none of it.
  - **Staff Strobe cue.** A cue that rests the session shows the pattern on the rest path. This is today's behaviour.
  - **hanmadang_walls** has no recipe yet. It needs a runtime mark of which strip lines the Led layer holds.
  - **Old backups in TestPlace.** `ServerStorage.Building_GustRoomPre` and `Building_PreFoodPlay3` hold
    ShowRig-tagged rigs; they are on the director's cleanup list.
  - **Untested offline.** The client's stadium lens lookup has only the Play to prove it. Head pan and tilt rates
    under REDUCE MOTION are judged by no check.
