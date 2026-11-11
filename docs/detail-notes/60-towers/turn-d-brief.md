# MOONLIGHT turn d: the Stadium section (brief 60)

You are the `moonlight-writer` for turn d. Read first: `docs/detail-notes/60-towers/deploy.md` ("The turns" common
rules and turn d), `docs/ops/build.md` "Seoul: swap only the chunks that differ", and the plan diff file named below.
This brief adds only what is specific to this turn.

## 1. Place and Studio rules
- MOONLIGHT only, placeId 104997607967276 (confirm with `list_roblox_studios`).
- Never change HttpEnabled; never load code over HTTP. Paste code into `execute_luau`; short calls, long work in
  `task.spawn` chunks with `task.wait()`, polled. Call shape is brief 59's (deploy.md "Call shape"): kit unparented,
  kit rows, `SeoulGraft.plan` alone (in `task.spawn`, polled, stored in `_G`), live rows and `S.diff`, then `apply`.

## 2. Route
- `Workspace.DalbitSeoul.Stadium`, `SeoulGraft` with `cap = plan.Root.chunk`, `stamp = sectionStamp(version)`, label
  `60d_Stadium`. Build fresh from clones of `DalbitBuild` and `DalbitContext` made after confirming Rojo synced the
  train. Read SeoulPlan's `version` from its Source, not a cached require.

## 3. The live base
- The Stadium's live stamp is main ed27c03b (plan f85c90af14d0), 16,829 parts. Read the live count at the turn's start.
- Part total: `after = before + (kit - live)`; `before` is the previous turn's "after" (turn c's; 396,402 if none yet).
  There is no rehearsal (the user dropped it): `kit` is this turn's own unparented kit, counted with `Build5o.counts`
  before `SeoulGraft.plan`. Stop on a cap breach (~500,000) before applying.

## 4. Expected diff
- Plan chunks: <filled from `plan-diff.txt --section Stadium` at the regenerated train sha, `seoul_plan_diff.py
  ed27c03b <train> --section Stadium --chunks`>
- Constructor commits since ed27c03b on the train that touch the Stadium (all apply; no Kit change moves a Stadium
  value unless step below finds one):
  - 72784b1ff, 8ecc61641: the forks' tie reads the towers through one face seam; fork rows checked against Towers rows.
  - 369059e92, 8a74db352: the collar's joint block, opening and jambs; `wall_dims.joint_line`, one end screen per joint.
  - be02ab3af: `seoul_stadium_wall_joints`, the joint blocks and collar bands in the section, gated on the face seam.
  - 883dea3c0: the collar's white band (`seoul_stadium_joint_band`); tower ring runs 9 to 3 (louvre/groove retire).
  - 06d53e89c: the ring beam's cap stops COPLANAR_SET off any tower's stone.
  - 0266a2844: the tie's end runs land by one rule (straight, or re-aimed at the drum face, plate at SHOE_BAND_Z).
  - c29199499: `seoul_face_cuts` placement guard (no output of its own).
- Kit.luau commits: <fill: for each of `git log --no-merges ed27c03b..origin/b2-60-train -- studio/build/Kit.luau`, list
  only those changing a value the Stadium builders read (candidates: 1ee999f98 band corner lift, 117ec5683 BRACKET_STEP,
  838151500 CAP_T, ede75192f/33b798ee5 palette, 6c0ab81e1 kept piers, 89ad1a35a ROOF_WRAP_PROJ). Name any that apply.>
- Expected kinds of change, in words: the drum's joint blocks with the collars (27.67 to 67, a lintel over the
  0 to 26.67 passage); the top cladding / wall cap cut round NEEDLE's fin and the towers' stone; the joint band bridged
  unbroken at 27 to 30; the slab cuts; the forks' and the tie's re-aimed end runs and shoes; the tower-ring show runs
  9 to 3.
- `plan.paths` and the trial diff `S.diff(live, kit, false)` must both fit this list. **Anything outside it, a gap
  (`plan.gapUnits`), `plan.refused` lines or an unanchored kit part stops the turn** (report, do not apply).

## 5. Gates (deploy.md "Gates")
- `result.equal` true; `Build5o.counts(Stadium)` equal to the kit's counts, unanchored 0; locks PASS with
  `_G.gateRoots = { Workspace.DalbitSeoul.Stadium }`; nothing stray in Workspace; console clean. Joints stay offline.
- Then delete backup `SeoulGraft_60d_Stadium` (no save gate). Finish with the part-total line.

## 6. Report back
The new `BuildVersion_Stadium` stamp; live / kit / after counts and the running place total; the trial-diff summary
(chunks and counts against the expected list); each gate's result; any stop with its evidence.
