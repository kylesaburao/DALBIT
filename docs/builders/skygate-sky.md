# skygate-sky: SKY GATE's sky floors, fitted out (brief 64 item 32)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The area

- **Owns:** the fit-out of SKY GATE's nine sky stops: the park SkyFloor (1,701), LegPark1 and 2, LegTerrace1 to 6.
  Furniture, lighting, signage, bins, drink ledges and the lift lobbies' furnishing.
- **Does not own:** `tools/rs/seoul-facades` (b6's: the `Fitout` kind, the skeleton, `game/fitout/pieces.rs`, every
  LiftLobby and shell, item 30); b7's garden and terrace items (`docs/detail-notes/64/fitout-brief.md` Boundaries,
  `docs/detail-notes/64/b7-detail-plan.md`); the show fixtures; Kit's Palette, Finish and Lighting.
- **Files (once b6's skeleton lands):** `tools/rs/seoul-facades/src/game/fitout/skygate_sky.rs`, its folder and
  `tests/fitout_skygate_sky.rs`.
- **Brief and plan:** `docs/detail-notes/64/fitout-brief.md`; `docs/detail-notes/64/fitout/skygate-sky/plan.md` with
  five renders beside it.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-skygate-sky`, `skygate-sky-64-plan`.
- **Sibling:** skygate-lobby (the ground hall).
- **Models:** the plan and its judge loop are skygate-sky's on Fable (judges on Sonnet); at the build, every
  implementer and build helper is started with model "opus" (`.claude/agents/builder.md` "Fable designs, Opus
  builds"; `fitout-brief.md` "Standing rules").

## State (2026-11-12, step 1: survey and plan, no code)

- **Live:** nothing of skygate-sky's.
- **Plan:** about 25,110 parts, 335 Lights and 468 Seats over the nine stops (six terraces 21,682; the park floor
  3,426). Judged five rounds by Sonnet judges (issues 17, 13, 5, 7, 6; no blocker after round 1); the last round's
  fixes are not re-judged. The record is the plan's section 10.
- **Waiting on:** the director's release; the user's word on the three listed choices; b6's skeleton, its item 30.3
  frames (lobby positions) and its answer on signs.

## Open items

- Signs: rows carry no text today (b6). The list of signs is plan section 8.
- Lobby furnishing positions wait on b6's item 30.3 frames.
- Runtime for the bar, kiosk and game tables is a later brief.
