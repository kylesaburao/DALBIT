# Brief 60: the deployment pack (turns a to g, Play checklist, second pass, reupdate path)

Owner b2. The train is one branch off main, `b2-60-train`. On its sha the pack runs on essentials only (the user: "Ship
on essentials"; "Drop it, Play in MOONLIGHT"): one uncapped regeneration, the plan checks (seoul_plan `--check`,
district_plan's checks, numerics `--check`) and the code-quality gate once; then the train merges to main and one
`moonlight-writer`, released by the director, runs every turn a to g back to back in MOONLIGHT; then one Play in
MOONLIGHT after turn g. There is no rehearsal. Every other failing suite is on the second-pass list below. Read it with `docs/prompts/60-tower-redesign.md` ("The order", "Expedited",
"Corrections and later answers"), `docs/ops/build.md` ("Seoul: swap only the chunks that differ", "The district and the
Sky Garden"), `.claude/agents/moonlight-writer.md` and README 33. Each `<filled at ...>` is written into this file on the
train at the step it names, before turn a. The turn e fallback is my call, for the director to confirm.

## The baseline (live today)

- Main ed27c03b (plan f85c90af14d0, brief 59) is the live stamp on Stadium 16,829, Towers 70,475, Roof 55,685 and
  Production 11,728 parts. The place totals 396,402; the cap is about 500,000 (`docs/ops/rules.md` "The part cap").
- **Site:** 17,716 parts at e23736d9 (the kerb beds' seam fix, DIRECTOR-HANDOFF). **Below:** not recorded here. For both,
  read `BuildVersion_Site` and `BuildVersion_Below` on `Workspace.DalbitSeoul` and map each to its commit with
  `git log --reverse --format=%h -S'version = "<value>"' -- studio/context/SeoulPlan.luau`.
- **The district:** live from main a22b513a (brief 52, 107,453 parts; `docs/builders/s1.md`); no constructor changed since.
- **The context:** no stamp. The last context turn on record is b6's, main 28fb4cd2 (sums b6f4d2de;
  `DIRECTOR-HANDOFF-history.md`). Since then only 49d853f6e (FALL_Z, a setting with no model) touched Context,
  CityScreens or ContextPlan. Brief 52's 5 seats beyond the district's 178 may sit in the context or the garden; the trial
  diff shows them.
- **Each range starts at its own root's base:** District from a22b513a, context from 28fb4cd2, Site and Below from their
  stamps' commits, the other four from ed27c03b. `git log --oneline ed27c03b..origin/main -- studio/context studio/build`
  lists three, none with built output on these roots: ca0bc0ee6, the Seoul scratch harness (no constructor, no page);
  90da315cf and c63bc8e25, brief 61's `Kit.VipBooths`, script-only ("no Build reads it") and the Building's ECLIPSE
  booths. Rerun each root's `git log` at its turn; anything new joins that turn's expected diff.

## The regeneration (once, on the train's sha)

1. The Rojo folder check (`docs/ops/rojo.md` "Rojo quirks") on `origin/main..b2-60-train` prints nothing.
2. `cd studio/context && python3 context_plan.py ContextPlan.luau` writes ContextPlan, with the Bamboo Prism's slot
   ESE-mid moved to centre (870, -920).
3. `python3 studio/context/seoul_plan.py` writes every SeoulPlan page (Site, Stadium, Production, Towers, Below, Roof),
   plus `DalbitShared/SeoulShowPlan.luau` and SeoulNames. It must end ALL PASS.
4. `python3 studio/context/district_plan.py studio/context/DistrictPlan.luau` writes DistrictPlan and must end
   `checks PASS`.
   It includes m1's boutique, branch mb2-boutique (brief 61 item 53: `district_plan.py`, `tests/boutique.luau`, spare
   display anchors and taller vitrines), whose change rides this regeneration; its own regenerated `.luau` is not taken.
5. The movement-data procedure (`docs/detail-notes/45-precomputed-shows/README.md`): `tools/rs/bin/numerics generate --plain`,
   then `tools/rs/bin/numerics check --plain` PASS. The tower-ring runs go from 9 to 3; the new tower roles are eave_line and chamfer_line.
6. No code-quality gate before the merge (the user, 2026-11-11: "drop b2 code quality gate for pass 2"); it runs on
   the train's files in the second pass. No full suite: a failing suite outside the plan checks goes on the second-pass
   list.
7. Fill the numbers:
   - **The chunk diff:** `python3 studio/context/seoul_plan_diff.py ed27c03b <train> --chunks > <scratch>/plan-diff.txt`.
     For Site and Below, use their own live commits as the old sha (`--section Site` or `--section Below`).
   - **Page rows per section:**
     `python3 -c "import sys; sys.path.insert(0,'studio/context'); from seoul_plan_diff import PlanStore; s=PlanStore();
     [print(n, len(s.section('<sha>', n).rows)) for n in s.sections('<sha>')]"`. At ed27c03b: Below 23,085, Production
     11,710, Roof 55,685, Site 5,627, Stadium 16,829, Towers 23,830. Rows equal built parts only for Stadium and Roof;
     Towers, Production and Site (its street pieces) add parts built in Luau, so their kit counts are read by the writer
     from `Build5o.counts` on its sibling build at each turn.
   - **The district:** `git diff --stat origin/main <train> -- studio/context/DistrictPlan.luau`, and region counts from
     `python3 studio/context/tests/district_counts.py`.

## The turns (MOONLIGHT, placeId 104997607967276; one writer at a time, back to back; these rules hold for each)

- **Before turn a:** the train merges to main. Then check that Rojo synced it, by comparing Source sizes with a one-shot
  `rojo sourcemap`. A range that deletes and adds files in one folder can leave changes behind ("Rojo quirks").
- **Build fresh:** build from a fresh tree of `DalbitBuild` and `DalbitContext` clones. Read SeoulPlan's version from
  its Source, not a cached `require`: brief 59 found a cached one still returned the old version.
- **Call shape (brief 59's):** each `execute_luau` call runs a few seconds at most. Separate calls for the kit
  (unparented), the kit's rows (before apply), `SeoulGraft.plan` (in `task.spawn`, polled), the live rows and `S.diff`,
  and `apply` (in `task.spawn`, polled).
- **Expected diff:** the root's `--chunks` lines in plan-diff.txt, plus every constructor or Kit commit on main since the
  root's live sha. For Towers, Production and Site, what Luau builds beyond the rows shows in the turn's trial diff.
  `plan.paths` and the trial diff must both fit it.
- **Gates:** `result.equal` true (the fingerprint equal after the swap); `Build5o.counts(root)` equal to the kit's, with
  unanchored 0; locks PASS with `_G.gateRoots = { root }`; joints offline only (seoul_plan ALL PASS and the section's
  suites on the train); nothing stray in Workspace; the console clean.
- **Backups:** `SeoulGraft_60<turn>_<Section>` (and each turn's named backup). All are kept until the one Play after
  turn g passes; then the writer deletes them. There is no save gate.
- **Part total:** after = before + (kit - live), where live and kit are the root's counts. Start from 396,402 and carry
  each "after" into the next turn. Stop on a cap breach. Live is read at the turn's start; kit is the sibling build's
  `Build5o.counts` (page rows for Stadium and Roof, a lower bound for the others).

  | Turn | Root | Live | Kit | After |
  |---|---|---|---|---|
  | a1 | DalbitDistrict | 107,453 at a22b513a (confirm) | <filled at regeneration> | 396,402 + (kit - live) |
  | a2 | DalbitContext (prism) | <filled at turn start> | <filled at regeneration> | a1's after + (kit - live) |
  | b | Seoul Site | 17,716 (confirm) | <filled at regeneration> | a2's after + (kit - live) |
  | c | Seoul Below | <filled at turn start> | <filled at regeneration> | b's after + (kit - live) |
  | d | Seoul Stadium | 16,829 | <filled at regeneration> | c's after + (kit - live) |
  | e | Seoul Towers | 70,475 | <filled at regeneration> | d's after + (kit - live) |
  | f | Seoul Roof | 55,685 | <filled at regeneration> | e's after + (kit - live) |
  | g | Seoul Production | 11,728 | <filled at regeneration> | the final total |
- **One writer for every turn.** A single `moonlight-writer` runs a1 to g in order, with each turn's console check and
  gates; it stops and reports on anything unexpected.
- **No Play in MOONLIGHT from the merge to the end of turn g.** The lifts and the show read the new Kit and numerics by
  Rojo, but the geometry they expect isn't all live until g. The one Play (checklist below) runs after g.

**a. District (b2): `Workspace.DalbitDistrict`, then the skyline in `Workspace.DalbitContext`.** One turn, since both
derive from the moved prism slot.
- **a1. The district.** The root is the first name of `Kit.Lifts.Floors[Kit.Lifts.STREET].lobby`.
  - **Route:** the chunk route. `Build5o.spawn("district", kit)`, polled with `Build5o.status`, then `SeoulGraft.plan`
    and `apply` with `cap = DistrictPlan.GROUND.D.chunk` and no stamp; the kit folder takes the live root's name. A
    refusal goes to `Build5o.swap("district", built)`, backup `DalbitDistrict_Pre5o`.
  - **Expected:** the ground plate east to about x 2780 over the site's y band; the walks; Hanmadang-gil's T at about
    x 1079 with its legs, kerbs, crossings and lamps; the plate cuts at the collared footprints and the moved openings
    (NE stair, ramp, yard); the boutique's spare display anchors and taller vitrines; `Traffic > DistrictPlan`.
  - **The forecourt handover:** the boulevard walks end at about x 1289 to 1297, where the Site's forecourt paving
    (turn b) carries on to the ring plaza. Between a1 and b the walks end on bare plate there; that is expected.
  - **The stale plate tile, also expected.** DistrictPlan on main is stale. Regenerating unmodified main splits ground
    rect `{1744.33, 50, 2416, 356.94}` into four round x 1904 to 1935, y 53.58 to 75.58: the NE service stair's head.
    69d405adf moved that head as a Below plate opening, and c32e6aaa6 regenerated SeoulPlan with it at y 53.58, outside
    the stadium's and the towers' cuts. DistrictPlan was last regenerated at c464d0e84, before both, so the live plate is solid
    over the head. The train moves the stair to (1840, 150), so this cut lands at the new head.
  - **Backup:** `SeoulGraft_60a_District`.
- **a2. The Bamboo Prism.** It is ContextPlan.TOWERS "ESE-mid", built as `Workspace.DalbitContext.Skyline["ESE-mid"]`.
  - **Route:** the whole-root context swap build.md documents ("the rest of the context stays a whole-root
    `Build5o.swap`"): `Build5o.spawn("context", folder)`, polled, then `Build5o.swap("context", folder)`, which carries
    the live Sky Garden across. Backup `DalbitContext_Pre5o`; the swap refuses if one exists, so check first.
  - **Expected:** `Skyline/ESE-mid` and its chunks at the new centre, plus anything 49d853f6e or a Kit commit since
    28fb4cd2 changes in a context model. The SkyGarden is exempt: `spawn("context")` builds none, and the swap carries
    the live one. Any other model in `S.diff(live, kit, true)` stops the turn.
  - **Gates:** locks with `_G.gateRoots = { Workspace.DalbitContext }`, then counts; then delete the backup.

**b. Site (b2): `Workspace.DalbitSeoul.Site`.**
- **Route:** SeoulGraft with `cap = plan.Root.chunk` and `stamp = sectionStamp(version)`; label `60b_Site`.
- **Expected:** the link2 clamp; links 1 and 2; the walks round the collared footprints; the east lawn strip past
  NEEDLE; the forecourt paving from the boulevard walks' ends (about x 1290) to the ring plaza (the handover from a1).

**c. Below (b2): `Workspace.DalbitSeoul.Below`.**
- **Route:** as b; label `60c_Below`.
- **Expected:** the NE service stair at (1840, 150) with its bent passage from gallery A (north from x 1890 to y -100,
  west to x 1824, north to the well); the raft slots at the collar line; the truck ramp (about x 1844 to 1868) and yard
  (x 1875 to 1975), re-placed by the dock search; b1's riser pads.

**d. Stadium (b3): `Workspace.DalbitSeoul.Stadium`.**
- **Route:** as b; label `60d_Stadium`.
- **Expected:** the drum's joint blocks with the collars (27.67 to 67, a lintel over the 0 to 26.67 passage); the top
  cladding cut round NEEDLE's fin; the slab cuts; the joint band (27 to 30) bridged unbroken; the forks' and tie's
  re-aimed end runs; the tower-ring show runs, 9 to 3.

**e. Towers (b2): `Workspace.DalbitSeoul.Towers`.** All three towers are rebuilt from the kit.
- **Route:** SeoulGraft, label `60e_Towers`. Nearly every unit changes, so apply in slices of units, polled.
- **Fallback (my call, for the director):** on a `plan.refused`, or the section listing as one unit, the writer stops and
  reports. If the director chooses `SeoulBuild.swap` (whole root, backup `DalbitSeoul_PreSeoul`), it brings every
  section to the train at once, folding f and g (b1's turn) into this writer's expected list.
- **Expected:** every tower's Persistent model (skin, bands, eaves, brackets, slots and lattice, seals, collar, fin and
  pilasters, crown, GUST's junction, terraces, lobbies and lift banks, sky-floor shells); the show runs, with eave_line
  and chamfer_line in and the old ribbon, corner, diagonal and frame runs out.

**f. Roof (b2; b3 wrote the re-landing): `Workspace.DalbitSeoul.Roof`.**
- **Route:** SeoulGraft in slices of units with `task.wait()` between (brief 59: 61 chunks, ~50k parts); label `60f_Roof`.
- **Expected:** the tower edges, deck, skin and lattice stopped against NEEDLE's fin; the seats and braces re-landed on
  the new faces; the return's landing on SKY GATE's pilaster.

**g. Production (b1): `Workspace.DalbitSeoul.Production`.**
- **Route:** as b; label `60g_Production`.
- **Expected:** the Compound03 and Compound04 pylons and caps, clear of NEEDLE's fin sides by at most 5.6; lasers 040
  and 043; the housed rig columns (005, 006, 004).
- **Numerics last:** after the apply, check that `studio/club/client/PreparedNumerics` and `DalbitShared/SeoulShowPlan`
  in the place match the disk: Source sizes against a one-shot `rojo sourcemap`, with the probe-file fix if any differ.
- **Report:** the new BuildVersion stamps and the final place total.

## The Play checklist (one fresh Sonnet `playtest`, in MOONLIGHT after turn g; `/moonlight-playtest` first)

The backups stay until this passes. A FAIL goes back to the section that owns it, as a quick fix on main.

1. **Console gate:** read the console before Play and stop on any error. Repeat once the show is running.
2. **Lift banks:** for each tower (NEEDLE, GUST, SKY GATE), ride from the lobby stop (L, at 0) to 5층 테라스 TERRACE at
   67, then to its sky floor (전망대 SKY DECK), and back. Each car arrives flush, the doors open, the HUD names the floor.
3. **Street doors:** walk in through each tower's street door, through the lobby, then the joint passage under the
   collar into the concourse.
4. **Terrace:** on each tower, walk the ledge at 67 end to end. The glass rail is continuous, with no fall-through.
   Climb the open stair (two flights of 34, mid landing) from the lobby hall to the terrace door.
5. **Roof seats:** each tower's roof seats and braces sit on the new faces. Walk under SKY GATE's return; nothing
   floats.
6. **Show:** force a show state with the venue's force attribute or the Server command bar line, never a player seek.
   The eave and chamfer lines and the 3 tower-ring runs play, with no aim, span, FlashGuard or numerics warnings.
7. **Roof gaps:** from where a player can stand, look at the roof skin round (1526 to 1532, -416 to -409), by the
   return's landing beak at about (1518, -400), and at the widest open skin head joint (0.608). Say whether either is
   visible. No captures.
8. **Report:** PASS or FAIL per item, with raw console lines. Stop Play and leave Studio in Edit.

## The second pass (after the towers are live; not blocking this delivery)

- **Design:** SKY GATE column 003 housed with the roof landing; collar deck holes (GUST 005/006); remove
  seoul_towers_ring* (b3's lobby design still imports them); GUST's junction infill as MOONLIGHT's glass bays; NEEDLE's
  fin openings so the terrace segments past fins 019/034/047 are reachable; storey window lines on all towers; the
  steeper course step; lifts at any heading; the three grand lobbies; NEEDLE's 6 lost spine-light stations.
- **Roof:** seat FAILs, the brace, the spine kink, the curb look, the seoul_roof_edges split, the placing guard, roof_cuts'
  name, plate bounds, the rig_envelopes loop; split seoul_roof_deck.py (1,304 lines) and seoul_roof_checks.py (1,103);
  the geom corner bridge could fire at many points on a future concave tower face.
- **Roof misses under 0.1 stud, warnings this delivery (the user, brief 60 Corrections):** E, the near-foot shingles at
  GUST's and SKY GATE's spine feet stop 1.957 off the slot against 2 (and 1.977 against the towers, 9 pairs); a 0.07
  setback uncovers (1563.5, 40.0) beside GUST's spine cap, so try trimming the end wedges' slot-side corners. J, the
  landing pair at the return's beak (1518.2, -400.5): 0.0738 deep at the seats (102 touching pairs) and edges 508, 509,
  511 into skin plate 39617.
- **Roof plan-check FAILs shipped as warnings (the user, "Ship now, all warn"; regeneration on 1bc09b9c, seoul.log
  lines 3106 to 3197):** a lattice part inside a spine's or edge's volume (17, deepest 0.123); the skin leaves 4 samples
  uncovered at (1526.5, -416), (1530.5, -411), (1531.5, -410), (1531.5, -409) by J's beak; a skin head joint opens 0.608
  (at most 0.1, 28 wider); skin in skin, 67 pairs (65 allowed near the mouths), deepest 0.200; edges 508, 509 and 511
  into skin plate 39622, deepest 0.200; roof clear of the towers at the slot 1.977 (at least 2, 9 pairs); at the seats
  0.0738 deep (102 touching, 2 past); outside GUST and SKY GATE off the seats 1.957 (the slot 2); interpenetration 74
  pairs past brief 46's figures (deck x skin 251, skin x skin 67, ribs x skin 4, edges x skin 3), deepest 0.200.
- **NEEDLE through the roof, towerfix2's warnings (the user, "Ship now, all warn"; b3-needle-roof-final; each a Rust
  target for b5):**
  - roof outside Needle -0.000 at the seat (the spine bears on the shaft face), an exact-match roof_accepted entry;
  - the Towers clearance hairlines seoul_plan prints: slot 0.020 (29 pairs), seats 0.0738 (2 past), kit fin on skin
    0.087 (19 past);
  - NEEDLE's two tie plates (z 75.5 to 81.54) stand 0.48 over the fin stub's top (81.058): forks_land's NeedleGust and
    SkyGateNeedle lines, exact-match accepted entries in its test; the Rust Stadium's forks (ST7) seat them;
  - rig beam 002's open span runs 1.267 to 1.997 off SKY GATE's skin (slot.483/484, z 67 to 79.8) against BEAM_GAP 2,
    with no intersection: towers.clear-stadium-envelope's rig line, an exact-match accepted entry; the Rust Stadium
    reserves the beam.
- **Roof, deck/ribs (b3):** rib 1.0.020's fill stands 0.1045 over S against RIB_RISE 0.005. Fix it at its source in the
  ribs' fill placement, so it stays within RIB_RISE. Then remove CLEAR_ROUNDS and the clear pass from seoul_roof_deck
  (2562ea77), which the Construction architecture rule forbids as a fix-up loop.
- **Tower locks (a missing flag, not design):** seoul_towerkit_band (6,516 rows), collar (5,121), bracket (1,896) and cap
  (794) never set FLAG_STRUCTURAL, so 14,327 stone, bronze, glass and deck parts are unlocked, unlike their sibling pieces
  (fin, crown, roofstone). Flag them "s"; the lattice (37,038, decor "d") is locked too under gates.md's facade rule as
  "ds". Towers then goes from 22,597 structural to 36,924 (73,962 with the lattice). A Towers-only regeneration and turn.
  The director agreed (2026-11-11): a fix in Python, batched with the other Towers second-pass changes into one
  regeneration and one Towers turn, plus a local check (the Construction architecture rule) that every kit piece's rows
  carry the flag its kind requires, so a new piece can't skip it silently.
- **Looks to finish from the MOONLIGHT Play:** walk a street door into each tower and through to the concourse (item 3
  was pathfinding only); walk GUST's and SKY GATE's ledge and stair end to end (item 4; NEEDLE's was walked); say whether
  the skin gap by J's beak and the 0.608 joint can be seen from where a player can stand (item 7); RoofReturnSkyGate's
  free end post at (1487.8, 396.1), 0.75 off SKY GATE's RoofSeat (item 5).
- **From the MOONLIGHT Play (2026-11-11):** RoofReturnSkyGate's free end post at plan (1487.8, 396.1) stands 0.75 off
  SKY GATE's RoofSeat, touching nothing; the pathfinder finds no route up NEEDLE's open stair (walkable step by step; the
  mid landing's 99 x 38 wall ends at x 2322.3); each terrace guard is 2 runs with gaps of 48, 48 and 110 studs closed by
  tower parts, to walk end to end; the Site lost one seat (5 to 4), not yet identified; DisplaySpare warns "RiserTop has
  no RiserBlock" from the backup SeoulGraft_60a_District until it is deleted.
- **Roof, more:** seoul_roof_skin.py and seoul_roof_edges.py over 1,000 lines; the roof-seat suite's kit-tower FAILs and
  a StopIteration at check_seat 599; the curb (30 tall, 28 to 45 wide; GUST's curb boxes stand above its pilaster tops
  at 128.47).
- **The code-quality gate on the train's files** (the user dropped it for this delivery): any count the train raised is
  fixed in code, never rebaselined upward.
- **First: main's gate and suite green** (every other director's landing waits on it). The gate: the train's new files
  enter the baseline by a downward `--rebaseline` at 0, or their diagnostics are fixed in code (b2-60-rebaseline).
  The full suite on main after brief 60 (b4's run, 575 passed, 27 failed):
  - 4 timeouts at 1800 s under load: seoul_plan_check, seoul_production_plan, seoul_roof_test, seoul_site_test;
  - Towers and roof (16): seoul_towers_test (its recount from the Facade table reads 0, since kit towers write none),
    seoul_towers_build, _crown, _lines, _lobby, _loft (ROAD_ROOM 7.52 against 7.7), _raft, _roof_brace, _roof_seat (kit
    FAILs and a StopIteration at check_seat 599), _sky, seoul_tower_feet, gust_interior (face_shoe TypeError from
    GI.tie_shoes), roof_ribs, roof_skin, seoul_patch (Roof tag plan 128, got 113);
  - stadium walls (3): forks_geom, forks_land, line_runs;
  - club (4): laser_groups, seoul_room, stadium_render_breath, stadium_render_leds;
  - sky (1): drones.
- **Which turns:** regenerate on the fix's sha, then read `seoul_plan_diff.py <live stamp> <new> --chunks`. Skip a
  section that reads "no change" and has no constructor or Kit commit since its live sha.
- **Same rules:** the writer rule, the gates, the backups and one Play per delivery.
- **Roots by kind of fix:**
  - **A Kit look value** (a finish, glow or cyan, seal glyphs, joint spacing, lattice, the X screens): Towers only. Add
    Roof and Stadium if it moves a face the roof, forks, tie or rig read (the collar, fin, a pilaster, an outline near
    the drum); add Production if a pylon or laser clearance changes.
  - **GUST's junction polish:** Towers only, plus the numerics regeneration (through Rojo) if its show lines change.
  - **A grand lobby:** Towers always; Stadium if the joint passage or the concourse opening changes; Below if a lobby
    stair, the service lift or a raft slot moves; Site if the street door or its canopy moves a walk; District only if
    a walk leaves the site.
  - **Lifts at any heading:** Towers (the lift halls and LiftLobby rows); the lifts runtime (`studio/lifts`,
    `Kit.Lifts`) through Rojo at merge, with no place turn; Below if the service lift's slot turns.
  - **The terrace or the sky floors** (item 17's furnishing): Towers, plus Roof if a ledge end moves against
    TERRACE_HEADROOM.
  - **Show lines only:** Towers, then the movement-data procedure. The numerics go through Rojo; there is no Production
    turn unless the rig moves.
  - **A palette value** (frozen; needs the user's yes): every root using that entry. For the towers' own entries that is
    Towers only.
