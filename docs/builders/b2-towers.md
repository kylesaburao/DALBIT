# b2-towers: brief 60's tower kit, SKY GATE, the Towers core, the site and roads, and the train

b2's durable state for brief 60 (docs/prompts/60-tower-redesign.md), written 2026-11-10 at the overlapped replacement
(~750k tokens). A new builder takes this area over cold from this file. The older b2 area (roof, DJ podium, ring LEDs)
is in docs/builders/b2.md and still applies; this file adds brief 60.

Peers (message by id, never by name): b1 (GUST) a1b81caae02d28765, b3 (NEEDLE, forks, tie, collar-drum, lobby, now the
roof re-landing) a66440fa0389fec1a; the director is `main`. m1 (the boutique) reaches you only through the director.

## The area
- **The shared tower kit** (`studio/context/seoul_towerkit_*.py`, contract `docs/detail-notes/60-towers/kit.md`): owner
  of its API, module layout and consistency; b1 owns skin, lattice and junction; b3 owns fin, roofstone and crown (incl.
  pilaster); b2 owns the rest (values, form, rhythm, sink, spec, face, eave, band, cap, bracket, seal, glyphs, collar,
  prism, show, planter, stair, sample). Every piece change is reviewed and merged by b2 onto `b2-60-kit`.
- **Kit values:** `Kit.SeoulTowerKit` (sizes, flat, read by `kit_number`) and `Kit.SeoulTowers.Finish` (the layered
  palette in the "Future Korean first" values: TowerPlinth, TowerStone, TowerFin, TowerBand, TowerBronze, TowerGlass,
  TowerSoffit, TowerJoint, TowerAccentMetal<Gust|Needle|SkyGate>, TowerGlow, TowerSeal, TowerSealStroke, TowerAccent).
  Placeholders still pending the user's values: TowerAccent (cyan, now P:LedWhite), TowerSeal (hot neon red, now
  P:SealRed), TowerGlow (hanji white, now P:Glow), TowerSealStroke (Neon 150,150,146, softened glow; value for the user's
  look). Restyle levers are single values: SLOT_W, PIER_SLOTS, SHOW_EAVE_ON, SHOW_CHAMFER_ON, JOINT_PITCH,
  GRADE_Z_<tower>, BAND_LIFT 25 / BAND_LIFT_RUN 120 (the massing K's corners).
- **SKY GATE** (`seoul_tower_skygate.py`): the tower module (spec, base_spec, add -> AddOut, RUN_COUNTS, terrace_site,
  site(ctx).door, sky_z).
- **The Towers core** (`seoul_towers.py`, `seoul_towers_kit.py`, `seoul_towers_joint.py`, loft's kit branch,
  footprints, raft at the collar line, sky floors as empty shells, the terrace on the collar top with its stair, the
  lifts' tower rows). Per-tower entries in shared modules belong to each tower's builder; module-level changes go
  through b2. The lobby design files (`seoul_towers_lobby_design*.py`) and `seoul_stadium_joints.py` are b3's.
- **The roof:** b2's area, but the brief 60 re-landing was moved to b3 by the director (b3-60-roof); b2 reviews and merges.
  b2's temporary ownership of `seoul_towers_roof_seat` and `seoul_towers_roof_brace` passed to b3 with it.
- **The site and roads** (seoul_site, seoul_landscape*, district_plan's Seoul parts, Below's NE service stair).
- **The train** `b2-60-train` (b2 owns it) and the deploy pack `docs/detail-notes/60-towers/deploy.md`.
- **TestPlace2** (placeId 72231162201649, Rojo 34873, checkout ~/Documents/MOONLIGHT/k-bbq-roblox-testplace2, moved by
  the director; last at b2-60-kit 1d5c014c). Scratch model ScratchSealCheck (the three seals) is built there, unsaved.

## Branches (pushed) and what each holds
| Branch | Head | State |
|---|---|---|
| b2-60-kit | 2e87804e | the kit (incl. b1's kept_piers in rhythm, JUNCTION_* removed); 21/21 suites |
| b2-60-train | d920b0ae | off main dde6c32e: kit 2e87804e, core 86d2ec97, boutique c8e30dce, deploy 5993d633, lifts 94672251, roads c586e740 |
| b2-60-core | 86d2ec97 | core switch + terrace-r merged + kit readers (in the train) |
| b2-60-skygate2 | 44ce4922 | SKY GATE round 3 (sky floor in the lintel); its suites were running (log scratchpad suites_r3.log) |
| b2-60-eave3 | not pushed yet | the eave law fix (implementer running) |
| b2-60-terrace2 | not pushed yet | terrace walks and tree spacing on b3's b77ab540 (implementer running) |
| b2-60-lifts | 94672251 | plan-square cores, loud refusal, bank_case; in the train |
| b2-60-roads | c586e740 | link2, east ground strip, NE stair bent passage at (1840,150), prism to (910,-880), head path to the plaza; in the train |
| b2-60-terrace-r | b3a2fadb | terrace on the collar top, the stair, empty sky shells (in core) |
| b2-60-deploy | 5993d633 | the deploy pack (in the train) |
| b2-60-face2 | 74014872 | face eave tips, zones, base_spec (in the kit) |
| b2-60-bay | 0c76218c | the dropped sample bay; spent |
Spent worktrees: b2-60kit/band/bracket/seal/face/skygate/roads/bay/core/place/show/terrace/lifts/eave3/deploy/terrace2/
train/handoff under ~/Documents/MOONLIGHT/k-bbq-roblox-b2-60*. Keep b2-60kit and b2-60train; others may be removed once
their branches merge.

## In flight at hand-off
- kit.md lines 117 and 138 still name JUNCTION_INSET; fix kit.md items 8, 9, 16 (junction is now floors behind skin).
- eave3 implementer (b2-60-eave3): constant-thickness eave lift (the soffit rises; outer face h thick), band_eave helper
  shared by band, collar, face; rebase on the kit. When pushed: merge into kit, send sha to b1 and b3 (they recheck),
  then train. The director called it high priority.
- SKY GATE implementer (b2-60-skygate2 44ce4922): suites running; then merge into the train. Pier finish stays STONE
  with a NOTE until skin's pier_finish is used (it is now on the kit via b1's inline-kit: switch SKY GATE's legs and
  lintel piers to V.FIN).
- terrace2 implementer: walks 12 wide from door 1 to each end, tree gaps 30 to 40. Send b3 the sha.
- Waiting on peers: b1's integrated GUST (gustbuild + doors + kit 8b9cc22b; replaces GUST in the train wholesale);
  b3's b3-60-train with my train merged and its lobby (b3 resolves the 9 terrace/lobby/sky conflicts by owner: terrace and
  sky files to b2's side, lobby and stadium joints to b3's), b3's roof (b3-60-roof, blocked on the forks' knuckles,
  b3-60-forksfin), b1's pylons 8acb2d58 and exposed 21b312a2 (merge into the train).

## The train: what's left before the regeneration
1. Merge: kit (keptpiers, eave3), SKY GATE, b1's GUST, b3-60-train (NEEDLE, collar, joint block and band, fromkit,
   shoes, forkcheck, lobby), b3's roof, b1's pylons and exposed, terrace2.
2. Flip seoul_stadium_wall_forks_faces.FACES_FROM_KIT to True once all three tower modules load (b3's seam).
3. Known failures to clear on the train: seoul_tower_gust_test and seoul_towers_terrace_test (old GUST; b1's rebuild);
   the plan check's crash in GUST's junction band call (same).
4. Then (the director's accepted order): one regeneration (seoul_plan.py all pages + SeoulShowPlan/SeoulNames;
   district_plan.py; ContextPlan from context_plan.py; numerics --plain and --check per the movement-data procedure),
   the full suite and the gate once, the rehearsal in TestPlace2 (full world; the director moves the checkout to the
   train sha), one Play on a fresh Sonnet playtest (checklist in deploy.md), then ask the director to release turns a to
   g back to back (deploy.md: District+context, Site, Below, Stadium (b3), Towers, Roof, Production (b1)). No Play in
   MOONLIGHT between turns; turn e may fall back to a whole-root swap folding turn g in.

## Peer agreements and rulings (binding until changed)
- Tower module contract (seoul_towers_kit.py header): base_spec(ctx) (no exported cuts) and spec(ctx) = base_spec +
  exported cuts (forks, tie, roof); add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines,
  chamfer_lines); RUN_COUNTS {eave_line, chamfer_line}; terrace_site(ctx) -> TerraceSite; site(ctx).door (a spec.Cut);
  sky_z(ctx) optional. face.tower_spec(cuts=False) uses base_spec (breaks spec -> exporters -> joints -> spec).
- Cuts are world rects spec.Cut(a, b, z0, z1, kind) with kind CUT_STONE (default) or CUT_OPEN (doors, joint passage);
  form.edge_span at the span's height is the one world-to-face rule; face.cuts_on(spec, bi, fi, z0, z1) assigns a cut to
  a face. face_at(cuts=False) for placement, cuts=True for checks.
- band(sink, shape, z, *, accent): z is the band's TOP. cap(sink, outer, inner, z, *, soffit, finish): on z / below z,
  outlines need not nest. Eave law: on a Shape the chamfer face is the corner; reflex vertices level; square convex
  corners build; stone(sink, piece, seg, *, skin, finish, underside, meta, component, gaps, flags, breaks).
- collar(sink, outline, z0, z1, *, accent, holes, openings (b3's Quad by fields, spec.Cut, rects), wraps, deck_holes);
  the drum-side opening is b3's JB.opening Quad, full height to DRUM_TOP; the collar's stone beyond the rays is the jamb.
- The collar meets the drum on all three towers, its top 67 (the drum's top); place_on_pad(ctx, key, build_form,
  MEETS_COLLAR) clears b3's joint_line (60-gon). The terrace ledge ends at the roof-headroom bearing (~±28.4), owned by
  seoul_towers_terrace_ledge; joint() gives J_TERRACE {T_Z} only for kit towers; the roof reads the Terraces row's ends.
- Roof (b3 writes): face_at for seats and edges; shoe depth 0 on stone (COPLANAR_SET off); no cut on fins or pilasters;
  edge shoe cuts run back to the face line at their angle and snap to whole piers; roof_cuts(ctx) exporter; the brace's
  facade-rule test dropped for kit towers. NEEDLE's spine springs from the fin's toe.
- Pilasters (fin.pilaster / pilaster_plan, PILASTER_COVER 2) are proud stone (Proud EDGE_FIN) in GUST's (005, 006) and
  SKY GATE's (004) specs. SKY GATE's 004: no collar deck hole (the pilaster covers it).
- SKY GATE: legs without bands on the opening's sides; one band ring round the lintel's outline (top 2,560 + BAND_H);
  sky floor in the lintel at LINTEL_FOOT + sky SLAB_T (2,562), the core stays at the centre (the director's (a)).
- Lifts: plan-square cores at each tower's centre; hall side from terrace_site.lift_side; stops Lobby 0, Terrace at 67
  (5층 테라스 TERRACE, storey 5) and the sky floor.
- Terrace stair: two equal flights of 34 at 67/68 with a mid landing, kit piece seoul_towerkit_stair, placed by foot and
  landing only (a lobby redesign may re-place it).
- Kept piers: one symmetric rule in rhythm (2,3,2 on 7; 2,1,2 on 5); spec.zones feed skin and face.
- No wood anywhere (bronze brackets and X). Material roles from values only.
- Roads: Bamboo Prism slot (910,-880) (the user's Option A); NE stair (1840,150) with the bent passage; ramp and yard
  re-placed by the dock search; ground plate east to ~2780.
- Boutique (m1, brief 61 item 53, mb2-boutique c8e30dce): merged into the train; the regeneration writes DistrictPlan;
  its Kit.Profile.Display.Spare and the RiserTop ObjectValues ride turn a (in deploy.md).
- DistrictPlan on main is stale (69d405ad moved the NE head after its last regeneration c464d0e8): in deploy.md turn a.

## Open items (not yet anyone's work)
1. The user's colour values for cyan (TowerAccent), the seal's hot neon red (TowerSeal), hanji glow (TowerGlow) and the
   seal stroke (TowerSealStroke): proposals were cyan Neon ~40,210,235 and seal red Neon ~200,24,32; the director asks
   the user. Placeholders build meanwhile.
2. kit.md is stale in places (items 8, 9, 16; JUNCTION_*; the negative-depth trim note; seal values).
3. README 33.4 (towers) needs the kit towers, the terrace and sky shells written in at the record step.
4. The second pass (after the towers are live): GUST's junction facade polish and kinetic fins, the three grand lobbies
   (brief 60 item 17 designs, parked), lifts at any heading, look fixes; deploy.md lists which roots each touches.
5. The towers' interiors (item 17) and MOONLIGHT's move into GUST (item 18): placeholders owned by the director.

## Addendum (after the hand-off)
- Train now origin/b2-60-train 91abac3a: b1's integrated GUST 1b491f59 (25,156 parts), pylons 8acb2d58 and exposed
  21b312a2 merged clean; GUST/kit/terrace suites rerun log scratchpad b2/train/t2.log. Collar deck holes dropped for GUST
  (columns 005/006 reach behind block 1's face; the kit refuses the rings): restoring them is second pass, a kit change.
- terrace2 (on b3's b77ab540) stopped early with no edits; its diagnosis, for the replacement to implement:
  1. Walks: the bands fit (1 guard + 4 planter + 13 walk + 6 bays + 1 clear = 25; walk clear 14.6). The 6 FAILs are in
     the check: _walk_points puts each end target 6 along the chain from the TRIM cut (the end planter's face), which the
     chain meets at an angle, so it lands under 6 from the planter. Fix: take the ends from
     TP.terrace_chain(led, TP.walk_mid(), TP.TRIM + CLEAR_PRIMARY/2 + DP.DESIGN_ROUTE_CELL), measured square to the cut.
  2. Trees: only GUST fails (a slot at 1395.9 dropped). Fix: one uniform step in 30..40 (TREE_STEP first), door 1
     midway between two trees, only end slots may drop; keep TREE_STEP (HALL_LIGHT_STEP and a negative test read it).
  3. Unassigned overlaps: NEEDLE's terrace_door vs terrace_floor; stair_guard vs stair_guard and vs stair_stringer on all
     three towers (the stair kit piece, mine). b3's: lobby floor/ceiling vs stair stringer. SKY GATE's z 40 rows and its
     ring roof vs the terrace door clear once the kit SKY GATE (b2-60-skygate2) is in.
- terrace2's tree cause (diag2): GUST's dropped slot at 1395.9 lands on a facet corner (1396.2) where the 4.8 pot can't
  fit in the bays band. Trees can't stand at facet corners (~0.5-1), door 1's lane (~16.5: NEEDLE 763.5-780.0, GUST
  1230.0-1246.5) or 10 at each end. Fix in seoul_towers_terrace_plan._trees: one even spacing in TREE_MIN..TREE_MAX
  (TREE_STEP first), door 1 midway between two trees, reject a spacing that puts an interior tree on a corner or in a
  lane; only end trees may drop. The walk fix is in seoul_towers_terrace_checks._walk_points (above).
- Train 91abac3a rerun (scratchpad b2/train/t2.log): seoul_towers_kit and GUST PASS; GUST builds in the section (25,156
  parts) and every tower's lift bank PASSes (bank_case: GUST 0/67/2840; NEEDLE and SKY GATE still on the old path at 40
  until their kit modules merge). FAIL: seoul_towers_terrace_test (14: the terrace2 items above plus the non-kit
  NEEDLE/SKY GATE ones) and seoul_tower_gust_interior_test ("rigging.portal_column.001 stands in GUST with no pilaster
  above the collar": on the train's placement, column 001 now falls inside GUST; b1's replacement or a pilaster for it,
  ask b1-gust.md's owner).
- eave3 (the whole-slab eave lift, high priority) is pushed as WIP: origin/b2-60-eave3 64d7c28a (on kit 8b9cc22b). Band,
  roof stone, face and collar suites pass; eave and crown were rerunning (scratchpad eave4.log, crown4.log). To finish:
  read those, rebase onto the current kit (03a9e918 or later), run_suites --only seoul_towerkit, merge into the kit, send
  the sha to b3 and b1's replacement. Law: an EaveSegment's `bottom` (outer face bottom) at z + lift, `bottom_inner` at z
  on the wall line, face h tall; new eave.soffit(seg); band.band_eave(shape, z) shared by band, collar and face. Part
  counts: band (560x430 Shape) 716 -> 788, roof stone (500 octagon) 440 -> 512. Open: should face_at follow the soffit's
  slope under a lifted corner (today it reads the full projection there)? kit.md items 4 and 5 need soffit() and band_eave.
