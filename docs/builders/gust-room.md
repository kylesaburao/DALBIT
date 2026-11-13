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

- `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-room` on `gust-room-design` (off origin/main f857a47d4): the
  design note, its artifact source and this file; docs-only, lands through `tools/land.sh`.

## Live

Nothing of this area is live yet.

## In flight

- **The final design waits for the user's yes:** https://claude.ai/artifact/TZoY6q1SWzLpwyCWxnZL5T (version 2), source
  `docs/detail-notes/66/gust-room.html` and the note `gust-room-design.md` (709afcbc9, after three Sonnet judge rounds).
  Net +861 parts (1,413 added, 552 removed); the Building goes from 55,964 to 56,825. The direction was accepted at the
  draft (21.16 to 21.19). Nothing is built before the final yes. The build then follows note section 9's order.
- **Seam agreed with gust-hall** (note section 12; gust-hall's `docs/detail-notes/66/hall-park.md` section 1):
  - bridges at both ends at plate x 187.5 to 199.5, deck 2,030.8 to 2,032.0, starting 2.0 off the plate;
  - gust-room builds the 2.0 deck pieces (a TowerSteel frame with TowerOak boards) and the balustrade returns;
  - steps 20 out on the west face and the north face west of x 144, with gust-hall's floor at 2,001.1 meeting the
    risers;
  - the lift and stair tower at plate x 166.5 to 187.5, y 242 to 263;
  - the nearest columns are 24.84 and 26.9 past the risers.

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

## Open items

- The final yes. One open question is on the page: the seat height (tiers 2 high; recommended: keep; the
  alternative is eight tiers of 1.25 by 2.5, 267 more parts).
- **gust-sky:** retire or split the PortalSouth and PortalNorth updraft edges before the openings go live. It also owns
  `UpdraftRules.luau`, which reads the uncut `Plan.TELESCOPES` and `Plan.LEAN_RAILS`.
- **b6:** grow the `Junction` keep-out by the steps.
- `plans/render_plan.py` and its sheet stay stale at the corridor's ends until its Rust rewrite. The telescope and rail
  cut goes through `Kit.Room.Gate` on the user's word (21.19).
- Settled offline (the mock build):
  - the fins stand 0.327 outside the plate today, 480 parts;
  - the edge bands are 56 parts;
  - the lean rails and telescopes are in `Portal/Garden`;
  - no code moves the fins.
