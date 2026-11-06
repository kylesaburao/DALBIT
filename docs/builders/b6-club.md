# b6-club: the ECLIPSE club's show

## Movement data maintenance: both venues

For ECLIPSE or Hanmadang stage/rig changes, fixture geometry/limits, movement
settings, compiler changes or repertoire updates, follow the
[saved movement-data update procedure](../detail-notes/45-precomputed-shows/README.md#stage-and-fixture-changes-required-update-procedure).
Coordinate with the geometry owner before regeneration and deliver the matching
plans and numerics in the same candidate. This shared procedure applies to both venues.

b6's durable state for the club-show area (`docs/builders/README.md`). Started 2026-11-03 by the director, offline
(no test place). Earlier state: `docs/builders/b1.md` (club show integration, ClubRig, the venue runner) and
`docs/builders/b2.md` (the show core, scenes); `docs/builders/b6.md` is another area's.

- **Area:** `studio/club` (ServerScriptService.DalbitClub + ReplicatedStorage.DalbitClub), the show core
  `studio/club/client/Show/`, ClubRig (`studio/build/Build/ClubRig.client.luau`, a Build file: build turn only) and its
  `ClubRig*` modules, the venue session (RaveRigSession, RaveBuses, VenueStep) and `Kit.ClubLife.Show` (runtime-only:
  merges with its scripts).
- **Peers:** the director `main`; brief 42's b1 `af640a058bb8a04fc` (stadium shell and production; owns the hanmadang
  `Kit.ShowVenues` entry), b2-b5 (Seoul areas, no shared files).
- **Held by** (2026-11-04): the session's b2, for brief 44 (closed out, live), offline; worktree `../k-bbq-roblox-b2-44`, branch `b2-44`
  (it folds `b2-44-kit`, `b2-44-cone` and `b2-44-haze`). Peer b1 holds the Seoul generators (brief 43).

## Brief 46 (the stadium's lights, colours and lasers; items 3-13)

**State:** live on main 0d6809df and in MOONLIGHT through Rojo (the rig's 72 heads and 72 lasers came with b1's delivery): one laser
system (LaserSystem, BeamCast, LaserAims, LaserFan, BeamLimit, StadiumLaserStops; ClubRigLasers a thin forward), colours by
VenueColours, cones to the floor, beam rays ignoring players and the crowd folders, DryZone on the real plan, stadium DJs
animated (VenueStage), run speed 1.4, 4 DJs on stage from a cast of 7 with stairs-only swaps (DjRoster, DjSwapRoute, DjSwaps;
the stage lift is being removed, brief 46 item 27). Swap walks are anchored bodies on the plan's route (DjSwapWalk); Play on e17341cc passed; its one solid hit was a street slab only TestPlace2's older ground has (MOONLIGHT's leaves a gap round the spiral).
Checks: rave.sh 97/0 on the laser move; Play PASS on e05fdbbf (lasers, cones, colours, ECLIPSE, rain) and b88d36ca (DJ acts,
drops, sprint). Not seen in Play: rays ignoring a character; blue on the stadium (only through a wash's ambient role).
Narrow cones live (18024ab7). The aim spread (footprints, HeadRange 220) is on b2-46-spread 9f1a4e86, folded by b1 for its one regeneration.
Item 34 live (a8050af5): one soft Beam-fan pool on upward faces, head SpotLights off with cones; item 35 live (2f78aee6): true blue at the ambient floor, both venues; ECLIPSE doors live (6060a635): ClubLifeDoors and DoorHold hold the flush door for leavers, arrivals and B2B trips, quieter level and cue warnings. rave.sh 97/0 on 2f78aee6. To see in the next Play: the pool's seams and wedge rotation (FACE_AXIS), blue, the door walks with no NoPath, a character under a cone, a laser's own-pylon stop.
Open: a restarted server restarts the DJ roster at play 1 (no persistence, not asked for); ECLIPSE's laser rays exclude players only (as asked); worktrees ../k-bbq-roblox-b2-46{,-colour,-cones,
-lasers,-core,-eclipse,-pins,-dry,-ship,-sprint,-djs,-swaps} can go.

## Brief 44 (the stadium's lasers, overhead lamps and haze; answers 1-10)

Spec: `docs/prompts/44-stadium-beams.md`. All client-side on the stadium's VenueRigSession path; ECLIPSE unchanged.
- Values: `Kit.ShowVenues.hanmadang.Beams` (HeadAngle 35, ConeBeams 6, ConeReach, ConeRefresh, ConeStep, ConeT, the
  Patch* values, LaserWidth 5, LaserBrightness 10000, LaserEmission 1), checked by VenueBeams (`hasCones`), and
  `hanmadang.Haze` (36 cells: Cells x Bands; thin and thick densities and transparencies; Fade). No Build or context
  constructor reads them, so they merge with the scripts.
- Cones (StadiumCones, pure ConeShape): a client carrier per head outside the rig (StadiumRigNames.ConesFolder), moved in
  the rig's one BulkMoveTo (StadiumHeads `carry`), 6 FaceCamera-off ribbons, each ribbon's length from one raycast along the built
  core beam's axis (excluding the rig and the cones folder), brief 46's section below; Neon core and halo patches (SpecialMesh
  Sphere ellipses) at the hit; the built core/glow strips stay dark; SpotLight Angle 35. The ribbon facing is one
  constant `FACE_AXIS` (Y) in StadiumCones: if the user sees edge-on ribbons, change it.
- Lasers: LaserFan.Values.emission; widths x LaserWidth, Brightness LaserBrightness.
- Haze: StadiumHaze (+ pure StadiumHazePlan) over SeoulShowPlan's floor annulus, written each frame with the session
  frame's energy (nil with no music: thin). VenuePlans.find is the shared plan-module loader (RaveRig and the session).
- Ring heads are data-driven; seoul_manifest pins the count (brief 46: 72).
- Checks: Play in TestPlace2 on 0b853837 (playtest, numbers only) passed every item; ConeReach's no-hit branch is only
  covered offline.
- **Live:** on main dd53a924 (2026-11-04), in MOONLIGHT through Rojo (no rebuild). rave.sh 96/0 on 72a4602f; the gate
  ALL PASS after a clean --rebaseline (35 new files at 0, b1's brief-43 files included); the full suite's only failures
  are b1's 10 Seoul context suites.
- Open: the user's look at the cones (FACE_AXIS if edge-on); laser Brightness follows the frame's brightness share
  (10000 at full, lower on dimmer frames); worktrees ../k-bbq-roblox-b2-44, -kit, -cone, -haze can go.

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
- b6-143-drop e7c6b4be: a track with no detected drop takes its loudest section as the drop (Show/DropFallback in
  TrackData's add); only the 4 named stadium tracks change (2 of them drop from beat 0 for most of the song).
- b6-144-render efb42f4e (contains b6-143, -run, -crowd, -base, -room): the runner builds over the venue's own Plan
  (VenueRigs.plan); venue-neutral BASELINE (heads by manifest order, EclipseShow.floorZone, speedScale from the
  manifest builder); RoomSettings + SeoulRoom (a laser projector per plan row, Production.LaserBeams from b1); VenueGeometry
  (SeoulPlan's crowd shape to VenueRun's; Djs.Lane -3.75 = half the deck between stand ring 30.83 and stair heads
  23.33, Step 17.02 = one counter's arc on the lane ring) with hanmadang's Names; the renderer for a rig with no ClubRig
  (VenueRigSession, StadiumRig, StadiumHeads, LaserFan, FixturePose).
- b6-144-on 6dac2620 (BASELINE head levels, VenueHeadLevels) and 9304fe7a, THE SWITCH-ON as its own commit (hanmadang
  Show/Rave = ECLIPSE's tables, Room = SeoulRoom, Crowd/Djs Runners on).
- b6-seoul-main b031d2b2: main 1cc0c6ce merged into the train, club conflicts resolved (16 club suites green).

## Open items
- Stadium: a laser's aim is its built fan by the ray's x (ray y unread, Beams.LaserRange unread on the VenueRigSession
  path; the beams cast and stop, brief 46). No laser lens colours (brief 46: out of scope). No Event level (no client reader of its event flag); no published HanmadangLife cue maps (one warning per track on the
  DJs' beat); HeadRest.Tilt rounds to -1.571 (b5's plan core normalise; 0.01 deg, left).
- rave.sh on main is still the one-file suite (1,675.9 s CPU). Branch club-test-perf 4f0937be (pushed, not merged)
  splits it into five suites that run_suites runs side by side, on -O2 --codegen. The 96 tests and their bodies are
  unchanged, the shared modules are RaveSuite, RaveRoblox and RaveMock, and `rave.sh [<part>...]` runs the whole set.
  All five parts pass: pure 53/53 at 0.7 s, bus 21/21 at 123 s, room 16/16 at 224 s, hook 5/5 at 225 s and split at
  275 s, about 846 s CPU in all, with wall time set by the split at about 400 s. Report:
  scratchpad/perf/rave/report.md, ephemeral. Next: merge club-test-perf to main.
- Brief 41 answer 28: add a compiled-show cache in VenueShow or VenueTrack, so each track's head show compiles once per
  process instead of once per world. That's 63% of the CPU, 669 s. Add a cached-equals-fresh unit test and keep no
  state shared between worlds. Not started: its implementer was stopped at close-up before it changed anything. The
  local branch b6-cache (155099b6) is only main merged into club-test-perf and wasn't pushed.
