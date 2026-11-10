# Brief 55: lasers fire far more often, in both venues

The user, 2026-11-09, after their own playtest: "it seems like the lasers fire only 5% of the time. While previous
research indicated lasers to be relatively rare and on special events, this isn't exciting enough for a video game.
Interview on increasing the fire rate."

Brief 51 item 25 set lasers on for about two-thirds of a hard track, so 5% is also far below the design: part of the
gap is likely a fault (candidates: item 92's latch darkening a laser and its mirror for the rest of a shape, item 72's
shared flash budget, item 89's windows). The first step measures where the time goes.

## The user's answers (2026-11-09)

1. **Where:** "Both": the stadium (Hanmadang) and ECLIPSE both feel too sparse.
2. **High-energy fire rate:** "Nearly always" (the rec): on through every build-up and drop and moving in most other
   sections; dark only for short beats in breakdowns, like item 23's dark beat before a drop. Replaces item 25's "on
   for roughly two-thirds of a hard track" and its "lasers dark in some quiet stretches".
3. **Calm sections** (breakdowns, intros, item 25's rest after about 16 bars of high energy): "Slow, soft shapes" (the
   rec): fewer beams, slow venue-wide sheets or halos, so something is always in the air.
4. **Tracks:** "Every track" (the rec): all tracks get lasers; softer tracks use calmer shapes and fewer beams.
5. **ECLIPSE:** "Bring the rebuild forward" (the rec): ECLIPSE moves onto the new laser engine now (its emitter
   positions are held on `b1-eclipse-emitters-2` f63097e0, brief 51 item 83's Booth and Walls rebuild), then both venues
   tune under one set of rules.
6. **Flash limit:** against the rec ("only blinks count"): "Switch flash limit to be on the individual emitter (laser
   emitter or light lamp), not a global limit". Replaces the room-wide flash budget (brief 46 item 61, brief 51 items
   61 and 72, `RoomShow`/`FlashGuard`'s shared count).
7. **Per-emitter rate:** "10 a second each" (the rec): each laser emitter and each lamp may flash at most 10 times a
   second on its own. REDUCE MOTION still shows no flashes.

## Unchanged

The beam limits (item 1: about 40 on screen in the stadium, item 51's 24 in ECLIPSE; whole-rig bursts on peak drops
stay), the clearance over the crowd (item 69), designing around the ring rig (item 46), first-hit ends (item 79), the
genre holds (item 22), bar-line changes and no random draw (item 59), the code-quality gate and the movement-data
procedure.

## Answer check

| Item | Owner | State |
|---|---|---|
| Measure today's lit time per track and where the dark time comes from | lasers and rig builder | done (Diagnosis below) |
| 2 to 4 | lasers and rig builder | live (e4b87bf5) |
| 5 ECLIPSE on the new engine (Booth and Walls rebuild) | lasers and rig builder, with the building-code area for the rebuild | live (67a2d173, Building Lower/Eclipse turn +89 parts) |
| 6, 7 per-emitter flash limit | lasers and rig builder, ring LED builder | live (runtime 8f96da80, compiled plans 56e0639b) |
| 30 to 32 beams held in their aim window | lasers and rig builder | live (b8a67fd3, 5e2aea63) |
| 33 thinned lasers take turns | lasers and rig builder | live (0595e83a; Play: all 12 ECLIPSE lasers lit, 0 errors) |

## Diagnosis (2026-11-09)

b1's offline measurement on main d26cd4e8: the stadium engine lights beams for 50 to 90% of each track (72% over 33 Hanmadang tracks, 23 to 28 beams while lit); the flash budget and beam cap darken nothing. The user saw about 5% "After, in MOONLIGHT", so the gap is runtime, most likely item 92's latch on rig Steel and Pylon hits. The user: one diagnostic Play run "MOONLIGHT" (the rec): Play only, nothing written or saved, back to Edit after.

The diagnostic Play ("MOONLIGHT laser latch diagnosis", a new Sonnet playtest started by b1; MOONLIGHT back in Edit at 00:39:42 UTC, no writes or saves), StadiumHardstyle about 116 s: lit about 21.6% of samples, mean 0.49 of 72 lasers lit (about 4 beams while lit), 13 all-dark-layer warnings; about 21% of dark beams' rays end on ring steel (`Production.Frame.Rings`, `RingLines`) or tower pylons. Cause: brief 51 item 92's latch (one Frame or Compound hit darkens a laser and its mirror for the rest of the shape; every move recasts).

## The user's answers, round 2 (2026-11-09)

8. **Steel and pylon hits:** "Beam ends on it" (the rec): a beam meeting ring steel or a pylon stops there and stays lit. The latch keeps only item 69's crowd-dip class. Replaces item 92's Frame and Compound stops.
9. **Calm shapes:** "12 beams, 8-bar sweep" (the rec): at most 12 beams in calm sections; a slow sheet or halo takes 8 bars to sweep once.
10. **ECLIPSE north glass lasers:** "Ceiling drop" (the rec): a short pendant matching the halo's hangers.
11. **ECLIPSE booth bar:** "Yes, slim black bar" (the rec): the four booth lasers on a slim black bar across the LED wall's top edge, between the speaker stacks.
12. **ECLIPSE stack lasers:** "Join the engine" (the rec): the two speaker-stack lasers leave ClubRig's sweep for the new engine.
13. **ECLIPSE halo hardware:** "Beam ends there" (the rec): a beam ending on the halo's heads, floods, cables or line arrays is an intended end, lit.

## The director's calls (2026-11-09), for the user to overrule

14. The south partition pair (over the speakeasy and VIP restroom doors) uses the west wall's stand-off bracket (brief 51 item 77).
15. Item 2 in code: `HoldBlankBeats` 0 (a hold ends with a step, still within item 22); high-energy sections drop item 74's dark stretches, keeping only item 23's dark beat; roof or chase frames that draw nothing keep the layer's previous shape lit. Item 4 needs no new threshold: softer tracks reach the calm set through LaserScore's existing energy marks.
16. With the per-emitter limit (items 6 and 7), brief 51 item 72's proof rows are redefined: flash_probe reports each emitter's maximum rate (at most 10); ROOMRATE and NOLASER_ rows legitimately move. Golden and dump references are re-recorded only after the user approves the look in Play.
17. Order: the latch (item 8), item 94 after b2's train, items 2 to 4 and 9, items 6 and 7, then ECLIPSE (item 5, a Building Lower/Eclipse MOONLIGHT turn). The batched stadium Play follows the first three.

## The user's answers, round 3 (2026-11-09, after the latch fix went live)

The user, with a screenshot (Hanmadang, Dark Techno, first 30 seconds; a venue-wide web of about 30 or more beams): "This looks too busy. ... This is on the opposite end of the original issue, where too much is going on in relatively calm or baseline sections."

18. **Energy plan:** "Build in steps" (the rec). Intro and calm: up to 12 slow beams (item 9). Steady groove: a few lasers on one side or one group, up to about 16 beams, moving on the beat. Build-ups: groups join, faster (brief 51 item 23). Only drops get the full venue-wide shapes (brief 51 item 1's 40-beam limit and peak bursts). Items 2 and 4 ("nearly always on", "every track") stay: this sets how much is on, not whether.
19. **No long still beams** (the user, 2026-11-09: "lasers should not fire for long durations and sit still. That is a static undesired \"boring\" look"): "2 beats max" (against the rec, "always moving"). A lit beam may pause at most 2 beats, as a short punctuating pause on the beat; otherwise it moves. Replaces brief 51 item 22's genre holds (EDM and house 1 bar, techno 4 bars) in both venues.
20. **The 8 deck lasers** (brief 51 item 84, built only when Kit's stadium Set Centre is `Live`): the user, 2026-11-09: "Turn them on" (the rec), in the next Production turn after the joint item 94 and rate landing.
21. **ECLIPSE aim windows** (b1's calls under item 94's rule, accepted by the director 2026-11-09, for the user to overrule): Booth Pan 90, Low 0, High 57.97; Stacks Pan 90, Low -1.18, High 25.11; Walls' Sheet High 21.344 (the uncapped bound; the exact value lies between 21.04 and 21.34 where the Under cap binds). With item 12 and item 13 the stack beams rise into the halo hardware as a lit end, so brief 51 item 81's "the stacks stay under the band" no longer holds.
22. **No regressions at the switch** (the director's call): STAFF's laser force, LASER SWEEP and ClubRig's Hold freeze work on ECLIPSE's engine path in the same turn.
23. **The per-emitter limit is a strict gap** (the director's call, 2026-11-09, for the user to overrule): each emitter flashes at most once per 0.1 s, the user's "at most 10 a second each" as written, not 10 within any 1-second window (which would allow faster bursts). Seen: on hard tracks at 151 BPM or more, the 1/16 chases (tunnel, sheet, crossfire, open_close, star) re-flash the same lasers every 0.094 to 0.097 s, so every other white hit on those lasers is refused (about 5 whites a second); beams stay lit. Heads, arches, events and the calm rate are unchanged.
24. **How the deck lasers stand** (the director's calls, 2026-11-09, for the user to overrule; item 84's posts were placed but never built): the 8 posts are Production part rows with the Edge posts' section and the Production steel finish (one builder for the Centre and Edge sets); each laser stands on a top flange on its post, as the haze unit stands on its box; the post top stays at the parapet's top (item 84) and the lens sits at the unit's real base-to-lens height above it, a little above 13.08; Deck Low is re-derived by the clearance rule; nothing moves sideways.
25. **Sunburst as a drop hero:** the user, 2026-11-09: "One beam per spoke" (the rec): a roof shape as the hero draws one beam per spoke laser (12 beams), inside the 40-beam cap; the full 60 stays only in the uncapped peak burst. With it, b1's fixes on b1-55-warn: the accent keeps to Kit's AccentShare of the drop budget so the hero always draws; group_chase and the calm halo step through their thinned members; the per-lens Low is the steepest allowed dip (item 94 correction, item 69's rule exactly); shapes leave out lasers they would send under the clearance.
26. **Openings with an early drop** (six Hanmadang tracks drop within 8 bars with no marked build: StadiumBigRoomHouseD, StadiumVoltageEuphoria, StadiumDreamySynthHouse, MusicEclipse, EclipseGravityPulse, EclipseHardstyle; brief 51 item 73's lead-in made the whole opening a Build): the user, 2026-11-09: "Short ramp into the drop" (against the rec, "stay calm until the drop"). The director's call on its length, for the user to overrule: the last 2 bars before such a drop are the build (one step of brief 51 item 23, with its dark beat); the bars before keep the opening's own Calm or Groove label.
27. **b1's calls, accepted** (for the user to overrule): a STAFF-forced sunburst follows item 25's one beam per spoke; Kit's comments on the per-lens Low are reworded.
28. **ECLIPSE at the switch** (b1's calls, accepted): the wall lenses sit 2 studs off their face (`CLUB_LASER_STANDOFF`), so Sheet High becomes 21.410 by item 21's rule; under STAFF Hold the engine lasers freeze exactly as they stand (today's ClubRig set them steady at full); Off darkens them as before; the unread `FlashMaxRate` attribute and `FLASH_MAX_RATE` go.
29. **Which Low rule where** (the director's calls, 2026-11-09, for the user to overrule): item 25's per-lens Low (the steepest allowed dip, to the nearest wall-face point) applies to the stadium only; ECLIPSE keeps item 21's rule and values (Booth 0, Stack -1.17741, Sheet 0), since a steeper stack dip would aim at heads on the west wall's climbable tops (brief 51 item 81). A derived Low rounds up to the lowest 3-decimal tilt that clears, since the lens height depends on the Low itself (Centre's Deck Low 28.548; the lowest beam meets z 16.500056 at the floor's inner edge).
30. **Beams aimed below a laser's Low** (the user, 2026-11-09, "Lift to lowest tilt"): after the ECLIPSE switch, all 12 ECLIPSE lasers and the stadium's centre deck lasers drew some targets below their window's Low (LaserHeadroom held beams only over the halo ellipse), and the span check darkened them (the Play named Stacks1-2, Walls4-6). Headroom now lifts a target so the beam's elevation is at least its window's Low, as it lifts targets to the clearance plane; items 21, 28 and 29 stand, and the span check stays as the backstop. Downward Booth and Walls sweeps run level or upward at their low point. ECLIPSE's Beams entry reads the stadium's Kit cone-refresh value (the director's call). Targets above High are a separate cause, under study.
31. **Beams aimed above High or past Pan** (the director's call, 2026-11-09, for the user to overrule; item 30 extended): a target outside its window on any side is held to the window's nearest edge (High and Pan as well as Low), so the beam stays lit at the window's edge rather than going dark. Kit's windows stay as derived; no re-derivation. A held beam slides along its window edge at each hold step, so it stays lit and keeps moving (item 19's limit on still beams stands). The slide per hold step is the hold step's shift times the fan's beam gap (Shapes HoldStep; the gap between adjacent fan beams, Fan.Spread / (FanBeams - 1)); roof beams don't slide, so they stay in their ring gap. A target that can't meet both the window and "non-roof beams end under the rig" (the stadium deck's far targets, Laser073-075) is pulled in along its line to the rig's underside, so the beam ends lit on the ring steel (item 8). The same rule pushes a target out along its line when it sits above High (near-vertical deck targets). Live before this, the stadium deck refused 16,476 beam samples above or past its span, and ECLIPSE refused a few (the Walls5/6 roll, the Booth1 converge).
32. **Meeting-point shapes after the hold** (b1's call, accepted by the director, for the user to overrule): in a star or converge, a laser whose target item 31's hold moves off the meeting point is left out of that shape, as item 25 leaves out clearance-lifted lasers.
33. **Thinned lasers take turns** (the user, 2026-11-09, "Take turns now"): when a venue-wide shape is thinned to fit a venue's beam cap (ECLIPSE's 24), the lasers it keeps rotate from shape to shape in a fixed order (no random draw, item 59), so every laser takes turns; the evenly spaced spread round the venue and the cap stay. Before this, ECLIPSE's thinning always kept Stacks1/2, Walls4 and Walls6 (about 870 full-fan samples a track each) while Walls5 drew 16 and Walls2 96.
