# The Sky Garden's move to SKY GATE's park: the plan (brief 67)

Owner: skygate-sky (Opus builder; `docs/builders/skygate-sky.md`). Brief: `docs/prompts/67-sky-garden-move.md`, which is
brief 66 step 2 (`docs/detail-notes/66/move-plan.md` sections 7 to 9). Written on main de6b098c4 (the park's crate
re-read on 611ca0fe5; no `tools/rs/seoul-facades` change between them).

**This is a planning-only deliverable.** Nothing is built, moved or merged from it until the user accepts it (brief 67
item 2). Its existence authorizes no code change; each step below starts only on the director's word after that.
Handoff workflow: excluded at the user's request (the project's standing rule: a builder's continuation record is its
area file, `docs/builders/skygate-sky.md`, updated at each phase end).

## 1. What the user decided, and what this plan settles

- Brief 64 item 14: "Essentially, transfer over the moonlight tower sky garden into the skygate park, and the moonlight
  skygarden roof painting into the sky gate void roof area"; asked move or copy, "Move to SKY GATE". The painting moves
  "with its tiles and its night glow, under that ceiling's colour and neon exception, which moves with it". "A
  follow-on brief covers moving the garden's runtime (the jeongja route, the tea service, the garden sound, the ceiling
  glow) and what floor 181 becomes."
- Brief 64 item 21: floor 181's garden and ceiling stay working "until the follow-on brief moves the runtime"; SKY
  GATE's park and painting are built now as geometry.
- Brief 66 answer 4: "Move to SKY GATE's park": its runtime moves first, in its own brief; floor 181 retires. Turn 2
  comes before brief 66 step 4 (the building's move, turn 3).

The outcome: every Sky Garden feature that players use works in SKY GATE's park (the tea at the pavilion, the garden's
sound, the painting's night glow, the updraft at its open edges, the visit and night goal), floor 181's garden is
gone from the place with its lift stops, and nothing that reads the garden breaks. Acceptance is section 9's Play
list after turn 2, plus the offline tests named in section 7.

Non-goals: SKY GATE's park geometry and planting (b6's and b7's, brief 64); skygate-sky's own fit-out of SKY GATE's
floors (brief 64 item 32, unchanged here except the points in section 5); the building's move (brief 66); the old
site's tidy-up (brief 66 step 6); interactive telescopes (neither garden has them).

## 2. How the pieces work today (from the surveys; file and line on main de6b098c4)

- **The lifts** (README section 22) are teleport rides between landings, not cars in shafts. Floor 181 is a house
  floor: `Kit.Lifts.Floors["181"]` (`studio/build/Kit.luau:10141-10148`, lobby
  `DalbitContext.SkyGarden.Core181.LiftLobby`) and the service lift's GARDEN stop (`Kit.Lifts.GARDEN = "181"`, 9617;
  `Service.Floors` and `Service.Landings`, 9974 to 9997). SKY GATE's park is reached by SKY GATE's own banks: the core
  bank's `SkyFloor` (z 1701, storey 128, two doors, named 전망대 SKY DECK like every tower's sky floor, `Kit.luau:10105`)
  and the legs' `LegPark1` and `LegPark2` (공원 PARK) (`studio/context/SeoulPlanTowers.luau:23694-23826`). Tower banks
  carry no NPCs (`tickets = false`, `LiftTowers.luau:448`) and their floors never enter `Kit.Lifts.Floors`.
- **The tea at the jeongja** (README section 24 "Jeongja route" and "Tablet place"): a player sits on a cushion; the
  tea table's `TabletPlace` Attachment (tag `DalbitTabletPlace`, attributes Place `Jeongja`, Key `Jeongja_1`, Name
  `SKY GARDEN`, built at `studio/context/SkyGarden.luau:408`) gives the MENU, whose PINE CLOUD TEA SET is the
  pavilion's only (`MenuData.luau:354-359`). The order is carried by a restaurant server: `LifePlaces.foodFloor`
  (`studio/npc/LifePlaces.luau:309-338`) picks the nearest service floor by height ("181"), `Kitchen.LiftRide["181"]`
  (set at `Kit.luau:15312-15326` only while GARDEN is a service floor) makes it a ride-along, the server rides the
  service car from 151 to 181 (`LifeWalkers.luau:55-160`), and walks `JeongjaRoute` (`studio/context/JeongjaRoute.luau`,
  registered by `DalbitBars/Bars.server.luau:408-428` as `FoodBus.setRoute(Kit.Lifts.GARDEN, ...)`) from the service
  door over the 11 stepping stones to the stand by the table. A CHECK is the same trip with no tray. NPC parties never
  sit at the jeongja (`LifeBuilding.luau:36`; `Kit.Venues` gives 181 no venue).
- **The only NPC move between places without a lift** is `LifeWalkers`' fallback `setOnto(LifePlaces.landing(to))`: a
  set-down at a house floor's landing (`LifeWalkers.luau:55-160`).
- **Sound** (`studio/context/SkyGardenSound.luau:24-66`): Wind, Water and Garden zones (birds by day, insects at night)
  placed from `SkyGardenPlan` (DECK, POOL, STONES, GUARD), faders tagged `DayNight`. **Weather**
  (`studio/sound/WeatherSound.server.luau:48, 105-113`): two drone hum points on the garden's guards and the
  `SkyGarden` area (full thunder, wet steps).
- **The ceiling glow** (README section 27; `studio/context/SkyCeilingGlow.client.luau`): one Model holds Kit.SkyArt's
  values as attributes, a `SkyCeilingQueue` clone and the client glow script; it recolours only tagged tiles that are
  its own descendants (449-453), names are roles, a tagged part with a Light is a spill carrier, and garden lights under
  the Model's parent dim with the wake (437-461). Only `SkyCeiling.build` clones the script.
- **The updraft** (README section 32; `studio/player/client/UpdraftRules.luau:155-254`): edges from Plan, Kit.Detail
  and `SkyGardenPlan`, through the axis-aligned `Kit.world`; owners `Dalbit.Building` and `DalbitContext.SkyGarden`
  (`Kit.luau:17363-17364`).
- **Saved player data** names the garden: `visits.SkyGarden` and `stats.skyGardenNights` in the Profile DataStore
  (`ProfileRules.luau:52, 67, 810-823`), and the TONIGHT goal id `TonightSkyGarden`, "SEE THE SKY GARDEN AT NIGHT"
  (`GoalsConfig.luau:141, 170`). The area is a box from `SkyGardenPlan` (`ProfileAreas.luau:14, 34, 48`), tried before
  `Street`. Removing the goal id while a save holds it throws (`GoalRules.luau:184`).
- **The build** (README section 17 item 7): `Build5o` builds the garden as its own kind; `Build5o.rootNames` asserts one
  `Kit.Lifts.Floors` lobby lies under DalbitContext (`Build5o.luau:71-84`), so dropping the 181 floor alone breaks
  every context and district swap. A context swap carries the live garden across (310-321), so retiring it means
  removing the live model in a turn. `JunctionAbove` is built `bare` (decks and columns only) because the garden owns
  its floor (`Context.luau:1921-1922`).
- **Frozen Python:** `SkyGardenPlan.luau` and `SkyCeilingPlan.luau` are generated by `skygarden_plan.py` and
  `skyceiling_plan.py` (frozen, `docs/ops/rules.md` "Tooling is Rust"). The Rust crate reads them
  (`study/park/data.rs`'s `park.json`, `luaupage/tests/real_pages.rs:174-190`, `seoul_towers_sky_values.py`). So the
  plans stay, and new park data comes from Rust. Retiring floor 181 needs no Python change.

## 3. What SKY GATE's park provides and lacks (the park survey; paths under `tools/rs/seoul-facades/src/`)

Live in MOONLIGHT from main's Rust towers (SKY GATE 21,956 parts, `docs/builders/b6-rust-facades.md:125-134`); b7's
garden items G1 to G9 are on branch `b7-64-detail` 01ce094a7, not yet on main (`docs/DIRECTOR-HANDOFF.md:32, 37`).

| Need | Provides | Lacks |
|---|---|---|
| Arrival | Core bank SkyFloor and legs' LegPark1, LegPark2, all z 1701; street to park by lift | No service stop; the stop reads SKY DECK |
| The pavilion | Main: plinth, floor, 4 posts, a 2.88 square centre block (`study/park/jeongja.rs:17-131`). b7 branch: railing with a 4.0 entry, tea set, 4 cushion Seats, 4 lanterns (`garden_fit/pavilion.rs`) | Cushions and railing until b7 lands; no `TabletPlace`: rows carry no Attachment, attributes or ObjectValue (the hooks are SkyArtTiles, LiftLobby, Heads, DoorLeaf: `page/hooks.rs:48-63`) |
| Walking | Walk sites collide; the walk test reaches the benches, pavilion and deck (`game/park.rs:43-63`; `tests/game_park_walk.rs`) | No route data; the water does not collide, so pathfinding may cross the pool, which the tray route must not |
| Lights | 15 `GardenBollard`, 4 `GardenUplight`, tagged for DayNight (`game/park/lights.rs`; `SeoulRows.luau:183-193`) | Lanterns and step lights until b7 lands |
| The painting | Tiles named by role, tagged `Kit.SkyArt.Tag`; Kit.SkyArt attributes on each of 16 block Models (`game/ceiling.rs`; `page/element.rs:139-158`); 5,795 parts; plane at 2,556.6, 855.6 over the park floor | No glow script or queue; attributes on 16 Models, not one; seams untagged; no spill; the spill's lights (Range 60) cannot reach the floor from that height |
| Sound | nothing | Wind, water, birds and insects; the hum points |
| Fall edges | Two glass guards with rails, closed to the legs (`game/park/guards.rs`) | No updraft edges |
| Seats | 12 bench Seats (derived) under DalbitSeoul, which `Kit.Seats.Roots` already covers | The 4 cushions until b7 lands |
| Streaming, show | Park, garden and ceiling elements Atomic; every row locked; the park plays in no show (`game/show/play.rs:16-19`) | Nothing needed |

Coordinates (Seoul plan x and y, height above the street; derived by the survey from `data/park.json` and SKY GATE's
placement, centre (1468.864, -616.338), yaw -209.037, to be re-derived by the code that uses them): the jeongja's
centre (1411.5, -601.0), floor top 1702.8; the pool's centre (1416.8, -591.5); the lift core's centre (1507.3, -584.2);
the SkyFloor teleport (1512.4, -576.7). The jeongja stands on an island in the pool, reached by the 11 stones from the
pool landing (`park.json` `stones`, `pool` landing [62, 74, 74, 82] in garden-plan studs).

## 4. Ownership (the checkpoint)

- **Behaviour kept:** an order at the pavilion is carried by a server who walks the stepping stones, never through the
  water; the CHECK the same; the tea set stays the pavilion's; the garden's sound, the night glow (its Neon exception
  moves with it, item 14) and the updraft at its fall edges; saved visits, night counts and the night goal carry over.
- **One owner per concept:**
  - The park's runtime data (the tray route, the staff set-down point, the sound points, the hum points, the updraft
    edge lines, the visit box) is generated once, from the crate's placed coordinates, into one page
    `studio/context/SkyGateParkPlan.luau` (new file; `studio/context` survives). b6 adds the page writer (the crate's
    page tooling is b6's); skygate-sky's package fills its content (`src/game/fitout/skygate_sky.rs` and its folder).
    Every runtime reader takes the points from that page, never its own copy, the way they read `SkyGardenPlan` today.
  - Boxes and lines in it are world values (a box as a centre CFrame and a size, the encoding gust-sky's step 1b
    uses for world boxes, `docs/builders/gust-sky.md` "Step 1b"), because SKY GATE is turned and `Kit.world` is
    axis-aligned. The readers reuse step 1b's box test, not a new one.
  - Where an order goes: today the nearest service floor by height. The park gets a **staff landing key** of its own
    (never a passenger stop, never in `Kit.Lifts.Floors`): its set-down point, its route in `FoodBus` and its
    `Kitchen.LiftRide` entry (RideAlong) are keyed by it, and the pavilion's TabletPlace names it in an attribute, so
    `LifeFood` takes the order's floor from the place, not from the nearest height. This also survives brief 66's
    move, which changes every house floor's height.
  - The painting's glow: the existing `SkyCeilingGlow` and `SkyCeilingQueue` run unchanged on one Model that holds
    the 16 blocks, with the attributes moved onto it from the blocks and the seams named `Seam` and tagged. b6's page
    hook does that (new hook kind in `page/hooks.rs`), and clones the two scripts from DalbitContext. The garden lights
    the glow dims are those under that Model's parent (to be checked against the tower's container layout).
  - The TabletPlace: a new page hook kind (b6's `page/hooks.rs` and `page/element.rs`) that builds the Attachment, its
    tag and attributes and the `Seats` ObjectValue to a SeatList of the cushions' Seats on b7's tea table; Tables'
    `syncPlaces` already finds every tagged place anywhere (`Tables.luau:658-690`).
- **Kept separate:** the house's passenger lifts and the tower banks stay as they are; no NPC rides a tower bank (the
  set-down is the fallback that already exists). `SkyGardenPlan` and `SkyCeilingPlan` stay as the crate's inputs.

| Work | Owner | Files |
|---|---|---|
| The pavilion's railing, tea table, cushions, lanterns, step lights, seating wall (G4, G6, G8) | b7 (lands `b7-64-detail`; the director's call on answer 14) | `tools/rs/seoul-facades/src/game/garden_fit*` |
| Page hooks: TabletPlace, the painting's one glow Model, seams tagged; the park page's writer | b6 | `tools/rs/seoul-facades/src/page/*`, `studio/context/SeoulRows.luau` |
| The park page's content (route, set-down, sound, hum, edges, box) | skygate-sky | `src/game/fitout/skygate_sky.rs` and folder |
| The tray route, Bars' registration, the staff landing key, `Kitchen.LiftRide` for it, `LifeFood`'s floor from the place | skygate-sky's implementers, one commit per area, each told to the area's owner (npc: gust-sky; food and bars: no builder, the director) | `JeongjaRoute.luau`, `Bars.server.luau`, `studio/npc` (LifePlaces, LifeFood, FoodBus), `Kit.luau` Kitchen and Npc sections |
| The garden's sound at the park, the hum points, the SkyGarden area box, the updraft at the park | skygate-sky's implementers (told to gust-sky, brief 66's owner for sound, player and sky) | `SkyGardenSound.luau` (re-pointed), `WeatherSound.server.luau`, `ProfileAreas.luau`, `UpdraftRules.luau`, `Updraft.server.luau`, `Kit.Updraft` |
| Floor 181 closed (section 8, question 4) | skygate-sky's implementer | `studio/context/Context.luau` (JunctionAbove) |
| The house lifts losing 181 and the service lift its GARDEN stop; `Build5o.rootNames` re-pointed; the lift tests | gust-sky (one held commit on `gust-sky-g`, agreed 2026-11-12) | `studio/lifts`, `Kit.Lifts`, `Build5o.luau` |
| The park's stop name (question 2) | b6 (rows) with gust-sky (`Kit.Lifts.TowerFloors`) | to be checked |
| The goal's words, only if question 2 goes against the recommendation | g2 | `DalbitGoals` |
| README sections 14, 24, 25, 27, 32; `docs/ops` build, gates, plan, release-check | skygate-sky (gust-sky for section 25's floor table) | `studio/readme`, `docs/ops` |

## 5. What moves and what retires

**Moves to the park (rebuilt there from the park page or the crate):**
1. The tea service: the TabletPlace on b7's tea table, the route from the core lobby's front over the paving, the pool
   landing, the 11 stones, the plinth, the railing's entry and the stand at the table, scripted point to point on the
   stones as today (`JeongjaRoute` keeps its legs and hops; only its data source changes); the server set down at the
   park's lobby and back (question 1).
2. The garden's sound: wind along the guards, water at the pool, birds by day and insects at night in the planting;
   built as a small streamed model under DalbitContext (no parts in b6's locked rows), faders tagged DayNight.
3. The two weather hum points, on the park's guards; the `SkyGarden` area box (name kept) round the park.
4. The painting's night glow on SKY GATE's painting (the scripts unchanged, section 4); the spill per question 3.
5. The updraft along both guards (the park's two open edges); its owner becomes SKY GATE's park element.
6. The visit, the night counter and the night goal: same names, so saved progress carries over.

**Retires (turn 2):**
1. The live `Workspace.DalbitContext.SkyGarden` (16,538 parts with its ceiling of 7,782, 50 lights, 16 Seats, 33
   sound instances; a studio-reader count of MOONLIGHT, 2026-11-12), by a context swap without the garden kind.
2. `Kit.Lifts.Floors["181"]`, `Kit.Lifts.GARDEN`, the service stop and its landing, `LiftHall.MoonFloors`' entry, and
   `/tp 181` with its TELEPORT chip (gust-sky's commit). The old `Kitchen.LiftRide[GARDEN]` gives way to the park key's.
3. `Build5o`'s garden kind; `SkyGarden.luau` and `SkyCeiling.luau` stop being built in the place, and the tests that
   build the whole garden (`build_mock_test.luau:1086-1115`, `skyceiling_test`, `seat_facing`, `mock_snapshot`'s
   SkyGarden root) retire with them or are re-pointed (the implementer reports which). `SkyGardenPlan`,
   `SkyCeilingPlan` and their Python generators stay as the crate's inputs.
4. `context.sums`' SkyGarden row; the OwnTower row is retaken with floor 181 closed.

## 6. Order of work

Each step starts after the user accepts this plan and the director releases it. Steps 1 to 3 run in parallel.

1. **b7 lands `b7-64-detail`** (already the director's call on answer 14): the pavilion's cushions, tea table, railing
   and lanterns. Steps 4 and 5 read its Seats.
2. **b6's hooks and the park page's writer** (section 4). A small change to the crate's shared surface, landed before
   skygate-sky's package rebases.
3. **gust-sky's held lift commit** (181 and GARDEN out, `Build5o.rootNames` re-pointed, the lift tests), on
   `gust-sky-g`, not landed alone (section 2: an in-between state asserts).
4. **skygate-sky's park page content** in its package, checked by the crate's own tests: the route's scripted legs
   clear the railing, posts, table and cushions (the checks floor 181's plan ran, section 24), the navmesh legs on
   walk sites and none over the water, the edges on the guards, the box round the park. Keep-outs first (the
   pavilion's entry and the stones' line), per `docs/ops/rules.md` "Construction architecture".
5. **The Luau runtime** (one implementer per area, offline tests first): the staff landing key and `LifeFood`'s floor
   from the place; `JeongjaRoute` and Bars on the park page; the sound model; WeatherSound, ProfileAreas, the updraft;
   floor 181's closing in `Context.luau`; the retired garden kind and tests.
6. **One landing for turn 2** carrying steps 3 and 5 together, after steps 1, 2 and 4 are on main and the Seoul page
   is regenerated (b6, under the director's hold). Folder check from the merge base before it (`docs/ops/rojo.md`
   "Rojo quirks"): only files go, no folder vanishes.
7. **Turn 2** (section 9).
8. **Record:** README sections, `docs/ops`, DECISIONS, STATE, the area file.

## 7. Offline tests (from reading the code; none run yet)

- Go red and are fixed in the landing: `studio/lifts/tests/liftbuild.luau:202-209` (gust-sky); probably
  `studio/lifts/tests/hud.luau:608-640` (its widest label was 하늘정원 SKY GARDEN; gust-sky);
  `studio/context/tests/jeongjaroute.luau` (re-pointed to the park page); `DalbitProfile/tests/areas.luau:113-125`,
  `player/tests/updraft.luau`, `sound/tests/weathersound.luau` (re-pointed to the park's box, edges and hum points).
- Retired or re-pointed with the garden's build: `gates/tests/build_mock_test.luau:1086-1115`, `skyceiling_test`,
  `context/tests/seat_facing*`, `gates/mock_snapshot.py` SkyGarden root.
- New, each stating the failure it catches: an order at the pavilion resolves to the park's key, not the nearest
  floor (catches the silent "150"); the glow Model holds all 16 blocks' tiles (catches a glow that recolours one
  block); the route never crosses the water.
- Kept green on purpose: `DalbitProfile/tests/profile.luau:104, 1195` (VisitAreas keeps `SkyGarden`),
  `player/tests/moon_tab_fit.luau:151` (the goal's words).
- Hanmadang and ECLIPSE show data: untouched (the park plays in no show, and no fixture moves), so the movement-data
  procedure does not apply.

## 8. Parts against the 750,000 cap

From the studio-reader count of MOONLIGHT on 2026-11-12: the place holds 398,551 parts (Dalbit 54,924, DalbitContext
38,625, DalbitDistrict 107,248, DalbitSeoul 197,754).

| Change | Parts |
|---|---|
| Floor 181's garden and ceiling retire | minus 16,538 |
| Floor 181 closed as the tower's other sky storey (question 4's recommendation; `Context.junction` without `bare`: glass guard and rail per face, the glass room, its lit ceiling, core and tables) | plus about 50 |
| The garden's sound at the park (invisible emitter carriers) | plus at most about 40 |
| The TabletPlace, the glow scripts, the route, edges and box | 0 (Attachments, scripts and data) |
| Spill lights, only if question 3 goes against the recommendation | plus 9 |
| **After turn 2** | **about 382,100** |

b7's park items (about 2,815, `docs/detail-notes/64/b7-detail-plan.md:105`) are brief 64's and land on their own; with
them the place stands near 384,900, well under the cap. The figures README section 24 gives (7,073) predate the
service pad and later rebuilds; the live count above governs.

## 9. Turn 2 in MOONLIGHT (before brief 66's turn 3)

Held by the director as one turn, after section 6's landing:
1. Rojo has synced main (the scripts, Kit, the new park page). The expected diff comes from the elements: SKY GATE's
   ceiling and garden elements (the glow Model, the TabletPlace) from b6's regenerated page, plus every
   `studio/context` commit since context.sums was last taken (`docs/ops/rules.md` "Building in the place").
2. A `moonlight-writer` rebuilds SKY GATE's changed elements (b6's deploy tooling) and the park's sound model.
3. The context swap without the garden kind: the live SkyGarden goes to ServerStorage as the backup, OwnTower is
   rebuilt with floor 181 closed; then the locks gate and context.sums retaken (the joints gate does not cover the
   context, README section 17 item 10).
4. One Play on the main path (a `playtest`, Sonnet, with a scripted second participant where two are needed):
   - ride from the street to SKY GATE's park, and from the park's core stop to a leg stop on foot;
   - sit on a pavilion cushion, order the tea set, and watch a server appear at the park's lobby, walk the stones and
     lay the tray; ask for the CHECK;
   - the house lifts list G, 150 and 151 only, and the service lift 150 and 151;
   - set the clock past dusk: the painting glows, the garden's lights and sounds switch, the night goal counts;
   - a jump at a park guard is turned back by the updraft;
   - F9 clean.
5. The writer deletes its own backup once the gates pass. Rojo stays connected throughout.

## 10. Questions for the user (one proposed answer each)

1. **The tea at the park's pavilion.** The park is in another tower, and the restaurant's staff lift doesn't go there.
   - **(Recommended) A restaurant server brings it up by lift:** the server steps out of the park's lift lobby with
     the tray, walks the stepping stones to the pavilion and lays it, and goes back the same way, as the Sky Garden
     works today.
   - A tea attendant who stays in the park all the time and serves from there.
   - No tea at the park: the pavilion is seating only.
2. **The park's name.** Its lift stops read "SKY DECK" (the core's, like every tower's top deck) and "PARK" (the legs').
   - **(Recommended) "하늘정원 SKY GARDEN"** on all three of SKY GATE's park stops, with the other towers' decks
     unchanged; the menu title, the visit and "SEE THE SKY GARDEN AT NIGHT" keep their words, and saved progress
     carries over.
   - Keep "SKY DECK" and "PARK", and reword the night goal to match.
3. **The painting's colour spill.** The painting is about 850 above the park, against about 70 over the old garden,
   so its soft colour spill can't reach the ground from it.
   - **(Recommended) No spill:** the painting glows overhead at night, and the park keeps its own warm lights.
   - Nine hidden lights low in the park, tinted with the painting's night colours.
4. **What the old garden's storey becomes.** With the garden gone, the megatall has an open storey of bare floors and
   columns there, which no lift reaches.
   - **(Recommended) The same look as the tower's other sky storey lower down:** a glass rail at the edge and a glass
     room with a lit ceiling inside, seen from outside only.
   - A plain dark glass band closing the gap, like the old restaurant's gap after the move.
   - Leave the bare floors and columns.

**The director's calls** (invisible to players; listed so the user can overrule): orders at the pavilion find their
way by the park's own key, not by the nearest floor's height; the garden's saved names stay as they are; the park's
runtime data comes from the Rust crate into one generated page; the glow dims the park's lights as it did the old
garden's; the old plans and their Python stay as the crate's inputs.

## 11. Assumptions to reconfirm before the work starts

- b7's pavilion pieces land as `01ce094a7` describes (4 cushion Seats, the 4.0 entry); the route is built on what
  lands.
- The tower's container layout lets one Model hold the painting's 16 blocks and sit beside the park's lights (b6).
- gust-sky's step 1b box encoding is on main before the readers use it.
- Re-measure the live counts at turn 2's start; section 8's figures are from 2026-11-12.
