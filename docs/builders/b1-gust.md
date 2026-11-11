# b1-gust: 바람 GUST and the kit's skin, lattice and junction pieces (brief 60)

This is the GUST area's durable state (`docs/builders/README.md`). b1 wrote it on 2026-11-10 at its overlapped-replacement wind-down. The earlier b1 area (lasers, crowd, STAFF) is in `docs/builders/b1.md`.

Read first: `docs/prompts/60-tower-redesign.md`, especially the recorded answers and the director's calls. Then read the kit's contract, `docs/detail-notes/60-towers/kit.md` on `origin/b2-60-kit`. Some of its items are stale: 8, 9 and 16, and lines 117 and 138, which still name JUNCTION_INSET. b2 owns that file.

## The area

**GUST.** The module is `studio/context/seoul_tower_gust.py`, with its suite `tests/seoul_tower_gust_test.py`.
- Blocks: four, sized 560x430, 530x410, 495x385 and 445x340, chamfered 0.15 of the shorter side, each turned +30 anticlockwise.
- Block 4 starts at 1,988, the junction foot from Plan, flush with block 3, and runs to 3,000.
- The junction zone runs from 1,988 to 2,080, MOONLIGHT's storey:
  - every second pier runs through, and the others stop as stubs below 2,000 and resume above 2,068;
  - openings are symmetric, 2,3,2 slots on long faces and 2,1,2 on short faces;
  - glass is flush, 0.64 behind the pier face, with bronze X screens (lattice "x") behind it;
  - SLAB_EDGE spandrels and MOONLIGHT's slabs sit behind.
- The collar runs from 0 to 67 and meets the drum. It has deck_holes for rig columns 005 and 006, and two openings: the street door and b3's joint passage.
- Pilasters: stone pilasters, b3's `fin.pilaster`, house columns 005 and 006 from 67 to 128.47. They are EDGE_FIN proud stone in the spec.
- Seal: at 2,925, hung as a plaque under the band, with no brackets under it.
- Grading starts at 1,988.
- Joints use `skin.joint_count`.
- Placement comes from the kit's `place`, with the collar meeting the drum: bearing about 119.07, r about 493.
- API, per b2's core contract:
  - `base_spec(ctx)`: the form, bands, proud stone and GUST's own cuts, with no exporters;
  - `spec(ctx)`: base_spec plus the forks', tie's and roof seat's `face_cuts`;
  - `add(ctx, rows, ids, parent_model, stream)`;
  - `RUN_COUNTS`, derived from the form;
  - `terrace_site(ctx)`;
  - `site(ctx).door`: the street door as a CUT_OPEN Cut, 14 by 10.5, read from NEEDLE's source;
  - `scratch(ctx, writer)`, which returns None.

**GUST's interior data.** The module is `studio/context/seoul_tower_gust_interior.py`, providing `interior(ctx)` with the lift, lobby, terrace door and side, and sky shell.
- The lift core is plan-square, at one x,y on every floor.
- Stops: Lobby 0, Terrace at the collar top 67 (storey 5, from Kit), SkyFloor 2,840 (storey 213).
- The sky floor is an empty shell until item 17.
- The terrace ledge, its rail and its ends belong to b2's terrace module.

**Kit pieces that b1 owns:**
- `seoul_towerkit_skin.py`:
  - slots and piers from rhythm and slots_at;
  - closed pockets;
  - the palette roles;
  - joints;
  - `graded`;
  - `pier_finish`;
  - `screens` (ScreenZone), with keep_every and glass_set;
  - `joint_count`;
  - the open cut (spec.Cut kind CUT_OPEN), with stone reveals, head and sill.
- `seoul_towerkit_lattice.py`: the patterns bitsal, ajasal, tteulsal and x.
- `seoul_towerkit_junction.py`: MOONLIGHT's slabs and spandrels only, with `zone()`, `levels()` and `opening()`.
- The symmetric `kept_piers` rule in `seoul_towerkit_rhythm.py`, which face.slots_at shares.

b2 owns the rest of the kit, the core (`seoul_towers_kit.py`), the terrace, the lifts and the site. b3 owns NEEDLE, the forks and tie, and the collars' meeting with the drum.

**The rig items, from b1's laser and rig area:**
- `seoul_production.py` moves compounds 3 and 4 whole by 5.6 outward, clear of NEEDLE's fin, through COMPOUND_FIN_SHIFT and the `_role` seam.
- `seoul_production_rigtable.EXPOSED` drops NEEDLE's two entries.

## Branches and shas (all pushed to origin)

| Branch | Sha | State |
|---|---|---|
| b1-60-pylons | 8acb2d58 | In b2's train for the single regeneration. Plan checks 3,460, 0 FAIL. Suites 33 of 34; the 1 is seoul_plan_check on stale exports. |
| b1-60-exposed | 21b312a2 | In the train, landing with b3's RIG_RULES. 4 of 4 suites pass. |
| b1-60-opencut | 3e413d5f | Merged into the kit (adaa3bb9). |
| b1-60-inline-kit | 74ad0cd3 | Merged into the kit (8b9cc22b). |
| b1-60-keptpiers | 2e87804e | Sent to b2 to merge; 21 of 21 kit suites pass. |
| b1-60-doors | 384f9094 | GUST's doors, base_spec and pilasters as proud stone. Being folded into gustbuild. |
| b1-60-gustbuild | 1b491f59 | GUST integrated: inline junction, doors, kit 8b9cc22b, zones from base_spec. GUST, interior and seoul_towers_kit suites pass. 25,156 parts (was 24,264; junction 81). Sent to b2's train. |
| b1-60-joints, -xbronze, -skin, -skin2, -skin3, -junction, -junction2 | 2c5886fc, 8e97506b, f893da31, c1ba059f, f5eca96e, 68ff54f2, 25ffd17d | Merged or superseded. |
| b1-60-gust, -gust2, -interior | d402007c, 96dcacac, 979f5ac8 | Superseded by gustbuild. |

Worktrees: `../k-bbq-roblox-b1-60` (this docs branch), `-60gust`, `-60junction` (b1-60-keptpiers), `-60skin` (b1-60-opencut), `-60build` (gustbuild, the integrator's), `-60doors`, `-60pylons` and `-60exposed`.

## At hand-over

- Nothing is in flight. GUST is at b1-60-gustbuild 1b491f59, sent to b2's train. It replaces the train's old GUST, which crashed on `band(accent=)`.
- Joint passage clear widths are measured against CLEAR_PRIMARY (12, from seoul_towers_layout): each column to the nearer side is 23.46, and the gap between the columns is 82.81. `check_passage_columns` asserts both.
- The collar has no `deck_holes`. Columns 005 and 006 reach behind block 1's face, so the kit refuses a ring there. The part of each column in front of the face lies inside the joint passage, which already clears the deck. Putting the rings back needs a kit change from b2: a deck hole that may sit against the shaft, or inside an opening.

## Live in TestPlace (135283198056591, unsaved)

- `Workspace.DalbitSeoul.Towers.ScratchGust` was built from 2ad41b08 with 24,264 parts, before the inline junction.
- The old Gust is set aside in `ServerStorage.B1_ScratchAside`.
- `Compare_Gust_Real` is the 1/10 copy. The director moved it east to about (20346, 19957), on CompareGustPlate.
- `Massing59_K` is intact.
- The scratch pages come from b3's harness: `python3 studio/context/seoul_scratch.py seoul_tower_gust:scratch --name Gust --out ~/Documents/MOONLIGHT/k-bbq-roblox-testplace`, then paste the snippet between SNIPPET_BEGIN and SNIPPET_END. TestPlace's checkout needs a director move to a sha that carries the kit's Kit values.
- Captures are local, under `../k-bbq-roblox-b1-60/docs/60-captures/` and not kept: the K1 and K2 A/B pairs and F1 to F3, all before the inline junction.

## Next steps (the replacement)

1. Land the integrator's GUST sha in b2's train. Rebase once more onto b2's eave3, where the corners lift as a constant-thickness upturned slab with no API change. Rebuild GUST once in TestPlace, then capture K1 massing and real, F3 close on the junction, and one view from the arrival. Send the paths to the director.
2. After the single regeneration, rerun `laser_aim_windows` and update `Kit.ShowVenues` hanmadang `Rig.Aims` if the windows moved (the pylon move).
3. In the second pass, build MOONLIGHT's facade language in GUST's junction openings: Facade.luau's glass bays with sill, head and mullions, and the kinetic fins.
   - Use the towers' palette: bronze frames and fins, smoked glass.
   - Size the bays to the openings. Keep everything flush.
   - The fins sit within the opening's depth, behind the pier-face plane, with the glass set back if needed (the director, from "blends seemlessly").
   - Keep the X screens only if they read with the bays.

## Open items

- b2 has the face query's `spec.zones` (landed in face2, keep_every through rhythm in 2e87804e) and kit.md's stale items.
- b3:
  - The tie's landing on GUST (re-aimed to the 74 to 79 band on b3's branch).
  - GUST's RIG_RULES entries: columns 005 and 006 housed over their full height.
  - The forks fix (b3-60-forksfin). Until it lands, `spec()` raises in the knuckle fit; `base_spec` is unaffected.
- Rig columns 005 and 006 stand inside the joint passage's opening and frame the way in. The integrator reports the clear widths.
- Copied rules to fold back:
  - `_collar_opening` copies NEEDLE's `collar_opening`;
  - `joint_bearing` copies `seoul_towers_joint._pad_gallery`.
  Import both once they're public in the kit or the joint.
- Previous capture verdicts: the eave lift was below the massing, now fixed in the kit at 25 over 120; the user keeps the ribbed face.
