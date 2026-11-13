# Brief 66: MOONLIGHT's walls as a room of GUST (gust-room's design, rough note for the first look)

**Status: a draft for the user's first look** (the user: "show me a draft/mockup first"). Nothing is built. The page
is `docs/detail-notes/66/gust-room.html`; its embedded `DATA` table governs, and this note is written from it. The
full element tables (class, key, constructor, size, place, contacts) follow after the user has seen the draft.

Answers it works to: brief 66 answers 3, 20, 21, 21.1, 21.4, 21.8 to 21.11, 23, 24.

## 0. Findings that change the brief's wording

1. **The fins are still built**: 160 fins, 3 parts each (a box and two root wedges), 480 of Envelope's 816 parts.
   Counted from `Facade.bayRuns`; the remaining 336 (glass, sills, heads, mullions, corner posts) sum to the row.
2. **The fins' tips stand about 0.3 outside the plate today** (computed, to be checked in the place: a `Fin_*`
   part's bounds against the plate edge). The fin runs `FIN_DEPTH` 3.2 at 25 degrees from the mullion's outer face,
   2.7 inside the edge: 3.2 x cos 25 = 2.9. So "nothing of the building stands outside the plate" holds only once
   they go.
3. **No code moves the fins.** `Kit.Motion` and `Build/Ambient.client.luau` hold no fin motion (grep). The README's
   "facade fins drift with the sun" (sections 1, 13) describes nothing built. To be checked by gust-sky.
4. **The view improves.** Looking square at the glass, a fin covers about 1.9 of every 6 studs (32%). The design puts
   nothing wider than the 0.3 mullion in front of view glass.
5. **The base is no longer inside the plate.** Answer 21.8's steps stand in the court; fixed limit 1 is lifted for
   them only.

## 1. What the walls are today

| Constructor | Key | Parts | What |
|---|---|---|---|
| `Systems.Envelope` | `Glass<line>` x 14 | 336 | Glass, sill, head, mullions, corner posts: 6 main lines (156), 8 lower lines (180) |
| `Systems.Envelope` | `Fins<line>` x 8 | 480 | 142 fins over both floors, 18 under the portal |
| `Systems.Structure` | `MegaDeckBelow/Edge*`, `MegaDeckAbove/Edge*` | about 56 (estimate) | Board-formed bands 0.15 thick on the plate edge with a brass line |
| `Systems.Structure` | `MainSlab` edge, `FacadeLedge_*` | 6 ledges | Bare concrete to the plate edge |
| `Systems.Portal` | `SouthEnd`, `NorthEnd` | 2 each | Balustrade shoe and glass, 0.8 in from the edge, x 144 to 200 |
| `Systems.Lower` | `Walls/Perimeter*_Hwa` | unchanged | HWA's solid walls, 3.3 to 5 in from the edge |

## 2. The concept

MOONLIGHT's outside stops being a facade and becomes the hall's inner wall, made of the four things GUST's outer
glass wall is made of on its court side: a stone base, steel frames, oak, and a hidden warm line at the head, at the
same levels (kerb 2,002.5, cross-bar 2,032, lip 2,090, cove 2,090.4 to 2,092). The base steps down into the park as
stone sitting steps. Glass stays clear, the tinted band stays, and nothing is added in front of view glass.

## 3. The wall, by band (all faces; plate edge is depth 0, depth grows inward)

| Band | Levels | Becomes | Finish | Depth |
|---|---|---|---|---|
| Steps (W; N west of x 144) | 2,001 to 2,011 | 5 tiers, rise 2, tread 4, run 20 outside the plate; aisles 6 wide (rise 1, tread 2) about every 36; oak seat pads 4 x 2 on tiers 2 to 5 | TowerConcrete, TowerJoint, TowerOak | -20 to 0 |
| Base (S, E, N east of x 144) | 2,001 to 2,012 | Kerb to 2,002.5, two courses of panels one bay (6) long with joints, cap 2,011 to 2,012 | TowerConcrete, TowerJoint | 0 to 0.4 |
| Lower tier, HWA | 2,012 to 2,028 | Open question 3: the no-view glass as oak panels (the existing `tints` option of `Facade.bayRuns`; 0 parts) | TowerOak | as built |
| Lower tier, ECLIPSE and UMBRA | 2,012 to 2,028 | Unchanged (21.9) | EclipseGlass | as built |
| Slab band | 2,028 to 2,032.6 (2,032 across the corridor) | One steel fascia a run | TowerSteel | 0 to 0.4 |
| Main tier | 2,032.6 to 2,080 | Glass unchanged; fins removed; a steel cap 0.3 wide on each mullion's outer face | TowerSteel | 2.5 to 2.7 |
| Upper band | 2,080 to 2,092 | Lintel to 2,082; oak field with a batten on each mullion line to 2,090; lip 2,090 to 2,090.4; recessed cove to 2,092 | TowerSteel, TowerOak, TowerGlow | 0 to 0.5 |

To make room inside the plate, the deck bodies and the main slab's edge are set back 0.4 to 0.5 from the plate edge
(a new `Kit.Detail` value; at the corridor ends the slab stays under the balustrade shoe, which starts at 0.5).
The existing 0.15 edge bands are removed, so no new face is coplanar with an old one of another finish.

## 4. The corridor's ends (21.1; gust-room's by dir1's call)

- Opening 12 clear at x 187.5 to 199.5 on both ends, in line with the corridor's east walk beside the wing glass.
  The balustrade's shoe and glass become two runs with a steel end post each side and return 0.8 to the plate edge.
- `Plan.LEAN_RAILS` spans the whole end and `Plan.TELESCOPES` has one at x 192 in the opening. Both come from frozen
  `render_plan.py`. Cheapest route: one Kit value for the opening's span that `Facade.portalEnd`, the lean rail and
  the telescope loop read (clip, skip). Leaving a Plan-placed telescope out needs the user's word (open question 7).
- The bridge (gust-hall's): deck top 2,032, proposed to bear on the steel band at the plate edge as a declared
  contact; its guards start at the balustrade's returns. Numbers pending from gust-hall.
- **Order:** the opening goes live only after gust-sky splits or retires `PortalSouth` and `PortalNorth` (their
  bands cover the whole end and would carry a player off the bridge).

## 5. Seats on the steps

House seats are `Seat` parts made by `Kit.boxAt(..., { className = "Seat" })` (`Furniture.luau`); NPC seating comes
from Plan through `SeatGroups`. The pads are `Seat` parts for players only: 228 (W 144, N 84) beside the Building's
650. NPCs do not reach the park (21.10), so the NPC registry is untouched.

## 6. Views and answer 23; NPC paths

No piece stands between view glass and J's faces except caps on existing mullions, within their width. No door,
passage or route changes (21.10); nothing for answer 24 to re-test except the corridor's east walk at the opening.

## 7. Part delta (draft)

Detailed +712 net (removed 536, added 1,248); lean -86. Rows of `building.sums` that change: Envelope, Structure,
Portal, the Portal zone row holding the lean rails and telescopes (to be confirmed), and a new row for the steps
(proposed `Systems.RoomSteps`, in the Building on its frame, so the seats are Luau; b6's `Junction` keep-out grows by
the steps' run on W and N). `Build.slice` uses `megaDeck`, `facadeBays` with fins and `portalEnd`: the new behaviour
goes behind options the slice does not pass, so `vertical-slice.sums` stays; if that proves awkward, re-baselining
the slice is a question for the user.

## 8. Files the build touches

`Build/init.luau` (Structure, Envelope, Portal, the lean rail and telescope loop, a new steps system),
`Build/Facade.luau`, `Build/Structure.luau`, `Kit.luau` (Detail values, the opening's span), `Snapshot`/
`building.sums`, `studio/gates/joints.luau` EXEMPT entries for `GlassLower*` (checked for an opaque panel),
`Build/Architecture.luau` `facadePaths` (reads `mainLines`; unchanged), `studio/player/client/UpdraftRules.luau` and
its tests (gust-sky), README sections 1, 5, 13, 18, 32. No Plan change.

## 9. Open questions for the user

Word for word the page's `DATA.questions` (9 items): the stone; the upper band; the glass over HWA's blank walls
(HWA's solid walls stay); the steps' size; which faces; sitting; the corridor's ends; detailed or lean; MOONLIGHT's
glass material (F8). Each carries its options and one recommended answer there.

## 10. Seam with gust-hall (sent, replies pending)

Park floor meets the first riser at x -20 (W) and y 260 (N) at 2,001; columns 6 clear of it (x <= -26, y >= 266);
lift and stair clear of x 187.5 to 199.5 at the ends and of the N steps (x < 144); the wall carries no light
sources, the hall's light washes it; F8 for its glass lift and guards.

## 11. gust-hall's reply (2026-11-13) and what it changes

- Bridges: 14 wide at plate x 150.06 to 164.06 (the one bay clear of J's X braces), deck 2,030.8 to 2,032.0, hung
  from the ceiling, starting 2.0 off the plate; the 2.0 of deck between is gust-room's. No bearing on the building.
  That span lands on loungers at x 150, 157, 164, tables at 153.5, 160.5 and an umbrella at each end (Plan-placed).
  North end only: a landing deck at 2,032 over plate x 164.06 to 199, y 242 to 254. Page question 7 carries the
  choice; the drawn opening (x 187.5 to 199.5) steps onto such a deck.
- West: a 10-wide base strip is kept for steps; first columns 12.6 off the plate. North, south, east: a promenade 2
  to 14 off the plate. The drawn 20 run on W and the N steps need the park to give way (page question 5); the
  fallback inside 10 is four tiers of rise 2, tread 2.5 with a 3-high wall above.
- Floor 2,001.1 from 2.0 off the plate; nothing tall within 10; no light aimed at the building; ceiling pieces
  unchanged, new beams stop at the trimmers.

## 12. Agreed with gust-hall (its later messages, 2026-11-13; supersedes section 11's bridge, strip and promenade)

- Bridges at both ends: plate x 187.5 to 199.5, 12 wide, deck 2,030.8 to 2,032.0, hung on 0.4 rods, starting at
  plate y 242 and y -2. They do not touch the building. gust-room builds the first 2.0: a deck piece y 240 to 242
  (and 0 to -2), top 2,032.0, 1.2 thick, with the balustrade's returns; gust-hall's deck butts its end face and its
  guards (3.5 high, centre lines x 187.7 and 199.3) start there. No landing deck; no lounger is touched.
- Steps: run 20 on W and on N west of x 144 with the NW wrap stands. The park floor (TowerPave, 2,001.1) meets the
  first riser, and is carried to the plate edge on S, E and N east of x 144, butting the kerb's face. Promenade W at
  x -32 to -20; N at y 263 to 275. Nearest columns: W line at x -44.84 (y 11.68, 42.26, 72.84, 103.42, 134, 164.58,
  195.16, 225.74), N row at y 286.9. Its floor courses run to the first riser on those y lines; the steps' aisles
  may be set on some of them (to settle with the element table).
- North end: lift and stair tower at plate x 166.5 to 187.5, y 242 to 263, with a gallery at 2,032 joining the
  bridge's west edge; the west return at x 187.5 ends at y 242 where gust-hall's gallery guard takes over. The
  balustrade stays whole west of x 187.5.
- The trimmer ring and every accepted ceiling piece stay; 21.12 adds cross beams no nearer the plate than the
  trimmers.
- Still the user's (gust-hall's question): each bridge's balcony through J's glass.
