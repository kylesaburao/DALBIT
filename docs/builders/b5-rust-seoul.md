# b5: the Rust seoul rewrite and the other building generators

b5's durable state (docs/builders/README.md). Created 2026-11-11 by the director for brief 62 order items 3 and 5 (the
user: "Expedite on b4 rust tooling work. I want ALL future work to be based on the rust tooling"; "Start it now" for the
Rust seoul rewrite; "expedite and parallelize for thoroughness and clear improvements"). No test place. b5 updates this
file at each step end and before the director stops or compacts. The lifts, sky and streets record of an older b5 is
`b5.md`; the brief 46 lasers record is `b5-lasers.md`.

## Live state (2026-11-12, handover: the user replaced b5 for context size; the next b5 starts here)
- **2026-11-14 (b6, brief 62 item 7a, with the director's OK while b5 isn't running):** b6 changed two b5 crates for
  local row numbering. luaupage gains `rejoin.rs` (the page-local join: `Spec`, `Shift`, `rejoin`, `join_strings`,
  `anchor`, the fixed Luau join text) and the `Expr` variants `Rejoin`, `JoinStrings` and `Anchor`; it still reads the
  old `join` format. seoul-core gains `assemble/columns.rs` (each list's ref and string columns, from the schema) and
  `assemble/grouped.rs` (`Assembly::write_grouped`), `Numbering::with_links` and the grouped headers. Only Towers uses
  the grouped path; Site and Below write as before.
- **2026-11-13 (the next b5, brief 66 answer 25):** the post-move pass gave b5 one item, the kit general loop case:
  option A landed (main 2f7f0ad75; see "Open"), B and replay narrowing parked. b5's word on the MOONLIGHT turn 3 backups
  (SeoulGraft_turn3_Towers, Building_turn3): delete them at the next released MOONLIGHT turn (the gates passed and the
  user saved; main before the move, 063b463f4, holds both sources). Stage B and PR2 landed the same day; P14b is in flight (below).
- **Landed on main this session:** Production/Stadium wave 0 (9a48f71b9); Roof P15 skin + P16 deck (90e9ea1f5: crest
  seams at every inward step, 23 skin-head-joints WARNs worst 0.792 at course 0229 as the user's answer A, deck 46 lost
  boards and 27 run ends past 0.1, all at SKY GATE's step; Kit.SeoulTowerKit.CREST_SEAM); Site Stage A (1ab389dd6: the
  `seoul-site` crate); the Below heads fact (346eb3026, then GUST's 3ee2c277b: `seoul-below`, `facts/below_heads.json`
  schema 1 with doorW/doorMid); item 30 itself (a8927c925, landed by b6 as one squash of b5r-64-tp2: b6's Rust towers
  item 30 + b5's Stadium joint closure (36 DoorLeafs, 1-stud transom, clear P:Glass standing in for brief 65's black
  glass: CLOSURE_GLASS, one constant to swap), the Luau world-pivot fix, NEEDLE's (14.06 east) and GUST's (re-placed 35 W
  25.333 N by the seoul-below rule, Below's corridor fit-out ported) service lifts, b3's doors runtime (brief 65 B only;
  65 A stays b3's) and Kit.StadiumDoors). TestPlace2's build and Plays passed; the user accepted the openings.
- **Site Stage B, on main at 3c185eefd** (the director's land.sh --director of the squash 00f7c9e92; 53 suites,
  check.sh, gate ALL PASS; the unsquashed history is `b5r-64-site-s7-hist` f1ea9327b): S7 b6's
  footprints (facts schema 3) and the `apron.<T>` fill (hull less grade parts and hall, exact rects plus flat wedges, 565
  parts), S9 the 12-wide walks and `entrance_court.<T>` (NEEDLE's court 158.4 long, 29.8 wide), S10 the Site's own ground
  east to NEEDLE's fin (P:Charcoal Concrete where the district plate is Asphalt: `F:Road` isn't a Kit finish). The written
  SeoulPlanSite.luau: 7,338 parts, 0 blocking (220 pass), no holes, fixed point; diff UNEXPLAINED 0. Stage A's parity tests
  and held inputs read the Python page fixture (tests/fixtures/stage_a); the lawn's keep_out reads the view's solid_parts;
  seoul_patch_real's stand-in planter is anchored. Waits on: a TestPlace look (the director shows the user NEEDLE's court
  and the Concrete east ground) and its MOONLIGHT turn, when a place is free (the director schedules them).
- **Staged for the next MOONLIGHT turn (b5's owner OK, 2026-11-13):** sky-rain's swap stamp in b5's Seoul files,
  `sky-rain-stamp` 3129e903b (on SwapStamp cc3932d5c and skygate-sky's Build5o patch c6bc2deeb, applied after it; both
  touch seoul_build5o.luau's test stand-in): SeoulBuild.swap stamps the new root, SeoulGraft.apply and revert stamp
  SeoulGraft.swapRoot when a unit moved, SeoulFingerprint reads no SwapStamp.Attr. Lands only after dir1 reports the
  focused suite's pass; the director sends skygate-sky's branch sha. b5's non-blocking notes: SeoulFingerprint and
  SeoulGraft require DalbitBuild beside DalbitContext at load (BuildRoot would fall back to ServerStorage); an attribute
  named SwapStamp in built output would be invisible to the prints (none exists).
- **Moved to b6's turn-B branch (the director, 2026-11-13, option (a)):** b6 cherry-picks `b5r-67-scripts` 3dcbc6984
  after turn A is live, drops its SkyCeiling.luau hunk (turn A deletes the file) and carries the build mock's typeof
  ("EnumItem") fix; b5's word covers its seoul-core and SeoulRows* changes as they stand. Also on b6's `b6-67-hooks`
  with b5's word (dabcb5c23, rides turn B): TabletPlaces rows take six optional part-relative cells {ox, oy, oz, oyaw,
  opitch, oroll} (`TABLET_PLACE_COLUMNS_OFFSET`, `ElementWriter::tablet_place_at`, `SeoulRowsRead.localFrame`; a row
  without them unchanged), and SeoulRowsRead's and rows.md's SkyCeiling.build citations repointed. b6 sends the main sha.
- **Brief 67's `Scripts` row table (now b6's to land, above):** `b5r-67-scripts` 3dcbc6984 (worktree `../k-bbq-roblox-b5r-scripts`;
  report in this file's history: the API below). seoul-core `RowKey::Scripts` {model ref, key}, `ElementWriter::script`
  (keys only from `SCRIPT_KEYS`, tested against the Luau allowlist), committed pages unchanged; the one allowlist
  `SeoulNames.Scripts.SkyGlow = { scripts = { "SkyCeilingQueue", "SkyCeilingGlow" }, kit = "SkyArt" }`; SeoulRows clones
  only allowlisted DalbitContext scripts into the row's model (enabled, queue first) and sets the Kit table's values as
  attributes through `SeoulRowsRead.kitAttrs`, which SkyCeiling.build now uses too. Checks: fmt, clippy, seoul-core tests,
  code_quality ALL PASS, 52 of 54 suites. **Two fails, one cause:** gates/tests/skyceiling_test.py and
  context/tests/seat_facing_test.py, because the gates' build mock's typeof can't tell an Enum item, so kitAttrs rejects
  Kit.SkyArt's materials (real Roblox is fine). **The director's call: fix the mock's typeof** (studio/gates build mock,
  answering "EnumItem" for its Enum proxies), rerun those two suites, then the folder check and land.sh. b6 has the API
  and uses it for the SKY GATE park page (the glow treats model.Parent as the garden); its TestPlace run waits for the
  director's clearance.
- **Brief 66 turn 3 prep (b5 owns it; the user: "please just start preparing for the building swap"; nothing writes to
  MOONLIGHT until the director releases it):**
  - **Landing branch `turn3-66`**, worktree `../k-bbq-roblox-b5-turn3`, final tip e9f86fb6c (sent to the director):
    origin/main 063b463f4 + gust-sky-1b-close 6c2212b63, the switch 98084a39a (Kit.Building on the move's frame,
    Kit.Arrival Gust, Kit.Lifts.Closed { GARDEN }), gust-sky-step3 92140d29e, switchtests 31d2ae6e1 and 8aca3c3e5,
    b6-66-on cd562adbd (step 4, J facade, jrows, gust-lobby's lights, GLAZING On, Towers pages on the move's frame),
    gust-sky-liftexit ffde8ae96, b5's kit fix 5536e458d (b5r-66-kitloop: a table.freeze'd table takes no loop mark),
    gust-sky-final 13d5648fd then its docs commit 97f9c9dad, b6-66-on-fix 6f4c1b668 (GLAZING On tests). All merged clean.
  - **Verdicts at 93b45dd68** (the last code change): 296 of 296 suites; towers --check blocking 0, 2,768 passed;
    check.sh PASS; gate ALL PASS; numerics PASS; GOLDEN and PROOFS SAME; mock_snapshot against main Building (the
    move) and GroundHall (new) differ, the rest same. Folder check from the merge base empty, no project or symlink
    change. Logs: scratchpad b5-turn3f/ and b5-turn3g/.
  - **Writer's brief:** `docs/detail-notes/66/turn3-writer-brief.md`. Open in it: the director's release line, the
    final tip, the Towers chunk list (from SeoulGraft.plan at the turn), new building.sums and GroundHall reference
    rows written after the turn.
  - **MOONLIGHT (read-only, before the turn):** 1 SpawnLocation (LobbySpawn, (68, 19.9, -138)), Building 54,924, Towers
    73,704 (stamps on DalbitSeoul 4ba9a42047eb), Workspace about 398,551 of 750k, no stray roots.
  - **TestPlace2** (checkout 3b1cf3d08, moved by the director): Towers grafted from b6's J facade (look66f_Towers,
    89,135 parts), the Building turned (look66), GroundHall rebuilt at 02ae89abd (415 parts, one LobbySpawn). Backups
    in its ServerStorage: SeoulGraft_look66_Towers, SeoulGraft_look66f_Towers, Building_look66_old,
    Building_look66_identity, GroundHall_look66_old, SpawnLocation_stray_look66.
  - **Replays passed (TestPlace2, 3b1cf3d08):** gate 330 ok, 3 narrow, 1 leg, 0 FAIL, controls ok; street guests
    reach HallRelease with a player at G (the earlier misses were Streets' stream drop); lift lines and Greet 0; no
    Carry failure in 417 s. #51 and the booth accepted on the gate's evidence (the director). Post-move watch items in
    the writer's brief: Gather NoPath (about (175, 8) on 151), a dancer's NoPath on 150. Turn-3 notes:
    `docs/detail-notes/66/b5-step3-look-plan.md` section 6.
  - **Test-only branch `b5r-66-look`** (worktree `../k-bbq-roblox-b5r-doors`, c9173f20d) is superseded by turn3-66;
    never landed.
- **PR2 on main at 6905acfc5** (the lowered rig portal; seoul-towers' stone_spec oracle on the lowered portal).
- **PR1 and PR3, integrated, not landed** (the director: land after turn B; crate-scoped checks only until then):
  `b5r-62-pr13` c887094c2 (worktree `../k-bbq-roblox-b5r-pr1`; PR1 `b5r-62-pr1` 1900f3dcb, PR3 `b5r-62-pr3` 7e6864a15).
  PR1: all 8 compounds equal the page (Compounds rows with risers, 4,952 Compound%02d parts, Gates, house ids by a
  per-compound prefix sum); the riser asserts clear of cabinets and base plates, its well reaching 0.13 to 0.33 into one
  or two fence-post feet as the Python builds it (pinned; rust-production-stadium.md section 4 row corrected). PR3: Rings
  (Segments [50, 41, 36, 55, 60]), CrossMembers 36, Pa (60 PaSteel, PaRamSpan/PaRamRing), Hangers and Saddles 15 + 15 all
  equal the page on the Rust spine curves; pinned: seoul-roof's spines.json fixture predates 7b028a97f (NEEDLE's fin
  cut), moving ring_hanger.010 and hanger_saddle.013 on its shipped curves. geom::pymath gains hypot_312 and dist_312
  (the pages were written by CPython 3.12 or later; 3.9's hypot misses a tie on one fence post). fmt, clippy and tests
  for seoul-production and geom pass. Register wiring notes in PR1's and PR3's reports: the floor node over-reads its
  compound's moving heads and lasers; register.rs comments still name the old riser and compound reads.
- **RF, done, not landed** (held with pr13 until turn B lands): `b5r-62-rf` ccfd15ed9 (code cec942ae3; worktree
  `../k-bbq-roblox-b5r-rf`). All 3 mouths' rows equal the Roof page by component, nothing pinned; each end face on its end
  plate's outer face or the Meet wedge's leg midpoint (max gap 6.39e-4, under FIT_TOL). New edges/ends.rs, edges/trim.rs,
  tests/mouth_page.rs; roof.mouth.<AB> emits (MouthPlan, MouthTrim), roof.arrival.<AB> (MouthPlan, LineBand, MouthTrim);
  keep-outs structure first, then mouth-trim and line-front (tests/edges_rules.rs asserts each exactly). fmt, clippy and the
  seoul-roof tests pass. For ST10: at the Meet end MouthPlan.axis[1] is the station, so the forks read end_details.
- **P14b** (Rust only: the Roof pages are still the frozen Python's): item 2, the dedupes (FIT_TOL in seoul-core's
  RoofDims, MEMBER_DEPTH and structure_keep_outs in names::keepout, spines' angles on edges::vecs), on main at 9a54d919d,
  outputs unchanged; item 1, the lattice's loose rib ends, on main at d7de6dfdc (with rust-roof.md
  decision 7): an end draws back for its end fill only when the fill is laid, closing the 12 fill-Out and 7 cross ends
  (one class; the box-planes theory refuted). The Rust lattice differs from the Python there (rib_cap 495 against 496,
  out_fills 311 against 309), accepted by the director 2026-11-13: the Roof pages' switch to Rust lists it in its expected
  diff. Out of P14b: `ElementWriter::new` removal, P9's crown prism shared with the edges. Then PR1, PR3, ST1, ST2, ST10,
  RF per rust-production-stadium.md, on the director's word. Open: MEMBER_DEPTH cites
  seoul_roof_deck_base.py:83 in names::keepout and :81 in tower_offset and deck, and tower_offset keeps its own copy.
- **Open:** S8a's Lowest pin compares Stage A (site_plan --check guards the Stage B page's Lowest byte for byte). The
  "337/181/121 paving in the halls" figures aren't in docs/reviews/64-towers-review.md (its hall row is "no Site part under
  a hall slab"); the build has 0 Site parts in any hall. b6 fixes NEEDLE's gradeParts to cover its hall (0.5 at x 1977).
- **Next pass:** RF's three follow-ups: seoul-core's keep-out table (reserved_by) and rust-roof.md section 5 name
  only roof.mouth.<AB> for mouth-trim and line-front, and roof.arrival.<AB> reserves both too; seoul-core's end_details doc
  still says None until the mouth node fills them; FRONT_DEPTH's datum (seoul_stadium_wall_forks.py:176) isn't among the
  mouth nodes' declared sources. switch geom::pymath's 3.9 hypot and dist callers to the 3.12 forms (parity at ties); refresh
  seoul-roof's spines.json fixture past 7b028a97f (seoul-production's hanger tests read it by path); narrow PR1's floor
  over-read and register.rs's stale comments. the 3 rib ends pinned at turns (`ribparts_lattice.rs` LOOSE_AT_TURNS; the director: kept, the joint rules
  stay at Python parity, a design question for a later pass): l1.f0.021 run 0 piece 23 low and l1.f1.013 run 1 piece 6
  high, where `joint::mitre::wedge` gives none (reach or run within JOINT_TOL); l1.f0.021 run 0 piece 30 high, whose 2.046
  wedge on a 0.806 piece the closers drop ("no wedge longer than either piece"). seoul-below's fixture copy of towers.json against b6's current facts (the director: not now, needs a
  MOONLIGHT turn): hall corners differ by about 0.003 to 0.01 studs and NEEDLE's grade-part points are new, which may move
  the service lifts' door inputs and Below's page; or Below reads the facts path, now that b6's fact is on main. The Sky
  Garden graft stamps DalbitContext.SkyGarden, not DalbitContext (the director: check with skygate-sky). the SKY GATE step's skin fold or seam and the deck crease zones; P5 (beam 002's 1.267 against BEAM_GAP)
  in the check that measures it; towerkit's face_query.json re-derived from pages; the rest of Below; Gallery B's corridor
  port difference (pinned in seoul-below's sweep test); seoul-below tests/paging.rs still reads `git show 5f404cdc9`; Luau
  never applies a Models row's levelOfDetail; seoul-core's assembler should assert a parent Models row comes earlier (b6);
  seoul-facades' private row-to-plandiff copy to `seoul_core::diff_parts` (b6).

## The area

The split with b6 (the user: "Towers to Rust first"): b5 owns the Roof, the generators (order item 5) and brief 65's
black glass and doors. b6 (`docs/builders/b6-rust-facades.md`) owns brief 64's Rust tower facades (crate
`seoul-facades`), the Folders and Models package and the deploy tooling.

- **The `seoul` crates** (`tools/rs/seoul-*` and the `seoul` binary): the plan, its sections (Roof, Production,
  Stadium, Below, Site; the Towers' built parts are b6's), the checks and the page writer, rewritten whole per brief 62
  order item 3 and `docs/ops/rules.md` "Construction architecture": keep-outs first, fingerprinted elements on the
  `graph` crate with the cache, local checks through `spatial`, the two tiers, the expected diff from the graph, no
  fix-up loops. Better algorithms are expected, not a port ("Tooling is Rust": parity is on outputs).
- **Also b5's:** `seoul-towers` (P3 `stone_spec`, P11 shoes and housed ranges), which b6 reads; brief 65's Stadium
  black glass and door leaves (intents 7 and 11).
- **After seoul, order item 5:** district_plan, skygarden_plan, skyceiling_plan, render_plan and the remaining
  `*_plan.py`, one at a time, each a Rust crate on the shared kernel and graph with item 3's acceptance.
- **Crates (agreed with b4, 2026-11-11):** b5 owns `geom`, `poly`, `planar`, `spatial`, `graph`, `checks`, `luaupage`,
  `kit`, `pyrandom`, `keepout`, `datum`, `plandiff`, `pysource` and the `seoul-*` crates except `seoul-facades`. b4
  keeps `common`, `cache`, `mjob`, `mstatus`, `whichsuites`, the gate and the suites. A change in the other's crate is
  messaged first (SendMessage "b4"); b6 messages b5 before changing b5's crates.
- **The Luau side of the switch** (the director, 2026-11-11): `SeoulRows.build`'s element filter and stamps,
  `SeoulGraft` pairing by element id, and the deploy reading the Elements table. Implementers write it; it merges at its
  MOONLIGHT turn (`docs/ops/rules.md` "When studio/build merges"), new files enter the code-quality gate at 0, and it
  runs in a test place before any MOONLIGHT use (ask the director for one then). The Folders and Models package and
  the deploy tooling (the Studio deploy driver, the generated expected diff) are b6's; their full spec text is this
  file at 5613b881c, lines 27 to 37. The reader audit (may be gone):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b5/luau-folder-audit.md`.
- **Not mine:** the Python seoul generators keep their owners until the switch (b2: towers, site, roof by area; b3:
  the roof's brief 60 second pass). Their fixes land in Python; b5 carries each intent into the Rust design (below).

## Start point

- The approved plan: `docs/builders/b4-rust.md`, "Plan: the construction crates and seoul" (with the director's answers
  and arch-fable's adopted proposals) and "Rust seoul hand-over".
- The Roof design and its package table (P1 to P19): `docs/detail-notes/62/rust-roof.md`.
- The tier source: `docs/detail-notes/62/check-review.md` and `check-review-corrections.md`, plus a whole-place part-cap
  check, blocking.
- Scratchpad paths in this file are session-local and may be gone in a later session; everything durable is in the
  repo. b4's crate conventions (the quality bar, the machine, git):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/crate-conventions.md`.
  The Roof interface port spec (the tower face query, `joints_at`, `rig_envelopes`, the seat constants, roof `inputs`):
  `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/roof-interfaces-spec.md`.

## Acceptance (brief 62 order item 3; no byte parity)

At one main sha, for every section: zero blocking FAILs; a per-element diff report against the Python output (added,
removed, moved over 0.1 stud), with "former ACCEPT regions" as one block, reviewed by the director; a Play look in a
test place built from the Rust pages (the director arranges it). The named Roof case: SKY GATE's skin hole and 0.608
joint at its 10-stud kit-outline step at the seat-line corner (plan (1530.8, -410); the joint at (1528.05, -418.09),
course 85), closed by construction and shown as its own case. The tool switches whole, in one commit, once its sections
are done; the Towers' built pages go first, from b6 (b6's fixed call 1).

## Python Seoul intents to carry over

Kept from b4's list (none with design intent since e25a6f24c) and added to as fixes land.
1. **towerfix2** (b2, `b2-sp-towerfix2` 49224d1ec; `seoul_towerkit_{values,sink,band,collar,bracket,cap,skin,prism,
   show}.py`): band, collar, bracket and cap parts carry FLAG_STRUCTURAL `s` (as fin, crown and roofstone); the skin's
   TRIM (lattice, slot screen frames, dark backs) is `ds`; lights and planting stay editable. `PIECE_FLAGS` lists every
   kit piece with the flags its kind requires (`required_flags(piece, finish)`), and the sink refuses any part missing
   them: in Rust a blocking per-element assertion at row emission. Chamfer lines are sampled by length: each span cut
   into ceil(length / CHAMFER_SAMPLE) equal strips, CHAMFER_SAMPLE = BAND_LIFT_RUN / EAVE_SEGS (24 studs); runs, ids,
   order and topology unchanged (127 runs); about +1,272 strip parts (exact counts from b2, intent 12).
2. **Roof ribfill** (b3, `b3-60-ribfill`): a deck board's lift is the met part's exact highest point inside the board's
   plumb footprint, over the board's underside along its normal (`seoul_roof_deck_lay.rise`), in one placement. The
   skin's inner face is a keep-out the deck rows stop at (the director's call). Corners and crossings on lines of
   constant s or w take the line's exact value (`_clip_sw`, `_at_s`) with no tolerance; a one-ulp mismatch splits a
   board into a 0.03-wide staircase.
3. **Roof accepted list** (b3, main 4e6daaddb, `studio/context/tests/roof_accepted.py`): the Roof FAILs the user
   accepted until the Rust roof ("Ship now, all warn", "Wait for Rust roof"), closed by construction: SKY GATE's skin
   hole and 0.608 joint (Acceptance); lattice 0.123 inside a spine; skin-in-skin 67/65; edges into plate 0.200;
   interpenetration 74 past brief 46; E 1.957 against 2.0 by GUST and SKY GATE; landing seats 0.0738.
4. **Roof module split** (b3): `seoul_roof_deck` into base/cover/board/run/lay/write/checks and `seoul_roof_checks`
   into names/solids/clearance/outlines/lines/peers; pure moves, identical output (a module map for the port).
5. **The bronze tie's end landings** (the director, brief 62 main e8985333d, cutting scope): the tie ends stay as the
   Python builds them, all six runs straight, no re-aims; NEEDLE's 0.48 tie-plate lip and beam 002's 1.267 against
   BEAM_GAP stay accepted entries. Re-aims go to the next pass.
6. **Pending:** b3's second-pass notes for E, the near-foot slot at GUST and SKY GATE (may be gone):
   `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/impl-E.md`.
7. **Brief 65, black glass** (b3's spec; Stadium): fixed black-glass panes in every cell of the wall forks' X-lattice
   band (z 67 to 110, about 45 bays; per bay a triangle at the ring beam and at the edge beam, 2 wedges each, and
   diamonds between, 4 wedges each; about 350 to 700 parts with thin bronze beads), fitted per cell from the fork
   geometry (the band twists with the lean) on the forks' inner faces. The forks stay climbable outside and on their
   inner face; climbing through the cells ends ("Accept, close it"). Louvre band (z 30 to 55): one dark pane per facet
   behind the blades (about 60 to 120 parts). A new Palette entry, stadium black glass (near-opaque black, the user's
   yes; transparency from a test-place trial; Eclipse glass 12,12,14 T0.5 is too clear). Nothing moves. Today's owners:
   `seoul_stadium_wall_forks*.py`, `seoul_stadium_wall_louvres.py`. Roof's open-band check (OPEN_BAND_MIN) needs a
   rule for the panes (`seoul_roof_fork_rules`). The doors take the same glass.
8. **The stadium envelope** (brief 60 "NEEDLE through the stadium roof"; b3's spec, may be gone:
   `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b3/needle-roof.md`):
   no tower element enters the stadium. The roof's outer skin, the drum wall and the rig clearance are keep-outs
   (`rust-roof.md` section 4) reserved by the Roof, Stadium and Production primaries before any tower element. The
   blocking check `towers.clear-stadium-envelope`: no tower row reaches more than COPLANAR_SET into (a) the drum's
   outer line (`seoul_towers_drum_line.outer_line`), from the street to the roof's top skin, or (b) the roof plan
   (`shell.inside`), from the underside to S + skin_up(); every tower row keeps RING_CLEAR from Rig.Rings (faceted)
   and FIXTURE_CLEAR from the rig envelopes and fixtures. On the Python build it catches NEEDLE fin.001 and fin.002,
   GUST fin.057 and 058, and SKY GATE fin.059. Exempt (the director): the roof seat's bearer and shoe and the
   terrace-band collar eaves, as named roof-seat classes. GUST's and SKY GATE's pilasters stop at the same envelope.
   b3 fixes it in Python inside towerfix2.
9. **Lowered rig columns** (the user, "Lower the rig columns", brief 60 at 191f3c64f): portal columns 001, 002, 004,
   005 and 006 and collecting beam 002 stop under the roof's underside less FIXTURE_CLEAR; the roof doesn't move in.
   b3 builds it in Python inside towerfix2; in Rust the rig is a keep-out below the envelope.
10. **The study is the spec** (the user, `docs/ops/rules.md` "Building in the place", 7cad0c703: "the game build MUST
    match" an accepted design artifact): the Rust Towers take their geometry, proportions, counts, materials and
    colours from `docs/detail-notes/64/facade-3d.html` (brief 64 items 11, 12 and 18), compared from the same named
    views. Anything that can't be built as drawn (part cap, clearance, engine) goes to the director; b5 doesn't
    approximate it in the crates b6 reads.
11. **Stadium door leaves** (b3, brief 65, the director's call): the Rust Stadium emits 28 leaves, 4 per entrance at
    the Arrival and Exits 01, 02, 05, 06, 09 and 10. Each is a child Model "DoorLeaf" of its entrance model, tagged
    "SeoulStadiumDoorLeaf", built in its parked (open) pose, with attributes Entrance (string), Side (-1 or 1), Track
    (1 outer, 2 inner), OpenPivot (the world CFrame, equal to the built pivot) and ClosedPivot (straight across the
    opening on the leaf's own track plane, with LEAF_LAP each side). Names come from
    `SeoulNames.StadiumDoors { Leaf, Tag, Attr = { Entrance, Side, Track, OpenPivot, ClosedPivot } }`. Today's source
    is `seoul_stadium_entrances.py`. The doors runtime (b3, `b3-65-doors` a55ddbc3e) requires (1) ModelStreamingMode
    Atomic on each DoorLeaf, (2) the built GetPivot() equal to OpenPivot, and (3) each doored entrance's gate point in
    `Stadium.entrances` within `Kit.StadiumDoors.Radius` of its leaves' ClosedPivot centre. (3) is a blocking Stadium
    check in Rust, since the crowd door hold fails silently otherwise.
12. **Oracles after towerfix2** (Python is frozen, `docs/ops/rules.md` db306349e; the Python Seoul suites go after
    towerfix2's turn): no oracle runs Python. Oracles are the committed pages at a named sha, the committed fixtures
    (`face_query.json`, `rig_envelopes.json`) and invariants; a package whose oracle needs towerfix2's pages names that
    sha in its brief.

## Design additions to the approved plan (adopted by the director, 2026-11-11)

From the analysts' reports (`fable-seoul-efficiency.md`, `fable-generators-efficiency.md`), on top of b4-rust.md's plan:
1. **Every check is a cached graph node** keyed by its check id and its element's and neighbours' output hashes
   (`seoul --check-id <id>`). A suite is one `seoul --check`; the suite rewrites are part of the switch commit.
2. **Fills test a candidate against the keep-out registry**, never the set checker. `geom::sat`'s prepared solids
   (box against box on its fixed 15 axes) live in the registry. Roof's rib mitres and pads are keep-out queries first
   (the Python spends 72% of the lattice build's first 21 s in `mitre.clear`).
3. **Checks split per element and check id**, each pair of neighbours filtered through one `contacts(a, b)` node. The
   run summary prints the ten slowest nodes and the critical path.
4. **Pages and outputs:** luaupage's pack writes the pages, `Root.version` comes from the element hashes, unchanged
   pages aren't rewritten. Node outputs are immutable and shared; a fill node exports the layout facts its checks read.
5. **`datum`** (context_plan's values, read through `kit` for Plan) is layer 0. Shared crates take these changes on
   b5's branches, tests kept green, b4 gets each sha. The graph cache is the shared one (`cache::shared_root`).
6. **No fin holes** (the user, brief 60/62 at 3c9977006: "the stadium roof intentionally stops before the concrete
   mass"): the roof closes over the bowl and the towers stop at the stadium's outer envelope (intent 8). There is no
   curb (`house.roof.fin_curb.*`), since it covered only fin-hole rims.
7. **Crest seams** (the user, "Every tower's steps"): seams only on the beak-bridge rays, at every inward step of every
   tower's outline; never at every inner chain vertex, never a bend threshold. If the course-85 split doesn't close
   0.608, the measured figure goes to the director. The P15 brief says so.
8. **Each tower keeps its own visual language** (the user, brief 62: "I still want each tower to maintain a distinct
   visual language"): anything a tower shows is a value of its own `Kit.SeoulTowers`/`SeoulTowerKit` entry; shared
   rules cover clearances, keep-outs and cuts only. Crest seams take each tower's own steps and joint finish, with a
   per-tower on/off switch (all three on).

## Item 5 order (the director, 2026-11-11, from the generators analyst)

1. `datum`, inside the seoul work; 2. district's street network and Site interface as nodes during seoul's Site
section, then the rest of district (keep-out placement for its six fix-up loops; `check_traffic` tests loop pairs only
where their paths come near); 3. one walk-clearance module (a clearance field plus a widest-path pass), then
npc_approaches and render_plan (`Plan.luau` stays byte-identical); 4. skygarden and skyceiling; 5. render_elevations,
if still used. The graph's expected diff covers "committed pages equal generator output". The numerics driver is b4's.

## Open

- kit, parked until a consumer needs a value it would free (the director, 2026-11-13): option B, the stored/changed
  split (`ArgUse` per argument: `table.insert`'s list changed, its value stored; a value assigned into a field or a
  Dynamic target stored, into a traced local still changed), and narrowing the replays. Option A is its base and is
  live (main 2f7f0ad75): a trace re-walks to a fixpoint, and a write or call through an unknown value reaches entries,
  table taints, overwritten values and loop taints (`tests/rewalk.rs`, the holes P1 to P5 among them). Its cost: 281
  Kit paths in UI blocks (MoonPanel, Sound, Food, Atmosphere.Panel, Celeb; mostly the Celeb prompt-key loop near
  Kit.luau 17281) read NotStatic and 543 fingerprints of NotStatic paths changed, none read by a consumer crate; the
  debug load takes 0.61 s. Only frozen tables are exempt from a loop's marks (5536e458d).

- TODO geom hypot: Python-ported code uses `geom::pymath::hypot` (CPython 3.9; the repo's Python is now 3.15, whose
  `hypot` differs by an ulp; datum's snapshot holds the 3.9 values). `f64::hypot` remains in towerkit `fins.rs`,
  `stone.rs`; roofshell `plane.rs`, `surface.rs`, `lines.rs`; production `envelope.rs`, `portal.rs`; seoul-core
  `facts/rig.rs`; geom `frame.rs`. Move each that ports Python.
- datum's snapshot holds nine lines derived from P (`PLATE`, `CENTRE`, `Z_MAIN`, `Z_LOWER`, `OWN_TOWER_FLOOR`,
  `FALL_MARGIN`, `FALL_Z`): a change to `PLATE`, `Z_MAIN` or `Z_LOWER` in Plan.luau needs a re-bless
  (`cargo test -p datum --test parity -- --ignored bless_snapshot`).
- The skeleton's findings (`docs/detail-notes/62/b5-paused/psskel.md`): 3.2 at face value is about 600 Python constants (port per package
  instead); moving `joint_line` and `drum_line` needs re-exports in `seoul-towers`; move only the `structure` and `shoe`
  keep-out names to seoul-core.
- P19 (the binary): kit and archive sources that two crates add are registered centrally, or they hit DuplicateSource.
- The look-alike value-and-fingerprint types (`KitNumber`, `Derived`, `Sourced<T>`) need one home.
- `pysource/src/lib.rs` is 323 lines; split it.
- TODO kit: list a table's keys and read a partly static table (`Kit.Plan.BAR_COUNTER` is NotStatic at
  `Kit.luau:12054`) so datum lists `P`.
- `segments_cross` stays in P12's `crossings.rs` until a second reader appears, then moves to `poly`.
- Worktrees of landed branches (keepout, datum, prepared, kfix, graphtime, w0, prod, towers, towerkit, shell, joint,
  peers, peers2, seoul, finishes, docs, roofdesign, models, train, datumulp, attrkinds, area) can be removed with plain
  `git worktree remove`; the older b5's `b5-34-streets`, `b5-s7-sky`, `b5-s8-lifts` are not this area's.
