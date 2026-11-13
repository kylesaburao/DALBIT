# skygate-sky: SKY GATE's sky floors, fitted out (brief 64 item 32)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of SKY GATE's nine sky stops: the park SkyFloor (1,701), LegPark1 and 2, LegTerrace1 to 6.
  Furniture, lighting, signage, bins, drink ledges and the lift lobbies' furnishing.
- **Does not own:** `tools/rs/seoul-facades` (b6's: the `Fitout` kind, the skeleton, `game/fitout/pieces.rs`, every
  LiftLobby and shell, item 30); b7's garden and terrace items (`docs/detail-notes/64/fitout-brief.md` Boundaries,
  `docs/detail-notes/64/b7-detail-plan.md`); the show fixtures; Kit's Palette, Finish and Lighting.
- **Also owns (brief 67, 2026-11-12):** the Sky Garden's move from floor 181 to SKY GATE's park (brief 66 step 2): the
  garden's runtime at the park (the tea attendant and its route, the sound, the glow wiring and spill, the updraft and
  the visit area) and floor 181's retirement, except the house lifts' lines (gust-sky's). The plan, the spec for the
  build, is `docs/detail-notes/67/sky-garden-move.md`. It was judged by three Sonnet rounds, answered by the user
  (brief 67, e96a0f55a: a park tea attendant, SKY GARDEN stop names, nine hidden tinted spill lights, floor 181 like
  its lower sky storey), and revised for those answers (8f959d902). The director's calls are accepted; this file is the
  record (no HANDOFF.md).

- **Files (once b6's skeleton lands):** `tools/rs/seoul-facades/src/game/fitout/skygate_sky.rs`, its folder and
  `tests/fitout_skygate_sky.rs`.
- **Brief and plan:** `docs/detail-notes/64/fitout-brief.md`; `docs/detail-notes/64/fitout/skygate-sky/plan.md` with
  five renders beside it.
- **Worktrees:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-sky` (brief 67's turn A branches),
  `-skygate-sky-tea` (`skygate-sky-67-teanames`), `-skygate-sky-docs` (this record). The fit-out plan's branch is
  `skygate-sky-64-plan`.
- **Sibling:** skygate-lobby (the ground hall).
- **Models** (`.claude/agents/builder.md` "Fable for fine physical design; Opus orchestrates and builds"): the
  builder that orchestrates the build runs on Opus, as does every implementer and build helper; fine physical design
  questions go to a Fable design subagent. The plan below was designed on Fable and judged on Sonnet.

## Brief 67: resumed (2026-11-13, the user: "Start brief 67 now")

- **Turns** (the director's decisions, brief 67, main 2fe76a426):
  - **Turn A** carries L1 and L2 as one landing, beside g2's trench sizzle and b6's ridge rolls, with one
    moonlight-writer for every section. L1 is the reader fix. L2 is gust-sky's lift commit plus my 5b.
    - L1 waits for the turn, because Build5o and SkyGarden read `Kit.SkyGarden`.
    - L2 is a context swap: the live `DalbitContext.SkyGarden` (about 16.5k parts) goes, OwnTower's JunctionAbove
      becomes the full closed storey (answer 4), and context.sums is retaken.
  - **Turn B** carries L3 and L4. L3 is the park runtime (5a, Luau). L4 is the Rust work: `park_plan` and the tea
    kiosk on b6's page writer and hooks, then b6's Seoul page regeneration.
  - The old garden is closed and refuses orders from turn 3 on, so retiring it before the park runtime loses no play.
- **Turn A candidate:** `turnA-67` at b0e6e2d3c (pushed, on main aeebd6685's parent; the commits after it are
  docs-only). It holds L1, gust-sky's two lift commits (e1d7aae8c, 10de4cf71), my 5b (b6abb4041 removal, a8cdbfdfb
  Lifts.GARDEN gone, README and docs commits), g2's trench sizzle and ECLIPSE level, the regenerated numerics
  (87da1a208) and the Build5o districtName fix (b0e6e2d3c: `Kit.WorldRoots.District`, since under Arrival = Gust the
  street lobby path starts at Dalbit). 5b deletes SkyGarden.luau, SkyCeiling.luau, SkyGardenSound.luau and
  skyceiling_test. The full suite (598 PASS), eclipse_proofs, rave_golden (SAME), the gate (ALL PASS, 3 STALE baseline
  rows) and the folder check (empty) all pass. land.sh stops at "needs the director: show data" (the numerics).
  The writer moves the live SkyGarden to ServerStorage as SkyGarden_Pre67 and deletes the turn-3 backups.
- **Turn B branch:** `skygate-sky-67-turnB` (worktree k-bbq-roblox-skygate-sky-turnB, on turnA-67 b0e6e2d3c;
  rebased once turn A lands): eb779684a SwapStamp, b95e403e1 Build5o.swap stamps the new root (context, district),
  ca43e1c93 the moonlight-writer sentence (director-approved). sky-rain's focused suites pass (23 of 23).
  **Landing rule:** these three land in one landing with b5's SeoulFingerprint skip (57ef7948c, and seoul_core's
  stand-in fcdc1de2b on top), and the turn's swap runs only after it. Stamping without the skip makes every later
  district graft refuse with "the section DalbitDistrict is itself the unit". Next pass, with b5: a Sky Garden graft
  stamps DalbitContext.SkyGarden instead of DalbitContext; after turn A no SkyGarden model is built, so check whether
  that route still exists. Nit for the next pass: Build5o's inline SwapStamp require beside `kit()`.
- **Branches** (all local, none landed):
  - `skygate-sky-67-readers` (4efa5c290; worktree k-bbq-roblox-skygate-sky): L1.
    - It adds `Kit.SkyGarden = { Name = { ko, en }, Model }`, defined just above `Kit.Lifts`.
    - SkyGarden.luau:408's jeongja title, `garden.Name`, `Build5o.rootNames` and `Floors["181"]`'s ko, en and lobby
      read it.
    - skyceiling_test check 4 follows `Service.Floors`; build_mock_test and seoul_build5o follow Kit.
    - Suites pass on main (42) and with gust-sky's commit on top (skyceiling, seat_facing, build_mock, seoul_build5o,
      district). The gate passes (ALL PASS).
  - `skygate-sky-67-turnA` (same worktree): L1, a stand-in cherry-pick of gust-sky's 0cdc4e917 (d1c38dcc5), then the
    5b implementer's commits.
    - gust-sky rebases 0cdc4e917 onto 4efa5c290. Its commit takes `lifts/tests/closed.luau:80` and
      `Kit.Lifts.Closed = {}`, and its rebased version replaces the stand-in.
    - Its one conflict with L1 is the Kit `Floors["181"]` hunk; take the deletion.
  - `skygate-sky-67-teanames` (5c8f976ac; worktree k-bbq-roblox-skygate-sky-tea): b7's item 3, done by my
    implementer at the director's word.
    - `garden_fit::TEA_CUSHIONS` names the four cushion Seats TeaCushion1..4, ordered +x, -x, +z, -z of the centre block.
    - It changes the Seoul page (SeoulPlanTowers and SeoulPlanTowers14), so it lands at turn B with b6's regeneration.
    - `TeaTable` names b6's centre block (study/park/jeongja.rs:83) and comes with b6's TabletPlace hook (agreed with b6).
  - `skygate-sky-67-probe`: main plus the held commit, a test bed only, never landed.
- **Found on the resume:**
  - `Build5o.rootNames` asserted that a Floors lobby lies under DalbitContext. Every swap would have asserted once 181 left
    Kit, and no offline test caught it, so L1 fixed it.
  - With GARDEN out of `Service.Floors`, `LifePlaces.foodFloor` returns nil at the garden, and `Food.closed` stops
    refusing jeongja orders. So gust-sky's commit never lands before 5b while the garden stands.
  - `gates/mock_snapshot.py` compares against a git ref, not context.sums, and is no suite.
- **What turn 3 changed for 5a** (survey of main 9d60a6fb5):
  - The updraft's owners are hard-coded to two (`Updraft.client`, `Updraft.server`); the park needs a third owner or a
    frame lookup.
  - ProfileAreas carries a `building` flag and one frame, which WeatherSound publishes; the park needs a frame per box.
  - LifeGeo and LifePlaces resolve every point through landings keyed by Lifts floor, and `floorAt` takes world levels.
    The staff site is designed against that code.
  - `Kit.Npc.StandFrames` (NpcCast) is a reader the spec didn't list.
  - JeongjaRoute's `onPlinth` and Bars' `planOf` are still world-axis.
  - OwnTower stays a skyline tower (brief 66 move-plan :155, :260), so answer 4 stands.
- **Peers:**
  - b6 starts the four park asks after its set_back and ridge rolls, on the director's word.
  - Send b6 `Kit.SkyGarden`'s path and sha once L1 and L2 land: its SKY GARDEN stop role reads `Name`.
  - b5's Scripts row SkyGlow is on `b5r-67-scripts`.
- **The page** `studio/context/SkyGateParkPlan.luau` (b6's writer; filled by my package's
  `skygate_sky::park_plan(inputs) -> Result<ParkPlan>`) has these keys, in park-local studs:
  - FRAME {plateX, plateY, siteX, siteY, yaw, y0} (a BuildingFrame Frame);
  - GUARD {rect, shoe, top}, DECK {rect, rise}, POOL {rect, landing}, STONES {{c, l, w, yaw}}, PAVILION {plinth};
  - JEONGJA_ROUTE {{name, x, y, level, walk, face?}}, starting at the kiosk's pickup;
  - EDGES {{axis, line, out, a0, a1}}, BOX {x0, y0, z0, x1, y1, z1};
  - POST {x, y, z, face = {dx, dy}}, PICKUP {x, y, z}, HUM (two points), SPILL (nine {x, y}).
  The f64 values sit on a 3-decimal lattice.
- **Turn B work** (plan section 6), after turn A. Three implementers:
  - npc and Kit: the attendant, the staff site, floorAt, serverWant, Food.move and the route registration.
  - Ambience: framed ProfileAreas boxes, WeatherSound hum, the updraft frame per owner, and the park sound
    constructor.
  - Rust: park_plan, the tea kiosk at tower-local x 140 to 153, z -52 to -41, and its tests.
  Then the Play in plan section 9, at turn B.
- **What the implementers found (for the restart):**
  - The study maps garden (x, y) to study (x, z) = 0.9 (120 - y, 120 - x), which is a reflection. So FRAME's yaw is
    derived through the tower's Placement, which also flips study z to plan -y. That combined mapping is unchecked.
  - The page has no `Z`, but `JeongjaRoute.planZ` reads `plan.Z`. The park's datum is z 0, its world points go through
    `BuildingFrame.plateToWorld`, and Bars' `planOf` goes through `worldToPlate`.
  - "Jeongja" has no Kit constant: it is a literal in SkyGardenPlan and MenuData, so it needs one.
  - `LifePlaces.place` reads `FLOORS[spec.floor].z`, so a site post needs its own branch: a snapped world point
    facing `POST.face`.
  - The attendant's "Bar:Jeongja" zone is set after Kit.Food, like the cart's (`Kit.luau:15142`).
  - `ProfileAreas.luau` is not `--!strict`, so it migrates when touched. `WeatherSound.server` publishes boxes as
    Configuration Min and Max for the client `WeatherPlace`, so a framed box also publishes its frame (new Attr names
    in `WeatherSoundNames`).
  - The page is found with FindFirstChild on DalbitContext (one `PlaceNames` entry, added once).
  - SkyCeilingGlow dims every Garden* light under SKY GATE's container (b6). So the terrace fit-out uses other light
    kinds for any light that must not dim with the painting.
## State (2026-11-12, design done and handed over; no code)

- **Live:** nothing of skygate-sky's. No implementer has been started; no worktree but the plan's.
- **Plan (the spec for the build):** `docs/detail-notes/64/fitout/skygate-sky/plan.md`. About 25,110 parts, 335
  Lights and 468 Seats over the nine stops (six terraces 21,682; the park floor 3,426). Judged five rounds by Sonnet
  judges (issues 17, 13, 5, 7, 6; no blocker after round 1). The loop ended at its cap: the round 5 fixes (plan
  section 10) were never read by a judge.
- **The user's answers** (brief 64 item 36, relayed by the director): the floors are built as planned (about
  25,100 parts); the three choices are accepted (terraces in three themed pairs, lights hung from the pergola and
  under the umbrellas, house upholstery on loose seating). Signs: b6 and b5 add a text field to rows; totems and the
  plate are built with their text when it lands, never blank.
- **b6's skeleton is on main** (f5f97bf3e, b6's message of 2026-11-12; not yet read by skygate-sky):
  - the stub is `src/game/fitout/skygate_sky.rs`, exporting `PACKAGE` (name, tower, stops, `hall_via` waypoints in the
    study frame, build); inputs are `FitoutInputs { t, place, stops, walks, pieces }`;
  - ids come from `Stop::element`, model names from `fitout::model_name` (`Fitout-<Floor>-<zone>-<n>`, flat in the
    tower container);
  - `src/game/fitout/pieces.rs` holds the merged table of shared pieces in its header; `bench()` is the one worked
    piece and the others are declared, to be filled in;
  - **the lift lobby dressing stays in this package**, not in `pieces.rs` (only skygate-sky asked for it), which
    replaces plan section 2's "one shared piece";
  - signs are possible now: `GameSign { part, face, text, font, colour, style }` in `GameOut.signs`.
- **Waiting on:** the director's word to start builds (b6: under today's usage cut it is the director's call); b6's
  item 30.3 frames (lobby positions); the shared pieces being filled in `pieces.rs`.

## Taking over the build (for the next skygate-sky)

1. Read `docs/detail-notes/64/fitout-brief.md`, then the plan: section 2 holds every agreement with b6 and b7 as
   facts, section 4 the layout and keep-outs, section 5 the pieces and counts, section 7 the files, elements and
   tests. The five SVG sheets beside it are the layouts the user accepted.
2. b6's skeleton is on main (`tools/rs/seoul-facades/src/game/fitout.rs` and `fitout/pieces.rs`); read it before
   briefing anyone. This package owns only `src/game/fitout/skygate_sky.rs`, its folder and
   `tests/fitout_skygate_sky.rs`; a new shared piece is a spec or patch sent to b6, never an edit here.
   Fitout Models go flat in the tower's container, named `Fitout-<Stop>-<zone>` by the skeleton's one naming
   function (b6's later correction; plan section 2 carries it).
3. A split that keeps implementers off each other's files: the park forecourts and deck; the terraces' base kit;
   the three pairs' own pieces; the lobbies. The lobbies go last: their positions are "to be checked" against b6's
   item 30.3 frames, and the shell space beside each leg hall is unconfirmed and not counted.
4. Keep-outs are reserved before placing (plan section 4): the routes, b7's 6-wide Seat reach, the back trees'
   crowns read from b7's landed trees, each lobby mouth, and in the halls the lift wall's face, the directory bay
   and the staff landing. A clash is a test assertion, never a search.
5. Sources of the plan's numbers: the as-built figures are one read-only studio-reader pass over MOONLIGHT; the
   parts per piece are a helper's offline mock-build tally of the restaurant. Neither was re-measured, so the build's
   own count is the check, and a floor that lands far from its estimate goes to the director.
6. Peers: b6 has the piece list (plan section 7) and the lobby dressing's keep-outs. b7 was told that the forecourt
   paving's joints and border are this package's, using its `src/game/strips.rs`, and had not replied.

## Open items

- Signs: built with their text through `GameOut.signs`; the list, with places and texts, is plan section 8.
- Lobby furnishing positions wait on b6's item 30.3 frames.
- Runtime for the bar, kiosk and game tables is a later brief.
