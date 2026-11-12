# needle-sky: NEEDLE's sky floors (brief 64 item 32)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should
be fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of NEEDLE's lift stops above the street. There is one: `SkyFloor` at 3,010 (storey 226,
  "전망대 / SKY DECK"), the whole 470 octagon inside the crown's first glass tier.
- **Does not own:** `tools/rs/seoul-facades` outside its package (b6's: the lobby, its floor, the 30.3 shell, the
  `Fitout` skeleton and the shared `src/game/fitout/pieces` library), b7's windows and trim, b5's crates, the show
  fixtures, Kit's Palette, Finish and Lighting.
- **The brief:** `docs/detail-notes/64/fitout-brief.md`, brief 64 items 32 and 33.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-needle-sky`, `needle-sky-64-plan`.
- **No test place.** Sibling on the tower: needle-lobby.

## State (2026-11-12, step 1: survey and plan, no code)

- **Live:** nothing of mine. MOONLIGHT 397,491 parts; NEEDLE 18,941.
- **The plan:** `docs/detail-notes/64/fitout/needle-sky/plan.md`, with `footprints.md` (153 footprints) and
  `plan.png`. Programme: arrival court, four avenues, bar lounge, tea house, gallery, winter garden, promenade.
  Estimate 44,800 parts, budget asked 49,000; about 240 lights; about 476 Seats.
- **Judge loop** (item 33): five rounds, 12, 7, 6, 5 and 6 points (no blockers); all fixed or recorded in the plan's section 12; no judge returned "no issues", and round 5's fixes are unjudged.
- **Waiting on:** the director's release; the user's word on the plan's section 8 departures and the budget; the sign
  texts; b6's shell size at this stop. Agreed with b6: element ids `fitout.1.<zone>.<n>`, the shell cladding, signs
  through its skeleton. b7 confirmed no conflict on this tier.

## Facts worth keeping

- Tower axis plan (2252.067, -200), turn 270. DalbitSeoul's world frame is (plan x, plan z - 2000, -plan y).
- Inner glass apothem 226.5; clear height 56 (3,010 to 3,066); 32 piers 0.5 proud of the glass; hanji screens
  outside each face's middle third. The stone course's top is the walkable floor today.
- The lobby: plan x 2240.317 to 2263.817, y -215 to -185; the mouth opens east at x 2263.817.
- Crate rules for game rows (b6): shapes Box, Wedge, Cyl, Ball; nothing thinner than 0.135; different finishes
  never coplanar (`Kit.Detail.COPLANAR_SET`); finishes `P:<entry>` or `K:SeoulTowers.<entry>`; lights through
  `GameLight`; flags collide, seat, shadow; signs through the skeleton's signs list.
- The restaurant's parts per piece and density: the plan's section 4 and 5 (measured on the offline mock build).
- The step-1 drawing script was a throwaway in the session scratchpad; the footprint table is the layout's record.

## Open items

- Step 2 files: the plan's section 10.
