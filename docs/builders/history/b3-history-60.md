# b3 history: brief 60 pause record and earlier stadium state

Moved from b3.md and b3-needle.md at the 2026-11-11 close-out; the live record is b3.md.

## From b3.md

## PAUSED (2026-11-11, brief 60; the user shut down)

b3 owns NEEDLE and the stadium side of brief 60. The area itself is in `docs/builders/b3-needle.md`; this record is
where the work stopped. b2 owns the train (`origin/b2-60-train`, 5d45d9f3 at the pause) and folds b3's shas into it.

**Branches (all pushed)**
- `b3-60-planfix` 7159a954: on the train. Fixes regen1's Stadium FAILs:
  - the joint-block clip check measures pier bolt caps as discs;
  - the joint band's arch-side cheek stops on the arch beam's face;
  - the loft ring-outline check is skipped for joint-block towers;
  - fork 053's branch stops COPLANAR_SET short of SKY GATE's knee brace;
  - ring_test takes design towers only;
  - the wall test counts the joint rows.

  Its `seoul_plan --check` shows 0 Stadium FAILs.
- `b3-60-roof` c2a557f6: the train holds it up to c639781d; c2a557f6 (a housed column left out of the roof-over-rig check) still needs folding.
  - the edges trim at the fins and pilasters;
  - envelopes exempt kit fin and pilaster stone;
  - no re-spring;
  - NEEDLE's spine ends off its fin's toe, and SKY GATE's ends FIXTURE_CLEAR off beam 002;
  - terrace headroom read on the ledge outline;
  - the housed-rig exemption.

  Its last full `--check` was on c639781d. c2a557f6's own run was stopped at the pause.
- `b3-60-roofskin` 18c5e82e: WIP, paused, not on the train. Done on it:
  - D, fa7836bc: kit fin, pilaster and cap stone as a COPLANAR_SET peer in `tower_tag`;
  - H, d87ae9b7: a collecting beam counts as housed when it frames into a housed column.

  A (the strip taper clamp) and C (the curb between one tower's fins) are committed as WIP: their unit tests pass, but they
  are unchecked on the real roof. The curb into the skin at NEEDLE (0.05), E, F, B and G aren't started.
- Merged into the train already: `b3-60-cand` 8113b817 (lobby, needle-rebased, courses, eave4).

**Roof FAILs left** (`--check` on c639781d, 18 after c2a557f6; main passes ALL PASS). The causes are in the probe's
findings, summarised here:
- roof over the rig -42.9 at beam 002 (H should clear it);
- the skin: on S 44, uncovered samples, head joints 1.937, coplanar 50, interpenetration 757 (A, plus B at SKY GATE's
  seat-line corner J);
- curb boxes into each other (C);
- edges into skin plates 3 (B);
- rib station 0.279 (B);
- tower clearance 0.020 (D);
- seats touching 0.074 (B);
- tip beam light line 0.000 (F: the return's fill stops LINE_REVEAL off the beam);
- exposed rig 1.070 and rig/fixtures 2.136 (G);
- outside Gust/SkyGate 1.957 (E: `_off_towers` sets back near the feet).

**Agreed calls**
- **No re-spring:** spines keep their seat-line curves. NEEDLE's ends COPLANAR_SET off the fin's toe. SKY GATE's ends
  FIXTURE_CLEAR off beam 002.
- **Roof under beam 002 (A):** SKY GATE's skin and deck run under the beam to the stone. The exemption is narrow:
  - only the "roof over the rig" line;
  - only members whose columns the towers house, or beams framing into one;
  - the roof's top stays the rig clearance under the beam.

  Column 003 stays exposed this delivery.
- **NEEDLE's terrace walk and seats** end at fins 019, 034 and 047. That's b2's terrace files; there are no fin portals.
- **Smallest fix per check failure** (the user, "why are you expanding scope again"); anything bigger goes to the
  second pass.
- **Massing:** NEEDLE's roof stones sit in the course gaps (tops at 750, 1,500, 2,250). The wraps are solid,
  ROOF_WRAP_PROJ 20.
- **Stadium wall:** 3,834 parts, so WALL_BUDGET 3,992 is unchanged.

**Second pass**
- a visible joint line at each of NEEDLE's course steps;
- the roof-seat suite (StopIteration on kit towers);
- the brace suite;
- the spine-light respacing on NEEDLE (6 of 12 stations left);
- the curb's look;
- splitting `seoul_roof_edges.py` and `seoul_roof_skin.py` (over 1,000 lines);
- housing column 003 plus the roof's return landing;
- the fork suites:
  - geom node gaps 0.101 to 4.211;
  - land, end chords at GUST and SKY GATE, and plates up to 0.34 off one face;
- `seoul_towers_crown_test` on kit towers (b2's);
- README 33.4 (the old towers and foot ring).

**First resume action:** resume the roofskin work on `b3-60-roofskin` (merge `origin/b3-60-roof` and the newest train).
Finish A and C, then E, F, B and G as the smallest fixes. Run `seoul_plan.py --check` once, then send the sha to b2.
Turn d's Stadium notes for b2's single writer brief are in `docs/detail-notes/60-towers/turn-d-brief.md`.

## b3: the Seoul stadium roof, the outside fixes and the DJ podium (briefs 50, 52, 53)

b3's durable state (docs/builders/README.md). Written 2026-11-07 at the session close-out by the replacement b3 (took
over at 017a21d9). The earlier b3 areas are in `b3-history-showcore.md` (briefs 41 and 42) and `b3-history-ordering.md`.

### The area
- **Test place:** TestPlace3 (Rojo 34875, checkout `~/Documents/MOONLIGHT/k-bbq-roblox-testplace3`). No Studio work
  was needed this session.
- **Owns:** the Seoul stadium roof (`studio/context/seoul_roof*.py`), the towers' feet apron
  (`seoul_towers_lobby_design.apron`), the Site's tower-face beds (`seoul_landscape*.py`), the outside seat and feet
  tests, and the stadium stage and DJ podium (s2's stadium files and the stadium DJ runtime in `studio/club`, brief 53).

### Live in MOONLIGHT
- **Roof and Site, main a02b5862, plan ae5fe30c6e7f (2026-11-07):** Roof 56,545 parts (from 48,972; 64 of 69 chunks;
  every brief 50 roof item), Site 17,706 (kerb beds). Locks PASS. Roof joints 1 offender, the known false reading at
  Skin21 rows 54984/54897 (brief 50 item 37a), coplanar 0.
- **Site kerb-bed joints fix:** live from main e23736d9, plan d4f7db12a036 (2026-11-07): Site 17,716 parts (+10, Kerbs1-3 only; tower-face beds vertex to vertex, wedge fills at gated convex corners, the 0.67 short face its own derived 0.143 bed; 3 brass lip rails re-split, same union). Locks PASS; Site joints offline 285 offenders and 2743 coplanar, the pre-bed base. Place 383,111 parts. Both Site grafts deleted; no grafts remain.
- **Brief 52 (main a22b513a):** the towers' foot apron and the 183 outside seats turned (see git history and DECISIONS).

### Branches (pushed)
| Branch | Sha | What | Next |
|---|---|---|---|
| b3-53 | f2940e39 | Brief 53 plan side: PODIUM_R 10.5 (dims, one name per value; FLOOR_BAND_ANCHOR_R keeps the bands at 12.0), DJ_SETS at archive 270 (main, plan yaw 180) and 90, Set01/02 with Reveal01/02 and 4 DjFront each, Spots Sets/Walk/Stage/Approach, interfaces() stageR, parapetR, djWalkR0/R1, djSets. Items 15 to 17 built: each set 8 facets (48 degrees), Kit-sized units on the counter top along the arc facing the centre, stands on the players' bearings, stand ring 26.96. Plan regenerated: Stadium 8,539 parts (from 8,451); dj walk least gaps 8.99, 7.19 and 7.19 against the half band 3.00; the only plan FAILs are b1's 2 Centre lines (fixed on b1-84). Suites: 26 pass; seoul_plan_check and seoul_production_plan fail on those FAILs and the numerics. Numerics NOT regenerated: generate_numerics refuses with an inventory mismatch (18 SharedFamilyScene files unlisted, 18 missing; no files removed), so the obsolete-file migration goes through the director (45 README step 3) | Fold b3-53-run; regenerate; numerics; full suite and gate; Play run of a swap (item 10); MOONLIGHT turn (Stadium, Production) |
| b3-53-run | 0c6c1f19 | Brief 53 runtime: DjRotation set rotation (runs of 1 to 4 tracks, keyed draw; the role passes back to back; the group walks to the same stands at the other set), DjSwaps per set (item 14: the 7-DJ roster and green-room swaps stay), VenueGeometry/VenueRun read Sets and Walk, StadiumBlastsPlan reads Spots.Stage, FloorSpots inner from Floor.InnerR; Kit: ShowVenueRotation.Set, hanmadang.Djs Run {1, 4} and WalkVia 90, Blasts.ParapetR/ParapetTop and Crowd.Spread.Inner removed. 22 suites PASS against 44d897bd's plan | Merge into b3-53; replace Kit WalkVia with a plan field Spots.Walk.Via from dims.DJ_WALK_VIA_DEG (one source); regenerate numerics after the merge |
| b3-50-kitcheck | 8d9adb04 | Deletes `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau`; its folders vanish | The director lands it at a planned serve restart |

Spent (merged or superseded, may be removed with the user's yes): b3-50-int, b3-50-roof/-spines/-edges/-deck/-skin/
-standins/-joined/-decisions, b3-52-feettest, b3-52-seattest, b3-52-beds (live), b3-docs-close; scratchpad worktrees of this session.

### Brief 53: the DJ podium (state and answers)
- Answers (docs/prompts/53-dj-podium.md): 1 two CDJ sets 180 apart; 2 10.5 m; 3 all 4 DJs at one set; 4 the group
  swaps after a random 1 to 4 tracks; 5 4 players + mixer, Kit.Detail sizes; 12 bands stay; 14 keep the 7-DJ roster
  and green-room swaps; 15 the gear angled along the counter's arc, each piece facing the centre; 16/17 each set 8
  facets, 48 degrees, centred on its bearing (the facet grid has vertices at 270 and 90, so 7 can't centre); the
  Kit-sized units stand on the counter top as at ECLIPSE (the archive's console box goes); the stand ring stays 26.96
  studs (djWalkR0/R1 23.965 to 29.965 unchanged).
- Gear fit: the run needs 20.68 studs (mixer 2, 4 CDJs 2.2, 2 laptops 2, 2 headphones 1.34, Kit gaps 3.20); 48
  degrees gives 24.57 at r_face 29.33. Player bearings about +-4.69 and +-9.57 degrees from the set's bearing.
- b1's item 84 (8 deck lasers on the free 18 + 36k slots, branch b1-84 from 44d897bd) clears 48-degree sets. b3-53's
  plan shows only b1's two Centre FAILs in seoul_production_rigchecks (units inside the walk band; the lowest beam
  over the podium edge's clearance), which b1-84 fixes by geometry. The turn carries b1-84: **b1-84 at 06db4db6**
  (base 44d897bd + b1-89a, on main at 60b936e9): plan ALL PASS, every Centre rigcheck passes (units at r 31.749, Deck
  Low derived at r 35, slots on the 36-degree grid outside each set's half-span). Its numerics are not regenerated:
  `generate_numerics --plain` fails an inventory mismatch, 18 SharedFamilyScene*.luau in PreparedNumerics not on the
  generated list, left by a one-sided numerics merge (list in b1's scratchpad num84.log). Regenerate once on the
  brief 53 train after folding b1-84 and the 48-degree sha; any obsolete-file removal goes through the director
  (45-precomputed-shows README step 3, Rojo rules).
- Still to do: README §33.2 "DJ platform" and §33.3 "Spots" lines (7222-7231, 7371, 7394-7395) for the two sets;
  VenueStage is 943 lines (near the split threshold); the group's walk starts at the track change (no earlier signal).

### Open items
1. **Brief 50 item 38:** 28 short lattice stations plus 2 (1 snapped, 1 end with no room for a cap) stay open; closing
   them needs a roll (visible) or a rule change. With the director and the user.
2. **Skin21 rows 54984/54897:** a known false joints reading (item 37a); the gate change was abandoned.
3. **Below's 7 stair corners:** real open joints (gaps about 1.99, hidden by small end wedges) the gate already catches,
   failing on main and not accepted; owned by the building code area. The director takes them to the user.
4. The short-face kerb bed (0.143 deep, derived) has a different section from the 0.1 beds, so the joints gate doesn't
   pair it with them; it physically fills the gap the gate probes (reported to the director).

### Next steps
1. Brief 53: finish item 17 on b3-53 if not done, fold b3-53-run, the Walk.Via field, regenerate and numerics, b1-84,
   full suite and gate, a Play run of a swap, then the Stadium and Production turn (expected diff from git log since
   the Stadium's and Production's last live builds).
2. The README lines for the podium; DECISIONS for brief 53 items 14 to 17.

## From b3-needle.md

## b3: NEEDLE and the stadium side of brief 60

b3's durable state for brief 60 (`docs/prompts/60-tower-redesign.md`), written 2026-11-10 at the overlapped
replacement (director-1). Earlier b3 work (brief 59 forks and tie) is in `docs/builders/w1.md` under "b3".

### The area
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

### Branches (all pushed; nothing merged to main)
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

### Decisions recorded in brief 60 that bind this area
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

### Open items and next steps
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
