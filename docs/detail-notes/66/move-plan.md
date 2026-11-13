# MOONLIGHT's move into GUST's junction storey: the accepted plan (brief 66)

**Accepted by the user, 2026-11-12** (brief 66 "The user's answers", quoted in section 10). Nothing is built or moved
by this document, and the build starts only on the user's word through the director: it follows brief 64 item 30's
turn and the Sky Garden's brief. Render: [`move-fit.svg`](move-fit.svg) (the fit in plan,
and a section). Sources: brief 66 and brief 64 items 12, 18 to 35; the accepted study
`docs/detail-notes/64/facade-3d.html` (html line numbers checked against the file at b6a96f5a4, its last change); `studio/Workspace.README.lua` sections
2, 3, 5, 6, 20 to 27, 32 and 33; the crate `tools/rs/seoul-facades`; MOONLIGHT read-only (a `studio-reader` helper and
b6's reads); two helpers' surveys of the repo. Numbers I did not measure myself are marked with who measured them.

## 1. What the user decided

- "gust sky section takes moonlight move, not a new area that would be replaced later on by the move"; "Plan the move
  now".
- "the internal structure is preserved but the facade is allowed to take the design of gust sky section (with more
  detail applied because the players are directly in view of it)".
- Brief 64 item 21, on the junction's height: "Full 92": the storey runs 2,000 to 2,092, "holding MOONLIGHT's two
  floors".

## 2. The two things being joined

**The building** (`Workspace.Dalbit.Building`, built by `studio/build` from `Plan.luau` and `Kit.luau`):
- a 240 x 240 plate; section 92 tall: lower mega-deck -12 to 0, lower floor 0, main floor 20, soffit 68, upper
  mega-deck 68 to 80 (README section 3);
- eight 16-diameter mega-columns and a centre cruciform; a 48 x 48 core at plate x 44 to 92, y 116 to 164 with six
  lifts in two banks either side of a 20 x 32 lobby (x 58 to 78, y 118 to 150), the same on both floors;
- the open-air portal at x 144 to 200, full depth, its north and south ends open with a balustrade; the east wing at
  x 200 to 240;
- its outside today: glass 3 inside the slab edge, dark bronze fins every 6, the two decks' edge bands;
- 55,917 parts (docs/STATE.md); it stands at plan (0..240, 0..240), datum world Y 0, on plan axes.

**The storey** (GUST's J, `Workspace.DalbitSeoul.Towers.Gust`, built by b6's Rust crate from the study):
- an octagon 435 x 325 with chamfer legs of 40.2 (html 760), about 138,100 square studs, centred on GUST's axis at
  plan (1460.116, 231.491);
- **its long axis stands 30.928 degrees clockwise from plan east** (plan angle -30.928): the tower's turn 29.072 less
  block 2's 60, since the study's +x lands at the turn's angle and its +z 90 degrees clockwise of that
  (`tools/rs/seoul-facades/src/lower/place.rs`). The built slab agrees: its end pieces stand at plan (-187.5, +112.4)
  and (+187.5, -112.4) from the axis (the studio-reader's read);
- floor: block 2's slab, top at z 2,001 (html 826); head: the junction roof slab's underside at 2,092 (html 839);
- walls: the study's warm prism (html 836), built as eight opaque Neon panels; outside them bronze posts at about 32,
  X braces on the main faces and a bronze ring at mid-height (html 846 to 858);
- inside: only the 37-part `SkyFloor` lift lobby at the axis (GUST's core bank: `Lobby` at the street, `SkyFloor` at
  2,001, two doors);
- outside: the planted ring on block 2's top, 30 wide, then the eave band. b6 measured in MOONLIGHT: the ring's slab is
  flat at J's floor level on all four chamfer faces and about 94% of the main faces; planted beds up to 22.6 tall and
  the posts stand in the strip next to J; nothing stops a player walking from the slab out onto the sloping band; the
  band's guard is continuous, 5 high.

**One frame already.** The megatall and the Seoul development share one plan frame and one datum: the street is
world Y -2,000 at both, and J's floor is world Y 1. GUST's axis is about 1,340 studs east of the building's centre.

## 3. The proposal in one paragraph

Turn the building with the storey, 30.928 degrees clockwise, so its plate x runs along J's long axis; stand the middle
of its lift lobby on GUST's axis; and raise it 12 so its 92-stud section fills the storey exactly (deck bottom at
2,000, lower floor at 2,012, main floor at 2,032, deck top at 2,092 under the roof). Everything inside its glass moves
as built. Its bronze fins go; J's faces become the outside, in GUST's sky-section design, glazed and detailed for a
player standing next to them. The slab between the plate and the facade becomes a court at 2,001, level with the
ring. The house's six lifts become GUST's core lifts and its one way up: the existing elevator hall and the player spawn
stand in GUST's ground hall, with 150 and 151 in the building. GUST's own two-door bank retires.

## 4. The fit, and where it doesn't fit

**Placement.** The building frame: plate point (68, 134), the lift lobby's middle, on the axis at plan
(1460.116, 231.491); yaw -30.928 degrees (clockwise); Y0 12. The plate's corners land at plan (1332.9, 151.5),
(1538.8, 28.1), (1662.1, 234.0) and (1456.3, 357.4), and stand 28.5 (south-west), 23.9 (south-east), 43.7 (north-east)
and 56.5 (north-west) from J's face. Here and below, north, south, east and west are the plate's own sides, as the
README names them; turned, the plate's north points 30.928 degrees east of plan north (the render's arrow is plan
north). The court between the plate and the facade is
149.5 wide on the plate's west, 45.5 on its east, 28.5 on its south and 56.5 on its north.

| # | Where it doesn't fit as it is | The answer (accepted) |
|---|---|---|
| F1 | **Turn.** J stands 30.928 degrees off plan axes and the building stands on them. Left unturned, the 240 plate does not fit: centred on the axis two corners poke 2.1 through J's face, and with the lift lobby's middle on the axis one pokes 16.8. Unturned it would also sit skew to every face, the mismatch the user rejected for the lift lobbies ("rotation is screwed up from the building", item 30). | Turn the building with the storey: yaw -30.928, the smallest turn that lines it up (the quarter-turn the other way does not fit with the lifts on the axis). The frozen sun stands 14 degrees south of west (README section 9). Today the west glass faces it 14 off; turned, the west glass faces 31 north of west and the south glass 31 west of south, so each stands 45 from the sun and the low light comes in across the south-west corner. Lighting is frozen and is not changed. The 5-degree sun passes under J's roof; the facade's posts and braces and the ring's planting (to about 26 above the slab) throw shadows, mostly below the main floor, which is 31 above the slab. The test-place look (section 9 step 3) shows it before any turn. What the turn costs is in section 8: every runtime test that assumes plan axes moves into the building's own frame. |
| F2 | **Where on the axis.** The plate is smaller than J, so its place is a choice. | The lift lobby's middle on GUST's axis: the house's lifts stand on the tower's axis, and their elevator hall at G is at the middle of GUST's ground hall, where b6's lobby stands now. The alternative, the plate centred in J (97.5 east and west, 42.5 north and south), puts the lifts 53.9 off the axis. |
| F3 | **Height.** The building is 92 tall and the storey 92 (2,000 to 2,092), but the slab's top is at 2,001 and the lift row at 2,001. | Y0 12, the user's "Full 92". The lower deck's bottom stud sits inside b6's 2-thick slab (buried, a declared contact) and the upper deck's top meets the roof's underside. The lifts stop at 2,012 (150) and 2,032 (151), not 2,001. |
| F4 | **GUST's `SkyFloor` lobby and the shell b6 builds round it (item 30.3)** stand where the building's core lands. | Item 30.3 builds them now and its turn comes first (b6). They retire at the move's turn as a clean removal of their elements and GUST's lift rows (the user, answer 10: "Retire it"). |
| F5 | **The fins.** The building's outside is glass behind bronze fins on the plate's edge. | The fins go (the user's direction). Not done at turn 3: their removal goes with gust-room's walls (2026-11-13). The building's glass stays: it is where its rooms end (the east wing is a glazed pavilion, ECLIPSE and UMBRA look out through black glass). The decks' edge bands stay as the building's structure. |
| F6 | **The portal is open-air.** Its two ends open to the sky and the wind, with a balustrade and updraft edges. Inside a glazed J they open onto the court, 31 below. | The portal stays as built and opens onto the court. Its two updraft edges stay live through the move, set in the building's frame, so a player who goes over an end is carried back as now. They retire only in the court's phase, once the court has its stair and doorways. |
| F7 | **The court**: about 80,500 square studs of slab at 2,001 between the plate and the facade, 11 below the lower floor and 31 below the main floor. Nothing in the building reaches it. | A Korean garden court seen from every window, built in a later phase (section 9), reached by a stair from the portal's north end (answer 6) and opening onto the ring. Until that phase it is a bare slab, seen but not reached, with the portal's updraft still in place (F6). |
| F8 | **Glass behind glass.** Roblox does not draw transparent parts seen through a Glass-material part. The towers' only glazing finish, `TowerGlass`, is Glass material (b6). The building's own glass, EclipseGlass and glassware would vanish seen through it. | J's bays take a transparent finish that is not Glass material. None exists in `Kit.SeoulTowers.Finish` today (b6), so it is a new Kit entry and a look decision for the user (answer 3), tried in a test place first. The look there checks both ways: the building seen through J from outside, and J's panes seen from inside through the building's own glass. |
| F9 | **The study's mid-height ring** (2,045 to 2,048, "the floor between the storey's two levels", html 846) is 13 above the main floor at 2,032. | Keep it as drawn, as the facade's transom. It crosses no floor and stands above head height on both floors. |

The move itself (section 9 steps 1 to 4) leaves the Plan untouched, so `plans/render_plan.py` is not run and no
Python changes. The court's stair (step 5) is a layout change at the portal's north end, where loungers, umbrellas, a
stone bench, a lean rail and two telescopes stand: it goes through the plan source with both checks passing, and
the pieces in its way are re-laid there. Python is frozen, so that step waits for `render_plan.py`'s Rust rewrite
(b4's order) unless the stair can be placed where the Plan needs no change.

## 5. The facade: GUST's sky-section design at near-view detail

The study's pieces all stay at their places and sizes: the posts, the X braces, the mid ring and its line, the roof,
its eave and lip (the lip ring is a show fixture and is not touched). What changes and what is added:

| Piece | Study | Near view (b7 designs the detail from this list) |
|---|---|---|
| The warm prism | One glowing surface per face, standing in for lit rooms | Clear glazing in each of the 46 post bays: panes about 8 wide in three tiers (to the main floor's level, to the mid ring, to the roof), with bronze mullions and transoms. The warmth comes from the building's own light and the court's. Item 20 lists this kind of swap ("canvas room textures... become real game objects"); it still changes the storey's look from far off, which the user accepted (answer 3). |
| Posts | A plain box each | A base shoe and a cap at the slab and the roof, and a glazing bead each side |
| X braces | Plain boxes | Node plates where they cross and where they meet the slab and roof |
| Sill and head | None | A stone kerb at the slab, a bronze head under the roof |
| The court's ceiling | The roof slab's plain underside | Oak beams on the post bays' lines and hidden light, as the restaurant's soffit has |
| Doorways (the court's phase) | None | Four, 14 wide by 12 high, on the chamfer faces at a quarter point (clear of every post and brace), in the portal design accepted for SKY GATE's terrace stops (item 23) |

Estimate: about 30 parts a bay (12 panes, 6 mullions and transoms, kerb, head, shoes, caps, beads, plates): 1,400; the
court's ceiling 800; the doorways, later, 200: about **2,400 parts**, built in the Rust towers. b7 designs the near-view detail (the
director's call); it is built on Opus in b6's crate.

## 6. What moves and what stays

| Thing | Moves? | How |
|---|---|---|
| The restaurant's two floors, with HWA, UMBRA and ECLIPSE, the kitchen, the hall and its DJ, every room and fit-out | Moves, as built | The Building is built from the same Plan, then set on the building frame |
| The player spawn (today in the 151 lift lobby) | Moves to GUST's ground hall | Built in the G elevator hall, at the same place in the hall as today (the user, answer 5) |
| The elevator hall (the house's lift lobby with its six doors, hanji panel and moon) | Stays on 150 and 151, and is built again at G in GUST's ground hall | The house's own core constructor, on the ground hall's frame |
| The six passenger lifts and the service lift | Move | The cars are built at server start through the building frame |
| Staff, NPC parties, food, bars, celebrities, shifts, the store | Move | Their positions come from the built parts or the Plan; their world-to-plan conversions go through the frame (section 8) |
| ECLIPSE's show | Moves | Section 8's show row |
| The building's fins | Go | F5 |
| The Sky Garden (floor 181), its service pad and tray route | Does not come to GUST | Brief 64 item 21 already sends it to SKY GATE's park ("Keep until runtime moves"). Answer 4 |
| The megatall, the ground district, the skyline | Stay | Section 7 |
| The megatall's G hall (concierge desk, wordmark, canopy, concourse), MOONLIGHT's street front | Stays, shut; its wordmark comes down | MOONLIGHT's street front moves to GUST's ground hall: the elevator hall and spawn (answer 5), and the wordmark and concierge as part of gust-lobby's fit-out. The old wordmark is removed at the move if a Luau constructor change is enough, else at the old site's tidy-up |
| Hanmadang, the stadium, the other towers | Stay | No show byte of theirs changes |

## 7. Arrival, the lifts, the Sky Garden and the old site

**How the lifts work** (README section 22): the cars are teleport rides between landings, not cars in shafts, and one
runtime serves the house lifts and the Seoul tower banks. House NPC parties arrive by lift from G; tower banks carry
no NPCs.

**The user, answer 5:** "I want the 6 lift, player spawn, and existing elevator hall moved into gust". Answer 10, on
GUST's own sky-storey lift: "Retire it".

- **The lifts.** The house's six lifts are GUST's core lifts and its one way up. Their floors are G, 150 and 151.
  GUST's two-door core bank (`Lobby`, `SkyFloor`) and its lift rows retire at the move's turn.
- **The elevator hall at G.** The house's existing elevator hall is built in GUST's ground hall by the house's own
  core constructor, so it is the same hall: the 20 x 32 lobby, six lift doors in two banks of three, the hanji
  panel (no moon, as today's G hall has none; the user, answer 5: "existing elevator hall moved"), the 12-wide core
  door. Its box is 48 wide (the two banks and the lobby) by 36 deep, with a
  12 x 12 clear landing in front of its door, 14 high inside. It stands with the lobby's middle on GUST's axis, square
  to the ground hall (the tower's turn, 29.072, as item 30.3 turns every lobby), not turned with the building 2,000
  above it: the rides are teleports, so the lifts take one landing frame per floor. The service lift and the fire
  stair serve 150 and 151 only and are not built at G.
- **The player spawn.** Players spawn in the G elevator hall, at the place in the hall where the spawn stands today
  in the 151 lobby, facing the core door. They walk out into GUST's ground hall or ride up. The loading screen and
  anything else that assumes a spawn on the main floor goes to its owner to check (section 8).
- **What that asks of others.** b6's two-door ground lobby and its rows go; its ground core shell (to the 88 slab)
  stays as the enclosure, sized to the 48 x 36 hall. gust-lobby makes room for that box and its landing and routes
  the street portal, item 30.1's passage and the Below heads to the core door, which faces the way b6's lobby mouth
  faces now. House NPC parties appear in this hall and leave through it (the streets row in section 8). MOONLIGHT's
  wordmark and concierge are part of gust-lobby's fit-out.
- **The Sky Garden** (answer 4: "Move to SKY GATE's park"): its passenger stop 181, the service lift's GARDEN stop,
  its service pad and the bars' tray route to the jeongja (`FoodBus`, `Kit.Lifts.GARDEN`) retire or re-home when its
  runtime moves to SKY GATE's park, which is reached by SKY GATE's own lifts. That move is its own brief and comes
  first (section 9).
- **The old site** (answer 9: "Skyline tower, gap closed"): the megatall stays as one more tower of the skyline. The
  Building takes its two mega-decks and eight columns with it (they are built inside it), which would leave a
  92-stud hole through the megatall with its upper half standing on nothing. So the move's turn also builds a plain
  infill there: two decks, the eight columns and a dark glazed face between them, about 200 parts, from a Luau
  constructor in the context that reads values `Plan` and `ContextPlan` already hold (no Python change). Its G
  hall's lift doors stay shut and its wordmark comes down. Re-fronting the G hall and anything finer wait for the
  context and district generators' Rust rewrites (Python is frozen), as their own item. The skyline, the cloud deck
  and the air-taxi routes stay laid out round the old site.

## 8. Every system and data set the move touches

**The frame.** Today `Kit.world` is one global mapping with a height origin only, and the context, district and Seoul
builders use it too. The design: `Kit.world` stays as it is (the site's mapping, and the frame the Build constructs
in); Kit gains one named building frame (a position, a yaw and Y0) with one pair of conversions, plate to world and
world to plate. The Build constructs the Building as today and sets the finished model on the frame as its last step
(README section 2: "moving the building later is one PivotTo"). The snapshot is taken in the building's own frame (each part's CFrame relative to the frame, rounded as today),
so `building.sums` is meant to read the same before and after the move. Step 1 proves that only at today's place;
the test-place look (step 3) builds on the turned frame and compares its rows with the committed ones, and any row
that differs only by how a turned orientation is written is settled in `Snapshot.luau` there, before the move's turn. Every runtime test then runs in plate coordinates after the
one conversion, so the axis-aligned boxes stay axis-aligned.

**Stamped attributes.** The Build also writes world values into attributes that scripts read: motion pivots
(`Build/Service.luau`, `Fitout.luau`), door hinges and their axes (`Walls.luau`), sizzle and sound anchors
(`Furniture.luau`, `Build/init.luau`), floor heights (`init.luau`). Setting the model on the frame does not move
them. So the Build's last step, right after the model is set on the frame, carries every such attribute through the
frame from one table that names each and its kind (a CFrame, a point, a direction, a height). This is one
pass from a fixed table, with no check and retry, so it is not one of the fix-up loops `docs/ops/rules.md`
"Construction architecture" forbids; giving every constructor the frame before it stamps would touch each of them
for the same result. An offline test builds
on the mock with a turned, raised frame and checks that each named attribute keeps its value relative to its own
part, and that every attribute the Build sets is either in the table or in a second list of attributes that hold no
place (so a height stored as a plain number cannot be missed).

From a helper's read of the repo (file and line in its survey). Owners: `docs/builders/README.md` names no current
builder for most of the house's runtime, so each such row carries a proposed owner for the director to confirm.
"gust-sky" means gust-sky designs and orchestrates and Opus implementers write the code (the user: "Fable designs,
Opus builds").

| System or data | What ties it to the place today | What the move needs | Owner |
|---|---|---|---|
| `Kit.world`, `Kit.Y0` (`studio/build/Kit.luau` 17 to 27) | One global mapping | The building frame and its two conversions | gust-sky |
| `Plan.luau`, `plans/render_plan.py` | Plate coordinates | Nothing | - |
| Build (`studio/build/Build`) | Builds through Kit | The model set on the frame at the end; the fins dropped from `Facade`; later the court's stair | gust-sky |
| The fins' README text (sections 1 and 13) | Describes the fins | The fins are static: no code moves them (`Kit.Motion` has no fin entry). The README calls them static bronze fins until they go. Their removal goes with gust-room's walls (answer 3; dir1's builder, 2026-11-13), not done at turn 3 | gust-room |
| `Snapshot.luau`, `studio/snapshots/building.sums` | A world position and orientation per part | Rows taken in the building's frame; re-baselined only for the fins | gust-sky |
| Gates (`studio/gates`: pathfinding, clearances, joints) | Their own copies of the mapping | The frame's conversions | gust-sky |
| NPC life (`studio/npc`) | Its own inverse, east and north vectors and plan boxes; walking by PathfindingService on built parts | The frame's conversions; boxes tested in plate coordinates | gust-sky (proposed; the area has no builder) |
| The player spawn and the loading screen (`Build/init.luau` `Systems.Spawn`, `studio/first`) | The spawn is built on the main floor from `Plan.LOBBY_SPAWN` | Only the player's SpawnLocation moves: it is built in the G elevator hall on the ground hall's frame, from the same plate x and y. `Plan.LOBBY_SPAWN` itself does not change, so what else reads it stays as it is: the NPC spawn pad on the main floor (`studio/npc/HouseRules.luau`), the clearance gate, the plan source's arrival point and the spawn-to-stair pathfinding check, which is now a check from the 151 lobby. The loading screen is checked for a spawn at the street | gust-sky |
| The elevator hall at G (the house's core constructor) | Built at G in the megatall's district block today | Built in GUST's ground hall on its frame, inside b6's core shell | gust-sky |
| House lifts (`studio/lifts`) | Cars built from `Kit.world`; a door slide axis along plan y (`LiftBuild.luau`, `LiftBanks.luau`); G and 181 at the old site; the staff sky panel's TELEPORT chips list every floor's lobby and the tower banks' (`Kit.Lifts.TeleportGroup`) | Cars and door axis through a landing frame per floor (the building's frame at 150 and 151, the ground hall's at G, G's height from the site's mapping); floors G, 150, 151; 181 and the service GARDEN stop retired; the idle cars stay homed at 151 (the user, answer 12: "Keep home at 151"), so `Dispatch`'s home floors do not change even though players now spawn at G; the staff chips follow the new floors and lose GUST's tower-bank entries | b6 (proposed: it made the last lifts change and owns the tower banks' rows, though `studio/lifts` is outside its Rust area; else gust-sky) |
| Tower banks (`SeoulPlan.Towers.Lifts`, `LiftTowerRows`) | GUST's `Lobby` and `SkyFloor` rows; the rule wants both rows per tower | GUST's rows removed; a tower may have no bank (b6: simple) | b6, b5 |
| ECLIPSE runtime (`studio/club`) | Hand-written inverses and world boxes (dance HUD, haze, laser fan) | The frame's conversions; tests in plate coordinates | g4 (proposed: it is working in ECLIPSE now), through the gameplay director |
| ECLIPSE show data (`EclipseManifest`, `PreparedNumerics`) | Absolute world coordinates, zones with no rotation and an along-x flag; the manifest hashes the Plan and records Kit reads | The user, answer 8: "Keep it in the building's frame". The saved data stays in the building's own frame (today's world frame) and playback applies the building frame, so the move changes no saved number. This departs from the saved-movement procedure's geometry row for this move only, by the user's word; the procedure's doc records the case and its step 4 and 5 checks still run. It is a code change in ECLIPSE, where g4 is working | g4 for the playback (proposed), b3 for the procedure's doc and the regenerate |
| Food, bars, work, mix, profile | About 25 hand-written `X, -Z` inverses and plan boxes | The frame's conversions | gameplay's builders (g1 to g4), through their director |
| Bars' tray route to the Sky Garden (`FoodBus`, `Kit.Lifts.GARDEN`) | The service lift's GARDEN stop and the garden's pad | Goes with the Sky Garden's brief | that brief's owner |
| Music rooms (`Build/init.luau`, `MusicRooms.client`) | Rectangles in world X and Z | Tested in plate coordinates | gust-sky (proposed) |
| Ambience (`studio/sound`): the portal's wind and the outdoor beds | Anchors stamped by the Build; zones | The anchors follow with the stamped attributes. Proposed: the portal keeps its wind under J's roof, since the court is a 91-high hall that opens to the ring; the sound's owner may quieten it | gust-sky (proposed) |
| Interior ambient zones | Tagged parts' CFrames | Nothing | - |
| Build-stamped attributes (motion pivots, door hinges, sizzle and sound anchors, floor heights) and their readers (`Build.motion`, the door and sound scripts) | World values written at build time | Carried through the frame at the Build's last step, from one table; the offline test above | gust-sky |
| Streets (`studio/streets`: `StreetGuests`, `StreetRoute.exit`, `Kit.Streets`, `Kit.Npc.StreetFloor`) | Leaving parties step out at G and are walked out of the megatall's hall and along Dalbit-daero | An exit from GUST's ground hall through its street portal onto its forecourt. If the route data comes from `district_plan.py` (frozen Python), the new route waits for its Rust rewrite, and until then parties are released at the hall's portal: to be checked by the owner | gust-sky (proposed), with gust-lobby for the route through its hall |
| Updraft (`studio/player`) | Edges from Plan and the Sky Garden's plan, through its own inverse | The frame's conversions now; the portal's edges retire in the court's phase (F6); the ring's band then | gust-sky (proposed) |
| Sky and weather (`studio/sky`, `WeatherSound`) | A hand-written inverse; a storm centred on the plate; rain drops on the Building's facade glass, streaks round the plate's edge and rain blown into the portal's open ends (README section 13); Sky Garden hum points | The frame's conversions; under a roofed, glazed J no rain falls on the building or into the portal, so the drops and streaks move to J's glazing and the portal's rain stops (answer 6); the garden's points go with it | gust-sky (proposed) |
| The cloud deck and air-taxi routes (`ContextPlan` CLOUDS and ROUTES, generated by frozen Python) | Laid out round the old plate: the deck is 3 x 3 cells of 900 centred on it, so GUST stands just past its edge | They stay at the old site with the skyline at the move; re-centring them is part of the skyline's later re-lay (section 7), unless the sky's owner finds the deck's centre can be set in Luau | gust-sky to check (proposed); b5 if it waits for the generator's rewrite |
| The Rust towers (`tools/rs/seoul-facades`) | The junction keep-out, J's warm panels, GUST's stops | F4, section 5; the keep-out stays reserved for the building | b6 builds; b7 designs the facade's near-view detail (the director's call) |
| Kit's tower finishes | No transparent finish but Glass material | One new entry for J's glazing (F8), with the user's yes | b6, through the director |
| GUST's ground hall | b6's two-door lobby and core | The house's G lobby | gust-lobby makes room (the director's call); b6 for the core shell; gust-sky for the elevator hall and spawn |
| Context and district (`studio/context`) | The megatall, its G hall, the Sky Garden, the skyline | The junction infill at the old site, built in the move's turn (section 7) | gust-sky (proposed) |
| Streaming | The building is 2,000 above the street at both sites | A check in a test place that the storey streams in for a player spawning in it | gust-sky |
| `Workspace.README` | Sections 1 to 3, 5, 16, 20 to 27, 32, 33.4 describe the old site | Rewritten at the move's turn | gust-sky, each system's owner supplying its section's text |

Hanmadang's saved numbers do not change: no stadium, rig or tower show fixture moves. But the numerics manifest
(`docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json`) is shared by ECLIPSE and Hanmadang and
records a hash of almost every `studio/club/client` file, so step 1's edits there fail its freshness check. Step 1
therefore runs the procedure's regenerate and check for both shows, by their owners, expecting numerics identical
byte for byte, since no geometry changes.

## 9. Order of work and MOONLIGHT turns

1. **The building frame, at the old place.** Kit gains the frame, set to today's place (no offset, no yaw, Y0 0); the
   Build, the snapshot, the gates and every runtime conversion read it. The set-on-frame call is the last step of
   `docs/ops/build.md`'s swap recipe (which builds per system, not through `Build.building`), and its Snapshot recipes
   pass the frame. Nothing moves, so the Building's snapshot stays
   byte-identical, which proves the change. About 25 older files lose a hand-written inverse; each is migrated as
   `docs/ops/rules.md` "Code quality" asks when a file is touched, its gate count lowered in the same commit, all on
   gust-sky's branch until turn 1 (the director's calls on step 1, brief 66). The rest of the runtime's building
   conversions (forward plate-to-world calls, Kit's load-time world values, world boxes, the Build's box stamps
   re-encoded as a centre CFrame and a size) are **step 1b**, listed by owner in `docs/builders/gust-sky.md` and done
   before step 3. Offline, then **turn 1**: the Building built as a sibling and swapped in as always (`docs/ops/rules.md` "Building
   in the place"), with a trial diff that must be empty.
2. **The Sky Garden's runtime to SKY GATE's park** (brief 64 item 21's follow-on, its own brief and owner); the house
   lifts lose floor 181 and the service lift its GARDEN stop. **Turn 2.** It can run beside step 1, and must be done before step 4.
3. **A look in a test place:** the Building set on the new frame beside the Rust towers, the elevator hall and spawn
   in GUST's ground hall, a player spawning there and riding up, with the facade glazing
   tried (F8), streaming checked, ECLIPSE's show played, the lifts riding G, 150, 151, the pathfinding gate run on the turned building, and an NPC
   party arriving from G, seated, served and leaving (the navmesh is rebuilt on a building 30.9 degrees off the
   world's axes, with lift doors 5 wide), with the fans, doors, sizzle and sounds checked for the stamped attributes.
   No MOONLIGHT turn.
4. **The move, one hold, turn 3** (after steps 1, 2 and 3, and after item 30.3's turn has delivered GUST's sky
   lobby, which this turn removes): b6's towers (GUST's sky lobby, shell and rows out, the facade of section 5, the
   house G lobby in the ground hall), the old site's junction infill, then the Building built as a sibling on the
   new frame and swapped in with its fins gone, the gates, and one Play on the main path: spawn, spawn in GUST's ground hall, ride G to 151 and
   back, walk both floors, one NPC party from arrival to leaving, a song in ECLIPSE. The portal's updraft edges stay live.
5. **The court and the ring** (F7, answers 6 and 7): the garden, the portal's stair, the four doorways, the ring's walk
   among b6's and b7's planting, updraft edges on the band, and the portal's two edges retired. **Turn 4.** About
   23,000 parts at the Sky Garden's density (16,573 parts on a 240 x 240 plate), to be planned in its own step.
6. **The old site's tidy-up** (section 7), when the context generators are rewritten. **Turn 5.**

Parts: the move itself (steps 1 to 4) adds about 2,200 for the facade, about 600 for the elevator hall at G (the
building's Core is 1,554 parts in `building.sums` for two floors' halls, shafts, stair and service lift; one hall
without the stair and service lift is under half of it)
and about 200 for the old site's infill, less the fins.
The place stands at 397,491 of 750,000.

## 10. The user's answers (2026-11-12; brief 66 "The user's answers")

The quoted words are the user's. What follows each is the plan's own detail as the user saw it in the questions.

1. **The turn and the place.** "Turn with the storey": 30.928 degrees clockwise, the lift lobby's middle on GUST's
   axis. The sunset then falls across the south-west corner, 45 degrees off the west glass and off the south glass;
   Lighting stays as it is.
2. **Height.** "Raise 12, fill the storey": lower floor at 2,012, main floor at 2,032.
3. **The facade.** "Yes, as described": the fins go, and their slow motion with them; J's faces are glazed in GUST's
   sky-section design with near-view detail; one new clear tower finish that is not Glass material; the building's
   own glass and the study's mid ring stay. b7 designs the near-view detail.
4. **The Sky Garden.** "Move to SKY GATE's park": first, in its own brief; floor 181 and the service lift's garden
   stop retire.
5. **Lifts and arrival.** "I want the 6 lift, player spawn, and existing elevator hall moved into gust": section 7.
6. **The court.** "Garden court, later": on the slab at 2,001, one stair from the portal's north end (two 12-wide
   flights with a landing, about 24 by 44, through a 12-wide opening in that end's balustrade). The portal no longer
   gets rain; the drops and streaks play on J's glazing.
7. **The ring.** "Open it": four level doorways on the chamfer faces, a walk among the planting, updraft edges on the
   band; the band's guard is the fall edge.
8. **ECLIPSE's saved show data.** "Keep it in the building's frame": the data stays relative to the building and
   playback applies the building's frame, so the move changes no saved number. This departs from the standing
   movement-data procedure for this move only, by the user's word. The numerics are still regenerated and checked
   once, in step 1, because the club's code files change there, and are expected to come back identical.
9. **The old site.** "Skyline tower, gap closed": section 7.
10. **GUST's own sky-storey lift.** "Retire it": the house's six lifts are GUST's one way up.
11. **Start** (later the same day). "Start step 1 now, offline": step 1's code and offline tests start during the
    usage cut; turn 1 waits for the reset and the director's release.
12. **The cars' home floor.** "Keep home at 151": the six lifts' idle cars stay homed at 151, not G (section 8's
    lifts row).

## 11. Open items for the director

1. Confirm the proposed owners in section 8 (the area map in `docs/builders/README.md` has no row yet for gust-sky,
   gust-lobby, b7 or g4).
2. The Sky Garden's move needs its own brief and owner before step 2.
3. The build's start is the user's word, after brief 64 item 30's turn and the Sky Garden's brief.
4. README section 33's site figure for GUST is stale ((1512, 142) against the built (1460.116, 231.491)).
