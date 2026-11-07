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

## Next Play list (one run, once the rebuild is live)

DJ drop move at a natural peak; hands-up timed against a peak; bounce by A/B (Root Transform Y by beat phase, DanceBounce on then
disabled); a stadium throw and the HUD's breath; drift, push-back and crowd throws; gear acts in both venues, including ECLIPSE's drop
tick through `DjMix`; screens in both venues; the console's laptop, headphones and front light; roof thunder and steps, EVENTS tab, MOON
disc, VISIT stamp; each Stuck line's bodies-within count.

## Open

- Item 68, held for a rebuild: branch `b3-laptop`, worktree `../k-bbq-roblox-b3-laptop`. The laptop and stand sit on the counter; the
  DJ stand ring moves about 1.13 studs out (`djStandR`). It merges only at the writer's turn, because the DJs read `Stand` from the plan.
- Item 57 is live (main 911c47de, plan version 78a322841ac1). Item 70 is on main c00692fa: crowd over r 52-196, spacing 12 to 40, pods,
  `DriftRoom` 10; not Play-tested. The next Play also reads its walks and look, pairs at Low (a miss is silent), `Event_hanmadang` on and
  off with the disc's period, WEATHER with the panel open, VISIT, ECLIPSE screens, "Hands up, STADIUM" (f047095c) and the nearest body
  at a Stuck line (6844659f makes the count true).
- Finding 9's cache: dropped as optional (one part measured about 0.2%).
- Filed as brief item 58: stadium sticks keep their own colour outside ECLIPSE's box (b2's item 51); `MaxOnFloor` 30 shared across
  venues; no per-area VISIT label anywhere; screens take Kit.Display's colours, not the accent; `facade_recess` splits at its next edit;
  `VenueStage` is near the 1,000-line split; other PROVISIONAL stand-ins in `seoul_roof`, `seoul_roof_fit`, `seoul_stadium`.
- Worktrees `../k-bbq-roblox-b3-{a,crowd,shake,dance,words,throw,hype,fold,gear,drift,small,screens,leftovers,item48,rave,rave-land,area}`
  can go once their branches are on main.
