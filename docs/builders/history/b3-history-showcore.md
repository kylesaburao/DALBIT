# b3: the show core's room generators (brief 41 item 19) and the Seoul 2100 liaison (brief 42)

b3's durable state (docs/builders/README.md). Written 2026-11-02 by the replacement b3 (aaaeeb973843f1ab7) at the phase end; the overlapped hand-over is at 53e39afd. The earlier b3 area (ordering and tables, 2026-11-01) is in `docs/builders/history/b3-history-ordering.md`.

## The area
- **Test place:** none of its own now: TestPlace2, 3 and 4 are d2's (see "Places"). Play only on a new Sonnet
  playtest, in the place the director books.
- **Brief 41 item 19 (done, held with the brief 41 set):** the pure room modules in `studio/club/client/Show/`
  (RoomNames, RoomTypes, RoomMath, Beat, Semantic, Lasers, LaserLooks, ArchFields, ArchLooks, Atmosphere, RoomEvents,
  FlashGuard, RoomCue, RoomShow) and their suites in `studio/club/tests/show/`; tools `goldens_room.py`,
  `room_specs.py` under `docs/detail-notes/show-control/tools/`. DECISIONS "Brief 41 item 19" holds the accepted calls.
- **Brief 42 (Seoul 2100) liaison:** for d2's builders, through the director: FALL_Z, the lift banks (towers and the
  five lifts below the street) in `studio/lifts`, the stadium's music (placed sound zone, 24 tracks, registration), the
  STAFF panel's per-venue crowd and music rows and teleport groups (`studio/sky`, `studio/sound` this session),
  CityLights' Seoul root.
- Not mine: ShowTypes, ShowNames, ScenePlan, the head scenes (b2); the ECLIPSE adapter, VenueNames, Kit.ShowVenues'
  contract and the cues gate (b1, a9d018a2706ba73dc); the per-venue consumers and Kit.ClubLife.ShowBeat (b4,
  ae630e7efd9202697); the registration tools' ownership (b2, a4686fa0135080192; it agreed b3's generalisation);
  everything under DalbitSeoul and SeoulPlan (d2's s1 to s5).

## Branches (all pushed; worktrees `../k-bbq-roblox-<branch>`)
| Branch | Head | What | Merges |
|---|---|---|---|
| b3-41 | 5b261b7a | brief 41 item 19, the room core | inside b1-41-int: lands with the brief 41 set |
| b3-42-reg | 6b26cb94 | the dormant Kit.ShowVenues.hanmadang, registration over every venue (VenueLists), b3-42-sound, the 24 stadium tracks logged (TrackData 34 tracks, ECLIPSE byte-identical), b3-42-regfix, main; gate RATCHET DOWN ONLY (VenueLists, PlacedZones at 0), full suite green but its two test fixes (staff, rave_show ECLIPSE-only, b1 agreed), each rerun green | **final, sent to b1**: b1 folds it into b1-41-int with the brief 41 set; b1 re-applies the rave_show rule on its rewritten file |
| b3-42-regfix | 95de3532 | b2's review: cues.luau fails a hand map or tempo on a non-ECLIPSE key (Kit's asserts unchanged, the director), b2-42-regdocs, wording | in b3-42-reg |
| b3-42 | 00e2cfd1 | integration: FALL_Z, sound, crowd, lights, lifts, teleport, README, b3-42-below (optional row fields, the terrace stop, the -0 fix), main; at 56ece0a7 gate RATCHET DOWN ONLY (Kit literals 2 to 0 at 77b48922), full suite 252/252; the -0 merge reran lifts/ and sky/ green | studio/build, studio/context and the lift runtime at a MOONLIGHT turn; the CROWD and teleport rows **held** for a Play run |
| b3-42-below | 706b10fa | the Seoul lift banks: LiftFields (SeoulPlan.Below.LiftFields, five lifts below the street), LiftTowerRows (SeoulPlan.Towers.Lifts, three tower banks, names from Towers.Facade.towers), SeoulBanks (SeoulPlan at server start), LiftBanks.towers, SkyTeleports and TeleportTargets.extend (the chips), Kit.Lifts.TowerFloors (Lobby, Terrace, SkyFloor); s4's optional depth, framed, panelD, bayWidth; the terrace stop (answer 104); the below-street counter never shows -0 (LiftRead, Config.GroundN); Kit static (no runtime require) | in b3-42; s4 folds it into its TestPlace6 candidates |
| b3-42-fall, -sound, -crowd, -lights, -lifts, -teleport, -readme | as at 53e39afd | b3-42's sub-branches | in b3-42 |
| b3-42-tp2 | 9ba186e4 | trial: s5's 06bf26d2 + b3-42-below (706b10fa) for TestPlace2 | test place only; s5's next candidate builds on it |
| b3-42-showcrowd | 91586fc9 | Kit.ShowCrowd and VenueCrowdRules | on main |

## Verified live
- TestPlace6 (b1a3e0fb, s4's trial 3, b3-42-below 6d428df9), one Sonnet playtest, 2026-11-02: all twelve tower rides
  (Needle, Gust, SkyGate; 1호기 and 2호기, up and down) open at their landings with the rider on the floor; L 로비 LOBBY
  and the storey (200, 213, 188) 전망대 SKY DECK on the car and landing displays and the HUD; the three directory
  plates; the six SEOUL TOWERS chips, one landing inside its SkyFloor lobby; Moonlight's lifts warn and stay off with
  no Building, as before. The below-street banks had no records there (no Below.LiftFields at b1a3e0fb), so they were
  quiet by design. TestPlace6 has FallenPartsDestroyHeight -500 (no Build5o.settings), under which a rider at the
  street (-2000) falls out; the playtest set it at runtime (relayed to d2 for s4).
- TestPlace2 (23f8246b), four band-logger playtests: the 24 tracks, every one 0 lost; HttpEnabled false after each.
- TestPlace2 (0245cedc, s5's Below built), one Sonnet playtest: all five below-street banks ride every stop both ways,
  doors open, rider on the floor; S 무대 STAGE, B1 PIT/DOCK/SERVICE, B2 PLANT, L PLAZA/PODIUM on car, landing and HUD;
  call panels; BELOW chips (B1 PIT, B2 PLANT, B1 DOCK) land. It reproduced the user's "-0" on StageLift (S, 0, -0, B1):
  fixed offline (706b10fa, the user: no recheck Play), lands with b3-42.
- FALL_Z (49d853f6) reached b1-41-full through b3-42-reg and goes live with the ClubRig MOONLIGHT turn (Build5o.settings,
  read back -2085), so Seoul's turn no longer carries it as a new change.

## In flight
- Nothing running. b3-42 waits for its MOONLIGHT turn; its candidate gate and full suite run once more just before.

## Places
- TestPlace2, TestPlace3 and TestPlace4 are d2's now (the director, 2026-11-02): b3 has no test place of its own.
  Plays run where the director books them (TestPlace2 for s5's Below, TestPlace6 for the towers).

## Open items
1. b3-42's MOONLIGHT turn (expected diff from `git log` of studio/build and
   studio/context since the last live build) and the Play run that releases the CROWD and teleport rows.
2. **s4's open asks:** export `depth` in the Lifts rows (LiftTowerRows computes SHAFT_D's formula); one path form
   (rows start "Workspace.", stripped); confirm no architraves (framed false); PANEL_D or the bay's clear width
   beside the directory plate. The towers' iteration 2 (about twice as wide) moves positions: the banks read them.
3. **For d2:** four stadium tracks have no Drop section in their analysis (CelestialDance, LegendaryHardstyle, Rave,
   UndergroundRave); the stadium's heads get no drop cue on them unless its show falls back.
4. **Lifts.luau** is 1,355 lines (over ~1,000): the natural split is the 6a tickets section (~360 lines). Sky.server
   is 977 lines.
5. **README:** a line on song registration over every venue's lists (VenueLists) once b3-42-reg reaches main.
6. hanmadang's Show, Rave, Room, Manifest and Crowd counts are s3's (venues.md on b1-venue).
7. Brief 41 item 19: Lasers.luau 612 lines; the families' params and flash ranks are b1's per-venue Kit values;
   RoomShow's headOnsets are b1's wiring of b2's show.onsets.
8. Spent worktrees (b3-41-*, b3-42-* sub-branches, b3-docs) wait for the close-out and the user's yes.

## Peers
- The director is `main`; d2's builders' questions go through it.
- b1 (a9d018a2706ba73dc): has every room API (b3-41 5b261b7a) and agreed the venues test and Kit list changes.
- b2 (a4686fa0135080192): reviewed b3-42-reg; holds the tools README entries.
- b4 (ae630e7efd9202697): reads Level_<id> on ReplicatedStorage.DalbitShow.VenueCrowd and VenueCrowdRules.eventOn;
  ECLIPSE's counts OFF 0, LOW 16, NIGHT 16 plus half the event dancers, FULL the full event crowd; the stadium's 60,
  90, 120.

## The stadium's 24 tracks (brief 42 answers 40 and 68: "Picks plus alternates", then "Drop it, keep 24")
Kit keys get the zone prefix `Stadium` at registration (adding-music.md section 2). Titles as listed in the store.

| Key | Asset id | Style | List | Title |
|---|---|---|---|---|
| BigRoomHouseD | 9040443897 | big room | festival | Big Room House D (APM) |
| EuphoriaRide | 86517564657735 | big room | festival | Euphoria Ride (EDM / Big Room House) |
| VoltageEuphoria | 101377042421871 | big room | festival | Voltage Euphoria |
| ReactorSurge | 85754762336568 | big room | festival | Reactor Surge |
| MelodicProgressive | 115767212629752 | melodic | festival | Melodic Progressive House |
| UndergroundMelodic | 92552089717511 | melodic | festival | Underground Melodic Deep Progressive House |
| DreamySynthHouse | 93804954284783 | melodic | festival | Melodic Deep House with Dreamy Synthwave Textures |
| FrostLine | 132785568312489 | melodic | festival | Frost Line |
| GlassHorizon | 137985285316419 | melodic | festival | Glass Horizon |
| EarthriseTrance | 76359440123699 | trance | festival | Uplifting Trance Over Earthrise |
| CelestialDance | 73090101592233 | trance | festival | Uplifting Trance : Celestial Dance |
| IgniteTheHorizon | 109889476784286 | trance | festival | Uplifting Trance : Ignite the Horizon |
| RisingBeyondTheStars | 90927947072890 | trance | festival | Uplifting Trance : Rising Beyond the Stars |
| StadiumHardstyle | 131532099124744 | hardstyle | hard | DJ Music edm-hardstyle |
| LegendaryHardstyle | 124123236103398 | hardstyle | hard | Legendary (Hardstyle) |
| EtherealHardstyle | 112213134510310 | hardstyle | hard | Turn It On (Ethereal Hardstyle) |
| PlainHardstyle | 128186476216166 | hardstyle | hard | Hardstyle |
| StadiumRave | 1846368080 | rave | hard | Stadium Rave (A) (APM) |
| UndergroundRave | 137205555016181 | rave | hard | Underground Rave |
| OverdriveRave | 130914696507013 | rave | hard | ACID OVERDRIVE (Acid Techno Rave, 160 BPM) |
| TechnoRave | 125418384596720 | rave | hard | Techno Rave |
| PeakTimeTechno | 112611630145553 | techno | hard | Peak Time Techno |
| TribalTechno | 131897447813172 | techno | hard | Peak-Time Tribal Techno |

Festival 13, hard 10. PeakHourVelocity (114819383192465) was dropped: its AudioAnalyzer read silence in two logs (answer 68).
The short tracks stay (answer 66). All 23 are logged with TrackData on b3-42-reg.
