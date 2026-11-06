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
- **Held by** (handover 2026-11-06: see below). Earlier: the session's b2, for brief 44 (closed out, live), offline; worktree `../k-bbq-roblox-b2-44`, branch `b2-44`
  (it folds `b2-44-kit`, `b2-44-cone` and `b2-44-haze`). Peer b1 holds the Seoul generators (brief 43).

## Handover (2026-11-06, the session's b2 replaced at the user's ask)

Start here, then "Brief 46" below. Nothing of b2's is running or half-merged; every branch below is on main. Live main at
handover: 46219d97. The brief is `docs/prompts/46-stadium-lights-lasers.md` (items 1-36); `docs/DECISIONS.md`'s "Brief 46 (b2)"
block has the choices with the user's words.

**rave.sh on 8c9c99b8 (final client code): 97 passed, 0 failed.** The gate on 8c9c99b8 was still running at this write; its
log is the session scratchpad's `b2/final-gate.log` (ephemeral), and the pool commit under it passed ALL PASS before the crowd
fix joined it. Run it once if in doubt.

**Item 36: the stadium's LED strips don't animate. Not started in code; next job, top priority.** All from reading the code at
7f0397a4 by a helper, no Studio read. The user's words: "the stadium overhead LED strips don't seem to be animating at all";
"there aren't 3 building led strips, but rather the 3 towers have LED strips on them". So: overhead and tower strips.
- **Parts.** Overhead: 30 runs `house.rigging.led_strip.001-030` (`SeoulPlanProduction.luau:21177`), 247 samples; model `led` >
  one model per BindingKey > parts named `Strip` with attributes `ShowDomain` and `ShowSample`, one part per sample, Neon, built
  by `seoul_production_strips.py` `rows()`. Towers: 17 runs in `SeoulPlanTowers.luau:8048`: Needle `ribbon.001-004` (108
  samples), Gust `corner_line` x4, `diagonal_line` x4, `outline.001` (244), SkyGate `frame_edge` x2, `curve_line` x2 (103);
  built by `seoul_towers_lines.py` and `seoul_towers_crown.py`, TowerWhite Neon, run models Persistent by those docstrings. 455
  samples, 702 in all. README's "megaframe edges" is stale (`Frame = {}` in `SeoulPlanTowers.luau:5781`).
- **Cause.** Nothing writes them. The show computes their levels and drops them: `RoomShow.luau:546` fills arch for the 30 rig
  domains, but `StadiumRig.luau:326` takes only `VenueStep.lasers`' first return and `VenueRigSession.luau:400-403` renders heads
  and lasers only. Arch readers exist only on ECLIPSE's paths (RaveRigRoom, RaveRigLoop, RoomLed, RoomVip). StadiumRig's
  `fixtureOf` needs `FixtureFamily`, which strips lack; nothing reads `VenueNames.Tag.Fixture` or `Attr.Run`.
- **Planned fix (a helper's, not reviewed by anyone else).** A thin `StadiumStrips` writer next to `VenueRigSession.luau:403`,
  levels from the second return of `VenueStep.lasers` through `RoomLed.levelsOf`, indexed by ShowSample. Find runs by one
  `CollectionService` watch on `VenueNames.Tag.Fixture` filtered by `Attr.Venue`, taking parts as they stream (towers stand
  outside the rig). Add `VenueNames.Attr.Sample`. Reuse RaveRigLoop's level-to-Transparency and tint by lifting them into a small
  pure module, no copy; colour from VenueColours with one accent accessor. Write on step change only; hand back on release. Gate
  on `Families.Loop` or a Strips switch, your naming call. Transparency scale and steps as a Kit entry no Build reads (RaveRigLoop's
  comes from RigCache's Dim): Kit is a numerics input, so refresh fingerprints.
- **Rig strips need no plan or geometry change. Towers need a plan export:** `seoul_towers.py` has no `client()`, `SeoulShowPlan`
  has no Towers table and `SeoulRoom.domainsOf` reads only Production. Add `client()`, regenerate ShowPlan, concatenate both in
  SeoulRoom (test `seoul_room.luau:118`). SeoulRoom and SeoulShowPlan are numerics inputs, so regenerate with `--check`; whether
  Hanmadang's rooms are baked or compiled at `VenueTrack.luau:267` is unresolved (a guess: compiled). ArchFields ranks domains by
  radius with `TOWER_RADIUS = 1`, so new domains can shift the strips' counter-rotation. **Tell the director before a plan change;
  b1 has stopped and the director would wake it.**
- **Open question for the director:** do the user's "overhead strips" include the 24 LedBars? They have a `ClubStrobe` light, no
  domain, and nothing drives them (RoomStrobe isn't in VenueRigSession). The smallest option is driving them from
  `frame.room.strobe`.
- **Before coding:** have a studio-reader confirm in MOONLIGHT that `led` parts and one tower run's parts carry
  `ShowDomain`/`ShowSample`, that run models have the `ShowFixture` tag, and whether tower models are Persistent.
- **Add to the next Play:** strips and tower lines animate with the show.

**Confetti, CO2 jets, fog blast (report-only check, done from reading; the director still needs the answer).** None fire in the
stadium, from the show or from STAFF. `SeoulRoom` gives `emitters = {}` and `zones = {}` by design, so `RoomEvents` fires nothing;
`Families.Blasts = true` is inherited with no effect. `ClubBlastsWire` reads only ECLIPSE's session and music; `ClubBlasts` places
over ECLIPSE. STAFF's LIGHTS panel (`PanelLights`: BLACKOUT DROP, STROBE BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI) writes
attributes with no venue, and `ClubLightsRig` finds machines under `Dalbit.Building` only, so pressing them in the stadium fires
at ECLIPSE. The 8 stadium Haze cabinets have dark emitters nothing reads. Adding stadium blasts is a new feature (nozzles, a
venue-keyed wire, a STAFF venue target): a user question. Earlier console lines `RoomBlasts: Families.Blasts is on but no event
source is wired` and `ClubBlastsWire: no venue show session runs for ECLIPSE` read as startup or rig-streamed-out states, a guess;
a Play read of `VenueShows.of("eclipse")` standing in ECLIPSE settles it.

**Next-Play list (MOONLIGHT; ask the director first, it holds one thing at a time):** the floor pools' look and seams at `PatchT`
0.7 and `PatchHaloT` 0.88 (`FACE_AXIS` in StadiumCones if edge-on; the mock can't test wedge rotation; the user judges; fallbacks,
only if they say it doesn't read: a small uploaded radial image with their yes, or stacked discs); blue in quiet scenes (seen on
cones and patches in the last Play, scene not classified); ECLIPSE's door walks (no NoPath or stuck lines in the last Play, door
not tracked per dancer, and the cause wasn't proven); a natural DJ change's empty counter (about 1.1 s, 25 s after a seek, so not
fully natural); LED strips once fixed; a failed crowd walk now sets the body on its spot (no offline test, since `venuestage`'s
harness runs the crowd off).

**Branches and worktrees.** No open work: `b2-46`, `-colour`, `-cones`, `-lasers`, `-core`, `-eclipse`, `-pins`, `-dry`, `-ship`,
`-chars`, `-sprint`, `-djs`, `-swaps`, `-fix`, `-narrow`, `-pool`, `-spread`, `-blue`, `-exit`, `-crowd`, `-pool2`, `-handover`. Their
worktrees `../k-bbq-roblox-b2-46*` can all go. `b2-46` itself holds 3e26f3cf, superseded by what's on main (deletes and pins
landed with b1).

**Things a successor should know.** A helper's turn ending to wait is forced into a hand-back: expect "not finished" reports and
arm a background wait on the log. Shared log names in the scratchpad get overwritten between helpers (`suites.log`), so name each
run's log. Rojo: a delete is fine unless a folder vanishes (`docs/ops/rojo.md`). A `Kit` edit needs `generate_numerics.py`, then
`--check`, and today only fingerprints change for anything no show reads. TestPlace2's ground is older than MOONLIGHT's (a street
slab crosses the Stage spiral there only), so don't trust stair results there.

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
