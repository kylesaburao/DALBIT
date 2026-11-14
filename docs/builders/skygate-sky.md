# skygate-sky: SKY GATE's sky floors, fitted out (brief 64 item 32)

## Pause record (2026-11-13, form: pause; the user closing out after the sky car save)

- **Phase / step:** brief 67 is done through turn B, live (below). Brief 68 (the SKY CAR, dir1's sky-car): skygate-sky
  is the park's owner reviewer only, and every review it was sent is answered OK. Nothing of mine is building.
- **HEAD:** this record's landing on main (the PAUSED reply names it). Nothing uncommitted. Worktree kept:
  `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-sky-mask` (`skygate-sky-mask-cancel` 0ba8f5259, not landed, open item
  below). Worktrees removed at the takeover: `-skygate-sky` and `-skygate-sky-docs`, both landed. The old
  `skygate-sky-67-*` branches stay (the director: leave them).
- **Place:** nothing of mine changed since turn B. Its live sums are context.sums 09f081928 (22,338 / 130148377) and
  the Building's at 0dd53567c. No transient changes, no backups, no half-built folders.
- **Brief 68 park reviews**, all read-only and all OK, read on `sky-car-68-bays` (not on main at the pause):
  - Updraft stand boxes `sky-car-68-updraft` 6a8d596a6: a stand box joins ParkEdge1's Spared, so the gate and the
    ledge deck aren't caught, and nothing else in the park changes. Test nit sent: the park case in
    `studio/player/tests/updraft_skycar.luau:339-370` exercises ParkEdge2 against the fixture; the bay is on ParkEdge1.
  - The gate dd6675603 (the director listed it as a751c24fe, which is b6's shared-surface commit): runs either side of
    x 74 to 86; the study, its closers and SkyGateParkPlan.luau unchanged.
  - Kit 16a8335d8: `Kit.SkyCar.Bar.Name`, read by PlaceNames. It's MOONLIGHT's bay bar, and it merges at the bays'
    turn, since the Rust build reads it.
  - The runs 0b407c4e1 and 6b3c63d82: `gate_split` parts the lowered rows. The glass ends at the post centres, the
    rail a set short, the kerb at the gate's blocks.
  - The fill 7de1ba20c (item 87): the gate's stone reaches back level to the oak deck at 0.9. `GATE_PAST_RUN` and the
    split-order comment in `run/tower.rs` are mine, asked for and done.
  - The walk test 98ba24b8a: obstacles grown G/2 (0.25), a fair model, since it only closes gaps under about one
    0.5 step and no player fits those; all three cases pass (dir1).
- **Brief 68 answers that change my files:** item 81, "Move the loungers". The fit-out plan's +x deck lounger pair
  (x 80, 86, z 88 to 96.2), its umbrella and the bin at (72, 90) move aside to keep a clear walk to the gate at
  x 74 to 86. This is a doc edit to `docs/detail-notes/64/fitout/skygate-sky/plan.md` (Park section), not yet made;
  nothing is built. East of the gate the four loungers and the side table don't fit (x 86 to 107.1), and west of it
  the telescope at x 67.5 and the bench at x 51.75 to 60.75 are near, so the new spots are a fine design question
  (Fable).
- **Brief 67 state:** turns A and B are live (below). The "Next pass" list below is the work left, none of it
  started; each item waits for the director.
- **Waiting on:** the director's pick from the next pass; the bays' MOONLIGHT turn (dir1's) for any re-read it asks.
- **Resume:**
  1. Read this file, then `docs/prompts/68-sky-car.md` items 77 to 89.
  2. Make item 81's plan edit, the loungers moved clear of the gate, once the director agrees the spots.
  3. Ask the director which next-pass item to start. Start with the Somin warn and the second Somin, which need only
     code reads, then the mask rebase onto turn B's Build5o.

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
- **Worktrees:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-sky-mask` (`skygate-sky-mask-cancel`) only. The
  fit-out plan's branch is `skygate-sky-64-plan`.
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
- **Turn B is live in MOONLIGHT** (2026-11-13; released by the user, "Release it", brief 67 at b2f0817aa; the kiosk keeps
  the house finishes, "Keep house palette"). Landed at main 3920cadbd (candidate `skygate-sky-67-turnB-cand` bc183c853,
  the director's `land.sh --director`); context.sums at 09f081928 (22,338 / 130148377, the SkyGateParkSound row added).
  - Carried: 5a-npc (the tea attendant, `StaffSites`), 5a-ambience (framed boxes, hum, the updraft per owner,
    `SkyGateParkSound`, `FrameAttributes`), the park filler and kiosk (`skygate_sky::park_plan_at`, the kiosk gated on
    the park plan through `FitoutInputs.park`), b6's b6-67-turnB with its values slot and the TeaTable in its cushions'
    element (e2b0a8cbc), `PARK_RUNTIME` on, the SwapStamp chain with b5's, the README (file map, 13, 14, 17, 19, 20,
    24, 27, 31, 32) and `docs/detail-notes/6b/interfaces.md`.
  - The writer: Towers graft of SKY GATE only (21 units, equal, +203: the kiosk 194 in `Fitout-SkyFloor-3-0`, the
    nine SkySpill carriers), the context swap (SkyGateParkSound 41 carriers: Wind 12, Water 9, Garden 20; 110 audio
    lines), new SwapStamps on DalbitContext and DalbitSeoul. Workspace 400,509 -> 400,753. Locks PASS, F9 clean;
    its backups deleted. Nothing saved by agents.
  - The Play (Sonnet): PASS on the error gate, the lift to the park (하늘정원 SKY GARDEN; house lifts G, 150, 151),
    the kiosk stools, dusk (9 spill lights, 46 seams Neon, the faders, the SkyGarden area) and the updraft at the
    guard. Partial: the tea set was made at the kiosk, carried by the route and laid with no ride, and CHECK sent the
    attendant back, but the ticket's lane was not readable from outside; a moved pavilion ticket stayed on the
    jeongja's tablet with no refusal notice captured.
- **Next pass** (none started; each waits for the director):
  - The console warn "NpcWalk: Somin Stuck at plan 365.0,-645.6, waypoint 2 of 4" (recovered), and a second staff
    named Somin seen on the house floor: check whether it is a repeated name or a second attendant.
  - The ticket's lane and the move refusal, read server-side (a test hook or a log line), so a Play can show them.
  - b6: a test-only assert that the TeaTable is the lowered row, not the tea set.
  - seoul_mock: `Mock.allowlistScripts` takes an explicit name-to-class table; an unknown name is an error (b6).
  - The kiosk's tablet pad, napkin box and utensil box (5a-rust's list).
  - SkyGateParkSound's `DAY_SOUND` and `AXIS_Y` read from their homes once the build mock carries DalbitSky and
    DalbitPlayer (other owners' files).
  - With b5: a Sky Garden graft would stamp DalbitContext.SkyGarden, but no SkyGarden is built any more; check
    whether that route still exists.
  - Nit: Build5o's inline SwapStamp require belongs beside `kit()`.
  - StandFrames are unchanged: the park stands unturned for the clearance boxes, as the old garden did.
  - The mask's first turn: `skygate-sky-mask-cancel` 0ba8f5259 (sky-rain's Build5o.cancel) rebases onto turn B's
    Build5o; dir1's first stamps (SwapStamp.write on each root without one) are now due only on roots turn B did not
    swap.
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
