# gust-room: MOONLIGHT's outer walls made into a room of GUST's junction storey (brief 66 answers 20, 21)

Started 2026-11-13 by dir1 (a second director session under the main director dir-1). Reports to dir1 as `main`.
Runs on Opus; fine physical design goes to Fable design subagents, judges are Sonnet (`.claude/agents/builder.md`).

## The area

- **Owns:** the Building's outer walls, now standing inside GUST's junction storey J, turned into a room integrated with
  GUST rather than a building inside a building: their design, then their build at its own MOONLIGHT turn.
- **The user's words** (`docs/prompts/66-moonlight-move.md`): answer 20 ("the original MOONLIGHT facade should be
  transitioned into something else like its own room, rather than a building inside a building"), answer 21 ("Follow
  up work in 2nd pass would be converting the moonlight walls into something more integrated to the rest of Gust"),
  answer 22 (the walls' conversion comes after the move), answer 23 (nothing opaque between MOONLIGHT and the outside on
  J's faces), answer 24 (NPC doors and passages walkable at `Kit.Npc.AgentRadius` on the turned frame; the preserved
  interior is not moved without the user's word).
- **Files (today's owners of the outer walls, all in `studio/build`):**
  - `Build/init.luau` `Systems.Envelope` (`Facade.mainLines`: South, North, West, WingSouth, WingNorth, East;
    `Facade.lowerLines`: LowerSouth, LowerSouthPortal, LowerSouthWing, LowerNorth, LowerNorthPortal, LowerNorthWing,
    LowerWest, LowerEast), 816 parts in `building.sums`, fins still built;
  - `Systems.Structure`'s deck edge bands (EdgeSouth, EdgeNorth, EdgeWest, EdgeEast on MegaDeckBelow and MegaDeckAbove)
    and the six `FacadeLedge_*`;
  - `Systems.Portal`'s `SouthEnd` and `NorthEnd` (`Facade.portalEnd`, plate x 144 to 200 at y 0 and 240) and its glass
    lines `GlassInterior` (x 144) and `GlassEast` (x 200);
  - `Build/Facade.luau`, `Build/Structure.luau` (edge bands), `Build/Walls.luau` where a wall changes.
  The Building's changes merge to main only at this area's MOONLIGHT turn.
- **Does not own:** the hall and park round the building (gust-hall), the Building's frame and NPC walks (gust-sky,
  under dir-1), the J facade build (b6; spec `docs/detail-notes/66/facade-detail.md`, accepted), the preserved interior.

## Worktrees and branches

All under `/Users/kyle/Documents/MOONLIGHT/`:
- `k-bbq-roblox-gust-room` on `gust-room-design`: the design note and page
  (`docs/detail-notes/66/gust-room-design.md`, `gust-room.html`) and this file. Docs only; lands through `tools/land.sh`.
- `k-bbq-roblox-gust-room-build` on `gust-room-build`: **the integration branch**, 31cbea435, branched from a26fee624
  and not rebased since. It merges the skeleton (2beabb436) and four packages:
  - shell 75394f668 (`-shell`);
  - cladding b66f77478 (`-clad`);
  - steps 6246e0631 (`-steps`);
  - corridor ends 164770f14 (`-ends`, the 12-clear version on top of ac094db48).
  The package worktrees `k-bbq-roblox-gust-room-{clad,shell,steps,ends}` are folded in and can be removed once it lands.
- `k-bbq-roblox-gust-room-xupdraft` (`gust-room-xupdraft`): gust-sky's UpdraftRules corridor-end cut, uncommitted, as
  the patch `<scratchpad>/gust-room-xupdraft.patch`. gust-sky approved it, and it stacks F6 (the portal edges'
  retirement) on top for the walls turn. It reads `Kit.Room`, so it lands with or after the build.
- `k-bbq-roblox-gust-room-xjunction` (`gust-room-xjunction`): b6's Junction keep-out growth for the steps, uncommitted,
  for b6's review. Its implementer was still running at this note; dir1 routes the diff to b6.

## Live

Nothing of this area's build is live. The design is on main: the note, the page and this file.

## In flight

- **The spec:** the user accepted the design (brief 66 21.23, "Accept, build it", "5 tiers, 2 high"), at
  https://claude.ai/artifact/TZoY6q1SWzLpwyCWxnZL5T. Two later changes are in the note and the page's DATA:
  - **Section 13, the joins audit** under rules.md "Designed joins and grafts" (21.28). It adds cheeks, corners, a
    backing and quoins, runs the frame caps full height, and makes the corridor ends take the bridge's sections. dir1
    ruled these the rule's required resolution; the user needn't approve them separately.
  - **Section 14, the 12-clear opening** (dir1's ruling from 21.19 and the 12 primary-route standard).
    `Kit.Room.GateClear` = Plan.CLEAR_PRIMARY; `Kit.Room.Gate` 187.1..199.1, its east face at the post standing on the
    wing's end mullion; `GateRail` 0.4; posts 186.7..187.1 and 199.1..199.7; deck and bridge 186.7..199.5; guard lines
    186.9 and 199.3; `LeanRailEnd` 186.85. gust-hall agreed every number and quotes the same Kit names.
- **The build** (note section 9's order):
  - Rows: Structure 387, Envelope 336, Room 884, Room/Steps 534, Portal 820, Portal/Garden 848. The net is +882
    against the spec's 55,964 base. The mock's own base is 55,954; reconcile the two at the integration count.
  - The mock joints and coplanar check was 0 and 0 on shell, cladding and ends; the steps implementer saw 0 and 0 on
    its trial merge.
  - Seats: the mock's 678 becomes 870 (+192 pads, players only; no NPC group covers Room).
  - Each package alone fails coplanar only against what the shell removes, so they land together.
- **Next:**
  1. When dir1 says turn A is live, rebase `gust-room-build` on main and send dir1 the sha for the folder recheck
     (437c09ff6 to 22d16813a was clean).
  2. On the rebased tip, run joints_mock_test, mock_snapshot (Slice SAME) and build_mock_test once, and fix the
     Facade comments on `lowerLines` and `noFins`, which still describe fins.
  3. Take TestPlace (port 34874, the Building only; dir-1 moves the checkout) for a sibling build. That covers the
     route gate at `Kit.Npc.AgentRadius` in Play (answer 24) and the part count.
  4. The MOONLIGHT turn, possibly shared with sky-rain's mask and turn B if all are proven together (dir1). The
     expected diff lists every studio/build and studio/context commit since building.sums' last live build, turn A's
     included. The gate runs once through land.sh at the turn.

## The user's answers that bind the design (brief 66, "The hall, park and walls interview")

- 21.4 "Clad in GUST's finish": solid parts only (deck edges, spandrels, posts, frames; the director's call from answer
  23); MOONLIGHT's glass stays clear; the bronze fins go.
- 21.8 "Stepped seating": wide sittable stone steps along the base (2,001 to 2,012), facing the park; the park side with
  gust-hall. The steps stand outside the plate.
- 21.9 "Keep it tinted": the lower floor's EclipseGlass band stays.
- 21.10 "Lift and stair only": no doorway from the park into MOONLIGHT.
- 21.11 "No sign".
- Ownership (dir1, confirmed by dir-1): gust-room designs and builds the corridor's (the portal's) ends with the
  balustrade opening where gust-hall's bridges (21.1) attach; gust-sky keeps the updraft edges' retirement (F6) and the
  NPC and route side. gust-hall owns the bridges, balconies, park lift and stair (21.2, 21.3), the columns (21.6, 21.7)
  and the hall's ceiling (21.12). sky-rain owns rain decided at build time (21.5); nothing of the Building opens to the
  sky.

## Build progress after turn A (2026-11-13, later)

- **The build is rebased on main after turn A.** `gust-room-build` is at b4c1ae60b, with the Facade comment fix
  52af4b39c on top.
  - Offline: joints and coplanar 0/0, mock_snapshot (Slice, Context, District and GroundHall SAME), build_mock_test
    PASS.
  - Mock Building: 56,009 to 56,891.
  - Live after turn A: 56,019 (sums 0dd53567c), so the expected count is 56,901 before detail.
- **TestPlace first proof of b4c1ae60b:** an Opus building helper ran the sibling build and swap.
  - The six walls rows match.
  - Locks PASS, with the Building as the only root.
  - The Building is 56,901 rows and 55,816 parts; Workspace holds 257,597 parts.
  - Seats: 870, 192 of them in Room/Steps.
  - The backup `ServerStorage.Building_PreGustRoom` is kept until the Play.
  - Kit.Arrival isn't Site, so the swapped Building has no spawn. The playtest starts at the house lobby on 151.
- **TestPlace sync:**
  - Stale folders (studio/club/client, DalbitShared) were fixed by dir-1's ZzProbe files.
  - 29 stale Hanmadang* copies were deleted, then the unmapped 19-script second `DalbitClub.PreparedNumerics`
    folder.
  - The real dump compare is clean (`/private/tmp/moonlight-director/cmp3.out`).
  - Next: dir-1 removes the probes, then a new `playtest` walks dir1's routes: the W and NW steps with their pads,
    the corridor ends' 12-clear openings and the court. Report the playtest agent's name to dir1. TestPlace has
    the Building only, so the court may have no floor there.
- **Junction diff, for b6:** being reworked (same worktree `-xjunction`).
  - A separate Kit commit raises `Kit.Room.KeepOut.StepsW/StepsN` z1 to the top tread plus a seated player's height
    (dir1's ruling: follow the spec).
  - The Junction commit then sits on top, with clippy.
  - Then send dir1 both shas, the patch path and the deploy lines (no generated row changes).
- **Near-view detail (the user: "the plan/design is the high level, the actual roblox build should have high
  detail")** is in design note section 15 and the page's `DATA.detail` (gust-room-design 616aff816, Fable).
  - Classes added: kjoint 96, capjoint 112, bandplate 316, anose 120, tnose 80, tjoint 135, cheekjoint 8,
    padcleat 384, padline 384, postcap 4, guardclamp 16, threshold 2. Total +1,657; the Building becomes about
    58,558.
  - Open, to dir1:
    - `bandplate` in `TowerAccentMetalGust` through a new role `Kit.Room.Finish.Fixing` changes how the accepted
      band reads, so it's the user's call.
    - Several strips stand `COPLANAR_SET` (0.02) past the plate or steps keep-out, as declared contacts; b6 rules
      on its "grown by 0".
    - A `kjoint` meets gust-hall's floor course ends; its fix is to stop those ends 0.02 short, which needs gust-hall
      to agree.
    - Pads need a no-collide flag in `Room.PartSpec`.
  - Then one Opus implementer package on `gust-room-build`, then the final TestPlace build, route gate and count,
    then the MOONLIGHT slot.

## Hand-over state (2026-11-13, the first gust-room at about 424k tokens; dir1's overlapped replacement)

- **Integration:** `gust-room-build` is rebased on main after turn A: b4c1ae60b, plus the Facade comments in
  52af4b39c.
  - The near-view **detail package** is in flight in that worktree. Its implementer is the Opus `ad1d43558f3dd2eda`.
    It builds all 1,657 parts (the user, 21.30: "GUST's titanium" bandplates via `Kit.Room.Finish.Fixing`, Detailed)
    with `Kit.Room.Proud` = `Kit.Detail.COPLANAR_SET`.
  - Expected Building: live 56,019 (sums 0dd53567c) + 882 + 1,657 = 58,558.
  - Read its hand-back, then merge `gust-room-xjunction`'s Kit commit **79dff28d4** (the steps' keep-out z1 = top
    tread + `Plan.AVATAR_H`) into `gust-room-build`.
- **b6's four conditions** (approved gust-room-xjunction 5438ba16b and 79dff28d4):
  1. The overreach entries live on the Building side (`Room.clear` and `RoomSteps`'s `PAST`): an exact per-part
     table, each entry equal to `Kit.Detail.COPLANAR_SET`, printing ACCEPTED and failing beyond it. The detail
     package was told to add them for kjoint, capjoint and cheekjoint.
  2. Before landing, run `towers --check` on the rebased base: 0 files differ. Land with or after gust-room-build's
     Kit.Room, never before.
  3. `Kit.Room.KeepOut` must read Static under b5's option A (main 2f7f0ad75). Test it on a base that includes that.
  4. Soffit slab 826 (1,999 to 2,001) reaches 1 into the plate keep-out's bottom. My reading: this is the move's
     declared contact, the lower deck's bottom stud buried in J's 2-thick slab (move plan F3). That is mass inside
     mass with no face showing, so it should be recorded as a known invisible overlap. Confirm in MOONLIGHT's sibling
     build. If a face shows, it's gust-sky's fix.
  - The patch is `<scratchpad>/gust-room-xjunction.patch`. Its deploy lines: no generated row changes (cache keys
    change once, rows identical).
- **UpdraftRules patch** (`<scratchpad>/gust-room-xupdraft.patch`, gust-sky approved): gust-sky stacks **F6** (the
  PortalSouth and PortalNorth edges retired) on it. **F6 ships in the same turn as the walls.** TestPlace proved
  it's required: the PortalNorth net carries players off the NW and north steps, and off the decks' outer edges.
- **TestPlace (port 34874, placeId 135283198056591, Building only):**
  - The first proof of b4c1ae60b is built and swapped; the backup `ServerStorage.Building_PreGustRoom` is kept.
  - Sync is clean (cmp3).
  - Play, run by the Sonnet `playtest` a1d398c681f568a46:
    - west steps PASS: aisle, a pad seats facing west, tread;
    - NW and north steps FAIL, from the updraft only (F6);
    - both corridor ends PASS through the 12-clear openings (x 197.7 north stops 1.4 short beside the post; not a
      gate target);
    - court not testable (no slab); no errors.
  - The route gate didn't finish with NPC and club scripts running (179 of 334 targets in about 40 minutes).
- **Next, on the final candidate** (detail merged + 79dff28d4), ask dir1 for TestPlace's move, then:
  1. the folder check and the Source-size check;
  2. the sibling build and count;
  3. the route gate on a new playtest **with NPC Life and the club scripts disabled from the start**, every door,
     lift and bookcase set as the baseline had them (gates.md rule; partial counts written as it goes). The bar is 0
     FAIL beyond the 334-target baseline, with both controls behaving;
  4. then ask dir1 for the MOONLIGHT slot. The turn may share with sky-rain's mask and turn B, if all are proven
     together. Its expected diff lists every studio/build and studio/context commit since building.sums' last live
     build.

## Open items

- **For dir-1's builders:**
  - gust-sky: F6, the portal updraft edges' retirement, must land with the openings.
  - b6: the Junction keep-out grows by the steps, `Kit.Room.KeepOut.StepsW` and `StepsN` (x1 144.6, which includes
    the cheek).
- **render_plan:** `plans/render_plan.py` and its sheet stay stale at the corridor's ends until its Rust rewrite.
  The cut goes through `Kit.Room` on the user's word (21.19).
- **Splits outside this brief:** `Kit.luau` (about 18k lines) and `Build/init.luau` (about 5.6k) are past the split
  rule.
- **Checked offline on the mock build:**
  - The fins stood 0.327 outside the plate and were 480 parts.
  - The edge bands were 56 parts.
  - The lean rails and telescopes are in Portal/Garden.
  - No code moved the fins.
