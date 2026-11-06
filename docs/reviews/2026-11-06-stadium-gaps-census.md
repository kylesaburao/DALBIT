# Stadium show census (Play, MOONLIGHT), 2026-11-06

Measurements only. Not committed.

## Setup and method

- Place: MOONLIGHT (placeId 104997607967276), one Play run, Client datamodel sampling. Rojo sha in the place: ReplicatedStorage.DalbitSky.BuildVersion = "5310 e09cb73c".
- Stadium centre: the Stage model's centre is world (1700, -1994, 200); the Stadium is built near y = -2000. Player stood on Stadium.Floor06 at world (1700, -1996, 265). Plan (1700, -250) is a Lawn1 part outside the bowl, so the bowl floor was used.
- Music: AudioPlayer Production.Sound.StadiumBigRoomHouseD, IsPlaying true. Its Track attribute read StadiumOverdriveRave at the start (TimePosition 69 s) and StadiumCelestialDance during the census (natural 71.7 to 102.1 s). The void run crossed a track wrap (TimePosition 238.0 s then 29.2 s).
- Natural scene: the client cannot read the current scene name (the rig carries only ShowVenue and the forced ShowScene), so the natural scene name is NOT MEASURED.
- Forced scene: client-side `ShowScene` attribute on Production.Rig (ShowVenue hanmadang), lowercase ids "hammer", "supernova", "orbit", "rest", "void" (Kit's scene list: Baseline, Rest, Nocturne, Orbit, Tidal, Hypnosis, Machine, Hammer, Fracture, Convergence, Void, Bloom, Ignition, Supernova, Afterglow, Counterpoint, Finale). 3 s settle after forcing, then 30 s sampling per scene, back to back: natural, hammer, supernova, orbit, rest, void.
- Sampling: 56 to 57 samples per scene over 30.0 to 30.5 s (about 1.9 Hz, not 2 Hz). 6692 instances per scene (6052 static plus client-made).
- Cap: at most 400 per family. Only StadiumCones | Beam hit the cap (400 of 1296 sampled, evenly spaced in order). Every other family was fully sampled (largest static family 378).
- Census roots: Workspace.DalbitSeoul Stadium, Production, Roof, Towers, Below (within 500 studs of (1700, -1994, 200)) plus Workspace.StadiumCones, StadiumHaze, StadiumBlasts, ClubBlasts. Not in the client census: HanmadangCrowd, DalbitDistrict, DalbitLifts (server counts below), Terrain.
- Family key: root | nearest Model-or-Folder name (digits as #) > instance name (digits as #) [ClassName]. 246 families (236 static, 10 client-made).
- Included: BaseParts that are Neon or whose name contains strip, lens, glow, reveal, wash, led, bar or haze (many non-Neon parts match), or with ShowDomain/ShowFixture/FixtureFamily; every Beam, Light, ParticleEmitter, Trail, Sound, AudioPlayer; other instances with those attributes (kind Attr: only the Model pivot and the attributes are read). Sound and AudioPlayer were only counted when parented to a part or attachment, so Production.Sound's AudioPlayer (parented to a Model) is NOT in the table; no Trail was in range.
- Columns. c = share of instances whose Color changed between consecutive samples. p = share whose Transparency, Enabled, Brightness, Range, Rate or LightEmission changed. m = share that moved more than 0.05 stud or rotated more than 0.5 deg from their first sample of the scene. mv = max move (studs). ang = max rotation (deg). lit = share of samples lit. Lit means: Part Transparency below 0.9 and max colour channel above 0.12; Beam Enabled, Brightness above 0 and min Transparency below 0.95; Light Enabled and Brightness above 0.01; Emitter Enabled and Rate above 0; Trail Enabled. top = three most common lit colours, in 16-step buckets of 0-255 RGB. wh = share of lit samples near white (min channel at least 0.8 and max minus min at most 0.12). Beams: sweep = max angle of the aim (Attachment0 to Attachment1) from its first direction in the scene; mean = per-beam mean of that; len = mean length.
- Not measured: ParticleEmitter burst emits (Emit calls); only Enabled and Rate are visible. Beam colour is the first keypoint only.

Scene run log:

| scene | track | TimePosition (s) | samples | secs | instances |
|---|---|---|---|---|---|
| natural | StadiumCelestialDance | 71.7 to 102.1 | 56 | 30.3 | 6692 |
| hammer | StadiumCelestialDance | 105.1 to 135.1 | 56 | 30.0 | 6692 |
| supernova | StadiumCelestialDance | 138.1 to 168.2 | 56 | 30.1 | 6692 |
| orbit | StadiumCelestialDance | 171.2 to 201.7 | 57 | 30.5 | 6692 |
| rest | StadiumCelestialDance | 204.7 to 235.0 | 57 | 30.3 | 6692 |
| void | StadiumCelestialDance | 238.0 to 29.2 (wrapped) | 57 | 30.1 | 6692 |

Summary: of 246 families, 27 changed something in at least one scene; 219 changed nothing in any scene.

## Families that changed (27), per scene

### Production (the rig)

Production | LedStrip# > Strip [Part] (247)
- natural c100 p100 m0 lit100 top (208,224,224)40% (160,112,240)33% (160,128,240)7% white45%
- hammer c100 p100 lit100 top (208,224,224)80% (160,112,240)5% (192,192,224)3% white83%
- supernova c100 p100 lit100 top (160,112,240)66% (160,128,240)12% (160,144,240)6% white2%
- orbit c100 p0 lit100 top (208,224,224)68% (208,208,224)9% (160,112,240)5% white77%
- rest c100 p0 lit100 top (208,208,224)16% (160,112,240)16% (160,128,240)14% white28%
- void c100 p100 lit100 top (208,224,224)96% (240,16,48)4% white96%

Production | LedBar# > Lens [Part] (24)
- natural c100 p100 lit100 top (208,224,224)38% (160,112,240)33% white44%
- hammer c100 p100 top (208,224,224)81% white84%; supernova c100 p100 top (160,112,240)64% white0%
- orbit c100 p0 top (208,224,224)60% white72%; rest c100 p0 top (208,208,224)16% (160,112,240)16% white28%
- void c100 p100 top (208,224,224)96% (240,16,48)4% white96%

Production | Wash# > Lens [Part] (24), and Production | Wash# > ClubPar [SpotLight] (24, same colours, lit100 all scenes)
- natural c100 p100 top (128,80,240)46% (16,64,240)39% (32,64,240)14% white0
- hammer c0 p100 top (128,80,240)100%; supernova c0 p100 top (128,80,240)100%; orbit c0 p100 top (16,64,240)100%; rest c0 p0 top (96,64,240)100%
- void c100 p100 top (112,64,240)58% (208,32,80)37% (240,16,48)4%
- (ClubPar: c0 p100 hammer, c0 p100 supernova, c0 p100 orbit, c0 p0 rest, as Lens.)

Production | Tilt > ClubHead [SpotLight] (72): lit0 in every scene. natural c71 p100 m100 mv2.29 ang179.9; hammer c79 p100 m97 mv0.64 ang37.3; supernova c75 p100 m100 mv1.92 ang178.3; orbit c74 p100 m100 mv1.78 ang180.0; rest c14 p0 m0; void c14 p22 m96 mv0.95 ang179.1.

Production | Tilt > Lens [Part] (72): c0 p0, lit100, constant (208,224,224) white100 in every scene. m100 mv2.29 ang179.9 natural; m97 mv0.64 ang37.3 hammer; m100 mv1.92 ang178.8 supernova; m100 mv1.78 ang180.0 orbit; m0 rest; m96 mv0.95 ang179.1 void.

Production | Pan > YokeBar [Part] (72): c0 p0 lit0; ang 179.9 natural, 37.2 hammer, 178.8 supernova, 180.0 orbit, 0.0 rest, 179.1 void; mv0.00.

Production | Tilt > Beam [Beam] (144, len 60.0): lit0 in every scene. natural c71 m100 ang179.9 sweep max 133.6 mean 89.3; hammer c79 m97 ang37.3 sweep 29.9 mean 4.5; supernova c75 m100 sweep 100.7 mean 89.0; orbit c74 m100 sweep 91.4 mean 69.4; rest c14 m0 sweep 0.0; void c14 m96 sweep 45.8 mean 13.6. p0 everywhere.

Production | Laser# > Beam [Beam] (360, len about 240)
- natural c75 p75 m0 lit49 top (128,80,240)71% (208,224,224)29% white29% sweep max 19.5 mean 6.1
- hammer c0 p0 lit40 top (208,224,224)100% white100% sweep max 11.6 mean 3.0
- supernova c0 p75 lit75 top (128,80,240)100% white0% sweep max 11.8 mean 4.7
- orbit c0 p0 lit25 top (208,224,224)100% white100% sweep max 3.8 mean 0.6
- rest c0 p0 lit0 sweep 0.0
- void c5 p10 lit5 top (208,224,224)96% (240,16,48)4% white96% sweep max 7.3 mean 0.2

Production | pylon > Head# [Model] (24, Attr): m100 mv0.74 ang176.7 natural; m46 mv0.10 ang5.6 hammer; m100 mv0.55 ang164.6 supernova; m100 mv0.62 ang93.6 orbit; m0 rest; m42 mv0.12 ang12.1 void.

Production | ring > Head# [Model] (48, Attr): m100 mv0.61 ang179.9 natural; m38 mv0.11 ang21.0 hammer; m100 mv0.53 ang178.8 supernova; m100 mv0.61 ang180.0 orbit; m0 rest; m73 mv0.50 ang141.8 void.

Production | Haze# > Haze [ParticleEmitter] (8): c0; p100 in all scenes except rest (p0); lit natural 82, hammer 96, supernova 45, orbit 28, rest 100, void 93; colour (144,80,240) 100%, white0; void c100, adding (240,32,64) 42%.

### Stadium

Stadium | Reveal# > Part [Part] (60) and Reveal# > Wedge [WedgePart] (120), identical behaviour: c100 every scene; p100 natural, hammer, supernova, void, p0 orbit, rest; lit100; white0; m0. Colours: natural (128,96,80)39% (128,80,192)33%; hammer (128,96,80)81%; supernova (128,80,192)64% (128,80,176)21%; orbit (128,96,80)68%; rest (128,80,176)23% (128,96,80)21% (128,80,192)16%; void (128,96,80)77% (240,16,48)4%.

### Towers

house.Gust.diagonal_line.# (7), house.Gust.corner_line.# (7), house.SkyGate.curve_line.# (10), house.Needle.ribbon.# (9), all [Part]: c100 every scene; p100 natural, hammer, supernova, void, p0 orbit, rest; lit100; m0. White share: natural 35 to 39%, hammer 80 to 81%, supernova 0%, orbit 66 to 70%, rest 21%, void 96% (top (224,240,240) 96%, (240,16,48) 4%).

Gust_Detail_# > Lit (68), Needle_Detail_# > Lit (54), SkyGate_Detail_# > Lit (42), SkyGate_Recess_# > Lit (19), Needle_Recess_# > Lit (6), all [Part]: constant (240,176,112) lit100 c0 in natural, hammer, supernova; c100 in orbit (still (240,176,112)), rest ((208,160,96)26% (224,160,112)25% (224,176,112)23%) and void ((192,144,96)63% (208,160,96)19% (176,144,96)11%); p0; m0; white0.

### Client-made folders

StadiumCones | Beam [Beam] (400 sampled of 1296, len about 62 to 79)
- natural c55 p100 m100 mv357.4 ang179.8 lit77 top (224,224,224)73% (128,80,240)13% (16,64,240)12% white73% sweep max 180.0 mean 135.8
- hammer c64 p97 m100 mv108.9 ang35.4 lit7 top (224,224,224)63% (128,80,240)37% white63% sweep max 35.5 mean 8.3
- supernova c64 p100 m100 mv377.1 ang179.1 lit90 top (224,224,224)70% (128,80,240)30% white70% sweep max 180.0 mean 144.4
- orbit c78 p100 m100 mv308.4 ang180.0 lit59 top (224,224,224)70% (16,64,240)30% white70% sweep max 180.0 mean 116.1
- rest c14 p0 m0 lit12 top (224,224,224)76% (96,64,240)24% white76% sweep 0.0
- void c14 p18 m39 mv134.9 ang158.8 lit0 sweep max 160.1 mean 9.9
- The folder also holds 72 Parts named Pool (not in the census: not Neon, name not matched) and 72 named Head#. Queried once during hammer: all 72 Pool parts Transparency 1.0, Size 0.05.

StadiumHaze | StadiumHazePuffs [ParticleEmitter] (36): c0; p100 in natural, hammer, supernova, orbit, void and p0 in rest; lit100; colour (208,224,224) 100%, white100.

StadiumBlasts | Co#Jet [ParticleEmitter] (18): c0 p0 lit0 in natural, hammer, supernova, orbit, rest; void p100 lit4, top (208,224,224) white100.

StadiumBlasts | BlastFogPuff [ParticleEmitter] (18): c100 p0 lit0 in natural; c0 p0 lit0 in every forced scene.

## Families that changed nothing in any scene (219)

Production (constant): Head# > Display [Part] 72, Laser# > Lens [Part] 72, RingLines > Part [Part] 247, Columns > Part 24, experience.perimeter_monitor.# > Lens 24, experience.rig_sensor.# > Lens 12: all lit100, (208,224,224) or (224,240,240), white100. LedBar# > ClubStrobe [SurfaceLight] 24: lit0. Wash# > YokeBar [Part] 24: lit0. Attr models, pivot and attributes unchanged: drum > Wash#, pylon > Haze#, pylon > Laser#, pylon > Speaker#, ring > Laser#, ring > LedBar#, ring > Speaker# (24, 8, 48, 64, 24, 24, 60).

Stadium (lit100, constant): Arrival > LobbyCeiling [SurfaceLight] 1 (240,192,128); Arrival > Part 2; Concourse# > Part 120; Concourse# > Soffit [SurfaceLight] 24 (240,192,128); Counter# > Part 30 (208,224,224) white100; Counter# > TaskLight# [Part] 40; Drum# > Part 235 and Drum# > Wedge 52 (128,96,80).

Client-made, lit0 in every scene: StadiumBlasts BlastFogStream [ParticleEmitter] 18, ConfettiAccent 48, ConfettiWhite 48, Haze# [Part] 8, Reveal# [Part] 10; StadiumHaze > StadiumHazeCell [Part] 36.

Roof (lit100, constant, lights (240,192,128), parts (128,96,80)): RoofMouth{GustSkyGate, NeedleGust, SkyGateNeedle} > GardenUplight [SpotLight] 18/17/18, Part 48 each, Soffit [SurfaceLight] 12 each; RoofSpineLights{Gust, Needle, SkyGate} > GardenUplight 22 each; RoofTowerEdge{Gust, Needle, SkyGate} > GardenUplight 6/6/8.

Towers (lit100, constant): LiftLobby > LiftDoorSpot [SpotLight] 12, LiftHallSlot 24; Needle_Recess_# > Wedge 192; Ring > Part 52, Ring > Wedge 78; RoofSeat > Wedge 378, RoofSeat_# > Wedge 18; Seating > BollardLens 30, GardenBollard [PointLight] 30; Shell > Cove [SurfaceLight] 44, CoveGlow 44, CoveLedge [Part] 44 and [WedgePart] 56 (144,144,144), Part 21, ShopDown [SurfaceLight] 21; SkyGate_Recess_# > Wedge 180.

Below (lit100, constant, about 130 families): SurfaceLights HwaWalkDown, HwaDown, Cove (240,192,128) and Parts (128,96,80) per room and passage (counts 1 to 37 each); Led [SurfaceLight] (208,224,224) on stairs (Arrival stair D, Concourse stair A/B/C, Lobby stair A/B/C, North-east service stair, Stage spiral, Stair L#-L# A and C); WallFit > Panel [SurfaceLight] 16; Fit parts (208,224,224): Data roomFit# 320, Comms roomFit# 100, HV switch roomFit# 66, Fit > Part 53 (white58), WallFit > Part 93 (white52), Chiller plantFit# 12, Pump roomFit# 9, Generator roomFit# 3, Water tanksFit# 2; StagePit > Part 14 (32,160,80). Row by row list is not reproduced here.

## Lists

A) Never changed in any scene: the 219 above. In the stadium itself: Production Head# > Display (72), Laser# > Lens (72), RingLines (247), Columns (24), perimeter_monitor Lens (24), rig_sensor Lens (12), all constant near-white; LedBar# > ClubStrobe (24, lit0); Wash# > YokeBar (24, lit0); the Attr models drum > Wash#, pylon > Haze#/Laser#/Speaker#, ring > Laser#/LedBar#/Speaker#; Stadium Counter#, Drum#, Concourse#; client-made BlastFogStream, ConfettiAccent, ConfettiWhite, Blasts Haze# and Reveal# parts, StadiumHazeCell (lit0 throughout).

B) Changed only in Transparency/Enabled/Rate and stay white: StadiumHaze > StadiumHazePuffs (36; p100 in 5 scenes, (208,224,224) white100); StadiumBlasts > Co#Jet (18; p100 only in void, lit4, white100). No Part family changed Transparency without also changing Color.

C) Meant to move, under 10 degrees:
- Production | Laser# > Beam (360): max aim sweep 19.5 natural, 11.6 hammer, 11.8 supernova, 3.8 orbit, 0.0 rest, 7.3 void; per-beam mean 6.1, 3.0, 4.7, 0.6, 0.0, 0.2. Laser# > Lens parts and the pylon/ring Laser# models do not move in any scene.
- Production | pylon > Head# (24): max rotation 5.6 in hammer (12.1 void).
- Production | Tilt > Beam (144) in hammer: sweep mean 4.5 (max 29.9); StadiumCones | Beam in hammer: sweep mean 8.3 (max 35.5).
- In rest every moving family reads ang 0.0 (heads, tilt, pan, beams).

## Server-side census (what client sampling cannot see)

Server datamodel in Play, same filter and radius:
- 236 families and 6052 instances in the five DalbitSeoul roots, the same counts as the client's static scan (no server-only or unstreamed extras in range at that time).
- StadiumCones, StadiumHaze, StadiumBlasts, ClubBlasts exist only on the client.
- Other Workspace folders in range with matching instances: DalbitDistrict PointLight 5, SpotLight 5, Neon part 10; DalbitLifts SurfaceLight 10, AudioPlayer 20, Neon part 169; HanmadangCrowd PointLight 30, Neon part 60. Not sampled over time.
- The server holds no ShowScene, so there was no server-side time sampling.

## Captures (docs/46-captures/, git-ignored)

Camera (via screen_capture) at (1700, -1991, 265), floor eye height. Three views per scene: stage (look at (1700, -1985, 200)), floor toward the nearest Pool part (look at (1598.6, -1999.9, 212.5); Pool parts are Transparency 1, so no pool is visible), rig up (look at (1700, -1960, 200)). Taken 4 s after forcing.
- census-hammer-1-stage.jpg, census-hammer-2-floor.jpg, census-hammer-3-rig.jpg: dark stage cylinder, white laser lines across the ceiling, black floor with white stripe markings.
- census-supernova-1-stage.jpg, census-supernova-2-floor.jpg, census-supernova-3-rig.jpg: view washed to near white, violet cone patches over stage and floor.
- census-rest-1-stage.jpg, census-rest-2-floor.jpg, census-rest-3-rig.jpg: dim purple haze, white dashed ring lines on the rig, no lasers, faint violet beams.

## Console (Client, whole run)

- RoomBlasts: Families.Blasts is on but no event source is wired, today's peaks: 3
- ClubBlastsWire: no venue show session runs for ECLIPSE (today's peak blasts): 1
- StadiumStrips: 1 of 49 LED fixtures have no part yet (not streamed in, or built with none) (house.stage.platform_reveal.ring): 1
- ClubShake: no AudioPlayer streamed in: no shake (hanmadang): 1
- No Venue, Room-error or Stadium errors beyond those.
- Probe lines, not from the game: "SeoulPlan is not a valid member of Folder ReplicatedStorage.DalbitShared" (my probe), "AssistantCommand:205: attempt to modify a readonly table" (my first sampler thread, ended on purpose).
