# Stadium show census AFTER (Play, MOONLIGHT), 2026-11-06

Measurements only. Same probes as the before run (`census-probes.luau`, last sampler variant with tick(), 0.5 s sample, 30 s per scene, 3 s settle, 6692 instances per scene, 400 cap, 500 stud radius), same stand (Stadium.Floor06 area, character at (1700, -1993, 265)). Before figures are from `docs/reviews/2026-11-06-stadium-gaps-census.md`.

## Setup
- Code: `ReplicatedStorage.DalbitSky.BuildVersion` reads "5310 e09cb73c" (the director's BuildVersion.txt was not updated; main 530a878c is 189 commits after e09cb73c). The live source has the 62aa8825 change (VenueColours.stripTint, StadiumStrips/VenueRigSession comments), so the place has at least 62aa8825. 530a878c's exact content (merges, numerics fingerprints) is not proven from the place.
- Same family count: 236 static families + 10 client-made = 246 families (before 246). 27 changed in at least one scene (before 27); 219 did not.
- Music: AudioPlayer Production.Sound's Track attribute: natural/hammer/supernova/orbit/rest ran on StadiumIgniteTheHorizon (TimePosition 64.8 to 228.8 s); the void scene had to be rerun alone (a laser probe forced other scenes over the first void sampling) and ran on StadiumVoltageEuphoria (72.8 to 102.9 s). Before: StadiumCelestialDance for all but a wrap. The track differs, so colour shares between runs are not like for like.
- Samples: 55 to 57 per scene over 30.2 to 30.4 s. Natural scene name: not measured (client cannot read it).
- Columns as before: c colour change share, p property change share, m moved share, lit share of samples, top = three most common lit colours (16-step buckets), wh = near-white share of lit samples.

## Headline (before -> after, white share of lit samples)
| family (count) | scene | before wh | after wh | after top colours |
|---|---|---|---|---|
| LedStrip# > Strip (247) | natural | 45% | 3% | (128,80,240)65% (240,16,48)30% |
| | hammer | 83% | 24% | (128,80,240)45% (240,16,48)29% (208,224,224)24% |
| | supernova | 2% | 5% | (240,16,48)51% (128,80,240)42% |
| | orbit | 77% | 0% | violet 52%, red 47% |
| | rest | 28% | 0% | red 71%, violet 28% |
| | void | 96% | 0% | violet 100% (c0 p0) |
| RingLines > Part (247) | all | constant white100, c0 p0 | c100 in 5 scenes (void c0): same colours as Strip row above | |

Other rows, white share of lit samples (before -> after):
- LedBar# > Lens (24) and Stadium Reveal# (180) and Tower lines (33): same series as Strip. Before: bar lens 44/84/0/72/28/96, Reveal 0 white in every scene, tower lines 35-39/80/0/66-70/21/96 (natural/hammer/supernova/orbit/rest/void). After: 3/24-26/5-7/0/0/0.
- RingLines > Part (247): before constant white100, c0 p0 in every scene; after it follows the strips exactly (c100 in five scenes, void c0), same colours and white shares as Strip.
- Tilt > Lens (72, head lens): before constant white100; after wh 3/0/12/0/0/0.
- Laser# > Beam (360): before lit 49/40/75/25/0/5 wh 29/100/0/100/-/96; after lit 44/40/80/40/0/20 wh 6/0/10/0/-/0 (natural/hammer/supernova/orbit/rest/void).
- StadiumCones Beam (400 sampled): before wh 73/63/70/70/76/-; after wh 7/0/12/0/0/- (lit 48/7/89/57/20/0).
- Wash# Lens/ClubPar (24 each): before c0 in hammer, supernova, orbit, rest; after c100 in natural, hammer, supernova, rest (orbit and void c0 p100); wh 0 both.
- Haze# ParticleEmitter (8): before c0 (void c100); after c100 in natural to rest, void c0.
- Laser aim sweep max/mean (deg): before 19.5/6.1, 11.6/3.0, 11.8/4.7, 3.8/0.6, 0.0/0.0, 7.3/0.2; after 66.8/35.0, 56.6/19.4, 60.0/40.0, 65.9/17.5, 66.5/6.9, 24.0/3.5 (natural, hammer, supernova, orbit, rest, void).

## Families that changed (27), after, per scene

Line format: scene c/p/m (%), lit (%), top colours, wh. m = moved share. mv = max move (studs), ang = max rotation (deg).

### Production
- LedStrip# > Strip (247), RingLines > Part (247), LedBar# > Lens (24), Stadium Reveal# Part (60) and Wedge (120), Towers house.*.corner_line/diagonal_line/ribbon/curve_line (33): the same colour sequence in every row. c100 in natural, hammer, supernova, orbit, rest; void c0 p0. p100 natural, hammer, supernova, rest; p0 orbit. lit100.
  natural violet(128,80,240)65% red(240,16,48)30% white 3%; hammer violet 45% red 29% white 24%; supernova red 51% violet 42% white 5%; orbit violet 52% red 47% white 0; rest red 71% violet 28% white 0; void violet 100% white 0.
- Tilt > Lens (72, head lens): natural c100 lit100 violet 40% red 34% blue(32,64,240)16% wh3, mv2.01 ang179.8; hammer c100 violet 61% red 38% wh0 mv0.49 ang36.3; supernova c100 red 44% violet 42% (224,224,224)12% mv1.96 ang177.9; orbit c0 blue(16,64,240)100% mv1.78 ang180.0; rest c100 blue 73% (160,32,112)17% mv0.63 ang32.1; void c0 p0 m0 (32,64,240)52% (64,64,240)36%.
- Tilt > ClubHead [SpotLight] (72): lit0 in every scene (before lit0). c100 p100 natural, hammer, supernova, rest; orbit c0 p100; void c0 p0 m0. Moves: natural ang179.9, hammer 36.3, supernova 178.3, orbit 180.0, rest 13.2, void 0.
- Tilt > Beam [Beam] (144, len 60): lit0 in all (before lit0). sweep max/mean: natural 107.5/67.5, hammer 22.8/6.9, supernova 103.6/88.7, orbit 91.5/68.8, rest 29.2/16.9 (before 0.0), void 0.0/0.0 (before 45.8/13.6, other track).
- Pan > YokeBar (72): ang natural 179.9, hammer 36.3, supernova 178.3, orbit 180.0, rest 23.1 (before 0.0), void 0.
- pylon > Head# (24 Attr models): m natural 100% ang149.8, hammer 50% ang13.5, supernova 100% ang125.8, orbit 100% ang94.3, rest 75% ang13.2 (before m0), void 0.
- ring > Head# (48): natural 100% ang179.8, hammer 56% ang34.1, supernova 100% ang178.3, orbit 100% ang180.0, rest 62% ang31.0 (before m0), void m0.
- Laser# > Beam (360, len 227 to 290): natural c80 p100 m0 lit44 violet 79% red 13% white 6%, sweep max 66.8 mean 35.0; hammer c40 p0 lit40 violet 59% red 40% wh0, sweep max 56.6 mean 19.4; supernova c80 p80 lit80 red 44% violet 44% white 10%, sweep max 60.0 mean 40.0; orbit c40 p0 lit40 violet 52% red 47% wh0, sweep max 65.9 mean 17.5; rest c20 p40 lit0 sweep max 66.5 mean 6.9 (before 0.0); void c0 p0 lit20 violet 100%, sweep max 24.0 mean 3.5. Before sweep max/mean: natural 19.5/6.1, hammer 11.6/3.0, supernova 11.8/4.7, orbit 3.8/0.6, rest 0.0/0.0, void 7.3/0.2.
- Wash# > Lens (24) and ClubPar (24): c100 p100 natural, hammer, supernova, rest; orbit c0 p100; void c0 p100; lit100 all; wh0. hammer violet 59% red 40%; supernova red 53% violet 46%; orbit blue 100%; rest (160,32,128)70% (96,64,240)28%; void (112,64,240)100%.
- Haze# > Haze [ParticleEmitter] (8): natural c100 p100 lit80 violet(144,80,240)61% red(240,32,64)38%; hammer c100 p100 lit100; supernova c100 p100 lit89 red 54%; orbit c100 lit92; rest c100 p100 lit89 red 78% (before p0 lit100, c0); void c0 p100 lit77 violet 100%.

### Towers (non-line)
- Gust_Detail_# > Lit (68), Needle_Detail_# > Lit (54), Needle_Recess_# > Lit (6), SkyGate_Detail_# > Lit (42), SkyGate_Recess_# > Lit (19): natural c0 (p 18-66%, lit 24-96%) (128,96,80); hammer c0; supernova c100 (128,96,80)92%; orbit c100 (144,112,80)63%; rest c100 (176,128,96)31%; void c0 (240,176,112)100%. White 0 everywhere. Before: constant (240,176,112) c0 in natural, hammer, supernova.

### Client-made
- StadiumCones Beam (400 of the family, len 58 to 83): natural c100 p100 m100 lit48 violet 71% blue 19% white 7% sweep max 179.9 mean 116.6; hammer c100 p100 lit7 violet 50% red 50% wh0 sweep max 41.1 mean 11.5; supernova c100 p100 lit89 red 44% violet 43% white 12% sweep max 179.9 mean 135.3; orbit c0 p100 lit57 blue(16,64,240)100% sweep 180.0/115.0; rest c100 p97 lit20 (160,32,112)71% violet(96,64,240)28% sweep max 172.3 mean 44.9 (before 0.0, p0); void c0 p0 lit0.
- StadiumHaze > StadiumHazePuffs (36): p100 every scene (before p0 in rest), white100.
- StadiumBlasts > Co#Jet (18): natural and hammer p100 lit5 white100 (before p0 lit0 in those scenes); the other scenes c0 p0 lit0 (before void p100 lit4). Confetti, BlastFogStream, BlastFogPuff: no row (not changed in any scene; before BlastFogPuff c100 natural).

## Run log

| scene | track | TimePosition (s) | samples | secs | instances |
|---|---|---|---|---|---|
| natural | StadiumIgniteTheHorizon | 64.8 to 95.2 | 55 | 30.4 | 6692 |
| hammer | StadiumIgniteTheHorizon | 98.2 to 128.5 | 57 | 30.4 | 6692 |
| supernova | StadiumIgniteTheHorizon | 131.6 to 162.0 | 56 | 30.4 | 6692 |
| orbit | StadiumIgniteTheHorizon | 165.0 to 195.5 | 57 | 30.5 | 6692 |
| rest | StadiumIgniteTheHorizon | 198.5 to 228.8 | 57 | 30.3 | 6692 |
| void (rerun alone) | StadiumVoltageEuphoria | 72.8 to 102.9 | 57 | 30.2 | 6692 |

The first void pass overlapped a separate laser probe that forced other scenes, so its data was discarded and void was rerun alone.

## Families that did not change in any scene (219)
The same 219 as before (count equal: 246 families, 27 changed). Production Head# > Display (72) stays constant near-white (222,228,236, Neon, Transparency 0); Laser# > Lens (72), Columns (24), perimeter_monitor and rig_sensor lenses, LedBar# > ClubStrobe (lit0), Wash# > YokeBar (24 lit0) and the Attr models drum > Wash#, pylon > Haze#/Laser#/Speaker#, ring > Laser#/LedBar#/Speaker# did not change in any scene in the after run. Stadium Counter#, Drum#, Concourse#, Roof, Below, other Towers rows unchanged. Client-made BlastFogPuff, ConfettiAccent/White, Haze# parts, Reveal# parts and StadiumHazeCell: unchanged in the forced-scene sweep (the blasts forced separately below).
Note: Pan > YokeBar (72) and the Head# Attr models moved in the after run in every scene but void; before they moved in every scene but rest.

## Not measured
Natural scene name (client cannot read it); ParticleEmitter burst emits (Emit calls); beam colour is the first keypoint only; the row-by-row list of 219 constant families is not repeated.
