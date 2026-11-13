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

- The design (dir1's brief, 2026-11-13): a Fable design subagent, Sonnet judge rounds (at most 5), one design artifact
  for the user with a recommended answer on each open item. The build follows the user's acceptance.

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

- None recorded yet.
