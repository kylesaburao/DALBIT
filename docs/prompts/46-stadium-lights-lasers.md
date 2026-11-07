# Brief 46: the stadium's overhead lights, colours and lasers

Area: the Hanmadang stadium's show. Geometry and data: `studio/context/seoul_production*`, `SeoulShowPlan`, the
generated `PreparedNumerics` (area file `docs/builders/s3.md`). Show client: `studio/club` (`StadiumCones`,
`StadiumHeads`, `StadiumLasers`, `StadiumRig`, `VenueRigSession`, `SeoulRoom`, `SeoulManifest`) and the hanmadang
`Kit.ShowVenues` entry (area file `docs/builders/b6-club.md`). ECLIPSE's fixtures and look don't change.

## The user's report (2026-11-06)

"Documented: Overhead lights are too dense and washout (reduce light count to 1/3). lights are fixed to just white
(they should support the full eclipse colour palette). Lasers are firing through the stadium roof and towers. They
should hittest for collision and not fire through roofs or towers. Overhead lights are firing through the stadium
floor, and are visible into the basement levels."

"add more lasers (at least firing from the truss speaker stands), inwards to the stadium walls (still avoiding firing
into character heads), and towards other speaker"

"Additional feature request: lasers firing from the overhead rings too in the stadium"

"Truss speaker stands" are the 8 lattice pylons (`Pylon` compounds with line arrays). "Overhead rings" are the
`Rig.Rings` head rings.

## What the code does today (the director's read, main 8a680d43; not a Play observation)

- Live build bf189b50a5df (MOONLIGHT and TestPlace2): 168 heads (144 ring at plan z 94.175, 24 pylon at z 28 to 73),
  28 lasers (16 pylon at z 66 to 72, 12 ring at z 101), 5 beams each. Floor Z 0, OuterR 221.333.
- **White:** `VenueRigSession.values` sets the lasers' colour to `Kit.LightColorLed`, and `StadiumLasers.write` only
  warns on an accent ray. A head with no `intent.color` takes the venue's colour (`FixturePose`), which is
  `Kit.Light.ClubHead.Color`, the same white. ECLIPSE's accents come through `ClubRigHeads` and `RaveRigLasers.writeRoom`.
- **Lasers through roof and towers:** `StadiumLasers` casts nothing. A beam keeps its built reach and rise, and only its
  yaw moves. `ray.y` and `Beams.LaserRange` are unread. `RaveRigLasers.luau:242` and `ClubRigLasers.luau:53` are the
  repo's cast-and-clip pattern.
- **Cones through the floor:** a read-only cast in MOONLIGHT Edit from ring heads straight down hit the stadium floor
  at 93 to 99 studs (parts CanQuery on), so no floor query flag is missing in those samples. `StadiumCones.cast` tests
  the axis only and sets a flat far ring at that length, so the low side of a tilted cone passes under the floor (by
  calculation about 30 studs at 45 degrees from a ring). This is the leading cause, not yet seen in Play. A client
  where the floor isn't streamed in gets `ConeReach` 450 straight through.
- **Numerics dependencies:** `Kit.luau`, `KitPalette`, `SeoulRoom`, `SeoulManifest`, `VenueBeams` and `SeoulShowPlan` are
  all in `tools/numerics_manifest.json`'s dependency list.

## The user's answers (2026-11-06)

1. **Remove two thirds of the ring lights** (the user; the rec was keeping them built and dark): 96 of the 144 ring
   head fixtures are removed from the rig, leaving 48. The 24 pylon heads aren't overhead and stay, so 72 heads in all.
2. **Colours follow ECLIPSE's rules** (the rec): the same show logic as the club: white, violet, red and blue from the
   existing palette values, one accent at a time across the whole stadium, changing at phrase starts and drops, white
   flashes on hits. Heads, cones, floor patches and lasers all take part. No Palette change.
3. **44 new lasers** (the rec): each of the 8 pylons gets 4 more (32): 2 aimed in across the bowl at the far wall, 2 at
   speakers on other pylons. The rings get 12 more, aimed down and across at the walls. 72 lasers in all.
4. **Every beam, old and new, stops at the first roof, tower, wall or speaker it hits, and stays above head height over
   anywhere a person can stand** (put to the user in the laser question).
5. **The 12 new ring lasers hang on the outermost ring** (b1's question, the user, the rec): evenly spaced at about 149
   studs out and 93 up, for a clear line to the walls. From the innermost ring, beams aimed at the walls stop on the
   speaker hangs, pass through the LED bars, or reach the head-clearance limit first. This settles item 2's mounting
   for these 12.

## Items

Settled by the director so nothing is left open:

1. **Which ring heads go.** Each ring keeps every third head by azimuth, on the same azimuths on every ring, so each
   ring stays evenly spaced and the spokes (brief 44 answer 9, sector zones) stay whole. Their hanging hardware goes
   with them. Update `seoul_production_checks.py`'s counts, `seoul_manifest`'s pin and anything else that pins them.
2. **New lasers are built fixtures** with the existing projector's model, mounted in the pylons' and rings' laser
   rows, clear of existing hardware (detail over low poly; the part cap still applies). Their aims are per row. A
   pylon's speaker-aimed lasers aim at line arrays on other pylons, spread round the ring, not all at one.
3. **Hit test on lasers.** Each beam casts from its origin along its current aim and ends at the first hit, or at the
   aimed speaker, or at its reach with no hit. Excludes follow the cones' pattern (the rig and the client's folders),
   and a laser's own pylon must not stop its beam at the lens. Roof, tower, wall, floor and speakers all stop it. A
   still beam doesn't recast every frame (the cones' refresh pattern). Read the ray's y where the new aims need it.
4. **Head clearance.** No point of a beam is below the existing `LaserMinZ` rule (the standable surface under it, plus
   avatar height, plus `LASER_HEAD_CLEAR`), extended to the new aims: a beam aimed downward ends or lifts before it
   crosses that height. The rule is checked for every new row's built aim and fan in `seoul_production_checks.py`.
5. **Cones stop at the floor.** No part of a cone or its ribbons is drawn under the surface it lands on, at any tilt:
   each ribbon's far end is limited by its own surface instead of the axis's flat ring. Where the client has no hit
   (floor not streamed in), lengths clamp to the plan's floor (`SeoulShowPlan` `Floor.Z`) inside the bowl, not
   `ConeReach`. Also check whether a pylon head's SpotLight lights the levels below, and stop that if it does.
6. **Laser streaming.** Where the roof or a tower isn't streamed in, a beam must not run on through it. Use plan data
   already in `SeoulShowPlan` (the roof's `DryZone` outline and the floor) or a shorter limit from existing plan data;
   no new streaming settings.
7. **Colour wiring** per answer 2, through the room frame's accent and roles, reusing ECLIPSE's owners rather than a
   second colour rule (`conceptual-first`). Remove the "accent rays show white" warning path.
8. **Movement data.** Follow
   `docs/detail-notes/45-precomputed-shows/README.md` "Stage and fixture changes" in full: this changes fixture
   placement and counts, and neither geometry nor data ships alone. Regenerate once on the integrated inputs
   (`generate_numerics.py`, then `--check`), and confirm ECLIPSE's data is unchanged in content. If the generator
   reports obsolete mapped files, stop and report to the director before any delete or rename: that needs the user's
   yes and a Rojo plan (`docs/ops/rojo.md`).
9. **Keep the look otherwise.** Cone angle, cone transparency, floor patches, haze and laser width and brightness stay
   at brief 44's values. Any further washout is the user's call after they look.
10. **One laser firing step** (the user, 2026-11-06: "shouldn't it just generalize to one laser firing mechanism rather
    than reimplement entire parts of logic such as hit detection?"). One shared module owns casting a beam, stopping it
    at the hit or its limit and placing its end. `StadiumLasers`, `RaveRigLasers` and `ClubRigLasers` all call it, and
    item 3 doesn't add a third copy. What each decides stays its own: where a beam aims (ECLIPSE's sweep and pitch, the
    stadium's fan) and when it casts. ECLIPSE's behaviour and look don't change.
11. **One laser system, the whole refactor** (the user, 2026-11-06: "Do the entire refactor - it makes no sense to have
    to maintain 3 systems"). This widens item 10. One system owns everything a laser does on every venue: binding a
    built laser, aiming and firing its beams, level, colour, width and brightness, the lens following its beams, going
    dark and handing back. `ClubRigLasers`, `RaveRigLasers` and `StadiumLasers` stop holding laser logic. What differs
    by venue or mode (ECLIPSE's club sweep, its rave and room frames, the stadium's built fan) comes in as data or a
    small aim input, not a parallel implementation. ECLIPSE's behaviour and look don't change, and the full `rave.sh`
    and one ECLIPSE laser item in the final Play are required for this. No file under a mapped path is deleted or
    renamed without the user's yes: a retired file stops being required, or stays as a thin forward where a Build
    file still requires it, and goes on the list for the user. `ClubRig.client.luau` is a Build file, so a change to it
    goes through the MOONLIGHT turn.
12. **The deletes** (the user, 2026-11-06, both the rec): yes to deleting the 22 old `PreparedNumerics/SharedFamilyScene*`
    files the regeneration replaces, and yes to deleting the retired `RaveRigLasers` and `StadiumLasers` once nothing
    requires them and the tests pass. `ClubRigLasers` stays as a thin forward. All deletes stay on the branch until the
    director moves each place: stop its serve (and for main the auto-pull), move, restart, and the user reconnects. The
    branch doesn't merge to main until the director says the serve is stopped. These are the only deletes this allows.
13. **Fix the old failures too** (the user, 2026-11-06: "Stop carrying over old bugs/test errors, and fix them too").
    In this brief's delivery, and replacing the "ten known failures stay out of scope" line below:
    - the 24 `seoul_plan.py --check` FAIL lines (roof, towers, Production) and the 6 `seoul_production_plan.py` FAIL lines
      open on base 7971c88f;
    - the failing geometry suites (the ten recorded at the stop);
    - the stadium roof dry zone: rain under the roof (`DryZone.fromPlan`, logged in DIRECTOR-HANDOFF).
    A failure is fixed at its cause. A check changes only when a recorded user decision makes it wrong, and the report
    cites that decision. A fix that would visibly change the design goes to the director as a question. Plan-changing
    fixes land before the one numerics regeneration. The MOONLIGHT turn rebuilds every section these fixes change, with
    the expected diff covering them.
14. **Roof fixes** (b1's questions, the user, 2026-11-06, all the rec):
    - **Surface:** smooth the roof surface near the outline, keeping the outline in place, then re-measure. Anything
      still failing comes back to the user with numbers, to choose between softening SkyGate's step and accepting it.
    - **Deck check:** `no deck part into another` tests the real spine and edge rows, not the unbuilt plumb stand-ins.
    - **Crown check:** reads a board's height at the probe point, not the whole board's top.
    - **Slivers:** sliver shingles are removed (smallest piece 0.5 studs). Normal shingles and all fasteners stay. This
      narrows brief 43's keep-every-shingle rule for these offcuts only.
15. **Tower fixes** (b1's questions, the user, 2026-11-06, all the rec):
    - **Seat check:** Towers rows within two slot widths of a seat count as at that seat.
    - **Slab edges:** the 22 slab edges at z 100 are pulled flush along the oak, so the geometry has the 2.0 gap, and the
      2 Needle pocket corners with it. The roof edge doesn't move.
    - **Gust's shoes:** a corner inside the outline counts as seated. No geometry change.
    - **Slot glass:** a sample within the fill's merge distance of a shoe's opening counts as at the shoe. The glass
      doesn't change.
16. **The laser and client work ships first** (the user, 2026-11-06: "can't you deploy the laser changes yet?"): b2's
    client work goes to main ahead of the geometry, on today's 168 heads and 28 lasers: the one laser system, hit tests,
    cones stopping at the floor, colours and the rain fix. It touches no numerics input and needs no rebuild, so it goes
    live through Rojo. The two laser file deletes wait for the later reconnect, so this needs none. The ring light
    removal, the new lasers, the old failures' fixes and the regenerated data stay in the later delivery.
17. **Speed first reorders this delivery** (the user, 2026-11-06; `docs/DIRECTOR.md` "Speed first"). It amends items 13
    and 16 and the checks below. The client work merges once focused suites and the gate pass, with `rave.sh` and Play
    after it. The rig delivery (ring lights, new lasers, regenerated data, the deletes) ships as soon as it has no new
    failures, without waiting for item 13's fixes. Those fixes carry on in parallel and ship straight after as a second
    delivery. Check changes with a clear reason are the director's call:
    - **Loose rib ends (the director):** the check measures the true distance from the end to the solid, keeping its
      tolerance. The end at 0.0106 gets a nudge if it still fails.
18. **Hanger tops** (b1's question, the user, 2026-11-06; the rec was lowering each top): a sloped saddle part on each of
    the 9 spine-hung hangers, so there's no gap and no poke.
19. **No trial for the rig delivery** (the user, 2026-11-06; `docs/DIRECTOR.md` "Speed first"): it skips the test place
    trials and goes straight to the MOONLIGHT turn, with the sibling build and trial diff kept and the Play run after.
    This replaces the trial line below and moves the Play run after the turn.
20. **Part lock the stadium's walls and structure** (the user, 2026-11-06: "Please part lock the stadium walls and
    structure"). MOONLIGHT read: Stadium 5,673 of 8,953 parts locked, Roof 37,574 of 49,362, `Production.Frame` 1,606 of
    1,877. The rest are still unlocked: wall cladding, glass, trims, lines and roof skin and lattice. The director's
    call on scope: every part of the Stadium section except the DJ counters and reveal gates, which are fixtures; every
    part of Roof; and `Production.Frame`. Set through the generators' structural flag (`FLAG_STRUCTURAL`,
    `Kit.structural`), never Studio-only, so the locks gate passes and a rebuild keeps them. Towers, Below and Site are
    out of scope. It ships in the rig delivery's MOONLIGHT turn, which adds Stadium and Roof to its rebuilt sections.
21. **Bug: the DJ staircase blocks the DJ lift's exit** (the user, 2026-11-06: "The stadium DJ staircase blocks the exit
    of the DJ elevator"; "Document bug for a builder to handle, but not hold up delivery"). Not yet investigated. It
    goes on the geometry builder's fix list and ships with the second delivery; the rig delivery doesn't wait for it.
    If the fix moves the stair or the lift's doors visibly, it comes to the user as a question.
    The user's screenshot (not saved to the repo), captioned "stadium elevator blocked at underground level": standing
    in the lift car with its panel reading B1 and the stops S STAGE and B1 PIT, doors open under a "B1 피트 PIT" sign with
    an orange door frame. A solid concrete wall fills the doorway from the sill to about chest height, with black
    above it, so the player can't walk out at B1. Whether this concrete is the staircase's underside is for the
    investigation to settle.
22. **Bug: the stadium DJs aren't animated** (the user, 2026-11-06: "the stadium DJs aren't animated. They're just
    standing"). Not yet diagnosed. Goes to the club builder as a code-only fix, shipped as soon as it's ready under
    "Speed first"; it doesn't wait for either geometry delivery.
23. **Remove a song** (the user, 2026-11-06: "delete \"Peak-Time Driving Techno\" song from the set"): the track is
    `StadiumDrivingTechno` (Kit's "Peak-Time Driving Techno (DistroKid)"), the only title that matches. It leaves the
    stadium's playlists and `Kit.Sound`, and its generated `PreparedNumerics/HanmadangStadiumDrivingTechno.luau` is
    deleted with the rig delivery's other deletes (the user's request covers this file). Its Kit edit is a numerics
    input, so it goes into that delivery's one regeneration. "Peak Time Techno" and "Peak-Time Tribal Techno" stay.
24. **Player run speed** (the user, 2026-11-06: "increase player run speed to 1.4x"): `Kit.Player.SprintScale` goes from
    1.33 to 1.4, the multiple of walk speed the player runs at (read by the director as "to 1.4 times walk"; walking
    doesn't change). Runtime only, so it ships right away under "Speed first". Kit is a numerics input, so the merge
    regenerates the data with the Kit edit, expecting no change to any data file but the manifest's fingerprints.
25. **Four DJs on stage, swapping** (the user, 2026-11-06: "reduce down to 4", then "They swap out by taking the elevator
    or walking the staircase", then the rec: 4 on stage, others swap in). The cast stays all 7, with 4 on stage at a
    time, a new Kit value.
    - **First step, shipped with the run speed change and the animation fix:** Dain, Yeseo, Lumi and Ahyoung on stage,
      no swaps yet.
    - **Then the swaps (the director's proposal, the user may overrule):** Dain stays on and keeps walking the deck. At
      each track change the hype DJ longest on stage leaves and the one longest off comes up. One takes the stage lift
      and the other the stairs, turn about. Off-stage DJs wait in the DJ green room below the stage. The swaps use the
      stairs only until the blocked B1 lift exit (item 21) is fixed.
26. **The roof's leftovers are accepted** (b1's question, the user, 2026-11-06, the rec): the roof stays as smoothed, and
    SkyGate's step isn't softened. What remains at the steps and springs after smoothing is accepted: on the implementer's
    prototype, 29 skin plates off the surface, a widest joint of 0.508, 65 skin overlaps, 285 deck overlaps, 119 misfit
    boards and 3 coplanar pairs. Those checks' limits record this answer and the final merged numbers. The acceptance
    covers those lines at those places only: a value past the recorded numbers, or a failure elsewhere, still fails.
27. **Delete the stage lift; the stairs are the only way** (the user, 2026-11-06: "Pivot: delete the elevator and ONLY have
    the staircase in the stadium podium"). `StageLift` goes entirely: car, doors, shaft, signs, its displays and
    teleport stops, and its plan and lift field rows. The spiral stair stays as the only route between the stage and
    the pit. This replaces item 21's blocked exit, since the door it blocked goes too, and the lift half of item 25.
    The openings it leaves are closed up in the matching finish, at the stage and in the pit, with nothing left hanging
    or open; the geometry builder settles how from the plan and brings the user any visible choice. The lift's
    surroundings must pass the plan checks. It ships in the second delivery, not holding the rig delivery. Item 25's
    swaps use the stairs only, and the incoming DJ sets off the walk's length before the track change (the user, the
    rec), so a counter is empty as briefly as possible.
28. **After the stage lift** (b1's questions, the user, 2026-11-06): the plain concrete core stays as built (the rec). Staff
    keep a pit teleport (the user; the rec was removing it): a staff teleport stop on the open pit floor, separate from any
    lift, labelled B1 PIT as today, alongside B1 DOCK and B2 PLANT. The stop must be clear of the stair and the core.
29. **Narrow beams** (the user, 2026-11-06: "It's still washed out in the playtest", then the rec). It replaces item 9 for
    the cones and partly reverses brief 44 answers 3 and 5. Starting values, in the stadium's `Beams`: `HeadAngle` 14
    (from 35), a new ribbon brightness of 1 (ribbons today copy the built core's 4), `ConeT` 0.9, and much softer floor
    spots (`PatchT` 0.8, `PatchHaloT` 0.93). The cones still reach the floor. ECLIPSE doesn't change. The user judges
    it live, and other values can follow without a rebuild.
30. **Spread the overhead lights' aim** (the user, 2026-11-06: "Overlap is a bit too much, how could we deal with that",
    then "Spread the aim"; the rec was softening the blend). The stadium's ring heads point at separate areas instead of
    crossing, so each beam reads on its own, across the scenes, while still moving with the music. First find how much
    each scene converges today, and report that to the director. Stadium only: ECLIPSE's scenes and data don't change.
    This changes Hanmadang's movement data, so it follows the movement-data procedure with its own regeneration. The
    user judges the result live; overlap isn't briefed as a number to hit.

31. **Director's calls, for the user to overrule (2026-11-06):** the 3 extra roof pairs (2 edges x skin at 0.2, 1 ribs x
    skin at 0.035, at SkyGate's step) are accepted under item 26's reasoning, recorded by name and figure. Lasers with
    nothing to hit keep fading at their reach; the next Play checks whether a laser that misses is passing through a
    stand that isn't streamed in. b2's aim spread folds into the second delivery, so there is one data swap.

32. **Aim spread answers** (b2's questions, the user, 2026-11-06, both the rec): Convergence spreads like every other
    scene, a small spiral per head, with no exception. The stadium's `HeadRange` rises so ring heads reach the floor, so
    they move in BASELINE; it also sets their real light's reach, which stays clamped to the floor.

## Checks and delivery

- The focused suites (`run_suites.py --only prepared --only venue_wire --only rave_show`), `stadium_render`,
  `prepared_freshness`, the plan checks for Production, and the code-quality gate with no count rising. New files start
  at 0. The ten known geometry-suite failures stay out of scope and are reported as they are, not as a green suite.
- Trial: a Production build in TestPlace (its other sections are obsolete, so it's a shake-out only), then the combined
  candidate built into TestPlace2, whose build matches MOONLIGHT.
- One Play in TestPlace2, a new `playtest` subagent: cones end at the floor at rest and at full tilt with none below it;
  lasers end on roof, towers, walls and speakers, none past them; none below head clearance on the floor; 72 heads and
  72 lasers bound, with no unbound warnings; colours change with the accent; current and next track, seek, reduced
  motion and re-entry per the movement-data procedure. Numbers only, no captures.
- Delivery: one `moonlight-writer` turn, released by the director, building Production with the expected diff from every
  `studio/build` and `studio/context` commit on main since the last live build. Geometry and regenerated data land
  together. The user looks at it after and saves.
- Rules: never change `HttpEnabled`, never load code over HTTP. Don't delete or rename files under Rojo-mapped paths.
  No gate workarounds (`docs/ops/rules.md`). No look rounds; no performance checks. Update `Workspace.README`
  (`studio/readme/`), DECISIONS and both area files. The user saves and publishes.

33. **The three deck rows at the mouth's crown stay** (the user, 2026-11-06, the rec: "Keep them"): `house.roof.deck.1.1.000.001`
    to `.003`, at the crown of the Gust to SkyGate mouth, show as thin oak rows just past the skin's rim, in runs of 3.4, 13
    and 3.9 studs, seen from overhead, the plaza and the mouth. They are accepted under item 26's limit of 119 boards and
    recorded by name, with no new zone code.
34. **Softer floor shine, none on vertical faces** (the user, 2026-11-06: "make the spotlight shine on the ground less intense.
    Also do not allow the spotline shine to project vertically like when on the side of a plane (the speaker trusses, the
    side of the DJ podium)."). The spotlight's pool on the ground gets dimmer. It lands only on upward-facing surfaces, so
    it never shows on the side of a truss or the DJ podium.
    The user adds: "The shine reads as 2 circles, when it should read as a diffuse gradient". The pool is one soft gradient
    that fades out to nothing at its edge, with no visible inner circle or rim.
    The real SpotLights in the stadium's moving heads go off while the cones draw (b2's question, the user, 2026-11-06, the
    rec): "Turn them all off". The drawn beams and pools carry the look.
35. **True blue in quiet moments** (b2's question, the user, 2026-11-06, the rec: "True blue in quiet moments"). The ambient
    wash's mix rescales so its floor value is full `Kit.LightColorBlue`, in both venues and on glowsticks: near-full blue in
    Orbit, Hypnosis, Counterpoint and Afterglow, about half the time in Nocturne, a little in Void. Violet stays the main
    colour elsewhere.
36. **Stadium LED strips don't animate** (the user, 2026-11-06, a bug: "the stadium overhead LED strips don't seem to be
    animating at all. The 3 building LED strips should also have been animating. No LED strip is animating in the stadium").
    Every LED strip in the stadium animates with the show: the overhead ones and those on the 3 towers (the user: "there
    aren't 3 building led strips, but rather the 3 towers have LED strips on them").
    The stadium's 24 LED bars animate too, on the same path as the strips (the user, 2026-11-06, the rec: "Yes, animate the
    bars too").
37. **Confetti, CO2 jets and fog blast come to the stadium** (the user, 2026-11-06, the rec: "Add all three"; they said they
    had raised confetti and fog blast earlier, with no record of what was wrong). The stadium had no emitters, and STAFF's
    buttons had no venue. Confetti falls from the overhead rings; CO2 and fog blast come from the stage front and the speaker
    towers. They fire on the show's big moments as in ECLIPSE, and the STAFF buttons fire at the venue the staff member
    stands in.
    Strip colour (the user, 2026-11-06, against-rec: "All take the accent"; the rec was overhead only): the overhead strips,
    the LED bars and the tower lines all take the show's accent colour as well as its level.
    Item 37's answers (the user, 2026-11-06):
    - How often, against-rec: "Same as ECLIPSE" (the rec was more than ECLIPSE). ECLIPSE's event rows, with no stadium rows.
    - Stage jets, the rec: on top of the parapet at the 10 stations round the rim. Check near the DJs at chest height.
    - Jet height, the rec: about 30 studs.
    - Confetti, the rec: under the 3 big rings, pieces about 0.8 studs, about 8 seconds to land.
    - Fog, the rec: about 3 times ECLIPSE's size.
    - Director's call, for the user to overrule: a STAFF press outside both venues fires at ECLIPSE, as it does today.
38. **BLACKOUT, STROBE and SWEEP follow the venue too** (the user, 2026-11-06, the rec: "Add them, after this ships"). After item
    37 lands, these STAFF buttons work in the stadium when pressed there, so every STAFF button follows the venue. Owner: the
    club builder, the delivery after item 37.
39. **Stadium lasers move far more** (the user, 2026-11-06: "The stadium Lasers need to be far more animated, like in an actual
    rave or concert. They largely just stay pointing within a fixed cone and don't move much at all"). Owner: the club builder.
    Lasers keep stopping at what they hit and stay above head height (earlier items).
    Answer (the user, 2026-11-06, the rec: "Festival rig"): beams cross overhead from all round the bowl and scan onto the
    roof's underside; fast sweeps chase round the ring, the whole bowl flips on the beat, the pattern changes each section,
    and the quiet scenes get more light. The cross-bowl scans land first, then the new stadium-only rows. ECLIPSE doesn't change.
    Moving heads on the roof (brief 42 answers 126 and 140; the sweep's finding 5) stay open: the user decides after seeing
    the lasers there (the rec: "Lasers first, decide after").
    Director's call, for the user to overrule: the cross-bowl scans merge with a clip against plan data for the roof, so a
    streamed-out roof can't let beams past it (item 3 stands). The pylon landings' head-height clip follows straight after, in
    the next commit (owner: the club builder), since it's rare: about 1% of aim directions, or 8% near a laser's own lens.
40. **The stadium's crowd and DJs follow the music** (undelivered from brief 41 answers 15 and 23, and brief 42 answer 29; the
    sweep's finding 1, `docs/reviews/2026-11-06-undelivered-promises.md`; the user, 2026-11-06, the rec, ticked). Dancers
    follow the beat and the drops, not one looped move. Owner: b3.
41. **Drum washes, haze and reveal strips run** (undelivered from brief 42 answer 24; finding 2; the user, 2026-11-06, the rec,
    ticked). The 24 drum wash lights light with the show, the 8 haze cabinets run, and the 10 platform reveal strips play.
    Owner: b2, after item 36.
42. **Camera shake, player dancing and the DANCE HUD in the stadium** (finding 4; the user, 2026-11-06, the rec, ticked). Owner: b3.
43. **Sky bars taking orders: parked, not queued** (brief 42 answers 27, 31 and 79, "later"; finding 3; the user, 2026-11-06,
    left unticked). The switch-on list is in `docs/D2-HANDOFF.md`. Stays recorded until the user asks for it.
44. **Director's calls from the sweep, for the user to overrule:** finding 5 (heads and lasers don't play across the roof's
    underside) goes into item 39's options. Finding 8 (a forced scene for the stadium) goes to b2, for Play runs. Finding 7
    (roof ribs in the crown gaps), finding 9 (brief 41's test split and cache), answer 149's leftovers and the stale
    placeholder wording go on the fix list, owner b3 after items 40 and 42. Finding 6 (the floor pool's opacity) waits for
    the user's look.
45. **Director's calls from item 42, for the user to overrule (2026-11-06):** THROW works in the stadium through a per-venue box in
    `ClubThrow`'s server check, so players can throw sticks there, and the DANCE HUD disc's breath follows the stadium's rig
    through a small seam. Owner: b3, ahead of its fix list.
46. **Stadium lasers mostly in colour** (the user, 2026-11-06: "why are the lasers still only white"; the rec: "Mostly colour, white
    on hits"). Most beams take the show's current accent, with white kept for flashes on hits and drops. Brightness comes down as
    far as needed for the colour to show, replacing brief 44's "full brightness" (`LaserBrightness` 10000, `LaserEmission` 1) for
    coloured beams. Stadium only; ECLIPSE doesn't change. Owner: the club builder, with item 39's rows.
    Confirmed on real beams: 10000 is pure white. Coloured beams' brightness is 4 (the user, 2026-11-06, the rec: "4, true colours");
    white flashes keep the full brightness.
47. **The rings' undersides take colour too** (the user, 2026-11-06: "the LED strips on the underside of the rings are only white
    whereas the sides are colored"). Replaces brief 42 answer 63's steadily lit Tower white under the ring, if those are the
    strips meant. Owner: the club builder, with item 36's path.
48. **Director's calls from b3's fix list, for the user to overrule (2026-11-06):** the sweep's finding 7 stops here. The crown gaps'
    holes are fixed; what remains is stretches of parallel ribs with no crossing (widest gap 25.5 studs), and changing them means
    a full roof rebuild. `HeadRest.Tilt` stays at -1.571 (0.06 studs at 300). Owner b3: the PROVISIONAL spines and shoe
    (`docs/detail-notes/seoul/production.md:217` and `:245`, `seoul_roof_dims.py:88`) get settled or their fallbacks removed, and
    `production.md:89`'s laser count is corrected.
49. **The stadium's lights are mostly in colour too** (the user, 2026-11-06, the rec: "Mostly colour, like the lasers"). Heads, cones,
    floor pools, strips, bars, tower lines and the rings' undersides take the accent most of the time, with white on hits. Today by
    an offline count, heads are 35% coloured and strips 22%. Stadium only; ECLIPSE doesn't change. Owner: the club builder.
50. **One renderer for both venues** (the user, 2026-11-06, the rec: "Merge into one renderer"). `VenueRigSession` and `RaveRigSession`
    become one, so a new show feature reaches both venues and a missing one can't fail silently. The club builder scopes it first
    and proves ECLIPSE stays identical with the existing comparisons. A gap's quick fix ships first only when it's safe to carry
    across the merge. Owner: b2.
51. **Show behaviour gaps** (the user, 2026-11-06, the rec, ticked; `docs/reviews/2026-11-06-stadium-gaps.md`): glowstick colour,
    strobes on drops, special moments on peaks, lights responding to the stadium's event, Rave and Event laser looks, punchier head
    flashes, lasers in BASELINE. Owner: b2.
52. **Lights that never respond** (the same; ticked): head lenses and displays, monitor and sensor lenses go with the show; laser
    lenses follow their beams; roof uplights and terrace bollards go off by day. Owner: b2.
53. **DJs and crowd gaps** (the same; ticked): DJ gear and screens animate, a DJ front light, dancers drift and get pushed back, crowd
    throws on peaks. Owner: b3, with b2 for the front light.
54. **Smaller gaps** (the same; ticked): haze takes colour and LED lift on each hit (owner b2); no thunder or wet steps under the roof,
    MOON EVENTS tab and VISIT stamp know the stadium, the stadium's own off switches (owner b3).
55. **DJ consoles** (b3's questions, the user, 2026-11-06, both the rec): "Both venues animate": DJ screens in both venues get a
    beat-driven level meter and waveform from one shared client module, a visible change to ECLIPSE that item 50's identity proof
    must expect. "Add the laptop and headphones": the stadium's console gains them. Goes in the next batched rebuild, with the DJ
    front light (item 53). Owner: b3; the director batches the rebuild.
56. **The floor pool is one uploaded gradient image** (the user, 2026-11-06, the rec: "Upload a gradient image"). The Beam fan read as a
    hard-edged star with dark wedges in Play, not item 34's diffuse gradient. A small radial gradient image replaces the fan. Owner: b2.
    The user uploaded it: `SoftRadialGlow`, image id 138008987916418.
57. **The next batched rebuild** (the director's list, 2026-11-06): the DJ front light (item 53), the stadium console's laptop and
    headphones (item 55), roof uplights and terrace bollards tagged for day and night (item 52, `b2-46-gaps52`; Roof and Towers).
    Owner of the writer's turn: b3, once these are on branches. At the next serve restart: delete the stray
    `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau`, whose folder vanishes.
    Also in that rebuild: drop the built `FlashMaxRate` attribute (`Build/init.luau:3742`), per item 61.
58. **Filed from b3's report (2026-11-06):** other PROVISIONAL stand-ins in `seoul_roof`, `seoul_roof_fit` and `seoul_stadium` get settled or removed (owner b3, with item 48; any geometry change comes to the director). DJ screens use `Kit.Display` colours with no venue accent, for now, in both venues (the director's call, for the user to overrule). `ClubThrowConfig.MaxOnFloor` 30 stays shared across venues until a Play shows it's too few.
59. **STAFF teleports for the stadium** (the user, 2026-11-06: "Staff menu teleport section has a Hanmadang subsection with teleport to
    inside the stadium, and by the "main" entry next to the street"). A Hanmadang group in STAFF's TELEPORT section with two
    stops: the stadium's floor, and the entry plaza on the arrival axis where Dalbit-daero ends.
60. **Lasers stop at the rings and aim lower** (the user, 2026-11-06: "stadium lasers are not hit-colliding with the stadium rings. They
    should also not always aim above the rings - they should be aiming lower"). Beams stop on the overhead rings, and much more of
    the aim sits below the rings, over the bowl and crowd, still above head height. Roof scans stay, as part of the mix. Owner: b2.
61. **The flash cap rises to 10 a second in both venues** (the user, 2026-11-06: "Lets raise the flash cap first"; 10 a second, the rec;
    "Both venues, everything", against-rec, the rec was stadium lasers only; replaces DECISIONS 6f's 3 a second). Reduce motion holds
    3 a second, and a short flashing-lights notice shows on first entry to a venue, pointing to that setting (the rec). The
    user was told 3 a second is the common photosensitive threshold. ECLIPSE's show changes on purpose: its numerics and identity
    baselines move once, with item 50's proofs re-based on this change.
    Answers after b5's measurements (the user, 2026-11-06, all the rec): STROBE BURST rises to 10 a second. Reduce motion keeps no flashes,
    exactly as today, replacing "holds 3 a second". The notice reads "Flashing lights: REDUCE MOTION in Settings",
    once per venue per player, saved with their data, skipped with reduce motion on. Director's call, for the user to overrule: a new
    runtime cap no constructor reads carries the 10, so no rebuild is needed; item 57's rebuild drops the stale built `FlashMaxRate`.
62. **Rapid laser firing, a new stadium laser pattern** (the user, 2026-11-06: "they should also rapidly fire on and off in groups or
    individually like in raves. This should be an additional laser firing pattern"). Answers, all 2026-11-06: rate "16th notes on the
    beat, but also mix with energy as well" (the rec was 16ths alone): 16ths locked to the music, 8ths at lower energy, and 8ths
    where 16ths would pass the cap; groups: chase round the ring, alternating groups, random individuals (the rec) and whole fan
    bursts (added by the user); when, the rec: high-energy sections (drops, peaks, hard scenes such as Hammer, Machine and Supernova,
    and hard tracks); motion, the rec: beams keep sweeping while they fire, in the accent, with white for hits. Owner: b5.
63. **Stronger, narrower cones, with at most 2/3 of the overhead lamps lit** (the user, 2026-11-06: "increase the light lamp cone strength,
    but reduce the firing angle a bit. And change it so the stadium overhead lamps only fire at most 2/3rds of the total at a time").
    Cone strength rises and `HeadAngle` falls by a little. At most 2/3 of the overhead ring lamps are lit at any moment, and which
    ones changes with the show. The pylon heads aren't overhead lamps, so they aren't counted (the director's call, for the user to
    overrule). Owner: b2.
64. **Tower shapes, another high-energy stadium laser pattern** (the user, 2026-11-06: lasers fire "against other laser truss towers to
    collectively draw out a shape"; "The shape transitions by shutting off the lasers so when they refire, it's cleanly in the next
    shape. While drawing the shape, they should still maintain movement like scanning up and down the targeted truss tower"). Answers,
    all the rec, 2026-11-06, the shape list with an addition: the 8 towers in rotation draw an octagon (next neighbour), two squares
    (every 2nd), an eight-point star (every 3rd) and a cross through the centre (added by the user). The scan is a wave round the
    ring. Change every 4 bars: beams cut one beat before the bar and refire on the downbeat. It takes turns with rapid firing (item 62),
    phrase by phrase. All other lasers go dark while heads, strips and other lights keep running. A fan of 5 beams per laser spreads up
    the target tower from just above head height to its top. Colour is the show's accent, with white on the refire. Stadium only. Owner: b5.
65. **The lowest a stadium laser fires is the top of the first inner wall** (the user, 2026-11-06, a sequence: "Remove the constraint to not
    fire at heads. Let the stadium lasers hit the ground", then "Second correction: Don't let the laser angle fire into the ground, for
    any of them in the stadium, the lowest they can fire into is the top of the first layer inner stadium wall (top of door, and where
    the circle LED sit)"). This replaces every earlier above-head-height rule for the stadium's lasers (items 39, 60, 62 and 64): one
    aim limit for all of them, at that wall top's height. Nothing fires into the floor. The aim itself is limited, so a beam isn't
    just cut short in mid-air. Beams still stop at what they hit and pass through characters. ECLIPSE doesn't change. Owner: b2, with b5
    for items 62 and 64.
66. **Overhead lamps with ECLIPSE's shape and contrast** (the user, 2026-11-06: "Third correction or update to the prior request on improving
    the stadium overhead lamp lights: I want them to have the same concrete shape and contrast as ECLIPSE"). This updates item 63:
    the stadium's cones read with the same defined edge and contrast against the dark as ECLIPSE's. Brief 44's items (cones reach the
    floor, read as 3D) stand. The user adds: "To me, Eclipse reads as a 3d cone despite it being 2d", so ECLIPSE's flat, camera-facing way of drawing
    meets brief 44's ask to read as 3D, and is allowed here. The user also recalls: "in the first iteration where I assume stadium lights copied
    eclipse, the stadium lights looked bugged out like flat 2d triangles", so a plain copy is known to fail: the cause must be found first. Owner: b6.
    Answers (the user, 2026-11-06, both the rec, after seeing captures): "ECLIPSE's fade + hotter lens": ECLIPSE's two fading, camera-facing beams replace the ribbons, with its smoke and brightness, and a hot
    lens end, and a new capture is shown before it's accepted. "Yes, fade out above the floor": this changes brief 44's reach. A cone may visibly die out above the floor, and the pool marks where it lands.
    Levels (the user, 2026-11-06, the rec, after seeing peak captures: "Raise rest, cap peak"): between bursts the cones rest at about double today's light, peaks stop short so violet keeps its colour, and beams dim when the viewer is close to them. Stadium only, no rebuild. Starting values rest core T 0.72 and peak core T 0.35, tuned in Kit. A capture of rest and burst comes before it's called done.
67. **Thicker LEDs, thinner rings** (the user, 2026-11-06: "make the LED strips on the stadium rings thicker themselves, and the outer rings
    thinner to 0.6x. My initial request to make the rings thicker REFERRED to the LEDs"; answers, both the rec). This corrects brief 43
    item 15. Every ring's structure, old and new, goes to 0.6x of today's section (1.8x the original, from 3x). The strips, side and
    underside, go to 3x their size (about 0.6 deep and 1.2 tall). Heads, lasers and hanging fixtures move with the rings. Needs a Production
    rebuild and a movement-data update. Owner: b8.
    Strips stay centred on their bands on all five rings, and the secondary ring's strip breaks around its 10 PA carriers (the user, 2026-11-06:
    "Break the strip at carriers"; against-rec, the rec was lowering every strip to a quarter of the band's depth).
68. **The stadium DJ's laptop sits on the counter** (the user, 2026-11-06: "why is the laptop floating above air"; answer, the rec: "Move it onto the counter").
    On all 10 counters the laptop and its stand sit fully on the counter top, with nothing past its edge, and the DJ's reach is adjusted to match. The check
    proves every laptop part's plan position is on the counter, not just the legs. Needs a Stadium rebuild, batched with the next one. Owner: b3.
69. **What "less intense" meant for the floor pool** (the user, 2026-11-06: "less intense was mainly because too many firing at the same time was overwhelming").
    This clarifies the "less intense" request: the overwhelm was mainly how many heads fired together, which item 63's 2/3 cap addresses. Each pool need not stay faint, and may be
    raised so it reads as the diffuse gradient the user asked for. Owner: b9.
70. **The stadium crowd spreads across the floor** (the user, 2026-11-06, asked how the full crowd of 120 should sit, today one band 46 to 56 studs from the centre on a floor reaching 221: "Spread across the floor";
    against-rec, the rec was keeping the front-of-stage crush). Dancers fill out much more of the floor, walkers get through, and the crush at the stage's front goes. This overrides the density rule for the stadium's floor. Owner: b3.
71. **Less clutter from the stadium lasers at full firing** (the user, 2026-11-06, with a screenshot: "The lasers at full firing count looks like a mess"; three answers the rec, one the user's own).
    - How many: "About a third, taking turns": at the highest energy about 24 of the 72 lasers fire at a time, swapping by group on the beat. Every laser together only in whole-rig bursts on peak drops.
    - How they move: "Mirror across the stadium": each group moves in step with its mirror image on the far side, so crossings form clean X and V shapes.
    - The fan: "1 beam per laser" (the user, 2026-11-06, seeing 3 beams at full firing still read as a lattice; the rec): 1 beam per laser in normal scenes and rapid firing, going to 5 only for tower shapes (item 64) and peak bursts.
    - The line: "Very slightly thinner" (the user's own; the rec was thinner and less bright): a very small width reduction, brightness unchanged.
    ECLIPSE doesn't change. Items 62 and 64 keep their own firing inside these limits. Owner: b9, with b5 for items 62 and 64.
    Tower shapes follow the limit (the user: "3 per tower, 24 lasers", the rec): item 64's shapes use 3 lasers on each of the 8 towers, 5 beams each.
    More answers (the user, 2026-11-06, all the rec): "At most 24 everywhere": never more than about 24 lasers at any energy, except peak-drop bursts. "Yes, mirror everywhere": every stadium look moves in mirrored pairs, which ends Hypnosis's and Tidal's ring chase and Machine's alternating swap in the stadium, not ECLIPSE. "Stays whole-rig": STAFF's LASER SWEEP lights every laser. "10% thinner": `LaserWidth` 5 to 4.5.
    The director's call, for the user to overrule: reduce motion holds one group, with no swaps or bursts.
72. **How much of a track the firing patterns take, and the notice's shortest text** (the user, 2026-11-06, both the rec). "About half of a hard track": rapid firing and tower shapes (items 62, 64), measured at 58% overall and 89% on
    StadiumRave, take about half of a hard track, and calm scenes fire them only inside a drop. "Use that wording": where item 61's notice doesn't fit, including portrait phones (`ScreenOrientation` is `Sensor`), its shortest form is
    "Flashing lights: REDUCE MOTION". If measuring shows it clips, b5 brings a shorter one to the user. Owner: b5.
73. **Stadium cone flashes stop at peak; near-beam edges stay** (the user, 2026-11-06, both the rec, after seeing a live burst white out). "Flash stops at peak": a stadium cone can still turn white on a hit, but no brighter than its normal peak, so it can't blow out; other fixtures keep their boost, and ECLIPSE doesn't change. "Leave them": the faint straight edges from the nearest beams stay, with no image upload. The round white blob over the stage in that capture may be another system; b6 is finding its source. Owner: b6.
    The look is accepted (the user, 2026-11-06, the rec: "Accept the look"), after seeing live, rest and held-burst captures. b6 removes the old beam code. A white flash hasn't been captured since the flash stop went in, so the white-out isn't proven gone; if the blob is seen, b6 compares Bloom and strobes then.
74. **The DJ goes dark in the stadium's BLACKOUT DROP** (the user, 2026-11-06, the rec: "DJ goes dark"). The DJ front lights go to Brightness 0 there, as live at 881da412. ECLIPSE keeps its own behaviour, where the DJ stays lit.
75. **The stadium's floor rings dim to a warm line** (the user, 2026-11-06, seeing `docs/46-captures/b12c-floor-rings.jpg`, "Dim to a warm line", the rec): from floor level the rings were near-white with a strong glow and dancers beside them washed to glowing white. They read as a warm line on the floor and dancers keep their colours; they stay visible from above. The DJ's laptop and deck screens stay as they are (the user: "Leave them"). Owner: b8.
    Metal brass nearly vanished at floor level under a dark wash (`docs/46-captures/b12r-bands-floor.jpg`), so the user chose "Brass, but not metal" (2026-11-06, the rec): the same warm brass colour with a matte finish.
76. **Tower shapes fire in sequence instead of scanning** (the user, 2026-11-06: "replace the up and down motion with a sequence of firing on and off between lasers coming from the source tower"; all the rec). This replaces item 64's scan and its wave round the ring.
    - Each tower's 3 lasers take turns on 8th notes, one lit at a time; all 8 towers change together, so the shape stays complete: 8 lasers and 40 beams lit at once, not 24 and 120.
    - Every laser's 5-beam fan holds still, evenly spread across the top third of the target tower (the user, 2026-11-06: "distribute evenly across the top third of the target tower"). No beam moves.
    - Everything else in item 64 stays: shapes rotate every 4 bars, beams cut one beat before the bar, refire white on the downbeat, then the accent. The first 8th after the refire starts with laser 1.
    - Reduce motion: one laser per tower stays lit and steady, no sequence. Owner: b5.
77. **The stadium's top rings ripple up and down in a sine wave** (the user, 2026-11-06: "the top rings in the stadium move up and down, and they collectively follow a sinusodial pattern"; all the rec except the travel, the user's own).
    - Pattern: "Ripple, inner to outer": each of the five rings stays a flat, level circle and rises and falls a little behind its neighbour, so a sine wave travels outward.
    - Travel: "About 6 studs", downward only: the rest position is the top of the movement, because the ring tops sit 0.5 studs under the roof steel.
    - Timing: "Always, speed follows energy": about one cycle per 16 bars in calm scenes, quickening to one per 4 bars at high energy, locked to the music's beat grid so every player sees the same position.
    - Hangers: "Stretch with the ring": the 15 hangers lengthen and shorten with their top ends fixed, so rings always look hung.
    - What moves: rings with everything mounted on them (heads, lasers, LED bars, LED strips, underside lines). The PA, roof steel and cross members stay still.
    - Lasers: "Beams re-aim to keep the limit": ring lasers and heads ride the ring and their angle corrects, so no laser dips under the wall top (item 65) and a beam's far end stays steady.
    - More answers (the user, 2026-11-06, all the rec), after b8's route: cross members "Move with the rings": each follows the two rings it joins, which changes "stay still" for them. PA carriers "Slant with the ring": the 10 bars pivot between the moving ring and the still PA hanger, up to about 46 degrees; roof rods only if it looks wrong. Lag 1/8 of a cycle between neighbours. "Ease at start and end": rings settle at the top over a song's first and last few bars.
    - Reduce motion: "Hold still at the top". ECLIPSE doesn't change. Owner: b8.
78. **The white-violet blob at a stadium peak goes** (the user, 2026-11-06, seeing `docs/46-captures/b12r-burst-blob.jpg`: "Find it and remove it", the rec): a big oval over the stage and a second glow at the left at PeakTime about 101.7; gone with Bloom off, so something very bright is being bloomed. It is the CO2 jets (`StadiumBlasts`, item 37; `docs/46-captures/b12t-co2.jpg`): 18 white jets overlapping under Bloom. The user, the same day, all the rec: "Keep jets, thin them out": smaller, thinner jets, read as separate white columns round the stage with no solid oval, the DJ and far side visible; "Same treatment" for every jet in the stadium. Bloom stays frozen. Owner: b9.
    - Correction (b15's Play run, 2026-11-07): the blob is the peak fog puff, not the CO2 jets. Puffs fired alone reproduce it (`docs/46-captures/b12w-puff-8.jpg`, a blown-out white hiding the DJ), and jets fired alone make no glow. The user, seeing the captures, "Lower glow, half the puffs" (the rec): a stadium peak puff takes ECLIPSE's `Emission` 0.3 and about half the count, on the stadium puff emitter only, so ECLIPSE's haze, the ambient cells and STAFF's FOG BLAST stay as they are. Jets: "Keep thin, then check" (the rec): they stay thinned; once the puff is fixed, one Play run confirms they fire and whether they read as jets, and if they're invisible it comes back to the user. Owner: b15.
    - The check (b15's Play run, 2026-11-07): the puff fix passes at a real peak (`docs/46-captures/b12x-peak-raised.jpg`), but the thinned jets are faint grey wisps from the floor and can't be seen from above. The user, "Bring part way back" (the rec): whiter and slightly wider columns, so they read as jets from both views without returning to their full size. Stadium only, one look to confirm. Owner: b15.
    - The next check (2026-11-07, `docs/46-captures/b12z-jets-floor.jpg`, small white puffs on the stage wall from the floor, nothing from above). The user, "One more step, then accept" (the rec): `Rate` back to ECLIPSE's value with the size unchanged, checked once; that look ships unless it looks broken.
79. **Rapid firing's random family lights partners together** (the director, 2026-11-06, under item 71's "Yes, mirror everywhere"): `fire_random` draws per pair, not per ray, so a lit laser's mirror partner is lit too. Owner: b5.
80. **A stadium moment draws on the floor** (the user, 2026-11-06, "Bring it onto the floor", the rec): the moment's circle runs as coded but its ring of crossings spins at radius 277, outside the floor's edge, with 0 of 72 beams landing on the floor. Aim it at floor level on a ring inside the floor's edge, so the crowd stands in a spinning ring of pools. Stadium only; ECLIPSE doesn't change. Owner: b4.
    - After seeing `docs/46-captures/b12v-moment.jpg`, where the whole floor flooded solid red and no ring could be made out (the user, 2026-11-06, the rec: "Separate pools"): fewer, smaller and dimmer pools with dark floor between them, so the crowd can see a ring spinning around them. Owner: b4.
    - The check (2026-11-07, `docs/46-captures/b12z-moment-top.jpg`, 8 separate turning pools, very faint on a near-black floor at the pulse's faint end). The user, "Leave them as they are" (against the rec of stronger pools): subtle pools on a dark floor, with the moment carried by the beams.
81. **The moving rings' speaker mounts get a linear servo** (the user, 2026-11-06: "connect the ring speakers to its mount through something that looks like a linear servo/mount. it currently looks like the speaker hangs in mid air on nothing, when the rings move"; "Ram plus slanting bars", the user's choice over the rec; "Yes, 10 on the carriers", the rec). Each of the 10 carrier bars on the secondary ring keeps its slant (item 77) and gains a dark steel ram: a fixed sleeve and a polished rod that slides to follow the ring, with a small bracket at each end, so the mount reads as visibly joined at every height. The speakers stay still. Owner: b8.
82. **Tower shapes run 4 bars, not a whole phrase** (the user, 2026-11-06: "halve the duration of that effect. I assume it's something like 8 bars, move it to 4"). Inside each pattern phrase, 4 bars of tower shapes then 4 of rapid firing ("Rapid firing", the rec), so firing patterns keep about half of a hard track. "Faster, two shapes a spell" (the user's choice over the rec): a shape changes every 2 bars, so each spell shows two shapes, with the cut one beat before each change and the refire white on laser 1. This replaces item 64's "every 4 bars" and "phrase by phrase"; item 76's sequence stays. Owner: the lasers builder, from `docs/builders/b5-lasers.md`.
    - A drop's landing (the user, 2026-11-06, "keep the grid from the phrase start"): where a 4-beat landing keeps its own look, the halves still count from the phrase start, so the first shape plays beats 4 to 8 (3 lit, 1 cut) and the second 8 to 16; 57 of 242 pattern phrases over the 33 tracks.
    - Other phrase lengths (the director's call): the walk from the phrase's start just clips, and a piece under `minBeats` joins its neighbour in the same stretch. Every track's inner phrases are 32 beats on a downbeat; the tails are the only other lengths in the catalogue.
    - Rapid firing's groups rotate across spells (`firstGroup`, like `firstShape`), which keeps item 62's four groups: a 4-bar half holds only two.
83. **Floor pools a little fainter** (the user, 2026-11-06, seeing `docs/46-captures/b12v-pool-eye.jpg`, a large strong white-grey pool from standing height, the rec: "Somewhat fainter"): keep the soft gradient and take the strength about halfway back towards the earlier fainter setting, so the floor's lines and colour still show through. `PatchT` 0.45. Whether that white was a white hit or the wrong colour is checked with a synced read and fixed if wrong.

## Answer check

Read at main fc83bc81 (b1, 2026-11-07, brief 50 item 5), from the code, not earlier reports. Live: read working in the code, naming what drives it; the sha is where it landed on main, and for `studio/build` or `studio/context` the delivery that took it to MOONLIGHT. A decision is live at the sha that enacted it. The last column is what a Play run still has to show (none where offline tests or the code read show it, or where it was seen in Play).

| Item | What | Status | Sha | How read working | Play |
|---|---|---|---|---|---|
| 1 | Which ring heads go | live | 56d8030d (Production live from e09cb73c) | `seoul_production.py:657` skips each place `keeps_head` rejects (every third by azimuth, `seoul_production_rings.py:62,100`); `seoul_production_checks.py:51-52` and `club/tests/show/seoul_manifest.luau:158` pin 72 heads (24 pylon, 48 ring). | N |
| 2 | New lasers are built fixtures | live | 56d8030d, 87c37e9c (Production live from e09cb73c) | `seoul_production_lasers.py` and `seoul_production_laserrows.py` build 72 lasers: Laser029-060 the pylons' Wall and Speaker rows, Laser061-072 Down rows on the outer ring. | N |
| 3 | Hit test on lasers | live | d4ebfb40, 6e5942ff, 7b531ea5 | One cast per beam (`BeamCast.luau:43-48`), its excludes from `StadiumLaserStops.paramsFor` (own pylon, characters); still beams recast only when moved or at `refresh` (`LaserFan.luau:333, 377`). Speaker rows now scan rather than aim at a speaker (finding). | Play: beams end on roof, towers, walls and speakers, not at their own lens (LASER SWEEP) |
| 4 | Head clearance at `LaserMinZ` | moved | 0d87c309, 693579d5 | To item 65, which "replaces every earlier above-head-height rule"; `seoul_production_checks.py:151` still holds each lens at or above `LaserMinZ`. | N |
| 5 | Cones stop at the floor | live | 7e60d7e7, af00f8c6, 4e9fc64c, 80620433 | `StadiumCones` `fit` takes the shortest of the reach, the plan floor's plane and the hit's plane (`ConeShape.planeStop` at the cone's true radius); ribbons removed; head SpotLights off while cones draw (`StadiumHeads.luau:435`). Offline `stadium_render_heads`. | N |
| 6 | Laser streaming | live | d4ebfb40, 8248130d | A cast that hits nothing is cut by `BeamLimit.allowed` (`BeamCast.luau:47`, `LaserFan.luau:460-463`) from plan data: the dry zone's heights, the footprint, the floor and the ring bands less each ring's drop. Offline `beam_limit.luau`. | Play: beams where the roof is streamed out |
| 7 | Colour wiring through the room frame | live | fc36b601 | `RigStadium.luau:372` `VenueColours.frame` takes the room frame's accent and the bus's roles. The role map is a second copy of ECLIPSE's rather than a reuse (finding). | Play: one accent at a time across heads, lasers and strips, changing at phrase starts and drops (`ShowScene` on the rig) |
| 8 | Movement data | live | 87c37e9c, e09cb73c | Numerics regenerated for 72 heads and 72 lasers; ECLIPSE proofs on plain GOLDEN SAME at f8515765. | Play: 72 heads and 72 lasers bound with no unbound warning; current and next track; a seek |
| 9 | Keep the look otherwise | moved | 7971c88f | Cones to items 29, 63 and 66; laser width and brightness to items 46 and 71; floor patches to items 34, 56, 69 and 83. The haze's lowering moved to brief 50 item 10. | N |
| 10 | One laser firing step | live | 405bc820, 3bc0e9c4 | `BeamCast.length`/`fire` is the only laser raycast, called by `LaserSystem.luau:38` and `LaserAims.luau:48`. | N |
| 11 | One laser system, the whole refactor | live | bba2c827, 0aad5eae, 7b531ea5, 5f276006, 33ede7a7 | `LaserSystem.drive` called by `ClubRigLasers.luau:25`, `LaserAims.luau:443, 466` (from `RigClub.luau:322-329`) and `LaserFan.luau:699, 706`; `RaveRigLasers` and `StadiumLasers` deleted. | Play: ECLIPSE's laser sweep unchanged on any track |
| 12 | The deletes | live (decision) | a9352783, 33ede7a7 | The 22 `SharedFamilyScene*` files are gone; `RaveRigLasers` and `StadiumLasers` deleted and unrequired; `ClubRigLasers.luau` forwards to `LaserSystem`. | N |
| 13 | Fix the old failures | live | 7ce5ad90, cd46725f, 8f3f18bf, 10e62ff2, 361c9611, 18c261b6, e125e9ca, cbd881b5, f182c550 (live from 574a99ca) | Dry zone: `sky/client/DryZoneLive.luau:39` calls `DryZone.fromPlan`, a crossing test in either winding (`DryZone.luau:213`), read by `StreetRain.client.luau:25,75`. Full suite 468 passed, 0 failed at f8515765, not rerun since. | Play: rain stops on the bowl floor under the roof (rain from the STAFF sky panel) |
| 14 | Roof fixes | live | 318ab50d, 8f3f18bf (live from 574a99ca) | The checks read built rows (`seoul_roof_checks.py:34,76`); no sliver pieces (`seoul_roof_skin.py:106` `MIN_PIECE`). | N |
| 15 | Tower fixes | live | 86a8039b, 0dae9b8f, fce29c4c, 251d9678, 39c37b64 (live from 574a99ca) | Slab edges flush along the oak (`seoul_towers_roof_fill.py:256-264`, `seoul_towers_fill_cuts.py` `flush_ends`); the sample rules in 86a8039b. | N |
| 16 | Laser and client work ships first | live (decision) | b4be06f3, 7e60d7e7, 393f5b35 | The client work merged ahead of the geometry. | N |
| 17 | Speed first | live (decision) | e09cb73c, 574a99ca, e125e9ca | The rig shipped first, the fixes as a second delivery; loose rib ends by exact distance (e125e9ca). | N |
| 18 | Hanger tops | live | e125e9ca (live from 574a99ca) | `seoul_production_spines.py:98-102,265-269` seats a sloped saddle on each spine-hung hanger, checked at `seoul_production_checks.py:314-321`; 15 saddles (DECISIONS b46-g8). | N |
| 19 | No trial for the rig delivery | live (decision) | e09cb73c | Straight to the MOONLIGHT turn. | N |
| 20 | Part lock the stadium | live | adcc22e2, f2582835 (live from e09cb73c) | `seoul_stadium.py:335` `structural_all` except the stage's unlocked models (`:623`); `seoul_roof.py:760` the whole roof; `seoul_production_rows.py:89` the frame; the flag set at `seoul_rows.py:599-609`. | N |
| 21 | The DJ staircase blocks the lift's exit | moved | 2c46a621 | To item 27 ("This replaces item 21's blocked exit, since the door it blocked goes too"); 68256427 removed the door. | N |
| 22 | The stadium DJs are animated | live | 321bd381, a3cfdca3 | `VenueStage.luau:307` `settleDj` calls `st.dance.perform`, which runs the venue's ClubDance controller (`VenueDance.luau:321, 412`). Runtime. | Play: DJs at their counters play acts on the beat |
| 23 | Remove "Peak-Time Driving Techno" | live | 10767a3e | No `DrivingTechno` left under `studio/` or `plans/`; gone from MOONLIGHT with the rig delivery (e09cb73c). | N |
| 24 | Player run speed 1.4x | live | e968229c | `Kit.Player.SprintScale` 1.4 published by `Sprint.server.luau:35-36`, read by `Sprint.client.luau:45, 89` (`SprintRules.target`); `tests/sprint.luau`. | N |
| 25 | Four DJs on stage, swapping | live | e968229c, cb0bca02, e1faac67, 96e7b3d7 | `Djs.OnStage` 4 reaches `VenueRun.luau:386` and `VenueDjs.luau:174`; swaps at `VenueDjs.luau:303` (`DjSwaps.new`), `:367` (`trackChanged`), `:422` (the incoming DJ's early start); by the stairs (item 27). | Play: at a natural track change one DJ walks down the spiral and one walks up |
| 26 | The roof's leftovers are accepted | live (decision) | 2bdaf555, f182c550 | `seoul_roof_dims.py:139-156` holds the accepted counts, read by `seoul_roof_skin_checks.py:109,187` and `seoul_roof_checks.py:566-575`. | N |
| 27 | Delete the stage lift; the stairs are the only way | live | 68256427, 7b581c4b (live from 574a99ca) | No `StageLift` left; the solid core and closed deck in `seoul_stadium_stage.py` and `seoul_below_*`. | Play: walk the spiral stage to pit and back, no lift openings |
| 28 | After the stage lift: core stays, staff pit stop | live | 68256427, f3a2069e | `Below.StaffStops` `StagePit_PIT` (`seoul_below.py:342`) read by `LiftFields.stops` and `LiftTowerRows.luau:527`; kept clear of the spiral by `seoul_below_checks.py`. | Play: STAFF TELEPORT BELOW B1 PIT lands on the open pit floor |
| 29 | Narrow beams | moved | b25f9231 | To items 63 (`HeadAngle`), 66 (cone transparencies, ribbons gone, "fade out above the floor"), 69 and 83 (`PatchT`) and 56 (no halo); none of its values remain. | N |
| 30 | Spread the overhead lights' aim | live | caf8ffe0, 5fcd0e59, 7b581c4b, d2f011ea | At compile time `Show/Aim.luau:236-244` `Aim.aimAt` moves each scene's target into the head's own footprint (`SeoulManifest.luau:236`, ring heads); `BaselineScan.luau:179, 302` the same; Play reads the regenerated numerics. | Play: ring heads light separate floor areas (`ShowScene`) |
| 31 | Director's calls (roof pairs, lasers at reach) | live (decision) | f182c550 | `ACCEPT_EDGES_SKIN` and `ACCEPT_RIBS_SKIN` (`seoul_roof_dims.py:150-154`, read at `seoul_roof_checks.py:575`); a laser that hits nothing fades at its reach (`BeamLimit`). | Play: a far-side beam doesn't pass through a stand streamed out |
| 32 | Aim spread answers | live | caf8ffe0 | Convergence goes through `RingPath.luau:95` to `Aim.aimAt`, no exception; `HeadRange` checked by `VenueBeams`. The light's reach is moot with SpotLights off (item 34). | Play: Convergence spreads, ring heads move in BASELINE (`ShowScene` convergence) |
| 33 | Deck rows at the mouth's crown stay | live (decision) | 7b581c4b | `seoul_roof_dims.py:146-149` names the three rows under the limit. | N |
| 34 | Softer floor shine, upward faces only, head SpotLights off | live | 4e9fc64c (dimmed by e9744d25, 2eaf1c16, 47c8369e) | A pool lands only on an upward face (`StadiumCones.luau:590`, `ConeShape.landsOn`; else the quad is off, `:427-433`); the SpotLight stays off while cones draw (`StadiumHeads.luau:435`). The gradient is item 56. | Play: no pool on truss or podium sides; any lit track |
| 35 | True blue in quiet moments | live | 2f78aee6 | `RoomWash.luau:78` scales the ambient mix so the wash's floor is full Blue in both venues; stadium sticks take the wash through `VenueStickWash.write` (`RigStadium.luau:373`). | Play: near-full blue wash and sticks in Orbit or Hypnosis (`ShowScene` orbit) |
| 36 | Stadium LED strips, bars and tower lines animate | live | 503dc612, 6bf4d686, a2967fc7, 307dd06e, 49cd7cd3 | `RigStadium.luau:175-179` calls `StadiumStrips.write` each frame with the bus's LED levels, `VenueColours.stripTint` and the song position; walls, the 24 bars and the 17 tower lines bound at `RigStadiumSetup.luau:469-475`. Runtime. | Play: strips, bars and tower lines change level and accent; any track; read the console for `StadiumStrips` warnings |
| 37 | Confetti, CO2 jets and fog blast in the stadium | live | a481ad1f, bad2cb07 | `RigStadium.luau:378` calls `StadiumBlasts.frame` (RoomBlasts events, peaks); jets at the 10 parapet and 8 pylon points (`StadiumBlastsPlan.jets`); STAFF goes to the presser's venue (`Sky.server.luau` `clubLights.request(kind, clubLights.venueOf(player))`, `ClubLights.luau:97-101`). | Play: STAFF CONFETTI and FOG BLAST pressed in the stadium fire there |
| 38 | BLACKOUT, STROBE and SWEEP follow the venue | live | 75941980, 4fba60ba, b17e2df6 | `RigStadium.luau:380` runs `StadiumLightsCues.step` on the cue `ClubLights` publishes on the stadium's Config (`StadiumLightsRules`); `:382` darkens the DJ lights on `over.dark`. STROBE BURST's probe is open, brief 50 item 8. | Play: BLACKOUT DROP, STROBE BURST, LASER SWEEP pressed in the stadium |
| 39 | Stadium lasers move far more | moved to brief 51 (item 67) | a84d0b6c, f549299c, 74b61f96 | Today, until brief 51's engine lands: Scans through `LaserScan` (`LaserFan.luau:225`) and the stadium's rows and tuning (`Kit.luau:8410-8445`; `roof_sweep` `LaserLooks.luau:276`). The heads stay on the floor (brief 50 item 17, the user: "Lasers only"). | N (superseded) |
| 40 | The stadium's crowd and DJs follow the music | live | a3cfdca3 | `VenueDance.luau:412` starts the dancers' and DJs' `ClubDance` controllers; `:366` feeds the beat follower's events each tick and fires the drop. | Play: most dancers change move on a peak (seek `Seek_Hanmadang`) |
| 41 | Drum washes, haze and reveal strips run | live | 6c7f67f4, a7402687 | `RigStadium.luau:428` `StadiumFixtures.write` (washes, cabinets); reveals through `StadiumStrips.luau:265` `takeReveal`, written each frame (`RigStadium.luau:179`). | Play: 24 washes in the wash colour, 8 cabinets emitting, 10 reveals moving |
| 42 | Camera shake, player dancing and the DANCE HUD in the stadium | live | 0d84fe33, 0d253434, cf302d64, 6fa56872, 1d6ef935 | `ClubShake.client.luau:310-313` and `DanceHudVenue.luau:130, 157` pick the venue by `VenueHere.at`; `DanceBounce.client.luau:104`. | Play: shake on beats, the HUD's shake slider, the dance locked to the stadium's beat |
| 43 | Sky bars taking orders: parked | live (decision) | 04c629a2 | Recorded as parked, not queued; the switch-on list at `docs/D2-HANDOFF.md:137`. | N |
| 44 | Director's calls from the sweep | moved to brief 51 (item 67) | 04c629a2, 6c7f67f4 | Today, until brief 51's engine lands: Finding 8: `RigStadium.luau:331` reads `ShowScene`. Finding 5 to item 39 and brief 50 item 17 ("Lasers only"); finding 7 to item 48; finding 6 to items 56, 69 and 83; finding 9's test split in c0d2d1ff. | N (superseded) |
| 45 | Director's calls from item 42 (THROW per venue, the disc's breath) | live | c230b6fd, 017a9f9e | `ClubThrow.luau:283` lets any show venue's box through (`VenueHere.at`); breath from `DanceHudRules.breathLevel` (`DanceHud.client.luau:349`). | Play: THROW on the stadium floor throws, outside every venue it's refused |
| 46 | Stadium lasers mostly in colour | live | f53b8b07, a48a273c, 94213610 | `LaserBrightnessColour` read at `VenueBeams.luau:327` for coloured beams in LaserFan; `accentRest` colours every beam but hits. | Play: beams carry the accent, white on hits |
| 47 | Ring undersides take colour | live | 5821abe3, dc69d8f4 | `StadiumStrips.luau:381-382` adds each underside line to the nearest side strip's panel (`UndersideMap.addLine`, `:334`), tinted by `StepTint.next` (`:442`) in `StadiumStrips.write`. | Play: undersides show the accent from the floor; console has no "no ring underside line yet" |
| 48 | Director's calls from b3's fix list | live; rib crossings moved to brief 50 item 9 | 47b76a7e (Roof and Stadium live from 911c47de) | The seat, spine and shoe stand-ins and their fallbacks removed; `HeadRest.Tilt` stays. The rib crossings: the user, brief 50 item 9, "Rebuild the roof". | N |
| 49 | The stadium's lights mostly in colour | live | 3498efb2, 62aa8825 | `StadiumRig.luau:414` `VenueColours.head` (the wash, white only on a laser hit) feeds heads, cones and pools; `RigStadium.luau:175` `VenueColours.stripTint` the strips, bars, reveals, tower lines and undersides. | Play: heads and strips in the accent, white only on hits |
| 50 | One renderer for both venues | live | 65254e41, 62f44916, 410dd45c | `RigSession.luau:106-122` runs the one frame order; `RaveRig.client.luau:102` picks `RigClub` or `RigStadium`; `RigFamilies.check` at `RigSession.luau:128`. ECLIPSE's identity rests on a recorded GOLDEN SAME at 4005552e. | Play: both venues run, no `RigFamilies` warning |
| 51 | Show behaviour gaps | live | 78628867, 3d90c911, 472f071e, 898dd60b, 4a3fda15, f78f85bc | `RigStadium.luau`: sticks `:373`, drop strobes `:413-422`, moments `:395`, event `:353`, laser looks `:390` (`StadiumRig.luau:610`), head flashes `:392`, BASELINE lasers `:397`. | Play: strobes and a moment at a peak drop (`Seek_Hanmadang` about 99.3 on StadiumBigRoomHouseD) |
| 52 | Lights that never respond | live | 729f5f02, d7687fa3 (Roof and Towers live from 911c47de) | Lenses and displays `StadiumHeads.luau:429-445`, laser lenses `LaserFan.luau:390`, sensors and monitors `StadiumFixtures.write`; day and night tags `SeoulRows.luau:187` read by `DayNight.client.luau:157-161`. | Play: lenses sink in a dark scene; uplights and bollards off at noon |
| 53 | DJs and crowd gaps | live | 4808c158, 6f5d6672, bf9e7d76, f5ad2d83, 2a810a7e (light built, live from 911c47de) | DJ gear `DjGear.client.luau` per venue; front light `RigStadium.luau:496` `StadiumDjLights.start`; drift and walk-back `VenueDance.luau:304`; crowd throws `VenueDance.luau:484` to `ClubCrowdThrow.onDrop`. | Play: dancers throw sticks on a peak; DJ front lights follow the heads |
| 54 | Smaller gaps | live | 10c32792, 44d5f8c0, 08e28582, 6b24a1c3, 1ed10faf, 52a1c470, d909834c | Haze colour `RigStadium.luau:375`; LED lift on hits `VenueLevel.hit`; dry zone `DryZoneLive` (thunder, wet steps); the EVENTS tab; VISIT's "Stadium" by `ProfileAreas`; the venue's own Families. | Play: no full thunder under the roof in rain; EVENTS shows ON in a stadium event |
| 55 | DJ consoles in both venues | live | ba6e1976, d4fc4bc9, 2a810a7e | `DjScreens.client.luau:220` `DjScreenLevels.step`, drawn at `:244, 246` in both venues (`Kit.DjScreens`); laptop and headphones built in item 57. | Play: screens show a beat meter and waveform in both venues (seen in TestPlace2 only) |
| 56 | The floor pool is one uploaded gradient image | live | 5a4987ce, a272caf3 | `Kit` `PatchImage` read by `VenueBeams.luau:319`, `RigStadiumSetup.luau:202`; `StadiumCones` `poolOn` (`:329`) draws one flat Beam quad with it. | Play: a soft gradient, no star or wedges |
| 57 | The next batched rebuild | live in part; moved in part | d4fc4bc9, bf9e7d76, d7687fa3 (live from 911c47de) | DJ front lights (`StadiumDjLights.luau`), laptop and headphones (`seoul_stadium_stage.py:775`), day and night tags (`SeoulRows.luau:187`, read by `DayNight.client.luau:157`). The stray `.kitcheck/Kit.luau` moved to brief 50 item 2. The built `FlashMaxRate` attribute (`Build/init.luau:3742`) is none: filed for the next Building rebuild. | Play: roof uplights and terrace bollards dark by day (STAFF sky panel hour) |
| 58 | PROVISIONAL stand-ins settled or removed | none | c39680cf (filing only) | Still in the code: `seoul_roof.py:144-252`, `seoul_roof_fit.py:54,202`, `seoul_stadium.py:181,200,453`; they look dead now the real sources exist. Its two decisions hold (DJ screens use `Kit.Display`, `DjScreens.client.luau:44`; THROW `MaxOnFloor` 30). | N |
| 59 | STAFF teleports for the stadium | live | 59112bfb | `Kit` `ExtraTeleports` `Hanmadang_FLOOR` and `Hanmadang_ENTRY` (`Kit.luau:9513-9516`) read by `SkyStaff.luau:172`. | Play: STAFF TELEPORT HANMADANG lands on the floor facing the stage and on the entry plaza |
| 60 | Lasers stop at the rings and aim lower | live | f615889f, c6fdaf80, 8248130d | The rings are in the rig's steel, which no laser excludes (`StadiumLaserStops`); `BeamLimit.allowed` clips at streamed-out rings; lower aims by `baseTilt`; its head-height part moved to item 65. | Play: rays end on the rings, no mid-air ends over the floor |
| 61 | The flash cap rises to 10 a second | live; burst strobing kept, brief 50 item 11 | b0aab4a2, 205f464a, c754c27d, b663b560, 8a9ac97d | `Show.Flash` (`Kit.luau:8136-8137`) picked by `Comfort.flashRate` (`Comfort.luau:58`), used at `RigCache.luau:143, 366` and `EclipseShadow.client.luau:129`; the notice `FlashNotice.new` at `MoonHud.client.luau:153`. | Play: the notice's early close, one pill, portrait width (not seen) |
| 62 | Rapid laser firing | moved to brief 51 (item 67) | f8cc6ae0, d003fe02 | Today, until brief 51's engine lands: `RoomShow.luau:448, 633` to `PatternPlan.compile/rowAt`; the step from `Comfort.subdivision` (`PatternPlan.luau:233, 306`); groups `LaserLooks.firePicks/fireMask` (`LaserLooks.luau:284-322`). | N (superseded) |
| 63 | Stronger, narrower cones, at most 2/3 lit | live | 91d664eb | `HeadAngle` 12, `HeadLitShare` 2/3: `StadiumRig.luau:419, 430` `StadiumHeadCap.step/boost` on the ring heads only; the cone strength moved to item 66. | Play: at most 32 of 48 ring heads lit, no dark patch |
| 64 | Tower shapes | moved to brief 51 (item 67) | a9fbb86f, c8142c63, a23025dc | Today, until brief 51's engine lands: `TowerShapes.target/column/low/height` aimed through LaserFan's `f.shape`; shapes by `shapeOffsets`; 3 lasers a tower (`Kit.luau:8484`). | N (superseded) |
| 65 | The lowest a laser fires is the first inner wall's top | live | 9536589c, 0d87c309, 693579d5 | `LaserScan.lowest` against `Production.LaserWall` at `LaserFan.luau:225`; shapes at or above it (`TowerShapes.low`). | Play: no beam into the floor in low looks |
| 66 | Overhead lamps with ECLIPSE's shape and contrast | live | 9c84860f, f3fda852, 80620433 | `StadiumCones` two FaceCamera beams a head; `ConeShape.coreOpacity` (`ConeShape.luau:170`) with `ConeRestT`, `ConePeakT`, `ConeRestLevel`. | Play: at rest and at a burst |
| 67 | Thicker LEDs, thinner rings | live | 76bb5f9c, dc69d8f4, 90eea1fe, a6617145 | `seoul_production_rings.py` and `seoul_production_strips.py` with `_check_strip_parts` and `_check_strips_carriers`; Production built, in MOONLIGHT from main 81a92085. | N (offline checks); a 0.55 dark stretch on secondary pieces 10 and 30 is a finding |
| 68 | The laptop sits on the counter | live | e9c6091f, ab6e4bb3 (Stadium grafted live from 81a92085) | `seoul_stadium_stage.py:799` `_laptop`; the check at `:1118-1142` holds every laptop and headphone part over the counter top. | N |
| 69 | "Less intense" meant too many at once | live (decision) | f7513feb, 2f6e0354 | The overwhelm is item 63's lit-head cap (`HeadLitShare`, `StadiumHeadCap`); the pool's strength is item 83's. | N |
| 70 | The stadium crowd spreads across the floor | live | 7026692e, 3e2c5f8a, d5d9ec60 | `Crowd.Spread` passed by `VenueRun.luau:345` to `VenueCrowd.luau:150` `FloorSpots.spread`; `DriftRoom` at `VenueStage.luau:375`. Seen in TestPlace2 (r 53-195). | Play: at Full the dancers spread r 52-196 in MOONLIGHT, walkers get through |
| 71 | Less clutter at full firing | moved to brief 51 (item 67) | a5ced542, 64e55bf1, c5ba8e18, b4be09ab, 45013591 | Today, until brief 51's engine lands: `StadiumRig.gateFor` (`StadiumRig.luau:458`) to `LaserGroups.lit/keep/level`: 3 groups of mirror pairs, at most 24 lit, 1 beam a laser outside bursts, `LaserWidth` 4.5; shapes exempt. | N (superseded) |
| 72 | Patterns take about half a hard track; the notice's shortest text | live | d762e772, a64d1150, 2e70055a, 8a9ac97d | `hardShare` read at `PatternPlan.luau:214`; `TightWords` picked by `FlashNoticeRules.pick`. | Play: the short notice at narrow width |
| 73 | Stadium cone flashes stop at peak | live | 3c847024, 80620433 | `StadiumCones` `dim` clamps at `math.min(c.level, 1)`, Brightness stays `ConeBrightness`; near-beam edges left (decision). The floor pool isn't clamped (finding). | Play: at a burst no cone passes its peak |
| 74 | The DJ goes dark in BLACKOUT DROP | live | bf4a228b | `RigStadium.luau:382` `StadiumDjLights.dark(djLights, over.dark)`, set on `CUE.Off` (`StadiumLightsRules.luau:229`), Brightness 0 at `StadiumDjLights.luau:158-166`; offline `stadium_render_fixtures.luau:557-593`. | N |
| 75 | Floor rings dim to a warm line | live | e8aa8332, aa85f213, 336c4c75, 21fde138 | `Kit` `FloorBand` matte brass, read through `F_BAND` in `seoul_stadium_floor.py:126,493`; Stadium rebuilt, plan ef8c6331da6c in MOONLIGHT. | Play: the bands read as a warm line from the floor |
| 76 | Tower shapes fire in sequence | moved to brief 51 (item 67) | edc362a1, 51e47c26, 445e3cd9, 8f69fed7 | Today, until brief 51's engine lands: `PatternPlan.luau:313` gives the sequence beats; turn t lights each tower's place t mod n + 1 (`Show/Lasers.luau:55-59, 760`); fans hold over the top third. Seen in Play on one track. | N (superseded) |
| 77 | Top rings ripple in a sine wave | live | 441f4067, 564fc79e | `RigStadium.luau:369` calls `StadiumRings.step` (RingRipple from the song position); lasers re-aim through `LaserFan.luau:226` (`RingRipple.laserPitch`). Runtime. | Play: wall far ends and a second client (not seen) |
| 78 | The white-violet blob goes | live | ce866e0a, 4af479cf, 031829c8, fc01b97c, 611f2f9f, cf2567b0 | The puff takes `Rave.Haze.Emission` (`StadiumBlasts.luau:122` into `ClubBlasts.luau:294`) and `PuffShare` (`StadiumBlasts.luau:187`); jets `Size`, `Brightness`, `LightInfluence` at `StadiumBlastsPlan.luau:147-149`. Seen in Play: blob gone; jets accepted (the user: "One more step, then accept"). | N |
| 79 | Random family lights partners together | moved to brief 51 (item 67) | f849762f, 7aea6a75, c3601d7c | Today, until brief 51's engine lands: The draw key is the pair (`Show/Lasers.luau:439`, `:577`, `LaserLooks.luau:294`). | N (superseded) |
| 80 | A stadium moment draws on the floor | live | 690d8d69, a7d7a1df | `StadiumMoments.luau:117-123, 199-235` reads `MomentRing`, `MomentPools`, `MomentPatchT`; built at `RigStadium.luau:547`. Faint pools accepted (the user: "Leave them as they are"). | N (seen) |
| 81 | Ring speakers on linear servos | live | 61a0d85a, 66308d90, d0e5816b | `seoul_production_rams.py` builds the rams; `StadiumRings.luau:18-22` moves bracket, sleeve and rod. Written in place in MOONLIGHT and saved. Join seen by eye. | Play: rams while streaming in and out |
| 82 | Tower shapes run 4 bars | moved to brief 51 (item 67) | 0dc2a208, c0845a19, dee09cb9 | Today, until brief 51's engine lands: `spellBars` 4 sets the halves (`PatternPlan.luau:336`), `shapeBars` 2 the changes (`:290, 307`). | N (superseded) |
| 83 | Floor pools a little fainter | live | 47c8369e | `PatchT` 0.45 read at runtime: `VenueBeams.luau:317`, `RigStadiumSetup.luau:167,200`, `StadiumCones.luau:508-513`, `StadiumMoments.luau:313` (the show compiler doesn't need it). | Play: a pool at full level from eye height (BigRoom near 110 s) |
