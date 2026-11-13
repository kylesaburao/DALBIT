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

- The first-look draft (the user: "show me a draft/mockup first as I want to see before committing build effort to
  it"): https://claude.ai/artifact/TZoY6q1SWzLpwyCWxnZL5T, source `docs/detail-notes/66/gust-room.html` with the rough
  note `gust-room-design.md` (a451daa7f). It waits for the user's word. No build effort (no implementers, Build or Kit
  edits, or test-place builds) until the user accepts it; then Sonnet judge rounds (at most 5) against the user's notes
  and the full element tables, then the build.
- The seam agreed with gust-hall (note section 12): bridges at both ends at plate x 187.5 to 199.5, hung from the
  ceiling, starting 2.0 off the plate; gust-room builds the 2.0 deck piece and the balustrade returns; steps 20 out on
  the west face and the north face west of x 144; the lift and stair tower at plate x 166.5 to 187.5, y 242 to 263.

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

- The draft's nine questions wait for the user (stone, upper band, glass on HWA's blank walls, step size, faces,
  seats, corridor ends, detailed or lean, the glass material).
- The corridor openings go live only after gust-sky splits or retires the PortalSouth and PortalNorth updraft edges.
- To be checked in the place: the fins' tips compute to about 0.3 outside the plate; the edge-band count (56) and the
  sums row of the lean rails and telescopes are estimates.
- The draft was render-checked at desktop width in the dark scheme only; its figure 5 draws the lift box schematically.
