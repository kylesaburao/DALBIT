# MOONLIGHT's move into GUST's junction storey: the plan (brief 66)

Planning only; nothing is built or moved by this document. Render: [`move-fit.svg`](move-fit.svg) (the fit in plan,
and a section). Sources: brief 66 and brief 64 items 12, 18 to 35; the accepted study
`docs/detail-notes/64/facade-3d.html` (html line numbers as at main 51a609901); `studio/Workspace.README.lua` sections
2, 3, 5, 6, 20 to 27, 32 and 33; the crate `tools/rs/seoul-facades`; MOONLIGHT read-only (a `studio-reader` helper and
b6's reads); two helpers' surveys of the repo. Numbers I did not measure myself are marked with who measured them.

## 1. What the user decided

- "gust sky section takes moonlight move, not a new area that would be replaced later on by the move"; "Plan the move
  now".
- "the internal structure is preserved but the facade is allowed to take the design of gust sky section (with more
  detail applied because the players are directly in view of it)".
- Brief 64 item 21, on the junction's height: "Full 92": the storey runs 2,000 to 2,092, "holding MOONLIGHT's two
  floors".

## 2. The two things being joined

**The building** (`Workspace.Dalbit.Building`, built by `studio/build` from `Plan.luau` and `Kit.luau`):
- a 240 x 240 plate; section 92 tall: lower mega-deck -12 to 0, lower floor 0, main floor 20, soffit 68, upper
  mega-deck 68 to 80 (README section 3);
- eight 16-diameter mega-columns and a centre cruciform; a 48 x 48 core at plan x 44 to 92, y 116 to 164 with six
  lifts in two banks either side of a 20 x 32 lobby, the same on both floors;
- the open-air portal at x 144 to 200, full depth, its north and south ends open with a balustrade; the east wing at
  x 200 to 240;
- its outside today: glass 3 inside the slab edge, dark bronze fins every 6, the two decks' edge bands;
- 55,917 parts (docs/STATE.md); it stands at plan (0..240, 0..240), datum world Y 0.

**The storey** (GUST's J, `Workspace.DalbitSeoul.Towers.Gust`, built by b6's Rust crate from the study):
- an octagon 435 x 325 with chamfer legs of 40.2 (html 760), about 138,100 square studs, its long axis 89.072 degrees
  from plan east (the tower's 29.072 turn plus the block's 60), centred on GUST's axis at plan (1460.116, 231.491);
- floor: block 2's slab, top at z 2,001 (html 826); head: the junction roof slab's underside at 2,092 (html 839);
- walls: the study's warm prism (html 836), built as eight opaque Neon panels; outside them bronze posts at about 32,
  X braces on the main faces and a bronze ring at mid-height (html 846 to 858);
- inside: only the 37-part `SkyFloor` lift lobby at the axis (GUST's core bank: `Lobby` at the street, `SkyFloor` at
  2,001, two doors);
- outside: the planted ring on block 2's top, 30 wide, then the eave band. b6 measured in MOONLIGHT: the ring's slab is
  flat at J's floor level on all four chamfer faces and about 94% of the main faces; planted beds up to 22.6 tall and
  the posts stand in the strip next to J; nothing stops a player walking from the slab out onto the sloping band; the
  band's guard is continuous, 5 high.

**One frame already.** The megatall and the Seoul development share one plan frame and one datum: the street is
world Y -2,000 at both, and J's floor is world Y 1. GUST's axis is about 1,340 studs east of the building's centre.

## 3. The proposal in one paragraph

Move the building by translation only, with no turn, so that its east lift bank stands on GUST's axis, and raise it 12
so its 92-stud section fills the storey exactly (deck bottom at 2,000, lower floor at 2,012, main floor at 2,032, deck
top at 2,092 under the roof). Everything inside its glass moves as built. Its bronze fins go; J's faces become the
outside, in GUST's sky-section design, glazed and detailed for a player standing next to them. The slab between the
plate and the facade becomes a court at 2,001, level with the ring. The house's six lifts become GUST's core lifts:
G in GUST's ground hall, 150 and 151 in the building. GUST's own two-door `SkyFloor` stop retires.

## 4. The fit, and where it doesn't fit

Placement: the plate's south-west corner at plan (1375.616, 97.991), so plan (84.5, 133.5), the middle of the east
bank's centre shaft, is on the axis. The building frame is then X0 1375.616, Y0 12, Z0 -97.991, no yaw.

| # | Where it doesn't fit as it is | Proposed answer |
|---|---|---|
| F1 | **Turn.** J's axes stand 89.072 degrees from the plate's. Turning the building to match breaks every plan-rectangle test and saved zone that assumes plan axes (the club's and UMBRA's boxes, music rooms, profile areas, the dance HUD, haze, the show compiler's zones). | No turn. The plate keeps north as north, 0.928 degrees off J's faces. Its corners stand 80.2 (south-west), 4.9 (south-east), 8.7 (north-east) and 76.3 (north-west) from J's face. The sunset still falls on the west glass. |
| F2 | **The east side is tight.** With the lift bank on the axis the east wing's slab edge is 4.9 to 8.7 from the facade. | Accept: the east wing's window bar looks out through the facade from close up. The alternative (plate centred, 42.5 each side east and west) puts GUST's axis on the centre column and the lifts 52 off the tower's axis. |
| F3 | **Height.** The building is 92 tall and the storey 92 (2,000 to 2,092), but the slab's top is at 2,001 and the lift row at 2,001. | Y0 12, the user's "Full 92". The lower deck's bottom stud sits inside b6's slab (buried, a declared contact) and the upper deck's top meets the roof's underside. The lifts stop at 2,012 (150) and 2,032 (151), not 2,001. |
| F4 | **GUST's `SkyFloor` lobby and the shell b6 plans round it (item 30.3)** stand where the east lift bank lands. | They are removed; item 30.3's sky-stop shell is not built for GUST. |
| F5 | **The fins.** The building's outside is glass behind bronze fins on the plate's edge. | The fins go (the user's direction). The building's glass stays: it is where its rooms end (the east wing is a glazed pavilion, ECLIPSE and UMBRA look out through black glass). The decks' edge bands stay as the building's structure. |
| F6 | **The portal is open-air.** Its two ends open to the sky and the wind, with a balustrade and updraft edges. Inside a glazed J they open onto the court. | The portal stays as built and opens onto the court. Its two updraft edges retire: a fall from an end lands on the court 31 below, as a fall into the stair void lands on the lower floor. |
| F7 | **The band between the plate and the facade**: 80 wide on the west, 111 on the north, 84 on the south, 5 to 9 on the east, about 80,500 square studs at 2,001, 11 below the lower floor and 31 below the main floor. Nothing in the building reaches it. | A court at the slab's level, a Korean garden seen from every window, built in a later phase (section 9). It is reached by a stair from each end of the portal (question 6) and it opens onto the ring. Until that phase it is a bare slab, seen but not reached. |
| F8 | **Glass behind glass.** Roblox does not draw transparent parts seen through a Glass-material part (Kit's Glass note). The building's own glass, EclipseGlass and glassware would vanish seen through a Glass facade. | J's glazing uses a transparent finish that draws what is behind it, chosen from existing Kit entries and tried in a test place before the build; if none exists it is a Kit question for the user. |
| F9 | **The study's mid-height ring** (2,045 to 2,048, "the floor between the storey's two levels", html 846) is 13 above the main floor at 2,032. | Keep it as drawn, as the facade's transom. It crosses no floor and stands above head height on both floors. |

Nothing else in the building changes: the Plan is untouched, so `plans/render_plan.py` is not run and no Python changes.

## 5. The facade: GUST's sky-section design at near-view detail

The study's pieces all stay at their places and sizes: the posts, the X braces, the mid ring and its line, the roof,
its eave and lip (the lip ring is a show fixture and is not touched). What changes and what is added:

| Piece | Study | Near view (proposed) |
|---|---|---|
| The warm prism | One glowing surface per face, standing in for lit rooms | Clear glazing in each of the 46 post bays: panes about 8 wide in three tiers (to the main floor's level, to the mid ring, to the roof), with bronze mullions and transoms. The warmth comes from the building's own light and the court's. Item 20 lists this kind of swap ("canvas room textures... become real game objects"); it still changes the storey's look from far off, so it is question 3. |
| Posts | A plain box each | A base shoe and a cap at the slab and the roof, and a glazing bead each side |
| X braces | Plain boxes | Node plates where they cross and where they meet the slab and roof |
| Sill and head | None | A stone kerb at the slab, a bronze head under the roof |
| The court's ceiling | The roof slab's plain underside | Oak beams on the post bays' lines and hidden light, as the restaurant's soffit has |
| Doorways | None | Four, 14 wide by 12 high, on the chamfer faces at a quarter point (clear of every post and brace), in the portal design accepted for SKY GATE's terrace stops (item 23) |

Estimate: about 30 parts a bay (12 panes, 6 mullions and transoms, kerb, head, shoes, caps, beads, plates): 1,400; the
doorways 200; the court's ceiling 800: about **2,400 parts**, built in the Rust towers. The crate is b6's; the
near-view window detail is b7's kind of work (brief 64 item 31.3). Who builds it is for the director.

## 6. What moves and what stays

| Thing | Moves? | How |
|---|---|---|
| The restaurant's two floors, with HWA, UMBRA and ECLIPSE, the kitchen, the hall and its DJ, every room and fit-out | Moves, as built | The Building is rebuilt at the new frame from the same Plan |
| The spawn (the 151 lift lobby) | Moves with it | Built from the Plan |
| The six passenger lifts and the service lift | Move | The cars are built at server start from the building frame |
| Staff, NPC parties, food, bars, celebrities, shifts, the store | Move | Their positions come from the built parts or the Plan; the hand-written world-to-plan inverses change (section 8) |
| ECLIPSE's show | Moves | Its saved movement data holds world coordinates; it is regenerated under the saved-movement procedure |
| The building's fins | Go | F5 |
| The Sky Garden (floor 181) | Does not come to GUST | Brief 64 item 21 already sends it to SKY GATE's park ("Keep until runtime moves"). Question 4 |
| The megatall, the ground district, the skyline | Stay | Section 7 |
| Hanmadang, the stadium, the other towers | Stay | No show byte of theirs changes |

## 7. Arrival, the lifts, the Sky Garden and the old site

**How the lifts work** (README section 22): the cars are teleport rides between landings, not cars in shafts, and one
runtime serves the house lifts and the Seoul tower banks. House NPC parties arrive by lift from G; tower banks carry
no NPCs.

- **Proposed:** the house's six lifts are GUST's core lifts. Their floors become G (a house core lobby in GUST's
  ground hall, built at the same plan place as the building's core, so it stands under it on the tower's axis), 150
  and 151. GUST's two-door core bank (`Lobby`, `SkyFloor`) retires. NPC parties arrive from G as they do now.
- **What that asks of others:** GUST's ground hall holds the house's G lobby (six doors, a 20 x 32 lobby in a 48 x 48
  core) in place of b6's two-door lobby and core. That is b6's (item 30.3) and gust-lobby's floor. Both are told.
- **The Sky Garden:** its floor 181 stop retires when its runtime moves to SKY GATE's park, which is reached by SKY
  GATE's own lifts. That move is its own brief and comes first (section 9), so the house lifts never serve a floor in
  another building.
- **The old site** (the megatall, its G hall and plaza on Dalbit-daero, the skyline laid out round it): proposed to
  stay as one more tower of the skyline. In the move's turn only the Building and, earlier, the Sky Garden leave it; its
  junction then stands empty between its bare decks, and its G hall's lift doors stay shut. Closing the junction with
  ordinary facade and re-fronting the G hall wait for the context and district generators' Rust rewrites (Python is
  frozen), as their own item. The skyline is not re-laid for the new viewpoint in this plan.

## 8. Every system and data set the move touches

From a helper's read of the repo (file and line in its survey); "no owner" means `docs/builders/README.md` names no
current builder, and the director names one.

| System or data | What ties it to the place today | What the move needs | Owner |
|---|---|---|---|
| `Kit.world`, `Kit.Y0` (`studio/build/Kit.luau` 17 to 27) | One global mapping, a height origin only; the Seoul and district builders use the same function | A named building frame (X0, Y0, Z0, no yaw) for the Build and one inverse, with the global mapping kept under its own name for the context, district and Seoul builders | gust-sky (proposed) |
| `Plan.luau`, `plans/render_plan.py` | Plan coordinates, local to the building | Nothing | - |
| Build constructors (`studio/build/Build`) | Build through Kit | The fins dropped from `Facade`; the two portal-end stairs if question 6 is yes | gust-sky (proposed) |
| `studio/snapshots/building.sums` | A position and orientation per part | Re-baselined once at the move; no yaw, so no rounding risk | gust-sky (proposed) |
| Gates (`studio/gates`: pathfinding, clearances, joints) | Their own copies of the mapping | Use the building frame | gust-sky (proposed) |
| NPC life (`studio/npc`) | Its own inverse and plan boxes; walking by PathfindingService on built parts | The shared inverse | no owner |
| House lifts (`studio/lifts`) | Built from Kit; G and 181 landings at the old site | Floors G, 150, 151; the G landing's path in GUST's hall; 181 retired | no owner (b6 did the last lifts change) |
| Tower banks (`SeoulPlan.Towers.Lifts`, `LiftTowerRows`) | GUST's `Lobby` and `SkyFloor` rows; `LiftTowerRows` requires a `SkyFloor` row | GUST's rows removed; the rule lets a tower have no bank | b6, b5 |
| ECLIPSE runtime (`studio/club`) | Follows Kit; hand-written inverses | The shared inverse | no owner (g4 is working in ECLIPSE) |
| ECLIPSE show data (`EclipseManifest`, `PreparedNumerics`) | Absolute world coordinates; the manifest hashes the Plan and records Kit reads | The saved-movement procedure's rigid-move row: manifest inputs, regenerate all ECLIPSE numerics, the three suites and the proofs, one Play check | the show's owner (to be named), b3 for the procedure |
| Food, bars, work, mix, profile | About 25 hand-written `X, -Z` inverses and plan boxes | The shared inverse | gameplay's builders (g1 to g4), through their director |
| Music rooms, interior zones (`studio/sound`, `studio/sky` client) | World rectangles; tagged parts | Follow the frame; nothing for the tagged zones | no owner |
| Updraft (`studio/player`) | Edges from Plan and the Sky Garden's plan | The portal's two edges retire (F6); the ring's band if question 7 is yes | no owner |
| Sky and weather (`studio/sky`, `WeatherSound`) | A storm centred on the plate; Sky Garden hum points | The shared inverse; the Sky Garden's points go with it | no owner |
| The Rust towers (`tools/rs/seoul-facades`) | The junction keep-out, J's warm panels, GUST's stops | F4, section 5; the keep-out stays reserved for the building | b6 (b7 for window detail) |
| GUST's ground hall | b6's two-door lobby and core | The house's G lobby | gust-lobby, b6 |
| Context and district (`studio/context`) | The megatall, its G hall, the Sky Garden, the skyline | Nothing at the move (section 7) | no owner |
| Streaming | The building is 2,000 above the street at both sites | A check in a test place that the storey streams in for a player spawning in it | gust-sky (proposed) |
| `Workspace.README` | Sections 1 to 3, 5, 16, 20 to 27, 32, 33.4 describe the old site | Rewritten at the move's turn | each section's owner |

Hanmadang's saved data is not touched: no stadium, rig or tower show fixture moves.

## 9. Order of work and MOONLIGHT turns

1. **The building frame, at the old place.** Kit gains the frame with X0, Y0 and Z0 at zero; the Build, the gates and
   every runtime inverse read it. Nothing moves, so the Building's snapshot stays byte-identical, which proves the
   change. Offline, then **turn 1** (a rebuild in place that changes nothing).
2. **The Sky Garden's runtime to SKY GATE's park** (brief 64 item 21's follow-on, its own brief and owner); the house
   lifts lose floor 181. **Turn 2.** It can run beside step 1.
3. **A look in a test place:** the Building built at the new frame beside the Rust towers, with the facade glazing
   tried (F8), streaming checked, and the lifts riding G, 150, 151. No MOONLIGHT turn.
4. **The move, one hold, turn 3:** b6's towers (GUST's sky lobby and rows out, the facade of section 5, the house G
   lobby in the ground hall), then the Building rebuilt at the new frame as a sibling and swapped in with its fins
   gone, the snapshot re-baselined, ECLIPSE's numerics regenerated, the gates, and one Play on the main path: spawn,
   ride G to 151 and back, walk both floors, a song in ECLIPSE.
5. **The court and the ring** (F7, question 7): the garden, the portal stairs, the four doorways, the ring's walk
   among b6's and b7's planting, and updraft edges on the band. **Turn 4.** About 20,000 parts at the Sky Garden's
   density (16,573 parts on a 240 x 240 plate), to be planned in its own step.
6. **The old site's tidy-up** (section 7), when the context generators are rewritten. **Turn 5.**

Parts: the move itself (steps 1 to 4) adds about 2,400 for the facade and about 1,500 for the G lobby, less the fins.
The place stands at 397,491 of 750,000.

## 10. Questions for the user (one proposed answer each)

1. **Turn or no turn (F1, F2).** Proposed: no turn, the east lift bank on GUST's axis, the east side 4.9 to 8.7 from
   the facade.
2. **Height (F3).** Proposed: the building raised 12, filling 2,000 to 2,092, the lifts stopping at 2,012 and 2,032.
3. **The facade (section 5, F5, F8, F9).** Proposed: J's faces glazed clear in GUST's design with the near-view detail
   listed, the warm glow coming from the restaurant itself; the building's fins go and its glass stays; the mid ring
   stays as drawn.
4. **The Sky Garden.** Proposed: it does not come to GUST; its runtime moves to SKY GATE's park first, as item 21
   planned, and floor 181 retires.
5. **The lifts.** Proposed: the house's six lifts become GUST's core lifts (G in GUST's ground hall, 150, 151) and
   GUST's two-door bank retires.
6. **The court (F6, F7).** Proposed: a garden court at 2,001 in a later phase, reached by a stair from each end of the
   portal (a 12-wide opening in each end's balustrade, the one change to the interior); the portal's updraft edges
   retire.
7. **The ring.** Proposed: four doorways on the chamfer faces from the court to the ring, a walk laid among the
   planting, and updraft edges on the band behind its guard, all in the court's phase.
8. **The old site.** Proposed: the megatall stays as a skyline tower with its junction empty and its G hall shut, and
   is tidied when its generators are rewritten.

## 11. Open items for the director

1. Owners for the rows marked "no owner" in section 8, and for the facade's near-view detail (b6 or b7).
2. The Sky Garden's move needs its own brief and owner before step 2.
3. gust-lobby's plan and b6's item 30.3 change if question 5 is yes; both have been told it is pending.
4. README section 33's site figure for GUST is stale ((1512, 142) against the built (1460.116, 231.491)).
