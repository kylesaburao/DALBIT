# b3-stadium-crowd: the stadium's crowd, DJs and player show features

- **Area:** on the shared per-venue path, the stadium's crowd and DJs (`studio/club`: `VenueStage`, `VenueDance`, `VenueFloor`,
  `VenueConfig`, `VenueSignals`, `DanceStint`, `ClubCrowdThrow`, `DjMix`), the per-venue clients (`client/`: `VenueHere`,
  `VenueHereRules`, `VenueSets`, `VenueMusic`, `DanceHudVenue`, `DjGearVenue`, `DjGearConfig`, `DjHandsUp`, `DjScreens`,
  `DjScreenLevels`, `ClubShake`, `DanceBounce`), `MoonVenueEvents` and the stadium's weather sound rule. The club builder owns
  ECLIPSE's show and the renderers (`VenueRigSession`, `RaveRigSession`, `VenueAt`, Kit's `hanmadang` Beams and Blasts): check with it
  before touching those. ECLIPSE stays identical on every shared path.
- **Peers:** the director `main`. Current holder b12. Club and rig b9 `a20906e0e0e81fcf7`, lasers b5 `ae60eb3904fabae8f`, renderer b4 `aa99d600e14a0e1ba`, rings b8 `a99118af520abc45f`.
- **Test place:** TestPlace2 (placeId 72231162201649), Rojo-served on 34873; the director moves its checkout.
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

## Second Play pass (b12, TestPlace2 on 81a92085; runs A to D by new Sonnet playtests; reports `scratchpad/b12/play{A,B,C,D}.md`, recipe `scratchpad/b12/recipe.md`, ephemeral)

**How to run these** (the recipe's lessons, all seen in Play):
- Seek only through `SoundSync:SetAttribute("Seek_Hanmadang"|"Seek_Eclipse", t)`. A `TimePosition` write splits the client's clock from the server's `TrackStart`: last pass's Jump at +5.7 s was that. Through the attribute, clocks agree within 0.05 and Jump lands +0.08 to +0.19.
- `screen_capture` ignores a client Scriptable camera: pass `camera_position` and `look_at_position`.
- Lit laser = any `Beam.Enabled` on its `Lens`; the rig's 504 beams include heads'.
- ECLIPSE has no `ShowRig` tag and its music is an AudioPlayer: `workspace.Dalbit.Building.Lower.Eclipse.Rig`, `workspace.Dalbit.Building.Sound.Sound_Eclipse.MusicEclipse`. Atomic rig: wait near it.
- The Settings row toggles by mouse at x772.8, y486, not by instance path.
- Cuts come only at a shape change inside a shapes span, never at a fire/shape hand-over. Whole-rig bursts inside shapes are exempt, so Legendary has none; PeakTime 239.42-240.33 and BigRoom 27.63-28.48, 99.65-100.50 have one.

**Passed:**
- Items 62, 64, 72 on PeakTime: phrases take turns, cut 93.10, refire 93.615 white, beams on columns (median 0.9 studs), reduce motion steady.
- Item 65: 0 of 4494 beams under the wall top.
- b4's strobes (at most 9 in a sliding second), forced baseline 133.883-136.613.
- Jump against peaks. DjgLoad: Hina right 1.63, left 4.36, root 6.10; headliner right 1.84, left 4.29, stand 5.3: about the same, so it closes as the animation's limit.

**Open from it:**
1. ECLIPSE STROBE BURST reads 3.0 a lens a second against 10, lockstep, Cue Strobe throughout; with b5. Lead: `rampGap`.
2. Item 71: full-firing capture, mirrored crossings and rapid-firing counts get retaken at 1 beam (the user's choice) after the director's TestPlace2 move, same camera [1913,-1968,240], look [1500,-1950,200]. A burst capture needs a lit frame: lit alternates 72 and 0.
3. Pool: both quad ends turned 90 about X give a soft wash; as built a straight-edged band; with b9.
4. A white-violet blob over the stage at BigRoom's peak, `docs/46-captures/b12b-burst.jpg` (ephemeral); song time not pinned; with b9.
5. Moment's aim shape: pool positions read scattered, no movement; with b4, not a proven failure.
6. Not checked: ECLIPSE blast (`Emit` isn't readable), early panel close, one-pill count, portrait, crowd throws on a peak, sticks against every peak (4 at +0.59 on 99.64, none on 133.93), bounce's per-phase curve, stadium VISIT +25.
7. The shove walks back to about 2 studs, not 0 (`SpotReach`).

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
