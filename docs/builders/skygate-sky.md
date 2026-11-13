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
- **Turn A is live in MOONLIGHT** (2026-11-13). It landed at main 5bd096d22, and the sums landed at 0dd53567c (Building
  56,019 / 209133799; context 22,187 / 26196819, with no SkyGarden row and OwnTower 1823). The moonlight-writer
  grafted the Building's changed chunks from a full kit, since a section rebuilt alone lands unturned on the moved frame,
  then swapped the context whole. Workspace 397,970 parts. Play smoke: 5 of 5 PASS, from server reads.
  - The old garden on 181 is gone and floor 181 is the closed sky storey.
  - `Kit.SkyGarden` and `Kit.WorldRoots` are on main.
  - `Kit.Lifts.GARDEN` is gone.
- **Turn B: the state at the handover** (2026-11-13; skygate-sky replaced at 400k tokens). All branches are local,
  offline, and none is landed. Turn B's MOONLIGHT turn is released only on the user's word.
  - **5a-npc** `skygate-sky-67-5a-npc` (worktree k-bbq-roblox-skygate-sky-5a-npc), head **de464cc24**. Done: 129
    suites PASS, gate ALL PASS. Commits:
    - 0aa7bb6fb: PlaceNames.SkyGateParkPlan.
    - 2169cc5df: Kit.SkyGarden.Place and Key alone (b6 cherry-picked it).
    - e6c46fb27: Kit.
    - c426b843c: DalbitWork/tests/work.luau: a roster entry posted at a staff site needs no WORK chip (g2 told).
    - d0255b53e: context. 5d3b5220c: npc. 32df12dab: Bars. de464cc24: Food.move.
    - Kit names: `Kit.Npc.ParkSite` = "SkyGatePark", the TeaAttendant roster entry (Bartender, CartBar look),
      Jeongja in BarPlaces and BarAllPlaces, and the JobRoles for Bartender.
    - New module `studio/npc/StaffSites.luau`. The site's frame and box live in LifeGeo, because floorAt sits below
      LifePlaces.
    - `StaffSites.mayMove` refuses any ticket, bar or kitchen, that crosses the park/restaurant boundary.
  - **5a-ambience** `skygate-sky-67-5a-amb` (worktree ...-5a-amb), head **f5d379895**. Done: every suite it ran
    passes (updraft, areas, profile, weathersound, frameattributes, updraft_owner, build_mock_test, seoul_build5o,
    district and more), and the gate is ALL PASS (FrameAttributes and SkyGateParkSound are NEW). Commits:
    - 458a25afa: its copy of the PlaceNames commit.
    - 53986e9a2: `DalbitShared/FrameAttributes.luau` (a Frame as six attributes; owner skygate-sky).
    - fcddb199e: the SkyGarden area and the hum on the park page, each box on its own frame; the shared fixture
      `studio/context/tests/skygatepark_fixture.luau`.
    - e101559f1: the updraft, one frame per edge owner. The park owner is `Kit.Updraft.OwnerPark` =
      "DalbitSeoul.Towers.SkyGate.garden-0-0-0". The old garden's owner is removed.
    - d7d4c0111: SkyGateParkSound, built by the context build (25 carriers, 2 DayNight faders).
    - c7cb43469, 7ede0b25f: headers.
    - f5d379895: a test that OwnerPark names a chain the Towers page builds.
    - It flags that the combined candidate needs the full suite (build_mock_test.py bundles the fixture) and the
      numerics regeneration (Kit and build_mock_test.py are numerics inputs).
  - **5a-rust** `skygate-sky-67-park` (worktree ...-park), on b6-67-parkplan 62d702c63, head **be2b664ae**: the page's
    content and the tea kiosk. Its final report was still to come.
    - Filler signatures: `skygate_sky::park_plan(&ParkInputs)` and `park_plan_at(repo: &Path)`. b6's slot is
      `park_plan::plan(PARK_RUNTIME, || skygate_sky::park_plan_at(&root))` in towers.rs on b6-67-turnB (sent to b6).
    - At the handover the worktree held uncommitted edits in b6's fitout.rs and other packages (the PackageValues
      slot). They were told to go to b6 as a patch, not into the branch; check that they did.
    - Values: FRAME {0, 0, 1468.864, -616.338, -209.037, -299}: park-local (x, y, z) = (study x, -study z,
      study y - 1701), so y0 = Kit.Y0 + GROUND_Z + 1701.
      - GUARD: rect x ±161.5, y ±107.75; shoe 0.9; top 4.5.
      - DECK: y -107.1..-73.8, x ±107.1, rise 0.9. It does not reach the guard: its edge is 0.65 off the guard's face.
      - BOX: x ±162, y ±108.65, z -0.2..67.8.
      - EDGES: y ∓108.2, out ∓1, a0/a1 ±161.5.
      - HUM: (0, -108.2, 5) south, then (0, 108.2, 5).
      - POST (149.2, 46.5, 0.4) facing -x; PICKUP (150.55, 54.5, 0.4).
      - SPILL: a 3 x 3 grid at ±71.4 and 0.
      - Route: 23 points. 6 are walked: pickup, the spine at x 119, across the deck walk at y -80, the garden walk,
        the landing. Then 17 scripted hops: the 11 stones, the plinth, the maru entry, the tea table.
      - Its tests assert POST, PICKUP and the route lie inside BOX, from each point's level to level +
        Plan.AVATAR_H.
    - The kiosk: guests and its 2 stools on -x; the attendant on +x.
      - The accepted sheet draws a plain rect with no facing and no route there, so nothing contradicts it.
      - The fridge fronts use the house cart's P:Glass. The plan names no glass finish: that gap goes to the user
        with turn B's release.
  - **SwapStamp** `skygate-sky-67-turnB` (worktree ...-turnB), on main:
    - 55c04909b: SwapStamp.
    - 2e24a24f7: Build5o.swap stamps the new root (context and district).
    - a09031c37: the moonlight-writer sentence (director-approved).
    - b5's chain `b5-66-stamp` fe0944319, 44634e1a1 sits on it.
    - **Landing rule:** these land in one landing with b5's SeoulFingerprint skip (57ef7948c, and seoul_core's
      stand-in fcdc1de2b), and the turn's swap runs only after it. Stamping without the skip makes every later
      district graft refuse ("the section DalbitDistrict is itself the unit").
  - **TEA_CUSHIONS** `skygate-sky-67-teanames` 5c8f976ac (worktree ...-tea). b6 builds its TabletPlace hook on it,
    naming the centre block TeaTable and reading Kit.SkyGarden.Place, Key and Name. It lands with b6-67-turnB.
  - **The mask's first turn** (after turn B): `skygate-sky-mask-cancel` 0ba8f5259 (worktree ...-mask), sky-rain's
    revised Build5o.cancel. seoul_build5o and district PASS. dir1's first-stamps step: SwapStamp.write once on each root
    with no stamp, after turn B's chain is live.
- **Turn B's combined candidate** (the next skygate-sky builds it):
  - **Contents:**
    - 5a-npc and 5a-ambience merged. Keep 5a-npc's version of the fixture's route, POST and PICKUP; drop
      5a-ambience's duplicate PlaceNames commit.
    - The FoodBus.luau header fix: routes are keyed by a floor or a staff-site key.
    - The SwapStamp chain with b5's skip.
    - b6's `b6-67-turnB`, with the filler slot and TEA_CUSHIONS. b6 sends its final head through the director.
  - **Checks on it:** the numerics regeneration (`generate_numerics.py --plain`, then prepared_freshness), the full
    suite, `eclipse_proofs.sh origin/main` and `rave_golden.sh origin/main` in sequence, the gate, and the folder check
    from the merge base.
  - **The expected diff:**
    - Context: SkyGateParkSound in. The context swap restamps.
    - Seoul/Towers: b6's elements: the TabletPlace, the glow Model with its 9 spill carriers, the kiosk, the stop
      role, the regenerated pages.
    - Every studio/build and studio/context commit since each root's last live build.
  - **Then:** bring it to the director for the user's release.
  - **Turn B's Play** (spec section 9, plus):
    - The pickup walk's two coincident end waypoints.
    - With no page, the jeongja's lane still reads served, so orders wait.
    - The fridge-glass gap goes to the user with the release.
  - **Also in the candidate, from 5a-ambience's report:**
    - README sections 14 (around line 2300: the hum and the SkyGarden area) and 32 (around line 7065: the edges and
      OwnerSkyGarden) still describe the old garden. Update them.
    - Three copied values to fold back to their homes, if the gate and the module layout allow:
      - SkyGateParkSound's `DAY_SOUND` copies SkyNames.DaySound, which a context constructor can't reach.
      - `AXIS_Y` copies UpdraftRules.Axis.Y.
      - FrameAttributes' Frame type repeats BuildingFrame.Frame's shape, because plain luau doesn't follow the
        DalbitShared symlink.
    - BOX.z1 (67.8) is the park's updraft band top. It stays below the lowest LegTerrace deck (151.6 over the park),
      so no terrace player is pushed back onto the park.
- **Open after turn B:**
  - With b5: a Sky Garden graft would stamp DalbitContext.SkyGarden, but no SkyGarden is built any more. Check whether
    that route still exists.
  - Nit: Build5o's inline SwapStamp require belongs beside `kit()`.
  - StandFrames are unchanged: the park stands unturned for the clearance boxes, as the old garden did.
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
- **The page** `studio/context/SkyGateParkPlan.luau` (b6's writer; filled by my package's
  `skygate_sky::park_plan(inputs) -> Result<ParkPlan>`) has these keys, in park-local studs:
  - FRAME {plateX, plateY, siteX, siteY, yaw, y0} (a BuildingFrame Frame);
  - GUARD {rect, shoe, top}, DECK {rect, rise}, POOL {rect, landing}, STONES {{c, l, w, yaw}}, PAVILION {plinth};
  - JEONGJA_ROUTE {{name, x, y, level, walk, face?}}, starting at the kiosk's pickup;
  - EDGES {{axis, line, out, a0, a1}}, BOX {x0, y0, z0, x1, y1, z1};
  - POST {x, y, z, face = {dx, dy}}, PICKUP {x, y, z}, HUM (two points), SPILL (nine {x, y}).
  The f64 values sit on a 3-decimal lattice.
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
