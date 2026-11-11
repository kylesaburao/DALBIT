# b3: NEEDLE and the stadium side of brief 60

b3's durable state for brief 60 (`docs/prompts/60-tower-redesign.md`), written 2026-11-10 at the overlapped
replacement (director-1). Earlier b3 work (brief 59 forks and tie) is in `docs/builders/w1.md` under "b3".

## The area
- **NEEDLE (바늘):** the stone obelisk with buttress fins, pagoda roof stones, the crown and the bronze finial, built
  from the shared tower kit. The module is `studio/context/seoul_tower_needle.py`, with `_spec`, `_plan` and
  `_scratch`.
- **Kit pieces (b2 owns the kit and merges them):** `seoul_towerkit_fin` (fin, pilaster, pilaster_plan),
  `seoul_towerkit_roofstone`, and `seoul_towerkit_crown` (tier, finial).
- **The stadium side:**
  - the collars' meeting with the drum: `seoul_stadium_joint_block` (the joint block, and the opening Quad through the
    collar), `seoul_stadium_joint_band` (the 27-30 band round the collar), `seoul_stadium_wall_joints` (their wiring
    into the Stadium section), `wall_dims.joint_line`, and joints.screens (one per joint from R_TOP);
  - the forks' and tie's shoes: the face seam `seoul_stadium_wall_forks_faces` (today/from_kit, `FACES_FROM_KIT`), the
    tie landing rule `seoul_stadium_wall_forks_land` (the re-aim, plates at 74 to 79), `face_cuts`, and the fork rows'
    check against Towers rows;
  - the wall cap cut round tower stone (`seoul_stadium_wall_beams`);
  - the foot ring, retired (`seoul_towers_ring*` is still on disk; it gets deleted at the train).
- **Roof re-landing (moved from b2; b2 reviews and merges):** `seoul_roof*`, `seoul_towers_roof_seat`, and
  `seoul_towers_roof_brace`. The roof reads face_at's stone, `seoul_roof_kit_faces`.
- **The venue rule:** `seoul_towers_venue_checks.RIG_RULES`. Each rig column is housed or exposed over a z range.
  NEEDLE's 001 and 002 are housed; GUST's 005 and 006 are housed in pilasters.
- **The lobby refit:** `seoul_towers_lobby_design*`, plus `seoul_towers_lobby_hall`. The hall sits behind the collar,
  the passage runs through JB.opening, and the street door comes from `site(ctx).door`.
- **Test place:** TestPlace3 (placeId 115358272845375, Rojo 34875, checkout `~/Documents/MOONLIGHT/k-bbq-roblox-testplace3`,
  which only the director moves). It's at b3-60-needle-rebased 2975f607, and these are built in Edit and not saved:
  - ScratchNeedle (27,151 parts);
  - Compare_Needle_Massing (the massing NEEDLE plus the drum, from `Massing59_K`);
  - Compare_Needle_Real (a 1/10 copy, 150 to the side on its own base).
- **Scratch harness (on main 4f0eed60):** `studio/context/seoul_scratch.py <module>:<fn> --name X --out <served checkout>`
  writes gitignored `ScratchX*.luau` pages into the checkout's `studio/context`. You then paste the printed snippet into
  execute_luau.

## Branches (all pushed; nothing merged to main)
| Branch | Head | State |
|---|---|---|
| b3-60-train | 0fc9b4dc | Sent to b2 for the train. It folds needle-rebased 76d97a88, collar be02ab3a, fromkit 0266a284 (which has shoes 06d53e89), forkcheck 8ecc6164, kitpieces 68a6c563, and kit adaa3bb9. It's superseded by b3-60-lobby's merge (below) once that's green. |
| b3-60-needle-rebased | 9eec1287 | NEEDLE on the core contract: base_spec/spec, the open-cut terrace door, the skin from 67, the venue rule, and the crown fix af8446f8 (the tier's roof stone sits within its height, so the finial stands its full 43). b3-60-needle (693d67ea) is stale and must never be force-pushed. |
| b3-60-kitpieces | 68a6c563 | My kit pieces. b2 folded them into the kit. The crown fix af8446f8 is on needle-rebased; b2 was told. |
| b3-60-collar | be02ab3a | The joint line, block, Quad, band, screens, and the Stadium wiring (gated on FACES_FROM_KIT). Stadium output identical on today's towers. |
| b3-60-fromkit | 0266a284 | The seam's from_kit (trim_at is empty: b2 confirmed all proud stone is in the outline) and the tie landing rule. Identical on today's towers. |
| b3-60-lobby | b77ab540 | The lobby refit, merged with b3-60-train and b2-60-train 4ed5feb8. In flight: the stair well cut in the lobby floor and ceiling, the lobby suite's 16 FAILs, and GUST's no-door NOTE printed once per build. The terrace FAILs belong to b2 (b2-60-terrace2). |
| b3-60-roof | ef3a9db1 | Roof rules 4, 1 and 2; the brace on stone; edge and mouths on stone without fins (045bcdea, forks diag clean); E bridged. In flight (implementer): the fin hole (one shared `blocked()` helper at the deck, skin and rib emit sites), the curb round the fin, the no-entry check, E's crease (0.0276 against 0.0261), then the roof suites and the plan check. |
| b3-60-courses | (not pushed yet) | In flight (implementer): NEEDLE's massing courses (144 tall, five per span, setbacks, chamfer per course, stepped fins, ledges) from `scratchpad/b3/massing/needle_massing.json`. |
| b3-60-forkcheck, b3-60-shoes | 8ecc6164, 06d53e89 | Folded into b3-60-train. |
| b3-60-forksfin | (none) | Diagnosis only. The cause was the roof's, fixed in 045bcdea. Discard it. |

## Decisions recorded in brief 60 that bind this area
- The collar meets the drum (place() clears joint_line). Its top is 67. The terrace is a 25-wide ledge on the collar top
  with a 5층 stop, and the ledge ends where the roof's headroom reaches 40.
- NEEDLE's drum-side fin springs from 67. It houses portal columns 001 and 002. The spine springs from its toe. The
  roof's deck, skin and lattice stop against it, and the wall cap is cut round its foot.
- The pylon lasers 040/043 and Compound03/04 move clear (b1's pylons branch, at the regeneration).
- Tie: GUST's two runs and GustSkyGate's last run are re-aimed to the shaft's drum face, 1.21 off the bearing. NEEDLE's
  runs land on the fin's sides, and SkyGateNeedle's first run lands on SKY GATE's 004 pilaster (b2's).
- Roof shoes: SHOE_DEPTH 0 on kit stone. A shoe gets no cut where it lands on fin or pilaster stone.
  roof_seat.face_cuts feeds each spec's cuts. The spec splits into base_spec (stone and own cuts) and spec (plus the
  exported cuts).
- The massing is the base look, and any difference in form is a defect. The user asked for NEEDLE's courses. b2 is
  fixing the eave law so the soffit lifts with the top (b2-60-eave3).
- Palette: pale stone with dark giwa gunmetal bands, the user's pick.

## Open items and next steps
1. Fold in the running helpers' results: the roof (step 2, the curb, E's crease), the courses, and the lobby fixes.
   Then merge them into one b3 candidate on top of b2's current train and send the sha to b2. GUST's plan-check
   crash (the old junction band call) clears with b1's integrated GUST.
2. Then rebuild NEEDLE in TestPlace3, with courses, the eave3 law and the crown fix. That needs the director's
   checkout move. Retake the K1 and K3 1/10 pair (A/B swap at the massing's C, cameras in `scratchpad/b3/massing/cameras.txt`)
   and send the director the paths. The first pair is in `../k-bbq-roblox-b3-60/docs/60-captures/` (local).
3. Turn d, the Stadium, in the back-to-back MOONLIGHT run. The previous writer brief is in the session scratchpad,
   `b3/turn/MOONLIGHT-writer-brief.md`. Rebuild its expected diff from the train's regenerated plans.
4. At the train, b2 flips `FACES_FROM_KIT`, deletes `seoul_towers_ring*` (mine), drops the roof's cycle guard once
   base_spec is in the kit's face query, and regenerates the show runs (the 9 tower-ring runs become 3, plus the
   eave and chamfer roles).
5. Placeholders:
   - the fin's roof hole is drop plus a curb, not exact trimming (my call; a later detail if the user asks);
   - GUST and SKY GATE need `site(ctx).door` (b1, b2);
   - the README's 33.4 sections still describe the foot ring and the old towers.
