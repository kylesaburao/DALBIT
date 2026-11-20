# meshes: the table items' mesh pipeline and runtime switch (brief 72)

## Done record (2026-11-19, director dir6): brief 72 modelling complete
- All 98 food items and m9's 5 chopsticks passed or were accepted. Accepted at round 6 on minor notes only (renders in
  scratch/accepted/<item>): beer_glass, meat_plate_thin_beef (its centre gap comes from the parts' piece yaw: Piece1
  -4.4 vs Piece3 +1.4 degrees, row pitch 0.415 vs Kit W 0.375), brass_bowl, tall_glass_lightstick_soda, brass_kettle;
  earlier: plated_japchae, plated_haemul_pajeon, plated_hotteok, kimchi fried rice, the m4 kimchi items.
- meshes-72 = bd11e7b0c (every family merged, main merged; suites foodmeshrules, foodmodels, mesh_cache, mesh_rules,
  meshes PASS). Not on main yet (studio/build Kit values: Palette.Lager and the drink finishes land with phase 2 or at
  the director's word). Not run: the seoul-production kit_inputs cargo test that lists Palette names (Lager added).
- Final export: scratch/final/out (98 items, each compared with its passed render: same geometry and fit, no visible
  change); review sheet scratch/final/review.html (103 items: the stages strip beside the parts version at every
  stage, each turnaround); flat upload folder /Users/kyle/Documents/MOONLIGHT/uploads/food-72 (905 files: 882 food
  meshes, maps and swatches plus m9's 23; upload_list.md/.tsv with an empty id column; ids file
  scratch/final/table_ids.json).
- Tools: scratch/lane/prun.sh (parallel per-item renders), scratch/lane/collect.py (lists and the flat folder),
  scratch/final/review.py (the sheet).
- Next (phase 2, director dir6): the runtime switch on Edit-time templates through mb3's CosmeticMeshes/ProfileMeshCache
  path (update runtime-switch.md first), FoodMeshes from table_ids.json once the user fills the ids; the templates go
  in at a MOONLIGHT turn. Open: Props.ssam; the held CHOPSTICKS/SCISSORS re-pivot belongs to the switch; m1's strips
  differ from their passed bites in fat lace (a style key can align them later).

## Pause record (2026-11-18 00:20, director session d2, closeout)
- Stopped at a safe point: every render lane and in-flight Blender call killed (ps shows no Blender or tablemeshes);
  the m1, m5 and m7 runs were cut mid-family, so their out folders are partial: rerun those families whole. No
  modeller running; every family branch is clean and pushed (heads below). One Sonnet judge (m8 round 1) was still
  reading when stopped; its result is not recorded: rejudge m8.
- Branch heads: meshes-72 1e397f997 (m2, m3, m4, m5, m6 merged; render.py per-view exposure 986c19cef; tint strip
  both-sides row a9047c453; atlas opaque normal/roughness bakes b40cba774); m1 dbde932f5, m2 b1f8d66e8, m3 6ce275b0c,
  m4 2becb7c2c, m5 e658b60b1, m6 92107bd95, m7 6e3abe42d, m8 64d4790eb, m9 ab1a77121.
- Brief 72 suites (foodmeshrules, foodmodels, mesh_cache, mesh_rules, meshes) PASS on meshes-72 0d5c9f8d3; rerun on
  1e397f997 (m4 merged since).
- Per family (judge round reached, state):
  - m2 plate and rice dishes: DONE. plate, steamed rice, default, midnight naengmyeon PASS; japchae accepted by the
    user after r6 (daefde1b9 render); kimchi fried rice accepted after r6 (minor only).
  - m3 desserts and pancakes: DONE. corn dogs, sesame, chocolate, tea set, bingsu PASS; pajeon and hotteok accepted by
    the user after r6.
  - m4 stews: DONE. doenjang, gyeran and kimchi stews, plated doenjang and gyeran, scrap dish, doenjang and gyeran
    bites PASS; plated kimchi, spill, kimchi bite accepted after r6 (minor only).
  - m6 place setting: DONE, all 10 PASS (basket at r5).
  - m9 tongs-as-chopsticks (brief 74 item 36): copper, titanium, gilt, jade PASS at r2; moonstone (triangle trim)
    rendered at r3 in scratch/meshes-72-m9/out, not yet judged.
  - m1 meat, pieces, plates, banchan: r2 judged (cube PASS); r3 code at dbde932f5 (walls, marbling, cut ends, pork
    trace, banchan looks; includes the tint both-sides row) rendered only 2 of 20 items before the stop: rerun all 20.
  - m5 glasses and bottles: soju glass, both bottles, both bottle props PASS at r2; r3 code at e658b60b1 (lace, pint
    colour, water band; needs the atlas fix) cut after soju_glass: rerun all 9 into out_r3.
  - m7 lettuce, mushroom, bites: lettuce leaf and wrap, mushroom plate and slice PASS at r2; bites judged r1 (cube,
    default, pajeon, leaf, naengmyeon, tea set, corn dogs PASS); r2 code at 6e3abe42d (per-part bite cut, seating, fit,
    m4's new kimchi bite) cut at its first item: rerun the 20 bites.
  - m8 drink vessels (item 18): r1 judged (coupe, coupe_gramophone, stem_glass PASS; notes in
    scratch/meshes-72-m8/judge_r1.md, two MAJOR on brass bowl and kettle); renders predate the atlas fix:
    fix the notes, merge meshes-72 b40cba774, rerender, judge round 2.
- Accepted renders are preserved in /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/scratch/accepted/<item>.
- Before the upload folder: one final full re-export of every item from meshes-72 after all families merge (the atlas
  fix changes every alpha material's maps, including passed and accepted items; accepted items must re-export
  unchanged in look), then the review sheet (brief 72 item 3) and the uploads list.
- Open for the user (through d2): none. Next-pass items: Props.ssam; food's four optional chopsticks spec notes;
  FoodTone darkening the sear past done (food); runtime phase 2 as before.

## Resume record (2026-11-17, director session d2; builder meshes restarted)
- Durable home (outside git, outside /tmp): `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/`.
  - Worktrees `wt/<name>`: wt (meshes-72), m1..m8, dump (detached at origin/food-72v + meshes-72's dump script, for the
    vessel dump), pause (area-file commits: detach at origin/main, push HEAD:main), gen, kit, rs, rsgen, rt.
  - `scratch/`: specs_v2.json (stale: main and food-72v moved), specs.json (v1), survey.md, sec8.md,
    modeller-common.md (the restart brief every modeller reads: paths, ownership, run lane, classifier rule), and
    `scratch/meshes-72-m<N>/` per family (out/, logs/, table_ids.json, next_run.sh).
  - tablemeshes binary: `wt/wt/tools/rs/target/debug/tablemeshes` (meshes-72's build).
- meshes-72 = c98904e15: main merged (34511b6e9), m2 merged (shared plate helpers), tag(stages=[]) (c485f319d), dump:
  piece_<cut>_short|mid|long at Kit.Food.Grill.Strip shares + values.GrillStrip + prop_utensil_box,
  prop_chopstick_rest (4ac307af9, 6371678fc).
- Families (one Opus-high modeller each; file ownership as in the dir5 record below, plus m8 = item 18 vessels in
  table/_vessels.py and its vessel modules): code round done and pushed, nothing run yet (director's run lane): m1
  abfcf1ac3 (20 items: nine piece lengths), m2 8a0bb1500, m3 48a524fe7, m4 6063e92af, m5 ff1abaa94 (merged into
  meshes-72), m6 a526468e7 (10 items with the two holder props), m7 697da60c1 (24), m8 59e91f6a4 (14 vessel items).
  Each has scratch/meshes-72-m<N>/next_run.sh; m2, m3, m4, m7 read specs from their run.sh (repoint to specs_v3).
  Morsel APIs: m2 _plated, m3 _plated_food, m4 _stew (morsel_piece, morsel_inside, DISHES); m7 wires all 20 morsels.
- meshes-72 = b4d404d3d: + m5 merged (cbb531f90), dump vessel items when Kit.Food.Table.Vessel exists (14 ids matching
  m8's). wt/dump = origin/food-72v 8aecbe2f2 + meshes-72's dump script (for the vessel part of specs_v3).
- To fix in the judge round: `vessel=True` only where a flair slot exists (Plate, SojuGlass per FoodRecipes): m5's
  PintGlassBody and m8's bodies should drop it.
- Judge rounds (2026-11-17 late): PASS m6 all 10 (basket at round 5); m2 plate, steamed rice, default; m3 corn dogs,
  sesame, chocolate, tea, bingsu (pajeon, hotteok at 4); m4 stew doenjang and gyeran, plated doenjang and gyeran,
  scrap dish, doenjang and gyeran bites (stew kimchi, plated kimchi, spill, kimchi bite at 4). Flagged to d2:
  plated_japchae at 5 (round 6 on a new approach: noodle pattern baked into the heap), kimchi fried rice at 4 (glassy
  egg). m1 round 1 (20, rerendering), m5 round 1, m7 round 1, m8 and m9 round 1 (rendering). Fresh out folder per
  round (stale manifests fail the shared-mesh check).
- Judge-loop procedure: an item passes when its judge reports no MAJOR or MINOR. An item whose 6th round fails on
  MINOR notes only is accepted at once and listed in the step report (the user, via d2); only a MAJOR at 6 rounds goes
  to d2. Accepted items keep their render folder copied to scratch/accepted/<item>; no later change may alter them.
- plated_haemul_pajeon and plated_hotteok: accepted by the user after round 6 ("Accept both"), from meshes-72-m3
  6ce275b0c.
- plated_japchae: accepted by the user as is after failing judge round 6 (the user, via d2: "Accept it as is"); its
  shipped mesh is the round-6 render from meshes-72-m2 daefde1b9 (scratch/meshes-72-m2/out/plated_japchae); no later
  change may alter its output. Brief 72 suites (foodmeshrules, foodmodels, mesh_cache, mesh_rules, meshes) PASS on
  meshes-72 9d913ffea; rerun them on meshes-72 after each family merge.
- Run-lane state: mesh renders run per BUILDER.md's quiet-machine paragraph (6f47d2649; the user: "Expedite the
  renders. 4x", "Make this permanent"). Procedure before every lane start: run scratch/lane/lanes.sh (live lane
  scripts and in-flight tablemeshes calls) and start a lane only under the cap (4, or 1 during a Play); a stopped lane
  is stopped by killing its queue and next_run scripts, leaving the in-flight call to finish. specs_v3.json (98
  items, every Kit.Palette entry; re-dump with scratch/lane/dump.sh). Run scripts pass `--python-exit-code 1`. Every lane uses the one
  tablemeshes binary in wt/wt (tools/rs/target/debug, built once there); no lane builds its own; each render holds
  `--slots 4` pool slots.
- Run lane (approved): on the director's "run", one queue job runs strictly one tablemeshes call at a time: specs_v3
  dump from meshes-72, vessel dump from wt/dump, then each family's next_run.sh on specs_v3 (m2, m4, m3, m1, m6, m7,
  m5, m8), a Sonnet judge after each family.
- Decisions (d2, 2026-11-17): m8 for item 18 vessels; somaek (item 20) to m5; cutlery holders utensilBox and
  chopstickRest are m6 prop items; held/grill pieces at three fixed lengths, runtime picks the nearest (phase 2,
  FoodMeshRules), never scales.
- Open: Props.ssam (next pass); meshes-72 README line for stages=[] under ctx.copy; a ringed-surface option for
  _kit.fill (m3's workaround stays in its module); phase 2 runtime as before.

## Pause record (2026-11-17, session dir5, form: pause; area moves to director session d2)
- Done in dir5: resume step 1. meshes-72-gen merged into meshes-72 (13e167d5f); then tablemeshes cargo fmt and
  mesh-contract.md sections 1-3 updated to gen's schema (select, vessel, per-stage liquid, morsel_<food>, props as
  selectors). meshes-72 = 5c390bbee, pushed. Checks on 5c390bbee: tools/rs/check.sh PASS; the fixture driver's requires
  resolve and `tablemeshes dump` writes 76 items, 320 stages, identical to specs_v2.json (so specs_v2 is current, with
  `select`); suites foodmeshrules, foodmodels, mesh_cache, mesh_rules, meshes PASS (which_suites gives no suite for
  tools/meshes, so they were named by hand); code_quality --check-new ALL PASS.
- Main drift checked: main since meshes-72 changed no model constructor (FoodModels, FoodDishes, FoodRecipes,
  SettingModels unchanged; q70 spots and client work only), so specs_v2 stands.
- Not started (held): the modellers, the judge loop, the review sheet, the uploads list. No helper running.
- Branch heads (all pushed): meshes-72 5c390bbee; m1 9e16970bf; m2 214e0dda9; m3 5fc14eea7; m4 6b96ec839 (WIP
  commit; its tools/meshes/table/_plated.py is a copy, m2 owns that file); m5 165473b17; m6 7d18453c1 (WIP); m7
  56a7f8d2c; rs 908f07162 and rs-gen e4e9a92f8 (WIP: a Cargo.lock line only; both already in meshes-72).
- Inputs all live in session 035226ac's scratchpad (/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/
  035226ac-9951-41ff-8e5d-66e8e6db5ace/scratchpad/): worktrees meshes/{wt,gen,kit,m1..m7,rs,rsgen,rt}, specs_v2.json,
  the tablemeshes binary at meshes/rs/tools/rs/target/debug/tablemeshes (blender subcommand fine; rebuild from
  meshes-72 before using gen), each modeller's renders in meshes-72-m<N>/out (stale: re-render before judging) and
  table_ids.json in m1, m2, m5, m6. If /private/tmp is cleared: re-dump with `tablemeshes dump` from meshes-72.
- File owners (by the family whose commit created the file; others read only and send changes through meshes): m1
  _meat*, _banchan*, _field, meat_*, piece_*, meat_plate_*, banchan_*, garlic_dish; m2 plate, _plated, _plated_parts,
  plated_{default,japchae,kimchi_fried_rice,midnight_naengmyeon,steamed_rice}; m3 _plated_food and its seven plated;
  m4 _stew*, _shade, _solids, stews, plated stews, scrap_dish, spill; m5 _bottles, _glass*, glasses, bottles, props;
  m6 _setting, setting_*, tablet, tray, gift_card, prop_chopsticks; m7 _bite, _held, _stone, _lettuce, _mushroom,
  _morsel, lettuce_*, mushroom_*, morsel_*.
- First resume action: restart one modeller per family (general-purpose, opus, effort high) on its worktree and
  branch: first `git merge meshes-72` (vessel=True for flair-slot vessels: m2's plate, m5's glasses), read
  docs/detail-notes/72/modeller-brief.md, re-render every item of the family once (`--render --export --baked`,
  specs_v2, own table_ids.json, `tablemeshes blender --slots 4`), redo the stale ones named below; m2 and m4 commit
  their morsel API first and tell meshes, which relays to m7. Then the Sonnet judge (judge-brief.md) on new renders
  only, per-item round counts kept in this file, flag at 6 rounds. Then the review sheet (brief 72 item 3: each item
  turning beside its parts version, every stage) and the uploads list for USER_REQUIRED_ACTIONS through the director.

## Pause record (2026-11-17, session dir4, form: pause)
- Phase / step: brief 72, modelling (items 12-13). Skeleton done; 7 Opus modellers paused mid-family; no item judged
  yet (0 judge rounds anywhere); no upload, no review sheet; runtime phase 2 not started.
- HEAD: meshes-72 (docs + pipeline) pushed; every branch below pushed. Nothing on main except this record. Branches (all
  off meshes-72; each modeller's state is its WIP commit):
  - meshes-72 (integration: kit, rs, rt merged; own_maps UVs never packed; baked renders cull back faces).
  - meshes-72-gen 113a6c668 (NOT merged): select per item, morsels per source food, prop selectors, Plate/BeerGlass
    fallbacks, grill-side selectors, vessel/look in FoodMeshRules. Not run: check.sh, code_quality --check-new; the
    fixture driver's requires need checking; mesh-contract.md sections 1-3 are stale (update to gen's schema).
  - m1 9e16970bf meat, pieces, meat plates, banchan, garlic (rendered; meat plate base `stages=[]` option in progress;
    stopping when paused, its last commit is the state).
  - m2 214e0dda9 plate (HousePlate) and steamed rice exported+baked; naengmyeon, japchae, fried rice, default rendered.
  - m3 5fc14eea7 seven plated (pajeon, corn dogs, desserts) rendered (r3 stale: corn dog axis, tea cup, bingsu place).
  - m4 d856e7202 stews x3, plated stews x3, scrap dish, spill rendered; gyeran-jjim re-render pending.
  - m5 165473b17 glasses, bottles, props exported+baked but stale (re-run all nine; somaek atlas, steel bottle line).
  - m6 95b2880a5 utensils and tablet exported+baked; dish, tools, basket, tray, gift card, prop chopsticks rendered.
  - m7 56a7f8d2c mushroom slice/plate, leaf, wrap, banchan morsels rendered; 15 plated morsels built; needs m2's and
    m4's morsel APIs.
  Each modeller's exact next command is in its hand-back, summarised: rerun `--render --export --baked` with
  `--specs scratchpad/meshes/specs_v2.json --ids <own scratch>/table_ids.json` through `tablemeshes blender --slots 4`.
  Scratchpad (renders, specs, ids) is session-local and may be gone: rebuild specs with `tablemeshes dump`.
- Place: TestPlace5 untouched (no Studio writes this phase); MOONLIGHT untouched.
- Transient changes left in the place: none.
- Done this phase: survey (docs/detail-notes/72/survey.md), Rust crate tablemeshes (dump, blender pool wrapper, gen),
  Blender table mode (build_table.py, lib/table_*.py, atlas.py, table/_kit.py), contract (mesh-contract.md), runtime
  design agreed with food and quality (runtime-switch.md; FoodMeshRules.luau + tests). Briefs for helpers:
  docs/detail-notes/72/modeller-brief.md, judge-brief.md.
- Decisions so far: see "Settled" below plus: meat per side = tone + fat partition + alpha sear overlay (7 meshes);
  bite stages thin full/half, thick quarter bite full/half, whole strip one stage; stew bubbles sculpted, Stew kept
  hidden; prop_plate/prop_banchan_* show their live item; somaek shares PintGlass; liquid height = FullH; per-stage
  liquid allowed for flared vessels; kept parts match every part of that name and path; morsels per source food;
  grill sides as their own food; DalbitWork trays take the tray mesh; drink type mapping (survey section 8).
- Half done: the modelling above; plated helpers fold (open items).
- Waiting on: food (drink vessel parts recipes after brief 73; food-71, food-73 and quality q70-foodclient landing
  before runtime phase 2); npc-clock (NPC eat API, item 17).
- Resume: 1) merge meshes-72-gen into meshes-72, run check.sh and code_quality --check-new, update mesh-contract.md;
  2) restart one Opus-high modeller per family from its branch and hand-back (modeller-brief.md), then the Sonnet judge
  loop (judge-brief.md, flag any item at 6 rounds); 3) start the item-18 drink vessels modeller once food's recipes land.

**Area:** every food, drink and tableware item on a table except the grill top, remodelled as a textured Blender
mesh with consumption stages (brief 72), and the runtime switch that shows the meshes once an item's ids exist.
Started by the director (session dir4, 2026-11-16). Test place: TestPlace5 (placeId 87187194299516, Rojo port 34877,
checkout `k-bbq-roblox-testplace5`).

**Files owned:**
- The table items' Blender modules and their additions to `tools/meshes/` (shared with the cosmetics pipeline; mb3's
  cosmetics modules stay as they are).
- The new Rust crates for the food spec dump driver and the runtime mesh-table generator (in `tools/rs/`; builder rust
  owns the workspace conventions and is told about each crate).
- The generated runtime mesh table and the switch's owner module in DalbitFood (to be named at design). Changes to
  food's files (FoodModels, SettingModels, FoodDrinks and the other Food* models) are agreed with builder food first.
- Upload folders `/Users/kyle/Documents/MOONLIGHT/uploads/table-<batch>/` (outside git), each with a fill-in list.

**Seams:**
- food (DalbitFood owner; briefs 71, 73): the switch lands behind FoodModels; brief 71's rings build models through
  MenuCardModel → FoodRecipes → FoodModels in a ViewportFrame, so that path keeps working, and a mesh model keeps
  the parts model's PrimaryPart and bounding box. Grill-piece meshes fit brief 73's capacities (Kit.Food.Grill.Capacity).
- quality: also works in DalbitFood.
- npc-clock: owns studio/npc (NPC diners' food uses the same stage path).
- Cosmetics with meshes (CatalogueMeshes cups, plates, chopsticks, tongs) keep theirs.

**Worktrees:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-meshes/wt/wt` on `meshes-72` (integration); `wt/rs` on `meshes-72-rs` (Rust crate
`tablemeshes`: dump, the Blender pool wrapper, gen); `wt/kit` on `meshes-72-kit` (Blender table mode, stages, the
contract `docs/detail-notes/72/mesh-contract.md`).

**Live:** nothing yet.

**In flight:** the skeleton (dump crate, Blender stage support, contract). Survey: `docs/detail-notes/72/survey.md`.

**Settled (director, 2026-11-16):** meshed held items swap sculpted bite stages instead of scaling, and "finished"
exists only for what stays on the table; each menu item is modelled as served; the stew pot is wired to its 8
spoonfuls (9 stages), bubbles and steam unchanged; a meshed item shows its mesh at every distance and the parts keep
the 50-stud switch; the empty-setting props are in, swapped at run time on clients; the champagne coupes and
tabletStand are out; a cut bite is a quarter strip long (brief 73). The props swap needs no studio/build change: a
client finds the Edit-time props by their existing names (a Build change only if truly unavoidable, then at the next
MOONLIGHT turn). DalbitWork's staff trays (WorkGear, WorkPropsParts; no builder) take the same tray mesh through the
same switch. Held morsels are one item per source food; the review sheet lists the upload count. User (items 17-19):
NPC food empties (npc-clock steps levels through food's API); a vessel per drink (survey section 8); sheet first, no
pilot.

The runtime switch lands on main only after its Play check in TestPlace5 has passed (BUILDER.md, 24de23b85).

**Open items:** design, pipeline extension, modelling batches, review sheet, uploads, runtime switch, Play check
(brief 72 items 12 to 16).
- Phase 2 (runtime): grill sides on a Slab or Piece show as their own food (director, 2026-11-17: Mushroom →
  mushroom_slice, Garlic → morsel_garlic, Kimchi → morsel_leaf), at their own laid size on the slab centre, with a
  plain darkening tint by the cook stage; the parts keep today's look until the meshes land.
- Before the final export: fold m2's table/_plated.py and m3's table/_plated_food.py (both define stage_top, share, mix,
  food_material, blob, place) into one helper, re-rendering to confirm the same output.
