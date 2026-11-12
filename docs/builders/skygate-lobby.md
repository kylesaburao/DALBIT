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

## State (2026-11-12, step 2: the denser plan revised and judged; the build waits for b6's skeleton)

- **Live:** nothing of this area's. MOONLIGHT 397,491 parts; the hall holds 114 rows (floor, the Below stair's head, the
  service shaft, a 39-part LiftLobby), 2 lights.
- **The user's answers (brief 64 item 36):** "Denser", "Accept all", "Allow them"; the floor is 0.2 tiles on b6's slab
  by b6's substitution route; signs wait for b6's and b5's text field on rows.
- **The plan (the denser revision):** walks at 12, zones out to the 12 promenade and in to the core's ring: arrival
  hall, bar lounge, garden court, gallery, library, stadium concourse, a lantern field over the crossing, a dress band
  and feature screen on the lift core, an 8 by 8 tiled floor, a coffered ceiling. The estimate, share, lights and
  Seats are in the plan's section 5; the judge rounds in its section 9.
- **Next:** build through `implementer` subagents with model "opus" once b6's `Fitout` skeleton and `pieces` module
  land and b6 sends the 30.3 core's faces and mouth side, the 30.1 door and the floor route (plan section 7 items 8
  to 11); agree the portal's inside with b7.
- **Facts from the survey:** the hall is `chamferRect(565, 395, 0.15)`, 88 clear, glass all round, no columns; the
  portal is at study (-37.2, -197.5), 14 by 12; the junction-bay glass is at z 179.5; the street is world Y -2000. The
  collar glass stood uncut across the portal (b6 confirmed it and is cutting it in 30.3).
- **The layout sketch** that draws the render and counts the bill was a scratch script, not kept; at the build the
  layout table lives in `skygate_lobby/layout.rs` and the render is redrawn from it.

## Open items

- Per-unit counts still estimated: the maple, UMBRA's bookcase, the pendants (plan section 8).
- README section 33.4 gains the hall's fit-out at the turn.
