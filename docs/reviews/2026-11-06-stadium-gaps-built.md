# Stadium gaps, from what was built (한마당 Hanmadang; read-only audit, 2026-11-06)

**Read at:** origin/main 7b5a0c1c, exported to a scratch folder. main moved to bd29cf00 during the audit, so I re-read that diff: no `SeoulPlan*` or `SeoulShowPlan` file changed, and no finding below changed. Its `VenueRigSession` change is the DANCE disc's Swell. Line numbers are at 7b5a0c1c.

**Method:** I decoded the generated `SeoulPlan*.luau` rows, not the Python, and tabulated every model, part name, component, finish, flag, tag, attribute, light, beam, gate, emitter, sign and seat. Then I searched each name in the runtime folders. `seoul_plan.py` builds part of the set at build time, so a Luau mark (`SeoulShow`, `SeoulTowers`) counts as a write. The earlier search missed strips because it started from code. This one starts from rows.

## Verdict

Findings, by what a player would notice: 2 High, 5 Medium, 6 Low.

| What | Count |
|---|---|
| Parts in the plan | 115,454 (Site 5,556, Stadium 8,964, Production 11,491, Towers 17,386, Below 23,085, Roof 48,972), plus the towers' derived facade and 344 Site pieces |
| Neon parts | 4,665: Site 6, Stadium 659, Production 818, Towers 1,728, Below 1,310, Roof 144 |
| Neon parts the show writes | 1,002: 247 rig strips, 455 tower lines, 180 reveals, 24 bar lenses, 24 wash lenses, 72 laser lenses |
| Attribute or tag names with no runtime reader | 12 of 22 |
| Kinds of row or part that look functional with no reader | 13 (bold in Part 1's table) |
| Screens, LED walls or scoreboards | 0 |
| Spaces with nothing to do but walk or sit | 6 of 12, plus the roof, which has no route |

## IN-FLIGHT: brief 46 items 36 to 47 (and 48, 49, added while I read)

Status from the commits at 7b5a0c1c, read in code and not played.

| Item | State on main | Evidence |
|---|---|---|
| 36 strips, bars, tower lines | Code on main | 6bf4d686, 49cd7cd3; `StadiumStrips.luau:167`, `SeoulRoom.luau` domains |
| 37 confetti, CO2, fog | Code on main | a481ad1f; `StadiumBlasts` |
| 38 BLACKOUT, STROBE, SWEEP | **Not started** | `ClubLights.luau:10-11`: "every other kind has no stadium receiver" |
| 39 lasers far more | Partly | 3be60357, 832e80f3; the pylon landings' head clip is still to come by its own commit message |
| 40 crowd and DJs on the music | Code on main | a3cfdca3 |
| 41 washes, cabinets, reveals | Code on main | 6c7f67f4, a7402687; `StadiumFixtures`, `Show.Families` Wash and Haze true at `Kit.luau:7850-7861` |
| 42 shake, dancing, DANCE HUD | Code on main | 0d84fe33, 0d253434 |
| 43 sky bars | Parked by the user | The brief |
| 44 sweep's calls | Partly | Owners 04c629a2; forced scene 6c7f67f4; the fix list is b3's, still open |
| 45 THROW, disc | Code on main | c230b6fd, then 017a9f9e |
| 46 lasers in colour | Code on main | f53b8b07, 94213610 |
| **47 ring undersides** | **Docs only** | `git show 7b5a0c1c --stat` touches only the brief: item 47 is recorded with an owner, with no code yet. See finding 1 |
| 48, 49 (new) | 48 is calls; 49 ("rings' undersides take the accent") has no code at bd29cf00 | The brief |

## Findings, ranked by what a player would notice

### High

**1. IN-FLIGHT, High: the 247 ring underside strips have no writer.**
`RingLines`, chunk at `seoul_production_rig.py:215`, written at `:809`. All 247 parts are `K:SeoulTowers.TowerWhite` with no `ShowDomain`, `ShowSample` or `ShowFixture`. The only runtime mention of them is a comment naming what lasers ignore (`StadiumLaserStops.luau:11`). Brief 46 items 47 and 49 ask for colour, recorded with an owner, with no code yet.
- **Scenario:** a player on the floor looks up during any drop. The rings' sides change colour, and the undersides directly over their head stay fixed white.
- **Direction:** these need a domain and samples, which is plan data, or a run the client can bind by another route. That's the owner's call.

**2. High, promised: the sky bars look open and can't serve anything, and they are the only reason to linger on the three sky floors.**
Three bars with 24 stools and 32 lounge seats. `BarAnchors` is recorded for all three and read by nothing. The plan has 0 `TabletPlaces` and 0 `TabletSeats`, and `DalbitFood` and `DalbitBars` have no stadium reference. Promised by brief 42 answers 27 and 31 as "later"; parked by brief 46 item 43.
- **Scenario:** a player rides about 2,300 to 2,800 studs up, sits at the bar and gets no prompt to order, no bartender and no music (table below).
- **Direction:** the user's own parking stands; this is here so the sky floors' emptiness is judged with it in view.

### Medium

**3. Medium, IN-FLIGHT: a staff member in the stadium pressing BLACKOUT, STROBE BURST or LASER SWEEP changes ECLIPSE, not the stadium.**
`ClubLights.luau:10-11`: "CONFETTI and FOG BLAST go to venueId's Configuration ... every other kind has no stadium receiver and goes to ClubLife whatever venueId says."
- **Scenario:** staff press BLACKOUT on the deck. Nothing happens there, and ECLIPSE, about 1,600 studs away, goes dark.
- **Direction:** item 38, already answered.

**4. Medium: the 24 LED bars' strobe lights never fire, and the stadium has no strobe path at all.**
24 `kit:ClubStrobe` SurfaceLights built off (`seoul_production_fixtures.py:49, 108`). `StadiumStrips` binds a bar's lens only (`StadiumStrips.luau:214`, `takeLens`) and never touches its light. `Show.Families.Strobes` is true for the stadium (`Kit.luau:7855`, through `Show = CL.Show`), but `VenueRigSession` builds only `RoomLed` and `RoomWash`, never `RoomBus` or `RoomStrobe` (`VenueRigSession.luau:88, 399-402`). So nothing computes a strobe there, and ECLIPSE's reader (`ClubRigLook.luau:77-78`) has no stadium twin.
- **Scenario:** a scene that strobes the room in ECLIPSE flashes only the bars' own lenses here, and no light lands on the crowd.
- **No recorded answer retires these.** Item 36 covers "the bars", which the lens work meets. Direction: decide whether the stadium's strobes run on these lights.

**5. Medium: the roof's night glow and the terrace bollards are on at noon.**
139 `GardenUplight` (`seoul_roof_dims.py:83`) and 51 `GardenBollard` (`seoul_towers_terrace.py:58`) are the kinds `Kit.Atmosphere.DayNight.kinds` switches (`Kit.luau:10106`), but only a part tagged through `Kit.dayNight` is switched (`Kit.luau:10122-10135`). Every section has 0 `PartTags` rows, and neither `SeoulRows` nor any `seoul_*.py` names DayNight. Rows build them `Enabled` and nothing changes that. The 113 Site lamps go through `StreetKit.lamp:111`, so they do switch.
- **Answer 126's words:** "The ceiling glows at night".
- **Scenario:** at noon the terrace's bollard lenses glow and the oak has its uplights on. It reads least under daylight, which limits how far a player would notice.
- **Direction:** the row builder has no route to the tag.

**6. Medium, LIKELY promised: the client's DJ gear sequence has no stadium path.**
`DjGear.client.luau:536` reads only ClubLife's crowd folder (`Kit.luau:5779`, `DalbitCrowd`), while the stadium's bodies are in `HanmadangCrowd`, and the file has no venue reference. So ECLIPSE's mix, fader, filter and crate moves don't run here. The stadium's DJ acts are dance moves (`VenueStage.luau:249-258`) and the headliner's hands-up (6fa56872). The 10 counters' 20 platters, 60 faders, 80 knobs and 30 screens stay plain parts. Brief 42 answer 29 says the stadium's DJs "use the shared per-venue consumers"; no answer names the gear acts, hence LIKELY.
- **Scenario:** the headliner dances at a console and never reaches for it.
- **Direction:** ask whether a stadium DJ should work the gear as ECLIPSE's does.

**7. Medium: 180 small white Neon points stay lit through every dark moment.**
Each moving head's lens, 72: `StadiumHeads` binds the lens only to find its SpotLight and beams (`StadiumHeads.luau:107-113, 180-182`) and writes neither its Colour nor its Transparency, unlike ECLIPSE's heads (`ClubRigHeads.luau:182-183`) and the stadium's lasers (`LaserSystem.luau:148, 205`). Each head's `Display`, 72 (`seoul_production_fixtures.py:571`). Perimeter monitor lenses, 24, and rig sensor lenses, 12 (`:922-924`; the archive marks both `physical: False`).
- **Scenario:** on a blackout scene or between sections, 72 heads keep a bright white lens and a white display, and 24 masts on the floor at r 220 keep a white point. In a violet scene the lens stays white at the root of a violet cone, which is against item 49's direction.
- **Direction:** decide which of them go dark and take colour with the show.

### Low

**8. Low: 24 megacolumn corner strips stay fixed white, and no item names them.**
24 `K:SeoulTowers.TowerWhite` parts in `Frame.Columns`. Answer 63 made them steady, so this isn't a defect against the letter of it. But item 36 says "No LED strip is animating" and "Every LED strip in the stadium animates", and items 47 and 49 now move the ring undersides, the same answer's other half. These will be the last white strips in the room.
- **Direction:** ask whether item 47's change covers them.

**9. Low: 407 warm Neon parts round the drum are steady on a builder's decision, not a user's.**
`cornice_glow` 120, `foot_glow` 88, `arch_glow` 79 and `cove` 120, with no writer. The answers say "lit" (15, 55), and only brief 42's builder decisions call them architecture light (`42-seoul-2100.md:807`). Answers 87, 103 and 125 do make the tower foot rings, warm ribs and roof light lines steady and "not a show run", so those are settled. These aren't.
- **Scenario:** the user reads the fins' lit cornice as another strip that doesn't play. They raised this exact kind of gap in item 36.
- **Direction:** one question to the user; no change implied.

**10. Low: attribute and tag names written and read by nothing** (table below). No player effect. Direction: leave or drop at the next rebuild of each section.

**11. Low: 7 fields of the client's fixture rows have no client reader:** `Sector`, `Mount`, `Aim`, `Fan`, `Rise`, `Reach`, `AimSpeaker`. They were used to build the laser targets, and the client reads built attachments.

**12. Low: 18 plan tables have no runtime reader:** Sensors, Monitors, BarAnchors, LobbyOpenings, Terraces, BelowHeads, Crowns, FacadeCount, DrumRecord, StageRecord, omitted, StaffSpots, StageLevels, RaftSlots, Risers, Drainage, SkyFloors, PartEstimate. They are records for other generators and checks, so this is listed for completeness.

**13. Low: the riser hatches' 8 models are fixed, propped open by design** (answers 108, 111). Listed so nobody hunts for them.

## Part 1: built things and their readers

### Attributes and tags

"Writes" counts instances. Readers are runtime folders only (`club player lifts npc sky sound streets display first services`), not tests, build or gates.

| Name | Writes | Runtime reader |
|---|---|---|
| `ShowDomain`, `ShowSample` | 702 parts each (247 rig, 455 towers) | `StadiumStrips.luau:167` |
| `ShowVenue` | 1 rig, 47 runs | `RaveRig.client.luau:254`, `StadiumStrips.luau:187` |
| tag `ShowRig` | 1 | `RaveRig.client.luau:258` |
| tag `ShowFixture` | 47 | `StadiumStrips.luau:326` |
| `FixtureFamily` | 324 | `StadiumRig.luau:103`, `StadiumLaserStops.luau:133` |
| `FixtureId` | 324 | Only a warning check on heads, `StadiumRig.luau:245` |
| `Pivot` | 144 | `StadiumHeads.luau:103` |
| Door attributes through `Walls.swing` | 72 gates | Each gate's own `DoorSwing` clone, `Walls.luau:234` |
| Interior tag | 145 zones | `SkyCycle.client.luau:384` |
| **`ShowRun`** | 47 | **None** (only `VenueNames.luau`'s comment) |
| **`FixtureGroup`** | 324 | **None** |
| **`FixtureSector`** | 324 | **None** |
| **tag `SeoulNonShow`** | 36 | **None**, `seoul_production_fixtures.py:78, 924` |
| **`Station`** on models | 20 (Counter, Reveal) | **None**: the runtime's `Station` is the plan row's field |
| **`FacingYaw`** | 10 | **None** |
| **`RouteId`** | 12 | **None** |
| **`SourceObjectId`, `SemanticGroup`, `ComponentType`, `PlacementGroup`** | 115,454 parts each, plus 52 tower models | **None**, and no gate reads them. Answer 39 item 7 asked for them, so they are by design |
| **root `BuildVersion`** | 1 | **None**: the sky's `BuildVersion` is a different StringValue |

`BindingKey`, which the brief names, is a plan row's field, not an attribute: read by `SeoulRoom`, `SeoulManifest`, `StadiumFixtures`, `StadiumLaserStops` and `StadiumBlastsPlan`.

### Kinds of row or part

| Kind | Count | Behaviour |
|---|---|---|
| Moving heads (`Head`) | 72 | Run: `SeoulManifest`, `StadiumHeads` |
| Heads' SpotLights and built beams | 72, 144 | Off on purpose while cones draw (items 29, 34): `StadiumHeads.luau:304-308` |
| Lasers | 72, 360 target beams | Run: `LaserFan` |
| Rig strips | 30 runs, 247 parts | Run: IN-FLIGHT 36 |
| Tower lines | 17 runs, 455 parts | Run: IN-FLIGHT 36 |
| LED bar lenses | 24 | Run: IN-FLIGHT 36 |
| **LED bar strobe lights** | **24** | **No writer (finding 4)** |
| Drum washes | 24 | Run: IN-FLIGHT 41 |
| Haze cabinets' emitters | 8 | Run: IN-FLIGHT 41 |
| Platform reveals | 10 models, 180 parts | Run: IN-FLIGHT 41 |
| Speakers | 124 modules, 18 sound points | Sound from 18 hidden carriers (`SeoulProductionSound`); modules are geometry and a laser target |
| **Ring undersides** | **247** | **No writer (finding 1, IN-FLIGHT 47, 49)** |
| **Megacolumn corner strips** | **24** | **No writer (finding 8)** |
| **Head lens, head `Display`** | **72, 72** | **No writer (finding 7)** |
| **Perimeter monitors, rig sensors** | **24, 12** | **No writer, no sound (finding 7)** |
| **Drum cornice, foot, arch, coves** | **407 parts, 24 real lights** | **Steady (finding 9)** |
| Arrival canopy and lobby ceiling | 2, 1 light | Steady, architecture |
| Roof light lines, uplights | 144, 139 | Steady by answers 125, 126; uplights never switch (finding 5) |
| Tower foot rings, warm ribs | 200, 5 | Steady by answers 87, 103 |
| Roof-seat slots, crown recess slots | 396, 372 | Steady; answer 127 asks for a lit slot, and the recess slots have no answer saying either way |
| Lobby and sky coves, bar glow, downlights | 146 lights | Steady, architecture |
| **Terrace bollards** | **51** | **Lit all day (finding 5)** |
| Lit panels and people in the crowns | 25, 25 | Run: `CityLights` |
| Street lamps | 113 | Run: `DayNight` |
| Working gates | 72 (Site 2, Production 8, Below 62) | Run |
| Exit, entrance and terrace doors | 12 exits, 6 lobby leaves, 6 terrace leaves | Parked open, never move: exits by decision (`42-seoul-2100.md:809`); lobby and terrace leaves read from their positions outside the jambs |
| Lift doors, shafts, panels | 3 banks, 4 service and goods | Run: `SeoulBanks`, `LiftTowerRows` |
| Seats | Towers 172, Below 75, 5 Site benches | Run: `SeatPrompts` over `Kit.Seats.Roots` (`Kit.luau:11285`) |
| Signs | 689 rows | Static text, as designed |
| **Telescopes** | **21** | **No prompt or reader.** The house's portal telescopes (`Build/Service.luau:1146`) are also static, so this matches the house |
| **DJ gear** | **20 platters, 60 faders, 80 knobs, 30 screens, 40 task strips** | **No writer (finding 6)** |
| **Sky bar anchors** | **3 order points, 24 seats** | **No reader (finding 2)** |
| **Lobby desks** | **3** | **No staff, no prompt** |
| **Below's show-control and crew fittings** | monitor 88, screen 34, speaker 32, console 45, clock 7, vending 16, servery 18, fridge 12, diagram board 14 | **Scenery. Answer 23 says "fitted", which this meets. The 32 speaker parts carry no emitter** |
| **Dock truck, roll cages, tools, plant** | hundreds | **Scenery** |
| Turnstiles, ticket gates, escalators | 0 | Not built; the archive has none |

## Part 2: what a player meets

"Music" is how many of the 18 emitters are in range (`Kit.Sound.Placed.Hanmadang`, linear, near 60, far 340), computed from plan positions. Distance is the only rule in this code, so levels below ground hear the show through the floor. I didn't hear any of it.

| Space | Route | To do | Seats | Food or drink | Signs | Doors | Music (emitters in range) | NPCs |
|---|---|---|---|---|---|---|---|---|
| Boulevard end, plaza | Walk from the city | Walk, sit | 5 benches | None | Totem, tower names | None | 9 at the boulevard's end; 0 at the yard | **None near: walkers stop at x 666, cars at x 965; the plaza starts at x 1405** |
| Grand entrance, 12 exits | Open | Pass through | 0 | None | Bilingual | Parked open | 14 | Dancers arriving (from `Spots`, not played) |
| Concourse | Open | Walk | 0 | None | Wayfinding, stairs, exits | Open | Up to 18 | Dancers passing |
| Audience floor | Open | Dance, THROW, shake | 0, by design | None | None | None | 18 | Up to 120 dancers |
| Compounds, pylons | Gate, then ladder | Climb | 0 | None | Riser signs below | 8 gates work | Yes | None |
| DJ deck | Spiral stair from the pit only (item 27) | Stand at a counter | 0 | None | 무대 STAGE | None | 18 | 4 DJs |
| Pit, B1 corridors, B2 plant | 4 concourse and arrival stairs, 3 lobby stairs, service and goods lifts, risers | Walk, read | 75 in rooms | **None: canteen, vending and fridges are scenery** | 582 | 62 work | 18 at the pit, 7 at the dock (through the floor) | **3 DJs waiting in the green room only; no staff anywhere** |
| Dock, yard | Ramp, stair, goods lift | Walk | 0 | None | Bays | Work | 7 at the dock, 0 at the yard | None |
| Roof | **No route:** no stair, lift stop or door reaches it in the plan; answer 106 closes the only nearby link | Nothing, unreachable | | | | | | |
| Tower lobbies | Open from the concourse and the street | Ride a lift, sit | 60 | None | Directory, names | Parked open | 5, 3 and 1 at the lift lobbies; 0 at the street doors | **None, though each has a reception desk** |
| Terraces | Stair and lift stop | Walk, sit | 36 | None | None found but the lift's display | Parked open | **0 at the far side** | None |
| Sky floors | Lift | Sit, look; telescopes don't work | 76 | **Bars don't serve (finding 2)** | Tower plates | Open | **0: 2,268 studs or more from any emitter** | **None** |

### PROMISED in a brief, and not working

- **Sky bars take no order:** brief 42 answers 27, 31 and 79, parked by brief 46 item 43.
- **BLACKOUT, STROBE, SWEEP:** item 38 (IN-FLIGHT).
- **Ring undersides in colour:** items 47, 49 (IN-FLIGHT).
- **Lasers' pylon landings' head clip:** item 39's own note (IN-FLIGHT).
- **"The ceiling glows at night":** answer 126 (finding 5).
- **LIKELY:** DJs on the shared consumers including gear, answer 29 (finding 6).
- **Roof underside for the heads:** answers 126 and 140. Item 39 moves the lasers there; the moving heads stay open by the user's own note in item 39.

Promised and met, read in code: gates (answer 7), ladders are climbable as built and were played per answers 92 and 111, deck by the stair (8 and item 27), terraces by stair and lift (97), lift stops (49, 104), staff teleports (61, item 28), fitted rooms (23), telescopes and plates as objects (27), and benches (107).

### Expected of a stadium, not promised: ideas for the user, not defects

- **Food and drink for the crowd:** nothing to buy in the concourse or on the floor. The bars are the only food-shaped thing built, and they're at the top of the towers.
- **Somewhere to sit near the show:** 0 seats in the Stadium section. A standing floor is the design (`MAIN.md:56`); the concourse could still have benches.
- **Public toilets:** only the back-of-house changing rooms have them (`wc` 25 parts, `showers` 38).
- **Ticket gates or turnstiles:** none, and none in the archive. It would need care against "keep it fun".
- **People and traffic on the approach:** the extended boulevard and Hanmadang-gil have no walkers or cars. The walkers' farthest point is x 666.3. The traffic loops' corners stop at Saebyeok-gil, x 965 (`district_plan.py:106, 335-341`); the plaza starts at x 1405.
- **Staff in view:** the lobby desks, security booth, show control, canteen and sky bars have nobody in them. `SkyFloors` even records a `staffLane`.
- **Sound away from the bowl:** no music or ambience on the sky floors or outer terraces. `studio/sound` has no stadium zone but the placed music.
- **Something to do with the DJ gear:** a player at a counter can't touch anything.
- **Working telescopes** on the sky floors, which would also apply to the house's.

## Part 3: screens and displays

There are no big screens, LED walls or scoreboards in the stadium. This is the design: the archive says "Avoid relying on screens or advertising as primary visual identity. The space should feel theatrical even without a visible DJ branding screen" (`archive/prompts/MAIN.md:137`), and asks for "minimal screen content" in club mode (`:133`). `docs/detail-notes/seoul/*` plans none. No brief promises one, so it belongs with the ideas. The user may still want one; the city's `CityScreens.client.luau` (brief 34) is a working pattern, driven by a tag no Seoul row carries.

What does exist:

| Display | Count | Shows |
|---|---|---|
| Rig LED strips, LED bars, tower lines, reveals | 30 runs, 24, 17 runs, 10 | The show's levels and accent: IN-FLIGHT 36, 41. "LedWalls" in `SeoulRoom` means these, not a wall |
| DJ `player_screen`, `mixer_screen` | 20, 10 | Plain LED white, nothing |
| Head `Display` | 72 | Plain LED white, nothing |
| Below's `screen`, `monitor`, `console`, `clock`, `diagram_board` | 34, 88, 45, 7, 14 | Scenery; 16 screens carry a `kit:Panel` light |
| Lift floor displays and call panels | 3 banks, 4 lifts | Working: the lift system |
| Signs | 689 | Fixed bilingual text. No middle dot in any plan string (searched) |

## What I verified myself

- Decoded the plan at 7b5a0c1c with a scratch parser, cross-checked against the Luau: `ShowDomain` 247 and 455 match `ArchDomains`' 30 and 17 rows both ways, with no domain missing parts or parts missing a domain; fixture rows match `SeoulShowPlan`'s Head 72, Laser 72, LedStrip 30, LedBar 24, Wash 24, Reveal 10, Haze 8, Speaker 124.
- `python3 studio/gates/run_suites.py --only seoul_manifest --only seoul_room --only stadium_render --only seoul_towers_build --only lifts/tests/tower`: 6 passed, 0 failed, at bd29cf00.
- `PYTHONDONTWRITEBYTECODE=1 python3 studio/context/seoul_plan.py --check`: exit 0, 3291 PASS, 0 FAIL, at bd29cf00 (its plan data matches 7b5a0c1c).
- Music reach, walker reach (max x in `DistrictPlan.WALK`) and seat counts: computed from plan data.
- `git status`: this file is the only one I wrote. `2026-11-06-stadium-gaps-parity.md` is also untracked; it isn't mine.

## What I couldn't check offline

- Anything in Studio or Play, by the brief: what's live, how anything looks or sounds, whether a Neon part is really visible at distance, whether an emitter carries through a floor in play, and whether items on main are live.
- Whether every code-on-main item actually renders: I read the wiring and ran its tests, not the show.
- Part-level reach beyond the plan's checks: I didn't flood-fill the geometry, so "route exists" rests on the plan's routes and walk checks.
- Global weather audio on the terraces and sky floors: I didn't trace it.
- The towers' derived facade parts: not decoded, as `SeoulTowers` derives them at build.
