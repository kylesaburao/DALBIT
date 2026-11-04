# Seoul 2100 MOONLIGHT turn (brief 42 answer 141): expected diff and merge list (draft)

Turn prep for b5. Read only from the repo; no Studio calls. Snapshot **2026-11-03 about 19:06 -0700**, origin/main
**798d00fc**. The branches are still moving (seoul-s5-int moved 53f2cf05 > f53e427c > f9fd56b6, site3 1e5391b2 >
3481f338 > b1b312fe and seoul-roof was pushed while this was being written), so rerun the refresh commands at the
final sha. The model is `docs/detail-notes/show-control/clubrig-buildturn-draft.md`. The part budget is a separate
file: `budget.md` beside this one, written by another agent. I didn't write or verify it, and my own cap estimate in section 6 doesn't use it.

## Refresh at the turn (read-only, repo root)
1. `git log --no-merges --oneline b954bcd0..origin/main -- studio/build studio/context`: empty now (Building).
2. `git log --no-merges --oneline 28fb4cd2..origin/main -- studio/context`: 3 now (49d853f6, 9da28a9c, bc70da96).
3. `git log --no-merges --oneline origin/main..<final train> -- studio/build studio/context/District.luau studio/context/DistrictPlan.luau studio/context/DistrictSound.luau studio/context/Shophouse.luau studio/context/district_plan.py`
4. D/R: `git log --diff-filter=DR --name-status --format=%h <final> --not origin/main` (0 now) and
   `git diff --name-status --diff-filter=DR origin/main <final>` (see section 5 for how to read it).
5. `git diff --stat b6f4d2de origin/main -- studio/snapshots`: empty now.

## 1. Last live build per root (MOONLIGHT)

| Live root | Built by | Last live main sha | Recorded in | Sums |
|---|---|---|---|---|
| `Workspace.Dalbit.Building` | ClubRig turn, brief 41 (b2's writer), 2026-11-02/03 | **b954bcd0** (merge of b1-41-full 53a9b038); trial diff empty | `docs/builders/b2.md` lines 87-89; DIRECTOR-HANDOFF "Brief 41 LANDED" | building.sums at b6f4d2de: 55740 / 198340303 (unchanged by that turn) |
| `Workspace.DalbitContext` (skyline, Dalbit's tower, air taxis: `Build5o.context`) | b6's turn (b6-cq), 2026-11-01 | **28fb4cd2** | `docs/builders/b6.md` "Live in MOONLIGHT"; sums commit b6f4d2de | context.sums 38757 / 841514173 (incl. the SkyGarden row) |
| `Workspace.DalbitContext.SkyGarden` (`Build5o.garden`) | b6's turn | **28fb4cd2** | b6.md; context.sums' SkyGarden row | in context.sums |
| `...SkyGarden.SkyCeiling` (model) | F13-04 context turn (b2's writer), 2026-11-01 | **8b07f90d** (pre-rewrite c72eb74f, per `docs/ops/history-rewrite-2026-11-commit-map.txt`) | commit b3076b7a (b2.md text then) and DIRECTOR-HANDOFF 2026-11-01 "rebuilt live" | **contradicted**: current b2.md:89 says F13-04 is still unbuilt. Open question Q1 |
| `Workspace.DalbitDistrict` (`Build5o.district`) | b6's turn | **28fb4cd2** | b6.md ("counts SAME"); s1.md "MOONLIGHT turn: expected diff notes" | no .sums (release-check 0.3) |
| `Workspace.FallenPartsDestroyHeight` (`Build5o.settings`) | ClubRig turn | b954bcd0: -2085 read back | b2.md:88, b3.md "Verified live" | n/a |
| `Workspace.DalbitSeoul` | **new**: not in MOONLIGHT | n/a | n/a | none yet: first rows at this turn |

## 2. Expected diff per root (origin/main since each root's last live build; non-merge)

**Building, since b954bcd0: 0 commits.** Nothing on main changes it. No candidate in section 3 touches
`studio/build/Build/*`, `BuildNames.luau` or `Snapshot.luau`. Their Kit changes are additive keys that no Build
constructor reads: a grep of `studio/build/Build` on s4-fold and b3-42 for
`Lifts.Towers|TowerFloors|ExtraTeleports|TeleportGroup|ShowCrowd|Seats.Roots|SeoulTowers.Finish` finds nothing.
**Not rebuilt; building.sums expected unchanged.**

**DalbitContext / SkyGarden / DalbitDistrict, since 28fb4cd2: 155 commits** (148 Kit.luau, 4 ClubRig.client, 1
init.luau, 1 BuildNames, 1 FALL_Z, 2 F13-04 files). Only three touch `studio/context`:

| Commit | Change | Built output |
|---|---|---|
| 49d853f6 | ContextPlan FALL_Z -2040 > -2085 | none; a place setting, already live (the ClubRig turn read back -2085) |
| 9da28a9c | F13-04: SkyCeilingQueue cloned beside the glow; glow strict | SkyCeiling model only: +SkyCeilingQueue ModuleScript, +ListSeparator/QueueModule attributes, the glow's source; no part, light or audio line. Live since 8b07f90d per b3076b7a (Q1) |
| bc70da96 | F13-04 assert StyLua, glow names SkySync | the same model, script only |

Kit (148 commits): I diffed the sections the context constructors read (Context, District, DistrictSound, Shophouse,
Shops, StreetKit, Traffic, SkyGarden, SkyGardenSound, SkyCeiling, Build5o):
- Atmosphere: only Staff, Banner and comment lines changed. DayNight, CityGlow and allDay are unchanged.
- Lifts: only HUD and Client values changed. Floors, STREET and GARDEN are unchanged (no `Floors|STREET|GARDEN|lobby` line in the diff).
- Sound: Placed* keys and the Hanmadang zone, labels, Party and stadium Assets keys were added. Assets' existing keys, TaxiHum, CarHum, Crossing and Outdoor are unchanged.
- Profile: save, limiter and toast keys changed. Profile.Display, which Shops reads, is unchanged.
- Motion and Display: comments, Hairline and the edge-box keys changed, and ButtonTransparency was removed. Shops reads only Kit.Display.Unit, through Profile.Display.Sign.
- Food.Table.TabletPlaceTag is unchanged.
- SkyArt: ListSeparator and QueueModule were added. These are F13-04's keys and the only Kit change a constructor reads.
- Detail, Light, Finish, Joint and STRUCTURAL have no section change. KitPalette only gained PlateBlack, which no context constructor reads.
- Confidence: I read the changed lines of each section the constructors use, not every one of the 148 commits.

So a rebuild from origin/main alone would change only the SkyCeiling model's scripts and attributes, and nothing at all
if Q1 resolves to "live". **Context and SkyGarden aren't rebuilt this turn:** no candidate touches Context.luau,
SkyGarden*, SkyCeiling* or ContextPlan beyond FALL_Z. context.sums is expected unchanged.

**DalbitDistrict: rebuilt this turn.** main contributes nothing since 28fb4cd2; the district diff comes from the seoul
line (section 3, "district" and the district_plan commits under "site"). The expected change comes from
`docs/builders/s1.md` "MOONLIGHT turn: expected diff notes" (offline mock on site3 5c109b11: 104,463 parts / 501 lights
become 108,712 / 585):
- STREETS go from 11 to 14: +HG, HE, HY (Hanmadang-gil, its T at x 1219). BV's rect runs to 1389.
- NODES go from 20 to 23: +BVxHG (a signalled T: 3 stops, 3 zebras, 4 poles, 2 cabinets), +HExHG and +HExHY. BVxEE becomes a 3-way: its NE pole becomes an SE pole, the NW pole gains an arm, and a new ped pole is added.
- MEDIANS go from 6 to 8, BLOCKS from 11 to 31 and SIDEWALKS from 46 to 66. Plates go from 15 to 27, with main's #13 and #14 split round the Seoul holes, plus 6 Block_* regions.
- The edge-row lots #702-704 merge into one lot, and Edge_E starts at -162.
- Furniture changes only at x >= 968: lamps +85 (one removed at 978.3, -198), trees +20, benches +5, bins +6, bollards +12, lanterns +9.
- Everything stays east of Saebyeok-gil (the keep fix, seoul-s1-keep 4465b69c and 12b5842e). Nothing west of x 954 changes except BVxEE's own items.
- Code: District.luau, Shophouse.luau and DistrictSound.luau change through 36928f8f (the furniture band and joints run to their true ends), 12b5842e and 4465b69c (keep: the extension leaves the district as main, and the sound points keep main's spread). The audio lines west of x 954 are expected to be unchanged.
- The writer's trial diff must match this list. Any other district line is a stop. The numbers are from site3 5c109b11, so recount on the final train.

**DalbitSeoul: a new root, swapped in by `Build5o.swap("seoul", ...)` (SeoulBuild.swap).** Its section models
(SeoulNames.Models) are Site, Stadium, Production, Towers, Below and Roof, built in that order. Expected sizes:
- Site about 20.9k;
- Stadium about 9.3k;
- Production about 10.7k;
- Towers about 56.5k (s4-fold);
- Below about 21.3k;
- Roof still to be measured.

That's about 119k plus the roof, against TestPlace5 build 4's 81,297. None of these has a prior sums row, so the trial
diff is all adds. Seoul's gates are the locks, joints (offline), anchoring and a count per section.

## 3. The seoul line (everything not on main)

Totals:
- **origin/seoul 3a8ba67c** has 143 non-merge commits not on main.
- **seoul-train 66ada1d9** (b5, local only) has 201 non-merge commits not on main. It contains origin/seoul and b954bcd0, and lacks 55 of main's commits.
- The union with the pending candidates is 325 commits.

The appendix lists every commit, one line each. Tags: [seoul] means on origin/seoul, [train] on the train only,
[pending] on neither.

| Area (owner) | Commits (seoul / train-only / pending) | Section model / root | Branches (tip) | State |
|---|---|---|---|---|
| core (b5) | 20 / 5 / 2 | the DalbitSeoul root; Build5o's `seoul` kind; SeoulRows/Names/Parts/Build; Roof registered (b0e4fd72) | origin/seoul 3a8ba67c; seoul-s1-roof 6987c85b (in train) | on train |
| site (b5) | 8 / 13 / 4 | `Site` | seoul-s1-site3 3ae8ba77 in train; its tail b1b312fe (band 0252ba79, 1e5391b2's opening door face, lsplit, geom tests) is pending | tail pending |
| district (b5) | 0 / 3 / 0 (plus the district_plan commits under site) | **the DalbitDistrict rebuild** | 36928f8f, 12b5842e, 4465b69c (keep) on the train; DistrictPlan regenerated on the train | on train |
| stadium (b1) | 23 / 12 / 5 | `Stadium` | seoul-s2-cand d6dce0e4 (joint, split, s3-sound, s3-main) in train; seoul-s2-heads2 8929f004 (drops the PROVISIONAL stand-ins, needs Below); seoul-s2-slab 3fa42952 | 2 pending |
| production (b1) | 22 / 14 / 1 | `Production` (+ SeoulManifest, SeoulLookData, Kit.ShowVenues.hanmadang, dormant) | seoul-s3-main ead077e5 + seoul-s3-guard 6fc5a2f9 in train | on train; the roof's truss trim and ring re-hang not started (s3.md item 1) |
| towers (b3 shells, b4 interiors) | 27 / 6 / 21 | `Towers` (Needle, Gust, SkyGate; lobbies, terraces, sky floors, pod) | **s4-fold 4cdb1032** (s4-v2int + s4-loft 058d1bc7 + fsplit + raftslot + readme + checks); still to fold: s4-recess 19293b72, s4-windows 8cd53b06, s4-terracedoor 16b34c22, s4-lobbyfix fecc0541, s4-pod 200d23b3, s4-terrace 2331c51b, s4-roofseat 124dbe81 | pending; s4-fold carries b3-42's crowd, lights, lifts, teleport and readme |
| below (b2) | 0 / 0 / 57 | `Below` (+ SeoulPlanBelow, pages 1-3) | **seoul-s5-int f9fd56b6** (v2 fe92b987 + spiral + csplit + seoul-s5 export/ltype + answers + kittest) | pending |
| roof (b1, b3, b1-dryroof) | 0 / 0 / 5 | `Roof` (the train has `Roof = {}`) | **seoul-roof 45a6592f**: the contract plus **five stub modules** (ribs, skin, edges, spines, checks); s4-roofseat 124dbe81 (shoes, lit slot); b1-dryroof 360d3dd8 | **not built yet**; answer 141 gates the turn on it |
| runtime/Kit | 7 / 0 / 19 | none (runtime) | b3-42 00e2cfd1 (section 4) and the Kit lines on seoul (SeoulTowers.Finish, Seats.Roots) | see section 4 |
| gate baseline | 11 / 0 / 1 | none | new files at 0, downward only (77b48922 on b3-42) | conflicts with main (section 5) |

Against main, the train changes these non-Seoul files:
- the district rebuild's: `Build5o.luau`, `District.luau`, `DistrictPlan.luau`, `DistrictSound.luau`, `Shophouse.luau` and `district_plan.py`;
- `Kit.luau`, +22 lines: Kit.SeoulTowers.Finish, which only the Seoul constructors read, and DalbitSeoul in Kit.Seats.Roots, which only the runtime SeatPrompts reads.

## 4. Held items that ride this turn

| Item | Branch / sha | Files | studio/build? | Notes |
|---|---|---|---|---|
| b3-42 (lifts, sound, CityLights over DalbitSeoul.Towers, per-venue STAFF CROWD rows, teleports) | b3-42 **00e2cfd1** (local and origin) | studio/lifts (LiftBanks, LiftTowers, LiftTowerRows, LiftFields, SeoulBanks, clients), studio/sky (CityLights/CityRoots, SkyTeleports, SkyVenueCrowd, the panel rows), Kit.luau, README, code_quality_baseline.json, b3.md | Kit.luau, additive only: Lifts.Towers, TowerFloors (+Terrace), ExtraTeleports, TeleportGroup(s), ShowCrowd. No Build or context constructor reads them. | Most of it already rides inside s4-fold. Its delta over s4-fold is 706b10fa (the -0 fix), 5855d5c5 (typing) and 77b48922 (a downward rebaseline). It's 425 commits behind main. Merging it into main conflicts in `code_quality_baseline.json` (take the lower count per entry) and `studio/sky/tests/staff.luau`. b3.md: the CROWD and teleport rows are **held for a Play run** (Q3) |
| b1-dryroof (answer 129: no rain under the roof) | b1-dryroof **360d3dd8** (origin), main + 1 commit | studio/sky/client/DryZone.luau (new), StreetRain.client, WeatherConfig, SkyNames, tests/dryzone.luau, README | no | Runtime only. It reads the roof's published dry zone (seoul-roof's `dry_zone`, SeoulNames.Roof.Client), so it lands with the roof. "Play before main" applies |
| SeoulManifest in `studio/club/tests/show/venues.luau` MANIFESTS | **on no branch**: the map holds only EclipseManifest on the train, s4-fold, s5-int and seoul-roof | the test file only | no | hanmadang stays dormant (Kit.ShowVenues.hanmadang), so the turn's output is unaffected. Missing for going live: Crowd.Looks, Geometry, Runner flags, ArriveRate/LeaveRate, Djs.Lane/Step/Count (s3.md). Q4 |
| The stadium show's reach to the roof (answer 140) and rig beams 001/003 dropped (137) | on no branch I found (s3.md items 1-2; s4-checks' DROPPED_BEAMS pending flag) | seoul_production_rig.py, Kit's per-venue heads | Kit per-venue values, if any | must be on the train before the turn |
| README section 33 (33.1 SITE still to write) and README 23 "Counts" | land with seoul | studio/Workspace.README.lua | no | s1.md item 4 |
| Arrival270 centring (s5 item 3b) | a scratchpad patch, not on a branch | seoul_below | no | s5.md |

## 5. What merges to main at the turn

**Merge order** (already on the train: s3-main, s2-cand, s3-guard, s1-site3 3ae8ba77, s1-roof):
1. The site3 tail b1b312fe (band, door face, lsplit). It merges into the train cleanly (merge-tree).
2. seoul-s5-int f9fd56b6. Its conflicts are the generated files only (SeoulPlan, SeoulPlanSite, SeoulShowPlan), plus `seoul_plan.py` and `tests/seoul_plan_check.py`.
3. s4-fold plus its folds (recess, windows, terracedoor, lobbyfix, pod, terrace, roofseat), through b3. Its conflicts are real: seoul_production.py, seoul_production_checks.py, seoul_show_runs.py and their tests, production.md, DECISIONS, b3.md and sky/tests/staff.luau.
4. b3-42 00e2cfd1, with the baseline and staff.luau conflicts above.
5. seoul-s2-heads2 8929f004 (needs Below), then seoul-s2-slab 3fa42952.
6. seoul-roof 45a6592f once built (+ s3's truss trim), then b1-dryroof 360d3dd8.
7. Merge origin/main. The train is 55 commits behind; the only conflict now is docs/builders/s1.md.
8. Regenerate SeoulPlan and DistrictPlan, run the full suite and the gate (lower counts only), and repeat the D/R check.
9. Build the whole project in TestPlace5 (the trial), then run the MOONLIGHT turn.

The ref that reaches main is the final train. Every branch above enters it, never main directly.

**D/R (Rojo):**
- **None.** No candidate's own commits delete or rename anything: `git log --diff-filter=DR --name-status <cand> --not origin/main` is empty for all 16 candidates, and the three-dot diff `origin/main...<cand>` is 0 for every one.
- The two-dot counts (`git diff --diff-filter=DR origin/main <cand>`: 202 on the stale bases, 199 on s4-*, 143 on s4i-tp4, 3 on the train, seoul-roof and heads2) are main-ahead artefacts. They're files main added that the branch hasn't merged yet (studio/club/client 75, studio/club/tests 67, the eclipse-cues docs and so on), not deletes.
- No new symlinks: none of the train's added files is mode 120000, so SeoulShowPlan.luau and SeoulManifest.luau are real files and sync on a running serve.
- The train's 3 are docs only: docs/builders/s4-interiors.md, docs/detail-notes/seoul/below.md and docs/reviews/41-show-control-review.md. They go away at step 7.
- **The one live risk:** a regeneration that writes fewer `SeoulPlan<Section>N.luau` pages than the last deletes a page file under a Rojo path. main has no Seoul files today, so on main every Seoul file is an add, and the Roof pages will be adds too. Compare the page list before and after each regeneration, and again once the train is on main.

**Local-only branches** (no origin ref; the push rule): seoul-train, s4-fold, seoul-s5-int, s4-recess, s4-roofseat,
s4-windows, s4-terracedoor, seoul-s1-band, seoul-s1-keep, s4-v2int, s4i-tp4 and seoul-s3-main. s4-pod is local 200d23b3
against origin d44be40b. There are also detached scratchpad worktrees: roofint c79d58d2 (seoul-roof + s4-loft) and
train/pc-20261103-185448 e6ce02ac (train + seoul-s5-v2).

## 6. For the writer's brief
- Kinds: `district` and `seoul` only. Run `Build5o.settings()` and read back -2085.
- **Part cap: about 500,000** (rules.md, the user, 2026-11-02). `.claude/agents/moonlight-writer.md:32` still says
  "about 250,000", which would stop the turn (Q2). The cap sum must add DalbitSeoul to the three roots release-check
  0.6 lists. Estimate: 196,893 (b6's turn) + about 4.2k (district) + about 119k (Seoul without the roof) = about 320k
  plus the roof.
- Building and context: compare the snapshot rows only (building.sums and context.sums unchanged); no rebuild.
- Then record the README 23 Counts and the first Seoul rows.

## Open questions (for the director)
- **Q1 Is SkyCeiling's F13-04 live?** b3076b7a and the 2026-11-01 handoff say it was rebuilt from 8b07f90d; b2.md:89
  (2026-11-03) says it's unbuilt. It only matters if the context root is rebuilt. A one-line studio-reader check for
  SkyCeilingQueue under the SkyCeiling model would settle it.
- **Q2 Part cap text:** the writer agent says 250k and rules.md says 500k. Either the brief overrides it or the agent
  file gets fixed.
- **Q3 b3-42's held CROWD and teleport rows:** does the planned Play run (the TestPlace5 whole build) release them, or
  do they stay held?
- **Q4 Does hanmadang stay dormant at this turn?** If the venue goes live, SeoulManifest goes into MANIFESTS, and the
  Kit fields need the user's answers first.
- **Q5 The roof** is a contract with stubs. s3's truss trim (answers 120 and 139) and answer 140's fixture reach aren't
  on any branch. The turn waits on all three.

---
# Appendix: every seoul-line commit not on main, by area
(Classified by the files each commit touches. Priority: roof > below > towers > production > stadium > site >
district > core > runtime/Kit > gate baseline > other > docs. Subjects are cut at 120 characters.)

### core: 27 (on seoul 20, train-only 5, pending 2)
- c3f9c31d [pending] SeoulPlan regenerated after band, the yard link and the joint follow-up; seoul_plan keeps lua_key from its Luau writer (
- a97ff92a [pending] seoul_plan: a section may type top-level tables (luau_types): its module exports the type and writes the table through a
- 1997b094 [train] seoul_plan: split the Luau writer into seoul_plan_luau.py (serialisation, headers, paging, outputs); the core re-exports
- 6987c85b [train] seoul core tests: literal stand-in plans (seoul_core at 0 own diagnostics), StyLua; SeoulRows names SeoulRoof
- b0e4fd72 [train] seoul core: register the sixth section, Roof (seoul_roof, SeoulRoof), built last after Below; tests and README
- ca36a739 [train] SeoulPlan regenerated: Root.landmarks at the towers' footprint area centroids (GUST 1504.6, 138.5; SKY GATE 1492.5, -559
- 3a8ba67c [seoul] seoul_plan: run every section() before any checks(), so checks see every section's tables
- 45a00e89 [train] seoul_plan: run every section() before any checks(), so checks see every section's tables
- 119edae6 [seoul] SeoulPlan regenerated with the sky floors (trial 2 for TestPlace6)
- 149b4f9e [seoul] SeoulPlan regenerated on seoul ee84fe55 + seoul-s3-rows b15b0873 + seoul-s3-entry 725d1ee0 (python3 studio/context/seoul
- e2a00a7e [seoul] SeoulPlan regenerated with the Towers section (frame, lobbies, galleries, foundations, facade tables) for TestPlace6's t
- d17c4fb1 [seoul] seoul_plan: the district interface's docstring says which way the loading runs (brief 42, s1's implementer)
- 68adafc3 [seoul] seoul_rows: ATTR_RUN, TAG_FIXTURE, TAG_RIG mirrors of VenueNames, with a test that the mirrors match
- d9334d04 [seoul] Seoul rows: yields by count across models (Root.chunk writes), a beam transparency column (brief 42, s1's decisions)
- 523648b7 [seoul] Seoul rows test: the section holds only its model and model-0 parts (brief 42, s1's implementer)
- 67a1cc61 [seoul] Seoul rows: the Luau builder's offline test (every key, the transform against seoul_rows.py's composition, bad rows), ro
- d2620cf9 [seoul] SeoulNames: ShowDomain and ShowSample attributes (answer 63)
- 10266446 [seoul] Seoul rows: all-number encoding (Strings, ModelAttrs, ModelTags, 0/1 booleans, attribute kinds), seoul_rows.reader, tone
- e71f1372 [seoul] Seoul rows: SeoulRows (the builder) and SeoulRowsRead (the checked reader), Rows names, Walls in the kit, the mock's rot
- 59728ebe [seoul] SeoulPlan regenerated on seoul 3f9a7964 merged into seoul-s3 (python3 studio/context/seoul_plan.py)
- 49471bb1 [seoul] seoul_plan: SeoulShowPlan exports its generated type SeoulShowPlan (brief 42, s1)
- c8abb5c8 [seoul] Build5o: the seoul kind (Seoul 2100 build, spawn, status and swap through SeoulBuild)
- 43446d7b [seoul] Seoul part rows: RowWriter.member (a part from a to b, yaw and pitch by the transform) and parts_in, with tests and rows
- 448698ed [seoul] Seoul plan core: ctx.rows(), the shared part-row writer
- b8ef1529 [seoul] Seoul part rows: RowWriter with the sections' signatures (model and finish keyword-only, light's rng), cyl and ball corn
- 15292688 [seoul] Seoul part rows: seoul_rows.py (the row writer, corners and bounds by the builder's transform), its suite, and rows.md (
- 98576028 [seoul] Brief 42: the Seoul plan core (s1's implementer)

### site: 25 (on seoul 8, train-only 13, pending 4)
- 544d097e [pending] seoul_landscape_geom_test: tests for lower_spans and nearest_in (normal, edge and empty cases, values by hand), so the c
- 1e5391b2 [pending] seoul_site: a plate opening's own door face (s5's) wins over OPENING_DOORS, which names the face only for an opening tha
- 0252ba79 [pending] seoul_landscape_geom: band_xrange counts the band's edges (a vertex on one, a side along one); band_overlap_xrange (None
- 8b3d1bbd [train] seoul_site_test: drive the fallback ramp with no TruckRamp opening, and a synthetic TruckRamp's setback PASS and FAIL (n
- 4226c09f [train] Site: the yard's link to NEEDLE's south walk derives from its walks and the yard (straight north, or east then north); a
- 6ec67eb8 [train] seoul_site: the south tower's bounds named south (SKY GATE since answer 109), the docstring names seoul_landscape.genera
- ed6185ff [train] seoul_landscape: drop the uncalled tables() and checks(); the docstring names what seoul_site calls (b5 implementer)
- edd7c15e [pending] seoul_landscape_geom_test: a dedicated offline test of every public geom helper (41, 290 checks): normal cases, degenera
- 5c109b11 [train] SeoulPlan and DistrictPlan regenerated on answer 112's slide (s4-loft d3d1949a): Hanmadang-gil's T at x 1219 (sidewalk b
- de9aed26 [train] seoul_landscape: standalone main() runs seoul_site's Site section and checks; stand_in removed (b5 implementer)
- 595d7f08 [train] Site: Hanmadang-gil's last leg and the yard derive from s5's TruckRamp (head point when given, else its long side; FAIL 
- 76862b98 [train] SeoulPlanSite regenerated: the north promenade runs to over NEEDLE's area centroid (Site rows 5873 to 5901, pieces 321 t
- b56d758e [train] North promenade runs to over the east tower's area centroid (Site.east_name, Site.east_x from seoul_plan.side_tower and 
- 2db3475f [train] Landmarks at each tower's footprint area centroid (seoul_plan.tower_centre; side_tower uses it too); geom poly_centroid;
- fc1fb817 [train] Site on s4's swapped concave footprints (e8e5a928): reflex corners lap the next face's walk or kerb a layer up; SeoulPla
- 165552d6 [train] Site picks towers by position (seoul_plan.side_tower, answer 109); footprints may be concave (simple CCW, validated; geo
- 236e1436 [train] Site on the towers' v2 footprints: plate cut adds each tower's bounding rect, plaza courses fitted to the towers under a
- 19d80086 [seoul] Seoul footprints protocol: ctx.footprints() (seoul_towers' or the archive's), check 3 rules, the T, south leg, yard, pro
- fd83e321 [seoul] Merge the Seoul site (plaza, grounds, yard, service heads) into seoul-s1; plan regenerated with Production
- 23ddcdd6 [seoul] Seoul site: the yard's service head over s5's yard stair north of the yard's north-west corner, doors on any face, long 
- b1f5da62 [seoul] Seoul site wired into seoul_site: the landscape adapter, the north grounds' paths, heads over s5's stairs, the totem wit
- 8250621e [seoul] Seoul site: s5's ramp trench and shaft heads kerbed, the north-east head over s5's service stair, the goods lift's landi
- 7eabfe87 [seoul] Brief 42: Hanmadang-gil's last leg on s5's truck ramp axis, the yard beside it (s1's implementer)
- 951ff4a1 [seoul] Seoul site at street level: seoul_landscape (plaza, entry, exits, grounds, yard, service heads), SeoulSite, its offline 
- bf2aca4d [seoul] Brief 42: the boulevard's extension, the service road (route A2) and the plate cut (s1's implementer)

### district: 3 (on seoul 0, train-only 3, pending 0)
- 4465b69c [train] Brief 42 keep: the east edge sidewalk's street sound spreads over its main extent (SIDEWALK_SPREADS), keeping the points
- 12b5842e [train] Brief 42 keep: the extension leaves the district as main (b5)
- 36928f8f [train] Seoul district polish: site walks' furniture band and joints run to their true ends (cut only at a built fillet: BVxEE's

### stadium: 40 (on seoul 23, train-only 12, pending 5)
- 66ada1d9 [train] Seoul train: regenerate SeoulPlan and SeoulShowPlan after s3-guard, s1-site3 and s1-roof (Roof = {}); DistrictPlan uncha
- 3fa42952 [pending] Seoul stadium lobby cut, b5's review: the floor leaves a fill's strips lower than Kit.Detail.COPLANAR_SET open and count
- 8929f004 [pending] Seoul stadium walk check: another section's rows inside a deck head's outline are its own (peer_inside: s5's lift head s
- 97d1f908 [pending] Seoul stadium: s5's seoul_below.stadium_heads is required; the PROVISIONAL wells, arrival well and deck openings and the
- 314c4caf [pending] Seoul stadium: tower_lobbies reads s4's one lobby API, design_lobby(ctx, name) per TOWER_NAMES name (PROVISIONAL without
- d0f12a94 [pending] Seoul stadium: the concourse slab stops at each tower lobby's outline (answer 113 item 4): tower_lobbies from s4's desig
- b5e9a5ab [train] Seoul stadium: the inner wall and the walk check in their own modules (s2 open item 5; pure refactor, output byte-identi
- e42e63e4 [train] Seoul stadium entrances: the checks entry's docstring says the checks module rebuilds (docstring only)
- 357558b1 [train] Seoul stadium: the entrances' checks split into seoul_stadium_entrances_checks.py (seoul_stadium_entrances.checks delega
- 69cb00e5 [train] Seoul stadium joints: towers placed by their data (answer 109), the tower check on s4's ring outline and crescent, the f
- b7944ac8 [train] Seoul stadium test: fake_heads' arrival well is s5's centred one (x 1456.6..1490.1, y -206.0..-194.0, step-off (1456.6, 
- c58e312a [train] Seoul stadium: the walkability check counts every other section's part rows that ctx.tables holds at check time (Product
- 84e9a732 [train] Seoul stadium: the arrival lobby's walnut slat ceiling (d2's settlement)
- 0d69f4d0 [train] Seoul stadium (brief 42 answer 80, option d): the inner wall opens at each concourse well over the head's arc plus a 12-
- 2fbef24c [train] Seoul stadium: the risers only from s3's seoul_production.riser_boxes (the production_shaft stand-in gone; an absent mod
- 6275741b [train] SeoulPlan regenerated (python3 studio/context/seoul_plan.py): the Stadium's StageRecord openings carry the stair's piece
- 22caab30 [train] s2: stadium openings from seoul_below.stadium_heads when present (wells, arrival, deck lift and spiral pieces with step-
- 620b8ee0 [seoul] s2: seoul_stadium_entrances: the arrival canopy's back laid on the glazing's outer facets, a piece per facet at Kit.Deta
- 84f48dec [seoul] s2: floor reads the entrances' public wall_radius
- 4af69819 [seoul] s2: seoul_stadium_entrances: glazing-line members per facet inside the drum's spans and under the arch, parked stacks in
- f41ee518 [seoul] s2: SeoulStadium, the stadium's section constructor (SeoulRows.build over SeoulPlan.Stadium, typed as SeoulParts.Section
- d61627b9 [seoul] s2: answer 64: the 12 columns on the exits' axes omitted (each exit one clear 5 m opening), checked against the archive
- aa3cee04 [seoul] s2: seoul_stadium_drum: the checks split into seoul_stadium_drum_checks (drum.checks delegates); arch_underside(deg) for
- ffcb2ec6 [seoul] s2: seoul_stadium_floor: inlays, nosings, trims and guards rest on the slab (none sunk in), bands cut back to the joints
- 58db2a2b [seoul] s2: seoul_stadium_drum: the finned drum (glazing line with partial bays at the openings, 480 fins, the lit foot band and
- 1d6f162d [seoul] s2: seoul_stadium: the interpenetration check (seoul_stadium_checks.solids, separating axes over box and wedge parts, PE
- efcea9e1 [seoul] s2: seoul_stadium_floor: the drainage channel's slot down the grate's middle; the part count printed against its aim, no
- 233a54a8 [seoul] s2: seoul_stadium_floor: the slab (audience BlackStone per sector, the channel's grate, the brass edge, the concourse St
- 79d29319 [seoul] s2: seoul_stadium_entrances: the gallery ends' frames and doors carry house ids (the entry routes are operations')
- 80cdb3eb [seoul] s2: seoul_stadium_entrances: the three gallery ends, the arrival portal with its canopy and lit lobby, the twelve exits,
- a5d733df [seoul] s2: seoul_stadium_stage: the inner leaf's component constant named for its value
- 17f52890 [seoul] s2: seoul_stadium_stage: the DJ platform (base, deck with trimmed openings and the stair guard, parapet with its brass c
- 4b463e56 [seoul] s2: facade: the stage lift and service pit are s5's, out of s2's coverage set
- 28a9a8ed [seoul] s2: seoul_stadium: a module's build must return a dict
- 0db43169 [seoul] s2: seoul_stadium facade (section, peer_openings, interfaces, omitted) and the cross-module checks (coverage, budgets, c
- 4f16bd05 [seoul] s2: seoul_stadium_parts: slab, ring and prism extrude seoul_stadium_geom pieces into box and wedge rows, with its offlin
- 4a3fe15d [seoul] s2: seoul_stadium_geom: holes may cross the region's edges and overlap (strips cut at edge crossings, spans less the hol
- b2f93c2b [seoul] s2: dims: the opening frame and the parapet's inner face
- a1c26dc9 [seoul] s2: seoul_stadium_geom: strip fill of an annulus with convex holes into trapezoids, box and right-triangle pieces, ring 
- 5965aa02 [seoul] s2: seoul_stadium_dims, the stadium shell's shared values and peer interfaces

### production: 37 (on seoul 22, train-only 14, pending 1)
- 6fc5a2f9 [train] Riser well closure test on all eight real compounds: open side is the riser's -u wall at the well's full width, hatch pl
- d6dce0e4 [train] Seoul stadium: the PROVISIONAL arrival stand-in matches s5's arrival head (seoul_below.stadium_heads on seoul-s5-v2 fe92
- 28d54110 [train] SeoulProduction builds the stadium's music zone (SeoulProductionSound, the trial's no-cast form, reading through SeoulRo
- 2e5296c0 [pending] Seoul show runs: the venue's run contract (seoul_show_runs: TOWER_RUNS, validate, venue_checks) and the rig's clearance 
- ead077e5 [train] SeoulPlan regenerated on seoul-s3-main (main + monitors + swap)
- 0c35424a [train] Riser well guard per answer 111: touching upright bars, posts and top rail flush on one plane, no kick lip; hatch plate 
- e0412918 [train] Spots.Entrances reads s2's joint entrance records after the grand ones (ENTRANCE_KIND Joint); placeholders only while ne
- 90020ac3 [train] Split the riser fit out of seoul_production.py into seoul_production_risers.py (the file passed the about-1,000-line spl
- 7c8a2520 [train] Compound plinths and pads in the archive's real size order (SIZE_YX_ROLES); risers square to their compound, notched in 
- 6afc38d3 [train] Seoul show runs: SKY GATE's frame_edge count 2 (answer 110: .001 the boulevard mouth, .002 the stadium mouth, both rings
- eca9c59a [train] Riser wells per answer 108: -u access side open (s5's ladder), hatch hinged on +u as the barrier, house-height guards wi
- 9e6aab62 [train] Seoul production: the four perimeter monitors in the stair wells move along their ring to the nearest clear angle (seoul
- ab724cd6 [train] Seoul stadium: the three joints where the towers stand against the drum (brief 42 answers 88 to 91, 99, 105 to 107)
- 0a6607ba [seoul] Seoul show runs: the venue's run contract (seoul_show_runs: TOWER_RUNS, validate, venue_checks) and the rig's clearance 
- 841ea497 [seoul] Pylon ladders climbable (answer 7): the climbing line inside, landing and cap openings, rungs and handhold stiles to the
- 5a9dcd7e [seoul] SeoulProduction: call SeoulShow.rows(tables) with no cast; drop the unused SeoulRowsRead require (brief 42, s3)
- 7797fe46 [seoul] SeoulShow.rows takes unknown and narrows it (a writable table set); SeoulRowsRead exports lookup
- 76633136 [seoul] SeoulPlan regenerated on seoul fc106139 + seoul-s3-rows be42705f + seoul-s3-entry (python3 studio/context/seoul_plan.py;
- be42705f [seoul] Seoul production strips: the rings' Tower white underside lines broken round every hung mount, LIT_CLEAR each side (seou
- d6ca00bb [seoul] seoul_production_real: SeoulProduction built offline on the real generated Production (parts, models, gates, rig marks, 
- 8eec4f18 [seoul] Seoul production strips (brief 42, answer 63): Tower white on the megacolumns' corners and under every ring piece (the r
- c8b86772 [seoul] seoul_plan: SeoulPlan split into one generated module per non-empty section (SeoulPlanSite, SeoulPlanProduction, ...), a
- 725d1ee0 [seoul] SeoulProduction: the Production section's constructor (SeoulRows over a clone, the show's marks through SeoulShow's row 
- b15b0873 [seoul] Seoul production rows (s3's decisions): ring heads and ring lasers at full archive size, their Position lowered on the d
- a0782c1f [seoul] SeoulShow: the row form (rows(tables): partRun, modelRun, modelRig on an encoded set before SeoulRows.build), tested aga
- 9833ced7 [seoul] Seoul production rows: the compounds, rig, DJ stands and fixtures wired into Production on one writer (seoul_production_
- 29960d23 [seoul] SeoulShow: the show rig's and fixture runs' VenueNames marks in one Luau helper (VenueNames through SeoulKit); seoul_row
- aa360f63 [seoul] Seoul production compounds: the riser hatch propped open beside a kick-plate lip so the well stays open, guards' reason 
- 57a9a147 [seoul] Seoul production rig: ring bands stop short of the corners so neighbours' inner edges meet without a coplanar overlap; t
- 85bb3997 [seoul] Seoul production compounds: the eight compounds as part rows (ground round the riser well, hatch, fence, swing gate, cab
- 3ee9b024 [seoul] Seoul production rig: the overhead rig's structure as part rows (footings, megacolumns with base plates, anchors, stiffe
- 0d098a1a [seoul] Seoul production: checks and client in their own scripts, client points as {x, y, z}, s2's interface keys, risers to s5'
- 58d36c6a [train] SeoulProductionSound: Kit.Sound.Placed's roll-off is required; the test builds on Kit's row too
- 9299a0d3 [seoul] Seoul production fixtures: the show rig and every fixture model as part rows (heads with Pan and Tilt pivots, lasers cli
- 8651d219 [seoul] Seoul production section: compounds, rig, fixtures, sound points and spots from the archive (brief 42, s3)
- f15c870b [train] SeoulProductionSound: the stadium's music zone, one player feeding 18 emitters (brief 42)
- 64cb70b7 [seoul] SeoulManifest: the stadium's moving heads as the show core's manifest, from SeoulShowPlan (brief 42), with its offline t

### towers: 54 (on seoul 27, train-only 6, pending 21)
- 19293b72 [pending] Towers: facade recesses (answers 117, 118, 137): the glass steps in behind s3's exposed rig members (NEEDLE's columns 00
- fecc0541 [pending] Towers lobby: the slid placement's fixes, on b3's fold (4cdb1032): the design checks skip a section that has not run wit
- 2331c51b [pending] WIP Towers terrace step (from b3's implementer, uncommitted at hand-over): seoul_towers_terrace.py, lobby and lift chang
- d44be40b [pending] Towers: SKY GATE's pod (a) the core offset no longer recurses (lift_layout(centre=...); DESIGN_CORE_OFFSET[SkyGate] from
- 8cd53b06 [pending] Towers facade windows: a module's FacadeWindows {towerKey: [{facets, z0, z1}]} leave the facade rule's panels to the mod
- af056aa9 [pending] Towers lobby: the slid placement's fixes: every slab cut COLUMN_GAP (Kit.Detail.JOINT) round each rig column it meets, t
- ef841a10 [pending] Towers: the facade rule's windows (ported from s4-collar 6c742115's facade change): an optional per-tower list of facets
- 4cdb1032 [pending] s4-fold: SeoulPlan regenerated after the slide (answer 112), the frame split, the raft slots and the venue checks; Tower
- d2e30395 [pending] Towers venue checks (brief 42, s4): seoul_towers.checks ends with seoul_towers_venue_checks
- 058d1bc7 [train] Towers: answer 112's joint: the opening stays exit to exit on the drum's gallery axis (answer 91), the slid tower's face
- c5dda1aa [pending] Towers iteration 2 integrated: SeoulPlan regenerated with SOURCE design (trial 3's shells, lines and crowns, the design 
- 77715280 [pending] Split seoul_towers_sky.py into sibling modules (values, geom, pod, floor, shell, bar, lounge); the file stays the facade
- 3077add6 [pending] Towers: answer 100's raft slots: seoul_towers_raft cuts each raft by seoul_below.raft_slots (each slot's z0..z1 overlap 
- d3d1949a [train] Towers: answer 112's slide: GUST and SKY GATE turn PAD_SLIDE (8 studs of arc on their unslid radius) round the drum away
- d65a05c4 [pending] Split seoul_towers_frame.py into sibling modules (values, geom, writer, needle, aperture, checks); the file stays the fa
- 437bb616 [pending] Towers sky floors for design towers (answers 52, 67, 79, 82, 84): NEEDLE's floor in its crown's clear-glass room (needle
- b55e47ed [pending] Towers: design lobby on the swapped pads (answer 109) against s3's rig_envelopes, self-collisions fixed and swept
- 603b7744 [pending] Towers iteration 2 trial 3: the crowns (merge s4-crown; one ArchDomains list and one Show for frame, lines and crown run
- 755cc095 [pending] Towers: the design lobby (answers 87-91, 96-100): one floor from the foot ring to s2's seam, the ring's glass, s2's fins
- e8e5a928 [train] Towers: GUST and SKY GATE swap pads (answer 109): PADS, shapes measured on their own spots and turned onto the pad, join
- 1ff429b6 [pending] Towers' crowns: seoul_towers_crown (NEEDLE's stepped glass point and mast, GUST's stepped top and outline run, SKY GATE'
- 61adc66b [pending] Towers iteration 2 shells-only trial for TestPlace3: SeoulPlan regenerated with the design lofts (Needle 12,880, Gust 18
- aa588c41 [pending] WIP towers iteration 2 shells-only trial: SOURCE design, frame/lobby/sky build archive towers only (seoul_towers.archive
- e872eca4 [pending] Seoul towers: lit lines for design towers (seoul_towers_lines: NEEDLE's 4 ribbons with node plates, GUST's 4 corner and 
- 507b7968 [train] Towers iteration 2 placement: the user's shapes (answers 93-95), each design tower against the drum on its bearing (answ
- 0d89a897 [train] Towers' lofts: seoul_towers_loft (archive and design sources, the user's iteration-2 specs from answers 69 and 81-83, SO
- df5d8814 [train] Seoul towers frame: own node levels and vertex lines, apart from the loft's rings (brief 42 iteration 2 groundwork)
- 6113a0ff [seoul] SeoulPlan regenerated with ead38577's lift rows (s4-merge candidate)
- ead38577 [seoul] Seoul lift rows for b3: storey (answer 67), depth, framed, bayWidth, panelD, the path's one form documented; the lobby's
- 59f7b685 [seoul] Seoul towers sky: imports from seoul_towers_layout and seoul_towers_lift directly; the lobby's cove and core_skin at the
- ab35502c [seoul] Seoul towers: split seoul_towers.py into the facade, the galleries and the shared values (seoul_towers re-exports their 
- cf1662c6 [seoul] Seoul lobby: M_LIFT, PATH_ROOT and FRONT_CLEAR importable from the lobby (the sky reads them there)
- c8e455b0 [seoul] Seoul lobby split: seoul_towers_layout (shared values, names, geometry, the lobby plan, the rows reader), seoul_towers_l
- c39b27aa [seoul] Seoul towers sky checks: the pod's height from pod_box (the frame no longer has POD_Z0, POD_Z1)
- 0c380c0c [seoul] Seoul towers facade: a floor line inside a clear band gets no slab edge or spandrel (base's rule)
- 1840a7c4 [seoul] Seoul towers: s5's heads in the podium galleries (floor cut round the stairs and shafts, house guards and landing trims,
- 0b30427f [seoul] Seoul towers frame: the aperture's cross axis is the lintel's local Z (strips, plates and the slot's frame across it); t
- 08b29e62 [seoul] Seoul towers sky floors: NEEDLE and GUST decks in clear bands, SKY GATE's glass pod, lift landings over the ground's, ga
- fa5b4423 [seoul] Seoul towers facade: group and limits from Facade.detail, people in the bays between mullions and panel ends clear of th
- 3b40c556 [seoul] Seoul towers: lit panel ends clear of the mitred facet edges (per-corner margin on both panel lines) and its check
- d04f4bce [seoul] Seoul towers: galleries end on the drum's facets, Lifts merged per tower and floor, Facade detail group and limits, peop
- f533d89f [seoul] SeoulTowers: show lines marked through SeoulShow's row form (kit.VenueNames), ShowDomain and ShowSample through the merg
- c65c64e0 [seoul] Seoul towers frame: header wrap
- da906a79 [seoul] Seoul towers frame: checks read the encoded rows through seoul_rows.reader; NEEDLE's top at 3,500 (a 100-stud point, the
- a5d21441 [seoul] SeoulTowers: SeoulRows as a typed sibling require (RowBuilder its build's type)
- 7351667b [seoul] Seoul lobby: Kit.Lifts.Display's gap read from its own table, GLOW_SLOTS from Kit.LiftHall
- 19fe7f91 [seoul] Seoul towers: SeoulTowers (the Towers constructor: reads the encoded section, merges the facade rows and the show lines'
- ac08ea5a [seoul] Seoul towers: the ground lobbies (glazing with the gallery junction and the street entrance, floor, ceiling and cove, th
- 424a2b7f [seoul] Seoul towers frame: a girdle's run id names its ring
- 920ce13f [seoul] Seoul towers frame: the show's lit lines (answer 63): ArchDomains per run, ShowLines per strip, stable run ids and strip
- e4060b1d [seoul] Seoul towers: the megaframes (NEEDLE's diagrid, GUST's helical columns and braces, SKY GATE's columns and X-braces, gird
- dd8ef194 [seoul] Seoul towers: house role prefixes per towers module
- 2ff4beb1 [seoul] Seoul towers: the Towers section (tower records, envelope, facade contract and count, foundations, podium galleries, che
- 452352cc [seoul] Seoul towers: geometry helpers over s1's row writer (member, triangle, axes, house ids) and their suite

### below: 57 (on seoul 0, train-only 0, pending 57)
- 48b2daf7 [pending] Brief 42 s5: regenerate SeoulPlan after merging answers2, the csplit head and kittest (--check ALL PASS)
- 2d793b6a [pending] Brief 42 s5 (phase 1b): Below types LiftFields (luau_types, seoul_below_lifts.LIFT_FIELDS_TYPE beside lift_fields), so S
- 659070a8 [pending] Brief 42 s5: a sign into an arc reads through its chords (Chord.joined from the mitres; Names takes chords()'s map and s
- 934aa892 [pending] Brief 42 s5: the stage lift's deck stop is flush: its architrave lines a reveal cut round the door in the landing wall (
- f863d8e8 [pending] seoul_below_kit_test: header run line without -I so run_suites discovers it
- c308c89e [pending] Brief 42 s5 (answers 133, 134): the dock's two bays in a hall DOCK_LEN = BAYS * BAY_W + 2 * DOCK_END (46) long, its step
- 0c84b736 [pending] Brief 42 s5 (phase 1a): write the Below records in one uniform shape (seoul_below_export: every list's records carry the
- 9a9d737d [pending] Brief 42 s5: below-street warnings read '<module>: WARN <msg>' (corridor _warn, stores warn(msg, who), dock passes its o
- e6e14ef3 [pending] Brief 42 s5: split seoul_below_corridor.py (1,167 lines) into the facade (802), seoul_below_corridor_base (231: named va
- 4af52d9a [pending] Brief 42 s5: one name per below-street room (answers 116, 135): seoul_below_signs holds ROOM_SIGNS and WAYFINDING, the c
- b02bc85b [pending] Brief 42 s5: regenerate SeoulPlan after the flight guards' clip fix (c6679a00)
- c6679a00 [pending] Brief 42 s5: a flight guard clipped at its head stops with its cap rail's top on the head
- c14b5cc5 [pending] Brief 42 s5: regenerate SeoulPlan after the stage spiral stops under s2's deck (97a51bea)
- 97a51bea [pending] Brief 42 s5: the stage spiral stops under s2's deck
- fe92b987 [pending] Brief 42 s5 v2: a room no tower gallery holds moves beside the arrival spur D first; the archive layout unchanged
- ccb4f893 [pending] Brief 42 s5 v2: the slot from where its band meets the footprint, rooms short of their gallery's slot with their walls o
- 08776303 [pending] Brief 42 s5: the archive fallback's pads take the plinth's size as (along y, along x) swapped to the layout's (w, d), as
- 864125dd [pending] Brief 42 s5: regenerate SeoulPlan after merging origin/seoul (3a8ba67c) and the uniform opening signs
- 3bdb2e0a [pending] Brief 42 s5: every corridor opening carries a sign record (empty where the corridor's names choose), one record shape in
- c07c06b2 [pending] Brief 42 s5: the integration's warnings: a plate (sign {ko, en}) over every room door whose name names no destination an
- 8401a24d [pending] Brief 42 s5 v2 (WIP before merging seoul-s5): raft slots (seoul_below_slots: each gallery on into its tower's raft slot,
- 780ff45a [pending] Brief 42 s5: the TruckRamp's rect back to x 1998..2022, y -489.6..-297.6: the ramp slopes 1:8 from the yard to the dock 
- 839a618b [pending] Brief 42 s5: one owner per junction, no cross-module overlap: galleries start open on the pit's and hub's outer face (ri
- 22b80780 [pending] Brief 42 s5: merge fixes: the goods lift past the dock hall's podium-stair end (its door wall in the hall's end wall, a 
- 8de67e76 [pending] Brief 42 s5: one wall between neighbours: room_shell's slabs and v walls stop at an omitted side's face (another element
- 2c5cb23c [pending] Brief 42 s5: B's and C's service lift shafts declared podium crossings (agreed with s4; re-placed under answer 88), prin
- c7a762e7 [pending] Brief 42 s5: split seoul_below_plant (1,214 lines) into its facade, the room planner (seoul_below_plant_layout) and the 
- 53d0ac1c [pending] Brief 42 s5: seoul_below_structure, the Structure records no space builds (the perimeter footing's segments and lintels,
- bb452429 [pending] Brief 42 s5: SeoulBelow.luau, the Below section's constructor over SeoulRows.build, and its mock test on the real SeoulP
- fc625faf [pending] Brief 42 s5: plain floats in the layout's searches (numpy's reached the plan's records); regenerate SeoulPlan
- 8766d6f1 [pending] Brief 42 s5: regenerate SeoulPlan (Below's layout records, fit-out rows and LiftFields; the Site's kerbs round the new p
- 73452c83 [pending] Brief 42 s5: the whole section's checks (rooms built once, cross-module solid overlaps by a spatial hash and the kit's o
- 45364080 [pending] Brief 42 s5: the gaps: plant fits the L1 substation and comms room (deep storage is the stores'), seoul_below_pit (the p
- ddf3899f [pending] Brief 42 s5: wire the fit-out into the Below section (one writer, every module, rows beside the layout records, LiftFiel
- 60796748 [pending] Brief 42 s5: seoul_below_crew split into pieces and plan (no change to its rows)
- f1398502 [pending] Brief 42 s5: kit fix-up (reader-based reads, flush toned bands, one Luau reader, glow option, racking, exit words, telep
- 26de72b2 [pending] Brief 42 s5: split seoul_below.py into the entry over base, routes, layout and checks (check output identical)
- 11da9e8e [pending] Brief 42 s5: seoul_below.py the ramp on the service road's axis (TruckRamp), the deck spiral's convex pieces
- 89467ae6 [pending] Brief 42 s5: seoul_below.py stadium_heads(ctx), s2's slab cuts and step-offs, the one source of its Heads
- 9ad5fe05 [pending] Brief 42 s5: seoul_below.py layout and checks (step A)
- 0c6e26c1 [pending] Brief 42 s5: seoul_below_crew warns when no room has a crew kind; the WC asserts its room's height
- f06c976a [pending] Brief 42 s5: seoul_below_crew tidy (named sizes, docstring, downlight rings off the glow channels' plane)
- fa4f763e [pending] Brief 42 s5: seoul_below_crew.py, the crew rooms' fit-out, and its offline test
- 3f919e6a [pending] Brief 42 s5: plant rooms, every size a named constant
- 3752a218 [pending] Brief 42 s5: seoul_below_stair test checks each stair's parts inside its well's envelope
- 3060f59b [pending] Brief 42 s5: the ramp's wall lights on the plan's slope run; WALKABLE's comment says what it is
- 0a0cb86d [pending] Brief 42 s5: seoul_below_stair (spiral, switchbacks, straight stairs, the stage pit) and its offline test
- bba04216 [pending] Brief 42 s5: the plant level's rooms (seoul_below_plant.py) and their offline test
- 5d7d14f5 [pending] Brief 42 s5: seoul_below_stores_test's header reflowed
- d15676a2 [pending] Brief 42 s5: seoul_below_stores_test's header wrapped to the line length
- 6a1ad368 [pending] Brief 42 s5: seoul_below_stores (stores, workshop) and seoul_below_dock (dock hall, bays, truck, ramp) with their suite
- 6fa58928 [pending] Brief 42 s5: corridor cuts kept increasing, blades kept inside the corridor; the test groups proud-course contacts and p
- f04e8561 [pending] Brief 42 s5: seoul_below_corridor.py, the corridors and riser wells, and its offline test
- 2a710ef2 [pending] Brief 42 s5 lifts: a lobby's landing wall in its walls' Charcoal
- 46e37bf9 [pending] Brief 42 s5: the five lifts below the street (shafts, landings, the deck's glass head) and LiftFields in b3's Tower shap
- 6be0e624 [pending] Brief 42 s5: seoul_below_kit room sides documented
- f9fa9b9a [pending] Brief 42 s5: seoul_below_kit.py, the shared below-street helpers

### roof: 5 (on seoul 0, train-only 0, pending 5)
- 45a6592f [pending] Seoul roof contract (brief 42 answers 119-131, 137-139): seoul_roof facade (roof_springs, roof_edge, roof_envelopes, spi
- 124dbe81 [pending] Towers roof seat checks: a shoe is checked against every other Towers row, the other shoes included
- f2d9a9c5 [pending] Towers: the roof seat (answer 127): a bronze steel shoe under each of the roof's springs and a lit glass slot along its 
- 360d3dd8 [pending] Sky: rain stops under the Seoul roof's dry zone (brief 42 answer 129)
- 7cf20f08 [pending] Towers: the roof seat's first step (answer 127): SLOT_W and face_band(ctx, tower, z0, z1) for b1's roof (the design towe

### runtime/Kit: 26 (on seoul 7, train-only 0, pending 19)
- 706b10fa [pending] LiftRead: a ride's counter never shows -0, and below the street shows only the ride's stops (nearer one); GroundN publis
- 39644be5 [pending] LiftTowerRows: the optional Terrace stop (brief 42 answer 104) and the rows' bayWidth for the plate's clearance; Kit.Lif
- 0532b0c1 [pending] LiftTowerRows, liftfields: name s4's lifts_row file, seoul_towers_lift.py
- e59b2439 [pending] LiftTowerRows: read a row's optional depth, framed and panelD, and a path with or without Workspace
- 61e52998 [pending] LiftTowerRows: type the frozen field tables and the row checks, 0 analyze diagnostics
- 5855d5c5 [pending] LiftTowerRows: type the frozen field tables and the row checks, 0 analyze diagnostics
- 8d0a7a14 [pending] Sky.server: its header names SkyTeleports for the Seoul teleport targets
- d6315f11 [pending] Brief 42 answers 6, 10, 19, 26 and 49: the three Seoul towers' lift banks from s4's rows (LiftTowerRows); Kit reads no S
- bfaa42fd [seoul] Tower white: the towers' megaframe edges and the stadium rig's strips (Kit comment, README)
- 188322ba [pending] Brief 42 answers 44, 59 to 61: the five lifts below the street into Kit.Lifts.Towers from SeoulPlan.Below.LiftFields (Li
- 08951f2a [seoul] README and KitPalette note: LED white is ECLIPSE's and the stadium's (brief 42 answer 63, d2's settlement)
- bfd63151 [seoul] Kit.SeoulTowers.Finish.LiftDoor (Kit.Finish.LiftDoorDark by name); Tower white lines are show fixtures (answer 63) in Ki
- f0983b4b [pending] README: brief 42's lift banks, placed sound zones, venue crowd rows, teleport groups, city light roots
- 8efe6b79 [seoul] SeatPrompts header: the Seoul development among the seat roots (comment only)
- d95479a5 [seoul] s4: Kit.SeoulTowers.Finish.TowerWhite (brief 42 answer 54), DalbitSeoul in Kit.Seats.Roots, README palette and Neon exce
- ef9fbedb [pending] LiftHud: header names the chip's figure
- e839e3e8 [pending] Lifts clients: per-bank figures and floor groups (LiftRead.floorTables, counter); tower tests (towers.luau, towerrun.py)
- 64d1aa26 [pending] Brief 42 answers 49, 61: STAFF TELEPORT groups (Moonlight, Seoul towers, below) from Kit.Lifts.ExtraTeleports, empty for
- b4827fb2 [pending] CityLights: an absent root is silent (the director); warn only for a lit part in no tower model
- e7476001 [pending] CityLights: leave out, with a warning, a root whose names SkySync lacks
- f76ba230 [pending] CityLights: light the Seoul towers too (brief 42); CityRoots finds each root without waiting
- 8c7623e6 [pending] STAFF panel: a CROWD row per show venue and the stadium's own event (brief 42 answers 34, 37, 49, 50)
- 9687346a [pending] Lifts: per-bank floors, doors and look; LiftBanks (bank start) out of Lifts; LiftTowers data, validator and tower banks 
- ff14018f [seoul] SeatPrompts header: the Seoul development among the seat roots (comment only)
- 39932d19 [seoul] s4: Kit.SeoulTowers.Finish.TowerWhite (brief 42 answer 54), DalbitSeoul in Kit.Seats.Roots, README palette and Neon exce
- 3ca18a4c [pending] Kit.ShowCrowd and VenueCrowdRules: the show venues' crowd settings, levels and own events (brief 42 answers 34, 36, 37, 

### gate-baseline: 12 (on seoul 11, train-only 0, pending 1)
- 77b48922 [pending] Gate: downward rebaseline (RATCHET DOWN ONLY): Kit literals 2 to 0; the new lift, sky and sound files at 0
- 672547e2 [seoul] Code-quality baseline: SeoulSite and its plan modules at 0
- f53844ab [seoul] Code-quality baseline: the towers' new files at 0
- 6bf0ee18 [seoul] Code-quality baseline: SeoulPlanProduction1 and 2 at 0 (new generated pages)
- fc106139 [seoul] Code-quality baseline: the stadium's plan modules at 0
- 862b43b9 [seoul] Code-quality baseline: SeoulPlanSite and SeoulPlanProduction at 0
- 02d5067b [seoul] Code-quality baseline: SeoulStadium at 0 (new file, RATCHET DOWN ONLY)
- 8ddb4fcb [seoul] Code-quality baseline: SeoulShow at 0
- 7fe9a77b [seoul] Code-quality baseline: DistrictPlan stylua hunks 222 to 0 (ratchet down)
- dceabd67 [seoul] Code-quality baseline: SeoulRows and SeoulRowsRead at 0
- 3f9a7964 [seoul] Code-quality baseline: Build5o stylua hunks 5 to 4 (ratchet down)
- 07cf63c8 [seoul] Code-quality baseline: the Seoul core's new files at 0

### other: 1 (on seoul 1, train-only 0, pending 0)
- d9a68bbd [seoul] s2: seoul_ctx_stub (s1's announced ctx and rows v3, offline stand-in) and the area file

### docs: 38 (on seoul 24, train-only 5, pending 9)
- cb4e9d67 [pending] Brief 42 s5: README 33.5's Exports: StaffSpots per level as built, the plate openings' extra fields on plate_openings(ct
- 4d980479 [pending] Brief 42 s5: README 33.5's Lifts lines wrapped under 80; docs only
- 5b2200b8 [pending] Brief 42 s5: README section 33.5 BELOW, the technical levels (files, tree, stage, galleries, risers, stairs, lobbies, se
- dd1e3032 [train] README 33: Axis gives the towers' landmarks (GUST north, SKY GATE south, answers 109 and 112) and the archive's span as 
- 0f5b99a5 [train] README 33: District block on answer 112's slide (T at x 1219, west of SKY GATE; plates by rule); the east leg's line, la
- a571ac64 [pending] README 33.4 TOWERS (s4) after 33.3, and DECISIONS brief 42: tower lock cases, answer 113, answer 112's slide direction (
- 62a58c6a [train] README 33.1: the ramp's WARN or FAIL only when it is short of the setback
- 7e950437 [train] README 33.1 SITE (s1): the Site, its district-facing block, Hanmadang-gil, the yard, the landscape, the plate cuts, chec
- feb7798d [seoul] s1: area file: builds 3 and 4, footprints in flight
- 64b08a9f [seoul] README 33.3: the Seoul 2100 production (s3, brief 42)
- f20c35b3 [train] README 33.2 STADIUM: the stadium shell's subsection (floor, drum, concourse, entrances, exits, DJ platform, sources, int
- 6d428df9 [pending] README: the Seoul lift banks and their teleports join at server start from the Seoul plan
- f1caeee8 [seoul] s1: area file: builds 1 and 2, seoul fc106139
- 81cd917d [seoul] s4 area file: state
- 0b8d6ff4 [seoul] README section 33: the Seoul 2100 development; section 23 streets (brief 42)
- c195a3a1 [seoul] s4 area file: queue
- 0d1567f1 [seoul] s1: expected-diff notes for the district side
- a907aaa7 [seoul] s4 area file: queue
- 165df07a [seoul] s2.md: modules done, in flight, open items
- 504167f1 [seoul] s4 area file: queued fixes
- 274922ec [pending] Brief 42 s5: area file, fit-out progress
- 7c7a66b3 [pending] b3.md: the band logging needs a full re-run; b3-42-reg needs the sound runtime first
- e1db82e5 [pending] b3.md: state at the overlapped replacement (brief 41 item 19, brief 42 liaison)
- f9189486 [seoul] s4: area file, design facts and open questions
- f7afff2d [seoul] s3.md: done and queued
- 8e13c453 [seoul] Seoul production contract: SoundPoints and the stadium's AudioPlayer
- 294edf73 [seoul] s2.md: TestPlace7, the core merge
- 970e6e0e [seoul] s1: area file, step 1 done
- ca034292 [seoul] s1: area file
- e9d85445 [seoul] Seoul production contract: heads' mount yaw, sector zones (C's findings)
- d0bafc38 [seoul] s4: area file, design facts and open questions
- 1ee2563c [pending] Brief 42 s5: area file, interfaces agreed with s1, s3, s4
- dcff49ff [seoul] s3.md: three implementers in flight
- 53777901 [seoul] Seoul production contract: the client data shape, the riser faces
- 04defe14 [seoul] Seoul production contract: b1's and b4's answers, SeoulShowPlan, the riser, the Kit entry
- 513bb0fc [seoul] s3.md: contract, d2's answers, waiting on the core
- 252c7d72 [seoul] Seoul production contract (s3): SeoulPlan.Production tables, built tree, manifest
- b9d3c43c [seoul] s3.md: worktree and branch, design in flight

