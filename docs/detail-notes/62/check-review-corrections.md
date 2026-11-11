# Check review: corrections and the director's rulings

A reviewer read `check-review.md` against the code (2026-11-11) and applied the user's two tweaks; its table follows.
**The director's rulings** on its judgement items, each an application of the user's rule ("block when a player could
see it fail, or a failure breaks the game"):
- The 43 firm retire-to-block rows and the 19 block-to-warn budget rows stand.
- The 11 judgement rows: the district traffic and crosswalk schedule (5) and the boutique slots (3) **block** (a player
  sees the failure); production.fixture-ids-unique, fixture-ref-built and roof.edges-tags **warn** (no runtime reader
  found, but cheap and not pure bookkeeping).
- The 7 warn rows that are runtime schema (towers.lobby-lift-row, stadium.line_runs_strips and the rest) **block**.
- The 8 retire rows that guard a visible failure (below.tower-sign, district.ground_car_heads and the rest) **block**.
- The 4 rows checking shipped rows equal the module's layout are "row consistency": **block**.
- core.fall_limit is block: its failure must fail the run (today it prints GATED and never fails); the Rust checks crate
  fails on it.
- The three duplicate pairs merge into one check each (740 checks).
- **The whole-place part cap has no check today**: the Rust tool adds one (the sum of every section's built parts with
  the district, the Building and the garden, against `docs/ops/rules.md` "The part cap"), tiered **block**.
- The wrong descriptions are corrected in the Rust tier table, never copied.
The Rust `checks` crate's tier table is built from `check-review.md` with these corrections and rulings applied.

# Check-tier table spot-check: corrections

Table: `docs/detail-notes/62/check-review.md` on main (eea3dc5de), 743 rows (166 block, 366 warn, 211 retire,
reproduced by parsing the table). Read-only review: code reading only; no seoul_plan, suites or Studio run.

## Verdict

The table needs 62 firm tier changes to meet the user's two tweaks (43 retire to block, 19 block to warn), plus 11
retire-to-block judgement calls marked in the table. No row in
the table is the whole-place part cap, and no such check exists in `studio/context/*.py`, `plans/` or `studio/gates`.
Of the sampled rows, 11 have a wrong description. Their tiers barely matter: what drove most wrong tiers is a
"Protects: Nothing visible" on rows whose data the runtime reads.

Totals after the firm changes: **block 190, warn 385, retire 168** (sum 743). With the 11 judgement rows as well: block 201,
warn 385, retire 157.

## Tier changes

Test for tweak 1 (from the user's words "data and schema checks that keep the game from breaking"): a Luau runtime
script (or the place build's row reader) reads the field or table the check validates, and a bad value breaks
behaviour rather than the look. Test for tweak 2: a part-count limit per section or per chunk model. The engine
limits under "budget" keep block: part size against 2048 (`towers.part-size-range`, `towers.facade-glass-builds`,
`towers.lines-part-size`, `district.ground_plate_size`) and the fall height (`core.fall_limit`,
`district.fall_height`).

| Line | Id | Old tier | New tier | Confidence | Reason |
|---|---|---|---|---|---|
| 283 | stadium.fork_runs_strips | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 584 | roof.edges-tags | retire | block | judgement | Tweak 1, runtime data or schema: a stray show tag on roof parts would put architecture under the runtime show (seoul_roof_edges_checks.py:175-177 counts PartTags rows) |
| 615 | stadium.fork_runs_id_format | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 616 | stadium.fork_runs_unique_ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 617 | stadium.fork_runs_one_to_one | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 618 | stadium.fork_runs_domain_rows | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 619 | stadium.fork_runs_sample_count | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 620 | stadium.fork_runs_agreed_set | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 621 | stadium.fork_runs_venue | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 622 | stadium.fork_runs_model_names | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 623 | stadium.fork_runs_no_stray_domain | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 624 | stadium.line_runs_id_format | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 625 | stadium.line_runs_unique_ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 626 | stadium.line_runs_one_to_one | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 627 | stadium.line_runs_domain_rows | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 628 | stadium.line_runs_sample_count | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 629 | stadium.line_runs_agreed_set | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 630 | stadium.line_runs_venue | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 631 | stadium.line_runs_model_names | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 632 | stadium.line_runs_no_stray_domain | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 643 | towers.lines-run-bookkeeping | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 661 | towers.venue-run-ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 662 | towers.venue-run-ids-unique | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 663 | towers.venue-runs-domains-1to1 | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 664 | towers.venue-domain-fields | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 665 | towers.venue-sample-count | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 690 | towers.crown_runs_ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 691 | towers.crown_runs_models | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 695 | towers.frame_show_lines | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 703 | production.fixture-ids-unique | retire | block | judgement | Tweak 1, runtime data or schema: fixture Id keys the runtime rig rows (RigTypes); seoul_production_checks.py:151 |
| 704 | production.fixture-sector | retire | block | firm | Tweak 1, runtime data or schema: Sector groups the runtime patterns (StadiumLedPatterns, Show/Groupings); seoul_production_checks.py:152 |
| 705 | production.fixture-mount-exists | retire | block | firm | Tweak 1, runtime data or schema: Mount is read at runtime (StadiumRings, StadiumLaserStops); seoul_production_checks.py:157 |
| 706 | production.fixture-ref-built | retire | block | judgement | Tweak 1, runtime data or schema: haze and speaker rows reference built members the runtime addresses; seoul_production_checks.py:159 |
| 707 | production.added-laser-speaker | retire | block | firm | Tweak 1, runtime data or schema: AimSpeaker is a runtime field (RigTypes.luau:157); a dangling name aims at nothing; seoul_production_checks.py:179 |
| 713 | production.spot-dj-sets | retire | block | firm | Tweak 1, runtime data or schema: Spots.Sets Stands are read at runtime by VenueGeometry.fromPlan for the DJs' walk; seoul_production_checks.py:448 |
| 714 | production.spot-walk-band | retire | block | firm | Tweak 1, runtime data or schema: Spots.Walk R0/R1 and Floor.InnerR are read at runtime by VenueGeometry (lane derivation); seoul_production_checks.py:455 |
| 719 | production.archive-ids-in-meta | retire | block | firm | Tweak 1, runtime data or schema: Meta's SourceObjectId is read at runtime by StadiumRings (StadiumRigNames.PartAttr) for the rings' ride; seoul_production_checks.py:549 |
| 725 | production.fixture-model-names | retire | block | firm | Tweak 1, runtime data or schema: BindingKey binds fixture models at runtime (RigRows, StadiumFixtures, LaserScan read it); seoul_production_checks.py:596 |
| 726 | production.led-domain-ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 727 | production.led-strip-attrs | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 733 | production.finish-known | retire | block | firm | Tweak 1, runtime data or schema: SeoulRowsRead errors the build on a finish key naming no swatch; seoul_production_checks.py:891 |
| 735 | production.show-run-ids | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 736 | production.show-run-domain-rows | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 737 | production.show-run-samples | retire | block | firm | Tweak 1, runtime data or schema: show-run data the club runtime reads (StadiumStrips reads ShowDomain/ShowSample; Show/ArchFields.new rejects a bad domain row; SeoulTowers/SeoulProduction stamp Run and Venue on run models); validated by seoul_show_runs.validate |
| 770 | district.ped_crosswalk_time | retire | block | judgement | Tweak 1, runtime data or schema: StreetSignal replays DistrictPlan.SIGNALS for walkers and starts a crossing only if walk+flash covers it; district_plan.py:4920 |
| 772 | district.traffic_lap_end_red | retire | block | judgement | Tweak 1, runtime data or schema: the signal and car schedule CarMotion.client and CarModel replay from DistrictPlan at runtime; a failure is cars visibly crossing, running reds or waiting at greens (district_plan.py:4590-4650) |
| 775 | district.traffic_signal_conflicts | retire | block | judgement | Tweak 1, runtime data or schema: the signal and car schedule CarMotion.client and CarModel replay from DistrictPlan at runtime; a failure is cars visibly crossing, running reds or waiting at greens (district_plan.py:4590-4650) |
| 776 | district.traffic_ped_phase | retire | block | judgement | Tweak 1, runtime data or schema: the signal and car schedule CarMotion.client and CarModel replay from DistrictPlan at runtime; a failure is cars visibly crossing, running reds or waiting at greens (district_plan.py:4590-4650) |
| 777 | district.traffic_green_entry | retire | block | judgement | Tweak 1, runtime data or schema: the signal and car schedule CarMotion.client and CarModel replay from DistrictPlan at runtime; a failure is cars visibly crossing, running reds or waiting at greens (district_plan.py:4590-4650) |
| 781 | district.boutique_items_on_show | retire | block | judgement | Tweak 1, runtime data or schema: the boutique's slot places are the anchors DalbitProfile/Displays.server fills by Slot at runtime (items and SHOP prompts); district_plan.py:2301, 2356-2364 |
| 782 | district.boutique_slots | retire | block | judgement | Tweak 1, runtime data or schema: the boutique's slot places are the anchors DalbitProfile/Displays.server fills by Slot at runtime (items and SHOP prompts); district_plan.py:2301, 2356-2364 |
| 783 | district.boutique_slot_room | retire | block | judgement | Tweak 1, runtime data or schema: the boutique's slot places are the anchors DalbitProfile/Displays.server fills by Slot at runtime (items and SHOP prompts); district_plan.py:2301, 2356-2364 |
| 790 | numerics.scope | retire | block | firm | Tweak 1, runtime data or schema: the shipped show data must be full coverage; a first-scope package ships missing shows (generate_numerics.py:226) |
| 791 | numerics.module_hashes | retire | block | firm | Tweak 1, runtime data or schema: every generated numerical module the runtime loads is present and unmodified (generate_numerics.py:108-117) |
| 446 | roof.parts | block | warn | firm | Tweak 2: per-section budget (the Roof's 40000 to 57000, answers 130/145) |
| 448 | stadium.floor_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 450 | stadium.drum_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 452 | stadium.entrances_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 453 | stadium.inner_wall_models | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 455 | stadium.stage_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 456 | stadium.wall_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 459 | stadium.forks_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 460 | stadium.global_model_cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 467 | towers.model-chunk-cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 470 | towers.lobby-part-count | block | warn | firm | Tweak 2: per-chunk cap (CHUNK_CAP 1000) on one tower room |
| 471 | towers.terrace-part-count | block | warn | firm | Tweak 2: per-chunk cap (CHUNK_CAP 1000) on one tower room |
| 472 | towers.sky-part-count | block | warn | firm | Tweak 2: per-section budget (SKY_BUDGET / LOBBY_BUDGET) plus the per-chunk cap |
| 473 | towers.archive-lobby-budget | block | warn | firm | Tweak 2: per-section budget (SKY_BUDGET / LOBBY_BUDGET) plus the per-chunk cap |
| 476 | towers.crown_chunks | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 478 | towers.frame_chunks | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 482 | production.model-part-cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 484 | below.model-cap | block | warn | firm | Tweak 2: per-chunk cap (1000 parts a model) |
| 485 | below.fit-out-count | block | warn | firm | Tweak 2: per-section budget (PARTS_RANGE max 60000 for Below) |

Counts, firm: 43 retire to block (show-run data 33, production fixture, aim, spot and Meta data 7, finish schema 1,
numerics 2). Judgement: 11 more retire to block. Five are the district traffic and walker schedule the runtime replays; a
failure is visible behaviour (cars crossing, running reds), the same kind as the rows in note 3. Three are the boutique
slots, where Displays leaves an anchor empty, a look failure. Two fixture rows, ids-unique and ref-built, have no runtime
reader I confirmed. One is roof.edges-tags, whose PartTags have no runtime reader I found. Block to warn: 19 (per-chunk
caps 15, per-section budgets 4); 19 block to warn (per-chunk caps 15, per-section
budgets 4). The whole-place cap keeps block, but no row carries it (see notes).

## Wrong descriptions (sampled rows)

1. **roof.lowest** (line 48). The row says "lowest built z at or under the dry zone's top". The code requires the
   opposite: `built >= floor - tol`, and also `abs(lowest - built) <= tol`, meaning the section's Lowest equals the
   rows' lowest z (`studio/context/seoul_roof_checks.py:811-814`). The row's Protects ("roof dipping below the dry
   zone") is right. The message text "(at or under it)" misleads.
2. **stadium.floor_rows_rebuild** (line 592). The row says "the section's floor rows equal the floor built again".
   The code compares only the Built table's part count with the rebuilt floor's count:
   `b[facade.BUILT_PARTS] == n` (`seoul_stadium_floor.py:832`). It never compares the rows themselves.
3. **numerics.module_hashes** (line 791). The row's Protects says "Nothing visible: tampering and cleanliness". The
   check raises "missing or modified numerical module" (`docs/detail-notes/45-precomputed-shows/tools/
   generate_numerics.py:108-117`) on the modules the runtime loads, so a failure means missing or corrupt show data.
4. **stadium.sign_middle_dot** (line 600). The row's Protects says "rendering glitch (font lacks the glyph)". The
   check enforces the user's rule against a middle dot in game text. **stadium.sign_text_middle_dot** (line 601) is
   retired as "duplicates the entrances sign check", but it is the section-wide superset (`seoul_stadium.py:766-769`).
   Neither check can fail: the row writer already raises on a middle dot (`seoul_rows.py:568-569`). Retire is right
   for 601, but the reason should be "the writer refuses it".
5. **district.boutique_items_on_show** (line 781). The row says "every sold item is on show ... place size >= item
   count". The code only checks that each shown slot's count is above 0:
   `report(all(v > 0 for v in counts.values()), ...)` (`district_plan.py:2356-2358`). The size test belongs to
   `boutique_slot_room` (line 2301).
6. **district.traffic_loops_close** (line 771). The row gives a threshold, "integer cycles", as if the line can
   fail. The line is `report(True, "every loop closes ...")` (`district_plan.py:4589`). The real closure and
   whole-cycle tests are folded into the section's `ok` with no FAIL line of their own (lines 4585-4588). Retire is
   correct because the line always passes, but a broken loop would fail the run without naming itself.
7. **roof.estimate** (line 441). The row gives the BUDGET_MIN to BUDGET_MAX range as its threshold and calls the
   check "superseded". The line is an INFO tuple, `INFO = True` (`seoul_roof_fit.py:518`, `:73`), so it always
   passes, whatever the estimate.
8. **production.built-id-once** (line 702). The row's reason is "duplicate of production.one-for-one". One-for-one
   covers each archive object of the listed roles. Built-id-once covers every built id, including the ids of
   unlisted roles (`seoul_production_checks.py:120-131`). It is a superset, not a duplicate.
9. **production.spot-walk-band, spot-dj-sets, fixture-sector, fixture-mount-exists, led-domain-ids, show-run-***
   (lines 703-737). Each Protects begins "Nothing visible" (with "(data)", "(schema)", "(show-run ids)" or "unless the
   build errors"). The runtime reads each
   field: `VenueGeometry.fromPlan` reads Spots, `StadiumLedPatterns` and `Groupings` read Sector, `StadiumRings`
   reads Mount, `ArchFields.new` rejects a bad domain row, and `StadiumStrips` reads ShowDomain and ShowSample. This
   wrong Protects is why these rows were retired.
10. **stadium.fork_runs_domain_rows and line_runs_domain_rows** (lines 618 and 627). The rows say "radius in (0,
    1]". A stadium or tower domain's radius must equal the house radius exactly; only the rig's may fall anywhere
    in (0, RADIUS_MAX] (`seoul_show_runs.py:252-256`).
11. **site.chunk_parts** (line 487). The row leaves out half the check, `0 not in counts`: no part may sit at the
    section root (`seoul_landscape_checks.py:325`).

Minor, not counted in the 11:
- The stadium cap rows name the cap `MODEL_CAP`, which is not a stadium constant. The floor uses `MAX_PARTS`
  (`seoul_stadium_floor.py:153`). The entrances use `MAX_PARTS` with `>=`, so a model must hold strictly fewer than
  1000 parts (`seoul_stadium_entrances_checks.py:182`). The stage uses `MODEL_PART_CAP`; the drum, wall and global
  rows use `seoul_plan.CHUNK`.
- **towers.crown_reserved_names** leaves out the second half of its check: the Needle must have exactly one mast
  lamp (`seoul_towers_crown_checks.py:172`).

## Rows sampled and checked against the code

Each row's Measures, Threshold and Protects was read against its `(ok, message)` tuple. These matched, apart from the
wrong descriptions listed above:
- **roof**: flags-structural, flags-decor, meta, lock (`seoul_roof_checks.py:854-884`); edges-tags; spine-record
  (`seoul_roof_spines.py:768`); open-band (OPEN_BAND_MIN = 40 x 0.5 = 20); terrace-headroom; parts; height-probes;
  curb-rows; edges-section; estimate; lowest.
- **stadium**:
  - fork_runs_strips and the 9 fork_runs_* rows (`seoul_stadium_wall_fork_runs.py:169-205` with
    `seoul_show_runs.validate`);
  - model_holds_parts, global_model_cap, drum_model_cap, stage_model_cap, floor_model_cap, group_budget_*,
    total_parts;
  - floor_openings_apart, stage_deck_openings_inside, stage_openings_clear, deck_openings_apart;
  - entrance_records, entrance_kinds, entrances_table_match;
  - sign_middle_dot, sign_text_middle_dot, floor_rows_rebuild.
- **towers**: part-size-range, model-chunk-cap, meta-model-refs (`seoul_towers.py:607-620`); module-has-checks
  (`:634-635`, a real FAIL, not always-pass); kit_block_ccw, kit_block_points, kit_block_edges; footprint_simple_ccw;
  lift-shaft-void, lift-front-clear; lobby-model-present; lobby-part-count, terrace-part-count, sky-part-count;
  crown_reserved_names, crown_chunks; frame_show_lines.
- **production**: the fixture counts, ids, Sector, Mount, refs, added lasers, trusses, PA modules, spots, sound
  points, monitors, archive ids in Meta, dropped ids, part total, frame lock, gates, fixture model names, LED runs and
  attributes, Tower white total, ring windows, emitter count, stage exemption, finishes, placeholders, model-part-cap,
  dropped beams and heads, built-id-once, spine-seat-source.
- **below**: choices, layout-notes, lowest-z, part-estimate, plate-opening (`seoul_below_checks.py:578-617`);
  fit-out-count, model-cap; tower-sign.
- **core, site, numerics**: core.fall_limit (`seoul_plan.py:681-691`); site.chunk_parts, site.part_count,
  site.tables_fresh, site.no_galleries_note; numerics.scope, module_hashes, plain_mode.
- **paths**: below.walk (`seoul_below_checks.py:169-174`), site.walk_reach (`seoul_landscape_checks.py:250`),
  district.walk_network (`district_plan.py:4566`), towers.lobby-routes (`seoul_towers_lobby_design_checks.py:403`).
- **district**: the traffic rows (`district_plan.py:4570-4650`); the walker, crosswalk, car-head, deck-span,
  plate-size, fall-height, estimate, lamp-slot, walk-room and boutique rows.

The sample went wider than 60 rows, weighted to retire and then to block. Many rows share one source function
(for example the show-run validator, or production's `_check_fixtures`), so about 130 rows were read against about
40 distinct code reads.

## Notes outside the two tweaks (not in the counts above; for the user to rule)

1. **No whole-place part cap check exists.** `rules.md` "The part cap" (about 500,000 across Dalbit, DalbitContext
   and DalbitDistrict) has no row and no code in `studio/context/*.py`, `plans/` or `studio/gates`. Two rows say it
   "is checked separately": site.part_count and district.parts_estimate, a printed estimate (92,627 against b1's
   50,000 to 70,000, `district_plan.py:7098`). b4's tier table has nothing to put at block for it until someone adds
   the check.
2. **The fall limit can't block as written.** `core.fall_limit` is tiered block, but `fall_line` returns "GATED",
   which never fails the run (`seoul_plan.py:8`, `:682`). The crate has to treat GATED as a failure for the block
   tier to mean anything.
3. **Retire rows that are neither always-pass, duplicate nor bookkeeping and guard a visible failure.** Tweak 1's
   second sentence excludes them from retire. I suggest the tiers below:
   - district.ground_car_heads (327), block: a junction with no signal heads;
   - below.tower-sign (742), block: a sign naming the wrong tower;
   - district.boutique_signs (780), warn;
   - roof.height-probes (353), roof.edges-uplight-window (352), roof.edges-light-line (582) and
     roof.edges-uplights (583), warn;
   - production.ring-window-per-band (305) and production.ring-window-bands (729), warn.
4. **Warn rows the tweak's principle covers.** These are runtime schema rows tiered warn rather than retire, so the
   tweak's wording ("instead of retiring") misses them:
   - stadium.line_runs_strips (284), the twin of fork_runs_strips (283), which now blocks;
   - stadium.stage_reveal_models (607) and stadium.stage_set_models (608): attributes the show reads;
   - towers.lobby-lift-row (646): "runtime refuses a bad row", so the lift won't run;
   - towers.venue-tower-runs-agreed (666) and towers.venue-stadium-runs-agreed (667): the twins of
     fork_runs_agreed_set and line_runs_agreed_set;
   - towers.meta-model-refs (639): a bad ref is a build load error;
   - numerics.coverage_inventory (788) and numerics.tracks_valid (789).
5. **Borderline rows I left at retire.** The emitted rows equal the module's own layout in roof.skin-tables (346),
   roof.curb-rows (579), roof.edges-section (581) and site.tables_fresh (766). If "row consistency" in the user's
   ruling means these, they move to block (+4). I also left the Meta-row and lock-flag rows at retire: roof.meta,
   roof.lock, stadium.meta_row_every_part and production.frame-locked. Only Production's SourceObjectId has a
   runtime reader, and the lock flag is the Studio locks gate's concern. production.material-finish (732) is the
   same kind of row as finish-known; I left it retire because a missing material probably fails the generator
   loudly, which I didn't confirm.
6. **Duplicate rows.** Three pairs are each one check listed twice:
   - towers.rig-envelopes-read (647) and towers.rig_envelopes_read (683), both
     `seoul_towers_lobby_design_checks.py:207`;
   - towers.rig-wholly-below-lobby (669) and towers.rig_member_below_band (682), both
     `seoul_towers_venue_checks.py:328`;
   - towers.lines-none (642) and towers.lines_none (696), both `seoul_towers_lines.py:703`.

   The table's 743 is therefore 740 distinct checks. All six rows are retire.
7. **Possible partial duplicates.** `seoul_show_runs.venue_checks` runs the same `validate` over every section's runs,
   so the per-section show-run rows (stadium, production) partly repeat towers.venue-*. I haven't re-tiered on this.

## What I couldn't check, and why

- Nothing was run. The brief allowed code reading only, so every PASS or FAIL figure in the table is the inventory's,
  not mine.
- I never opened `line_runs.line_checks`. The 9 line_runs_* rows are inferred from their fork twins, which I read, and
  from the module docstring.
- The towers.venue-* rows are inferred from `venue_checks`' header and the shared `validate`, not traced row by row.
- Several runtime readers rest on a grep hit and a header comment rather than a full read: StadiumLedPatterns and
  Groupings (Sector), StadiumRings and StadiumLaserStops (Mount), RigTypes (AimSpeaker), the CityLights clients
  (crown names) and VenueGeometry (Spots).
- The overlap and coverage block rows are sampled thinly: only stadium.floor_openings_apart and the stadium opening
  rows. No coplanar or interpenetration tuple was read.
- Wrong-description count: 11 entries covering 20 rows (entry 4 has 2 rows, entry 9 has 8 rows, entry 10 has 2 rows).

## Addendum: the director's rulings on b4's open rows (2026-11-11)

Principle: a check blocks where a player sees the failure or the runtime reads the data.

| Row | Tier | Reason |
|---|---|---|
| stadium.sign_middle_dot | retired | It can't fail: the writer refuses a middle dot. |
| production.built-id-once | blocking | A doubled part is a visible z-fight. |
| towers.crown_reserved_names | blocking | CityLights reads the names. |
| district.street_lamp_slots | blocking | A missing lamp is visible. |
| production.riser-access-faces-centre | blocking | Access is a player path. |
| towers.sky-lift-row | blocking | Same as its twin lobby-lift-row: the runtime reads lift rows. |

The ids in the director's earlier notes are the record and stay as applied; his counts were a miscount.

core.place_part_cap stays blocking. The cap is 500,000, from rules.md "The part cap" (matching docs/STATE.md); DECISIONS 5o-1's 250,000 is a dated record.
