# gust-sky: GUST's sky floor fit-out (brief 64 items 32 and 33)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of GUST's `SkyFloor` (z 2,001, the junction storey J, 2,001 to 2,092), GUST's only lift stop
  above the street, and, if the user accepts departure D1, the furniture of the planted ring round it.
- **Does not own:** `tools/rs/seoul-facades` and its registration files, the slab, warm panels, lift lobby, its shell
  and the roof (b6's); the ring's planting and the eave's trim (b6's rows, b7's detail); b5's crates; the show fixtures.
- **Brief:** `docs/detail-notes/64/fitout-brief.md`; brief 64 items 32 and 33.
- **Plan:** `docs/detail-notes/64/fitout/gust-sky/plan.md` and `skyfloor-plan.svg` beside it.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust-sky`, `gust-sky-64-plan`.
- **Package (when released):** `tools/rs/seoul-facades/src/game/fitout/gust_sky.rs` and its folder and tests, on b6's
  `Fitout` skeleton; one element per zone under `Gust.SkyFloor.Fitout.<zone>`.

## State (2026-11-12, step 1: survey and plan, no code)

- **Live:** nothing of mine. MOONLIGHT 397,491 parts; the storey holds the 37-part lift lobby and 2 Lights.
- **Plan:** see the plan's section 6 for the parts, Lights and share asked for, and section 2 for the departures (D0
  the junction keep-out, D1 doorways to the ring, D2 one level, D3 signs, D4 lamps), each waiting on the user's word.
- **Waiting on:** the director's release of the build; the user's answers to D0 to D4 (D1 after b6 confirms its trees' headroom); b6's skeleton, the lobby
  mouth's side and the shell's size after item 30.3, and whether the ring's edge guard runs the whole perimeter.
- **Agreed with b6 (by message):** the `Fitout` kind and one element per zone; rows carry box, wedge, cylinder and
  ball parts, collide, seat and shadow flags and Lights; no SurfaceGui rows today; existing Kit finishes only; if D1
  is accepted, the cut, portals and guard are b6's.

## Open items

- Signs wait for rows that carry text (D3): reported as a placeholder.
- A sound zone or ambience for the floor has no owner.
- A shared furniture kit for the six fit-out packages (proposed to the director; no owner yet).
- The render was drawn by a throwaway script kept outside the repo; the build's `layout.rs` is the placement table's home.
