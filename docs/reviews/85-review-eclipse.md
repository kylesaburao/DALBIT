# Brief 85 review: the ECLIPSE path (2026-11-25)

Reviewer: Fable, read-only. Code: `lasers-85` at 4ff37e394 (worktree `k-bbq-roblox-lasers/85`), diffed against
`origin/main`. The Play ran `lasers-85-play` at 0eb986b00; `git diff --stat 4ff37e394 0eb986b00 -- studio/` shows only
`studio/build/Kit.luau` (4 lines, the two flags), so every line cited here is the code the Play ran. Scope: the coordination layer's output in ECLIPSE, how ClubRig (the Building template and
`studio/club/client`) and the laser engine consume it, and who wins against moments, staff cues, REDUCE MOTION and
streaming. Paths below are under `studio/` in that worktree unless they start with `docs/`.

## Verdict

Not ready to ship in ECLIPSE. Two High findings, six Medium, four Low.

The four ECLIPSE Play failures come from three different places:

| Play failure | Cause | Certainty |
|---|---|---|
| `eclipse_reduce_motion` NOT RUN ("no pattern showed") | The engine: under REDUCE MOTION the ECLIPSE session never reaches the code that applies the layer (finding 1) | Mechanism proven; Play attribution consistent (see finding 9) |
| `eclipse_landing` ("0 pools and 12 lights for 0 heads") | The recipe: it counts the stadium's pools while judging ECLIPSE (finding 3) | Proven from code and the message |
| `eclipse_riser_burst.black_beat` (12 lit, 0 just before) | The heads follow the layer one to two frames late and the recipe allows no margin (finding 2) | Consistent, not proven |
| `eclipse_kick_wave.aims_still` (1 beam end moved) | The recipe measures beam ends, which the engine shortens when an NPC or a head crosses a still beam (finding 4) | Consistent, not proven |

The director's lead that the settings hook "did not take" is not supported by the code (finding 1, last paragraph).

## The hand-off as built, per renderer

The layer resolves one frame per venue inside the lasers' step (`club/client/CoordVenue.luau:303-325`). Every other
renderer reads that stored frame.

| Renderer | The layer writes | The renderer reads | Lag | Who wins over the layer | Gap |
|---|---|---|---|---|---|
| Lasers | `LaserEngine.Coord`: level, colour, fire, look per laser (`CoordVenue.luau:328-340`) | `LaserFrame.evaluateCoord` (`club/client/Show/Laser/LaserFrame.luau:627-660`) | 0 frames | Staff laser force (`:666`), staff Off and Hold (`club/client/RigClub.luau:800-806`), REDUCE MOTION (`:638`) | Reduced looks never drawn (finding 5) |
| Heads | Intents with look aims, then level and colour role on the bus (`CoordVenue.luau:342-402`) | `ClubRigHeads` through `bus.heads`, `bus.aim`, `bus.headRole` | 1 to 2 frames | Head flashes (finding 6), moments after the lead stage, staff Off and Strobe, REDUCE MOTION (not applied at all) | Late; aims low-passed (finding 7) |
| Strobes | `bus.lamps` Strobes layer (`RigClub.luau:481-490`) | `ClubRigLook.patternStrobe` (`club/client/ClubRigLook.luau:89-110`) | 0 to 1 frame | Staff Strobe and Off, REDUCE MOTION (not applied) | None found beyond finding 1 |
| Pars (wash) | `bus.lamps` Wash layer | `ClubRigPars.pars` (`club/client/ClubRigPars.luau:31-48`) | 0 to 1 frame | Staff Off, REDUCE MOTION (not applied) | None found beyond finding 1 |
| LED wall, halo, corona, DJ light | `bus.lamps` Led layer | `ClubRigLed.walls`, `RigClub` `loopOf` and `djLampOf` (`RigClub.luau:287-296`, `:498-509`) | 0 to 1 frame; DJ light 1 | Staff Off, REDUCE MOTION (not applied) | LedFace, glass and leak stay on their own paths (by the director's ruling for LedFace) |
| Landing light | `bus.lamps.landing`, a base brightness only | `build/Build/ClubRig.client.luau:186-197` feeds `LandingRig` from the head lights | Follows the heads | Follows the heads | Never judged by the Play (finding 3) |

Two rules are written in headers only and nowhere as a contract:

- A layer with no plan in a stage is inactive and its renderer runs its own show (`club/client/Show/Coord/CoordResolve.luau:5-6`).
- A path that runs before the lasers' step reads the frame before (`CoordVenue.luau:15`).

## Findings

### High

**1. Under REDUCE MOTION the layer reaches only ECLIPSE's lasers.**

- `club/client/RaveLevel.luau:67`: `if calm or (cue ~= nil and cue ~= N.MUSIC and not leased) then return N.NORMAL`.
  Normal gives no scope (`:78`), so `RigClub.readInput` returns nil and the session takes its rest path.
- The rest path runs only `engineIdle` (`RigClub.luau:810-820`). `lampsStep()`, the one caller of
  `CoordVenueLamps.fill` and `CoordVenue.mark`, sits in `step` (`RigClub.luau:839`), which the rest path never reaches.
- `club/client/ClubRigHook.luau:89-95` sets `s.lamps` only while `s.cones` is set, and the cones are off at Normal. Its
  header's "reduce motion included" describes a path that can't run.
- Result: with REDUCE MOTION on, heads, strobes, pars, LED and the landing base run ClubRig's own calm show. The rig
  gets no `CoordPattern` attribute, which is exactly the recipe's "no pattern showed"
  (`services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules.luau:444-447`).
- The same holds under a staff cue that is not a lease: under Scan the lasers keep the pattern and nothing else does;
  under Hold the engine writes no laser (`RigClub.luau:806`, `engineHold`), so the beams freeze where they stand.
- Spec: every pattern has a REDUCE MOTION form for every layer (for example `Riser.luau:258-271`); in ECLIPSE those
  forms are produced and dropped.
- The settings hook: "no pattern showed" is only reachable after `settingTo(player, setting, true)` returned nil,
  which needs the client to read the setting as true (`PlayKitRecipesCoord.luau:468-483`, `:505-524`). "False before
  and after" is what the recipe's own put-back produces. The hook code (`player/client/Settings.client.luau:394-404`)
  is sound on reading.
- Open datum: finding 9 says a pattern name can stay on the rig after the session rests, yet the Play read none. So
  the attribute was already unset when REDUCE MOTION went on (the session restarted on arrival, or its last stepped
  frame had no pattern). I couldn't tell which from the code alone; the mechanism above doesn't depend on it.
- Direction: decide who owns ECLIPSE's calm show while a pattern plays, then apply the layer on that path too.

**2. The heads follow the layer one to two frames behind the lasers.**

- `club/client/RigSession.luau:146-148`: `drive.heads(input)` runs before `drive.step(frame, input, dt)`. The frame is
  resolved inside `step`, so `CoordVenue.busHeads` (`RaveRigCones.luau:222`) reads last frame's layer.
- ClubRig is a second script on its own `RenderStepped` connection (`ClubRig.client.luau:234`), which can add a frame.
- Lasers are on time, lamps are 0 to 1 frame late, heads 1 to 2. A full-room hit or blackout lands across three frames.
- The black-beat check has no margin: `Rules.blackBeat(got, dropS - case.beatS, dropS)`
  (`PlayKitRecipesCoord.luau:411`). Twelve heads lit on the first sample of the window, then dark, gives "12 lit, 0
  just before".
- Why heads and not lasers: ECLIPSE's lasers use the same engine path as the stadium, whose black beat passed.
- Not proven: the closeout gives only the total. The per-family counts of that sample would settle it.
- Direction: resolve the frame once, before any renderer reads it, and give the check a settle margin.

### Medium

**3. The ECLIPSE landing check judged the stadium's pools.**

- `PlayKitRecipeCoordClient.luau:421`: `pools = #poolsNow()`, and `poolsNow` (`:227-240`) reads the stadium's cones
  folder whatever venue is under test.
- `:364`: `cones = if fx.ecl then 0 else heads`.
- `PlayKitRecipeCoordRules.luau:462`: `local drawn = census.pools > 0`. With the stadium loaded this is true for
  ECLIPSE, so `:474` tests `pools + lights > 0` and fails on any light.
- The failure text exists only in that branch, so this is what happened. Twelve landing lights were on; the ECLIPSE
  rule (`owned == lights`) was never evaluated, so the ECLIPSE landing light is unjudged, not failed.
- Direction: take the census per venue. (Recipe scope: one line for the tests reviewer.)

**4. `aims_still` measures beam ends, and ECLIPSE's engine moves the end of a still beam.**

- The figures are still: `LaserCoordFigures.luau:11`, "they read no beat, turn or hold step".
- `club/client/LaserFan.luau:44-46` and `:236-237`: a lit beam re-casts every `values.refresh` seconds and "its end
  moves when the aim changed or the length moved by values.step". ECLIPSE has a refresh (`build/Kit.luau:9907`).
- `club/client/EclipseLaserStops.luau:4-8`: NPCs, the halo's heads, floods and cables stop a beam.
- The recipe compares `Attachment1.WorldPosition` exactly (`PlayKitRecipeCoordClient.luau:300-306`). One dancer or one
  head crossing a beam moves one end.
- Not proven without the beam's id and positions. The spec never modelled occlusion.
- Direction: measure the aim, or accept end changes along the same line.

**5. The lasers' REDUCE MOTION figures are never drawn.**

- `LaserFrame.luau:638`: `if ctx.reduceMotion or not drawLooks(engine, coord, step, beat) then drawAll(...)`, and
  `drawAll` under reduce motion draws the engine's own still ceiling (`:494-496`).
- The patterns' reduced looks (`KickWave.luau:188-189` KickFanThin and KickCrossThin, `Riser.luau:261-262` the
  half-closed iris) are resolved and discarded. Only their level and colour apply.
- The spec draws these forms (`docs/detail-notes/85-coordinated-firing/riser/README.md:101`). I found no ruling in
  brief items 1 to 26 that accepts the difference. It applies at both venues.
- Direction: a user decision, draw the reduced figures or record the still ceiling as accepted.

**6. Head flashes override the layer's head level and colour.**

- `club/client/ClubRigHeads.luau:183` and `:192`: `if cones ~= nil and not strobing and busLevel ~= nil then on = busLevel`.
  A strobing head ignores the bus level and flashes white.
- `strobing` comes from `bus.headDown`, which `RaveRigCones.luau:345` writes from the heads' own cue list after the
  layer's values, or from ClubRig's own drop detection when the track has no list (`ClubRigLook.luau:138-147`).
- Scenario: for `DROP_TIME = 2` s after a drop starts (`build/Kit.luau:2929`; a beat is 0.45 s on the test track),
  all heads strobe white, whatever BURST's stages after the one-beat hit ask for (0.5, first colour). Item 24 gives the pattern the heads through the hit only by intent; nothing
  gates the flash.
- This is a second drop clock beside the layer's (brief item 1: "one drop downbeat"). If the two disagree by a beat it
  also lights the black beat.
- Direction: the layer's contract says whether legacy flashes run while the Heads layer is active.

**7. On a BASELINE scene, pattern head moves are low-passed in ClubRig, so lit sweeps don't land on the bar line.**

- `club/client/RaveShow.luau:366-367`: on a BASELINE scene `accel` is nil.
- `ClubRigHeads.luau:146`: with no accel, `e.phi = wrap(e.phi + math.clamp(wrap(phi - e.phi) * ease, -vp, vp))`, with
  `ease = 1 - exp(-dt / headEase)` and `HEAD_EASE = 0.25` s (`build/Kit.luau:2921`).
- `CoordVenueHeads` already shapes each move as a quintic that lands on the line. ClubRig then trails it by a 0.25 s
  time constant: about 95 percent at 0.75 s, nearly two beats at 151 bpm.
- Spec: "a lit sweep timed in beats that lands on the bar line" (`docs/detail-notes/85-coordinated-firing/INDEX.md:51`).
  `CoordVenueHeads.luau:9-10` claims the owner slews at the caps the planner timed; ClubRig doesn't on this path.
- On any other scene ClubRig slews with the bus's accel (`ClubRigHeads.luau:148-153`); I didn't trace that path.
- ClubRig also clamps tilt and picks its own pan branch (`ClubRigHeads.luau:128-134`) with no warning.
- Direction: one owner for head motion while the layer aims; the other passes the pose through.

**8. No offline test drives ClubRig's renderers with the layer on.**

- The suites that load `ClubRigHeads`, `ClubRigLook`, `ClubRigPars`, `ClubRigLed`, `RaveRigCones` or `RigClub` are the
  older rave suites. The branch's changes to them only add the new modules to the mock, and say so: "no pattern plays
  here" (`club/tests/RaveMock.luau`), "CoordVenueLamps ... is never reached here" (`club/tests/pitframe.luau`).
  `coord_skeleton.luau:97` asserts the flag ships off.
- Findings 1, 2, 6 and 7 are all visible in a per-frame trace of the bus and ClubRig state with the flag on.
- Direction: see "Structural".

### Low

**9. The rig's pattern attributes go stale.** `CoordVenue.mark` runs only in `step` (`RigClub.luau:489`) and `release`
(`:465-477`) doesn't clear them. Turning REDUCE MOTION on mid-pattern leaves the last pattern's name on the rig, and a
recipe would read it as playing. Direction: clear on release.

**10. The Build template and the live modules can skew.** `ClubRig.client.luau:143` sets `s.lampAccents` and creates
the landing light; it changes only on a Building rebuild, while the `ClubRig*` modules arrive by Rojo. An older template
with the flags on shows every pattern colour as white (`ClubRigState.luau:268-269` defaults) and no landing light.
Direction: the MOONLIGHT turn's expected diff names the rebuild as required with the flags.

**11. Conditional requires repeat in three modules.** `RaveRigCones.luau:69`, `RaveRigVenue.luau:66-67` and
`RigClub.luau:143` each test `Kit.ShowCoord.Pattern.Enabled` and repeat `CoordVenue ~= nil and coord ~= nil` at every
use. Direction: one accessor that returns the handle or nil.

**12. `overMoment` is true whenever no moment is on** (`CoordVenueHeads.luau:282-284`). It is harmless today because
its one caller asks only inside a moment (`RaveRigCones.luau:199-202`), and wrong for any other caller. Direction:
name it for what it answers.

## The three ClubRig.client commits and streaming

- 9948cd1c2: each venue's landing lights get their own Folder and the recipe reads its venue's. Sound for the lights;
  it left the pools census global, which is finding 3.
- a1f401216: a leftover venue Folder is destroyed at start, and ECLIPSE lands a fixed pool radius from Kit
  (`ClubRig.client.luau:192`, `Kit.ShowCoord.Landing.EclipseRadius`). Reads as intended.
- f6d02d3a4: ClubRig stops once when destroyed or parented out of the game (`ClubRig.client.luau:265-285`):
  connections off, landing lights destroyed, each head's own light switched back on. Reads as intended; `stopped`
  guards the double call.
- Streaming on the session side: `RaveRig.client.luau:293-299` refuses a tagged rig outside Workspace (the stored
  copy fault from an earlier Play). The layer's sites come from the engine rig's emitters and the manifest, not from
  instances (`CoordVenue.luau:206-227`), so they don't depend on what has streamed in.
- ClubRig numbers its strobes and pars from the models present when it finds its fixtures
  (`ClubRigFixtures.luau:237-241`, `:346-350`); I didn't trace what happens to one that streams in later.

## Spec items in ECLIPSE

- Item 1 (one clock, one drop): not met for the heads' flashes (finding 6).
- Item 4 (REDUCE MOTION applies to every layer): not met (findings 1 and 5).
- Item 5 (moves land lit on the line): not met in ECLIPSE (finding 7).
- Item 6 (landing light): the ECLIPSE feed and lifecycle read as specified (`ClubRigHeads.luau:298-331`,
  `LandingRig`); I didn't check `LandingLights`' geometry, and the Play never judged it (finding 3).
- Item 24 (the pattern owns the heads through the black beat and the hit): the moment hand-over is implemented
  (`RaveRigCones.luau:197-204`); the flashes are not covered (finding 6).
- INDEX.md:51, "the heads' BASELINE scan and the hash-picked cone looks are not used": the session still computes
  BASELINE and the layer overwrites its intents (`CoordVenue.luau:342-379`). The result is the same while the Heads
  layer is active; an inactive layer falls back to BASELINE.

## Structural

1. **Resolve once, then render.** The frame is a side effect of the lasers' step. Make the resolve its own first step
   of the venue frame, with no renderer inside it. That removes the heads' lag, the stale frame under staff Off, and
   the dependence on the session's level for REDUCE MOTION.
2. **One written contract per renderer and venue.** The table above, as a typed record: what the layer writes, who
   reads it, and a fixed priority order (staff Off, staff force and Strobe, REDUCE MOTION, moments, the layer, the
   renderer's own show). State what an inactive layer means; today it silently means "the old show".
3. **One owner in ECLIPSE.** While a pattern plays, ClubRig should be a pure renderer of levels, colours and poses.
   Its own flashes, drop detection and easing are a second show running underneath.
4. **An offline flags-on harness over the real modules.** Drive `RigClub`, `RaveRigCones` and the `ClubRig*` modules
   over the suite's Roblox mock for one track and assert the spec's observables per frame: black beat dark for every
   family, the hit white, REDUCE MOTION forms, staff Off dark.
5. **Calibrate the recipes first.** Run each check against that harness's known-good and known-bad traces before a
   Play. Give time-window checks a settle margin and have a failing check print per-family counts and fixture ids.

## What I verified myself

- Read the diff for every ECLIPSE file named above, `CoordVenue`, `CoordVenueHeads`, `CoordResolve`'s contract, the
  RISER, BURST and KICK WAVE data, the laser engine's coord path, and the recipe's rules and client.
- Ran `tools/rs/bin/run_suites --cache --only` for coord_resolve, coord_venue_heads, coord_lamps, coord_pattern_riser,
  laser_engine, eclipse_lasers and coord_landing in the worktree: 11 suites, 11 passed, 0 failed.
- `git diff --stat 4ff37e394 0eb986b00 -- studio/`: one file, `studio/build/Kit.luau`, 2 insertions and 2 deletions.

## What I couldn't check

- Which fixtures were the 12 lit in the black beat and which beam end moved in KICK WAVE: the closeout has totals only.
- ClubRig's drop flash time against BURST's stage lengths, and whether the head cue list's drop and the song grid's
  drop agree for the test track.
- Why the rig carried no pattern attribute when the REDUCE MOTION case began (finding 1's open datum).
- Strobes or pars that stream in after ClubRig finds its fixtures.
- Nothing in Studio or Play, by the brief.
