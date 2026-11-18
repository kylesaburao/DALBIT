# gust: GUST's junction storey hall and park, and its light (brief 79)

Started 2026-11-16 by dir4 as gust-hall's successor (gust-hall's file, `gust-hall.md`, keeps that area's history and
open items, which this area now owns). No test place of its own: offline work; Studio is lent by the director.


## Pause record (2026-11-18, director d2's closeout; current)
- **Live in MOONLIGHT** (nothing saved; saves are notices):
  - Brief 82 item 8 (park lift hall change): Towers at main 51d783e0b (cab floors are markers, cab panels and LiftCar
    lights gone; the lifts runtime owns the moving cab).
  - Brief 81 (JunctionMid, the closed storey in MOONLIGHT's old slot): context at main f93ed8886; OwnTower 1823 to 1951;
    context.sums and skymask.sums retaken on main at 8c3e52ccf (they also caught up with quality's turn).
  - Brief 79 items 8, 12 to 17 (kit-light faces, park ceiling ParkSoffit 0.05 on the beams' side face, 12 GardenPond
    lights on the pond ring, kit lights take Shadows from their Kit kind): Towers, Below, Roof, Site, Stadium at main
    c1ef2d6b2 (Production unchanged); sky mask current (world 9cd0d0dd, sums unchanged). 381 lights gained shadows, 45 lost.
- **Brief 79 still open:** the garden (bollards, uplights, lanterns, steps) is judged later now the faces are live (item
  15); no capture of the built look has gone to the user yet. Recipes: `docs/detail-notes/79/tuning-play.md`,
  `tuning-play-2.md`.
- **Test budget (each suite within 5 s; rust's audit rows: Seoul and context suites, build on_frame, game_junction*.rs):
  WIP, not landed.** Branch `gust-test-cuts` db14dbfb4 (from c1ef2d6b2), worktree `k-bbq-roblox-gust-82`. Rule (d2):
  time each suite alone first; cut only those really over 5 s alone.
  - Done: deleted on_frame.luau (+ on_frame_harness), seat_facing_test.py (+ seat_facing.luau), seoul_patch.luau
    (+ seoul_patch_real.luau; retired_suites_test KEPT list updated); skymaskraster cut to a small sample (1.6 s CPU,
    all 11 tests kept); seoul_fingerprint cut to fixtures over a new `studio/context/tests/seoul_stub_plan.luau`
    (empty section pages; 1.0 s CPU); seoul_towers_check.sh no longer reads pages, so only crate changes select it.
  - Restored (under 5 s alone): seoul_stadium, seoul_below, seoul_production_real, seoul_site, seoul_build5o,
    seoul_production, district_counts (exited 1 on the export: unexplained, check), boutique (untimed).
  - Left: time skymaskdriver, boutique, game_junction.rs (keep the hall-off digest proof), game_junction_checks.rs;
    run which_suites for the range and its suites, `cargo test -p whichsuites --test retired_suites_test`,
    `code_quality --check-new`, the folder check; fix stale comments naming the deleted suites (OnFrame.luau 35,
    SeoulPatch.luau 27, SeoulTree.luau 21; gust-room.md, b5-rust-seoul.md); then land normally.
- **Open items:** about 101 Soffits outside GUST (Roof 37, Stadium 64) keep Kit.Light.Soffit's face as built: check
  their directions; the sky car's non-pad lamps still pass "" (sky-car's call); `garden_fit/stone.rs` has its own
  face_toward (rust's list); SkyMask's fetch slicing peaks about 240 ms under load (passed to the sky mask's owner).
- Worktrees: `k-bbq-roblox-gust` (docs), `k-bbq-roblox-gust-82` (gust-test-cuts), `k-bbq-roblox-gust-81` (landed,
  idle). No helpers or jobs running.

## Pause record (2026-11-17, dir5 session, form: pause; superseded by the 2026-11-18 record)
- Phase / step: brief 79 resume step (1) done offline plus three read-only MOONLIGHT reads (studio-reader, sonnet; no
  writes): the cause of the orange ceiling is found. No code written, no branch moved: `gust-park-light` ab8053b02 and
  `gust-old-junction` 7c9afedfb as below. No helpers running. Nothing touched in the place.
- **Found: Gust's kit lights face the wrong way.** Every part in `Workspace.DalbitSeoul.Towers.Gust` is lowered with
  orientation (90, -31, 0) (an X turn of 90 degrees under the -31 yaw), and a kit light row's face (`""` in
  `game/junction/lights.rs` and `game/hall/lights.rs`, so `Kit.light` keeps the kind's own face) is applied in that
  turned part frame. World directions read in MOONLIGHT:
  - all 89 Soffits (Face Bottom, on oak beams/rafters, Y about 90): (0.51, 0, -0.86), horizontal. Each shines from its
    part's end/side along the ceiling, so it rakes across the beams: the orange flood and the slats, which stay with
    shadows off (lit sides against dark undersides). The design is "SurfaceLight down" (hall-park.md section 8);
  - all 47 GardenUplight SpotLights (Face Top, fixtures 1 x 1 x 0.5 at Y about 2): (-0.51, 0, 0.86), sideways, not
    up: one reason the night garden stays dark at every tuning;
  - 11 GardenStep (Face Front): (0, 1, 0), up (the 4 pond-rim strips at Y 1.6 and 7 under landings; check the
    design's intent for the landing ones: hall-park.md says "under the stair's landings");
  - 2 LiftCar (Bottom): sideways too. LobbyCeiling, Led and BackBar parts are at (0, -31, 0) or face correctly.
  - PointLights (34 GardenBollard, 8 GardenLantern, 1 Lamp) have no face and are fine.
  DalbitSeoul holds 190 Soffits and 227 GardenUplights in all, so other towers' junctions (and brief 81's JunctionMid)
  likely carry the same fault; DalbitDistrict.Block_DALBIT.Hall.CeilingGlow has 8 Soffits, unchecked.
- **So the earlier tuning numbers are void** (Soffits 0.3 shadows off, ambient x2/x3, garden values): they were set
  against sideways lights. Item 8's choice ("soft glow on the beams, 0.3, no shadows") was made on the wrong premise: a
  corrected (down) Soffit lights only below the beam within range 52 (to Y about 36, nothing in the park), so the
  ceiling would read as in `sunset-A-nosoffit.jpg` (dark oak with the glow-strip lines). A design question for the
  user through the director.
- The pond (`detail-16-9-0`): water Glass 34,62,66, 58.48 x 55.16 x 0.6, Transparency 0, Reflectance 0.3, centre
  Y 1.5 (opaque, so a light under it can't show through); floor Slate 41,47,54 at Y 1.15; island Concrete 26 x 26 at
  Y 1.6; rim strips 1.5 wide at Y 1.6; 12 stepping stones; 4 GardenUplights at 9 studs from the centre (island
  column). Pond light candidates for the Play, client-only: (a) warm PointLights low over the water at the island's
  foot; (b) SurfaceLights on the rim strips' inner faces washing the water; (c) the rim GardenSteps raised. Any change
  of the water's finish (transparency) needs the user's word.
- **First resume action:** send the director the cause above and the design question (corrected Soffits give a dark
  ceiling: keep that, or a soft warm glow some other way, for example the Soffits facing up to wash the deck between
  the beams), and tell rust (seoul-facades owner) before any crate change. The fix, after the answer: one shared place
  derives each kit light's row face from the lowered part's orientation (the face whose world normal matches the
  kind's intended direction), used by both junction and hall lights; a test that each kit light's world direction
  matches its kind; check `SeoulRowsRead` (row face must be an Enum.NormalId name) and `Kit.light(part, kind, face)`
  take a non-empty face (they do in code: SeoulRowsRead.face, Kit.light's `face` argument). Load
  `harness:conceptual-first` first. It moves `context.sums` (other towers): tell the director. Then the tuning Play
  recipe sets each light's face client-side by the same rule, A/Bs Soffits (corrected 0.6 with shadows, 0.3 without,
  off) and re-tunes the zone and garden from scratch, with the pond candidates; captures to the user.

## Pause record (2026-11-17, form: pause; superseded by the one above for brief 79's state)
- Phase / step: brief 79 (GUST sky park lighting) between its final tuning Play and the user's yes on the look; brief 81
  (JunctionMid in the old megatall's gap) built offline, held for the MOONLIGHT context turn. No builder survives:
  a new gust starts from this file.
- HEAD: this record lands on main from `gust-park-light` (docs only). Branches, both pushed:
  `gust-park-light` (this file only); `gust-old-junction` 7c9afedfb (brief 81, worktree `k-bbq-roblox-gust-81`; from
  b4c473b85; not landed). Uncommitted on purpose: none (captures are gitignored).
- Place: MOONLIGHT in Edit after the last Play (the user saved it before that Play); nothing of gust's was ever
  written in Edit; no sibling, backup or half-built folder of gust's.
- Transient changes left in the place: none (every Play's client changes discarded at Stop; the sky Cue read back
  "Cycle"). The last playtest left the client camera Scriptable at Stop, discarded with the Play.
- Done: brief 79 item 4 (the cause): the orange, slatted ceiling is the always-on Soffit SurfaceLights over the park,
  not the low sun (above, "In flight"); the user then chose items 8-11 (brief 79 on main 8b15af769): the park's ceiling
  lights their own Kit kind at about 0.3 with shadows off; no stronger ceiling glow, the garden lights carry the night;
  the zone only lifts shadows (ambient about x2, exposure +0.3, no sun cut); warm pond-edge lights; one read-only
  tuning Play for the user's yes before building. rust cleared the seoul-facades changes (follow Hook::LiftLobby for a
  park zone hook, test beside its tests; extend any hook-kind list); sky-car: add Park and Kit.Hall values in Kit.luau
  in place, plain values. Brief 81: 7c9afedfb adds JunctionMid in Context.ownTower on its own
  Random(Kit.OwnTower.MidSeed = 2), mock test over all three junctions (128 parts each, none colliding, OwnTower
  1987), README 16/20/24; 76 suites pass, --check-new ALL PASS, folder check empty; the old slot had no infill.
- Half done: brief 79's final tuning Play ran (2026-11-17) but its look is NOT ready for the user, and no reviewer has
  checked its captures. Its findings (playtest, sonnet; unreviewed):
  - With 67 park Soffits at 0.3 and shadows off, the zone at ambient x2 and exposure +0.3, the night garden lights
    (bollard 1.5/16, uplight 2/48, lantern 1.5/18, step 1/8) and 20 pond-edge PointLights (1, range 12, no shadows,
    1.5 inside the rim at Y 2.0): too dim at all three hours; x3 helps a little and flattens the night.
  - The ceiling still read orange with hard slat shadows in view A at every hour, which disagrees with the earlier
    Soffits-off capture (flood and shadows gone): unexplained. Check whether other lights or strips (the playtest
    named "strip lights") light the beams, and that Shadows=false took.
  - The day bases differed from the earlier run (noon exposure -0.5 against -0.3 earlier); the earlier tuning at
    exposure +0.3 over -0.3 read as an even atrium at noon (tune1-noon-A/B).
  - The pond is one Glass part in Gust `detail-16-9-0`, 58.5 x 55.2, centre (1335.7, 1.5, -306.1), top Y 1.8, rim top
    about Y 2.1; it reads only as a pale patch at noon, so water needs its own answer (a light under or in the water).
- Captures (local only, `k-bbq-roblox-gust/docs/gust79-captures/`, may be gone): the cause pair
  `sunset-A-asis.jpg` (orange flood, hard slat shadows) and `sunset-A-nosoffit.jpg` (Soffits off: ceiling near black,
  thin slot lines); `sunset-A-nodiffuse/-noambient/-nosun.jpg` (unchanged from asis); `night-*-asis.jpg` (park near
  black, ceiling orange); `tune1-*`/`tune2-*` (the first tuning, reviewed: night C a lit evening garden at ambient x2
  with the raised garden lights; noon A/B an even atrium; ceiling still orange); `final1-*` (the last candidate: dim,
  ceiling orange) and `final2-*-C.jpg` (ambient x3); `baseline-night-B.jpg` (as it is: almost pitch black).
- Waiting on: nothing from the director; the user's yes on a look (not yet shown).
- Resume: (1) a new gust has a reviewer (sonnet) check the final1/final2 captures and finds why the ceiling stays
  orange at Soffit 0.3 without shadows (a studio-reader or the next Play: list every Light under the hall's ceiling
  by kind); (2) asks the director for one more read-only tuning Play in MOONLIGHT with that fixed and a stronger
  exposure lift for day (the zone's factors the same at every hour), plus a water light, then shows the user;
  (3) after the yes, implementers build: Kit kind for the park's ceiling lights (hall/lights.rs, junction ceiling
  lights, keyed to HALL), the Park Interiors entry and its zone hook, pond lights in DayNight.kinds, garden light
  values; ask for the MOONLIGHT turn. Brief 81 waits for quality's q70-dupes and sky-car's Context split, then rebases
  and goes to a context turn (retake context.sums there).

## The area

- **Owns:** everything `gust-hall.md` owned (J's interior hall and park, brief 66 answer 21; the hall package
  `tools/rs/seoul-facades/src/game/hall/`, its data and `Kit.Hall`), plus brief 79: the park's light (an interior zone
  entry for the park in `Kit.Atmosphere.Interiors`, warm night lights, the ceiling's hidden light).
- **Contacts:** director dir4 (`main`); rust owns `tools/rs` conventions and is porting generators (message it before
  changing `seoul-facades`); sky-car is splitting Kit (message it before touching Kit.Hall or Atmosphere structure);
  lasers owns the Interiors entries it changed for brief 77 (agree a new entry's shape with it).

## Worktrees and branches

- `k-bbq-roblox-gust` on `gust-park-light` (from main 32af5800c): brief 79.
- gust-hall's worktrees are listed in `gust-hall.md`.

## Live state

As `gust-hall.md` "Live state", plus the 2026-11-18 pause record above.
- **Towers (DalbitSeoul) live build: main 51d783e0b** (2026-11-17, brief 82 item 8, gust-park-lift-cab landed at
  5fe0424ae): GUST's park lift cab floors are markers, the cab ceiling panels and their 2 LiftCar lights gone (the lifts
  runtime owns the moving cab); Towers 95,555 parts, 368 lights; BuildVersion_Towers 4ba9a42047eb.

## In flight (brief 79)

- Item 4 (confirm the cause), 2026-11-16: two read-only Plays in MOONLIGHT (the first stopped on my height error: the
  park's slab is world Y ~1, the ceiling's beam undersides Y 88; heights "2,001" are above the street at Y -2,000). The
  rerun measured but its captures rendered blank. Sunset's sun is 0.7 degrees up (direction -0.970, 0.013, 0.242), so it
  can't strike the beams' undersides directly, and rays toward it meet other beams. Every park light is Enabled at night
  (34 bollards 0.6/10, 47 uplights 1/36, 8 lanterns, 11 steps, 89 Soffits 0.6/52 always on, all 255,196,140); the oak
  beams are Wood (150,104,58). Cause unconfirmed; the candidates are the sunset sky's diffuse and outdoor-ambient light
  and the always-on Soffits. Views that work: A camera (1325.5, 10, -288.9) at (1356.3, 87, -340.3); B (1218.3, 12,
  -236.5) at (1388.0, 30, -344.6); C (1621.3, 40, -286.5) at (1352.0, 5, -342.9). The cue is SkySync's Cue attribute.
- Survey (2026-11-16): hall and park are one volume (J's inner volume, slab 2,001 to the ceiling, MOONLIGHT's plate
  inside, J frame x -227..227, z -161..161; world through Kit.Building's yaw). The park already has night-only lights
  through Kit.Atmosphere.DayNight: 34 GardenBollard, 47 GardenUplight (15 under trees), 8 GardenLantern, 11
  GardenStep; the ceiling's hidden light is 28 hall + 61 junction Kit.Light.Soffit, always on and shared. A zone part
  comes from an Interiors row (`seoul-core` writer `interior`, as the lift lobbies' `Hook::LiftLobby`); the hall has no
  zone hook yet.
- Agreed: lasers, a `Park` entry with AmbientScale over 1 and Scale on Lighting (Brightness, the Environment scales);
  sky-car, add to Kit.luau in place with plain Kit.Hall values, gust lands first.

- Item 4 result (third MOONLIGHT Play, 2026-11-16, captures under docs/gust79-captures/, local only): the orange,
  slatted ceiling is the always-on Soffit SurfaceLights over the park (0.6/52, shadows on): at sunset, switching them
  off removed the flood and the slat shadows, while zeroing the sky's diffuse, cutting the outdoor ambient and the sun
  (Brightness 0) changed nothing; the night view A looks the same as sunset. Not the low sun: stopped for the user's
  decision. Tuning seen: ambient x2 with exposure +0.3 and night garden lights (bollard 1.5/16, uplight 2/48, lantern
  1.5/18, step 1/8) give a lit evening garden from view C; noon reads as an even atrium; sunset needed ambient x3.5 with
  the sun halved; the pond is flat black in every view; Soffits 1.2 make the ceiling worse, 0.3 still orange and slatted.
  Captures work with the Studio window in front, camera set Scriptable, 2.5 s, screen_capture with no camera argument.

## Open items

- gust-hall's open items 1 to 5 (`gust-hall.md`).
