# Brief 57: patterns on the stadium's overhead LED rings

The user, 2026-11-09: "Feature request: overhead stadium LED rings should also have flashing firing patterns like
ECLIPSE. Right now it just fires together in unison".

Today (Workspace.README "Show look"): the 30 LED strip runs on the rings, the LED bars, the reveals and the rings'
underside lines take ECLIPSE's LED path (StadiumStrips over ClubRigLed.show). Every run follows one level, and each
accepted strobe or beat hit lifts every run together, so the rig reads as one unit. ECLIPSE's LED wall cycles patterns
across its panels (level bars, a wave crossing the wall, breathing).

## The user's answers (2026-11-09)

1. **Patterns** (multi-select; the user added the last two): chase around each ring (rings going opposite ways); a
   ring-to-ring ripple (inner ring first, then outward in turn and back); alternating segments (odd and even swapping
   each beat); a sector sweep (the rig's six sectors in turn around the bowl); unison hold; unison flash.
2. **With the music:** "Build in steps" (the rec), the same plan as the lasers (brief 55 item 18): calm parts get slow,
   dim chases; the groove gets patterns on the beat; build-ups go faster; the whole rig flashing together is an accent
   on drop hits.

## Binding

- The per-emitter flash limit (brief 55 items 6 and 7): each LED run at most 10 flashes a second; REDUCE MOTION shows
  no flashes (steady at LedPeak, as today).
- Colours stay the frame's accent in ColorSteps steps with white on a hit; Palette and Lighting are frozen.
- Patterns change on bar lines and use no random draw (brief 51 item 59's rule, applied here too).
- The rings' ripple motion (StadiumRings) is unchanged.

## Answer check

| Item | Owner | State |
|---|---|---|
| 1 the six patterns on the ring LED runs | lasers and rig builder (`studio/club`: StadiumStrips, ClubRigLed, SeoulRoom) | live (bb66ac75) |
| 2 patterns follow the energy steps | same | live (bb66ac75) |

## The builder's calls (b2, 2026-11-09, accepted by the director, for the user to overrule)

3. Patterns per step: calm, a chase (adjacent rings opposite ways) and the ripple, a step every 2 beats at LED_BASE; groove, alternate, sector sweep and chase on the beat at LED_PEAK; build, all four, speed doubling each build step up to the flash limit; drop, a unison hold then alternate, sweep and chase at twice a beat, each drop hit the unison flash. Patterns change every 2 bars on bar lines.
4. Unlit samples sit dim (LED_DIM), not black. A chase's lit arc is one sector and laps its ring in 4 steps. "Alternating" swaps whole sectors. A track with no logged analysis keeps today's wall pattern, warned once. Outside a drop, a hit lifts the bars and reveals but not the ring runs.
5. **Unison only as the accent** (the director's call, 2026-11-09, for the user to overrule; live after 4c59322a the rings were all-equal in 62.5% of samples on StadiumBigRoomHouseD 30 to 56 s): path-field room rows (aurora, drift, counter_rotation) paint every ring run alike, so a room row now wins the 30 ring runs only when the runs' means differ by more than FlatSpread; bars, walls and reveals keep the room's levels. The unison hold plays only in a drop stretch's first 2 bars, then the drop cycles alternate, sweep and chase without returning to hold. The ring flash limit uses FlashGuard.emitter (brief 55 items 6, 7 and 23).
