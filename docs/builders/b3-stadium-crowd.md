# b3-stadium-crowd: the stadium's crowd, DJs and player show features

- **Area:** on the shared per-venue path, the stadium's crowd and DJs (`studio/club`: `VenueStage`, `VenueDance`, `VenueFloor`,
  `VenueConfig`, `VenueSignals`, `DanceStint`, `ClubCrowdThrow`, `DjMix`), the per-venue clients (`client/`: `VenueHere`,
  `VenueHereRules`, `VenueSets`, `VenueMusic`, `DanceHudVenue`, `DjGearVenue`, `DjGearConfig`, `DjHandsUp`, `DjScreens`,
  `DjScreenLevels`, `ClubShake`, `DanceBounce`), `MoonVenueEvents` and the stadium's weather sound rule. The club builder owns
  ECLIPSE's show and the renderers (`VenueRigSession`, `RaveRigSession`, `VenueAt`, Kit's `hanmadang` Beams and Blasts): check with it
  before touching those. ECLIPSE stays identical on every shared path.
- **Peers:** the director `main`. Club builder b2 `ab9dbbf1b79fdefbc`. b4 `aa99d600e14a0e1ba` (the one-renderer identity proof).
- **Test place:** none. Offline, then Play in MOONLIGHT through the director.
- **Landing:** every merge goes through a script that merges main, runs the slice's suites, `code_quality_test.py --rebaseline`
  and numerics `--check`, and pushes only if all pass. A generated numerics conflict takes either side and regenerates. A wait on a
  numerics-and-suites log must key on the suites' own end line: `DONE scene numerics` isn't the end.

## Live on main, not yet Play-tested except where noted

| Sha | What |
|---|---|
| dc7a9325 | `HanmadangLife`, `ClubBeatPlace` per venue, `VenueHere`, hanmadang `Beat` switches on |
| 87751886 | Item 40: crowd and DJs on one `ClubDance` controller on the venue's beat (Play: PASS, below) |
| 3ce38df1, fec51d93 | Item 42: shake, bounce, player dancing, HUD, headliner's hands-up (Play: partial, below) |
| bd29cf00 | Item 45: THROW and the HUD disc's breath in the stadium |
| 02f5156a | Hype DJs' line and `DjRole` |
| a45229e3 | One reader of a venue's Config name; README section 14 |
| 4808c158 | Item 53: gear acts per venue, headliner at its counter |
| d17244cf | Item 53: drift, push-back, crowd throws |
| c0c3c9fd | Item 55: DJ screens' meter and waveform, both venues |
| 31279493, d9fbcf57 | Item 54: roof dry zone in weather sound, EVENTS tab, VISIT area, own `Families`, MOON disc |
| 01561188, c4fdbfe6, 5c491017 | Item 44 wording, answer 149 cleanup, item 48 |
| 4f99d59c | Finding 9: rave suite split into five parts, 97 tests |

Play on c230b6fd (MOONLIGHT): drop check 23 of 26 dancers changed at the peak tick; after a seek all within 0.03 beat by +15 s, 10 of
30 at 0.25 to 0.5 at +5 s (the lock nudges, ECLIPSE's rule; left). Player dance phase error -0.010 beat. 3 NpcWalk Stuck lines at radius
47-49 on the stadium floor, no solid near them: likely dancers blocking walkers at 4-stud spacing; left for density.

## TestPlace2 batch on 053bfb12 (plan 238d4862ad48; reports `scratchpad/b3/play3a.md`, `play3c1.md`, `play3c2.md`, `play3c3.md`, ephemeral)

Seen: spread at Full r 53-195, nearest other median 18.6; laptop 0.0000 past the brass edge on all 10 stations, chain counter top, riser
legs, plate, base; rings' halves one sample; hype lines never name ECLIPSE; screens show within 60 studs, gone at 61; event disc 3.21 s
off, 1.61 s on, level reacts through `SkySync.Request("VenueEvent", "hanmadang On")`; pairs 4 in 180 s at Full, 0 at Low; music plays in
both venues. Writing `Setting_hanmadang` or `Event_hanmadang` directly doesn't resolve the level: use the sky's request.

Warnings printed while the character is at spawn are warn-once startup states (`RigStadium`, `ClubShake`, `DjGear`, `DanceBounce`,
`ClubBlastsWire`): the stadium's player streams to the client only near it.

## Open from that batch

1. **Peaks don't line up, needs a cause:** on BigRoomHouseD the cue map's 99.64 drew hype Jump, hands-up and sticks at about 105.3 (5.7 s
   later); on PeakTimeTechno a natural pass over 224.63 and 239.4 drew no Jump and no strobe through 243.8, while strobes pulsed at
   213.81-218.79 and 233.92. A 27.62 peak was +0.35 s and MOONLIGHT's 330.50 +0.05 s. Compare the server's `VenueDance` follower with
   `ClubBeat`'s track events and the cue map. b4 holds strobes (a) and baseline (c) and is probing offline.
   b4's offline windows for `StadiumBigRoomHouseD` (print `Kit.House.ReduceMotion` and the staff cue state first, sample every frame): baseline
   lasers lit 133.83-136.67 only; on `StadiumRave` forced baseline lights about 29.65-123.25; a moment: seek to about 97, heads' moment
   99.2-116.8, lit from 99.64; the room's flash 103.07-103.18 today; the drop's strobes 99.65-101.65 and 133.93-135.93 wait on b4's fix.
2. `DjgLoad` from the headliner: closest hand 2.10 studs to the trackpad, left 4.42, stand 5.3. Hina's `DjgLoad` didn't run in 6 min, so
   the compare isn't established: her other acts come 4.04-4.72 from that point, root 6.10. Close as the animation's limit if about the
   same; if not, a laptop move goes to the director.
3. Not established: crowd throws on a peak; bounce's per-phase curve (dip 0.0798 vs depth 0.08 on one clean dancer); stadium VISIT +25.
4. Second pass waits on the director's next TestPlace2 move: items 71, 62, 64, 72, 73's flash stop, and b6's near-white cones capture
   (`a00416a562bc87366`). b5's item 61 parts 2 (per-second peak) and 3 (early close) and 4 (portrait) weren't established; b4's (b) and
   (d) not run; (d) stays not checked by b4's word.
5. The pool (b9's): quad T 0.69-0.95 at capture gave no visible pool from 40 above; captures in `scratchpad/b9/pool-captures/`; step 2 not run.
6. The shove walks back to about 2 studs, not 0 (`SpotReach`).

## Open

- Item 57 is live (main 911c47de, plan 78a322841ac1). Items 67 and 68 are in candidate `origin/b8-rings` 053bfb12, in TestPlace2, unsaved;
  they merge only at the writer's turn, because the DJs read `Stand` from the plan. Item 70 is on main c00692fa: crowd over r 52-196,
  spacing 12 to 40, pods, `DriftRoom` 10.
- Finding 9's cache: dropped as optional (one part measured about 0.2%).
- Filed as brief item 58: stadium sticks keep their own colour outside ECLIPSE's box (b2's item 51); `MaxOnFloor` 30 shared across
  venues; no per-area VISIT label anywhere; screens take Kit.Display's colours, not the accent; `facade_recess` splits at its next edit;
  `VenueStage` is near the 1,000-line split; other PROVISIONAL stand-ins in `seoul_roof`, `seoul_roof_fit`, `seoul_stadium`.
- Worktrees `../k-bbq-roblox-b3-{a,crowd,shake,dance,words,throw,hype,fold,gear,drift,small,screens,leftovers,item48,rave,rave-land,area}`
  can go once their branches are on main.
