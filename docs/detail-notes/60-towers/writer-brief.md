# Brief 60: the moonlight-writer brief (every turn, a1 to g)

b2's brief for the one `moonlight-writer` that runs every brief 60 turn in MOONLIGHT back to back: a1, a2, b, c, d, e,
f, g. It replaces `writer-brief-draft.md`, `writer-notes-stadium.md`, `writer-notes-production.md`, `turn-d-brief.md`
and `turn-g-brief.md`. Where those or `deploy.md` say to delete a backup after the gates, this brief governs: **keep
every backup**. b2 fills each `<...>` at release. Without the release line filled, stop.

## Release (b2 fills at release)

- **Released by the director:** "Released by the director 2026-11-11 after the Source-size check (1257/1257)".
- **Deployed:** main `37ce675ec`, the train `b2-60-train` merged, with the regeneration `05da309b8` and the
  Rig.Aims Highs (Out 74.114596, Wall 78.780701; laser_aim_windows 38 passed) in that same commit. SeoulPlan version `ea47fef26d93` (`grep -m1 'version = ' studio/context/SeoulPlan.luau`).
- **Plan diff:** `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b2/release/plan-diff.txt` (Site: `plan-diff-site.txt` from e23736d9; Below: `plan-diff-below.txt` from 25ce7c90c, same folder): `seoul_plan_diff.py ed27c03b 05da309b8 --chunks`, plus the Site and Below lines
  from their own live shas (`--section Site`, `--section Below`). The district: DistrictPlan.luau 3,238 lines changed (1,603 in, 1,637 out) and ContextPlan.luau 2 lines, 28eaa504 to 37ce675e; district total 108,166 parts, 584 lights (`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b2/release/district-counts.txt`) and region counts
  from `studio/context/tests/district_counts.py`.
- **Counts:** live (the place, read again at each turn's start) and kit (the regeneration's page rows; for Towers,
  Production and Site a lower bound, since Luau builds more, so the turn's own `Build5o.counts` on its kit decides).

  | Turn | Root | Live | Kit |
  |---|---|---|---|
  | a1 | `Workspace.DalbitDistrict` | 107,453 (confirm) | 108,166 (district_counts) |
  | a2 | `Workspace.DalbitContext` without its SkyGarden | read at the turn's start | the spawn result (the spawn result; it builds no garden) |
  | b | `DalbitSeoul.Site` | 17,716 (confirm) | 6,161 rows (5,627 at ed27c03b; Luau street pieces on top: about 18,250) |
  | c | `DalbitSeoul.Below` | 23,085 (confirm) | 23,685 |
  | d | `DalbitSeoul.Stadium` | 16,829 | 17,380 |
  | e | `DalbitSeoul.Towers` | 70,475 | 85,349 rows (Luau extras on top, if any) |
  | f | `DalbitSeoul.Roof` | 55,685 | 47,789 |
  | g | `DalbitSeoul.Production` | 11,728 | 11,710 rows (11,728 with Luau's 18, as live) |

  Part total: after = before + (kit - live), starting from 396,402 (count the place at a1's start) and carrying each
  turn's after into the next. Stop before applying on a breach of the cap (`docs/ops/rules.md` "The part cap", about
  500,000).

## Place and Studio rules

- MOONLIGHT only: placeId `104997607967276`, picked by placeId from `list_roblox_studios`, in Edit mode.
- Never change `HttpService.HttpEnabled`. Never load code over HTTP or from a local server: paste code into
  `execute_luau`.
- Short calls: each `execute_luau` runs a few seconds at most. Long work goes in `task.spawn`, chunked with
  `task.wait()`, and is polled by later short calls. No long `task.wait`.
- Never start, stop or touch Rojo. A one-shot `rojo sourcemap` to compare Source sizes is fine.
- No Play from the merge to the end of turn g. No captures. Never save, and never wait on a save.
- Never change Palette, Finish or Lighting.

## Read first

- `.claude/agents/moonlight-writer.md` (your role) and the ops files it lists, except where this brief overrides it.
- `Workspace.README`, by section only, never the whole file: the opening, sections 1 to 4, 17 and 33 (Seoul). Use the
  mirror `studio/Workspace.README.lua` on main.
- `docs/detail-notes/60-towers/deploy.md`: "The baseline", "The turns" (the rules that hold for each turn), and each
  turn's section as you reach it.
- `docs/ops/build.md`: "Seoul: swap only the chunks that differ" and "The district and the Sky Garden".
- Call shapes: `docs/detail-notes/60-towers/build5o-calls.md` ("Where the API differs" and "The API, verified"). It was
  written for TestPlace2 (placeId 72231162201649) at b2727d207. Use its shapes, not its place, and re-check a cited line
  if `git diff b2727d207 37ce675ec -- studio/context/Build5o.luau studio/context/SeoulBuild.luau
  studio/context/SeoulNames.luau studio/gates/locks.luau` prints anything. Note that `Build5o.swap` has no status call
  and runs in its caller, so wrap it in `task.spawn` with a `pcall` and poll it.

## Before turn a1

- **Rojo sync:** check that Rojo synced main `37ce675ec`. Compare the Source sizes of Kit, DistrictPlan, ContextPlan,
  every SeoulPlan page, `DalbitShared/SeoulShowPlan` and `studio/club/client/PreparedNumerics` against a one-shot
  `rojo sourcemap`. Read SeoulPlan's version from its Source text, not a cached `require`. If anything differs, stop and
  report.
- **The stamps:** read `BuildVersion_Site` and `BuildVersion_Below` on `Workspace.DalbitSeoul`. Map each to its commit
  with `git log --full-history --reverse --format=%h -S'version = "<value>"' origin/main --
  studio/context/SeoulPlan.luau`; `--full-history` is needed, or a version made on a side branch isn't found. Site is
  expected at d4f7db12a036, made by 088fdbdc8 and live from main e23736d9 (`docs/builders/b3.md`). Below read
  dd17f0bee30e on 2026-11-11 (a studio-reader), made by 25ce7c90c (brief 52 item 1), an ancestor of ed27c03b; no
  seoul_below* file changed between them. Since Below's commit isn't ed27c03b, run `python3 studio/context/seoul_plan_diff.py <its sha> 05da309b8 --section Below --chunks`
  yourself (offline, read-only) and add `git log --oneline <its sha>..ed27c03b -- studio/build studio/context` to turn
  c's expected diff: SeoulBelow, SeoulParts, SeoulRows, SeoulRowsRead, SeoulNames and Context commits.
- **No old backups:** check that ServerStorage holds no `DalbitDistrict_Pre5o`, `DalbitContext_Pre5o`,
  `DalbitSeoul_PreSeoul` or `SeoulGraft_60*`.

## Every turn (deploy.md "The turns")

**Keep, resolve, resume** (the user: "Don't abort and revert if issue, keep and resolve then resume"; moonlight-writer.md):
on any issue, pause and report. Keep every applied section and its backups, leave an unapplied kit where it is, and
never run `SeoulGraft.revert` or swap a backup back unless the user asks. b2 resolves the issue (through the director
when it needs a decision), and you resume from the pause. Every "stop" below means this pause.


1. **Live:** read the root's live count (and stamp, for Seoul) at the turn's start.
2. **Sibling build:** build from a fresh tree of `DalbitBuild` and `DalbitContext` clones, unparented. Use separate
   calls for the kit, the kit's rows (before the plan), `SeoulGraft.plan` (in `task.spawn`, polled, kept in `_G`), the
   live rows with `S.diff`, and `apply` (in `task.spawn`, polled). Count the kit with `Build5o.counts`: that is the kit
   count. Stop on any unanchored kit part, or on a cap breach in the part total.
3. **Expected diff:** the root's `--chunks` lines in the plan diff, plus the main commits listed under "The expected
   diff" below, plus the train's commits for that root (the regeneration ran on the merged train, so the root's plan-diff lines cover them). For Towers, Production and Site,
   what Luau builds beyond the rows shows only in the trial diff.
4. **Trial diff:** `plan.paths` and `S.diff(live, kit, false)` must both fit the expected diff. **Stop and report, with
   nothing applied,** on anything outside it, `plan.gapUnits`, `plan.refused`, a section that lists as one unit, or a
   script error. Don't improvise a fix on the live place.
5. **Swap:** `SeoulGraft.apply` (or the turn's swap route, below). For Seoul, use `stamp = sectionStamp(version)`.
6. **Gates:**
   - `result.equal` true;
   - `Build5o.counts(root)` equal to the kit's, with unanchored 0;
   - locks PASS with `_G.gateRoots = { root }` (one root or one Seoul section per call);
   - joints offline only (seoul_plan ALL PASS and the section's suites, on the train);
   - nothing stray in Workspace;
   - the console clean (no errors).
7. **Backups: keep them all** until the one Play after turn g passes: `SeoulGraft_60<turn>_<Section>`, plus
   `DalbitDistrict_Pre5o`, `DalbitContext_Pre5o` or `DalbitSeoul_PreSeoul` if a swap route made one. Don't delete one at
   any turn. Delete them only when b2 says the Play passed.
8. **Part total:** give before, live, kit and after. Go straight to the next turn.

## The turns

Each turn's route and expected changes are in deploy.md's turn sections. Only what this brief adds is written here.

- **a1. District** (`Workspace.DalbitDistrict`; the root is the first name of
  `Kit.Lifts.Floors[Kit.Lifts.STREET].lobby`):
  - **Route:** the chunk route, with no stamp. If the plan is refused, use `Build5o.swap("district", built)`, which
    makes backup `DalbitDistrict_Pre5o`.
  - **Expected:** deploy.md "a1", including the stale plate tile at the NE stair's head and the walks ending on bare
    plate at about x 1289 to 1297 until turn b.
  - **Main:** the boutique commits that `district_plan.py` reads arrive through the regeneration (see below).
  - **Backup:** `SeoulGraft_60a_District`.
- **a2. Bamboo Prism** (`Workspace.DalbitContext.Skyline["ESE-mid"]`):
  - **Route:** the whole-root swap: `Build5o.spawn("context", folder)`, polled, then `Build5o.swap("context", folder)`
    in `task.spawn`, polled. It carries the live SkyGarden across, so the SkyGarden is exempt from the diff. Backup
    `DalbitContext_Pre5o`; keep it (deploy.md's "then delete the backup" is overridden).
  - **Expected:** `Skyline/ESE-mid` and its chunks at the new centre (870, -920). 49d853f6e (FALL_Z) changes no model.
    Brief 52's 5 seats beyond the district's 178 may show here or in the garden; report where they are. Any other model
    in `S.diff(live, kit, true)` stops the turn.
- **b. Site:** label `60b_Site`. Expected: deploy.md "b". Site's pages show "no change" from e23736d9 to main, so this
  turn holds only the train's chunks.
- **c. Below:** label `60c_Below`. Expected: deploy.md "c", plus the range found before a1 if Below's stamp is older
  than ed27c03b.
- **d. Stadium** (from turn-d-brief and writer-notes-stadium): label `60d_Stadium`.
  - **Expected:** deploy.md "d": the drum's joint blocks with the collars (27.67 to 67, a lintel over the 0 to 26.67
    passage), the top cladding and wall cap cut round NEEDLE's fin and the towers' stone, the joint band bridged unbroken
    at 27 to 30, the slab cuts, the forks' and the tie's re-aimed end runs and shoes, and the tower-ring show runs going
    from 9 to 3.
  - **Train commits:**
    - 72784b1ff and 8ecc61641: the forks' tie reads the towers through one face seam;
    - 369059e92 and 8a74db352: the collar's joint block, opening and jambs;
    - be02ab3af: `seoul_stadium_wall_joints`;
    - 883dea3c0: the collar's white band, and the ring runs going from 9 to 3;
    - 06d53e89c: the ring beam's cap set off the towers' stone;
    - 0266a2844: the tie's end runs land by one rule;
    - c29199499: a placement guard, with no output of its own.
  - **Train Kit commits that move a Stadium value:** none beyond the Stadium lines of plan-diff.txt (its rows are its built parts).
- **e. Towers:** label `60e_Towers`.
  - **Route:** apply in slices of units, polled.
  - **Fallback:** on `plan.refused`, or if the section lists as one unit, stop and report. The director decides on
    `SeoulBuild.swap` (whole root, backup `DalbitSeoul_PreSeoul`). That swap brings every section to the train at once
    and folds f and g into this turn's expected list.
  - **Expected:** deploy.md "e".
- **f. Roof:** label `60f_Roof`. Apply in slices of units with `task.wait()` between (brief 59: 61 chunks, about 50k
  parts). Expected: deploy.md "f". Roof goes 55,685 to 47,789 (b3): about 4,300 parts are the fin holes round the kit
  towers (ribs 1,952, skin 2,025, deck 317), and the rest is the roof re-landing on the larger towers. Roof losing parts
  away from the three towers is unexpected: pause and report.
- **g. Production** (from turn-g-brief and writer-notes-production): label `60g_Production`.
  - **Expected:** Compound03 and Compound04 moved whole 5.6 outward (pad, plinth, fence, gate, pylon and fixtures,
    cabinets, riser), clear of NEEDLE's drum-side fin (b1-60-pylons 8acb2d58); lasers 040 and 043 with them; NEEDLE's
    rig columns 001 and 002 no longer exposed (b1-60-exposed 21b312a2). GUST's 005 and 006 and SKY GATE's 004 sit in
    pilasters that Towers builds, not this turn.
  - **Numerics last:** after the apply, compare `studio/club/client/PreparedNumerics` and `DalbitShared/SeoulShowPlan`
    in the place with the disk (Source sizes against a one-shot `rojo sourcemap`). If they differ, report it: the
    probe-file fix is the director's.

## Report

- At each turn's end, add one line to `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b2-60fold/docs/detail-notes/60-towers/turn-log.md` (untracked until b2 commits it): the turn, the root, the new stamp (Seoul), live, kit and after,
  the trial diff against the expected diff, each gate, the backup name, and the console.
- Your final message, at most twelve lines:
  - the new BuildVersion stamps;
  - the final place total;
  - the backups kept;
  - Below's and Site's stamp commits;
  - anything outside an expected diff, with its evidence;
  - where you stopped, if you stopped.
- Write records (sums) into b2's worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b2-60fold`. Don't commit.

## The expected diff (main commits since each root's live build)

Made from origin/main 20309cecb with `git log --no-merges --name-only <base>..origin/main -- studio/build studio/context`.
**Merges are covered by the end state:** `git diff --stat <base> origin/main` over each root's closure files (below)
shows only files explained here.
- Context, from 28fb4cd2: Kit, Plan, BuildNames, ContextPlan (FALL_Z, FALL_MARGIN) and DistrictPlan.
- District, from a22b513a: Kit, Plan and BuildNames (the engine lasers' names).
- Site, from e23736d9: Kit, Plan, BuildNames, the SeoulPlan root's version, and SeoulNames' podium Set names, which
  Site's modules don't use.
- The Seoul four, from ed27c03b: Kit only. The ranges nest: 28fb4cd2 < a22b513a < e23736d9 < ed27c03b. So each band
below applies to every root whose base is at or before its start. Rerun at release and add anything new. The train's own
commits come on top at the merge; b2 adds them per turn from the regeneration's chunk diff.

**Verdict rule.** A commit changes a root's built output only if it changes a file in that root's require closure:
- **Context:** Context, ContextPlan, CityScreens, DistrictPlan (lobby, LOBBIES, PLACES.D.base, REACH), Kit, KitPalette,
  BuildNames and Plan, plus the TaxiMotion script it clones in.
- **District:** the context's files plus District, StreetKit, Shophouse, Shops, Traffic, CarModel, DistrictSound,
  `Build/{Fitout,Furniture,Props,Hall,Core,Walls,Surfaces,Circulation,Moon,Stair,Facade}` and MoonPlan, plus the
  CarMotion and StreetSound scripts it clones in.
- **Seoul:** SeoulBuild, SeoulNames, SeoulParts, the section modules, SeoulShow, SeoulRows, SeoulRowsRead, SeoulTree,
  SeoulProductionSound, SeoulPlan and its pages, Context, `Build/Walls`, Kit, and for Site, StreetKit. Plus
  `studio/club/client/VenueNames`, which has had no commit since ed27c03b.

A commit to a `.py` generator or to `Catalogue.luau` changes nothing in the place until its `*Plan.luau` is regenerated,
so it "rides the regeneration": it shows in the train's chunk diff, not here. For Kit and Plan, I compared each base
with main per statement, ignoring comments and layout, and checked each changed key against the closure's reads. **No
Kit or Plan change since any base reaches a value these constructors read**:
- the Detail changes (FLASH_CAP/CALM_RATE, LASER_BAR_*, LASER_UNIT_*) are read only by the Building's Club;
- `Food.Models` gained card strings, and only `Models.Tablet` is read;
- `Sound.Assets` gained HypeCheer and was reformatted, with the same values;
- `Profile.Display` is unchanged;
- the Plan changes are ECLIPSE's CLUB_LASER* and PLAYER_W.

Some Kit lines are also read by the Python generators; their effect comes through the regeneration.

### Band 1: ed27c03b..main (34 commits). Applies to every root: Stadium, Towers, Roof, Production, Below (as listed), Site, District, Context

**No built output on any root:**
- **Kit, runtime only:**
  - 55b91e506: Food formatting;
  - 6c9ed2f4c: HypeCheer formatting;
  - 3488d7eed and 144c770b0: Roles, Profile and Food card strings;
  - 2e6e55111: TABLESIDE GRILL's Npc and Food values;
  - 347ec4f75: formatting;
  - 152e782ad: Sound.Assets.HypeCheer, read by no constructor;
  - ad7e6a26d, 2d15ac71d, 3692fc401, 618a1f3b7, 8e746e64d, 2f4d2912b and 9805de891: Store, MoonPanel, PhotoMode and
    Profile;
  - 90da315cf and c63bc8e25: VipBooths (script-only).
- **Catalogue plus Kit Profile:** 915064463, 68b427db0, d5e0cd1f8, 59a813552, 1f32e7a28 and 7948869ce. The Kit side
  is runtime. The Catalogue side reaches only `district_plan.py` (see below).
- **Catalogue only:**
  - c82518e12, 1e7140131, 93d88be3e and 944c6deef: formatting;
  - b4e6c37f6, 7dad1de0a, 4cd21f647, 28ea02ee2, ca8302d55 (also `tests/boutique.luau`) and 37a1a4d11: items and fitted
    fallbacks. For the Seoul roots and the context: none.
- **District, rides the regeneration (turn a1):** 94a240063 (district_plan counts sold boutique items from
  Catalogue.List), and any Catalogue commit above whose rows `district_plan.py` parses (Slots, List, the boutique flags,
  PartSlots' flair). Which ones change DistrictPlan shows only in a1's chunk diff, as boutique vitrine or display
  changes, together with m1's mb2-boutique.
- **ca0bc0ee6:** the Seoul scratch harness: no constructor, no page.

deploy.md's "lists three, none with built output" was written before brief 61's merges. Today's 34 add only the
runtime-only and regeneration-only commits above.

### Band 2: e23736d9..ed27c03b (125 commits). Applies to Site, District and Context (the Seoul four were built at ed27c03b)

- **Site: none.** `seoul_plan_diff.py e23736d9 origin/main --section Site --chunks` prints "Site: no change".
  - Root page regenerations (ed27c03b6, f99fd99e1, 8be1a44d6, 86769fa21, 65f39075f, f5ed0d081, db4efa9ad, 0950e37fd,
    f7b465eab, 8b2bed548, c3f18194a, f2940e397, 06db4db69, 5c145a334, 44d897bda) only move `Root.version` for Site.
  - 270b55aff and 7f346512d change SeoulTowers, SeoulShow and SeoulStadium, which Site doesn't require.
  - 44d897bda's SeoulNames additions are the podium's names.
  - 4723357e2, f63097e0e and 550a4646d (BuildNames and Plan, ECLIPSE lasers) are read only by the Building.
  - The other 105 commits touch only generators, tests or runtime Kit keys.
- **District: none.**
  - 4723357e2, f63097e0e and 550a4646d: Plan and BuildNames, ECLIPSE only, plus layout;
  - no District-closure file changed;
  - district_plan.py and Catalogue commits ride the regeneration.
- **Context: none.** The same three; no Context, ContextPlan, CityScreens or DistrictPlan commit.

### Band 3: a22b513a..e23736d9 (43 commits). Applies to District and Context

- **District: none.**
  - fbaf26780: Plan.PLAYER_W, read by no Luau constructor; its Site regeneration went live at e23736d9.
  - DistrictPlan.luau has no commit since a22b513a. It is stale (deploy.md "a1"); the train regenerates it.
  - The rest are generators, tests and runtime Kit keys.
- **Context: none.** The same.

### Band 4: 28fb4cd2..a22b513a (687 commits). Applies to the Context only

- **49d853f6e:** ContextPlan FALL_Z, a setting with no model.
- **DistrictPlan regenerations:** c464d0e84, 4465b69c7, 12b5842e0, 5c109b116, fc1fb8170, 236e1436e, 36928f8f0,
  7eabfe878 and bf2aca4dc. None for the context: the fields Context reads (`DETAIL_BUILDINGS.lobby`, `LOBBIES`,
  `PLACES.D.base`, `REACH`) are equal at 28fb4cd2 and main, apart from layout.
- **80ef1e100:** BuildNames; CityScreens' name is unchanged.
- **Kit:** Atmosphere (CityGlow unchanged), Detail (COPLANAR_SET and JOINT_ASPECT unchanged), Sound.Assets and TaxiHum
  (unchanged values), Lifts, Display and the rest are keys Context and CityScreens don't read.
- **The rest:** generators, tests, the Building and runtime.
- **So a2's expected diff is the prism alone,** plus whatever brief 52's 5 seats turn out to be.

## Playtest brief

For one fresh Sonnet `playtest` in MOONLIGHT (placeId 104997607967276) after turn g. It starts with
`/moonlight-playtest`, and item 1 is the console error gate. This is deploy.md's Play checklist, unchanged:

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
7. **Report:** PASS or FAIL per item, with raw console lines. Stop Play and leave Studio in Edit.
