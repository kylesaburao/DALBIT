# Undelivered promises: briefs 41 to 46 (read-only sweep, 2026-11-06)

Reviewed at main 02e3763c. Same shape as brief 42 answer 63: a user answer recorded, parked with "later" or "until", then not picked up. Item 36's strips and bars, item 37's stadium effects and the old joints list are known and left out.

**Counts:** 9 undelivered (5 CONFIRMED, 4 LIKELY), 8 superseded, 9 stale placeholder groups. Ranked by what a player would notice.

## Findings

### 1. High, CONFIRMED: the stadium's crowd and DJs don't follow the music

- **The user's words:**
  - Brief 41 answer 15: "DJs, dancers and club NPCs read the shared musical beat".
  - Brief 41 answer 23 and item 21: "the server-side DJs, dancers and NPCs run per venue on that venue's music".
  - Brief 42 answer 29: "server consumers (DJs, dancers, NPCs) run per venue on its zone's music".
  - `venues.md:94` adds "reading the same published cue map and the shared beat".
- **Today:**
  - A stadium dancer gets one looped move on arrival, never retimed: `studio/club/VenueStage.luau:205-208` (`danceOn`).
  - DJ acts load the same way (`VenueStage.luau:243-253`). The only `AdjustSpeed` in the file is the swap walk's gait (`:624`).
  - Drops reach only the DJs' listeners (`VenueStage.luau:387`, `:784`; subscriber `VenueDjs.luau:417`). `VenueCrowd` has none.
  - `Kit.ShowVenues.hanmadang.Beat` still has Djs, Dancers, Npcs and Shake false (`studio/build/Kit.luau:8415-8422`). No code reads a venue's copy of those switches, so they can't turn anything on.
- **Why undelivered:** this is the dormant Beat from `seoul/production.md:272-276` ("Minimal and dormant until the show is designed"). Answer 143 made Show and Rave live and Beat stayed behind. ECLIPSE's retiming, drop lift, moments and pairs (`ClubDance.luau:45-62`) have no stadium path.
- **Also:** the one wired beat consumer, the DJs' drops, warns once per track for having no published `HanmadangLife` cue maps (`b6-club.md:184-185`).
- **Player notices:** up to 120 dancers loop at a fixed speed, off the beat. The drop hits and only the hype DJs react. Direction: one per-venue beat path for the crowd and acts.

### 2. High, CONFIRMED: the 24 drum wash lights never light

- **The user's words:** brief 42 answer 24: "wash lights on the drum's inside face round the concourse, for the outer crowd. They are designed as data now and run later by the shared show system." The Binding section says the stadium's lights "register as a venue".
- **Narrowing:** answer 143 said "lights, lasers"; answer 144 scoped the build to "the stadium's tagged heads and lasers". This is the same narrowing that dropped answer 63. Items 36 and 37 name strips, bars, confetti, CO2 and fog, but not the washes.
- **Today:**
  - 24 Wash rows exist in `SeoulShowPlan`, and each `ClubPar` is built off: `seoul_production_fixtures.py:793` (last argument False).
  - `SeoulManifest` emits heads only. `StadiumRig.bind` (`StadiumRig.luau:238-270`) tries the head key, then `LaserFan.bind`, which needs an `Origin` attachment, so a wash binds as nothing, silently.
  - No client file reads `Family.Wash`. `RoomWash` is the bus's colour, not these lights.
- **Same path, smaller:** the 10 DJ platform `Reveal` strips carry fixture rows but are plain steady Glow (`seoul_stadium_stage.py:612-613`), so the parapet never reacts. The 8 haze cabinets' emitters are built off (`seoul_production_fixtures.py:741`) and nothing reads them (`b6-club.md:70`); bowl haze comes from brief 44 answer 6's client haze, and no answer retired the cabinets.
- **Player notices:** the concourse edge and outer crowd get no show light, and dark can fixtures sit on the drum. Direction: decide whether washes, reveals and cabinets join the room frame with item 36's path. While there, make item 37's scope cover every LIGHTS cue: BLACKOUT DROP, STROBE BURST and LASER SWEEP also write no venue and look only under `Dalbit.Building` (`b6-club.md:68-69`).

### 3. Medium, CONFIRMED: the sky bars can't take an order

- **The user's words:** brief 42 answer 27: "Its ordering hooks into Moonlight's food system later". Answer 31: "so the food system can switch them on later. No ordering runtime in this brief". Answer 79: "The bars stay untagged with their anchors recorded".
- **Today:**
  - The plan has `BarAnchors` and "no TabletPlaces or TabletSeats rows" (`seoul_towers_sky.py:49`).
  - Nothing outside the generators and its pages reads `BarAnchors`.
  - `Kit.Food` places and bar places list no sky bar (`Kit.luau:12090-12091`).
  - `studio/services/.../DalbitFood` and `DalbitBars` have no `seoul` or `hanmadang` reference.
- **Why undelivered:** the switch-on list sits only in `docs/D2-HANDOFF.md:137`, with no owner and no later brief.
- **Player notices:** three lit bars with stools, sittable, with no bartender and no menu at the top of each tower. Direction: give it a brief or record that the bars stay decor.

### 4. Medium, LIKELY: no camera shake, beat-locked dancing or DANCE HUD in the stadium

- **The user's words:** brief 41 answer 21 (the shake on the beat grid), answer 22 ("Players' own dances follow the shared beat too"), answer 23 (more than one venue), and brief 42 answer 143 ("Live, ECLIPSE's settings"). None names the stadium for these directly, hence LIKELY.
- **Today:**
  - `ClubShake.client.luau:205` reads only `VenueNames.Default`, and `:320` gates on ECLIPSE's box.
  - `DanceBounce.client.luau:121` uses the same gate; `DanceTempo.luau:75` reads only ECLIPSE's grid.
  - `DancePlay.luau:10` says "Outside ECLIPSE it plays at its base tempo".
  - The entry's `Crowd.Shake` (`Kit.luau:8430-8434`) and `Names.InVenue` "InHanmadang" (`:8449`) have no reader or writer. The geometry's `Zone` is parsed (`VenueRun.luau:297`) and never used, though `seoul/production.md:126` planned it as "the in the venue box (the shake, glowsticks, the DANCE HUD tab)".
- **Player notices:** the floor feels flat next to ECLIPSE, and a player's dance runs at a free tempo while the stadium's music plays. Direction: ask the user whether the stadium should feel like ECLIPSE here.

### 5. Medium, LIKELY: the show doesn't play across the roof's underside

- **The user's words:** brief 42 answer 126: "the show's moving lights and lasers play across it during sets". Answer 140: "get a longer reach and steeper tilt, per venue, so beams sweep the 180 to 220 underside". (Brief 43 answer 7 lowered the heights only.)
- **Today:**
  - The limit exists (`HeadTiltMax = 120`, `Kit.luau:8370`; `TiltMax` 0.524 rad in the plan).
  - Ring heads each "light its own floor area in every scene" (`SeoulManifest.luau:24-25`).
  - All 30 zones sit on the floor or the pylon volume, with Center z 0 or 24.445.
  - Laser rows: 28 Out at Rise 10, 16 Wall at tilt -0.5, 12 Down at tilt -20, 16 Speaker at about 0.2. Only the fan's yaw moves. None targets the roof.
- **Why LIKELY:** I read the zone and aim data, not every family's formula. Brief 46 items 30 and 32 point ring heads at the floor, but no answer drops the roof, and item 34's SpotLights-off doesn't address cones.
- **Player notices:** moving light never crosses the oak ceiling, except where a rising laser happens to end on it. Direction: confirm with the user that floor-only is what they want now.

### 6. Medium, LIKELY: the floor pool isn't dimmer than the user asked it to be

- **The user's words:** brief 46 item 34: "make the spotlight shine on the ground less intense", "gets dimmer".
- **Today:** commit e9744d25 made the pool more opaque after that request (`PatchT` 0.88 to 0.7, `PatchHaloT` 0.96 to 0.88, "the floor pools read"), with no user answer recorded: `Kit.luau:8392, 8394`. That is also past item 29's starting 0.8 and 0.93. `docs/builders/b6-club.md:75` leaves it for "the user judges".
- **Why LIKELY:** the centre is more opaque than item 29's, but the gradient also replaced the two circles, so overall brightness needs eyes. Not seen in Play.
- **Player notices:** the pool's centre may read stronger than before the complaint. Direction: put the 0.7 choice to the user at their next look.

### 7. Low, LIKELY: roof ribs missing in the crown gaps

- **The user's words:** brief 42 answer 149: "defer every issue". The handoff's list says "ribs in the crown gaps (visible from below)" (`DIRECTOR-HANDOFF.md:292`, `s2.md:104`).
- **Today:** no record of a fix. Brief 46 item 13 lists FAIL lines and suites, not this nit, and no plan check covers it now.
- **Why LIKELY:** I didn't measure the geometry. Direction: ask the geometry owner to close or drop it.

### 8. Low, CONFIRMED: no forced scene for the stadium

- **The user's words:** brief 41 answer 23 ("scene plan and off switches"); `venues.md:83` lists a "forced scene" per venue; brief 45 lists forced scenes as preserved.
- **Today:** `VenueRigSession.luau:20` says "and no forced scene". `45-precomputed-shows/README.md:219-221` notes it passes nil.
- **Player notices:** nothing. It only removes a way to show or test a stadium scene on demand.

### 9. Low, CONFIRMED: brief 41 answer 28's test speed-up never landed

- **The user's words:** "Profile it in agent, propose improvements, and implement", "Cache compiled shows". The answer says the rave tests "run as five suites" and the code "keeps a compiled-show cache".
- **Today:** `studio/club/tests/rave.sh` and `rave.luau` are still one suite. 4f0937be isn't on main. `b6-club.md` records "Not started", and I found no such cache. Brief 45's data is a different thing and no user answer replaced this.
- **Player notices:** nothing; about 1,676 s of CPU per run remains the cost.

## Answer 149's post-delivery list

| Item (owner's list) | Status at 02e3763c |
|---|---|
| The plan's FAIL lines (30, then 24) | **Done:** `seoul_plan.py --check` gives 0 FAIL, exit 0 (I ran it). Some limits now record user acceptances (brief 46 items 14, 15, 26, 31, 33) |
| Roof and towers suites, fit_all | **Done:** 12 suites passed, 0 failed (I ran them; see "What I verified"). `fit_all` has a test (`seoul_landscape_geom_test.py:366`) |
| Gate's 13 new files at 0 | **Done:** the five I sampled are in the baseline |
| Stage lift, rain, seats, shoes, slab edges | **Done** in the second delivery (`s3.md:68`); no `StageLift` left in `studio/lifts` or `studio/context` code |
| `RIG_TRUSSES_PENDING` | **Open, no player effect:** still `True` at `seoul_towers_venue_checks.py:94` |
| `HeadRest.Tilt` exact | **Open, left on purpose:** still -1.571 (0.01 degree, `b6-club.md`) |
| `roof_bands` against `roof_keepouts` | **Open as far as I can see, no player effect:** both still exist (`seoul_towers_roof_seat.py:390`, `seoul_towers_lines.py:290`); I didn't compare their bodies |
| File splits | **Open, no player effect:** `seoul_towers_facade_recess.py` 1,015 lines, `seoul_production.py` 982, `seoul_roof_ribs_layout.py` 980 |
| Ribs in crown gaps, deck over member tops | **No record of a fix** (finding 7) |
| `DalbitDistrict_Pre5o` backup | **Not checked:** place state |
| Part-merging investigation | **Done** by briefs 43 and 45's report; further merges are the user's call |

## Stale placeholder wording (delivered, or no longer true)

- **Tied to item 36 (true until it ships, then stale):** `Kit.luau:11208-11209`; `studio/readme/README.server.lua:41, 1107, 1335, 7244-7245` and their mirror in `Workspace.README.lua`; `seoul/production.md:156, 255`; `venues.md:103` "v1.3 items (open)" and its version line.
- `Kit.luau:8344`: "placeholder until b4 wires the stadium's cast". It is wired.
- `Kit.luau:8347`: "the rest unspawned". `VenueDjs.luau:36` spawns the whole cast for swaps.
- `README.server.lua:7256-7257`: "on seoul-s3-kit until b1's venue contract is on main".
- `SeoulRoom.luau:17`: "the stadium has no haze renderer". `StadiumHaze` has existed since brief 44.
- `seoul/production.md:6, 125, 253, 265, 272-276`: OPEN questions, placeholder keys, the dormant Kit entry.
- `venues.md:61, 70`: "Until then", "until the build turn". `RaveRig.client.luau:87, 264` keep the fallback, though `Build/init.luau:3656` now sets the rig's venue.
- `seoul_roof_dims.py:35`: "PROVISIONAL until seoul_towers_roof_seat.SLOT_W", a copied 2.0 (`seoul_towers_roof_seat.py:150`).
- `seoul_production_monitors.py:23-25`: PROVISIONAL wells (s3's own note).

## Checked and delivered (no finding)

Read in code, not played:
- staff crowd and music rows and the stadium's own event (answers 37, 50);
- the headliner's rotation (38) and swaps with waiting DJs (item 25);
- DJ acts (item 22);
- drop fallback (143);
- rain under the roof (129);
- CityLights on the towers (75);
- the fall limit derived from the low level's depth (11);
- bowl haze following energy (brief 44 answers 6, 8);
- terrace lift stops (97, 104), working gates through `kit.Walls.swing` (7);
- the roof's uplights (126), 24 crowd and 7 DJ looks (41, 42);
- item 23's song removal, item 24's 1.4.

ECLIPSE's room families (brief 41 answers 14, 27), pars through the wash look included, have writers. Its blasts path is intact (`ClubBlastsWire.client.luau`).

## Superseded (a later user answer changed it)

- Answer 44 and 60, the stage lift: brief 46 items 27, 28.
- Answers 123, 124, 127, roof heights: brief 43 answer 7.
- Answer 142, the spine on the beam: brief 43 answer 10.
- Answer 49's storey figures: answer 67.
- Answer 77's gap and the galleries: answers 88, 89.
- Answers 32 and 36's house-event crowd: answer 50. Answer 33's seven on stage: brief 46 item 25.
- Brief 43 answers 13, 14, 17: answers 16, 18, 19; 96 of the heads: brief 46 answer 1.
- Answer 23's "own off switches": answer 143, stadium's `Show` is ECLIPSE's table by the user's choice.

## What I verified myself

- `PYTHONDONTWRITEBYTECODE=1 python3 studio/context/seoul_plan.py --check`: 0 FAIL, exit 0, nothing written.
- `python3 studio/gates/run_suites.py --only seoul_roof --only seoul_towers_test --only seoul_towers_raft --only seoul_towers_lobby_test --only seoul_landscape_geom`: 12 passed, 0 failed. `seoul_production_plan` and the full suite weren't rerun.
- Counted `SeoulShowPlan` rows: Head 72, Laser 72, LedStrip 30, LedBar 24, Wash 24, Reveal 10, Haze 8, Speaker 124.
- Code paths above by reading and grep.

## What I couldn't check

- Anything in Studio or Play (the brief forbids it): live tags, the district backup, how the washes or pools actually look, lasers 065, 066, 069.
- Whether every show family stays inside its zones (finding 5).
- Geometry beyond the plan checks, by the brief's scope.
