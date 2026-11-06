# Stadium gaps, every answer and item: briefs 41 to 46 (read-only, 2026-11-06)

Read at `origin/main` **7b5a0c1c** (fetched at the start and exported to a scratch tree). `origin/main` moved to
a5f54020 during the run: docs-only commits for items 46, 48 and 49, and the b3-words merge, which changes 7 studio files
(24 lines in, 13 out; by its title, wording in comments; I didn't read it). No code path below is read past 7b5a0c1c. The Seoul plan's version at this sha is 388b00a5fafe.

## Verdict

**Not clean.** There are no MISSING rows at this sha, but only because the user's asks that have no code are on
branches or parked. 18 rows are PARTIAL and 8 are IN-FLIGHT. The show on the roof's underside (42-126, 42-140) is half covered:
lasers are on b2-46-rows, while moving heads on the roof have no owner and wait on the user (46-39). The floor pool (46-29, 46-34) went the opposite way from the request, with no user answer recorded.

## A correction to the brief I was given

The brief said items 36 to 47 of brief 46 are all in flight. At 7b5a0c1c that isn't so, and marking them all IN-FLIGHT would
hide what is and isn't on main. I traced them as follows:

- **Merged, traced like any other row:** 36, 37, 40, 41, 42. They carry LIVE-CODE and name their commits.
- **Still on branches, marked IN-FLIGHT:** 38 (b2-46-cues), 39 in part (b2-46-rows, b2-46-scan), 44 in part (b3-words), 45 (b3-throw),
  46 (b2-46-rows), 47 (b2-46-under).
- **Item 43** is parked by the user: PROCESS.

The commits titled "Brief 46 item 45", "item 46" and "item 47" on main (c230b6fd, f53b8b07, 7b5a0c1c) touch only
`docs/prompts/46-stadium-lights-lasers.md`. **94213610, "coloured beams at brightness 4", is docs only too.** A log read
makes these look delivered; they aren't at this sha.

## Status meanings

Per the brief, plus one bucket I added:

- **LIVE-CODE:** I read the path from data to the Instance write. It says the code does it, not that it has been seen working.
- **PARTIAL:** says which part is missing, or which part I couldn't trace.
- **GEOMETRY:** I found the plan row or generator only. It doesn't say MOONLIGHT holds that build: live BuildVersion is a Studio read.
- **PROCESS (added):** process, ownership, scope limits and estimates, which fit none of the six. They are counted apart.

## Counts

| Brief | Enumerated items | Rows | How enumerated |
|---|---|---|---|
| 42 | 200 | 200 | answers 1 to 149; 39.1 to 39.9; U01 to U18 (coordination, binding, structure, interface, preambles); D01 to D24 ("Builder decisions" bullets) |
| 43 | 27 | 27 | answers 1 to 20; items 1 to 7 |
| 44 | 15 | 15 | answers 1 to 10; items 1 to 5 |
| 45 | 19 | 19 | no numbered answers: sequence S1 to S6, acceptance A1 to A6, scope bullets I1 to I7 |
| 46 | 59 | 59 | answers A1 to A5; items 1 to 47; 48 and 49 (landed after the pin); CD1 to CD5 (checks and delivery) |
| 41 | 16 | 16 | those naming venues or the stadium (A3, A23, A27, I21.1 to .8, the rule, line 18), plus A15, A21, A22, which 46-40 and 42 cite |
| **All** | **336** | **336** | the script that built this table asserts each count and that every number 1 to 149 and 1 to 47 has a row |

| Status | All | 42 | 43 | 44 | 45 | 46 | 41 |
|---|---|---|---|---|---|---|---|
| LIVE-CODE | 93 | 42 | 0 | 8 | 10 | 24 | 9 |
| PARTIAL | 18 | 7 | 0 | 0 | 5 | 4 | 2 |
| MISSING | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| SUPERSEDED | 48 | 33 | 7 | 3 | 0 | 3 | 2 |
| GEOMETRY | 125 | 101 | 13 | 0 | 0 | 11 | 0 |
| UNVERIFIABLE-OFFLINE | 2 | 0 | 0 | 0 | 2 | 0 | 0 |
| IN-FLIGHT | 8 | 0 | 0 | 0 | 0 | 8 | 0 |
| PROCESS | 42 | 17 | 7 | 4 | 2 | 9 | 3 |

## PARTIAL and MISSING, ranked by what a player would notice

**MISSING: none at this sha.**

1. **The show doesn't play on the ceiling (42-126, 42-140).** Heads aim at floor zones only: `SeoulManifest.luau:236` gives each
   ring head a floor footprint, and `Show/Aim.luau:237-241` applies it. At this sha lasers keep their built rise (`LaserFan.luau:17`: "the ray's y is
   not read"). A player under the roof sees an oak ceiling lit only by steady uplights, apart from a rising laser that happens to end there.
   Lasers are on b2-46-rows. Heads are the user's open choice (46-39). Direction: keep it on the list after the lasers land.
2. **The floor pool is stronger than asked (46-34, 46-29).** The user asked for "less intense"; item 29 set 0.8 and 0.93. `Kit.luau` has
   `PatchT = 0.7` and `PatchHaloT = 0.88`, from e9744d25 (0.88 and 0.96 before it). No answer is recorded for it; item 44 leaves it for the user's look.
   Direction: put the number to the user. Only their eyes can settle how bright it reads.
3. **Stadium glowsticks don't follow the show's colour (46-35, new here).** Item 35 says "in both venues and on glowsticks". `StickColor.client.luau:31`
   binds only to `ReplicatedStorage.ClubLife`, and its scan and boxes are ECLIPSE's, with no `VenueHere`. Scenario: a player or dancer holds a stick in the stadium while the rig turns red or blue; the
   stick keeps its own colour. Direction: one per-venue path, as the shake and DANCE HUD got under item 42. Not on any branch I read.
4. **The rings' undersides stay steady white (42-63, in part).** The side strips animate and the underside lines don't, until 46-47 lands.
5. **The stadium has no off switches of its own (42-U07, 41-A23).** `Kit.luau:8414` `Show = CL.Show` is ECLIPSE's table. Scenario: nobody can
   turn one stadium family off without turning it off in ECLIPSE. Players see it only when staff want that. Direction: the user decides if it matters.
6. **Ladder climbing is untested offline (42-7, D08).** Gates are traced; the climb is Humanoid behaviour. Play: climb a pylon ladder through a landing.

These PARTIAL rows have no player effect:
- 42-11: `context_plan.py:493-497` holds `STADIUM_LOW_DEPTH = 45` and a "derive once on main" comment. It's correct today, and `seoul_plan.py:676-683` would flag a deeper section. Direction: derive it or drop the comment.

These are PARTIAL because I didn't run the whole of the check, not because a feature is absent:
- 41-I21.8: the client-side two-venue proof.
- 45-S4, A2, A5, I2, I6: full parity set, gate and load cost.
- 46-8: `generate_numerics.py --check`.

### IN-FLIGHT, by the same ranking (not reported as missing)

1. 46-39: lasers move far more (b2-46-rows, b2-46-scan). At this sha the fan moves in yaw only.
2. 46-46: lasers mostly in colour (b2-46-rows). Kit is still `LaserBrightness = 10000`, at a5f54020 too.
3. 46-49: lights mostly in colour (b2-46-colourall, b3-hype). Item's own count: heads 35% coloured, strips 22%.
4. 46-47: underside strips (b2-46-under).
5. 46-38: BLACKOUT, STROBE and SWEEP in the stadium (b2-46-cues).
6. 46-45: THROW in the stadium (b3-throw). `ClubThrow.luau:231,301` checks ECLIPSE's boxes alone.
7. 46-44, 46-48: wording and fix-list items (b3-words, main past the pin).

## Corrections to the earlier sweep's "delivered" list

- "The fall limit derived from the low level's depth (11)": it is a literal (42-11, above).
- Everything else on its list that I traced held in code: staff rows, rotation, swaps, DJ acts, drop fallback, rain, CityLights, haze,
  terrace stops, gates, uplights, looks, items 23 and 24. It said nothing on whether the ceiling show runs beyond its own finding 5, which stands.

## Noted, not a recorded promise

Stadium DJs play their looped acts and drop moves. `DjGear.client.luau:302` runs its mixing gestures (the fader, PLAY press, filter twist) on ECLIPSE's beat source alone, so the stadium's
headliner doesn't work the console as ECLIPSE's deck DJ does. No answer asks for it; the user may read answer 38's "playing DJ" that way.

## What I verified

- `seoul_plan.py --check` on the pinned tree: "ALL PASS", exit 0, 3,292 PASS lines, 0 FAIL. Some limits record user acceptances (46-14, 15, 26, 31, 33). The run was on a scratch export with the repo stylua config, and nothing in the repo was written.
- `run_suites.py --only prepared --only venue_wire --only stadium_render --only seoul_room --only venuedance --only dropfallback --only seoul_manifest`:
  13 passed, 0 failed.
- `git show --stat` on c230b6fd, f53b8b07, 94213610, 7b5a0c1c: docs only. e9744d25: Kit, manifest, Index.
- `git log --diff-filter=D`: 37 SharedFamilyScene deletes, RaveRigLasers and StadiumLasers (33ede7a7), HanmadangStadiumDrivingTechno.
- `SeoulShowPlan` parsed: Head 72 (48 ring at r 89, 119, 143; 24 pylon), Laser 72 (ring 12 Out at r 53, 12 Down at r 149; pylon 16 each of Out, Wall, Speaker), LedStrip 30, LedBar 24, Wash 24, Reveal 10, Haze 8, Speaker 124; 16 azimuths of 3 heads; 18 SoundPoints.
- Plan-row id census over Site, Stadium, Production, Towers, Below, Roof. 23 Stadium track keys, all in TrackData; 33 Hanmadang and 10 Eclipse data files.
- A script checked that every file cited in the table exists at this sha and has at least the cited line count. That shows a citation isn't stale by file, not that the line says what I quote: I read those myself.

## What I couldn't check, and why

- Anything in Studio or Play (the brief forbids Studio): whether MOONLIGHT's built DalbitSeoul matches this plan's version, how cones, pools and colours look, whether streaming leaves a fixture unbound, ladder climbing, lifts riding.
- The code-quality gate, `rave.sh`, the full suite and `generate_numerics.py --check` weren't run.
- Reports of Play runs in the briefs are claims I couldn't reproduce.
- Some LIVE-CODE rows rest on a targeted read of the writing line plus the module's header, not the whole module. The evidence names the lines I read. GEOMETRY rows prove nothing beyond the row.

## The full table

### Brief 42: Seoul 2100

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 42-1 | Stadium and towers first; every fixture keeps a stable id; no runtime show here | SUPERSEDED | Answers 143, 144 made the show live. Stable ids hold: 379 rows in SeoulShowPlan Production.Fixtures, each with Id and BindingKey |
| 42-2 | Part cap raised to 500k | PROCESS | A budget rule, not a feature. Plan rows only offline; live count is a Studio read |
| 42-3 | Placement on the east open ground, street extended | GEOMETRY | context/seoul_plan.py:138 ROOT_XY (1700, -200); SeoulPlan.luau Root |
| 42-4 | Full scale at 0.3 m a stud | GEOMETRY | context_plan M_PER_STUD; SeoulPlan.Root.mPerStud 0.3; tower heights by lofts in seoul_towers_loft.py |
| 42-5 | A walkable service level under the whole floor | GEOMETRY | seoul_below_layout.py, corridors and Gallery rows; house.basement.* 51 corridor groups in SeoulPlanBelow; narrowed to compact L2 by answer 43 |
| 42-6 | Lobbies plus one sky floor each | GEOMETRY | seoul_towers_lobby.py, seoul_towers_sky.py; Towers Lifts rows Lobby and SkyFloor per tower |
| 42-7 | Gates any player opens; ladders climbable | PARTIAL | Gates traced: SeoulPlanProduction Gates rows, context/SeoulRows.luau:356-368 calls kit.Walls.swing, build/Build/Walls.luau:208-221 makes the ProximityPrompt. Ladders are rows only (production.ladder_rung, house.production.ladder_rung): whether a Humanoid climbs them needs Play. Missing from my trace: the climb itself |
| 42-8 | DJ deck open to players by the performer route | GEOMETRY | seoul_below_stair.py spiral, house.basement.stair rows; route is stairs only since 46-27 |
| 42-9 | Plaza, approach street, service and loading, 12 exits, landscaping, crossings, lamps, trees | GEOMETRY | SeoulPlanSite Pieces: tree 184, lamp 113, bollard 28, bin 6, bench 5, grate 8; house.site.lawn, plaza_paving, yard; district_plan.py:236-250 crosswalks on signalled nodes; 12 operations.exit_route |
| 42-10 | Sky floors near each crown | SUPERSEDED | Heights moved by 52 (NEEDLE 800 m) and 84 (SKY GATE 700 m); GUST top of twist stands |
| 42-11 | Two technical levels; the fall limit moves deeper | PARTIAL | FALL_Z -2085 in ContextPlan.luau:7, written by Build5o.settings (context/Build5o.luau:329-333), and seoul_plan.py:676-683 checks every section's lowest against it. Missing: context_plan.py:493-495 still holds STADIUM_LOW_DEPTH = 45 as a literal with 'derive from SeoulPlan once on main' (the earlier sweep called it derived; it isn't). The live Workspace value is a Studio read. No player effect today |
| 42-12 | Orientation from panel 10: glazed entrance, fins into arch, framing towers, spire behind, canopies | GEOMETRY | house.stadium.arch, arrival_portal, arrival_canopy, house.skyscrapers.lobby_canopy, plaza rows; SeoulPlan.Root.landmarks |
| 42-13 | Arrival axis faces west | GEOMETRY | seoul_plan.py transform; landmarks.entrance (1454.667, -200), needle on y -200 |
| 42-14 | Fourth grand entrance, lit lobby into the concourse | GEOMETRY | seoul_stadium_entrances.py, seoul_stadium_lobby.py; house.stadium.arrival_portal, lobby_ceiling; column corrected by D14 |
| 42-15 | Tall finned drum, warm lit foot band, lit cornice ring | GEOMETRY | seoul_stadium_drum.py:20-24 Glow strip and cornice Glow line; house.stadium.fin 480, foot_band, cornice 120 |
| 42-16 | Diagonal megaframes on all three towers | SUPERSEDED | Answers 74 and 85: only the bold lit lines stay |
| 42-17 | Dalbit-daero extended east to the entrance | GEOMETRY | district_plan.py:203 core_export extension; SeoulPlanSite District.Boulevard endX 1405; 'crossroads' read as a three-way by 62 |
| 42-18 | One tall concourse hall: entrances, lit lobby, wayfinding, stairs down | GEOMETRY | site.concourse_slab, house.stadium.concourse_roof, house.stadium.wayfinding_totem 2, house.site.stair_sign |
| 42-19 | Sky floor lifts on Moonlight's lift system | LIVE-CODE | lifts/SeoulBanks.luau:34-44 reads SeoulPlan; LiftBanks.luau:423-429 adds them; Lifts.luau:889-934 starts each bank; rows SeoulPlanTowers Lifts |
| 42-20 | Existing swatches only | GEOMETRY | Finish names through seoul_rows_finish.py; amended by 54 for TowerWhite (Kit.luau:11255) |
| 42-21 | Name 한마당 CONVERGENCE, bilingual signs | GEOMETRY | seoul_stadium_entrances.py:109 NAME_SIGN; seoul_landscape_entry.py:124,157 inlay and totems |
| 42-22 | One for one detail plus house detail | GEOMETRY | Rows census: production.ladder_rung, fence_panel, pylon_diagonal and the rest present. The part estimate grew (rows only) |
| 42-23 | Fully fitted back of house | GEOMETRY | house.basement.crew_* (console, sofa, lockers, makeup), plant.*, dock_*, store_*; seoul_below_crew*.py, seoul_below_plant*.py |
| 42-24 | 72 heads, 28 lasers, 24 LED bars, 8 haze, speakers, drum washes: data now, run later by the show | LIVE-CODE | Run path traced. Heads and lasers: StadiumRig.luau:311-312, LaserFan.luau:150. Bars and strips: StadiumStrips.luau:378, ClubRigLed.luau:74. Washes: StadiumFixtures.luau:261-267 writes lens and SpotLight. Cabinets: :275 e.Enabled, e.Rate. Speakers: 18 SoundPoints (SeoulProductionSound.luau:181-182), the 124 modules silent decor. Counts changed by 46 (72 heads, 72 lasers) |
| 42-25 | Stadium music: ECLIPSE's lists with own timing, plus new lists, logged | LIVE-CODE | Kit.luau:1064 Playlists.Hanmadang = festival + Eclipse; :1122 Party.Hanmadang; sound/Playlists.luau:170 Shuffle.draw per zone; 23 Stadium keys all in Show/TrackData.luau (my count); tag SeoulProductionSound.luau:181-182 found by PlacedZones |
| 42-26 | Tower names on plates and lobby signs | LIVE-CODE | SeoulPlanTowers Facade.towers names; LiftTowerRows builds directory title; house.skyscrapers.lobby_sign 6; totems TOTEM_LINES |
| 42-27 | Observation deck plus lounge bar; ordering hooks in later | SUPERSEDED | Deck and bar built (house.skyscrapers.sky_bar, sky_telescope 21, sky_plate 21, sky_bench). Ordering parked by 46-43. Telescopes are decor: no runtime reads them (grep) |
| 42-28 | Straight to the full build, one look | PROCESS | Process |
| 42-29 | Dancers and DJs now, on shared per-venue consumers | LIVE-CODE | club/ClubLifeVenues.luau:106 task.spawn(VenueStage.start); VenueStage.luau crowdAdapter spawns through NpcBody; VenueDance.luau:245-280 ClubDance.start. No ECLIPSE copy |
| 42-30 | New styles: big room, melodic, trance, hardstyle, rave, techno | LIVE-CODE | Kit.luau:916-1064 festival and hard tables; keys read in the Stadium list. Drive: Playlists |
| 42-31 | Sky bars ready, order points and seats tagged | SUPERSEDED | Tags replaced by D13 and 79 (untagged, anchors recorded): seoul_towers_sky.py:49,173 BarAnchors; nothing reads it. Parked by 46-43 |
| 42-32 | About 120 dancers | SUPERSEDED | Refined by 36: Counts 60, 90, 120 (Kit.luau ShowVenues.hanmadang.Crowd) |
| 42-33 | One headliner plus six at counters | SUPERSEDED | 46-25: all 7 cast, Djs.OnStage = 4, the rest swap |
| 42-34 | Always some, more at night, full on events; separate STAFF music and crowd controls | LIVE-CODE | sky/SkyVenueCrowd.luau resolve writes Level_<id>; Kit.luau:11350 Clock day Low, night Night, event Full; club/VenueSignals.luau:100-130 level read; Kit.luau:1105 Staff.zones has Hanmadang; sky/client/SkyPanel.client.luau:111-115 rows; PanelVenueCrowd |
| 42-35 | 18 new tracks, festival and hard | SUPERSEDED | 40 (25), 68 (24), 46-23 (23 keys, counted) |
| 42-36 | 60 day, 90 night, 120 events | LIVE-CODE | Kit Crowd.Counts Low 60 Night 90 Full 120; VenueCrowd holds target by level. House events no longer count (50) |
| 42-37 | Staff crowd: AUTO, OFF, LOW, NIGHT, FULL per venue | LIVE-CODE | Kit.luau:11350 order and Holds; Sky.server.luau:857 target; SkyVenueCrowd.setting writes attribute; PanelVenueCrowd asks VenueCrowd |
| 42-38 | The headliner moves round the deck each track; six hype and dance | LIVE-CODE | club/VenueDjs.luau:352 ad.walkPath, :381 DjRotation.next; acts from VenueStage drawAct, dance.perform. Note, no promise: DjGear's mixing gestures are ECLIPSE's alone (club/client/DjGear.client.luau:302 reads VenueNames.Default) |
| 42-39 | The placement plan as written (items below) | PROCESS | Container row; items 39.1 to 39.9 follow |
| 42-39.1 | One root at plan (1700, -200) with the transform | GEOMETRY | seoul_plan.py:138, ctx.xy |
| 42-39.2 | Landmarks at the named points | SUPERSEDED | Tower points moved by 88, 109, 112: Root.landmarks gust (1511.6, 142.4), skyGate (1499.6, -563.4), needle (2104.9, -200) |
| 42-39.3 | Checks kept: span, clearances | GEOMETRY | seoul_plan.py checks; bounds in Root |
| 42-39.4 | Form: drum 67, rig columns, trusses to ring | SUPERSEDED | Column offset by the d2 correction; trusses and heights by 120, 123, 43-7 |
| 42-39.5 | Site: boulevard, plaza, grounds, exits, slab cut | GEOMETRY | seoul_site.py, seoul_landscape*.py, district_plan.py |
| 42-39.6 | Part budget estimate | PROCESS | An estimate |
| 42-39.7 | Structure: seoul_plan.py, SeoulPlan.luau, Seoul*.luau, attributes | GEOMETRY | context/SeoulBuild.luau; SeoulNames; generated pages |
| 42-39.8 | Build order and asks | PROCESS | Process; outcomes traced under 19, 25, 36, 37 |
| 42-39.9 | Tradeoffs accepted | PROCESS | No promise |
| 42-40 | 25 stadium tracks | SUPERSEDED | 68 and 46-23 leave 23. All 23 keys in TrackData |
| 42-41 | Seven new festival DJ looks, headliner white leather, headphones | LIVE-CODE | club/SeoulLookData.luau:174 DJ_LOOKS, cast Kit.luau:8290; VenueRun.cast and VenueStage.luau startDjs spawn them. 10 headphone mentions in the file |
| 42-42 | 24 festival crowd looks, 2 women to each man | LIVE-CODE | SeoulLookData.luau:271,467 (16 and 8 by its header), 570-572; Kit Crowd.Looks; crowdAdapter.spawn uses looks[...] |
| 42-43 | Compact plant level, fitted | GEOMETRY | house.basement.plant.* (hv_switch, transformer, generator, chiller, pump, water_tanks, data), hub rows, seoul_below_plant*.py |
| 42-44 | Stairs and five lifts below, working | SUPERSEDED | Stage lift removed by 46-27. Goods and three service lifts run: SeoulPlanBelow LiftFields rows, LiftTowerRows.seoul, Lifts.luau:933-934 |
| 42-45 | A square spiral round the stage lift | SUPERSEDED | D9 sized it; 46-27 makes it the only way |
| 42-46 | A fourth corridor to the grand entrance | GEOMETRY | seoul_below_routes.py, seoul_below_corridor.py; Gallery rows |
| 42-47 | Truck ramp to the dock, walkable | GEOMETRY | house.basement.ramp_road, ramp_footpath, ramp_wall; seoul_below_dock.py |
| 42-48 | Below uses LiftHall interiors | LIVE-CODE | SeoulPlanBelow carries 109 LiftHall rows; context/SeoulRows.luau:336-341 Kit.interior; sky/client/SkyCycle.client.luau:383 reads the tag |
| 42-49 | Tower lift displays, directory, cars, Seoul towers teleport group | LIVE-CODE | Kit.luau:9042 TowerFloors; LiftTowerRows; sky/SkyTeleports.luau:42-60 extends chips. Figures replaced by 67 |
| 42-50 | Hard 4 in 10; stadium's own EVENT; ECLIPSE levels; rows not locked | LIVE-CODE | Kit.luau:1137 PartyShare 0.4; SkyVenueCrowd.luau event, switchMusic; VenueCrowdRules.houseParty at Sky.server.luau:552; ClubLifeLevel.bind and extras; music and crowd request paths at Sky.server.luau:819-831, 857 hold no night or event check |
| 42-51 | NEEDLE's point and mast | GEOMETRY | house.skyscrapers.crown_point, crown_mast; seoul_towers_crown.py |
| 42-52 | NEEDLE's sky floor at 800 m | GEOMETRY | Lifts rows storey 200; seoul_towers_sky_values.py |
| 42-53 | SKY GATE's glass pod at 750 m | SUPERSEDED | 84 moves it to 700 m; pod row house.skyscrapers.sky_pod |
| 42-54 | Tower white, one new Palette entry | GEOMETRY | Kit.luau:11247-11255 TowerWhite Neon 236,244,255 |
| 42-55 | The entrance arch | GEOMETRY | house.stadium.arch 27, arch_glazing; respring by 99 |
| 42-56 | Glazed inner wall with openings | GEOMETRY | house.stadium.inner_glazing, seoul_stadium_innerwall.py |
| 42-57 | Pale Stainless fins | GEOMETRY | seoul_stadium_drum.py fin finish |
| 42-58 | Dark floor, pale bands | GEOMETRY | house.site.floor_band 7, floor_joint 60; seoul_stadium_floor.py |
| 42-59 | Service lifts: full panels | LIVE-CODE | LiftBanks.luau:189-242 panels on each bank; LiftFields rows carry bilingual ko, en (하역장 DOCK, 기계층 PLANT). STAGE gone with 46-27 |
| 42-60 | Stage lift carries players only | SUPERSEDED | 46-27 deleted the lift |
| 42-61 | Staff teleports below, one per level | LIVE-CODE | SeoulPlanBelow.luau:277 StaffStops StagePit_PIT; GoodsLift_DOCK and GoodsLift_PLANT carry teleport; lifts/LiftFields.luau chips and stops; sky/SkyTeleports.luau; SkyStaff |
| 42-62 | Service road at a signalled T | GEOMETRY | district_plan.py:122-142,236-239 (signal false only on a service-only node); SeoulPlanSite District.ServiceRoad; DistrictPlan rows |
| 42-63 | Rig and tower lit lines play with the show; Tower white steady | PARTIAL | Rig LED strips and the 17 tower lines run: StadiumStrips.luau:325 tag walk, :378 colour; SeoulRoom domains from Production and Towers ArchDomains (17 rows). Tower white steady strips built (seoul_production_rig.py:44,57). Missing at the pin: the rings' underside strips stay steady white (46-47, IN-FLIGHT b2-46-under) |
| 42-64 | Exits: one clear opening | GEOMETRY | omitted rows in seoul_stadium.py; stadium.perimeter_column 21 of the archive set |
| 42-65 | Service road's name | GEOMETRY | district_plan.py:142 SERVICE_NAME; DistrictPlan.luau:335 |
| 42-66 | Short tracks stay | SUPERSEDED | DrivingTechno removed by 46-23; VoltageEuphoria, GlassHorizon, Rave, TribalTechno present |
| 42-67 | Sky floors' storeys by the 4 m rule | LIVE-CODE | seoul_towers_lift.py:199 storey(); rows 200, 213, 175; LiftTowerRows reads storey as figure |
| 42-68 | Silent track dropped | LIVE-CODE | No PeakHourVelocity key in Kit (grep none) |
| 42-69 | Towers twice as wide | GEOMETRY | seoul_towers_loft.py |
| 42-70 | GUST: whole tower twists | GEOMETRY | seoul_towers_loft.py, seoul_towers_lines.py |
| 42-71 | SKY GATE: curved slab, open frame | GEOMETRY | seoul_towers_crown_gate.py |
| 42-72 | NEEDLE: image's look, X bands, lit V | GEOMETRY | seoul_towers_lines.py, house.Needle.ribbon |
| 42-73 | GUST quarter turn | GEOMETRY | seoul_towers_loft.py |
| 42-74 | Few bold lit lines, show-driven | LIVE-CODE | seoul_show_runs.py:66-71 TOWER_RUNS 17; context/SeoulTowers.luau:309-314 marks ShowDomain and ShowSample; StadiumStrips bound at the client. Finish TowerWhite |
| 42-75 | Lit floors about a quarter, switched by CityLights | LIVE-CODE | context_plan.py:296 lit=0.25; SeoulTowersFacade.luau Lit panels; sky/client/CityLights.client.luau:68-73 adds Seoul towers root |
| 42-76 | SKY GATE's frame opens to the stadium | GEOMETRY | seoul_towers_crown_gate.py |
| 42-77 | Towers keep the archive's spots | SUPERSEDED | 88, 89 |
| 42-78 | NEEDLE keeps width; ramp and yard move | GEOMETRY | seoul_below_yard.py, seoul_site.py, checks |
| 42-79 | Fuller bar and lounge; stools, sofas; untagged | GEOMETRY | seoul_towers_sky_bar.py, seoul_towers_sky_lounge.py; sky_stool, sky_lounge rows; Seats reached by SeatPrompts roots. Ordering parked by 46-43 |
| 42-80 | Concourse glass wall opens round each stair head | GEOMETRY | seoul_stadium_innerwall.py; seoul_stadium_walk.py check |
| 42-81 | GUST: longer box, stepped top | SUPERSEDED | 93 corrects the step's direction |
| 42-82 | NEEDLE's point from the sky floor up | SUPERSEDED | 95 changes the shaft; tiers and bands stand |
| 42-83 | SKY GATE's hollow face, 15% flare | SUPERSEDED | 94 |
| 42-84 | SKY GATE's sky floor at 700 m, storey 175 | GEOMETRY | Lifts row storey 175; seoul_towers_sky_pod.py |
| 42-85 | Unlit steel members go | GEOMETRY | seoul_towers_frame*.py |
| 42-86 | GUST's lines | LIVE-CODE | TOWER_RUNS Gust corner_line 4, diagonal_line 4, outline 1; run as 74 |
| 42-87 | A lit finned ring at each foot | GEOMETRY | house.skyscrapers.lobby_ring_fin, lobby_ring_foot |
| 42-88 | Towers stand against the drum | GEOMETRY | seoul_towers_layout.py; checks in seoul_towers_venue_checks.py |
| 42-89 | Shared lobby with the concourse | GEOMETRY | house.stadium.joint_portal 3, lobby_joint_glazing, lobby_joint_roof; seoul_towers_joint.py |
| 42-90 | Towers carry the rig | SUPERSEDED | 120: towers carry the roof, roof carries the rings |
| 42-91 | Exits beside each tower open into its lobby | GEOMETRY | seoul_towers_joint.py, seoul_stadium_entrances.py |
| 42-92 | A low guard rail round each riser well | SUPERSEDED | 108, 111 |
| 42-93 | GUST's step, outer half taller | GEOMETRY | seoul_towers_crown.py |
| 42-94 | SKY GATE narrows like the image | GEOMETRY | seoul_towers_loft.py |
| 42-95 | NEEDLE's fuller shaft | GEOMETRY | seoul_towers_loft.py |
| 42-96 | Walkable planted terrace | GEOMETRY | house.skyscrapers.terrace_floor, terrace_bed 113; seoul_towers_terrace*.py |
| 42-97 | Open stair and a lift stop to the terrace, glass door | LIVE-CODE | lobby_stair_tread, terrace_well_guard rows; Lifts Terrace rows at z 40, storey 3; LiftTowerRows Terrace. Door: door_set builds parked-open leaves (seoul_towers_terrace.py:204-218), so it never closes |
| 42-98 | Glass rail behind planters | GEOMETRY | terrace_guard, terrace_planter, seoul_towers_terrace_joint.py |
| 42-99 | Arch rises from the foot rings | GEOMETRY | seoul_stadium_dims.py:35 ARCH_SPRING_Z; arch rows |
| 42-100 | Corridor slot through each foundation | GEOMETRY | seoul_below_slots.py; seoul_towers_raft.py |
| 42-101 | GUST's diagonals wind with the twist | GEOMETRY | seoul_towers_lines.py |
| 42-102 | NEEDLE's crossings, ring, tip | GEOMETRY | lines_node_plate 10, crown_mast_lamp |
| 42-103 | SKY GATE's third line, warm ribs | LIVE-CODE | curve_line 2 in TOWER_RUNS runs with the show; crown_rib row is steady warm |
| 42-104 | Terrace stop reads 3층 테라스 TERRACE | LIVE-CODE | Kit.luau:9042 Terrace ko, en; row storey 3; figure read by LiftTowerRows |
| 42-105 | Terrace 24 studs out, horseshoe | GEOMETRY | seoul_towers_terrace_plan.py |
| 42-106 | Glass screen where a terrace meets the drum | GEOMETRY | house.stadium.end_screen 6 |
| 42-107 | Planting, trees, benches, bollards; plain Seats | LIVE-CODE | terrace_tree 75, terrace_bench 18, terrace_bollard 51; bench through seoul_towers_terrace.py:174 with a Seat per pitch; Kit.luau:11285 Roots has DalbitSeoul; npc/SeatPrompts.server.luau:366 |
| 42-108 | Riser guard: upright bars | SUPERSEDED | 111 |
| 42-109 | GUST and SKY GATE swap sides | GEOMETRY | seoul_towers_layout.py; landmarks gust north, skyGate south |
| 42-110 | SKY GATE's frame lit round both mouths | LIVE-CODE | frame_edge 001, 002 in Towers.ArchDomains; StadiumStrips |
| 42-111 | Fluted bar panel guard | GEOMETRY | riser_guard.bar, seoul_production_compounds.py:144,169. Climb result was Play |
| 42-112 | Front towers slide about 8 studs | GEOMETRY | seoul_towers_loft.py:160 |
| 42-113 | Four lobby details stay | GEOMETRY | seoul_towers_lobby_design*.py |
| 42-114 | Dock steps on the front edge | SUPERSEDED | 133 |
| 42-115 | Yard stair shares the ramp's wall | SUPERSEDED | 134 |
| 42-116 | Below signs approved | GEOMETRY | seoul_below_signs.py ROOM_SIGNS, RING_SIGNS; seoul_below_base.py:204 deep_storage |
| 42-117 | SKY GATE's columns outside its glass | GEOMETRY | rigging.portal_column, seoul_towers_facade_recess.py |
| 42-118 | NEEDLE's columns in front of its glass | GEOMETRY | seoul_towers_facade_recess.py |
| 42-119 | Three-lobed shell | GEOMETRY | seoul_roof_geom.py, seoul_roof.py |
| 42-120 | Roof closes, carries the rig | GEOMETRY | house.rigging.ring_hanger 24, seoul_production_spines.py |
| 42-121 | Oak ribs, bronze nodes, brass bolts | GEOMETRY | house.roof.rib, node 1567, seoul_roof_ribs*.py |
| 42-122 | Shingles in the towers' white | SUPERSEDED | 138 |
| 42-123 | Trusses become the roof's three spines | SUPERSEDED | Heights by 43-7; house.roof.spine.* 99 rows; shape by 139 |
| 42-124 | Mouths about 180, centre about 220 | SUPERSEDED | 43-7 |
| 42-125 | Oak edge, warm steady line | GEOMETRY | seoul_roof_edges.py:21-22 light_line Soffit lights; mouth_edge rows |
| 42-126 | Warm uplight on the oak; the show plays across the ceiling during sets | PARTIAL | Uplights built: seoul_roof_edges.py:23-25, Roof Lights rows, always on, not switched by night. Missing: the show on the ceiling. Heads aim only at floor zones (SeoulManifest.luau:236 footprint; 30 Zones at floor or pylon). Lasers at the pin keep a built rise (LaserFan.luau:17 'the ray's y is not read'). Roof sweep is on b2-46-rows; heads on the roof stay the user's call (46-39) |
| 42-127 | Bronze shoes, lit glass slot | GEOMETRY | house.skyscrapers.roofseat_shoe 9, roofseat_slot, roofseat_glass; heights by 43-7, SKY GATE's by 43-10 |
| 42-128 | Raised tiles scattered | GEOMETRY | seoul_roof_dims.py:73-74; seoul_roof_skin.py:36-41 |
| 42-129 | Dry under the roof | LIVE-CODE | sky/client/StreetRain.client.luau:93-98,116,128 rate times DryZone.cover; SeoulShowPlan Roof.DryZone; Weather's drop carriers stand at the junction (SkyCarriers.rain from Plan, Sky.server.luau:215), so the street's rain is StreetRain alone |
| 42-130 | Full detail, about 30,000 to 45,000 | SUPERSEDED | 145 |
| 42-131 | Speaker arrays stay | GEOMETRY | rigging.main_array_module, central_pa rows; PA held in place by the 43-19, 20 checks |
| 42-132 | Compound fences stay | GEOMETRY | production.fence_panel rows |
| 42-133 | Two bays in a longer hall | GEOMETRY | seoul_below_base.py:145-147 BAYS 2; dock_bay_frame 2 |
| 42-134 | Full 8-stud yard stair | GEOMETRY | seoul_below_yard.py, seoul_below_stair.py |
| 42-135 | One Korean name per room; 고압 위험 | GEOMETRY | seoul_below_signs.py; seoul_below_plant_equipment.py:30 |
| 42-136 | b1 builds the roof now | PROCESS | Process |
| 42-137 | Rig beams 001 and 003 go | GEOMETRY | rigging.portal_collecting_beam 2 ids in the census (Production); SKY GATE's stays |
| 42-138 | Pale stainless shingles | GEOMETRY | seoul_roof_dims.py:81 SKIN |
| 42-139 | Spines rise with the shell; long hangers | GEOMETRY | seoul_production_spines.py, house.rigging.hanger_saddle, ring_hanger |
| 42-140 | Stadium fixtures reach the roof: longer reach, steeper tilt; beams sweep the underside | PARTIAL | Limits read: Kit Beams HeadTiltMax 120, HeadRange 220; VenueBeams.luau:74-78; manifest and kit views in RaveRigVenue. Missing: nothing aims there. The show keeps head targets on floor zones. Reach was repurposed for the floor by 46-32. Same gap as 126 |
| 42-141 | No look rounds; one delivery | PROCESS | Process |
| 42-142 | SKY GATE's spine on the exposed beam | SUPERSEDED | 43-10 |
| 42-143 | Show live on ECLIPSE's settings; fallback for four tracks | LIVE-CODE | club/client/RaveRig.client.luau runner to VenueRigSession.luau; Kit ShowVenues.hanmadang Manifest, Room, Plan; Show/TrackData.luau applies DropFallback once (Show/DropFallback.luau); ARRIVE_RATE, LEAVE_RATE shared |
| 42-144 | Build the renderer, runner fix and adapter | LIVE-CODE | VenueRigSession.luau, StadiumRig, VenueGeometry.fromPlan called from VenueStage.luau geometryOf; LaneShare, StepShare in Kit |
| 42-145 | Roof keeps full detail | GEOMETRY | house.roof.deck 2656 boards plus skin; seoul_roof_deck.py |
| 42-146 | Hidden overlaps don't hold delivery | PROCESS | Process |
| 42-147 | Club test script doesn't block | PROCESS | Process |
| 42-148 | Ship with the roof as it is | PROCESS | Process |
| 42-149 | Deploy first, defer every issue | PROCESS | Process. Its list: the plan's FAILs; see my run in 'What I verified' |
| 42-U01 | Coordination: crowd and DJs on b4's consumers, venue spots as Kit data | LIVE-CODE | VenueStage over Kit.ShowVenues.hanmadang.Geometry Production.Spots |
| 42-U02 | Towers iteration 2 overrides the archive's look | GEOMETRY | seoul_towers_loft.py and crown modules; towers-v2-reference.png kept |
| 42-U03 | The roof interview's frame | PROCESS | Context for 119 to 131 |
| 42-U04 | Decided within 129: dry-zone footprint, rain scaled by camera | LIVE-CODE | seoul_roof.py:114 DRY_ZONE; StreetRain as 129 |
| 42-U05 | Decided within 105: 3-stud planter, 13.6 walk | GEOMETRY | seoul_towers_terrace_plan.py |
| 42-U06 | Draft board gives the design language | PROCESS | Reference |
| 42-U07 | Binding: the stadium is a second venue with its own rig, zone, scene plan and off switches | PARTIAL | Own rig (tagged), zone, plan: read. Missing: own off switches. Kit.luau:8414 Show = CL.Show, the same table as ECLIPSE, so a family can't go off in one venue alone. Item 38's STAFF path is on b2-46-cues |
| 42-U08 | Binding: the venue contract fields | LIVE-CODE | Kit.luau:8353-8360 Id, Zone, Lists, Manifest, Room, Plan; SeoulShow.luau rig tag; RaveBuses.of |
| 42-U09 | New files only, generator writes SeoulPlan | GEOMETRY | seoul_plan.py; pages' generated headers |
| 42-U10 | Built only at a released turn | PROCESS | Process |
| 42-U11 | d2 owns the district side | PROCESS | Ownership |
| 42-U12 | Restaurant CROWD row stays; venue rows beside it | LIVE-CODE | sky/client/PanelLayout.luau:257 musicSlots places the venue rows; the restaurant row is untouched in SkyPanel |
| 42-U13 | b3 proposes candidate tracks | SUPERSEDED | 40 |
| 42-U14 | s1 adds the seoul kind | LIVE-CODE | context/Build5o.luau:49,170,278 |
| 42-U15 | Every object carries SourceObjectId and group attributes | GEOMETRY | SeoulNames.Attr; Meta rows in the pages; SeoulRows writes them |
| 42-U16 | Finishes from Palette, sizes in Python, each constructor ships a test | GEOMETRY | context/tests/seoul_*; SeoulRows finish reads |
| 42-U17 | Plan core and its acceptance counts | GEOMETRY | seoul_plan.py:544 checks; I ran --check (see below) |
| 42-U18 | Rules that stand | PROCESS | Process |
| 42-D01 | Megacolumns follow the archive | GEOMETRY | rigging.portal_column rows |
| 42-D02 | Venue id hanmadang | LIVE-CODE | Kit.luau:8354; used across club and sky |
| 42-D03 | Ring sectors: six, each 8 heads, 4 bars, 2 lasers | SUPERSEDED | Head and laser counts by 46: zones sector.1 to 6 hold 6 or 9 ring heads now (my count) |
| 42-D04 | 24 drum washes, off exits, aimed at the outer crowd | LIVE-CODE | 24 Wash rows at r 222, z 28.3; StadiumFixtures.luau:261-267; Kit Beams WashRange 45 |
| 42-D05 | DJ platform light: 10 reveal segments | LIVE-CODE | 10 Reveal rows; SeoulRoom.keys reveals; StadiumStrips deps.reveals |
| 42-D06 | Rig sensors, perimeter monitors, non-show | GEOMETRY | experience.rig_sensor, experience.perimeter_monitor rows |
| 42-D07 | Pylon pads and megacolumn footings | GEOMETRY | production.independent_foundation, rigging.portal_footing |
| 42-D08 | Gates: swing gate; ladders a part per rung | PARTIAL | As answer 7: gate traced; climbing is Play |
| 42-D09 | Spiral sized to 8 studs, 1.75 turns | GEOMETRY | seoul_below_stair.py |
| 42-D10 | GUST's archive stitching | SUPERSEDED | 70, 73 |
| 42-D11 | Tower detail, a quarter of floors lit with people | LIVE-CODE | seoul_towers_facade.py:39,53; SeoulTowersFacade.luau builds; CityLights switches |
| 42-D12 | Tower finishes | GEOMETRY | seoul_towers_values.py |
| 42-D13 | Sky bars ready, untagged, anchors recorded | GEOMETRY | seoul_towers_sky.py:49; parked by 46-43 |
| 42-D14 | Answer 14's column is .017 | GEOMETRY | seoul_below_base.py:229 |
| 42-D15 | Stadium's architectural light | GEOMETRY | Glow strips; Kit.Light rows in Stadium Lights |
| 42-D16 | Exits: parked-open glazed pairs, signed 출구 EXIT n | GEOMETRY | seoul_stadium_dims.py:38; exit_threshold rows |
| 42-D17 | Stadium finishes | GEOMETRY | seoul_stadium_stage.py, seoul_stadium_lobby.py |
| 42-D18 | Crowd may wear daytime pieces; pools stay apart | LIVE-CODE | SeoulLookData CROWD_LOOKS; VenueLooks list by Crowd.Looks |
| 42-D19 | Hype DJs' drop move by reference | LIVE-CODE | Kit.luau hanmadang Djs.DropMove = CL.B2B.DropMove; VenueStage.luau dance.dropMove |
| 42-D20 | Lift figures below the street | LIVE-CODE | Rows labels L, B1, B2; S gone with the stage lift (46-27) |
| 42-D21 | NEEDLE's point and mast sizes | GEOMETRY | crown_point, crown_mast |
| 42-D22 | LED white on DJ gear | GEOMETRY | seoul_stadium_stage.py |
| 42-D23 | Hanmadang-gil's last leg and yard | GEOMETRY | District.ServiceRoad; house.site.yard |
| 42-D24 | Foot rings are warm, steady | GEOMETRY | TOWER_RUNS comment and lobby_ring rows; not a run |

### Brief 43: part cleanup and roof

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 43-A1 | What lags: arriving at the stadium | PROCESS | A diagnosis answer. No perf claims made here |
| 43-A2 | Roof fasteners: keep all | GEOMETRY | house.roof.node 1567; ribs report node parts 10969 in the plan check |
| 43-A3 | Shingles: keep as is | SUPERSEDED | 46-14 removes sliver offcuts only |
| 43-A4 | The free cleanup | GEOMETRY | seoul_rows_compact.py joins and removes |
| 43-A5 | Loading: cleanup only | PROCESS | A scope limit |
| 43-A6 | Its own rebuild now | SUPERSEDED | A9 |
| 43-A7 | Lower the roof: halve the edge's rise | GEOMETRY | seoul_roof_dims.py:20-23 EDGE_RISE_SHARE 0.5, :106 OPEN_BAND_MIN derived |
| 43-A8 | LED rings stay at the same height | GEOMETRY | SeoulPlanProduction Rig.Rings z 96 to 109; hangers shorter |
| 43-A9 | One rebuild for both | PROCESS | Process |
| 43-A10 | SKY GATE's spine in a shoe on the face | GEOMETRY | roofseat_shoe 9; seoul_towers_roof_seat.py |
| 43-A11 | Roof edge runs past the pockets | GEOMETRY | seoul_towers_facade_recess.py |
| 43-A12 | Columns and beam stand proud | GEOMETRY | portal_column rows; beam 002 |
| 43-A13 | Three more LED rings | SUPERSEDED | A16, A19: two new rings |
| 43-A14 | New rings carry what today's do | SUPERSEDED | A18 |
| 43-A15 | Rings three times as thick | GEOMETRY | Rings rows: production 87.5 to 105, 13 deep |
| 43-A16 | Two new rings at about 114 and 138 | SUPERSEDED | A19 shifts them: outer_annulus inner 111.25, heads at r 119 and 143 |
| 43-A17 | Production ring grows inward | SUPERSEDED | A19 |
| 43-A18 | 48 heads on each new ring | SUPERSEDED | 46-A1 and 46-1: 16 on each of three rings, r 89, 119, 143 (my count) |
| 43-A19 | Production ring grows outward, new rings shift | GEOMETRY | Rings rows 87.5 to 105 |
| 43-A20 | Secondary ring grows down, accepting 2.6 from the PA | GEOMETRY | Rings row secondary 101.333 to 107.833; exception in seoul_production_checks.py |
| 43-I1 | Join touching pieces | GEOMETRY | seoul_rows_compact.py |
| 43-I2 | Remove pieces with no visible face | GEOMETRY | seoul_rows_compact.py |
| 43-I3 | Roof, spines, hangers, dry zone follow | GEOMETRY | seoul_roof.py, seoul_production_spines.py; Roof.DryZone in SeoulShowPlan |
| 43-I4 | Scope limits | PROCESS | Scope |
| 43-I5 | Checks once at the end | PROCESS | Process |
| 43-I6 | Delivery | PROCESS | Process; live BuildVersion is a Studio read |
| 43-I7 | Rules | PROCESS | Process |

### Brief 44: beams

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 44-A1 | Lasers 5x thicker, at full brightness | SUPERSEDED | Width live: Kit Beams LaserWidth 5, VenueRigSession.luau:213-215, LaserFan.luau shoot. Brightness replaced for coloured beams by 46-46, code on b2-46-rows; at the pin Kit still LaserBrightness 10000 |
| 44-A2 | Cones reach the floor | LIVE-CODE | StadiumCones.luau:444-483 raycast and clip to plane; Kit ConeReach 450. How it looks is Play |
| 44-A3 | Cones open at 35 degrees | SUPERSEDED | 46-29: HeadAngle 14 |
| 44-A4 | Each cone a ring of about 6 beams, FaceCamera off | LIVE-CODE | Kit ConeBeams 6; StadiumCones bind builds ribbons |
| 44-A5 | A soft glow patch where each cone lands | SUPERSEDED | Reshaped by 46-29 and 46-34; path live at StadiumCones.luau:485 |
| 44-A6 | Haze: light always, thick during sets | LIVE-CODE | VenueRigSession.luau hazeOf; StadiumHaze.luau:88,162-163 Rate, Transparency |
| 44-A7 | New rings' heads wired in | LIVE-CODE | SeoulManifest over Head rows (r 119, 143); StadiumRig; counts by 46 |
| 44-A8 | Haze follows the music's energy | LIVE-CODE | VenueRigSession.luau energy = frame.energy then StadiumHaze.write |
| 44-A9 | New rings' heads move as spokes | LIVE-CODE | 16 azimuths with 3 heads each, zones sector.1 to 6 (my count); phase in SeoulManifest |
| 44-A10 | No capture in the Play run | PROCESS | Process |
| 44-I1 | Per-venue values named in Kit | LIVE-CODE | Kit.ShowVenues.hanmadang.Beams; VenueBeams.of |
| 44-I2 | Client-side; nothing replicates | LIVE-CODE | Cones folder under workspace on each client; no remote |
| 44-I3 | Checks and one Play | PROCESS | Process; reported by b2, not reproduced |
| 44-I4 | Delivery | PROCESS | Process |
| 44-I5 | Rules | PROCESS | Process |

### Brief 45: prepared shows

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 45-S1 | Specify the smallest prepared-data contract | LIVE-CODE | club/client/PreparedSceneData types; PreparedTracks.luau:7-18 checks kind, schema, input version |
| 45-S2 | Compiler and loader on the contract; independent validation | LIVE-CODE | VenueTrack.compileNumerics; VenueShow.luau:302 |
| 45-S3 | One song, then the shipped repertoire and variants; compiler kept as oracle | LIVE-CODE | PreparedNumerics: 33 Hanmadang, 10 Eclipse keys; VenueShow.luau:11 offline oracle |
| 45-S4 | Suites, parity, determinism, seek, re-entry, ratchet | PARTIAL | Focused suites I ran are under 'What I verified'. Determinism and the full set not re-run; rave.sh not run |
| 45-S5 | Artifact size and dependency coverage | LIVE-CODE | README.md:171-175 records it; numerics_manifest.json; Index fingerprints. Its 44 pairs and 68 files are from before 46-23 (43 pairs now, 67 entries in the folder) |
| 45-S6 | Integrate; fresh Play; independent review | UNVERIFIABLE-OFFLINE | delivery/moonlight-play.md and source-review.md exist. Their result needs Play |
| 45-A1 | Saved data present for every shipped input and variant | LIVE-CODE | All 23 + 10 Hanmadang keys have files (33), ECLIPSE 10; deletes 46-23 (HanmadangStadiumDrivingTechno in git log) |
| 45-A2 | Cached and authoritative outputs agree | PARTIAL | Suite 'prepared' run (see below). Parity for scene families and comfort not run by me beyond it |
| 45-A3 | First entry and re-entry don't run the planning loops; cost reported against 91.061 s | UNVERIFIABLE-OFFLINE | RaveRigVenue.luau:210-211 has no warm-up and PreparedTracks.get only; VenueShow.luau:306-308 rejects a shipped track with no data. The measured cost is in README:213; only Play reproduces it |
| 45-A4 | Size, invalidation, fallback, regeneration documented | LIVE-CODE | README.md; tools/generate_numerics.py; club/tests/prepared_freshness.py |
| 45-A5 | Required checks pass, no gate tampering | PARTIAL | Code-quality gate not run by me here. Baseline changes on main were not audited in this sweep |
| 45-A6 | No geometry, streaming or design changes | PROCESS | A scope limit. Item 46-30 later changed movement data under its own answer |
| 45-I1 | Cover all shipped tracks; shared mechanism | LIVE-CODE | As A1; Index.get(venueId, trackKey) per venue |
| 45-I2 | Preserve timing, scenes, seeds, limits, forced scenes, seeks | PARTIAL | Forced scene read in VenueRigSession.luau; seek by VenueStep.jumped. Parity beyond the suite not checked by me |
| 45-I3 | Static inputs prepared; runtime inputs bound | LIVE-CODE | VenueTrack compileNumerics; levels, comfort, time read each frame in VenueRigSession renderer |
| 45-I4 | Offline generation; Rojo-mapped modules; no startup work | LIVE-CODE | generate_numerics.py; RaveRigVenue 'no background preparation to stop' |
| 45-I5 | Stale or missing data rejected; bounded fallback | LIVE-CODE | PreparedTracks.luau:12-15 assert; VenueShow.luau:306-312 reject or dev compile with a warning |
| 45-I6 | Measure bytes, modules and load cost | PARTIAL | On-disk 20 MB and 67 entries (my count, at pin). Load cost is the report's, Play only |
| 45-I7 | No streaming, Palette, Lighting or geometry change | PROCESS | A scope limit |

### Brief 46: lights and lasers

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 46-A1 | Remove two thirds of ring lights: 48 ring, 24 pylon | LIVE-CODE | Rows: Head ring 48, pylon 24; manifest pin club/tests/show/seoul_manifest.luau:4,14; built fixtures at the plan's rows. Live count is a Studio read |
| 46-A2 | Colours follow ECLIPSE's rules on heads, cones, pools and lasers | LIVE-CODE | VenueRigSession.luau:243 paletteOf; StadiumRig.luau:311; VenueColours.luau:107,112. The user then asked for more: 46, 49 IN-FLIGHT |
| 46-A3 | 44 new lasers: 72 in all | GEOMETRY | Laser rows: pylon Out 16, Wall 16, Speaker 16; ring Out 12, Down 12 (my count); seoul_production_laserrows.py |
| 46-A4 | Every beam stops at first hit, stays above head height | LIVE-CODE | StadiumLaserStops.luau; BeamCast.luau:43 length; BeamLimit.luau; the fixed rise in LaserFan's header holds the height. Scan clip on b2-46-scan |
| 46-A5 | 12 new ring lasers on the outermost ring | GEOMETRY | 12 at r 149, z 93.8 (my count) |
| 46-1 | Which ring heads go: every third, same azimuths | GEOMETRY | 16 azimuths, 3 heads each |
| 46-2 | New lasers are built fixtures; aims per row | GEOMETRY | seoul_production_lasers.py |
| 46-3 | Hit test: end at first hit; no recast when still | LIVE-CODE | LaserFan.luau:136-146 due, refresh, fire; LaserSystem aimBeam; BeamCast.length; StadiumLaserStops lists |
| 46-4 | Head clearance | LIVE-CODE | seoul_production_checks.py:57,154-185 checks built aims; LaserFan fixed rise |
| 46-5 | Cones stop at the floor | LIVE-CODE | StadiumCones.luau:461 clip to floorY; ConeShape planes |
| 46-6 | Laser streaming limit | LIVE-CODE | BeamLimit.allowed; LaserFan.new limit; StadiumLaserStops.limitOf |
| 46-7 | Colour wiring | LIVE-CODE | VenueColours; warning path gone with StadiumLasers |
| 46-8 | Movement data procedure | PARTIAL | Regeneration: Index fingerprints. Suite 'prepared' run. --check on generate_numerics not run by me |
| 46-9 | Keep the look otherwise | SUPERSEDED | Item 29 |
| 46-10 | One laser firing step | LIVE-CODE | LaserSystem.luau; callers: ClubRigFixtures, LaserAims, LaserFan, RaveRigRoom, RaveRigSession (grep); BeamCast |
| 46-11 | One laser system, the whole refactor | LIVE-CODE | RaveRigLasers and StadiumLasers gone (33ede7a7), ClubRigLasers 28 lines. ECLIPSE look is Play |
| 46-12 | The deletes | LIVE-CODE | git log deletes 37 SharedFamilyScene files and the two laser modules; the 22 left are referenced by Hanmadang files (grep 33 of 33), so they are the regenerated set |
| 46-13 | Fix the old failures too | LIVE-CODE | My seoul_plan.py --check: see 'What I verified' |
| 46-14 | Roof fixes | GEOMETRY | seoul_roof_checks.py limits, seoul_roof_skin_checks.py; deck check on real rows |
| 46-15 | Tower fixes | GEOMETRY | seoul_towers_roof_seat_checks.py |
| 46-16 | The laser and client work ships first | PROCESS | Process |
| 46-17 | Speed first | PROCESS | Process |
| 46-18 | Hanger tops: sloped saddle | GEOMETRY | house.rigging.hanger_saddle 30 ids; seoul_production_rig.py:50 |
| 46-19 | No trial for the rig delivery | PROCESS | Process |
| 46-20 | Part lock the stadium's walls and structure | GEOMETRY | seoul_stadium.py:331 structural_all; seoul_roof.py:755; rig frame rows. The locks gate is a Studio run |
| 46-21 | DJ staircase blocks the lift exit | SUPERSEDED | Item 27 |
| 46-22 | Stadium DJs aren't animated | LIVE-CODE | VenueStage.luau setAct, settleDj, dance.perform; VenueDance enlist. Played result reported, not reproduced |
| 46-23 | Remove the song | LIVE-CODE | Kit has no DrivingTechno key; file deleted in git log |
| 46-24 | Run speed 1.4 | LIVE-CODE | Kit.luau:566 SprintScale 1.4; player/Sprint.server.luau |
| 46-25 | Four DJs on stage, swapping | LIVE-CODE | Kit OnStage 4; VenueStage.luau swapOf; DjSwapRoute.luau:88 green room; DjSwaps; DjSwapWalk |
| 46-26 | The roof's leftovers accepted | GEOMETRY | seoul_roof_checks.py limits |
| 46-27 | Delete the stage lift | GEOMETRY | No StageLift in lifts, context, build, sky (grep). Spiral only |
| 46-28 | Staff pit teleport kept, stop off the stair | LIVE-CODE | StaffStops StagePit_PIT; LiftFields.stops; SkyTeleports |
| 46-29 | Narrow beams: HeadAngle 14, ribbons 1, ConeT 0.9, PatchT 0.8, PatchHaloT 0.93 | PARTIAL | HeadAngle 14, ConeBrightness 1, ConeT 0.9 in Kit. Missing: Kit has PatchT 0.7 and PatchHaloT 0.88, stronger than the user's starting values (e9744d25, no recorded answer; item 44 leaves it for the user's look) |
| 46-30 | Spread the overhead lights' aim | LIVE-CODE | SeoulManifest.luau:186,236 footprint; Show/Aim.luau:237-241 applies it; caf8ffe0, 86861ad2. PreparedNumerics regenerated |
| 46-31 | Director's calls | PROCESS | Recorded calls; fade at reach is LaserSystem's |
| 46-32 | Convergence spreads; HeadRange rises | LIVE-CODE | 96308822; Kit HeadRange 220; VenueBeams.kit |
| 46-33 | Three deck rows stay | GEOMETRY | Recorded in seoul_roof_checks.py limits |
| 46-34 | Softer shine; upward faces only; one gradient; SpotLights off | PARTIAL | Upward only: ConeShape.landsOn, StadiumCones.luau:485. One gradient: ConeShape.poolKeys. SpotLights off: StadiumHeads.luau:304. Missing: 'dimmer'. e9744d25 moved PatchT from 0.88 to 0.7 after the request |
| 46-35 | True blue in quiet moments | PARTIAL | Wash path live: club/client/RoomWash.luau:50-51 reads the floor and its write rescales the ambient mix (2f78aee6); VenueColours.frame reads bus wash. Missing in the stadium: glowsticks. club/client/StickColor.client.luau:31 binds to ClubLife, ECLIPSE boxes and CrowdFolder only, with no VenueHere, so stadium sticks keep their own colour |
| 46-36 | Stadium LED strips and bars animate; tower lines; all take the accent | LIVE-CODE | Merged at the pin (6bf4d686, a2967fc7, 49cd7cd3): StadiumStrips.luau:378, ClubRigLed.luau:74. Not the underside lines: item 47 |
| 46-37 | Confetti, CO2, fog in the stadium; STAFF follows the venue | LIVE-CODE | Merged (a481ad1f): club/ClubLights.luau:77,101 stamps the venue the staff member stands in (VenueAt.find, configFor); StadiumBlasts.luau:141-155,201-216 reads and fires; PanelLights channels. Look and chest-height check are Play |
| 46-38 | BLACKOUT, STROBE, SWEEP follow the venue | IN-FLIGHT | b2-46-cues (75941980, 4fba60ba). On main nothing yet: ClubLightsRig is ECLIPSE's |
| 46-39 | Stadium lasers move far more: festival rig | IN-FLIGHT | Partly merged (3be60357, 832e80f3). Two-axis scan, stadium rows and ring chase on b2-46-rows, b2-46-scan. At the pin LaserFan.luau:17 still doesn't read the ray's y |
| 46-40 | Crowd and DJs follow the music | LIVE-CODE | Merged (a3cfdca3): VenueDance.luau:245-280 two ClubDance controllers on the venue's beat source; VenueStage peak drops |
| 46-41 | Drum washes, haze cabinets, reveal strips run | LIVE-CODE | Merged (6c7f67f4, a7402687): StadiumFixtures.luau:261-278; StadiumStrips reveals |
| 46-42 | Shake, player dancing, DANCE HUD in the stadium | LIVE-CODE | Merged (0d84fe33, 0d253434, cf302d64, 1d6ef935): ClubShake.client.luau:310-319; DanceHudVenue; DancePlay; DanceTempo |
| 46-43 | Sky bars taking orders: parked | PROCESS | The user left it unticked; recorded only |
| 46-44 | Director's calls from the sweep | IN-FLIGHT | Forced scene merged: VenueRigSession.luau rig attribute ForceScene. Wording on b3-words; item 48's list on main after the pin |
| 46-45 | THROW in the stadium; HUD disc breathes with the rig | IN-FLIGHT | b3-throw (017a9f9e). On main only the words (c230b6fd is docs only). club/ClubThrow.luau:231,301 still checks ECLIPSE's boxes alone |
| 46-46 | Lasers mostly in colour | IN-FLIGHT | b2-46-rows (LaserBrightnessColour = 4). On main only words: f53b8b07 and 94213610 are docs only; Kit still 10000 at a5f54020 |
| 46-47 | Rings' underside strips take colour | IN-FLIGHT | b2-46-under (5821abe3, one commit past the pin). 7b5a0c1c is docs only |
| 46-48 | Fix list calls and placeholders (after the pin) | IN-FLIGHT | Text landed at 85b7e290 past my sha; not traced |
| 46-49 | Stadium lights mostly in colour (after the pin) | IN-FLIGHT | Text landed at a5f54020 past my sha; code on b2-46-colourall, b3-hype. Not traced |
| 46-CD1 | Focused suites, plan checks, gate | PROCESS | Process |
| 46-CD2 | Trial builds | SUPERSEDED | Items 19, 17 |
| 46-CD3 | One Play in TestPlace2 | PROCESS | Moved after the turn by item 19 |
| 46-CD4 | Delivery by moonlight-writer | PROCESS | Process |
| 46-CD5 | Rules | PROCESS | Process |

### Brief 41: venue items

| Item | Promise | Status | Evidence |
|---|---|---|---|
| 41-A3 | First increment; the stadium out of scope | SUPERSEDED | Answer 23 and item 21 brought venues in |
| 41-A15 | Shake, DJs, dancers, NPCs read the beat (the stadium by 46-40, 42) | LIVE-CODE | VenueDance.luau:245-280; ClubShake.client.luau:310-319; VenueStage DJ acts. Club NPCs: the stadium has none besides crowd and DJs |
| 41-A21 | The shake pulses on the beat grid (in the stadium by 46-42) | LIVE-CODE | ClubShake.client.luau:317-318 readVenue for here ~= DEFAULT; ClubBeatPlace.source(venue) |
| 41-A22 | Players' own dances follow the shared beat (in the stadium by 46-42) | LIVE-CODE | player/client/DancePlay.luau:3-17; DanceTempo.grid(key, venue); DanceBounce.client.luau:41-42 |
| 41-A23 | More than one venue: own rig, zone, scene plan, off switches, no copied scripts | PARTIAL | Rig, zone, plan and no copies: read. Missing: own off switches. Kit.luau:8414 Show = CL.Show. Answer 143 asked for ECLIPSE's settings, not for sharing the switch |
| 41-A27 | Finish families; writers from the venue session; Haze and Blasts on | LIVE-CODE | VenueRigSession.luau ledsWrite, RoomWash.write, StadiumFixtures.write; StadiumBlasts on the show frame |
| 41-I21.1 | Declared once in Kit, venues table | LIVE-CODE | Kit.luau:8294 Kit.ShowVenues |
| 41-I21.2 | Rigs carry a venue id, found as they stream | LIVE-CODE | SeoulShow.luau Show.rig; club/client/VenueRigs.luau; RigWatch |
| 41-I21.3 | Own manifest, bus, ShowCore, scene plan, track source | LIVE-CODE | RaveRigVenue.luau:210-211 over venue.Manifest and Room; RaveBuses.of; PreparedTracks per venue |
| 41-I21.4 | One copy of each rig script per rig | LIVE-CODE | RaveRig.client.luau picks VenueRigSession for a rig with no ClubRig script |
| 41-I21.5 | Server DJs, dancers, NPCs per venue on its music | LIVE-CODE | ClubLifeVenues.luau:106; VenueDance music tick on the zone player |
| 41-I21.6 | Owners | PROCESS | Ownership |
| 41-I21.7 | Order: contract first | PROCESS | Process; docs/detail-notes/show-control/venues.md |
| 41-I21.8 | Proof: two synthetic venues, one Play | PARTIAL | studio/club/tests/clublifevenue.luau:3,58 two synthetic venues for the server side; suite named in the brief's proof not re-run by me for the client side. Play result is a report I can't reproduce |
| 41-Rule | Out of scope: the stadium, this session | SUPERSEDED | Answer 23 |
| 41-Line18 | The archive's venue-stadium.json as source | PROCESS | Source note |
