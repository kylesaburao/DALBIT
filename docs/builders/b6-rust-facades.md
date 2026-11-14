# b6: the Rust tower facades (brief 64)

## Brief 62 item 7, build isolation (2026-11-14, the third b6)
- **(c) landed** (main b1ca5c8d2): skycar_pieces.json's `source` names `docs/detail-notes/68/bays/bays.js blob <oid>`;
  `oracle/skycar_bays.js <bays.js> <out>` computes it, and `game_skycar_table` hashes the page on disk (`sha1` dev-dep).
- **(b) landed** (main cb0feb202): checkset's `src/data.rs` maps each data or oracle file to the test programs that read
  it (the one home of those names), and a data-only range tests only them; `towers --check` comes from which_suites'
  `seoul_towers_check.sh`. `tools/rs/checkset/outside.txt` lists page sources outside tools/rs (bays.js); land.sh reads it
  with git diff (no build) and skips a proved tree only when none changed. Open: 8 seoul-facades data files (park, site,
  junction and hall pieces, heads, interface_rows, ceil.rle, spec.sha256) and the harness oracles still map to the
  whole crate.
- **(a) landed** (main 58c324c24, by the director): Towers write 26 self-contained
  pages from fixed group starts (`seoul-facades/src/page/groups.rs`), each with its own rows, Strings and Elements rows;
  cross-page refs are links by element id; the section module's join rebases page-local refs on schema columns
  (luaupage `rejoin.rs`, seoul-core `assemble/grouped.rs`; Site and Below unchanged). Proof: `towers --diff` against the
  old format 0 changed of 2,737 elements; the luau dereferenced dump of the joined section and SeoulTowers.read/merge
  identical to main's; 3 parts added to Gust detail.23.6.0 changed only SeoulPlanTowers4.luau. Adding a group start
  renumbers the pages after it; a group past the 700 KB cap is a blocking error naming it.
- **Worktrees:** scratchpad `b6/iso` only (removable; every b6 branch of this session is landed).

## Brief 61 items 235 and 237, and land.sh (2026-11-14, the third b6)
- **trackanalysis landed** (main c60469c92): `tools/rs/trackanalysis`, the Rust port of
  `docs/detail-notes/show-control/tools/track_analysis.py` at byte parity (TrackData byte-identical; Python and Rust
  identical on bands plus hall-bands). Per-output `hop` and `gap_span` in `src/config.rs` (mb2's regeneration sets 0.125 s and 0.6 s for both);
  the span's cap is one bar at the fastest crate tempo, derived from Kit. `--check` and `--gaps`. mb2 owns the
  regeneration: the flips, the header text, the register_songs.py:115 call swap, MixConfig's hop copy and the 45
  procedure.
- **Queued for the next b6** (ROADMAP, the director b51296b44): port register_songs.py to Rust (it imports
  track_analysis's `read`, `OUT_PATH` and `kit_values`), then delete both Python files and trackanalysis's
  `tests/drift.rs`.
- **land.sh landed** (main 5b8a9ba4f): the catch-up reruns the suites only when which_suites selects some for main's
  moved files (or the Rust check is due).

## Pause record (2026-11-13, form: pause, docs/PAUSE.md; the second b6 of the day)
- **Queued for the next b6** (done 2026-11-14, item 7 (c) above): the bays page's blob id in place of its commit sha.
- **Area:** unchanged (below), plus the landing tooling this session: `tools/land.sh`, `tools/rs/whichsuites`' Kit rule
  and the seoul-facades test speed. b6 is the reviewer of record for others' diffs to seoul-facades, seoul-core's rows
  and SeoulRows/SeoulRowsRead (b5 isn't running), with item 7's single read alongside the checks.
- **Landed this session:** land.sh runs step 3 outside the landing lock, catches up under it, redoes a moved baseline
  and lets a shared docs file through (bbea95807); which_suites narrows Kit deletions to the deleted keys' sections'
  readers plus every generic reader (d3770a233; F6e 217 suites to 80); land.sh skips check.sh for a tools/rs tree a pass
  stamped (git common dir `moonlight-proved/<tree>`), `land.sh --prove <sha> <log>` stamps an outside run, and a stamp
  needs a run that tested a crate (ca843fccb). Turn B's TabletPlace fix e2b0a8cbc (the tea table in its cushions'
  garden_fit element) went out with turn B.
- **First action on resume: the slow-test package** (the user: "Next session"; DECISIONS "Landing time", 3e0c063ff).
  The user's question, "why dont the tests run in batches?": each of seoul-facades' ~72 test files is its own program,
  cargo runs them one after another, and most first wait on all three towers built from scratch on one core in an
  unoptimized build. The plan, one package and one land.sh:
  1. one integration-test program (the files as modules of one tests/ crate), each tower and the ground built once
     behind a shared OnceLock, libtest running every test in parallel; files relying on process isolation (env, globals,
     temp paths) stay separate, checked first;
  2. an optimized test profile (opt-level 1 or 2, debug-assertions and overflow-checks kept on) from the measured table,
     which beats `cargo test --release`; not nextest (a process per test loses the shared build);
  3. Part A's per-file fixes, WIP 609be9aaf on `b6-tspeed-tests` (worktree k-bbq-roblox-b6-tspeed, test files only,
     never built): game_rooms' Kit and grids once (the big one), game_ground built() once, garden_fit GUST lowered once,
     game_junction's coplanar over the junction and what meets it (compare with the full-GUST run once, revert if it
     differs), run_pages and game_trim small (their cold/warm pair and full run are their claims); (1) absorbs the
     dedupes;
  4. fold `b6-check-proved-tests` ee5ef8da6 (land.sh's skip and miss tests): its check.sh stub must print a
     `test result: ok.` line, since ca843fccb stamps only a run that tested a crate;
  5. measure with `b6-tspeed/measure.sh` in session d528d0ff's scratchpad (it goes with the session: rewrite it if
     missing): before and after per binary and for the whole check.sh, opt-level 0/1/2 with cold, incremental and run
     times, CPU (user+sys) and wall with the load; run alone, never beside another check.sh.
- **Then:** the which_suites Kit line-map bug: `which_suites 79c10fd7a~1..79c10fd7a` (two numbers inside
  Kit.Atmosphere.Interiors.Entries.Stadium) prints "kit: Kit line 2026 is past Kit's last statement: every Kit reader
  kept" and picks 277 of 621; line 2026 is inside the Interiors block, so 3a's narrowing should apply (the Kit reader's
  line-to-statement map).
- **Next pass (Towers page, one turn):** brief 66 21.40, place_ranked's coplanar `shared` test reads cylinder ends as
  discs and balls as balls, so round parts never step on box-corner contacts (azalea 402's middle disc back to its
  design height, its cap to 0.371; its own turn diff listing every moved part); the TabletPlace pick assert
  (`tests/game_garden_fit.rs` the_tablet_places_table_and_seats_are_rows_of_its_element_where_they_stood:
  `assert_eq!(out.rows[&id][place.table].part, w.made.rows[&id][0].part)`); land `b6-67-jsize` 51908bf0a
  (J_BLOCK_SIZE); `studio/context/seoul_plan_diff.py` crashes on the 17-cell Models rows ("a Models row must be 10
  numbers, got 17"); run/checks.rs merges seats per element (`entry().or_default().extend`) instead of a map extend;
  hall/detail.rs's `FACADE` literal On could read HallInputs.switch.
- **Done elsewhere this session, reviewed by b6:** gust-hall's hall (splits 1-10, the run.rs/tower.rs union) and plant
  package (21.41 floor seats in garden_fit, the azalea joint place_joined) are live; sky-car's bays (game/skycar behind
  BAYS, seoul-core's Ring shape and the AttachTags/AttachAttrs/LightTags/LightAttrs keys) were landing with the car (sky-car-68-final) at this record; the
  SeoulRowsRead split (997 lines) is sky-car's, a pure move, when its next addition needs it.
- **Worktrees:** keep k-bbq-roblox-b6-tspeed (the slow-test WIP) and k-bbq-roblox-b6-proved (b6-check-proved-tests is
  a branch there); b6-jsize (next pass). Removable (landed or superseded): b6-wsuites, b6-landsh, b6-landsh2,
  b6-docs2 (after this record lands), b6-turnB, b6-setback, b6-docrefs, b6-parkplan, b6-hooks, b6-stop, b6-docs.

## Handover record (2026-11-13, form: replacement at 400k; the director)
- **Area:** unchanged (below): tools/rs/seoul-facades, studio/lifts' tower banks, Kit.SeoulTowers finishes, the
  fit-out registry. Reviews of other builders' shared-crate diffs come to b6 through the director; nothing shared lands
  without b6's OK.
- **Landed (2026-11-13):** set_back c4f3d9242 (slot walk past fixed faces, `SET_BACK_CLASH`; byte-identical, no turn);
  doc comments off turn A's deleted Luau 47051547d; this file.
- **Closed:** the ridge rolls, no change (turn 3's moved roll joined its edge's main outer line; WIP parked on
  `b6-66-rolls` 32c2f3b05, no worktree).
- **Turn B (brief 67 L4, the user released it):** b6's part is `b6-67-turnB` (worktree k-bbq-roblox-b6-turnB),
  signed off at ce2c6c7e7 and folded by skygate-sky into `skygate-sky-67-turnB-cand`:
  - `page::park_plan` (ParkPlan, keyed tables, `write`, `plan(on, fill)` read once in src/bin/towers.rs, `files`);
    `PARK_RUNTIME` is the one switch (skygate-sky's 30abef291 turns it on with its filler `park_plan_at`);
  - b5's Scripts row and TabletPlaces offset cells (b5's word), the build mock's typeof EnumItem, TeaCushion names;
  - `Hook::TabletPlace` (TeaTable, place/key from Kit.SkyGarden.Place/Key, title Kit.SkyGarden.Name.en, side from
    SkyGardenPlan) and `Hook::SkyGlow` (the 16 blocks and seams, named Seam and tagged, in one SkyCeiling Model with
    Kit.SkyArt's attributes, the SkyGlow Scripts row and nine spill carriers from ParkPlan.spill);
  - role `SkyGarden` in Kit.Lifts.TowerFloors (LegPark1/2 the same names), SKY GATE's SkyFloor row's optional role;
  - README's staff-chip sentence.
  - **In flight at handover:** one commit on top of ce2c6c7e7 so the TabletPlace's SeatList and the four TeaCushion
    Seats share one element (the Seoul fingerprint gate's "no cross-chunk reference" failed with 8 crosses:
    park-4-1-0's TabletPlace pointing at garden_fit-1004-1-0's Seats). See "Turn B fix" below for its sha.
  - Reviewed and OK on the candidate: skygate-sky's PackageValues slot (per-package reader, fingerprint in that
    tower's key), the kiosk gate b52ec3b8d (`FitoutInputs.park: Option<&ParkPlan>`), the switch flip 30abef291, the
    frame comment 7893c80b3.
  - Turn B's expected diff names the seams' visible change (recoloured by the glow, Neon at night; the accepted plan).
- **Reviews in progress (through the director, for dir1's builders):**
  - gust-hall's shared.patch (d95addba, branch gust-hall-plants d75d6b23a): parts 1-4, 6, 8-10 OK; part 5 OK with
    `mark_hall` (junction/table.rs:225) gated on HALL and one digest commit named; **part 7 blocks**: HALL must be read
    once in run.rs and carried (Stage2.hall into checks::outcomes, gated on GLAZING && hall; `built_for(switch)` at
    every caller; hall-off tests `built_for(Switch::Off)`). Then: re-review the changed hunks, `towers --check` HALL off
    0 of 16 differ with no restore script, HALL on 0 blocking. Rulings given: layers ranking/seats shape, `of_min` at
    Kit.Detail.COPLANAR_SET, the slot-scan bound `back > size - v.tol` (with the tol/2 and 2*tol tests), fsub rows
    written by the junction package from hall_pieces.json through the hall's loader.
  - gust-room's Junction keep-out growth (gust-room-xjunction 5438ba16b, 79dff28d4): OK with conditions (exact
    COPLANAR_SET overreach entries on the Building side; towers --check 0 differing; lands with or after Kit.Room;
    Kit.Room.KeepOut Static). Open: soffit slab 826's 1-stud overlap of the plate keep-out's bottom (visible or not).
- **Next pass:** land `b6-67-jsize` 51908bf0a (`study::gust::J_BLOCK_SIZE` for gust-sky's court guard test, which then
  imports it and `keep::JUNCTION_INSET` and reads Kit through tools/rs/kit); the queue under "Live state" below.
- **Worktrees:** b6-turnB (turn B), b6-jsize (next pass), b6-docs2 (this file); removable: b6-setback, b6-docrefs,
  b6-parkplan, b6-hooks, b6-stop.
- **Rules learned:** a builder's message to an idle peer resumes it with the sender as caller, so its hand-back comes
  to the sender (BUILDER.md: message an idle peer through the director); an extracted Kit copy of crate values wants a
  guard test reading the crate's constants, not its source text.

## Handover record (2026-11-12, form: replacement; the user, for context size)
- **Area:** the Rust Towers section (tools/rs/seoul-facades: GUST, NEEDLE and SKY GATE, their ground level, the
  tower-stadium joint, lift lobbies, facts), studio/lifts' tower banks, Kit.SeoulTowers finishes. Fit-out registry
  (game/fitout, pieces API) is b6's; the packages are their builders'.
- **Live in MOONLIGHT:** main a8927c925 (brief 64 item 30, with b5's Stadium and Below): Towers 73,704 parts, Stadium
  17,932, Below 23,757, place 398,551. Snapshot rows Towers 73751 / 210628252, Stadium 18050 / 131538883, Below
  24528 / 554281029. The tower Play passed 9 of 9. Section stamps still read plan version 4ba9a42047eb (the Rust pages
  don't bump Root.version; the turn record names a8927c925 live; open item for b4 and build.md).
- **On main, not live:** the Fitout skeleton f5f97bf3e; the facts fix 88ca3990d (the hall outline is a grade part);
  the 30.1 study page b6a96f5a4.
- **Turn 3 (the move, brief 66 answer 18 at 20b405705):** MOONLIGHT's floors into GUST first. In scope: b6's step 4,
  the full J facade, gust-sky's arrival (spawn, elevator hall, landing) in an otherwise empty ground hall. Out: the
  gust-lobby fit-out package (a later turn), the Sky Garden (brief 67, deferred). Step 4 stays off main until turn 3
  (the director); the test-place look (step 3) builds from b6-66-step4 plus gust-sky's building.
- **Step 4: done, unlanded** (implementer aa235075227518e8f, finished): branch `b6-66-step4` head b3e91d754 (on
  5392b587d; main has moved only by docs since), worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b6-turn.
  - GUST's lifts retired: both stops' lobbies, shell, pit, rows and walk; `stops::has_core_bank` is the one rule. The
    junction storey's volume (key "Junction"), the heads, Below's landings, LobbyOpenings and the street portal stay.
  - The house G hall's core shell: `game/ground/house_hall.rs` `HALL` (box x -18..18, z -24..24 in the study frame;
    door on -x z -6..6; landing x -30..-18), shell outer x -20.02..20.02, z -26.02..26.02, 0 to 88 with a roof at
    86..88, opening 0 to 10.2 (Kit FINISH_T + Plan.DOOR_H).
  - StopVolume roles (Storey, Shell, Landing); studio/lifts takes a tower with no rows (no bank, chip or problem);
    towers.shaft-floors passes a tower with no bank; README section 22 says GUST has no tower bank.
  - Checks: `towers --check --facts --diff origin/main` 0 of 16 files differ, 0 blocking, 2105 passed; check.sh
    PASS; 62 suites pass; code_quality ALL PASS.
  - Diff for turn 3: GUST `lobby.0.0.0` changed, `lobby.2.0.0` (SkyFloor) removed; 73,704 to 73,615 parts, 2,033 to
    2,032 elements. NEEDLE and SKY GATE are unchanged.
  - seoul-below's fixture copy of towers.json is stale (b5's).
- **Running helper (message by id; its report routes to the new b6):**
  - `ae81cdd8d121f9424` (Opus implementer), worktree /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b6-fitout, branch
    `b6-66-facade`: the J facade's skeleton behind one off switch: the Junction keep-out narrowed to the building's
    plate (plus the upper deck band) from Kit's BuildingFrame and Plan; the warm prism (Gust html 836, is_junction_glow)
    replaced through GameObject JunctionGlazing; an empty package game/junction/ with submodules for b7's classes;
    TowerClearGlass as a placeholder; a show-safety test (no row of the junction lip or chamfer lines changes).
- **Next steps:** (1) the facade skeleton's report; (2) land b6-66-facts' leftover only if still needed (the facts fix
  is already on main at 88ca3990d, so step 4 rebases over identical hunks); (3) b7's design note
  docs/detail-notes/66/facade-detail.md (draft d2dd0fdfe on b7-66-facade) through its judges and the user's
  acceptance, then the facade pieces into game/junction/; (4) the TowerClearGlass Kit entry through the director for
  the user's look (F8); (5) with gust-sky, the test-place look; (6) turn 3's land (b6-66-step4 + facade; folder check
  from the merge base; land.sh needs the director for regenerated pages) and the moonlight-writer turn.
- **Hand to gust-lobby when the facade design is accepted** (the director's offer; it knows the fit-out and detail
  code): two or three junction classes, for example the court ceiling (oak beams, hidden light) and the kerb and head,
  in game/junction/ submodules, for b6's review.
- **Deferred (the user: wind down outside the priority):**
  - skygate-sky's brief 67 asks (TabletPlace, glow model M with b5's Scripts row SkyGlow, the SkyGateParkPlan page
    writer to the agreed struct, SKY GATE's SKY GARDEN stop role): branch `b6-67-park` (worktree
    k-bbq-roblox-b6-facts) at 88ca3990d, no code; the agreed interface is under "Brief 66 step 4" below.
  - gust-lobby's piece-batch reviews (pieces/<piece>.rs; Layer::solid and Frame::dir approved; fit-out part floor
    Kit.Detail.COPLANAR_SET via one PartRow constructor; FitoutInputs fa4624f84 approved, lands with its package).
- **Agreements in force:** b7's facade interface (substitution, detail_rows with its layers, show lip untouched, the
  keep-out narrowed by b6); b7 moved the study's gate and gust SITE_* into pub `sites` modules on b7-64-detail
  (ee86132b5) and was asked to switch game/ground/legs.rs:62's SITE_PORTAL copy (stop if its value differs).
- **Worktrees:** b6-turn (step 4), b6-fitout (facade), b6-facts (brief 67, idle), b6-docs (this record),
  b6-lifts and b6-study (landed, removable), b6-d1a (D1a parked). The older b6-20, b6-144-crowd, b6-cache are the
  director's.

Started 2026-11-11 by k-bbq-roblox-5c (brief 64 items 17 and 18). Offline; no test place of its own (the director
arranges one for the look).

## The area

- **The Towers section's built parts, in Rust:** GUST, NEEDLE and SKY GATE, rebuilt whole from the study (brief 64
  item 20). The study's design is the floor: every piece in its per-tower export (scratchpad/facade-export/, from the
  Fable agent) has its game counterpart at its place and size. On top of that come the game's own detail (real trees,
  lit rooms, walkable decks, collision, streaming) and the ground level (lobbies, entrances, plaza, streets,
  drop-offs, Below, the train, the stadium envelope). The park, terraces and lintel painting are included; their
  runtime is a later brief. Today's tower parts are replaced, and only site position and turn come from the plan.
- **The spec:** `docs/detail-notes/64/facade-3d.html` (accepted, item 18) and brief 64 items 1 to 18. The game matches
  the study (`docs/ops/rules.md` "Building in the place"). The study wins everywhere (the user, 2026-11-11: "I am approving
  the artifact design, not an adaptation of the design onto existing constraints"): its massing, dimensions, counts and
  element sizes are built as drawn. Where today's forms, kit or place differ, they change to match the study. Where
  the study can't be built as drawn (a hard clearance such as the stadium envelope, a part cap, an engine limit), the
  plan lists it and the director asks the user. Nothing is adapted silently.
- **Moved from b5** (`docs/builders/b5-rust-seoul.md` "The Luau side of the switch"): the Folders and Models package
  and the deploy tooling (the deploy driver and the generated expected diff). The towers are the first Rust deploy.
- **Crates:** b6 owns the new `tools/rs/seoul-facades`. It builds on b5's crates (`geom`, `poly`, `planar`, `spatial`,
  `graph`, `checks`, `luaupage`, `kit`, `keepout`, `datum`, `seoul-core`, `seoul-towers`, `seoul-towerkit`) and b4's
  (`common`, `cache`). Message the owner first before changing either's crate.
- **`studio/lifts` (G5, brief 64 item 21):** no builder owns the lifts today (`docs/builders/README.md`), so b6 makes
  the change: several banks per tower and more stop keys, today's rows and behaviour unchanged, the lifts' own suites
  (as `which_suites` names them) at the landing; a pointer is in `docs/builders/b5.md`, the old lifts record.
- **TowerCeiling is Rust-only** (b5): no `TowerCeiling` key in `seoul_towerkit_values.FINISHES` and no Python
  generator emitting `K:SeoulTowers.TowerCeiling*`, since the Python resolver can't read Kit.SkyArt's material.
- **Not b6's:** the Python towers generators stay b2's until the Towers switch. Python Roof, Production, Stadium,
  Below and Site keep their owners.

## Moved from b5: the spec (copied from `docs/builders/b5-rust-seoul.md` at main 5613b881c, lines 27-37)

  - **Folders and Models** (the director; a user-reported bug: hovering towers outlines all of `Workspace.DalbitSeoul`, a Model, and lags): the Rust output builds `DalbitSeoul` and its sections as Folders and each element as its own Model, so hover and click outline one element. The package audits every reader that treats `DalbitSeoul` or a section as a Model (SeoulGraft, gates, Snapshot, `GetBoundingBox`, `PrimaryPart` callers) and changes it; every built part is locked, lights and planting included (brief 64 item 22). The audit: `docs/detail-notes/64/luau-folder-audit.md` (on `b6-64-plan`).
- **The deploy tooling on the Rust output** (the director, 2026-11-11; user-approved, the process analyst's items 1 and
  2, "Construction architecture" point 5), built once the Roof is under way and before the first Rust deploy:
  - the **Studio deploy driver**: one Luau module that runs, per section from a generated call plan, the fresh tree,
    the sibling build, `SeoulGraft.plan`, apply (or the `SeoulPatch` route), locks, counts, console and the stray
    check, yielding per chunk; it stops at the first blocking result keeping what is applied ("keep, resolve,
    resume"), returns one verdict (with the turn-log line) read by one short call, and resumes from that section;
  - the **generated expected diff**: one command printing the changed elements per section from the live stamps and
    the graph's manifest fingerprints, which the driver compares with `plan.paths` itself.

## Fixed calls (the director)

1. **The interim interface:** b6 replaces only the Towers section's pages, the built tower parts. The Python
   towers code stays the data source that the Python Roof, Production and Stadium read (forms, rig envelopes, shoes,
   housed ranges) until those sections switch. The plan lists every Towers page and every reader of one, and keeps
   each reader's inputs unchanged or lists the difference.
2. **Construction architecture** (`docs/ops/rules.md`): keep-outs come first:
   - the stadium's outer envelope, with the blocking check `towers.clear-stadium-envelope`;
   - the roof and its seats;
   - the rig envelopes at 79.058;
   - MOONLIGHT's junction and its covered roof (item 12);
   - the cores and the lifts.
   Elements are fingerprinted per tower, block, face and tier, built with the cache and checked locally. Only visible
   FAILs block, and there are no fix-up loops.
3. **Structure:** `DalbitSeoul` and its sections are Folders, and each element is its own Model. Every part is locked,
   lights and planting included (docs/DIRECTOR.md; the user: the editable exception "was arbitrary").
4. **Materials:** palette 01, Moonlit Seoul (brief 64 item 19): the study's proposed set at 01, signature metals
   included. The plan maps every study material to a Kit entry. A tower-only entry at the 01 value replaces any entry
   shared with another building, and the plan lists each new or changed entry.
5. **Carry towerfix2:** carry the Python changes it lands (brief 60's director's calls, its section "NEEDLE through the
   stadium roof", and the lock flags). b2 sends the shas when it lands.
6. **Part count:** the plan gives the parts per tower against today's Towers section (MOONLIGHT is at 404,612 parts).
   The director brings the count to the user before the build.

## Order

1. Read: `docs/HANDOFF.md`, `docs/BUILDER.md`, `docs/ops/rules.md` ("Tooling is Rust", "Construction architecture",
   "Building in the place", "Code quality"), briefs 60 and 64, the spec file, `tools/rs/README.md`,
   `docs/detail-notes/62/rust-roof.md` (its package table is the model for yours) and `seoul-towers` on b5's branch
   `b5r-62-seoul` (landing soon).
2. Write the plan `docs/detail-notes/64/rust-facades.md`. It covers:
   - packages with signatures, dependencies and tests, as in rust-roof.md;
   - the page interface (call 1);
   - the material map (call 4);
   - the part counts (call 6);
   - the study-to-form differences.
   Send it to the director, and dispatch no implementer before the director's review.
3. Packages in parallel from a landed skeleton (`docs/BUILDER.md`).
4. A Play look in a test place built from the Rust pages, which the director arranges. Then the expected diff, the
   hold and one MOONLIGHT turn by a `moonlight-writer`.

## Live state (2026-11-12, after the MOONLIGHT turn)

**Live:** the Rust towers are in MOONLIGHT from main 95931259d (the squash of `b6-64-turn` 2fc309944) plus the lift-bank
key fix 173c6c0d9. Place 397,491 parts (was 411,044); Towers 73,214 (NEEDLE 18,941, GUST 32,499, SKY GATE 21,774) in
2,033 elements. Gates: trial diff by ElementId equal to the generated expected diff, locks 73,214 of 73,214, part cap,
console 0 errors, stray, Snapshot rows (the other five sections byte-identical), lift banks 9 banks 0 problems. The
backup is deleted. The show numerics (b3-64-numerics 84d3dfd02) went with it; SeoulShowPlan's Root.version equals
SeoulPlan's (4ba9a42047eb).

**The spec and answers:** the revised study (main eeda0bd9d `docs/detail-notes/64/facade-3d.html`) and brief 64 items
21 to 29; the plan `docs/detail-notes/64/rust-facades.md` (items 23 to 28 govern its text).

**Decisions on record** (beyond the plan): collar glass, NEEDLE's fin glass and its first crown tier get no lit rooms;
room tones `TowerRoom1-13` x0.5 Neon; TowerWater its own entry, Reflectance 0.3; everything under `DalbitSeoul` locked;
lift walls on plan x; SKY GATE's leg banks LegA/LegB (Kit.Lifts.TowerBanks: Core CENTRAL LIFTS, LegA PILLAR 1 LIFTS,
LegB PILLAR 2 LIFTS, item 25); item 27: only item 21's landing pieces are copied verbatim (309 rows,
`data/interface_rows.json`, cut from towerfix2's pages at f88c36a12), the halls are built fresh; item 28: towers.coplanar
counts only pairs of different finish (`COUNT_TEXTURED_SAME_FINISH = false`, invisible, buried and back-to-back pairs
out), the study's own pairs fixed in the lowering; chamfer show lines sampled by length (CHAMFER_SAMPLE 24); the
plinth's pier bays are closed alcoves, no colonnade walk; GUST's junction warm prism hollow; no Model.LevelOfDetail.

**Branches:** `b6-64-turn` (full history), `b6-64-land` (the landed squash), the package branches `b6-64-*` (folded;
their worktrees `k-bbq-roblox-b6-*` can go at the close-out). `b6-64-d1a` 346ae3d7c is parked WIP (Folders and Models).

**Brief 66 step 4 (MOONLIGHT's floors into GUST, the user's priority, answer 18):**
- `b6-66-step4` (worktree k-bbq-roblox-b6-turn): GUST's lifts retired; the house G hall's core shell (const block in
  game/ground/house_hall.rs; box x -18..18, z -24..24 in GUST.Lobby's frame; shell outer x -20.02..20.02,
  z -26.02..26.02; door on -x, z -6..6, head 10.2; roof 86..88); StopVolume roles; no-bank towers in studio/lifts. Off
  main until turn 3 (the director).
- `b6-66-facade` (worktree k-bbq-roblox-b6-fitout): the J facade's skeleton behind an off switch. The Junction keep-out
  narrows to the building's plate from Kit's BuildingFrame; the warm prism is replaced by JunctionGlazing; an empty
  game/junction package awaits b7's design and the user's acceptance; TowerClearGlass is a placeholder for the user's look.
- The facts fix (the hall as a grade part) landed at 88ca3990d.
- **Deferred (the user: wind down outside the priority):**
  - skygate-sky's four brief 67 asks (TabletPlace hook, glow model M with the Scripts row SkyGlow, the
    SkyGateParkPlan page writer to skygate-sky's struct, SKY GATE's SKY GARDEN stop role): `b6-67-park` (worktree k-bbq-roblox-b6-facts) has no code yet.
    - Agreed with skygate-sky: module `page::park_plan` writes studio/context/SkyGateParkPlan.luau, page keys in order
      FRAME, GUARD, DECK, POOL, STONES, PAVILION, JEONGJA_ROUTE, EDGES, BOX, POST, PICKUP, HUM, SPILL. Values are
      park-local with z from the 1701 datum, plain numbers on the 3-decimal lattice, filled by
      `skygate_sky::park_plan(inputs) -> Result<ParkPlan>`.
    - Round-trip the page by re-rendering. The page joins `towers`' file list only behind the off switch (`PARK_RUNTIME`).
    - The glow model M is a container-level element. b5's Scripts row (`ElementWriter::script(model, SCRIPTS_SKY_GLOW)`,
      on b5r-67-scripts) sets its Kit.SkyArt attributes, so the crate writes none. It dims every GardenLights-kind light
      in SKY GATE's container.
    - The TabletPlace waits on b7's TeaTable and TeaCushion1-4.
  - gust-lobby's piece-batch reviews (its package lands in a later turn; FitoutInputs fa4624f84 approved).

**Item 30 live (2026-11-12):** main a8927c925 (the squash of b5r-64-tp2 as b6-64-turn30) is live in MOONLIGHT for
Towers, Below and Stadium (moonlight-writer, labels b6w30_<Section>).
- Diffs: expected equals trial (Towers 118 elements, Stadium 9, Below 3).
- Parts: Towers 73,704 (NEEDLE 19,123, GUST 32,625, SKY GATE 21,956), Stadium 17,932, Below 23,757; place 398,551.
- Gates: locks; 54 DoorLeafs Atomic, GetPivot = OpenPivot; lift banks 9 records, 0 problems; console 0.
- Snapshot rows: Towers 73751 / 210628252, Stadium 18050 / 131538883, Below 24528 / 554281029; Site, Roof and Production
  byte-identical.
- The plan version stayed 4ba9a42047eb, so the section stamps didn't move.
- studio/context/seoul_plan_diff.py can't read the Rust Stadium's 17-cell Models rows (for b5).
- The tower Play passed all 9 items in MOONLIGHT: street portals; lifts on the turned banks arriving facing out; SKY GATE's
  legs; stadium to tower through the doors on all three; the service lifts; passage C; the lobby stairs to B1; no errors.
  Several rides boarded by script. The place was left unsaved.

**Item 30's diagnosis (accepted by the director):** Evidence: MOONLIGHT reads,
docs/reviews/64-towers-review.md and an offline survey of the pages.
1. **Stadium to towers.**
   - The returns and terminations are built as the study draws them (study/site/bay.rs, pieces/stop.rs, needle/foot.rs),
     and nothing is cut at the keep-out.
   - The void is the junction bay: the study draws the seat mass in front of the bay glass only as context
     (facade-3d.html 1320-1327), so it was never built. The joint block (a Stadium part) ends at r 278.5 and the glass
     stands at r 295 to 297, which leaves a 17 to 18.5 deep void from grade to the roof.
   - No passage floor, jambs or door; the copied seat stones bear on nothing; GUST has an open 27-stud glass slot.
   - The drawing landed at b6a96f5a4 with the user's item 34 answers: the seat houses all six rig columns, and the doors sit
     at the Stadium records' centres. Item 34.5: NEEDLE's north tower door stays as drawn, and b5 moves Below's NEEDLE service
     shaft clear of it; b6 runs the same shaft check on GUST and SKY GATE in the build.
   - Fix (b6, branch `b6-64-item30-study`): draw the bay infill, passage, door and seat bearing into the study for the
     user's acceptance, then build them. The stadium's exit door leaves are b5's (brief 65).
2. **Ground gaps.**
   - Site paving and the district plate are cut to the Python footprints' bounding rectangles
     (DistrictPlan.luau:6063-6102), while the hall follows the chamfered outline.
   - NEEDLE's fin feet overhang the ground's east edge by 55.8.
   - Fix: b5's Rust Site regenerates from facts/towers.json (fin feet included). b6 builds the drum-side passage floors
     with 30.1, with no stopgap paving. The director's call on the east edge: extend the ground. The 12-wide walks
     round each tower are b5's Site work (the director).
3. **Rotated lobbies.**
   - 12 of 14 LiftLobby models are on plan axes (GUST 29.072, SKY GATE -209.037) because LiftTowerRows took only a
     plan-x wall.
   - Fix (b6): a turned-frame contract on the lift rows (`turn`, `pivot`; a row without them is today's bank) on branch
     `b6-64-item30-lifts`, and lobbies in the tower frame, sky-stop shells and ground cores to 88 on branch
     `b6-64-item30` (warm worktree k-bbq-roblox-b6-turn).
   - The two land together at the turn.
4. **Before the turn (the director, 2026-11-12):**
   - After the 9 FAILs are fixed and b5's GUST lift fact lands, one TestPlace2 build with my Towers pages, b5's Stadium
     and Below, b3's doors runtime and Kit.StadiumDoors. b5 runs the build.
   - A playtest the director clears captures each Below opening on all three towers (stair opening and shaft casing,
     from the passage at eye height and from above), saved under docs/*-captures/. The paths go to the director with
     one line each, and the MOONLIGHT turn waits for the user's look ("Show me first", item 34.5).
   - The tower door leaves join b3's door runtime: tag SeoulStadiumDoorLeaf, one Entrance per tower door, built
     parked. No departure.
5. **Fall risks from b5's Below check (the director):** the service-lift lobby doors (ServiceLiftDoor leaves and the Doors
   model at each LOBBY stop, seoul_towers_lobby_design.py:313's layout; 8-wide doorways with a 20.6 drop today); GUST's
   porch triangle where Below's shaft C crosses collar-0-7-0 (closed by the 30.1 enclosure); the tower lift shafts with no
   floor under the lobby stop (check against the lift runtime, a pit floor if seen or reached).
6. **Checks (review finding 6):** check rows for the joint floor, the ground round each tower, a route from each exit
   to its hall and a route from each street entrance into its hall (the portals were glazed shut: collar-0-3-0's glass
   uncut, fixed in 30.3), and rows for the service-lift doors and the shaft floors, with towers.walks, guards and interface-parity run.
7. **Fit-out builders (item 32)** (the Fitout skeleton has no gust-sky stub: GUST's sky storey is MOONLIGHT's move, brief 64
   item 35 and brief 66) **and b7 (item 31):** b6 lands one `Fitout` kind skeleton with a stub per package. b7's
   kinds glazing, garden_fit and trim are agreed. src/error.rs stays b6's.

**Then: the turn's one Play** (the user deferred it, 2026-11-12). It runs after the item 30 turn and includes 30.3's
checks (the director). A fresh `playtest` subagent (Sonnet) in MOONLIGHT, main path only:
1. Walk each tower's ground hall from its street entrance (GUST, NEEDLE, SKY GATE): the portal is open and the hall floor at 0 is continuous.
2. Ride each tower's lift from the Lobby to its SkyFloor and back (GUST 2,000, NEEDLE 3,010, SKY GATE the park at 1,701).
3. On SKY GATE, ride a leg bank to LegPark1 and to one LegTerrace, and step out through the doorway onto the park and the terrace, with no glass across it.
4. On GUST and SKY GATE (turned banks), each lift's doors open in its turned lobby wall, and a ride arrives facing out
   of the doors into the hall.
5. F9 shows no script errors during the runs.

**Next-pass list**
- The lobby halls' fit-out the study doesn't draw (reception, seating, sign, planters), built fresh (item 27).
- Run towers.walks, towers.guards and towers.interface-parity in `towers --check` (not run at the turn); the pilaster
  parity compares the page's joined pilaster and cap.
- Model.LevelOfDetail for detail elements (no Model.LevelOfDetail in the pinned definitions, so no cast).
- Item 29: five NEEDLE chamfer lines dark in fracture's broken_orbit, accepted per scene until then.
- The Rust Towers pages' header still names seoul_plan.py and "pages 1 to 12"; it should name the towers binary and 13.
- Folders and Models (D1a, `b6-64-d1a`): three tests, the README and its suites left; b4's deploy driver builds on it.
- Adopt b4's clash crate (broad phase for the checks) once it lands.
- set_back's one-pass fix: in flight, see "Post-move pass" at the top.
- towers.interface-parity stays unwired: the copied classes are already covered by a crate test (the band emits
  interface_rows.json's rows), and the law classes (pilasters, caps, neck glass) have no frozen oracle. To wire it,
  freeze the law classes' rows from towerfix2's pages (f88c36a12) with the extractor and check the band's law rows
  against them. towers.walks and guards cover the ground, passages and joint only; the park and terraces wait for an
  Area builder.
- Facts: gradeParts must cover the hall outline (NEEDLE's drum-side west edge is 0.5 short, 1977.57 against 1977.067; b5's
  Site takes the union meanwhile). Add a test that the hall lies inside the union of gradeParts on all towers, and send b5 the sha.
- Section stamps: the Rust page writers don't bump Root.version, so the plan-version stamp didn't move at item 30; the
  turn record holds a8927c925 as the live build (the director, for b4 and build.md).
- NEEDLE's lift call panel's front point sits inside the lobby geometry, so NPC pathfinding gives NoPath to it (the
  item 30 Play; a goal beside it works).
- Item 30's open ends: the joint head as a seoul-core constant (b5; TODO in keep/peers.rs, read from the Stadium page's
  JointBlock today); one frame, one source (the lobbies' lattice-snapped turn against the tower's exact yaw); shaft-floors
  samples every SHAFT_STEP, so a gap under 2 between samples passes.
- Review findings 7 and 8: the keep-outs are reserved only inside checks, and the generator reads its own
  SeoulPlanTowers output.
- Point seoul-facades' keep-out class names (stadium-drum-wall, stadium-rig-clearance, with rings split from envelopes
  and fixtures) and game/show.rs's show-run names at seoul_core::keepouts and seoul_core::consts::show_runs (b5, main
  9a48f71b9).
- b5's: the copied landing rows' component names for its Towers classifier (seoul-roof peers expects `{tower}` now), and
  the Rust rig portal (the committed fixture predates towerfix2's lowering).
