# Brief 85 review: the HANMADANG (stadium) path

Reviewer: Fable (read-only), 2026-11-25. Code: `lasers-85` at 4ff37e394 (worktree `k-bbq-roblox-lasers/85`), Play
flags 0eb986b00. Paths below are relative to that worktree unless they start with `docs/`.

## Verdict

Not ready. Two High faults sit at the hand-off between the coordination layer and the laser engine, and both are
reproducible offline on the Play's own track (`StadiumPeakTimeTechno`):

1. Where a stadium pattern puts several laser figures on the same lasers, only the last plan's figure is drawn.
   CAROUSEL draws 12 of its 32 beams and KICK WAVE draws only the rim hoop.
2. Under REDUCE MOTION the engine never draws a pattern's reduced laser figures; it draws its own still ceiling.

Of the five HANMADANG Play failures and warnings, three are not engine faults:

- "LED strips undriven" is CANOPY's own held look, applied correctly.
- "RUNWAY no lasers lit" is the recipe's 8 s window closing before the lasers' first bar.
- The StadiumStrips warnings predate brief 85 and report streaming at the first write.

The remaining two:

- The CoordVenueHeads warning is reproduced to the digit only with main's old head limits, so the Play client timed
  moves on a stale `SeoulShowPlan.HeadLimits`. How it was stale is unexplained.
- KICK WAVE's "12 moved" is partly explained and not proven (see "The Play's failures").

## The hand-off as built

One row per renderer: what the layer writes, what the renderer reads, and where intent is lost.

| Renderer | The layer writes | The renderer reads | Intent produced, not applied |
|---|---|---|---|
| Lasers (`StadiumLasers.step`, `LaserFrame.evaluateCoord`, `EngineLaserPass`, `LaserFan`) | `LaserEngine.Coord`: looks, `lookOf[i]`, level, colour, fire, fireTime, value (`CoordVenue.lasers`) | One look per laser, `lookOf[i] == k` | Finding 1 (figures on shared lasers), finding 2 (REDUCE MOTION), finding 6 (ring ride and recasts move ends) |
| Heads (`CoordVenue.heads`, `CoordVenueHeads`, `StadiumRig.heads`) | The session's intents with the layer's level, role colour, look aim and dark | The slot's intents through the special-moment argument, with the session's `headCount`, flash boost and `StadiumHeadCap` | Finding 4 (the 2/3 ring-head cap), finding 7 (stale limits), finding 8 (moments by proxy), finding 9 (bounded by the session) |
| LED strips and bars (`CoordVenueLamps.ledLevels`, `ledTints`, `StadiumStrips.write`) | Levels and tints by wall key and column for the 30 strip runs and the bars' wall | `led`, `tints`; ring patterns and hits dropped while the slot holds them | Applied. Side effect in finding 10 |
| Bar strobes (`CoordVenueLamps.barStrobes`, `StadiumStrobes.writeLamps`) | The LedBars layer (the Strobes layer is never active at the stadium) | Fire and fire beat through each bar's limiter | Applied; on or off only, as recorded |
| Washes (`StadiumFixtures.write`) | Wash layer level and role colour by wash name | The same | Applied |
| Landing (`CoordVenue.landing`, `StadiumRig.landingBase`, `LandingRig`) | One brightness for every pool | `StadiumCones.feed` spots, the nearest 64 | The feed path reads as applied and the Play passed; LandingRig's commit and LandingLights' maths not reviewed |
| VenueBeams | Nothing | Kit's Beams values for cones, lasers and the head cap | Unchanged by the branch; it carries `HeadLitShare` into finding 4 |
| Rings' ride (`StadiumRings`) | Nothing | The song position only | Finding 6: nothing says who wins against "aims stay still" |

Who wins today, from the code:

- **Staff cues.**
  - A dark cue darkens heads, cones, lasers and washes (`StadiumRig.luau:548-549`, `RigStadium.luau:637-638`).
  - A hold cue writes nothing.
  - Any cue drops the slot's heads back to the session's (`StadiumRig.luau:548`, `if over == nil then moment else nil`).
  - Strips and strobes go to the cue when it sets `lit` (`RigStadium.luau:605`, `623`). The two cue kinds
    (`StadiumLightsRules`: BLACKOUT DROP dark, STROBE BURST hold) are covered; each family decides separately.
  - The staff laser force wins over the slot (`LaserFrame.luau:666`, `coord ~= nil and ctx.force == nil`).
- **Moments.** The slot keeps the heads through the moment's lead and through any stage whose lead holds Heads;
  otherwise the moment takes them (`CoordVenueHeads.luau:278-286`).
- **REDUCE MOTION.** The resolver plays the reduced stages, the strobes go dark and the rings stop, but the lasers
  ignore the pattern's reduced figures (finding 2).
- **Streaming.** Layer indices come from plan rows, not instances, so they are stable; a fixture not streamed in is
  skipped by its own renderer.

## Findings

### High

**1. Several laser figures on the same lasers: only the last plan's figure draws.**

- Where: `studio/club/client/Show/Coord/CoordResolve.luau:607-611`,
  `studio/club/client/Show/Laser/LaserFrame.luau:594-598`, and the data in
  `studio/club/client/Show/Coord/Patterns/KickWave.luau:201-214` and `Carousel.luau:159-176`.
- Evidence: the resolver gives each laser one look, the look of the plan that wins the level tie:

  ```lua
  if level >= layer.level[i] then
      ...
      layer.lookOf[i] = look
  ```

  The engine then draws a figure only on lasers whose `lookOf` names it:

  ```lua
  for _, i in members do
      if coord.lookOf[i] == k then
          table.insert(layer.members, i)
  ```

- The stadium's KICK WAVE has six lead plans (DeckFan, HoopInner, HoopOuter, HoopPylonLow, HoopPylonHigh, HoopRim),
  all on `ORDER.Rings` with `groups = nil` and the same levels. Every laser's `lookOf` ends as HoopRim, the last.
  CAROUSEL's three hoops are all on `ORDER.Blocks`, so every laser ends as HoopOuter.
- KickWave's header says "each picks its own lasers and the plan's groups only gate the firing". The resolver's
  header says looks compose "on disjoint lasers". The two halves disagree.
- Reproduced offline on `StadiumPeakTimeTechno` with the real plan, patterns, resolver and engine:

  | Pattern | Beams the lit lasers have in their figures | Beams the engine drew | Frames short |
  |---|---|---|---|
  | CAROUSEL | 32 (the README's "32 of 40") | 12 | 1632 of 1632 |
  | KICK WAVE | 28 at the step-3 peak | 12 at step 3, 0 at steps 0 to 2 | 960 of 1280 |
  | RUNWAY, CANOPY, RISER, BURST | 24, 24, 28, 40 | the same | 0 |

- Failure scenario: in every stadium main section the deck fan, inner hoop, outer hoop and pylon hoops never light
  in KICK WAVE, so "the firing travels" is one rim ring blinking; CAROUSEL shows one hoop of three.
- The Play passed `lasers_lit`, `fence_lit` and `firing_travels` because each only asks for "some lit" or "two
  signatures".
- Direction: decide the look per laser by figure membership (the engine's `coordLayer` members, or member sets
  handed to the resolver at bind), not by plan order. Disjoint groups in the data alone cannot fix it: both pylon
  hoops sit in one Rings group.

**2. REDUCE MOTION never draws a pattern's reduced laser figures.**

- Where: `studio/club/client/Show/Laser/LaserFrame.luau:638`.
- Evidence:

  ```lua
  if ctx.reduceMotion or not drawLooks(engine, coord, step, beat) then
      drawAll(engine, ctx, step, false)
  ```

  The header agrees: "REDUCE MOTION's still ceiling under reduce motion".
- The patterns' reduced stages name figures: `KickWave.luau:231-234` (rim, lower pylon and inner hoops),
  `Carousel.luau:184-186` (the three hoops), and Canopy's `tent(true)`.
- Offline with reduce motion on, the engine drew its own shape, not the figures: up to 40 beams in RUNWAY (the
  figure has 24), 30 to 40 in CANOPY (a 24-beam tent), 40 in CAROUSEL (32), and at most 20 in BURST (40), with 0
  at BURST's peak frame.
- Failure scenario: a REDUCE MOTION player in the stadium sees the engine's ceiling at pattern levels, not the
  accepted reduced looks. `hanmadang_reduce_motion` passed only on "no strobe, no white", and the closeout already
  says the setting never read true.
- Direction: draw looks under reduce motion and keep only fires suppressed, or record a ruling that the still
  ceiling is the REDUCE MOTION form. Cross-scope: the same line serves ECLIPSE.

### Medium

**3. `hanmadang_runway.lasers_after_rows` cannot run: the window ends before the lasers' first bar.**

- Where: `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipesCoord.luau:94`, `:330`
  (`MaxWindowS = 8`, `to = math.min(case.endS, case.seekS + NAMES.MaxWindowS)`), against `Runway.luau:67`
  (`BAR_DECK = { 4, 5, 6, 7, 7, 6, 5, 4 }`).
- Evidence: at the stadium the run starts at 1.241 s with a 0.462 s beat, so bar 5 starts at 8.63 s. Offline, the
  first engine-lit laser in RUNWAY is at 8.63 s (6 beams, then 12, 18, 24). ECLIPSE's bar 5 is at 7.32 s, inside
  the window, which is why it passed there.
- This is a recipe fault, not dark lasers. Direction: the window follows the case's bars, not a fixed 8 s.
  Cross-scope: the tests and recipes reviewer.

**4. The ring-head cap cuts every "all heads" look to 32 of 48 ring heads.**

- Where: `studio/club/client/StadiumRig.luau:459-462`, `:472`; `studio/build/Kit.luau:9956`
  (`HeadLitShare = 2 / 3`).
- Evidence: the slot's intents go through the moment path, so `StadiumHeadCap.step(cap, intents, ...)` and
  `StadiumHeadCap.boost` apply to them. The layer lights 72 of 72 heads in RUNWAY, CAROUSEL, KICK WAVE and
  BURST's white hit (offline dump). The cap's rule stands 16 of the 48 ring heads down in a spiral and rotates
  them every bar. Offline, `StadiumHeadCap` over the real manifest and Kit values with all 72 heads lit at 0.7 held
  20 heads under full gain after 10 s (the 16, plus heads mid-fade) and left 52 at full.
- `VenueBeams.headCap` (`VenueBeams.luau:361-368`) only passes Kit's four values through; the branch doesn't change
  it.
- The spec never mentions the cap (no match in `docs/detail-notes/85-coordinated-firing/`). Brief 85 item 4 lists
  the gates that stay and does not name it.
- Failure scenario: BURST's "all heads white on the hit" shows about 56 heads by the rule (not seen in Play).
  RUNWAY's rows and CAROUSEL's ONE RING have
  moving gaps the drawings don't.
- Direction: the user's ruling: the cap (brief 46 item 63) holds under patterns, or patterns own the ring heads.

**5. One slot handle is rebound by both the compile path and the frame path.**

- Where: `studio/club/client/CoordVenue.luau:229-233`, `:245`, `:279`.
- Evidence: `feed` runs at a track's compile and calls `bind(h, key, engine)`; `bind` keeps one engine and key.
  Compiling a track other than the playing one flips the handle. The next frame's `lasers` flips it back, which
  rebuilds sites, orders and the resolver, calls `CoordVenueHeads.setLooks` (clearing the cached move and held
  look) and loses the resolver's held frame.
- Failure scenario: when the next track is prepared mid-song, a head sweep in flight is planned again and a short
  held section shows nothing until the next run. The caller is the on-air composer's `prepare`
  (`RigStadium.luau:717-719`); I did not confirm that it runs while another track plays.
- Direction: `feed` builds its own resolver and grid, or the cache is per key.

**6. "Aims stay still" has no owner at the stadium: the rings' ride and recasts move beam ends.**

- Where: `studio/club/client/LaserFan.luau:193-196`, `:229-240`;
  `studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordClient.luau:298-308`.
- Evidence:
  - A ring laser re-aims every frame from its lens lowered by the ring's drop:
    `local d = Vector3.new(VenueFrame.toWorld(place, b.x, b.y, b.z)) - (l.from - Vector3.new(0, drop, 0))`.
  - The rings travel 6 studs with the song (`Kit.luau:10205`).
  - The outer ring's 12 lasers and the inner ring's 12 hang on riding rings (plan Mounts `outer_annulus` and
    `tertiary_annulus`).
  - Every lit beam recasts on `ConeRefresh` and rewrites its end when the length moves by `ConeStep` 0.1.
  - The recipe counts any change of `Attachment1.WorldPosition`, with exact equality.
- Offline the engine's directions for lit beams never change inside KICK WAVE (0 changes in 1280 frames), so the
  Play's movement is on the renderer side.
- Failure scenario: once finding 1 is fixed, HoopOuter and HoopInner will move with the ride on every wave and
  `aims_still` fails by design.
- Direction: the user's ruling on the ride under still-aim patterns; the recipe compares directions, not ends.

**7. The Play's client timed head moves on main's old head limits.**

- Where: `studio/club/client/CoordVenueHeads.luau:195-197`;
  `studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau:9502-9511`.
- Evidence: the Play's warning is "one_ring to tight_ring, 0.938 s". Offline, the same change on the real looks:

  | Limits | Result |
  |---|---|
  | The branch's (TiltMin -2.403, PanVelocity 9.425) | Sweep, 0.231 s |
  | main's (TiltMin -1.571, PanVelocity 6.283) | Dark, 0.9375 s, the same warning text |
  | Old tilt, new speed | 0.625 s |
  | New tilt, old speed | 0.283 s |

  Only the whole old block gives 0.938 s: a 180 degree pan flip at 360 degrees a second.
- 0eb986b00 carries the new block, and TestPlace2's Edit copy read today has the new values. So the Play's client
  ran a stale page, or the quoted warning came from an earlier Play. Which is unexplained.
- The fuzz found no pose chain that makes this move miss at the branch's limits (400 chains of 60 steps).
- The code did what item 16 asks: warned once, then went dark.
- The repo's page is already guarded (`studio/context/tests/seoul_head_limits_test.py` checks it against the
  generator), and TestPlace2 holds one copy of the page (a grep for `PanVelocity = ` found only it). So the stale
  copy was the place's instance at Play time, not the repo's.
- Direction: the recipe's precondition reads the client's limits and compares them with Kit's caps before a Play
  counts.

### Low

**8. Moments against the slot's heads are decided by a proxy (the closeout's own open note).**
`CoordVenueHeads.luau:285`
(`return momentOn and table.find(frame.lead, CoordNames.Layer.Heads) ~= nil`). Item 24 says the pattern owns the
heads through RISER's black beat and BURST's hit only. CAROUSEL and RUNWAY also lead with Heads, so a moment still
on when a CAROUSEL phrase starts loses the heads again, and gets them back in KICK WAVE. Direction: name the stages
that own the heads in the pattern data.

**9. The slot's heads exist only where the session gives head intents.** `CoordVenue.luau:355`
(`for n = 1, headCount do`) and `StadiumRig.luau:446-453` (`if frame.headCount == 0` darkens). A frame where the
session lights no head shows no pattern head, with no warning. Direction: the slot supplies its own intents for
the heads it holds.

**10. While any pattern plays, every wall loses the drop hit and the ring patterns.** `RigStadium.luau:606-608`
(`led, ring, hits = lampLed, nil, nil`). The 221 tower lines and 40 stadium wall lines the Led layer doesn't
address lose their strip hits too. A pattern plays in every section, so with the flag on this is always.
Direction: clear hits and ring patterns only for the walls the layer holds.

**11. The slot's clock lives inside the laser path.** `RigStadium.luau:563` and `CoordVenue.luau:311-325`: the
frame is resolved only in `StadiumLasers.step`. With `Show.Families.Lasers` off, no laser host or a position off
the beat map, heads, lamps and landing get no pattern and nothing says so. Direction: resolve the frame once in
the session's step and hand it to each renderer.

**12. Small.**
- A SpotLight's 60 stud Range limit is named twice: `LIGHT_RANGE_MAX` in `VenueBeams.luau:102` and `RANGE_MAX` in
  `Show/Coord/LandingLights.luau:46` (the closeout's note).
- `CoordVenueSites.luau:26` types the plan `any`, so strict checks nothing of the plan fields either venue reads.
- `RigStadium.luau:340-345` and `:534-535` read the slot handle's fields (`coord.bound`, `coord.engine`,
  `coord.frame`) directly, past CoordVenue's API.
- `CoordVenueLamps.luau:398-399` has two header comments for one function, the first stale.

## The Play's HANMADANG failures

| Play result | Cause | Status |
|---|---|---|
| `kick_wave.aims_still`: 12 moved inside a pattern | The engine's directions are constant offline, so the movement is on the renderer side, and 12 is one ring of lasers in one sample. Two candidates, neither proven. (a) CAROUSEL's outer-ring hoop: by finding 1 it is the only CAROUSEL figure drawn, its 12 lasers are lit all phrase and hang on a riding ring (finding 6), so their ends move every frame; `Rules.aimsStill` excludes a sample only when its pattern attribute differs from the sample before, so one in-window sample still showing carousel counts all 12. (b) KICK WAVE's rim hoop, the only figure it draws: 12 beams on floor posts whose stops change on a recast (`LaserFan.luau:236-240`), counted by exact end equality (`PlayKitRecipeCoordClient.luau:303`). | Partly explained; the playtest's sample times would settle it |
| `runway.lasers_after_rows` NOT RUN: no lasers lit 1.2 to 8 s | Finding 3: the lasers open at 8.63 s and the window closes at 8 s. | Explained; recipe fault |
| LED strips at Transparency 0.60, colour 140,80,255 through CANOPY | Driven. CANOPY holds the stadium's Led layer at 0.3 in the hero colour (`Canopy.luau:58`, `:245`; `canopy/README.md:46`: "LED strip rings. Hold at 0.3."). `ClubRigLed.luau:83` writes `c.dim * (1 - on)`, 0.85 x 0.7 = 0.595 (`Kit.luau:3029`). 140,80,255 is `Kit.LightColorUv` (`Kit.luau:249`), the violet accent. The strips are built LED white in a Neon finish (`studio/context/seoul_production_strips.py:3`, `:52`), so violet at 0.60 is not the built look. Offline the Led layer is 30 of 30 active in every pattern. | Explained; not a fault. CANOPY is the one pattern where a held strip is correct |
| "212, 31, 32, 30 of 293 LED fixtures have no part yet", "no ring underside line yet" | `StadiumStrips.luau:462-484`, said once at each session's first write (`:558-561`), unchanged from main. 293 is 30 strips, 221 tower lines, 40 stadium wall lines and the two rings. The count shrinks as parts stream in. | Explained; streaming at the first write, predates brief 85 |
| CoordVenueHeads: lit moves don't fit the caps (one_ring to tight_ring, 0.938 s), then dark | Finding 7. | Mechanism reproduced; why the page was stale is unexplained |

## Spec items

- **Item 13 (the six patterns are the spec).** Not met at the stadium for KICK WAVE and CAROUSEL lasers
  (finding 1), nor for any REDUCE MOTION laser form (finding 2).
- **Item 4 (layer roles; gates stay).** The beam cap, flash gate and clearance stay in the path. The ring-head cap
  is a gate the item doesn't name (finding 4).
- **Item 5 (head looks and moves).** Built. Every pattern but CAROUSEL and KICK WAVE uses Snap, so a look change
  at a pattern handover is an unplanned lit slew at the caps. I did not check that against each README.
- **Item 16 (report, never darken silently).** Met by a warning only: the console is the report.
- **Item 17 (RINGS to SPIRAL in two beats).** Met: 0.436 s against a 0.924 s window at this track's tempo.
- **Item 24 (moments).** Implemented by a proxy (finding 8).
- **Items 6, 12, 14 (landing light).** Applied at the stadium; the Play passed and I found nothing against it.

## Structural

The failures share one shape: each renderer was given the layer's output through an argument it already had (the
moment slot for heads, the bus's LED lists for strips, `ctx.coord` for lasers), so each inherited that argument's
old rules. Nothing states them, and the tests ask "did something light".

- **One contract per renderer and venue, in code.** The table above as a typed record the session fills once a
  frame: the resolved frame, who holds each family this frame (slot, moment, cue, session), and the gates that
  apply. Each renderer reads the record and does not re-derive the answer. This removes findings 8, 9 and 11
  and makes 4 and 6 explicit choices.
- **The frame resolved in the session's step,** not inside the laser path, and the compile-time feed kept apart
  from the frame's handle (findings 5 and 11).
- **Looks assigned by membership** (finding 1), so pattern data can't lose a figure by plan order.
- **One offline harness on the real rig data with the flags on,** asserting the spec's counts per pattern and
  venue: beams drawn against each README's "lit at once", heads lit, strips held. The scratch run that found
  findings 1, 2 and 3 took one track and the existing `coord_prep` set-up. Recipes then check the same numbers in
  Play.
- **Rulings needed before more build:** the ring-head cap under patterns (finding 4), the rings' ride under
  still-aim patterns (finding 6), and the REDUCE MOTION laser form (finding 2).

## Verified

- Read in full: CoordVenue, CoordVenueHeads, CoordVenueLamps, CoordVenueOrders, CoordVenueSites, CoordSites,
  MovePlan, HeadLooks, StadiumRig, RigStadium (driveOf and build), StadiumStrips, StadiumLasers, LaserCoordStadium,
  ClubRigLed, and the Runway, Carousel, KickWave and Canopy patterns.
- Read in part: CoordResolve (apply, headSchedule), LaserFrame (evaluateCoord), LaserFan, Aim, the recipe rules
  and client, and the StadiumCones, StadiumFixtures, StadiumStrobes and VenueTrack diffs.
- `python3 studio/gates/luau_bundle.py studio/club/tests/show/<suite>.luau kit studio/npc/tests/kit.luau`:
  coord_venue_heads 11 passed, coord_landing 35, coord_resolve 33, coord_pattern_kickwave 31,
  coord_pattern_carousel 30, all 0 failed; coord_lamps (with its header's extra sources) 87 passed, 0 failed. The
  two pattern suites pass with finding 1 present.
- Scratch runs in a clone of `studio/` in the session scratchpad (nothing written in either checkout):
  - the per-pattern dump on `StadiumPeakTimeTechno`, normal and REDUCE MOTION (findings 1, 2, 3, and the Led
    layer's 30 of 30);
  - ONE to TIGHT under four limit sets (finding 7);
  - a 400-chain fuzz of look sequences;
  - `StadiumHeadCap` with all 72 heads lit (finding 4).
- One Studio read on TestPlace2 in Edit: `ReplicatedStorage.DalbitShared.SeoulShowPlan` lines 9500-9512, the new
  limits.

## Not checked

- Anything in Play: the single `aims_still` event, the head cap's effect on screen, the stale page at Play time.
- When `session.prepare` compiles a non-playing track (finding 5) and how long a moment stays on (finding 8).
- Whether the session's flash boost lifts slot heads that should hold a level (`StadiumRig.luau:472-474`).
- RISER and BURST stadium data against their READMEs beyond the beam counts; LandingRig's commit and
  LandingLights' maths; the gate and the full suites (not run).
- `docs/ops/rules.md` "Code quality" was read, but only the items in finding 12 were checked against it; this
  review followed the hand-off, not the full checklist.
- ECLIPSE (the other reviewer). ECLIPSE's KICK WAVE figures use disjoint Rows groups, so finding 1 may not bite
  there. Finding 2 does.
