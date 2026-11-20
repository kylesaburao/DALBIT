# b6-club: the ECLIPSE club's show

## Movement data maintenance: both venues

For ECLIPSE or Hanmadang stage/rig changes, fixture geometry/limits, movement
settings, compiler changes or repertoire updates, follow the
[saved movement-data update procedure](../detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure).
Coordinate with the geometry owner before regeneration and deliver the matching
plans and numerics in the same candidate. This shared procedure applies to both venues.

Durable state for the club and stadium rig area (`docs/builders/README.md`). Held by b9 since 2026-11-06, replacing the session's b2. Earlier state: `docs/builders/b1.md` (club show integration, ClubRig, the venue runner) and `docs/builders/b2.md` (the show core, scenes); `docs/builders/b6.md` is another area's. The builder named b6 in this session owns item 66 only.

- **Area:** `studio/club` (ServerScriptService.DalbitClub + ReplicatedStorage.DalbitClub), the show core `studio/club/client/Show/`, ClubRig (`studio/build/Build/ClubRig.client.luau`, a Build file: build turn only) and its `ClubRig*` modules, the stadium's laser path (`LaserFan`, `LaserScan`, `BeamLimit`, `LaserSystem`, `VenueBeams`, `LaserGroups`, `StadiumRig`), the cones' pool, the venue session and `Kit.ClubLife.Show` (runtime-only: merges with its scripts).
- **Peers, brief 46:** b4 (renderer merge, `RigStadium`, `RigStadiumSetup`, `StadiumBaseLasers`, RigSession, `stadium_render`'s split; item 50), b5 (items 61, 62, 64, 72: `Lasers`, `PatternPlan`, the flash cap), b6 (item 66, the cones' look), b8 (item 67, rings and strips), b3 (the rebuild turn and the Play batches), b7 (brief 47).

## Live on main

Brief: `docs/prompts/46-stadium-lights-lasers.md`. Choices with the user's words are in `docs/DECISIONS.md`'s brief 46 blocks.

| Item | What | On main |
|---|---|---|
| 36 | Rig LED strips and bars animate on ECLIPSE's wall path; the 17 tower lines run with the show | 6bf4d686, 49cd7cd3 |
| 37, 41, 44 | Confetti, CO2 and fog blast in the stadium, STAFF follows the venue; drum washes reach the floor; cabinets and reveals run | 10acef7e |
| 38 | Staff cues follow the venue; heads keep moving under BLACKOUT DROP | 2d6c1cfc |
| 39, 46, 49 | Stadium laser rows and tuning, roof sweep; mostly colour, white on hits | 2d6c1cfc |
| 42 | Beat-locked dancing and the DANCE HUD, camera shake and bounce per venue | 5c6126a9 |
| 47 | The rings' underside strips show and take colour | 5c6126a9 |
| 51, 54 | Lasers take the Rave and Event looks, flashes take FlashBoost, glowsticks and haze take the wash, strips lift on hits | f78f85bc |
| 52 | Laser, head and monitor lenses go with the show; day-kind lights off by day (d7687fa3; Roof and Towers rebuilt in item 57) | 729f5f02 |
| 53, 55 | Stadium DJ front lights and drift; DJ screens | c7ea47db, 530a878c |
| 56 | The floor pool is one Beam quad of `SoftRadialGlow` (id 138008987916418) | c07ec437 |
| 60 | Beams stop on the rig's steel and rings; `Production.Rings` band clip where a ring isn't streamed in; aim lower | dd24d6e4, 8248130d |
| 63 | Stronger, narrower cones; at most 2/3 of the 48 ring heads lit (`StadiumHeadCap`); pylons aren't counted | 884d8915 |
| 65 | Lowest aim: `Production.LaserWall` {R 223.333, Z 30} through `LaserScan.lowest`, near-level rests by `LaserPitchCurve`. Head and landing clips removed | 693579d5 |
| 69 | Pool starting values `PatchT` 0.5, `PatchHaloScale` 2.2, for the user's eye | 68105873 |
| 71 | `LaserGroups`, called from `StadiumRig`: 3 groups of 12 mirror pairs, 2 lasers per tower, at most 24 lit at every energy, swapping on the beat; every laser only on `allAccent` bursts; 1 beam, 5 only for tower shapes and bursts (`MAX_KEPT`); `mirrored` rows in the stadium; `LaserWidth` 4.5; reduce motion holds one group. Exempt: STAFF's sweep, `f.shape`, `f.limited`. Client only, no rebuild | 776fc79f |

rave.sh on 884d8915: 97 passed, 0 failed.

**Item 65's limit.** z 30, the top of the band above the first inner wall. From the built rows: inner wall and opening heads 26.67 at R 223.6-223.7; the 24 wash lamps' round LED lenses 27.31-29.48 at R 222.3 (read as the user's "circle LED"; the Glow cove ring at z 27.31-27.48, R 235.6 is on the concourse soffit behind the wall); fascia 26.67-30, brass line 30.02-30.19. The real doors are outside this wall, R 248.6, head 12. The director took z 30 and told the user they may overrule it; the value is one line in `seoul_production_client.py` plus a regeneration. Built fans (`laser_rays`) still clip at the built `LaserMinZ`; they show only with scanning off.

**Item 78, closed on main:** the white-violet blob was the stadium's peak fog puff. The puff takes `Rave.Haze.Emission` (`StadiumBlasts` passes it as `puffEmission`, `ClubBlasts` reads it) and `Blasts.Fog.PuffShare` 0.5 (4af479cf, ce866e0a). The jets, `Blasts.Co2`: Size { 2, 8 }, Brightness 1, LightInfluence 0.2, Rate ECLIPSE's (cf2567b0). The floor pool `PatchT` 0.45 (47c8369e). Seen in Play: blob gone; the user accepted the jets ("One more step, then accept"). MOONLIGHT's Bloom reads Threshold 0.5 and Intensity 1.8, TestPlace2's 2 and 1, so judge look in MOONLIGHT.

## In flight

Nothing.

## Next Play list

Rays ending on rings; stubs at a ring's own band and no mid-air ends over the floor; the pool at a peak from above and from eye height; Rest's beams; the 2/3 cap with no dark patch; violet where cones cross; lenses (`lens.Transparency == 0.85 * (1 - max level)` at one instant); sticks; the strip lift; item 71: a full-firing capture from the stand the user's screenshot used, read by eye.

## Things a successor should know

A helper's turn ending to wait is forced into a hand-back: expect "not finished" reports. A helper stopped on a Monitor's end may need a message to continue. A peak burst inside a rapid-firing phrase strobes all 72 (`limited` frames, at most 10 a second): by design of items 62 and 71. Name each run's log. `Kit` is a numerics input, and main moves often: land with one job that merges main, takes either side of generated files, regenerates and pushes when current. TestPlace2's ground is older than MOONLIGHT's.

## Brief 41 answer 27 (item 20's ClubRig families, Haze and Blasts on; no Play run)

**Live:** on main 1cc0c6ce (2026-11-03), in MOONLIGHT through Rojo. rave.sh 96/0 on 93ede79c; full suite and gate
green (8 new files recorded at 0).

Spec: `docs/prompts/41-show-control.md` answers 16, 19, 27 and item 20; `docs/reviews/41-show-control-review.md`
findings 1 and 2.

**Contract.** The venue session (RaveRigSession, the bus's only writer) writes each frame, from the session frame
(`VenueShow.Frame`: `room` the RoomShow output, `row` the cue's room row):
- `bus.strobe` = `room.strobe > 0` (module RoomStrobe), switch `Families.Strobes`;
- `bus.wash` = `{ from = ROLE.Wash, to = RoomRoles.of(room.wash.role), mix = room.wash.mix }` (RoomWash), `Families.Wash`;
- `bus.led[LED.Wall|LED.Face]` per panel `(row - 1) * cols + col` from the led_wall/led_face column samples,
  `bus.led[LED.Glass]` by line Order, `bus.led[LED.Leak][1]` (RoomLed), switches `Families.LedWalls`, `Glass`, `Leak`;
- `bus.vip` by tile (RoomVip), `Families.Vip`.
Each field nil (ClubRig's own) with its switch off, with no room row (BASELINE, answer 19) or its family's has* flag
false, and under `RoomBus.calm`: the Normal level (reduce motion, Hold, Scan) or the staff Off lease, so the staff cues
keep winning (answer 14). RoomBus holds the four writers; RaveRigSession builds it beside RoomHaze, writes it each frame
under DRIVE.OWN and turns it off in `cones(false)`. The domain-to-bus-key map and the walls' rows/cols come from the
venue's Room module (`EclipseRoom.fixtures`, through RaveRigVenue's handle); a venue with no Room module gets no LED or
VIP writers. ClubRigInlay indexes tiles by position (`InlayTiles.index`, the Build's order), not child order.
ClubBlastsWire starts from the existing session. `Families.Haze = true`, `Blasts = true`.

Branches (worktrees `../k-bbq-roblox-<branch>`), all folded into **b6-20i** (merged to main): b6-20-kit (Kit),
b6-20-sw (RoomRoles, RoomStrobe, RoomWash), b6-20-led (RoomLed, RoomVip, EclipseRoom.fixtures), b6-20-wire (RoomBus and
the session wiring), b6-20-fix (InlayTiles, the wire's start), b6-reach (below). Every touched suite passed on its
branch. rave.sh hits run_suites' 1800 s suite limit on the loaded pool, so it runs pooled with no limit
(scratchpad `b6/pooled.py`).

## Brief 42 answer 140 (the stadium's beam reach and tilt, per venue)

Agreed with b1 2026-11-03: `Beams = { HeadRange, HeadTiltMax, LaserRange }` in the hanmadang `Kit.ShowVenues` entry
(studs, degrees from straight down with 90 level, studs; each optional, absent for eclipse). b6 owns the whole hanmadang
entry edit (answer 143) with placeholders equal to today's; b1 sends the three roof values. The reader: `VenueBeams`
(RaveRig, RaveRigVenue, RaveRigCones, RaveRigSession), ECLIPSE unchanged. ClubRig's own limits stay rig attributes;
the stadium rig has no ClubRig.

## Brief 42 answers 143-144 (the stadium's show live at delivery; "Build it, don't wait")

All in b5's seoul train (seoul-train-below), proven offline only; the TestPlace5 combined playtest is its Play run:
- The drop of a track with no detected drop: the track analysis gives a track that never breaks down one drop at its
  peak, the loudest bars of its loudest full run (`tools/rs/trackanalysis`, written into TrackData and HallTrackData);
  nothing at runtime adds a drop.
- b6-144-render efb42f4e (contains b6-143, -run, -crowd, -base, -room): the runner builds over the venue's own Plan
  (VenueRigs.plan); venue-neutral BASELINE (heads by manifest order, EclipseShow.floorZone, speedScale from the
  manifest builder); RoomSettings + SeoulRoom (a laser projector per plan row, Production.LaserBeams from b1); VenueGeometry
  (SeoulPlan's crowd shape to VenueRun's; Djs.Lane -3.75 = half the deck between stand ring 30.83 and stair heads
  23.33, Step 17.02 = one counter's arc on the lane ring) with hanmadang's Names; the renderer for a rig with no ClubRig
  (VenueRigSession, StadiumRig, StadiumHeads, LaserFan, FixturePose).
- b6-144-on 6dac2620 (BASELINE head levels, VenueHeadLevels) and 9304fe7a, THE SWITCH-ON as its own commit (hanmadang
  Show/Rave = ECLIPSE's tables, Room = SeoulRoom, Crowd/Djs Runners on).
- b6-seoul-main b031d2b2: main 1cc0c6ce merged into the train, club conflicts resolved (16 club suites green).

## Edits by g4 (the venue DJ, brief 61 items 140, 146 to 148, 181; cleared by the gameplay director and director-1, no show-data or hashed file touched)
- New `studio/club/DjHold.luau`: the pure hold machine (Free, Holding, Held, Resuming; `step`, `speaks`, `frozen`).
- New `studio/club/VenueHold.luau` (pure) and `VenueHoldWire.luau` (glue): while `Handed_<zone>`, `hold(true, source, {stand 2,
  room {2,3}, back 1.5})` on VenueStage's handle and ShowStands written through DalbitMix's MixShowStands; `hold(false)` at release.
- `VenueDjs.luau`: added `Runner.hold(on, spot?)`, `Runner.holding()`, the `HoldSpot` type, `REASON.NO_HOLD_SPOT`, `placeAt`,
  `samePoint`, and inside `connect` `arrivedIfStill`, `walkAlong`, `gather`, `hold`. Changed `walkTo(set, room)`, `passStage`
  (the player's stand while frozen), `onTrack` (a DjHold step; rotates only from Free or Resuming), `onDrop` (passes speak),
  the swaps clock (frozen while held), `idleRunner` (a no-op hold), `Adapters.play(body, move, speak)`.
- `VenueStage.luau` split behaviour-identical (997 to 144 lines) into VenueStageParts, VenueStageSetup, VenueStageCrowd,
  VenueStageDjs, VenueStageDjActs, VenueStageSwaps, VenueStageMix; `start` returns `Handle? {hold(on, source?, spot?)}`;
  the play adapter's line is gated on speak and `st.held`. `VenueStageMix.start` passes `p.speed`.
- `VenueDance.luau`: `Dance.onAir(source?)`, type `OnAirSource`; the music tick reads the source (no house fallback while
  held); `dropMove` timed on the deck's position; the `held`/`onAir()` getter (with speed) passed to both controllers.
- `ClubDance.luau`: `Options.onAir` (with speed); `placeEnv`'s `music()` reads it while held.
- `DanceCrowd.luau`: `Env.music` returns (key, seconds, speed?); `Crowd.music`; new `Crowd.tempoed`, `Crowd.cueGrid` (bpm x speed,
  seconds / speed; identical at speed nil or 1).
- `DjMix.luau`: `publishEnd(mix, start, seconds, speed?)` = start + seconds / speed. `ClubLifeMusic.Playing` gains `speed?`.
- `ClubLifeVenues.luau`: new `stage()` keeps VenueStage's handle; wires VenueHold.
- `client/RigStadium.luau`: types `Source` and `OnAir`; `start(deps, onAir?)`, `build(..., onAir?)`; `houseOf`, `sourceOf`;
  `Built.music` became `Built.source`; `readInput` reads the source and passes speed to the heads.
- `client/VenueHeadLevels.luau`: `write(..., event, speed?)`, new `songRate` (MaxRate / speed above 1); `followFlash` takes the
  rate; the emitter cap and the cones' grid scale with speed, so +12% tempo never exceeds MaxRate in wall time (FlashGuard untouched).
- `client/RaveRig.client.luau`: the stadium drive passes DalbitPlayer.MixOnAir's source (a scope per rig).
- `client/StadiumDjLights.luau`: reads ShowStands (stands 2 and 3 lit for a player on Set01), falling back to DjStand;
  new `StadiumDjStands.roleAmong`.
- Tests: djhold, venuehold, venuedjs, venuestage (loads the split parts), venuedance, dance, djmix, venue_head_levels,
  stadium_dj_stands; StadiumRenderSession's mock loader provides `../DalbitMix/MixShowStands`.

## Open items
- Stadium: no Event level (no client reader of its event flag); no published HanmadangLife cue maps (one warning per track on the DJs' beat); HeadRest.Tilt rounds to -1.571 (0.01 deg, left).
- Item 71's swaps aren't counted in FlashGuard's plan: at most 2.74 a second on the fastest track, on top of the plan's own count.
- Item 71: Club BASELINE (`fillClub`) isn't mirrored and has no frames outside its burst window. `keep` isn't exactly mirrored on BASELINE when 4 rays tie.
- Brief 41 answer 28: a compiled-show cache in VenueShow or VenueTrack. Not started.
