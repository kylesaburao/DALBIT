# Coordination layer: the renderer contract (brief 85 round 2)

How the pattern slot's frame reaches every fixture family at ECLIPSE and HANMADANG. It records the round-2 design
(builder lasers, plan step 3). It sits beside the spec (`INDEX.md` and each pattern's README), which says what the rig
shows. Paths are under `studio/club/client/` unless stated otherwise. Line numbers refer to `lasers-85-r2` at f36832c41.

## (a) One resolved frame, resolved once in the session step

**The frame.** The frame is the one `CoordResolve.Frame` that a venue's `CoordVenue.Handle` holds as `h.frame`. A
`CoordVenueHeads.State` stepped on it goes with it. Nothing else is resolved, and no renderer reads another renderer's
copy. The frame holds the following:

- **Whole frame:** `pattern`, `stage`, `lead`, `variant` and `held`, plus `landing.base`.
- **Lasers:** a `LayerOut` with, per laser, `level`, `colour`, `fire`, `fireBeat` and `value`. It also holds `looks[1..lookCount]`
  and `lookOf[i]`, which names the look of the plan whose level shows on laser `i` (0 for none). The look the laser draws
  comes from figure membership (b).
- **Heads:** per head, `level` and `colour`. Per layer, `headLook`, `headNext`, `headLandBeat` and `headWindow`.
  `CoordVenueHeads` turns these into each head's planned pose and its dark flag.
- **Strobes and LedBars:** `level`, `fire` and `fireBeat`.
- **Wash and Led:** `level`, `colour` and `accentShare`.
- **Landing:** one member, whose level times `Kit.ShowCoord.Landing.BrightnessMax` gives the brightness. With the layer
  inactive, the brightness is `landing.base`.
- **Inactive layers:** a layer with `active == false` is not the slot's this frame, and that family's renderer runs its own
  show. A nil frame (no pattern) means every family runs its own show.

**Where it's resolved (accepted by lasers; impl-rig implements):**

1. **`CoordVenue` splits in two.**
   - `CoordVenue.resolve(h, key, engine, map, beat, calm)` is today's `CoordVenue.lasers` lines 311-326. It clears the
     frame, binds, runs `SongGrid.at` and `CoordResolve.frame`, and steps `CoordVenueHeads`.
   - `CoordVenue.lasers(h) -> Coord?` only reads: it copies the Lasers layer into `h.coord` (today's 327-339).
2. **`StadiumLasers.locate(s, key, pos) -> (engine, map, beat)?`** is today's `StadiumLasers.step` lines 172-188 and is
   cached on `s`. After it, `step` uses the cached triple and calls the coord callback with no resolve.
3. **`RigSession.Drive` gains `resolve: (dt) -> ()`.** `RigSession` calls it once a frame, right after `drive.input` and
   before the nil check, so the rest path gets a fresh frame too. The order is: sight, input, resolve, then `rest`
   (input nil) or `heads`, `step`, `render`.
   - The drive resolves from its own music read. ECLIPSE uses the `engineMusic` and `engineTrack` that `readInput` sets
     before its mode check (`RigClub.luau:752-757`). The stadium uses its track and position.
   - `calm` is the player's REDUCE MOTION.
   - With no music, no key or no beat, the drive resolves nil, so the frame is cleared and is never stale.
4. **Every reader reads `h.frame`:** `CoordVenue.heads`, `headsFrame`, `busHeads`, `CoordVenueLamps.fill` and
   `stadiumFrame`, `landing`, `mark`, and `lasers`. A staff Off or Hold still darkens or holds the lasers in the engine
   step, but it no longer skips the resolve.
5. **REDUCE MOTION at ECLIPSE.** Under REDUCE MOTION, `readInput` returns nil. If `h.frame` isn't nil, `rest` then runs
   `lampsStep` (lamps and `mark`) after `engineIdle`. `release` calls `mark` with no frame, which clears the rig's
   attributes.
6. **Render order.** ClubRig's frame runs after the session's frame in the same render step. ClubRig.client binds with
   `BindToRenderStep` at a named priority after the session's (the priority value comes from a constant table or Kit,
   never a literal), or the session moves to a named earlier priority. Until then, ClubRig reads the bus the session
   wrote one frame earlier.

## (b) Per renderer

There is one priority order for every family, highest first:

1. Staff Off.
2. Staff force or Strobe cue.
3. REDUCE MOTION (no fire, no white, fades of 4 beats or more).
4. A special moment.
5. The slot.
6. The renderer's own show.

The slot outranks a moment through RISER's black beat and BURST's hit stage only (item 24). Gates stay in every case:
the flash gate (20 a second), the beam caps (24 and 40), and clearance.

| Renderer | Reads from the frame | Owns | Order in the frame | REDUCE MOTION | Pattern vs outside |
|---|---|---|---|---|---|
| Lasers (`StadiumLasers.step`, `LaserFrame.evaluateCoord`, `EngineLaserPass`, `LaserFan`) | Lasers layer through `CoordVenue.lasers(h)` | Beam aims, ends and casts; the gate check of `fireTime` | Engine step, after resolve | Draws the frame's (reduced) looks. Only fires are suppressed. The engine's still ceiling is drawn only when no look draws | **Membership (draw side):** a laser with a plan on it (`lookOf[i]` above 0) draws the look `lookOf` names when that look's figure holds it, else the first look whose figure holds it (`LaserFrame`'s `lookFor`; a figure holds a laser when it lights one of the laser's beams the plan's `beams` names, `LaserDraw.inFigure` over `LaserCoordFigures.lights`). The rig's `members[shape]` is every live laser for a figure, so it filters nothing. Two plans of one figure lit at once on one laser are that figure lit with the union of their beams, at the higher level and its colour (`CoordResolve` names a union look in `lookOf`; BURST's halves A and B on beats 1 and 3). Two figures that play at once on one laser are a data error, and so are two plans of one figure with different beams that can be lit at once at different levels or colours (the union shows one): `LaserCoordOverlap.find` over the venue's patterns and laser layout, warned once each at bind. A beam a figure with fixed targets draws carries `BeamOut.ride` (`LaserCoordFigures.Still`: every figure but `EclipseIris`, `CanopySheet` and `StadiumIris`). **Ring ride (item 28, Q5 ruling B):** in still-aim patterns only, a ring laser holds its aim in its ring's frame: its direction is the engine's, fixed in the ring's frame (its target drops with its ring). Outside still-aim patterns, today's re-aim stays (item 11) |
| Heads, ECLIPSE (`RaveRigCones` to `ClubRigHeads`) | Heads layer through `headsFrame` and `busHeads`, plus the bus flag `cones.slotHeads` | Head poses, lens light and the landing feed | `drive.heads`, after resolve. ClubRig after the session (clause 6) | Levels and colours as the reduced stage gives them; no flash | **While `slotHeads`:** the pose passes through exactly as planned, with no ease (the caps are a guard that warns, not a filter); no ClubRig drop flash and no `headDown` flash; the level is the bus level. Outside: today's show |
| Heads, stadium (`StadiumRig.heads`) | `CoordVenue.heads` intents and roles | Poses, cones and landing spots | Render, after resolve | As ECLIPSE | **While the slot holds the heads:** no `StadiumHeadCap` step or boost and no flash boost; every head is lit as drawn (item 27). Outside: `HeadLitShare` applies. The cap resets when the slot hands the heads back |
| Strobes (`ClubRigLook.patternStrobe`, `StadiumStrobes.writeLamps`) | Strobes layer, else LedBars at the stadium | The flash limiter | Render | Dark | Slot fires replace the room's |
| Pars and washes (`ClubRigPars.pars`, `StadiumFixtures.write`) | Wash layer | Light and lens | Render | Levels only | As today |
| LED, halo and DJ light (`ClubRigLed`, `RigClub` `loopOf` and `djLampOf`, `StadiumStrips`) | Led and LedBars layers | Panels | Render | Levels only | Hits and ring patterns are cleared only on walls the layer holds (finding 10, not a RED fault here) |
| Landing (`LandingRig`, `LandingLights`) | `CoordVenue.landing(h)` | One pooled shadowed SpotLight (Angle at least `Landing.Angle`) per picked spot, up to `Landing.Budget` | After the heads (and pars) feed, then commit | Brightness only | **ECLIPSE:** 12 head spots and 4 par spots are fed (Q1). **Stadium:** 72 head spots, the nearest 64 real |
| Rig attributes (`CoordVenue.mark`) | `pattern`, `stage`, `lead` and `variant` | The rig's `Coord*` attributes | Every frame with a frame, both paths | Marked | Cleared on release |

## (c) RED faults: cause, then the clause that fixes it

| Fault (RED suite) | Today's cause | Clause |
|---|---|---|
| 1. ECLIPSE REDUCE MOTION gets no pattern (`coord_harness_eclipse_calm`) | `RaveLevel.luau:67` gives NORMAL, so `readInput` returns nil. `lampsStep` and `mark` run only in `step` (`RigClub.luau:481-490`, `:839`). `rest` runs `engineIdle` alone (`:875-877`) | (a) 3 and 5 |
| 2. Lasers ignore reduced figures, both venues (`coord_harness_stadium_reduce`, `_eclipse_calm`) | `Show/Laser/LaserFrame.luau:638` `if ctx.reduceMotion or not drawLooks(...)` | Lasers row: draw looks under REDUCE MOTION; fires are already off at `:672` |
| 3. Stadium CAROUSEL 12/32 and KICK WAVE 12/28 (`coord_harness_stadium_figures`) | `Show/Coord/CoordResolve.luau:607-611` sets `lookOf` from the last plan to reach the level tie. `LaserFrame.luau:594-598` draws only `lookOf == k` | Lasers row: membership |
| 4. `HeadLitShare` cuts ring heads to 32 of 48 under patterns (`coord_harness_stadium_heads`) | `StadiumRig.luau:459-462` and `:472` run `StadiumHeadCap` over the slot's intents; `build/Kit.luau:9956` | Stadium heads row |
| Black beat: heads lit 2 frames, pars and LED 1 (`coord_harness_eclipse`, both orders) | `RigSession.luau:146-148` runs heads before step, which resolves. ClubRig's own `RenderStepped` (`build/Build/ClubRig.client.luau:234`) runs in either order | (a) 3 and 6 |
| Hit, first frame: heads 0/12 and strobes 0/6 white (`coord_harness_eclipse`) | The same one-frame lags. The head white also depends on `strobing` overriding the bus level (`ClubRigHeads.luau:183`, `:192`) | (a) 3 and 6; ECLIPSE heads row |
| Drop flashes white for 55 frames (`coord_harness_eclipse`) | ClubRig's own drop flash for `Kit.Detail.DROP_TIME` (`build/Kit.luau:2929`), through `headDownOf` (`ClubRigLook.luau:138`) and `RaveRigCones.luau:345` `headDown` | ECLIPSE heads row: no legacy flash while `slotHeads` |
| Head lag of 6-20 frames (`coord_harness_eclipse`) | The ease low-pass `ClubRigHeads.luau:146-147` (`HEAD_EASE` 0.25 s) on BASELINE scenes with no accel | ECLIPSE heads row: pass-through |
| Landing 12 of 16 (`coord_harness_eclipse_landing`) | Only `Heads.land` feeds `LandingRig` (`build/Build/ClubRig.client.luau:186-197`) | Landing row; Q1 |
| Item 28: CAROUSEL ring-laser aims turn 1.86 degrees in the ring frame (`coord_harness_stadium_aims`) | `LaserFan.luau:193-196` re-aims from the lens lowered by the drop at a world target that stays fixed | Lasers row: ring ride |
| Open: stadium BURST counts off spec | Not proven | No change until a RED check shows it (Q6) |

## (d) Work packages

These are work units, not a module split. Files are disjoint.

**Skeleton commit (lands first, types and names only, no behaviour):**

- `CoordVenue.resolve` and `CoordVenue.lasers(h)` signatures.
- `RigSession.Drive.resolve`.
- `StadiumLasers.locate`.
- The render priority constant.
- The bus field `cones.slotHeads: boolean?` (`ClubRigBus` and `RaveBuses` type).
- `ClubRigPars.land(s, radius, feed)` as a stub, plus its call in `ClubRig.client` before `Landing.commit`.
- `StadiumRig`'s `slotHeads` argument.

| Package | Implementer | Owns | Turns GREEN |
|---|---|---|---|
| P1 laser frame (faults 2 and 3) | impl-lasers (started) | `Show/Laser/LaserFrame.luau` (membership and `:638`), `LaserDraw.luau` (`inFigure`, `isStill`, `BeamOut.ride`), `LaserCoordFigures.luau` and its parts (`lights`, `Still`, `Moving`), `LaserCoordOverlap.luau` (the bind check; `CoordVenue.bind` calls it) | `coord_harness_stadium_figures`, `coord_harness_stadium_reduce`; the laser part of `coord_harness_eclipse_calm` |
| P2 session and frame (fault 1, item 27, clauses 1-6) | impl-rig (started) | `RigSession.luau`, `RigClub.luau`, `RigStadium.luau`, `CoordVenue.luau` (including the bind's call of `LaserCoordOverlap.find`), `StadiumLasers.luau`, `EclipseLasers.luau`, `StadiumRig.luau` (cap skip), `build/Build/ClubRig.client.luau` (priority) | `coord_harness_eclipse_calm`, `coord_harness_stadium_heads`, the black-beat checks of `coord_harness_eclipse`, `_track1`-`_track5` |
| P3 ECLIPSE heads as a pure renderer | new | `ClubRigHeads.luau` (pass-through and no strobing override while `slotHeads`), `ClubRigLook.luau` (`headDownOf` off while `slotHeads`), `RaveRigCones.luau` (sets `slotHeads`; no `headDown` while it's set) | `coord_harness_eclipse` (hit white, drop white, lag) |
| P4 ECLIPSE par landing | new | `ClubRigPars.luau` (`land`; the par's own light off when owned), `LandingRig.luau` only if keys need a namespace | `coord_harness_eclipse_landing` |
| P5 ring ride (item 28) | new, or impl-lasers after P1 | `LaserFan.luau` (`engineWorld`: in still-aim patterns only, the target drops with the ring) | `coord_harness_stadium_aims`; `coord_harness_eclipse_kick` stays GREEN |

**Ordering:** the skeleton lands first, then P1-P5 run in parallel. P3 depends on P2's clause 6 to be GREEN on the
connection-order variant.

**Gate and size risks:**

- `RigClub.luau` (914 lines, one large closure near Luau's 200-register limit) is the likeliest super-file. P2 should
  move `lampsStep`, `release` and the resolve hook into a small `RigClubCoord` module rather than grow the closure.
- `RigStadium.luau` (876) and `CoordResolve.luau` (802) are next. P1's membership is draw side, so `CoordResolve` doesn't
  grow.
- `LaserFrame.luau` is about 770 lines after P1.
- No package needs a gate raise. If one does, it stops and reports.

**Movement data and geometry:** no package changes stage, fixture or repertoire geometry, exported show plans or
generated movement data.

- P4 adds runtime client lights (`LandingRig`'s pooled carriers) aimed from the existing par fixtures. It changes no
  Build template part, so the movement-data procedure doesn't apply.
- Under Q1's option B (rejected below), making the pars' own Build lights into the form would be a fixture change. It
  would need the procedure and a MOONLIGHT rebuild.
- P5 changes how beams render, not the data.

## (e) Open questions

1. **ECLIPSE par landing lights.**
   - (A) Restyle each par's own SpotLight as the landing form (shadowed, Angle at least `Landing.Angle`, on its line).
     That's a Build fixture change and needs a rebuild.
   - (B) `LandingRig` feeds the 4 par spots as it does the heads, and the par's own SpotLight goes off when owned.
   - **Recommendation: B.** It has one owner and the budget pick includes the pars. It changes no geometry and no Build.
2. **Legacy head flashes while the slot holds the heads.**
   - (A) Off for the whole time the Heads layer is active.
   - (B) Off only in stages the heads lead.
   - **Recommendation: A.** It gives one drop clock (item 1). Outside patterns, today's flashes are unchanged.
3. **Head motion under the slot.**
   - (A) A pure pass-through of `CoordVenueHeads`' pose, with the caps as a warning guard.
   - (B) Keep ClubRig's slew with the bus accel.
   - **Recommendation: A.** The planner already timed the move under the 1.5x caps (item 5).
4. **Two concurrent figures on one laser.**
   - (A) A data error: `PatternSlot.check` or bind warns.
   - (B) The level tie decides, as today.
   - **Recommendation: A.** Today's six patterns hold to it once membership is applied.
5. **Ring-frame aim scope.**
   - (A) Under any coord frame.
   - (B) Under still-aim patterns only.
   - (C) Always.
   - **Ruling (the director): B.** Ring lasers hold their aim in the ring's frame in still-aim patterns only (item
     28's words); outside them, today's re-aim stays (item 11).
6. **Stadium BURST counts.** Unproven. **Recommendation:** add a BURST window to `coord_harness_stadium_figures`
   before any change, and fix only if it goes RED.
