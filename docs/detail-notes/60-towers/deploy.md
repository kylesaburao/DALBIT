# Brief 60: the deployment pack (turns a to g, rehearsal, Play checklist, reupdate path)

Owner b2. The train is one branch off main, `b2-60-train`. On its sha the pack runs: one regeneration, the full suite and
the gate once, a rehearsal in TestPlace2, one Play, then MOONLIGHT turns a to g back to back. Each turn is one
`moonlight-writer` released by the director. Read with `docs/prompts/60-tower-redesign.md` ("The order", "Expedited",
"Corrections and later answers"), `docs/ops/build.md` ("Seoul: swap only the chunks that differ", "The district and the
Sky Garden"), `.claude/agents/moonlight-writer.md` and README 33. Every `<filled at ...>` is written into this file on the
train before the rehearsal, using the command named next to it.

## The baseline (live today)

- Main ed27c03b is the last live Seoul build (brief 59 items 4 and 5). Its plan version is f85c90af14d0, and it is the
  stamp on Stadium, Towers, Roof and Production.
- Live parts: Stadium 16,829, Towers 70,475, Roof 55,685, Production 11,728. The place total is 396,402, and the cap is
  about 500,000 (`docs/ops/rules.md` "The part cap").
- Site and Below: read `BuildVersion_Site` and `BuildVersion_Below` on `Workspace.DalbitSeoul`. Map each to its commit
  with `git log --reverse --format=%h -S'version = "<value>"' -- studio/context/SeoulPlan.luau`.
- The district's last live build is brief 52 (a22b513a). No district constructor has changed since.
- The context has no stamp. The last context swap on record is b6's (Context 38,757 parts, `DIRECTOR-HANDOFF-history.md`).
- Since ed27c03b, `git log --oneline ed27c03b..origin/main -- studio/context studio/build` lists three commits. None has
  built output on these roots:
  - ca0bc0ee6 is the Seoul scratch harness (`seoul_scratch.py` and its tests; no constructor, no page);
  - 90da315cf and c63bc8e25 are brief 61's `Kit.VipBooths`: script-only ("no Build reads it"), for the Building's ECLIPSE
    booths, not these roots.
- Rerun that `git log` at each turn. Anything new on main joins that turn's expected diff.

## The regeneration (once, on the train's sha)

1. The Rojo folder check (`docs/ops/rojo.md` "Rojo quirks") on `origin/main..b2-60-train` prints nothing.
2. `cd studio/context && python3 context_plan.py ContextPlan.luau` writes ContextPlan, with the Bamboo Prism's slot
   ESE-mid moved to centre (910, -880).
3. `python3 studio/context/seoul_plan.py` writes every SeoulPlan page (Site, Stadium, Production, Towers, Below, Roof),
   plus `DalbitShared/SeoulShowPlan.luau` and SeoulNames. It must end ALL PASS.
4. `python3 studio/context/district_plan.py studio/context/DistrictPlan.luau` writes DistrictPlan and must end
   `checks PASS`.
   - It includes m1's boutique, mb2-boutique 92df498f8 (brief 61 item 53: `district_plan.py`, `tests/boutique.luau`).
   - The boutique's district change rides this regeneration; its own regenerated `.luau` is not taken.
5. The movement-data procedure (`docs/detail-notes/45-precomputed-shows/README.md`): `generate_numerics.py --plain`,
   then `--check --plain` PASS. The tower-ring runs go from 9 to 3; the new tower roles are eave_line and chamfer_line.
6. The full suite and the gate, once, in the background with a log.
7. Fill the numbers:
   - **The chunk diff:** `python3 studio/context/seoul_plan_diff.py ed27c03b <train> --chunks > <scratch>/plan-diff.txt`.
     For Site and Below, use their own live commits as the old sha (`--section Site` or `--section Below`).
   - **Page rows per section:**
     `python3 -c "import sys; sys.path.insert(0,'studio/context'); from seoul_plan_diff import PlanStore; s=PlanStore();
     [print(n, len(s.section('<sha>', n).rows)) for n in s.sections('<sha>')]"`.
     - At ed27c03b it printed Below 23,085, Production 11,710, Roof 55,685, Site 5,627, Stadium 16,829, Towers 23,830.
     - Rows equal built parts for Stadium and Roof.
     - Towers and Production add parts built in Luau, so their built counts come from the rehearsal's `Build5o.counts`.
   - **The district:** `git diff --stat origin/main <train> -- studio/context/DistrictPlan.luau`, and region counts from
     `python3 studio/context/tests/district_counts.py`.

## The turns (MOONLIGHT, placeId 104997607967276; one writer at a time, back to back)

These rules hold for every turn:

- **Before turn a:** the train merges to main. Then check that Rojo synced it, by comparing Source sizes with a one-shot
  `rojo sourcemap`. A range that deletes and adds files in one folder can leave changes behind ("Rojo quirks").
- **Build fresh:** build from a fresh tree of `DalbitBuild` and `DalbitContext` clones. Read SeoulPlan's version from
  its Source, not a cached `require`: brief 59 found a cached one still returned the old version.
- **Call shape (brief 59's):** each `execute_luau` call runs a few seconds at most. Separate calls for the kit
  (unparented), the kit's rows (before apply), `SeoulGraft.plan` (in `task.spawn`, polled), the live rows and `S.diff`,
  and `apply` (in `task.spawn`, polled).
- **Expected diff:** the root's `--chunks` lines in plan-diff.txt, plus every constructor or Kit commit on main since the
  root's live sha. For Towers and Production, add what Luau builds beyond the rows, from the rehearsal's trial diff.
  `plan.paths` and the trial diff must both fit it.
- **Gates:** `result.equal` true (the fingerprint equal after the swap); `Build5o.counts(root)` equal to the kit's, with
  unanchored 0; locks PASS with `_G.gateRoots = { root }`; joints offline only (seoul_plan ALL PASS and the section's
  suites on the train); nothing stray in Workspace; the console clean.
- **Backups:** `SeoulGraft_60<turn>_<Section>`. The writer deletes it once that turn's gates pass; there is no save gate.
- **Part total:** after = before + (kit count - live count of the root). Start from 396,402 and carry each turn's
  "after" into the next. Stop on a cap breach.
- **No Play in MOONLIGHT from the merge to the end of turn g.** The lifts and the show read the new Kit and numerics by
  Rojo, but the geometry they expect isn't all live until g.

**a. District (b2): `Workspace.DalbitDistrict`, then the skyline in `Workspace.DalbitContext`.** One turn, since both
derive from the moved prism slot.
- **a1. The district.** The root is the first name of `Kit.Lifts.Floors[Kit.Lifts.STREET].lobby`.
  - **Route:** the chunk route. `Build5o.spawn("district", kit)`, polled with `Build5o.status`, then `SeoulGraft.plan`
    and `apply` with `cap = DistrictPlan.GROUND.D.chunk` and no stamp; the kit folder takes the live root's name. A
    refusal goes to `Build5o.swap("district", built)`, backup `DalbitDistrict_Pre5o`.
  - **Expected:** the ground plate east to about x 2780 over the site's y band; the walks; Hanmadang-gil's T at about
    x 1079 with its legs, kerbs, crossings and lamps; the plate cuts at the collared footprints and the moved openings
    (NE stair, ramp, yard); the boutique's lot; `Traffic > DistrictPlan`.
  - **The stale plate tile, also expected.** DistrictPlan on main is stale. Regenerating unmodified main splits ground
    rect `{1744.33, 50, 2416, 356.94}` into four round x 1904 to 1935, y 53.58 to 75.58: the NE service stair's head.
    69d405adf added that head as a Below plate opening, and c32e6aaa6 regenerated SeoulPlan with it moved north to
    y 53.58, outside the old cut. DistrictPlan was last regenerated at c464d0e84, before both, so the live plate is solid
    over the head. The train moves the stair to (1840, 150), so this cut lands at the new head.
  - **Parts:** live <filled at rehearsal>, kit <filled at rehearsal>. **Backup:** `SeoulGraft_60a_District`.
- **a2. The Bamboo Prism.** It is ContextPlan.TOWERS "ESE-mid", built as `Workspace.DalbitContext.Skyline["ESE-mid"]`.
  - **Route:** the whole-root context swap build.md documents ("the rest of the context stays a whole-root
    `Build5o.swap`"): `Build5o.spawn("context", folder)`, polled, then `Build5o.swap("context", folder)`, which carries
    the live Sky Garden across. Backup `DalbitContext_Pre5o`; the swap refuses if one exists, so check first.
  - **Expected:** only `Skyline/ESE-mid` and its chunks, at the new centre. Any other model in `S.diff(live, kit, true)`
    stops the turn.
  - **Gates:** locks with `_G.gateRoots = { Workspace.DalbitContext }`, then counts; parts about equal. Delete the backup
    after.

**b. Site (b2): `Workspace.DalbitSeoul.Site`.**
- **Route:** SeoulGraft with `cap = plan.Root.chunk` and `stamp = sectionStamp(version)`; label `60b_Site`.
- **Expected:** the link2 clamp; the walks round the collared footprints; the east lawn strip past NEEDLE. Plus the Site
  chunks in plan-diff.txt.

**c. Below (b2): `Workspace.DalbitSeoul.Below`.**
- **Route:** as b; label `60c_Below`.
- **Expected:** the NE service stair at (1840, 150) with its bent passage from gallery A (north from x 1890 to y -100,
  west to x 1824, north to the well); the raft slots at the collar line; the truck ramp (about x 1844 to 1868) and yard
  (x 1875 to 1975), re-placed by the dock search; b1's riser pads.

**d. Stadium (b3): `Workspace.DalbitSeoul.Stadium`.**
- **Route:** as b; label `60d_Stadium`. Live 16,829 parts.
- **Expected:** the drum's joint blocks with the collars (27.67 to 67, a lintel over the 0 to 26.67 passage); the top
  cladding cut round NEEDLE's fin; the slab cuts; the joint band (27 to 30) bridged unbroken; the forks' and tie's
  re-aimed end runs; the tower-ring show runs, 9 to 3.

**e. Towers (b2): `Workspace.DalbitSeoul.Towers`.** Live 70,475 parts; all three towers are rebuilt from the kit.
- **Route:** SeoulGraft, label `60e_Towers`. Nearly every unit changes, so apply in slices of units, polled.
- **Fallback:** a `plan.refused`, or the section listing as one unit, goes to `SeoulBuild.swap` (whole root, backup
  `DalbitSeoul_PreSeoul`). That brings every section to the train at once. The writer then checks f's and g's lists
  inside it, and those turns are skipped.
- **Expected:**
  - every tower's Persistent model: skin, bands, eaves, brackets, slots and lattice, seals, collar, fin and pilasters,
    crown, GUST's junction, the terraces, the lobbies and lift banks, the sky-floor shells;
  - the show runs: eave_line and chamfer_line in, the old ribbon, corner, diagonal and frame runs out.

**f. Roof (b2; b3 wrote the re-landing): `Workspace.DalbitSeoul.Roof`.** Live 55,685 parts.
- **Route:** SeoulGraft in slices of units, with `task.wait()` between them (brief 59: 61 chunks, about 50k parts
  moving). Label `60f_Roof`.
- **Expected:** the tower edges, deck, skin and lattice stopped against NEEDLE's fin; the seats and braces re-landed on
  the new faces; the return's landing on SKY GATE's pilaster.

**g. Production (b1): `Workspace.DalbitSeoul.Production`.** Live 11,728 parts.
- **Route:** as b; label `60g_Production`.
- **Expected:** the Compound03 and Compound04 pylons and caps, clear of NEEDLE's fin sides by at most 5.6; lasers 040
  and 043; the housed rig columns (005, 006, 004).
- **Numerics last:** after the apply, check that `studio/club/client/PreparedNumerics` and `DalbitShared/SeoulShowPlan`
  in the place match the disk: Source sizes against a one-shot `rojo sourcemap`, with the probe-file fix if any differ.
- **Report:** the new BuildVersion stamps and the final place total.

## The rehearsal (TestPlace2, placeId 72231162201649)

- **Sha:** the train's post-regeneration sha. The director moves TestPlace2's checkout after the folder check from its
  real HEAD.
- **Path:** the full world, from a fresh tree, each step its own call and polled:
  1. `Build5o.spawn("seoul", folder)`, then `Build5o.swap("seoul", folder)`;
  2. the district: `spawn("district")`, then `swap("district")`;
  3. the context, for the prism: `spawn("context")`, then `swap("context")`;
  4. `Build5o.settings()`.

  If TestPlace2's DalbitSeoul is still a main-equal build, graft Towers and Roof instead, to time the slices.
- **What proves it:** every build reaches done and every swap completes; `Build5o.counts` per section, with Stadium and
  Roof equal to their page rows and the Towers and Production counts becoming turns e and g's expected kit counts;
  unanchored 0; locks PASS on DalbitSeoul, DalbitDistrict and DalbitContext; the total under the cap; no console errors
  and no Seoul, roof, fork, tie, show aim or span warnings; any grafted trial diff fitting plan-diff.txt.
- **Record:** the per-root counts go into this file before turn a.

## The Play checklist (one fresh Sonnet `playtest`, TestPlace2 after the rehearsal; `/moonlight-playtest` first)

1. **Console gate:** read the console before Play and stop on any error. Repeat once the show is running.
2. **Lift banks:** for each tower (NEEDLE, GUST, SKY GATE):
   - ride from the lobby stop (L, at 0) to 5층 테라스 TERRACE at 67, then to its sky floor (전망대 SKY DECK), and back;
   - each car arrives flush, the doors open, and the HUD and displays name the floor.
3. **Street doors:** walk in through each tower's street door, through the lobby, then the joint passage under the
   collar into the concourse.
4. **Terrace:** on each tower, walk the ledge at 67 end to end. The glass rail is continuous, with no fall-through.
   Climb the open stair (two flights of 34, mid landing) from the lobby hall to the terrace door.
5. **Roof seats:** each tower's roof seats and braces sit on the new faces. Walk under SKY GATE's return; nothing
   floats.
6. **Show:** force a show state with the venue's force attribute or the Server command bar line, never a player seek.
   - The eave and chamfer lines and the 3 tower-ring runs play.
   - No aim, span, FlashGuard or numerics warnings.
7. **Report:** PASS or FAIL per item, with raw console lines. Stop Play and leave Studio in Edit.

## The reupdate path (the second pass, after the towers are live)

A later fix reruns only the turns whose roots it touches.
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
