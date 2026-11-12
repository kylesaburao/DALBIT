# skygate-lobby: SKY GATE's ground hall fit-out (brief 64 items 32 and 33)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of SKY GATE's ground hall, its street entrance's inside and its one street-level lift stop
  (the Core bank's `Lobby`; LegA and LegB have no street stop). In the crate: `tools/rs/seoul-facades/src/game/fitout/skygate_lobby.rs`,
  its folder and its tests, once b6 lands the `Fitout` skeleton.
- **Does not own:** the crate and its registration, the hall's envelope and floor, the LiftLobby and its 30.3 core, the
  stadium passage and door, the shared `src/game/fitout/pieces` (all b6's); the portal's frame and threshold, trim and
  windows (b7's); SKY GATE's stops above the street (skygate-sky's); b5's crates; Kit's Palette and Lighting.
- **The brief:** `docs/detail-notes/64/fitout-brief.md`. **The plan:** `docs/detail-notes/64/fitout/skygate-lobby/plan.md`
  with `ground-hall.png` and `.svg`.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-lobby`, `skygate-lobby-plan`.

## State (2026-11-12, step 1 done: survey and plan, no code)

- **Live:** nothing of this area's. MOONLIGHT 397,491 parts; the hall holds 114 rows (floor, the Below stair's head, the
  service shaft, a 39-part LiftLobby), 2 lights.
- **The plan:** six furnished zones (arrival hall, bar lounge, garden court, gallery, library, stadium concourse) round
  a cross of 24-wide walks, a lantern field over the crossing, a dress band and feature screen on the lift core, a
  tiled floor and a coffered ceiling. Its estimate, share of the cap, lights and Seats are in the plan's section 5; the
  judge loop's rounds are in its section 9.
- **Waiting on:** the director's release of the build; the user's word on the plan's section 7 items 1 to 5 (the lit
  hall through the glass, the coffers, the pavilions and tall pieces, the sign wording, how full the hall is); b6's
  30.3 numbers (the core's faces, the mouth's side), 30.1's door, the floor's route and the envelope meetings
  (items 6, 7, 9, 10); b7 on the portal's inside (item 8); sign rows from b5 and b6.
- **Facts from the survey:** the hall is `chamferRect(565, 395, 0.15)`, 88 clear, glass all round, no columns; the
  portal is at study (-37.2, -197.5), 14 by 12; the junction-bay glass is at z 179.5; the street is world Y -2000. The
  collar glass stood uncut across the portal (b6 confirmed it and is cutting it in 30.3).
- **The layout sketch** that draws the render and counts the bill was a scratch script, not kept; at the build the
  layout table lives in `skygate_lobby/layout.rs` and the render is redrawn from it.

## Open items

- Per-unit counts still estimated: the maple, UMBRA's bookcase, the pendants (plan section 8).
- README section 33.4 gains the hall's fit-out at the turn.
