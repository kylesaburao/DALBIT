# gust-sky: MOONLIGHT's move into GUST's junction storey (brief 66)

Started 2026-11-12 by the director (session k-bbq-roblox) on GUST's sky floor fit-out (brief 64 item 32); the user
withdrew that the same day (brief 64 item 35) and asked for the move to be planned. The first gust-sky ran on Fable
and wrote the plan. From here a new gust-sky on Opus orchestrates the move and calls Fable design subagents for fine
physical detail (the user, 2026-11-12: "Fable is reserved for high detail or important physical design work. Opus is
suitable for orchestrator"; `.claude/agents/builder.md`). Implementers and build helpers are Opus; judges are Sonnet.

## Pause record (2026-11-14T02:07Z, form: pause; the user closing out after the sky car save)
- Phase / step: brief 66's post-move pass done; brief 68 reviews done. Nothing in flight; no worktree but
  `-gust-sky-h` (kept: `gust-sky-1b-h`, three step 1b commits folded into the close, not on main by patch) and this
  docs worktree.
- HEAD: origin/main at landing (this record); nothing uncommitted.
- Place: no gust-sky writes this session; MOONLIGHT's Plays were read-only (F6e ring, park lift, NPC walk diagnostic).
- Transient changes left in the place: none (the diagnostic Play's WaitTrace, log hook and UMBRA HoldOpen were Play-only).
- Done this session (the fifth Opus gust-sky):
  - F6e (21.37) live 1e79f1f5e; after-the-fact 217 suites and check.sh PASS; MOONLIGHT Play PASS (no catch inside J,
    rail jumps at the East face middle, its end and the NE chamfer set down on the ring, the pond lap). Section
    "Handover state (... the fourth ...)" holds the detail.
  - UpdraftKind cleared once its gust's carry ends: main 2864cc549. The UpdraftRules/tests split: closed, no split.
  - The park lift's live check PASS (the director's playtest); its "outside the cab" sighting is the rider keep
    (Kit.Lifts.StrandTimeout, Dispatch Strand, LiftCars.setOut), closed.
  - Brief 68 owner reviews, all OK: (a) desks 956be2c11; (b) LifeSkyCar 9aa857ab3 (gust-sky the NPC owner's stand-in);
    (c) updraft stand boxes and rider exemption 6a8d596a6, final abc3e82f2 (meets reads band and net); LiftHudLayout
    panelSlot 477555d20; Kit.Npc.SkyCar.HostRole fab25d951 (the literal held for the bays' Rust reader, pinned to
    LifeNames.Role.Host by npc/tests/kit.luau).
  - The Lifts.luau and Streets.server.luau splits: already done by g2 (3d0a680ad, 77035ed20; 443 and 206 lines).
- NPC walks (post-move list), by item:
  - Dancers' NoPath on 150 (Taemin, plan (200.8, 86) to (199, 178)): closed; the run (3b1cf3d08) predates the U-booth
    fix 75d8898c4. g4's next pass: ClubLifeDancer.luau trySeat (about :265) unseats after a failed slide-in with no
    stepOff (the director noted it for g4).
  - Gather NoPath: closed as the booth class (same run; MOONLIGHT's probe 2026-11-13: the 151 south lounger row's 12
    approaches all reach the lift hall; UMBRA's failing approaches are inner U backs the runtime slides to).
  - Two approach leads closed (Booth_184's east mouth (198.2, 20.4) and Lounger_150_222's glass side (146.9, 226.0)):
    a walk falls through to the next approach; reopen only if a Play logs a NoPath whose goal is either point.
  - Stuck at plan (63, 127) on 150 (the lift hall's west waiting row): watch-only, reopened by any Play line with its
    start point. If its walker came from another door's waiting spot, the drafted fix is in the session scratchpad's
    gust-sky-walkplay/impl-briefs.md, restated: a re-gathering guest steps out of the row first
    (PostSlots.out, as staff since 9a9f1914a; LifeParties, LifeLeave gather, LifeWalk rowOut).
  - Haewon's Stuck on G ("NpcWalk: Haewon Stuck at plan 1599.3,0.6 to 1699.0,-266.9: waypoint 7 of 79 at plan
    1603.4,-5.9, 0 bodies within 4.0 of it, formation Alone, floor G, 0 retries, no step out"): the streets owner's,
    on the director's handoff post-move list.
- Half done: none.
- Waiting on: nothing.
- Resume: 1) read this record and the director's RESUME brief; 2) any watch-only item a later Play reopens; 3) the
  open points in "Open points for the next gust-sky".

## The area

- **Owns:** the move of MOONLIGHT (the restaurant's two floors with HWA, UMBRA and ECLIPSE) into GUST's junction
  storey J (2,000 to 2,092) and its planted ring: its design, its order of work and its MOONLIGHT turns.
- **Does not own:** `tools/rs/seoul-facades` (b6's), the facade's near-view detail design (b7's), GUST's ground hall
  fit-out (gust-lobby's), b5's crates, the show fixtures, and the runtime systems whose owners the plan proposes
  (section 8) until the director confirms them.
- **Brief:** `docs/prompts/66-moonlight-move.md` (the user's words, direction and ten answers).
- **The accepted plan:** `docs/detail-notes/66/move-plan.md`, render `move-fit.svg` beside it. Read it whole before
  anything else: sections 4 (the fit), 7 (arrival and lifts), 8 (every system, with owners) and 9 (order and turns).
- **Withdrawn, kept as a record:** `docs/detail-notes/64/fitout/gust-sky/plan.md`.
- **Worktrees (2026-11-12, step 1b closed):** all under `/Users/kyle/Documents/MOONLIGHT/`: `k-bbq-roblox-gust-sky-close`
  (`gust-sky-1b-close`, lands at turn 3), the turn-3 branches `-switch`, `-joints`, `-npcg`,
  `-npccast`, `-pathgate`, `-step3`, `-switchtests`, `-liftexit` and `-final`, `-g` (`gust-sky-g`, holds the held commit 0cdc4e917 at its tip), `-docs`
  (docs-only landings). Landed or folded into the close branch, safe to remove: `-e` (`gust-sky-1b-e`), `-f`
  (`gust-sky-1b-f`), `-h` (`gust-sky-1b-h` 516fefb82, backup `gust-sky-1b-h-orig`), `-j` (`gust-sky-1b-j`, landed at
  3cc8fa045). Step 1's branches (`gust-sky-66-frame` and its `-b/-c/-d`, the sums and
  docs branches) all landed; their worktrees are removed and the branches kept.

## Step 1 (the building frame at today's place; the user, answer 11: "Start step 1 now, offline")

- **The director's calls on step 1** (brief 66): step 1 is the frame (`studio/build/BuildingFrame.luau`, plain numbers;
  `Kit.Building` a frozen literal at today's place), the set-on-frame step (`Build/OnFrame.luau`, the last step of
  `docs/ops/build.md`'s swap recipe) with its stamped-attribute table and turned-frame test, Snapshot in the building's
  frame (an optional argument, the Building root only), the three gates (pathfinding, clearances, joints) and about 24
  world-to-plate inverses. gust-sky may edit food, bars, work, mix and club files for conversions only, one commit per
  area, club last, telling g2 (food, bars, work, mix) or g4 (club) of each file. The ECLIPSE/Hanmadang numerics are
  regenerated on gust-sky's branch by its implementer and must come back byte-identical (only hashes and Kit reads
  change), else stop. Everything stays on `gust-sky-66-frame` until turn 1 (a sibling build, empty trial diff), which
  waits for the director's release; that landing carries about 25 files from other areas.
- **Proof:** `studio/gates/mock_snapshot.py --ref origin/main` SAME on all five roots, focused suites, `--check-new`.
- **The section 8 owners** are confirmed as gust-sky proposed them (area map rows in `docs/builders/README.md`).
- **Answer 12:** the cars stay homed at 151 (plan section 8's lifts row).
- **Done (implementer A, on `gust-sky-66-frame`):** d02f5d0b7 the frame (BuildingFrame, Kit.Building), 6cfac5652
  Snapshot in the frame, 42cadafbe the Build's set-on-frame step (`Build.onFrame`, `Build/OnFrame.luau`), f90abdbdf the
  three gates, b578b9687 the turned-frame test reads the whole Building in its frame. 22 focused suites PASS,
  mock_snapshot SAME on all five roots, `--check-new` ALL PASS (3 new files at 0). `which_suites` lists 262 suites for
  the branch (186 from Kit's new block): they run at turn 1's landing.
- **Step 1 ready for turn 1 (2026-11-12):** `gust-sky-66-frame` at 0542957a5 holds A's frame commits and B's (npc 4993d2223,
  lifts 91d1632e6, player 124165e47, sky 6c342090e), C's (food fad7a73ef, bars 84617995e, work 0d9e67cab, mix
  eb661785e) and D's (club 88bedb472) migrations, merged. `mock_snapshot.py --ref origin/main` SAME on all five roots
  at 0542957a5; the ECLIPSE/Hanmadang numerics regenerated byte-identical (manifest unchanged), `--check --plain` PASS,
  prepared_freshness PASS, prepared/venue_wire/rave_show PASS, ECLIPSE proofs SAME; each implementer's focused suites
  and `--check-new` PASS. g2 and g4 told of every file in their areas (g2: HallPulse.client.luau:422 is the only line
  of mine in that file).
- **Turn 1 done (2026-11-12; the user, answer 13: "GUST move, turn 1 now"):** step 1 landed at 1864d7ba7 (213 suites,
  gate ALL PASS, 6 counts down; ECLIPSE proofs and rave golden SAME). The moonlight-writer built the sibling with
  `Build.onFrame` last; the trial diff (Snapshot given `Kit.Building`) was exactly the 2 accepted MusicDj rows (0c0521d1d,
  asset 125586394550795 to 105297737079379); swapped; locks PASS, joints PASS offline (54,116 parts, 0 offenders),
  clearances 129 lines unchanged in value. The Building is 54,924 parts; MOONLIGHT 398,551 of 750,000. building.sums
  at 11503b4aa. Five clearance lines name a different part hit at the same value (the ECLIPSE flush door and its jamb
  line: InteriorWall_Hwa to InteriorWall_Eclipse; the hall ledge stool, the wing 2-top to ledge stools and the communal
  south lane: Cushion to Seat): co-located parts, accepted by the director, no change.
- **Turn 1 smoke Play (a new Sonnet playtest):** spawn, the lift 151 to 150 and back, a seat, ECLIPSE's show, the
  error gate and the spawn-to-stair pathfinding check (main to stair top: Success, 14 waypoints) all PASS; the backup
  `ServerStorage.Building_66turn1` deleted after it.
- **Step 1b also:** `studio/services/ReplicatedStorage/DalbitShared/BuildingFrame.luau` is a symlink, which does not
  sync under a running serve (`docs/ops/rojo.md`); replace it with a regular forwarder file.
- **Turn 1 checklist:** (1) rebase `gust-sky-66-frame` onto main, re-check HallPulse.client.luau:422 after g2's item 193
  edits; (2) land it through land.sh (its suites, about 262, wait until no other heavy build runs), with the Rojo
  folder check printing nothing; (3) the director lands the recipe text below with it; (4) a moonlight-writer turn:
  the Building built as a sibling per `docs/ops/build.md`'s swap recipe, `Build.onFrame` its last step (a no-op at
  today's frame), the trial diff (Snapshot with `Kit.Building`) empty, the swap, the gates.
- **Doc text the director lands with turn 1:** `docs/ops/build.md` swap recipe step 2, after "then Build.motion(root)
  once": "then Build.onFrame(root) once (the order of Build.building)"; every Building Snapshot call in build.md (~:57,
  ~:85, ~:328) and gates.md (~:155, ~:157, ~:172) passes `require(c.Kit).Building` as the last argument; gates.md ~:182
  and ~:200 document the optional trailing frame.
- **gust-sky's call as the sky's owner (tell the user at turn 3):** the drone show turns and moves with the house
  (`sky/SkyDrones.luau` takes its origin and axes from the frame), so the show keeps its place round the restaurant.
- **Open for step 1b or step 3 (from implementer A):** on a turned frame 1,583 of 55,955 snapshot lines read otherwise
  (a yaw of plus or minus 180 written with the other sign, 0.0005 rounding boundaries, the pitch-90 gimbal), to settle in
  `Snapshot.luau` before the move's turn; a lone `Build.zone`, props or sizzle rerun is not set on the frame; the
  identity early return assumes the frame's y0 equals Kit.Y0; the WorldPivot carry is tested only on the mock.

## Handover state (2026-11-13, the fourth Opus gust-sky, replaced at about 400k tokens; read this first)

Worktrees, all under `/Users/kyle/Documents/MOONLIGHT/` (the fifth gust-sky removed every landed one, 2026-11-13):
`-gust-sky-docs` (docs landings), `-gust-sky-f6e` (branch `gust-sky-f6e`, F6e, in the director's landing queue),
`-gust-sky-h` (`gust-sky-1b-h`, kept: three commits not on main by
patch, folded into step 1b's close).

**Live on main (code reaches MOONLIGHT through Rojo):**
- NPC walks: stalls 4cd8a6078 (NpcSteer split out of NpcWalk; an idle body counts as still, NpcSense.isStill; a still
  body is passed from where it stands, keep-right else the other side, else brush or stop; staff step out of a shared
  row first); kitchen stands 47cc83f37 (a visit bodyguard never stands on a table top, StandSearch.onLevel; a post
  steps out only when its line holds other stands, PostSlots.sharesLine); serve points a40266e4e (ServeSpot: servers
  stand ServeGap past the chair's back, else the Seat-face stand where the first has no room; the lower NW room's SE
  stand 2.14 to 2.50 clear, the likely NoPath on 150). MOONLIGHT's Play: 0 Stuck lines at the pass row, the 151
  lounge and UMBRA's aisle. Amara's NoPath closed as not reproducible.
- The park lift runtime ef2643f26 (brief 66 21.2, 21.3, 21.33): DalbitLifts bank `ParkCar` "7", stops ParkMain (151)
  and ParkCourt ("PARK 공원", HUD "PARK"), a near teleport ride between gust-hall's two fixed cabs; names in
  Kit.Lifts.Park.Names (leaves ParkLiftDoor/ParkLiftSeam shared, matched to the nearer stop; ParkCabFloor151/Park;
  markers ParkCall151/Park, ParkPanel in the 151 cab's NE corner, ParkDisplay151/Park; the runtime sets each marker
  Transparency 1, CanQuery and CanTouch false). Silent off while no park part exists; warns on a partial or doubled
  set. Hum and LiftHall zone kept (the director).
- The spawn turn (21.36), MOONLIGHT live: LobbySpawn in the 151 lobby is the only spawn; GroundHall builds none;
  Kit.Arrival governs only the G hall. Sums c8fa48172. GroundHall always takes the whole-root swap (build.md).
- README §1 and §2 on GUST's frame, the part cap pointing at rules.md (11c814224, bc2b8395c).

**F6e, brief 66 21.37 (the user: "just disable the safety lift inside gust skyfloor entirely. Keep it so a player cannot
jump off gust tower"), live on main 1e79f1f5e (d94a90cba the ring, 89d2a426f the removal and wire-in; shipped by the
user's word before its suites; after the fact at 1e79f1f5e: 217 suites passed, `CHECK_BASE=3e91c69aa check.sh` PASS;
msizes 54 of 54). MOONLIGHT's Play (a Sonnet playtest, 2026-11-13): no carry off the hall stair's upper flight; a real
jump over the rail at the East face middle, its end and the NE chamfer carried back to stand 0.9 to 1.2 inside the
rail; the pond lap clean; a bridge or balcony edge at 2,032 not found, not run. M1 (a risk review): the net under the
ring reaches only GUST's own setback roofs (falls only); the ground hall is under NetBottom, the park beyond NetOut. It replaces
F6b/F6d's court catch (eb6e500dc, 093e0867d): no updraft catch anywhere inside J (the portal bands and net, the court,
UpdraftFall, the steps' spares, pieces, catchTop all removed, with gust_court_kit.rs); one catch at GUST's outer edge,
the ring band's rail (nothing else stops a running jump: the rail is 5 over the eave at face middles, about 2.85 at the
chamfers; default JumpHeight 7.2). Kit.Updraft.Ring: 8 entries (4 faces, 4 chamfers), 60 straight runs, vertices
{x, y, top, floor} pinned to build_gust by `tools/rs/seoul-facades/tests/gust_ring_kit.rs`, each entry with a Spared
list (brief 68's bay spares its opening there); UpdraftEdge (unit-direction edges; a run catches only within its
sector from GUST's axis, Ring.Hub), UpdraftRing (Kit to edges); floors slope along each run; ceil Plan.Z_DECK_TOP.
SKY GATE's park edges (turn B, OwnerPark) converted to unit-direction edges with identical carries.

**Brief 68 (the sky car, sky-car's), gust-sky's OKs** (docs/detail-notes/68/proposals.md):
- (a) N host desks: OK. sky-car's `sky-car-68-desks` 24997afaa reviewed OK with five small changes sent to the director:
  deterministic pick and a warning on duplicate desk keys (HostDesks.luau:137-150) and on non-Attachment sites; a
  warning on unknown desk keys (HostDesk.luau:418, :451); one "NoPlayer" constant, assign's literals to the names
  table, HostDesk.luau to --!strict; two comment nits; tests for both warnings. VIP and the picker stay house-wide
  (README §14 to say so; the HOST panel shows no desk). No constructor reads Kit.Party.Desks.
- (a) recheck: `sky-car-68-desks` 956be2c11 OK (the five done; hostdesk 37, deskrows 5 rerun).
- (b) NPC Life: `sky-car-68-life` 9aa857ab3 OK (gust-sky the NPC owner's stand-in, the director 2026-11-13). The seam
  is LifeSkyCar (LifeArrive one call plus p.arriveLimit, LifeLeave one call), SkyCarPartyRules pure; no Machine or
  LifePlaces change; a trip past RideLimit after take-off sets out at the far bay (accepted: the lift fallback is for a
  car that never comes); an error from booking on finishes the trip and sends the party by lift (Rules.guarded).
- LiftHudLayout's slot function: OK for sky-car to export it for the SKY CAR HUD (output byte-identical, tests kept,
  its own commit).
- (c) Updraft: OK with changes: tests in a new `studio/player/tests/updraft_skycar.luau`; stand boxes read once at
  server start, faces as unit-direction edges; each stand box joins the Spared list of every ring entry it overlaps;
  the rider exemption pure in UpdraftRules, checked on client and server.

**Open, in order:**
1. The park lift's live check (the leaves slide in the shaft glass, the displays, the HUD chip): to be checked whether
   gust-hall's hall turn Play covered it.
2. The updraft's kind attribute: done, `gust-sky-kind` on main 2864cc549 (UpdraftKind cleared each scan once the last
   gust's carry has ended; UpdraftGust stays).
3. Splits of `UpdraftRules.luau` and `player/tests/updraft.luau`: closed with no split (the director, 2026-11-13):
   after F6e 544 lines with 10 top-level locals and 870 with 56, far under the split rule.
4. Brief 68 (c) (the updraft's bay spares and rider exemption) comes to gust-sky for review when sky-car has it.

## Handover state (2026-11-13, the third Opus gust-sky, replaced at about 400k tokens)

The post-move pass (brief 66 answers 24, 25 and 27) is mostly done. The new gust-sky starts with F6 (below), then the
NPC walk leftovers. Its worktrees (all under `/Users/kyle/Documents/MOONLIGHT/`): `k-bbq-roblox-gust-sky-f6` (branch
`gust-sky-f6`, live work), `-gust-sky-docs` (docs landings); landed and safe to remove: `-gust-sky-walks`,
`-gust-sky-split`, `-gust-sky-djway`, `-gust-sky-g` (`gust-sky-67-lifts` landed with turn A).

**Live on main (all code only, no built output):**
- 75d8898c4: the U-booths (UMBRA Booth_152/168/184, ECLIPSE VipBooth_174/190) are one joined bench each; only the open
  ends are approached from the aisle; inner seats are slid to and from their party group's end (NpcSlide: per-seat
  pace, queueWait); after a slide out the step-off goes to the end seat's opening approach (SeatGroups.leaveTo);
  LifeHost, LifeWarm and ClubLifeSpawn.seatAt place by the bench (answer 27: "Slide in from the ends").
- b0cf6fa3f: SeatGroups split into SeatGroups (420 lines), SeatBench (bench rules) and SeatOrder (ordering); names
  re-exported; the build mock bundles both (a build_mock_test.py change regenerates PreparedNumerics, hash only).
- ec70f57fa: the main floor's HallDj (Junseo) walks to a stand at about plan (57, 21) north of the DJ booth's west
  speaker slot, then scripted hops (LifeWalk.followRoute) through the slot onto the plinth to its post (68, 7), and the
  reverse at clock-in (studio/npc/DjWay.luau, LifeClock). MOONLIGHT's read-only Play (2026-11-13) traced both walks
  through the slot with no NoPath, Stuck or set-onto.
- Turn A (brief 67, live): the house lifts lose 181 and the service lift its GARDEN stop; Kit.Lifts.Closed = {}.

**F6, the new gust-sky's first work (for gust-room's walls turn; dir1's TestPlace Play of fef92be4c, 2026-11-13).**
`gust-sky-f6` fef92be4c on gust-room-xupdraft afc5192b8 (gust-room-build 3568b9ecc, Kit.Room.Built on). Rule (c), the
director's call: with Kit.Room.Built on, the portal nets catch a body under the deck's top (Kit.Room.Deck.Boards)
except inside Kit.Room.KeepOut.StepsW/StepsN (plate terms); with it off, today's catch (UpdraftRules.edges reads
room.Built; README section 32 current). The walls themselves passed; F6 failed twice:
1. A lift loop: a player on the court slab at plate (190, 265), in the north opening's line, is lifted to z 77, falls
   and is lifted again for over 35 s, never landing; the same catch from x 148 lands. The set-down point, or the lift's
   top in the opening's line, drops the player back into the net.
2. Coverage: a player who walks off the W steps onto the court at x -39 is never picked up (TestPlace's court floor was
   a scratch part at plate z -12). The court has no way out until gust-hall's stair and lift exist (no doorway into
   MOONLIGHT, the decks about 30 over it, no GUST core at J), so (c) must cover the whole court round MOONLIGHT except
   the steps' boxes, not only the portal-end strips.
The fixed sha goes to the director, who passes it to dir1 (folder range) and moves TestPlace for a short re-Play of
these cases. Full retirement of the portal edges waits for the court's stair and doorways (move plan F6).

**NPC walk leftovers (offline first; a Play only when offline can't show it; MOONLIGHT read-only on the director's
grant):**
- Crowd stalls are real stalls, not false reports: a walker presses into standing bodies when no sidestep fits
  (NpcManners/NpcSense; NpcSense.luau ~:130 counts a body as still only when seated or Busy, so idle queuers read as
  walkers). Cases: Seojin by the main floor's waiting lounge (plan 56.5, 113.5; TestPlace2), Seoa in UMBRA's 3-wide
  aisle (169.1, 19.8 on 150; MOONLIGHT), and, from MOONLIGHT's 2026-11-13 Play, Yejin at the kitchen pass's staff
  row: "NpcWalk: Yejin Stuck at plan 24.8,172.0 to 229.9,160.0: waypoint 3 of 101 at plan 32.5,172.1, 2 bodies
  within 4.0 of it" with Dongwook (28.2, 170.9) and Minho (26.3, 171.4) standing idle (not seated, not walking) on
  their station slots (LifePlaces' station row on the pass's north side, slots 2 studs apart at y 171). The staff
  Stuck lines (Jungwoo at (33, 171), ServerDining, ServerFloater) are this class at the pass row. The director held
  the fix until a Play named the bodies; it now has: idle staff on adjacent station slots, idle queuers in the lounge.
  Fix at the cause (a walker leaving a slot row steps out of the row first, or slots spaced for a body to pass; idle
  bodies as obstacles to plan or step round), never in NpcWalk.luau (917 lines).
- Amara's NoPath ("at plan 91.0,9.5 to 235.3,74.8" on 151; no full line kept, none in the last Play): the start is the
  hall's east window-ledge stool approach (open floor); the goal is likely the east wing ledge stool at (233.5, 75)'s
  glass-side approach in a band about 1.4 wide (inferred). Fix in NpcApproach/SeatBench: prefer the side away from
  what the seat faces and return no point without a body's room.
- "NpcWalk: Dongwook NoPath at plan 58.4,167.0 to 27.4,171.0 ... floor 150" at startup (a 151 station goal from 150?).
- B (Stuck at plan (63, 127) on 150): closed, not reproduced in three runs.

## Handover state (2026-11-12, the second Opus gust-sky; step 1b closed; read this first)

The user's priority is answer 18 (MOONLIGHT's floors move into GUST first): the critical path is b7's design and b6's
build (the facade, accepted at answer 20; the storey as one tall interior hall with a park in the court, answer 21, which
the move waits for), the step 3 test build and Play in TestPlace2 (b5; no captures, answer 19), then turn 3. Turn 3
carries only the spawn, the elevator hall and the six lifts' G landing in GUST's otherwise empty ground hall
(gust-lobby's fit-out follows later), and the facade.

**Step 3 closed (2026-11-12).** The turn-3 chain b5 stacks on `turn3-66`, in order:
- `6c2212b63` (`gust-sky-1b-close`): H's box stamps, I's G arrival (without the held 181/GARDEN commit), the turned
  pitFootprint and pitframe tests.
- `98084a39a` (`gust-sky-turn3-switch`): the switch (Kit.Building on the move's frame, Kit.Arrival Gust, Kit.Lifts.Closed
  { GARDEN }).
- `92140d29e` (`gust-sky-step3`): joints rounding; NPC G places; NpcCast boxes on the frame; the UMBRA retry and the final
  leg; the gate at the NPC radius with negative controls; the arrival test, NpcSense.probe, Streets on WalkFailSite.
- `31d2ae6e1` and `8aca3c3e5` (`gust-sky-switchtests`): the switch's tests and mocks, fixtures by name.
- `ffde8ae96` (`gust-sky-liftexit`): NpcCast boxes per landing frame; the lift doorway steps (the house banks and the
  service car).
- `97f9c9dad` (`gust-sky-final`): short paths taking the leg (13d5648fd); gates.md's turned baseline and release-check's
  bar.

Proofs: GOLDEN SAME and ECLIPSE PROOFS SAME at each step; the gate replay 330 ok, 3 narrow, 1 leg, 0 FAIL with both
controls ok (`docs/ops/gates.md` "Walkability gate in Play mode"); release PASS.

**Turn 3 live (2026-11-13):** MOONLIGHT main db062da69, building sums 10d21bd96, gates PASS, Play 1 to 11 PASS (6 and
8 on a replay): parties arrive, seat and leave through G to HallRelease within 2 studs; a player's order lands in about
70 s. The move is closed; the next pass waits for the user (the director's list: 7d95317bc).

**The post-move pass (brief 66 answer 25, 2026-11-13; the third gust-sky, Opus).** gust-sky's items, in order: the NPC
walks below, then the `Lifts.luau` and `Streets.server.luau` splits (sibling modules only; Rojo stays connected). Work
in `k-bbq-roblox-gust-sky-walks` (branch `gust-sky-walks`). Ownership notes from the director (2026-11-13):
- the building's bronze fins (answer 3, move plan F5) are not removed yet: gust-room's (dir1) wall design takes them;
- the corridor-end balustrade opening (Systems.Portal SouthEnd/NorthEnd, `Facade.portalEnd`) is gust-room's; stay out
  of it unless the director relays a request. gust-sky keeps the updraft edges' retirement (F6, when the court's work
  lands; leave the edges as they are now) and the NPC and route side of answer 21.1's bridges;
- studio/sky's rain carriers stay untouched (21.5's rain inside J is a dir1 builder's);
- brief 67 resumed (skygate-sky): turn A carries its L1 (the readers), the held commit rebased (below) and its 5b
  (the old garden out, so the jeongja gate is moot); the isClosed readers (Kit TELEPORT chips, LiftBanks, LiftGeometry,
  sky/tests/teleport) stay green with Closed empty.

Post-move open items (counts from MOONLIGHT's turn-3 Play unless marked):
- **NPC walks: the U-booths (A and C, one class) are fixed, live at main 75d8898c4 (answer 27: "Slide in from the
  ends").** Fitout.booth's five booths (Booth_152/168/184, VipBooth_174/190) have navmesh-island insides on the turned
  grid; a U's runs now join into one bench (SeatGroups), only its open-end seats are approached from the aisle, inner
  seats are slid to from their party group's end and left the same way (NpcSlide: per-seat pace, queueWait), the
  step-off after a slide out goes to the end seat's opening approach (SeatGroups.leaveTo), and LifeHost, LifeWarm and
  ClubLifeSpawn.seatAt place by the bench. TestPlace2 Play: guests slid in from the open end; the console clean live.
- B (Stuck at plan (63, 127) on 150): closed as not reproduced in two runs; reopen if it reappears.
- Next pass (the director's list): Seojin's crowd Stuck by the waiting lounge (manners yielding, 151); "Amara NoPath at
  plan 91.0,9.5 to 235.3,74.8" on 151; SeatGroups.luau (993 lines) splits before more is added; the 151 staff Stuck
  lines (not reproduced in TestPlace2's run). The Lifts and Streets splits are g2's.
- **F6 (the portal's updraft edges), for gust-room's walls turn:** `gust-sky-f6` def14b120 on gust-room-xupdraft
  a24e9ce89: past each portal end the net catches a body at or under the deck (Kit.Room.Deck.Boards) except inside
  Kit.Room.KeepOut.StepsW/StepsN (plate terms), as today when the walls' switch is off. Still to do: rebase onto
  gust-room's new xupdraft sha, wire `ROOM_BUILT` (Updraft.server.luau:88, a placeholder `true`) to Kit.Room.Built,
  and fix README section 32's edges sentence. Full retirement waits for the court's stair and doorways (move plan F6).
- Turn A (brief 67, live): `gust-sky-67-lifts` c9b394077 (the held commit rebased on skygate-sky's L1 4efa5c290, with
  `Kit.Lifts.Closed = {}`) and d35d83147 (the lift tests stop reading GARDEN); skygate-sky stacks L1 and 5b on them.
- HallPulse: "no hall light fixtures found under the Building", so the hall lights don't pulse; check streaming against
  the fixture lookup on the moved Building.
- Watch for "Carry job failed" in MOONLIGHT's Play (none in 417 s on the turned building in TestPlace2).
- The street release at `Kit.Streets.HallRelease` is the interim until gust-lobby's fit-out and the street route's Rust
  rewrite (move plan section 8, Streets row).
- `Lifts.luau` (1,425 lines), `Streets.server.luau` (999) and `NpcWalk.luau` (989) are near or over the split rule.
- `Kit.luau` is about 17k lines.
- Coverage gaps: `ClubRigInlay.tileOf` and `ClubRigHaze`'s field boxes are not driven on a turned frame.
- The elevator hall's boxes in `StandFrames` are not checked offline against the real Kit (ContextPlan does not load
  offline).

- **Landed on main:** step 1 (turn 1 live; building.sums 11503b4aa); step 1b's runtime part at 3755b3110 (implementers
  E and F: npc, sky, sound, updraft, profile areas, food, bars, work, mix, additive Kit values); J's club conversions at
  **3cc8fa045** (ClubMin/Max, VestibuleMin/Max, PitCenter as venue-plate Vector3s, each venue's frame fixed on the client
  at require: ECLIPSE on Kit.Building, the rest on Kit.Site; new `studio/club/client/VenueFrame.luau`
  place/raised/toWorld/toPlan/toWorldVector; LaserFan `deps.place`; numerics hashes only). g4's answer-8 playback is on
  main at d63364515 (SavedFrame.pointOf).
- **Step 1b closed: `gust-sky-1b-close` at 6c2212b63** (worktree `-gust-sky-close`, on main d32d6d798; backup
  `gust-sky-1b-close-pre`): H (the Build's boxes as centre CFrame plus size: `VipBox`/`VipSize`, `PitBox`/`PitSize`,
  `Room<i>`/`RoomSize<i>`, carried by OnFrame as world CFrames, and their readers), I without its held commit (below),
  K's numerics regen, L's turned-frame test of ClubRigHaze's pitFootprint (in club_frame; H's box back to J's
  construction terms {x0, -y1, x1, -y0}), g4's pitframe test (the heads' beam floor and scan targets on a turned frame).
  Proven at c1b2b9256 by implementer M: numerics --check PASS, 236 suites, mock_snapshot Building digest only (55955 /
  263495248, the 12 box-attribute lines) plus GroundHall new, GOLDEN SAME, ECLIPSE PROOFS SAME, gate ALL PASS. Folder
  check from the merge base empty; no new symlink. It changes the Building's output, so it lands only at turn 3; b5 has
  it for step 3.
- **I's part** (on the close branch): `Kit.ARRIVAL = { Site, Gust }`, `Kit.Arrival` defaults to `Kit.ARRIVAL.Site`;
  `Kit.GroundHall` (the G frame below); `require(DalbitBuild.Build.GroundHall).build(workspace.Dalbit)` builds Model
  "GroundHall" with CoreG, rows `Snapshot.rows(model, true, Kit.GroundHall)`; the spawn by Kit.Arrival; `FloorLanding`
  (a landing frame and level per floor; its readers SkyStaff, LifePlaces, the lifts); `Kit.Lifts.Closed` with the
  jeongja gate (a player's order refuses at once on a closed floor). The step 3 look and turn 3 set
  `Kit.Arrival = Kit.ARRIVAL.Gust` and Kit.Building on the move frame, and `Kit.Lifts.Closed = { Kit.Lifts.GARDEN }`
  while brief 67 isn't in (on I's branch `Kit.Lifts.GARDEN` is "181", so one key closes both stops).
- **Held:** `gust-sky-g`'s tip **0cdc4e917** "the house lifts lose 181 and the service lift its GARDEN stop" lands only
  with brief 67's turn (skygate-sky owns Build5o). At that tip seat_facing, build_mock and skyceiling go red
  (SkyGarden.luau:408 indexes Floors[GARDEN].en): fix them in the commit before it lands.
- **Open (not blocking turn 3):** Kit.Npc's lobby crowd zones and FloorLevels treat G as a site floor (FloorLevels
  should come from FloorLanding); Kit.Frames and LiftBodies' landings are read at load; a refused lift CHECK on a closed
  floor tells the player nothing; Workspace.README (~:2356, 2685, 4149) and docs/detail-notes/6e.md still call ClubMin/Max
  a world box; release-check.md:109 and :336 are stale; club/tests/fixtures/eclipseheads.luau:11 names VipLo.
- **Turn 3 (gust-sky's part):** land `gust-sky-1b-close` (rebased) with the Build rebuild; the expected diff is H's 12
  attribute lines and the new GroundHall root, plus every other studio/build and studio/context commit since the
  Building's last live build.
- **Agreements:** b6 builds its ground core shell 0.02 outside the house's 2-thick walls, open at the core door (head at
  street z 10.2), roof 86..88, no floor in the reveal (the house LobbyFloor runs to local x -20.02 with a brass line);
  gust-lobby's finished floor is street z 0.2 everywhere, so y0 -1999.8 holds; skygate-sky accepts `Kit.Lifts.Closed`
  and owns Build5o at its 5b; the old garden's updraft edges, hum points, area box, jeongja route and floor 181 stay on
  the site mapping. The director's calls: the G hall without a moon; Closed and the jeongja gate on it; the 30-degree
  rider turn at G as planned; the BuildingFrame symlink stays (it matches Kit and Plan; a new symlink gets rojo.md's
  probe-file remedy via the Source-size check), so the forwarder item is off the 1b list. b7: the rain doesn't decide
  its doorway side screens (carriers skip doorway bays).
- **Notes:** E's `studio/npc/FrameLazy.luau` caches a lazy BuildingFrame require at module level (as WalkFail did):
  a debt against the architecture patterns, to fold into the deps pattern later. H found MixPresence.zoneAt first tests
  a world Building box (Mix.server ~309); check after merging H with F's MixPresence change.

### The G elevator hall in GUST's ground hall (a Fable design pass, 2026-11-12; agreed with b6 and gust-lobby)

- **Its frame** (a `BuildingFrame.Frame`): plate (68, 134) on GUST's axis, site (1460.116, 231.491); yaw -60.928
  (BuildingFrame's convention); y0 -1999.8 (the finished floor at street z 0.2, matching gust-lobby's landing tiles:
  to be confirmed by gust-lobby). The core door is on plate y = 116 facing plate -y, which this yaw turns to face b6's
  lobby mouth (plan angle 209.072). GUST.Lobby's local x = plate y - 134, local z = plate x - 68. The G frame is
  30.000 degrees off the Building's, so riders turn on every G ride (as planned).
- **The box:** plate x 44..92, y 116..152 (GUST.Lobby local x -18..18, z -24..24), walls included; site corners
  (1432.722, 243.721), (1456.046, 201.768), (1487.510, 219.261), (1464.186, 261.214). The house builds its own four
  outer concrete walls, 2 thick (`Plan.CORE_WALL`), on b6's pave at street z 0; 14 clear inside to a 0.5 ceiling slab
  (top street z 14.7); wall tops at street z 16.2 (gust-sky's call). Core door: local (-18, 0), plan (1444.384,
  222.745), 12 wide, 10 high above the finished floor (head at street z 10.2). No moon (the director's call: the
  existing hall). No service lift, no fire stair.
- **Core.floor for G** (accepted by the director): the rect {44, 116, 92, 152} instead of `Plan.CORE`; no service or
  fire doors; the north core wall serves as the lobby's end wall.
- **b6's shell:** 0.02 outside the house walls, 2 thick, up to the 88 slab with a roof at 86..88, open at the core
  door; it lays no floor in the 2.02-deep reveal: the house's LobbyFloor runs to local x -20.02 with a brass line.
- **gust-lobby:** landing x -30..-18, z -6..6 (clear floor from x -20.02); a 12-wide landing walk x -42..-30, z -52..36;
  the concierge desk x -52..-48 facing the door, the wordmark on its back wall at x -60.
- **The spawn:** plate (68, 138), local (4, 0), world (1463.612, -1999.8, -233.435), facing the door (world yaw
  119.072).
- **The lifts' G landing:** a landing frame per floor (150 and 151 on Kit.Building, G on the G hall's frame); the door
  slide axis is plate +y through each floor's frame (world (0.874010, 0, -0.485908) at G).
- **Floor 181 and the service lift's GARDEN stop** retire on gust-sky's branch and land with brief 67's turn (or step
  4's, if later): the director's call.

### Step 1b: building conversions left after step 1 (closed 2026-11-12: main 3cc8fa045 and `gust-sky-1b-close` 6c2212b63; kept as the record)

From a read-only survey of main at 42cbc9263. Kinds: forward (runtime plate-to-world), load-time (a Kit value computed
at load), box (a world axis-aligned box or rect, which a yaw breaks), other. The Build's box stamps (`Room<k>`,
`VipLo`/`VipHi`, `PitMin`/`PitMax`) are re-encoded as a centre CFrame (carried) and a size (placeless).

#### gust-sky: studio/build, music rooms, gates
- `build/Kit.luau` - `:10152-10154` Lifts.Floors teleports (B for 150/151 only; G/181 stay site); `:12371-12386` M.Crowd lift-hall and bar-queue world AABBs; `:12310-12313` Eclipse crowd zone = clubBox; `:1448-1452` clubBox, `:1458-1462` umbraBox, `:1466-1469` worldRect; `:12465` WalkFail.World - load-time
- `build/Build/init.luau` - `:796-806`+`:829` Room<k> rects (re-encode as centre CFrame + size); `:3532-3555`+`:3737-3738` VipLo/VipHi; `:3741-3770` PitMin/PitMax; `:812-813` FloorLow/FloorHigh, `:3770` LaserMinY heights; `:693` MusicRooms.At; `:2252-2253` TabletAt; `:4430-4447` seatlessPlace (Kit.Y0 inverse) - box (stamps) / other
- `build/Build/MusicRooms.client.luau` - `:40, 71-72, 114` point-in-world-rect against Room<k>, heights, door At - box
- `build/Build/DoorSwing.server.luau` - `:33-34` Hinge point, HingeAxis dir - other (stamped reader)
- `build/Build/Ambient.client.luau` - `:135` SizzleAt, `:368/380/418` Motion.Pivot world CFrames - other (stamped reader)
- `build/Build/ClubRig.client.luau` - carries PitMin/PitMax/LaserMinY to club rig - other (reader)
- Build constructors (Walls, Furniture, Fitout, Service, Hall, Club stamps `Motion.Pivot`, `Walls:210-211` Hinge) - stamp world points/CFrames via Kit.world: build-time, kept in Kit.world's frame; stamped attribute values (A.1 #1-9) follow the frame - other

#### gust-sky: npc
- `npc/LifeGeo.luau` - `:39-46` box()/within() world AABB; `:64-71` floorPoint/floorAt - box, forward
- `npc/LifePlaces.luau` - `:102` djAt, `:275`, `:294` face points, `:336` teleport fallback, `:346` coreMin/coreMax - forward, box
- `npc/LifeHost.luau` - `:46` within(root.Position, coreMin, coreMax) - box
- `npc/LifeCelebParty.luau` - `:191` look dir via EAST/NORTH; `:192, 241, 745` MoveTo(Kit.world); `:363, 497` face points - forward
- `npc/HostDesk.luau` - `:236` WorldPosition; `:290` heights; `:598-600` outOf dir - forward
- `npc/HostTrail.luau` - `:269` floor band height Kit.world(...).Y - forward
- `npc/NpcSense.luau` - `:231` z.box(), `:251-255` M.Crowd AABBs as avoid zones - box
- `npc/VipBooths.server.luau` - `:47-48` Kit.clubBox() - box
- `npc/client/VipBooth.luau` - `:74-80` inBox world X/Z AABB - box
- `npc/ClubSpots.luau` - `:67-71, 106` injected `world` mapping (callers pass Kit.world) - forward

#### gust-sky: lifts (house banks 150/151 and service lift only)
- `lifts/LiftBuild.luau` - `:432` slide axis dir, `:436` mid (+14 Kit part-helper calls) - forward
- `lifts/LiftParts.luau` - `:155` rise dir, `:611` doorway, `:682` panel point (+6 helper calls) - forward
- `lifts/LiftBanks.luau` - `:319` axis, `:328`, `:346` door positions - forward
- `lifts/Lifts.luau` - `:425, 789` CFrame.lookAt(Kit.world...) - forward
- `lifts/ServiceLift.luau` - `:187` lookAt(Kit.world...) - forward
- `lifts/ServiceBuild.luau` - `:320` PointToObjectSpace(Kit.world), 14 helper calls - forward
- `lifts/LiftBodies.luau` - forward side if any beyond planXY/planZ: none. Each lifts file needs a frame per bank (house B vs tower S).

#### gust-sky: sky
- `sky/Sky.server.luau` - `:280-281` LowerTop/MainEye heights (B); `:268` SkyStorm.world - forward
- `sky/SkyCarriers.luau` - `:53-56` origin/worldDir, `:118, 127-150, 262, 289` glass drops/streak/portal carriers, `:211` bottomY, `:213` plate-clearing rect (p.X,-p.Z vs PLATE) - forward, box
- `sky/SkyStaff.luau` - `:94` into dir (house floors), `:170-179` spots from teleports (B part) - forward

#### gust-sky: sound
- `sound/WeatherSound.server.luau` - `:69-80, 97-98` area Min/Max world boxes; `:110-111` portal hum points (B part) - box, forward
- `sound/client/RoomAt.luau` - `:14` Rect over world X/Z (Room<k>) - box

#### gust-sky: player/updraft (forward side; inverses in step 1)
- `player/Updraft.server.luau` - `:151` Kit.world(toPlan), `:152` dir (portal edges B) - forward
- `player/client/Updraft.client.luau` - `:90-101` world/worldVec, `:132, 179, 193` - forward

#### gust-sky: food, bars, work, mix, profile
- `DalbitFood/Setting.luau` - `:677-679` pivot, `:1742` plan-east dir - forward
- `DalbitFood/SeatServe.luau` - `:126, 255` Kit.world, `:249, 290` look dir - forward
- `DalbitFood/FoodTablets.luau` - `:93, 110, 150` TabletAt; long axis assumed world X or Z - other (world-axis assumption)
- `DalbitFood/Tables.luau` - `:584, 605` SizzleAt stamped point - other (reader)
- `DalbitFood/TableItems.luau` - `:201` nearestFloor(Y0), `:219` CFrame.new(K.world) * K.yaw - forward
- `DalbitFood/FoodModelKit.luau` - `:113` (+7 helper calls) - forward
- `DalbitFood/FoodMeat.luau` - `:152`; `FoodDishes.luau` `:123, 216, 259`; `FoodPot.luau` `:88-89, 126`; `FoodSides.luau` `:60-61`; `FoodDrinks.luau` 2 helper calls; `FoodDevices.luau` 6 helper calls (`:133`) - forward
- `DalbitFood/SettingModels.luau` - `:57, 109` WorldPivot - forward
- `DalbitBars/Bars.server.luau` - `:177-182, 187, 199, 252, 269` building sites (`:409-419` Sky Garden route stays site) - forward
- `DalbitBars/BarModels.luau` - `:44, 65, 67` (+6 helper calls) - forward
- `DalbitWork/FrontJobs.luau` - `:180, 185` stands - forward
- `DalbitWork/FrontCoats.luau` - `:134, 152, 197, 200`; `WorkClocks.luau` `:62-63, 101` (dir); `WorkProps.luau` `:103, 131, 136`; `JobStations.luau` `:54` - forward
- `DalbitMix/MixPresence.luau` - `:29-41` world AABB of the plate - box
- `DalbitMix/MixLineProbe.luau` - `:98-111` reads Room<k> rects, FloorLow/High - box
- `DalbitMix/MixVenue.luau` - `:216, 417` booth spot/prompt (B booths only) - forward
- `DalbitProfile/ProfileAreas.luau` - `:33-58` boxes from Kit.world/clubBox/umbraBox, world AABB test (Eclipse/Umbra/Terrace/HwaMain/HwaLower B) - box
- `DalbitProfile/Profile.server.luau` - `:131-140` clubBox/umbraBox, world = Kit.world - forward, box

#### g4: club (studio/club)
- `club/ClubLifeGeo.luau` - `:140` clubBox, `:142` vestibule AABB, `:149-151` ClubSpots, `:158-159` pitCenter + pitRadii vs world X/Z, `:103-118` worldDir/djSpot/routeFeet - forward, box
- `club/ClubMoments.luau` - `:34` CLUB_MIN/MAX - box
- `club/ClubLifeExtras.luau` - `:49-50, 285` world(p) - forward
- `club/ClubLifeSetup.luau` - `:100-101` publishes ClubMin/ClubMax world AABB - box
- `club/client/EclipseManifest.luau` (H) - `:112-133, 240, 266` forward + yaw, kit.Y0 read - forward
- `club/client/RoomHaze.luau` (H) - `:188-198` worldRect pit/club/vestibule - box
- `club/client/LaserScan.luau` (H) - `:71` inverse, venue-generic (rootZ) - other
- `club/client/LaserFan.luau` - `:179, 186, 195` forward/dir/inverse with rootZ - other
- `club/client/EngineLaserPass.luau` - `:93-94` inverse with rootZ - other
- `club/client/RigClub.luau` - `:172` rootZ = Kit.Y0 - other
- `club/client/RigCache.luau` - `:300` VipLo, `:154` laserMinY (`:216-218` inverse is step 1) - box
- `club/client/ClubRigFixtures.luau` - `:148-149` VipLo/VipHi, `:212` pitMin (`:211` inverse is step 1) - box
- `club/client/ClubRigConfig.luau` - `:183, 208-209` stamped laserMinY/pitMin/pitMax - other (reader)
- `club/client/ClubBlasts.luau` - `:406` nozzles, `:418-419` box centre + size swizzle - forward
- `club/client/ShakeMath.luau` - `:41` pit ellipse on world X/Z - box
- `club/client/StickColor.client.luau` - `:132, 217`; `ClubRigHaze.luau` `:180`; `VenueHere.luau` `:46-47`; `ClubZone.luau` `:15-16` - ClubMin/ClubMax world AABB - box (generic ones need the frame per venue)
- Numerics: H files (EclipseManifest, RoomHaze, LaserScan) need generate + --check; keep Kit.Y0 value and name.

#### Found while migrating step 1 (implementers B, C, D)
- `sky/SkyCarriers.luau` - the streak check now reads the frame but the carriers are still forward on Kit.world: at a
  turned frame its assert errors Sky at server start - forward (first in 1b)
- `player/Updraft.server.luau`, `player/client/Updraft.client.luau` - the carry and both set-downs - forward
- `lifts/LiftBodies.luau` - `spots`; `rescue`'s car level and `nearest` compare across the two mappings - forward
- `npc/LifeCelebParty.luau` - follow and sidestep `MoveTo` - forward
- `npc/LifeGeo.luau`, `npc/HouseRules.luau` - `floorAt` compares plate z with G's site z - other
- `club/ClubLifeSetup.luau`, `club/VenueStageSetup.luau` - the stadium passes `Kit.Npc.WalkFail`, whose `Frame` is now
  the building frame; the stadium needs a site frame - other
- `DalbitFood/SeatServe.luau:134`, `DalbitBars/Bars.server.luau:187` - heights as `hit.Position.Y - Kit.Y0`, compared with
  heights from the frame's y0 - other
- `DalbitFood/Setting.luau` pivotAt (~:677) and ring (~:1742) take `bearing()`; `TableItems.floorOf` - forward
- `club/client/ConePlaces.luau:55, 60` - `around`/`side` on world X/Z, beside RigCache's and ClubRigFixtures' plate
  angles - other
- `studio/Workspace.README.lua` - the Updraft and weather text still describes the old terms - other
- `club/ClubLifeGeo.luau` (planOf, djSpot, routeFeet, worldDir now on the frame) - clubMin/Max, the vestibule box,
  pitCenter/pitRadii, ClubSpots given Kit.world; and their users `ClubLifeSetup:100-104`, `ClubLifeExit:111`,
  `ClubLifeTrip:210`, `ClubLifeDancer:440` - box, forward
- `club/client/RigCache.luau` pit box, VipLo/VipHi, cfg.pitMin; `ClubMoments:34`; `ClubBlasts:406, 418`; InlayTiles
  ordering - box, forward

#### S files that must stay on the site mapping (Kit.world / own mapping)
Context/* (12 files, District, SkyGarden, Shophouse...), streets/StreetRoute+Streets.server, club/Venue* (VenueStageParts/Swaps/Setup, VenueFloor, VenueConfig), client VenueAt/StadiumRings/StadiumDjStands/StadiumMoments/StadiumBlastsPlan/SeoulManifest/BeamLimit, sky/SkyTeleports, sky/client/DryZone, lifts tower banks (LiftTowers, LiftTowerRows, LiftFields), MixVenues/MixVenueProbe, Bars.server:409-419, Kit ExtraTeleports and G/181 teleports.

## State before step 1 (2026-11-12: the plan accepted by the user)

- **Live:** nothing of gust-sky's. MOONLIGHT 397,491 parts.
- **The accepted design, in short:** the building turns with the storey (yaw -30.928 degrees: J's long axis is 30.928
  clockwise from plan east), plate point (68, 134), the lift lobby's middle, on GUST's axis at plan
  (1460.116, 231.491), Y0 12, so its section fills 2,000 to 2,092 (lower floor 2,012, main floor 2,032). Its fins go;
  J's faces are glazed in GUST's sky-section design. The house's six lifts are GUST's one way up; the existing
  elevator hall and the player spawn are built in GUST's ground hall (a 48 x 36 box, lobby's middle on the axis,
  square to the hall). GUST's two-door bank retires. A garden court at 2,001 and the opened ring come in a later
  phase. The megatall stays as a skyline tower with a plain infill.
- **The build has not been released.** The director asks the user when it starts; it follows brief 64 item 30's turn
  (b6) and the Sky Garden's brief (no owner yet).
- **Judge record:** five rounds on the draft (6, 8, 7, 6, 5 issues; blockers in rounds 1 and 2, fixed), then one
  round on the folded-in answers (3 visible, 2 minor, fixed). Round 5's fixes and the last round's fixes were not
  re-judged.

## Who has been told what

- **b6:** the corrected frame (above); that item 30.3's sky lobby and shell are built now and retire at the move's
  turn with GUST's lift rows; that J's glazing needs a new non-Glass transparent `Kit.SeoulTowers.Finish` entry (b6
  confirmed none exists); that the ground core shell stays, sized to the 48 x 36 hall. b6 agreed: a tower with no bank
  is a simple rule change; if the ring opens, the cut, portals and guard are b6's. b6's caution on a raised floor
  finish no longer applies (no fit-out floor).
- **gust-lobby:** the box its hall must hold (48 x 36, 14 high inside, lobby's middle on the axis, square to the
  hall, core door facing where b6's lobby mouth faces), a 12 x 12 landing and 12-wide routes to the street portal,
  the stadium passage and the Below heads; that the spawn is inside it; that the wordmark and concierge are its to
  place. Exact coordinates in the hall's frame are owed to it when the build is released.
- **b7:** nothing sent yet. It needs section 5's list (the 46 post bays, panes in three tiers, mullions, kerb, head,
  post shoes and caps, brace node plates, the court's ceiling) as its design brief for the near-view detail.
- **The director:** the plan, the nine questions and their answers; the proposed owners (section 8), not yet
  confirmed.

## Open points for the next gust-sky

1. Section 8's owners are confirmed; brief each owner with its row when its step comes (g4: ECLIPSE playback
   through the frame; b6: GUST's rows; gust-lobby: the hall box; b7: section 5's list).
2. Step 1 is ready for turn 1 (section "Step 1" above; released by the director after the reset); then step 1b, before
   step 3.
3. Fine physical design that wants a Fable subagent: the facade's bays seen from inside and outside (with b7), the
   elevator hall's seat in b6's ground core shell, the junction infill at the old megatall, the court's stair, the
   garden court and the ring's walk.
4. Checks the plan promises for the test-place look (step 3): J's glazing both ways through the building's own
   glass, streaming at the storey, the snapshot's rows on the turned frame, an NPC party end to end, the pathfinding
   gate, the stamped attributes (fans, doors, sizzle, sounds), ECLIPSE's show through the frame.
5. Things that wait for Rust rewrites (Python is frozen): the court's stair (`render_plan.py`), the street exit
   route if it comes from `district_plan.py` (to be checked), the old site's finer tidy-up.
6. Facts kept for the ring (b6's reads in MOONLIGHT): its slab is flat at J's floor level on the chamfer faces and
   about 94% of the main faces; planted beds up to 22.6 tall and the posts stand in the strip next to J; a player can
   walk from the slab onto the sloping eave band; the band's guard is continuous, 5 high.
7. README section 33's site figure for GUST is stale ((1512, 142) against the built (1460.116, 231.491)).
